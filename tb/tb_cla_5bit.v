// -----------------------------------------------------------------------------
// tb_cla_5bit.v
// Exhaustive self-checking testbench for cla_5bit.
// All 32 x 8 x 2 = 512 input combinations are compared with a reference sum.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_cla_5bit;

    reg  [4:0] base_addr;
    reg  [2:0] offset;
    reg        cin;
    wire [4:0] eff_addr;
    wire       cout;

    integer i, j, k;
    integer errors = 0;
    integer vectors = 0;
    reg [5:0] expected;

    cla_5bit dut (
        .base_addr (base_addr),
        .offset    (offset),
        .cin       (cin),
        .eff_addr  (eff_addr),
        .cout      (cout)
    );

    initial begin
        $dumpfile("tb_cla_5bit.vcd");
        $dumpvars(0, tb_cla_5bit);

        for (i = 0; i < 32; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                for (k = 0; k < 2; k = k + 1) begin
                    base_addr = i;
                    offset    = j;
                    cin       = k;
                    #1;
                    expected = i + j + k;
                    vectors  = vectors + 1;
                    if ({cout, eff_addr} !== expected) begin
                        $display("MISMATCH: base=%0d offset=%0d cin=%0d -> got %0d (cout=%b), expected %0d",
                                 i, j, k, eff_addr, cout, expected);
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
