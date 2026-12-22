#!/usr/bin/env python3
# Purpose: Find spatially variable genes across samples with Moran's I
# Inputs:  one .h5ad holding all samples, log-normalised, with positions in obsm['spatial']
# Outputs: moran_per_sample.csv and moran_combined.csv
# Example: python spatial_genes.py data.h5ad --sample-key sample_name -o spatial_genes/
"""
Each sample is tested on its own, because positions in different samples aren't
comparable. P-values are then combined with Fisher's method, and Moran's I averaged.
With many cells almost every gene is significant, so rank by mean_I.
"""

import argparse
from pathlib import Path

import anndata as ad
import pandas as pd
import squidpy as sq
from scipy.stats import combine_pvalues, false_discovery_control


def moran_per_sample(adata, sample_key, layer=None):
    results = []
    for sample in adata.obs[sample_key].unique():
        one = adata[adata.obs[sample_key] == sample].copy()
        sq.gr.spatial_neighbors(one, coord_type="generic")
        sq.gr.spatial_autocorr(one, mode="moran", genes=list(one.var_names), layer=layer)
        res = one.uns["moranI"].rename_axis("gene").reset_index()
        res.insert(0, "sample", sample)
        results.append(res)
    return pd.concat(results, ignore_index=True)


def combine(per_sample):
    # Genes with the same value in every cell of a sample have no Moran's I there
    usable = per_sample.dropna(subset=["I", "pval_norm"])
    out = usable.groupby("gene").agg(
        n_samples=("I", "size"), mean_I=("I", "mean"),
        p_fisher=("pval_norm", lambda p: combine_pvalues(p)[1]),
    )
    out["fdr"] = false_discovery_control(out["p_fisher"])
    return out.sort_values("mean_I", ascending=False)


def main():
    p = argparse.ArgumentParser(description="Spatially variable genes across samples")
    p.add_argument("h5ad")
    p.add_argument("--sample-key", required=True)
    p.add_argument("--layer", help="log-normalised layer [X]")
    p.add_argument("-o", "--output-dir", required=True, type=Path)
    args = p.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)

    per_sample = moran_per_sample(ad.read_h5ad(args.h5ad), args.sample_key, args.layer)
    per_sample.to_csv(args.output_dir / "moran_per_sample.csv", index=False)
    combined = combine(per_sample)
    combined.to_csv(args.output_dir / "moran_combined.csv")
    print(combined.head(10).to_string())


if __name__ == "__main__":
    main()
