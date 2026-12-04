# PRESENT-80 on Tiny Tapeout (5B2 Integrated Electronic Devices)

A round-based implementation of the PRESENT-80 lightweight block cipher
(Bogdanov et al., CHES 2007) in one Tiny Tapeout 1x1 tile, SkyWater SKY130,
hardened with LibreLane (through Vulkos).

**Final design** (`5B2_final/`, git tag `final`).
89.3 % of the tile; timing met at all 9 corners (worst setup slack +6.42 ns at
ss_100C_1v60, i.e. about 73 MHz possible, run at 50 MHz); 3.68 mW; DRC 0, LVS 0, antenna 0.
Verified by a Verilog testbench and 11 cocotb tests on both the RTL and the
post-layout gate-level netlist.

**Logbook**: `5B2_logbook.pdf` in the root of this repository. Download it to view. 

## Repository layout

| Folder | Contents |
|---|---|
| `model/` | Python model (`present.py`, matches the paper's 4 test vectors) and pytest tests; generators for the Verilog testbenches |
| `hw/` | Verilog source (final design) and unit testbenches; `hw/archive/` holds every other version |
| `test/` | cocotb suite (RTL and gate level), Makefiles, bundled SkyWater cell models |
| `5B2_final/` | **The final design for evaluation**: the Vulkos project exactly as run (config.json, Makefile, src/, tb/, test/) plus its layout images, metrics and logs |
| `5B2_final/docs/` | Interface specification |
| `results/runs/` | Every LibreLane run: metrics.json + a one-line description, comparison tables |
| `results/analysis/` | Slew/fanout analysis, area breakdown vs the PRESENT paper, v3 pre-checks |
| `results/verification/` | Simulation and gate-level logs, results.xml, sabotage test |
| `results/figures/` | Clock-sweep figures |
| `tools/` | `build_project.py`, `collect_metrics.py`, `plot_clock_sweep.py` |
| `5B2_logbook.pdf` | Logbook (PDF) |

## Version history (tags)

| Tag | Design | Result |
|---|---|---|
| `v1-too-big` | v1: every register reset, final key addition on all 64 bits, 32 cycles | Did not fit: 74 % after synthesis, ~92 % after repair, detailed placement failed (DPL-0036). Source not preserved; described in the logbook |
| `v2` | v2: no reset on 144 data/key flip-flops, final key addition on the 8-bit output, 31 cycles | Fits (89.3 %), signs off clean |
| `v3a-did-not-fit` | v3a: duplicated control, registered commands, input register, reset synchroniser | Fanout 223 -> 33, but +27 FF and +50 hold buffers: DPL-0036 |
| `v3b-faster` | v3b: only `busy` duplicated | Fits; setup slack +56 % but more slew violations |
| `final` | Final design: the v2 architecture with PL_TARGET_DENSITY_PCT = 77 | Fits (89.3 %), signs off clean, no GPL-0302 warning |

The project was developed in the Vulkos web IDE; this repository was assembled from that work
afterwards. Run folders in `results/runs/` are numbered in the order the runs were done.

## Reproducing

```bash
cd model && pytest -v                          # Python model
cd test && make                                # cocotb on RTL (Icarus + cocotb)
cd test && make GATES=yes                      # cocotb on the gate-level netlist
python3 tools/collect_metrics.py               # table of every LibreLane run
python3 tools/plot_clock_sweep.py              # clock-sweep figures
```
In Vulkos: create a project from `5B2_final/`, then Simulate, Tools -> cocotb, Run LibreLane.
