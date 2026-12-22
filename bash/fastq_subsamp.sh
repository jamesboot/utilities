#!/bin/bash 
# Purpose: Take the first 1 million reads of every FASTQ
# Inputs:  *.fastq.gz in the current folder and below
# Outputs: 1M_SubSample/1M-<name>.fastq.gz
# Example: bash fastq_subsamp.sh

# Script for subsampling fastq files down to 1 million reads
# Script should be run in the folder containing the target fastq files

# Job settings (cores, memory, time, array size): see README.md

# Sub sample 1M lines (250k reads) from each fastq and rename with 1M-prefix
for file in $(find . -type f -name '*.fastq.gz' -print);
  do gzip -cd ${file} | head -4000000 > "./1M-$(basename $file)";
done

# Make new directory for modified files
mkdir 1M_SubSample

# Move modified files to new directory
mv 1M*.fastq.gz 1M_SubSample/
