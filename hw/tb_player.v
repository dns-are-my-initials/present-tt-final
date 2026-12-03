/*
 * Self-checking testbench for present_player.
 * The module is named tb so it can be pasted straight into Vulkos's tb/tb.v.
 *
 * Part 1, exhaustive for single bits: a 1 in each of the 64 positions must
 *         come out at exactly position P(i), with every other bit 0.
 * Part 2, whole words: expected outputs were computed by p_layer() in
 *         model/present.py, the golden reference.
 */

`default_nettype none

module tb;

    reg  [63:0] din;
    wire [63:0] dout;

    integer i;
    integer dest;
    integer errors;

    present_player dut (
        .din (din),
        .dout(dout)
    );

    task check_word(input [63:0] value, input [63:0] expected);
        begin
            din = value;
            #1;
            if (dout !== expected) begin
                $display("FAIL  din=%h  dout=%h  expected=%h", value, dout, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("waves/player.vcd");
        $dumpvars(0, tb);
        errors = 0;

        // Part 1: every single bit position.
        for (i = 0; i < 64; i = i + 1) begin
            din = 64'd1 << i;
            #1;
            dest = (i == 63) ? 63 : (16 * i) % 63;
            if (dout !== (64'd1 << dest)) begin
                $display("FAIL  bit %0d: expected it at %0d, got dout=%h", i, dest, dout);
                errors = errors + 1;
            end
        end

        // Part 2: whole words, expected values from the Python model.
        check_word(64'h0123456789ABCDEF, 64'h00FF0F0F33335555);
        check_word(64'hFFFF0000FFFF0000, 64'hF0F0F0F0F0F0F0F0);
        check_word(64'h8000000000000001, 64'h8000000000000001);
        check_word(64'hDEADBEEFCAFEF00D, 64'hFFF9D7B96F789929);

        if (errors == 0) begin
            $display("PASS  P-layer: 64 single-bit tests and 4 word tests correct");
            $display("VULKOS_RESULT: PASS");
            $finish;
        end else begin
            $display("FAIL  P-layer: %0d errors", errors);
            $display("VULKOS_RESULT: FAIL");
            $fatal(1, "P-layer test failed");
        end
    end

endmodule
