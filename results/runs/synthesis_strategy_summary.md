# Synthesis strategy sweep (v2, CLOCK_PERIOD = 20 ns)

| Strategy | Synthesis logic area | vs AREA 0 | Result |
|---|---|---|---|
| AREA 2 | 10,646.5 um2 (post-layout logic classes) | -1.9 % | fits, 88.4 %; setup 6.62 ns; slew max_ss 351 |
| AREA 0 (default, final) | 10,854.2 um2 | - | fits, 89.3 %; setup 6.42 ns; slew max_ss 274 |
| DELAY 2 | 11,967.7 um2 | +10.3 % | DPL-0036: detailed placement failed after 163 hold buffers |
| DELAY 0 | 12,265.5 um2 | +13.0 % | DPL-0036: detailed placement failed after 152 hold buffers |
