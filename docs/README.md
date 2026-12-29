# The system

These documents describe how the CPU, the video chips and the CD-ROM unit work together on the PC Engine and the SuperGrafx.

The reader is expected to know how raster displays, tiles, sprites and palettes work in general. These documents explain how this hardware does it, and why its timing is the way it is.

There are five documents:

| Document | What it explains |
|---|---|
| **1. The system** (this file) | What each chip does, how time is measured, how the CPU talks to the video chips, and how all the parts work together |
| **2. [HuC6260](huc6260.md)** | The video color encoder. It makes the clocks and the sync signals, and turns numbers into colors |
| **3. [HuC6270](huc6270.md)** | The video display controller. It builds the picture from tiles and sprites, and shares the video memory between everybody who needs it |
| **4. [HuC6202](huc6202.md)** | The video priority controller. It mixes the pictures of the two display controllers of the SuperGrafx |
| **5. [CD-ROM](cdrom.md)** | The CD-ROM unit. Its registers, the bus and the commands of the drive, the timing of the disc, the ADPCM and the Arcade Card |

Read this document first, because the other ones use its words and its notation. After it, the one of the HuC6260 is the best way to continue. It is short, and everything else follows the clocks that it describes. The one of the HuC6270 is the longest. The one of the HuC6202 is only about the SuperGrafx.

The exact clocks are the ones of a timing model. It gives the behavior of a PC Engine CoreGrafx and of a SuperGrafx, and where the documents say it, of a Japanese PC Engine Duo. The real circuits inside the chips can be different and give the same results. Where the exact clock is not known, the last section of each document says it.

Each topic starts with an explanation of the mechanism, continues with an example with real numbers, and ends with the exact rules. If you need only a number, go to the [clock sheets](#13-clock-sheets).

**Contents**

1. [Introduction](#1-introduction)
2. [The chips](#2-the-chips)
3. [Lines, rows and layers](#3-lines-rows-and-layers)
4. [Measuring time](#4-measuring-time)
5. [One line](#5-one-line)
6. [One frame](#6-one-frame)
7. [The CPU and the video chips](#7-the-cpu-and-the-video-chips)
8. [Interrupts](#8-interrupts)
9. [The timer](#9-the-timer)
10. [The rest of the hardware page](#10-the-rest-of-the-hardware-page)
11. [The journey of a pixel](#11-the-journey-of-a-pixel)
12. [A complete example: a split screen](#12-a-complete-example-a-split-screen)
13. [Clock sheets](#13-clock-sheets)
14. [When two events meet](#14-when-two-events-meet)
15. [Unspecified behavior](#15-unspecified-behavior)

## 1. Introduction

On the PC Engine and the SuperGrafx, the CPU runs the program while the video chips draw the picture one line at a time. The program writes to registers to set up the display, change colors and move the background. The CPU has a timer that can request an interrupt at regular intervals. The video display controller can request an interrupt at a particular point in the picture. This is a **raster interrupt**.

A game can use a raster interrupt to keep the score fixed at the top of the screen while the scenery below it scrolls. The controller copies the horizontal scroll value once per line. After it takes the value for the last row of the score panel, the CPU can write the new value. Both bytes must be in place by the time the controller takes its copy for the first row of scenery.

How much time does the CPU have? The CPU counts cycles and the video chips count pixels, but both use the same master clock. A line lasts 1365 master clocks, or 455 CPU cycles at high speed. In the [split screen example](#12-a-complete-example-a-split-screen), only 91 of those cycles separate the interrupt request from the deadline for the write.

## 2. The chips

### 2.1 PC Engine

The video system has three chips.

The **HuC6280** is the CPU. It also contains a timer, an interrupt controller and the sound generator. This document describes the parts of it that affect the picture: its bus, its interrupts and its timer.

The **HuC6270** is the video display controller, or **VDC**. It has its own memory, the **VRAM**, and composes the background and the sprites. For each pixel it gives a **palette index**, a number of 9 bits. It can also request an interrupt, through the input **IRQ1** of the CPU.

The **HuC6260** is the video color encoder, or **VCE**. It contains the **palette**, with 512 entries, and changes each index into a color. It also generates the three timing signals that the other video chips follow:

- The **dot clock** marks the time of each pixel.
- The **horizontal sync** marks the start of each line.
- The **vertical sync** comes once in each frame.

So the timing goes from the VCE to the VDC, and the pixels go from the VDC to the VCE.

![Block diagram of the video hardware of the PC Engine](images/system-pce.svg)

### 2.2 SuperGrafx

The SuperGrafx has two display controllers. These documents call them **VDC A** and **VDC B**. They are two complete chips, each one with its own VRAM, background and sprites, and each one gives its own index for every pixel.

The **HuC6202** is the video priority controller, or **VPC**. It receives the two indices of each pixel and sends one of them to the VCE, or the index 0 if the program hides both pictures. It is also between the CPU and the VDCs: it decodes their addresses and joins their interrupts.

![Block diagram of the video hardware of the SuperGrafx](images/system-sgx.svg)

The VCE of the SuperGrafx works like the one of the PC Engine, with two small differences. A write to its control register can move the dots ([HuC6260, section 3.5](huc6260.md#35-changing-the-dot-clock)), and the unused bits of a color do not have a fixed value.

## 3. Lines, rows and layers

Some words have an exact meaning in these documents:

- A **line** goes from the start of one horizontal sync to the start of the next one. A **frame** is normally a group of 262 or 263 lines, and the vertical sync comes once in each frame.
- A **row** is a line that contains a part of the picture. The first row is the row 0. A normal picture has 224 or 240 rows, so many lines of the frame are not rows.
- The **horizontal blank** is the part of each line without picture. The **vertical blank** is the group of lines without rows.
- The **border** is the area around the picture that the screen can show. It has a single color.
- The **background** is one map of tiles of 8 × 8 pixels, with a size of up to 128 × 64 tiles. The **scroll** is the point of the map that appears at the top left corner of the picture.
- The **sprites** come from a list of 64 entries. Their size goes from 16 × 16 to 32 × 64 pixels.
- The background and the sprites are the two **layers** of the picture. The program can enable or disable each one.
- Each pixel of a tile or of a sprite has a **color number** from 0 to 15. The number 0 is **transparent**, and the other ones are **opaque**.

For each pixel of the picture, the VDC decides whether the background or a sprite is visible, and gives its index. If everything is transparent, the index is `$000`. The palette has a color for it like for any other index. The prefix `$` marks the hexadecimal numbers.

## 4. Measuring time

### 4.1 One clock for everything

All the clocks of the system come from one oscillator, the **master clock**, with a nominal frequency of 21.477270 MHz. One period is 46.56 ns. All the events of these documents happen at a whole number of master clocks, and **clock** always means one of them.

A line always has **1365 clocks**, with any dot clock and in any frame.

The clocks of a line are counted from the start of the horizontal sync, from 0 to 1364.

### 4.2 CPU cycles and dots

The CPU and the video chips do not work at the speed of the master clock. They divide it, each one in its own way.

The **CPU cycle** is the unit of time of the CPU. The CPU has two speeds, and the program selects one of them. At **high speed** a cycle has 3 clocks, and at **low speed** it has 12. Nearly all the programs use the high speed.

The **dot** is the time of one pixel. It has 4, 3 or 2 clocks, and the program selects it in the VCE. These documents use the letter **D** for the number of clocks in a dot.

| Unit | Clocks | Units in one second | Units in one line |
|---|---|---|---|
| CPU cycle, high speed | 3 | 7.159 million | 455 |
| CPU cycle, low speed | 12 | 1.790 million | 113.75 |
| Dot, D = 4 | 4 | 5.369 million | 341, and 1 clock more |
| Dot, D = 3 | 3 | 7.159 million | 455 |
| Dot, D = 2 | 2 | 10.739 million | 682, and 1 clock more |

The number of pixels in a row is not fixed by D. It is a value in a register of the VDC. But each D has a usual width: 256 pixels with D = 4, 352 with D = 3, and 512 with D = 2. The examples of these documents use these three displays, and call them by their width.

With D = 4 and D = 2, one clock of the line does not fit in the dots: 341 · 4 = 1364. Without a correction, the dots would move one clock in each line. With the normal settings, the VCE makes one dot of each line one clock longer, near the start of the horizontal sync ([HuC6260, section 3.4](huc6260.md#34-the-clock-that-does-not-fit)).

The CPU and the VCE divide the master clock separately, and nothing puts them in step. At high speed a line has exactly 455 CPU cycles, so the cycles of the CPU are in the same place in every line. But that place can be different each time that the console is turned on: a CPU cycle can start in the clock 0, 1 or 2 of the line. For this reason, a program with very exact timing can give three different results in the same machine. An implementation that always starts in the same position shows only one of the three.

The line can change too. The VCE starts to count lines while the CPU is still in reset. In a CoreGrafx, the CPU starts about one second after the console is turned on, and the VCE has already counted many frames. The first instruction can run in different lines of the frame, even in the same console. The first vertical blank can come very soon, so a program must prepare its interrupt handlers before it enables the interrupts.

At low speed a line has 113 cycles and 9 clocks. The cycles are in a different place in each line, and the pattern repeats after 4 lines.

### 4.3 The parts of a dot

The dots of a line are numbered from 0. Their positions are always the same in a **steady line**. This is a line in which nothing has moved the dots: the program has not written to the control register of the VCE, neither in this line nor in the ones just before it, and it does not use the special value 3 of the dot clock ([HuC6260, section 3.4](huc6260.md#34-the-clock-that-does-not-fit)). Nearly all the lines of all the games are steady. There, from the dot 2, the dot `n` starts in the clock

```text
B(n) = 2 + n · D
```

Two points inside each dot are important, because the VDC works in both of them:

- The **control edge**, `K(n)`, is at the start of the dot, or one clock later with D = 3. The counters advance here, and most decisions are made here.
- The **pixel edge**, `P(n)`, is in the middle of the dot. The pixels come out here.

| Name | Point of the dot | Formula | D = 4 | D = 3 | D = 2 |
|---|---|---|---|---|---|
| `B(n)` | Start | `2 + n·D` | `2 + 4n` | `2 + 3n` | `2 + 2n` |
| `K(n)` | Control edge | `B(n)`, or `B(n) + 1` if D is 3 | `2 + 4n` | `3 + 3n` | `2 + 2n` |
| `P(n)` | Pixel edge | `B(n) + ceil(D/2)` | `4 + 4n` | `4 + 3n` | `3 + 2n` |

`ceil(x)` is `x` rounded up.

**Example.** Take the dot 34 with D = 4. It starts in the clock 2 + 34 · 4 = 138. Its control edge is also 138, and its pixel edge is 140. With D = 3 the same dot has its control edge in the clock 105 and its pixel edge in the clock 106.

The dots 0 and 1 can be in a slightly different place, because the longer dot is one of them.

### 4.4 Characters

A **character** is a group of 8 dots. The VDC counts the parts of the line in characters, so the widths and the margins of the picture are always a multiple of 8 dots.

A line does not have a whole number of characters:

| D | Dots in the line | Complete characters | Dots left over, **r** |
|---|---|---|---|
| 4 | 341 | 42, which are 336 dots | 5 |
| 3 | 455 | 56, which are 448 dots | 7 |
| 2 | 682 | 85, which are 680 dots | 2 |

At each horizontal sync the VDC discards the incomplete character and starts to count again. The case r = 7 is special, and moves the picture 8 dots to the right ([HuC6270, section 5.3](huc6270.md#53-starting-again-at-the-sync)).

### 4.5 Other conventions

- Hexadecimal numbers have the prefix `$`. The bit 0 is the least significant one.
- Bits, clocks, dots, lines, rows and pixels are counted from 0.
- A **word** of the VRAM has 16 bits. The addresses of the VRAM count words, not bytes.
- `floor(x)` means "round down". `a mod b` is the remainder of the division of `a` by `b`, from 0 to b − 1.
- The interval `[a, b)` includes `a` but not `b`.

## 5. One line

The VDC divides each line into four parts, always in the same order. Their lengths are in two of its registers, HSR and HDR, and [HuC6270, section 5](huc6270.md#5-horizontal-timing) explains them in detail:

| Part | Purpose |
|---|---|
| **HDS** | The time before the display part |
| **HDW** | The **display part**. It has as many dots as the picture has pixels |
| **HDE** | The time after the display part |
| **HSW** | The time in which the VDC waits for the horizontal sync |

Two dots of the line are used in all the documents, because nearly all the events are at a fixed distance from one of them:

- **L** is the first dot of the display part.
- **E** is the first dot after the display part, so E = L + the width of the picture in pixels.

The VDC can also request an interrupt for a row that the program selects, the **raster interrupt**.

This is the complete line of the most common display, with 256 pixels and D = 4:

| Clock | Dot | Event |
|---|---|---|
| 0 | | The horizontal sync starts |
| 42 | 10 | HDS starts |
| 134 | 33 | The VDC looks at which layers are enabled for this row, and at the bit CM |
| 138 | 34 | HDW starts. This is the dot L |
| 140 | 34 | The VDC takes the scroll position for this row |
| 145 | 36 | Last clock for a request of the CPU before the time of the background |
| 264 | 65 | The first pixel leaves the VDC, as an index |
| 276 | | The first pixel leaves the VCE, as a color |
| 1162 | 290 | HDW ends and HDE starts. This is the dot E |
| 1230 | 307 | The VDC can request the raster interrupt of the **next** row |
| 1233 | 308 | The same limit for the end of the time of the background. After it, the sprites of the **next** row can use the VRAM |
| 1288 | | The last pixel has left the VDC |
| 1300 | | The last pixel has left the VCE |
| 1365 | | The next horizontal sync. It is the clock 0 of the next line |

The clocks 145 and 1233 are 3 clocks before the pixel edges of the dots 36 and 308, because the VRAM needs the requests of the CPU a bit earlier ([HuC6270, section 9.2](huc6270.md#92-the-slots)).

Two properties of this table are the base of everything that follows.

**The VDC works in advance.** It starts the display part in the clock 138, but the first pixel comes out in the clock 264. In the 31 dots between them, it reads the map and the tiles and prepares the first pixels. The delay is the same for all the pixels.

**The work of a row starts in the line before.** The sprites of a row are chosen and read at the end of the line before it, because there is no time for them while the VDC is reading the background. The raster interrupt of a row comes in the line before too, so the program has some time to prepare the changes for that row. At that moment, the clock 1230, the last pixels of the row before are still on their way to the screen.

The dots L and E are not the edges of the visible picture. The first pixel leaves the VDC in the dot L + 31, and the last one in the dot E + 30.

## 6. One frame

### 6.1 The lines of a frame

A frame normally has 262 or 263 lines. A bit in the control register of the VCE selects it. We write **N** for the number of lines, and we count the lines from 0 to N − 1.

| N | Clocks in the frame | Frames in one second |
|---|---|---|
| 262 | 357,630 | 60.05 |
| 263 | 358,995 | 59.83 |

A program that changes that bit near the end of a frame can also make a single frame of 264 lines ([HuC6260, section 4.2](huc6260.md#42-the-length-of-the-frame)).

We need a point to start counting. In these documents the vertical sync starts in the clock 0 of the line **N − 3**. The line 0 comes three lines after the start of the vertical sync.

### 6.2 The parts of a frame

The VDC receives the vertical sync from the VCE. After it, the VDC counts lines and divides the frame into four parts. The program chooses their length with some registers. This is a normal display with 224 rows and N = 263:

| Lines | Name of the part | What it is for |
|---|---|---|
| 260 to 262 | **VSW** | The vertical sync |
| 0 to 23 | **VDS** | The time before the picture. It becomes the top border |
| 24 to 247 | **VDW** | The picture |
| 248 to 259 | **VCR** | The time after the picture. It becomes the bottom border |

The lengths are in three registers. For this example they are VSR = `$1702`, VDR = `$00DF` and VCR = `$000C`, and [HuC6270, section 6](huc6270.md#6-vertical-timing) explains their format. The horizontal registers are HSR = `$0202` and HDR = `$031F`.

The VDC works in advance here too. The part VDW starts in the line 24, but the row 0 appears in the line 25. During the line 24 the VDC prepares the sprites of the row 0 and can request its raster interrupt. In the same way, the last row, the row 223, appears in the line 248, when the part VDW has already finished.

The vertical blank starts in the line 249, the first line without a row. In that line, the VDC tells the CPU with an interrupt that the picture is finished. It comes in the clock 164. From here there are 39 lines until the row 0 of the next frame. The VDC starts to prepare that row in the line before it.

![Map of a frame](images/system-frame.svg)

## 7. The CPU and the video chips

The program controls the video chips through their registers, and the exact clock of a write decides whether it has effect in this row or in the next one. This section describes how to find that clock from the instructions of the program.

### 7.1 The memory map

The CPU sees the memory in banks of 8 KB. The last one, the bank `$FF`, is special: it is the **hardware page**, and it contains the registers of all the chips. The addresses of these documents are offsets inside that page.

| Offset | What is there |
|---|---|
| `$0000–$03FF` | The VDC. In the SuperGrafx, the two VDCs and the VPC |
| `$0400–$07FF` | The VCE |
| `$0800–$0BFF` | The sound generator |
| `$0C00–$0FFF` | The timer |
| `$1000–$13FF` | The port of the game pad |
| `$1400–$17FF` | The interrupt controller |
| `$1800–$1FFF` | The [CD-ROM unit](cdrom.md), if there is one |

Each chip has only a few registers, but it occupies a large area. The chip looks only at the last bits of the address, so its registers repeat again and again until the end of the area. The VDC of the PC Engine repeats every 4 addresses, and the VCE every 8. In the SuperGrafx, the first area is divided in blocks of 32 addresses:

| Offset | Chip |
|---|---|
| `$0000–$0007` | VDC A, repeated every 4 addresses |
| `$0008–$000F` | VPC |
| `$0010–$0017` | VDC B, repeated every 4 addresses |
| `$0018–$001F` | Nothing. A read gives `$FF` |

The CPU also has three special instructions, `ST0`, `ST1` and `ST2`. They write a constant to the VDC directly, in any situation of the memory map: `ST0` to the offset `$0000`, `ST1` to `$0002` and `ST2` to `$0003`. In the SuperGrafx a register of the VPC decides which of the two VDCs receives them ([HuC6202, section 3.4](huc6202.md#34-the-destination-of-st0-st1-and-st2)).

The SuperGrafx also has more work memory. Its banks `$F8`, `$F9`, `$FA` and `$FB` are four different memories of 8 KB.

### 7.2 Two speeds

The CPU can work with cycles of 3 clocks or of 12 clocks. The instruction `CSH` selects the high speed, and `CSL` the low speed. All the instructions have the same number of cycles at both speeds, so the same code takes four times longer at low speed. Only the waits for the VRAM can have another number of cycles. The video chips and the timer do not change.

`CSH` and `CSL` have 3 cycles. When they really change the speed, the last cycle already has the new one:

| Instruction | From | To | Clocks |
|---|---|---|---|
| `CSH` | High | High | 3 + 3 + 3 = 9 |
| `CSL` | Low | Low | 12 + 12 + 12 = 36 |
| `CSL` | High | Low | 3 + 3 + 12 = 18 |
| `CSH` | Low | High | 12 + 12 + 3 = 27 |

### 7.3 When does an instruction touch the memory?

To know when a chip sees an access, the total number of cycles of the instruction is not enough. We need to know **in which cycle** the access is.

This table counts the cycles of the instruction from 1. The notation of the operands is the one of the 6502 assemblers. It is for normal memory, without the extra cycle of the next section:

| Instruction | Total | Cycle of the access |
|---|---:|---|
| `LDA abs`, and also `LDX`, `CMP`, `BIT`, `ADC` and `SBC`, with `abs` or with an index | 5 | Reads in cycle 5 |
| `STA abs`, `STA abs,X` | 5 | Writes in cycle 5 |
| `LDA (zp)`, `LDA (zp),Y`, `LDA (zp,X)` | 7 | Reads in cycle 7 |
| `STA (zp)` and its other forms | 7 | Writes in cycle 7 |
| `ST0 #`, `ST1 #`, `ST2 #` | 4 | Writes in cycle 4 |
| `TST #,abs` and `TST #,abs,X` | 8 | Reads in cycle 7 |
| `INC abs`, `INC abs,X`, `TSB abs` | 7 | Reads in cycle 5, and writes in cycle 7 |
| `TRB abs` | 7 | Reads in cycle 5 |

Most instructions make their access in the **last** cycle. The exceptions are the ones that have some work to do with the value after they read it. The decimal mode adds one cycle to `ADC` and `SBC`, and the prefix `SET`, which has 2 cycles, adds three to the `ADC`, `AND`, `EOR` or `ORA` after it. With `SET`, that instruction works with the byte of the zero page that X selects, and not with A. These extra cycles come after the read, so they do not move it. An immediate operand, like the one of `LDA #`, is read in cycle 2.

Two details are different from other processors of the 6502 family:

- An index that crosses from one page of 256 bytes to the next one does not cost another cycle.
- An indexed instruction does not make false accesses to the video chips. In other processors, it can touch a wrong address while it calculates the good one, and if that address were the status register of the VDC, a flag would be lost. Here, `STA abs,X` and `STA (zp),Y` do not read the address before they write, and the video chips do not see the address without the carry.

The moment inside the cycle depends on the chip, and it is not the same for a read and for a write. Section 7.6 has these positions.

Other useful costs are `NOP` with 2 cycles, `SAX` with 3, `JMP abs` with 4, and `JMP (abs)` and `RTI` with 7.

### 7.4 The extra cycle

The video chips are slower than the RAM. When the CPU reads or writes in the offsets `$0000–$07FF`, it always stays one more cycle in the access. This is true for the VDC, the VCE and the VPC, and at both speeds. The RAM, the sound generator, the timer, the pad and the interrupt controller do not have it. We call it the **extra cycle**.

The rule is one more cycle for **each access**, not for each instruction. `INC` reads and writes, so it needs two more:

| Instruction | Accesses to the video chips | Cycles, extra ones included |
|---|---|---|
| `ST0 #`, `ST1 #`, `ST2 #` | 1 | 4 + 1 = 5 |
| `LDA abs`, `STA abs` | 1 | 5 + 1 = 6 |
| `TST #,abs` | 1 | 8 + 1 = 9 |
| `INC abs`, `TSB abs` | 2 | 7 + 2 = 9 |

The VDC can also make the CPU wait for more cycles, when the CPU needs the VRAM and the VRAM is busy ([HuC6270, section 9](huc6270.md#9-cpu-access-to-the-vram)). The CPU always waits a whole number of cycles, so at low speed it waits in steps of 12 clocks. The VCE and the VPC never make it wait.

### 7.5 Block transfers

The CPU has five instructions that copy a block of bytes: `TII`, `TDD`, `TIN`, `TIA` and `TAI`. The only difference between them is how the addresses move after each byte. `TIA`, for example, alternates between two destination addresses, as the data port of the VDC needs.

A block transfer has three parts:

1. **The preparation**, 14 cycles. The CPU saves three registers and reads the source, the destination and the length.
2. **The copy**, 6 cycles for each byte. The byte is read in the first of the 6 and written in the third.
3. **The end**, 3 cycles. The CPU recovers the registers.

So the total is `17 + 6·b` cycles for `b` bytes. The length has 16 bits, and a length of 0 copies 65536 bytes. The first byte is read in the cycle 15 of the instruction and written in the cycle 17. If one of the sides is in the video chips, each byte needs its extra cycle, and if the two sides are there, it needs two:

| Sides in the video chips | Cycles for b bytes |
|---|---|
| None | `17 + 6·b` |
| One | `17 + 7·b` |
| Two | `17 + 8·b` |

If the VRAM is busy, its waits are added to these numbers.

**Example.** A `TIA` sends 32 bytes to the VDC. Without waits it takes 17 + 7 · 32 = 241 cycles, which is 723 clocks, a bit more than half a line.

### 7.6 The end of an access

To describe the moment of an access we need one point of it to measure from. These documents use its end, and call it **z**:

> **z** is the clock where the access ends, with its extra cycle and all its waits included.

In the instructions that end with the access, like `STA abs` or `ST1 #`, z is also the first clock of the next instruction. This is practical, because you can calculate it by adding the cycles of the instructions. In an instruction with several accesses, each access has its own z.

**Example.** An `ST1` starts in the clock 100, at high speed. It has 5 cycles of 3 clocks, so its access ends in z = 115. If the VDC makes it wait 4 cycles more, z is 127.

The chip receives the value a little before z. The real moment depends on the chip and on the speed of the CPU:

| Access | High speed | Low speed |
|---|---|---|
| Write to a register of the VDC or of the VPC | `z − 1` | `z − 4` |
| Read of the status of the VDC | `z − 4` | `z − 19` |
| Write to the control register of the VCE | `z − 5`. The new dot clock is used in `z − 1` | Not specified |
| Read of `$1403` | `z` | `z` |
| Write to `$1403`, `$0C00` or `$0C01` | `z − 2`. In the SuperGrafx, `z − 3` for `$1403` | `z − 4` |

A write to the VDC acts a third of a cycle before the end of the extra cycle. A read of the status happens before the extra cycle, and this is why it is earlier.

### 7.7 Deadlines

The video chips do not use most of their registers directly. They copy each one to an internal latch in a certain moment of the line, and use the copy until the next time. A write after that moment does not have a partial effect. It waits for the next copy.

So each register has a **deadline**, the last moment for a write. All the deadlines of these documents are values of **z** for the high speed. "The deadline is 138" means that a write with z = 138 arrives in time, and a write with z = 139 is late.

For the registers that the VDC copies in the edges of the line, the deadline is 2 clocks before the edge. For example, the VDC copies the horizontal scroll in the clock 140, and the deadline is 138. The value has to be there a moment before it is copied.

At low speed, a write arrives in the VDC or in the VPC 3 clocks earlier in relation to z, so you can add 3 to these deadlines.

There is another detail. At high speed the CPU moves in steps of 3 clocks, so it cannot finish an access in any clock. If the deadline is 138, the last access in time ends in 138, 137 or 136. It depends on the position of the CPU cycles that we saw in [section 4.2](#42-cpu-cycles-and-dots).

## 8. Interrupts

### 8.1 Sources, mask and requests

The CPU has three interrupt inputs:

| Source | Who uses it | Bit in `$1402` and `$1403` | Vector |
|---|---|---|---|
| IRQ2 | The CD-ROM unit. The instruction `BRK` uses the same handler | 0 | `$FFF6` |
| IRQ1 | The VDC, or the two VDCs of the SuperGrafx | 1 | `$FFF8` |
| Timer | The timer inside the CPU | 2 | `$FFFA` |

The vector is the place of the memory with the address of the **handler**, the routine that the CPU runs for that interrupt. The register `$1402` is the **mask**. A bit with 1 disables its source. The register `$1403` shows which sources have a **request** in this moment, also the ones that are disabled. The flag `I` of the CPU disables the three of them.

### 8.2 The interrupts of the VDC

The VDC has six reasons to request an interrupt, and a bit in its **status register** for each one:

| Interrupt | Reason |
|---|---|
| Vertical blank | The picture has finished |
| Raster | The next row is the one that the program has selected |
| Overflow | A row has more sprites than the VDC can show |
| Collision | The sprite 0 has an opaque pixel in the same place as another sprite |
| End of the SAT transfer | The VDC has copied the list of sprites from the VRAM into its internal memory, the **SAT** (sprite attribute table) |
| End of the VRAM transfer | The VDC has finished a copy from one part of the VRAM to another one |

The signal is active while any of these bits is set. When the program reads the status register, the VDC clears the bits and the signal goes off. The end of the SAT transfer can set its bit again after that read ([HuC6270, section 11.1](huc6270.md#111-the-end-of-the-sat-transfer)). In the SuperGrafx, the VPC joins the signals of the two VDCs.

### 8.3 The moment of the decision

There is always some time between the request and the first instruction of the handler. The CPU never stops in the middle of an instruction. It decides near the end of each one, and then it needs 8 cycles to save its state and jump to the handler. If the request comes one clock too late for the decision, the CPU runs one complete instruction more.

The decision is **a third of a cycle before the end of the instruction**: 1 clock at high speed and 4 clocks at low speed. But which end? If the last cycle of the instruction is an access to the video chips, the CPU counts from the end that the instruction would have **without** the extra cycle and the waits of that access. The CPU has already decided when the chip makes it wait.

**Example 1.** At high speed, an `STA` to the VDC ends in z = 300. Its extra cycle is from 297 to 300. Without it the instruction would end in 297, so the CPU decides in the clock 296. A request in the clock 296 is accepted after this instruction. A request in the clock 297 has to wait for the end of the next one.

**Example 2.** An `ST1` has to end in 417, but the VDC makes it wait until 429. The decision does not move with the wait. It is in the clock 417 − 3 − 1 = 413. A request in the clock 420 comes during the instruction, but the CPU runs one more instruction before the handler.

![The moment of the decision of the CPU](images/system-interrupt.svg)

In an instruction with two accesses, like `INC`, only the last one has this treatment. The first one makes the instruction longer in the normal way. The same is true for `TST`, because it has another cycle after its read.

**Block transfers are an exception.** A block transfer is a single instruction, even if it copies thousands of bytes. The CPU decides only at the end of the whole transfer, and here the extra cycles do count. A long transfer can delay an interrupt for many lines. If it delays a raster interrupt, the change that the handler makes can move to a later row.

### 8.4 The switches act one instruction later

The CPU makes its decision with the flag `I` and the mask that it had **before** the instruction. Several behaviors follow from this:

- **After `CLI`, one more instruction runs.** Suppose that a request is waiting and the program executes `CLI`. During `CLI` the CPU still uses the old flag, so nothing happens at its end. The next instruction runs completely, and the interrupt comes after it. It is true even if that instruction is `SEI`. The same happens with a `PLP` that clears `I`, and with a write to `$1402` that enables a source.
- **After `SEI`, an interrupt can still come.** If the request arrives during `SEI`, in time for its decision, the old flag says that the interrupts are enabled. The handler runs, and the state that it saved has `I` set. The same happens with a `PLP` that sets `I`. After a write to `$1402` that disables the source, a handler can run too, but there the write did not change `I`, and the state that it saved has it clear.
- **`RTI` is different.** It uses the flag that it has just recovered. If a request is waiting, the CPU goes from one handler to the next one without running any instruction of the program between them.
- **`BRK` uses the new flag at once.** No interrupt enters between `BRK` and the first instruction of its handler.

### 8.5 Several requests, and requests that disappear

If the timer and the VDC both have an enabled request at the moment of the decision, the timer goes first. The other one waits until the flag `I` is clear again.

A read of `$1403` looks at the end of its cycle, a moment after the decision of the CPU. So it can show a request that came too late for that decision.

A request can also disappear at the last moment. Take a program that reads the status of the VDC in a loop, with the raster interrupt enabled. The request comes during the read itself, in time for the decision of the CPU. Does the handler run?

- At **high speed**, yes. The read of the status clears the flag, and the signal goes off one clock after the moment of the read. But that is already after the decision of the CPU. The handler starts, reads the status, and finds it empty.
- At **low speed**, normally not. The read happens longer before the end of the instruction. When the CPU decides, the signal is already off.

So a handler must be prepared to find a status without any flag. And a program should not wait for the same event in two ways at once, with a loop and with a handler.

The timer has a similar case with the write to `$1403` that removes its request. Suppose that the request comes during the `STA $1403` itself. The CPU continues to see a new request of the timer for 2 or 3 clocks, even if the write has already removed it.

- At **high speed**, if the request comes in the last cycle of the instruction, the CPU still sees it at the decision, and the handler runs. It can find that the request is not there anymore. If the request comes in an earlier cycle, the write cancels the interrupt.
- At **low speed**, the write cancels nearly all of them, because these 2 or 3 clocks are a small part of a cycle.

These are the exact clocks for a read of the status that ends in z. A request in the clock of the read is included in it, and a request in the clock of the decision is accepted:

| | Read of the flags | The signal goes off | Decision of the CPU |
|---|---|---|---|
| High speed | `z − 4` | `z − 3` | `z − 4` |
| Low speed | `z − 19` | `z − 18` | `z − 16` |

At low speed, a request that comes in `z − 18`, `z − 17` or `z − 16` is not taken by the read. The CPU accepts it, and its flag is still set in the handler.

For the timer, a good choice for an implementation is this one: if the timer makes its request in the clock q, and the write removes it, the CPU still accepts it when `q ≤ decision < q + 3`. For example, an `STA $1403` at high speed that ends in z = 300 acts in 298, and in 297 in the SuperGrafx. The decision is in 299:

| Clock of the request | PC Engine | SuperGrafx |
|---:|---|---|
| 296 | No handler | No handler |
| 297 | The handler runs, and the request is clear | The handler runs, and the request is clear |
| 298 | The handler runs, and the request is clear | The handler runs, and the request stays |
| 299 | The handler runs, and the request stays | The handler runs, and the request stays |

If the program disables an interrupt in the VDC, the requests that already exist do not disappear. Only a read of the status removes them.

## 9. The timer

The CPU contains a small **timer**. It has no relation with the picture, but its interrupts compete with the ones of the VDC, and its exact moments are visible to a program.

### 9.1 How it works

The timer has two parts. A **divider** counts 1024 cycles of the high speed, which are 3072 clocks. Each time that it finishes, a **counter** of 7 bits goes down by one. The divider does not change with the speed of the CPU, so the timer has the same rhythm with `CSL` and with `CSH`.

| Offset | Write | Read |
|---|---|---|
| `$0C00` | Bits 0–6: the reload value | Bits 0–6: the counter |
| `$0C01` | Bit 0: 1 to start, and 0 to stop | The same as `$0C00` |

These two registers repeat until `$0FFF`. When the timer starts, the counter takes the reload value. When the counter is 0 and it has to go down once more, the timer requests its interrupt, the counter takes the reload value again, and everything continues. So the time between two interrupts is

```text
(reload value + 1) · 1024 cycles
```

With the value 0 it is 1024 cycles, a bit more than two lines. With the maximum, 127, it is 131072 cycles, about 18 milliseconds.

The program removes the request with a write of any value to `$1403`. A read of `$1403` does not remove it. If the program is late and the timer finishes several times, there is still only one request.

### 9.2 The first period

The divider starts again when the timer starts. This is why the time to the first interrupt is almost the same for any moment of the start. This table is for a start at high speed, the reload value 0 and the position 0 of the timer, which we will see below. In the other positions, a part of the events comes one cycle earlier. The cycles are counted from the end of the write that starts the timer:

| Cycle | Event |
|---|---|
| 1026 | A read of the counter still gives 0 |
| 1027 | A read gives `$7F`, for this cycle only |
| 1028 | A read gives the reload value. The request is visible in `$1403` |

The value `$7F` is what a counter of 7 bits has when it goes below 0. For one cycle the program can see it before the reload value replaces it. The cycle 1027 is also the deadline for a new reload value. A write to `$0C00` that ends in it, or before, is used for the next period. A later one has to wait for the period after it. A write to `$0C00` never changes the counter that is running.

The same cycle is the border for the acknowledgment. A write to `$1403` that ends in the cycle 1027 is too early, and the request comes after it. One that ends in 1028 removes the request in the PC Engine, but not in the SuperGrafx.

**The clock of the timer.** The timer has a clock of its own, which never stops, not even when the timer is stopped. It has one **tick** every 3 master clocks, as many as a CPU cycle at high speed. The write that starts the timer does not start this clock. It waits for the next tick, and the 1024 cycles are counted from there.

When the console is turned on, the ticks take one of three positions in relation to the CPU cycles. We call them 0, 1 and 2. The position stays the same until the console is turned off.

The write acts 2 master clocks before its end at high speed, and 4 at low speed, so it can meet a different tick. This gives the clock of the request, in master clocks from the end of the write, with the reload value 0:

| Position | Start at high speed | Start at low speed |
|---|---|---|
| 0 | 3082 | 3079 |
| 1 | 3081 | 3078 |
| 2 | 3080 | 3080 |

The distance between the two columns is 3 clocks or 0, and never another number, because the ticks are the same ones for both.

An implementation can calculate these numbers in this way. Take the first tick after the clock where the write acts. In the clock of the write itself it does not count. From this tick, count 1024 ticks more. After 6 master clocks more, the counter goes below 0, and a read gives `$7F`. After another 3 clocks, the counter takes the reload value and the timer requests its interrupt.

The rest comes from this clock. A read looks at the end of its cycle, a high speed write to `$0C00` acts 2 clocks before the end, and the decision of the CPU is 1 clock before the end. A new reload value must arrive before the clock of the request. A write to `$1403` can also remove the request in its same clock. So the three positions do not move everything in the same way. The table is in CPU cycles of high speed. In the rows with a low speed start, the program goes back to high speed after it:

| Start | Position | A read gives `$7F` | First read with the request | First end of an instruction that accepts it | Last write for the reload |
|---|---|---|---|---|---|
| High speed | 0 | 1027 | 1028 | 1028 | 1027 |
| High speed | 1 | 1026 | 1027 | 1028 | 1027 |
| High speed | 2 | 1026 | 1027 | 1027 | 1027 |
| Low speed | 0 | 1026 | 1027 | 1027 | 1026 |
| Low speed | 1 | 1025 | 1026 | 1027 | 1026 |
| Low speed | 2 | 1026 | 1027 | 1027 | 1027 |

**Example.** In a PC Engine, the position is 0 and the start is at high speed. The request comes in the clock 3082. A read that ends in the cycle 1027 looks at `$1403` in 1027 · 3 = 3081, and does not see it. The next one looks in 3084, and does. A write to `$1403` that ends in the cycle 1028 acts in 3084 − 2 = 3082, exactly the clock of the request, and removes it.

**The SuperGrafx.** The write to `$1403` at high speed acts one clock earlier, 3 before its end. In the last example it acts in 3081. The request comes after it, and stays. So, after a start at high speed with the reload value 0, a high speed write that must remove the request in both consoles and in the three positions has to end in the cycle 1029 or later. At low speed there is no difference.

### 9.3 Starting and stopping

- Only the bit 0 of `$0C01` counts. `$01` and `$FF` start the timer, and `$02` or `$FE` stop it.
- A write of 1 when the timer is already running does nothing.
- A start after a stop takes the reload value again, and waits for a complete period.

A stop has a surprise. If the program stops the timer in the **first half** of the 1024 cycles, the counter keeps its value. If it stops it in the **second half**, the counter goes down by one. And if the counter was 0, the timer requests an interrupt, although the program has just stopped it. With the reload values 0, 1 and 3, the first stop that requests the interrupt ends 513, 1537 and 3585 cycles after the start, with both writes at high speed.

This request does not arrive at once. If the program has `NOP` instructions after the stop, the CPU still runs two of them at high speed, and one at low speed, before it enters the handler. Near the normal end of the period it is faster. With the reload value 0, high speed and the position 0, a stop that ends 1026 or 1027 cycles after the start lets one `NOP` run, and from 1028 none, because the normal request has already come.

A write to `$0C00` with the timer stopped does not change what a read gives. The new value is used in the next start.

**Example.** The reload value is 5. A stop that ends 512 cycles after the start leaves 5 in the counter. With 513 it leaves 4, and with 1537 it leaves 3. None of these stops requests an interrupt.

A possible explanation of the extra step is a binary divider, where the timer goes down when the highest bit of the divider changes from 1 to 0. Normally this happens every 1024 cycles, when the divider goes back to 0. This bit is 0 in the first half and 1 in the second half. If a stop clears the divider in the second half, the bit also changes from 1 to 0, and the counter takes a normal step. An implementation has to add the delays of section 9.2 to it.

![The first period and the stop of the timer](images/system-timer.svg)

## 10. The rest of the hardware page

The other areas of the hardware page do not belong to the picture. But a program can read them, some games do it by accident, and the result depends on what the CPU did before.

**The input and output buffer.** The area from `$0800` to `$17FF` is inside the CPU chip. Many of its registers do not have 8 bits, or cannot be read. What does a read give for the bits that do not exist? The chip has a small memory, a buffer, with the last byte that passed through this area. The missing bits come from it.

| Offset | What a read gives |
|---|---|
| `$0800–$0BFF`, sound | The complete buffer |
| `$0C00–$0FFF`, timer | Bits 0–6: the counter. Bit 7: the buffer |
| `$1000–$13FF`, pad | The port |
| `$1400`, `$1401` | The complete buffer |
| `$1402` | Bits 0–2: the mask. Bits 3–7: the buffer |
| `$1403` | Bits 0–2: the requests. Bits 3–7: the buffer |

The buffer changes with any write to this area, and with a read of the timer, the pad, `$1402` or `$1403`. The accesses to the video chips, to the memory and to `$1800–$1FFF` do not change it.

The buffer takes the request of the timer one clock later than the instruction. If the request comes in the clock `z + 1` of a read of `$1403`, the program reads 0 in the bit 2, and the buffer has 1. The request at the end of a SAT transfer does not have this extra clock: a block transfer from `$1403` sees it in the same cycle as `LDA`.

**Block transfers from this area.** If the source of a block transfer is between `$0800` and `$17FF`, the CPU copies zeros. The buffer, however, takes the real value of the register, as in a normal read. From the video chips and from `$1800–$1FFF`, a block transfer copies the same values as `LDA`.

**The pad.** A read of `$1000` gives the four selected buttons in the bits 0–3: 1 for a free button and 0 for a pressed one. The bits 4 and 5 are 1. The bit 6 says in which country the console was sold: it is 1 in a Japanese PC Engine. Games of another region can look at it and stop. The bit 7 is 1 if there is no CD-ROM unit. So a Japanese console without the unit and without any button pressed gives `$FF`.

**The area of the CD-ROM.** Without a CD-ROM unit, `$1800–$1FFF` gives `$FF`.

**Running code from here.** The hardware page is for data. If the CPU tries to run an instruction from `$1403`, the program can stop forever, although a data read of the same address works.

## 11. The journey of a pixel

This section follows the first pixel of a row from the VRAM to the output. The display has 256 pixels and D = 4, and the scroll, in the registers BXR (horizontal) and BYR (vertical), is 0. The timetable of the VRAM can have four forms, the **VRAM access modes**. The example uses the mode 0, the normal one.

**The line before, clock 1230.** The VDC already knows the number of the next row. It searches its list of 64 sprites and selects the ones that touch that row.

**The line before, after the clock 1233.** The time of the background is over. The VDC uses the free time to read the drawings of the selected sprites, and keeps them inside the chip.

**Clock 0.** The horizontal sync. In the SuperGrafx, the VPC copies its registers for the new line.

**Clocks 134 to 140.** The VDC prepares the row. It looks at which layers are enabled, and it takes the scroll position. After this moment the program cannot change the position of this row.

**Clocks 145 to 212.** The VDC reads the background for our pixel. First it needs one word of the map, which says which tile goes there. Then it needs two words of that tile, with the pixels. The three words are taken in different moments, so a program can still change the tile when it is too late to change the map. The CPU can use the VRAM only in certain moments, the **slots**. The last slots that are in time to change the three words are the ones of the clocks 153, 201 and 209.

**Clock 264.** Everything is ready. The VDC takes the background pixel and the sprite pixel, decides which one is in front, and gives an index. If the sprite 0 collides with another sprite in this pixel, the collision interrupt comes here.

**Only in the SuperGrafx.** The other VDC gives its own index in the same moment, and the VPC chooses one of the two. The program can divide the line into parts with different rules for this choice, with two **windows** ([HuC6202, section 5](huc6202.md#5-windows)).

**Clock 266.** The VCE uses the index to look for the color in the palette. These documents call this moment **U**.

**Clock 276.** The color leaves the VCE and goes to the output. This moment is **V**, the reference for the position of a color on the screen.

The next pixels follow with a distance of 4 clocks. The chips work as a **pipeline**: several pixels are inside at the same time, each one in a different stage.

If the program changes the dot clock in the middle of a line, the pixels that are in the pipeline finish it with the new dot clock ([HuC6260, section 6](huc6260.md#6-the-color-pipeline)).

The analog output adds its own delay, which is not part of these documents. The clock 276 is a reference to compare colors with each other.

![The path of a pixel](images/system-pixel.svg)

## 12. A complete example: a split screen

A fixed score panel over a moving background needs a change of scroll in the middle of the picture. This section calculates it with real numbers.

The panel uses the rows 0 to 31, and the scenery starts in the row 32. The display is the one of 256 pixels. The row 32 needs a different horizontal scroll.

**Step 1: ask for the interrupt.** The VDC has a register, RCR, for the row in which we want an interrupt. The value is the number of the row plus 64, so we write 32 + 64 = 96. The VDC requests the interrupt in the clock 1230 of the line before the row 32.

**Step 2: know the deadline.** The horizontal scroll is the register BXR. The VDC copies it once in each line, and the deadline is z = 138. So the time that we have goes from the clock 1230 of one line to the clock 138 of the next one:

```text
(1365 − 1230) + 138 = 273 clocks = 91 CPU cycles
```

**Step 3: count the handler.** This is a short one, up to the write that changes the scroll:

```text
                          cycles    total
entry in the handler         8        8
PHA                          3       11
LDA $0000    status          6       17     the VDC removes its request
ST0 #7       select BXR      5       22
ST1 #low     low byte        5       27
ST2 #high    high byte       5       32
```

The write ends 32 cycles after the entry, which are 96 clocks. To this we add the time that the CPU needs to finish the instruction that it was running. There is a lot of time left, 91 − 32 = 59 cycles, so nearly any instruction can be running and the change is still in time.

**Step 4: is it too early?** In this example the write ends near the clock 1326 of the line of the row 31. The last color of that row ends in the clock 1300. An earlier write would also be safe. The VDC copied the scroll of that row in the clock 140. The register can change, but the copy does not. The program has a complete line to write, and the change always appears at the start of a row.

**Step 5: what can go wrong.** If the program is in the middle of a long block transfer when the request comes, the handler starts too late. The exact limits are in clocks. Count them from the request to the start of the 8 cycles of the entry. Up to 177 clocks, both bytes are in time. From 178 to 192 clocks, only the high byte misses the deadline, and the row 32 has the new low byte with the old high byte. From 193 clocks both are late, and the row 32 has the old scroll. The complete change appears in the row 33, or later if the transfer is very long. If this happens in some frames and not in others, a line of the picture flickers.

The vertical scroll has a different and more interesting behavior. It has its own section, [HuC6270, section 7.3](huc6270.md#73-the-vertical-position).

## 13. Clock sheets

These tables have the exact clocks of a steady line in the three normal displays. They use some registers and events of the VDC that the document of the HuC6270 explains:

| Name | What it is | Section |
|---|---|---|
| CR | The control register: enables the layers and the interrupts | [3.1](huc6270.md#31-cr-control) |
| MWR | The access modes of the VRAM and the size of the map | [3.2](huc6270.md#32-mwr-use-of-the-memory) |
| BXR, BYR | The horizontal and the vertical scroll | [7.2](huc6270.md#72-the-horizontal-position), [7.3](huc6270.md#73-the-vertical-position) |
| Vertical counter | It counts the lines of the four vertical parts | [6.1](huc6270.md#61-the-four-parts-of-a-frame) |
| Vertical scroll request | A write to BYR asks the VDC to use the new value in the next row | [7.3](huc6270.md#73-the-vertical-position) |
| RCR | The row of the raster interrupt | [6.3](huc6270.md#63-the-raster-interrupt) |
| SAT transfer | The copy of the list of sprites from the VRAM into the VDC. DVSSR has its address, and a bit of DCR repeats it in each frame | [10.2](huc6270.md#102-the-sat-transfer) |

### 13.1 Displays

| | 256 pixels | 352 pixels | 512 pixels |
|---|---|---|---|
| D | 4 | 3 | 2 |
| HSR | `$0202` | `$0303` | `$0B02` |
| HDR | `$031F` | `$062B` | `$053F` |
| Dot of L | 34 | 50 | 106 |
| Dot of E | 290 | 402 | 618 |

### 13.2 Events of a line

| Event | Edge | 256 | 352 | 512 |
|---|---|---:|---:|---:|
| Horizontal sync, copy of the VPC registers | | 0 | 0 | 0 |
| HDS is taken | `K(10)`, or `K(18)` with 352 | 42 | 57 | 22 |
| Enabled layers, bit CM of MWR, and vertical scroll request are taken | `K(L−1)` | 134 | 150 | 212 |
| HDW is taken, vertical counter advances | `K(L)` | 138 | 153 | 214 |
| BXR and BYR are taken | `P(L)` | 140 | 154 | 215 |
| CPU slot limit at the start of the background | `P(L+2) − 3` | 145 | 157 | 216 |
| Sprite overflow interrupt | `K(L+9)` | 174 | 180 | 232 |
| Pixel 0 leaves the VDC, collision interrupt | `P(L+31)` | 264 | 247 | 277 |
| Color of the pixel 0 leaves the VCE | `V(L+31)` | 276 | 256 | 282 |
| HDE is taken | `K(E)` | 1162 | 1209 | 1238 |
| Comparison with the raster register | `K(E+16)` | 1226 | 1257 | 1270 |
| Raster interrupt | `K(E+17)` | 1230 | 1260 | 1272 |
| CPU slot limit at the end of the background, start of the sprites | `P(E+18) − 3` | 1233 | 1261 | 1272 |
| Color of the last pixel has left the VCE | `V(E+30) + D` | 1300 | 1312 | 1306 |

In the first line after the picture:

| Event | Edge | 256 | 352 | 512 |
|---|---|---:|---:|---:|
| Start of the vertical blank for the transfers | `P(L)` | 140 | 154 | 215 |
| Vertical blank interrupt, VM, SM and SCREEN of MWR are taken | `P(L+6)` | 164 | 172 | 227 |

`V` is the moment when a color leaves the VCE ([HuC6260, section 6](huc6260.md#6-the-color-pipeline)).

### 13.3 Deadlines

Each value is the last z, at high speed, of a write that arrives in time.

| Register | Used for | 256 | 352 | 512 |
|---|---|---:|---:|---:|
| HSR, high byte | HDS of this line | 40 | 55 | 20 |
| CR, layers | This row | 132 | 148 | 210 |
| CR, layers, in the line before VDS | Burst mode of this frame | 132 | 148 | 210 |
| MWR, bit CM | This row | 132 | 148 | 210 |
| BYR | Request of a new vertical position in this row | 132 | 148 | 210 |
| HDR, low byte | HDW of this line | 136 | 151 | 212 |
| VSR, VDR, VCR | Vertical part that starts in this line | 136 | 151 | 212 |
| BXR, value of BYR | This row | 138 | 152 | 213 |
| CR, overflow enable | Interrupt of this row | 174 | 180 | 232 |
| CR, collision enable | Contact in the pixel 0 | 264 | 247 | 276 |
| HDR, high byte | HDE of this line | 1160 | 1207 | 1236 |
| RCR | Interrupt of this line, for the next row | 1224 | 1255 | 1268 |
| CR, raster disable | Interrupt of this line, for the next row | 1228 | 1258 | 1270 |
| CR, raster enable | Interrupt of this line, for the next row | 1232 | 1261 | 1272 |
| DVSSR, high byte. DCR, bit 4 | Request of the SAT transfer in this blank | 140 | 154 | 215 |
| CR, vertical blank enable | Interrupt of this frame | 164 | 172 | 227 |
| MWR, the other fields | Next frame | 164 | 172 | 227 |
| DVSSR | Address of the SAT transfer of this blank | 170 | 176 | 229 |

Two bits of the same register can have different deadlines, like the bit CM and the other fields of MWR. In another example, with 256 pixels a write to CR that ends in z = 134 is late to hide the sprites of this row, but it is in time to enable the overflow interrupt.

### 13.4 Useful distances

The values are master clocks.

| From | To | 256 | 352 | 512 |
|---|---|---:|---:|---:|
| Raster interrupt | Horizontal sync | 135 | 105 | 93 |
| Raster interrupt | Enabled layers are taken | 269 | 255 | 305 |
| Raster interrupt | BXR and BYR are taken | 275 | 259 | 308 |
| Raster interrupt | Sprite overflow interrupt | 309 | 285 | 325 |
| Raster interrupt | Collision interrupt in the pixel 0 | 399 | 352 | 370 |
| Raster interrupt of the row after the last one | Vertical blank interrupt | 299 | 277 | 320 |
| Vertical blank interrupt | Request of the end of the SAT transfer, in the VRAM modes 0 to 2 | 4161 | 3116 | 2054 |

The last row is the moment when `$1403` shows the request. In some cases the CPU can recognize it one clock later ([HuC6270, section 11.1](huc6270.md#111-the-end-of-the-sat-transfer)).

## 14. When two events meet

What happens if the CPU writes to a register in the same clock in which the chip looks at it? The tables of these documents already include the answer, but if you build the hardware you need the rules:

1. **Writes and latches.** A write is in time if its z is equal to the deadline or before it. For the registers that the VDC copies in the edges of the line, the deadline is 2 clocks before the edge. For the bits that enable the vertical blank, the overflow and the end of a VRAM transfer, for the request of a SAT transfer, and for the fields VM, SM and SCREEN of MWR, the deadline is the edge itself.
2. **Reads of the status.** The read looks at the flags in the clock of [section 7.6](#76-the-end-of-an-access). It includes a request that comes in that same clock. Later requests stay for the next read. Two flags have an exception: the collision ([HuC6270, section 8.5](huc6270.md#85-collisions)) and the end of the SAT transfer ([section 11.1](huc6270.md#111-the-end-of-the-sat-transfer)).
3. **Requests of the VRAM.** A slot accepts a request that arrives in its same clock.
4. **A request is not taken back.** A write that disables an interrupt of the VDC does not remove a request that already exists. Only a read of the status does it.
5. **The timer.** A new reload value must arrive before the clock of the request. An acknowledgment that acts in the clock of the request removes it, if there was no request before.

## 15. Unspecified behavior

A good reference also says what it does not define. The next points can change from one console to another, or are not known. A program must not depend on them, and an implementation can choose.

| Point | Notes |
|---|---|
| Position of the CPU cycles in the line after power on | One of three |
| Line of the frame in which the CPU starts after power on | It can change each time. An implementation can choose a random line |
| Position of the timer after power on | One of three (section 9.2) |
| An acknowledgment of the timer in the clock where another period ends, with an old request still there | If the new request stays |
| A stop of the timer at another speed than the start | The exact border between the two halves |
| Counter of the timer before the first start | It must not be used |
| Low speed, exact moments inside an access to the video chips | The CPU waits in complete cycles. The exact clock in which a request arrives, or in which the VDC lets the CPU continue, is not defined |
| Code in the hardware page | The result of running instructions from the registers |
| Absolute delay of the analog video output | The positions of the colors in relation to each other are defined |
| Length of the horizontal and the vertical sync pulses | These chips use only the start of each one |
| State of the memories and of the registers after power on | Programs must write everything that they use |
| Other models | These documents describe the PC Engine CoreGrafx and the SuperGrafx. The dot clock can be different in other models |

Each document has its own list.
