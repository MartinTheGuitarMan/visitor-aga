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

`make` puts the newest step in `DEV:` and everything older in `DEV:old/`.

In the emulator: boot Workbench, open DEV:, Window > Show > All Files (or use a Shell
and run `DEV:<name>`). Left mouse button exits every program.

`fs-uae.conf` has absolute paths for this machine; adjust them if you move things.

## The course

Step by step, from a colour flicker to AGA features, written for someone new to 68k
assembly and the chipset. Each has a short note in [LESSONS.md](LESSONS.md).

| Step | File in `src/` | What it shows |
|------|----------------|---------------|
| 1 | `flasher.s`, `step1_solid_red.s` | Writing to a colour register |
| 2 | `step2_own_the_machine.s` | Switching the OS off and handing the machine back |
| 3 | `step3_copper.s` | Colour bands made by the Copper |
| 4 | `step4_moving_bands.s` | Changing the Copper list once per frame |
| 5 | `step5a`, `step5b`, `step5c` | One bitplane, three, then eight with a 24-bit palette |
| 6 | `step6_fmode3.s` | FMODE=3, the 64-bit fetch |
| 7 | `step7_sprite.s` | A sprite moving over the picture |
| 8 | `step8_mouse.s` | Steering the sprite with the mouse |
| 9 | `step9_fireflies.s` | Eight sprites swirling on sine waves |
| 10 | `step10_first_light.s` | A 24-bit dawn rising behind the fireflies |
| 11 | `step11_lake.s` | Hills mirrored in rippling water by the Copper |
| 12 | `step12_reflections.s` | Sprite reuse: the fireflies reflected in the lake |

## Demos

| File | What it does |
|------|--------------|
| `src/aga_gradient.s` | OS takeover, 8 bitplanes, 24-bit palette, smooth vertical gradient |
| `src/aga_bars.s` | Copper bars in 24-bit colour, no bitplanes, per-frame CPU updates |

Kickstart ROM and Workbench disk are not included; bring your own licensed copies.

## Licence

MIT, see [LICENSE](LICENSE).
