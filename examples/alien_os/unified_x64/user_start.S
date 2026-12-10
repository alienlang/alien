/* Ring-3 entry of every unified test program: snapshot the inherited vector/x87 state (XMM0..15, YMM upper
 * halves when R9 & AOS_HW_AVX, MXCSR, FCW) before anything else runs, then call user_main(rdi, rsi, rdx) and
 * exit with its result. */
.section .text.start,"ax",@progbits
.global user_entry
user_entry:
    lea entry_fpu(%rip), %rax
    movdqu %xmm0, 0(%rax)
    movdqu %xmm1, 16(%rax)
    movdqu %xmm2, 32(%rax)
    movdqu %xmm3, 48(%rax)
    movdqu %xmm4, 64(%rax)
    movdqu %xmm5, 80(%rax)
    movdqu %xmm6, 96(%rax)
    movdqu %xmm7, 112(%rax)
    movdqu %xmm8, 128(%rax)
    movdqu %xmm9, 144(%rax)
    movdqu %xmm10, 160(%rax)
    movdqu %xmm11, 176(%rax)
    movdqu %xmm12, 192(%rax)
    movdqu %xmm13, 208(%rax)
    movdqu %xmm14, 224(%rax)
    movdqu %xmm15, 240(%rax)
    test $1, %r9
    jz 1f
    vextractf128 $1, %ymm0, 256(%rax)
    vextractf128 $1, %ymm1, 272(%rax)
    vextractf128 $1, %ymm2, 288(%rax)
    vextractf128 $1, %ymm3, 304(%rax)
    vextractf128 $1, %ymm4, 320(%rax)
    vextractf128 $1, %ymm5, 336(%rax)
    vextractf128 $1, %ymm6, 352(%rax)
    vextractf128 $1, %ymm7, 368(%rax)
    vextractf128 $1, %ymm8, 384(%rax)
    vextractf128 $1, %ymm9, 400(%rax)
    vextractf128 $1, %ymm10, 416(%rax)
    vextractf128 $1, %ymm11, 432(%rax)
    vextractf128 $1, %ymm12, 448(%rax)
    vextractf128 $1, %ymm13, 464(%rax)
    vextractf128 $1, %ymm14, 480(%rax)
    vextractf128 $1, %ymm15, 496(%rax)
1:  stmxcsr 512(%rax)
    fnstcw 516(%rax)
    mov %r9, 520(%rax)
    and $-16, %rsp
    call user_main
    mov %rax, %rdi
    mov $16, %eax             /* SYS_EXIT */
    syscall
    ud2

.bss
.balign 64
.global entry_fpu
entry_fpu: .skip 528
.section .note.GNU-stack,"",@progbits
