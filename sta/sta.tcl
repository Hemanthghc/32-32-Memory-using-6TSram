# Static Timing Analysis script for sram_addr_path (typical corner)
# Run from the repository root:  sta sta/sta.tcl   (or: make sta)
# Needs synth/sram_addr_path_netlist.v from Part B.
set lib $::env(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

# 1. Read Liberty timing library
read_liberty $lib

# 2. Read and link synthesized gate-level netlist
read_verilog synth/sram_addr_path_netlist.v
link_design sram_addr_path

# 3. Define a 10 ns virtual clock (purely combinational design)
set clk_period 10.0
create_clock -name vclk -period $clk_period

# 4. Set input and output delays relative to the virtual clock
set_input_delay 1.0 -clock vclk [all_inputs]
set_output_delay 1.0 -clock vclk [all_outputs]

# 5. Report worst setup slack to stdout
report_worst_slack -max

# 6. Save detailed critical path report
report_checks -path_delay max -digits 3 > sta/sram_addr_path_timing.rpt

# 7. Leave OpenSTA (otherwise it stays at its interactive prompt)
exit
