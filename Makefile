# Simulation with Icarus Verilog.
#   make cla      -> CLA adder test
#   make all      -> every test that exists in this stage

IVERILOG = iverilog -g2005 -Wall
VVP      = vvp
BUILD    = sim_build

.PHONY: all cla clean

all: cla

$(BUILD):
	mkdir -p $(BUILD)

cla: | $(BUILD)
	$(IVERILOG) -o $(BUILD)/tb_cla_5bit.vvp rtl/cla_5bit.v tb/tb_cla_5bit.v
	cd $(BUILD) && $(VVP) tb_cla_5bit.vvp

clean:
	rm -rf $(BUILD)
