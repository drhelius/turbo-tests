# vdc.pce — Reading and writing video memory through the HuC6270

The HuC6270 video display controller (VDC) draws the picture from its own video memory (VRAM). The CPU reaches that memory through [two byte ports](https://github.com/drhelius/turbo-tests/wiki/VDC-ports#cpu-ports).

The VDC saves a low byte until the CPU writes the high byte. On reads it fetches a whole word ahead of time. Either operation can leave a request waiting while the VDC draws the picture. Treating every port access as a direct memory access changes what the program sees.

With the hardware page mapped at zero, writing `$0000` selects a register. The low and high byte ports are `$0002` and `$0003`. The program sets the write address in register 0 (MAWR), the read address in register 1 (MARR) and selects register 2 for data (VWR on writes and VRR on reads). Register 5 is the control register (CR). Addresses count 16-bit words. Reading `$0000` returns status.

Many tests fill 512 words from `$2000` with their offsets added to `$5000`. For example, `$5007` identifies word `$2007`. If the screen shows `GOT $5008` and `EXP $5007`, look for an extra step in the address. The `#` column identifies the first failing check within the named test.

Check these ports before interpreting failures in VRAM waits, DMA or sprites. All three depend on the same address, data and status behavior.

## Assembling and fetching words

The first two tests establish the byte order and [address increments](https://github.com/drhelius/turbo-tests/wiki/VDC-ports#address-increment). The next four separate the byte held for a future write from the word already waiting for a read.

### 1. WRITE AND READ

**Can the CPU recover two words in the order it wrote them?**

The program writes `$1234` and `$ABCD` starting at `$2000`, low byte first. It reads both in sequence, addresses the second directly, then tries a separate word near the top of VRAM.

Swapped bytes point to the data ports. If the second word is correct only when addressed directly, check how the read address advances.

| # | VRAM word read | Expected word |
|---|---|---|
| 1–2 | `$2000` and the following word | `$1234`, `$ABCD` |
| 3 | `$2001` after setting MARR again | `$ABCD` |
| 4 | `$7EFF` after a separate write | `$AA55` |

### 2. INCREMENT

**Do reads and writes use the same programmed step?**

Bits 3 and 4 of the high byte of CR select the step in words. For each setting, the program restores the numbered pattern and reads three words starting at `$2000`.

It then writes `$6001` and `$6002` from the same starting address and reads the intended second location directly. A failure confined to the fourth check of a group points to the write step.

| # | Step in words | Three sequential reads, then the second write |
|---|---|---|
| 1–4 | 1 | `$5000`, `$5001`, `$5002`, `$6002` |
| 5–8 | 32 | `$5000`, `$5020`, `$5040`, `$6002` |
| 9–12 | 64 | `$5000`, `$5040`, `$5080`, `$6002` |
| 13–16 | 128 | `$5000`, `$5080`, `$5100`, `$6002` |

### 3. LOW BYTE LATCH

**Which low byte does a high-byte write use?**

After filling VRAM with the numbered pattern, the CPU starts at `$2000` and sends low bytes `$11` and `$22`, high bytes `$77` and `$66`, then a final low byte `$33`. It reads back three words.

Each high byte writes a word using the last low byte. A second word of `$6600` suggests the VDC discarded `$22` after the first write. The final low byte has no partner, so the third word should retain its original value.

| # | Location | Expected word |
|---|---|---|
| 1 | `$2000`, last low byte paired with `$77` | `$7722` |
| 2 | `$2001`, same low byte paired with `$66` | `$6622` |
| 3 | `$2002`, no high byte written | `$5002` |

### 4. READ AHEAD

**Can a later write change a word already waiting for the CPU?**

Setting MARR to `$2004` fetches `$5004` into a one-word [read buffer](https://github.com/drhelius/turbo-tests/wiki/VDC-ports#reading-vram). Before reading it, the program overwrites `$2004` with `$EEEE` and `$2005` with `$DDDD`.

The first read still sees the old word. Reading its high byte fetches the next word, which has already changed. Reloading MARR proves the first write reached memory. An immediate `$EEEE` suggests the port read live VRAM or the write replaced the buffer.

| # | Read in order | Expected word |
|---|---|---|
| 1 | Buffered word from `$2004` | `$5004` |
| 2–3 | New fetches from `$2005` and `$2006` | `$DDDD`, `$5006` |
| 4 | Fetch from `$2004` after reloading MARR | `$EEEE` |

### 5. READ LOW BYTE

**Which read advances the buffer?**

The words from `$2007` to `$200A` all have high byte `$50`. Their low bytes tell us which word is in the buffer. Starting at `$2007`, the CPU reads the low port three times and the high port three times, then reads a complete word. It checks the third low byte and the first high byte separately.

Reading the low byte leaves the same word available. Each high read fetches another word, even if the CPU skipped its low byte. Three such reads move the buffer from `$2007` to `$200A`. A third low byte of `$09` suggests that each low read also advanced the address.

| # | Port access | Expected |
|---|---|---|
| 1 | Third low byte | `$07` |
| 2 | First high byte | `$50` |
| 3 | Full word after two more high reads | `$500A` |

### 6. OTHER REGISTER

**Does selecting a different register change what the data ports return?**

The ROM fetches `$5009` and reads both ports twice with the horizontal scroll register (BXR) selected, once with CR and twice with register 2.

All three selections expose the buffered word. Only a high read with register 2 selected advances it. The first appearance of `$500A` tells you which preceding read advanced the buffer. Seeing it in check 2 implicates the first BXR read. Seeing it first in check 4 points to the CR read. A wrong first word suggests that the selection changed the data returned.

| # | Register selected for each word | Expected word |
|---|---|---|
| 1–3 | BXR, BXR, CR | `$5009` each |
| 4–5 | Register 2 twice | `$5009`, `$500A` |

## Address and register selection

The following tests mix reads and writes, change just one address byte and vary the unused bits of the register number. Each uses the numbered pattern to reveal where an access went.

### 7. TWO ADDRESSES

**Can a program read one sequence while writing another?**

The ROM starts reading at `$2010` and sets MAWR to `$2020`. It alternates three reads with two writes, then selects the write destination for inspection.

The reads should continue in order because the VDC keeps separate addresses. The final three words reveal whether the reads moved the write address or disturbed the next word.

| # | Read sequence | Expected word |
|---|---|---|
| 1–3 | From `$2010`, with writes between reads | `$5010`, `$5011`, `$5012` |
| 4–5 | From `$2020`, the two written words | `$4401`, `$4402` |
| 6 | `$2022`, just beyond the writes | `$5022` |

### 8. ONE BYTE

**Does a partial write preserve the other half of MAWR?**

Each trial starts with MAWR at `$2110`. The program changes only the low byte to `$20` in one trial and only the high byte to `$20` in the other. It writes a distinctive word and sets the full read address to check the destination.

The unchanged half supplies the rest of the address. Finding the old `$5120` or `$5010` suggests the write went elsewhere.

| # | Address after changing MAWR | Expected word |
|---|---|---|
| 1 | Low byte changed, `$2120` | `$8899` |
| 2 | High byte changed, `$2010` | `$8798` |

### 9. REGISTER INDEX

**Do the upper three bits affect register selection?**

After fetching from `$2003`, the program selects BXR, then writes `$E2` to the register selector. The low five bits select register 2.

The first word is available under either selection. The second distinguishes them. Another `$5003` suggests that the selector ignored the write or decoded a different register.

| # | Read after selecting `$E2` | Expected word |
|---|---|---|
| 1 | Already buffered | `$5003` |
| 2 | Fetched by the first high read | `$5004` |

## Events and outstanding accesses

The VDC compares its row counter with a value chosen by the program. A match produces a [raster event](https://github.com/drhelius/turbo-tests/wiki/Raster#choosing-a-row). Vertical blank begins just after the picture ends. The VDC can record either event while the CPU masks interrupts. The busy bit (bit 6) stays set while a CPU request is [waiting for VRAM](https://github.com/drhelius/turbo-tests/wiki/VDC-ports#pending-requests). Reading status clears the recorded events and leaves the pending request alone.

Tests 11, 12, 14 and 15 use three raster interrupts four rows apart to place code within a 256 × 224 picture. One line takes 455 fast CPU cycles. Cycle 0 is the first CPU cycle boundary after the named row’s raster request, near the end of the preceding line.

The counter keeps running through blanking, so row 240 is a valid timing reference even though the last visible row is 223. `SYNC` means the timing code could not establish that reference. The other tests need no such alignment.

### 10. STATUS CLEAR

**Which port acknowledges a vertical blank?**

With blank interrupts enabled in CR and masked at the CPU, the ROM clears status, waits 120,000 cycles, slightly more than a frame, and reads status twice.

After a second wait it reads `$0001`, `$0002` and `$0003` before checking status. Only reading `$0000` should clear the pending flag. A zero in check 3 suggests one of those other reads acknowledged it.

| # | Status read | Full byte |
|---|---|---|
| 1–2 | After the first wait and immediately again | `$20`, `$00` |
| 3 | After the second wait and the three other port reads | `$20` |

### 11. BLANK ENABLE

**Can enabling an interrupt recover a blank that already started?**

The ROM first waits a full frame with blank interrupts disabled in the VDC. It then tries two different enable times. Starting at cycle 200 of row 240 or 220, it clears status, enables blank interrupts and samples the blank bit about eight lines later.

Blank begins around row 224. Only the wait from row 220 crosses that event. A flag from row 240 suggests the implementation treats the entire blank interval as a new request.

| # | Enable timing | Expected |
|---|---|---|
| 1 | Disabled throughout, full status | `$00` |
| 2 | Enabled in row 240, blank bit | `$00` |
| 3 | Enabled in row 220, blank bit | `$20` |

### 12. BUSY FLAG

**Does reading status leave an unfinished access busy?**

The program sets the memory width register (MWR) to `$0013`, selecting VRAM mode 3. Background fetches leave no time for CPU memory requests during the active part of the row. Starting at cycle 170 of row 100, the program waits 100 cycles, samples bit 6 and writes a word.

The CPU can read status while the word waits. A zero immediately after the write suggests it finished too soon or the CPU stalled on the issuing instruction. A zero only on the next sample may indicate that reading status cleared busy.

| # | Time of sample | Busy bit |
|---|---|---|
| 1 | Before writing | `$00` |
| 2–3 | Immediately after writing and again after a 100-cycle delay | `$40` each |
| 4 | After another 455 cycles | `$00` |

### 13. MARR LOW

**Can the next fetch change address without replacing the buffered word?**

The program loads MARR with `$2010`. Fetching the word `$5010` advances MARR to `$2011`. The ROM writes `$30` to the low address byte only. This sets the next fetch address to `$2030` while the buffer still holds `$5010`. It reads three words before loading a complete address of `$2040`.

Only a high-byte write to MARR starts a fetch. An immediate `$5030` means the low write fetched too soon. A second word of `$5011` means the new address did not guide the next fetch.

| # | Read in order | Expected word |
|---|---|---|
| 1 | Word buffered before changing the low byte | `$5010` |
| 2–3 | Fetches using the updated address | `$5030`, `$5031` |
| 4 | Fetch after writing both bytes | `$5040` |

### 14. TWO FLAGS

**Can raster and blank share one pending interrupt?**

Starting at cycle 200 of row 223, the ROM sets the raster compare register to 288 (row 224 plus 64) and enables both events. The match comes near the end of row 223 and vertical blank follows on the next line. After 500 cycles it checks the video interrupt bit (IRQ1) in the CPU request register at `$1403`, reads VDC status twice, then checks IRQ1 again.

Raster (`$04`) and blank (`$20`) should accumulate until one status read acknowledges both. If a flag is missing, compare the repeat with only raster enabled to see whether blank displaced the earlier match.

| # | Observation | Expected |
|---|---|---|
| 1 | IRQ1 before reading status | `$02` |
| 2 | Full status with both events pending | `$24` |
| 3–4 | Second status read, then IRQ1 | `$00` each |
| 5 | Full status on the raster-only repeat | `$04` |

### 15. PENDING ADDRESS

**Can changing MAWR redirect a write that is still waiting?**

In VRAM mode 3 the program starts at cycle 200 of row 100, writes `$1234` to `$2000` and checks busy. It then sets MAWR to `$2008` and writes `$5678`. The address update must wait for the first request to finish.

Check 1 establishes that the first write really was pending. If it passes but `$2000` still contains `$5000`, the request may have been lost or redirected. The adjacent words reveal unintended extra writes.

| # | Observation | Expected |
|---|---|---|
| 1 | Busy after the first write | `$40` |
| 2–3 | First destination `$2000` and its neighbor | `$1234`, `$5001` |
| 4–5 | Second destination `$2008` and its neighbor | `$5678`, `$5009` |
