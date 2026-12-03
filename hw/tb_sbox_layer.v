/*
 * Self-checking testbench for present_sbox_layer.
 * The module is named tb so it can be pasted straight into Vulkos's tb/tb.v.
 *
 * Part 1, exhaustive per nibble: every value (16) in every position (16),
 *         with the other nibbles 0 (which the S-box turns into C).
 * Part 2, whole words: expected outputs computed by sbox_layer() in
 *         model/present.py.
 */

`default_nettype none

module tb;

    reg  [63:0] din;
    wire [63:0] dout;

    reg  [3:0]  sbox_table [0:15];
    reg  [63:0] expected;
    reg  [4:0]  pos;      // 5 bits so the loops can count to 16 and stop
    reg  [4:0]  val;
    integer     errors;

    present_sbox_layer dut (
        .din (din),
        .dout(dout)
    );

    task check_word(input [63:0] value, input [63:0] want);
        begin
            din = value;
            #1;
            if (dout !== want) begin
                $display("FAIL  din=%h  dout=%h  expected=%h", value, dout, want);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("waves/sbox_layer.vcd");
        $dumpvars(0, tb);

        sbox_table[ 0] = 4'hC; sbox_table[ 1] = 4'h5; sbox_table[ 2] = 4'h6; sbox_table[ 3] = 4'hB;
        sbox_table[ 4] = 4'h9; sbox_table[ 5] = 4'h0; sbox_table[ 6] = 4'hA; sbox_table[ 7] = 4'hD;
        sbox_table[ 8] = 4'h3; sbox_table[ 9] = 4'hE; sbox_table[10] = 4'hF; sbox_table[11] = 4'h8;
        sbox_table[12] = 4'h4; sbox_table[13] = 4'h7; sbox_table[14] = 4'h1; sbox_table[15] = 4'h2;
        errors = 0;

        // Part 1: one nibble at a time.
        for (pos = 5'd0; pos < 5'd16; pos = pos + 5'd1) begin
            for (val = 5'd0; val < 5'd16; val = val + 5'd1) begin
                din = 64'd0;
                din[{pos[3:0], 2'b00} +: 4] = val[3:0];
                expected = 64'hCCCC_CCCC_CCCC_CCCC;
                expected[{pos[3:0], 2'b00} +: 4] = sbox_table[val[3:0]];
                #1;
                if (dout !== expected) begin
                    $display("FAIL  nibble %0d value %h: dout=%h expected=%h",
                             pos, val[3:0], dout, expected);
                    errors = errors + 1;
                end
            end
        end

        // Part 2: whole words from the Python model.
        check_word(64'h0123456789ABCDEF, 64'hC56B90AD3EF84712);
        check_word(64'hFEDCBA9876543210, 64'h21748FE3DA09B65C);
        check_word(64'hFFFFFFFFFFFFFFFF, 64'h2222222222222222);
        check_word(64'hDEADBEEFCAFEF00D, 64'h71F781124F212CC7);

        if (errors == 0) begin
            $display("PASS  S-box layer: 256 nibble tests and 4 word tests correct");
            $display("VULKOS_RESULT: PASS");
            $finish;
        end else begin
            $display("FAIL  S-box layer: %0d errors", errors);
            $display("VULKOS_RESULT: FAIL");
            $fatal(1, "S-box layer test failed");
        end
    end

endmodule
