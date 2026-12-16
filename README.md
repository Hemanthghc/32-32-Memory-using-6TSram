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

> **Why this section:** It tells a reader where each part of the design lives and how to reproduce the results.

| Path | Contents |
|---|---|
| `rtl/cla_5bit.v` | 5-bit carry lookahead adder (effective address) |
| `rtl/predecoder_2to4.v` | 2-to-4 predecoder for `addr[4:3]`, gated by `EN` |
| `rtl/predecoder_3to8.v` | 3-to-8 predecoder for `addr[2:0]` |
| `rtl/decoder_5to32.v` | 5-to-32 word line decoder (predecoders + final AND stage) |
| `rtl/sram_addr_path.v` | Top module: CLA + decoder, hardened with LibreLane |
| `sim/sram_array_32x32_model.v` | Simulation-only model of the 6T array, precharge and sense amplifiers |
| `tb/` | Self-checking testbenches |
| `librelane/<design>/config.json` | LibreLane configurations for `cla_5bit`, `decoder_5to32` and `sram_addr_path` |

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

The design is purely combinational. Each LibreLane config sets `CLOCK_PORT` to `null`, so timing is checked against a 10 ns virtual clock.

### RTL simulation (Icarus Verilog)

```sh
make all        # or: make cla / make decoder / make top
```

| Test | What it checks | Result |
|---|---|---|
| `tb_cla_5bit` | All 512 `base_addr`, `offset`, `cin` combinations | PASS |
| `tb_decoder_5to32` | All 32 addresses with `en = 0` and `en = 1` | PASS |
| `tb_sram_addr_path` | All 1,024 address path cases, plus a precharge → word line → sense read of every row through the array model | PASS |

Waveforms are written to `sim_build/*.vcd` and can be opened with GTKWave.

### Physical implementation (LibreLane)

From inside the LibreLane environment (for example `nix-shell` in the LibreLane checkout):

```sh
librelane librelane/sram_addr_path/config.json
# blocks on their own:
librelane librelane/cla_5bit/config.json
librelane librelane/decoder_5to32/config.json
```

Results are written to `librelane/<design>/runs/<tag>/final/` (GDS, DEF, netlist, SDF, reports). To view the layout:

```sh
librelane --last-run --flow OpenInKLayout librelane/sram_addr_path/config.json
magic -T $PDK_ROOT/sky130A/libs.tech/magic/sky130A.tech librelane/sram_addr_path/runs/<tag>/final/gds/sram_addr_path.gds
```

If the floorplan or PDN step fails on a different LibreLane version, adjust `DIE_AREA` and the `FP_PDN_*` pitch values in the config.
