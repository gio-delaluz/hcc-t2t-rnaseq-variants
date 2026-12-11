
# driver genes across all patients
for f in results/variant/annotated/P*.vep.vcf.gz; do
    p=$(basename $f .vep.vcf.gz)
    bcftools +split-vep $f \
        -i 'SYMBOL="TP53" || SYMBOL="CTNNB1" || SYMBOL="DMGDH"' \
        -f "$p\t%CHROM\t%POS\t%REF\t%ALT\t%SYMBOL\t%Consequence\t%HGVSp\t%dbSNP[\t%SAMPLE:%DP:%AF]\n" \
        2> /dev/null
done

for f in results/variant/annotated/P*.vep.vcf.gz; do
    p=$(basename $f .vep.vcf.gz)
    bcftools +split-vep $f \
        -i 'SYMBOL="TP53" || SYMBOL="PTK2"' \
        -f "$p\t%CHROM\t%POS\t%REF\t%ALT\t%SYMBOL\t%Consequence\t%HGVSp\t%dbSNP[\t%SAMPLE:%DP:%AF]\n" \
        2> /dev/null
done

# identify which SRR is tumor
bcftools view -h results/variant/annotated/P01.vep.vcf.gz | grep _sample=

# Genes mutated in the most patients (protein-changing calls only)
# Output: number of patients who have a protein-changing call in that gene.
for f in results/variant/annotated/P*.vep.vcf.gz; do
    p=$(basename $f .vep.vcf.gz)
    bcftools +split-vep $f -s all:missense+ -f "$p\t%SYMBOL\n"
done | sort -u | cut -f2 | sort | uniq -c | sort -rn | head -20

# Calls per patient
for f in results/variant/annotated/P*.vep.vcf.gz; do
    echo -e "$(basename $f .vep.vcf.gz)\t$(bcftools view -H $f | wc -l)"
done


GENE="AKR1D1"
sum = 0
for file in results/variant/annotated/*.vcf.gz; do
	match = $(bcftools +split-vep -f '%SYMBOL' -d results/variant/annotated/ "$file" | grep -m 1 "$GENE")
	if ((match)); then
        sum = $((count + match))
done

echo "At least one mutation for $(gene) occurred in $(sum) / 50 patients"


for f in results/variant/annotated/P*.vep.vcf.gz; do
	bcftools +split-vep $f \
        -i 'SYMBOL="AKR1D1" || SYMBOL="BHMT2" || SYMBOL="CPS1" || SYMBOL="DMGDH" || SYMBOL="HPD" || SYMBOL="IDO2"' \
        -f "%SYMBOL" \
        2> /dev/null
done
