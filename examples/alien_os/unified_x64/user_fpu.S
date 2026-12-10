/* fpu_stress(state, iters, avx, seed) -> x87 result. Keeps XMM0..XMM15 (and, when avx != 0, distinct YMM
 * upper-half witnesses) live in registers across `iters` rounds of a PADDD chain while x87 ST(0) counts up from
 * `seed`, with a delay per round so LAPIC preemption lands mid-computation. state: 16 x 16-byte lanes, then
 * 16 x 16-byte upper halves; the final registers are written back to it. */
.text
.global fpu_stress
fpu_stress:
    movdqu 0(%rdi), %xmm0
    movdqu 16(%rdi), %xmm1
    movdqu 32(%rdi), %xmm2
    movdqu 48(%rdi), %xmm3
    movdqu 64(%rdi), %xmm4
    movdqu 80(%rdi), %xmm5
    movdqu 96(%rdi), %xmm6
    movdqu 112(%rdi), %xmm7
    movdqu 128(%rdi), %xmm8
    movdqu 144(%rdi), %xmm9
    movdqu 160(%rdi), %xmm10
    movdqu 176(%rdi), %xmm11
    movdqu 192(%rdi), %xmm12
    movdqu 208(%rdi), %xmm13
    movdqu 224(%rdi), %xmm14
    movdqu 240(%rdi), %xmm15
    test %rdx, %rdx
    jz 1f
    vinsertf128 $1, 256(%rdi), %ymm0, %ymm0
    vinsertf128 $1, 272(%rdi), %ymm1, %ymm1
    vinsertf128 $1, 288(%rdi), %ymm2, %ymm2
    vinsertf128 $1, 304(%rdi), %ymm3, %ymm3
    vinsertf128 $1, 320(%rdi), %ymm4, %ymm4
    vinsertf128 $1, 336(%rdi), %ymm5, %ymm5
    vinsertf128 $1, 352(%rdi), %ymm6, %ymm6
    vinsertf128 $1, 368(%rdi), %ymm7, %ymm7
    vinsertf128 $1, 384(%rdi), %ymm8, %ymm8
    vinsertf128 $1, 400(%rdi), %ymm9, %ymm9
    vinsertf128 $1, 416(%rdi), %ymm10, %ymm10
    vinsertf128 $1, 432(%rdi), %ymm11, %ymm11
    vinsertf128 $1, 448(%rdi), %ymm12, %ymm12
    vinsertf128 $1, 464(%rdi), %ymm13, %ymm13
    vinsertf128 $1, 480(%rdi), %ymm14, %ymm14
    vinsertf128 $1, 496(%rdi), %ymm15, %ymm15
1:  push %rcx
    fninit
    fld1
    fildq (%rsp)
2:  paddd %xmm1, %xmm0
    paddd %xmm2, %xmm1
    paddd %xmm3, %xmm2
    paddd %xmm4, %xmm3
    paddd %xmm5, %xmm4
    paddd %xmm6, %xmm5
    paddd %xmm7, %xmm6
    paddd %xmm8, %xmm7
    paddd %xmm9, %xmm8
    paddd %xmm10, %xmm9
    paddd %xmm11, %xmm10
    paddd %xmm12, %xmm11
    paddd %xmm13, %xmm12
    paddd %xmm14, %xmm13
    paddd %xmm15, %xmm14
    paddd %xmm0, %xmm15
    fadd %st(1), %st
    mov $256, %eax
3:  dec %eax
    jnz 3b
    dec %rsi
    jnz 2b
    fistpq (%rsp)
    fstp %st(0)
    pop %rax
    movdqu %xmm0, 0(%rdi)
    movdqu %xmm1, 16(%rdi)
    movdqu %xmm2, 32(%rdi)
    movdqu %xmm3, 48(%rdi)
    movdqu %xmm4, 64(%rdi)
    movdqu %xmm5, 80(%rdi)
    movdqu %xmm6, 96(%rdi)
    movdqu %xmm7, 112(%rdi)
    movdqu %xmm8, 128(%rdi)
    movdqu %xmm9, 144(%rdi)
    movdqu %xmm10, 160(%rdi)
    movdqu %xmm11, 176(%rdi)
    movdqu %xmm12, 192(%rdi)
    movdqu %xmm13, 208(%rdi)
    movdqu %xmm14, 224(%rdi)
    movdqu %xmm15, 240(%rdi)
    test %rdx, %rdx
    jz 4f
    vextractf128 $1, %ymm0, 256(%rdi)
    vextractf128 $1, %ymm1, 272(%rdi)
    vextractf128 $1, %ymm2, 288(%rdi)
    vextractf128 $1, %ymm3, 304(%rdi)
    vextractf128 $1, %ymm4, 320(%rdi)
    vextractf128 $1, %ymm5, 336(%rdi)
    vextractf128 $1, %ymm6, 352(%rdi)
    vextractf128 $1, %ymm7, 368(%rdi)
    vextractf128 $1, %ymm8, 384(%rdi)
    vextractf128 $1, %ymm9, 400(%rdi)
    vextractf128 $1, %ymm10, 416(%rdi)
    vextractf128 $1, %ymm11, 432(%rdi)
    vextractf128 $1, %ymm12, 448(%rdi)
    vextractf128 $1, %ymm13, 464(%rdi)
    vextractf128 $1, %ymm14, 480(%rdi)
    vextractf128 $1, %ymm15, 496(%rdi)
4:  ret
.section .note.GNU-stack,"",@progbits
