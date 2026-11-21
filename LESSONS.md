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
