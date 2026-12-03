"""Area of the final netlist split by function, by tracing the logic cone
that feeds each group of flip-flops (and the output pins)."""
import re, json, collections, functools
NL = "/home/claude/present-tt/test/gate_level_netlist.v"
LIB = "/tmp/sc_hd/cells"
NAND2 = 3.7536
text = open(NL).read()
insts = {}
for m in re.finditer(r"^\s*(sky130_fd_sc_hd__\w+)\s+(\S+)\s*\((.*?)\);", text, re.S | re.M):
    c, i, b = m.groups()
    insts[i] = (c, {p: n.strip() for p, n in re.findall(r"\.(\w+)\(\s*([^)]*?)\s*\)", b) if p not in ("VPWR","VGND","VPB","VNB")})
AREAS = json.load(open("areas.json"))   # from the official tt_025C_1v80 liberty
def area(cell):
    return AREAS[cell]
OUT = {"X", "Y", "Q", "Q_N", "HI", "LO"}
driver = {}
for i, (c, pins) in insts.items():
    for p, n in pins.items():
        if p in OUT: driver[n] = i
def group_of_flop(q):
    q = q.replace("\\", "")
    for key, g in (("state", "data state register (64 FF)"), ("key[", "key register (80 FF)"),
                   ("round", "control: round counter, busy, done"), ("busy", "control: round counter, busy, done"),
                   ("done", "control: round counter, busy, done"), ("u_sync", "input synchronisers (12 FF)")):
        if key in q: return g
    return "other FF: " + q
flops = {i: v for i, v in insts.items() if v[0].endswith("dfxtp_2")}
owner = collections.defaultdict(set)   # comb cell -> set of groups it feeds
def cone(net, g, seen):
    i = driver.get(net)
    if i is None or i in seen: return
    c, pins = insts[i]
    if c.endswith("dfxtp_2"): return
    seen.add(i); owner[i].add(g)
    for p, n in pins.items():
        if p not in OUT: cone(n, g, seen)
groups = collections.defaultdict(float); counts = collections.Counter()
for i, (c, pins) in flops.items():
    g = group_of_flop(pins["Q"]); groups[g] += area(c); counts[g] += 1
    cone(pins["D"], g + " -> next-value logic", set())
for a, b in re.findall(r"assign\s+(\S+)\s*=\s*(\S+);", text):
    if a.startswith("uo_out"): cone(b, "output path (final key XOR + done gating)", set())
for i, (c, pins) in insts.items():
    if c.endswith("dfxtp_2"): continue
    name = i.strip("\\")
    if name.startswith(("FILLER", "PHY_EDGE")): g = "fill + decap (physical)"
    elif name.startswith("TAP"): g = "tap cells (physical)"
    elif name.startswith("hold"): g = "hold-fix delay buffers"
    elif name.startswith("clkbuf") and "clk" in name: g = "clock tree"
    elif name.startswith(("fanout", "input", "output", "wire", "max_cap", "rebuffer", "split")): g = "repair buffers (fanout/input)"
    elif name.startswith("tt_um_present"): g = "tie cells (constant outputs)"
    elif owner.get(i):
        gs = sorted(owner[i])
        for gg in gs: groups[gg] += area(c) / len(gs)   # share cells used by several groups
        continue
    else: g = "unattributed logic"
    groups[g] += area(c)
total = sum(groups.values())
print(f"{'block':58s} {'um2':>8s} {'GE':>7s}  share")
for g, a in sorted(groups.items(), key=lambda kv: -kv[1]):
    print(f"{g:58s} {a:8.1f} {a/NAND2:7.1f}  {100*a/total:4.1f}%")
print(f"{'TOTAL (core area incl. fill)':58s} {total:8.1f} {total/NAND2:7.1f}")
json.dump(groups, open("area_breakdown.json", "w"), indent=1)

# composition of the two big logic cones by cell family
print()
for gname in ("data state register (64 FF) -> next-value logic", "key register (80 FF) -> next-value logic"):
    fam = collections.Counter(); famA = collections.Counter()
    for i, gs in owner.items():
        if gname in gs and not i.strip("\\").startswith(("hold", "fanout", "input", "clkbuf")):
            c = insts[i][0]; f = re.sub(r"_\d+$", "", c.split("__")[1])
            f = "mux2" if f.startswith("mux2") else ("xor/xnor" if f in ("xor2", "xnor2") else "other logic (S-box etc.)")
            fam[f] += 1; famA[f] += area(c) / len(gs)
    print(gname)
    for f in famA: print(f"   {f:28s} {fam[f]:4d} cells {famA[f]:7.1f} um2 {famA[f]/NAND2:6.1f} GE")
