/* examples/alien_os/boot_stage1/stage1_kvm_entry.S
 * Bare-metal x86-64 Stage 1 entry, SPINE-9 (n) CRB MMIO buffer retirement, and SPINE-9 (m) RAM scrub-and-enter.
 */
.section .text.entry, "ax", @progbits
.globl _start
_start:
    cli
    cld
    /* Stage-1 stack inside Stage-1 scratch region (0x8F000 grows down inside 0x50000..0x8F000) */
    mov $0x8F000, %rsp
    xor %rbp, %rbp
    /* Zero Stage-1 BSS */
    lea __bss_start(%rip), %rdi
    lea __bss_end(%rip), %rcx
    sub %rdi, %rcx
    xor %eax, %eax
    rep stosb
    /* RDI = 0x200000 (boot media header provided by VMM) */
    mov $0x200000, %rdi
    call stage1_main
.Lhalt:
    hlt
    jmp .Lhalt

/* SPINE-9 (n): tpm_retire_buffers(uint64_t crb_data_phys [rdi], uint64_t len [rsi]) -> uint64_t (1 if verified zero)
 * Overwrites every byte of the TPM 2.0 CRB MMIO command/response data buffer with 0x00 (8-byte qword MMIO stores
 * for 8-byte aligned multiples, byte fallback for tail), issues mfence, and reads back every word to prove zeroization.
 */
.section .text, "ax", @progbits
.globl tpm_retire_buffers
tpm_retire_buffers:
    test %rsi, %rsi
    jz .Lretire_ok
    mov %rdi, %rdx
    mov %rsi, %rcx
    shr $3, %rcx
    test %rcx, %rcx
    jz .Lzero_tail
    xor %eax, %eax
.Lzero_q:
    movq %rax, (%rdx)
    add $8, %rdx
    dec %rcx
    jnz .Lzero_q
.Lzero_tail:
    mov %rsi, %rcx
    and $7, %rcx
    jz .Lzero_fence
.Lzero_b:
    movb $0, (%rdx)
    inc %rdx
    dec %rcx
    jnz .Lzero_b
.Lzero_fence:
    mfence
    mov %rdi, %rdx
    mov %rsi, %rcx
    shr $3, %rcx
    test %rcx, %rcx
    jz .Lchk_tail
.Lchk_q:
    movq (%rdx), %rax
    test %rax, %rax
    jnz .Lretire_fail
    add $8, %rdx
    dec %rcx
    jnz .Lchk_q
.Lchk_tail:
    mov %rsi, %rcx
    and $7, %rcx
    jz .Lretire_ok
.Lchk_b:
    movzbl (%rdx), %eax
    test %eax, %eax
    jnz .Lretire_fail
    inc %rdx
    dec %rcx
    jnz .Lchk_b
.Lretire_ok:
    mov $1, %rax
    ret
.Lretire_fail:
    xor %eax, %eax
    ret

/* SPINE-9 (m): stage1_scrub_and_enter(
 *     uint64_t kernel_entry [rdi],
 *     uint64_t handoff_phys [rsi],
 *     uint64_t secret_phys  [rdx],
 *     uint64_t scrub_base   [rcx],
 *     uint64_t scrub_len    [r8],
 *     uint64_t kernel_sp    [r9])
 *
 * Placed in .kernel.trampoline (inside the verified allowlist so it never overwrites itself).
 * Scrubs all Stage-1 working RAM & secret-salt scratch pages [scrub_base, scrub_base+scrub_len)
 * with 0x00 via rep stosq, zeroes GPRs, switches RSP to kernel_sp, and jumps to kernel_entry(handoff, secret).
 */
.section .kernel.trampoline, "ax", @progbits
.globl stage1_scrub_and_enter
stage1_scrub_and_enter:
    cli
    cld
    /* Preserve arguments in callee-safe/scratch regs before scrubbing */
    mov %rdi, %r10        /* r10 = kernel_entry */
    mov %rsi, %r11        /* r11 = handoff_phys */
    mov %rdx, %r12        /* r12 = secret_phys */
    /* Switch immediately to kernel allowlist stack with SysV ABI call-entry alignment (%rsp % 16 == 8) */
    mov %r9,  %rsp
    sub $8,   %rsp
    movq $0,  (%rsp)      /* synthetic null return address */

    /* Scrub [scrub_base, scrub_base + scrub_len) in 8-byte qwords */
    mov %rcx, %rdi
    mov %r8,  %rcx
    shr $3,   %rcx
    xor %eax, %eax
    rep stosq
    mfence

    /* Pass (handoff_phys, secret_phys) to kernel_entry */
    mov %r11, %rdi
    mov %r12, %rsi

    /* Zero all non-argument GP registers to avoid leaking Stage-1 intermediate values */
    xor %eax, %eax
    xor %ebx, %ebx
    xor %ecx, %ecx
    xor %edx, %edx
    xor %ebp, %ebp
    xor %r8d, %r8d
    xor %r9d, %r9d
    xor %r11d, %r11d
    xor %r12d, %r12d
    xor %r13d, %r13d
    xor %r14d, %r14d
    xor %r15d, %r15d
    jmp *%r10

.section .note.GNU-stack, "", @progbits
