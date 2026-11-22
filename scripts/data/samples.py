import pandas as pd

"""
Creates data/metadata/samples.tsv (srr | gsm | condition | patient)
"""

runs = pd.read_csv("data/metadata/SraRunTable.csv", encoding="utf-8-sig")
samples = runs[["Run", "GEO_Accession (exp)"]].sort_values("GEO_Accession (exp)")
samples.columns = ["srr", "gsm"]

# sorted GSMs: first 50 = normals for patients 1-50, last 50 = tumors in the same order
samples["condition"] = ["normal"] * 50 + ["tumor"] * 50
samples["patient"] = [f"P{i:02d}" for i in range(1, 51)] * 2

samples.to_csv("data/metadata/samples.tsv", sep="\t", index=False)