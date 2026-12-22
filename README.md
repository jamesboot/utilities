# utilities

Small command-line tools for sequencing and single-cell work. Each script starts with its purpose, inputs, outputs and an example.

## Bash

| Script | Purpose | Example |
|---|---|---|
| [check_fasta_gtf.sh](bash/check_fasta_gtf.sh) | List FASTA sequence names that are missing from a GTF | `bash check_fasta_gtf.sh genome.fa.gz genes.gtf.gz` |
| [concat_lanes.sh](bash/concat_lanes.sh) | Merge FASTQs of the same sample from different lanes | `bash concat_lanes.sh fastq/ merged/` |
| [concat_runs.sh](bash/concat_runs.sh) | Merge FASTQs of the same samples from two sequencing runs | `bash concat_runs.sh run1.csv run2.csv merged/` |
| [count_cigar.sh](bash/count_cigar.sh) | Count reads in a BAM whose CIGAR string matches a pattern | `bash count_cigar.sh reads.bam 76M` |
| [cpFiles.sh](bash/cpFiles.sh) | Copy a list of files to a folder | `sbatch cpFiles.sh files.txt destination/` |
| [deleteCol.sh](bash/deleteCol.sh) | Remove one column from a delimited text file | `bash deleteCol.sh in.csv out.csv 3 ','` |
| [fastq2bam.sh](bash/fastq2bam.sh) | Convert paired FASTQs to unaligned BAMs with Picard | `PICARD_JAR=/path/picard.jar sbatch fastq2bam.sh fastq/ bams/` |
| [fastq_subsamp.sh](bash/fastq_subsamp.sh) | Take the first 1 million reads of every FASTQ | `bash fastq_subsamp.sh` |
| [filterBED.sh](bash/filterBED.sh) | Remove chosen chromosomes from a BED file | `bash filterBED.sh in.bed out.bed 'chrM chrUn chrEBV'` |
| [findFiles.sh](bash/findFiles.sh) | Find files whose names start with given prefixes | `bash findFiles.sh names.txt /full/path/fastq files.txt` |
| [gtf2gff.sh](bash/gtf2gff.sh) | Convert a GTF to GFF with gffread | `bash gtf2gff.sh genes.gtf genes.gff` |
| [liftover.sh](bash/liftover.sh) | Lift a GTF from one genome to a closely related one | `bash liftover.sh NC_045512.2.fa oc43.fa NC_045512.2.gtf liftover/` |
| [md5sum.sh](bash/md5sum.sh) | Write MD5 checksums for every file in a folder | `sbatch md5sum.sh fastq/` |
| [mergeBams.sh](bash/mergeBams.sh) | Merge pairs of BAM files, one pair per array task | `sbatch --array=1-40 mergeBams.sh bam-files.txt samples.txt` |
| [nanoplot_barcode.sh](bash/nanoplot_barcode.sh) | Run NanoPlot QC on nanopore reads, one barcode per array task | `sbatch --array=1-94 nanoplot_barcode.sh directories.txt nanoplot/` |
| [nReads.sh](bash/nReads.sh) | Count the reads in every FASTQ in a folder | `sbatch nReads.sh fastq/` |
| [rsync.sh](bash/rsync.sh) | Copy a file with rsync as a SLURM job | `sbatch rsync.sh` |
| [samplesheet.sh](bash/samplesheet.sh) | Make a samplesheet of paired FASTQs from a folder | `bash samplesheet.sh -d fastq/ -o samplesheet.csv` |

## Python

| Script | Purpose | Example |
|---|---|---|
| [concat_vcf.py](python/concat_vcf.py) | Combine single-sample VCFs into one table | `python concat_vcf.py 'vcfs/' '*.vcf'` |
| [h5adExport.py](python/h5adExport.py) | Export an AnnData .h5ad to matrix, TSV and CSV files that R can read | `python h5adExport.py -i data.h5ad -o export/` |
| [orient_gastruloid.py](python/orient_gastruloid.py) | Rotate gastruloid cell positions so the anterior-posterior axis runs left to right | `python orient_gastruloid.py gastruloids/*.h5ad -o oriented/ --colour leiden T Cdx2` |
| [softclip_extractor.py](python/softclip_extractor.py) | Extract soft-clipped sequences from a BAM | `python softclip_extractor.py reads.bam clips/ 10` |
| [spatial_genes.py](python/spatial_genes.py) | Find spatially variable genes across samples with Moran's I | `python spatial_genes.py data.h5ad --sample-key sample_name -o spatial_genes/` |
| [transfer_labels.py](python/transfer_labels.py) | Transfer cell type labels from a reference to a query dataset with scANVI | `python transfer_labels.py --reference ref.h5ad --query query.h5ad --label-key cell_type -o labels/` |

## R

| Script | Purpose | Example |
|---|---|---|
| [export_atac_coverage_tracks.R](r/export_atac_coverage_tracks.R) | Export ATAC coverage tracks per cell type from a Seurat multiome object | `Rscript export_atac_coverage_tracks.R --seurat obj.qs --ident cell_type` |
| [louper.R](r/louper.R) | Convert a Seurat object to a Loupe file | `source('louper.R'); louper('obj.rds', 'rds', 'out', 'name')` |

## Before you run them

- **Modules:** `gtf2gff.sh`, `liftover.sh` and `mergeBams.sh` load modules by the names used on the Crick cluster. Change those lines elsewhere.
- **SLURM:** scripts whose example uses `sbatch` have job settings at the top. Check the time and memory suit your data.
- **Python packages:** `concat_vcf.py` needs pandas; `softclip_extractor.py` needs pysam; `h5adExport.py` needs scanpy; `orient_gastruloid.py` needs anndata, scikit-learn and squidpy; `spatial_genes.py` needs squidpy; `transfer_labels.py` needs scvi-tools, scanpy and scikit-misc.
- **`samplesheet.sh` in the main folder** only forwards to `bash/samplesheet.sh`, so older scripts that call it keep working.
