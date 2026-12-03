"""Rough slew estimate per net at the slow corner (ss_100C_1v60), from the
post-layout netlist and the official SkyWater liberty tables.
Load = input-pin capacitances + an estimated wire capacitance."""
import json, re, glob, collections, functools, bisect, sys
LIB = "/tmp/sc_hd/cells"
CORNER = sys.argv[1] if len(sys.argv) > 1 else "ss_100C_1v60"
WIRE_PER_LOAD = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0015   # pF per load pin (~10 um of wire)
d = json.load(open("nets.json")); drv, lds = d["drivers"], d["loads"]
text = open("/home/claude/present-tt/test/gate_level_netlist.v").read()
inst_pins = {}
for m in re.finditer(r"^\s*(sky130_fd_sc_hd__\w+)\s+(\S+)\s*\((.*?)\);", text, re.S | re.M):
    c, i, b = m.groups(); inst_pins[i] = (c, dict(re.findall(r"\.(\w+)\(\s*([^)]*?)\s*\)", b)))

@functools.lru_cache(None)
def lib(cell):
    base = re.sub(r"^sky130_fd_sc_hd__", "", cell); base = re.sub(r"_\d+$", "", base)
    return json.load(open(f"{LIB}/{base}/{cell}__{CORNER}.lib.json"))

def interp(idx, x):
    i = max(1, min(len(idx) - 1, bisect.bisect_left(idx, x)))
    return i - 1, i, (x - idx[i - 1]) / (idx[i] - idx[i - 1])

def table(t, s, c):
    i0, i1, fs = interp(t["index_1"], s); j0, j1, fc = interp(t["index_2"], c); v = t["values"]
    a = v[i0][j0] + (v[i0][j1] - v[i0][j0]) * fc; b = v[i1][j0] + (v[i1][j1] - v[i1][j0]) * fc
    return a + (b - a) * fs

def pin_cap(cell, pin):
    p = lib(cell).get("pin," + pin, {})
    return max(p.get("capacitance", 0), p.get("rise_capacitance", 0), p.get("fall_capacitance", 0))

load_cap = {n: sum(pin_cap(c, p) if c != "port" else 0.005 for _, c, p in L) + WIRE_PER_LOAD * len(L) for n, L in lds.items()}

def out_slew(inst, pin, s_in, cap):
    cell = inst_pins[inst][0]; tim = lib(cell)["pin," + pin].get("timing", {})
    arcs = tim if isinstance(tim, list) else [tim]
    best = 0
    for arc in arcs:
        for k, t in arc.items():
            if k.startswith(("rise_transition", "fall_transition")):
                best = max(best, table(t, s_in, cap))
    return best

slew = collections.defaultdict(lambda: 0.2)  # primary inputs: 0.2 ns
for _ in range(40):  # iterate to a fixed point through the logic depth
    changed = False
    for n, (inst, cell, pin) in drv.items():
        ins = [net for p, net in inst_pins[inst][1].items() if p not in ("VPWR","VGND","VPB","VNB") and p != pin and net]
        s_in = max((slew[x] for x in ins), default=0.2)
        new = out_slew(inst, pin, s_in, load_cap.get(n, 0))
        if abs(new - slew[n]) > 1e-6: slew[n] = new; changed = True
    if not changed: break
res = sorted(((slew[n], n) for n in drv), reverse=True)
json.dump({n: [slew[n], load_cap.get(n, 0), len(lds.get(n, [])), drv[n][1]] for n in drv}, open(f"slew_{CORNER}.json", "w"))
for lim in (0.75, 1.0, 1.5):
    bad = [n for s, n in res if s > lim]
    pins = sum(len(lds[n]) + 1 for n in bad)
    by = collections.Counter(re.sub(r"sky130_fd_sc_hd__", "", drv[n][1]) for n in bad)
    print(f"limit {lim} ns: {len(bad):3d} nets over, {pins:4d} pins; drivers: {dict(by.most_common(6))}")
print("worst 12:")
for s, n in res[:12]:
    print(f"  {s:5.2f} ns  {n:10s} load {load_cap[n]*1000:5.1f} fF  fanout {len(lds[n]):2d}  driver {drv[n][1].split('__')[1]}")
