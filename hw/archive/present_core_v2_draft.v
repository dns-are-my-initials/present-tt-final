/*
 * PRESENT-80 round-based encryption core (v2, area-reduced).
 *
 * Python equivalent:   encrypt(plaintext, key), plus loading and reading.
 *
 * One round per clock cycle: 31 rounds, so an encryption takes 31 cycles.
 * The final key addition is done on the 8-bit output path instead of on the
 * 64-bit state, and reading shifts both registers. The control inputs are
 * one-cycle pulses (from present_sync_edge). See docs/spec.md.
 *
 * Changes from v1, to fit the tile (v1 used 74% of the core and failed placement):
 *   - state and key have no reset: saves a gate per bit on 144 bits.
 *   - each register now chooses between only 3 values (keep, next round,
 *     shift in a byte) instead of up to 5.
 */

`default_nettype none

module present_core (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] data,        // byte being loaded
    input  wire       load_key,    // pulse: shift data into the key register
    input  wire       load_pt,     // pulse: shift data into the state register
    input  wire       start,       // pulse: begin encryption
    input  wire       read_next,   // pulse: show the next ciphertext byte
    output reg        busy,
    output reg        done,
    output wire [7:0] ct_byte      // current ciphertext byte
);

    // ---------------------------------------------------------------------
    // Registers.
    // ---------------------------------------------------------------------
    reg [63:0] state;   // plaintext in, cipher state out (64 flip-flops, no reset)
    reg [79:0] key;     // key register (80 flip-flops, no reset)
    reg [4:0]  round;   // round counter, 1 to 31 (reset)

    // ---------------------------------------------------------------------
    // One round of combinational logic, built from the verified blocks.
    // ---------------------------------------------------------------------
    wire [63:0] after_ark;     // after add round key
    wire [63:0] after_sbox;    // after the S-box layer
    wire [63:0] after_round;   // after the P-layer: the next state
    wire [79:0] next_key;      // the next key register value

    assign after_ark = state ^ key[79:16];   // round key = top 64 key bits

    present_sbox_layer u_sbox_layer (
        .din (after_ark),
        .dout(after_sbox)
    );

    present_player u_player (
        .din (after_sbox),
        .dout(after_round)
    );

    present_key_update u_key_update (
        .key_in       (key),
        .round_counter(round),
        .key_out      (next_key)
    );

    // ---------------------------------------------------------------------
    // Control registers: reset to a known state.
    // ---------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n) begin
            busy  <= 1'b0;
            done  <= 1'b0;
            round <= 5'd0;
        end else if (busy) begin
            if (round == 5'd31) begin
                busy <= 1'b0;          // round 31 is the last one
                done <= 1'b1;
            end
            round <= round + 5'd1;
        end else if (start) begin
            busy  <= 1'b1;
            round <= 5'd1;
            done  <= 1'b0;
        end else if (load_key || load_pt) begin
            done  <= 1'b0;
        end
    end

    // ---------------------------------------------------------------------
    // Datapath registers: no reset. They are always loaded before use, and
    // the output is hidden until done = 1, so their power-up value never
    // reaches a pin. Each register chooses between 3 values only.
    // ---------------------------------------------------------------------
    wire shift_state = !busy && !start && !load_key && (load_pt || (read_next && done));
    wire shift_key   = !busy && !start && (load_key || (!load_pt && read_next && done));

    always @(posedge clk) begin
        if (busy)
            state <= after_round;               // one round
        else if (shift_state)
            state <= {state[55:0], data};       // load plaintext, or read out

        if (busy)
            key <= next_key;                    // next round key
        else if (shift_key)
            key <= {key[71:0], data};           // load key, or read out
    end

    // After round 31 the key register holds the last round key K32, so the
    // final key addition happens here, on 8 bits instead of 64. Reading
    // shifts state and key together, so each byte lines up with its key byte.
    assign ct_byte = done ? (state[63:56] ^ key[79:72]) : 8'h00;

endmodule
