# satb

The HuC6270 copies 256 words from VRAM into the internal sprite table (SAT). The tests observe that table through a collision between two single pixels at (64, 32). The list at `$4000` makes contact. The list at `$4100` is empty. See [the SAT transfer](../docs/huc6270.md#102-the-sat-transfer) and [priority over VRAM DMA](../docs/huc6270.md#106-both-at-the-same-time).

Times count fast CPU cycles from the raster interrupt for row 223, the last visible row. A range covers the possible power-on positions of the CPU relative to the dots. Status bits are `$01` for collision, `$08` for SAT completion, `$10` for VRAM copy completion and `$40` for BSY.

**1 – MANUAL** loads two different tables by writing DVSSR.

| # | Check | Expected |
|---|---|---|
| 1 | Load the pair at `$4000` | `$01` |
| 2 | Replace it with the empty table | `$00` |

**2 – DVSSR BYTES** checks which byte requests the transfer. First load the list at `$4004`. It starts with sprite 1 of the pair, so there is no collision.

| # | Check | Expected |
|---|---|---|
| 1 | Write only the low byte, `$00`. The address is now `$4000`, but the SAT should not reload | `$00` |
| 2 | Write the high byte, `$40` | `$01` |
| 3 | Write `$04` to the low byte. The current pair remains visible | `$01` |
| 4 | Write `$40` to the high byte again. The list at `$4004` loads again | `$00` |

**3 – ONE SHOT** checks that the internal table survives a change in VRAM.

| # | Check | Expected |
|---|---|---|
| 1 | Load the pair once | `$01` |
| 2 | Clear sprite 0's Y in VRAM and wait through another blank | `$01` |
| 3 | Request another transfer | `$00` |

**4 – AUTOMATIC** sets DCR bit 4. Each blank should refresh the SAT without another write to DVSSR.

| # | Check | Expected |
|---|---|---|
| 1 | Load the pair | `$01` |
| 2 | Clear sprite 0's Y | `$00` |
| 3 | Restore its Y | `$01` |

**5 – LAST ENTRY** checks the last sprite and the last word of the list.

| # | Check | Expected |
|---|---|---|
| 1 | Only sprite 0 is present | `$00` |
| 2 | Add sprite 63 at the same position | `$01` |
| 3 | Set horizontal flip in word 255. Its one pixel moves away | `$00` |

**6 – INTERRUPT** checks DCR bit 0 and acknowledgment.

| # | Check | Expected |
|---|---|---|
| 1 | Completion bit with interrupt disabled | `$00` |
| 2 | Enable the interrupt and transfer again. Read IRQ1 in `$1403` | `$02` |
| 3 | Read VDC status | `$08` |
| 4–5 | Read IRQ1 and VDC status after acknowledgment | `$00` each |
| 6 | Status one frame later without a new request | `$00` |

**7 – CPU ACCESS** writes a word to VRAM while the SAT transfer owns the memory.

| # | Check | Expected |
|---|---|---|
| 1 | Status during the transfer alone | `$00` |
| 2 | Status after submitting a VWR write | `$40` |
| 3 | Status after the CPU request has finished | `$00` |
| 4 | Read the word back at `$6000` | `$ABCD` |

**8 – TIME 256** measures the end of the transfer at 256 pixels. The SAT interrupt follows vertical blank by 4161 master clocks.

| # | Check | Expected |
|---|---|---|
| 1 | Manual transfer, interrupt cycle | 1941–1942 |
| 2 | Status in the handler | `$08` |
| 3 | Automatic transfer, interrupt cycle | 1941–1942 |

**9 – TIME 352** uses 352 pixels. The separation is 3116 master clocks.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupt cycle | 1586 |
| 2 | Status | `$08` |

**10 – TIME 512** uses 512 pixels. The separation is 2054 master clocks.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupt cycle | 1246–1247 |
| 2 | Status | `$08` |

**11 – MODE 3** uses eight dots per word. Each pair checks the interrupt cycle and status.

| # | Check | Expected |
|---|---|---|
| 1–2 | 256 pixels, request 8320 master clocks after the blank interrupt | 3328–3329, `$08` |
| 3–4 | 352 pixels, 6230 clocks | 2624, `$08` |
| 5–6 | 512 pixels, 4112 clocks | 1932–1933, `$08` |

**12 – REQUEST LIMIT** writes DVSSR around the start of blank. The request deadline is master clock 140 of the first blank line.

| # | Check | Expected |
|---|---|---|
| 1–2 | High byte ends at cycle 500 or 545. Check completion in this blank | `$08` each |
| 3 | High byte ends at 547 | `$00` |
| 4 | Check the same request one frame later | `$08` |
| 5 | New request at 600. Check this blank | `$00` |

**13 – ADDRESS LIMIT** replaces the pair with the empty table by changing DVSSR during automatic transfer. The address deadline is master clock 170, later than the request deadline.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write ends at 500 or 555. The new address wins | `$00` each |
| 3–4 | Write ends at 557 or 600. The old pair still collides | `$01` each |

**14 – TABLE LIMIT** clears one Y coordinate through VWR. The last CPU slot before the SAT transfer closes at clock 145. Later writes wait until the entire table has been copied.

| # | Check | Expected |
|---|---|---|
| 1–2 | Sprite 0, write ends at 547 and 549 | `$00`, `$01` |
| 3–4 | Sprite 31, same two writes | `$00`, `$01` |
| 5–6 | Sprite 63, same two writes | `$00`, `$01` |

**15 – TABLE FIRST** queues both transfers. The VRAM copy erases sprite 0's Y in the list that the SAT transfer reads.

| # | Check | Expected |
|---|---|---|
| 1 | Collision in the first picture after the two transfers | `$01` |
| 2 | Low byte of sprite 0's Y in VRAM | `$00` |
| 3 | Collision after the next automatic refresh | `$00` |

**16 – BOTH PENDING** times a 16-word copy queued with the automatic SAT transfer. Each run enables only the interrupt being measured.

| # | Check | Expected |
|---|---|---|
| 1–2 | SAT completion cycle and status | 1941–1942, `$08` |
| 3–4 | VRAM completion cycle and status | 2032–2033, `$10` |

**17 – PREEMPT COPY** starts a 256-word VRAM copy in burst mode before blank. The SAT transfer interrupts it and the copy resumes afterwards.

| # | Check | Expected |
|---|---|---|
| 1 | First status read, after the table finishes | `$08` |
| 2 | Second status read, after the remaining words but before a copy started after the SAT could finish | `$10` |
| 3 | Last word of the resumed copy at `$60FF` | `$A5FF` |

**18 – END ENABLE**: the bits of DCR that enable the two interrupts act [when the transfer ends](../docs/README.md#14-when-two-events-meet), and not when the program asks for it. If the bit is 0 at the end, the flag is never set. The cycles are the ends of the writes to DCR from the raster interrupt of the row 223.

| # | Check | Expected |
|---|---|---|
| 1–2 | A VRAM copy of 32 words that ends at 726, enabled at 706 or 746 | `$10`, `$00` |
| 3–4 | The same copy, disabled at 706 or 746 | `$00`, `$10` |
| 5–6 | The table, which ends at 1941 or 1942, enabled at 1920 or 1960 | `$08`, `$00` |
| 7–8 | The table, disabled at 1920 or 1960 | `$00`, `$08` |
