# CD audio

[Disc guide](README.md) · Group 7 · RAM records 41–47 (one-based)

These checks use the silent portion of track 5. One time unit is 1024 fast CPU cycles. A sector is about 93.2 units. POSITION must work before the later checks can determine where playback is.

### Interpreting a failed read

The position checks use the reply bytes from `$DD`. If a value looks impossible, check the status and reply length first. Some callers use the fields even when the reply is incomplete. An unread byte can retain the fill value `$EE`.

For CUT ANSWER and REPEAT, a five-second timeout can leave the high byte of the elapsed counter in GOT. A reported `$88` for a requested phase, or `$80` for the masked BSY check in CUT ANSWER, can mean the wait expired. REPEAT check 9 reports 0 on this path.

## 1. POSITION

The program plays from LBA 24900 in track 5 and reads the state and Q position with `$DD`. Convert absolute MSF to sectors and subtract 150 to get the LBA. Subtracting elapsed track sectors must then give the track start, LBA 24817.

Three more commands follow after waits of 20, 700 and 7000 units, and the position must advance by the elapsed time at 75 sectors per second, with 2 sectors of margin. A position that advances once per command fails the longer waits.

| # | Check | Expected |
|---|---|---|
| 1–4 | State, control, track and index | `$00 $01 $05 $01` |
| 5 | LBA minus elapsed track sectors | 24817 |
| 6–8 | Sectors that the position advanced, after waits of about 2.9 ms, 0.1 seconds and one second | The time in sectors, with 2 of margin |

[Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [`audio_position`](group-audio.asm#L38)

## 2. END MODES

Mode 2 holds the bus until playback ends. Mode 3 completes the command while the audio continues. The end sector is included in both modes.

Checks 1, 4 and 6 measure elapsed units from the last `$D9` byte through bus release, including status and message. A short mode 2 time suggests early completion. These times alone cannot isolate the first status request. Only the 75-sector mode 2 run compares the status byte itself.

Check 8 measures to the end of the polling loop, including the final delay of about 18 ms after the first nonplaying reply.

| # | Check | Expected |
|---|---|---|
| 1–3 | Mode 2, 75 sectors: time to bus release, status, and state after it | 6950–10500, `$00`, `$03` |
| 4–5 | Mode 2, 150 sectors: time to bus release, and state | 13940–17500, `$03` |
| 6 | Mode 3, 150 sectors, time to bus release | 1–700 |
| 7 | State 0.4 seconds later | `$00` |
| 8–9 | Time when the state changes, and the new state | 13940–18000, `$03` |

[Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [`audio_modes`](group-audio.asm#L108)

## 3. PAUSE

After pausing at LBA 24900, wait 0.4 seconds and issue 42 position queries. During a normal pause the pickup reads toward the target, jumps back and repeats. Checks 2–41 require each reported position to stay 3–17 sectors short of the target.

A frozen reply can meet the distance limits but fails the movement counts. An isolated out-of-range reading can instead reflect a mechanical excursion. The limits apply to this passage.

A frozen position can pass the distance checks but fails the counts of forward and backward moves. A position that never jumps back leaves the range or fails check 43.

| # | Check | Expected |
|---|---|---|
| 1 | State | `$02` |
| 2–41 | Sectors from the position to the place of the `$D8` | 3–17 |
| 42–43 | Times that the position went forward, and back | 10–40, 1–20 |
| 44 | Sectors between the nearest position and the farthest one | 5–14 |
| 45 | Sectors of the longest movement back | 4–14 |
| 46 | State | `$02` |

[Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [`audio_pause`](group-audio.asm#L143)

## 4. LATE STATUS

The program starts 150 sectors with `$D9` mode 2, takes the bus with the unknown command `$FF`, and then sends a complete `$DD`. The old `$D9` stays active. At the end of the audio the drive takes the free bus by itself and gives the status of the `$D9` and its message.

If check 3 is far too long and no more checks run, the drive dropped that status when it lost the bus. The next tests also use `$FF` to take the bus.

| # | Check | Expected |
|---|---|---|
| 1–2 | Status and state of the `$DD` | `$00` each |
| 3 | Sectors from the end of `$DD` until BSY rises | The sectors that were left, with 3 of margin |
| 4–7 | First kind of phase, number of phases, status and message | `$18 $02 $00 $00` |
| 8–9 | Signals of the bus in the next 0.2 seconds, and state | `$00`, `$03` |

[Taking the bus from a command](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) · [`audio_late`](group-audio.asm#L232)

## 5. CUT ANSWER

The program sends a `$DD` about 8 sectors before the audio ends, takes five bytes and leaves the sixth, the seconds of the track time, on the bus. With mode 2, the end of the audio changes the phase to status while `$1801` still has that `$02`.

After its ACK, a second status request has the real `$00`. With mode 3 the phase does not change, and the `$DD` gives its last five bytes. A drive that finishes the answer in mode 2 fails check 3, and one that gives the real status at once fails check 4.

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

[Taking the bus from a command](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) · [`audio_cut`](group-audio.asm#L287)

## 6. NO STATUS

The program takes the bus from a `$D9` with mode 2 and then sends a three-sector READ, or in a second run a `$DA`. Both commands cancel the status that LATE STATUS expects at the end of the audio.

The program watches the free bus for 2 seconds, past the moment when the 150 sectors would have ended. A signal in check 4 or 6 means that the old `$D9` is still pending after the new command.

| # | Check | Expected |
|---|---|---|
| 1 | Status of a `$DD` after the `$FF` that takes the bus | `$00` |
| 2–3 | Three sectors of a READ: the ones that came, and the good ones | `$03` each |
| 4 | Signals of the bus in the next 2 seconds | `$00` |
| 5 | Status of `$DA` | `$00` |
| 6–7 | Signals of the bus in the next 2 seconds, and state | `$00`, `$01` |

[Taking the bus from a command](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) · [`audio_cancel`](group-audio.asm#L378)

## 7. REPEAT

The program plays 30 sectors with `$D9` mode 1, which puts a data request with the byte `$00` on the bus at the end of each pass. The next pass starts a whole number of turns after the one before, so there is silence between them and requests are farther apart than the 0.4 seconds of audio.

The ACK of the second request comes 0.45 seconds late, but the repetition does not wait for it.

| # | Check | Expected |
|---|---|---|
| 1–3 | First end: signals, `$1801`, and bits 5 and 6 of `$1803` | `$C8 $00 $40` |
| 4 | Units from the last byte of `$D9` | 2750–6500 |
| 5–7 | Second end, after an ACK: the same three values | `$C8 $00 $40` |
| 8 | Units from the first end. The audio is not continuous | 3500–7000 |
| 9 | The ACK of the second end comes 0.45 seconds late. Units from the second end to the next request | 3500–7000 |

If check 8 has about 2800, the audio repeats without the silence. If check 9 is 0, the request was absent, the phase was wrong or `$1801` differed from `$00`. A result above 7000 suggests that playback waited for the deliberately delayed ACK.

[Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [`audio_repeat`](group-audio.asm#L411)
