#!/bin/bash
#SBATCH --job-name=align
#SBATCH --array=1
#SBATCH --time=04:00:00
#SBATCH --cpus-per-task=24
#SBATCH --mem=60G
#SBATCH --output=logs/alignment/align_%A_%a.log   # MainArrayJobID_TaskIndex.log


# align.sh - two-pass STAR alignment of one sample's trimmed reads to T2T-CHM13v2.0 (UCSC hs1).
#            BAM supports both DGE and variant calling (GATK Mutect2).
#
# Input:  data/metadata/SRR_Acc_List.txt
#         work/trimmed/<SRR>_{1,2}.trimmed.fastq.gz
#         references/indices/star_t2t/ (built by index.sh)
# Output: results/alignment/<SRR>.aligned.sorted.bam (+ .bai)
#         results/qc/star/<SRR>_Log.final.out, _SJ.out.tab
#         work/alignment/<SRR>_* (other STAR logs and temp files)
#
# Usage (run from the project root):
#   mkdir -p logs/alignment
#   sbatch scripts/alignment/align.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

module load star
module load samtools

ACC_LIST=data/metadata/SRR_Acc_List.txt
INDIR=work/trimmed
INDEX=references/indices/star_t2t
WORK=work/alignment
OUTDIR=results/alignment
QCDIR=results/qc/star

mkdir -p "$WORK" "$OUTDIR" "$QCDIR"

SRR=$(awk "NR == $SLURM_ARRAY_TASK_ID" "$ACC_LIST")

echo "Working on $SRR"
echo "Started: $(date)"

READ1="$INDIR/${SRR}_1.trimmed.fastq.gz"
READ2="$INDIR/${SRR}_2.trimmed.fastq.gz"
BAM="$OUTDIR/${SRR}.aligned.sorted.bam"

# skip if this sample is already fully processed (aligned and converted to CRAM)
if [[ -s "results/alignment/${SRR}.aligned.sorted.cram" ]]; then
    echo "$SRR already aligned (CRAM exists), skipping"
    exit 0
fi

# skip samples that were already aligned
if [[ -s "$BAM" ]]; then
    if [[ ! -s "${BAM}.bai" ]]; then
        echo "$SRR aligned but not indexed, indexing"
        samtools index "$BAM"
    fi
    echo "$SRR already aligned, skipping"
    exit 0
fi

# make sure the trimmed reads and the index exist
for f in "$READ1" "$READ2" "$INDEX/SA"; do
    if [[ ! -s "$f" ]]; then
        echo "Missing or empty input: $f" >&2
        exit 1
    fi
done

# cleared failed STAR runs
rm -rf "$WORK/${SRR}_"*

# (1) two-pass alignment with support for variant calling
STAR \
    --runThreadN "$SLURM_CPUS_PER_TASK" \
    --genomeDir "$INDEX" \
    --readFilesIn "$READ1" "$READ2" \
    --readFilesCommand zcat \
    --twopassMode Basic \
    --outSAMtype BAM SortedByCoordinate \
    --limitBAMsortRAM 10000000000 \
    --outSAMattrRGline ID:"$SRR" SM:"$SRR" PL:ILLUMINA LB:"$SRR" \
    --outSAMattributes NH HI AS nM NM MD \
    --outSAMmapqUnique 60 \
    --outSAMunmapped Within \
    --outFilterType BySJout \
    --outFilterMultimapNmax 20 \
    --alignSJoverhangMin 8 \
    --alignSJDBoverhangMin 1 \
    --outFilterMismatchNmax 999 \
    --outFilterMismatchNoverReadLmax 0.04 \
    --alignIntronMin 20 \
    --alignIntronMax 1000000 \
    --alignMatesGapMax 1000000 \
    --outFileNamePrefix "$WORK/${SRR}_"

# (2) move the BAM into results and index it
mv "$WORK/${SRR}_Aligned.sortedByCoord.out.bam" "$BAM"
samtools index "$BAM"

#  documentation save mapping stats, and splice junctions
cp "$WORK/${SRR}_Log.final.out"      "$QCDIR/${SRR}_Log.final.out"
cp "$WORK/${SRR}_SJ.out.tab"         "$QCDIR/${SRR}_SJ.out.tab"

# quick check
grep -E "Uniquely mapped reads %|Mismatch rate per base" "$QCDIR/${SRR}_Log.final.out"

# cleanup
samtools quickcheck "$BAM" # check if BAM is intact before deletion

rm -f "$READ1" "$READ2"
rm -rf "$WORK/${SRR}__STARgenome" "$WORK/${SRR}__STARpass1"

echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"
echo "$SRR successfully aligned"