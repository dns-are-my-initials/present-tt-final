- `metrics.json`: LibreLane metrics of the final run (all corners).
- `rtl_run.log`, `gl_run_vulkos.log`: cocotb on the RTL and on the post-layout netlist.
- `gl_sabotaged_xnor.log`: one XOR cell replaced by an XNOR in the netlist; 9 of 10 tests fail (only
  `test_reset_state`, which runs no encryption, passes).
- `clock_sweep_slack.png`, `clock_sweep_power.png`: clock-period sweep, 10 to 25 ns.
