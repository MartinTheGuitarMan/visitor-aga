; Step 4: moving bands. Same Copper list as step 3, but once per frame the CPU changes one number
; in the list (the line of the first WAIT), so the red band grows and shrinks by itself.
; The Copper still does all the drawing. Left mouse button exits.

        move.l  4.w,a6
        lea     gfxname(pc),a1
        moveq   #0,d0
        jsr     -552(a6)                ; OpenLibrary("graphics.library")
        move.l  d0,a5
        move.l  38(a5),d5               ; d5 = the OS's Copper list, to put back at the end

        lea     $dff000,a6

        move.w  $02(a6),d6              ; save DMA state
        or.w    #$8000,d6
        move.w  $1c(a6),d7              ; save interrupt state
        or.w    #$8000,d7

.vb:    move.l  $04(a6),d0              ; wait for line 256, then switch things off (as in step 2)
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        bne.s   .vb

        move.w  #$7fff,$96(a6)
        move.w  #$7fff,$9a(a6)
        move.w  #$7fff,$9c(a6)

        lea     copper,a0
        move.l  a0,$80(a6)              ; COP1LC
        move.w  d0,$88(a6)              ; COPJMP1
        move.w  #$8280,$96(a6)          ; DMAEN + COPEN

        moveq   #$60,d3                 ; d3 = the line of the first WAIT now (96)
        moveq   #1,d4                   ; d4 = how far it moves each frame (+1 down, -1 up)

.frame:
.arrive:
        move.l  $04(a6),d0              ; wait until the beam is on line 256 (once per frame)
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        bne.s   .arrive

        add.b   d4,d3                   ; move one line
        cmp.b   #$90,d3                 ; reached the lowest allowed line? turn around
        bne.s   .notlow
        neg.b   d4
.notlow:
        cmp.b   #$30,d3                 ; reached the highest allowed line? turn around
        bne.s   .nothigh
        neg.b   d4
.nothigh:
        move.b  d3,wait1                ; write the new line into the Copper list, in memory

.leave:
        move.l  $04(a6),d0              ; wait until the beam has left line 256, or we would move many times in it
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        beq.s   .leave

        btst    #6,$bfe001              ; left mouse button
        bne.s   .frame

        move.l  d5,$80(a6)              ; give the OS's Copper list back
        move.w  d0,$88(a6)
        move.w  d6,$96(a6)
        move.w  d7,$9a(a6)
        move.l  a5,a1
        move.l  4.w,a6
        jsr     -414(a6)                ; CloseLibrary
        rts

gfxname:
        dc.b    "graphics.library",0
        even

        section copperlist,data_c
copper:
        dc.w    $0180,$0f00             ; red
wait1:  dc.w    $6001,$fffe             ; WAIT: the high byte of this word is the line; the CPU changes it
        dc.w    $0180,$00f0             ; green
        dc.w    $a001,$fffe             ; WAIT: line $a0 (160), fixed. The first WAIT must stay above it.
        dc.w    $0180,$000f             ; blue
        dc.w    $ffff,$fffe             ; end of list
