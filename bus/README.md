# bus.pce — What the HuC6280 reads and writes

A program can read the same register twice with no change in the device and get two different bytes. Several devices supply only some bits. The HuC6280 fills the rest from a byte it remembers, the [input/output (I/O) buffer](https://github.com/drhelius/turbo-tests/wiki/Bus#the-io-buffer). An emulator that keeps just the device registers loses that history.

The tests need no precise raster timing. The ROM maps hardware bank `$FF` into the first 8 KB of CPU addresses unless a test changes that mapping. Inside it, accesses to `$0800–$17FF` can change the buffer. Reading `$1400` reveals the whole byte.

For example, set the interrupt mask at `$1402` to 6, write `$A0` to `$1400`, then read the mask. The controller supplies the low three bits, giving `$A6`. Reading `$1400` again tells us whether that combined byte became the new buffer.

Each row on screen shows `PASS` or the first failed comparison. Find its `#` in the table for that test. `GOT` is the observed byte and `EXP` is the expected byte, both in hexadecimal. Check the console name too. The two models differ in palette reads and memory layout.

## Which accesses change the buffer?

Tests 1–3 read back `$1400` after an operation. Tests 4–6 examine what a program sees when it reads a particular device.

### 1. BUFFER WRITE

**Does a write leave all eight bits behind?**

The ROM writes zero to `$1400`, writes the expected byte in the table to the indicated address, then reads `$1400`. Even an unused address accepts the pattern into the buffer. Each trial starts from zero so a missed update is visible.

The interrupt mask stores only three bits. If check 3 returns `$07`, the implementation may be saving the mask after discarding the other five bits of `$AF`.

| # | Write before reading `$1400` | Buffer |
|---|---|---|
| 1–2 | Unused ports `$1400`, `$1401` | `$A5`, `$5A` |
| 3–4 | Interrupt mask `$1402`, request port `$1403` | `$AF`, `$C3` |
| 5–7 | Sound channel select, timer reload, controller port | `$95`, `$69`, `$96` |

### 2. BUFFER READ

**Does a read save the combination of old and new bits?**

The ROM writes 6 to `$0C00`, then 1 and 0 to `$0C01` to start and immediately stop the timer. Starting loads 6 into the counter and stopping immediately keeps it there. The ROM also sets the interrupt mask to 6. Before each read it writes a different pattern to `$1400`. The mask replaces three bits and the timer replaces seven. For example, the timer must overwrite every set bit in `$70`.

If checks 1 and 2 give the starting patterns, the reads may have left the buffer untouched. If both give `$06`, the unconnected bits may have been filled with zeros.

The controller port can change with the buttons. The ROM compares the actual sample with the buffer using exclusive OR (XOR), which gives zero for identical bytes. It also checks bits 4 and 5, which stay high regardless of the buttons, region or CD hardware.

| # | Operation | Expected byte |
|---|---|---|
| 1–2 | Buffer after reading the mask, starting with `$A0`, `$58` | `$A6`, `$5E` |
| 3–4 | Buffer after reading the counter, starting with `$80`, `$70` | `$86`, `$06` |
| 5 | Controller sample XOR buffer | `$00` |
| 6 | Controller sample masked to bits 4 and 5 | `$30` |

### 3. BUFFER KEPT

**Can unrelated memory or video traffic disturb the saved byte?**

The video display controller (VDC) and video color encoder (VCE) sit outside the buffered range. The ROM puts `$3C` in the buffer before each of four reads and checks that it survives. Even fetching data from RAM or cartridge ROM must leave it alone.

The writes follow without refreshing the pattern. A failure there can carry into the next check.

| # | Operation before reading `$1400` | Buffer |
|---|---|---|
| 1–4 | Read VDC status, VCE control, RAM, ROM | `$3C` each |
| 5–7 | Write VCE address high byte, write RAM, execute `ST0` and `ST1` on the VDC | `$3C` each |

### 4. SOUND READ

**What does a read from a write-only sound port return?**

The ROM writes a fresh pattern to `$1400` and then reads the selected address directly. The sound generator supplies no readable bits. The CPU sees the entire pattern, even at the last address in the sound range.

Two unused interrupt ports behave the same way. A constant `$FF` or `$00` across the patterns suggests a fixed default for unreadable addresses. Getting a sound register’s contents suggests a write-only port has been made readable.

| # | Address read | CPU receives |
|---|---|---|
| 1–3 | Sound ports `$0800`, `$0809`, `$0BFF` | `$A5`, `$5A`, `$C3` |
| 4–5 | `$1401` and the copy of `$1400` at `$17FC` | `$3C`, `$96` |

### 5. IRQ UPPER BITS

**Where do the high five bits of an interrupt register come from?**

The [interrupt mask and request registers](https://github.com/drhelius/turbo-tests/wiki/Interrupts#mask-and-request-registers) have one bit per source. Bits 0–2 represent IRQ2, IRQ1 and the timer. The ROM holds its mask at 2 and changes the buffered byte before each read of `$1402`. Only bits 3–7 should follow the buffer.

Requests can change while the program runs. For `$1403` the ROM removes bits 0–2 before comparison, so a mismatch concerns only the retained bits. Game code should do the reverse and mask with `$07` to keep only the requests.

| # | Register and initial buffer | Compared byte |
|---|---|---|
| 1–2 | Full mask read with `$F8`, `$00` | `$FA`, `$02` |
| 3–4 | Request bits 3–7 with `$A8`, `$00` | `$A8`, `$00` |

### 6. IRQ MIRRORS

**Do repeated interrupt addresses control the same state?**

A mirror is another address for the same register. The interrupt ports repeat every four bytes. The ROM writes the mask through a nearby mirror and then the last one, checking the original register after each write. It clears the buffer before reading so a remembered write cannot stand in for the register.

Next the ROM masks all three sources, starts the timer with reload zero and waits 1200 fast CPU cycles before stopping it. This exceeds the 1024-cycle period. Masking prevents handler entry but leaves the request readable. Bit 2 at `$17FF` must show the pending request. If only check 5 fails, look at how a write to the mirror acknowledges that request.

| # | Operation | Expected byte |
|---|---|---|
| 1–2 | Write masks at `$1406`, `$17FE` and read `$1402` | `$01`, `$02` |
| 3 | Read mask at `$17FE` | `$02` |
| 4 | Timer bit read at `$17FF` | `$04` |
| 5 | Timer bit at `$1403` after writing `$17FF` | `$00` |

## What reaches the destination of a block transfer?

The HuC6280 can copy several bytes with one instruction. Looking at both the copy and the buffer separates two effects of the same read.

### 7. BLOCK READ I/O

**Can a transfer copy zero and still read a device?**

The ROM fills the destination with `$FF`, sets the buffer, and copies one byte to RAM with `TII`. The last check repeats the one-byte copy with `TAI`, which would alternate source addresses in a longer copy. In the buffered I/O range the destination gets zero. The buffer still reflects what an ordinary load would have seen.

For example, the timer at 6 changes `$80` into `$86`. Leaving `$80` there suggests the transfer skipped the device read. Copying `$86` to RAM suggests it used the ordinary load result for both purposes. A zero in the buffer suggests it saved the copied byte instead of the device result.

| # | Source and initial buffer | RAM, then buffer |
|---|---|---|
| 1–2 | `$1400` with `$A5` | `$00`, `$A5` |
| 3–4 | Sound channel select with `$A5` | `$00`, `$A5` |
| 5–6 | Interrupt mask 6 with `$A0` | `$00`, `$A6` |
| 7–8 | Timer counter 6 with `$80` | `$00`, `$86` |
| 9 | `TAI` from `$1400` with `$A5`, destination only | `$00` |

### 8. BLOCK READ VCE

**Do the video ports supply actual data to a transfer?**

The ROM stores color `$05A` in the palette and word `$1234` in video RAM (VRAM). It selects each entry for reading and copies the two adjacent data ports to RAM with `TII`.

Each palette entry stores nine bits, so only bit 0 of its second byte matters. Zeros for both ports of both chips suggest the rule for buffered I/O has spread into the video range.

| # | Source | Low byte, then high byte |
|---|---|---|
| 1–2 | VCE palette entry `$1F0`, high byte masked to one bit | `$5A`, `$00` |
| 3–4 | VDC data ports for VRAM word `$2000` | `$34`, `$12` |

## Video register addresses and side effects

An address can return the right byte yet leave the next access pointing at the wrong place. These tests use distinct colors and video words to reveal which data the ports select.

### 9. VCE UNUSED

**What does the palette chip return on unused bits?**

The ROM uses separate loads to read six addresses that supply no readable register data. On SuperGrafx a [block read of the same ports](https://github.com/drhelius/turbo-tests/wiki/Palette#ports) can give a different value at `$0406`. The ROM then writes black to entry `$1F0`, selects it again and reads its high byte. The ninth color bit is zero, so the remaining seven bits stand out.

On PC Engine those seven bits read high. A result of `$00` in check 7 would show that all seven read low. On SuperGrafx they can vary, so the ROM forces them high before comparing. Only bit 0 can fail that check on SuperGrafx.

| # | VCE read | Compared byte |
|---|---|---|
| 1–6 | `$0400`, `$0401`, `$0402`, `$0403`, `$0406`, `$0407` | `$FF` each |
| 7 | High byte of color `$000`, adjusted on SuperGrafx | `$FE` |

### 10. VCE MIRRORS

**Does a mirrored palette port advance the same address?**

The VCE ports repeat every eight bytes through `$07FF`. Offsets 2 and 3 set the palette address. Offsets 4 and 5 access the low and high color bytes. The ROM replaces color `$100` at entry `$1F0` with `$0A5` through `$040A–$040D`. Reads through the original ports and the last group of mirrors must see the change. The SuperGrafx high byte uses the same adjustment as test 9.

Next the ROM puts `$5A` and `$33` in adjacent entries and returns to the first. Reading the high byte at `$07FD` should advance to the second color. Seeing `$5A` again means the address failed to advance.

| # | Read | Expected byte |
|---|---|---|
| 1–2 | Low byte at `$0404`, high byte at `$040D` | `$A5`, `$FE` |
| 3 | Select through `$07FA–$07FB` and read `$07FC` | `$A5` |
| 4 | Read `$0404` after reading `$07FD` | `$33` |

### 11. VDC MIRRORS

**Which addresses reach the first display controller on both models?**

For each base address, the ROM selects VDC registers and writes a new word at VRAM address `$2000` through offsets 2 and 3. The dedicated [VDC stores](https://github.com/drhelius/turbo-tests/wiki/Bus#vdc-writes-without-the-hardware-page) set the read address independently. `ST0` selects register 1, `ST1` and `ST2` write `$2000`, then `ST0` selects register 2 for the reads through the same mirrored ports.

On both consoles the four ports appear twice in `$0000–$0007` and that group repeats every 32 bytes through `$03FF`. The PC Engine also repeats the ports every four bytes throughout the area. The four bases sample the layout shared by both consoles. Getting the previous word back suggests the write through the new base never reached that location.

| # | Base of register group | Low byte, then high byte |
|---|---|---|
| 1–2 | `$0000` | `$10`, `$11` |
| 3–4 | `$0004` | `$20`, `$21` |
| 5–6 | `$0020` | `$30`, `$31` |
| 7–8 | `$03E4` | `$40`, `$41` |

## Hidden accesses and bank selection

The last tests use side effects to detect an unexpected read or write, then change which physical hardware a CPU address reaches.

### 12. STORE NO READ

**Does an indexed store accidentally clear video status?**

At `$0000` a write selects a VDC register and a read clears pending status flags. With CPU interrupts disabled, the ROM enables the vertical blank interrupt at the VDC, clears status and waits 120,000 fast cycles. This exceeds a normal 262- or 263-line frame. No handler runs to clear the flag. The first check establishes that bit 5 is set.

The ROM repeats the wait before each [indexed store](https://github.com/drhelius/turbo-tests/wiki/Bus#indexed-accesses) with a zero index. A preliminary read during either store could clear bit 5. The final deliberate read confirms that this flag really does clear on a read.

| # | Vertical blank bit | Expected |
|---|---|---|
| 1 | After waiting, without a store | `$20` |
| 2 | After `STA $0000,X` | `$20` |
| 3 | After `STA [pointer],Y` targeting `$0000` | `$20` |
| 4 | Read again immediately | `$00` |

### 13. INDEX CARRY

**Does an index carry cause a stray palette access?**

With X or Y set to `$FF`, adding 255 to `$0706` gives sound port `$0805`. Before carrying into the high byte, the partial address would be `$0705`, a mirror of the palette high byte. Either reading or writing that mirror would move the palette address.

Each trial selects the first of two colors with low bytes `$11` and `$22`. Seeing `$22` exposes a stray access. The ROM also seeds the buffer with `$5A` and checks the sound reads and the effect of storing zero. Other ports with identical buffer behavior could give the same result.

| # | Observation | Expected byte |
|---|---|---|
| 1–3 | Palette low byte after `LDA $0706,X`, `STA $0706,X`, indirect `LDA` with Y | `$11` each |
| 4–6 | Indexed load result, buffer after store, indirect load result | `$5A`, `$00`, `$5A` |

### 14. ST WITH MPR0

**Can dedicated video stores reach the VDC with hardware mapped out?**

Memory page register 0 (MPR0) selects the bank at `$0000–$1FFF`. The ROM replaces hardware bank `$FF` with RAM bank `$F8`, then uses `ST0`, `ST1` and `ST2` to address VRAM and write `$6677`.

After restoring the normal mapping it reads the word back. An ordinary mapped store would have changed RAM and left an old word in video memory. The overwritten RAM can cause later failures too.

| # | VRAM word `$2000` | Expected byte |
|---|---|---|
| 1–2 | Low byte, high byte | `$77`, `$66` |

### 15. RAM BANKS

**Do four RAM banks refer to one block of memory or four?**

The ROM maps [work RAM banks](https://github.com/drhelius/turbo-tests/wiki/Memory#how-much-work-ram-is-there) `$FB` through `$F8` into the same window and writes 3, 2, 1 and 0 at `$7000` in that order. Reading back from `$F8` through `$FB` gives four zeros on an 8 KB PC Engine. On a 32 KB SuperGrafx the banks are independent and give 0, 1, 2, 3.

The ROM detects the model by testing whether `$F8` and `$F9` share memory. A SuperGrafx emulated with only 8 KB could pass under the PC Engine name. The last three checks report the bits that differ from the selected model's values.

| # | Comparison | Expected result |
|---|---|---|
| 1 | Raw byte in `$F8` | `$00` |
| 2–4 | Bytes in `$F9–$FB` XOR 0, 0, 0 on PC Engine or 1, 2, 3 on SuperGrafx | `$00` each |
