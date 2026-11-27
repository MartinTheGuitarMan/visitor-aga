; Step 5c: eight bitplanes = 256 colours, each one of 16.7 million (AGA's 24-bit palette).
; A smooth gradient: scanline number y (0..255) is the colour number of that whole line, and
; the palette turns colour number i into a colour that changes smoothly with i.
; Left mouse button exits and gives the machine back.
;
; Two new ideas:
;  1. Eight planes. Each pixel now has 8 bits, one from each plane, so colour numbers 0..255.
;     BPLCON0 = $0210: the "number of planes" is spread over two places (bits 14-12 and bit 4);
;     for 8 planes, bit 4 is set and bits 14-12 are 0.
;  2. 24-bit colours. A colour register is only 16 bits wide, but a colour is 24 bits (8 red,
;     8 green, 8 blue). AGA writes it in two halves: first the HIGH 4 bits of each channel, then,
;     after flipping the LOCT bit in BPLCON3, the LOW 4 bits into the same registers. And there
;     are only 32 colour registers at a time: BPLCON3 bits 15-13 pick which bank of 32 you see
;     (8 banks x 32 = 256 colours).

ROWB    equ     40
PLSIZE  equ     ROWB*256

start:
        move.l  4.w,a6
        lea     gfxname(pc),a1
        moveq   #0,d0
        jsr     -552(a6)                ; OpenLibrary("graphics.library")
        move.l  d0,a5
        move.l  d0,gfxbase
        move.l  34(a5),oldview
        move.l  38(a5),oldcop
        move.l  a5,a6
        suba.l  a1,a1
        jsr     -222(a6)                ; LoadView(NULL)
        jsr     -270(a6)                ; WaitTOF
        jsr     -270(a6)

        lea     $dff000,a6
        move.w  $02(a6),d0              ; save DMA state in memory (the palette loop needs the registers)
        or.w    #$8000,d0
        move.w  d0,olddma
        move.w  $1c(a6),d0
        or.w    #$8000,d0
        move.w  d0,oldint

.vb:    move.l  $04(a6),d0              ; wait for line 256
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0
        bne.s   .vb
        move.w  #$7fff,$96(a6)
        move.w  #$7fff,$9a(a6)
        move.w  #$7fff,$9c(a6)

        ; --- draw: for plane p, line y: all 40 bytes = $ff if bit p of y is 1, else 0.
        ;     So every pixel on line y has colour number y. ---
        lea     plane,a0
        moveq   #0,d1                   ; d1 = plane number 0..7
.pl:    moveq   #0,d0                   ; d0 = line y 0..255
.yl:    btst    d1,d0                   ; bit p of y
        sne     d2                      ; $ff or 0
        moveq   #ROWB-1,d3
.bl:    move.b  d2,(a0)+
        dbf     d3,.bl
        addq.w  #1,d0
        cmp.w   #256,d0
        bne.s   .yl
        addq.w  #1,d1
        cmp.w   #8,d1
        bne.s   .pl

        ; --- plane pointers into the Copper list ---
        lea     plane,a0
        lea     bplptr,a1
        moveq   #8-1,d1
.ptr:   move.l  a0,d0
        swap    d0
        move.w  d0,2(a1)
        swap    d0
        move.w  d0,6(a1)
        addq.l  #8,a1
        lea     PLSIZE(a0),a0
        dbf     d1,.ptr

        ; --- the palette. Colour i (0..255) = R: i, G: i/2, B: 255-i (8 bits each).
        ;     d7 = bank (0..7), d5 = pass (0 = high nibbles, 1 = low nibbles), d6 = n within bank ---
        moveq   #0,d7
.bank:  moveq   #0,d5
.pass:  move.w  d7,d0
        lsl.w   #8,d0
        lsl.w   #5,d0                   ; bank number into bits 15-13 of BPLCON3
        or.w    #$0c00,d0
        tst.w   d5
        beq.s   .nol
        or.w    #$0200,d0               ; LOCT: the next colour writes go to the LOW nibbles
.nol:   move.w  d0,$106(a6)             ; BPLCON3
        moveq   #0,d6
.col:   move.w  d7,d0
        lsl.w   #5,d0
        add.w   d6,d0                   ; d0 = colour number i = bank*32 + n
        move.w  d0,d1                   ; red   = i
        move.w  d0,d2
        lsr.w   #1,d2                   ; green = i/2
        move.w  #255,d3
        sub.w   d0,d3                   ; blue  = 255 - i
        tst.w   d5
        bne.s   .low
        lsr.w   #4,d1                   ; high pass: keep the top 4 bits of each channel
        lsr.w   #4,d2
        lsr.w   #4,d3
        bra.s   .pack
.low:   and.w   #$f,d1                  ; low pass: keep the bottom 4 bits
        and.w   #$f,d2
        and.w   #$f,d3
.pack:  lsl.w   #8,d1                   ; build $0RGB: red in bits 11-8, green 7-4, blue 3-0
        lsl.w   #4,d2
        or.w    d2,d1
        or.w    d3,d1
        move.w  d6,d0
        add.w   d0,d0                   ; colour registers are 2 bytes apart
        move.w  d1,$180(a6,d0.w)        ; write COLORn (n = d6, within the current bank)
        addq.w  #1,d6
        cmp.w   #32,d6
        bne.s   .col
        addq.w  #1,d5
        cmp.w   #2,d5
        bne.s   .pass
        addq.w  #1,d7
        cmp.w   #8,d7
        bne.s   .bank

        lea     copper,a0
        move.l  a0,$80(a6)              ; COP1LC
        move.w  d0,$88(a6)              ; COPJMP1
        move.w  #$8380,$96(a6)          ; DMAEN + BPLEN + COPEN

.wait:  btst    #6,$bfe001
        bne.s   .wait

        ; --- give the machine back ---
        move.w  #$7fff,$96(a6)
        move.w  #$7fff,$9a(a6)
        move.w  #$7fff,$9c(a6)
        move.l  oldcop,$80(a6)
        move.w  d0,$88(a6)
        move.w  olddma,$96(a6)
        move.w  oldint,$9a(a6)
        move.l  gfxbase,a6
        move.l  oldview,a1
        jsr     -222(a6)                ; LoadView(old)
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
olddma:         ds.w    1
oldint:         ds.w    1

        section copperlist,data_c
copper:
        dc.w    $0092,$0038             ; DDFSTRT
        dc.w    $0094,$00d0             ; DDFSTOP
        dc.w    $008e,$2c81             ; DIWSTRT
        dc.w    $0090,$2cc1             ; DIWSTOP
        dc.w    $0100,$0210             ; BPLCON0: 8 bitplanes (bit 4), colour on, lowres
        dc.w    $0102,$0000             ; BPLCON1
        dc.w    $0104,$0024             ; BPLCON2
        dc.w    $0106,$0c00             ; BPLCON3
        dc.w    $010c,$0011             ; BPLCON4
        dc.w    $01fc,$0000             ; FMODE
        dc.w    $0108,$0000             ; BPL1MOD
        dc.w    $010a,$0000             ; BPL2MOD
bplptr:
        dc.w    $00e0,0,$00e2,0
        dc.w    $00e4,0,$00e6,0
        dc.w    $00e8,0,$00ea,0
        dc.w    $00ec,0,$00ee,0
        dc.w    $00f0,0,$00f2,0
        dc.w    $00f4,0,$00f6,0
        dc.w    $00f8,0,$00fa,0
        dc.w    $00fc,0,$00fe,0
        dc.w    $ffff,$fffe

        section planes,bss_c
plane:  ds.b    8*PLSIZE                ; eight planes, 81920 bytes, in chip RAM
