// The full PRESENT-80 chip, core version 2 (area-reduced).
// Top module: tt_um_present (DESIGN_NAME in config.json).

`default_nettype none

// ===================== hw/present_sbox.v =====================
/*
 * PRESENT S-box: one 4-bit lookup, built as combinational logic.
 *
 * Python equivalent:   out = SBOX[in]
 *
 * There is no clock here. The output always equals S(input); when the input
 * changes, the output follows a few gate delays later.
 */


module present_sbox (
    input  wire [3:0] din,   // one nibble in
    output reg  [3:0] dout   // the substituted nibble out
);
    // "reg" here does NOT mean a flip-flop. In Verilog, any signal assigned
    // inside an always block must be declared reg. Because this block is
    // always @(*) (combinational), the tools build plain logic gates.

    always @(*) begin
        case (din)
            4'h0: dout = 4'hC;
            4'h1: dout = 4'h5;
            4'h2: dout = 4'h6;
            4'h3: dout = 4'hB;
            4'h4: dout = 4'h9;
            4'h5: dout = 4'h0;
            4'h6: dout = 4'hA;
            4'h7: dout = 4'hD;
            4'h8: dout = 4'h3;
            4'h9: dout = 4'hE;
            4'hA: dout = 4'hF;
            4'hB: dout = 4'h8;
            4'hC: dout = 4'h4;
            4'hD: dout = 4'h7;
            4'hE: dout = 4'h1;
            4'hF: dout = 4'h2;
            default: dout = 4'h0;  // never reached: all 16 inputs are listed above
        endcase
    end

endmodule

// ===================== hw/present_sbox_layer.v =====================
/*
 * PRESENT S-box layer: applies the S-box to all 16 nibbles of the state.
 *
 * Python equivalent:   sbox_layer(state)
 *
 * The Python loop "for i in range(16)" becomes 16 physical S-boxes side by
 * side, all working at the same time. Combinational: no clock.
 */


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

// ===================== hw/present_player.v =====================
/*
 * PRESENT permutation layer (pLayer): moves bit i to position P(i).
 *
 * Python equivalent:   p_layer(state)
 *     P(i) = (16 * i) mod 63   for i = 0..62
 *     P(63) = 63
 *
 * This module contains no gates at all. Every line just connects one input
 * wire to one output wire.
 */


module present_player (
    input  wire [63:0] din,
    output wire [63:0] dout
);

    // A generate loop runs when the circuit is BUILT, not while it runs.
    // It stamps out 63 separate assign statements, one wire each.
    genvar i;
    generate
        for (i = 0; i < 63; i = i + 1) begin : g_perm
            // Bit i goes to position (16 * i) mod 63, the same formula as p_position()
            assign dout[(16 * i) % 63] = din[i];
        end
    endgenerate

    // Bit 63 is the exception: it stays where it is.
    assign dout[63] = din[63];

endmodule

// ===================== hw/present_key_update.v =====================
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

// ===================== hw/present_sync_edge.v =====================
/*
 * Synchroniser and rising-edge detector for one control input.
 *
 * The input may change at any moment relative to clk (the demo board's
 * microcontroller drives it), so it first passes through two flip-flops in a
 * row. If the first one samples the input mid-change and becomes metastable,
 * it has a whole clock cycle to settle before the second one samples it.
 *
 * A third flip-flop remembers the previous value, so `pulse` is 1 for exactly
 * one clock cycle after each rising edge, however long the input stays high.
 */


module present_sync_edge (
    input  wire clk,
    input  wire rst_n,
    input  wire async_in,   // raw input pin
    output wire pulse       // one clock cycle high per rising edge
);

    reg s1;   // first synchroniser stage: may go metastable
    reg s2;   // second stage: safe to use
    reg s3;   // s2 delayed by one cycle, for edge detection

    always @(posedge clk) begin
        if (!rst_n) begin
            s1 <= 1'b0;
            s2 <= 1'b0;
            s3 <= 1'b0;
        end else begin
            s1 <= async_in;
            s2 <= s1;
            s3 <= s2;
        end
    end

    // High when the input is 1 now and was 0 one cycle ago.
    assign pulse = s2 & ~s3;

endmodule

// ===================== hw/present_core.v =====================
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

// ===================== hw/tt_um_present.v =====================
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
