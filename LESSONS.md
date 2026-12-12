# Lessons

One lesson per step. Each step is a small program that runs and shows something.
Notation: `$` = hex, `#` = the literal number (no `#` = the memory at that address), `.b/.w/.l` = 8/16/32 bits.

## Step 1: the flasher (`src/flasher.s`, `src/step1_solid_red.s`)

Result: the flasher shows colour stripes; the exercise shows solid red. Verified by Martin 2026-11-21.

- Memory is numbered one-byte boxes; the address is the box number. The custom chips are just memory at `$dff000`.
- The CPU has 8 data registers `d0`-`d7` and 8 address registers `a0`-`a7`. Work is: load a value, change it, store it.
- `op.size source,destination`: the source comes first. `move.w d0,d1` copies `d0` into `d1`.
- `lea $dff000,a6` puts the chip base address in `a6`. `6(a6)` means the memory at `a6+6`.
- `$dff006` holds the beam position; `$dff180` is COLOR00 (background), format `$0RGB`, 4 bits each.
- `btst #6,$bfe001` tests the left mouse button (bit is 0 while pressed) and leaves the result in the flags; `bne.s .loop` reads the flags and jumps back.
- `rts` returns to the OS.
- Stripes: the loop runs thousands of times per frame and the colour is the beam position. Solid red: the colour is a constant (`#$0f00`), so every pass writes the same value.

## Step 2: own the machine (`src/step2_own_the_machine.s`)

Result: solid green, pointer gone, Workbench returns normal after the left button. Verified by Martin 2026-11-21.

- DMA = the chips reading memory on their own (screen, sprites, copper, disk, sound). `DMACON` (`$dff096`) switches channels on and off.
- Interrupts = the chips tapping the CPU on the shoulder (e.g. once per frame). `INTENA` (`$dff09a`) switches them on and off. `INTREQ` (`$dff09c`) holds pending ones.
- SET/CLR bit: bit 15 = 0 clears the other bits you give, bit 15 = 1 sets them. `#$7fff` = everything off; `saved | $8000` = put back what was on.
- Save before you change: read `DMACONR` (`$dff002`) and `INTENAR` (`$dff01c`), set bit 15, keep in `d6`/`d7`, write back at the end.
- Wait for the beam at line 256 (`move.l $04(a6),d0`, `and.l #$1ff00`, `cmp.l #$10000`) before switching things off, so nothing tears.
- Pointer gone: the mouse pointer is a sprite, fetched by DMA. No DMA, no sprite.
- Workbench is frozen, not stopped: no interrupts means no timer tick, so the OS cannot run or repaint. That is why the colour stays.
- Colour registers are write-only: `COLOR00` cannot be read back, so the old colour could not be saved. We wrote Workbench's grey (`$0aaa`) by hand; step 5 restores properly through the OS.

## Step 3: the Copper (`src/step3_copper.s`)

Result: three colour bands (red, green, blue) with the CPU idle. Verified by Martin 2026-11-27, and he changed the first WAIT to `$8001` himself to get a bigger red band.

- The Copper is a small chip that runs a tiny program of its own, once per screen, in step with the beam. The CPU only sets it up.
- Two instructions, two 16-bit words each. MOVE: first word = the register's offset from `$dff000` (`$0180` = COLOR00), second word = the value. WAIT: first word = line in the high byte and horizontal position in the low byte, with bit 0 = 1; second word `$fffe` = compare everything.
- `$ffff,$fffe` is a WAIT that never ends: the end of the list. Always put it last.
- One byte holds the line, so WAITs reach line `$ff` (255) only. Lines beyond need a special trick (later).
- The list must sit in chip RAM (the memory the custom chips can reach). `section ...,data_c` puts it there.
- `COP1LC` (`$dff080`) = where the list starts. A write to `COPJMP1` (`$dff088`) = jump there now.
- DMA on: `#$8280` = set bit 15 + `DMAEN` (master switch, `$0200`) + `COPEN` (`$0080`). Copper DMA needs both.
- The OS's own Copper list address comes from `graphics.library` (offset 38 of its base, `gb_copinit`). Save it at the start and write it back to `COP1LC` at the end, or the stripes stay on top of Workbench. Step 5 explains the OS side properly.

## Step 4: moving bands (`src/step4_moving_bands.s`)

Result: the red band's lower edge slides up and down by itself while the CPU only changes one number per frame. Verified by Martin 2026-11-27.

- The Copper list is ordinary memory. Give a word a label (`wait1:`) and the CPU can change it while the Copper runs. The Copper re-reads its list from the top every frame.
- The high byte of a WAIT's first word is the line, so `move.b d3,wait1` sets the line (the machine is big-endian: the high byte sits at the lower address).
- Once per frame: wait until the beam is on line 256, do the work, then wait until it has left line 256. Without the second wait the loop runs many times inside the one line.
- Bounce: a step register (`+1` or `-1`), `add.b`, compare against the limit, `neg.b` flips the step. The test is `cmp.b` for equality, so a step that jumps over the limit never turns around.
- WAITs in a list must go in increasing line order. The moving WAIT must stay above the next fixed one.

## Step 5a: one bitplane (`src/step5a_one_bitplane.s`)

Result: a yellow block on a dark blue screen, drawn by us in memory and shown by the chips on their own. Verified by Martin 2026-11-27; he also experimented with the colours.

- A bitplane is a block of memory where every bit is one pixel. Bit 0 shows colour 0 (`COLOR00`), bit 1 shows colour 1 (`COLOR01`).
- 320 pixels = 320 bits = 40 bytes per row; 256 rows = 10240 bytes. It must live in chip RAM (`section ...,bss_c`).
- Draw by writing bytes: `move.b #$ff,(a1)+` sets 8 pixels. `dbf` counts down to -1, so a loop of N passes starts at N-1. Row skip: `lea ROWB-20(a1),a1`.
- Plane address into the Copper list: `BPL1PTH`/`BPL1PTL` (`$00e0`/`$00e2`), high and low 16 bits. `swap d0` swaps the halves of a register.
- Setup words in the list: `DDFSTRT`/`DDFSTOP` (fetch start/stop, 320 px wide), `DIWSTRT`/`DIWSTOP` (visible window), `BPLCON0` = `$1200` (1 plane, colour on, lowres), `BPL1MOD` = 0 (rows follow each other).
- DMA on: `#$8380` = set + DMAEN + BPLEN (`$0100`) + COPEN.
- The OS owns the screen settings, so the program asks it to let go with `LoadView(NULL)` (`-222`) plus two `WaitTOF` (`-270`), and gives the screen back with `LoadView(old)`. The old view is `gb_ActiView` (offset 34), the OS's Copper list `gb_copinit` (38).
- Colour registers are `$0180` + 2 per colour: `COLOR01` is `$0182`. The Copper ignores writes below `$40`, so a mistyped register number silently does nothing and the colour is whatever was left over.

## Step 5b: three bitplanes (`src/step5b_three_bitplanes.s`)

Result: eight vertical bars in eight colours (black, red, green, yellow, blue, magenta, cyan, white). Verified by Martin 2026-11-27, who then edited the colours and the bar table.

- With N planes every pixel has N bits, one from each plane. Joined they make a colour number from 0 to 2^N - 1, which picks `COLOR00`, `COLOR01`, and so on. Three planes = 8 colours.
- `BPLCON0` = `$3200`: the 3 in the top digit is the number of planes ($3000), `$0200` is colour on.
- The planes sit one after another in chip RAM. The Copper list has one pointer pair per plane (`$00e0`/`$00e2`, `$00e4`/`$00e6`, `$00e8`/`$00ea`), each filled in by the CPU. `addq.l #8,a1` steps to the next pair, `lea PLSIZE(a0),a0` to the next plane.
- Drawing: a table (`bars`) holds the colour number of each of the 40 byte columns. For each plane the code tests one bit of that number (`btst d1,d0`), turns the flag into `$ff` or 0 (`sne`), and writes the byte.
- Colour registers are `$0180` + 2 per colour (`COLOR05` = `$018a`). Only the value word is yours to change.
- Colour 5 is binary `101`: plane 0 and plane 2 have a 1 in that pixel, plane 1 has a 0.

## Step 5c: 256 colours, 24-bit palette (`src/step5c_256_colours.s`)

Result: a smooth vertical gradient, one colour number per scanline. Verified by Martin 2026-11-27; he also broke the formula on purpose and saw the colours go wrong.

- 8 planes = 8 bits per pixel = colour numbers 0..255. `BPLCON0` = `$0210`: for 8 planes bit 4 is set and bits 14-12 are 0 (the plane count is spread over two places).
- Draw: for plane p and line y, a row is all `$ff` if bit p of y is set, else 0. Then every pixel on line y has colour number y.
- A colour is 24 bits (8 per channel) but a colour register is 16 bits and only 32 are visible at a time.
- Bank: `BPLCON3` bits 15-13 choose which bank of 32 colour registers you see or write (8 banks = 256 colours).
- Two passes per bank: the HIGH 4 bits of each channel first, then set `LOCT` (`$0200` in `BPLCON3`) and write the LOW 4 bits into the same registers.
- A `$0RGB` word is built with shifts: red `lsl #8`, green `lsl #4`, blue as is, joined with `or`.
- A wrong register in a formula (`sub.w d0,d2` instead of `d3`) gives a valid but wrong colour; the chips do not complain.
- Saving the DMA and interrupt state in memory (`olddma`, `oldint`) frees the registers for the palette loops.

Step 5 is complete: a Copper-driven screen, then one bitplane, then eight, then a 24-bit palette.

## Step 6: FMODE=3, the 64-bit fetch (`src/step6_fmode3.s`)

Result: 8 shades of upright bars repeated 5 times, inside a white frame on all four edges. Verified by Martin 2026-12-12.

- `FMODE` (`$01fc`) = 3: the chips fetch each bitplane 64 bits at a time, not 16. The picture can be the same; fewer trips to memory leave more time for the CPU and blitter.
- Each plane must start at an address divisible by 8, because the wide fetch ignores the lowest 3 bits. Round up: add 7, then `and.l #-8`.
- `DDFSTRT`/`DDFSTOP` are beam positions where fetching starts and stops on a line. A block is now 64 pixels = `$20` positions, so 320 pixels = 5 blocks: `$38 + 4*$20 = $b8`.
- On exit, set `FMODE` back to 0 before the OS gets the screen.
- Experiment (Martin, 2026-12-12): `DDFSTOP` = `$0058` scrambled the picture. Only 2 blocks (16 bytes) are fetched per line, but a row is 40 bytes, so each screen line starts reading where the last one stopped and drifts further out of step.

## Step 7: a sprite (`src/step7_sprite.s`)

Result: a red ball bouncing left and right over the picture. Verified by Martin 2026-12-12.

- A sprite is a small separate picture that the chips lay on top while drawing. Moving it means changing its position; the bitplane is never redrawn.
- In chip RAM: 2 control words (position), 2 words per line, 2 zero words. One bit from each word gives 0 (see-through) or colour 1..3.
- 8 sprites, pointers from `SPR0PTH` (`$0120`). Unused ones point to an empty sprite. The Copper list sets the pointers every frame.
- Sprite 0's colours are `COLOR17`-`COLOR19` (`$01a2`-`$01a6`).
- `SPREN` (`$0020`) in `DMACON` switches sprite DMA on.
- The second byte of the first control word is the horizontal position (in steps of 2 pixels), so `move.b d3,ball+1` moves the ball.
- Experiment (Martin, 2026-12-12): at speed 3 the ball left the screen and came back. The turn test was `cmp.b` + `bne`, true only when exactly on the edge number, and 128 + 3 + 3 ... jumps over 216; a byte wraps from 255 to 0, so the ball returns from the other side. Fix: test "at or past the edge" with `blo` (branch if lower) and `bhi` (branch if higher).

## Step 8: steering with the mouse (`src/step8_mouse.s`)

Result: the ball follows the mouse. Verified by Martin 2026-12-12.

- `JOY0DAT` (`$dff00a`) holds two counters, low byte sideways and high byte up/down. They give movement, not position: the program keeps x and y itself.
- Once per frame: new counter minus old, with `sub.b`, is right even across the wrap from 255 to 0. `ext.w` widens the result to a word and keeps the sign.
- Keep the ball on screen by testing "past the edge" and setting it back to the edge.
- Vertical position: top line in the first control word, bottom line in the second. Lines of 256 and up put their ninth bit in bits 2 (top) and 1 (bottom) of the second word; bit 0 is the odd pixel of x.
- A short branch (`bne.s`) only reaches about 127 bytes; `bne.w` reaches further.
- Experiment (Martin, 2026-12-12): swapping the subtraction to `sub.b d1,d5` made the ball run wild: the result lands in the second register, so `d1` still held the raw counter and that was added every frame. Mirroring is done where the movement is applied: `sub.w d1,d3` instead of `add.w`, and then mouse right moves the ball left.

## Step 9: fireflies on sine waves (`src/step9_fireflies.s`)

Result: eight sprites swirling in a chain over a night sky; the first scene of Dawnbringer. Verified by Martin 2026-12-12.

- A sine table is one wave worked out in advance (here 256 values, 0..255). Counting through it gives motion that slows into each turn, with no maths at run time.
- `move.b (a2,d4.w),d0` reads entry `d4` of the table at `a2`. `and.w #255,d4` wraps to the start.
- x and y read the same table at different speeds, which draws loops.
- Each sprite reads a little later than the one before (`XSTEP`, `YSTEP`), which makes the chain.
- Each sprite pair has its own 3 colours (`COLOR17`-`19`, `21`-`23`, `25`-`27`, `29`-`31`), so the tail can fade.
- Pulse (Martin, 2026-12-12: "Much cooler. Gave it depth"): the same table also drives brightness. Every frame the CPU picks one of 11 levels per sprite pair and writes the three colour values into the Copper list (`paircol`). Pairs are `PULSE` apart, so they breathe out of step.

## Step 10: first light (`src/step10_first_light.s`)

Result: the fireflies fly while a 24-bit dawn rises from the bottom. Verified by Martin 2026-12-12.

- The Copper sets `COLOR00` on every line, high nibbles then low (`LOCT` in `BPLCON3`).
- The dawn is one precomputed column of 512 colours; the screen shows 256. Starting one entry further down each few frames makes it rise (`RISE`).
- Bug: a bright yellow strip on top. Above the first line set by the list, `COLOR00` still held the last colour of the previous frame (the gold at the bottom). Fix: give the top border the first line's colour (`skytop`).

## Step 11: the still lake (`src/step11_lake.s`)

Result: black hills against the dawn, mirrored in rippling water, fireflies above. Verified by Martin 2026-12-12 ("Looks cool").

- `BPL1MOD` is added to the bitplane pointer after every line: `0` = next row, `-80` = the row above. So the Copper mirrors the hills; the reflection is not stored anywhere.
- A sine wave changes which row each water line reads: the ripple, larger nearer the viewer.
- The water takes its colours from a darker copy of the dawn table, at the mirrored row.
- The CPU works after line 303 (PAL), so the water never changes while it is being drawn.

## Step 12: reflections (`src/step12_reflections.s`)

Result: each firefly has a streaked, dimmer twin in the lake. Verified by Martin 2026-12-12.

- Sprite reuse: instead of the two zeros that end a sprite, put a new pair of control words and picture, and the same sprite appears again further down. The second must start below the end of the first, so the fireflies now stay above the water.
- At the waterline the Copper loads dimmer, bluer sprite colours, which pulse with the originals.
- Reflection lines past 255 need the ninth bits in the second control word.
