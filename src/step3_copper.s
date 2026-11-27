; Step 3: the Copper. The CPU sets it up once and then does nothing: a small chip, the Copper,
; changes the background colour by itself as the screen is drawn. Three bands: red, green, blue.
; Left mouse button exits and gives the machine back.

        move.l  4.w,a6                  ; a6 = ExecBase (the OS's own address book)
        lea     gfxname(pc),a1
        moveq   #0,d0
        jsr     -552(a6)                ; OpenLibrary("graphics.library"), result in d0
        move.l  d0,a5                   ; a5 = graphics library
        move.l  38(a5),d5               ; d5 = where the OS's own Copper list lives. We put it back at the end.

        lea     $dff000,a6              ; a6 = chip base, as in step 2

        move.w  $02(a6),d6              ; save which DMA channels are on
        or.w    #$8000,d6
        move.w  $1c(a6),d7              ; save which interrupts are on
        or.w    #$8000,d7

.vb:    move.l  $04(a6),d0              ; wait for beam line 256, as in step 2
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        bne.s   .vb

        move.w  #$7fff,$96(a6)          ; all DMA off
        move.w  #$7fff,$9a(a6)          ; all interrupts off
        move.w  #$7fff,$9c(a6)          ; forget pending interrupts

        lea     copper,a0
        move.l  a0,$80(a6)              ; COP1LC: tell the Copper where its list starts
        move.w  d0,$88(a6)              ; COPJMP1: any write here makes it jump to that start now
        move.w  #$8280,$96(a6)          ; DMACON: set DMAEN (master switch, $0200) + COPEN (Copper, $0080)

.wait:  btst    #6,$bfe001              ; left mouse button
        bne.s   .wait

        move.l  d5,$80(a6)              ; give the OS's Copper list back
        move.w  d0,$88(a6)
        move.w  d6,$96(a6)              ; DMA back as it was
        move.w  d7,$9a(a6)              ; interrupts back as they were
        move.l  a5,a1
        move.l  4.w,a6
        jsr     -414(a6)                ; CloseLibrary
        rts

gfxname:
        dc.b    "graphics.library",0
        even

; The Copper list. The Copper reads it from the top, once per screen, two 16-bit words at a time.
; It must live in chip RAM (the memory the custom chips can reach): that is what data_c means.
        section copperlist,data_c
copper:
        dc.w    $0180,$0f00             ; MOVE: write $0f00 (red) to the register at $dff180 (COLOR00)
        dc.w    $8001,$fffe             ; WAIT: do nothing until the beam reaches line $80 (128)
        dc.w    $0180,$00f0             ; MOVE: green
        dc.w    $a001,$fffe             ; WAIT: until line $a0 (160)
        dc.w    $0180,$000f             ; MOVE: blue
        dc.w    $ffff,$fffe             ; WAIT for a line that never comes: end of list
