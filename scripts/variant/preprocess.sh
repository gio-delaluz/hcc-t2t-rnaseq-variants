#!/bin/bash
#SBATCH --job-name=preprocess_vc
#SBATCH --array=1
#SBATCH --time=08:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem=30G
#SBATCH --output=logs/variant/preprocess_%A_%a.log

# preprocess.sh - prepares one sample's aligned CRAM for Mutect2:
#                 MarkDuplicates -> SplitNCigarReads -> BaseRecalibrator -> ApplyBQSR.

# Input:  data/metadata/SRR_Acc_List.txt
#         results/alignment/<SRR>.aligned.sorted.cram (+ .crai)
#         references/genome/hs1.fa (+ .fai, .dict)   required to read and write CRAM
#         references/variant/chm13v2.0_dbSNPv155.vcf.gz (+ .tbi)
# Output: work/variant/<SRR>.recal.cram (+ .crai)    input to Mutect2
#         work/variant/<SRR>.recal_table             base recalibration model record
#         results/qc/markdup/<SRR>.markdup_metrics.txt
# Temporary: work/variant/<SRR>.{markdup,split}.bam and work/variant/tmp/<SRR>/
#            (each deleted once the next step succeeds)
# Usage:  sbatch scripts/variant/preprocess.sh

set -euo pipefail

module load gatk
module load samtools

ACC_LIST=data/metadata/SRR_Acc_List.txt
GENOME=references/genome/hs1.fa
DBSNP=references/variant/chm13v2.0_dbSNPv155.vcf.gz
WORK=work/variant
QCDIR=results/qc/markdup
JAVA_OPTS="-Xmx24g -XX:ParallelGCThreads=2"

SRR=$(awk "NR == $SLURM_ARRAY_TASK_ID" "$ACC_LIST")

# out of range check for accession number
if [[ -z "$SRR" ]]; then
    echo "No accession on line $SLURM_ARRAY_TASK_ID of $ACC_LIST" >&2
    exit 1
fi

TMP="$WORK/tmp/$SRR"
mkdir -p "$WORK" "$QCDIR" "$TMP"

echo "Working on $SRR"
echo "Started: $(date)"

IN_CRAM="results/alignment/${SRR}.aligned.sorted.cram"
MARKDUP="$WORK/${SRR}.markdup.bam"
SPLIT="$WORK/${SRR}.split.bam"
TABLE="$WORK/${SRR}.recal_table"
RECAL="$WORK/${SRR}.recal.cram"

# check if cram and references exist
for f in "$IN_CRAM" "$GENOME" "${GENOME%.fa}.dict" "$DBSNP" "${DBSNP}.tbi"; do
    if [[ ! -s "$f" ]]; then
        echo "Missing or empty input: $f" >&2
        exit 1
    fi
done

# skip if already processed
if [[ -s "$RECAL" && -s "${RECAL}.crai" ]]; then
    echo "$SRR already prepared, skipping"
    exit 0
fi

# (1) flags duplicates
gatk --java-options "$JAVA_OPTS" MarkDuplicates \
    -I "$IN_CRAM" \
    -R "$GENOME" \
    -O "$MARKDUP" \
    -M "$QCDIR/${SRR}.markdup_metrics.txt" \
    --TMP_DIR "$TMP" \
    --CREATE_INDEX true

# (2) split reads at exon junctions
gatk --java-options "$JAVA_OPTS" SplitNCigarReads \
    -R "$GENOME" \
    -I "$MARKDUP" \
    --tmp-dir "$TMP" \
    -O "$SPLIT"

rm -f "$MARKDUP" "${MARKDUP%.bam}.bai"

# (3) learn base-quality errors, masking known variant sites
gatk --java-options "$JAVA_OPTS" BaseRecalibrator \
    -R "$GENOME" \
    -I "$SPLIT" \
    --known-sites "$DBSNP" \
    --tmp-dir "$TMP" \
    -O "$TABLE"

# (4) apply the corrections
gatk --java-options "$JAVA_OPTS" ApplyBQSR \
    -R "$GENOME" \
    -I "$SPLIT" \
    --bqsr-recal-file "$TABLE" \
    --create-output-bam-index false \
    --tmp-dir "$TMP" \
    -O "$RECAL"

samtools index "$RECAL"
samtools quickcheck "$RECAL"
rm -f "$SPLIT" "${SPLIT%.bam}.bai"
rm -rf "$TMP"

echo "$SRR successfully processed and ready for variant calling"
echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"