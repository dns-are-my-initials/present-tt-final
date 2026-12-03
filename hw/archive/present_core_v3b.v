/*
 * PRESENT-80 round-based encryption core, version 3b (busy duplicated).
 *
 * Python equivalent:   encrypt(plaintext, key), plus loading and reading.
 *
 * One round per clock cycle: 31 clock cycles per encryption. The final key
 * addition is applied byte by byte as the ciphertext is read out.
 *
 * Why (see results/analysis/slew): in version 2 the `busy`
 * flip-flop drove 146 selector inputs, and the load/shift enables computed
 * from it drove 32 to 80. The layout tools split those nets into trees of
 * slow delay buffers, which caused most of the max-slew violations.
 *
 * Version 3b changes ONE thing: busy is duplicated, one copy per group of
 * GROUP state or key bits. Each group also computes its own shift enables
 * from its own copy, so no control net drives more than one group.
 * Timing, interface and behaviour are exactly as in version 2.
 *
 * (Version 3a, in hw/archive/present_core_v3a.v, also registered the decoded
 * commands and the input byte. It reduced fanout further but added 27
 * flip-flops and 50 more hold buffers, and no longer fitted in the tile:
 * detailed placement failed, DPL-0036.)
 *
 * Kept from version 2: the 144 data flip-flops have no reset, because their
 * contents only matter after they have been loaded and the output is held
 * at 0 until `done`.
 *
 * The control inputs are one-cycle pulses (from present_sync_edge).
 */

`default_nettype none

module present_core #(
    // Register bits controlled by each copy of busy. Must divide 64 and 80.
    parameter GROUP = 16
) (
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
    localparam NS = 64 / GROUP;    // busy copies for the state register
    localparam NK = 80 / GROUP;    // busy copies for the key register

    // Command decoding, as in version 2 (priority start > load_key >
    // load_pt > read_next, all ignored while busy).
    wire idle     = ~busy;
    wire do_start = idle & start;

    // Next value of busy, shared by the main register and every copy.
    wire next_busy = rst_n & (busy ? (round != 5'd31) : do_start);

    // Datapath, one group of GROUP bits at a time. Each group has its own
    // copy of busy, in its own (* keep *) always block: synthesis would
    // otherwise merge identical flip-flops back into one (checked with
    // Yosys). Each group also decodes its own shift enables from its own
    // copy, so those small gates are not shared between groups either.
    wire [63:0] state_shifted = {state[55:0], data};
    wire [79:0] key_shifted   = {key[71:0],   data};

    genvar g;
    generate
        for (g = 0; g < NS; g = g + 1) begin : g_state
            (* keep *) reg busy_copy;
            (* keep *) always @(posedge clk) busy_copy <= next_busy;
            // load_pt or read (read needs done), unless start or load_key wins
            wire shift = ~busy_copy & ~start & ~load_key & (load_pt | (read_next & done));
            always @(posedge clk)
                if (busy_copy)
                    state[g*GROUP +: GROUP] <= after_round[g*GROUP +: GROUP];
                else if (shift)
                    state[g*GROUP +: GROUP] <= state_shifted[g*GROUP +: GROUP];
        end
        for (g = 0; g < NK; g = g + 1) begin : g_key
            (* keep *) reg busy_copy;
            (* keep *) always @(posedge clk) busy_copy <= next_busy;
            // load_key or read (read needs done), unless start or load_pt wins
            wire shift = ~busy_copy & ~start & (load_key | (~load_pt & read_next & done));
            always @(posedge clk)
                if (busy_copy)
                    key[g*GROUP +: GROUP] <= next_key[g*GROUP +: GROUP];
                else if (shift)
                    key[g*GROUP +: GROUP] <= key_shifted[g*GROUP +: GROUP];
        end
    endgenerate

    // ---------------------------------------------------------------------
    // Control registers: reset.
    // ---------------------------------------------------------------------
    // The control copy of busy (also the busy output pin), kept separate.
    (* keep *) always @(posedge clk)
        busy <= next_busy;

    always @(posedge clk) begin
        if (!rst_n) begin
            round <= 5'd0;
            done  <= 1'b0;
        end else if (busy) begin
            round <= round + 5'd1;
            if (round == 5'd31)            // round 31 has just been done
                done <= 1'b1;
        end else if (do_start) begin
            round <= 5'd1;
            done  <= 1'b0;
        end else if (~start & (load_key | load_pt)) begin
            done  <= 1'b0;
        end
    end

    // The ciphertext is the state XOR the final round key (top 64 key bits).
    // Reading shifts state and key together, so the top bytes always line up.
    // Outputs are held at 0 until the encryption is done.
    assign ct_byte = done ? (state[63:56] ^ key[79:72]) : 8'h00;

endmodule
