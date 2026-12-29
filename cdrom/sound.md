# CD-ROM sound samples and subcode

The drive gives the CPU two ways to follow an audio track. It can capture a sample from the sound being played, and it can read [subcode](https://github.com/drhelius/turbo-tests/wiki/Subcode#building-a-q-frame), the stream of track and timing information that accompanies the audio. The tests use known changes of level on the disc to check whether the sound agrees with the position the drive reports.

For example, the left channel jumps from −256 to +2048 at sector 55147. End playback one sector earlier and the CPU should miss the louder level entirely. Include sector 55147 and the CPU should see it for about 13.33 ms. This measures the end of playback even if the drive returned command status long before then.

Group 8 uses RAM records 48–55. The `#` column gives the first failed comparison in each test. A logical block address (LBA) counts sectors from zero. One timer unit is 1024 fast CPU cycles, about 0.143 ms. Check **POSITION** in CD audio before relying on position replies, and **SUBCODE FLAG** in Registers if raw bytes never arrive.

## Capturing the left and right channels

Writing `$1805` [requests a sample](https://github.com/drhelius/turbo-tests/wiki/Subcode#taking-an-audio-sample). After a short delay the CPU reads a signed 16-bit value at `$1805–$1806` and bit 1 of `$1803` tells it which channel it caught. The bit is set for left. The program varies the time between requests to catch both channels. When a pair is required, failure to obtain both within 64 attempts can give TIME.

Track 6 contains ten steady levels, each 22.5 sectors long, starting at LBA 54967. The first two place +2048 and −2048 on the right. The last two place them on the left starting at 55147. The screen shows negative values as unsigned words, so −2100 through −1600 appear as 63436–63936.

### 1. CHANNELS

**Does a captured sample keep its value and channel until the next write?**

The program takes 64 samples where the left channel is +2048 and the right is +1. The measured left level is usually near 1840, consistent with a gain of about 0.9. The limits allow variation while keeping the channels easy to distinguish. Check 1 requires at least eight samples from each side.

The CPU rereads each sample and its channel four times without another write. It then holds a left sample for 2500 units, about 0.36 seconds, across the change to −2048. A 1 in check 5 or 6 means the stored value or channel changed on its own. A fresh capture must show the new negative level.

| # | Observation | Expected |
|---|---|---|
| 1 | Left samples out of 64 | 8–56 |
| 2–3 | Lowest and highest left sample | 1600–2100 each |
| 4 | Right samples outside −16 through 16 | `$00` |
| 5 | Any change during the repeated reads | `$00` |
| 6 | Any change while holding the left sample for 0.36 seconds | `$00` |
| 7 | Fresh left sample after the change | −2100 to −1600 (63436–63936) |

### 2. RIGHT PLACE

**Does the sign of the captured sample agree with the reported sector?**

The program plays all ten levels. After each position command (`$DD`) it captures both channels. It allows up to 250 queries to reach each window, then checks the position and the sample from the channel that changes. The windows lie 3.5 to 7.5 sectors on either side of the change, well clear of the transition.

A correct position and wrong sign suggest an inverted sample or sound displaced by several sectors. A near-zero value can point to swapped channels or missing sound. The windows allow small offsets, so passing does not establish sample-level alignment.

| # | Channel and moment | Expected LBA | Expected sample |
|---|---|---|---|
| 1–2 | Right before the change | 54982–54986 | 1600–2100 |
| 3–4 | Right after the change | 54993–54997 | −2100 to −1600 (63436–63936) |
| 5–6 | Left before the change | 55162–55166 | 1600–2100 |
| 7–8 | Left after the change | 55173–55177 | −2100 to −1600 (63436–63936) |

### 3. LAST SECTOR

**Does the drive play the entire sector named as the end?**

Both runs start at LBA 55135. The program sets the end with `$D9` mode 3, first at 55147 and then at 55146. It allows about two seconds to find the preceding −256 level, accepting a left sample from −512 through −65. It then watches for about 0.4 seconds and times the span from the first to the last left sample of at least +1024.

One full sector gives about 93 timer units in check 2. Excluding the end sector gives close to zero. Playing an extra sector gives about 186. The sample count guards against a few isolated high values imitating a sustained level.

| # | Observation | Expected |
|---|---|---|
| 1 | End at 55147, preceding level detected | `$01` |
| 2 | Span of high samples in timer units | 56–110 |
| 3 | High samples counted, stopping at 255 | 32–255 |
| 4 | End at 55146, preceding level detected | `$01` |
| 5 | Span of high samples in timer units | 0–25 |

## Reading the raw subcode stream

The drive supplies 98 subcode bytes per sector. Two mark the frame boundary. Bit 6 of each of the next 96 bytes carries one bit of the Q channel. The program first counts bytes, then assembles Q frames itself so it can check timing without asking the drive for a position reply.

### 4. BYTE RATE

**Does the drive deliver the two synchronization bytes as well as the 96 payload bytes?**

The program pauses at absolute time `00:06:00`, LBA 300 on track 1, discards three bytes and counts arrivals for 7000 timer units, about a second. Each time bit 4 of `$1803` goes high, the CPU reads `$1807` to collect the byte and clear the flag. Waiting about two seconds for one byte gives TIME.

At 75 sectors per second the expected rate is 7350 bytes per second, one every 136 microseconds. A rate near 7200 suggests the drive omitted the two synchronization bytes in every sector.

| # | Observation | Expected |
|---|---|---|
| 1 | Subcode bytes in 7000 timer units | 7285–7432 |

### 5. Q FRAMES

**Can the CPU recover consecutive track and disc positions from individual bits?**

During playback on track 5 the program reads 7425 successive bytes from `$1807`. After the second synchronization byte (`$FD`), it collects 96 Q bits in order. A valid frame leaves the 16-bit error check (CRC) at `$1D0F` because the disc stores the check bits inverted. The first byte combines control flags in the high four bits with a frame type in the low four. Type 1 carries a position.

The program compares both the elapsed track time and the absolute disc time with the previous good position, allowing for the change of second every 75 frames. A low count in check 1 suggests lost synchronization, incorrect bit order or a bad CRC.

If only check 2 is low, valid frames are skipping or repeating positions, or parts of the byte stream are missing. To get the final LBA, the program converts absolute time to sectors and removes the 150-sector offset.

A drive can fail to read some frames. One bad frame can break two steps, the one that reaches it and the one after it. At most 75 complete frames fit in the bytes read, giving 74 steps.

With `N` good frames, that leaves at least `74 − 2 × (75 − N) = 2 × N − 76` good steps. Check 2 allows four more broken steps, bringing the minimum to `2 × N − 80`. With 75 good frames it is 70, and with 65 it is 50.

| # | Count or calculation | Expected |
|---|---|---|
| 1 | Position frames with a valid CRC | 60–76 |
| 2 | Frames with both track and disc times advancing one sector | 2 × check 1 − 80, up to 76 |
| 3 | Frames where the first byte, track, index or byte 6 differ from `$01 $05 $01 $00` | `$00` |
| 4 | Final good LBA minus elapsed track sectors | 24817 |

## Interpreting track boundaries and flags

A position reply includes the track number, an index within the track and a time relative to the track start. The next cases use the pause mode of `$D8` to keep the pickup near specific marks on the disc. Each required `$DD` reply must be successful and contain ten bytes before the program uses its fields.

### 6. PREGAP

**Which track owns the gap before index 01, and which way does its time run?**

The program selects LBA 61050 within the pregap of track 8 and then 61140 after its start. The [pregap](https://github.com/drhelius/turbo-tests/wiki/Subcode#pregap) already belongs to track 8. At index 00, track time counts down to index 01. Adding the remaining sectors to the reported LBA should recover 61117. After the start the program subtracts elapsed sectors instead.

If the track and index pass but check 4 fails, inspect the direction of the countdown and its reference point. The calculations use the actual reported position because the paused pickup moves.

| # | Observation | Expected |
|---|---|---|
| 1–3 | First Q byte in the pregap, track, index | `$01 $08 $00` |
| 4 | Reported LBA plus sectors remaining | 61117 |
| 5–7 | First Q byte, track and index after the start | `$01 $08 $01` |
| 8 | Reported LBA minus elapsed sectors | 61117 |

### 7. INDEXES

**Does the track clock keep running when the index changes?**

Track 4 starts at 15817 and has additional indexes at 17317 and 18067. The program asks the drive to wait at 17310, 17340 and 18100. For each reply it checks the index and subtracts elapsed track sectors from the reported LBA.

An index stuck at 01 suggests that the disc reader lost the extra marks. A result of 17317 or 18067 in check 8 or 12 means the clock restarted at the new index.

| # | Selected LBA | Expected first Q byte, track, index | Expected track start |
|---|---:|---|---|
| 1–4 | 17310 | `$01 $04 $01` | 15817 |
| 5–8 | 17340 | `$01 $04 $02` | 15817 |
| 9–12 | 18100 | `$01 $04 $03` | 15817 |

### 8. EMPHASIS

**Where should the drive report a track's pre-emphasis flag?**

Track 7 carries the `FLAGS PRE` marker in the cue sheet. It tells a player that the audio calls for complementary filtering. The program waits at LBA 58100, checks the position reply, reads the track type through the directory command (`$DE` mode 2) and decodes a raw Q position frame.

The flag adds `$10` to the usual Q byte `$01`, while the directory still classifies the track as audio. If both Q sources give `$01`, check whether the image reader retained the marker. A failed four-byte directory query blocks check 4. Failure to find a valid position frame within 7425 bytes gives TIME. This case checks the marker only.

| # | Observation | Expected |
|---|---|---|
| 1–3 | First Q byte in the position reply, track, index | `$11 $07 $01` |
| 4 | Directory track type | `$00` |
| 5–6 | First raw Q byte, then track | `$11 $07` |

[Back to the CD-ROM tests](README.md)
