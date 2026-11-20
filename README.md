# visitor-aga

68k assembly for an Amiga A1200 (AGA), built with vasm and run in FS-UAE on macOS.

## Layout

    ~/Amiga/
      System/       ROMs and ADFs (licensed, never commit)
      hd/           the folder FS-UAE mounts as DEV:, build output goes here
      vasm/         vasm source tree, built locally
      visitor-aga/     this repo

## Build and run

    make
    /Applications/FS-UAE.app/Contents/MacOS/fs-uae fs-uae.conf

In the emulator: boot Workbench, open DEV:, Window > Show > All Files (or use a Shell
and run `DEV:<name>`). Left mouse button exits every program.

`fs-uae.conf` has absolute paths for this machine; adjust them if you move things.

## Milestones

| # | File | What it does |
|---|------|--------------|
| 1 | src/flasher.s | Raster-synced colour flasher, toolchain smoke test |
| 2 | src/aga_gradient.s | OS takeover, 8 bitplanes, 24-bit palette, smooth vertical gradient |
| 3 | src/aga_bars.s | Copper bars in 24-bit colour, no bitplanes, per-frame CPU updates |

## Next (pick one)

1. FMODE=3 (64-bit fetch) with a proper 8-plane screen and matching DDFSTRT/DDFSTOP.
2. Sine scroller: font, blitter, cycle counting.
3. Chunky-to-planar effect (plasma or rotozoomer) on a stock A1200.

Open question: does the copper copy fit in the vblank window, or is the top of the
screen tearing? If it does, double-buffer the copper list.
