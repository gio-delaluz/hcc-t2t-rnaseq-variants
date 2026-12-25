# A Transcriptomic Reanalysis of Paired Hepatocellular Carcinoma Tumor and Peritumor Liver Tissue
 
There is an abundance of public repositories containing functional genomic datasets, especially archived bulk RNA-seq cohorts with unrealized potential to apply modern methods to drive new insights. This project reanalyzes a 2016 study of 50 hepatocellular carcinoma (HCC) patients with paired tumor and peritumor liver tissue (Liu et al. 2016, GEO [GSE77314](https://www.ncbi.nlm.nih.gov/geo/query/acc.cgi?acc=GSE77314)), using a complete reference genome (T2T-CHM13) and modern pipelines for differential gene expression (DGE) and somatic variant calling (SVC).
 
📄 **[Read the paper](paper/paper.pdf)**
 
## Aims
 
1. Does a modern DGE pipeline reproduce the metabolic genes found in the original study?
2. Can known HCC driver mutations be recovered from SVC?
3. Are the metabolic genes explained by somatic mutations?
 
## Key Findings
 
- **DGE reproduced all six significantly downregulated metabolic genes**, and recovered the same metabolic processes with an unbiased GO enrichment.
- **SVC recovered canonical driver mutations** in TP53 and CTNNB1 in 12% (6/50) and 10% (5/50) of patients, including TP53 R249S, associated with aflatoxin exposure.
- **The six metabolic genes carried somatic mutations in 0–4% of patients**, compared with the original study's 8–56% combined mutation and loss of heterozygosity (LOH) rates. Revealed Liu at al.'s (2016) metric is biased by LOH (genetic component).
- **RNA-specific artifacts**: ~28% of SNVs were attributable to RNA editing rather than somatic mutation, and 13% of calls were indels of 20 bp or more, excluded as likely splicing artifacts.

## Pipeline
![Pipeline overview](figures/pipeline/pipeline_overview.svg)

## Somatic Variant Calling
![Somatic variant calling pipeline](figures/pipeline/svc_pipeline.svg)

The SVC pipeline is adapted from Kashyap et al. (2026). The modifications included a two-pass STAR alignment and 1000 Genomes Project (1kGP) population germline allele frequency (AF) resource of 2504 unrelated individuals. We also used their call filters, which required a tumor log-odds (TLOD) score above 6.3 and a minimum read coverage of 14 in tumor and 8 in the matched normal. Our implementation runs every stage as a SLURM job array, chained with dependencies so the full pipeline is automated end-to-end. Our implementation runs every stage as a SLURM job array, chained with dependencies so the full pipeline is automated end-to-end.

## Reproducibility
Built for the University of Rochester BlueHive cluster (SLURM, environment modules). The bulk RNA-seq data used is publicly available in the NCBI GEO repository (Accession ID: GSE77314).

```bash
bash directory.sh
bash scripts/references/setup_references.sh
bash scripts/run_alignment.sh
bash scripts/run_vc.sh
bash scripts/variant/vcf2maf.sh
```

 ## Implementation Notes
 
- **VEP initially annotated all 6381 calls as intergenic**, because the UCSC RefSeq GTF were missing `gene` feature lines. Switching to Ensembl's CHM13 GFF3 resolved the issue.
- **Storage** was optimized by converting BAM → CRAM files. Only CRAMs and VCFs were saved by the end of execution.
- **SVC Runtime** was reduced from over 48 hours to less than 24 hours by optimizing SLURM resource allocation to run 50 patients concurrently at 2 CPUs each. Parts of GATK Mutect2 are not parallelizable.

## Credits

**Preprocessing:** Caden, Giovanni, Mallory, Tyler <br>
**Somatic Variant Calling Pipeline:** Giovanni <br>
**COSMIC Analysis:** Caden <br>
**Differential Gene Expression Analysis:** Tyler & Mallory <br>

## References
 
Liu G, Hou G, Li L, Li Y, Zhou W, Liu L. Potential diagnostic and prognostic marker dimethylglycine dehydrogenase (DMGDH) suppresses hepatocellular carcinoma metastasis in vitro and in vivo. *Oncotarget* 7(22):32607–32616 (2016). [doi:10.18632/oncotarget.8927](https://doi.org/10.18632/oncotarget.8927)
 
Kashyap P, Ahirwar DK, Yadav P. Improved somatic mutation profiling in small-cell lung cancer using RNA-sequencing and the T2T-CHM13 genome reference. *Computational Biology and Chemistry* 121:108874 (2026). [doi:10.1016/j.compbiolchem.2025.108874](https://doi.org/10.1016/j.compbiolchem.2025.108874)
 
Full references are in the [paper](paper/paper.pdf).
