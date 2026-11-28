#!/bin/bash
#SBATCH --job-name=mutect2
#SBATCH --array=1
#SBATCH --time=8:00:00
#SBATCH --cpus-per-task=2
#SBATCH --mem=10G
#SBATCH --output=logs/variant/call_%A_%a.log

# call.sh - somatic calling for one patient: tumor vs matched normal with Mutect2,
#           read-orientation model, contamination estimate, FilterMutectCalls,
#           then the reference paper's thresholds (PASS, TLOD > 6.3, depth >= 14 tumor / >= 8 normal).

# Input:  data/metadata/samples.tsv
#         work/variant/<SRR>.recal.cram (+ .crai) (this patient's tumor and normal)
#         results/variant/pon/pon.vcf.gz
#         references/genome/hs1.fa (+ .fai, .dict)   required to read CRAM
#         references/variant/1kgp.chm13v2.2504.af_only.vcf.gz (+ .tbi)          germline resource
#         references/variant/1kgp.chm13v2.2504.common_snps.vcf.gz (+ .tbi)      contamination sites
# Output: results/variant/filtered/<patient>.filtered.vcf.gz (+ .tbi)           all candidates, labeled
#         results/variant/filtered/<patient>.pass.vcf.gz (+ .tbi)               final call set
#         work/variant/f1r2/<patient>.orientation.tar.gz
#         work/variant/f1r2/<patient>.{contamination,segments}.table
# Temporary: results/variant/calls/<patient>.unfiltered.vcf.gz (+ .tbi, .stats),
#            work/variant/f1r2/<patient>.f1r2.tar.gz, work/variant/tmp/call_<patient>/
#            (deleted once filtering succeeds)

set -euo pipefail

module load gatk
module load bcftools

# samples.tsv columns (fixed order, from make_samples.py):  $1 srr  $2 gsm  $3 condition  $4 patient
SAMPLES=data/metadata/samples.tsv
GENOME=references/genome/hs1.fa
GERMLINE=references/variant/1kgp.chm13v2.2504.af_only.vcf.gz
COMMON=references/variant/1kgp.chm13v2.2504.common_snps.vcf.gz
PON=results/variant/pon/pon.vcf.gz
CALLS=results/variant/calls
FILTERED=results/variant/filtered
F1R2=work/variant/f1r2
JAVA_OPTS="-Xmx8g -XX:ParallelGCThreads=1"
AF_MISSING=0.0002    # 1/(2N): one allele copy among 2,504 1KGP samples

PATIENT=$(printf "P%02d" "$SLURM_ARRAY_TASK_ID")
TMP=work/variant/tmp/call_$PATIENT
mkdir -p "$CALLS" "$FILTERED" "$F1R2" "$TMP"

# find this patient's tumor and normal SRRs
TUMOR=$(awk -F'\t' -v p="$PATIENT" '$4 == p && $3 == "tumor"  {print $1}' "$SAMPLES")
NORMAL=$(awk -F'\t' -v p="$PATIENT" '$4 == p && $3 == "normal" {print $1}' "$SAMPLES")

if [[ -z "$TUMOR" || -z "$NORMAL" ]]; then
    echo "$PATIENT: missing tumor ($TUMOR) or normal ($NORMAL) in $SAMPLES" >&2
    exit 1
fi

echo "Working on $PATIENT: tumor $TUMOR, normal $NORMAL"
echo "Started: $(date)"

UNFILTERED="$CALLS/${PATIENT}.unfiltered.vcf.gz"
FILTERED_VCF="$FILTERED/${PATIENT}.filtered.vcf.gz"
PASSED="$FILTERED/${PATIENT}.pass.vcf.gz"

# skip if already done
if [[ -s "$PASSED" && -s "${PASSED}.tbi" ]]; then
    echo "$PATIENT already called, skipping"
    exit 0
fi

# make sure all inputs exist
for f in "work/variant/${TUMOR}.recal.cram" "work/variant/${NORMAL}.recal.cram" \
         "$PON" "$GERMLINE" "$COMMON"; do
    if [[ ! -s "$f" ]]; then
        echo "Missing input: $f" >&2
        exit 1
    fi
done

# (1) tumor vs matched normal; -normal takes the normal's read-group sample name (its SRR)
gatk --java-options "$JAVA_OPTS" Mutect2 \
    -R "$GENOME" \
    -I "work/variant/${TUMOR}.recal.cram" \
    -I "work/variant/${NORMAL}.recal.cram" \
    -normal "$NORMAL" \
    --germline-resource "$GERMLINE" \
    --af-of-alleles-not-in-resource "$AF_MISSING" \
    --panel-of-normals "$PON" \
    --f1r2-tar-gz "$F1R2/${PATIENT}.f1r2.tar.gz" \
    --native-pair-hmm-threads "$SLURM_CPUS_PER_TASK" \
    --tmp-dir "$TMP" \
    -O "$UNFILTERED"

# (2) learn read-orientation artifacts from the f1r2 data
gatk --java-options "$JAVA_OPTS" LearnReadOrientationModel \
    -I "$F1R2/${PATIENT}.f1r2.tar.gz" \
    -O "$F1R2/${PATIENT}.orientation.tar.gz"

# (3) measure allele counts at common SNPs in the tumor and the normal
for SRR in "$TUMOR" "$NORMAL"; do
    gatk --java-options "$JAVA_OPTS" GetPileupSummaries \
        -I "work/variant/${SRR}.recal.cram" \
        -R "$GENOME" \
        -V "$COMMON" \
        -L "$COMMON" \
        --tmp-dir "$TMP" \
        -O "$TMP/${SRR}.pileups.table"
done

# (4) estimate cross-sample contamination in the tumor, using its matched normal
gatk --java-options "$JAVA_OPTS" CalculateContamination \
    -I "$TMP/${TUMOR}.pileups.table" \
    -matched "$TMP/${NORMAL}.pileups.table" \
    --tumor-segmentation "$F1R2/${PATIENT}.segments.table" \
    -O "$F1R2/${PATIENT}.contamination.table"

# (5) apply Mutect2's filters; passing variants are marked PASS, others get a filter label
gatk --java-options "$JAVA_OPTS" FilterMutectCalls \
    -R "$GENOME" \
    -V "$UNFILTERED" \
    --ob-priors "$F1R2/${PATIENT}.orientation.tar.gz" \
    --contamination-table "$F1R2/${PATIENT}.contamination.table" \
    --tumor-segmentation "$F1R2/${PATIENT}.segments.table" \
    --tmp-dir "$TMP" \
    -O "$FILTERED_VCF"

# (6) paper's extra thresholds: PASS only, TLOD > 6.3, depth >= 14 in tumor and >= 8 in normal
#     FORMAT/DP[n] refers to the nth sample in the VCF (counting from 0), so look up each position
T_IDX=$(( $(bcftools query -l "$FILTERED_VCF" | grep -nx "$TUMOR"  | cut -d: -f1) - 1 ))
N_IDX=$(( $(bcftools query -l "$FILTERED_VCF" | grep -nx "$NORMAL" | cut -d: -f1) - 1 ))

bcftools view \
    -f PASS \
    -i "INFO/TLOD > 6.3 && FORMAT/DP[$T_IDX] >= 14 && FORMAT/DP[$N_IDX] >= 8" \
    -Oz -o "$PASSED" \
    "$FILTERED_VCF"
bcftools index -t "$PASSED"

rm -f "$F1R2/${PATIENT}.f1r2.tar.gz"
rm -f "$UNFILTERED" "${UNFILTERED}.tbi" "${UNFILTERED}.stats"
rm -rf "$TMP"

echo "$PATIENT: $(bcftools view -H -f PASS "$FILTERED_VCF" | wc -l) PASS after FilterMutectCalls"
echo "$PATIENT: $(bcftools view -H "$PASSED" | wc -l) after paper's thresholds"
echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"