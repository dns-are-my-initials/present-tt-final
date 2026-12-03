/*
 * Self-checking testbench for the Tiny Tapeout wrapper tt_um_present_sbox.
 * Tests the S-box through the real chip pins, exactly as the fabricated chip
 * would be used: nibble on ui_in[3:0], result on uo_out[3:0].
 *
 * Exhaustive: all 16 nibbles, each tried with every value of the unused
 * upper input bits (ui_in[7:4]) to show they have no effect.
 */

`default_nettype none

module tb_tt_present_sbox;

    reg  [7:0] ui_in;
    wire [7:0] uo_out;
    reg  [7:0] uio_in;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;
    reg        ena;
    reg        clk;
    reg        rst_n;

    reg  [3:0] expected [0:15];
    integer nib;
    integer upper;
    integer errors;

    tt_um_present_sbox dut (
        .ui_in  (ui_in),
        .uo_out (uo_out),
        .uio_in (uio_in),
        .uio_out(uio_out),
        .uio_oe (uio_oe),
        .ena    (ena),
        .clk    (clk),
        .rst_n  (rst_n)
    );

    initial begin
        $dumpfile("tb_tt_present_sbox.vcd");
        $dumpvars(0, tb_tt_present_sbox);

        expected[ 0] = 4'hC; expected[ 1] = 4'h5; expected[ 2] = 4'h6; expected[ 3] = 4'hB;
        expected[ 4] = 4'h9; expected[ 5] = 4'h0; expected[ 6] = 4'hA; expected[ 7] = 4'hD;
        expected[ 8] = 4'h3; expected[ 9] = 4'hE; expected[10] = 4'hF; expected[11] = 4'h8;
        expected[12] = 4'h4; expected[13] = 4'h7; expected[14] = 4'h1; expected[15] = 4'h2;

        // Fixed values for the pins this design does not use.
        uio_in = 8'h00;
        ena    = 1'b1;
        clk    = 1'b0;
        rst_n  = 1'b1;
        errors = 0;

        for (upper = 0; upper < 16; upper = upper + 1) begin
            for (nib = 0; nib < 16; nib = nib + 1) begin
                ui_in = (upper << 4) | nib;   // upper bits = upper, low nibble = nib
                #1;
                if (uo_out !== {4'b0000, expected[nib]}) begin
                    $display("FAIL  ui_in=%h  uo_out=%h  expected=%h",
                             ui_in, uo_out, {4'b0000, expected[nib]});
                    errors = errors + 1;
                end
            end
        end

        // The bidirectional pins must be inputs (oe = 0) and driven to 0.
        if (uio_oe !== 8'h00 || uio_out !== 8'h00) begin
            $display("FAIL  uio_oe=%h uio_out=%h, both should be 00", uio_oe, uio_out);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS  tt_um_present_sbox: 256 pin combinations correct");
        else
            $display("FAIL  tt_um_present_sbox: %0d errors", errors);
        $finish;
    end

endmodule
