"""cocotb tests for tt_um_present (PRESENT-80 on a Tiny Tapeout tile).

The SAME tests run on two versions of the design:
    make                RTL: the Verilog in src/project.v
    make GATES=yes      gate level: the netlist of real SkyWater cells
                        produced by the flow (gate_level_netlist.v)

Every expected ciphertext comes from the Python golden model (model/present.py),
which itself matches the four official test vectors of the PRESENT paper.

The chip is driven only through its pins, exactly as the demo board's
microcontroller will drive the fabricated chip. Inputs are changed, and outputs
read, on the falling clock edge, so the test never races the rising-edge
flip-flops.

Settings (environment variables):
    N_RANDOM        number of random encryptions (default 1000 RTL, 200 gate level)
    SEED            random seed (default 2026), printed so a failure can be replayed
    CLK_PERIOD_NS   simulation clock period (default 100 ns). Gate-level simulation
                    here checks FUNCTION, not speed: speed is proven by static
                    timing analysis at all nine corners.
"""

import inspect
import os
import random
import sys
from pathlib import Path

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge

# Find the golden model: next to this file, or in ../model.
HERE = Path(__file__).resolve().parent
for folder in (HERE, HERE.parent / "model"):
    if (folder / "present.py").exists():
        sys.path.insert(0, str(folder))
        break
from present import encrypt  # noqa: E402

GL = os.environ.get("GATES", "") == "yes"
N_RANDOM = int(os.environ.get("N_RANDOM", "200" if GL else "1000"))
SEED = int(os.environ.get("SEED", "2026"))
CLK_PERIOD_NS = int(os.environ.get("CLK_PERIOD_NS", "100"))

# Pin map (docs/spec.md).
LOAD_KEY, LOAD_PT, START, READ_NEXT = 0, 1, 2, 3   # uio_in bits (strobes)
BUSY, DONE = 4, 5                                  # uio_out bits (flags)
UIO_OE = 0b1111_0000                               # uio[7:4] outputs, uio[3:0] inputs
ROUND_CYCLES = 31                                  # busy cycles per encryption

# Official test vectors, PRESENT paper Appendix I: (plaintext, key, ciphertext).
OFFICIAL = [
    (0x0000000000000000, 0x00000000000000000000, 0x5579C1387B228445),
    (0x0000000000000000, 0xFFFFFFFFFFFFFFFFFFFF, 0xE72C46C0F5945049),
    (0xFFFFFFFFFFFFFFFF, 0x00000000000000000000, 0xA112FFC72F68417B),
    (0xFFFFFFFFFFFFFFFF, 0xFFFFFFFFFFFFFFFFFFFF, 0x3333DCD3213210D2),
]


def to_int(value):
    """Integer from a cocotb value (cocotb 2.x: to_unsigned; 1.x: int)."""
    return value.to_unsigned() if hasattr(value, "to_unsigned") else int(value)


def read(signal, name):
    """Read a signal as an integer, failing if any bit is X or Z."""
    value = signal.value
    assert value.is_resolvable, f"{name} is not a clean 0/1 value: {value}"
    return to_int(value)


class Present:
    """Drives tt_um_present through its pins, like the demo board would."""

    def __init__(self, dut):
        self.dut = dut
        self.uio = 0                # shadow copy of uio_in
        self.encryptions = 0        # busy periods completed, counted by the monitor
        self.last_busy_cycles = 0   # length of the last busy period

    # ------------------------------------------------------------ setup

    async def start(self):
        """Start the clock and the busy monitor, then reset the chip."""
        # Power pins exist only on the gate-level netlist. tb.v ties them,
        # but if the chip itself is the top level, drive them from here.
        for pin, level in (("VPWR", 1), ("VGND", 0)):
            if hasattr(self.dut, pin):
                getattr(self.dut, pin).value = level
        self.dut.ena.value = 1
        self.dut.ui_in.value = 0
        self.dut.uio_in.value = 0
        self.dut.rst_n.value = 0
        try:
            clock = Clock(self.dut.clk, CLK_PERIOD_NS, unit="ns")   # cocotb 2.x
        except TypeError:
            clock = Clock(self.dut.clk, CLK_PERIOD_NS, units="ns")  # cocotb 1.x
        started = clock.start()
        if inspect.iscoroutine(started):
            cocotb.start_soon(started)
        cocotb.start_soon(self._busy_monitor())
        await self.reset()

    async def reset(self):
        self.dut.rst_n.value = 0
        await self.cycles(5)
        self.dut.rst_n.value = 1
        await self.cycles(5)

    async def _busy_monitor(self):
        """Count how many clock cycles each busy period lasts."""
        run = 0
        while True:
            await FallingEdge(self.dut.clk)
            value = self.dut.uio_out.value
            busy = value.is_resolvable and (to_int(value) >> BUSY) & 1
            if busy:
                run += 1
            elif run:
                self.last_busy_cycles = run
                self.encryptions += 1
                run = 0

    # ------------------------------------------------------------ pins

    async def cycles(self, n):
        for _ in range(n):
            await FallingEdge(self.dut.clk)

    def busy(self):
        return (read(self.dut.uio_out, "uio_out") >> BUSY) & 1

    def done(self):
        return (read(self.dut.uio_out, "uio_out") >> DONE) & 1

    def uo(self):
        return read(self.dut.uo_out, "uo_out")

    def set_pins(self, bits, level):
        for bit in bits:
            if level:
                self.uio |= 1 << bit
            else:
                self.uio &= ~(1 << bit)
        self.dut.uio_in.value = self.uio

    async def strobe(self, *bits, high=4, low=4):
        """Raise one or more control pins for `high` cycles, then lower them."""
        self.set_pins(bits, 1)
        await self.cycles(high)
        self.set_pins(bits, 0)
        await self.cycles(low)

    # ------------------------------------------------------------ operations

    async def load(self, value, nbytes, bit):
        """Load a value one byte at a time, most significant byte first."""
        for i in reversed(range(nbytes)):
            self.dut.ui_in.value = (value >> (8 * i)) & 0xFF
            await self.strobe(bit)

    async def load_key(self, key):
        await self.load(key, 10, LOAD_KEY)

    async def load_pt(self, pt):
        await self.load(pt, 8, LOAD_PT)

    async def wait_done(self, timeout=200):
        for _ in range(timeout):
            if self.done():
                return
            await self.cycles(1)
        raise AssertionError("timeout: done never went high")

    async def read_ct(self):
        """Read the 8 ciphertext bytes, most significant first."""
        ct = self.uo()
        for _ in range(7):
            await self.strobe(READ_NEXT)
            ct = (ct << 8) | self.uo()
        return ct

    async def encrypt(self, pt, key, start_high=4):
        """Full use of the chip: load key, load plaintext, start, wait, read."""
        await self.load_key(key)
        await self.load_pt(pt)
        before = self.encryptions
        await self.strobe(START, high=start_high)
        await self.wait_done()
        ct = await self.read_ct()
        assert self.encryptions == before + 1, (
            f"expected exactly one encryption, saw {self.encryptions - before}")
        assert self.last_busy_cycles == ROUND_CYCLES, (
            f"busy lasted {self.last_busy_cycles} cycles, expected {ROUND_CYCLES}")
        return ct

    async def check(self, pt, key, label=""):
        want = encrypt(pt, key)
        got = await self.encrypt(pt, key)
        assert got == want, (
            f"{label} pt={pt:016X} key={key:020X}: got {got:016X}, want {want:016X}")


def log(dut, message):
    dut._log.info(("[gate level] " if GL else "[RTL] ") + message)


# ====================================================================== tests


@cocotb.test()
async def test_reset_state(dut):
    """After reset every output is a clean 0/1 value, with busy = done = 0.

    Matters most at gate level: the 144 data and key flip-flops have no reset
    (to save area), so they start unknown (X). This shows the X never reaches
    an output pin.
    """
    chip = Present(dut)
    await chip.start()
    assert read(dut.uio_oe, "uio_oe") == UIO_OE
    assert read(dut.uio_out, "uio_out") == 0
    assert read(dut.uo_out, "uo_out") == 0
    log(dut, "outputs defined after reset")


@cocotb.test()
async def test_official_vectors(dut):
    """The four official test vectors from the PRESENT paper."""
    chip = Present(dut)
    await chip.start()
    for pt, key, ct in OFFICIAL:
        assert encrypt(pt, key) == ct, "golden model disagrees with the paper"
        got = await chip.encrypt(pt, key)
        assert got == ct, f"pt={pt:016X} key={key:020X}: got {got:016X}, want {ct:016X}"
    log(dut, f"{len(OFFICIAL)} official vectors correct, {ROUND_CYCLES} cycles each")


@cocotb.test()
async def test_every_sbox_input(dut):
    """Plaintexts 0x000..0, 0x111..1, ..., 0xFFF..F with key 0.

    In round 1 every one of the 16 S-box instances sees every one of its
    16 possible inputs.
    """
    chip = Present(dut)
    await chip.start()
    for v in range(16):
        await chip.check(v * 0x1111111111111111, 0, label=f"nibble {v:X}")
    log(dut, "all 16 inputs reach all 16 S-boxes in round 1: correct")


@cocotb.test()
async def test_random_vectors(dut):
    """Random keys and plaintexts, back to back, against the golden model."""
    chip = Present(dut)
    await chip.start()
    rng = random.Random(SEED)
    for i in range(N_RANDOM):
        await chip.check(rng.getrandbits(64), rng.getrandbits(80), label=f"random #{i}")
    log(dut, f"{N_RANDOM} random encryptions correct (seed {SEED})")


@cocotb.test()
async def test_inputs_ignored_while_busy(dut):
    """load_key, load_pt and start strobes during an encryption change nothing."""
    chip = Present(dut)
    await chip.start()
    pt, key = 0x0123456789ABCDEF, 0x00112233445566778899
    await chip.load_key(key)
    await chip.load_pt(pt)
    before = chip.encryptions
    await chip.strobe(START)
    assert chip.busy(), "encryption did not start"
    dut.ui_in.value = 0xA5
    for bit in (LOAD_KEY, LOAD_PT, START):
        await chip.strobe(bit, high=3, low=3)
    assert chip.busy(), "test error: strobes did not all land while busy"
    await chip.wait_done()
    got = await chip.read_ct()
    assert got == encrypt(pt, key), f"got {got:016X}, want {encrypt(pt, key):016X}"
    assert chip.encryptions == before + 1
    assert chip.last_busy_cycles == ROUND_CYCLES
    log(dut, "strobes during busy ignored")


@cocotb.test()
async def test_read_before_done_ignored(dut):
    """read_next before any result is ignored, and does not disturb loaded data."""
    chip = Present(dut)
    await chip.start()
    pt, key = 0xFEDCBA9876543210, 0x0F1E2D3C4B5A69788796
    await chip.load_key(key)
    await chip.load_pt(pt)
    for _ in range(3):
        await chip.strobe(READ_NEXT)
        assert chip.uo() == 0 and not chip.done()
    await chip.strobe(START)
    await chip.wait_done()
    got = await chip.read_ct()
    assert got == encrypt(pt, key), f"got {got:016X}, want {encrypt(pt, key):016X}"
    log(dut, "read_next before done ignored")


@cocotb.test()
async def test_long_start_strobe(dut):
    """A start pin held high for 100 cycles encrypts exactly once."""
    chip = Present(dut)
    await chip.start()
    pt, key, ct = OFFICIAL[1]
    got = await chip.encrypt(pt, key, start_high=100)   # checks exactly one encryption
    assert got == ct
    log(dut, "start held 100 cycles: exactly one encryption")


@cocotb.test()
async def test_start_has_priority(dut):
    """start and load_key pressed together: start wins, the key is not shifted."""
    chip = Present(dut)
    await chip.start()
    pt, key = 0x1122334455667788, 0x99AABBCCDDEEFF001122
    await chip.load_key(key)
    await chip.load_pt(pt)
    dut.ui_in.value = 0x5A
    await chip.strobe(START, LOAD_KEY)
    await chip.wait_done()
    got = await chip.read_ct()
    assert got == encrypt(pt, key), f"got {got:016X}, want {encrypt(pt, key):016X}"
    log(dut, "start has priority over load_key")


@cocotb.test()
async def test_reset_mid_encryption(dut):
    """Reset during an encryption clears busy and done, and the chip recovers."""
    chip = Present(dut)
    await chip.start()
    await chip.load_key(0xFFFFFFFFFFFFFFFFFFFF)
    await chip.load_pt(0)
    await chip.strobe(START)
    assert chip.busy(), "encryption did not start"
    await chip.reset()
    assert not chip.busy() and not chip.done() and chip.uo() == 0
    pt, key, ct = OFFICIAL[2]
    assert await chip.encrypt(pt, key) == ct
    log(dut, "reset mid-encryption: cleared and recovered")


@cocotb.test()
async def test_load_clears_done(dut):
    """Loading new data after a result clears done and blanks the output."""
    chip = Present(dut)
    await chip.start()
    pt, key, ct = OFFICIAL[3]
    assert await chip.encrypt(pt, key) == ct
    assert chip.done()
    dut.ui_in.value = 0x42
    await chip.strobe(LOAD_PT)
    assert not chip.done() and chip.uo() == 0
    log(dut, "new load clears done")


@cocotb.test()
async def test_minimum_strobe_timing(dut):
    """The host timing limits in docs/spec.md, at their tightest.

    Every strobe is high for exactly 3 cycles and low for exactly 3, and the
    data byte is replaced by garbage at the very moment its strobe falls.
    The chip must still load the right bytes.
    """
    chip = Present(dut)
    await chip.start()
    rng = random.Random(SEED + 1)
    for n in range(5):
        pt, key = rng.getrandbits(64), rng.getrandbits(80)
        for value, nbytes, bit in ((key, 10, LOAD_KEY), (pt, 8, LOAD_PT)):
            for i in reversed(range(nbytes)):
                dut.ui_in.value = (value >> (8 * i)) & 0xFF
                chip.set_pins([bit], 1)
                await chip.cycles(3)
                chip.set_pins([bit], 0)
                dut.ui_in.value = rng.getrandbits(8)   # data changes as the strobe falls
                await chip.cycles(3)
        await chip.strobe(START, high=3, low=3)
        await chip.wait_done()
        got = await chip.read_ct()
        assert got == encrypt(pt, key), f"#{n}: got {got:016X}, want {encrypt(pt, key):016X}"
    log(dut, "minimum strobe timing (3 high / 3 low, data changes at fall): correct")
