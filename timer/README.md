# timer.pce — Following the HuC6280 countdown from start to interrupt

The HuC6280 timer counts down in units of 1024 fast CPU cycles. Each fast cycle lasts three master clocks. It spends a whole unit at each value, [including zero](https://github.com/drhelius/turbo-tests/wiki/Timer#count-the-time-spent-at-zero). Stepping below zero is **underflow**. The counter briefly reads `$7F`, reloads and requests an interrupt.

The ROM checks three things separately. What does the counter read? When does the request bit appear? When does the CPU enter the handler? A counter that signals as soon as it reaches zero is a full unit early. A correct request may remain pending while the CPU masks it.

Writing `$0C00` sets the **reload value**, the number to use at the next start or underflow. Writing 1 to `$0C01` starts a stopped timer. A read of either address returns the count in bits 0–6. The ROM keeps just bit 2 of `$1403` for request checks, so `$04` means pending and `$00` means clear. Writing any value to `$1403` acknowledges the request.

## Reading times and failures

Cycle 0 is the **end of the write that starts the timer**. A time in a table marks the end of the indicated read or write, in fast CPU cycles unless stated otherwise.

For example, to read at 1028 the ROM delays 1023 cycles and executes a five-cycle absolute load. The `START` macro first stops the timer, waits 40 cycles for any effect of the stop and clears old requests with `STZ $1403`. It then writes the reload to `$0C00` and `$01` to `$0C01`.

The ROM uses instruction timing as its clock. A common shift across many tests warrants checking the CPU delay loops first. No video timing is involved. The first failed comparison appears as `#` beside the measured `GOT` and expected `EXP` values. A dollar sign marks a hexadecimal byte. Decimal ranges include both ends.

## Counting down and repeating

Reload 1 gives one unit at 1 and another at 0, so the period is 2048 cycles. The first five tests follow both the count and the request across several such boundaries.

### 1. COUNTER

**Does the starting value last a full unit?**

Each sample comes from a fresh start. Reads just before and after the first two changes show when 5 becomes 4 and then 3. The later reads verify that zero is visible before wraparound.

The maximum reload exercises every counter bit. If only later transitions drift, check the length of a unit before adjusting the first decrement.

| # | Reload and counter read times | Low seven bits |
|---|---|---|
| 1–2 | Reload 5, first unit at 100 and 1020 | `$05` |
| 3–4 | Reload 5, second unit at 1030 and 2045 | `$04` |
| 5 | Reload 5, third unit at 2055 | `$03` |
| 6–7 | Reload 5, either side of the change to zero at 5116 and 5126 | `$01`, `$00` |
| 8–9 | Reload 127, first change bracketed by 1020 and 1030 | `$7F`, `$7E` |

### 2. PERIOD

**When can a program first see the request?**

For reload `N`, the nominal period is `P = (N + 1) × 1024`. The program reads the request in separate runs at `P + 1` and `P + 4`. The interrupt is masked so no handler can acknowledge it.

The timer and CPU clocks can [line up in three ways at power-on](https://github.com/drhelius/turbo-tests/wiki/Timer-edges#three-power-on-alignments). The first read that sees the bit set can end at `P + 3` or `P + 4`. The ROM also accepts a transition at `P + 2`, so a pass alone cannot locate the exact transition or tell us when a handler would run.

An early `$04` calls for checking the previous acknowledgment and the start time. A late `$00` suggests a delayed or missing request.

| # | Reload and read times | Request bit |
|---|---|---|
| 1–2 | Reload 0 (1025, 1028) | `$00`, `$04` |
| 3–4 | Reload 1 (2049, 2052) | `$00`, `$04` |
| 5–6 | Reload 2 (3073, 3076) | `$00`, `$04` |
| 7–8 | Reload 7 (8193, 8196) | `$00`, `$04` |

### 3. LONG PERIOD

**Does the longest countdown keep the same rate?**

Reload 127 uses all seven bits and counts through 128 units. The ROM waits most of the 131072 cycles in two long loops, then samples on either side of the expected request in separate runs.

An early request can expose a truncated reload. If short periods pass, even a small error repeated on every loop or timer unit can explain a miss here.

| # | Read times after starting at 127 | Request bit |
|---|---|---|
| 1–2 | Read at 131073 and 131076 | `$00`, `$04` |

### 4. SECOND PERIOD

**Do later periods stay aligned with the original start?**

The ROM clears the first request at 3000 with reload 1. It looks for the next one around 4096, twice the period. Clearing the request should leave the running timer alone.

With reload 0 it clears all earlier requests at 10000 and looks around 10240. An extra cycle on each reload is easier to see after ten periods.

| # | Reload and read times | Request bit |
|---|---|---|
| 1–2 | Reload 1, clear at 3000 and read at 4097 and 4100 | `$00`, `$04` |
| 3–4 | Reload 0, clear at 10000 and read at 10241 and 10244 | `$00`, `$04` |

### 5. LOW SPEED

**Does slowing the CPU also slow the timer?**

After starting at high speed, `CSL` switches the CPU to cycles four times as long. One timer unit now spans 256 CPU cycles. The ROM reads the request or the counter while slow and switches back with `CSH`.

The delays below exclude the switch and load instructions. They place the reads on opposite sides of two timer units. If the timer follows the CPU speed, check 2 misses the request and check 3 still reads 4.

| # | Delay after `CSL` in slow cycles | Expected byte |
|---|---|---|
| 1–2 | Reload 1, read request after 490 and 520 | `$00`, `$04` |
| 3–4 | Reload 4, read counter after 480 and 530 | `$03`, `$02` |

## Crossing zero and choosing the next reload

The transition from zero back to the reload value is short enough to disappear between two consecutive loads. The ROM repeats the start and changes the delay by one cycle to see inside it.

### 6. UNDERFLOW READ

**Is the seven-bit wrap visible for exactly one read position?**

With reload 2, the ROM samples cycles 3071 through 3078, once per start. Subtracting one from zero briefly exposes `$7F` before the counter reads 2 again. Reloading immediately would lose that sample.

A typical run has three zeros and four twos or four zeros and three twos. The ROM checks counts and allows a wider split. It would miss an error that only rearranged the samples.

| # | Count among eight reads | Accepted count |
|---|---|---|
| 1 | Wrapped count `$7F` | `$01` |
| 2 | Any value outside `$00`, `$7F`, `$02` | `$00` |
| 3 | Count still at `$00` | 1–6 |
| 4 | Counter reloaded to `$02` | 1–6 |

### 7. NEW RELOAD

**Does writing a reload replace the current count?**

The ROM starts at 3 and writes 9 during the first unit. The current count should still be 3. A later read after the original four units should see 9. Seeing 9 immediately would make the write act like a restart.

A second run changes 3 to 0. After clearing the earlier request at 4300, the ROM reads near the end of the fifth unit and again shortly afterward. A single extra unit should have finished the new period.

| # | Observation | Expected byte |
|---|---|---|
| 1–2 | Change 3 to 9, read counter before and after underflow | `$03`, `$09` |
| 3–4 | Change 3 to 0, read request at 5118 and again after the check and delay | `$00`, `$04` |

### 8. RELOAD DEADLINE

**How late can software change the next period?**

The ROM writes 20 to the reload register just before or after a period ends. It waits 40 cycles, then spends five cycles reading the counter. A read of `$14` means the new period already uses 20.

At high speed the write takes effect two master clocks before the end of its CPU cycle. In the timing model the [last write in time](https://github.com/drhelius/turbo-tests/wiki/Timer-edges#last-write-to-the-reload-register) ends at 1027 for reload 0 and 2051 for reload 1. Depending on the alignment at power-on, a counter read ending at that same cycle would see `$7F` or the value already reloaded.

The ROM skips the exact deadline in both pairs, so a pass alone cannot establish it. An old value on the earlier side suggests the chip chose its reload too soon. A new value on the later side suggests it chose too late.

| # | Initial reload and write times | Counter 45 cycles later |
|---|---|---|
| 1–2 | Reload 0, write 20 at 1000 and 1026 | `$14` |
| 3 | Reload 0, write 20 at 1028 | `$00` |
| 4–5 | Reload 1, write 20 at 2050 and 2052 | `$14`, `$01` |

## Starting and stopping

The control register matters both for its value and for the change from one value to another. A second start while running and a start after a stop have different effects.

### 9. CONTROL BITS

**Which control bit starts the timer?**

Each trial begins stopped with reload 5 and a clear request. The ROM writes the control byte, waits 6500 cycles and looks for a request. A running timer has had time to complete all six units, or 6144 fast cycles.

Only bit 0 matters. Missing the start with `$FF` suggests a whole-byte comparison with 1. Starting with `$FE` would make another bit effective.

| # | Control byte | Request bit |
|---|---|---|
| 1–2 | `$01`, `$FF` | `$04` |
| 3–6 | `$00`, `$02`, `$80`, `$FE` | `$00` |

### 10. START AGAIN

**Does a second start restart the counter?**

During the first unit at 1, the ROM changes the reload to 7 and writes 1 to control again. Seeing 7 now would reveal an unintended reload.

In separate runs the ROM keeps reload 1 and repeats the start at cycle 1500. By then the counter has reached zero and is partway through its final unit. Both requests should stay on their original schedule.

If the second start reloads 1 and restarts the entire countdown, the first request moves to just after `1500 + 2048 = 3548`. Check 3 then misses it at 2052 and check 4 still finds it at 4097 because the acknowledgment at 3000 came too early. Restarting only the current unit would instead put that first request just after 2524.

| # | Operation and read times | Expected byte |
|---|---|---|
| 1 | Counter after changing reload 1 to 7 and writing start again | `$01` |
| 2–3 | Repeat start at 1500, read request at 2049 and 2052 | `$00`, `$04` |
| 4–5 | Repeat start at 1500, clear at 3000 and read request at 4097 and 4100 | `$00`, `$04` |

For tests 11–14 the important boundary is the [midpoint of a 1024-cycle unit](https://github.com/drhelius/turbo-tests/wiki/Timer#stopping-in-the-middle-of-a-unit). A high-speed stop ending 512 cycles into the unit preserves the count. One ending at 513 causes an extra step. If the count is zero, that step can raise an interrupt request.

### 11. RESTART

**What survives a stop followed by a fresh start?**

Starting at 5, the ROM stops at cycle 2405. Two full units have elapsed, leaving `2405 − 2048 = 357` cycles in the third. That is still in the first half. It writes reload 9 while stopped. The frozen counter should show 3 until a new start loads 9.

With reload 0 a 400-cycle delay and a five-cycle store put the stop at 405. After a 100-cycle delay the ROM starts again and measures from **that second start**. A request at 1025 would suggest that the timer kept part of the unfinished unit.

| # | Operation | Expected byte |
|---|---|---|
| 1–3 | Counter after stopping, after writing 9, after starting | `$03`, `$03`, `$09` |
| 4–5 | Request at 1025 and 1028 after restarting with reload 0 | `$00`, `$04` |

### 12. STOP 1ST HALF

**Does stopping early in a unit preserve the count?**

Each trial starts at 5, stops with a zero write to `$0C01` and reads 45 cycles later. Only completed units should count at these positions.

The stops at 511 and 1535 fall just before successive midpoints. A value one too low there points to an early decrement on stop.

| # | Stop time | Frozen counter |
|---|---|---|
| 1–2 | Reload 5, stop in the first unit (300, 511) | `$05` |
| 3–4 | Stop in the second unit (1100, 1535) | `$04` |
| 5 | Stop in the third unit (2100) | `$03` |

### 13. STOP 2ND HALF

**Does stopping late in a unit count the unfinished unit?**

With the same reload of 5, the ROM now stops in the second half of a unit. It reads the counter 45 cycles after each stop. The count should have dropped once more, even though the next full unit has yet to elapse.

Compare the stop at 514 with the one at 511 in test 12. Tests 12–14 skip 512 and 513, so a one-cycle error can pass. Freezing the counter at both points would give 5 twice.

| # | Stop time | Frozen counter |
|---|---|---|
| 1–2 | Reload 5, stop in the first unit (514, 900) | `$04` |
| 3–4 | Stop in the second unit (1538, 2000) | `$03` |

### 14. STOP REQUEST

**Can stopping the timer create a request?**

The ROM reads the request 45 cycles after each stop. A late stop with zero on the counter can push it past zero and finish the period. Moving the stop from 511 to 514 with reload 0 should therefore set the bit.

With reload 1 a stop at 900 only moves the count from 1 to 0. A request there would mean the implementation treated reaching zero as underflow. Missing requests at 514, 1538 or 3586 can mean the stop omitted the extra step or the midpoint came too late.

| # | Reload and stop times | Request bit |
|---|---|---|
| 1–3 | Reload 0, stop at 300, 511 and 514 | `$00`, `$00`, `$04` |
| 4–6 | Reload 1, stop at 900, 1535 and 1538 | `$00`, `$00`, `$04` |
| 7–8 | Reload 3, stop at 3583 and 3586 | `$00`, `$04` |

## Reading the timer registers

The same address can accept one value on a write and supply a different one on a read. These checks separate address selection from the bits supplied by the timer.

### 15. MIRRORS

**Do repeated addresses share both timer registers?**

The two ports repeat throughout `$0C00–$0FFF`. Each trial leaves a stopped counter at 1. The ROM writes 6 to the even address and starts through the odd address. It then reads both and the original `$0C00`. Even the control address should return the count.

A 1 at all three locations suggests a missed write. Correct data at `$0C00` alone points toward the read side of the mirror.

| # | Write pair, read even, odd, then `$0C00` | Counter |
|---|---|---|
| 1–3 | `$0C00`, `$0C01` | `$06` each |
| 4–6 | `$0C02`, `$0C03` | `$06` each |
| 7–9 | `$0FFE`, `$0FFF` | `$06` each |

### 16. COUNTER BIT 7

**Does the top bit belong to the counter?**

While the counter shows 6, the ROM places patterns in the CPU's input/output buffer through `$1400`. It reads the timer without masking. The timer supplies seven bits and the last byte read or written in `$0800–$17FF` supplies bit 7.

Writing `$81` as a reload exercises the opposite direction. Its high bit should be discarded, so the request should arrive on the same schedule as reload 1. Keeping bit 7 would give 130 units in place of two.

| # | Operation | Full read or request bit |
|---|---|---|
| 1 | Reload 6, write `$80` to `$1400`, read `$0C00` | `$86` |
| 2 | Write `$00` to `$1400`, read `$0C00` | `$06` |
| 3 | Write `$FF` to `$1400`, read `$0C01` | `$86` |
| 4–5 | Reload `$81`, read the request at 2049 and 2052 | `$00`, `$04` |

## Clearing and servicing requests

A pending bit is only the first step toward executing a handler. Tests 17–18 keep interrupts masked and inspect the bit. Tests 19–20 let the CPU take the interrupt and count what actually runs.

### 17. ACKNOWLEDGE

**What clears a pending timer request?**

After three periods at reload 0, the ROM reads `$1403` twice. The second read must still see the request. One write of zero should clear it because multiple expirations share a single pending bit. If check 1 reads zero, check whether the first read cleared the request or the mask prevented it from appearing.

A fresh run uses `$FF` to clear a request and keeps all sources masked through `$1402`. The next expiration should still set the bit. Check 4 distinguishes masking delivery from suppressing the timer itself.

| # | Action before sampling | Request bit |
|---|---|---|
| 1 | Wait three periods and read `$1403` twice. Check the second read | `$04` |
| 2 | Write 0 to `$1403` after three periods | `$00` |
| 3 | Start again, wait one period and write `$FF` to `$1403` | `$00` |
| 4 | Write `$07` to `$1402` and wait another 1024 cycles | `$04` |

### 18. ACK DEADLINE

**Can software acknowledge a request before it arrives?**

Each trial ends a write to `$1403` at the specified time and reads the request 45 cycles later. An early write leaves the coming request intact. A late write clears it.

With reload 0 the ROM skips 1026–1029, including 1028 where the console model and power-on alignment can matter. A clear bit after an early write suggests the acknowledgment suppressed a future event. A set bit after a late write suggests the acknowledgment was lost or took effect too early.

| # | Reload and acknowledge times | Request bit |
|---|---|---|
| 1–3 | Reload 0, write at 1000, 1025 and 1030 | `$04`, `$04`, `$00` |
| 4–5 | Reload 1, write at 2049 and 2054 | `$04`, `$00` |

### 19. INTERRUPT

**Does a masked request reach the handler when enabled later?**

The CPU gets the timer handler address from the vector at `$FFFA`. With reload 0 the handler clears each request, counts the entry and returns. A 3500-cycle delay leaves time for three entries. A stuck request can trip the guard at 64 entries and show `SYNC`.

Next the ROM masks the timer at `$1402` for 1500 cycles and then unmasks it. One pending request should reach the handler. If only the last check fails, inspect whether the mask discarded that request.

| # | Observation | Handler entries |
|---|---|---|
| 1 | Reload 0, count interrupts during a delay of 3500 cycles | `$03` |
| 2 | Reload 0, delay 1500 cycles with the timer interrupt masked in `$1402` | `$00` |
| 3 | Enable it with the request pending | `$01` |

### 20. STOP INTERRUPT

**How much code runs after a stop creates a request?**

Each run starts at high speed with reload 0. The ROM clears X and ends the stop at 700 fast cycles, switching to low speed before the stop in the second trial. Six `INX` instructions follow. The handler saves X, so its value counts completed increments.

A stop at 700 is past the midpoint of the unit spent at zero. Its request arrives too late for the CPU’s decision during the first fast `INX`, but in time for the second. At low speed the first `INX` lasts long enough to accept it.

Expect X to be 2 at high speed or 1 at low speed. Zero would mean immediate entry. The saved byte starts at `$FF` so a missing entry leaves a distinct value. Stopping at 250 provides a control in the first half.

| # | Stop and observation | Expected byte |
|---|---|---|
| 1–2 | Fast stop at 700, entries and saved X | `$01`, `$02` |
| 3–4 | Slow stop at 700, entries and saved X | `$01`, `$01` |
| 5 | Fast stop at 250, entries only | `$00` |
