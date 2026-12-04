// [Alien pure view (js) | 47 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Return the byte size of the 16-byte-aligned AArch64 saved context frame (160 bytes). */
function xaAcrA64FrameBytes() {
  return 160n;
}

/** Return the byte size reserved below 16-byte-aligned stack_top for a fresh synthesized frame (160 bytes). */
function xaAcrA64InitFrameBytes() {
  return 160n;
}

/** Return the byte offset of saved x29 (frame pointer) from saved_sp. */
function xaAcrA64SavedX29Off() {
  return 0n;
}

/** Return the byte offset of saved x30 (link register) from saved_sp. */
function xaAcrA64SavedX30Off() {
  return 8n;
}

/** Return the byte offset of saved x19 (callee-saved GC root 0) from saved_sp. */
function xaAcrA64SavedX19Off() {
  return 16n;
}

/** Return the byte offset of saved x20 (callee-saved GC root 1) from saved_sp. */
function xaAcrA64SavedX20Off() {
  return 24n;
}

/** Return the byte offset of saved x21 (callee-saved GC root 2) from saved_sp. */
function xaAcrA64SavedX21Off() {
  return 32n;
}

/** Return the byte offset of saved x22 (callee-saved GC root 3) from saved_sp. */
function xaAcrA64SavedX22Off() {
  return 40n;
}

/** Return the byte offset of saved x23 (callee-saved raw GPR 0) from saved_sp. */
function xaAcrA64SavedX23Off() {
  return 48n;
}

/** Return the byte offset of saved x24 (callee-saved raw GPR 1) from saved_sp. */
function xaAcrA64SavedX24Off() {
  return 56n;
}

/** Return the byte offset of saved x25 (callee-saved raw GPR 2) from saved_sp. */
function xaAcrA64SavedX25Off() {
  return 64n;
}

/** Return the byte offset of saved x26 (heap-limit / hl) from saved_sp. */
function xaAcrA64SavedX26Off() {
  return 72n;
}

/** Return the byte offset of saved x27 (heap-ptr / hp) from saved_sp. */
function xaAcrA64SavedX27Off() {
  return 80n;
}

/** Return the byte offset of the 8-byte alignment pad slot from saved_sp. */
function xaAcrA64SavedPadOff() {
  return 88n;
}

/** Return the byte offset of saved d8 (callee-saved FP 0) from saved_sp. */
function xaAcrA64SavedD8Off() {
  return 96n;
}

/** Return the byte offset of saved d9 (callee-saved FP 1) from saved_sp. */
function xaAcrA64SavedD9Off() {
  return 104n;
}

/** Return the byte offset of saved d10 (callee-saved FP 2) from saved_sp. */
function xaAcrA64SavedD10Off() {
  return 112n;
}

/** Return the byte offset of saved d11 (callee-saved FP 3) from saved_sp. */
function xaAcrA64SavedD11Off() {
  return 120n;
}

/** Return the byte offset of saved d12 (callee-saved FP 4) from saved_sp. */
function xaAcrA64SavedD12Off() {
  return 128n;
}

/** Return the byte offset of saved d13 (callee-saved FP 5) from saved_sp. */
function xaAcrA64SavedD13Off() {
  return 136n;
}

/** Return the byte offset of saved d14 (callee-saved FP 6) from saved_sp. */
function xaAcrA64SavedD14Off() {
  return 144n;
}

/** Return the byte offset of saved d15 (callee-saved FP 7) from saved_sp. */
function xaAcrA64SavedD15Off() {
  return 152n;
}

/** Return the pinned AArch64 Thread Context (TC) register number (x28). */
function xaAcrA64TcReg() {
  return 28n;
}

/** Return the pinned AArch64 heap-limit (hl) register number (x26). */
function xaAcrA64HlReg() {
  return 26n;
}

/** Return the pinned AArch64 heap-pointer (hp) register number (x27). */
function xaAcrA64HpReg() {
  return 27n;
}

/** Return the byte size of an Alien AArch64 Thread Context block (131072 bytes). */
function xaAcrA64TcBytes() {
  return 131072n;
}

/** Return the byte offset of the initial nursery hp field inside TC (16). */
function xaAcrA64TcHpOff() {
  return 16n;
}

/** Return the byte offset of the initial nursery hl field inside TC (24). */
function xaAcrA64TcHlOff() {
  return 24n;
}

/** Return the byte offset of the green actor pointer slot inside TC (122888). */
function xaAcrA64TcActorOff() {
  return 122888n;
}

/** Return the canonical Alien tagged nil value (7) seeded into fresh context root registers. */
function xaAcrA64NilVal() {
  return 7n;
}

/** Return the Linux AArch64 SYS_write syscall number (64). */
function xaAcrA64SysWrite() {
  return 64n;
}

/** Return the Linux AArch64 SYS_exit_group syscall number (94). */
function xaAcrA64SysExitGroup() {
  return 94n;
}

/** Return the Linux AArch64 SYS_munmap syscall number (215). */
function xaAcrA64SysMunmap() {
  return 215n;
}

/** Return the Linux AArch64 SYS_mmap syscall number (222). */
function xaAcrA64SysMmap() {
  return 222n;
}

/** Return the Linux AArch64 SYS_mprotect syscall number (226). */
function xaAcrA64SysMprotect() {
  return 226n;
}

/** Return the deterministic process exit code (125) on rt_acr_a64_ctx_switch contract violation. */
function xaAcrA64FailExitCode() {
  return 125n;
}

/** Return the deterministic process exit code (124) if a green context entry function illegally returns. */
function xaAcrA64TrampExitCode() {
  return 124n;
}

/**
 * Emit a syscall-free switch preserving AAPCS64/Alien callee-saves and updating both x28 and TPIDR_EL0.
 * Validate before touching either stack or TC; restore d8..d15 with paired loads.
 */
function xaAcrA64SwitchIr() {
  return [
    [sym("lbl"), "rt_acr_a64_ctx_switch"],
    [sym("lbl"), "rt_acr_ctx_switch"],
    [sym("cbz"), 0n, "rt_acr_a64_ctx_switch.fail"],
    [sym("cbz"), 1n, "rt_acr_a64_ctx_switch.fail"],
    [sym("cbz"), 2n, "rt_acr_a64_ctx_switch.fail"],
    [sym("orr-r"), 9n, 0n, 2n],
    [sym("tst-bm"), 9n, 0n, 2n],
    [sym("bcond"), "ne", "rt_acr_a64_ctx_switch.fail"],
    [sym("mov-rr"), 9n, 31n],
    [sym("orr-r"), 9n, 9n, 1n],
    [sym("tst-bm"), 9n, 0n, 3n],
    [sym("bcond"), "ne", "rt_acr_a64_ctx_switch.fail"],
    [sym("stp-pre"), 29n, 30n, 31n, -20n],
    [sym("stp-off"), 19n, 20n, 31n, 2n],
    [sym("stp-off"), 21n, 22n, 31n, 4n],
    [sym("stp-off"), 23n, 24n, 31n, 6n],
    [sym("stp-off"), 25n, 26n, 31n, 8n],
    [sym("stp-off"), 27n, 31n, 31n, 10n],
    [sym("stp-d-off"), 8n, 9n, 31n, 12n],
    [sym("stp-d-off"), 10n, 11n, 31n, 14n],
    [sym("stp-d-off"), 12n, 13n, 31n, 16n],
    [sym("stp-d-off"), 14n, 15n, 31n, 18n],
    [sym("mov-rr"), 9n, 31n],
    [sym("str-x"), 9n, 0n, 0n],
    [sym("mov-rr"), 28n, 2n],
    [sym("msr-tpidr"), 28n],
    [sym("mov-rr"), 31n, 1n],
    [sym("ldp-d-off"), 8n, 9n, 31n, 12n],
    [sym("ldp-d-off"), 10n, 11n, 31n, 14n],
    [sym("ldp-d-off"), 12n, 13n, 31n, 16n],
    [sym("ldp-d-off"), 14n, 15n, 31n, 18n],
    [sym("ldr-x"), 27n, 31n, 80n],
    [sym("ldp-off"), 25n, 26n, 31n, 8n],
    [sym("ldp-off"), 23n, 24n, 31n, 6n],
    [sym("ldp-off"), 21n, 22n, 31n, 4n],
    [sym("ldp-off"), 19n, 20n, 31n, 2n],
    [sym("ldp-post"), 29n, 30n, 31n, 20n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_a64_ctx_switch.fail"],
    [sym("movz"), 0n, 125n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n],
    [sym("b"), "rt_acr_a64_ctx_switch.fail"]
  ];
}

/**
 * Emit forward AArch64 assembler IR for rt_acr_a64_ctx_trampoline, which extracts (entry_fn, arg0)
 * from (x19, x20), zeroes x29 (terminal FP), initializes Alien GC root registers (x19..x22) to
 * canonical nil (7), invokes entry_fn(arg0) via blr, and fail-stops with exit_group(124) on return.
 */
function xaAcrA64TrampolineIr() {
  return [
    [sym("lbl"), "rt_acr_a64_ctx_trampoline"],
    [sym("mov-rr"), 16n, 19n],
    [sym("mov-rr"), 0n, 20n],
    [sym("cbz"), 16n, "rt_acr_a64_ctx_trampoline.trap"],
    [sym("movz"), 29n, 0n, 0n],
    [sym("movz"), 19n, 7n, 0n],
    [sym("movz"), 20n, 7n, 0n],
    [sym("movz"), 21n, 7n, 0n],
    [sym("movz"), 22n, 7n, 0n],
    [sym("blr"), 16n],
    [sym("lbl"), "rt_acr_a64_ctx_trampoline.trap"],
    [sym("movz"), 0n, 124n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n],
    [sym("b"), "rt_acr_a64_ctx_trampoline.trap"]
  ];
}

/**
 * Emit forward AArch64 assembler IR for rt_acr_a64_ctx_init_frame(x0=stack_top, x1=entry_fn, x2=arg0, x3=tc_ptr).
 * Validates stack_top (non-null, 16B aligned), entry_fn (non-null), and tc_ptr (non-null, 8B aligned),
 * returning 0 on invalid inputs. On valid inputs, synthesizes a 160-byte 16B-aligned frame seeding
 * x30=&rt_acr_a64_ctx_trampoline, x19=entry_fn, x20=arg0, x21/x22=7, x26=[tc_ptr+24], x27=[tc_ptr+16],
 * x29=0, and d8..d15=0, returning init_sp in x0.
 */
function xaAcrA64InitFrameIr() {
  return [
    [sym("lbl"), "rt_acr_a64_ctx_init_frame"],
    [sym("cbz"), 0n, "rt_acr_a64_ctx_init_frame.bad"],
    [sym("tst-bm"), 0n, 0n, 3n],
    [sym("bcond"), "ne", "rt_acr_a64_ctx_init_frame.bad"],
    [sym("cbz"), 1n, "rt_acr_a64_ctx_init_frame.bad"],
    [sym("cbz"), 3n, "rt_acr_a64_ctx_init_frame.bad"],
    [sym("tst-bm"), 3n, 0n, 2n],
    [sym("bcond"), "ne", "rt_acr_a64_ctx_init_frame.bad"],
    [sym("sub-i"), 9n, 0n, 160n],
    [sym("adr-lbl"), 10n, "rt_acr_a64_ctx_trampoline"],
    [sym("stp-off"), 31n, 10n, 9n, 0n],
    [sym("stp-off"), 1n, 2n, 9n, 2n],
    [sym("movz"), 10n, 7n, 0n],
    [sym("stp-off"), 10n, 10n, 9n, 4n],
    [sym("stp-off"), 31n, 31n, 9n, 6n],
    [sym("ldr-x"), 11n, 3n, 24n],
    [sym("stp-off"), 31n, 11n, 9n, 8n],
    [sym("ldr-x"), 12n, 3n, 16n],
    [sym("stp-off"), 12n, 31n, 9n, 10n],
    [sym("stp-off"), 31n, 31n, 9n, 12n],
    [sym("stp-off"), 31n, 31n, 9n, 14n],
    [sym("stp-off"), 31n, 31n, 9n, 16n],
    [sym("stp-off"), 31n, 31n, 9n, 18n],
    [sym("mov-rr"), 0n, 9n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_a64_ctx_init_frame.bad"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("ret")]
  ];
}

/**
 * Emit forward AArch64 assembler IR for rt_acr_ctx_init_frame(x0=stack_top, x1=entry_fn, x2=hp, x3=hl),
 * matching the x86-64 ACR runtime 4-arg ABI used by acr-runtime.aln. Validates stack_top (non-null,
 * 16B aligned) and entry_fn (non-null), fail-stopping with exit_group(125) on invalid inputs.
 * Synthesizes a 160-byte 16B-aligned frame seeding x30=&rt_acr_a64_ctx_trampoline, x19=entry_fn,
 * x20=0, x21/x22=7, x26=hl, x27=hp, x29=0, and d8..d15=0, returning init_sp in x0.
 */
function xaAcrA64RtInitFrameIr() {
  return [
    [sym("lbl"), "rt_acr_ctx_init_frame"],
    [sym("cbz"), 0n, "rt_acr_ctx_init_frame.fail"],
    [sym("tst-bm"), 0n, 0n, 3n],
    [sym("bcond"), "ne", "rt_acr_ctx_init_frame.fail"],
    [sym("cbz"), 1n, "rt_acr_ctx_init_frame.fail"],
    [sym("sub-i"), 9n, 0n, 160n],
    [sym("adr-lbl"), 10n, "rt_acr_a64_ctx_trampoline"],
    [sym("stp-off"), 31n, 10n, 9n, 0n],
    [sym("stp-off"), 1n, 31n, 9n, 2n],
    [sym("movz"), 10n, 7n, 0n],
    [sym("stp-off"), 10n, 10n, 9n, 4n],
    [sym("stp-off"), 31n, 31n, 9n, 6n],
    [sym("stp-off"), 31n, 3n, 9n, 8n],
    [sym("stp-off"), 2n, 31n, 9n, 10n],
    [sym("stp-off"), 31n, 31n, 9n, 12n],
    [sym("stp-off"), 31n, 31n, 9n, 14n],
    [sym("stp-off"), 31n, 31n, 9n, 16n],
    [sym("stp-off"), 31n, 31n, 9n, 18n],
    [sym("mov-rr"), 0n, 9n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_ctx_init_frame.fail"],
    [sym("movz"), 0n, 125n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n],
    [sym("b"), "rt_acr_ctx_init_frame.fail"]
  ];
}

/**
 * Emit forward AArch64 assembler IR for the rt_acr_poll fast path.
 * Decrements TC+122880 (30 << 12 = 122880) in x17 and tail-branches to rt_acr_poll_slow when <= 0.
 */
function xaAcrA64PollIr() {
  return [
    [sym("lbl"), "rt_acr_poll"],
    [sym("add-i12"), 16n, 28n, 30n],
    [sym("ldr-x"), 17n, 16n, 0n],
    [sym("subs-i"), 17n, 17n, 1n],
    [sym("str-x"), 17n, 16n, 0n],
    [sym("bcond"), "gt", "rt_acr_poll.ok"],
    [sym("b"), "rt_acr_poll_slow"],
    [sym("lbl"), "rt_acr_poll.ok"],
    [sym("ret")]
  ];
}

/**
 * Emit forward AArch64 assembler IR for rt_acr_madvise(x0=addr, x1=len, x2=advice) -> x0.
 * Linux AArch64 SYS_madvise = 233.
 */
function xaAcrA64MadviseIr() {
  return [[sym("lbl"), "rt_acr_madvise"], [sym("movz"), 8n, 233n, 0n], [sym("svc"), 0n], [sym("ret")]];
}

/**
 * Emit legacy AArch64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in acr-dirty-io.aln.
 * Active epoll/eventfd/getsockname AArch64 syscall stubs live in acr-reactor.aln.
 */
function xaAcrA64DioAsmIr() {
  return [
    [sym("lbl"), "rt_acr_sys_epoll_wait"],
    [sym("movz"), 4n, 0n, 0n],
    [sym("movz"), 5n, 8n, 0n],
    [sym("movz"), 8n, 22n, 0n],
    [sym("svc"), 0n],
    [sym("ret")]
  ];
}

/** Release an actor pin with acquire/release exclusives; tail-call recycle on the last pin. */
// local
function xaAcrA64DescReleaseIr() {
  return [
    [sym("lbl"), "rt_acr_desc_release"],
    [sym("add-i"), 9n, 0n, 208n],
    [sym("lbl"), "rt_acr_desc_release.retry"],
    [sym("ldaxr-x"), 10n, 9n],
    [sym("sub-i"), 10n, 10n, 1n],
    [sym("stlxr-x"), 11n, 10n, 9n],
    [sym("cbnz"), 11n, "rt_acr_desc_release.retry"],
    [sym("cbnz"), 10n, "rt_acr_desc_release.done"],
    [sym("b"), "rt_acr_desc_recycle"],
    [sym("lbl"), "rt_acr_desc_release.done"],
    [sym("ret")]
  ];
}

/** Clear a retired descriptor or only the live control/root regions of a TC before reuse. */
// local
function xaAcrA64ClearIr() {
  return [
    [sym("lbl"), "rt_acr_clear_desc"],
    [sym("movz"), 1n, 14n, 0n],
    [sym("lbl"), "rt_acr_clear_desc.loop"],
    [sym("stp-off"), 31n, 31n, 0n, 0n],
    [sym("add-i"), 0n, 0n, 16n],
    [sym("subs-i"), 1n, 1n, 1n],
    [sym("bcond"), "ne", "rt_acr_clear_desc.loop"],
    [sym("ret")],
    [sym("lbl"), "rt_acr_clear_tc"],
    [sym("mov-rr"), 9n, 0n],
    [sym("movz"), 1n, 32n, 0n],
    [sym("lbl"), "rt_acr_clear_tc.fixed"],
    [sym("stp-off"), 31n, 31n, 0n, 0n],
    [sym("add-i"), 0n, 0n, 16n],
    [sym("subs-i"), 1n, 1n, 1n],
    [sym("bcond"), "ne", "rt_acr_clear_tc.fixed"],
    [sym("add-i12"), 0n, 9n, 15n],
    [sym("add-i"), 0n, 0n, 1952n],
    [sym("stp-off"), 31n, 31n, 0n, 0n],
    [sym("stp-off"), 31n, 31n, 0n, 2n],
    [sym("add-i12"), 0n, 9n, 15n],
    [sym("add-i"), 0n, 0n, 4032n],
    [sym("stp-off"), 31n, 31n, 0n, 0n],
    [sym("stp-off"), 31n, 31n, 0n, 2n],
    [sym("stp-off"), 31n, 31n, 0n, 4n],
    [sym("stp-off"), 31n, 31n, 0n, 6n],
    [sym("add-i12"), 0n, 9n, 17n],
    [sym("movz"), 1n, 10n, 0n],
    [sym("lbl"), "rt_acr_clear_tc.cache"],
    [sym("stp-off"), 31n, 31n, 0n, 0n],
    [sym("add-i"), 0n, 0n, 16n],
    [sym("subs-i"), 1n, 1n, 1n],
    [sym("bcond"), "ne", "rt_acr_clear_tc.cache"],
    [sym("str-x"), 31n, 0n, 0n],
    [sym("add-i12"), 0n, 9n, 30n],
    [sym("movz"), 1n, 7n, 0n],
    [sym("lbl"), "rt_acr_clear_tc.acr"],
    [sym("stp-off"), 31n, 31n, 0n, 0n],
    [sym("add-i"), 0n, 0n, 16n],
    [sym("subs-i"), 1n, 1n, 1n],
    [sym("bcond"), "ne", "rt_acr_clear_tc.acr"],
    [sym("ret")]
  ];
}

/** Combine switch, polling, descriptor lifetime, and legacy syscall stubs for the native backend. */
function xaAcrA64SwitchRuntimeIr() {
  return xaAppendFast(
    xaAcrA64SwitchIr(),
    xaAppendFast(
      xaAcrA64TrampolineIr(),
      xaAppendFast(
        xaAcrA64RtInitFrameIr(),
        xaAppendFast(
          xaAcrA64PollIr(),
          xaAppendFast(
            xaAcrA64DescReleaseIr(),
            xaAppendFast(xaAcrA64ClearIr(), xaAppendFast(xaAcrA64MadviseIr(), xaAcrA64DioAsmIr()))
          )
        )
      )
    )
  );
}

