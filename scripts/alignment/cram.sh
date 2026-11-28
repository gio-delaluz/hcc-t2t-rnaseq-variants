#!/bin/bash
#SBATCH --job-name=cram
#SBATCH --array=1
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=8
#SBATCH --mem=6G
#SBATCH --output=logs/alignment/cram_%A_%a.log

# cram.sh - converts one sample's aligned BAM to CRAM (~50% smaller), then deletes the BAM.

# Input:  data/metadata/SRR_Acc_List.txt
#         results/alignment/<SRR>.aligned.sorted.bam
#         references/genome/hs1.fa (+ .fai)
# Output: results/alignment/<SRR>.aligned.sorted.cram (+ .crai)
# Usage:  sbatch --array=1-100%20 scripts/alignment/cram.sh

set -euo pipefail

module load samtools

ACC_LIST=data/metadata/SRR_Acc_List.txt
GENOME=references/genome/hs1.fa

SRR=$(awk "NR == $SLURM_ARRAY_TASK_ID" "$ACC_LIST")

BAM="results/alignment/${SRR}.aligned.sorted.bam"
CRAM="results/alignment/${SRR}.aligned.sorted.cram"

echo "Working on $SRR"
echo "Started: $(date)"

if [[ -s "$CRAM" && -s "${CRAM}.crai" ]]; then
    echo "$SRR already converted, skipping"
    exit 0
fi

if [[ ! -s "$BAM" ]]; then
    echo "Missing input: $BAM" >&2
    exit 1
fi

# (1) convert and index
samtools view -C -T "$GENOME" -@ "$SLURM_CPUS_PER_TASK" -o "$CRAM" "$BAM"
samtools index "$CRAM"

# (2) confirm the CRAM is intact before BAM deletion
samtools quickcheck "$CRAM"
rm -f "$BAM" "${BAM}.bai"

echo "$SRR converted to CRAM"
echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"