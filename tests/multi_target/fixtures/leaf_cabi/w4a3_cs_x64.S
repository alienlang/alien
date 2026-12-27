/* tests/multi_target/fixtures/leaf_cabi/w4a3_cs_x64.S -- Wave 4A-3 Test #11 SysV / Android x86-64 raw-slot
 * callee-saved & caller-stack immutability canary probe.
 * ctx = u64[27] = { fn, gp[6], fp[8], nstk, stk[8], out_rax, out_xmm0, bad }.
 * Copies nstk raw 8-byte stack slots verbatim (preserving dirty upper bits in narrow slots), loads distinct canary
 * patterns into rbx/rbp/r12..r15, calls fn, and checks rbx/rbp/r12..r15 (bits 0..5), rsp (bit 6), and every caller
 * stack slot (bit 7). Also exposes negative-control helpers proving the canary catches clobbers. */
        .data
        .p2align 3
w4a3_sv_ctx:  .quad 0
w4a3_sv_rsp0: .quad 0
        .macro SV_SAME r, pat, bit
        movabsq $\pat, %rax
        cmpq %rax, %\r
        je 3f
        orq $\bit, %r10
        .endm
        .text
        .globl w4a3_sv_call
        .globl w4a3_raw_call
        .set w4a3_raw_call, w4a3_sv_call
        .globl w4a3_sv_bad_rbx
        .globl w4a3_sv_bad_stk
w4a3_sv_call:
        .irp r, rbx, rbp, r12, r13, r14, r15
        pushq %\r
        .endr
        subq $72, %rsp
        movq %rdi, w4a3_sv_ctx(%rip)
        movq 120(%rdi), %rcx      /* nstk at 8*15 = 120 */
        xorq %rax, %rax
1:      cmpq %rcx, %rax
        jge 2f
        movq 128(%rdi,%rax,8), %rdx
        movq %rdx, (%rsp,%rax,8)
        incq %rax
        jmp 1b
2:      movq %rsp, w4a3_sv_rsp0(%rip)
        .irp r, 0, 1, 2, 3, 4, 5, 6, 7
        movq 56+8*\r(%rdi), %xmm\r
        .endr
        movq 0(%rdi), %r11
        movq 16(%rdi), %rsi
        movq 24(%rdi), %rdx
        movq 32(%rdi), %rcx
        movq 40(%rdi), %r8
        movq 48(%rdi), %r9
        movq 8(%rdi), %rdi
        movabsq $0x1111111111111110, %rbx
        movabsq $0x2222222222222222, %rbp
        movabsq $0x3333333333333332, %r12
        movabsq $0x4444444444444444, %r13
        movabsq $0x5555555555555554, %r14
        movabsq $0x6666666666666666, %r15
        movabsq $0x0BADC0DE0BADC0DE, %rax
        movabsq $0x0BADC0DE0BADC0DE, %r10
        call *%r11
        movq w4a3_sv_ctx(%rip), %r11
        movq %rax, 192(%r11)      /* out_rax at 8*24 */
        movq %xmm0, 200(%r11)     /* out_xmm0 at 8*25 */
        xorq %r10, %r10
        SV_SAME rbx, 0x1111111111111110, 1
3:      SV_SAME rbp, 0x2222222222222222, 2
3:      SV_SAME r12, 0x3333333333333332, 4
3:      SV_SAME r13, 0x4444444444444444, 8
3:      SV_SAME r14, 0x5555555555555554, 16
3:      SV_SAME r15, 0x6666666666666666, 32
3:      cmpq w4a3_sv_rsp0(%rip), %rsp
        je 3f
        orq $64, %r10
        movq w4a3_sv_rsp0(%rip), %rsp
3:      movq 120(%r11), %rcx
        xorq %rax, %rax
4:      cmpq %rcx, %rax
        jge 5f
        movq 128(%r11,%rax,8), %rdx
        cmpq %rdx, (%rsp,%rax,8)
        je 6f
        orq $128, %r10
6:      incq %rax
        jmp 4b
5:      movq %r10, 208(%r11)      /* bad at 8*26 */
        addq $72, %rsp
        .irp r, r15, r14, r13, r12, rbp, rbx
        popq %\r
        .endr
        ret

w4a3_sv_bad_rbx:
        xorq $1, %rbx
        xorq %rax, %rax
        ret

w4a3_sv_bad_stk:
        xorq $1, 8(%rsp)
        xorq %rax, %rax
        ret
        .section .note.GNU-stack,"",@progbits
