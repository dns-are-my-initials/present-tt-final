/*
 * Self-checking testbench for present_sbox.
 * Exhaustive: tries all 16 possible inputs.
 * Expected values are the SBOX list in model/present.py (paper, Section 3).
 */

`default_nettype none

module tb_sbox;

    reg  [3:0] din;
    wire [3:0] dout;

    reg  [3:0] expected [0:15];
    integer i;
    integer errors;

    // The device under test (DUT): one copy of the S-box circuit.
    present_sbox dut (
        .din (din),
        .dout(dout)
    );

    initial begin
        $dumpfile("tb_sbox.vcd");     // waveform file, for the wave viewer
        $dumpvars(0, tb_sbox);

        expected[ 0] = 4'hC; expected[ 1] = 4'h5; expected[ 2] = 4'h6; expected[ 3] = 4'hB;
        expected[ 4] = 4'h9; expected[ 5] = 4'h0; expected[ 6] = 4'hA; expected[ 7] = 4'hD;
        expected[ 8] = 4'h3; expected[ 9] = 4'hE; expected[10] = 4'hF; expected[11] = 4'h8;
        expected[12] = 4'h4; expected[13] = 4'h7; expected[14] = 4'h1; expected[15] = 4'h2;

        errors = 0;
        for (i = 0; i < 16; i = i + 1) begin
            din = i;
            #1;  // let the logic settle (one time unit)
            // !== also catches x/z: an undriven output is a failure, not a pass
            if (dout !== expected[i]) begin
                $display("FAIL  din=%h  dout=%h  expected=%h", din, dout, expected[i]);
                errors = errors + 1;
            end
        end

        if (errors == 0)
            $display("PASS  S-box: all 16 inputs correct");
        else
            $display("FAIL  S-box: %0d of 16 inputs wrong", errors);
        $finish;
    end

endmodule
