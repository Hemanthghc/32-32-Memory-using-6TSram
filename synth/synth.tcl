# Logic Synthesis script for sram_addr_path (purely combinational)
# Run from the repository root:  yosys -c synth/synth.tcl   (or: make synth)
set lib $::env(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

# 1. Read all RTL files
yosys read_verilog \
    rtl/cla_5bit.v \
    rtl/predecoder_2to4.v \
    rtl/predecoder_3to8.v \
    rtl/decoder_5to32.v \
    rtl/sram_addr_path.v

# 2. Generic synthesis and flatten hierarchy
yosys synth -top sram_addr_path -flatten

# 3. Map combinational logic to SKY130 standard cells
# (dfflibmap is omitted because sram_addr_path has no flip-flops)
yosys abc -liberty $lib

# 4. Clean unused wires and cells
yosys opt_clean -purge

# 5. Generate cell count and area report
yosys tee -o synth/sram_addr_path_stat.rpt stat -liberty $lib

# 6. Write gate-level netlist
yosys write_verilog -noattr synth/sram_addr_path_netlist.v
