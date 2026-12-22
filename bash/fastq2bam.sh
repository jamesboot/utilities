#!/bin/bash
#SBATCH --job-name=fastq2bam
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=16G
#SBATCH --time=24:00:00
#SBATCH --partition=ncpu
# Purpose: Convert paired FASTQs to unaligned BAMs with Picard
# Inputs:  folder of <sample>_R1_001.fastq.gz and R2 files, output folder; PICARD_JAR set to the picard.jar path
# Outputs: <sample>.bam for each pair
# Example: PICARD_JAR=/path/picard.jar sbatch fastq2bam.sh fastq/ bams/

if [ "$#" -ne 2 ]; then echo "Usage: $0 <fastq_folder> <output_folder>"; exit 1; fi

: "${PICARD_JAR:?Set PICARD_JAR to the path of picard.jar}"
mkdir -p "$2"

for R1 in "$1"/*_R1_001.fastq.gz; do
    R2=${R1%_R1_001.fastq.gz}_R2_001.fastq.gz
    SAMPLE=$(basename "$R1" _R1_001.fastq.gz)
    if [ ! -f "$R2" ]; then echo "Warning: no R2 for $R1. Skipping."; continue; fi
    java -jar "$PICARD_JAR" FastqToSam \
        --FASTQ "$R1" \
        --FASTQ2 "$R2" \
        --OUTPUT "$2/$SAMPLE.bam" \
        --SAMPLE_NAME "$SAMPLE"
done
