# dma

The HuC6270 copies words inside VRAM. These tests check the copied data, the completion interrupt and what happens when the CPU changes a transfer in progress. See [Transfers](../docs/huc6270.md#10-transfers).

Addresses are in words. The source starts at `$5000` with `$A500`, `$A501`, …, `$A5FF`. The destination starts at `$6000` and is cleared before each test. Times are decimal fast CPU cycles from the raster interrupt for the named row. The picture has 256 × 224 pixels and the frame has 262 lines.

**1 – COPY** copies four words to `$6001` with both addresses increasing.

| # | Check | Expected |
|---|---|---|
| 1–4 | Read `$6001` through `$6004`, in order | `$A500`, `$A501`, `$A502`, `$A503` |
| 5–6 | Words just before and after the copy, `$6000` and `$6005` | `$0000` each |

**2 – ZERO LENGTH** writes zero to LENR. The number of words is LENR + 1.

| # | Check | Expected |
|---|---|---|
| 1 | First destination word | `$A500` |
| 2 | Second destination word | `$0000` |

**3 – DIRECTIONS** copies four words with each of the other three combinations of DCR bits 2 and 3.

| # | Check | Expected |
|---|---|---|
| 1–2 | Source down, destination up. Read `$6000` and `$6003` | `$A507`, `$A504` |
| 3–4 | Source up, destination down. Read `$600B` and `$6008` | `$A500`, `$A503` |
| 5–6 | Both down. Read `$6013` and `$6010` | `$A507`, `$A504` |

**4 – OVERLAP** shifts an eight-word block one word to the right. Going forward, each write replaces the source of the next word. Going backward preserves the original sequence.

| # | Check | Expected |
|---|---|---|
| 1–3 | Forward from `$5000` to `$5001`. Read `$5001`, `$5002` and `$5008` | `$A500` each |
| 4 | Word after the block at `$5009` | `$A509` |
| 5–6 | Backward from `$5017` to `$5018`. Read `$5018` and `$5011` | `$A517`, `$A510` |
| 7 | Word before the destination at `$5010` | `$A510` |

**5 – NEXT COPY** starts a second four-word copy by writing only LENR. SOUR and DESR keep the addresses reached by the first copy.

| # | Check | Expected |
|---|---|---|
| 1–2 | After the first copy, read `$6003` and `$6004` | `$A503`, `$0000` |
| 3–4 | After the second, read `$6004` and `$6007` | `$A504`, `$A507` |
| 5 | Word after both copies at `$6008` | `$0000` |

**6 – INTERRUPT** copies four words first with the completion interrupt disabled and then with DCR bit 1 set.

| # | Check | Expected |
|---|---|---|
| 1 | Disabled, bit 4 of VDC status | `$00` |
| 2 | Enabled, IRQ1 in `$1403` | `$02` |
| 3 | Completion bit in VDC status | `$10` |
| 4 | IRQ1 after that status read | `$00` |
| 5 | Completion bit on a second read | `$00` |

**7 – WAIT FOR BLANK** requests four words in row 100 with the background enabled.

| # | Check | Expected |
|---|---|---|
| 1 | Completion bit after 200 cycles of delay | `$00` |
| 2 | First destination word during the picture | `$0000` |
| 3–4 | First and fourth words after vertical blank | `$A500`, `$A503` |

**8 – BURST MODE** turns off both layers for a complete frame and makes the same request in row 100. In [burst mode](../docs/huc6270.md#65-burst-mode) it starts immediately.

| # | Check | Expected |
|---|---|---|
| 1–2 | First and fourth words before vertical blank | `$A500`, `$A503` |
| 3 | Completion bit after 200 cycles of delay | `$10` |

**9 – PENDING CHANGE** requests eight words in the picture. While the request waits, change SOUR to `$5007`, DESR to `$6010`, set the source to count down and write 3 to the low byte of LENR.

| # | Check | Expected |
|---|---|---|
| 1 | Original destination at `$6000` | `$0000` |
| 2–3 | First and fourth words at `$6010` and `$6013` | `$A507`, `$A504` |
| 4 | Fifth word at `$6014` | `$0000` |

**10 – LENR IN COPY** changes the length of a 64-word copy that is running. LENR is [the live counter](../docs/huc6270.md#103-the-vram-transfer) of the copy. The VDC keeps a write only in a small part of each word, so the test writes the same byte twelve times, every 15 master clocks.

This test also finds three properties of the console that tests 20 to 22 use. The first is the power-on alignment, A, B or C: the CPU cycle boundary is 1, 2 or 3 master clocks after the raster request. The interrupts of a copy of one word and a copy of three words identify it. The second is the extra clock. In one white PC Engine, the writes reach the VDC one master clock later than the alignment found with the interrupts predicts. This agrees with a video interrupt that reaches the CPU one clock later, although the cause is not known. One write to SOUR in the last cycle before the lost ones finds it, because then it is lost too. The third is the timing of the VDC. The twelfth write always ends in R, the clock where the VDC writes the counter back with the first timing. With the first timing it is kept. With the second timing, the one of the PC Engine Duo, it is lost, and the write before it counts, one word sooner. Both are correct. The screen shows what the test found beside its name, for example `A1` or `C2`, and a `+` when the writes have the extra clock, for example `B1+`. **For the reference timings, an emulator should not show the `+`.** See [the two halves of a word](../docs/huc6270.md#104-the-two-halves-of-a-word).

| # | Check | A | B | C |
|---|---|---|---|---|
| 1 | Interrupt of a copy of 1 word, in cycles as in test 13 | 561 | 561 | 560 |
| 2 | Interrupt of a copy of 3 words | 572 | 571 | 571 |
| 3 | Write `$80` to the low byte of SOUR at 607, 612 or 601, as in the test 20. Words before the change | `$0A` | `$0B` | `$09` |
| 3 | The same with the extra clock | `$20` | `$20` | `$20` |
| 4 | Write 7 to the low byte of LENR, starting at 200, 205 or 210. Words of the copy, in hex, with the first timing | `$1F` | `$20` | `$21` |
| 4 | The same with the second timing | `$1E` | `$1F` | `$20` |
| 5 | Read `$603F` after vertical blank | `$0000` | `$0000` | `$0000` |
| 6–7 | Write 1 to the high byte. Read `$603F` and `$6080` | `$A53F`, `$A580` | `$A53F`, `$A580` | `$A53F`, `$A580` |
| 8 | Interrupt of a copy of 8 words requested in the vertical blank. The code starts at 537, 542 or 547 | 646 | 651 | 656 |
| 9 | The same with a start 5 cycles later, with the first timing | 652 | 657 | 662 |
| 9 | The same with the second timing | 646 | 651 | 656 |

With the extra clock, the checks 4, 8 and 9 start 5 cycles later. The check 4 then has one word more. The check 8, and the 9 with the second timing, have 6 cycles more, and the 9 with the first timing 5 more.

In check 3, GOT is `$FF` if the data did not form a valid sequence. If GOT is not one of the two values of the column, EXP shows the one without the extra clock.

In check 4, GOT is `$FF` if the data did not form a valid sequence, or if the copy did not stop. If GOT is not one of the two correct values, EXP shows the one of the first timing.

If check 1 or 2 fails, look at the start of the vertical blank, the duration of a word and the completion interrupt. The two results together must be one of the columns, so 560 and 572 is an error.

Checks 8 and 9 look at the last clock when a [request in the vertical blank](../docs/huc6270.md#103-the-vram-transfer) can use a word. In check 8 the request is one clock late for a word with the second timing, and two clocks late with the first one, so both use the next word. In check 9 the request ends in the clock that only the second timing accepts. If check 9 gives the value of the other timing, see if the emulator mixes both.

**11 – LENR AFTER** copies four words and then writes `$00` only to the high byte of LENR. The [counter](../docs/huc6270.md#103-the-vram-transfer) is `$FFFF` after a copy, so this asks for 256 words more. If the second copy has only four words, the counter did not change during the first one.

| # | Check | Expected |
|---|---|---|
| 1 | A write of only the low byte, before the copies, asks for nothing. First word, at `$6000` | `$0000` |
| 2 | Fifth word after the first copy, at `$6004` | `$0000` |
| 3–4 | First and last words of the second copy, at `$6004` and `$6103` | `$A504`, `$1234` |
| 5 | Word after it, at `$6104` | `$0000` |

**12 – CPU ACCESS** writes two words through VWR during a 128-word DMA. The first request can wait in the VDC. The second access stalls the CPU until the first request finishes.

| # | Check | Expected |
|---|---|---|
| 1–2 | CPU writes at `$6080` and `$6081` | `$1234`, `$5678` |
| 3 | Last DMA word at `$607F` | `$A57F` |
| 4 | BSY during DMA alone | `$00` |
| 5 | BSY after the CPU submits its first word | `$40` |
| 6 | BSY after both CPU writes finish | `$00` |

**13 – WORD TIME** measures the completion IRQ of a transfer queued in row 223. The VDC starts it in the first blank line. The selected lengths give the same interrupt cycle in all three phases.

| # | Check | Expected |
|---|---|---|
| 1 | 2 words | 566 |
| 2 | 8 words | 598 |
| 3 | 32 words | 726 |
| 4 | 128 words, crossing one horizontal sync | 1245 |
| 5 | 512 words, crossing six horizontal syncs | 3328 |

**14 – MODE 3 TIME** repeats the measurement with MWR access mode 3. One word now takes eight dots instead of four.

| # | Check | Expected |
|---|---|---|
| 1 | 1 word | 566 |
| 2 | 16 words | 726 |
| 3 | 64 words | 1245 |
| 4 | 256 words | 3328 |

For tests 13 and 14, the zero-word intercept is 1666 master clocks from the raster request. Add 16 or 32 clocks per word and 21 per crossed horizontal sync, then divide by 3. See [the transfer timetable](../docs/huc6270.md#101-how-long-a-word-takes). A result of 273 is the earliest time the observer can report. Check for a copy that started during the picture. NONE means the NOP stream ended without an interrupt.

**15 – LAST SLOT** requests one word on the line before row 0. The [last deadline](../docs/huc6270.md#105-when-the-time-ends) is master clock 1219. CPU cycles 450 and 452 fall on opposite sides in every phase.

| # | Check | Expected |
|---|---|---|
| 1 | LENR high byte ends at 450. Read `$6000` | `$A500` |
| 2 | New trial at 452. Read `$6000` | `$0000` |
| 3 | Read it again after vertical blank | `$0000` |

**16 – LAST WORD** requests four words at cycle 432 of row 261. There are exactly four starts left before the display. The last word can finish.

| # | Check | Expected |
|---|---|---|
| 1–2 | Fourth and fifth words | `$A503`, `$0000` |
| 3 | Completion bit | `$10` |

**17 – CANCEL** requests five words at the same cycle. The same four words arrive, but the incomplete transfer gives no interrupt.

| # | Check | Expected |
|---|---|---|
| 1–2 | Fourth and fifth words | `$A503`, `$0000` |
| 3 | Completion bit | `$00` |
| 4 | Fifth word after the next vertical blank | `$0000` |
| 5–6 | Write only LENR for two more words. Read `$6004` and `$6005` | `$A504`, `$A505` |
| 7 | Word at `$6006` | `$0000` |

**18 – LOST REQUEST** cancels a 32-word copy after four words. A new four-word request at cycle 469 is only 47–49 master clocks after cancellation. Repeat at 647, well beyond the known lost interval. The test makes no assumption about the exact end of that interval.

| # | Check | Expected |
|---|---|---|
| 1–2 | Early request, fourth and fifth words during the picture | `$A503`, `$0000` |
| 3–4 | After vertical blank, read `$6004` and `$6007` | `$0000` each |
| 5 | Late request, fifth word during the picture | `$0000` |
| 6–7 | After vertical blank, read `$6004` and `$6007` | `$A504`, `$A507` |
| 8 | Word after the new copy at `$6008` | `$0000` |

**19 – LIVE DIRECTION** queues 16 words in row 223 and sets DCR bit 2 at cycle 600. The next source step goes backwards.

| # | Check | Expected |
|---|---|---|
| 1–2 | Read `$6000` and `$6008` before the turn in the data | `$A500`, `$A508` |
| 3 | Highest source word, at `$6009` | `$A509` |
| 4 | First step back, at `$600A` | `$A508` |
| 5 | Last word, at `$600F` | `$A503` |

## Writes during the two halves of a word

Tests 20 and 21 queue 32 words in row 223. Each trial writes `$80` to the low byte of SOUR or DESR during the copy, starting at cycle 600 and moving one CPU cycle later each time. This redirects the source to `$5080` or the destination to `$6080`. The ROM checks all 32 words at each destination, including the words that should stay zero. GOT is the number of words copied before the change, in hex. `$20` means the write was lost and all 32 words used the old addresses. `$FF` means the data did not form a valid sequence.

The CPU advances three master clocks per step, visiting every position of the word. A write between reading an address and putting its incremented value back is lost. See [the two halves of a word](../docs/huc6270.md#104-the-two-halves-of-a-word). In mode 0 the three lost writes have circular gaps of 5, 5 and 6 cycles, and the four of the second timing 1, 5, 5 and 5. The destination pattern is eight steps away from the source pattern.

A, B and C are the three power-on alignments. Test 10 finds the alignment and the timing, and tests 20, 21 and 22 must agree with both in every sample. With the extra clock, A uses the column B, B uses the column C, and C uses the column A one cycle earlier. If test 10 fails, correct it first. A pass means that the emulator agrees with one of the two timings, and not that it is the right one for the console that it emulates.

If the number of lost writes is wrong, look at the length of the interval where the VDC writes over the CPU. If the number is right and a sample is wrong, look at the place of that interval in the word, and at the distance between the one of the source and the one of the destination.

The tables have the first timing. With the second timing each register loses one write more, and a small table after each one has the samples that change to `$20`. All the others are the same.

**20 – LOST WRITES** checks 16 positions of each address register. A write is lost in 3 of the 16 master clocks of a word, or in 4 with the second timing.

| # | Register and CPU cycle | A | B | C |
|---|---|---|---|---|
| 1 | Lost writes to SOUR | `$03` | `$03` | `$03` |
| 2 | Lost writes to DESR | `$03` | `$03` | `$03` |
| 3–4 | SOUR at 600–601 | `$09` | `$09` | `$09` |
| 5 | SOUR at 602 | `$20` | `$20` | `$20` |
| 6–9 | SOUR at 603–606 | `$0A` | `$0A` | `$0A` |
| 10 | SOUR at 607 | `$0A` | `$20` | `$20` |
| 11 | SOUR at 608 | `$20` | `$0B` | `$0B` |
| 12–14 | SOUR at 609–611 | `$0B` | `$0B` | `$0B` |
| 15 | SOUR at 612 | `$0B` | `$0B` | `$20` |
| 16 | SOUR at 613 | `$20` | `$20` | `$0C` |
| 17–18 | SOUR at 614–615 | `$0C` | `$0C` | `$0C` |
| 19 | DESR at 600 | `$20` | `$09` | `$09` |
| 20–22 | DESR at 601–603 | `$09` | `$09` | `$09` |
| 23 | DESR at 604 | `$09` | `$09` | `$20` |
| 24 | DESR at 605 | `$20` | `$20` | `$0A` |
| 25–28 | DESR at 606–609 | `$0A` | `$0A` | `$0A` |
| 29 | DESR at 610 | `$20` | `$20` | `$20` |
| 30–33 | DESR at 611–614 | `$0B` | `$0B` | `$0B` |
| 34 | DESR at 615 | `$0B` | `$20` | `$20` |

| With the second timing | A | B | C |
|---|---|---|---|
| Checks 1–2, lost writes | `$04` | `$04` | `$04` |
| SOUR is also lost at | 603 | 608 | 613 |
| DESR is also lost at | 611 | 600 | 605 |

**21 – MODE 3 WRITES** checks 32 positions of each address register. A write is lost in 11 of the 32 master clocks of a word, or in 12 with the second timing.

| # | Register and CPU cycle | A | B | C |
|---|---|---|---|---|
| 1 | Lost writes to SOUR | `$0B` | `$0B` | `$0B` |
| 2 | Lost writes to DESR | `$0B` | `$0B` | `$0B` |
| 3 | SOUR at 600 | `$20` | `$05` | `$05` |
| 4–9 | SOUR at 601–606 | `$05` | `$05` | `$05` |
| 10 | SOUR at 607 | `$05` | `$20` | `$20` |
| 11–13 | SOUR at 608–610 | `$20` | `$20` | `$20` |
| 14–20 | SOUR at 611–617 | `$06` | `$06` | `$06` |
| 21–23 | SOUR at 618–620 | `$20` | `$20` | `$20` |
| 24 | SOUR at 621 | `$20` | `$20` | `$07` |
| 25–30 | SOUR at 622–627 | `$07` | `$07` | `$07` |
| 31 | SOUR at 628 | `$07` | `$07` | `$20` |
| 32–34 | SOUR at 629–631 | `$20` | `$20` | `$20` |
| 35–36 | DESR at 600–601 | `$04` | `$04` | `$04` |
| 37–39 | DESR at 602–604 | `$20` | `$20` | `$20` |
| 40 | DESR at 605 | `$20` | `$20` | `$05` |
| 41–46 | DESR at 606–611 | `$05` | `$05` | `$05` |
| 47 | DESR at 612 | `$05` | `$05` | `$20` |
| 48–50 | DESR at 613–615 | `$20` | `$20` | `$20` |
| 51 | DESR at 616 | `$20` | `$06` | `$06` |
| 52–57 | DESR at 617–622 | `$06` | `$06` | `$06` |
| 58 | DESR at 623 | `$06` | `$20` | `$20` |
| 59–61 | DESR at 624–626 | `$20` | `$20` | `$20` |
| 62–66 | DESR at 627–631 | `$07` | `$07` | `$07` |

| With the second timing | A | B | C |
|---|---|---|---|
| Checks 1–2, lost writes | `$0C` | `$0C` | `$0C` |
| SOUR is also lost at | 611 | 600 | 621 |
| DESR is also lost at | 627 | 616 | 605 |

**22 – LENR WRITES** queues 32 words and writes 11 to the low byte of LENR, from the cycle 597, one cycle later in each of the 16 copies. GOT is the number of words of the copy, in hex. `$20` means the write was lost. If it is kept, the copy has the words that were done and 12 more. A write is lost in 11 of the 16 master clocks of a word, or in 12 with the second timing. `$FF` means the data did not form a valid sequence, or that there was a word too many.

| # | CPU cycle | A | B | C |
|---|---|---|---|---|
| 1 | Lost writes | `$0B` | `$0B` | `$0B` |
| 2–4 | 597–599 | `$20` | `$20` | `$20` |
| 5 | 600 | `$20` | `$15` | `$15` |
| 6 | 601 | `$15` | `$15` | `$15` |
| 7–9 | 602–604 | `$20` | `$20` | `$20` |
| 10 | 605 | `$20` | `$20` | `$16` |
| 11 | 606 | `$16` | `$16` | `$16` |
| 12 | 607 | `$16` | `$20` | `$20` |
| 13–15 | 608–610 | `$20` | `$20` | `$20` |
| 16 | 611 | `$17` | `$17` | `$17` |
| 17 | 612 | `$17` | `$17` | `$20` |

| With the second timing | A | B | C |
|---|---|---|---|
| Check 1, lost writes | `$0C` | `$0C` | `$0C` |
| LENR is also lost at | 611 | 600 | 605 |
