# Makefile for the Vulkos cocotb tool (version 3). Save it as "Makefile" in the
# PROJECT ROOT. Vulkos runs plain `make` with no options, so the
# RTL / gate-level switch is the GATES line below.
#
# Expects in the project:  src/project.v
#                          test/cocotb_top.v  test/test.py  test/present.py
# Gate level also needs (stored as .txt so Vulkos does not scan them as design
# files; with .v it asks you to choose a top module among ~440 cells):
#   test/gate_level_netlist.txt  copy of artifacts/final/pnl/tt_um_present.pnl.v
#   test/sky130_cells.txt        official SkyWater cell models

GATES ?= no          # change to: yes   for gate-level simulation

SIM ?= icarus
TOPLEVEL_LANG ?= verilog

ifneq ($(strip $(GATES)),yes)
SIM_BUILD = sim_build/rtl
VERILOG_SOURCES += $(PWD)/src/project.v
else
SIM_BUILD = sim_build/gl
COMPILE_ARGS += -DGL_TEST -DFUNCTIONAL -DUSE_POWER_PINS -DSIM -DUNIT_DELAY=\#1
# Cell models: bundled official SkyWater functional models (test/sky130_cells_used.v),
# otherwise the PDK's own files if PDK_ROOT is set.
CELLS := $(wildcard $(PWD)/test/sky130_cells.txt $(PWD)/test/sky130_cells_used.v)
ifeq ($(CELLS),)
ifeq ($(PDK_ROOT),)
$(error GATE LEVEL: test/sky130_cells.txt not found (check the file name and that it is inside test/))
endif
CELLS := $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog/primitives.v $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v
endif
NETLIST := $(firstword $(wildcard $(PWD)/test/gate_level_netlist.txt $(PWD)/test/gate_level_netlist.v))
ifeq ($(NETLIST),)
$(error GATE LEVEL: test/gate_level_netlist.txt not found (copy artifacts/final/pnl/tt_um_present.pnl.v into it))
endif
$(info GATE LEVEL: netlist = $(NETLIST))
$(info GATE LEVEL: cell models = $(CELLS))
VERILOG_SOURCES += $(CELLS) $(NETLIST)
endif

export GATES := $(strip $(GATES))
export PYTHONPATH := $(PWD)/test:$(PYTHONPATH)
VERILOG_SOURCES += $(PWD)/test/cocotb_top.v

TOPLEVEL = cocotb_top
COCOTB_TOPLEVEL = cocotb_top
MODULE = test
COCOTB_TEST_MODULES = test

include $(shell cocotb-config --makefiles)/Makefile.sim
