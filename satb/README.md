# satb

The ROM checks the 256-word sprite table indirectly. Two opaque pixels at (64, 32) collide with the list at `$4000`. The list at `$4100` is empty. Check [sprite collision](../sprites) first if both lists give the same result.

Unless specified, count fast cycles from the cycle in which the CPU takes the raster interrupt for row 223, the last visible row. Status bits are `$01` for collision, `$08` for SAT completion, `$10` for VRAM copy completion and `$40` for busy.

HSR/HDR pairs for the timing sweeps are `$0202/$031F` at 256 pixels, `$0303/$062B` at 352 and `$0B02/$053F` at 512.

## 1. MANUAL

The CPU writes DVSSR to load a list with two overlapping pixels, then writes it again to load an empty list. The first table must produce a sprite collision and the second must remove it.

If the first check fails, look at the transfer or collision detection. If only the second fails, the internal sprite table did not take the new list.

| # | Check | Expected |
|---|---|---|
| 1 | Load the pair at `$4000` | `$01` |
| 2 | Replace it with the empty table | `$00` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_manual`](satb.asm#L88)

## 2. DVSSR BYTES

Writing the high byte of DVSSR requests a transfer, while writing the low byte only changes the address. The test starts with the list at `$4004`, which contains only one pixel of the pair.

It then changes one byte at a time to select the pair at `$4000` and return to `$4004`. If the collision changes after a low-byte write, the emulator requests a transfer from the wrong byte. The next high-byte write must use the stored low byte.

| # | Check | Expected |
|---|---|---|
| 1 | Write only the low byte, `$00`. The address is now `$4000`, but the SAT should not reload | `$00` |
| 2 | Write the high byte, `$40` | `$01` |
| 3 | Write `$04` to the low byte. The current pair remains visible | `$01` |
| 4 | Write `$40` to the high byte again. The list at `$4004` loads again | `$00` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_bytes`](satb.asm#L98)

## 3. ONE SHOT

The test loads the colliding pair once, then clears sprite 0's Y position in VRAM. With automatic transfers disabled, the collision must remain after another vertical blank because the VDC still uses its internal copy.

A new DVSSR write must load the change and remove the collision. If it disappears in the second check, the emulator reads sprites directly from VRAM or repeats the transfer without a request.

| # | Check | Expected |
|---|---|---|
| 1 | Load the pair once | `$01` |
| 2 | Clear sprite 0's Y in VRAM and wait through another blank | `$01` |
| 3 | Request another transfer | `$00` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_once`](satb.asm#L120)

## 4. AUTOMATIC

With DCR bit 4 set, the VDC must copy the sprite list again in every vertical blank. The test loads the pair, clears sprite 0's Y position in VRAM and then restores it without writing DVSSR again.

The collision must disappear and return with the list changes. Each call to `frame_wait` waits for two blanks. A single skipped refresh can therefore escape detection if the next one succeeds.

| # | Check | Expected |
|---|---|---|
| 1 | Load the pair | `$01` |
| 2 | Clear sprite 0's Y | `$00` |
| 3 | Restore its Y | `$01` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_auto`](satb.asm#L134)

## 5. LAST ENTRY

This test checks that the transfer reaches the end of the 256-word list. Sprite 0 is alone at first. Adding sprite 63 at the same position must create a collision.

The test then sets horizontal flip in word 255, which moves sprite 63's only pixel away and removes the collision. If only the last check fails, the transfer may stop before the final word or the sprite may ignore horizontal flip.

| # | Check | Expected |
|---|---|---|
| 1 | Only sprite 0 is present | `$00` |
| 2 | Add sprite 63 at the same position | `$01` |
| 3 | Set horizontal flip in word 255. Its one pixel moves away | `$00` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_last`](satb.asm#L150)

## 6. INTERRUPT

The test loads the sprite table with DCR bit 0 clear and then set. The first transfer must leave the completion flag clear. The second must set status bit 3 and request IRQ1.

Reading the VDC status must clear both, and no new flag may appear in the next frame without another request. If the last check fails, look for a manual transfer that repeats.

| # | Check | Expected |
|---|---|---|
| 1 | Completion bit with interrupt disabled | `$00` |
| 2 | Enable the interrupt and transfer again. Read IRQ1 in `$1403` | `$02` |
| 3 | Read VDC status | `$08` |
| 4–5 | Read IRQ1 and VDC status after acknowledgment | `$00` each |
| 6 | Status one frame later without a new request | `$00` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_irq`](satb.asm#L174)

## 7. CPU ACCESS

The CPU writes `$ABCD` through VWR while the sprite table transfer is using VRAM. Status bit 6 must be clear before the write because the transfer itself is not a CPU request.

It must be set while the word waits and clear after the transfer releases VRAM. If the status is correct but `$6000` does not contain `$ABCD`, the pending write was lost.

| # | Check | Expected |
|---|---|---|
| 1 | Status during the transfer alone | `$00` |
| 2 | Status after submitting a VWR write | `$40` |
| 3 | Status after the CPU request has finished | `$00` |
| 4 | Read the word back at `$6000` | `$ABCD` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_cpu`](satb.asm#L199)

## 8. TIME 256

This test measures the completion interrupt of a manual and an automatic transfer at 256 pixels in mode 0. Both copy 256 words from the start of vertical blank and must finish about 4161 master clocks after its interrupt.

If both times are wrong by the same amount, check the start of blank, the word time and the horizontal sync delay. If only the automatic transfer is wrong, check how it starts.

| # | Check | Expected |
|---|---|---|
| 1 | Manual transfer, interrupt cycle | 1941–1942 |
| 2 | Status in the handler | `$08` |
| 3 | Automatic transfer, interrupt cycle | 1941–1942 |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_time`](satb.asm#L243)

## 9. TIME 352

This test repeats the manual transfer with a 352-pixel picture in mode 0. The 256 words still take four dots each, but the dots are shorter, so completion comes about 3116 master clocks after the vertical blank interrupt.

If TIME 256 passes and this result stays near its value, the emulator probably uses a fixed transfer time instead of the current dot clock.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupt cycle | 1586 |
| 2 | Status | `$08` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_352`](satb.asm#L267)

## 10. TIME 512

At 512 pixels each dot lasts two master clocks, so the mode 0 transfer finishes about 2054 clocks after the vertical blank interrupt. The test uses the same manual request as TIME 256.

If the 256-pixel and 352-pixel tests pass, a failure here points to timing specific to the fastest dot clock, including the start of blank and the shorter horizontal sync delay.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupt cycle | 1246–1247 |
| 2 | Status | `$08` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_512`](satb.asm#L272)

## 11. MODE 3

This test repeats the manual transfer at all three picture widths in MWR access mode 3. Each word takes eight dots instead of four, so the interval from the vertical blank interrupt nearly doubles to about 8320, 6230 and 4112 master clocks.

If the mode 0 tests pass and all three interrupts come far too early, the emulator probably ignores the access mode during sprite table transfers.

| # | Check | Expected |
|---|---|---|
| 1–2 | 256 pixels, completion request about 8320 master clocks after the vertical blank interrupt | 3328–3329, `$08` |
| 3–4 | 352 pixels, 6230 clocks | 2624, `$08` |
| 5–6 | 512 pixels, 4112 clocks | 1932–1933, `$08` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_mode`](satb.asm#L277)

## 12. REQUEST LIMIT

Each trial writes DVSSR near the start of vertical blank and checks whether the transfer finishes in that blank. A write that ends at cycle 545 is in time and one at 547 is late. The model places the limit 140 master clocks from horizontal sync on the first blank line.

The late request must remain pending and finish in the next frame. If it completes at once, the emulator accepts requests for too long. If it never completes, the emulator discarded it.

| # | Check | Expected |
|---|---|---|
| 1–2 | High byte ends at cycle 500 or 545. Check completion in this blank | `$08` each |
| 3 | High byte ends at 547 | `$00` |
| 4 | Check the same request one frame later | `$08` |
| 5 | New request at 600. Check this blank | `$00` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_request`](satb.asm#L293)

## 13. ADDRESS LIMIT

With automatic transfers enabled, each trial changes DVSSR from the pair at `$4000` to the empty list near the start of vertical blank. A write that ends at cycle 555 must select the empty list, but one at 557 must leave the old pair visible.

The model places the address limit 170 master clocks from that line’s horizontal sync, later than the request limit. If both limits are the same, the emulator probably takes the address when it accepts the request.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write ends at 500 or 555. The new address wins | `$00` each |
| 3–4 | Write ends at 557 or 600. The old pair still collides | `$01` each |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_address`](satb.asm#L319)

## 14. TABLE LIMIT

Each trial clears the Y position of sprite 0, 31 or 63 in VRAM just before an automatic transfer. A write that ends at cycle 547 gets the last CPU slot and removes the collision.

At 549 the CPU can submit the write, but its VRAM request waits until the whole table is copied, so the old sprite remains. The limit is the same for all three entries. If a late write changes only sprite 31 or 63, the emulator lets the CPU access VRAM between table words.

| # | Check | Expected |
|---|---|---|
| 1–2 | Sprite 0, write ends at 547 and 549 | `$00`, `$01` |
| 3–4 | Sprite 31, same two writes | `$00`, `$01` |
| 5–6 | Sprite 63, same two writes | `$00`, `$01` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_table`](satb.asm#L347)

## 15. TABLE FIRST

The test queues an automatic sprite table transfer and a one-word VRAM copy for the same vertical blank. The copy clears sprite 0's Y position in the list that the table transfer reads.

The first internal table must still have the colliding pair. After the VRAM copy clears the entry, a later automatic refresh removes the collision. The follow-up uses `frame_wait`, so it does not establish which of two blanks performed that refresh.

| # | Check | Expected |
|---|---|---|
| 1 | Collision in the first picture after the two transfers | `$01` |
| 2 | Low byte of sprite 0's Y in VRAM | `$00` |
| 3 | Collision after the next automatic refresh | `$00` |

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_order`](satb.asm#L363)

## 16. BOTH PENDING

The test queues a 16-word VRAM copy together with the automatic sprite table transfer. Two separate runs enable one completion interrupt at a time. The table must finish at the same cycle as TIME 256.

The copy can start at the table completion point. This already includes the four dots after the last word. If only the copy time is wrong, check that starting point and the order of the transfers. If the table is also late, the queued copy delayed it.

| # | Check | Expected |
|---|---|---|
| 1–2 | SAT completion cycle and status | 1941–1942, `$08` |
| 3–4 | VRAM completion cycle and status | 2032–2033, `$10` |

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_both`](satb.asm#L383)

## 17. PREEMPT COPY

In burst mode, a 256-word VRAM copy starts in row 223 and is still running when the automatic sprite table transfer begins. The table must interrupt the copy and finish first.

The copy must then resume with its remaining words. If the first status is `$10`, the copy finished before the table. If the second status is `$00`, the copy may have waited or restarted after the table instead of resuming.

| # | Check | Expected |
|---|---|---|
| 1 | First status read, after the table finishes | `$08` |
| 2 | Second read, late enough for a resumed copy but too early for a restarted one | `$10` |
| 3 | Last word of the resumed copy at `$60FF` | `$A5FF` |

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_preempt`](satb.asm#L406)

## 18. END ENABLE

DCR bits 0 and 1 enable the completion flags when a transfer ends, not when the program requests it. Each trial changes one bit about 20 cycles before or after a 32-word VRAM copy or a sprite table transfer finishes.

Enabling it before the end must set the flag, and disabling it before the end must prevent it. The late changes come about 20 cycles after completion, outside the four-dot interval in which the SAT flag can return.

The VRAM copy flag has no such interval. This check does not exercise reassertion. If the late cases fail, check whether the emulator keeps testing DCR too long after completion.

| # | Check | Expected |
|---|---|---|
| 1–2 | A VRAM copy of 32 words that ends at 726, enabled at 706 or 746 | `$10`, `$00` |
| 3–4 | The same copy, disabled at 706 or 746 | `$00`, `$10` |
| 5–6 | The table, which ends at 1941 or 1942, enabled at 1920 or 1960 | `$08`, `$00` |
| 7–8 | The table, disabled at 1920 or 1960 | `$00`, `$08` |

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [`test_end`](satb.asm#L480)
