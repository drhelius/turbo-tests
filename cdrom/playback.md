# ADPCM playback

[Disc guide](README.md) · Group 3 · RAM records 15–24 (one-based)

Except for the initial calibration, times are hundredths of the measured rate-0 nibble period. The ranges include the measurement margin. If calibration fails, the group reports BLOCKED.

The [playback setup](watch.asm#L346) leaves `$08` in the CPU read buffer. The player starts at `$2001` with `$18 $08 $28 $08 $38 $09`. The second block at `$2100` contains the first block XOR `$88` byte by byte.

## 1. RATES

Subtract the playback time for 1 byte from the time for 9 bytes. The start delay cancels, leaving 16 rate-0 periods. Check 1 reports [watch-loop turns](watch.asm#L201).

A turn with unchanged flags normally takes 44 fast CPU cycles. If the low limit byte matches, comparing the high byte adds six cycles when the loop continues.

The other checks play 8 bytes, which is 17 periods, at rates 0, 8, 12 and 14. A period lasts in proportion to 16 minus the rate. If only check 1 fails, compare the ADPCM clock with the CPU timing of the measurement loop. If rate 0 is right and the others are not, look at the rate divider.

| # | Check | Expected |
|---|---|---|
| 1 | 16 periods at the rate 0, in turns of the loop that measures | 1000–1600 |
| 2–5 | From bit 3 of `$180C` to the end of 8 bytes, with the rates 0, 8, 12 and 14 | 1692–1708, 842–858, 417–433, 205–221 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_rates`](group-playback.asm#L24)

## 2. END

The test plays 0, 1, 2 and 8 bytes at rate 0 with `$60` in `$180D`, and times the flags from the moment bit 3 of `$180C` goes on. The first nibble comes one period later and turns on the half flag.

The end flag comes after 2N + 1 periods for N bytes, because it needs one more period that finds length 0. Bit 3 goes off 2.5 periods after that. An end that is always 100 too early means the flag comes when the length reaches 0. A wrong last interval points to the stop logic.

| # | Check | Expected |
|---|---|---|
| 1, 4, 7, 10 | From bit 3 of `$180C` to the half flag | 94–106 |
| 2, 5, 8, 11 | To the end flag, 2N + 1 periods | 92–108, 292–308, 492–508, 1692–1708 |
| 3, 6, 9, 12 | From the end flag until bit 3 of `$180C` is 0 | 244–256 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_end`](group-playback.asm#L53)

## 3. NO STOP

Two bytes play with `$20` in `$180D`, so bit 6 is off and the end does not stop the sound. The end flag still comes after 5 periods, and the half flag goes off one period later. The program stops the playback 3.5 periods after the end.

Bit 3 of `$180C` must still be on right after that write. The CPU then reads the old buffered byte and continues at the fifth byte. An earlier position means the pointer advanced too few nibbles before stopping.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 3 of `$180C` immediately after the `$00` in `$180D` that stops | `$08` |
| 2 | From the start to the end flag | 492–508 |
| 3 | From the end flag until the half flag is 0 | 94–106 |
| 4–6 | Three reads of the CPU: the old byte, and the ones from the fifth byte | `$08 $38 $09` |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_on`](group-playback.asm#L83)

## 4. FREE CLOCK

Each check starts the playback, stops it, waits and starts it again. It measures the time between the two moments when bit 3 of `$180C` goes on and takes the distance to the nearest whole period. The seven waits request 10, 37, 55, 21, 48, 30 and 62 turns of the watch loop. The calls around the loop also take time.

Checks 4–7 also write the same rate again, and checks 6 and 7 add a reset. None of this may move the sample clock. If the distance changes with the wait, the start restarts the divider. If only the last checks fail, look at the rate write or the reset.

| # | Check | Expected |
|---|---|---|
| 1–7 | Distance to the nearest whole period | 0–7 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_clock`](group-playback.asm#L150)

## 5. RATE CHANGE

The test plays 4 bytes and changes the rate about one quarter or three quarters of the way through the second period. The part already done must count, and only the rest runs at the new speed. A period at rate 8 lasts 50 hundredths.

Changing 0 to 8 later delays the end. Changing 8 to 0 later advances it. If early and late writes give the same result, inspect the duration. Values near 450 and 750 suggest a change deferred to the next period. Values near 800 and 400 suggest the write was ignored.

| # | Check | Expected |
|---|---|---|
| 1–2 | From the rate 0 to the 8, early and late. From the half flag to the end | 400–424, 425–449 |
| 3–4 | From the rate 8 to the 0, early and late | 775–799, 751–775 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_change`](group-playback.asm#L225)

## 6. SHORT STOP

After the first nibble of 4 bytes, the test writes `$00` to `$180D` and later `$60` again. The chip looks at the play bit only when a period starts. The gaps of checks 1 and 2 have the same length, but only the second contains a period start.

The first costs nothing and the second costs two periods. In general, each period start inside the gap loses one period, and the restart loses one more. If the delay follows the length of the gap, the stop acts immediately.

| # | Off and on again, after the half flag | Expected |
|---|---|---|
| 1 | At 15 and 85, inside a period | 790–810 |
| 2 | At 65 and 135, with one start inside | 990–1010 |
| 3 | At 40 and 160, longer, with one start inside | 990–1010 |
| 4 | At 85 and 215, with two starts inside | 1090–1110 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_stop`](group-playback.asm#L260)

## 7. MIDDLE BYTE

The test loads 6 bytes and stops after 3 nibbles, and then repeats with 4. The CPU first gets the byte that was in the buffer before the playback. Its next reads continue from the exact nibble where the sound stopped, so an odd stop gives bytes made of two neighbors, such as `$82`.

Nine remaining nibbles and eight both give END on the fifth CPU read. The bytes distinguish the two pointer positions, but the count alone cannot show whether the length kept the odd nibble.

| # | Check | Expected |
|---|---|---|
| 1–3 | After 3 nibbles, three reads | `$08 $82 $80` |
| 4 | Reads to the end, with these three | 5 |
| 5–7 | After 4 nibbles, three reads | `$08 $28 $08` |
| 8 | Reads to the end | 5 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_middle`](group-playback.asm#L298)

## 8. WRITES

The test plays 4 bytes at rate 0 and writes 1, 2 or 5 bytes to `$180A`, one in each period. The writes go to another area through the write pointer. Each one adds a byte to the length, so the end comes two periods later.

A result near 800 means that writes during playback do not change the length. If the delay does not grow by 200 for each write, look for lost writes or an update that collides with the playback count.

| # | Check | Expected |
|---|---|---|
| 1–3 | From the half flag to the end | 975–1025, 1175–1225, 1775–1825 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_writes`](group-playback.asm#L337)

## 9. NEW LENGTH

The test plays 4 bytes and pulses bit 4 of `$180D` between the first and second nibbles, with 2, 8 or 0 in the address. The new length replaces what was left, and the playback continues without a restart.

The end comes 2N + 1 periods after the half flag for a new length of N, so length 0 ends at the next period. A result near 800 means that the load was ignored. A result that also includes the old remainder means that the length was added.

| # | Check | Expected |
|---|---|---|
| 1–3 | From the half flag to the end | 490–510, 1690–1710, 90–110 |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_length`](group-playback.asm#L379)

## 10. HELD BITS

Bit 4 of `$180D` stays on across 5 period starts with 4 in the address. The sound continues, but the length stays at 4 until the bit goes off, so the end comes at 1400. A length that only freezes ends at 1300. The second part sets bit 3 across one period start with a new address.

The pointer moves there after that nibble, plays two more and stops at the second byte. The program applies an exclusive OR with `$88` to the last two reads. Bytes from the first area mean that the pointer did not move.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 4, from the half flag to the end of 4 bytes | 1390–1410 |
| 2–4 | Bit 3: three reads after two nibbles in the new place. The old byte, and the second and third bytes of that place, `$90` and `$80`, with an exclusive OR with `$88` | `$08 $18 $08` |

[Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) · [`playback_held`](group-playback.asm#L413)
