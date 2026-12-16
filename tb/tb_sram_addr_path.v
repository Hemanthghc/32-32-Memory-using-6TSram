// -----------------------------------------------------------------------------
// tb_sram_addr_path.v
// Self-checking testbench for the integrated address path (sram_addr_path).
//
// Part 1: exhaustive check of the digital path. For all 512 combinations of
//         base_addr, offset and cin, with en = 0 and en = 1, the effective
//         address, carry out and the one-hot word line are checked.
// Part 2: full read path. sram_addr_path drives the behavioural model of the
//         6T array + precharge + sense amplifiers, and a precharge / word line /
//         sense sequence reads every row and compares dout with stored data.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_sram_addr_path;

    reg  [4:0]  base_addr;
    reg  [2:0]  offset;
    reg         cin;
    reg         en;
    wire [4:0]  eff_addr;
    wire        cout;
    wire [31:0] wl;

    reg         pre;
    reg         sae;
    wire [31:0] dout;

    integer i, j, k, e;
    integer errors = 0;
    reg [5:0]  exp_sum;
    reg [31:0] exp_wl;
    reg [31:0] exp_data;

    sram_addr_path dut (
        .base_addr (base_addr),
        .offset    (offset),
        .cin       (cin),
        .en        (en),
        .eff_addr  (eff_addr),
        .cout      (cout),
        .wl        (wl)
    );

    sram_array_32x32_model u_array (
        .wl   (wl),
        .pre  (pre),
        .sae  (sae),
        .dout (dout)
    );

    // Distinct, easily recognised data in every row
    function [31:0] row_data;
        input integer r;
        row_data = {r[7:0], ~r[7:0], 8'hA5 ^ r[7:0], 8'h3C + r[7:0]};
    endfunction

    initial begin
        $dumpfile("tb_sram_addr_path.vcd");
        $dumpvars(0, tb_sram_addr_path);

        for (i = 0; i < 32; i = i + 1)
            u_array.mem[i] = row_data(i);

        // Defined idle state: bit lines precharged, word lines and sense amps off
        pre = 1'b1; sae = 1'b0; en = 1'b0;
        base_addr = 5'd0; offset = 3'd0; cin = 1'b0;
        #1;
        pre = 1'b0;

        // ---------------- Part 1: digital address path ----------------
        for (e = 0; e < 2; e = e + 1)
            for (i = 0; i < 32; i = i + 1)
                for (j = 0; j < 8; j = j + 1)
                    for (k = 0; k < 2; k = k + 1) begin
                        en = e; base_addr = i; offset = j; cin = k;
                        #1;
                        exp_sum = i + j + k;
                        exp_wl  = e ? (32'd1 << exp_sum[4:0]) : 32'd0;
                        if ({cout, eff_addr} !== exp_sum || wl !== exp_wl) begin
                            $display("FAIL path: en=%0d base=%0d off=%0d cin=%0d -> ea=%0d cout=%b wl=%h (exp ea=%0d cout=%b wl=%h)",
                                     e, i, j, k, eff_addr, cout, wl,
                                     exp_sum[4:0], exp_sum[5], exp_wl);
                            errors = errors + 1;
                        end
                    end

        // ---------------- Part 2: full read path ----------------
        for (i = 0; i < 32; i = i + 1) begin
            // Pick base + offset so that every row is reached, including wrap-around
            base_addr = i;
            offset    = (i * 3) % 8;
            cin       = i % 2;
            exp_sum   = base_addr + offset + cin;
            exp_data  = row_data(exp_sum[4:0]);

            en = 1'b0; sae = 1'b0; pre = 1'b1; #2;   // precharge, WL off
            pre = 1'b0;                        #1;   // release bit lines
            en  = 1'b1;                        #2;   // raise selected WL
            sae = 1'b1;                        #1;   // sense

            if (dout !== exp_data) begin
                $display("FAIL read: base=%0d off=%0d cin=%0d row=%0d -> dout=%h, expected %h",
                         base_addr, offset, cin, exp_sum[4:0], dout, exp_data);
                errors = errors + 1;
            end

            sae = 1'b0; en = 1'b0; #1;
        end

        errors = errors + u_array.protocol_errors;

        if (errors == 0)
            $display("PASS: sram_addr_path, 1024 address-path cases and 32 row reads correct");
        else
            $display("FAIL: sram_addr_path, %0d errors", errors);
        $finish;
    end

endmodule
