// [Alien pure view (ts) | 27 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Tail-recursively reverse-prepend elements of rxs onto acc. */
// local
function xaAcrRtRevPrepend(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaAcrRtRevPrepend(tail(rxs), cons(head(rxs), acc));
  }
}

/** Tail-recursively fold a list of form groups into a single reversed accumulator. */
// local
function xaAcrRtConcatRev(groups: unknown, acc: unknown): unknown {
  if ((groups === null)) {
    return acc;
  } else {
    return xaAcrRtConcatRev(tail(groups), xaAcrRtRevPrepend(head(groups), acc));
  }
}

/** Flatten a list of Alien-S v2 form groups preserving declaration order. */
// local
function xaAcrRtConcat(groups: unknown): unknown {
  return reverse(xaAcrRtConcatRev(groups, null));
}

/**
 * Emit forward normalized x86-64 .data IR for ACR scheduler globals, spinlocks,
 * configuration variables, and the 7 first-class ACR actor builtin closures.
 */
export function xaAcrRtDataIr(): unknown {
  return reverse(
    (() => {
      const __th_1 = xaAsm(
        null,
        align8(),
        label("acr_inited"),
        quadData(0n),
        label("acr_sched_lock"),
        quadData(0n),
        label("acr_nworkers"),
        quadData(0n),
        label("acr_slice_budget"),
        quadData(2000n),
        label("acr_stack_bytes"),
        quadData(262144n),
        label("acr_max_frame"),
        quadData(0n),
        label("acr_guard_bytes"),
        quadData(36864n),
        label("acr_max_live"),
        quadData(100000n),
        label("acr_max_mbox"),
        quadData(1000000n),
        label("acr_workers_ptr"),
        quadData(0n),
        label("acr_tbl_lock"),
        quadData(0n),
        label("acr_tbl_ptr"),
        quadData(0n),
        label("acr_desc_lock"),
        quadData(0n),
        label("acr_desc_ptr"),
        quadData(0n),
        label("acr_desc_end"),
        quadData(0n),
        label("acr_desc_free"),
        quadData(0n),
        label("acr_rr_seed"),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        label("acr_main_lock"),
        quadData(0n),
        label("acr_main_act"),
        quadData(0n),
        label("acr_use_fsgsbase"),
        quadData(0n),
        label("acr_tc_pgsz"),
        quadData(0n),
        label("acr_pool_cap"),
        quadData(64n),
        label("acr_steal_enabled"),
        quadData(1n),
        label("acr_slab_enabled"),
        quadData(1n),
        label("acr_nursery_bytes"),
        quadData(16384n),
        label("acr_slab_free"),
        quadData(0n),
        label("acr_slab_lock"),
        quadData(0n),
        label("acr_slab_cur"),
        quadData(0n),
        label("acr_slab_end"),
        quadData(0n),
        label("acr_sarg_lock"),
        quadData(0n),
        label("acr_sarg_free"),
        quadData(0n),
        label("acr_sarg_ptr"),
        quadData(0n),
        label("acr_sarg_end"),
        quadData(0n),
        label("acr_desc_batches"),
        quadData(0n),
        label("acr_sarg_batches"),
        quadData(0n),
        label("acr_slab_batches"),
        quadData(0n),
        label("acr_tcp_lock"),
        quadData(0n),
        label("acr_tcp_free"),
        quadData(0n),
        label("acr_tcp_cur"),
        quadData(0n),
        label("acr_tcp_end"),
        quadData(0n),
        label("acr_tcp_batches"),
        quadData(0n),
        label("acr_tc_cache"),
        quadData(1024n),
        label("acr_cblk_lock"),
        quadData(0n),
        label("acr_cblk_ptr"),
        quadData(0n),
        label("acr_cblk_end"),
        quadData(0n),
        label("acr_cblk_free"),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        label("acr_cblk_batches"),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        label("acr_sim_seed"),
        quadData(0n),
        label("acr_sim_rng"),
        quadData(0n),
        label("acr_sim_started"),
        quadData(0n),
        label("acr_sim_tc_oom"),
        quadData(0n),
        label("acr_rmon_lock"),
        quadData(0n),
        label("acr_rmon_head"),
        quadData(0n),
        label("acr_rmon_next_ref"),
        quadData(1n),
        label("acr_rmon_fl_lock"),
        quadData(0n),
        label("acr_rmon_fl_head"),
        quadData(0n),
        label("acr_rwatch_lock"),
        quadData(0n),
        label("acr_rwatch_head"),
        quadData(0n),
        label("acr_rwatch_cnt"),
        quadData(0n),
        label("acr_rwatch_fl_lock"),
        quadData(0n),
        label("acr_rwatch_fl_head"),
        quadData(0n),
        label("acr_conn_fl_lock"),
        quadData(0n),
        label("acr_conn_fl_head"),
        quadData(0n),
        label("acr_sym_ok"),
        quadData(0n),
        label("acr_sym_down"),
        quadData(0n),
        label("acr_sym_normal"),
        quadData(0n),
        label("acr_sym_error"),
        quadData(0n),
        label("acr_mv_pin_budget"),
        quadData(4096n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        label("acr_tc_attached"),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        label("acr_live_actors"),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        label("acr_slab_cold_pages"),
        quadData(0n),
        label("acr_slab_warm_count"),
        quadData(0n),
        label("acr_reactor_wshards"),
        quadData(0n),
        label("acr_reactor_nwshards"),
        quadData(0n),
        label("acr_idle_sleepers"),
        quadData(0n),
        label("acr_idle_nappers"),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n)
      );
      const __th_2 = xaRtDataBclo("acr_apply_list_clo", "rt_acr_apply_list_entry", 0n, __th_1);
      const __th_3 = xaRtDataBclo("rt_acr_clo_self", "rt_acr_self", 0n, __th_2);
      const __th_4 = xaRtDataBclo("rt_acr_clo_spawn", "rt_acr_spawn", 2n, __th_3);
      const __th_5 = xaRtDataBclo("rt_acr_clo_send", "rt_acr_send", 2n, __th_4);
      const __th_6 = xaRtDataBclo("rt_acr_clo_recv", "rt_acr_recv", 0n, __th_5);
      const __th_7 = xaRtDataBclo("rt_acr_clo_recv_timeout", "rt_acr_recv_timeout", 1n, __th_6);
      const __th_8 = xaRtDataBclo("rt_acr_clo_recv_mbox_raw", "rt_acr_recv_mbox_raw", 1n, __th_7);
      return xaRtDataBclo("rt_acr_clo_monitor", "rt_acr_monitor", 1n, __th_8);
    })()
  );
}

/** Return the exact list of static .data labels defined by xa-acr-rt-data-ir. */
export function xaAcrRtDataLabels(): unknown {
  return [
    "acr_inited",
    "acr_sched_lock",
    "acr_nworkers",
    "acr_slice_budget",
    "acr_stack_bytes",
    "acr_max_frame",
    "acr_guard_bytes",
    "acr_max_live",
    "acr_max_mbox",
    "acr_workers_ptr",
    "acr_tbl_lock",
    "acr_tbl_ptr",
    "acr_desc_lock",
    "acr_desc_ptr",
    "acr_desc_end",
    "acr_desc_free",
    "acr_live_actors",
    "acr_rr_seed",
    "acr_main_lock",
    "acr_main_act",
    "acr_use_fsgsbase",
    "acr_tc_pgsz",
    "acr_pool_cap",
    "acr_steal_enabled",
    "acr_slab_enabled",
    "acr_nursery_bytes",
    "acr_slab_free",
    "acr_slab_lock",
    "acr_slab_cur",
    "acr_slab_end",
    "acr_slab_cold_pages",
    "acr_slab_warm_count",
    "acr_reactor_wshards",
    "acr_reactor_nwshards",
    "acr_sarg_lock",
    "acr_sarg_free",
    "acr_sarg_ptr",
    "acr_sarg_end",
    "acr_desc_batches",
    "acr_sarg_batches",
    "acr_slab_batches",
    "acr_tcp_lock",
    "acr_tcp_free",
    "acr_tcp_cur",
    "acr_tcp_end",
    "acr_tcp_batches",
    "acr_tc_attached",
    "acr_tc_cache",
    "acr_cblk_lock",
    "acr_cblk_ptr",
    "acr_cblk_end",
    "acr_cblk_free",
    "acr_cblk_batches",
    "acr_sim_seed",
    "acr_sim_rng",
    "acr_sim_started",
    "acr_sim_tc_oom",
    "acr_idle_sleepers",
    "acr_idle_nappers",
    "acr_rmon_lock",
    "acr_rmon_head",
    "acr_rmon_next_ref",
    "acr_rmon_fl_lock",
    "acr_rmon_fl_head",
    "acr_rwatch_lock",
    "acr_rwatch_head",
    "acr_rwatch_cnt",
    "acr_rwatch_fl_lock",
    "acr_rwatch_fl_head",
    "acr_conn_fl_lock",
    "acr_conn_fl_head",
    "acr_sym_ok",
    "acr_sym_down",
    "acr_sym_normal",
    "acr_sym_error",
    "acr_mv_pin_budget",
    "acr_apply_list_clo",
    "rt_acr_clo_self",
    "rt_acr_clo_spawn",
    "rt_acr_clo_send",
    "rt_acr_clo_recv",
    "rt_acr_clo_recv_timeout",
    "rt_acr_clo_recv_mbox_raw",
    "rt_acr_clo_monitor"
  ];
}

/** Return the exact quad-label relocation targets referenced by xa-acr-rt-data-ir. */
export function xaAcrRtRelocTargets(): unknown {
  return [
    "rt_acr_self",
    "rt_acr_spawn",
    "rt_acr_send",
    "rt_acr_recv",
    "rt_acr_recv_timeout",
    "rt_acr_recv_mbox_raw",
    "rt_acr_monitor",
    "rt_acr_apply_list_entry"
  ];
}

/** Subtract one reduction directly in GS-relative memory without clobbering a register. */
// local
function xaAcrX64DecrementReds(acc: unknown): unknown {
  return xaOp1(
    "ascii",
    bytesConcat([bytesU32(746801253n), bytesByte(37n), bytesU32(122880n), bytesByte(1n)]),
    acc
  );
}

/** Emit the three-instruction poll, preserving the signed <= 0 slow-path check. */
export function xaAcrX64PollIr(): unknown {
  return reverse(xaAsm(null, label("rt_acr_poll"), xaAcrX64DecrementReds, jcc("le", "rt_acr_poll_slow"), ret()));
}

/** Subtract one reduction from the r15-pinned TC (tc-r15 x86-64 Android) without touching %gs or a register. */
// local
function xaAcrX64DecrementRedsR15(acc: unknown): unknown {
  return xaOp1(
    "ascii",
    bytesConcat([bytesByte(73n), bytesByte(131n), bytesByte(175n), bytesU32(122880n), bytesByte(1n)]),
    acc
  );
}

/** Emit the tc-r15 poll fast path (x86-64 Android), with the same signed <= 0 slow-path check. */
// local
function xaAcrX64PollIrR15(): unknown {
  return reverse(xaAsm(null, label("rt_acr_poll"), xaAcrX64DecrementRedsR15, jcc("le", "rt_acr_poll_slow"), ret()));
}

/** Drop a lookup/owner reference; only the last reference takes the freelist lock. */
// local
function xaAcrX64DescReleaseIr(): unknown {
  return reverse(
    xaAsm(
      null,
      label("rt_acr_desc_release"),
      movRi(0n, -1n),
      lockXaddMr(7n, 208n, 0n),
      cmpRi(0n, 1n),
      jcc("e", "rt_acr_desc_recycle"),
      ret()
    )
  );
}

/**
 * Raw Linux mremap (x86-64 syscall 25; the SysV 4th argument moves from rcx to r10) for the page-table moves of
 * linear packed-vector sends (rt_acr_mv_detach / rt_acr_mv_adopt), and madvise (28) for their copy fallback.
 */
// local
function xaAcrX64MremapIr(): unknown {
  return reverse(
    xaAsm(
      null,
      label("rt_acr_sys_mremap"),
      movRr(10n, 1n),
      movRi(0n, 25n),
      syscall(),
      ret(),
      label("rt_acr_madvise"),
      movRi(0n, 28n),
      syscall(),
      ret()
    )
  );
}

/** Prepend n qword stores of rax ([rdi+off], [rdi+off+8], ...) onto the reverse x86-64 IR accumulator acc. */
// local
function xaAcrX64ZeroQwords(off: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaAcrX64ZeroQwords(al_wrap((off + 8n)), al_wrap((n - 1n)), xaOp3("mov-mr", 7n, off, 0n, acc));
  }
}

/**
 * Clear a retired descriptor (32 qwords) or the five control/root regions of an off-stack TC (as xa-acr-a64-clear-ir
 * does) with straight-line stores of a zeroed rax, clobbering only rax: short rep stosq runs pay microcode startup.
 */
// local
function xaAcrX64ClearIr(): unknown {
  return reverse(
    xaAsm(
      null,
      label("rt_acr_clear_desc"),
      xorRr(0n, 0n),
      xaAcrX64ZeroQwords(0n, 32n),
      ret(),
      label("rt_acr_clear_tc"),
      xorRr(0n, 0n),
      xaAcrX64ZeroQwords(0n, 64n),
      xaAcrX64ZeroQwords(63392n, 4n),
      xaAcrX64ZeroQwords(65472n, 8n),
      xaAcrX64ZeroQwords(69632n, 21n),
      xaAcrX64ZeroQwords(122880n, 16n),
      ret()
    )
  );
}

/** Combine the context switch, scheduler fast paths, and the off-stack reset helper. */
export function xaAcrRtAsmIr(): unknown {
  return xaAcrRtConcat([
    xaAcrX64SwitchIr(),
    xaAcrX64TrampolineIr(),
    xaAcrX64InitFrameIr(),
    xaAcrX64PollIr(),
    xaAcrX64DescReleaseIr(),
    xaAcrX64ClearIr(),
    xaAcrX64MremapIr()
  ]);
}

/**
 * Combine the tc-r15 (x86-64 Android) context switch and poll with the shared x86-64 ACR stubs: zero %gs access,
 * FSGSBASE or arch_prctl.
 */
export function xaAcrRtAsmIrR15(): unknown {
  return xaAcrRtConcat([
    xaAcrX64SwitchIrR15(),
    xaAcrX64TrampolineIr(),
    xaAcrX64InitFrameIr(),
    xaAcrX64PollIrR15(),
    xaAcrX64DescReleaseIr(),
    xaAcrX64ClearIr(),
    xaAcrX64MremapIr()
  ]);
}

/** Declare handwritten ASM root signatures checked by xa-acr-check-asm-calls. */
export function xaAcrRtAsmRoots(): unknown {
  return [
    ["rt_acr_ctx_switch", ["i64", "i64", "i64"], null],
    ["rt_acr_ctx_init_frame", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_poll", null, null],
    ["rt_acr_desc_release", ["i64"], null],
    ["rt_acr_clear_tc", ["i64"], null],
    ["rt_acr_clear_desc", ["i64"], null],
    ["rt_acr_sys_mremap", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_madvise", ["i64", "i64", "i64"], ["i64"]]
  ];
}

/** Return any stock runtime routines referenced directly from handwritten ASM IR. */
export function xaAcrRtStockAsmRefs(): unknown {
  return null;
}

/** Return static AIR (data ...) forms for ACR env keys, symbols, and diagnostics. */
// local
function xaAcrRtDataForms(): unknown {
  return [
    [sym("data"), "acr_d_env_workers", "raw", "ALIEN_ACR_WORKERS="],
    [sym("data"), "acr_d_env_budget", "raw", "ALIEN_ACR_BUDGET="],
    [sym("data"), "acr_d_env_stack_kb", "raw", "ALIEN_ACR_STACK_KB="],
    [sym("data"), "acr_d_env_max_live", "raw", "ALIEN_ACR_MAX_LIVE="],
    [sym("data"), "acr_d_env_max_mbox", "raw", "ALIEN_ACR_MAX_MBOX="],
    [sym("data"), "acr_d_env_fsgsbase", "raw", "ALIEN_ACR_FSGSBASE="],
    [sym("data"), "acr_d_env_pool_cap", "raw", "ALIEN_ACR_POOL_CAP="],
    [sym("data"), "acr_d_env_work_steal", "raw", "ALIEN_ACR_WORK_STEAL="],
    [sym("data"), "acr_d_env_slab", "raw", "ALIEN_ACR_SLAB="],
    [sym("data"), "acr_d_env_guard_pages", "raw", "ALIEN_ACR_GUARD_PAGES="],
    [sym("data"), "acr_d_env_nursery_kb", "raw", "ALIEN_ACR_NURSERY_KB="],
    [sym("data"), "acr_d_env_sim_seed", "raw", "ALIEN_ACR_SIM_SEED="],
    [sym("data"), "acr_d_env_sim_tc_oom", "raw", "ALIEN_ACR_SIM_TC_OOM="],
    [sym("data"), "acr_d_env_tc_cache", "raw", "ALIEN_ACR_TC_CACHE="],
    [sym("data"), "acr_d_auxv_path", "raw", "/proc/self/auxv"],
    [
      sym("data"),
      "acr_d_down_normal",
      "raw",
      [
        5n,
        4n,
        4n,
        0n,
        0n,
        0n,
        100n,
        111n,
        119n,
        110n,
        5n,
        8n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        5n,
        4n,
        6n,
        0n,
        0n,
        0n,
        110n,
        111n,
        114n,
        109n,
        97n,
        108n
      ]
    ],
    [
      sym("data"),
      "acr_d_down_error",
      "raw",
      [
        5n,
        4n,
        4n,
        0n,
        0n,
        0n,
        100n,
        111n,
        119n,
        110n,
        5n,
        8n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        5n,
        4n,
        5n,
        0n,
        0n,
        0n,
        101n,
        114n,
        114n,
        111n,
        114n,
        0n
      ]
    ],
    [sym("data"), "acr_d_sym_ok", "string", "ok"],
    [sym("data"), "acr_d_sym_err", "string", "err"],
    [sym("data"), "acr_d_sym_down", "string", "down"],
    [sym("data"), "acr_d_sym_normal", "string", "normal"],
    [sym("data"), "acr_d_sym_error", "string", "error"],
    [sym("data"), "acr_d_sym_noproc", "string", "noproc"],
    [sym("data"), "acr_d_msg_not_pid", "string", "Expected pid\n"],
    [sym("data"), "acr_d_msg_sched_err", "string", "ACR scheduler initialization error\n"],
    [sym("data"), "acr_d_msg_spawn_err", "string", "ACR actor spawn error\n"],
    [sym("data"), "acr_d_msg_max_live", "string", "ACR max live actors limit exceeded\n"],
    [sym("data"), "acr_d_msg_cap_err", "string", "ACR actor capture copy error\n"],
    [sym("data"), "acr_d_msg_net_err", "string", "Remote actor send is not supported in ACR mode\n"],
    [
      sym("data"),
      "acr_d_msg_not_actor",
      "string",
      "Actor operation called from non-actor native thread\n"
    ],
    [sym("data"), "acr_d_msg_id_ovf", "string", "ACR local actor ID space exhausted\n"],
    [sym("data"), "acr_d_msg_mbox_full", "string", "ACR actor mailbox capacity exceeded\n"],
    [
      sym("data"),
      "acr_d_msg_mv_timeout",
      "string",
      "recv-i64-vec/recv-f64-vec: timed out waiting for a packed vector\n"
    ],
    [
      sym("data"),
      "acr_d_msg_mv_kind",
      "string",
      "recv-i64-vec/recv-f64-vec: message is not the expected packed vector\n"
    ],
    [
      sym("data"),
      "acr_d_msg_mv_remap",
      "string",
      "ACR linear send: heap pages could not be restored after a failed remap"
    ],
    [sym("data"), "acr_d_err_pfx", "string", "Error: "],
    [sym("data"), "acr_d_nl", "string", "\n"]
  ];
}

/**
 * Return Alien-S v2 routines for env config parsing, the refcounted descriptor pool,
 * 65536-bucket actor hash table, runqueue helpers, and lazy main actor setup.
 */
// local
function xaAcrRtCoreRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_parse_env_u64",
      [
        [sym("key_ptr"), sym("i64")],
        [sym("key_len"), sym("i64")],
        [sym("def_val"), sym("i64")],
        [sym("min_val"), sym("i64")],
        [sym("max_val"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
        [sym("call"), "rt_w2p_env_get", sym("key_ptr"), sym("key_len")],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("vp"), 0n], [sym("<="), sym("vl"), 0n]],
          [sym("ret"), sym("def_val")]
        ],
        [
          sym("let"),
          [[sym("acc"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("vl")],
            [
              sym("let"),
              [
                [
                  sym("c"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("vp")], sym("i")]]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("c"), 48n], [sym(">"), sym("c"), 57n]],
                [sym("ret"), sym("def_val")]
              ],
              [
                sym("if"),
                [sym(">"), sym("acc"), 900000000000000000n],
                [sym("set!"), sym("acc"), sym("max_val")],
                [
                  sym("progn"),
                  [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], [sym("-"), sym("c"), 48n]]],
                  [sym("if"), [sym(">"), sym("acc"), sym("max_val")], [sym("set!"), sym("acc"), sym("max_val")]]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("if"), [sym("<"), sym("acc"), sym("min_val")], [sym("ret"), sym("min_val")]],
          [sym("if"), [sym(">"), sym("acc"), sym("max_val")], [sym("ret"), sym("max_val")]],
          [sym("ret"), sym("acc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_parse_sim_seed",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
        [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "acr_d_env_sim_seed"]], 19n],
        [sym("if"), [sym("or"), [sym("=="), sym("vp"), 0n], [sym("<="), sym("vl"), 0n]], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("acc"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("vl")],
            [
              sym("let*"),
              [
                [
                  sym("c"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("vp")], sym("i")]]
                ],
                [sym("digit"), sym("i64"), [sym("-"), sym("c"), 48n]]
              ],
              [sym("if"), [sym("or"), [sym("<"), sym("c"), 48n], [sym(">"), sym("c"), 57n]], [sym("ret"), 0n]],
              [
                sym("if"),
                [sym("u>"), sym("acc"), [sym("udiv"), [sym("-"), -1n, sym("digit")], 10n]],
                [sym("ret"), 0n]
              ],
              [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], sym("digit")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), sym("acc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sim_rand",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("rp"), sym("i64"), [sym("sym-addr"), "acr_sim_rng"]],
          [sym("x0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 0n]],
          [sym("x1"), sym("i64"), [sym("xor"), sym("x0"), [sym("shr"), sym("x0"), 12n]]],
          [sym("x2"), sym("i64"), [sym("xor"), sym("x1"), [sym("shl"), sym("x1"), 25n]]],
          [sym("x3"), sym("i64"), [sym("xor"), sym("x2"), [sym("shr"), sym("x2"), 27n]]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rp")], 0n, sym("x3")],
        [sym("ret"), [sym("*"), sym("x3"), 2685821657736338717n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_scrub_qwords",
      [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("if"),
            [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 0n], 0n],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 0n, 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_scrub_tc",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_acr_scrub_qwords", sym("tc"), 64n],
      [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 63392n], 4n],
      [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 65472n], 8n],
      [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 69632n], 21n],
      [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 122880n], 16n]
    ],
    [
      sym("routine"),
      "rt_acr_tc_ffi_release",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("cur"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064n]], 0n, 0n],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [sym("if"), [sym("!="), sym("sz"), 0n], [sym("sys-void"), sym("munmap"), sym("cur"), sym("sz")]],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70080n]], 0n], 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70080n]], 0n, 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_slab_cold_push_locked",
      [[sym("stk"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("i64"), [sym("sym-addr"), "acr_slab_cold_pages"]],
          [sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("pg"), 0n],
            [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8n], 510n]
          ],
          [
            sym("let"),
            [[sym("np"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]]],
            [sym("if"), [sym("or"), [sym("<="), sym("np"), 0n], [sym("u>"), sym("np"), -4096n]], [sym("ret")]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 0n, sym("pg")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 8n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0n, sym("np")],
            [sym("set!"), sym("pg"), sym("np")]
          ]
        ],
        [
          sym("let"),
          [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8n]]],
          [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("pg")], sym("cnt"), 8n, 16n, sym("stk")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8n, [sym("+"), sym("cnt"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_slab_cold_pop_locked",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("i64"), [sym("sym-addr"), "acr_slab_cold_pages"]],
          [sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0n]]
        ],
        [sym("if"), [sym("=="), sym("pg"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8n]]],
          [
            sym("if"),
            [sym("<="), sym("cnt"), 0n],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("cp")],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 0n]
              ],
              [sym("sys-void"), sym("munmap"), sym("pg"), 4096n],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("ni"), sym("i64"), [sym("-"), sym("cnt"), 1n]],
              [
                sym("stk"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pg")], sym("ni"), 8n, 16n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("ni"), 0n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("cp")],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 0n]
                ],
                [sym("sys-void"), sym("munmap"), sym("pg"), 4096n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8n, sym("ni")]
            ],
            [sym("ret"), sym("stk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_alloc_actor_region",
      null,
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("ssz"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0n]
          ],
          [
            sym("nsz"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
          ],
          [
            sym("slab"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("slab"), 0n],
          [
            sym("let*"),
            [
              [
                sym("slot_sz"),
                sym("i64"),
                [
                  sym("+"),
                  [sym("+"), sym("ssz"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 147456n, 135168n]],
                  sym("nsz")
                ]
              ],
              [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("slot_sz"), 3n, 34n, -1n, 0n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [sym("ret"), 0n, 0n, 0n, 0n]
            ],
            [
              sym("if"),
              [
                sym("<"),
                [
                  sym("sys"),
                  sym("mprotect"),
                  sym("m"),
                  [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n],
                  0n
                ],
                0n
              ],
              [
                sym("progn"),
                [sym("sys-void"), sym("munmap"), sym("m"), sym("slot_sz")],
                [sym("ret"), 0n, 0n, 0n, 0n]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("tc"), sym("i64"), [sym("+"), sym("m"), sym("ssz")]],
                [sym("ns"), sym("i64"), [sym("+"), sym("tc"), 123008n]]
              ],
              [sym("ret"), sym("m"), sym("tc"), sym("ns"), [sym("+"), sym("ns"), sym("nsz")]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [
              sym("slot_sz"),
              sym("i64"),
              [
                sym("+"),
                [sym("+"), sym("ssz"), sym("nsz")],
                [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 12288n]
              ]
            ],
            [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_slab_lock"]],
            [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_slab_free"]],
            [sym("stk"), sym("i64"), 0n]
          ],
          [
            sym("let"),
            [[sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124064n]]],
            [
              sym("if"),
              [sym("!="), sym("mslot"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("b"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_acr_mag_pop",
                      sym("mslot"),
                      112n,
                      120n,
                      sym("lk"),
                      [sym("sym-addr"), "acr_slab_batches"]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("b"), 0n],
                  [
                    sym("let"),
                    [[sym("ns"), sym("i64"), [sym("+"), sym("b"), 896n]]],
                    [
                      sym("ret"),
                      [sym("-"), [sym("-"), sym("b"), sym("ssz")], 2560n],
                      0n,
                      sym("ns"),
                      [sym("+"), sym("ns"), sym("nsz")]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("let"),
            [
              [
                sym("b"),
                sym("i64"),
                [sym("call"), "rt_acr_glob_pop", sym("fp"), [sym("sym-addr"), "acr_slab_batches"], 112n, 120n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("b"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_slab_warm_add_locked", -1n],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                  sym("let"),
                  [[sym("ns"), sym("i64"), [sym("+"), sym("b"), 896n]]],
                  [
                    sym("ret"),
                    [sym("-"), [sym("-"), sym("b"), sym("ssz")], 2560n],
                    0n,
                    sym("ns"),
                    [sym("+"), sym("ns"), sym("nsz")]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("cstk"), sym("i64"), [sym("call"), "rt_acr_slab_cold_pop_locked"]]],
            [
              sym("if"),
              [sym("!="), sym("cstk"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                  sym("let"),
                  [[sym("ns"), sym("i64"), [sym("+"), [sym("+"), sym("cstk"), sym("ssz")], 3456n]]],
                  [sym("ret"), sym("cstk"), 0n, sym("ns"), [sym("+"), sym("ns"), sym("nsz")]]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_cur"]], 0n]
              ],
              [
                sym("end"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_end"]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("cur"), 0n],
                [sym("u>"), [sym("+"), sym("cur"), sym("slot_sz")], sym("end")]
              ],
              [
                sym("let*"),
                [
                  [sym("chunk_sz"), sym("i64"), [sym("*"), sym("slot_sz"), 256n]],
                  [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("chunk_sz"), 3n, 34n, -1n, 0n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                  [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0n, 0n, 0n, 0n]]
                ],
                [sym("set!"), sym("cur"), sym("m")],
                [sym("set!"), sym("end"), [sym("+"), sym("m"), sym("chunk_sz")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_end"]], 0n, sym("end")]
              ]
            ],
            [sym("set!"), sym("stk"), sym("cur")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_cur"]],
              0n,
              [sym("+"), sym("cur"), sym("slot_sz")]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [
            sym("let"),
            [[sym("ns"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 3456n]]],
            [sym("ret"), sym("stk"), 0n, sym("ns"), [sym("+"), sym("ns"), sym("nsz")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_free_actor_region",
      [
        [sym("stk"), sym("i64")],
        [sym("tc"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("rb"), sym("i64")],
        [sym("ssz"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("or"), [sym("=="), sym("stk"), 0n], [sym("<="), sym("ssz"), 0n]], [sym("ret")]],
      [
        sym("let*"),
        [
          [
            sym("nsz"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
          ],
          [
            sym("slab"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n]
          ],
          [sym("b"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560n]],
          [
            sym("cns"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("slab"), 0n],
              [sym("+"), sym("tc"), 123008n],
              [sym("+"), sym("b"), 896n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("ns"), 0n], [sym("!="), sym("ns"), sym("cns")]],
          [sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("rb"), 0n], [sym("!="), sym("rb"), [sym("+"), sym("cns"), sym("nsz")]]],
          [sym("sys-void"), sym("munmap"), sym("rb"), 4096n]
        ],
        [
          sym("if"),
          [sym("!="), sym("slab"), 0n],
          [
            sym("let"),
            [
              [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_slab_lock"]],
              [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_slab_free"]],
              [sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124064n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("mslot"), 0n],
              [
                sym("progn"),
                [
                  sym("call-void"),
                  "rt_acr_mag_push",
                  sym("mslot"),
                  sym("b"),
                  112n,
                  120n,
                  sym("lk"),
                  [sym("sym-addr"), "acr_slab_batches"]
                ],
                [sym("ret")]
              ]
            ],
            [sym("call-void"), "rt_spin_lock", sym("lk")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("b")],
              112n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("b")],
            [sym("call-void"), "rt_acr_slab_warm_add_locked", 1n],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tc"), [sym("+"), sym("stk"), sym("ssz")]],
          [
            sym("sys-void"),
            sym("munmap"),
            sym("stk"),
            [
              sym("+"),
              [sym("+"), sym("ssz"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 147456n, 135168n]],
              sym("nsz")
            ]
          ],
          [
            sym("progn"),
            [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
            [sym("sys-void"), sym("munmap"), sym("stk"), sym("ssz")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_slab_warm_add_locked",
      [[sym("delta"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_warm_count"]]]],
        [
          sym("store-rel"),
          sym("i64"),
          sym("p"),
          0n,
          [sym("+"), [sym("load"), sym("i64"), sym("p"), 0n], sym("delta")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_slab_detach_excess",
      [[sym("gb"), sym("i64")], [sym("fp"), sym("i64")], [sym("keep"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("bp"), sym("i64"), sym("gb")],
          [sym("sp"), sym("i64"), sym("fp")],
          [sym("room"), sym("i64"), sym("keep")]
        ],
        [
          sym("while"),
          [sym(">="), sym("room"), 32n],
          [
            sym("let"),
            [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n]]],
            [sym("if"), [sym("=="), sym("b"), 0n], [sym("break")]],
            [sym("set!"), sym("bp"), [sym("+"), sym("b"), 120n]],
            [sym("set!"), sym("room"), [sym("-"), sym("room"), 32n]]
          ]
        ],
        [
          sym("let"),
          [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n]]],
          [
            sym("if"),
            [sym("!="), sym("b"), 0n],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("bp")],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 120n]
              ],
              [sym("call-void"), "rt_acr_slab_warm_add_locked", -32n],
              [sym("ret"), sym("b")]
            ]
          ]
        ],
        [
          sym("while"),
          [sym(">"), sym("room"), 0n],
          [
            sym("let"),
            [[sym("s"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]],
            [sym("if"), [sym("=="), sym("s"), 0n], [sym("ret"), 0n]],
            [sym("set!"), sym("sp"), [sym("+"), sym("s"), 112n]],
            [sym("set!"), sym("room"), [sym("-"), sym("room"), 1n]]
          ]
        ],
        [
          sym("let"),
          [[sym("s"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]],
          [
            sym("if"),
            [sym("!="), sym("s"), 0n],
            [
              sym("let"),
              [[sym("last"), sym("i64"), sym("s")], [sym("k"), sym("i64"), 1n]],
              [
                sym("while"),
                [
                  sym("and"),
                  [sym("<"), sym("k"), 32n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 112n], 0n]
                ],
                [sym("set!"), sym("last"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 112n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("sp")],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 112n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 112n, 0n],
              [sym("call-void"), "rt_acr_slab_warm_add_locked", [sym("-"), 0n, sym("k")]]
            ]
          ],
          [sym("ret"), sym("s")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_slab_reclaim_yield",
      [
        [sym("w"), sym("i64")],
        [sym("wseq_s"), sym("i64")],
        [sym("dl"), sym("i64")],
        [sym("epfd"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n], sym("wseq_s")],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym(">"), sym("dl"), 0n],
        [
          sym("let"),
          [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl")]],
            [sym("ret"), 1n]
          ]
        ]
      ],
      [
        sym("if"),
        [sym(">="), sym("epfd"), 0n],
        [sym("if"), [sym(">"), [sym("call"), "rt_w1s_ppoll_fd", sym("epfd"), 1n, 0n], 0n], [sym("ret"), 1n]]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_slab_reclaim_idle",
      [[sym("w"), sym("i64")], [sym("wseq_s"), sym("i64")], [sym("dl"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let*"),
        [
          [
            sym("ssz"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0n]
          ],
          [
            sym("nsz"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
          ],
          [
            sym("slot_sz"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), sym("ssz"), sym("nsz")],
              [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 12288n]
            ]
          ],
          [
            sym("pcap"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n]
          ],
          [sym("keep"), sym("i64"), [sym("if"), [sym("<="), sym("pcap"), 16n], 0n, 64n]],
          [sym("warm"), sym("i64"), [sym("sym-addr"), "acr_slab_warm_count"]],
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_slab_lock"]],
          [sym("gb"), sym("i64"), [sym("sym-addr"), "acr_slab_batches"]],
          [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_slab_free"]],
          [sym("sp_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 256n]]],
          [
            sym("shs"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ],
          [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]],
          [
            sym("sh"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("shs"), 0n],
                [sym(">="), sym("wid"), 0n],
                [
                  sym("<"),
                  sym("wid"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
                ]
              ],
              [sym("+"), sym("shs"), [sym("shl"), sym("wid"), 7n]],
              0n
            ]
          ],
          [
            sym("epfd"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("sh"), 0n],
                [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32n], 0n]
              ],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sh")], 8n],
              -1n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<="), sym("pcap"), 16n],
          [
            sym("let"),
            [
              [
                sym("mslot"),
                sym("i64"),
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n], 124064n]
              ]
            ],
            [
              sym("while"),
              [
                sym("and"),
                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8n], sym("pcap")],
                [
                  sym("=="),
                  [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                  0n
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0n]],
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 112n]],
                  [sym("s0"), sym("i64"), [sym("-"), [sym("-"), sym("b"), sym("ssz")], 2560n]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0n, sym("nxt")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("mslot")],
                  8n,
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8n], 1n]
                ],
                [sym("call-void"), "rt_acr_madvise_inward", sym("s0"), [sym("+"), sym("s0"), sym("slot_sz")]],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [sym("call-void"), "rt_acr_slab_cold_push_locked", sym("s0")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("warm")], 0n], sym("keep")],
            [
              sym("=="),
              [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
              0n
            ]
          ],
          [
            sym("let"),
            [[sym("batch"), sym("i64"), 0n], [sym("cnt"), sym("i64"), 0n]],
            [sym("call-void"), "rt_spin_lock", sym("lk")],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n], sym("wseq_s")],
                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("warm")], 0n], sym("keep")]
              ],
              [
                sym("set!"),
                sym("batch"),
                [sym("call"), "rt_acr_slab_detach_excess", sym("gb"), sym("fp"), sym("keep")]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [sym("if"), [sym("=="), sym("batch"), 0n], [sym("break")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), sym("batch")]],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n]],
                    [sym("s0"), sym("i64"), [sym("-"), [sym("-"), sym("cur"), sym("ssz")], 2560n]]
                  ],
                  [sym("call-void"), "rt_acr_madvise_inward", sym("s0"), [sym("+"), sym("s0"), sym("slot_sz")]],
                  [
                    sym("if"),
                    [sym("<"), sym("cnt"), 32n],
                    [
                      sym("progn"),
                      [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("sp_buf")], sym("cnt"), 8n, 0n, sym("s0")],
                      [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]]
                    ],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_spin_lock", sym("lk")],
                      [sym("call-void"), "rt_acr_slab_cold_push_locked", sym("s0")],
                      [sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("cnt"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                  sym("let"),
                  [[sym("j"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("j"), sym("cnt")],
                    [
                      sym("call-void"),
                      "rt_acr_slab_cold_push_locked",
                      [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp_buf")], sym("j"), 8n, 0n]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("tlk"), sym("i64"), [sym("sym-addr"), "acr_tcp_lock"]],
            [sym("tgb"), sym("i64"), [sym("sym-addr"), "acr_tcp_batches"]],
            [sym("keep_b"), sym("i64"), [sym("if"), [sym("<="), sym("pcap"), 16n], 0n, 2n]]
          ],
          [
            sym("while"),
            [
              sym("and"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0n], 0n],
              [
                sym("=="),
                [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                0n
              ]
            ],
            [
              sym("let"),
              [[sym("tb"), sym("i64"), 0n]],
              [sym("call-void"), "rt_spin_lock", sym("tlk")],
              [
                sym("if"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n], sym("wseq_s")],
                [
                  sym("let"),
                  [
                    [sym("prev"), sym("i64"), 0n],
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0n]],
                    [sym("seen"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("and"), [sym("!="), sym("cur"), 0n], [sym("<"), sym("seen"), sym("keep_b")]],
                    [sym("set!"), sym("prev"), sym("cur")],
                    [
                      sym("set!"),
                      sym("cur"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122952n]], 0n]
                    ],
                    [sym("set!"), sym("seen"), [sym("+"), sym("seen"), 1n]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("cur"), 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122992n]], 0n], 0n]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("nxt"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122952n]], 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("prev"), 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0n, sym("nxt")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("prev"), 122952n]], 0n, sym("nxt")]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122952n]], 0n, 0n],
                      [sym("set!"), sym("tb"), sym("cur")]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("tlk")],
              [sym("if"), [sym("=="), sym("tb"), 0n], [sym("break")]],
              [
                sym("let"),
                [[sym("c"), sym("i64"), sym("tb")]],
                [
                  sym("while"),
                  [sym("!="), sym("c"), 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("nx"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("c"), 122944n]], 0n]
                      ]
                    ],
                    [sym("call-void"), "rt_acr_tc_drop_cold_pages", sym("c")],
                    [sym("set!"), sym("c"), sym("nx")]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tb"), 122992n]], 0n, 1n],
              [sym("call-void"), "rt_spin_lock", sym("tlk")],
              [
                sym("let"),
                [[sym("tail"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0n]]],
                [
                  sym("if"),
                  [sym("=="), sym("tail"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0n, sym("tb")],
                  [
                    sym("progn"),
                    [
                      sym("while"),
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tail"), 122952n]], 0n], 0n],
                      [
                        sym("set!"),
                        sym("tail"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tail"), 122952n]], 0n]
                      ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tail"), 122952n]], 0n, sym("tb")]
                  ]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("tlk")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_glob_pop",
      [
        [sym("fp"), sym("i64")],
        [sym("gbatch"), sym("i64")],
        [sym("link"), sym("i64")],
        [sym("blink"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]]],
        [
          sym("if"),
          [sym("!="), sym("h"), 0n],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("fp")],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("h"), sym("link")]], 0n]
            ],
            [sym("ret"), sym("h")]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0n]]],
        [sym("if"), [sym("=="), sym("b"), 0n], [sym("ret"), 0n]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("gbatch")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("blink")]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("fp")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("link")]], 0n]
        ],
        [sym("ret"), sym("b")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tc_get",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_tcp_lock"]],
          [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_tcp_free"]],
          [sym("batches"), sym("i64"), [sym("sym-addr"), "acr_tcp_batches"]],
          [sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124088n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("mslot"), 0n],
          [
            sym("let"),
            [
              [
                sym("tc"),
                sym("i64"),
                [sym("call"), "rt_acr_mag_pop", sym("mslot"), 122944n, 122952n, sym("lk"), sym("batches")]
              ]
            ],
            [sym("if"), [sym("!="), sym("tc"), 0n], [sym("ret"), sym("tc")]]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [
            [
              sym("tc"),
              sym("i64"),
              [sym("call"), "rt_acr_glob_pop", sym("fp"), sym("batches"), 122944n, 122952n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("tc"), 0n],
            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("tc")]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("cur"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_cur"]], 0n]
            ],
            [
              sym("end"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_end"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("cur"), sym("end")],
            [
              sym("let"),
              [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4325376n, 3n, 34n, -1n, 0n]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0n]]
              ],
              [sym("set!"), sym("cur"), sym("m")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_end"]],
                0n,
                [sym("+"), sym("m"), 4325376n]
              ]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_cur"]],
            0n,
            [sym("+"), sym("cur"), 135168n]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [sym("ret"), sym("cur")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_madvise_pages",
      [[sym("lo"), sym("i64")], [sym("hi"), sym("i64")], [sym("pg"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("a"),
            sym("i64"),
            [sym("and"), [sym("+"), sym("lo"), [sym("-"), sym("pg"), 1n]], [sym("-"), 0n, sym("pg")]]
          ],
          [sym("b"), sym("i64"), [sym("and"), sym("hi"), [sym("-"), 0n, sym("pg")]]]
        ],
        [
          sym("if"),
          [sym("u<"), sym("a"), sym("b")],
          [sym("call"), "rt_acr_madvise", sym("a"), [sym("-"), sym("b"), sym("a")], 4n]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_madvise_inward",
      [[sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("pg"), sym("i64"), 0n]],
        [
          sym("impl"),
          [sym("apple"), [sym("set!"), sym("pg"), 16384n]],
          [
            sym("portable"),
            [
              sym("progn"),
              [
                sym("set!"),
                sym("pg"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]], 0n]
              ],
              [
                sym("if"),
                [sym("=="), sym("pg"), 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("pg"), [sym("call"), "rt_acr_probe_pagesz"]],
                  [
                    sym("if"),
                    [sym("!="), sym("pg"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]], 0n, sym("pg")]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_madvise_pages", sym("lo"), sym("hi"), sym("pg")],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tc_drop_cold_pages",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("pg"), sym("i64"), 0n],
          [
            sym("room"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("u<"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]], 0n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69944n]], 0n]
              ],
              1n,
              0n
            ]
          ]
        ],
        [
          sym("impl"),
          [sym("apple"), [sym("set!"), sym("pg"), 16384n]],
          [
            sym("portable"),
            [
              sym("set!"),
              sym("pg"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]], 0n]
            ]
          ]
        ],
        [sym("if"), [sym("=="), sym("pg"), 0n], [sym("ret")]],
        [
          sym("if"),
          [sym("!="), sym("room"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_madvise_pages", sym("tc"), [sym("+"), sym("tc"), 69632n], sym("pg")],
            [
              sym("call-void"),
              "rt_acr_madvise_pages",
              [sym("+"), sym("tc"), 73728n],
              [sym("+"), sym("tc"), 122880n],
              sym("pg")
            ]
          ],
          [sym("call-void"), "rt_acr_madvise_pages", sym("tc"), [sym("+"), sym("tc"), 122880n], sym("pg")]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tc_put",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_tcp_lock"]],
          [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_tcp_free"]],
          [sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124088n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("mslot"), 0n],
            [
              sym(">="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n],
              64n
            ]
          ],
          [
            sym("let*"),
            [
              [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mslot"), 24n]]],
              [sym("d"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("dp"), 0n], 1n]]
            ],
            [
              sym("if"),
              [sym("<="), sym("d"), -16n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), sym("dp"), 0n, 0n],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n, sym("d")]
              ],
              [sym("store"), sym("i64"), sym("dp"), 0n, sym("d")]
            ]
          ],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n, -1n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122992n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 123000n]], 0n, 0n],
        [
          sym("if"),
          [
            sym("<="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
            16n
          ],
          [sym("call-void"), "rt_acr_tc_drop_cold_pages", sym("tc")]
        ],
        [
          sym("if"),
          [sym("!="), sym("mslot"), 0n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_acr_mag_push",
              sym("mslot"),
              sym("tc"),
              122944n,
              122952n,
              sym("lk"),
              [sym("sym-addr"), "acr_tcp_batches"]
            ],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 122944n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("tc")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tc_fresh",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("call"), "rt_acr_tc_alloc"]]],
        [sym("if"), [sym("=="), sym("tc"), 0n], [sym("ret"), 0n]],
        [sym("call-void"), "rt_acr_clear_tc", sym("tc")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0n, sym("tc")],
        [sym("store"), sym("val"), [sym("i64->ptr"), sym("tc")], 65480n, [null]],
        [sym("ret"), sym("tc")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tc_alloc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("call"), "rt_acr_tc_get"]]],
        [
          sym("if"),
          [sym("!="), sym("tc"), 0n],
          [
            sym("let"),
            [[sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124088n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("mslot"), 0n],
                [
                  sym(">="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n],
                  64n
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mslot"), 24n]]],
                  [sym("d"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), sym("dp"), 0n], 1n]]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("d"), 16n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), sym("dp"), 0n, 0n],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n, sym("d")]
                  ],
                  [sym("store"), sym("i64"), sym("dp"), 0n, sym("d")]
                ]
              ],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n, 1n]
            ]
          ]
        ],
        [sym("ret"), sym("tc")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_fn_needs_tc",
      [[sym("fn"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fn")], 4n]],
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("hp"), sym("i64"), [sym("hp-get")]],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
          [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("or"),
              [
                sym("and"),
                [sym("!="), sym("ns"), 0n],
                [sym("u>="), sym("obj"), sym("ns")],
                [sym("u<"), sym("obj"), sym("hp")]
              ],
              [
                sym("and"),
                [sym("!="), sym("os"), 0n],
                [sym("u>="), sym("obj"), sym("os")],
                [sym("u<"), sym("obj"), sym("ob")]
              ]
            ],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tc_clean",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 208n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 200n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 320n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 400n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 65472n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 65496n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 69632n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 70040n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 70056n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 70064n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 122904n], 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("tp"), 122984n], 0n]
            ],
            0n,
            1n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tc_snapshot",
      [[sym("tc"), sym("i64")], [sym("b"), sym("i64")], [sym("restore"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("restore"), 0n],
        [
          sym("progn"),
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("b")],
            [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]],
            112n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("b"), 112n]],
            [sym("i64->ptr"), [sym("+"), sym("tc"), 8n]],
            504n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("b"), 616n]],
            [sym("i64->ptr"), [sym("+"), sym("tc"), 63392n]],
            32n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("b"), 648n]],
            [sym("i64->ptr"), [sym("+"), sym("tc"), 65472n]],
            64n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("b"), 712n]],
            [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]],
            168n
          ]
        ],
        [
          sym("progn"),
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]],
            [sym("i64->ptr"), sym("b")],
            112n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 8n]],
            [sym("i64->ptr"), [sym("+"), sym("b"), 112n]],
            504n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 63392n]],
            [sym("i64->ptr"), [sym("+"), sym("b"), 616n]],
            32n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 65472n]],
            [sym("i64->ptr"), [sym("+"), sym("b"), 648n]],
            64n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]],
            [sym("i64->ptr"), [sym("+"), sym("b"), 712n]],
            168n
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0n, sym("tc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_cblk_alloc",
      [[sym("cls"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_cblk_lock"]],
          [
            sym("fp"),
            sym("i64"),
            [sym("+"), [sym("sym-addr"), "acr_cblk_free"], [sym("shl"), sym("cls"), 3n]]
          ],
          [
            sym("gb"),
            sym("i64"),
            [sym("+"), [sym("sym-addr"), "acr_cblk_batches"], [sym("shl"), sym("cls"), 3n]]
          ],
          [sym("bsz"), sym("i64"), [sym("shl"), [sym("+"), sym("cls"), 1n], 6n]],
          [
            sym("mslot"),
            sym("i64"),
            [sym("call"), "rt_acr_mag_slot", [sym("+"), 124128n, [sym("shl"), sym("cls"), 4n]]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("mslot"), 0n],
          [
            sym("let"),
            [[sym("mb"), sym("i64"), [sym("call"), "rt_acr_mag_pop", sym("mslot"), 0n, 8n, sym("lk"), sym("gb")]]],
            [sym("if"), [sym("!="), sym("mb"), 0n], [sym("ret"), sym("mb")]],
            [
              sym("let*"),
              [
                [sym("bp"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124640n]],
                [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("p"), 0n],
                  [
                    sym("u>"),
                    [sym("+"), sym("p"), sym("bsz")],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 8n]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 262144n, 3n, 32802n, -1n, 0n]]],
                  [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
                  [sym("set!"), sym("p"), sym("m")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bp")], 8n, [sym("+"), sym("m"), 262144n]]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n, [sym("+"), sym("p"), sym("bsz")]],
              [sym("ret"), sym("p")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [[sym("gbk"), sym("i64"), [sym("call"), "rt_acr_glob_pop", sym("fp"), sym("gb"), 0n, 8n]]],
          [
            sym("if"),
            [sym("!="), sym("gbk"), 0n],
            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("gbk")]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("p"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_ptr"]], 0n]
            ],
            [
              sym("e"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_end"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("p"), 0n], [sym("u>"), [sym("+"), sym("p"), sym("bsz")], sym("e")]],
            [
              sym("let"),
              [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 1048576n, 3n, 34n, -1n, 0n]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0n]]
              ],
              [sym("set!"), sym("p"), sym("m")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_end"]],
                0n,
                [sym("+"), sym("m"), 1048576n]
              ]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_ptr"]],
            0n,
            [sym("+"), sym("p"), sym("bsz")]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [sym("ret"), sym("p")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_cblk_shrink",
      [[sym("b"), sym("i64")], [sym("ncls"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]],
          [sym("bp"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124640n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("bp"), 0n], [sym(">="), sym("ncls"), sym("cls")]],
          [sym("ret")]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n],
            [sym("+"), sym("b"), [sym("shl"), [sym("+"), sym("cls"), 1n], 6n]]
          ],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("bp")],
              0n,
              [sym("+"), sym("b"), [sym("shl"), [sym("+"), sym("ncls"), 1n], 6n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n, sym("ncls")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_cblk_free",
      [[sym("b"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]],
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_cblk_lock"]],
          [
            sym("fp"),
            sym("i64"),
            [sym("+"), [sym("sym-addr"), "acr_cblk_free"], [sym("shl"), sym("cls"), 3n]]
          ],
          [
            sym("mslot"),
            sym("i64"),
            [sym("call"), "rt_acr_mag_slot", [sym("+"), 124128n, [sym("shl"), sym("cls"), 4n]]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("mslot"), 0n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_acr_mag_push",
              sym("mslot"),
              sym("b"),
              0n,
              8n,
              sym("lk"),
              [sym("+"), [sym("sym-addr"), "acr_cblk_batches"], [sym("shl"), sym("cls"), 3n]]
            ],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("b")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("b")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_nz_range",
      [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("c"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("if"),
            [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 0n], 0n],
            [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("c")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_snap_nnz",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("+"),
          [
            sym("+"),
            [
              sym("+"),
              [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 122880n], 14n],
              [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 8n], 63n]
            ],
            [
              sym("+"),
              [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 63392n], 4n],
              [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 65472n], 8n]
            ]
          ],
          [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 69632n], 21n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_spk_pack",
      [
        [sym("p"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("bm"), sym("i64")],
        [sym("bit0"), sym("i64")],
        [sym("d"), sym("i64")],
        [sym("lim"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("d"), 0n], [sym("ret"), 0n]],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("q"), sym("i64"), sym("d")]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let"),
            [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 0n]]],
            [
              sym("if"),
              [sym("!="), sym("v"), 0n],
              [
                sym("let*"),
                [
                  [sym("bit"), sym("i64"), [sym("+"), sym("bit0"), sym("i")]],
                  [sym("wp"), sym("i64"), [sym("+"), sym("bm"), [sym("shl"), [sym("shr"), sym("bit"), 6n], 3n]]]
                ],
                [sym("if"), [sym("u>"), [sym("+"), sym("q"), 8n], sym("lim")], [sym("ret"), 0n]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("wp")],
                  0n,
                  [
                    sym("or"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n],
                    [sym("shl"), 1n, [sym("and"), sym("bit"), 63n]]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("q")], 0n, sym("v")],
                [sym("set!"), sym("q"), [sym("+"), sym("q"), 8n]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("q")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_spk_unpack",
      [
        [sym("p"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("bm"), sym("i64")],
        [sym("bit0"), sym("i64")],
        [sym("q0"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("q"), sym("i64"), sym("q0")]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let"),
            [[sym("bit"), sym("i64"), [sym("+"), sym("bit0"), sym("i")]]],
            [
              sym("if"),
              [
                sym("!="),
                [
                  sym("and"),
                  [
                    sym("load"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("shl"), [sym("shr"), sym("bit"), 6n], 3n]]],
                    0n
                  ],
                  [sym("shl"), 1n, [sym("and"), sym("bit"), 63n]]
                ],
                0n
              ],
              [
                sym("progn"),
                [
                  sym("storex"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("p")],
                  sym("i"),
                  8n,
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("q")], 0n]
                ],
                [sym("set!"), sym("q"), [sym("+"), sym("q"), 8n]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("q")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_snap_sparse",
      [
        [sym("tc"), sym("i64")],
        [sym("s"), sym("i64")],
        [sym("restore"), sym("i64")],
        [sym("lim"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("restore"), 0n],
        [
          sym("progn"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("s")], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("s")], 8n, 0n],
          [
            sym("let*"),
            [
              [
                sym("d0"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_spk_pack",
                  [sym("+"), sym("tc"), 122880n],
                  14n,
                  sym("s"),
                  0n,
                  [sym("+"), sym("s"), 16n],
                  sym("lim")
                ]
              ],
              [
                sym("d1"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_spk_pack",
                  [sym("+"), sym("tc"), 8n],
                  63n,
                  sym("s"),
                  14n,
                  sym("d0"),
                  sym("lim")
                ]
              ],
              [
                sym("d2"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_spk_pack",
                  [sym("+"), sym("tc"), 63392n],
                  4n,
                  sym("s"),
                  77n,
                  sym("d1"),
                  sym("lim")
                ]
              ],
              [
                sym("d3"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_spk_pack",
                  [sym("+"), sym("tc"), 65472n],
                  8n,
                  sym("s"),
                  81n,
                  sym("d2"),
                  sym("lim")
                ]
              ]
            ],
            [
              sym("ret"),
              [
                sym("call"),
                "rt_acr_spk_pack",
                [sym("+"), sym("tc"), 69632n],
                21n,
                sym("s"),
                89n,
                sym("d3"),
                sym("lim")
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("q0"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_spk_unpack",
              [sym("+"), sym("tc"), 122880n],
              14n,
              sym("s"),
              0n,
              [sym("+"), sym("s"), 16n]
            ]
          ],
          [
            sym("q1"),
            sym("i64"),
            [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 8n], 63n, sym("s"), 14n, sym("q0")]
          ],
          [
            sym("q2"),
            sym("i64"),
            [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 63392n], 4n, sym("s"), 77n, sym("q1")]
          ],
          [
            sym("q3"),
            sym("i64"),
            [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 65472n], 8n, sym("s"), 81n, sym("q2")]
          ],
          [
            sym("q4"),
            sym("i64"),
            [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 69632n], 21n, sym("s"), 89n, sym("q3")]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0n, sym("tc")],
        [sym("ret"), sym("q4")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_stk_detach",
      [[sym("act"), sym("i64")], [sym("atc"), sym("i64")], [sym("blk"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("stk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n]],
          [
            sym("top"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), sym("stk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
              2560n
            ]
          ],
          [sym("srsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n]],
          [sym("used"), sym("i64"), [sym("-"), sym("top"), sym("srsp")]],
          [sym("prev"), sym("i64"), sym("srsp")],
          [
            sym("fp"),
            sym("i64"),
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("srsp"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 40n, 0n]]],
              0n
            ]
          ],
          [
            sym("sv"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122920n]], 0n]
          ],
          [
            sym("cap"),
            sym("i64"),
            [sym("shl"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n], 1n], 6n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("atc")], 128n], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<="), sym("used"), 0n],
            [sym(">"), sym("used"), 4096n],
            [sym("!="), [sym("and"), sym("used"), 7n], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u<"), sym("sv"), sym("srsp")],
            [sym("u>"), [sym("+"), sym("sv"), 48n], sym("top")]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("while"),
          [sym("!="), sym("fp"), 0n],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("fp"), 7n], 0n],
              [sym("u<="), sym("fp"), sym("prev")],
              [sym("u>"), [sym("+"), sym("fp"), 16n], sym("top")]
            ],
            [sym("ret"), 0n]
          ],
          [sym("set!"), sym("prev"), sym("fp")],
          [sym("set!"), sym("fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]]
        ],
        [
          sym("if"),
          [
            sym("u>"),
            [
              sym("+"),
              [sym("+"), 96n, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16n]],
              sym("used")
            ],
            sym("cap")
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let*"),
          [
            [
              sym("soff"),
              sym("i64"),
              [
                sym("+"),
                64n,
                [sym("and"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16n], 15n], -16n]
              ]
            ],
            [
              sym("send"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_snap_sparse",
                sym("atc"),
                [sym("+"), sym("blk"), sym("soff")],
                0n,
                [sym("+"), sym("blk"), [sym("and"), [sym("-"), sym("cap"), sym("used")], -16n]]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("send"), 0n], [sym("ret"), 0n]],
          [
            sym("let"),
            [[sym("stoff"), sym("i64"), [sym("and"), [sym("+"), [sym("-"), sym("send"), sym("blk")], 15n], -16n]]],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("blk"), sym("stoff")]],
              [sym("i64->ptr"), sym("srsp")],
              sym("used")
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32n, sym("used")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n, sym("top")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48n, sym("soff")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 56n, sym("stoff")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24n, 1n],
            [
              sym("call-void"),
              "rt_acr_cblk_shrink",
              sym("blk"),
              [sym("shr"), [sym("-"), [sym("+"), sym("stoff"), sym("used")], 1n], 6n]
            ],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_snap_word",
      [[sym("s"), sym("i64")], [sym("idx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("q"), sym("i64"), [sym("+"), sym("s"), 16n]]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("idx")],
          [
            sym("if"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("load"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("s"), [sym("shl"), [sym("shr"), sym("i"), 6n], 3n]]],
                  0n
                ],
                [sym("shl"), 1n, [sym("and"), sym("i"), 63n]]
              ],
              0n
            ],
            [sym("set!"), sym("q"), [sym("+"), sym("q"), 8n]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [
              sym("and"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("s"), [sym("shl"), [sym("shr"), sym("idx"), 6n], 3n]]],
                0n
              ],
              [sym("shl"), 1n, [sym("and"), sym("idx"), 63n]]
            ],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("q")], 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_stk_drop",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("blk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n]],
          [
            sym("sn"),
            sym("i64"),
            [sym("+"), sym("blk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48n]]
          ],
          [sym("os"), sym("i64"), [sym("call"), "rt_acr_snap_word", sym("sn"), 18n]],
          [sym("oe"), sym("i64"), [sym("call"), "rt_acr_snap_word", sym("sn"), 19n]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
          [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n, 0n],
        [sym("call-void"), "rt_acr_cblk_free", sym("blk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_stk_attach",
      [[sym("act"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("blk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n]],
          [
            sym("ntc"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_tc_oom"]], 0n],
                0n
              ],
              [sym("call"), "rt_acr_tc_alloc"],
              0n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("ntc"), 0n],
          [sym("progn"), [sym("call-void"), "rt_acr_stk_drop", sym("act")], [sym("ret"), 0n]]
        ],
        [
          sym("let-mv"),
          [
            [sym("stk"), sym("i64")],
            [sym("_tc0"), sym("i64")],
            [sym("ns"), sym("i64")],
            [sym("rb"), sym("i64")]
          ],
          [sym("call"), "rt_acr_alloc_actor_region"],
          [
            sym("if"),
            [sym("=="), sym("stk"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_acr_tc_put", sym("ntc")],
              [sym("call-void"), "rt_acr_stk_drop", sym("act")],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
              [sym("top"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560n]],
              [sym("used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32n]],
              [sym("otop"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n]],
              [sym("ostk"), sym("i64"), [sym("-"), [sym("-"), sym("otop"), 2560n], sym("ssz")]],
              [sym("delta"), sym("i64"), [sym("-"), sym("top"), sym("otop")]],
              [
                sym("srsp"),
                sym("i64"),
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], sym("delta")]
              ],
              [
                sym("nsz"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
              ],
              [sym("x64"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 1n, 0n]],
              [
                sym("slot"),
                sym("i64"),
                [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0n], 40n, 0n]]
              ]
            ],
            [sym("call-void"), "rt_acr_clear_tc", sym("ntc")],
            [
              sym("call"),
              "rt_acr_snap_sparse",
              sym("ntc"),
              [sym("+"), sym("blk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48n]],
              1n,
              0n
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("-"), sym("top"), sym("used")]],
              [
                sym("i64->ptr"),
                [sym("+"), sym("blk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 56n]]
              ],
              sym("used")
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [[sym("ofp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]],
                [sym("if"), [sym("=="), sym("ofp"), 0n], [sym("break")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, [sym("+"), sym("ofp"), sym("delta")]],
                [sym("set!"), sym("slot"), [sym("+"), sym("ofp"), sym("delta")]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("sv"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122920n]], 0n]
                ],
                [
                  sym("mvm"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 224n]], 0n]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("ntc"), 122920n]],
                0n,
                [sym("+"), sym("sv"), sym("delta")]
              ],
              [
                sym("if"),
                [sym("and"), [sym("u>="), sym("mvm"), sym("ostk")], [sym("u<"), sym("mvm"), sym("otop")]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("ntc"), 224n]],
                  0n,
                  [sym("+"), sym("mvm"), sym("delta")]
                ]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 16n]], 0n, sym("ns")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("ntc"), 24n]],
              0n,
              [sym("+"), sym("ns"), sym("nsz")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 120n]], 0n, sym("rb")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("ntc"), 504n]],
              0n,
              [
                sym("+"),
                sym("stk"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_guard_bytes"]], 0n]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0n], 24n, 80n]]],
              0n,
              sym("ns")
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0n], 16n, 72n]]],
              0n,
              [sym("+"), sym("ns"), sym("nsz")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n, sym("srsp")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, sym("stk")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n, sym("ntc")],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sarg_try_inline",
      [[sym("args"), sym("val")]],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("aw"), sym("i64"), [sym("val->i64"), sym("args")]]],
        [sym("if"), [sym("=="), sym("aw"), 7n], [sym("ret"), 0n, 0n, 0n]],
        [sym("if"), [sym("!="), [sym("and"), sym("aw"), 7n], 1n], [sym("ret"), -1n, 0n, 0n]],
        [
          sym("let*"),
          [
            [sym("true_w"), sym("i64"), [sym("val->i64"), [sym("true")]]],
            [sym("a0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("aw"), 1n]], 8n]],
            [
              sym("tl1"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("aw"), 1n]], 16n]
            ],
            [sym("w0"), sym("i64"), 0n],
            [sym("p0"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("and"), sym("a0"), 7n], 0n],
              [sym("=="), [sym("and"), sym("a0"), 7n], 3n],
              [sym("=="), sym("a0"), 7n],
              [sym("=="), sym("a0"), sym("true_w")]
            ],
            [sym("set!"), sym("w0"), [sym("if"), [sym("=="), sym("a0"), sym("true_w")], 6n, sym("a0")]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), sym("a0"), 7n], 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a0"), 5n]], 0n], 248n],
                  72n
                ]
              ],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("w0"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a0"), 5n]], 8n]
                ],
                [sym("set!"), sym("p0"), 4n]
              ],
              [sym("ret"), -1n, 0n, 0n]
            ]
          ],
          [sym("if"), [sym("=="), sym("tl1"), 7n], [sym("ret"), [sym("or"), 1n, sym("p0")], sym("w0"), 0n]],
          [sym("if"), [sym("!="), [sym("and"), sym("tl1"), 7n], 1n], [sym("ret"), -1n, 0n, 0n]],
          [
            sym("let"),
            [
              [
                sym("tl2"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("tl1"), 1n]], 16n]
              ]
            ],
            [sym("if"), [sym("!="), sym("tl2"), 7n], [sym("ret"), -1n, 0n, 0n]],
            [
              sym("let"),
              [
                [
                  sym("a1"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("tl1"), 1n]], 8n]
                ],
                [sym("w1"), sym("i64"), 0n],
                [sym("p1"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("and"), sym("a1"), 7n], 0n],
                  [sym("=="), [sym("and"), sym("a1"), 7n], 3n],
                  [sym("=="), sym("a1"), 7n],
                  [sym("=="), sym("a1"), sym("true_w")]
                ],
                [sym("set!"), sym("w1"), [sym("if"), [sym("=="), sym("a1"), sym("true_w")], 6n, sym("a1")]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), [sym("and"), sym("a1"), 7n], 5n],
                    [
                      sym("=="),
                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a1"), 5n]], 0n], 248n],
                      72n
                    ]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("set!"),
                      sym("w1"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a1"), 5n]], 8n]
                    ],
                    [sym("set!"), sym("p1"), 8n]
                  ],
                  [sym("ret"), -1n, 0n, 0n]
                ]
              ],
              [sym("ret"), [sym("or"), [sym("or"), 2n, sym("p0")], sym("p1")], sym("w0"), sym("w1")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sarg_compact",
      [[sym("m"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("u<="), sym("m"), 15n], [sym("ret"), sym("m")]],
      [
        sym("let*"),
        [
          [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n]],
          [sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("!="), [sym("shr"), sym("fl"), 32n], 0n], [sym("u>"), sym("plen"), 232n]],
          [sym("ret"), sym("m")]
        ],
        [
          sym("let"),
          [
            [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_sarg_lock"]],
            [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_sarg_free"]],
            [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124048n]],
            [sym("c"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("!="), sym("slot"), 0n],
            [
              sym("set!"),
              sym("c"),
              [
                sym("call"),
                "rt_acr_mag_pop",
                sym("slot"),
                0n,
                16n,
                sym("lk"),
                [sym("sym-addr"), "acr_sarg_batches"]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("c"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_spin_lock", sym("lk")],
              [
                sym("set!"),
                sym("c"),
                [sym("call"), "rt_acr_glob_pop", sym("fp"), [sym("sym-addr"), "acr_sarg_batches"], 0n, 16n]
              ],
              [
                sym("if"),
                [sym("=="), sym("c"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("p"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_ptr"]], 0n]
                    ],
                    [
                      sym("e"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_end"]], 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("p"), 0n], [sym("u>"), [sym("+"), sym("p"), 256n], sym("e")]],
                    [
                      sym("let"),
                      [[sym("nm"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 1048576n, 3n, 34n, -1n, 0n]]],
                      [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("nm"), 0n], [sym("u>"), sym("nm"), -4096n]],
                        [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("m")]]
                      ],
                      [sym("set!"), sym("p"), sym("nm")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_end"]],
                        0n,
                        [sym("+"), sym("nm"), 1048576n]
                      ]
                    ]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_ptr"]],
                    0n,
                    [sym("+"), sym("p"), 256n]
                  ],
                  [sym("set!"), sym("c"), sym("p")]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 8n, 256n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 16n, sym("fl")],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("c"), 24n]],
            [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
            sym("plen")
          ],
          [sym("call-void"), "rt_w2p_msg_free", sym("m")],
          [sym("ret"), sym("c")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sarg_free",
      [[sym("m"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("u<="), sym("m"), 15n], [sym("ret")]],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n], 256n],
        [sym("tailcall"), "rt_w2p_msg_free", sym("m")]
      ],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_sarg_lock"]],
          [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_sarg_free"]],
          [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124048n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("slot"), 0n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_acr_mag_push",
              sym("slot"),
              sym("m"),
              0n,
              16n,
              sym("lk"),
              [sym("sym-addr"), "acr_sarg_batches"]
            ],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("m")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("m")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mag_slot",
      [[sym("off"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("w"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("w"), 0n], [sym("ret"), 0n]],
        [sym("ret"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n], sym("off")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mag_pop",
      [
        [sym("slot"), sym("i64")],
        [sym("link"), sym("i64")],
        [sym("blink"), sym("i64")],
        [sym("glock"), sym("i64")],
        [sym("gbatch"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]],
        [
          sym("if"),
          [sym("!="), sym("h"), 0n],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("slot")],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("h"), sym("link")]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("slot")],
              8n,
              [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n], 1n]
            ],
            [sym("ret"), sym("h")]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0n], 0n],
        [sym("ret"), 0n]
      ],
      [sym("call-void"), "rt_spin_lock", sym("glock")],
      [
        sym("let"),
        [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0n]]],
        [
          sym("if"),
          [sym("!="), sym("b"), 0n],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("gbatch")],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("blink")]], 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("gbatch"), [sym("sym-addr"), "acr_slab_batches"]],
              [sym("call-void"), "rt_acr_slab_warm_add_locked", -32n]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("glock")],
        [sym("if"), [sym("=="), sym("b"), 0n], [sym("ret"), 0n]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("slot")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("link")]], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n, 31n],
        [sym("ret"), sym("b")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mag_push",
      [
        [sym("slot"), sym("i64")],
        [sym("node"), sym("i64")],
        [sym("link"), sym("i64")],
        [sym("blink"), sym("i64")],
        [sym("glock"), sym("i64")],
        [sym("gbatch"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), [sym("+"), sym("node"), sym("link")]],
        0n,
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, sym("node")],
      [
        sym("let"),
        [
          [
            sym("c"),
            sym("i64"),
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n], 1n]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("c"), 64n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n, sym("c")],
            [sym("ret")]
          ]
        ],
        [
          sym("let"),
          [[sym("last"), sym("i64"), sym("node")], [sym("i"), sym("i64"), 1n]],
          [
            sym("while"),
            [sym("<"), sym("i"), 32n],
            [
              sym("set!"),
              sym("last"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("last"), sym("link")]], 0n]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("slot")],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("last"), sym("link")]], 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n, 32n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("last"), sym("link")]], 0n, 0n],
          [sym("call-void"), "rt_spin_lock", sym("glock")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("node"), sym("blink")]],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0n, sym("node")],
          [
            sym("if"),
            [sym("=="), sym("gbatch"), [sym("sym-addr"), "acr_slab_batches"]],
            [sym("call-void"), "rt_acr_slab_warm_add_locked", 32n]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("glock")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_desc_alloc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_desc_lock"]],
          [sym("pp"), sym("i64"), [sym("sym-addr"), "acr_desc_ptr"]],
          [sym("pe"), sym("i64"), [sym("sym-addr"), "acr_desc_end"]],
          [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_desc_free"]],
          [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124032n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("slot"), 0n],
          [
            sym("let"),
            [
              [
                sym("mp"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_mag_pop",
                  sym("slot"),
                  160n,
                  168n,
                  sym("lk"),
                  [sym("sym-addr"), "acr_desc_batches"]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("mp"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_clear_desc", sym("mp")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mp")], 208n, 1n],
                [sym("ret"), sym("mp")]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [
            [
              sym("free"),
              sym("i64"),
              [sym("call"), "rt_acr_glob_pop", sym("fp"), [sym("sym-addr"), "acr_desc_batches"], 160n, 168n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("free"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_spin_unlock", sym("lk")],
              [sym("call-void"), "rt_acr_clear_desc", sym("free")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("free")], 208n, 1n],
              [sym("ret"), sym("free")]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pp")], 0n]],
            [sym("e"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe")], 0n]],
            [sym("want"), sym("i64"), [sym("if"), [sym("!="), sym("slot"), 0n], 8192n, 256n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("p"), 0n], [sym("u>"), [sym("+"), sym("p"), sym("want")], sym("e")]],
            [
              sym("let"),
              [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 1048576n, 3n, 34n, -1n, 0n]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0n]]
              ],
              [sym("set!"), sym("p"), sym("m")],
              [sym("set!"), sym("e"), [sym("+"), sym("m"), 1048576n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pe")], 0n, sym("e")]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pp")], 0n, [sym("+"), sym("p"), sym("want")]],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [
            sym("if"),
            [sym("!="), sym("slot"), 0n],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 1n]],
              [
                sym("while"),
                [sym("<"), sym("i"), 32n],
                [
                  sym("let"),
                  [[sym("d"), sym("i64"), [sym("+"), sym("p"), [sym("*"), sym("i"), 256n]]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("d")],
                    160n,
                    [sym("if"), [sym("<"), sym("i"), 31n], [sym("+"), sym("d"), 256n], 0n]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, [sym("+"), sym("p"), 256n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n, 31n]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 208n, 1n],
          [sym("ret"), sym("p")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_desc_recycle",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_desc_lock"]],
          [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_desc_free"]],
          [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124032n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("slot"), 0n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_acr_mag_push",
              sym("slot"),
              sym("act"),
              160n,
              168n,
              sym("lk"),
              [sym("sym-addr"), "acr_desc_batches"]
            ],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("act")],
          160n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("act")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tbl_ensure",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tp"), sym("i64"), [sym("sym-addr"), "acr_tbl_ptr"]],
          [sym("tbl"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n]]
        ],
        [sym("if"), [sym("!="), sym("tbl"), 0n], [sym("ret"), sym("tbl")]],
        [
          sym("let"),
          [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_tbl_lock"]]],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [sym("set!"), sym("tbl"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n]],
          [
            sym("if"),
            [sym("!="), sym("tbl"), 0n],
            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("tbl")]]
          ],
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 540672n, 3n, 34n, -1n, 0n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("call-void"), "rt_gc_oom"],
                [sym("ret"), 0n]
              ]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n, sym("m")],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [sym("ret"), sym("m")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tbl_insert",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tbl"), sym("i64"), [sym("call"), "rt_acr_tbl_ensure"]]],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret")]],
        [
          sym("let*"),
          [
            [
              sym("lid"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
            ],
            [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 65535n]],
            [
              sym("lk"),
              sym("i64"),
              [sym("+"), [sym("+"), sym("tbl"), 524288n], [sym("shl"), [sym("and"), sym("bkt"), 255n], 6n]]
            ]
          ],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("let"),
            [[sym("bkts"), sym("ptr"), [sym("i64->ptr"), sym("tbl")]]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("act")],
              160n,
              [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8n, 0n]
            ],
            [sym("storex"), sym("i64"), sym("bkts"), sym("bkt"), 8n, 0n, sym("act")]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tbl_lookup",
      [[sym("local_id"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("local_id"), 1n],
        [
          sym("let"),
          [
            [
              sym("main"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_main_act"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("main"), 0n],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("main")], 208n, 1n]
          ],
          [sym("ret"), sym("main")]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tbl_ptr"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("lid"), sym("i64"), [sym("and"), sym("local_id"), 4294967295n]],
            [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 65535n]],
            [
              sym("lk"),
              sym("i64"),
              [sym("+"), [sym("+"), sym("tbl"), 524288n], [sym("shl"), [sym("and"), sym("bkt"), 255n], 6n]]
            ]
          ],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("tbl")], sym("bkt"), 8n, 0n]
              ]
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("lid")],
                [
                  sym("progn"),
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 208n, 1n],
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
                  [sym("ret"), sym("cur")]
                ]
              ],
              [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 160n]]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tbl_unlink",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tbl_ptr"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret")]],
        [
          sym("let*"),
          [
            [
              sym("lid"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
            ],
            [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 65535n]],
            [
              sym("lk"),
              sym("i64"),
              [sym("+"), [sym("+"), sym("tbl"), 524288n], [sym("shl"), [sym("and"), sym("bkt"), 255n], 6n]]
            ]
          ],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("tbl")], sym("bkt"), 8n, 0n]
              ],
              [sym("prev"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 160n]]],
                [
                  sym("if"),
                  [sym("=="), sym("cur"), sym("act")],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("=="), sym("prev"), 0n],
                      [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("tbl")], sym("bkt"), 8n, 0n, sym("nxt")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 160n, sym("nxt")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 160n, 0n],
                    [sym("break")]
                  ]
                ],
                [sym("set!"), sym("prev"), sym("cur")],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_runq_push_locked",
      [[sym("w"), sym("i64")], [sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wp"), sym("ptr"), [sym("i64->ptr"), sym("w")]],
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]
        ],
        [sym("store"), sym("i64"), sym("ap"), 56n, 0n],
        [
          sym("store"),
          sym("i64"),
          sym("wp"),
          152n,
          [sym("+"), [sym("load"), sym("i64"), sym("wp"), 152n], 1n]
        ],
        [
          sym("let"),
          [[sym("tl"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 16n]]],
          [
            sym("if"),
            [sym("=="), sym("tl"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), sym("wp"), 8n, sym("act")],
              [sym("store"), sym("i64"), sym("wp"), 16n, sym("act")]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 56n, sym("act")],
              [sym("store"), sym("i64"), sym("wp"), 16n, sym("act")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_theap_up",
      [[sym("h"), sym("i64")], [sym("i"), sym("i64")], [sym("dl"), sym("i64")], [sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]], [sym("j"), sym("i64"), sym("i")]],
        [
          sym("while"),
          [sym(">"), sym("j"), 0n],
          [
            sym("let*"),
            [
              [sym("p"), sym("i64"), [sym("shr"), [sym("-"), sym("j"), 1n], 1n]],
              [sym("pdl"), sym("i64"), [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("p"), 1n], 8n, 16n]]
            ],
            [sym("if"), [sym("<="), sym("pdl"), sym("dl")], [sym("break")]],
            [
              sym("let"),
              [
                [
                  sym("pact"),
                  sym("i64"),
                  [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("p"), 1n], 8n, 24n]
                ]
              ],
              [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 16n, sym("pdl")],
              [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 24n, sym("pact")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pact")], 136n, sym("j")]
            ],
            [sym("set!"), sym("j"), sym("p")]
          ]
        ],
        [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 16n, sym("dl")],
        [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 24n, sym("act")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 136n, sym("j")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_theap_down",
      [[sym("h"), sym("i64")], [sym("i"), sym("i64")], [sym("dl"), sym("i64")], [sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n]],
          [sym("j"), sym("i64"), sym("i")]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("c"), sym("i64"), [sym("+"), [sym("shl"), sym("j"), 1n], 1n]]],
            [sym("if"), [sym(">="), sym("c"), sym("n")], [sym("break")]],
            [
              sym("let"),
              [[sym("cdl"), sym("i64"), [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("c"), 1n], 8n, 16n]]],
              [
                sym("if"),
                [sym("<"), [sym("+"), sym("c"), 1n], sym("n")],
                [
                  sym("let"),
                  [
                    [
                      sym("c2dl"),
                      sym("i64"),
                      [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), [sym("+"), sym("c"), 1n], 1n], 8n, 16n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("c2dl"), sym("cdl")],
                    [
                      sym("progn"),
                      [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]],
                      [sym("set!"), sym("cdl"), sym("c2dl")]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym(">="), sym("cdl"), sym("dl")], [sym("break")]],
              [
                sym("let"),
                [
                  [
                    sym("cact"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("c"), 1n], 8n, 24n]
                  ]
                ],
                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 16n, sym("cdl")],
                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 24n, sym("cact")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cact")], 136n, sym("j")]
              ],
              [sym("set!"), sym("j"), sym("c")]
            ]
          ]
        ],
        [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 16n, sym("dl")],
        [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1n], 8n, 24n, sym("act")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 136n, sym("j")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_theap_delete",
      [[sym("h"), sym("i64")], [sym("i"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]],
          [sym("last"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("hp"), 0n], 1n]]
        ],
        [sym("store"), sym("i64"), sym("hp"), 0n, sym("last")],
        [
          sym("if"),
          [sym("!="), sym("i"), sym("last")],
          [
            sym("let"),
            [
              [
                sym("ldl"),
                sym("i64"),
                [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("last"), 1n], 8n, 16n]
              ],
              [
                sym("lact"),
                sym("i64"),
                [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("last"), 1n], 8n, 24n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("i"), 0n],
                [
                  sym("<"),
                  sym("ldl"),
                  [
                    sym("loadx"),
                    sym("i64"),
                    sym("hp"),
                    [sym("shl"), [sym("shr"), [sym("-"), sym("i"), 1n], 1n], 1n],
                    8n,
                    16n
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_theap_up", sym("h"), sym("i"), sym("ldl"), sym("lact")],
              [sym("call-void"), "rt_acr_theap_down", sym("h"), sym("i"), sym("ldl"), sym("lact")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_timer_insert_locked",
      [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("dl"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("h"), 0n],
            [
              sym(">="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 8n]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("ocap"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("h"), 0n],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 8n]
                ]
              ],
              [sym("obytes"), sym("i64"), [sym("+"), [sym("shl"), sym("ocap"), 4n], 16n]],
              [
                sym("nbytes"),
                sym("i64"),
                [sym("if"), [sym("=="), sym("h"), 0n], 4096n, [sym("shl"), sym("obytes"), 1n]]
              ],
              [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("nbytes"), 3n, 34n, -1n, 0n]]
            ],
            [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
            [
              sym("if"),
              [sym("!="), sym("h"), 0n],
              [
                sym("progn"),
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("m")],
                  [sym("i64->ptr"), sym("h")],
                  [sym("+"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n], 4n], 16n]
                ],
                [sym("sys-void"), sym("munmap"), sym("h"), sym("obytes")]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("m")],
              8n,
              [sym("-"), [sym("shr"), sym("nbytes"), 4n], 1n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n, sym("m")],
            [sym("set!"), sym("h"), sym("m")]
          ]
        ],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208n, 1n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n, 1n],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n, [sym("+"), sym("n"), 1n]],
          [sym("call-void"), "rt_acr_theap_up", sym("h"), sym("n"), sym("dl"), sym("act")]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_timer_update_locked",
      [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("dl"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]],
          [sym("i"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 136n]],
          [
            sym("old"),
            sym("i64"),
            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("h")], [sym("shl"), sym("i"), 1n], 8n, 16n]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("dl"), sym("old")],
          [sym("call-void"), "rt_acr_theap_up", sym("h"), sym("i"), sym("dl"), sym("act")],
          [sym("call-void"), "rt_acr_theap_down", sym("h"), sym("i"), sym("dl"), sym("act")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_timer_remove_locked",
      [[sym("w"), sym("i64")], [sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n],
        [sym("ret")]
      ],
      [
        sym("let*"),
        [
          [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]],
          [sym("i"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 136n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("h"), 0n],
            [sym("u>="), sym("i"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n]],
            [
              sym("!="),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("h")], [sym("shl"), sym("i"), 1n], 8n, 24n],
              sym("act")
            ]
          ],
          [sym("progn"), [sym("sys-void"), sym("exit_group"), 125n], [sym("ret")]]
        ],
        [sym("call-void"), "rt_acr_theap_delete", sym("h"), sym("i")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 136n, 0n],
        [sym("call-void"), "rt_acr_desc_release", sym("act")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_runq_dec_locked",
      [[sym("w"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("l"),
            sym("i64"),
            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n], sym("n")]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n, sym("l")],
        [
          sym("if"),
          [sym("=="), sym("l"), 0n],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), sym("w")],
            160n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 160n], 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_pop_ready",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wp"), sym("ptr"), [sym("i64->ptr"), sym("w")]],
          [sym("sim"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sim"), 0n],
          [
            sym("let"),
            [[sym("act"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 80n]]],
            [
              sym("if"),
              [sym("!="), sym("act"), 0n],
              [sym("store"), sym("i64"), sym("wp"), 80n, 0n],
              [
                sym("progn"),
                [sym("set!"), sym("act"), [sym("load"), sym("i64"), sym("wp"), 8n]],
                [
                  sym("if"),
                  [sym("!="), sym("act"), 0n],
                  [
                    sym("let"),
                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n]]],
                    [sym("store"), sym("i64"), sym("wp"), 8n, sym("nxt")],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("wp"),
                      152n,
                      [sym("-"), [sym("load"), sym("i64"), sym("wp"), 152n], 1n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), sym("wp"), 152n], 0n],
                      [
                        sym("store-rel"),
                        sym("i64"),
                        sym("wp"),
                        160n,
                        [sym("+"), [sym("load"), sym("i64"), sym("wp"), 160n], 1n]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("nxt"), 0n], [sym("store"), sym("i64"), sym("wp"), 16n, 0n]]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("act"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n]
              ]
            ],
            [sym("ret"), sym("act")]
          ]
        ],
        [
          sym("let"),
          [[sym("rn"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 80n]]],
          [
            sym("if"),
            [sym("!="), sym("rn"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), sym("wp"), 80n, 0n],
              [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("head"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 8n]]],
          [sym("if"), [sym("=="), sym("head"), 0n], [sym("ret"), 0n]],
          [
            sym("let"),
            [[sym("qlen"), sym("i64"), 0n], [sym("cur"), sym("i64"), sym("head")]],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [sym("set!"), sym("qlen"), [sym("+"), sym("qlen"), 1n]],
              [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n]]
            ],
            [
              sym("let"),
              [
                [sym("pick"), sym("i64"), [sym("urem"), [sym("call"), "rt_acr_sim_rand"], sym("qlen")]],
                [sym("prev"), sym("i64"), 0n]
              ],
              [sym("set!"), sym("cur"), sym("head")],
              [
                sym("while"),
                [sym(">"), sym("pick"), 0n],
                [sym("set!"), sym("prev"), sym("cur")],
                [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n]],
                [sym("set!"), sym("pick"), [sym("-"), sym("pick"), 1n]]
              ],
              [
                sym("let"),
                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n]]],
                [
                  sym("if"),
                  [sym("=="), sym("prev"), 0n],
                  [sym("store"), sym("i64"), sym("wp"), 8n, sym("nxt")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 56n, sym("nxt")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("wp"),
                  152n,
                  [sym("-"), [sym("load"), sym("i64"), sym("wp"), 152n], 1n]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), sym("wp"), 152n], 0n],
                  [
                    sym("store-rel"),
                    sym("i64"),
                    sym("wp"),
                    160n,
                    [sym("+"), [sym("load"), sym("i64"), sym("wp"), 160n], 1n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), sym("wp"), 16n], sym("cur")],
                  [sym("store"), sym("i64"), sym("wp"), 16n, sym("prev")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n, 1n],
                [sym("ret"), sym("cur")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_wake_sleeping_peer",
      [[sym("skip_w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [[sym("ql"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("skip_w")], 152n]]],
        [sym("if"), [sym("<="), sym("ql"), 0n], [sym("ret")]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("ql"), 2n],
            [sym("or"), [sym("<"), sym("ql"), 256n], [sym("!="), [sym("and"), sym("ql"), 255n], 0n]]
          ],
          [
            sym("progn"),
            [sym("fence")],
            [
              sym("if"),
              [
                sym("=="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n],
                0n
              ],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_acr_signal_sleeping_peer", sym("skip_w")]
    ],
    [
      sym("routine"),
      "rt_acr_wake_sleeping_peer_io",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [[sym("ql"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n]]],
        [sym("if"), [sym("<="), sym("ql"), 0n], [sym("ret")]],
        [sym("fence")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n],
            0n
          ],
          [sym("tailcall"), "rt_acr_signal_sleeping_peer", sym("w")]
        ],
        [sym("if"), [sym("<="), sym("ql"), 1n], [sym("ret")]]
      ],
      [
        sym("let"),
        [
          [sym("ep"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 160n]],
          [
            sym("slot"),
            sym("i64"),
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n], 124120n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("ep"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, sym("ep")],
            [sym("ret")]
          ]
        ]
      ],
      [sym("tailcall"), "rt_acr_wake_sleeping_peer", sym("w")]
    ],
    [
      sym("routine"),
      "rt_acr_signal_sleeping_peer",
      [[sym("skip_w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("nw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
          ]
        ],
        [sym("if"), [sym("<="), sym("nw"), 1n], [sym("ret")]],
        [
          sym("let"),
          [
            [
              sym("warr"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
            ]
          ],
          [sym("if"), [sym("=="), sym("warr"), 0n], [sym("ret")]],
          [sym("fence")],
          [
            sym("let"),
            [
              [sym("base_id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("skip_w")], 72n]],
              [sym("k"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("k"), [sym("-"), sym("nw"), 1n]],
              [
                sym("let*"),
                [
                  [
                    sym("pid"),
                    sym("i64"),
                    [sym("urem"), [sym("+"), [sym("+"), sym("base_id"), 1n], sym("k")], sym("nw")]
                  ],
                  [sym("peer"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("pid"), 192n]]],
                  [sym("wk"), sym("i64"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("peer")]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("wk"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_acr_signal_worker", sym("peer"), sym("wk")], [sym("ret")]]
                ]
              ],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_peer_runnext_locked",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("nw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
          ],
          [
            sym("warr"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
          ],
          [sym("k"), sym("i64"), 0n]
        ],
        [sym("if"), [sym("or"), [sym("<="), sym("nw"), 1n], [sym("=="), sym("warr"), 0n]], [sym("ret"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("nw")],
          [
            sym("let"),
            [[sym("peer"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("k"), 192n]]]],
            [
              sym("if"),
              [sym("!="), sym("peer"), sym("w")],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_lock", sym("peer")],
                [
                  sym("let"),
                  [[sym("rn"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 80n]]],
                  [sym("call-void"), "rt_spin_unlock", sym("peer")],
                  [sym("if"), [sym("!="), sym("rn"), 0n], [sym("ret"), 1n]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rn_tag",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("or"),
          [
            sym("shl"),
            [
              sym("+"),
              [sym("shl"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], 7n],
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]
            ],
            1n
          ],
          1n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_try_steal",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("nw_s"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
          ]
        ],
        [sym("if"), [sym("<="), sym("nw_s"), 1n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]],
            [
              sym("warr_s"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
            ],
            [sym("stc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]],
            [sym("seen"), sym("i64"), 0n],
            [sym("k"), sym("i64"), 0n]
          ],
          [sym("if"), [sym("=="), sym("warr_s"), 0n], [sym("ret"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("k"), [sym("-"), sym("nw_s"), 1n]],
            [
              sym("let*"),
              [
                [
                  sym("vid"),
                  sym("i64"),
                  [sym("urem"), [sym("+"), [sym("+"), sym("wid"), 1n], sym("k")], sym("nw_s")]
                ],
                [sym("victim"), sym("i64"), [sym("+"), sym("warr_s"), [sym("*"), sym("vid"), 192n]]],
                [sym("vlen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 152n]],
                [
                  sym("vrn_h"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym(">"), sym("vlen"), 0n],
                    0n,
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80n]
                  ]
                ],
                [sym("snap"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 123008n], [sym("shl"), sym("vid"), 4n]]],
                [sym("go"), sym("i64"), [sym("if"), [sym(">="), sym("vlen"), 256n], 1n, 0n]]
              ],
              [sym("if"), [sym(">"), sym("vlen"), 0n], [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 1n]]],
              [
                sym("if"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 176n], 0n],
                [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 2n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("or"), [sym(">"), sym("vlen"), 0n], [sym("!="), sym("vrn_h"), 0n]],
                  [sym("=="), sym("go"), 0n]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("tag"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym(">"), sym("vlen"), 0n],
                        [sym("shl"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 160n], 1n],
                        [sym("call"), "rt_acr_rn_tag", sym("victim")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("tag"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0n]],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0n, sym("tag")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8n, 0n],
                      [sym("if"), [sym("!="), sym("vrn_h"), 0n], [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 2n]]]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("now"), sym("i64"), [sym("call"), "rt_acr_clock_now", sym("stc")]],
                        [sym("t0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8n]]
                      ],
                      [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 1n]],
                      [
                        sym("if"),
                        [sym("=="), sym("t0"), 0n],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("snap")],
                          8n,
                          [sym("if"), [sym("=="), sym("now"), 0n], 1n, sym("now")]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("<"), sym("now"), sym("t0")],
                            [sym(">="), [sym("-"), sym("now"), sym("t0")], 200000n]
                          ],
                          [sym("set!"), sym("go"), 1n]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("go"), 0n],
                  [
                    sym("or"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 8n], 0n],
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80n], 0n]
                  ],
                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 0n], 0n]
                ],
                [
                  sym("let-mv"),
                  [[sym("old_lk"), sym("i64")], [sym("got_lk"), sym("b1")]],
                  [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("victim")], 0n, 0n, 1n],
                  [
                    sym("if"),
                    sym("got_lk"),
                    [
                      sym("let*"),
                      [
                        [sym("cur"), sym("i64"), 0n],
                        [sym("prev"), sym("i64"), 0n],
                        [
                          sym("want"),
                          sym("i64"),
                          [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("victim")], 152n], 1n]
                        ],
                        [
                          sym("lim"),
                          sym("i64"),
                          [
                            sym("if"),
                            [sym("<"), sym("want"), 1n],
                            1n,
                            [sym("if"), [sym(">"), sym("want"), 32n], 32n, sym("want")]
                          ]
                        ],
                        [sym("got"), sym("i64"), 0n],
                        [sym("scanned"), sym("i64"), 0n],
                        [sym("first"), sym("i64"), 0n],
                        [sym("last"), sym("i64"), 0n]
                      ],
                      [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("victim")], 8n]],
                      [
                        sym("while"),
                        [
                          sym("and"),
                          [sym("!="), sym("cur"), 0n],
                          [sym("<"), sym("got"), sym("lim")],
                          [sym("<"), sym("scanned"), 64n]
                        ],
                        [
                          sym("let"),
                          [[sym("vnxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n]]],
                          [sym("set!"), sym("scanned"), [sym("+"), sym("scanned"), 1n]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], 0n],
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 144n], 0n]
                            ],
                            [
                              sym("progn"),
                              [
                                sym("if"),
                                [sym("=="), sym("prev"), 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("victim")], 8n, sym("vnxt")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 56n, sym("vnxt")]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("vnxt"), 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("victim")], 16n, sym("prev")]
                              ],
                              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("wid")],
                              [
                                sym("if"),
                                [sym("=="), sym("first"), 0n],
                                [sym("set!"), sym("first"), sym("cur")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 56n, sym("cur")]
                              ],
                              [sym("set!"), sym("last"), sym("cur")],
                              [sym("set!"), sym("got"), [sym("+"), sym("got"), 1n]]
                            ],
                            [sym("set!"), sym("prev"), sym("cur")]
                          ],
                          [sym("set!"), sym("cur"), sym("vnxt")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym(">"), sym("got"), 0n],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_acr_runq_dec_locked", sym("victim"), sym("got")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 56n, 0n],
                          [sym("call-void"), "rt_spin_unlock", sym("victim")],
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("victim")], 56n, [sym("-"), 0n, sym("got")]],
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, sym("got")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 16n, 1n],
                          [
                            sym("let"),
                            [[sym("rest"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("first")], 56n]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 56n, 0n],
                            [
                              sym("if"),
                              [sym("!="), sym("rest"), 0n],
                              [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_lock", sym("w")],
                                [
                                  sym("while"),
                                  [sym("!="), sym("rest"), 0n],
                                  [
                                    sym("let"),
                                    [[sym("rn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rest")], 56n]]],
                                    [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rest")],
                                    [sym("set!"), sym("rest"), sym("rn")]
                                  ]
                                ],
                                [sym("call-void"), "rt_spin_unlock", sym("w")],
                                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                              ]
                            ]
                          ],
                          [sym("ret"), sym("first")]
                        ],
                        [
                          sym("let"),
                          [[sym("vrn"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80n]]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("!="), sym("vrn"), 0n],
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 16n], 0n],
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 144n], 0n],
                              [
                                sym("=="),
                                [sym("call"), "rt_acr_rn_tag", sym("victim")],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0n]
                              ]
                            ],
                            [
                              sym("let-mv"),
                              [[sym("_old_rn"), sym("i64")], [sym("rn_ok"), sym("b1")]],
                              [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80n, sym("vrn"), 0n],
                              [
                                sym("if"),
                                sym("rn_ok"),
                                [
                                  sym("progn"),
                                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 8n, sym("wid")],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 56n, 0n],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 16n, 1n],
                                  [sym("call-void"), "rt_spin_unlock", sym("victim")],
                                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("victim")], 56n, -1n],
                                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, 1n],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8n, 0n],
                                  [sym("ret"), sym("vrn")]
                                ],
                                [sym("call-void"), "rt_spin_unlock", sym("victim")]
                              ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("victim")]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 168n, sym("seen")],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_claim_worker_wake_ex",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("wp"), sym("ptr"), [sym("i64->ptr"), sym("w")]],
          [sym("sf"), sym("i64"), [sym("load-acq"), sym("i64"), sym("wp"), 176n]]
        ],
        [sym("if"), [sym("=="), sym("sf"), 0n], [sym("ret"), 0n]],
        [
          sym("if"),
          [sym("=="), sym("sf"), 1n],
          [
            sym("let-mv"),
            [[sym("_old"), sym("i64")], [sym("claimed"), sym("b1")]],
            [sym("cas"), sym("i64"), sym("wp"), 176n, 1n, 0n],
            [
              sym("if"),
              sym("claimed"),
              [sym("progn"), [sym("xadd"), sym("i64"), sym("wp"), 32n, 1n], [sym("ret"), 1n]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("sf"), 2n],
          [
            sym("let-mv"),
            [[sym("_old2"), sym("i64")], [sym("claimed2"), sym("b1")]],
            [sym("cas"), sym("i64"), sym("wp"), 176n, 2n, 0n],
            [
              sym("if"),
              sym("claimed2"),
              [sym("progn"), [sym("xadd"), sym("i64"), sym("wp"), 32n, 1n], [sym("ret"), 2n]]
            ]
          ]
        ]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_claim_worker_wake",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("k"), sym("i64"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]],
        [sym("ret"), [sym("if"), [sym("!="), sym("k"), 0n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_shard_has_waiters",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("shs"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("shs"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]],
            [
              sym("nsh"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("wid"), 0n], [sym(">="), sym("wid"), sym("nsh")]],
            [sym("ret"), 0n]
          ],
          [
            sym("let"),
            [[sym("sh"), sym("i64"), [sym("+"), sym("shs"), [sym("shl"), sym("wid"), 7n]]]],
            [
              sym("ret"),
              [
                sym("if"),
                [
                  sym("or"),
                  [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32n], 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 48n], 0n]
                ],
                1n,
                0n
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_kick_worker",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("shs"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("shs"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]],
            [
              sym("nsh"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("wid"), 0n], [sym(">="), sym("wid"), sym("nsh")]],
            [sym("ret")]
          ],
          [
            sym("let"),
            [
              [
                sym("evfd"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("shs"), [sym("shl"), sym("wid"), 7n]]],
                  16n
                ]
              ],
              [sym("one"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
            ],
            [
              sym("if"),
              [sym(">="), sym("evfd"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("one")], 0n, 1n],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("evfd"), sym("one"), 8n]]],
                  [
                    sym("while"),
                    [sym("=="), sym("rc"), -4n],
                    [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("evfd"), sym("one"), 8n]]
                  ]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_signal_worker",
      [[sym("w"), sym("i64")], [sym("kind"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("kind"), 1n],
        [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32n], 129n, 1n, 0n, 0n, 0n],
        [
          sym("if"),
          [sym("=="), sym("kind"), 2n],
          [sym("call-void"), "rt_acr_reactor_kick_worker", sym("w")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_wake_local_io",
      [
        [sym("w"), sym("i64")],
        [sym("wid"), sym("i64")],
        [sym("act"), sym("i64")],
        [sym("waiter"), sym("i64")],
        [sym("take"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_spin_lock", sym("w")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n], sym("wid")],
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 5n]
        ],
        [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("w")], [sym("ret"), 0n]]
      ],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("waiter")], 56n, 1n],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 1n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), sym("act")],
        16n,
        [sym("if"), [sym("!="), sym("take"), 0n], 1n, 0n]
      ],
      [
        sym("if"),
        [sym("=="), sym("take"), 0n],
        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]
      ],
      [sym("call-void"), "rt_spin_unlock", sym("w")],
      [sym("ret"), [sym("if"), [sym("!="), sym("take"), 0n], 2n, 1n]]
    ],
    [
      sym("routine"),
      "rt_acr_wake_batch_on_worker",
      [[sym("w"), sym("i64")], [sym("wlist"), sym("i64")], [sym("take_first"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("warr"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
          ],
          [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]],
          [sym("first_act"), sym("i64"), 0n],
          [sym("pushed_w"), sym("i64"), 0n],
          [sym("cur"), sym("i64"), sym("wlist")],
          [sym("rest_head"), sym("i64"), 0n],
          [sym("rest_tail"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("w")],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let*"),
            [
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("act"), 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n], sym("wid")],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 5n]
              ],
              [
                sym("let"),
                [
                  [
                    sym("take"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("first_act"), 0n], [sym("!="), sym("take_first"), 0n]],
                      1n,
                      0n
                    ]
                  ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n, 1n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 1n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, sym("take")],
                [
                  sym("if"),
                  [sym("!="), sym("take"), 0n],
                  [sym("set!"), sym("first_act"), sym("act")],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                    [sym("set!"), sym("pushed_w"), 1n]
                  ]
                ]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, 0n],
                [
                  sym("if"),
                  [sym("=="), sym("rest_tail"), 0n],
                  [sym("set!"), sym("rest_head"), sym("cur")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rest_tail")], 0n, sym("cur")]
                ],
                [sym("set!"), sym("rest_tail"), sym("cur")]
              ]
            ],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("w")],
        [sym("set!"), sym("cur"), sym("rest_head")],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let*"),
            [
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("act"), 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n], sym("wid")]
              ],
              [
                sym("let"),
                [
                  [
                    sym("local"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_acr_wake_local_io",
                      sym("w"),
                      sym("wid"),
                      sym("act"),
                      sym("cur"),
                      [sym("if"), [sym("=="), sym("first_act"), 0n], sym("take_first"), 0n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("local"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("=="), sym("local"), 2n],
                      [sym("set!"), sym("first_act"), sym("act")],
                      [sym("set!"), sym("pushed_w"), 1n]
                    ],
                    [sym("set!"), sym("cur"), sym("nxt")],
                    [sym("continue")]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("act"), 0n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208n, 1n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, 0n],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n, 1n],
            [
              sym("if"),
              [sym("!="), sym("act"), 0n],
              [
                sym("let"),
                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]]],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 1n],
                [
                  sym("let"),
                  [[sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]]],
                  [
                    sym("if"),
                    [sym("<"), sym("widx"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                      [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 216n], 129n, 1n, 0n, 0n, 0n]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("ow"), sym("i64"), 0n],
                        [sym("taken"), sym("i64"), 0n],
                        [sym("need_wake"), sym("i64"), 0n],
                        [sym("wake_peer"), sym("i64"), 0n]
                      ],
                      [
                        sym("while"),
                        [sym("=="), 1n, 1n],
                        [sym("set!"), sym("ow"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
                        [sym("call-void"), "rt_spin_lock", sym("ow")],
                        [
                          sym("let"),
                          [[sym("widx2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]]],
                          [
                            sym("if"),
                            [sym("=="), sym("widx2"), sym("widx")],
                            [
                              sym("progn"),
                              [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 5n],
                                [
                                  sym("progn"),
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("!="), sym("ow"), sym("w")],
                                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n, sym("wid")],
                                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("ow")], 56n, -1n],
                                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, 1n],
                                      [sym("call-void"), "rt_spin_unlock", sym("ow")],
                                      [sym("set!"), sym("ow"), sym("w")],
                                      [sym("call-void"), "rt_spin_lock", sym("ow")]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("=="), sym("ow"), sym("w")],
                                      [sym("!="), sym("take_first"), 0n],
                                      [sym("=="), sym("first_act"), 0n]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n],
                                      [sym("set!"), sym("first_act"), sym("act")],
                                      [sym("set!"), sym("taken"), 1n]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                                      [sym("call-void"), "rt_acr_runq_push_locked", sym("ow"), sym("act")],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ow"), sym("w")],
                                        [sym("set!"), sym("pushed_w"), 1n],
                                        [
                                          sym("progn"),
                                          [sym("set!"), sym("wake_peer"), 1n],
                                          [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("ow")]],
                                          [
                                            sym("if"),
                                            [
                                              sym("and"),
                                              [sym("!="), sym("need_wake"), 0n],
                                              [
                                                sym("=="),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ow")], 8n],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ow")], 16n]
                                              ]
                                            ],
                                            [sym("set!"), sym("wake_peer"), 0n]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("call-void"), "rt_spin_unlock", sym("ow")],
                              [sym("break")]
                            ],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_spin_unlock", sym("ow")],
                              [sym("set!"), sym("widx"), sym("widx2")],
                              [sym("if"), [sym("<"), sym("widx"), 0n], [sym("break")]]
                            ]
                          ]
                        ]
                      ],
                      [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                      [
                        sym("if"),
                        [sym("!="), sym("need_wake"), 0n],
                        [sym("call-void"), "rt_acr_signal_worker", sym("ow"), sym("need_wake")]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("wake_peer"), 0n],
                        [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("ow")]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("!="), sym("act"), 0n], [sym("call-void"), "rt_acr_desc_release", sym("act")]],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("pushed_w"), 0n],
          [sym("call-void"), "rt_acr_wake_sleeping_peer_io", sym("w")]
        ],
        [sym("ret"), sym("first_act")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_no_thp_main",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("linux-kernel"),
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 123000n]],
            0n,
            1n
          ],
          [
            sym("if"),
            [
              sym("and"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
                0n
              ],
              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
            ],
            [
              sym("let*"),
              [
                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                [
                  sym("rb"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n]
                ],
                [
                  sym("re"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0n]
                ],
                [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                [sym("as"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                [sym("ae"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("rb"), 0n],
                  [sym("=="), sym("rb"), sym("ns")],
                  [sym("u>"), sym("re"), sym("rb")]
                ],
                [sym("sys-void"), sym("madvise"), sym("rb"), [sym("-"), sym("re"), sym("rb")], 15n]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("as"), 1n], 0n],
                [
                  sym("let*"),
                  [
                    [sym("sb"), sym("i64"), [sym("and"), sym("as"), -2n]],
                    [sym("rr"), sym("i64"), [sym("-"), sym("ae"), sym("sb")]]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("rr"), 0n]],
                    [sym("sys-void"), sym("madvise"), sym("os"), sym("rr"), 15n]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym("u>"), sym("rr"), 0n]],
                    [sym("sys-void"), sym("madvise"), sym("sb"), sym("rr"), 15n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
                  [sym("sys-void"), sym("madvise"), sym("os"), [sym("-"), sym("oe"), sym("os")], 15n]
                ]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ensure_main",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("mp"), sym("i64"), [sym("sym-addr"), "acr_main_act"]],
          [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0n]]
        ],
        [sym("if"), [sym("!="), sym("cur"), 0n], [sym("ret"), sym("cur")]],
        [
          sym("let"),
          [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_main_lock"]]],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0n]],
          [
            sym("if"),
            [sym("!="), sym("cur"), 0n],
            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("cur")]]
          ],
          [
            sym("let"),
            [[sym("act"), sym("i64"), [sym("call"), "rt_acr_desc_alloc"]]],
            [
              sym("if"),
              [sym("=="), sym("act"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("call-void"), "rt_gc_oom"],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("let"),
              [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
              [sym("store"), sym("i64"), sym("ap"), 0n, 1n],
              [sym("store"), sym("i64"), sym("ap"), 8n, -1n],
              [sym("store"), sym("i64"), sym("ap"), 16n, 7n],
              [sym("store"), sym("i64"), sym("ap"), 32n, 0n],
              [sym("store-rel"), sym("i64"), sym("ap"), 88n, 1n],
              [sym("store"), sym("val"), sym("ap"), 104n, [null]]
            ],
            [
              sym("let"),
              [[sym("tk"), sym("i64"), [sym("tc-load"), sym("thread-kind")]]],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("tk"), 4294967295n], 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("nid"),
                      sym("i64"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                    ]
                  ],
                  [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("nid"), 32n], 1n]]
                ]
              ]
            ],
            [sym("call-void"), "rt_acr_tbl_insert", sym("act")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0n, sym("act")],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [sym("call-void"), "rt_acr_no_thp_main"],
            [sym("ret"), sym("act")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_current_actor",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n]
          ]
        ],
        [sym("if"), [sym("!="), sym("act"), 0n], [sym("ret"), sym("act")]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n], 0n],
            [
              sym("and"),
              [sym("!="), [sym("tc-load"), sym("thread-kind")], 0n],
              [sym("!="), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295n], 1n]
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_actor"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("tailcall"), "rt_acr_ensure_main"]
      ]
    ]
  ];
}

/**
 * Return Alien-S v2 routines for message delivery, off-stack reaping, worker scheduling loop,
 * lazy scheduler startup, green-actor entry/catch, and preemption slow path.
 */
// local
function xaAcrRtSchedRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_pool_pop",
      [[sym("w"), sym("i64")], [sym("ssz"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_spin_lock", sym("w")],
      [
        sym("let"),
        [[sym("phead"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n]]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("phead"), 0n],
            [
              sym("=="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122960n]], 0n],
              sym("ssz")
            ]
          ],
          [
            sym("let"),
            [[sym("pcnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n]]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("w")],
              128n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122944n]], 0n]
            ],
            [
              sym("if"),
              [sym(">"), sym("pcnt"), 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n, [sym("-"), sym("pcnt"), 1n]]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("w")],
            [
              sym("ret"),
              sym("phead"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122952n]], 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122968n]], 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122976n]], 0n]
            ]
          ]
        ]
      ],
      [sym("call-void"), "rt_spin_unlock", sym("w")],
      [sym("ret"), 0n, 0n, 0n, 0n]
    ],
    [
      sym("routine"),
      "rt_acr_init_tc",
      [[sym("act"), sym("i64")], [sym("w"), sym("i64")], [sym("ns"), sym("i64")], [sym("rb"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]],
          [sym("stk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n]],
          [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
          [
            sym("slab_on"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n]
          ],
          [
            sym("top"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("slab_on"), 0n],
              sym("tc"),
              [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560n]
            ]
          ],
          [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
          [
            sym("nsz"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
          ],
          [
            sym("guard_off"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_guard_bytes"]], 0n]
          ],
          [
            sym("nid"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63392n]], 0n, 0n],
        [sym("store"), sym("i64"), sym("tp"), 0n, sym("tc")],
        [
          sym("store"),
          sym("i64"),
          sym("tp"),
          8n,
          [
            sym("or"),
            [sym("shl"), sym("nid"), 32n],
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
          ]
        ],
        [sym("store"), sym("i64"), sym("tp"), 16n, sym("ns")],
        [sym("store"), sym("i64"), sym("tp"), 24n, [sym("+"), sym("ns"), sym("nsz")]],
        [sym("store"), sym("i64"), sym("tp"), 32n, sym("nsz")],
        [sym("store"), sym("i64"), sym("tp"), 80n, sym("nsz")],
        [sym("store"), sym("i64"), sym("tp"), 120n, sym("rb")],
        [sym("store"), sym("i64"), sym("tp"), 136n, 512n],
        [sym("store"), sym("val"), sym("tp"), 232n, [null]],
        [sym("store"), sym("val"), sym("tp"), 240n, [null]],
        [sym("store"), sym("val"), sym("tp"), 248n, [null]],
        [sym("store"), sym("val"), sym("tp"), 256n, [null]],
        [sym("store"), sym("i64"), sym("tp"), 272n, 1n],
        [sym("store"), sym("i64"), sym("tp"), 504n, [sym("+"), sym("stk"), sym("guard_off")]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]],
          0n,
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n, sym("act")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n, sym("w")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122912n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122920n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122936n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122944n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122952n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122960n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122968n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122976n]], 0n, 0n],
        [
          sym("ret"),
          [
            sym("call"),
            "rt_acr_ctx_init_frame",
            sym("top"),
            [sym("sym-addr"), "rt_acr_actor_entry"],
            sym("ns"),
            [sym("+"), sym("ns"), sym("nsz")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_deliver_msg",
      [[sym("act"), sym("i64")], [sym("payload"), sym("i64")], [sym("immediate"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]],
          [sym("notify"), sym("i64"), 0n],
          [sym("can_direct"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 1n], 0n],
          [sym("call-void"), "rt_spin_lock", sym("mlk")]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n], 0n],
          [
            sym("progn"),
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n]],
            [
              sym("plen"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n], 0n],
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n],
                0n
              ]
            ],
            [
              sym("mcap"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_mbox"]], 0n]
            ],
            [sym("tot"), sym("i64"), [sym("+"), sym("mlen"), sym("plen")]]
          ],
          [
            sym("if"),
            [sym(">="), [sym("+"), sym("tot"), 1n], sym("mcap")],
            [
              sym("let"),
              [[sym("dlen"), sym("i64"), 0n]],
              [
                sym("if"),
                [sym("<"), sym("tot"), sym("mcap")],
                [
                  sym("let"),
                  [[sym("btc0"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("btc0"), 0n],
                      [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc0"), 122960n]], 0n],
                        0n
                      ]
                    ],
                    [sym("set!"), sym("dlen"), 1n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym(">="), [sym("+"), sym("tot"), sym("dlen")], sym("mcap")],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                  [sym("ret"), -1n]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("immediate"), 1n],
              [sym("=="), sym("mlen"), 0n],
              [sym("=="), sym("plen"), 0n],
              [sym(">"), sym("mcap"), 1n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], -2n]
            ],
            [
              sym("let*"),
              [
                [sym("cur_tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                [
                  sym("cur_act"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122888n]], 0n]
                ],
                [
                  sym("cur_w"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122896n]], 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("cur_act"), 0n],
                  [sym("!="), sym("cur_w"), 0n],
                  [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n]
                  ],
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n], 0n],
                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 8n], 0n],
                  [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
                    0n
                  ]
                ],
                [
                  sym("let"),
                  [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("btc"), 0n],
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n], 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]],
                        0n,
                        [sym("xor"), sym("payload"), 3n]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("old_rn"),
                            sym("i64"),
                            [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n, sym("act")]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("old_rn"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_lock", sym("cur_w")],
                            [sym("call-void"), "rt_acr_runq_push_locked", sym("cur_w"), sym("old_rn")],
                            [sym("call-void"), "rt_spin_unlock", sym("cur_w")]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("wake_i"),
                            sym("i64"),
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [
                                  sym("=="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n],
                                  0n
                                ],
                                [
                                  sym("!="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n],
                                  0n
                                ]
                              ],
                              1n,
                              0n
                            ]
                          ]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                        [
                          sym("if"),
                          [sym("!="), sym("wake_i"), 0n],
                          [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("immediate"), 1n], [sym("=="), sym("mlen"), 0n]],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, [sym("xor"), sym("payload"), 3n]],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("plen"), 0n], [sym(">"), sym("mcap"), 1n]],
                [sym("set!"), sym("can_direct"), 1n]
              ]
            ],
            [
              sym("let"),
              [
                [sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 80n]],
                [sym("msg"), sym("i64"), sym("payload")],
                [sym("append_node"), sym("i64"), 1n]
              ],
              [
                sym("if"),
                [sym("=="), sym("immediate"), 1n],
                [
                  sym("let"),
                  [
                    [
                      sym("wi"),
                      sym("i64"),
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("!="), sym("tl"), 0n],
                          [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 16n], [sym("shl"), 1n, 59n]],
                            0n
                          ]
                        ],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32n],
                        256n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("wi"), 256n],
                    [
                      sym("progn"),
                      [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("tl")], sym("wi"), 8n, 40n, sym("payload")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32n, [sym("+"), sym("wi"), 1n]],
                      [sym("set!"), sym("append_node"), 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("msg"), [sym("call"), "rt_w2p_msg_alloc", 0n]],
                      [
                        sym("if"),
                        [sym("=="), sym("msg"), 0n],
                        [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), -2n]]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 16n, [sym("shl"), 1n, 59n]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 24n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32n, 1n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 40n, sym("payload")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("immediate"), 2n],
                  [
                    sym("let"),
                    [
                      [sym("c0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("payload")], 0n]],
                      [sym("c1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("payload")], 8n]],
                      [
                        sym("wi"),
                        sym("i64"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("!="), sym("tl"), 0n],
                            [
                              sym("!="),
                              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 16n], [sym("shl"), 1n, 59n]],
                              0n
                            ]
                          ],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32n],
                          256n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<="), sym("wi"), 253n],
                      [
                        sym("progn"),
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("tl")], sym("wi"), 8n, 40n, 4n],
                        [
                          sym("storex"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("tl")],
                          [sym("+"), sym("wi"), 1n],
                          8n,
                          40n,
                          sym("c0")
                        ],
                        [
                          sym("storex"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("tl")],
                          [sym("+"), sym("wi"), 2n],
                          8n,
                          40n,
                          sym("c1")
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32n, [sym("+"), sym("wi"), 3n]],
                        [sym("set!"), sym("append_node"), 0n]
                      ],
                      [
                        sym("progn"),
                        [sym("set!"), sym("msg"), [sym("call"), "rt_w2p_msg_alloc", 0n]],
                        [
                          sym("if"),
                          [sym("=="), sym("msg"), 0n],
                          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), -2n]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 16n, [sym("shl"), 1n, 59n]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 24n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32n, 3n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 40n, 4n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 48n, sym("c0")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 56n, sym("c1")]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("append_node"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 0n, 0n],
                  [
                    sym("if"),
                    [sym("=="), sym("tl"), 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 72n, sym("msg")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 0n, sym("msg")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 80n, sym("msg")]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("notify"), [sym("if"), [sym("=="), sym("mlen"), 0n], 1n, 0n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n, [sym("+"), sym("mlen"), 1n]]
        ],
        [
          sym("if"),
          [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n], 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), sym("notify"), 0n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 152n, 1n]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("notify"), 0n],
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n], 0n]
              ],
              [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 152n], 129n, 1n, 0n, 0n, 0n]
            ],
            [sym("ret"), 1n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), 1n]]
        ],
        [
          sym("let*"),
          [
            [sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]],
            [
              sym("warr"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
            ],
            [sym("cur_tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [
              sym("cur_act"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122888n]], 0n]
            ],
            [
              sym("cur_w"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122896n]], 0n]
            ],
            [sym("w"), sym("i64"), 0n],
            [sym("need_wake"), sym("i64"), 0n],
            [sym("wake_peer"), sym("i64"), 0n],
            [sym("wake_idle"), sym("i64"), 0n],
            [sym("handoff"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("cur_act"), 0n],
              [sym("!="), sym("cur_w"), 0n],
              [sym("=="), sym("widx"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n]],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], -2n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n], 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 8n], 0n],
              [
                sym("=="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
                0n
              ]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
              [
                sym("if"),
                [sym("!="), sym("can_direct"), 0n],
                [
                  sym("let"),
                  [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("btc"), 0n],
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n], 0n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]],
                        0n,
                        [sym("xor"), sym("payload"), 3n]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n, 0n]
                    ]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n, 0n],
              [
                sym("let"),
                [
                  [
                    sym("old_rn"),
                    sym("i64"),
                    [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n, sym("act")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("old_rn"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_spin_lock", sym("cur_w")],
                    [sym("call-void"), "rt_acr_runq_push_locked", sym("cur_w"), sym("old_rn")],
                    [sym("call-void"), "rt_spin_unlock", sym("cur_w")]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("wake_i"),
                    sym("i64"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [
                          sym("=="),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n],
                          0n
                        ],
                        [
                          sym("!="),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n],
                          0n
                        ]
                      ],
                      1n,
                      0n
                    ]
                  ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                [
                  sym("if"),
                  [sym("!="), sym("wake_i"), 0n],
                  [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]
                ],
                [sym("ret"), 1n]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
            [sym("call-void"), "rt_spin_lock", sym("w")],
            [
              sym("let"),
              [[sym("widx2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]]],
              [
                sym("if"),
                [sym("=="), sym("widx2"), sym("widx")],
                [
                  sym("let"),
                  [
                    [
                      sym("timed"),
                      sym("i64"),
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n],
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], -2n]
                        ],
                        1n,
                        0n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("timed"), 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n]
                    ],
                    [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                      [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("can_direct"), 0n], [sym("=="), sym("timed"), 0n]],
                        [
                          sym("let"),
                          [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("!="), sym("btc"), 0n],
                              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n],
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n],
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n], 0n]
                            ],
                            [
                              sym("progn"),
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]],
                                0n,
                                [sym("xor"), sym("payload"), 3n]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n, 0n]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("!="), sym("cur_act"), 0n],
                          [sym("!="), sym("cur_w"), 0n],
                          [sym("=="), sym("timed"), 0n],
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n], 0n],
                          [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
                            0n
                          ]
                        ],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                          [
                            sym("if"),
                            [sym("!="), sym("w"), sym("cur_w")],
                            [
                              sym("progn"),
                              [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("act")],
                                8n,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n]
                              ],
                              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, -1n],
                              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 56n, 1n],
                              [sym("call-void"), "rt_spin_unlock", sym("w")],
                              [sym("set!"), sym("w"), sym("cur_w")],
                              [sym("call-void"), "rt_spin_lock", sym("w")]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n, 0n],
                          [
                            sym("let"),
                            [
                              [
                                sym("old_next"),
                                sym("i64"),
                                [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, sym("act")]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("old_next"), 0n],
                              [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("old_next")]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                            [sym("set!"), sym("wake_peer"), 1n],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [
                                  sym("!="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n],
                                  0n
                                ],
                                [
                                  sym("=="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n],
                                  0n
                                ]
                              ],
                              [sym("set!"), sym("wake_idle"), 1n]
                            ]
                          ],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 0n],
                          [sym("set!"), sym("handoff"), 1n]
                        ],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                          [
                            sym("let"),
                            [
                              [
                                sym("nwk"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("=="), sym("w"), sym("cur_w")],
                                [sym("!="), sym("cur_act"), 0n],
                                [sym(">"), sym("nwk"), 1n],
                                [sym("=="), sym("timed"), 0n]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("cidx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n]],
                                  [
                                    sym("oidx"),
                                    sym("i64"),
                                    [
                                      sym("urem"),
                                      [
                                        sym("+"),
                                        [sym("+"), sym("cidx"), 1n],
                                        [
                                          sym("urem"),
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n],
                                          [sym("-"), sym("nwk"), 1n]
                                        ]
                                      ],
                                      sym("nwk")
                                    ]
                                  ],
                                  [sym("ow"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("oidx"), 192n]]]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n, sym("oidx")],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, -1n],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("ow")], 56n, 1n],
                                [sym("call-void"), "rt_spin_unlock", sym("w")],
                                [sym("set!"), sym("w"), sym("ow")],
                                [sym("call-void"), "rt_spin_lock", sym("w")]
                              ]
                            ]
                          ],
                          [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                          [
                            sym("if"),
                            [
                              sym("!="),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                            ],
                            [sym("set!"), sym("wake_peer"), 1n]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("w"), sym("cur_w")],
                            [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("handoff"), 0n], [sym("call-void"), "rt_spin_unlock", sym("w")]],
                  [sym("break")]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_spin_unlock", sym("w")],
                  [sym("set!"), sym("widx"), sym("widx2")]
                ]
              ]
            ]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
          [
            sym("if"),
            [sym("!="), sym("need_wake"), 0n],
            [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), sym("wake_peer"), 0n],
              [sym("and"), [sym("=="), sym("handoff"), 0n], [sym("=="), sym("need_wake"), 0n]]
            ],
            [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
          ],
          [
            sym("if"),
            [sym("!="), sym("wake_idle"), 0n],
            [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_finish_handoff",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("w"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("w"), 0n],
          [
            sym("let"),
            [[sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n]]],
            [
              sym("if"),
              [sym("!="), sym("prev"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n, 0n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 64n, 0n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_try_recv_handoff",
      [[sym("act"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("w"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n]
          ],
          [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("w"), 0n],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("streak"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym(">="), sym("streak"), 64n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
              [
                sym(">"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n]
              ]
            ],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("next"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, 0n]]],
            [
              sym("if"),
              [sym("=="), sym("next"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 24n], 0n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 32n], 0n]
              ],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, sym("next")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("let"),
              [[sym("ntc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 32n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122896n]], 0n, sym("w")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("act")],
                120n,
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n], 1n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 4n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("next")], 16n, 1n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122912n]], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122928n]], 0n, 0n],
              [
                sym("if"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("next")], 192n], 2n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122880n]], 0n, 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n, sym("next")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n, sym("act")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n, [sym("+"), sym("streak"), 1n]],
              [
                sym("call-void"),
                "rt_acr_ctx_switch",
                [sym("+"), sym("act"), 24n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 24n],
                sym("ntc")
              ],
              [
                sym("let"),
                [
                  [
                    sym("w2"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("w2"), 0n],
                  [
                    sym("let"),
                    [[sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("prev"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96n, 0n],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 64n, 0n]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("ret"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_decode_local_down",
      [[sym("word"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("lid"), sym("i64"), [sym("shr"), sym("word"), 4n]],
          [sym("err_bit"), sym("i64"), [sym("and"), [sym("shr"), sym("word"), 3n], 1n]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, 4168n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("lid")],
        [
          sym("let"),
          [
            [sym("pid_val"), sym("val"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]],
            [
              sym("dn_w"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_down"]], 0n]
            ],
            [
              sym("rsn_addr"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("err_bit"), 0n],
                [sym("sym-addr"), "acr_sym_normal"],
                [sym("sym-addr"), "acr_sym_error"]
              ]
            ],
            [sym("rsn_w"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("dn_w"), 0n],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("dn_w"),
                [sym("val->i64"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_down"]]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("dn_w"), 7n], 3n],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_down"]],
                  0n,
                  sym("dn_w")
                ]
              ]
            ]
          ],
          [sym("set!"), sym("rsn_w"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("rsn_addr")], 0n]],
          [
            sym("if"),
            [sym("=="), sym("rsn_w"), 0n],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("rsn_w"),
                [
                  sym("val->i64"),
                  [
                    sym("call"),
                    "rt_b_string_to_symbol",
                    [
                      sym("if"),
                      [sym("=="), sym("err_bit"), 0n],
                      [sym("data"), "acr_d_sym_normal"],
                      [sym("data"), "acr_d_sym_error"]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("rsn_w"), 7n], 3n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rsn_addr")], 0n, sym("rsn_w")]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), sym("rsn_w")], [null]]],
              [sym("tail2"), sym("val"), [sym("call"), "rt_b_cons", sym("pid_val"), sym("tail1")]]
            ],
            [sym("ret"), [sym("call"), "rt_b_cons", [sym("i64->val"), sym("dn_w")], sym("tail2")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_deliver_local_down",
      [
        [sym("w"), sym("i64")],
        [sym("wid"), sym("i64")],
        [sym("raw_pid"), sym("i64")],
        [sym("is_err"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cached"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n]],
          [
            sym("borrowed"),
            sym("b1"),
            [
              sym("and"),
              [sym("!="), sym("cached"), 0n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], sym("wid")],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cached")], 88n], 0n]
            ]
          ],
          [
            sym("wact"),
            sym("i64"),
            [sym("if"), sym("borrowed"), sym("cached"), [sym("call"), "rt_acr_tbl_lookup", sym("wid")]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("wact"), 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("wact")], 88n], 0n],
              [
                sym("if"),
                [sym("=="), [sym("shr"), sym("raw_pid"), 32n], 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("packed"),
                      sym("i64"),
                      [
                        sym("or"),
                        [sym("shl"), sym("raw_pid"), 4n],
                        [sym("or"), [sym("if"), [sym("=="), sym("is_err"), 0n], 0n, 8n], 2n]
                      ]
                    ]
                  ],
                  [sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("packed"), 1n]
                ],
                [
                  sym("let"),
                  [[sym("enc"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("enc"), 0n],
                    [
                      sym("let"),
                      [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("enc"), 24n]]],
                        [
                          sym("msg"),
                          sym("i64"),
                          [
                            sym("val->i64"),
                            [
                              sym("if"),
                              [sym("=="), sym("is_err"), 0n],
                              [sym("data"), "acr_d_down_normal"],
                              [sym("data"), "acr_d_down_error"]
                            ]
                          ]
                        ]
                      ],
                      [sym("memcpy"), sym("p"), [sym("i64->ptr"), sym("msg")], 32n],
                      [sym("store"), sym("i64"), sym("p"), 12n, sym("raw_pid")],
                      [
                        sym("if"),
                        [sym("=="), sym("is_err"), 0n],
                        [sym("store"), sym("i8"), sym("p"), 32n, [sym("trunc"), sym("i8"), 0n]]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("enc")],
                        16n,
                        [sym("if"), [sym("=="), sym("is_err"), 0n], 33n, 32n]
                      ],
                      [
                        sym("if"),
                        [sym("<="), [sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("enc"), 0n], 0n],
                        [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("not"), sym("borrowed")], [sym("call-void"), "rt_acr_desc_release", sym("wact")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reap_actor",
      [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("is_err"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n]],
          [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
          [sym("atc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]],
          [
            sym("saved_ns"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("atc"), 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122968n]], 0n],
              0n
            ]
          ],
          [
            sym("saved_rb"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("atc"), 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122976n]], 0n],
              0n
            ]
          ],
          [
            sym("pcap"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n]
          ],
          [
            sym("cur_stk_sz"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0n]
          ],
          [sym("pooled"), sym("i64"), 0n],
          [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]],
          [sym("mons"), sym("i64"), 0n],
          [sym("imon"), sym("i64"), 0n],
          [sym("mhead"), sym("i64"), 0n],
          [sym("amsg"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n, 0n],
        [
          sym("let"),
          [[sym("pblk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n]]],
          [
            sym("if"),
            [sym("!="), sym("pblk"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n, 0n],
              [sym("call-void"), "rt_acr_cblk_free", sym("pblk")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n, 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n, 0n],
        [sym("set!"), sym("mons"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 96n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 96n, 0n],
        [sym("set!"), sym("imon"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 240n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 240n, 0n],
        [sym("set!"), sym("mhead"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 72n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 80n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, 0n],
        [sym("set!"), sym("amsg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n, 0n],
        [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 104n, [null]],
        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n, 0n],
        [
          sym("if"),
          [sym("!="), sym("atc"), 0n],
          [
            sym("let"),
            [
              [
                sym("sc_act"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944n]], 0n]
              ],
              [
                sym("sc_lid"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("sc_act"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944n]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952n]], 0n, 0n],
                [
                  sym("let"),
                  [[sym("old_wc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n]]],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("sc_act"), sym("act")],
                      [sym("=="), sym("old_wc"), sym("sc_act")],
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sc_act")], 88n], 0n]
                    ],
                    [sym("call-void"), "rt_acr_desc_release", sym("sc_act")],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n, sym("sc_act")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n, sym("sc_lid")],
                      [
                        sym("if"),
                        [sym("!="), sym("old_wc"), 0n],
                        [sym("call-void"), "rt_acr_desc_release", sym("old_wc")]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("if"), [sym("!="), sym("atc"), 0n], [sym("call-void"), "rt_acr_tc_ffi_release", sym("atc")]],
        [
          sym("if"),
          [sym("!="), sym("atc"), 0n],
          [
            sym("let*"),
            [
              [
                sym("slab_r"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n]
              ],
              [
                sym("cns"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("slab_r"), 0n],
                  [sym("+"), sym("atc"), 123008n],
                  [sym("+"), [sym("+"), sym("sb"), sym("ssz")], 3456n]
                ]
              ],
              [
                sym("bnsz"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("saved_ns"), 0n], [sym("!="), sym("saved_ns"), sym("cns")]],
              [
                sym("progn"),
                [sym("sys-void"), sym("munmap"), sym("saved_ns"), sym("bnsz")],
                [sym("set!"), sym("saved_ns"), 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("saved_rb"), 0n],
                [sym("!="), sym("saved_rb"), [sym("+"), sym("cns"), sym("bnsz")]]
              ],
              [
                sym("progn"),
                [sym("sys-void"), sym("munmap"), sym("saved_rb"), 4096n],
                [sym("set!"), sym("saved_rb"), 0n]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">"), sym("pcap"), 0n],
            [sym("!="), sym("sb"), 0n],
            [sym("!="), sym("atc"), 0n],
            [sym("=="), sym("ssz"), sym("cur_stk_sz")],
            [sym(">"), sym("ssz"), 4096n],
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n],
              0n
            ],
            [sym("<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n], sym("pcap")]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_scrub_tc", sym("atc")],
            [sym("call-void"), "rt_spin_lock", sym("w")],
            [
              sym("let"),
              [[sym("pcnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n]]],
              [
                sym("if"),
                [sym("<"), sym("pcnt"), sym("pcap")],
                [
                  sym("let"),
                  [[sym("phead"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n]]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944n]], 0n, sym("phead")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952n]], 0n, sym("sb")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122960n]], 0n, sym("ssz")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122968n]], 0n, sym("saved_ns")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122976n]], 0n, sym("saved_rb")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n, sym("atc")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n, [sym("+"), sym("pcnt"), 1n]],
                  [sym("set!"), sym("pooled"), 1n]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("w")]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n],
              0n
            ],
            [sym("!="), sym("atc"), 0n]
          ],
          [
            sym("if"),
            [
              sym("!="),
              sym("atc"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]],
                124104n
              ]
            ],
            [sym("call-void"), "rt_acr_tc_put", sym("atc")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("pooled"), 0n],
          [
            sym("call-void"),
            "rt_acr_free_actor_region",
            sym("sb"),
            sym("atc"),
            sym("saved_ns"),
            sym("saved_rb"),
            sym("ssz")
          ]
        ],
        [sym("call-void"), "rt_acr_tbl_unlink", sym("act")],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, -1n],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
        [sym("if"), [sym("u>"), sym("amsg"), 15n], [sym("call-void"), "rt_acr_sarg_free", sym("amsg")]],
        [
          sym("let"),
          [[sym("cur"), sym("i64"), sym("mhead")]],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], [sym("shl"), 1n, 57n]],
                  0n
                ],
                [sym("call-void"), "rt_acr_mv_drop", sym("cur")],
                [sym("call-void"), "rt_w2p_msg_free", sym("cur")]
              ],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n], 0n],
          [sym("call-void"), "rt_acr_propagate_links", sym("act"), sym("is_err")]
        ],
        [
          sym("let"),
          [
            [
              sym("lid_r"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
            ]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_acr_rwatch_on_exit", sym("lid_r"), sym("is_err")]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rmon_head"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_acr_rmon_purge_watcher", sym("lid_r")]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("!="), sym("imon"), 0n], [sym("!="), sym("mons"), 0n]],
          [
            sym("let*"),
            [
              [
                sym("nid"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
              ],
              [
                sym("lid"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
              ],
              [sym("raw_pid"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32n], sym("lid")]]
            ],
            [
              sym("if"),
              [sym("!="), sym("imon"), 0n],
              [
                sym("call-void"),
                "rt_acr_deliver_local_down",
                sym("w"),
                sym("imon"),
                sym("raw_pid"),
                sym("is_err")
              ]
            ],
            [
              sym("let"),
              [[sym("mc"), sym("i64"), sym("mons")]],
              [
                sym("while"),
                [sym("!="), sym("mc"), 0n],
                [
                  sym("let"),
                  [
                    [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 0n]],
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 8n]]
                  ],
                  [sym("call-void"), "rt_w2p_mon_free", sym("mc")],
                  [sym("call-void"), "rt_acr_deliver_local_down", sym("w"), sym("wid"), sym("raw_pid"), sym("is_err")],
                  [sym("set!"), sym("mc"), sym("nxt")]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_desc_release", sym("act")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_slot_oom",
      [[sym("w"), sym("i64")], [sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]],
        [
          sym("if"),
          [sym("!="), sym("tc"), 0n],
          [
            sym("let"),
            [
              [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40n]],
              [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48n]]
            ],
            [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
            [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
            [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
              [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n, 0n]
          ]
        ],
        [sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_worker_entry",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("oa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("pdl_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("probing"), sym("i64"), 0n],
          [sym("ran"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("tc")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n, sym("w")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 64n, 1n],
        [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 64n], 129n, 2147483647n, 0n, 0n, 0n],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [sym("act"), sym("i64"), 0n],
              [sym("min_dl"), sym("i64"), 0n],
              [sym("pushed_timer"), sym("i64"), 0n],
              [sym("wake_peer_t"), sym("i64"), 0n],
              [sym("sim"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n]]
            ],
            [sym("call-void"), "rt_spin_lock", sym("w")],
            [
              sym("let"),
              [
                [
                  sym("tk"),
                  sym("i64"),
                  [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], 1n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n, sym("tk")],
              [
                sym("let"),
                [
                  [sym("th"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]],
                  [sym("now"), sym("i64"), 0n]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 126472n]], 0n], 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("all_p"),
                        sym("i64"),
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), [sym("and"), sym("tk"), 15n], 0n],
                            [
                              sym("and"),
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n]
                            ]
                          ],
                          1n,
                          0n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("!="), sym("all_p"), 0n],
                        [
                          sym(">="),
                          [
                            sym("-"),
                            sym("tk"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 126480n]], 0n]
                          ],
                          2n
                        ]
                      ],
                      [
                        sym("let-mv"),
                        [[sym("rq"), sym("i64")], [sym("anow"), sym("i64")]],
                        [sym("call"), "rt_acr_arm_pending_locked", sym("w"), sym("tc"), sym("tk"), sym("all_p")],
                        [sym("if"), [sym("!="), sym("rq"), 0n], [sym("set!"), sym("pushed_timer"), 1n]],
                        [sym("set!"), sym("now"), sym("anow")],
                        [sym("set!"), sym("th"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("th"), 0n],
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 0n], 0n],
                    [
                      sym("or"),
                      [sym("=="), [sym("and"), sym("tk"), 15n], 0n],
                      [
                        sym("and"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("fired"), sym("i64"), 0n]],
                    [
                      sym("if"),
                      [sym("=="), sym("now"), 0n],
                      [sym("set!"), sym("now"), [sym("call"), "rt_acr_clock_now", sym("tc")]]
                    ],
                    [
                      sym("while"),
                      [
                        sym("and"),
                        [sym("!="), sym("th"), 0n],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 0n], 0n],
                        [sym("<"), sym("fired"), 1024n],
                        [
                          sym("or"),
                          [sym("<"), sym("now"), 0n],
                          [sym(">="), sym("now"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 16n]]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 24n]],
                          [sym("dl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 16n]]
                        ],
                        [sym("call-void"), "rt_acr_theap_delete", sym("th"), 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 136n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 144n, 0n],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], 4n],
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 128n], sym("dl")]
                          ],
                          [
                            sym("let-mv"),
                            [[sym("_old_tm"), sym("i64")], [sym("tm_ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n, 4n, 0n],
                            [
                              sym("if"),
                              sym("tm_ok"),
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 128n, -1n],
                                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("cur")],
                                [sym("set!"), sym("pushed_timer"), 1n]
                              ]
                            ]
                          ]
                        ],
                        [sym("call-void"), "rt_acr_desc_release", sym("cur")],
                        [sym("set!"), sym("fired"), [sym("+"), sym("fired"), 1n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("th"), 0n],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 0n], 0n]
                      ],
                      [sym("set!"), sym("min_dl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 16n]]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("sim"), 0n],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0n],
                    0n
                  ],
                  [sym("set!"), sym("act"), [sym("call"), "rt_acr_pop_ready", sym("w")]]
                ],
                [
                  sym("let"),
                  [[sym("streak"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n, 0n],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                      [
                        sym("or"),
                        [sym("!="), sym("pushed_timer"), 0n],
                        [sym(">="), sym("streak"), 64n],
                        [sym("=="), [sym("and"), sym("tk"), 15n], 0n]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("rn"),
                          sym("i64"),
                          [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                            [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, 0n],
                            0n
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("rn"), 0n],
                        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]
                      ],
                      [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n]],
                      [
                        sym("let"),
                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n, sym("nxt")],
                        [sym("call-void"), "rt_acr_runq_dec_locked", sym("w"), 1n],
                        [
                          sym("if"),
                          [sym("=="), sym("nxt"), 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n, 0n]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                        [sym("set!"), sym("wake_peer_t"), 1n]
                      ]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("set!"),
                        sym("act"),
                        [
                          sym("if"),
                          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                          [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, 0n],
                          0n
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("act"), 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n]],
                          [
                            sym("if"),
                            [sym("!="), sym("act"), 0n],
                            [
                              sym("let"),
                              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n]]],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n, sym("nxt")],
                              [sym("call-void"), "rt_acr_runq_dec_locked", sym("w"), 1n],
                              [
                                sym("if"),
                                [sym("=="), sym("nxt"), 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n, 0n]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("pushed_timer"), 0n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n]
                ],
                [sym("set!"), sym("wake_peer_t"), 1n]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("w")],
              [
                sym("if"),
                [sym("!="), sym("wake_peer_t"), 0n],
                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("act"), 0n],
                  [sym("=="), sym("sim"), 0n],
                  [sym("=="), [sym("and"), sym("tk"), 7n], 0n],
                  [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n],
                    0n
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0n],
                    [sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0n, 0n, 0n, 0n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("tk"), 63n], 0n],
                    [sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 0n, 0n, 0n]
                  ]
                ]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pdl_i")], 0n, 0n],
            [
              sym("if"),
              [sym("and"), [sym("=="), sym("act"), 0n], [sym("=="), sym("sim"), 0n]],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n, 0n],
                    [sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0n, 0n, 1n, sym("oa_i")],
                    [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("act"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n, 0n],
                    [sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1n, sym("oa_i"), sym("pdl_i")],
                    [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n]]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("act"), 0n],
              [sym("set!"), sym("act"), [sym("call"), "rt_acr_try_steal", sym("w")]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("act"), 0n],
                [sym("!="), sym("ran"), 0n],
                [sym("=="), sym("sim"), 0n],
                [sym("=="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pdl_i")], 0n], 0n]
              ],
              [
                sym("let"),
                [[sym("sp"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("sp"), 4096n],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n]
                    ],
                    [sym("break")]
                  ],
                  [sym("spin-hint")],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("sp"), 255n], 255n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("act"), [sym("call"), "rt_acr_try_steal", sym("w")]],
                      [sym("if"), [sym("!="), sym("act"), 0n], [sym("break")]]
                    ]
                  ],
                  [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1n]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), sym("act"), 0n],
                    [
                      sym("or"),
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n]
                    ]
                  ],
                  [sym("continue")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("act"), 0n],
              [
                sym("let*"),
                [
                  [sym("wseq_s"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n]],
                  [
                    sym("has_wsh"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("sim"), 0n],
                      [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")],
                      0n
                    ]
                  ],
                  [sym("smode"), sym("i64"), [sym("if"), [sym("!="), sym("has_wsh"), 0n], 2n, 1n]]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("tdp"),
                      sym("ptr"),
                      [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n], 124112n]]
                    ],
                    [sym("td"), sym("i64"), [sym("load"), sym("i64"), sym("tdp"), 0n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("td"), 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), sym("tdp"), 0n, 0n],
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n, sym("td")]
                    ]
                  ]
                ],
                [
                  sym("let-mv"),
                  [[sym("_sf_old"), sym("i64")], [sym("_sf_ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, 0n, sym("smode")],
                  [sym("call-void"), "rt_spin_lock", sym("w")],
                  [
                    sym("let"),
                    [
                      [sym("local_head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n]],
                      [sym("local_next"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n]]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("w")],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("or"), [sym("!="), sym("local_head"), 0n], [sym("!="), sym("local_next"), 0n]],
                        [
                          sym("or"),
                          [sym("=="), sym("sim"), 0n],
                          [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0n],
                            0n
                          ]
                        ]
                      ],
                      [
                        sym("progn"),
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, 0n],
                        [sym("continue")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), sym("smode"), 1n],
                      [sym("=="), sym("sim"), 0n],
                      [sym("!="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, 0n],
                      [sym("continue")]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [
                        sym("lg_p"),
                        sym("i64"),
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n], 124080n]
                      ],
                      [sym("lg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lg_p")], 0n]],
                      [
                        sym("mw"),
                        sym("i64"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [
                              sym("!="),
                              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0n],
                              0n
                            ],
                            [
                              sym(">"),
                              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n],
                              1n
                            ]
                          ],
                          1n,
                          0n
                        ]
                      ],
                      [
                        sym("cand"),
                        sym("i64"),
                        [sym("if"), [sym("and"), [sym("!="), sym("mw"), 0n], [sym("=="), sym("lg"), 0n]], 1n, 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("cand"), 0n],
                      [
                        sym("progn"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n, 1n],
                        [sym("fence")]
                      ]
                    ],
                    [sym("set!"), sym("act"), [sym("call"), "rt_acr_try_steal", sym("w")]],
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("act"), 0n], [sym("=="), sym("sim"), 0n]],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n, 0n],
                        [sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1n, sym("oa_i"), sym("pdl_i")],
                        [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("act"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("!="), sym("cand"), 0n],
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n, -1n]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, 0n]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("seen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 168n]],
                          [sym("pdl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pdl_i")], 0n]],
                          [
                            sym("short"),
                            sym("i64"),
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("!="), [sym("and"), sym("seen"), 1n], 0n],
                                [sym("and"), [sym("!="), sym("mw"), 0n], [sym("=="), sym("cand"), 0n]]
                              ],
                              1n,
                              0n
                            ]
                          ],
                          [
                            sym("watch"),
                            sym("i64"),
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("=="), sym("short"), 0n],
                                [sym("!="), [sym("and"), sym("seen"), 2n], 0n],
                                [sym("!="), sym("cand"), 0n],
                                [
                                  sym("=="),
                                  [
                                    sym("-"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n],
                                    sym("probing")
                                  ],
                                  0n
                                ]
                              ],
                              1n,
                              0n
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym(">"), sym("pdl"), 0n],
                            [sym("or"), [sym("=="), sym("min_dl"), 0n], [sym("<"), sym("pdl"), sym("min_dl")]]
                          ],
                          [sym("set!"), sym("min_dl"), sym("pdl")]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), sym("short"), 0n],
                            [sym("=="), sym("watch"), 0n],
                            [sym("!="), sym("cand"), 0n]
                          ],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym("!="), sym("probing"), 0n],
                              [
                                sym("progn"),
                                [sym("set!"), sym("probing"), 0n],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n, -1n]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), [sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0n],
                              [sym("set!"), sym("watch"), 1n]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("or"), [sym("!="), sym("short"), 0n], [sym("!="), sym("watch"), 0n]],
                          [
                            sym("let"),
                            [
                              [
                                sym("bd"),
                                sym("i64"),
                                [
                                  sym("+"),
                                  [sym("call"), "rt_acr_clock_now", sym("tc")],
                                  [sym("if"), [sym("!="), sym("short"), 0n], 250000n, 2000000n]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("probing"), 0n],
                              [
                                sym("progn"),
                                [sym("set!"), sym("probing"), 1n],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n, 1n]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("cand"), 0n],
                              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n, -1n]
                            ],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("lg_p")],
                              0n,
                              [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("seen"), 1n], 0n],
                                4n,
                                [sym("if"), [sym(">"), sym("lg"), 0n], [sym("-"), sym("lg"), 1n], 0n]
                              ]
                            ],
                            [sym("set!"), sym("cand"), 0n],
                            [
                              sym("if"),
                              [sym("or"), [sym("=="), sym("min_dl"), 0n], [sym("<"), sym("bd"), sym("min_dl")]],
                              [sym("set!"), sym("min_dl"), sym("bd")]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), sym("sim"), 0n],
                            [sym("=="), [sym("and"), sym("seen"), 1n], 0n],
                            [sym("=="), sym("lg"), 0n]
                          ],
                          [sym("call-void"), "rt_acr_slab_reclaim_idle", sym("w"), sym("wseq_s"), sym("min_dl")]
                        ],
                        [sym("set!"), sym("ran"), 0n],
                        [
                          sym("if"),
                          [sym("=="), sym("smode"), 2n],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n, 0n],
                            [sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 1n, sym("min_dl"), 1n, sym("oa_i")],
                            [
                              sym("if"),
                              [sym("!="), sym("cand"), 0n],
                              [
                                sym("progn"),
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n, -1n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("lg_p")], 0n, 4n]
                              ]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, 0n],
                            [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0n]],
                            [sym("if"), [sym("=="), sym("act"), 0n], [sym("continue")]]
                          ],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym(">"), sym("min_dl"), 0n],
                              [
                                sym("let*"),
                                [
                                  [sym("sec"), sym("i64"), [sym("udiv"), sym("min_dl"), 1000000000n]],
                                  [sym("nsec"), sym("i64"), [sym("-"), sym("min_dl"), [sym("*"), sym("sec"), 1000000000n]]],
                                  [sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                                ],
                                [sym("store"), sym("i64"), sym("tsp"), 0n, sym("sec")],
                                [sym("store"), sym("i64"), sym("tsp"), 8n, sym("nsec")],
                                [
                                  sym("sys-void"),
                                  sym("futex"),
                                  [sym("+"), sym("w"), 32n],
                                  137n,
                                  sym("wseq_s"),
                                  sym("ts_i"),
                                  0n,
                                  -1n
                                ]
                              ],
                              [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32n], 128n, sym("wseq_s"), 0n, 0n, 0n]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("cand"), 0n],
                              [
                                sym("progn"),
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n, -1n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("lg_p")], 0n, 4n]
                              ]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, 0n],
                            [sym("continue")]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("ran"), 1n],
            [
              sym("if"),
              [sym("!="), sym("probing"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("probing"), 0n],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [
                      sym("=="),
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n, -1n],
                      1n
                    ],
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n],
                      0n
                    ],
                    [sym("!="), [sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0n]
                  ],
                  [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]
                ]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n], 0n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n]
              ],
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_acr_stk_attach", sym("act")], 0n],
                [sym("progn"), [sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1n], [sym("continue")]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n], 0n],
              [
                sym("let*"),
                [
                  [sym("started"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n]],
                  [
                    sym("ntc"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("started"), 0n],
                      [sym("call"), "rt_acr_tc_fresh"],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_tc_oom"]], 0n],
                          0n
                        ],
                        [sym("call"), "rt_acr_tc_alloc"],
                        0n
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("ntc"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("set!"),
                      sym("ntc"),
                      [
                        sym("load"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]],
                        124104n
                      ]
                    ],
                    [sym("call-void"), "rt_acr_clear_tc", sym("ntc")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntc")], 0n, sym("ntc")],
                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("ntc")], 65480n, [null]],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n, 2n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("started"), 0n],
                  [
                    sym("call-void"),
                    "rt_acr_tc_snapshot",
                    sym("ntc"),
                    [
                      sym("+"),
                      [
                        sym("+"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]
                      ],
                      2560n
                    ],
                    1n
                  ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n, sym("ntc")]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n], 0n]
              ],
              [
                sym("let-mv"),
                [
                  [sym("fstk"), sym("i64")],
                  [sym("_ftc"), sym("i64")],
                  [sym("_fns"), sym("i64")],
                  [sym("_frb"), sym("i64")]
                ],
                [sym("call"), "rt_acr_alloc_actor_region"],
                [
                  sym("if"),
                  [sym("=="), sym("fstk"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_acr_slot_oom", sym("w"), sym("act")], [sym("continue")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, sym("fstk")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n],
              [
                sym("let*"),
                [
                  [
                    sym("lns"),
                    sym("i64"),
                    [
                      sym("+"),
                      [
                        sym("+"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]
                      ],
                      3456n
                    ]
                  ],
                  [
                    sym("srsp"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_acr_init_tc",
                      sym("act"),
                      sym("w"),
                      sym("lns"),
                      [
                        sym("+"),
                        sym("lns"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
                      ]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n, sym("srsp")]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("atc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]],
                [
                  sym("budget"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]], 0n]
                ],
                [
                  sym("slice"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n], 0n],
                    sym("budget"),
                    [sym("+"), 1n, [sym("urem"), [sym("call"), "rt_acr_sim_rand"], sym("budget")]]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122880n]], 0n, sym("slice")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122896n]], 0n, sym("w")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122912n]], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122928n]], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n, sym("act")],
              [
                sym("call-void"),
                "rt_acr_ctx_switch",
                [sym("+"), sym("w"), 40n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n],
                sym("atc")
              ],
              [
                sym("let"),
                [[sym("hprev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n]]],
                [
                  sym("if"),
                  [sym("!="), sym("hprev"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n, 0n],
                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("hprev"), 64n]]
                  ]
                ]
              ],
              [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n]],
              [sym("set!"), sym("atc"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]],
              [
                sym("let"),
                [
                  [
                    sym("yk"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122928n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("yk"), 1n],
                  [
                    sym("let"),
                    [[sym("wake_p"), sym("i64"), 0n]],
                    [sym("call-void"), "rt_spin_lock", sym("w")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                    [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                      ],
                      [sym("set!"), sym("wake_p"), 1n]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("w")],
                    [
                      sym("if"),
                      [sym("!="), sym("wake_p"), 0n],
                      [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("yk"), 2n], [sym("=="), sym("yk"), 6n]],
                    [
                      sym("let*"),
                      [
                        [
                          sym("park_dl"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122936n]], 0n]
                        ],
                        [sym("stk_c"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n]],
                        [sym("ssz_c"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
                        [
                          sym("detach"),
                          sym("i64"),
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), sym("yk"), 6n],
                              [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n],
                                0n
                              ],
                              [sym("!="), sym("stk_c"), 0n]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [
                                  sym(">"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n],
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n]
                                ],
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 0n],
                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
                                [sym("!="), [sym("call"), "rt_acr_tc_clean", sym("atc")], 0n]
                              ],
                              1n,
                              0n
                            ],
                            0n
                          ]
                        ],
                        [
                          sym("b"),
                          sym("i64"),
                          [
                            sym("+"),
                            [sym("+"), sym("stk_c"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
                            2560n
                          ]
                        ],
                        [sym("blk_c"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n]],
                        [sym("sdet"), sym("i64"), 0n]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("detach"), 0n],
                        [
                          sym("let"),
                          [
                            [
                              sym("sc_act"),
                              sym("i64"),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944n]], 0n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("sc_act"), 0n],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952n]], 0n, 0n],
                              [sym("call-void"), "rt_acr_desc_release", sym("sc_act")]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("detach"), 0n], [sym("!="), sym("blk_c"), 0n]],
                        [sym("set!"), sym("sdet"), [sym("call"), "rt_acr_stk_detach", sym("act"), sym("atc"), sym("blk_c")]]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("detach"), 0n], [sym("=="), sym("sdet"), 0n]],
                        [sym("call-void"), "rt_acr_tc_snapshot", sym("atc"), sym("b"), 0n]
                      ],
                      [
                        sym("let"),
                        [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]], [sym("wake_p"), sym("i64"), 0n]],
                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                        [
                          sym("if"),
                          [sym("!="), sym("detach"), 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n, 0n]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("sdet"), 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, 0n]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("w")],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 0n],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
                          ],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                            [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                            [
                              sym("if"),
                              [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                              ],
                              [sym("set!"), sym("wake_p"), 1n]
                            ]
                          ],
                          [
                            sym("progn"),
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("act")],
                              120n,
                              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n], 1n]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 4n],
                            [
                              sym("if"),
                              [sym("=="), [sym("call"), "rt_acr_park_timer_locked", sym("w"), sym("act"), sym("park_dl")], 0n],
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]
                              ]
                            ]
                          ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("w")],
                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        [sym("if"), [sym("!="), sym("detach"), 0n], [sym("call-void"), "rt_acr_tc_put", sym("atc")]],
                        [
                          sym("if"),
                          [sym("!="), sym("sdet"), 0n],
                          [
                            sym("let"),
                            [[sym("cn"), sym("i64"), [sym("+"), sym("b"), 896n]]],
                            [
                              sym("call-void"),
                              "rt_acr_free_actor_region",
                              sym("stk_c"),
                              0n,
                              sym("cn"),
                              [
                                sym("+"),
                                sym("cn"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
                              ],
                              sym("ssz_c")
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("wake_p"), 0n],
                          [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("or"), [sym("=="), sym("yk"), 3n], [sym("=="), sym("yk"), 4n]],
                      [
                        sym("call-void"),
                        "rt_acr_reap_actor",
                        sym("w"),
                        sym("act"),
                        [sym("if"), [sym("=="), sym("yk"), 3n], 0n, 1n]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("yk"), 5n],
                        [
                          sym("let"),
                          [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]], [sym("wake_p"), sym("i64"), 0n]],
                          [sym("call-void"), "rt_spin_lock", sym("mlk")],
                          [sym("call-void"), "rt_spin_lock", sym("w")],
                          [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
                          [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n], 0n],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                              [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                              [
                                sym("if"),
                                [
                                  sym("!="),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n],
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                                ],
                                [sym("set!"), sym("wake_p"), 1n]
                              ]
                            ],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 5n],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("act")],
                                120n,
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n], 1n]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n]
                            ]
                          ],
                          [sym("call-void"), "rt_spin_unlock", sym("w")],
                          [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                          [
                            sym("if"),
                            [sym("!="), sym("wake_p"), 0n],
                            [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                          ]
                        ],
                        [sym("sys-void"), sym("exit_group"), 125n]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sim_release",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [
            sym("sw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("sw"), 0n], [sym("ret")]],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0n],
            0n
          ],
          [
            sym("progn"),
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0n, 1n],
            [sym("fence")]
          ]
        ],
        [
          sym("let"),
          [[sym("wk"), sym("i64"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("sw")]]],
          [
            sym("if"),
            [sym("!="), sym("wk"), 0n],
            [sym("call-void"), "rt_acr_signal_worker", sym("sw"), sym("wk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_park_wait_io",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("while"),
        [sym("=="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 0n], 0n],
        [
          sym("if"),
          [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_sim_release"],
            [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 216n], 128n, 0n, 0n, 0n, 0n]
          ],
          [
            sym("let*"),
            [
              [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
              [
                sym("w"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n]
              ],
              [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40n]],
              [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928n]], 0n, 5n],
            [
              sym("call-void"),
              "rt_acr_ctx_switch",
              [sym("+"), sym("act"), 24n],
              sym("sched_rsp"),
              sym("sched_tc")
            ],
            [sym("call-void"), "rt_acr_finish_handoff"]
          ]
        ]
      ],
      [
        sym("if"),
        [
          sym("and"),
          [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n], 0n],
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122880n]],
          0n,
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_wake_from_io",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]]],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 1n],
        [
          sym("let"),
          [[sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]]],
          [
            sym("if"),
            [sym("<"), sym("widx"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_spin_unlock", sym("mlk")],
              [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 216n], 129n, 1n, 0n, 0n, 0n],
              [sym("ret")]
            ],
            [
              sym("let"),
              [
                [
                  sym("warr"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
                ],
                [sym("w"), sym("i64"), 0n],
                [sym("need_wake"), sym("i64"), 0n],
                [sym("wake_peer"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
                [sym("call-void"), "rt_spin_lock", sym("w")],
                [
                  sym("let"),
                  [[sym("widx2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("widx2"), sym("widx")],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 5n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                          [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                          [sym("set!"), sym("wake_peer"), 1n],
                          [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("!="), sym("need_wake"), 0n],
                              [
                                sym("=="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                              ]
                            ],
                            [sym("set!"), sym("wake_peer"), 0n]
                          ]
                        ]
                      ],
                      [sym("call-void"), "rt_spin_unlock", sym("w")],
                      [sym("break")]
                    ],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_spin_unlock", sym("w")],
                      [sym("set!"), sym("widx"), sym("widx2")],
                      [sym("if"), [sym("<"), sym("widx"), 0n], [sym("break")]]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("mlk")],
              [
                sym("if"),
                [sym("!="), sym("need_wake"), 0n],
                [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
              ],
              [
                sym("if"),
                [sym("!="), sym("wake_peer"), 0n],
                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_probe_fsgsbase",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("!="), [sym("arch-id")], 0n], [sym("ret"), 0n]],
      [
        sym("let"),
        [
          [
            sym("afd"),
            sym("i64"),
            [sym("sys"), sym("openat"), -100n, [sym("val->i64"), [sym("data"), "acr_d_auxv_path"]], 524288n, 0n]
          ]
        ],
        [sym("if"), [sym("<"), sym("afd"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("abuf"), sym("ptr"), [sym("alloca"), 1024n]],
            [sym("rem"), sym("i64"), 0n],
            [sym("use_fsgs"), sym("i64"), 0n],
            [sym("done_aux"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("=="), sym("done_aux"), 0n],
            [
              sym("let"),
              [
                [
                  sym("nr"),
                  sym("i64"),
                  [
                    sym("sys"),
                    sym("read"),
                    sym("afd"),
                    [sym("+"), [sym("ptr->i64"), sym("abuf")], sym("rem")],
                    [sym("-"), 1024n, sym("rem")]
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("nr"), -4n], [sym("continue")]],
              [sym("if"), [sym("<="), sym("nr"), 0n], [sym("break")]],
              [
                sym("let"),
                [[sym("tot"), sym("i64"), [sym("+"), sym("rem"), sym("nr")]], [sym("off"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("off"), 16n], sym("tot")],
                  [
                    sym("let"),
                    [
                      [sym("at"), sym("i64"), [sym("load"), sym("i64"), sym("abuf"), sym("off")]],
                      [sym("av"), sym("i64"), [sym("load"), sym("i64"), sym("abuf"), [sym("+"), sym("off"), 8n]]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("at"), 0n],
                      [sym("progn"), [sym("set!"), sym("done_aux"), 1n], [sym("break")]]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("at"), 26n], [sym("!="), [sym("and"), sym("av"), 2n], 0n]],
                      [
                        sym("progn"),
                        [sym("set!"), sym("use_fsgs"), 1n],
                        [sym("set!"), sym("done_aux"), 1n],
                        [sym("break")]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), 16n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("done_aux"), 0n],
                  [
                    sym("let"),
                    [[sym("new_rem"), sym("i64"), [sym("-"), sym("tot"), sym("off")]]],
                    [
                      sym("if"),
                      [sym(">"), sym("off"), 0n],
                      [
                        sym("let"),
                        [[sym("j"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("j"), sym("new_rem")],
                          [
                            sym("store"),
                            sym("i8"),
                            sym("abuf"),
                            sym("j"),
                            [sym("load"), sym("i8"), sym("abuf"), [sym("+"), sym("off"), sym("j")]]
                          ],
                          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("rem"), sym("new_rem")]
                  ]
                ]
              ]
            ]
          ],
          [sym("sys-void"), sym("close"), sym("afd")],
          [sym("ret"), sym("use_fsgs")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_probe_pagesz",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("apple"), [sym("ret"), 16384n]],
        [
          sym("portable"),
          [sym("if"), [sym("=="), [sym("arch-id")], 0n], [sym("ret"), 4096n]],
          [
            sym("let"),
            [
              [
                sym("afd"),
                sym("i64"),
                [sym("sys"), sym("openat"), -100n, [sym("val->i64"), [sym("data"), "acr_d_auxv_path"]], 524288n, 0n]
              ]
            ],
            [sym("if"), [sym("<"), sym("afd"), 0n], [sym("ret"), 65536n]],
            [
              sym("let"),
              [
                [sym("abuf"), sym("ptr"), [sym("alloca"), 1024n]],
                [sym("tot"), sym("i64"), 0n],
                [sym("pg"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("tot"), 1024n],
                [
                  sym("let"),
                  [
                    [
                      sym("nr"),
                      sym("i64"),
                      [
                        sym("sys"),
                        sym("read"),
                        sym("afd"),
                        [sym("+"), [sym("ptr->i64"), sym("abuf")], sym("tot")],
                        [sym("-"), 1024n, sym("tot")]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("nr"), -4n], [sym("continue")]],
                  [sym("if"), [sym("<="), sym("nr"), 0n], [sym("break")]],
                  [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("nr")]]
                ]
              ],
              [sym("sys-void"), sym("close"), sym("afd")],
              [
                sym("let"),
                [[sym("off"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("off"), 16n], sym("tot")],
                  [
                    sym("let"),
                    [[sym("at"), sym("i64"), [sym("load"), sym("i64"), sym("abuf"), sym("off")]]],
                    [sym("if"), [sym("=="), sym("at"), 0n], [sym("break")]],
                    [
                      sym("if"),
                      [sym("=="), sym("at"), 6n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("pg"), [sym("load"), sym("i64"), sym("abuf"), [sym("+"), sym("off"), 8n]]],
                        [sym("break")]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), 16n]]
                ]
              ],
              [sym("if"), [sym("=="), sym("pg"), 0n], [sym("ret"), 65536n]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("pg"), 4096n],
                  [sym("=="), sym("pg"), 16384n],
                  [sym("=="), sym("pg"), 65536n]
                ],
                [sym("ret"), sym("pg")]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ensure_sched",
      null,
      sym("->"),
      null,
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [sym("call-void"), "rt_w2p_enter_multicore"],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_err"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_down"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_normal"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_error"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_noproc"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_exit"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_kill"]],
      [sym("call"), "rt_acr_tbl_ensure"],
      [sym("call"), "rt_acr_ensure_main"],
      [
        sym("let"),
        [[sym("slk"), sym("i64"), [sym("sym-addr"), "acr_sched_lock"]]],
        [sym("call-void"), "rt_spin_lock", sym("slk")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0n],
            0n
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("slk")], [sym("ret")]]
        ],
        [
          sym("let"),
          [[sym("tfd"), sym("i64"), [sym("sys"), sym("fcntl"), 0n, 1030n, 512n]]],
          [sym("if"), [sym(">="), sym("tfd"), 0n], [sym("sys-void"), sym("close"), sym("tfd")]]
        ],
        [
          sym("let*"),
          [
            [sym("ncpu"), sym("i64"), [sym("call"), "rt_w2p_count_online_cpus"]],
            [
              sym("def_w"),
              sym("i64"),
              [
                sym("if"),
                [sym("<="), sym("ncpu"), 0n],
                1n,
                [sym("if"), [sym(">"), sym("ncpu"), 4n], 4n, sym("ncpu")]
              ]
            ],
            [sym("sim_seed"), sym("i64"), [sym("call"), "rt_acr_parse_sim_seed"]],
            [
              sym("nw_env"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_workers"]],
                18n,
                sym("def_w"),
                1n,
                64n
              ]
            ],
            [sym("nw"), sym("i64"), [sym("if"), [sym("!="), sym("sim_seed"), 0n], 1n, sym("nw_env")]],
            [
              sym("budget"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_budget"]],
                17n,
                2000n,
                1n,
                100000000n
              ]
            ],
            [
              sym("stk_kb"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_stack_kb"]],
                19n,
                256n,
                64n,
                2048n
              ]
            ],
            [
              sym("mframe"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_frame"]], 0n]
            ],
            [
              sym("guard_bytes"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("arch-id")], 1n],
                [sym("+"), 278528n, [sym("and"), [sym("+"), sym("mframe"), 16383n], -16384n]],
                [sym("+"), 266240n, [sym("and"), [sym("+"), sym("mframe"), 4095n], -4096n]]
              ]
            ],
            [
              sym("stk_bytes"),
              sym("i64"),
              [
                sym("+"),
                [
                  sym("if"),
                  [sym("=="), [sym("arch-id")], 1n],
                  [sym("and"), [sym("+"), [sym("*"), sym("stk_kb"), 1024n], 16383n], -16384n],
                  [sym("and"), [sym("+"), [sym("*"), sym("stk_kb"), 1024n], 4095n], -4096n]
                ],
                sym("guard_bytes")
              ]
            ],
            [
              sym("max_live"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_max_live"]],
                19n,
                100000n,
                1n,
                1000000n
              ]
            ],
            [
              sym("max_mbox"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_max_mbox"]],
                19n,
                1000000n,
                1n,
                100000000n
              ]
            ],
            [
              sym("pool_cap"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_pool_cap"]],
                19n,
                256n,
                0n,
                256n
              ]
            ],
            [
              sym("steal_env"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_work_steal"]],
                21n,
                1n,
                0n,
                1n
              ]
            ],
            [sym("steal_en"), sym("i64"), [sym("if"), [sym("!="), sym("sim_seed"), 0n], 0n, sym("steal_env")]],
            [
              sym("guard_pg"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_guard_pages"]],
                22n,
                0n,
                0n,
                1n
              ]
            ],
            [
              sym("slab_en"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("guard_pg"), 0n],
                0n,
                [
                  sym("call"),
                  "rt_acr_parse_env_u64",
                  [sym("val->i64"), [sym("data"), "acr_d_env_slab"]],
                  15n,
                  1n,
                  0n,
                  1n
                ]
              ]
            ],
            [
              sym("nur_kb"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_nursery_kb"]],
                21n,
                16n,
                16n,
                256n
              ]
            ],
            [
              sym("nur_bytes"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("arch-id")], 1n],
                [sym("and"), [sym("+"), [sym("*"), sym("nur_kb"), 1024n], 16383n], -16384n],
                [sym("and"), [sym("+"), [sym("*"), sym("nur_kb"), 1024n], 4095n], -4096n]
              ]
            ],
            [
              sym("tc_cache"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_tc_cache"]],
                19n,
                1024n,
                0n,
                1000000n
              ]
            ],
            [
              sym("fsgs_env"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_fsgsbase"]],
                19n,
                1n,
                0n,
                1n
              ]
            ],
            [
              sym("use_fsgs"),
              sym("i64"),
              [sym("if"), [sym("!="), sym("fsgs_env"), 0n], [sym("call"), "rt_acr_probe_fsgsbase"], 0n]
            ],
            [sym("tc_pgsz"), sym("i64"), [sym("call"), "rt_acr_probe_pagesz"]]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_use_fsgsbase"]],
            0n,
            sym("use_fsgs")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]],
            0n,
            sym("tc_pgsz")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]],
            0n,
            sym("sim_seed")
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_rng"]], 0n, sym("sim_seed")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0n, 0n],
          [
            sym("if"),
            [sym("!="), sym("sim_seed"), 0n],
            [
              sym("let"),
              [
                [
                  sym("fail_reattach"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_acr_parse_env_u64",
                    [sym("val->i64"), [sym("data"), "acr_d_env_sim_tc_oom"]],
                    21n,
                    0n,
                    0n,
                    1n
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_tc_oom"]],
                0n,
                sym("fail_reattach")
              ]
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]],
            0n,
            sym("slab_en")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]],
            0n,
            sym("nur_bytes")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]],
            0n,
            sym("tc_cache")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]],
            0n,
            sym("pool_cap")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]],
            0n,
            sym("steal_en")
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n, sym("nw")],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]],
            0n,
            sym("budget")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]],
            0n,
            sym("stk_bytes")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_guard_bytes"]],
            0n,
            sym("guard_bytes")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_max_live"]],
            0n,
            sym("max_live")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_max_mbox"]],
            0n,
            sym("max_mbox")
          ],
          [
            sym("let*"),
            [
              [sym("wbytes"), sym("i64"), [sym("and"), [sym("+"), [sym("*"), sym("nw"), 192n], 4095n], -4096n]],
              [sym("warr"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("wbytes"), 3n, 34n, -1n, 0n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("warr"), 0n], [sym("u>"), sym("warr"), -4096n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("slk")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                [sym("ret")]
              ]
            ],
            [
              sym("store-rel"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]],
              0n,
              sym("warr")
            ],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nw")],
                [
                  sym("impl"),
                  [
                    sym("apple"),
                    [
                      sym("let"),
                      [
                        [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("i"), 192n]]],
                        [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                        [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("tc"), 0n],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_spin_unlock", sym("slk")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                          [sym("ret")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("slab_en"), 0n],
                        [
                          sym("let"),
                          [[sym("etc"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 131072n, 3n, 34n, -1n, 0n]]],
                          [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("etc"), 0n], [sym("u>"), sym("etc"), -4096n]],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("call-void"), "rt_spin_unlock", sym("slk")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                              [sym("ret")]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104n, sym("etc")]
                        ]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n, sym("i")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n, sym("sim_seed")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("tc")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]], 0n, 1125899906842624n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n, sym("w")],
                      [
                        sym("if"),
                        [
                          sym("<"),
                          [
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            [sym("sym-addr"), "rt_acr_worker_entry"],
                            sym("w"),
                            sym("tc"),
                            sym("tid_out")
                          ],
                          0n
                        ],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("!="), sym("slab_en"), 0n],
                            [
                              sym("sys-void"),
                              sym("munmap"),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104n],
                              131072n
                            ]
                          ],
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("call-void"), "rt_spin_unlock", sym("slk")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                          [sym("ret")]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("android"),
                    [
                      sym("let"),
                      [
                        [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("i"), 192n]]],
                        [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                        [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("tc"), 0n],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_spin_unlock", sym("slk")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                          [sym("ret")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("slab_en"), 0n],
                        [
                          sym("let"),
                          [[sym("etc"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 131072n, 3n, 34n, -1n, 0n]]],
                          [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("etc"), 0n], [sym("u>"), sym("etc"), -4096n]],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("call-void"), "rt_spin_unlock", sym("slk")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                              [sym("ret")]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104n, sym("etc")]
                        ]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n, sym("i")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n, sym("sim_seed")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("tc")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]], 0n, 1125899906842624n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n, sym("w")],
                      [
                        sym("if"),
                        [
                          sym("<"),
                          [
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            [sym("sym-addr"), "rt_acr_worker_entry"],
                            sym("w"),
                            sym("tc"),
                            sym("tid_out")
                          ],
                          0n
                        ],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("!="), sym("slab_en"), 0n],
                            [
                              sym("sys-void"),
                              sym("munmap"),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104n],
                              131072n
                            ]
                          ],
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("call-void"), "rt_spin_unlock", sym("slk")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                          [sym("ret")]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("let*"),
                      [
                        [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("i"), 192n]]],
                        [sym("map_sz"), sym("i64"), [sym("if"), [sym("=="), sym("slab_en"), 0n], 2097152n, 2228224n]],
                        [sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("map_sz"), 3n, 34n, -1n, 0n]]
                      ],
                      [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_spin_unlock", sym("slk")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                          [sym("ret")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096n, 0n], 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                          [sym("call-void"), "rt_spin_unlock", sym("slk")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                          [sym("ret")]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("tc"),
                            sym("i64"),
                            [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 131072n], 0n, 0n, 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("tc"), 0n],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                            [sym("call-void"), "rt_spin_unlock", sym("slk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                            [sym("ret")]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("slab_en"), 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104n, [sym("+"), sym("stk"), 2097152n]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n, sym("i")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n, sym("sim_seed")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("tc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]], 0n, 1125899906842624n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n, sym("w")],
                        [
                          sym("let"),
                          [
                            [
                              sym("tid"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_clone_thread",
                                [sym("sym-addr"), "rt_acr_worker_entry"],
                                sym("w"),
                                [sym("+"), sym("stk"), 2097136n],
                                sym("tc")
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("<"), sym("tid"), 0n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                              [sym("call-void"), "rt_spin_unlock", sym("slk")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                              [sym("ret")]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [
              sym("let"),
              [[sym("j"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("j"), sym("nw")],
                [
                  sym("let"),
                  [[sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("j"), 192n]]]],
                  [
                    sym("while"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 64n], 0n],
                    [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 64n], 128n, 0n, 0n, 0n, 0n]
                  ]
                ],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
              ]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0n, 1n],
            [sym("call-void"), "rt_spin_unlock", sym("slk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reclaim_heap_keep_rb",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_w2p_pool_reset_scratch"],
      [sym("tc-store"), sym("is-major"), 0n],
      [
        sym("if"),
        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n], 0n],
        [
          sym("let"),
          [
            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
            [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
            [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
            [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
            [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
            [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
          ],
          [sym("tc-store"), sym("old-start"), 0n],
          [sym("tc-store"), sym("old-end"), 0n],
          [sym("tc-store"), sym("old-bump"), 0n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("alt_s"), 0n],
              [sym("!="), sym("alt_s"), sym("os")],
              [sym("!="), sym("alt_s"), sym("ns")],
              [sym("u>"), sym("alt_e"), sym("alt_s")]
            ],
            [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
          ],
          [sym("tc-store"), sym("old-alt-start"), 0n],
          [sym("tc-store"), sym("old-alt-end"), 0n],
          [sym("tc-store"), sym("remset-count"), 0n],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("rb"), 0n], [sym("!="), sym("rc"), 512n]],
            [
              sym("progn"),
              [
                sym("if"),
                [sym(">"), sym("rc"), 0n],
                [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3n]]
              ],
              [sym("tc-store"), sym("remset-buf"), 0n],
              [sym("tc-store"), sym("remset-cap"), 0n]
            ]
          ],
          [
            sym("tc-store"),
            sym("semi-size"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_actor_catch",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("sv"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122920n]], 0n]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 122904n]],
          0n,
          [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904n]], 0n], 1n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63392n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n, 0n],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n], 0n],
          [sym("progn"), [sym("sys-void"), sym("exit_group"), 125n], [sym("ret")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sv"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_err_pfx"]],
            [sym("call-void"), "rt_write_cstr", 2n, sym("msg")],
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_nl"]],
            [sym("sys-void"), sym("exit_group"), 1n],
            [sym("ret")]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 344n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 352n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 8n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 360n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 16n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 376n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 24n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 384n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 32n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 392n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 40n]
        ],
        [sym("call-void"), "rt_sb_unlock_locks", sym("msg")],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [
                sym("node"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
              ]
            ],
            [sym("if"), [sym("=="), sym("node"), 0n], [sym("break")]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
            ],
            [sym("sys-void"), sym("munmap"), sym("node"), 33554432n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n, 0n],
        [
          sym("let"),
          [[sym("sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]]],
          [
            sym("if"),
            [sym("!="), sym("sblim"), 0n],
            [
              sym("progn"),
              [sym("tc-store"), sym("sb-stack-limit"), 0n],
              [sym("sys-void"), sym("munmap"), [sym("-"), sym("sblim"), 131072n], 16777216n]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_reclaim_heap_keep_rb", sym("tc")],
        [sym("hp-set"), [sym("tc-load"), sym("nursery-start")]],
        [sym("hl-set"), [sym("tc-load"), sym("nursery-end")]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904n]], 0n, 0n],
        [sym("call-void"), "rt_acr_actor_finish", 1n],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_apply_list_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122888n]], 0n]
          ],
          [sym("sv"), sym("ptr"), [sym("alloca"), 48n]],
          [sym("sw0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n]],
          [sym("sw1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n, 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n, 0n],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 344n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          8n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 352n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          16n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 360n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          24n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 376n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          32n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 384n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          40n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 392n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc0"), 122920n]],
          0n,
          [sym("ptr->i64"), sym("sv")]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
          [
            sym("let"),
            [[sym("kmsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n]]],
            [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 104n, [null]],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n, 0n],
            [sym("call-void"), "rt_acr_sarg_free", sym("kmsg")],
            [sym("call-void"), "rt_acr_actor_finish", 1n]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc0"), 63392n]],
          0n,
          [sym("sym-addr"), "rt_acr_actor_catch"]
        ],
        [sym("tc-store"), sym("sandbox"), 0n],
        [
          sym("let*"),
          [
            [sym("fn"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("act")], 104n]],
            [sym("amsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n]]
          ],
          [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 104n, [null]],
          [
            sym("let"),
            [[sym("args"), sym("val"), [null]]],
            [
              sym("if"),
              [sym("!="), sym("amsg"), 0n],
              [
                sym("if"),
                [sym("u<="), sym("amsg"), 15n],
                [
                  sym("let"),
                  [
                    [sym("w0"), sym("i64"), sym("sw0")],
                    [sym("w1"), sym("i64"), sym("sw1")],
                    [sym("argc"), sym("i64"), [sym("and"), sym("amsg"), 3n]],
                    [sym("v0"), sym("val"), [null]]
                  ],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n, 0n],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("amsg"), 4n], 0n],
                    [
                      sym("let"),
                      [[sym("p0"), sym("i64"), [sym("call"), "rt_alloc", 16n]]],
                      [
                        sym("if"),
                        [sym("=="), sym("p0"), 0n],
                        [sym("call-void"), "rt_gc_oom"],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p0")], 0n, 4168n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p0")], 8n, sym("w0")],
                          [sym("set!"), sym("v0"), [sym("i64->val"), [sym("or"), sym("p0"), 5n]]]
                        ]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("v0"),
                      [sym("if"), [sym("=="), sym("w0"), 6n], [sym("true")], [sym("i64->val"), sym("w0")]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("argc"), 1n],
                    [sym("set!"), sym("args"), [sym("call"), "rt_b_cons", sym("v0"), [null]]],
                    [
                      sym("let"),
                      [[sym("v1"), sym("val"), [null]]],
                      [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("amsg"), 8n], 0n],
                        [
                          sym("let"),
                          [[sym("p1"), sym("i64"), [sym("call"), "rt_alloc", 16n]]],
                          [
                            sym("if"),
                            [sym("=="), sym("p1"), 0n],
                            [sym("call-void"), "rt_gc_oom"],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p1")], 0n, 4168n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p1")], 8n, sym("w1")],
                              [sym("set!"), sym("v1"), [sym("i64->val"), [sym("or"), sym("p1"), 5n]]]
                            ]
                          ]
                        ],
                        [
                          sym("set!"),
                          sym("v1"),
                          [sym("if"), [sym("=="), sym("w1"), 6n], [sym("true")], [sym("i64->val"), sym("w1")]]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", sym("v1"), [null]]]],
                        [sym("set!"), sym("args"), [sym("call"), "rt_b_cons", sym("v0"), sym("tail1")]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let-mv"),
                  [[sym("dec"), sym("val")], [sym("ok"), sym("i64")]],
                  [sym("call"), "rt_wire_decode", sym("amsg")],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n, 0n],
                  [sym("call-void"), "rt_acr_sarg_free", sym("amsg")],
                  [sym("if"), [sym("!="), sym("ok"), 0n], [sym("set!"), sym("args"), sym("dec")]]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("_ign"), sym("val"), [sym("call-rt"), "rt_apply_list", sym("fn"), sym("args")]]],
              [sym("ret"), [null]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_actor_entry",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_acr_finish_handoff"],
      [
        sym("let"),
        [[sym("_res"), sym("val"), [sym("call"), "rt_acr_apply_list_entry"]]],
        [sym("call-void"), "rt_acr_actor_finish", 0n],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_actor_finish",
      [[sym("err_in"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let*"),
        [
          [sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122888n]], 0n]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("is_err"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("err_in"), 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
                ],
                0n,
                1n
              ]
            ],
            [sym("pbatch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("pbatch"), 0n],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n, 0n],
              [sym("call-void"), "rt_w2p_msg_free", sym("pbatch")]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 63392n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122920n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122904n]], 0n, 1n],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let"),
              [
                [
                  sym("node"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 400n]], 0n]
                ]
              ],
              [sym("if"), [sym("=="), sym("node"), 0n], [sym("break")]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("tc1"), 400n]],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
              ],
              [sym("sys-void"), sym("munmap"), sym("node"), 33554432n]
            ]
          ],
          [
            sym("let"),
            [[sym("sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]]],
            [
              sym("if"),
              [sym("!="), sym("sblim"), 0n],
              [
                sym("progn"),
                [sym("tc-store"), sym("sb-stack-limit"), 0n],
                [sym("sys-void"), sym("munmap"), [sym("-"), sym("sblim"), 131072n], 16777216n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69648n]], 0n], 0n],
            [sym("call-void"), "rt_w2p_sbin_release_all", 1n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69704n]], 0n], 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69704n]], 0n, 0n]
              ],
              [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69712n]], 0n], 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69712n]], 0n, 0n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69720n]], 0n], 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc1"), 0n],
              [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")],
              [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc1")]
            ]
          ],
          [
            sym("let"),
            [
              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
              [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
              [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
              [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
              [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
              [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
              [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
              [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]]
            ],
            [sym("hp-set"), 0n],
            [sym("hl-set"), 0n],
            [sym("tc-store"), sym("nursery-start"), 0n],
            [sym("tc-store"), sym("nursery-end"), 0n],
            [sym("tc-store"), sym("nursery-size"), 0n],
            [sym("tc-store"), sym("old-start"), 0n],
            [sym("tc-store"), sym("old-end"), 0n],
            [sym("tc-store"), sym("old-bump"), 0n],
            [sym("tc-store"), sym("old-alt-start"), 0n],
            [sym("tc-store"), sym("old-alt-end"), 0n],
            [sym("tc-store"), sym("remset-buf"), 0n],
            [sym("tc-store"), sym("remset-count"), 0n],
            [sym("tc-store"), sym("remset-cap"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("base_nsz"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
                ],
                [sym("stk1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n]],
                [sym("ssz1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
                [
                  sym("slab1"),
                  sym("i64"),
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("stk1"), 0n],
                      [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n],
                        0n
                      ]
                    ],
                    1n,
                    0n
                  ]
                ],
                [
                  sym("cns"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("!="), sym("slab1"), 0n],
                    [sym("+"), [sym("+"), sym("stk1"), sym("ssz1")], 3456n],
                    [sym("+"), sym("tc1"), 123008n]
                  ]
                ],
                [sym("keep_ns"), sym("i64"), [sym("if"), [sym("=="), sym("ns"), sym("cns")], 1n, 0n]],
                [
                  sym("keep_rb"),
                  sym("i64"),
                  [sym("if"), [sym("=="), sym("rb"), [sym("+"), sym("cns"), sym("base_nsz")]], 1n, 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("keep_ns"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122968n]], 0n, sym("ns")],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122968n]], 0n, 0n],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0n], [sym(">"), sym("nsz"), 0n]],
                    [sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("keep_rb"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122976n]], 0n, sym("rb")],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122976n]], 0n, 0n],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("rb"), 0n], [sym(">"), sym("rc"), 0n]],
                    [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3n]]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
              [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("alt_s"), 0n],
                [sym("!="), sym("alt_s"), sym("os")],
                [sym("!="), sym("alt_s"), sym("ns")],
                [sym("u>"), sym("alt_e"), sym("alt_s")]
              ],
              [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("is_err"), 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
            ],
            [sym("set!"), sym("is_err"), 1n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc1"), 122928n]],
            0n,
            [sym("if"), [sym("=="), sym("is_err"), 0n], 3n, 4n]
          ],
          [
            sym("let*"),
            [
              [
                sym("w1"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122896n]], 0n]
              ],
              [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w1")], 40n]],
              [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w1")], 48n]]
            ],
            [
              sym("call-void"),
              "rt_acr_ctx_switch",
              [sym("+"), sym("act"), 24n],
              sym("sched_rsp"),
              sym("sched_tc")
            ]
          ],
          [sym("sys-void"), sym("exit_group"), 124n],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_poll_slow",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("act"), 0n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]], 0n, 1125899906842624n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904n]], 0n], 0n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122912n]], 0n, 1n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
          [sym("progn"), [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]], [sym("ret")]]
        ],
        [
          sym("let*"),
          [
            [
              sym("w"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n]
            ],
            [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40n]],
            [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122912n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928n]], 0n, 1n],
          [
            sym("call-void"),
            "rt_acr_ctx_switch",
            [sym("+"), sym("act"), 24n],
            sym("sched_rsp"),
            sym("sched_tc")
          ],
          [sym("call-void"), "rt_acr_finish_handoff"],
          [sym("ret")]
        ]
      ]
    ]
  ];
}

/** Return Alien-S v2 routines implementing the 7 ACR actor ABI entries and mailbox recv engine. */
// local
function xaAcrRtAbiRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_park_evac",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("act"), 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n],
            0n
          ],
          [sym("ret")]
        ],
        [
          sym("if"),
          [
            sym("<="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("let*"),
          [
            [sym("stk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n]],
            [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n]],
            [sym("top"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560n]],
            [sym("cns"), sym("i64"), [sym("+"), sym("top"), 896n]],
            [
              sym("nsz"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("stk"), 0n], [sym("=="), sym("tc"), [sym("+"), sym("stk"), sym("ssz")]]],
            [sym("ret")]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
            ],
            [sym("ret")]
          ],
          [sym("if"), [sym("=="), [sym("call"), "rt_acr_tc_clean", sym("tc")], 0n], [sym("ret")]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n], sym("cns")],
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24n],
                [sym("+"), sym("cns"), sym("nsz")]
              ],
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120n],
                [sym("+"), sym("cns"), sym("nsz")]
              ],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136n], 512n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 64n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 96n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 280n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 480n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n], 0n]
            ],
            [sym("ret")]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 344n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 352n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 360n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 376n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 384n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 392n], 0n]
            ],
            [sym("ret")]
          ],
          [
            sym("let"),
            [
              [
                sym("sv"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122920n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("u<"), sym("sv"), sym("stk")], [sym("u>"), [sym("+"), sym("sv"), 48n], sym("top")]],
              [sym("ret")]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 0n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 8n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 16n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 24n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 32n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 40n], 0n]
              ],
              [sym("ret")]
            ]
          ],
          [
            sym("let"),
            [
              [sym("used"), sym("i64"), [sym("-"), [sym("hp-get")], sym("cns")]],
              [sym("fpv"), sym("i64"), [sym("fp-get")]],
              [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("used"), 0n],
                [sym(">"), sym("used"), sym("nsz")],
                [sym("u<="), sym("fpv"), sym("stk")],
                [sym("u>="), sym("fpv"), sym("top")]
              ],
              [sym("ret")]
            ],
            [
              sym("if"),
              [sym("=="), sym("os"), 0n],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym(">"), sym("used"), 1024n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 104n], 0n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 112n], 0n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 128n], 0n]
                ],
                [sym("ret")]
              ],
              [
                sym("if"),
                [
                  sym("u>"),
                  [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n], sym("used")],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48n]
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("himg"), sym("i64"), [sym("if"), [sym("=="), sym("os"), 0n], sym("used"), 0n]],
                [
                  sym("need"),
                  sym("i64"),
                  [
                    sym("+"),
                    [
                      sym("+"),
                      [sym("+"), 64n, sym("himg")],
                      [sym("+"), 32n, [sym("shl"), [sym("call"), "rt_acr_snap_nnz", sym("tc")], 3n]]
                    ],
                    [sym("+"), [sym("-"), sym("top"), sym("fpv")], 256n]
                  ]
                ],
                [sym("cls"), sym("i64"), [sym("shr"), [sym("-"), sym("need"), 1n], 6n]]
              ],
              [sym("if"), [sym(">"), sym("cls"), 31n], [sym("ret")]],
              [
                sym("let"),
                [[sym("blk"), sym("i64"), [sym("call"), "rt_acr_cblk_alloc", sym("cls")]]],
                [sym("if"), [sym("=="), sym("blk"), 0n], [sym("ret")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n, sym("cls")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24n, 0n],
                [
                  sym("let"),
                  [
                    [sym("hlen"), sym("i64"), 0n],
                    [sym("remcnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 128n]]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym(">"), sym("used"), 0n], [sym("!="), sym("remcnt"), 0n]],
                    [
                      sym("if"),
                      [sym("!="), sym("os"), 0n],
                      [sym("call-void"), "rt_gc_entry"],
                      [
                        sym("let"),
                        [
                          [sym("g0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144n]],
                          [sym("g1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152n]],
                          [sym("g2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160n]],
                          [sym("g3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168n]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40n, [sym("+"), sym("blk"), 64n]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n, [sym("+"), sym("blk"), 64n]],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("tc")],
                          48n,
                          [sym("+"), [sym("+"), sym("blk"), 64n], sym("used")]
                        ],
                        [sym("call-void"), "rt_gc_entry"],
                        [
                          sym("set!"),
                          sym("hlen"),
                          [
                            sym("-"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n],
                            [sym("+"), sym("blk"), 64n]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144n, sym("g0")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152n, sym("g1")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160n, sym("g2")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168n, sym("g3")]
                      ]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16n, sym("hlen")],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("!="), [sym("hp-get")], sym("cns")],
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 128n], 0n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24n, 2n]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n, sym("blk")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_park_restore",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("act"), 0n], [sym("ret")]],
        [
          sym("let"),
          [[sym("blk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n]]],
          [sym("if"), [sym("=="), sym("blk"), 0n], [sym("ret")]],
          [
            sym("let"),
            [
              [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16n]],
              [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24n]],
              [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]],
              [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]]
            ],
            [
              sym("if"),
              [sym(">"), sym("hlen"), 0n],
              [
                sym("let"),
                [
                  [sym("g0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144n]],
                  [sym("g1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152n]],
                  [sym("g2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160n]],
                  [sym("g3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168n]],
                  [sym("nsz0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 32n]],
                  [sym("hb"), sym("i64"), [sym("+"), sym("blk"), 64n]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40n, sym("ns")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n, sym("ns")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48n, sym("ne")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n, sym("hb")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24n, [sym("+"), sym("hb"), sym("hlen")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 32n, sym("hlen")],
                [sym("hp-set"), [sym("+"), sym("hb"), sym("hlen")]],
                [sym("hl-set"), [sym("+"), sym("hb"), sym("hlen")]],
                [sym("call-void"), "rt_gc_entry"],
                [sym("set!"), sym("nb"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n, sym("ns")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24n, sym("ne")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 32n, sym("nsz0")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144n, sym("g0")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152n, sym("g1")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160n, sym("g2")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168n, sym("g3")]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym(">"), sym("hlen"), 0n], [sym("=="), [sym("and"), sym("fl"), 2n], 0n]],
              [sym("progn"), [sym("hp-set"), sym("nb")], [sym("hl-set"), sym("ne")]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n, 0n],
            [sym("call-void"), "rt_acr_cblk_free", sym("blk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_clock_now",
      [[sym("stc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [
          sym("if"),
          [
            sym(">"),
            sym("now"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126464n]], 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126464n]], 0n, sym("now")]
        ],
        [sym("ret"), sym("now")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dl_after",
      [[sym("now"), sym("i64")], [sym("rel_ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), 1n]],
      [
        sym("if"),
        [sym(">"), sym("rel_ns"), [sym("-"), 9223372036854775807n, sym("now")]],
        [sym("ret"), 9223372036854775807n]
      ],
      [sym("ret"), [sym("+"), sym("now"), sym("rel_ns")]]
    ],
    [
      sym("routine"),
      "rt_acr_park_timer_locked",
      [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("park_dl"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym(">"), sym("park_dl"), 0n],
        [
          sym("progn"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, sym("park_dl")],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n],
            [sym("ret"), [sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("park_dl")]]
          ],
          [sym("call-void"), "rt_acr_timer_update_locked", sym("w"), sym("act"), sym("park_dl")],
          [sym("ret"), 1n]
        ]
      ],
      [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
      [sym("if"), [sym(">"), sym("park_dl"), -2n], [sym("ret"), 1n]],
      [
        sym("let*"),
        [
          [sym("stc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]],
          [
            sym("n"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126472n]], 0n]
          ],
          [sym("rel"), sym("i64"), [sym("-"), -2n, sym("park_dl")]],
          [sym("tk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n]]
        ],
        [
          sym("if"),
          [sym(">="), sym("n"), 32n],
          [
            sym("let"),
            [
              [
                sym("dl"),
                sym("i64"),
                [sym("call"), "rt_acr_dl_after", [sym("call"), "rt_acr_clock_now", sym("stc")], sym("rel")]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, sym("dl")],
            [sym("ret"), [sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("dl")]]
          ]
        ],
        [
          sym("let"),
          [[sym("e"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 126488n], [sym("shl"), sym("n"), 5n]]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, -2n],
          [
            sym("if"),
            [sym("=="), sym("n"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126480n]], 0n, sym("tk")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n, sym("act")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("e")],
            8n,
            [sym("call"), "rt_acr_park_key", sym("act")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n, sym("rel")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n, sym("tk")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("stc"), 126472n]],
            0n,
            [sym("+"), sym("n"), 1n]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_park_key",
      [[sym("act"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("or"),
          [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 32n],
          [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n], 4294967295n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_arm_pending_locked",
      [
        [sym("w"), sym("i64")],
        [sym("stc"), sym("i64")],
        [sym("tk"), sym("i64")],
        [sym("all_p"), sym("i64")]
      ],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("n"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126472n]], 0n]
          ],
          [sym("i"), sym("i64"), 0n],
          [sym("kept"), sym("i64"), 0n],
          [sym("now"), sym("i64"), 0n],
          [sym("requeued"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let*"),
            [
              [sym("e"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 126488n], [sym("shl"), sym("i"), 5n]]],
              [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
                [
                  sym("=="),
                  [sym("call"), "rt_acr_park_key", sym("act")],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8n]
                ],
                [
                  sym("=="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]
                ],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], -2n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), sym("all_p"), 0n],
                  [
                    sym(">="),
                    [sym("-"), sym("tk"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("e"), 24n]], 0n]],
                    2n
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("now"), 0n],
                    [sym("set!"), sym("now"), [sym("call"), "rt_acr_clock_now", sym("stc")]]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("dl"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_acr_dl_after",
                          sym("now"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n]
                        ]
                      ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, sym("dl")],
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("dl")], 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                        [sym("set!"), sym("requeued"), 1n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("ke"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 126488n], [sym("shl"), sym("kept"), 5n]]]],
                  [
                    sym("if"),
                    [sym("!="), sym("ke"), sym("e")],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ke")], 0n, sym("act")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ke")],
                        8n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ke")],
                        16n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ke")],
                        24n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("kept"), [sym("+"), sym("kept"), 1n]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126472n]], 0n, sym("kept")],
        [
          sym("if"),
          [sym("!="), sym("kept"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("stc"), 126480n]],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126512n]], 0n]
          ]
        ],
        [sym("ret"), sym("requeued"), sym("now")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_recv_mbox_impl",
      [[sym("dl_ns"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [
        sym("let"),
        [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [
          sym("let*"),
          [
            [
              sym("act0"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122888n]], 0n]
            ],
            [sym("is_green"), sym("i64"), [sym("if"), [sym("!="), sym("act0"), 0n], 1n, 0n]],
            [
              sym("act"),
              sym("i64"),
              [sym("if"), [sym("!="), sym("act0"), 0n], sym("act0"), [sym("call"), "rt_acr_current_actor"]]
            ],
            [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("is_green"), 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                [sym("ret"), [null], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("is_green"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("hw"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122960n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("hw"), 0n],
                  [
                    sym("let"),
                    [[sym("word"), sym("i64"), [sym("xor"), sym("hw"), 3n]]],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122960n]], 0n, 0n],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("word"), 7n], 0n],
                      [sym("ret"), [sym("i64->val"), sym("word")], 1n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("word"), 7n], 2n],
                      [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1n]
                    ],
                    [
                      sym("ret"),
                      [sym("if"), [sym("=="), sym("word"), 6n], [sym("true")], [sym("i64->val"), sym("word")]],
                      1n
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("sp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n]]],
              [
                sym("if"),
                [sym("!="), sym("sp"), 0n],
                [
                  sym("let*"),
                  [
                    [sym("ri"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n]],
                    [
                      sym("word"),
                      sym("i64"),
                      [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp")], sym("ri"), 8n, 40n]
                    ],
                    [sym("next_i"), sym("i64"), [sym("+"), sym("ri"), 1n]],
                    [sym("p_car"), sym("i64"), 0n],
                    [sym("p_cdr"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("word"), 4n],
                    [
                      sym("progn"),
                      [
                        sym("set!"),
                        sym("p_car"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp")], [sym("+"), sym("ri"), 1n], 8n, 40n]
                      ],
                      [
                        sym("set!"),
                        sym("p_cdr"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp")], [sym("+"), sym("ri"), 2n], 8n, 40n]
                      ],
                      [sym("set!"), sym("next_i"), [sym("+"), sym("ri"), 3n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("next_i"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 32n]],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n, sym("next_i")],
                      [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("act")],
                        224n,
                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n], 1n]
                      ]
                    ],
                    [
                      sym("progn"),
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n, 0n],
                      [sym("call-void"), "rt_w2p_msg_free", sym("sp")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("word"), 4n],
                    [
                      sym("let"),
                      [
                        [
                          sym("vc"),
                          sym("val"),
                          [sym("if"), [sym("=="), sym("p_car"), 6n], [sym("true")], [sym("i64->val"), sym("p_car")]]
                        ],
                        [
                          sym("vd"),
                          sym("val"),
                          [sym("if"), [sym("=="), sym("p_cdr"), 6n], [sym("true")], [sym("i64->val"), sym("p_cdr")]]
                        ]
                      ],
                      [sym("ret"), [sym("call"), "rt_b_cons", sym("vc"), sym("vd")], 1n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("word"), 7n], 2n],
                    [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1n]
                  ],
                  [
                    sym("ret"),
                    [sym("if"), [sym("=="), sym("word"), 6n], [sym("true")], [sym("i64->val"), sym("word")]],
                    1n
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]],
                [sym("m"), sym("i64"), 0n],
                [sym("mseq"), sym("i64"), 0n]
              ],
              [sym("call-void"), "rt_spin_lock", sym("mlk")],
              [
                sym("let"),
                [[sym("inline_word"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n]]],
                [
                  sym("if"),
                  [sym("!="), sym("inline_word"), 0n],
                  [
                    sym("let"),
                    [[sym("word"), sym("i64"), [sym("xor"), sym("inline_word"), 3n]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("act")],
                      168n,
                      [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 1n]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("word"), 7n], 0n],
                      [sym("ret"), [sym("i64->val"), sym("word")], 1n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("word"), 7n], 2n],
                      [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1n]
                    ],
                    [
                      sym("ret"),
                      [sym("if"), [sym("=="), sym("word"), 6n], [sym("true")], [sym("i64->val"), sym("word")]],
                      1n
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72n]],
              [
                sym("if"),
                [sym("!="), sym("m"), 0n],
                [
                  sym("let"),
                  [
                    [sym("detach"), sym("i64"), 1n],
                    [
                      sym("immediate"),
                      sym("i64"),
                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n], [sym("shl"), 1n, 59n]]
                    ],
                    [sym("word"), sym("i64"), 0n],
                    [sym("p_car"), sym("i64"), 0n],
                    [sym("p_cdr"), sym("i64"), 0n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("act")],
                    168n,
                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 1n]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("immediate"), 0n],
                    [
                      sym("let*"),
                      [
                        [sym("ri"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n]],
                        [sym("next_i"), sym("i64"), [sym("+"), sym("ri"), 1n]]
                      ],
                      [
                        sym("set!"),
                        sym("word"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], sym("ri"), 8n, 40n]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("word"), 4n],
                        [
                          sym("progn"),
                          [
                            sym("set!"),
                            sym("p_car"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], [sym("+"), sym("ri"), 1n], 8n, 40n]
                          ],
                          [
                            sym("set!"),
                            sym("p_cdr"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], [sym("+"), sym("ri"), 2n], 8n, 40n]
                          ],
                          [sym("set!"), sym("next_i"), [sym("+"), sym("ri"), 3n]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("<"), sym("next_i"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32n]],
                        [
                          sym("let"),
                          [
                            [sym("end"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32n]],
                            [sym("j"), sym("i64"), sym("next_i")],
                            [sym("k"), sym("i64"), 0n]
                          ],
                          [
                            sym("while"),
                            [sym("<"), sym("j"), sym("end")],
                            [
                              sym("set!"),
                              sym("j"),
                              [
                                sym("+"),
                                sym("j"),
                                [
                                  sym("if"),
                                  [sym("=="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], sym("j"), 8n, 40n], 4n],
                                  3n,
                                  1n
                                ]
                              ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                          ],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("act")],
                            168n,
                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], sym("k")]
                          ],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n, sym("k")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n, sym("next_i")],
                          [sym("set!"), sym("detach"), 2n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("detach"), 0n],
                    [
                      sym("let"),
                      [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n]]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 72n, sym("nxt")],
                      [
                        sym("if"),
                        [sym("=="), sym("nxt"), 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 80n, 0n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("immediate"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                      [
                        sym("if"),
                        [sym("=="), sym("detach"), 2n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n, sym("m")]
                      ],
                      [sym("if"), [sym("=="), sym("detach"), 1n], [sym("call-void"), "rt_w2p_msg_free", sym("m")]],
                      [
                        sym("if"),
                        [sym("=="), sym("word"), 4n],
                        [
                          sym("let"),
                          [
                            [
                              sym("vc"),
                              sym("val"),
                              [sym("if"), [sym("=="), sym("p_car"), 6n], [sym("true")], [sym("i64->val"), sym("p_car")]]
                            ],
                            [
                              sym("vd"),
                              sym("val"),
                              [sym("if"), [sym("=="), sym("p_cdr"), 6n], [sym("true")], [sym("i64->val"), sym("p_cdr")]]
                            ]
                          ],
                          [sym("ret"), [sym("call"), "rt_b_cons", sym("vc"), sym("vd")], 1n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("word"), 7n], 2n],
                        [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1n]
                      ],
                      [
                        sym("ret"),
                        [sym("if"), [sym("=="), sym("word"), 6n], [sym("true")], [sym("i64->val"), sym("word")]],
                        1n
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("mseq"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 152n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("m"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("is_green"), 0n], [sym("=="), sym("dl_ns"), -1n]],
                    [
                      sym("if"),
                      [sym("!="), [sym("call"), "rt_acr_try_recv_handoff", sym("act")], 0n],
                      [sym("continue")]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("mlk")]
                  ],
                  [sym("if"), [sym("=="), sym("dl_ns"), 0n], [sym("ret"), [null], 0n]],
                  [
                    sym("let"),
                    [[sym("now"), sym("i64"), 0n]],
                    [
                      sym("if"),
                      [sym("!="), sym("is_green"), 0n],
                      [
                        sym("if"),
                        [sym("!="), sym("dl_ns"), -1n],
                        [
                          sym("let"),
                          [
                            [
                              sym("stc"),
                              sym("i64"),
                              [
                                sym("load"),
                                sym("i64"),
                                [
                                  sym("i64->ptr"),
                                  [
                                    sym("+"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
                                    48n
                                  ]
                                ],
                                0n
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), sym("is_green"), 2n],
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], -1n]
                            ],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n],
                              [sym("ret"), [null], 0n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("<"), sym("dl_ns"), -1n],
                            [
                              sym("if"),
                              [sym("=="), sym("is_green"), 2n],
                              [
                                sym("set!"),
                                sym("dl_ns"),
                                [
                                  sym("call"),
                                  "rt_acr_dl_after",
                                  [sym("call"), "rt_acr_clock_now", sym("stc")],
                                  [sym("-"), -2n, sym("dl_ns")]
                                ]
                              ]
                            ],
                            [
                              sym("progn"),
                              [
                                sym("if"),
                                [
                                  sym(">="),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126464n]], 0n],
                                  sym("dl_ns")
                                ],
                                [sym("ret"), [null], 0n]
                              ],
                              [sym("set!"), sym("now"), [sym("call"), "rt_acr_clock_now", sym("stc")]],
                              [
                                sym("if"),
                                [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
                                [sym("ret"), [null], 0n]
                              ]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym(">"), sym("dl_ns"), 0n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("now"), [sym("call"), "rt_w1s_now_ns"]],
                          [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
                            [sym("ret"), [null], 0n]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("is_green"), 0n],
                      [
                        sym("let*"),
                        [
                          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                          [
                            sym("w"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n]
                          ],
                          [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40n]],
                          [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n], 0n],
                          [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")]
                        ],
                        [
                          sym("if"),
                          [
                            sym(">"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n]
                          ],
                          [sym("call-void"), "rt_acr_park_evac"]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928n]], 0n, 6n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122936n]], 0n, sym("dl_ns")],
                        [
                          sym("call-void"),
                          "rt_acr_ctx_switch",
                          [sym("+"), sym("act"), 24n],
                          sym("sched_rsp"),
                          sym("sched_tc")
                        ],
                        [sym("call-void"), "rt_acr_finish_handoff"],
                        [
                          sym("if"),
                          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n],
                          [sym("call-void"), "rt_acr_park_restore"]
                        ],
                        [sym("set!"), sym("tc0"), [sym("tc-load"), sym("base")]],
                        [sym("set!"), sym("is_green"), 2n]
                      ],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_sim_release"],
                        [
                          sym("let"),
                          [[sym("sp"), sym("i64"), 0n]],
                          [
                            sym("while"),
                            [
                              sym("and"),
                              [sym("<"), sym("sp"), 4096n],
                              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 0n]
                            ],
                            [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1n]]
                          ],
                          [
                            sym("if"),
                            [sym(">="), sym("sp"), 4096n],
                            [
                              sym("progn"),
                              [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n, 1n],
                              [
                                sym("if"),
                                [sym(">"), sym("dl_ns"), 0n],
                                [
                                  sym("let*"),
                                  [
                                    [sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]],
                                    [sym("sec"), sym("i64"), [sym("udiv"), sym("rem"), 1000000000n]],
                                    [sym("nsec"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("sec"), 1000000000n]]],
                                    [sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                                  ],
                                  [sym("store"), sym("i64"), sym("tsp"), 0n, sym("sec")],
                                  [sym("store"), sym("i64"), sym("tsp"), 8n, sym("nsec")],
                                  [
                                    sym("sys-void"),
                                    sym("futex"),
                                    [sym("+"), sym("act"), 152n],
                                    128n,
                                    sym("mseq"),
                                    sym("ts_i"),
                                    0n,
                                    0n
                                  ]
                                ],
                                [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 152n], 128n, sym("mseq"), 0n, 0n, 0n]
                              ],
                              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n, 0n]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("continue")]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("mlk")],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n], [sym("shl"), 1n, 57n]],
                  0n
                ],
                [
                  sym("let"),
                  [[sym("av"), sym("val"), [sym("call"), "rt_acr_mv_adopt", sym("m")]]],
                  [sym("ret"), sym("av"), 1n]
                ]
              ],
              [
                sym("let-mv"),
                [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                [sym("call"), "rt_wire_decode", sym("m")],
                [sym("call-void"), "rt_w2p_msg_free", sym("m")],
                [
                  sym("let"),
                  [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69720n]], 0n], 0n],
                    [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")]
                  ]
                ],
                [sym("if"), [sym("!="), sym("ok"), 0n], [sym("ret"), sym("mv"), 1n]]
              ]
            ]
          ],
          [sym("ret"), [null], 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_self",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [
            sym("nid"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
          ],
          [
            sym("lid"),
            sym("i64"),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
          ],
          [sym("raw"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32n], sym("lid")]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, 4168n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("raw")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_spawn",
      [[sym("fn"), sym("val")], [sym("args"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_spawn_err"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0n],
          0n
        ],
        [sym("call-void"), "rt_acr_ensure_sched"]
      ],
      [
        sym("let*"),
        [
          [sym("fn_keep"), sym("val"), sym("fn")],
          [sym("args_keep"), sym("val"), sym("args")],
          [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("lid"), 0n], [sym("u>="), sym("lid"), 4294967295n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_id_ovf"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let*"),
          [
            [
              sym("nid"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ],
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("lid"), 4294967295n]]
            ],
            [sym("pid_p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("pid_p"), 0n],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pid_p")], 0n, 4168n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pid_p")], 8n, sym("raw_pid")],
          [
            sym("let"),
            [[sym("pid_val"), sym("val"), [sym("i64->val"), [sym("or"), sym("pid_p"), 5n]]]],
            [
              sym("let-mv"),
              [[sym("stag"), sym("i64")], [sym("sw0"), sym("i64")], [sym("sw1"), sym("i64")]],
              [sym("call"), "rt_acr_sarg_try_inline", sym("args_keep")],
              [
                sym("let*"),
                [
                  [
                    sym("amsg"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym(">="), sym("stag"), 0n],
                      sym("stag"),
                      [sym("call"), "rt_wire_encode", sym("args_keep"), 256n]
                    ]
                  ],
                  [
                    sym("max_l"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_live"]], 0n]
                  ],
                  [
                    sym("prev_l"),
                    sym("i64"),
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, 1n]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("prev_l"), sym("max_l")],
                  [
                    sym("progn"),
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                    [sym("if"), [sym("u>"), sym("amsg"), 15n], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_max_live"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("nw"),
                      sym("i64"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
                    ],
                    [
                      sym("warr"),
                      sym("i64"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
                    ],
                    [
                      sym("cur_w"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
                    ],
                    [
                      sym("widx"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("!="), sym("cur_w"), 0n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n],
                        0n
                      ]
                    ],
                    [sym("moff"), sym("i64"), [sym("if"), [sym("!="), sym("cur_w"), 0n], 152n, 56n]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym(">"), sym("nw"), 1n],
                      [
                        sym("or"),
                        [sym("=="), sym("cur_w"), 0n],
                        [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 152n], 64n]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [
                          sym("s"),
                          sym("i64"),
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rr_seed"]], 0n, 1n]
                        ],
                        [sym("i1"), sym("i64"), [sym("urem"), sym("s"), sym("nw")]],
                        [sym("h"), sym("i64"), [sym("shr"), [sym("*"), sym("s"), 2654435761n], 16n]],
                        [
                          sym("i2"),
                          sym("i64"),
                          [
                            sym("urem"),
                            [sym("+"), [sym("+"), sym("i1"), 1n], [sym("urem"), sym("h"), [sym("-"), sym("nw"), 1n]]],
                            sym("nw")
                          ]
                        ],
                        [
                          sym("l1"),
                          sym("i64"),
                          [
                            sym("load-acq"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("warr"), [sym("*"), sym("i1"), 192n]]],
                            sym("moff")
                          ]
                        ],
                        [
                          sym("l2"),
                          sym("i64"),
                          [
                            sym("load-acq"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("warr"), [sym("*"), sym("i2"), 192n]]],
                            sym("moff")
                          ]
                        ],
                        [sym("pick"), sym("i64"), [sym("if"), [sym("<="), sym("l1"), sym("l2")], sym("i1"), sym("i2")]]
                      ],
                      [
                        sym("set!"),
                        sym("widx"),
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("cur_w"), 0n], [sym("=="), sym("pick"), sym("widx")]],
                          [sym("urem"), [sym("+"), sym("pick"), 1n], sym("nw")],
                          sym("pick")
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
                      [
                        sym("stk_bytes"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0n]
                      ],
                      [
                        sym("nur_bytes"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n]
                      ],
                      [
                        sym("slab"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0n]
                      ],
                      [sym("stk"), sym("i64"), 0n],
                      [sym("tc"), sym("i64"), 0n],
                      [sym("ns0"), sym("i64"), 0n],
                      [sym("rb0"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("slab"), 0n],
                        [
                          sym(">"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
                          0n
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("pk"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("pk"), sym("nw")],
                          [
                            sym("let"),
                            [
                              [
                                sym("pw"),
                                sym("i64"),
                                [
                                  sym("+"),
                                  sym("warr"),
                                  [sym("*"), [sym("urem"), [sym("+"), sym("widx"), sym("pk")], sym("nw")], 192n]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("pw")], 136n], 0n],
                              [
                                sym("let-mv"),
                                [
                                  [sym("ptc"), sym("i64")],
                                  [sym("psb"), sym("i64")],
                                  [sym("pns"), sym("i64")],
                                  [sym("prb"), sym("i64")]
                                ],
                                [sym("call"), "rt_acr_pool_pop", sym("pw"), sym("stk_bytes")],
                                [
                                  sym("if"),
                                  [sym("!="), sym("ptc"), 0n],
                                  [
                                    sym("progn"),
                                    [sym("set!"), sym("tc"), sym("ptc")],
                                    [sym("set!"), sym("stk"), sym("psb")],
                                    [sym("set!"), sym("ns0"), sym("pns")],
                                    [sym("set!"), sym("rb0"), sym("prb")],
                                    [sym("break")]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [sym("set!"), sym("pk"), [sym("+"), sym("pk"), 1n]]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("tc"), 0n],
                        [
                          sym("or"),
                          [sym("=="), sym("slab"), 0n],
                          [
                            sym("<="),
                            sym("prev_l"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n]
                          ]
                        ]
                      ],
                      [
                        sym("let-mv"),
                        [
                          [sym("astk"), sym("i64")],
                          [sym("atc"), sym("i64")],
                          [sym("ans"), sym("i64")],
                          [sym("arb"), sym("i64")]
                        ],
                        [sym("call"), "rt_acr_alloc_actor_region"],
                        [sym("set!"), sym("stk"), sym("astk")],
                        [sym("set!"), sym("tc"), sym("atc")],
                        [sym("set!"), sym("ns0"), sym("ans")],
                        [sym("set!"), sym("rb0"), sym("arb")],
                        [
                          sym("if"),
                          [sym("=="), sym("stk"), 0n],
                          [
                            sym("progn"),
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                            [sym("if"), [sym("u>"), sym("amsg"), 15n], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_spawn_err"]],
                            [sym("ret"), [null]]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("slab"), 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("ns0"), [sym("+"), sym("tc"), 123008n]],
                        [sym("set!"), sym("rb0"), [sym("+"), sym("ns0"), sym("nur_bytes")]]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_fn_needs_tc", sym("fn_keep")], 0n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("tc"), [sym("call"), "rt_acr_tc_fresh"]],
                          [
                            sym("if"),
                            [sym("=="), sym("tc"), 0n],
                            [
                              sym("progn"),
                              [
                                sym("call-void"),
                                "rt_acr_free_actor_region",
                                sym("stk"),
                                0n,
                                sym("ns0"),
                                sym("rb0"),
                                sym("stk_bytes")
                              ],
                              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                              [sym("if"), [sym("u>"), sym("amsg"), 15n], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_spawn_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("c_fn"), sym("val"), sym("fn_keep")],
                        [sym("cap_b"), sym("i64"), 0n],
                        [sym("cap_bump"), sym("i64"), 0n],
                        [sym("cap_e"), sym("i64"), 0n]
                      ],
                      [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("slab"), 0n], [sym("!="), sym("tc"), 0n]],
                        [
                          sym("let-mv"),
                          [
                            [sym("cf"), sym("val")],
                            [sym("cb"), sym("i64")],
                            [sym("cbump"), sym("i64")],
                            [sym("ce"), sym("i64")]
                          ],
                          [sym("call"), "rt_w2p_copy_capture", sym("fn_keep"), sym("tc")],
                          [sym("set!"), sym("c_fn"), sym("cf")],
                          [sym("set!"), sym("cap_b"), sym("cb")],
                          [sym("set!"), sym("cap_bump"), sym("cbump")],
                          [sym("set!"), sym("cap_e"), sym("ce")]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("act"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("cap_b"), 0n], 0n, [sym("call"), "rt_acr_desc_alloc"]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("act"), 0n],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym("!="), sym("tc"), 0n],
                              [
                                sym("progn"),
                                [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
                                [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
                                [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                                [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                                [sym("if"), [sym("!="), sym("slab"), 0n], [sym("call-void"), "rt_acr_tc_put", sym("tc")]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym(">"), sym("cap_b"), 0n],
                              [sym("sys-void"), sym("munmap"), sym("cap_b"), [sym("-"), sym("cap_e"), sym("cap_b")]]
                            ],
                            [
                              sym("call-void"),
                              "rt_acr_free_actor_region",
                              sym("stk"),
                              sym("tc"),
                              sym("ns0"),
                              sym("rb0"),
                              sym("stk_bytes")
                            ],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                            [sym("if"), [sym("u>"), sym("amsg"), 15n], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                            [
                              sym("if"),
                              [sym("<"), sym("cap_b"), 0n],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_cap_err"]],
                              [sym("call-void"), "rt_gc_oom"]
                            ],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("cap_b"), 0n],
                          [
                            sym("let"),
                            [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                            [sym("store"), sym("i64"), sym("tp"), 40n, sym("cap_b")],
                            [sym("store"), sym("i64"), sym("tp"), 48n, sym("cap_e")],
                            [sym("store"), sym("i64"), sym("tp"), 56n, sym("cap_bump")],
                            [sym("store"), sym("i64"), sym("tp"), 64n, 0n],
                            [sym("store"), sym("i64"), sym("tp"), 72n, 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("u>"), sym("amsg"), 15n],
                          [sym("set!"), sym("amsg"), [sym("call"), "rt_acr_sarg_compact", sym("amsg")]]
                        ],
                        [
                          sym("let"),
                          [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
                          [sym("store"), sym("i64"), sym("ap"), 0n, sym("lid")],
                          [sym("store"), sym("i64"), sym("ap"), 8n, sym("widx")],
                          [sym("store"), sym("i64"), sym("ap"), 16n, 0n],
                          [sym("store"), sym("i64"), sym("ap"), 32n, sym("tc")],
                          [sym("store"), sym("i64"), sym("ap"), 40n, sym("stk")],
                          [sym("store"), sym("i64"), sym("ap"), 48n, sym("stk_bytes")],
                          [sym("store-rel"), sym("i64"), sym("ap"), 88n, 1n],
                          [sym("store"), sym("val"), sym("ap"), 104n, sym("c_fn")],
                          [sym("store"), sym("i64"), sym("ap"), 112n, sym("amsg")],
                          [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("amsg"), 0n], [sym("u<="), sym("amsg"), 15n]],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), sym("ap"), 224n, sym("sw0")],
                              [sym("store"), sym("i64"), sym("ap"), 232n, sym("sw1")]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("slab"), 0n],
                            [sym("store"), sym("i64"), sym("ap"), 24n, 0n],
                            [
                              sym("let"),
                              [
                                [
                                  sym("srsp"),
                                  sym("i64"),
                                  [sym("call"), "rt_acr_init_tc", sym("act"), sym("w"), sym("ns0"), sym("rb0")]
                                ]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n, sym("srsp")]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("cur_w"), 0n],
                          [
                            sym("let"),
                            [[sym("old_cached"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104n]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 208n, 2n],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104n, sym("act")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 112n, sym("lid")],
                            [
                              sym("if"),
                              [sym("!="), sym("old_cached"), 0n],
                              [sym("call-void"), "rt_acr_desc_release", sym("old_cached")]
                            ]
                          ]
                        ],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, 1n],
                        [sym("call-void"), "rt_acr_tbl_insert", sym("act")],
                        [sym("call-void"), "rt_spin_lock", sym("w")],
                        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                        [
                          sym("let"),
                          [
                            [
                              sym("sim_main"),
                              sym("b1"),
                              [
                                sym("and"),
                                [
                                  sym("!="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
                                  0n
                                ],
                                [
                                  sym("=="),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122888n]], 0n],
                                  0n
                                ],
                                [
                                  sym("=="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0n],
                                  0n
                                ]
                              ]
                            ],
                            [
                              sym("queued"),
                              sym("b1"),
                              [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                              ]
                            ]
                          ],
                          [
                            sym("let"),
                            [
                              [
                                sym("wake"),
                                sym("i64"),
                                [
                                  sym("if"),
                                  [sym("or"), sym("sim_main"), [sym("=="), sym("w"), sym("cur_w")]],
                                  0n,
                                  [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]
                                ]
                              ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("w")],
                            [
                              sym("if"),
                              [sym("!="), sym("wake"), 0n],
                              [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("wake")]
                            ],
                            [
                              sym("if"),
                              [sym("or"), sym("queued"), [sym("=="), sym("wake"), 0n]],
                              [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ]
                          ]
                        ],
                        [sym("ret"), sym("pid_val")]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_send",
      [[sym("pid"), sym("val")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"]
          ],
          [
            sym("let*"),
            [
              [sym("cur_tc"), sym("i64"), [sym("tc-load"), sym("base")]],
              [
                sym("cur_act"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122888n]], 0n]
              ]
            ],
            [sym("if"), [sym("=="), sym("cur_act"), 0n], [sym("call"), "rt_acr_current_actor"]],
            [
              sym("let"),
              [
                [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
                [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
                [
                  sym("my_node"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0n]],
                [sym("tailcall"), "rt_acr_node_send_remote", sym("raw_pid"), sym("dst_node"), sym("msg")]
              ],
              [
                sym("let"),
                [
                  [sym("mw"), sym("i64"), [sym("val->i64"), sym("msg")]],
                  [sym("pair_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                  [sym("imm"), sym("i64"), 1n],
                  [sym("enc"), sym("i64"), 0n]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("mw"), 7n], 0n],
                  [sym("set!"), sym("enc"), sym("mw")],
                  [
                    sym("let"),
                    [[sym("true_w"), sym("i64"), [sym("val->i64"), [sym("true")]]]],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("=="), [sym("and"), sym("mw"), 7n], 3n],
                        [sym("=="), sym("mw"), 7n],
                        [sym("=="), sym("mw"), sym("true_w")]
                      ],
                      [sym("set!"), sym("enc"), [sym("if"), [sym("=="), sym("mw"), sym("true_w")], 6n, sym("mw")]],
                      [
                        sym("progn"),
                        [sym("set!"), sym("imm"), 0n],
                        [
                          sym("if"),
                          [sym("=="), [sym("and"), sym("mw"), 7n], 1n],
                          [
                            sym("let"),
                            [
                              [sym("cw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("mw"), 1n]], 8n]],
                              [
                                sym("dw"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("mw"), 1n]], 16n]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [
                                  sym("or"),
                                  [sym("=="), [sym("and"), sym("cw"), 7n], 0n],
                                  [sym("=="), [sym("and"), sym("cw"), 7n], 3n],
                                  [sym("=="), sym("cw"), 7n],
                                  [sym("=="), sym("cw"), sym("true_w")]
                                ],
                                [
                                  sym("or"),
                                  [sym("=="), [sym("and"), sym("dw"), 7n], 0n],
                                  [sym("=="), [sym("and"), sym("dw"), 7n], 3n],
                                  [sym("=="), sym("dw"), 7n],
                                  [sym("=="), sym("dw"), sym("true_w")]
                                ]
                              ],
                              [
                                sym("progn"),
                                [
                                  sym("store"),
                                  sym("i64"),
                                  [sym("i64->ptr"), sym("pair_buf")],
                                  0n,
                                  [sym("if"), [sym("=="), sym("cw"), sym("true_w")], 6n, sym("cw")]
                                ],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  [sym("i64->ptr"), sym("pair_buf")],
                                  8n,
                                  [sym("if"), [sym("=="), sym("dw"), sym("true_w")], 6n, sym("dw")]
                                ],
                                [sym("set!"), sym("imm"), 2n],
                                [sym("set!"), sym("enc"), sym("pair_buf")]
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("imm"), 0n],
                          [sym("set!"), sym("enc"), [sym("call"), "rt_wire_encode", sym("msg"), 256n]]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("is_main"), sym("b1"), [sym("=="), sym("dst_local"), 1n]],
                    [
                      sym("ac"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("and"), [sym("not"), sym("is_main")], [sym("!="), sym("cur_act"), 0n]],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122944n]], 0n],
                        0n
                      ]
                    ],
                    [
                      sym("ac_hit"),
                      sym("b1"),
                      [
                        sym("and"),
                        [sym("!="), sym("ac"), 0n],
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122952n]], 0n],
                          sym("dst_local")
                        ],
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ac")], 88n], 0n]
                      ]
                    ],
                    [
                      sym("cur_w"),
                      sym("i64"),
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("not"), sym("is_main")],
                          [sym("not"), sym("ac_hit")],
                          [sym("!="), sym("cur_act"), 0n]
                        ],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122896n]], 0n],
                        0n
                      ]
                    ],
                    [
                      sym("wc"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("!="), sym("cur_w"), 0n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104n],
                        0n
                      ]
                    ],
                    [
                      sym("wc_hit"),
                      sym("b1"),
                      [
                        sym("and"),
                        [sym("!="), sym("wc"), 0n],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 112n], sym("dst_local")],
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("wc")], 88n], 0n]
                      ]
                    ],
                    [sym("cache_hit"), sym("b1"), [sym("or"), sym("ac_hit"), sym("wc_hit")]],
                    [
                      sym("act"),
                      sym("i64"),
                      [
                        sym("if"),
                        sym("is_main"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_main_act"]], 0n],
                        [
                          sym("if"),
                          sym("ac_hit"),
                          sym("ac"),
                          [sym("if"), sym("wc_hit"), sym("wc"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]
                        ]
                      ]
                    ],
                    [sym("dres"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("act"), 0n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("dres"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("enc"), sym("imm")]],
                      [
                        sym("if"),
                        [sym("and"), [sym("not"), sym("is_main")], [sym("not"), sym("cache_hit")]],
                        [
                          sym("if"),
                          [sym("!="), sym("cur_act"), 0n],
                          [
                            sym("let"),
                            [
                              [
                                sym("old_ac"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122944n]], 0n]
                              ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122944n]], 0n, sym("act")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122952n]],
                              0n,
                              sym("dst_local")
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("old_ac"), 0n],
                              [sym("call-void"), "rt_acr_desc_release", sym("old_ac")]
                            ]
                          ],
                          [sym("call-void"), "rt_acr_desc_release", sym("act")]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("<="), sym("dres"), 0n], [sym("=="), sym("imm"), 0n]],
                    [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("dres"), -2n],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("dres"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mbox_full"]],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [sym("ret"), sym("msg")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mv_detach",
      [[sym("msg"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("mw"), sym("i64"), [sym("val->i64"), sym("msg")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("mw"), 7n], 5n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("mw"), 5n]],
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 255n]],
            [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("and"), [sym("!="), sym("sub"), 136n], [sym("!="), sym("sub"), 56n]],
              [sym("u<"), sym("totb"), 65536n],
              [sym("u>"), sym("totb"), 268435472n],
              [
                sym("!="),
                sym("totb"),
                [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n], 3n]]
              ]
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("let"),
            [
              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
              [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
              [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
              [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]]
            ],
            [
              sym("if"),
              [
                sym("not"),
                [
                  sym("or"),
                  [
                    sym("and"),
                    [sym("!="), sym("ns"), 0n],
                    [sym("u>="), sym("obj"), sym("ns")],
                    [sym("u<="), [sym("+"), sym("obj"), sym("totb")], sym("ne")]
                  ],
                  [
                    sym("and"),
                    [sym("!="), sym("os"), 0n],
                    [sym("u>="), sym("obj"), sym("os")],
                    [sym("u<="), [sym("+"), sym("obj"), sym("totb")], sym("ob")]
                  ]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("a"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), [sym("arch-id")], 1n],
                  [sym("and"), [sym("+"), sym("obj"), 16399n], -16384n],
                  [sym("and"), [sym("+"), sym("obj"), 4111n], -4096n]
                ]
              ],
              [
                sym("b"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), [sym("arch-id")], 1n],
                  [sym("and"), [sym("+"), sym("obj"), sym("totb")], -16384n],
                  [sym("and"), [sym("+"), sym("obj"), sym("totb")], -4096n]
                ]
              ],
              [sym("len"), sym("i64"), [sym("-"), sym("b"), sym("a")]],
              [sym("h"), sym("i64"), [sym("-"), sym("a"), sym("obj")]],
              [sym("tl"), sym("i64"), [sym("-"), [sym("+"), sym("obj"), sym("totb")], sym("b")]],
              [
                sym("tok"),
                sym("i64"),
                [sym("call"), "rt_w2p_msg_alloc", [sym("+"), 40n, [sym("+"), sym("h"), sym("tl")]]]
              ],
              [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
              [
                sym("pinned"),
                sym("i64"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("os"), 0n],
                    [sym("u>="), sym("obj"), sym("os")],
                    [sym("u<="), [sym("+"), sym("obj"), sym("totb")], [sym("tc-load"), sym("old-bump")]],
                    [sym("=="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1n], 0n]
                  ],
                  0n,
                  1n
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("tok"), 0n], [sym("ret"), 0n]],
            [
              sym("let"),
              [[sym("pg"), sym("i64"), -1n]],
              [
                sym("impl"),
                [
                  sym("x86-64"),
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_acr_mv_pin_ok", sym("pinned")], 0n],
                    [
                      sym("set!"),
                      sym("pg"),
                      [sym("call"), "rt_acr_sys_mremap", sym("a"), sym("len"), sym("len"), 5n, 0n]
                    ]
                  ]
                ],
                [sym("portable"), [sym("set!"), sym("pg"), -1n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("<="), sym("pg"), 0n],
                  [sym("u>"), sym("pg"), -4096n],
                  [sym("!="), [sym("and"), sym("pg"), 4095n], 0n]
                ],
                [
                  sym("progn"),
                  [sym("set!"), sym("pg"), [sym("sys"), sym("mmap"), 0n, sym("len"), 3n, 34n, -1n, 0n]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("pg"), 0n], [sym("u>"), sym("pg"), -4096n]],
                    [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("tok")], [sym("ret"), 0n]]
                  ],
                  [sym("memcpy"), [sym("i64->ptr"), sym("pg")], [sym("i64->ptr"), sym("a")], sym("len")],
                  [sym("call-void"), "rt_acr_madvise_inward", sym("a"), sym("b")]
                ]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("tok"), 64n]],
                [sym("i64->ptr"), sym("obj")],
                sym("h")
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tok"), 64n], sym("h")]],
                [sym("i64->ptr"), sym("b")],
                sym("tl")
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n, [sym("or"), 4096n, sym("sub")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n, 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("obj")],
                16n,
                [sym("or"), [sym("shl"), [sym("-"), sym("totb"), 16n], 8n], 16n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 16n, [sym("shl"), 1n, 57n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 24n, sym("pg")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 32n, sym("len")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 40n, sym("h")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 48n, sym("tl")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 56n, sym("totb")],
              [sym("ret"), sym("tok")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mv_drop",
      [[sym("m"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n]]],
        [
          sym("if"),
          [sym("!="), sym("pg"), 0n],
          [
            sym("sys-void"),
            sym("munmap"),
            sym("pg"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32n]
          ]
        ]
      ],
      [sym("tailcall"), "rt_w2p_msg_free", sym("m")]
    ],
    [
      sym("routine"),
      "rt_acr_mv_pin_ok",
      [[sym("pinned"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("pinned"), 0n], [sym("ret"), 1n]],
      [
        sym("if"),
        [
          sym("<="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_mv_pin_budget"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("ret"),
        [
          sym("if"),
          [
            sym(">"),
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_mv_pin_budget"]], 0n, -1n],
            0n
          ],
          1n,
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mv_old_bump",
      [[sym("sz0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("u>"), sym("sz0"), 536870912n], [sym("ret"), 0n]],
      [
        sym("let*"),
        [
          [
            sym("sz"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("sz0"), 0n], 8n, [sym("and"), [sym("+"), sym("sz0"), 7n], -8n]]
          ],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("os"), 0n],
          [
            sym("let*"),
            [
              [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
              [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("alt_s"), 1n], 0n],
              [sym("call-void"), "rt_w1s_ring_leave", 0n, 0n],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("alt_s"), 0n], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                  [sym("tc-store"), sym("old-alt-start"), 0n],
                  [sym("tc-store"), sym("old-alt-end"), 0n]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                [sym("base_sz"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 1048576n], sym("nsz"), 1048576n]],
                [sym("need_sz"), sym("i64"), [sym("and"), [sym("+"), sym("sz"), 4095n], -4096n]],
                [
                  sym("isz"),
                  sym("i64"),
                  [sym("if"), [sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                ]
              ],
              [sym("if"), [sym("=="), [sym("call"), "rt_w1s_old_try_init", sym("isz")], 0n], [sym("ret"), 0n]]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
          ],
          [
            sym("if"),
            [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("oe")],
            [
              sym("let*"),
              [
                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                [sym("os1"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                [
                  sym("used_n"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>="), sym("cur_hp"), sym("ns")]],
                    [sym("-"), sym("cur_hp"), sym("ns")],
                    0n
                  ]
                ],
                [
                  sym("old_used"),
                  sym("i64"),
                  [sym("if"), [sym("u>="), sym("ob"), sym("os1")], [sym("-"), sym("ob"), sym("os1")], 0n]
                ],
                [
                  sym("need0"),
                  sym("i64"),
                  [sym("+"), [sym("+"), [sym("+"), sym("old_used"), sym("used_n")], sym("sz")], 4096n]
                ],
                [sym("min_sz"), sym("i64"), [sym("and"), [sym("+"), sym("need0"), 4095n], -4096n]]
              ],
              [sym("if"), [sym("u>"), sym("min_sz"), 4294967296n], [sym("ret"), 0n]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1n], 0n],
                  [sym("u>"), sym("min_sz"), 1073741824n]
                ],
                [
                  sym("let"),
                  [[sym("pm"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("min_sz"), 3n, 34n, -1n, 0n]]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("pm"), 0n], [sym("u>"), sym("pm"), -4096n]],
                    [sym("ret"), 0n]
                  ],
                  [sym("sys-void"), sym("munmap"), sym("pm"), sym("min_sz")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
                [
                  sym("let"),
                  [
                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                    [
                      sym("sbhp"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("u>"), sym("cur_hp"), sym("sbhp")],
                    [
                      sym("let"),
                      [
                        [sym("used"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                        [
                          sym("mlft"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("u>"), sym("used"), sym("mlft")],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, 0n],
                          [sym("ret"), 0n]
                        ]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]],
                        0n,
                        [sym("-"), sym("mlft"), sym("used")]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("orig_hl"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n]
                      ]
                    ],
                    [sym("if"), [sym("!="), sym("orig_hl"), 0n], [sym("hl-set"), sym("orig_hl")]]
                  ]
                ]
              ],
              [sym("tc-store"), sym("is-major"), sym("sz")],
              [sym("call-void"), "rt_gc_entry"],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
                [
                  sym("let*"),
                  [
                    [sym("nhp"), sym("i64"), [sym("hp-get")]],
                    [sym("nhl"), sym("i64"), [sym("hl-get")]],
                    [
                      sym("mlft2"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                    ],
                    [
                      sym("avail2"),
                      sym("i64"),
                      [sym("if"), [sym("u>="), sym("nhl"), sym("nhp")], [sym("-"), sym("nhl"), sym("nhp")], 0n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("nhl")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("nhp")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("nhp")],
                  [
                    sym("if"),
                    [sym("u<"), sym("mlft2"), sym("avail2")],
                    [sym("hl-set"), [sym("+"), sym("nhp"), sym("mlft2")]]
                  ]
                ]
              ],
              [sym("set!"), sym("ob"), [sym("tc-load"), sym("old-bump")]],
              [sym("set!"), sym("oe"), [sym("tc-load"), sym("old-end")]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("tc-load"), sym("old-start")], 0n],
                  [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("oe")]
                ],
                [sym("ret"), 0n]
              ]
            ]
          ],
          [sym("tc-store"), sym("old-bump"), [sym("+"), sym("ob"), sym("sz")]],
          [
            sym("tc-store"),
            sym("gc-bytes-alloc"),
            [sym("+"), [sym("tc-load"), sym("gc-bytes-alloc")], sym("sz")]
          ],
          [sym("ret"), sym("ob")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mv_adopt",
      [[sym("m"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n]],
          [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32n]],
          [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 40n]],
          [sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 48n]],
          [sym("totb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 56n]],
          [
            sym("al"),
            sym("i64"),
            [
              sym("if"),
              [sym("u>="), sym("totb"), 4194304n],
              2097152n,
              [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]
            ]
          ],
          [sym("sz"), sym("i64"), [sym("+"), sym("totb"), sym("al")]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("pg")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("len")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n, sym("m")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n]
        ],
        [
          sym("let"),
          [[sym("p"), sym("i64"), [sym("call"), "rt_acr_mv_old_bump", sym("sz")]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]], 0n, 0n],
          [
            sym("if"),
            [sym("=="), sym("p"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_acr_mv_drop", sym("m")],
              [sym("call-void"), "rt_gc_oom"],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("q2"),
                sym("i64"),
                [
                  sym("+"),
                  sym("p"),
                  [sym("and"), [sym("-"), [sym("-"), sym("pg"), sym("h")], sym("p")], [sym("-"), sym("al"), 1n]]
                ]
              ],
              [sym("dst"), sym("i64"), [sym("+"), sym("q2"), sym("h")]],
              [sym("gap"), sym("i64"), [sym("-"), sym("q2"), sym("p")]],
              [
                sym("tail"),
                sym("i64"),
                [sym("-"), [sym("+"), sym("p"), sym("sz")], [sym("+"), sym("q2"), sym("totb")]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("gap"), 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("p")],
                0n,
                [sym("or"), [sym("shl"), sym("gap"), 8n], 16n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("tail"), 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("q2"), sym("totb")]],
                0n,
                [sym("or"), [sym("shl"), sym("tail"), 8n], 16n]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [sym("call"), "rt_acr_mv_pin_ok", [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1n]],
                      0n
                    ],
                    -22n,
                    [sym("call"), "rt_acr_sys_mremap", sym("pg"), sym("len"), sym("len"), 3n, sym("dst")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("rc"), sym("dst")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n, 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("rc"), -22n],
                      [sym("!="), sym("rc"), -1n],
                      [sym("!="), sym("rc"), -38n],
                      [sym("!="), sym("rc"), -13n]
                    ],
                    [
                      sym("let"),
                      [[sym("rr"), sym("i64"), [sym("sys"), sym("mmap"), sym("dst"), sym("len"), 3n, 1048610n, -1n, 0n]]],
                      [
                        sym("if"),
                        [sym("!="), sym("rr"), sym("dst")],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("rr"), 0n], [sym("u<="), sym("rr"), -4096n]],
                            [sym("sys-void"), sym("munmap"), sym("rr"), sym("len")]
                          ],
                          [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1n], 0n],
                            [
                              sym("call-void"),
                              "rt_w1s_ring_leave",
                              [sym("tc-load"), sym("old-start")],
                              [sym("tc-load"), sym("old-end")]
                            ]
                          ],
                          [sym("call-void"), "rt_acr_mv_drop", sym("m")],
                          [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("rc"), -12n], [sym("=="), sym("rr"), -12n]],
                            [sym("call-void"), "rt_gc_oom"],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mv_remap"]]
                          ],
                          [sym("ret"), [null]]
                        ]
                      ]
                    ]
                  ],
                  [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("pg")], sym("len")]
                ]
              ]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), sym("q2")],
              [sym("i64->ptr"), [sym("+"), sym("m"), 64n]],
              sym("h")
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("dst"), sym("len")]],
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 64n], sym("h")]],
              sym("tl")
            ],
            [sym("call-void"), "rt_acr_mv_drop", sym("m")],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("q2"), 5n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_send_move",
      [[sym("pid"), sym("val")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]
        ],
        [
          sym("let*"),
          [
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 8n]
            ],
            [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
            [
              sym("my_node"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0n]],
            [sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]], 122888n],
              0n
            ],
            [sym("call"), "rt_acr_current_actor"]
          ],
          [
            sym("let"),
            [[sym("tok"), sym("i64"), [sym("call"), "rt_acr_mv_detach", sym("msg")]]],
            [sym("if"), [sym("=="), sym("tok"), 0n], [sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]],
            [
              sym("let*"),
              [
                [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
                [sym("is_main"), sym("b1"), [sym("=="), sym("dst_local"), 1n]],
                [
                  sym("act"),
                  sym("i64"),
                  [
                    sym("if"),
                    sym("is_main"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_main_act"]], 0n],
                    [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]
                  ]
                ],
                [sym("dres"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("!="), sym("act"), 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("dres"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("tok"), 0n]],
                  [sym("if"), [sym("not"), sym("is_main")], [sym("call-void"), "rt_acr_desc_release", sym("act")]]
                ]
              ],
              [sym("if"), [sym("<="), sym("dres"), 0n], [sym("call-void"), "rt_acr_mv_drop", sym("tok")]],
              [
                sym("if"),
                [sym("=="), sym("dres"), -2n],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("<"), sym("dres"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mbox_full"]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("ret"), sym("msg")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_recv_vec_kind",
      [[sym("ms"), sym("val")], [sym("sub"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]], [sym("v"), sym("val"), [null]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wm"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("<"), sym("wm"), 0n],
          [sym("set!"), sym("v"), [sym("call"), "rt_acr_recv"]],
          [
            sym("let"),
            [[sym("r"), sym("val"), [sym("call"), "rt_acr_recv_timeout", sym("ms")]]],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("r")], 7n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mv_timeout"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("set!"),
              sym("v"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("r")], 1n]], 16n]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("vw"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("vw"), 5n]], 0n], 255n],
                sym("sub")
              ]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mv_kind"]],
              [sym("ret"), [null]]
            ]
          ],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_recv_i64_vec",
      [[sym("ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_acr_recv_vec_kind", sym("ms"), 136n]
    ],
    [
      sym("routine"),
      "rt_acr_recv_f64_vec",
      [[sym("ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_acr_recv_vec_kind", sym("ms"), 56n]
    ],
    [
      sym("routine"),
      "rt_acr_recv_slow",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let-mv"),
        [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
        [sym("call"), "rt_acr_recv_mbox_impl", -1n],
        [sym("ret"), sym("mv")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_recv",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
        [
          sym("if"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7n], 1n],
          [
            sym("let"),
            [
              [
                sym("hd"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 8n]
              ],
              [
                sym("tl"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 16n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("val->i64"), sym("hd")], 7n], 1n],
              [sym("tailcall"), "rt_w2p_err_type_val"]
            ],
            [sym("tc-store"), sym("root-stash"), sym("tl")],
            [
              sym("ret"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hd")], 1n]], 8n]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("act"), 0n],
            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
          ],
          [
            sym("progn"),
            [
              sym("let"),
              [
                [
                  sym("hw"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122960n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("hw"), 0n],
                [
                  sym("let"),
                  [[sym("word"), sym("i64"), [sym("xor"), sym("hw"), 3n]]],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122960n]], 0n, 0n],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("word"), 7n], 0n],
                    [sym("ret"), [sym("i64->val"), sym("word")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("word"), 7n], 2n],
                    [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")]]
                  ],
                  [
                    sym("ret"),
                    [sym("if"), [sym("=="), sym("word"), 6n], [sym("true")], [sym("i64->val"), sym("word")]]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n], 0n],
                [
                  sym("<="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0n]
                ]
              ],
              [
                sym("let"),
                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]]],
                [
                  sym("if"),
                  [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 1n], 0n],
                  [sym("call-void"), "rt_spin_lock", sym("mlk")]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
                  [
                    sym("progn"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                    [sym("tailcall"), "rt_acr_recv_slow"]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("iw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("iw"), 0n],
                    [
                      sym("let"),
                      [[sym("word"), sym("i64"), [sym("xor"), sym("iw"), 3n]]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, 0n],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("act")],
                        168n,
                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 1n]
                      ],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                      [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("word"), 7n], 0n],
                        [sym("ret"), [sym("i64->val"), sym("word")]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("word"), 7n], 2n],
                        [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")]]
                      ],
                      [
                        sym("ret"),
                        [sym("if"), [sym("=="), sym("word"), 6n], [sym("true")], [sym("i64->val"), sym("word")]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72n], 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("w"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("w"), 0n],
                        [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n], 64n],
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n]
                      ],
                      [
                        sym("let"),
                        [[sym("next"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, 0n]]],
                        [
                          sym("if"),
                          [sym("!="), sym("next"), 0n],
                          [
                            sym("let"),
                            [
                              [sym("nsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 24n]],
                              [sym("ntc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 32n]]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("!="), sym("nsp"), 0n], [sym("!="), sym("ntc"), 0n]],
                              [
                                sym("let"),
                                [[sym("streak"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122896n]], 0n, sym("w")],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 4n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("next")], 16n, 1n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122912n]], 0n, 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122928n]], 0n, 0n],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("next")], 192n], 2n],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122880n]], 0n, 0n]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n, sym("next")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n, sym("act")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n, [sym("+"), sym("streak"), 1n]],
                                [sym("call-void"), "rt_acr_ctx_switch", [sym("+"), sym("act"), 24n], sym("nsp"), sym("ntc")],
                                [
                                  sym("let*"),
                                  [
                                    [sym("tc2"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [
                                      sym("w2"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 122896n]], 0n]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), sym("w2"), 0n],
                                    [
                                      sym("let"),
                                      [[sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96n]]],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("prev"), 0n],
                                        [
                                          sym("progn"),
                                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96n, 0n],
                                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 64n, 0n]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("hw2"),
                                          sym("i64"),
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 122960n]], 0n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("hw2"), 0n],
                                        [
                                          sym("let"),
                                          [[sym("word2"), sym("i64"), [sym("xor"), sym("hw2"), 3n]]],
                                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 122960n]], 0n, 0n],
                                          [
                                            sym("if"),
                                            [sym("=="), [sym("and"), sym("word2"), 7n], 0n],
                                            [sym("ret"), [sym("i64->val"), sym("word2")]]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("=="), [sym("and"), sym("word2"), 7n], 2n],
                                            [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word2")]]
                                          ],
                                          [
                                            sym("ret"),
                                            [sym("if"), [sym("=="), sym("word2"), 6n], [sym("true")], [sym("i64->val"), sym("word2")]]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ],
                                [sym("tailcall"), "rt_acr_recv_slow"]
                              ],
                              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, sym("next")]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_acr_recv_slow"]
    ],
    [
      sym("routine"),
      "rt_acr_recv_timeout",
      [[sym("ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wm"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
          [
            sym("if"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7n], 1n],
            [
              sym("let*"),
              [
                [
                  sym("env"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 8n]
                ],
                [
                  sym("tl"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 16n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("env")], 7n], 1n],
                [sym("tailcall"), "rt_w2p_err_type_val"]
              ],
              [sym("tc-store"), sym("root-stash"), sym("tl")],
              [
                sym("let*"),
                [
                  [
                    sym("hd"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("env")], 1n]], 8n]
                  ],
                  [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]]]
                ],
                [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("hd")]]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("m"), sym("i64"), [sym("sar"), sym("wm"), 3n]],
            [sym("mc"), sym("i64"), [sym("if"), [sym(">"), sym("m"), 4611686018427n], 4611686018427n, sym("m")]],
            [sym("dl"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym(">"), sym("m"), 0n],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122888n]], 0n],
                0n
              ],
              [sym("set!"), sym("dl"), [sym("-"), -2n, [sym("*"), sym("mc"), 1000000n]]],
              [
                sym("let-mv"),
                [[sym("mv0"), sym("val")], [sym("ok0"), sym("i64")]],
                [sym("call"), "rt_acr_recv_mbox_impl", 0n],
                [sym("if"), [sym("!="), sym("ok0"), 0n], [sym("tailcall"), "rt_acr_ok_cons", sym("mv0")]],
                [
                  sym("let"),
                  [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                  [
                    sym("if"),
                    [sym(">="), sym("now"), 0n],
                    [
                      sym("set!"),
                      sym("dl"),
                      [sym("call"), "rt_acr_dl_after", sym("now"), [sym("*"), sym("mc"), 1000000n]]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let-mv"),
            [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
            [sym("call"), "rt_acr_recv_mbox_impl", sym("dl")],
            [sym("if"), [sym("=="), sym("ok"), 0n], [sym("ret"), [null]]],
            [sym("tailcall"), "rt_acr_ok_cons", sym("mv")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ok_cons",
      [[sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("msg_keep"), sym("val"), sym("msg")],
          [
            sym("ok_w"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_ok"]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("ok_w"), 0n],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("ok_w"),
              [sym("val->i64"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("ok_w"), 7n], 3n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_ok"]], 0n, sym("ok_w")]
            ]
          ]
        ],
        [sym("ret"), [sym("call"), "rt_b_cons", [sym("i64->val"), sym("ok_w")], sym("msg_keep")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_recv_mbox_raw",
      [[sym("dl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dl")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wd"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let-mv"),
          [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
          [
            sym("call"),
            "rt_acr_recv_mbox_impl",
            [sym("if"), [sym("<"), sym("wd"), 0n], -1n, [sym("sar"), sym("wd"), 3n]]
          ],
          [sym("if"), [sym("=="), sym("ok"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [
              [sym("mv_keep"), sym("val"), sym("mv")],
              [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]]]
            ],
            [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_monitor",
      [[sym("pid"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
            0n
          ],
          [sym("call-void"), "rt_w2p_enter_multicore"]
        ],
        [
          sym("let*"),
          [
            [sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]],
            [
              sym("self_act0"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122888n]], 0n]
            ],
            [
              sym("self_act"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("self_act0"), 0n],
                sym("self_act0"),
                [sym("call"), "rt_acr_current_actor"]
              ]
            ],
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pid")], 5n]], 8n]
            ],
            [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
            [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
            [
              sym("my_node"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0n]],
            [
              sym("progn"),
              [
                sym("let*"),
                [
                  [
                    sym("cur_w"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122896n]], 0n]
                  ],
                  [
                    sym("cached"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("!="), sym("cur_w"), 0n],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104n],
                      0n
                    ]
                  ],
                  [
                    sym("cache_hit"),
                    sym("b1"),
                    [
                      sym("and"),
                      [sym("!="), sym("cached"), 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 112n], sym("dst_local")],
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cached")], 88n], 0n]
                    ]
                  ],
                  [
                    sym("target"),
                    sym("i64"),
                    [sym("if"), sym("cache_hit"), sym("cached"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("target"), 0n],
                  [
                    sym("let"),
                    [
                      [sym("mlk"), sym("i64"), [sym("+"), sym("target"), 64n]],
                      [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0n]],
                      [sym("spill"), sym("i64"), 0n]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("mlk")],
                    [
                      sym("if"),
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n], 0n],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 240n], 0n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 240n, sym("wid")],
                          [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                          [
                            sym("if"),
                            [sym("not"), sym("cache_hit")],
                            [sym("call-void"), "rt_acr_desc_release", sym("target")]
                          ],
                          [sym("ret"), [sym("true")]]
                        ],
                        [sym("set!"), sym("spill"), 1n]
                      ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                    [
                      sym("if"),
                      [sym("!="), sym("spill"), 0n],
                      [
                        sym("let"),
                        [[sym("mn"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]]],
                        [
                          sym("if"),
                          [sym("=="), sym("mn"), 0n],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym("not"), sym("cache_hit")],
                              [sym("call-void"), "rt_acr_desc_release", sym("target")]
                            ],
                            [sym("call-void"), "rt_gc_oom"],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                        [
                          sym("if"),
                          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n], 0n],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mn")], 0n, sym("wid")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("mn")],
                              8n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 96n]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 96n, sym("mn")],
                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            [
                              sym("if"),
                              [sym("not"), sym("cache_hit")],
                              [sym("call-void"), "rt_acr_desc_release", sym("target")]
                            ],
                            [sym("ret"), [sym("true")]]
                          ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        [sym("call-void"), "rt_w2p_mon_free", sym("mn")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("not"), sym("cache_hit")],
                      [sym("call-void"), "rt_acr_desc_release", sym("target")]
                    ]
                  ]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("pid_keep"), sym("val"), sym("pid")],
                  [sym("np"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_noproc"]]],
                  [sym("dn"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_down"]]],
                  [sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", sym("np"), [null]]],
                  [sym("tail2"), sym("val"), [sym("call"), "rt_b_cons", sym("pid_keep"), sym("tail1")]],
                  [sym("msg_val"), sym("val"), [sym("call"), "rt_b_cons", sym("dn"), sym("tail2")]],
                  [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg_val"), 0n]]
                ],
                [
                  sym("if"),
                  [sym("<="), [sym("call"), "rt_acr_deliver_msg", sym("self_act"), sym("enc"), 0n], 0n],
                  [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                ],
                [sym("ret"), [sym("true")]]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("my_lid"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0n], 4294967295n]
              ],
              [
                sym("ref"),
                sym("i64"),
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rmon_next_ref"]], 0n, 1n]
              ],
              [sym("peer"), sym("i64"), [sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("peer"), 0n],
                [sym("<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], 0n]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_deliver_rmon_down", sym("self_act"), sym("ref"), sym("raw_pid"), 3n],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("ref"), 3n]]]
              ]
            ],
            [sym("call-void"), "rt_acr_reactor_ensure"],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_acr_node_send_mon_req",
                    sym("raw_pid"),
                    sym("dst_node"),
                    sym("peer"),
                    sym("my_node"),
                    sym("my_lid"),
                    sym("ref")
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("<"), sym("rc"), 0n],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("=="), sym("rc"), 0n],
                [sym("call-void"), "rt_acr_deliver_rmon_down", sym("self_act"), sym("ref"), sym("raw_pid"), 3n]
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("ref"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_lib_shutdown",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("let"),
        [[sym("bk"), sym("i64"), [sym("sym-addr"), "rt_peer_buckets"]], [sym("b"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("b"), 256n],
          [
            sym("if"),
            [
              sym("!="),
              [
                sym("load-acq"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("bk"), [sym("shl"), sym("b"), 3n]]],
                0n
              ],
              0n
            ],
            [sym("ret"), -1n]
          ],
          [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
        ]
      ],
      [sym("tailcall"), "rt_lib_shutdown"]
    ]
  ];
}

/** Return the complete list of trusted Alien-S v2 (data ...) and (routine ...) forms for the ACR runtime. */
export function xaAcrRtForms(): unknown {
  return xaAcrRtConcat([
    xaAcrRtDataForms(),
    xaAcrLinksDataForms(),
    xaAcrRtCoreRoutines(),
    xaAcrRtSchedRoutines(),
    xaAcrRtAbiRoutines(),
    xaAcrLinksRoutines()
  ]);
}

/** Return the exact signature allowlist matching every (routine ...) in xa-acr-rt-forms. */
export function xaAcrRtExpectedSigs(): unknown {
  return xaAppendFast(
    [
      ["rt_acr_parse_env_u64", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_parse_sim_seed", null, ["i64"]],
      ["rt_acr_sim_rand", null, ["i64"]],
      ["rt_acr_scrub_qwords", ["i64", "i64"], null],
      ["rt_acr_scrub_tc", ["i64"], null],
      ["rt_acr_tc_ffi_release", ["i64"], null],
      ["rt_acr_slab_cold_push_locked", ["i64"], null],
      ["rt_acr_slab_cold_pop_locked", null, ["i64"]],
      ["rt_acr_alloc_actor_region", null, ["i64", "i64", "i64", "i64"]],
      ["rt_acr_free_actor_region", ["i64", "i64", "i64", "i64", "i64"], null],
      ["rt_acr_slab_warm_add_locked", ["i64"], null],
      ["rt_acr_slab_detach_excess", ["i64", "i64", "i64"], ["i64"]],
      ["rt_acr_slab_reclaim_yield", ["i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_slab_reclaim_idle", ["i64", "i64", "i64"], null],
      ["rt_acr_tc_get", null, ["i64"]],
      ["rt_acr_tc_alloc", null, ["i64"]],
      ["rt_acr_madvise_pages", ["i64", "i64", "i64"], null],
      ["rt_acr_madvise_inward", ["i64", "i64"], null],
      ["rt_acr_tc_drop_cold_pages", ["i64"], null],
      ["rt_acr_tc_put", ["i64"], null],
      ["rt_acr_tc_fresh", null, ["i64"]],
      ["rt_acr_fn_needs_tc", ["val"], ["i64"]],
      ["rt_acr_tc_clean", ["i64"], ["i64"]],
      ["rt_acr_tc_snapshot", ["i64", "i64", "i64"], null],
      ["rt_acr_cblk_alloc", ["i64"], ["i64"]],
      ["rt_acr_cblk_shrink", ["i64", "i64"], null],
      ["rt_acr_cblk_free", ["i64"], null],
      ["rt_acr_nz_range", ["i64", "i64"], ["i64"]],
      ["rt_acr_snap_nnz", ["i64"], ["i64"]],
      ["rt_acr_spk_pack", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_spk_unpack", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_snap_sparse", ["i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_stk_detach", ["i64", "i64", "i64"], ["i64"]],
      ["rt_acr_snap_word", ["i64", "i64"], ["i64"]],
      ["rt_acr_stk_drop", ["i64"], null],
      ["rt_acr_stk_attach", ["i64"], ["i64"]],
      ["rt_acr_glob_pop", ["i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_sarg_try_inline", ["val"], ["i64", "i64", "i64"]],
      ["rt_acr_sarg_compact", ["i64"], ["i64"]],
      ["rt_acr_sarg_free", ["i64"], null],
      ["rt_acr_mag_slot", ["i64"], ["i64"]],
      ["rt_acr_mag_pop", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_mag_push", ["i64", "i64", "i64", "i64", "i64", "i64"], null],
      ["rt_acr_desc_alloc", null, ["i64"]],
      ["rt_acr_desc_recycle", ["i64"], null],
      ["rt_acr_tbl_ensure", null, ["i64"]],
      ["rt_acr_tbl_insert", ["i64"], null],
      ["rt_acr_tbl_lookup", ["i64"], ["i64"]],
      ["rt_acr_tbl_unlink", ["i64"], null],
      ["rt_acr_theap_up", ["i64", "i64", "i64", "i64"], null],
      ["rt_acr_theap_down", ["i64", "i64", "i64", "i64"], null],
      ["rt_acr_theap_delete", ["i64", "i64"], null],
      ["rt_acr_timer_insert_locked", ["i64", "i64", "i64"], ["i64"]],
      ["rt_acr_timer_update_locked", ["i64", "i64", "i64"], null],
      ["rt_acr_timer_remove_locked", ["i64", "i64"], null],
      ["rt_acr_runq_push_locked", ["i64", "i64"], null],
      ["rt_acr_runq_dec_locked", ["i64", "i64"], null],
      ["rt_acr_pop_ready", ["i64"], ["i64"]],
      ["rt_acr_wake_sleeping_peer", ["i64"], null],
      ["rt_acr_wake_sleeping_peer_io", ["i64"], null],
      ["rt_acr_signal_sleeping_peer", ["i64"], null],
      ["rt_acr_peer_runnext_locked", ["i64"], ["i64"]],
      ["rt_acr_rn_tag", ["i64"], ["i64"]],
      ["rt_acr_try_steal", ["i64"], ["i64"]],
      ["rt_acr_no_thp_main", null, null],
      ["rt_acr_ensure_main", null, ["i64"]],
      ["rt_acr_current_actor", null, ["i64"]],
      ["rt_acr_claim_worker_wake_ex", ["i64"], ["i64"]],
      ["rt_acr_claim_worker_wake", ["i64"], ["i64"]],
      ["rt_acr_reactor_shard_has_waiters", ["i64"], ["i64"]],
      ["rt_acr_reactor_kick_worker", ["i64"], null],
      ["rt_acr_signal_worker", ["i64", "i64"], null],
      ["rt_acr_wake_local_io", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_wake_batch_on_worker", ["i64", "i64", "i64"], ["i64"]],
      ["rt_acr_pool_pop", ["i64", "i64"], ["i64", "i64", "i64", "i64"]],
      ["rt_acr_init_tc", ["i64", "i64", "i64", "i64"], ["i64"]],
      ["rt_acr_deliver_msg", ["i64", "i64", "i64"], ["i64"]],
      ["rt_acr_finish_handoff", null, null],
      ["rt_acr_try_recv_handoff", ["i64"], ["i64"]],
      ["rt_acr_decode_local_down", ["i64"], ["val"]],
      ["rt_acr_deliver_local_down", ["i64", "i64", "i64", "i64"], null],
      ["rt_acr_reap_actor", ["i64", "i64", "i64"], null],
      ["rt_acr_slot_oom", ["i64", "i64"], null],
      ["rt_acr_worker_entry", ["i64"], null],
      ["rt_acr_sim_release", null, null],
      ["rt_acr_park_wait_io", ["i64"], null],
      ["rt_acr_wake_from_io", ["i64"], null],
      ["rt_acr_probe_fsgsbase", null, ["i64"]],
      ["rt_acr_probe_pagesz", null, ["i64"]],
      ["rt_acr_ensure_sched", null, null],
      ["rt_acr_reclaim_heap_keep_rb", ["i64"], null],
      ["rt_acr_actor_catch", ["val"], null],
      ["rt_acr_apply_list_entry", null, ["val"]],
      ["rt_acr_actor_entry", null, null],
      ["rt_acr_actor_finish", ["i64"], null],
      ["rt_acr_poll_slow", null, null],
      ["rt_acr_park_evac", null, null],
      ["rt_acr_park_restore", null, null],
      ["rt_acr_clock_now", ["i64"], ["i64"]],
      ["rt_acr_dl_after", ["i64", "i64"], ["i64"]],
      ["rt_acr_park_timer_locked", ["i64", "i64", "i64"], ["i64"]],
      ["rt_acr_park_key", ["i64"], ["i64"]],
      ["rt_acr_arm_pending_locked", ["i64", "i64", "i64", "i64"], ["i64", "i64"]],
      ["rt_acr_recv_mbox_impl", ["i64"], ["val", "i64"]],
      ["rt_acr_self", null, ["val"]],
      ["rt_acr_spawn", ["val", "val"], ["val"]],
      ["rt_acr_send", ["val", "val"], ["val"]],
      ["rt_acr_mv_detach", ["val"], ["i64"]],
      ["rt_acr_mv_drop", ["i64"], null],
      ["rt_acr_mv_pin_ok", ["i64"], ["i64"]],
      ["rt_acr_mv_old_bump", ["i64"], ["i64"]],
      ["rt_acr_mv_adopt", ["i64"], ["val"]],
      ["rt_acr_send_move", ["val", "val"], ["val"]],
      ["rt_acr_recv_vec_kind", ["val", "i64"], ["val"]],
      ["rt_acr_recv_i64_vec", ["val"], ["val"]],
      ["rt_acr_recv_f64_vec", ["val"], ["val"]],
      ["rt_acr_recv_slow", null, ["val"]],
      ["rt_acr_recv", null, ["val"]],
      ["rt_acr_recv_timeout", ["val"], ["val"]],
      ["rt_acr_ok_cons", ["val"], ["val"]],
      ["rt_acr_recv_mbox_raw", ["val"], ["val"]],
      ["rt_acr_monitor", ["val"], ["val"]],
      ["rt_acr_lib_shutdown", null, ["i64"]]
    ],
    xaAcrLinksExpectedSigs()
  );
}

/** Construct the checked 9-tuple runtime manifest for the ACR M:N green-actor runtime. */
export function xaAcrRtManifest(): unknown {
  return xaAcrMkManifest(
    "xa_acr_runtime",
    xaAcrRtForms(),
    xaAcrRtExpectedSigs(),
    null,
    xaAcrRtAsmIr(),
    xaAcrRtAsmRoots(),
    xaAcrRtDataIr(),
    xaAcrRtDataLabels(),
    xaAcrRtRelocTargets()
  );
}

/** Extend fn-lbl-map with first-class ACR builtin closure mappings (__acr_b_*). */
export function xaAcrRtBcloFnLbls(fnLblMap: unknown): unknown {
  const __th_1 = fnLblMap;
  const __th_2 = xaSbPut("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0n], __th_1);
  const __th_3 = xaSbPut("__acr_b_spawn", ["rt_acr_spawn", "rt_acr_clo_spawn", 2n], __th_2);
  const __th_4 = xaSbPut("__acr_b_send", ["rt_acr_send", "rt_acr_clo_send", 2n], __th_3);
  const __th_5 = xaSbPut("__acr_b_recv", ["rt_acr_recv", "rt_acr_clo_recv", 0n], __th_4);
  const __th_6 = xaSbPut("__acr_b_recv_timeout", ["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1n], __th_5);
  const __th_7 = xaSbPut("__acr_b_recv_mbox_raw", ["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1n], __th_6);
  return xaSbPut("__acr_b_monitor", ["rt_acr_monitor", "rt_acr_clo_monitor", 1n], __th_7);
}

/**
 * Verify ACR runtime manifest validation, bclo map entries, live Alien-S v2 lowering,
 * handwritten ASM root signature checking, and stock privileged AIR verification.
 */
export function xaAcrSelftestRuntime(): unknown {
  const man = xaAcrRtManifest();
  const vr = xaAcrValidateManifest(man);
  if ((!al_truthy(xaAcrOkP(vr)))) {
    throw new Error(("acr-runtime-selftest: manifest validation failed: " + tail(vr)));
  } else {
    const vv = tail(vr);
    const optData = nth(0n, vv);
    const optRforms = nth(1n, vv);
    const optSigs = nth(2n, vv);
    const bmap = xaAcrRtBcloFnLbls(new Map());
    const bSelf = xaSbGet("__acr_b_self", bmap);
    const bSpawn = xaSbGet("__acr_b_spawn", bmap);
    const bMon = xaSbGet("__acr_b_monitor", bmap);
    if ((!(al_equal(tail(bSelf), ["rt_acr_self", "rt_acr_clo_self", 0n]) &&
      al_equal(tail(bSpawn), ["rt_acr_spawn", "rt_acr_clo_spawn", 2n]) &&
      al_equal(tail(bMon), ["rt_acr_monitor", "rt_acr_clo_monitor", 1n]) &&
      (xaAcrRtStockAsmRefs() === null)))) {
      throw new Error("acr-runtime-selftest: bclo-fn-lbls or stock-asm-refs mismatch");
    } else {
      const stockRaw = xaAirRtFullRawAndLblMap();
      const mergedSigs = (() => {
        const __th_1 = xaAcrMergeMap(optSigs, nth(2n, stockRaw));
        const __th_2 = xaSbPut("rt_acr_reactor_ensure", null, __th_1);
        const __th_3 = xaSbPut("rt_acr_reactor_poll_shard", null, __th_2);
        const __th_4 = xaSbPut("rt_acr_reactor_steal_poll_peers", null, __th_3);
        const __th_5 = xaSbPut("rt_acr_node_send_remote", ["val"], __th_4);
        const __th_6 = xaSbPut("rt_acr_node_send_mon_req", ["i64"], __th_5);
        const __th_7 = xaSbPut("rt_acr_node_send_down_async", null, __th_6);
        return xaSbPut("rt_acr_node_send_demon_async", null, __th_7);
      })();
      const optFns0 = xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs);
      const optFns = xaAirLFixEffectsOpts(optFns0, true);
      const asmOk = xaAcrCheckAsmCalls(optFns, xaAcrManAsmRoots(man));
      const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
      const ver = xaAirVerifyModOpts(optLmod, true);
      if ((nth(0n, ver) === null)) {
        throw new Error(("acr-runtime-selftest: AIR verify failed: " + xaBeX64JoinErrs(nth(1n, ver))));
      } else {
        return ("acr-runtime-selftest ok (" + al_str(xaListLen(optFns)) + " routines, " + al_str(xaListLen(xaAcrManAsmRoots(man))) + " asm roots, " + al_str(xaListLen(xaAcrManDataLabels(man))) + " data labels, AIR verified)");
      }
    }
  }
}

