#!/bin/bash

mkdir -p data/metadata  # SRA_Acc_List, SraRunTable.csv, samples.tsv (patient/tumor/normal)
mkdir -p data/fastq     # compressed FASTQs (read-only, delete after alignment)

# references (e.g., annotation files)
mkdir -p references/genome          # T2T-CHM13v2.0 (UCSC hs1) FASTA, Ensembl CHM13 GFF3 + softmasked FASTA for VEP
mkdir -p references/indices/star_t2t
mkdir -p references/variant         # dbSNP v155, 1KGP germline resource and common SNPs (CHM13)

# config
mkdir -p config/

# micromamba environments
mkdir -p envs/

# SLURM scripts for pipelines
mkdir -p scripts/{references,data,qc,alignment,variant}

# intermediate files (safe to delete)
mkdir -p work/{trimmed,alignment,variant}

# intermediate files (safe to delete)
mkdir -p work/{sra,trimmed,alignment}
mkdir -p work/variant/{f1r2,tmp,pon_calls}

# results
mkdir -p results/qc/{fastp,multiqc,star,markdup}
mkdir -p results/alignment                                   # sorted + indexed CRAMs
mkdir -p results/variant/{pon,calls,filtered,annotated,maf}  # panel of normals, filtered + annotated VCFs, MAFs

# figures, logs
mkdir -p figures
mkdir -p logs/{references,data,qc,alignment,variant,pipeline}

# each person makes their own directory
mkdir -p analysis/