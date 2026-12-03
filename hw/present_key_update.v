/*
 * PRESENT-80 key schedule: computes the next key register value.
 *
 * Python equivalent:   update_key(key, round_counter)
 *
 *   1. Rotate the 80-bit key left by 61 positions.
 *   2. Pass the top nibble (bits 79..76) through the S-box.
 *   3. XOR the 5-bit round counter into bits 19..15.
 *
 * Combinational: no clock. The core's key register stores the result.
 */

`default_nettype none

module present_key_update (
    input  wire [79:0] key_in,
    input  wire [4:0]  round_counter,   // 1 to 31
    output wire [79:0] key_out
);

    // Step 1: rotate left by 61. Rotating 80 bits left by 61 is the same as
    // rotating right by 19, so bits 18..0 move to the top and bits 79..19
    // move to the bottom. This is pure wiring: no gates.
    wire [79:0] rotated = {key_in[18:0], key_in[79:19]};

    // Step 2: the one S-box in the key schedule.
    wire [3:0] top_sbox;
    present_sbox u_sbox (
        .din (rotated[79:76]),
        .dout(top_sbox)
    );

    // Step 3: put the pieces back together.
    //   bits 79..76: S-box output
    //   bits 75..20: unchanged
    //   bits 19..15: XORed with the round counter (5 XOR gates)
    //   bits 14..0 : unchanged
    assign key_out = {top_sbox,
                      rotated[75:20],
                      rotated[19:15] ^ round_counter,
                      rotated[14:0]};

endmodule
