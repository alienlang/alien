// [Alien pure view (rust) | 47 fns, 0 structs | 0 effectful]

/// Return the byte size of the 16-byte-aligned AArch64 saved context frame (160 bytes).
pub fn xa_acr_a64_frame_bytes() -> Val {
    160
}

/// Return the byte size reserved below 16-byte-aligned stack_top for a fresh synthesized frame (160 bytes).
pub fn xa_acr_a64_init_frame_bytes() -> Val {
    160
}

/// Return the byte offset of saved x29 (frame pointer) from saved_sp.
pub fn xa_acr_a64_saved_x29_off() -> Val {
    0
}

/// Return the byte offset of saved x30 (link register) from saved_sp.
pub fn xa_acr_a64_saved_x30_off() -> Val {
    8
}

/// Return the byte offset of saved x19 (callee-saved GC root 0) from saved_sp.
pub fn xa_acr_a64_saved_x19_off() -> Val {
    16
}

/// Return the byte offset of saved x20 (callee-saved GC root 1) from saved_sp.
pub fn xa_acr_a64_saved_x20_off() -> Val {
    24
}

/// Return the byte offset of saved x21 (callee-saved GC root 2) from saved_sp.
pub fn xa_acr_a64_saved_x21_off() -> Val {
    32
}

/// Return the byte offset of saved x22 (callee-saved GC root 3) from saved_sp.
pub fn xa_acr_a64_saved_x22_off() -> Val {
    40
}

/// Return the byte offset of saved x23 (callee-saved raw GPR 0) from saved_sp.
pub fn xa_acr_a64_saved_x23_off() -> Val {
    48
}

/// Return the byte offset of saved x24 (callee-saved raw GPR 1) from saved_sp.
pub fn xa_acr_a64_saved_x24_off() -> Val {
    56
}

/// Return the byte offset of saved x25 (callee-saved raw GPR 2) from saved_sp.
pub fn xa_acr_a64_saved_x25_off() -> Val {
    64
}

/// Return the byte offset of saved x26 (heap-limit / hl) from saved_sp.
pub fn xa_acr_a64_saved_x26_off() -> Val {
    72
}

/// Return the byte offset of saved x27 (heap-ptr / hp) from saved_sp.
pub fn xa_acr_a64_saved_x27_off() -> Val {
    80
}

/// Return the byte offset of the 8-byte alignment pad slot from saved_sp.
pub fn xa_acr_a64_saved_pad_off() -> Val {
    88
}

/// Return the byte offset of saved d8 (callee-saved FP 0) from saved_sp.
pub fn xa_acr_a64_saved_d8_off() -> Val {
    96
}

/// Return the byte offset of saved d9 (callee-saved FP 1) from saved_sp.
pub fn xa_acr_a64_saved_d9_off() -> Val {
    104
}

/// Return the byte offset of saved d10 (callee-saved FP 2) from saved_sp.
pub fn xa_acr_a64_saved_d10_off() -> Val {
    112
}

/// Return the byte offset of saved d11 (callee-saved FP 3) from saved_sp.
pub fn xa_acr_a64_saved_d11_off() -> Val {
    120
}

/// Return the byte offset of saved d12 (callee-saved FP 4) from saved_sp.
pub fn xa_acr_a64_saved_d12_off() -> Val {
    128
}

/// Return the byte offset of saved d13 (callee-saved FP 5) from saved_sp.
pub fn xa_acr_a64_saved_d13_off() -> Val {
    136
}

/// Return the byte offset of saved d14 (callee-saved FP 6) from saved_sp.
pub fn xa_acr_a64_saved_d14_off() -> Val {
    144
}

/// Return the byte offset of saved d15 (callee-saved FP 7) from saved_sp.
pub fn xa_acr_a64_saved_d15_off() -> Val {
    152
}

/// Return the pinned AArch64 Thread Context (TC) register number (x28).
pub fn xa_acr_a64_tc_reg() -> Val {
    28
}

/// Return the pinned AArch64 heap-limit (hl) register number (x26).
pub fn xa_acr_a64_hl_reg() -> Val {
    26
}

/// Return the pinned AArch64 heap-pointer (hp) register number (x27).
pub fn xa_acr_a64_hp_reg() -> Val {
    27
}

/// Return the byte size of an Alien AArch64 Thread Context block (131072 bytes).
pub fn xa_acr_a64_tc_bytes() -> Val {
    131072
}

/// Return the byte offset of the initial nursery hp field inside TC (16).
pub fn xa_acr_a64_tc_hp_off() -> Val {
    16
}

/// Return the byte offset of the initial nursery hl field inside TC (24).
pub fn xa_acr_a64_tc_hl_off() -> Val {
    24
}

/// Return the byte offset of the green actor pointer slot inside TC (122888).
pub fn xa_acr_a64_tc_actor_off() -> Val {
    122888
}

/// Return the canonical Alien tagged nil value (7) seeded into fresh context root registers.
pub fn xa_acr_a64_nil_val() -> Val {
    7
}

/// Return the Linux AArch64 SYS_write syscall number (64).
pub fn xa_acr_a64_sys_write() -> Val {
    64
}

/// Return the Linux AArch64 SYS_exit_group syscall number (94).
pub fn xa_acr_a64_sys_exit_group() -> Val {
    94
}

/// Return the Linux AArch64 SYS_munmap syscall number (215).
pub fn xa_acr_a64_sys_munmap() -> Val {
    215
}

/// Return the Linux AArch64 SYS_mmap syscall number (222).
pub fn xa_acr_a64_sys_mmap() -> Val {
    222
}

/// Return the Linux AArch64 SYS_mprotect syscall number (226).
pub fn xa_acr_a64_sys_mprotect() -> Val {
    226
}

/// Return the deterministic process exit code (125) on rt_acr_a64_ctx_switch contract violation.
pub fn xa_acr_a64_fail_exit_code() -> Val {
    125
}

/// Return the deterministic process exit code (124) if a green context entry function illegally returns.
pub fn xa_acr_a64_tramp_exit_code() -> Val {
    124
}

/// Emit a syscall-free switch preserving AAPCS64/Alien callee-saves and updating both x28 and TPIDR_EL0.
/// Validate before touching either stack or TC; restore d8..d15 with paired loads.
pub fn xa_acr_a64_switch_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_a64_ctx_switch"],
        vec![sym("lbl"), "rt_acr_ctx_switch"],
        vec![sym("cbz"), 0, "rt_acr_a64_ctx_switch.fail"],
        vec![sym("cbz"), 1, "rt_acr_a64_ctx_switch.fail"],
        vec![sym("cbz"), 2, "rt_acr_a64_ctx_switch.fail"],
        vec![sym("orr-r"), 9, 0, 2],
        vec![sym("tst-bm"), 9, 0, 2],
        vec![sym("bcond"), "ne", "rt_acr_a64_ctx_switch.fail"],
        vec![sym("mov-rr"), 9, 31],
        vec![sym("orr-r"), 9, 9, 1],
        vec![sym("tst-bm"), 9, 0, 3],
        vec![sym("bcond"), "ne", "rt_acr_a64_ctx_switch.fail"],
        vec![sym("stp-pre"), 29, 30, 31, -20],
        vec![sym("stp-off"), 19, 20, 31, 2],
        vec![sym("stp-off"), 21, 22, 31, 4],
        vec![sym("stp-off"), 23, 24, 31, 6],
        vec![sym("stp-off"), 25, 26, 31, 8],
        vec![sym("stp-off"), 27, 31, 31, 10],
        vec![sym("stp-d-off"), 8, 9, 31, 12],
        vec![sym("stp-d-off"), 10, 11, 31, 14],
        vec![sym("stp-d-off"), 12, 13, 31, 16],
        vec![sym("stp-d-off"), 14, 15, 31, 18],
        vec![sym("mov-rr"), 9, 31],
        vec![sym("str-x"), 9, 0, 0],
        vec![sym("mov-rr"), 28, 2],
        vec![sym("msr-tpidr"), 28],
        vec![sym("mov-rr"), 31, 1],
        vec![sym("ldp-d-off"), 8, 9, 31, 12],
        vec![sym("ldp-d-off"), 10, 11, 31, 14],
        vec![sym("ldp-d-off"), 12, 13, 31, 16],
        vec![sym("ldp-d-off"), 14, 15, 31, 18],
        vec![sym("ldr-x"), 27, 31, 80],
        vec![sym("ldp-off"), 25, 26, 31, 8],
        vec![sym("ldp-off"), 23, 24, 31, 6],
        vec![sym("ldp-off"), 21, 22, 31, 4],
        vec![sym("ldp-off"), 19, 20, 31, 2],
        vec![sym("ldp-post"), 29, 30, 31, 20],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_a64_ctx_switch.fail"],
        vec![sym("movz"), 0, 125, 0],
        vec![sym("movz"), 8, 94, 0],
        vec![sym("svc"), 0],
        vec![sym("b"), "rt_acr_a64_ctx_switch.fail"]
    ]
}

/// Emit forward AArch64 assembler IR for rt_acr_a64_ctx_trampoline, which extracts (entry_fn, arg0)
/// from (x19, x20), zeroes x29 (terminal FP), initializes Alien GC root registers (x19..x22) to
/// canonical nil (7), invokes entry_fn(arg0) via blr, and fail-stops with exit_group(124) on return.
pub fn xa_acr_a64_trampoline_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_a64_ctx_trampoline"],
        vec![sym("mov-rr"), 16, 19],
        vec![sym("mov-rr"), 0, 20],
        vec![sym("cbz"), 16, "rt_acr_a64_ctx_trampoline.trap"],
        vec![sym("movz"), 29, 0, 0],
        vec![sym("movz"), 19, 7, 0],
        vec![sym("movz"), 20, 7, 0],
        vec![sym("movz"), 21, 7, 0],
        vec![sym("movz"), 22, 7, 0],
        vec![sym("blr"), 16],
        vec![sym("lbl"), "rt_acr_a64_ctx_trampoline.trap"],
        vec![sym("movz"), 0, 124, 0],
        vec![sym("movz"), 8, 94, 0],
        vec![sym("svc"), 0],
        vec![sym("b"), "rt_acr_a64_ctx_trampoline.trap"]
    ]
}

/// Emit forward AArch64 assembler IR for rt_acr_a64_ctx_init_frame(x0=stack_top, x1=entry_fn, x2=arg0, x3=tc_ptr).
/// Validates stack_top (non-null, 16B aligned), entry_fn (non-null), and tc_ptr (non-null, 8B aligned),
/// returning 0 on invalid inputs. On valid inputs, synthesizes a 160-byte 16B-aligned frame seeding
/// x30=&rt_acr_a64_ctx_trampoline, x19=entry_fn, x20=arg0, x21/x22=7, x26=[tc_ptr+24], x27=[tc_ptr+16],
/// x29=0, and d8..d15=0, returning init_sp in x0.
pub fn xa_acr_a64_init_frame_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_a64_ctx_init_frame"],
        vec![sym("cbz"), 0, "rt_acr_a64_ctx_init_frame.bad"],
        vec![sym("tst-bm"), 0, 0, 3],
        vec![sym("bcond"), "ne", "rt_acr_a64_ctx_init_frame.bad"],
        vec![sym("cbz"), 1, "rt_acr_a64_ctx_init_frame.bad"],
        vec![sym("cbz"), 3, "rt_acr_a64_ctx_init_frame.bad"],
        vec![sym("tst-bm"), 3, 0, 2],
        vec![sym("bcond"), "ne", "rt_acr_a64_ctx_init_frame.bad"],
        vec![sym("sub-i"), 9, 0, 160],
        vec![sym("adr-lbl"), 10, "rt_acr_a64_ctx_trampoline"],
        vec![sym("stp-off"), 31, 10, 9, 0],
        vec![sym("stp-off"), 1, 2, 9, 2],
        vec![sym("movz"), 10, 7, 0],
        vec![sym("stp-off"), 10, 10, 9, 4],
        vec![sym("stp-off"), 31, 31, 9, 6],
        vec![sym("ldr-x"), 11, 3, 24],
        vec![sym("stp-off"), 31, 11, 9, 8],
        vec![sym("ldr-x"), 12, 3, 16],
        vec![sym("stp-off"), 12, 31, 9, 10],
        vec![sym("stp-off"), 31, 31, 9, 12],
        vec![sym("stp-off"), 31, 31, 9, 14],
        vec![sym("stp-off"), 31, 31, 9, 16],
        vec![sym("stp-off"), 31, 31, 9, 18],
        vec![sym("mov-rr"), 0, 9],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_a64_ctx_init_frame.bad"],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("ret")]
    ]
}

/// Emit forward AArch64 assembler IR for rt_acr_ctx_init_frame(x0=stack_top, x1=entry_fn, x2=hp, x3=hl),
/// matching the x86-64 ACR runtime 4-arg ABI used by acr-runtime.aln. Validates stack_top (non-null,
/// 16B aligned) and entry_fn (non-null), fail-stopping with exit_group(125) on invalid inputs.
/// Synthesizes a 160-byte 16B-aligned frame seeding x30=&rt_acr_a64_ctx_trampoline, x19=entry_fn,
/// x20=0, x21/x22=7, x26=hl, x27=hp, x29=0, and d8..d15=0, returning init_sp in x0.
pub fn xa_acr_a64_rt_init_frame_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_ctx_init_frame"],
        vec![sym("cbz"), 0, "rt_acr_ctx_init_frame.fail"],
        vec![sym("tst-bm"), 0, 0, 3],
        vec![sym("bcond"), "ne", "rt_acr_ctx_init_frame.fail"],
        vec![sym("cbz"), 1, "rt_acr_ctx_init_frame.fail"],
        vec![sym("sub-i"), 9, 0, 160],
        vec![sym("adr-lbl"), 10, "rt_acr_a64_ctx_trampoline"],
        vec![sym("stp-off"), 31, 10, 9, 0],
        vec![sym("stp-off"), 1, 31, 9, 2],
        vec![sym("movz"), 10, 7, 0],
        vec![sym("stp-off"), 10, 10, 9, 4],
        vec![sym("stp-off"), 31, 31, 9, 6],
        vec![sym("stp-off"), 31, 3, 9, 8],
        vec![sym("stp-off"), 2, 31, 9, 10],
        vec![sym("stp-off"), 31, 31, 9, 12],
        vec![sym("stp-off"), 31, 31, 9, 14],
        vec![sym("stp-off"), 31, 31, 9, 16],
        vec![sym("stp-off"), 31, 31, 9, 18],
        vec![sym("mov-rr"), 0, 9],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_ctx_init_frame.fail"],
        vec![sym("movz"), 0, 125, 0],
        vec![sym("movz"), 8, 94, 0],
        vec![sym("svc"), 0],
        vec![sym("b"), "rt_acr_ctx_init_frame.fail"]
    ]
}

/// Emit forward AArch64 assembler IR for the rt_acr_poll fast path.
/// Decrements TC+122880 (30 << 12 = 122880) in x17 and tail-branches to rt_acr_poll_slow when <= 0.
pub fn xa_acr_a64_poll_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_poll"],
        vec![sym("add-i12"), 16, 28, 30],
        vec![sym("ldr-x"), 17, 16, 0],
        vec![sym("subs-i"), 17, 17, 1],
        vec![sym("str-x"), 17, 16, 0],
        vec![sym("bcond"), "gt", "rt_acr_poll.ok"],
        vec![sym("b"), "rt_acr_poll_slow"],
        vec![sym("lbl"), "rt_acr_poll.ok"],
        vec![sym("ret")]
    ]
}

/// Emit forward AArch64 assembler IR for rt_acr_madvise(x0=addr, x1=len, x2=advice) -> x0.
/// Linux AArch64 SYS_madvise = 233.
pub fn xa_acr_a64_madvise_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_madvise"],
        vec![sym("movz"), 8, 233, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")]
    ]
}

/// Emit legacy AArch64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in acr-dirty-io.aln.
/// Active epoll/eventfd/getsockname AArch64 syscall stubs live in acr-reactor.aln.
pub fn xa_acr_a64_dio_asm_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_sys_epoll_wait"],
        vec![sym("movz"), 4, 0, 0],
        vec![sym("movz"), 5, 8, 0],
        vec![sym("movz"), 8, 22, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")]
    ]
}

/// Release an actor pin with acquire/release exclusives; tail-call recycle on the last pin.
// local
fn xa_acr_a64_desc_release_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_desc_release"],
        vec![sym("add-i"), 9, 0, 208],
        vec![sym("lbl"), "rt_acr_desc_release.retry"],
        vec![sym("ldaxr-x"), 10, 9],
        vec![sym("sub-i"), 10, 10, 1],
        vec![sym("stlxr-x"), 11, 10, 9],
        vec![sym("cbnz"), 11, "rt_acr_desc_release.retry"],
        vec![sym("cbnz"), 10, "rt_acr_desc_release.done"],
        vec![sym("b"), "rt_acr_desc_recycle"],
        vec![sym("lbl"), "rt_acr_desc_release.done"],
        vec![sym("ret")]
    ]
}

/// Clear a retired descriptor or only the live control/root regions of a TC before reuse.
// local
fn xa_acr_a64_clear_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_clear_desc"],
        vec![sym("movz"), 1, 14, 0],
        vec![sym("lbl"), "rt_acr_clear_desc.loop"],
        vec![sym("stp-off"), 31, 31, 0, 0],
        vec![sym("add-i"), 0, 0, 16],
        vec![sym("subs-i"), 1, 1, 1],
        vec![sym("bcond"), "ne", "rt_acr_clear_desc.loop"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_clear_tc"],
        vec![sym("mov-rr"), 9, 0],
        vec![sym("movz"), 1, 32, 0],
        vec![sym("lbl"), "rt_acr_clear_tc.fixed"],
        vec![sym("stp-off"), 31, 31, 0, 0],
        vec![sym("add-i"), 0, 0, 16],
        vec![sym("subs-i"), 1, 1, 1],
        vec![sym("bcond"), "ne", "rt_acr_clear_tc.fixed"],
        vec![sym("add-i12"), 0, 9, 15],
        vec![sym("add-i"), 0, 0, 1952],
        vec![sym("stp-off"), 31, 31, 0, 0],
        vec![sym("stp-off"), 31, 31, 0, 2],
        vec![sym("add-i12"), 0, 9, 15],
        vec![sym("add-i"), 0, 0, 4032],
        vec![sym("stp-off"), 31, 31, 0, 0],
        vec![sym("stp-off"), 31, 31, 0, 2],
        vec![sym("stp-off"), 31, 31, 0, 4],
        vec![sym("stp-off"), 31, 31, 0, 6],
        vec![sym("add-i12"), 0, 9, 17],
        vec![sym("movz"), 1, 10, 0],
        vec![sym("lbl"), "rt_acr_clear_tc.cache"],
        vec![sym("stp-off"), 31, 31, 0, 0],
        vec![sym("add-i"), 0, 0, 16],
        vec![sym("subs-i"), 1, 1, 1],
        vec![sym("bcond"), "ne", "rt_acr_clear_tc.cache"],
        vec![sym("str-x"), 31, 0, 0],
        vec![sym("add-i12"), 0, 9, 30],
        vec![sym("movz"), 1, 7, 0],
        vec![sym("lbl"), "rt_acr_clear_tc.acr"],
        vec![sym("stp-off"), 31, 31, 0, 0],
        vec![sym("add-i"), 0, 0, 16],
        vec![sym("subs-i"), 1, 1, 1],
        vec![sym("bcond"), "ne", "rt_acr_clear_tc.acr"],
        vec![sym("ret")]
    ]
}

/// Combine switch, polling, descriptor lifetime, and legacy syscall stubs for the native backend.
pub fn xa_acr_a64_switch_runtime_ir() -> Val {
    xa_append_fast(
        xa_acr_a64_switch_ir(),
        xa_append_fast(
            xa_acr_a64_trampoline_ir(),
            xa_append_fast(
                xa_acr_a64_rt_init_frame_ir(),
                xa_append_fast(
                    xa_acr_a64_poll_ir(),
                    xa_append_fast(
                        xa_acr_a64_desc_release_ir(),
                        xa_append_fast(
                            xa_acr_a64_clear_ir(),
                            xa_append_fast(xa_acr_a64_madvise_ir(), xa_acr_a64_dio_asm_ir())
                        )
                    )
                )
            )
        )
    )
}

