# dma

The source at VRAM word `$5000` holds `$A500` through `$A5FF`. The destination at `$6000` starts clear. Times are fast CPU cycles from the raster interrupt for the named row. The default picture is 256 × 224 in a 262-line frame.

Tests 20–22 use the alignment and timing selected by LENR IN COPY. Resolve a failure there before interpreting individual address writes.

## Transfer results and timing

### 1. COPY

The test copies four words from `$5000` to `$6001` with both addresses increasing. It checks every copied word and the zero words on both sides. An extra word at `$6005` suggests that LENR is off by one. A change at `$6000` means the copy ignored the starting address in DESR.

| # | Check | Expected |
|---|---|---|
| 1–4 | Read `$6001` through `$6004`, in order | `$A500`, `$A501`, `$A502`, `$A503` |
| 5–6 | Words just before and after the copy, `$6000` and `$6005` | `$0000` each |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_copy`](dma.asm#L98)

### 2. ZERO LENGTH

Writing zero to LENR must copy exactly one word because the transfer length is LENR + 1. The test checks `$6000` for the first source word and `$6001` for its original zero.

If the first word is missing, the emulator treats zero as an empty transfer. If the second word changes, the copy did not stop after one word.

| # | Check | Expected |
|---|---|---|
| 1 | First destination word | `$A500` |
| 2 | Second destination word | `$0000` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_zero`](dma.asm#L110)

### 3. DIRECTIONS

DCR bit 2 makes the source address count down and bit 3 does the same for the destination. The test copies four words with each bit alone and then with both, and reads the first and fourth destination words.

A correct first word with a wrong fourth word points to the address step. If only the combined case fails, check whether the two direction bits work independently.

| # | Check | Expected |
|---|---|---|
| 1–2 | Source down, destination up. Read `$6000` and `$6003` | `$A507`, `$A504` |
| 3–4 | Source up, destination down. Read `$600B` and `$6008` | `$A500`, `$A503` |
| 5–6 | Both down. Read `$6013` and `$6010` | `$A507`, `$A504` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_directions`](dma.asm#L118)

### 4. OVERLAP

The destination starts one word above the source. The eight-word blocks share seven words. The forward copy reads words that it has already overwritten, so `$A500` spreads through the block. The backward copy reads each word before replacing it and preserves the sequence.

If the forward copy also preserves the original data, the emulator probably buffers the whole block instead of copying word by word. The checks next to each block also catch a wrong length.

| # | Check | Expected |
|---|---|---|
| 1–3 | Forward from `$5000` to `$5001`. Read `$5001`, `$5002` and `$5008` | `$A500` each |
| 4 | Word after the block at `$5009` | `$A509` |
| 5–6 | Backward from `$5017` to `$5018`. Read `$5018` and `$5011` | `$A517`, `$A510` |
| 7 | Word before the destination at `$5010` | `$A510` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_overlap`](dma.asm#L137)

### 5. NEXT COPY

The first transfer copies four words. The second writes only LENR, so it must continue at `$5004` and `$6004` with the addresses left in SOUR and DESR.

If `$6004` stays zero after the second copy, the emulator probably restored the original addresses. The word at `$6008` checks that the second copy also stops after four words.

| # | Check | Expected |
|---|---|---|
| 1–2 | After the first copy, read `$6003` and `$6004` | `$A503`, `$0000` |
| 3–4 | After the second, read `$6004` and `$6007` | `$A504`, `$A507` |
| 5 | Word after both copies at `$6008` | `$0000` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_next`](dma.asm#L153)

### 6. INTERRUPT

Two four-word copies run during vertical blank, first with DCR bit 1 clear and then with it set. The first must leave status bit 4 clear. The second must set that bit and request IRQ1.

Reading the VDC status must clear both the completion bit and the request. If IRQ1 stays set after that read, check the acknowledgment path instead of the transfer.

| # | Check | Expected |
|---|---|---|
| 1 | Disabled, bit 4 of VDC status | `$00` |
| 2 | Enabled, IRQ1 in `$1403` | `$02` |
| 3 | Completion bit in VDC status | `$10` |
| 4 | IRQ1 after that status read | `$00` |
| 5 | Completion bit on a second read | `$00` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_interrupt`](dma.asm#L166)

### 7. WAIT FOR BLANK

With the background enabled, the CPU requests four words in row 100 and enables the completion interrupt. After a delay of 200 cycles, the completion bit and first destination word must still be zero.

The words must appear after vertical blank begins. An early copy means the emulator allows VRAM DMA during a normal picture.

| # | Check | Expected |
|---|---|---|
| 1 | Completion bit after 200 cycles of delay | `$00` |
| 2 | First destination word during the picture | `$0000` |
| 3–4 | First and fourth words after vertical blank | `$A500`, `$A503` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_blank`](dma.asm#L191)

### 8. BURST MODE

The test disables both layers for more than a complete frame and repeats row 100 request from WAIT FOR BLANK.

In burst mode the four words must be copied during the picture and set the completion bit within the 200-cycle delay. If the words are still zero, check that the VDC entered burst mode and that DMA can use the display rows.

| # | Check | Expected |
|---|---|---|
| 1–2 | First and fourth words before vertical blank | `$A500`, `$A503` |
| 3 | Completion bit after 200 cycles of delay | `$10` |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_burst`](dma.asm#L202)

### 9. PENDING CHANGE

The CPU requests eight words in row 100, where the copy must wait for vertical blank. Before then it changes SOUR to `$5007`, DESR to `$6010`, the source direction to down, and the low byte of LENR to 3.

The transfer must use all four new settings. Data at `$6000` means the original destination was latched with the request. Data at `$6014` means the original length was latched.

| # | Check | Expected |
|---|---|---|
| 1 | Original destination at `$6000` | `$0000` |
| 2–3 | First and fourth words at `$6010` and `$6013` | `$A507`, `$A504` |
| 4 | Fifth word at `$6014` | `$0000` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_pending`](dma.asm#L224)

### 10. LENR IN COPY

This test changes LENR while a copy is running and identifies the timing used by tests 20 to 22. Copies of one and three words give the power-on alignment A, B or C. A write to SOUR detects CPU writes that reach the VDC one master clock late, shown as `+`.

Twelve LENR writes, 15 clocks apart, then change a 64-word copy because LENR is its live counter. The word count selects timing `1`, or timing `2` when the VDC writes the counter back one clock later, as observed on a PC Engine Duo. The last two checks measure the matching request limit.

Read the suffix as alignment (A, B or C), timing (1 or 2), then an optional `+`. The alignments put the next CPU boundary 1, 2 or 3 master clocks after the raster request. For example, `B1+` means a two-clock offset, the first timing and the extra clock on writes.

| # | Check | A | B | C |
|---|---|---|---|---|
| 1 | Interrupt of a copy of 1 word, in cycles as in test 13 | 561 | 561 | 560 |
| 2 | Interrupt of a copy of 3 words | 572 | 571 | 571 |
| 3 | Write `$80` to the low byte of SOUR at 607, 612 or 601, as in the test 20. Words before the change | `$0A` | `$0B` | `$09` |
| 3 | The same with the extra clock | `$20` | `$20` | `$20` |
| 4 | Enter at 200, 205 or 210. The first of twelve LENR low writes of 7 ends at 620, 625 or 630 and the last at 675, 680 or 685. Words of the copy, in hex, with the first timing | `$1F` | `$20` | `$21` |
| 4 | The same with the second timing | `$1E` | `$1F` | `$20` |
| 5 | Read `$603F` after vertical blank | `$0000` | `$0000` | `$0000` |
| 6–7 | Write 1 to the high byte. Read `$603F` and `$6080` | `$A53F`, `$A580` | `$A53F`, `$A580` | `$A53F`, `$A580` |
| 8 | Interrupt of a copy of 8 words requested in the vertical blank. The code starts at 537, 542 or 547 | 646 | 651 | 656 |
| 9 | The same with a start 5 cycles later, with the first timing | 652 | 657 | 662 |
| 9 | The same with the second timing | 646 | 651 | 656 |

With `+`, start checks 4, 8 and 9 five cycles later. Add one word to check 4 and six cycles to check 8. Add five cycles to check 9 for timing 1 or six for timing 2.

In check 3, GOT is `$FF` if the data did not form a valid sequence. If GOT is not one of the two values of the column, EXP shows the one without the extra clock.

In check 4, GOT is `$FF` if the data did not form a valid sequence, or if the copy did not stop. If GOT is not one of the two correct values, EXP shows the one of the first timing.

If check 1 or 2 fails, look at the start of the vertical blank, the duration of a word and the completion interrupt. The two results together must be one of the columns, so 560 and 572 is an error.

Checks 8 and 9 look at the last clock when a request in the vertical blank can use a word. In check 8 the request is one clock late for a word with the second timing, and two clocks late with the first one, so both use the next word.

In check 9 the request ends in the clock that only the second timing accepts. If check 9 gives the value of the other timing, see if the emulator mixes both.

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_length`](dma.asm#L330)

### 11. LENR AFTER

After a copy ends, its LENR counter is `$FFFF`. The test first writes only the low byte and checks that no copy starts. It then copies four words and writes `$00` only to the high byte, which makes LENR `$00FF` and requests 256 more words.

The second copy must end at `$6103`. If it copies only four words, the emulator kept the programmed length instead of using LENR as a live counter.

| # | Check | Expected |
|---|---|---|
| 1 | A write of only the low byte, before the copies, asks for nothing. First word, at `$6000` | `$0000` |
| 2 | Fifth word after the first copy, at `$6004` | `$0000` |
| 3–4 | First and last words of the second copy, at `$6004` and `$6103` | `$A504`, `$1234` |
| 5 | Word after it, at `$6104` | `$0000` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_after`](dma.asm#L505)

### 12. CPU ACCESS

During a 128-word DMA in vertical blank, the CPU writes two words through VWR. The VDC can hold the first request, but the CPU must stall on the second until the DMA releases VRAM and the first write finishes.

Status bit 6 must ignore the DMA itself and show only the pending CPU request. If the bit is set in the first status sample, the emulator reports DMA as a CPU access. A missing word points to the pending write or the stall.

| # | Check | Expected |
|---|---|---|
| 1–2 | CPU writes at `$6080` and `$6081` | `$1234`, `$5678` |
| 3 | Last DMA word at `$607F` | `$A57F` |
| 4 | BSY during DMA alone | `$00` |
| 5 | BSY after the CPU submits its first word | `$40` |
| 6 | BSY after both CPU writes finish | `$00` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_cpu`](dma.asm#L529)

### 13. WORD TIME

Each copy is requested in row 223 and starts when vertical blank begins. The result is the CPU cycle of its completion interrupt. In mode 0 a word takes four dots, or 16 master clocks, and each horizontal sync crossed adds 21 clocks.

The chosen lengths give the same cycle in all three power-on alignments. A constant error points to the start of blank or the interrupt. An error that grows with length points to the word time, and one only at 128 and 512 words points to the sync delay.

| # | Check | Expected |
|---|---|---|
| 1 | 2 words | 566 |
| 2 | 8 words | 598 |
| 3 | 32 words | 726 |
| 4 | 128 words, crossing one horizontal sync | 1245 |
| 5 | 512 words, crossing six horizontal syncs | 3328 |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_time`](dma.asm#L573)

### 14. MODE 3 TIME

This test repeats WORD TIME with MWR access mode 3, where each word takes eight dots, or 32 master clocks. Each length is half of one used in mode 0, so the expected cycles match that test.

If the longer copies finish far too early, the emulator probably still uses four dots per word. If WORD TIME passes and only the longest results fail here, check the horizontal sync delay in mode 3.

| # | Check | Expected |
|---|---|---|
| 1 | 1 word | 566 |
| 2 | 16 words | 726 |
| 3 | 64 words | 1245 |
| 4 | 256 words | 3328 |

For tests 13 and 14, the zero-word intercept is 1666 master clocks from the raster request. Add 16 or 32 clocks per word and 21 per crossed horizontal sync, then divide by 3.

A result of 273 is the earliest time the observer can report. Check for a copy that started during the picture. NONE means the NOP stream ended without an interrupt.

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_time3`](dma.asm#L583)

### 15. LAST SLOT

The CPU requests one word on line 261, just before row 0. A request that ends at cycle 450 can still use the last word slot. A new trial that ends at cycle 452 is too late and must copy nothing.

The model places the deadline 1219 master clocks from horizontal sync, between the two writes in every alignment. If the late word appears after the next vertical blank, the emulator kept a request that the VDC loses.

| # | Check | Expected |
|---|---|---|
| 1 | LENR high byte ends at 450. Read `$6000` | `$A500` |
| 2 | New trial at 452. Read `$6000` | `$0000` |
| 3 | Read it again after vertical blank | `$0000` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_slot`](dma.asm#L594)

### 16. LAST WORD

A four-word request ends at cycle 432 of line 261, when exactly four word starts remain before the display. The fourth word must finish and set the completion bit even though the display is about to begin.

If that word or bit is missing, the emulator probably stops a word that has already started. The fifth destination word must remain zero.

| # | Check | Expected |
|---|---|---|
| 1–2 | Fourth and fifth words | `$A503`, `$0000` |
| 3 | Completion bit | `$10` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_last`](dma.asm#L609)

### 17. CANCEL

This test makes the LAST WORD request with five words instead of four. The display cancels the fifth word, so the copy gives no completion flag and does not resume in the next vertical blank.

SOUR and DESR must still point to the first word that was not copied. A later two-word request that writes only LENR checks those addresses. If it does not begin with `$A504`, look at how cancellation updates them.

| # | Check | Expected |
|---|---|---|
| 1–2 | Fourth and fifth words | `$A503`, `$0000` |
| 3 | Completion bit | `$00` |
| 4 | Fifth word after the next vertical blank | `$0000` |
| 5–6 | Write only LENR for two more words. Read `$6004` and `$6005` | `$A504`, `$A505` |
| 7 | Word at `$6006` | `$0000` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_cancel`](dma.asm#L626)

### 18. LOST REQUEST

The start of the display cancels a 32-word copy after four words. A new four-word request at cycle 469, only 47–49 master clocks later, must be lost even after the next vertical blank.

In a second trial, the new request at cycle 647 must wait for that blank and continue at `$6004`. If the early request copies data, the emulator clears the canceled transfer too soon. The test does not locate the exact end of the lost interval.

| # | Check | Expected |
|---|---|---|
| 1–2 | Early request, fourth and fifth words during the picture | `$A503`, `$0000` |
| 3–4 | After vertical blank, read `$6004` and `$6007` | `$0000` each |
| 5 | Late request, fifth word during the picture | `$0000` |
| 6–7 | After vertical blank, read `$6004` and `$6007` | `$A504`, `$A507` |
| 8 | Word after the new copy at `$6008` | `$0000` |

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [`test_request`](dma.asm#L650)

### 19. LIVE DIRECTION

A 16-word copy starts in vertical blank with both addresses increasing. At cycle 600 the CPU sets DCR bit 2, so the source must turn back after `$5009` while the destination keeps increasing.

If the last word is `$A50F`, the emulator latched the direction when the copy started. A turn at another word points to the DMA start time or the point where DCR affects the source step.

| # | Check | Expected |
|---|---|---|
| 1–2 | Read `$6000` and `$6008` before the turn in the data | `$A500`, `$A508` |
| 3 | Highest source word, at `$6009` | `$A509` |
| 4 | First step back, at `$600A` | `$A508` |
| 5 | Last word, at `$600F` | `$A503` |

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_direction`](dma.asm#L678)

## Writes during the two halves of a word

Tests 20 and 21 queue 32 words in row 223. Each trial writes `$80` to the low byte of SOUR or DESR during the copy, starting at cycle 600 (599 for `C+`) and moving one CPU cycle later each time. This redirects the source to `$5080` or the destination to `$6080`.

The ROM checks all 32 words at each destination, including the words that should stay zero. GOT is the number of words copied before the change, in hex. `$20` means the write was lost and all 32 words used the old addresses. `$FF` means the data did not form a valid sequence.

The CPU advances three master clocks per step, visiting every position of the word. A write between reading an address and putting its incremented value back is lost.

In mode 0 the three lost writes have circular gaps of 5, 5 and 6 cycles, and the four of the second timing 1, 5, 5 and 5. The destination pattern is offset from the source by eight steps in mode 0 and sixteen in mode 3.

A, B and C are the three power-on alignments. Test 10 finds the alignment and the timing, and tests 20, 21 and 22 must agree with both in every sample. With the extra clock, A uses the column B, B uses the column C, and C uses the column A one cycle earlier.

If test 10 fails, correct it first. A pass means that the emulator agrees with one of the two timings, and not that it is the right one for the console that it emulates.

If the number of lost writes is wrong, look at the length of the interval where the VDC writes over the CPU. If the number is right and a sample is wrong, look at the place of that interval in the word, and at the distance between the one of the source and the one of the destination.

The tables have the first timing. With the second timing each register loses one write more, and a small table after each one has the samples that change to `$20`. All the others are the same.

### 20. LOST WRITES

Each trial starts a 32-word copy in mode 0 and writes `$80` to the low byte of SOUR or DESR. Sixteen starts, one CPU cycle apart, cover all 16 master clocks of a word. A kept write redirects the following words.

A write between the VDC taking an address and storing the next one is lost, and GOT shows `$20`. Each register loses three positions, or four with the second timing. A wrong count points to the length of this interval. A correct count with wrong samples points to its place in the word.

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

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_writes`](dma.asm#L705)

### 21. MODE 3 WRITES

This test repeats LOST WRITES in mode 3, where a word lasts 32 master clocks, with 32 starts for each address register. The interval between taking an address and storing the next one is longer, so 11 writes to each register are lost, or 12 with the second timing.

If LOST WRITES passes and this test loses only three or four, the emulator probably did not extend the interval for mode 3. If the count is right, compare the SOUR and DESR positions separately.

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

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_writes3`](dma.asm#L718)

### 22. LENR WRITES

Each trial queues 32 words in mode 0 and writes 11 to the low byte of LENR during the copy. The first write ends at cycle 597 (596 for `C+`), and 16 consecutive starts cover every position of a word. A kept write leaves 12 more words to copy. A lost write leaves the length at `$20`.

The VDC holds the counter for most of the word, so 11 writes are lost, or 12 with the second timing. If only three or four are lost, the emulator probably uses the shorter SOUR and DESR interval. `$FF` means a broken sequence or a copy that is too long.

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

[Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) · [`test_lengths`](dma.asm#L951)
