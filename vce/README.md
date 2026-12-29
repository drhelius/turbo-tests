# vce

Tests 1–6 and 15 compare the nine driven color bits without raster synchronization. Tests 7–14 and 16 use VDC interrupts to observe VCE timing. For a SYNC failure, start with [raster](../raster).

The [shared video setup](../shared/video.asm#L12) uses MWR `$0010`, VSR `$1702`, VDR `$00DF`, VCR `$000C`, dot clock 0 and a 262-line frame.

Unless a case changes them, HSR and HDR are `$0202` and `$031F`. Count fast cycles from the first CPU boundary after the indicated raster request, one to three master clocks later.

At 352 pixels the ROM uses DCC 1 with HSR/HDR `$0303/$062B`. At 512 pixels it uses `$0B02/$053F` with DCC 2 unless specified otherwise.

## 1. COLORS

The program writes four colors in a row from entry `$1C0`, selects that entry again and reads them back. A color has 9 bits, and the tests of this ROM ignore the other 7.

A result such as `$0011` instead of `$0111` means that bit 8 was lost. Correct colors in the wrong order point to the address or its increment instead of the stored data.

| # | Check | Expected |
|---|---|---|
| 1–4 | `$111`, `$022`, `$133` and `$044` | `$0111`, `$0022`, `$0133`, `$0044` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_colors`](vce.asm#L63)

## 2. NEXT COLOR

An access to the high byte moves to the next color, and an access to the low byte does not. The program repeats low byte reads, then uses high byte reads to skip entries.

It also writes low bytes `$55` and `$66`, followed by high bytes `$00` and `$01`. `$33` in the first check means that low reads advance. `$0166` in the fourth means that the first high byte write did not advance.

| # | Check | Expected |
|---|---|---|
| 1 | The low byte, the third time | `$11` |
| 2 | The low byte after one read of the high byte | `$22` |
| 3 | The color after two more reads of the high byte | `$0044` |
| 4–6 | Write low bytes `$55`, `$66`, then high bytes `$00`, `$01`. Read three colors | `$0066`, `$0122`, `$0133` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_next`](vce.asm#L72)

## 3. LAST COLOR

The palette address wraps from `$1FF` to `$000`. The program writes three colors from `$1FF`, then reads them in the same sequence.

It also selects `$000` directly, because writes and reads could agree while both use a wrong address beyond the palette. If only the last two checks fail, the sequence did not wrap to the real entries `$000` and `$001`.

| # | Check | Expected |
|---|---|---|
| 1–3 | Read three colors starting at `$1FF` | `$0077`, `$012A`, `$0088` |
| 4–5 | Select `$000` explicitly and read the two colors that wrapped | `$012A`, `$0088` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_wrap`](vce.asm#L99)

## 4. ADDRESS BYTES

A program can write only one byte of the palette address, even between the two bytes of a color. The first three checks change the low byte and stay in the bank at `$100`.

The last one starts in the low bank and writes `$FF` to the high byte, where only bit 0 counts. `$0055` in that check means that the VCE read entry `$0C0` instead of `$1C0`.

| # | Check | Expected |
|---|---|---|
| 1 | Only the low byte, to the entry `$1C2` | `$0133` |
| 2 | The low byte of the entry `$1C1` | `$22` |
| 3 | A new address before the high byte of that color is read | `$0044` |
| 4 | Write address high byte `$FF` to switch from `$0C0` to `$1C0`. A result of `$0055` means the low bank was read | `$0111` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_address`](vce.asm#L114)

## 5. HALF A COLOR

Each byte of a color changes when it is written, without the other one. The program writes only the low byte of `$111`, then only the high byte of `$022`, and selects each entry again before reading it.

`$0111` in the first check means that the VCE waited for a high byte. `$0199` in the second means that the high byte write also stored the low byte left from the first case.

| # | Check | Expected |
|---|---|---|
| 1 | The color `$111` after a write of its low byte | `$0199` |
| 2 | The color `$022` after a write of its high byte | `$0122` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_half`](vce.asm#L136)

## 6. BLOCK COPY

`TIA` writes the complete palette through `$0404` and `$0405`, and `TAI` reads its 1024 bytes back to RAM. All 512 entries hold different colors, so a shifted or repeated entry cannot match.

The result joins every byte difference and ignores the unused bits. A nonzero value shows which bits differed but not where. If the earlier tests pass, check the alternating address and the length of the transfers.

| # | Check | Expected |
|---|---|---|
| 1 | OR of all byte differences, ignoring the unused high bits. Each of the 512 entries holds a distinct color | `$00` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_block`](vce.asm#L150)

## 7. LINE LENGTH

A line has 455 CPU cycles with any dot clock. The test measures from the raster interrupt of row 100 to the one of row 101 at 256, 352 and 512 pixels, then with dot clock value 3.

In the last mode the dots move a little from one line to the next, and the interrupt moves with them. An error in only one mode points to its dot divider or to the way the VDC restarts in each line.

| # | Check | Expected |
|---|---|---|
| 1–3 | Dot clock 0 with 256 pixels, 1 with 352 pixels and 2 with 512 pixels | 455 each |
| 4 | Dot clock 3. The dots move a little from one line to the next one | 454–456 |

[Clocks, dots and access edges](https://github.com/drhelius/turbo-tests/wiki/Clocks) · [`test_line`](vce.asm#L222)

## 8. 262 AND 263

Bit 2 of the control register selects a frame of 262 or 263 lines. The test keeps the bit constant and measures from the raster interrupt of row 220 to the one of row 10 in the next frame.

The two results must differ by one 455-cycle line. If both are equal, the VCE ignores the bit. An error of a few cycles comes from the raster or line timing instead of the number of lines.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 2 = 0, 52 lines | 23660 |
| 2 | Bit 2 = 1, 53 lines | 24115 |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [`test_frame`](vce.asm#L268)

## 9. 264 LINES

The VCE looks at bit 2 near the end of the frame. If it is 1, it looks again one line later, and a 0 then gives 264 lines. The program changes the bit 300 cycles after the raster interrupt of row 230, between both looks.

`24115` in the first check means that the second look is missing. The next frame must return to 262 lines, and a change from 0 to 1 must arrive too late to add one.

| # | Check | Expected |
|---|---|---|
| 1 | From 1 to 0, 264 lines | 24570 |
| 2 | The frame after it has 262 again | 23660 |
| 3 | From 0 to 1, the first look has already decided 262 | 23660 |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [`test_264`](vce.asm#L275)

## 10. NEVER 265

There is no third look at bit 2, so a frame cannot reach 265 lines this way. The program clears the bit between the two looks, 300 cycles after the raster interrupt of row 230, and sets it again at cycle 700 or 1100.

Both frames must have 264 lines. `25025` means that the VCE accepted the later 1 and added another line.

| # | Check | Expected |
|---|---|---|
| 1–2 | Clear bit 2 at cycle 300 and set it again at 700 or 1100 | 24570 each |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [`test_265`](vce.asm#L290)

## 11. FRAME DEADLINE

A write must reach the VCE before its look at bit 2 to affect the frame. The last write in time ends 54 or 55 cycles after the raster interrupt of row 230 or 231, depending on the power-on alignment.

The test uses cycles 53 and 57 around each limit. If a late write gives the result of the early one, the look comes too late. The opposite error means that it comes too soon.

| # | Check | Expected |
|---|---|---|
| 1–2 | From 1 to 0 in the cycles 53 and 57, for the first look, 262 or 264 lines | 23660, 24570 |
| 3–4 | From 1 to 0 in the cycles 508 and 512, for the second look, 264 or 263 lines | 24570, 24115 |
| 5–6 | From 0 to 1 in the cycles 53 and 57, for the first look, 263 or 262 lines | 24115, 23660 |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [`test_deadline`](vce.asm#L296)

## 12. SAME CLOCK

End the control writes at cycles 230 and 278 from the raster interrupt for row 100. Measure the request for row 101. Tests 12–14 all use this 48-cycle interval. Here both writes keep dot clock 0, so CoreGrafx timing should stay unchanged.

On SuperGrafx a write can restart the counter early. The ROM accepts 454–456 cycles. This is the comparison range, not a claim that the restart delays a dot. A larger change means that the write disturbed more than the current dot.

| # | Check | Expected |
|---|---|---|
| 1 | PC Engine / SuperGrafx. A SuperGrafx control write can restart the dot counter | 455 / 454–456 |

[Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) · [`test_same`](vce.asm#L327)

## 13. FASTER DOTS

Checks 1–3 start with the 256-pixel setup. Check 4 starts at 352 pixels. The VDC counts dots, so a faster clock brings the raster interrupt forward. The 48 cycles between the writes are 144 clocks, which hold 36 dots of 4 clocks, 48 of 3 or 72 of 2.

The extra dots shorten the rest of the row at the original speed. A result near 455 means that the VDC kept its old rate or used a fixed line position. If only one case fails, check that divider.

| # | Check | Expected |
|---|---|---|
| 1 | From the clock 0 to the clock 1, 12 dots more, 16 cycles sooner | 438–440 |
| 2–3 | From the clock 0 to the clocks 2 and 3, 36 dots more, 48 cycles sooner | 406–408 each |
| 4 | From the clock 1 to the clock 2, 24 dots more, 24 cycles sooner | 430–432 |

[Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) · [`test_faster`](vce.asm#L338)

## 14. SLOWER DOTS

A slower clock during the same 48 cycles delays the raster interrupt, because the VDC counts fewer dots. The display starts at 512 pixels and changes briefly to dot clock 0 or 1.

It loses 36 or 24 dots, and must count them later at 2 clocks each. If test 13 passes and this one fails, check how the slower clock starts and how the VCE returns to the original one.

| # | Check | Expected |
|---|---|---|
| 1 | From the clock 2 to the clock 0, 36 dots less, 24 cycles later | 478–480 |
| 2 | From the clock 2 to the clock 1, 24 dots less, 16 cycles later | 470–472 |

[Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) · [`test_slower`](vce.asm#L350)

## 15. SPLIT COLOR

Each byte of a color goes to the address of its own moment. The program writes low byte `$AA` to entry `$1C0`, changes the address to `$1C1` and writes high byte `$01`.

The two halves must land in different entries. If `$1C0` keeps `$0111` and `$1C1` becomes `$01AA`, the VCE held the low byte and stored the complete color with the high byte.

| # | Check | Expected |
|---|---|---|
| 1 | The next color. The address went up after the high byte | `$0133` |
| 2 | The entry `$1C0` has the new low byte | `$01AA` |
| 3 | The entry `$1C1` has the new high byte | `$0122` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_split`](vce.asm#L359)

## 16. SAME WRITES

The program ends its first control write at cycle 226, then repeats the same value every 14 cycles for a total of two, five or eight writes. On CoreGrafx, these writes leave raster timing unchanged. In a SuperGrafx, a write in the middle of a dot starts a new one.

The writes are 10 dots and a half apart, so after the first ones each write brings the raster interrupt half a dot closer. A SuperGrafx result of 0 in the last two checks means that equal writes were ignored.

| # | Check | Expected |
|---|---|---|
| 1 | Two writes, cycle of the interrupt in the next row | 455 / 454–455 |
| 2 | Five writes, how many cycles earlier than with two | 0 / 2 |
| 3 | Eight writes, how many cycles earlier than with two | 0 / 4 |

[Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) · [`test_writes`](vce.asm#L419)
