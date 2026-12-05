# S3 Trio64V+ secondary stream window bounds

Two DOS programs for the S3 Trio64V+ (and ViRGE) streams processor, the hardware
YUV/RGB overlay. Both set VESA mode 101h (640x480 256-color), map the MMIO
register block at A0000h through CR53 bit 4, program a YUV secondary stream with
no scaling, let about a second of frames render, and return to text mode.

| Program        | Window                              | Purpose                             |
|----------------|-------------------------------------|-------------------------------------|
| `S3SSOVF.COM`  | starts at X 599, 1024 pixels wide   | window reaches past the right edge  |
| `ONSCREEN.COM` | starts at X 99, 320 pixels wide     | window fits on the line (control)   |

A real Trio64V+ simply does not display the part of the window that falls outside
the display. The window start and size registers (MM81F8h and MM81FCh) are
programmed independently of the CRTC, so nothing stops a program from asking for
a window that does not fit.

## Build

```
nasm -f bin -o S3SSOVF.COM s3ssovf.asm
nasm -f bin -o ONSCREEN.COM onscreen.asm
```

The committed `.COM` files are 233 bytes each and were built with nasm 3.01 from
exactly these sources.

## Run

```
dosbox-x -conf dosbox-x.conf
```

`dosbox-x.conf` sets `machine=svga_s3trio64v+` and runs `S3SSOVF.COM`, then
exits. Edit its `[autoexec]` section to run `ONSCREEN.COM` instead. The
programs need `SDL_VIDEODRIVER=dummy` if you want to run them without a display.

## What happened before the clamp

`S3_XGA_SecondaryStreamRender()` drew the whole programmed window width into the
scan line buffer. In a 640x480 256-color mode `TempLine` holds 640 pixels
(640 * 4 + 1024 = 3584 bytes), and the overlay wrote 1024 pixels starting at
pixel 599, so the write ran off the end of the buffer. Built with
`-fsanitize=address`, `S3SSOVF.COM` produced:

```
==179771==ERROR: AddressSanitizer: heap-buffer-overflow on address 0x73a1799e1e80
WRITE of size 4 at 0x73a1799e1e80 thread T0
    #0 S3_XGA_RenderYUY2MPEG(unsigned int*, unsigned char*, int) src/hardware/vga_draw.cpp:1825
    #1 S3_XGA_SecondaryStreamRender(unsigned int*) src/hardware/vga_draw.cpp:2011
    #2 VGA_Draw_VGA_Line_Xlat32_HWMouse src/hardware/vga_draw.cpp:2050
    #3 VGA_DrawSingleLine src/hardware/vga_draw.cpp:4398
...
0x73a1799e1e80 is located 0 bytes after 3584-byte region [0x73a1799e1080,0x73a1799e1e80)
allocated by thread T0 here:
    #1 TempLineAlloc(unsigned int) src/hardware/vga_draw.cpp:472
    #2 RENDER_Reset() src/gui/render.cpp:1052
```

The RGB secondary stream path already clamped to `vga.draw.width`, so only the
YUV path was affected.
