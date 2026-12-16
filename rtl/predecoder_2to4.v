// -----------------------------------------------------------------------------
// predecoder_2to4.v
// 2-to-4 predecoder for the upper two address bits.
// The enable is applied here so that the final word line stage only needs a
// 2-input AND gate per word line.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
`default_nettype none

module predecoder_2to4 (
    input  wire [1:0] a,
    input  wire       en,
    output wire [3:0] y
);

    assign y[0] = en & ~a[1] & ~a[0];
    assign y[1] = en & ~a[1] &  a[0];
    assign y[2] = en &  a[1] & ~a[0];
    assign y[3] = en &  a[1] &  a[0];

endmodule

`default_nettype wire
