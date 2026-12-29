# CD-ROM tests for ADPCM memory

The CD unit has 64 KB of memory for sound compressed with adaptive differential pulse-code modulation (ADPCM). The CPU reads and writes whole bytes through `$180A`, but the sound hardware works on four bits at a time. Each half of a byte is a nibble. A change of address can take effect between two nibbles, even when the CPU issues a single read.

A [read returns the byte already in a buffer](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory#reading-through-the-buffer) and starts fetching the next one. Suppose the old location holds `$F9` and the new one holds `$CF`. If the pointer moves after fetching the first nibble, the buffer receives the `F` from the old location and the `C` from the new one. The **next** CPU read returns `$FC`. This tells the program exactly when the pointer moved.

Group 2 occupies RAM records 6–14. Match the test name and the first failed check `#` to the tables. The program waits for each write to finish because overlapping writes can leave the port busy indefinitely. A write timeout can give **TIME** in the current test and **BLOCKED** with `$AD00` in later ADPCM tests.

## How a new address takes effect

The tables give read counts in decimal. The screen displays these counts in hexadecimal, so 10 reads appear as `$0A`.

The CPU writes the low and high address bytes to `$1808` and `$1809`. This supplies a value that the read pointer, [write pointer](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory#pointer-rules) or length counter can use. The control bits at `$180D` determine when each one uses it.

The program fills seven regions with distinct bytes. Each region runs from four bytes before its reference address through nine bytes after it, wrapping from `$FFFF` to `$0000`. The reference addresses are `$1234`, `$5679`, `$1279`, `$5634`, `$0000`, `$0100` and `$8000`. The regions at `$1279` and `$5634` mix the high and low bytes of the first two addresses. Their contents reveal which address byte changed.

The `zone_bytes` table in `group-memory.asm` lists the 98 initial bytes in that order. The fifth byte of each row lies at the reference address.

### 1. READ POINTER

**When does a read hold its position, load the address or advance one nibble?**

Each run leaves `$C9` in the buffer, the pointer at `$567B` (bytes `$F9 $50 $5A`) and the address at `$1234` (bytes `$CF $BC $78`). The program writes the listed controls, then clears `$180D`. In the first four checks of each row it reads twice before the clear and twice after. In the last four it waits until after the clear for all four reads.

After each nibble, bit 2 holds the pointer in place. With bit 2 clear, bit 3 selects a reload from the address. With both clear the pointer advances. That explains why holding `$08` across two reads gives the mixed `$FC` and then two copies of `C` in `$CC`. A pulse of `$08` without a read leaves the pointer alone.

Clearing bit 2 also acts on the pointer. It loads the address if bit 3 **was** set and then advances one nibble if bit 3 **is now** clear. Clearing `$0C` directly therefore skips the first `C` and produces `$FB` from `$CF $BC`. Passing through `$08` first keeps the `C`.

If the right bytes appear one place early or late, check the transition that clears bit 2. If a byte combines the wrong nibbles, trace when the pointer takes the address. Updating the pointer only once per byte cannot produce `$FC`.

| # | Controls before the final `$00` | Two reads before and two after | Four reads after |
|---|---|---|---|
| 1–8 | `$08` | `$C9 $FC $CC $CF` | `$C9 $F9 $50 $5A` |
| 9–16 | `$0C` | `$C9 $FF $FF $FB` | `$C9 $FB $C7 $88` |
| 17–24 | `$0C $08` | `$C9 $CC $CC $CF` | `$C9 $CF $BC $78` |
| 25–32 | `$08 $0C $08` | `$C9 $CC $CC $CF` | `$C9 $CF $BC $78` |
| 33–40 | `$04` | `$C9 $FF $FF $95` | `$C9 $95 $05 $A3` |
| 41–48 | `$04 $08` | `$C9 $FC $CC $CF` | `$C9 $F9 $50 $5A` |

### 2. CHANGED ADDRESS

**Does a reload use the address present when the CPU sets bit 3 or when memory fetches the nibble?**

Starting with the same buffer and pointer, the CPU sets bit 3 and then changes one or both bytes of `$1234`. It reads once, clears the control and reads four more times.

The second result should start with the old `F` and end with the first nibble at the updated address. For example, `$F6` shows that the new low byte selected `$1279`, where the data starts with `$6A`. A result of `$FC` still points to `$1234`.

The last three runs set the address before setting bit 3. They take one extra read after the clear to check the sequence at zero, at the start of a new page and at the midpoint of memory.

| # | Address used for the reload | CPU reads in order |
|---|---|---|
| 1–5 | Low byte changed to give `$1279` | `$C9 $F6 $6A $21 $16` |
| 6–10 | High byte changed to give `$5634` | `$C9 $F7 $7B $45 $15` |
| 11–15 | Both changed to give `$5679` | `$C9 $F0 $0A $C9 $F9` |
| 16–21 | `$0000` | `$C9 $FA $A1 $1C $AD $7C` |
| 22–27 | `$0100` | `$C9 $F0 $02 $6C $A0 $0B` |
| 28–33 | `$8000` | `$C9 $F5 $51 $4A $AC $6D` |

### 3. WRITE POINTER

**Which nibbles actually change when a write moves to a new address?**

For checks 1–10 the write pointer starts at `$5679` (bytes `$0A $C9 $F9`) and the address holds `$1234`. The program writes the listed controls, clears `$180D` and writes `$D2`. It also writes `$E1` just before or just after the clear, as shown.

Bit 0 holds the pointer after each nibble. With bit 0 clear, bit 1 selects reload instead of advance. When bit 0 falls, the pointer reloads if bit 1 is set in the new control value. Otherwise it advances one nibble. Clearing both together advances one nibble, which explains how two bytes can touch three locations.

In check 1 the `E` replaces the high nibble of `$0A`. The pointer then reloads, so the low `A` survives. The later `$D2` overwrites the nibble written at `$1234`. In check 2 the `$02` pulse ends before either data write. The two bytes then land at `$5679` and `$567A`. In check 6 the pointer has reloaded, so the same writes land at `$1234` and `$1235`.

Each check compares all 98 bytes. GOT and EXP identify the first incorrect change listed in the row, or the first unexpected change elsewhere in the regions. Checks 11–13 change the address while bit 1 is set. The first nibble of `$E1` falls outside the regions in those checks and is never compared.

When tracing a successful check, the last comparison uses `$74` on both sides, the final byte of the seventh region. Only a failure saves the compared values in GOT and EXP.

| # | Controls before `$00` | When `$E1` is written | Expected changes, with consecutive bytes grouped |
|---|---|---|---|
| 1 | `$02` | Before | `$D2` at `$1234` and `$EA` at `$5679` |
| 2 | `$02` | After | `$E1 $D2` at `$5679` |
| 3 | `$03` | Before | `$1D $29` at `$5679` |
| 4 | `$03` | After | `$0E $1D $29` at `$5679` |
| 5 | `$03 $02` | Before | `$D2` at `$1234` |
| 6 | `$03 $02` | After | `$E1 $D2` at `$1234` |
| 7 | `$02 $03 $02` | Before | `$D2` at `$1234` |
| 8 | `$02 $03 $02` | After | `$E1 $D2` at `$1234` |
| 9 | `$01` | Before | `$1D $29` at `$5679` |
| 10 | `$01` | After | `$0E $1D $29` at `$5679` |
| 11–13 | `$02`, then change the low byte, high byte or both | Before | `$D2` at `$1279`, `$5634` or `$5679`, respectively |

## Reading the hidden length through the flags

To [load a length](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory#length-count), write the byte count to `$1808–$1809` and pulse bit 4 of `$180D`. One byte supplies two nibbles. A write normally adds two and a read consumes two.

The hardware tests the count **before each nibble**. The half flag means the count is below a fixed threshold of 32768 bytes, regardless of the initial length. The end flag records an access at zero.

Each step below gives one result. For example, “3 writes” means three successive flag readings. A reset step samples the flags and then loads length zero, so these checks make no assumption about the count left by reset.

The program combines bit 2 (half) and bit 3 (end) of `$1803` with bit 0 (end) of `$180C`. This gives `$00` for neither flag, `$04` for half alone, `$09` for both end indications and `$0D` for all three bits. Plain decimal results count reads instead.

### 4. HALF FLAG

**Which side of the threshold does the last nibble see?**

The program loads lengths close to `$8000` and crosses the threshold in both directions. Starting at exactly `$8000`, the first nibble of a read brings the count below the threshold. The second nibble sees that lower count and sets half. A write from the same starting point leaves half clear.

Loading a length by itself leaves half unchanged. If a change appears one access early or late, check whether the implementation compares the count only once per byte or after the update.

| # | Steps in order | Flags after each step |
|---|---|---|
| 1–8 | Reset, length `$7FFE`, 3 writes, 3 reads | `$00 $00 $04 $04 $00 $00 $04 $04` |
| 9–14 | Reset, length `$7FFF`, read, 3 writes | `$00 $00 $04 $04 $04 $00` |
| 15–21 | Reset, length `$8000`, read, 2 writes, 2 reads | `$00 $00 $04 $04 $00 $00 $04` |
| 22–26 | Reset, length `$8000`, write, 2 reads | `$00 $00 $00 $00 $04` |
| 27–32 | Reset, length `$8002`, 4 reads | `$00 $00 $00 $00 $04 $04` |
| 33–39 | Reset, length `$FFFF`, 2 writes, 3 reads | `$00` each |

### 5. END FLAG

**Does end appear on the read that empties the counter or on the next one?**

A length of five needs six reads to signal end. The fifth leaves zero and the sixth finds it. To see what the ROM expects after that, follow the two nibbles of a read starting at zero.

The length behaves like an **18-bit nibble count**. The first nibble finds zero, sets end and subtracts one, wrapping to `$3FFFF`. The second sees the large count and clears half. With end set, reads stop subtracting but writes still add.

That explains checks 3–5. Two consecutive reads give `$09` each. The next write adds one to `$3FFFF`, wrapping to zero. Its second nibble sees zero, so both half and end are set and the result is `$0D`. Starting with a write at zero also leaves a small count and sets both flags.

A new length clears end while preserving half. Reset clears both. In checks 21 and 25 the numbers 6 and 4 count reads including the one that sets end. Counts of 5 and 3 suggest that reaching zero already set the flag.

| # | Steps in order | Flags or read count |
|---|---|---|
| 1–7 | Reset, length 0, 2 reads, write, 2 reads | `$00 $00 $09 $09 $0D $0D $0D` |
| 8–13 | Reset, length 1, 2 reads, write, read | `$00 $00 $04 $09 $0D $0D` |
| 14–18 | Reset, length 0, write, 2 reads | `$00 $00 $0D $0D $0D` |
| 19–25 | Reset, length 5, reads to the end, 2 writes, length 3, reads to the end | `$00 $00`, 6, `$0D $0D $04`, 4 |
| 26–29 | Reset, write, length `$FFFF`, read | `$00 $0D $04 $00` |
| 30–32 | Reset, write, reset | `$00 $0D $00` |

### 6. LONG LENGTH

**Can the counter keep growing after end and beyond 65535 bytes?**

The first two runs set end with a read or a write, then use long runs of writes to reach the half threshold. Writes continue to add to the count after end. Further reads still sample the flags but no longer subtract. For the long runs of 32767 or 65535 writes the code samples the flags only once, after the last write.

The last run starts at `$FFFF` bytes. The results fit a counter that wraps after `$40000` nibbles, or 131072 bytes. Adding 65537 bytes reaches zero. The next write finds zero and sets end. Earlier flags suggest a counter that wraps too soon, as a 16-bit byte counter would. Check 24 counts zero reads because end is already set. If the loop uses all 256 attempts it reports 255.

| # | Steps in order | Flags or read count |
|---|---|---|
| 1–7 | Reset, read, 32767 writes, write, read, 2 writes | `$00 $09 $0D $0D $0D $09 $09` |
| 8–16 | Reset, write, 3 reads, 32767 writes, write, read, write | `$00 $0D $0D $0D $0D $0D $09 $09 $09` |
| 17–24 | Reset, length `$FFFF`, write, 65535 writes, 3 writes, reads to the end | `$00 $00 $00 $00 $00 $0D $0D`, 0 |

### 7. LENGTH HELD

**Does bit 4 load the length once or keep it equal to the address?**

The CPU sets bit 4 of `$180D` with 3 in the address, changes the address to 1 and releases the bit. It takes two reads to see end, which identifies 1 as the length at release. The following runs make reads and writes while the bit stays set. Half still responds, but the count stays at the address value and zero cannot set end until release.

The final run loads 9, releases bit 4 and only then changes the address to 2. A result of three reads instead of ten would mean the length was still following the address.

| # | Steps in order | Flags or read count |
|---|---|---|
| 1–5 | Reset, hold 3, change address to 1, release, count reads to end | `$00 $00 $00 $00`, 2 |
| 6–11 | Reset, hold 2, 2 writes, release, count reads to end | `$00 $00 $04 $04 $04`, 3 |
| 12–17 | Reset, hold 4, 2 reads, release, count reads to end | `$00 $00 $04 $04 $04`, 5 |
| 18–23 | Reset, hold 0, 2 reads, release, read | `$00 $00 $04 $04 $04 $09` |
| 24–27 | Reset, load and release 9, change address to 2, count reads to end | `$00 $00 $00`, 10 |

## How soon the CPU can access memory again

Sound memory handles one nibble per [access slot](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory#access-slots). On the Duo tested, slots are about 12.4 fast CPU cycles apart and run independently of the CPU clock.

The previous tests allow each operation to finish. These two shorten the delay to see when new data becomes visible, when the busy bit clears and when the port accepts another request.

### 8. TIMES

**Does an access always take the same number of CPU cycles?**

At each delay the program makes 24 accesses to `$180A` and samples `$180C` that many fast CPU cycles later. It counts bit 2 for a pending write and bit 7 for a pending read. Varying the wait between trials changes where the access falls within a slot.

At the shortest delay all 24 accesses should still be pending. At the longest all should have finished. Seeing only one outcome at the middle delay suggests a fixed latency or incorrect slot timing.

| # | Access and sampling delay | Trials still busy out of 24 |
|---|---|---|
| 1–3 | Write, then sample at 7, 15 or 31 cycles | 24, 1–23, 0 |
| 4–6 | Read, then sample at 15, 23 or 37 cycles | 24, 1–23, 0 |

### 9. CLOSE READS

**Can a second read return a partly updated byte, and when is its request accepted?**

The program fetches `$50` into the buffer, leaving `$61 $72` next in memory. It loads length 1 and issues two reads with a gap of 5 to 31 fast CPU cycles in steps of 2, 24 times per spacing.

The first read must return `$50` and fetch `$61`, using up both nibbles of the count. After the pair settles the program samples the end flag in bit 0 of `$180C` and reads a third time.

If the second request was lost, end stays clear and the third read gives `$61`. The second read may have shown `$50`, `$60` (new high nibble only) or even `$61`. An accepted request must return `$61`, set end and leave `$72` for the third read.

These four combinations distinguish a partial buffer update from an actual advance. The program recognizes a complete byte from a lost request but does not require that outcome. These comparisons leave the exact first accepted spacing open. Counts stop increasing at 255.

If check 3 finds no `$60`, look for a buffer that updates both nibbles at once or leaves too little time to sample them separately. For a failure in check 4, first confirm that the buffer held `$50`. Then check that the returned data, pointer advance and length change agree.

| # | Trials counted | Expected |
|---|---|---|
| 1 | At 5 cycles, second reads returning the full `$61`, accepted or lost | 0 |
| 2 | At 31 cycles, accepted second reads | 24 |
| 3 | Across all 14 spacings, partial updates returning `$60` | 1–255 |
| 4 | Across all spacings, results outside the four combinations | 0 |

[Back to the CD-ROM tests](README.md)
