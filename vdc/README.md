# vdc

The ports of the HuC6270: how the CPU writes and reads the VRAM, the read buffer and the status. Tests 1–10 do not need raster synchronization. Tests 11, 12, 14 and 15 use it to place accesses inside or outside the display. If something fails here, fix it before [vram](../vram), [dma](../dma) or [sprites](../sprites). The documentation is in [The registers](../docs/huc6270.md#3-the-registers).

The names of the registers are MAWR (0, write address), MARR (1, read address), VWR and VRR (2, data) and CR (5, control).

**1 – WRITE AND READ**

| # | Check | Expected |
|---|---|---|
| 1–2 | Two consecutive words | `$1234`, `$ABCD` |
| 3 | The second word again, with its own address | `$ABCD` |
| 4 | A word in `$7EFF` | `$AA55` |

**2 – INCREMENT**: the bits 3 and 4 of the high byte of CR select how much the addresses go up. Each word of the area has its position, from `$5000`. There are four checks for each increment: three words read in a row, and the second of two words written in a row.

| # | Check | Expected |
|---|---|---|
| 1–4 | Increment 1 | `$5000`, `$5001`, `$5002`, `$6002` |
| 5–8 | Increment 32 | `$5000`, `$5020`, `$5040`, `$6002` |
| 9–12 | Increment 64 | `$5000`, `$5040`, `$5080`, `$6002` |
| 13–16 | Increment 128 | `$5000`, `$5080`, `$5100`, `$6002` |

**3 – LOW BYTE LATCH**: the low byte waits in the VDC, and only the high byte writes a word. The writes are low `$11`, low `$22`, high `$77`, high `$66` and low `$33`.

| # | Check | Expected |
|---|---|---|
| 1 | First word: it has the last low byte | `$7722` |
| 2 | Second word: it has the same low byte | `$6622` |
| 3 | Third word: nothing has changed it | `$5002` |

**4 – READ AHEAD**: a write to the high byte of MARR reads the word at once, and it waits in the read buffer. A later write to the same address does not change the buffer.

| # | Check | Expected |
|---|---|---|
| 1 | The word before the write | `$5004` |
| 2–3 | The next ones: one is new, because it was read later | `$DDDD`, `$5006` |
| 4 | The first word with a new MARR | `$EEEE` |

**5 – READ LOW BYTE**: only the read of the high byte goes to the next word.

| # | Check | Expected |
|---|---|---|
| 1 | The low byte, the third time | `$07` |
| 2 | Its high byte | `$50` |
| 3 | The word after two more reads of the high byte | `$500A` |

**6 – OTHER REGISTER**: the ports give the read buffer with any register selected, but it goes to the next word only with the register 2.

| # | Check | Expected |
|---|---|---|
| 1–3 | Two reads with BXR selected, and one with CR | `$5009` each |
| 4–5 | Two reads with the register 2 selected | `$5009`, `$500A` |

**7 – TWO ADDRESSES**: the writes and the reads have their own address, so a program can mix them.

| # | Check | Expected |
|---|---|---|
| 1–3 | Reads with writes to another place between them | `$5010`, `$5011`, `$5012` |
| 4–5 | The words of the writes | `$4401`, `$4402` |
| 6 | The word after them | `$5022` |

**8 – ONE BYTE**: a byte of MAWR keeps its value when the program writes only the other one.

| # | Check | Expected |
|---|---|---|
| 1 | A new low byte | `$8899` |
| 2 | A new high byte | `$8798` |

**9 – REGISTER INDEX**: the bits 5 to 7 of the register number do not matter.

| # | Check | Expected |
|---|---|---|
| 1–2 | Select BXR, then write `$E2` to the index. Only the second read changes if the index write is ignored | `$5003`, `$5004` |

**10 – STATUS CLEAR**: a read of the status clears its flags.

| # | Check | Expected |
|---|---|---|
| 1–2 | The status after a vertical blank, and again | `$20`, `$00` |
| 3 | After reads of the other three addresses, which do not clear it | `$20` |

**11 – BLANK ENABLE**: an event whose interrupt is disabled in CR does not set its flag, and the program cannot recover it later.

| # | Check | Expected |
|---|---|---|
| 1 | The status after a vertical blank with the interrupt disabled | `$00` |
| 2 | Interrupt enabled in the row 240, after the start of the vertical blank | `$00` |
| 3 | Interrupt enabled in the row 220, before it | `$20` |

**12 – BUSY FLAG**: the bit 6 of the status is 1 while an access of the CPU to the VRAM waits. In the mode 3 of the VRAM, a write in the middle of a row waits until its end.

| # | Check | Expected |
|---|---|---|
| 1 | Before the write | `$00` |
| 2–3 | Just after the write and again after saving the result and waiting 100 cycles. The first read does not clear it | `$40` each |
| 4 | In the next row | `$00` |

**13 – MARR LOW**: only the write of the high byte of MARR [reads a word](../docs/huc6270.md#23-reading-from-the-vram). The low byte changes the address for the next read, but the word that is already in the read buffer stays.

| # | Check | Expected |
|---|---|---|
| 1 | MARR at offset `$10`, then only a new low byte `$30`. The first word is still the old one | `$5010` |
| 2–3 | The next two words come from the new address | `$5030`, `$5031` |
| 4 | A complete new address | `$5040` |

**14 – TWO FLAGS**: the raster interrupt of the row 224 and the vertical blank come before the program reads the [status](../docs/huc6270.md#24-the-status). Both flags have to be there, and one read clears them.

| # | Check | Expected |
|---|---|---|
| 1 | The request in `$1403` | `$02` |
| 2 | The status. If the bit 2 is missing, look at the raster interrupt of the row 224, with [raster](../raster). If the bit 5 is missing, look at the vertical blank. If each one works alone, the status has to join them | `$24` |
| 3–4 | The status and the request after that read | `$00` each |
| 5 | The status, with the vertical blank interrupt disabled | `$04` |

**15 – PENDING ADDRESS**: in the mode 3 of the VRAM, a write in a row waits until its end. The program writes a new MAWR just after it. The CPU has to [wait](../docs/huc6270.md#94-how-long-the-cpu-waits), so the first word still goes to its own address.

| # | Check | Expected |
|---|---|---|
| 1 | The busy flag just after the first write. It has to be on, or the other checks prove nothing | `$40` |
| 2 | The first word, in its address | `$1234` |
| 3 | The word after it has not changed | `$5001` |
| 4 | The second word, in the new address | `$5678` |
| 5 | The word after it | `$5009` |
