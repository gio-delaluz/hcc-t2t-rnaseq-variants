# A short script 
cut -f1 references/genome/hs1.fa.fai
grep -v "^#" references/genome/hs1.ncbiRefSeq.gtf | cut -f1 | sort -u
tabix -l references/variant/chm13v2.0_dbSNPv155.vcf.gz