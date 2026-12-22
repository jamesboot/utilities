#!/bin/bash
#SBATCH --job-name=cpFiles
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=5:00:00
#SBATCH --partition=ncpu
# Purpose: Copy a list of files to a folder
# Inputs:  text file with one path per line, and a destination folder
# Outputs: the copied files
# Example: sbatch cpFiles.sh files.txt destination/

if [ "$#" -ne 2 ]; then echo "Usage: $0 <file_list.txt> <destination>"; exit 1; fi

file_list=$1
destination=$2
mkdir -p "$destination"

while IFS= read -r file; do
    if [ -n "$file" ]; then # Skip empty lines
        if [ -f "$file" ]; then
            echo "Copying '$file' to '$destination'"
            cp "$file" "$destination"
        else
            echo "Warning: File '$file' does not exist. Skipping."
        fi
    fi
done < "$file_list"
