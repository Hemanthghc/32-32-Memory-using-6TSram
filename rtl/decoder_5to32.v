// -----------------------------------------------------------------------------
// decoder_5to32.v
// 5-to-32 word line decoder built with predecoding:
//   addr[4:3] -> 2-to-4 predecoder (gated by en) -> hi[3:0]
//   addr[2:0] -> 3-to-8 predecoder               -> lo[7:0]
//   wl[8*i + j] = hi[i] & lo[j]
// When en = 0 every word line is low; when en = 1 exactly one is high.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
`default_nettype none

module decoder_5to32 (
    input  wire [4:0]  addr,
    input  wire        en,
    output wire [31:0] wl
);

    wire [3:0] hi;
    wire [7:0] lo;

    predecoder_2to4 u_pre_hi (
        .a  (addr[4:3]),
        .en (en),
        .y  (hi)
    );

    predecoder_3to8 u_pre_lo (
        .a (addr[2:0]),
        .y (lo)
    );

    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : g_row_hi
            for (j = 0; j < 8; j = j + 1) begin : g_row_lo
                assign wl[8*i + j] = hi[i] & lo[j];
            end
        end
    endgenerate

endmodule

`default_nettype wire
