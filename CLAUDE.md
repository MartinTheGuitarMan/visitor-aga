# visitor-aga: working notes for Claude

Martin's hobby project: 68k assembly demo/intro for an Amiga A1200 (AGA), built with vasm,
run in FS-UAE on macOS (MacBook Air). Martin founded the Amiga demo group Subspace in 1996
(handle "Visitor"). Teaching
sessions: assume zero hardware and 68k knowledge (Martin, 2026-11-21); explain from the ground up
in small steps. Tone: dry, technical.

## Environment

- Project: ~/Amiga/visitor-aga. Siblings: ~/Amiga/System (ROMs/ADFs, licensed, NEVER commit),
  ~/Amiga/hd (FS-UAE mounts it as DEV:, build output lands here), ~/Amiga/vasm (source of vasm).
- Assembler: vasmm68k_mot 2.0b in /opt/homebrew/bin. Built from a GitHub mirror because the
  official download sites were down. No vlink; `-Fhunkexe` writes executables directly.
- Build: `make` (assembles every src/*.s into ../hd/<name>).
- Emulator: /Applications/FS-UAE.app/Contents/MacOS/fs-uae fs-uae.conf
  (bare A1200: 68EC020, AGA, 2 MB chip, Kickstart 3.1 A1200 ROM, Workbench 3.1 ADF in DF0).
- In the emulator: Window > Show > All Files in DEV:, or run `DEV:<name>` from a Shell.
  Left mouse button exits every program.
- zsh does not treat `#` as a comment interactively: never put trailing comments in pasted commands.

## Division of labour

You can build and read assembler errors. You cannot see the emulated screen. Anything visual
(banding, tearing, flicker, garbage) needs Martin's verdict; ask him what he sees and do not
declare it working on a clean build alone.

## Hardware facts established so far

- Takeover pattern: OpenLibrary graphics, save ActiView, LoadView(NULL), WaitTOF x2, save
  DMACONR/INTENAR (or $8000), wait vblank, kill DMA/INTENA/INTREQ ($7fff), do the work, then
  restore: gb_copinit -> COP1LC, COPJMP1, restore DMACON/INTENA, LoadView(old), WaitTOF, CloseLibrary.
- vblank wait that works on PAL and NTSC: poll $dff004 (long), mask $1ff00, compare line 256 ($10000)
  or line 8 ($00800).
- 8 bitplanes: BPLCON0 = $0210 (BPU3 is bit 4, COLOR bit 9). BPLCON3 base $0c00; bank in bits 15-13;
  $0200 sets LOCT for low nibbles. 24-bit colour = two passes, high nibbles then low.
- Chip memory via sections: `section x,bss_c` / `data_c` (all RAM is chip on the bare A1200 config,
  so check this again before adding fast RAM).
- Copper wait past line 255 needs the $ffdf,$fffe wrap marker.

## Milestones

1. src/flasher.s: raster colour flasher (toolchain smoke test). Works.
2. src/aga_gradient.s: 8 planes, 24-bit palette, smooth gradient. Works, no banding.
3. src/aga_bars.s: copper bars, per-line COLOR00 in 24-bit, CPU rewrites copper list in vblank. Works.
   Open question: top-of-screen tearing? If yes, double-buffer the copper list.

## Next (Martin picks)

1. FMODE=3 (64-bit fetch) with proper 8-plane screen and matching DDFSTRT/DDFSTOP.
2. Sine scroller (font, blitter, cycle counting).
3. Chunky-to-planar effect on a stock A1200.

## Conventions

- One file per milestone in src/, named for what it shows. Commit each working milestone.
- Short comments in the source for register meanings; no long essays.
