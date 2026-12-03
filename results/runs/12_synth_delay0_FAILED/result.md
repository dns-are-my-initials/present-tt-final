# Sweep run 6: SYNTH_STRATEGY = "DELAY 0", CLOCK_PERIOD = 20 -> FAILED (DPL-0036)

- Synthesis area 12,265.5 um2 (AREA 0: 10,854.2; AREA 2: about 10,647) -> +13.0 % vs default.
  Same 167 dfxtp_2; 151 mux2_1 instead of 209; more complex gates.
- Global placement utilisation 87.2 %.
- repair_design inserted 96 buffers in 25 nets.
- Post-CTS: 134 hold endpoints, 152 hold buffers inserted, then detailed placement
  failed (DPL-0036) in OpenROAD.ResizerTimingPostCTS: the 1x1 tile is full.
- Conclusion: a delay-optimised netlist does not fit in one tile at this design size.
