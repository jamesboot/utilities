#!/usr/bin/env python3
# Purpose: Transfer cell type labels from a reference to a query dataset with scANVI
# Inputs:  labelled reference .h5ad and query .h5ad, both with raw counts and the same gene names
# Outputs: query_labelled.h5ad, predicted_labels.csv, validation_metrics.json and the trained model
# Example: python transfer_labels.py --reference ref.h5ad --query query.h5ad --label-key cell_type -o labels/
"""
Filter both datasets first. The model is trained on 80% of the reference and
checked on the other 20%: read validation_metrics.json before trusting the labels.
That check is within the reference, so it doesn't show how well labels carry over
to a different technology.
"""

import argparse
import json
from pathlib import Path

import anndata as ad
import scanpy as sc
import scvi
from sklearn.metrics import accuracy_score, balanced_accuracy_score, confusion_matrix, f1_score
from sklearn.model_selection import train_test_split

COUNTS = "counts_for_scvi"


def add_counts(adata, layer, name):
    """Copy raw counts to a layer both datasets share, checking they are whole numbers."""
    counts = adata.layers[layer] if layer else adata.X
    values = counts.data if hasattr(counts, "data") and not hasattr(counts, "ravel") else counts
    if (values[:1000] % 1 != 0).any():
        raise ValueError(f"The {name} counts are not whole numbers. Point to the raw counts layer.")
    adata.layers[COUNTS] = counts.copy()


def train(reference, label_key, n_genes, scvi_epochs, scanvi_epochs):
    # flavor seurat_v3 works on raw counts
    sc.pp.highly_variable_genes(reference, n_top_genes=n_genes, subset=True, flavor="seurat_v3", layer=COUNTS)
    scvi.model.SCVI.setup_anndata(reference, layer=COUNTS)
    base = scvi.model.SCVI(
        reference, use_layer_norm="both", use_batch_norm="none",
        encode_covariates=False, dropout_rate=0.2, n_layers=2,
    )
    base.train(max_epochs=scvi_epochs)
    model = scvi.model.SCANVI.from_scvi_model(base, unlabeled_category="Unknown", labels_key=label_key)
    model.train(max_epochs=scanvi_epochs, n_samples_per_label=150)
    return model


def predict(model_dir, adata):
    """Predict labels for cells the model has not seen."""
    adata = adata.copy()
    scvi.model.SCANVI.prepare_query_anndata(adata, str(model_dir))
    model = scvi.model.SCANVI.load_query_data(adata, str(model_dir))
    model.is_trained_ = True  # use the reference model as it is, without fine-tuning
    return model.predict(adata, soft=True)


def main():
    p = argparse.ArgumentParser(description="Transfer cell type labels with scANVI")
    p.add_argument("--reference", required=True)
    p.add_argument("--query", required=True)
    p.add_argument("--label-key", required=True, help="reference column with the cell types")
    p.add_argument("-o", "--output-dir", required=True, type=Path)
    p.add_argument("--reference-layer", help="layer with raw counts [X]")
    p.add_argument("--query-layer", help="layer with raw counts [X]")
    p.add_argument("--n-genes", type=int, default=2000, help="variable genes to use [2000]")
    p.add_argument("--scvi-epochs", type=int, default=50)
    p.add_argument("--scanvi-epochs", type=int, default=20)
    p.add_argument("--seed", type=int, default=42)
    args = p.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    scvi.settings.seed = args.seed

    reference, query = ad.read_h5ad(args.reference), ad.read_h5ad(args.query)
    add_counts(reference, args.reference_layer, "reference")
    add_counts(query, args.query_layer, "query")
    shared = reference.var_names.intersection(query.var_names)
    print(f"Genes in both datasets: {len(shared)}")
    if len(shared) == 0:
        raise ValueError("No genes in common. Check both use the same kind of gene name.")
    reference = reference[:, shared].copy()

    train_cells, test_cells = train_test_split(
        range(reference.n_obs), test_size=0.2,
        stratify=reference.obs[args.label_key], random_state=args.seed,
    )
    held_out = reference[test_cells].copy()
    model = train(reference[train_cells].copy(), args.label_key,
                  min(args.n_genes, len(shared)), args.scvi_epochs, args.scanvi_epochs)
    model_dir = args.output_dir / "scanvi_model"
    model.save(str(model_dir), overwrite=True)

    truth = held_out.obs[args.label_key].astype(str)
    guess = predict(model_dir, held_out).idxmax(axis=1)
    labels = sorted(truth.unique())
    metrics = {
        "accuracy": accuracy_score(truth, guess),
        "balanced_accuracy": balanced_accuracy_score(truth, guess),
        "f1_score": f1_score(truth, guess, average="weighted"),
        "labels": labels,
        "confusion_matrix": confusion_matrix(truth, guess, labels=labels).tolist(),
    }
    (args.output_dir / "validation_metrics.json").write_text(json.dumps(metrics, indent=2))
    print(f"Balanced accuracy on held-out reference cells: {metrics['balanced_accuracy']:.3f}")

    scores = predict(model_dir, query)
    query.obs["predicted_label"] = scores.idxmax(axis=1).astype("category")
    query.obs["predicted_probability"] = scores.max(axis=1)
    del query.layers[COUNTS]
    query.obs[["predicted_label", "predicted_probability"]].to_csv(args.output_dir / "predicted_labels.csv")
    query.write_h5ad(args.output_dir / "query_labelled.h5ad")
    print(query.obs["predicted_label"].value_counts().to_string())


if __name__ == "__main__":
    main()
