# timer

The timer of the HuC6280: its counter, the exact cycle of its request, and what a stop does. These tests only need the CPU, the timer and the registers `$1402` and `$1403`. They do not use the video timing.

The numbers in parentheses are CPU cycles at high speed, from the end of the write that starts the timer until the end of the access under test. The documentation is in [The timer](../docs/README.md#9-the-timer).

**1 – COUNTER**: the counter goes down one unit every 1024 cycles.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 5, read early in the first unit (100) and at its end (1020) | `$05` |
| 3–4 | Reload 5, read at the start (1030) and at the end (2045) of the second unit | `$04` |
| 5 | Reload 5, read at the start of the third unit (2055) | `$03` |
| 6–7 | Reload 5, read before and after the change to the last unit (5116, 5126) | `$01`, `$00` |
| 8–9 | Reload 127, read before and after the first change (1020, 1030) | `$7F`, `$7E` |

**2 – PERIOD**: the request in `$1403` comes after reload + 1 units, so a reload of 0 is one unit.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 0, no request yet (1025), and request (1028) | `$00`, `$04` |
| 3–4 | Reload 1 (2049, 2052) | `$00`, `$04` |
| 5–6 | Reload 2 (3073, 3076) | `$00`, `$04` |
| 7–8 | Reload 7 (8193, 8196) | `$00`, `$04` |

**3 – LONG PERIOD**: the same with the reload 127, the longest one.

| # | Check | Expected |
|---|---|---|
| 1–2 | No request yet (131073), and request (131076) | `$00`, `$04` |

**4 – SECOND PERIOD**: the periods follow without a pause, and an acknowledge does not move them.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 1, acknowledge in the middle, end of the second period (4097, 4100) | `$00`, `$04` |
| 3–4 | Reload 0, acknowledge in the middle, end of the tenth period (10241, 10244) | `$00`, `$04` |

**5 – LOW SPEED**: the unit is the same time when the CPU runs at low speed, 256 of its cycles.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 1, the request before and after 512 slow cycles | `$00`, `$04` |
| 3–4 | Reload 4, the counter before and after 512 slow cycles | `$03`, `$02` |

**6 – UNDERFLOW READ**: the test starts the timer eight times with reload 2. It reads the counter once per start, in cycles 3071 through 3078. The position of the change can move by one cycle at power-on, but there is always exactly one read of `$7F` between `$00` and `$02`. The test checks the counts only.

| # | Check | Expected |
|---|---|---|
| 1 | How many reads give `$7F` | `$01` |
| 2 | How many reads give a value that is not `$00`, `$7F` or `$02` | `$00` |
| 3 | How many reads give `$00`, before the end | 1 to 6 |
| 4 | How many reads give the reload value, after the end | 1 to 6 |

**7 – NEW RELOAD**: a write to `$0C00` does not change the counter that is running. It is the length of the next period.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 3, write 9, read in the same unit | `$03` |
| 2 | Read in the first unit of the next period | `$09` |
| 3–4 | Reload 3, write 0: the second period has one unit | `$00`, `$04` |

**8 – RELOAD DEADLINE**: the last write that is in time for the next period ends 1027 cycles after the start with reload 0. In some power-ons it is the cycle in which the counter reads `$7F`, and in the other ones it is the next one. The check reads the counter just after the end of the period.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 0, write 20 long before (1000) and just before (1026) | `$14` |
| 3 | Reload 0, write 20 just after (1028) | `$00` |
| 4–5 | Reload 1, write 20 just before (2050) and just after (2052) | `$14`, `$01` |

**9 – CONTROL BITS**: only the bit 0 of `$0C01` starts the timer.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write `$01` and `$FF`, and wait for the period | `$04` |
| 3–6 | Write `$00`, `$02`, `$80` and `$FE`, and wait the same | `$00` |

**10 – START AGAIN**: a write of 1 to `$0C01` while the timer runs does nothing, also to the second period.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 1, write 7 to the reload and start again, read the counter | `$01` |
| 2–3 | Reload 1, start again in the second unit. The request does not move (2049, 2052) | `$00`, `$04` |
| 4–5 | The same, with an acknowledge at 3000. The second request does not move (4097, 4100) | `$00`, `$04` |

**11 – RESTART**: after a stop, a start loads the reload value and takes the complete time.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 5, stop in the third unit, read the counter | `$03` |
| 2 | Write 9 to the reload with the timer stopped, read the counter | `$03` |
| 3 | Start, read the counter | `$09` |
| 4–5 | Reload 0, stop after 400 cycles and start. A complete unit (1025, 1028) | `$00`, `$04` |

**12 – STOP 1ST HALF**: a stop in the first half of a unit keeps the counter.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 5, stop in the first unit (300, 511) | `$05` |
| 3–4 | Stop in the second unit (1100, 1535) | `$04` |
| 5 | Stop in the third unit (2100) | `$03` |

**13 – STOP 2ND HALF**: a stop in the second half of a unit takes one unit from the counter.

| # | Check | Expected |
|---|---|---|
| 1–2 | Reload 5, stop in the first unit (514, 900) | `$04` |
| 3–4 | Stop in the second unit (1538, 2000) | `$03` |

**14 – STOP REQUEST**: if the counter is 0, a stop in the second half ends the period, so it requests the interrupt.

| # | Check | Expected |
|---|---|---|
| 1–3 | Reload 0, stop in the first half (300, 511) and in the second one (514) | `$00`, `$00`, `$04` |
| 4–6 | Reload 1, stop with the counter in 1 (900), and in the two halves of the last unit (1535, 1538) | `$00`, `$00`, `$04` |
| 7–8 | Reload 3, stop in the two halves of the last unit (3583, 3586) | `$00`, `$04` |

**15 – MIRRORS**: the two registers repeat until `$0FFF`, and a read of any of them gives the counter.

| # | Check | Expected |
|---|---|---|
| 1–3 | Reload 6 with `$0C00` and `$0C01`, read both and `$0C00` | `$06` |
| 4–6 | The same with `$0C02` and `$0C03` | `$06` |
| 7–9 | The same with `$0FFE` and `$0FFF` | `$06` |

**16 – COUNTER BIT 7**: the counter has 7 bits. The bit 7 of a read is the one of the last byte that the CPU read or wrote in `$0800–$17FF`.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 6, write `$80` to `$1400`, read `$0C00` | `$86` |
| 2 | Write `$00` to `$1400`, read `$0C00` | `$06` |
| 3 | Write `$FF` to `$1400`, read `$0C01` | `$86` |
| 4–5 | The reload `$81` is the same as 1 (2049, 2052) | `$00`, `$04` |

**17 – ACKNOWLEDGE**: only a write to `$1403` clears the request.

| # | Check | Expected |
|---|---|---|
| 1 | Wait three periods and read `$1403` twice. Check the second read | `$04` |
| 2 | Write 0 to `$1403`. The three periods were only one request | `$00` |
| 3 | Start again, wait one period and write `$FF` to `$1403` | `$00` |
| 4 | Disable the interrupts in `$1402`. The request is still visible | `$04` |

**18 – ACK DEADLINE**: an acknowledge after the request clears it, and an earlier one does not. The test leaves out the cycle of the request, because the result there depends on the [start position of the timer](../docs/README.md#92-the-first-period).

| # | Check | Expected |
|---|---|---|
| 1–3 | Reload 0, acknowledge long before (1000), just before (1025) and just after (1030) the request | `$04`, `$04`, `$00` |
| 4–5 | Reload 1, just before (2049) and just after (2054) | `$04`, `$00` |

**19 – INTERRUPT**: the interrupt uses the vector `$FFFA`, and `$1402` holds it until it is enabled.

| # | Check | Expected |
|---|---|---|
| 1 | Reload 0, count interrupts during a delay of 3500 cycles | `$03` |
| 2 | Reload 0, delay 1500 cycles with the timer interrupt masked in `$1402` | `$00` |
| 3 | Enable it with the request pending | `$01` |

**20 – STOP INTERRUPT**: with reload 0, a stop in the second half of the unit gives an interrupt, but [not at once](../docs/README.md#93-starting-and-stopping). The CPU still runs two `INX` at high speed, and one at low speed. The stop is at the cycle 700.

| # | Check | Expected |
|---|---|---|
| 1–2 | High speed: number of interrupts, and `INX` before it. `$FF` means that there was no interrupt | `$01`, `$02` |
| 3–4 | The same with the stop at low speed | `$01`, `$01` |
| 5 | A stop in the first half, at the cycle 250: no interrupt | `$00` |
