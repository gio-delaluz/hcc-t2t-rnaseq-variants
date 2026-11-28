#!/bin/bash
#SBATCH --job-name=data
#SBATCH --array=1-4%4                       # Runs indices MIN-MAX, at most 4 running at once
#SBATCH --time=08:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem=8G
#SBATCH --output=logs/data/data%A_%a.log    # MainArrayJobID_TaskIndex.log

# data.sh - downloads one SRA run, splits into paired FASTQs, and does compression.

# Input: data/metadata/SRR_Acc_List.txt
# Output: data/fastq/<SRR>_1.fastq.gz, data/fastq/<SRR>_2.fastq.gz
# Usage: sbatch scripts/data/data.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

module load sratoolkit

ACC_LIST=data/metadata/SRR_Acc_List.txt   # run 'dos2unix' on this once in case of carriage ('\r') character
OUTDIR=data/fastq
TMP=work/sra
LOGS=logs/data/

mkdir -p "$OUTDIR" "$TMP" "$LOGS"

SRR=$(awk "NR == $SLURM_ARRAY_TASK_ID" "$ACC_LIST")

echo "Working on $SRR"
echo "Started: $(date)"

READ1="$OUTDIR/${SRR}_1.fastq.gz"
READ2="$OUTDIR/${SRR}_2.fastq.gz"

# skip if this sample is already fully processed (aligned and converted to CRAM)
if [[ -s "results/alignment/${SRR}.aligned.sorted.cram" ]]; then
    echo "$SRR already aligned (CRAM exists), skipping"
    exit 0
fi

if [[ -s $READ1 && -s $READ2 ]]; then
    echo "$SRR already downloaded, skipping"
    exit 0
fi

# (1) fetch SRA file and check it isn't corrupted
prefetch "$SRR" \
    --output-directory "$TMP"

vdb-validate "$TMP/$SRR/$SRR.sra"

# (2) split reads into paired FASTQs
rm -f "$TMP/${SRR}"_*.fastq "$TMP/${SRR}"_*.fastq.gz

fasterq-dump "$TMP/$SRR/$SRR.sra" \
    --split-files \
    --threads "$SLURM_CPUS_PER_TASK" \
    --outdir "$TMP" \
    --temp "$TMP"

# (3) compress and move into data/fastq
pigz -p "$SLURM_CPUS_PER_TASK" \
    "$TMP/${SRR}_1.fastq" \
    "$TMP/${SRR}_2.fastq"

mv "$TMP/${SRR}_1.fastq.gz" "$TMP/${SRR}_2.fastq.gz" "$OUTDIR/"

# (4) delete all temporary files created
rm -rf "$TMP/$SRR"

echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"
echo "$SRR successfully fetched and compressed"