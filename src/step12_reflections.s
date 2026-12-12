; Step 12: the fireflies get reflections. Eight sprites, sixteen lights.
; Left mouse button exits and gives the machine back.
;
; All 8 sprites are already in use. But a sprite that has finished higher up the screen can be
; used again lower down: after its lines comes a new pair of control words instead of the two
; zeros. So each sprite draws a firefly in the sky, and then its reflection in the water.
; The one rule: the second picture must start below the end of the first. That is why the
; fireflies now stay above the waterline.

RISE    equ     2                       ; dawn moves one line every 2^RISE frames
HOR     equ     168                     ; the waterline: screen lines 0..167 sky, 168..255 water
ENTRY   equ     24                      ; bytes per screen line in the Copper list

ROWB    equ     40
PLSIZE  equ     ROWB*256
FLYSIZE equ     76                      ; bytes per sprite: firefly (2 + 8 lines), reflection (2 + 8), 2 zeros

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

        ; --- draw the hills: for every column x, set the pixels from its top down to the water ---
        lea     hills,a0
        moveq   #0,d0                   ; d0 = x
.hx:    moveq   #0,d1
        move.b  (a0)+,d1                ; height of this column
        move.w  #HOR,d2
        sub.w   d1,d2                   ; d2 = top row of the hill here
        move.w  d2,d4
        mulu    #ROWB,d4
        move.w  d0,d5
        lsr.w   #3,d5                   ; 8 pixels per byte
        add.w   d5,d4
        lea     plane,a1
        adda.w  d4,a1                   ; the byte holding pixel (x, top)
        move.w  d0,d5
        not.w   d5                      ; bit 7 is the leftmost pixel; bset uses the low 3 bits
        subq.w  #1,d1
.hy:    bset    d5,(a1)
        lea     ROWB(a1),a1
        dbf     d1,.hy
        addq.w  #1,d0
        cmp.w   #320,d0
        bne.s   .hx

        ; --- a table with the address of each screen line's part of the Copper list ---
        lea     lines,a0
        lea     sky,a1
        moveq   #0,d0
.ln:    move.l  a1,(a0)+
        lea     ENTRY(a1),a1
        cmp.w   #211,d0                 ; after screen line 211 (beam line 255) sits the extra wait
        bne.s   .ln2
        addq.l  #4,a1
.ln2:   cmp.w   #HOR-1,d0               ; after the last sky line sit the 12 colour moves
        bne.s   .ln3
        lea     48(a1),a1
.ln3:   addq.w  #1,d0
        cmp.w   #256,d0
        bne.s   .ln

        ; --- the bitplane pointer ---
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
        move.l  $04(a6),d0              ; wait for line 303, below the picture (PAL only): changing
        and.l   #$1ff00,d0              ; the water while it is being drawn would make it jump
        cmp.l   #$12f00,d0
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
        add.w   #$40,d1                 ; d1 = y, the top line: always above the water
        movea.w d0,a4                   ; keep x and y for the reflection
        movea.w d1,a1

        move.b  d1,(a3)                 ; control word 1, high byte: top line
        add.w   #8,d1
        move.b  d1,2(a3)                ; control word 2, high byte: bottom line
        move.w  d0,d1
        lsr.w   #1,d1
        move.b  d1,1(a3)                ; control word 1, low byte: x/2
        and.b   #1,d0
        move.b  d0,3(a3)                ; control word 2, low byte: odd x

        ; --- the reflection: further down the higher the firefly is, at half the distance ---
        move.w  a1,d0
        neg.w   d0
        add.w   #204,d0                 ; how high above the water (the waterline is beam line 212)
        lsr.w   #1,d0
        add.w   #214,d0                 ; d0 = top line of the reflection, 214..284
        move.b  d0,36(a3)
        move.w  d0,d1
        addq.w  #8,d1
        move.b  d1,38(a3)
        lsr.w   #8,d0                   ; lines past 255 need a ninth bit (as in step 8)
        lsl.w   #2,d0                   ; bit 2: top line >= 256
        lsr.w   #8,d1
        add.w   d1,d1                   ; bit 1: bottom line >= 256
        or.w    d1,d0
        move.w  d3,d1                   ; shimmer: the reflection sways a few pixels
        lsl.w   #2,d1
        add.w   d5,d1
        and.w   #255,d1
        move.b  (a2,d1.w),d1
        lsr.w   #5,d1                   ; 0..7
        add.w   a4,d1
        subq.w  #4,d1                   ; x, -4..+3
        btst    #0,d1
        beq.s   .even
        bset    #0,d0
.even:  move.b  d0,39(a3)
        lsr.w   #1,d1
        move.b  d1,37(a3)

        lea     FLYSIZE(a3),a3
        add.w   #XSTEP,d4               ; the next firefly trails behind
        add.w   #YSTEP,d5
        dbf     d2,.fly

        ; --- pulse: each pair's glow rises and falls on the same sine table ---
        lea     paircol,a1              ; the colour moves in the Copper list
        lea     glow(pc),a0             ; 11 brightness levels, 3 colours each
        move.w  d3,d4
        add.w   d4,d4                   ; pulse speed: one breath every 128 frames
        lea     refcol,a4               ; the reflections' colour moves, at the waterline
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
        move.w  66(a0,d0.w),2(a4)       ; the same level, from the water table that follows
        move.w  68(a0,d0.w),6(a4)
        move.w  70(a0,d0.w),10(a4)
        lea     12(a1),a1               ; the next pair
        lea     12(a4),a4
        add.w   #PULSE,d4
        dbf     d2,.glow

        ; --- the sky: lines 0..167 take their colour from the dawn ---
        move.w  d3,d5
        lsr.w   #RISE,d5                ; d5 = how far the dawn has risen
        cmp.w   #256,d5
        bls.s   .risen
        move.w  #256,d5
.risen: lea     dawn,a0
        move.w  d5,d0
        move.w  (a0,d0.w*4),skytop+6    ; border above the picture: colour of the first line
        move.w  2(a0,d0.w*4),skytop+14
        lea     lines,a3
        moveq   #0,d1                   ; d1 = screen line
.sky:   move.l  (a3)+,a1
        move.w  d1,d0
        lsr.w   #1,d0
        add.w   d1,d0
        add.w   d5,d0                   ; colour number = risen + line * 1.5
        move.w  (a0,d0.w*4),10(a1)      ; high nibbles
        move.w  2(a0,d0.w*4),18(a1)     ; low nibbles
        addq.w  #1,d1
        cmp.w   #HOR,d1
        bne.s   .sky

        ; --- the water: lines 168..255 each show a row from above the waterline ---
        lea     water,a0                ; the same dawn, darker
        lea     lines+(HOR-1)*4,a3
        move.w  #HOR-1,d4               ; d4 = the row the previous line showed
        moveq   #0,d1                   ; d1 = how far below the waterline
.wat:   move.w  d1,d0
        mulu    #11,d0                  ; 11 = how close together the ripples are
        move.w  d3,d2
        add.w   d2,d2                   ; 2 = how fast they move
        sub.w   d2,d0
        and.w   #255,d0
        moveq   #0,d2
        move.b  (a2,d0.w),d2
        sub.w   #128,d2                 ; -128..127
        muls    d1,d2                   ; bigger ripples nearer to us
        asr.l   #8,d2
        asr.l   #2,d2                   ; 10 = calmer with a higher number (#3 here), wilder with #1
        move.w  #HOR-1,d0
        sub.w   d1,d0                   ; the true mirror row
        add.w   d2,d0                   ; plus the ripple
        bpl.s   .r1
        moveq   #0,d0
.r1:    cmp.w   #HOR-1,d0
        ble.s   .r2
        move.w  #HOR-1,d0
.r2:    move.w  d0,d2
        sub.w   d4,d2
        subq.w  #1,d2
        muls    #ROWB,d2                ; (this row - previous row - 1) * 40
        move.l  (a3)+,a1
        move.w  d2,22(a1)               ; BPL1MOD at the end of the line above
        move.w  d0,d4
        move.w  d0,d2
        lsr.w   #1,d2
        add.w   d2,d0
        add.w   d5,d0                   ; the colour of the sky in the mirrored row
        move.l  (a3),a1
        move.w  (a0,d0.w*4),10(a1)
        move.w  2(a0,d0.w*4),18(a1)
        addq.w  #1,d1
        cmp.w   #256-HOR,d1
        bne.s   .wat

.leave:
        move.l  $04(a6),d0              ; wait until the beam has left line 303
        and.l   #$1ff00,d0
        cmp.l   #$12f00,d0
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
; the same 11 levels as seen in the water: dimmer and bluer
        dc.w    $0002,$0112,$0222
        dc.w    $0102,$0212,$0333
        dc.w    $0102,$0222,$0334
        dc.w    $0102,$0332,$0444
        dc.w    $0112,$0332,$0445
        dc.w    $0212,$0442,$0556
        dc.w    $0212,$0442,$0666
        dc.w    $0212,$0542,$0667
        dc.w    $0322,$0642,$0778
        dc.w    $0322,$0653,$0789
        dc.w    $0432,$0764,$089a

; the dawn: 512 colours from deep night to gold, each as (high nibbles, low nibbles)
dawn:
        dc.w    $0000,$000e, $0000,$000e, $0000,$000e, $0000,$000e
        dc.w    $0000,$000f, $0000,$000f, $0000,$000f, $0000,$000f
        dc.w    $0000,$000f, $0000,$000f, $0001,$0000, $0001,$0000
        dc.w    $0001,$0000, $0001,$0000, $0001,$0000, $0001,$0000
        dc.w    $0001,$0001, $0001,$0001, $0001,$0001, $0001,$0001
        dc.w    $0001,$0001, $0001,$0001, $0001,$0002, $0001,$0002
        dc.w    $0001,$0002, $0001,$0002, $0001,$0012, $0001,$0012
        dc.w    $0001,$0012, $0001,$0013, $0001,$0013, $0001,$0013
        dc.w    $0001,$0013, $0001,$0013, $0001,$0013, $0001,$0014
        dc.w    $0001,$0014, $0001,$0014, $0001,$0014, $0001,$0014
        dc.w    $0001,$0014, $0001,$0015, $0001,$0015, $0001,$0015
        dc.w    $0001,$0015, $0001,$0015, $0001,$0015, $0001,$0016
        dc.w    $0001,$0016, $0001,$0016, $0001,$0016, $0001,$0016
        dc.w    $0001,$0016, $0001,$0016, $0001,$0017, $0001,$0017
        dc.w    $0001,$0017, $0001,$0017, $0001,$0017, $0001,$0017
        dc.w    $0001,$0018, $0001,$0018, $0001,$0018, $0001,$0018
        dc.w    $0001,$0018, $0001,$0018, $0001,$0019, $0001,$0019
        dc.w    $0001,$0019, $0001,$0019, $0001,$0019, $0001,$0019
        dc.w    $0001,$001a, $0001,$001a, $0001,$001a, $0001,$002a
        dc.w    $0001,$002a, $0001,$002a, $0001,$002a, $0001,$002b
        dc.w    $0001,$002b, $0001,$002b, $0001,$002b, $0001,$002b
        dc.w    $0001,$002b, $0001,$002c, $0001,$002c, $0001,$002c
        dc.w    $0001,$002c, $0001,$002c, $0001,$002c, $0001,$002d
        dc.w    $0001,$002d, $0001,$002d, $0001,$002d, $0001,$002d
        dc.w    $0001,$002d, $0001,$002e, $0001,$002e, $0001,$002e
        dc.w    $0001,$002e, $0001,$002e, $0001,$002f, $0001,$002f
        dc.w    $0001,$002f, $0001,$002f, $0002,$0020, $0002,$0020
        dc.w    $0002,$0020, $0002,$0021, $0002,$0021, $0002,$0021
        dc.w    $0002,$0021, $0002,$0132, $0002,$0132, $0002,$0132
        dc.w    $0002,$0132, $0002,$0133, $0002,$0133, $0002,$0133
        dc.w    $0002,$0134, $0002,$0134, $0002,$0134, $0002,$0134
        dc.w    $0002,$0135, $0002,$0135, $0002,$0135, $0002,$0136
        dc.w    $0002,$0136, $0002,$0136, $0002,$0136, $0002,$0137
        dc.w    $0002,$0137, $0002,$0137, $0002,$0138, $0002,$0138
        dc.w    $0002,$0138, $0002,$0138, $0002,$0249, $0002,$0249
        dc.w    $0002,$0249, $0002,$0249, $0002,$024a, $0002,$024a
        dc.w    $0002,$024a, $0002,$024b, $0002,$024b, $0002,$024b
        dc.w    $0002,$024b, $0002,$024c, $0002,$024c, $0002,$024c
        dc.w    $0002,$024d, $0002,$024d, $0002,$024d, $0002,$024d
        dc.w    $0002,$024e, $0002,$024e, $0002,$024e, $0002,$024f
        dc.w    $0002,$024f, $0002,$024f, $0002,$024f, $0003,$0350
        dc.w    $0003,$0350, $0003,$0350, $0003,$0350, $0003,$0351
        dc.w    $0003,$0351, $0003,$0351, $0003,$0352, $0003,$0352
        dc.w    $0003,$0352, $0003,$0352, $0003,$0353, $0003,$0353
        dc.w    $0003,$0353, $0003,$0354, $0003,$0354, $0003,$0354
        dc.w    $0003,$0354, $0003,$0355, $0003,$0355, $0003,$0355
        dc.w    $0003,$0356, $0003,$0356, $0003,$0356, $0003,$0356
        dc.w    $0003,$0467, $0003,$0467, $0003,$0467, $0003,$0467
        dc.w    $0003,$0468, $0003,$0468, $0003,$0468, $0003,$0469
        dc.w    $0003,$0469, $0003,$0469, $0003,$0469, $0003,$046a
        dc.w    $0003,$046a, $0003,$046a, $0003,$056b, $0003,$056c
        dc.w    $0003,$057c, $0003,$067c, $0003,$067d, $0003,$067e
        dc.w    $0003,$077e, $0003,$077e, $0003,$087f, $0004,$0880
        dc.w    $0004,$0880, $0004,$0980, $0004,$0981, $0004,$0982
        dc.w    $0004,$0a82, $0004,$0a82, $0004,$0a93, $0004,$0b94
        dc.w    $0004,$0b94, $0004,$0c94, $0004,$0c95, $0004,$0c96
        dc.w    $0004,$0d96, $0004,$0da6, $0004,$0da7, $0004,$0ea8
        dc.w    $0004,$0ea8, $0004,$0ea8, $0004,$0fa9, $0004,$0faa
        dc.w    $0004,$0fba, $0104,$00ba, $0104,$00bb, $0104,$00bc
        dc.w    $0104,$01bc, $0104,$01bc, $0104,$02bd, $0104,$02ce
        dc.w    $0104,$02ce, $0104,$03ce, $0104,$03cf, $0105,$03c0
        dc.w    $0105,$04c0, $0105,$04c0, $0105,$04d1, $0105,$05d2
        dc.w    $0105,$05d2, $0105,$06d2, $0105,$06d3, $0105,$06d4
        dc.w    $0105,$07d4, $0105,$07e4, $0105,$07e5, $0105,$08e6
        dc.w    $0105,$08e6, $0105,$09e6, $0105,$09e7, $0105,$0af7
        dc.w    $0105,$0af7, $0105,$0bf8, $0105,$0cf8, $0105,$0cf8
        dc.w    $0115,$0d09, $0115,$0d09, $0115,$0e09, $0115,$0f0a
        dc.w    $0115,$0f0a, $0215,$000a, $0215,$001b, $0215,$011b
        dc.w    $0215,$021c, $0215,$021c, $0215,$031c, $0215,$032d
        dc.w    $0215,$042d, $0215,$042d, $0215,$052e, $0215,$062e
        dc.w    $0215,$062e, $0215,$073f, $0215,$073f, $0215,$083f
        dc.w    $0216,$0930, $0216,$0930, $0216,$0a40, $0216,$0a41
        dc.w    $0216,$0b41, $0216,$0c41, $0216,$0c42, $0216,$0d52
        dc.w    $0216,$0d52, $0216,$0e53, $0216,$0f53, $0216,$0f53
        dc.w    $0316,$0064, $0316,$0064, $0316,$0164, $0316,$0265
        dc.w    $0316,$0265, $0316,$0365, $0316,$0376, $0316,$0476
        dc.w    $0316,$0476, $0316,$0577, $0316,$0677, $0316,$0688
        dc.w    $0316,$0788, $0316,$0788, $0316,$0889, $0316,$0989
        dc.w    $0316,$0989, $0316,$0a9a, $0316,$0a9a, $0316,$0b9a
        dc.w    $0316,$0c9b, $0316,$0c9b, $0316,$0dab, $0316,$0dac
        dc.w    $0316,$0eac, $0316,$0fac, $0416,$01bc, $0416,$02bc
        dc.w    $0416,$03cc, $0416,$05cc, $0416,$06cc, $0416,$07dc
        dc.w    $0416,$09dc, $0416,$0adc, $0416,$0bec, $0416,$0dec
        dc.w    $0416,$0efc, $0416,$0ffc, $0516,$01fc, $0526,$020c
        dc.w    $0526,$040c, $0526,$050c, $0526,$061c, $0526,$081c
        dc.w    $0526,$092c, $0526,$0a2c, $0526,$0c3c, $0526,$0e3c
        dc.w    $0626,$004c, $0626,$035d, $0626,$067d, $0626,$0a9e
        dc.w    $0626,$0fbf, $0727,$04d0, $0737,$0901, $0737,$0d11
        dc.w    $0737,$0f22, $0837,$0021, $0737,$0e11, $0737,$0c00
        dc.w    $0726,$0aef, $0726,$08ce, $0726,$06bd, $0726,$06ad
        dc.w    $0726,$05ac, $0726,$06ac, $0726,$07ac, $0726,$08ac
        dc.w    $0726,$09bc, $0726,$0bbc, $0726,$0cbc, $0726,$0dcc
        dc.w    $0726,$0fcc, $0826,$00dc, $0826,$01dc, $0826,$03dc
        dc.w    $0826,$04ec, $0826,$05ec, $0826,$07ec, $0826,$08fc
        dc.w    $0826,$09fc, $0836,$0b0c, $0836,$0c0c, $0836,$0e1b
        dc.w    $0936,$002b, $0936,$013a, $0936,$0339, $0936,$0548
        dc.w    $0936,$0758, $0936,$0867, $0936,$0a76, $0936,$0c86
        dc.w    $0936,$0e85, $0a36,$0094, $0a36,$02a3, $0a36,$04c3
        dc.w    $0a36,$08d3, $0a46,$0d03, $0b46,$0343, $0b46,$0b84
        dc.w    $0c46,$03c5, $0c46,$0af5, $0c56,$0d15, $0c56,$0d14
        dc.w    $0c46,$0af2, $0c46,$06d0, $0c45,$01ad, $0b45,$0e8c
        dc.w    $0b45,$0d8a, $0b45,$0d79, $0b45,$0e88, $0b45,$0f87
        dc.w    $0c45,$0196, $0c45,$03a6, $0c45,$04b5, $0c45,$06c4
        dc.w    $0c45,$08d4, $0c45,$0ad3, $0c45,$0be2, $0c45,$0df1
        dc.w    $0c55,$0f01, $0d55,$0110, $0d54,$022f, $0d54,$042e
        dc.w    $0d54,$063e, $0d54,$084d, $0d54,$095c, $0d54,$0b6c
        dc.w    $0d54,$0d7b, $0d54,$0f8a, $0e54,$019a, $0e54,$04a9
        dc.w    $0e54,$0ad9, $0f64,$012b, $0f64,$0b9d, $0f64,$0ffe
        dc.w    $0f74,$0f2f, $0f74,$0f2e, $0f64,$0efb, $0f64,$05b8
        dc.w    $0e64,$0f96, $0e64,$0c85, $0e64,$0b94, $0e64,$0ba4
        dc.w    $0e64,$0cb3, $0e64,$0cd3, $0e64,$0de3, $0e64,$0ef2
        dc.w    $0e74,$0e12, $0e74,$0f22, $0f74,$0041, $0f74,$0051
        dc.w    $0f74,$0170, $0f74,$0280, $0f74,$0290, $0f73,$03bf
        dc.w    $0f73,$04df, $0f73,$06ff, $0f83,$092f, $0f84,$0f60
        dc.w    $0f84,$0fb2, $0f94,$0f03, $0f94,$0f33, $0f94,$0f32
        dc.w    $0f94,$0f10, $0f83,$0fee, $0f83,$0edc, $0f83,$0cdb
        dc.w    $0f83,$0cea, $0f83,$0cfa, $0f93,$0c0a, $0f93,$0d29
        dc.w    $0f93,$0e39, $0f93,$0e58, $0f93,$0f68, $0f93,$0f8a
        dc.w    $0f93,$0fac, $0f93,$0fbe, $0f94,$0fd0, $0f94,$0ff2
        dc.w    $0fa4,$0f14, $0fa4,$0f26, $0fa4,$0f48, $0fa4,$0f6a
        dc.w    $0fa4,$0f8c, $0fa4,$0f9f, $0fa5,$0fb1, $0fa5,$0fe3
        dc.w    $0fb5,$0f26, $0fb5,$0f8a, $0fb5,$0fcd, $0fb5,$0fce
        dc.w    $0fb5,$0f9f, $0fb5,$0f8f, $0fb6,$0f91, $0fb6,$0fb3
        dc.w    $0fb6,$0fd5, $0fb6,$0fe7, $0fc6,$0f09, $0fc6,$0f2b
        dc.w    $0fc6,$0f4d, $0fc6,$0f5f, $0fc7,$0f71, $0fc7,$0f93
        dc.w    $0fc7,$0fb5, $0fc7,$0fc8, $0fc7,$0fea, $0fd7,$0f0c
        dc.w    $0fd7,$0f2e, $0fd8,$0f30, $0fd8,$0f52, $0fd8,$0f74
        dc.w    $0fd8,$0f96, $0fd8,$0fa8, $0fd8,$0fca, $0fd8,$0fec
; the water: the dawn again, darker and a little bluer
water:
        dc.w    $0000, $000d, $0000, $000d, $0000, $000d, $0000, $000d
        dc.w    $0000, $000e, $0000, $000e, $0000, $000e, $0000, $000e
        dc.w    $0000, $000e, $0000, $000e, $0000, $000f, $0000, $000f
        dc.w    $0000, $000f, $0000, $000f, $0000, $000f, $0000, $000f
        dc.w    $0000, $000f, $0000, $000f, $0000, $000f, $0000, $000f
        dc.w    $0000, $000f, $0000, $000f, $0001, $0000, $0001, $0000
        dc.w    $0001, $0000, $0001, $0000, $0001, $0000, $0001, $0000
        dc.w    $0001, $0000, $0001, $0001, $0001, $0001, $0001, $0001
        dc.w    $0001, $0001, $0001, $0001, $0001, $0001, $0001, $0002
        dc.w    $0001, $0002, $0001, $0002, $0001, $0002, $0001, $0002
        dc.w    $0001, $0002, $0001, $0002, $0001, $0002, $0001, $0002
        dc.w    $0001, $0002, $0001, $0002, $0001, $0002, $0001, $0003
        dc.w    $0001, $0003, $0001, $0003, $0001, $0003, $0001, $0003
        dc.w    $0001, $0003, $0001, $0003, $0001, $0004, $0001, $0004
        dc.w    $0001, $0004, $0001, $0004, $0001, $0004, $0001, $0004
        dc.w    $0001, $0004, $0001, $0004, $0001, $0004, $0001, $0004
        dc.w    $0001, $0004, $0001, $0004, $0001, $0005, $0001, $0005
        dc.w    $0001, $0005, $0001, $0005, $0001, $0005, $0001, $0005
        dc.w    $0001, $0006, $0001, $0006, $0001, $0006, $0001, $0016
        dc.w    $0001, $0016, $0001, $0016, $0001, $0016, $0001, $0016
        dc.w    $0001, $0016, $0001, $0016, $0001, $0016, $0001, $0016
        dc.w    $0001, $0016, $0001, $0017, $0001, $0017, $0001, $0017
        dc.w    $0001, $0017, $0001, $0017, $0001, $0017, $0001, $0018
        dc.w    $0001, $0018, $0001, $0018, $0001, $0018, $0001, $0018
        dc.w    $0001, $0018, $0001, $0019, $0001, $0019, $0001, $0019
        dc.w    $0001, $0019, $0001, $0019, $0001, $0019, $0001, $0019
        dc.w    $0001, $0019, $0001, $0019, $0001, $001a, $0001, $001a
        dc.w    $0001, $001a, $0001, $001b, $0001, $001b, $0001, $001b
        dc.w    $0001, $001b, $0001, $001b, $0001, $001b, $0001, $001b
        dc.w    $0001, $001b, $0001, $001c, $0001, $001c, $0001, $001c
        dc.w    $0001, $001d, $0001, $001d, $0001, $001d, $0001, $001d
        dc.w    $0001, $001d, $0001, $001d, $0001, $001d, $0001, $001e
        dc.w    $0001, $001e, $0001, $001e, $0001, $001e, $0001, $001f
        dc.w    $0001, $001f, $0001, $001f, $0002, $0010, $0002, $0010
        dc.w    $0002, $0010, $0002, $0010, $0002, $0120, $0002, $0120
        dc.w    $0002, $0120, $0002, $0120, $0002, $0121, $0002, $0121
        dc.w    $0002, $0121, $0002, $0122, $0002, $0122, $0002, $0122
        dc.w    $0002, $0122, $0002, $0122, $0002, $0122, $0002, $0122
        dc.w    $0002, $0123, $0002, $0123, $0002, $0123, $0002, $0123
        dc.w    $0002, $0124, $0002, $0124, $0002, $0124, $0002, $0124
        dc.w    $0002, $0124, $0002, $0124, $0002, $0124, $0002, $0125
        dc.w    $0002, $0125, $0002, $0125, $0002, $0125, $0002, $0126
        dc.w    $0002, $0126, $0002, $0126, $0002, $0127, $0002, $0127
        dc.w    $0002, $0127, $0002, $0127, $0002, $0127, $0002, $0127
        dc.w    $0002, $0127, $0002, $0128, $0002, $0128, $0002, $0128
        dc.w    $0002, $0128, $0002, $0129, $0002, $0129, $0002, $0129
        dc.w    $0002, $0129, $0002, $0129, $0002, $0129, $0002, $0129
        dc.w    $0002, $023a, $0002, $023a, $0002, $023a, $0002, $023a
        dc.w    $0002, $023b, $0002, $023b, $0002, $023b, $0002, $023b
        dc.w    $0002, $023b, $0002, $023b, $0002, $023b, $0002, $023c
        dc.w    $0002, $023c, $0002, $023c, $0002, $023d, $0002, $023e
        dc.w    $0002, $023e, $0002, $033e, $0002, $033e, $0002, $033f
        dc.w    $0002, $033f, $0002, $033f, $0003, $0430, $0003, $0440
        dc.w    $0003, $0440, $0003, $0440, $0003, $0441, $0003, $0442
        dc.w    $0003, $0542, $0003, $0542, $0003, $0542, $0003, $0543
        dc.w    $0003, $0543, $0003, $0643, $0003, $0644, $0003, $0645
        dc.w    $0003, $0645, $0003, $0655, $0003, $0655, $0003, $0756
        dc.w    $0003, $0756, $0003, $0756, $0003, $0757, $0003, $0757
        dc.w    $0003, $0767, $0003, $0867, $0003, $0868, $0003, $0869
        dc.w    $0003, $0869, $0003, $0869, $0003, $0969, $0003, $096a
        dc.w    $0003, $096a, $0003, $096a, $0003, $096b, $0003, $096c
        dc.w    $0003, $0a6c, $0003, $0a6c, $0003, $0a7c, $0003, $0a7d
        dc.w    $0003, $0a7d, $0003, $0b7d, $0003, $0b7e, $0003, $0b7e
        dc.w    $0003, $0b7e, $0003, $0b7e, $0003, $0b7f, $0004, $0c70
        dc.w    $0004, $0c70, $0004, $0c70, $0004, $0c70, $0004, $0d80
        dc.w    $0004, $0d80, $0004, $0d81, $0004, $0e81, $0004, $0e81
        dc.w    $0004, $0e82, $0004, $0e82, $0004, $0f82, $0004, $0f82
        dc.w    $0004, $0f82, $0104, $0082, $0104, $0093, $0104, $0093
        dc.w    $0104, $0194, $0104, $0194, $0104, $0194, $0104, $0195
        dc.w    $0104, $0295, $0104, $0295, $0104, $0295, $0104, $0395
        dc.w    $0104, $0395, $0104, $03a6, $0104, $03a6, $0104, $04a6
        dc.w    $0104, $04a7, $0104, $04a7, $0104, $05b7, $0104, $05b7
        dc.w    $0104, $05b7, $0104, $06b7, $0104, $06b8, $0104, $06b8
        dc.w    $0104, $06b8, $0104, $07b9, $0104, $07b9, $0104, $07b9
        dc.w    $0104, $08ca, $0104, $08ca, $0104, $08ca, $0104, $09ca
        dc.w    $0104, $09ca, $0104, $09ca, $0104, $09cb, $0104, $0acb
        dc.w    $0104, $0acb, $0104, $0acc, $0104, $0bcc, $0104, $0bdc
        dc.w    $0104, $0bdc, $0104, $0bdc, $0104, $0cdd, $0104, $0cdd
        dc.w    $0104, $0cdd, $0104, $0dde, $0104, $0dde, $0104, $0dde
        dc.w    $0104, $0ede, $0104, $0ede, $0104, $0eee, $0104, $0eef
        dc.w    $0104, $0fef, $0104, $0fef, $0204, $00ef, $0204, $01ef
        dc.w    $0204, $01ff, $0204, $02ff, $0204, $03ff, $0204, $03ff
        dc.w    $0204, $04ff, $0204, $05ff, $0214, $050f, $0214, $060f
        dc.w    $0214, $071f, $0214, $071f, $0214, $081f, $0214, $091f
        dc.w    $0214, $0a1f, $0214, $0a1f, $0214, $0b2f, $0214, $0c2f
        dc.w    $0214, $0c2f, $0214, $0d2f, $0214, $0e3f, $0214, $0f3f
        dc.w    $0314, $003f, $0315, $0140, $0315, $0350, $0315, $0561
        dc.w    $0315, $0771, $0315, $0a82, $0315, $0ca3, $0315, $0ea3
        dc.w    $0315, $0fb3, $0415, $00b3, $0315, $0fa3, $0315, $0ea2
        dc.w    $0315, $0d91, $0315, $0c81, $0315, $0b70, $0315, $0b70
        dc.w    $0314, $0a7f, $0314, $0b7f, $0314, $0b7f, $0314, $0c7f
        dc.w    $0314, $0c7f, $0314, $0d7f, $0314, $0e7f, $0314, $0e8f
        dc.w    $0314, $0f8f, $0414, $008f, $0414, $008f, $0414, $018f
        dc.w    $0414, $029f, $0414, $029f, $0414, $039f, $0414, $049f
        dc.w    $0414, $049f, $0414, $05af, $0414, $06af, $0414, $07ae
        dc.w    $0414, $08be, $0414, $08ce, $0414, $09cd, $0414, $0acc
        dc.w    $0414, $0bdc, $0414, $0cdc, $0414, $0deb, $0414, $0eeb
        dc.w    $0414, $0fea, $0514, $00fa, $0514, $01f9, $0524, $0219
        dc.w    $0524, $0419, $0524, $0639, $0524, $0959, $0524, $0d7a
        dc.w    $0624, $019a, $0624, $05ba, $0624, $06ca, $0624, $06ca
        dc.w    $0624, $05b8, $0624, $03a7, $0624, $0085, $0524, $0f74
        dc.w    $0524, $0e72, $0524, $0e72, $0524, $0f71, $0524, $0f70
        dc.w    $0624, $0080, $0624, $0180, $0623, $029f, $0623, $039e
        dc.w    $0623, $04ae, $0623, $05ae, $0623, $05ad, $0623, $06bc
        dc.w    $0623, $07cc, $0623, $08cc, $0623, $09db, $0623, $0ada
        dc.w    $0623, $0bda, $0623, $0ce9, $0623, $0ce9, $0623, $0df9
        dc.w    $0623, $0ef8, $0633, $0f07, $0733, $0007, $0733, $0217
        dc.w    $0733, $0537, $0733, $0858, $0733, $0d99, $0733, $0fda
        dc.w    $0733, $0feb, $0733, $0fea, $0733, $0fd8, $0733, $0aa6
        dc.w    $0733, $0795, $0733, $0694, $0733, $0593, $0733, $05a3
        dc.w    $0733, $06a2, $0733, $06b2, $0733, $06c2, $0733, $07d2
        dc.w    $0733, $07e2, $0733, $07e2, $0733, $08f1, $0743, $0801
        dc.w    $0743, $0810, $0743, $0920, $0743, $0920, $0743, $0930
        dc.w    $0743, $0a40, $0743, $0b50, $0743, $0c70, $0743, $0f90
        dc.w    $0743, $0fc2, $0743, $0ff2, $0753, $0f02, $0753, $0f02
        dc.w    $0743, $0ff0, $0742, $0fef, $0742, $0fde, $0742, $0edd
        dc.w    $0742, $0eec, $0742, $0eec, $0742, $0efc, $0752, $0e0b
        dc.w    $0752, $0f0b, $0752, $0f1b, $0752, $0f2b, $0752, $0f3c
        dc.w    $0752, $0f4e, $0752, $0f5f, $0753, $0f60, $0753, $0f72
        dc.w    $0753, $0f83, $0753, $0f95, $0753, $0fa6, $0753, $0fb7
        dc.w    $0753, $0fc9, $0753, $0fcb, $0753, $0fec, $0753, $0ffe
        dc.w    $0764, $0f10, $0764, $0f52, $0764, $0f75, $0764, $0f75
        dc.w    $0764, $0f56, $0764, $0f56, $0764, $0f57, $0764, $0f69
        dc.w    $0764, $0f7a, $0764, $0f8c, $0764, $0f9d, $0764, $0fae
        dc.w    $0765, $0fb0, $0765, $0fc1, $0765, $0fd3, $0765, $0fe4
        dc.w    $0765, $0ff5, $0775, $0f08, $0775, $0f19, $0775, $0f2a
        dc.w    $0775, $0f3c, $0775, $0f4d, $0775, $0f5f, $0776, $0f60
        dc.w    $0776, $0f71, $0776, $0f73, $0776, $0f94, $0776, $0fa6

; the skyline: the height of the hills in each of the 320 columns
hills:
        dc.b    36,37,37,37,38,38,38,38,38,38,38,38,38,38,38,37
        dc.b    37,36,36,35,35,34,33,33,32,31,31,30,29,29,28,28
        dc.b    28,27,27,27,27,26,26,27,27,27,27,27,28,28,28,29
        dc.b    29,29,30,30,30,30,31,31,31,31,31,31,31,31,31,31
        dc.b    31,31,31,30,30,30,30,30,29,29,29,29,29,29,29,29
        dc.b    29,30,30,30,31,31,31,32,32,33,33,34,34,35,35,36
        dc.b    36,37,37,37,37,37,37,37,37,37,37,36,36,35,35,34
        dc.b    33,33,32,31,30,30,29,28,27,27,26,25,25,24,23,23
        dc.b    22,22,21,21,21,20,20,20,20,19,19,19,19,18,18,18
        dc.b    17,17,17,16,16,15,14,14,13,13,12,11,10,10, 9, 8
        dc.b     8, 7, 6, 6, 5, 5, 4, 4, 4, 3, 3, 3, 3, 3, 3, 3
        dc.b     3, 3, 3, 3, 4, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6
        dc.b     6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6
        dc.b     6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 8, 8, 8, 9
        dc.b     9, 9,10,10,11,11,12,12,13,13,14,14,15,15,16,16
        dc.b    17,17,17,17,18,18,18,18,18,18,18,17,17,17,17,17
        dc.b    17,16,16,16,16,16,16,16,16,16,16,16,16,17,17,17
        dc.b    18,18,18,19,19,20,20,21,21,22,22,23,23,23,23,24
        dc.b    24,24,24,24,24,24,24,24,24,24,24,24,24,24,24,25
        dc.b    25,25,25,25,26,26,27,27,28,28,29,30,31,31,32,33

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

        ; the sky: for every line, wait, then set COLOR00 high and low. The CPU fills in the colours.
        dc.w    $0182,$0002             ; COLOR01: the hills, almost black
skytop:                                 ; the border above the picture: same colour as the first line.
        ; Without this it keeps the last colour of the previous frame: the gold from the bottom.
        dc.w    $0106,$0c00,$0180,0,$0106,$0e00,$0180,0
sky:
        rept    HOR                     ; the sky lines, from beam line $2c
        dc.w    (($2c+REPTN)<<8)+1,$fffe
        dc.w    $0106,$0c00,$0180,0,$0106,$0e00,$0180,0,$0108,0
        endr
refcol:                                 ; at the waterline: the sprite colours become the reflections'
        dc.w    $01a2,$0530,$01a4,$0c92,$01a6,$0ffc   ; fireflies 0 and 1
        dc.w    $01aa,$0420,$01ac,$0a71,$01ae,$0ee9   ; 2 and 3
        dc.w    $01b2,$0310,$01b4,$0851,$01b6,$0cb6   ; 4 and 5
        dc.w    $01ba,$0210,$01bc,$0631,$01be,$0984   ; 6 and 7
        rept    212-HOR                 ; the water down to beam line $ff
        dc.w    (($2c+HOR+REPTN)<<8)+1,$fffe
        dc.w    $0106,$0c00,$0180,0,$0106,$0e00,$0180,0,$0108,0
        endr
        dc.w    $ffdf,$fffe             ; get past line 255
        rept    44                      ; beam lines 256..299
        dc.w    (REPTN<<8)+1,$fffe
        dc.w    $0106,$0c00,$0180,0,$0106,$0e00,$0180,0,$0108,0
        endr
        dc.w    $0106,$0c00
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
        dc.w    0,0                     ; control words for the reflection, filled in every frame
        dc.w    %0001100000000000,%0011110000000000
        dc.w    %0000000000000000,%0000000000000000
        dc.w    %0101101000000000,%0011110000000000
        dc.w    %0000000000000000,%0000000000000000
        dc.w    %0010010000000000,%0001100000000000
        dc.w    %0000000000000000,%0000000000000000
        dc.w    %0001100000000000,%0000000000000000
        dc.w    %0000000000000000,%0000000000000000
        dc.w    0,0                     ; end of the sprite
        endr

        section planes,bss_c
plane:  ds.b    PLSIZE

        section linetable,bss
lines:  ds.l    256
