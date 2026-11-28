#!/bin/bash
#SBATCH --job-name=pon
#SBATCH --time=4:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem=32G
#SBATCH --output=logs/variant/pon_%j.log

# pon.sh - combines the normal-only calls into a panel of normals
#          (sites seen in 2 or more normals; likely germline sites are excluded by default).

# Input:  work/variant/pon_calls/<SRR>.vcf.gz (all normals, from pon_normals.sh)
#         references/genome/hs1.fa (+ .fai, .dict)
# Output: results/variant/pon/pon.vcf.gz (+ .tbi)
# Usage:  sbatch scripts/variant/pon.sh

set -euo pipefail

module load gatk

GENOME=references/genome/hs1.fa
CALLS=work/variant/pon_calls
OUTDIR=results/variant/pon
TMP=work/variant/tmp/pon
WORKSPACE="$TMP/pon_db"
JAVA_OPTS="-Xmx24g"

# GenomicsDBImport requires its own workspace
rm -rf "$TMP"
mkdir -p "$OUTDIR" "$TMP"

# (1) one "-V <file>" argument per normal VCF
VCF_ARGS=()
for vcf in "$CALLS"/*.vcf.gz; do
    VCF_ARGS+=(-V "$vcf")
done
echo "Building panel from $(( ${#VCF_ARGS[@]} / 2 )) normals"
echo "Started: $(date)"

# (2) GenomicsDBImport needs regions (-L); use every chromosome in the genome
cut -f1 "${GENOME}.fai" > "$TMP/chromosomes.list"

# (3) combine the normal calls into one database
gatk --java-options "$JAVA_OPTS" GenomicsDBImport \
    -R "$GENOME" \
    -L "$TMP/chromosomes.list" \
    --genomicsdb-workspace-path "$WORKSPACE" \
    --tmp-dir "$TMP" \
    "${VCF_ARGS[@]}"

# (4) build the panel: keep sites present in 2 or more normals
gatk --java-options "$JAVA_OPTS" CreateSomaticPanelOfNormals \
    -R "$GENOME" \
    -V "gendb://$WORKSPACE" \
    -O "$OUTDIR/pon.vcf.gz"

rm -rf "$TMP"

echo "Panel of normals: $OUTDIR/pon.vcf.gz"
echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"