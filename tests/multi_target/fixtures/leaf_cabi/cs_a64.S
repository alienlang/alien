/* tests/multi_target/fixtures/leaf_cabi/cs_a64.S -- Test #11 callee-saved probe for AArch64 hosts: loads distinct
 * patterns into x19..x28 and d8..d15, calls fn, and sets cs_bad when any of them, sp, FPCR or the caller's lowest stack
 * bytes changed. cs_probe4(fn, a, b, c, d) passes four integer arguments; cs_probe_f(fn, d0..d3) leaves the doubles in
 * d0..d3. cs_call_t2_add(x, y) (host_parity.aln) calls p_fl_t2_add with patterns in x19..x22 and d8..d9, returning
 * -999999999 when any of them changed.
 * CS_POISON overwrites what an earlier call may have left in the scratch registers, so that a tested library cannot pass by
 * reading it. The probe runs it before the call. The value is a tagged pointer to nowhere, ruinous as a size, and no
 * address in its low 56 bits either, since the hardware may ignore the top byte.
 * The full probe, under -DW4B_LIVE or -DCS_FULL_PROBE, checks 2 KiB of caller stack with no gap before its saved
 * registers, whose checksum it also verifies. It counts calls that return past its checks in cs_open, and writes
 * cs_fill (which the host may set to 0) to the 4 KiB below sp and to x4..x7. cs_bad, cs_fill and cs_open are 64-bit
 * words, as in cs_x64.S. The default stays small for the per-PC signal probe, which calls it hundreds of thousands of times under SIGALRM and would spend its
 * signals in the poison loop. -DCS_FULL_PROBE is the probe alone, for hosts that link a libc, and that part of the file also
 * assembles as Mach-O; x18 stays untouched there, because Darwin reserves it.
 * With -DW4B_LIVE the file also serves host_w4b_a64.aln, and CS_CALL branches through x18, which Alien never reads. Every
 * callback and libc call of the library goes through a CS_STUB, which reports a misaligned sp and runs CS_POISON after the
 * call.
 * Two other parts of the hosts are objects of their own: -DA64_HOST_RT gives the entry points of the freestanding runtime,
 * and -DCS_PAGE_WORDS=<n> the data that precedes the library's. */
#if defined(A64_HOST_RT)
/* Entry points of the freestanding AArch64 Linux hosts that Alien cannot express: process start, clone (the child returns
 * on another stack) and calls that need the thread pointer. The rest of the runtime, and the layout of a thread block, are
 * in hosts/a64_host_rt.als. Also the kernel's way into the signal probe of hosts/a64_sig_probe.als. */
        .text
        .globl _start, _exit, pthread_create, pthread_self, pthread_getspecific, pthread_setspecific
_start: adrp x1, hrt_threads
        add x1, x1, :lo12:hrt_threads
        msr tpidr_el0, x1
        mov x0, sp
        bl hrt_main_init
        ldr x0, [sp]
        add x1, sp, #8
        add x2, x1, x0, lsl #3
        add x2, x2, #8                  /* envp, past argv and its null; generated main walks it */
        bl main
_exit:  mov x8, #94
        svc #0
pthread_self:
        mrs x0, tpidr_el0
        ret
pthread_getspecific:
        mrs x1, tpidr_el0
        b hrt_getspecific
pthread_setspecific:
        mrs x2, tpidr_el0
        b hrt_setspecific
pthread_create:
        stp x29, x30, [sp, #-32]!
        mov x29, sp
        str x0, [sp, #16]
        mov x0, x1
        mov x1, x2
        mov x2, x3
        bl hrt_thread_new
        tbnz x0, #63, 3f
        adrp x3, hrt_threads
        add x3, x3, :lo12:hrt_threads
        add x3, x3, x0
        ldr x1, [x3, #280]
        add x4, x3, #256
        mov x2, #0
        mov x0, #0xf00                  /* VM, FS, FILES, SIGHAND */
        movk x0, #0x2d, lsl #16         /* THREAD, SYSVSEM, SETTLS, CHILD_CLEARTID */
        mov x8, #220
        svc #0
        cbz x0, 1f
        mov x2, x0
        mov x1, x3
        ldr x0, [sp, #16]
        bl hrt_thread_started
        b 4f
1:      mov x29, #0
        ldr x0, [x3, #288]              /* the thread function, then each key destructor */
2:      mov x9, x0
        mrs x1, tpidr_el0
        ldr x0, [x1, #296]
#ifdef W4B_LIVE                         /* host_w4b_a64.aln: these are library functions, so probe them too (cs_a64.S) */
        mov x1, x0
        mov x0, x9
        adrp x2, cs_fill                /* clone left the thread block and its futex in x3 and x4 */
        ldr x2, [x2, :lo12:cs_fill]
        mov x3, x2
        mov x4, x2
        bl cs_probe4
#else
        blr x9
#endif
        mrs x1, tpidr_el0
        bl hrt_thread_next
        cbnz x0, 2b
        mov x8, #93
        svc #0
3:      neg x0, x0
4:      ldp x29, x30, [sp], #32
        ret
        .globl cabi_sig_entry, cabi_sig_restorer, cabi_sig_sp0
cabi_sig_entry:                         /* (signo, siginfo, ucontext) */
        add x2, x2, #184                /* x0..x30, sp, pc */
        ldr x1, [x2, #256]
        ldr w1, [x1]
        adrp x0, cabi_sig_sp0
        ldr x0, [x0, :lo12:cabi_sig_sp0]
        cbz x0, 1f
        ldr x0, [x0]
1:      b cabi_sig_hit
cabi_sig_restorer:
        mov x8, #139
        svc #0
        .bss
        .p2align 3
cabi_sig_sp0: .zero 8                   /* address of the word with the probe's entry sp, or 0 */
#elif defined(CS_PAGE_WORDS)
/* Heads the page that holds the initialized data of the library under test (host_w4b_a64.aln), which is linked right after
 * it. The first word is what a data address without its low 12 bits reads; the host sets it. The rest are tagged pointers to
 * nowhere, for a scan that starts too early. CS_PAGE_WORDS and CS_PAGE_ZEROS move the library's data and zeroed data within
 * their pages, so that a wrong address hits something else in each of the two executables. */
        .data
        .p2align 12
        .globl cs_page
cs_page: .quad 0
        .rept CS_PAGE_WORDS
        .quad 0x4055555555555505
        .endr
        .bss
        .zero CS_PAGE_ZEROS
#else
#if defined(W4B_LIVE) || defined(CS_FULL_PROBE)
#define CS_FULL 1
#endif
#ifdef __APPLE__
#define CS_SYM(n) _##n
        .macro CS_ADDR r, sym
        adrp \r, \sym@PAGE
        add \r, \r, \sym@PAGEOFF
        .endm
#else
#define CS_SYM(n) n
        .macro CS_ADDR r, sym
        adrp \r, \sym
        add \r, \r, :lo12:\sym
        .endm
#endif
        .macro CS_BAD
        CS_ADDR x9, CS_SYM(cs_bad)
        mov w10, #1
        str w10, [x9]
        .endm
        .macro CS_CALL op                /* go to x16 through x18, which Alien never reads: a valid address is no junk */
#ifdef W4B_LIVE
        mov x18, x16
        mov x16, x9
        \op x18
#else
        \op x16
#endif
        .endm
        .macro CS_POISON
#ifdef CS_FULL
        CS_ADDR x9, CS_SYM(cs_fill)
        ldr x9, [x9]
        sub x10, sp, #4096
9:      stp x9, x9, [x10], #16
        cmp sp, x10
        b.hi 9b
#else
        movz x9, #0xd801
        movk x9, #0x96b2, lsl #16
        movk x9, #0x3e71, lsl #32
        movk x9, #0x4a5c, lsl #48
#endif
        .irp r, 8, 10, 11, 12, 13, 14, 15, 17
        mov x\r, x9
        .endr
        .irp r, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31
        fmov d\r, x9
        .endr
        cmp x9, #0                      /* leaves ne, or eq for a fill of 0 */
        .endm
        .macro CS_SAVED op
        \op x19, x20, [sp]
        \op x21, x22, [sp, #16]
        \op x23, x24, [sp, #32]
        \op x25, x26, [sp, #48]
        \op x27, x28, [sp, #64]
        \op d8, d9, [sp, #80]
        \op d10, d11, [sp, #96]
        \op d12, d13, [sp, #112]
        \op d14, d15, [sp, #128]
        .endm
#ifdef CS_FULL
        .set CS_SLOTS, 128              /* 16-byte caller stack slots that the callee must leave alone */
        .set CS_FRAME, 176              /* saved registers, the pattern mask, FPCR, their checksum and one pattern word */
        .if 16 * CS_SLOTS != 2048
        .error "the full probe's caller-stack window is 2 KiB; its self-test writes at fixed offsets in it"
        .endif
#else
        .set CS_SLOTS, 1
        .set CS_FRAME, 160
#endif
        .macro CS_SUM                   /* checksum of the saved area at sp, in x11; any single changed word changes the sum */
        mov x11, #0
        mov x12, #0
8:      ldr x13, [sp, x12]
        eor x11, x11, x13
        ror x11, x11, #7
        add x12, x12, #8
        cmp x12, #160
        b.lo 8b
        .endm
        .macro CS_PAT reg, v             /* \v in all four halfwords */
        movz \reg, #0x\v
        movk \reg, #0x\v, lsl #16
        movk \reg, #0x\v, lsl #32
        movk \reg, #0x\v, lsl #48
        .endm
        .macro CS_COUNT op               /* cs_open goes back to 0 only if calls return to the probe, not past its checks */
#ifdef CS_FULL
        CS_ADDR x9, CS_SYM(cs_open)
8:      ldxr x10, [x9]
        \op x10, x10, #1
        stxr w11, x10, [x9]
        cbnz w11, 8b
#endif
        .endm
        .macro CS_SAME reg              /* count \reg in x10 unless it equals x9 under the mask x17 */
        and x9, x9, x17
        cmp \reg, x9
        cinc x10, x10, ne
        .endm
        .text
        .globl CS_SYM(cs_probe4)
        .globl CS_SYM(cs_probe_f)
        .globl CS_SYM(cs_bad)
CS_SYM(cs_probe4):
        mov x16, x0
        mov x0, x1
        mov x1, x2
        mov x2, x3
        mov x3, x4
#ifdef CS_FULL
        CS_ADDR x4, CS_SYM(cs_fill)
        ldr x4, [x4]
        mov x5, x4
        mov x6, x4
        mov x7, x4
#endif
        b 1f
CS_SYM(cs_probe_f):
        mov x16, x0
1:      stp x29, x30, [sp, #-16]!
        mov x29, sp
        sub sp, sp, #CS_FRAME
        CS_SAVED stp
        mov x17, #-1
#ifdef CS_FULL
        CS_ADDR x9, CS_SYM(cs_fill)      /* a fill of 0 also clears the patterns, for faults that need a small stale value */
        ldr x9, [x9]
        cmp x9, #0
        csel x17, x17, xzr, ne
#endif
        mrs x9, fpcr                    /* status bits there may change (FPSR), these may not */
        stp x17, x9, [sp, #144]
        .irp r, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28
        CS_PAT x\r, \r\r
        and x\r, x\r, x17
        .endr
        .irp r, 8, 9, 10, 11, 12, 13, 14, 15
        CS_PAT x9, \r\r
        and x9, x9, x17
        fmov d\r, x9
        .endr
#ifdef CS_FULL
        CS_SUM
        stp x11, x19, [sp, #160]
#endif
        mov x10, #CS_SLOTS
2:      stp x19, x20, [sp, #-16]!
        subs x10, x10, #1
        b.ne 2b
        CS_COUNT add
        CS_POISON
        CS_CALL blr
        mov x10, #0
        ldr x17, [x29, #(144 - CS_FRAME)]
        .irp r, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28
        CS_PAT x9, \r\r
        CS_SAME x\r
        .endr
        .irp r, 8, 9, 10, 11, 12, 13, 14, 15
        fmov x11, d\r
        CS_PAT x9, \r\r
        CS_SAME x11
        .endr
        sub x9, x29, #(CS_FRAME + 16 * CS_SLOTS)
        cmp sp, x9
        cinc x10, x10, ne
        mov sp, x9
        mov x13, #CS_SLOTS
2:      ldp x11, x12, [sp], #16
        CS_PAT x9, 1919
        CS_SAME x11
        CS_PAT x9, 2020
        CS_SAME x12
        subs x13, x13, #1
        b.ne 2b
#ifdef CS_FULL
        CS_SUM                          /* sp is back at the saved area, which the canary alone cannot vouch for */
        ldp x12, x13, [sp, #160]
        cmp x11, x12
        cinc x10, x10, ne
        CS_PAT x9, 1919
        CS_SAME x13
#endif
        ldr x9, [x29, #(152 - CS_FRAME)]
        mrs x11, fpcr
        cmp x11, x9
        cinc x10, x10, ne
        msr fpcr, x9
        cbz x10, 3f
        CS_BAD
3:      CS_COUNT sub
        CS_SAVED ldp
        mov sp, x29
        ldp x29, x30, [sp], #16
        ret
#ifdef CS_FULL
/* Negative control for the probe itself: 0 only when a clean call stays clean and writes at fixed offsets in the canary,
 * at both ends of the saved area and to their checksum each set cs_bad. Fixed offsets pin the window's size, since a
 * smaller one would put the saved registers where the canary belongs. The host's registers are saved here,
 * because a probed call that corrupts the saved area would otherwise hand the damage back to its caller. */
        .globl CS_SYM(cs_probe_selftest)
CS_SYM(cs_probe_selftest):
        sub sp, sp, #176
        stp x29, x30, [sp, #160]
        add x29, sp, #160
        CS_SAVED stp
        mov x28, #0
        adr x0, 1f
        bl 4f
        cmp x0, #42                     /* the result and cs_bad stay separate verdicts, here and below */
        b.ne 5f
        cbnz x10, 5f
        adr x0, 2f
        bl 4f
        cmp x0, #42
        b.ne 5f
        cbz x10, 5f
        adr x0, 3f
        bl 4f
        cmp x0, #42
        b.ne 5f
        cbz x10, 5f
        adr x0, 7f
        bl 4f
        cmp x0, #42
        b.ne 5f
        cbz x10, 5f
        adr x0, 8f
        bl 4f
        cmp x0, #42
        b.ne 5f
        cbz x10, 5f
        adr x0, 9f
        bl 4f
        cmp x0, #42
        b.ne 5f
        cbz x10, 5f
        b 6f
5:      mov x28, #1
6:      CS_ADDR x9, CS_SYM(cs_bad)
        str xzr, [x9]
        mov x0, x28
        CS_SAVED ldp
        ldp x29, x30, [sp, #160]
        add sp, sp, #176
        ret
4:      stp x29, x30, [sp, #-16]!
        CS_ADDR x9, CS_SYM(cs_bad)
        str xzr, [x9]
        mov x1, #0
        mov x2, #0
        mov x3, #0
        mov x4, #0
        bl CS_SYM(cs_probe4)
        CS_ADDR x9, CS_SYM(cs_bad)
        ldr x10, [x9]
        ldp x29, x30, [sp], #16
        ret
1:      mov x0, #42
        ret
2:      ldr x9, [sp, #512]              /* the first word above the window the probe used to check */
        eor x9, x9, #1
        str x9, [sp, #512]
        mov x0, #42
        ret
3:      ldr x9, [sp, #(16 * CS_SLOTS)]  /* the saved x19, right above the canary */
        eor x9, x9, #1
        str x9, [sp, #(16 * CS_SLOTS)]
        mov x0, #42
        ret
7:      ldr x9, [sp, #(16 * CS_SLOTS + 160)] /* the checksum itself */
        eor x9, x9, #1
        str x9, [sp, #(16 * CS_SLOTS + 160)]
        mov x0, #42
        ret
8:      ldr x9, [sp, #2040]             /* the second word of the last canary slot */
        eor x9, x9, #1
        str x9, [sp, #2040]
        mov x0, #42
        ret
9:      ldr x9, [sp, #2184]             /* the saved d15, which only the checksum covers */
        eor x9, x9, #1
        str x9, [sp, #2184]
        mov x0, #42
        ret
#endif
#ifndef __APPLE__
        .text
        .p2align 4
        .globl cs_call_t2_add
        .weak p_fl_t2_add         /* defined only by pc_parity.aln; other hosts never call cs_call_t2_add */
        .type cs_call_t2_add, %function
cs_call_t2_add:
        stp x29, x30, [sp, #-64]!
        mov x29, sp
        stp x19, x20, [sp, #16]
        stp x21, x22, [sp, #32]
        stp d8, d9, [sp, #48]
        movz x19, #0x1234
        movk x19, #0x5678, lsl #16
        movz x20, #0x9abc
        movk x20, #0xdef0, lsl #16
        movz x21, #0x2468
        movk x21, #0xace0, lsl #16
        movz x22, #0x1357
        movk x22, #0x9bdf, lsl #16
        fmov d8, x21
        fmov d9, x22
        bl p_fl_t2_add
        movz x9, #0x1234
        movk x9, #0x5678, lsl #16
        eor x10, x19, x9
        movz x9, #0x9abc
        movk x9, #0xdef0, lsl #16
        eor x11, x20, x9
        orr x10, x10, x11
        movz x9, #0x2468
        movk x9, #0xace0, lsl #16
        eor x11, x21, x9
        orr x10, x10, x11
        fmov x11, d8
        eor x11, x11, x9
        orr x10, x10, x11
        movz x9, #0x1357
        movk x9, #0x9bdf, lsl #16
        eor x11, x22, x9
        orr x10, x10, x11
        fmov x11, d9
        eor x11, x11, x9
        orr x10, x10, x11
        cbz x10, 1f
        movn x0, #0xc9fe
        movk x0, #0xc465, lsl #16
1:      ldp d8, d9, [sp, #48]
        ldp x21, x22, [sp, #32]
        ldp x19, x20, [sp, #16]
        ldp x29, x30, [sp], #64
        ret
        .size cs_call_t2_add, .-cs_call_t2_add
#endif
#ifdef W4B_LIVE
        .macro CS_STUB name, target
        .globl \name
\name:  stp x29, x30, [sp, #-16]!
        mov x9, sp
        tst x9, #15
        b.eq 1f
        CS_BAD
1:      bl \target
        CS_POISON
        .irp r, 1, 2, 3, 4, 5, 6, 7, 16
        mov x\r, x9
        .endr
        .irp r, 0, 1, 2, 3, 4, 5, 6, 7
        fmov d\r, x9
        .endr
        ldp x29, x30, [sp]
        stp x9, x9, [sp], #16           /* a stale return address would lead back into the library */
        ret
        .endm
        .irp f, probe_sb, nest_cb, actor_cb
        CS_STUB w4b_a64_\f, h_w4b_a64_\f
        .endr
        .irp f, self, create, join, tryjoin_np, getspecific, setspecific, key_create, key_delete, getattr_np, attr_init, \
             attr_destroy, attr_getstack, attr_setstack
        CS_STUB w4b_pthread_\f, pthread_\f
        .endr
        /* w4a3_raw_call loads the arguments and calls this; it goes on to cs_target. */
        .globl cs_enter, cs_target
cs_enter:
        CS_POISON
        adrp x16, cs_target
        ldr x16, [x16, :lo12:cs_target]
        CS_CALL br
        /* Body-entry witness of Test #13g: the host points the one `bl xfn_1` of xa_lf_slow_a64_leaf_read at it. It
         * records the live TC[320] in w4b_host_state.als (word 0 calls, 1 values other than 3, 2 last value) and jumps
         * to xfn_1 with every register and flag intact. */
        .globl w4b_a64_slow_witness_stub
w4b_a64_slow_witness_stub:
        stp x9, x10, [sp, #-48]!
        stp x11, x12, [sp, #16]
        str x13, [sp, #32]
        mrs x13, nzcv
        ldr x9, [x28, #320]
        adrp x10, w4b_st
        add x10, x10, :lo12:w4b_st
        str x9, [x10, #16]
        subs x9, x9, #3                 /* first count the call, then a wrong value */
1:      ldxr x11, [x10]
        add x11, x11, #1
        stxr w12, x11, [x10]
        cbnz w12, 1b
        add x10, x10, #8
        cbz x9, 2f
        mov x9, #0
        b 1b
2:      msr nzcv, x13
        ldr x13, [sp, #32]
        ldp x11, x12, [sp, #16]
        ldp x9, x10, [sp], #48
        b xfn_1
        /* Make a patched instruction at x0 visible to the instruction fetch. */
        .globl cs_flush
cs_flush:
        dc cvau, x0
        dsb ish
        ic ivau, x0
        dsb ish
        isb
        ret
        /* dlsym over the symbols that the host asks for: 32-byte names, each followed by its address. */
        .globl dlsym
        .weak xa_lf_slow_a64_one_gpr_trap  /* only a build that gives this export a fast path has it */
dlsym:  mov x0, x1
        adrp x1, 1f
        add x1, x1, :lo12:1f
        mov x2, #(2f - 1f)
        b hrt_dlsym
        .section .rodata
        .p2align 3
1:
        .irp s, alien_lib_init, alien_lib_thread_detach, alien_lib_shutdown, alien_last_error, a64_leaf_read, \
             xa_lf_slow_a64_leaf_read, a64_leaf_write, a64_probe_entry, a64_nest_cleanup, a64_inner_cstr, a64_actor_run, \
             a64_zero_i64, a64_zero_f64, a64_one_gpr, a64_one_gpr_trap, a64_one_fpr_trap, a64_mix_1g_10f, a64_mix_10g_1f, \
             xa_lf_slow_a64_one_gpr_trap, xfn_1, rt_lib_tc_count, rt_lib_err_active, rt_lib_tc_key, \
             w4b_a64_slow_witness_stub, cs_bad, cs_open, cs_fill, cs_page, cs_pad, cs_enter, cs_target, w4a3_raw_call, hrt_threads, __ehdr_start
3:      .ascii "\s"
        .zero 32 - (. - 3b)
        .quad \s
        .endr
2:
        .data
        .p2align 3
cs_target: .quad 0
        .bss
        .p2align 12
        .globl cs_pad                   /* linked last and made inaccessible, so a run past the library's data faults */
cs_pad: .zero 65536
#endif
#ifdef CS_FULL_PROBE
/* The AArch64 lh_* calls of cs_x64.S, for the hosts of fixtures/lib_host_util.aln; see there for what each layer
 * checks. This wrapper keeps x29 pointing at its own frame record, so the probe saves a real frame pointer and a
 * library that writes the probe's saved copy is caught by the comparison after the call. */
        .p2align 4
        .irp f, CS_SYM(lh_call), CS_SYM(lh_call_i), CS_SYM(lh_call_f)
        .globl \f
\f:
        .endr
        sub sp, sp, #336
        stp x29, x30, [sp, #320]
        add x29, sp, #320
        stp x19, x20, [sp, #176]
        stp x21, x22, [sp, #192]
        stp x23, x24, [sp, #208]
        stp x25, x26, [sp, #224]
        stp x27, x28, [sp, #240]
        stp d8, d9, [sp, #256]
        stp d10, d11, [sp, #272]
        stp d12, d13, [sp, #288]
        stp d14, d15, [sp, #304]
        mov x12, #0x6c68000000000000
        mov x10, #0
1:      add x11, x12, x10
        str x11, [sp, x10]
        add x10, x10, #8
        cmp x10, #176
        b.lo 1b
        .irp r, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28
        add x\r, x12, #\r
        .endr
        .irp r, 8, 9, 10, 11, 12, 13, 14, 15
        add x11, x12, #\r
        fmov d\r, x11
        .endr
        bl CS_SYM(cs_probe4)
        CS_ADDR x10, CS_SYM(cs_bad)
        ldp x10, x11, [x10]
        orr x10, x10, x11
        cbnz x10, 2f
        add x11, sp, #320
        cmp x29, x11
        b.ne 2f
        mov x12, #0x6c68000000000000
        mov x10, #0
1:      add x11, x12, x10
        ldr x13, [sp, x10]
        cmp x13, x11
        b.ne 2f
        add x10, x10, #8
        cmp x10, #176
        b.lo 1b
        .irp r, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28
        sub x11, x\r, #\r
        cmp x11, x12
        b.ne 2f
        .endr
        .irp r, 8, 9, 10, 11, 12, 13, 14, 15
        fmov x11, d\r
        sub x11, x11, #\r
        cmp x11, x12
        b.ne 2f
        .endr
        ldp x19, x20, [sp, #176]
        ldp x21, x22, [sp, #192]
        ldp x23, x24, [sp, #208]
        ldp x25, x26, [sp, #224]
        ldp x27, x28, [sp, #240]
        ldp d8, d9, [sp, #256]
        ldp d10, d11, [sp, #272]
        ldp d12, d13, [sp, #288]
        ldp d14, d15, [sp, #304]
        ldp x29, x30, [sp, #320]
        add sp, sp, #336
        ret
2:      brk #1
        .globl CS_SYM(lh_call_n)
CS_SYM(lh_call_n):                 /* lh_call_n(fn, args, n) is lh_call(lh_stack, fn, args, n, -) */
        mov x3, x2
        mov x2, x1
        mov x1, x0
        adr x0, lh_stack
        b CS_SYM(lh_call)
lh_stack:                       /* lh_stack(fn, args, n): 8 stack slots at most, for n up to 16 */
        mov x16, x0
        sub sp, sp, #96
        str x1, [sp, #64]
        sub x10, x2, #8
        str x10, [sp, #72]
        str x30, [sp, #80]
        mov x12, #0x7374000000000000
        add x11, x12, #88
        str x11, [sp, #88]
        mov x10, #0
1:      add x11, x12, x10, lsl #3
        ldr x13, [sp, #72]
        cmp x10, x13
        b.hs 2f
        add x13, x1, #64
        ldr x11, [x13, x10, lsl #3]
2:      str x11, [sp, x10, lsl #3]
        add x10, x10, #1
        cmp x10, #8
        b.lo 1b
        ldr x9, [sp, #64]
        ldp x0, x1, [x9]
        ldp x2, x3, [x9, #16]
        ldp x4, x5, [x9, #32]
        ldp x6, x7, [x9, #48]
        CS_ADDR x9, CS_SYM(cs_fill)
        ldr x9, [x9]
        .irp r, 8, 10, 11, 12, 13, 14, 15, 17
        mov x\r, x9
        .endr
        blr x16
        mov x8, x0
        ldr x10, [sp, #72]
        cmp x10, #8
        b.hi 3f
        ldr x1, [sp, #64]
        mov x12, #0x7374000000000000
        mov x10, #0
1:      add x11, x12, x10, lsl #3
        ldr x13, [sp, #72]
        cmp x10, x13
        b.hs 2f
        add x13, x1, #64
        ldr x11, [x13, x10, lsl #3]
2:      ldr x13, [sp, x10, lsl #3]
        cmp x13, x11
        b.ne 3f
        add x10, x10, #1
        cmp x10, #8
        b.lo 1b
        add x11, x12, #88
        ldr x13, [sp, #88]
        cmp x13, x11
        b.ne 3f
        mov x0, x8
        ldr x30, [sp, #80]
        add sp, sp, #96
        ret
3:      brk #1
        .irp f, CS_SYM(lh_set_fill), CS_SYM(lh_fill), CS_SYM(lh_junk), CS_SYM(lh_open), CS_SYM(lh_fn)
        .globl \f
        .endr
CS_SYM(lh_set_fill):                    /* any nonzero request means the tagged junk, which Alien integers can't hold */
        cbz x0, 1f
        movz x0, #0x5501
        movk x0, #0x5555, lsl #16
        movk x0, #0x5555, lsl #32
        movk x0, #0x4055, lsl #48
1:      CS_ADDR x9, CS_SYM(cs_fill)
        str x0, [x9]
        mov x0, #0
        ret
CS_SYM(lh_fill):                        /* unused arguments get a junk value Alien can pass, or 0 with the zero fill */
        CS_ADDR x9, CS_SYM(cs_fill)
        ldr x0, [x9]
        cbz x0, 1f
        movz x0, #8
        movk x0, #0x4000, lsl #16
1:      ret
CS_SYM(lh_junk):
        movz x0, #8
        movk x0, #0x4000, lsl #16
        ret
CS_SYM(lh_open):
        CS_ADDR x9, CS_SYM(cs_open)
        ldr x0, [x9]
        ret
CS_SYM(lh_fn):
        ret
#ifndef __APPLE__
        .irp f, alien_lib_init, alien_lib_thread_detach, alien_lib_shutdown, rb_server, rb_connect, rb_pump, gl_twice, \
             gl_fan, alien_android_compute, and_par, and_fold, and_fut, alien_android_stat_ok, alien_android_bridge, \
             alien_android_sum16, gl_parked, bz_start, bz_stop, Java_com_example_AlienBridge_compute, \
             Java_com_example_AlienBridge_sum16
        .globl lh_addr_\f
        .weak \f                /* each host links only the functions it calls */
lh_addr_\f:
        adrp x0, :got:\f
        ldr x0, [x0, :got_lo12:\f]
        ret
        .endr
#endif
#endif
        .data
        .p2align 3
#ifdef CS_FULL
        .globl CS_SYM(cs_fill)
        .globl CS_SYM(cs_open)
CS_SYM(cs_fill): .quad 0x4055555555555501
CS_SYM(cs_open): .quad 0
#endif
CS_SYM(cs_bad): .quad 0, 0
#endif
