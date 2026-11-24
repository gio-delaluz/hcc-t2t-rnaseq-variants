#!/bin/bash
#SBATCH --job-name=ref_dbsnp
#SBATCH --time=04:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --output=logs/references/dbsnp%j.log

# dbSNP.sh - downloads dbSNP 155 lifted to T2T-CHM13v2.0 (chr names) and its index.

# Output: references/variant/chm13v2.0_dbSNPv155.vcf.gz (+ .tbi)
#         references/sources.txt (appends URL, date, checksum)
# Usage: sbatch scripts/references/dbSNP.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

T2T=https://s3-us-west-2.amazonaws.com/human-pangenomics/T2T/CHM13/assemblies/annotation/liftover
DBSNP_URL="$T2T/chm13v2.0_dbSNPv155.vcf.gz"

VARIANT_DIR=references/variant
SOURCES=references/sources.txt
DBSNP="$VARIANT_DIR/chm13v2.0_dbSNPv155.vcf.gz"

if [[ -s "$DBSNP" && -s "${DBSNP}.tbi" ]]; then
    echo "dbSNP already present, skipping"; exit 0
fi

mkdir -p "$VARIANT_DIR"

# download dbSNP and its index
wget -c -q -O "$DBSNP" "$DBSNP_URL"
wget -c -q -O "${DBSNP}.tbi" "${DBSNP_URL}.tbi"

# documentation
{
    echo "Downloaded: $(date)"
    echo "dbSNP:      $DBSNP_URL"
    md5sum "$DBSNP"
    echo
} >> "$SOURCES"