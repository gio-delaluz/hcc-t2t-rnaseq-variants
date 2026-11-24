#!/bin/bash
#SBATCH --job-name=gatk_ref
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --output=logs/references/gatk_ref_%j.log 

# gatk_ref.sh - prepares GATK reference files: sequence dictionary and exon intervals.

# Input:  references/genome/hs1.fa (+ .fai)
#         references/genome/hs1.ncbiRefSeq.gtf
# Output: references/genome/hs1.dict
#         references/genome/hs1.exons.interval_list
# Usage:  sbatch scripts/references/gatk_ref.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

module load gatk
module load samtools

GENOME=references/genome/hs1.fa
GTF=references/genome/hs1.ncbiRefSeq.gtf
DICT=references/genome/hs1.dict
EXONS=references/genome/hs1.exons.interval_list

# gatk_ref.sh
if [[ -s "$DICT" && -s "$EXONS" ]]; then
    echo "GATK reference files already present, skipping"; exit 0
fi

# (1) sequence dictionary
gatk CreateSequenceDictionary -R "$GENOME" -O "$DICT"

# (2) exon intervals to reduce computation
awk 'BEGIN{OFS="\t"} $3 == "exon" {print $1, $4 - 1, $5}' "$GTF" > references/genome/hs1.exons.bed

gatk BedToIntervalList \
    -I references/genome/hs1.exons.bed \
    -O "$EXONS" \
    -SD "$DICT" \
    --UNIQUE true          # merge overlapping exons from different transcripts

echo "Exon intervals: $(grep -vc '^@' "$EXONS")"