# Sound, subcode

[Disc guide](README.md) · Group 8 · RAM records 48–55 (one-based)

A time unit is 1024 fast CPU cycles. Track 6 contains ten constant levels of 22.5 sectors starting at LBA 54967. The first two place +2048 and −2048 on the right. The last two place them on the left, starting at LBA 55147.

## 1. CHANNELS

The program takes 64 samples at varied intervals where the left channel is 2048 and the right one is 1. The samples pass through a filter with a gain of about 0.9, so the left level reads near 1840 and not 2048.

Bit 1 of `$1803` gives the channel. Each write to `$1805` takes one sample, and its value and channel stay until the next write. A failure of check 5 or 6 means the sample or its channel bit changed without a write.

| # | Check | Expected |
|---|---|---|
| 1 | Samples with bit 1 of `$1803` on, the left channel | 8–56 |
| 2–3 | Lowest and highest sample of the left channel | 1600–2100 |
| 4 | Samples of the right channel out of −16 to 16 | `$00` |
| 5 | 1 if the sample or channel changed without a new write to `$1805`, otherwise 0 | `$00` |
| 6 | A sample of the left channel stays without a new write for 0.36 seconds, while the audio changes to −2048: 0 if the value and the channel are the same | `$00` |
| 7 | A new sample of the left channel | −2100 to −1600 (63436–63936) |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`sound_channels`](group-sound.asm#L42)

## 2. RIGHT PLACE

The program plays through two changes from 2048 to −2048, one in each channel, and takes samples immediately after a `$DD`. The sample must belong to the sector that `$DD` gives.

The program looks from 3.5 to 7.5 sectors before and after each change. If the position is correct but the sign is wrong, check for inverted samples or an audio offset of several sectors. A value near zero suggests swapped channels or missing sound.

| # | Check | Expected |
|---|---|---|
| 1–2 | Right channel, before the change, position and sample | 54982–54986, 1600–2100 |
| 3–4 | Right channel, after it | 54993–54997, −2100 to −1600 (63436–63936) |
| 5–6 | Left channel, before the change | 55162–55166, 1600–2100 |
| 7–8 | Left channel, after it | 55173–55177, 63436–63936 |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`sound_place`](group-sound.asm#L195)

## 3. LAST SECTOR

The program ends `$D9` in the first sector of a 2048 level at LBA 55147, and then one sector before it. The end sector plays complete, so the level sounds for about one sector, 93 units, in the first run and not in the second.

The program first looks for the previous level, a sample from −512 to −65, and then counts samples of 1024 or more. An exclusive end gives almost 0 in check 2, and one extra sector gives about 186 there.

| # | Check | Expected |
|---|---|---|
| 1 | The level before it, −256, sounds | `$01` |
| 2 | Units from the first to the last qualifying left sample | 56–110 |
| 3 | Qualifying samples, count saturates at 255 | 32–255 |
| 4–5 | The first two checks with the end one sector before | `$01`, 0–25 |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`sound_last`](group-sound.asm#L261)

## 4. BYTE RATE

The program counts the subcode bytes in 7000 units while the drive is in the pause of `$D8`, after discarding the first three. It waits for bit 4 of `$1803` and reads `$1807` each time.

The rate is 7350 bytes per second, 98 for each of 75 sectors, or one every 136 µs. A count of about 7200 means 96 bytes per sector, without the two sync bytes. If no byte comes in 2 seconds, the test shows TIME.

| # | Check | Expected |
|---|---|---|
| 1 | Bytes in 7000 units, one second | 7285–7432 |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`subcode_rate`](group-sound.asm#L354)

## 5. Q FRAMES

The program decodes bit 6 of 7425 consecutive `$1807` bytes during playback in track 5, about one second. The ROM looks for `$FD`, the second sync byte. It takes the next 96 Q bits in order and counts position frames whose CRC ends at `$1D0F`.

Both times must advance one sector from the last good frame, and the absolute sector count minus 150 and the elapsed track sectors must give LBA 24817. If check 1 is low, look at the sync, the bit order or the CRC. If only check 2 is low, the frames are valid but their times do not follow each other.

| # | Check | Expected |
|---|---|---|
| 1 | Frames with a good CRC and a position | 60–76 |
| 2 | Frames where the two times, in the disc and in the track, are one sector after the ones of the frame before | 55–76 |
| 3 | Frames with another control, track or index, or without a zero in the byte 6 | `$00` |
| 4 | LBA minus elapsed track sectors in the last good frame | 24817 |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`subcode_frames`](group-sound.asm#L386)

## 6. PREGAP

The program waits with `$D8` at LBA 61050, in the pregap of track 8, and at 61140, after its index `01`. In the pregap, `$DD` already gives track 8 with index `00`, and its track time counts down to the start.

The position plus that time must therefore be 61117. After the start, the position less the time gives the same sector. A wrong sum in check 4 with right values in checks 1–3 means that the pregap time counts up or from another place.

| # | Check | Expected |
|---|---|---|
| 1–3 | Control, track and index | `$01 $08 $00` |
| 4 | Position plus the time in the track, that goes down to the start | 61117 |
| 5–8 | After the start: control, track, index, and position less the time in the track | `$01 $08 $01`, 61117 |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`subcode_pregap`](group-sound.asm#L546)

## 7. INDEXES

The program waits with `$D8` at LBA 17310, 17340 and 18100 in track 4, which has index `02` at 17317 and index `03` at 18067. `$DD` must give the new index each time, while the track time continues from index `01` at LBA 15817.

If check 8 or 12 gives 17317 or 18067, the time restarts at each index. If the index stays at `$01`, the drive ignores the extra indexes of the disc image.

| # | Check | Expected |
|---|---|---|
| 1–4 | Control, track, index, and position less the time in the track | `$01 $04 $01`, 15817 |
| 5–8 | The same in the index 02 | `$01 $04 $02`, 15817 |
| 9–12 | The same in the index 03 | `$01 $04 $03`, 15817 |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`subcode_indexes`](group-sound.asm#L564)

## 8. EMPHASIS

The program waits at LBA 58100 in track 7, which has the pre-emphasis flag. The control byte is `$11` in `$DD` and in a Q frame decoded from `$1807`, but `$DE` still gives type `$00`, as for any audio track.

If the position reply or Q frame has `$01`, check whether the CUE reader kept `FLAGS PRE`. Before interpreting check 4, verify that `$DE` returned a complete reply. A missing byte can leave `$EE` in the buffer. With a valid reply, the track type remains `$00` even with pre-emphasis.

| # | Check | Expected |
|---|---|---|
| 1–3 | Control, track and index of `$DD` | `$11 $07 $01` |
| 4 | Type of the track from `$DE` | `$00` |
| 5–6 | Control and track of a frame of the Q channel | `$11 $07` |

[Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) · [`subcode_emphasis`](group-sound.asm#L580)
