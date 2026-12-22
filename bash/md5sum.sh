#!/bin/bash
#SBATCH --job-name=md5sum
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=5:00:00
#SBATCH --partition=ncpu
# Purpose: Write MD5 checksums for every file in a folder
# Inputs:  folder
# Outputs: checksums.md5 in that folder
# Example: sbatch md5sum.sh fastq/

if [ "$#" -ne 1 ]; then echo "Usage: $0 <folder>"; exit 1; fi

DIR=$1
CHECKSUM_FILE=$DIR/checksums.md5

echo "Generating MD5 checksums for files in $DIR..."
> "$CHECKSUM_FILE"
for file in "$DIR"/*; do
    # Leave out the checksum file itself
    if [[ -f "$file" && "$file" != "$CHECKSUM_FILE" ]]; then
        md5sum "$file" >> "$CHECKSUM_FILE"
    fi
done
echo "Checksums saved to $CHECKSUM_FILE."
