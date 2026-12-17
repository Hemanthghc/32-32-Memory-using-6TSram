# extract.tcl  (Magic, batch mode)
# Extract a SPICE netlist from a layout, for LVS or for post-layout simulation.
#
# Run from the repository root (inputs come from environment variables):
#   GDS=layout/sram6t.gds TOP=sram6t OUT=layout/build/sram6t.spice MODE=rc \
#   magic -dnull -noconsole -rcfile $PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc layout/extract.tcl
#
#   MODE=lvs  devices and connectivity only (for Netgen LVS)
#   MODE=rc   plus parasitic capacitance and resistance (for post-layout ngspice)
#
# Ports of the extracted subcircuit are the labels you made ports in Magic.
# Intermediate .ext/.sim files are written to layout/build/.

set gds  [file normalize $::env(GDS)]
set top  $::env(TOP)
set out  [file normalize $::env(OUT)]
set mode [expr {[info exists ::env(MODE)] ? $::env(MODE) : "rc"}]

file mkdir layout/build
cd layout/build

gds read $gds
load $top
select top cell

extract all

if {$mode eq "rc"} {
    ext2sim labels on
    ext2sim
    extresist tolerance 10
    extresist
    ext2spice lvs
    ext2spice cthresh 0
    ext2spice extresist on
} else {
    ext2spice lvs
}
ext2spice subcircuit top on
ext2spice -o $out
puts "extract.tcl: $top ($mode) -> $out"
quit -noprompt
