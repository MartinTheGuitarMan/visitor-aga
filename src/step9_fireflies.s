; Step 9: fireflies. Eight sprites swirl in a chain over a night sky. Scene one of Dawnbringer.
; Left mouse button exits and gives the machine back.
;
; The idea: a sine table. A wave of 256 numbers, worked out in advance and stored in the program.
; Read it with a number that counts up, and the value swings smoothly from 0 to 255 and back.
; One wave for x and a faster one for y draws loops. No maths while the demo runs.

ROWB    equ     40
PLSIZE  equ     ROWB*256
FLYSIZE equ     40                      ; bytes per firefly sprite: 2 control words, 8 lines, 2 zeros

XSTEP   equ     14                      ; how far apart the fireflies are on the x wave
YSTEP   equ     22                      ; ... and on the y wave
PULSE   equ     96                      ; how far apart the pairs are in their glowing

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

        ; --- the 8 sprite pointers, one firefly each ---
        lea     sprptr,a1
        move.l  #flies,d0
        moveq   #8-1,d1
.spr:   swap    d0
        move.w  d0,2(a1)                ; SPRxPTH
        swap    d0
        move.w  d0,6(a1)                ; SPRxPTL
        addq.l  #8,a1
        add.l   #FLYSIZE,d0             ; the next firefly
        dbf     d1,.spr

        ; --- one empty bitplane: the sky is all colour 0 ---
        move.l  #plane,d0
        swap    d0
        move.w  d0,bplptr+2
        swap    d0
        move.w  d0,bplptr+6

        lea     copper,a0
        move.l  a0,$80(a6)              ; COP1LC
        move.w  d0,$88(a6)              ; COPJMP1
        move.w  #$83a0,$96(a6)          ; DMAEN + BPLEN + COPEN + SPREN

        lea     sintab(pc),a2           ; a2 = the sine table
        moveq   #0,d3                   ; d3 = time, one step per frame

.frame:
.arrive:
        move.l  $04(a6),d0              ; wait until the beam is on line 256
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        bne.s   .arrive

        addq.w  #1,d3
        move.w  d3,d4                   ; d4 = where the first firefly is on the x wave
        move.w  d3,d5
        add.w   d5,d5                   ; d5 = the y wave runs twice as fast
        lea     flies,a3
        moveq   #8-1,d2                 ; 8 fireflies

.fly:   and.w   #255,d4                 ; stay inside the table (the wave repeats every 256)
        and.w   #255,d5

        moveq   #0,d0
        move.b  (a2,d4.w),d0            ; 0..255 from the table
        add.w   #$99,d0                 ; d0 = x, centred on the screen

        moveq   #0,d1
        move.b  (a2,d5.w),d1
        lsr.w   #1,d1                   ; half as tall: 0..127
        add.w   #$68,d1                 ; d1 = y, the top line

        move.b  d1,(a3)                 ; control word 1, high byte: top line
        add.w   #8,d1
        move.b  d1,2(a3)                ; control word 2, high byte: bottom line
        move.w  d0,d1
        lsr.w   #1,d1
        move.b  d1,1(a3)                ; control word 1, low byte: x/2
        and.b   #1,d0
        move.b  d0,3(a3)                ; control word 2, low byte: odd x

        lea     FLYSIZE(a3),a3
        add.w   #XSTEP,d4               ; the next firefly trails behind
        add.w   #YSTEP,d5
        dbf     d2,.fly

        ; --- pulse: each pair's glow rises and falls on the same sine table ---
        lea     paircol,a1              ; the colour moves in the Copper list
        lea     glow(pc),a0             ; 11 brightness levels, 3 colours each
        move.w  d3,d4
        add.w   d4,d4                   ; pulse speed: one breath every 128 frames
        moveq   #3,d2                   ; 4 pairs; d2 also lifts the head of the chain
.glow:  and.w   #255,d4
        moveq   #0,d0
        move.b  (a2,d4.w),d0
        lsr.w   #5,d0                   ; 0..255 -> 0..7
        add.w   d2,d0                   ; 0..10
        mulu    #6,d0                   ; 3 words = 6 bytes per level
        move.w  0(a0,d0.w),2(a1)        ; halo
        move.w  2(a0,d0.w),6(a1)        ; glow
        move.w  4(a0,d0.w),10(a1)       ; core
        lea     12(a1),a1               ; the next pair
        add.w   #PULSE,d4
        dbf     d2,.glow

.leave:
        move.l  $04(a6),d0              ; wait until the beam has left line 256
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        beq.s   .leave

        btst    #6,$bfe001              ; left mouse button
        bne.w   .frame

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

; the sine table: one full wave, 256 values from 0 to 255
sintab:
        dc.b    128,131,134,137,140,143,146,149,152,155,158,162,165,167,170,173
        dc.b    176,179,182,185,188,190,193,196,198,201,203,206,208,211,213,215
        dc.b    218,220,222,224,226,228,230,232,234,235,237,238,240,241,243,244
        dc.b    245,246,248,249,250,250,251,252,253,253,254,254,254,255,255,255
        dc.b    255,255,255,255,254,254,254,253,253,252,251,250,250,249,248,246
        dc.b    245,244,243,241,240,238,237,235,234,232,230,228,226,224,222,220
        dc.b    218,215,213,211,208,206,203,201,198,196,193,190,188,185,182,179
        dc.b    176,173,170,167,165,162,158,155,152,149,146,143,140,137,134,131
        dc.b    128,124,121,118,115,112,109,106,103,100, 97, 93, 90, 88, 85, 82
        dc.b     79, 76, 73, 70, 67, 65, 62, 59, 57, 54, 52, 49, 47, 44, 42, 40
        dc.b     37, 35, 33, 31, 29, 27, 25, 23, 21, 20, 18, 17, 15, 14, 12, 11
        dc.b     10,  9,  7,  6,  5,  5,  4,  3,  2,  2,  1,  1,  1,  0,  0,  0
        dc.b      0,  0,  0,  0,  1,  1,  1,  2,  2,  3,  4,  5,  5,  6,  7,  9
        dc.b     10, 11, 12, 14, 15, 17, 18, 20, 21, 23, 25, 27, 29, 31, 33, 35
        dc.b     37, 40, 42, 44, 47, 49, 52, 54, 57, 59, 62, 65, 67, 70, 73, 76
        dc.b     79, 82, 85, 88, 90, 93, 97,100,103,106,109,112,115,118,121,124

; the glow, from almost out (level 0) to brightest (level 10): halo, glow, core
glow:
        dc.w    $0110,$0320,$0541
        dc.w    $0210,$0430,$0652
        dc.w    $0210,$0540,$0763
        dc.w    $0310,$0650,$0874
        dc.w    $0320,$0760,$0985
        dc.w    $0420,$0870,$0a96
        dc.w    $0430,$0970,$0ba7
        dc.w    $0530,$0a81,$0cb8
        dc.w    $0640,$0b81,$0dc9
        dc.w    $0740,$0c92,$0eea
        dc.w    $0850,$0ea3,$0ffc

gfxname:
        dc.b    "graphics.library",0
        even

        section vars,bss
gfxbase:        ds.l    1
oldview:        ds.l    1
oldcop:         ds.l    1

        section copperlist,data_c
copper:
        dc.w    $0092,$0038             ; DDFSTRT
        dc.w    $0094,$00d0             ; DDFSTOP
        dc.w    $008e,$2c81             ; DIWSTRT
        dc.w    $0090,$2cc1             ; DIWSTOP
        dc.w    $0100,$1200             ; BPLCON0: 1 bitplane, colour on, lowres
        dc.w    $0102,$0000             ; BPLCON1
        dc.w    $0104,$0024             ; BPLCON2: sprites in front
        dc.w    $0106,$0c00             ; BPLCON3
        dc.w    $010c,$0011             ; BPLCON4: sprite colours start at COLOR16
        dc.w    $01fc,$0000             ; FMODE
        dc.w    $0108,$0000             ; BPL1MOD
        dc.w    $010a,$0000             ; BPL2MOD
bplptr:
        dc.w    $00e0,0,$00e2,0
sprptr:
        dc.w    $0120,0,$0122,0
        dc.w    $0124,0,$0126,0
        dc.w    $0128,0,$012a,0
        dc.w    $012c,0,$012e,0
        dc.w    $0130,0,$0132,0
        dc.w    $0134,0,$0136,0
        dc.w    $0138,0,$013a,0
        dc.w    $013c,0,$013e,0

        ; each pair of sprites has its own 3 colours: halo, glow, core. The CPU rewrites them every frame.
paircol:
        dc.w    $01a2,$0530,$01a4,$0c92,$01a6,$0ffc   ; fireflies 0 and 1
        dc.w    $01aa,$0420,$01ac,$0a71,$01ae,$0ee9   ; 2 and 3
        dc.w    $01b2,$0310,$01b4,$0851,$01b6,$0cb6   ; 4 and 5
        dc.w    $01ba,$0210,$01bc,$0631,$01be,$0984   ; 6 and 7

        ; the sky: a little lighter for every band further down
        dc.w    $0180,$0001
        dc.w    $6001,$fffe,$0180,$0002
        dc.w    $9001,$fffe,$0180,$0003
        dc.w    $c001,$fffe,$0180,$0004
        dc.w    $e801,$fffe,$0180,$0105
        dc.w    $ffdf,$fffe             ; get past line 255
        dc.w    $1001,$fffe,$0180,$0206
        dc.w    $2001,$fffe,$0180,$0317 ; the first hint of the horizon
        dc.w    $ffff,$fffe

        section sprites,data_c
flies:
        rept    8                       ; eight identical fireflies
        dc.w    0,0                     ; control words, filled in every frame
        dc.w    %0001100000000000,%0000000000000000
        dc.w    %0010010000000000,%0001100000000000
        dc.w    %0101101000000000,%0011110000000000
        dc.w    %1011110100000000,%0111111000000000
        dc.w    %1011110100000000,%0111111000000000
        dc.w    %0101101000000000,%0011110000000000
        dc.w    %0010010000000000,%0001100000000000
        dc.w    %0001100000000000,%0000000000000000
        dc.w    0,0                     ; end of the sprite
        endr

        section planes,bss_c
plane:  ds.b    PLSIZE
