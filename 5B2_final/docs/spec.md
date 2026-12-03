# PRESENT-80 encryption core: interface specification (final design)

Tiny Tapeout, 1×1 tile, SkyWater 130 nm. Top module: `tt_um_present`.

## Function

Encrypts one 64-bit plaintext block with an 80-bit key using PRESENT-80
(Bogdanov et al., CHES 2007): 31 rounds plus a final key addition.
Round-based architecture: one round per clock cycle, 31 cycles per block.
The final key addition is applied on the 8-bit output path.

This interface is the same in every version (v1, v2, v3a, v3b); the versions differ only inside
the chip. The final design is in `hw/present_core.v` (git tag `final`).

## Pins

| Pin | Direction | Name | Use |
|---|---|---|---|
| `ui_in[7:0]` | in | `data` | Data byte for loading |
| `uio[0]` | in | `load_key` | Rising edge: shift `data` into the key register |
| `uio[1]` | in | `load_pt` | Rising edge: shift `data` into the state register |
| `uio[2]` | in | `start` | Rising edge: begin encryption |
| `uio[3]` | in | `read_next` | Rising edge: show the next ciphertext byte |
| `uio[4]` | out | `busy` | 1 while encrypting |
| `uio[5]` | out | `done` | 1 when the ciphertext is ready |
| `uio[7:6]` | out | – | Unused, driven to 0 |
| `uo_out[7:0]` | out | `ct_byte` | Current ciphertext byte |
| `clk` | in | – | System clock, target 50 MHz (20 ns) |
| `rst_n` | in | – | Synchronous reset, active low |

`uio_oe = 8'b1111_0000` (bits 0–3 inputs, bits 4–7 outputs).

## Behaviour

**Strobes, not levels.** Each control input acts once, on its rising edge.
Each strobe passes through a 2-flip-flop synchroniser, then an edge detector.
This works whether `clk` is fast and free-running or stepped by the
demo-board microcontroller, and protects against metastability from
inputs that change at any time relative to `clk`.

**Timing rules for the host.** Each strobe must stay high for at least
3 clock cycles and low for at least 3 cycles before the next one, so the
synchroniser sees every edge. `data` must be set before its strobe rises and
held until the strobe falls: the core samples it 2–3 cycles after the rise.
Because `data` is only sampled once it has been stable for several cycles,
it needs no synchroniser of its own.

If several strobes act in the same cycle, the priority is
`start` > `load_key` > `load_pt` > `read_next`.

**Loading.** On each `load_key` edge, the key register shifts left by 8 bits
and `data` enters the bottom byte: 10 edges load 80 bits, most significant
byte first. `load_pt` does the same for the 64-bit state register: 8 edges,
most significant byte first. This matches how the paper writes its test vectors.

**Encrypting.** A `start` edge sets `busy`. Each clock cycle performs one
round (add round key, S-box layer, P-layer) and one key-schedule update.
After round 31, `busy` falls and `done` rises. Total: 31 clock cycles.
The final key addition is applied as the ciphertext is read (below).

**Reading.** When `done` is 1, `ct_byte` shows the most significant
ciphertext byte: the top state byte XOR the top key byte (the final round
key). Each `read_next` edge shifts the state and key registers left by
8 bits together, so the next bytes line up: 8 edges read all 64 bits.
No separate output register is needed, and the final key addition costs
8 XOR gates instead of a 64-bit selector input on every state bit.

**The key must be reloaded for every block.** The key schedule overwrites
the key register during encryption. Keeping the original key would need
80 more flip-flops (about 6 GE per bit in the paper, roughly 480 GE), which
contradicts the area objective.

**Illegal or awkward inputs.**
- `start`, `load_key` and `load_pt` edges while `busy` = 1 are ignored.
- `read_next` edges while `done` = 0 are ignored.
- A `load_key`, `load_pt` or `start` edge clears `done`.

**Reset.** `rst_n` = 0 on a clock edge clears the control registers:
round counter, synchronisers, `busy` and `done`. The 144 datapath flip-flops
(state and key) are not reset, which saves a gate per bit; they are always
loaded before use. All outputs are defined after reset, because `ct_byte`
is forced to 0 until `done` = 1.

## Verification plan

1. The 4 official test vectors (paper, Appendix I), loaded and read back
   through the pins.
2. cocotb: thousands of random key and plaintext pairs, checked against
   `model/present.py`.
3. Edge cases: reset during encryption, `start` while busy, loading while busy,
   reading before `done`, back-to-back encryptions, strobes held for many cycles.
4. The host timing limits at their tightest: strobes exactly 3 cycles high
   and 3 low, with `data` changing the moment its strobe falls.
5. Gate-level simulation of the same tests on the post-layout netlist.

## Testing the fabricated chip

The demo board's microcontroller drives the pins: load the key and plaintext
byte by byte, pulse `start`, wait for `done`, read 8 bytes, and compare with
the paper's test vectors.
