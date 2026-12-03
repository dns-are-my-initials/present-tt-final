# Design x config experiment

'excl' = EXTRA_EXCLUDED_CELLS: sky130_fd_sc_hd__clkdlybuf4s25_*

| | v2 | v2 + excl | v3b | v3b + excl |
|---|---|---|---|---|
| utilisation | 89.3% | 89.2% | 89.0% | 89.0% |
| flip-flops | 167 | 167 | 172 | 172 |
| worst setup slack, ns (ss) | 6.42 | 4.52 | 10.03 | 8.95 |
| setup slack, ns (nom tt) | 12.88 | 11.33 | 13.57 | 13.27 |
| worst hold slack, ns | 0.108 | 0.108 | 0.110 | 0.112 |
| slew viol. max_ss | 274 | 218 | 414 | 364 |
| slew viol. nom_ss | 251 | 174 | 386 | 322 |
| slew viol. min_ss | 193 | 118 | 345 | 256 |
| slew viol. nom_tt | 11 | 11 | 31 | 31 |
| slew viol. max_tt | 11 | 11 | 53 | 31 |
| max-cap viol. | 1 | 0 | 0 | 0 |
| max-fanout viol. | 1 | 1 | 1 | 1 |
| hold buffers | 166 | 166 | 168 | 168 |
| wirelength, um | 36468 | 36209 | 44452 | 45274 |
| power, mW | 3.681 | 3.683 | 3.714 | 3.734 |
| DRC / LVS / antenna | 0/0/0 | 0/0/0 | 0/0/0 | 0/0/0 |

## What "excl" actually did (found from the gate-level netlist)

Excluding clkdlybuf4s25 did NOT give ordinary buffers: the resizer switched to
another clock-delay buffer, clkdlybuf4s50_1 (64 instances, same as before).
From the SkyWater liberty tables at ss_100C_1v60, 45 fF load, 0.22 ns input slew:

| cell | area | output slew | delay |
|---|---|---|---|
| clkdlybuf4s25_1 | 10.0 um2 | 0.73 ns | 1.00 ns |
| clkdlybuf4s50_1 | 10.0 um2 | 0.65 ns | 1.29 ns |
| buf_2 | 5.0 um2 | 0.36 ns | 0.47 ns |

This explains both results: about 11% better slew (fewer violations) but 29%
more delay per buffer (less setup slack). Next experiment: exclude all
clkdlybuf4s* cells.
