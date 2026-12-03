"""Parse the post-layout netlist: for every net, its driver (cell type + pin) and its loads."""
import re, collections, json, sys
NL = "/home/claude/present-tt/test/gate_level_netlist.v"
OUT_PINS = {"X", "Y", "Q", "Q_N", "HI", "LO"}
text = open(NL).read()
inst_re = re.compile(r"^\s*(sky130_fd_sc_hd__\w+)\s+(\S+)\s*\((.*?)\);", re.S | re.M)
pin_re = re.compile(r"\.(\w+)\(\s*([^)]*?)\s*\)")
drivers, loads = {}, collections.defaultdict(list)
cells = {}
for m in inst_re.finditer(text):
    ctype, iname, body = m.groups()
    cells[iname] = ctype
    for pin, net in pin_re.findall(body):
        net = net.strip()
        if pin in ("VPWR", "VGND", "VPB", "VNB") or not net: continue
        if pin in OUT_PINS: drivers[net] = (iname, ctype, pin)
        else: loads[net].append((iname, ctype, pin))
# top-level assigns
for a, b in re.findall(r"assign\s+(\S+)\s*=\s*(\S+);", text):
    loads[b].append(("PORT", "port", a))
json.dump({"drivers": drivers, "loads": loads, "cells": cells}, open("nets.json", "w"))
fan = sorted(((len(v), n) for n, v in loads.items()), reverse=True)
print("nets:", len(loads), " cells:", len(cells))
print("Top 25 nets by fanout (driver cell):")
for f, n in fan[:25]:
    print(f"{f:4d}  {n:40s} {drivers.get(n, ('?','input port',''))[1]}")
