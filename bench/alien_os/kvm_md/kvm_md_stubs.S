/* AlienOS multi-domain /dev/kvm benchmark: shared Ring-0 entry stubs and Ring-3 domain code.
 * Every arm (Typed Alien-S kernel, bare-metal C -O3 kernel, null-handler floor) runs this identical
 * code; only the handler addresses in the descriptors differ. Each vCPU has its own copy (its own
 * LSTAR, IDT, TSS and per-CPU block), so the stubs use absolute per-CPU addresses and no GS.
 * Privileged instructions (mov cr3, invlpg, invpcid, sysret, iretq, rep stos) live here; every
 * decision (capability checks, IPC rings, frame allocation, page-table writes, MMIO driver, IPI
 * protocol) is made by the handler. Handler ABI: up to six words in rdi, rsi, rdx, rcx, r8, r9. */
#include "kvm_md.h"

/* User context save into the TCB in %rsp (rsp itself already saved through %r10). */
.macro SAVE_USER
    mov %r10, T_RSP(%rsp)
    mov %rcx, T_RIP(%rsp)
    mov %r11, T_RFL(%rsp)
    mov %rbx, T_RBX(%rsp)
    mov %rbp, T_RBP(%rsp)
    mov %r12, T_R12(%rsp)
    mov %r13, T_R13(%rsp)
    mov %r14, T_R14(%rsp)
    mov %r15, T_R15(%rsp)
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

/* Refuses SYSRET to a non-canonical rip in %rcx before the user stack is loaded (the Intel SYSRET #GP runs
 * in Ring 0 on the user stack, CVE-2012-0217; AMD faults in Ring 3, but the check is cheap). */
.macro CHECK_CANONICAL_RCX c
    mov %rcx, %rdx
    shr $47, %rdx
    jnz kmd_badret\c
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

.macro CPU_STUBS c, pc, kstack
    .text
    .p2align 6
    .globl kmd_kstart\c
/* Boot into Ring 3: rdi = TCB, rsi = iterations (kept in rsi for the user loop). */
kmd_kstart\c:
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
    mov T_RIP(%r10), %rcx
    CHECK_CANONICAL_RCX \c
    mov T_RFL(%r10), %r11
    mov T_RSP(%r10), %rsp
    xor %eax, %eax
    xor %edi, %edi
    xor %edx, %edx
    xor %r8d, %r8d
    xor %r9d, %r9d
    xor %r10d, %r10d
    sysretq

    .p2align 6
    .globl kmd_sc\c
/* SYSCALL entry: rax = number, rdi/rsi = arguments; rcx/r11 = user rip/rflags. */
kmd_sc\c:
    mov %rsp, %r10
    mov \pc+PC_CUR, %rsp
    SAVE_USER
    mov T_KTAB(%rsp), %r10
    mov $\kstack, %rsp
    cmp $NSYS, %rax
    jae kmd_exit\c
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
kmd_retcur\c:
    mov \pc+PC_CUR, %r10
/* Return to the TCB in r10 with rax; kernel scratch registers are cleared. */
kmd_ret\c:
    mov T_RBX(%r10), %rbx
    mov T_RBP(%r10), %rbp
    mov T_R12(%r10), %r12
    mov T_R13(%r10), %r13
    mov T_R14(%r10), %r14
    mov T_R15(%r10), %r15
    mov T_RIP(%r10), %rcx
    CHECK_CANONICAL_RCX \c
    mov T_RFL(%r10), %r11
    mov T_RSP(%r10), %rsp
    xor %edi, %edi
    xor %esi, %esi
    xor %edx, %edx
    xor %r8d, %r8d
    xor %r9d, %r9d
    xor %r10d, %r10d
    sysretq

/* IPC: a non-negative send result switches address space to the peer and runs its pending receive. */
kmd_switch\c:
    test %rax, %rax
    js kmd_retcur\c
    mov \pc+PC_CUR, %r10
    mov T_SWTCB(%r10), %r10
    mov %r10, \pc+PC_CUR
    mov T_CR3(%r10), %rax
    mov %rax, %cr3
    mov T_RECV(%r10), %r10
    CALL_DESC
    mov \pc+PC_CUR, %r10
    jmp kmd_ret\c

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

/* Exception vectors 0..31: push a zero error code where the CPU pushes none, then the vector. */
    .p2align 4
    .globl kmd_exc\c
kmd_exc\c:
    .irp v,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
    .p2align 4
    .if (\v == 8) | (\v == 10) | (\v == 11) | (\v == 12) | (\v == 13) | (\v == 14) | (\v == 17) | (\v == 21) | (\v == 29) | (\v == 30)
    .else
    pushq $0
    .endif
    pushq $\v
    jmp kmd_exc_common\c
    .endr

kmd_exc_common\c:
    PUSH_ALL
    cld /* IDT gates keep the interrupted RFLAGS.DF (SYSCALL clears it via SFMASK): rep stos and the ABI need DF=0 */
    testb $3, F_CS(%rsp)
    jz kmd_fatal\c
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
1:  mov %r10, \pc+PC_DESC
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
    /* K_PF: the handler mapped a fresh frame at physical (= kernel virtual) rax; zero it. */
    mov %rax, %rdi
    mov $512, %ecx
    xor %eax, %eax
    rep stosq
kmd_excret\c:
    POP_ALL
    add $16, %rsp
    iretq

/* K_RESPAWN: the handler revoked, reclaimed and rebuilt the faulting domain (rax = generation). */
kmd_respawn\c:
    mov %rax, \pc+PC_ARG0
    mov \pc+PC_CUR, %r10
    mov T_ZERO(%r10), %rdx
    mov 0(%rdx), %rdi
    mov $512, %ecx
    xor %eax, %eax
    rep stosq
    mov 8(%rdx), %rdi
    mov $512, %ecx
    rep stosq
    mov 16(%rdx), %rdi
    mov $512, %ecx
    rep stosq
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

/* IPIs: TLB shootdown (INVLPG first, then the handler acknowledges), SMP IPC, and the
 * negative control that acknowledges without invalidating. */
    .p2align 4
    .globl kmd_irq40_\c
kmd_irq40_\c:
    PUSH_ALL
    cld
    mov $U_SHOOT, %eax
    invlpg (%rax)
    mov \pc+PC_IRQ, %r10
    CALL_DESC
    POP_ALL
    iretq

    .p2align 4
    .globl kmd_irq41_\c
kmd_irq41_\c:
    PUSH_ALL
    cld
    mov \pc+PC_IRQ+8, %r10
    CALL_DESC
    POP_ALL
    iretq

    .p2align 4
    .globl kmd_irq42_\c
kmd_irq42_\c:
    PUSH_ALL
    cld
    mov \pc+PC_IRQ+16, %r10
    CALL_DESC
    POP_ALL
    iretq

    .p2align 4
    .globl kmd_spurious\c
kmd_spurious\c:
    iretq

/* Ring-0 polling server (no interrupts): rdi = descriptor, called until it returns < 0. */
    .p2align 6
    .globl kmd_pollsrv\c
kmd_pollsrv\c:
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
    mov $(G_VIRTIO + 0x1f0), %eax
1:  movl $0, (%rax)
    dec %rsi
    jnz 1b
    xor %eax, %eax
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
    movl $0, 0xb0(%r8)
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
    movl $0, 0xb0(%r8)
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
    xor %esi, %esi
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
    xor %esi, %esi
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
    xor %esi, %esi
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
    mov $1, %esi
    syscall
    mov %rax, %r13
    mov $SYS_SEND, %eax
    mov $7, %edi
    mov $2, %esi
    syscall
    mov %rax, %r14
    mov $SYS_SEND, %eax
    mov $7, %edi
    mov $9, %esi
    syscall
    mov %rax, %r15
    mov $SYS_SEND, %eax
    movabs $MSG_SECRET, %rdi
    xor %esi, %esi
    syscall
    mov %rax, %rbx
    mov $SYS_SEND, %eax
    movabs $MSG_DATA, %rdi
    xor %esi, %esi
    syscall
    mov %rax, %rbp
    mov U_DATA, %rdi
    mov $SYS_EXIT, %eax
    syscall
    ud2
    .popsection
