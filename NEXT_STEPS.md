# Remaining Steps: From Synthesis to Post-Layout Simulation

This guide lists everything that is still to be done, in order, with the exact commands. Everything runs inside the IIC-OSIC-TOOLS container. Background and explanations are in [README.md](README.md), sections 12 to 14.

## Status

| Done (in the repository) | Still to do (this guide) |
|---|---|
| RTL of the CLA and decoder; all RTL tests pass | Run synthesis, gate-level simulation, STA and LibreLane (Parts B, C, D) |
| Yosys, OpenSTA and LibreLane scripts | Run the transistor-level pre-layout simulation with the SKY130 models |
| SPICE netlists of the 6T cell, precharge and sense amplifier | Draw the Xschem schematics of these three circuits |
| Pre- and post-layout read path testbenches | Draw the Magic layouts of these three circuits, check DRC and LVS |
| Scripts for netlist conversion, tiling, extraction and wrapping | Tile the array, extract with parasitics, run the post-layout simulation |
| | Fill in the result tables and write the report |

The steps depend on each other in this order:

```
1 Setup -> 2 Part B -> 3 Part C -> 4 Part D ----------------------------+
              |                                                          |
              +--> 5 Pre-layout SPICE                                    v
6 Xschem --> 7 Magic layout -> 8 DRC/LVS -> 9 Tiling (-> 10 Merge) -> 11 Extraction -> 12 Post-layout SPICE
```

Steps 6 to 8 do not depend on Parts B to D, so one team member can start the layouts while the other runs the digital flow.

---

## Step 1: Setup

Start the container and open a terminal. Work inside `/foss/designs` (your `~/eda/designs` folder on the host), or the work is lost when the container stops.

```sh
cd /foss/designs
git clone https://github.com/Hemanthghc/32-32-Memory-using-6TSram.git
cd 32-32-Memory-using-6TSram

iverilog -V | head -1
yosys -V
sta -version
ngspice -v | head -2
echo $PDK_ROOT $PDK          # must show sky130A; if not: sak-pdk sky130A
```

Check that the RTL still passes:

```sh
make all
```

Expected:

```
PASS: 512 vectors checked, 0 errors
PASS: 64 vectors checked, 0 errors
PASS: 1056 vectors checked, 0 errors
```

All commands below run from the repository root unless a step says otherwise.

---

## Step 2: Part B, synthesis and gate-level simulation

```sh
mkdir -p synth
yosys -c synth/synth.tcl

CELLS=$PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/verilog
iverilog -g2012 -DFUNCTIONAL -DUNIT_DELAY=#1 -o gls \
    tb/tb_sram_addr_path.v \
    sim/sram_array_32x32_model.v \
    $CELLS/primitives.v \
    $CELLS/sky130_fd_sc_hd.v \
    synth/sram_addr_path_netlist.v
vvp gls
```

(`make synth` and `make gls` run the same commands.)

**Expected:** `PASS: 1056 vectors checked, 0 errors`. When `UNIT_DELAY` is defined, the testbench waits 50 ns per step, so outputs have settled before they are checked.

**Produces:** `synth/sram_addr_path_netlist.v` and `synth/sram_addr_path_stat.rpt`. Commit both.

**Record for the report** (from `synth/sram_addr_path_stat.rpt`):

| Metric | Value |
|---|---|
| Total number of cells | |
| Number of flip-flops | 0 (the address path is combinational) |
| Total cell area (µm²) | |
| The 3 most-used cell types and their counts | |
| Gate-level simulation result | |

---

## Step 3: Part C, static timing analysis

```sh
mkdir -p sta
sta sta/sta.tcl                       # T = 10 ns
```

Note the worst slack WNS, then compute:

- Tmin = 10 − WNS
- Fmax = 1000 / Tmin MHz

Run again at Tmin, rounded to 0.01 ns, and confirm the slack is close to 0:

```sh
T=<Tmin> sta sta/sta.tcl
```

**Produces:** `sta/sram_addr_path_timing.rpt`. Commit it.

**How to read it:** the clock is virtual and the design is combinational. Tmin includes the 1 ns input delay and the 1 ns output delay, so the logic delay alone is **Tmin − 2 ns**. Keep this number: step 5 compares it with ngspice.

**Record for the report:**

| Metric | Value |
|---|---|
| Worst slack at T = 10 ns (ns) | |
| Tmin (ns) | |
| Fmax (MHz) | |
| Slack at T = Tmin (ns) | |
| Logic delay, Tmin − 2 (ns) | |
| Critical path start point and end point | |
| Cells on the critical path, in order | |

---

## Step 4: Part D, LibreLane

1. In `pnr/config.json`, set `CLOCK_PERIOD` to 1.2 × Tmin, rounded up to the next 0.5 ns.
2. Run the flow:

```sh
cd pnr
librelane config.json                 # or: python3 -m librelane config.json
cd ..
sh scripts/collect_pnr.sh             # copies metrics.json and the GDS of the newest run into pnr/
klayout pnr/sram_addr_path.gds        # look at the layout
```

The run must end with **0 DRC errors, 0 LVS errors and setup slack ≥ 0**. If timing fails, increase `CLOCK_PERIOD` by 0.5 ns and run again. If the floorplan or power grid step fails, check that `FP_SIZING` is `"absolute"` and `DIE_AREA` is `[0, 0, 150, 150]`. Record every attempt in the "LibreLane attempts" table in README section 12.

**Produces:** `pnr/metrics.json` and `pnr/sram_addr_path.gds`. Commit both. Never commit `pnr/runs/`; it is already in `.gitignore`.

**Record for the report** (search `metrics.json` for `instance__count`, `core__area`, `wirelength`, `setup__ws`, `drc`, `lvs`):

| Metric | Value |
|---|---|
| CLOCK_PERIOD used (ns), number of runs | |
| Core area (µm²) | |
| Cells after synthesis / after place and route | |
| Kinds of cells added (tap, fill, decap, buffer) | |
| Wirelength (µm) | |
| Setup slack (ns) | |
| DRC errors / LVS errors | |

Take two KLayout screenshots: the whole die, and a zoomed view showing cell rows and metal wires.

---

## Step 5: Pre-layout read path in ngspice

Needs step 2 (the synthesized netlist).

```sh
make spice-cell       # one 6T cell: BL discharges and the cell keeps Q = 0
make spice-sa         # sense amplifier resolves a 100 mV difference both ways
make spice-pre        # converts the Part B netlist, then simulates the full read path
```

`make spice-setup` runs first by itself. It writes `spice/pdk.spice`, which points ngspice at the SKY130 transistor models (corner `tt`) and the standard-cell SPICE library. `make spice-pre` also writes `spice/build/sram_addr_path.spice`: the CLA and decoder as transistors.

**Expected last lines:**

```
PASS: cell read, BL discharged and the cell kept Q = 0 (read stable)
PASS: sense amp resolved both polarities
PASS: read path, rows 2, 5, 17, 30, 0 read as 0, 1, 1, 0, 0
```

**Tune the sense timing.** `t_wl_dv` is the time for BL and BLB to differ by 100 mV after the word line rises. `tsae` (default 0.8 ns after `en`) is when the sense amplifier fires. With only 32 cells the bit line is light and may discharge fully before 0.8 ns. If `t_sae_dout` is negative, or `dv_at_sae` is much larger than 0.2 V, lower `tsae` in `spice/read_path_common.spice` (`.param tsae=...`) so that `dv_at_sae` is about 100–200 mV. Rerun and keep that value for step 12.

**Cross-check with Part C:** `t_addr_wl` (address → word line, from ngspice) should be close to the logic delay Tmin − 2 ns from OpenSTA. They will not match exactly: ngspice simulates one specific address change, while OpenSTA reports the worst path.

**Optional, other process corners:** `make spice-pre CORNER=ss` (also `ff`, `sf`, `fs`). The `sf` corner is the hardest for the cell, and `ss` gives the slowest read.

**Record:** copy the measurement lines into the pre-layout column of the results table in README section 14. To view waveforms: `ngspice` in the `spice/` folder, then `load read_path.raw` and `plot v(wl_2) v(bl) v(blb) v(sae) v(dout)`.

---

## Step 6: Xschem schematics of the custom circuits

The README promises schematics of the custom circuits, so draw them in Xschem with the transistors and sizes from these netlists:

| Circuit | Netlist to match | Ports |
|---|---|---|
| 6T cell | `spice/cells/sram6t.spice` | `bl blb wl vdd vss` |
| Precharge | `spice/cells/precharge.spice` | `bl blb pre_b vdd` |
| Sense amplifier | `spice/cells/sense_amp.spice` | `bl blb sae dout vdd vss` |

1. Start `xschem` and create a schematic per circuit. Use the `sky130_fd_pr` devices `nfet_01v8` and `pfet_01v8`, with W and L from the netlist (L = 0.15 µm everywhere).
2. Add pins with exactly the port names above, and make a symbol for each schematic.
3. Export the SPICE netlist (Netlist button) and compare it with the file in `spice/cells/`: same devices, same sizes, same connections.

If you change a size in Xschem, change it in `spice/cells/` too, or replace that file with the Xschem netlist. The subcircuit name and port names must stay the same, because the testbenches and LVS use them. Then rerun step 5.

Save the schematics in a new folder, for example `xschem/`, and commit them.

---

## Step 7: Magic layouts of the custom circuits

Draw **one** of each circuit. The array is built from copies of them in step 9.

```sh
mkdir -p layout
cd layout
magic -rcfile $PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc
```

For each circuit:

1. **Create the cell:** type `load sram6t` in the Magic console. Use exactly these names: `sram6t`, `precharge`, `sense_amp`.
2. **Place transistors:** use the device generator (menu Devices 1 → `nfet_01v8` / `pfet_01v8`) with the W and L from step 6. The generator makes each transistor DRC-correct on its own.
3. **Wire them:** draw the wires in `locali` and `metal1`, with contacts where layers meet.
4. **Make the pins ports:** add a label on each pin with Edit → Text, and enable **Port**. Port names are the same as in step 6. Their order does not matter.
5. **Label the storage nodes (sram6t only):** put plain labels (not ports) named `q` and `qb` on the two storage nodes. The post-layout testbench sets the stored data on these nodes. Without them, ngspice prints `IC on non-existent node`.
6. **Design for tiling:** the cells must connect just by being placed next to each other:
   - `bl` and `blb` run vertically, straight through the top and bottom edges of the cell, at the same x positions in all three circuits;
   - `wl`, `vdd` and `vss` run horizontally, straight through the left and right edges;
   - `precharge` and `sense_amp` are exactly as wide as `sram6t`.
7. **Save** the editable layout and the GDS:

```
save sram6t
gds write sram6t.gds
```

Commit `layout/*.mag` and `layout/*.gds`. The scripts expect `layout/sram6t.gds`, `layout/precharge.gds` and `layout/sense_amp.gds`.

---

## Step 8: DRC and LVS of the custom cells

**DRC**, in the Magic console with the cell loaded:

```
drc check
drc count          # must be 0
drc why            # explains each error under the cursor box
```

**LVS**, from the repository root:

```sh
make lvs CELL=sram6t
make lvs CELL=precharge
make lvs CELL=sense_amp
```

Each one extracts the layout (`layout/build/<cell>_lvs.spice`) and compares it with `spice/cells/<cell>.spice` using Netgen. The last lines must say the circuits match uniquely. The full report is in `layout/build/<cell>_lvs.out`.

**If LVS fails**, check in this order:
1. Port names in the layout match the SPICE subcircuit.
2. Every transistor has the same W and L as the netlist.
3. Wells and substrate connect to `vdd` and `vss`: n-well to `vdd` for the PMOS, p-substrate to `vss` for the NMOS.

---

## Step 9: Tile the array

```sh
make tile
```

This writes `layout/build/sram_array.gds`: 32 × 32 cells, a row of 32 precharge circuits above, and a row of 32 sense amplifiers below. It prints the cell pitch and the total size.

Options, passed to KLayout with `-rd` (see the top of `layout/tile_array.py`):

| Option | Use |
|---|---|
| `pitch_x=<µm>`, `pitch_y=<µm>` | Pitch to use when the cell's bounding box is not its tiling pitch (for example, a well that sticks out) |
| `mirror=1` | Mirror every second row, so neighbouring rows share a `vss` rail |
| `dig_gds=pnr/sram_addr_path.gds` | Also place the CLA + decoder block to the left of the array |

For example:

```sh
klayout -b -r layout/tile_array.py -rd cell_gds=layout/sram6t.gds -rd pre_gds=layout/precharge.gds \
    -rd sa_gds=layout/sense_amp.gds -rd out_gds=layout/build/sram_array.gds -rd mirror=1
```

If the script warns that `precharge` or `sense_amp` is not one cell pitch wide, fix their width in Magic (step 7.6). Open the result with `klayout layout/build/sram_array.gds` and check that `bl`/`blb` run continuously from the precharge row through all 32 cells into the sense amplifiers. Run DRC on the array in KLayout or Magic: cells that are each clean can still break rules where they meet.

---

## Step 10 (optional): Merge with the CLA + decoder

The word line wires from the decoder to the array are not drawn by any script.

1. Tile with `-rd dig_gds=pnr/sram_addr_path.gds` so the digital block is placed next to the array.
2. Open the result in Magic (`gds read layout/build/sram_array.gds`, then `load sram_array`).
3. Draw a metal wire from each decoder output pin `wl[k]` to the `wl` rail of row k, for all 32 rows.
4. Run DRC on the merged layout. LVS of the whole memory is possible but needs a top-level schematic netlist.

Without this step, the post-layout simulation is still valid: step 12 connects the blocks in the SPICE netlist instead. It then leaves out only the parasitics of the decoder-to-array wires.

---

## Step 11: Extraction with parasitics

```sh
make extract CELL=sram6t
make extract CELL=precharge
make extract CELL=sense_amp
make extract CELL=sram_addr_path GDS=pnr/sram_addr_path.gds
```

Each writes `layout/build/<cell>_rc.spice`: the transistors plus the resistance and capacitance of the wires. Look at the `.subckt` line of each file and note the port names Magic used.

---

## Step 12: Post-layout read path in ngspice

```sh
make wrap-post        # spice/post/*.spice: extracted netlists with the schematic names and port order
make spice-post       # same five reads as step 5, now with the extracted netlists
```

If `make wrap-post` stops with `extracted port ... not found`, the error lists the ports the extracted file has. Edit that line of the `wrap-post` target in the `Makefile` to use them. For example, if the digital block's power pins are `VPWR` and `VGND`, the mapping `vdd:VPWR,VPB vss:VGND,VNB` is already set up. The syntax is described at the top of `scripts/spice_wrap.py`.

Use the same `tsae` as in step 5, so pre- and post-layout are directly comparable.

**Expected:** `PASS: read path, rows 2, 5, 17, 30, 0 read as 0, 1, 1, 0, 0`, with larger delays than in step 5.

**Record:** fill in the post-layout column of the results table in README section 14, and compute the increase:

| Measurement | Pre-layout | Post-layout | Increase |
|---|---|---|---|
| `t_addr_wl` (ns) | | | |
| `t_en_wl` (ns) | | | |
| `t_wl_dv` (ns) | | | |
| `t_wl_dout` (ns) | | | |
| `t_sae_dout` (ns) | | | |
| Read path result | | | |

The largest increases are expected on the word lines and bit lines, because they are the longest wires.

---

## Step 13: Commit, report, check

**Commit:**
- Part B: `synth/sram_addr_path_netlist.v`, `synth/sram_addr_path_stat.rpt`
- Part C: `sta/sram_addr_path_timing.rpt`
- Part D: `pnr/config.json` (with your final `CLOCK_PERIOD`), `pnr/metrics.json`, `pnr/sram_addr_path.gds`
- Layouts: `layout/*.mag`, `layout/*.gds`
- Schematics: `xschem/`
- README: team names and roll numbers, filled tables, LibreLane attempt log

**Do not commit:** `pnr/runs/`, `layout/build/`, `spice/build/`, `spice/post/`, `spice/pdk.spice`, `*.raw` (all in `.gitignore`), or any foundry model file such as TSMC 180 nm.

**Final checklist:**

- [ ] Gate-level simulation prints PASS (step 2)
- [ ] Tmin, Fmax and the critical path recorded (step 3)
- [ ] LibreLane: 0 DRC, 0 LVS, slack ≥ 0; two screenshots (step 4)
- [ ] Pre-layout: cell, sense amp and read path PASS; `tsae` tuned (step 5)
- [ ] Xschem schematics match `spice/cells/` (step 6)
- [ ] Magic: DRC count 0 and LVS match for all three cells (steps 7–8)
- [ ] Array tiled; bit lines continuous (step 9)
- [ ] Post-layout read path PASS; pre/post table filled (steps 11–12)
- [ ] OpenSTA and ngspice address → word line delays compared (steps 3 and 5)

---

## Troubleshooting

| Problem | Likely cause | What to do |
|---|---|---|
| `PDK_ROOT is not set` or `.lib file not found` | PDK not selected | `sak-pdk sky130A`, then `echo $PDK_ROOT $PDK` |
| Gate-level simulation prints FAIL but RTL passes | Missing cell model files | Use the exact command in step 2, including `primitives.v` |
| `sta` stays at a `%` prompt | Old script without `exit` | Pull the latest repository; `sta/sta.tcl` ends with `exit` |
| `netlist_to_spice: cell ... is not in ...` | Netlist and SPICE library from different libraries | Synthesis must use `sky130_fd_sc_hd`, the same library as the SPICE file |
| ngspice is very slow | Many transistors in the full read path | Make sure `spice/.spiceinit` is used (run from `spice/`, as the make targets do) |
| `IC on non-existent node` in the post-layout run | Storage nodes not labelled | Label `q` and `qb` in the Magic layout of `sram6t` (step 7.5), then extract again |
| `t_sae_dout` negative | Sense amplifier fires after the bit line already swung | Lower `tsae` (step 5) |
| LVS mismatch | Port names, sizes or well taps differ | See step 8 |
| `spice_wrap: extracted port ... not found` | Magic port names differ | Edit the `wrap-post` line in the `Makefile` (step 12) |
| LibreLane fails at floorplan or power grid | Die area settings | Check `FP_SIZING` and `DIE_AREA` in `pnr/config.json` |
