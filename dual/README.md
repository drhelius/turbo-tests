# dual

SuperGrafx only. Both VDCs receive the same sync signals and feed IRQ1. The checks vary one controller while keeping the other as a reference. Record which status port was read before interpreting a pending interrupt.

Use A’s raster interrupt as the reference. Cycle 0 begins at the first fast CPU boundary after the request. The wait sweeps start at cycle 200 on row 100 or 232 and move one cycle per trial. [VRAM WAITS](../vram) explains how the ROM sums the stalls.

## 1. OWN REGISTERS

The routine alternates between the VDCs with a different VRAM address and selected register in each. After A writes its first word, B writes its own word and selects BXR.

After B selects BXR, switch back to A. Its next `ST1` and `ST2` must still write `$A333` through VWR at the next address. The ROM finishes each word before switching, so a shared low-byte latch could pass. [VDC ADDRESSES](../vpc/README.md#7-vdc-addresses) checks independent VRAM at the same address.

| # | Check | Expected |
|---|---|---|
| 1–3 | A word of A, a word of B, and the next word of A | `$A111`, `$B222`, `$A333` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_registers`](dual.asm#L109)

## 2. OWN INCREMENT

VDC B uses an address increment of 32 while VDC A keeps an increment of 1. Four writes to B must land 32 words apart, and the test reads the second and fourth. Two writes to A must then land at consecutive addresses.

If B's words are missing at offsets 32 and 96, its increment setting has no effect. If A's second word is missing at offset 1, the setting leaked from B or both chips share one increment.

| # | Check | Expected |
|---|---|---|
| 1–2 | Second and fourth words written in B, at offsets 32 and 96 | `$5501`, `$5503` |
| 3 | Second word in A at offset 1 while B still increments by 32 | `$4401` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_increment`](dual.asm#L137)

## 3. RASTER OF B

Both VDCs count the same dots. The routine synchronizes to a raster interrupt from A, then requests one from B one row later and, in another run, three rows later. The intervals must be exactly 455 and 1365 cycles.

On the first interrupt, only the status of B may show the raster flag. A constant offset in both times means the chips are out of phase. An error that grows with the interval means their line lengths differ.

| # | Check | Expected |
|---|---|---|
| 1 | From row 100 of A to row 101 of B | 455 |
| 2–3 | The status of A, and the one of B | `$00`, `$04` |
| 4 | From row 187 of A to row 190 of B | 1365 |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_raster`](dual.asm#L185)

## 4. BLANK OF B

The routine synchronizes to row 220 of VDC A, enables only the vertical blank interrupt of VDC B and times its arrival. With 224 rows in both chips, it must come 1919–1920 cycles after the reference.

The status of A must stay `$00`, and B must report `$20`. A time error means B's frame is not aligned with A's. A flag in A means the blank event was sent to the wrong chip.

| # | Check | Expected |
|---|---|---|
| 1 | Vertical blank of B, from row 220 of A | 1919–1920 |
| 2–3 | The status of A, and the one of B | `$00`, `$20` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_blank`](dual.asm#L207)

## 5. ONE STATUS

Both VDCs request a raster interrupt on the same row with CPU interrupts disabled. The routine reads the status of A, checks IRQ1 in `$1403`, reads the status of B and checks IRQ1 again.

IRQ1 must stay active until both chips have been acknowledged. If it clears after the first read, a single flag is standing in for two requests. If B's raster flag has disappeared, the read of A cleared both statuses.

| # | Check | Expected |
|---|---|---|
| 1 | The status of A | `$04` |
| 2 | IRQ1 (`$1403 & $02`). It is still there, because of B | `$02` |
| 3 | The status of B | `$04` |
| 4 | IRQ1 (`$1403 & $02`) | `$00` |
| 5 | Both statuses again, joined with OR | `$00` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_status`](dual.asm#L218)

## 6. TWO REQUESTS

Only one VDC requests a raster interrupt in each run, first A and then B. After the target row, the routine reads both status registers.

The raster flag must appear only in the chip that requested it. A flag in both means the event is copied to a shared status. Flags in the opposite chip mean the RCR or CR write went to the wrong VDC.

| # | Check | Expected |
|---|---|---|
| 1–2 | Interrupt of A: the status of A and of B | `$04`, `$00` |
| 3–4 | Interrupt of B: the status of A and of B | `$00`, `$04` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_requests`](dual.asm#L252)

## 7. SECOND ENTRY

Both VDCs request IRQ1 on the same row, and the handler counts its entries. The first handler reads only A on its first entry and B on its second, so the CPU must enter twice.

The other handler reads both statuses at once and must run only once. One entry in the first case means the second request was lost. Extra entries in the second case mean a status read did not release its request.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts, if the handler reads one status each time | `$02` |
| 2 | Interrupts, if the handler reads both | `$01` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_entry`](dual.asm#L279)

## 8. OTHER HEIGHT

B displays 200 rows with VCR raised to `$30` to prevent early restart. A keeps 224 rows. The test times B's vertical blank from row 196 and A's from row 220, so both intervals must be 1919–1920 cycles.

Each status must report `$20`. If B's interrupt arrives about 24 rows late, its blank follows the height of A. If A also uses 200 rows, its blank has passed by the time the test enables it at row 220. Expect NONE if synchronization succeeds.

| # | Check | Expected |
|---|---|---|
| 1–2 | Vertical blank of B from row 196, and its status | 1919–1920, `$20` |
| 3–4 | Vertical blank of A from row 220, and its status | 1919–1920, `$20` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_height`](dual.asm#L340)

## 9. WAITS OF B

With VDC B in VRAM mode 0, the test adds the CPU waits for eight starts in consecutive cycles. Each start makes a VRAM request with a high-byte write, then writes the low byte, which must wait for that request.

It measures VWR during a row and in vertical blank, and MARR during a row. The two VWR totals must match, while MARR must wait longer. Zero waits mean B's port ignores pending requests. A small error points to access slots or the time when the CPU resumes.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write and read in a row, total of 8 starts | 23, 33 |
| 3 | Write in the blank | 23 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_waits`](dual.asm#L387)

## 10. MODE 3 IN B

VDC B uses VRAM mode 3 while A stays in mode 0. For check 1, the sequence starts at cycle 200 on row 100. The dependent `ST1` starts at 238. During a row, the byte written after a pending VWR request in B must wait until the background fetch ends.

In vertical blank, the same sequence has frequent access slots, measured over 16 starts. VDC A must keep the short waits of mode 0. A short first result means B ignores its own mode. A long result in A means the mode or its access slots are shared.

| # | Check | Expected |
|---|---|---|
| 1 | A write to B in a row waits until the end of the background | 224–225 |
| 2 | Write to B in the blank, total of 16 starts | 152 |
| 3 | Write to A in a row, total of 8 starts | 23 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_mode3`](dual.asm#L398)

## 11. NO SHARED WAIT

The routine leaves a VWR request pending in one VDC in mode 3, then writes the VWR low byte of the other in mode 0. The second chip must add no wait, in either order. A last run confirms that B stays busy while A is free.

A nonzero wait means one chip's pending request stalls every VDC access. If B's busy flag is clear, the request finished too early and the zero wait in that direction proves little.

| # | Check | Expected |
|---|---|---|
| 1 | Wait of an access to B, with a request pending in A | 0 |
| 2 | Wait of an access to A, with a request pending in B | 0 |
| 3–4 | Bit 6 of the status of A and of B, with the request in B | `$00`, `$40` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_alone`](dual.asm#L415)

## 12. BURST IN B

Both VDCs use VRAM mode 3, but only VDC B starts the frame with background and sprites disabled. In the middle of row 100, the routine writes one word to each and reads the busy flags after a short delay.

A must still wait for its background fetch, while B has free slots and must have finished. If both are busy, B still follows display timing in burst mode. If both are clear, A's background is not blocking the request.

| # | Check | Expected |
|---|---|---|
| 1–2 | Bit 6 of the status of A and of B | `$40`, `$00` |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_burst`](dual.asm#L462)

## 13. TWO COPIES

Each VDC copies 128 words inside its own VRAM. Count from A’s row 223 raster interrupt. The ROM requests both copies during that row, B slightly after A, and times the completion interrupt. A alone, A with B and B with A must all finish at cycle 1245, because neither chip takes time from the other.

A later end with two copies means the transfers share bandwidth or run in sequence. The status checks also reveal a completion flag sent to the wrong VDC or raised with its interrupt disabled.

| # | Check | Expected |
|---|---|---|
| 1 | End of the copy of A alone | 1245 |
| 2–3 | End of the copy of A with both, and its status | 1245, `$10` |
| 4 | End of the copy of B with both | 1245 |
| 5–6 | The status of A, which has its interrupt disabled, and the one of B | `$00`, `$10` |
| 7–9 | Both interrupts enabled. First IRQ cycle, then the status of A and B | 1245, `$10`, `$10` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_copies`](dual.asm#L496)

## 14. OWN SPRITES

Only A is displayed. Put sprite 0 at (100, 100) on both VDCs. Each chip has just one sprite, so neither should report a collision. A hit here suggests shared collision state.

Add sprite 1 at the same position in B. Only B should report a hit, even though its picture is hidden. Add sprite 1 in A and both should report hits. Each pair of checks reads bit 0 of A’s status and then B’s.

| # | Check | Expected |
|---|---|---|
| 1–2 | One sprite in A and one in B, in the same place: the status of A and of B | `$00` each |
| 3–4 | One more in B, status of A and B | `$00`, `$01` |
| 5–6 | Add a second sprite to A too. Both original sprites must still be present | `$01` each |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_sprites`](dual.asm#L534)

## 15. HIDDEN VDCS

The earlier tests use priority `$11`, showing A alone. This test clears both priority registers to hide A as well. If the VPC stops a hidden VDC, even the synchronization to A can fail.

Compare B’s row 101 interrupt and row 100 write total with tests 3 and 9. Both already hid B. Check 3 compares A’s blank from row 220 with its visible result in test 8. Test 18 compares B’s collision timing with B visible and hidden.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of B | 455 |
| 2 | Writes to B, total of 8 starts | 23 |
| 3 | Vertical blank of A | 1919–1920 |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_hidden`](dual.asm#L594)

## 16. VPC NO WAIT

The routine starts a VWR request in both VDCs in mode 3 during a row, when neither can finish. It then reads two VPC registers, or reads and writes a priority or window register.

The VPC never makes the CPU wait, so each sequence must add zero cycles. A separate run repeats the two reads and confirms that both VDCs are still busy. A nonzero result means pending VRAM work is stalling the whole video register range.

| # | Check | Expected |
|---|---|---|
| 1 | Two reads of the VPC, extra cycles | 0 |
| 2 | A read and a write of the priority | 0 |
| 3 | A read and a write of a window | 0 |
| 4–5 | The same as 1 in another run, and then the busy flags of A and B. They have to be on, or the other checks prove nothing | `$40` each |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_vpc`](dual.asm#L619)

## 17. B FIRST

Both VDCs request a raster interrupt on the same row, but this routine reads the status of B first. IRQ1 must remain active because A has not been acknowledged, then clear after the read of A.

If test 5 passes and this one fails, the interrupt line probably depends on a fixed service order or only on B's status. If A's raster flag is missing, the read of B cleared both chips.

| # | Check | Expected |
|---|---|---|
| 1 | The status of B | `$04` |
| 2 | IRQ1 (`$1403 & $02`) | `$02` |
| 3 | The status of A | `$04` |
| 4 | IRQ1 (`$1403 & $02`) | `$00` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_b_first`](dual.asm#L667)

## 18. COLLISION OF B

Two one-pixel sprites overlap at x = 0 on row 100 in each VDC. The test times the collision interrupt of A with only A visible, then of B with only B visible, and finally of B with neither visible.

All three must arrive 588 cycles after the raster interrupt of row 99. A shift only in B means its dots are out of step with A. A missing last interrupt means collision detection depends on what the VPC displays.

| # | Check | Expected |
|---|---|---|
| 1–2 | Collision in A, with only A in the picture: cycle from the raster interrupt of row 99, and status | 588, `$01` |
| 3–4 | The same in B, with only B in the picture | 588, `$01` |
| 5 | In B, while the VPC hides both VDCs | 588 |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_collision`](dual.asm#L697)
