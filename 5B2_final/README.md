# 5B2_final: final design for evaluation

PRESENT-80 block cipher (64-bit block, 80-bit key, 31 rounds, one round per clock cycle) on one
Tiny Tapeout 1x1 tile, SkyWater SKY130 (`sky130_fd_sc_hd`, 1.8 V). Top module: `tt_um_present`.
This folder is the complete Vulkos project used for the final LibreLane run, plus its results.

## Results of the final run (`results/metrics.json`)

| | |
|---|---|
| Area | 1x1 tile, 89.3 % utilisation; 2,089 instances (890 logic cells, 167 flip-flops); logic 2,892 GE |
| Timing (50 MHz) | met at all 9 corners; worst setup slack +6.42 ns (ss), worst hold slack +0.108 ns (ff); max ~73 MHz at ss |
| Power (50 MHz, typical) | 3.68 mW total; leakage 18 nW; ~2.3 nJ per encryption |
| Sign-off | DRC 0, LVS 0, antenna 0; worst IR drop 0.14 mV |
| Verification | cocotb suite through the pins against the Python model, on the RTL and on the post-layout netlist |

## Contents

| Path | What it is |
|---|---|
| `src/project.v` | Final RTL (all modules in one file, as Vulkos requires) |
| `config.json` | LibreLane configuration (CLOCK_PERIOD 20 ns, PL_TARGET_DENSITY_PCT 77); every setting commented |
| `tt.json` | Tiny Tapeout project information (pinout, description) |
| `tb/tb.v` | Verilog testbench for Vulkos Simulate (official vectors, random blocks, cycle-count monitor) |
| `test/` | cocotb test suite: `test.py`, Python model `present.py`, wrapper `cocotb_top.v`, post-layout netlist `gate_level_netlist.txt`, SkyWater cell models `sky130_cells.txt` (stored as .txt so Vulkos does not treat them as design files) |
| `Makefile` | cocotb build; set `GATES ?= yes` to simulate the post-layout netlist |
| `layout/` | Images of the final layout; add the GDS here (see below) |
| `results/` | Final `metrics.json`, simulation logs (RTL, gate level, sabotaged netlist), clock-sweep plots |
| `docs/spec.md` | Interface specification: pins, loading sequence, strobe timing |

## How to reproduce (Vulkos)

1. Create a project from this folder.
2. Simulate: runs `tb/tb.v`; expect `PASS tt_um_present: 29 encryptions correct, 31 cycles each`.
3. Tools -> cocotb: RTL tests. With `GATES ?= yes` in the Makefile: the same tests on the post-layout netlist.
4. Run LibreLane: should reproduce `results/metrics.json`.

## Pinout

| Pin | Function |
|---|---|
| `ui_in[7:0]` | data byte (key and plaintext loading) |
| `uio_in[0]` / `[1]` | `load_key` (10 bytes) / `load_pt` (8 bytes), one byte per rising edge, most significant byte first |
| `uio_in[2]` / `[3]` | `start` / `read_next` |
| `uio_out[4]` / `[5]` | `busy` (31 cycles) / `done` |
| `uo_out[7:0]` | ciphertext byte, 0 until `done` |

Each strobe must be at least 3 clock cycles high and 3 low (2-flip-flop synchronisers and edge detectors).

The full design history, the reference model, all runs and analyses are in the rest of the
repository; the logbook is `5B2_logbook.pdf`.
