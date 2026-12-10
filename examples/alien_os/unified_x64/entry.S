/* AlienOS unified x86-64 kernel: Xen PVH 32-bit entry, the real-mode AP trampoline, the uniform 22-quadword
 * trap frame stubs (SWAPGS decided by the entry and exit CS), the SYSCALL entry with its SYSRETQ fast path
 * (non-canonical RCX falls back to IRETQ) and the fatal NMI/#MC paths. */

#include "unified.h"

.section .note.Xen,"a",@note
.balign 4
    .long 4, 4, 18           /* XEN_ELFNOTE_PHYS32_ENTRY */
    .asciz "Xen"
    .long boot32

/* ---- BSP: PVH entry in flat 32-bit protected mode, EBX = hvm_start_info ---- */
.section .text.boot,"ax",@progbits
.code32
.global boot32
boot32:
    cli
    cld
    lgdt %cs:boot_gdt_ptr
    ljmp $0x08, $1f
1:  mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    mov $bsp_boot_stack_top, %esp
    pushl $2                  /* known RFLAGS: AC=DF=IF=TF=NT=0, IOPL 0 */
    popfl
    cmp $0x1000, %ebx
    jb boot_reject
    cmp $(0x7000 - 64), %ebx
    jae boot_reject
    cmpl $0x336ec578, (%ebx)
    jne boot_reject
    mov %ebx, boot_info

    /* PML4[0] -> PDPT; PDPT[0] -> 1 GiB of global 2 MiB supervisor pages (demoted to 4 KiB W^X pages for the
     * kernel image by protect_kernel); PDPT[3] -> the uncached 3..4 GiB device window (virtio, IOAPIC, LAPIC). */
    xor %eax, %eax
    mov $kernel_pml4, %edi
    mov $(4 * 4096 / 4), %ecx
    rep stosl
    movl $(kernel_pdpt + 3), kernel_pml4
    movl $(kernel_pd + 3), kernel_pdpt
    movl $(kernel_pd_mmio + 3), kernel_pdpt + 24
    mov $kernel_pd, %edi
    mov $0x183, %eax          /* P | W | PS | G */
    mov $512, %ecx
2:  mov %eax, (%edi)
    add $0x200000, %eax
    add $8, %edi
    loop 2b
    mov $kernel_pd_mmio, %edi
    mov $0xc000009b, %eax     /* P | W | PWT | PCD | PS */
    mov $512, %ecx
3:  mov %eax, (%edi)
    add $0x200000, %eax
    add $8, %edi
    loop 3b
    call enter_long_mode32
    ljmp $0x18, $boot64

/* Shared by the BSP and every AP: PAE|PGE|OSFXSR|OSXMMEXCPT paging on the kernel tables, EFER.LME|NXE,
 * CR0 = PG|WP|NE|MP|PE with EM and TS clear (SSE enabled; cpu_init adds OSXSAVE/XCR0, SMEP/SMAP and PCID). */
enter_long_mode32:
    mov $0x6a0, %eax
    mov %eax, %cr4
    mov $kernel_pml4, %eax
    mov %eax, %cr3
    mov $0xc0000080, %ecx
    rdmsr
    or $0x900, %eax
    wrmsr
    mov %cr0, %eax
    and $0x9ffffff3, %eax     /* clear CD, NW, TS, EM */
    or $0x80010023, %eax      /* PG | WP | NE | MP | PE */
    mov %eax, %cr0
    ret

boot_reject:
    mov $boot_reject_msg, %esi
4:  mov $0x3fd, %dx
5:  in %dx, %al
    test $0x20, %al
    jz 5b
    lodsb
    test %al, %al
    jz 6f
    mov $0x3f8, %dx
    out %al, %dx
    jmp 4b
6:  cli
    hlt
    jmp 6b

.code64
boot64:
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    xor %eax, %eax
    mov %ax, %fs
    mov %ax, %gs
    lea kstack_top0(%rip), %rsp
    xor %ebp, %ebp
    call kernel_main
    ud2

/* AP long-mode entry: index the per-CPU kernel stack by the LAPIC id and enter ap_main(apic_id). */
.global ap64
ap64:
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    xor %eax, %eax
    mov %ax, %fs
    mov %ax, %gs
    movabs $0xfee00020, %rbx
    mov (%rbx), %edi
    shr $24, %edi
    cmp $4, %edi
    jae 7f
    lea kstacks(%rip), %rsp
    mov %edi, %eax
    inc %eax
    shl $14, %rax             /* 16 KiB per CPU */
    add %rax, %rsp
    xor %ebp, %ebp
    call ap_main
7:  cli
    hlt
    jmp 7b

/* ---- AP startup trampoline (SIPI vector 0x08, real mode at 0x0800:0000); APs start one at a time ---- */
.section .ap_tramp,"ax",@progbits
.code16
.global ap_tramp_start
ap_tramp_start:
    cli
    cld
    xor %ax, %ax
    mov %ax, %ds
    lgdtl ap_gdt_ptr
    mov %cr0, %eax
    or $1, %eax
    mov %eax, %cr0
    ljmpl $0x08, $ap_tramp32
.code32
ap_tramp32:
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    mov $ap_boot_stack_top, %esp
    pushl $2                  /* known RFLAGS on every AP */
    popfl
    call enter_long_mode32
    ljmp $0x18, $ap64
.balign 8
ap_gdt:
    .quad 0
    .quad 0x00cf9b000000ffff /* 08: 32-bit code (Accessed pre-set for the RX trampoline) */
    .quad 0x00cf93000000ffff /* 10: data */
    .quad 0x00af9b000000ffff /* 18: 64-bit code */
ap_gdt_end:
ap_gdt_ptr:
    .word ap_gdt_end - ap_gdt - 1
    .long ap_gdt

/* ---- Trap entry: every vector builds r15..rax, vector, error, rip, cs, rflags, rsp, ss ---- */
.section .text,"ax",@progbits
.code64
.macro ISR_NOERR vec
.global isr_\vec
isr_\vec:
    pushq $0
    pushq $\vec
    jmp trap_common
.endm
.macro ISR_ERR vec
.global isr_\vec
isr_\vec:
    pushq $\vec
    jmp trap_common
.endm

/* NMI (IST2) and #MC (IST3) are fatal: a lock-free, GS-independent shutdown that is safe even inside the
 * SWAPGS window of another entry stub. */
.global isr_2, isr_18
isr_2:
    mov $G_SHUTDOWN_PORT, %dx
    mov $G_SHUTDOWN_NMI, %ax
    outw %ax, %dx
    cli
1:  hlt
    jmp 1b
isr_18:
    mov $G_SHUTDOWN_PORT, %dx
    mov $0x2001, %ax
    outw %ax, %dx
    cli
2:  hlt
    jmp 2b

/* #DB (IST4): a single-step trap raised on the first SYSCALL instruction (user TF=1, FMASK cleared TF) arrives
 * in Ring 0 before SWAPGS. Return to the entry stub untouched; the user's TF comes back with SYSRET and the
 * next user instruction raises an ordinary Ring-3 #DB. */
.global isr_1
isr_1:
    push %rax
    lea syscall_entry(%rip), %rax
    cmp %rax, 8(%rsp)
    pop %rax
    jne 3f
    testb $3, 8(%rsp)
    jnz 3f
    iretq
3:  pushq $0
    pushq $1
    jmp trap_common

ISR_NOERR 0
ISR_NOERR 3
ISR_NOERR 4
ISR_NOERR 5
ISR_NOERR 6
ISR_NOERR 7
ISR_ERR 8
ISR_NOERR 9
ISR_ERR 10
ISR_ERR 11
ISR_ERR 12
ISR_ERR 13
ISR_ERR 14
ISR_NOERR 15
ISR_NOERR 16
ISR_ERR 17
ISR_NOERR 19
ISR_NOERR 20
ISR_ERR 21
ISR_NOERR 48
ISR_NOERR 64
ISR_NOERR 65
ISR_NOERR 80
ISR_NOERR 81
ISR_NOERR 82
ISR_NOERR 83
ISR_NOERR 255
.global isr_other
isr_other:
    pushq $0
    pushq $256
    jmp trap_common

/* The entry CS decides SWAPGS on the way in; the (possibly rewritten) frame's CS decides it on the way out,
 * so a switch between a Ring-3 domain and the CPU's Ring-0 idle context keeps GS consistent. */
trap_common:
    testb $3, 24(%rsp)
    jz 1f
    swapgs
1:  push %rax
    push %rbx
    push %rcx
    push %rdx
    push %rsi
    push %rdi
    push %rbp
    push %r8
    push %r9
    push %r10
    push %r11
    push %r12
    push %r13
    push %r14
    push %r15
    pushfq
    andq $~(1 << 18), (%rsp)  /* RFLAGS.AC clear in Ring 0 (SMAP) */
    popfq
    cld
    mov %rsp, %rdi
    call trap_dispatch
trap_return:
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %r11
    pop %r10
    pop %r9
    pop %r8
    pop %rbp
    pop %rdi
    pop %rsi
    pop %rdx
    pop %rcx
    pop %rbx
    pop %rax
    add $16, %rsp
    testb $3, 8(%rsp)
    jz 2f
    swapgs
2:  iretq

/* ---- SYSCALL: gs:16 = per-CPU kernel stack top, gs:24 = user RSP scratch. The stub builds the same trap
 * frame (RIP = RCX, RFLAGS = R11, CS/SS = user selectors, vector 0x80). syscall_dispatch returns 1 only when the
 * same domain resumes with a validated user return state; the stub re-checks RCX canonicality before SYSRETQ
 * (CVE-2012-0217) and otherwise returns through IRETQ (domain switch, block or exit). */
.global syscall_entry
syscall_entry:
    swapgs
    mov %rsp, %gs:24
    mov %gs:16, %rsp
    pushq $USEL_DATA
    pushq %gs:24
    pushq %r11
    pushq $USEL_CODE
    pushq %rcx
    pushq $0
    pushq $VEC_SYSCALL
    push %rax
    push %rbx
    push %rcx
    push %rdx
    push %rsi
    push %rdi
    push %rbp
    push %r8
    push %r9
    push %r10
    push %r11
    push %r12
    push %r13
    push %r14
    push %r15
    cld
    mov %rsp, %rdi
    call syscall_dispatch
    test %eax, %eax
    jz trap_return
    mov (8 * F_RIP)(%rsp), %rax
    shr $47, %rax
    jnz trap_return           /* non-canonical or kernel-half RIP: never SYSRET */
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %r11
    pop %r10
    pop %r9
    pop %r8
    pop %rbp
    pop %rdi
    pop %rsi
    pop %rdx
    pop %rcx
    pop %rbx
    pop %rax
    add $16, %rsp
    mov (%rsp), %rcx          /* RIP */
    mov 16(%rsp), %r11        /* RFLAGS */
    mov 24(%rsp), %rsp        /* user RSP */
    swapgs
    sysretq

/* XSAVE/XRSTOR (or FXSAVE/FXRSTOR) of one 64-byte aligned per-domain area; mode 1 = XSAVE, 0 = FXSAVE. */
.global fpu_save_area, fpu_restore_area
fpu_save_area:
    test %esi, %esi
    jz 1f
    mov $-1, %eax
    mov $-1, %edx
    xsave64 (%rdi)
    ret
1:  fxsave64 (%rdi)
    ret
fpu_restore_area:
    test %esi, %esi
    jz 1f
    mov $-1, %eax
    mov $-1, %edx
    xrstor64 (%rdi)
    ret
1:  fxrstor64 (%rdi)
    ret

.section .data,"aw",@progbits
.balign 8
boot_gdt:
    .quad 0
    .quad 0x00cf9a000000ffff
    .quad 0x00cf92000000ffff
    .quad 0x00af9a000000ffff
boot_gdt_end:
boot_gdt_ptr:
    .word boot_gdt_end - boot_gdt - 1
    .long boot_gdt
.global boot_info
boot_info: .long 0
boot_reject_msg: .asciz "AlienOS unified: bad PVH boot info\n"

.section .bss,"aw",@nobits
.balign 4096
.global kernel_pml4, kernel_pdpt, kernel_pd, kernel_pd_mmio
kernel_pml4: .skip 4096
kernel_pdpt: .skip 4096
kernel_pd: .skip 4096
kernel_pd_mmio: .skip 4096
.balign 16
.skip 1024
bsp_boot_stack_top:
.balign 16
.skip 1024
ap_boot_stack_top:
.balign 4096
.global kstacks, kstack_top0
kstacks:
    .skip 16384
kstack_top0:
    .skip 16384 * 3
.section .note.GNU-stack,"",@progbits
