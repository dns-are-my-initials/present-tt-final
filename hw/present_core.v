/*
 * PRESENT-80 round-based encryption core, version 2 (area-reduced).
 *
 * Python equivalent:   encrypt(plaintext, key), plus loading and reading.
 *
 * One round per clock cycle: 31 clock cycles per encryption. The final key
 * addition is not done as a separate cycle: it is applied byte by byte as the
 * ciphertext is read out (8 XOR gates instead of a 64-bit selector input).
 *
 * Changes from version 1 (hw/archive/present_core_v1.v), all to save area:
 *   1. Each state bit now chooses between 3 next values instead of 5:
 *      keep, shift in a byte, or the next round.
 *      - Loading and reading use the same shift, so they share one path.
 *      - The final key addition moved to the output (see ct_byte).
 *   2. The 144 data flip-flops (state and key) have no reset. Their contents
 *      only matter after they have been loaded, and the outputs are held at 0
 *      until `done`, so a reset there costs one gate per bit for nothing.
 *      The control flip-flops (busy, done, round) are still reset.
 *
 * The control inputs are one-cycle pulses (from present_sync_edge).
 * See docs/spec.md for the full behaviour.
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
    // Registers
    // ---------------------------------------------------------------------
    reg [63:0] state;   // plaintext in, cipher state out (no reset)
    reg [79:0] key;     // key register (no reset)
    reg [4:0]  round;   // round counter, 1 to 31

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
    // Which action happens this cycle. Only one, in priority order:
    // start > load_key > load_pt > read_next. Nothing while busy.
    // ---------------------------------------------------------------------
    wire idle        = ~busy;
    wire do_start    = idle & start;
    wire do_load_key = idle & ~start & load_key;
    wire do_load_pt  = idle & ~start & ~load_key & load_pt;
    wire do_read     = idle & ~start & ~load_key & ~load_pt & read_next & done;

    // Loading and reading both shift left by one byte.
    wire shift_key   = do_load_key | do_read;
    wire shift_state = do_load_pt  | do_read;

    // ---------------------------------------------------------------------
    // Data registers: no reset. Each bit picks one of three values.
    // ---------------------------------------------------------------------
    always @(posedge clk) begin
        if (busy) begin
            state <= after_round;
            key   <= next_key;
        end else begin
            if (shift_state)
                state <= {state[55:0], data};
            if (shift_key)
                key   <= {key[71:0], data};
        end
    end

    // ---------------------------------------------------------------------
    // Control registers: reset.
    // ---------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n) begin
            round <= 5'd0;
            busy  <= 1'b0;
            done  <= 1'b0;
        end else if (busy) begin
            round <= round + 5'd1;
            if (round == 5'd31) begin       // round 31 has just been done
                busy <= 1'b0;
                done <= 1'b1;
            end
        end else if (do_start) begin
            busy  <= 1'b1;
            round <= 5'd1;
            done  <= 1'b0;
        end else if (do_load_key | do_load_pt) begin
            done  <= 1'b0;
        end
    end

    // The ciphertext is the state XOR the final round key (top 64 key bits).
    // Reading shifts state and key together, so the top bytes always line up.
    // Outputs are held at 0 until the encryption is done.
    assign ct_byte = done ? (state[63:56] ^ key[79:72]) : 8'h00;

endmodule
