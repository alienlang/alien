% [Alien pure view (erlang) | 47 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_a64_frame_bytes/0, xa_acr_a64_init_frame_bytes/0, xa_acr_a64_saved_x29_off/0, xa_acr_a64_saved_x30_off/0, xa_acr_a64_saved_x19_off/0, xa_acr_a64_saved_x20_off/0, xa_acr_a64_saved_x21_off/0, xa_acr_a64_saved_x22_off/0, xa_acr_a64_saved_x23_off/0, xa_acr_a64_saved_x24_off/0, xa_acr_a64_saved_x25_off/0, xa_acr_a64_saved_x26_off/0, xa_acr_a64_saved_x27_off/0, xa_acr_a64_saved_pad_off/0, xa_acr_a64_saved_d8_off/0, xa_acr_a64_saved_d9_off/0, xa_acr_a64_saved_d10_off/0, xa_acr_a64_saved_d11_off/0, xa_acr_a64_saved_d12_off/0, xa_acr_a64_saved_d13_off/0, xa_acr_a64_saved_d14_off/0, xa_acr_a64_saved_d15_off/0, xa_acr_a64_tc_reg/0, xa_acr_a64_hl_reg/0, xa_acr_a64_hp_reg/0, xa_acr_a64_tc_bytes/0, xa_acr_a64_tc_hp_off/0, xa_acr_a64_tc_hl_off/0, xa_acr_a64_tc_actor_off/0, xa_acr_a64_nil_val/0, xa_acr_a64_sys_write/0, xa_acr_a64_sys_exit_group/0, xa_acr_a64_sys_munmap/0, xa_acr_a64_sys_mmap/0, xa_acr_a64_sys_mprotect/0, xa_acr_a64_fail_exit_code/0, xa_acr_a64_tramp_exit_code/0, xa_acr_a64_switch_ir/0, xa_acr_a64_trampoline_ir/0, xa_acr_a64_init_frame_ir/0, xa_acr_a64_rt_init_frame_ir/0, xa_acr_a64_poll_ir/0, xa_acr_a64_madvise_ir/0, xa_acr_a64_dio_asm_ir/0, xa_acr_a64_switch_runtime_ir/0]).

%% Return the byte size of the 16-byte-aligned AArch64 saved context frame (160 bytes).
xa_acr_a64_frame_bytes() ->
    160.

%% Return the byte size reserved below 16-byte-aligned stack_top for a fresh synthesized frame (160 bytes).
xa_acr_a64_init_frame_bytes() ->
    160.

%% Return the byte offset of saved x29 (frame pointer) from saved_sp.
xa_acr_a64_saved_x29_off() ->
    0.

%% Return the byte offset of saved x30 (link register) from saved_sp.
xa_acr_a64_saved_x30_off() ->
    8.

%% Return the byte offset of saved x19 (callee-saved GC root 0) from saved_sp.
xa_acr_a64_saved_x19_off() ->
    16.

%% Return the byte offset of saved x20 (callee-saved GC root 1) from saved_sp.
xa_acr_a64_saved_x20_off() ->
    24.

%% Return the byte offset of saved x21 (callee-saved GC root 2) from saved_sp.
xa_acr_a64_saved_x21_off() ->
    32.

%% Return the byte offset of saved x22 (callee-saved GC root 3) from saved_sp.
xa_acr_a64_saved_x22_off() ->
    40.

%% Return the byte offset of saved x23 (callee-saved raw GPR 0) from saved_sp.
xa_acr_a64_saved_x23_off() ->
    48.

%% Return the byte offset of saved x24 (callee-saved raw GPR 1) from saved_sp.
xa_acr_a64_saved_x24_off() ->
    56.

%% Return the byte offset of saved x25 (callee-saved raw GPR 2) from saved_sp.
xa_acr_a64_saved_x25_off() ->
    64.

%% Return the byte offset of saved x26 (heap-limit / hl) from saved_sp.
xa_acr_a64_saved_x26_off() ->
    72.

%% Return the byte offset of saved x27 (heap-ptr / hp) from saved_sp.
xa_acr_a64_saved_x27_off() ->
    80.

%% Return the byte offset of the 8-byte alignment pad slot from saved_sp.
xa_acr_a64_saved_pad_off() ->
    88.

%% Return the byte offset of saved d8 (callee-saved FP 0) from saved_sp.
xa_acr_a64_saved_d8_off() ->
    96.

%% Return the byte offset of saved d9 (callee-saved FP 1) from saved_sp.
xa_acr_a64_saved_d9_off() ->
    104.

%% Return the byte offset of saved d10 (callee-saved FP 2) from saved_sp.
xa_acr_a64_saved_d10_off() ->
    112.

%% Return the byte offset of saved d11 (callee-saved FP 3) from saved_sp.
xa_acr_a64_saved_d11_off() ->
    120.

%% Return the byte offset of saved d12 (callee-saved FP 4) from saved_sp.
xa_acr_a64_saved_d12_off() ->
    128.

%% Return the byte offset of saved d13 (callee-saved FP 5) from saved_sp.
xa_acr_a64_saved_d13_off() ->
    136.

%% Return the byte offset of saved d14 (callee-saved FP 6) from saved_sp.
xa_acr_a64_saved_d14_off() ->
    144.

%% Return the byte offset of saved d15 (callee-saved FP 7) from saved_sp.
xa_acr_a64_saved_d15_off() ->
    152.

%% Return the pinned AArch64 Thread Context (TC) register number (x28).
xa_acr_a64_tc_reg() ->
    28.

%% Return the pinned AArch64 heap-limit (hl) register number (x26).
xa_acr_a64_hl_reg() ->
    26.

%% Return the pinned AArch64 heap-pointer (hp) register number (x27).
xa_acr_a64_hp_reg() ->
    27.

%% Return the byte size of an Alien AArch64 Thread Context block (131072 bytes).
xa_acr_a64_tc_bytes() ->
    131072.

%% Return the byte offset of the initial nursery hp field inside TC (16).
xa_acr_a64_tc_hp_off() ->
    16.

%% Return the byte offset of the initial nursery hl field inside TC (24).
xa_acr_a64_tc_hl_off() ->
    24.

%% Return the byte offset of the green actor pointer slot inside TC (122888).
xa_acr_a64_tc_actor_off() ->
    122888.

%% Return the canonical Alien tagged nil value (7) seeded into fresh context root registers.
xa_acr_a64_nil_val() ->
    7.

%% Return the Linux AArch64 SYS_write syscall number (64).
xa_acr_a64_sys_write() ->
    64.

%% Return the Linux AArch64 SYS_exit_group syscall number (94).
xa_acr_a64_sys_exit_group() ->
    94.

%% Return the Linux AArch64 SYS_munmap syscall number (215).
xa_acr_a64_sys_munmap() ->
    215.

%% Return the Linux AArch64 SYS_mmap syscall number (222).
xa_acr_a64_sys_mmap() ->
    222.

%% Return the Linux AArch64 SYS_mprotect syscall number (226).
xa_acr_a64_sys_mprotect() ->
    226.

%% Return the deterministic process exit code (125) on rt_acr_a64_ctx_switch contract violation.
xa_acr_a64_fail_exit_code() ->
    125.

%% Return the deterministic process exit code (124) if a green context entry function illegally returns.
xa_acr_a64_tramp_exit_code() ->
    124.

%% Emit a syscall-free switch preserving AAPCS64/Alien callee-saves and updating both x28 and TPIDR_EL0.
%% Validate before touching either stack or TC; restore d8..d15 with paired loads.
xa_acr_a64_switch_ir() ->
    [
        [lbl, "rt_acr_a64_ctx_switch"],
        [lbl, "rt_acr_ctx_switch"],
        [cbz, 0, "rt_acr_a64_ctx_switch.fail"],
        [cbz, 1, "rt_acr_a64_ctx_switch.fail"],
        [cbz, 2, "rt_acr_a64_ctx_switch.fail"],
        ['orr-r', 9, 0, 2],
        ['tst-bm', 9, 0, 2],
        [bcond, "ne", "rt_acr_a64_ctx_switch.fail"],
        ['mov-rr', 9, 31],
        ['orr-r', 9, 9, 1],
        ['tst-bm', 9, 0, 3],
        [bcond, "ne", "rt_acr_a64_ctx_switch.fail"],
        ['stp-pre', 29, 30, 31, -20],
        ['stp-off', 19, 20, 31, 2],
        ['stp-off', 21, 22, 31, 4],
        ['stp-off', 23, 24, 31, 6],
        ['stp-off', 25, 26, 31, 8],
        ['stp-off', 27, 31, 31, 10],
        ['stp-d-off', 8, 9, 31, 12],
        ['stp-d-off', 10, 11, 31, 14],
        ['stp-d-off', 12, 13, 31, 16],
        ['stp-d-off', 14, 15, 31, 18],
        ['mov-rr', 9, 31],
        ['str-x', 9, 0, 0],
        ['mov-rr', 28, 2],
        ['msr-tpidr', 28],
        ['mov-rr', 31, 1],
        ['ldp-d-off', 8, 9, 31, 12],
        ['ldp-d-off', 10, 11, 31, 14],
        ['ldp-d-off', 12, 13, 31, 16],
        ['ldp-d-off', 14, 15, 31, 18],
        ['ldr-x', 27, 31, 80],
        ['ldp-off', 25, 26, 31, 8],
        ['ldp-off', 23, 24, 31, 6],
        ['ldp-off', 21, 22, 31, 4],
        ['ldp-off', 19, 20, 31, 2],
        ['ldp-post', 29, 30, 31, 20],
        [ret],
        [lbl, "rt_acr_a64_ctx_switch.fail"],
        [movz, 0, 125, 0],
        [movz, 8, 94, 0],
        [svc, 0],
        [b, "rt_acr_a64_ctx_switch.fail"]
    ].

%% Emit forward AArch64 assembler IR for rt_acr_a64_ctx_trampoline, which extracts (entry_fn, arg0)
%% from (x19, x20), zeroes x29 (terminal FP), initializes Alien GC root registers (x19..x22) to
%% canonical nil (7), invokes entry_fn(arg0) via blr, and fail-stops with exit_group(124) on return.
xa_acr_a64_trampoline_ir() ->
    [
        [lbl, "rt_acr_a64_ctx_trampoline"],
        ['mov-rr', 16, 19],
        ['mov-rr', 0, 20],
        [cbz, 16, "rt_acr_a64_ctx_trampoline.trap"],
        [movz, 29, 0, 0],
        [movz, 19, 7, 0],
        [movz, 20, 7, 0],
        [movz, 21, 7, 0],
        [movz, 22, 7, 0],
        [blr, 16],
        [lbl, "rt_acr_a64_ctx_trampoline.trap"],
        [movz, 0, 124, 0],
        [movz, 8, 94, 0],
        [svc, 0],
        [b, "rt_acr_a64_ctx_trampoline.trap"]
    ].

%% Emit forward AArch64 assembler IR for rt_acr_a64_ctx_init_frame(x0=stack_top, x1=entry_fn, x2=arg0, x3=tc_ptr).
%% Validates stack_top (non-null, 16B aligned), entry_fn (non-null), and tc_ptr (non-null, 8B aligned),
%% returning 0 on invalid inputs. On valid inputs, synthesizes a 160-byte 16B-aligned frame seeding
%% x30=&rt_acr_a64_ctx_trampoline, x19=entry_fn, x20=arg0, x21/x22=7, x26=[tc_ptr+24], x27=[tc_ptr+16],
%% x29=0, and d8..d15=0, returning init_sp in x0.
xa_acr_a64_init_frame_ir() ->
    [
        [lbl, "rt_acr_a64_ctx_init_frame"],
        [cbz, 0, "rt_acr_a64_ctx_init_frame.bad"],
        ['tst-bm', 0, 0, 3],
        [bcond, "ne", "rt_acr_a64_ctx_init_frame.bad"],
        [cbz, 1, "rt_acr_a64_ctx_init_frame.bad"],
        [cbz, 3, "rt_acr_a64_ctx_init_frame.bad"],
        ['tst-bm', 3, 0, 2],
        [bcond, "ne", "rt_acr_a64_ctx_init_frame.bad"],
        ['sub-i', 9, 0, 160],
        ['adr-lbl', 10, "rt_acr_a64_ctx_trampoline"],
        ['stp-off', 31, 10, 9, 0],
        ['stp-off', 1, 2, 9, 2],
        [movz, 10, 7, 0],
        ['stp-off', 10, 10, 9, 4],
        ['stp-off', 31, 31, 9, 6],
        ['ldr-x', 11, 3, 24],
        ['stp-off', 31, 11, 9, 8],
        ['ldr-x', 12, 3, 16],
        ['stp-off', 12, 31, 9, 10],
        ['stp-off', 31, 31, 9, 12],
        ['stp-off', 31, 31, 9, 14],
        ['stp-off', 31, 31, 9, 16],
        ['stp-off', 31, 31, 9, 18],
        ['mov-rr', 0, 9],
        [ret],
        [lbl, "rt_acr_a64_ctx_init_frame.bad"],
        [movz, 0, 0, 0],
        [ret]
    ].

%% Emit forward AArch64 assembler IR for rt_acr_ctx_init_frame(x0=stack_top, x1=entry_fn, x2=hp, x3=hl),
%% matching the x86-64 ACR runtime 4-arg ABI used by acr-runtime.aln. Validates stack_top (non-null,
%% 16B aligned) and entry_fn (non-null), fail-stopping with exit_group(125) on invalid inputs.
%% Synthesizes a 160-byte 16B-aligned frame seeding x30=&rt_acr_a64_ctx_trampoline, x19=entry_fn,
%% x20=0, x21/x22=7, x26=hl, x27=hp, x29=0, and d8..d15=0, returning init_sp in x0.
xa_acr_a64_rt_init_frame_ir() ->
    [
        [lbl, "rt_acr_ctx_init_frame"],
        [cbz, 0, "rt_acr_ctx_init_frame.fail"],
        ['tst-bm', 0, 0, 3],
        [bcond, "ne", "rt_acr_ctx_init_frame.fail"],
        [cbz, 1, "rt_acr_ctx_init_frame.fail"],
        ['sub-i', 9, 0, 160],
        ['adr-lbl', 10, "rt_acr_a64_ctx_trampoline"],
        ['stp-off', 31, 10, 9, 0],
        ['stp-off', 1, 31, 9, 2],
        [movz, 10, 7, 0],
        ['stp-off', 10, 10, 9, 4],
        ['stp-off', 31, 31, 9, 6],
        ['stp-off', 31, 3, 9, 8],
        ['stp-off', 2, 31, 9, 10],
        ['stp-off', 31, 31, 9, 12],
        ['stp-off', 31, 31, 9, 14],
        ['stp-off', 31, 31, 9, 16],
        ['stp-off', 31, 31, 9, 18],
        ['mov-rr', 0, 9],
        [ret],
        [lbl, "rt_acr_ctx_init_frame.fail"],
        [movz, 0, 125, 0],
        [movz, 8, 94, 0],
        [svc, 0],
        [b, "rt_acr_ctx_init_frame.fail"]
    ].

%% Emit forward AArch64 assembler IR for the rt_acr_poll fast path.
%% Decrements TC+122880 (30 << 12 = 122880) in x17 and tail-branches to rt_acr_poll_slow when <= 0.
xa_acr_a64_poll_ir() ->
    [
        [lbl, "rt_acr_poll"],
        ['add-i12', 16, 28, 30],
        ['ldr-x', 17, 16, 0],
        ['subs-i', 17, 17, 1],
        ['str-x', 17, 16, 0],
        [bcond, "gt", "rt_acr_poll.ok"],
        [b, "rt_acr_poll_slow"],
        [lbl, "rt_acr_poll.ok"],
        [ret]
    ].

%% Emit forward AArch64 assembler IR for rt_acr_madvise(x0=addr, x1=len, x2=advice) -> x0.
%% Linux AArch64 SYS_madvise = 233.
xa_acr_a64_madvise_ir() ->
    [[lbl, "rt_acr_madvise"], [movz, 8, 233, 0], [svc, 0], [ret]].

%% Emit legacy AArch64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in acr-dirty-io.aln.
%% Active epoll/eventfd/getsockname AArch64 syscall stubs live in acr-reactor.aln.
xa_acr_a64_dio_asm_ir() ->
    [
        [lbl, "rt_acr_sys_epoll_wait"],
        [movz, 4, 0, 0],
        [movz, 5, 8, 0],
        [movz, 8, 22, 0],
        [svc, 0],
        [ret]
    ].

%% Release an actor pin with acquire/release exclusives; tail-call recycle on the last pin.
% local
xa_acr_a64_desc_release_ir() ->
    [
        [lbl, "rt_acr_desc_release"],
        ['add-i', 9, 0, 208],
        [lbl, "rt_acr_desc_release.retry"],
        ['ldaxr-x', 10, 9],
        ['sub-i', 10, 10, 1],
        ['stlxr-x', 11, 10, 9],
        [cbnz, 11, "rt_acr_desc_release.retry"],
        [cbnz, 10, "rt_acr_desc_release.done"],
        [b, "rt_acr_desc_recycle"],
        [lbl, "rt_acr_desc_release.done"],
        [ret]
    ].

%% Clear a retired descriptor or only the live control/root regions of a TC before reuse.
% local
xa_acr_a64_clear_ir() ->
    [
        [lbl, "rt_acr_clear_desc"],
        [movz, 1, 14, 0],
        [lbl, "rt_acr_clear_desc.loop"],
        ['stp-off', 31, 31, 0, 0],
        ['add-i', 0, 0, 16],
        ['subs-i', 1, 1, 1],
        [bcond, "ne", "rt_acr_clear_desc.loop"],
        [ret],
        [lbl, "rt_acr_clear_tc"],
        ['mov-rr', 9, 0],
        [movz, 1, 32, 0],
        [lbl, "rt_acr_clear_tc.fixed"],
        ['stp-off', 31, 31, 0, 0],
        ['add-i', 0, 0, 16],
        ['subs-i', 1, 1, 1],
        [bcond, "ne", "rt_acr_clear_tc.fixed"],
        ['add-i12', 0, 9, 15],
        ['add-i', 0, 0, 1952],
        ['stp-off', 31, 31, 0, 0],
        ['stp-off', 31, 31, 0, 2],
        ['add-i12', 0, 9, 15],
        ['add-i', 0, 0, 4032],
        ['stp-off', 31, 31, 0, 0],
        ['stp-off', 31, 31, 0, 2],
        ['stp-off', 31, 31, 0, 4],
        ['stp-off', 31, 31, 0, 6],
        ['add-i12', 0, 9, 17],
        [movz, 1, 10, 0],
        [lbl, "rt_acr_clear_tc.cache"],
        ['stp-off', 31, 31, 0, 0],
        ['add-i', 0, 0, 16],
        ['subs-i', 1, 1, 1],
        [bcond, "ne", "rt_acr_clear_tc.cache"],
        ['str-x', 31, 0, 0],
        ['add-i12', 0, 9, 30],
        [movz, 1, 7, 0],
        [lbl, "rt_acr_clear_tc.acr"],
        ['stp-off', 31, 31, 0, 0],
        ['add-i', 0, 0, 16],
        ['subs-i', 1, 1, 1],
        [bcond, "ne", "rt_acr_clear_tc.acr"],
        [ret]
    ].

%% Combine switch, polling, descriptor lifetime, and legacy syscall stubs for the native backend.
xa_acr_a64_switch_runtime_ir() ->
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
    ).

