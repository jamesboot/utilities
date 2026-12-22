#!/usr/bin/env bash
# Purpose: Remove one column from a delimited text file
# Inputs:  text file, output name, column number, delimiter
# Outputs: text file without that column
# Example: bash deleteCol.sh in.csv out.csv 3 ','

# Usage: ./deleteCol.sh input.txt output.txt 3 ","
# This removes the 3rd column from a comma-delimited file

INPUT=$1        # input file
OUTPUT=$2       # output file
COL=$3          # column number to remove (1-based index)
DELIM=$4        # delimiter (e.g., "," or "\t")

awk -v col="$COL" -v FS="$DELIM" -v OFS="$DELIM" '{
    line = ""; first = 1
    for (i = 1; i <= NF; i++) if (i != col) { line = first ? $i : line OFS $i; first = 0 }
    print line
}' "$INPUT" > "$OUTPUT"
