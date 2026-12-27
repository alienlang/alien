/* tests/multi_target/fixtures/leaf_cabi/cs_x64.S -- Test #11 callee-saved probe for x86-64 SysV hosts: loads distinct
 * patterns into rbx, rbp, and r12..r15, calls fn, and sets cs_bad when any of them changed, or when the MXCSR
 * control bits or the x87 control word did, since SysV leaves those to the callee too. It restores the control
 * state either way, keeping MXCSR status flags. cs_fp_plant is the negative control. cs_probe4(fn, a, b, c, d)
 * passes four integer arguments; cs_probe_f(fn, x0..x3) leaves the four double arguments in xmm0..xmm3. Both carry CFI,
 * so a debugger stopped inside fn unwinds through the probe to its caller and recovers the six patterns (Test #12).
 * cs_call_t2_add(x, y) (host_parity.aln) calls p_fl_t2_add with patterns in rbx, rbp, r12..r15, returning
 * -999999999 when any pattern or rsp changed and -999999998 unless (rsp & 15) == 0 right before the call.
 * With -DW4B_LIVE_SB=<operand of TC[320]> it also holds the naked body-entry witness of Test #13g: host_w4b_x64.aln
 * points the one `call xfn_1` in xa_lf_slow_w4b_leaf_read at it; it records the live TC[320] in w4b_host_state.als
 * (word 0 calls, 1 values other than 3, 2 last value) and jumps to xfn_1 with every register and flag intact.
 * CS_POISON overwrites what an earlier call may have left behind, so a tested library cannot pass by reading it. r8, r9
 * and the 4 KiB below rsp get cs_fill, by default 1 GiB + 8: unmapped as an address, ruinous as a size. r10 points at
 * cs_bad, so a write through it is reported. r11 is 1, the open value of the leaf gate. When a host sets cs_fill to 0, all
 * of them are 0. The probes run it before the call. The Wave 4B hosts also run it after every call the library makes:
 * w4b_<import> stands in for a libc import, and the callbacks w4b_* and mix_* call the host export h_*. These stubs
 * (CS_STUB) also set cs_bad when the library enters them with a misaligned stack. With cs_fill 0 they leave the result in
 * rdx, as glibc often does. */
        .macro CS_POISON
        movq cs_fill(%rip), %r9
        leaq -4096(%rsp), %r10
9:      movq %r9, (%r10)
        addq $8, %r10
        cmpq %rsp, %r10
        jb 9b
        movq %r9, %r8
        leaq cs_bad(%rip), %r10
        xorl %r11d, %r11d
        testq %r9, %r9
        setne %r11b
        cmovzq %r9, %r10
        .endm
        .macro CS_STUB name, target
        .globl \name
        .weak \target              /* each host defines only the callbacks its library calls */
\name:  pushq %rax
        testb $15, %spl
        jz 1f
        movl $1, cs_bad(%rip)
1:      call *\target@GOTPCREL(%rip)
        popq %rcx
        CS_POISON
        movq %r9, %rcx
        movq %r9, %rdx
        cmovzq %rax, %rdx          /* flags still hold the cs_fill test of CS_POISON */
        movq %r9, %rsi
        movq %r9, %rdi
        ret
        .endm
        .macro CS_SAME r, pat
        movabsq $\pat, %r10
        cmpq %r10, %\r
        jne 2f
        .endm
        .macro CS_XOR r, pat
        movabs $\pat, %rdx
        xor %\r, %rdx
        or %rdx, %rcx
        .endm
        .macro CS_PATS m
        \m rbx, 0x1111111111111111
        \m rbp, 0x2222222222222220
        \m r12, 0x3333333333333333
        \m r13, 0x4444444444444444
        \m r14, 0x5555555555555555
        \m r15, 0x0000000666666660
        .endm
        .macro CS_LOAD r, pat
        movabsq $\pat, %\r
        .endm
        .macro T2_PATS m
        \m rbx, 0x1122334455667788
        \m rbp, 0x66778899aabbccdd
        \m r12, 0x2233445566778899
        \m r13, 0x33445566778899aa
        \m r14, 0x445566778899aabb
        \m r15, 0x5566778899aabbcc
        .endm
        .macro CS_PUSH
        .set i, -16
        .irp r, rbx, rbp, r12, r13, r14, r15
        pushq %\r
        .cfi_adjust_cfa_offset 8
        .cfi_offset %\r, i
        .set i, i-8
        .endr
        .endm
        .macro CS_POP
        .irp r, r15, r14, r13, r12, rbp, rbx
        popq %\r
        .cfi_adjust_cfa_offset -8
        .cfi_restore %\r
        .endr
        .endm
        .macro LH_SLOTS check        /* lh_stack's 10 argument slots and the patterns above them */
        xorl %r10d, %r10d
1:      movabsq $0x7374000000000000, %r11
        leaq (%r11,%r10,8), %r11
        cmpq 88(%rsp), %r10
        jae 2f
        movq 48(%rsi,%r10,8), %r11
2:      .if \check
        cmpq %r11, (%rsp,%r10,8)
        jne 3f
        .else
        movq %r11, (%rsp,%r10,8)
        .endif
        incq %r10
        cmpq $10, %r10
        jb 1b
        .irp o, 96, 104, 112, 120, 128
        movabsq $0x7374000000000000+\o, %r11
        .if \check
        cmpq %r11, \o(%rsp)
        jne 3f
        .else
        movq %r11, \o(%rsp)
        .endif
        .endr
        .endm
        .macro LH_WORDS check        /* lh_call's 25 stack slots above the probe frame */
        xorl %r10d, %r10d
1:      movabsq $0x6c68000000000000, %r11
        addq %r10, %r11
        .if \check
        cmpq %r11, (%rsp,%r10)
        jne 2f
        .else
        movq %r11, (%rsp,%r10)
        .endif
        addq $8, %r10
        cmpq $200, %r10
        jb 1b
        .endm
        .text
        .globl cs_probe4
        .globl cs_probe_f
        .globl cs_bad
        .globl cs_fill
        .globl cs_open
cs_probe4:
        .cfi_startproc
        movq %rdi, %rax
        movq %rsi, %rdi
        movq %rdx, %rsi
        movq %rcx, %rdx
        movq %r8, %rcx
        movabsq $0x2d2d2d2d2d2d2d2d, %r11 /* "--------": every c-str test string has a '-' for a stale xmm0 to match */
        movq %r11, %xmm0
        jmp 1f
        .cfi_endproc
cs_probe_f:
        .cfi_startproc
        movq %rdi, %rax
1:      CS_PUSH
        subq $16, %rsp          /* saved MXCSR and x87 control word, with room beside each for the new one */
        .cfi_adjust_cfa_offset 16
        stmxcsr (%rsp)
        fnstcw 8(%rsp)
        movabsq $0x7777777777777778, %r11
        .rept 9                    /* the caller's stack: the call must not change it */
        pushq %r11
        .cfi_adjust_cfa_offset 8
        .endr
        CS_PATS CS_LOAD
        lock incq cs_open(%rip)    /* back to 0 only if the call returns here, not past the checks */
        CS_POISON
        call *%rax
        stmxcsr 76(%rsp)        /* control bits 6..15 may not change; status bits 0..5 may */
        fnstcw 84(%rsp)
        movl 72(%rsp), %r10d
        xorl 76(%rsp), %r10d
        testl $0xffc0, %r10d
        jz 4f
        movl $1, cs_bad(%rip)
4:      movzwl 80(%rsp), %r10d
        cmpw %r10w, 84(%rsp)
        je 5f
        movl $1, cs_bad(%rip)
5:      movl 72(%rsp), %r10d    /* the caller's control state back, with the status flags the call left */
        andl $0xffc0, %r10d
        movl 76(%rsp), %r11d
        andl $0x3f, %r11d
        orl %r11d, %r10d
        movl %r10d, 76(%rsp)
        ldmxcsr 76(%rsp)
        fldcw 80(%rsp)
        CS_PATS CS_SAME
        movabsq $0x7777777777777778, %r11
        .set i, 0
        .rept 9
        cmpq %r11, i(%rsp)
        jne 2f
        .set i, i+8
        .endr
        pushfq                     /* the direction flag must be clear */
        testl $0x400, (%rsp)
        leaq 8(%rsp), %rsp
        jz 3f
2:      cld
        movl $1, cs_bad(%rip)
3:      lock decq cs_open(%rip)
        addq $88, %rsp
        .cfi_adjust_cfa_offset -88
        CS_POP
        ret
        .cfi_endproc
/* How the hosts of fixtures/lib_host_util.aln call a library. lh_call(fn, a, b, c, d) calls fn(a, b, c, d) through
 * cs_probe4 above, and lh_call_i and lh_call_f are the same call for an int and a double result. The probe checks the
 * callee-saved patterns it set, nine caller stack slots and the direction flag, and it poisons scratch registers and
 * dead stack with cs_fill. Around it, this wrapper checks what the probe cannot check about itself: a pattern in every
 * callee-saved register comes back unchanged only when the library left the probe's saved copies alone, 25 more stack
 * slots above the probe frame hold patterns, and cs_bad must still be clear. Any of those changing stops the host on a
 * trap instruction. cs_open is read at the end of a host, after its threads have joined, because calls in flight on
 * other threads keep it nonzero here.
 *
 * lh_call_n(fn, args, n) calls fn with the n words at args, for the exports whose arguments spill to the stack.
 * lh_stack sets up those stack arguments inside the probe, so the same register, caller-stack and direction checks
 * cover the call, and it also checks that the library left its stack arguments and the slots above them alone.
 * lh_set_fill, lh_fill and lh_open expose the probe's fill and its open counter. lh_fn(f) returns f, which gives Alien
 * code the address of one of its own callbacks; lh_addr_<name>() returns the address of the linked function <name>. */
        .text
        .p2align 4
        .irp f, lh_call, lh_call_i, lh_call_f
        .globl \f
\f:
        .endr
        .cfi_startproc
        CS_PUSH
        subq $200, %rsp
        .cfi_adjust_cfa_offset 200
        LH_WORDS 0
        movabsq $0x6c68000000000001, %rbx
        movabsq $0x6c68000000000002, %rbp
        movabsq $0x6c68000000000003, %r12
        movabsq $0x6c68000000000004, %r13
        movabsq $0x6c68000000000005, %r14
        movabsq $0x6c68000000000006, %r15
        call cs_probe4
        cmpq $0, cs_bad(%rip)
        jne 2f
        cmpq $0, cs_bad+8(%rip)
        jne 2f
        LH_WORDS 1
        .set i, 1
        .irp r, rbx, rbp, r12, r13, r14, r15
        movabsq $0x6c68000000000000+i, %r11
        cmpq %r11, %\r
        jne 2f
        .set i, i+1
        .endr
        addq $200, %rsp
        .cfi_adjust_cfa_offset -200
        CS_POP
        ret
2:      ud2
        .cfi_endproc
        .globl lh_call_n
lh_call_n:                      /* lh_call_n(fn, args, n) is lh_call(lh_stack, fn, args, n, -) */
        movq %rdx, %rcx
        movq %rsi, %rdx
        movq %rdi, %rsi
        leaq lh_stack(%rip), %rdi
        jmp lh_call
lh_stack:                       /* lh_stack(fn, args, n): 10 stack slots at most, for n up to 16 */
        movq %rdi, %rax
        subq $136, %rsp
        movq %rsi, 80(%rsp)
        leaq -6(%rdx), %r10
        movq %r10, 88(%rsp)
        LH_SLOTS 0
        movq %rsi, %r10
        movq (%r10), %rdi
        movq 8(%r10), %rsi
        movq 16(%r10), %rdx
        movq 24(%r10), %rcx
        movq 32(%r10), %r8
        movq 40(%r10), %r9
        movq cs_fill(%rip), %r11
        leaq cs_bad(%rip), %r10
        testq %r11, %r11
        cmovzq %r11, %r10
        call *%rax
        movq %rax, %r8
        cmpq $10, 88(%rsp)      /* the count itself is in the checked frame */
        ja 3f
        movq 80(%rsp), %rsi
        LH_SLOTS 1
        movq %r8, %rax
        addq $136, %rsp
        ret
3:      ud2
        .irp f, lh_set_fill, lh_fill, lh_junk, lh_open, lh_fn
        .globl \f
        .endr
lh_set_fill:
        movq %rdi, cs_fill(%rip)
        xorl %eax, %eax
        ret
lh_fill:
        movq cs_fill(%rip), %rax
        ret
lh_junk:
        movl $0x40000008, %eax
        ret
lh_open:
        movq cs_open(%rip), %rax
        ret
lh_fn:
        movq %rdi, %rax
        ret
/* The library's pthread_setspecific in worker_detach_host.aln enters here first. A pool worker or a detach that calls
 * it with a misaligned stack traps, which the Alien hook itself cannot see: it has no way to read %rsp. */
        .globl lh_wd_setspecific
        .weak h_wd_setspecific
lh_wd_setspecific:
        movq %rsp, %rax
        andl $15, %eax
        cmpl $8, %eax
        jne 1f
        jmp *h_wd_setspecific@GOTPCREL(%rip)
1:      ud2
        .irp f, alien_lib_init, alien_lib_thread_detach, alien_lib_shutdown, rb_server, rb_connect, rb_pump, gl_twice, \
             gl_fan, alien_android_compute, and_par, and_fold, and_fut, alien_android_stat_ok, alien_android_bridge, \
             alien_android_sum16, gl_parked, bz_start, bz_stop, Java_com_example_AlienBridge_compute, \
             Java_com_example_AlienBridge_sum16
        .globl lh_addr_\f
        .weak \f                /* each host links only the functions it calls */
lh_addr_\f:
        movq \f@GOTPCREL(%rip), %rax
        ret
        .endr
        .text
        .p2align 4
        .globl cs_call_t2_add
        .weak p_fl_t2_add         /* defined only by pc_parity.aln; other hosts never call cs_call_t2_add */
        .type cs_call_t2_add, @function
cs_call_t2_add:
        .irp r, rbx, rbp, r12, r13, r14, r15
        push %\r
        .endr
        mov %rsp, %rax
        push %rax
        test $15, %rsp
        jnz 2f
        T2_PATS CS_LOAD
        call p_fl_t2_add
        pop %rcx
        xor %rsp, %rcx
        T2_PATS CS_XOR
        test %rcx, %rcx
        jz 3f
        mov $-999999999, %rax
        jmp 3f
2:      pop %rcx
        mov $-999999998, %rax
3:      .irp r, r15, r14, r13, r12, rbp, rbx
        pop %\r
        .endr
        ret
        .size cs_call_t2_add, .-cs_call_t2_add
        /* Start routine of the Test #14 busy thread (host_pc_x64.aln), so that the library is the first code to run on that
         * thread: calls word 0 of its argument with 3, stores the result in word 2 and sets word 6, waits until word 3 is
         * set, and returns the result of calling word 1. */
        .globl cs_busy_thread
cs_busy_thread:
        pushq %rbx
        movq %rdi, %rbx
        movl $3, %edi
        call *(%rbx)
        movq %rax, 16(%rbx)
        movq $1, 48(%rbx)
1:      pause
        cmpq $0, 24(%rbx)
        je 1b
        call *8(%rbx)
        cltq
        popq %rbx
        ret
#ifdef W4B_LIVE_SB
        .globl w4b_x64_slow_witness_stub
w4b_x64_slow_witness_stub:
        pushfq
        pushq %rax
        movq W4B_LIVE_SB, %rax
        movq %rax, w4b_st+16(%rip)
        lock incq w4b_st(%rip)
        cmpq $3, %rax
        je 1f
        lock incq w4b_st+8(%rip)
1:      popq %rax
        popfq
        jmp xfn_1
#endif
        .irp f, w4b_getauxval, w4b_reg_cb, w4b_probe_sb, w4b_nest_cb, w4b_actor_cb, mix_a_hop, \
             mix_a_actor_cb, mix_b_hop, mix_b_reg, mix_b_actor_cb
        CS_STUB \f, h_\f
        .endr
        .irp f, getenv, malloc, free, getpagesize, pthread_self, pthread_create, pthread_join, pthread_tryjoin_np, \
             pthread_getspecific, pthread_setspecific, pthread_key_create, pthread_key_delete, pthread_getattr_np
        CS_STUB w4b_\f, \f
        .endr
        .irp f, init, destroy, getstack, setstack, setstacksize, setdetachstate
        CS_STUB w4b_pthread_attr_\f, pthread_attr_\f
        .endr
        /* Negative control, driven by host_w4b_x64.aln: mode 1 flips an MXCSR rounding bit, 2 an x87 one, 3 sets
         * MXCSR status flags (allowed), 0 does nothing, 4 returns (MXCSR << 16) | control word. */
        .globl cs_fp_plant
cs_fp_plant:
        stmxcsr -8(%rsp)
        fnstcw -16(%rsp)
        cmpl $4, %edi
        jne 1f
        movl -8(%rsp), %eax
        shlq $16, %rax
        movzwl -16(%rsp), %ecx
        orq %rcx, %rax
        ret
1:      cmpl $1, %edi
        jne 2f
        xorl $0x4000, -8(%rsp)
        ldmxcsr -8(%rsp)
        jmp 4f
2:      cmpl $2, %edi
        jne 3f
        xorw $0x0400, -16(%rsp)
        fldcw -16(%rsp)
        jmp 4f
3:      cmpl $3, %edi
        jne 4f
        orl $0x3f, -8(%rsp)
        ldmxcsr -8(%rsp)
4:      movl $42, %eax
        ret
        .data
        .p2align 3
cs_bad: .quad 0, 0
cs_open: .quad 0
cs_fill: .quad 0x40000008
        .bss
        .p2align 12
        .globl cs_pad              /* linked last and made inaccessible, so a run past the library's data faults */
cs_pad: .zero 65536
        .section .note.GNU-stack,"",@progbits
