#!/bin/bash
#SBATCH --job-name=vcf2maf
#SBATCH --array=1
#SBATCH --time=00:30:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --output=logs/variant/vcf2maf_%A_%a.log

# vcf2maf.sh - converts an existing patient's VEP annotated VCF file → MAF format

# Input:    results/variant/annotated/<patient>.vep.vcf.gz
#           references/genome/hs1.fa (+ .fai)   to match VCF chromosome names (i.e., chr1)

# Output:   results/variant/maf/<patient>.maf

# Usage:    sbatch --array=1 scripts/variant/vcf2maf.sh         (single patient test)
#           sbatch --array=2-50%10 scripts/variant/vcf2maf.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate vcf2maf
module load bcftools

set -euo pipefail

GENOME=references/genome/hs1.fa
VCF_DIR=results/variant/annotated
OUT_DIR=results/variant/maf

PATIENT=$(printf "P%02d" "$SLURM_ARRAY_TASK_ID")
IN="$VCF_DIR/${PATIENT}.vep.vcf.gz"
OUT="$OUT_DIR/${PATIENT}.maf"
TMP=work/variant/tmp/vcf2maf_$PATIENT

mkdir -p "$VCF_DIR" "$OUT_DIR" "$TMP"

echo "Working on $PATIENT"
echo "Started: $(date)"

if [[ -s "$OUT" ]]; then
    echo "$PATIENT already converted, skipping"
    exit 0
fi

for f in "$IN" "$GENOME" "$GENOME.fai"; do
    if [[ ! -s "$f" ]]; then
        echo "Missing input: $f" >&2
        exit 1
    fi
done

NORMAL_SRR="$(bcftools view -h "$IN" | grep "^##normal_sample=" | awk -F'=' '{print $2}')"
TUMOR_SRR="$(bcftools view -h "$IN" | grep "^##tumor_sample=" | awk -F'=' '{print $2}')"

if [[ -z "$TUMOR_SRR" || -z "$NORMAL_SRR" ]]; then
    echo "$PATIENT: tumor or normal SRR not found" >&2
    exit 1
fi

echo "$PATIENT: tumor $TUMOR_SRR, normal $NORMAL_SRR"

# temporarily decompress BGZF VCF file 
VCF="$TMP/${PATIENT}.vep.vcf"
bgzip -d -c "$IN" > "$VCF"

vcf2maf.pl \
    --input-vcf "$VCF" \
    --output-maf "$OUT" \
    --inhibit-vep \
    --ref-fasta "$GENOME" \
    --normal-id "${PATIENT}_Normal" \
    --tumor-id "${PATIENT}_Tumor" \
    --vcf-normal-id "$NORMAL_SRR" \
    --vcf-tumor-id "$TUMOR_SRR" \
    --ncbi-build CHM13v2.0 \
    --retain-ann dbSNP \
    --retain-fmt AF \
    --tmp-dir "$TMP"

if [[ ! -s "$OUT" ]]; then
    echo "$PATIENT: MAF not written to $OUT, keeping $TMP for debugging" >&2
    exit 1
fi

rm -rf "$TMP"

echo "$PATIENT: $(grep -v '^#' "$OUT" | tail -n +2 | wc -l) variants in MAF"
echo "$PATIENT: $(zcat "$IN" | grep -vc '^#') variants in VCF"
echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"