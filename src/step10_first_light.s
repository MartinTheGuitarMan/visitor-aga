; Step 10: first light. The fireflies keep flying while dawn rises behind them.
; Left mouse button exits and gives the machine back.
;
; Two ideas:
;  1. The Copper changes the sky colour on every one of the 256 lines, in full 24-bit colour:
;     high nibbles, flip LOCT, low nibbles (as in step 5c, but done by the Copper).
;  2. The whole dawn is one tall picture of 512 colours, night at the top and gold at the bottom,
;     worked out in advance. The screen shows 256 of them. Each frame the CPU copies them into the
;     Copper list, and starting one entry further down makes the dawn rise by one line.

RISE    equ     2                       ; dawn moves one line every 2^RISE frames (2 = every 4th)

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

        ; --- the sky: copy 256 colours of the dawn into the Copper list ---
        move.w  d3,d0
        lsr.w   #RISE,d0                ; how far the dawn has risen
        cmp.w   #256,d0
        bls.s   .risen
        move.w  #256,d0                 ; full dawn: stay there
.risen: lsl.w   #2,d0                   ; 4 bytes per colour (a high word and a low word)
        lea     dawn,a0
        adda.w  d0,a0
        move.w  (a0),skytop+6           ; top border: the colour of the first line
        move.w  2(a0),skytop+14
        lea     sky+10,a1               ; the first colour value in the sky part of the list
        move.w  #212-1,d1               ; screen lines down to beam line 255
.sky:   move.w  (a0)+,(a1)              ; high nibbles
        move.w  (a0)+,8(a1)             ; low nibbles
        lea     20(a1),a1               ; 5 Copper instructions per line
        dbf     d1,.sky
        addq.l  #4,a1                   ; step over the wait that gets past line 255
        moveq   #44-1,d1                ; the remaining lines
.sky2:  move.w  (a0)+,(a1)
        move.w  (a0)+,8(a1)
        lea     20(a1),a1
        dbf     d1,.sky2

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
skytop:                                 ; the border above the picture: same colour as the first line.
        ; Without this it keeps the last colour of the previous frame: the gold from the bottom.
        dc.w    $0106,$0c00,$0180,0,$0106,$0e00,$0180,0
sky:
        rept    212                     ; beam lines $2c..$ff
        dc.w    (($2c+REPTN)<<8)+1,$fffe
        dc.w    $0106,$0c00,$0180,0,$0106,$0e00,$0180,0
        endr
        dc.w    $ffdf,$fffe             ; get past line 255
        rept    44                      ; beam lines 256..299
        dc.w    (REPTN<<8)+1,$fffe
        dc.w    $0106,$0c00,$0180,0,$0106,$0e00,$0180,0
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
        dc.w    0,0                     ; end of the sprite
        endr

        section planes,bss_c
plane:  ds.b    PLSIZE
