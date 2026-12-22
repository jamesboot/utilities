#!/bin/bash
# Purpose: Lift a GTF from one genome to a closely related one
# Inputs:  source FASTA, target FASTA, source GTF, output folder
# Outputs: lifted GTF, unmapped features and the chain file
# Example: bash liftover.sh NC_045512.2.fa oc43.fa NC_045512.2.gtf liftover/

if [ "$#" -ne 4 ]; then echo "Usage: $0 <source.fa> <target.fa> <source.gtf> <output_folder>"; exit 1; fi

# Load module
ml Kent_tools/20190117-linux.x86_64

FA1=$1
FA2=$2
GTF1=$3
OUT=$4
ID1=$(basename "${FA1%.*}")
ID2=$(basename "${FA2%.*}")
mkdir -p "$OUT"

# Run liftover
for i in 1 2; do
    if [ $i -eq 1 ]; then FA=$FA1; ID=$ID1; else FA=$FA2; ID=$ID2; fi
    faToTwoBit "$FA" "$OUT/$ID.2bit"
    twoBitInfo "$OUT/$ID.2bit" stdout | sort -k2,2nr > "$OUT/$ID.2bit.chrom.sizes"
done
blat "$OUT/$ID1.2bit" "$FA2" "$OUT/$ID1.to.$ID2.psl" -tileSize=12 -minScore=100 -minIdentity=98
axtChain -linearGap=medium -psl "$OUT/$ID1.to.$ID2.psl" "$OUT/$ID1.2bit" "$OUT/$ID2.2bit" "$OUT/$ID1.to.$ID2.chain"
liftOver -gff "$GTF1" "$OUT/$ID1.to.$ID2.chain" "$OUT/$ID1.to.$ID2.gtf" "$OUT/$ID1.to.$ID2.unmapped"
