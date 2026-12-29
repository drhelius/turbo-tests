# Commands

[Disc guide](README.md) · Group 5 · RAM records 29–34 (one-based)

The transaction result describes the bus exchange. `$00` means it completed, even when the drive status reports an error. Check both fields before interpreting the reply bytes.

## 1. PHASES

The program acknowledges every byte of TEST UNIT READY, `$DE`, `$DD` and a one-sector READ through `$1802`, and records each kind of phase that has a request. The kinds are `$08` data, `$18` status and `$38` message.

The first three commands compare the low byte of the reply count. READ checks both bytes. A run of data bytes counts as one phase, but every status or message request counts separately, so an extra status changes the phase count.

A drive that keeps BSY on after the message shows TIME at the first check of that command (1, 9, 18 or 27).

| # | Command | Expected |
|---|---|---|
| 1–8 | TEST UNIT READY: result, phases, their kinds, bytes, status, message, and the bits of BSY and REQ after it | `$00 $02 $18 $38 $00 $00 $00 $00` |
| 9–17 | `$DE` with `$00`: the same, with three phases and 4 bytes | `$00 $03 $08 $18 $38 $04 $00 $00 $00` |
| 18–26 | `$DD`: 10 bytes | `$00 $03 $08 $18 $38 $0A $00 $00 $00` |
| 27–36 | READ of one sector: high byte of the number of bytes, and the same, with its low byte | `$08`, `$00 $03 $08 $18 $38 $00 $00 $00 $00` |

[Command and data phases](https://github.com/drhelius/turbo-tests/wiki/CD-bus) · [`commands_phases`](group-commands.asm#L40)

## 2. CONTENTS

The program sends `$DE` in its three modes and compares every reply byte with the layout of this disc. Mode `$00` gives the first and last track, `$01` the end of the disc, and `$02` the start and type of each of the 11 tracks.

Track numbers and times are BCD, the times include the 150-sector offset, and a start is index `01`, not the pregap. The first check of each answer is its byte count, 4, or `$FF` if the command did not end well.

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

[Command and data phases](https://github.com/drhelius/turbo-tests/wiki/CD-bus) · [`commands_contents`](group-commands.asm#L135)

## 3. NO TRACK

The program asks `$DE` mode `$02` for tracks `$00`, `$12`, `$1A`, `$99` and `$AA`, which do not exist on this 11-track disc. The drive must skip the data phase and give status `$02`.

REQUEST SENSE then returns ten bytes with key `$05` and code `$21`. A drive that answers `$00` or `$AA` with a disc position fails the status and byte count checks. Each track has 14 checks. The byte-count comparison uses only the low byte.

Use check numbers 1–14, 15–28, 29–42, 43–56 and 57–70 respectively. Subtract the group offset (0, 14, 28, 42 or 56) to use the table.

| # of each track | Check | Expected |
|---|---|---|
| 1–3 | Result, status, and number of bytes | `$00 $02 $00` |
| 4 | Number of bytes of the explanation of the error, with `$03` | `$0A` |
| 5–14 | These bytes | `$70 $00 $05 $00 $00 $00 $00 $02 $00 $21` |

[Command and data phases](https://github.com/drhelius/turbo-tests/wiki/CD-bus) · [`commands_none`](group-commands.asm#L192)

## 4. WRONG ORDER

The program sends `$DA` and `$D9` with mode 3 in states that accept or refuse them. An accepted command has two checks, result `$00` and status `$00`. A refused one has four, result `$00`, status `$02`, key `$05` and code `$2C`.

The first `$DA` is refused in the pause of `$D8` and must leave that pause intact, because the next `$D9` has to work. A drive that always accepts `$DA` first fails at check 2.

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

[Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [`commands_order`](group-commands.asm#L224)

## 5. STATES

The program reads the first byte of `$DD` after a READ, in the pause of `$D8`, during playback, twice after `$DA`, and after the audio ends. The two reads after `$DA` separate a delayed state change from an immediate one.

A `$DD` sent at once still gives `$03`, and one sent 73 ms after the first reply finishes gives `$01`. Changing to `$01` immediately fails check 4, and staying at `$03` fails check 5.

| # | Moment | Expected |
|---|---|---|
| 1 | After a READ | `$03` |
| 2 | In the pause of `$D8` | `$02` |
| 3 | While the audio plays | `$00` |
| 4 | Immediately after `$DA` | `$03` |
| 5 | 73 ms later | `$01` |
| 6 | After the end of the audio | `$03` |

[Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [`commands_states`](group-commands.asm#L273)

## 6. NEW SELECTION

The program starts a `$D8` from LBA 24900 to 29900, then takes the bus with a new selection 18 ms later. The unknown command `$FF` must end with status `$02`, and `$DD` must work during the movement with state `$03`.

The abandoned `$D8` sends no status, but its movement continues until the drive is in pause just before LBA 29900. A late status from it fails check 6, and a drive that cancels the movement fails check 7.

| # | Check | Expected |
|---|---|---|
| 1 | BSY and REQ during the movement | `$80` |
| 2–3 | A command `$FF` with a new selection: result and status | `$00`, `$02` |
| 4–5 | `$DD` during the movement: status and state | `$00`, `$03` |
| 6 | Signals of the bus in the next 2 seconds: no status comes from the old command | `$00` |
| 7 | State after polling for up to about 2.6 more seconds plus the `$DD` commands | `$02` |
| 8 | Sectors from the pickup to the place of the `$D8` | 1–20 |

[Taking the bus from a command](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) · [`commands_new`](group-commands.asm#L307)
