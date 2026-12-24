/* Multiboot2 i386 entry and Xen PVH physical (32-bit) entry for the same ELF. */
.section .multiboot2,"a",@progbits
.balign 8
mb2_start:
    .long 0xe85250d6, 0, mb2_end - mb2_start
    .long -(0xe85250d6 + mb2_end - mb2_start)
    .short 3, 0              /* entry address */
    .long 12, boot32
    .balign 8, 0
    .short 0, 0              /* end */
    .long 8
mb2_end:

.section .note.Xen,"a",@note
.balign 4
    .long 4, 4, 18           /* XEN_ELFNOTE_PHYS32_ENTRY */
    .asciz "Xen"
    .long boot32

.section .text.boot,"ax",@progbits
.code32
.global boot32
boot32:
    cli
    cld
    mov %eax, %esi            /* Keep the loader's EAX; AX is reused for selectors. */
    lgdt %cs:gdt_ptr          /* Entry has a flat readable CS; do not depend on loader DS. */
    ljmp $0x08, $boot32_flat
boot32_flat:
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    mov $stack_top, %esp
    pushl $2                 /* Do not inherit AC, DF, TF, NT or IOPL from the loader. */
    popfl

    /* Multiboot2 loaders set EAX=0x36d76289. A PVH loader instead passes EBX = the
     * physical address of hvm_start_info, which must start with magic 0x336ec578 and
     * lie inside the 8 MiB identity map that kernel_main later parses it through. */
    cmp $0x36d76289, %esi
    je 3f
    test %ebx, %ebx
    jz boot_reject
    cmp $(0x800000 - 64), %ebx
    jae boot_reject
    cmpl $0x336ec578, (%ebx)
    jne boot_reject
    mov $0x336ec578, %esi
3:  mov %esi, boot_magic
    mov %ebx, boot_info

    /* Initialize the six control pages, including all unused PTEs. Do not fault in
     * the inactive domain frames or the unused portions of either stack on boot. */
    xor %eax, %eax
    mov $pml4, %edi
    mov $(6 * 4096 / 4), %ecx
    rep stosl

    /* Only the dedicated Ring-3 alias and its upper levels have U/S=1. */
    movl $(pdpt + 7), pml4
    movl $(pd_low + 3), pdpt
    movl $(pd_user + 7), pdpt + 8
    movl $(pd_mmio + 3), pdpt + 24
    movl $(user_pt + 7), pd_user
    mov $pd_low, %edi
    mov $0x83, %eax
    mov $4, %ecx             /* 8 MiB identity-mapped supervisor RAM. */
1:  mov %eax, (%edi)
    add $0x200000, %eax
    add $8, %edi
    loop 1b
    mov $pd_mmio, %edi
    mov $0xc000009b, %eax     /* Supervisor, uncached 3-4 GiB MMIO aperture. */
    mov $512, %ecx
2:  mov %eax, (%edi)
    add $0x200000, %eax
    add $8, %edi
    loop 2b

    mov $0x20, %eax           /* Four-level PAE paging, no inherited LA57. */
    mov %eax, %cr4
    mov $pml4, %eax
    mov %eax, %cr3
    mov $0xc0000080, %ecx
    xor %edx, %edx
    mov $0x100, %eax          /* EFER.LME */
    wrmsr
    mov %cr0, %eax
    and $0x9fffffff, %eax     /* Allow caching even if the loader left CD/NW set. */
    or $0x80010001, %eax      /* PG, WP, PE */
    mov %eax, %cr0
    ljmp $0x18, $boot64

.code64
boot64:
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    xor %eax, %eax
    mov %ax, %fs
    mov %ax, %gs
    mov $stack_top, %esp
    pushq $2                 /* Normalize 64-bit RFLAGS before entering C on all boot paths. */
    popfq
    xor %ebp, %ebp
    call kernel_main
    jmp isr_bad

/* No supported boot protocol: report on COM1 without a stack or paging, then stop. */
.code32
boot_reject:
    mov $boot_reject_msg, %esi
1:  mov $0x3fd, %dx
2:  in %dx, %al
    test $0x20, %al
    jz 2b
    lodsb
    test %al, %al
    jz 3f
    mov $0x3f8, %dx
    out %al, %dx
    jmp 1b
3:  cli
    hlt
    jmp 3b
.code64

/* Calls user code at its private read/execute alias, resuming only after a verified user fault.
 * Its content is a fixed probe, not user-supplied instructions. SysV callee-saved registers stay
 * on the shell stack; clear all incoming general-purpose registers before entering the probe. */
.global enter_probe
enter_probe:
    push %rbx
    push %rbp
    push %r12
    push %r13
    push %r14
    push %r15
    mov %rsp, probe_resume_sp(%rip)
    jmp boot_probe_enter     /* Six saves preserve SysV alignment for this noreturn tail jump. */

/* Loads an unusable kernel stack and pushes, so `kfault` can exercise the IST paths. */
.global kernel_stack_fault
kernel_stack_fault:
    mov %rdi, %rsp
    push %rax
    ud2

/* Every exception owns a vector stub. Add a synthetic error word only where
 * the CPU doesn't push one, including for the reserved vectors. */
.macro boot_isr vector
.pushsection .rodata,"a",@progbits
    .quad isr_\vector
.popsection
isr_\vector:
.if (\vector != 8) && (\vector != 10) && (\vector != 11) && (\vector != 12) && (\vector != 13) && (\vector != 14) && (\vector != 17) && (\vector != 21) && (\vector != 29) && (\vector != 30)
    pushq $0
.endif
    pushq $\vector
    jmp trap
.endm
.pushsection .rodata,"a",@progbits
.balign 8
.global boot_exception_vectors
boot_exception_vectors:
.popsection
/* Keep trap within short-jump range of all stubs, in IDT order. */
.irp v,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
boot_isr \v
.endr
trap:
    mov %rsp, %rbx           /* Preserve frame and early CR2 snapshot across boot_entry_clac. */
    mov %cr2, %rbp
    jmp trap_dispatch
.irp v,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
boot_isr \v
.endr

/* Unlike a returning hw-isr, this path never resumes the interrupted context.
 * CPL0 traps panic; user and probe faults restore the saved kernel registers. */
.global isr_bad
isr_bad:
    xor %ebx, %ebx           /* No vector frame, including unexpected return from kernel_main. */
trap_dispatch:
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    pushfq                   /* Clear access override without requiring CPUID.SMAP/STAC. */
    andq $~(1 << 18), (%rsp)
    popfq
    cld
    and $-16, %rsp
    call boot_entry_clac
    test %rbx, %rbx
    jz 1f
    mov 0(%rbx), %rdi        /* vector */
    mov 8(%rbx), %rsi        /* hardware error word, or zero */
    mov 24(%rbx), %rdx       /* saved CS (RPL indicates origin) */
    mov %rbp, %rcx
    mov 16(%rbx), %r8        /* saved RIP */
    mov 32(%rbx), %r9        /* saved RFLAGS (for live Ring-3 AC/DF witness) */
    jmp 2f
1:  mov $-1, %rdi
    xor %esi, %esi
    xor %edx, %edx
    xor %ecx, %ecx
    xor %r8d, %r8d
    xor %r9d, %r9d
2:  call kernel_fault
    test %eax, %eax
    jnz os_leave_user
    xor %eax, %eax
    mov %ax, %fs
    mov %ax, %gs
    mov probe_resume_sp(%rip), %rsp
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbp
    pop %rbx
    ret

#include "user_images.S"

.section .data,"aw",@progbits
.balign 8
gdt:
    .quad 0
    .quad 0x00cf9a000000ffff /* 08: bootstrap 32-bit code */
    .quad 0x00cf92000000ffff /* 10: Ring 0 data */
    .quad 0x00af9a000000ffff /* 18: Ring 0 long code */
    .quad 0x00cf92000000ffff /* 20: Ring 0 data, SYSCALL CS+8 */
    .quad 0x00cff2000000ffff /* 28: Ring 3 data, SYSRET STAR+8 */
    .quad 0x00affa000000ffff /* 30: Ring 3 long code, SYSRET STAR+16 */
.global tss_descriptor
tss_descriptor:
    .if (tss_descriptor - gdt) != 0x38
    .error "TSS selector must match LTR"
    .endif
    .quad 0, 0              /* 38: 64-bit TSS, filled once by kernel_main. */
gdt_end:
gdt_ptr:
    .word gdt_end - gdt - 1
    .long gdt
.global boot_magic, boot_info
boot_magic: .long 0         /* Multiboot2 EAX magic or the PVH start_info magic. */
boot_info:  .long 0         /* Multiboot2 information or PVH hvm_start_info address. */
boot_reject_msg: .asciz "AlienOS: bad boot info\n"

.section .bss,"aw",@nobits
.balign 4096
.global pml4, pd_low, pd_mmio
pml4:       .skip 4096
pdpt:       .skip 4096
pd_low:     .skip 4096
pd_user:    .skip 4096
pd_mmio:    .skip 4096
.global user_pt
user_pt:    .skip 4096
stack:      .skip 16384
stack_top:
probe_resume_sp: .skip 8

.section .bss.cold,"aw",@nobits
.balign 4096
exception_stack: .skip 16384
.global exception_stack_top
exception_stack_top:
pf_ist_stack: .skip 16384     /* IST1: #PF, including a fault on the CPL0 stack itself. */
.global pf_ist_top
pf_ist_top:
df_ist_stack: .skip 4096      /* IST2: #DF never shares a stack with the fault it reports. */
.global df_ist_top
df_ist_top:
db_ist_stack: .skip 4096      /* IST3: #DB can arrive before SYSCALL switches off user RSP. */
.global db_ist_top
db_ist_top:
nmi_ist_stack: .skip 4096
.global nmi_ist_top
nmi_ist_top:
mc_ist_stack: .skip 4096
.global mc_ist_top
mc_ist_top:
.section .note.GNU-stack,"",@progbits
