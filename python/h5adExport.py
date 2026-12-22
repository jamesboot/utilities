#!/usr/bin/env python3
# Purpose: Export an AnnData .h5ad to matrix, TSV and CSV files that R can read
# Inputs:  h5ad file
# Outputs: matrices, features, barcodes, metadata, UMAP and PCA files
# Example: python h5adExport.py -i data.h5ad -o export/

from pathlib import Path
from typing import Optional
import argparse
import logging
import sys

import numpy as np
import pandas as pd
import scanpy as sc
from scipy import sparse
from scipy.io import mmwrite

def processMtx(mat, out_dir, type, prefix, logger):
    
    logger = logger or logging.getLogger(__name__)
    
    # Ensure matrix is sparse
    logger.info("Preparing matrix for export (genes x cells)")
    if not sparse.issparse(mat):
        logger.debug("Converting dense matrix to sparse CSR format")
        mat = sparse.csr_matrix(mat)

    # Transpose matrix to match Seurat's format (genes x cells)
    mat_t = mat.transpose()
    mtx_path = out_dir / f"{prefix}{type}_matrix.mtx"
    mmwrite(str(mtx_path), mat_t)
    logger.info("Matrix written to %s", mtx_path)

def h5adExport(
    input: Path,
    out_dir: Path,
    overwrite: bool = False,
    prefix: str = "",
    logger: Optional[logging.Logger] = None,
):
    
    logger = logger or logging.getLogger(__name__)

    # Check if input file exists
    logger.info("Checking if input file exists")
    if not input.exists():
        raise FileNotFoundError(f"Input file not found: {input}")
    
    # Check if output files exist
    logger.info("Checking if output files exist")
    output_files = [
        out_dir / f"{prefix}X_matrix.mtx",
        out_dir / f"{prefix}raw_matrix.mtx",
        out_dir / f"{prefix}barcodes.tsv",
        out_dir / f"{prefix}X_features.tsv",
        out_dir / f"{prefix}raw_features.tsv",
        out_dir / f"{prefix}metadata.csv",
        out_dir / f"{prefix}umap_coords.csv",
        out_dir / f"{prefix}pca_embeddings.csv",
        out_dir / f"{prefix}pca_loadings.csv",
    ]
    if not overwrite and any(f.exists() for f in output_files):
        raise FileExistsError(f"One or more output files already exist in {out_dir}. Use --overwrite to overwrite.")
    
    # Create output directory if it doesn't exist
    logger.info("Creating output directory if it doesn't exist")
    out_dir.mkdir(parents=True, exist_ok=True)

    # Read the h5ad file
    logger.info("Reading h5ad file from %s", input)
    adata = sc.read_h5ad(input)

    # Extract whatever is in .X layer
    # Could be raw or normalized data
    # Add logger warning that .X could be raw or normalise
    logger.info("Extracting anndata.X from AnnData object")
    logger.warning("adata.X could be raw or normalized data, check before using.")
    mat = adata.X
    processMtx(mat, out_dir, "X", prefix, logger)
    
    # Write features from .X
    logger.info("Writing features from .X")
    features_path_X = out_dir / f"{prefix}X_features.tsv"
    feature_column = "gene_symbols" if "gene_symbols" in adata.var.columns else None
    features = pd.DataFrame({
        "gene_id": adata.var_names,
        "gene_name": adata.var[feature_column] if feature_column else adata.var_names,
        "feature_type": ["Gene Expression"] * adata.n_vars
    })
    features.to_csv(
        features_path_X,
        sep="\t",
        index=False,
        header=False
    )
    logger.info("Features written to %s", features_path_X)
    
    # Extract raw data if available - features and matrix
    if adata.raw is not None:
        logger.info("Extracting raw data from AnnData object")
        mat = adata.raw.X
        processMtx(mat, out_dir, "raw", prefix, logger)
        
        # Write features (gene info) from raw
        logger.info("Writing features from .raw")
        features_path_raw = out_dir / f"{prefix}raw_features.tsv"
        feature_column = "gene_symbols" if "gene_symbols" in adata.raw.var.columns else None
        features = pd.DataFrame({
            "gene_id": adata.raw.var_names,
            "gene_name": adata.raw.var[feature_column] if feature_column else adata.raw.var_names,
            "feature_type": ["Gene Expression"] * adata.raw.n_vars
        })
        features.to_csv(
            features_path_raw,
            sep="\t",
            index=False,
            header=False
        )
        logger.info("Features written to %s", features_path_raw)

    # Write barcodes (cell IDs)
    logger.info("Writing barcodes")
    barcodes_path = out_dir / f"{prefix}barcodes.tsv"
    adata.obs_names.to_series().to_csv(
        barcodes_path,
        sep="\t",
        index=False,
        header=False
    )
    logger.info("Barcodes written to %s", barcodes_path)

    # Write metadata
    logger.info("Writing metadata")
    metadata_path = out_dir / f"{prefix}metadata.csv"
    metadata_df = adata.obs.copy()
    metadata_df.index.name = "cell_id"
    metadata_df.to_csv(metadata_path)
    logger.info("Metadata written to %s", metadata_path)

    # Save dimensionality reductions
    # UMAP
    logger.info("Writing dimensionality reduction embeddings: UMAP")
    if "X_umap" in adata.obsm:
        umap_path = out_dir / f"{prefix}umap_coords.csv"
        umap_df = pd.DataFrame(adata.obsm["X_umap"], index=adata.obs_names, columns=["UMAP_1", "UMAP_2"])
        umap_df.to_csv(umap_path)
        logger.info("UMAP coordinates written to %s", umap_path)

    # PCA embeddings
    logger.info("Writing dimensionality reduction embeddings: PCA")
    if "X_pca" in adata.obsm:
        pca_path = out_dir / f"{prefix}pca_embeddings.csv"
        pca = adata.obsm["X_pca"]
        num_pcs = pca.shape[1]
        pca_columns = [f"PC_{i+1}" for i in range(num_pcs)]
        pca_df = pd.DataFrame(pca, index=adata.obs_names, columns=pca_columns)
        pca_df.to_csv(pca_path)
        logger.info("PCA embeddings written to %s", pca_path)

    # Save PCA feature loadings
    logger.info("Writing PCA feature loadings")
    if "PCs" in adata.varm:
        loadings_path = out_dir / f"{prefix}pca_loadings.csv"
        loadings = adata.varm["PCs"]
        num_loadings = loadings.shape[1]
        loading_columns = [f"PC_{i+1}" for i in range(num_loadings)]
        loadings_df = pd.DataFrame(loadings, index=adata.var_names, columns=loading_columns)
        loadings_df.to_csv(loadings_path)
        logger.info("PCA loadings written to %s", loadings_path)
        
    # Build a results dictionary only for files actually created
    results = {
        "X_matrix": str(out_dir / f"{prefix}X_matrix.mtx"),
        "raw_matrix": str(out_dir / f"{prefix}raw_matrix.mtx"),
        "barcodes": str(barcodes_path),
        "X_features": str(features_path_X),
        "raw_features": str(features_path_raw) if adata.raw is not None else None,
        "metadata": str(metadata_path),
    }
    if "X_umap" in adata.obsm:
        results["umap"] = str(umap_path)
    if "X_pca" in adata.obsm:
        results["pca"] = str(pca_path)
    if "PCs" in adata.varm:
        results["loadings"] = str(loadings_path)

    return results
        
def build_parser():
    p = argparse.ArgumentParser(description="Export AnnData (.h5ad) to MatrixMarket + TSVs (10x-like)")
    p.add_argument("--input", "-i", required=True, help="Input .h5ad file")
    p.add_argument("--output_dir", "-o", required=True, help="Output directory")
    p.add_argument("--overwrite", action="store_true", help="Overwrite existing outputs")
    p.add_argument("--prefix", default="", help="Prefix to add to output filenames")
    p.add_argument("--verbose", action="store_true", help="Verbose logging")
    return p

def main(argv=None):
    argv = argv if argv is not None else sys.argv[1:]
    parser = build_parser()
    args = parser.parse_args(argv)
    
    # Configure logging
    logging.basicConfig(
        level=logging.DEBUG if args.verbose else logging.INFO,
        format="%(asctime)s [%(levelname)s] %(message)s",
    )
    logger = logging.getLogger("h5adExport")
    
    try:
        res = h5adExport(
            input = Path(args.input),
            out_dir = Path(args.output_dir),
            overwrite=args.overwrite,
            prefix=args.prefix,
            logger=logger,
        )
        logger.info("Export completed: %s", res)
        return 0
    except Exception as e:
        logging.exception("Export failed: %s", e)
        return 2

if __name__ == "__main__":
    raise SystemExit(main())
