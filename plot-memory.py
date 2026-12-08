#!/usr/bin/env python3
"""Plot results/sdk-memory.csv and, when present, the 2.4.x tip series."""

import csv
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parent
csv_path = ROOT / "results" / "sdk-memory.csv"
tip_path = ROOT / "results" / "sdk-memory-2.4-tip.csv"
png_path = ROOT / "results" / "sdk-memory.png"
svg_path = ROOT / "results" / "sdk-memory.svg"
plt.rcParams["font.family"] = "DejaVu Sans"


def version_key(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def load_rows(path: Path) -> list[dict[str, str]]:
    rows = []
    with path.open() as fh:
        for row in csv.DictReader(fh):
            if row["status"] != "ok" or not row["total_mb"]:
                continue
            rows.append(row)
    rows.sort(key=lambda row: version_key(row["version"]))
    return rows


rows = load_rows(csv_path)
versions = [row["version"] for row in rows]
memory = [float(row["total_mb"]) for row in rows]
index = {version: position for position, version in enumerate(versions)}

fig, ax = plt.subplots(figsize=(11.5, 5.6), layout="constrained")
ax.plot(versions, memory, color="#1f4e79", marker="o", markersize=5, linewidth=1.6, label="PHPStan 2.4.0")
ax.axhline(1024, color="#b85c38", linewidth=0.8, linestyle="--")
ax.text(0.01, 1040, "1 GiB", color="#b85c38", fontsize=9, transform=ax.get_yaxis_transform())

if tip_path.is_file():
    tip_rows = load_rows(tip_path)
    tip_label = tip_rows[0].get("phpstan") or "2.4.x tip"
    if not tip_label.startswith("PHPStan"):
        tip_label = f"PHPStan {tip_label}"
    tip_x = [row["version"] for row in tip_rows if row["version"] in index]
    tip_y = [float(row["total_mb"]) for row in tip_rows if row["version"] in index]
    # Keep the sampled-release order of the 2.4.0 series. A subset still lines up.
    order = sorted(range(len(tip_x)), key=lambda i: index[tip_x[i]])
    tip_x = [tip_x[i] for i in order]
    tip_y = [tip_y[i] for i in order]
    ax.plot(tip_x, tip_y, color="#1b7f4e", marker="s", markersize=5, linewidth=1.6, label=tip_label)

cliff = versions.index("3.395.0")
ax.scatter([versions[cliff]], [memory[cliff]], color="#b00020", zorder=3, s=36)
ax.annotate(
    "3.395.0 adds @phpstan-method array shapes\n(@method count stays 860; 2.4.0 peak jumps)",
    xy=(versions[cliff], memory[cliff]),
    xytext=(versions[max(0, cliff - 8)], 700),
    fontsize=9,
    color="#b00020",
    arrowprops={"arrowstyle": "->", "color": "#b00020", "linewidth": 0.8},
)

ax.set_title("PHPStan reported peak while analysing Aws\\Sdk\n(x axis is sampled releases, not an even timeline)")
ax.set_xlabel("aws/aws-sdk-php")
ax.set_ylabel("Reported peak (MiB, from PHPStan's rounded total)")
ax.set_ylim(0, 1500)
ax.tick_params(axis="x", labelrotation=55, labelsize=8)
ax.grid(axis="y", color="#dddddd", linewidth=0.6)
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
ax.legend(frameon=False, loc="upper left")

fig.savefig(png_path, dpi=140)
fig.savefig(svg_path)
print(png_path)
print(svg_path)
