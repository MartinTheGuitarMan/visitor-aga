; AGA milestone 2: 320x256, 8 bitplanes, 256-colour palette in full 24-bit.
; Vertical gradient, one colour index per scanline. Left mouse button exits.
; Takes over the hardware, then hands the machine back to the OS.

CUSTOM  equ     $dff000

        section code,code

start:
        movem.l d2-d7/a2-a6,-(sp)

        move.l  4.w,a6
        lea     gfxname(pc),a1
        moveq   #0,d0
        jsr     -552(a6)                ; OpenLibrary
        move.l  d0,gfxbase
        beq     .nogfx

        move.l  d0,a6
        move.l  34(a6),oldview          ; gb_ActiView
        suba.l  a1,a1
        jsr     -222(a6)                ; LoadView(NULL)
        jsr     -270(a6)                ; WaitTOF
        jsr     -270(a6)                ; WaitTOF

        lea     CUSTOM,a5
        move.w  2(a5),d0                ; DMACONR
        or.w    #$8000,d0
        move.w  d0,olddma
        move.w  $1c(a5),d0              ; INTENAR
        or.w    #$8000,d0
        move.w  d0,oldint

        bsr     waitvb
        move.w  #$7fff,$96(a5)          ; DMACON: everything off
        move.w  #$7fff,$9a(a5)          ; INTENA: everything off
        move.w  #$7fff,$9c(a5)          ; INTREQ: clear pending

        ; --- bitplane data: colour index = scanline number (0..255) ---
        lea     planes,a0
        moveq   #0,d1                   ; plane p
.pl:    moveq   #0,d0                   ; line y
.yl:    btst    d1,d0                   ; bit p of y
        sne     d2                      ; $ff if set, else 0
        moveq   #40-1,d3
.bl:    move.b  d2,(a0)+
        dbf     d3,.bl
        addq.w  #1,d0
        cmp.w   #256,d0
        bne.s   .yl
        addq.w  #1,d1
        cmp.w   #8,d1
        bne.s   .pl

        ; --- copper list: plug in the bitplane pointers ---
        lea     planes,a0
        lea     bplptrs,a1
        moveq   #7,d1
.ptr:   move.l  a0,d0
        swap    d0
        move.w  d0,2(a1)                ; BPLxPTH
        swap    d0
        move.w  d0,6(a1)                ; BPLxPTL
        addq.l  #8,a1
        lea     10240(a0),a0
        dbf     d1,.ptr

        ; --- palette: 8 banks of 32, high nibbles then low nibbles ---
        ; colour i: R=i, G=i/2, B=255-i
        moveq   #0,d7                   ; bank
.bank:  moveq   #0,d5                   ; pass: 0 = high nibbles, 1 = low
.pass:  move.w  d7,d0
        lsl.w   #8,d0
        lsl.w   #5,d0                   ; bank << 13
        or.w    #$0c00,d0
        tst.w   d5
        beq.s   .nol
        or.w    #$0200,d0               ; LOCT
.nol:   move.w  d0,$106(a5)             ; BPLCON3
        moveq   #0,d6                   ; n within bank
.col:   move.w  d7,d0
        lsl.w   #5,d0
        add.w   d6,d0                   ; i = bank*32 + n
        move.w  d0,d1                   ; R
        move.w  d0,d2
        lsr.w   #1,d2                   ; G
        move.w  #255,d3
        sub.w   d0,d3                   ; B
        tst.w   d5
        bne.s   .low
        lsr.w   #4,d1
        lsr.w   #4,d2
        lsr.w   #4,d3
        bra.s   .pack
.low:   and.w   #$f,d1
        and.w   #$f,d2
        and.w   #$f,d3
.pack:  lsl.w   #8,d1
        lsl.w   #4,d2
        or.w    d2,d1
        or.w    d3,d1                   ; $0RGB
        move.w  d6,d0
        add.w   d0,d0
        move.w  d1,$180(a5,d0.w)        ; COLORn
        addq.w  #1,d6
        cmp.w   #32,d6
        bne.s   .col
        addq.w  #1,d5
        cmp.w   #2,d5
        bne.s   .pass
        addq.w  #1,d7
        cmp.w   #8,d7
        bne.s   .bank

        ; --- go ---
        lea     copper,a0
        move.l  a0,$80(a5)              ; COP1LC
        move.w  d0,$88(a5)              ; COPJMP1
        move.w  #$8380,$96(a5)          ; DMACON: set | DMAEN | BPLEN | COPEN

.wait:  btst    #6,$bfe001              ; left mouse button
        bne.s   .wait

        ; --- give the machine back ---
        bsr     waitvb
        move.w  #$7fff,$96(a5)
        move.w  #$7fff,$9a(a5)
        move.w  #$7fff,$9c(a5)
        move.l  gfxbase,a6
        move.l  38(a6),$80(a5)          ; gb_copinit -> COP1LC
        move.w  d0,$88(a5)              ; COPJMP1
        move.w  olddma,$96(a5)
        move.w  oldint,$9a(a5)
        move.l  oldview,a1
        jsr     -222(a6)                ; LoadView(old)
        jsr     -270(a6)                ; WaitTOF
        move.l  gfxbase,a1
        move.l  4.w,a6
        jsr     -414(a6)                ; CloseLibrary
.nogfx:
        moveq   #0,d0
        movem.l (sp)+,d2-d7/a2-a6
        rts

waitvb:
.l:     move.l  $dff004,d0              ; VPOSR/VHPOSR
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0              ; line 256 (works on PAL and NTSC)
        bne.s   .l
        rts

gfxname:
        dc.b    "graphics.library",0
        even

        section vars,bss
gfxbase:        ds.l    1
oldview:        ds.l    1
olddma:         ds.w    1
oldint:         ds.w    1

        section copperlist,data_c
copper:
        dc.w    $0092,$0038             ; DDFSTRT
        dc.w    $0094,$00d0             ; DDFSTOP
        dc.w    $008e,$2c81             ; DIWSTRT
        dc.w    $0090,$2cc1             ; DIWSTOP
        dc.w    $0100,$0210             ; BPLCON0: 8 planes, colour on
        dc.w    $0102,$0000             ; BPLCON1
        dc.w    $0104,$0024             ; BPLCON2
        dc.w    $0106,$0c00             ; BPLCON3
        dc.w    $010c,$0011             ; BPLCON4
        dc.w    $01fc,$0000             ; FMODE: plain 16-bit fetch for now
        dc.w    $0108,$0000             ; BPL1MOD
        dc.w    $010a,$0000             ; BPL2MOD
bplptrs:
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
planes: ds.b    8*10240
