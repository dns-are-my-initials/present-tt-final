/*
 * cocotb wrapper for tt_um_present. It only instantiates the chip; all the
 * stimulus and checking lives in test.py.
 *
 * GL_TEST is defined for gate-level simulation. The post-layout netlist has
 * real power pins (VPWR, VGND), so they are tied to 1 and 0 here.
 */

`default_nettype none

module cocotb_top ();

    // Waveform of the pins only (level 1) to keep the file small over
    // thousands of encryptions. Open tb.vcd in a waveform viewer.
    initial begin
        $dumpfile("cocotb_top.vcd");
        $dumpvars(1, cocotb_top);
        #1;
    end

    reg        clk;
    reg        rst_n;
    reg        ena;
    reg  [7:0] ui_in;
    reg  [7:0] uio_in;
    wire [7:0] uo_out;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

`ifdef GL_TEST
    wire VPWR = 1'b1;
    wire VGND = 1'b0;
`endif

    tt_um_present user_project (
`ifdef GL_TEST
        .VPWR   (VPWR),
        .VGND   (VGND),
`endif
        .ui_in  (ui_in),
        .uo_out (uo_out),
        .uio_in (uio_in),
        .uio_out(uio_out),
        .uio_oe (uio_oe),
        .ena    (ena),
        .clk    (clk),
        .rst_n  (rst_n)
    );

endmodule
