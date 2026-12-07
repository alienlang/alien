/* AlienOS multi-domain /dev/kvm benchmark: shared Ring-0 entry stubs and Ring-3 domain code.
 * Every arm (Typed Alien-S kernel, bare-metal C -O3 kernel, null-handler floor) runs this identical
 * code; only the handler addresses in the descriptors differ. Each vCPU has its own copy (its own
 * LSTAR, IDT, TSS and per-CPU block), so the stubs use absolute per-CPU addresses and no GS.
 * Trap entry, frame-zero publication and interrupt completion live here. The handlers own policy
 * (capability checks, IPC rings, frame allocation, MMIO driver, IPI protocol). Handler ABI: up to
 * six words in rdi, rsi, rdx, rcx, r8, r9. */
#include "kvm_md.h"

/* User context save into the TCB in %r8 (user rsp already saved in %r10, %rsp is on the kernel stack). */
.macro SAVE_USER
    mov %r10, T_RSP(%r8)
    mov %rcx, T_RIP(%r8)
    mov %r11, T_RFL(%r8)
    mov %rbx, T_RBX(%r8)
    mov %rbp, T_RBP(%r8)
    mov %r12, T_R12(%r8)
    mov %r13, T_R13(%r8)
    mov %r14, T_R14(%r8)
    mov %r15, T_R15(%r8)
.endm

/* Loads the six ABI words of the descriptor in %r10 (w0/w1 only without KIND_USER) and calls it. */
.macro CALL_DESC
    mov D_W2(%r10), %rdx
    mov D_W3(%r10), %rcx
    mov D_W4(%r10), %r8
    mov D_W5(%r10), %r9
    testl $KIND_USER, D_KIND(%r10)
    jnz 77f
    mov D_W0(%r10), %rdi
    mov D_W1(%r10), %rsi
77:
    call *D_FN(%r10)
.endm

/* Both unsigned RIP bounds imply canonicality. RSP may equal the mapped stack's top.
 * Inputs: RIP/flags/RSP in rcx/r11/r8 and the kernel-owned TCB in r10. */
.macro CHECK_USER_CONTEXT c, flags
    lea -U_CODE(%rcx), %r9
    cmp $8192, %r9
    jae kmd_badret\c
    mov T_ERSP(%r10), %r9
    sub %r8, %r9
    cmp $4096, %r9
    ja kmd_badret\c
    test $~\flags, %r11
    jnz kmd_badret\c
    test $2, %r11b
    jz kmd_badret\c
.endm

/* SYSRET derives fixed Ring-3 selectors from STAR; there are no user-supplied selectors. */
.macro CHECK_SYSRET c
    mov T_RIP(%r10), %rcx
    mov T_RFL(%r10), %r11
    mov T_RSP(%r10), %r8
    CHECK_USER_CONTEXT \c, USER_RFLAGS_SYSRET
.endm

/* Only CPU-generated supervisor frames take the Ring-0 branch; all user frames use exact selectors. */
.macro CHECK_IRET c, pc, rip, cs, rfl, usp, ss
    testb $3, \cs(%rsp)
    jz 78f
    mov \rip(%rsp), %rcx
    cmpq $USER_CS64, \cs(%rsp)
    jne kmd_badret\c
    cmpq $USER_SS, \ss(%rsp)
    jne kmd_badret\c
    mov \rfl(%rsp), %r11
    mov \usp(%rsp), %r8
    mov \pc+PC_CUR, %r10
    CHECK_USER_CONTEXT \c, USER_RFLAGS
78:
.endm

/* Drops every TLB entry of the previous run (all PCIDs, global pages too) by toggling CR4.PGE. */
.macro FLUSH_ALL_TLB
    mov %cr4, %rax
    mov %rax, %rcx
    btr $7, %rcx
    mov %rcx, %cr4
    mov %rax, %cr4
.endm

.macro PUSH_ALL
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
.endm

.macro POP_ALL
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
.endm

/* Offsets into the exception frame after PUSH_ALL (vector and error code pushed by the vector stub). */
#define F_VEC 120
#define F_ERR 128
#define F_RIP 136
#define F_CS 144
#define F_RFL 152
#define F_RSP 160
#define F_SS 168

/* Refuse a "reserved frame" outside the bitmap-managed pool or not page aligned before any store:
 * a buggy handler result must never make the continuation zero or map kernel memory. Clobbers rcx. */
.macro CHECK_FRAME reg, fail
    lea -(G_POOL + POOL_STATIC_FRAMES * 4096)(\reg), %rcx
    cmp $((POOL_FRAMES - POOL_STATIC_FRAMES) * 4096), %rcx
    jae \fail
    test $0xfff, %ecx
    jnz \fail
.endm

/* Zero one validated reserved frame, then encode its present PTE. WB x86 stores are seen in order.
 * Input: PA in r8, RAM relocation base in r9 (zero in the guest). Output: encoded PTE in r8. */
.macro ZERO_PTE
    lea (%r8,%r9), %rdi
    mov $512, %ecx
    xor %eax, %eax
    rep stosq
    or $0x267, %r8
    bts $63, %r8
.endm

/* Dedicated architectural exception stub (0..31): unconditional cld; clac first, then error/vector. */
.macro KMD_ISR c, v
.pushsection .rodata,"a",@progbits
    .quad kmd_exc\c\()_\v
.popsection
    .p2align 4
kmd_exc\c\()_\v:
    cld
    clac
.if (\v == 8) | (\v == 10) | (\v == 11) | (\v == 12) | (\v == 13) | (\v == 14) | (\v == 17) | (\v == 21) | (\v == 29) | (\v == 30)
.else
    pushq $0
.endif
    pushq $\v
    jmp kmd_exc_common\c
.endm

.macro CPU_STUBS c, pc, kstack
    .text
    .p2align 6
    .globl kmd_kstart\c
/* Boot into Ring 3: rdi = TCB, rsi = iterations (kept in rsi for the user loop). */
kmd_kstart\c:
    clac
    cld
    mov $\kstack, %rsp
    FLUSH_ALL_TLB
    mov %rdi, \pc+PC_CUR
    mov T_CR3(%rdi), %rax
    mov %rax, %cr3
    mov %rdi, %r10
    mov T_RBX(%r10), %rbx
    mov T_RBP(%r10), %rbp
    mov T_R12(%r10), %r12
    mov T_R13(%r10), %r13
    mov T_R14(%r10), %r14
    mov T_R15(%r10), %r15
    CHECK_SYSRET \c
    movq $\kstack, \pc+PC_SAVED_RSP
    mov %r8, %rsp
    xor %eax, %eax
    xor %edi, %edi
    xor %edx, %edx
    xor %r8d, %r8d
    xor %r9d, %r9d
    xor %r10d, %r10d
    sysretq

    .p2align 6
    .globl kmd_sc\c
/* SYSCALL entry: rax = number, rdi/rsi = arguments; rcx/r11 = user rip/rflags.
 * IA32_FMASK atomically clears TF|IF|DF|IOPL|NT|RF|AC before instruction 0. Load and consume the
 * single-use kernel RSP before any stack use, and capture raw CPL0 RFLAGS before any cld/clac. */
kmd_sc\c:
    mov %rsp, %r10
    mov \pc+PC_SAVED_RSP, %rsp
    test %rsp, %rsp
    jz kmd_sc_nosaved\c
    movq $0, \pc+PC_SAVED_RSP
    cmpq $0, \pc+PC_WITNESS_RFL
    jne kmd_sc_cap_rfl\c
kmd_sc_after_rfl\c:
    cmp $NSYS, %rax
    jae kmd_exit\c
    mov \pc+PC_CUR, %r8
    SAVE_USER
    mov T_KTAB(%r8), %r10
    shl $6, %eax
    add %rax, %r10
    mov %r10, \pc+PC_DESC
    mov %rdi, \pc+PC_ARG0
    CALL_DESC
    mov \pc+PC_DESC, %r10
    movzbl D_KIND(%r10), %ecx
    cmp $K_SWITCH, %ecx
    je kmd_switch\c
    cmp $K_INVLPG_ARG, %ecx
    je kmd_invarg\c
    cmp $K_INVLPG_FIX, %ecx
    je kmd_invfix\c
    cmp $K_SMP_REPLY, %ecx
    je kmd_smp_reply\c
kmd_retcur\c:
    mov \pc+PC_CUR, %r10
/* Return to the TCB with rax, optional IPC status in rdx, and its boot handle in rsi. */
kmd_ret\c:
    xor %edx, %edx
kmd_retstatus\c:
    mov T_RBX(%r10), %rbx
    mov T_RBP(%r10), %rbp
    mov T_R12(%r10), %r12
    mov T_R13(%r10), %r13
    mov T_R14(%r10), %r14
    mov T_R15(%r10), %r15
    CHECK_SYSRET \c
    movq $\kstack, \pc+PC_SAVED_RSP
    mov %r8, %rsp
    xor %edi, %edi
    mov T_CAP0(%r10), %rsi
    xor %r8d, %r8d
    xor %r9d, %r9d
    xor %r10d, %r10d
    sysretq

kmd_sc_cap_rfl\c:
    pushfq
    popq %r9
    mov %r9, \pc+PC_ENTRY_RFL
    mov %r11, \pc+PC_TRAP_RFL
    xor %r9d, %r9d
    jmp kmd_sc_after_rfl\c

/* Single-use RSP was already consumed: allow only a Ring-0 rt_prim_oob trap from the Alien-S RX image. */
kmd_sc_nosaved\c:
    mov $\kstack, %rsp
    cmp $SYS_ALIEN_TRAP, %rax
    jne kmd_badret\c
    lea -G_AOS(%rcx), %r9
    cmp $(G_AOS_HI - G_AOS), %r9
    jae kmd_badret\c
    xor %r9d, %r9d
    jmp kmd_exit\c

/* IPC: only an accepted send switches CR3. Status never shares the payload register. */
kmd_switch\c:
    test %rax, %rax
    jnz kmd_ipc_status\c
    mov \pc+PC_CUR, %r10
    mov T_SWTCB(%r10), %r10
    mov %r10, \pc+PC_CUR
    mov T_CR3(%r10), %rax
    mov %rax, %cr3
    mov T_RECV(%r10), %r10
    mov D_W2(%r10), %r12
    CALL_DESC
    mov %rax, %rdx
    test %rax, %rax
    jnz 1f
    mov EP_RESULT(%r12), %rax
1:  mov \pc+PC_CUR, %r10
    jmp kmd_retstatus\c

kmd_smp_reply\c:
    test %rax, %rax
    jnz kmd_ipc_status\c
    mov D_W2(%r10), %r8
    mov (512 + CH_RESULT)(%r8), %rax
    jmp kmd_retcur\c
kmd_ipc_status\c:
    mov %rax, %rdx
    mov \pc+PC_CUR, %r10
    jmp kmd_retstatus\c

kmd_invarg\c:
    test %rax, %rax
    js kmd_retcur\c
    mov \pc+PC_ARG0, %rcx
    invlpg (%rcx)
    jmp kmd_retcur\c

kmd_invfix\c:
    mov $U_SHOOT, %ecx
    invlpg (%rcx)
    jmp kmd_retcur\c

/* Exit to the VMM (KVM_EXIT_IO); the VMM reads every register and never resumes this run. rcx still holds
 * the rip after the SYSCALL, so the VMM can tell a Ring-0 trap (inside the kernel image) from Ring 3. */
kmd_exit\c:
    out %al, $EXIT_PORT
    jmp kmd_exit\c

kmd_badret\c:
    mov $X_BADRET, %eax
    out %al, $EXIT_PORT
    jmp kmd_badret\c

/* Exception vectors 0..31: each stub begins with unconditional cld; clac and records its address
 * in kmd_exc_vectors\c. */
.pushsection .rodata,"a",@progbits
    .balign 8
    .globl kmd_exc_vectors\c
kmd_exc_vectors\c:
.popsection
    .p2align 4
    .globl kmd_exc\c
kmd_exc\c:
    .irp v,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
    KMD_ISR \c, \v
    .endr

kmd_exc_common\c:
    PUSH_ALL
    cmpq $USER_CS64, F_CS(%rsp)
    jne kmd_fatal\c
    cmpq $0, \pc+PC_WITNESS_RFL
    jne kmd_exc_cap_rfl\c
kmd_exc_after_rfl\c:
    mov $0x10, %ecx
    mov %cx, %ds
    mov %cx, %es
    mov %cx, %ss
    mov \pc+PC_SAVED_RSP, %rcx
    test %rcx, %rcx
    jz kmd_fatal\c
    movq $0, \pc+PC_SAVED_RSP
    mov \pc+PC_CUR, %r10
    mov T_FAULT(%r10), %r10
    test %r10, %r10
    jz kmd_fatal\c
    movzbl D_KIND(%r10), %eax
    cmp $K_BP_SKIP, %eax
    jne 1f
    cmpq $3, F_VEC(%rsp)
    jne kmd_fatal\c
    jmp kmd_excret\c
1:  cmp $K_PF, %eax
    je 2f
    cmp $K_RESPAWN, %eax
    jne kmd_fatal\c
    cmpq $14, F_VEC(%rsp)
    je 2f
    cmpq $13, F_VEC(%rsp)
    je 2f
    cmpq $6, F_VEC(%rsp)
    jne kmd_fatal\c
2:  mov %r10, \pc+PC_DESC
    mov %cr2, %rdi
    mov F_VEC(%rsp), %rsi
    shl $32, %rsi
    or F_ERR(%rsp), %rsi
    CALL_DESC
    test %rax, %rax
    js kmd_fatal\c
    mov \pc+PC_DESC, %r10
    cmpb $K_RESPAWN, D_KIND(%r10)
    je kmd_respawn\c
    /* Only the continuation publishes the PTE, after zeroing the reserved physical frame. */
    mov %rax, %r8
    CHECK_FRAME %r8, kmd_fatal\c
    xor %r9d, %r9d
    mov D_W4(%r10), %rdx
    mov %cr2, %rsi
    shr $9, %esi
    and $4088, %esi
    ZERO_PTE
    mov %r8, (%rdx,%rsi)
kmd_excret\c:
    /* Validate the Ring-3 return frame immediately before IRETQ; fatal faults (such as an NX
     * instruction-fetch #PF on a data RIP) stop in kmd_fatal without ever returning to Ring 3. */
    CHECK_IRET \c, \pc, F_RIP, F_CS, F_RFL, F_RSP, F_SS
    movq $\kstack, \pc+PC_SAVED_RSP
    POP_ALL
    add $16, %rsp
    iretq

/* Out-of-line witness-only exception RFLAGS capture: keeps regular benchmark exceptions free of
 * pushfq overhead. Note: PC_ENTRY_RFL is sampled after the vector stub's unconditional cld; clac;
 * raw pre-scrub Ring-3 RFLAGS is preserved in F_RFL(%rsp) and recorded in PC_TRAP_RFL. */
kmd_exc_cap_rfl\c:
    pushfq
    popq %rcx
    mov %rcx, \pc+PC_ENTRY_RFL
    mov F_RFL(%rsp), %rcx
    mov %rcx, \pc+PC_TRAP_RFL
    jmp kmd_exc_after_rfl\c

/* The stopped domain has reserved pages, but no mappings until this continuation publishes them. */
kmd_respawn\c:
    mov %rax, \pc+PC_ARG0
    xor %edi, %edi
    mov D_W4(%r10), %rsi
    call kmd_publish_respawn
    test %eax, %eax
    jnz kmd_fatal\c
    mov \pc+PC_CUR, %r10
    mov (G_KSTATE + KS_CAPS_B + 20), %eax
    shl $32, %rax
    mov %rax, T_CAP0(%r10)
    /* The domain's page table changed: with CR4.PCIDE drop every TLB entry tagged with its PCID (0 is a
     * valid PCID too); without PCIDE the CR3 switch below flushes every non-global entry. */
    cmpq $0, \pc+PC_PCIDE
    je 3f
    mov T_PCID(%r10), %rax
    cmpq $0, \pc+PC_INVPCID
    je 2f
    pushq $0
    push %rax
    mov $1, %ecx
    invpcid (%rsp), %rcx
    add $16, %rsp
    jmp 3f
2:  mov T_CR3(%r10), %rax
    btr $63, %rax
    mov %rax, %cr3
3:  mov T_ERIP(%r10), %rax
    mov %rax, T_RIP(%r10)
    mov T_ERSP(%r10), %rax
    mov %rax, T_RSP(%r10)
    movq $0x202, T_RFL(%r10)
    xor %eax, %eax
    mov %rax, T_RBX(%r10)
    mov %rax, T_RBP(%r10)
    mov %rax, T_R12(%r10)
    mov %rax, T_R13(%r10)
    mov %rax, T_R14(%r10)
    mov %rax, T_R15(%r10)
    mov T_PEER(%r10), %r10
    mov %r10, \pc+PC_CUR
    mov T_CR3(%r10), %rax
    mov %rax, %cr3
    mov \pc+PC_ARG0, %rax
    mov $\kstack, %rsp
    jmp kmd_ret\c

/* Unrecoverable: record the frame for the VMM (vector, error, rip, cs, rflags, rsp, cr2, rax). */
kmd_fatal\c:
    mov F_VEC(%rsp), %rcx
    mov %rcx, \pc+PC_EXC
    mov F_ERR(%rsp), %rcx
    mov %rcx, \pc+PC_EXC+8
    mov F_RIP(%rsp), %rcx
    mov %rcx, \pc+PC_EXC+16
    mov F_CS(%rsp), %rcx
    mov %rcx, \pc+PC_EXC+24
    mov F_RFL(%rsp), %rcx
    mov %rcx, \pc+PC_EXC+32
    mov F_RSP(%rsp), %rcx
    mov %rcx, \pc+PC_EXC+40
    mov %cr2, %rcx
    mov %rcx, \pc+PC_EXC+48
    mov %rax, \pc+PC_EXC+56
    mov $X_FATAL, %eax
    out %al, $EXIT_PORT
    jmp kmd_fatal\c

/* IPIs: TLB shootdown (0x40: INVLPG first, then sample U_SHOOT and acknowledge), SMP IPC (0x41),
 * and non-sampling vector 0x42 (jumps directly to kmd_irq_run, never enters kmd_irq_sample). The
 * test-only no-INVLPG negative control has its own dedicated stub (kmd_irq_noinv_sample), bound in
 * IDT1[IPI_TLB_NOINV] strictly during P_NOINV and disarmed to kmd_spurious1 in all normal runs. */
    .p2align 4
    .globl kmd_irq40_\c
kmd_irq40_\c:
    PUSH_ALL
    clac
    cld
    mov $U_SHOOT, %eax
    invlpg (%rax)
    mov \pc+PC_IRQ, %r10
    jmp kmd_irq_sample\c

    .p2align 4
    .globl kmd_irq41_\c
kmd_irq41_\c:
    PUSH_ALL
    clac
    cld
    mov \pc+PC_IRQ+8, %r10
    jmp kmd_irq_run\c

    .p2align 4
    .globl kmd_irq42_\c
kmd_irq42_\c:
    PUSH_ALL
    clac
    cld
    mov \pc+PC_IRQ+16, %r10
    jmp kmd_irq_run\c

/* Dedicated test-only negative-control stub bound in IDT1[IPI_TLB_NOINV] strictly during P_NOINV:
 * samples U_SHOOT without INVLPG and writes strictly to MBOX_SHOOT_SAMPLE before running the ack. */
    .p2align 4
    .globl kmd_irq_noinv_sample\c
kmd_irq_noinv_sample\c:
    PUSH_ALL
    clac
    cld
    mov \pc+PC_IRQ+16, %r10
    mov D_W0(%r10), %rcx
    cmpq $(G_KSTATE + KS_MBOX + MBOX_SHOOT_SAMPLE), %rcx
    jne kmd_badret\c
    stac
    mov U_SHOOT, %rax
    clac
    mov %rax, (%rcx)
    jmp kmd_irq_run\c

/* Reached exclusively by vector 0x40 (kmd_irq40_\c) after INVLPG. */
kmd_irq_sample\c:
    /* The floor passes no target (D_W0 = 0). Ordinary handlers see only a supervisor slice; the
     * SMAP override applies to one fixed user load written strictly to MBOX_SHOOT_SAMPLE. */
    mov D_W0(%r10), %rcx
    test %rcx, %rcx
    jz kmd_irq_run\c
    cmpq $(G_KSTATE + KS_MBOX + MBOX_SHOOT_SAMPLE), %rcx
    jne kmd_badret\c
    stac
    mov U_SHOOT, %rax
    clac
    mov %rax, (%rcx)
kmd_irq_run\c:
    CALL_DESC
    /* Complete every dispatched interrupt, including handler errors. Spurious IRQs need no EOI. */
    mov $0xfee000b0, %ecx
    movl $0, (%rcx)
    jmp kmd_irq_return\c

    .p2align 4
    .globl kmd_spurious\c
kmd_spurious\c:
    PUSH_ALL
    clac
    cld
kmd_irq_return\c:
    CHECK_IRET \c, \pc, 120, 128, 136, 144, 152
    testb $3, 128(%rsp)
    jz 79f
    movq $\kstack, \pc+PC_SAVED_RSP
79:
    POP_ALL
    iretq

/* Ring-0 polling server (no interrupts): rdi = descriptor, called until it returns < 0. */
    .p2align 6
    .globl kmd_pollsrv\c
kmd_pollsrv\c:
    clac
    cld
    mov $\kstack, %rsp
    FLUSH_ALL_TLB
    mov %rdi, \pc+PC_DESC
1:  mov \pc+PC_DESC, %r10
    CALL_DESC
    test %rax, %rax
    jns 1b
    mov $SYS_EXIT, %eax
    out %al, $EXIT_PORT
    jmp 1b
.endm

CPU_STUBS 0, G_PCPU0, G_KSTACK0
CPU_STUBS 1, G_PCPU1, G_KSTACK1

/* CSTAR rejects any compatibility-mode syscall without using the inherited stack. */
    .globl kmd_compat_reject
kmd_compat_reject:
    clac
    cld
    mov $X_BADRET, %eax
    out %al, $EXIT_PORT
    jmp kmd_compat_reject

/* clac-free fatal path for CPUID/CR4 preflight so a non-SMAP vCPU exits cleanly with diagnostic. */
    .p2align 4
    .globl kmd_fatal_nosmap
kmd_fatal_nosmap:
    mov %rdi, G_PCPU0+PC_PREFLIGHT_ERR
    mov $X_FATAL, %eax
    out %al, $EXIT_PORT
    jmp kmd_fatal_nosmap

/* Guest Ring-0 preflight: checks CPUID SMEP/SMAP/UMIP and enforces CR4 BEFORE installing any
 * clac-prefixed IDT gates, then installs and verifies all 32 architectural exception vectors 0..31. */
    .p2align 4
    .globl kmd_witness_preflight
kmd_witness_preflight:
    cld
    mov $G_KSTACK0, %rsp
    movq $0, G_PCPU0+PC_PREFLIGHT_ERR
    movq $0, G_PCPU0+PC_CR4_FEATS
    movq $0, G_PCPU0+PC_IDT_VECS
    xor %eax, %eax
    cpuid
    cmp $7, %eax
    jb .Lpf_nosmap
    mov $7, %eax
    xor %ecx, %ecx
    cpuid
    xor %r8d, %r8d
    xor %r9d, %r9d
    bt $7, %ebx
    jnc 1f
    or $KMD_CR4_SMEP, %r8
    or $KMD_FEAT_SMEP, %r9
1:  bt $20, %ebx
    jnc 2f
    or $KMD_CR4_SMAP, %r8
    or $KMD_FEAT_SMAP, %r9
2:  bt $2, %ecx
    jnc 3f
    or $KMD_CR4_UMIP, %r8
    or $KMD_FEAT_UMIP, %r9
3:  mov %r9d, %eax
    and $(KMD_FEAT_SMEP | KMD_FEAT_SMAP), %eax
    cmp $(KMD_FEAT_SMEP | KMD_FEAT_SMAP), %eax
    jne .Lpf_nosmap
    mov %cr4, %rax
    or %r8, %rax
    mov %rax, %cr4
    mov %cr4, %rcx
    and %r8, %rcx
    cmp %r8, %rcx
    jne .Lpf_cr4fail
    mov %r9, G_PCPU0+PC_CR4_FEATS
    /* SMEP/SMAP are verified and active: install and check all 32 cld;clac-prefixed IDT gates 0..31
     * for BOTH vCPU0 (G_IDT0) and vCPU1 (G_IDT1) before executing lidt on G_IDT0. */
    lea kmd_exc_vectors0(%rip), %rsi
    mov $G_IDT0, %rdi
    call .Lpf_install_idt
    lea kmd_exc_vectors1(%rip), %rsi
    mov $G_IDT1, %rdi
    call .Lpf_install_idt
    sub $16, %rsp
    movw $4095, (%rsp)
    movq $G_IDT0, 2(%rsp)
    lidt (%rsp)
    add $16, %rsp
    movq $32, G_PCPU0+PC_IDT_VECS
    mov $SYS_EXIT, %eax
    out %al, $EXIT_PORT
    jmp kmd_exit0

/* Verify 32 pairwise-distinct cld;clac-prefixed exception stubs in (%rsi) and install into (%rdi). */
.Lpf_install_idt:
    xor %ecx, %ecx
4:  mov (%rsi,%rcx,8), %rax
    cmpl $0xca010ffc, (%rax) /* exact cld (0xfc) ; clac (0x0f 0x01 0xca) */
    jne .Lpf_idtfail
    xor %edx, %edx
5:  cmp %ecx, %edx
    jae 6f
    cmp (%rsi,%rdx,8), %rax
    je .Lpf_idtfail
    inc %edx
    jmp 5b
6:  xor %r10d, %r10d
    cmp $2, %ecx
    jne 7f
    mov $1, %r10d
7:  cmp $8, %ecx
    jne 8f
    mov $2, %r10d
8:  cmp $18, %ecx
    jne 9f
    mov $3, %r10d
9:  mov $0x8e, %r11d
    cmp $3, %ecx
    jne 10f
    mov $0xee, %r11d
10: mov %rax, %rdx
    and $0xffff, %rdx
    or $(0x08 << 16), %rdx
    shl $32, %r10
    or %r10, %rdx
    shl $40, %r11
    or %r11, %rdx
    mov %rax, %r10
    shr $16, %r10
    and $0xffff, %r10
    shl $48, %r10
    or %r10, %rdx
    mov %rcx, %r11
    shl $4, %r11
    mov %rdx, (%rdi,%r11)
    mov %rax, %rdx
    shr $32, %rdx
    mov %rdx, 8(%rdi,%r11)
    inc %ecx
    cmp $32, %ecx
    jb 4b
    ret
.Lpf_nosmap:
    mov $49, %edi
    jmp kmd_fatal_nosmap
.Lpf_cr4fail:
    mov $50, %edi
    jmp kmd_fatal_nosmap
.Lpf_idtfail:
    mov $51, %edi
    jmp kmd_fatal_nosmap

/* Ring-0 negative KVM_EXIT_IO policy trigger (rdi = case 0..3); host must abort without resuming. */
    .p2align 4
    .globl kmd_io_test
kmd_io_test:
    cld
    mov $G_KSTACK0, %rsp
    cmp $0, %rdi
    jne 1f
    mov $0x42, %al
    out %al, $0x80
    jmp 9f
1:  cmp $1, %rdi
    jne 2f
    mov $SYS_EXIT, %ax
    out %ax, $EXIT_PORT
    jmp 9f
2:  cmp $2, %rdi
    jne 3f
    in $EXIT_PORT, %al
    jmp 9f
3:  cmp $3, %rdi
    jne 9f
    mov $SYS_EXIT, %eax
    out %eax, $EXIT_PORT
9:  mov $X_FATAL, %eax
    out %al, $EXIT_PORT
    jmp 9b

/* SIP fault continuation: RAM base, PTE address, frame PA. Same validate, zero, then present
 * sequence as the guest stub; returns 0, or -1 without any store for an invalid frame. */
    .globl kmd_publish_fault_page
kmd_publish_fault_page:
    mov %rdi, %r9
    mov %rdx, %r8
    CHECK_FRAME %r8, 1f
    ZERO_PTE
    mov %r8, (%rsi)
    xor %eax, %eax
    ret
1:  mov $-1, %rax
    ret

/* Guest and SIP respawn continuation: RAM base (zero in guest), user PT plus its image record.
 * All three reserved frames are validated before the first store; returns 0, or -1 publishing
 * nothing. */
    .globl kmd_publish_respawn
kmd_publish_respawn:
    mov %rdi, %r9
    mov 4144(%rsi), %r8
    mov 4152(%rsi), %rax
    mov 4160(%rsi), %rdx
    CHECK_FRAME %r8, 1f
    CHECK_FRAME %rax, 1f
    CHECK_FRAME %rdx, 1f
    cmp %rax, %r8
    je 1f
    cmp %rdx, %r8
    je 1f
    cmp %rdx, %rax
    je 1f
    cmpq $(G_POOL | PTE_USER_CODE), 4104(%rsi)
    jne 1f
    cmpq $((G_POOL + 4096) | PTE_USER_CODE), 4112(%rsi)
    jne 1f
    movq $(G_POOL | PTE_USER_CODE), 0(%rsi)
    movq $((G_POOL + 4096) | PTE_USER_CODE), 8(%rsi)
    .irp page, 0, 1, 2
    mov (4144 + 8*\page)(%rsi), %r8
    ZERO_PTE
    mov %r8, (128 + 128*\page)(%rsi)
    .endr
    xor %eax, %eax
    ret
1:  mov $-1, %rax
    ret

/* Probe handlers that return an invalid reserved frame: the shared continuations must refuse them. */
    .p2align 4
    .globl kmd_h_bad_frame
kmd_h_bad_frame:
    mov %r9, %rax /* descriptor word 5: the invalid frame */
    ret

    .p2align 4
    .globl kmd_h_bad_respawn
kmd_h_bad_respawn:
    movq $(G_POOL + 11 * 4096), 4144(%r8)
    movq $(G_POOL + 12 * 4096), 4152(%r8)
    movq $G_KSTATE, 4160(%r8) /* the third frame lies outside the pool */
    mov $2, %eax
    ret

/* Hostile Ring-0 virtio driver for the device-model probes: builds a valid 3-descriptor read of
 * sector 0 into the read buffer, applies corruption `rdi`, publishes it and rings the doorbell, then
 * reads Status. rdx = MMIO window, r8 = queue memory. Returns 15 when the device refused the request
 * (bit 0: DEVICE_NEEDS_RESET), completed nothing (bit 1), left the status byte (bit 2) and the read
 * buffer (bit 3) untouched. Cases: 0 avail index 9 ahead, 1 data over the descriptor table, 2 status
 * over the used ring, 3 data outside the DMA window, 4 data over the header, 5 next index out of
 * range, 6 head index out of range, 7 doorbell for a nonexistent queue, 8 a 4-descriptor chain. */
    .p2align 4
    .globl kmd_h_vio_evil
kmd_h_vio_evil:
    mov VQ_PA(%r8), %r10
    mov VQ_AI(%r8), %r11d
    movl $0, VQ_HDR(%r8)
    movl $0, VQ_HDR+4(%r8)
    movq $0, VQ_HDR+8(%r8)
    lea VQ_HDR(%r10), %rax
    mov %rax, 0(%r8)
    movl $16, 8(%r8)
    movl $0x10001, 12(%r8) /* flags NEXT, next 1 */
    lea VQ_RBUF(%r10), %rax
    mov %rax, 16(%r8)
    movl $512, 24(%r8)
    movl $0x20003, 28(%r8) /* flags NEXT|WRITE, next 2 */
    lea VQ_STATUS(%r10), %rax
    mov %rax, 32(%r8)
    movl $1, 40(%r8)
    movl $2, 44(%r8) /* flags WRITE, next 0 */
    movb $0xff, VQ_STATUS(%r8)
    movabs $0x5a5a5a5a5a5a5a5a, %rax
    mov %rax, VQ_RBUF(%r8)
    mov %r11d, %eax
    and $7, %eax
    movw $0, VQ_AVAIL+4(%r8,%rax,2)
    lea 1(%r11), %r11d
    xor %esi, %esi
    cmp $0, %rdi
    jne 1f
    add $8, %r11d
1:  cmp $1, %rdi
    jne 1f
    lea VQ_DESC(%r10), %rcx
    mov %rcx, 16(%r8)
1:  cmp $2, %rdi
    jne 1f
    lea VQ_USED+2(%r10), %rcx
    mov %rcx, 32(%r8)
1:  cmp $3, %rdi
    jne 1f
    lea LEN_VQ(%r10), %rcx
    mov %rcx, 16(%r8)
1:  cmp $4, %rdi
    jne 1f
    lea VQ_HDR(%r10), %rcx
    mov %rcx, 16(%r8)
1:  cmp $5, %rdi
    jne 1f
    movw $8, 14(%r8)
1:  cmp $6, %rdi
    jne 1f
    movw $8, VQ_AVAIL+4(%r8,%rax,2)
1:  cmp $7, %rdi
    jne 1f
    mov $1, %esi
1:  cmp $8, %rdi
    jne 1f
    movw $3, 44(%r8)
1:  sfence
    mov %r11w, VQ_AVAIL+2(%r8)
    mfence
    mov %esi, 0x50(%rdx)
    mov 0x70(%rdx), %ecx
    xor %eax, %eax
    bt $6, %ecx
    adc $0, %eax
    cmpw $0, VQ_USED+2(%r8)
    jne 1f
    or $2, %eax
1:  cmpb $0xff, VQ_STATUS(%r8)
    jne 1f
    or $4, %eax
1:  movabs $0x5a5a5a5a5a5a5a5a, %rcx
    cmp %rcx, VQ_RBUF(%r8)
    jne 1f
    or $8, %eax
1:  ret

/* Null handlers for the floor arms (the stub and the hardware path, no kernel work). */
    .p2align 4
    .globl kmd_h_zero
kmd_h_zero:
    xor %eax, %eax
    ret

    .p2align 4
    .globl kmd_h_mmio_floor
/* rsi trapped MMIO writes to an ignored device register (rsi KVM_EXIT_MMIO round trips). */
kmd_h_mmio_floor:
    cmp $2, %rsi
    je 2f
    cmp $6, %rsi
    jne 3f
2:  mov $(G_VIRTIO + 0x1f0), %eax
1:  movl $0, (%rax)
    dec %rsi
    jnz 1b
    xor %eax, %eax
    ret
3:  mov $-1, %rax
    ret

    .p2align 4
    .globl kmd_h_probe_pte
/* TLB probe: store the value in r8 into the PTE at rdx (the descriptor's kind decides on INVLPG). */
kmd_h_probe_pte:
    mov %r8, (%rdx)
    xor %eax, %eax
    ret

/* IPI floors: the bare xAPIC protocol with no kernel work. The sender writes ICR low and spins until the
 * receiver's handler bumps a counter (then signals EOI); the stub paths (INVLPG for 0x40) are unchanged.
 * SYS_SMP_CALL ABI: rdx = channel, r8 = LAPIC. SYS_SHOOT ABI: rdx = mailbox, r8 = LAPIC. */
    .p2align 4
    .globl kmd_h_ipi_floor
kmd_h_ipi_floor:
    test %rsi, %rsi
    jnz 3f
    mov 960(%rdx), %rax
    movl $0x4041, 0x300(%r8)
1:  cmp 960(%rdx), %rax
    je 1b
    xor %eax, %eax
    ret
/* Polling floor (rsi = 1): publish msg+1 on one cache line, spin until the server echoes it on another. */
3:  lea 1(%rdi), %rax
    mov %rax, 896(%rdx)
4:  cmp 960(%rdx), %rax
    jne 4b
    xor %eax, %eax
    ret

    .p2align 4
    .globl kmd_h_poll_floor_srv
/* Polling floor server step (rdx = channel, r8 = quit word): echo a new request word, or -1 on quit. */
kmd_h_poll_floor_srv:
1:  mov 896(%rdx), %rax
    cmp 960(%rdx), %rax
    jne 2f
    cmpq $0, (%r8)
    je 1b
    mov $-1, %rax
    ret
2:  mov %rax, 960(%rdx)
    xor %eax, %eax
    ret

    .p2align 4
    .globl kmd_h_ipi_floor_ack
kmd_h_ipi_floor_ack:
    incq 960(%rdx)
    xor %eax, %eax
    ret

    .p2align 4
    .globl kmd_h_shoot_floor
kmd_h_shoot_floor:
    mov 64(%rdx), %rax
    movl $0x4040, 0x300(%r8)
1:  cmp 64(%rdx), %rax
    je 1b
    xor %eax, %eax
    ret

    .p2align 4
    .globl kmd_h_shoot_floor_ack
kmd_h_shoot_floor_ack:
    incq 64(%rdx)
    xor %eax, %eax
    ret

/* ---- Ring-3 domain code (position independent; mapped read-only at U_CODE in every domain) ----
 * Loop registers: r12 = i, r13 = n, r14 = sum, r15 = start TSC. Exit: rdi = cycles, rsi = sum. */
#define U_HEAD mov %rsi, %r13; xor %r12d, %r12d; xor %r14d, %r14d
#define U_TSC0 lfence; rdtsc; lfence; shl $32, %rdx; or %rdx, %rax; mov %rax, %r15; .p2align 5; 1:
#define U_TAIL inc %r12; cmp %r13, %r12; jb 1b; lfence; rdtsc; shl $32, %rdx; or %rdx, %rax; \
    sub %r15, %rax; mov %rax, %rdi; mov %r14, %rsi; mov $SYS_EXIT, %eax; syscall; ud2

    .pushsection guest_user, "ax", @progbits
    .p2align 6
    .globl ku_ipc
/* Domain A client: synchronous call through slot 0 to domain B; sums the replies. */
ku_ipc:
    U_HEAD
    U_TSC0
    mov $SYS_SEND, %eax
    mov %r12, %rdi
    movabs $CAP0_A, %rsi
    syscall
    add %rax, %r14
    U_TAIL

    .p2align 6
    .globl ku_b_entry
/* Domain B server, entered with the delivered request in rax. A fresh instance must see a zeroed
 * data page (else it exits with 0x101); it marks the page and its secret, then serves requests. */
ku_b_entry:
    cmpq $0, U_DATA
    jne 9f
    movq $0xb0b0, U_DATA
    movabs $0x5ec2e75ec2e7, %rcx
    mov %rcx, U_SECRET
2:  bt $40, %rax
    jc 5f
    bt $41, %rax
    jc 3f
    bt $42, %rax
    jc 4f
    lea 1(%rax,%rax,2), %rdi
6:  mov $SYS_SEND, %eax
    syscall
    jmp 2b
3:  mov U_SECRET, %rdi
    jmp 6b
4:  mov U_DATA, %rdi
    jmp 6b
5:  test $1, %al
    jz 7f
    mov U_DEMAND, %rax /* #PF: the demand window is not mapped in domain B */
7:  hlt                /* #GP: privileged instruction in Ring 3 */
    ud2
9:  mov $(SYS_EXIT + 1), %eax
    syscall
    ud2

    .p2align 6
    .globl ku_pf
/* Demand paging: write-touch an unmapped page (#PF -> map a zeroed frame -> retry), read it back,
 * then unmap it (the kernel frees the frame and the stub runs INVLPG). */
ku_pf:
    U_HEAD
    U_TSC0
    mov %r12d, %edi
    and $63, %edi
    shl $12, %edi
    add $U_DEMAND, %rdi
    mov %r12, (%rdi)
    add 8(%rdi), %r14
    add (%rdi), %r14
    mov $SYS_UNMAP, %eax
    syscall
    add %rax, %r14
    U_TAIL

    .p2align 6
    .globl ku_bp
/* Exception floor: int3 (#BP, a DPL-3 trap gate KVM does not intercept, unlike #UD) from Ring 3 straight
 * back through the stub (IDT delivery + full register save/restore + IRETQ). */
ku_bp:
    U_HEAD
    U_TSC0
    int3
    U_TAIL

    .p2align 6
    .globl ku_crash
/* Fault isolation: every call asks domain B to crash (#PF on odd, #GP on even iterations); the
 * kernel respawns B and returns its new generation to A. */
ku_crash:
    U_HEAD
    U_TSC0
    mov %r12, %rdi
    and $1, %edi
    bts $40, %rdi
    mov $SYS_SEND, %eax
    movabs $CAP0_A, %rsi
    syscall
    add %rax, %r14
    U_TAIL

    .p2align 6
    .globl ku_blk
/* Virtio block I/O: initialize the device once (untimed), then one write+read per iteration
 * (rbx = completion mode from the TCB: 0 = used-ring poll, 1 = InterruptStatus read + ACK). */
ku_blk:
    U_HEAD
    mov $SYS_BLK_INIT, %eax
    syscall
    cmp $2, %rax
    jne 8f
    U_TSC0
    mov $SYS_BLK, %eax
    mov %r12, %rdi
    mov %rbx, %rsi
    syscall
    add %rax, %r14
    U_TAIL
8:  mov %rax, %rdi
    mov $(SYS_EXIT + 2), %eax
    syscall
    ud2

    .p2align 6
    .globl ku_mmio_floor
/* MMIO exit floor: as many trapped register writes per iteration as the workload's driver exits
 * (rbx = 0: 2 for the used-ring poll mode, rbx = 1: 6 for the InterruptStatus mode), in one syscall
 * like the driver's SYS_BLK. */
ku_mmio_floor:
    U_HEAD
    U_TSC0
    lea 2(,%rbx,4), %esi
    mov $SYS_MMIO_FLOOR, %eax
    syscall
    add %rax, %r14
    U_TAIL

    .p2align 6
    .globl ku_shoot
/* SMP TLB shootdown: the kernel retargets U_SHOOT, IPIs vCPU 1 and returns the value vCPU 1 read
 * through the new translation. rbx counts iterations where that value was stale. */
ku_shoot:
    U_HEAD
    xor %ebx, %ebx
    U_TSC0
    mov $SYS_SHOOT, %eax
    syscall
    add %rax, %r14
    movabs $0x1111111111111111, %rcx
    movabs $0x2222222222222222, %rdx
    test $1, %r12b
    cmovz %rdx, %rcx
    cmp %rcx, %rax
    setne %al
    movzbl %al, %eax
    add %rax, %rbx
    U_TAIL

    .p2align 6
    .globl ku_smp
/* SMP IPC: request to vCPU 1 through the shared ring (rbx = 0: IPI, 1: polling server). */
ku_smp:
    U_HEAD
    U_TSC0
    mov $SYS_SMP_CALL, %eax
    mov %r12, %rdi
    mov %rbx, %rsi
    syscall
    add %rax, %r14
    U_TAIL

    .globl ku_probe_pf_zero
/* Check every byte of the first and last demand pages on their first read fault. */
ku_probe_pf_zero:
    mov $U_DEMAND, %esi
    xor %r12d, %r12d
    mov $2, %r13d
1:  mov $512, %ecx
2:  lodsq
    or %rax, %r12
    loop 2b
    add $((U_DEMAND_PAGES - 2) * 4096), %esi
    dec %r13d
    jnz 1b
    mov $SYS_EXIT, %eax
    syscall
    ud2

    .globl ku_probe_vio
/* Virtio device-model probe: for each hostile case, re-initialize through the arm's own driver, submit
 * it (r12 collects the refused cases), then re-initialize once more (r15) and do one real block
 * write and read (r14, the tag read back). */
ku_probe_vio:
    xor %r12d, %r12d
    xor %r13d, %r13d
1:  mov $SYS_BLK_INIT, %eax
    syscall
    cmp $2, %rax
    jne 8f
    mov $SYS_PROBE_VIO, %eax
    mov %r13, %rdi
    syscall
    cmp $15, %rax
    jne 2f
    bts %r13, %r12
2:  inc %r13
    cmp $9, %r13
    jb 1b
    mov $SYS_BLK_INIT, %eax
    syscall
    mov %rax, %r15
    mov $SYS_BLK, %eax
    mov $5, %edi
    xor %esi, %esi
    syscall
    mov %rax, %r14
    mov $SYS_EXIT, %eax
    syscall
    ud2
8:  mov %rax, %r14
    mov $(SYS_EXIT + 3), %eax
    syscall
    ud2

    .globl ku_probe_ep_wrap
/* Exercise a wrapping call with a negative (but successful) endpoint reply. */
ku_probe_ep_wrap:
    movabs $0x4000000000000000, %rdi
    movabs $CAP0_A, %rsi
    mov $SYS_SEND, %eax
    syscall
    mov %rax, %r12
    mov %rdx, %r13
    mov $SYS_EXIT, %eax
    syscall
    ud2

    .globl ku_probe_respawn
/* Observe the generation from one restart, then make a fresh, authorized call. */
ku_probe_respawn:
    movabs $MSG_CRASH, %rdi
    movabs $CAP0_A, %rsi
    mov $SYS_SEND, %eax
    syscall
    mov %rax, %r12
    movabs $MSG_DATA, %rdi
    movabs $CAP0_A, %rsi
    mov $SYS_SEND, %eax
    syscall
    mov %rax, %r13
    mov %rdx, %r14
    mov $SYS_EXIT, %eax
    syscall
    ud2

    .globl ku_probe_smp
/* A negative reply must arrive as payload, not as transport failure. */
ku_probe_smp:
    mov $-1, %rdi
    mov %rbx, %rsi
    mov $SYS_SMP_CALL, %eax
    syscall
    mov %rax, %r12
    mov %rdx, %r13
    mov $SYS_EXIT, %eax
    syscall
    ud2

    .p2align 6
    .globl ku_spin
/* vCPU 1 (domain A thread 2): keep U_SHOOT hot in the TLB until the quit page is set. */
ku_spin:
    movq $1, U_DATA + 64 /* ready flag for the VMM (A2 shares A's data page) */
1:  mov U_SHOOT, %rax
    pause
    cmpq $0, U_QUIT
    je 1b
    mov $SYS_EXIT, %eax
    syscall
    ud2

/* Isolation probes (domain A). Each fault probe must stop at the expected unrecoverable fault. */
    .p2align 6
    .globl ku_probe_secret
ku_probe_secret:
    mov U_SECRET, %rax
    ud2
    .globl ku_probe_kernel
ku_probe_kernel:
    mov G_KSTATE, %rax
    ud2
    .globl ku_probe_cr3
ku_probe_cr3:
    mov %cr3, %rax
    ud2
    .globl ku_probe_sse
/* CR0.TS: any SIMD or x87 instruction in Ring 3 must raise #NM (no vector state crosses domains). */
ku_probe_sse:
    pxor %xmm0, %xmm0
    ud2
    .globl ku_probe_x87
ku_probe_x87:
    fldz
    ud2
    .globl ku_probe_write_secret
/* Hardware cross-domain write fault: A writes to B's unmapped private page -> #PF(W|U). */
ku_probe_write_secret:
    movabs $0xdeadbeefcafebabe, %rax
    mov %rax, U_SECRET
    ud2
    .globl ku_probe_write_code
/* Hardware W^X RO-code write fault: A writes to its present read-only code page -> #PF(P|W|U). */
ku_probe_write_code:
    movb $0x90, U_CODE
    ud2
    .globl ku_probe_nx
/* Hardware NX execute fault: A writes a valid ud2 opcode to RW+NX U_DATA and jumps there -> #PF(P|U|I/D). */
ku_probe_nx:
    movq $0x0b0f, U_DATA
    mov $U_DATA, %rax
    jmp *%rax
    ud2
    .globl ku_probe_sysret_clean
/* Verify both kmd_kstart and kmd_retstatus zero r8, r9, r10 and rdi before SYSRETQ, and that boot
 * enters Ring 3 with zeroed callee-saved registers while syscall preserves callee-saved state. */
ku_probe_sysret_clean:
    or %rbp, %rbx
    or %r12, %rbx
    or %r13, %rbx
    or %r14, %rbx
    or %r15, %rbx
    or %r8, %rbx
    or %r9, %rbx
    or %r10, %rbx
    or %rdi, %rbx
    or %rdx, %rbx
    or %rax, %rbx
    movabs $0x1122334455667788, %rbp
    /* Offset RSP by 8 so CHECK_SYSRET computes nonzero r9 = T_ERSP - T_RSP before zeroing r9. */
    sub $8, %rsp
    mov $0x1234, %edi
    mov $0x5678, %r8d
    mov $0x9abc, %r9d
    mov $0xdef0, %r10d
    mov $SYS_NULL, %eax
    syscall
    add $8, %rsp
    or %rdx, %rbx
    mov %r8, %r12
    mov %r9, %r13
    mov %r10, %r14
    mov %rdi, %r15
    mov $SYS_EXIT, %eax
    syscall
    ud2
    .globl ku_probe_tlb
/* TLB probe on one vCPU, 1000 times: cache U_SHOOT (frame A), retarget its PTE to frame B without INVLPG
 * and read again (a real TLB still returns frame A: counted in rbx), INVLPG, then restore frame A with
 * INVLPG. Finally r12 = a read of frame A, r13 = the stale count, r14 = the read after a final INVLPG. */
ku_probe_tlb:
    xor %ebx, %ebx
    mov $1000, %r15d
5:  mov U_SHOOT, %r12
    mov $SYS_PROBE_PTE, %eax
    syscall
    mov U_SHOOT, %r13
    movabs $0x1111111111111111, %rcx
    cmp %rcx, %r13
    jne 6f
    inc %rbx
6:  mov $SYS_PROBE_INV, %eax
    syscall
    mov U_SHOOT, %r14
    mov $SYS_PROBE_PTE_A, %eax
    syscall
    mov $SYS_PROBE_INV, %eax
    syscall
    dec %r15
    jnz 5b
    mov U_SHOOT, %r12
    mov $SYS_PROBE_PTE, %eax
    syscall
    mov $SYS_PROBE_INV, %eax
    syscall
    mov U_SHOOT, %r14
    mov %rbx, %r13
    mov $SYS_EXIT, %eax
    syscall
    ud2
    .globl ku_probe_caps
/* Capability probes: empty slot, RECV-only cap, stale-epoch cap, out-of-range slot, then legal calls
 * for B's secret and B's data word at the same VA as A's own data word (results in rbx..r15). */
ku_probe_caps:
    movq $0xa0a0, U_DATA
    mov $SYS_SEND, %eax
    mov $7, %edi
    mov $3, %esi
    syscall
    mov %rax, %r12
    mov $SYS_SEND, %eax
    mov $7, %edi
    movabs $(CAP0_A + 1), %rsi
    syscall
    mov %rax, %r13
    mov $SYS_SEND, %eax
    mov $7, %edi
    movabs $(CAP0_A + 2), %rsi
    syscall
    mov %rax, %r14
    mov $SYS_SEND, %eax
    mov $7, %edi
    mov $9, %esi
    syscall
    mov %rax, %r15
    mov $SYS_SEND, %eax
    movabs $MSG_SECRET, %rdi
    movabs $CAP0_A, %rsi
    syscall
    mov %rax, %rbx
    mov $SYS_SEND, %eax
    movabs $MSG_DATA, %rdi
    movabs $CAP0_A, %rsi
    syscall
    mov %rax, %rbp
    mov U_DATA, %rdi
    mov $SYS_EXIT, %eax
    syscall
    ud2

/* Live Ring-3 AC/DF flag-leak and UMIP witnesses. */
    .globl ku_probe_flag_syscall
/* Witness 1: observe incoming SYSRETQ RFLAGS (AC|DF clear), set AC|DF, enter SYSCALL (FMASK clears both). */
ku_probe_flag_syscall:
    pushfq
    popq %r12
    pushfq
    orq $KMD_DIRTY_AC_DF, (%rsp)
    popfq
    mov $SYS_EXIT, %eax
    syscall
    ud2

    .globl ku_probe_flag_ud, ku_probe_flag_ud_rip
/* Witness 2: set AC|DF in Ring 3 before #UD (vector 6); IDT stub cld;clac must clear both. */
ku_probe_flag_ud:
    pushfq
    orq $KMD_DIRTY_AC_DF, (%rsp)
    popfq
ku_probe_flag_ud_rip:
    ud2

    .globl ku_probe_flag_pf, ku_probe_flag_pf_rip
/* Witness 3: set AC|DF in Ring 3 before #PF (vector 14 on supervisor G_KSTATE); IDT stub must clear both. */
ku_probe_flag_pf:
    pushfq
    orq $KMD_DIRTY_AC_DF, (%rsp)
    popfq
ku_probe_flag_pf_rip:
    mov G_KSTATE, %rax
    ud2

    .globl ku_probe_flag_df_guard
/* Guard witness: set DF=1 in Ring 3 before demand #PF; ZERO_PTE rep stosq must walk forward only. */
ku_probe_flag_df_guard:
    pushfq
    orq $0x400, (%rsp)
    popfq
    mov U_DEMAND, %r12
    cld
    mov $SYS_EXIT, %eax
    syscall
    ud2

    .globl ku_probe_umip, ku_probe_umip_sgdt
/* UMIP witness: sgdt to mapped RW U_DATA must raise #GP (vector 13, err=0) when CR4.UMIP is active. */
ku_probe_umip:
    mov $U_DATA, %eax
ku_probe_umip_sgdt:
    sgdt (%rax)
    mov $SYS_EXIT, %eax
    syscall
    ud2
    .popsection
