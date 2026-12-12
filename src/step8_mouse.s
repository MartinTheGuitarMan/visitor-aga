; Step 8: you steer the sprite with the mouse, anywhere on the screen.
; Left mouse button exits and gives the machine back.
;
; The mouse does not report a position. JOY0DAT ($dff00a) holds two counters that tick as the
; mouse rolls: the low byte sideways, the high byte up and down. Each is one byte and wraps
; 255 -> 0. So once per frame: new counter minus old counter = how far it moved.

XMIN    equ     $81                     ; left edge of the screen
XMAX    equ     $81+320-16              ; right edge, minus the ball's width
YMIN    equ     $2c                     ; top line
YMAX    equ     $2c+256-16              ; bottom line, minus the ball's height

ROWB    equ     40                      ; bytes per row
PLSIZE  equ     ROWB*256                ; bytes in the plane

start:
        move.l  4.w,a6
        lea     gfxname(pc),a1
        moveq   #0,d0
        jsr     -552(a6)                ; OpenLibrary("graphics.library")
        move.l  d0,a5                   ; a5 = graphics library
        move.l  d0,gfxbase              ; keep it for the end
        move.l  34(a5),oldview         ; remember the screen the OS is showing (gb_ActiView)
        move.l  38(a5),oldcop           ; remember the OS's Copper list (gb_copinit)
        move.l  a5,a6
        suba.l  a1,a1
        jsr     -222(a6)                ; LoadView(NULL): the OS lets go of the screen
        jsr     -270(a6)                ; WaitTOF: wait a frame so it has really let go
        jsr     -270(a6)

        lea     $dff000,a6
        move.w  $02(a6),d6              ; save DMA state
        or.w    #$8000,d6
        move.w  $1c(a6),d7              ; save interrupt state
        or.w    #$8000,d7

.vb:    move.l  $04(a6),d0              ; wait for line 256
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        bne.s   .vb
        move.w  #$7fff,$96(a6)          ; all DMA off
        move.w  #$7fff,$9a(a6)          ; all interrupts off
        move.w  #$7fff,$9c(a6)

        ; --- draw: a block 160 pixels wide (20 bytes) and 128 rows tall, starting at row 64, byte 10 ---
        lea     plane,a0
        lea     64*ROWB+10(a0),a1       ; a1 = first byte of the block
        moveq   #128-1,d1               ; 128 rows (dbf counts down to -1, so we give it one less)
.row:   moveq   #20-1,d2                ; 20 bytes per row
.byte:  move.b  #$aa,(a1)+              ; 8 pixels, all bits 1
        dbf     d2,.byte
        lea     ROWB-20(a1),a1          ; skip the rest of this 40-byte row: on to the block start in the next row
        dbf     d1,.row

        ; --- the 8 sprite pointers: sprite 0 = the ball, sprites 1..7 = an empty sprite ---
        lea     sprptr,a1
        move.l  #ball,d0
        moveq   #8-1,d1
.spr:   swap    d0
        move.w  d0,2(a1)                ; SPRxPTH
        swap    d0
        move.w  d0,6(a1)                ; SPRxPTL
        addq.l  #8,a1
        move.l  #nosprite,d0            ; all the others
        dbf     d1,.spr

        ; --- tell the Copper list where the plane is ---
        move.l  a0,d0                   ; d0 = address of the plane
        swap    d0                      ; high 16 bits now in the low half
        move.w  d0,bplptr+2             ; BPL1PTH: high half of the address
        swap    d0
        move.w  d0,bplptr+6             ; BPL1PTL: low half

        lea     copper,a0
        move.l  a0,$80(a6)              ; COP1LC
        move.w  d0,$88(a6)              ; COPJMP1
        move.w  #$83a0,$96(a6)          ; DMAEN + BPLEN + COPEN + SPREN (sprite DMA, $0020)

        move.w  #$119,d3                ; d3 = x of the ball, in pixels
        move.w  #$a0,d4                 ; d4 = y of the ball, in lines
        move.w  $0a(a6),d5              ; d5 = the mouse counters as they were last frame

.frame:
.arrive:
        move.l  $04(a6),d0              ; wait until the beam is on line 256
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        bne.s   .arrive

        ; --- how far has the mouse rolled? ---
        move.w  $0a(a6),d0              ; JOY0DAT now
        move.w  d0,d1
        sub.b   d5,d1                   ; sideways: new minus old (the wrap takes care of itself)
        ext.w   d1                      ; byte -> word, keeping the sign (-3 stays -3)
        add.w   d1,d3
        move.w  d0,d1
        lsr.w   #8,d1                   ; now the up/down counters, moved down to the low byte
        move.w  d5,d2
        lsr.w   #8,d2
        sub.b   d2,d1
        ext.w   d1
        add.w   d1,d4
        move.w  d0,d5                   ; remember for next frame

        ; --- keep the ball on the screen ---
        cmp.w   #XMIN,d3
        bge.s   .x1
        move.w  #XMIN,d3
.x1:    cmp.w   #XMAX,d3
        ble.s   .x2
        move.w  #XMAX,d3
.x2:    cmp.w   #YMIN,d4
        bge.s   .y1
        move.w  #YMIN,d4
.y1:    cmp.w   #YMAX,d4
        ble.s   .y2
        move.w  #YMAX,d4
.y2:
        ; --- pack x and y into the sprite's two control words ---
        ; word 1: top line (low 8 bits) | x/2
        ; word 2: bottom line (low 8 bits) | bit 2: top line >= 256, bit 1: bottom >= 256, bit 0: odd x
        move.w  d4,d0
        lsl.w   #8,d0
        move.w  d3,d1
        lsr.w   #1,d1
        or.w    d1,d0
        move.w  d0,ball                 ; word 1

        move.w  d4,d1
        add.w   #16,d1                  ; bottom line
        move.w  d1,d0
        lsl.w   #8,d0
        btst    #8,d4
        beq.s   .t8
        bset    #2,d0
.t8:    btst    #8,d1
        beq.s   .b8
        bset    #1,d0
.b8:    btst    #0,d3
        beq.s   .odd
        bset    #0,d0
.odd:   move.w  d0,ball+2               ; word 2

.leave:
        move.l  $04(a6),d0              ; wait until the beam has left line 256
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        beq.s   .leave

        btst    #6,$bfe001              ; left mouse button
        bne.w   .frame                  ; .w: too far back for a short branch (.s)

        ; --- give the machine back ---
        move.w  #$7fff,$96(a6)
        move.w  #$7fff,$9a(a6)
        move.w  #$7fff,$9c(a6)
        move.l  oldcop,$80(a6)          ; the OS's Copper list
        move.w  d0,$88(a6)
        move.w  d6,$96(a6)
        move.w  d7,$9a(a6)
        move.l  gfxbase,a6
        move.l  oldview,a1
        jsr     -222(a6)                ; LoadView(old): the OS takes its screen back
        jsr     -270(a6)                ; WaitTOF
        move.l  a6,a1
        move.l  4.w,a6
        jsr     -414(a6)                ; CloseLibrary
        rts

gfxname:
        dc.b    "graphics.library",0
        even

        section vars,bss
gfxbase:        ds.l    1
oldview:        ds.l    1
oldcop:         ds.l    1

        section copperlist,data_c
copper:
        dc.w    $0092,$0038             ; DDFSTRT: where on the line the chips start fetching pixels
        dc.w    $0094,$00d0             ; DDFSTOP: where they stop (together: 320 pixels wide)
        dc.w    $008e,$2c81            ; DIWSTRT: top-left corner of the visible window
        dc.w    $0090,$2cc1            ; DIWSTOP: bottom-right corner
        dc.w    $0100,$1200             ; BPLCON0: 1 bitplane, colour on, lowres
        dc.w    $0102,$0000             ; BPLCON1: no horizontal scroll
        dc.w    $0104,$0024             ; BPLCON2: sprite priority, same as the tested FMODE=3 file
        dc.w    $0106,$0c00             ; BPLCON3: same
        dc.w    $010c,$0011             ; BPLCON4: sprite colours start at COLOR16
        dc.w    $01fc,$0000             ; FMODE: ordinary 16-bit fetch
        dc.w    $0108,$0000             ; BPL1MOD: no gap between rows (the rows follow each other)
        dc.w    $010a,$0000             ; BPL2MOD
bplptr:
        dc.w    $00e0,0,$00e2,0         ; BPL1PTH, BPL1PTL: where the plane starts (filled in by the CPU)
        dc.w    $0180,$0006             ; COLOR00: dark blue
        dc.w    $0182,$0ff0             ; COLOR01: yellow
        dc.w    $01a2,$0600             ; COLOR17: ball edge, dark red
        dc.w    $01a4,$0f00             ; COLOR18: ball, red
        dc.w    $01a6,$0fff             ; COLOR19: highlight, white
sprptr:
        dc.w    $0120,0,$0122,0         ; SPR0PTH, SPR0PTL (all 8 filled in by the CPU)
        dc.w    $0124,0,$0126,0
        dc.w    $0128,0,$012a,0
        dc.w    $012c,0,$012e,0
        dc.w    $0130,0,$0132,0
        dc.w    $0134,0,$0136,0
        dc.w    $0138,0,$013a,0
        dc.w    $013c,0,$013e,0
        dc.w    $ffff,$fffe             ; end of list

        section sprites,data_c
ball:   dc.w    $a080,$b001             ; control words: top line $a0, position $80, bottom line $b0
        dc.w    %0000001111000000,%0000000000000000
        dc.w    %0000111001110000,%0000000110000000
        dc.w    %0011000000001100,%0000111111110000
        dc.w    %0010010000000100,%0001111111111000
        dc.w    %0100111000000010,%0011111111111100
        dc.w    %0101111100000010,%0011111111111100
        dc.w    %1100111000000011,%0011111111111100
        dc.w    %1000010000000001,%0111111111111110
        dc.w    %1000000000000001,%0111111111111110
        dc.w    %1100000000000011,%0011111111111100
        dc.w    %0100000000000010,%0011111111111100
        dc.w    %0100000000000010,%0011111111111100
        dc.w    %0010000000000100,%0001111111111000
        dc.w    %0011000000001100,%0000111111110000
        dc.w    %0000111001110000,%0000000110000000
        dc.w    %0000001111000000,%0000000000000000
        dc.w    0,0                     ; end of the sprite
nosprite:
        dc.w    0,0

        section planes,bss_c
plane:  ds.b    PLSIZE                  ; 10240 bytes, in chip RAM, starts all zero = all colour 0
