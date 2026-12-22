#!/bin/bash
#SBATCH --job-name=nanoplot
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=10:00:00
#SBATCH --partition=ncpu
# Purpose: Run NanoPlot QC on nanopore reads, one barcode per array task
# Inputs:  text file of folder:barcode lines, output folder; expects <folder>/<barcode>_merged.fastq.gz
# Outputs: a NanoPlot report folder per barcode
# Example: sbatch --array=1-94 nanoplot_barcode.sh directories.txt nanoplot/

if [ "$#" -ne 2 ]; then echo "Usage: $0 <directories.txt> <output_folder>"; exit 1; fi

# NanoPlot: https://github.com/wdecoster/NanoPlot
# Activate an environment that has NanoPlot before submitting
INPUT_ARGS=$(sed -n "${SLURM_ARRAY_TASK_ID}p" "$1")
FILEPATH=$(echo "$INPUT_ARGS" | cut -d : -f 1)
BARCODE=$(echo "$INPUT_ARGS" | cut -d : -f 2)
OUT=$2/$BARCODE
mkdir -p "$OUT"

NanoPlot -t "${SLURM_CPUS_PER_TASK:-8}" --fastq "${FILEPATH}/${BARCODE}_merged.fastq.gz" -o "$OUT"
