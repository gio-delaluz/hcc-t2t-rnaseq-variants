#!/bin/bash

# run_alignment.sh - runs (FASTQ downloads and processing -> QC w/ FASTP -> STAR alignment -> CRAM conversion) as chained SLURM jobs.

# Note: All references must exist see 'setup_references.sh'
# Usage:  bash scripts/run_alignment.sh   (from the project root, on the login node)

set -euo pipefail

N_SAMPLES=$(grep -c . data/metadata/SRR_Acc_List.txt)
N_PATIENTS=$(awk -F'\t' '$3 == "normal"' data/metadata/samples.tsv | wc -l)
SAMPLE_ARRAY="1-${N_SAMPLES}%5"
PATIENT_ARRAY="1-${N_PATIENTS}%5"

# submit a job and print only its ID; cancel it automatically if a dependency fails
submit() { sbatch --parsable --kill-on-invalid-dep=yes "$@"; }

# samples independently run through (Download -> QC -> STAR Alignment -> VC Preprocessing)
data=$(submit       --array="$SAMPLE_ARRAY"                                     scripts/data/data.sh)
qc=$(submit         --array="$SAMPLE_ARRAY" --dependency=aftercorr:$data        scripts/qc/qc.sh)
align=$(submit      --array="$SAMPLE_ARRAY" --dependency=aftercorr:$qc          scripts/alignment/align.sh)
multiqc=$(submit    --dependency=afterany:$align                                scripts/qc/multiqc.sh)
cram=$(submit       --array="$SAMPLE_ARRAY" --dependency=aftercorr:$align       scripts/alignment/cram.sh)

mkdir -p logs/pipeline
LOG="logs/pipeline/alignment_$(date +%Y%m%d_%H%M%S).log"

{
    echo "submitted:    $(date)"
    echo "data:         $data"
    echo "qc:           $qc"
    echo "align:        $align"
    echo "multiqc:      $multiqc"
    echo "cram:         $cram"
} > "$LOG"

echo "All alignment pipeline jobs submitted and IDs saved to $LOG"