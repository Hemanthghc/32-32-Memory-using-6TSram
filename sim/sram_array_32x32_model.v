// -----------------------------------------------------------------------------
// sram_array_32x32_model.v
// SIMULATION-ONLY behavioural model of the custom analog part of the memory:
// the 32 x 32 6T cell array, bit line precharge and sense amplifiers.
// It is NOT synthesised; the real blocks are transistor-level (Xschem/Magic).
// It lets the Verilog address path be tested over the complete read path.
//
// Read sequence modelled:
//   1. pre = 1, all wl = 0       : BL/BLB precharged to VDD
//   2. pre = 0, one wl = 1       : selected row develops a differential
//   3. sae = 1                   : sense amplifiers resolve dout
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module sram_array_32x32_model (
    input  wire [31:0] wl,     // word lines from the decoder
    input  wire        pre,    // bit line precharge enable (active high)
    input  wire        sae,    // sense amplifier enable
    output reg  [31:0] dout    // sensed data
);

    reg [31:0] mem [0:31];     // mem[row] = 32-bit word

    integer n, row, active;

    // Number of active word lines and the active row
    always @* begin
        active = 0;
        row    = 0;
        for (n = 0; n < 32; n = n + 1)
            if (wl[n] === 1'b1) begin
                active = active + 1;
                row    = n;
            end
    end

    // Protocol checks, done at the points where the values matter (zero-delay
    // glitches between them are ignored):
    //   - when precharge is released, no word line may be on yet
    //   - when the sense amplifiers fire, exactly one word line must be on
    integer protocol_errors = 0;

    always @(negedge pre)
        if (wl !== 32'd0) begin
            $display("[%0t] MODEL ERROR: word line active during precharge (wl=%h)", $time, wl);
            protocol_errors = protocol_errors + 1;
        end

    always @(posedge sae)
        if (active != 1 || pre !== 1'b0) begin
            $display("[%0t] MODEL ERROR: bad read, %0d word lines active, pre=%b (wl=%h)",
                     $time, active, pre, wl);
            protocol_errors = protocol_errors + 1;
        end

    // Sense amplifier output (array contents are static during a read)
    always @(sae or pre or active or row) begin
        if (sae !== 1'b1)
            dout = 32'hzzzz_zzzz;          // sense amps off
        else if (active == 1 && pre === 1'b0)
            dout = mem[row];               // valid read
        else
            dout = 32'hxxxx_xxxx;          // no valid row selected
    end

endmodule
