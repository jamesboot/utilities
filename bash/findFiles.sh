#!/bin/bash
# Purpose: Find files whose names start with given prefixes
# Inputs:  text file with one prefix per line, folder to search, output name
# Outputs: text file of full paths, ready for cpFiles.sh
# Example: bash findFiles.sh names.txt /full/path/fastq files.txt

if [ "$#" -ne 3 ]; then echo "Usage: $0 <prefixes.txt> <folder> <output.txt>"; exit 1; fi

prefix_file=$1
directory=$2
output=$3

> "$output"
while IFS= read -r prefix; do
    if [ -n "$prefix" ]; then # Skip empty lines
        echo "Searching for files starting with '$prefix'"
        find "$directory" -type f -name "${prefix}*" -print >> "$output"
    fi
done < "$prefix_file"
