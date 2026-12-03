"""Plot the clock-period sweep (results/runs/*clk* and the final run).

Writes results/figures/clock_sweep_slack.png and clock_sweep_power.png.
Two separate charts on purpose: slack (ns) and power (mW) have different units.
"""
import json
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parent.parent
RUNS = {10: "07_clk10", 12.5: "08_clk12p5",
        15: "09_clk15", 20: "06_final_fresh_project", 25: "10_clk25"}
BLUE, TEXT, TEXT2, GRID, FAIL = "#257de0", "#191919", "#666666", "#e5e5e5", "#c4314b"
OUT = ROOT / "results" / "figures"; OUT.mkdir(parents=True, exist_ok=True)

periods = sorted(RUNS)
m = {p: json.loads((ROOT / "results/runs" / RUNS[p] / "metrics.json").read_text()) for p in periods}
slack = [m[p]["timing__setup__ws"] for p in periods]
power = [m[p]["power__total"] * 1000 for p in periods]
freq = [1000 / p for p in periods]

def style(ax, title, xlabel, ylabel):
    ax.set_title(title, loc="left", fontsize=12, color=TEXT, pad=12)
    ax.set_xlabel(xlabel, color=TEXT2); ax.set_ylabel(ylabel, color=TEXT2)
    ax.grid(True, color=GRID, linewidth=0.8); ax.set_axisbelow(True)
    for s in ("top", "right"): ax.spines[s].set_visible(False)
    for s in ("left", "bottom"): ax.spines[s].set_color(GRID)
    ax.tick_params(colors=TEXT2)

# 1. Worst-corner setup slack vs clock period
fig, ax = plt.subplots(figsize=(6.4, 4.0), dpi=200)
ax.axhline(0, color=TEXT2, linewidth=1)
ax.plot(periods, slack, color=BLUE, linewidth=2, zorder=2)
for p, s in zip(periods, slack):
    ok = s >= 0
    ax.scatter([p], [s], s=60, color=BLUE if ok else FAIL, edgecolor="white", linewidth=2, zorder=3,
               marker="o" if ok else "X")
    off, ha = {10: ((8, -14), "left"), 12.5: ((-8, 8), "right"), 25: ((-8, 8), "right")}.get(p, ((8, -14), "left"))
    ax.annotate(f"{s:+.2f} ns" + ("" if ok else " (fails)"), (p, s), textcoords="offset points",
                xytext=off, ha=ha, fontsize=8.5, color=TEXT)
ax.axvline(13.6, color=TEXT2, linewidth=1, linestyle=(0, (4, 3)))
ax.text(13.75, 10.5, "slowest path at ss\n= 13.6 ns  (≈ 73 MHz)", fontsize=8.5, color=TEXT2)
ax.text(20.2, -3.4, "final design: 20 ns (50 MHz)", fontsize=8.5, color=TEXT2)
style(ax, "Worst setup slack (slow corner, ss 100 °C 1.60 V) vs clock period",
      "Clock period (ns)", "Worst setup slack (ns)")
ax.set_xticks(periods); ax.set_ylim(-4, 13)
fig.tight_layout(); fig.savefig(OUT / "clock_sweep_slack.png"); plt.close(fig)

# 2. Total power vs clock frequency, with P proportional to f fitted through the 50 MHz point
fig, ax = plt.subplots(figsize=(6.4, 4.0), dpi=200)
k = power[periods.index(20)] / 50.0
fx = [0, 110]
ax.plot(fx, [k * x for x in fx], color=TEXT2, linewidth=1, linestyle=(0, (4, 3)), zorder=1)
ax.text(3, 7.2, f"P = {k*1000:.1f} µW/MHz × f", fontsize=8.5, color=TEXT2)
ax.scatter(freq, power, s=60, color=BLUE, edgecolor="white", linewidth=2, zorder=3)
for f, pw in zip(freq, power):
    ax.annotate(f"{pw:.2f} mW", (f, pw), textcoords="offset points", xytext=(9, -13), fontsize=8.5, color=TEXT)
style(ax, "Total power vs clock frequency (typical corner): power ∝ f",
      "Clock frequency (MHz)", "Total power (mW)")
ax.set_xlim(0, 110); ax.set_ylim(0, 8.5)
fig.tight_layout(); fig.savefig(OUT / "clock_sweep_power.png"); plt.close(fig)
print("leakage (nW):", [round(m[p]["power__leakage__total"] * 1e9, 2) for p in periods])
print("wrote", OUT)
