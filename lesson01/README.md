Let's print an `A`. I'll build it in front of you in stages — each piece small, each with the *why*. Two files total.

**The one fact we need.** On the `virt` board the UART's data register sits at `0x0900_0000`. Write a byte there and the hardware transmits it. That's the entire "device" — an address. Remember your worldview from earlier? Printing is just a memory write.

**Stage 1 — the instructions.** Put this in a file called `boot.s`:

```asm
.section .text
.global _start

_start:
    mov   w0, #65            // 65 = ASCII 'A'
    ldr   x1, =0x09000000    // the UART data register address
    strb  w0, [x1]           // store the byte -> transmits 'A'

hang:
    b     hang               // spin here forever
```

Walk it line by line. `mov w0, #65` drops the number 65 into register `w0` — that's the byte we want to send. `ldr x1, =0x09000000` loads the UART address into `x1`; small thing worth knowing — ARM64 *can't* stuff a full 32/64-bit address into a register in one real instruction, so `ldr =` is the assembler quietly parking the constant nearby and loading it for you. `strb w0, [x1]` is the whole show: **st**ore **b**yte from `w0` to the address held in `x1`. One memory write, one character out. And `b hang` is Lesson 1 made literal — we trap the CPU in a loop on purpose, because there is no "exit" to fall back to.

**Stage 2 — placement.** The assembler emits your code but has *no idea where in memory it goes*. That's the linker's job, and you tell the linker with a script. Put this in `linker.ld`:

```ld
ENTRY(_start)
SECTIONS
{
    . = 0x40000000;          /* RAM base on the virt board */
    .text : { *(.text*) }
}
```

Two ideas here. `ENTRY(_start)` stamps "start executing at `_start`" into the ELF, which is what QEMU reads to know where to jump. `. = 0x40000000` sets the location counter — "lay everything from here onward starting at RAM base" — so `_start` ends up exactly where the CPU will look. (We've got only `.text` for now; other sections appear when they come up. Your philosophy, applied.)

**Stage 3 — build:**

```
zig cc -target aarch64-freestanding -nostdlib -Wl,-T,linker.ld -o kernel.elf boot.s
```

`-nostdlib` is the important flag — no libc, no C startup code, none of the usual scaffolding. Just your instructions, linked per your script, into `kernel.elf`.

**Stage 4 — run:**

```
qemu-system-aarch64 -M virt -cpu cortex-a72 -nographic -kernel kernel.elf
```

`-M virt` is our clean machine, `-cpu cortex-a72` forces a real 64-bit core (the default can be 32-bit — wrong for us), and `-nographic` wires that PL011 UART straight to your terminal, so a byte hitting `0x09000000` lands in your shell.

You should see a lone `A`, then it hangs — exactly right, because we told it to spin forever. To quit QEMU: press `Ctrl-A`, release, then `X`.

Run it. If you get an `A`, we celebrate and then make it say a whole word. If anything throws an error, paste it here verbatim — debugging the first build is itself part of the lesson.
