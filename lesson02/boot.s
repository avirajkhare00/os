.section .text
.global _start

_start:
    ldr   x1, =0x09000000     // UART data register
    ldr   x2, =message        // pointer to the first byte of our text

print_loop:
    ldrb  w0, [x2]            // read the byte x2 points at
    cbz   w0, hang            // if it's 0, the string is over -> stop
    strb  w0, [x1]            // else send it to the UART
    add   x2, x2, #1          // step the pointer to the next byte
    b     print_loop          // and go again

hang:
    b     hang

.section .rodata
message:
    .asciz "Hello from bare metal!\n"

