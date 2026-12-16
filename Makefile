# Simulation with Icarus Verilog.
#   make cla      -> CLA adder test
#   make decoder  -> 5-to-32 decoder test
#   make top      -> address path + full read path (behavioural array)
#   make all      -> every test that exists in this stage

IVERILOG = iverilog -g2005 -Wall
VVP      = vvp
BUILD    = sim_build
RTL      = rtl/cla_5bit.v rtl/predecoder_2to4.v rtl/predecoder_3to8.v \
           rtl/decoder_5to32.v rtl/sram_addr_path.v

.PHONY: all cla decoder top clean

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
	cd $(BUILD) && $(VVP) tb_sram_addr_path.vvp

clean:
	rm -rf $(BUILD)
