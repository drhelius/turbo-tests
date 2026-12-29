# Registers

[Disc guide](README.md) · Group 1 · RAM records 1–5 (one-based)

Mask and status checks use the CD interface at `$1800`. Keep the subcode and ADPCM flags separate when tracing IRQ2.

## 1. MASK BITS

The routine writes seven patterns to `$1802` and masks each readback with `$7C`, so only bits 2 to 6 count. The five single-bit values expose a missing or swapped bit.

`$7C` and `$00` then set and clear all five together. A wrong value means the register does not store those enable bits as written, which can also break the IRQ2 checks in this group.

| # | Check | Expected |
|---|---|---|
| 1–7 | Write `$04`, `$08`, `$10`, `$20`, `$40`, `$7C` and `$00` | The same value |

[Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface) · [`registers_mask`](group-registers.asm#L19)

## 2. NO COPIES

The first two checks confirm that `$1800`, without its low 3 bits, and bits 2 to 6 of `$1802` are 0. The routine then reads 14 addresses in `$1810–$181F` and expects `$FF`.

A decoder that ignores address bit 4 repeats `$1800–$180F` here and returns register data. The test skips `$1818` and `$181A`, because a read of `$1808` or `$180A` has side effects.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$1800` without its low 3 bits, and the bits 2 to 6 of `$1802` | `$00` each |
| 3–16 | `$1810–$1817`, `$1819`, `$181B–$181F` | `$FF` each |

[Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface) · [`registers_copies`](group-registers.asm#L43)

## 3. SUBCODE FLAG

The drive pauses on an audio track, where subcode bytes arrive about every 974 cycles. The test waits for bit 4 of `$1803`, reads `$1803` again, and then reads `$1807`. Only the `$1807` read must clear the flag.

Sixteen pairs of `$1807` reads check that the byte stays until a new one arrives. In each pair, the first read is EXP and the second is GOT. The last checks require both the flag and bit 4 of `$1802` for IRQ2. If IRQ2 stays on after the `$1807` read, the request was latched separately from the flag.

| # | Check | Expected |
|---|---|---|
| 1–2 | Bit 4 of `$1803` when a byte comes, in two reads | `$10` each |
| 3 | The same bit after a read of `$1807` | `$00` |
| 4–19 | 16 times, two reads of `$1807` together. The first one is EXP and the second one is GOT | The first one |
| 20 | IRQ2 in `$1403` with the flag on and `$1802` at 0 | `$00` |
| 21 | With `$10` in `$1802` | `$01` |
| 22 | With `$1802` at 0 again | `$00` |
| 23 | With `$10` in `$1802`, after a read of `$1807` | `$00` |

[Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface) · [`registers_flag`](group-registers.asm#L99)

## 4. TWO REQUESTS

An ADPCM read at length 0 sets the end flag, and the test waits for a subcode byte with `$18` in `$1802`. It then removes the two causes in both orders. A read of `$1807` removes the subcode request, and a new length of 1 removes the end request.

The program reads `$1807` again before check 3 to discard any new subcode byte. IRQ2 must stay on after the first removal and go off after the second. If it drops too early, one acknowledge clears both sources. If it stays on, a source was not released.

| # | Check | Expected |
|---|---|---|
| 1 | Bits 3 and 4 of `$1803`, after a read with the length 0 | `$18` |
| 2–3 | IRQ2 after a read of `$1807`, and then after a new length for the ADPCM | `$01`, `$00` |
| 4–5 | IRQ2 after a new length, and then after a read of `$1807` | `$01`, `$00` |

[Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface) · [`registers_two`](group-registers.asm#L151)

## 5. DRIVE REQUESTS

The test sends `$DE` with mode 0 and stops with the first data byte on the bus. Bit 6 of `$1803` must be on and bit 5 off. After four acknowledged bytes, the bus must reach status with a request, and the two bits must swap.

In each phase the test enables the wrong bit in `$1802` first and then the right one. IRQ2 with the wrong bit means that the enables are ignored or swapped. If check 4 fails first, check the response length and phase transition.

| # | Check | Expected |
|---|---|---|
| 1 | Bits 5 and 6 of `$1803` with a data byte on the bus | `$40` |
| 2–3 | IRQ2 with `$20` and with `$40` in `$1802` | `$00`, `$01` |
| 4 | Signals of `$1800` after the four bytes | `$D8` |
| 5 | Bits 5 and 6 of `$1803` | `$20` |
| 6–7 | IRQ2 with `$40` and with `$20` in `$1802` | `$00`, `$01` |

[Command and data phases](https://github.com/drhelius/turbo-tests/wiki/CD-bus) · [`registers_drive`](group-registers.asm#L196)
