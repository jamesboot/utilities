#!/usr/bin/env Rscript
# Purpose: Export ATAC coverage tracks per cell type from a Seurat multiome object
# Inputs:  Seurat object saved as .qs
# Outputs: one BigWig per cell type and export_summary.tsv
# Example: Rscript export_atac_coverage_tracks.R --seurat obj.qs --ident cell_type

# =============================================================================
# Export per-cell-type ATAC coverage tracks from a Seurat multiome object
#
# Dependencies: Signac, Seurat, GenomicRanges, rtracklayer, BiocParallel, qs
# Output:       One BigWig (.bw) file per cell type in ./coverage_tracks/
#
# Usage:
#   Rscript export_atac_coverage_tracks.R \
#     --seurat   path/to/seurat_object.qs \
#     --assay    ATAC \
#     --ident    seurat_clusters \       # or e.g. "cell_type", "annotation"
#     --genome   hg38 \                 # hg38 | hg19 | mm10 | mm39
#     --outdir   coverage_tracks \
#     --threads  4 \
#     --normalize TRUE                  # RPM-normalise the signal
# =============================================================================

suppressPackageStartupMessages({
  library(Seurat)
  library(Signac)
  library(GenomicRanges)
  library(rtracklayer)
  library(BiocParallel)
  library(qs)
  library(optparse)
})

# ── 1. Parse command-line arguments ──────────────────────────────────────────

option_list <- list(
  make_option(c("--seurat"),    type = "character", default = NULL,
              help = "Path to Seurat .qs object [required]"),
  make_option(c("--assay"),     type = "character", default = "ATAC",
              help = "Name of the ATAC assay in the Seurat object [default: ATAC]"),
  make_option(c("--ident"),     type = "character", default = "seurat_clusters",
              help = "metadata column to use as cell-type labels [default: seurat_clusters]"),
  make_option(c("--genome"),    type = "character", default = "hg38",
              help = "Genome assembly: hg38 | hg19 | mm10 | mm39 [default: hg38]"),
  make_option(c("--outdir"),    type = "character", default = "coverage_tracks",
              help = "Output directory for BigWig files [default: coverage_tracks]"),
  make_option(c("--threads"),   type = "integer",   default = 1L,
              help = "Number of parallel threads [default: 1]"),
  make_option(c("--normalize"), type = "logical",   default = TRUE,
              help = "RPM-normalise coverage (TRUE/FALSE) [default: TRUE]"),
  make_option(c("--binsize"),   type = "integer",   default = 100L,
              help = "Bin size in bp for coverage smoothing [default: 100]")
)

opt <- parse_args(OptionParser(option_list = option_list))

# ── Validate inputs ───────────────────────────────────────────────────────────
if (is.null(opt$seurat) || !file.exists(opt$seurat)) {
  stop("--seurat must point to a valid .qs file. ",
       "Example: --seurat my_multiome.qs")
}

# ── 2. Load genome chromosome sizes ──────────────────────────────────────────

get_chrom_sizes <- function(genome) {
  bsgenome_map <- list(
    hg38 = "BSgenome.Hsapiens.UCSC.hg38",
    hg19 = "BSgenome.Hsapiens.UCSC.hg19",
    mm10 = "BSgenome.Mmusculus.UCSC.mm10",
    mm39 = "BSgenome.Mmusculus.UCSC.mm39"
  )
  pkg <- bsgenome_map[[genome]]
  if (!is.null(pkg) && requireNamespace(pkg, quietly = TRUE)) {
    bs   <- get(pkg, envir = asNamespace(pkg))
    sl   <- seqlengths(bs)
    keep <- grepl("^chr([0-9]+|[XYM]|MT)$", names(sl))
    return(sl[keep])
  }
  stop(
    "Cannot find BSgenome package for '", genome, "'.\n",
    "Install with: BiocManager::install('", pkg, "')"
  )
}

message("Loading genome sizes for ", opt$genome, " ...")
chrom_sizes <- get_chrom_sizes(opt$genome)

# ── 3. Load Seurat object ─────────────────────────────────────────────────────

message("Reading Seurat object from ", opt$seurat, " ...")
seurat_obj <- qread(opt$seurat)

# Validate assay
if (!opt$assay %in% Assays(seurat_obj)) {
  stop("Assay '", opt$assay, "' not found. Available assays: ",
       paste(Assays(seurat_obj), collapse = ", "))
}

DefaultAssay(seurat_obj) <- opt$assay

# Validate identity column
if (!opt$ident %in% colnames(seurat_obj@meta.data)) {
  stop("Identity column '", opt$ident, "' not found in metadata. Available columns:\n  ",
       paste(colnames(seurat_obj@meta.data), collapse = "\n  "))
}

Idents(seurat_obj) <- opt$ident
cell_types <- levels(Idents(seurat_obj))
message("Found ", length(cell_types), " cell types: ",
        paste(cell_types, collapse = ", "))

# ── 4. Retrieve fragment files from the ChromatinAssay ───────────────────────

chromatin_assay <- seurat_obj[[opt$assay]]

if (!inherits(chromatin_assay, "ChromatinAssay")) {
  stop("Assay '", opt$assay, "' is not a Signac ChromatinAssay. ",
       "Make sure fragments were added with CreateChromatinAssay().")
}

fragment_list <- Fragments(chromatin_assay)

if (length(fragment_list) == 0) {
  stop("No fragment files found in the ChromatinAssay. ",
       "Add them with: seurat_obj <- SetAssayData(seurat_obj, slot='fragments', ...)")
}

message("Found ", length(fragment_list), " fragment file(s).")

# ── 5. Helper: read fragments for a set of barcodes from one fragment file ───
#
# Signac fragment files are bgzipped, tab-separated files with columns:
#   chr  start  end  barcode  count
# They are NOT standard BED files — rtracklayer::import(..., format="BED")
# fails silently because the 4th column is a string, not a score.
# We use data.table::fread() via the tabix index for fast barcode-filtered reads.

read_fragments_for_cells <- function(frag_path, barcodes, chrom_sizes) {

  if (!requireNamespace("data.table", quietly = TRUE)) {
    stop("Package 'data.table' is required. Install with: install.packages('data.table')")
  }

  # Check tabix index exists
  tbi <- paste0(frag_path, ".tbi")
  if (!file.exists(tbi)) {
    stop("Tabix index not found for fragment file: ", frag_path,
         "\nRun: tabix -p bed ", frag_path)
  }

  # Read all fragments via Rsamtools tabix interface, one chromosome at a time,
  # then filter to the desired barcodes in R. This avoids loading the entire
  # (potentially multi-GB) file into memory.
  if (!requireNamespace("Rsamtools", quietly = TRUE)) {
    stop("Package 'Rsamtools' is required. Install with: BiocManager::install('Rsamtools')")
  }

  tbx <- Rsamtools::TabixFile(frag_path)
  canonical_chroms <- names(chrom_sizes)

  # Only query chromosomes that exist in the tabix header
  tbx_chroms <- Rsamtools::seqnamesTabix(tbx)
  query_chroms <- intersect(canonical_chroms, tbx_chroms)

  if (length(query_chroms) == 0) {
    warning("No overlapping chromosomes between genome and fragment file: ", frag_path)
    return(NULL)
  }

  query_gr <- GRanges(query_chroms, IRanges(1L, as.integer(chrom_sizes[query_chroms])))

  raw_lines <- Rsamtools::scanTabix(tbx, param = query_gr)
  all_lines <- unlist(raw_lines, use.names = FALSE)

  if (length(all_lines) == 0) return(NULL)

  # Parse tab-separated: chr, start, end, barcode, count
  dt <- data.table::fread(
    text  = all_lines,
    sep   = "\t",
    header = FALSE,
    select = c(1L, 2L, 3L, 4L),
    col.names = c("chr", "start", "end", "barcode")
  )

  # Filter to cell-type barcodes
  dt <- dt[barcode %in% barcodes]

  if (nrow(dt) == 0) return(NULL)

  # Convert to GRanges (fragment file coords are 0-based half-open → convert to 1-based)
  GRanges(
    seqnames = dt$chr,
    ranges   = IRanges(start = dt$start + 1L, end = dt$end),
    seqlengths = chrom_sizes[names(chrom_sizes) %in% unique(dt$chr)]
  )
}

# ── 6. Helper: build a coverage GRanges for one cell type ────────────────────

build_coverage <- function(cell_type, seurat_obj, fragment_list,
                           chrom_sizes, binsize, normalize) {

  cells_in_type <- WhichCells(seurat_obj, idents = cell_type)
  n_cells       <- length(cells_in_type)
  message("  Processing '", cell_type, "' (", n_cells, " cells) ...")

  if (n_cells == 0) {
    warning("No cells found for cell type '", cell_type, "' - skipping.")
    return(NULL)
  }

  # Collect fragments across all fragment files
  frags_list <- lapply(fragment_list, function(frag) {

    frag_path  <- GetFragmentData(frag, slot = "path")
    frag_cells <- GetFragmentData(frag, slot = "cells")  # named: seurat_barcode → file_barcode

    # Barcodes in this fragment file that belong to this cell type
    overlap <- intersect(cells_in_type, names(frag_cells))
    if (length(overlap) == 0) return(NULL)

    # frag_cells maps Seurat barcode → barcode as stored in the fragment file
    # (often identical, but may differ in multi-sample objects)
    file_barcodes <- unname(frag_cells[overlap])

    read_fragments_for_cells(frag_path, file_barcodes, chrom_sizes)
  })

  frags_list <- Filter(Negate(is.null), frags_list)
  if (length(frags_list) == 0) {
    warning("No fragments recovered for cell type '", cell_type, "' - skipping.")
    return(NULL)
  }

  frags_all <- do.call(c, frags_list)
  seqlengths(frags_all) <- chrom_sizes[names(seqlengths(frags_all))]

  # Tile genome and compute binned average coverage
  tiles    <- tileGenome(chrom_sizes, tilewidth = binsize,
                         cut.last.tile.in.chrom = TRUE)
  cov      <- coverage(frags_all)
  cov_bins <- binnedAverage(tiles, cov, "score")

  if (normalize) {
    total_frags      <- length(frags_all)
    cov_bins$score   <- cov_bins$score / (total_frags / 1e6)
  }

  cov_bins
}

# ── 7. Export one BigWig per cell type ───────────────────────────────────────

dir.create(opt$outdir, showWarnings = FALSE, recursive = TRUE)

if (opt$threads > 1L) {
  register(MulticoreParam(workers = opt$threads))
} else {
  register(SerialParam())
}

safe_filename <- function(x) gsub("[^A-Za-z0-9_.-]", "_", x)

exported <- bplapply(cell_types, function(ct) {

  cov_gr <- tryCatch(
    build_coverage(ct, seurat_obj, fragment_list,
                   chrom_sizes, opt$binsize, opt$normalize),
    error = function(e) {
      warning("Error processing '", ct, "': ", conditionMessage(e))
      NULL
    }
  )

  if (is.null(cov_gr)) return(data.frame(cell_type = ct, status = "SKIPPED",
                                         file = NA, n_bins = NA))

  out_file <- file.path(opt$outdir,
                        paste0(safe_filename(ct), "_ATAC_coverage.bw"))

  rtracklayer::export(cov_gr, con = out_file, format = "BigWig")
  message("  Exported: ", out_file)

  data.frame(cell_type = ct, file = out_file, status = "OK",
             n_bins = length(cov_gr))
})

# ── 8. Summary report ─────────────────────────────────────────────────────────

summary_df   <- do.call(rbind, exported)
summary_file <- file.path(opt$outdir, "export_summary.tsv")
write.table(summary_df, summary_file, sep = "\t", quote = FALSE, row.names = FALSE)

message("\n===== Export complete =====")
message("Output directory : ", opt$outdir)
message("Files written    : ", sum(summary_df$status == "OK"))
message("Skipped          : ", sum(summary_df$status == "SKIPPED"))
message("Summary table    : ", summary_file)
