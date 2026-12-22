# Overview

This repo contains utility scripts for a variety of functions that might be helpful here and there.

## concat_vcf.py

### Usage
Script can be used in the following way from the command line:

```
python vcfConcat.py indir pattern
```

- indir : path, in quotes, to input directory containing VCF files for concatenation, must end with trailing /
- pattern : regex pattern, in quotes, of the VCF files for concantenation

```
python vcfConcat.py "/nemo/lab/bauerd/home/users/pateld1/250207_DP_BULK_vgp1/results/09_variants/clair3/" "*.clair3.full_alignment.vcf"
```

### Output
The script will save to the working directory a CSV file called All_Samples_VCF.csv

## Running the QMUL scripts

1 scripts here were written for QMUL's HPC (Apocrita), which used the SGE scheduler. Their SGE headers have been removed, and the settings they asked for are in the table below. Module names and `/data/...` paths are still QMUL's, so change those before running.

To run one on a SLURM cluster without editing it:

```bash
sbatch --partition=ncpu --cpus-per-task=2 --mem=8G --time=24:00:00 \
  --wrap 'bash fastq_subsamp.sh'
```

Memory is the total for the job: SGE asked for it per core, SLURM's `--mem` does not. A time of 240 hours was a ceiling, not an estimate. Array sizes match the original project, so change them to your number of samples.

| Script | Cores | Total memory | Time limit | Array | Needs |
|---|---|---|---|---|---|
| fastq_subsamp.sh | 2 | 8G | 240:00:00 | - | - |
