.section .text

.global _start

_start:
  mov w0, #66
  ldr   x1, =0x09000000
  strb  w0, [x1]

hang:
  b hang

