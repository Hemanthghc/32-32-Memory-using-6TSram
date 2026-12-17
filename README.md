# 32 × 32-bit SRAM System Using 6T Cells
 
Design and characterization of a 32-word, 32-bit-wide SRAM read path using open-source tools and the SKY130 PDK.
 
---
 
## 1. Project Overview
 
> **Why this section:** It tells a reader in a few lines what is being built, before any technical detail.
 
This project designs a complete 32 × 32-bit SRAM system using SKY130 standard cells for the digital logic and custom transistor-level circuits for the memory. The memory stores 32 words of 32 bits each (1,024 bits in total) and selects a word using a 5-bit effective address. The system consists of an address adder, a row decoder, a 6T SRAM cell array and sense amplifiers.
 
## 2. Problem Statement
 
> **Why this section:** It defines the task the project must solve, which is the core of a project statement.
 
Design an SRAM system that computes an effective address, activates exactly one of 32 word lines, and reads out the 32-bit word stored in that row. The design must be functionally correct and should minimize the delay along the critical path.
 
## 3. Objectives
 
> **Why this section:** It gives measurable goals against which the finished work can be checked.
 
- Build each functional block of the memory system.
- Verify the behaviour of each block through simulation.
- Characterize the 6T SRAM cell accurately.
- Evaluate the performance of the overall system.
- Minimize critical-path delay.
 
## 4. Scope
 
> **Why this section:** It states what is and is not covered, so the project is judged fairly.
 
| In scope | Out of scope |
|---|---|
| Address generation using a CLA | Write operation design |
| 5-to-32 word line decoding | Write operation simulation |
| Hold and read behaviour of the 6T cell | |
| Sense amplifiers and bit line precharge | |
 
## 5. System Architecture
 
> **Why this section:** It shows how the blocks connect, so each later section has a clear place in the whole.
 
```mermaid
flowchart LR
    A[Base address: 5 bits] --> C[5-bit CLA adder]
    B[Offset: 3 bits] --> C
    C -->|5-bit effective address| D[5-to-32 decoder]
    EN[Enable] --> D
    D -->|WL 0 to WL 31| E[32 x 32 SRAM array]
    E -->|BL and BLB pairs| F[Sense amplifiers]
    F --> G[32-bit data out]
```
 
## 6. Tools and Design Approach
 
> **Why this section:** It states how each block is built, so others can reproduce the work without commercial tools.
 
| Block | How it is built |
|---|---|
| CLA adder, 5-to-32 decoder | Verilog, implemented with `sky130_fd_sc_hd` standard cells using LibreLane |
| 6T SRAM cell, precharge, sense amplifiers | Custom transistor-level design |
 
The 6T cell is custom because the standard cell library does not include it.
 
| Task | Tool |
|---|---|
| Schematic entry | Xschem |
| Circuit simulation | ngspice |
| Logic implementation | LibreLane |
| Custom layout and parasitic extraction | Magic |
| Layout viewing and DRC | KLayout, Magic |
| Layout vs. schematic (LVS) | Netgen |
 
## 7. Design Blocks
 
> **Why this section:** It explains what each block does and why it was chosen.
 
### 7.1 Carry Lookahead Adder (CLA)
 
The CLA adds the address values along with a carry-in. It uses generate and propagate signals to compute carries in parallel, so it does not wait for a carry to ripple through each stage. This makes it faster than a ripple-carry adder and helps reduce memory access time.
 
The 3-bit offset is extended with zeros to 5 bits and added to the 5-bit base address. The lower 5 bits of the result index the memory.
 
### 7.2 5-to-32 Decoder
 
The decoder converts the 5-bit address into one active word line. To reduce delay, it uses predecoding:
 
- The upper 2 bits drive a 2-to-4 predecoder.
- The lower 3 bits drive a 3-to-8 predecoder.
- The final stage combines the two sets of outputs to produce `WL[0]` to `WL[31]`.
 
When `EN` is high, only the selected word line is active. When `EN` is low, all word lines stay off.
 
### 7.3 6T SRAM Cell
 
Each cell stores one bit using six transistors:
 
- **Four transistors** form two cross-coupled inverters that hold the value at nodes `Q` and `Q'`.
- **Two access transistors** connect these nodes to the bit lines `BL` and `BLB` when the word line is high.
 
SRAM keeps its data as long as power is supplied and needs no refresh cycles, unlike DRAM.
 
### 7.4 SRAM Array
 
| Element | Role |
|---|---|
| 32 rows | One memory word per row |
| 32 columns | One bit position per column |
| Word line (WL) | Selects the row |
| Bit line pair (BL, BLB) | Carries the stored value during a read |
 
### 7.5 Sense Amplifiers
 
During a read, a cell creates only a small voltage difference between `BL` and `BLB`. The sense amplifiers detect this difference and amplify it to a full-swing digital output.
 
### 7.6 Bit Line Precharge
 
Before each read, the precharge circuit charges `BL` and `BLB` to the supply voltage and is then turned off before the word line rises.
 
## 8. Operating Modes
 
> **Why this section:** It describes how the memory behaves, which defines what the simulations must show.
 
| Mode | Word line | Behaviour | Status |
|---|---|---|---|
| Hold | Low | Cells are isolated from the bit lines and keep their data | Covered |
| Read | High | The selected row drives a differential voltage onto the bit lines | Main focus |
| Write | High | Bit line drivers overwrite the cell data | Not included |
 
## 9. Methodology
 
> **Why this section:** It gives the order of work, showing how the design goes from address to data.
 
1. Design and simulate the 6T cell, precharge circuit and sense amplifier in Xschem and ngspice.
2. Lay them out in Magic, run DRC and LVS, and extract parasitics.
3. Tile the cell into the 32 × 32 array.
4. Write the CLA and decoder in Verilog, verify them, and implement them with LibreLane.
5. Connect all blocks and simulate the complete read path: address, decode, word line, bit lines, data out.
 
## 10. Simulation and Verification
 
> **Why this section:** It explains how correctness is proven, so that others can repeat the test.
 
**6T cell read test (ngspice)**
 
- Use an initial condition (`.ic`) to set `Q = 0` and `Q' = 1`.
- Precharge `BL` and `BLB`, then release them.
- Hold `WL` low at the start, then raise it.
- Observe how the values at `Q` and `Q'` are reflected on `BL` and `BL'` (`BLB`).
 
**Expected behaviour:** The bit line on the side storing 0 is pulled lower than the other, and the cell keeps its original value after the read.
 
## 11. Expected Outcomes
 
> **Why this section:** It states what will be delivered at the end of the project.
 
- Schematics and layouts of the custom circuits.
- Standard cell layouts (GDS) of the CLA and decoder.
- Clean DRC and LVS reports.
- Simulation waveforms verifying each block.
- Characterization of the 6T SRAM cell.
- Delay evaluation of the critical path.
 
## 12. Repository Layout and How to Run

> **Why this section:** It tells a reader where each part of the design lives and lists every command, in the order it is run.

For a step-by-step guide to everything that is still to be done (synthesis to post-layout simulation), see [NEXT_STEPS.md](NEXT_STEPS.md).

### Team

| Name | Roll number |
|---|---|
| _(member 1)_ | _(roll number)_ |
| _(member 2)_ | _(roll number)_ |

### Files

| Path | Contents | Part |
|---|---|---|
| `rtl/cla_5bit.v` | 5-bit carry lookahead adder (effective address) | A |
| `rtl/predecoder_2to4.v` | 2-to-4 predecoder for `addr[4:3]`, gated by `EN` | A |
| `rtl/predecoder_3to8.v` | 3-to-8 predecoder for `addr[2:0]` | A |
| `rtl/decoder_5to32.v` | 5-to-32 word line decoder (predecoders + final AND stage) | A |
| `rtl/sram_addr_path.v` | Top module: CLA + decoder | A |
| `sim/sram_array_32x32_model.v` | Simulation-only model of the 6T array, precharge and sense amplifiers | A, B |
| `sim/sram_init.hex` | Memory contents: the golden reference data, one 32-bit word per row | A, B |
| `tb/tb_cla_5bit.v`, `tb/tb_decoder_5to32.v`, `tb/tb_sram_addr_path.v` | Exhaustive, self-checking testbenches | A, B |
| `synth/synth.tcl` | Yosys synthesis script | B |
| `synth/sram_addr_path_netlist.v`, `synth/sram_addr_path_stat.rpt` | Gate-level netlist and cell/area report (generated) | B |
| `sta/sta.tcl` | OpenSTA script | C |
| `sta/sram_addr_path_timing.rpt` | Critical path report (generated) | C |
| `pnr/config.json` | LibreLane configuration | D |
| `pnr/metrics.json`, `pnr/sram_addr_path.gds` | Copied from `final/` of the successful LibreLane run | D |
| `librelane/cla_5bit/`, `librelane/decoder_5to32/` | Optional LibreLane configs to harden the CLA and decoder on their own | D |
| `scripts/collect_pnr.sh` | Copies `metrics.json` and the GDS of a run into `pnr/` | D |

`pnr/runs/` is not committed because it is very large.

**Top-level ports (`sram_addr_path`)**

| Port | Direction | Width | Description |
|---|---|---|---|
| `base_addr` | in | 5 | Base address |
| `offset` | in | 3 | Offset, zero-extended to 5 bits |
| `cin` | in | 1 | Carry in |
| `en` | in | 1 | Word line enable |
| `eff_addr` | out | 5 | Effective address `(base_addr + offset + cin) mod 32` |
| `cout` | out | 1 | Carry out (address wrap-around) |
| `wl` | out | 32 | One-hot word lines; all low when `en = 0` |

The address path is purely combinational: it has no clock and no flip-flops. Synthesis therefore skips `dfflibmap`, and timing is checked against a **virtual clock** with 1 ns input and output delays. In Part D, `CLOCK_PORT` is `null` and there is no clock tree.

All commands are run from the repository root, inside the IIC-OSIC-TOOLS container, with `PDK_ROOT` set (`echo $PDK_ROOT $PDK` should show `sky130A`).

### Part A: RTL design and verification

```sh
iverilog -g2012 -o sim_cla tb/tb_cla_5bit.v rtl/cla_5bit.v
vvp sim_cla

iverilog -g2012 -o sim_dec tb/tb_decoder_5to32.v rtl/predecoder_2to4.v rtl/predecoder_3to8.v rtl/decoder_5to32.v
vvp sim_dec

iverilog -g2012 -o sim_top tb/tb_sram_addr_path.v sim/sram_array_32x32_model.v \
    rtl/cla_5bit.v rtl/predecoder_2to4.v rtl/predecoder_3to8.v rtl/decoder_5to32.v rtl/sram_addr_path.v
vvp sim_top
gtkwave tb_sram_addr_path.vcd
```

(`make all` runs the same three tests.) Expected summary lines:

| Test | Vectors | Expected line |
|---|---|---|
| `tb_cla_5bit` | 32 × 8 × 2 = 512 | `PASS: 512 vectors checked, 0 errors` |
| `tb_decoder_5to32` | 32 × 2 = 64 | `PASS: 64 vectors checked, 0 errors` |
| `tb_sram_addr_path` | 1,024 address-path cases + 32 row reads | `PASS: 1056 vectors checked, 0 errors` |

**Error-detection check.** In `rtl/cla_5bit.v`, temporarily change `assign eff_addr = p ^ c[4:0];` to `assign eff_addr = p;`, which removes every carry. Rerun the tests: the CLA test prints `FAIL: 512 vectors checked, 404 errors`, and the top-level test prints `FAIL: 1056 vectors checked, 829 errors`. Then undo the change.

### Part B: Logic synthesis with Yosys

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

The script follows the Part B steps: `read_verilog`, `synth -top sram_addr_path -flatten`, `abc -liberty`, `opt_clean -purge`, `stat -liberty` written to `synth/sram_addr_path_stat.rpt`, and `write_verilog -noattr`. `dfflibmap` is left out because there are no flip-flops, so the flip-flop count and area are 0.

With `UNIT_DELAY=#1`, every cell adds 1 ns of delay. When `UNIT_DELAY` is defined, the testbench waits 50 ns after each input change instead of 1 ns, so outputs have settled before they are checked. The netlist simulation must print `PASS: 1056 vectors checked, 0 errors`.

### Part C: Static timing analysis with OpenSTA

```sh
mkdir -p sta
sta sta/sta.tcl                 # T = 10 ns
T=<Tmin> sta sta/sta.tcl        # second run at T = Tmin, rounded to 0.01 ns
```

How to find the maximum frequency: run with T = 10 ns and note the worst slack WNS. Then Tmin = T − WNS and Fmax = 1000 / Tmin MHz. Run again with T = Tmin and confirm the slack is close to 0. The critical path report is written to `sta/sram_addr_path_timing.rpt`.

Tmin includes the 1 ns input delay and the 1 ns output delay. The delay of the logic alone, from the address inputs through the CLA and decoder to a word line, is therefore Tmin − 2 ns. The critical path is expected to start at `base_addr` or `cin`, run through the CLA carry chain into the decoder, and end at one of the `wl` outputs.

### Part D: Physical design (LibreLane)

Before running, set `CLOCK_PERIOD` in `pnr/config.json` to 1.2 × Tmin from Part C, rounded up to the next 0.5 ns.

```sh
cd pnr
librelane config.json           # or: python3 -m librelane config.json
cd ..
sh scripts/collect_pnr.sh       # copies runs/<newest>/final/metrics.json and the GDS into pnr/
klayout pnr/sram_addr_path.gds
```

Or copy the files by hand: `cp pnr/runs/<tag>/final/metrics.json pnr/` and `cp pnr/runs/<tag>/final/gds/sram_addr_path.gds pnr/`.

The flow must finish with 0 DRC errors, 0 LVS errors and setup slack ≥ 0. If timing fails, increase `CLOCK_PERIOD` by 0.5 ns and run again. If the floorplan or power-grid step fails, check that `FP_SIZING` is `"absolute"` and that `DIE_AREA` is `[0, 0, 150, 150]`. In `metrics.json`, search for `instance__count`, `core__area`, `wirelength`, `setup__ws`, `drc` and `lvs`.

**LibreLane attempts**

| Run | CLOCK_PERIOD (ns) | Setup slack (ns) | DRC errors | LVS errors | Result |
|---|---|---|---|---|---|
| 1 | | | | | |

## 13. Verification Strategy

> **Why this section:** It explains how each block is proven correct and where the expected values come from.

Within this project the memory is used read-only: the write operation is out of scope (Section 4), so the stored values are loaded before simulation instead of being written through the circuit. Every test is self-checking. It compares the design's outputs with an independent golden reference and prints `PASS` or `FAIL` with the failing case.

| Block | Golden reference | Coverage |
|---|---|---|
| CLA (`cla_5bit`) | Verilog `+` operator: `base_addr + offset + cin`, compared with `{cout, eff_addr}`. The CLA computes the sum with its own generate/propagate equations, so the two are independent. | Exhaustive: 32 × 8 × 2 = 512 cases |
| Decoder (`decoder_5to32`) | `wl = 1 << addr` when `en = 1`, and `wl = 0` when `en = 0`. This also checks that exactly one word line is high. | Exhaustive: 32 addresses × 2 enable values |
| Address path (`sram_addr_path`) | Expected sum from `+`, and expected word lines from `1 << sum` | Exhaustive: 512 cases × 2 enable values = 1,024 |
| Read path | `sim/sram_init.hex` | All 32 rows. Each read checks that `dout` equals the golden word for the row the address should select. |

**Where the stored values are written.** `sim/sram_init.hex` holds one 32-bit word per row, row 0 first. At the start of simulation, the testbench reads it with `$readmemh` into its own `golden` table and copies it into the array model. To store different data, edit this file, or pass a different file with `+INIT_FILE=<path>` to `vvp`. The testbench stops with an error if any row is missing or if two rows hold the same value. Unique rows matter because reading the wrong row must always produce a mismatch.

**How a read is checked.** For each read, the testbench chooses `base_addr`, `offset` and `cin` so that the sum targets a known row. Some reads wrap around past 31. It then runs the read sequence:

1. Precharge the bit lines with all word lines off.
2. Release the precharge.
3. Raise `en`, so the decoder drives the selected word line.
4. Enable the sense amplifiers.

`dout` must then equal `golden[row]`. Because the array model returns whichever row the decoder actually selected, a wrong sum or a wrong word line gives the wrong data, and the test fails. The model also counts timing errors: a word line that is on when precharge is released, or anything other than exactly one active word line when the sense amplifiers fire.

**Transistor level.** In ngspice, the 6T cell is set to a known value with `.ic` (for example `Q = 0`, `Q' = 1`), as described in Section 10. The read is correct if the bit line on the `0` side discharges and the sense amplifier output matches the stored bit. That stored bit plays the same role as one bit of `sram_init.hex`.

**The same checks at each stage.** The testbench for the full address path runs unchanged on the RTL (Part A) and on the synthesised SKY130 netlist (Part B), so synthesis is checked against the same golden values.

## 14. Transistor-Level Read Path: Pre-Layout and Post-Layout

> **Why this section:** It joins the digital flow (Parts A–D) and the custom circuits in one ngspice simulation, before and after layout, to measure the real read delay.

Each block is built with the tool that suits it, and ngspice simulates them together twice: once with schematic netlists (pre-layout) and once with netlists extracted from the layouts, including wire parasitics (post-layout).

```
CLA + decoder:  Verilog -> Yosys (Part B) -> LibreLane GDS (Part D) -> Magic extraction --+
                              |                                                           |
                  netlist_to_spice.py (standard-cell transistor models)                   |
                              v                                                           v
Cell, precharge, sense amp:  SPICE / Xschem --> ngspice PRE-LAYOUT        ngspice POST-LAYOUT
                              |                                                           ^
                              +--> Magic layout -> DRC / LVS -> tiling -> extraction -----+
```

### Files

| Path | Contents |
|---|---|
| `spice/cells/sram6t.spice` | 6T cell. Ports `bl blb wl vdd vss`; storage nodes `q`, `qb` |
| `spice/cells/precharge.spice` | Precharge and equalize, 3 PMOS. Ports `bl blb pre_b vdd` (`pre_b` active low) |
| `spice/cells/sense_amp.spice` | Latch sense amplifier with enable `sae`. Ports `bl blb sae dout vdd vss`; `dout` = Q of the selected cell |
| `spice/tb_cell_read.spice` | Read test of one cell (Section 10): BL discharges and the cell keeps Q = 0 |
| `spice/tb_sense_amp.spice` | Sense amplifier resolves a `dv` difference in both directions |
| `spice/read_path_common.spice` | Full read path: digital block, one 32-cell column, precharge, sense amp, word line loads, stimulus and measurements |
| `spice/tb_read_path_pre.spice`, `spice/tb_read_path_post.spice` | Choose the pre-layout or post-layout view of every block |
| `spice/ic_pre.spice`, `spice/ic_post.spice` | Stored data of the simulated column: bit 0 of `sim/sram_init.hex` |
| `scripts/netlist_to_spice.py` | Part B netlist → SPICE subcircuit using the SKY130 standard-cell SPICE models |
| `scripts/spice_wrap.py` | Gives an extracted netlist the same name and port order as its schematic version |
| `layout/extract.tcl` | Magic extraction, for LVS (`MODE=lvs`) or with parasitics (`MODE=rc`) |
| `layout/tile_array.py` | KLayout: tiles one cell into the 32 × 32 array, with precharge and sense amp rows |

**Transistor sizes** (W/L in µm, all L = 0.15). Replace them with your Xschem values if they differ.

| Block | Transistor | W | Note |
|---|---|---|---|
| 6T cell | pull-down PD1, PD2 | 0.84 | Cell ratio PD/AX = 2: Q stays low during a read |
| | access AX1, AX2 | 0.42 | |
| | pull-up PU1, PU2 | 0.42 | Pull-up ratio PU/AX = 1 |
| Precharge | P1, P2 / P3 | 1.0 / 0.5 | PMOS, so the bit lines reach a full VDD |
| Sense amp | SP1, SP2 / SN1, SN2 / SN3 | 0.84 / 1.0 / 2.0 | Cross-coupled latch, SN3 enabled by `sae` |

### What the read path testbench does

- **The column:** all 32 cells of one column (bit 0), each on its own word line from the decoder, with precharge and sense amp. Row *r* stores `r & 1`, as in `sim/sram_init.hex`.
- **The other 31 columns:** not simulated. Each word line gets a load capacitor `cwl` (60 fF) for their 62 access-transistor gates plus wire. This keeps the run short while the word line delay stays realistic.
- **Cycle 0:** the address changes with `en = 1`. This measures the address → word line delay through the CLA and decoder, the same path as Part C.
- **Five reads of five different rows**, each one precharging, releasing the bit lines, raising `en` and firing `sae`:

| Read | base + offset + cin | Row | Expected `dout` | Why |
|---|---|---|---|---|
| 1 | 27 + 6 + 1 = 34 | 2 | 0 | Wraps past 31 |
| 2 | 30 + 6 + 1 = 37 | 5 | 1 | Wraps |
| 3 | 10 + 7 + 0 = 17 | 17 | 1 | Same value as read 2, so `dout` must not simply toggle |
| 4 | 25 + 4 + 1 = 30 | 30 | 0 | Highest group of word lines |
| 5 | 31 + 0 + 1 = 32 | 0 | 0 | Carry ripples through all five CLA bits (longest adder path) |

- **Result:** one `PASS: read path ...` or `FAIL: ...` line.

| Measurement | Meaning |
|---|---|
| `t_addr_wl` | Address input → word line (CLA + decoder) |
| `t_en_wl` | Enable → word line (decoder final stage) |
| `t_wl_dv` | Word line → 100 mV between BL and BLB |
| `dv_at_sae` | BL/BLB difference when the sense amplifier fires |
| `t_wl_dout` | Word line → `dout` valid |
| `t_sae_dout` | Sense enable → `dout` valid |

The parameter `tsae` (default 0.8 ns after `en`) sets when the sense amplifier fires. With only 32 cells, the bit line is light and discharges quickly, so choose `tsae` from `t_wl_dv` to fire when the difference is about 100–200 mV. If `t_sae_dout` is negative, `dout` switched before `sae` fired: the bit line already swung on its own, so lower `tsae`.

### Steps and commands

All commands run from the repository root, inside the IIC-OSIC-TOOLS container, with `PDK_ROOT` set.

**1. Digital flow.** Parts A–D as in Section 12. Part B must have produced `synth/sram_addr_path_netlist.v`, and Part D `pnr/sram_addr_path.gds`.

**2. Custom circuits alone, pre-layout:**

```sh
make spice-cell      # PASS: cell read, BL discharged and the cell kept Q = 0
make spice-sa        # PASS: sense amp resolved both polarities
```

`make spice-setup` (run automatically) writes `spice/pdk.spice` with the SKY130 transistor models and the standard-cell SPICE library. Use another corner with `make spice-cell CORNER=sf`.

**3. Full read path, pre-layout:**

```sh
make spice-pre       # converts the Part B netlist, then runs tb_read_path_pre.spice
```

**4. Layout of the custom cells in Magic.** Draw one `sram6t`, one `precharge` and one `sense_amp`, and save them as `layout/sram6t.gds`, `layout/precharge.gds` and `layout/sense_amp.gds`. For the later steps to work:

- Name each top cell exactly `sram6t`, `precharge` and `sense_amp`.
- Make the pins ports with the same names as the SPICE subcircuits: `bl blb wl vdd vss`, `bl blb pre_b vdd`, `bl blb sae dout vdd vss`. The order doesn't matter.
- In `sram6t`, also label the two storage nodes `q` and `qb` (plain labels, not ports). The post-layout testbench sets the stored data on these nodes. If they're missing, ngspice prints `IC on non-existent node`.
- Draw the cells so they abut: BL, BLB, VDD and VSS cross the cell edges at the same positions, and `precharge` and `sense_amp` are exactly one cell wide.

**5. DRC and LVS of each custom cell:**

```sh
make lvs CELL=sram6t          # Netgen: layout vs spice/cells/sram6t.spice
make lvs CELL=precharge
make lvs CELL=sense_amp
```

Run DRC in Magic (`drc check`, `drc why`) or KLayout. LibreLane already checks DRC and LVS for the digital block.

**6. Tile the array** (KLayout):

```sh
make tile            # layout/build/sram_array.gds: 32 x 32 cells + 32 precharge + 32 sense amps
```

Options such as `pitch_x`, `pitch_y`, `mirror=1` (mirror every second row) and `dig_gds=pnr/sram_addr_path.gds` (place the CLA + decoder to the left) are described at the top of `layout/tile_array.py`. The word line wires from the decoder outputs to the array rows are drawn by hand in Magic or KLayout. Then run DRC and LVS on the combined layout.

**7. Extract with parasitics** (Magic):

```sh
make extract CELL=sram6t
make extract CELL=precharge
make extract CELL=sense_amp
make extract CELL=sram_addr_path GDS=pnr/sram_addr_path.gds
```

Each one writes `layout/build/<cell>_rc.spice`.

**8. Full read path, post-layout:**

```sh
make wrap-post       # spice/post/*.spice with the schematic names and port order
make spice-post      # runs tb_read_path_post.spice with the same stimulus and checks
```

If your Magic port names differ from the ones above (for example `VPWR` instead of `vdd`), change the port list of that line in the `wrap-post` target. The syntax is described in `scripts/spice_wrap.py`.

### Results table (fill in)

| Measurement | Pre-layout | Post-layout | Increase |
|---|---|---|---|
| `t_addr_wl` (ns) | | | |
| `t_en_wl` (ns) | | | |
| `t_wl_dv` (ns) | | | |
| `t_wl_dout` (ns) | | | |
| `t_sae_dout` (ns) | | | |
| Read path result (PASS/FAIL) | | | |

Compare `t_addr_wl` with the critical path delay from OpenSTA in Part C (Tmin − 2 ns). The two tools should roughly agree for the same path. Post-layout delays are larger, mostly on the word lines and bit lines, because these are the longest wires.
