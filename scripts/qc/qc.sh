#!/bin/bash
#SBATCH --job-name=qc
#SBATCH --array=1-4%4                       # Runs indices MIN-MAX, at most 4 running at once
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=8
#SBATCH --mem=8G
#SBATCH --output=logs/qc/qc%A_%a.log        # MainArrayJobID_TaskIndex.log

# qc.sh - runs fastp on one sample: QC report on raw reads, adapter trimming, read filtering.

# Input: data/metadata/SRR_Acc_List.txt, data/fastq/<SRR>_{1,2}.fastq.gz
# Output: work/trimmed/<SRR>_{1,2}.trimmed.fastq.gz
#         results/qc/fastp/<SRR>.fastp.{html,json}
# Usage: sbatch scripts/qc/qc.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

ACC_LIST=data/metadata/SRR_Acc_List.txt
INDIR=data/fastq
OUTDIR=work/trimmed
REPORTS=results/qc/fastp

mkdir -p "$OUTDIR" "$REPORTS"

SRR=$(awk "NR == $SLURM_ARRAY_TASK_ID" "$ACC_LIST")

echo "Working on $SRR"
echo "Started: $(date)"

READ1="$INDIR/${SRR}_1.fastq.gz"
READ2="$INDIR/${SRR}_2.fastq.gz"
OUT1="$OUTDIR/${SRR}_1.trimmed.fastq.gz"
OUT2="$OUTDIR/${SRR}_2.trimmed.fastq.gz"

# skip if this sample is already fully processed (aligned and converted to CRAM)
if [[ -s "results/alignment/${SRR}.aligned.sorted.cram" ]]; then
    echo "$SRR already aligned (CRAM exists), skipping"
    exit 0
fi

# skip samples that were already trimmed
if [[ -s "$OUT1" && -s "$OUT2" ]]; then
    echo "$SRR already trimmed, skipping"
    exit 0
fi

# check if the raw reads exist
for f in "$READ1" "$READ2"; do
    if [[ ! -s "$f" ]]; then
        echo "Missing or empty input: $f" >&2
        exit 1
    fi
done

# (1) run fastp, writing to intermediate .partial files to catch job failures
fastp \
    --in1 "$READ1" \
    --in2 "$READ2" \
    --out1 "$OUTDIR/${SRR}_1.partial.fastq.gz" \
    --out2 "$OUTDIR/${SRR}_2.partial.fastq.gz" \
    --detect_adapter_for_pe \
    --length_required 20 \
    --overrepresentation_analysis \
    --thread "$SLURM_CPUS_PER_TASK" \
    --report_title "$SRR" \
    --html "$REPORTS/${SRR}.fastp.html" \
    --json "$REPORTS/${SRR}.fastp.json"

# (2) fastp finished successfully, so rename to final name
mv "$OUTDIR/${SRR}_1.partial.fastq.gz" "$OUT1"
mv "$OUTDIR/${SRR}_2.partial.fastq.gz" "$OUT2"

rm -f "$READ1" "$READ2"

echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"
echo "$SRR successfully trimmed"