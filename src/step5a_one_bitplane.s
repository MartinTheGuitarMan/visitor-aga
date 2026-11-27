; Step 5a: one bitplane. A real picture: a yellow block on a dark blue screen, drawn by us in memory,
; read and shown by the chips on their own. 320 x 256 pixels, 1 bit per pixel = 2 colours.
; Left mouse button exits and gives the machine back.
;
; The idea: a bitplane is a block of memory where every bit is one pixel.
;   bit 0 -> the pixel shows colour 0 (COLOR00), bit 1 -> colour 1 (COLOR01).
; One row of 320 pixels = 320 bits = 40 bytes. 256 rows = 10240 bytes.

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

        ; --- tell the Copper list where the plane is ---
        move.l  a0,d0                   ; d0 = address of the plane
        swap    d0                      ; high 16 bits now in the low half
        move.w  d0,bplptr+2             ; BPL1PTH: high half of the address
        swap    d0
        move.w  d0,bplptr+6             ; BPL1PTL: low half

        lea     copper,a0
        move.l  a0,$80(a6)              ; COP1LC
        move.w  d0,$88(a6)              ; COPJMP1
        move.w  #$8380,$96(a6)          ; DMACON set: DMAEN + BPLEN (bitplane DMA, $0100) + COPEN

.wait:  btst    #6,$bfe001              ; left mouse button
        bne.s   .wait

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
        dc.w    $01fc,$0000             ; FMODE: ordinary 16-bit fetch
        dc.w    $0108,$0000             ; BPL1MOD: no gap between rows (the rows follow each other)
        dc.w    $010a,$0000             ; BPL2MOD
bplptr:
        dc.w    $00e0,0,$00e2,0         ; BPL1PTH, BPL1PTL: where the plane starts (filled in by the CPU)
        dc.w    $0180,$0006             ; COLOR00: dark blue
        dc.w    $0182,$0ff0             ; COLOR01: yellow
        dc.w    $ffff,$fffe             ; end of list

        section planes,bss_c
plane:  ds.b    PLSIZE                  ; 10240 bytes, in chip RAM, starts all zero = all colour 0
