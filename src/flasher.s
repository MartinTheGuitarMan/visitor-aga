; Smoke test: raster-synced colour flasher. Left mouse button exits.
; Runs under the OS, so Workbench may repaint over it; fine for a toolchain check.
        lea     $dff000,a6
.loop:  move.w  6(a6),d0            ; VHPOSR: current beam position
        move.w  d0,$180(a6)         ; COLOR00
        btst    #6,$bfe001          ; CIAA PRA: left mouse button
        bne.s   .loop
        rts
