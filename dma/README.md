# VRAM DMA — Copying words while the display is running

The HuC6270 video display controller (VDC) can [copy data within video memory](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA#when-a-copy-starts) (VRAM) by direct memory access (DMA). The CPU sets a source address (SOUR), a destination address (DESR) and a length (LENR) equal to the word count minus one. When the VDC is idle, writing the high byte of LENR requests the copy. The VDC may have to wait for the display to release memory before it can begin.

An emulator that moves a whole block at once can produce the right picture yet miss changes made while the copy is waiting or running. This ROM checks where individual words go, when the CPU gets a [completion interrupt](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA#completion) and what happens if the CPU writes a register just as the VDC updates it.

## Reading the copied words

VRAM addresses count 16-bit words. The ROM fills `$5000` through `$50FF` with `$A500` through `$A5FF` and clears 256 words starting at `$6000`. The low byte identifies the source. For example, `$A507` at `$6010` tells you that the word from `$5007` landed 16 words into the destination. A zero there means it still has its initial value.

The screen reports the first failed comparison under `#`, with the observed value under `GOT` and the expected value under `EXP`. Values beginning with `$` are hexadecimal. Timings are decimal fast CPU cycles. If LENR IN COPY fails, resolve that first before interpreting the columns in tests 20–22.

### 1. COPY

**Does a copy start and stop at the specified words?**

The CPU sets SOUR to `$5000`, DESR to `$6001` and LENR to 3. It lets the copy finish and reads all four words plus the neighbors. A change at `$6000` points to the starting address. A change at `$6005` suggests an extra word.

| # | Destination read in order | Expected words |
|---|---|---|
| 1–4 | `$6001` through `$6004` | `$A500`, `$A501`, `$A502`, `$A503` |
| 5–6 | `$6000` and `$6005` | `$0000` each |

### 2. ZERO LENGTH

**What does a zero length mean?**

The CPU writes zero to LENR with the addresses at their defaults. The VDC copies one word before the counter wraps below zero, so the count is LENR + 1. The first destination must change and the second must stay clear.

| # | Destination | Expected word |
|---|---|---|
| 1 | `$6000` | `$A500` |
| 2 | `$6001` | `$0000` |

### 3. DIRECTIONS

**Can the two addresses move in opposite directions?**

Bit 2 of the transfer control register (DCR) makes SOUR count down. Bit 3 does the same for DESR. The CPU copies four words with each bit separately and then with both. A correct first word followed by a wrong fourth word points to the address step. If only the last pair fails, check whether the two bits work independently.

| # | Source and destination steps | First and fourth addresses read | Expected words |
|---|---|---|---|
| 1–2 | Source down from `$5007`, destination up | `$6000`, `$6003` | `$A507`, `$A504` |
| 3–4 | Source up from `$5000`, destination down | `$600B`, `$6008` | `$A500`, `$A503` |
| 5–6 | Both down, source from `$5007` | `$6013`, `$6010` | `$A507`, `$A504` |

### 4. OVERLAP

**Can a copy overwrite its own next source word?**

Each eight-word copy starts with the destination one word above the source. Going forward from `$5000`, the first write puts `$A500` at `$5001`. That becomes the next source, spreading the same value through the block. Preserving the original sequence here suggests the emulator read too far ahead.

Going backward from `$5017` to `$5018` avoids the problem. The VDC reads each word before it can overwrite it.

| # | Addresses read | Expected words |
|---|---|---|
| 1–3 | Forward copy at `$5001`, `$5002`, `$5008` | `$A500` each |
| 4 | Beyond the forward copy at `$5009` | `$A509` |
| 5–6 | Backward copy at `$5018`, `$5011` | `$A517`, `$A510` |
| 7 | Below the backward copy at `$5010` | `$A510` |

### 5. NEXT COPY

**Where does a second copy begin if only LENR is rewritten?**

After four words the VDC should leave SOUR at `$5004` and DESR at `$6004`. The CPU requests four more words without setting either address again. A zero at `$6004` after that request suggests DESR did not advance. A repeat of `$A500` there suggests SOUR did not advance.

| # | When and where the CPU reads | Expected words |
|---|---|---|
| 1–2 | After copy 1 at `$6003`, `$6004` | `$A503`, `$0000` |
| 3–4 | After copy 2 at `$6004`, `$6007` | `$A504`, `$A507` |
| 5 | Just beyond both copies at `$6008` | `$0000` |

## When a request can run

The default picture has 256 × 224 pixels in a 262-line frame. Vertical blank is the interval between pictures. For timed trials, cycle 0 is the first fast CPU boundary after the raster request for the named row. A line lasts 455 fast CPU cycles, with three master clocks per cycle. Counts continue across line boundaries.

For the usual 256-pixel display, the raster request is 135 master clocks before the next horizontal sync. Cycle 0 begins one to three clocks after the request. To locate fast cycle `t` from that sync, use `3 × t + alignment − 135` and subtract 1365 for each further line. The alignment can change at power-on and move a result by one CPU cycle.

### 6. INTERRUPT

**Does the completion flag follow the interrupt enable?**

During vertical blank the CPU requests four words with DCR bit 1 clear, then another four with it set. It waits 200 cycles after each request. Only the second should set VDC status bit 4 and the video interrupt request (IRQ1) in the CPU's request register at `$1403`.

Reading VDC status acknowledges completion. If the copy flag clears but IRQ1 remains active, check the interrupt acknowledgment path.

| # | Bit sampled | Expected |
|---|---|---|
| 1 | Completion with interrupt disabled | `$00` |
| 2 | IRQ1 with interrupt enabled | `$02` |
| 3 | Completion on the first status read | `$10` |
| 4 | IRQ1 after that read | `$00` |
| 5 | Completion on the next status read | `$00` |

### 7. WAIT FOR BLANK

**Can a copy run while the background is being displayed?**

Starting at cycle 200 of row 100, the CPU enables completion reporting and requests four words. It samples status after a 200-cycle delay and checks the first word while the picture is still active. Both should remain clear. After waiting through blanking it checks both ends of the copy, distinguishing a queued request from a discarded one.

| # | Observation | Expected |
|---|---|---|
| 1 | Completion bit during the picture | `$00` |
| 2 | Word at `$6000` during the picture | `$0000` |
| 3–4 | Words at `$6000` and `$6003` after blanking | `$A500`, `$A503` |

### 8. BURST MODE

**Does turning off both layers free the display rows for DMA?**

The CPU leaves the background and sprites off for more than a frame so the VDC enters [burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots#burst-mode). It repeats the four-word request on row 100. With display time available, both the data and the completion flag should be ready well before vertical blank. If both are missing, check how the VDC selects burst mode.

| # | Observation | Expected |
|---|---|---|
| 1–2 | Words at `$6000` and `$6003` during the picture | `$A500`, `$A503` |
| 3 | Completion bit sampled after a 200-cycle delay | `$10` |

### 9. PENDING CHANGE

**Can the CPU change a queued copy without issuing a new request?**

On row 100 the CPU requests eight words. While the VDC waits for blanking, the CPU sets SOUR to `$5007`, DESR to `$6010`, reverses the source and writes 3 to LENR low. The high byte stays untouched.

The VDC should use all four changes when it starts. Data at `$6000` suggests it kept the first destination. Data at `$6014` suggests it kept the eight-word length.

| # | Destination after blanking | Expected words |
|---|---|---|
| 1 | Original start at `$6000` | `$0000` |
| 2–3 | New start and fourth word at `$6010`, `$6013` | `$A507`, `$A504` |
| 4 | Fifth word at `$6014` | `$0000` |

## The counter while a copy runs

In the default VRAM access mode 0, the VDC starts a word every 16 master clocks away from horizontal sync. It takes the source address and remaining count together, advances the source, then updates the destination and stores the reduced count. A CPU write after the VDC takes a register but before it stores the new value is lost.

The ROM uses the [remaining count](https://github.com/drhelius/turbo-tests/wiki/Transfer-races#changing-the-length) to distinguish two timings for that last step.

For the timing checks the ROM runs each sequence twice. It counts two-cycle `NOP` instructions until the completion interrupt, shifting the second run by one cycle to resolve odd times. `NONE` means the sequence ran out of instructions. A `SYNC` result means the ROM could not establish its raster reference.

### 10. LENR IN COPY

**Can a write to LENR shorten or extend the copy already in progress?**

The ROM first measures the completion interrupts of one-word and three-word copies queued on row 223. The relative position of CPU cycles and video dots can change at power-on. A shift of just one master clock can move an interrupt into the next CPU cycle.

Start at the raster request for row 223. The next sync is 135 master clocks away. Add one line of 1365 clocks, then 150 to the [first word position](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA#starting-positions) in blanking and 16 for completion. That gives `135 + 1365 + 150 + 16 = 1666` clocks before counting the words. Neither short copy crosses another sync.

One word adds 16 clocks, giving `1682 ÷ 3 = 560⅔` fast cycles. Three words add 48 clocks, giving `1714 ÷ 3 = 571⅓`. Each result falls between two CPU boundaries.

The two lengths put the interrupt near different cycle boundaries, so together they distinguish all three alignments. Only three pairs of results are valid. They give the letter printed beside LENR IN COPY.

A, B and C put the next CPU cycle boundary 1, 2 and 3 master clocks after the raster request, respectively. For example, 561 followed by 571 selects B. A pair of 560 and 572 fails even though both numbers occur separately.

| # | Completion cycle from row 223 | A | B | C |
|---|---|---|---|---|
| 1 | One word | 561 | 561 | 560 |
| 2 | Three words | 572 | 571 | 571 |

If either timing check fails, verify the start of blanking, the duration of a word and the completion interrupt.

**What the plus sign means**

The CPU then tries to redirect a 32-word copy by writing `$80` to SOUR low. The letter chooses a cycle just before the VDC would overwrite that change. Normally the result is the number of words copied before the source changed. If all 32 words kept the old source, the ROM prints `+`. The write behaved as though it arrived one master clock later.

One white PC Engine showed this extra clock. A video interrupt reaching the CPU one clock later could also explain the shift relative to the writes. The cause is unknown. An emulator using the reference timings should show no `+`.

The `ALIGNMENT` below the list comes from the busy flag of the VDC. The letter beside LENR IN COPY comes from the completion interrupts of two copies. If they differ, use the code beside LENR IN COPY for the tables in this guide.

| # | Source change | A at 607 | B at 612 | C at 601 |
|---|---|---|---|---|
| 3 | Redirected, no `+` | `$0A` | `$0B` | `$09` |
| 3 | Lost, print `+` | `$20` | `$20` | `$20` |

**How the ROM chooses between 1 and 2**

The CoreGrafx and SuperGrafx measured here follow timing 1. The PC Engine Duo tested follows timing 2. This digit describes the observed timing and cannot identify the console on its own.

For check 4 the CPU requests 64 words and writes 7 to LENR low twelve times. Writes are five CPU cycles apart, or 15 master clocks, one clock short of a word. That moves each write to a slightly different position within a word.

The last write that survives leaves eight words to copy. On timing 1 the twelfth write ends exactly when the VDC writes the counter back, so it survives. On timing 2 the VDC stores its counter one clock later and overwrites that write. The preceding write wins, shortening the copy by one more word.

Use the letter and optional plus sign to pick a column below. The observed count selects the digit. For example, after a B result and a lost source change, `$20` words in check 4 gives `B2+`.

| # | Shortening the copy | A | B | C | A+ | B+ | C+ |
|---|---|---|---|---|---|---|---|
| | Code starts on row 223 | 200 | 205 | 210 | 205 | 210 | 215 |
| | First and last low-byte writes | 620–675 | 625–680 | 630–685 | 625–680 | 630–685 | 635–690 |
| 4 | Words with timing 1 | `$1F` | `$20` | `$21` | `$20` | `$21` | `$22` |
| 4 | Words with timing 2 | `$1E` | `$1F` | `$20` | `$1F` | `$20` | `$21` |

In checks 3 and 4, `$FF` indicates an invalid data sequence or, in check 4, a count that reached the inspection limit of 65 words. When neither alternative matches, `EXP` shows the ordinary redirect for check 3 or the timing 1 count for check 4.

After blanking the old last word should still be clear. A fresh 64-word trial writes 1 to LENR high twelve times instead. This should extend the running copy past its original end. These reads verify that it reaches word 129 without measuring the new final length.

| # | Word inspected | All timings |
|---|---|---|
| 5 | `$603F` after shortening | `$0000` |
| 6–7 | `$603F`, `$6080` after extending | `$A53F`, `$A580` |

**Checking the request deadline**

Finally the ROM makes two eight-word requests during blanking. The second starts five cycles later. Timing 1 needs the request three master clocks before a word starts. Timing 2 needs only two. That difference lets the second request use the same slot as the first on timing 2.

In check 8 the first request misses the preceding word by two clocks on timing 1 and one on timing 2. In check 9 the second request lands exactly on the timing 2 deadline for the word used in check 8. If check 9 follows the other timing, the request deadline and counter updates disagree.

| # | Eight-word trials from row 223 | A | B | C | A+ | B+ | C+ |
|---|---|---|---|---|---|---|---|
| | First code start | 537 | 542 | 547 | 542 | 547 | 552 |
| 8 | First completion, either timing | 646 | 651 | 656 | 652 | 657 | 662 |
| | Second code start | 542 | 547 | 552 | 547 | 552 | 557 |
| 9 | Second completion, timing 1 | 652 | 657 | 662 | 657 | 662 | 667 |
| 9 | Second completion, timing 2 | 646 | 651 | 656 | 652 | 657 | 662 |

### 11. LENR AFTER

**What value is left in LENR after the last word?**

The CPU first writes only LENR low, which should leave the destination untouched. It then requests four words and lets them finish. The counter has now wrapped to `$FFFF`. Writing zero to just the high byte makes it `$00FF`, requesting another 256 words.

The ROM plants `$1234` and `$5678` in consecutive source words to mark the intended end and the word beyond it. If the second copy stops after four words, check whether LENR still contains the original programmed length.

| # | Destination | Expected words |
|---|---|---|
| 1 | `$6000` after writing only LENR low | `$0000` |
| 2 | `$6004` after four words | `$0000` |
| 3–4 | First and last of the next 256 at `$6004`, `$6103` | `$A504`, `$1234` |
| 5 | Beyond the copy at `$6104` | `$0000` |

### 12. CPU ACCESS

**Can the CPU queue its own write while DMA owns VRAM?**

During a 128-word copy in vertical blank, the CPU submits two consecutive words through the VRAM write register (VWR). The first can wait inside the VDC. The second must wait for the first to clear. Reading both words and the end of the DMA block catches dropped or misplaced data.

Status bit 6 reports a waiting CPU request. It should stay clear during DMA alone and become set after the CPU submits its first word. The ROM samples it once more after the second write and a 100-cycle delay.

| # | Observation | Expected |
|---|---|---|
| 1–2 | CPU words at `$6080`, `$6081` | `$1234`, `$5678` |
| 3 | Last DMA word at `$607F` | `$A57F` |
| 4 | Busy bit during DMA alone | `$00` |
| 5 | Busy bit after the first CPU word | `$40` |
| 6 | Busy bit after both CPU words | `$00` |

## Timing a word

The CPU begins programming each transfer at cycle 200 of row 223, the last visible row. As in test 10, the ROM times the completion interrupt from the raster reference. The result includes the wait for blanking. A value of 273 is the earliest this code can report and can indicate that the copy ran during the picture.

Use the same 1666-clock fixed cost as in test 10. Mode 3 starts eight clocks earlier than mode 0 and takes eight clocks longer to finish, giving the same sum.

Add 16 clocks per word in mode 0 or 32 in mode 3, plus 21 per horizontal sync crossed during the copy. Divide by 3 to get CPU cycles. The selected lengths give the same result in all three alignments. For example, 128 words in mode 0 take `(1666 + 128 × 16 + 21) / 3 = 1245` cycles from the reference.

### 13. WORD TIME

**Does completion time grow by the right amount per word?**

A dot is one pixel time, four master clocks at 256 pixels. In VRAM access mode 0 a word takes four dots, or 16 master clocks. Going from two words to eight adds six words, or 96 clocks. That accounts for the 32 CPU cycles between checks 1 and 2. A constant error across lengths suggests a problem with the start of blanking or interrupt timing.

Longer copies also cross horizontal sync, where each pause adds 21 master clocks. If only the last two checks fail, look there first.

| # | Words requested | Completion cycle |
|---|---|---|
| 1 | 2 | 566 |
| 2 | 8 | 598 |
| 3 | 32 | 726 |
| 4 | 128, crossing one horizontal sync | 1245 |
| 5 | 512, crossing six horizontal syncs | 3328 |

### 14. MODE 3 TIME

**Does mode 3 double the time per word?**

The CPU selects mode 3 in the memory width register (MWR) and waits for it to take effect. A word now takes eight dots, or 32 master clocks. Half as many words should give the same interrupt time as the corresponding mode 0 copy. An increasingly early interrupt suggests the VDC still uses the shorter word time. If only the two longest copies fail, check the sync pause in mode 3.

| # | Words in mode 3 | Equivalent mode 0 length | Completion cycle |
|---|---|---|---|
| 1 | 1 | 2 | 566 |
| 2 | 16 | 32 | 726 |
| 3 | 64 | 128 | 1245 |
| 4 | 256 | 512 | 3328 |

## The last copy before the picture starts

The following cycles are relative to the raster interrupt for line 261, immediately before row 0. They mark the end of the LENR high-byte write. The VDC stops starting new words when the picture takes over VRAM. A word already in progress can finish.

### 15. LAST SLOT

**Can a new request still use the last available word?**

Two trials request one word, two cycles apart. In the model the [cutoff](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA#running-out-of-blank-time) falls at master clock 1226 from sync. The last word position before it is at 1222. Subtracting the required notice gives a deadline of 1219 on timing 1 or 1220 on timing 2.

Cycle 450 ends at 1216–1218 and catches the last opportunity. Cycle 452 ends at 1222–1224 and misses it. The CPU checks the late destination again after waiting through blanking to catch an emulator that postponed the rejected request.

| # | When the CPU reads `$6000` | Expected word |
|---|---|---|
| 1 | After the request at 450 | `$A500` |
| 2 | After a fresh request at 452 | `$0000` |
| 3 | Same late trial after blanking | `$0000` |

### 16. LAST WORD

**Can the final word still signal completion?**

The CPU requests four words at cycle 432 with completion reporting enabled. The write ends at clock 1162–1164. Four word starts remain at 1174, 1190, 1206 and 1222. The last must finish and set status bit 4. A missing fourth word suggests the emulator stopped work already in progress. A missing bit alone points to completion reporting.

| # | Observation | Expected |
|---|---|---|
| 1–2 | Fourth and fifth words at `$6003`, `$6004` | `$A503`, `$0000` |
| 3 | Completion bit | `$10` |

### 17. CANCEL

**What survives when the display cuts a copy short?**

The CPU requests five words at the same cycle 432. Only four fit, so there should be no completion signal and no automatic restart during blanking. A second request for two words changes only LENR. Its first word reveals whether SOUR and DESR advanced exactly four times before cancellation.

| # | Observation | Expected |
|---|---|---|
| 1–2 | Words at `$6003`, `$6004` after cancellation | `$A503`, `$0000` |
| 3 | Completion bit | `$00` |
| 4 | Word at `$6004` after blanking | `$0000` |
| 5–6 | New copy at `$6004`, `$6005` | `$A504`, `$A505` |
| 7 | Word at `$6006` | `$0000` |

### 18. LOST REQUEST

**How soon can the CPU request another copy after cancellation?**

A 32-word request at cycle 432 loses all but four words. In separate trials the CPU writes LENR again for four words at 469 or 647. Cycle 469 is just 47–49 master clocks after the cutoff at 1226. That request should disappear. The later one should wait for blanking and continue with the advanced addresses. The trials establish two outcomes without locating the exact transition.

| # | Trial and destination | Expected words |
|---|---|---|
| 1–2 | Request at 469, read `$6003`, `$6004` during display | `$A503`, `$0000` |
| 3–4 | Same trial, read `$6004`, `$6007` after blanking | `$0000` each |
| 5 | Request at 647, read `$6004` during display | `$0000` |
| 6–7 | Same trial, read `$6004`, `$6007` after blanking | `$A504`, `$A507` |
| 8 | Word beyond the new copy at `$6008` | `$0000` |

## Changing registers during a word

The remaining cases return to the raster reference for row 223. They queue a copy before blanking and change one register while words are moving.

### 19. LIVE DIRECTION

**When does a change of direction take effect?**

Both addresses initially increase in a 16-word copy. At cycle 600 the CPU sets DCR bit 2 to reverse SOUR. The data should climb to `$A509` and then turn back while DESR continues forward. A last word of `$A50F` suggests the emulator kept the original direction. A different turning point suggests an error in the timing of the source update.

| # | Destination | Expected words |
|---|---|---|
| 1–2 | Before the turn at `$6000`, `$6008` | `$A500`, `$A508` |
| 3 | Peak at `$6009` | `$A509` |
| 4 | First step back at `$600A` | `$A508` |
| 5 | Final word at `$600F` | `$A503` |

## Reading the individual write results

Tests 20–22 use the code printed beside LENR IN COPY. Keep the digit. The plus sign advances the letter by one for these tables. When C wraps to A, the ROM also performs every write one CPU cycle earlier. The check numbers stay the same.

| Code in test 10 | Column to read | Actual write cycle |
|---|---|---|
| A1, A2, B1, B2, C1, C2 | Same as the code | As printed |
| A1+, A2+ | B1, B2 respectively | As printed |
| B1+, B2+ | C1, C2 respectively | As printed |
| C1+, C2+ | A1, A2 respectively | Subtract 1 from the table cycle |

Each trial starts a fresh 32-word copy. The ROM moves the register write one CPU cycle later per trial. A step of three master clocks visits every position in a 16-clock or 32-clock word. The first checks count how many writes were lost. The rest check the data for each individual trial.

In tests 20 and 21 the CPU writes `$80` to the low byte of SOUR or DESR. The first write ends at cycle 600 (599 for `C+`). A successful source change redirects the read to `$5080`, so the remaining data begin at `$A580`. A successful destination change moves the remaining words to `$6080`.

The ROM checks both 32-word destination areas, including the words that should stay clear. It reports the number of words copied before the change. For example, `$0A` means ten words followed the original addresses. `$20` means all 32 did, so the write was lost. `$FF` indicates an invalid sequence.

### 20. LOST WRITES

**During which part of a word can the VDC overwrite a CPU address change?**

In the timing model, for a mode 0 word starting at dot `n`, [the VDC reads the source](https://github.com/drhelius/turbo-tests/wiki/Transfer-races#address-updates-inside-a-word) from `n + 2` to `n + 4`, then writes the destination from `n + 4` to `n + 6`. It advances SOUR and DESR in those respective intervals.

A write between taking an address and storing the next one can disappear. Out of 16 trials per register, timing 1 loses three writes and timing 2 loses four. A correct count with wrong individual results suggests the interval has the right length but starts at the wrong time.

Read the 16 positions as a circle. The gaps between lost writes are 5, 5 and 6 cycles on timing 1 and 1, 5, 5 and 5 on timing 2, up to rotation. The pattern for DESR is eight steps away from SOUR. A wrong count points to the duration of the interval.

For example, with `B2+` use C2. Check 16 writes SOUR at cycle 613. It expects `$20` because timing 2 loses that write. C1 would have redirected the copy after `$0C` words.

| # | Register and write cycle | A1 | A2 | B1 | B2 | C1 | C2 |
|---|---|---|---|---|---|---|---|
| 1 | Lost SOUR writes | `$03` | `$04` | `$03` | `$04` | `$03` | `$04` |
| 2 | Lost DESR writes | `$03` | `$04` | `$03` | `$04` | `$03` | `$04` |
| 3–4 | SOUR at 600–601 | `$09` | `$09` | `$09` | `$09` | `$09` | `$09` |
| 5 | SOUR at 602 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 6 | SOUR at 603 | `$0A` | `$20` | `$0A` | `$0A` | `$0A` | `$0A` |
| 7–9 | SOUR at 604–606 | `$0A` | `$0A` | `$0A` | `$0A` | `$0A` | `$0A` |
| 10 | SOUR at 607 | `$0A` | `$0A` | `$20` | `$20` | `$20` | `$20` |
| 11 | SOUR at 608 | `$20` | `$20` | `$0B` | `$20` | `$0B` | `$0B` |
| 12–14 | SOUR at 609–611 | `$0B` | `$0B` | `$0B` | `$0B` | `$0B` | `$0B` |
| 15 | SOUR at 612 | `$0B` | `$0B` | `$0B` | `$0B` | `$20` | `$20` |
| 16 | SOUR at 613 | `$20` | `$20` | `$20` | `$20` | `$0C` | `$20` |
| 17–18 | SOUR at 614–615 | `$0C` | `$0C` | `$0C` | `$0C` | `$0C` | `$0C` |
| 19 | DESR at 600 | `$20` | `$20` | `$09` | `$20` | `$09` | `$09` |
| 20–22 | DESR at 601–603 | `$09` | `$09` | `$09` | `$09` | `$09` | `$09` |
| 23 | DESR at 604 | `$09` | `$09` | `$09` | `$09` | `$20` | `$20` |
| 24 | DESR at 605 | `$20` | `$20` | `$20` | `$20` | `$0A` | `$20` |
| 25–28 | DESR at 606–609 | `$0A` | `$0A` | `$0A` | `$0A` | `$0A` | `$0A` |
| 29 | DESR at 610 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 30 | DESR at 611 | `$0B` | `$20` | `$0B` | `$0B` | `$0B` | `$0B` |
| 31–33 | DESR at 612–614 | `$0B` | `$0B` | `$0B` | `$0B` | `$0B` | `$0B` |
| 34 | DESR at 615 | `$0B` | `$0B` | `$20` | `$20` | `$20` | `$20` |

### 21. MODE 3 WRITES

**Does the interval for losing an address write grow in mode 3?**

The ROM selects mode 3 and again redirects a 32-word copy, trying 32 positions per address register. A word now takes 32 master clocks. The VDC holds each address for longer before storing its next value, so 11 or 12 changes disappear.

The DESR pattern now lies 16 steps from the SOUR pattern. Compare their positions separately even when both counts pass. The ROM accepts either timing if all the checks agree with it. Verify the digit in test 10 against the console being emulated.

A mode 0 word takes only 16 clocks, so 32 starts would cover its timing twice and lose six or eight writes. Three or four losses suggest that the word grew longer but the update interval stayed short.

| # | Register and write cycle | A1 | A2 | B1 | B2 | C1 | C2 |
|---|---|---|---|---|---|---|---|
| 1 | Lost SOUR writes | `$0B` | `$0C` | `$0B` | `$0C` | `$0B` | `$0C` |
| 2 | Lost DESR writes | `$0B` | `$0C` | `$0B` | `$0C` | `$0B` | `$0C` |
| 3 | SOUR at 600 | `$20` | `$20` | `$05` | `$20` | `$05` | `$05` |
| 4–9 | SOUR at 601–606 | `$05` | `$05` | `$05` | `$05` | `$05` | `$05` |
| 10 | SOUR at 607 | `$05` | `$05` | `$20` | `$20` | `$20` | `$20` |
| 11–13 | SOUR at 608–610 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 14 | SOUR at 611 | `$06` | `$20` | `$06` | `$06` | `$06` | `$06` |
| 15–20 | SOUR at 612–617 | `$06` | `$06` | `$06` | `$06` | `$06` | `$06` |
| 21–23 | SOUR at 618–620 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 24 | SOUR at 621 | `$20` | `$20` | `$20` | `$20` | `$07` | `$20` |
| 25–30 | SOUR at 622–627 | `$07` | `$07` | `$07` | `$07` | `$07` | `$07` |
| 31 | SOUR at 628 | `$07` | `$07` | `$07` | `$07` | `$20` | `$20` |
| 32–34 | SOUR at 629–631 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 35–36 | DESR at 600–601 | `$04` | `$04` | `$04` | `$04` | `$04` | `$04` |
| 37–39 | DESR at 602–604 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 40 | DESR at 605 | `$20` | `$20` | `$20` | `$20` | `$05` | `$20` |
| 41–46 | DESR at 606–611 | `$05` | `$05` | `$05` | `$05` | `$05` | `$05` |
| 47 | DESR at 612 | `$05` | `$05` | `$05` | `$05` | `$20` | `$20` |
| 48–50 | DESR at 613–615 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 51 | DESR at 616 | `$20` | `$20` | `$06` | `$20` | `$06` | `$06` |
| 52–57 | DESR at 617–622 | `$06` | `$06` | `$06` | `$06` | `$06` | `$06` |
| 58 | DESR at 623 | `$06` | `$06` | `$20` | `$20` | `$20` | `$20` |
| 59–61 | DESR at 624–626 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 62 | DESR at 627 | `$07` | `$20` | `$07` | `$07` | `$07` | `$07` |
| 63–66 | DESR at 628–631 | `$07` | `$07` | `$07` | `$07` | `$07` | `$07` |

### 22. LENR WRITES

**Does LENR stay in use for more of the word than either address?**

Back in mode 0 the CPU writes 11 to LENR low at 16 positions, starting at cycle 597 (596 for `C+`). A surviving change leaves 12 words to copy. Here the sample is the **total length**. For example, nine words already copied plus twelve more gives 21, shown as `$15`. An unchanged length of `$20` means the write was lost.

The VDC uses the counter across both halves of a word, so 11 or 12 writes should disappear. Three or four losses suggest that LENR uses the shorter address update interval. A result of `$FF` means the sequence broke, unexpected data followed it or the copy reached the inspection limit of 33 words.

| # | LENR write cycle | A1 | A2 | B1 | B2 | C1 | C2 |
|---|---|---|---|---|---|---|---|
| 1 | Lost LENR writes | `$0B` | `$0C` | `$0B` | `$0C` | `$0B` | `$0C` |
| 2–4 | 597–599 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 5 | 600 | `$20` | `$20` | `$15` | `$20` | `$15` | `$15` |
| 6 | 601 | `$15` | `$15` | `$15` | `$15` | `$15` | `$15` |
| 7–9 | 602–604 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 10 | 605 | `$20` | `$20` | `$20` | `$20` | `$16` | `$20` |
| 11 | 606 | `$16` | `$16` | `$16` | `$16` | `$16` | `$16` |
| 12 | 607 | `$16` | `$16` | `$20` | `$20` | `$20` | `$20` |
| 13–15 | 608–610 | `$20` | `$20` | `$20` | `$20` | `$20` | `$20` |
| 16 | 611 | `$17` | `$20` | `$17` | `$17` | `$17` | `$17` |
| 17 | 612 | `$17` | `$17` | `$17` | `$17` | `$20` | `$20` |
