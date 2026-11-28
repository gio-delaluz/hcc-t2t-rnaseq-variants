#!/bin/bash

# setup_references.sh - submits the one-time reference downloads and builds as chained SLURM jobs.
# Usage:  bash scripts/setup_references.sh   (from the project root, on the login node)

set -euo pipefail

submit() { sbatch --parsable --kill-on-invalid-dep=yes "$@"; }

# independent downloads run in parallel
genome=$(submit scripts/references/genome.sh)
dbsnp=$(submit scripts/references/dbSNP.sh)
germline=$(submit scripts/references/germline.sh)

index=$(submit      --dependency=afterok:$genome    scripts/alignment/index.sh)
gatk_ref=$(submit   --dependency=afterok:$genome    scripts/references/gatk_ref.sh)
vep_gtf=$(submit    --dependency=afterok:$genome    scripts/references/vep_gtf.sh)

mkdir -p logs/references
LOG="logs/references/setup_$(date +%Y%m%d_%H%M%S).log"

{
    echo "submitted: $(date)"
    echo "genome:    $genome"
    echo "dbSNP:     $dbsnp"
    echo "germline:  $germline"
    echo "index:     $index"
    echo "gatk_ref:  $gatk_ref"
} > "$LOG"

echo "All reference jobs submitted and IDs saved to $LOG"