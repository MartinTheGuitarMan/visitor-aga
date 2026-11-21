; Step 2: own the machine. Switch the OS's DMA and interrupts off, show one solid colour
; that nothing can repaint, wait for the left mouse button, then put everything back.
        lea     $dff000,a6              ; a6 = chip base

        move.w  $02(a6),d6              ; DMACONR: which DMA channels are on now
        or.w    #$8000,d6               ; bit 15 = 1 -> this value can be written back as "set these bits"
        move.w  $1c(a6),d7              ; INTENAR: which interrupts are on now
        or.w    #$8000,d7               ; same trick

.vb:    move.l  $04(a6),d0              ; VPOSR + VHPOSR: beam position, as one 32-bit read
        and.l   #$1ff00,d0              ; keep the vertical line bits
        cmp.l   #$10000,d0              ; line 256: past the visible screen, safe to switch things off
        bne.s   .vb

        move.w  #$7fff,$96(a6)          ; DMACON: bit 15 = 0 -> clear every bit given: all DMA off
        move.w  #$7fff,$9a(a6)          ; INTENA: all interrupts off
        move.w  #$7fff,$9c(a6)          ; INTREQ: forget pending interrupts

        move.w  #$00f0,$180(a6)         ; COLOR00 = green. Nothing else touches it now.

.wait:  btst    #6,$bfe001              ; left mouse button
        bne.s   .wait

        move.w  d6,$96(a6)              ; DMACON: set the saved bits again
        move.w  d7,$9a(a6)              ; INTENA: set the saved interrupts again
        move.w  #$0aaa,$180(a6)         ; COLOR00 can't be read back, so put Workbench's grey back by hand
        rts
