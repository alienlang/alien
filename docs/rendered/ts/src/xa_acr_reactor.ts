// [Alien pure view (ts) | 42 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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

/** Tail-recursively reverse-prepend elements of rxs onto acc. */
// local
function xaAcrReactorRevPrepend(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaAcrReactorRevPrepend(tail(rxs), cons(head(rxs), acc));
  }
}

/** Tail-recursively fold a list of form groups into a single reversed accumulator. */
// local
function xaAcrReactorConcatRev(groups: unknown, acc: unknown): unknown {
  if ((groups === null)) {
    return acc;
  } else {
    return xaAcrReactorConcatRev(tail(groups), xaAcrReactorRevPrepend(head(groups), acc));
  }
}

/** Flatten a list of Alien-S v2 form groups preserving declaration order. */
// local
function xaAcrReactorConcat(groups: unknown): unknown {
  return reverse(xaAcrReactorConcatRev(groups, null));
}

/** Emit forward normalized static .data IR for reactor state, 8 unix-* closures, and 2 node closures. */
export function xaAcrReactorDataIr(): unknown {
  return reverse(
    (() => {
      const __th_1 = xaAsm(
        null,
        align8(),
        label("acr_reactor_inited"),
        quadData(0n),
        label("acr_reactor_init_lock"),
        quadData(0n),
        label("acr_reactor_nshards"),
        quadData(0n),
        label("acr_reactor_shard_base"),
        quadData(0n),
        label("acr_reactor_fdst"),
        quadData(0n),
        label("acr_reactor_rspin"),
        quadData(0n),
        label("acr_reactor_k2n"),
        quadData(0n),
        label("acr_reactor_no_pwait2"),
        quadData(0n),
        label("acr_reactor_home_rr"),
        quadData(0n),
        label("acr_tcp_fd_lock"),
        quadData(0n),
        label("acr_tcp_fd_locks"),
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
        label("acr_tcp_fd_tbl"),
        quadData(0n),
        label("acr_node_listen_claimed"),
        quadData(0n),
        label("acr_ctrl_inited"),
        quadData(0n),
        label("acr_ctrl_init_lock"),
        quadData(0n),
        label("acr_ctrl_q_lock"),
        quadData(0n),
        label("acr_ctrl_q_head"),
        quadData(0n),
        label("acr_ctrl_q_tail"),
        quadData(0n),
        label("acr_ctrl_q_futex"),
        quadData(0n),
        label("acr_ctrl_q_len"),
        quadData(0n),
        label("acr_ctrl_fl_lock"),
        quadData(0n),
        label("acr_ctrl_fl_head"),
        quadData(0n)
      );
      const __th_2 = xaRtDataBclo("rt_acr_clo_unix_listen", "rt_acr_unix_listen", 1n, __th_1);
      const __th_3 = xaRtDataBclo("rt_acr_clo_unix_connect", "rt_acr_unix_connect", 1n, __th_2);
      const __th_4 = xaRtDataBclo("rt_acr_clo_unix_accept", "rt_acr_unix_accept", 1n, __th_3);
      const __th_5 = xaRtDataBclo("rt_acr_clo_unix_read_line", "rt_acr_unix_read_line", 1n, __th_4);
      const __th_6 = xaRtDataBclo("rt_acr_clo_unix_read_line_bounded", "rt_acr_unix_read_line_bounded", 3n, __th_5);
      const __th_7 = xaRtDataBclo("rt_acr_clo_unix_write", "rt_acr_unix_write", 2n, __th_6);
      const __th_8 = xaRtDataBclo("rt_acr_clo_unix_write_bounded", "rt_acr_unix_write_bounded", 3n, __th_7);
      const __th_9 = xaRtDataBclo("rt_acr_clo_unix_close", "rt_acr_unix_close", 1n, __th_8);
      const __th_10 = xaRtDataBclo("rt_acr_clo_node_listen", "rt_acr_node_listen", 2n, __th_9);
      return xaRtDataBclo("rt_acr_clo_node_connect", "rt_acr_node_connect", 3n, __th_10);
    })()
  );
}

/** Return the exact list of static .data labels defined by xa-acr-reactor-data-ir. */
export function xaAcrReactorDataLabels(): unknown {
  return [
    "acr_reactor_inited",
    "acr_reactor_init_lock",
    "acr_reactor_nshards",
    "acr_reactor_shard_base",
    "acr_reactor_fdst",
    "acr_reactor_rspin",
    "acr_reactor_k2n",
    "acr_reactor_no_pwait2",
    "acr_reactor_home_rr",
    "acr_tcp_fd_lock",
    "acr_tcp_fd_locks",
    "acr_tcp_fd_tbl",
    "acr_node_listen_claimed",
    "acr_ctrl_inited",
    "acr_ctrl_init_lock",
    "acr_ctrl_q_lock",
    "acr_ctrl_q_head",
    "acr_ctrl_q_tail",
    "acr_ctrl_q_futex",
    "acr_ctrl_q_len",
    "acr_ctrl_fl_lock",
    "acr_ctrl_fl_head",
    "rt_acr_clo_unix_listen",
    "rt_acr_clo_unix_connect",
    "rt_acr_clo_unix_accept",
    "rt_acr_clo_unix_read_line",
    "rt_acr_clo_unix_read_line_bounded",
    "rt_acr_clo_unix_write",
    "rt_acr_clo_unix_write_bounded",
    "rt_acr_clo_unix_close",
    "rt_acr_clo_node_listen",
    "rt_acr_clo_node_connect"
  ];
}

/** Append uring-only state after the existing runtime data to preserve hot epoll offsets. */
export function xaAcrUringDataIr(): unknown {
  return reverse(xaAsm(null, label("acr_uring_eexist"), quadData(0n)));
}

/** Declare the trailing uring-only data for manifest validation. */
export function xaAcrUringDataLabels(): unknown {
  return ["acr_uring_eexist"];
}

/**
 * Split the uring-only suffix from the normalized manifest so emitters can place it
 * after user data without shifting any pre-existing .data symbol.
 */
export function xaAcrUringSplitData(xs: unknown): unknown {
  const rev = reverse(xs);
  const tailIr = xaNormInsts(xaAcrUringDataIr());
  if ((pairp(rev) &&
    pairp(tail(rev)) &&
    al_equal(head(rev), head(tail(tailIr))) &&
    al_equal(head(tail(rev)), head(tailIr)))) {
    return cons(reverse(tail(tail(rev))), cons([xaOpId("align8")], tailIr));
  } else {
    throw new Error("acr-compile: missing uring data suffix");
  }
}

/** Return the exact quad-label relocation targets referenced by xa-acr-reactor-data-ir. */
export function xaAcrReactorRelocTargets(): unknown {
  return [
    "rt_acr_unix_listen",
    "rt_acr_unix_connect",
    "rt_acr_unix_accept",
    "rt_acr_unix_read_line",
    "rt_acr_unix_read_line_bounded",
    "rt_acr_unix_write",
    "rt_acr_unix_write_bounded",
    "rt_acr_unix_close",
    "rt_acr_node_listen",
    "rt_acr_node_connect"
  ];
}

/**
 * Emit forward normalized x86-64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
 * Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_pwait=281, eventfd2=290, getsockname=51,
 * sendmsg=46, sendfile=40, splice=275, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
 * SysV 4th arg is rcx (reg 1); Linux syscall ABI expects 4th arg in r10 (reg 10), 5th in r8, 6th in r9.
 */
export function xaAcrReactorX64AsmIr(): unknown {
  return reverse(
    xaAsm(
      null,
      label("rt_acr_sys_epoll_create1"),
      movRi(0n, 291n),
      syscall(),
      ret(),
      label("rt_acr_sys_epoll_ctl"),
      movRr(10n, 1n),
      movRi(0n, 233n),
      syscall(),
      ret(),
      label("rt_acr_sys_epoll_pwait"),
      movRr(10n, 1n),
      movRi(0n, 281n),
      syscall(),
      ret(),
      label("rt_acr_sys_eventfd2"),
      movRi(0n, 290n),
      syscall(),
      ret(),
      label("rt_acr_sys_getsockname"),
      movRi(0n, 51n),
      syscall(),
      ret(),
      label("rt_acr_sys_sendmsg"),
      movRi(0n, 46n),
      syscall(),
      ret(),
      label("rt_acr_sys_sendfile"),
      movRr(10n, 1n),
      movRi(0n, 40n),
      syscall(),
      ret(),
      label("rt_acr_sys_splice"),
      movRr(10n, 1n),
      movRi(0n, 275n),
      syscall(),
      ret(),
      label("rt_acr_sys_io_uring_setup"),
      movRi(0n, 425n),
      syscall(),
      ret(),
      label("rt_acr_sys_io_uring_enter"),
      movRr(10n, 1n),
      movRi(0n, 426n),
      syscall(),
      ret(),
      label("rt_acr_sys_io_uring_register"),
      movRr(10n, 1n),
      movRi(0n, 427n),
      syscall(),
      ret(),
      label("rt_acr_sys_epoll_pwait2"),
      movRr(10n, 1n),
      movRi(0n, 441n),
      syscall(),
      ret()
    )
  );
}

/**
 * Emit forward AArch64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
 * Linux AArch64 numbers: epoll_create1=20, epoll_ctl=21, epoll_pwait=22, eventfd2=19, getsockname=204,
 * sendmsg=211, sendfile=71, splice=76, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
 * On AArch64 Linux syscall ABI, arguments 0..5 are already in x0..x5.
 */
export function xaAcrReactorA64AsmIr(): unknown {
  return [
    [sym("lbl"), "rt_acr_sys_epoll_create1"],
    [sym("movz"), 8n, 20n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_epoll_ctl"],
    [sym("movz"), 8n, 21n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_epoll_pwait"],
    [sym("movz"), 8n, 22n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_eventfd2"],
    [sym("movz"), 8n, 19n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_getsockname"],
    [sym("movz"), 8n, 204n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_sendmsg"],
    [sym("movz"), 8n, 211n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_sendfile"],
    [sym("movz"), 8n, 71n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_splice"],
    [sym("movz"), 8n, 76n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_io_uring_setup"],
    [sym("movz"), 8n, 425n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_io_uring_enter"],
    [sym("movz"), 8n, 426n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_io_uring_register"],
    [sym("movz"), 8n, 427n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "rt_acr_sys_epoll_pwait2"],
    [sym("movz"), 8n, 441n, 0n],
    [sym("svc"), 0n],
    [sym("ret")]
  ];
}

/**
 * True for the raw syscall stubs Android app seccomp policy kills with SIGSYS (io_uring setup/enter/register on every
 * release, epoll_pwait2 before Android 15); Android objects replace their bodies with an -ENOSYS return.
 */
export function xaAcrAndroidBlockedStubP(lbl: unknown): unknown {
  return (
    al_equal(lbl, "rt_acr_sys_io_uring_setup") ||
    (
      al_equal(lbl, "rt_acr_sys_io_uring_enter") ||
      (al_equal(lbl, "rt_acr_sys_io_uring_register") || al_equal(lbl, "rt_acr_sys_epoll_pwait2"))
    )
  );
}

/** Drop normalized x86-64 IR up to and including the next ret (op 21). */
// local
function xaAcrX64DropToRet(ir: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if ((head(head(ir)) === 21n)) {
    return tail(ir);
  } else {
    return xaAcrX64DropToRet(tail(ir));
  }
}

/** Rewrite Android-blocked x86-64 stubs in normalized IR to `mov rax, -38; ret` (zero blocked syscall instructions). */
// local
function xaAcrX64AndroidStubLoop(ir: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else if (((head(head(ir)) === 0n) && al_truthy(xaAcrAndroidBlockedStubP(nth(1n, head(ir)))))) {
    return xaAcrX64AndroidStubLoop(xaAcrX64DropToRet(tail(ir)), cons([21n], cons([4n, 0n, -38n], cons(head(ir), acc))));
  } else {
    return xaAcrX64AndroidStubLoop(tail(ir), cons(head(ir), acc));
  }
}

/** x86-64 reactor syscall stubs for x86-64 Android: io_uring and epoll_pwait2 return -ENOSYS without a syscall. */
export function xaAcrReactorX64AsmIrAndroid(): unknown {
  return xaAcrX64AndroidStubLoop(xaAcrReactorX64AsmIr(), null);
}

/** Drop AArch64 ASM IR up to and including the next (ret). */
// local
function xaAcrA64DropToRet(ir: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_equal(head(ir), [sym("ret")])) {
    return tail(ir);
  } else {
    return xaAcrA64DropToRet(tail(ir));
  }
}

/** Rewrite Android-blocked AArch64 stubs to `movn x0, #37; ret` (-ENOSYS, zero blocked svc instructions). */
// local
function xaAcrA64AndroidStubLoop(ir: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else if ((al_eq(head(head(ir)), sym("lbl")) && al_truthy(xaAcrAndroidBlockedStubP(nth(1n, head(ir)))))) {
    return xaAcrA64AndroidStubLoop(xaAcrA64DropToRet(tail(ir)), cons([sym("ret")], cons([sym("movn"), 0n, 37n, 0n], cons(head(ir), acc))));
  } else {
    return xaAcrA64AndroidStubLoop(tail(ir), cons(head(ir), acc));
  }
}

/** AArch64 reactor syscall stubs for aarch64-linux-android: io_uring and epoll_pwait2 return -ENOSYS without an svc. */
export function xaAcrReactorA64AsmIrAndroid(): unknown {
  return xaAcrA64AndroidStubLoop(xaAcrReactorA64AsmIr(), null);
}

/** Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls. */
export function xaAcrReactorAsmRoots(): unknown {
  return [
    ["rt_acr_sys_epoll_create1", ["i64"], ["i64"]],
    ["rt_acr_sys_epoll_ctl", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_epoll_pwait", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_eventfd2", ["i64", "i64"], ["i64"]],
    ["rt_acr_sys_getsockname", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_sendmsg", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_sendfile", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_splice", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_io_uring_setup", ["i64", "i64"], ["i64"]],
    ["rt_acr_sys_io_uring_enter", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_io_uring_register", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_epoll_pwait2", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]]
  ];
}

/** Return static AIR (data ...) forms for reactor empty string, localhost, and fatal error message. */
// local
function xaAcrReactorDataForms(): unknown {
  return [
    [sym("data"), "acr_d_reactor_empty", "string", ""],
    [sym("data"), "acr_d_reactor_localhost", "raw", "localhost"],
    [sym("data"), "acr_d_msg_reactor_init_err", "string", "ACR epoll reactor initialization error\n"],
    [sym("data"), "acr_d_env_reactors", "raw", "ALIEN_ACR_REACTORS="],
    [sym("data"), "acr_d_env_rspin", "raw", "ALIEN_ACR_REACTOR_SPIN="],
    [sym("data"), "acr_d_env_uring", "raw", "ALIEN_ACR_IO_URING="],
    [sym("data"), "acr_d_env_uring_defer", "raw", "ALIEN_ACR_IO_URING_DEFER="],
    [sym("data"), "acr_d_env_uring_test_gen", "raw", "ALIEN_ACR_TEST_URING_GEN="],
    [sym("data"), "acr_d_env_uring_test_fail", "raw", "ALIEN_ACR_TEST_URING_FAIL_AFTER="],
    [sym("data"), "acr_d_r_env_workers", "raw", "ALIEN_ACR_WORKERS="]
  ];
}

/**
 * Return the optional ring backends: dedicated oneshot or worker-integrated multishot.
 * Inline ring metadata: +168 SQ flags pointer, +176 bridge (0 new, 1 armed, 2 ready), +184 watch list,
 * +192/+200/+208 ADD/MORE/forget counters, +216 retirement requested, +224 queue tail block,
 * +232 enabled, +240 setup flags, +248 foreign forgets, +256 undrained cancels, +264 live kernel polls,
 * +272 spin credit, +288/+296 cancel tickets taken/drained, +304 stalled-owner mark (drained ticket + 1),
 * +312 close drain requested, +384 first queue block.
 */
// local
function xaAcrReactorUringRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_dispose",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("sq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 8n]],
          [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 16n]],
          [sym("es"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 24n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("es"), 0n],
          [
            sym("sys-void"),
            sym("munmap"),
            sym("es"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 48n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("cq"), 0n], [sym("!="), sym("cq"), sym("sq")]],
          [
            sym("sys-void"),
            sym("munmap"),
            sym("cq"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 40n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("sq"), 0n],
          [
            sym("sys-void"),
            sym("munmap"),
            sym("sq"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 32n]
          ]
        ],
        [sym("sys-void"), sym("close"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n]],
        [sym("call-void"), "rt_acr_uring_clear_queue", sym("r")],
        [sym("sys-void"), sym("munmap"), sym("r"), 4096n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_open",
      [[sym("multi"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("test_gen"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_parse_env_u64",
              [sym("val->i64"), [sym("data"), "acr_d_env_uring_test_gen"]],
              25n,
              0n,
              0n,
              2147483646n
            ]
          ],
          [
            sym("test_fail"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_parse_env_u64",
              [sym("val->i64"), [sym("data"), "acr_d_env_uring_test_fail"]],
              32n,
              0n,
              0n,
              2147483646n
            ]
          ],
          [sym("p"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 120n]]],
          [sym("probe"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 136n]]],
          [sym("ops"), sym("i64"), [sym("if"), [sym("!="), sym("multi"), 0n], 15n, 8n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 120n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 0n],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("mode"), 0n],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), sym("p")],
            8n,
            [sym("trunc"), sym("i32"), [sym("or"), sym("mode"), 64n]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("fd"), sym("i64"), [sym("call"), "rt_acr_sys_io_uring_setup", 256n, sym("p")]],
            [
              sym("feat"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 20n]]
            ]
          ],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), 0n]],
          [sym("set!"), sym("i"), 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), [sym("+"), 16n, [sym("shl"), sym("ops"), 3n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("probe")], sym("i"), 0n],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ],
          [
            sym("let*"),
            [
              [sym("cancel"), sym("i64"), [sym("-"), sym("ops"), 1n]],
              [sym("off"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("cancel"), 3n]]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("feat"), 258n], 258n],
                [
                  sym("<"),
                  [sym("call"), "rt_acr_sys_io_uring_register", sym("fd"), 8n, sym("probe"), sym("ops")],
                  0n
                ],
                [
                  sym("<"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("probe")], 1n]],
                  sym("ops")
                ],
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("probe")], 64n]],
                  6n
                ],
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("probe")], sym("off")]],
                  sym("cancel")
                ],
                [
                  sym("=="),
                  [
                    sym("and"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], 66n]],
                    1n
                  ],
                  0n
                ],
                [
                  sym("=="),
                  [
                    sym("and"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], [sym("+"), sym("off"), 2n]]
                    ],
                    1n
                  ],
                  0n
                ],
                [
                  sym("and"),
                  [sym("=="), sym("mode"), 0n],
                  [sym("<"), [sym("call"), "rt_acr_sys_io_uring_enter", sym("fd"), 0n, 0n, 0n, 0n, 0n], 0n]
                ]
              ],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0n]]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("ne"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]]
              ],
              [
                sym("nc"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 4n]]
              ],
              [
                sym("arr"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 64n]]
              ],
              [
                sym("cqe"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 100n]]
              ],
              [sym("sl"), sym("i64"), [sym("+"), sym("arr"), [sym("*"), sym("ne"), 4n]]],
              [sym("cl"), sym("i64"), [sym("+"), sym("cqe"), [sym("*"), sym("nc"), 16n]]],
              [sym("one"), sym("i64"), [sym("and"), sym("feat"), 1n]],
              [
                sym("slen"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("one"), 0n], [sym(">"), sym("cl"), sym("sl")]],
                  sym("cl"),
                  sym("sl")
                ]
              ],
              [sym("elen"), sym("i64"), [sym("*"), sym("ne"), 64n]],
              [sym("r"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<="), sym("ne"), 0n],
                [sym(">"), sym("ne"), 256n],
                [sym("!="), [sym("and"), sym("ne"), [sym("-"), sym("ne"), 1n]], 0n],
                [sym("<"), sym("nc"), sym("ne")],
                [sym("!="), [sym("and"), sym("nc"), [sym("-"), sym("nc"), 1n]], 0n]
              ],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0n]]
            ],
            [sym("set!"), sym("r"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]],
            [
              sym("if"),
              [sym("<="), sym("r"), 0n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n, sym("fd")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 32n, sym("slen")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 40n, sym("cl")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 48n, sym("elen")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224n, [sym("+"), sym("r"), 384n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              232n,
              [sym("if"), [sym("=="), sym("mode"), 0n], 1n, 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 240n, sym("mode")],
            [
              sym("let"),
              [[sym("sq"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("slen"), 3n, 1n, sym("fd"), 0n]]],
              [
                sym("if"),
                [sym("<="), sym("sq"), 0n],
                [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 8n, sym("sq")],
              [
                sym("let"),
                [
                  [
                    sym("cq"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("!="), sym("one"), 0n],
                      sym("sq"),
                      [sym("sys"), sym("mmap"), 0n, sym("cl"), 3n, 1n, sym("fd"), 134217728n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<="), sym("cq"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0n]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 16n, sym("cq")],
                [
                  sym("let"),
                  [[sym("es"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("elen"), 3n, 1n, sym("fd"), 268435456n]]],
                  [
                    sym("if"),
                    [sym("<="), sym("es"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0n]]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 24n, sym("es")]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 16n]],
                  [
                    sym("sm"),
                    sym("i64"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [
                        sym("load"),
                        sym("i32"),
                        [
                          sym("i64->ptr"),
                          [
                            sym("+"),
                            sym("sq"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 48n]]
                          ]
                        ],
                        0n
                      ]
                    ]
                  ],
                  [
                    sym("cm"),
                    sym("i64"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [
                        sym("load"),
                        sym("i32"),
                        [
                          sym("i64->ptr"),
                          [
                            sym("+"),
                            sym("cq"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 88n]]
                          ]
                        ],
                        0n
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("!="), sym("sm"), [sym("-"), sym("ne"), 1n]],
                    [sym("!="), sym("cm"), [sym("-"), sym("nc"), 1n]],
                    [
                      sym("!="),
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [
                            sym("i64->ptr"),
                            [
                              sym("+"),
                              sym("sq"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 52n]]
                            ]
                          ],
                          0n
                        ]
                      ],
                      sym("ne")
                    ],
                    [
                      sym("!="),
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [
                            sym("i64->ptr"),
                            [
                              sym("+"),
                              sym("cq"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 92n]]
                            ]
                          ],
                          0n
                        ]
                      ],
                      sym("nc")
                    ]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0n]]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  56n,
                  [
                    sym("+"),
                    sym("sq"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 40n]]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  64n,
                  [
                    sym("+"),
                    sym("sq"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 44n]]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  168n,
                  [
                    sym("+"),
                    sym("sq"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 56n]]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 72n, [sym("+"), sym("sq"), sym("arr")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 80n, sym("sm")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 88n, sym("ne")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  96n,
                  [
                    sym("+"),
                    sym("cq"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 80n]]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  104n,
                  [
                    sym("+"),
                    sym("cq"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 84n]]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 112n, [sym("+"), sym("cq"), sym("cqe")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 120n, sym("cm")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  136n,
                  [
                    sym("+"),
                    sym("cq"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 96n]]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128n, sym("test_gen")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 160n, sym("test_fail")],
              [sym("ret"), sym("r")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_init_shards",
      [[sym("shards"), sym("i64")], [sym("ns"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("ns")],
          [
            sym("let"),
            [[sym("ring"), sym("i64"), [sym("call"), "rt_acr_uring_open", 0n, 0n]]],
            [
              sym("if"),
              [sym("=="), sym("ring"), 0n],
              [
                sym("progn"),
                [
                  sym("while"),
                  [sym(">"), sym("i"), 0n],
                  [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]],
                  [
                    sym("let"),
                    [[sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("i"), 7n]]]],
                    [
                      sym("call-void"),
                      "rt_acr_uring_dispose",
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n, 0n]
                  ]
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("shards"), [sym("shl"), sym("i"), 7n]]],
              40n,
              sym("ring")
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_queue_locked",
      [[sym("sb"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("last"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n, sym("w")],
        [
          sym("if"),
          [sym("=="), sym("last"), 0n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n, sym("w")],
            [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 96n, sym("w")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_enable_locked",
      [[sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("let"),
        [
          [
            sym("rc"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_sys_io_uring_register",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n],
              12n,
              0n,
              0n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [
            sym("progn"),
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
            [sym("ret"), 0n]
          ]
        ]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n, 1n],
      [sym("ret"), 1n]
    ],
    [
      sym("routine"),
      "rt_acr_uring_probe_mode",
      [[sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("apple"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [sym("r"), sym("i64"), [sym("call"), "rt_acr_uring_open", 1n, sym("mode")]],
              [sym("ok"), sym("i64"), 0n]
            ],
            [sym("if"), [sym("=="), sym("r"), 0n], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("ev"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_acr_uring_enable_locked", sym("r")], 0n],
                    [sym("call"), "rt_acr_sys_eventfd2", 1n, 526336n],
                    -1n
                  ]
                ]
              ],
              [
                sym("if"),
                [sym(">="), sym("ev"), 0n],
                [
                  sym("let"),
                  [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]], [sym("arg"), sym("ptr"), [sym("alloca"), 24n]]],
                  [sym("call-void"), "rt_acr_uring_sqe", sym("r"), 0n, 6n, sym("ev"), 4294967297n, 1n],
                  [
                    sym("store-rel"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]],
                    0n,
                    [sym("trunc"), sym("i32"), 1n]
                  ],
                  [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
                  [sym("store"), sym("i64"), sym("ts"), 8n, 100000000n],
                  [sym("store"), sym("i64"), sym("arg"), 0n, 0n],
                  [sym("store"), sym("i64"), sym("arg"), 8n, 0n],
                  [sym("store"), sym("i64"), sym("arg"), 16n, [sym("ptr->i64"), sym("ts")]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [
                        sym(">="),
                        [
                          sym("call"),
                          "rt_acr_sys_io_uring_enter",
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n],
                          1n,
                          1n,
                          9n,
                          [sym("ptr->i64"), sym("arg")],
                          24n
                        ],
                        0n
                      ],
                      [
                        sym("!="),
                        [
                          sym("load-acq"),
                          sym("i32"),
                          [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
                          0n
                        ],
                        [sym("trunc"), sym("i32"), 0n]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("c"),
                          sym("ptr"),
                          [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 112n]]
                        ]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("=="), [sym("load"), sym("i64"), sym("c"), 0n], 1n],
                          [
                            sym("!="),
                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("c"), 12n]], 2n],
                            0n
                          ]
                        ],
                        [sym("set!"), sym("ok"), 1n]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
              [sym("if"), [sym(">="), sym("ev"), 0n], [sym("sys-void"), sym("close"), sym("ev")]]
            ],
            [sym("ret"), sym("ok")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_choose_mode",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [
            sym("!="),
            [
              sym("call"),
              "rt_acr_parse_env_u64",
              [sym("val->i64"), [sym("data"), "acr_d_env_uring_defer"]],
              25n,
              1n,
              0n,
              1n
            ],
            0n
          ],
          [sym("!="), [sym("call"), "rt_acr_uring_probe_mode", 12800n], 0n]
        ],
        [sym("ret"), 12801n]
      ],
      [sym("if"), [sym("!="), [sym("call"), "rt_acr_uring_probe_mode", 768n], 0n], [sym("ret"), 769n]],
      [sym("ret"), [sym("call"), "rt_acr_uring_probe_mode", 0n]]
    ],
    [
      sym("routine"),
      "rt_acr_uring_probe_multi",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("if"), [sym("!="), [sym("call"), "rt_acr_uring_choose_mode"], 0n], 1n, 0n]]
    ],
    [
      sym("routine"),
      "rt_acr_uring_put_locked",
      [
        [sym("r"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("id"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("if"),
        [
          sym("and"),
          [
            sym(">="),
            [sym("call"), "rt_acr_uring_pending", sym("r")],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 88n]
          ],
          [sym("=="), [sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0n]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let*"),
        [
          [
            sym("st"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]]
          ],
          [sym("tail"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]]]
        ],
        [
          sym("call-void"),
          "rt_acr_uring_sqe",
          sym("r"),
          sym("tail"),
          sym("op"),
          sym("fd"),
          sym("arg"),
          sym("id")
        ],
        [
          sym("store-rel"),
          sym("i32"),
          sym("st"),
          0n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("tail"), 1n]]
        ],
        [sym("ret"), [sym("+"), sym("tail"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_pending",
      [[sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("and"),
          [
            sym("-"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load-acq"),
                sym("i32"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]],
                0n
              ]
            ],
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load-acq"),
                sym("i32"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 56n]],
                0n
              ]
            ]
          ],
          4294967295n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_enter",
      [
        [sym("r"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("minc"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("len"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("rc"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_sys_io_uring_enter",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n],
              sym("n"),
              sym("minc"),
              sym("flags"),
              sym("arg"),
              sym("len")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("rc"), -17n],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_eexist"]], 0n, 1n]
        ],
        [sym("ret"), sym("rc")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_flush_locked",
      [[sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("call"), "rt_acr_uring_pending", sym("r")]]],
        [
          sym("while"),
          [sym("!="), sym("n"), 0n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_uring_enter", sym("r"), sym("n"), 0n, 1n, 0n, 0n]]],
            [
              sym("if"),
              [sym("and"), [sym("<"), sym("rc"), 0n], [sym("!="), sym("rc"), -4n]],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
                [sym("ret"), 0n]
              ]
            ]
          ],
          [sym("set!"), sym("n"), [sym("call"), "rt_acr_uring_pending", sym("r")]]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_clear_queue",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("first"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("r"), 384n]]],
          [sym("b"), sym("i64"), [sym("load"), sym("i64"), sym("first"), 0n]]
        ],
        [
          sym("while"),
          [sym("!="), sym("b"), 0n],
          [
            sym("let"),
            [[sym("next"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]]],
            [sym("sys-void"), sym("munmap"), sym("b"), 4096n],
            [sym("set!"), sym("b"), sym("next")]
          ]
        ],
        [sym("store"), sym("i64"), sym("first"), 0n, 0n],
        [sym("store-rel"), sym("i64"), sym("first"), 8n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224n, [sym("+"), sym("r"), 384n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_enqueue_locked",
      [[sym("r"), sym("i64")], [sym("id"), sym("i64")], [sym("out"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("let*"),
        [
          [sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 224n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 8n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), [sym("if"), [sym("=="), sym("b"), [sym("+"), sym("r"), 384n]], 231n, 255n]],
          [
            sym("let"),
            [[sym("next"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]]],
            [
              sym("if"),
              [sym("<="), sym("next"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
                [sym("ret"), 0n]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n, sym("next")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224n, sym("next")],
            [sym("set!"), sym("b"), sym("next")],
            [sym("set!"), sym("n"), 0n]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("entry"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("b"), 16n], [sym("shl"), sym("n"), 4n]]]
            ]
          ],
          [sym("store"), sym("i64"), sym("entry"), 0n, sym("id")],
          [sym("store"), sym("i64"), sym("entry"), 8n, sym("out")]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("b")], 8n, [sym("+"), sym("n"), 1n]],
        [
          sym("if"),
          [sym("<"), sym("id"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            256n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 256n], 1n]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("id"), 0n],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            288n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 288n], 1n]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_submit_locked",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("b"), sym("i64"), [sym("+"), sym("r"), 384n]],
          [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]],
          [sym("tk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 288n]],
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("b"), 0n],
          [
            sym("let"),
            [
              [sym("i"), sym("i64"), 0n],
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 8n]]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [
                    sym("entry"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("b"), 16n], [sym("shl"), sym("i"), 4n]]]
                  ],
                  [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("entry"), 0n]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("id"), 0n],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [
                        sym("call"),
                        "rt_acr_uring_put_locked",
                        sym("r"),
                        14n,
                        -1n,
                        [sym("xor"), sym("id"), -1n],
                        sym("id")
                      ],
                      0n
                    ],
                    [sym("ret"), 0n]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("fd"), sym("i64"), [sym("-"), [sym("and"), sym("id"), 131071n], 1n]],
                      [sym("sp"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6n]]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [
                          sym("=="),
                          [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16n], 255n],
                          sym("owner")
                        ],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n], sym("id")]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("arg"),
                            sym("i64"),
                            [sym("or"), [sym("shl"), [sym("or"), 8219n, [sym("load"), sym("i64"), sym("entry"), 8n]], 32n], 1n]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("=="),
                            [sym("call"), "rt_acr_uring_put_locked", sym("r"), 6n, sym("fd"), sym("arg"), sym("id")],
                            0n
                          ],
                          [sym("ret"), 0n]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n, 1n],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("r")],
                          264n,
                          [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 264n], 1n]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ],
          [sym("set!"), sym("b"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]]
        ],
        [sym("call-void"), "rt_acr_uring_clear_queue", sym("r")],
        [sym("if"), [sym("=="), [sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0n], [sym("ret"), 0n]],
        [sym("tailcall"), "rt_acr_uring_drain_locked", sym("r"), sym("tk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_local_p",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("cw"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("cw"), 0n],
              [
                sym("=="),
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n], 1n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]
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
      "rt_acr_uring_kick",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("one"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16n]]
        ],
        [sym("store"), sym("i64"), sym("one"), 0n, 1n],
        [
          sym("let"),
          [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8n]]],
          [
            sym("while"),
            [sym("=="), sym("rc"), -4n],
            [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_evfd_drain",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16n]],
          [sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), 8n]]
        ],
        [
          sym("while"),
          [sym("=="), sym("rc"), -4n],
          [sym("set!"), sym("rc"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), 8n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_unwatch_locked",
      [[sym("r"), sym("i64")], [sym("sp"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 32n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("p"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 40n, sym("n")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 184n, sym("n")]
        ],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 32n, sym("p")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56n, 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cancel_token_locked",
      [[sym("r"), sym("i64")], [sym("id"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_uring_enqueue_locked", sym("r"), [sym("xor"), sym("id"), -1n], 0n]
    ],
    [
      sym("routine"),
      "rt_acr_uring_forget_locked",
      [[sym("sb"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]],
          [
            sym("r"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("owner"), 0n],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]
            ]
          ],
          [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("r"), 0n], [sym("=="), sym("sp"), 0n]], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n]],
            [sym("armed"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("id"), 0n],
            [sym("ret"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n]]
          ],
          [sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            208n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 208n], 1n]
          ],
          [
            sym("if"),
            [sym("!="), sym("armed"), 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")], 0n],
                [sym("ret"), 1n]
              ],
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0n],
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")], 0n],
                  [sym("ret"), 1n]
                ],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("r")],
                    248n,
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 248n], 1n]
                  ],
                  [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_watch_locked",
      [[sym("r"), sym("i64")], [sym("sp"), sym("i64")], [sym("fd"), sym("i64")], [sym("out"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("old_id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n]]],
        [
          sym("if"),
          [sym("!="), sym("old_id"), 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("=="), sym("out"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56n]],
              [sym("ret"), 1n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n], 0n],
                [sym("=="), [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("old_id")], 0n]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("gen"),
            sym("i64"),
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 128n], 1n]
          ],
          [sym("id"), sym("i64"), [sym("or"), [sym("shl"), sym("gen"), 17n], [sym("+"), sym("fd"), 1n]]]
        ],
        [
          sym("if"),
          [sym(">="), sym("gen"), 70368744177664n],
          [
            sym("progn"),
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_acr_uring_enqueue_locked", sym("r"), sym("id"), sym("out")], 0n],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [
            [
              sym("st"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n], 0n],
            [
              sym("let"),
              [[sym("old"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 184n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 32n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40n, sym("old")],
              [
                sym("if"),
                [sym("!="), sym("old"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old")], 32n, sym("sp")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 184n, sym("sp")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("st"), 64n], 0n],
            [
              sym("progn"),
              [
                sym("store-rel"),
                sym("i32"),
                [sym("i64->ptr"), sym("sp")],
                4n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [
                    sym("and"),
                    [
                      sym("+"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 4n]],
                      1n
                    ],
                    2147483647n
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("sp")],
                0n,
                [sym("trunc"), sym("i32"), [sym("or"), sym("st"), 64n]]
              ]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n, sym("id")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56n, sym("out")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128n, sym("gen")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("r")],
          192n,
          [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 192n], 1n]
        ],
        [
          sym("let"),
          [[sym("inject"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160n]]],
          [
            sym("if"),
            [sym(">"), sym("inject"), 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              160n,
              [sym("if"), [sym("=="), sym("inject"), 1n], -1n, [sym("-"), sym("inject"), 1n]]
            ]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_refresh_locked",
      [
        [sym("r"), sym("i64")],
        [sym("sp"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("more"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n]],
          [sym("active"), sym("i64"), 0n],
          [sym("out"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("!="), sym("w"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 2n],
            [
              sym("progn"),
              [sym("set!"), sym("active"), 1n],
              [
                sym("set!"),
                sym("out"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 4n]
              ],
              [sym("if"), [sym("!="), sym("out"), 0n], [sym("break")]]
            ]
          ],
          [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("more"), 0n],
          [sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")]
        ],
        [
          sym("if"),
          [sym("or"), [sym("!="), sym("more"), 0n], [sym("!="), sym("active"), 0n]],
          [sym("call"), "rt_acr_uring_watch_locked", sym("r"), sym("sp"), sym("fd"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_writer_left_locked",
      [[sym("sb"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 2n],
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 4n], 0n]
        ],
        [
          sym("let*"),
          [
            [sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]],
            [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]],
            [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("r"), 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56n], 0n]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_acr_uring_refresh_locked", sym("r"), sym("sp"), sym("fd"), 2n],
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0n],
                [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_migrate_locked",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("wake0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wake"), sym("i64"), sym("wake0")],
          [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
          [sym("sp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 184n]]
        ],
        [
          sym("while"),
          [sym("!="), sym("sp"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n, 0n],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), sym("sp")],
            0n,
            [
              sym("trunc"),
              sym("i32"),
              [
                sym("and"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]],
                -224n
              ]
            ]
          ],
          [sym("set!"), sym("sp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40n]]
        ],
        [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n, 0n],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n]]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 2n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n, 0n],
                  [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), 1n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("rc"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                        [sym("set!"), sym("wake"), sym("w")]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n], 0n],
                        [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), sym("sb")],
          40n,
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n], 0n],
            0n,
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n]],
              0n
            ]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_harvest_locked",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("wake0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n]],
          [
            sym("h"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ch")], 0n]]
          ],
          [
            sym("end"),
            sym("i64"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load-acq"),
                sym("i32"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
                0n
              ]
            ]
          ],
          [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 112n]],
          [sym("cm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 120n]],
          [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
          [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]],
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
          ],
          [sym("more_count"), sym("i64"), 0n],
          [sym("wake"), sym("i64"), sym("wake0")]
        ],
        [
          sym("while"),
          [sym("!="), sym("h"), sym("end")],
          [
            sym("let*"),
            [
              [
                sym("p"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("shl"), [sym("and"), sym("h"), sym("cm")], 4n]]]
              ],
              [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0n]],
              [sym("rev"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8n]]],
              [
                sym("more"),
                sym("i64"),
                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 12n]], 2n]
              ]
            ],
            [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1n], 4294967295n]],
            [
              sym("if"),
              [sym("=="), sym("id"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n, 2n],
                [
                  sym("if"),
                  [sym("<"), sym("rev"), 0n],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n]
                ],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("id"), 0n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  256n,
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 256n], 1n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("rev"), -114n],
                  [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), [sym("xor"), sym("id"), -1n]],
                  [
                    sym("if"),
                    [sym("and"), [sym("<"), sym("rev"), 0n], [sym("!="), sym("rev"), -2n]],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n]
                  ]
                ],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("more"), 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("r")],
                264n,
                [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 264n], 1n]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("fd"), sym("i64"), [sym("-"), [sym("and"), sym("id"), 131071n], 1n]],
                [
                  sym("sp"),
                  sym("i64"),
                  [sym("if"), [sym("u<"), sym("fd"), 65536n], [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6n]], 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sp"), 0n],
                  [
                    sym("!="),
                    [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16n], 255n],
                    sym("owner")
                  ],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n], sym("id")]
                ],
                [sym("continue")]
              ],
              [
                sym("if"),
                [sym("<"), sym("rev"), 0n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
                  [sym("break")]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("more"), 0n],
                [sym("set!"), sym("more_count"), [sym("+"), sym("more_count"), 1n]]
              ],
              [
                sym("let"),
                [
                  [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n]],
                  [sym("taken"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("w"), 0n],
                  [
                    sym("let"),
                    [
                      [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]],
                      [sym("em"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 2n],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("!="), [sym("and"), sym("em"), sym("rev")], 0n],
                          [sym("!="), [sym("and"), sym("rev"), 24n], 0n],
                          [
                            sym("and"),
                            [sym("!="), [sym("and"), sym("em"), 1n], 0n],
                            [sym("!="), [sym("and"), sym("rev"), 8192n], 0n]
                          ]
                        ],
                        [
                          sym("progn"),
                          [sym("set!"), sym("taken"), [sym("or"), sym("taken"), sym("em")]],
                          [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("rev")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                          [sym("set!"), sym("wake"), sym("w")]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("w"), sym("n")]
                  ]
                ],
                [
                  sym("call-void"),
                  "rt_acr_reactor_cache_edge_locked",
                  sym("sp"),
                  [sym("and"), sym("rev"), -5n],
                  sym("taken")
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), sym("more"), 0n],
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56n], 0n]
                  ],
                  [sym("call-void"), "rt_acr_uring_refresh_locked", sym("r"), sym("sp"), sym("fd"), sym("more")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("more_count"), 0n],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              200n,
              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 200n], sym("more_count")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272n, 1n]
          ]
        ],
        [
          sym("store-rel"),
          sym("i32"),
          [sym("i64->ptr"), sym("ch")],
          0n,
          [sym("trunc"), sym("i32"), sym("h")]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_retire",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("held"), sym("i64"), 0n], [sym("wake"), sym("i64"), 0n]],
        [sym("call-void"), "rt_acr_uring_kick", sym("sb")],
        [
          sym("while"),
          [sym("=="), sym("held"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n], 0n],
            [sym("ret")]
          ],
          [
            sym("let-mv"),
            [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sb")], 88n, 0n, 1n],
            [sym("if"), sym("ok"), [sym("set!"), sym("held"), 1n], [sym("spin-hint")]]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("sb")],
        [
          sym("let"),
          [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("r"), 0n],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
            ],
            [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_migrate_locked", sym("sb"), sym("r"), 0n]]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 88n, 0n],
        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_bridge_locked",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("wake0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("bridge"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n]]],
        [sym("if"), [sym("=="), sym("bridge"), 1n], [sym("ret"), sym("wake0")]],
        [
          sym("let*"),
          [
            [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n]],
            [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024n]]],
            [sym("wake"), sym("i64"), sym("wake0")],
            [
              sym("n"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("bridge"), 0n],
                0n,
                [sym("call"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64n, 0n, 0n, 8n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("let-mv"),
              [[sym("ready"), sym("i64")], [sym("info"), sym("i64")]],
              [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("buf"), sym("n"), sym("wake")],
              [sym("set!"), sym("wake"), sym("ready")],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("info"), 1n], 0n],
                [sym("call-void"), "rt_acr_reactor_evfd_drain", sym("sb")]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("call"), "rt_acr_uring_put_locked", sym("r"), 6n, sym("epfd"), [sym("shl"), 1n, 32n], 0n],
              0n
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n, 1n]
          ],
          [sym("ret"), sym("wake")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cq_ready",
      [[sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("if"),
          [
            sym("!="),
            [
              sym("load"),
              sym("i32"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n]],
              0n
            ],
            [
              sym("load-acq"),
              sym("i32"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
              0n
            ]
          ],
          1n,
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_needs_enter",
      [[sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("and"),
          [
            sym("zext"),
            sym("i64"),
            [
              sym("load-acq"),
              sym("i32"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 168n]],
              0n
            ]
          ],
          6n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_wait",
      [[sym("r"), sym("i64")], [sym("ns"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("rc"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym(">"), sym("ns"), 0n],
          [
            sym("let"),
            [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]], [sym("arg"), sym("ptr"), [sym("alloca"), 24n]]],
            [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("ns"), 1000000000n]],
            [sym("store"), sym("i64"), sym("ts"), 8n, [sym("urem"), sym("ns"), 1000000000n]],
            [sym("store"), sym("i64"), sym("arg"), 0n, 0n],
            [sym("store"), sym("i64"), sym("arg"), 8n, 0n],
            [sym("store"), sym("i64"), sym("arg"), 16n, [sym("ptr->i64"), sym("ts")]],
            [
              sym("set!"),
              sym("rc"),
              [sym("call"), "rt_acr_uring_enter", sym("r"), 0n, 1n, 9n, [sym("ptr->i64"), sym("arg")], 24n]
            ]
          ],
          [
            sym("set!"),
            sym("rc"),
            [
              sym("call"),
              "rt_acr_uring_enter",
              sym("r"),
              0n,
              [sym("if"), [sym("=="), sym("ns"), 0n], 0n, 1n],
              1n,
              0n,
              0n
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("<"), sym("rc"), 0n],
            [sym("!="), sym("rc"), -4n],
            [sym("!="), sym("rc"), -62n],
            [sym("!="), sym("rc"), -11n],
            [sym("!="), sym("rc"), -16n]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_spin",
      [[sym("r"), sym("i64")], [sym("ns"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 272n], 0n],
          [sym("and"), [sym(">="), sym("ns"), 0n], [sym("<"), sym("ns"), 50000n]]
        ],
        [sym("ret")]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272n, 0n],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [
            sym("and"),
            [sym("<"), sym("i"), 32n],
            [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [sym("=="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0n]
          ],
          [sym("spin-hint")],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_peer_locked",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wake"), sym("i64"), 0n],
          [
            sym("raw"),
            sym("i64"),
            [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n], 1n], 0n, 1n]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
            [sym("cursor"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 280n]],
            [
              sym("w"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("cursor"), 0n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n],
                sym("cursor")
              ]
            ],
            [sym("pfds"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
            [sym("waiters"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
            [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
            [sym("n"), sym("i64"), 0n],
            [sym("visited"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("w"), 0n], [sym("<"), sym("visited"), 64n]],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 2n],
              [
                sym("let"),
                [
                  [sym("off"), sym("i64"), [sym("shl"), sym("n"), 3n]],
                  [
                    sym("em"),
                    sym("i64"),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 65535n]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("waiters")], sym("off"), sym("w")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("pfds")],
                  sym("off"),
                  [
                    sym("or"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n],
                    [
                      sym("shl"),
                      [sym("or"), sym("em"), [sym("if"), [sym("!="), [sym("and"), sym("em"), 1n], 0n], 8192n, 0n]],
                      32n
                    ]
                  ]
                ],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ],
              [sym("set!"), sym("raw"), 1n]
            ],
            [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]],
            [sym("set!"), sym("visited"), [sym("+"), sym("visited"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 280n, sym("w")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 0n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("n"), 0n],
              [sym(">"), [sym("sys"), sym("ppoll"), sym("pfds"), sym("n"), sym("ts"), 0n, 8n], 0n]
            ],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("let"),
                  [
                    [
                      sym("rev"),
                      sym("i64"),
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i16"),
                          [sym("i64->ptr"), sym("pfds")],
                          [sym("+"), [sym("shl"), sym("i"), 3n], 6n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("rev"), 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("ready"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("waiters")], [sym("shl"), sym("i"), 3n]]
                        ]
                      ],
                      [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("ready")],
                      [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("ready")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ready")],
                        48n,
                        [sym("if"), [sym("!="), [sym("and"), sym("rev"), 32n], 0n], -9n, sym("rev")]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ready")], 0n, sym("wake")],
                      [sym("set!"), sym("wake"), sym("ready")]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("raw"), 0n],
          [
            sym("let*"),
            [
              [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024n]]],
              [
                sym("n"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_sys_epoll_pwait",
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
                  sym("buf"),
                  64n,
                  0n,
                  0n,
                  8n
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [
                sym("let-mv"),
                [[sym("ready"), sym("i64")], [sym("_info"), sym("i64")]],
                [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("buf"), sym("n"), sym("wake")],
                [sym("set!"), sym("wake"), sym("ready")]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_inline_poll",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("ns"), sym("i64")], [sym("own"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wake"), sym("i64"), 0n],
          [sym("may_wait"), sym("i64"), sym("ns")],
          [sym("pass"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("own"), 0n],
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n], 1n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n], 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n], 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
            [
              sym("=="),
              [
                sym("load-acq"),
                sym("i32"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136n]],
                0n
              ],
              [sym("trunc"), sym("i32"), 0n]
            ],
            [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n]
          ],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), sym("ns"), 0n],
              [sym("call-void"), "rt_acr_uring_spin", sym("r"), sym("ns")]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), sym("ns"), 0n],
                  [sym("!="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0n]
                ],
                [sym("call-void"), "rt_acr_uring_wait", sym("r"), sym("ns")],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
                [
                  sym("=="),
                  [
                    sym("load-acq"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136n]],
                    0n
                  ],
                  [sym("trunc"), sym("i32"), 0n]
                ]
              ],
              [sym("ret"), 0n]
            ],
            [sym("set!"), sym("may_wait"), 0n]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("pass"), 2n],
          [sym("call-void"), "rt_spin_lock", sym("sb")],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [
              sym("set!"),
              sym("wake"),
              [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("own"), 0n],
              [sym("=="), sym("pass"), 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
              [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160n], 0n],
              [sym("!="), [sym("call"), "rt_acr_uring_enable_locked", sym("r")], 0n]
            ],
            [
              sym("let*"),
              [
                [sym("bridge"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n]],
                [sym("queued"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n]]
              ],
              [sym("if"), [sym("=="), sym("bridge"), 2n], [sym("set!"), sym("may_wait"), 0n]],
              [
                sym("if"),
                [sym("!="), sym("bridge"), 1n],
                [
                  sym("set!"),
                  sym("wake"),
                  [sym("call"), "rt_acr_uring_bridge_locked", sym("sb"), sym("r"), sym("wake")]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), sym("queued"), 0n],
                  [sym("!="), sym("bridge"), 1n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n], 0n]
                ],
                [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
              [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160n], 0n],
              [
                sym("!="),
                [
                  sym("load-acq"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136n]],
                  0n
                ],
                [sym("trunc"), sym("i32"), 0n]
              ]
            ],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("wake"),
                [sym("call"), "rt_acr_uring_migrate_locked", sym("sb"), sym("r"), sym("wake")]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("sb")],
              [sym("ret"), sym("wake")]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("own"), 0n],
              [sym("=="), sym("wake"), 0n],
              [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n], 0n]
            ],
            [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_peer_locked", sym("sb"), sym("r")]]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("own"), 0n], [sym("!="), sym("pass"), 0n], [sym("!="), sym("wake"), 0n]],
            [sym("ret"), sym("wake")]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), sym("may_wait"), 0n],
                [sym("!="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0n]
              ],
              [sym("call-void"), "rt_acr_uring_wait", sym("r"), sym("may_wait")],
              [sym("ret"), sym("wake")]
            ]
          ],
          [sym("set!"), sym("pass"), 1n]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cancel_locked",
      [[sym("sb"), sym("i64")], [sym("w"), sym("i64")], [sym("res"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("res")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n, [sym("xor"), sym("id"), -1n]],
        [
          sym("if"),
          [sym(">"), sym("id"), 0n],
          [
            sym("let"),
            [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n, 7n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("w")],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 144n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 144n, sym("w")],
            [sym("call-void"), "rt_acr_uring_queue_locked", sym("sb"), sym("w")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cancel_slot",
      [[sym("r"), sym("i64")], [sym("id"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("slot"), sym("i64"), [sym("+"), sym("r"), 144n]]],
        [
          sym("while"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n], 0n],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n], sym("id")],
              [sym("ret"), sym("slot")]
            ],
            [sym("set!"), sym("slot"), sym("w")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cancel_done",
      [[sym("slot"), sym("i64")], [sym("clear"), sym("i64")], [sym("wake"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]],
          [
            sym("state"),
            sym("i64"),
            [
              sym("and"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n],
              [sym("xor"), sym("clear"), -1n]
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n, sym("state")],
        [sym("if"), [sym("!="), sym("state"), 0n], [sym("ret"), sym("wake")]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("slot")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
        [sym("ret"), sym("w")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_sqe",
      [
        [sym("r"), sym("i64")],
        [sym("tail"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("id"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("slot"),
            sym("i64"),
            [sym("and"), sym("tail"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 80n]]
          ],
          [
            sym("p"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 24n],
                [sym("shl"), sym("slot"), 6n]
              ]
            ]
          ],
          [
            sym("arr"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 72n],
                [sym("shl"), sym("slot"), 2n]
              ]
            ]
          ]
        ],
        [sym("store"), sym("i64"), sym("p"), 0n, [sym("or"), sym("op"), [sym("shl"), sym("fd"), 32n]]],
        [sym("store"), sym("i64"), sym("p"), 8n, 0n],
        [
          sym("store"),
          sym("i64"),
          sym("p"),
          16n,
          [sym("if"), [sym("or"), [sym("=="), sym("op"), 7n], [sym("=="), sym("op"), 14n]], sym("arg"), 0n]
        ],
        [sym("store"), sym("i64"), sym("p"), 24n, [sym("if"), [sym("=="), sym("op"), 6n], sym("arg"), 0n]],
        [sym("store"), sym("i64"), sym("p"), 32n, sym("id")],
        [sym("store"), sym("i64"), sym("p"), 40n, 0n],
        [sym("store"), sym("i64"), sym("p"), 48n, 0n],
        [sym("store"), sym("i64"), sym("p"), 56n, 0n],
        [sym("store"), sym("i32"), sym("arr"), 0n, [sym("trunc"), sym("i32"), sym("slot")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_find_locked",
      [[sym("whd"), sym("i64")], [sym("id"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("fd"), sym("i64"), [sym("-"), [sym("and"), sym("id"), 4294967295n], 1n]]],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")], [sym("-"), sym("whd"), 24n]],
          [sym("ret"), 0n]
        ],
        [
          sym("let-mv"),
          [[sym("c0"), sym("i64")], [sym("noff"), sym("i64")]],
          [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), sym("c0")]],
            [
              sym("while"),
              [sym("!="), sym("w"), 0n],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n], sym("id")],
                [sym("ret"), sym("w")]
              ],
              [
                sym("set!"),
                sym("w"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("noff")]], 0n]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_token_locked",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 128n]]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1n]],
          [
            sym("if"),
            [sym(">"), sym("gen"), 2147483646n],
            [
              sym("progn"),
              [sym("set!"), sym("gen"), 1n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 152n, 1n]
            ]
          ],
          [
            sym("let"),
            [[sym("token"), sym("i64"), [sym("or"), [sym("shl"), sym("gen"), 32n], [sym("+"), sym("fd"), 1n]]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 152n], 0n],
                [
                  sym("and"),
                  [sym("=="), [sym("call"), "rt_acr_uring_find_locked", [sym("+"), sym("sb"), 24n], sym("token")], 0n],
                  [
                    sym("=="),
                    [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), [sym("xor"), sym("token"), -1n]],
                    0n
                  ]
                ]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128n, sym("gen")],
                [sym("ret"), sym("token")]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_expire_locked",
      [[sym("sb"), sym("i64")], [sym("now"), sym("i64")], [sym("wake0"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("hint"),
            sym("i64"),
            [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n], 32n, 40n]
          ],
          [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
          [sym("hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n]],
          [sym("wake"), sym("i64"), sym("wake0")],
          [sym("cnt"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n], 0n],
          [
            sym("if"),
            [
              sym("or"),
              [sym(">="), sym("cnt"), 256n],
              [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n], sym("now")]
            ],
            [sym("break")]
          ],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 8n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], 0n],
                [sym("<"), sym("now"), 4611686018427387904n]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("w")],
                  32n,
                  [sym("+"), sym("now"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n, 0n],
                [sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")],
                [sym("set!"), sym("hp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n]],
                [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
                [sym("continue")]
              ]
            ],
            [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 2n],
              [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("w")]
            ],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 1n],
              [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sb"), sym("w"), 0n],
              [
                sym("let"),
                [[sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 0n],
                    [sym("=="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0n]
                  ],
                  [
                    sym("call-void"),
                    "rt_acr_reactor_rearm_or_del_locked",
                    sym("whd"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
                    sym("fd")
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                [sym("set!"), sym("wake"), sym("w")]
              ]
            ]
          ],
          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]]
        ],
        [
          sym("let"),
          [
            [
              sym("next"),
              sym("i64"),
              [
                sym("if"),
                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n], 0n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n],
                0n
              ]
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("sb"), sym("hint")]],
            0n,
            sym("next")
          ],
          [sym("ret"), sym("next"), sym("wake")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_stage_locked",
      [
        [sym("sb"), sym("i64")],
        [sym("r"), sym("i64")],
        [sym("tail0"), sym("i64")],
        [sym("arm"), sym("i64")],
        [sym("wake0"), sym("i64")]
      ],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("tail"), sym("i64"), sym("tail0")],
          [sym("wake"), sym("i64"), sym("wake0")],
          [sym("left"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 88n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("arm"), 0n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_acr_uring_sqe",
              sym("r"),
              sym("tail"),
              6n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
              [sym("shl"), 1n, 32n],
              0n
            ],
            [sym("set!"), sym("tail"), [sym("+"), sym("tail"), 1n]],
            [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]]
          ]
        ],
        [
          sym("while"),
          [sym(">"), sym("left"), 0n],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
            [sym("if"), [sym("=="), sym("w"), 0n], [sym("break")]],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n]],
                [sym("id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n, sym("n")],
              [
                sym("if"),
                [sym("=="), sym("n"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n, 0n]
              ],
              [
                sym("if"),
                [sym("<"), sym("id"), 0n],
                [
                  sym("if"),
                  [sym("=="), sym("id"), -1n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                    [sym("set!"), sym("wake"), sym("w")]
                  ],
                  [
                    sym("let"),
                    [[sym("slot"), sym("i64"), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n], 1n], 0n],
                      [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 6n, sym("wake")]],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_acr_uring_sqe",
                          sym("r"),
                          sym("tail"),
                          7n,
                          -1n,
                          [sym("xor"), sym("id"), -1n],
                          sym("id")
                        ],
                        [sym("set!"), sym("tail"), [sym("+"), sym("tail"), 1n]],
                        [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]],
                        [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 4n, sym("wake")]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]],
                    [
                      sym("token"),
                      sym("i64"),
                      [sym("call"), "rt_acr_uring_token_locked", sym("sb"), sym("r"), sym("fd")]
                    ],
                    [sym("inject"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160n]]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n, sym("token")],
                  [
                    sym("call-void"),
                    "rt_acr_uring_sqe",
                    sym("r"),
                    sym("tail"),
                    6n,
                    sym("fd"),
                    [sym("shl"), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 65535n], 32n],
                    sym("token")
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("inject"), 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("r")],
                      160n,
                      [sym("if"), [sym("=="), sym("inject"), 1n], -1n, [sym("-"), sym("inject"), 1n]]
                    ]
                  ],
                  [sym("set!"), sym("tail"), [sym("+"), sym("tail"), 1n]],
                  [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("store-rel"),
          sym("i32"),
          [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]],
          0n,
          [sym("trunc"), sym("i32"), sym("tail")]
        ],
        [
          sym("ret"),
          [sym("-"), sym("tail"), sym("tail0")],
          sym("wake"),
          [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n], 0n], 0n, 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_fail",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]], [sym("wake"), sym("i64"), 0n]],
        [sym("call-void"), "rt_spin_lock", sym("sb")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n], -1n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                  [sym("set!"), sym("wake"), sym("w")]
                ]
              ],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 144n]]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
              [sym("set!"), sym("wake"), sym("w")],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n, 0n],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n]]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]]],
              [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n, 0n],
                  [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), 1n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("rc"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                        [sym("set!"), sym("wake"), sym("w")]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n], 0n],
                        [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), sym("sb")],
          32n,
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n], 0n],
            0n,
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n]],
              0n
            ]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n, 0n],
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_entry",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n]],
          [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n]],
          [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n]],
          [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
          [sym("sh"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 56n]],
          [sym("st"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]],
          [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n]],
          [sym("ct"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
          [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 112n]],
          [sym("cm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 120n]],
          [sym("overflow"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136n]],
          [sym("evbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024n]]],
          [sym("arg"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("retry_ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("arm"), sym("i64"), 1n],
          [sym("retries"), sym("i64"), 0n],
          [sym("failed"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("retry_ts")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("retry_ts")], 8n, 1000000n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("arg")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("arg")], 8n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("arg")], 16n, sym("ts")],
        [
          sym("while"),
          [sym("=="), sym("failed"), 0n],
          [
            sym("let"),
            [
              [sym("wake"), sym("i64"), 0n],
              [sym("submit"), sym("i64"), 0n],
              [sym("more"), sym("i64"), 0n],
              [sym("next"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_spin_lock", sym("sb")],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("overflow")], 0n],
                [sym("trunc"), sym("i32"), 0n]
              ],
              [sym("set!"), sym("failed"), 1n]
            ],
            [
              sym("let"),
              [
                [
                  sym("h"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ch")], 0n]]
                ],
                [
                  sym("t0"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("ct")], 0n]]
                ]
              ],
              [sym("if"), [sym("!="), sym("h"), sym("t0")], [sym("set!"), sym("retries"), 0n]],
              [
                sym("while"),
                [sym("and"), [sym("=="), sym("failed"), 0n], [sym("!="), sym("h"), sym("t0")]],
                [
                  sym("let*"),
                  [
                    [
                      sym("p"),
                      sym("ptr"),
                      [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("shl"), [sym("and"), sym("h"), sym("cm")], 4n]]]
                    ],
                    [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0n]],
                    [sym("res"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8n]]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("id"), 0n],
                    [
                      sym("if"),
                      [sym("<"), sym("res"), 0n],
                      [sym("set!"), sym("failed"), 1n],
                      [
                        sym("let"),
                        [
                          [
                            sym("n"),
                            sym("i64"),
                            [sym("call"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("evbuf"), 64n, 0n, 0n, 8n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("n"), 0n],
                          [
                            sym("let-mv"),
                            [[sym("ready"), sym("i64")], [sym("info"), sym("i64")]],
                            [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("evbuf"), sym("n"), sym("wake")],
                            [sym("set!"), sym("wake"), sym("ready")],
                            [
                              sym("if"),
                              [sym("!="), [sym("and"), sym("info"), 1n], 0n],
                              [sym("call-void"), "rt_acr_reactor_evfd_drain", sym("sb")]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("and"), [sym("<"), sym("n"), 0n], [sym("!="), sym("n"), -4n]],
                            [sym("set!"), sym("failed"), 1n]
                          ]
                        ],
                        [sym("set!"), sym("arm"), 1n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("id"), 0n],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("<"), sym("res"), 0n],
                          [sym("!="), sym("res"), -2n],
                          [sym("!="), sym("res"), -114n]
                        ],
                        [sym("set!"), sym("failed"), 1n],
                        [
                          sym("let"),
                          [[sym("slot"), sym("i64"), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]]],
                          [
                            sym("if"),
                            [sym("!="), sym("slot"), 0n],
                            [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 2n, sym("wake")]]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("w"), sym("i64"), [sym("call"), "rt_acr_uring_find_locked", sym("whd"), sym("id")]]],
                        [
                          sym("if"),
                          [sym("!="), sym("w"), 0n],
                          [
                            sym("if"),
                            [sym("<"), sym("res"), 0n],
                            [sym("set!"), sym("failed"), 1n],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("res")],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                              [sym("set!"), sym("wake"), sym("w")]
                            ]
                          ],
                          [
                            sym("let"),
                            [
                              [
                                sym("slot"),
                                sym("i64"),
                                [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), [sym("xor"), sym("id"), -1n]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("slot"), 0n],
                              [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 1n, sym("wake")]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1n], 4294967295n]]
              ],
              [
                sym("store-rel"),
                sym("i32"),
                [sym("i64->ptr"), sym("ch")],
                0n,
                [sym("trunc"), sym("i32"), sym("h")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("failed"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n], 0n],
                  [
                    sym("let*"),
                    [
                      [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
                      [
                        sym("sample"),
                        sym("i64"),
                        [sym("if"), [sym("<"), sym("now"), 0n], 9223372036854775807n, sym("now")]
                      ]
                    ],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [
                        sym("let-mv"),
                        [[sym("deadline"), sym("i64")], [sym("ready"), sym("i64")]],
                        [sym("call"), "rt_acr_reactor_expire_locked", sym("sb"), sym("sample"), sym("wake")],
                        [sym("set!"), sym("next"), sym("deadline")],
                        [sym("set!"), sym("wake"), sym("ready")]
                      ],
                      [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("next"), 0n], [sym(">"), sym("next"), sym("sample")]],
                        [sym("break")]
                      ],
                      [sym("call-void"), "rt_spin_unlock", sym("sb")],
                      [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
                      [sym("set!"), sym("wake"), 0n],
                      [sym("call-void"), "rt_spin_lock", sym("sb")]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("tail"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("st")], 0n]]
                    ],
                    [
                      sym("head"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("sh")], 0n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("head"), sym("tail")],
                    [
                      sym("if"),
                      [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160n], 0n],
                      [sym("set!"), sym("failed"), 1n],
                      [
                        sym("let-mv"),
                        [[sym("count"), sym("i64")], [sym("ready"), sym("i64")], [sym("backlog"), sym("i64")]],
                        [
                          sym("call"),
                          "rt_acr_uring_stage_locked",
                          sym("sb"),
                          sym("r"),
                          sym("tail"),
                          sym("arm"),
                          sym("wake")
                        ],
                        [sym("set!"), sym("submit"), sym("count")],
                        [sym("set!"), sym("wake"), sym("ready")],
                        [
                          sym("set!"),
                          sym("more"),
                          [
                            sym("if"),
                            [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160n], 0n],
                            1n,
                            sym("backlog")
                          ]
                        ],
                        [sym("set!"), sym("arm"), 0n]
                      ]
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("submit"), [sym("and"), [sym("-"), sym("tail"), sym("head")], 4294967295n]],
                      [sym("set!"), sym("more"), 1n]
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("sb")],
            [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
            [
              sym("if"),
              [sym("=="), sym("failed"), 0n],
              [
                sym("let"),
                [
                  [sym("flags"), sym("i64"), 1n],
                  [sym("ap"), sym("i64"), 0n],
                  [sym("alen"), sym("i64"), 0n],
                  [sym("minc"), sym("i64"), [sym("if"), [sym("=="), sym("more"), 0n], 1n, 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("minc"), 0n], [sym("!="), sym("next"), 0n]],
                  [
                    sym("let"),
                    [[sym("ns"), sym("i64"), [sym("-"), sym("next"), [sym("call"), "rt_w1s_now_ns"]]]],
                    [
                      sym("if"),
                      [sym("<="), sym("ns"), 0n],
                      [sym("set!"), sym("minc"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, [sym("sdiv"), sym("ns"), 1000000000n]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, [sym("urem"), sym("ns"), 1000000000n]],
                        [sym("set!"), sym("flags"), 9n],
                        [sym("set!"), sym("ap"), sym("arg")],
                        [sym("set!"), sym("alen"), 24n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), sym("minc"), 0n],
                    [sym("=="), sym("submit"), 0n],
                    [
                      sym("=="),
                      [
                        sym("and"),
                        [
                          sym("zext"),
                          sym("i64"),
                          [
                            sym("load-acq"),
                            sym("i32"),
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 168n]],
                            0n
                          ]
                        ],
                        6n
                      ],
                      0n
                    ]
                  ],
                  [sym("continue")]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rc"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_acr_sys_io_uring_enter",
                        sym("fd"),
                        sym("submit"),
                        sym("minc"),
                        sym("flags"),
                        sym("ap"),
                        sym("alen")
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("rc"), -11n], [sym("=="), sym("rc"), -16n]],
                    [
                      sym("progn"),
                      [sym("set!"), sym("retries"), [sym("+"), sym("retries"), 1n]],
                      [
                        sym("if"),
                        [sym(">="), sym("retries"), 64n],
                        [sym("set!"), sym("failed"), 1n],
                        [sym("sys-void"), sym("nanosleep"), sym("retry_ts"), 0n]
                      ]
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("retries"), 0n],
                      [
                        sym("if"),
                        [sym("and"), [sym("<"), sym("rc"), 0n], [sym("!="), sym("rc"), -4n], [sym("!="), sym("rc"), -62n]],
                        [sym("set!"), sym("failed"), 1n]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_uring_fail", sym("sb"), sym("r")],
        [sym("tailcall"), "rt_acr_reactor_entry", sym("sb")]
      ]
    ]
  ];
}

/** Return the close-release routines: a ring owner's multishot poll pins its socket until that owner runs the cancel. */
// local
function xaAcrReactorCloseRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_drain_locked",
      [[sym("r"), sym("i64")], [sym("tk"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("live"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 264n]],
          [
            sym("left"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 240n], 8192n], 0n],
              0n,
              [sym("+"), [sym("shr"), [sym("if"), [sym("<"), sym("live"), 0n], 0n, sym("live")], 3n], 4n]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">"), sym("left"), 0n],
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n], 0n]
          ],
          [sym("ret"), 1n]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym(">"), sym("left"), 0n],
            [sym("!="), [sym("and"), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 4n], 0n]
          ],
          [sym("call-void"), "rt_acr_uring_wait", sym("r"), 0n],
          [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
          [sym("ret"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n, 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 296n, sym("tk")],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_close_sync",
      [[sym("sp"), sym("i64")], [sym("moved"), sym("i64")], [sym("req"), sym("i64")]],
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
          ],
          [
            sym("n"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("moved"), 0n],
              1n,
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
            ]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let"),
            [
              [
                sym("sb"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("moved"), 0n],
                  sym("sp"),
                  [sym("+"), sym("shs"), [sym("shl"), sym("i"), 7n]]
                ]
              ],
              [sym("r"), sym("i64"), 0n],
              [sym("tk"), sym("i64"), 0n],
              [sym("own"), sym("i64"), 0n],
              [sym("bad"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_spin_lock", sym("sb")],
            [
              sym("set!"),
              sym("r"),
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]
              ]
            ],
            [
              sym("set!"),
              sym("bad"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("r"), 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
                ],
                1n,
                0n
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("bad"), 0n],
                [sym("!="), sym("r"), 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n], 0n]
              ],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("req"), 0n],
                    [
                      sym("!="),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 296n],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 288n]
                    ]
                  ],
                  [
                    sym("progn"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n, 1n],
                    [sym("set!"), sym("tk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 288n]]
                  ]
                ],
                [sym("set!"), sym("own"), [sym("call"), "rt_acr_uring_local_p", sym("sb")]],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("own"), 0n], [sym("!="), sym("tk"), 0n]],
                  [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("own"), 0n],
                    [
                      sym("or"),
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n], 0n],
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n], 0n]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("bad"),
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")], 0n],
                      1n,
                      0n
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("sb")],
            [sym("if"), [sym("!="), sym("bad"), 0n], [sym("call-void"), "rt_acr_uring_retire", sym("sb")]],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("tk"), 0n], [sym("=="), sym("own"), 0n]],
              [sym("call-void"), "rt_acr_uring_await_ack", sym("sb"), sym("r"), sym("tk")]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_await_ack",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("tk"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [
            sym("warr"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
          ],
          [
            sym("w"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("warr"), 0n],
              0n,
              [
                sym("+"),
                sym("warr"),
                [sym("*"), [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 1n], 192n]
              ]
            ]
          ],
          [
            sym("cw"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ],
          [
            sym("wid"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("cw"), 0n],
              -1n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n]
            ]
          ],
          [
            sym("me"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("wid"), 0n],
                [
                  sym(">="),
                  sym("wid"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
                ]
              ],
              0n,
              [
                sym("+"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n],
                [sym("shl"), sym("wid"), 7n]
              ]
            ]
          ],
          [sym("i"), sym("i64"), 0n],
          [sym("t0"), sym("i64"), 0n],
          [sym("tp"), sym("i64"), 0n],
          [sym("tick"), sym("i64"), -1n],
          [sym("now"), sym("i64"), 0n],
          [sym("bad"), sym("i64"), 0n],
          [sym("done"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 20000n],
        [
          sym("while"),
          [sym("=="), sym("done"), 0n],
          [
            sym("if"),
            [sym(">="), sym("i"), 64n],
            [
              sym("progn"),
              [sym("set!"), sym("now"), [sym("call"), "rt_w1s_now_ns"]],
              [sym("if"), [sym("=="), sym("t0"), 0n], [sym("set!"), sym("t0"), sym("now")]]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym(">="), sym("i"), 64n],
              [
                sym("or"),
                [sym("=="), sym("w"), 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n], 2n],
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], sym("tick")]
              ]
            ],
            [
              sym("progn"),
              [sym("set!"), sym("tp"), sym("now")],
              [
                sym("if"),
                [sym("!="), sym("w"), 0n],
                [sym("set!"), sym("tick"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n]]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_lock", sym("sb")],
          [
            sym("let*"),
            [
              [
                sym("on"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n], sym("r")],
                  1n,
                  0n
                ]
              ],
              [
                sym("ack"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("on"), 0n],
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 296n],
                  0n
                ]
              ]
            ],
            [
              sym("set!"),
              sym("bad"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("on"), 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
                ],
                1n,
                0n
              ]
            ],
            [
              sym("set!"),
              sym("done"),
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("on"), 0n],
                  [sym("!="), sym("bad"), 0n],
                  [sym(">="), [sym("-"), sym("ack"), sym("tk")], 0n],
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 304n],
                    [sym("+"), sym("ack"), 1n]
                  ]
                ],
                1n,
                0n
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("done"), 0n],
                [sym("!="), sym("t0"), 0n],
                [
                  sym("or"),
                  [sym("<"), sym("now"), sym("t0")],
                  [sym(">"), [sym("-"), sym("now"), sym("t0")], 1000000000n],
                  [sym(">"), [sym("-"), sym("now"), sym("tp")], 50000000n]
                ]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 304n, [sym("+"), sym("ack"), 1n]],
                [sym("set!"), sym("done"), 1n]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("if"), [sym("!="), sym("bad"), 0n], [sym("call-void"), "rt_acr_uring_retire", sym("sb")]],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("done"), 0n], [sym("!="), sym("me"), 0n]],
            [sym("call-void"), "rt_acr_uring_close_sync", sym("me"), 0n, 0n]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("done"), 0n], [sym("<"), sym("i"), 64n]],
            [sym("spin-hint")]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("done"), 0n],
              [sym(">="), sym("i"), 64n],
              [sym("=="), [sym("and"), sym("i"), 255n], 0n]
            ],
            [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("done"), 0n], [sym(">="), sym("i"), 64n]],
            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ]
  ];
}

/** Return Alien-S v2 routines shared by the sharded reactor threads. */
// local
function xaAcrReactorCoreRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_monotonic_ns",
      [[sym("unused"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">="), sym("now"), 0n],
            [sym("=="), [sym("sar"), [sym("shl"), sym("now"), 3n], 3n], sym("now")]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("now"), 3n]]]
        ],
        [
          sym("ret"),
          [sym("call-rt"), "rt_u64_to_val", [sym("if"), [sym("<"), sym("now"), 0n], 0n, sym("now")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_shard_ptr",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("hp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdsh_ptr", sym("fd")]]],
        [
          sym("if"),
          [sym("!="), sym("hp"), 0n],
          [
            sym("let"),
            [
              [
                sym("h"),
                sym("i64"),
                [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n], 255n]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("h"), 0n],
              [
                sym("ret"),
                [
                  sym("+"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n],
                  [sym("shl"), [sym("-"), sym("h"), 1n], 7n]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_acr_reactor_default_shard", sym("fd")]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_default_shard",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("ns"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nshards"]], 0n]
          ],
          [
            sym("base"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]], 0n]
          ]
        ],
        [sym("if"), [sym("or"), [sym("<="), sym("ns"), 0n], [sym("=="), sym("base"), 0n]], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("mask"), sym("i64"), [sym("-"), sym("ns"), 1n]],
            [sym("nfd"), sym("i64"), [sym("if"), [sym("<"), sym("fd"), 0n], 0n, sym("fd")]],
            [
              sym("idx"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("ns"), sym("mask")], 0n],
                [sym("and"), sym("nfd"), sym("mask")],
                [sym("urem"), sym("nfd"), sym("ns")]
              ]
            ]
          ],
          [sym("ret"), [sym("+"), sym("base"), [sym("shl"), sym("idx"), 7n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_fdsh_ptr",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">="), sym("fd"), 65536n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), 0n]],
        [sym("ret"), [sym("+"), [sym("+"), sym("tbl"), 16n], [sym("shl"), sym("fd"), 6n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_lock_home",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("while"),
        [sym("=="), 1n, 1n],
        [
          sym("let"),
          [[sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")]]],
          [sym("call-void"), "rt_spin_lock", sym("sp")],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")], sym("sp")],
            [sym("ret"), sym("sp")]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sp")]
        ]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_rehome",
      [
        [sym("sp"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("hp"), sym("i64")],
        [sym("cell"), sym("i64")],
        [sym("want"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("base"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("base"), 0n],
            [
              sym(">"),
              sym("want"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40n], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]],
              0n
            ],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let*"),
          [
            [sym("stp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]],
            [sym("wt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 24n]],
            [
              sym("st"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("stp")], 0n]]
            ],
            [
              sym("r"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64n], 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n]
              ]
            ],
            [
              sym("nsb"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("want"), 0n],
                [sym("call"), "rt_acr_reactor_default_shard", sym("fd")],
                [sym("+"), sym("base"), [sym("shl"), [sym("-"), sym("want"), 1n], 7n]]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("wt"), 0n],
              [sym("!="), sym("want"), 0n],
              [sym("<"), [sym("shr"), sym("cell"), 8n], 1n]
            ],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, [sym("+"), sym("cell"), 256n]],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("wt"), 0n],
              [sym("!="), [sym("call"), "rt_acr_uring_forget_locked", sym("sp"), sym("fd")], 0n]
            ],
            [sym("ret"), 3n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), sym("wt"), 0n],
              [sym("and"), [sym("!="), sym("r"), 0n], [sym("=="), [sym("and"), sym("st"), 128n], 0n]]
            ],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("stp")],
                0n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [
                    sym("or"),
                    [sym("and"), sym("st"), -224n],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("r"), 0n],
                        [
                          sym("!="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 296n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 288n]
                        ]
                      ],
                      32n,
                      0n
                    ]
                  ]
                ]
              ],
              [
                sym("store-rel"),
                sym("i32"),
                [sym("i64->ptr"), sym("stp")],
                4n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [
                    sym("+"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("stp")], 4n]],
                    1n
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("wt"), 0n],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, sym("want")],
              [sym("ret"), 1n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("st"), 128n], 0n],
            [
              sym("let"),
              [
                [
                  sym("nws"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("want"), 0n], [sym("<="), sym("nws"), 1n]],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, sym("want")],
                  [sym("ret"), 1n]
                ]
              ],
              [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), sym("hp")],
                0n,
                [
                  sym("+"),
                  [
                    sym("urem"),
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_home_rr"]], 0n, 1n],
                    sym("nws")
                  ],
                  1n
                ]
              ],
              [sym("ret"), 2n]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("want"), 0n], [sym("<"), [sym("shr"), sym("cell"), 8n], 1n]],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, [sym("+"), sym("cell"), 256n]],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("held"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("want"), 0n],
              [sym("progn"), [sym("call-void"), "rt_spin_lock", sym("nsb")], [sym("set!"), sym("held"), 1n]],
              [
                sym("let-mv"),
                [[sym("_seen"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("nsb")], 0n, 0n, 1n],
                [sym("if"), sym("ok"), [sym("set!"), sym("held"), 1n]]
              ]
            ],
            [sym("if"), [sym("=="), sym("held"), 0n], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [sym("ev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                [sym("g1"), sym("i64"), [sym("and"), [sym("+"), [sym("shr"), sym("st"), 8n], 1n], 16777215n]],
                [sym("gen"), sym("i64"), [sym("if"), [sym("=="), sym("g1"), 0n], 1n, sym("g1")]],
                [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nsb")], 8n]]
              ],
              [
                sym("call-void"),
                "rt_acr_reactor_pack_ev",
                sym("ev"),
                2147491847n,
                [sym("or"), [sym("shl"), sym("gen"), 32n], [sym("+"), sym("fd"), 1n]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("rc"),
                    sym("i64"),
                    [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1n, sym("fd"), sym("ev")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("rc"), -17n],
                  [
                    sym("set!"),
                    sym("rc"),
                    [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3n, sym("fd"), sym("ev")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("rc"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("nsb")], [sym("ret"), 0n]]
                ]
              ],
              [
                sym("call"),
                "rt_acr_sys_epoll_ctl",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n],
                2n,
                sym("fd"),
                0n
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("stp")],
                0n,
                [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("gen"), 8n], [sym("and"), sym("st"), 255n]]]
              ]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, sym("want")],
            [sym("call-void"), "rt_spin_unlock", sym("nsb")],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_lock_route",
      [[sym("fd"), sym("i64")], [sym("persist"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("hp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdsh_ptr", sym("fd")]],
          [
            sym("cw"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("persist"), 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
              0n
            ]
          ],
          [sym("moves"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let*"),
            [
              [
                sym("tag"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("hp"), 0n],
                  0n,
                  [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n], 255n]
                ]
              ],
              [
                sym("shs"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("tag"), 0n],
                  0n,
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
                ]
              ],
              [
                sym("sp"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("tag"), 0n],
                  [sym("call"), "rt_acr_reactor_default_shard", sym("fd")],
                  [sym("+"), sym("shs"), [sym("shl"), [sym("-"), sym("tag"), 1n], 7n]]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_lock", sym("sp")],
            [
              sym("let"),
              [
                [
                  sym("cell"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), sym("hp"), 0n],
                    0n,
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("and"), sym("cell"), 255n], sym("tag")],
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64n], sym("tag")]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("hp"), 0n],
                      [sym(">="), sym("moves"), 2n],
                      [sym("=="), sym("persist"), 0n]
                    ],
                    [sym("ret"), sym("sp")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("cw"), 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("workers"),
                          sym("i64"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("=="), sym("tag"), 1n],
                          [sym("!="), sym("workers"), 0n],
                          [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n],
                            1n
                          ],
                          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("workers")], 176n], 0n]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("rh"),
                              sym("i64"),
                              [sym("call"), "rt_acr_reactor_rehome", sym("sp"), sym("fd"), sym("hp"), sym("cell"), 0n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("rh"), 0n],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_spin_unlock", sym("sp")],
                              [
                                sym("if"),
                                [sym("=="), sym("rh"), 3n],
                                [sym("call-void"), "rt_acr_uring_retire", sym("sp")],
                                [sym("set!"), sym("moves"), [sym("+"), sym("moves"), 1n]]
                              ],
                              [sym("continue")]
                            ]
                          ]
                        ]
                      ],
                      [sym("ret"), sym("sp")]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("want"),
                        sym("i64"),
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n], 1n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("want"), sym("tag")],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("!="), sym("cell"), sym("tag")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, sym("tag")]
                        ],
                        [sym("ret"), sym("sp")]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("rh"),
                          sym("i64"),
                          [sym("call"), "rt_acr_reactor_rehome", sym("sp"), sym("fd"), sym("hp"), sym("cell"), sym("want")]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rh"), 0n], [sym("ret"), sym("sp")]],
                      [
                        sym("if"),
                        [sym("=="), sym("rh"), 3n],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_spin_unlock", sym("sp")],
                          [sym("call-void"), "rt_acr_uring_retire", sym("sp")],
                          [sym("continue")]
                        ]
                      ],
                      [
                        sym("set!"),
                        sym("moves"),
                        [sym("if"), [sym("=="), sym("rh"), 2n], 2n, [sym("+"), sym("moves"), 1n]]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("sp")]
          ]
        ]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_pack_ev",
      [[sym("ev_ptr"), sym("i64")], [sym("ev_mask"), sym("i64")], [sym("data_val"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("store"),
        sym("i32"),
        [sym("i64->ptr"), sym("ev_ptr")],
        0n,
        [sym("trunc"), sym("i32"), sym("ev_mask")]
      ],
      [
        sym("if"),
        [sym("=="), [sym("arch-id")], 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_ptr")], 4n, sym("data_val")],
        [
          sym("progn"),
          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("ev_ptr")], 4n, [sym("trunc"), sym("i32"), 0n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_ptr")], 8n, sym("data_val")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_fdwt_ptr",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">="), sym("fd"), 65536n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), 0n]],
        [sym("ret"), [sym("+"), [sym("+"), sym("tbl"), 8n], [sym("shl"), sym("fd"), 6n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_heap_place",
      [[sym("hp"), sym("i64")], [sym("i"), sym("i64")], [sym("dl"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("e"), sym("i64"), [sym("+"), sym("hp"), [sym("shl"), sym("i"), 4n]]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n, sym("dl")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 8n, sym("w")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n, [sym("+"), sym("i"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_heap_up",
      [[sym("hp"), sym("i64")], [sym("i0"), sym("i64")], [sym("dl"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), sym("i0")]],
        [
          sym("while"),
          [sym(">"), sym("i"), 0n],
          [
            sym("let*"),
            [
              [sym("p"), sym("i64"), [sym("shr"), [sym("-"), sym("i"), 1n], 1n]],
              [sym("pe"), sym("i64"), [sym("+"), sym("hp"), [sym("shl"), sym("p"), 4n]]],
              [sym("pdl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe")], 0n]]
            ],
            [sym("if"), [sym("<="), sym("pdl"), sym("dl")], [sym("break")]],
            [
              sym("call-void"),
              "rt_acr_reactor_heap_place",
              sym("hp"),
              sym("i"),
              sym("pdl"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe")], 8n]
            ],
            [sym("set!"), sym("i"), sym("p")]
          ]
        ],
        [sym("call-void"), "rt_acr_reactor_heap_place", sym("hp"), sym("i"), sym("dl"), sym("w")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_heap_down",
      [
        [sym("hp"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("i0"), sym("i64")],
        [sym("dl"), sym("i64")],
        [sym("w"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), sym("i0")]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("c"), sym("i64"), [sym("+"), [sym("shl"), sym("i"), 1n], 1n]]],
            [sym("if"), [sym(">="), sym("c"), sym("n")], [sym("break")]],
            [
              sym("let"),
              [
                [
                  sym("cdl"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), sym("c"), 4n]]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("<"), [sym("+"), sym("c"), 1n], sym("n")],
                [
                  sym("let"),
                  [
                    [
                      sym("rdl"),
                      sym("i64"),
                      [
                        sym("load"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), [sym("+"), sym("c"), 1n], 4n]]],
                        0n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("rdl"), sym("cdl")],
                    [
                      sym("progn"),
                      [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]],
                      [sym("set!"), sym("cdl"), sym("rdl")]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("<="), sym("dl"), sym("cdl")], [sym("break")]],
              [
                sym("call-void"),
                "rt_acr_reactor_heap_place",
                sym("hp"),
                sym("i"),
                sym("cdl"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), sym("c"), 4n]]], 8n]
              ],
              [sym("set!"), sym("i"), sym("c")]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_reactor_heap_place", sym("hp"), sym("i"), sym("dl"), sym("w")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_heap_push",
      [[sym("sb"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 112n]],
          [sym("hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n]]
        ],
        [
          sym("if"),
          [sym(">="), sym("n"), sym("cap")],
          [
            sym("let"),
            [
              [
                sym("ncap"),
                sym("i64"),
                [sym("if"), [sym("=="), sym("cap"), 0n], 256n, [sym("shl"), sym("cap"), 1n]]
              ]
            ],
            [sym("if"), [sym(">"), sym("ncap"), 268435456n], [sym("ret"), -12n]],
            [
              sym("let"),
              [
                [
                  sym("nb"),
                  sym("i64"),
                  [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("ncap"), 4n], 3n, 34n, -1n, 0n]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("nb"), 0n], [sym("u>"), sym("nb"), -4096n]],
                [sym("ret"), -12n]
              ],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("nb")],
                  [sym("i64->ptr"), sym("hp")],
                  [sym("shl"), sym("n"), 4n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("hp"), 0n],
                [sym("sys-void"), sym("munmap"), sym("hp"), [sym("shl"), sym("cap"), 4n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n, sym("nb")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 112n, sym("ncap")],
              [sym("set!"), sym("hp"), sym("nb")]
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n, [sym("+"), sym("n"), 1n]],
        [
          sym("call-void"),
          "rt_acr_reactor_heap_up",
          sym("hp"),
          sym("n"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n],
          sym("w")
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_heap_remove",
      [[sym("sb"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n]],
          [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n]],
          [sym("hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n, 0n],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("hi"), 0n], [sym(">"), sym("hi"), sym("cnt")]],
          [sym("ret")]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), [sym("-"), sym("hi"), 1n], 4n]]],
              8n
            ],
            sym("w")
          ],
          [sym("ret")]
        ],
        [
          sym("let"),
          [
            [sym("i"), sym("i64"), [sym("-"), sym("hi"), 1n]],
            [sym("n"), sym("i64"), [sym("-"), sym("cnt"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104n, sym("n")],
          [
            sym("if"),
            [sym("=="), sym("n"), 0n],
            [
              sym("let"),
              [
                [
                  sym("hint"),
                  sym("i64"),
                  [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n], 32n, 40n]
                ]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sb"), sym("hint")]], 0n, 0n]
            ]
          ],
          [sym("if"), [sym("=="), sym("i"), sym("n")], [sym("ret")]],
          [
            sym("let*"),
            [
              [sym("le"), sym("i64"), [sym("+"), sym("hp"), [sym("shl"), sym("n"), 4n]]],
              [sym("ldl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("le")], 0n]],
              [sym("lw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("le")], 8n]]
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
                    sym("load"),
                    sym("i64"),
                    [
                      sym("i64->ptr"),
                      [sym("+"), sym("hp"), [sym("shl"), [sym("shr"), [sym("-"), sym("i"), 1n], 1n], 4n]]
                    ],
                    0n
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_reactor_heap_up", sym("hp"), sym("i"), sym("ldl"), sym("lw")],
              [sym("call-void"), "rt_acr_reactor_heap_down", sym("hp"), sym("n"), sym("i"), sym("ldl"), sym("lw")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_link_locked",
      [[sym("whd"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("old_hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("old_hd")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n, 0n],
        [
          sym("if"),
          [sym("!="), sym("old_hd"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old_hd")], 8n, sym("w")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n, sym("w")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n, 0n],
        [
          sym("let"),
          [
            [
              sym("wp"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_reactor_fdwt_ptr",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("wp"), 0n],
            [
              sym("let"),
              [[sym("fh"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n, sym("fh")],
              [
                sym("if"),
                [sym("!="), sym("fh"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fh")], 128n, sym("w")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n, sym("w")]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("sb"), sym("i64"), [sym("-"), sym("whd"), 24n]],
          [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("owner"), 0n],
          [
            sym("let"),
            [
              [
                sym("cw"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("cw"), 0n],
                [
                  sym("=="),
                  [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n], 1n],
                  sym("owner")
                ]
              ],
              [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), sym("sb")],
                32n,
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n], 1n]
              ],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n, 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_unlink_locked",
      [[sym("whd"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n], 0n],
        [sym("call-void"), "rt_acr_reactor_heap_remove", [sym("-"), sym("whd"), 24n], sym("w")]
      ],
      [
        sym("let"),
        [
          [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]],
          [sym("prv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n]],
          [
            sym("wp"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_reactor_fdwt_ptr",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("prv"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prv")], 0n, sym("nxt")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n, sym("nxt")]
        ],
        [
          sym("if"),
          [sym("!="), sym("nxt"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], 8n, sym("prv")]
        ],
        [
          sym("if"),
          [sym("!="), sym("wp"), 0n],
          [
            sym("let"),
            [
              [sym("fn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]],
              [sym("fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("fp"), 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 120n, sym("fn")],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n], sym("w")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n, sym("fn")]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("fn"), 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fn")], 128n, sym("fp")]
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n, 0n],
        [
          sym("let"),
          [[sym("sb"), sym("i64"), [sym("-"), sym("whd"), 24n]]],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n],
            [
              sym("let"),
              [
                [sym("ring"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]],
                [
                  sym("remaining"),
                  sym("i64"),
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n], 1n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("ring"), 0n],
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ring")], 280n], sym("w")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ring")], 280n, sym("nxt")]
              ],
              [
                sym("if"),
                [sym("=="), sym("remaining"), 0n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80n, 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n, sym("remaining")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_fd_iter",
      [[sym("whd"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]]],
        [
          sym("if"),
          [sym("=="), sym("wp"), 0n],
          [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n], 0n]
        ],
        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n], 120n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_rearm_or_del_locked",
      [[sym("whd"), sym("i64")], [sym("epfd"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("c0"), sym("i64")], [sym("noff"), sym("i64")]],
        [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
        [
          sym("let"),
          [[sym("cur"), sym("i64"), sym("c0")], [sym("mask"), sym("i64"), 0n], [sym("rep"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("fd")],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n], 0n]
              ],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("mask"),
                  [sym("or"), sym("mask"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                ],
                [sym("if"), [sym("=="), sym("rep"), 0n], [sym("set!"), sym("rep"), sym("cur")]]
              ]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("noff")]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("rep"), 0n],
            [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 2n, sym("fd"), 0n],
            [
              sym("let"),
              [[sym("ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
              [
                sym("call-void"),
                "rt_acr_reactor_pack_ev",
                sym("ev_i"),
                [sym("or"), sym("mask"), 1073741824n],
                [
                  sym("or"),
                  [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rep")], 136n], 32n],
                  [sym("+"), sym("fd"), 1n]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("rc"),
                    sym("i64"),
                    [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3n, sym("fd"), sym("ev_i")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("rc"), -2n],
                  [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1n, sym("fd"), sym("ev_i")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_fdst_ptr",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">="), sym("fd"), 65536n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), 0n]],
        [sym("ret"), [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_fdep_ptr",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">="), sym("fd"), 65536n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), 0n]],
        [sym("ret"), [sym("+"), [sym("+"), sym("tbl"), 4n], [sym("shl"), sym("fd"), 6n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_fd_et_locked",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]],
        [sym("if"), [sym("=="), sym("sp"), 0n], [sym("ret"), 0n]],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("!="),
              [
                sym("and"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]],
                128n
              ],
              0n
            ],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wake_list",
      [[sym("wake_head"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), sym("wake_head")]],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40n]]
            ],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208n, 1n],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56n, 1n],
            [sym("call-void"), "rt_acr_wake_from_io", sym("act")],
            [sym("call-void"), "rt_acr_desc_release", sym("act")],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_timeout_ns",
      [[sym("dl"), sym("i64")], [sym("now"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("dl"), 0n], [sym("ret"), -1n]],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("now"), 0n], [sym("<="), sym("dl"), sym("now")]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [[sym("d"), sym("i64"), [sym("-"), sym("dl"), sym("now")]]],
        [sym("ret"), [sym("if"), [sym(">="), sym("d"), 1000000000n], 1000000000n, sym("d")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_epoll_wait",
      [
        [sym("epfd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("ts"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("android"),
          [
            sym("if"),
            [sym("<="), sym("ns"), 0n],
            [sym("tailcall"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64n, sym("ns"), 0n, 8n]
          ],
          [
            sym("tailcall"),
            "rt_acr_sys_epoll_pwait",
            sym("epfd"),
            sym("buf"),
            64n,
            [sym("sdiv"), [sym("+"), sym("ns"), 999999n], 1000000n],
            0n,
            8n
          ]
        ],
        [
          sym("portable"),
          [
            sym("if"),
            [sym("<="), sym("ns"), 0n],
            [sym("tailcall"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64n, sym("ns"), 0n, 8n]
          ],
          [
            sym("let"),
            [[sym("disabled"), sym("i64"), [sym("sym-addr"), "acr_reactor_no_pwait2"]]],
            [
              sym("if"),
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("disabled")], 0n], 0n],
              [
                sym("let"),
                [[sym("sec"), sym("i64"), [sym("if"), [sym(">="), sym("ns"), 1000000000n], 1n, 0n]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, sym("sec")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("ts")],
                  8n,
                  [sym("-"), sym("ns"), [sym("*"), sym("sec"), 1000000000n]]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rc"),
                      sym("i64"),
                      [sym("call"), "rt_acr_sys_epoll_pwait2", sym("epfd"), sym("buf"), 64n, sym("ts"), 0n, 8n]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("rc"), -38n],
                      [sym("!="), sym("rc"), -1n],
                      [sym("!="), sym("rc"), -13n]
                    ],
                    [sym("ret"), sym("rc")]
                  ],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("disabled")], 0n, 1n]
                ]
              ]
            ]
          ],
          [
            sym("tailcall"),
            "rt_acr_sys_epoll_pwait",
            sym("epfd"),
            sym("buf"),
            64n,
            [sym("sdiv"), [sym("+"), sym("ns"), 999999n], 1000000n],
            0n,
            8n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_poll_shard_ex",
      [
        [sym("w"), sym("i64")],
        [sym("sid"), sym("i64")],
        [sym("blocking"), sym("i64")],
        [sym("timer_dl"), sym("i64")],
        [sym("take_first"), sym("i64")],
        [sym("out_act"), sym("i64")]
      ],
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
            [
              sym("nsh"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("sid"), 0n], [sym(">="), sym("sid"), sym("nsh")]],
            [sym("ret")]
          ],
          [
            sym("let"),
            [[sym("sh"), sym("i64"), [sym("+"), sym("shs"), [sym("shl"), sym("sid"), 7n]]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32n], 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 48n], 0n]
              ],
              [sym("ret")]
            ],
            [
              sym("let"),
              [[sym("held"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("=="), sym("held"), 0n],
                [
                  sym("let-mv"),
                  [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sh")], 88n, 0n, 1n],
                  [
                    sym("if"),
                    sym("ok"),
                    [sym("set!"), sym("held"), 1n],
                    [sym("if"), [sym("=="), sym("blocking"), 0n], [sym("ret")], [sym("spin-hint")]]
                  ]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("first_act"), sym("i64"), 0n],
                [sym("ndl"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 40n]],
                [
                  sym("now"),
                  sym("i64"),
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("!="), sym("ndl"), 0n],
                      [sym("and"), [sym("!="), sym("blocking"), 0n], [sym(">"), sym("timer_dl"), 0n]]
                    ],
                    [sym("call"), "rt_w1s_now_ns"],
                    0n
                  ]
                ],
                [sym("ns"), sym("i64"), 0n],
                [sym("do_wait"), sym("i64"), 1n]
              ],
              [
                sym("while"),
                [
                  sym("and"),
                  [sym("!="), sym("ndl"), 0n],
                  [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("ndl")]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("sh")],
                [
                  sym("let-mv"),
                  [[sym("next"), sym("i64")], [sym("wake"), sym("i64")]],
                  [
                    sym("call"),
                    "rt_acr_reactor_expire_locked",
                    sym("sh"),
                    [sym("if"), [sym("<"), sym("now"), 0n], 9223372036854775807n, sym("now")],
                    0n
                  ],
                  [sym("call-void"), "rt_spin_unlock", sym("sh")],
                  [sym("set!"), sym("ndl"), sym("next")],
                  [
                    sym("if"),
                    [sym("!="), sym("wake"), 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("first"),
                          sym("i64"),
                          [
                            sym("call"),
                            "rt_acr_wake_batch_on_worker",
                            sym("w"),
                            sym("wake"),
                            [sym("if"), [sym("=="), sym("first_act"), 0n], sym("take_first"), 0n]
                          ]
                        ]
                      ],
                      [sym("if"), [sym("!="), sym("first"), 0n], [sym("set!"), sym("first_act"), sym("first")]]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("first_act"), 0n],
                  [sym("!="), sym("do_wait"), 0n],
                  [sym("!="), sym("blocking"), 0n]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("early"),
                      sym("i64"),
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym(">"), sym("timer_dl"), 0n],
                          [sym("or"), [sym("=="), sym("ndl"), 0n], [sym("<"), sym("timer_dl"), sym("ndl")]]
                        ],
                        sym("timer_dl"),
                        sym("ndl")
                      ]
                    ]
                  ],
                  [sym("set!"), sym("ns"), [sym("call"), "rt_acr_reactor_timeout_ns", sym("early"), sym("now")]],
                  [
                    sym("xchg"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("sh")],
                    72n,
                    [
                      sym("if"),
                      [sym("<"), sym("ns"), 0n],
                      0n,
                      [
                        sym("+"),
                        sym("now"),
                        [sym("*"), [sym("sdiv"), [sym("+"), sym("ns"), 999999n], 1000000n], 1000000n]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("ndl2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 40n]]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("ndl2"), 0n],
                        [sym("or"), [sym("=="), sym("early"), 0n], [sym("<"), sym("ndl2"), sym("early")]]
                      ],
                      [
                        sym("progn"),
                        [sym("if"), [sym("=="), sym("now"), 0n], [sym("set!"), sym("now"), [sym("call"), "rt_w1s_now_ns"]]],
                        [sym("set!"), sym("ns"), [sym("call"), "rt_acr_reactor_timeout_ns", sym("ndl2"), sym("now")]],
                        [
                          sym("xchg"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("sh")],
                          72n,
                          [
                            sym("+"),
                            sym("now"),
                            [sym("*"), [sym("sdiv"), [sym("+"), sym("ns"), 999999n], 1000000n], 1000000n]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n], 2n],
                    [sym("set!"), sym("do_wait"), 0n]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("ring"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sh")], 48n]]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("ring"), 0n],
                    [sym("=="), sym("first_act"), 0n],
                    [sym("!="), sym("do_wait"), 0n]
                  ],
                  [
                    sym("let*"),
                    [
                      [
                        sym("own"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("=="), sym("sid"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]],
                          1n,
                          0n
                        ]
                      ],
                      [
                        sym("wake"),
                        sym("i64"),
                        [sym("call"), "rt_acr_uring_inline_poll", sym("sh"), sym("ring"), sym("ns"), sym("own")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("wake"), 0n],
                      [
                        sym("set!"),
                        sym("first_act"),
                        [sym("call"), "rt_acr_wake_batch_on_worker", sym("w"), sym("wake"), sym("take_first")]
                      ]
                    ],
                    [sym("set!"), sym("do_wait"), 0n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("first_act"), 0n], [sym("!="), sym("do_wait"), 0n]],
                [
                  sym("let*"),
                  [
                    [sym("ev_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024n]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                    [
                      sym("n"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_acr_reactor_epoll_wait",
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sh")], 8n],
                        sym("ev_buf"),
                        sym("ns"),
                        sym("ts")
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("n"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_spin_lock", sym("sh")],
                      [
                        sym("let-mv"),
                        [[sym("wake"), sym("i64")], [sym("info"), sym("i64")]],
                        [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sh"), sym("ev_buf"), sym("n"), 0n],
                        [sym("call-void"), "rt_spin_unlock", sym("sh")],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("!="), [sym("and"), sym("info"), 1n], 0n],
                            [sym("=="), sym("sid"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]]
                          ],
                          [sym("call-void"), "rt_acr_reactor_evfd_drain", sym("sh")]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("wake"), 0n],
                          [
                            sym("set!"),
                            sym("first_act"),
                            [sym("call"), "rt_acr_wake_batch_on_worker", sym("w"), sym("wake"), sym("take_first")]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("blocking"), 0n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sh")], 72n, 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sh")], 88n, 0n],
              [
                sym("if"),
                [sym("!="), sym("out_act"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_act")], 0n, sym("first_act")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_poll_shard",
      [
        [sym("w"), sym("i64")],
        [sym("blocking"), sym("i64")],
        [sym("timer_dl"), sym("i64")],
        [sym("take_first"), sym("i64")],
        [sym("out_act"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_acr_reactor_poll_shard_ex",
        sym("w"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n],
        sym("blocking"),
        sym("timer_dl"),
        sym("take_first"),
        sym("out_act")
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_peer_stalled",
      [[sym("w"), sym("i64")], [sym("sid"), sym("i64")], [sym("own"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("snap"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n], 125440n],
              [sym("shl"), [sym("and"), sym("sid"), 63n], 4n]
            ]
          ],
          [sym("tk"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("own")], 144n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("tk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0n]],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0n, sym("tk")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8n, 0n],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("let"),
          [
            [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
            [sym("t0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("t0"), 0n],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("snap")],
                8n,
                [sym("if"), [sym("<="), sym("now"), 0n], 1n, sym("now")]
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("now"), sym("t0")],
                [sym(">="), [sym("-"), sym("now"), sym("t0")], 200000n]
              ],
              1n,
              0n
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_steal_poll_peers",
      [
        [sym("w"), sym("i64")],
        [sym("take_first"), sym("i64")],
        [sym("out_act"), sym("i64")],
        [sym("out_dl"), sym("i64")]
      ],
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
          ],
          [
            sym("nsh"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
          ],
          [
            sym("warr"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
          ],
          [
            sym("nw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("shs"), 0n],
            [sym("<="), sym("nsh"), 1n],
            [sym("=="), sym("warr"), 0n],
            [sym("<="), sym("nw"), 1n]
          ],
          [sym("ret")]
        ],
        [
          sym("let"),
          [
            [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n]],
            [sym("lim"), sym("i64"), [sym("if"), [sym("<"), sym("nsh"), sym("nw")], sym("nsh"), sym("nw")]],
            [sym("now_p"), sym("i64"), 0n],
            [sym("sid"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("sid"), sym("lim")],
            [
              sym("if"),
              [sym("!="), sym("sid"), sym("wid")],
              [
                sym("let"),
                [[sym("sh"), sym("i64"), [sym("+"), sym("shs"), [sym("shl"), sym("sid"), 7n]]]],
                [
                  sym("if"),
                  [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32n], 0n],
                  [
                    sym("let"),
                    [[sym("own"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("sid"), 192n]]]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("own")], 176n], 2n],
                        [sym("!="), [sym("call"), "rt_acr_reactor_peer_stalled", sym("w"), sym("sid"), sym("own")], 0n]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_acr_reactor_poll_shard_ex",
                          sym("w"),
                          sym("sid"),
                          0n,
                          0n,
                          sym("take_first"),
                          sym("out_act")
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("!="), sym("out_act"), 0n],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("out_act")], 0n], 0n]
                          ],
                          [sym("ret")]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("out_dl"), 0n],
                        [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32n], 0n],
                        [
                          sym("or"),
                          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("own")], 176n], 2n],
                          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 80n], 0n]
                        ]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("=="), sym("now_p"), 0n],
                          [sym("set!"), sym("now_p"), [sym("call"), "rt_w1s_now_ns"]]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("now_p"), 0n],
                          [
                            sym("let*"),
                            [
                              [sym("sdl"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 40n]],
                              [sym("cap_dl"), sym("i64"), [sym("+"), sym("now_p"), 2000000n]],
                              [
                                sym("want"),
                                sym("i64"),
                                [
                                  sym("if"),
                                  [sym("and"), [sym(">"), sym("sdl"), sym("now_p")], [sym("<"), sym("sdl"), sym("cap_dl")]],
                                  sym("sdl"),
                                  sym("cap_dl")
                                ]
                              ],
                              [sym("cur_d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("out_dl")], 0n]]
                            ],
                            [
                              sym("if"),
                              [sym("or"), [sym("=="), sym("cur_d"), 0n], [sym("<"), sym("want"), sym("cur_d")]],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_dl")], 0n, sym("want")]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("sid"), [sym("+"), sym("sid"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_del_fd",
      [[sym("fd"), sym("i64")], [sym("sync"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let*"),
        [
          [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_lock_home", sym("fd")]],
          [sym("epfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n]]
        ],
        [
          sym("let"),
          [
            [sym("whd"), sym("i64"), [sym("+"), sym("sp"), 24n]],
            [sym("wake_head"), sym("i64"), 0n],
            [sym("moved"), sym("i64"), 0n],
            [
              sym("ring"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64n], 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n]
              ]
            ],
            [
              sym("retire"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64n], 0n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n], 0n]
                ],
                [sym("call"), "rt_acr_uring_forget_locked", sym("sp"), sym("fd")],
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("retire"), 0n],
              [sym("!="), sym("ring"), 0n],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ring")], 392n], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ring")], 232n], 0n],
              [sym("!="), [sym("call"), "rt_acr_uring_local_p", sym("sp")], 0n]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sp"), sym("ring")], 0n],
              [sym("set!"), sym("retire"), 1n]
            ]
          ],
          [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 2n, sym("fd"), 0n],
          [
            sym("let*"),
            [
              [sym("stp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]],
              [
                sym("st"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("stp"), 0n],
                  0n,
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("stp")], 0n]]
                ]
              ]
            ],
            [sym("set!"), sym("moved"), [sym("and"), sym("st"), 32n]],
            [
              sym("if"),
              [sym("!="), sym("stp"), 0n],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("stp")],
                0n,
                [sym("trunc"), sym("i32"), [sym("and"), sym("st"), -256n]]
              ]
            ]
          ],
          [
            sym("let-mv"),
            [[sym("c0"), sym("i64")], [sym("noff"), sym("i64")]],
            [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), sym("c0")]],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("nxt"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("noff")]], 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("fd")],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n], 1n],
                        [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sp"), sym("cur"), -9n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48n, -9n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("wake_head")],
                          [sym("set!"), sym("wake_head"), sym("cur")]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("hp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdsh_ptr", sym("fd")]]],
            [
              sym("if"),
              [sym("!="), sym("hp"), 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, 0n]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sp")],
          [sym("if"), [sym("!="), sym("retire"), 0n], [sym("call-void"), "rt_acr_uring_retire", sym("sp")]],
          [
            sym("if"),
            [sym("!="), sym("wake_head"), 0n],
            [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("sync"), 0n],
              [sym("or"), [sym("!="), sym("ring"), 0n], [sym("!="), sym("moved"), 0n]]
            ],
            [sym("call-void"), "rt_acr_uring_close_sync", sym("sp"), sym("moved"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_cancel_where",
      [[sym("off"), sym("i64")], [sym("key"), sym("i64")], [sym("res"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [
            sym("ns"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nshards"]], 0n]
          ],
          [
            sym("base"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]], 0n]
          ],
          [sym("si"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("and"), [sym(">"), sym("ns"), 0n], [sym("!="), sym("base"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("si"), sym("ns")],
            [
              sym("let*"),
              [
                [sym("sb"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("si"), 7n]]],
                [sym("rlk"), sym("i64"), sym("sb")],
                [sym("epfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n]],
                [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
                [sym("wake_head"), sym("i64"), 0n]
              ],
              [sym("call-void"), "rt_spin_lock", sym("rlk")],
              [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n]]],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [
                    sym("let"),
                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("off")]], 0n],
                          sym("key")
                        ],
                        [
                          sym("and"),
                          [sym("=="), sym("off"), 64n],
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 80n], sym("key")]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("wfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]]],
                        [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                        [
                          sym("if"),
                          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n], 0n],
                          [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sb"), sym("cur"), sym("res")],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym("=="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("wfd")], 0n],
                              [sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("wfd")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48n, sym("res")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("wake_head")],
                            [sym("set!"), sym("wake_head"), sym("cur")]
                          ]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("cur"), sym("nxt")]
                  ]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("rlk")],
              [
                sym("if"),
                [sym("!="), sym("wake_head"), 0n],
                [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
              ]
            ],
            [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
          ]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("wshs"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ],
          [
            sym("nwsh"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("wshs"), 0n], [sym(">"), sym("nwsh"), 0n]],
          [
            sym("let"),
            [[sym("ws"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("ws"), sym("nwsh")],
              [
                sym("let"),
                [
                  [sym("sh"), sym("i64"), [sym("+"), sym("wshs"), [sym("shl"), sym("ws"), 7n]]],
                  [sym("wh2"), sym("i64"), 0n],
                  [sym("retire"), sym("i64"), 0n]
                ],
                [sym("call-void"), "rt_spin_lock", sym("sh")],
                [
                  sym("let*"),
                  [
                    [sym("swhd"), sym("i64"), [sym("+"), sym("sh"), 24n]],
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("swhd")], 0n]]
                  ],
                  [
                    sym("while"),
                    [sym("!="), sym("cur"), 0n],
                    [
                      sym("let"),
                      [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("off")]], 0n],
                            sym("key")
                          ],
                          [
                            sym("and"),
                            [sym("=="), sym("off"), 64n],
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 80n], sym("key")]
                          ]
                        ],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("swhd"), sym("cur")],
                          [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n], 2n],
                            [
                              sym("let*"),
                              [
                                [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                                [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("=="), sym("off"), 40n],
                                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n], 0n]
                                ],
                                [
                                  sym("set!"),
                                  sym("retire"),
                                  [sym("or"), sym("retire"), [sym("call"), "rt_acr_uring_forget_locked", sym("sh"), sym("fd")]]
                                ],
                                [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sh"), sym("cur")]
                              ]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48n, sym("res")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("wh2")],
                          [sym("set!"), sym("wh2"), sym("cur")]
                        ]
                      ],
                      [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("sh")],
                [sym("if"), [sym("!="), sym("retire"), 0n], [sym("call-void"), "rt_acr_uring_retire", sym("sh")]],
                [sym("if"), [sym("!="), sym("wh2"), 0n], [sym("call-void"), "rt_acr_reactor_wake_list", sym("wh2")]]
              ],
              [sym("set!"), sym("ws"), [sym("+"), sym("ws"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_cancel_key",
      [[sym("close_key"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), sym("close_key"), 0n],
        [sym("call-void"), "rt_acr_reactor_cancel_where", 64n, sym("close_key"), -9n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_cancel_key_fd",
      [[sym("close_key"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("close_key"), 0n], [sym("ret")]],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]]],
        [
          sym("if"),
          [sym("=="), sym("wp"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_reactor_cancel_where", 64n, sym("close_key"), -9n],
            [sym("ret")]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_lock_home", sym("fd")]],
            [sym("rlk"), sym("i64"), sym("sp")],
            [sym("epfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n]],
            [sym("whd"), sym("i64"), [sym("+"), sym("sp"), 24n]],
            [sym("wake_head"), sym("i64"), 0n],
            [sym("hit"), sym("i64"), 0n],
            [sym("cur"), sym("i64"), 0n]
          ],
          [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n]],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 120n]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 64n], sym("close_key")],
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 80n], sym("close_key")]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n], 2n],
                    [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sp"), sym("cur")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n], 1n],
                    [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sp"), sym("cur"), -9n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48n, -9n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("wake_head")],
                      [sym("set!"), sym("wake_head"), sym("cur")],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112n], 0n],
                        [sym("set!"), sym("hit"), 1n]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("hit"), 0n],
              [sym("=="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0n]
            ],
            [sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("fd")]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("rlk")],
          [
            sym("if"),
            [sym("!="), sym("wake_head"), 0n],
            [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
          ],
          [sym("fence")],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_k2n"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_acr_reactor_cancel_where", 64n, sym("close_key"), -9n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_cancel_actor",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), sym("act"), 0n],
        [sym("call-void"), "rt_acr_reactor_cancel_where", 40n, sym("act"), -4n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_expire",
      [[sym("sb"), sym("i64")], [sym("now"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("while"),
        [sym("=="), 1n, 1n],
        [sym("call-void"), "rt_spin_lock", sym("sb")],
        [
          sym("let-mv"),
          [[sym("next"), sym("i64")], [sym("wake"), sym("i64")]],
          [sym("call"), "rt_acr_reactor_expire_locked", sym("sb"), sym("now"), 0n],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [
            sym("if"),
            [sym("!="), sym("wake"), 0n],
            [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("next"), 0n], [sym(">"), sym("next"), sym("now")]],
            [sym("ret"), sym("next")]
          ]
        ]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_cache_edge_locked",
      [[sym("sp"), sym("i64")], [sym("rev"), sym("i64")], [sym("taken"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("rev"), 8219n], 0n],
        [
          sym("let"),
          [
            [
              sym("e1"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 4n]]
            ]
          ],
          [
            sym("store-rel"),
            sym("i32"),
            [sym("i64->ptr"), sym("sp")],
            4n,
            [
              sym("trunc"),
              sym("i32"),
              [
                sym("or"),
                [
                  sym("or"),
                  [sym("and"), [sym("+"), sym("e1"), 1n], 2147483647n],
                  [sym("and"), sym("e1"), 2147483648n]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 8218n], 0n], 2147483648n, 0n]
              ]
            ]
          ]
        ]
      ],
      [
        sym("store"),
        sym("i32"),
        [sym("i64->ptr"), sym("sp")],
        0n,
        [
          sym("trunc"),
          sym("i32"),
          [
            sym("or"),
            [
              sym("or"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]],
              [sym("if"), [sym("=="), sym("taken"), 0n], [sym("and"), sym("rev"), 24n], 0n]
            ],
            [sym("and"), [sym("and"), sym("rev"), 5n], [sym("xor"), sym("taken"), -1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_dispatch_locked",
      [
        [sym("sb"), sym("i64")],
        [sym("ev_buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("wake0"), sym("i64")]
      ],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n]],
          [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
          [sym("stride"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 12n, 16n]],
          [sym("data_off"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 4n, 8n]],
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
          ],
          [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]],
          [sym("w_ready"), sym("i64"), sym("wake0")],
          [sym("drain"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let*"),
            [
              [sym("ep"), sym("i64"), [sym("+"), sym("ev_buf"), [sym("*"), sym("i"), sym("stride")]]],
              [
                sym("rev"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0n]],
                  4294967295n
                ]
              ],
              [sym("dat"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("data_off")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("dat"), 0n],
              [sym("set!"), sym("drain"), 1n],
              [
                sym("let*"),
                [
                  [sym("wfd"), sym("i64"), [sym("-"), [sym("and"), sym("dat"), 4294967295n], 1n]],
                  [
                    sym("slot"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("u<"), sym("wfd"), 65536n],
                      [sym("+"), sym("tbl"), [sym("shl"), sym("wfd"), 6n]],
                      0n
                    ]
                  ],
                  [
                    sym("tag"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("slot"), 0n],
                      0n,
                      [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 16n], 255n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym(">"), sym("dat"), 0n],
                    [sym(">="), sym("wfd"), 0n],
                    [sym("=="), sym("tag"), sym("owner")]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("egen"), sym("i64"), [sym("shr"), sym("dat"), 32n]],
                      [sym("sp"), sym("i64"), sym("slot")],
                      [
                        sym("st"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("=="), sym("sp"), 0n],
                          0n,
                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]]
                        ]
                      ],
                      [sym("et"), sym("i64"), [sym("and"), sym("st"), 128n]],
                      [sym("taken"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [
                        sym("if"),
                        [sym("!="), sym("et"), 0n],
                        [sym("=="), sym("egen"), [sym("shr"), sym("st"), 8n]],
                        [sym(">="), sym("egen"), 1073741824n]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("c2"),
                            sym("i64"),
                            [
                              sym("if"),
                              [sym("=="), sym("slot"), 0n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n]
                            ]
                          ],
                          [sym("noff"), sym("i64"), [sym("if"), [sym("=="), sym("slot"), 0n], 0n, 120n]]
                        ],
                        [
                          sym("let"),
                          [[sym("matched"), sym("i64"), 0n]],
                          [
                            sym("while"),
                            [sym("!="), sym("c2"), 0n],
                            [
                              sym("let"),
                              [
                                [
                                  sym("n2"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("c2"), sym("noff")]], 0n]
                                ]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 16n], sym("wfd")],
                                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 112n], 0n],
                                  [
                                    sym("or"),
                                    [sym("!="), sym("et"), 0n],
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 136n], sym("egen")]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [[sym("em"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 24n]]],
                                  [sym("set!"), sym("matched"), 1n],
                                  [
                                    sym("if"),
                                    [
                                      sym("or"),
                                      [sym("!="), [sym("and"), sym("em"), sym("rev")], 0n],
                                      [sym("!="), [sym("and"), sym("rev"), 24n], 0n],
                                      [
                                        sym("and"),
                                        [sym("!="), [sym("and"), sym("em"), 1n], 0n],
                                        [sym("!="), [sym("and"), sym("rev"), 8192n], 0n]
                                      ]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("set!"), sym("taken"), [sym("or"), sym("taken"), sym("em")]],
                                      [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("c2")],
                                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c2")], 48n, sym("rev")],
                                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c2")], 0n, sym("w_ready")],
                                      [sym("set!"), sym("w_ready"), sym("c2")]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("set!"), sym("c2"), sym("n2")]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("et"), 0n], [sym("!="), [sym("and"), sym("rev"), 8219n], 0n]],
                            [
                              sym("let*"),
                              [
                                [sym("epp"), sym("i64"), [sym("+"), sym("slot"), 4n]],
                                [
                                  sym("e1"),
                                  sym("i64"),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0n]]
                                ]
                              ],
                              [
                                sym("store-rel"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("epp")],
                                0n,
                                [
                                  sym("trunc"),
                                  sym("i32"),
                                  [
                                    sym("or"),
                                    [
                                      sym("or"),
                                      [sym("and"), [sym("+"), sym("e1"), 1n], 2147483647n],
                                      [sym("and"), sym("e1"), 2147483648n]
                                    ],
                                    [sym("if"), [sym("!="), [sym("and"), sym("rev"), 8218n], 0n], 2147483648n, 0n]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("et"), 0n],
                            [
                              sym("store"),
                              sym("i32"),
                              [sym("i64->ptr"), sym("sp")],
                              0n,
                              [
                                sym("trunc"),
                                sym("i32"),
                                [
                                  sym("or"),
                                  [
                                    sym("or"),
                                    sym("st"),
                                    [sym("if"), [sym("=="), sym("taken"), 0n], [sym("and"), sym("rev"), 24n], 0n]
                                  ],
                                  [sym("and"), [sym("and"), sym("rev"), 5n], [sym("xor"), sym("taken"), -1n]]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("matched"), 0n],
                              [sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("wfd")]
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
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("w_ready"), sym("drain")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_dispatch",
      [[sym("sb"), sym("i64")], [sym("ev_buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_spin_lock", sym("sb")],
      [
        sym("let-mv"),
        [[sym("wake"), sym("i64")], [sym("info"), sym("i64")]],
        [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("ev_buf"), sym("n"), 0n],
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [
          sym("if"),
          [sym("!="), sym("wake"), 0n],
          [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
        ],
        [sym("ret"), sym("info")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_entry",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n]],
          [sym("ev_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024n]]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("need_drain"), sym("i64"), 0n],
          [sym("spin"), sym("i64"), 0n],
          [
            sym("rspin"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_rspin"]], 0n]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("impl"),
            [
              sym("acr-lib"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_lib_stopping"]], 0n],
                  0n
                ],
                [sym("break")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("need_drain"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_acr_reactor_evfd_drain", sym("sb")],
              [sym("set!"), sym("need_drain"), 0n]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("next"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n]],
              [
                sym("now"),
                sym("i64"),
                [sym("if"), [sym("=="), sym("next"), 0n], 0n, [sym("call"), "rt_w1s_now_ns"]]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("next"), 0n],
                [sym("or"), [sym("<"), sym("now"), 0n], [sym("<="), sym("next"), sym("now")]]
              ],
              [
                sym("set!"),
                sym("next"),
                [
                  sym("call"),
                  "rt_acr_reactor_expire",
                  sym("sb"),
                  [sym("if"), [sym("<"), sym("now"), 0n], 9223372036854775807n, sym("now")]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("ns"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym(">"), sym("spin"), 0n],
                    0n,
                    [sym("call"), "rt_acr_reactor_timeout_ns", sym("next"), sym("now")]
                  ]
                ],
                [
                  sym("n"),
                  sym("i64"),
                  [sym("call"), "rt_acr_reactor_epoll_wait", sym("epfd"), sym("ev_buf"), sym("ns"), sym("ts")]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("<"), sym("n"), 0n], [sym("!="), sym("n"), -4n]],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
                  [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n]
                ]
              ],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [
                  sym("progn"),
                  [
                    sym("set!"),
                    sym("need_drain"),
                    [sym("and"), [sym("call"), "rt_acr_reactor_dispatch", sym("sb"), sym("ev_buf"), sym("n")], 1n]
                  ],
                  [sym("set!"), sym("spin"), sym("rspin")]
                ],
                [sym("if"), [sym(">"), sym("spin"), 0n], [sym("set!"), sym("spin"), [sym("-"), sym("spin"), 1n]]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_ensure",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [sym("call-void"), "rt_w2p_enter_multicore"],
      [
        sym("let"),
        [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_reactor_init_lock"]]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
            0n
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
        ],
        [
          sym("let*"),
          [
            [
              sym("uring_req"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_uring"]],
                19n,
                0n,
                0n,
                1n
              ]
            ],
            [
              sym("explicit_n"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_reactors"]],
                19n,
                0n,
                1n,
                16n
              ]
            ],
            [
              sym("sim_on"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("or"),
                  [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
                    0n
                  ],
                  [sym("!="), [sym("call"), "rt_acr_parse_sim_seed"], 0n]
                ],
                1n,
                0n
              ]
            ],
            [
              sym("inline_ring"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("uring_req"), 0n],
                  [sym("=="), sym("explicit_n"), 0n],
                  [sym("=="), sym("sim_on"), 0n]
                ],
                [sym("call"), "rt_acr_uring_choose_mode"],
                0n
              ]
            ],
            [
              sym("nshards"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("explicit_n"), 0n],
                sym("explicit_n"),
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("uring_req"), 0n], [sym("=="), sym("inline_ring"), 0n]],
                  4n,
                  1n
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("shards"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("shards"), 0n], [sym("u>"), sym("shards"), -4096n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                [sym("ret")]
              ]
            ],
            [
              sym("let"),
              [[sym("fst"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4194304n, 3n, 34n, -1n, 0n]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("fst"), 0n], [sym("u>"), sym("fst"), -4096n]],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("shards"), 4096n],
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                  [sym("ret")]
                ]
              ],
              [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]],
                0n,
                sym("fst")
              ],
              [
                sym("let"),
                [
                  [
                    sym("rspin_n"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_acr_parse_env_u64",
                      [sym("val->i64"), [sym("data"), "acr_d_env_rspin"]],
                      23n,
                      0n,
                      0n,
                      4096n
                    ]
                  ]
                ],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_rspin"]],
                  0n,
                  sym("rspin_n")
                ]
              ],
              [
                sym("let"),
                [[sym("si"), sym("i64"), 0n], [sym("ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
                [
                  sym("while"),
                  [sym("<"), sym("si"), sym("nshards")],
                  [
                    sym("impl"),
                    [
                      sym("apple"),
                      [
                        sym("let*"),
                        [
                          [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7n]]],
                          [sym("epfd"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288n]]
                        ],
                        [
                          sym("if"),
                          [sym("<"), sym("epfd"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                            [sym("ret")]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n, sym("epfd")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16n, -1n]
                      ]
                    ],
                    [
                      sym("portable"),
                      [
                        sym("let*"),
                        [
                          [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7n]]],
                          [sym("epfd"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288n]]
                        ],
                        [
                          sym("if"),
                          [sym("<"), sym("epfd"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                            [sym("ret")]
                          ]
                        ],
                        [
                          sym("let"),
                          [[sym("evfd"), sym("i64"), [sym("call"), "rt_acr_sys_eventfd2", 0n, 526336n]]],
                          [
                            sym("if"),
                            [sym("<"), sym("evfd"), 0n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("epfd")],
                              [sym("call-void"), "rt_spin_unlock", sym("lk")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                              [sym("ret")]
                            ]
                          ],
                          [sym("call-void"), "rt_acr_reactor_pack_ev", sym("ev_i"), 1n, 0n],
                          [
                            sym("if"),
                            [sym("<"), [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1n, sym("evfd"), sym("ev_i")], 0n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("evfd")],
                              [sym("sys-void"), sym("close"), sym("epfd")],
                              [sym("call-void"), "rt_spin_unlock", sym("lk")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                              [sym("ret")]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n, sym("epfd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16n, sym("evfd")]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
                ],
                [
                  sym("impl"),
                  [sym("apple"), [sym("progn")]],
                  [sym("android"), [sym("progn")]],
                  [
                    sym("portable"),
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("uring_req"), 0n], [sym("=="), sym("inline_ring"), 0n]],
                      [sym("call-void"), "rt_acr_uring_init_shards", sym("shards"), sym("nshards")]
                    ]
                  ]
                ],
                [sym("set!"), sym("si"), 0n],
                [
                  sym("while"),
                  [sym("<"), sym("si"), sym("nshards")],
                  [
                    sym("impl"),
                    [
                      sym("apple"),
                      [
                        sym("let"),
                        [
                          [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7n]]],
                          [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                          [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("tc"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                            [sym("ret")]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("<"),
                            [
                              sym("call"),
                              "rt_pal_thread_spawn_tc",
                              [sym("sym-addr"), "rt_acr_reactor_entry"],
                              sym("sb"),
                              sym("tc"),
                              sym("tid_out")
                            ],
                            0n
                          ],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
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
                          [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7n]]],
                          [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                          [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("tc"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                            [sym("ret")]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("<"),
                            [
                              sym("call"),
                              "rt_pal_thread_spawn_tc",
                              [sym("sym-addr"), "rt_acr_reactor_entry"],
                              sym("sb"),
                              sym("tc"),
                              sym("tid_out")
                            ],
                            0n
                          ],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                            [sym("ret")]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("portable"),
                      [
                        sym("let"),
                        [
                          [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7n]]],
                          [sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 524288n, 3n, 34n, -1n, 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                            [sym("ret")]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096n, 0n], 0n],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                            [sym("ret")]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("tc"),
                              sym("i64"),
                              [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 65536n], 0n, 0n, 0n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("tc"), 0n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                              [sym("call-void"), "rt_spin_unlock", sym("lk")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                              [sym("ret")]
                            ]
                          ],
                          [
                            sym("let*"),
                            [
                              [sym("ring"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n]],
                              [
                                sym("entry"),
                                sym("i64"),
                                [
                                  sym("if"),
                                  [sym("=="), sym("ring"), 0n],
                                  [sym("sym-addr"), "rt_acr_reactor_entry"],
                                  [sym("sym-addr"), "rt_acr_uring_entry"]
                                ]
                              ],
                              [
                                sym("tid"),
                                sym("i64"),
                                [
                                  sym("call"),
                                  "rt_clone_thread",
                                  sym("entry"),
                                  sym("sb"),
                                  [sym("+"), sym("stk"), 524272n],
                                  sym("tc")
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("<"), sym("tid"), 0n],
                              [
                                sym("progn"),
                                [sym("if"), [sym("!="), sym("ring"), 0n], [sym("call-void"), "rt_acr_uring_dispose", sym("ring")]],
                                [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                                [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                [sym("ret")]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
                ],
                [
                  sym("impl"),
                  [sym("apple"), [sym("progn")]],
                  [
                    sym("portable"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("sim_on"), 0n],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("shards")], 40n], 0n]
                      ],
                      [
                        sym("let*"),
                        [
                          [
                            sym("nw0"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
                          ],
                          [
                            sym("ncpu_r"),
                            sym("i64"),
                            [sym("if"), [sym(">"), sym("nw0"), 0n], sym("nw0"), [sym("call"), "rt_w2p_count_online_cpus"]]
                          ],
                          [
                            sym("def_wr"),
                            sym("i64"),
                            [
                              sym("if"),
                              [sym("<="), sym("ncpu_r"), 0n],
                              1n,
                              [sym("if"), [sym(">"), sym("ncpu_r"), 4n], 4n, sym("ncpu_r")]
                            ]
                          ],
                          [
                            sym("nw_sh"),
                            sym("i64"),
                            [
                              sym("if"),
                              [sym(">"), sym("nw0"), 0n],
                              sym("nw0"),
                              [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_r_env_workers"]],
                                18n,
                                sym("def_wr"),
                                1n,
                                64n
                              ]
                            ]
                          ],
                          [sym("wbytes"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nw_sh"), 7n], 4095n], -4096n]],
                          [sym("wshs"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("wbytes"), 3n, 34n, -1n, 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym(">"), sym("wshs"), 0n], [sym("u<="), sym("wshs"), -4096n]],
                          [
                            sym("let"),
                            [[sym("wi"), sym("i64"), 0n], [sym("ok_w"), sym("i64"), 1n]],
                            [
                              sym("while"),
                              [sym("<"), sym("wi"), sym("nw_sh")],
                              [
                                sym("let*"),
                                [
                                  [sym("wsh"), sym("i64"), [sym("+"), sym("wshs"), [sym("shl"), sym("wi"), 7n]]],
                                  [sym("wep"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288n]],
                                  [
                                    sym("wev"),
                                    sym("i64"),
                                    [sym("if"), [sym(">="), sym("wep"), 0n], [sym("call"), "rt_acr_sys_eventfd2", 0n, 526336n], -1n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("or"), [sym("<"), sym("wep"), 0n], [sym("<"), sym("wev"), 0n]],
                                  [
                                    sym("progn"),
                                    [sym("if"), [sym(">="), sym("wep"), 0n], [sym("sys-void"), sym("close"), sym("wep")]],
                                    [sym("set!"), sym("ok_w"), 0n],
                                    [sym("break")]
                                  ]
                                ],
                                [sym("call-void"), "rt_acr_reactor_pack_ev", sym("ev_i"), 1n, 0n],
                                [
                                  sym("if"),
                                  [sym("<"), [sym("call"), "rt_acr_sys_epoll_ctl", sym("wep"), 1n, sym("wev"), sym("ev_i")], 0n],
                                  [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("wev")],
                                    [sym("sys-void"), sym("close"), sym("wep")],
                                    [sym("set!"), sym("ok_w"), 0n],
                                    [sym("break")]
                                  ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 8n, sym("wep")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 16n, sym("wev")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 64n, [sym("+"), sym("wi"), 1n]]
                              ],
                              [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 1n]]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("ok_w"), 0n],
                              [
                                sym("progn"),
                                [
                                  sym("if"),
                                  [sym("!="), sym("inline_ring"), 0n],
                                  [
                                    sym("let"),
                                    [[sym("ri"), sym("i64"), 0n]],
                                    [
                                      sym("while"),
                                      [sym("<"), sym("ri"), sym("nw_sh")],
                                      [
                                        sym("let"),
                                        [
                                          [
                                            sym("ring"),
                                            sym("i64"),
                                            [sym("call"), "rt_acr_uring_open", 1n, [sym("-"), sym("inline_ring"), 1n]]
                                          ]
                                        ],
                                        [
                                          sym("store"),
                                          sym("i64"),
                                          [sym("i64->ptr"), [sym("+"), sym("wshs"), [sym("shl"), sym("ri"), 7n]]],
                                          48n,
                                          sym("ring")
                                        ]
                                      ],
                                      [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("store-rel"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]],
                                  0n,
                                  sym("nw_sh")
                                ],
                                [
                                  sym("store-rel"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]],
                                  0n,
                                  sym("wshs")
                                ]
                              ],
                              [
                                sym("let"),
                                [[sym("ci"), sym("i64"), 0n]],
                                [
                                  sym("while"),
                                  [sym("<"), sym("ci"), sym("wi")],
                                  [
                                    sym("let"),
                                    [[sym("wsh"), sym("i64"), [sym("+"), sym("wshs"), [sym("shl"), sym("ci"), 7n]]]],
                                    [sym("sys-void"), sym("close"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 16n]],
                                    [sym("sys-void"), sym("close"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 8n]]
                                  ],
                                  [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("wshs"), sym("wbytes")]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nshards"]],
                  0n,
                  sym("nshards")
                ],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]],
                  0n,
                  sym("shards")
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n, 1n],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_test_stat",
      [[sym("which"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("which"), 5n], [sym("tailcall"), "rt_acr_uring_probe_multi"]],
      [
        sym("if"),
        [sym("=="), sym("which"), 8n],
        [
          sym("ret"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_eexist"]], 0n]
        ]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("u>"), sym("which"), 13n],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
            0n
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("ws"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ],
          [
            sym("nw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
          ],
          [sym("i"), sym("i64"), 0n],
          [sym("n"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("ws"), 0n], [sym("<"), sym("i"), sym("nw")]],
          [
            sym("let"),
            [[sym("sb"), sym("i64"), [sym("+"), sym("ws"), [sym("shl"), sym("i"), 7n]]]],
            [sym("call-void"), "rt_spin_lock", sym("sb")],
            [
              sym("let"),
              [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
              [
                sym("if"),
                [sym("!="), sym("r"), 0n],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("which"), 7n], [sym("=="), sym("which"), 11n]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 240n], 8192n], 0n],
                      [
                        sym("or"),
                        [sym("=="), sym("which"), 7n],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n], 0n]
                      ]
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym(">="), sym("which"), 9n],
                    [
                      sym("set!"),
                      sym("n"),
                      [
                        sym("+"),
                        sym("n"),
                        [
                          sym("load"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("r")],
                          [
                            sym("if"),
                            [sym("=="), sym("which"), 12n],
                            264n,
                            [
                              sym("if"),
                              [sym("=="), sym("which"), 13n],
                              312n,
                              [sym("+"), 248n, [sym("shl"), [sym("-"), sym("which"), 9n], 3n]]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("which"), 4n],
                      [
                        sym("let"),
                        [[sym("sp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 184n]]],
                        [
                          sym("while"),
                          [sym("!="), sym("sp"), 0n],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("=="), sym("which"), 4n],
                              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56n], 0n]
                            ],
                            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                          ],
                          [sym("set!"), sym("sp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40n]]
                        ]
                      ],
                      [
                        sym("set!"),
                        sym("n"),
                        [
                          sym("+"),
                          sym("n"),
                          [
                            sym("if"),
                            [sym("=="), sym("which"), 0n],
                            1n,
                            [
                              sym("load"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("r")],
                              [sym("+"), 184n, [sym("shl"), sym("which"), 3n]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("sb")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_shards",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("base"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]], 0n]
          ],
          [
            sym("ns"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nshards"]], 0n]
          ],
          [sym("i"), sym("i64"), 0n],
          [sym("n"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("ns")],
          [
            sym("if"),
            [
              sym("!="),
              [
                sym("load-acq"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 7n]]],
                40n
              ],
              0n
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("let"),
          [
            [
              sym("ws"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
            ],
            [
              sym("nw"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
            ]
          ],
          [sym("set!"), sym("i"), 0n],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("ws"), 0n], [sym("<"), sym("i"), sym("nw")]],
            [
              sym("if"),
              [
                sym("!="),
                [
                  sym("load-acq"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("ws"), [sym("shl"), sym("i"), 7n]]],
                  48n
                ],
                0n
              ],
              [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wait_fd_key",
      [
        [sym("fd"), sym("i64")],
        [sym("events_mask"), sym("i64")],
        [sym("timeout_ms"), sym("i64")],
        [sym("close_key"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), -9n]],
      [
        sym("if"),
        [sym("=="), sym("timeout_ms"), 0n],
        [
          sym("let"),
          [[sym("pfd"), sym("ptr"), [sym("alloca"), 8n]], [sym("ts"), sym("ptr"), [sym("alloca"), 16n]]],
          [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
          [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), sym("events_mask")]],
          [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
          [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
          [sym("store"), sym("i64"), sym("ts"), 8n, 0n],
          [
            sym("let"),
            [
              [
                sym("prc"),
                sym("i64"),
                [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("prc"), 0n],
              [
                sym("ret"),
                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6n]], 65535n]
              ],
              [sym("ret"), sym("prc")]
            ]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("dl"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym(">"), sym("timeout_ms"), 0n],
          [
            sym("let"),
            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
            [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), sym("now")]],
            [
              sym("let"),
              [
                [
                  sym("tc"),
                  sym("i64"),
                  [sym("if"), [sym(">"), sym("timeout_ms"), 86400000n], 86400000n, sym("timeout_ms")]
                ]
              ],
              [sym("set!"), sym("dl"), [sym("+"), sym("now"), [sym("*"), sym("tc"), 1000000n]]]
            ]
          ]
        ],
        [
          sym("tailcall"),
          "rt_acr_reactor_wait_impl",
          sym("fd"),
          sym("events_mask"),
          sym("dl"),
          sym("close_key"),
          0n,
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wait_fd_dl",
      [
        [sym("fd"), sym("i64")],
        [sym("events_mask"), sym("i64")],
        [sym("dl_ns"), sym("i64")],
        [sym("close_key"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), -9n]],
      [
        sym("tailcall"),
        "rt_acr_reactor_wait_impl",
        sym("fd"),
        sym("events_mask"),
        [sym("if"), [sym("<"), sym("dl_ns"), 0n], 0n, sym("dl_ns")],
        sym("close_key"),
        0n,
        1n
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wait_fd_tok",
      [
        [sym("fd"), sym("i64")],
        [sym("events_mask"), sym("i64")],
        [sym("dl_ns"), sym("i64")],
        [sym("close_key"), sym("i64")],
        [sym("dtok"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), -9n]],
      [
        sym("tailcall"),
        "rt_acr_reactor_wait_impl",
        sym("fd"),
        sym("events_mask"),
        [sym("if"), [sym("<"), sym("dl_ns"), 0n], 0n, sym("dl_ns")],
        sym("close_key"),
        0n,
        [sym("or"), 1n, [sym("shl"), sym("dtok"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wait_fd_rel",
      [
        [sym("fd"), sym("i64")],
        [sym("events_mask"), sym("i64")],
        [sym("rel_p"), sym("i64")],
        [sym("close_key"), sym("i64")],
        [sym("dtok"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), -9n]],
      [
        sym("tailcall"),
        "rt_acr_reactor_wait_impl",
        sym("fd"),
        sym("events_mask"),
        [sym("-"), 0n, sym("rel_p")],
        sym("close_key"),
        0n,
        [sym("or"), 1n, [sym("shl"), sym("dtok"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wait_op",
      [
        [sym("fd"), sym("i64")],
        [sym("events_mask"), sym("i64")],
        [sym("deadline"), sym("i64")],
        [sym("tmo_ms"), sym("i64")],
        [sym("close_key"), sym("i64")],
        [sym("key2"), sym("i64")]
      ],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), -9n, sym("deadline")]],
      [
        sym("if"),
        [sym("<"), sym("tmo_ms"), 0n],
        [
          sym("let"),
          [
            [
              sym("r0"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                0n,
                sym("close_key"),
                sym("key2"),
                1n
              ]
            ]
          ],
          [sym("ret"), sym("r0"), sym("deadline")]
        ]
      ],
      [
        sym("let-mv"),
        [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
        [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
        [sym("if"), [sym("<"), sym("w2"), 0n], [sym("ret"), 0n, sym("deadline")]],
        [
          sym("let"),
          [
            [
              sym("r2"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                sym("w2"),
                sym("close_key"),
                sym("key2"),
                1n
              ]
            ]
          ],
          [sym("ret"), sym("r2"), sym("d2")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_epoll_link_locked",
      [[sym("sb"), sym("i64")], [sym("w"), sym("i64")], [sym("persist"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n]],
          [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
          [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]],
          [sym("events"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]],
          [sym("ev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), sym("persist"), 0n],
            [sym("!="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0n]
          ],
          [
            sym("let*"),
            [
              [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]],
              [
                sym("st"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("sp"), 0n],
                  0n,
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("sp"), 0n], [sym("ret"), -9n]],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("st"), 128n], 0n],
              [
                sym("let*"),
                [
                  [sym("g1"), sym("i64"), [sym("and"), [sym("+"), [sym("shr"), sym("st"), 8n], 1n], 16777215n]],
                  [sym("gen"), sym("i64"), [sym("if"), [sym("=="), sym("g1"), 0n], 1n, sym("g1")]]
                ],
                [
                  sym("call-void"),
                  "rt_acr_reactor_pack_ev",
                  sym("ev"),
                  2147491847n,
                  [sym("or"), [sym("shl"), sym("gen"), 32n], [sym("+"), sym("fd"), 1n]]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rc"),
                      sym("i64"),
                      [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1n, sym("fd"), sym("ev")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), -17n],
                    [
                      sym("set!"),
                      sym("rc"),
                      [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3n, sym("fd"), sym("ev")]
                    ]
                  ],
                  [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), sym("rc")]]
                ],
                [
                  sym("store-rel"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("sp")],
                  4n,
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("and"),
                      [
                        sym("+"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 4n]],
                        1n
                      ],
                      2147483647n
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("st"),
                  [sym("or"), [sym("shl"), sym("gen"), 8n], [sym("or"), 128n, [sym("and"), sym("st"), 32n]]]
                ],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n, [sym("trunc"), sym("i32"), sym("st")]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("mask"), sym("i64"), [sym("or"), [sym("and"), sym("events"), 5n], 24n]],
                [sym("ready"), sym("i64"), [sym("and"), sym("st"), sym("mask")]]
              ],
              [
                sym("if"),
                [sym("!="), sym("ready"), 0n],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("sp")],
                    0n,
                    [sym("trunc"), sym("i32"), [sym("and"), sym("st"), [sym("xor"), sym("mask"), -1n]]]
                  ],
                  [sym("ret"), sym("ready")]
                ]
              ]
            ],
            [sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")]
          ],
          [
            sym("let"),
            [[sym("comb"), sym("i64"), sym("events")], [sym("gen"), sym("i64"), 0n]],
            [
              sym("let-mv"),
              [[sym("s0"), sym("i64")], [sym("noff"), sym("i64")]],
              [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
              [
                sym("let"),
                [[sym("scan"), sym("i64"), sym("s0")]],
                [
                  sym("while"),
                  [sym("!="), sym("scan"), 0n],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16n], sym("fd")],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 112n], 0n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("set!"),
                        sym("comb"),
                        [sym("or"), sym("comb"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 24n]]
                      ],
                      [sym("set!"), sym("gen"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 136n]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("scan"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("scan"), sym("noff")]], 0n]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("gen"), 0n],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("gen"),
                  [
                    sym("or"),
                    [
                      sym("and"),
                      [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 120n], 1n],
                      1073741823n
                    ],
                    1073741824n
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 120n, sym("gen")]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n, sym("gen")],
            [
              sym("call-void"),
              "rt_acr_reactor_pack_ev",
              sym("ev"),
              [sym("or"), sym("comb"), 1073741824n],
              [sym("or"), [sym("shl"), sym("gen"), 32n], [sym("+"), sym("fd"), 1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1n, sym("fd"), sym("ev")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("rc"), -17n],
                [
                  sym("set!"),
                  sym("rc"),
                  [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3n, sym("fd"), sym("ev")]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), sym("rc")]]
            ],
            [sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wait_impl",
      [
        [sym("fd"), sym("i64")],
        [sym("events_mask"), sym("i64")],
        [sym("dl0"), sym("i64")],
        [sym("close_key"), sym("i64")],
        [sym("key2"), sym("i64")],
        [sym("persist"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("key2"), 0n],
        [
          sym("tailcall"),
          "rt_acr_reactor_wait_park",
          sym("fd"),
          sym("events_mask"),
          sym("dl0"),
          sym("close_key"),
          0n,
          sym("persist")
        ]
      ],
      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_k2n"]], 0n, 1n],
      [sym("fence")],
      [
        sym("let"),
        [
          [
            sym("r"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_reactor_wait_park",
              sym("fd"),
              sym("events_mask"),
              sym("dl0"),
              sym("close_key"),
              sym("key2"),
              sym("persist")
            ]
          ]
        ],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_k2n"]], 0n, -1n],
        [sym("ret"), sym("r")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_publish_wait",
      [
        [sym("sb"), sym("i64")],
        [sym("owner"), sym("i64")],
        [sym("dl"), sym("i64")],
        [sym("on_ring"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("earlier"), sym("i64"), 0n],
          [sym("kick"), sym("i64"), 0n],
          [sym("target"), sym("i64"), 0n],
          [sym("mode"), sym("i64"), 0n],
          [sym("wake_peer"), sym("i64"), 0n]
        ],
        [
          sym("let*"),
          [
            [
              sym("cw"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("owner"), 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
              ]
            ],
            [
              sym("local"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("cw"), 0n],
                  [
                    sym("=="),
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n], 1n],
                    sym("owner")
                  ]
                ],
                1n,
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("dl"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("hint"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), sym("sb"), [sym("if"), [sym("=="), sym("owner"), 0n], 32n, 40n]]]
                ],
                [sym("old"), sym("i64"), [sym("load"), sym("i64"), sym("hint"), 0n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("old"), 0n], [sym("<"), sym("dl"), sym("old")]],
                [
                  sym("progn"),
                  [sym("set!"), sym("earlier"), 1n],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("owner"), 0n], [sym("!="), sym("local"), 0n]],
                    [sym("store-rel"), sym("i64"), sym("hint"), 0n, sym("dl")],
                    [sym("xchg"), sym("i64"), sym("hint"), 0n, sym("dl")]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("owner"), 0n],
            [sym("set!"), sym("kick"), [sym("if"), [sym("=="), sym("on_ring"), 0n], sym("earlier"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("local"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("warr"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("warr"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("set!"),
                      sym("target"),
                      [sym("+"), sym("warr"), [sym("*"), [sym("-"), sym("owner"), 1n], 192n]]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80n, 1n],
                    [sym("set!"), sym("wake_peer"), 1n],
                    [
                      sym("let"),
                      [
                        [
                          sym("sleep_mode"),
                          sym("i64"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 176n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sleep_mode"), 1n],
                        [sym("set!"), sym("mode"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("target")]],
                        [
                          sym("if"),
                          [sym("=="), sym("sleep_mode"), 2n],
                          [
                            sym("set!"),
                            sym("kick"),
                            [sym("or"), sym("earlier"), [sym("if"), [sym("=="), sym("on_ring"), 3n], 1n, 0n]]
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
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [
          sym("if"),
          [sym("!="), sym("mode"), 0n],
          [sym("call-void"), "rt_acr_signal_worker", sym("target"), sym("mode")]
        ],
        [
          sym("if"),
          [sym("!="), sym("wake_peer"), 0n],
          [
            sym("progn"),
            [sym("fence")],
            [
              sym("if"),
              [
                sym("or"),
                [
                  sym("=="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0n],
                  0n
                ],
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n],
                  0n
                ]
              ],
              [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("target")]
            ]
          ]
        ],
        [
          sym("impl"),
          [
            sym("apple"),
            [
              sym("if"),
              [sym("!="), sym("kick"), 0n],
              [
                sym("call-void"),
                "rt_acr_kqueue_wake",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n]
              ]
            ]
          ],
          [
            sym("portable"),
            [sym("if"), [sym("!="), sym("kick"), 0n], [sym("call-void"), "rt_acr_uring_kick", sym("sb")]]
          ]
        ]
      ]
    ]
  ];
}

/** Return the reactor park and wait-fd routines (kept right after xa-acr-reactor-core-routines in the forms order). */
// local
function xaAcrReactorWaitRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_reactor_wait_park",
      [
        [sym("fd"), sym("i64")],
        [sym("events_mask"), sym("i64")],
        [sym("dl0"), sym("i64")],
        [sym("close_key"), sym("i64")],
        [sym("key2"), sym("i64")],
        [sym("persist0"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_acr_reactor_ensure"],
      [
        sym("let*"),
        [
          [sym("persist"), sym("i64"), [sym("and"), sym("persist0"), 1n]],
          [sym("dtok"), sym("i64"), [sym("shr"), sym("persist0"), 1n]],
          [sym("rel_p"), sym("i64"), [sym("if"), [sym("<"), sym("dl0"), 0n], [sym("-"), 0n, sym("dl0")], 0n]],
          [
            sym("tns"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("rel_p"), 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rel_p")], 0n],
              0n
            ]
          ],
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("dl"), sym("i64"), [sym("if"), [sym("<="), sym("dl0"), 0n], 0n, sym("dl0")]],
          [sym("sb"), sym("i64"), [sym("call"), "rt_acr_reactor_lock_route", sym("fd"), sym("persist")]],
          [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]],
          [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]],
          [sym("w"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 152n]]]
        ],
        [
          sym("if"),
          [sym("!="), sym("rel_p"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rel_p")], 0n, 0n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -4n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("close_key"), 0n],
          [
            sym("let"),
            [[sym("ux_bit"), sym("i64"), [sym("shl"), 1n, 62n]]],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("close_key"), sym("ux_bit")], 0n],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("<"), sym("close_key"), 4097n],
                  [sym("u>"), sym("close_key"), 1152921504606846976n],
                  [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", [sym("-"), sym("close_key"), 1n]], 0n]
                ],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -9n]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("uh"),
                    sym("i64"),
                    [sym("-"), [sym("and"), sym("close_key"), [sym("-"), sym("ux_bit"), 1n]], 1n]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("<"), sym("uh"), 4096n],
                    [
                      sym("!="),
                      [
                        sym("load-acq"),
                        sym("i64"),
                        [
                          sym("i64->ptr"),
                          [sym("+"), [sym("sym-addr"), "rt_unix_fd_tab"], [sym("shl"), [sym("and"), sym("uh"), 4095n], 3n]]
                        ],
                        0n
                      ],
                      sym("uh")
                    ]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -9n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("key2"), 0n],
            [
              sym("or"),
              [sym("<"), sym("key2"), 4097n],
              [sym("u>"), sym("key2"), 1152921504606846976n],
              [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", [sym("-"), sym("key2"), 1n]], 0n]
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -9n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("dtok"), 0n],
          [
            sym("let"),
            [[sym("epp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("epp"), 0n],
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0n]],
                  [sym("-"), sym("dtok"), 1n]
                ]
              ],
              [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), 1n]]
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n, 0n],
        [
          sym("if"),
          [sym("!="), sym("rel_p"), 0n],
          [
            sym("let"),
            [
              [
                sym("cw"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("owner"), 0n],
                [sym("!="), sym("cw"), 0n],
                [
                  sym("=="),
                  [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n], 1n],
                  sym("owner")
                ]
              ],
              [
                sym("progn"),
                [sym("set!"), sym("dl"), 1n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n, sym("tns")]
              ],
              [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                  sym("if"),
                  [sym("<"), sym("now"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), 0n]]
                ],
                [sym("set!"), sym("dl"), [sym("+"), sym("now"), sym("tns")]]
              ]
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n, sym("fd")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n, sym("events_mask")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n, sym("dl")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 40n, sym("act")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 64n, sym("close_key")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n, sym("key2")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n, 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 0n],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("dl"), 0n],
            [sym("<"), [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -12n]]
        ],
        [
          sym("let*"),
          [
            [
              sym("ring"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("owner"), 0n], [sym("!="), sym("persist"), 0n]],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n],
                0n
              ]
            ],
            [
              sym("sp"),
              sym("i64"),
              [sym("if"), [sym("!="), sym("ring"), 0n], [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")], 0n]
            ],
            [
              sym("on_ring"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("owner"), 0n],
                  [sym("!="), sym("persist"), 0n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n], 0n]
                ],
                1n,
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("sp"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("st"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [sym("mask"), sym("i64"), [sym("or"), [sym("and"), sym("events_mask"), 5n], 24n]],
                [sym("ready"), sym("i64"), [sym("and"), sym("st"), sym("mask")]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("st"), 128n], 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), sym("ready"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("sp")],
                        0n,
                        [sym("trunc"), sym("i32"), [sym("and"), sym("st"), [sym("xor"), sym("mask"), -1n]]]
                      ],
                      [sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                      [sym("call-void"), "rt_spin_unlock", sym("sb")],
                      [sym("ret"), sym("ready")]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("out"), sym("i64"), [sym("and"), sym("events_mask"), 4n]]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n], 0n],
                        [
                          sym("or"),
                          [sym("=="), sym("out"), 0n],
                          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56n], 0n]
                        ]
                      ],
                      [sym("set!"), sym("on_ring"), 2n],
                      [
                        sym("progn"),
                        [sym("call"), "rt_acr_uring_watch_locked", sym("ring"), sym("sp"), sym("fd"), sym("out")],
                        [sym("set!"), sym("on_ring"), 3n]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("w")],
            112n,
            [sym("if"), [sym("=="), sym("on_ring"), 3n], 2n, sym("on_ring")]
          ],
          [
            sym("if"),
            [sym("!="), sym("on_ring"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")],
              [
                sym("if"),
                [sym("=="), sym("on_ring"), 1n],
                [sym("call-void"), "rt_acr_uring_queue_locked", sym("sb"), sym("w")]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), sym("persist")]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                  [sym("call-void"), "rt_spin_unlock", sym("sb")],
                  [sym("ret"), sym("rc")]
                ]
              ]
            ]
          ],
          [
            sym("call-void"),
            "rt_acr_reactor_publish_wait",
            sym("sb"),
            sym("owner"),
            sym("dl"),
            sym("on_ring")
          ]
        ],
        [sym("call-void"), "rt_acr_park_wait_io", sym("act")],
        [
          sym("while"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n], 0n],
          [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
        ],
        [
          sym("if"),
          [sym("!="), sym("rel_p"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("rel_p")],
            0n,
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n],
              0n
            ]
          ]
        ],
        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_wait_fd",
      [[sym("fd"), sym("i64")], [sym("events_mask"), sym("i64")], [sym("timeout_ms"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_acr_reactor_wait_fd_key",
        sym("fd"),
        sym("events_mask"),
        sym("timeout_ms"),
        0n
      ]
    ],
    [
      sym("routine"),
      "rt_acr_epoll_wait_fd",
      [[sym("fd"), sym("i64")], [sym("events"), sym("i64")], [sym("timeout_ms"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_reactor_wait_fd", sym("fd"), sym("events"), sym("timeout_ms")]
    ]
  ];
}

/** Return Alien-S v2 routines for all 8 non-blocking green-actor unix-* builtins. */
// local
function xaAcrReactorUnixRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_ux_lstat",
      [[sym("cpath"), sym("i64")], [sym("out_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("android"),
          [
            sym("let"),
            [[sym("buf"), sym("ptr"), [sym("alloca"), 256n]]],
            [sym("memset"), sym("buf"), 0n, 256n],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [sym("sys"), sym("newfstatat"), -100n, sym("cpath"), [sym("ptr->i64"), sym("buf")], 256n]
                ]
              ],
              [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret"), sym("rc")]],
              [
                sym("let*"),
                [
                  [sym("st_dev"), sym("i64"), [sym("load"), sym("i64"), sym("buf"), 0n]],
                  [
                    sym("maj"),
                    sym("i64"),
                    [
                      sym("or"),
                      [sym("and"), [sym("shr"), sym("st_dev"), 8n], 4095n],
                      [sym("and"), [sym("shr"), sym("st_dev"), 32n], 4294963200n]
                    ]
                  ],
                  [
                    sym("min"),
                    sym("i64"),
                    [
                      sym("or"),
                      [sym("and"), sym("st_dev"), 255n],
                      [sym("and"), [sym("shr"), sym("st_dev"), 12n], 4294967040n]
                    ]
                  ],
                  [
                    sym("mode"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), [sym("arch-id")], 0n],
                      [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 24n]], 4294967295n],
                      [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 16n]], 4294967295n]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_i")], 0n, sym("mode")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("out_i")],
                  24n,
                  [sym("load"), sym("i64"), sym("buf"), 8n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("out_i")],
                  32n,
                  [sym("or"), [sym("shl"), sym("maj"), 32n], sym("min")]
                ],
                [sym("ret"), 0n]
              ]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("buf"), sym("ptr"), [sym("alloca"), 256n]]],
            [sym("memset"), sym("buf"), 0n, 256n],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [sym("sys"), sym("statx"), -100n, sym("cpath"), 2304n, 2047n, [sym("ptr->i64"), sym("buf")]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("rc"), 0n],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("out_i")],
                    0n,
                    [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("buf"), 28n]], 65535n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("out_i")],
                    24n,
                    [sym("load"), sym("i64"), sym("buf"), 32n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("out_i")],
                    32n,
                    [
                      sym("or"),
                      [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 136n]], 32n],
                      [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 140n]], 4294967295n]
                    ]
                  ],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("rc"), -38n], [sym("=="), sym("rc"), -1n]],
                [
                  sym("progn"),
                  [sym("memset"), sym("buf"), 0n, 256n],
                  [
                    sym("set!"),
                    sym("rc"),
                    [sym("sys"), sym("newfstatat"), -100n, sym("cpath"), [sym("ptr->i64"), sym("buf")], 256n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), 0n],
                    [
                      sym("let*"),
                      [
                        [sym("st_dev"), sym("i64"), [sym("load"), sym("i64"), sym("buf"), 0n]],
                        [
                          sym("maj"),
                          sym("i64"),
                          [
                            sym("or"),
                            [sym("and"), [sym("shr"), sym("st_dev"), 8n], 4095n],
                            [sym("and"), [sym("shr"), sym("st_dev"), 32n], 4294963200n]
                          ]
                        ],
                        [
                          sym("min"),
                          sym("i64"),
                          [
                            sym("or"),
                            [sym("and"), sym("st_dev"), 255n],
                            [sym("and"), [sym("shr"), sym("st_dev"), 12n], 4294967040n]
                          ]
                        ],
                        [
                          sym("mode"),
                          sym("i64"),
                          [
                            sym("if"),
                            [sym("=="), [sym("arch-id")], 0n],
                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 24n]], 4294967295n],
                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 16n]], 4294967295n]
                          ]
                        ]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_i")], 0n, sym("mode")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("out_i")],
                        24n,
                        [sym("load"), sym("i64"), sym("buf"), 8n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("out_i")],
                        32n,
                        [sym("or"), [sym("shl"), sym("maj"), 32n], sym("min")]
                      ],
                      [sym("ret"), 0n]
                    ]
                  ]
                ]
              ],
              [sym("ret"), sym("rc")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_unix_listen",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("path")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("slen"), 1n], [sym(">"), sym("slen"), 107n]],
            [sym("ret"), [null]]
          ],
          [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
          [
            sym("let"),
            [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1n, 526337n, 0n]]],
            [sym("if"), [sym("<"), sym("sfd"), 0n], [sym("ret"), [null]]],
            [
              sym("if"),
              [sym("u>="), sym("sfd"), 4096n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [
                [sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112n]]],
                [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]]
              ],
              [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
              [
                sym("let"),
                [[sym("path_cstr"), sym("i64"), [sym("+"), sym("sa"), 2n]]],
                [
                  sym("if"),
                  [sym("<"), [sym("sys"), sym("bind"), sym("sfd"), sym("sa"), 110n], 0n],
                  [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0n],
                  [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                ],
                [
                  sym("let*"),
                  [
                    [sym("mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]],
                    [sym("ino"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 24n]],
                    [sym("dev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 32n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("mode"), 61440n], 49152n],
                    [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("<"), [sym("sys"), sym("fchmodat"), -100n, sym("path_cstr"), 384n, 0n], 0n],
                      [sym("<"), [sym("sys"), sym("listen"), sym("sfd"), 128n], 0n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0n],
                        [
                          sym("let"),
                          [
                            [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]],
                            [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 24n]],
                            [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 32n]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), sym("cur_mode"), 61440n], 49152n],
                              [sym("=="), sym("cur_ino"), sym("ino")],
                              [sym("=="), sym("cur_dev"), sym("dev")]
                            ],
                            [sym("sys-void"), sym("unlinkat"), -100n, sym("path_cstr"), 0n]
                          ]
                        ]
                      ],
                      [sym("sys-void"), sym("close"), sym("sfd")],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("pub"), sym("val"), [sym("call"), "rt_w1s_ux_fd_publish", sym("sfd")]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("val->i64"), sym("pub")], 7n],
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0n],
                        [
                          sym("let"),
                          [
                            [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]],
                            [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 24n]],
                            [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 32n]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), sym("cur_mode"), 61440n], 49152n],
                              [sym("=="), sym("cur_ino"), sym("ino")],
                              [sym("=="), sym("cur_dev"), sym("dev")]
                            ],
                            [sym("sys-void"), sym("unlinkat"), -100n, sym("path_cstr"), 0n]
                          ]
                        ]
                      ]
                    ],
                    [sym("ret"), sym("pub")]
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
      "rt_acr_unix_connect",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("path")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("slen"), 1n], [sym(">"), sym("slen"), 107n]],
            [sym("ret"), [null]]
          ],
          [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
          [
            sym("let"),
            [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1n, 526337n, 0n]]],
            [sym("if"), [sym("<"), sym("sfd"), 0n], [sym("ret"), [null]]],
            [
              sym("if"),
              [sym("u>="), sym("sfd"), 4096n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [
                [sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112n]]],
                [sym("retries"), sym("i64"), 0n]
              ],
              [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("sfd"), sym("sa"), 110n]]],
                  [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), -115n],
                    [
                      sym("let"),
                      [[sym("ev"), sym("i64"), [sym("call"), "rt_acr_reactor_wait_fd", sym("sfd"), 4n, -1n]]],
                      [
                        sym("if"),
                        [sym("<="), sym("ev"), 0n],
                        [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                      ],
                      [
                        sym("let"),
                        [[sym("so_err"), sym("ptr"), [sym("alloca"), 8n]], [sym("optlen"), sym("ptr"), [sym("alloca"), 8n]]],
                        [sym("store"), sym("i32"), sym("so_err"), 0n, [sym("trunc"), sym("i32"), 0n]],
                        [sym("store"), sym("i32"), sym("optlen"), 0n, [sym("trunc"), sym("i32"), 4n]],
                        [
                          sym("impl"),
                          [
                            sym("apple"),
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [
                                  sym("<"),
                                  [
                                    sym("call"),
                                    "rt_pal_getsockopt",
                                    sym("sfd"),
                                    1n,
                                    4n,
                                    [sym("ptr->i64"), sym("so_err")],
                                    [sym("ptr->i64"), sym("optlen")]
                                  ],
                                  0n
                                ],
                                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("so_err"), 0n]], 0n]
                              ],
                              [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                            ]
                          ],
                          [
                            sym("portable"),
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [
                                  sym("<"),
                                  [
                                    sym("sys"),
                                    sym("getsockopt"),
                                    sym("sfd"),
                                    1n,
                                    4n,
                                    [sym("ptr->i64"), sym("so_err")],
                                    [sym("ptr->i64"), sym("optlen")]
                                  ],
                                  0n
                                ],
                                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("so_err"), 0n]], 0n]
                              ],
                              [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                            ]
                          ]
                        ],
                        [sym("break")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), -11n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("retries"), [sym("+"), sym("retries"), 1n]],
                      [
                        sym("if"),
                        [sym(">"), sym("retries"), 500n],
                        [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                      ],
                      [sym("call"), "rt_acr_reactor_wait_fd", sym("sfd"), 4n, 10n],
                      [sym("continue")]
                    ]
                  ],
                  [sym("sys-void"), sym("close"), sym("sfd")],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("tailcall"), "rt_w1s_ux_fd_publish", sym("sfd")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_unix_accept",
      [[sym("h"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [
        sym("let"),
        [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("lfd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 0n]]],
          [sym("if"), [sym("<"), sym("lfd"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("cfd"), sym("i64"), -1n]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("lfd"), 0n, 0n, 526336n]],
              [sym("if"), [sym("=="), sym("cfd"), -4n], [sym("continue")]],
              [
                sym("if"),
                [sym("=="), sym("cfd"), -11n],
                [
                  sym("let"),
                  [
                    [
                      sym("ev"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_acr_reactor_wait_fd_key",
                        sym("lfd"),
                        1n,
                        -1n,
                        [sym("or"), [sym("shl"), 1n, 62n], [sym("+"), [sym("sar"), sym("hw"), 3n], 1n]]
                      ]
                    ]
                  ],
                  [sym("if"), [sym(">"), sym("ev"), 0n], [sym("continue")]],
                  [sym("set!"), sym("cfd"), -1n],
                  [sym("break")]
                ]
              ],
              [sym("break")]
            ],
            [sym("call-void"), "rt_acr_reactor_del_fd", sym("lfd"), 1n],
            [sym("sys-void"), sym("close"), sym("lfd")],
            [sym("if"), [sym("<"), sym("cfd"), 0n], [sym("ret"), [null]]],
            [sym("tailcall"), "rt_w1s_ux_fd_publish", sym("cfd")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ux_read_line_impl",
      [[sym("h"), sym("val")], [sym("max_b"), sym("i64")], [sym("tmo_ms"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [
        sym("let"),
        [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 0n]]],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]], [sym("deadline"), sym("i64"), -1n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
              0n,
              [sym("+"), sym("fd"), 1n]
            ],
            [
              sym("if"),
              [sym(">="), sym("tmo_ms"), 0n],
              [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                  sym("if"),
                  [sym("<"), sym("now"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let-mv"),
                  [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                  [sym("add-ovf"), sym("now"), [sym("*"), sym("tmo_ms"), 1000000n]],
                  [
                    sym("if"),
                    sym("ovf"),
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [sym("set!"), sym("deadline"), sym("dl")]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("cap"),
                  sym("i64"),
                  [sym("if"), [sym(">="), sym("tmo_ms"), 0n], [sym("+"), sym("max_b"), 1n], sym("max_b")]
                ],
                [sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("cap"), 1n]]
              ],
              [
                sym("if"),
                [sym("<="), sym("buf"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("buf")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("cap")],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), 0n],
                  [sym("got"), sym("i64"), 0n],
                  [sym("failed"), sym("i64"), 0n],
                  [sym("peek_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]]
                ],
                [
                  sym("while"),
                  [sym("=="), 1n, 1n],
                  [
                    sym("if"),
                    [sym(">="), sym("deadline"), 0n],
                    [
                      sym("let"),
                      [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                      [
                        sym("if"),
                        [sym("<="), sym("left"), 0n],
                        [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("u>="), sym("n"), sym("cap")],
                    [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("rem_cap"), sym("i64"), [sym("-"), sym("cap"), sym("n")]],
                      [sym("want"), sym("i64"), [sym("if"), [sym(">"), sym("rem_cap"), 4096n], 4096n, sym("rem_cap")]],
                      [
                        sym("rc"),
                        sym("i64"),
                        [sym("sys"), sym("recvfrom"), sym("fd"), sym("peek_buf"), sym("want"), 66n, 0n, 0n]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("=="), sym("rc"), -11n],
                      [
                        sym("let"),
                        [[sym("wms"), sym("i64"), -1n]],
                        [
                          sym("if"),
                          [sym(">="), sym("deadline"), 0n],
                          [
                            sym("let"),
                            [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                            [
                              sym("if"),
                              [sym("<="), sym("left"), 0n],
                              [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                            ],
                            [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999n], 1000000n]],
                            [sym("if"), [sym("<"), sym("wms"), 1n], [sym("set!"), sym("wms"), 1n]]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("ev"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_acr_reactor_wait_fd_key",
                                sym("fd"),
                                1n,
                                sym("wms"),
                                [sym("or"), [sym("shl"), 1n, 62n], [sym("+"), [sym("sar"), sym("hw"), 3n], 1n]]
                              ]
                            ]
                          ],
                          [sym("if"), [sym(">"), sym("ev"), 0n], [sym("continue")]],
                          [sym("set!"), sym("failed"), 1n],
                          [sym("break")]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("rc"), 0n],
                      [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("rc"), 0n],
                      [
                        sym("progn"),
                        [sym("if"), [sym(">="), sym("deadline"), 0n], [sym("set!"), sym("failed"), 1n]],
                        [sym("break")]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("j"), sym("i64"), 0n], [sym("found_nl"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("rc")],
                        [
                          sym("if"),
                          [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("peek_buf")], sym("j")]],
                            10n
                          ],
                          [sym("progn"), [sym("set!"), sym("found_nl"), 1n], [sym("break")]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("consume"),
                            sym("i64"),
                            [sym("if"), [sym("!="), sym("found_nl"), 0n], [sym("+"), sym("j"), 1n], sym("rc")]
                          ],
                          [sym("off"), sym("i64"), 0n],
                          [sym("c_err"), sym("i64"), 0n]
                        ],
                        [
                          sym("while"),
                          [sym("<"), sym("off"), sym("consume")],
                          [
                            sym("let"),
                            [
                              [
                                sym("crc"),
                                sym("i64"),
                                [
                                  sym("sys"),
                                  sym("recvfrom"),
                                  sym("fd"),
                                  [sym("+"), [sym("+"), sym("buf"), sym("n")], sym("off")],
                                  [sym("-"), sym("consume"), sym("off")],
                                  64n,
                                  0n,
                                  0n
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("crc"), -4n],
                              [
                                sym("progn"),
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym(">="), sym("deadline"), 0n],
                                    [sym("<="), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]], 0n]
                                  ],
                                  [sym("progn"), [sym("set!"), sym("c_err"), 1n], [sym("break")]]
                                ],
                                [sym("continue")]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("crc"), -11n],
                              [
                                sym("let"),
                                [[sym("wms"), sym("i64"), -1n]],
                                [
                                  sym("if"),
                                  [sym(">="), sym("deadline"), 0n],
                                  [
                                    sym("let"),
                                    [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                    [
                                      sym("if"),
                                      [sym("<="), sym("left"), 0n],
                                      [sym("progn"), [sym("set!"), sym("c_err"), 1n], [sym("break")]]
                                    ],
                                    [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999n], 1000000n]],
                                    [sym("if"), [sym("<"), sym("wms"), 1n], [sym("set!"), sym("wms"), 1n]]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("ev"),
                                      sym("i64"),
                                      [
                                        sym("call"),
                                        "rt_acr_reactor_wait_fd_key",
                                        sym("fd"),
                                        1n,
                                        sym("wms"),
                                        [sym("or"), [sym("shl"), 1n, 62n], [sym("+"), [sym("sar"), sym("hw"), 3n], 1n]]
                                      ]
                                    ]
                                  ],
                                  [sym("if"), [sym(">"), sym("ev"), 0n], [sym("continue")]],
                                  [sym("set!"), sym("c_err"), 1n],
                                  [sym("break")]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("<="), sym("crc"), 0n],
                              [sym("progn"), [sym("set!"), sym("c_err"), 1n], [sym("break")]]
                            ],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("crc")]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("c_err"), 0n],
                          [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                        ],
                        [sym("set!"), sym("got"), 1n],
                        [
                          sym("if"),
                          [sym("!="), sym("found_nl"), 0n],
                          [sym("progn"), [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("j")]], [sym("break")]]
                        ],
                        [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("consume")]]
                      ]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd"), 1n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                [sym("sys-void"), sym("close"), sym("fd")],
                [
                  sym("if"),
                  [sym("or"), [sym("!="), sym("failed"), 0n], [sym("=="), sym("got"), 0n]],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym(">"), sym("n"), 0n],
                    [
                      sym("=="),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("n"), 1n]]
                      ],
                      13n
                    ]
                  ],
                  [sym("set!"), sym("n"), [sym("-"), sym("n"), 1n]]
                ],
                [
                  sym("let"),
                  [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                  [sym("ret"), sym("s")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_unix_read_line",
      [[sym("h"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_acr_ux_read_line_impl", sym("h"), 16777216n, -1n]
    ],
    [
      sym("routine"),
      "rt_acr_unix_read_line_bounded",
      [[sym("h"), sym("val")], [sym("max_bytes"), sym("val")], [sym("timeout_ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [
        sym("let"),
        [
          [sym("mw"), sym("i64"), [sym("val->i64"), sym("max_bytes")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
            [sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("mb"), 1n],
              [sym(">"), sym("mb"), 16777216n],
              [sym("<"), sym("tm"), 1n],
              [sym(">"), sym("tm"), 60000n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [sym("tailcall"), "rt_acr_ux_read_line_impl", sym("h"), sym("mb"), sym("tm")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ux_write_impl",
      [[sym("h"), sym("val")], [sym("s"), sym("val")], [sym("tmo_ms"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]],
          [sym("sw"), sym("i64"), [sym("val->i64"), sym("s")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("sw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 0n]]],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("deadline"), sym("i64"), -1n]],
            [
              sym("if"),
              [sym(">="), sym("tmo_ms"), 0n],
              [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                  sym("if"),
                  [sym("<"), sym("now"), 0n],
                  [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                ],
                [
                  sym("let-mv"),
                  [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                  [sym("add-ovf"), sym("now"), [sym("*"), sym("tmo_ms"), 1000000n]],
                  [
                    sym("if"),
                    sym("ovf"),
                    [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                  ],
                  [sym("set!"), sym("deadline"), sym("dl")]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("slen"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2n]], 8n]
                ],
                [sym("off"), sym("i64"), 0n],
                [sym("ok"), sym("i64"), 1n]
              ],
              [
                sym("while"),
                [sym("<"), sym("off"), sym("slen")],
                [
                  sym("if"),
                  [sym(">="), sym("deadline"), 0n],
                  [
                    sym("if"),
                    [sym("<="), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]], 0n],
                    [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("p"),
                      sym("i64"),
                      [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n], sym("off")]
                    ],
                    [
                      sym("rc"),
                      sym("i64"),
                      [
                        sym("sys"),
                        sym("sendto"),
                        sym("fd"),
                        sym("p"),
                        [sym("-"), sym("slen"), sym("off")],
                        16448n,
                        0n,
                        0n
                      ]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), -11n],
                    [
                      sym("let"),
                      [[sym("wms"), sym("i64"), -1n]],
                      [
                        sym("if"),
                        [sym(">="), sym("deadline"), 0n],
                        [
                          sym("let"),
                          [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                          [
                            sym("if"),
                            [sym("<="), sym("left"), 0n],
                            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                          ],
                          [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999n], 1000000n]],
                          [sym("if"), [sym("<"), sym("wms"), 1n], [sym("set!"), sym("wms"), 1n]]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("ev"),
                            sym("i64"),
                            [
                              sym("call"),
                              "rt_acr_reactor_wait_fd_key",
                              sym("fd"),
                              4n,
                              sym("wms"),
                              [sym("or"), [sym("shl"), 1n, 62n], [sym("+"), [sym("sar"), sym("hw"), 3n], 1n]]
                            ]
                          ]
                        ],
                        [sym("if"), [sym(">"), sym("ev"), 0n], [sym("continue")]],
                        [sym("set!"), sym("ok"), 0n],
                        [sym("break")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<="), sym("rc"), 0n],
                    [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                ]
              ],
              [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd"), 1n],
              [sym("sys-void"), sym("close"), sym("fd")],
              [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], [sym("true")], [null]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_unix_write",
      [[sym("h"), sym("val")], [sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [sym("tailcall"), "rt_acr_ux_write_impl", sym("h"), sym("s"), -1n]
    ],
    [
      sym("routine"),
      "rt_acr_unix_write_bounded",
      [[sym("h"), sym("val")], [sym("s"), sym("val")], [sym("timeout_ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [
        sym("let"),
        [[sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("tw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("tm"), 1n], [sym(">"), sym("tm"), 60000n]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [sym("tailcall"), "rt_acr_ux_write_impl", sym("h"), sym("s"), sym("tm")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_unix_close",
      [[sym("h"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_ux_sb_chk"],
      [
        sym("let"),
        [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("uh"), sym("i64"), [sym("sar"), sym("hw"), 3n]],
            [sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", sym("uh"), 1n]]
          ],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [sym("sys-void"), sym("shutdown"), sym("fd"), 2n],
          [
            sym("call-void"),
            "rt_acr_reactor_cancel_key",
            [sym("or"), [sym("shl"), 1n, 62n], [sym("+"), sym("uh"), 1n]]
          ],
          [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd"), 1n],
          [sym("sys-void"), sym("close"), sym("fd")],
          [sym("ret"), [sym("true")]]
        ]
      ]
    ]
  ];
}

/** Return Alien-S v2 routines for the owned TCP handle table and all 6 non-blocking IPv4 TCP primitives. */
// local
function xaAcrReactorTcpRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_tcp_fd_lock_ptr",
      [[sym("h"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [sym("+"), [sym("sym-addr"), "acr_tcp_fd_locks"], [sym("shl"), [sym("and"), sym("h"), 7n], 6n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_publish",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_tcp_fd_publish_kind", sym("fd"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_publish_stream",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_tcp_fd_publish_kind", sym("fd"), 1n]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_publish_kind",
      [[sym("fd"), sym("i64")], [sym("kind"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("fd"), 0n], [sym("u>="), sym("fd"), 65536n]],
        [
          sym("progn"),
          [sym("if"), [sym(">="), sym("fd"), 0n], [sym("sys-void"), sym("close"), sym("fd")]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let"),
        [
          [sym("init_lk"), sym("i64"), [sym("sym-addr"), "acr_tcp_fd_lock"]],
          [sym("tp"), sym("i64"), [sym("sym-addr"), "acr_tcp_fd_tbl"]]
        ],
        [sym("call-void"), "rt_spin_lock", sym("init_lk")],
        [
          sym("let"),
          [[sym("tbl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n]]],
          [
            sym("if"),
            [sym("=="), sym("tbl"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("tbl"), [sym("sys"), sym("mmap"), 0n, 262144n, 3n, 34n, -1n, 0n]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("tbl"), 0n], [sym("u>"), sym("tbl"), -4096n]],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_spin_unlock", sym("init_lk")],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n, sym("tbl")]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("init_lk")],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n], [sym("h"), sym("i64"), -1n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 4096n],
              [
                sym("let"),
                [
                  [sym("lk"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("i")]],
                  [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), sym("i"), 6n]]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n], 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("gen"),
                        sym("i64"),
                        [
                          sym("and"),
                          [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n], 1n],
                          281474976710655n
                        ]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("gen"), 0n], [sym("set!"), sym("gen"), 1n]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n, sym("gen")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 16n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24n, sym("kind")],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, [sym("+"), sym("fd"), 1n]],
                    [sym("set!"), sym("h"), [sym("or"), sym("i"), [sym("shl"), sym("gen"), 12n]]]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
              ],
              [sym("if"), [sym(">="), sym("h"), 0n], [sym("break")]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("h"), 0n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_slot_locked",
      [[sym("h"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("h"), 4096n], [sym("u>="), sym("h"), 1152921504606846976n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095n], 6n]]],
            [sym("st"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("and"), sym("st"), 131071n], 0n],
              [sym("!="), [sym("and"), sym("st"), 131072n], 0n],
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n],
                [sym("shr"), sym("h"), 12n]
              ]
            ],
            [sym("ret"), 0n]
          ],
          [sym("ret"), sym("ep")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_live_p",
      [[sym("h"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("h"), 4096n], [sym("u>="), sym("h"), 1152921504606846976n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095n], 6n]]],
            [sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]],
            [sym("gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]]
          ],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("and"), sym("st"), 131071n], 0n],
                [sym("=="), [sym("and"), sym("st"), 131072n], 0n],
                [sym("=="), sym("gen"), [sym("shr"), sym("h"), 12n]]
              ],
              1n,
              0n
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_get",
      [[sym("h"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("h"), 4096n], [sym("u>="), sym("h"), 1152921504606846976n]],
        [sym("ret"), -1n]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), -1n]],
        [
          sym("let"),
          [
            [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095n], 6n]]],
            [sym("want_gen"), sym("i64"), [sym("shr"), sym("h"), 12n]],
            [sym("fd_res"), sym("i64"), -1n],
            [sym("done"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("=="), sym("done"), 0n],
            [
              sym("let"),
              [[sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("and"), sym("st"), 131071n], 0n],
                  [sym("!="), [sym("and"), sym("st"), 131072n], 0n],
                  [sym(">="), [sym("and"), [sym("shr"), sym("st"), 20n], 4294967295n], 4294967294n]
                ],
                [sym("ret"), -1n]
              ],
              [
                sym("if"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n], sym("want_gen")],
                [sym("ret"), -1n]
              ],
              [
                sym("let-mv"),
                [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                [
                  sym("cas"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("ep")],
                  8n,
                  sym("st"),
                  [sym("+"), sym("st"), 1048576n]
                ],
                [
                  sym("if"),
                  sym("ok"),
                  [
                    sym("let"),
                    [[sym("g2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]]],
                    [
                      sym("if"),
                      [sym("=="), sym("g2"), sym("want_gen")],
                      [
                        sym("progn"),
                        [sym("set!"), sym("fd_res"), [sym("-"), [sym("and"), sym("st"), 131071n], 1n]],
                        [sym("set!"), sym("done"), 1n]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_acr_tcp_fd_put",
                          [sym("or"), [sym("and"), sym("h"), 4095n], [sym("shl"), sym("g2"), 12n]]
                        ],
                        [sym("ret"), -1n]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), sym("fd_res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_take",
      [[sym("h"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lk"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("h")]]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [[sym("ep"), sym("i64"), 0n], [sym("fd_res"), sym("i64"), -1n], [sym("done"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("=="), sym("done"), 0n],
            [sym("set!"), sym("ep"), [sym("call"), "rt_acr_tcp_fd_slot_locked", sym("h")]],
            [
              sym("if"),
              [sym("=="), sym("ep"), 0n],
              [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), -1n]]
            ],
            [
              sym("let"),
              [[sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]],
              [
                sym("let-mv"),
                [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                [
                  sym("cas"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("ep")],
                  8n,
                  sym("st"),
                  [sym("+"), [sym("or"), sym("st"), 131072n], 1048576n]
                ],
                [
                  sym("if"),
                  sym("ok"),
                  [
                    sym("progn"),
                    [sym("set!"), sym("fd_res"), [sym("-"), [sym("and"), sym("st"), 131071n], 1n]],
                    [sym("set!"), sym("done"), 1n]
                  ]
                ]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [sym("ret"), sym("fd_res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_fd_put",
      [[sym("h"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("h"), 4096n], [sym("u>="), sym("h"), 1152921504606846976n]],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095n], 6n]]],
            [sym("want_gen"), sym("i64"), [sym("shr"), sym("h"), 12n]],
            [sym("done"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("=="), sym("done"), 0n],
            [
              sym("let*"),
              [
                [sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]],
                [sym("refs"), sym("i64"), [sym("and"), [sym("shr"), sym("st"), 20n], 4294967295n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("and"), sym("st"), 131071n], 0n],
                  [sym("=="), sym("refs"), 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n], sym("want_gen")]
                ],
                [sym("ret")]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), [sym("and"), sym("st"), 131072n], 0n], [sym("=="), sym("refs"), 1n]],
                [
                  sym("let"),
                  [
                    [sym("lk"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("h")]],
                    [sym("cfd"), sym("i64"), -1n],
                    [
                      sym("dgram"),
                      sym("i64"),
                      [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24n], 2n], 1n, 0n]
                    ]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("lk")],
                  [
                    sym("let*"),
                    [
                      [sym("st2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]],
                      [sym("refs2"), sym("i64"), [sym("and"), [sym("shr"), sym("st2"), 20n], 4294967295n]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("=="), [sym("and"), sym("st2"), 131071n], 0n],
                        [sym("=="), sym("refs2"), 0n],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n], sym("want_gen")]
                      ],
                      [sym("set!"), sym("done"), 1n],
                      [
                        sym("if"),
                        [sym("and"), [sym("!="), [sym("and"), sym("st2"), 131072n], 0n], [sym("=="), sym("refs2"), 1n]],
                        [
                          sym("let-mv"),
                          [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                          [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, sym("st2"), 0n],
                          [
                            sym("if"),
                            sym("ok"),
                            [
                              sym("progn"),
                              [sym("set!"), sym("cfd"), [sym("-"), [sym("and"), sym("st2"), 131071n], 1n]],
                              [sym("set!"), sym("done"), 1n]
                            ]
                          ]
                        ],
                        [
                          sym("let-mv"),
                          [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                          [
                            sym("cas"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("ep")],
                            8n,
                            sym("st2"),
                            [sym("-"), sym("st2"), 1048576n]
                          ],
                          [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1n]]
                        ]
                      ]
                    ]
                  ],
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
                  [
                    sym("if"),
                    [sym(">="), sym("cfd"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_acr_reactor_del_fd", sym("cfd"), sym("dgram")],
                      [sym("sys-void"), sym("close"), sym("cfd")]
                    ]
                  ]
                ],
                [
                  sym("let-mv"),
                  [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                  [
                    sym("cas"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("ep")],
                    8n,
                    sym("st"),
                    [sym("-"), sym("st"), 1048576n]
                  ],
                  [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1n]]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_net_wait_dl",
      [[sym("deadline"), sym("i64")], [sym("tmo_ms"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), -1n, -1n]],
        [
          sym("let"),
          [
            [
              sym("dl0"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), sym("deadline"), 0n],
                [
                  sym("+"),
                  sym("now"),
                  [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")], 1000000n]
                ],
                sym("deadline")
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("left"), sym("i64"), [sym("-"), sym("dl0"), sym("now")]]],
            [sym("if"), [sym("<="), sym("left"), 0n], [sym("ret"), -1n, -1n]],
            [
              sym("let"),
              [[sym("wms"), sym("i64"), [sym("sdiv"), [sym("+"), sym("left"), 999999n], 1000000n]]],
              [
                sym("ret"),
                sym("dl0"),
                [
                  sym("+"),
                  sym("now"),
                  [sym("*"), [sym("if"), [sym("<"), sym("wms"), 1n], 1n, sym("wms")], 1000000n]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_connect_wait",
      [[sym("fd"), sym("i64")], [sym("tmo_ms"), sym("i64")], [sym("deadline"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("so_err"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("optlen"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("wms"), sym("i64"), -1n]],
            [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("ret"), 0n]],
            [
              sym("if"),
              [sym(">"), sym("tmo_ms"), 0n],
              [
                sym("let"),
                [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                [sym("if"), [sym("<="), sym("left"), 0n], [sym("ret"), 0n]],
                [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999n], 1000000n]],
                [sym("if"), [sym("<"), sym("wms"), 1n], [sym("set!"), sym("wms"), 1n]]
              ]
            ],
            [
              sym("if"),
              [sym("<="), [sym("call"), "rt_acr_reactor_wait_fd", sym("fd"), 4n, sym("wms")], 0n],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("so_err")], 0n, [sym("trunc"), sym("i32"), 0n]],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("optlen")], 0n, [sym("trunc"), sym("i32"), 4n]],
            [
              sym("impl"),
              [
                sym("apple"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("<"), [sym("call"), "rt_pal_getsockopt", sym("fd"), 1n, 4n, sym("so_err"), sym("optlen")], 0n],
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("so_err")], 0n]],
                      0n
                    ]
                  ],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("<"), [sym("sys"), sym("getsockopt"), sym("fd"), 1n, 4n, sym("so_err"), sym("optlen")], 0n],
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("so_err")], 0n]],
                      0n
                    ]
                  ],
                  [sym("ret"), 0n]
                ]
              ]
            ],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0n, [sym("trunc"), sym("i32"), sym("fd")]],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4n, [sym("trunc"), sym("i16"), 4n]],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 0n],
            [
              sym("if"),
              [sym(">"), [sym("sys"), sym("ppoll"), sym("pfd"), 1n, sym("ts"), 0n, 8n], 0n],
              [
                sym("let"),
                [
                  [
                    sym("rev"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n]]
                  ]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 24n], 0n], [sym("ret"), 0n]],
                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 4n], 0n], [sym("ret"), 1n]]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_listen_publish",
      [[sym("lfd"), sym("i64")], [sym("salen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
          [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
        ],
        [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], 0n, 32n],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), sym("alen_i")],
          0n,
          [sym("trunc"), sym("i32"), sym("salen")]
        ],
        [
          sym("if"),
          [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")], 0n],
          [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("hi"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2n]]
            ],
            [
              sym("lo"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3n]]
            ],
            [sym("bport"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8n], sym("lo")]],
            [sym("pub"), sym("val"), [sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
          ],
          [sym("if"), [sym("=="), [sym("val->i64"), sym("pub")], 7n], [sym("ret"), [null]]],
          [sym("tailcall"), "rt_b_cons", sym("pub"), [sym("fix-word"), [sym("shl"), sym("bport"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_listen",
      [[sym("port_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3n]],
            [sym("bind_ip"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0n], 0n, 16777343n]],
            [
              sym("port"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("raw_p"), 0n], [sym("-"), 0n, sym("raw_p")], sym("raw_p")]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 0n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 526337n, 0n]]],
            [sym("if"), [sym("<"), sym("lfd"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [
                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
              ],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
              [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1n, 2n, sym("one_i"), 4n],
              [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 16n],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 2n]],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                2n,
                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                3n,
                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("sa_i")],
                4n,
                [sym("trunc"), sym("i32"), sym("bind_ip")]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 16n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [sym("tailcall"), "rt_acr_tcp_listen_publish", sym("lfd"), 16n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_listen_reuseport",
      [[sym("port_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3n]],
            [sym("bind_ip"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0n], 0n, 16777343n]],
            [
              sym("port"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("raw_p"), 0n], [sym("-"), 0n, sym("raw_p")], sym("raw_p")]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 0n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 526337n, 0n]]],
            [sym("if"), [sym("<"), sym("lfd"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [
                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
              ],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
              [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1n, 2n, sym("one_i"), 4n],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("setsockopt"), sym("lfd"), 1n, 15n, sym("one_i"), 4n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 16n],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 2n]],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                2n,
                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                3n,
                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("sa_i")],
                4n,
                [sym("trunc"), sym("i32"), sym("bind_ip")]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 16n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [sym("tailcall"), "rt_acr_tcp_listen_publish", sym("lfd"), 16n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp6_listen_reuseport",
      [[sym("port_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3n]],
            [sym("loopback"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0n], 0n, 1n]],
            [
              sym("port"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("raw_p"), 0n], [sym("-"), 0n, sym("raw_p")], sym("raw_p")]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 0n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 10n, 526337n, 0n]]],
            [sym("if"), [sym("<"), sym("lfd"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [
                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]
              ],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
              [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1n, 2n, sym("one_i"), 4n],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("setsockopt"), sym("lfd"), 1n, 15n, sym("one_i"), 4n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 28n],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 10n]],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                2n,
                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                3n,
                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("loopback"), 0n],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 23n, [sym("trunc"), sym("i8"), 1n]]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 28n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [sym("tailcall"), "rt_acr_tcp_listen_publish", sym("lfd"), 28n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_accept",
      [[sym("lfd_val"), sym("val")], [sym("timeout_ms_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("lw"), sym("i64"), [sym("val->i64"), sym("lfd_val")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("lw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("lh"), sym("i64"), [sym("sar"), sym("lw"), 3n]],
            [sym("lfd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("lh")]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]],
            [sym("deadline"), sym("i64"), -1n],
            [sym("cfd"), sym("i64"), -1n]
          ],
          [sym("if"), [sym("<"), sym("lfd"), 0n], [sym("ret"), [null]]],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("lfd"), 0n, 0n, 526336n]],
            [sym("if"), [sym("=="), sym("cfd"), -4n], [sym("continue")]],
            [sym("if"), [sym(">="), sym("cfd"), 0n], [sym("break")]],
            [sym("if"), [sym("!="), sym("cfd"), -11n], [sym("break")]],
            [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("break")]],
            [
              sym("let"),
              [[sym("wdl"), sym("i64"), -1n]],
              [
                sym("if"),
                [sym(">"), sym("tmo_ms"), 0n],
                [
                  sym("let-mv"),
                  [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                  [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                  [sym("set!"), sym("deadline"), sym("d2")],
                  [sym("set!"), sym("wdl"), sym("w2")]
                ]
              ],
              [sym("if"), [sym("and"), [sym(">"), sym("tmo_ms"), 0n], [sym("<"), sym("wdl"), 0n]], [sym("break")]],
              [
                sym("if"),
                [
                  sym("<="),
                  [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("lfd"), 1n, sym("wdl"), [sym("+"), sym("lh"), 1n]],
                  0n
                ],
                [sym("break")]
              ]
            ]
          ],
          [sym("call-void"), "rt_acr_tcp_fd_put", sym("lh")],
          [sym("if"), [sym("<"), sym("cfd"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
            [sym("sys-void"), sym("setsockopt"), sym("cfd"), 6n, 1n, sym("one_i"), 4n],
            [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("cfd")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_connect",
      [[sym("host_str"), sym("val")], [sym("port_val"), sym("val")], [sym("timeout_ms_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("hw"), sym("i64"), [sym("val->i64"), sym("host_str")]],
          [sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2n]],
            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8n]],
            [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3n]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 1n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16n], sym("hlen")]]],
            [sym("if"), [sym("<"), sym("ip"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 526337n, 0n]]],
              [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
              [
                sym("let"),
                [
                  [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                  [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                  [sym("deadline"), sym("i64"), -1n]
                ],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
                [sym("sys-void"), sym("setsockopt"), sym("fd"), 6n, 1n, sym("one_i"), 4n],
                [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 16n],
                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 2n]],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("sa_i")],
                  2n,
                  [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("sa_i")],
                  3n,
                  [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("sa_i")],
                  4n,
                  [sym("trunc"), sym("i32"), sym("ip")]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("tmo_ms"), 0n],
                  [
                    sym("let"),
                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                    [
                      sym("if"),
                      [sym("<"), sym("now"), 0n],
                      [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                    ],
                    [
                      sym("let"),
                      [[sym("tc"), sym("i64"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")]]],
                      [sym("set!"), sym("deadline"), [sym("+"), sym("now"), [sym("*"), sym("tc"), 1000000n]]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), sym("sa_i"), 16n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), 0n],
                    [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                  ],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("rc"), -115n],
                      [sym("=="), sym("rc"), -114n],
                      [sym("=="), sym("rc"), -4n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_connect_wait", sym("fd"), sym("tmo_ms"), sym("deadline")], 0n],
                        [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                      ],
                      [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                    ]
                  ],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("ret"), [null]]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_read",
      [
        [sym("fd_val"), sym("val")],
        [sym("max_bytes_val"), sym("val")],
        [sym("timeout_ms_val"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
          [sym("mw"), sym("i64"), [sym("val->i64"), sym("max_bytes_val")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("max_b"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]],
            [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("max_b"), 0n], [sym(">"), sym("max_b"), 16777216n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
            [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
            [
              sym("if"),
              [sym("=="), sym("max_b"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                [sym("ret"), [sym("data"), "acr_d_reactor_empty"]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
                [sym("buf"), sym("i64"), 0n],
                [sym("mcap"), sym("i64"), 0n],
                [sym("deadline"), sym("i64"), -1n],
                [sym("rc"), sym("i64"), -1n],
                [
                  sym("tslot"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
                    [sym("shl"), [sym("and"), sym("th"), 4095n], 6n]
                  ]
                ],
                [sym("epp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]],
                [sym("dtok"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16n]],
                [
                  sym("wtok"),
                  sym("i64"),
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("dtok"), 0n],
                      [sym("!="), sym("epp"), 0n],
                      [sym("!="), sym("tmo_ms"), 0n]
                    ],
                    sym("dtok"),
                    0n
                  ]
                ],
                [sym("dlp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                [sym("rel_used"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("!="), sym("dtok"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16n, 0n]
              ],
              [
                sym("if"),
                [sym("<="), sym("max_b"), 4096n],
                [sym("set!"), sym("buf"), sym("sbuf")],
                [
                  sym("let*"),
                  [
                    [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("max_b"), 4095n], -4096n]],
                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                    [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [null]]]
                  ],
                  [sym("set!"), sym("buf"), sym("m")],
                  [sym("set!"), sym("mcap"), sym("cap")]
                ]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let"),
                  [
                    [
                      sym("e0"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("=="), sym("epp"), 0n],
                        0n,
                        [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0n]]
                      ]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("rc"),
                    [
                      sym("if"),
                      [sym("!="), sym("wtok"), 0n],
                      -11n,
                      [sym("sys"), sym("recvfrom"), sym("fd"), sym("buf"), sym("max_b"), 64n, 0n, 0n]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("!="), sym("rc"), -11n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym(">"), sym("rc"), 0n],
                          [sym("<"), sym("rc"), sym("max_b")],
                          [sym("!="), sym("epp"), 0n],
                          [sym("<"), sym("e0"), 2147483648n],
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 24n], 1n]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16n, [sym("+"), sym("e0"), 1n]]
                      ],
                      [sym("break")]
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("break")]],
                [
                  sym("let"),
                  [[sym("wdl"), sym("i64"), -1n], [sym("tk"), sym("i64"), sym("wtok")], [sym("relp"), sym("i64"), 0n]],
                  [sym("set!"), sym("wtok"), 0n],
                  [
                    sym("if"),
                    [sym(">"), sym("tmo_ms"), 0n],
                    [
                      sym("if"),
                      [sym("=="), sym("rel_used"), 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("rel_used"), 1n],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("dlp")],
                          0n,
                          [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")], 1000000n]
                        ],
                        [sym("set!"), sym("relp"), sym("dlp")]
                      ],
                      [
                        sym("let-mv"),
                        [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                        [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                        [sym("set!"), sym("deadline"), sym("d2")],
                        [sym("set!"), sym("wdl"), sym("w2")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym(">"), sym("tmo_ms"), 0n],
                      [sym("=="), sym("relp"), 0n],
                      [sym("<"), sym("wdl"), 0n]
                    ],
                    [sym("break")]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("wr"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("!="), sym("relp"), 0n],
                          [
                            sym("call"),
                            "rt_acr_reactor_wait_fd_rel",
                            sym("fd"),
                            1n,
                            sym("relp"),
                            [sym("+"), sym("th"), 1n],
                            sym("tk")
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("tk"), 0n],
                            [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 1n, sym("wdl"), [sym("+"), sym("th"), 1n]],
                            [
                              sym("call"),
                              "rt_acr_reactor_wait_fd_tok",
                              sym("fd"),
                              1n,
                              sym("wdl"),
                              [sym("+"), sym("th"), 1n],
                              sym("tk")
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("relp"), 0n],
                      [
                        sym("let"),
                        [[sym("d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dlp")], 0n]]],
                        [sym("if"), [sym(">"), sym("d"), 0n], [sym("set!"), sym("deadline"), sym("d")]]
                      ]
                    ],
                    [sym("if"), [sym("<="), sym("wr"), 0n], [sym("break")]]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("rc"), 0n],
                  [
                    sym("!="),
                    [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 8n], 131072n],
                    0n
                  ]
                ],
                [sym("set!"), sym("rc"), -1n]
              ],
              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
              [
                sym("if"),
                [sym("<="), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("if"), [sym(">"), sym("mcap"), 0n], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                  [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0n], [sym("data"), "acr_d_reactor_empty"], [null]]]
                ]
              ],
              [
                sym("let"),
                [[sym("out"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]]],
                [sym("if"), [sym(">"), sym("mcap"), 0n], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                [sym("ret"), sym("out")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_write",
      [[sym("fd_val"), sym("val")], [sym("data_str"), sym("val")], [sym("timeout_ms_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
          [sym("dw"), sym("i64"), [sym("val->i64"), sym("data_str")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("dw"), 7n], 5n],
          [sym("tailcall"), "rt_acr_tcp_xfer", sym("fd_val"), sym("data_str"), sym("timeout_ms_val"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("dw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3n]],
            [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("dw"), 2n]], 8n]
            ],
            [sym("deadline"), sym("i64"), -1n],
            [sym("off"), sym("i64"), 0n],
            [sym("ok"), sym("i64"), 1n]
          ],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [
            sym("while"),
            [sym("<"), sym("off"), sym("slen")],
            [
              sym("let*"),
              [
                [
                  sym("p"),
                  sym("i64"),
                  [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data_str")], 2n], 16n], sym("off")]
                ],
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sys"),
                    sym("sendto"),
                    sym("fd"),
                    sym("p"),
                    [sym("-"), sym("slen"), sym("off")],
                    16448n,
                    0n,
                    0n
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
              [
                sym("if"),
                [sym("=="), sym("rc"), -11n],
                [
                  sym("let"),
                  [[sym("wdl"), sym("i64"), -1n]],
                  [
                    sym("if"),
                    [sym("=="), sym("tmo_ms"), 0n],
                    [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("tmo_ms"), 0n],
                    [
                      sym("let-mv"),
                      [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                      [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                      [sym("set!"), sym("deadline"), sym("d2")],
                      [sym("set!"), sym("wdl"), sym("w2")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("tmo_ms"), 0n], [sym("<"), sym("wdl"), 0n]],
                    [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("<="),
                      [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 4n, sym("wdl"), [sym("+"), sym("th"), 1n]],
                      0n
                    ],
                    [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                  ],
                  [sym("continue")]
                ]
              ],
              [
                sym("if"),
                [sym("<="), sym("rc"), 0n],
                [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
              ],
              [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
            ]
          ],
          [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
          [
            sym("ret"),
            [sym("if"), [sym("!="), sym("ok"), 0n], [sym("fix-word"), [sym("shl"), sym("off"), 3n]], [null]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_sendfile",
      [[sym("fd_val"), sym("val")], [sym("spec"), sym("val")], [sym("timeout_ms_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [
        sym("let"),
        [
          [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
          [sym("sw"), sym("i64"), [sym("val->i64"), sym("spec")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("sw"), 7n], 5n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [sym("tailcall"), "rt_acr_tcp_xfer", sym("fd_val"), sym("spec"), sym("timeout_ms_val"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_xfer_live",
      [[sym("act"), sym("i64")], [sym("deadline"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
        [sym("ret"), 0n]
      ],
      [sym("if"), [sym("<"), sym("deadline"), 0n], [sym("ret"), 1n]],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("deadline")]],
            0n,
            1n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_xfer_deadline",
      [[sym("tmo_ms"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("tmo_ms"), 0n], [sym("ret"), -1n]],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), 0n]],
        [
          sym("ret"),
          [
            sym("+"),
            sym("now"),
            [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")], 1000000n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_xfer",
      [
        [sym("fd_val"), sym("val")],
        [sym("spec"), sym("val")],
        [sym("timeout_ms_val"), sym("val")],
        [sym("allow_file"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
          [sym("sw"), sym("i64"), [sym("val->i64"), sym("spec")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]],
          [sym("so"), sym("i64"), [sym("-"), sym("sw"), 5n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 0n], 248n], 104n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n], 5n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("e0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 16n]],
            [sym("e1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 24n]],
            [sym("e2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 32n]],
            [sym("e3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 40n]],
            [sym("e4"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 48n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("e0"), 7n], 0n],
              [sym("!="), [sym("and"), sym("e1"), 7n], 2n],
              [sym("!="), [sym("and"), sym("e2"), 7n], 0n],
              [sym("!="), [sym("and"), sym("e3"), 7n], 0n],
              [sym("!="), [sym("and"), sym("e4"), 7n], 2n]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [sym("op"), sym("i64"), [sym("sar"), sym("e0"), 3n]],
              [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3n]],
              [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]],
              [sym("a"), sym("i64"), [sym("sar"), sym("e2"), 3n]],
              [sym("b"), sym("i64"), [sym("sar"), sym("e3"), 3n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("if"), [sym("=="), sym("op"), 1n], 1n, 0n], sym("allow_file")],
              [sym("ret"), [null]]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 3n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), "rt_acr_uring_probe"], 3n]]]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 4n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), "rt_acr_uring_shards"], 3n]]]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 5n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), "rt_acr_uring_test_stat", sym("a")], 3n]]]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 6n],
              [
                sym("let"),
                [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("sys"), sym("shutdown"), sym("fd"), 1n]]],
                  [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                  [sym("ret"), [sym("if"), [sym("<"), sym("rc"), 0n], [null], [sym("fix-word"), 0n]]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 1n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_chk_cap", 2n],
                [
                  sym("let*"),
                  [
                    [
                      sym("po"),
                      sym("i64"),
                      [
                        sym("-"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("spec")], 5n]], 24n],
                        2n
                      ]
                    ],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
                    [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("a"), 0n], [sym("<="), sym("plen"), 0n], [sym(">="), sym("plen"), 4096n]],
                    [sym("ret"), [sym("fix-word"), -8n]]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("cpath"), sym("i64")], [sym("_pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
                    [sym("if"), [sym("=="), sym("cpath"), 0n], [sym("ret"), [sym("fix-word"), -8n]]],
                    [
                      sym("let*"),
                      [
                        [sym("deadline"), sym("i64"), [sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]],
                        [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                        [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]
                      ],
                      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
                      [
                        sym("let-mv"),
                        [[sym("ffd"), sym("i64")], [sym("rem"), sym("i64")]],
                        [sym("call"), "rt_acr_tcp_file_open", sym("cpath"), sym("a"), sym("b")],
                        [
                          sym("let"),
                          [
                            [
                              sym("xlen"),
                              sym("i64"),
                              [
                                sym("load"),
                                sym("i64"),
                                [
                                  sym("i64->ptr"),
                                  [
                                    sym("-"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("spec")], 5n]], 48n],
                                    2n
                                  ]
                                ],
                                8n
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("<"), sym("ffd"), 0n],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                              [sym("ret"), [sym("fix-word"), -8n]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym(">="), [sym("+"), sym("rem"), sym("xlen")], 1152921504606846976n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("ffd")],
                              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                              [sym("ret"), [sym("fix-word"), -8n]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("ffd")],
                              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                              [sym("ret"), [null]]
                            ]
                          ],
                          [
                            sym("let"),
                            [[sym("off"), sym("i64"), 0n], [sym("ok"), sym("i64"), 1n]],
                            [
                              sym("while"),
                              [sym("<"), sym("off"), sym("xlen")],
                              [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0n],
                                [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                              ],
                              [
                                sym("let*"),
                                [
                                  [
                                    sym("xs"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("spec")], 5n]], 48n]
                                  ],
                                  [sym("p"), sym("i64"), [sym("+"), [sym("+"), [sym("-"), sym("xs"), 2n], 16n], sym("off")]],
                                  [sym("left"), sym("i64"), [sym("-"), sym("xlen"), sym("off")]],
                                  [sym("chunk"), sym("i64"), [sym("if"), [sym(">"), sym("left"), 262144n], 262144n, sym("left")]],
                                  [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                      sym("sys"),
                                      sym("sendto"),
                                      sym("fd"),
                                      sym("p"),
                                      sym("chunk"),
                                      [
                                        sym("if"),
                                        [sym("or"), [sym(">"), sym("rem"), 0n], [sym("<"), sym("chunk"), sym("left")]],
                                        49216n,
                                        16448n
                                      ],
                                      0n,
                                      0n
                                    ]
                                  ]
                                ],
                                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                                [
                                  sym("if"),
                                  [sym("=="), sym("rc"), -11n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("if"),
                                      [sym("=="), sym("tmo_ms"), 0n],
                                      [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                                    ],
                                    [
                                      sym("let-mv"),
                                      [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                                      [
                                        sym("call"),
                                        "rt_acr_reactor_wait_op",
                                        sym("fd"),
                                        4n,
                                        sym("deadline"),
                                        sym("tmo_ms"),
                                        [sym("+"), sym("th"), 1n],
                                        0n
                                      ],
                                      [sym("set!"), sym("deadline"), sym("d2")],
                                      [
                                        sym("if"),
                                        [sym("<="), sym("wr"), 0n],
                                        [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                                      ]
                                    ],
                                    [sym("continue")]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("<="), sym("rc"), 0n],
                                  [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                                ],
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                              ]
                            ],
                            [
                              sym("let"),
                              [[sym("stp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 0n, sym("a")],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n, sym("deadline")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("sent"),
                                    sym("i64"),
                                    [
                                      sym("if"),
                                      [sym("!="), sym("ok"), 0n],
                                      [
                                        sym("call"),
                                        "rt_acr_tcp_sendfile_impl",
                                        sym("th"),
                                        sym("fd"),
                                        sym("ffd"),
                                        sym("rem"),
                                        sym("tmo_ms"),
                                        sym("stp")
                                      ],
                                      -1n
                                    ]
                                  ]
                                ],
                                [sym("sys-void"), sym("close"), sym("ffd")],
                                [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                [
                                  sym("ret"),
                                  [
                                    sym("if"),
                                    [sym("<"), sym("sent"), 0n],
                                    [null],
                                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("off"), sym("sent")], 3n]]
                                  ]
                                ]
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
              sym("if"),
              [sym("=="), sym("op"), 2n],
              [
                sym("let"),
                [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
                [
                  sym("let"),
                  [
                    [
                      sym("sfd"),
                      sym("i64"),
                      [sym("if"), [sym("=="), sym("a"), sym("th")], -1n, [sym("call"), "rt_acr_tcp_fd_get", sym("a")]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("sfd"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [null]]]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("tot"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_acr_tcp_splice_impl",
                          sym("th"),
                          sym("fd"),
                          sym("a"),
                          sym("sfd"),
                          sym("b"),
                          sym("tmo_ms")
                        ]
                      ]
                    ],
                    [sym("call-void"), "rt_acr_tcp_fd_put", sym("a")],
                    [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                    [
                      sym("ret"),
                      [sym("if"), [sym("<"), sym("tot"), 0n], [null], [sym("fix-word"), [sym("shl"), sym("tot"), 3n]]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("ret"), [null]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_file_open",
      [[sym("cpath"), sym("i64")], [sym("off"), sym("i64")], [sym("cnt"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("nofollow"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 131072n, 32768n]],
          [
            sym("oflags"),
            sym("i64"),
            [
              sym("or"),
              526336n,
              [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], sym("nofollow"), 0n]
            ]
          ],
          [sym("ffd"), sym("i64"), [sym("sys"), sym("openat"), -100n, sym("cpath"), sym("oflags"), 0n]]
        ],
        [sym("if"), [sym("<"), sym("ffd"), 0n], [sym("ret"), -1n, 0n]],
        [
          sym("let*"),
          [
            [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
            [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("ffd"), sym("st_i")]],
            [
              sym("mode"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), sym("src"), 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
              ]
            ],
            [
              sym("fsize"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), sym("src"), 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 8n]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("src"), 0n],
              [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n],
              [sym("<"), sym("fsize"), 0n],
              [sym(">="), sym("fsize"), 1152921504606846976n],
              [sym(">"), sym("off"), sym("fsize")],
              [
                sym("and"),
                [sym(">="), sym("cnt"), 0n],
                [sym(">"), sym("cnt"), [sym("-"), sym("fsize"), sym("off")]]
              ]
            ],
            [sym("progn"), [sym("sys-void"), sym("close"), sym("ffd")], [sym("ret"), -1n, 0n]]
          ],
          [
            sym("ret"),
            sym("ffd"),
            [sym("if"), [sym("<"), sym("cnt"), 0n], [sym("-"), sym("fsize"), sym("off")], sym("cnt")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_sendfile_impl",
      [
        [sym("th"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("ffd"), sym("i64")],
        [sym("rem0"), sym("i64")],
        [sym("tmo_ms"), sym("i64")],
        [sym("stp"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("offp"), sym("i64"), sym("stp")],
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("rem"), sym("i64"), sym("rem0")],
          [sym("tot"), sym("i64"), 0n],
          [sym("deadline"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n]],
          [sym("ok"), sym("i64"), 1n]
        ],
        [
          sym("while"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0n],
            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
          ],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_sys_sendfile",
                  sym("fd"),
                  sym("ffd"),
                  sym("offp"),
                  [sym("if"), [sym(">"), sym("rem"), 1048576n], 1048576n, sym("rem")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("rc"), -11n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), sym("tmo_ms"), 0n],
                  [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                ],
                [
                  sym("let-mv"),
                  [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                  [
                    sym("call"),
                    "rt_acr_reactor_wait_op",
                    sym("fd"),
                    4n,
                    sym("deadline"),
                    sym("tmo_ms"),
                    [sym("+"), sym("th"), 1n],
                    0n
                  ],
                  [sym("set!"), sym("deadline"), sym("d2")],
                  [
                    sym("if"),
                    [sym("<="), sym("wr"), 0n],
                    [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                  ]
                ],
                [sym("continue")]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]],
            [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("rc")]],
            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("ok"), 0n],
            [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0n]
          ],
          [sym("set!"), sym("ok"), 0n]
        ],
        [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], sym("tot"), -1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_splice_impl",
      [
        [sym("th"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("sh"), sym("i64")],
        [sym("sfd"), sym("i64")],
        [sym("cnt"), sym("i64")],
        [sym("tmo_ms"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("pfds"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("deadline"), sym("i64"), [sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]],
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("prc"), sym("i64"), [sym("sys"), sym("pipe2"), sym("pfds"), 526336n]]
        ],
        [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), -1n]],
        [
          sym("let"),
          [
            [
              sym("pr"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pfds")], 0n]]
            ],
            [
              sym("pw"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pfds")], 4n]]
            ],
            [sym("tot"), sym("i64"), 0n],
            [sym("since"), sym("i64"), 0n],
            [sym("inpipe"), sym("i64"), 0n],
            [sym("eof"), sym("i64"), 0n],
            [sym("ok"), sym("i64"), 1n]
          ],
          [
            sym("while"),
            [sym("!="), sym("ok"), 0n],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0n],
              [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
            ],
            [sym("if"), [sym(">="), sym("since"), 65536n], [sym("set!"), sym("since"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("inpipe"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("!="), sym("eof"), 0n],
                    [sym("and"), [sym(">="), sym("cnt"), 0n], [sym(">="), sym("tot"), sym("cnt")]]
                  ],
                  [sym("break")]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("want"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("cnt"), 0n], [sym(">"), [sym("-"), sym("cnt"), sym("tot")], 65536n]],
                        65536n,
                        [sym("-"), sym("cnt"), sym("tot")]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("rc"),
                        sym("i64"),
                        [sym("call"), "rt_acr_sys_splice", sym("sfd"), 0n, sym("pw"), 0n, sym("want"), 3n]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("=="), sym("rc"), -11n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("=="), sym("tmo_ms"), 0n],
                          [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                        ],
                        [
                          sym("let-mv"),
                          [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                          [
                            sym("call"),
                            "rt_acr_reactor_wait_op",
                            sym("sfd"),
                            1n,
                            sym("deadline"),
                            sym("tmo_ms"),
                            [sym("+"), sym("sh"), 1n],
                            [sym("+"), sym("th"), 1n]
                          ],
                          [sym("set!"), sym("deadline"), sym("d2")],
                          [sym("if"), [sym("<="), sym("wr"), 0n], [sym("set!"), sym("ok"), 0n]]
                        ],
                        [sym("continue")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("rc"), 0n],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("sh")], 0n],
                          [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("th")], 0n]
                        ],
                        [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]],
                        [sym("progn"), [sym("set!"), sym("eof"), 1n], [sym("continue")]]
                      ]
                    ],
                    [sym("if"), [sym("<"), sym("rc"), 0n], [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]],
                    [sym("set!"), sym("inpipe"), sym("rc")]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("rc"),
                    sym("i64"),
                    [sym("call"), "rt_acr_sys_splice", sym("pr"), 0n, sym("fd"), 0n, sym("inpipe"), 3n]
                  ]
                ],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [
                  sym("if"),
                  [sym("=="), sym("rc"), -11n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("=="), sym("tmo_ms"), 0n],
                      [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                    ],
                    [
                      sym("let-mv"),
                      [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                      [
                        sym("call"),
                        "rt_acr_reactor_wait_op",
                        sym("fd"),
                        4n,
                        sym("deadline"),
                        sym("tmo_ms"),
                        [sym("+"), sym("th"), 1n],
                        [sym("+"), sym("sh"), 1n]
                      ],
                      [sym("set!"), sym("deadline"), sym("d2")],
                      [sym("if"), [sym("<="), sym("wr"), 0n], [sym("set!"), sym("ok"), 0n]]
                    ],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<="), sym("rc"), 0n],
                  [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                ],
                [sym("set!"), sym("inpipe"), [sym("-"), sym("inpipe"), sym("rc")]],
                [sym("set!"), sym("since"), [sym("+"), sym("since"), sym("rc")]],
                [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("rc")]]
              ]
            ]
          ],
          [sym("sys-void"), sym("close"), sym("pr")],
          [sym("sys-void"), sym("close"), sym("pw")],
          [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], sym("tot"), -1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_probe",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("android"), [sym("ret"), -38n]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("params"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 128n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("params"), sym("i")]], 0n, 0n],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ],
            [
              sym("let"),
              [[sym("rfd"), sym("i64"), [sym("call"), "rt_acr_sys_io_uring_setup", 4n, sym("params")]]],
              [sym("if"), [sym("<"), sym("rfd"), 0n], [sym("ret"), sym("rfd")]],
              [sym("sys-void"), sym("close"), sym("rfd")],
              [sym("ret"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_close",
      [[sym("fd_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [[sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3n]],
            [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_take", sym("th")]]
          ],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [sym("call-void"), "rt_acr_reactor_cancel_key_fd", [sym("+"), sym("th"), 1n], sym("fd")],
          [sym("sys-void"), sym("shutdown"), sym("fd"), 2n],
          [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
          [sym("ret"), [sym("true")]]
        ]
      ]
    ]
  ];
}

/** Return Alien-S v2 routines for IPv6 parsing/formatting, IPv6 TCP, and non-blocking UDP. */
// local
function xaAcrReactorV6UdpRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_parse_ipv6",
      [[sym("s_ptr"), sym("i64")], [sym("slen"), sym("i64")], [sym("out16"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("slen"), 9n],
        [
          sym("let"),
          [
            [sym("lc"), sym("i64"), [sym("val->i64"), [sym("data"), "acr_d_reactor_localhost"]]],
            [sym("eq_p"), sym("i64"), 1n],
            [sym("k"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), 9n],
            [
              sym("if"),
              [
                sym("!="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("k")]],
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("lc")], sym("k")]]
              ],
              [sym("progn"), [sym("set!"), sym("eq_p"), 0n], [sym("break")]]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("eq_p"), 0n],
            [
              sym("progn"),
              [sym("memset"), [sym("i64->ptr"), sym("out16")], 0n, 16n],
              [sym("store"), sym("i8"), [sym("i64->ptr"), sym("out16")], 15n, [sym("trunc"), sym("i8"), 1n]],
              [sym("ret"), 1n]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("slen"), 2n], [sym(">"), sym("slen"), 45n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [sym("groups"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("ng"), sym("i64"), 0n],
          [sym("dc_idx"), sym("i64"), -1n],
          [sym("pos"), sym("i64"), 0n]
        ],
        [sym("memset"), [sym("i64->ptr"), sym("groups")], 0n, 16n],
        [
          sym("if"),
          [
            sym("=="),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], 0n]],
            58n
          ],
          [
            sym("progn"),
            [
              sym("if"),
              [
                sym("!="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], 1n]],
                58n
              ],
              [sym("ret"), 0n]
            ],
            [sym("set!"), sym("dc_idx"), 0n],
            [sym("set!"), sym("pos"), 2n]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("slen")],
          [sym("if"), [sym(">="), sym("ng"), 8n], [sym("ret"), 0n]],
          [
            sym("let"),
            [
              [sym("gstart"), sym("i64"), sym("pos")],
              [sym("gval"), sym("i64"), 0n],
              [sym("nd"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("pos"), sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("c"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]]
                  ],
                  [sym("d"), sym("i64"), -1n]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("c"), 48n], [sym("<="), sym("c"), 57n]],
                  [sym("set!"), sym("d"), [sym("-"), sym("c"), 48n]],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("c"), 97n], [sym("<="), sym("c"), 102n]],
                    [sym("set!"), sym("d"), [sym("-"), sym("c"), 87n]],
                    [
                      sym("if"),
                      [sym("and"), [sym(">="), sym("c"), 65n], [sym("<="), sym("c"), 70n]],
                      [sym("set!"), sym("d"), [sym("-"), sym("c"), 55n]]
                    ]
                  ]
                ],
                [sym("if"), [sym("<"), sym("d"), 0n], [sym("break")]],
                [sym("set!"), sym("gval"), [sym("or"), [sym("shl"), sym("gval"), 4n], sym("d")]],
                [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]],
                [sym("if"), [sym(">"), sym("nd"), 4n], [sym("ret"), 0n]],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
              ]
            ],
            [sym("if"), [sym("=="), sym("nd"), 0n], [sym("ret"), 0n]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<"), sym("pos"), sym("slen")],
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                  46n
                ]
              ],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("and"), [sym("=="), sym("ng"), 0n], [sym("<"), sym("dc_idx"), 0n]],
                    [sym(">"), sym("ng"), 6n]
                  ],
                  [sym("ret"), 0n]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("ip4"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_w2p_parse_ipv4",
                        [sym("+"), sym("s_ptr"), sym("gstart")],
                        [sym("-"), sym("slen"), sym("gstart")]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("<"), sym("ip4"), 0n], [sym("ret"), 0n]],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("groups")],
                    [sym("*"), sym("ng"), 2n],
                    [sym("trunc"), sym("i8"), [sym("and"), sym("ip4"), 255n]]
                  ],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("groups")],
                    [sym("+"), [sym("*"), sym("ng"), 2n], 1n],
                    [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("ip4"), 8n], 255n]]
                  ],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("groups")],
                    [sym("+"), [sym("*"), sym("ng"), 2n], 2n],
                    [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("ip4"), 16n], 255n]]
                  ],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("groups")],
                    [sym("+"), [sym("*"), sym("ng"), 2n], 3n],
                    [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("ip4"), 24n], 255n]]
                  ],
                  [sym("set!"), sym("ng"), [sym("+"), sym("ng"), 2n]],
                  [sym("set!"), sym("pos"), sym("slen")],
                  [sym("break")]
                ]
              ]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), sym("groups")],
              [sym("*"), sym("ng"), 2n],
              [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("gval"), 8n], 255n]]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), sym("groups")],
              [sym("+"), [sym("*"), sym("ng"), 2n], 1n],
              [sym("trunc"), sym("i8"), [sym("and"), sym("gval"), 255n]]
            ],
            [sym("set!"), sym("ng"), [sym("+"), sym("ng"), 1n]],
            [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("break")]],
            [
              sym("if"),
              [
                sym("!="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                58n
              ],
              [sym("ret"), 0n]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
            [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("ret"), 0n]],
            [
              sym("if"),
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                58n
              ],
              [
                sym("progn"),
                [sym("if"), [sym(">="), sym("dc_idx"), 0n], [sym("ret"), 0n]],
                [sym("set!"), sym("dc_idx"), sym("ng")],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
                [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("break")]]
              ]
            ]
          ]
        ],
        [sym("memset"), [sym("i64->ptr"), sym("out16")], 0n, 16n],
        [
          sym("if"),
          [sym("<"), sym("dc_idx"), 0n],
          [
            sym("progn"),
            [sym("if"), [sym("!="), sym("ng"), 8n], [sym("ret"), 0n]],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), 16n],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("out16")],
                  sym("i"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), sym("groups")], sym("i")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("ret"), 1n]
          ],
          [
            sym("progn"),
            [sym("if"), [sym(">="), sym("ng"), 8n], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [sym("head_b"), sym("i64"), [sym("*"), sym("dc_idx"), 2n]],
                [sym("zero_b"), sym("i64"), [sym("*"), [sym("-"), 8n, sym("ng")], 2n]],
                [sym("tail_b"), sym("i64"), [sym("*"), [sym("-"), sym("ng"), sym("dc_idx")], 2n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("head_b")],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("out16")],
                  sym("i"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), sym("groups")], sym("i")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("i"), 0n],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("tail_b")],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("out16")],
                  [sym("+"), [sym("+"), sym("head_b"), sym("zero_b")], sym("i")],
                  [sym("load"), sym("i8"), [sym("i64->ptr"), sym("groups")], [sym("+"), sym("head_b"), sym("i")]]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_fmt_ipv4",
      [[sym("ip_ptr"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]],
          [sym("pos"), sym("i64"), 0n],
          [sym("oct"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("oct"), 4n],
          [
            sym("if"),
            [sym(">"), sym("oct"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("pos"), [sym("trunc"), sym("i8"), 46n]],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("v"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ip_ptr")], sym("oct")]]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("v"), 100n],
              [
                sym("let*"),
                [
                  [sym("d0"), sym("i64"), [sym("sdiv"), sym("v"), 100n]],
                  [sym("r0"), sym("i64"), [sym("-"), sym("v"), [sym("*"), sym("d0"), 100n]]],
                  [sym("d1"), sym("i64"), [sym("sdiv"), sym("r0"), 10n]],
                  [sym("d2"), sym("i64"), [sym("-"), sym("r0"), [sym("*"), sym("d1"), 10n]]]
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("buf")],
                  sym("pos"),
                  [sym("trunc"), sym("i8"), [sym("+"), 48n, sym("d0")]]
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("buf")],
                  [sym("+"), sym("pos"), 1n],
                  [sym("trunc"), sym("i8"), [sym("+"), 48n, sym("d1")]]
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("buf")],
                  [sym("+"), sym("pos"), 2n],
                  [sym("trunc"), sym("i8"), [sym("+"), 48n, sym("d2")]]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 3n]]
              ],
              [
                sym("if"),
                [sym(">="), sym("v"), 10n],
                [
                  sym("let*"),
                  [
                    [sym("d1"), sym("i64"), [sym("sdiv"), sym("v"), 10n]],
                    [sym("d2"), sym("i64"), [sym("-"), sym("v"), [sym("*"), sym("d1"), 10n]]]
                  ],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("buf")],
                    sym("pos"),
                    [sym("trunc"), sym("i8"), [sym("+"), 48n, sym("d1")]]
                  ],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("buf")],
                    [sym("+"), sym("pos"), 1n],
                    [sym("trunc"), sym("i8"), [sym("+"), 48n, sym("d2")]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 2n]]
                ],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("buf")],
                    sym("pos"),
                    [sym("trunc"), sym("i8"), [sym("+"), 48n, sym("v")]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("oct"), [sym("+"), sym("oct"), 1n]]
        ],
        [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("pos")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_fmt_ipv6",
      [[sym("addr16"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64n]]],
          [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
          [sym("i"), sym("i64"), 0n],
          [sym("best_pos"), sym("i64"), -1n],
          [sym("best_len"), sym("i64"), 0n],
          [sym("cur_pos"), sym("i64"), -1n],
          [sym("cur_len"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 8n],
          [
            sym("let*"),
            [
              [
                sym("hi"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr16")], [sym("*"), sym("i"), 2n]]
                ]
              ],
              [
                sym("lo"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr16")], [sym("+"), [sym("*"), sym("i"), 2n], 1n]]
                ]
              ],
              [sym("w"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8n], sym("lo")]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ws")], [sym("*"), sym("i"), 8n], sym("w")],
            [
              sym("if"),
              [sym("=="), sym("w"), 0n],
              [
                sym("progn"),
                [sym("if"), [sym("<"), sym("cur_pos"), 0n], [sym("set!"), sym("cur_pos"), sym("i")]],
                [sym("set!"), sym("cur_len"), [sym("+"), sym("cur_len"), 1n]],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("cur_len"), 2n], [sym(">"), sym("cur_len"), sym("best_len")]],
                  [
                    sym("progn"),
                    [sym("set!"), sym("best_pos"), sym("cur_pos")],
                    [sym("set!"), sym("best_len"), sym("cur_len")]
                  ]
                ]
              ],
              [sym("progn"), [sym("set!"), sym("cur_pos"), -1n], [sym("set!"), sym("cur_len"), 0n]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("let"),
          [[sym("pos"), sym("i64"), 0n]],
          [sym("set!"), sym("i"), 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), 8n],
            [
              sym("if"),
              [sym("and"), [sym(">="), sym("best_len"), 2n], [sym("=="), sym("i"), sym("best_pos")]],
              [
                sym("progn"),
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("pos"), [sym("trunc"), sym("i8"), 58n]],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("buf")],
                  [sym("+"), sym("pos"), 1n],
                  [sym("trunc"), sym("i8"), 58n]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 2n]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("best_len")]],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("i"), 0n],
                [
                  sym("not"),
                  [
                    sym("and"),
                    [sym(">="), sym("best_len"), 2n],
                    [sym("=="), sym("i"), [sym("+"), sym("best_pos"), sym("best_len")]]
                  ]
                ]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("pos"), [sym("trunc"), sym("i8"), 58n]],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("w"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], [sym("*"), sym("i"), 8n]]
                ],
                [sym("started"), sym("i64"), 0n],
                [sym("sh"), sym("i64"), 12n]
              ],
              [
                sym("while"),
                [sym(">="), sym("sh"), 0n],
                [
                  sym("let"),
                  [[sym("nib"), sym("i64"), [sym("and"), [sym("shr"), sym("w"), sym("sh")], 15n]]],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("!="), sym("nib"), 0n],
                      [sym("!="), sym("started"), 0n],
                      [sym("=="), sym("sh"), 0n]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("ch"),
                          sym("i64"),
                          [sym("if"), [sym("<"), sym("nib"), 10n], [sym("+"), 48n, sym("nib")], [sym("+"), 87n, sym("nib")]]
                        ]
                      ],
                      [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("buf")],
                        sym("pos"),
                        [sym("trunc"), sym("i8"), sym("ch")]
                      ],
                      [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
                      [sym("set!"), sym("started"), 1n]
                    ]
                  ]
                ],
                [sym("set!"), sym("sh"), [sym("-"), sym("sh"), 4n]]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("pos")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp6_listen",
      [[sym("port_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3n]],
            [sym("loopback"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0n], 0n, 1n]],
            [
              sym("port"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("raw_p"), 0n], [sym("-"), 0n, sym("raw_p")], sym("raw_p")]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 0n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 10n, 526337n, 0n]]],
            [sym("if"), [sym("<"), sym("lfd"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [
                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]
              ],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
              [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1n, 2n, sym("one_i"), 4n],
              [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 28n],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 10n]],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                2n,
                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("sa_i")],
                3n,
                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("loopback"), 0n],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 23n, [sym("trunc"), sym("i8"), 1n]]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 28n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [null]]]
              ],
              [sym("tailcall"), "rt_acr_tcp_listen_publish", sym("lfd"), 28n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp6_connect",
      [[sym("host_str"), sym("val")], [sym("port_val"), sym("val")], [sym("timeout_ms_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("hw"), sym("i64"), [sym("val->i64"), sym("host_str")]],
          [sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2n]],
            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8n]],
            [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3n]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 1n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]],
            [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 28n],
            [
              sym("if"),
              [
                sym("=="),
                [
                  sym("call"),
                  "rt_acr_parse_ipv6",
                  [sym("+"), sym("ho"), 16n],
                  sym("hlen"),
                  [sym("+"), sym("sa_i"), 8n]
                ],
                0n
              ],
              [sym("ret"), [null]]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 10n, 526337n, 0n]]],
              [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
              [
                sym("let"),
                [
                  [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                  [sym("deadline"), sym("i64"), -1n]
                ],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
                [sym("sys-void"), sym("setsockopt"), sym("fd"), 6n, 1n, sym("one_i"), 4n],
                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 10n]],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("sa_i")],
                  2n,
                  [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("sa_i")],
                  3n,
                  [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("tmo_ms"), 0n],
                  [
                    sym("let"),
                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                    [
                      sym("if"),
                      [sym("<"), sym("now"), 0n],
                      [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                    ],
                    [
                      sym("let"),
                      [[sym("tc"), sym("i64"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")]]],
                      [sym("set!"), sym("deadline"), [sym("+"), sym("now"), [sym("*"), sym("tc"), 1000000n]]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), sym("sa_i"), 28n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), 0n],
                    [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                  ],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("rc"), -115n],
                      [sym("=="), sym("rc"), -114n],
                      [sym("=="), sym("rc"), -4n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_connect_wait", sym("fd"), sym("tmo_ms"), sym("deadline")], 0n],
                        [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                      ],
                      [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                    ]
                  ],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("ret"), [null]]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_bind",
      [[sym("host_str"), sym("val")], [sym("port_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("hw"), sym("i64"), [sym("val->i64"), sym("host_str")]],
          [sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2n]],
            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8n]],
            [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 0n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [
              [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
              [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
              [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("af"), sym("i64"), 0n],
              [sym("salen"), sym("i64"), 0n]
            ],
            [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 28n],
            [
              sym("if"),
              [sym("=="), sym("hlen"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("af"), 2n],
                [sym("set!"), sym("salen"), 16n],
                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 2n]],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("sa_i")],
                  2n,
                  [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), sym("sa_i")],
                  3n,
                  [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
                ],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("sa_i")], 4n, [sym("trunc"), sym("i32"), 0n]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("ip4"),
                    sym("i64"),
                    [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16n], sym("hlen")]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("ip4"), 0n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("af"), 2n],
                    [sym("set!"), sym("salen"), 16n],
                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 2n]],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("sa_i")],
                      2n,
                      [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
                    ],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("sa_i")],
                      3n,
                      [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
                    ],
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), sym("sa_i")],
                      4n,
                      [sym("trunc"), sym("i32"), sym("ip4")]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [
                        sym("call"),
                        "rt_acr_parse_ipv6",
                        [sym("+"), sym("ho"), 16n],
                        sym("hlen"),
                        [sym("+"), sym("sa_i"), 8n]
                      ],
                      0n
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("af"), 10n],
                      [sym("set!"), sym("salen"), 28n],
                      [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 10n]],
                      [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("sa_i")],
                        2n,
                        [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
                      ],
                      [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("sa_i")],
                        3n,
                        [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
                      ]
                    ],
                    [sym("ret"), [null]]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), sym("af"), 526338n, 0n]]],
              [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("bind"), sym("fd"), sym("sa_i"), sym("salen")], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
              ],
              [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], 0n, 28n],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0n, [sym("trunc"), sym("i32"), 28n]],
              [
                sym("if"),
                [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("fd"), sym("sa_out_i"), sym("alen_i")], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("hi"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2n]]
                  ],
                  [
                    sym("lo"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3n]]
                  ],
                  [sym("bport"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8n], sym("lo")]],
                  [sym("pub"), sym("val"), [sym("call"), "rt_acr_tcp_fd_publish_kind", sym("fd"), 2n]]
                ],
                [sym("if"), [sym("=="), [sym("val->i64"), sym("pub")], 7n], [sym("ret"), [null]]],
                [sym("tailcall"), "rt_b_cons", sym("pub"), [sym("fix-word"), [sym("shl"), sym("bport"), 3n]]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_send_to",
      [
        [sym("fd_val"), sym("val")],
        [sym("host_str"), sym("val")],
        [sym("port_val"), sym("val")],
        [sym("data_str"), sym("val")],
        [sym("timeout_ms_val"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
          [sym("hw"), sym("i64"), [sym("val->i64"), sym("host_str")]],
          [sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]],
          [sym("dw"), sym("i64"), [sym("val->i64"), sym("data_str")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("pw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("hw"), 7n], 2n],
            [sym("!="), [sym("and"), sym("dw"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2n]],
            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8n]],
            [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3n]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("port"), 1n], [sym(">"), sym("port"), 65535n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]], [sym("salen"), sym("i64"), 0n]],
            [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 28n],
            [
              sym("let"),
              [
                [
                  sym("ip4"),
                  sym("i64"),
                  [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16n], sym("hlen")]
                ]
              ],
              [
                sym("if"),
                [sym(">="), sym("ip4"), 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("salen"), 16n],
                  [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 2n]],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("sa_i")],
                    2n,
                    [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
                  ],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), sym("sa_i")],
                    3n,
                    [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
                  ],
                  [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("sa_i")],
                    4n,
                    [sym("trunc"), sym("i32"), sym("ip4")]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("call"),
                      "rt_acr_parse_ipv6",
                      [sym("+"), sym("ho"), 16n],
                      sym("hlen"),
                      [sym("+"), sym("sa_i"), 8n]
                    ],
                    0n
                  ],
                  [
                    sym("progn"),
                    [sym("set!"), sym("salen"), 28n],
                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n, [sym("trunc"), sym("i16"), 10n]],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("sa_i")],
                      2n,
                      [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8n], 255n]]
                    ],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("sa_i")],
                      3n,
                      [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255n]]
                    ]
                  ],
                  [sym("ret"), [null]]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3n]],
                [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]],
                [sym("deadline"), sym("i64"), -1n],
                [sym("rc"), sym("i64"), -1n]
              ],
              [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let*"),
                  [
                    [sym("doff"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_str")], 2n]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("doff")], 8n]]
                  ],
                  [
                    sym("set!"),
                    sym("rc"),
                    [
                      sym("sys"),
                      sym("sendto"),
                      sym("fd"),
                      [sym("+"), sym("doff"), 16n],
                      sym("slen"),
                      16448n,
                      sym("sa_i"),
                      sym("salen")
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [sym("if"), [sym("!="), sym("rc"), -11n], [sym("break")]],
                [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("break")]],
                [
                  sym("let"),
                  [[sym("wdl"), sym("i64"), -1n]],
                  [
                    sym("if"),
                    [sym(">"), sym("tmo_ms"), 0n],
                    [
                      sym("let-mv"),
                      [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                      [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                      [sym("set!"), sym("deadline"), sym("d2")],
                      [sym("set!"), sym("wdl"), sym("w2")]
                    ]
                  ],
                  [sym("if"), [sym("and"), [sym(">"), sym("tmo_ms"), 0n], [sym("<"), sym("wdl"), 0n]], [sym("break")]],
                  [
                    sym("if"),
                    [
                      sym("<="),
                      [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 4n, sym("wdl"), [sym("+"), sym("th"), 1n]],
                      0n
                    ],
                    [sym("break")]
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
              [
                sym("ret"),
                [sym("if"), [sym("<"), sym("rc"), 0n], [null], [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_recv_from",
      [
        [sym("fd_val"), sym("val")],
        [sym("max_bytes_val"), sym("val")],
        [sym("timeout_ms_val"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
          [sym("mw"), sym("i64"), [sym("val->i64"), sym("max_bytes_val")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("max_b"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("max_b"), 0n], [sym(">"), sym("max_b"), 16777216n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let*"),
            [
              [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3n]],
              [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]
            ],
            [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [
                [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
                [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                [sym("buf"), sym("i64"), 0n],
                [sym("mcap"), sym("i64"), 0n],
                [sym("deadline"), sym("i64"), -1n],
                [sym("rc"), sym("i64"), -1n]
              ],
              [
                sym("if"),
                [sym("<="), sym("max_b"), 4096n],
                [sym("set!"), sym("buf"), sym("sbuf")],
                [
                  sym("let*"),
                  [
                    [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("max_b"), 4095n], -4096n]],
                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                    [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [null]]]
                  ],
                  [sym("set!"), sym("buf"), sym("m")],
                  [sym("set!"), sym("mcap"), sym("cap")]
                ]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0n, 128n],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0n, [sym("trunc"), sym("i32"), 128n]],
                [
                  sym("set!"),
                  sym("rc"),
                  [sym("sys"), sym("recvfrom"), sym("fd"), sym("buf"), sym("max_b"), 64n, sym("sa_i"), sym("alen_i")]
                ],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [sym("if"), [sym("!="), sym("rc"), -11n], [sym("break")]],
                [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("break")]],
                [
                  sym("let"),
                  [[sym("wdl"), sym("i64"), -1n]],
                  [
                    sym("if"),
                    [sym(">"), sym("tmo_ms"), 0n],
                    [
                      sym("let-mv"),
                      [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                      [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                      [sym("set!"), sym("deadline"), sym("d2")],
                      [sym("set!"), sym("wdl"), sym("w2")]
                    ]
                  ],
                  [sym("if"), [sym("and"), [sym(">"), sym("tmo_ms"), 0n], [sym("<"), sym("wdl"), 0n]], [sym("break")]],
                  [
                    sym("if"),
                    [
                      sym("<="),
                      [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 1n, sym("wdl"), [sym("+"), sym("th"), 1n]],
                      0n
                    ],
                    [sym("break")]
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
              [
                sym("if"),
                [sym("<"), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("if"), [sym(">"), sym("mcap"), 0n], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("payload"),
                    sym("val"),
                    [
                      sym("if"),
                      [sym("=="), sym("rc"), 0n],
                      [sym("data"), "acr_d_reactor_empty"],
                      [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]
                    ]
                  ]
                ],
                [sym("if"), [sym(">"), sym("mcap"), 0n], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                [
                  sym("let*"),
                  [
                    [
                      sym("fam"),
                      sym("i64"),
                      [
                        sym("and"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0n]],
                        65535n
                      ]
                    ],
                    [
                      sym("phi"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 2n]]
                    ],
                    [
                      sym("plo"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 3n]]
                    ],
                    [sym("pport"), sym("i64"), [sym("or"), [sym("shl"), sym("phi"), 8n], sym("plo")]],
                    [
                      sym("peer_ip"),
                      sym("val"),
                      [
                        sym("if"),
                        [sym("=="), sym("fam"), 2n],
                        [sym("call"), "rt_acr_fmt_ipv4", [sym("+"), sym("sa_i"), 4n]],
                        [
                          sym("if"),
                          [sym("=="), sym("fam"), 10n],
                          [sym("call"), "rt_acr_fmt_ipv6", [sym("+"), sym("sa_i"), 8n]],
                          [sym("data"), "acr_d_reactor_empty"]
                        ]
                      ]
                    ],
                    [
                      sym("l2"),
                      sym("val"),
                      [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("pport"), 3n]], [null]]
                    ],
                    [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("peer_ip"), sym("l2")]]
                  ],
                  [sym("tailcall"), "rt_b_cons", sym("payload"), sym("l1")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_close",
      [[sym("fd_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_acr_tcp_close", sym("fd_val")]
    ]
  ];
}

/** Return additional static .data forms for distributed node diagnostics and ALNODE02 handshake labels. */
// local
function xaAcrReactorNodeDataForms(): unknown {
  return [
    [
      sym("data"),
      "acr_d_node_msg_cookie",
      "string",
      "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
    ],
    [sym("data"), "acr_d_node_msg_net_err", "string", "ACR node network error\n"],
    [
      sym("data"),
      "acr_d_node_msg_no_peer",
      "string",
      "send: no node-connect connection to the destination node\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_send_err",
      "string",
      "send: remote node connection failed or stayed full for 1 s (dropped; node-connect again)\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_bind_err",
      "string",
      "node-listen: cannot bind or listen on the node port (address already in use?)\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_host",
      "string",
      "node-connect: host must be a dotted-quad IPv4 address or localhost\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_auth",
      "string",
      "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, or not an Alien node)\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_nc_cap",
      "string",
      "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_nc_to",
      "string",
      "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_nc_sh",
      "string",
      "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_nc_rst",
      "string",
      "node-connect: network error during the handshake (connection reset)\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_nc_conn",
      "string",
      "node-connect: cannot reach the listener (connection refused, unreachable, or 10 s connect timeout)\n"
    ],
    [sym("data"), "acr_d_node_msg_clone_err", "string", "ACR node thread creation error\n"],
    [
      sym("data"),
      "acr_d_node_msg_relisten",
      "string",
      "node-listen: this node is already listening (a repeat call needs the same node-id and port 0 or the bound port)\n"
    ],
    [
      sym("data"),
      "acr_d_node_msg_id0",
      "string",
      "node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n"
    ],
    [sym("data"), "acr_d_node_magic", "raw", [65n, 76n, 78n, 79n, 68n, 69n, 48n, 50n]],
    [sym("data"), "acr_d_node_lbl_c", "raw", [65n, 76n, 78n, 79n, 68n, 69n, 45n, 67n]],
    [sym("data"), "acr_d_node_lbl_s", "raw", [65n, 76n, 78n, 79n, 68n, 69n, 45n, 83n]]
  ];
}

/** Return Alien-S v2 routines for ACR distributed node-listen, node-connect and remote send primitives. */
// local
function xaAcrReactorNodeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_node_backoff",
      [[sym("wake_ns"), sym("i64")]],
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
            sym("let"),
            [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]]],
            [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
            [sym("store"), sym("i64"), sym("ts"), 8n, 50000n],
            [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n],
            [sym("ret")]
          ]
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
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928n]], 0n, 2n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122936n]], 0n, sym("wake_ns")],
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
      sym("routine"),
      "rt_acr_node_lock_peer",
      [[sym("peer"), sym("i64")], [sym("dl_ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lk"), sym("i64"), [sym("+"), sym("peer"), 16n]]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n], 0n],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 0n, 1n],
              [sym("if"), sym("ok"), [sym("ret"), 0n]]
            ]
          ],
          [
            sym("let"),
            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
              [sym("ret"), -1n]
            ],
            [sym("call-void"), "rt_acr_node_backoff", [sym("+"), sym("now"), 50000n]]
          ]
        ],
        [sym("ret"), -1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_wait_dl",
      [[sym("fd"), sym("i64")], [sym("events"), sym("i64")], [sym("dl_ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [
            [
              sym("wms"),
              sym("i64"),
              [sym("sdiv"), [sym("+"), [sym("-"), sym("dl_ns"), sym("now")], 999999n], 1000000n]
            ]
          ],
          [
            sym("tailcall"),
            "rt_acr_reactor_wait_fd",
            sym("fd"),
            sym("events"),
            [sym("if"), [sym("<"), sym("wms"), 1n], 1n, sym("wms")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_xfer",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("is_write"), sym("i64")],
        [sym("dl_ns"), sym("i64")]
      ],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("off"), sym("i64"), 0n], [sym("rc"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("if"),
            [sym("!="), sym("is_write"), 0n],
            [
              sym("set!"),
              sym("rc"),
              [
                sym("sys"),
                sym("sendto"),
                sym("fd"),
                [sym("+"), sym("buf"), sym("off")],
                [sym("-"), sym("n"), sym("off")],
                16448n,
                0n,
                0n
              ]
            ],
            [
              sym("set!"),
              sym("rc"),
              [
                sym("sys"),
                sym("recvfrom"),
                sym("fd"),
                [sym("+"), sym("buf"), sym("off")],
                [sym("-"), sym("n"), sym("off")],
                64n,
                0n,
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [sym(">"), sym("rc"), 0n],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
            [
              sym("if"),
              [sym("!="), sym("rc"), -4n],
              [
                sym("progn"),
                [sym("if"), [sym("=="), sym("rc"), 0n], [sym("ret"), sym("off"), 0n]],
                [sym("if"), [sym("!="), sym("rc"), -11n], [sym("ret"), sym("off"), sym("rc")]],
                [
                  sym("let"),
                  [
                    [
                      sym("wr"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_acr_node_wait_dl",
                        sym("fd"),
                        [sym("if"), [sym("!="), sym("is_write"), 0n], 4n, 1n],
                        sym("dl_ns")
                      ]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("wr"), 0n], [sym("ret"), sym("off"), -11n]],
                  [sym("if"), [sym("<"), sym("wr"), 0n], [sym("ret"), sym("off"), sym("wr")]]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("off"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_client_hs",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
        [sym("call"), "rt_w2p_cookie_get"],
        [sym("if"), [sym("=="), sym("ck_p"), 0n], [sym("ret"), 0n]]
      ],
      [
        sym("let*"),
        [
          [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 40n]]],
          [sym("ns_p"), sym("i64"), [sym("+"), sym("sbuf"), 8n]],
          [sym("cbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64n]]],
          [sym("cmac_p"), sym("i64"), [sym("+"), sym("cbuf"), 32n]],
          [sym("smac_rx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
          [sym("smac_exp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
          [sym("now1"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
        ],
        [sym("if"), [sym("<"), sym("now1"), 0n], [sym("ret"), 5n]],
        [
          sym("let-mv"),
          [[sym("g1"), sym("i64")], [sym("s1"), sym("i64")]],
          [
            sym("call"),
            "rt_acr_node_xfer",
            sym("fd"),
            sym("sbuf"),
            40n,
            0n,
            [sym("+"), sym("now1"), 5000000000n]
          ],
          [
            sym("if"),
            [sym("!="), sym("s1"), 1n],
            [
              sym("progn"),
              [sym("if"), [sym(">"), sym("g1"), 0n], [sym("ret"), 4n]],
              [sym("if"), [sym("=="), sym("s1"), 0n], [sym("ret"), 2n]],
              [sym("if"), [sym("=="), sym("s1"), -11n], [sym("ret"), 3n]],
              [sym("ret"), 5n]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sbuf")], 0n],
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "acr_d_node_magic"]]],
              0n
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("sys"), sym("getrandom"), sym("cbuf"), 32n, 0n], 32n],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [
              sym("call"),
              "rt_w2p_mac",
              [sym("val->i64"), [sym("data"), "acr_d_node_lbl_c"]],
              sym("ns_p"),
              sym("cbuf"),
              sym("cmac_p")
            ],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
          [sym("if"), [sym("<"), sym("now2"), 0n], [sym("ret"), 5n]],
          [
            sym("let-mv"),
            [[sym("g2"), sym("i64")], [sym("s2"), sym("i64")]],
            [
              sym("call"),
              "rt_acr_node_xfer",
              sym("fd"),
              sym("cbuf"),
              64n,
              1n,
              [sym("+"), sym("now2"), 5000000000n]
            ],
            [sym("if"), [sym("!="), sym("s2"), 1n], [sym("ret"), 5n]]
          ]
        ],
        [
          sym("let"),
          [[sym("now3"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
          [sym("if"), [sym("<"), sym("now3"), 0n], [sym("ret"), 5n]],
          [
            sym("let-mv"),
            [[sym("g3"), sym("i64")], [sym("s3"), sym("i64")]],
            [
              sym("call"),
              "rt_acr_node_xfer",
              sym("fd"),
              sym("smac_rx"),
              32n,
              0n,
              [sym("+"), sym("now3"), 5000000000n]
            ],
            [
              sym("if"),
              [sym("!="), sym("s3"), 1n],
              [sym("ret"), [sym("if"), [sym(">"), sym("g3"), 0n], 2n, 0n]]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [
              sym("call"),
              "rt_w2p_mac",
              [sym("val->i64"), [sym("data"), "acr_d_node_lbl_s"]],
              sym("cbuf"),
              sym("ns_p"),
              sym("smac_exp")
            ],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_w2p_ct_eq", sym("smac_exp"), sym("smac_rx"), 32n], 0n],
          [sym("ret"), 0n]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_dial",
      [[sym("fd"), sym("i64")], [sym("ip"), sym("i64")], [sym("pi"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("one"), sym("ptr"), [sym("alloca"), 8n]], [sym("sa"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("store"), sym("i32"), sym("one"), 0n, [sym("trunc"), sym("i32"), 1n]],
        [sym("sys-void"), sym("setsockopt"), sym("fd"), 6n, 1n, [sym("ptr->i64"), sym("one")], 4n],
        [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0n], 16n],
        [sym("store"), sym("i16"), sym("sa"), 0n, [sym("trunc"), sym("i16"), 2n]],
        [sym("store"), sym("i8"), sym("sa"), 2n, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8n]]],
        [sym("store"), sym("i8"), sym("sa"), 3n, [sym("trunc"), sym("i8"), sym("pi")]],
        [sym("store"), sym("i32"), sym("sa"), 4n, [sym("trunc"), sym("i32"), sym("ip")]],
        [
          sym("let"),
          [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16n]]],
          [
            sym("if"),
            [sym("!="), sym("rc"), 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("rc"), -115n],
                  [sym("!="), sym("rc"), -114n],
                  [sym("!="), sym("rc"), -4n]
                ],
                [sym("ret"), 6n]
              ],
              [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), 6n]],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("call"), "rt_acr_connect_wait", sym("fd"), 10000n, [sym("+"), sym("now"), 10000000000n]],
                    0n
                  ],
                  [sym("ret"), 6n]
                ]
              ]
            ]
          ]
        ],
        [sym("tailcall"), "rt_acr_node_client_hs", sym("fd")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_peer_get",
      [[sym("ni"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("plk"), sym("i64"), [sym("sym-addr"), "rt_peer_lock"]],
          [sym("bkt"), sym("i64"), [sym("and"), sym("ni"), 255n]],
          [sym("bkts_i"), sym("i64"), [sym("sym-addr"), "rt_peer_buckets"]],
          [sym("peer"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("plk")],
        [sym("call-void"), "rt_w2p_tc_lock_set", 64n],
        [
          sym("let"),
          [
            [
              sym("cur"),
              sym("i64"),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n]
            ]
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("ni")],
              [sym("break")]
            ],
            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("cur"), 0n],
            [sym("set!"), sym("peer"), sym("cur")],
            [
              sym("let"),
              [[sym("new_p"), sym("i64"), [sym("call"), "rt_perm_alloc_try", 48n]]],
              [
                sym("if"),
                [sym("!="), sym("new_p"), 0n],
                [
                  sym("let"),
                  [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("new_p")]]],
                  [sym("store"), sym("i64"), sym("np"), 0n, sym("ni")],
                  [sym("store-rel"), sym("i64"), sym("np"), 8n, -1n],
                  [sym("store"), sym("i64"), sym("np"), 16n, 0n],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("np"),
                    24n,
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n]
                  ],
                  [sym("store-rel"), sym("i64"), sym("np"), 32n, 0n],
                  [sym("store"), sym("i64"), sym("np"), 40n, 0n],
                  [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n, sym("new_p")],
                  [sym("set!"), sym("peer"), sym("new_p")]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_w2p_tc_lock_clr", 64n],
        [sym("call-void"), "rt_spin_unlock", sym("plk")],
        [sym("ret"), sym("peer")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_drop_fd_locked",
      [[sym("peer"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, -1n],
      [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd"), 0n],
      [sym("sys-void"), sym("shutdown"), sym("fd"), 2n]
    ],
    [
      sym("routine"),
      "rt_acr_node_write_frame",
      [
        [sym("peer"), sym("i64")],
        [sym("hdr"), sym("i64")],
        [sym("enc"), sym("i64")],
        [sym("plen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("mh"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56n]]],
          [sym("iov"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
          [sym("lk"), sym("i64"), [sym("+"), sym("peer"), 16n]],
          [sym("total"), sym("i64"), [sym("+"), sym("plen"), 12n]],
          [sym("dl"), sym("i64"), 0n],
          [sym("off"), sym("i64"), 0n],
          [sym("got"), sym("i64"), 0n],
          [sym("fd"), sym("i64"), -1n]
        ],
        [sym("memset"), [sym("i64->ptr"), sym("mh")], [sym("trunc"), sym("i8"), 0n], 56n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 16n, sym("iov")],
        [
          sym("while"),
          [sym("=="), sym("got"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n], 0n],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 0n, 1n],
              [sym("if"), sym("ok"), [sym("set!"), sym("got"), 1n]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("got"), 0n],
            [
              sym("let"),
              [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), 1n]],
              [
                sym("if"),
                [sym("=="), sym("dl"), 0n],
                [sym("set!"), sym("dl"), [sym("+"), sym("now"), 999999999n]]
              ],
              [sym("if"), [sym(">="), sym("now"), sym("dl")], [sym("ret"), 1n]],
              [sym("call-void"), "rt_acr_node_backoff", [sym("+"), sym("now"), 50000n]]
            ]
          ]
        ],
        [sym("set!"), sym("fd"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n]],
        [
          sym("if"),
          [sym("<"), sym("fd"), 0n],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 1n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("<"), sym("off"), 12n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 0n, [sym("+"), sym("hdr"), sym("off")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 8n, [sym("-"), 12n, sym("off")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 16n, [sym("+"), sym("enc"), 24n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 24n, sym("plen")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("mh")],
                24n,
                [sym("if"), [sym(">"), sym("plen"), 0n], 2n, 1n]
              ]
            ],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("iov")],
                0n,
                [sym("+"), [sym("+"), sym("enc"), 12n], sym("off")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 8n, [sym("-"), sym("total"), sym("off")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 24n, 1n]
            ]
          ],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_sys_sendmsg", sym("fd"), sym("mh"), 16448n]]],
            [
              sym("if"),
              [sym(">"), sym("rc"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                [
                  sym("if"),
                  [sym(">="), sym("off"), sym("total")],
                  [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0n]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc"), -4n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), -11n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), sym("dl"), 0n],
                        [
                          sym("let"),
                          [[sym("now0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                          [
                            sym("set!"),
                            sym("dl"),
                            [sym("if"), [sym("<"), sym("now0"), 0n], 1n, [sym("+"), sym("now0"), 999999999n]]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym(">"), [sym("call"), "rt_acr_node_wait_dl", sym("fd"), 4n, sym("dl")], 0n],
                        [sym("continue")]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("pnid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("peer")], 0n]],
                      [sym("cgen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n]]
                    ],
                    [sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("fd")],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("pnid"), sym("cgen")],
                    [sym("ret"), 1n]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_send_remote",
      [[sym("raw_pid"), sym("i64")], [sym("dst_node"), sym("i64")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("peer"), sym("i64"), [sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]],
        [
          sym("if"),
          [sym("=="), sym("peer"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_no_peer"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("call-void"), "rt_acr_reactor_ensure"],
        [
          sym("let*"),
          [
            [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg"), 1n]],
            [
              sym("plen"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16n], 4294967295n]
            ],
            [sym("hdr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
          ],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), sym("hdr")],
            0n,
            [sym("trunc"), sym("i32"), sym("plen")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hdr")], 4n, sym("raw_pid")],
          [
            sym("let"),
            [
              [
                sym("st"),
                sym("i64"),
                [sym("call"), "rt_acr_node_write_frame", sym("peer"), sym("hdr"), sym("enc"), sym("plen")]
              ]
            ],
            [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
            [
              sym("if"),
              [sym("!="), sym("st"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_send_err"]],
                [sym("ret"), [null]]
              ]
            ],
            [sym("ret"), sym("msg")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_send_mon_req",
      [
        [sym("raw_pid"), sym("i64")],
        [sym("dst_node"), sym("i64")],
        [sym("peer"), sym("i64")],
        [sym("my_node"), sym("i64")],
        [sym("my_lid"), sym("i64")],
        [sym("ref"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("now0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [sym("if"), [sym("<"), sym("now0"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("dl"), sym("i64"), [sym("+"), sym("now0"), 999999999n]],
            [sym("lk"), sym("i64"), [sym("+"), sym("peer"), 16n]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_node_lock_peer", sym("peer"), sym("dl")], 0n],
            [sym("ret"), 0n]
          ],
          [
            sym("let"),
            [
              [sym("fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n]],
              [sym("cgen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("fd"), 0n], [sym("<="), sym("cgen"), 0n]],
              [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [
                sym("=="),
                [
                  sym("call"),
                  "rt_acr_rmon_add",
                  sym("ref"),
                  sym("my_node"),
                  sym("my_lid"),
                  sym("raw_pid"),
                  sym("dst_node"),
                  sym("cgen")
                ],
                0n
              ],
              [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), -1n]]
            ],
            [
              sym("let"),
              [
                [sym("cbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
                [sym("mh"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56n]]],
                [sym("iov"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                [sym("off"), sym("i64"), 0n]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("cbuf")],
                0n,
                [sym("trunc"), sym("i32"), 2147483649n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 4n, sym("raw_pid")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 12n, sym("my_node")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 20n, sym("my_lid")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 28n, sym("ref")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 36n, 0n],
              [sym("memset"), [sym("i64->ptr"), sym("mh")], [sym("trunc"), sym("i8"), 0n], 56n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 16n, sym("iov")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 24n, 1n],
              [
                sym("while"),
                [sym("<"), sym("off"), 44n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 0n, [sym("+"), sym("cbuf"), sym("off")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 8n, [sym("-"), 44n, sym("off")]],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_sys_sendmsg", sym("fd"), sym("mh"), 16448n]]],
                  [
                    sym("if"),
                    [sym(">"), sym("rc"), 0n],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                    [
                      sym("if"),
                      [sym("!="), sym("rc"), -4n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("=="), sym("rc"), -11n],
                          [
                            sym("if"),
                            [sym(">"), [sym("call"), "rt_acr_node_wait_dl", sym("fd"), 4n, sym("dl")], 0n],
                            [sym("continue")]
                          ]
                        ],
                        [sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("fd")],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("dst_node"), sym("cgen")],
                        [sym("ret"), 2n]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("lk")],
              [sym("ret"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_read_exact_dl",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("timeout_ns"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("now0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [sym("if"), [sym("<"), sym("now0"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("dl"), sym("i64"), [sym("+"), sym("now0"), sym("timeout_ns")]],
            [sym("off"), sym("i64"), 0n],
            [sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
            [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
          ],
          [
            sym("while"),
            [sym("<"), sym("off"), sym("n")],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sys"),
                    sym("recvfrom"),
                    sym("fd"),
                    [sym("+"), sym("buf"), sym("off")],
                    [sym("-"), sym("n"), sym("off")],
                    64n,
                    0n,
                    0n
                  ]
                ]
              ],
              [
                sym("if"),
                [sym(">"), sym("rc"), 0n],
                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                [
                  sym("if"),
                  [sym("!="), sym("rc"), -4n],
                  [
                    sym("progn"),
                    [sym("if"), [sym("or"), [sym("=="), sym("rc"), 0n], [sym("!="), sym("rc"), -11n]], [sym("ret"), 0n]],
                    [
                      sym("let"),
                      [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                      [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl")]],
                        [sym("ret"), 0n]
                      ],
                      [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("dl"), sym("now")]]],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("ts_i")],
                          0n,
                          [sym("udiv"), sym("rem"), 1000000000n]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("ts_i")],
                          8n,
                          [sym("urem"), sym("rem"), 1000000000n]
                        ],
                        [
                          sym("store"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("pfd_i")],
                          0n,
                          [sym("trunc"), sym("i32"), sym("fd")]
                        ],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 4n, [sym("trunc"), sym("i16"), 1n]],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6n, [sym("trunc"), sym("i16"), 0n]],
                        [
                          sym("let"),
                          [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd_i"), 1n, sym("ts_i"), 0n, 8n]]],
                          [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
                          [sym("if"), [sym("<="), sym("prc"), 0n], [sym("ret"), 0n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ctrl_write_exact",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("dl_ns"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), 0n],
          [sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sys"),
                  sym("sendto"),
                  sym("fd"),
                  [sym("+"), sym("buf"), sym("off")],
                  [sym("-"), sym("n"), sym("off")],
                  16448n,
                  0n,
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("rc"), 0n],
              [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
              [
                sym("if"),
                [sym("!="), sym("rc"), -4n],
                [
                  sym("progn"),
                  [sym("if"), [sym("!="), sym("rc"), -11n], [sym("ret"), -1n]],
                  [
                    sym("let"),
                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                    [
                      sym("if"),
                      [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
                      [sym("ret"), [sym("if"), [sym(">"), sym("off"), 0n], -1n, 0n]]
                    ],
                    [
                      sym("let"),
                      [[sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]]],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ts_i")],
                        0n,
                        [sym("udiv"), sym("rem"), 1000000000n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ts_i")],
                        8n,
                        [sym("urem"), sym("rem"), 1000000000n]
                      ],
                      [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("pfd_i")],
                        0n,
                        [sym("trunc"), sym("i32"), sym("fd")]
                      ],
                      [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 4n, [sym("trunc"), sym("i16"), 4n]],
                      [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6n, [sym("trunc"), sym("i16"), 0n]],
                      [
                        sym("let"),
                        [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd_i"), 1n, sym("ts_i"), 0n, 8n]]],
                        [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
                        [
                          sym("if"),
                          [sym("=="), sym("prc"), 0n],
                          [sym("ret"), [sym("if"), [sym(">"), sym("off"), 0n], -1n, 0n]]
                        ],
                        [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), -1n]],
                        [
                          sym("let"),
                          [
                            [
                              sym("rev"),
                              sym("i64"),
                              [
                                sym("and"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6n]],
                                65535n
                              ]
                            ]
                          ],
                          [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56n], 0n], [sym("ret"), -1n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ctrl_alloc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_ctrl_fl_lock"]],
          [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_ctrl_fl_head"]],
          [sym("n"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("fl")],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 64n]]
        ],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ctrl_free",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("job"), 0n], [sym("ret")]],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_ctrl_fl_lock"]],
          [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_ctrl_fl_head"]]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("job")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n, sym("job")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ctrl_worker_entry",
      [[sym("unused"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("qlk"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_lock"]],
          [sym("qhd"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_head"]],
          [sym("qtl"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_tail"]],
          [sym("qft"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_futex"]],
          [sym("qln"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_len"]],
          [sym("fbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("job"), sym("i64"), 0n], [sym("seq"), sym("i64"), 0n]],
            [sym("call-void"), "rt_spin_lock", sym("qlk")],
            [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n]],
            [
              sym("if"),
              [sym("!="), sym("job"), 0n],
              [
                sym("let"),
                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n, sym("nxt")],
                [
                  sym("if"),
                  [sym("=="), sym("nxt"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n, 0n]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qln")], 0n, -1n]
              ],
              [sym("set!"), sym("seq"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0n]]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("qlk")],
            [
              sym("if"),
              [sym("=="), sym("job"), 0n],
              [
                sym("progn"),
                [
                  sym("impl"),
                  [
                    sym("acr-lib"),
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_lib_stopping"]], 0n],
                        0n
                      ],
                      [sym("break")]
                    ]
                  ]
                ],
                [sym("sys-void"), sym("futex"), sym("qft"), 128n, sym("seq"), 0n, 0n, 0n],
                [sym("continue")]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]],
                [sym("kind"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 8n]],
                [sym("a0"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 16n]],
                [sym("a1"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 24n]],
                [sym("a2"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 32n]],
                [sym("a3"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 40n]],
                [sym("a4"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 48n]],
                [sym("a5"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 56n]]
              ],
              [sym("call-void"), "rt_acr_ctrl_free", sym("job")],
              [
                sym("if"),
                [sym("=="), sym("kind"), 1n],
                [
                  sym("let"),
                  [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("a0"), 0n], [sym(">="), sym("now"), 0n]],
                    [
                      sym("let"),
                      [[sym("dl"), sym("i64"), [sym("+"), sym("now"), 250000000n]]],
                      [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("fbuf")],
                        0n,
                        [sym("trunc"), sym("i32"), 2147483650n]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 4n, sym("a1")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 12n, sym("a2")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 20n, sym("a3")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 28n, sym("a4")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 36n, 0n],
                      [sym("call-void"), "rt_spin_lock", sym("a0")],
                      [
                        sym("let"),
                        [[sym("cfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("a0")], 8n]]],
                        [
                          sym("if"),
                          [sym(">="), sym("cfd"), 0n],
                          [
                            sym("if"),
                            [sym("<="), [sym("call"), "rt_acr_ctrl_write_exact", sym("cfd"), sym("fbuf"), 44n, sym("dl")], 0n],
                            [sym("sys-void"), sym("shutdown"), sym("cfd"), 2n]
                          ]
                        ]
                      ],
                      [sym("call-void"), "rt_spin_unlock", sym("a0")]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("a0"), 0n], [sym("call-void"), "rt_acr_conn_release", sym("a0")]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("kind"), 2n],
                [
                  sym("let"),
                  [
                    [sym("peer"), sym("i64"), [sym("call"), "rt_w2p_peer_lookup", sym("a0")]],
                    [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("peer"), 0n],
                      [sym(">="), sym("now"), 0n],
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("a5")],
                      [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], 0n]
                    ],
                    [
                      sym("let"),
                      [[sym("dl"), sym("i64"), [sym("+"), sym("now"), 250000000n]]],
                      [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("fbuf")],
                        0n,
                        [sym("trunc"), sym("i32"), 2147483651n]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 4n, sym("a1")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 12n, sym("a4")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 20n, sym("a2")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 28n, sym("a3")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 36n, 0n],
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_node_lock_peer", sym("peer"), sym("dl")], 0n],
                        [
                          sym("let"),
                          [
                            [sym("pfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n]],
                            [sym("pgen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n]],
                            [sym("dropped"), sym("i64"), 0n]
                          ],
                          [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("pfd"), 0n], [sym("=="), sym("pgen"), sym("a5")]],
                            [
                              sym("if"),
                              [sym("<"), [sym("call"), "rt_acr_ctrl_write_exact", sym("pfd"), sym("fbuf"), 44n, sym("dl")], 0n],
                              [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("pfd")],
                                [sym("set!"), sym("dropped"), 1n]
                              ]
                            ]
                          ],
                          [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]],
                          [
                            sym("if"),
                            [sym("!="), sym("dropped"), 0n],
                            [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("a0"), sym("a5")]
                          ]
                        ]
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
      "rt_acr_ctrl_ensure",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_ctrl_init_lock"]]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0n],
            0n
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
        ],
        [
          sym("impl"),
          [
            sym("apple"),
            [
              sym("let"),
              [
                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
              ],
              [
                sym("if"),
                [sym("=="), sym("tc"), 0n],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
              ],
              [
                sym("if"),
                [
                  sym("<"),
                  [
                    sym("call"),
                    "rt_pal_thread_spawn_tc",
                    [sym("sym-addr"), "rt_acr_ctrl_worker_entry"],
                    0n,
                    sym("tc"),
                    sym("tid_out")
                  ],
                  0n
                ],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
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
                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
              ],
              [
                sym("if"),
                [sym("=="), sym("tc"), 0n],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
              ],
              [
                sym("if"),
                [
                  sym("<"),
                  [
                    sym("call"),
                    "rt_pal_thread_spawn_tc",
                    [sym("sym-addr"), "rt_acr_ctrl_worker_entry"],
                    0n,
                    sym("tc"),
                    sym("tid_out")
                  ],
                  0n
                ],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
                  [sym("ret")]
                ]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 524288n, 3n, 34n, -1n, 0n]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
              ],
              [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
              [
                sym("let"),
                [
                  [
                    sym("tc"),
                    sym("i64"),
                    [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 65536n], 0n, 0n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("tc"), 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [sym("ret")]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("tid"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_clone_thread",
                        [sym("sym-addr"), "rt_acr_ctrl_worker_entry"],
                        0n,
                        [sym("+"), sym("stk"), 524272n],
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
                      [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                      [sym("call-void"), "rt_spin_unlock", sym("lk")],
                      [sym("ret")]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0n, 1n],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ctrl_submit",
      [[sym("job"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("job"), 0n], [sym("ret"), 0n]],
      [sym("call-void"), "rt_acr_ctrl_ensure"],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [sym("qlk"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_lock"]],
          [sym("qhd"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_head"]],
          [sym("qtl"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_tail"]],
          [sym("qft"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_futex"]],
          [sym("qln"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_len"]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n, 0n],
        [sym("call-void"), "rt_spin_lock", sym("qlk")],
        [
          sym("if"),
          [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qln")], 0n], 16384n],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("qlk")], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n]]],
          [
            sym("if"),
            [sym("=="), sym("tl"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n, sym("job")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n, sym("job")]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 0n, sym("job")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n, sym("job")]
            ]
          ]
        ],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qln")], 0n, 1n],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0n, 1n],
        [sym("call-void"), "rt_spin_unlock", sym("qlk")],
        [sym("sys-void"), sym("futex"), sym("qft"), 129n, 1n, 0n, 0n, 0n],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_send_down_async",
      [
        [sym("conn"), sym("i64")],
        [sym("remote_pid"), sym("i64")],
        [sym("watcher_lid"), sym("i64")],
        [sym("ref"), sym("i64")],
        [sym("reason_code"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("job"), sym("i64"), [sym("call"), "rt_acr_ctrl_alloc"]]],
        [
          sym("if"),
          [sym("=="), sym("job"), 0n],
          [
            sym("progn"),
            [sym("if"), [sym("!="), sym("conn"), 0n], [sym("call-void"), "rt_acr_conn_release", sym("conn")]],
            [sym("ret")]
          ]
        ],
        [
          sym("let"),
          [[sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]]],
          [sym("store"), sym("i64"), sym("jp"), 8n, 1n],
          [sym("store"), sym("i64"), sym("jp"), 16n, sym("conn")],
          [sym("store"), sym("i64"), sym("jp"), 24n, sym("remote_pid")],
          [sym("store"), sym("i64"), sym("jp"), 32n, sym("watcher_lid")],
          [sym("store"), sym("i64"), sym("jp"), 40n, sym("ref")],
          [sym("store"), sym("i64"), sym("jp"), 48n, sym("reason_code")],
          [sym("store"), sym("i64"), sym("jp"), 56n, 0n],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_acr_ctrl_submit", sym("job")], 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_acr_ctrl_free", sym("job")],
              [sym("if"), [sym("!="), sym("conn"), 0n], [sym("call-void"), "rt_acr_conn_release", sym("conn")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_send_demon_async",
      [
        [sym("raw_pid"), sym("i64")],
        [sym("dst_node"), sym("i64")],
        [sym("watcher_node"), sym("i64")],
        [sym("watcher_lid"), sym("i64")],
        [sym("ref"), sym("i64")],
        [sym("conn_gen"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("job"), sym("i64"), [sym("call"), "rt_acr_ctrl_alloc"]]],
        [sym("if"), [sym("=="), sym("job"), 0n], [sym("ret")]],
        [
          sym("let"),
          [[sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]]],
          [sym("store"), sym("i64"), sym("jp"), 8n, 2n],
          [sym("store"), sym("i64"), sym("jp"), 16n, sym("dst_node")],
          [sym("store"), sym("i64"), sym("jp"), 24n, sym("raw_pid")],
          [sym("store"), sym("i64"), sym("jp"), 32n, sym("watcher_lid")],
          [sym("store"), sym("i64"), sym("jp"), 40n, sym("ref")],
          [sym("store"), sym("i64"), sym("jp"), 48n, sym("watcher_node")],
          [sym("store"), sym("i64"), sym("jp"), 56n, sym("conn_gen")],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_acr_ctrl_submit", sym("job")], 0n],
            [sym("call-void"), "rt_acr_ctrl_free", sym("job")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_peer_watch_read_hdr",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("peer"), sym("i64")],
        [sym("my_gen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), 0n],
          [sym("dl"), sym("i64"), 0n],
          [sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), 12n],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sys"),
                  sym("recvfrom"),
                  sym("fd"),
                  [sym("+"), sym("buf"), sym("off")],
                  [sym("-"), 12n, sym("off")],
                  64n,
                  0n,
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("rc"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), sym("off"), 0n],
                  [
                    sym("let"),
                    [[sym("now0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                    [sym("if"), [sym("<"), sym("now0"), 0n], [sym("ret"), 0n]],
                    [sym("set!"), sym("dl"), [sym("+"), sym("now0"), 5000000000n]]
                  ]
                ],
                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc"), -4n],
                [
                  sym("progn"),
                  [sym("if"), [sym("or"), [sym("=="), sym("rc"), 0n], [sym("!="), sym("rc"), -11n]], [sym("ret"), 0n]],
                  [
                    sym("if"),
                    [sym("=="), sym("off"), 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0n, 5n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8n, 0n]
                    ],
                    [
                      sym("let"),
                      [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                      [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl")]],
                        [sym("ret"), 0n]
                      ],
                      [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("dl"), sym("now")]]],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("ts_i")],
                          0n,
                          [sym("udiv"), sym("rem"), 1000000000n]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("ts_i")],
                          8n,
                          [sym("urem"), sym("rem"), 1000000000n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("pfd_i")],
                    0n,
                    [sym("trunc"), sym("i32"), sym("fd")]
                  ],
                  [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 4n, [sym("trunc"), sym("i16"), 1n]],
                  [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6n, [sym("trunc"), sym("i16"), 0n]],
                  [
                    sym("let"),
                    [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd_i"), 1n, sym("ts_i"), 0n, 8n]]],
                    [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
                    [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), 0n]],
                    [
                      sym("if"),
                      [sym("=="), sym("prc"), 0n],
                      [
                        sym("if"),
                        [sym("!="), sym("off"), 0n],
                        [sym("ret"), 0n],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], sym("fd")],
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("my_gen")]
                          ],
                          [sym("ret"), 0n]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_peer_watch_loop",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("impl"), [sym("acr-lib"), [sym("call-void"), "rt_acr_lib_thr_forget"]]],
      [
        sym("let*"),
        [
          [sym("my_fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n]],
          [sym("peer"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n]],
          [sym("peer_nid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24n]],
          [sym("my_gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32n]],
          [sym("hdr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("body_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]
        ],
        [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [
              sym("=="),
              [sym("call"), "rt_acr_peer_watch_read_hdr", sym("my_fd"), sym("hdr_i"), sym("peer"), sym("my_gen")],
              0n
            ],
            [sym("break")]
          ],
          [
            sym("let*"),
            [
              [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("hdr_i")]],
              [sym("tag"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), 0n]]],
              [sym("rpid"), sym("i64"), [sym("load"), sym("i64"), sym("hp"), 4n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("tag"), 2147483650n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("call"), "rt_acr_node_read_exact_dl", sym("my_fd"), sym("body_i"), 32n, 5000000000n],
                    0n
                  ],
                  [sym("break")]
                ],
                [
                  sym("let*"),
                  [
                    [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("body_i")]],
                    [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 8n]],
                    [sym("reason"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 16n]]
                  ],
                  [
                    sym("call-void"),
                    "rt_acr_rmon_handle_down",
                    sym("peer_nid"),
                    sym("my_gen"),
                    sym("ref"),
                    sym("rpid"),
                    sym("reason")
                  ]
                ]
              ],
              [sym("break")]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], sym("my_fd")],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("my_gen")]
          ],
          [
            sym("let"),
            [[sym("locked"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("=="), sym("locked"), 0n],
              [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [
                      sym("call"),
                      "rt_acr_node_lock_peer",
                      sym("peer"),
                      [sym("if"), [sym("<"), sym("now"), 0n], 1n, [sym("+"), sym("now"), 1000000000n]]
                    ],
                    0n
                  ],
                  [sym("set!"), sym("locked"), 1n],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], sym("my_fd")],
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("my_gen")]
                    ],
                    [sym("break")]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("locked"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], sym("my_fd")],
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("my_gen")]
                  ],
                  [
                    sym("progn"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, -1n],
                    [sym("call-void"), "rt_acr_reactor_del_fd", sym("my_fd"), 0n]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]]
              ]
            ]
          ]
        ],
        [sym("sys-void"), sym("close"), sym("my_fd")],
        [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("peer_nid"), sym("my_gen")],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n]],
            [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n]],
            [sym("tid"), sym("i64"), [sym("sys"), sym("gettid")]]
          ],
          [
            sym("impl"),
            [
              sym("apple"),
              [
                sym("if"),
                [sym(">"), sym("tid"), 0n],
                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
              ]
            ],
            [
              sym("android"),
              [
                sym("if"),
                [sym(">"), sym("tid"), 0n],
                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
              ]
            ],
            [
              sym("portable"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("tid"), 0n]],
                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_read_hdr",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("off"), sym("i64"), 0n], [sym("rc"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("off"), 12n],
          [
            sym("set!"),
            sym("rc"),
            [
              sym("sys"),
              sym("read"),
              sym("fd"),
              [sym("+"), sym("buf"), sym("off")],
              [sym("-"), 12n, sym("off")]
            ]
          ],
          [
            sym("if"),
            [sym(">"), sym("rc"), 0n],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("rc"), -4n],
                [sym("or"), [sym("!="), sym("rc"), -11n], [sym("!="), sym("off"), 0n]]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_conn_loop",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("impl"), [sym("acr-lib"), [sym("call-void"), "rt_acr_lib_thr_forget"]]],
      [
        sym("let"),
        [
          [sym("hs_ok"), sym("i64"), 0n],
          [sym("tok"), sym("i64"), 0n],
          [sym("claimed"), sym("i64"), 0n],
          [sym("conn"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [
            sym("u<"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_tcp_conn_cnt"]], 0n],
            128n
          ],
          [sym("set!"), sym("hs_ok"), [sym("call"), "rt_w2p_nsec_server_hs", sym("fd")]]
        ],
        [
          sym("if"),
          [sym("!="), sym("hs_ok"), 1n],
          [sym("call"), "rt_w2p_hs_rel", sym("fd")],
          [
            sym("progn"),
            [sym("set!"), sym("conn"), [sym("call"), "rt_acr_conn_alloc"]],
            [
              sym("if"),
              [sym("!="), sym("conn"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("conn")], 8n, sym("fd")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24n, -1n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32n, 0n],
                [sym("set!"), sym("tok"), [sym("call"), "rt_w2p_cpend_claim"]],
                [sym("set!"), sym("claimed"), 1n],
                [
                  sym("let"),
                  [
                    [sym("hdr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                    [sym("body_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
                    [sym("bgt_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]]
                  ],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_acr_node_read_hdr", sym("fd"), sym("hdr_i")], 0n],
                      [sym("break")]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("hdr_i")]],
                        [sym("plen"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), 0n]]],
                        [sym("dst_pid"), sym("i64"), [sym("load"), sym("i64"), sym("hp"), 4n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("plen"), 2147483649n],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [
                              sym("=="),
                              [sym("call"), "rt_acr_node_read_exact_dl", sym("fd"), sym("body_i"), 32n, 5000000000n],
                              0n
                            ],
                            [sym("break")]
                          ],
                          [
                            sym("let*"),
                            [
                              [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("body_i")]],
                              [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0n]],
                              [sym("wl"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 8n]],
                              [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 16n]],
                              [sym("dst_node"), sym("i64"), [sym("shr"), sym("dst_pid"), 32n]],
                              [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295n]],
                              [
                                sym("my_node"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                              ],
                              [sym("cpn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24n]]
                            ],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("<"), sym("wn"), 0n],
                                [sym("u>"), sym("wn"), 4294967295n],
                                [sym("<="), sym("wl"), 0n],
                                [sym("<="), sym("ref"), 0n]
                              ],
                              [sym("break")]
                            ],
                            [
                              sym("if"),
                              [sym("<"), sym("cpn"), 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24n, sym("wn")],
                              [sym("if"), [sym("!="), sym("cpn"), sym("wn")], [sym("break")]]
                            ],
                            [
                              sym("let"),
                              [
                                [
                                  sym("st"),
                                  sym("i64"),
                                  [
                                    sym("if"),
                                    [sym("=="), sym("dst_node"), sym("my_node")],
                                    [
                                      sym("call"),
                                      "rt_acr_rwatch_attach",
                                      sym("dst_local"),
                                      sym("dst_pid"),
                                      sym("wn"),
                                      sym("wl"),
                                      sym("ref"),
                                      sym("conn")
                                    ],
                                    0n
                                  ]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("st"), 0n],
                                [
                                  sym("progn"),
                                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16n, 1n],
                                  [
                                    sym("call-void"),
                                    "rt_acr_node_send_down_async",
                                    sym("conn"),
                                    sym("dst_pid"),
                                    sym("wl"),
                                    sym("ref"),
                                    2n
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("<"), sym("st"), 0n],
                                  [
                                    sym("progn"),
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16n, 1n],
                                    [
                                      sym("call-void"),
                                      "rt_acr_node_send_down_async",
                                      sym("conn"),
                                      sym("dst_pid"),
                                      sym("wl"),
                                      sym("ref"),
                                      3n
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [sym("continue")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("plen"), 2147483651n],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [
                              sym("=="),
                              [sym("call"), "rt_acr_node_read_exact_dl", sym("fd"), sym("body_i"), 32n, 5000000000n],
                              0n
                            ],
                            [sym("break")]
                          ],
                          [
                            sym("let*"),
                            [
                              [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("body_i")]],
                              [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0n]],
                              [sym("wl"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 8n]],
                              [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 16n]],
                              [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295n]],
                              [sym("cpn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24n]]
                            ],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("<"), sym("wn"), 0n],
                                [sym("u>"), sym("wn"), 4294967295n],
                                [sym("<="), sym("wl"), 0n],
                                [sym("<="), sym("ref"), 0n]
                              ],
                              [sym("break")]
                            ],
                            [
                              sym("if"),
                              [sym(">="), sym("cpn"), 0n],
                              [
                                sym("if"),
                                [sym("!="), sym("cpn"), sym("wn")],
                                [sym("break")],
                                [
                                  sym("call-void"),
                                  "rt_acr_rwatch_remove",
                                  sym("conn"),
                                  sym("dst_local"),
                                  sym("wn"),
                                  sym("wl"),
                                  sym("ref")
                                ]
                              ]
                            ]
                          ],
                          [sym("continue")]
                        ]
                      ],
                      [sym("if"), [sym("u>"), sym("plen"), 16777216n], [sym("break")]],
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_w2p_tcl_reserve", sym("fd"), sym("tok"), sym("plen")], 0n],
                        [sym("break")]
                      ],
                      [
                        sym("let"),
                        [[sym("msg"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", sym("plen")]]],
                        [
                          sym("if"),
                          [sym("=="), sym("msg"), 0n],
                          [
                            sym("let*"),
                            [
                              [sym("raw_ab"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119n], -4096n]],
                              [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
                              [
                                sym("ab"),
                                sym("i64"),
                                [sym("if"), [sym("<="), sym("raw_ab"), sym("nsz")], sym("nsz"), sym("raw_ab")]
                              ],
                              [sym("cidx"), sym("i64"), [sym("and"), sym("tok"), 255n]],
                              [sym("cgen0"), sym("i64"), [sym("shr"), sym("tok"), 8n]]
                            ],
                            [
                              sym("xadd"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                              0n,
                              [sym("-"), 0n, sym("ab")]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("cidx"), 0n],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("csp"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("cidx"), 3n]]]
                                  ]
                                ],
                                [
                                  sym("while"),
                                  [sym("=="), 1n, 1n],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("csp"), 0n]],
                                      [sym("cg"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n]],
                                      [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775n]]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("or"), [sym("!="), sym("cg"), sym("cgen0")], [sym("u<"), sym("cnt"), sym("ab")]],
                                      [sym("break")]
                                    ],
                                    [
                                      sym("let-mv"),
                                      [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                      [sym("cas"), sym("i64"), sym("csp"), 0n, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                                      [sym("if"), sym("ok"), [sym("break")]]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [sym("break")]
                          ]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("msg")],
                          16n,
                          [
                            sym("or"),
                            [sym("shl"), 1n, 62n],
                            [sym("shl"), 1n, 61n],
                            [sym("shl"), sym("tok"), 32n],
                            sym("plen")
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym(">"), sym("plen"), 0n],
                            [
                              sym("=="),
                              [sym("call"), "rt_w2p_read_exact", sym("fd"), [sym("+"), sym("msg"), 24n], sym("plen")],
                              0n
                            ]
                          ],
                          [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 0n, 1024n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 8n, 262144n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 16n, 65536n],
                        [
                          sym("let"),
                          [
                            [
                              sym("vend"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_w2p_validate_wire",
                                [sym("+"), sym("msg"), 24n],
                                [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")],
                                0n,
                                sym("bgt_i")
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("vend"), [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")]],
                            [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [sym("dst_node"), sym("i64"), [sym("shr"), sym("dst_pid"), 32n]],
                            [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295n]],
                            [
                              sym("my_node"),
                              sym("i64"),
                              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("dst_node"), sym("my_node")],
                            [
                              sym("let"),
                              [[sym("act"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                              [
                                sym("if"),
                                [sym("!="), sym("act"), 0n],
                                [
                                  sym("let"),
                                  [
                                    [sym("dres"), sym("i64"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("msg"), 0n]],
                                    [sym("tries"), sym("i64"), 0n],
                                    [sym("bts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bts_i")], 0n, 0n],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bts_i")], 8n, 1000000n],
                                  [
                                    sym("while"),
                                    [sym("and"), [sym("=="), sym("dres"), -1n], [sym("<"), sym("tries"), 2000n]],
                                    [sym("sys-void"), sym("nanosleep"), sym("bts_i"), 0n],
                                    [sym("set!"), sym("dres"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("msg"), 0n]],
                                    [sym("set!"), sym("tries"), [sym("+"), sym("tries"), 1n]]
                                  ],
                                  [sym("call-void"), "rt_acr_desc_release", sym("act")],
                                  [
                                    sym("if"),
                                    [sym("<="), sym("dres"), 0n],
                                    [
                                      sym("progn"),
                                      [sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                                      [sym("if"), [sym("=="), sym("dres"), -1n], [sym("break")]]
                                    ]
                                  ]
                                ],
                                [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
                              ]
                            ],
                            [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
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
          sym("if"),
          [sym("and"), [sym("!="), sym("claimed"), 0n], [sym("!="), [sym("and"), sym("tok"), 255n], 0n]],
          [
            sym("let*"),
            [
              [sym("idx"), sym("i64"), [sym("and"), sym("tok"), 255n]],
              [
                sym("sp"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3n]]]
              ]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [
                    sym("cas"),
                    sym("i64"),
                    sym("sp"),
                    0n,
                    sym("cur"),
                    [sym("and"), sym("cur"), [sym("xor"), -1n, [sym("shl"), 1n, 62n]]]
                  ],
                  [sym("if"), sym("ok"), [sym("break")]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("hs_ok"), 1n],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_tcp_conn_cnt"]], 0n, -1n]
        ],
        [
          sym("if"),
          [sym("!="), sym("conn"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_rwatch_purge_conn", sym("conn")],
            [sym("call-void"), "rt_acr_conn_close", sym("conn")],
            [sym("call-void"), "rt_acr_conn_release", sym("conn")]
          ],
          [sym("sys-void"), sym("close"), sym("fd")]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n]],
            [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n]],
            [sym("tid"), sym("i64"), [sym("sys"), sym("gettid")]]
          ],
          [
            sym("impl"),
            [
              sym("apple"),
              [
                sym("if"),
                [sym(">"), sym("tid"), 0n],
                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
              ]
            ],
            [
              sym("android"),
              [
                sym("if"),
                [sym(">"), sym("tid"), 0n],
                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
              ]
            ],
            [
              sym("portable"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("tid"), 0n]],
                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_node_accept_loop",
      [[sym("lfd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("impl"), [sym("acr-lib"), [sym("call-void"), "rt_acr_lib_thr_forget"]]],
      [
        sym("let"),
        [
          [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4n]]],
          [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8n, 50000000n],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("call-void"), "rt_w2p_reap_dead_threads"],
          [
            sym("let"),
            [[sym("cfd"), sym("i64"), [sym("sys"), sym("accept4"), sym("lfd"), 0n, 0n, 524288n]]],
            [sym("if"), [sym("=="), sym("cfd"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("<"), sym("cfd"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), sym("cfd"), -9n],
                    [sym("=="), sym("cfd"), -22n],
                    [sym("=="), sym("cfd"), -88n]
                  ],
                  [sym("break")]
                ],
                [sym("sys-void"), sym("nanosleep"), sym("ts_i"), 0n],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_w2p_hs_reg", sym("cfd")], 0n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("cfd")], [sym("continue")]]
            ],
            [sym("sys-void"), sym("setsockopt"), sym("cfd"), 6n, 1n, sym("one_i"), 4n],
            [
              sym("impl"),
              [
                sym("apple"),
                [
                  sym("let"),
                  [
                    [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                    [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tc"), 0n],
                    [
                      sym("progn"),
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")],
                      [sym("continue")]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 0n],
                  [
                    sym("if"),
                    [
                      sym("<"),
                      [
                        sym("call"),
                        "rt_pal_thread_spawn_tc",
                        [sym("sym-addr"), "rt_acr_node_conn_loop"],
                        sym("cfd"),
                        sym("tc"),
                        sym("tid_out")
                      ],
                      0n
                    ],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")]
                    ]
                  ]
                ]
              ],
              [
                sym("android"),
                [
                  sym("let"),
                  [
                    [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                    [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tc"), 0n],
                    [
                      sym("progn"),
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")],
                      [sym("continue")]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 0n],
                  [
                    sym("if"),
                    [
                      sym("<"),
                      [
                        sym("call"),
                        "rt_pal_thread_spawn_tc",
                        [sym("sym-addr"), "rt_acr_node_conn_loop"],
                        sym("cfd"),
                        sym("tc"),
                        sym("tid_out")
                      ],
                      0n
                    ],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")]
                    ]
                  ]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("let"),
                  [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2097152n, 3n, 34n, -1n, 0n]]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                    [
                      sym("progn"),
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")],
                      [sym("continue")]
                    ]
                  ],
                  [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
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
                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                        [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                        [sym("sys-void"), sym("close"), sym("cfd")],
                        [sym("continue")]
                      ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, sym("stk")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 2097152n],
                    [
                      sym("let"),
                      [
                        [
                          sym("tid"),
                          sym("i64"),
                          [
                            sym("call"),
                            "rt_clone_thread",
                            [sym("sym-addr"), "rt_acr_node_conn_loop"],
                            sym("cfd"),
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
                          [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                          [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                          [sym("sys-void"), sym("close"), sym("cfd")]
                        ]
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
      "rt_acr_node_listen",
      [[sym("node_id"), sym("val")], [sym("port"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wp"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3n]],
            [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("ni"), 0n], [sym("=="), sym("ni"), 4294967295n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_id0"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("ni"), 0n],
              [sym("u>"), sym("ni"), 4294967295n],
              [sym("<"), sym("pi"), 0n],
              [sym(">"), sym("pi"), 65535n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let-mv"),
            [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
            [sym("call"), "rt_w2p_cookie_get"],
            [
              sym("if"),
              [sym("=="), sym("ck_p"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_cookie"]],
                [sym("ret"), [null]]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("baddr"), sym("i64"), [sym("call"), "rt_w2p_bind_addr"]],
              [sym("claim_a"), sym("i64"), [sym("sym-addr"), "acr_node_listen_claimed"]],
              [sym("wts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
              [sym("spins"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"],
            [sym("call-void"), "rt_acr_ensure_sched"],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wts_i")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wts_i")], 8n, 100000n],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let-mv"),
                [[sym("old_c"), sym("i64")], [sym("claimed_ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0n, 0n, 1n],
                [sym("if"), sym("claimed_ok"), [sym("break")]],
                [
                  sym("if"),
                  [sym("=="), sym("old_c"), 2n],
                  [
                    sym("let"),
                    [
                      [
                        sym("cur_nid"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                      ],
                      [
                        sym("cur_port"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("ni"), sym("cur_nid")],
                        [sym("or"), [sym("=="), sym("pi"), 0n], [sym("=="), sym("pi"), sym("cur_port")]]
                      ],
                      [sym("ret"), [sym("true")]],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_relisten"]],
                        [sym("ret"), [null]]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("spins"), [sym("+"), sym("spins"), 1n]],
                [
                  sym("if"),
                  [sym(">"), sym("spins"), 100000n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_relisten"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("sys-void"), sym("nanosleep"), sym("wts_i"), 0n]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("cur_nid"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                ],
                [
                  sym("cur_lfd"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("and"), [sym("!="), sym("cur_nid"), 0n], [sym("!="), sym("cur_nid"), sym("ni")]],
                  [sym(">="), sym("cur_lfd"), 0n]
                ],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0n, 0n],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_relisten"]],
                  [sym("ret"), [null]]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 524289n, 0n]]],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0n, 0n],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("one"), sym("ptr"), [sym("alloca"), 4n]],
                  [sym("sa"), sym("ptr"), [sym("alloca"), 16n]],
                  [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                  [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                  [sym("bport"), sym("i64"), sym("pi")]
                ],
                [sym("store"), sym("i32"), sym("one"), 0n, [sym("trunc"), sym("i32"), 1n]],
                [sym("sys-void"), sym("setsockopt"), sym("fd"), 1n, 2n, [sym("ptr->i64"), sym("one")], 4n],
                [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0n], 16n],
                [sym("store"), sym("i16"), sym("sa"), 0n, [sym("trunc"), sym("i16"), 2n]],
                [sym("store"), sym("i8"), sym("sa"), 2n, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8n]]],
                [sym("store"), sym("i8"), sym("sa"), 3n, [sym("trunc"), sym("i8"), sym("pi")]],
                [sym("store"), sym("i32"), sym("sa"), 4n, [sym("trunc"), sym("i32"), sym("baddr")]],
                [
                  sym("if"),
                  [sym("<"), [sym("sys"), sym("bind"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16n], 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0n, 0n],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_bind_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("sys"), sym("listen"), sym("fd"), 64n], 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0n, 0n],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_bind_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], [sym("trunc"), sym("i8"), 0n], 16n],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0n, [sym("trunc"), sym("i32"), 16n]],
                [
                  sym("if"),
                  [sym(">="), [sym("call"), "rt_acr_sys_getsockname", sym("fd"), sym("sa_out_i"), sym("alen_i")], 0n],
                  [
                    sym("set!"),
                    sym("bport"),
                    [
                      sym("or"),
                      [
                        sym("shl"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2n]],
                        8n
                      ],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3n]]
                    ]
                  ]
                ],
                [
                  sym("impl"),
                  [
                    sym("apple"),
                    [
                      sym("let"),
                      [
                        [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                        [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("tc"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                            0n,
                            0n
                          ],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, sym("ni")],
                      [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
                        0n,
                        sym("bport")
                      ],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, sym("fd")],
                      [
                        sym("if"),
                        [
                          sym("<"),
                          [
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            [sym("sym-addr"), "rt_acr_node_accept_loop"],
                            sym("fd"),
                            sym("tc"),
                            sym("tid_out")
                          ],
                          0n
                        ],
                        [
                          sym("progn"),
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0n, 0n],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, 0n],
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                            0n,
                            0n
                          ],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ]
                    ],
                    [
                      sym("store-rel"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                      0n,
                      2n
                    ],
                    [sym("ret"), [sym("true")]]
                  ],
                  [
                    sym("android"),
                    [
                      sym("let"),
                      [
                        [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                        [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("tc"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                            0n,
                            0n
                          ],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, sym("ni")],
                      [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
                        0n,
                        sym("bport")
                      ],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, sym("fd")],
                      [
                        sym("if"),
                        [
                          sym("<"),
                          [
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            [sym("sym-addr"), "rt_acr_node_accept_loop"],
                            sym("fd"),
                            sym("tc"),
                            sym("tid_out")
                          ],
                          0n
                        ],
                        [
                          sym("progn"),
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0n, 0n],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, 0n],
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                            0n,
                            0n
                          ],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ]
                    ],
                    [
                      sym("store-rel"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                      0n,
                      2n
                    ],
                    [sym("ret"), [sym("true")]]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("let"),
                      [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2097152n, 3n, 34n, -1n, 0n]]],
                      [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                            0n,
                            0n
                          ],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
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
                            [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [
                              sym("store-rel"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                              0n,
                              0n
                            ],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, sym("ni")],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
                          0n,
                          sym("bport")
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, sym("fd")],
                        [
                          sym("let"),
                          [
                            [
                              sym("tid"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_clone_thread",
                                [sym("sym-addr"), "rt_acr_node_accept_loop"],
                                sym("fd"),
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
                              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0n, 0n],
                              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, 0n],
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                              [sym("sys-void"), sym("close"), sym("fd")],
                              [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                0n,
                                0n
                              ],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("store-rel"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                      0n,
                      2n
                    ],
                    [sym("ret"), [sym("true")]]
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
      "rt_acr_node_connect",
      [[sym("node_id"), sym("val")], [sym("host"), sym("val")], [sym("port"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("host")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wp"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3n]],
            [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("ni"), 0n], [sym("=="), sym("ni"), 4294967295n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_id0"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("ni"), 0n],
              [sym("u>"), sym("ni"), 4294967295n],
              [sym("<"), sym("pi"), 1n],
              [sym(">"), sym("pi"), 65535n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let-mv"),
            [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
            [sym("call"), "rt_w2p_cookie_get"],
            [
              sym("if"),
              [sym("=="), sym("ck_p"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_cookie"]],
                [sym("ret"), [null]]
              ]
            ]
          ],
          [sym("call-void"), "rt_w2p_enter_multicore"],
          [sym("call-void"), "rt_acr_ensure_sched"],
          [sym("call-void"), "rt_acr_reactor_ensure"],
          [
            sym("let*"),
            [
              [sym("ho"), sym("i64"), [sym("-"), [sym("val->i64"), sym("host")], 2n]],
              [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8n]],
              [sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16n], sym("hlen")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("ip"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_host"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 526337n, 0n]]],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("hrc"), sym("i64"), [sym("call"), "rt_acr_node_dial", sym("fd"), sym("ip"), sym("pi")]]],
                [
                  sym("if"),
                  [sym("!="), sym("hrc"), 1n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [
                      sym("let"),
                      [[sym("emsg"), sym("val"), [sym("data"), "acr_d_node_msg_auth"]]],
                      [
                        sym("if"),
                        [sym("=="), sym("hrc"), 2n],
                        [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_cap"]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("hrc"), 3n],
                        [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_to"]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("hrc"), 4n],
                        [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_sh"]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("hrc"), 5n],
                        [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_rst"]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("hrc"), 6n],
                        [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_conn"]]
                      ],
                      [sym("call-void"), "rt_fatal_str", sym("emsg")]
                    ],
                    [sym("ret"), [null]]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("peer"), sym("i64"), [sym("call"), "rt_acr_node_peer_get", sym("ni")]]],
                [
                  sym("if"),
                  [sym("=="), sym("peer"), 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_gc_oom"],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("call-void"), "rt_w2p_reap_dead_threads"],
                [
                  sym("impl"),
                  [
                    sym("apple"),
                    [
                      sym("let"),
                      [[sym("ctx"), sym("i64"), [sym("call"), "rt_acr_conn_alloc"]]],
                      [
                        sym("if"),
                        [sym("=="), sym("ctx"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                          [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("tc"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 0n],
                        [
                          sym("let"),
                          [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("<"), sym("now"), 0n],
                              [
                                sym("!="),
                                [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now"), 10000000000n]],
                                0n
                              ]
                            ],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("close"), sym("fd")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ],
                        [
                          sym("let*"),
                          [
                            [sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n]],
                            [sym("old_gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n]],
                            [sym("new_gen"), sym("i64"), [sym("+"), sym("old_gen"), 1n]]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n, sym("fd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n, sym("peer")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24n, sym("ni")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32n, sym("new_gen")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n, sym("new_gen")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, sym("fd")],
                          [
                            sym("if"),
                            [sym(">="), sym("old_fd"), 0n],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd"), 0n],
                              [sym("sys-void"), sym("shutdown"), sym("old_fd"), 2n]
                            ]
                          ],
                          [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]],
                          [
                            sym("if"),
                            [sym(">="), sym("old_fd"), 0n],
                            [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("old_gen")]
                          ],
                          [
                            sym("if"),
                            [
                              sym("<"),
                              [
                                sym("call"),
                                "rt_pal_thread_spawn_tc",
                                [sym("sym-addr"), "rt_acr_peer_watch_loop"],
                                sym("ctx"),
                                sym("tc"),
                                sym("tid_out")
                              ],
                              0n
                            ],
                            [
                              sym("progn"),
                              [
                                sym("let"),
                                [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym(">="), sym("now2"), 0n],
                                    [
                                      sym("=="),
                                      [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now2"), 2000000000n]],
                                      0n
                                    ]
                                  ],
                                  [
                                    sym("progn"),
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], sym("fd")],
                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("new_gen")]
                                      ],
                                      [
                                        sym("progn"),
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, -1n],
                                        [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd"), 0n]
                                      ]
                                    ],
                                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]]
                                  ]
                                ]
                              ],
                              [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("close"), sym("fd")],
                              [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ],
                        [sym("ret"), [sym("true")]]
                      ]
                    ]
                  ],
                  [
                    sym("android"),
                    [
                      sym("let"),
                      [[sym("ctx"), sym("i64"), [sym("call"), "rt_acr_conn_alloc"]]],
                      [
                        sym("if"),
                        [sym("=="), sym("ctx"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
                          [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("tc"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 0n],
                        [
                          sym("let"),
                          [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("<"), sym("now"), 0n],
                              [
                                sym("!="),
                                [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now"), 10000000000n]],
                                0n
                              ]
                            ],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("close"), sym("fd")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ],
                        [
                          sym("let*"),
                          [
                            [sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n]],
                            [sym("old_gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n]],
                            [sym("new_gen"), sym("i64"), [sym("+"), sym("old_gen"), 1n]]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n, sym("fd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n, sym("peer")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24n, sym("ni")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32n, sym("new_gen")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n, sym("new_gen")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, sym("fd")],
                          [
                            sym("if"),
                            [sym(">="), sym("old_fd"), 0n],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd"), 0n],
                              [sym("sys-void"), sym("shutdown"), sym("old_fd"), 2n]
                            ]
                          ],
                          [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]],
                          [
                            sym("if"),
                            [sym(">="), sym("old_fd"), 0n],
                            [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("old_gen")]
                          ],
                          [
                            sym("if"),
                            [
                              sym("<"),
                              [
                                sym("call"),
                                "rt_pal_thread_spawn_tc",
                                [sym("sym-addr"), "rt_acr_peer_watch_loop"],
                                sym("ctx"),
                                sym("tc"),
                                sym("tid_out")
                              ],
                              0n
                            ],
                            [
                              sym("progn"),
                              [
                                sym("let"),
                                [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym(">="), sym("now2"), 0n],
                                    [
                                      sym("=="),
                                      [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now2"), 2000000000n]],
                                      0n
                                    ]
                                  ],
                                  [
                                    sym("progn"),
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], sym("fd")],
                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("new_gen")]
                                      ],
                                      [
                                        sym("progn"),
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, -1n],
                                        [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd"), 0n]
                                      ]
                                    ],
                                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]]
                                  ]
                                ]
                              ],
                              [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("close"), sym("fd")],
                              [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ],
                        [sym("ret"), [sym("true")]]
                      ]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("let"),
                      [
                        [sym("ctx"), sym("i64"), [sym("call"), "rt_acr_conn_alloc"]],
                        [sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 524288n, 3n, 34n, -1n, 0n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("=="), sym("ctx"), 0n],
                          [sym("<="), sym("stk"), 0n],
                          [sym("u>"), sym("stk"), -4096n]
                        ],
                        [
                          sym("progn"),
                          [sym("if"), [sym("!="), sym("ctx"), 0n], [sym("call-void"), "rt_acr_conn_release", sym("ctx")]],
                          [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("stk"), 0n], [sym("u<="), sym("stk"), -4096n]],
                            [sym("sys-void"), sym("munmap"), sym("stk"), 524288n]
                          ],
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("tc"),
                            sym("i64"),
                            [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 65536n], 0n, 0n, 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("tc"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                            [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, sym("stk")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 524288n],
                        [
                          sym("let"),
                          [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("<"), sym("now"), 0n],
                              [
                                sym("!="),
                                [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now"), 10000000000n]],
                                0n
                              ]
                            ],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                              [sym("sys-void"), sym("close"), sym("fd")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ],
                        [
                          sym("let*"),
                          [
                            [sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n]],
                            [sym("old_gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n]],
                            [sym("new_gen"), sym("i64"), [sym("+"), sym("old_gen"), 1n]]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n, sym("fd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n, sym("peer")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24n, sym("ni")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32n, sym("new_gen")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n, sym("new_gen")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, sym("fd")],
                          [
                            sym("if"),
                            [sym(">="), sym("old_fd"), 0n],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd"), 0n],
                              [sym("sys-void"), sym("shutdown"), sym("old_fd"), 2n]
                            ]
                          ],
                          [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]],
                          [
                            sym("if"),
                            [sym(">="), sym("old_fd"), 0n],
                            [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("old_gen")]
                          ],
                          [
                            sym("let"),
                            [
                              [
                                sym("tid"),
                                sym("i64"),
                                [
                                  sym("call"),
                                  "rt_clone_thread",
                                  [sym("sym-addr"), "rt_acr_peer_watch_loop"],
                                  sym("ctx"),
                                  [sym("+"), sym("stk"), 524272n],
                                  sym("tc")
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("<"), sym("tid"), 0n],
                              [
                                sym("progn"),
                                [
                                  sym("let"),
                                  [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym(">="), sym("now2"), 0n],
                                      [
                                        sym("=="),
                                        [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now2"), 2000000000n]],
                                        0n
                                      ]
                                    ],
                                    [
                                      sym("progn"),
                                      [
                                        sym("if"),
                                        [
                                          sym("and"),
                                          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n], sym("fd")],
                                          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32n], sym("new_gen")]
                                        ],
                                        [
                                          sym("progn"),
                                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, -1n],
                                          [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd"), 0n]
                                        ]
                                      ],
                                      [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]]
                                    ]
                                  ]
                                ],
                                [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                                [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                                [sym("sys-void"), sym("close"), sym("fd")],
                                [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                [sym("ret"), [null]]
                              ]
                            ]
                          ]
                        ],
                        [sym("ret"), [sym("true")]]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Return Alien-S v2 routines that replace the Linux epoll/eventfd/socket ASM stubs on Apple targets. */
// local
function xaAcrReactorAppleRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_kqueue_pack_ev",
      [
        [sym("kev_ptr"), sym("i64")],
        [sym("ident"), sym("i64")],
        [sym("filter"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("fflags"), sym("i64")],
        [sym("udata"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("kp"), sym("ptr"), [sym("i64->ptr"), sym("kev_ptr")]]],
        [sym("store"), sym("i64"), sym("kp"), 0n, sym("ident")],
        [sym("store"), sym("i16"), sym("kp"), 8n, [sym("trunc"), sym("i16"), sym("filter")]],
        [sym("store"), sym("i16"), sym("kp"), 10n, [sym("trunc"), sym("i16"), sym("flags")]],
        [sym("store"), sym("i32"), sym("kp"), 12n, [sym("trunc"), sym("i32"), sym("fflags")]],
        [sym("store"), sym("i64"), sym("kp"), 16n, 0n],
        [sym("store"), sym("i64"), sym("kp"), 24n, sym("udata")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_kqueue_apply",
      [[sym("kq"), sym("i64")], [sym("kevs"), sym("i64")], [sym("nch"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("rc"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 0n],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("set!"),
            sym("rc"),
            [
              sym("sext"),
              sym("i64"),
              [
                sym("trunc"),
                sym("i32"),
                [
                  sym("call-ext-raw"),
                  "kevent",
                  0n,
                  sym("kq"),
                  sym("kevs"),
                  sym("nch"),
                  sym("kevs"),
                  sym("nch"),
                  sym("ts")
                ]
              ]
            ]
          ],
          [sym("if"), [sym(">="), sym("rc"), 0n], [sym("break")]],
          [
            sym("let"),
            [[sym("e"), sym("i64"), [sym("call"), "rt_pal_neg_errno"]]],
            [sym("if"), [sym("!="), sym("e"), -4n], [sym("ret"), sym("e")]]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("rc")],
          [
            sym("let*"),
            [
              [sym("kp"), sym("i64"), [sym("+"), sym("kevs"), [sym("shl"), sym("i"), 5n]]],
              [
                sym("kfl"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("kp")], 10n]],
                  65535n
                ]
              ],
              [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("kp")], 16n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("and"), sym("kfl"), 16384n], 0n],
                [sym("and"), [sym("!="), sym("err"), 0n], [sym("!="), sym("err"), 2n]]
              ],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("err")]]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_arm_fd",
      [
        [sym("kq"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("mask"), sym("i64")],
        [sym("udata"), sym("i64")],
        [sym("persist"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("kevs"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
          [sym("rfl"), sym("i64"), 66n],
          [sym("wfl"), sym("i64"), 66n]
        ],
        [
          sym("if"),
          [sym("!="), sym("persist"), 0n],
          [sym("progn"), [sym("set!"), sym("rfl"), 97n], [sym("set!"), sym("wfl"), 97n]],
          [
            sym("progn"),
            [sym("if"), [sym("!="), [sym("and"), sym("mask"), 1n], 0n], [sym("set!"), sym("rfl"), 81n]],
            [sym("if"), [sym("!="), [sym("and"), sym("mask"), 4n], 0n], [sym("set!"), sym("wfl"), 81n]]
          ]
        ],
        [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kevs"), sym("fd"), -1n, 66n, 0n, 0n],
        [
          sym("call-void"),
          "rt_acr_kqueue_pack_ev",
          [sym("+"), sym("kevs"), 32n],
          sym("fd"),
          -2n,
          66n,
          0n,
          0n
        ],
        [
          sym("call-void"),
          "rt_acr_kqueue_pack_ev",
          [sym("+"), sym("kevs"), 64n],
          sym("fd"),
          -1n,
          sym("rfl"),
          0n,
          sym("udata")
        ],
        [
          sym("call-void"),
          "rt_acr_kqueue_pack_ev",
          [sym("+"), sym("kevs"), 96n],
          sym("fd"),
          -2n,
          sym("wfl"),
          0n,
          sym("udata")
        ],
        [sym("ret"), [sym("call"), "rt_acr_kqueue_apply", sym("kq"), sym("kevs"), 4n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_kqueue_del_fd",
      [[sym("kq"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("kevs"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64n]]]],
        [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kevs"), sym("fd"), -1n, 66n, 0n, 0n],
        [
          sym("call-void"),
          "rt_acr_kqueue_pack_ev",
          [sym("+"), sym("kevs"), 32n],
          sym("fd"),
          -2n,
          66n,
          0n,
          0n
        ],
        [sym("call-void"), "rt_acr_kqueue_apply", sym("kq"), sym("kevs"), 2n],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_kqueue_wake",
      [[sym("kq"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("kev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]],
        [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kev"), 1n, -10n, 0n, 16777216n, 0n],
        [
          sym("while"),
          [
            sym("<"),
            [
              sym("sext"),
              sym("i64"),
              [
                sym("trunc"),
                sym("i32"),
                [sym("call-ext-raw"), "kevent", 0n, sym("kq"), sym("kev"), 1n, 0n, 0n, 0n]
              ]
            ],
            0n
          ],
          [sym("if"), [sym("!="), [sym("call"), "rt_pal_neg_errno"], -4n], [sym("break")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sys_epoll_create1",
      [[sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("kq"), sym("i64"), -1n], [sym("kev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("set!"),
            sym("kq"),
            [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "kqueue", 0n]]]
          ],
          [sym("if"), [sym(">="), sym("kq"), 0n], [sym("break")]],
          [
            sym("let"),
            [[sym("e"), sym("i64"), [sym("call"), "rt_pal_neg_errno"]]],
            [sym("if"), [sym("!="), sym("e"), -4n], [sym("ret"), sym("e")]]
          ]
        ],
        [sym("call-void"), "rt_pal_fcntl_cloexec", sym("kq")],
        [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kev"), 1n, -10n, 33n, 0n, 0n],
        [
          sym("while"),
          [
            sym("<"),
            [
              sym("sext"),
              sym("i64"),
              [
                sym("trunc"),
                sym("i32"),
                [sym("call-ext-raw"), "kevent", 0n, sym("kq"), sym("kev"), 1n, 0n, 0n, 0n]
              ]
            ],
            0n
          ],
          [
            sym("let"),
            [[sym("e"), sym("i64"), [sym("call"), "rt_pal_neg_errno"]]],
            [
              sym("if"),
              [sym("!="), sym("e"), -4n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("kq")], [sym("ret"), sym("e")]]
            ]
          ]
        ],
        [sym("ret"), sym("kq")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sys_epoll_ctl",
      [[sym("kq"), sym("i64")], [sym("op"), sym("i64")], [sym("fd"), sym("i64")], [sym("ev"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("op"), 2n],
        [sym("tailcall"), "rt_acr_kqueue_del_fd", sym("kq"), sym("fd")]
      ],
      [
        sym("let*"),
        [
          [
            sym("em"),
            sym("i64"),
            [
              sym("and"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ev")], 0n]],
              4294967295n
            ]
          ],
          [
            sym("dat"),
            sym("i64"),
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("ev"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 4n, 8n]]],
              0n
            ]
          ]
        ],
        [
          sym("tailcall"),
          "rt_acr_reactor_arm_fd",
          sym("kq"),
          sym("fd"),
          sym("em"),
          sym("dat"),
          [sym("if"), [sym("!="), [sym("and"), sym("em"), 2147483648n], 0n], 1n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sys_epoll_pwait",
      [
        [sym("kq"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("maxev"), sym("i64")],
        [sym("tmo"), sym("i64")],
        [sym("sm"), sym("i64")],
        [sym("ssz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("one"), sym("ptr"), [sym("alloca"), 32n]],
          [sym("ts_i"), sym("i64"), 0n],
          [sym("nk"), sym("i64"), [sym("shr"), sym("maxev"), 1n]],
          [sym("kbuf"), sym("i64"), sym("buf")],
          [sym("stride"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 12n, 16n]],
          [sym("n"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n],
          [sym("o"), sym("i64"), 0n]
        ],
        [sym("if"), [sym("<"), sym("maxev"), 1n], [sym("ret"), -22n]],
        [
          sym("if"),
          [sym(">="), sym("tmo"), 0n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("tmo"), 1000n]],
            [sym("store"), sym("i64"), sym("ts"), 8n, [sym("*"), [sym("srem"), sym("tmo"), 1000n], 1000000n]],
            [sym("set!"), sym("ts_i"), [sym("ptr->i64"), sym("ts")]]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("nk"), 1n],
          [
            sym("progn"),
            [sym("set!"), sym("nk"), 1n],
            [sym("set!"), sym("kbuf"), [sym("ptr->i64"), sym("one")]]
          ]
        ],
        [
          sym("set!"),
          sym("n"),
          [
            sym("sext"),
            sym("i64"),
            [
              sym("trunc"),
              sym("i32"),
              [sym("call-ext-raw"), "kevent", 0n, sym("kq"), 0n, 0n, sym("kbuf"), sym("nk"), sym("ts_i")]
            ]
          ]
        ],
        [sym("if"), [sym("<"), sym("n"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let*"),
            [
              [sym("kp"), sym("i64"), [sym("+"), sym("kbuf"), [sym("shl"), sym("i"), 5n]]],
              [
                sym("filt"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("kp")], 8n]]
              ],
              [
                sym("kfl"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("kp")], 10n]],
                  65535n
                ]
              ],
              [
                sym("kff"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("kp")], 12n]]
              ],
              [sym("ud"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("kp")], 24n]],
              [sym("rev"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("!="), sym("filt"), -10n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), sym("filt"), -1n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("rev"), 1n],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("kfl"), 32768n], 0n],
                      [sym("set!"), sym("rev"), [sym("or"), sym("rev"), 16n]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("filt"), -2n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("rev"), 4n],
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), [sym("and"), sym("kfl"), 32768n], 0n], [sym("!="), sym("kff"), 0n]],
                      [sym("set!"), sym("rev"), [sym("or"), sym("rev"), 8n]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("kfl"), 16384n], 0n],
                  [sym("set!"), sym("rev"), [sym("or"), sym("rev"), 8n]]
                ],
                [
                  sym("call-void"),
                  "rt_acr_reactor_pack_ev",
                  [sym("+"), sym("buf"), [sym("*"), sym("o"), sym("stride")]],
                  sym("rev"),
                  sym("ud")
                ],
                [sym("set!"), sym("o"), [sym("+"), sym("o"), 1n]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("o")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sys_epoll_pwait2",
      [
        [sym("kq"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("maxev"), sym("i64")],
        [sym("ts"), sym("i64")],
        [sym("sm"), sym("i64")],
        [sym("ssz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_acr_sys_getsockname",
      [[sym("fd"), sym("i64")], [sym("sa"), sym("i64")], [sym("alen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_getsockname", sym("fd"), sym("sa"), sym("alen")]
    ],
    [
      sym("routine"),
      "rt_acr_sys_sendmsg",
      [[sym("fd"), sym("i64")], [sym("mh"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_sendmsg", sym("fd"), sym("mh"), sym("flags")]
    ],
    [
      sym("routine"),
      "rt_acr_sys_sendfile",
      [
        [sym("fd"), sym("i64")],
        [sym("ffd"), sym("i64")],
        [sym("offp"), sym("i64")],
        [sym("count"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lenp"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("off"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("offp")], 0n]]
        ],
        [sym("store"), sym("i64"), sym("lenp"), 0n, sym("count")],
        [
          sym("let*"),
          [
            [
              sym("rc"),
              sym("i64"),
              [
                sym("sext"),
                sym("i64"),
                [
                  sym("trunc"),
                  sym("i32"),
                  [
                    sym("call-ext-raw"),
                    "sendfile",
                    0n,
                    sym("ffd"),
                    sym("fd"),
                    sym("off"),
                    [sym("ptr->i64"), sym("lenp")],
                    0n,
                    0n
                  ]
                ]
              ]
            ],
            [sym("sent"), sym("i64"), [sym("load"), sym("i64"), sym("lenp"), 0n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("sent"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("offp")], 0n, [sym("+"), sym("off"), sym("sent")]],
              [sym("ret"), sym("sent")]
            ]
          ],
          [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_sys_splice",
      [
        [sym("fi"), sym("i64")],
        [sym("oi"), sym("i64")],
        [sym("fo"), sym("i64")],
        [sym("oo"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("fl"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_acr_sys_io_uring_setup",
      [[sym("entries"), sym("i64")], [sym("params"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_acr_sys_io_uring_enter",
      [
        [sym("rfd"), sym("i64")],
        [sym("sub"), sym("i64")],
        [sym("minc"), sym("i64")],
        [sym("fl"), sym("i64")],
        [sym("sig"), sym("i64")],
        [sym("ssz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_acr_sys_io_uring_register",
      [
        [sym("rfd"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("nargs"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ]
  ];
}

/** Return the signature allowlist for xa-acr-reactor-apple-routines (Apple manifests only). */
export function xaAcrReactorAppleExpectedSigs(): unknown {
  return [
    ["rt_acr_kqueue_pack_ev", ["i64", "i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_kqueue_apply", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_arm_fd", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_kqueue_del_fd", ["i64", "i64"], ["i64"]],
    ["rt_acr_kqueue_wake", ["i64"], null],
    ["rt_acr_sys_epoll_create1", ["i64"], ["i64"]],
    ["rt_acr_sys_epoll_ctl", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_epoll_pwait", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_epoll_pwait2", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_getsockname", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_sendmsg", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_sendfile", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_splice", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_io_uring_setup", ["i64", "i64"], ["i64"]],
    ["rt_acr_sys_io_uring_enter", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_io_uring_register", ["i64", "i64", "i64", "i64"], ["i64"]]
  ];
}

/** Return the Apple-only reactor forms (kqueue shims) for target descriptor td, or nil for non-Apple targets. */
export function xaAcrReactorAppleFormsFor(td: unknown): unknown {
  if ((pairp(td) && al_truthy(xaTgtAppleP(td)))) {
    return xaAcrReactorAppleRoutines();
  } else {
    return null;
  }
}

/** Return the Apple-only reactor signatures for target descriptor td, or nil for non-Apple targets. */
export function xaAcrReactorAppleSigsFor(td: unknown): unknown {
  if ((pairp(td) && al_truthy(xaTgtAppleP(td)))) {
    return xaAcrReactorAppleExpectedSigs();
  } else {
    return null;
  }
}

/** Return the complete list of trusted Alien-S v2 forms for the ACR epoll reactor module. */
export function xaAcrReactorForms(): unknown {
  return xaAcrReactorConcat([
    xaAcrReactorDataForms(),
    xaAcrReactorUringRoutines(),
    xaAcrReactorCloseRoutines(),
    xaAcrReactorCoreRoutines(),
    xaAcrReactorWaitRoutines(),
    xaAcrReactorUnixRoutines(),
    xaAcrReactorTcpRoutines(),
    xaAcrReactorV6UdpRoutines(),
    xaAcrReactorNodeDataForms(),
    xaAcrReactorNodeRoutines()
  ]);
}

/** Return the exact signature allowlist matching every (routine ...) in xa-acr-reactor-forms. */
export function xaAcrReactorExpectedSigs(): unknown {
  return [
    ["rt_acr_uring_probe_multi", null, ["i64"]],
    ["rt_acr_uring_choose_mode", null, ["i64"]],
    ["rt_acr_uring_probe_mode", ["i64"], ["i64"]],
    ["rt_acr_uring_enable_locked", ["i64"], ["i64"]],
    ["rt_acr_uring_enter", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_clear_queue", ["i64"], null],
    ["rt_acr_uring_enqueue_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_submit_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_drain_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_close_sync", ["i64", "i64", "i64"], null],
    ["rt_acr_uring_await_ack", ["i64", "i64", "i64"], null],
    ["rt_acr_uring_local_p", ["i64"], ["i64"]],
    ["rt_acr_uring_kick", ["i64"], null],
    ["rt_acr_reactor_evfd_drain", ["i64"], null],
    ["rt_acr_uring_put_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_pending", ["i64"], ["i64"]],
    ["rt_acr_uring_flush_locked", ["i64"], ["i64"]],
    ["rt_acr_uring_unwatch_locked", ["i64", "i64"], null],
    ["rt_acr_uring_forget_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_cancel_token_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_watch_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_refresh_locked", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_uring_writer_left_locked", ["i64", "i64"], null],
    ["rt_acr_uring_migrate_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_retire", ["i64"], null],
    ["rt_acr_uring_harvest_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_bridge_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_cq_ready", ["i64"], ["i64"]],
    ["rt_acr_uring_needs_enter", ["i64"], ["i64"]],
    ["rt_acr_uring_wait", ["i64", "i64"], null],
    ["rt_acr_uring_spin", ["i64", "i64"], null],
    ["rt_acr_uring_peer_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_inline_poll", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_cache_edge_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_uring_dispose", ["i64"], null],
    ["rt_acr_uring_open", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_init_shards", ["i64", "i64"], null],
    ["rt_acr_uring_queue_locked", ["i64", "i64"], null],
    ["rt_acr_uring_cancel_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_uring_cancel_slot", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_cancel_done", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_sqe", ["i64", "i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_uring_find_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_uring_token_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_expire_locked", ["i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_reactor_dispatch_locked", ["i64", "i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_uring_stage_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64", "i64"]],
    ["rt_acr_uring_fail", ["i64", "i64"], null],
    ["rt_acr_uring_entry", ["i64"], null],
    ["rt_acr_uring_shards", null, ["i64"]],
    ["rt_acr_uring_test_stat", ["i64"], ["i64"]],
    ["rt_acr_reactor_shard_ptr", ["i64"], ["i64"]],
    ["rt_acr_reactor_default_shard", ["i64"], ["i64"]],
    ["rt_acr_reactor_timeout_ns", ["i64", "i64"], ["i64"]],
    ["rt_acr_reactor_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_publish_wait", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_reactor_fdsh_ptr", ["i64"], ["i64"]],
    ["rt_acr_reactor_lock_home", ["i64"], ["i64"]],
    ["rt_acr_reactor_rehome", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_lock_route", ["i64", "i64"], ["i64"]],
    ["rt_acr_reactor_pack_ev", ["i64", "i64", "i64"], null],
    ["rt_acr_reactor_fdwt_ptr", ["i64"], ["i64"]],
    ["rt_acr_reactor_heap_place", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_reactor_heap_up", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_reactor_heap_down", ["i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_reactor_heap_push", ["i64", "i64"], ["i64"]],
    ["rt_acr_reactor_heap_remove", ["i64", "i64"], null],
    ["rt_acr_reactor_poll_shard_ex", ["i64", "i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_reactor_poll_shard", ["i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_reactor_steal_poll_peers", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_reactor_peer_stalled", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_link_locked", ["i64", "i64"], null],
    ["rt_acr_reactor_unlink_locked", ["i64", "i64"], null],
    ["rt_acr_reactor_fd_iter", ["i64", "i64"], ["i64", "i64"]],
    ["rt_acr_reactor_rearm_or_del_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_reactor_fdst_ptr", ["i64"], ["i64"]],
    ["rt_acr_reactor_fd_et_locked", ["i64"], ["i64"]],
    ["rt_acr_reactor_wake_list", ["i64"], null],
    ["rt_acr_reactor_del_fd", ["i64", "i64"], null],
    ["rt_acr_reactor_cancel_where", ["i64", "i64", "i64"], null],
    ["rt_acr_reactor_cancel_key", ["i64"], null],
    ["rt_acr_reactor_cancel_key_fd", ["i64", "i64"], null],
    ["rt_acr_reactor_cancel_actor", ["i64"], null],
    ["rt_acr_reactor_expire", ["i64", "i64"], ["i64"]],
    ["rt_acr_reactor_dispatch", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_entry", ["i64"], null],
    ["rt_acr_reactor_ensure", null, null],
    ["rt_acr_reactor_wait_fd_key", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_wait_fd_dl", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_wait_op", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_reactor_epoll_link_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_wait_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_wait_fd_tok", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_wait_fd_rel", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_fdep_ptr", ["i64"], ["i64"]],
    ["rt_acr_tcp_fd_publish_stream", ["i64"], ["val"]],
    ["rt_acr_tcp_fd_publish_kind", ["i64", "i64"], ["val"]],
    ["rt_acr_reactor_wait_park", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_reactor_wait_fd", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_epoll_wait_fd", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_ux_lstat", ["i64", "i64"], ["i64"]],
    ["rt_acr_unix_listen", ["val"], ["val"]],
    ["rt_acr_unix_connect", ["val"], ["val"]],
    ["rt_acr_unix_accept", ["val"], ["val"]],
    ["rt_acr_ux_read_line_impl", ["val", "i64", "i64"], ["val"]],
    ["rt_acr_unix_read_line", ["val"], ["val"]],
    ["rt_acr_unix_read_line_bounded", ["val", "val", "val"], ["val"]],
    ["rt_acr_ux_write_impl", ["val", "val", "i64"], ["val"]],
    ["rt_acr_unix_write", ["val", "val"], ["val"]],
    ["rt_acr_unix_write_bounded", ["val", "val", "val"], ["val"]],
    ["rt_acr_unix_close", ["val"], ["val"]],
    ["rt_acr_tcp_fd_lock_ptr", ["i64"], ["i64"]],
    ["rt_acr_tcp_fd_publish", ["i64"], ["val"]],
    ["rt_acr_tcp_fd_slot_locked", ["i64"], ["i64"]],
    ["rt_acr_tcp_fd_live_p", ["i64"], ["i64"]],
    ["rt_acr_tcp_fd_get", ["i64"], ["i64"]],
    ["rt_acr_tcp_fd_take", ["i64"], ["i64"]],
    ["rt_acr_tcp_fd_put", ["i64"], null],
    ["rt_acr_net_wait_dl", ["i64", "i64"], ["i64", "i64"]],
    ["rt_acr_connect_wait", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_monotonic_ns", ["val"], ["val"]],
    ["rt_acr_tcp_listen_publish", ["i64", "i64"], ["val"]],
    ["rt_acr_tcp_listen", ["val"], ["val"]],
    ["rt_acr_tcp_listen_reuseport", ["val"], ["val"]],
    ["rt_acr_tcp_accept", ["val", "val"], ["val"]],
    ["rt_acr_tcp_connect", ["val", "val", "val"], ["val"]],
    ["rt_acr_tcp_read", ["val", "val", "val"], ["val"]],
    ["rt_acr_tcp_write", ["val", "val", "val"], ["val"]],
    ["rt_acr_tcp_sendfile", ["val", "val", "val"], ["val"]],
    ["rt_acr_xfer_live", ["i64", "i64"], ["i64"]],
    ["rt_acr_xfer_deadline", ["i64"], ["i64"]],
    ["rt_acr_tcp_xfer", ["val", "val", "val", "i64"], ["val"]],
    ["rt_acr_tcp_file_open", ["i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_tcp_sendfile_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_tcp_splice_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_uring_probe", null, ["i64"]],
    ["rt_acr_tcp_close", ["val"], ["val"]],
    ["rt_acr_parse_ipv6", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_fmt_ipv4", ["i64"], ["val"]],
    ["rt_acr_fmt_ipv6", ["i64"], ["val"]],
    ["rt_acr_tcp6_listen", ["val"], ["val"]],
    ["rt_acr_tcp6_listen_reuseport", ["val"], ["val"]],
    ["rt_acr_tcp6_connect", ["val", "val", "val"], ["val"]],
    ["rt_acr_udp_bind", ["val", "val"], ["val"]],
    ["rt_acr_udp_send_to", ["val", "val", "val", "val", "val"], ["val"]],
    ["rt_acr_udp_recv_from", ["val", "val", "val"], ["val"]],
    ["rt_acr_udp_close", ["val"], ["val"]],
    ["rt_acr_node_backoff", ["i64"], null],
    ["rt_acr_node_lock_peer", ["i64", "i64"], ["i64"]],
    ["rt_acr_node_wait_dl", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_node_xfer", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_node_client_hs", ["i64"], ["i64"]],
    ["rt_acr_node_dial", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_node_peer_get", ["i64"], ["i64"]],
    ["rt_acr_node_drop_fd_locked", ["i64", "i64"], null],
    ["rt_acr_node_write_frame", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_node_send_remote", ["i64", "i64", "val"], ["val"]],
    ["rt_acr_node_send_mon_req", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_node_read_exact_dl", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_ctrl_write_exact", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_ctrl_alloc", null, ["i64"]],
    ["rt_acr_ctrl_free", ["i64"], null],
    ["rt_acr_ctrl_worker_entry", ["i64"], null],
    ["rt_acr_ctrl_ensure", null, null],
    ["rt_acr_ctrl_submit", ["i64"], ["i64"]],
    ["rt_acr_node_send_down_async", ["i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_node_send_demon_async", ["i64", "i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_peer_watch_read_hdr", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_peer_watch_loop", ["i64"], null],
    ["rt_acr_node_read_hdr", ["i64", "i64"], ["i64"]],
    ["rt_acr_node_conn_loop", ["i64"], null],
    ["rt_acr_node_accept_loop", ["i64"], null],
    ["rt_acr_node_listen", ["val", "val"], ["val"]],
    ["rt_acr_node_connect", ["val", "val", "val"], ["val"]]
  ];
}

/** Extend fn-lbl-map with first-class ACR non-blocking unix-*, and node-* builtin closure mappings. */
export function xaAcrReactorBcloFnLbls(fnLblMap: unknown): unknown {
  const __th_1 = fnLblMap;
  const __th_2 = xaSbPut("__acr_b_unix_listen", ["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1n], __th_1);
  const __th_3 = xaSbPut("__acr_b_unix_connect", ["rt_acr_unix_connect", "rt_acr_clo_unix_connect", 1n], __th_2);
  const __th_4 = xaSbPut("__acr_b_unix_accept", ["rt_acr_unix_accept", "rt_acr_clo_unix_accept", 1n], __th_3);
  const __th_5 = xaSbPut(
    "__acr_b_unix_read_line",
    ["rt_acr_unix_read_line", "rt_acr_clo_unix_read_line", 1n],
    __th_4
  );
  const __th_6 = xaSbPut(
    "__acr_b_unix_read_line_bounded",
    ["rt_acr_unix_read_line_bounded", "rt_acr_clo_unix_read_line_bounded", 3n],
    __th_5
  );
  const __th_7 = xaSbPut("__acr_b_unix_write", ["rt_acr_unix_write", "rt_acr_clo_unix_write", 2n], __th_6);
  const __th_8 = xaSbPut(
    "__acr_b_unix_write_bounded",
    ["rt_acr_unix_write_bounded", "rt_acr_clo_unix_write_bounded", 3n],
    __th_7
  );
  const __th_9 = xaSbPut("__acr_b_unix_close", ["rt_acr_unix_close", "rt_acr_clo_unix_close", 1n], __th_8);
  const __th_10 = xaSbPut("__acr_b_node_listen", ["rt_acr_node_listen", "rt_acr_clo_node_listen", 2n], __th_9);
  return xaSbPut("__acr_b_node_connect", ["rt_acr_node_connect", "rt_acr_clo_node_connect", 3n], __th_10);
}

/**
 * Construct the standalone reactor manifest for a target descriptor or name ("x86-64", "aarch64", a triple).
 * Raw Linux syscall stubs are emitted only for Linux-kernel targets; Apple gets the kqueue shims (zero svc).
 */
export function xaAcrReactorManifestFor(target: unknown): unknown {
  const td = (stringp(target) ? xaTgtLookup(target) : target);
  const _chk = (
    (td === null)
      ? (() => { throw new Error(("acr-reactor: unsupported target: " + al_str(target))); })()
      : true
  );
  const linuxK = xaTgtLinuxKernelP(td);
  const isa = xaTgtIsa(td);
  const asmIr = ((!al_truthy(linuxK)) ? null : (al_equal(isa, "x86-64") ? xaAcrReactorX64AsmIr() : (al_equal(isa, "aarch64") ? xaAcrReactorA64AsmIr() : (() => { throw new Error(("acr-reactor: unsupported arch: " + al_str(target))); })())));
  return xaAcrMkManifest(
    "xa_acr_reactor",
    xaAppendFast(xaAcrReactorForms(), xaAcrReactorAppleFormsFor(td)),
    xaAppendFast(xaAcrReactorExpectedSigs(), xaAcrReactorAppleSigsFor(td)),
    null,
    asmIr,
    (al_truthy(linuxK) ? xaAcrReactorAsmRoots() : null),
    xaAppendFast(xaAcrReactorDataIr(), xaAcrUringDataIr()),
    xaAppendFast(xaAcrReactorDataLabels(), xaAcrUringDataLabels()),
    xaAcrReactorRelocTargets()
  );
}

/** Construct the default x86-64 standalone reactor manifest. */
export function xaAcrReactorManifest(): unknown {
  return xaAcrReactorManifestFor("x86-64");
}

/** Collect label names defined by (lbl "name") forms in an AArch64 ASM IR list. */
// local
function xaAcrReactorA64Lbls(insts: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    if ((pairp(ins) && al_eq(head(ins), sym("lbl")) && pairp(tail(ins)) && stringp(nth(1n, ins)))) {
      return xaAcrReactorA64Lbls(tail(insts), xaSbPut(nth(1n, ins), true, acc));
    } else {
      return xaAcrReactorA64Lbls(tail(insts), acc);
    }
  }
}

/** Verify every ASM root label is present in lbls-map. */
// local
function xaAcrReactorCheckLbls(roots: unknown, lblsMap: unknown): unknown {
  if ((roots === null)) {
    return true;
  } else if ((xaSbGet(head(head(roots)), lblsMap) === null)) {
    throw new Error(("acr-reactor-selftest: missing aarch64 ASM root: " + head(head(roots))));
  } else {
    return xaAcrReactorCheckLbls(tail(roots), lblsMap);
  }
}

/** Add ACR core runtime routine return signatures needed when lowering acr-reactor standalone. */
// local
function xaAcrReactorRtDepSigs(sigs: unknown): unknown {
  const __th_1 = sigs;
  const __th_2 = xaSbPut("rt_acr_current_actor", ["i64"], __th_1);
  const __th_3 = xaSbPut("rt_acr_park_wait_io", null, __th_2);
  const __th_4 = xaSbPut("rt_acr_wake_from_io", null, __th_3);
  const __th_5 = xaSbPut("rt_acr_desc_release", null, __th_4);
  const __th_6 = xaSbPut("rt_acr_ctx_switch", null, __th_5);
  const __th_7 = xaSbPut("rt_acr_finish_handoff", null, __th_6);
  const __th_8 = xaSbPut("rt_acr_tbl_lookup", ["i64"], __th_7);
  const __th_9 = xaSbPut("rt_acr_deliver_msg", ["i64"], __th_8);
  const __th_10 = xaSbPut("rt_acr_ensure_sched", null, __th_9);
  const __th_11 = xaSbPut("rt_acr_conn_alloc", ["i64"], __th_10);
  const __th_12 = xaSbPut("rt_acr_conn_close", null, __th_11);
  const __th_13 = xaSbPut("rt_acr_conn_release", null, __th_12);
  const __th_14 = xaSbPut("rt_acr_rmon_add", ["i64"], __th_13);
  const __th_15 = xaSbPut("rt_acr_rmon_handle_down", null, __th_14);
  const __th_16 = xaSbPut("rt_acr_rmon_flush_node_gen", null, __th_15);
  const __th_17 = xaSbPut("rt_acr_rwatch_attach", ["i64"], __th_16);
  const __th_18 = xaSbPut("rt_acr_rwatch_remove", null, __th_17);
  const __th_19 = xaSbPut("rt_acr_rwatch_purge_conn", null, __th_18);
  const __th_20 = xaSbPut("rt_w2p_tcl_reserve", ["i64"], __th_19);
  const __th_21 = xaSbPut("rt_w2p_cpend_claim", ["i64"], __th_20);
  const __th_22 = xaSbPut("rt_acr_parse_env_u64", ["i64"], __th_21);
  const __th_23 = xaSbPut("rt_acr_parse_sim_seed", ["i64"], __th_22);
  const __th_24 = xaSbPut("rt_acr_claim_worker_wake_ex", ["i64"], __th_23);
  const __th_25 = xaSbPut("rt_acr_signal_worker", null, __th_24);
  const __th_26 = xaSbPut("rt_acr_signal_sleeping_peer", null, __th_25);
  const __th_27 = xaSbPut("rt_acr_wake_batch_on_worker", ["i64"], __th_26);
  const __th_28 = xaSbPut("rt_acr_dio_stat_fd", ["i64"], __th_27);
  return xaSbPut("rt_acr_dio_detach_cstr", ["i64", "i64"], __th_28);
}

/**
 * Verify reactor manifest validation, dual-arch (x86-64 & aarch64) Alien-S v2 lowering,
 * ASM root signatures, AArch64 ASM labels, bclo mappings, and privileged AIR verification.
 */
export function xaAcrSelftestReactor(): unknown {
  const manX64 = xaAcrReactorManifestFor("x86-64");
  const manA64 = xaAcrReactorManifestFor("aarch64");
  const vr = xaAcrValidateManifest(manX64);
  if ((!al_truthy(xaAcrOkP(vr)))) {
    throw new Error(("acr-reactor-selftest: x64 manifest validation failed: " + tail(vr)));
  } else {
    const vv = tail(vr);
    const optData = nth(0n, vv);
    const optRforms = nth(1n, vv);
    const optSigs = nth(2n, vv);
    const bmap = xaAcrReactorBcloFnLbls(new Map());
    const bUl = xaSbGet("__acr_b_unix_listen", bmap);
    const bUc = xaSbGet("__acr_b_unix_close", bmap);
    const a64Lbls = xaAcrReactorA64Lbls(xaAcrManExtraAsmIr(manA64), new Map());
    const _a64Ok = xaAcrReactorCheckLbls(xaAcrManAsmRoots(manA64), a64Lbls);
    if ((!(al_equal(tail(bUl), ["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1n]) &&
      al_equal(tail(bUc), ["rt_acr_unix_close", "rt_acr_clo_unix_close", 1n])))) {
      throw new Error("acr-reactor-selftest: bclo-fn-lbls mismatch");
    } else {
      const stockRaw = xaAirRtFullRawAndLblMap();
      const mergedSigs = xaAcrReactorRtDepSigs(xaAcrMergeMap(optSigs, nth(2n, stockRaw)));
      const fnsX640 = xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs);
      const fnsX64 = xaAirLFixEffectsOpts(fnsX640, true);
      const _asmX64 = xaAcrCheckAsmCalls(fnsX64, xaAcrManAsmRoots(manX64));
      const modX64 = xaAirMkMod("xa_acr_reactor_x64", optData, fnsX64, ["privileged"]);
      const verX64 = xaAirVerifyModOpts(modX64, true);
      const fnsA640 = xaAirRtLowerRoutines(optRforms, "aarch64", mergedSigs);
      const fnsA64 = xaAirLFixEffectsOpts(fnsA640, true);
      const _asmA64 = xaAcrCheckAsmCalls(fnsA64, xaAcrManAsmRoots(manA64));
      const modA64 = xaAirMkMod("xa_acr_reactor_a64", optData, fnsA64, ["privileged"]);
      const verA64 = xaAirVerifyModOpts(modA64, true);
      if ((nth(0n, verX64) === null)) {
        throw new Error(("acr-reactor-selftest: x86-64 AIR verify failed: " + xaBeX64JoinErrs(nth(1n, verX64))));
      } else if ((nth(0n, verA64) === null)) {
        throw new Error(("acr-reactor-selftest: aarch64 AIR verify failed: " + xaBeX64JoinErrs(nth(1n, verA64))));
      } else {
        return ("acr-reactor-selftest ok (" + al_str(xaListLen(fnsX64)) + " routines, " + al_str(xaListLen(xaAcrManAsmRoots(manX64))) + " dual-arch asm roots, " + al_str(xaListLen(xaAcrManDataLabels(manX64))) + " data labels, x86-64+aarch64 AIR verified)");
      }
    }
  }
}

