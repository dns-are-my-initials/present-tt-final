"""Slew per pin at ss_100C_1v60 using the real extracted wire capacitance (max-corner SPEF)
and the SkyWater liberty tables: lumped load at the driver, plus an Elmore-based degradation
along the wire to each load pin.

Usage: python slew_from_spef.py <netlist.v> <max.spef> <path to sky130_fd_sc_hd cells/>
The cells/ folder is from https://github.com/google/skywater-pdk-libs-sky130_fd_sc_hd
(only the *__ss_100C_1v60.lib.json files are needed)."""
import re, sys, json, functools, bisect, collections, math, gzip
NL, SPEF, CELLS = sys.argv[1], sys.argv[2], sys.argv[3]
CORNER = "ss_100C_1v60"; LIMIT = 0.75          # ns, MAX_TRANSITION_CONSTRAINT of the SKY130 hd PDK
PWR = {"VPWR", "VGND", "VPB", "VNB"}; OUT = {"X", "Y", "Q", "Q_N", "HI", "LO"}
text = open(NL).read()
inst = {}; drv = {}; lds = collections.defaultdict(list)
for m in re.finditer(r"^\s*(sky130_fd_sc_hd__\w+)\s+(\S+)\s*\((.*?)\);", text, re.S | re.M):
    c, i, b = m.groups(); pins = {p: n.strip() for p, n in re.findall(r"\.(\w+)\(\s*([^)]*?)\s*\)", b) if p not in PWR and n.strip()}
    inst[i] = (c, pins)
    for p, n in pins.items():
        (drv.__setitem__(n, (i, p)) if p in OUT else lds[n].append((i, p)))
sp = (gzip.open if SPEF.endswith(".gz") else open)(SPEF, "rt").read()
nm = dict(re.findall(r"^\*(\d+) (\S+)$", sp.split("*PORTS")[0].split("*NAME_MAP")[1], re.M))
def unmap(t): return re.sub(r"\*(\d+)", lambda m: nm.get(m.group(1), m.group(0)), t)
wcap, rc = {}, {}
for blk in re.split(r"\n\*D_NET ", sp)[1:]:
    head, body = blk.split("\n", 1); name, tot = head.split()[:2]; name = unmap(name).replace("\\", "")
    wcap[name] = float(tot)
    capsec = re.search(r"\*CAP\n(.*?)(?:\*RES|\*END)", body, re.S); ressec = re.search(r"\*RES\n(.*?)\*END", body, re.S)
    nodec = collections.defaultdict(float); edges = collections.defaultdict(list)
    for line in (capsec.group(1).strip().splitlines() if capsec else []):
        f = line.split()
        if len(f) == 3: nodec[unmap(f[1])] += float(f[2])
        elif len(f) == 4: nodec[unmap(f[1])] += float(f[3])   # coupling capacitance counted to ground
    for line in (ressec.group(1).strip().splitlines() if ressec else []):
        f = line.split(); a, b, r = unmap(f[1]), unmap(f[2]), float(f[3]); edges[a].append((b, r)); edges[b].append((a, r))
    rc[name] = (nodec, edges)
@functools.lru_cache(None)
def lib(cell):
    base = re.sub(r"^sky130_fd_sc_hd__", "", cell); b2 = re.sub(r"_\d+$", "", base)
    return json.load(open(f"{CELLS}/{b2}/{cell}__{CORNER}.lib.json"))
def interp(idx, x):
    i = max(1, min(len(idx) - 1, bisect.bisect_left(idx, x))); return i - 1, i, (x - idx[i - 1]) / (idx[i] - idx[i - 1])
def table(t, s, c):
    i0, i1, fs = interp(t["index_1"], s); j0, j1, fc = interp(t["index_2"], c); v = t["values"]
    a = v[i0][j0] + (v[i0][j1] - v[i0][j0]) * fc; b = v[i1][j0] + (v[i1][j1] - v[i1][j0]) * fc; return a + (b - a) * fs
def pin_cap(cell, pin):
    p = lib(cell).get("pin," + pin, {}); return max(p.get("capacitance", 0), p.get("rise_capacitance", 0), p.get("fall_capacitance", 0))
def out_slew(i, pin, s_in, cap):
    tim = lib(inst[i][0])["pin," + pin].get("timing", {}); arcs = tim if isinstance(tim, list) else [tim]
    return max([table(t, s_in, cap) for a in arcs for k, t in a.items() if k.startswith(("rise_transition", "fall_transition"))] or [0])
def elmore(net, root_tag):
    nodec, edges = rc.get(net, ({}, {}))
    if not edges: return {}
    nodec = dict(nodec)
    for i, p in lds.get(net, []): nodec[f"{i}:{p}"] = nodec.get(f"{i}:{p}", 0) + pin_cap(inst[i][0], p)
    root = root_tag if root_tag in edges else next(iter(edges))
    parent, order, seen = {root: (None, 0)}, [root], {root}
    for n in order:
        for m, r in edges[n]:
            if m not in seen: seen.add(m); parent[m] = (n, r); order.append(m)
    down = {n: nodec.get(n, 0) for n in order}
    for n in reversed(order):
        if parent[n][0] is not None: down[parent[n][0]] += down[n]
    t = {root: 0.0}
    for n in order[1:]:
        p, r = parent[n]; t[n] = t[p] + r * down[n] * 1e-3   # ohm x pF = ps -> ns
    return t
load = {n: sum(pin_cap(inst[i][0], p) for i, p in lds.get(n, [])) + wcap.get(n, 0) for n in drv}
slew = collections.defaultdict(lambda: 0.2)
for _ in range(40):
    ch = False
    for n, (i, p) in drv.items():
        s_in = max((slew[x] for q, x in inst[i][1].items() if q not in OUT), default=0.2)
        v = out_slew(i, p, s_in, load[n])
        if abs(v - slew[n]) > 1e-6: slew[n] = v; ch = True
    if not ch: break
viol, per_net = [], {}
for n, (i, p) in drv.items():
    t = elmore(n, f"{i}:{p}")
    pins = [(f"{i}:{p}", slew[n])] + [(f"{a}:{b}", math.sqrt(slew[n] ** 2 + (2.2 * t.get(f"{a}:{b}", 0)) ** 2)) for a, b in lds.get(n, [])]
    bad = [(k, s) for k, s in pins if s > LIMIT]
    per_net[n] = (inst[i][0].replace("sky130_fd_sc_hd__", ""), len(lds.get(n, [])), load[n], wcap.get(n, 0), slew[n], max(s for _, s in pins), len(bad))
    viol += bad
print(f"pins over {LIMIT} ns at {CORNER} with max-RC wires: {len(viol)}")
bad_nets = sorted([n for n in per_net if per_net[n][6]], key=lambda n: -per_net[n][5])
print(f"nets with a violation: {len(bad_nets)}; by driver: {dict(collections.Counter(per_net[n][0] for n in bad_nets))}")
print(f"{'net':12s} {'driver':16s} {'fo':>3s} {'Ctot fF':>8s} {'Cwire fF':>8s} {'drv slew':>8s} {'worst pin':>9s} {'bad pins':>8s}")
for n in bad_nets:
    c, fo, L, w, s, sw, nb = per_net[n]
    print(f"{n:12s} {c:16s} {fo:3d} {L*1000:8.1f} {w*1000:8.1f} {s:8.3f} {sw:9.3f} {nb:8d}")
