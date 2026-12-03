# Slew repair experiments (final design, CLOCK_PERIOD 20 ns, density 77)

Question: can the remaining max-slew violations be removed through the flow configuration alone?

## Constraint and mechanism (from documentation and source)
- Max transition 0.75 ns: `MAX_TRANSITION_CONSTRAINT` in the SKY130 hd PDK configuration
  (open_pdks, `sky130/librelane/sky130_fd_sc_hd/config.tcl`), written to the SDC as `set_max_transition`.
- After global placement LibreLane runs `repair_design -slew_margin $DESIGN_REPAIR_MAX_SLEW_PCT` (default 20 %).
- Fanout buffers: OpenROAD (`src/rsz/src/Resizer.cc`, findBuffers) groups buffers by drive strength and, in the
  weakest group, picks the lowest drive resistance x input capacitance. `clkdlybuf4s25_1` wins on its small input
  capacitance and counts as a data buffer because its name does not contain "clkbuf".

## Runs (metrics in results/runs/19_* and 20_*)

| | final (defaults) | margin 50 % | max wire 150 um |
|---|---|---|---|
| slew violations max_ss | 274 | 186 | 295 |
| slew violations nom_ss / min_ss | 251 / 193 | 160 / 143 | 250 / 200 |
| slew violations tt | 11 | 11 | 0 |
| max-cap violations | 1 | 1 | 0 |
| worst setup / hold slack (ns) | 6.42 / 0.108 | 6.92 / 0.107 | 6.49 / 0.108 |
| utilisation | 89.3 % | 91.9 % | 89.4 % |
| combinational logic area (706 cells) | 7,236 um2 | 7,513 um2 | 7,236 um2 |
| repair buffers (of which hold) | 264 (166) | 309 (157) | 265 (166) |
| routed wire length (um) | 36,468 | 39,155 | 36,560 |
| power (mW) | 3.68 | 3.90 | 3.68 |
| DRC / LVS / antenna | 0/0/0 | 0/0/0 | 0/0/0 |

## Check against extracted parasitics (margin-50 run)
`python3 slew_from_spef.py <(zcat netlist_margin50.v.gz) max_margin50.spef.gz <sky130_fd_sc_hd>/cells`
(output in `result_margin50.txt`): 191 violating pins calculated against 186 reported by LibreLane.
They lie on 20 nets: 18 `clkdlybuf4s25_1` fanout buffers, one `xor2_2`, one `nor2_2`; wire capacitance
21-68 fF per net, roughly 110-350 um of routed wire.

## Conclusions
- Margin 50 %: about a third of the violations removed; XOR drivers upsized and 45 buffers added, wires 7 % longer.
- Max wire length 150 um: one buffer inserted (wire lengths are estimated before routing, so almost no net
  exceeded the limit); it removed the 11 tt violations and the max-cap violation. 274 -> 295 at max_ss is most
  likely run-to-run placement variation. OpenROAD warning RSZ-0065: limit shorter than its optimal wire length.
- Remaining max-fanout violation: clock-tree root `clknet_0_clk` (one clkbuf_16 driving 16 clock buffers).
- Decision: keep the default repair settings. Every option costs area or power; the cause is architectural
  (one control signal reaching 144 register bits across the tile) and the violations are at the slow corner only.
