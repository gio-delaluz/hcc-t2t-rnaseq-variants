#!/bin/bash
#SBATCH --job-name=ref_genome
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --output=logs/references/genome%j.log

# genome.sh - downloads the T2T-CHM13v2.0 genome (UCSC "hs1") and its RefSeq annotation.
#             Both use chr1, chr2, ... names.

# Output: references/genome/hs1.fa (+ .fai)
#         references/genome/hs1.ncbiRefSeq.gtf
#         references/sources.txt (appends URLs, date, checksums)
# Usage: sbatch scripts/references/genome.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

module load samtools

UCSC=https://hgdownload.soe.ucsc.edu/goldenPath/hs1/bigZips
GENOME_URL="$UCSC/hs1.fa.gz"
GTF_URL="$UCSC/genes/hs1.ncbiRefSeq.gtf.gz"

GENOME_DIR=references/genome
SOURCES=references/sources.txt
GENOME="$GENOME_DIR/hs1.fa"
GTF="$GENOME_DIR/hs1.ncbiRefSeq.gtf"

if [[ -s "$GENOME.fai" && -s "$GTF" ]]; then
    echo "genome and annotation already present, skipping"; exit 0
fi

mkdir -p "$GENOME_DIR"

# (1) genome: download, verify checksum, decompress, index
wget -c -nv -O "$GENOME_DIR/hs1.fa.gz" "$GENOME_URL"
wget -nv -O "$GENOME_DIR/md5sum.txt" "$UCSC/md5sum.txt"
(cd "$GENOME_DIR" && grep " hs1.fa.gz$" md5sum.txt | md5sum -c -)

zcat "$GENOME_DIR/hs1.fa.gz" > "$GENOME"
rm "$GENOME_DIR/hs1.fa.gz"
samtools faidx "$GENOME"

# (2) annotation
wget -c -nv -O "$GTF.gz" "$GTF_URL"
zcat "$GTF.gz" > "$GTF"
rm "$GTF.gz"

# documentation
{
    echo "Downloaded: $(date)"
    echo "Genome:     $GENOME_URL"
    echo "Annotation: $GTF_URL"
    md5sum "$GENOME" "$GTF"
    echo
} >> "$SOURCES"