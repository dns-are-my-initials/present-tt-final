# v3 (low-fanout control): checks done before the Vulkos run

| Check | Tool | Result |
|---|---|---|
| Original Verilog testbench (tb_present.v) | Icarus 14 | PASS, 29 encryptions, 31 cycles each |
| cocotb suite, 11 tests incl. new minimum-strobe-timing test | Icarus 14 + cocotb 1.9.2 | 11/11 (log: rtl_tests_v3.log) |
| Same suite on v2 | same | 11/11 (behaviour unchanged) |
| Minimum-timing test on v3 *without* data_r | same | FAILS: proves the input register is needed |
| Structural check (no multiple drivers / combinational loops) | Yosys 0.71 `check -assert` | pass |
| Compile with all warnings | Icarus `-Wall` | clean |
| Flip-flops after synthesis | Yosys 0.71 | v2 167, v3 194 (+27: 18 control copies, 8 data_r, 3 commands, 2 reset sync, -4 v2 artefact) |
| Duplicates kept? | Yosys | yes, after moving each copy into its own `(* keep *) always` block (a keep on a vector reg was NOT enough: copies were merged) |

Highest fanout after synthesis (generic SkyWater mapping, map_v2.v / map_v3.v):

| v2 | | v3 | |
|---|---|---|---|
| busy (uio_out[4]) | 223 | busy copy, state group | 33 |
| decoded enable | 85 | busy copy, key group | 21 |
| decoded enable | 64 | rst_n_sync | 18 |

Area cost (Yosys generic mapping): about +4.6 % logic. To be confirmed by LibreLane in Vulkos.

## v3a in Vulkos LibreLane: FAILED at placement

- Synthesis: 194 flip-flops (duplicates survived), 11,197 um2 (v2: 10,854).
- Pre-placement repair still inserted 65 fanout buffers; post-CTS hold repair
  found 154 hold endpoints and inserted 216 hold buffers (v2: 141 and 166).
- Detailed placement then failed (DPL-0036) on 20 instances: the tile was full.
- Cause: 27 extra flip-flops plus about 50 extra hold buffers. The new data_r
  register makes short flop-to-flop paths into the state and key registers.

## v3b: duplicate busy only (one change from v2)

| | v2 | v3a | v3b |
|---|---|---|---|
| Flip-flops | 167 | 194 | 172 |
| Highest fanout after synthesis | 223 | 33 | 33 |
| Synthesis area, same Yosys script | 9,425 um2 | 9,915 um2 | 9,387 um2 |
| Behaviour / timing vs v2 | - | +1 cycle internal latency | identical |
| Tests (Verilog tb + 11 cocotb) | pass | pass | pass |
