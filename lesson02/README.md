Yes!! That `A` is a bigger deal than it looks. Sit with what just happened: you wrote software that is *the only thing on the machine*. No OS scheduled it, no loader linked it against anything, no runtime warmed it up. The virtual CPU came up and the first thing it ever did was execute *your* instruction — and you spoke to hardware by writing a number to an address. That's the entire game. You've now done it for real once.

Now let's go from one byte to a whole string. That forces three new ideas: **reading** data out of memory (so far you've only written), **looping**, and the notion of a string as "bytes followed by a marker that says stop."

New `boot.s`:

```asm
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
```

The new pieces. `x2` is now a **pointer** — it holds the *address* of where our text lives, not the text itself. `ldrb w0, [x2]` is the mirror image of the store you already know: **ld**r **b**yte *reads* from `[x2]` into `w0`, where `strb` *wrote*. Notice the symmetry — load and store are the same idea pointed in opposite directions.

`cbz w0, hang` is "**c**ompare and **b**ranch if **z**ero": if the byte we just read is 0, jump to the halt loop. That zero is the whole trick of a C-style string — the text is just bytes in memory, and a single `0` byte on the end means "done." `.asciz` down in `.rodata` is what puts it there: it lays down your characters *and* tacks on that terminating zero automatically. Then `add x2, x2, #1` nudges the pointer forward one byte and we loop. Read, check, send, advance — that's printing a string at the rawest level there is.

And remember when I said other sections would appear "when they come up"? One just did — your text isn't code, it's read-only data, so it lives in `.rodata`. Add that line to `linker.ld`:

```ld
ENTRY(_start)
SECTIONS
{
    . = 0x40000000;
    .text   : { *(.text*) }
    .rodata : { *(.rodata*) }
}
```

Same build, same run as before:

```
zig cc -target aarch64-freestanding -nostdlib -Wl,-T,linker.ld -o kernel.elf boot.s
qemu-system-aarch64 -M virt -cpu cortex-a72 -nographic -kernel kernel.elf
```

You should get the full line, then it hangs as usual.

(One honest footnote for later: on *real* hardware you'd check the UART isn't busy before each byte — there's a status register with a "transmit buffer full" bit you'd poll. QEMU's UART never makes you wait, so we're skipping it. We'll add that the day we care about real metal.)

Run it — do you get the whole sentence?

That's the whole of "printing" understood from the metal up. Now method #2 — the debugger — and this is the one that flips you from "I hope it works" to "I can *watch* exactly what the CPU is doing." We're going to freeze your CPU before it runs a single instruction, then walk it forward by hand, one instruction at a time, watching registers change.

**The idea.** QEMU has a debug stub built in — a tiny server it exposes over a socket. A debugger connects to it and can freeze, step, and peek at registers and memory. Two flags switch it on:
- `-s` — open the stub on port 1234.
- `-S` (capital) — freeze the CPU at startup and wait. Nothing runs until the debugger says go.

**Terminal 1 — launch QEMU frozen:**
```
qemu-system-aarch64 -M virt -cpu cortex-a72 -nographic -s -S -kernel kernel.elf
```
It just sits there, silent. Correct — the CPU is paused at the very beginning, waiting for you.

**Terminal 2 — attach the debugger.** You already have `lldb` (it ships with the Xcode command-line tools), and since your Mac *is* aarch64 it speaks your target natively — no fragile cross-gdb headaches. (If `lldb` isn't found, run `xcode-select --install` once.)

```
lldb kernel.elf
(lldb) gdb-remote localhost:1234
```

You're connected to a frozen CPU. Look at it before anything has happened:
```
(lldb) register read pc
```
That's where execution is about to begin — your entry, not yet run. (If it doesn't read `0x40000000`, do `breakpoint set --name _start` then `continue` to land in your code.) Now walk it forward:

```
(lldb) si                  # ldr x1,=0x09000000  -> x1 = UART address
(lldb) register read x1
(lldb) si                  # ldr x2,=message     -> x2 = pointer to your text
(lldb) si                  # ldrb w0,[x2]        -> w0 = 'H' (0x48)
(lldb) register read x0
(lldb) si                  # cbz: w0 isn't zero, so it falls through
(lldb) si                  # strb w0,[x1]        -> 'H' hits the UART
```

After that last step, flip to Terminal 1 — your `H` is sitting there. You just *manually executed* a memory write to hardware. A few more `si` and you'll watch the loop swing back around for the next character: load, check, store, advance, repeat — the exact mechanism you wrote, now visible in slow motion. When you've seen enough, `continue` lets the rest of the string fly out at full speed.

**The payoff I promised.** That dangling question — which privilege level did we boot into? In Terminal 1, press `Ctrl-A` then `C` to drop into QEMU's monitor, and type `info registers`. It prints the CPU state and labels the current exception level outright. Read it off and tell me what you see — that number is the seed of everything an OS does about protection and isolation.

`quit` exits lldb; `Ctrl-C` in Terminal 1 stops QEMU.

Go play. If lldb grumbles on connect, paste exactly what it says and we'll sort it together.

