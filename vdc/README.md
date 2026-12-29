# vdc

Tests 1–10 and 13 run without raster synchronization. Tests 11, 12, 14 and 15 place accesses inside or outside display. Check these ports before interpreting [VRAM stalls](../vram), [copies](../dma) or [sprite results](../sprites).

Addresses count 16-bit words. MAWR selects the write address, MARR the read address and register 2 the shared data port (VWR on writes, VRR on reads).

## 1. WRITE AND READ

The program writes `$1234` and `$ABCD` in a row from `$2000` and reads them back through register 2. It then reads the second word again with its own MARR, and writes and reads `$AA55` at `$7EFF`.

Swapped bytes point to the low and high data ports. If `$ABCD` is wrong in sequence but right with its own address, look at the read increment.

| # | Check | Expected |
|---|---|---|
| 1–2 | Two consecutive words | `$1234`, `$ABCD` |
| 3 | The second word again, with its own address | `$ABCD` |
| 4 | A word in `$7EFF` | `$AA55` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_vram`](vdc.asm#L60)

## 2. INCREMENT

Bits 3 and 4 of the high byte of CR select how far both VRAM addresses move after each word. Every word from `$2000` holds `$5000` plus its offset, so a wrong read shows where it came from.

For each increment, the test reads three words in a row, then writes `$6001` and `$6002` and reads the place where the second one belongs. If only the fourth check of a group fails, reads use the right increment and writes do not.

| # | Check | Expected |
|---|---|---|
| 1–4 | Increment 1 | `$5000`, `$5001`, `$5002`, `$6002` |
| 5–8 | Increment 32 | `$5000`, `$5020`, `$5040`, `$6002` |
| 9–12 | Increment 64 | `$5000`, `$5040`, `$5080`, `$6002` |
| 13–16 | Increment 128 | `$5000`, `$5080`, `$5100`, `$6002` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_increment`](vdc.asm#L99)

## 3. LOW BYTE LATCH

The low byte waits in the VDC, and only a high byte writes a word. The program sends low `$11`, low `$22`, high `$77`, high `$66` and low `$33`.

The second word must reuse `$22`, because a write does not clear the waiting byte. `$6600` there means that the latch was cleared, and a changed third word means that the last low byte reached VRAM without a high byte.

| # | Check | Expected |
|---|---|---|
| 1 | First word: it has the last low byte | `$7722` |
| 2 | Second word: it has the same low byte | `$6622` |
| 3 | Third word: nothing has changed it | `$5002` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_latch`](vdc.asm#L108)

## 4. READ AHEAD

Set MARR to A (`$2004`), then overwrite A with `$EEEE` and A + 1 with `$DDDD`. The first buffered read still returns `$5004`. Its high-byte access fetches the new word at A + 1. Reload MARR to see `$EEEE` at A.

Seeing `$EEEE` on check 1 indicates that the first read used live VRAM or that a write replaced the prefetched word.

| # | Check | Expected |
|---|---|---|
| 1 | The word before the write | `$5004` |
| 2–3 | The next ones: one is new, because it was read later | `$DDDD`, `$5006` |
| 4 | The first word with a new MARR | `$EEEE` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_ahead`](vdc.asm#L124)

## 5. READ LOW BYTE

Only a read of the high byte moves to the next word. The program reads the low byte three times at `$2007`, then the high byte three times, and finally a complete word.

`$09` in the first check means that low byte reads also advance. If the first two checks pass and the last word is not `$500A`, count the steps made by the high byte reads.

| # | Check | Expected |
|---|---|---|
| 1 | The low byte, the third time | `$07` |
| 2 | Its high byte | `$50` |
| 3 | The word after two more reads of the high byte | `$500A` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_low`](vdc.asm#L141)

## 6. OTHER REGISTER

The data ports return the read buffer with any register selected, but the buffer advances only with register 2. The program reads `$5009` twice with BXR selected and once with CR selected, then twice with register 2.

If check 2 reads `$500A`, a read with BXR selected advanced the buffer. If the first three pass but check 4 reads `$500A`, check the advance with CR selected. A different value in the first check suggests that the port depends on the selection.

| # | Check | Expected |
|---|---|---|
| 1–3 | Two reads with BXR selected, and one with CR | `$5009` each |
| 4–5 | Two reads with the register 2 selected | `$5009`, `$500A` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_other`](vdc.asm#L156)

## 7. TWO ADDRESSES

MAWR and MARR advance separately, so a program can mix reads and writes. This routine reads from `$2010` and writes `$4401` and `$4402` from `$2020` between those reads.

A shared address makes the second or third read leave the `$5010` sequence. The last three checks confirm the two writes and the unchanged word after them.

| # | Check | Expected |
|---|---|---|
| 1–3 | Reads with writes to another place between them | `$5010`, `$5011`, `$5012` |
| 4–5 | The words of the writes | `$4401`, `$4402` |
| 6 | The word after them | `$5022` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_addresses`](vdc.asm#L170)

## 8. ONE BYTE

Each byte of MAWR keeps its value when the program writes only the other one. Starting from `$2110`, a new low byte must select `$2120`, and a new high byte must select `$2010`.

The test writes one word at each address and reads it back with a complete MARR. The original `$5120` or `$5010` means that the word went to another address, usually because the untouched half was cleared or the single byte was ignored.

| # | Check | Expected |
|---|---|---|
| 1 | A new low byte | `$8899` |
| 2 | A new high byte | `$8798` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_byte`](vdc.asm#L189)

## 9. REGISTER INDEX

Bits 5 to 7 of the register number do not matter. The program sets MARR to `$2003`, selects BXR and writes `$E2` to the index, which must select register 2.

The first read returns `$5003` in either case, because the buffer is visible with any register. The second read is the useful one. `$5003` again means that the index write was ignored or selected a register other than 2.

| # | Check | Expected |
|---|---|---|
| 1–2 | Select BXR, then write `$E2` to the index. Only the second read changes if the index write is ignored | `$5003`, `$5004` |

[HuC6270 register reference](https://github.com/drhelius/turbo-tests/wiki/VDC-registers) · [`test_index`](vdc.asm#L210)

## 10. STATUS CLEAR

A read of the status clears its flags. With the vertical blank interrupt enabled in CR and masked in the CPU, the program waits a little more than one frame and reads the status twice.

It then waits again and reads `$0001`, `$0002` and `$0003` before the status. `$20` in the second check means that the status read did not clear the flag. `$00` in the third means that one of the other reads did.

| # | Check | Expected |
|---|---|---|
| 1–2 | The status after a vertical blank, and again | `$20`, `$00` |
| 3 | After reads of the other three addresses, which do not clear it | `$20` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_status`](vdc.asm#L226)

## 11. BLANK ENABLE

An event whose interrupt is disabled in CR does not set its flag, and the program cannot recover it later. The first check leaves vertical blank disabled for a complete frame.

The other two clear the status, enable the interrupt in row 240 or row 220, and read it about eight lines later. `$20` in the second check means that enabling the interrupt inside the blank created an event. `$00` in the third means that a normal one was lost.

| # | Check | Expected |
|---|---|---|
| 1 | The status after a vertical blank with the interrupt disabled | `$00` |
| 2 | Interrupt enabled in row 240, after the start of the vertical blank | `$00` |
| 3 | Interrupt enabled in row 220, before it | `$20` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_blank`](vdc.asm#L244)

## 12. BUSY FLAG

Bit 6 of the status is 1 while a CPU access to VRAM waits. In VRAM mode 3, a write in the middle of row 100 must wait until the end of the row. The program reads the bit before the write, just after it, after another 100-cycle delay and more than one line later.

`$00` in the second check means that the write finished during the display. If only the third is `$00`, the write ended too soon or the previous status read cleared the bit.

| # | Check | Expected |
|---|---|---|
| 1 | Before the write | `$00` |
| 2–3 | Just after the write and again after saving the result and waiting 100 cycles. The first read does not clear it | `$40` each |
| 4 | In the next row | `$00` |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_busy`](vdc.asm#L269)

## 13. MARR LOW

Only the write of the high byte of MARR reads a word. After loading the buffer from `$2010`, the program writes only the low byte `$30`.

The next read must return the buffered `$5010`, and the following ones continue from `$2030`. `$5030` in the first check means that the low byte started a fetch. `$5011` in the second means that it did not change the address.

| # | Check | Expected |
|---|---|---|
| 1 | MARR at offset `$10`, then only a new low byte `$30`. The first word is still the old one | `$5010` |
| 2–3 | The next two words come from the new address | `$5030`, `$5031` |
| 4 | A complete new address | `$5040` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_marr`](vdc.asm#L306)

## 14. TWO FLAGS

The raster event of row 224 and the vertical blank both occur before the program reads the status. The read must return both flags and clear them together, along with the request in `$1403`.

If one flag is missing, test that event alone. If both work alone, the second event is replacing the first instead of joining it. The last check repeats the sequence with the vertical blank disabled and must show only the raster flag.

| # | Check | Expected |
|---|---|---|
| 1 | The request in `$1403` | `$02` |
| 2 | The status. If bit 2 is missing, look at the raster interrupt of row 224, with [raster](../raster). If the bit 5 is missing, look at the vertical blank. If each one works alone, the status has to join them | `$24` |
| 3–4 | The status and the request after that read | `$00` each |
| 5 | The status, with the vertical blank interrupt disabled | `$04` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_flags`](vdc.asm#L320)

## 15. PENDING ADDRESS

A waiting write keeps the address that it had when the program issued it. In VRAM mode 3, the program writes `$1234` to `$2000` during row 100, then sets MAWR to `$2008` and writes `$5678`.

The first check confirms that the first write was still waiting. If it passes and `$2000` still holds `$5000`, the word was lost or used the new MAWR. The neighboring words must stay unchanged.

| # | Check | Expected |
|---|---|---|
| 1 | The busy flag just after the first write. It has to be on, or the other checks prove nothing | `$40` |
| 2 | The first word, in its address | `$1234` |
| 3 | The word after it has not changed | `$5001` |
| 4 | The second word, in the new address | `$5678` |
| 5 | The word after it | `$5009` |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_pending`](vdc.asm#L359)
