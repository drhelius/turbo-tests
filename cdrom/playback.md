# CD-ROM tests for ADPCM playback timing

The CD unit plays sound compressed with adaptive differential pulse-code modulation (ADPCM). The player takes one four-bit sample, or nibble, at a time from sound memory. The CPU supplies a length in bytes, selects a [playback rate](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback#playback-rate) at `$180E` and sets the play bit in `$180D`.

A **period** is the interval between samples. At the first period boundary after a fresh start the player sets its playing bit without taking data. One period later it takes the first nibble.

Group 3 times playback by polling registers. It checks timing, flags and memory position. A pass cannot validate the decoded audio. **Playing** is bit 3 of `$180C`. **Half** and **end** are bits 2 and 3 of `$1803`. Half reports whether the count was below 32768 bytes before the last nibble. All the sounds here are short, so the first nibble sets half and gives the program a convenient time reference.

For example, one byte contains two nibbles. The first sets half, the second leaves the counter at zero and the third finds zero and sets end. With [automatic stop](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback#reaching-the-end) enabled, the next two boundaries take no data. After another half-period the playing bit clears, 2.5 periods after end. Reporting completion as soon as the second nibble plays would give the wrong time for both end and idle.

RAM records 15–24 hold these results. The screen shows the first failed check `#` within each test. A missing playback calibration blocks the group with `$AD01`. An unfinished write to sound memory blocks later ADPCM tests with `$AD00`. **TIME** means a required event did not arrive within the wait limit.

## Measuring a sample period and the end of playback

The clock can vary between consoles. The program measures how long one nibble takes at rate 0 and uses **100 units per rate-0 period** throughout, even at faster rates. A [memory slot](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory#access-slots) is the time for one nibble access. The player takes a nibble every `18 × (16 − rate)` slots, or every 288 slots at rate 0.

Only the first check uses raw loop counts. A time measured from the start begins when the program sees playing turn on. A time measured from half begins one nibble later. The accepted ranges allow for the time the polling loop takes to notice each transition.

The `sound_bytes` table in `watch.asm` alternates small steps up and down to keep the sound quiet. The program can still distinguish nearby nibble positions by reading the bytes back.

### 1. RATES

**Do the four rate settings divide the same clock in the right proportions?**

The program times 1 byte and 9 bytes at rate 0, from playing to end. Subtracting the shorter time removes the common delay, leaving 8 bytes or 16 periods. Check 1 counts polling loop iterations for that difference. An ordinary iteration with unchanged flags takes 44 fast CPU cycles. Comparing the high byte when the low byte matches the limit adds six cycles if the loop continues.

A timeout or a difference outside 256–4095 iterations prevents calibration. Check 1 uses a tighter range. On the Duo tested, 16 periods at 288 slots per period and about 12.43 cycles per slot give `16 × 288 × 12.43 ÷ 44 ≈ 1302` iterations. The accepted range allows for clock differences and does not establish an exact frequency.

If only that check fails, compare the sound clock with CPU timing. The next four checks play 8 bytes, which take 17 periods through end. A period lasts in proportion to `16 − rate`, so rate 8 should halve the time. Errors confined to the faster rates point to the divider.

| # | Measurement | Expected |
|---|---|---|
| 1 | Polling loop iterations for 16 periods at rate 0 | 1000–1600 |
| 2 | Start to end at rate 0 | 1692–1708 |
| 3 | Start to end at rate 8 | 842–858 |
| 4 | Start to end at rate 12 | 417–433 |
| 5 | Start to end at rate 14 | 205–221 |

### 2. END

**How far apart are the first nibble, the end flag and the return to idle?**

The CPU writes `$60` to `$180D` to enable playback and automatic stop. It tries four lengths at rate 0, including zero. For a length of N bytes, end should come `2N + 1` periods after playing turns on. Even at zero, playback needs the first period to find the empty counter.

An end time short by 100 units suggests the last decrement set end too soon. If only the third check in each row fails, examine how long playing remains set after end.

| # | Length in bytes | Start to half | Start to end | End to idle |
|---|---|---|---|---|
| 1–3 | 0 | 94–106 | 92–108 | 244–256 |
| 4–6 | 1 | 94–106 | 292–308 | 244–256 |
| 7–9 | 2 | 94–106 | 492–508 | 244–256 |
| 10–12 | 8 | 94–106 | 1692–1708 | 244–256 |

### 3. NO STOP

**Can the player keep reading memory after it signals end?**

The setup reads sound memory at `$2000` before loading the length. This fetches `$08` into the [CPU read buffer](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory#reading-through-the-buffer) and leaves the shared read pointer at `$2001`. Playback moves that pointer but leaves the buffered byte alone.

With `$20` in `$180D`, bit 5 starts playback and bit 6 leaves automatic stop disabled. For two bytes at rate 0, the fifth nibble finds zero, sets end and takes one last step down on the 18-bit length counter. The count wraps to `$3FFFF` nibbles. One period later the sixth nibble sees that large count and clears half.

The program writes `$00` to stop 3.5 periods after end. It checks playing immediately, then waits for idle before reading memory.

Playback starts at `$2001` with `$18 $08 $28 $08 $38 $09`. Eight nibbles have passed by the stop, so the pointer should be at the fifth byte. The CPU still has `$08` buffered from before playback. The following two reads reveal whether the player actually advanced beyond the requested length. Bytes from an earlier position suggest that the pointer stopped advancing too soon.

| # | Observation | Expected |
|---|---|---|
| 1 | Playing bit immediately after the stop write | `$08` |
| 2 | Start to end | 492–508 |
| 3 | End to half clearing | 94–106 |
| 4–6 | Buffered byte, then bytes five and six | `$08 $38 $09` |

## What happens between sample boundaries

The next tests move CPU writes to different points within a period. A running clock makes two predictions. Starts should line up with earlier starts, and two stop requests of the same duration can have different effects depending on when the player sees them.

### 4. FREE CLOCK

**Does starting again move the sample clock?**

The program starts a 16-byte sound at rate 0, stops it, waits for idle, pauses and starts again. It measures the time between the two transitions to playing. A clock that keeps running puts the transitions a whole number of periods apart. The reported value is the distance to the nearest whole period. For example, an interval of 397 gives 3.

The waits below count polling loop iterations, with additional time spent in the surrounding code. If the distance varies with the wait even in checks 1–3, setting the play bit may be resetting the divider. If only checks 4–7 drift, inspect writes of the current rate. A failure confined to checks 6–7 points to the reset pulse before the second start.

| # | Requested waits in order | Action before restart | Distance to nearest period |
|---|---|---|---|
| 1–3 | 10, 37, 55 | No additional write | 0–7 each |
| 4–5 | 21, 48 | Write rate 0 again | 0–7 each |
| 6–7 | 30, 62 | Write rate 0 again and reset | 0–7 each |

### 5. RATE CHANGE

**How much of a sample period survives a change of speed?**

The program starts four bytes and changes the rate about a quarter or three quarters of the way from the first nibble to the second. It times half to end. One period lasts 100 units at rate 0 and 50 at rate 8, so the quarter points at rate 8 are near 13 and 37. The fraction already played counts at the old rate. The remainder runs at the new rate.

For a change from 0 to 8 at time 25, the remaining three quarters take about 37.5 units. Seven more periods of 50 give about 412.5 in total. Changing later delays the end when speeding up and advances it when slowing down. Results near 450 and 750 suggest the change waited for the next boundary. Results near 800 and 400 suggest the write had no effect.

| # | Rate change | Planned time after half | Half to end |
|---|---|---|---|
| 1–2 | 0 to 8 | 25, 75 | 400–424, 425–449 |
| 3–4 | 8 to 0 | 13, 37 | 775–799, 751–775 |

### 6. SHORT STOP

**Can a stop and restart fit between samples without delaying playback?**

After the first nibble of a four-byte sound at rate 0, the CPU writes `$00` and then `$60` to `$180D`. The first two gaps each last 70 units. Only the second spans a sample boundary, at time 100. If the player samples bit 5 only at the boundary, the first gap passes unnoticed.

Each boundary with play clear costs one period. After any such interruption the first boundary with play set starts the player again without consuming a nibble. That costs one more period. Checks 2 and 3 span one boundary each, despite gaps of 70 and 120 units. If the delay follows the gap length, the player may be stopping immediately on the CPU write.

| # | Stop and restart times after half | Boundaries missed | Half to end |
|---|---|---|---|
| 1 | 15 and 85 | 0 | 790–810 |
| 2 | 65 and 135 | 1 | 990–1010 |
| 3 | 40 and 160 | 1 | 990–1010 |
| 4 | 85 and 215 | 2 | 1090–1110 |

## Sharing the pointer and length with the CPU

Playback uses the same read pointer and length counter as the CPU. The CPU has a separate write pointer and keeps its buffered read byte during playback. These tests use all three properties to recover the player's position and to change how much sound remains.

### 7. MIDDLE BYTE

**Can the CPU resume reading halfway through a byte?**

As in NO STOP, the setup leaves `$08` buffered and the read pointer at `$2001`. A six-byte sound starts there with `$18 $08 $28 $08`. The CPU requests a stop 250 or 350 units after half, after three or four nibbles.

Once the player is idle, the first read returns the buffered `$08`. After three nibbles the next read joins the low `8` of `$08` to the high `2` of `$28`, producing `$82`. After four it returns `$28` intact.

Nine or eight nibbles remain. Either way the fifth CPU read finds zero, counting the buffered read because it also starts a fetch. With nine left, the last nibble finds zero and half stays set.

With eight, the first nibble of the final read finds zero and the next sees the wrapped count, clearing half. The loop tests bit 0 of `$180C` for end and stops at 20 reads if it never appears. The final half check uses bit 2 of `$1803`.

| # | Observation | Expected |
|---|---|---|
| 1–3 | First three reads after three nibbles | `$08 $82 $80` |
| 4 | Total reads through end | 5 |
| 5–7 | First three reads after four nibbles | `$08 $28 $08` |
| 8 | Total reads through end | 5 |
| 9–10 | Half bit after the last read, three then four nibbles played | `$04`, `$00` |

### 8. WRITES

**Does writing to another part of sound memory extend the current sound?**

Four bytes at rate 0 normally take 800 units from half to end. The CPU writes `$08` through `$180A` starting at address `$3000`, away from playback at `$2001`. The first write is planned 30 units after half and further writes follow at 100-unit intervals.

Each byte adds two nibbles to the shared length, delaying end by 200 units. A result near 800 suggests that the writes did not extend the length. For each missing 200 units, check for a lost write. If the data reached memory, check whether a playback decrement overwrote the increase in the shared count.

| # | CPU writes during playback | Half to end |
|---|---|---|
| 1 | 1 | 975–1025 |
| 2 | 2 | 1175–1225 |
| 3 | 5 | 1775–1825 |

### 9. NEW LENGTH

**Does loading a length replace the remainder of a sound already playing?**

The CPU starts four bytes at rate 0. After the first nibble it writes a new length to the address registers at `$1808–$1809` and pulses bit 4 of `$180D` from time 40 to 60 after half. Playback remains enabled throughout.

With N new bytes, end should come `2N + 1` periods after half. Loading zero therefore gives end at the very next sample boundary. A result near 800 suggests the load was ignored. Extra time proportional to the old remainder suggests the two lengths were added.

| # | New length in bytes | Half to end |
|---|---|---|
| 1 | 2 | 490–510 |
| 2 | 8 | 1690–1710 |
| 3 | 0 | 90–110 |

### 10. HELD BITS

**What changes when the length or address control stays set across a sample boundary?**

In a four-byte run the CPU holds bit 4 from time 40 to 540 after half, with 4 in the address registers. Five sample boundaries pass with the length held at four bytes. Nine more periods are needed to see end, giving 1400. Simply freezing the seven nibbles left after the first sample would give 1300.

In a separate 16-byte run the CPU selects `$2100` and sets bit 3 of `$180D` from time 40 to 140. The player reloads its pointer after the nibble at time 100, plays two nibbles at the new address and gets a stop request at 350. The next CPU fetch should start at `$2101`.

The program makes a second block at `$2100` by applying exclusive OR (XOR) with `$88` to each byte of the first block at `$2000`. The test removes that mask from the last two reads so the table shows the corresponding original bytes. Data from the first block would fail that comparison.

| # | Observation | Expected |
|---|---|---|
| 1 | Half to end with length held for five periods | 1390–1410 |
| 2 | Buffered CPU byte, unchanged | `$08` |
| 3–4 | Bytes at `$2101–$2102` (raw `$90 $80`) XORed with `$88` | `$18 $08` |

[Back to the CD-ROM tests](README.md)
