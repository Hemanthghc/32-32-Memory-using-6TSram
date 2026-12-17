// -----------------------------------------------------------------------------
// tb_sram_addr_path.v
// Self-checking testbench for the integrated address path (sram_addr_path).
// Runs unchanged on the RTL and on the synthesised gate-level netlist (GLS).
//
// Golden references
//   - Address path : the expected sum is computed with the Verilog '+' operator
//                    (base_addr + offset + cin), independent of the CLA logic.
//                    The expected word lines are (1 << sum) or 0 when en = 0.
//   - Stored data  : sim/sram_init.hex. It is loaded both into the array model
//                    and into this testbench's 'golden' table.
//
// Part 1: exhaustive check of the digital path. For all 512 combinations of
//         base_addr, offset and cin, with en = 0 and en = 1, the effective
//         address, carry out and the one-hot word line are checked.
// Part 2: full read path. sram_addr_path drives the behavioural model of the
//         6T array + precharge + sense amplifiers, and a precharge / word line /
//         sense sequence reads every row and compares dout with golden[row].
//
// Options
//   +INIT_FILE=<path>   memory contents (default sim/sram_init.hex)
//   -DSETTLE=<ns>       wait after each input change (default 1 for RTL,
//                       50 when UNIT_DELAY is defined for gate-level sim)
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

`ifndef SETTLE
  `ifdef UNIT_DELAY
    `define SETTLE 50   // gate-level sim: every cell adds UNIT_DELAY
  `else
    `define SETTLE 1    // RTL sim: zero-delay logic
  `endif
`endif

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
    integer path_checks = 0;
    integer reads = 0;
    reg [5:0]  exp_sum;
    reg [31:0] exp_wl;
    reg [31:0] exp_data;
    reg [31:0] rows_read;           // bit r set once row r was read correctly

    reg [31:0] golden [0:31];       // expected memory contents
    reg [1023:0] init_file;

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

    initial begin
        $dumpfile("tb_sram_addr_path.vcd");
        $dumpvars(0, tb_sram_addr_path);

        // ---------------- Load memory contents (golden reference) ----------------
        if (!$value$plusargs("INIT_FILE=%s", init_file))
            init_file = "sim/sram_init.hex";
        $readmemh(init_file, golden);
        for (i = 0; i < 32; i = i + 1) begin
            if (^golden[i] === 1'bx) begin
                $display("FATAL: row %0d of %0s is missing or invalid", i, init_file);
                $finish;
            end
            u_array.mem[i] = golden[i];
        end
        // Every row must be unique, otherwise a wrong-row read could go unnoticed
        for (i = 0; i < 32; i = i + 1)
            for (j = i + 1; j < 32; j = j + 1)
                if (golden[i] === golden[j]) begin
                    $display("FATAL: rows %0d and %0d hold the same value %h", i, j, golden[i]);
                    $finish;
                end

        // Defined idle state: bit lines precharged, word lines and sense amps off
        pre = 1'b1; sae = 1'b0; en = 1'b0;
        base_addr = 5'd0; offset = 3'd0; cin = 1'b0;
        #(`SETTLE);
        pre = 1'b0;

        // ---------------- Part 1: digital address path ----------------
        for (e = 0; e < 2; e = e + 1)
            for (i = 0; i < 32; i = i + 1)
                for (j = 0; j < 8; j = j + 1)
                    for (k = 0; k < 2; k = k + 1) begin
                        en = e; base_addr = i; offset = j; cin = k;
                        #(`SETTLE);
                        exp_sum = i + j + k;
                        exp_wl  = e ? (32'd1 << exp_sum[4:0]) : 32'd0;
                        path_checks = path_checks + 1;
                        if ({cout, eff_addr} !== exp_sum || wl !== exp_wl) begin
                            $display("FAIL path: en=%0d base=%0d off=%0d cin=%0d -> ea=%0d cout=%b wl=%h (exp ea=%0d cout=%b wl=%h)",
                                     e, i, j, k, eff_addr, cout, wl,
                                     exp_sum[4:0], exp_sum[5], exp_wl);
                            errors = errors + 1;
                        end
                    end

        // ---------------- Part 2: full read path ----------------
        en = 1'b0; #(`SETTLE);
        rows_read = 32'd0;
        for (i = 0; i < 32; i = i + 1) begin
            // Read i targets row i: varied offset and cin, with base chosen so that
            // base + offset + cin = i (mod 32). Low rows are reached by wrap-around.
            offset    = (i * 3) % 8;
            cin       = i % 2;
            base_addr = (i - offset - cin + 32) % 32;
            exp_sum   = base_addr + offset + cin;
            exp_data  = golden[exp_sum[4:0]];

            pre = 1'b1; #(2 * `SETTLE);        // precharge, WL off
            pre = 1'b0; #(`SETTLE);            // release bit lines
            en  = 1'b1; #(2 * `SETTLE);        // raise selected WL
            sae = 1'b1; #(`SETTLE);            // sense

            reads = reads + 1;
            if (dout !== exp_data) begin
                $display("FAIL read: base=%0d off=%0d cin=%0d row=%0d -> dout=%h, expected %h",
                         base_addr, offset, cin, exp_sum[4:0], dout, exp_data);
                errors = errors + 1;
            end else
                rows_read[exp_sum[4:0]] = 1'b1;

            sae = 1'b0; en = 1'b0; #(2 * `SETTLE);   // WL off before next precharge
        end

        if (rows_read !== 32'hFFFF_FFFF) begin
            $display("FAIL: not every row was read correctly (rows_read=%h)", rows_read);
            errors = errors + 1;
        end

        errors = errors + u_array.protocol_errors;

        if (errors == 0)
            $display("PASS: sram_addr_path, %0d address-path cases and %0d row reads correct (settle %0d ns)",
                     path_checks, reads, `SETTLE);
        else
            $display("FAIL: sram_addr_path, %0d errors", errors);
        $finish;
    end

endmodule
