#!/bin/bash
#SBATCH --job-name=multiqc
#SBATCH --time=00:30:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --output=logs/qc/multiqc%j.log

# multiqc.sh - combines all QC reports in results/qc into single report.

# Input: results/qc/ searches recursively for <SRR>.fastp.json files
# Output: results/qc/multiqc/multiqc_report.html
#         results/qc/multiqc/multiqc_data/

# Usage: ./scripts/qc/multiqc.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

INDIR=results/qc
OUTDIR=results/qc/multiqc

multiqc $INDIR --outdir $OUTDIR --force

echo "MultiQC completed successfully!"