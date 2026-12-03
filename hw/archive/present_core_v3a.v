/*
 * PRESENT-80 round-based encryption core, version 3 (low-fanout control).
 *
 * Python equivalent:   encrypt(plaintext, key), plus loading and reading.
 *
 * One round per clock cycle: 31 clock cycles per encryption. The final key
 * addition is applied byte by byte as the ciphertext is read out.
 *
 * Why version 3 (see results/analysis/slew):
 *   In version 2, `busy` drove 146 selector inputs and the decoded load/shift
 *   enables drove 32 to 80 each. The layout tools split those nets into
 *   trees of slow delay buffers, which caused most of the max-slew
 *   violations at the slow corner. Version 3 removes the high fanout at its
 *   source:
 *     1. `busy` is duplicated: one copy per group of GROUP state or key bits,
 *        so no copy drives more than GROUP selector inputs.
 *     2. The decoded commands (start, load key, load plaintext, read) are
 *        stored in flip-flops, and the shift enables are duplicated the same
 *        way. Each datapath selector is now driven straight from a
 *        flip-flop, not from a chain of logic and buffers.
 *     3. Storing the commands delays every action by one clock cycle, so the
 *        input byte is also stored for one cycle (data_r). The chip therefore
 *        still samples ui_in at the same moment as version 2 (2-3 cycles after
 *        the strobe rises), and the host timing rules in docs/spec.md are
 *        unchanged. An encryption still takes exactly 31 cycles.
 *     4. Reset is folded into the next-value logic of the duplicated
 *        registers, so the reset net itself stays low-fanout.
 *   Function is identical to version 2 (same cocotb test suite).
 *
 * Kept from version 2: the 144 data flip-flops (state, key, data_r) have no
 * reset, because their contents only matter after they have been loaded and
 * the output is held at 0 until `done`.
 *
 * The control inputs are one-cycle pulses (from present_sync_edge).
 */

`default_nettype none

module present_core #(
    // Flip-flops controlled by each copy of busy / shift enable.
    // Must divide both 64 and 80: 8 or 16.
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

    localparam NS = 64 / GROUP;    // copies controlling the state register
    localparam NK = 80 / GROUP;    // copies controlling the key register

    // ---------------------------------------------------------------------
    // Registers
    // ---------------------------------------------------------------------
    reg [63:0] state;              // plaintext in, cipher state out (no reset)
    reg [79:0] key;                // key register (no reset)
    reg [7:0]  data_r;             // input byte, one cycle late (no reset)
    reg [4:0]  round;              // round counter, 1 to 31

    // Commands, decoded one cycle after the strobe pulse.
    reg go_start;
    reg go_load_key;
    reg go_load_pt;

    // Copies of the datapath controls, one per group of GROUP bits:
    //   busy_s / shift_s for the state register, busy_k / shift_k for the key.
    // Each copy is its own register in its own `always` block, marked
    // (* keep *). Synthesis normally merges identical flip-flops back into
    // one (checked with Yosys: a `keep` on a vector reg is not enough), which
    // would recreate the high-fanout net this version removes.
    wire [NS-1:0] busy_s;
    wire [NK-1:0] busy_k;
    wire [NS-1:0] shift_s;
    wire [NK-1:0] shift_k;

    // ---------------------------------------------------------------------
    // One round of combinational logic, built from the verified blocks.
    // ---------------------------------------------------------------------
    wire [63:0] after_ark;     // after add round key
    wire [63:0] after_sbox;    // after the S-box layer
    wire [63:0] after_round;   // after the P-layer: the next state
    wire [79:0] next_key;      // the next key register value

    assign after_ark = state ^ key[79:16];

    present_sbox_layer u_sbox_layer (.din(after_ark),  .dout(after_sbox));
    present_player     u_player     (.din(after_sbox), .dout(after_round));
    present_key_update u_key_update (.key_in(key), .round_counter(round), .key_out(next_key));

    // ---------------------------------------------------------------------
    // Command decoding (same priority as version 2):
    // start > load_key > load_pt > read_next, all ignored while busy.
    // ---------------------------------------------------------------------
    wire idle         = ~busy;
    wire dec_start    = idle & start;
    wire dec_load_key = idle & ~start & load_key;
    wire dec_load_pt  = idle & ~start & ~load_key & load_pt;
    wire dec_read     = idle & ~start & ~load_key & ~load_pt & read_next & done;

    wire last_round = (round == 5'd31);

    // Next values of the duplicated registers, with reset folded in.
    wire next_busy    = rst_n & (busy ? ~last_round : go_start);
    wire next_shift_s = rst_n & (dec_load_pt  | dec_read);
    wire next_shift_k = rst_n & (dec_load_key | dec_read);

    // ---------------------------------------------------------------------
    // Control registers
    // ---------------------------------------------------------------------
    // The control copy of busy (also the busy output pin), kept separate
    // from the datapath copies for the same reason.
    (* keep *) always @(posedge clk)
        busy <= next_busy;

    genvar g;
    generate
        for (g = 0; g < NS; g = g + 1) begin : g_state_ctrl
            (* keep *) reg busy_copy;
            (* keep *) reg shift_copy;
            (* keep *) always @(posedge clk) busy_copy  <= next_busy;
            (* keep *) always @(posedge clk) shift_copy <= next_shift_s;
            assign busy_s[g]  = busy_copy;
            assign shift_s[g] = shift_copy;
        end
        for (g = 0; g < NK; g = g + 1) begin : g_key_ctrl
            (* keep *) reg busy_copy;
            (* keep *) reg shift_copy;
            (* keep *) always @(posedge clk) busy_copy  <= next_busy;
            (* keep *) always @(posedge clk) shift_copy <= next_shift_k;
            assign busy_k[g]  = busy_copy;
            assign shift_k[g] = shift_copy;
        end
    endgenerate

    always @(posedge clk) begin
        if (!rst_n) begin
            go_start    <= 1'b0;
            go_load_key <= 1'b0;
            go_load_pt  <= 1'b0;
            round       <= 5'd0;
            done        <= 1'b0;
        end else begin
            go_start    <= dec_start;
            go_load_key <= dec_load_key;
            go_load_pt  <= dec_load_pt;

            if (busy) begin
                round <= round + 5'd1;
                if (last_round)
                    done <= 1'b1;
            end else if (go_start) begin
                round <= 5'd1;
                done  <= 1'b0;
            end else if (go_load_key | go_load_pt) begin
                done <= 1'b0;
            end
        end
    end

    // ---------------------------------------------------------------------
    // Datapath registers: each bit keeps, shifts in a byte, or takes the
    // next round, controlled by its own group's copies of busy and shift.
    // ---------------------------------------------------------------------
    wire [63:0] state_shifted = {state[55:0], data_r};
    wire [79:0] key_shifted   = {key[71:0],   data_r};

    always @(posedge clk)
        data_r <= data;

    integer i;
    always @(posedge clk) begin
        for (i = 0; i < 64; i = i + 1) begin
            if (busy_s[i / GROUP])
                state[i] <= after_round[i];
            else if (shift_s[i / GROUP])
                state[i] <= state_shifted[i];
        end
        for (i = 0; i < 80; i = i + 1) begin
            if (busy_k[i / GROUP])
                key[i] <= next_key[i];
            else if (shift_k[i / GROUP])
                key[i] <= key_shifted[i];
        end
    end

    // ---------------------------------------------------------------------
    // Output: the final round key is added byte by byte as it is read.
    // ---------------------------------------------------------------------
    assign ct_byte = done ? (state[63:56] ^ key[79:72]) : 8'h00;

endmodule
