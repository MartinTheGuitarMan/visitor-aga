; Step 5b: three bitplanes = 8 colours. Eight vertical bars, one per colour.
; Left mouse button exits and gives the machine back.
;
; The idea: with one plane every pixel has 1 bit, so 2 colours. With three planes the chips read
; one bit from EACH plane for the same pixel and put them together into a 3-bit number, 0 to 7.
; That number picks the colour: 0 = COLOR00, 1 = COLOR01, ... 7 = COLOR07.
;   plane 2 plane 1 plane 0   -> colour number
;      0       0       1      -> 1
;      1       0       1      -> 5      (bit 2 = 4, bit 0 = 1)
; More planes = more bits per pixel = more colours (2 to the power of the number of planes).

ROWB    equ     40                      ; bytes per row per plane (320 pixels)
PLSIZE  equ     ROWB*256                ; bytes in one plane

start:
        move.l  4.w,a6
        lea     gfxname(pc),a1
        moveq   #0,d0
        jsr     -552(a6)                ; OpenLibrary("graphics.library")
        move.l  d0,a5
        move.l  d0,gfxbase
        move.l  34(a5),oldview          ; the screen the OS shows now
        move.l  38(a5),oldcop           ; the OS's Copper list
        move.l  a5,a6
        suba.l  a1,a1
        jsr     -222(a6)                ; LoadView(NULL): the OS lets go
        jsr     -270(a6)                ; WaitTOF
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

        ; --- draw: for every plane p (0..2), every row, every byte column k:
        ;     the byte is $ff if bit p of that column's colour number is 1, else 0 ---
        lea     plane,a0                ; a0 moves on through plane 0, then plane 1, then plane 2
        moveq   #0,d1                   ; d1 = plane number
.pl:    move.w  #256-1,d2               ; 256 rows
.yl:    lea     bars(pc),a1             ; a1 = the table: one colour number per byte column
        moveq   #ROWB-1,d3              ; 40 columns
.kl:    moveq   #0,d0
        move.b  (a1)+,d0                ; d0 = colour number of this column
        btst    d1,d0                   ; is bit p of it 1? (sets the flags)
        sne     d0                      ; d0 = $ff if it was 1, else 0
        move.b  d0,(a0)+
        dbf     d3,.kl
        dbf     d2,.yl
        addq.w  #1,d1
        cmp.w   #3,d1
        bne.s   .pl

        ; --- tell the Copper list where each plane is ---
        lea     plane,a0
        lea     bplptr,a1
        moveq   #3-1,d1
.ptr:   move.l  a0,d0
        swap    d0
        move.w  d0,2(a1)                ; BPLxPTH
        swap    d0
        move.w  d0,6(a1)                ; BPLxPTL
        addq.l  #8,a1                   ; next pointer pair in the list
        lea     PLSIZE(a0),a0           ; next plane
        dbf     d1,.ptr

        lea     copper,a0
        move.l  a0,$80(a6)              ; COP1LC
        move.w  d0,$88(a6)              ; COPJMP1
        move.w  #$8380,$96(a6)          ; DMAEN + BPLEN + COPEN

.wait:  btst    #6,$bfe001              ; left mouse button
        bne.s   .wait

        ; --- give the machine back ---
        move.w  #$7fff,$96(a6)
        move.w  #$7fff,$9a(a6)
        move.w  #$7fff,$9c(a6)
        move.l  oldcop,$80(a6)
        move.w  d0,$88(a6)
        move.w  d6,$96(a6)
        move.w  d7,$9a(a6)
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

; The colour number of each of the 40 byte columns: 8 bars of 5 bytes (40 pixels) each.
bars:
        dc.b    0,0,0,0,0
        dc.b    1,1,1,1,1
        dc.b    2,2,2,2,2
        dc.b    3,3,3,3,3
        dc.b    4,4,4,4,4
        dc.b    5,5,5,5,5
        dc.b    6,6,6,6,6
        dc.b    7,7,7,7,7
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
        dc.w    $0100,$3200             ; BPLCON0: 3 bitplanes ($3000), colour on ($0200), lowres
        dc.w    $0102,$0000             ; BPLCON1
        dc.w    $0104,$0024             ; BPLCON2
        dc.w    $0106,$0c00             ; BPLCON3
        dc.w    $01fc,$0000             ; FMODE
        dc.w    $0108,$0000             ; BPL1MOD
        dc.w    $010a,$0000             ; BPL2MOD
bplptr:
        dc.w    $00e0,0,$00e2,0         ; plane 1 pointer (high, low)
        dc.w    $00e4,0,$00e6,0         ; plane 2
        dc.w    $00e8,0,$00ea,0         ; plane 3
        dc.w    $0180,$0000             ; COLOR00: black
        dc.w    $0182,$0f00             ; COLOR01: red
        dc.w    $0184,$00f0             ; COLOR02: green
        dc.w    $0186,$0ff0             ; COLOR03: yellow
        dc.w    $0188,$000a             ; COLOR04: blue
        dc.w    $018a,$0f0f             ; COLOR05: magenta
        dc.w    $018c,$00ff             ; COLOR06: cyan
        dc.w    $018e,$0fff             ; COLOR07: white
        dc.w    $ffff,$fffe             ; end of list

        section planes,bss_c
plane:  ds.b    3*PLSIZE                ; three planes, one after the other, in chip RAM
