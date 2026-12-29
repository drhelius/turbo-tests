# timer

All times run from the **end of the start write** to the **end of the access** under test. Unless marked otherwise, counts are fast CPU cycles. No video synchronization is required.

`START` stops the timer, waits 40 cycles, acknowledges any pending request with `STZ $1403`, writes the reload to `$0C00` and starts with `$01` at `$0C01`. A timed absolute read takes five cycles, so a sample at `t` uses a delay of `t − 5`.

## 1. COUNTER

The test reads the running counter once after each start, with reload 5 and reload 127, and masks off bit 7. The counter holds the reload value for one 1024-cycle unit, then loses one per unit.

Reads at 1020 and 1030 bracket the first change, and later pairs bracket the second and the last. A failure only in the later units suggests a wrong unit length, while a failure at 1030 points to the first decrement.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 5, read early in the first unit (100) and at its end (1020) | `$05` |
| 3–4 | Reload 5, read at the start (1030) and at the end (2045) of the second unit | `$04` |
| 5 | Reload 5, read at the start of the third unit (2055) | `$03` |
| 6–7 | Reload 5, read before and after the change to the last unit (5116, 5126) | `$01`, `$00` |
| 8–9 | Reload 127, read before and after the first change (1020, 1030) | `$7F`, `$7E` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_counter`](timer.asm#L80)

## 2. PERIOD

Check when bit 2 of `$1403` becomes visible with IRQs masked. For each reload `N`, counting through zero takes `P = (N + 1) × 1024` fast cycles. Restart for each sample. Read `$1403` at `P + 1` and `P + 4`, then mask with `$04`.

The high-speed timing model puts the first set read at `P + 3` or `P + 4`, depending on the alignment at power-on. An early `$04` calls for checking acknowledgment and the start edge. A late `$00` points to a missing or delayed request.

A transition at `P + 2` would also pass. The pair brackets visibility and says nothing about handler entry.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 0, no request yet (1025), and request (1028) | `$00`, `$04` |
| 3–4 | Reload 1 (2049, 2052) | `$00`, `$04` |
| 5–6 | Reload 2 (3073, 3076) | `$00`, `$04` |
| 7–8 | Reload 7 (8193, 8196) | `$00`, `$04` |

[Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [`test_period`](timer.asm#L93)

## 3. LONG PERIOD

Reload 127 gives the longest period, 128 units or 131072 cycles. Two starts read the request in cycles 131073 and 131076.

Because the wait is so long, a small error in the unit length or in instruction timing accumulates here even if the short periods pass. A request that is far too early can also mean that the reload lost some of its seven bits.

| # | Check | Expected |
|---|---|---|
| 1–2 | No request yet (131073), and request (131076) | `$00`, `$04` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_long`](timer.asm#L104)

## 4. SECOND PERIOD

The timer reloads itself and starts the next period without a gap. The test acknowledges the earlier requests at cycle 3000 with reload 1, or at 10000 with reload 0, then brackets the end of the second or tenth period.

An error that appears only here means that the reload adds or loses cycles, or that the write to `$1403` disturbs the divider. The tenth period magnifies a small error per reload.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 1, acknowledge in the middle, end of the second period (4097, 4100) | `$00`, `$04` |
| 3–4 | Reload 0, acknowledge in the middle, end of the tenth period (10241, 10244) | `$00`, `$04` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_second`](timer.asm#L122)

## 5. LOW SPEED

The timer starts at high speed, then `CSL` slows the CPU while the timer keeps its rate. One unit is still 1024 high-speed cycles, which is 256 CPU cycles at low speed.

The reads come after delays of 490 and 520 slow cycles for the request, and 480 and 530 for the counter. If the timer slows down with the CPU, the request in check 2 is missing and the counter in check 3 is still `$04`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 1, the request before and after 512 slow cycles | `$00`, `$04` |
| 3–4 | Reload 4, the counter before and after 512 slow cycles | `$03`, `$02` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_speed`](timer.asm#L154)

## 6. UNDERFLOW READ

Start eight times with reload 2. Read the low seven counter bits once per start, moving the read from cycle 3071 through 3078. Underflow exposes `$7F` for one fast cycle before the reload. Its position can shift by a cycle at power-on.

A direct jump from `$00` to `$02` loses that sample. With a fixed alignment, expect four zeroes and three reloads, or three zeroes and four reloads. The checks allow wider counts and cannot detect every ordering error.

| # | Check | Expected |
|---|---|---|
| 1 | How many reads give `$7F` | `$01` |
| 2 | How many reads give a value that is not `$00`, `$7F` or `$02` | `$00` |
| 3 | How many reads give `$00`, before the end | 1 to 6 |
| 4 | How many reads give the reload value, after the end | 1 to 6 |

[Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [`test_underflow`](timer.asm#L186)

## 7. NEW RELOAD

A write to `$0C00` while the timer runs sets the length of the next period and leaves the current count alone. The test starts with reload 3 and writes 9 in the first unit, then reads the counter before and after the period ends.

A second start changes the reload to 0 and checks that the next period lasts one unit. Reading `$09` in check 1 means that the write went directly to the running counter.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 3, write 9, read in the same unit | `$03` |
| 2 | Read in the first unit of the next period | `$09` |
| 3–4 | Reload 3, write 0: the second period has one unit | `$00`, `$04` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_reload`](timer.asm#L254)

## 8. RELOAD DEADLINE

With reload 0, the last write to `$0C00` in time for the next period ends 1027 cycles after the start. Depending on the power-on, a read in that cycle sees `$7F` or already sees the reload value.

The test writes 20 on both sides of the deadline, skips 1027 itself and reads the counter 45 cycles after the write. Getting `$14` after the deadline means that the reload is latched too late, and getting the old value before it means too early.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 0, write 20 long before (1000) and just before (1026) | `$14` |
| 3 | Reload 0, write 20 just after (1028) | `$00` |
| 4–5 | Reload 1, write 20 just before (2050) and just after (2052) | `$14`, `$01` |

[Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [`test_deadline`](timer.asm#L294)

## 9. CONTROL BITS

Only bit 0 of `$0C01` controls the timer. Before each case, the test stops the timer, sets reload 5 and clears the request. It then writes one control value and waits 6500 cycles, longer than the 6144-cycle period.

A request after `$02`, `$80` or `$FE` means that a bit other than bit 0 can start the timer. No request after `$FF` suggests that the register compares the whole byte with 1.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write `$01` and `$FF`, and wait for the period | `$04` |
| 3–6 | Write `$00`, `$02`, `$80` and `$FE`, and wait the same | `$00` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_control`](timer.asm#L315)

## 10. START AGAIN

Writing 1 to `$0C01` while the timer runs does not reload the counter or restart the divider. The first check changes the reload to 7 and writes 1 again in the first unit, and the counter must still read 1.

The other checks repeat the start at cycle 1500 and bracket the first and second requests. A `$07` in check 1 shows an unwanted reload. If the second start resets the period, check 3 reads `$00` and check 4 reads `$04`.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 1, write 7 to the reload and start again, read the counter | `$01` |
| 2–3 | Reload 1, start again in the second unit. The request does not move (2049, 2052) | `$00`, `$04` |
| 4–5 | The same, with an acknowledge at 3000. The second request does not move (4097, 4100) | `$00`, `$04` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_again`](timer.asm#L338)

## 11. RESTART

A start after a stop loads the reload value and begins a complete first unit. The test stops reload 5 in the first half of its third unit, then writes 9 to `$0C00`.

The counter keeps reading 3 until the next start loads 9. With reload 0, a stop after about 400 cycles and a new start must still give a complete unit. An early request in check 4 means that the divider kept its old phase.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 5, stop in the third unit, read the counter | `$03` |
| 2 | Write 9 to the reload with the timer stopped, read the counter | `$03` |
| 3 | Start, read the counter | `$09` |
| 4–5 | Reload 0, delay 400 cycles. The stop ends at 405. Restart. A complete unit (1025, 1028) | `$00`, `$04` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_restart`](timer.asm#L370)

## 12. STOP 1ST HALF

Stopping in the first half of a unit leaves the counter unchanged. The test uses reload 5, writes 0 to `$0C01` at different points of the first three units and reads the counter 45 cycles later.

The stops at 511 and 1535 come just before the middle of a unit. A value one too low there means that the stop takes a unit too early, or that every stop takes one.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 5, stop in the first unit (300, 511) | `$05` |
| 3–4 | Stop in the second unit (1100, 1535) | `$04` |
| 5 | Stop in the third unit (2100) | `$03` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_stop_first`](timer.asm#L413)

## 13. STOP 2ND HALF

A stop in the second half of a unit takes one from the counter, although the unit is not complete. With reload 5, the stops at 514 and 1538 come just after the middle of the first two units, and those at 900 and 2000 come later in the same halves.

The counter must read one less than before the stop. If it stays unchanged, the stop only freezes the timer and misses this extra decrement.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 5, stop in the first unit (514, 900) | `$04` |
| 3–4 | Stop in the second unit (1538, 2000) | `$03` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_stop_second`](timer.asm#L421)

## 14. STOP REQUEST

With the counter at 0, a stop in the second half of the unit ends the period and sets the request in `$1403`. The test uses reloads 0, 1 and 3 and reads the request 45 cycles after each stop.

A stop at 900 with reload 1 only takes the counter from 1 to 0, so it gives no request. A request there means that the counter was ignored, and a missing one at 514, 1538 or 3586 means the stop had no effect or the midpoint came too late.

| # | Check | Expected |
|---|---|---|
| 1–3 | Reload 0, stop in the first half (300, 511) and in the second one (514) | `$00`, `$00`, `$04` |
| 4–6 | Reload 1, stop with the counter in 1 (900), and in the two halves of the last unit (1535, 1538) | `$00`, `$00`, `$04` |
| 7–8 | Reload 3, stop in the two halves of the last unit (3583, 3586) | `$00`, `$04` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_stop_request`](timer.asm#L439)

## 15. MIRRORS

The reload and control registers repeat throughout `$0C00–$0FFF`. For each address pair, the test first loads the counter with 1 and stops the timer. It then writes reload 6 and a start through the pair, and reads the counter at both addresses and at `$0C00`.

A `$01` in all three reads means that a mirrored write did not arrive. If only the reads through the pair fail, the writes work and the read decoding is incomplete.

| # | Check | Expected |
|---|---|---|
| 1–3 | Reload 6 with `$0C00` and `$0C01`, read both and `$0C00` | `$06` |
| 4–6 | The same with `$0C02` and `$0C03` | `$06` |
| 7–9 | The same with `$0FFE` and `$0FFF` | `$06` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_mirrors`](timer.asm#L470)

## 16. COUNTER BIT 7

The timer drives only bits 0 to 6 of a read. Bit 7 comes from the last byte that the CPU read or wrote in `$0800–$17FF`. The test puts that byte in the I/O buffer through `$1400`, then reads `$0C00` or `$0C01` without a mask.

The last two checks start with reload `$81`, which must give the same period as 1. A period of 130 units there means that the reload keeps bit 7.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 6, write `$80` to `$1400`, read `$0C00` | `$86` |
| 2 | Write `$00` to `$1400`, read `$0C00` | `$06` |
| 3 | Write `$FF` to `$1400`, read `$0C01` | `$86` |
| 4–5 | The reload `$81` is the same as 1 (2049, 2052) | `$00`, `$04` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_bit7`](timer.asm#L478)

## 17. ACKNOWLEDGE

Reading `$1403` leaves the timer request set, and a write of any value clears it. The test lets three periods pass without an acknowledge, reads twice and clears the single pending request with 0.

After a new start, it writes `$FF` to clear another request, then waits for the next one with `$1402` set to `$07`. The timer stays masked throughout. If check 1 reads `$00`, check whether a read clears the request or the mask prevents it from appearing.

| # | Check | Expected |
|---|---|---|
| 1 | Wait three periods and read `$1403` twice. Check the second read | `$04` |
| 2 | Write 0 to `$1403`. The three periods were only one request | `$00` |
| 3 | Start again, wait one period and write `$FF` to `$1403` | `$00` |
| 4 | Write `$07` to `$1402` again. The next request remains visible | `$04` |

[Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [`test_acknowledge`](timer.asm#L496)

## 18. ACK DEADLINE

An acknowledge clears only a request that has already arrived. The test writes to `$1403` before or after the end of the period and reads the request 45 cycles later.

With reload 0 the test skips cycles 1026–1029. In the high-speed model, only cycle 1028 depends on the console and timer alignment. If an early write leaves `$00`, it canceled a future request. If a late write leaves `$04`, the acknowledge was lost or came too soon.

| # | Check | Expected |
|---|---|---|
| 1–3 | Reload 0, acknowledge long before (1000), just before (1025) and just after (1030) the request | `$04`, `$04`, `$00` |
| 4–5 | Reload 1, just before (2049) and just after (2054) | `$04`, `$00` |

[Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [`test_ack_deadline`](timer.asm#L532)

## 19. INTERRUPT

The timer interrupt uses the vector `$FFFA`, and its handler must write to `$1403` before it returns. With reload 0, a delay of 3500 cycles covers three periods and must give three interrupts.

The test then masks the timer in `$1402`, waits one period and enables it with the request pending. Zero in check 3 means that masking lost the request. If acknowledgment fails, the interrupt limit stops the loop at 64 entries and reports SYNC.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 0, count interrupts during a delay of 3500 cycles | `$03` |
| 2 | Reload 0, delay 1500 cycles with the timer interrupt masked in `$1402` | `$00` |
| 3 | Enable it with the request pending | `$01` |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_interrupt`](timer.asm#L541)

## 20. STOP INTERRUPT

With reload 0, a stop in the second half of the unit gives an interrupt, but not at once. The stop ends at cycle 700 and is followed by six `INX`, and the handler saves X.

Two `INX` run first at high speed, and only one at low speed. An X value of 0 means that the interrupt came with no delay. The last check stops at 250, in the first half, and must give no interrupt.

| # | Check | Expected |
|---|---|---|
| 1–2 | High speed: number of interrupts, and `INX` before it. `$FF` means that there was no interrupt | `$01`, `$02` |
| 3–4 | The same with the stop at low speed | `$01`, `$01` |
| 5 | A stop in the first half, at the cycle 250: no interrupt | `$00` |

[Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [`test_stop_interrupt`](timer.asm#L606)
