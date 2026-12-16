// -----------------------------------------------------------------------------
// sram_addr_path.v
// Digital front end of the 32 x 32 SRAM: the address adder and the word line
// decoder. This is the top module hardened with LibreLane.
//
//   base_addr[4:0], offset[2:0], cin
//        -> cla_5bit      -> eff_addr[4:0]
//        -> decoder_5to32 -> wl[31:0]   (one-hot when en = 1, all 0 when en = 0)
//
// The word lines drive the custom 6T SRAM array, whose bit lines go to the
// precharge circuits and sense amplifiers (transistor-level, built in Magic).
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
`default_nettype none

module sram_addr_path (
    input  wire [4:0]  base_addr,
    input  wire [2:0]  offset,
    input  wire        cin,
    input  wire        en,
    output wire [4:0]  eff_addr,   // brought out for observation and test
    output wire        cout,
    output wire [31:0] wl
);

    cla_5bit u_cla (
        .base_addr (base_addr),
        .offset    (offset),
        .cin       (cin),
        .eff_addr  (eff_addr),
        .cout      (cout)
    );

    decoder_5to32 u_dec (
        .addr (eff_addr),
        .en   (en),
        .wl   (wl)
    );

endmodule

`default_nettype wire
