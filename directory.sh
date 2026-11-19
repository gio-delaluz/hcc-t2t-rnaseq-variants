#!/bin/bash

mkdir -p data/metadata  # SRA_Acc_List, SraRunTable.csv, samples.tsv (patient/tumor/normal)
mkdir -p data/fastq     # compressed FASTQs (read-only, delete after alignment)

# references (e.g., annotation files)
mkdir -p references/genome      # T2T FASTA + GTFs
mkdir -p references/indices/star
mkdir -p references/variant     # dbSNP, COSMIC, germline resource
mkdir -p references/liftover    # T2T → GRCh38 chain file
mkdir -p references/scrna       # single-cell references for BayesPrism

# config
mkdir -p config/

# miniconda environment
mkdir -p envs/

# SLURM scripts for pipelines
mkdir -p scripts/references
mkdir -p scripts/data
mkdir -p scripts/qc
mkdir -p scripts/alignment
mkdir -p scripts/counts
mkdir -p scripts/dge
mkdir -p scripts/variant
mkdir -p scripts/deconvolution

# intermediate files (safe to delete)
mkdir -p work/{trimmed,alignment,variant}

# results
mkdir -p results/qc/{fastp, multiqc}     # FastQC/MultiQC, STAR Log.final.out
mkdir -p results/alignment  # sorted + indexed BAMs (delete once DGE and VC done?)
mkdir -p results/counts     # featureCounts matrix input for DGE and deconvolution
mkdir -p results/dge
mkdir -p results/variant/{pon,calls,filtered,lifted,annotated} # filtered and annotated VCFs
mkdir -p results/deconvolution

# log files
mkdir -p logs/references
mkdir -p logs/data
mkdir -p logs/qc
mkdir -p logs/alignment
mkdir -p logs/counts
mkdir -p logs/dge
mkdir -p logs/variant
mkdir -p logs/deconvolution

# each person makes their own directory
mkdir -p analysis/