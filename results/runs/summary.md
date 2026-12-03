| run | change | clock period (ns) | utilisation | cells | logic area (GE) | hold buffers | setup slack ss (ns) | fmax at ss (MHz) | hold slack ff (ns) | slew viol. max_ss | slew viol. nom_tt | max-cap viol. | power (mW) | wirelength (um) | DRC/LVS/antenna |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 01_v2_baseline | baseline v2 (first run), CLOCK_PERIOD=20 | 20.0 | 89.3% | 2089 | 2892 | 166 | 6.42 | 74 | 0.108 | 274 | 11 | 1 | 3.681 | 36468 | 0/0/0 |
| 02_v2_baseline_rerun | baseline v2, CLOCK_PERIOD=20 | 20.0 | 89.3% | 2089 | 2892 | 166 | 6.42 | 74 | 0.108 | 274 | 11 | 1 | 3.681 | 36468 | 0/0/0 |
| 03_v3b | v3b (busy duplicated), CLOCK_PERIOD=20 | 20.0 | 89.0% | 2101 | 2900 | 168 | 10.03 | 100 | 0.110 | 414 | 31 | 0 | 3.714 | 44452 | 0/0/0 |
| 05_v3b_exclDlyBuf | v3b + exclude clkdlybuf4s25, CLOCK_PERIOD=20 | 20.0 | 89.0% | 2100 | 2900 | 168 | 8.95 | 91 | 0.112 | 364 | 31 | 0 | 3.734 | 45274 | 0/0/0 |
| 06_final_fresh_project | FINAL design, baseline config, fresh Vulkos project (present-final), CLOCK_PERIOD=20 | 20.0 | 89.3% | 2089 | 2892 | 166 | 6.42 | 74 | 0.108 | 274 | 11 | 1 | 3.681 | 36468 | 0/0/0 |
| 07_clk10 | sweep run 1: v2, CLOCK_PERIOD=10 | 10.0 | 89.2% | 2090 | 2892 | 115 | -2.81 | 78 | 0.107 | 306 | 11 | 1 | 7.347 | 35944 | 0/0/0 |
| 08_clk12p5 | sweep run 2: v2, CLOCK_PERIOD=12.5 | 12.5 | 89.3% | 2089 | 2892 | 166 | -1.12 | 73 | 0.108 | 300 | 11 | 1 | 5.893 | 36477 | 0/0/0 |
| 09_clk15 | sweep run 3: v2, CLOCK_PERIOD=15 | 15.0 | 89.3% | 2089 | 2892 | 166 | 1.38 | 73 | 0.108 | 300 | 11 | 1 | 4.911 | 36477 | 0/0/0 |
| 10_clk25 | sweep run 4: v2, CLOCK_PERIOD=25 | 25.0 | 89.3% | 2089 | 2892 | 166 | 11.46 | 74 | 0.108 | 274 | 11 | 1 | 2.947 | 36459 | 0/0/0 |
| 11_synth_area2 | sweep run 5: v2, SYNTH_STRATEGY=AREA 2, CLOCK_PERIOD=20 | 20.0 | 88.4% | 2113 | 2836 | 175 | 6.62 | 75 | 0.113 | 351 | 11 | 0 | 3.797 | 39946 | 0/0/0 |
| 14_density50 | sweep run 8: v2, PL_TARGET_DENSITY_PCT=50, CLOCK_PERIOD=20 | 20.0 | 89.3% | 2089 | 2892 | 166 | 6.42 | 74 | 0.108 | 274 | 11 | 1 | 3.681 | 36468 | 0/0/0 |
| 15_density70 | sweep run 9: v2, PL_TARGET_DENSITY_PCT=70, CLOCK_PERIOD=20 | 20.0 | 89.3% | 2089 | 2892 | 166 | 6.42 | 74 | 0.108 | 274 | 11 | 1 | 3.681 | 36468 | 0/0/0 |
| 16_density85 | sweep run 10: v2, PL_TARGET_DENSITY_PCT=85, CLOCK_PERIOD=20 | 20.0 | 89.1% | 2079 | 2892 | 160 | 3.38 | 60 | 0.107 | 362 | 11 | 1 | 3.909 | 45648 | 0/0/0 |
| 17_density80 | sweep run 11: v2, PL_TARGET_DENSITY_PCT=80, CLOCK_PERIOD=20 | 20.0 | 88.9% | 2073 | 2892 | 161 | 7.31 | 79 | 0.104 | 346 | 11 | 1 | 3.718 | 37349 | 0/0/0 |
| 18_final_density77 | FINAL (adopted): PL_TARGET_DENSITY_PCT=77, CLOCK_PERIOD=20 | 20.0 | 89.3% | 2089 | 2892 | 166 | 6.42 | 74 | 0.108 | 274 | 11 | 1 | 3.681 | 36468 | 0/0/0 |
| 19_repair_slew_margin50 | slew repair 1: final config + DESIGN_REPAIR_MAX_SLEW_PCT=50, CLOCK_PERIOD=20 (rejected) | 20.0 | 91.9% | 2001 | 2966 | 157 | 6.92 | 76 | 0.107 | 186 | 11 | 1 | 3.902 | 39155 | 0/0/0 |
| 20_repair_max_wire150 | slew repair 2: final config + DESIGN_REPAIR_MAX_WIRE_LENGTH=150, CLOCK_PERIOD=20 (rejected) | 20.0 | 89.4% | 2089 | 2892 | 166 | 6.49 | 74 | 0.108 | 295 | 0 | 0 | 3.683 | 36560 | 0/0/0 |
