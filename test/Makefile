# cocotb Makefile for tt_um_present, following the Tiny Tapeout template.
#
#   make                 RTL simulation of src/project.v
#   make GATES=yes       gate-level simulation of gate_level_netlist.v
#
# Gate level needs PDK_ROOT set (the folder that contains sky130A) and the
# flow's final powered netlist copied here as gate_level_netlist.v
# (in a LibreLane run: final/pnl/tt_um_present.pnl.v).

SIM ?= icarus
TOPLEVEL_LANG ?= verilog

# The exact file that is hardened: in this repo 5B2_final/src/project.v,
# in a Tiny Tapeout GitHub repo src/project.v.
SRC_DIR ?= $(PWD)/../5B2_final/src
PROJECT_SOURCES = project.v

ifneq ($(GATES),yes)

# RTL simulation
SIM_BUILD = sim_build/rtl
VERILOG_SOURCES += $(addprefix $(SRC_DIR)/,$(PROJECT_SOURCES))

else

# Gate-level simulation: SkyWater cell models + the flow's netlist
SIM_BUILD = sim_build/gl
COMPILE_ARGS += -DGL_TEST
COMPILE_ARGS += -DFUNCTIONAL
COMPILE_ARGS += -DUSE_POWER_PINS
COMPILE_ARGS += -DSIM
COMPILE_ARGS += -DUNIT_DELAY=\#1
# Cell models: our bundled copy of the official SkyWater functional models
# if present (sky130_cells_used.v), otherwise the PDK's own files.
CELLS := $(wildcard $(PWD)/sky130_cells_used.v $(PWD)/test/sky130_cells_used.v)
ifeq ($(CELLS),)
CELLS += $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog/primitives.v
CELLS += $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v
endif
VERILOG_SOURCES += $(CELLS)
VERILOG_SOURCES += $(PWD)/gate_level_netlist.v

endif

export GATES
COMPILE_ARGS += -I$(SRC_DIR)
VERILOG_SOURCES += $(PWD)/cocotb_top.v

# Names for both cocotb 1.x and 2.x
TOPLEVEL = cocotb_top
COCOTB_TOPLEVEL = cocotb_top
MODULE = test
COCOTB_TEST_MODULES = test

include $(shell cocotb-config --makefiles)/Makefile.sim
