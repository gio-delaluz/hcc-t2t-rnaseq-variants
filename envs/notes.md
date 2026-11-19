To see existing packages on cluster

```bash
module avail
```


```bash
conda remove -n liver --all
conda create -n liver --override-channels -c conda-forge -c bioconda --file envs/liver.txt
fastqc --version; fastp --version; multiqc --version; prefetch --version
```

The cluster's conda is super slow at resolving package conflicts, which may be a problem when it comes to specific 

```bash
cat /etc/os-release
"${SHELL}" <(curl -L micro.mamba.pm/install.sh)
```


Answer the prompts exactly like this:

| Prompt                                      | What to do                                                 |
| ------------------------------------------- | ---------------------------------------------------------- |
| Micromamba binary folder?`[~/.local/bin]` | Press '**Enter'**                                    |
| Init shell (bash)?`[Y/n]`                 | Type '**Y'**                                         |
| Configure conda-forge?`[Y/n]`             | Type '**Y'**                                         |
| Prefix location?`[~/micromamba]`          | Press '**Enter'** (do **not** type `y` here) |


```bash
source ~/.bashrc
micromamba --version
micromamba info        # "base environment" should end in /micromamba
```


```bash
micromamba create -f envs/environment.yaml -y
```


```bash
micromamba activate liver
fastqc --version
fastp --version
multiqc --version
prefetch --version
```


SRA Toolkit won't download anything until it has been configured once

```bash
micromamba activate liver
vdb-config --interactive
```
