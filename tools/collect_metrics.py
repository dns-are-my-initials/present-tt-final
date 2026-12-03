"""Collect LibreLane metrics.json files into one table (and plots).

Layout: results/runs/<run name>/metrics.json, plus an optional
results/runs/<run name>/run.txt with one line describing what was changed.

Usage: python3 tools/collect_metrics.py [run name filter]
Writes results/runs/summary.md and results/runs/summary.csv.
"""
import csv, json, sys
from pathlib import Path

RUNS = Path(__file__).resolve().parent.parent / "results" / "runs"
NAND2 = 3.7536   # um2, sky130_fd_sc_hd__nand2_1: one gate equivalent

COLUMNS = [  # (label, metrics key, format)
    ("clock period (ns)", None, "{}"),
    ("utilisation", "design__instance__utilization", "{:.1%}"),
    ("cells", "design__instance__count", "{:.0f}"),
    ("logic area (GE)", "logic_ge", "{:.0f}"),
    ("hold buffers", "design__instance__count__hold_buffer", "{:.0f}"),
    ("setup slack ss (ns)", "timing__setup__ws", "{:.2f}"),
    ("fmax at ss (MHz)", "fmax", "{:.0f}"),
    ("hold slack ff (ns)", "timing__hold__ws", "{:.3f}"),
    ("slew viol. max_ss", "design__max_slew_violation__count__corner:max_ss_100C_1v60", "{:.0f}"),
    ("slew viol. nom_tt", "design__max_slew_violation__count__corner:nom_tt_025C_1v80", "{:.0f}"),
    ("max-cap viol.", "design__max_cap_violation__count", "{:.0f}"),
    ("power (mW)", "power_mw", "{:.3f}"),
    ("wirelength (um)", "route__wirelength", "{:.0f}"),
    ("DRC/LVS/antenna", "signoff", "{}"),
]

def derived(m, period):
    m = dict(m)
    seq = m.get("design__instance__area__class:sequential_cell", 0)
    comb = m.get("design__instance__area__class:multi_input_combinational_cell", 0)
    inv = m.get("design__instance__area__class:inverter", 0)
    buf = m.get("design__instance__area__class:buffer", 0)
    m["logic_ge"] = (seq + comb + inv + buf) / NAND2
    m["power_mw"] = m.get("power__total", 0) * 1000
    if period and "timing__setup__ws" in m:
        m["fmax"] = 1000.0 / (period - m["timing__setup__ws"])
    m["signoff"] = "{}/{}/{}".format(int(m.get("magic__drc_error__count", -1)),
                                     int(m.get("design__lvs_error__count", -1)),
                                     int(m.get("route__antenna_violation__count", -1)))
    return m

def main():
    filt = sys.argv[1] if len(sys.argv) > 1 else ""
    rows = []
    for d in sorted(RUNS.iterdir()):
        f = d / "metrics.json"
        if not d.is_dir() or not f.exists() or filt not in d.name:
            continue
        m = json.loads(f.read_text())
        note = (d / "run.txt").read_text().strip() if (d / "run.txt").exists() else ""
        period = None
        for part in note.split():
            if part.startswith("CLOCK_PERIOD="):
                period = float(part.split("=")[1])
        period = period or 20.0
        m = derived(m, period)
        row = {"run": d.name, "change": note, "clock period (ns)": period}
        for label, key, fmt in COLUMNS[1:]:
            v = m.get(key)
            row[label] = fmt.format(v) if v is not None else "-"
        rows.append(row)
    heads = ["run", "change"] + [c[0] for c in COLUMNS]
    md = ["| " + " | ".join(heads) + " |", "|" + "---|" * len(heads)]
    md += ["| " + " | ".join(str(r[h]) for h in heads) + " |" for r in rows]
    (RUNS / "summary.md").write_text("\n".join(md) + "\n")
    with open(RUNS / "summary.csv", "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=heads); w.writeheader(); w.writerows(rows)
    print("\n".join(md))

if __name__ == "__main__":
    main()
