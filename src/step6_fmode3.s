; Step 6: the step 5c screen setup, but with FMODE=3: the chips fetch 64 bits at a time, not 16.
; Test picture: 40 upright bars, 8 pixels wide, 8 shades repeating 5 times (one set per 64-pixel
; fetch block), and a white 1-pixel frame that shows if the picture is shifted or cut off.
; Left mouse button exits and gives the machine back.
;
; Three things change when the fetch gets 4 times wider:
;  1. FMODE ($01fc) = 3.
;  2. Each plane must start at an address divisible by 8 (8 bytes = 64 bits).
;  3. DDFSTRT/DDFSTOP: one fetch block is now 64 pixels = 32 ($20) colour clocks.
;     320 pixels = 5 blocks, so DDFSTOP = DDFSTRT + 4*$20.

DDFSTRT equ     $0038
DDFSTOP equ     $00b8                   ; try other values here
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

        ; --- round the plane address up to a multiple of 8: add 7, clear the low 3 bits ---
        move.l  #planes+7,d0
        and.l   #-8,d0
        move.l  d0,a4                   ; a4 = start of plane 0

        ; --- draw: byte column x (0..39) gets colour number (x and 7)*32 + 16 ---
        move.l  a4,a0
        moveq   #0,d1                   ; d1 = plane number 0..7
.pl:    move.w  #256-1,d4
.yl:    moveq   #0,d0                   ; d0 = byte column x
.xl:    move.w  d0,d2
        and.w   #7,d2
        lsl.w   #5,d2
        add.w   #16,d2                  ; the colour number
        btst    d1,d2
        sne     d3
        move.b  d3,(a0)+
        addq.w  #1,d0
        cmp.w   #ROWB,d0
        bne.s   .xl
        dbf     d4,.yl
        addq.w  #1,d1
        cmp.w   #8,d1
        bne.s   .pl

        ; --- the frame: colour 255 = a 1 in all eight planes ---
        move.l  a4,a0
        moveq   #8-1,d1
.fr:    move.l  a0,a1                   ; top line
        lea     PLSIZE-ROWB(a0),a2      ; bottom line
        moveq   #ROWB-1,d3
.tb:    move.b  #$ff,(a1)+
        move.b  #$ff,(a2)+
        dbf     d3,.tb
        move.l  a0,a1
        move.w  #256-1,d3
.side:  or.b    #$80,(a1)               ; leftmost pixel of the line
        or.b    #$01,ROWB-1(a1)         ; rightmost pixel
        lea     ROWB(a1),a1
        dbf     d3,.side
        lea     PLSIZE(a0),a0
        dbf     d1,.fr

        ; --- plane pointers into the Copper list ---
        move.l  a4,a0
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

        ; --- colour 255 = white, for the frame (bank 7, register 31: high then low nibbles) ---
        move.w  #$ec00,$106(a6)
        move.w  #$0fff,$1be(a6)
        move.w  #$ee00,$106(a6)
        move.w  #$0fff,$1be(a6)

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
        move.w  #0,$1fc(a6)             ; FMODE back to 16-bit fetch for the OS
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
        dc.w    $0092,DDFSTRT
        dc.w    $0094,DDFSTOP
        dc.w    $008e,$2c81             ; DIWSTRT
        dc.w    $0090,$2cc1             ; DIWSTOP
        dc.w    $0100,$0210             ; BPLCON0: 8 bitplanes (bit 4), colour on, lowres
        dc.w    $0102,$0000             ; BPLCON1
        dc.w    $0104,$0024             ; BPLCON2
        dc.w    $0106,$0c00             ; BPLCON3
        dc.w    $010c,$0011             ; BPLCON4
        dc.w    $01fc,$0003             ; FMODE: bitplanes fetch 64 bits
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
planes: ds.b    8*PLSIZE+8              ; eight planes, plus room for the rounding up
