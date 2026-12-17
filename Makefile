# RTL simulation (Icarus Verilog), synthesis (Yosys), gate-level simulation,
# static timing (OpenSTA) and place and route (LibreLane).
#
#   make all      -> every RTL test (cla, decoder, top)
#   make cla      -> CLA adder test
#   make decoder  -> 5-to-32 decoder test
#   make top      -> address path + full read path (behavioural array)
#   make synth    -> Part B: synthesise to sky130_fd_sc_hd cells   (needs PDK_ROOT)
#   make gls      -> Part B: run the top testbench on the netlist  (needs PDK_ROOT)
#   make sta      -> Part C: static timing analysis of the netlist (needs PDK_ROOT)
#   make pnr      -> Part D: LibreLane RTL-to-GDS flow
#   make collect  -> Part D: copy metrics.json and the GDS into pnr/

IVERILOG = iverilog -g2005 -Wall
VVP      = vvp
BUILD    = sim_build
RTL      = rtl/cla_5bit.v rtl/predecoder_2to4.v rtl/predecoder_3to8.v \
           rtl/decoder_5to32.v rtl/sram_addr_path.v
INIT     = +INIT_FILE=../sim/sram_init.hex

CELLS      = $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog
UNIT_DELAY = \#1

.PHONY: all cla decoder top synth gls sta pnr collect check-pdk clean

all: cla decoder top

$(BUILD):
	mkdir -p $(BUILD)

cla: | $(BUILD)
	$(IVERILOG) -o $(BUILD)/tb_cla_5bit.vvp rtl/cla_5bit.v tb/tb_cla_5bit.v
	cd $(BUILD) && $(VVP) tb_cla_5bit.vvp

decoder: | $(BUILD)
	$(IVERILOG) -o $(BUILD)/tb_decoder_5to32.vvp rtl/predecoder_2to4.v rtl/predecoder_3to8.v rtl/decoder_5to32.v tb/tb_decoder_5to32.v
	cd $(BUILD) && $(VVP) tb_decoder_5to32.vvp

top: | $(BUILD)
	$(IVERILOG) -o $(BUILD)/tb_sram_addr_path.vvp $(RTL) sim/sram_array_32x32_model.v tb/tb_sram_addr_path.v
	cd $(BUILD) && $(VVP) tb_sram_addr_path.vvp $(INIT)

check-pdk:
	@test -n "$(PDK_ROOT)" || (echo "PDK_ROOT is not set" && exit 1)

synth: check-pdk
	mkdir -p synth
	yosys -c synth/synth.tcl

gls: check-pdk | $(BUILD)
	iverilog -g2012 -DFUNCTIONAL -DUNIT_DELAY=$(UNIT_DELAY) -o $(BUILD)/gls.vvp \
	    tb/tb_sram_addr_path.v \
	    sim/sram_array_32x32_model.v \
	    $(CELLS)/primitives.v \
	    $(CELLS)/sky130_fd_sc_hd.v \
	    synth/sram_addr_path_netlist.v
	cd $(BUILD) && $(VVP) gls.vvp $(INIT)

sta: check-pdk
	mkdir -p sta
	sta sta/sta.tcl

pnr:
	librelane librelane/sram_addr_path/config.json

collect:
	sh scripts/collect_pnr.sh

clean:
	rm -rf $(BUILD)
