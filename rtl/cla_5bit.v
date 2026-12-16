// -----------------------------------------------------------------------------
// cla_5bit.v
// 5-bit Carry Lookahead Adder used to generate the effective memory address.
//
//   effective_addr = base_addr + {2'b00, offset} + cin   (lower 5 bits)
//
// Generate  g[i] = a[i] & b[i]
// Propagate p[i] = a[i] ^ b[i]
// Every carry is computed directly from g, p and cin, so no carry has to
// ripple through the previous stages.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
`default_nettype none

module cla_5bit (
    input  wire [4:0] base_addr,   // 5-bit base address
    input  wire [2:0] offset,      // 3-bit offset (zero-extended to 5 bits)
    input  wire       cin,         // carry in
    output wire [4:0] eff_addr,    // 5-bit effective address
    output wire       cout         // carry out (address wrap-around)
);

    wire [4:0] a = base_addr;
    wire [4:0] b = {2'b00, offset};

    wire [4:0] g = a & b;   // generate
    wire [4:0] p = a ^ b;   // propagate

    wire [5:0] c;           // c[0] = cin, c[5] = cout

    assign c[0] = cin;

    assign c[1] = g[0]
                | (p[0] & c[0]);

    assign c[2] = g[1]
                | (p[1] & g[0])
                | (p[1] & p[0] & c[0]);

    assign c[3] = g[2]
                | (p[2] & g[1])
                | (p[2] & p[1] & g[0])
                | (p[2] & p[1] & p[0] & c[0]);

    assign c[4] = g[3]
                | (p[3] & g[2])
                | (p[3] & p[2] & g[1])
                | (p[3] & p[2] & p[1] & g[0])
                | (p[3] & p[2] & p[1] & p[0] & c[0]);

    assign c[5] = g[4]
                | (p[4] & g[3])
                | (p[4] & p[3] & g[2])
                | (p[4] & p[3] & p[2] & g[1])
                | (p[4] & p[3] & p[2] & p[1] & g[0])
                | (p[4] & p[3] & p[2] & p[1] & p[0] & c[0]);

    assign eff_addr = p ^ c[4:0];
    assign cout     = c[5];

endmodule

`default_nettype wire
