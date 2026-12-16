// -----------------------------------------------------------------------------
// predecoder_3to8.v
// 3-to-8 predecoder for the lower three address bits.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
`default_nettype none

module predecoder_3to8 (
    input  wire [2:0] a,
    output wire [7:0] y
);

    assign y[0] = ~a[2] & ~a[1] & ~a[0];
    assign y[1] = ~a[2] & ~a[1] &  a[0];
    assign y[2] = ~a[2] &  a[1] & ~a[0];
    assign y[3] = ~a[2] &  a[1] &  a[0];
    assign y[4] =  a[2] & ~a[1] & ~a[0];
    assign y[5] =  a[2] & ~a[1] &  a[0];
    assign y[6] =  a[2] &  a[1] & ~a[0];
    assign y[7] =  a[2] &  a[1] &  a[0];

endmodule

`default_nettype wire
