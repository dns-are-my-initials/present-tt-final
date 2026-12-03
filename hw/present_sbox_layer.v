/*
 * PRESENT S-box layer: applies the S-box to all 16 nibbles of the state.
 *
 * Python equivalent:   sbox_layer(state)
 *
 * The Python loop "for i in range(16)" becomes 16 physical S-boxes side by
 * side, all working at the same time. Combinational: no clock.
 */

`default_nettype none

module present_sbox_layer (
    input  wire [63:0] din,
    output wire [63:0] dout
);

    // Build-time loop: stamps out 16 copies of present_sbox.
    // Copy i handles nibble i, which is bits 4*i+3 down to 4*i.
    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : g_sbox
            present_sbox u_sbox (
                .din (din[4*i+3 : 4*i]),
                .dout(dout[4*i+3 : 4*i])
            );
        end
    endgenerate

endmodule
