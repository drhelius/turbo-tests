# cdrom

This is a disc and not a ROM. It tests the CD-ROM unit: its registers, the ADPCM, the commands and the timing of the drive, the CD audio, the subcode and the Arcade Card. The document is [The CD-ROM unit](../docs/cdrom.md).

Load `cdrom.cue`, with `cdrom.bin` in the same folder and a System Card 3.0, and press RUN in the screen of the System Card. All the tests run without other buttons, and need a little more than one minute. Each group has its own page. Then the screen shows the number of tests that passed and failed in each group, and a list with only the ones that failed. These pages change by themselves.

To burn a CD-R, write the CUE as one session, disc at once, at a low speed. The tests are almost silent, but do not listen to them with a high volume.

The screen has the same format as in the [ROMs](../README.md#how-to-read-the-screen), with these additions:

- **TIME**: the hardware did not give an answer in time. The screen shows only this word, and the results in the RAM have the number of the first check after it. If the time ends when the test leaves the bus, after all its checks, it is one more than the last one of its table.
- **BLOCKED**: the test could not start or continue, because a command that it needs failed. GOT has the key and the code of the [error](../docs/cdrom.md#42-errors), or `$FF` and 1 to 3 if the drive did not end the command: 1 the bus was busy, 2 no answer, 3 a wrong phase. Look at the COMMANDS group first. In the ADPCM tests, `$AD00` is a write that did not end, and nothing writes in that memory after it. `$AD01` is a playback that does not work, so its period cannot be measured.
- **NONE**: the Arcade Card tests need an Arcade Card.

## Where to start

The first groups need only the registers. If READ POINTER fails, see it before the rest of the ADPCM. If the COMMANDS group fails, see it before DATA, CD AUDIO and SOUND, SUBCODE. If POSITION fails, the other tests of the audio cannot know where the pickup is.

Many correct values are ranges. The drive turns a disc, and each console has its own clock for the ADPCM, so two correct runs are different. The ranges have room for this.

- A **unit** is 1024 CPU cycles, 0.143 ms. A sector has 93.2 units.
- A **period** is the time of one half of a byte of ADPCM at the rate 0, about 0.5 ms. The times of the ADPCM are in hundredths of a period, and the program measures the period first. So they do not depend on the frequency of the ADPCM.

## Registers

See [The registers](../docs/cdrom.md#2-the-registers).

**1 – MASK BITS** writes `$1802` and reads its bits 2 to 6.

| # | Check | Expected |
|---|---|---|
| 1–7 | Write `$04`, `$08`, `$10`, `$20`, `$40`, `$7C` and `$00` | The same value |

**2 – NO COPIES** checks that `$1810–$181F` are not the first registers again.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$1800` without its low 3 bits, and the bits 2 to 6 of `$1802` | `$00` each |
| 3–16 | `$1810–$1817`, `$1819`, `$181B–$181F` | `$FF` each |

**3 – SUBCODE FLAG** uses the bytes of the [subcode](../docs/cdrom.md#8-the-subcode), that come every 974 cycles.

| # | Check | Expected |
|---|---|---|
| 1–2 | Bit 4 of `$1803` when a byte comes, in two reads | `$10` each |
| 3 | The same bit after a read of `$1807` | `$00` |
| 4–19 | 16 times, two reads of `$1807` together. The first one is EXP and the second one is GOT | The first one |
| 20 | IRQ2 in `$1403` with the flag on and `$1802` at 0 | `$00` |
| 21 | With `$10` in `$1802` | `$01` |
| 22 | With `$1802` at 0 again | `$00` |
| 23 | With `$10` in `$1802`, after a read of `$1807` | `$00` |

**4 – TWO REQUESTS** has the end of the ADPCM and the subcode asking at the same time. IRQ2 stays until both are removed.

| # | Check | Expected |
|---|---|---|
| 1 | Bits 3 and 4 of `$1803`, after a read with the length 0 | `$18` |
| 2–3 | IRQ2 after a read of `$1807`, and then after a new length for the ADPCM | `$01`, `$00` |
| 4–5 | IRQ2 after a new length, and then after a read of `$1807` | `$01`, `$00` |

**5 – DRIVE REQUESTS** sends `$DE` and looks at the bits 5 and 6 of `$1803`.

| # | Check | Expected |
|---|---|---|
| 1 | With a byte of data on the bus | `$40` |
| 2–3 | IRQ2 with `$20` and with `$40` in `$1802` | `$00`, `$01` |
| 4 | Signals of `$1800` after the four bytes | `$D8` |
| 5 | Bits 5 and 6 of `$1803` | `$20` |
| 6–7 | IRQ2 with `$40` and with `$20` in `$1802` | `$00`, `$01` |

## ADPCM memory

See [The pointers](../docs/cdrom.md#94-the-pointers) and [The length and its flags](../docs/cdrom.md#95-the-length-and-its-flags). The memory has seven zones of 14 different bytes, around the addresses `$1234`, `$5679`, `$1279`, `$5634`, `$0000`, `$0100` and `$8000`.

**1 – READ POINTER** moves the read pointer from `$5679` to `$1234` with six sequences of values in `$180D`. Each one has eight checks: two reads before the last `$00` of `$180D` and two after it, and then the same sequence with the four reads after the `$00`.

| # | Values of `$180D` before the `$00` | Reads before and after | Reads after |
|---|---|---|---|
| 1–8 | `$08`, the usual way to read | `$C9 $FC $CC $CF` | `$C9 $F9 $50 $5A` |
| 9–16 | `$0C` | `$C9 $FF $FF $FB` | `$C9 $FB $C7 $88` |
| 17–24 | `$0C $08` | `$C9 $CC $CC $CF` | `$C9 $CF $BC $78` |
| 25–32 | `$08 $0C $08` | `$C9 $CC $CC $CF` | `$C9 $CF $BC $78` |
| 33–40 | `$04` | `$C9 $FF $FF $95` | `$C9 $95 $05 $A3` |
| 41–48 | `$04 $08` | `$C9 $FC $CC $CF` | `$C9 $F9 $50 $5A` |

The bytes from `$1234` are `$CF $BC $78`, and the ones after the old place are `$F9 $50 $5A`. If a byte is right but one place early or late, look at the event of the bit 2. If its halves are of two places, look at when the pointer takes the address.

**2 – CHANGED ADDRESS** writes the address with the bit 3 of `$180D` on, and then reads through the edges of the memory.

| # | Check | Expected |
|---|---|---|
| 1–5 | A new low byte, `$1279`: one read, then `$180D` at 0 and four reads | `$C9 $F6 $6A $21 $16` |
| 6–10 | A new high byte, `$5634` | `$C9 $F7 $7B $45 $15` |
| 11–15 | Both bytes, `$5679` | `$C9 $F0 $0A $C9 $F9` |
| 16–21 | From `$0000`: one read, `$180D` at 0 and five reads | `$C9 $FA $A1 $1C $AD $7C` |
| 22–27 | From `$0100` | `$C9 $F0 $02 $6C $A0 $0B` |
| 28–33 | From `$8000` | `$C9 $F5 $51 $4A $AC $6D` |

**3 – WRITE POINTER** does the same with the writes. Each check has a sequence of writes to `$180D`, with the bytes `$E1` and `$D2` written to `$180A` between them. Then it reads the 98 bytes of the zones, and compares all of them. GOT is the first wrong byte of the memory, and EXP its correct value.

| # | Sequence of writes | Bytes that change |
|---|---|---|
| 1 | `$02`, `$E1`, `$00`, `$D2` | `$1234 = $D2`, `$5679 = $EA` |
| 2 | `$02`, `$00`, `$E1`, `$D2` | `$5679 = $E1`, `$567A = $D2` |
| 3–4 | `$03`, `$00`: `$E1` before or after the `$00` | `$5679 = $1D`, `$567A = $29`, or `$5679 = $0E`, `$567A = $1D`, `$567B = $29` |
| 5–6 | `$03`, `$02`, `$00`, the same two ways | `$1234 = $D2`, or `$1234 = $E1`, `$1235 = $D2` |
| 7–8 | `$02`, `$03`, `$02`, `$00` | The same as 5–6 |
| 9–10 | `$01`, `$00` | The same as 3–4 |
| 11–13 | `$02`, a new low byte, high byte or both, `$E1`, `$00`, `$D2` | `$1279`, `$5634` or `$5679` `= $D2` |

If all the bytes are right, GOT and EXP are the last byte of the zones, `$74`.

**4 – HALF FLAG**, **5 – END FLAG**, **6 – LONG LENGTH** and **7 – LENGTH HELD** do a list of steps, with one check after each one. The value is the sum of three bits: `$01` the bit 0 of `$180C`, `$04` the half flag, and `$08` the end flag of `$1803`. "Reads to the end" counts reads until the end flag. After the check of each reset, the program loads the length 0.

| HALF FLAG | Steps | Expected |
|---|---|---|
| 1–8 | Reset, length `$7FFE`, 3 writes, 3 reads | `$00 $00 $04 $04 $00 $00 $04 $04` |
| 9–14 | Reset, length `$7FFF`, read, 3 writes | `$00 $00 $04 $04 $04 $00` |
| 15–21 | Reset, length `$8000`, read, 2 writes, 2 reads | `$00 $00 $04 $04 $00 $00 $04` |
| 22–26 | Reset, length `$8000`, write, 2 reads | `$00 $00 $00 $00 $04` |
| 27–32 | Reset, length `$8002`, 4 reads | `$00 $00 $00 $00 $04 $04` |
| 33–39 | Reset, length `$FFFF`, 2 writes, 3 reads | `$00` each |

| END FLAG | Steps | Expected |
|---|---|---|
| 1–7 | Reset, length 0, 2 reads, write, 2 reads | `$00 $00 $09 $09 $0D $0D $0D` |
| 8–13 | Reset, length 1, 2 reads, write, read | `$00 $00 $04 $09 $0D $0D` |
| 14–18 | Reset, length 0, write, 2 reads | `$00 $00 $0D $0D $0D` |
| 19–25 | Reset, length 5, reads to the end, 2 writes, length 3, reads to the end | `$00 $00`, 6, `$0D $0D $04`, 4 |
| 26–29 | Reset, write, length `$FFFF`, read | `$00 $0D $04 $00` |
| 30–32 | Reset, write, reset | `$00 $0D $00` |

| LONG LENGTH | Steps | Expected |
|---|---|---|
| 1–7 | Reset, read, 32767 writes, write, read, 2 writes | `$00 $09 $0D $0D $0D $09 $09` |
| 8–16 | Reset, write, 3 reads, 32767 writes, write, read, write | `$00 $0D $0D $0D $0D $0D $09 $09 $09` |
| 17–24 | Reset, length `$FFFF`, write, 65535 writes, 3 writes, reads to the end | `$00 $00 $00 $00 $00 $0D $0D`, 0 |

| LENGTH HELD | Steps. The bit 4 of `$180D` stays on until "off" | Expected |
|---|---|---|
| 1–5 | Reset, address 3 with the bit on, address 1, off, reads to the end | `$00 $00 $00 $00`, 2 |
| 6–11 | Reset, address 2, 2 writes, off, reads to the end | `$00 $00 $04 $04 $04`, 3 |
| 12–17 | Reset, address 4, 2 reads, off, reads to the end | `$00 $00 $04 $04 $04`, 5 |
| 18–23 | Reset, address 0, 2 reads, off, read | `$00 $00 $04 $04 $04 $09` |
| 24–27 | Reset, length 9 and off, address 2, reads to the end | `$00 $00 $00`, 10 |

If only the half flag is wrong, look at the order: the chip looks at the count before it changes it. LONG LENGTH needs a count of 18 bits.

**8 – TIMES** does 24 accesses with different distances to the slots of the memory, and counts the ones that have not finished some cycles later. See [Reading and writing](../docs/cdrom.md#93-reading-and-writing).

| # | Check | Expected |
|---|---|---|
| 1–3 | Writes still pending 7, 15 and 31 cycles later | 24, 1–23, 0 |
| 4–6 | Reads still pending 15, 23 and 37 cycles later | 24, 1–23, 0 |

**9 – CLOSE READS** reads `$180A` two times, with 5 to 31 cycles between the reads, 24 times each distance. The length is 1, the memory has `$50 $61 $72`, and the first read asks for `$61`. Four results of the second read, a third one later and the end flag before the third one are possible: `$50`, `$61` and off, `$60`, `$61` and off, `$61`, `$61` and off, or `$61`, `$72` and on. Only the last one is a second read that was accepted.

| # | Check | Expected |
|---|---|---|
| 1 | At 5 cycles, second reads that were accepted or had the new byte | 0 |
| 2 | At 31 cycles, second reads that were accepted | 24 |
| 3 | In all, reads with the new high half and the old low half, `$60` | 1–255 |
| 4 | Results that are not one of the four | 0 |

## ADPCM playback

See [Playing ADPCM](../docs/cdrom.md#10-playing-adpcm). The values are hundredths of a period, and GOT can also have a small error of the loop that measures. All the bytes make only very small steps of the sound.

**1 – RATES**

| # | Check | Expected |
|---|---|---|
| 1 | 16 periods at the rate 0, in turns of the loop that measures | 1000–1600 |
| 2–5 | From the bit 3 of `$180C` to the end of 8 bytes, with the rates 0, 8, 12 and 14 | 1692–1708, 842–858, 417–433, 205–221 |

**2 – END** plays 0, 1, 2 and 8 bytes at the rate 0, with three checks for each length.

| # | Check | Expected |
|---|---|---|
| 1, 4, 7, 10 | From the bit 3 of `$180C` to the half flag | 94–106 |
| 2, 5, 8, 11 | To the end flag, 2N + 1 periods | 92–108, 292–308, 492–508, 1692–1708 |
| 3, 6, 9, 12 | From the end flag until the bit 3 of `$180C` is 0 | 244–256 |

**3 – NO STOP** plays 2 bytes with the bit 6 of `$180D` at 0, and stops 3.5 periods after the end.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 3 of `$180C` immediately after the `$00` in `$180D` that stops | `$08` |
| 2 | From the start to the end flag | 492–508 |
| 3 | From the end flag until the half flag is 0 | 94–106 |
| 4–6 | Three reads of the CPU: the old byte, and the ones from the fifth byte | `$08 $38 $09` |

**4 – FREE CLOCK** starts and stops seven times with different waits. The last ones write the rate again, and reset the ADPCM. The distance between two starts is a whole number of periods.

| # | Check | Expected |
|---|---|---|
| 1–7 | Distance to the nearest whole period | 0–7 |

**5 – RATE CHANGE** plays 4 bytes and changes the rate in the second period, in the first or in the third quarter of its time. The period at the rate 8 has 50 hundredths.

| # | Check | Expected |
|---|---|---|
| 1–2 | From the rate 0 to the 8, early and late. From the half flag to the end | 400–424, 425–449 |
| 3–4 | From the rate 8 to the 0, early and late | 775–799, 751–775 |

**6 – SHORT STOP** plays 4 bytes and turns the bits 5 and 6 of `$180D` off for a moment after the first half. The chip looks at them only at the start of a period.

| # | Off and on again, after the half flag | Expected |
|---|---|---|
| 1 | At 15 and 85, inside a period | 790–810 |
| 2 | At 65 and 135, with one start inside | 990–1010 |
| 3 | At 40 and 160, longer, with one start inside | 990–1010 |
| 4 | At 85 and 215, with two starts inside | 1090–1110 |

**7 – MIDDLE BYTE** stops after 3 and after 4 halves of 6 bytes. The reads of the CPU continue in that half.

| # | Check | Expected |
|---|---|---|
| 1–3 | After 3 halves, three reads | `$08 $82 $80` |
| 4 | Reads to the end, with these three | 5 |
| 5–7 | After 4 halves, three reads | `$08 $28 $08` |
| 8 | Reads to the end | 5 |

**8 – WRITES** plays 4 bytes and writes 1, 2 or 5 bytes while they play. Each one makes the playback two periods longer.

| # | Check | Expected |
|---|---|---|
| 1–3 | From the half flag to the end | 975–1025, 1175–1225, 1775–1825 |

**9 – NEW LENGTH** plays 4 bytes and loads the length 2, 8 or 0 in the second period.

| # | Check | Expected |
|---|---|---|
| 1–3 | From the half flag to the end | 490–510, 1690–1710, 90–110 |

**10 – HELD BITS** keeps the bit 4 of `$180D` on during 5 periods, and later the bit 3 during one.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 4: from the half flag to the end of 4 bytes | 1390–1410 |
| 2–4 | Bit 3: three reads after two halves in the new place. The old byte, and the second and third bytes of that place, `$90` and `$80`, with an exclusive OR with `$88` | `$08 $18 $08` |

## ADPCM transfer

See [From the disc to the ADPCM memory](../docs/cdrom.md#11-from-the-disc-to-the-adpcm-memory). If a transfer does not end, the test stops there. Many sectors of the disc have their own number and a CRC in each of their eight pages. "Good pages" is the number of pages that are right, and it has to be 8.

**1 – ONE SECTOR** reads three sectors. `$01` in `$180B` takes the first one. Another `$01` between two sectors turns off, so the CPU has the second one. `$01` with the request on the bus takes the third one.

| # | Check | Expected |
|---|---|---|
| 1 | `$180B` after the first sector | `$00` |
| 2 | Signals between the sectors | `$88` |
| 3 | `$180B` 0.4 ms after the second `$01` | `$00` |
| 4 | Signals 1 ms after the next request | `$C8` |
| 5 | Good pages of the second sector, from the CPU | `$08` |
| 6 | `$180B` after the third sector | `$00` |
| 7–8 | Status, and bytes left for the CPU | `$00` each |
| 9 | Good pages of the first sector in the ADPCM memory | `$08` |
| 10 | The byte that the CPU wrote after it | `$5A` |
| 11 | Good pages of the third sector | `$08` |

**2 – ALL SECTORS** reads three sectors with `$02`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Between the first two sectors: signals, and `$180B` | `$88`, `$02` |
| 3–4 | When the drive gives the status: signals, and `$180B` | `$D8`, `$02` |
| 5 | Status | `$00` |
| 6–8 | Good pages of the three sectors | `$08` each |
| 9 | The byte that the CPU wrote after them | `$5A` |

**3 – TWO SLOTS** transfers a sector and measures how long the half flag is on, in hundredths of a period. A period at the rate 0 has 288 slots, and each byte needs two.

| # | Check | Expected |
|---|---|---|
| 1 | With 512 bytes left to 32768 | 348–364 |
| 2 | With 1536 bytes left | 1059–1075 |

**4 – AND PLAYBACK** transfers a sector while the ADPCM plays at the rate 14. The playback takes bytes off the length at the same time.

| # | Check | Expected |
|---|---|---|
| 1 | `$180B` after the sector | `$00` |
| 2 | Time with the half flag on, with 1000 bytes left | 705–723 |
| 3 | Bit 3 of `$180C` after the transfer | `$08` |
| 4 | Status | `$00` |
| 5–6 | Good pages of the sector, and the byte after it | `$08`, `$5A` |

## Commands

See [The commands](../docs/cdrom.md#4-the-commands).

**1 – PHASES** sends four commands and keeps the kind of each phase that has a request: `$08` data, `$18` status, `$38` message. All the bytes of data together are one phase, and each request of status or message is another one.

| # | Command | Expected |
|---|---|---|
| 1–8 | TEST UNIT READY: result, phases, their kinds, bytes, status, message, and the bits of BSY and REQ after it | `$00 $02 $18 $38 $00 $00 $00 $00` |
| 9–17 | `$DE` with `$00`: the same, with three phases and 4 bytes | `$00 $03 $08 $18 $38 $04 $00 $00 $00` |
| 18–26 | `$DD`: 10 bytes | `$00 $03 $08 $18 $38 $0A $00 $00 $00` |
| 27–36 | READ of one sector: high byte of the number of bytes, and the same, with its low byte | `$08`, `$00 $03 $08 $18 $38 $00 $00 $00 $00` |

**2 – CONTENTS** reads the contents of the disc with `$DE`. The first check of each answer is its number of bytes, 4, or `$FF` if the command did not end well.

| # | Check | Expected |
|---|---|---|
| 1–5 | First and last track | 4, `$01 $11 $00 $00` |
| 6–10 | End of the disc | 4, `$15 $18 $58 $00` |
| 11–65 | Start and type of the 11 tracks, 5 checks each one | 4, and the table below |

| Track | Bytes | Track | Bytes |
|---|---|---|---|
| 1 | `$00 $02 $00 $00` | 7 | `$12 $54 $67 $00` |
| 2 | `$00 $49 $65 $04` | 8 | `$13 $36 $67 $00` |
| 3 | `$03 $20 $65 $00` | 9 | `$13 $52 $67 $00` |
| 4 | `$03 $32 $67 $00` | 10 | `$14 $04 $67 $00` |
| 5 | `$05 $32 $67 $00` | 11 | `$14 $22 $12 $04` |
| 6 | `$12 $12 $67 $00` | | |

**3 – NO TRACK** asks for the tracks `$00`, `$12`, `$1A`, `$99` and `$AA`, that do not exist, with 14 checks for each one.

| # of each track | Check | Expected |
|---|---|---|
| 1–3 | Result, status, and number of bytes | `$00 $02 $00` |
| 4 | Number of bytes of the explanation of the error, with `$03` | `$0A` |
| 5–14 | These bytes | `$70 $00 $05 $00 $00 $00 $00 $02 $00 $21` |

**4 – WRONG ORDER** sends `$DA` and `$D9` in different states. If the command is possible there are two checks: result `$00` and status `$00`. If not, there are four: result `$00`, status `$02`, key `$05` and code `$2C`. See [the table of `$DA`](../docs/cdrom.md#46-da-pause).

| # | State and command | Possible |
|---|---|---|
| 1–4 | Pause of `$D8`: `$DA` | No |
| 5–6 | Then `$D9` | Yes |
| 7–8 | Playing: `$D9` | Yes |
| 9–10 | Playing: `$DA` | Yes |
| 11–14 | After `$DA`: `$DA` | No |
| 15–18 | After `$DA`: `$D9` | No |
| 19–22 | After the end of the audio: `$DA` | No |
| 23–26 | After the end of the audio: `$D9` | No |
| 27–30 | After a READ: `$DA` | No |

**5 – STATES** checks the first byte of `$DD`.

| # | Moment | Expected |
|---|---|---|
| 1 | After a READ | `$03` |
| 2 | In the pause of `$D8` | `$02` |
| 3 | While the audio plays | `$00` |
| 4 | Immediately after `$DA` | `$03` |
| 5 | 73 ms later | `$01` |
| 6 | After the end of the audio | `$03` |

**6 – NEW SELECTION** sends a `$D8` that has to move 5000 sectors, and takes the bus 18 ms later. See [A command that is abandoned](../docs/cdrom.md#49-a-command-that-is-abandoned).

| # | Check | Expected |
|---|---|---|
| 1 | Signals during the movement | `$80` |
| 2–3 | A command `$FF` with a new selection: result and status | `$00`, `$02` |
| 4–5 | `$DD` during the movement: status and state | `$00`, `$03` |
| 6 | Signals of the bus in the next 2 seconds: no status comes from the old command | `$00` |
| 7 | State, that has 3 seconds more to change | `$02` |
| 8 | Sectors from the pickup to the place of the `$D8` | 1–20 |

## Data

See [Reading data](../docs/cdrom.md#6-reading-data).

**1 – CONTENTS** reads five sectors, one each time, and checks all their bytes. If the drive does not give exactly one sector, the value is 0.

| # | Check | Expected |
|---|---|---|
| 1–5 | Good pages of the sectors 4102, 5125, 13505, 64512 and 68607 | `$08` each |

**2 – 16 BITS** reads two sectors from 65535. Its address needs a third byte in the second one.

| # | Check | Expected |
|---|---|---|
| 1–2 | Sectors that came, and sectors with the right number | `$02` each |

**3 – 256 SECTORS** reads with a length of 0.

| # | Check | Expected |
|---|---|---|
| 1–2 | Sectors that came, and sectors with the right number | 256 each |

**4 – SECTOR TIME** reads 17 sectors with a fast loop.

| # | Check | Expected |
|---|---|---|
| 1 | Sectors with the right number | `$11` |
| 2 | Times between two sectors that have 91 to 95 units, of 16 | 13–16 |

**5 – SLOW READ** reads 9 sectors three times: with a loop that ends before the [deadline](../docs/cdrom.md#63-a-late-sector), with one that ends after it but before the next sector, and with a pause only in the first sector. A sector is late if it comes 512 units or more after the one before, because the disc has to turn again. It is normal if it comes after 91 to 95 units.

| # | Check | Expected |
|---|---|---|
| 1 | Fast loop: sectors with the right number | `$09` |
| 2 | Units to take one sector | 71–79 |
| 3–4 | Late sectors and normal ones, of 8 | 0–1, 6–8 |
| 5–6 | Slow loop: sectors, and units to take one | `$09`, 87–93 |
| 7 | Late sectors | 7–8 |
| 8 | Pause in one sector: sectors | `$09` |
| 9 | The next sector is late | `$01` |
| 10–11 | The other 7: late, and normal | 0–1, 5–7 |

If checks 2 and 6 are right and 7 is not, the drive waits for the program as if the disc could stop.

**6 – LATE BYTE** puts a pause of 2 ms before one byte of each sector. The place of the pause decides if the next sector is late.

| # | Pause before the byte | Sectors with the right number | Late sectors, of 6 | Normal ones |
|---|---|---|---|---|
| 1–3 | 1 | `$07` | 5–6 | 0–1 |
| 4–6 | 1540 | `$07` | 5–6 | 0–1 |
| 7–9 | 2046 | `$07` | 0–1 | 4–6 |
| 10–12 | 2047 | `$07` | 0–1 | 4–6 |

## CD audio

See [Playing audio](../docs/cdrom.md#7-playing-audio). All these tests use a silent part of the track 5.

**1 – POSITION** sends `$DD` while the audio plays.

| # | Check | Expected |
|---|---|---|
| 1–4 | State, control, track and index | `$00 $01 $05 $01` |
| 5 | Absolute time less the time in the track, in sectors: the start of the track | 24817 |
| 6–8 | Sectors that the position advanced: immediately, after 0.1 seconds and after one second | The time in sectors, with 2 of margin |

**2 – END MODES** plays with `$D8` and `$D9`, and measures in units from the last byte of `$D9`.

| # | Check | Expected |
|---|---|---|
| 1–3 | Mode 2, 75 sectors: time of the status, status, and state after it | 6950–10500, `$00`, `$03` |
| 4–5 | Mode 2, 150 sectors: time of the status, and state | 13940–17500, `$03` |
| 6 | Mode 3, 150 sectors: time of the status | 1–700 |
| 7 | State 0.4 seconds later | `$00` |
| 8–9 | Time when the state changes, and the new state | 13940–18000, `$03` |

**3 – PAUSE** sends 42 `$DD` in the [pause of `$D8`](../docs/cdrom.md#53-waiting-in-a-place).

| # | Check | Expected |
|---|---|---|
| 1 | State | `$02` |
| 2–41 | Sectors from the position to the place of the `$D8` | 3–17 |
| 42–43 | Times that the position went forward, and back | 10–40, 1–20 |
| 44 | Sectors between the nearest position and the farthest one | 5–14 |
| 45 | Sectors of the longest movement back | 4–14 |
| 46 | State | `$02` |

**4 – LATE STATUS** takes the bus from a `$D9` with mode 2 to send a `$DD`. In this test and in the next ones, the command that takes the bus is a `$FF`, that does not exist, and the other one comes after it. At the end of the audio, the drive gives the [status of the `$D9`](../docs/cdrom.md#49-a-command-that-is-abandoned) without any command.

| # | Check | Expected |
|---|---|---|
| 1–2 | Status and state of the `$DD` | `$00` each |
| 3 | Time from the `$DD` to the new request, in sectors | The sectors that were left, with 3 of margin |
| 4–7 | First kind of phase, number of phases, status and message | `$18 $02 $00 $00` |
| 8–9 | Signals of the bus in the next 0.2 seconds, and state | `$00`, `$03` |

**5 – CUT ANSWER** takes five bytes of a `$DD` near the end of the audio, and leaves the sixth one, the seconds, on the bus.

| # | Check | Expected |
|---|---|---|
| 1–2 | Mode 2, before the end: signals and byte | `$C8 $02` |
| 3–4 | After the end: signals, and the same byte | `$D8 $02` |
| 5–6 | After its ACK: the real status | `$D8 $00` |
| 7–8 | The message | `$F8 $00` |
| 9 | BSY after it | `$00` |
| 10–11 | Mode 3, before the end | `$C8 $02` |
| 12–13 | After the end nothing changes | `$C8 $02` |
| 14–15 | Bytes left in the answer, and status | `$05 $00` |

**6 – NO STATUS** takes the bus from a `$D9` with mode 2, and sends a READ or a `$DA`. Both remove the status that LATE STATUS looks for.

| # | Check | Expected |
|---|---|---|
| 1 | Status of a `$DD` after the `$FF` that takes the bus | `$00` |
| 2–3 | Three sectors of a READ: the ones that came, and the good ones | `$03` each |
| 4 | Signals of the bus in the next 2 seconds | `$00` |
| 5 | Status of `$DA` | `$00` |
| 6–7 | Signals of the bus in the next 2 seconds, and state | `$00`, `$01` |

**7 – REPEAT** plays 30 sectors with the mode 1. See [The repetition](../docs/cdrom.md#74-the-repetition).

| # | Check | Expected |
|---|---|---|
| 1–3 | First end: signals, `$1801`, and bits 5 and 6 of `$1803` | `$C8 $00 $40` |
| 4 | Units from the last byte of `$D9` | 2750–6500 |
| 5–7 | Second end, after an ACK: the same three values | `$C8 $00 $40` |
| 8 | Units from the first end. The audio is not continuous | 3500–7000 |
| 9 | The ACK of the second end comes 0.45 seconds late. Units from the second end to the next request | 3500–7000 |

If check 8 has about 2800, the audio repeats without the silence. If check 9 is 0 there was no new request of data, and if it is too long, the audio can be waiting for the ACK.

## Sound, subcode

The track 6 has steady levels of 22.5 sectors. The first two are 2048 and −2048 in the right channel, and the last two the same in the left one.

**1 – CHANNELS** takes 64 [samples](../docs/cdrom.md#75-the-samples) with 2048 in the left channel and 1 in the right one.

| # | Check | Expected |
|---|---|---|
| 1 | Samples with the bit 1 of `$1803` on, the left channel | 8–56 |
| 2–3 | Lowest and highest sample of the left channel | 1600–2100 |
| 4 | Samples of the right channel out of −16 to 16 | `$00` |
| 5 | Changes of the value or the channel without a new write to `$1805` | `$00` |
| 6 | A sample of the left channel stays without a new write for 0.36 seconds, while the audio changes to −2048: 0 if the value and the channel are the same | `$00` |
| 7 | A new sample of the left channel | −2100 to −1600 (63436–63936) |

**2 – RIGHT PLACE** looks at the samples of the sector that `$DD` gives, near two changes of level.

| # | Check | Expected |
|---|---|---|
| 1–2 | Right channel, before the change: position and sample | 54982–54986, 1600–2100 |
| 3–4 | Right channel, after it | 54993–54997, −2100 to −1600 (63436–63936) |
| 5–6 | Left channel, before the change | 55162–55166, 1600–2100 |
| 7–8 | Left channel, after it | 55173–55177, 63436–63936 |

**3 – LAST SECTOR** ends the audio in the first sector of a level of 2048, and then one sector before. The level before it is a sample from −512 to −65, and the level of 2048 is one of 1024 or more.

| # | Check | Expected |
|---|---|---|
| 1 | The level before it, −256, sounds | `$01` |
| 2 | Units with the level of 2048: the last sector is included | 56–110 |
| 3 | Samples with that level | 32–255 |
| 4–5 | The first two checks with the end one sector before | `$01`, 0–25 |

**4 – BYTE RATE** counts the bytes of the [subcode](../docs/cdrom.md#8-the-subcode).

| # | Check | Expected |
|---|---|---|
| 1 | Bytes in 7000 units, one second | 7285–7432 |

**5 – Q FRAMES** decodes the Q channel of 7425 bytes, about one second of audio.

| # | Check | Expected |
|---|---|---|
| 1 | Frames with a good CRC and a position | 60–76 |
| 2 | Frames where the two times, in the disc and in the track, are one sector after the ones of the frame before | 55–76 |
| 3 | Frames with another control, track or index, or without a zero in the byte 6 | `$00` |
| 4 | Absolute time less the time in the track, in the last good frame | 24817 |

**6 – PREGAP** waits in the index 00 of the track 8, and then after its start.

| # | Check | Expected |
|---|---|---|
| 1–3 | Control, track and index | `$01 $08 $00` |
| 4 | Position plus the time in the track, that goes down to the start | 61117 |
| 5–8 | After the start: control, track, index, and position less the time in the track | `$01 $08 $01`, 61117 |

**7 – INDEXES** waits in three indexes of the track 4. The time in the track always counts from the index 01.

| # | Check | Expected |
|---|---|---|
| 1–4 | Control, track, index, and position less the time in the track | `$01 $04 $01`, 15817 |
| 5–8 | The same in the index 02 | `$01 $04 $02`, 15817 |
| 9–12 | The same in the index 03 | `$01 $04 $03`, 15817 |

**8 – EMPHASIS** waits in the track 7, that has the flag of pre-emphasis.

| # | Check | Expected |
|---|---|---|
| 1–3 | Control, track and index of `$DD` | `$11 $07 $01` |
| 4 | Type of the track from `$DE` | `$00` |
| 5–6 | Control and track of a frame of the Q channel | `$11 $07` |

## Arcade Card

See [The Arcade Card](../docs/cdrom.md#14-the-arcade-card).

**1 – REGISTERS** writes a different value in the registers 2 to 8 of the four ports, and reads them after all the writes.

| # | Check | Expected |
|---|---|---|
| 1–12 | Port 0: registers 2 to 8, and 11 to 15 | `$A5 $A4 $A3 $A2 $A1 $A0 $AF`, and `$FF` five times |
| 13–48 | Ports 1, 2 and 3, 12 checks each one | The low byte of the address exclusive or `$A7`, and `$FF` five times |
| 49–50 | Control of the ports 0 and 3 after `$D5` and `$AA` | `$55`, `$2A` |
| 51–55 | `$1A42`, `$1A72`, `$1A82`, `$1AC2` and `$1AD2` | `$FF` each |

**2 – SHIFTER** writes `$81C2A5F3`, and then a count to `$1AE4` or `$1AE5`. Each row has five checks: the count read back, and the four bytes of the result, the low one first.

| # | Count | Shift, `$1AE4` | # | Rotation, `$1AE5` |
|---|---|---|---|---|
| 1–5 | `$01` | `$03854BE6` | 36–40 | `$03854BE7` |
| 6–10 | `$07` | `$E152F980` | 41–45 | `$E152F9C0` |
| 11–15 | `$08` | `$0081C2A5` | 46–50 | `$F381C2A5` |
| 16–20 | `$0F` | `$40E152F9` | 51–55 | `$C0E152F9` |
| 21–25 | `$00` | `$81C2A5F3` | 56–60 | `$81C2A5F3` |
| 26–30 | `$31`, that is `$01` | `$03854BE6` | 61–65 | `$03854BE7` |
| 31–35 | `$F8`, that is `$08` | `$0081C2A5` | 66–70 | `$F381C2A5` |

| # | Check | Expected |
|---|---|---|
| 71–75 | `$12345678` with a shift of 3 | `$03`, `$91A2B3C0` |
| 76–79 | Then `$FF` in `$1AE1` and a shift of 4 | `$1A2FFC00` |

**3 – ADDRESS** has nine combinations of control, base and offset. The port 3 writes a number in each of the nine addresses and the port 0 reads it, checks 1 to 9. Then the port 0 writes and the port 3 reads, checks 10 to 18.

| # | Control | Base | Offset | Address |
|---|---|---|---|---|
| 1, 10 | `$02` | `$000010` | `$7FFF` | `$00800F` |
| 2, 11 | `$02` | `$000010` | `$8000` | `$008010` |
| 3, 12 | `$0A` | `$000010` | `$8000` | `$1F8010` |
| 4, 13 | `$0A` | `$000020` | `$7FFF` | `$00801F` |
| 5, 14 | `$08` | `$001234` | `$5678` | `$001234` |
| 6, 15 | `$02` | `$1FFFFE` | `$0003` | `$000001` |
| 7, 16 | `$00` | `$E00040` | `$0000` | `$000040` |
| 8, 17 | `$0A` | `$FF0005` | `$FFF0` | `$1EFFF5` |
| 9, 18 | `$02` | `$FFFFF0` | `$0030` | `$000020` |

The correct value is `$09` for the first row, `$08` for the second one, and so on, and `$F6`, `$F7`… in the second part.

**4 – INCREMENT** does three accesses. Each row has five checks: the three bytes of the base and the two of the offset, the low one first.

| # | Control | Base | Offset | Increment | Base after | Offset after |
|---|---|---|---|---|---|---|
| 1–5 | `$01` | `$000100` | `$FFFE` | `$0001` | `$000100` | `$0001` |
| 6–10 | `$11` | `$1FFFFE` | `$1234` | `$0001` | `$200001` | `$1234` |
| 11–15 | `$11` | `$FFFFFE` | `$0000` | `$0001` | `$000001` | `$0000` |
| 16–20 | `$11` | `$030001` | `$0000` | `$FFFF` | `$05FFFE` | `$0000` |
| 21–25 | `$15` | `$030001` | `$0000` | `$FFFF` | `$02FFFE` | `$0000` |
| 26–30 | `$15` | `$000100` | `$55AA` | `$7FFF` | `$0180FD` | `$55AA` |
| 31–35 | `$13` | `$000200` | `$0010` | `$0100` | `$000500` | `$0010` |
| 36–40 | `$03` | `$000200` | `$8000` | `$8001` | `$000200` | `$0003` |
| 41–45 | `$05` | `$000300` | `$0002` | `$FFFF` | `$000300` | `$FFFF` |
| 46–50 | `$0B` | `$000400` | `$7FFE` | `$0001` | `$000400` | `$8001` |
| 51–55 | `$16` | `$000500` | `$0010` | `$0005` | `$000500` | `$0010` |

| # | Check | Expected |
|---|---|---|
| 56–58 | Three writes with an increment of 1, read with another port from the first address | `$A1 $A2 $A3` |

**5 – ADD OFFSET** writes one register, and reads the base and the offset, five checks for each row.

| # | Control | Base | Offset | Write | Base after | Offset after |
|---|---|---|---|---|---|---|
| 1–5 | `$20` | `$001000` | `$1234` | 5: `$56` | `$002256` | `$1256` |
| 6–10 | `$20` | `$001000` | `$1234` | 6: `$56` | `$001000` | `$5634` |
| 11–15 | `$20` | `$001000` | `$1234` | 10: `$56` | `$001000` | `$1234` |
| 16–20 | `$40` | `$001000` | `$1234` | 5: `$56` | `$001000` | `$1256` |
| 21–25 | `$40` | `$001000` | `$1234` | 6: `$56` | `$006634` | `$5634` |
| 26–30 | `$40` | `$001000` | `$1234` | 10: `$56` | `$001000` | `$1234` |
| 31–35 | `$60` | `$001000` | `$1234` | 5: `$56` | `$001000` | `$1256` |
| 36–40 | `$60` | `$001000` | `$1234` | 6: `$56` | `$001000` | `$5634` |
| 41–45 | `$60` | `$001000` | `$1234` | 10: `$56` | `$002234` | `$1234` |
| 46–50 | `$00` | `$001000` | `$1234` | 10: `$56` | `$001000` | `$1234` |
| 51–55 | `$20` | `$001000` | `$1234` | 5: `$34`, the same value | `$002234` | `$1234` |
| 56–60 | `$40` | `$001000` | `$1234` | 6: `$12`, the same value | `$002234` | `$1234` |
| 61–65 | `$48` | `$012000` | `$0010` | 6: `$FF` | `$011F10` | `$FF10` |
| 66–70 | `$40` | `$012000` | `$0010` | 6: `$FF` | `$021F10` | `$FF10` |
| 71–75 | `$68` | `$000010` | `$8000` | 10: `$00` | `$FF8010` | `$8000` |
| 76–80 | `$60` | `$FFFFF0` | `$0020` | 10: `$00` | `$000010` | `$0020` |

**6 – BANKS** uses the ports with the banks `$40–$43`.

| # | Check | Expected |
|---|---|---|
| 1 | Low byte of the base after a TII of 16 bytes to the bank `$40` | `$50` |
| 2–5 | One read in each bank, at the offset `$1234`, with the bases in four consecutive addresses | `$3C $A5 $01 $FE` |
| 6–9 | Low bytes of the four bases | `$41 $42 $43 $44` |
| 10 | Low byte of the base of the port 1 after a TII of 8 bytes from the bank `$41` | `$4A` |
| 11–18 | These 8 bytes | `$01 $FE $77 $10 $C8 $5B $92 $0D` |

**7 – LOST WRITE** has `$10 $20 $30` at the address `$012340`, and an increment of 1. After each instruction there are four checks: the low byte of the base, and the three bytes. See [Time](../docs/cdrom.md#143-time).

| # | Instruction | Expected |
|---|---|---|
| 1–4 | INC, high speed. The write is lost | `$41`, `$10 $20 $30` |
| 5–8 | TSB, high speed | `$41`, `$10 $20 $30` |
| 9–12 | TII of one byte from the port to itself, high speed | `$41`, `$10 $20 $30` |
| 13–16 | INC, low speed. The write goes to the next address | `$42`, `$10 $11 $30` |
| 17–20 | The same TII, low speed | `$42`, `$10 $10 $30` |
| 21–24 | LDA and STA, high speed | `$42`, `$10 $10 $30` |
| 25 | TII of one byte from the data to the register 7, high speed: the register | `$10` |
| 26–29 | The base, that advanced with the old increment, and the bytes | `$41`, `$10 $20 $30` |

## The disc

`disc.py` makes the image. All the numbers are LBA.

| Track | Start | Contents |
|---|---:|---|
| 1 | 0 | Audio, silence |
| 2 | 3590 | Data: the program, and numbered sectors from 4102 and from 13490 |
| 3 | 14915 | Audio, silence |
| 4 | 15817 | Audio, silence. Index 02 at 17317 and index 03 at 18067 |
| 5 | 24817 | Audio, silence |
| 6 | 54817 | Audio: levels and simple signals |
| 7 | 57967 | The same, with pre-emphasis |
| 8 | 61117 | Audio, silence. Its pregap starts at 60967 |
| 9 | 62317 | Audio, silence, with an ISRC code |
| 10 | 63217 | Audio, silence |
| 11 | 64512 | Data: numbered sectors |
| End | 68758 | |

The [results in the RAM](../README.md#results-in-the-ram) have the same format as in the ROMs, with two more states: 4 for a test that needs hardware that is not there, and 5 for BLOCKED, where the value is the error. State 3 is TIME. There are always 62 results, one for each test in the order of this page, and the totals do not count the ones with the state 4.

## Building

`make` needs PCEAS and `isolink`, from [HuC](https://github.com/pce-devel/huc), and Python 3.6 or later.
