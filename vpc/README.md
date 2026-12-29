# vpc.sgx — How the CPU reaches the two video controllers

The SuperGrafx has two video display controllers (VDCs), A and B. Each has its own video memory (VRAM). The HuC6202 video priority controller (VPC) combines their pictures. It also decides which chip receives the CPU's [dedicated video instructions](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx#routing-st0-st1-and-st2). Applying that choice to every video access can send a block of graphics to the wrong chip.

A uses CPU ports `$0000–$0003` and B uses `$0010–$0013` in the hardware page. The CPU also has three instructions with no destination address. `ST0` selects a register, `ST1` writes its low byte and `ST2` writes its high byte. Bit 0 of `$000E` routes those three instructions to A when clear and B when set.

For example, write 1 to `$000E` to select B. A subsequent `ST1` writes B's low data byte, but `STA $0002` still writes A's. The ROM makes the difference visible by putting a different word at the same address in each VRAM and checking **both** after a write. The register checks observe what the CPU can read back. Use `visual-sgx.sgx` to check which picture actually reaches the screen.

Run in SuperGrafx mode. Startup displays `THIS ROM NEEDS A SUPERGRAFX` if writing RAM bank `$F9` also changes the test byte in `$F8`. Each result line shows `PASS` or the first failed check number, the value read and the expected value.

Match the failed check to the first column in the table for that test. Only test 10, ACCESS CYCLES, uses the CPU timer. Values starting with `$` are hexadecimal. For later values after a failure, trace the checks in a debugger. Extra reads of VDC status can clear the flags.

## Reading the priority and window registers

The VPC divides a line into regions using two [window edges](https://github.com/drhelius/turbo-tests/wiki/Windows#finding-the-edge). The two priority bytes PR1 and PR2 hold the rules for choosing a picture in each region. Each window width takes two bytes. These tests read the registers immediately after writes, even though the picture can keep the earlier settings for the rest of the line.

### 1. REGISTERS

**Can the CPU read back the priority rules, window widths and selected controller?**

The ROM writes and reads four different patterns, then returns to the first priority byte. If the immediate reads pass but check 5 fails, a later write may have overwritten that byte. Finally it selects B and then A, reading the selector each time.

| # | Register read | Expected byte |
|---|---|---|
| 1–2 | Priority bytes at `$0008` and `$0009` | `$A5`, `$5A` |
| 3–4 | Low bytes of windows 1 and 2 at `$000A` and `$000C` | `$C3`, `$3C` |
| 5 | First priority byte after all four writes | `$A5` |
| 6–7 | Selector at `$000E` after choosing B, then A | `$01`, `$00` |

### 2. WIDTH BITS

**How much of each high byte survives a write?**

Each window has a 10-bit width. The low byte holds eight bits, leaving only bits 0 and 1 in the high byte. Writing `$FF` and `$FE` to the two high bytes should therefore give different results. The selector has just one bit. After resetting it, the ROM checks window 1 again. A final `$02` suggests that writing window 2 also changed window 1.

| # | Write followed by read | Expected byte |
|---|---|---|
| 1 | `$FF` to window 1 high byte at `$000B` | `$03` |
| 2 | `$FE` to window 2 high byte at `$000D` | `$02` |
| 3 | `$FF` to the selector at `$000E` | `$01` |
| 4 | Read `$000B` again after the other writes | `$03` |

### 3. ONE BYTE

**Does a partial write preserve the rest of the window width?**

Starting with window 1 at `$212`, the ROM writes `$34` to the low byte, then `$01` to the high byte. The width should change through `$234` to `$134`. After each write it reads the byte it left alone. A zero there suggests that the write replaced the whole width. The last read also checks that window 2 kept its initial low byte.

| # | Byte left untouched | Expected byte |
|---|---|---|
| 1 | High byte of window 1 after the low write | `$02` |
| 2 | Low byte of window 1 after the high write | `$34` |
| 3 | Low byte of window 2 | `$00` |

## Decoding the video addresses

With the hardware page mapped at `$0000`, each 32-byte block contains A at offset `$00`, the VPC at `$08`, B at `$10` and an empty area at `$18`. The block repeats through `$03FF`. A mirror is another address for the same register, so a write through one address must be visible through the others.

### 4. NOT USED

**What does the unused last address of the VPC return?**

The CPU writes `$FF` and then `$5A` to `$000F`, reading after each. This address always reads as zero. Following both patterns suggests writable storage or an echo of the bus. A steady `$FF` is the result expected in the empty area after B.

| # | Read of `$000F` | Expected byte |
|---|---|---|
| 1–2 | After writing `$FF`, then `$5A` | `$00` each |

### 5. MIRRORS

**Do the first, second and last blocks reach the same priority bytes?**

The ROM writes the first priority byte in the second block and the second byte in the last block. It reads through different blocks in each direction. If only the last block fails, check whether address decoding stops short of `$03FF`.

| # | Write address and subsequent read address | Expected byte |
|---|---|---|
| 1 | Write `$0028`, read `$0008` | `$96` |
| 2–3 | Write `$03E9`, read `$0009` and `$0029` | `$69` each |
| 4 | Read `$03E8` to recover the first write | `$96` |

### 6. EMPTY AREA

**Where do B's ports end?**

The last eight addresses of each block read as `$FF`. The ROM samples the start, a would-be data port and the end, then the start again in the next block. Recognizable status or VRAM data would suggest that B's ports extend into this area.

| # | Addresses sampled | Expected byte |
|---|---|---|
| 1–3 | `$0018`, `$001A` and `$001F` | `$FF` each |
| 4 | `$0038`, the next copy of `$0018` | `$FF` |

## Following a word into video memory

Tests 7–9 and 12 each fill 256 words starting at VRAM word address `$2000` in both chips. The low byte gives the offset from that address. The high byte is `$A0` in A and `$B0` in B. For example, an untouched word at offset 5 reads `$A005` in A and `$B005` in B.

### 7. VDC ADDRESSES

**Do the two port ranges reach separate memories, and do B's two sets of ports share a read address?**

Ordinary stores fill both memories. The ROM checks the same two offsets through A and B. A matching high byte across chips would suggest that a read or a write reached the wrong controller.

Within B's eight addresses, the four ports repeat. The ROM uses `$0014–$0017` to select and read offset 3. Reading the high byte of the VRAM data register fetches the next word. Its low byte must be available through the original port at `$0012` without setting another address.

| # | Read in order | Expected value |
|---|---|---|
| 1–2 | Offset 1 in A and B | `$A001`, `$B001` |
| 3–4 | Offset 200 in A and B | `$A0C8`, `$B0C8` |
| 5–6 | B's low and high bytes at `$0016` and `$0017` | `$03`, `$B0` |
| 7 | B's next low byte at `$0012` | `$04` |

### 8. ST TO A AND B

**Does the selector route a complete video write to just one controller?**

`ST0` selects a VDC register, `ST1` writes its low byte and `ST2` writes its high byte. The ROM uses these instructions to set a VRAM address and write a word, first with A selected at offset 5 and then with B selected at offset 6. It restores the selector to A and reads all four locations through ordinary loads.

A new word in both memories suggests a duplicated write. If both new words appear only in A, check whether `$000E` affects the dedicated instructions.

| # | Locations read after both writes | Expected words |
|---|---|---|
| 1–2 | Offset 5 in A and B, written with selector 0 | `$C111`, `$B005` |
| 3–4 | Offset 6 in A and B, written with selector 1 | `$A006`, `$C222` |

### 9. ONLY ST

**Can a block transfer still target A while the dedicated instructions target B?**

The ROM sets B's write address to offset 10 and selects B for the dedicated video instructions. It uses `STA` and `LDA` to read offset 9 in each chip, then prepares A for a write at offset 10. The `TIA` instruction copies four bytes to alternating addresses `$0002` and `$0003`, forming two words in A. The ROM then uses `ST0`, `ST1` and `ST2` to put `$CAFE` at offset 12 in B.

Both chips have their write address set to offset 10 when the transfer starts. Changed words there in B implicate the addressed writes or the transfer. If only check 7 fails, follow the dedicated instructions after the transfer.

| # | Readback | Expected words |
|---|---|---|
| 1–2 | Offset 9 in A and B with B selected | `$A009`, `$B009` |
| 3–4 | Offsets 10 and 11 in A after `TIA` | `$1234`, `$5678` |
| 5–6 | Offsets 10 and 11 in B after `TIA` | `$B00A`, `$B00B` |
| 7 | Offset 12 in B after the dedicated writes | `$CAFE` |

## Access time and memory mapping

The final tests separate three CPU behaviors that can affect video code even when the displayed picture looks right. They measure the cost of a register access, check the extra SuperGrafx RAM and take the video ports out of the CPU address map.

### 10. ACCESS CYCLES

**Do accesses to the VPC and B cost the same extra cycle as accesses to A?**

An absolute load or store normally takes five fast CPU cycles. A video register adds one. The ROM counts how many two-cycle `NOP` instructions fit before a timer interrupt, with and without the instruction under test.

A single run resolves pairs of cycles because each `NOP` takes two. The ROM shifts the start by one cycle and repeats. For each extra cycle taken by the code, one of the two runs fits one fewer `NOP`. Adding the two differences separates five cycles from six.

A result of 5 suggests a missing video cycle at that address. `NONE` means the timer failed to interrupt the counting sequence, so there is no usable duration.

| # | Instruction timed | Expected cycles |
|---|---|---|
| 1 | `LDA` from the first priority byte | 6 |
| 2 | `STA` to the selector | 6 |
| 3–4 | `LDA` from B's status, then A's | 6 each |

### 11. RAM BANKS

**Does each of the four 8 KiB work RAM banks retain its own byte?**

Each [memory page register](https://github.com/drhelius/turbo-tests/wiki/Memory#eight-windows) selects one 8 KB bank for part of the CPU address space. MPR0 covers `$0000–$1FFF` and MPR3 chooses which bank appears at `$6000–$7FFF`.

The ROM maps `$FB` down to `$F8`, writing a different byte at `$7000` each time. It then reads the banks in ascending order. If the upper pair mirrors the lower pair, the last two writes overwrite the first two, giving `$5A` and `$5B` again in checks 3 and 4.

| # | Bank mapped for the read | Expected byte |
|---|---|---|
| 1–2 | `$F8` and `$F9` | `$5A`, `$5B` |
| 3–4 | `$FA` and `$FB` | `$58`, `$59` |

### 12. ST WITHOUT MPR0

**Can the dedicated instructions reach either controller when RAM covers the video addresses?**

The ROM selects B while the hardware page is visible. It maps RAM bank `$F8` into page 0, saves the page register with `TMA`, then uses `ST0`, `ST1` and `ST2` to write offset 20. It restores the hardware page and repeats with A selected. These instructions address the video hardware directly, so both new words should survive at the same offset in their respective memories.

Checks 3 and 4 verify the mapping separately for each run. If both pass but the original `$A014` or `$B014` remains, check whether the dedicated instructions followed the CPU's memory map.

| # | Value checked, A first and B second | Expected value |
|---|---|---|
| 1–2 | VRAM words at offset 20 | `$1200`, `$1201` |
| 3–4 | MPR0 saved before each controller's write | `$F8` each |
