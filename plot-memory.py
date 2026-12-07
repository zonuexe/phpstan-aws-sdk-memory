#!/usr/bin/env python3
"""Plot results/sdk-memory.csv."""

import csv
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parent
csv_path = ROOT / "results" / "sdk-memory.csv"
png_path = ROOT / "results" / "sdk-memory.png"
svg_path = ROOT / "results" / "sdk-memory.svg"
plt.rcParams["font.family"] = "DejaVu Sans"

rows = []
with csv_path.open() as fh:
    for row in csv.DictReader(fh):
        if row["status"] != "ok" or not row["total_mb"]:
            continue
        rows.append(row)

rows.sort(key=lambda row: tuple(int(part) for part in row["version"].split(".")))
versions = [row["version"] for row in rows]
memory = [float(row["total_mb"]) for row in rows]

fig, ax = plt.subplots(figsize=(11.5, 5.6), layout="constrained")
ax.plot(versions, memory, color="#1f4e79", marker="o", markersize=5, linewidth=1.6)
ax.axhline(1024, color="#b85c38", linewidth=0.8, linestyle="--")
ax.text(0.01, 1040, "1 GiB", color="#b85c38", fontsize=9, transform=ax.get_yaxis_transform())

cliff = versions.index("3.395.0")
ax.scatter([versions[cliff]], [memory[cliff]], color="#b00020", zorder=3, s=36)
ax.annotate(
    "3.395.0 adds @phpstan-method array shapes\n(@method count stays 860; reported peak jumps)",
    xy=(versions[cliff], memory[cliff]),
    xytext=(versions[max(0, cliff - 8)], 700),
    fontsize=9,
    color="#b00020",
    arrowprops={"arrowstyle": "->", "color": "#b00020", "linewidth": 0.8},
)

ax.set_title("PHPStan 2.4.0 reported peak while analysing Aws\\Sdk\n(x axis is sampled releases, not an even timeline)")
ax.set_xlabel("aws/aws-sdk-php")
ax.set_ylabel("Reported peak (MiB, from PHPStan's rounded total)")
ax.set_ylim(0, 1500)
ax.tick_params(axis="x", labelrotation=55, labelsize=8)
ax.grid(axis="y", color="#dddddd", linewidth=0.6)
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)

fig.savefig(png_path, dpi=140)
fig.savefig(svg_path)
print(png_path)
print(svg_path)
