// -----------------------------------------------------------------------------
// tb_decoder_5to32.v
// Exhaustive self-checking testbench for decoder_5to32.
// Checks all 32 addresses with en = 1 (exactly the addressed word line high)
// and with en = 0 (all word lines low).
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_decoder_5to32;

    reg  [4:0]  addr;
    reg         en;
    wire [31:0] wl;

    integer i, k;
    integer errors = 0;
    integer vectors = 0;
    reg [31:0] expected;

    decoder_5to32 dut (
        .addr (addr),
        .en   (en),
        .wl   (wl)
    );

    initial begin
        $dumpfile("tb_decoder_5to32.vcd");
        $dumpvars(0, tb_decoder_5to32);

        for (k = 0; k < 2; k = k + 1)
            for (i = 0; i < 32; i = i + 1) begin
                en   = k;
                addr = i;
                #1;
                expected = k ? (32'd1 << i) : 32'd0;
                vectors  = vectors + 1;
                if (wl !== expected) begin
                    $display("MISMATCH: en=%0d addr=%0d -> wl=%h, expected %h",
                             k, i, wl, expected);
                    errors = errors + 1;
                end
            end

        if (errors == 0)
            $display("PASS: %0d vectors checked, 0 errors", vectors);
        else
            $display("FAIL: %0d vectors checked, %0d errors", vectors, errors);
        $finish;
    end

endmodule
