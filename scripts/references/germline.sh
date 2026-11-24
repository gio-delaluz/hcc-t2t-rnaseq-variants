#!/bin/bash
#SBATCH --job-name=ref_germline
#SBATCH --time=08:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem=8G
#SBATCH --output=logs/references/germline_%j.log

# germline.sh - builds Mutect2's germline resource from the native T2T 1KGP callset
#               (2,504 unrelated samples, biallelic records), keeping only allele frequencies.

# Temporary: references/variant/1KGP.CHM13v2.0...biallelic.2504.bcf.gz (+ .csi), deleted at the end

# Output: references/variant/1kgp.chm13v2.2504.af_only.vcf.gz (+ .tbi)       --germline-resource
#         references/variant/1kgp.chm13v2.2504.common_snps.vcf.gz (+ .tbi)   GetPileupSummaries
#         references/sources.txt (appends URL, date, checksums)

# Usage:  sbatch scripts/references/germline.sh

eval "$(micromamba shell hook -s bash)"
micromamba activate liver

set -euo pipefail

module load samtools
module load htslib
module load bcftools

KGP=https://s3-us-west-2.amazonaws.com/human-pangenomics/T2T/CHM13/assemblies/variants/1000_Genomes_Project/chm13v2.0/Phased_SHAPEIT5_v1.1
FILE=1KGP.CHM13v2.0.whole_genome.recalibrated.snp_indel.pass.phased.native_maps.biallelic.2504.bcf.gz

VARIANT_DIR=references/variant
SOURCES=references/sources.txt
RAW="$VARIANT_DIR/$FILE"
AF_ONLY="$VARIANT_DIR/1kgp.chm13v2.2504.af_only.vcf.gz"
COMMON="$VARIANT_DIR/1kgp.chm13v2.2504.common_snps.vcf.gz"

if [[ -s "${COMMON}.tbi" && -s "${AF_ONLY}.tbi" ]]; then
    echo "germline resource already present, skipping"; exit 0
fi

mkdir -p "$VARIANT_DIR"

echo "(1) downloading: $(date)"
wget -c -nv -O "$RAW" "$KGP/$FILE"
wget -c -nv -O "${RAW}.csi" "$KGP/${FILE}.csi"

echo "(2) computing AF, then dropping genotypes and all other INFO fields: $(date)"
bcftools +fill-tags "$RAW" -Ou --threads "$SLURM_CPUS_PER_TASK" -- -t AF \
    | bcftools view -G -Ou \
    | bcftools annotate -x '^INFO/AF' -Oz -o "$AF_ONLY" --threads "$SLURM_CPUS_PER_TASK"
tabix -p vcf "$AF_ONLY"

echo "(3) extracting common biallelic SNPs for contamination estimates: $(date)"
bcftools view -v snps -i 'AF >= 0.05 && AF <= 0.2' "$AF_ONLY" -Oz -o "$COMMON"
tabix -p vcf "$COMMON"

echo "(4) recording sources: $(date)"
{
    echo "Downloaded: $(date)"
    echo "1KGP T2T:   $KGP/$FILE"
    md5sum "$AF_ONLY" "$COMMON"
    echo
} >> "$SOURCES"

# check chromosome names
bcftools view -h "$KGP/$FILE" | grep "^##contig" | head -3

echo "Sites in germline resource: $(bcftools index -n "$AF_ONLY")"
echo "Common SNPs: $(bcftools index -n "$COMMON")"

rm -f "$RAW" "${RAW}.csi"
echo "Sucessfully remove raw phased panel: $RAW"