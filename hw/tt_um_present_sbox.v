/*
 * Tiny Tapeout wrapper for one PRESENT S-box, so it can go through the full
 * flow on its own and give a first real area number.
 *
 *   ui_in[3:0]   nibble in
 *   uo_out[3:0]  S(nibble) out
 *
 * Needs present_sbox.v in the same project (or pasted into the same file).
 */

`default_nettype none

module tt_um_present_sbox (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n     // reset, active low (0 = reset)
);

    wire [3:0] sbox_out;

    // One instance = one physical copy of the S-box circuit on the chip.
    present_sbox u_sbox (
        .din (ui_in[3:0]),
        .dout(sbox_out)
    );

    assign uo_out  = {4'b0000, sbox_out};
    assign uio_out = 8'h00;
    assign uio_oe  = 8'h00;
    wire _unused_ok = &{ena, clk, rst_n, ui_in[7:4], uio_in, 1'b0};

endmodule
