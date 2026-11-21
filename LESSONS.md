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
