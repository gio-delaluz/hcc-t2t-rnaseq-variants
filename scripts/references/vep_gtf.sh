#!/bin/bash
#SBATCH --job-name=vep_gtf
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=8G
#SBATCH --output=logs/references/vep_gtf_%j.log

# vep_gtf.sh - makes the sorted, bgzipped, indexed copy of the RefSeq GTF that VEP requires.

# Input:  references/genome/hs1.ncbiRefSeq.gtf
# Output: references/genome/hs1.ncbiRefSeq.sorted.gtf.gz (+ .tbi)
# Usage:  sbatch scripts/references/vep_gtf.sh

set -euo pipefail

module load htslib          # bgzip and tabix

GTF=references/genome/hs1.ncbiRefSeq.gtf
GTF_SORTED=references/genome/hs1.ncbiRefSeq.sorted.gtf.gz

if [[ -s "${GTF_SORTED}.tbi" ]]; then
    echo "Sorted GTF already built, skipping"
    exit 0
fi

if [[ ! -s "$GTF" ]]; then
    echo "Missing input: $GTF (run scripts/references/genome.sh first)" >&2
    exit 1
fi

# sort by chromosome, then start, then end; compress; index
grep -v "^#" "$GTF" \
    | sort -t$'\t' -k1,1 -k4,4n -k5,5n \
    | bgzip -c > "$GTF_SORTED"
tabix -p gff "$GTF_SORTED"

echo "Built $GTF_SORTED"