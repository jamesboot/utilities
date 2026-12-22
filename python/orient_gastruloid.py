#!/usr/bin/env python3
# Purpose: Rotate gastruloid cell positions so the anterior-posterior axis runs left to right
# Inputs:  one .h5ad per gastruloid, with positions in obsm['spatial']
# Outputs: <name>_ap.h5ad with rotated positions in obsm['spatial_ap'], and before/after plots
# Example: python orient_gastruloid.py gastruloids/*.h5ad -o oriented/ --colour leiden T Cdx2
"""
The long axis is found with PCA. The end with more posterior marker expression
(Cdx2 and T by default) is placed on the right. If too few cells express the
markers, the direction is left as it is and marked as uncertain.

Rotating this way can also mirror the tissue, so don't use the result to compare
left and right.
"""

import argparse
from pathlib import Path

import anndata as ad
import numpy as np


def orient_gastruloid_ap(adata, markers=("Cdx2", "T"), min_cells=10):
    """Add obsm['spatial_ap'] and uns['ap_orientation'] to adata, and return it."""
    from sklearn.decomposition import PCA

    markers = list(markers)
    missing = [m for m in markers if m not in adata.var_names]
    if missing:
        raise ValueError(f"Markers not found: {', '.join(missing)}")

    coords = np.asarray(adata.obsm["spatial"])
    pca = PCA(n_components=2)
    rotated = pca.fit_transform(coords - coords.mean(axis=0))

    score = np.asarray(adata[:, markers].X.mean(axis=1)).ravel()
    certain = bool(np.sum(score > 0) >= min_cells)
    flipped = False
    if certain and np.average(rotated[:, 0], weights=score) < 0:
        rotated[:, 0] *= -1
        flipped = True

    adata.obsm["spatial_ap"] = rotated
    adata.uns["ap_orientation"] = {
        "flipped": flipped,
        "orientation_certain": certain,
        "markers_used": markers,
    }
    return adata


def save_plot(adata, spatial_key, colour, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    import squidpy as sq

    sq.pl.spatial_scatter(adata, spatial_key=spatial_key, color=colour, shape=None, size=15)
    plt.savefig(path, bbox_inches="tight")
    plt.close("all")


def main():
    p = argparse.ArgumentParser(description="Rotate gastruloids so the AP axis runs left to right")
    p.add_argument("h5ad", nargs="+", type=Path)
    p.add_argument("-o", "--output-dir", required=True, type=Path)
    p.add_argument("--markers", nargs="+", default=["Cdx2", "T"], help="posterior markers [Cdx2 T]")
    p.add_argument("--min-cells", type=int, default=10, help="cells needed to trust the direction [10]")
    p.add_argument("--colour", nargs="+", help="columns or genes to plot; no plots if left out")
    args = p.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)

    for path in args.h5ad:
        adata = orient_gastruloid_ap(ad.read_h5ad(path), args.markers, args.min_cells)
        info = adata.uns["ap_orientation"]
        print(f"{path.stem}: flipped={info['flipped']}, certain={info['orientation_certain']}")
        adata.write_h5ad(args.output_dir / f"{path.stem}_ap.h5ad")
        if args.colour:
            save_plot(adata, "spatial", args.colour, args.output_dir / f"{path.stem}_spatial.png")
            save_plot(adata, "spatial_ap", args.colour, args.output_dir / f"{path.stem}_spatial_ap.png")


if __name__ == "__main__":
    main()
