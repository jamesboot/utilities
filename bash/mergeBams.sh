#!/bin/bash
#SBATCH --job-name=mergeBams
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=2
#SBATCH --mem=16G
#SBATCH --time=24:00:00
#SBATCH --partition=ncpu
# Purpose: Merge pairs of BAM files, one pair per array task
# Inputs:  text file of first.bam:second.bam lines, and a text file of sample names in the same order
# Outputs: <sample>.bam in the current folder
# Example: sbatch --array=1-40 mergeBams.sh bam-files.txt samples.txt

if [ "$#" -ne 2 ]; then echo "Usage: $0 <bam_pairs.txt> <samples.txt>"; exit 1; fi

ml SAMtools/1.18-GCC-12.3.0

INPUT_ARGS=$(sed -n "${SLURM_ARRAY_TASK_ID}p" "$1")
FILE1=$(echo "$INPUT_ARGS" | cut -d : -f 1)
FILE2=$(echo "$INPUT_ARGS" | cut -d : -f 2)
SAMPLE=$(sed -n "${SLURM_ARRAY_TASK_ID}p" "$2")

samtools merge "${SAMPLE}.bam" "$FILE1" "$FILE2"
