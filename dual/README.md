# dual

The two VDCs of the SuperGrafx at the same time. They are two complete chips: each one has its own registers, status, interrupts, transfers and waits. They share the dots, the sync and the interrupt signal of the CPU. This ROM needs a SuperGrafx. Run [vpc](../vpc), [vram](../vram) and [raster](../raster) first. The documentation is in [Two display controllers](../docs/huc6202.md#2-two-display-controllers) and [Interrupts and waits](../docs/huc6202.md#8-interrupts-and-waits).

The times are CPU cycles from the raster interrupt of a row, as in [raster](../raster). The waits are totals of several starts, as in [vram](../vram).

**1 – OWN REGISTERS**: the program uses both VDCs in turns, with a different address in each one.

| # | Check | Expected |
|---|---|---|
| 1–3 | A word of A, a word of B, and the next word of A | `$A111`, `$B222`, `$A333` |

**2 – OWN INCREMENT**: the addresses go up by 32 in B and by 1 in A.

| # | Check | Expected |
|---|---|---|
| 1–2 | Second and fourth words written in B, at offsets 32 and 96 | `$5501`, `$5503` |
| 3 | Second word in A at offset 1 while B still increments by 32 | `$4401` |

**3 – RASTER OF B**: both VDCs count the same dots, so the raster interrupt of B comes in the same cycle as the one of A.

| # | Check | Expected |
|---|---|---|
| 1 | From the row 100 of A to the row 101 of B | 455 |
| 2–3 | The status of A, and the one of B | `$00`, `$04` |
| 4 | From the row 187 of A to the row 190 of B | 1365 |

**4 – BLANK OF B**

| # | Check | Expected |
|---|---|---|
| 1 | Vertical blank of B, from the row 220 of A | 1919–1920 |
| 2–3 | The status of A, and the one of B | `$00`, `$20` |

**5 – ONE STATUS**: both have a raster interrupt in the same row. A read of one status clears only the request of that VDC.

| # | Check | Expected |
|---|---|---|
| 1 | The status of A | `$04` |
| 2 | The request in `$1403`. It is still there, because of B | `$02` |
| 3 | The status of B | `$04` |
| 4 | The request in `$1403` | `$00` |
| 5 | Both statuses again, joined with OR | `$00` |

**6 – TWO REQUESTS**: only one of them has a raster interrupt.

| # | Check | Expected |
|---|---|---|
| 1–2 | Interrupt of A: the status of A and of B | `$04`, `$00` |
| 3–4 | Interrupt of B: the status of A and of B | `$00`, `$04` |

**7 – SECOND ENTRY**: both have a raster interrupt in the same row, and the CPU takes it.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts, if the handler reads one status each time | `$02` |
| 2 | Interrupts, if the handler reads both | `$01` |

**8 – OTHER HEIGHT**: B has a picture of 200 rows, and A of 224.

| # | Check | Expected |
|---|---|---|
| 1–2 | Vertical blank of B from the row 196, and its status | 1919–1920, `$20` |
| 3–4 | Vertical blank of A from the row 220, and its status | 1919–1920, `$20` |

**9 – WAITS OF B**: the accesses to the VRAM of B wait like the ones to the VRAM of A in a SuperGrafx.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write and read in a row, total of 8 starts | 23, 33 |
| 3 | Write in the blank | 23 |

**10 – MODE 3 IN B**: each VDC has its own mode of the VRAM. Here B has the mode 3, and A the mode 0.

| # | Check | Expected |
|---|---|---|
| 1 | A write to B in a row waits until the end of the background | 224–225 |
| 2 | Write to B in the blank, total of 16 starts | 152 |
| 3 | Write to A in a row, total of 8 starts | 23 |

**11 – NO SHARED WAIT**: while one VDC has a request that cannot finish, the CPU can use the other one.

| # | Check | Expected |
|---|---|---|
| 1 | Wait of an access to B, with a request pending in A | 0 |
| 2 | Wait of an access to A, with a request pending in B | 0 |
| 3–4 | Bit 6 of the status of A and of B, with the request in B | `$00`, `$40` |

**12 – BURST IN B**: both have the mode 3, and B has the background and the sprites disabled. In the middle of a row, a write to B finishes soon, and a write to A does not.

| # | Check | Expected |
|---|---|---|
| 1–2 | Bit 6 of the status of A and of B | `$40`, `$00` |

**13 – TWO COPIES**: a VRAM transfer of 128 words in each VDC. Together they last the same as one alone. The times go from the row 223.

| # | Check | Expected |
|---|---|---|
| 1 | End of the copy of A alone | 1245 |
| 2–3 | End of the copy of A with both, and its status | 1245, `$10` |
| 4 | End of the copy of B with both | 1245 |
| 5–6 | The status of A, which has its interrupt disabled, and the one of B | `$00`, `$10` |
| 7–9 | Both interrupts enabled. First IRQ cycle, then the status of A and B | 1245, `$10`, `$10` |

**14 – OWN SPRITES**: the sprite 0 only collides with sprites of its own VDC. The bit 0 of the status is the collision.

| # | Check | Expected |
|---|---|---|
| 1–2 | One sprite in A and one in B, in the same place: the status of A and of B | `$00` each |
| 3–4 | One more in B, status of A and B | `$00`, `$01` |
| 5–6 | Add a second sprite to A too. Both original sprites must still be present | `$01` each |

**15 – HIDDEN VDCS**: the VPC does not show any VDC, but they work as always.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of B | 455 |
| 2 | Writes to B, total of 8 starts | 23 |
| 3 | Vertical blank of A | 1919–1920 |

**16 – VPC NO WAIT**: the VPC [never makes the CPU wait](../docs/huc6202.md#2-two-display-controllers), also while both VDCs have a write that cannot finish until the end of the row.

| # | Check | Expected |
|---|---|---|
| 1 | Two reads of the VPC, extra cycles | 0 |
| 2 | A read and a write of the priority | 0 |
| 3 | A read and a write of a window | 0 |
| 4–5 | The same as 1 in another run, and then the busy flags of A and B. They have to be on, or the other checks prove nothing | `$40` each |

**17 – B FIRST**: the test 5 in the other order. The program reads the status of B, and the request stays because of A.

| # | Check | Expected |
|---|---|---|
| 1 | The status of B | `$04` |
| 2 | The request in `$1403` | `$02` |
| 3 | The status of A | `$04` |
| 4 | The request in `$1403` | `$00` |

**18 – COLLISION OF B**: two sprites touch at the left edge of the row 100. The interrupt comes in the same cycle in both VDCs, and it does not matter which one the VPC shows.

| # | Check | Expected |
|---|---|---|
| 1–2 | Collision in A, with only A in the picture: cycle from the raster interrupt of the row 99, and status | 588, `$01` |
| 3–4 | The same in B, with only B in the picture | 588, `$01` |
| 5 | In B, while the VPC hides both VDCs | 588 |
