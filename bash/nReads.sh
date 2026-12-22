#!/bin/bash
#SBATCH --job-name=nReads
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=12:00:00
#SBATCH --partition=ncpu
# Purpose: Count the reads in every FASTQ in a folder
# Inputs:  folder of .fq.gz or .fastq.gz files
# Outputs: nReads.txt in the current folder: reads, then file name
# Example: sbatch nReads.sh fastq/

if [ "$#" -ne 1 ]; then echo "Usage: $0 <fastq_folder>"; exit 1; fi

> nReads.txt
for FILE in "$1"/*.fq.gz "$1"/*.fastq.gz; do
    [ -f "$FILE" ] || continue
    NLINES=$(gzip -dc "$FILE" | wc -l)
    # Each read is four lines
    echo "$((NLINES / 4)) $(basename "$FILE")" >> nReads.txt
done
