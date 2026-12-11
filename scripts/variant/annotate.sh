#!/bin/bash
#SBATCH --job-name=annotate
#SBATCH --array=1
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --output=logs/variant/annotate_%A_%a.log

# annotate.sh - annotates one patient's final somatic calls with VEP, directly on T2T
#               (gene, consequence, protein change, dbSNP rsID) using Ensembl's CHM13 gene
#               annotation. No liftover.
#               The UCSC RefSeq GTF is no longer used here: it has no gene lines, so VEP
#               called every variant intergenic. Ensembl's GFF and FASTA name chromosomes
#               1, 2, ...; the VCFs and dbSNP keep chr1, chr2, ...

# Input:  results/variant/filtered/<patient>.pass.vcf.gz
#         references/genome/chm13.ensembl.genes.gff3.bgz (+ .csi)         from vep_gff.sh
#         references/genome/chm13.ensembl.softmasked.fa.bgz (+ .gzi, .fai) from vep_gff.sh
#         references/variant/chm13v2.0_dbSNPv155.vcf.gz (+ .tbi)
# Output: results/variant/annotated/<patient>.vep.vcf.gz
# Usage:  sbatch --array=1-50%10 scripts/variant/annotate.sh   (task N = patient P0N)

set -euo pipefail

module load vep

GFF=references/genome/chm13.ensembl.genes.gff3.bgz
GENOME=references/genome/chm13.ensembl.softmasked.fa.bgz
DBSNP=references/variant/chm13v2.0_dbSNPv155.vcf.gz
OUTDIR=results/variant/annotated

PATIENT=$(printf "P%02d" "$SLURM_ARRAY_TASK_ID")
IN="results/variant/filtered/${PATIENT}.pass.vcf.gz"
OUT="$OUTDIR/${PATIENT}.vep.vcf.gz"

mkdir -p "$OUTDIR"

echo "Working on $PATIENT"
echo "Started: $(date)"

if [[ -s "$OUT" ]]; then
    echo "$PATIENT already annotated, skipping"
    exit 0
fi

for f in "$IN" "$GENOME" "$GENOME.fai" "$GFF" "$GFF.csi" "$DBSNP"; do
    if [[ ! -s "$f" ]]; then
        echo "Missing input: $f" >&2
        exit 1
    fi
done

# annotate: gene symbol, consequence, HGVS protein change, dbSNP rsID,
# one "most severe" annotation per variant
vep \
    --input_file "$IN" \
    --output_file "$OUT" \
    --vcf --compress_output bgzip \
    --gff "$GFF" \
    --fasta "$GENOME" \
    --custom "$DBSNP",dbSNP,vcf,exact,0,RS \
    --symbol --hgvs --variant_class --canonical \
    --pick \
    --fork "$SLURM_CPUS_PER_TASK" \
    --force_overwrite \
    --no_stats

echo "$PATIENT: $(zcat "$OUT" | grep -vc '^#') variants annotated"
echo "$PATIENT: $(zcat "$OUT" | grep -v '^#' | grep -c 'CSQ=[^|]*|intergenic_variant|') intergenic"
echo "Finished: $(date) (elapsed: $((SECONDS / 60)) min)"