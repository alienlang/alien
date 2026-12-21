/* AlienOS SMP + VirtIO-Net guest: Xen PVH 32-bit entry, the real-mode AP startup trampoline, the
 * uniform 22-quadword trap frame stubs (with SWAPGS for Ring-3 entries) and the Ring-3 domain code.
 * Flag discipline: the BSP and every AP load RFLAGS = 2 (AC, DF, IF, TF, NT and IOPL clear) as soon as they have
 * a stack, and every trap stub clears RFLAGS.AC and DF before any Ring-0 C code runs, so a Ring-3 domain that sets
 * them (u_spin and u_count do, on purpose) can never leak them into the kernel. */

#include "smp_net.h"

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
    cmp $0x1000, %ebx         /* start_info must lie in [0x1000, 0x7000 - 64): page 0 is never trusted */
    jb boot_reject
    cmp $(0x7000 - 64), %ebx
    jae boot_reject
    cmpl $0x336ec578, (%ebx)
    jne boot_reject
    mov %ebx, boot_info

    /* Kernel tables: PML4[0] -> PDPT; PDPT[0] -> 1 GiB of global 2 MiB supervisor pages;
     * PDPT[3] -> the uncached 3..4 GiB device window (virtio-mmio, LAPIC). */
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

/* Shared by the BSP and every AP: PAE+PGE paging on the kernel tables, EFER.LME|NXE, CR0.PG|WP|TS|MP. */
enter_long_mode32:
    mov $0xa0, %eax
    mov %eax, %cr4
    mov $kernel_pml4, %eax
    mov %eax, %cr3
    mov $0xc0000080, %ecx
    rdmsr
    and $~1, %eax            /* SCE stays disabled: this kernel has no SYSCALL entry. */
    or $0x900, %eax
    wrmsr
    mov %cr0, %eax
    and $0x9fffffff, %eax
    or $0x8001002b, %eax      /* PG | WP | NE | TS | MP | PE (trap Ring-3 x87/SSE) */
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

/* ---- AP startup trampoline: SIPI vector 0x08 starts it in real mode at 0x0800:0000 ----
 * Every AP uses the one ap_boot_stack_top in .bss (for the call to enter_long_mode32) until ap64 switches
 * to its own kernel stack, keeping the trampoline page strictly read/execute. Safe because smp_boot starts
 * APs one at a time and waits for percpu[c].online before sending the next INIT/SIPI. */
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
    pushl $2                  /* known RFLAGS on every AP, independent of its INIT state */
    popfl
    call enter_long_mode32
    ljmp $0x18, $ap64
.balign 8
ap_gdt:
    .quad 0
    .quad 0x00cf9b000000ffff /* 08: 32-bit code (Accessed pre-set for RX trampoline) */
    .quad 0x00cf93000000ffff /* 10: data (Accessed pre-set) */
    .quad 0x00af9b000000ffff /* 18: 64-bit code (Accessed pre-set for CR0.WP + RX) */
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

/* NMIs are fatal for this guest. A dedicated IST and a lock-free, GS-independent shutdown
 * path are safe even when one interrupts the common stub during a SWAPGS transition. */
.global isr_2
isr_2:
    mov $G_SHUTDOWN_PORT, %dx
    mov $G_SHUTDOWN_NMI, %ax
    outw %ax, %dx
    cli
1:  hlt
    jmp 1b

ISR_NOERR 0
ISR_NOERR 1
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
ISR_NOERR 18
ISR_NOERR 19
ISR_NOERR 20
ISR_ERR 21
ISR_NOERR 22
ISR_NOERR 23
ISR_NOERR 24
ISR_NOERR 25
ISR_NOERR 26
ISR_NOERR 27
ISR_NOERR 28
ISR_ERR 29                   /* #VC pushes an error code: a dedicated stub keeps the frame layout exact */
ISR_ERR 30                   /* #SX pushes an error code */
ISR_NOERR 31
ISR_NOERR 48
ISR_NOERR 64
ISR_NOERR 65
ISR_NOERR 255
.global isr_other
isr_other:
    pushq $0
    pushq $256
    jmp trap_common

/* The entry CS decides SWAPGS on the way in; the (possibly rewritten) frame's CS decides it on the way out,
 * so a tick that switches between a Ring-3 domain and the CPU's Ring-0 idle context keeps GS consistent. */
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
    andq $~(1 << 18), (%rsp)  /* Clear RFLAGS.AC before Ring-0 execution (SMAP hygiene). */
    popfq
    cld
    mov %rsp, %rdi
    call trap_dispatch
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

/* ---- Ring-3 domain code: one shared read/execute page mapped at U_CODE in every domain ----
 * u_spin and u_count first set RFLAGS.DF and RFLAGS.AC (both are writable at CPL 3; CR0.AM is clear, so AC only
 * matters to SMAP in Ring 0). Every timer tick that interrupts them therefore enters the kernel with both set,
 * which the sched command uses to prove the trap stubs clear them before C code runs. */
.macro DIRTY_FLAGS
    std
    pushfq
    orq $(1 << 18), (%rsp)
    popfq
.endm
.section .user_text,"ax",@progbits
.balign 4096
.global user_code_start, u_spin, u_count, u_probe, u_dirty_ud, u_dirty_pf, u_dirty_gp, u_umip, user_code_end
user_code_start:
u_spin:                      /* never yields: only the LAPIC timer can take the CPU away */
    DIRTY_FLAGS
1:  jmp 1b
.balign 16
u_count:                     /* work counter in the private data page */
    DIRTY_FLAGS
.balign 16                   /* the counting loop keeps its 16-byte alignment */
2:  incq 0x40002000
    jmp 2b
.balign 16
u_probe:                     /* reads the shared page through the TLB, records the value, counts */
    mov 0x40003000, %rax
    mov %rax, 0x40002008
    incq 0x40002000
    jmp u_probe
/* `witness` domains: three set DF and AC and then fault (#UD, #PF on the unmapped shared page, #GP from a CPL-3
 * HLT), so each fault enters the kernel with both flags set; u_umip runs SGDT, which raises #GP when CR4.UMIP is
 * set and otherwise stores the GDTR into the private data page and reaches the ud2 (#UD). */
.balign 16
u_dirty_ud:
    DIRTY_FLAGS
    ud2
.balign 16
u_dirty_pf:
    DIRTY_FLAGS
    mov 0x40003000, %rax
    ud2
.balign 16
u_dirty_gp:
    DIRTY_FLAGS
    hlt
    ud2
.balign 16
u_umip:
    sgdt 0x40002010
    ud2
.balign 16
user_code_end:
.balign 4096

.section .rodata,"a",@progbits
.balign 8
.global isr_exc_tbl, isr_misc_tbl, kboot_syms, kboot_uvas
isr_exc_tbl:
    .quad isr_0, isr_1, isr_2, isr_3, isr_4, isr_5, isr_6, isr_7
    .quad isr_8, isr_9, isr_10, isr_11, isr_12, isr_13, isr_14, isr_15
    .quad isr_16, isr_17, isr_18, isr_19, isr_20, isr_21, isr_22, isr_23
    .quad isr_24, isr_25, isr_26, isr_27, isr_28, isr_29, isr_30, isr_31
isr_misc_tbl:
    .quad isr_other, isr_48, isr_64, isr_65, isr_255
kboot_syms:
    .quad __kernel_text_start, __kernel_text_end, __kernel_ro_end
    .quad __alien_leaves_vma, __alien_leaves_end
    .quad kernel_pml4, kernel_pdpt, kernel_pd, kernel_pd_mmio, user_code_start
kboot_uvas:
    .quad 0x40000000 + (u_spin - user_code_start)
    .quad 0x40000000 + (u_count - user_code_start)
    .quad 0x40000000 + (u_probe - user_code_start)
    .quad 0x40000000 + (u_dirty_ud - user_code_start)
    .quad 0x40000000 + (u_dirty_pf - user_code_start)
    .quad 0x40000000 + (u_dirty_gp - user_code_start)
    .quad 0x40000000 + (u_umip - user_code_start)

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
boot_reject_msg: .asciz "AlienOS smp-net: bad PVH boot info\n"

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
