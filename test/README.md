# cocotb test suite: RTL and gate-level simulation

| File | Purpose |
|---|---|
| `test.py` | 11 tests: the Python model is the reference, and the chip is driven only through its pins |
| `cocotb_top.v` | Verilog wrapper that instantiates `tt_um_present` (with power pins at gate level) |
| `Makefile` | `make` runs RTL; `make GATES=yes` runs gate level |

## Tests

| Test | What it proves |
|---|---|
| `test_reset_state` | Outputs are clean 0/1 after reset, even though data and key flip-flops have no reset (X at gate level) |
| `test_official_vectors` | 4 official PRESENT vectors (independent truth) |
| `test_every_sbox_input` | Every S-box instance sees all 16 inputs in round 1 |
| `test_random_vectors` | N random encryptions back to back against `present.py` (default 1000 RTL, 200 gate level) |
| `test_inputs_ignored_while_busy` | load_key / load_pt / start during busy change nothing |
| `test_read_before_done_ignored` | read_next before a result is ignored and leaves loaded data intact |
| `test_long_start_strobe` | Start held 100 cycles gives exactly one encryption |
| `test_start_has_priority` | start + load_key together: start wins |
| `test_reset_mid_encryption` | Reset clears busy and done, then the chip recovers |
| `test_load_clears_done` | A new load clears done and blanks the output |
| `test_minimum_strobe_timing` | Spec timing limits at their tightest: strobes 3 high / 3 low, data changes as the strobe falls (added for v3; it caught that v3a needs its input register: removing it makes this test fail) |

Every encryption also checks busy lasts exactly 31 cycles.

## Results (Icarus Verilog 14 (devel) + cocotb 1.9.2)

| Run | Netlist | Result |
|---|---|---|
| RTL | `5B2_final/src/project.v` | 10/10 pass, incl. 1000 random encryptions (seed 2026) |
| Gate level | final post-layout netlist `final/pnl/tt_um_present.pnl.v` (2,089 cells, with power pins) | 10/10 pass, incl. 200 random (seed 2026) |
| Gate level, in Vulkos | same netlist, Icarus 12.0 (stable) + cocotb 2.1.0 | 10/10 pass, identical simulated times to the local run |
| Gate level, extra | same | 2000 random encryptions (seed 7): pass |
| Gate level, sabotaged | one XOR2 cell (_0751_) swapped for XNOR2 | 9/10 tests FAIL, e.g. official vector 1 gives ABB24C22431C0B7C instead of 5579C1387B228445 |

The sabotage run proves the gate-level simulation really exercises the netlist.
Logs, results.xml files and the pin waveform are in `results/verification/`.

Cell models: `sky130_cells_used.v` is the official SkyWater functional models
(github.com/google/skywater-pdk-libs-sky130_fd_sc_hd) of the 54 cell types in
the netlist, flattened with FUNCTIONAL, USE_POWER_PINS and UNIT_DELAY=#1, so no
PDK installation is needed. In these models only flip-flops carry a delay
(#1 clock-to-Q); combinational cells are zero-delay, which is why this checks
function, not timing.

## Checking the tests themselves (mutation testing)

Before running on real simulators, the suite was run against a cycle-accurate
Python copy of the v2 core, then against deliberately broken copies:

| Planted bug | Caught by |
|---|---|
| 30 rounds instead of 31 | 9 of 10 tests |
| One bit flipped in round 17 | 9 of 10 tests |
| read_next accepted before done | `test_read_before_done_ignored` |
| Load no longer clears done | `test_load_clears_done` |
| load_key accepted while busy | not caught: equivalent mutant (the round update already has priority over loading while busy) |

## Running

```sh
pip install cocotb pytest        # plus Icarus Verilog (brew install icarus-verilog)
make                             # RTL
cp <run>/final/pnl/tt_um_present.pnl.v gate_level_netlist.v
make GATES=yes                   # uses the bundled sky130_cells_used.v
N_RANDOM=5000 SEED=7 make        # more, or different, random tests
```

Results are in `results.xml`; the pin waveform is in `cocotb_top.vcd`.

Gate-level simulation checks function, not speed (UNIT_DELAY gives every
flip-flop the same nominal 1 ns delay). Speed is proven separately by static
timing analysis at all nine corners.
