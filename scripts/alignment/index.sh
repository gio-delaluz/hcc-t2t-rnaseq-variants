#!/bin/bash
#SBATCH --job-name=star_index
#SBATCH --time=04:00:00
#SBATCH --cpus-per-task=24
#SBATCH --mem=64G
#SBATCH --output=logs/references/star_index%j.log

# index.sh - builds the STAR index for T2T-CHM13v2.0 (UCSC hs1) with RefSeq annotation.

# Input: references/genome/hs1.fa
#        references/genome/hs1.ncbiRefSeq.gtf
# Output: references/indices/star_t2t/
# Usage: sbatch scripts/alignment/index.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

GENOME=references/genome/hs1.fa
GTF=references/genome/hs1.ncbiRefSeq.gtf
INDEX=references/indices/star_t2t

mkdir -p "$INDEX"

module load star

STAR --version

STAR \
    --runMode genomeGenerate \
    --runThreadN "$SLURM_CPUS_PER_TASK" \
    --genomeDir "$INDEX" \
    --genomeFastaFiles "$GENOME" \
    --sjdbGTFfile "$GTF" \
    --sjdbOverhang 149 \
    --limitGenomeGenerateRAM 60000000000 \
    --outFileNamePrefix logs/references/star_index_