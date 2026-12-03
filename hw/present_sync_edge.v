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

`default_nettype none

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
