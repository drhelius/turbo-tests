# SATB — When the video controller loads sprites

Games describe sprites in video memory (VRAM). The HuC6270 video display controller (VDC) draws from its own [sprite attribute table](https://github.com/drhelius/turbo-tests/wiki/SATB#manual-and-automatic-transfers), a copy of 64 entries of four words each. Editing a sprite in VRAM can therefore leave it on screen for another frame, or indefinitely if the game never requests a new transfer.

The CPU cannot read back the internal table directly. The ROM makes its contents visible through a [collision](https://github.com/drhelius/turbo-tests/wiki/Collision#pixels-that-collide). At VRAM word address `$4000`, sprites 0 and 1 each have one opaque pixel at screen position (64, 32). When the VDC draws that pair it sets status bit 0.

An empty list at `$4100` leaves the bit clear. For example, clearing sprite 0's Y coordinate in VRAM moves it above the picture. A collision after that edit means the old position was still in use. The ROM reads this flag even when the sprite colors blend into the background.

The screen shows the first failed check under `#`, the observed value under `GOT` and the expected value under `EXP`. Values beginning with `$` are hexadecimal. If the pair never collides, verify sprite 0 collision detection and its status flag before using collision results to diagnose transfers.

## Which list reaches the screen?

The source register (DVSSR) holds a VRAM word address. The transfer control register (DCR) selects whether the VDC repeats the transfer at each vertical blank, the interval between pictures. The ROM enables sprite display and collision reporting, clears old flags and gives the beam 46,000 fast CPU cycles to pass row 32 before reading bit 0.

### 1. MANUAL

**Can the CPU replace the entire list?**

With automatic transfers off, the CPU writes both bytes of DVSSR to select the pair, then repeats the operation with the empty list. It allows two vertical blanks for each load. A collision that survives the second load suggests the old internal entries remained active.

| # | List selected by the CPU | Collision bit |
|---|---|---|
| 1 | Pair at `$4000` | `$01` |
| 2 | Empty list at `$4100` | `$00` |

### 2. DVSSR BYTES

**Which byte of the address requests a transfer?**

The initial list starts at `$4004`, four words past sprite 0, so only one pixel remains. The CPU changes the low byte to point to the full pair, then rewrites the unchanged high byte. It reverses the change in the same two steps.

Only the high byte should trigger a load, even when its value stays the same. A change one check too early implicates the low byte. A missing change suggests the VDC failed to keep the new low byte or ignored the repeated high byte.

| # | Byte written to DVSSR | Collision bit |
|---|---|---|
| 1 | Low `$00`, address now `$4000` | `$00` |
| 2 | High `$40`, load the pair | `$01` |
| 3 | Low `$04`, address now `$4004` | `$01` |
| 4 | High `$40`, load the single sprite | `$00` |

### 3. ONE SHOT

**How long does a manual transfer last?**

After loading the pair once, the CPU clears sprite 0's Y word in VRAM and lets two vertical blanks pass. Only a fresh write to DVSSR should remove the collision. Losing it sooner is consistent with drawing directly from VRAM or repeating a manual transfer.

| # | State when the picture is drawn | Collision bit |
|---|---|---|
| 1 | Original pair loaded | `$01` |
| 2 | Y cleared in VRAM, no new request | `$01` |
| 3 | Edited list loaded by a second request | `$00` |

### 4. AUTOMATIC

**Does automatic refresh pick up every edit on the very next picture?**

The CPU sets DCR bit 4, selects the pair once, then clears and restores sprite 0's Y word without touching DVSSR again. The stored Y value is 96 because screen row 32 has an offset of 64 in the table.

After each step the ROM waits for just one vertical blank and samples the picture that follows it. A refresh delayed by a frame would leave the previous result at that check. `SYNC` here can mean the wait for the blank flag timed out.

| # | VRAM contents before the next blank | Collision bit |
|---|---|---|
| 1 | Pair with Y = 96 | `$01` |
| 2 | Y = 0 | `$00` |
| 3 | Y = 96 again | `$01` |

### 5. LAST ENTRY

**Does the transfer include the final word?**

The ROM leaves sprite 0 alone, adds a matching sprite in entry 63, then flips that last sprite horizontally. It requests a fresh load at each step. The flip bit lives in word 255 and moves the single pixel to the opposite edge of the sprite. If only check 3 fails, check both the transfer length and horizontal flipping.

| # | List after each manual load | Collision bit |
|---|---|---|
| 1 | Sprite 0 alone | `$00` |
| 2 | Sprites 0 and 63 overlap | `$01` |
| 3 | Sprite 63 flipped by writing `$0880` to word 255 | `$00` |

## What the CPU can observe

The next two cases use the empty sprite list at `$7F00`. They separate the signal that a transfer finished from the signal that a CPU access is waiting for VRAM.

### 6. INTERRUPT

**Does completion raise an interrupt only when enabled?**

The CPU requests a manual load with DCR bit 0 clear, then another with it set. Each time it waits slightly longer than a frame. Only the second load should set VDC status bit 3 and the video interrupt request (IRQ1) in the CPU's request register at `$1403`.

Reading status acknowledges the interrupt. A request still present immediately afterward suggests an acknowledgment problem. A fresh flag a frame later suggests the load repeated.

| # | What the CPU reads | Expected |
|---|---|---|
| 1 | Completion bit with reporting disabled | `$00` |
| 2 | IRQ1 with reporting enabled | `$02` |
| 3 | VDC status, acknowledging the load | `$08` |
| 4–5 | IRQ1, then VDC status again | `$00` each |
| 6 | VDC status another frame later | `$00` |

### 7. CPU ACCESS

**What makes the busy bit come on during a table load?**

The CPU clears word `$6000`, requests a table load in the last visible row and waits 500 cycles. It reads status, writes `$ABCD` through the VRAM write register (VWR), reads status again and waits another 1,400 cycles before its last sample.

The table owns VRAM, but status bit 6 reports a pending CPU request. It should appear only after the write. Reading the word back catches an implementation that clears the bit and drops the waiting write.

| # | Sample | Expected |
|---|---|---|
| 1 | Status during the table load alone | `$00` |
| 2 | Status after submitting the word | `$40` |
| 3 | Status after the load and write finish | `$00` |
| 4 | Word at `$6000` | `$ABCD` |

## How long the transfer takes

For the rest of the guide, cycle 0 is the first fast CPU boundary after the raster request for row 223, the last visible row. Each line lasts 455 fast CPU cycles. A cycle lasts three master clocks. The counts continue across lines. They include the wait for blanking and the delay before the CPU takes the completion interrupt.

The timing code starts at cycle 200. It runs twice, shifting entry into a stream of two-cycle no-operation instructions by one cycle to resolve odd times. `NONE` means the stream ended without an interrupt. Resolve a raster synchronization error (`SYNC`) before interpreting cycle counts. Ranges include both ends.

A dot is one pixel time. The ROM changes the dot clock and adjusts the horizontal timing registers (HSR and HDR) together.

| Picture width | Master clocks per dot | HSR | HDR |
|---|---|---|---|
| 256 pixels | 4 | `$0202` | `$031F` |
| 352 pixels | 3 | `$0303` | `$062B` |
| 512 pixels | 2 | `$0B02` | `$053F` |

For the usual 256-pixel display, the raster request is 135 master clocks before the next horizontal sync. Cycle 0 begins one to three clocks after the request. To locate fast cycle `t` from that sync, use `3 × t + alignment − 135` and subtract 1365 for each further line.

At 352 and 512 pixels replace 135 with 105 and 93 respectively. The alignment can change at power-on and move a result by one CPU cycle.

Bits 0–1 of the memory width register (MWR) select the VRAM access mode. The VDC transfers one word in four active dots in mode 0 and eight in mode 3. The schedule pauses around horizontal sync, so elapsed clocks also depend on how many line boundaries the transfer crosses.

The first time column gives the [vertical blank request](https://github.com/drhelius/turbo-tests/wiki/SATB#start-of-the-transfer) in master clocks from horizontal sync on the first blank line. The mode columns count master clocks from that request until the table completion request appears in `$1403`. The ROM reports CPU cycles from the earlier raster reference.

| Picture width | Blank request from sync | Mode 0 interval | Mode 3 interval |
|---|---:|---:|---:|
| 256 pixels | 164 | 4161 | 8320 |
| 352 pixels | 172 | 3116 | 6230 |
| 512 pixels | 227 | 2054 | 4112 |

### 8. TIME 256

**Do manual and automatic loads finish together?**

At 256 pixels the ROM requests one manual load, then times a repeating load by enabling its interrupt before blanking. In VRAM access mode 0 the 256 words take four dots each. At four clocks per dot that gives 4,096 master clocks. At this width each line supplies 336 active dots.

The 1024 dots of data cross three line boundaries, each adding a 21-clock pause. The [completion rule](https://github.com/drhelius/turbo-tests/wiki/SATB#completion) adds four active dots in mode 0. That gives 63 clocks for the pauses and 16 for completion.

The first word position is at clock 150, **14 clocks before** the vertical blank interrupt edge at 164. The interval in the table is therefore `4096 + 63 + 16 − 14 = 4161`. From the row 223 raster request, the total is `(135 + 1365 + 164 + 4161) / 3 = 1941⅔` fast cycles. The alignment determines which whole cycle the ROM reports.

Both requests should use the same transfer interval. If both times are off by the same amount, check the start of blanking, word time and sync pauses. A difference limited to check 3 points to how the automatic load starts. Only the manual run has a separate status check.

| # | Observation | Expected |
|---|---|---|
| 1 | Manual completion cycle | 1941–1942 |
| 2 | VDC status in the interrupt handler | `$08` |
| 3 | Automatic completion cycle | 1941–1942 |

### 9. TIME 352

**Does a faster dot clock shorten the load?**

The CPU requests a manual transfer in mode 0 at 352 pixels. Each word now takes 12 master clocks. From the raster request the result is `(105 + 1365 + 172 + 3116) / 3 = 1586` cycles. A completion near cycle 1941 would suggest that the transfer still runs at the 256-pixel rate.

| # | Observation at 352 pixels | Expected |
|---|---|---|
| 1 | Completion cycle | 1586 |
| 2 | VDC status in the handler | `$08` |

### 10. TIME 512

**Does timing follow the fastest dot clock as well?**

At 512 pixels the same manual load takes eight master clocks per word. The pauses around horizontal sync are also shorter. If only this width fails by a few cycles, check those pauses and the start of blanking before changing the word rate.

| # | Observation at 512 pixels | Expected |
|---|---|---|
| 1 | Completion cycle | 1246–1247 |
| 2 | VDC status in the handler | `$08` |

### 11. MODE 3

**Does VRAM access mode change the length of each word?**

The CPU selects mode 3 in the memory width register (MWR), waits for it to take effect and requests a manual load at each width. Each word now takes eight dots. The transfer itself takes roughly twice as long, while the initial wait for blanking hardly changes. Results close to tests 8–10 suggest that the VDC ignored the mode.

At 256 pixels the request falls exactly 3328 cycles after the raster request. The CPU can recognize it one clock later, which can move the result to 3329.

| # | Picture width | Completion cycle, then VDC status |
|---|---|---|
| 1–2 | 256 pixels | 3328–3329, `$08` |
| 3–4 | 352 pixels | 2624, `$08` |
| 5–6 | 512 pixels | 1932–1933, `$08` |

## Three decisions at the start of blanking

At 256 pixels in mode 0 the [manual request](https://github.com/drhelius/turbo-tests/wiki/SATB#write-deadlines) must arrive by clock 140 of the first blank line. A CPU write to the list in VRAM can still catch the last free slot through clock 145. A change to the source address in DVSSR can arrive as late as 170 in the model.

The next cases move one write across each deadline. The cycle marks the end of the high-byte instruction. For example, cycle 545 is 90 cycles past the next line’s raster reference, at clock 136–138 from sync. Cycle 547 is at 142–144, past the request deadline but still in time to edit the list.

### 12. REQUEST LIMIT

**Can a late manual request survive until the next blank?**

The CPU writes DVSSR and waits 1,800 cycles before reading status. That is long enough for an accepted load to finish in the current blank. A write at 545 still qualifies. At 547 it must wait a frame. The ROM checks that same request again before trying a new one at 600. A missing flag one frame later suggests the VDC discarded the late request.

| # | DVSSR write and observation | VDC status |
|---|---|---|
| 1–2 | Cycles 500 and 545, current blank | `$08` each |
| 3 | Cycle 547, current blank | `$00` |
| 4 | Same request one frame later | `$08` |
| 5 | Cycle 600, current blank | `$00` |

### 13. ADDRESS LIMIT

**When does an automatic load choose its source address?**

With a load due anyway, the CPU changes DVSSR from the pair to the empty list. It checks collision in the first picture after the write. Even cycle 555 can still change this load, ten cycles beyond the successful manual request in test 12.

The model places the limit at master clock 170 from sync. Cycle 555 ends at 166–168 and cycle 557 at 172–174. If the pair still collides at 555, the emulator may be choosing the address when it accepts the request.

| # | Switch to `$4100` | Collision bit |
|---|---|---|
| 1–2 | Cycles 500 and 555 | `$00` each |
| 3–4 | Cycles 557 and 600 | `$01` each |

### 14. TABLE LIMIT

**Can the CPU edit a later sprite while earlier entries are being copied?**

Each trial pairs sprite 0 with one other sprite. The CPU clears the Y word of one member through VWR just as the automatic load begins. Cycle 547 still lets the edit reach VRAM. At 549 the CPU request has to wait for the table transfer, so the old pair collides in that picture.

The last CPU slot closes at clock 145 from sync. Cycle 547 ends at 142–144 and cycle 549 at 148–150. All three entries should have the same cutoff. A late edit that succeeds only for entry 31 or 63 suggests that CPU writes can slip between table words.

| # | Y word cleared | Collision bit for edits at 547, then 549 |
|---|---|---|
| 1–2 | Sprite 0, paired with 1 | `$00`, `$01` |
| 3–4 | Sprite 31, paired with 0 | `$00`, `$01` |
| 5–6 | Sprite 63, paired with 0 | `$00`, `$01` |

## When two transfers compete

The VDC can also copy words from one part of VRAM to another by direct memory access (DMA). Both operations need the same memory. Status bit 3 (`$08`) signals a table load and bit 4 (`$10`) signals a VRAM copy when their respective interrupts are enabled.

### 15. TABLE FIRST

**Which transfer sees the old sprite position?**

Starting at cycle 200, the CPU schedules an automatic table load and a one-word DMA copy from the empty list to sprite 0's Y word. [The table should load first](https://github.com/drhelius/turbo-tests/wiki/Transfer-races#sprite-table-and-vram-copy), so the pair still collides even though VRAM now contains zero.

The CPU checks that low byte directly, then waits for exactly one more blank. The very next picture must use the cleared Y word. A collision there suggests a missed refresh. A missing first collision with a successful copy points to the order of the transfers.

| # | Observation | Expected |
|---|---|---|
| 1 | Collision bit in the first picture | `$01` |
| 2 | Low byte at `$4000` in VRAM | `$00` |
| 3 | Collision bit after one more blank | `$00` |

### 16. BOTH PENDING

**How soon can a waiting copy follow the table load?**

The ROM queues a 16-word copy alongside an automatic load. It times each operation separately by enabling only its completion interrupt. The table must finish on the same schedule as in test 8.

The copy can start when the table finishes. The table time already includes the four dots after its last word. Counting those dots twice would delay only the second interrupt. The copy adds `(16 × 4 + 4) × 4 = 272` master clocks. If the table interrupt is late too, check whether the queued copy held up the table.

| # | Interrupt enabled | Completion cycle, then VDC status |
|---|---|---|
| 1–2 | Table load | 1941–1942, `$08` |
| 3–4 | VRAM copy | 2032–2033, `$10` |

### 17. PREEMPT COPY

**Does a running copy resume where it stopped?**

With both layers off for a full frame, the VDC enters burst mode and can copy during display rows. The CPU starts a 256-word copy in row 223 and enables both interrupts. The automatic table load should interrupt that copy at blanking.

The CPU reads status after a delay of 1,800 cycles, then again after another 1,100. A resumed copy can finish by the second sample. A full restart after the table would be too late. The last word checks that the copy reached its intended destination. A first result of `$10` means the copy finished first. A second result of `$00` can mean the copy waited or restarted after the table.

| # | Observation | Expected |
|---|---|---|
| 1 | First status read, table finished | `$08` |
| 2 | Second status read, copy finished | `$10` |
| 3 | Final destination word at `$60FF` | `$A5FF` |

### 18. END ENABLE

**When does the interrupt enable affect the completion flag?**

After requesting a transfer, the CPU sets up DCR and then changes the relevant enable bit about 20 cycles before or after completion. The 32-word copy ends near cycle 726 and the table load near 1941–1942. The CPU reads status 100 cycles after the change.

For these writes the enable in effect at completion determines the result. A late disable must leave an existing flag set.

Only the [table completion signal](https://github.com/drhelius/turbo-tests/wiki/SATB#the-flag-can-return) stays active for four dots. During that interval a status read can clear the flag and the VDC can set it again. The VRAM copy flag does not return this way. The late changes fall beyond those four dots, so they do not test that shorter interval. A failure only on late changes suggests the emulator keeps checking DCR too long.

| # | Change to DCR | Status after the early change, then the late change |
|---|---|---|
| 1–2 | Enable copy reporting at 706 or 746 | `$10`, `$00` |
| 3–4 | Disable copy reporting at 706 or 746 | `$00`, `$10` |
| 5–6 | Enable table reporting at 1920 or 1960 | `$08`, `$00` |
| 7–8 | Disable table reporting at 1920 or 1960 | `$00`, `$08` |
