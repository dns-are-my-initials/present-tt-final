# Placement density sweep (v2, CLOCK_PERIOD = 20 ns)

PL_TARGET_DENSITY_PCT = 50, 60 (final) and 70 gave results identical in all 311 metrics.

From run.log (density 70): global placement reports "Utilization: 76.410 %",
then "[GPL-0302] Target density 0.7000 is too low for the available free area.
Automatically adjusting to uniform density 0.7700", "Placement target density: 0.7700".

So any requested density below ~0.77 is overridden by the placer, which places at
0.77 every time: the design's own utilisation (76.4 % at global placement) sets the
density, not the configuration. In a tile this full, density is not a free parameter.

## Run 10: PL_TARGET_DENSITY_PCT = 85 (above the 0.77 threshold): the setting finally takes effect

No GPL-0302 warning; "Placement target density: 0.8500". Same netlist (167 FF, same logic area).

| | density <= 0.77 (final) | density 0.85 |
|---|---|---|
| worst setup slack (ss) | 6.42 ns | 3.38 ns |
| routed wirelength | 36,468 um | 45,648 um (+25 %) |
| router DRC errors, first pass | 590 | 1,335 |
| mean / max cell displacement in legalisation | 3.9 / 92.5 um | 5.9 / 119.1 um |
| slew violations max_ss | 274 | 362 |
| power | 3.68 mW | 3.91 mW (switching +14 %) |
| total routing overflow estimated at placement (GPL-0041) | 0.029 | 0.076 (2.6x) |
| DRC / LVS / antenna | 0/0/0 | 0/0/0 |

Conclusion: packing cells tighter than the placer's own choice made everything worse:
cells had to be pushed further to legal positions, routing became congested and
detoured, wires got 25 % longer, so delay, slew and switching power all increased.

## Run 11: PL_TARGET_DENSITY_PCT = 80

"Placement target density: 0.8000" (no GPL-0302). GPL routing overflow 0.063 then 0.106 (2-3 overflowed tiles).

| Effective density | 0.77 (50/60/70 overridden; final) | 0.80 | 0.85 |
|---|---|---|---|
| worst setup slack (ss) | 6.42 ns | 7.31 ns | 3.38 ns |
| routed wirelength | 36,468 um | 37,349 um | 45,648 um |
| slew violations max_ss | 274 | 346 | 362 |
| max-cap violations | 1 | 1 | 1 |
| power | 3.68 mW | 3.72 mW | 3.91 mW |
| hold buffers | 166 | 161 | 160 |
| DRC / LVS / antenna | 0/0/0 | 0/0/0 | 0/0/0 |

Not monotonic: 0.80 gave the best setup slack but more slew violations; 0.85 was worse on
everything. Placement is a heuristic optimisation, so a small change in target can land in a
different solution. Final choice stays at the placer's own density (fewest slew violations,
easiest routing); 0.80 is noted as a speed-oriented alternative.
