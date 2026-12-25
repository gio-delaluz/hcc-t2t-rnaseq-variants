#!/bin/bash

# run_vc.sh - runs variant calling as chained SLURM jobs:
#   GATK preprocessing -> GATK Mutect2 normal-only mode -> Create SomaticPanelofNormals -> Paired tumor-normal variant calling -> VEP annotation.

# Note: needs aligned CRAMs (run_alignment.sh + cram.sh) and references (setup_references.sh).
# Usage:  bash scripts/run_vc.sh

set -euo pipefail

N_SAMPLES=$(grep -c . data/metadata/SRR_Acc_List.txt)
N_PATIENTS=$(awk -F'\t' '$3 == "normal"' data/metadata/samples.tsv | wc -l)
PREP_ARRAY="1-${N_SAMPLES}%50"       # 2 CPUs x 50 = 100-core
PATIENT_ARRAY="1-${N_PATIENTS}%50"   # 2 CPUs x 50 = 100-core

GENOME_FAI=references/genome/hs1.fa.fai
GENOME_DICT=references/genome/hs1.dict
GTF_IDX=references/genome/hs1.ncbiRefSeq.sorted.gtf.gz.tbi
DBSNP_IDX=references/variant/chm13v2.0_dbSNPv155.vcf.gz.tbi
GERMLINE_IDX=references/variant/1kgp.chm13v2.2504.af_only.vcf.gz.tbi
COMMON_IDX=references/variant/1kgp.chm13v2.2504.common_snps.vcf.gz.tbi

# check that all references exist
for f in "$GENOME_FAI" "$GENOME_DICT" "$GTF_IDX" "$DBSNP_IDX" "$GERMLINE_IDX" "$COMMON_IDX"; do
    if [[ ! -s "$f" ]]; then
        echo "Missing reference: $f (run setup_references.sh / vep_gtf.sh first)" >&2
        exit 1
    fi
done

submit() { sbatch --parsable --kill-on-invalid-dep=yes "$@"; }

# per sample, preprocess CRAM in GATK (MarkDuplicates -> SplitNCigarReads -> BaseRecalibrator -> ApplyBQSR)
prep=$(submit       --array="$PREP_ARRAY"                                   scripts/variant/preprocess.sh)
multiqc=$(submit    --dependency=afterany:$prep                             scripts/qc/multiqc.sh)

# per normal sample, run GATK Mutect2
normals=$(submit    --array="$PATIENT_ARRAY" --dependency=afterok:$prep     scripts/variant/pon_normals.sh)

# requires all variants calls from GATK Mutect2 normal-only mode 
pon=$(submit        --dependency=afterok:$normals                           scripts/variant/pon.sh)

# per patient: GATK Mutect2 tumor-normal mode, then VEP annotation
call=$(submit       --array="$PATIENT_ARRAY" --dependency=afterok:$pon      scripts/variant/call.sh)
annotate=$(submit   --array="$PATIENT_ARRAY" --dependency=aftercorr:$call   scripts/variant/annotate.sh)

mkdir -p logs/pipeline
LOG="logs/pipeline/variant_$(date +%Y%m%d_%H%M%S).log"

{
    echo "submitted:    $(date)"
    echo "preprocess:   $prep"
    echo "multiqc:      $multiqc"
    echo "pon_normals:  $normals"
    echo "pon:          $pon"
    echo "call:         $call"
    echo "annotate:     $annotate"
} > "$LOG"

echo "All variant calling jobs submitted and IDs saved to $LOG"