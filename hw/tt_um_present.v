/*
 * Tiny Tapeout top level: PRESENT-80 encryption core.
 *
 *   ui_in[7:0]   data byte
 *   uio[0]       load_key   (in)
 *   uio[1]       load_pt    (in)
 *   uio[2]       start      (in)
 *   uio[3]       read_next  (in)
 *   uio[4]       busy       (out)
 *   uio[5]       done       (out)
 *   uio[7:6]     unused     (out, 0)
 *   uo_out[7:0]  ciphertext byte
 *
 * See docs/spec.md.
 */

`default_nettype none

module tt_um_present (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n     // reset, active low (0 = reset)
);

    // Each control pin: synchronise, then turn its rising edge into a pulse.
    wire load_key_pulse;
    wire load_pt_pulse;
    wire start_pulse;
    wire read_next_pulse;

    present_sync_edge u_sync_load_key  (.clk(clk), .rst_n(rst_n), .async_in(uio_in[0]), .pulse(load_key_pulse));
    present_sync_edge u_sync_load_pt   (.clk(clk), .rst_n(rst_n), .async_in(uio_in[1]), .pulse(load_pt_pulse));
    present_sync_edge u_sync_start     (.clk(clk), .rst_n(rst_n), .async_in(uio_in[2]), .pulse(start_pulse));
    present_sync_edge u_sync_read_next (.clk(clk), .rst_n(rst_n), .async_in(uio_in[3]), .pulse(read_next_pulse));

    wire busy;
    wire done;

    present_core u_core (
        .clk      (clk),
        .rst_n    (rst_n),
        .data     (ui_in),
        .load_key (load_key_pulse),
        .load_pt  (load_pt_pulse),
        .start    (start_pulse),
        .read_next(read_next_pulse),
        .busy     (busy),
        .done     (done),
        .ct_byte  (uo_out)
    );

    // uio[3:0] are inputs, uio[7:4] are outputs.
    assign uio_oe  = 8'b1111_0000;
    assign uio_out = {2'b00, done, busy, 4'b0000};

    wire _unused_ok = &{ena, uio_in[7:4], 1'b0};

endmodule
