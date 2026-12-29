# CD-ROM registers and the shared IRQ2 interrupt

The PC Engine sees several CD events through one [interrupt line](https://github.com/drhelius/turbo-tests/wiki/CD-interface#interrupt-enables-and-requests), IRQ2. The CD unit records each event in a separate flag at `$1803`. The program chooses which flags can raise IRQ2 by writing the corresponding bits of `$1802`. It can then read bit 0 of the CPU's interrupt request register at `$1403` without running an interrupt handler.

For example, a new byte of track information sets bit 4 of `$1803`. With the enable bit clear, the CPU sees the flag but no interrupt from that source. SUBCODE FLAG compares fresh arrivals with and without the enable. DRIVE REQUESTS checks what happens when the CPU enables a source with a drive byte already waiting.

Group 1 uses RAM records 1–5. The `#` column is the first failed check in the named test. A failed drive command during setup can give BLOCKED before the test reaches the interrupt checks.

## Which addresses respond?

First establish that the CPU can read back the interrupt enables and that a nearby range of addresses does not expose the same registers a second time.

### 1. MASK BITS

**Can the CPU set and clear each interrupt enable independently?**

The program writes one bit at a time to `$1802`, then sets all five together and clears them. Each read is masked with `$7C` to keep only bits 2–6. In order, these bits enable the half and end flags of the compressed sound unit (ADPCM), subcode, drive status and drive data. A single-bit failure can identify a missing or misplaced enable before any event occurs.

| # | Value written to `$1802` | Expected readback after masking |
|---|---|---|
| 1–5 | `$04`, `$08`, `$10`, `$20`, `$40` | Each value as written |
| 6–7 | `$7C`, `$00` | `$7C`, `$00` |

### 2. NO COPIES

**Does the CD interface distinguish addresses that differ only in bit 4?**

The program first checks that the bus is idle and the enables are clear. A decoder that mirrors `$1800–$180F` by ignoring address bit 4 would return those zeros again at `$1810` and `$1812`. The 14 addresses tested in the higher range should all return `$FF`.

The program skips `$1818` and `$181A` because reads of their possible counterparts, `$1808` and `$180A`, can advance a transfer or a memory pointer.

| # | Register or address range | Expected |
|---|---|---|
| 1 | Bus signals at `$1800`, bits 3–7 | `$00` |
| 2 | Interrupt enables at `$1802`, bits 2–6 | `$00` |
| 3–16 | `$1810–$1817`, `$1819`, `$181B–$181F` in order | `$FF` each |

## How requests reach the CPU

The drive sends track and timing information as a stream of [subcode bytes](https://github.com/drhelius/turbo-tests/wiki/Subcode#reading-the-byte-stream), even while paused on an audio track. The next two tests use that stream to raise one request at a time and then two together. A wait of about two seconds without a new byte gives TIME.

### 3. SUBCODE FLAG

**Which read clears the request, and what happens to the byte?**

The program asks the drive to pause at absolute time `00:06:00`, logical block address (LBA) 300 on track 1. A byte arrives about every 974 fast CPU cycles. Reading the flags twice must leave bit 4 set.

Reading the byte at `$1807` clears that flag but leaves the byte available until the next arrival. For each of 16 fresh bytes the program reads twice in quick succession, using the first value as EXP and the second as GOT.

For check 21 the CPU enables the source, discards the old byte and waits for a new one. Check 22 disables it while that new byte is pending. If check 22 passes but 23 fails, disabling the interrupt works but reading the byte has left a request pending.

| # | Observation | Expected |
|---|---|---|
| 1–2 | Bit 4 of `$1803` on two consecutive reads after a byte arrives | `$10` each |
| 3 | Same bit after reading `$1807` | `$00` |
| 4–19 | Second read of `$1807` in each pair | Same byte as the first read |
| 20 | IRQ2 with a byte waiting and `$1802` clear | `$00` |
| 21 | IRQ2 after a fresh byte arrives with `$1802` set to `$10` | `$01` |
| 22 | IRQ2 after clearing `$1802` again | `$00` |
| 23 | IRQ2 after reading `$1807` with `$10` enabled | `$00` |

### 4. TWO REQUESTS

**Does IRQ2 stay high until the CPU clears both sources?**

The ADPCM length counts the sound remaining. A read from sound memory with the count already at zero sets the end flag. The program enables both end and subcode interrupts with `$18` and waits for a new byte. It reads `$1807` to clear subcode, then loads an ADPCM length of 1 to clear the end flag. It discards any new subcode byte before check 3.

The program raises both requests again and clears them in reverse order. A drop after the first action points to a shared flag or a missing interrupt source. A request left after both actions points to a flag that failed to clear.

| # | Observation | Expected |
|---|---|---|
| 1 | End and subcode bits together in `$1803` | `$18` |
| 2–3 | IRQ2 after reading the byte, then after loading the length and clearing any new byte | `$01`, `$00` |
| 4–5 | IRQ2 after loading the length, then after reading the byte | `$01`, `$00` |

### 5. DRIVE REQUESTS

**Can the CPU tell the last data byte from the status that follows it?**

The directory command `$DE` in mode 0 returns four data bytes followed by a status byte. The program holds the first byte on the bus, checks the flags and enables the status interrupt before enabling the data interrupt. It then acknowledges all four bytes and reverses the order of the enables for status.

Each phase should raise IRQ2 only with its own enable. If the wrong enable works, check for swapped bits or a mask that the interface ignores. If check 4 fails first, inspect the reply length and the change of phase. The expected bus value combines busy (`$80`), request (`$40`) and status (`$18`).

| # | Observation | Expected |
|---|---|---|
| 1 | Bits 5–6 of `$1803` while data waits | `$40` |
| 2–3 | IRQ2 with `$20` enabled, then `$40` | `$00`, `$01` |
| 4 | Bits 3–7 of `$1800` after acknowledging four bytes | `$D8` |
| 5 | Bits 5–6 of `$1803` while status waits | `$20` |
| 6–7 | IRQ2 with `$40` enabled, then `$20` | `$00`, `$01` |

[Back to the CD-ROM tests](README.md)
