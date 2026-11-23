#!/bin/bash
#SBATCH --job-name=pon_normals
#SBATCH --array=1
#SBATCH --time=12:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --output=logs/variant/pon_normals_%A_%a.log

# pon_normals.sh - runs Mutect2 on one normal sample by itself (first step of the panel of normals).

# Input:  data/metadata/samples.tsv):  $1 srr   $2 gsm   $3 condition   $4 patient
#         work/variant/<SRR>.recal.bam (normals only, from preprocess.sh)
#         references/genome/hs1.fa (+ .fai, .dict)
# Output: work/variant/pon_calls/<SRR>.vcf.gz (+ .tbi, .stats)
# Usage:  sbatch --array=1-50%10 scripts/variant/pon_normals.sh   (one task per normal)

set -euo pipefail

module load gatk

SAMPLES=data/metadata/samples.tsv
GENOME=references/genome/hs1.fa
GERMLINE=references/variant/1kgp.chm13v2.2504.af_only.vcf.gz
OUTDIR=work/variant/pon_calls
TMP=work/variant/tmp/pon_$SLURM_ARRAY_TASK_ID
JAVA_OPTS="-Xmx12g"

mkdir -p "$OUTDIR" "$TMP"

# list every normal's SRR, then take the Nth one
SRR=$(awk -F'\t' '$3 == "normal" {print $1}' "$SAMPLES" | sed -n "${SLURM_ARRAY_TASK_ID}p")

if [[ -z "$SRR" ]]; then
    echo "No normal sample number $SLURM_ARRAY_TASK_ID in $SAMPLES" >&2
    exit 1
fi

echo "Working on normal $SRR"
echo "Started: $(date)"

BAM="work/variant/${SRR}.recal.bam"
VCF="$OUTDIR/${SRR}.vcf.gz"

# skip if already called
if [[ -s "$VCF" && -s "${VCF}.tbi" ]]; then
    echo "$SRR already called, skipping"
    exit 0
fi

if [[ ! -s "$BAM" ]]; then
    echo "Missing input: $BAM (run preprocess.sh first)" >&2
    exit 1
fi

# (1) call variants in the normal on its own; --max-mnp-distance 0 is required for panels of normals
AF_MISSING=0.0002    # 1/(2N): one allele copy among 2,504 1KGP samples
gatk --java-options "$JAVA_OPTS" Mutect2 \
    -R "$GENOME" \
    -I "$BAM" \
    --germline-resource "$GERMLINE" \
    --af-of-alleles-not-in-resource "$AF_MISSING" \
    --max-mnp-distance 0 \
    --native-pair-hmm-threads "$SLURM_CPUS_PER_TASK" \
    --tmp-dir "$TMP" \
    -O "$VCF"

rm -rf "$TMP"

echo "$SRR normal-only calls complete"
echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"