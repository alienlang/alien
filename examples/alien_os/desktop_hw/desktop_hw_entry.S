/* examples/alien_os/desktop_hw/desktop_hw_entry.S -- Bare-metal 64-bit KVM guest entry */
.section .text.boot, "ax"
.global _start
.extern guest_main
.extern __bss_start
.extern __bss_end

_start:
    cli
    movq $0x00080000, %rsp
    /* Zero .bss */
    leaq __bss_start(%rip), %rdi
    leaq __bss_end(%rip), %rcx
    subq %rdi, %rcx
    xorl %eax, %eax
    rep stosb
    /* Run bare-metal guest desktop scenarios */
    call guest_main
    /* Clean VMM shutdown via port 0x604 */
    movw $0x604, %dx
    movw $0x2000, %ax
    outw %ax, %dx
1:
    hlt
    jmp 1b
