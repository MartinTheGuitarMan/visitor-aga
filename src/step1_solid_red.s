; Step 1 exercise: same loop as flasher.s, but write a fixed colour instead of the beam position.
; Left mouse button exits. Runs under the OS, so Workbench may repaint over it.
        lea     $dff000,a6
.loop:  move.w  #$0f00,$180(a6)     ; COLOR00 = $0RGB: R=15, G=0, B=0 -> red
        btst    #6,$bfe001          ; CIAA PRA: left mouse button
        bne.s   .loop
        rts
