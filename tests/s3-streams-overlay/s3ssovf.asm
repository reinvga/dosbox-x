; s3ssovf.asm - S3 Trio64V+ secondary stream (overlay) window bounds test.
;
; Sets VESA mode 101h (640x480 256-color), then programs the streams processor
; for a YUV secondary stream whose window starts near the right edge of the
; display and is 1024 pixels wide, so the window extends well past the end of
; the scan line. Then it lets a few frames render and returns to text mode.
;
; On real hardware the part of the window past the edge of the display is simply
; not shown. In DOSBox-X the YUV overlay renderer draws the full programmed
; width into the line buffer.
;
; Build: nasm -f bin -o s3ssovf.com s3ssovf.asm

bits 16
cpu 386
org 0x100

VESA_MODE       equ 0x101       ; 640x480 256-color
WND_START_X     equ 600         ; register value, hardware X = value - 1
WND_START_Y     equ 1           ; register value, hardware Y = value - 1
WND_WIDTH       equ 1023        ; register value, pixels = value + 1
WND_HEIGHT      equ 8           ; register value, lines as written

start:
        mov     ax,0x4F02
        mov     bx,VESA_MODE
        int     0x10
        cmp     ax,0x004F
        jne     mode_failed

        ; unlock the S3 extended CRTC registers
        mov     dx,0x3D4
        mov     ax,0x4838               ; CR38 = 48h
        out     dx,ax
        mov     ax,0xA539               ; CR39 = A5h
        out     dx,ax

        ; CR53 bit 4: map the MMIO register block at A0000h
        mov     al,0x53
        out     dx,al
        inc     dx
        in      al,dx
        or      al,0x10
        out     dx,al

        mov     ax,0xA000
        mov     es,ax

        ; MM8190 secondary stream control: SDIF = 1 (YUV), DDA accumulator 0
        mov     dword [es:0x8190],0x01000000
        ; MM8198 stretch/filter constants, K1 = K2 = 0, no horizontal scaling
        mov     dword [es:0x8198],0
        ; MM81A0 blend control: compose mode 0, opaque secondary over primary
        mov     dword [es:0x81A0],0
        ; MM81D0/MM81D8 secondary stream frame buffer address 0 and stride
        mov     dword [es:0x81D0],0
        mov     dword [es:0x81D8],1280
        ; MM81CC double buffer control: read frame buffer 0
        mov     dword [es:0x81CC],0
        ; MM81E0/MM81E4/MM81E8 no vertical scaling
        mov     dword [es:0x81E0],0
        mov     dword [es:0x81E4],0
        mov     dword [es:0x81E8],0

        ; MM81F8/MM81FC secondary stream window start coordinates and size
        mov     dword [es:0x81F8],(WND_START_X << 16) | WND_START_Y
        mov     dword [es:0x81FC],(WND_WIDTH << 16) | WND_HEIGHT

        call    wait_ticks

        mov     ax,0x0003
        int     0x10
        mov     ax,0x4C00
        int     0x21

mode_failed:
        mov     ax,0x0003
        int     0x10
        mov     dx,msg_failed
        mov     ah,0x09
        int     0x21
        mov     ax,0x4C01
        int     0x21

; wait one second of BIOS ticks, long enough for several frames to be drawn
wait_ticks:
        mov     ah,0x00
        int     0x1A
        mov     bx,dx
.again:
        mov     ah,0x00
        int     0x1A
        mov     ax,dx
        sub     ax,bx
        cmp     ax,18
        jb      .again
        ret

msg_failed:
        db      'VESA mode 101h is not available',13,10,'$'
