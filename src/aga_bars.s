; AGA milestone 3: copper bars in 24-bit colour, no bitplanes.
; COLOR00 is rewritten by the copper on every scanline (high nibbles, then low
; nibbles via LOCT). The CPU recomputes four additive sine-driven bars per frame.
; Left mouse button exits.

CUSTOM  equ     $dff000
NLINES  equ     256
BARH    equ     32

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

        ; --- sine table: signed byte, parabola approximation, 256 entries ---
        lea     sintab,a0
        moveq   #0,d0
.sl:    cmp.w   #128,d0
        bhs.s   .sneg
        move.w  d0,d1
        move.w  #128,d2
        sub.w   d0,d2
        mulu.w  d2,d1                   ; i*(128-i)
        lsr.l   #5,d1
        cmp.w   #127,d1
        bls.s   .sst
        moveq   #127,d1
        bra.s   .sst
.sneg:  move.w  d0,d1
        sub.w   #128,d1                 ; x = i-128
        move.w  #128,d2
        sub.w   d1,d2
        mulu.w  d2,d1                   ; x*(128-x)
        lsr.l   #5,d1
        cmp.w   #127,d1
        bls.s   .sn2
        moveq   #127,d1
.sn2:   neg.b   d1
.sst:   move.b  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #256,d0
        bne.s   .sl

        ; --- copper list: static part of each scanline block ---
        ; block = WAIT, BPLCON3 hi, COLOR00 hi, BPLCON3 lo, COLOR00 lo (20 bytes)
        lea     lines,a1
        moveq   #0,d2                   ; y
.il:    cmp.w   #212,d2                 ; line $100 and beyond: vertical wrap
        bne.s   .nw
        move.l  #$ffdffffe,(a1)+
.nw:    move.w  d2,d0
        add.w   #$2c,d0
        and.w   #$ff,d0
        lsl.w   #8,d0
        or.w    #1,d0
        move.w  d0,(a1)+
        move.w  #$fffe,(a1)+
        move.l  #$01060c00,(a1)+        ; BPLCON3: LOCT off
        move.l  #$01800000,(a1)+        ; COLOR00 high nibbles
        move.l  #$01060e00,(a1)+        ; BPLCON3: LOCT on
        move.l  #$01800000,(a1)+        ; COLOR00 low nibbles
        addq.w  #1,d2
        cmp.w   #NLINES,d2
        bne.s   .il
        move.l  #$fffffffe,(a1)+        ; end of list

        bsr     compute                 ; first frame, before the copper runs
        bsr     copy

        lea     copper,a0
        move.l  a0,$80(a5)              ; COP1LC
        move.w  d0,$88(a5)              ; COPJMP1
        move.w  #$8280,$96(a5)          ; DMACON: set | DMAEN | COPEN

.frame: bsr     waitl8
        bsr     copy                    ; colours into the copper list (vblank)
        bsr     compute                 ; next frame's colours
        btst    #6,$bfe001              ; left mouse button
        bne.s   .frame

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

; ---------------------------------------------------------------------
waitvb:
.l:     move.l  $dff004,d0              ; VPOSR/VHPOSR
        and.l   #$1ff00,d0
        cmp.l   #$10000,d0              ; line 256 (PAL and NTSC)
        bne.s   .l
        rts

waitl8:
.l:     move.l  $dff004,d0
        and.l   #$1ff00,d0
        cmp.l   #$00800,d0              ; line 8, safely in vblank
        bne.s   .l
        rts

; outbuf (hi,lo word per line) -> copper list
copy:
        lea     outbuf,a0
        lea     lines,a1
        move.w  #211,d0
        bsr.s   copyrun
        addq.l  #4,a1                   ; skip the vertical-wrap WAIT
        move.w  #NLINES-212-1,d0
copyrun:
.l:     move.w  (a0)+,10(a1)            ; COLOR00 high value
        move.w  (a0)+,18(a1)            ; COLOR00 low value
        lea     20(a1),a1
        dbf     d0,.l
        rts

; draw the bars into colbuf (R,G,B words per line), pack into outbuf
compute:
        lea     colbuf,a0
        move.w  #NLINES*3-1,d0
.c:     clr.w   (a0)+
        dbf     d0,.c

        lea     bars(pc),a2
        moveq   #3,d7
.bar:   move.w  ftime,d0
        mulu.w  (a2),d0                 ; time * speed
        add.w   2(a2),d0                ; + phase
        and.w   #$ff,d0
        lea     sintab,a0
        move.b  (a0,d0.w),d1
        ext.w   d1
        muls.w  #3,d1
        asr.w   #2,d1                   ; about +-96
        add.w   #128,d1                 ; centre line
        sub.w   #BARH/2,d1              ; first line of the bar
        moveq   #0,d2                   ; j
.row:   move.w  d1,d3
        add.w   d2,d3                   ; line
        cmp.w   #NLINES,d3
        bhs.s   .skip                   ; also catches negative lines
        move.w  d2,d4
        move.w  #BARH,d5
        sub.w   d2,d5
        mulu.w  d5,d4                   ; p = j*(32-j), 0..256
        cmp.w   #255,d4
        bls.s   .pok
        move.w  #255,d4
.pok:   move.w  d3,d5
        mulu.w  #6,d5
        lea     colbuf,a1
        lea     (a1,d5.l),a1
        move.w  4(a2),d5                ; R
        mulu.w  d4,d5
        lsr.w   #8,d5
        add.w   (a1),d5
        cmp.w   #255,d5
        bls.s   .r
        move.w  #255,d5
.r:     move.w  d5,(a1)
        move.w  6(a2),d5                ; G
        mulu.w  d4,d5
        lsr.w   #8,d5
        add.w   2(a1),d5
        cmp.w   #255,d5
        bls.s   .g
        move.w  #255,d5
.g:     move.w  d5,2(a1)
        move.w  8(a2),d5                ; B
        mulu.w  d4,d5
        lsr.w   #8,d5
        add.w   4(a1),d5
        cmp.w   #255,d5
        bls.s   .b
        move.w  #255,d5
.b:     move.w  d5,4(a1)
.skip:  addq.w  #1,d2
        cmp.w   #BARH,d2
        bne     .row
        lea     10(a2),a2
        dbf     d7,.bar

        ; pack: per line hi word $0RGB (high nibbles), lo word (low nibbles)
        lea     colbuf,a0
        lea     outbuf,a1
        move.w  #NLINES-1,d7
.pk:    move.w  (a0)+,d0
        move.w  (a0)+,d1
        move.w  (a0)+,d2
        move.w  d0,d3
        lsr.w   #4,d3
        lsl.w   #8,d3
        move.w  d1,d4
        lsr.w   #4,d4
        lsl.w   #4,d4
        or.w    d4,d3
        move.w  d2,d4
        lsr.w   #4,d4
        or.w    d4,d3
        move.w  d3,(a1)+
        and.w   #$f,d0
        lsl.w   #8,d0
        and.w   #$f,d1
        lsl.w   #4,d1
        or.w    d1,d0
        and.w   #$f,d2
        or.w    d2,d0
        move.w  d0,(a1)+
        dbf     d7,.pk

        addq.w  #1,ftime
        rts

; speed, phase, R, G, B
bars:
        dc.w    3,0,255,40,40
        dc.w    5,64,40,255,40
        dc.w    4,128,60,100,255
        dc.w    6,192,255,200,40

gfxname:
        dc.b    "graphics.library",0
        even

        section vars,bss
gfxbase:        ds.l    1
oldview:        ds.l    1
olddma:         ds.w    1
oldint:         ds.w    1
ftime:          ds.w    1
sintab:         ds.b    256
colbuf:         ds.w    NLINES*3
outbuf:         ds.w    NLINES*2

        section copperlist,data_c
copper:
        dc.w    $008e,$2c81             ; DIWSTRT
        dc.w    $0090,$2cc1             ; DIWSTOP
        dc.w    $0100,$0200             ; BPLCON0: no bitplanes, colour on
        dc.w    $0102,$0000             ; BPLCON1
        dc.w    $0104,$0024             ; BPLCON2
        dc.w    $0106,$0c00             ; BPLCON3
        dc.w    $010c,$0011             ; BPLCON4
        dc.w    $01fc,$0000             ; FMODE
lines:
        dcb.b   NLINES*20+4+4,0
