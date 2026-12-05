# [Alien pure view (python) | 40 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None

# Tail-recursively reverse-prepend elements of rxs onto acc.
# local
def xa_acr_reactor_rev_prepend(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_acr_reactor_rev_prepend(tail(rxs), cons(head(rxs), acc))

# Tail-recursively fold a list of form groups into a single reversed accumulator.
# local
def xa_acr_reactor_concat_rev(groups, acc):
    if (groups is None):
        return acc
    else:
        return xa_acr_reactor_concat_rev(tail(groups), xa_acr_reactor_rev_prepend(head(groups), acc))

# Flatten a list of Alien-S v2 form groups preserving declaration order.
# local
def xa_acr_reactor_concat(groups):
    return reverse(xa_acr_reactor_concat_rev(groups, None))

# Emit forward normalized static .data IR for reactor state, 8 unix-* closures, and 2 node closures.
def xa_acr_reactor_data_ir():
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        xa_rt_data_bclo("rt_acr_clo_node_connect", "rt_acr_node_connect", 3, __th_10)
                                                                                )(xa_rt_data_bclo("rt_acr_clo_node_listen", "rt_acr_node_listen", 2, __th_9))
                                                                        )(xa_rt_data_bclo("rt_acr_clo_unix_close", "rt_acr_unix_close", 1, __th_8))
                                                                )(xa_rt_data_bclo("rt_acr_clo_unix_write_bounded", "rt_acr_unix_write_bounded", 3, __th_7))
                                                        )(xa_rt_data_bclo("rt_acr_clo_unix_write", "rt_acr_unix_write", 2, __th_6))
                                                )(xa_rt_data_bclo("rt_acr_clo_unix_read_line_bounded", "rt_acr_unix_read_line_bounded", 3, __th_5))
                                        )(xa_rt_data_bclo("rt_acr_clo_unix_read_line", "rt_acr_unix_read_line", 1, __th_4))
                                )(xa_rt_data_bclo("rt_acr_clo_unix_accept", "rt_acr_unix_accept", 1, __th_3))
                        )(xa_rt_data_bclo("rt_acr_clo_unix_connect", "rt_acr_unix_connect", 1, __th_2))
                )(xa_rt_data_bclo("rt_acr_clo_unix_listen", "rt_acr_unix_listen", 1, __th_1))
        )(xa_asm(
                None,
                align8(),
                label("acr_reactor_inited"),
                quad_data(0),
                label("acr_reactor_init_lock"),
                quad_data(0),
                label("acr_reactor_nshards"),
                quad_data(0),
                label("acr_reactor_shard_base"),
                quad_data(0),
                label("acr_reactor_fdst"),
                quad_data(0),
                label("acr_reactor_rspin"),
                quad_data(0),
                label("acr_reactor_k2n"),
                quad_data(0),
                label("acr_reactor_no_pwait2"),
                quad_data(0),
                label("acr_reactor_home_rr"),
                quad_data(0),
                label("acr_tcp_fd_lock"),
                quad_data(0),
                label("acr_tcp_fd_locks"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_tcp_fd_tbl"),
                quad_data(0),
                label("acr_node_listen_claimed"),
                quad_data(0),
                label("acr_ctrl_inited"),
                quad_data(0),
                label("acr_ctrl_init_lock"),
                quad_data(0),
                label("acr_ctrl_q_lock"),
                quad_data(0),
                label("acr_ctrl_q_head"),
                quad_data(0),
                label("acr_ctrl_q_tail"),
                quad_data(0),
                label("acr_ctrl_q_futex"),
                quad_data(0),
                label("acr_ctrl_q_len"),
                quad_data(0),
                label("acr_ctrl_fl_lock"),
                quad_data(0),
                label("acr_ctrl_fl_head"),
                quad_data(0)
            ))
    )

# Return the exact list of static .data labels defined by xa-acr-reactor-data-ir.
def xa_acr_reactor_data_labels():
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
    ]

# Append uring-only state after the existing runtime data to preserve hot epoll offsets.
def xa_acr_uring_data_ir():
    return reverse(xa_asm(None, label("acr_uring_eexist"), quad_data(0)))

# Declare the trailing uring-only data for manifest validation.
def xa_acr_uring_data_labels():
    return ["acr_uring_eexist"]

# Split the uring-only suffix from the normalized manifest so emitters can place it
# after user data without shifting any pre-existing .data symbol.
def xa_acr_uring_split_data(xs):
    rev = reverse(xs)
    tail_ir = xa_norm_insts(xa_acr_uring_data_ir())
    if (pairp(rev) and
        pairp(tail(rev)) and
        al_equal(head(rev), head(tail(tail_ir))) and
        al_equal(head(tail(rev)), head(tail_ir))):
        return cons(reverse(tail(tail(rev))), cons([xa_op_id("align8")], tail_ir))
    else:
        raise RuntimeError("acr-compile: missing uring data suffix")

# Return the exact quad-label relocation targets referenced by xa-acr-reactor-data-ir.
def xa_acr_reactor_reloc_targets():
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
    ]

# Emit forward normalized x86-64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
# Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_pwait=281, eventfd2=290, getsockname=51,
# sendmsg=46, sendfile=40, splice=275, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
# SysV 4th arg is rcx (reg 1); Linux syscall ABI expects 4th arg in r10 (reg 10), 5th in r8, 6th in r9.
def xa_acr_reactor_x64_asm_ir():
    return reverse(
        xa_asm(
            None,
            label("rt_acr_sys_epoll_create1"),
            mov_ri(0, 291),
            syscall(),
            ret(),
            label("rt_acr_sys_epoll_ctl"),
            mov_rr(10, 1),
            mov_ri(0, 233),
            syscall(),
            ret(),
            label("rt_acr_sys_epoll_pwait"),
            mov_rr(10, 1),
            mov_ri(0, 281),
            syscall(),
            ret(),
            label("rt_acr_sys_eventfd2"),
            mov_ri(0, 290),
            syscall(),
            ret(),
            label("rt_acr_sys_getsockname"),
            mov_ri(0, 51),
            syscall(),
            ret(),
            label("rt_acr_sys_sendmsg"),
            mov_ri(0, 46),
            syscall(),
            ret(),
            label("rt_acr_sys_sendfile"),
            mov_rr(10, 1),
            mov_ri(0, 40),
            syscall(),
            ret(),
            label("rt_acr_sys_splice"),
            mov_rr(10, 1),
            mov_ri(0, 275),
            syscall(),
            ret(),
            label("rt_acr_sys_io_uring_setup"),
            mov_ri(0, 425),
            syscall(),
            ret(),
            label("rt_acr_sys_io_uring_enter"),
            mov_rr(10, 1),
            mov_ri(0, 426),
            syscall(),
            ret(),
            label("rt_acr_sys_io_uring_register"),
            mov_rr(10, 1),
            mov_ri(0, 427),
            syscall(),
            ret(),
            label("rt_acr_sys_epoll_pwait2"),
            mov_rr(10, 1),
            mov_ri(0, 441),
            syscall(),
            ret()
        )
    )

# Emit forward AArch64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
# Linux AArch64 numbers: epoll_create1=20, epoll_ctl=21, epoll_pwait=22, eventfd2=19, getsockname=204,
# sendmsg=211, sendfile=71, splice=76, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
# On AArch64 Linux syscall ABI, arguments 0..5 are already in x0..x5.
def xa_acr_reactor_a64_asm_ir():
    return [
        [sym("lbl"), "rt_acr_sys_epoll_create1"],
        [sym("movz"), 8, 20, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_epoll_ctl"],
        [sym("movz"), 8, 21, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_epoll_pwait"],
        [sym("movz"), 8, 22, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_eventfd2"],
        [sym("movz"), 8, 19, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_getsockname"],
        [sym("movz"), 8, 204, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_sendmsg"],
        [sym("movz"), 8, 211, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_sendfile"],
        [sym("movz"), 8, 71, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_splice"],
        [sym("movz"), 8, 76, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_io_uring_setup"],
        [sym("movz"), 8, 425, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_io_uring_enter"],
        [sym("movz"), 8, 426, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_io_uring_register"],
        [sym("movz"), 8, 427, 0],
        [sym("svc"), 0],
        [sym("ret")],
        [sym("lbl"), "rt_acr_sys_epoll_pwait2"],
        [sym("movz"), 8, 441, 0],
        [sym("svc"), 0],
        [sym("ret")]
    ]

# True for the raw syscall stubs Android app seccomp policy kills with SIGSYS (io_uring setup/enter/register on every
# release, epoll_pwait2 before Android 15); Android objects replace their bodies with an -ENOSYS return.
def xa_acr_android_blocked_stub_p(lbl):
    return (
        al_equal(lbl, "rt_acr_sys_io_uring_setup") or
        (
            al_equal(lbl, "rt_acr_sys_io_uring_enter") or
            (al_equal(lbl, "rt_acr_sys_io_uring_register") or al_equal(lbl, "rt_acr_sys_epoll_pwait2"))
        )
    )

# Drop normalized x86-64 IR up to and including the next ret (op 21).
# local
def xa_acr_x64_drop_to_ret(ir):
    if (ir is None):
        return None
    elif al_num_eq(head(head(ir)), 21):
        return tail(ir)
    else:
        return xa_acr_x64_drop_to_ret(tail(ir))

# Rewrite Android-blocked x86-64 stubs in normalized IR to `mov rax, -38; ret` (zero blocked syscall instructions).
# local
def xa_acr_x64_android_stub_loop(ir, acc):
    if (ir is None):
        return reverse(acc)
    elif (al_num_eq(head(head(ir)), 0) and al_truthy(xa_acr_android_blocked_stub_p(nth(1, head(ir))))):
        return xa_acr_x64_android_stub_loop(xa_acr_x64_drop_to_ret(tail(ir)), cons([21], cons([4, 0, -38], cons(head(ir), acc))))
    else:
        return xa_acr_x64_android_stub_loop(tail(ir), cons(head(ir), acc))

# x86-64 reactor syscall stubs for x86-64 Android: io_uring and epoll_pwait2 return -ENOSYS without a syscall.
def xa_acr_reactor_x64_asm_ir_android():
    return xa_acr_x64_android_stub_loop(xa_acr_reactor_x64_asm_ir(), None)

# Drop AArch64 ASM IR up to and including the next (ret).
# local
def xa_acr_a64_drop_to_ret(ir):
    if (ir is None):
        return None
    elif al_equal(head(ir), [sym("ret")]):
        return tail(ir)
    else:
        return xa_acr_a64_drop_to_ret(tail(ir))

# Rewrite Android-blocked AArch64 stubs to `movn x0, #37; ret` (-ENOSYS, zero blocked svc instructions).
# local
def xa_acr_a64_android_stub_loop(ir, acc):
    if (ir is None):
        return reverse(acc)
    elif (al_eq(head(head(ir)), sym("lbl")) and
        al_truthy(xa_acr_android_blocked_stub_p(nth(1, head(ir))))):
        return xa_acr_a64_android_stub_loop(xa_acr_a64_drop_to_ret(tail(ir)), cons([sym("ret")], cons([sym("movn"), 0, 37, 0], cons(head(ir), acc))))
    else:
        return xa_acr_a64_android_stub_loop(tail(ir), cons(head(ir), acc))

# AArch64 reactor syscall stubs for aarch64-linux-android: io_uring and epoll_pwait2 return -ENOSYS without an svc.
def xa_acr_reactor_a64_asm_ir_android():
    return xa_acr_a64_android_stub_loop(xa_acr_reactor_a64_asm_ir(), None)

# Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls.
def xa_acr_reactor_asm_roots():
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
    ]

# Return static AIR (data ...) forms for reactor empty string, localhost, and fatal error message.
# local
def xa_acr_reactor_data_forms():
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
    ]

# Return the optional ring backends: dedicated oneshot or worker-integrated multishot.
# Inline ring metadata: +168 SQ flags pointer, +176 bridge (0 new, 1 armed, 2 ready), +184 watch list,
# +192/+200/+208 ADD/MORE/forget counters, +216 retirement requested, +224 queue tail block,
# +232 enabled, +240 setup flags, +248 foreign forgets, +256 undrained cancels,
# +264 live kernel polls, +272 spin credit, +384 first queue block.
# local
def xa_acr_reactor_uring_routines():
    return [
        [
            sym("routine"),
            "rt_acr_uring_dispose",
            [[sym("r"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("sq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 8]],
                    [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 16]],
                    [sym("es"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 24]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("es"), 0],
                    [
                        sym("sys-void"),
                        sym("munmap"),
                        sym("es"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 48]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("cq"), 0], [sym("!="), sym("cq"), sym("sq")]],
                    [
                        sym("sys-void"),
                        sym("munmap"),
                        sym("cq"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 40]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("sq"), 0],
                    [
                        sym("sys-void"),
                        sym("munmap"),
                        sym("sq"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 32]
                    ]
                ],
                [sym("sys-void"), sym("close"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0]],
                [sym("call-void"), "rt_acr_uring_clear_queue", sym("r")],
                [sym("sys-void"), sym("munmap"), sym("r"), 4096]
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
                            25,
                            0,
                            0,
                            2147483646
                        ]
                    ],
                    [
                        sym("test_fail"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_acr_parse_env_u64",
                            [sym("val->i64"), [sym("data"), "acr_d_env_uring_test_fail"]],
                            32,
                            0,
                            0,
                            2147483646
                        ]
                    ],
                    [sym("p"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 120]]],
                    [sym("probe"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 136]]],
                    [sym("ops"), sym("i64"), [sym("if"), [sym("!="), sym("multi"), 0], 15, 8]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 120],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 0],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("mode"), 0],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("p")],
                        8,
                        [sym("trunc"), sym("i32"), [sym("or"), sym("mode"), 64]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("fd"), sym("i64"), [sym("call"), "rt_acr_sys_io_uring_setup", 256, sym("p")]],
                        [
                            sym("feat"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 20]]
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), 0]],
                    [sym("set!"), sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), [sym("+"), 16, [sym("shl"), sym("ops"), 3]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("probe")], sym("i"), 0],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("cancel"), sym("i64"), [sym("-"), sym("ops"), 1]],
                            [sym("off"), sym("i64"), [sym("+"), 16, [sym("shl"), sym("cancel"), 3]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), sym("feat"), 258], 258],
                                [sym("<"), [sym("call"), "rt_acr_sys_io_uring_register", sym("fd"), 8, sym("probe"), sym("ops")], 0],
                                [
                                    sym("<"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("probe")], 1]],
                                    sym("ops")
                                ],
                                [
                                    sym("!="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("probe")], 64]],
                                    6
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
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], 66]],
                                        1
                                    ],
                                    0
                                ],
                                [
                                    sym("=="),
                                    [
                                        sym("and"),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], [sym("+"), sym("off"), 2]]
                                        ],
                                        1
                                    ],
                                    0
                                ],
                                [
                                    sym("and"),
                                    [sym("=="), sym("mode"), 0],
                                    [sym("<"), [sym("call"), "rt_acr_sys_io_uring_enter", sym("fd"), 0, 0, 0, 0, 0], 0]
                                ]
                            ],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("ne"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
                            ],
                            [
                                sym("nc"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 4]]
                            ],
                            [
                                sym("arr"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 64]]
                            ],
                            [
                                sym("cqe"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 100]]
                            ],
                            [sym("sl"), sym("i64"), [sym("+"), sym("arr"), [sym("*"), sym("ne"), 4]]],
                            [sym("cl"), sym("i64"), [sym("+"), sym("cqe"), [sym("*"), sym("nc"), 16]]],
                            [sym("one"), sym("i64"), [sym("and"), sym("feat"), 1]],
                            [
                                sym("slen"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("one"), 0], [sym(">"), sym("cl"), sym("sl")]],
                                    sym("cl"),
                                    sym("sl")
                                ]
                            ],
                            [sym("elen"), sym("i64"), [sym("*"), sym("ne"), 64]],
                            [sym("r"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<="), sym("ne"), 0],
                                [sym(">"), sym("ne"), 256],
                                [sym("!="), [sym("and"), sym("ne"), [sym("-"), sym("ne"), 1]], 0],
                                [sym("<"), sym("nc"), sym("ne")],
                                [sym("!="), [sym("and"), sym("nc"), [sym("-"), sym("nc"), 1]], 0]
                            ],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0]]
                        ],
                        [sym("set!"), sym("r"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]],
                        [
                            sym("if"),
                            [sym("<="), sym("r"), 0],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 0, sym("fd")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 32, sym("slen")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 40, sym("cl")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 48, sym("elen")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224, [sym("+"), sym("r"), 384]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("r")],
                            232,
                            [sym("if"), [sym("=="), sym("mode"), 0], 1, 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 240, sym("mode")],
                        [
                            sym("let"),
                            [[sym("sq"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("slen"), 3, 1, sym("fd"), 0]]],
                            [
                                sym("if"),
                                [sym("<="), sym("sq"), 0],
                                [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 8, sym("sq")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cq"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("one"), 0],
                                            sym("sq"),
                                            [sym("sys"), sym("mmap"), 0, sym("cl"), 3, 1, sym("fd"), 134217728]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), sym("cq"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 16, sym("cq")],
                                [
                                    sym("let"),
                                    [[sym("es"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("elen"), 3, 1, sym("fd"), 268435456]]],
                                    [
                                        sym("if"),
                                        [sym("<="), sym("es"), 0],
                                        [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0]]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 24, sym("es")]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 16]],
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
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 48]]
                                                    ]
                                                ],
                                                0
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
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 88]]
                                                    ]
                                                ],
                                                0
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("!="), sym("sm"), [sym("-"), sym("ne"), 1]],
                                        [sym("!="), sym("cm"), [sym("-"), sym("nc"), 1]],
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
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 52]]
                                                        ]
                                                    ],
                                                    0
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
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 92]]
                                                        ]
                                                    ],
                                                    0
                                                ]
                                            ],
                                            sym("nc")
                                        ]
                                    ],
                                    [sym("progn"), [sym("call-void"), "rt_acr_uring_dispose", sym("r")], [sym("ret"), 0]]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("r")],
                                    56,
                                    [
                                        sym("+"),
                                        sym("sq"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 40]]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("r")],
                                    64,
                                    [
                                        sym("+"),
                                        sym("sq"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 44]]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("r")],
                                    168,
                                    [
                                        sym("+"),
                                        sym("sq"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 56]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 72, [sym("+"), sym("sq"), sym("arr")]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 80, sym("sm")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 88, sym("ne")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("r")],
                                    96,
                                    [
                                        sym("+"),
                                        sym("cq"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 80]]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("r")],
                                    104,
                                    [
                                        sym("+"),
                                        sym("cq"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 84]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 112, [sym("+"), sym("cq"), sym("cqe")]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 120, sym("cm")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("r")],
                                    136,
                                    [
                                        sym("+"),
                                        sym("cq"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 96]]
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128, sym("test_gen")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 160, sym("test_fail")],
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("ns")],
                    [
                        sym("let"),
                        [[sym("ring"), sym("i64"), [sym("call"), "rt_acr_uring_open", 0, 0]]],
                        [
                            sym("if"),
                            [sym("=="), sym("ring"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("while"),
                                    [sym(">"), sym("i"), 0],
                                    [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]],
                                    [
                                        sym("let"),
                                        [[sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("i"), 7]]]],
                                        [
                                            sym("call-void"),
                                            "rt_acr_uring_dispose",
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40, 0]
                                    ]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("shards"), [sym("shl"), sym("i"), 7]]],
                            40,
                            sym("ring")
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_queue_locked",
            [[sym("sb"), sym("i64")], [sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("last"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56, sym("w")],
                [
                    sym("if"),
                    [sym("=="), sym("last"), 0],
                    [
                        sym("let"),
                        [
                            [sym("buf"), sym("ptr"), [sym("alloca"), 8]],
                            [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48, sym("w")],
                        [sym("store"), sym("i64"), sym("buf"), 0, 1],
                        [
                            sym("let"),
                            [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("buf")], 8]]],
                            [
                                sym("while"),
                                [sym("=="), sym("rc"), -4],
                                [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("buf")], 8]]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 96, sym("w")]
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
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232], 0],
                [sym("ret"), 1]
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
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0],
                            12,
                            0,
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1], [sym("ret"), 0]]
                ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 232, 1],
            [sym("ret"), 1]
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
                [sym("apple"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("r"), sym("i64"), [sym("call"), "rt_acr_uring_open", 1, sym("mode")]],
                            [sym("ok"), sym("i64"), 0]
                        ],
                        [sym("if"), [sym("=="), sym("r"), 0], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ev"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("call"), "rt_acr_uring_enable_locked", sym("r")], 0],
                                        [sym("call"), "rt_acr_sys_eventfd2", 1, 526336],
                                        -1
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("ev"), 0],
                                [
                                    sym("let"),
                                    [[sym("ts"), sym("ptr"), [sym("alloca"), 16]], [sym("arg"), sym("ptr"), [sym("alloca"), 24]]],
                                    [sym("call-void"), "rt_acr_uring_sqe", sym("r"), 0, 6, sym("ev"), 4294967297, 1],
                                    [
                                        sym("store-rel"),
                                        sym("i32"),
                                        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64]],
                                        0,
                                        [sym("trunc"), sym("i32"), 1]
                                    ],
                                    [sym("store"), sym("i64"), sym("ts"), 0, 0],
                                    [sym("store"), sym("i64"), sym("ts"), 8, 100000000],
                                    [sym("store"), sym("i64"), sym("arg"), 0, 0],
                                    [sym("store"), sym("i64"), sym("arg"), 8, 0],
                                    [sym("store"), sym("i64"), sym("arg"), 16, [sym("ptr->i64"), sym("ts")]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [
                                                sym(">="),
                                                [
                                                    sym("call"),
                                                    "rt_acr_sys_io_uring_enter",
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0],
                                                    1,
                                                    1,
                                                    9,
                                                    [sym("ptr->i64"), sym("arg")],
                                                    24
                                                ],
                                                0
                                            ],
                                            [
                                                sym("!="),
                                                [
                                                    sym("load-acq"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104]],
                                                    0
                                                ],
                                                [sym("trunc"), sym("i32"), 0]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("c"),
                                                    sym("ptr"),
                                                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 112]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("=="), [sym("load"), sym("i64"), sym("c"), 0], 1],
                                                    [sym("!="), [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("c"), 12]], 2], 0]
                                                ],
                                                [sym("set!"), sym("ok"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
                            [sym("if"), [sym(">="), sym("ev"), 0], [sym("sys-void"), sym("close"), sym("ev")]]
                        ],
                        [sym("ret"), sym("ok")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_choose_mode",
            None,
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
                            25,
                            1,
                            0,
                            1
                        ],
                        0
                    ],
                    [sym("!="), [sym("call"), "rt_acr_uring_probe_mode", 12800], 0]
                ],
                [sym("ret"), 12801]
            ],
            [sym("if"), [sym("!="), [sym("call"), "rt_acr_uring_probe_mode", 768], 0], [sym("ret"), 769]],
            [sym("ret"), [sym("call"), "rt_acr_uring_probe_mode", 0]]
        ],
        [
            sym("routine"),
            "rt_acr_uring_probe_multi",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("if"), [sym("!="), [sym("call"), "rt_acr_uring_choose_mode"], 0], 1, 0]]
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
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216], 0],
                [sym("ret"), 0]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [
                        sym(">="),
                        [sym("call"), "rt_acr_uring_pending", sym("r")],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 88]
                    ],
                    [sym("=="), [sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0]
                ],
                [sym("ret"), 0]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("st"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64]]
                    ],
                    [sym("tail"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0]]]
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
                [sym("store-rel"), sym("i32"), sym("st"), 0, [sym("trunc"), sym("i32"), [sym("+"), sym("tail"), 1]]],
                [sym("ret"), [sym("+"), sym("tail"), 1]]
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
                                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64]],
                                0
                            ]
                        ],
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("load-acq"),
                                sym("i32"),
                                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 56]],
                                0
                            ]
                        ]
                    ],
                    4294967295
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
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0],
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
                    [sym("=="), sym("rc"), -17],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_eexist"]], 0, 1]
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
                    [sym("!="), sym("n"), 0],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_uring_enter", sym("r"), sym("n"), 0, 1, 0, 0]]],
                        [
                            sym("if"),
                            [sym("and"), [sym("<"), sym("rc"), 0], [sym("!="), sym("rc"), -4]],
                            [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1], [sym("ret"), 0]]
                        ]
                    ],
                    [sym("set!"), sym("n"), [sym("call"), "rt_acr_uring_pending", sym("r")]]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_clear_queue",
            [[sym("r"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("first"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("r"), 384]]],
                    [sym("b"), sym("i64"), [sym("load"), sym("i64"), sym("first"), 0]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("b"), 0],
                    [
                        sym("let"),
                        [[sym("next"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0]]],
                        [sym("sys-void"), sym("munmap"), sym("b"), 4096],
                        [sym("set!"), sym("b"), sym("next")]
                    ]
                ],
                [sym("store"), sym("i64"), sym("first"), 0, 0],
                [sym("store-rel"), sym("i64"), sym("first"), 8, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224, [sym("+"), sym("r"), 384]]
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
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216], 0],
                [sym("ret"), 0]
            ],
            [
                sym("let*"),
                [
                    [sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 224]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 8]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("n"), [sym("if"), [sym("=="), sym("b"), [sym("+"), sym("r"), 384]], 231, 255]],
                    [
                        sym("let"),
                        [[sym("next"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("<="), sym("next"), 0],
                            [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1], [sym("ret"), 0]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("b")], 0, sym("next")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224, sym("next")],
                        [sym("set!"), sym("b"), sym("next")],
                        [sym("set!"), sym("n"), 0]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("entry"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("b"), 16], [sym("shl"), sym("n"), 4]]]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("entry"), 0, sym("id")],
                    [sym("store"), sym("i64"), sym("entry"), 8, sym("out")]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("b")], 8, [sym("+"), sym("n"), 1]],
                [
                    sym("if"),
                    [sym("<"), sym("id"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("r")],
                        256,
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 256], 1]
                    ]
                ],
                [sym("ret"), 1]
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
                    [sym("b"), sym("i64"), [sym("+"), sym("r"), 384]],
                    [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64]],
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0]
                    ]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("b"), 0],
                    [
                        sym("let"),
                        [
                            [sym("i"), sym("i64"), 0],
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 8]]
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
                                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("b"), 16], [sym("shl"), sym("i"), 4]]]
                                    ],
                                    [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("entry"), 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("id"), 0],
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("call"), "rt_acr_uring_put_locked", sym("r"), 14, -1, [sym("xor"), sym("id"), -1], sym("id")],
                                            0
                                        ],
                                        [sym("ret"), 0]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("fd"), sym("i64"), [sym("-"), [sym("and"), sym("id"), 131071], 1]],
                                            [sym("sp"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6]]]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [
                                                    sym("=="),
                                                    [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16], 255],
                                                    sym("owner")
                                                ],
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24], sym("id")]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("arg"),
                                                        sym("i64"),
                                                        [sym("or"), [sym("shl"), [sym("or"), 8219, [sym("load"), sym("i64"), sym("entry"), 8]], 32], 1]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("=="),
                                                        [sym("call"), "rt_acr_uring_put_locked", sym("r"), 6, sym("fd"), sym("arg"), sym("id")],
                                                        0
                                                    ],
                                                    [sym("ret"), 0]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48, 1],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("r")],
                                                    264,
                                                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 264], 1]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("b"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0]]
                ],
                [sym("call-void"), "rt_acr_uring_clear_queue", sym("r")],
                [sym("tailcall"), "rt_acr_uring_flush_locked", sym("r")]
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
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                    ]
                ],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("cw"), 0],
                            [
                                sym("=="),
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72], 1],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64]
                            ]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_kick",
            [[sym("sb"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("one"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16]]
                ],
                [sym("store"), sym("i64"), sym("one"), 0, 1],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8]]],
                    [
                        sym("while"),
                        [sym("=="), sym("rc"), -4],
                        [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_unwatch_locked",
            [[sym("r"), sym("i64")], [sym("sp"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 32]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("p"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 40, sym("n")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 184, sym("n")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("n"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 32, sym("p")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56, 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_cancel_token_locked",
            [[sym("r"), sym("i64")], [sym("id"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_acr_uring_enqueue_locked", sym("r"), [sym("xor"), sym("id"), -1], 0]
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
                    [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64]],
                    [
                        sym("r"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("owner"), 0],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48]
                        ]
                    ],
                    [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]
                ],
                [sym("if"), [sym("or"), [sym("=="), sym("r"), 0], [sym("=="), sym("sp"), 0]], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24]],
                        [sym("armed"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("id"), 0],
                        [sym("ret"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216]]
                    ],
                    [sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("r")],
                        208,
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 208], 1]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("armed"), 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")], 0],
                                [sym("ret"), 1]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")], 0],
                                    [sym("ret"), 1]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("r")],
                                        248,
                                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 248], 1]
                                    ],
                                    [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216]]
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
                [[sym("old_id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24]]],
                [
                    sym("if"),
                    [sym("!="), sym("old_id"), 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("=="), sym("out"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56]],
                            [sym("ret"), 1]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48], 0],
                                [sym("=="), [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("old_id")], 0]
                            ],
                            [sym("ret"), 0]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("gen"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 128], 1]],
                    [sym("id"), sym("i64"), [sym("or"), [sym("shl"), sym("gen"), 17], [sym("+"), sym("fd"), 1]]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("gen"), 70368744177664],
                    [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_acr_uring_enqueue_locked", sym("r"), sym("id"), sym("out")], 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("st"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24], 0],
                        [
                            sym("let"),
                            [[sym("old"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 184]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 32, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40, sym("old")],
                            [
                                sym("if"),
                                [sym("!="), sym("old"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old")], 32, sym("sp")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 184, sym("sp")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("st"), 64], 0],
                        [
                            sym("progn"),
                            [
                                sym("store-rel"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("sp")],
                                4,
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("and"),
                                        [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 4]], 1],
                                        2147483647
                                    ]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("sp")],
                                0,
                                [sym("trunc"), sym("i32"), [sym("or"), sym("st"), 64]]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24, sym("id")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56, sym("out")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128, sym("gen")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("r")],
                    192,
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 192], 1]
                ],
                [
                    sym("let"),
                    [[sym("inject"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160]]],
                    [
                        sym("if"),
                        [sym(">"), sym("inject"), 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("r")],
                            160,
                            [sym("if"), [sym("=="), sym("inject"), 1], -1, [sym("-"), sym("inject"), 1]]
                        ]
                    ]
                ],
                [sym("ret"), 1]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8]],
                    [sym("active"), sym("i64"), 0],
                    [sym("out"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("w"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 2],
                        [
                            sym("progn"),
                            [sym("set!"), sym("active"), 1],
                            [
                                sym("set!"),
                                sym("out"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24], 4]
                            ],
                            [sym("if"), [sym("!="), sym("out"), 0], [sym("break")]]
                        ]
                    ],
                    [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("more"), 0],
                    [sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), sym("more"), 0], [sym("!="), sym("active"), 0]],
                    [sym("call"), "rt_acr_uring_watch_locked", sym("r"), sym("sp"), sym("fd"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_writer_left_locked",
            [[sym("sb"), sym("i64")], [sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 2],
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24], 4], 0]
                ],
                [
                    sym("let*"),
                    [
                        [sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48]],
                        [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]],
                        [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("r"), 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56], 0]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_uring_refresh_locked", sym("r"), sym("sp"), sym("fd"), 2],
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0],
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
                    [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                    [sym("sp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 184]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("sp"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24, 0],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("sp")],
                        0,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [
                                sym("and"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]],
                                -256
                            ]
                        ]
                    ],
                    [sym("set!"), sym("sp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40]]
                ],
                [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48, 0],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0]]],
                    [
                        sym("while"),
                        [sym("!="), sym("w"), 0],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 2],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112, 0],
                                    [
                                        sym("let"),
                                        [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), 1]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("rc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("rc")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                                [sym("set!"), sym("wake"), sym("w")]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32], 0],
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
                    40,
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104], 0],
                        0,
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96]],
                            0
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
                    [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96]],
                    [
                        sym("h"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ch")], 0]]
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
                                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104]],
                                0
                            ]
                        ]
                    ],
                    [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 112]],
                    [sym("cm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 120]],
                    [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                    [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64]],
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0]
                    ],
                    [sym("more_count"), sym("i64"), 0],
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
                                [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("shl"), [sym("and"), sym("h"), sym("cm")], 4]]]
                            ],
                            [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0]],
                            [sym("rev"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8]]],
                            [
                                sym("more"),
                                sym("i64"),
                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 12]], 2]
                            ]
                        ],
                        [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1], 4294967295]],
                        [
                            sym("if"),
                            [sym("=="), sym("id"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 176, 2],
                                [
                                    sym("if"),
                                    [sym("<"), sym("rev"), 0],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("id"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("r")],
                                    256,
                                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 256], 1]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("rev"), -114],
                                    [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), [sym("xor"), sym("id"), -1]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("<"), sym("rev"), 0], [sym("!="), sym("rev"), -2]],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1]
                                    ]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("more"), 0],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("r")],
                                264,
                                [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 264], 1]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("fd"), sym("i64"), [sym("-"), [sym("and"), sym("id"), 131071], 1]],
                                [
                                    sym("sp"),
                                    sym("i64"),
                                    [sym("if"), [sym("u<"), sym("fd"), 65536], [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("sp"), 0],
                                    [
                                        sym("!="),
                                        [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16], 255],
                                        sym("owner")
                                    ],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24], sym("id")]
                                ],
                                [sym("continue")]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("rev"), 0],
                                [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1], [sym("break")]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("more"), 0],
                                [sym("set!"), sym("more_count"), [sym("+"), sym("more_count"), 1]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8]],
                                    [sym("taken"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("!="), sym("w"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120]],
                                            [sym("em"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 2],
                                            [
                                                sym("if"),
                                                [
                                                    sym("or"),
                                                    [sym("!="), [sym("and"), sym("em"), sym("rev")], 0],
                                                    [sym("!="), [sym("and"), sym("rev"), 24], 0],
                                                    [
                                                        sym("and"),
                                                        [sym("!="), [sym("and"), sym("em"), 1], 0],
                                                        [sym("!="), [sym("and"), sym("rev"), 8192], 0]
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("set!"), sym("taken"), [sym("or"), sym("taken"), sym("em")]],
                                                    [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("rev")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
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
                                    [sym("and"), sym("rev"), -5],
                                    sym("taken")
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("=="), sym("more"), 0],
                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56], 0]
                                    ],
                                    [sym("call-void"), "rt_acr_uring_refresh_locked", sym("r"), sym("sp"), sym("fd"), sym("more")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("more_count"), 0],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("r")],
                            200,
                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 200], sym("more_count")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272, 1]
                    ]
                ],
                [
                    sym("store-rel"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("ch")],
                    0,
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16]],
                    [sym("held"), sym("i64"), 0],
                    [sym("wake"), sym("i64"), 0]
                ],
                [sym("store"), sym("i64"), sym("buf"), 0, 1],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("buf")], 8]]],
                    [
                        sym("while"),
                        [sym("=="), sym("rc"), -4],
                        [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("buf")], 8]]
                    ]
                ],
                [
                    sym("while"),
                    [sym("=="), sym("held"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48], 0],
                        [sym("ret")]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sb")], 88, 0, 1],
                        [sym("if"), sym("ok"), [sym("set!"), sym("held"), 1], [sym("spin-hint")]]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("sb")],
                [
                    sym("let"),
                    [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48]]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("r"), 0],
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216], 0]
                        ],
                        [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_migrate_locked", sym("sb"), sym("r"), 0]]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("sb")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 88, 0],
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
                [[sym("bridge"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176]]],
                [sym("if"), [sym("=="), sym("bridge"), 1], [sym("ret"), sym("wake0")]],
                [
                    sym("let*"),
                    [
                        [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8]],
                        [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024]]],
                        [sym("wake"), sym("i64"), sym("wake0")],
                        [
                            sym("n"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("bridge"), 0],
                                0,
                                [sym("call"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64, 0, 0, 8]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("n"), 0],
                        [
                            sym("let-mv"),
                            [[sym("ready"), sym("i64")], [sym("info"), sym("i64")]],
                            [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("buf"), sym("n"), sym("wake")],
                            [sym("set!"), sym("wake"), sym("ready")],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("info"), 1], 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("evfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16]],
                                        [sym("drain"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("evfd"), sym("drain"), 8]]],
                                        [
                                            sym("while"),
                                            [sym("=="), sym("rc"), -4],
                                            [sym("set!"), sym("rc"), [sym("sys"), sym("read"), sym("evfd"), sym("drain"), 8]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("call"), "rt_acr_uring_put_locked", sym("r"), 6, sym("epfd"), [sym("shl"), 1, 32], 0],
                            0
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 176, 1]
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
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96]],
                            0
                        ],
                        [
                            sym("load-acq"),
                            sym("i32"),
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104]],
                            0
                        ]
                    ],
                    1,
                    0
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
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 168]],
                            0
                        ]
                    ],
                    6
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_wait",
            [[sym("r"), sym("i64")], [sym("ns"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rc"), sym("i64"), 0]],
                [
                    sym("if"),
                    [sym(">"), sym("ns"), 0],
                    [
                        sym("let"),
                        [[sym("ts"), sym("ptr"), [sym("alloca"), 16]], [sym("arg"), sym("ptr"), [sym("alloca"), 24]]],
                        [sym("store"), sym("i64"), sym("ts"), 0, [sym("sdiv"), sym("ns"), 1000000000]],
                        [sym("store"), sym("i64"), sym("ts"), 8, [sym("urem"), sym("ns"), 1000000000]],
                        [sym("store"), sym("i64"), sym("arg"), 0, 0],
                        [sym("store"), sym("i64"), sym("arg"), 8, 0],
                        [sym("store"), sym("i64"), sym("arg"), 16, [sym("ptr->i64"), sym("ts")]],
                        [
                            sym("set!"),
                            sym("rc"),
                            [sym("call"), "rt_acr_uring_enter", sym("r"), 0, 1, 9, [sym("ptr->i64"), sym("arg")], 24]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("rc"),
                        [
                            sym("call"),
                            "rt_acr_uring_enter",
                            sym("r"),
                            0,
                            [sym("if"), [sym("=="), sym("ns"), 0], 0, 1],
                            1,
                            0,
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("<"), sym("rc"), 0],
                        [sym("!="), sym("rc"), -4],
                        [sym("!="), sym("rc"), -62],
                        [sym("!="), sym("rc"), -11],
                        [sym("!="), sym("rc"), -16]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216, 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_spin",
            [[sym("r"), sym("i64")], [sym("ns"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 272], 0],
                    [sym("and"), [sym(">="), sym("ns"), 0], [sym("<"), sym("ns"), 50000]]
                ],
                [sym("ret")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272, 0],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym("<"), sym("i"), 32],
                        [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0],
                        [sym("=="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0]
                    ],
                    [sym("spin-hint")],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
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
                    [sym("wake"), sym("i64"), 0],
                    [
                        sym("raw"),
                        sym("i64"),
                        [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176], 1], 0, 1]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                        [sym("cursor"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 280]],
                        [
                            sym("w"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("cursor"), 0],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0],
                                sym("cursor")
                            ]
                        ],
                        [sym("pfds"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]],
                        [sym("waiters"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]],
                        [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                        [sym("n"), sym("i64"), 0],
                        [sym("visited"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("and"), [sym("!="), sym("w"), 0], [sym("<"), sym("visited"), 64]],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 2],
                            [
                                sym("let"),
                                [
                                    [sym("off"), sym("i64"), [sym("shl"), sym("n"), 3]],
                                    [
                                        sym("em"),
                                        sym("i64"),
                                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24], 65535]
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
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16],
                                        [
                                            sym("shl"),
                                            [sym("or"), sym("em"), [sym("if"), [sym("!="), [sym("and"), sym("em"), 1], 0], 8192, 0]],
                                            32
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                            ],
                            [sym("set!"), sym("raw"), 1]
                        ],
                        [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0]],
                        [sym("set!"), sym("visited"), [sym("+"), sym("visited"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 280, sym("w")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 0],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("n"), 0],
                            [sym(">"), [sym("sys"), sym("ppoll"), sym("pfds"), sym("n"), sym("ts"), 0, 8], 0]
                        ],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 0]],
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
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfds")], [sym("+"), [sym("shl"), sym("i"), 3], 6]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("rev"), 0],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("ready"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("waiters")], [sym("shl"), sym("i"), 3]]
                                                ]
                                            ],
                                            [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("ready")],
                                            [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("ready")],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ready")],
                                                48,
                                                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 32], 0], -9, sym("rev")]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ready")], 0, sym("wake")],
                                            [sym("set!"), sym("wake"), sym("ready")]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("raw"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024]]],
                            [
                                sym("n"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_acr_sys_epoll_pwait",
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8],
                                    sym("buf"),
                                    64,
                                    0,
                                    0,
                                    8
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("n"), 0],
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
                    [sym("wake"), sym("i64"), 0],
                    [sym("may_wait"), sym("i64"), sym("ns")],
                    [sym("pass"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("own"), 0],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176], 1],
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 392], 0],
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216], 0],
                        [
                            sym("=="),
                            [
                                sym("load-acq"),
                                sym("i32"),
                                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136]],
                                0
                            ],
                            [sym("trunc"), sym("i32"), 0]
                        ],
                        [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0]
                    ],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), sym("ns"), 0], [sym("call-void"), "rt_acr_uring_spin", sym("r"), sym("ns")]],
                        [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("!="), sym("ns"), 0],
                                    [sym("!="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0]
                                ],
                                [sym("call-void"), "rt_acr_uring_wait", sym("r"), sym("ns")],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0],
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216], 0],
                                [
                                    sym("=="),
                                    [
                                        sym("load-acq"),
                                        sym("i32"),
                                        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136]],
                                        0
                                    ],
                                    [sym("trunc"), sym("i32"), 0]
                                ]
                            ],
                            [sym("ret"), 0]
                        ],
                        [sym("set!"), sym("may_wait"), 0]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("pass"), 2],
                    [sym("call-void"), "rt_spin_lock", sym("sb")],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0],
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
                            [sym("!="), sym("own"), 0],
                            [sym("=="), sym("pass"), 0],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216], 0],
                            [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160], 0],
                            [sym("!="), [sym("call"), "rt_acr_uring_enable_locked", sym("r")], 0]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("bridge"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 176]],
                                [sym("queued"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 392]]
                            ],
                            [sym("if"), [sym("=="), sym("bridge"), 2], [sym("set!"), sym("may_wait"), 0]],
                            [
                                sym("if"),
                                [sym("!="), sym("bridge"), 1],
                                [
                                    sym("set!"),
                                    sym("wake"),
                                    [sym("call"), "rt_acr_uring_bridge_locked", sym("sb"), sym("r"), sym("wake")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("!="), sym("queued"), 0], [sym("!="), sym("bridge"), 1]],
                                [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216], 0],
                            [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160], 0],
                            [
                                sym("!="),
                                [
                                    sym("load-acq"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136]],
                                    0
                                ],
                                [sym("trunc"), sym("i32"), 0]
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
                            [sym("=="), sym("own"), 0],
                            [sym("=="), sym("wake"), 0],
                            [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32], 0]
                        ],
                        [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_peer_locked", sym("sb"), sym("r")]]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("sb")],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("own"), 0], [sym("!="), sym("pass"), 0], [sym("!="), sym("wake"), 0]],
                        [sym("ret"), sym("wake")]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), sym("may_wait"), 0],
                                [sym("!="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0]
                            ],
                            [sym("call-void"), "rt_acr_uring_wait", sym("r"), sym("may_wait")],
                            [sym("ret"), sym("wake")]
                        ]
                    ],
                    [sym("set!"), sym("pass"), 1]
                ],
                [sym("ret"), sym("wake")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_cancel_locked",
            [[sym("sb"), sym("i64")], [sym("w"), sym("i64")], [sym("res"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("res")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104, [sym("xor"), sym("id"), -1]],
                [
                    sym("if"),
                    [sym(">"), sym("id"), 0],
                    [
                        sym("let"),
                        [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72, 7],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("w")],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 144]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 144, sym("w")],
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
                [[sym("slot"), sym("i64"), [sym("+"), sym("r"), 144]]],
                [
                    sym("while"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0], 0],
                    [
                        sym("let"),
                        [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104], sym("id")],
                            [sym("ret"), sym("slot")]
                        ],
                        [sym("set!"), sym("slot"), sym("w")]
                    ]
                ],
                [sym("ret"), 0]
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
                    [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]],
                    [
                        sym("state"),
                        sym("i64"),
                        [
                            sym("and"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72],
                            [sym("xor"), sym("clear"), -1]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72, sym("state")],
                [sym("if"), [sym("!="), sym("state"), 0], [sym("ret"), sym("wake")]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("slot")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("slot"),
                        sym("i64"),
                        [sym("and"), sym("tail"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 80]]
                    ],
                    [
                        sym("p"),
                        sym("ptr"),
                        [
                            sym("i64->ptr"),
                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 24], [sym("shl"), sym("slot"), 6]]
                        ]
                    ],
                    [
                        sym("arr"),
                        sym("ptr"),
                        [
                            sym("i64->ptr"),
                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 72], [sym("shl"), sym("slot"), 2]]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 0, [sym("or"), sym("op"), [sym("shl"), sym("fd"), 32]]],
                [sym("store"), sym("i64"), sym("p"), 8, 0],
                [
                    sym("store"),
                    sym("i64"),
                    sym("p"),
                    16,
                    [sym("if"), [sym("or"), [sym("=="), sym("op"), 7], [sym("=="), sym("op"), 14]], sym("arg"), 0]
                ],
                [sym("store"), sym("i64"), sym("p"), 24, [sym("if"), [sym("=="), sym("op"), 6], sym("arg"), 0]],
                [sym("store"), sym("i64"), sym("p"), 32, sym("id")],
                [sym("store"), sym("i64"), sym("p"), 40, 0],
                [sym("store"), sym("i64"), sym("p"), 48, 0],
                [sym("store"), sym("i64"), sym("p"), 56, 0],
                [sym("store"), sym("i32"), sym("arr"), 0, [sym("trunc"), sym("i32"), sym("slot")]]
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
                [[sym("fd"), sym("i64"), [sym("-"), [sym("and"), sym("id"), 4294967295], 1]]],
                [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")], [sym("-"), sym("whd"), 24]],
                    [sym("ret"), 0]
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
                            [sym("!="), sym("w"), 0],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104], sym("id")],
                                [sym("ret"), sym("w")]
                            ],
                            [
                                sym("set!"),
                                sym("w"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("noff")]], 0]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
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
                [[sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 128]]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1]],
                    [
                        sym("if"),
                        [sym(">"), sym("gen"), 2147483646],
                        [
                            sym("progn"),
                            [sym("set!"), sym("gen"), 1],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 152, 1]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("token"), sym("i64"), [sym("or"), [sym("shl"), sym("gen"), 32], [sym("+"), sym("fd"), 1]]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 152], 0],
                                [
                                    sym("and"),
                                    [sym("=="), [sym("call"), "rt_acr_uring_find_locked", [sym("+"), sym("sb"), 24], sym("token")], 0],
                                    [sym("=="), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), [sym("xor"), sym("token"), -1]], 0]
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128, sym("gen")],
                                [sym("ret"), sym("token")]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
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
                        [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64], 0], 32, 40]
                    ],
                    [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                    [sym("hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96]],
                    [sym("wake"), sym("i64"), sym("wake0")],
                    [sym("cnt"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104], 0],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym(">="), sym("cnt"), 256],
                            [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0], sym("now")]
                        ],
                        [sym("break")]
                    ],
                    [
                        sym("let"),
                        [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 8]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144], 0],
                                [sym("<"), sym("now"), 4611686018427387904]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("w")],
                                    32,
                                    [sym("+"), sym("now"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144, 0],
                                [sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                                [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")],
                                [sym("set!"), sym("hp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96]],
                                [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                                [sym("continue")]
                            ]
                        ],
                        [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 2],
                            [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("w")]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 1],
                            [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sb"), sym("w"), 0],
                            [
                                sym("let"),
                                [[sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 0],
                                        [sym("=="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0]
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_acr_reactor_rearm_or_del_locked",
                                        sym("whd"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8],
                                        sym("fd")
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                [sym("set!"), sym("wake"), sym("w")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("next"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104], 0],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0],
                                0
                            ]
                        ]
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("sb"), sym("hint")]],
                        0,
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
                    [sym("left"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 88]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("arm"), 0],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_acr_uring_sqe",
                            sym("r"),
                            sym("tail"),
                            6,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8],
                            [sym("shl"), 1, 32],
                            0
                        ],
                        [sym("set!"), sym("tail"), [sym("+"), sym("tail"), 1]],
                        [sym("set!"), sym("left"), [sym("-"), sym("left"), 1]]
                    ]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("left"), 0],
                    [
                        sym("let"),
                        [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48]]],
                        [sym("if"), [sym("=="), sym("w"), 0], [sym("break")]],
                        [
                            sym("let*"),
                            [
                                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96]],
                                [sym("id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48, sym("n")],
                            [
                                sym("if"),
                                [sym("=="), sym("n"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56, 0]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("id"), 0],
                                [
                                    sym("if"),
                                    [sym("=="), sym("id"), -1],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                        [sym("set!"), sym("wake"), sym("w")]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("slot"), sym("i64"), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72], 1], 0],
                                            [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 6, sym("wake")]],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_acr_uring_sqe",
                                                    sym("r"),
                                                    sym("tail"),
                                                    7,
                                                    -1,
                                                    [sym("xor"), sym("id"), -1],
                                                    sym("id")
                                                ],
                                                [sym("set!"), sym("tail"), [sym("+"), sym("tail"), 1]],
                                                [sym("set!"), sym("left"), [sym("-"), sym("left"), 1]],
                                                [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 4, sym("wake")]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]],
                                        [
                                            sym("token"),
                                            sym("i64"),
                                            [sym("call"), "rt_acr_uring_token_locked", sym("sb"), sym("r"), sym("fd")]
                                        ],
                                        [sym("inject"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160]]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104, sym("token")],
                                    [
                                        sym("call-void"),
                                        "rt_acr_uring_sqe",
                                        sym("r"),
                                        sym("tail"),
                                        6,
                                        sym("fd"),
                                        [sym("shl"), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24], 65535], 32],
                                        sym("token")
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("inject"), 0],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("r")],
                                            160,
                                            [sym("if"), [sym("=="), sym("inject"), 1], -1, [sym("-"), sym("inject"), 1]]
                                        ]
                                    ],
                                    [sym("set!"), sym("tail"), [sym("+"), sym("tail"), 1]],
                                    [sym("set!"), sym("left"), [sym("-"), sym("left"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("store-rel"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64]],
                    0,
                    [sym("trunc"), sym("i32"), sym("tail")]
                ],
                [
                    sym("ret"),
                    [sym("-"), sym("tail"), sym("tail0")],
                    sym("wake"),
                    [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48], 0], 0, 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_fail",
            [[sym("sb"), sym("i64")], [sym("r"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]], [sym("wake"), sym("i64"), 0]],
                [sym("call-void"), "rt_spin_lock", sym("sb")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48]]],
                    [
                        sym("while"),
                        [sym("!="), sym("w"), 0],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104], -1],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                    [sym("set!"), sym("wake"), sym("w")]
                                ]
                            ],
                            [sym("set!"), sym("w"), sym("n")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 144]]],
                    [
                        sym("while"),
                        [sym("!="), sym("w"), 0],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
                            [sym("set!"), sym("wake"), sym("w")],
                            [sym("set!"), sym("w"), sym("n")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56, 0],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0]]],
                    [
                        sym("while"),
                        [sym("!="), sym("w"), 0],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0]]],
                            [
                                sym("if"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112, 0],
                                    [
                                        sym("let"),
                                        [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), 1]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("rc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("rc")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                                [sym("set!"), sym("wake"), sym("w")]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32], 0],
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
                    32,
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104], 0],
                        0,
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96]],
                            0
                        ]
                    ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40, 0],
                [sym("call-void"), "rt_spin_unlock", sym("sb")],
                [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_entry",
            [[sym("sb"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40]],
                    [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0]],
                    [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8]],
                    [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                    [sym("sh"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 56]],
                    [sym("st"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64]],
                    [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96]],
                    [sym("ct"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104]],
                    [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 112]],
                    [sym("cm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 120]],
                    [sym("overflow"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 136]],
                    [sym("evbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024]]],
                    [sym("drain_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("arg"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("retry_ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("arm"), sym("i64"), 1],
                    [sym("retries"), sym("i64"), 0],
                    [sym("failed"), sym("i64"), 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("retry_ts")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("retry_ts")], 8, 1000000],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("arg")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("arg")], 8, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("arg")], 16, sym("ts")],
                [
                    sym("while"),
                    [sym("=="), sym("failed"), 0],
                    [
                        sym("let"),
                        [
                            [sym("wake"), sym("i64"), 0],
                            [sym("submit"), sym("i64"), 0],
                            [sym("more"), sym("i64"), 0],
                            [sym("next"), sym("i64"), 0]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("sb")],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("overflow")], 0],
                                [sym("trunc"), sym("i32"), 0]
                            ],
                            [sym("set!"), sym("failed"), 1]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("h"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ch")], 0]]
                                ],
                                [
                                    sym("t0"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("ct")], 0]]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("h"), sym("t0")], [sym("set!"), sym("retries"), 0]],
                            [
                                sym("while"),
                                [sym("and"), [sym("=="), sym("failed"), 0], [sym("!="), sym("h"), sym("t0")]],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("p"),
                                            sym("ptr"),
                                            [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("shl"), [sym("and"), sym("h"), sym("cm")], 4]]]
                                        ],
                                        [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0]],
                                        [sym("res"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("id"), 0],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("res"), 0],
                                            [sym("set!"), sym("failed"), 1],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("n"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("evbuf"), 64, 0, 0, 8]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("n"), 0],
                                                    [
                                                        sym("let-mv"),
                                                        [[sym("ready"), sym("i64")], [sym("info"), sym("i64")]],
                                                        [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("evbuf"), sym("n"), sym("wake")],
                                                        [sym("set!"), sym("wake"), sym("ready")],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), [sym("and"), sym("info"), 1], 0],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("rc"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("sys"),
                                                                            sym("read"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16],
                                                                            sym("drain_buf"),
                                                                            8
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("=="), sym("rc"), -4],
                                                                    [
                                                                        sym("set!"),
                                                                        sym("rc"),
                                                                        [
                                                                            sym("sys"),
                                                                            sym("read"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16],
                                                                            sym("drain_buf"),
                                                                            8
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym("<"), sym("n"), 0], [sym("!="), sym("n"), -4]],
                                                        [sym("set!"), sym("failed"), 1]
                                                    ]
                                                ],
                                                [sym("set!"), sym("arm"), 1]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("id"), 0],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("<"), sym("res"), 0], [sym("!="), sym("res"), -2], [sym("!="), sym("res"), -114]],
                                                [sym("set!"), sym("failed"), 1],
                                                [
                                                    sym("let"),
                                                    [[sym("slot"), sym("i64"), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]]],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("slot"), 0],
                                                        [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 2, sym("wake")]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("w"), sym("i64"), [sym("call"), "rt_acr_uring_find_locked", sym("whd"), sym("id")]]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("w"), 0],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("res"), 0],
                                                        [sym("set!"), sym("failed"), 1],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("res")],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                                            [sym("set!"), sym("wake"), sym("w")]
                                                        ]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("slot"),
                                                                sym("i64"),
                                                                [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), [sym("xor"), sym("id"), -1]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("slot"), 0],
                                                            [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 1, sym("wake")]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1], 4294967295]]
                            ],
                            [
                                sym("store-rel"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("ch")],
                                0,
                                [sym("trunc"), sym("i32"), sym("h")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("failed"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32], 0],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
                                            [sym("sample"), sym("i64"), [sym("if"), [sym("<"), sym("now"), 0], 9223372036854775807, sym("now")]]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("=="), 1, 1],
                                            [
                                                sym("let-mv"),
                                                [[sym("deadline"), sym("i64")], [sym("ready"), sym("i64")]],
                                                [sym("call"), "rt_acr_reactor_expire_locked", sym("sb"), sym("sample"), sym("wake")],
                                                [sym("set!"), sym("next"), sym("deadline")],
                                                [sym("set!"), sym("wake"), sym("ready")]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("=="), sym("next"), 0], [sym(">"), sym("next"), sym("sample")]],
                                                [sym("break")]
                                            ],
                                            [sym("call-void"), "rt_spin_unlock", sym("sb")],
                                            [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
                                            [sym("set!"), sym("wake"), 0],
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
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("st")], 0]]
                                        ],
                                        [
                                            sym("head"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("sh")], 0]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("head"), sym("tail")],
                                        [
                                            sym("if"),
                                            [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160], 0],
                                            [sym("set!"), sym("failed"), 1],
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
                                                        [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 160], 0],
                                                        1,
                                                        sym("backlog")
                                                    ]
                                                ],
                                                [sym("set!"), sym("arm"), 0]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("submit"), [sym("and"), [sym("-"), sym("tail"), sym("head")], 4294967295]],
                                            [sym("set!"), sym("more"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("sb")],
                        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
                        [
                            sym("if"),
                            [sym("=="), sym("failed"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("flags"), sym("i64"), 1],
                                    [sym("ap"), sym("i64"), 0],
                                    [sym("alen"), sym("i64"), 0],
                                    [sym("minc"), sym("i64"), [sym("if"), [sym("=="), sym("more"), 0], 1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("minc"), 0], [sym("!="), sym("next"), 0]],
                                    [
                                        sym("let"),
                                        [[sym("ns"), sym("i64"), [sym("-"), sym("next"), [sym("call"), "rt_w1s_now_ns"]]]],
                                        [
                                            sym("if"),
                                            [sym("<="), sym("ns"), 0],
                                            [sym("set!"), sym("minc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, [sym("sdiv"), sym("ns"), 1000000000]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, [sym("urem"), sym("ns"), 1000000000]],
                                                [sym("set!"), sym("flags"), 9],
                                                [sym("set!"), sym("ap"), sym("arg")],
                                                [sym("set!"), sym("alen"), 24]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), sym("minc"), 0],
                                        [sym("=="), sym("submit"), 0],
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
                                                        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 168]],
                                                        0
                                                    ]
                                                ],
                                                6
                                            ],
                                            0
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
                                        [sym("or"), [sym("=="), sym("rc"), -11], [sym("=="), sym("rc"), -16]],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("retries"), [sym("+"), sym("retries"), 1]],
                                            [
                                                sym("if"),
                                                [sym(">="), sym("retries"), 64],
                                                [sym("set!"), sym("failed"), 1],
                                                [sym("sys-void"), sym("nanosleep"), sym("retry_ts"), 0]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("retries"), 0],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("<"), sym("rc"), 0], [sym("!="), sym("rc"), -4], [sym("!="), sym("rc"), -62]],
                                                [sym("set!"), sym("failed"), 1]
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
    ]

# Return Alien-S v2 routines shared by the sharded reactor threads.
# local
def xa_acr_reactor_core_routines():
    return [
        [
            sym("routine"),
            "rt_acr_monotonic_ns",
            [[sym("unused"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">="), sym("now"), 0],
                        [sym("=="), [sym("sar"), [sym("shl"), sym("now"), 3], 3], sym("now")]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("now"), 3]]]
                ],
                [
                    sym("ret"),
                    [sym("call-rt"), "rt_u64_to_val", [sym("if"), [sym("<"), sym("now"), 0], 0, sym("now")]]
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
                    [sym("!="), sym("hp"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("h"),
                                sym("i64"),
                                [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0], 255]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("h"), 0],
                            [
                                sym("ret"),
                                [
                                    sym("+"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0],
                                    [sym("shl"), [sym("-"), sym("h"), 1], 7]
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
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nshards"]], 0]
                    ],
                    [
                        sym("base"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]], 0]
                    ]
                ],
                [sym("if"), [sym("or"), [sym("<="), sym("ns"), 0], [sym("=="), sym("base"), 0]], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("mask"), sym("i64"), [sym("-"), sym("ns"), 1]],
                        [sym("nfd"), sym("i64"), [sym("if"), [sym("<"), sym("fd"), 0], 0, sym("fd")]],
                        [
                            sym("idx"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("ns"), sym("mask")], 0],
                                [sym("and"), sym("nfd"), sym("mask")],
                                [sym("urem"), sym("nfd"), sym("ns")]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("+"), sym("base"), [sym("shl"), sym("idx"), 7]]]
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
            [sym("if"), [sym("or"), [sym("<"), sym("fd"), 0], [sym(">="), sym("fd"), 65536]], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), 0]],
                [sym("ret"), [sym("+"), [sym("+"), sym("tbl"), 16], [sym("shl"), sym("fd"), 6]]]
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
                [sym("=="), 1, 1],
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
            [sym("ret"), 0]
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
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("base"), 0],
                        [
                            sym(">"),
                            sym("want"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                        ]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64], 0],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40], 0]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]], 0],
                        0
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("let*"),
                    [
                        [sym("stp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]],
                        [
                            sym("st"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("stp")], 0]]
                        ],
                        [
                            sym("nsb"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("want"), 0],
                                [sym("call"), "rt_acr_reactor_default_shard", sym("fd")],
                                [sym("+"), sym("base"), [sym("shl"), [sym("-"), sym("want"), 1], 7]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 24], 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("want"), 0], [sym("<"), [sym("shr"), sym("cell"), 8], 1]],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0, [sym("+"), sym("cell"), 256]],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_acr_uring_forget_locked", sym("sp"), sym("fd")], 0],
                                [sym("ret"), 3]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("stp")],
                                0,
                                [sym("trunc"), sym("i32"), [sym("and"), sym("st"), -256]]
                            ],
                            [
                                sym("store-rel"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("stp")],
                                4,
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("+"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("stp")], 4]],
                                        1
                                    ]
                                ]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0, sym("want")],
                            [sym("ret"), 1]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("st"), 128], 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nws"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("want"), 0], [sym("<="), sym("nws"), 1]],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0, sym("want")],
                                    [sym("ret"), 1]
                                ]
                            ],
                            [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("hp")],
                                0,
                                [
                                    sym("+"),
                                    [
                                        sym("urem"),
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_home_rr"]], 0, 1],
                                        sym("nws")
                                    ],
                                    1
                                ]
                            ],
                            [sym("ret"), 2]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("want"), 0], [sym("<"), [sym("shr"), sym("cell"), 8], 1]],
                        [
                            sym("progn"),
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0, [sym("+"), sym("cell"), 256]],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("held"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("want"), 0],
                            [sym("progn"), [sym("call-void"), "rt_spin_lock", sym("nsb")], [sym("set!"), sym("held"), 1]],
                            [
                                sym("let-mv"),
                                [[sym("_seen"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("nsb")], 0, 0, 1],
                                [sym("if"), sym("ok"), [sym("set!"), sym("held"), 1]]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("held"), 0], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [sym("ev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("g1"), sym("i64"), [sym("and"), [sym("+"), [sym("shr"), sym("st"), 8], 1], 16777215]],
                                [sym("gen"), sym("i64"), [sym("if"), [sym("=="), sym("g1"), 0], 1, sym("g1")]],
                                [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nsb")], 8]]
                            ],
                            [
                                sym("call-void"),
                                "rt_acr_reactor_pack_ev",
                                sym("ev"),
                                2147491847,
                                [sym("or"), [sym("shl"), sym("gen"), 32], [sym("+"), sym("fd"), 1]]
                            ],
                            [
                                sym("let"),
                                [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev")]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("rc"), -17],
                                    [
                                        sym("set!"),
                                        sym("rc"),
                                        [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("rc"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("nsb")], [sym("ret"), 0]]
                                ]
                            ],
                            [
                                sym("call"),
                                "rt_acr_sys_epoll_ctl",
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8],
                                2,
                                sym("fd"),
                                0
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("stp")],
                                0,
                                [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("gen"), 8], [sym("and"), sym("st"), 255]]]
                            ]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0, sym("want")],
                        [sym("call-void"), "rt_spin_unlock", sym("nsb")],
                        [sym("ret"), 1]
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
                            [sym("!="), sym("persist"), 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0],
                            0
                        ]
                    ],
                    [sym("moves"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let*"),
                        [
                            [
                                sym("tag"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("hp"), 0],
                                    0,
                                    [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0], 255]
                                ]
                            ],
                            [
                                sym("shs"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("tag"), 0],
                                    0,
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                                ]
                            ],
                            [
                                sym("sp"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("tag"), 0],
                                    [sym("call"), "rt_acr_reactor_default_shard", sym("fd")],
                                    [sym("+"), sym("shs"), [sym("shl"), [sym("-"), sym("tag"), 1], 7]]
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
                                        [sym("=="), sym("hp"), 0],
                                        0,
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("and"), sym("cell"), 255], sym("tag")],
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64], sym("tag")]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("hp"), 0], [sym(">="), sym("moves"), 2], [sym("=="), sym("persist"), 0]],
                                        [sym("ret"), sym("sp")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("cw"), 0],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("workers"),
                                                    sym("i64"),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("=="), sym("tag"), 1],
                                                    [sym("!="), sym("workers"), 0],
                                                    [
                                                        sym("=="),
                                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0],
                                                        1
                                                    ],
                                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("workers")], 176], 0]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("rh"),
                                                            sym("i64"),
                                                            [sym("call"), "rt_acr_reactor_rehome", sym("sp"), sym("fd"), sym("hp"), sym("cell"), 0]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("rh"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_spin_unlock", sym("sp")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("rh"), 3],
                                                                [sym("call-void"), "rt_acr_uring_retire", sym("sp")],
                                                                [sym("set!"), sym("moves"), [sym("+"), sym("moves"), 1]]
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
                                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72], 1]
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
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0, sym("tag")]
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
                                            [sym("if"), [sym("=="), sym("rh"), 0], [sym("ret"), sym("sp")]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("rh"), 3],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_spin_unlock", sym("sp")],
                                                    [sym("call-void"), "rt_acr_uring_retire", sym("sp")],
                                                    [sym("continue")]
                                                ]
                                            ],
                                            [sym("set!"), sym("moves"), [sym("if"), [sym("=="), sym("rh"), 2], 2, [sym("+"), sym("moves"), 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("sp")]
                    ]
                ]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_pack_ev",
            [[sym("ev_ptr"), sym("i64")], [sym("ev_mask"), sym("i64")], [sym("data_val"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("ev_ptr")],
                0,
                [sym("trunc"), sym("i32"), sym("ev_mask")]
            ],
            [
                sym("if"),
                [sym("=="), [sym("arch-id")], 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_ptr")], 4, sym("data_val")],
                [
                    sym("progn"),
                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("ev_ptr")], 4, [sym("trunc"), sym("i32"), 0]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_ptr")], 8, sym("data_val")]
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
            [sym("if"), [sym("or"), [sym("<"), sym("fd"), 0], [sym(">="), sym("fd"), 65536]], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), 0]],
                [sym("ret"), [sym("+"), [sym("+"), sym("tbl"), 8], [sym("shl"), sym("fd"), 6]]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_heap_place",
            [[sym("hp"), sym("i64")], [sym("i"), sym("i64")], [sym("dl"), sym("i64")], [sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("e"), sym("i64"), [sym("+"), sym("hp"), [sym("shl"), sym("i"), 4]]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0, sym("dl")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 8, sym("w")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88, [sym("+"), sym("i"), 1]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_heap_up",
            [[sym("hp"), sym("i64")], [sym("i0"), sym("i64")], [sym("dl"), sym("i64")], [sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), sym("i0")]],
                [
                    sym("while"),
                    [sym(">"), sym("i"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("i64"), [sym("shr"), [sym("-"), sym("i"), 1], 1]],
                            [sym("pe"), sym("i64"), [sym("+"), sym("hp"), [sym("shl"), sym("p"), 4]]],
                            [sym("pdl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe")], 0]]
                        ],
                        [sym("if"), [sym("<="), sym("pdl"), sym("dl")], [sym("break")]],
                        [
                            sym("call-void"),
                            "rt_acr_reactor_heap_place",
                            sym("hp"),
                            sym("i"),
                            sym("pdl"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe")], 8]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), sym("i0")]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("c"), sym("i64"), [sym("+"), [sym("shl"), sym("i"), 1], 1]]],
                        [sym("if"), [sym(">="), sym("c"), sym("n")], [sym("break")]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cdl"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), sym("c"), 4]]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("+"), sym("c"), 1], sym("n")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("rdl"),
                                            sym("i64"),
                                            [
                                                sym("load"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), [sym("+"), sym("c"), 1], 4]]],
                                                0
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("rdl"), sym("cdl")],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]],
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
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), sym("c"), 4]]], 8]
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
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104]],
                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 112]],
                    [sym("hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("n"), sym("cap")],
                    [
                        sym("let"),
                        [[sym("ncap"), sym("i64"), [sym("if"), [sym("=="), sym("cap"), 0], 256, [sym("shl"), sym("cap"), 1]]]],
                        [sym("if"), [sym(">"), sym("ncap"), 268435456], [sym("ret"), -12]],
                        [
                            sym("let"),
                            [[sym("nb"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("ncap"), 4], 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("nb"), 0], [sym("u>"), sym("nb"), -4096]],
                                [sym("ret"), -12]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("n"), 0],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("nb")],
                                    [sym("i64->ptr"), sym("hp")],
                                    [sym("shl"), sym("n"), 4]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("hp"), 0],
                                [sym("sys-void"), sym("munmap"), sym("hp"), [sym("shl"), sym("cap"), 4]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96, sym("nb")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 112, sym("ncap")],
                            [sym("set!"), sym("hp"), sym("nb")]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104, [sym("+"), sym("n"), 1]],
                [
                    sym("call-void"),
                    "rt_acr_reactor_heap_up",
                    sym("hp"),
                    sym("n"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32],
                    sym("w")
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_heap_remove",
            [[sym("sb"), sym("i64")], [sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 88]],
                    [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104]],
                    [sym("hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88, 0],
                [sym("if"), [sym("or"), [sym("<="), sym("hi"), 0], [sym(">"), sym("hi"), sym("cnt")]], [sym("ret")]],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), [sym("-"), sym("hi"), 1], 4]]],
                            8
                        ],
                        sym("w")
                    ],
                    [sym("ret")]
                ],
                [
                    sym("let"),
                    [
                        [sym("i"), sym("i64"), [sym("-"), sym("hi"), 1]],
                        [sym("n"), sym("i64"), [sym("-"), sym("cnt"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 104, sym("n")],
                    [
                        sym("if"),
                        [sym("=="), sym("n"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("hint"),
                                    sym("i64"),
                                    [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64], 0], 32, 40]
                                ]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sb"), sym("hint")]], 0, 0]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("i"), sym("n")], [sym("ret")]],
                    [
                        sym("let*"),
                        [
                            [sym("le"), sym("i64"), [sym("+"), sym("hp"), [sym("shl"), sym("n"), 4]]],
                            [sym("ldl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("le")], 0]],
                            [sym("lw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("le")], 8]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("i"), 0],
                                [
                                    sym("<"),
                                    sym("ldl"),
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("hp"), [sym("shl"), [sym("shr"), [sym("-"), sym("i"), 1], 1], 4]]],
                                        0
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("old_hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, sym("old_hd")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8, 0],
                [
                    sym("if"),
                    [sym("!="), sym("old_hd"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old_hd")], 8, sym("w")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0, sym("w")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128, 0],
                [
                    sym("let"),
                    [
                        [
                            sym("wp"),
                            sym("i64"),
                            [sym("call"), "rt_acr_reactor_fdwt_ptr", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("wp"), 0],
                        [
                            sym("let"),
                            [[sym("fh"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120, sym("fh")],
                            [
                                sym("if"),
                                [sym("!="), sym("fh"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fh")], 128, sym("w")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0, sym("w")]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("sb"), sym("i64"), [sym("-"), sym("whd"), 24]],
                    [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("owner"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("cw"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("cw"), 0],
                                [
                                    sym("=="),
                                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72], 1],
                                    sym("owner")
                                ]
                            ],
                            [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("sb")],
                                32,
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32], 1]
                            ],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32, 1]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 88], 0],
                [sym("call-void"), "rt_acr_reactor_heap_remove", [sym("-"), sym("whd"), 24], sym("w")]
            ],
            [
                sym("let"),
                [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0]],
                    [sym("prv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8]],
                    [
                        sym("wp"),
                        sym("i64"),
                        [sym("call"), "rt_acr_reactor_fdwt_ptr", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("prv"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prv")], 0, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0, sym("nxt")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("nxt"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], 8, sym("prv")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("wp"), 0],
                    [
                        sym("let"),
                        [
                            [sym("fn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120]],
                            [sym("fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 128]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("fp"), 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 120, sym("fn")],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0], sym("w")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0, sym("fn")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("fn"), 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fn")], 128, sym("fp")]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128, 0],
                [
                    sym("let"),
                    [[sym("sb"), sym("i64"), [sym("-"), sym("whd"), 24]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64], 0],
                        [
                            sym("let"),
                            [
                                [sym("ring"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48]],
                                [
                                    sym("remaining"),
                                    sym("i64"),
                                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32], 1]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("ring"), 0],
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ring")], 280], sym("w")]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ring")], 280, sym("nxt")]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("remaining"), 0],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80, 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32, sym("remaining")]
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
                    [sym("=="), sym("wp"), 0],
                    [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0], 0]
                ],
                [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0], 120]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_rearm_or_del_locked",
            [[sym("whd"), sym("i64")], [sym("epfd"), sym("i64")], [sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("c0"), sym("i64")], [sym("noff"), sym("i64")]],
                [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
                [
                    sym("let"),
                    [[sym("cur"), sym("i64"), sym("c0")], [sym("mask"), sym("i64"), 0], [sym("rep"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("fd")],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112], 0]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("set!"),
                                    sym("mask"),
                                    [sym("or"), sym("mask"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                ],
                                [sym("if"), [sym("=="), sym("rep"), 0], [sym("set!"), sym("rep"), sym("cur")]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("noff")]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("rep"), 0],
                        [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 2, sym("fd"), 0],
                        [
                            sym("let"),
                            [[sym("ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                            [
                                sym("call-void"),
                                "rt_acr_reactor_pack_ev",
                                sym("ev_i"),
                                [sym("or"), sym("mask"), 1073741824],
                                [
                                    sym("or"),
                                    [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rep")], 136], 32],
                                    [sym("+"), sym("fd"), 1]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc"),
                                        sym("i64"),
                                        [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev_i")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("rc"), -2],
                                    [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev_i")]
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
            [sym("if"), [sym("or"), [sym("<"), sym("fd"), 0], [sym(">="), sym("fd"), 65536]], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), 0]],
                [sym("ret"), [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6]]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_fdep_ptr",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("or"), [sym("<"), sym("fd"), 0], [sym(">="), sym("fd"), 65536]], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), 0]],
                [sym("ret"), [sym("+"), [sym("+"), sym("tbl"), 4], [sym("shl"), sym("fd"), 6]]]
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
                [sym("if"), [sym("=="), sym("sp"), 0], [sym("ret"), 0]],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [
                                sym("and"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]],
                                128
                            ],
                            0
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_wake_list",
            [[sym("wake_head"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("wake_head")]],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40]]
                        ],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208, 1],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56, 1],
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
            [sym("if"), [sym("=="), sym("dl"), 0], [sym("ret"), -1]],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("now"), 0], [sym("<="), sym("dl"), sym("now")]],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [[sym("d"), sym("i64"), [sym("-"), sym("dl"), sym("now")]]],
                [sym("ret"), [sym("if"), [sym(">="), sym("d"), 1000000000], 1000000000, sym("d")]]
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
                        [sym("<="), sym("ns"), 0],
                        [sym("tailcall"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64, sym("ns"), 0, 8]
                    ],
                    [
                        sym("tailcall"),
                        "rt_acr_sys_epoll_pwait",
                        sym("epfd"),
                        sym("buf"),
                        64,
                        [sym("sdiv"), [sym("+"), sym("ns"), 999999], 1000000],
                        0,
                        8
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [sym("<="), sym("ns"), 0],
                        [sym("tailcall"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64, sym("ns"), 0, 8]
                    ],
                    [
                        sym("let"),
                        [[sym("disabled"), sym("i64"), [sym("sym-addr"), "acr_reactor_no_pwait2"]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("disabled")], 0], 0],
                            [
                                sym("let"),
                                [[sym("sec"), sym("i64"), [sym("if"), [sym(">="), sym("ns"), 1000000000], 1, 0]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, sym("sec")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("ts")],
                                    8,
                                    [sym("-"), sym("ns"), [sym("*"), sym("sec"), 1000000000]]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("rc"),
                                            sym("i64"),
                                            [sym("call"), "rt_acr_sys_epoll_pwait2", sym("epfd"), sym("buf"), 64, sym("ts"), 0, 8]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("rc"), -38], [sym("!="), sym("rc"), -1], [sym("!="), sym("rc"), -13]],
                                        [sym("ret"), sym("rc")]
                                    ],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("disabled")], 0, 1]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_acr_sys_epoll_pwait",
                        sym("epfd"),
                        sym("buf"),
                        64,
                        [sym("sdiv"), [sym("+"), sym("ns"), 999999], 1000000],
                        0,
                        8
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("shs"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("shs"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [
                            sym("nsh"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("sid"), 0], [sym(">="), sym("sid"), sym("nsh")]],
                        [sym("ret")]
                    ],
                    [
                        sym("let"),
                        [[sym("sh"), sym("i64"), [sym("+"), sym("shs"), [sym("shl"), sym("sid"), 7]]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("<="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32], 0],
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 48], 0]
                            ],
                            [sym("ret")]
                        ],
                        [
                            sym("let"),
                            [[sym("held"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("=="), sym("held"), 0],
                                [
                                    sym("let-mv"),
                                    [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sh")], 88, 0, 1],
                                    [
                                        sym("if"),
                                        sym("ok"),
                                        [sym("set!"), sym("held"), 1],
                                        [sym("if"), [sym("=="), sym("blocking"), 0], [sym("ret")], [sym("spin-hint")]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("first_act"), sym("i64"), 0],
                                [sym("ndl"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 40]],
                                [
                                    sym("now"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("!="), sym("ndl"), 0],
                                            [sym("and"), [sym("!="), sym("blocking"), 0], [sym(">"), sym("timer_dl"), 0]]
                                        ],
                                        [sym("call"), "rt_w1s_now_ns"],
                                        0
                                    ]
                                ],
                                [sym("ns"), sym("i64"), 0],
                                [sym("do_wait"), sym("i64"), 1]
                            ],
                            [
                                sym("while"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("ndl"), 0],
                                    [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("ndl")]]
                                ],
                                [sym("call-void"), "rt_spin_lock", sym("sh")],
                                [
                                    sym("let-mv"),
                                    [[sym("next"), sym("i64")], [sym("wake"), sym("i64")]],
                                    [
                                        sym("call"),
                                        "rt_acr_reactor_expire_locked",
                                        sym("sh"),
                                        [sym("if"), [sym("<"), sym("now"), 0], 9223372036854775807, sym("now")],
                                        0
                                    ],
                                    [sym("call-void"), "rt_spin_unlock", sym("sh")],
                                    [sym("set!"), sym("ndl"), sym("next")],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("wake"), 0],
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
                                                        [sym("if"), [sym("=="), sym("first_act"), 0], sym("take_first"), 0]
                                                    ]
                                                ]
                                            ],
                                            [sym("if"), [sym("!="), sym("first"), 0], [sym("set!"), sym("first_act"), sym("first")]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("first_act"), 0],
                                    [sym("!="), sym("do_wait"), 0],
                                    [sym("!="), sym("blocking"), 0]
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
                                                    [sym(">"), sym("timer_dl"), 0],
                                                    [sym("or"), [sym("=="), sym("ndl"), 0], [sym("<"), sym("timer_dl"), sym("ndl")]]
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
                                        72,
                                        [
                                            sym("if"),
                                            [sym("<"), sym("ns"), 0],
                                            0,
                                            [sym("+"), sym("now"), [sym("*"), [sym("sdiv"), [sym("+"), sym("ns"), 999999], 1000000], 1000000]]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("ndl2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 40]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("ndl2"), 0],
                                                [sym("or"), [sym("=="), sym("early"), 0], [sym("<"), sym("ndl2"), sym("early")]]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("if"), [sym("=="), sym("now"), 0], [sym("set!"), sym("now"), [sym("call"), "rt_w1s_now_ns"]]],
                                                [sym("set!"), sym("ns"), [sym("call"), "rt_acr_reactor_timeout_ns", sym("ndl2"), sym("now")]],
                                                [
                                                    sym("xchg"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sh")],
                                                    72,
                                                    [sym("+"), sym("now"), [sym("*"), [sym("sdiv"), [sym("+"), sym("ns"), 999999], 1000000], 1000000]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 176], 2],
                                        [sym("set!"), sym("do_wait"), 0]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("ring"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sh")], 48]]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("ring"), 0],
                                        [sym("=="), sym("first_act"), 0],
                                        [sym("!="), sym("do_wait"), 0]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("own"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("sid"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]],
                                                    1,
                                                    0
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
                                            [sym("!="), sym("wake"), 0],
                                            [
                                                sym("set!"),
                                                sym("first_act"),
                                                [sym("call"), "rt_acr_wake_batch_on_worker", sym("w"), sym("wake"), sym("take_first")]
                                            ]
                                        ],
                                        [sym("set!"), sym("do_wait"), 0]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("first_act"), 0], [sym("!="), sym("do_wait"), 0]],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ev_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024]]],
                                        [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                        [
                                            sym("n"),
                                            sym("i64"),
                                            [
                                                sym("call"),
                                                "rt_acr_reactor_epoll_wait",
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sh")], 8],
                                                sym("ev_buf"),
                                                sym("ns"),
                                                sym("ts")
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("n"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_spin_lock", sym("sh")],
                                            [
                                                sym("let-mv"),
                                                [[sym("wake"), sym("i64")], [sym("info"), sym("i64")]],
                                                [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sh"), sym("ev_buf"), sym("n"), 0],
                                                [sym("call-void"), "rt_spin_unlock", sym("sh")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("!="), [sym("and"), sym("info"), 1], 0],
                                                        [sym("=="), sym("sid"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                                            [sym("evfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sh")], 16]]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("evfd"), sym("buf"), 8]]],
                                                            [
                                                                sym("while"),
                                                                [sym("=="), sym("rc"), -4],
                                                                [sym("set!"), sym("rc"), [sym("sys"), sym("read"), sym("evfd"), sym("buf"), 8]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("wake"), 0],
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
                                [sym("!="), sym("blocking"), 0],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sh")], 72, 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sh")], 88, 0],
                            [
                                sym("if"),
                                [sym("!="), sym("out_act"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_act")], 0, sym("first_act")]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                "rt_acr_reactor_poll_shard_ex",
                sym("w"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72],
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
                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48], 125440],
                            [sym("shl"), [sym("and"), sym("sid"), 63], 4]
                        ]
                    ],
                    [sym("tk"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("own")], 144]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0]],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0, sym("tk")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8, 0],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
                        [sym("t0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("t0"), 0],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("snap")],
                                8,
                                [sym("if"), [sym("<="), sym("now"), 0], 1, sym("now")]
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("now"), sym("t0")],
                                [sym(">="), [sym("-"), sym("now"), sym("t0")], 200000]
                            ],
                            1,
                            0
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("shs"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ],
                    [
                        sym("nsh"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                    ],
                    [
                        sym("warr"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                    ],
                    [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("shs"), 0],
                        [sym("<="), sym("nsh"), 1],
                        [sym("=="), sym("warr"), 0],
                        [sym("<="), sym("nw"), 1]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("let"),
                    [
                        [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]],
                        [sym("lim"), sym("i64"), [sym("if"), [sym("<"), sym("nsh"), sym("nw")], sym("nsh"), sym("nw")]],
                        [sym("now_p"), sym("i64"), 0],
                        [sym("sid"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("sid"), sym("lim")],
                        [
                            sym("if"),
                            [sym("!="), sym("sid"), sym("wid")],
                            [
                                sym("let"),
                                [[sym("sh"), sym("i64"), [sym("+"), sym("shs"), [sym("shl"), sym("sid"), 7]]]],
                                [
                                    sym("if"),
                                    [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32], 0],
                                    [
                                        sym("let"),
                                        [[sym("own"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("sid"), 192]]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("own")], 176], 2],
                                                [sym("!="), [sym("call"), "rt_acr_reactor_peer_stalled", sym("w"), sym("sid"), sym("own")], 0]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_acr_reactor_poll_shard_ex",
                                                    sym("w"),
                                                    sym("sid"),
                                                    0,
                                                    0,
                                                    sym("take_first"),
                                                    sym("out_act")
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("!="), sym("out_act"), 0],
                                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("out_act")], 0], 0]
                                                    ],
                                                    [sym("ret")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("out_dl"), 0],
                                                [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32], 0],
                                                [
                                                    sym("or"),
                                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("own")], 176], 2],
                                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 80], 0]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("now_p"), 0],
                                                    [sym("set!"), sym("now_p"), [sym("call"), "rt_w1s_now_ns"]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("now_p"), 0],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("sdl"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 40]],
                                                            [sym("cap_dl"), sym("i64"), [sym("+"), sym("now_p"), 2000000]],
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
                                                            [sym("cur_d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("out_dl")], 0]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), [sym("=="), sym("cur_d"), 0], [sym("<"), sym("want"), sym("cur_d")]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_dl")], 0, sym("want")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("sid"), [sym("+"), sym("sid"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_del_fd",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let*"),
                [
                    [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_lock_home", sym("fd")]],
                    [sym("epfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8]]
                ],
                [
                    sym("let"),
                    [
                        [sym("rlk"), sym("i64"), sym("sp")],
                        [sym("whd"), sym("i64"), [sym("+"), sym("sp"), 24]],
                        [sym("wake_head"), sym("i64"), 0],
                        [
                            sym("ring"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64], 0],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48]
                            ]
                        ],
                        [
                            sym("retire"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 64], 0],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48], 0]
                                ],
                                [sym("call"), "rt_acr_uring_forget_locked", sym("sp"), sym("fd")],
                                0
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("retire"), 0], [sym("!="), sym("ring"), 0]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ring")], 392], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ring")], 232], 0],
                                [sym("!="), [sym("call"), "rt_acr_uring_local_p", sym("sp")], 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sp"), sym("ring")], 0],
                                [sym("set!"), sym("retire"), 1]
                            ]
                        ]
                    ],
                    [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 2, sym("fd"), 0],
                    [
                        sym("let"),
                        [[sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]],
                        [
                            sym("if"),
                            [sym("!="), sym("sp"), 0],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("sp")],
                                0,
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("and"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]],
                                        -256
                                    ]
                                ]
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
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("nxt"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("noff")]], 0]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("fd")],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112], 1],
                                                [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sp"), sym("cur"), -9],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48, -9],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("wake_head")],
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
                            [sym("!="), sym("hp"), 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0, 0]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("rlk")],
                    [sym("if"), [sym("!="), sym("retire"), 0], [sym("call-void"), "rt_acr_uring_retire", sym("sp")]],
                    [
                        sym("if"),
                        [sym("!="), sym("wake_head"), 0],
                        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_cancel_where",
            [[sym("off"), sym("i64")], [sym("key"), sym("i64")], [sym("res"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [
                        sym("ns"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nshards"]], 0]
                    ],
                    [
                        sym("base"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]], 0]
                    ],
                    [sym("si"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("ns"), 0], [sym("!="), sym("base"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("si"), sym("ns")],
                        [
                            sym("let*"),
                            [
                                [sym("sb"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("si"), 7]]],
                                [sym("rlk"), sym("i64"), sym("sb")],
                                [sym("epfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8]],
                                [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                                [sym("wake_head"), sym("i64"), 0]
                            ],
                            [sym("call-void"), "rt_spin_lock", sym("rlk")],
                            [
                                sym("let"),
                                [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0]]],
                                [
                                    sym("while"),
                                    [sym("!="), sym("cur"), 0],
                                    [
                                        sym("let"),
                                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [
                                                    sym("=="),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("off")]], 0],
                                                    sym("key")
                                                ],
                                                [
                                                    sym("and"),
                                                    [sym("=="), sym("off"), 64],
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 80], sym("key")]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("wfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]]],
                                                [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112], 0],
                                                    [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sb"), sym("cur"), sym("res")],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym("=="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("wfd")], 0],
                                                            [sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("wfd")]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48, sym("res")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("wake_head")],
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
                                [sym("!="), sym("wake_head"), 0],
                                [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
                            ]
                        ],
                        [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("wshs"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ],
                    [
                        sym("nwsh"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("wshs"), 0], [sym(">"), sym("nwsh"), 0]],
                    [
                        sym("let"),
                        [[sym("ws"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("ws"), sym("nwsh")],
                            [
                                sym("let"),
                                [
                                    [sym("sh"), sym("i64"), [sym("+"), sym("wshs"), [sym("shl"), sym("ws"), 7]]],
                                    [sym("wh2"), sym("i64"), 0],
                                    [sym("retire"), sym("i64"), 0]
                                ],
                                [sym("call-void"), "rt_spin_lock", sym("sh")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("swhd"), sym("i64"), [sym("+"), sym("sh"), 24]],
                                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("swhd")], 0]]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("cur"), 0],
                                        [
                                            sym("let"),
                                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                            [
                                                sym("if"),
                                                [
                                                    sym("or"),
                                                    [
                                                        sym("=="),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("off")]], 0],
                                                        sym("key")
                                                    ],
                                                    [
                                                        sym("and"),
                                                        [sym("=="), sym("off"), 64],
                                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 80], sym("key")]
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("swhd"), sym("cur")],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112], 2],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                                                [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [sym("=="), sym("off"), 40],
                                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8], 0]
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
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48, sym("res")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("wh2")],
                                                    [sym("set!"), sym("wh2"), sym("cur")]
                                                ]
                                            ],
                                            [sym("set!"), sym("cur"), sym("nxt")]
                                        ]
                                    ]
                                ],
                                [sym("call-void"), "rt_spin_unlock", sym("sh")],
                                [sym("if"), [sym("!="), sym("retire"), 0], [sym("call-void"), "rt_acr_uring_retire", sym("sh")]],
                                [sym("if"), [sym("!="), sym("wh2"), 0], [sym("call-void"), "rt_acr_reactor_wake_list", sym("wh2")]]
                            ],
                            [sym("set!"), sym("ws"), [sym("+"), sym("ws"), 1]]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), sym("close_key"), 0],
                [sym("call-void"), "rt_acr_reactor_cancel_where", 64, sym("close_key"), -9]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_cancel_key_fd",
            [[sym("close_key"), sym("i64")], [sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("close_key"), 0], [sym("ret")]],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]]],
                [
                    sym("if"),
                    [sym("=="), sym("wp"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_reactor_cancel_where", 64, sym("close_key"), -9],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sp"), sym("i64"), [sym("call"), "rt_acr_reactor_lock_home", sym("fd")]],
                        [sym("rlk"), sym("i64"), sym("sp")],
                        [sym("epfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8]],
                        [sym("whd"), sym("i64"), [sym("+"), sym("sp"), 24]],
                        [sym("wake_head"), sym("i64"), 0],
                        [sym("hit"), sym("i64"), 0],
                        [sym("cur"), sym("i64"), 0]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0]],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 120]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 64], sym("close_key")],
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 80], sym("close_key")]
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112], 2],
                                        [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sp"), sym("cur")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112], 1],
                                        [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sp"), sym("cur"), -9],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48, -9],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("wake_head")],
                                            [sym("set!"), sym("wake_head"), sym("cur")],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112], 0],
                                                [sym("set!"), sym("hit"), 1]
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
                            [sym("!="), sym("hit"), 0],
                            [sym("=="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0]
                        ],
                        [sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("fd")]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("rlk")],
                    [
                        sym("if"),
                        [sym("!="), sym("wake_head"), 0],
                        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
                    ],
                    [sym("fence")],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_k2n"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_acr_reactor_cancel_where", 64, sym("close_key"), -9]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_cancel_actor",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), sym("act"), 0],
                [sym("call-void"), "rt_acr_reactor_cancel_where", 40, sym("act"), -4]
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
                [sym("=="), 1, 1],
                [sym("call-void"), "rt_spin_lock", sym("sb")],
                [
                    sym("let-mv"),
                    [[sym("next"), sym("i64")], [sym("wake"), sym("i64")]],
                    [sym("call"), "rt_acr_reactor_expire_locked", sym("sb"), sym("now"), 0],
                    [sym("call-void"), "rt_spin_unlock", sym("sb")],
                    [
                        sym("if"),
                        [sym("!="), sym("wake"), 0],
                        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("next"), 0], [sym(">"), sym("next"), sym("now")]],
                        [sym("ret"), sym("next")]
                    ]
                ]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_cache_edge_locked",
            [[sym("sp"), sym("i64")], [sym("rev"), sym("i64")], [sym("taken"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("rev"), 8219], 0],
                [
                    sym("let"),
                    [
                        [
                            sym("e1"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 4]]
                        ]
                    ],
                    [
                        sym("store-rel"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("sp")],
                        4,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [
                                sym("or"),
                                [sym("or"), [sym("and"), [sym("+"), sym("e1"), 1], 2147483647], [sym("and"), sym("e1"), 2147483648]],
                                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 8218], 0], 2147483648, 0]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("sp")],
                0,
                [
                    sym("trunc"),
                    sym("i32"),
                    [
                        sym("or"),
                        [
                            sym("or"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]],
                            [sym("if"), [sym("=="), sym("taken"), 0], [sym("and"), sym("rev"), 24], 0]
                        ],
                        [sym("and"), [sym("and"), sym("rev"), 5], [sym("xor"), sym("taken"), -1]]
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
                    [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8]],
                    [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                    [sym("stride"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 12, 16]],
                    [sym("data_off"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 4, 8]],
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0]
                    ],
                    [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64]],
                    [sym("w_ready"), sym("i64"), sym("wake0")],
                    [sym("drain"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0]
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
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0]],
                                    4294967295
                                ]
                            ],
                            [sym("dat"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("data_off")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("dat"), 0],
                            [sym("set!"), sym("drain"), 1],
                            [
                                sym("let*"),
                                [
                                    [sym("wfd"), sym("i64"), [sym("-"), [sym("and"), sym("dat"), 4294967295], 1]],
                                    [
                                        sym("slot"),
                                        sym("i64"),
                                        [sym("if"), [sym("u<"), sym("wfd"), 65536], [sym("+"), sym("tbl"), [sym("shl"), sym("wfd"), 6]], 0]
                                    ],
                                    [
                                        sym("tag"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("slot"), 0],
                                            0,
                                            [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 16], 255]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">"), sym("dat"), 0],
                                        [sym(">="), sym("wfd"), 0],
                                        [sym("=="), sym("tag"), sym("owner")]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("egen"), sym("i64"), [sym("shr"), sym("dat"), 32]],
                                            [sym("sp"), sym("i64"), sym("slot")],
                                            [
                                                sym("st"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("sp"), 0],
                                                    0,
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]]
                                                ]
                                            ],
                                            [sym("et"), sym("i64"), [sym("and"), sym("st"), 128]],
                                            [sym("taken"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("if"),
                                                [sym("!="), sym("et"), 0],
                                                [sym("=="), sym("egen"), [sym("shr"), sym("st"), 8]],
                                                [sym(">="), sym("egen"), 1073741824]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("c2"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("slot"), 0],
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("whd")], 0],
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8]
                                                        ]
                                                    ],
                                                    [sym("noff"), sym("i64"), [sym("if"), [sym("=="), sym("slot"), 0], 0, 120]]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("matched"), sym("i64"), 0]],
                                                    [
                                                        sym("while"),
                                                        [sym("!="), sym("c2"), 0],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("n2"),
                                                                    sym("i64"),
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("c2"), sym("noff")]], 0]
                                                                ]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 16], sym("wfd")],
                                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 112], 0],
                                                                    [
                                                                        sym("or"),
                                                                        [sym("!="), sym("et"), 0],
                                                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 136], sym("egen")]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("em"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c2")], 24]]],
                                                                    [sym("set!"), sym("matched"), 1],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("or"),
                                                                            [sym("!="), [sym("and"), sym("em"), sym("rev")], 0],
                                                                            [sym("!="), [sym("and"), sym("rev"), 24], 0],
                                                                            [
                                                                                sym("and"),
                                                                                [sym("!="), [sym("and"), sym("em"), 1], 0],
                                                                                [sym("!="), [sym("and"), sym("rev"), 8192], 0]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("set!"), sym("taken"), [sym("or"), sym("taken"), sym("em")]],
                                                                            [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("c2")],
                                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c2")], 48, sym("rev")],
                                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c2")], 0, sym("w_ready")],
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
                                                        [sym("and"), [sym("!="), sym("et"), 0], [sym("!="), [sym("and"), sym("rev"), 8219], 0]],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [sym("epp"), sym("i64"), [sym("+"), sym("slot"), 4]],
                                                                [
                                                                    sym("e1"),
                                                                    sym("i64"),
                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0]]
                                                                ]
                                                            ],
                                                            [
                                                                sym("store-rel"),
                                                                sym("i32"),
                                                                [sym("i64->ptr"), sym("epp")],
                                                                0,
                                                                [
                                                                    sym("trunc"),
                                                                    sym("i32"),
                                                                    [
                                                                        sym("or"),
                                                                        [sym("or"), [sym("and"), [sym("+"), sym("e1"), 1], 2147483647], [sym("and"), sym("e1"), 2147483648]],
                                                                        [sym("if"), [sym("!="), [sym("and"), sym("rev"), 8218], 0], 2147483648, 0]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("et"), 0],
                                                        [
                                                            sym("store"),
                                                            sym("i32"),
                                                            [sym("i64->ptr"), sym("sp")],
                                                            0,
                                                            [
                                                                sym("trunc"),
                                                                sym("i32"),
                                                                [
                                                                    sym("or"),
                                                                    [sym("or"), sym("st"), [sym("if"), [sym("=="), sym("taken"), 0], [sym("and"), sym("rev"), 24], 0]],
                                                                    [sym("and"), [sym("and"), sym("rev"), 5], [sym("xor"), sym("taken"), -1]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("matched"), 0],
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
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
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
                [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("ev_buf"), sym("n"), 0],
                [sym("call-void"), "rt_spin_unlock", sym("sb")],
                [
                    sym("if"),
                    [sym("!="), sym("wake"), 0],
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("evfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16]],
                    [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8]],
                    [sym("ev_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024]]],
                    [sym("drain_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("need_drain"), sym("i64"), 0],
                    [sym("spin"), sym("i64"), 0],
                    [
                        sym("rspin"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_rspin"]], 0]
                    ]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("!="), sym("need_drain"), 0],
                        [
                            sym("progn"),
                            [
                                sym("let"),
                                [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("evfd"), sym("drain_buf"), 8]]],
                                [
                                    sym("while"),
                                    [sym("=="), sym("rc"), -4],
                                    [sym("set!"), sym("rc"), [sym("sys"), sym("read"), sym("evfd"), sym("drain_buf"), 8]]
                                ]
                            ],
                            [sym("set!"), sym("need_drain"), 0]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("next"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32]],
                            [
                                sym("now"),
                                sym("i64"),
                                [sym("if"), [sym("=="), sym("next"), 0], 0, [sym("call"), "rt_w1s_now_ns"]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("next"), 0],
                                [sym("or"), [sym("<"), sym("now"), 0], [sym("<="), sym("next"), sym("now")]]
                            ],
                            [
                                sym("set!"),
                                sym("next"),
                                [
                                    sym("call"),
                                    "rt_acr_reactor_expire",
                                    sym("sb"),
                                    [sym("if"), [sym("<"), sym("now"), 0], 9223372036854775807, sym("now")]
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
                                        [sym(">"), sym("spin"), 0],
                                        0,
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
                                [sym("and"), [sym("<"), sym("n"), 0], [sym("!="), sym("n"), -4]],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                                    [sym("sys-void"), sym("nanosleep"), sym("ts"), 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("n"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("set!"),
                                        sym("need_drain"),
                                        [sym("and"), [sym("call"), "rt_acr_reactor_dispatch", sym("sb"), sym("ev_buf"), sym("n")], 1]
                                    ],
                                    [sym("set!"), sym("spin"), sym("rspin")]
                                ],
                                [sym("if"), [sym(">"), sym("spin"), 0], [sym("set!"), sym("spin"), [sym("-"), sym("spin"), 1]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_ensure",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                    0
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
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                        0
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
                                19,
                                0,
                                0,
                                1
                            ]
                        ],
                        [
                            sym("explicit_n"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_reactors"]],
                                19,
                                0,
                                1,
                                16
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
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0],
                                        0
                                    ],
                                    [sym("!="), [sym("call"), "rt_acr_parse_sim_seed"], 0]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("inline_ring"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("uring_req"), 0],
                                    [sym("=="), sym("explicit_n"), 0],
                                    [sym("=="), sym("sim_on"), 0]
                                ],
                                [sym("call"), "rt_acr_uring_choose_mode"],
                                0
                            ]
                        ],
                        [
                            sym("nshards"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("explicit_n"), 0],
                                sym("explicit_n"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("uring_req"), 0], [sym("=="), sym("inline_ring"), 0]],
                                    4,
                                    1
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("shards"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("shards"), 0], [sym("u>"), sym("shards"), -4096]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("fst"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4194304, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("fst"), 0], [sym("u>"), sym("fst"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("shards"), 4096],
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]],
                                0,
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
                                            23,
                                            0,
                                            0,
                                            4096
                                        ]
                                    ]
                                ],
                                [
                                    sym("store-rel"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_rspin"]],
                                    0,
                                    sym("rspin_n")
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("si"), sym("i64"), 0], [sym("ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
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
                                                    [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7]]],
                                                    [sym("epfd"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("<"), sym("epfd"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                                        [sym("ret")]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8, sym("epfd")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16, -1]
                                            ]
                                        ],
                                        [
                                            sym("portable"),
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7]]],
                                                    [sym("epfd"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("<"), sym("epfd"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                                        [sym("ret")]
                                                    ]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("evfd"), sym("i64"), [sym("call"), "rt_acr_sys_eventfd2", 0, 526336]]],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("evfd"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("epfd")],
                                                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                                            [sym("ret")]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_acr_reactor_pack_ev", sym("ev_i"), 1, 0],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("evfd"), sym("ev_i")], 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("evfd")],
                                                            [sym("sys-void"), sym("close"), sym("epfd")],
                                                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                                            [sym("ret")]
                                                        ]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8, sym("epfd")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16, sym("evfd")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                                ],
                                [
                                    sym("impl"),
                                    [sym("apple"), [sym("progn")]],
                                    [sym("android"), [sym("progn")]],
                                    [
                                        sym("portable"),
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("uring_req"), 0], [sym("=="), sym("inline_ring"), 0]],
                                            [sym("call-void"), "rt_acr_uring_init_shards", sym("shards"), sym("nshards")]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("si"), 0],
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
                                                    [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7]]],
                                                    [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tc"), 0],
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
                                                        0
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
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
                                                    [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7]]],
                                                    [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tc"), 0],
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
                                                        0
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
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
                                                    [sym("sb"), sym("i64"), [sym("+"), sym("shards"), [sym("shl"), sym("si"), 7]]],
                                                    [sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                                        [sym("ret")]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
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
                                                            [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 65536], 0, 0, 0]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("tc"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_reactor_init_err"]],
                                                            [sym("ret")]
                                                        ]
                                                    ],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("ring"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40]],
                                                            [
                                                                sym("entry"),
                                                                sym("i64"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("ring"), 0],
                                                                    [sym("sym-addr"), "rt_acr_reactor_entry"],
                                                                    [sym("sym-addr"), "rt_acr_uring_entry"]
                                                                ]
                                                            ],
                                                            [
                                                                sym("tid"),
                                                                sym("i64"),
                                                                [sym("call"), "rt_clone_thread", sym("entry"), sym("sb"), [sym("+"), sym("stk"), 524272], sym("tc")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<"), sym("tid"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("if"), [sym("!="), sym("ring"), 0], [sym("call-void"), "rt_acr_uring_dispose", sym("ring")]],
                                                                [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                                [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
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
                                    [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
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
                                                [sym("=="), sym("sim_on"), 0],
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("shards")], 40], 0]
                                            ],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("nw0"),
                                                        sym("i64"),
                                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0]
                                                    ],
                                                    [
                                                        sym("ncpu_r"),
                                                        sym("i64"),
                                                        [sym("if"), [sym(">"), sym("nw0"), 0], sym("nw0"), [sym("call"), "rt_w2p_count_online_cpus"]]
                                                    ],
                                                    [
                                                        sym("def_wr"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("ncpu_r"), 0],
                                                            1,
                                                            [sym("if"), [sym(">"), sym("ncpu_r"), 4], 4, sym("ncpu_r")]
                                                        ]
                                                    ],
                                                    [
                                                        sym("nw_sh"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [sym(">"), sym("nw0"), 0],
                                                            sym("nw0"),
                                                            [
                                                                sym("call"),
                                                                "rt_acr_parse_env_u64",
                                                                [sym("val->i64"), [sym("data"), "acr_d_r_env_workers"]],
                                                                18,
                                                                sym("def_wr"),
                                                                1,
                                                                64
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("wbytes"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nw_sh"), 7], 4095], -4096]],
                                                    [sym("wshs"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("wbytes"), 3, 34, -1, 0]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">"), sym("wshs"), 0], [sym("u<="), sym("wshs"), -4096]],
                                                    [
                                                        sym("let"),
                                                        [[sym("wi"), sym("i64"), 0], [sym("ok_w"), sym("i64"), 1]],
                                                        [
                                                            sym("while"),
                                                            [sym("<"), sym("wi"), sym("nw_sh")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("wsh"), sym("i64"), [sym("+"), sym("wshs"), [sym("shl"), sym("wi"), 7]]],
                                                                    [sym("wep"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288]],
                                                                    [
                                                                        sym("wev"),
                                                                        sym("i64"),
                                                                        [sym("if"), [sym(">="), sym("wep"), 0], [sym("call"), "rt_acr_sys_eventfd2", 0, 526336], -1]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("or"), [sym("<"), sym("wep"), 0], [sym("<"), sym("wev"), 0]],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("if"), [sym(">="), sym("wep"), 0], [sym("sys-void"), sym("close"), sym("wep")]],
                                                                        [sym("set!"), sym("ok_w"), 0],
                                                                        [sym("break")]
                                                                    ]
                                                                ],
                                                                [sym("call-void"), "rt_acr_reactor_pack_ev", sym("ev_i"), 1, 0],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), [sym("call"), "rt_acr_sys_epoll_ctl", sym("wep"), 1, sym("wev"), sym("ev_i")], 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("sys-void"), sym("close"), sym("wev")],
                                                                        [sym("sys-void"), sym("close"), sym("wep")],
                                                                        [sym("set!"), sym("ok_w"), 0],
                                                                        [sym("break")]
                                                                    ]
                                                                ],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 8, sym("wep")],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 16, sym("wev")],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 64, [sym("+"), sym("wi"), 1]]
                                                            ],
                                                            [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 1]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("ok_w"), 0],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("inline_ring"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("ri"), sym("i64"), 0]],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("<"), sym("ri"), sym("nw_sh")],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("ring"), sym("i64"), [sym("call"), "rt_acr_uring_open", 1, [sym("-"), sym("inline_ring"), 1]]]],
                                                                                [
                                                                                    sym("store"),
                                                                                    sym("i64"),
                                                                                    [sym("i64->ptr"), [sym("+"), sym("wshs"), [sym("shl"), sym("ri"), 7]]],
                                                                                    48,
                                                                                    sym("ring")
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("store-rel"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]],
                                                                    0,
                                                                    sym("nw_sh")
                                                                ],
                                                                [
                                                                    sym("store-rel"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]],
                                                                    0,
                                                                    sym("wshs")
                                                                ]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("ci"), sym("i64"), 0]],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("ci"), sym("wi")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("wsh"), sym("i64"), [sym("+"), sym("wshs"), [sym("shl"), sym("ci"), 7]]]],
                                                                        [sym("sys-void"), sym("close"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 16]],
                                                                        [sym("sys-void"), sym("close"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsh")], 8]]
                                                                    ],
                                                                    [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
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
                                    0,
                                    sym("nshards")
                                ],
                                [
                                    sym("store-rel"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]],
                                    0,
                                    sym("shards")
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0, 1],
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
            [sym("if"), [sym("=="), sym("which"), 5], [sym("tailcall"), "rt_acr_uring_probe_multi"]],
            [
                sym("if"),
                [sym("=="), sym("which"), 8],
                [
                    sym("ret"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_eexist"]], 0]
                ]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("u>"), sym("which"), 12],
                    [
                        sym("=="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                        0
                    ]
                ],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("ws"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ],
                    [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                    ],
                    [sym("i"), sym("i64"), 0],
                    [sym("n"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("and"), [sym("!="), sym("ws"), 0], [sym("<"), sym("i"), sym("nw")]],
                    [
                        sym("let"),
                        [[sym("sb"), sym("i64"), [sym("+"), sym("ws"), [sym("shl"), sym("i"), 7]]]],
                        [sym("call-void"), "rt_spin_lock", sym("sb")],
                        [
                            sym("let"),
                            [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48]]],
                            [
                                sym("if"),
                                [sym("!="), sym("r"), 0],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("which"), 7], [sym("=="), sym("which"), 11]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 240], 8192], 0],
                                            [
                                                sym("or"),
                                                [sym("=="), sym("which"), 7],
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232], 0]
                                            ]
                                        ],
                                        [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("which"), 9],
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
                                                        [sym("=="), sym("which"), 12],
                                                        264,
                                                        [sym("+"), 248, [sym("shl"), [sym("-"), sym("which"), 9], 3]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">="), sym("which"), 4],
                                            [
                                                sym("let"),
                                                [[sym("sp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 184]]],
                                                [
                                                    sym("while"),
                                                    [sym("!="), sym("sp"), 0],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("=="), sym("which"), 4],
                                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56], 0]
                                                        ],
                                                        [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                                                    ],
                                                    [sym("set!"), sym("sp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 40]]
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
                                                        [sym("=="), sym("which"), 0],
                                                        1,
                                                        [
                                                            sym("load"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("r")],
                                                            [sym("+"), 184, [sym("shl"), sym("which"), 3]]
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
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_shards",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                    0
                ],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("base"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_shard_base"]], 0]
                    ],
                    [
                        sym("ns"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nshards"]], 0]
                    ],
                    [sym("i"), sym("i64"), 0],
                    [sym("n"), sym("i64"), 0]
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
                                [sym("i64->ptr"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 7]]],
                                40
                            ],
                            0
                        ],
                        [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("ws"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                        ],
                        [
                            sym("nw"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                        ]
                    ],
                    [sym("set!"), sym("i"), 0],
                    [
                        sym("while"),
                        [sym("and"), [sym("!="), sym("ws"), 0], [sym("<"), sym("i"), sym("nw")]],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("load-acq"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("ws"), [sym("shl"), sym("i"), 7]]],
                                    48
                                ],
                                0
                            ],
                            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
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
            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), -9]],
            [
                sym("if"),
                [sym("=="), sym("timeout_ms"), 0],
                [
                    sym("let"),
                    [[sym("pfd"), sym("ptr"), [sym("alloca"), 8]], [sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                    [sym("store"), sym("i32"), sym("pfd"), 0, [sym("trunc"), sym("i32"), sym("fd")]],
                    [sym("store"), sym("i16"), sym("pfd"), 4, [sym("trunc"), sym("i16"), sym("events_mask")]],
                    [sym("store"), sym("i16"), sym("pfd"), 6, [sym("trunc"), sym("i16"), 0]],
                    [sym("store"), sym("i64"), sym("ts"), 0, 0],
                    [sym("store"), sym("i64"), sym("ts"), 8, 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("prc"),
                                sym("i64"),
                                [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1, [sym("ptr->i64"), sym("ts")], 0, 8]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("prc"), 0],
                            [
                                sym("ret"),
                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6]], 65535]
                            ],
                            [sym("ret"), sym("prc")]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("dl"), sym("i64"), 0]],
                [
                    sym("if"),
                    [sym(">"), sym("timeout_ms"), 0],
                    [
                        sym("let"),
                        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                        [sym("if"), [sym("<"), sym("now"), 0], [sym("ret"), sym("now")]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("tc"),
                                    sym("i64"),
                                    [sym("if"), [sym(">"), sym("timeout_ms"), 86400000], 86400000, sym("timeout_ms")]
                                ]
                            ],
                            [sym("set!"), sym("dl"), [sym("+"), sym("now"), [sym("*"), sym("tc"), 1000000]]]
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
                    0,
                    0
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
            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), -9]],
            [
                sym("tailcall"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                [sym("if"), [sym("<"), sym("dl_ns"), 0], 0, sym("dl_ns")],
                sym("close_key"),
                0,
                1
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
            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), -9]],
            [
                sym("tailcall"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                [sym("if"), [sym("<"), sym("dl_ns"), 0], 0, sym("dl_ns")],
                sym("close_key"),
                0,
                [sym("or"), 1, [sym("shl"), sym("dtok"), 1]]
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
            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), -9]],
            [
                sym("tailcall"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                [sym("-"), 0, sym("rel_p")],
                sym("close_key"),
                0,
                [sym("or"), 1, [sym("shl"), sym("dtok"), 1]]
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
            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), -9, sym("deadline")]],
            [
                sym("if"),
                [sym("<"), sym("tmo_ms"), 0],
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
                                0,
                                sym("close_key"),
                                sym("key2"),
                                1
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
                [sym("if"), [sym("<"), sym("w2"), 0], [sym("ret"), 0, sym("deadline")]],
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
                                1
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
                    [sym("epfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8]],
                    [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                    [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]],
                    [sym("events"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24]],
                    [sym("ev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), sym("persist"), 0],
                        [sym("!="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0]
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
                                    [sym("=="), sym("sp"), 0],
                                    0,
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("sp"), 0], [sym("ret"), -9]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("st"), 128], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("g1"), sym("i64"), [sym("and"), [sym("+"), [sym("shr"), sym("st"), 8], 1], 16777215]],
                                    [sym("gen"), sym("i64"), [sym("if"), [sym("=="), sym("g1"), 0], 1, sym("g1")]]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_acr_reactor_pack_ev",
                                    sym("ev"),
                                    2147491847,
                                    [sym("or"), [sym("shl"), sym("gen"), 32], [sym("+"), sym("fd"), 1]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev")]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rc"), -17],
                                        [
                                            sym("set!"),
                                            sym("rc"),
                                            [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev")]
                                        ]
                                    ],
                                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), sym("rc")]]
                                ],
                                [
                                    sym("store-rel"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("sp")],
                                    4,
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [
                                            sym("and"),
                                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 4]], 1],
                                            2147483647
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("st"), [sym("or"), [sym("shl"), sym("gen"), 8], 128]],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0, [sym("trunc"), sym("i32"), sym("st")]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("mask"), sym("i64"), [sym("or"), [sym("and"), sym("events"), 5], 24]],
                                [sym("ready"), sym("i64"), [sym("and"), sym("st"), sym("mask")]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("ready"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("sp")],
                                        0,
                                        [sym("trunc"), sym("i32"), [sym("and"), sym("st"), [sym("xor"), sym("mask"), -1]]]
                                    ],
                                    [sym("ret"), sym("ready")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")]
                    ],
                    [
                        sym("let"),
                        [[sym("comb"), sym("i64"), sym("events")], [sym("gen"), sym("i64"), 0]],
                        [
                            sym("let-mv"),
                            [[sym("s0"), sym("i64")], [sym("noff"), sym("i64")]],
                            [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
                            [
                                sym("let"),
                                [[sym("scan"), sym("i64"), sym("s0")]],
                                [
                                    sym("while"),
                                    [sym("!="), sym("scan"), 0],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16], sym("fd")],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 112], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("set!"),
                                                sym("comb"),
                                                [sym("or"), sym("comb"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 24]]
                                            ],
                                            [sym("set!"), sym("gen"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 136]]
                                        ]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("scan"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("scan"), sym("noff")]], 0]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("gen"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("set!"),
                                    sym("gen"),
                                    [
                                        sym("or"),
                                        [
                                            sym("and"),
                                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 120], 1],
                                            1073741823
                                        ],
                                        1073741824
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 120, sym("gen")]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 136, sym("gen")],
                        [
                            sym("call-void"),
                            "rt_acr_reactor_pack_ev",
                            sym("ev"),
                            [sym("or"), sym("comb"), 1073741824],
                            [sym("or"), [sym("shl"), sym("gen"), 32], [sym("+"), sym("fd"), 1]]
                        ],
                        [
                            sym("let"),
                            [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev")]]],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), -17],
                                [
                                    sym("set!"),
                                    sym("rc"),
                                    [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev")]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), sym("rc")]]
                        ],
                        [sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")]
                    ]
                ],
                [sym("ret"), 0]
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
                [sym("=="), sym("key2"), 0],
                [
                    sym("tailcall"),
                    "rt_acr_reactor_wait_park",
                    sym("fd"),
                    sym("events_mask"),
                    sym("dl0"),
                    sym("close_key"),
                    0,
                    sym("persist")
                ]
            ],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_k2n"]], 0, 1],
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
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_k2n"]], 0, -1],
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("earlier"), sym("i64"), 0],
                    [sym("kick"), sym("i64"), 0],
                    [sym("target"), sym("i64"), 0],
                    [sym("mode"), sym("i64"), 0],
                    [sym("wake_peer"), sym("i64"), 0]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("cw"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("owner"), 0],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                            ]
                        ],
                        [
                            sym("local"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("cw"), 0],
                                    [
                                        sym("=="),
                                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72], 1],
                                        sym("owner")
                                    ]
                                ],
                                1,
                                0
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("dl"), 0],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("hint"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), sym("sb"), [sym("if"), [sym("=="), sym("owner"), 0], 32, 40]]]
                                ],
                                [sym("old"), sym("i64"), [sym("load"), sym("i64"), sym("hint"), 0]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("old"), 0], [sym("<"), sym("dl"), sym("old")]],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("earlier"), 1],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("owner"), 0], [sym("!="), sym("local"), 0]],
                                        [sym("store-rel"), sym("i64"), sym("hint"), 0, sym("dl")],
                                        [sym("xchg"), sym("i64"), sym("hint"), 0, sym("dl")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("owner"), 0],
                        [sym("set!"), sym("kick"), [sym("if"), [sym("=="), sym("on_ring"), 0], sym("earlier"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("local"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("warr"),
                                        sym("i64"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("warr"), 0],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("target"), [sym("+"), sym("warr"), [sym("*"), [sym("-"), sym("owner"), 1], 192]]],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80, 1],
                                        [sym("set!"), sym("wake_peer"), 1],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("sleep_mode"),
                                                    sym("i64"),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 176]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("sleep_mode"), 1],
                                                [sym("set!"), sym("mode"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("target")]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("sleep_mode"), 2],
                                                    [
                                                        sym("set!"),
                                                        sym("kick"),
                                                        [sym("or"), sym("earlier"), [sym("if"), [sym("=="), sym("on_ring"), 3], 1, 0]]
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
                    [sym("!="), sym("mode"), 0],
                    [sym("call-void"), "rt_acr_signal_worker", sym("target"), sym("mode")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("wake_peer"), 0],
                    [
                        sym("progn"),
                        [sym("fence")],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [
                                    sym("=="),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0],
                                    0
                                ],
                                [
                                    sym("!="),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0],
                                    0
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
                            [sym("!="), sym("kick"), 0],
                            [sym("call-void"), "rt_acr_kqueue_wake", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8]]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("if"),
                            [sym("!="), sym("kick"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("one"), sym("ptr"), [sym("alloca"), 8]],
                                    [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16]]
                                ],
                                [sym("store"), sym("i64"), sym("one"), 0, 1],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8]]],
                                    [
                                        sym("while"),
                                        [sym("=="), sym("rc"), -4],
                                        [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8]]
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
                    [sym("persist"), sym("i64"), [sym("and"), sym("persist0"), 1]],
                    [sym("dtok"), sym("i64"), [sym("shr"), sym("persist0"), 1]],
                    [sym("rel_p"), sym("i64"), [sym("if"), [sym("<"), sym("dl0"), 0], [sym("-"), 0, sym("dl0")], 0]],
                    [
                        sym("tns"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("rel_p"), 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rel_p")], 0],
                            0
                        ]
                    ],
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("dl"), sym("i64"), [sym("if"), [sym("<="), sym("dl0"), 0], 0, sym("dl0")]],
                    [sym("sb"), sym("i64"), [sym("call"), "rt_acr_reactor_lock_route", sym("fd"), sym("persist")]],
                    [sym("owner"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64]],
                    [sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24]],
                    [sym("w"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 152]]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("rel_p"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rel_p")], 0, 0]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -4]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("close_key"), 0],
                    [
                        sym("let"),
                        [[sym("ux_bit"), sym("i64"), [sym("shl"), 1, 62]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("close_key"), sym("ux_bit")], 0],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("<"), sym("close_key"), 4097],
                                    [sym("u>"), sym("close_key"), 1152921504606846976],
                                    [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", [sym("-"), sym("close_key"), 1]], 0]
                                ],
                                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -9]]
                            ],
                            [
                                sym("let"),
                                [[sym("uh"), sym("i64"), [sym("-"), [sym("and"), sym("close_key"), [sym("-"), sym("ux_bit"), 1]], 1]]],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("<"), sym("uh"), 4096],
                                        [
                                            sym("!="),
                                            [
                                                sym("load-acq"),
                                                sym("i64"),
                                                [
                                                    sym("i64->ptr"),
                                                    [sym("+"), [sym("sym-addr"), "rt_unix_fd_tab"], [sym("shl"), [sym("and"), sym("uh"), 4095], 3]]
                                                ],
                                                0
                                            ],
                                            sym("uh")
                                        ]
                                    ],
                                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -9]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("key2"), 0],
                        [
                            sym("or"),
                            [sym("<"), sym("key2"), 4097],
                            [sym("u>"), sym("key2"), 1152921504606846976],
                            [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", [sym("-"), sym("key2"), 1]], 0]
                        ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -9]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("dtok"), 0],
                    [
                        sym("let"),
                        [[sym("epp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("epp"), 0],
                                [
                                    sym("!="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0]],
                                    [sym("-"), sym("dtok"), 1]
                                ]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), 1]]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144, 0],
                [
                    sym("if"),
                    [sym("!="), sym("rel_p"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("cw"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("owner"), 0],
                                [sym("!="), sym("cw"), 0],
                                [
                                    sym("=="),
                                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72], 1],
                                    sym("owner")
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("dl"), 1],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144, sym("tns")]
                            ],
                            [
                                sym("let"),
                                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("now"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), 0]]
                                ],
                                [sym("set!"), sym("dl"), [sym("+"), sym("now"), sym("tns")]]
                            ]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 16, sym("fd")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 24, sym("events_mask")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 32, sym("dl")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 40, sym("act")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 64, sym("close_key")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, sym("key2")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104, 0],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 0],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("dl"), 0],
                        [sym("<"), [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -12]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("ring"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("owner"), 0], [sym("!="), sym("persist"), 0]],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48],
                                0
                            ]
                        ],
                        [
                            sym("sp"),
                            sym("i64"),
                            [sym("if"), [sym("!="), sym("ring"), 0], [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")], 0]
                        ],
                        [
                            sym("on_ring"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("owner"), 0],
                                    [sym("!="), sym("persist"), 0],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40], 0]
                                ],
                                1,
                                0
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sp"), 0],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("st"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [sym("mask"), sym("i64"), [sym("or"), [sym("and"), sym("events_mask"), 5], 24]],
                                [sym("ready"), sym("i64"), [sym("and"), sym("st"), sym("mask")]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("st"), 128], 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("!="), sym("ready"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                [sym("i64->ptr"), sym("sp")],
                                                0,
                                                [sym("trunc"), sym("i32"), [sym("and"), sym("st"), [sym("xor"), sym("mask"), -1]]]
                                            ],
                                            [sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                                            [sym("call-void"), "rt_spin_unlock", sym("sb")],
                                            [sym("ret"), sym("ready")]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("out"), sym("i64"), [sym("and"), sym("events_mask"), 4]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24], 0],
                                                [
                                                    sym("or"),
                                                    [sym("=="), sym("out"), 0],
                                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 56], 0]
                                                ]
                                            ],
                                            [sym("set!"), sym("on_ring"), 2],
                                            [
                                                sym("progn"),
                                                [sym("call"), "rt_acr_uring_watch_locked", sym("ring"), sym("sp"), sym("fd"), sym("out")],
                                                [sym("set!"), sym("on_ring"), 3]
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
                        112,
                        [sym("if"), [sym("=="), sym("on_ring"), 3], 2, sym("on_ring")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("on_ring"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")],
                            [
                                sym("if"),
                                [sym("=="), sym("on_ring"), 1],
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
                                [sym("!="), sym("rc"), 0],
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
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 56], 0],
                    [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("rel_p"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("rel_p")],
                        0,
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144], 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32],
                            0
                        ]
                    ]
                ],
                [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_wait_fd",
            [[sym("fd"), sym("i64")], [sym("events_mask"), sym("i64")], [sym("timeout_ms"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_acr_reactor_wait_fd_key", sym("fd"), sym("events_mask"), sym("timeout_ms"), 0]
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
    ]

# Return Alien-S v2 routines for all 8 non-blocking green-actor unix-* builtins.
# local
def xa_acr_reactor_unix_routines():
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
                        [[sym("buf"), sym("ptr"), [sym("alloca"), 256]]],
                        [sym("memset"), sym("buf"), 0, 256],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [sym("sys"), sym("newfstatat"), -100, sym("cpath"), [sym("ptr->i64"), sym("buf")], 256]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("rc"), 0], [sym("ret"), sym("rc")]],
                            [
                                sym("let*"),
                                [
                                    [sym("st_dev"), sym("i64"), [sym("load"), sym("i64"), sym("buf"), 0]],
                                    [
                                        sym("maj"),
                                        sym("i64"),
                                        [
                                            sym("or"),
                                            [sym("and"), [sym("shr"), sym("st_dev"), 8], 4095],
                                            [sym("and"), [sym("shr"), sym("st_dev"), 32], 4294963200]
                                        ]
                                    ],
                                    [
                                        sym("min"),
                                        sym("i64"),
                                        [
                                            sym("or"),
                                            [sym("and"), sym("st_dev"), 255],
                                            [sym("and"), [sym("shr"), sym("st_dev"), 12], 4294967040]
                                        ]
                                    ],
                                    [
                                        sym("mode"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("arch-id")], 0],
                                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 24]], 4294967295],
                                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 16]], 4294967295]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_i")], 0, sym("mode")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("out_i")],
                                    24,
                                    [sym("load"), sym("i64"), sym("buf"), 8]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("out_i")],
                                    32,
                                    [sym("or"), [sym("shl"), sym("maj"), 32], sym("min")]
                                ],
                                [sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("buf"), sym("ptr"), [sym("alloca"), 256]]],
                        [sym("memset"), sym("buf"), 0, 256],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [sym("sys"), sym("statx"), -100, sym("cpath"), 2304, 2047, [sym("ptr->i64"), sym("buf")]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("out_i")],
                                        0,
                                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("buf"), 28]], 65535]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("out_i")],
                                        24,
                                        [sym("load"), sym("i64"), sym("buf"), 32]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("out_i")],
                                        32,
                                        [
                                            sym("or"),
                                            [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 136]], 32],
                                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 140]], 4294967295]
                                        ]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("rc"), -38], [sym("=="), sym("rc"), -1]],
                                [
                                    sym("progn"),
                                    [sym("memset"), sym("buf"), 0, 256],
                                    [
                                        sym("set!"),
                                        sym("rc"),
                                        [sym("sys"), sym("newfstatat"), -100, sym("cpath"), [sym("ptr->i64"), sym("buf")], 256]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rc"), 0],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("st_dev"), sym("i64"), [sym("load"), sym("i64"), sym("buf"), 0]],
                                                [
                                                    sym("maj"),
                                                    sym("i64"),
                                                    [
                                                        sym("or"),
                                                        [sym("and"), [sym("shr"), sym("st_dev"), 8], 4095],
                                                        [sym("and"), [sym("shr"), sym("st_dev"), 32], 4294963200]
                                                    ]
                                                ],
                                                [
                                                    sym("min"),
                                                    sym("i64"),
                                                    [
                                                        sym("or"),
                                                        [sym("and"), sym("st_dev"), 255],
                                                        [sym("and"), [sym("shr"), sym("st_dev"), 12], 4294967040]
                                                    ]
                                                ],
                                                [
                                                    sym("mode"),
                                                    sym("i64"),
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("arch-id")], 0],
                                                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 24]], 4294967295],
                                                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 16]], 4294967295]
                                                    ]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_i")], 0, sym("mode")],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("out_i")],
                                                24,
                                                [sym("load"), sym("i64"), sym("buf"), 8]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("out_i")],
                                                32,
                                                [sym("or"), [sym("shl"), sym("maj"), 32], sym("min")]
                                            ],
                                            [sym("ret"), 0]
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
                    [sym("!="), [sym("and"), sym("w"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2]], 8]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("slen"), 1], [sym(">"), sym("slen"), 107]],
                        [sym("ret"), [None]]
                    ],
                    [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    [
                        sym("let"),
                        [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1, 526337, 0]]],
                        [sym("if"), [sym("<"), sym("sfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("if"),
                            [sym("u>="), sym("sfd"), 4096],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112]]],
                                [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]]
                            ],
                            [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            [
                                sym("let"),
                                [[sym("path_cstr"), sym("i64"), [sym("+"), sym("sa"), 2]]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("sys"), sym("bind"), sym("sfd"), sym("sa"), 110], 0],
                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0],
                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]],
                                        [sym("ino"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 24]],
                                        [sym("dev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 32]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("mode"), 61440], 49152],
                                        [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("<"), [sym("sys"), sym("fchmodat"), -100, sym("path_cstr"), 384, 0], 0],
                                            [sym("<"), [sym("sys"), sym("listen"), sym("sfd"), 128], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]],
                                                        [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 24]],
                                                        [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 32]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), [sym("and"), sym("cur_mode"), 61440], 49152],
                                                            [sym("=="), sym("cur_ino"), sym("ino")],
                                                            [sym("=="), sym("cur_dev"), sym("dev")]
                                                        ],
                                                        [sym("sys-void"), sym("unlinkat"), -100, sym("path_cstr"), 0]
                                                    ]
                                                ]
                                            ],
                                            [sym("sys-void"), sym("close"), sym("sfd")],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("pub"), sym("val"), [sym("call"), "rt_w1s_ux_fd_publish", sym("sfd")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("val->i64"), sym("pub")], 7],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]],
                                                        [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 24]],
                                                        [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 32]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), [sym("and"), sym("cur_mode"), 61440], 49152],
                                                            [sym("=="), sym("cur_ino"), sym("ino")],
                                                            [sym("=="), sym("cur_dev"), sym("dev")]
                                                        ],
                                                        [sym("sys-void"), sym("unlinkat"), -100, sym("path_cstr"), 0]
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
                    [sym("!="), [sym("and"), sym("w"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2]], 8]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("slen"), 1], [sym(">"), sym("slen"), 107]],
                        [sym("ret"), [None]]
                    ],
                    [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    [
                        sym("let"),
                        [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1, 526337, 0]]],
                        [sym("if"), [sym("<"), sym("sfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("if"),
                            [sym("u>="), sym("sfd"), 4096],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let"),
                            [[sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112]]], [sym("retries"), sym("i64"), 0]],
                            [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("sfd"), sym("sa"), 110]]],
                                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rc"), -115],
                                        [
                                            sym("let"),
                                            [[sym("ev"), sym("i64"), [sym("call"), "rt_acr_reactor_wait_fd", sym("sfd"), 4, -1]]],
                                            [
                                                sym("if"),
                                                [sym("<="), sym("ev"), 0],
                                                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("so_err"), sym("ptr"), [sym("alloca"), 8]], [sym("optlen"), sym("ptr"), [sym("alloca"), 8]]],
                                                [sym("store"), sym("i32"), sym("so_err"), 0, [sym("trunc"), sym("i32"), 0]],
                                                [sym("store"), sym("i32"), sym("optlen"), 0, [sym("trunc"), sym("i32"), 4]],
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
                                                                        1,
                                                                        4,
                                                                        [sym("ptr->i64"), sym("so_err")],
                                                                        [sym("ptr->i64"), sym("optlen")]
                                                                    ],
                                                                    0
                                                                ],
                                                                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("so_err"), 0]], 0]
                                                            ],
                                                            [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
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
                                                                        1,
                                                                        4,
                                                                        [sym("ptr->i64"), sym("so_err")],
                                                                        [sym("ptr->i64"), sym("optlen")]
                                                                    ],
                                                                    0
                                                                ],
                                                                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("so_err"), 0]], 0]
                                                            ],
                                                            [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                                                        ]
                                                    ]
                                                ],
                                                [sym("break")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rc"), -11],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("retries"), [sym("+"), sym("retries"), 1]],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("retries"), 500],
                                                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                                            ],
                                            [sym("call"), "rt_acr_reactor_wait_fd", sym("sfd"), 4, 10],
                                            [sym("continue")]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("close"), sym("sfd")],
                                    [sym("ret"), [None]]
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
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("lfd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 0]]],
                    [sym("if"), [sym("<"), sym("lfd"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("cfd"), sym("i64"), -1]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 526336]],
                            [sym("if"), [sym("=="), sym("cfd"), -4], [sym("continue")]],
                            [
                                sym("if"),
                                [sym("=="), sym("cfd"), -11],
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
                                                1,
                                                -1,
                                                [sym("or"), [sym("shl"), 1, 62], [sym("+"), [sym("sar"), sym("hw"), 3], 1]]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym(">"), sym("ev"), 0], [sym("continue")]],
                                    [sym("set!"), sym("cfd"), -1],
                                    [sym("break")]
                                ]
                            ],
                            [sym("break")]
                        ],
                        [sym("call-void"), "rt_acr_reactor_del_fd", sym("lfd")],
                        [sym("sys-void"), sym("close"), sym("lfd")],
                        [sym("if"), [sym("<"), sym("cfd"), 0], [sym("ret"), [None]]],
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
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 0]]],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]], [sym("deadline"), sym("i64"), -1]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                            0,
                            [sym("+"), sym("fd"), 1]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("tmo_ms"), 0],
                            [
                                sym("let"),
                                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("now"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                                    [sym("add-ovf"), sym("now"), [sym("*"), sym("tmo_ms"), 1000000]],
                                    [
                                        sym("if"),
                                        sym("ovf"),
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("ret"), [None]]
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
                                    [sym("if"), [sym(">="), sym("tmo_ms"), 0], [sym("+"), sym("max_b"), 1], sym("max_b")]
                                ],
                                [sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("cap"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("<="), sym("buf"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("buf")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, sym("cap")],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), 0],
                                    [sym("got"), sym("i64"), 0],
                                    [sym("failed"), sym("i64"), 0],
                                    [sym("peek_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]]
                                ],
                                [
                                    sym("while"),
                                    [sym("=="), 1, 1],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("deadline"), 0],
                                        [
                                            sym("let"),
                                            [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                            [
                                                sym("if"),
                                                [sym("<="), sym("left"), 0],
                                                [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("n"), sym("cap")],
                                        [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("rem_cap"), sym("i64"), [sym("-"), sym("cap"), sym("n")]],
                                            [sym("want"), sym("i64"), [sym("if"), [sym(">"), sym("rem_cap"), 4096], 4096, sym("rem_cap")]],
                                            [
                                                sym("rc"),
                                                sym("i64"),
                                                [sym("sys"), sym("recvfrom"), sym("fd"), sym("peek_buf"), sym("want"), 66, 0, 0]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rc"), -11],
                                            [
                                                sym("let"),
                                                [[sym("wms"), sym("i64"), -1]],
                                                [
                                                    sym("if"),
                                                    [sym(">="), sym("deadline"), 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("left"), 0],
                                                            [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                                        ],
                                                        [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999], 1000000]],
                                                        [sym("if"), [sym("<"), sym("wms"), 1], [sym("set!"), sym("wms"), 1]]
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
                                                                1,
                                                                sym("wms"),
                                                                [sym("or"), [sym("shl"), 1, 62], [sym("+"), [sym("sar"), sym("hw"), 3], 1]]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("if"), [sym(">"), sym("ev"), 0], [sym("continue")]],
                                                    [sym("set!"), sym("failed"), 1],
                                                    [sym("break")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("rc"), 0],
                                            [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("if"), [sym(">="), sym("deadline"), 0], [sym("set!"), sym("failed"), 1]],
                                                [sym("break")]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("j"), sym("i64"), 0], [sym("found_nl"), sym("i64"), 0]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("rc")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("=="),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("peek_buf")], sym("j")]],
                                                        10
                                                    ],
                                                    [sym("progn"), [sym("set!"), sym("found_nl"), 1], [sym("break")]]
                                                ],
                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("consume"),
                                                        sym("i64"),
                                                        [sym("if"), [sym("!="), sym("found_nl"), 0], [sym("+"), sym("j"), 1], sym("rc")]
                                                    ],
                                                    [sym("off"), sym("i64"), 0],
                                                    [sym("c_err"), sym("i64"), 0]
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
                                                                    64,
                                                                    0,
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("crc"), -4],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym(">="), sym("deadline"), 0],
                                                                        [sym("<="), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]], 0]
                                                                    ],
                                                                    [sym("progn"), [sym("set!"), sym("c_err"), 1], [sym("break")]]
                                                                ],
                                                                [sym("continue")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("crc"), -11],
                                                            [
                                                                sym("let"),
                                                                [[sym("wms"), sym("i64"), -1]],
                                                                [
                                                                    sym("if"),
                                                                    [sym(">="), sym("deadline"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("<="), sym("left"), 0],
                                                                            [sym("progn"), [sym("set!"), sym("c_err"), 1], [sym("break")]]
                                                                        ],
                                                                        [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999], 1000000]],
                                                                        [sym("if"), [sym("<"), sym("wms"), 1], [sym("set!"), sym("wms"), 1]]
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
                                                                                1,
                                                                                sym("wms"),
                                                                                [sym("or"), [sym("shl"), 1, 62], [sym("+"), [sym("sar"), sym("hw"), 3], 1]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("if"), [sym(">"), sym("ev"), 0], [sym("continue")]],
                                                                    [sym("set!"), sym("c_err"), 1],
                                                                    [sym("break")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("crc"), 0],
                                                            [sym("progn"), [sym("set!"), sym("c_err"), 1], [sym("break")]]
                                                        ],
                                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("crc")]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("c_err"), 0],
                                                    [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                                ],
                                                [sym("set!"), sym("got"), 1],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("found_nl"), 0],
                                                    [sym("progn"), [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("j")]], [sym("break")]]
                                                ],
                                                [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("consume")]]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                [sym("sys-void"), sym("close"), sym("fd")],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("!="), sym("failed"), 0], [sym("=="), sym("got"), 0]],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">"), sym("n"), 0],
                                        [
                                            sym("=="),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("n"), 1]]
                                            ],
                                            13
                                        ]
                                    ],
                                    [sym("set!"), sym("n"), [sym("-"), sym("n"), 1]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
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
            [sym("tailcall"), "rt_acr_ux_read_line_impl", sym("h"), 16777216, -1]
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
                    [sym("or"), [sym("!="), [sym("and"), sym("mw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                        [sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("mb"), 1],
                            [sym(">"), sym("mb"), 16777216],
                            [sym("<"), sym("tm"), 1],
                            [sym(">"), sym("tm"), 60000]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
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
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("sw"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 0]]],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("deadline"), sym("i64"), -1]],
                        [
                            sym("if"),
                            [sym(">="), sym("tmo_ms"), 0],
                            [
                                sym("let"),
                                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("now"), 0],
                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                                    [sym("add-ovf"), sym("now"), [sym("*"), sym("tmo_ms"), 1000000]],
                                    [
                                        sym("if"),
                                        sym("ovf"),
                                        [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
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
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]], 8]
                                ],
                                [sym("off"), sym("i64"), 0],
                                [sym("ok"), sym("i64"), 1]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("off"), sym("slen")],
                                [
                                    sym("if"),
                                    [sym(">="), sym("deadline"), 0],
                                    [
                                        sym("if"),
                                        [sym("<="), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]], 0],
                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("p"),
                                            sym("i64"),
                                            [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16], sym("off")]
                                        ],
                                        [
                                            sym("rc"),
                                            sym("i64"),
                                            [sym("sys"), sym("sendto"), sym("fd"), sym("p"), [sym("-"), sym("slen"), sym("off")], 16448, 0, 0]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rc"), -11],
                                        [
                                            sym("let"),
                                            [[sym("wms"), sym("i64"), -1]],
                                            [
                                                sym("if"),
                                                [sym(">="), sym("deadline"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                                    [
                                                        sym("if"),
                                                        [sym("<="), sym("left"), 0],
                                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                    ],
                                                    [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999], 1000000]],
                                                    [sym("if"), [sym("<"), sym("wms"), 1], [sym("set!"), sym("wms"), 1]]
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
                                                            4,
                                                            sym("wms"),
                                                            [sym("or"), [sym("shl"), 1, 62], [sym("+"), [sym("sar"), sym("hw"), 3], 1]]
                                                        ]
                                                    ]
                                                ],
                                                [sym("if"), [sym(">"), sym("ev"), 0], [sym("continue")]],
                                                [sym("set!"), sym("ok"), 0],
                                                [sym("break")]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("<="), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0], [sym("true")], [None]]]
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
            [sym("tailcall"), "rt_acr_ux_write_impl", sym("h"), sym("s"), -1]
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
                    [sym("!="), [sym("and"), sym("tw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("tm"), 1], [sym(">"), sym("tm"), 60000]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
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
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("uh"), sym("i64"), [sym("sar"), sym("hw"), 3]],
                        [sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", sym("uh"), 1]]
                    ],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [sym("sys-void"), sym("shutdown"), sym("fd"), 2],
                    [
                        sym("call-void"),
                        "rt_acr_reactor_cancel_key",
                        [sym("or"), [sym("shl"), 1, 62], [sym("+"), sym("uh"), 1]]
                    ],
                    [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("ret"), [sym("true")]]
                ]
            ]
        ]
    ]

# Return Alien-S v2 routines for the owned TCP handle table and all 6 non-blocking IPv4 TCP primitives.
# local
def xa_acr_reactor_tcp_routines():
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
                [sym("+"), [sym("sym-addr"), "acr_tcp_fd_locks"], [sym("shl"), [sym("and"), sym("h"), 7], 6]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tcp_fd_publish",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_acr_tcp_fd_publish_kind", sym("fd"), 0]
        ],
        [
            sym("routine"),
            "rt_acr_tcp_fd_publish_stream",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_acr_tcp_fd_publish_kind", sym("fd"), 1]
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
                [sym("or"), [sym("<"), sym("fd"), 0], [sym("u>="), sym("fd"), 65536]],
                [
                    sym("progn"),
                    [sym("if"), [sym(">="), sym("fd"), 0], [sym("sys-void"), sym("close"), sym("fd")]],
                    [sym("ret"), [None]]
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
                    [[sym("tbl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tbl"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("tbl"), [sym("sys"), sym("mmap"), 0, 262144, 3, 34, -1, 0]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("tbl"), 0], [sym("u>"), sym("tbl"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_spin_unlock", sym("init_lk")],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0, sym("tbl")]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("init_lk")],
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0], [sym("h"), sym("i64"), -1]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 4096],
                            [
                                sym("let"),
                                [
                                    [sym("lk"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("i")]],
                                    [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), sym("i"), 6]]]
                                ],
                                [sym("call-void"), "rt_spin_lock", sym("lk")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8], 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("gen"),
                                                sym("i64"),
                                                [
                                                    sym("and"),
                                                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0], 1],
                                                    281474976710655
                                                ]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("gen"), 0], [sym("set!"), sym("gen"), 1]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0, sym("gen")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 16, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24, sym("kind")],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, [sym("+"), sym("fd"), 1]],
                                        [sym("set!"), sym("h"), [sym("or"), sym("i"), [sym("shl"), sym("gen"), 12]]]
                                    ]
                                ],
                                [sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ],
                            [sym("if"), [sym(">="), sym("h"), 0], [sym("break")]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("h"), 0],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3]]]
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
                [sym("or"), [sym("<"), sym("h"), 4096], [sym("u>="), sym("h"), 1152921504606846976]],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095], 6]]],
                        [sym("st"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), [sym("and"), sym("st"), 131071], 0],
                            [sym("!="), [sym("and"), sym("st"), 131072], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0], [sym("shr"), sym("h"), 12]]
                        ],
                        [sym("ret"), 0]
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
                [sym("or"), [sym("<"), sym("h"), 4096], [sym("u>="), sym("h"), 1152921504606846976]],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095], 6]]],
                        [sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]],
                        [sym("gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("and"), sym("st"), 131071], 0],
                                [sym("=="), [sym("and"), sym("st"), 131072], 0],
                                [sym("=="), sym("gen"), [sym("shr"), sym("h"), 12]]
                            ],
                            1,
                            0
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
                [sym("or"), [sym("<"), sym("h"), 4096], [sym("u>="), sym("h"), 1152921504606846976]],
                [sym("ret"), -1]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), -1]],
                [
                    sym("let"),
                    [
                        [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095], 6]]],
                        [sym("want_gen"), sym("i64"), [sym("shr"), sym("h"), 12]],
                        [sym("fd_res"), sym("i64"), -1],
                        [sym("done"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("=="), sym("done"), 0],
                        [
                            sym("let"),
                            [[sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("and"), sym("st"), 131071], 0],
                                    [sym("!="), [sym("and"), sym("st"), 131072], 0],
                                    [sym(">="), [sym("and"), [sym("shr"), sym("st"), 20], 4294967295], 4294967294]
                                ],
                                [sym("ret"), -1]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0], sym("want_gen")],
                                [sym("ret"), -1]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, sym("st"), [sym("+"), sym("st"), 1048576]],
                                [
                                    sym("if"),
                                    sym("ok"),
                                    [
                                        sym("let"),
                                        [[sym("g2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("g2"), sym("want_gen")],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("fd_res"), [sym("-"), [sym("and"), sym("st"), 131071], 1]],
                                                [sym("set!"), sym("done"), 1]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_acr_tcp_fd_put",
                                                    [sym("or"), [sym("and"), sym("h"), 4095], [sym("shl"), sym("g2"), 12]]
                                                ],
                                                [sym("ret"), -1]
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
                    [[sym("ep"), sym("i64"), 0], [sym("fd_res"), sym("i64"), -1], [sym("done"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("=="), sym("done"), 0],
                        [sym("set!"), sym("ep"), [sym("call"), "rt_acr_tcp_fd_slot_locked", sym("h")]],
                        [
                            sym("if"),
                            [sym("=="), sym("ep"), 0],
                            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), -1]]
                        ],
                        [
                            sym("let"),
                            [[sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]],
                            [
                                sym("let-mv"),
                                [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                                [
                                    sym("cas"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("ep")],
                                    8,
                                    sym("st"),
                                    [sym("+"), [sym("or"), sym("st"), 131072], 1048576]
                                ],
                                [
                                    sym("if"),
                                    sym("ok"),
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("fd_res"), [sym("-"), [sym("and"), sym("st"), 131071], 1]],
                                        [sym("set!"), sym("done"), 1]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("h"), 4096], [sym("u>="), sym("h"), 1152921504606846976]],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("ep"), sym("i64"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095], 6]]],
                        [sym("want_gen"), sym("i64"), [sym("shr"), sym("h"), 12]],
                        [sym("done"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("=="), sym("done"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("st"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]],
                                [sym("refs"), sym("i64"), [sym("and"), [sym("shr"), sym("st"), 20], 4294967295]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("and"), sym("st"), 131071], 0],
                                    [sym("=="), sym("refs"), 0],
                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0], sym("want_gen")]
                                ],
                                [sym("ret")]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), [sym("and"), sym("st"), 131072], 0], [sym("=="), sym("refs"), 1]],
                                [
                                    sym("let"),
                                    [
                                        [sym("lk"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("h")]],
                                        [sym("cfd"), sym("i64"), -1]
                                    ],
                                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("st2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]],
                                            [sym("refs2"), sym("i64"), [sym("and"), [sym("shr"), sym("st2"), 20], 4294967295]]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("=="), [sym("and"), sym("st2"), 131071], 0],
                                                [sym("=="), sym("refs2"), 0],
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0], sym("want_gen")]
                                            ],
                                            [sym("set!"), sym("done"), 1],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("!="), [sym("and"), sym("st2"), 131072], 0], [sym("=="), sym("refs2"), 1]],
                                                [
                                                    sym("let-mv"),
                                                    [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, sym("st2"), 0],
                                                    [
                                                        sym("if"),
                                                        sym("ok"),
                                                        [
                                                            sym("progn"),
                                                            [sym("set!"), sym("cfd"), [sym("-"), [sym("and"), sym("st2"), 131071], 1]],
                                                            [sym("set!"), sym("done"), 1]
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
                                                        8,
                                                        sym("st2"),
                                                        [sym("-"), sym("st2"), 1048576]
                                                    ],
                                                    [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("cfd"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_acr_reactor_del_fd", sym("cfd")],
                                            [sym("sys-void"), sym("close"), sym("cfd")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, sym("st"), [sym("-"), sym("st"), 1048576]],
                                    [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1]]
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
                [sym("if"), [sym("<"), sym("now"), 0], [sym("ret"), -1, -1]],
                [
                    sym("let"),
                    [
                        [
                            sym("dl0"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("<"), sym("deadline"), 0],
                                [
                                    sym("+"),
                                    sym("now"),
                                    [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")], 1000000]
                                ],
                                sym("deadline")
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("left"), sym("i64"), [sym("-"), sym("dl0"), sym("now")]]],
                        [sym("if"), [sym("<="), sym("left"), 0], [sym("ret"), -1, -1]],
                        [
                            sym("let"),
                            [[sym("wms"), sym("i64"), [sym("sdiv"), [sym("+"), sym("left"), 999999], 1000000]]],
                            [
                                sym("ret"),
                                sym("dl0"),
                                [sym("+"), sym("now"), [sym("*"), [sym("if"), [sym("<"), sym("wms"), 1], 1, sym("wms")], 1000000]]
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
                    [sym("so_err"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("optlen"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("wms"), sym("i64"), -1]],
                        [sym("if"), [sym("=="), sym("tmo_ms"), 0], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [sym(">"), sym("tmo_ms"), 0],
                            [
                                sym("let"),
                                [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                [sym("if"), [sym("<="), sym("left"), 0], [sym("ret"), 0]],
                                [sym("set!"), sym("wms"), [sym("sdiv"), [sym("+"), sym("left"), 999999], 1000000]],
                                [sym("if"), [sym("<"), sym("wms"), 1], [sym("set!"), sym("wms"), 1]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<="), [sym("call"), "rt_acr_reactor_wait_fd", sym("fd"), 4, sym("wms")], 0],
                            [sym("ret"), 0]
                        ],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("so_err")], 0, [sym("trunc"), sym("i32"), 0]],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("optlen")], 0, [sym("trunc"), sym("i32"), 4]],
                        [
                            sym("impl"),
                            [
                                sym("apple"),
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("<"), [sym("call"), "rt_pal_getsockopt", sym("fd"), 1, 4, sym("so_err"), sym("optlen")], 0],
                                        [
                                            sym("!="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("so_err")], 0]],
                                            0
                                        ]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("<"), [sym("sys"), sym("getsockopt"), sym("fd"), 1, 4, sym("so_err"), sym("optlen")], 0],
                                        [
                                            sym("!="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("so_err")], 0]],
                                            0
                                        ]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0, [sym("trunc"), sym("i32"), sym("fd")]],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4, [sym("trunc"), sym("i16"), 4]],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6, [sym("trunc"), sym("i16"), 0]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 0],
                        [
                            sym("if"),
                            [sym(">"), [sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8], 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rev"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6]]
                                    ]
                                ],
                                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 24], 0], [sym("ret"), 0]],
                                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 4], 0], [sym("ret"), 1]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tcp_listen",
            [[sym("port_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("pw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3]],
                        [sym("bind_ip"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0], 0, 16777343]],
                        [
                            sym("port"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("raw_p"), 0], [sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 0], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 2, 526337, 0]]],
                        [sym("if"), [sym("<"), sym("lfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [
                                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                            ],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                            [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 16],
                            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 2]],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                2,
                                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                3,
                                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("sa_i")],
                                4,
                                [sym("trunc"), sym("i32"), sym("bind_ip")]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 16], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], 0, 16],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0, [sym("trunc"), sym("i32"), 16]],
                            [
                                sym("if"),
                                [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hi"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2]]
                                    ],
                                    [
                                        sym("lo"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3]]
                                    ],
                                    [sym("bport"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8], sym("lo")]],
                                    [sym("pub"), sym("val"), [sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                [sym("if"), [sym("=="), [sym("val->i64"), sym("pub")], 7], [sym("ret"), [None]]],
                                [sym("tailcall"), "rt_b_cons", sym("pub"), [sym("fix-word"), [sym("shl"), sym("bport"), 3]]]
                            ]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("pw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3]],
                        [sym("bind_ip"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0], 0, 16777343]],
                        [
                            sym("port"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("raw_p"), 0], [sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 0], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 2, 526337, 0]]],
                        [sym("if"), [sym("<"), sym("lfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [
                                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                            ],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                            [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("setsockopt"), sym("lfd"), 1, 15, sym("one_i"), 4], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 16],
                            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 2]],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                2,
                                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                3,
                                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("sa_i")],
                                4,
                                [sym("trunc"), sym("i32"), sym("bind_ip")]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 16], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], 0, 16],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0, [sym("trunc"), sym("i32"), 16]],
                            [
                                sym("if"),
                                [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hi"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2]]
                                    ],
                                    [
                                        sym("lo"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3]]
                                    ],
                                    [sym("bport"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8], sym("lo")]],
                                    [sym("pub"), sym("val"), [sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                [sym("if"), [sym("=="), [sym("val->i64"), sym("pub")], 7], [sym("ret"), [None]]],
                                [sym("tailcall"), "rt_b_cons", sym("pub"), [sym("fix-word"), [sym("shl"), sym("bport"), 3]]]
                            ]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("pw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3]],
                        [sym("loopback"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0], 0, 1]],
                        [
                            sym("port"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("raw_p"), 0], [sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 0], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 10, 526337, 0]]],
                        [sym("if"), [sym("<"), sym("lfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [
                                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                                [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                                [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                            ],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                            [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("setsockopt"), sym("lfd"), 1, 15, sym("one_i"), 4], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 28],
                            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 10]],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                2,
                                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                3,
                                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("loopback"), 0],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 23, [sym("trunc"), sym("i8"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 28], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], 0, 28],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0, [sym("trunc"), sym("i32"), 28]],
                            [
                                sym("if"),
                                [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hi"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2]]
                                    ],
                                    [
                                        sym("lo"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3]]
                                    ],
                                    [sym("bport"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8], sym("lo")]],
                                    [sym("pub"), sym("val"), [sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                [sym("if"), [sym("=="), [sym("val->i64"), sym("pub")], 7], [sym("ret"), [None]]],
                                [sym("tailcall"), "rt_b_cons", sym("pub"), [sym("fix-word"), [sym("shl"), sym("bport"), 3]]]
                            ]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("lw"), sym("i64"), [sym("val->i64"), sym("lfd_val")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("lw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("lh"), sym("i64"), [sym("sar"), sym("lw"), 3]],
                        [sym("lfd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("lh")]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]],
                        [sym("deadline"), sym("i64"), -1],
                        [sym("cfd"), sym("i64"), -1]
                    ],
                    [sym("if"), [sym("<"), sym("lfd"), 0], [sym("ret"), [None]]],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 526336]],
                        [sym("if"), [sym("=="), sym("cfd"), -4], [sym("continue")]],
                        [sym("if"), [sym(">="), sym("cfd"), 0], [sym("break")]],
                        [sym("if"), [sym("!="), sym("cfd"), -11], [sym("break")]],
                        [sym("if"), [sym("=="), sym("tmo_ms"), 0], [sym("break")]],
                        [
                            sym("let"),
                            [[sym("wdl"), sym("i64"), -1]],
                            [
                                sym("if"),
                                [sym(">"), sym("tmo_ms"), 0],
                                [
                                    sym("let-mv"),
                                    [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                                    [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                                    [sym("set!"), sym("deadline"), sym("d2")],
                                    [sym("set!"), sym("wdl"), sym("w2")]
                                ]
                            ],
                            [sym("if"), [sym("and"), [sym(">"), sym("tmo_ms"), 0], [sym("<"), sym("wdl"), 0]], [sym("break")]],
                            [
                                sym("if"),
                                [
                                    sym("<="),
                                    [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("lfd"), 1, sym("wdl"), [sym("+"), sym("lh"), 1]],
                                    0
                                ],
                                [sym("break")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_acr_tcp_fd_put", sym("lh")],
                    [sym("if"), [sym("<"), sym("cfd"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                        [sym("sys-void"), sym("setsockopt"), sym("cfd"), 6, 1, sym("one_i"), 4],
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("hw"), sym("i64"), [sym("val->i64"), sym("host_str")]],
                    [sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("pw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2]],
                        [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8]],
                        [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 1], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16], sym("hlen")]]],
                        [sym("if"), [sym("<"), sym("ip"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2, 526337, 0]]],
                            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                            [
                                sym("let"),
                                [
                                    [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                    [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                    [sym("deadline"), sym("i64"), -1]
                                ],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                                [sym("sys-void"), sym("setsockopt"), sym("fd"), 6, 1, sym("one_i"), 4],
                                [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 16],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 2]],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("sa_i")],
                                    2,
                                    [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("sa_i")],
                                    3,
                                    [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                                ],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("sa_i")], 4, [sym("trunc"), sym("i32"), sym("ip")]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("tmo_ms"), 0],
                                    [
                                        sym("let"),
                                        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("now"), 0],
                                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("tc"), sym("i64"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")]]],
                                            [sym("set!"), sym("deadline"), [sym("+"), sym("now"), [sym("*"), sym("tc"), 1000000]]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), sym("sa_i"), 16]]],
                                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("rc"), -115], [sym("=="), sym("rc"), -114], [sym("=="), sym("rc"), -4]],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_acr_connect_wait", sym("fd"), sym("tmo_ms"), sym("deadline")], 0],
                                                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                                            ],
                                            [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [None]]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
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
                        [sym("!="), [sym("and"), sym("fw"), 7], 0],
                        [sym("!="), [sym("and"), sym("mw"), 7], 0],
                        [sym("!="), [sym("and"), sym("tw"), 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("max_b"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]],
                        [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("max_b"), 0], [sym(">"), sym("max_b"), 16777216]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                        [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                        [
                            sym("if"),
                            [sym("=="), sym("max_b"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                [sym("ret"), [sym("data"), "acr_d_reactor_empty"]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                                [sym("buf"), sym("i64"), 0],
                                [sym("mcap"), sym("i64"), 0],
                                [sym("deadline"), sym("i64"), -1],
                                [sym("rc"), sym("i64"), -1],
                                [
                                    sym("tslot"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                                        [sym("shl"), [sym("and"), sym("th"), 4095], 6]
                                    ]
                                ],
                                [sym("epp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]],
                                [sym("dtok"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16]],
                                [
                                    sym("wtok"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("dtok"), 0], [sym("!="), sym("epp"), 0], [sym("!="), sym("tmo_ms"), 0]],
                                        sym("dtok"),
                                        0
                                    ]
                                ],
                                [sym("dlp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                [sym("rel_used"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("dtok"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16, 0]
                            ],
                            [
                                sym("if"),
                                [sym("<="), sym("max_b"), 4096],
                                [sym("set!"), sym("buf"), sym("sbuf")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("max_b"), 4095], -4096]],
                                        [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                        [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [None]]]
                                    ],
                                    [sym("set!"), sym("buf"), sym("m")],
                                    [sym("set!"), sym("mcap"), sym("cap")]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("e0"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("epp"), 0],
                                                0,
                                                [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("rc"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("wtok"), 0],
                                            -11,
                                            [sym("sys"), sym("recvfrom"), sym("fd"), sym("buf"), sym("max_b"), 64, 0, 0]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("rc"), -11],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym(">"), sym("rc"), 0],
                                                    [sym("<"), sym("rc"), sym("max_b")],
                                                    [sym("!="), sym("epp"), 0],
                                                    [sym("<"), sym("e0"), 2147483648],
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 24], 1]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16, [sym("+"), sym("e0"), 1]]
                                            ],
                                            [sym("break")]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("tmo_ms"), 0], [sym("break")]],
                                [
                                    sym("let"),
                                    [[sym("wdl"), sym("i64"), -1], [sym("tk"), sym("i64"), sym("wtok")], [sym("relp"), sym("i64"), 0]],
                                    [sym("set!"), sym("wtok"), 0],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("tmo_ms"), 0],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rel_used"), 0],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("rel_used"), 1],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("dlp")],
                                                    0,
                                                    [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")], 1000000]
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
                                        [sym("and"), [sym(">"), sym("tmo_ms"), 0], [sym("=="), sym("relp"), 0], [sym("<"), sym("wdl"), 0]],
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
                                                    [sym("!="), sym("relp"), 0],
                                                    [
                                                        sym("call"),
                                                        "rt_acr_reactor_wait_fd_rel",
                                                        sym("fd"),
                                                        1,
                                                        sym("relp"),
                                                        [sym("+"), sym("th"), 1],
                                                        sym("tk")
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("tk"), 0],
                                                        [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 1, sym("wdl"), [sym("+"), sym("th"), 1]],
                                                        [
                                                            sym("call"),
                                                            "rt_acr_reactor_wait_fd_tok",
                                                            sym("fd"),
                                                            1,
                                                            sym("wdl"),
                                                            [sym("+"), sym("th"), 1],
                                                            sym("tk")
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("relp"), 0],
                                            [
                                                sym("let"),
                                                [[sym("d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dlp")], 0]]],
                                                [sym("if"), [sym(">"), sym("d"), 0], [sym("set!"), sym("deadline"), sym("d")]]
                                            ]
                                        ],
                                        [sym("if"), [sym("<="), sym("wr"), 0], [sym("break")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("rc"), 0],
                                    [
                                        sym("!="),
                                        [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 8], 131072],
                                        0
                                    ]
                                ],
                                [sym("set!"), sym("rc"), -1]
                            ],
                            [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            [
                                sym("if"),
                                [sym("<="), sym("rc"), 0],
                                [
                                    sym("progn"),
                                    [sym("if"), [sym(">"), sym("mcap"), 0], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                                    [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0], [sym("data"), "acr_d_reactor_empty"], [None]]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("out"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]]],
                                [sym("if"), [sym(">"), sym("mcap"), 0], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
                    [sym("dw"), sym("i64"), [sym("val->i64"), sym("data_str")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("fw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("dw"), 7], 5],
                    [sym("tailcall"), "rt_acr_tcp_xfer", sym("fd_val"), sym("data_str"), sym("timeout_ms_val"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("dw"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3]],
                        [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("dw"), 2]], 8]],
                        [sym("deadline"), sym("i64"), -1],
                        [sym("off"), sym("i64"), 0],
                        [sym("ok"), sym("i64"), 1]
                    ],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [
                        sym("while"),
                        [sym("<"), sym("off"), sym("slen")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("p"),
                                    sym("i64"),
                                    [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data_str")], 2], 16], sym("off")]
                                ],
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [sym("sys"), sym("sendto"), sym("fd"), sym("p"), [sym("-"), sym("slen"), sym("off")], 16448, 0, 0]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), -11],
                                [
                                    sym("let"),
                                    [[sym("wdl"), sym("i64"), -1]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tmo_ms"), 0],
                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("tmo_ms"), 0],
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
                                        [sym("and"), [sym(">"), sym("tmo_ms"), 0], [sym("<"), sym("wdl"), 0]],
                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("<="),
                                            [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 4, sym("wdl"), [sym("+"), sym("th"), 1]],
                                            0
                                        ],
                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                    ],
                                    [sym("continue")]
                                ]
                            ],
                            [sym("if"), [sym("<="), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                        ]
                    ],
                    [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                    [
                        sym("ret"),
                        [sym("if"), [sym("!="), sym("ok"), 0], [sym("fix-word"), [sym("shl"), sym("off"), 3]], [None]]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("let"),
                [
                    [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
                    [sym("sw"), sym("i64"), [sym("val->i64"), sym("spec")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("fw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("sw"), 7], 5],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [sym("tailcall"), "rt_acr_tcp_xfer", sym("fd_val"), sym("spec"), sym("timeout_ms_val"), 1]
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
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                [sym("ret"), 0]
            ],
            [sym("if"), [sym("<"), sym("deadline"), 0], [sym("ret"), 1]],
            [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                    sym("ret"),
                    [sym("if"), [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("deadline")]], 0, 1]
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
            [sym("if"), [sym("<="), sym("tmo_ms"), 0], [sym("ret"), -1]],
            [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [sym("if"), [sym("<"), sym("now"), 0], [sym("ret"), 0]],
                [
                    sym("ret"),
                    [
                        sym("+"),
                        sym("now"),
                        [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")], 1000000]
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
                    [sym("so"), sym("i64"), [sym("-"), sym("sw"), 5]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 0], 248], 104],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8], 5]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("e0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 16]],
                        [sym("e1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 24]],
                        [sym("e2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 32]],
                        [sym("e3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 40]],
                        [sym("e4"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 48]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("e0"), 7], 0],
                            [sym("!="), [sym("and"), sym("e1"), 7], 2],
                            [sym("!="), [sym("and"), sym("e2"), 7], 0],
                            [sym("!="), [sym("and"), sym("e3"), 7], 0],
                            [sym("!="), [sym("and"), sym("e4"), 7], 2]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("op"), sym("i64"), [sym("sar"), sym("e0"), 3]],
                            [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3]],
                            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]],
                            [sym("a"), sym("i64"), [sym("sar"), sym("e2"), 3]],
                            [sym("b"), sym("i64"), [sym("sar"), sym("e3"), 3]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("if"), [sym("=="), sym("op"), 1], 1, 0], sym("allow_file")],
                            [sym("ret"), [None]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("op"), 3],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), "rt_acr_uring_probe"], 3]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("op"), 4],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), "rt_acr_uring_shards"], 3]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("op"), 5],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), "rt_acr_uring_test_stat", sym("a")], 3]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("op"), 6],
                            [
                                sym("let"),
                                [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                                [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("shutdown"), sym("fd"), 1]]],
                                    [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                    [sym("ret"), [sym("if"), [sym("<"), sym("rc"), 0], [None], [sym("fix-word"), 0]]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("op"), 1],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_chk_cap", 2],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("po"),
                                            sym("i64"),
                                            [
                                                sym("-"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("spec")], 5]], 24],
                                                2
                                            ]
                                        ],
                                        [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                                        [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<"), sym("a"), 0], [sym("<="), sym("plen"), 0], [sym(">="), sym("plen"), 4096]],
                                        [sym("ret"), [sym("fix-word"), -8]]
                                    ],
                                    [
                                        sym("let-mv"),
                                        [[sym("cpath"), sym("i64")], [sym("_pcap"), sym("i64")]],
                                        [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                                        [sym("if"), [sym("=="), sym("cpath"), 0], [sym("ret"), [sym("fix-word"), -8]]],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("deadline"), sym("i64"), [sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]],
                                                [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                                                [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]
                                            ],
                                            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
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
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("spec")], 5]], 48],
                                                                        2
                                                                    ]
                                                                ],
                                                                8
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("ffd"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                            [sym("ret"), [sym("fix-word"), -8]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), [sym("+"), sym("rem"), sym("xlen")], 1152921504606846976],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("ffd")],
                                                            [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                            [sym("ret"), [sym("fix-word"), -8]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("ffd")],
                                                            [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                            [sym("ret"), [None]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [[sym("off"), sym("i64"), 0], [sym("ok"), sym("i64"), 1]],
                                                        [
                                                            sym("while"),
                                                            [sym("<"), sym("off"), sym("xlen")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                                                                [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [
                                                                        sym("xs"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("spec")], 5]], 48]
                                                                    ],
                                                                    [sym("p"), sym("i64"), [sym("+"), [sym("+"), [sym("-"), sym("xs"), 2], 16], sym("off")]],
                                                                    [sym("left"), sym("i64"), [sym("-"), sym("xlen"), sym("off")]],
                                                                    [sym("chunk"), sym("i64"), [sym("if"), [sym(">"), sym("left"), 262144], 262144, sym("left")]],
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
                                                                                [sym("or"), [sym(">"), sym("rem"), 0], [sym("<"), sym("chunk"), sym("left")]],
                                                                                49216,
                                                                                16448
                                                                            ],
                                                                            0,
                                                                            0
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("rc"), -11],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("tmo_ms"), 0],
                                                                            [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                                        ],
                                                                        [
                                                                            sym("let-mv"),
                                                                            [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                                                                            [
                                                                                sym("call"),
                                                                                "rt_acr_reactor_wait_op",
                                                                                sym("fd"),
                                                                                4,
                                                                                sym("deadline"),
                                                                                sym("tmo_ms"),
                                                                                [sym("+"), sym("th"), 1],
                                                                                0
                                                                            ],
                                                                            [sym("set!"), sym("deadline"), sym("d2")],
                                                                            [sym("if"), [sym("<="), sym("wr"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]]
                                                                        ],
                                                                        [sym("continue")]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym("<="), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
                                                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [[sym("stp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 0, sym("a")],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8, sym("deadline")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("sent"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("if"),
                                                                            [sym("!="), sym("ok"), 0],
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
                                                                            -1
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("sys-void"), sym("close"), sym("ffd")],
                                                                [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                                [
                                                                    sym("ret"),
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<"), sym("sent"), 0],
                                                                        [None],
                                                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("off"), sym("sent")], 3]]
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
                            [sym("=="), sym("op"), 2],
                            [
                                sym("let"),
                                [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                                [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("sfd"),
                                            sym("i64"),
                                            [sym("if"), [sym("=="), sym("a"), sym("th")], -1, [sym("call"), "rt_acr_tcp_fd_get", sym("a")]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("sfd"), 0],
                                        [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [None]]]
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
                                            [sym("if"), [sym("<"), sym("tot"), 0], [None], [sym("fix-word"), [sym("shl"), sym("tot"), 3]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), [None]]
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
                    [sym("nofollow"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 131072, 32768]],
                    [
                        sym("oflags"),
                        sym("i64"),
                        [
                            sym("or"),
                            526336,
                            [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], sym("nofollow"), 0]
                        ]
                    ],
                    [sym("ffd"), sym("i64"), [sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), 0]]
                ],
                [sym("if"), [sym("<"), sym("ffd"), 0], [sym("ret"), -1, 0]],
                [
                    sym("let*"),
                    [
                        [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                        [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("ffd"), sym("st_i")]],
                        [
                            sym("mode"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("<"), sym("src"), 0],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]
                            ]
                        ],
                        [
                            sym("fsize"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("<"), sym("src"), 0],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 8]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("src"), 0],
                            [sym("!="), [sym("and"), sym("mode"), 61440], 32768],
                            [sym("<"), sym("fsize"), 0],
                            [sym(">="), sym("fsize"), 1152921504606846976],
                            [sym(">"), sym("off"), sym("fsize")],
                            [
                                sym("and"),
                                [sym(">="), sym("cnt"), 0],
                                [sym(">"), sym("cnt"), [sym("-"), sym("fsize"), sym("off")]]
                            ]
                        ],
                        [sym("progn"), [sym("sys-void"), sym("close"), sym("ffd")], [sym("ret"), -1, 0]]
                    ],
                    [
                        sym("ret"),
                        sym("ffd"),
                        [sym("if"), [sym("<"), sym("cnt"), 0], [sym("-"), sym("fsize"), sym("off")], sym("cnt")]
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
                    [sym("tot"), sym("i64"), 0],
                    [sym("deadline"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8]],
                    [sym("ok"), sym("i64"), 1]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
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
                                    [sym("if"), [sym(">"), sym("rem"), 1048576], 1048576, sym("rem")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), -11],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("tmo_ms"), 0],
                                    [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                                    [
                                        sym("call"),
                                        "rt_acr_reactor_wait_op",
                                        sym("fd"),
                                        4,
                                        sym("deadline"),
                                        sym("tmo_ms"),
                                        [sym("+"), sym("th"), 1],
                                        0
                                    ],
                                    [sym("set!"), sym("deadline"), sym("d2")],
                                    [sym("if"), [sym("<="), sym("wr"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
                        [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("rc")]],
                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("ok"), 0],
                        [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0]
                    ],
                    [sym("set!"), sym("ok"), 0]
                ],
                [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0], sym("tot"), -1]]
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
                    [sym("pfds"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("deadline"), sym("i64"), [sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]],
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("prc"), sym("i64"), [sym("sys"), sym("pipe2"), sym("pfds"), 526336]]
                ],
                [sym("if"), [sym("<"), sym("prc"), 0], [sym("ret"), -1]],
                [
                    sym("let"),
                    [
                        [
                            sym("pr"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pfds")], 0]]
                        ],
                        [
                            sym("pw"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pfds")], 4]]
                        ],
                        [sym("tot"), sym("i64"), 0],
                        [sym("since"), sym("i64"), 0],
                        [sym("inpipe"), sym("i64"), 0],
                        [sym("eof"), sym("i64"), 0],
                        [sym("ok"), sym("i64"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("ok"), 0],
                        [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                            [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                        ],
                        [sym("if"), [sym(">="), sym("since"), 65536], [sym("set!"), sym("since"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("inpipe"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("!="), sym("eof"), 0],
                                        [sym("and"), [sym(">="), sym("cnt"), 0], [sym(">="), sym("tot"), sym("cnt")]]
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
                                                [sym("or"), [sym("<"), sym("cnt"), 0], [sym(">"), [sym("-"), sym("cnt"), sym("tot")], 65536]],
                                                65536,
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
                                                [sym("call"), "rt_acr_sys_splice", sym("sfd"), 0, sym("pw"), 0, sym("want"), 3]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rc"), -11],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tmo_ms"), 0],
                                                    [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                ],
                                                [
                                                    sym("let-mv"),
                                                    [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                                                    [
                                                        sym("call"),
                                                        "rt_acr_reactor_wait_op",
                                                        sym("sfd"),
                                                        1,
                                                        sym("deadline"),
                                                        sym("tmo_ms"),
                                                        [sym("+"), sym("sh"), 1],
                                                        [sym("+"), sym("th"), 1]
                                                    ],
                                                    [sym("set!"), sym("deadline"), sym("d2")],
                                                    [sym("if"), [sym("<="), sym("wr"), 0], [sym("set!"), sym("ok"), 0]]
                                                ],
                                                [sym("continue")]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rc"), 0],
                                            [
                                                sym("if"),
                                                [
                                                    sym("or"),
                                                    [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("sh")], 0],
                                                    [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("th")], 0]
                                                ],
                                                [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]],
                                                [sym("progn"), [sym("set!"), sym("eof"), 1], [sym("continue")]]
                                            ]
                                        ],
                                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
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
                                        [sym("call"), "rt_acr_sys_splice", sym("pr"), 0, sym("fd"), 0, sym("inpipe"), 3]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("rc"), -11],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("tmo_ms"), 0],
                                            [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                        ],
                                        [
                                            sym("let-mv"),
                                            [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                                            [
                                                sym("call"),
                                                "rt_acr_reactor_wait_op",
                                                sym("fd"),
                                                4,
                                                sym("deadline"),
                                                sym("tmo_ms"),
                                                [sym("+"), sym("th"), 1],
                                                [sym("+"), sym("sh"), 1]
                                            ],
                                            [sym("set!"), sym("deadline"), sym("d2")],
                                            [sym("if"), [sym("<="), sym("wr"), 0], [sym("set!"), sym("ok"), 0]]
                                        ],
                                        [sym("continue")]
                                    ]
                                ],
                                [sym("if"), [sym("<="), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
                                [sym("set!"), sym("inpipe"), [sym("-"), sym("inpipe"), sym("rc")]],
                                [sym("set!"), sym("since"), [sym("+"), sym("since"), sym("rc")]],
                                [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("rc")]]
                            ]
                        ]
                    ],
                    [sym("sys-void"), sym("close"), sym("pr")],
                    [sym("sys-void"), sym("close"), sym("pw")],
                    [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0], sym("tot"), -1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_uring_probe",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("android"), [sym("ret"), -38]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("params"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 128],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("params"), sym("i")]], 0, 0],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                        ],
                        [
                            sym("let"),
                            [[sym("rfd"), sym("i64"), [sym("call"), "rt_acr_sys_io_uring_setup", 4, sym("params")]]],
                            [sym("if"), [sym("<"), sym("rfd"), 0], [sym("ret"), sym("rfd")]],
                            [sym("sys-void"), sym("close"), sym("rfd")],
                            [sym("ret"), 1]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [[sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("fw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3]],
                        [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_take", sym("th")]]
                    ],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [sym("call-void"), "rt_acr_reactor_cancel_key_fd", [sym("+"), sym("th"), 1], sym("fd")],
                    [sym("sys-void"), sym("shutdown"), sym("fd"), 2],
                    [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                    [sym("ret"), [sym("true")]]
                ]
            ]
        ]
    ]

# Return Alien-S v2 routines for IPv6 parsing/formatting, IPv6 TCP, and non-blocking UDP.
# local
def xa_acr_reactor_v6_udp_routines():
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
                [sym("=="), sym("slen"), 9],
                [
                    sym("let"),
                    [
                        [sym("lc"), sym("i64"), [sym("val->i64"), [sym("data"), "acr_d_reactor_localhost"]]],
                        [sym("eq_p"), sym("i64"), 1],
                        [sym("k"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), 9],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("k")]],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("lc")], sym("k")]]
                            ],
                            [sym("progn"), [sym("set!"), sym("eq_p"), 0], [sym("break")]]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("eq_p"), 0],
                        [
                            sym("progn"),
                            [sym("memset"), [sym("i64->ptr"), sym("out16")], 0, 16],
                            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("out16")], 15, [sym("trunc"), sym("i8"), 1]],
                            [sym("ret"), 1]
                        ]
                    ]
                ]
            ],
            [sym("if"), [sym("or"), [sym("<"), sym("slen"), 2], [sym(">"), sym("slen"), 45]], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [sym("groups"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("ng"), sym("i64"), 0],
                    [sym("dc_idx"), sym("i64"), -1],
                    [sym("pos"), sym("i64"), 0]
                ],
                [sym("memset"), [sym("i64->ptr"), sym("groups")], 0, 16],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], 0]],
                        58
                    ],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], 1]],
                                58
                            ],
                            [sym("ret"), 0]
                        ],
                        [sym("set!"), sym("dc_idx"), 0],
                        [sym("set!"), sym("pos"), 2]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("slen")],
                    [sym("if"), [sym(">="), sym("ng"), 8], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [[sym("gstart"), sym("i64"), sym("pos")], [sym("gval"), sym("i64"), 0], [sym("nd"), sym("i64"), 0]],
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
                                    [sym("d"), sym("i64"), -1]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("c"), 48], [sym("<="), sym("c"), 57]],
                                    [sym("set!"), sym("d"), [sym("-"), sym("c"), 48]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("c"), 97], [sym("<="), sym("c"), 102]],
                                        [sym("set!"), sym("d"), [sym("-"), sym("c"), 87]],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym(">="), sym("c"), 65], [sym("<="), sym("c"), 70]],
                                            [sym("set!"), sym("d"), [sym("-"), sym("c"), 55]]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("<"), sym("d"), 0], [sym("break")]],
                                [sym("set!"), sym("gval"), [sym("or"), [sym("shl"), sym("gval"), 4], sym("d")]],
                                [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]],
                                [sym("if"), [sym(">"), sym("nd"), 4], [sym("ret"), 0]],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("nd"), 0], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("<"), sym("pos"), sym("slen")],
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                                    46
                                ]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("and"), [sym("=="), sym("ng"), 0], [sym("<"), sym("dc_idx"), 0]],
                                        [sym(">"), sym("ng"), 6]
                                    ],
                                    [sym("ret"), 0]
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
                                    [sym("if"), [sym("<"), sym("ip4"), 0], [sym("ret"), 0]],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("groups")],
                                        [sym("*"), sym("ng"), 2],
                                        [sym("trunc"), sym("i8"), [sym("and"), sym("ip4"), 255]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("groups")],
                                        [sym("+"), [sym("*"), sym("ng"), 2], 1],
                                        [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("ip4"), 8], 255]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("groups")],
                                        [sym("+"), [sym("*"), sym("ng"), 2], 2],
                                        [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("ip4"), 16], 255]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("groups")],
                                        [sym("+"), [sym("*"), sym("ng"), 2], 3],
                                        [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("ip4"), 24], 255]]
                                    ],
                                    [sym("set!"), sym("ng"), [sym("+"), sym("ng"), 2]],
                                    [sym("set!"), sym("pos"), sym("slen")],
                                    [sym("break")]
                                ]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("groups")],
                            [sym("*"), sym("ng"), 2],
                            [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("gval"), 8], 255]]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("groups")],
                            [sym("+"), [sym("*"), sym("ng"), 2], 1],
                            [sym("trunc"), sym("i8"), [sym("and"), sym("gval"), 255]]
                        ],
                        [sym("set!"), sym("ng"), [sym("+"), sym("ng"), 1]],
                        [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("break")]],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                                58
                            ],
                            [sym("ret"), 0]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                        [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                                58
                            ],
                            [
                                sym("progn"),
                                [sym("if"), [sym(">="), sym("dc_idx"), 0], [sym("ret"), 0]],
                                [sym("set!"), sym("dc_idx"), sym("ng")],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                                [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("break")]]
                            ]
                        ]
                    ]
                ],
                [sym("memset"), [sym("i64->ptr"), sym("out16")], 0, 16],
                [
                    sym("if"),
                    [sym("<"), sym("dc_idx"), 0],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), sym("ng"), 8], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), 16],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("out16")],
                                    sym("i"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("groups")], sym("i")]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [sym("ret"), 1]
                    ],
                    [
                        sym("progn"),
                        [sym("if"), [sym(">="), sym("ng"), 8], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [sym("head_b"), sym("i64"), [sym("*"), sym("dc_idx"), 2]],
                                [sym("zero_b"), sym("i64"), [sym("*"), [sym("-"), 8, sym("ng")], 2]],
                                [sym("tail_b"), sym("i64"), [sym("*"), [sym("-"), sym("ng"), sym("dc_idx")], 2]],
                                [sym("i"), sym("i64"), 0]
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
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("set!"), sym("i"), 0],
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
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("ret"), 1]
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
                    [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]],
                    [sym("pos"), sym("i64"), 0],
                    [sym("oct"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("oct"), 4],
                    [
                        sym("if"),
                        [sym(">"), sym("oct"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("pos"), [sym("trunc"), sym("i8"), 46]],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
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
                            [sym(">="), sym("v"), 100],
                            [
                                sym("let*"),
                                [
                                    [sym("d0"), sym("i64"), [sym("sdiv"), sym("v"), 100]],
                                    [sym("r0"), sym("i64"), [sym("-"), sym("v"), [sym("*"), sym("d0"), 100]]],
                                    [sym("d1"), sym("i64"), [sym("sdiv"), sym("r0"), 10]],
                                    [sym("d2"), sym("i64"), [sym("-"), sym("r0"), [sym("*"), sym("d1"), 10]]]
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("buf")],
                                    sym("pos"),
                                    [sym("trunc"), sym("i8"), [sym("+"), 48, sym("d0")]]
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("buf")],
                                    [sym("+"), sym("pos"), 1],
                                    [sym("trunc"), sym("i8"), [sym("+"), 48, sym("d1")]]
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("buf")],
                                    [sym("+"), sym("pos"), 2],
                                    [sym("trunc"), sym("i8"), [sym("+"), 48, sym("d2")]]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 3]]
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("v"), 10],
                                [
                                    sym("let*"),
                                    [
                                        [sym("d1"), sym("i64"), [sym("sdiv"), sym("v"), 10]],
                                        [sym("d2"), sym("i64"), [sym("-"), sym("v"), [sym("*"), sym("d1"), 10]]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("buf")],
                                        sym("pos"),
                                        [sym("trunc"), sym("i8"), [sym("+"), 48, sym("d1")]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("buf")],
                                        [sym("+"), sym("pos"), 1],
                                        [sym("trunc"), sym("i8"), [sym("+"), 48, sym("d2")]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 2]]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("buf")],
                                        sym("pos"),
                                        [sym("trunc"), sym("i8"), [sym("+"), 48, sym("v")]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("oct"), [sym("+"), sym("oct"), 1]]
                ],
                [sym("tailcall"), "rt_w1s_str_from_buf", sym("buf"), sym("pos")]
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
                    [sym("ws"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64]]],
                    [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                    [sym("i"), sym("i64"), 0],
                    [sym("best_pos"), sym("i64"), -1],
                    [sym("best_len"), sym("i64"), 0],
                    [sym("cur_pos"), sym("i64"), -1],
                    [sym("cur_len"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 8],
                    [
                        sym("let*"),
                        [
                            [
                                sym("hi"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr16")], [sym("*"), sym("i"), 2]]
                                ]
                            ],
                            [
                                sym("lo"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr16")], [sym("+"), [sym("*"), sym("i"), 2], 1]]
                                ]
                            ],
                            [sym("w"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8], sym("lo")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ws")], [sym("*"), sym("i"), 8], sym("w")],
                        [
                            sym("if"),
                            [sym("=="), sym("w"), 0],
                            [
                                sym("progn"),
                                [sym("if"), [sym("<"), sym("cur_pos"), 0], [sym("set!"), sym("cur_pos"), sym("i")]],
                                [sym("set!"), sym("cur_len"), [sym("+"), sym("cur_len"), 1]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("cur_len"), 2], [sym(">"), sym("cur_len"), sym("best_len")]],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("best_pos"), sym("cur_pos")],
                                        [sym("set!"), sym("best_len"), sym("cur_len")]
                                    ]
                                ]
                            ],
                            [sym("progn"), [sym("set!"), sym("cur_pos"), -1], [sym("set!"), sym("cur_len"), 0]]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("let"),
                    [[sym("pos"), sym("i64"), 0]],
                    [sym("set!"), sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 8],
                        [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("best_len"), 2], [sym("=="), sym("i"), sym("best_pos")]],
                            [
                                sym("progn"),
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("pos"), [sym("trunc"), sym("i8"), 58]],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("buf")],
                                    [sym("+"), sym("pos"), 1],
                                    [sym("trunc"), sym("i8"), 58]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 2]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("best_len")]],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("i"), 0],
                                [
                                    sym("not"),
                                    [
                                        sym("and"),
                                        [sym(">="), sym("best_len"), 2],
                                        [sym("=="), sym("i"), [sym("+"), sym("best_pos"), sym("best_len")]]
                                    ]
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("pos"), [sym("trunc"), sym("i8"), 58]],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("w"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], [sym("*"), sym("i"), 8]]
                                ],
                                [sym("started"), sym("i64"), 0],
                                [sym("sh"), sym("i64"), 12]
                            ],
                            [
                                sym("while"),
                                [sym(">="), sym("sh"), 0],
                                [
                                    sym("let"),
                                    [[sym("nib"), sym("i64"), [sym("and"), [sym("shr"), sym("w"), sym("sh")], 15]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("!="), sym("nib"), 0], [sym("!="), sym("started"), 0], [sym("=="), sym("sh"), 0]],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("ch"),
                                                    sym("i64"),
                                                    [sym("if"), [sym("<"), sym("nib"), 10], [sym("+"), 48, sym("nib")], [sym("+"), 87, sym("nib")]]
                                                ]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                [sym("i64->ptr"), sym("buf")],
                                                sym("pos"),
                                                [sym("trunc"), sym("i8"), sym("ch")]
                                            ],
                                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                                            [sym("set!"), sym("started"), 1]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("sh"), [sym("-"), sym("sh"), 4]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("tailcall"), "rt_w1s_str_from_buf", sym("buf"), sym("pos")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tcp6_listen",
            [[sym("port_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [[sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("pw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("raw_p"), sym("i64"), [sym("sar"), sym("pw"), 3]],
                        [sym("loopback"), sym("i64"), [sym("if"), [sym("<"), sym("raw_p"), 0], 0, 1]],
                        [
                            sym("port"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("raw_p"), 0], [sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 0], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("lfd"), sym("i64"), [sym("sys"), sym("socket"), 10, 526337, 0]]],
                        [sym("if"), [sym("<"), sym("lfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [
                                [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                                [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                                [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                            ],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                            [sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 28],
                            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 10]],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                2,
                                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("sa_i")],
                                3,
                                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("loopback"), 0],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 23, [sym("trunc"), sym("i8"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 28], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], 0, 28],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0, [sym("trunc"), sym("i32"), 28]],
                            [
                                sym("if"),
                                [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("lfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hi"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2]]
                                    ],
                                    [
                                        sym("lo"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3]]
                                    ],
                                    [sym("bport"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8], sym("lo")]],
                                    [sym("pub"), sym("val"), [sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                [sym("if"), [sym("=="), [sym("val->i64"), sym("pub")], 7], [sym("ret"), [None]]],
                                [sym("tailcall"), "rt_b_cons", sym("pub"), [sym("fix-word"), [sym("shl"), sym("bport"), 3]]]
                            ]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("hw"), sym("i64"), [sym("val->i64"), sym("host_str")]],
                    [sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("pw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2]],
                        [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8]],
                        [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 1], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]]],
                        [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 28],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [
                                    sym("call"),
                                    "rt_acr_parse_ipv6",
                                    [sym("+"), sym("ho"), 16],
                                    sym("hlen"),
                                    [sym("+"), sym("sa_i"), 8]
                                ],
                                0
                            ],
                            [sym("ret"), [None]]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 10, 526337, 0]]],
                            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                            [
                                sym("let"),
                                [
                                    [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                    [sym("deadline"), sym("i64"), -1]
                                ],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                                [sym("sys-void"), sym("setsockopt"), sym("fd"), 6, 1, sym("one_i"), 4],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 10]],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("sa_i")],
                                    2,
                                    [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("sa_i")],
                                    3,
                                    [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                                ],
                                [
                                    sym("if"),
                                    [sym(">"), sym("tmo_ms"), 0],
                                    [
                                        sym("let"),
                                        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("now"), 0],
                                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("tc"), sym("i64"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")]]],
                                            [sym("set!"), sym("deadline"), [sym("+"), sym("now"), [sym("*"), sym("tc"), 1000000]]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), sym("sa_i"), 28]]],
                                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("rc"), -115], [sym("=="), sym("rc"), -114], [sym("=="), sym("rc"), -4]],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_acr_connect_wait", sym("fd"), sym("tmo_ms"), sym("deadline")], 0],
                                                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                                            ],
                                            [sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [None]]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("hw"), sym("i64"), [sym("val->i64"), sym("host_str")]],
                    [sym("pw"), sym("i64"), [sym("val->i64"), sym("port_val")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("pw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2]],
                        [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8]],
                        [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 0], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                            [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                            [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("af"), sym("i64"), 0],
                            [sym("salen"), sym("i64"), 0]
                        ],
                        [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 28],
                        [
                            sym("if"),
                            [sym("=="), sym("hlen"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("af"), 2],
                                [sym("set!"), sym("salen"), 16],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 2]],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("sa_i")],
                                    2,
                                    [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("sa_i")],
                                    3,
                                    [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                                ],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("sa_i")], 4, [sym("trunc"), sym("i32"), 0]]
                            ],
                            [
                                sym("let"),
                                [[sym("ip4"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16], sym("hlen")]]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("ip4"), 0],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("af"), 2],
                                        [sym("set!"), sym("salen"), 16],
                                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 2]],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("sa_i")],
                                            2,
                                            [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("sa_i")],
                                            3,
                                            [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("sa_i")],
                                            4,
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
                                                [sym("+"), sym("ho"), 16],
                                                sym("hlen"),
                                                [sym("+"), sym("sa_i"), 8]
                                            ],
                                            0
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("af"), 10],
                                            [sym("set!"), sym("salen"), 28],
                                            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 10]],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                [sym("i64->ptr"), sym("sa_i")],
                                                2,
                                                [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                [sym("i64->ptr"), sym("sa_i")],
                                                3,
                                                [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                                            ]
                                        ],
                                        [sym("ret"), [None]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), sym("af"), 526338, 0]]],
                            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("bind"), sym("fd"), sym("sa_i"), sym("salen")], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                            ],
                            [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], 0, 28],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0, [sym("trunc"), sym("i32"), 28]],
                            [
                                sym("if"),
                                [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("fd"), sym("sa_out_i"), sym("alen_i")], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hi"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2]]
                                    ],
                                    [
                                        sym("lo"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3]]
                                    ],
                                    [sym("bport"), sym("i64"), [sym("or"), [sym("shl"), sym("hi"), 8], sym("lo")]],
                                    [sym("pub"), sym("val"), [sym("call"), "rt_acr_tcp_fd_publish", sym("fd")]]
                                ],
                                [sym("if"), [sym("=="), [sym("val->i64"), sym("pub")], 7], [sym("ret"), [None]]],
                                [sym("tailcall"), "rt_b_cons", sym("pub"), [sym("fix-word"), [sym("shl"), sym("bport"), 3]]]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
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
                        [sym("!="), [sym("and"), sym("fw"), 7], 0],
                        [sym("!="), [sym("and"), sym("pw"), 7], 0],
                        [sym("!="), [sym("and"), sym("tw"), 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("hw"), 7], 2], [sym("!="), [sym("and"), sym("dw"), 7], 2]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ho"), sym("i64"), [sym("-"), sym("hw"), 2]],
                        [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8]],
                        [sym("port"), sym("i64"), [sym("sar"), sym("pw"), 3]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("port"), 1], [sym(">"), sym("port"), 65535]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]], [sym("salen"), sym("i64"), 0]],
                        [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 28],
                        [
                            sym("let"),
                            [[sym("ip4"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16], sym("hlen")]]],
                            [
                                sym("if"),
                                [sym(">="), sym("ip4"), 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("salen"), 16],
                                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 2]],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("sa_i")],
                                        2,
                                        [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("sa_i")],
                                        3,
                                        [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("sa_i")],
                                        4,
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
                                            [sym("+"), sym("ho"), 16],
                                            sym("hlen"),
                                            [sym("+"), sym("sa_i"), 8]
                                        ],
                                        0
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("salen"), 28],
                                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0, [sym("trunc"), sym("i16"), 10]],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("sa_i")],
                                            2,
                                            [sym("trunc"), sym("i8"), [sym("and"), [sym("shr"), sym("port"), 8], 255]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("sa_i")],
                                            3,
                                            [sym("trunc"), sym("i8"), [sym("and"), sym("port"), 255]]
                                        ]
                                    ],
                                    [sym("ret"), [None]]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3]],
                                [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]],
                                [sym("deadline"), sym("i64"), -1],
                                [sym("rc"), sym("i64"), -1]
                            ],
                            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let*"),
                                    [
                                        [sym("doff"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_str")], 2]],
                                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("doff")], 8]]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("rc"),
                                        [
                                            sym("sys"),
                                            sym("sendto"),
                                            sym("fd"),
                                            [sym("+"), sym("doff"), 16],
                                            sym("slen"),
                                            16448,
                                            sym("sa_i"),
                                            sym("salen")
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                [sym("if"), [sym("!="), sym("rc"), -11], [sym("break")]],
                                [sym("if"), [sym("=="), sym("tmo_ms"), 0], [sym("break")]],
                                [
                                    sym("let"),
                                    [[sym("wdl"), sym("i64"), -1]],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("tmo_ms"), 0],
                                        [
                                            sym("let-mv"),
                                            [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                                            [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                                            [sym("set!"), sym("deadline"), sym("d2")],
                                            [sym("set!"), sym("wdl"), sym("w2")]
                                        ]
                                    ],
                                    [sym("if"), [sym("and"), [sym(">"), sym("tmo_ms"), 0], [sym("<"), sym("wdl"), 0]], [sym("break")]],
                                    [
                                        sym("if"),
                                        [
                                            sym("<="),
                                            [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 4, sym("wdl"), [sym("+"), sym("th"), 1]],
                                            0
                                        ],
                                        [sym("break")]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            [
                                sym("ret"),
                                [sym("if"), [sym("<"), sym("rc"), 0], [None], [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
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
                        [sym("!="), [sym("and"), sym("fw"), 7], 0],
                        [sym("!="), [sym("and"), sym("mw"), 7], 0],
                        [sym("!="), [sym("and"), sym("tw"), 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("max_b"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("max_b"), 0], [sym(">"), sym("max_b"), 16777216]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3]],
                            [sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]
                        ],
                        [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [
                                [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                                [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                                [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                [sym("buf"), sym("i64"), 0],
                                [sym("mcap"), sym("i64"), 0],
                                [sym("deadline"), sym("i64"), -1],
                                [sym("rc"), sym("i64"), -1]
                            ],
                            [
                                sym("if"),
                                [sym("<="), sym("max_b"), 4096],
                                [sym("set!"), sym("buf"), sym("sbuf")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("max_b"), 4095], -4096]],
                                        [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                        [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [None]]]
                                    ],
                                    [sym("set!"), sym("buf"), sym("m")],
                                    [sym("set!"), sym("mcap"), sym("cap")]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [sym("memset"), [sym("i64->ptr"), sym("sa_i")], 0, 128],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0, [sym("trunc"), sym("i32"), 128]],
                                [
                                    sym("set!"),
                                    sym("rc"),
                                    [sym("sys"), sym("recvfrom"), sym("fd"), sym("buf"), sym("max_b"), 64, sym("sa_i"), sym("alen_i")]
                                ],
                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                [sym("if"), [sym("!="), sym("rc"), -11], [sym("break")]],
                                [sym("if"), [sym("=="), sym("tmo_ms"), 0], [sym("break")]],
                                [
                                    sym("let"),
                                    [[sym("wdl"), sym("i64"), -1]],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("tmo_ms"), 0],
                                        [
                                            sym("let-mv"),
                                            [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                                            [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                                            [sym("set!"), sym("deadline"), sym("d2")],
                                            [sym("set!"), sym("wdl"), sym("w2")]
                                        ]
                                    ],
                                    [sym("if"), [sym("and"), [sym(">"), sym("tmo_ms"), 0], [sym("<"), sym("wdl"), 0]], [sym("break")]],
                                    [
                                        sym("if"),
                                        [
                                            sym("<="),
                                            [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 1, sym("wdl"), [sym("+"), sym("th"), 1]],
                                            0
                                        ],
                                        [sym("break")]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            [
                                sym("if"),
                                [sym("<"), sym("rc"), 0],
                                [
                                    sym("progn"),
                                    [sym("if"), [sym(">"), sym("mcap"), 0], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                                    [sym("ret"), [None]]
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
                                            [sym("=="), sym("rc"), 0],
                                            [sym("data"), "acr_d_reactor_empty"],
                                            [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym(">"), sym("mcap"), 0], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("fam"),
                                            sym("i64"),
                                            [
                                                sym("and"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("sa_i")], 0]],
                                                65535
                                            ]
                                        ],
                                        [
                                            sym("phi"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 2]]
                                        ],
                                        [
                                            sym("plo"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_i")], 3]]
                                        ],
                                        [sym("pport"), sym("i64"), [sym("or"), [sym("shl"), sym("phi"), 8], sym("plo")]],
                                        [
                                            sym("peer_ip"),
                                            sym("val"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("fam"), 2],
                                                [sym("call"), "rt_acr_fmt_ipv4", [sym("+"), sym("sa_i"), 4]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("fam"), 10],
                                                    [sym("call"), "rt_acr_fmt_ipv6", [sym("+"), sym("sa_i"), 8]],
                                                    [sym("data"), "acr_d_reactor_empty"]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("l2"),
                                            sym("val"),
                                            [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("pport"), 3]], [None]]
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
    ]

# Return additional static .data forms for distributed node diagnostics and ALNODE02 handshake labels.
# local
def xa_acr_reactor_node_data_forms():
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
        [sym("data"), "acr_d_node_magic", "raw", [65, 76, 78, 79, 68, 69, 48, 50]],
        [sym("data"), "acr_d_node_lbl_c", "raw", [65, 76, 78, 79, 68, 69, 45, 67]],
        [sym("data"), "acr_d_node_lbl_s", "raw", [65, 76, 78, 79, 68, 69, 45, 83]]
    ]

# Return Alien-S v2 routines for ACR distributed node-listen, node-connect and remote send primitives.
# local
def xa_acr_reactor_node_routines():
    return [
        [
            sym("routine"),
            "rt_acr_node_backoff",
            [[sym("wake_ns"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("act"), 0],
                    [
                        sym("let"),
                        [[sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                        [sym("store"), sym("i64"), sym("ts"), 0, 0],
                        [sym("store"), sym("i64"), sym("ts"), 8, 50000],
                        [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("w"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0]
                        ],
                        [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40]],
                        [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928]], 0, 2],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122936]], 0, sym("wake_ns")],
                    [
                        sym("call-void"),
                        "rt_acr_ctx_switch",
                        [sym("+"), sym("act"), 24],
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
                [[sym("lk"), sym("i64"), [sym("+"), sym("peer"), 16]]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0], 0],
                        [
                            sym("let-mv"),
                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0, 0, 1],
                            [sym("if"), sym("ok"), [sym("ret"), 0]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                            [sym("ret"), -1]
                        ],
                        [sym("call-void"), "rt_acr_node_backoff", [sym("+"), sym("now"), 50000]]
                    ]
                ],
                [sym("ret"), -1]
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
                    [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                    [sym("ret"), 0]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("wms"),
                            sym("i64"),
                            [sym("sdiv"), [sym("+"), [sym("-"), sym("dl_ns"), sym("now")], 999999], 1000000]
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_acr_reactor_wait_fd",
                        sym("fd"),
                        sym("events"),
                        [sym("if"), [sym("<"), sym("wms"), 1], 1, sym("wms")]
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
                [[sym("off"), sym("i64"), 0], [sym("rc"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("n")],
                    [
                        sym("if"),
                        [sym("!="), sym("is_write"), 0],
                        [
                            sym("set!"),
                            sym("rc"),
                            [
                                sym("sys"),
                                sym("sendto"),
                                sym("fd"),
                                [sym("+"), sym("buf"), sym("off")],
                                [sym("-"), sym("n"), sym("off")],
                                16448,
                                0,
                                0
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
                                64,
                                0,
                                0
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("rc"), 0],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                        [
                            sym("if"),
                            [sym("!="), sym("rc"), -4],
                            [
                                sym("progn"),
                                [sym("if"), [sym("=="), sym("rc"), 0], [sym("ret"), sym("off"), 0]],
                                [sym("if"), [sym("!="), sym("rc"), -11], [sym("ret"), sym("off"), sym("rc")]],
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
                                                [sym("if"), [sym("!="), sym("is_write"), 0], 4, 1],
                                                sym("dl_ns")
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("wr"), 0], [sym("ret"), sym("off"), -11]],
                                    [sym("if"), [sym("<"), sym("wr"), 0], [sym("ret"), sym("off"), sym("wr")]]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), sym("off"), 1]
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
                [sym("if"), [sym("=="), sym("ck_p"), 0], [sym("ret"), 0]]
            ],
            [
                sym("let*"),
                [
                    [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 40]]],
                    [sym("ns_p"), sym("i64"), [sym("+"), sym("sbuf"), 8]],
                    [sym("cbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64]]],
                    [sym("cmac_p"), sym("i64"), [sym("+"), sym("cbuf"), 32]],
                    [sym("smac_rx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                    [sym("smac_exp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                    [sym("now1"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
                ],
                [sym("if"), [sym("<"), sym("now1"), 0], [sym("ret"), 5]],
                [
                    sym("let-mv"),
                    [[sym("g1"), sym("i64")], [sym("s1"), sym("i64")]],
                    [
                        sym("call"),
                        "rt_acr_node_xfer",
                        sym("fd"),
                        sym("sbuf"),
                        40,
                        0,
                        [sym("+"), sym("now1"), 5000000000]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("s1"), 1],
                        [
                            sym("progn"),
                            [sym("if"), [sym(">"), sym("g1"), 0], [sym("ret"), 4]],
                            [sym("if"), [sym("=="), sym("s1"), 0], [sym("ret"), 2]],
                            [sym("if"), [sym("=="), sym("s1"), -11], [sym("ret"), 3]],
                            [sym("ret"), 5]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sbuf")], 0],
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "acr_d_node_magic"]]],
                            0
                        ]
                    ],
                    [sym("ret"), 0]
                ],
                [sym("if"), [sym("!="), [sym("sys"), sym("getrandom"), sym("cbuf"), 32, 0], 32], [sym("ret"), 0]],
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
                        0
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("let"),
                    [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                    [sym("if"), [sym("<"), sym("now2"), 0], [sym("ret"), 5]],
                    [
                        sym("let-mv"),
                        [[sym("g2"), sym("i64")], [sym("s2"), sym("i64")]],
                        [
                            sym("call"),
                            "rt_acr_node_xfer",
                            sym("fd"),
                            sym("cbuf"),
                            64,
                            1,
                            [sym("+"), sym("now2"), 5000000000]
                        ],
                        [sym("if"), [sym("!="), sym("s2"), 1], [sym("ret"), 5]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("now3"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                    [sym("if"), [sym("<"), sym("now3"), 0], [sym("ret"), 5]],
                    [
                        sym("let-mv"),
                        [[sym("g3"), sym("i64")], [sym("s3"), sym("i64")]],
                        [
                            sym("call"),
                            "rt_acr_node_xfer",
                            sym("fd"),
                            sym("smac_rx"),
                            32,
                            0,
                            [sym("+"), sym("now3"), 5000000000]
                        ],
                        [sym("if"), [sym("!="), sym("s3"), 1], [sym("ret"), [sym("if"), [sym(">"), sym("g3"), 0], 2, 0]]]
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
                        0
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w2p_ct_eq", sym("smac_exp"), sym("smac_rx"), 32], 0],
                    [sym("ret"), 0]
                ],
                [sym("ret"), 1]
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
                [[sym("one"), sym("ptr"), [sym("alloca"), 8]], [sym("sa"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i32"), sym("one"), 0, [sym("trunc"), sym("i32"), 1]],
                [sym("sys-void"), sym("setsockopt"), sym("fd"), 6, 1, [sym("ptr->i64"), sym("one")], 4],
                [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0], 16],
                [sym("store"), sym("i16"), sym("sa"), 0, [sym("trunc"), sym("i16"), 2]],
                [sym("store"), sym("i8"), sym("sa"), 2, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8]]],
                [sym("store"), sym("i8"), sym("sa"), 3, [sym("trunc"), sym("i8"), sym("pi")]],
                [sym("store"), sym("i32"), sym("sa"), 4, [sym("trunc"), sym("i32"), sym("ip")]],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16]]],
                    [
                        sym("if"),
                        [sym("!="), sym("rc"), 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("rc"), -115], [sym("!="), sym("rc"), -114], [sym("!="), sym("rc"), -4]],
                                [sym("ret"), 6]
                            ],
                            [
                                sym("let"),
                                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                [sym("if"), [sym("<"), sym("now"), 0], [sym("ret"), 6]],
                                [
                                    sym("if"),
                                    [
                                        sym("=="),
                                        [sym("call"), "rt_acr_connect_wait", sym("fd"), 10000, [sym("+"), sym("now"), 10000000000]],
                                        0
                                    ],
                                    [sym("ret"), 6]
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
                    [sym("bkt"), sym("i64"), [sym("and"), sym("ni"), 255]],
                    [sym("bkts_i"), sym("i64"), [sym("sym-addr"), "rt_peer_buckets"]],
                    [sym("peer"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("plk")],
                [sym("call-void"), "rt_w2p_tc_lock_set", 64],
                [
                    sym("let"),
                    [
                        [
                            sym("cur"),
                            sym("i64"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("ni")],
                            [sym("break")]
                        ],
                        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("cur"), 0],
                        [sym("set!"), sym("peer"), sym("cur")],
                        [
                            sym("let"),
                            [[sym("new_p"), sym("i64"), [sym("call"), "rt_perm_alloc_try", 48]]],
                            [
                                sym("if"),
                                [sym("!="), sym("new_p"), 0],
                                [
                                    sym("let"),
                                    [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("new_p")]]],
                                    [sym("store"), sym("i64"), sym("np"), 0, sym("ni")],
                                    [sym("store-rel"), sym("i64"), sym("np"), 8, -1],
                                    [sym("store"), sym("i64"), sym("np"), 16, 0],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("np"),
                                        24,
                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0]
                                    ],
                                    [sym("store-rel"), sym("i64"), sym("np"), 32, 0],
                                    [sym("store"), sym("i64"), sym("np"), 40, 0],
                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0, sym("new_p")],
                                    [sym("set!"), sym("peer"), sym("new_p")]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w2p_tc_lock_clr", 64],
                [sym("call-void"), "rt_spin_unlock", sym("plk")],
                [sym("ret"), sym("peer")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_node_drop_fd_locked",
            [[sym("peer"), sym("i64")], [sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, -1],
            [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
            [sym("sys-void"), sym("shutdown"), sym("fd"), 2]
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
                    [sym("mh"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56]]],
                    [sym("iov"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                    [sym("lk"), sym("i64"), [sym("+"), sym("peer"), 16]],
                    [sym("total"), sym("i64"), [sym("+"), sym("plen"), 12]],
                    [sym("dl"), sym("i64"), 0],
                    [sym("off"), sym("i64"), 0],
                    [sym("got"), sym("i64"), 0],
                    [sym("fd"), sym("i64"), -1]
                ],
                [sym("memset"), [sym("i64->ptr"), sym("mh")], [sym("trunc"), sym("i8"), 0], 56],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 16, sym("iov")],
                [
                    sym("while"),
                    [sym("=="), sym("got"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0], 0],
                        [
                            sym("let-mv"),
                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0, 0, 1],
                            [sym("if"), sym("ok"), [sym("set!"), sym("got"), 1]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("got"), 0],
                        [
                            sym("let"),
                            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                            [sym("if"), [sym("<"), sym("now"), 0], [sym("ret"), 1]],
                            [sym("if"), [sym("=="), sym("dl"), 0], [sym("set!"), sym("dl"), [sym("+"), sym("now"), 999999999]]],
                            [sym("if"), [sym(">="), sym("now"), sym("dl")], [sym("ret"), 1]],
                            [sym("call-void"), "rt_acr_node_backoff", [sym("+"), sym("now"), 50000]]
                        ]
                    ]
                ],
                [sym("set!"), sym("fd"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8]],
                [
                    sym("if"),
                    [sym("<"), sym("fd"), 0],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 1]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("<"), sym("off"), 12],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 0, [sym("+"), sym("hdr"), sym("off")]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 8, [sym("-"), 12, sym("off")]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 16, [sym("+"), sym("enc"), 24]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 24, sym("plen")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("mh")],
                                24,
                                [sym("if"), [sym(">"), sym("plen"), 0], 2, 1]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("iov")],
                                0,
                                [sym("+"), [sym("+"), sym("enc"), 12], sym("off")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 8, [sym("-"), sym("total"), sym("off")]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 24, 1]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_sys_sendmsg", sym("fd"), sym("mh"), 16448]]],
                        [
                            sym("if"),
                            [sym(">"), sym("rc"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("off"), sym("total")],
                                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("rc"), -4],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rc"), -11],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("dl"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("now0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                                    [
                                                        sym("set!"),
                                                        sym("dl"),
                                                        [sym("if"), [sym("<"), sym("now0"), 0], 1, [sym("+"), sym("now0"), 999999999]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">"), [sym("call"), "rt_acr_node_wait_dl", sym("fd"), 4, sym("dl")], 0],
                                                [sym("continue")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [sym("pnid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("peer")], 0]],
                                            [sym("cgen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32]]
                                        ],
                                        [sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("fd")],
                                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                        [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("pnid"), sym("cgen")],
                                        [sym("ret"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 1]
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
                    [sym("=="), sym("peer"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_no_peer"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("call-void"), "rt_acr_reactor_ensure"],
                [
                    sym("let*"),
                    [
                        [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg"), 1]],
                        [
                            sym("plen"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16], 4294967295]
                        ],
                        [sym("hdr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("hdr")],
                        0,
                        [sym("trunc"), sym("i32"), sym("plen")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hdr")], 4, sym("raw_pid")],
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
                            [sym("!="), sym("st"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_send_err"]],
                                [sym("ret"), [None]]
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
                [sym("if"), [sym("<"), sym("now0"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("dl"), sym("i64"), [sym("+"), sym("now0"), 999999999]],
                        [sym("lk"), sym("i64"), [sym("+"), sym("peer"), 16]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_node_lock_peer", sym("peer"), sym("dl")], 0],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8]],
                            [sym("cgen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("fd"), 0], [sym("<="), sym("cgen"), 0]],
                            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0]]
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
                                0
                            ],
                            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), -1]]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("cbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                                [sym("mh"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56]]],
                                [sym("iov"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("off"), sym("i64"), 0]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("cbuf")],
                                0,
                                [sym("trunc"), sym("i32"), 2147483649]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 4, sym("raw_pid")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 12, sym("my_node")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 20, sym("my_lid")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 28, sym("ref")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cbuf")], 36, 0],
                            [sym("memset"), [sym("i64->ptr"), sym("mh")], [sym("trunc"), sym("i8"), 0], 56],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 16, sym("iov")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mh")], 24, 1],
                            [
                                sym("while"),
                                [sym("<"), sym("off"), 44],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 0, [sym("+"), sym("cbuf"), sym("off")]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("iov")], 8, [sym("-"), 44, sym("off")]],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_sys_sendmsg", sym("fd"), sym("mh"), 16448]]],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("rc"), 0],
                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("rc"), -4],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("rc"), -11],
                                                    [
                                                        sym("if"),
                                                        [sym(">"), [sym("call"), "rt_acr_node_wait_dl", sym("fd"), 4, sym("dl")], 0],
                                                        [sym("continue")]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("fd")],
                                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("dst_node"), sym("cgen")],
                                                [sym("ret"), 2]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("ret"), 1]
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
                [sym("if"), [sym("<"), sym("now0"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("dl"), sym("i64"), [sym("+"), sym("now0"), sym("timeout_ns")]],
                        [sym("off"), sym("i64"), 0],
                        [sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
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
                                        64,
                                        0,
                                        0
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("rc"), 0],
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("rc"), -4],
                                    [
                                        sym("progn"),
                                        [sym("if"), [sym("or"), [sym("=="), sym("rc"), 0], [sym("!="), sym("rc"), -11]], [sym("ret"), 0]],
                                        [
                                            sym("let"),
                                            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl")]],
                                                [sym("ret"), 0]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("rem"), sym("i64"), [sym("-"), sym("dl"), sym("now")]]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0, [sym("udiv"), sym("rem"), 1000000000]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8, [sym("urem"), sym("rem"), 1000000000]],
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("pfd_i")],
                                                    0,
                                                    [sym("trunc"), sym("i32"), sym("fd")]
                                                ],
                                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 4, [sym("trunc"), sym("i16"), 1]],
                                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6, [sym("trunc"), sym("i16"), 0]],
                                                [
                                                    sym("let"),
                                                    [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd_i"), 1, sym("ts_i"), 0, 8]]],
                                                    [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                                                    [sym("if"), [sym("<="), sym("prc"), 0], [sym("ret"), 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), 1]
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
                    [sym("off"), sym("i64"), 0],
                    [sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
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
                                    16448,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("rc"), 0],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                            [
                                sym("if"),
                                [sym("!="), sym("rc"), -4],
                                [
                                    sym("progn"),
                                    [sym("if"), [sym("!="), sym("rc"), -11], [sym("ret"), -1]],
                                    [
                                        sym("let"),
                                        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                                            [sym("ret"), [sym("if"), [sym(">"), sym("off"), 0], -1, 0]]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0, [sym("udiv"), sym("rem"), 1000000000]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8, [sym("urem"), sym("rem"), 1000000000]],
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                [sym("i64->ptr"), sym("pfd_i")],
                                                0,
                                                [sym("trunc"), sym("i32"), sym("fd")]
                                            ],
                                            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 4, [sym("trunc"), sym("i16"), 4]],
                                            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6, [sym("trunc"), sym("i16"), 0]],
                                            [
                                                sym("let"),
                                                [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd_i"), 1, sym("ts_i"), 0, 8]]],
                                                [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                                                [sym("if"), [sym("=="), sym("prc"), 0], [sym("ret"), [sym("if"), [sym(">"), sym("off"), 0], -1, 0]]],
                                                [sym("if"), [sym("<"), sym("prc"), 0], [sym("ret"), -1]],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("rev"),
                                                            sym("i64"),
                                                            [
                                                                sym("and"),
                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6]],
                                                                65535
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56], 0], [sym("ret"), -1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_ctrl_alloc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_ctrl_fl_lock"]],
                    [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_ctrl_fl_head"]],
                    [sym("n"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]],
                [
                    sym("if"),
                    [sym("!="), sym("n"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("fl")],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 64]]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_ctrl_free",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("job"), 0], [sym("ret")]],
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
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0, sym("job")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_ctrl_worker_entry",
            [[sym("unused"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("qlk"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_lock"]],
                    [sym("qhd"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_head"]],
                    [sym("qtl"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_tail"]],
                    [sym("qft"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_futex"]],
                    [sym("qln"), sym("i64"), [sym("sym-addr"), "acr_ctrl_q_len"]],
                    [sym("fbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("job"), sym("i64"), 0], [sym("seq"), sym("i64"), 0]],
                        [sym("call-void"), "rt_spin_lock", sym("qlk")],
                        [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("job"), 0],
                            [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0, sym("nxt")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("nxt"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0, 0]
                                ],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qln")], 0, -1]
                            ],
                            [sym("set!"), sym("seq"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0]]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("qlk")],
                        [
                            sym("if"),
                            [sym("=="), sym("job"), 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("futex"), sym("qft"), 128, sym("seq"), 0, 0, 0],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]],
                                [sym("kind"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 8]],
                                [sym("a0"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 16]],
                                [sym("a1"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 24]],
                                [sym("a2"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 32]],
                                [sym("a3"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 40]],
                                [sym("a4"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 48]],
                                [sym("a5"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 56]]
                            ],
                            [sym("call-void"), "rt_acr_ctrl_free", sym("job")],
                            [
                                sym("if"),
                                [sym("=="), sym("kind"), 1],
                                [
                                    sym("let"),
                                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("a0"), 0], [sym(">="), sym("now"), 0]],
                                        [
                                            sym("let"),
                                            [[sym("dl"), sym("i64"), [sym("+"), sym("now"), 250000000]]],
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                [sym("i64->ptr"), sym("fbuf")],
                                                0,
                                                [sym("trunc"), sym("i32"), 2147483650]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 4, sym("a1")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 12, sym("a2")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 20, sym("a3")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 28, sym("a4")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 36, 0],
                                            [sym("call-void"), "rt_spin_lock", sym("a0")],
                                            [
                                                sym("let"),
                                                [[sym("cfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("a0")], 8]]],
                                                [
                                                    sym("if"),
                                                    [sym(">="), sym("cfd"), 0],
                                                    [
                                                        sym("if"),
                                                        [sym("<="), [sym("call"), "rt_acr_ctrl_write_exact", sym("cfd"), sym("fbuf"), 44, sym("dl")], 0],
                                                        [sym("sys-void"), sym("shutdown"), sym("cfd"), 2]
                                                    ]
                                                ]
                                            ],
                                            [sym("call-void"), "rt_spin_unlock", sym("a0")]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("a0"), 0], [sym("call-void"), "rt_acr_conn_release", sym("a0")]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("kind"), 2],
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
                                            [sym("!="), sym("peer"), 0],
                                            [sym(">="), sym("now"), 0],
                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("a5")],
                                            [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], 0]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("dl"), sym("i64"), [sym("+"), sym("now"), 250000000]]],
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                [sym("i64->ptr"), sym("fbuf")],
                                                0,
                                                [sym("trunc"), sym("i32"), 2147483651]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 4, sym("a1")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 12, sym("a4")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 20, sym("a2")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 28, sym("a3")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fbuf")], 36, 0],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_acr_node_lock_peer", sym("peer"), sym("dl")], 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("pfd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8]],
                                                        [sym("pgen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32]],
                                                        [sym("dropped"), sym("i64"), 0]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym(">="), sym("pfd"), 0], [sym("=="), sym("pgen"), sym("a5")]],
                                                        [
                                                            sym("if"),
                                                            [sym("<"), [sym("call"), "rt_acr_ctrl_write_exact", sym("pfd"), sym("fbuf"), 44, sym("dl")], 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("pfd")],
                                                                [sym("set!"), sym("dropped"), 1]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("dropped"), 0],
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
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0],
                    0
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
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0],
                        0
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
                                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("tc"), 0],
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
                                        0,
                                        sym("tc"),
                                        sym("tid_out")
                                    ],
                                    0
                                ],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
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
                                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("tc"), 0],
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
                                        0,
                                        sym("tc"),
                                        sym("tid_out")
                                    ],
                                    0
                                ],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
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
                            [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
                            ],
                            [sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("tc"),
                                        sym("i64"),
                                        [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 65536], 0, 0, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("tc"), 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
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
                                                0,
                                                [sym("+"), sym("stk"), 524272],
                                                sym("tc")
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("tid"), 0],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                            [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                            [sym("ret")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0, 1],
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
            [sym("if"), [sym("=="), sym("job"), 0], [sym("ret"), 0]],
            [sym("call-void"), "rt_acr_ctrl_ensure"],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0],
                    0
                ],
                [sym("ret"), 0]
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
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0, 0],
                [sym("call-void"), "rt_spin_lock", sym("qlk")],
                [
                    sym("if"),
                    [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qln")], 0], 16384],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("qlk")], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [[sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tl"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0, sym("job")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0, sym("job")]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 0, sym("job")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0, sym("job")]
                        ]
                    ]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qln")], 0, 1],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0, 1],
                [sym("call-void"), "rt_spin_unlock", sym("qlk")],
                [sym("sys-void"), sym("futex"), sym("qft"), 129, 1, 0, 0, 0],
                [sym("ret"), 1]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("job"), sym("i64"), [sym("call"), "rt_acr_ctrl_alloc"]]],
                [
                    sym("if"),
                    [sym("=="), sym("job"), 0],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), sym("conn"), 0], [sym("call-void"), "rt_acr_conn_release", sym("conn")]],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]]],
                    [sym("store"), sym("i64"), sym("jp"), 8, 1],
                    [sym("store"), sym("i64"), sym("jp"), 16, sym("conn")],
                    [sym("store"), sym("i64"), sym("jp"), 24, sym("remote_pid")],
                    [sym("store"), sym("i64"), sym("jp"), 32, sym("watcher_lid")],
                    [sym("store"), sym("i64"), sym("jp"), 40, sym("ref")],
                    [sym("store"), sym("i64"), sym("jp"), 48, sym("reason_code")],
                    [sym("store"), sym("i64"), sym("jp"), 56, 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_ctrl_submit", sym("job")], 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_ctrl_free", sym("job")],
                            [sym("if"), [sym("!="), sym("conn"), 0], [sym("call-void"), "rt_acr_conn_release", sym("conn")]]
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("job"), sym("i64"), [sym("call"), "rt_acr_ctrl_alloc"]]],
                [sym("if"), [sym("=="), sym("job"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [[sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]]],
                    [sym("store"), sym("i64"), sym("jp"), 8, 2],
                    [sym("store"), sym("i64"), sym("jp"), 16, sym("dst_node")],
                    [sym("store"), sym("i64"), sym("jp"), 24, sym("raw_pid")],
                    [sym("store"), sym("i64"), sym("jp"), 32, sym("watcher_lid")],
                    [sym("store"), sym("i64"), sym("jp"), 40, sym("ref")],
                    [sym("store"), sym("i64"), sym("jp"), 48, sym("watcher_node")],
                    [sym("store"), sym("i64"), sym("jp"), 56, sym("conn_gen")],
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_ctrl_submit", sym("job")], 0],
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
                    [sym("off"), sym("i64"), 0],
                    [sym("dl"), sym("i64"), 0],
                    [sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("off"), 12],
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
                                    [sym("-"), 12, sym("off")],
                                    64,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("rc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("off"), 0],
                                    [
                                        sym("let"),
                                        [[sym("now0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                        [sym("if"), [sym("<"), sym("now0"), 0], [sym("ret"), 0]],
                                        [sym("set!"), sym("dl"), [sym("+"), sym("now0"), 5000000000]]
                                    ]
                                ],
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("rc"), -4],
                                [
                                    sym("progn"),
                                    [sym("if"), [sym("or"), [sym("=="), sym("rc"), 0], [sym("!="), sym("rc"), -11]], [sym("ret"), 0]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("off"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0, 5],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8, 0]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl")]],
                                                [sym("ret"), 0]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("rem"), sym("i64"), [sym("-"), sym("dl"), sym("now")]]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0, [sym("udiv"), sym("rem"), 1000000000]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8, [sym("urem"), sym("rem"), 1000000000]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("pfd_i")],
                                        0,
                                        [sym("trunc"), sym("i32"), sym("fd")]
                                    ],
                                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 4, [sym("trunc"), sym("i16"), 1]],
                                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6, [sym("trunc"), sym("i16"), 0]],
                                    [
                                        sym("let"),
                                        [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd_i"), 1, sym("ts_i"), 0, 8]]],
                                        [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                                        [sym("if"), [sym("<"), sym("prc"), 0], [sym("ret"), 0]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("prc"), 0],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("off"), 0],
                                                [sym("ret"), 0],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], sym("fd")],
                                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("my_gen")]
                                                    ],
                                                    [sym("ret"), 0]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_peer_watch_loop",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("my_fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0]],
                    [sym("peer"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8]],
                    [sym("peer_nid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24]],
                    [sym("my_gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32]],
                    [sym("hdr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("body_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]]
                ],
                [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("call"), "rt_acr_peer_watch_read_hdr", sym("my_fd"), sym("hdr_i"), sym("peer"), sym("my_gen")],
                            0
                        ],
                        [sym("break")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("hdr_i")]],
                            [sym("tag"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), 0]]],
                            [sym("rpid"), sym("i64"), [sym("load"), sym("i64"), sym("hp"), 4]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("tag"), 2147483650],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("=="),
                                        [sym("call"), "rt_acr_node_read_exact_dl", sym("my_fd"), sym("body_i"), 32, 5000000000],
                                        0
                                    ],
                                    [sym("break")]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("body_i")]],
                                        [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 8]],
                                        [sym("reason"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 16]]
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
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], sym("my_fd")],
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("my_gen")]
                    ],
                    [
                        sym("let"),
                        [[sym("locked"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("=="), sym("locked"), 0],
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
                                            [sym("if"), [sym("<"), sym("now"), 0], 1, [sym("+"), sym("now"), 1000000000]]
                                        ],
                                        0
                                    ],
                                    [sym("set!"), sym("locked"), 1],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], sym("my_fd")],
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("my_gen")]
                                        ],
                                        [sym("break")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("locked"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], sym("my_fd")],
                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("my_gen")]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, -1],
                                        [sym("call-void"), "rt_acr_reactor_del_fd", sym("my_fd")]
                                    ]
                                ],
                                [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]]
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
                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584]],
                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592]],
                        [sym("tid"), sym("i64"), [sym("sys"), sym("gettid")]]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("apple"),
                            [
                                sym("if"),
                                [sym(">"), sym("tid"), 0],
                                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ],
                        [
                            sym("android"),
                            [
                                sym("if"),
                                [sym(">"), sym("tid"), 0],
                                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ],
                        [
                            sym("portable"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("tid"), 0]],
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
                [[sym("off"), sym("i64"), 0], [sym("rc"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), 12],
                    [
                        sym("set!"),
                        sym("rc"),
                        [sym("sys"), sym("read"), sym("fd"), [sym("+"), sym("buf"), sym("off")], [sym("-"), 12, sym("off")]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("rc"), 0],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("rc"), -4],
                                [sym("or"), [sym("!="), sym("rc"), -11], [sym("!="), sym("off"), 0]]
                            ],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_node_conn_loop",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("hs_ok"), sym("i64"), 0],
                    [sym("tok"), sym("i64"), 0],
                    [sym("claimed"), sym("i64"), 0],
                    [sym("conn"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("u<"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_tcp_conn_cnt"]], 0],
                        128
                    ],
                    [sym("set!"), sym("hs_ok"), [sym("call"), "rt_w2p_nsec_server_hs", sym("fd")]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("hs_ok"), 1],
                    [sym("call"), "rt_w2p_hs_rel", sym("fd")],
                    [
                        sym("progn"),
                        [sym("set!"), sym("conn"), [sym("call"), "rt_acr_conn_alloc"]],
                        [
                            sym("if"),
                            [sym("!="), sym("conn"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("conn")], 8, sym("fd")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24, -1],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32, 0],
                                [sym("set!"), sym("tok"), [sym("call"), "rt_w2p_cpend_claim"]],
                                [sym("set!"), sym("claimed"), 1],
                                [
                                    sym("let"),
                                    [
                                        [sym("hdr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                        [sym("body_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                                        [sym("bgt_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("call"), "rt_acr_node_read_hdr", sym("fd"), sym("hdr_i")], 0],
                                            [sym("break")]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("hdr_i")]],
                                                [sym("plen"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), 0]]],
                                                [sym("dst_pid"), sym("i64"), [sym("load"), sym("i64"), sym("hp"), 4]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("plen"), 2147483649],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("call"), "rt_acr_node_read_exact_dl", sym("fd"), sym("body_i"), 32, 5000000000], 0],
                                                        [sym("break")]
                                                    ],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("body_i")]],
                                                            [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0]],
                                                            [sym("wl"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 8]],
                                                            [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 16]],
                                                            [sym("dst_node"), sym("i64"), [sym("shr"), sym("dst_pid"), 32]],
                                                            [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295]],
                                                            [
                                                                sym("my_node"),
                                                                sym("i64"),
                                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                                                            ],
                                                            [sym("cpn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("or"),
                                                                [sym("<"), sym("wn"), 0],
                                                                [sym("u>"), sym("wn"), 4294967295],
                                                                [sym("<="), sym("wl"), 0],
                                                                [sym("<="), sym("ref"), 0]
                                                            ],
                                                            [sym("break")]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<"), sym("cpn"), 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24, sym("wn")],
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
                                                                        0
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("st"), 0],
                                                                [
                                                                    sym("progn"),
                                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16, 1],
                                                                    [
                                                                        sym("call-void"),
                                                                        "rt_acr_node_send_down_async",
                                                                        sym("conn"),
                                                                        sym("dst_pid"),
                                                                        sym("wl"),
                                                                        sym("ref"),
                                                                        2
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), sym("st"), 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16, 1],
                                                                        [
                                                                            sym("call-void"),
                                                                            "rt_acr_node_send_down_async",
                                                                            sym("conn"),
                                                                            sym("dst_pid"),
                                                                            sym("wl"),
                                                                            sym("ref"),
                                                                            3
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
                                                [sym("=="), sym("plen"), 2147483651],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("call"), "rt_acr_node_read_exact_dl", sym("fd"), sym("body_i"), 32, 5000000000], 0],
                                                        [sym("break")]
                                                    ],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("body_i")]],
                                                            [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0]],
                                                            [sym("wl"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 8]],
                                                            [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 16]],
                                                            [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295]],
                                                            [sym("cpn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 24]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("or"),
                                                                [sym("<"), sym("wn"), 0],
                                                                [sym("u>"), sym("wn"), 4294967295],
                                                                [sym("<="), sym("wl"), 0],
                                                                [sym("<="), sym("ref"), 0]
                                                            ],
                                                            [sym("break")]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym(">="), sym("cpn"), 0],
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
                                            [sym("if"), [sym("u>"), sym("plen"), 16777216], [sym("break")]],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_w2p_tcl_reserve", sym("fd"), sym("tok"), sym("plen")], 0],
                                                [sym("break")]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("msg"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", sym("plen")]]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("msg"), 0],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("raw_ab"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119], -4096]],
                                                            [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]],
                                                            [
                                                                sym("ab"),
                                                                sym("i64"),
                                                                [sym("if"), [sym("<="), sym("raw_ab"), sym("nsz")], sym("nsz"), sym("raw_ab")]
                                                            ],
                                                            [sym("cidx"), sym("i64"), [sym("and"), sym("tok"), 255]],
                                                            [sym("cgen0"), sym("i64"), [sym("shr"), sym("tok"), 8]]
                                                        ],
                                                        [
                                                            sym("xadd"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                                                            0,
                                                            [sym("-"), 0, sym("ab")]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("cidx"), 0],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("csp"),
                                                                        sym("ptr"),
                                                                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("cidx"), 3]]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("=="), 1, 1],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("csp"), 0]],
                                                                            [sym("cg"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48], 8191]],
                                                                            [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775]]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("or"), [sym("!="), sym("cg"), sym("cgen0")], [sym("u<"), sym("cnt"), sym("ab")]],
                                                                            [sym("break")]
                                                                        ],
                                                                        [
                                                                            sym("let-mv"),
                                                                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                                                            [sym("cas"), sym("i64"), sym("csp"), 0, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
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
                                                    16,
                                                    [sym("or"), [sym("shl"), 1, 62], [sym("shl"), 1, 61], [sym("shl"), sym("tok"), 32], sym("plen")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym(">"), sym("plen"), 0],
                                                        [
                                                            sym("=="),
                                                            [sym("call"), "rt_w2p_read_exact", sym("fd"), [sym("+"), sym("msg"), 24], sym("plen")],
                                                            0
                                                        ]
                                                    ],
                                                    [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 0, 1024],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 8, 262144],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 16, 65536],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("vend"),
                                                            sym("i64"),
                                                            [
                                                                sym("call"),
                                                                "rt_w2p_validate_wire",
                                                                [sym("+"), sym("msg"), 24],
                                                                [sym("+"), [sym("+"), sym("msg"), 24], sym("plen")],
                                                                0,
                                                                sym("bgt_i")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("vend"), [sym("+"), [sym("+"), sym("msg"), 24], sym("plen")]],
                                                        [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                                                    ]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("dst_pid"), 32]],
                                                        [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295]],
                                                        [
                                                            sym("my_node"),
                                                            sym("i64"),
                                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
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
                                                                [sym("!="), sym("act"), 0],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [sym("dres"), sym("i64"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("msg"), 0]],
                                                                        [sym("tries"), sym("i64"), 0],
                                                                        [sym("bts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                                                                    ],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bts_i")], 0, 0],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bts_i")], 8, 1000000],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("and"), [sym("=="), sym("dres"), -1], [sym("<"), sym("tries"), 2000]],
                                                                        [sym("sys-void"), sym("nanosleep"), sym("bts_i"), 0],
                                                                        [sym("set!"), sym("dres"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("msg"), 0]],
                                                                        [sym("set!"), sym("tries"), [sym("+"), sym("tries"), 1]]
                                                                    ],
                                                                    [sym("call-void"), "rt_acr_desc_release", sym("act")],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<="), sym("dres"), 0],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                                                                            [sym("if"), [sym("=="), sym("dres"), -1], [sym("break")]]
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
                    [sym("and"), [sym("!="), sym("claimed"), 0], [sym("!="), [sym("and"), sym("tok"), 255], 0]],
                    [
                        sym("let*"),
                        [
                            [sym("idx"), sym("i64"), [sym("and"), sym("tok"), 255]],
                            [
                                sym("sp"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3]]]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let"),
                                [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [
                                        sym("cas"),
                                        sym("i64"),
                                        sym("sp"),
                                        0,
                                        sym("cur"),
                                        [sym("and"), sym("cur"), [sym("xor"), -1, [sym("shl"), 1, 62]]]
                                    ],
                                    [sym("if"), sym("ok"), [sym("break")]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("hs_ok"), 1],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_tcp_conn_cnt"]], 0, -1]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("conn"), 0],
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
                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584]],
                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592]],
                        [sym("tid"), sym("i64"), [sym("sys"), sym("gettid")]]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("apple"),
                            [
                                sym("if"),
                                [sym(">"), sym("tid"), 0],
                                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ],
                        [
                            sym("android"),
                            [
                                sym("if"),
                                [sym(">"), sym("tid"), 0],
                                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ],
                        [
                            sym("portable"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("tid"), 0]],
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4]]],
                    [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8, 50000000],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [sym("call-void"), "rt_w2p_reap_dead_threads"],
                    [
                        sym("let"),
                        [[sym("cfd"), sym("i64"), [sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 524288]]],
                        [sym("if"), [sym("=="), sym("cfd"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("<"), sym("cfd"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("cfd"), -9], [sym("=="), sym("cfd"), -22], [sym("=="), sym("cfd"), -88]],
                                    [sym("break")]
                                ],
                                [sym("sys-void"), sym("nanosleep"), sym("ts_i"), 0],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_w2p_hs_reg", sym("cfd")], 0],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("cfd")], [sym("continue")]]
                        ],
                        [sym("sys-void"), sym("setsockopt"), sym("cfd"), 6, 1, sym("one_i"), 4],
                        [
                            sym("impl"),
                            [
                                sym("apple"),
                                [
                                    sym("let"),
                                    [
                                        [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                        [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tc"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                            [sym("sys-void"), sym("close"), sym("cfd")],
                                            [sym("continue")]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592, 0],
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
                                            0
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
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
                                        [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                        [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tc"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                            [sym("sys-void"), sym("close"), sym("cfd")],
                                            [sym("continue")]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592, 0],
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
                                            0
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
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
                                    [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                        [
                                            sym("progn"),
                                            [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                            [sym("sys-void"), sym("close"), sym("cfd")],
                                            [sym("continue")]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("tc"),
                                                sym("i64"),
                                                [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 131072], 0, 0, 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("tc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                                [sym("sys-void"), sym("close"), sym("cfd")],
                                                [sym("continue")]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584, sym("stk")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592, 2097152],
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
                                                        [sym("+"), sym("stk"), 2097136],
                                                        sym("tc")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("tid"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wn"), 7], 0], [sym("!="), [sym("and"), sym("wp"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3]],
                        [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("ni"), 0], [sym("=="), sym("ni"), 4294967295]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_id0"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("ni"), 0],
                            [sym("u>"), sym("ni"), 4294967295],
                            [sym("<"), sym("pi"), 0],
                            [sym(">"), sym("pi"), 65535]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
                        [sym("call"), "rt_w2p_cookie_get"],
                        [
                            sym("if"),
                            [sym("=="), sym("ck_p"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_cookie"]],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("baddr"), sym("i64"), [sym("call"), "rt_w2p_bind_addr"]],
                            [sym("claim_a"), sym("i64"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                            [sym("wts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                            [sym("spins"), sym("i64"), 0]
                        ],
                        [sym("call-void"), "rt_w2p_enter_multicore"],
                        [sym("call-void"), "rt_acr_ensure_sched"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wts_i")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wts_i")], 8, 100000],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let-mv"),
                                [[sym("old_c"), sym("i64")], [sym("claimed_ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0, 0, 1],
                                [sym("if"), sym("claimed_ok"), [sym("break")]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("old_c"), 2],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("cur_nid"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                                            ],
                                            [
                                                sym("cur_port"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("ni"), sym("cur_nid")],
                                                [sym("or"), [sym("=="), sym("pi"), 0], [sym("=="), sym("pi"), sym("cur_port")]]
                                            ],
                                            [sym("ret"), [sym("true")]],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_relisten"]],
                                                [sym("ret"), [None]]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("spins"), [sym("+"), sym("spins"), 1]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("spins"), 100000],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_relisten"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [sym("sys-void"), sym("nanosleep"), sym("wts_i"), 0]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cur_nid"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                                ],
                                [
                                    sym("cur_lfd"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("and"), [sym("!="), sym("cur_nid"), 0], [sym("!="), sym("cur_nid"), sym("ni")]],
                                    [sym(">="), sym("cur_lfd"), 0]
                                ],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0, 0],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_relisten"]],
                                    [sym("ret"), [None]]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2, 524289, 0]]],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0, 0],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("one"), sym("ptr"), [sym("alloca"), 4]],
                                    [sym("sa"), sym("ptr"), [sym("alloca"), 16]],
                                    [sym("sa_out_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                    [sym("alen_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                    [sym("bport"), sym("i64"), sym("pi")]
                                ],
                                [sym("store"), sym("i32"), sym("one"), 0, [sym("trunc"), sym("i32"), 1]],
                                [sym("sys-void"), sym("setsockopt"), sym("fd"), 1, 2, [sym("ptr->i64"), sym("one")], 4],
                                [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0], 16],
                                [sym("store"), sym("i16"), sym("sa"), 0, [sym("trunc"), sym("i16"), 2]],
                                [sym("store"), sym("i8"), sym("sa"), 2, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8]]],
                                [sym("store"), sym("i8"), sym("sa"), 3, [sym("trunc"), sym("i8"), sym("pi")]],
                                [sym("store"), sym("i32"), sym("sa"), 4, [sym("trunc"), sym("i32"), sym("baddr")]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("sys"), sym("bind"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16], 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0, 0],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_bind_err"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("sys"), sym("listen"), sym("fd"), 64], 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("claim_a")], 0, 0],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_bind_err"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [sym("memset"), [sym("i64->ptr"), sym("sa_out_i")], [sym("trunc"), sym("i8"), 0], 16],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen_i")], 0, [sym("trunc"), sym("i32"), 16]],
                                [
                                    sym("if"),
                                    [sym(">="), [sym("call"), "rt_acr_sys_getsockname", sym("fd"), sym("sa_out_i"), sym("alen_i")], 0],
                                    [
                                        sym("set!"),
                                        sym("bport"),
                                        [
                                            sym("or"),
                                            [
                                                sym("shl"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 2]],
                                                8
                                            ],
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa_out_i")], 3]]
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
                                                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("tc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0, sym("ni")],
                                            [
                                                sym("store-rel"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
                                                0,
                                                sym("bport")
                                            ],
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, sym("fd")],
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
                                                    0
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0, 0],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0, 0],
                                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store-rel"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                            0,
                                            2
                                        ],
                                        [sym("ret"), [sym("true")]]
                                    ],
                                    [
                                        sym("android"),
                                        [
                                            sym("let"),
                                            [
                                                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("tc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0, sym("ni")],
                                            [
                                                sym("store-rel"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
                                                0,
                                                sym("bport")
                                            ],
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, sym("fd")],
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
                                                    0
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0, 0],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0, 0],
                                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store-rel"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                            0,
                                            2
                                        ],
                                        [sym("ret"), [sym("true")]]
                                    ],
                                    [
                                        sym("portable"),
                                        [
                                            sym("let"),
                                            [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("tc"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 131072], 0, 0, 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tc"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                        [sym("sys-void"), sym("close"), sym("fd")],
                                                        [
                                                            sym("store-rel"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                                            0,
                                                            0
                                                        ],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0, sym("ni")],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
                                                    0,
                                                    sym("bport")
                                                ],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, sym("fd")],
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
                                                                [sym("+"), sym("stk"), 2097136],
                                                                sym("tc")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("tid"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0, 0],
                                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0, 0],
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                            [sym("sys-void"), sym("close"), sym("fd")],
                                                            [
                                                                sym("store-rel"),
                                                                sym("i64"),
                                                                [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                                                0,
                                                                0
                                                            ],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                            [sym("ret"), [None]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store-rel"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]],
                                            0,
                                            2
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
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("host")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wn"), 7], 0], [sym("!="), [sym("and"), sym("wp"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wh"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3]],
                        [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("ni"), 0], [sym("=="), sym("ni"), 4294967295]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_id0"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("ni"), 0],
                            [sym("u>"), sym("ni"), 4294967295],
                            [sym("<"), sym("pi"), 1],
                            [sym(">"), sym("pi"), 65535]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
                        [sym("call"), "rt_w2p_cookie_get"],
                        [
                            sym("if"),
                            [sym("=="), sym("ck_p"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_cookie"]],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_w2p_enter_multicore"],
                    [sym("call-void"), "rt_acr_ensure_sched"],
                    [sym("call-void"), "rt_acr_reactor_ensure"],
                    [
                        sym("let*"),
                        [
                            [sym("ho"), sym("i64"), [sym("-"), [sym("val->i64"), sym("host")], 2]],
                            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8]],
                            [sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16], sym("hlen")]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("ip"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_host"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2, 526337, 0]]],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("hrc"), sym("i64"), [sym("call"), "rt_acr_node_dial", sym("fd"), sym("ip"), sym("pi")]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hrc"), 1],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [
                                            sym("let"),
                                            [[sym("emsg"), sym("val"), [sym("data"), "acr_d_node_msg_auth"]]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("hrc"), 2],
                                                [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_cap"]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("hrc"), 3],
                                                [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_to"]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("hrc"), 4],
                                                [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_sh"]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("hrc"), 5],
                                                [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_rst"]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("hrc"), 6],
                                                [sym("set!"), sym("emsg"), [sym("data"), "acr_d_node_msg_nc_conn"]]
                                            ],
                                            [sym("call-void"), "rt_fatal_str", sym("emsg")]
                                        ],
                                        [sym("ret"), [None]]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("peer"), sym("i64"), [sym("call"), "rt_acr_node_peer_get", sym("ni")]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("peer"), 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("call-void"), "rt_gc_oom"],
                                        [sym("ret"), [None]]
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
                                                [sym("=="), sym("ctx"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tc"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                        [sym("sys-void"), sym("close"), sym("fd")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592, 0],
                                                [
                                                    sym("let"),
                                                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("<"), sym("now"), 0],
                                                            [
                                                                sym("!="),
                                                                [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now"), 10000000000]],
                                                                0
                                                            ]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("sys-void"), sym("close"), sym("fd")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                                                            [sym("ret"), [None]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8]],
                                                        [sym("old_gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32]],
                                                        [sym("new_gen"), sym("i64"), [sym("+"), sym("old_gen"), 1]]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0, sym("fd")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8, sym("peer")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24, sym("ni")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32, sym("new_gen")],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32, sym("new_gen")],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, sym("fd")],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("old_fd"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd")],
                                                            [sym("sys-void"), sym("shutdown"), sym("old_fd"), 2]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("old_fd"), 0],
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
                                                            0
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
                                                                        [sym(">="), sym("now2"), 0],
                                                                        [
                                                                            sym("=="),
                                                                            [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now2"), 2000000000]],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("and"),
                                                                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], sym("fd")],
                                                                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("new_gen")]
                                                                            ],
                                                                            [
                                                                                sym("progn"),
                                                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, -1],
                                                                                [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")]
                                                                            ]
                                                                        ],
                                                                        [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("sys-void"), sym("close"), sym("fd")],
                                                            [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                            [sym("ret"), [None]]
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
                                                [sym("=="), sym("ctx"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tc"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                        [sym("sys-void"), sym("close"), sym("fd")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592, 0],
                                                [
                                                    sym("let"),
                                                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("<"), sym("now"), 0],
                                                            [
                                                                sym("!="),
                                                                [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now"), 10000000000]],
                                                                0
                                                            ]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("sys-void"), sym("close"), sym("fd")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                                                            [sym("ret"), [None]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8]],
                                                        [sym("old_gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32]],
                                                        [sym("new_gen"), sym("i64"), [sym("+"), sym("old_gen"), 1]]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0, sym("fd")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8, sym("peer")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24, sym("ni")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32, sym("new_gen")],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32, sym("new_gen")],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, sym("fd")],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("old_fd"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd")],
                                                            [sym("sys-void"), sym("shutdown"), sym("old_fd"), 2]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("old_fd"), 0],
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
                                                            0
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
                                                                        [sym(">="), sym("now2"), 0],
                                                                        [
                                                                            sym("=="),
                                                                            [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now2"), 2000000000]],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("and"),
                                                                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], sym("fd")],
                                                                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("new_gen")]
                                                                            ],
                                                                            [
                                                                                sym("progn"),
                                                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, -1],
                                                                                [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")]
                                                                            ]
                                                                        ],
                                                                        [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("sys-void"), sym("close"), sym("fd")],
                                                            [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                            [sym("ret"), [None]]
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
                                                [sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("=="), sym("ctx"), 0], [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                                [
                                                    sym("progn"),
                                                    [sym("if"), [sym("!="), sym("ctx"), 0], [sym("call-void"), "rt_acr_conn_release", sym("ctx")]],
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym(">"), sym("stk"), 0], [sym("u<="), sym("stk"), -4096]],
                                                        [sym("sys-void"), sym("munmap"), sym("stk"), 524288]
                                                    ],
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("tc"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 65536], 0, 0, 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tc"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                        [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                        [sym("sys-void"), sym("close"), sym("fd")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584, sym("stk")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592, 524288],
                                                [
                                                    sym("let"),
                                                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("<"), sym("now"), 0],
                                                            [
                                                                sym("!="),
                                                                [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now"), 10000000000]],
                                                                0
                                                            ]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                            [sym("sys-void"), sym("close"), sym("fd")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_net_err"]],
                                                            [sym("ret"), [None]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8]],
                                                        [sym("old_gen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32]],
                                                        [sym("new_gen"), sym("i64"), [sym("+"), sym("old_gen"), 1]]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0, sym("fd")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8, sym("peer")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24, sym("ni")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32, sym("new_gen")],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32, sym("new_gen")],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, sym("fd")],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("old_fd"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd")],
                                                            [sym("sys-void"), sym("shutdown"), sym("old_fd"), 2]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("old_fd"), 0],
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
                                                                    [sym("+"), sym("stk"), 524272],
                                                                    sym("tc")
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<"), sym("tid"), 0],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("let"),
                                                                    [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym(">="), sym("now2"), 0],
                                                                            [
                                                                                sym("=="),
                                                                                [sym("call"), "rt_acr_node_lock_peer", sym("peer"), [sym("+"), sym("now2"), 2000000000]],
                                                                                0
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [
                                                                                sym("if"),
                                                                                [
                                                                                    sym("and"),
                                                                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], sym("fd")],
                                                                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 32], sym("new_gen")]
                                                                                ],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, -1],
                                                                                    [sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")]
                                                                                ]
                                                                            ],
                                                                            [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                                [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                                [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                                [sym("sys-void"), sym("close"), sym("fd")],
                                                                [sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_node_msg_clone_err"]],
                                                                [sym("ret"), [None]]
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
    ]

# Return Alien-S v2 routines that replace the Linux epoll/eventfd/socket ASM stubs on Apple targets.
# local
def xa_acr_reactor_apple_routines():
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
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("kp"), sym("ptr"), [sym("i64->ptr"), sym("kev_ptr")]]],
                [sym("store"), sym("i64"), sym("kp"), 0, sym("ident")],
                [sym("store"), sym("i16"), sym("kp"), 8, [sym("trunc"), sym("i16"), sym("filter")]],
                [sym("store"), sym("i16"), sym("kp"), 10, [sym("trunc"), sym("i16"), sym("flags")]],
                [sym("store"), sym("i32"), sym("kp"), 12, [sym("trunc"), sym("i32"), sym("fflags")]],
                [sym("store"), sym("i64"), sym("kp"), 16, 0],
                [sym("store"), sym("i64"), sym("kp"), 24, sym("udata")]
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
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("rc"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 0],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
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
                                    0,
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
                    [sym("if"), [sym(">="), sym("rc"), 0], [sym("break")]],
                    [
                        sym("let"),
                        [[sym("e"), sym("i64"), [sym("call"), "rt_pal_neg_errno"]]],
                        [sym("if"), [sym("!="), sym("e"), -4], [sym("ret"), sym("e")]]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("rc")],
                    [
                        sym("let*"),
                        [
                            [sym("kp"), sym("i64"), [sym("+"), sym("kevs"), [sym("shl"), sym("i"), 5]]],
                            [
                                sym("kfl"),
                                sym("i64"),
                                [
                                    sym("and"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("kp")], 10]],
                                    65535
                                ]
                            ],
                            [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("kp")], 16]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("and"), sym("kfl"), 16384], 0],
                                [sym("and"), [sym("!="), sym("err"), 0], [sym("!="), sym("err"), 2]]
                            ],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("err")]]]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), 0]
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
                    [sym("kevs"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                    [sym("rfl"), sym("i64"), 66],
                    [sym("wfl"), sym("i64"), 66]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("persist"), 0],
                    [sym("progn"), [sym("set!"), sym("rfl"), 97], [sym("set!"), sym("wfl"), 97]],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), [sym("and"), sym("mask"), 1], 0], [sym("set!"), sym("rfl"), 81]],
                        [sym("if"), [sym("!="), [sym("and"), sym("mask"), 4], 0], [sym("set!"), sym("wfl"), 81]]
                    ]
                ],
                [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kevs"), sym("fd"), -1, 66, 0, 0],
                [sym("call-void"), "rt_acr_kqueue_pack_ev", [sym("+"), sym("kevs"), 32], sym("fd"), -2, 66, 0, 0],
                [
                    sym("call-void"),
                    "rt_acr_kqueue_pack_ev",
                    [sym("+"), sym("kevs"), 64],
                    sym("fd"),
                    -1,
                    sym("rfl"),
                    0,
                    sym("udata")
                ],
                [
                    sym("call-void"),
                    "rt_acr_kqueue_pack_ev",
                    [sym("+"), sym("kevs"), 96],
                    sym("fd"),
                    -2,
                    sym("wfl"),
                    0,
                    sym("udata")
                ],
                [sym("tailcall"), "rt_acr_kqueue_apply", sym("kq"), sym("kevs"), 4]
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
                [[sym("kevs"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64]]]],
                [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kevs"), sym("fd"), -1, 66, 0, 0],
                [sym("call-void"), "rt_acr_kqueue_pack_ev", [sym("+"), sym("kevs"), 32], sym("fd"), -2, 66, 0, 0],
                [sym("call-void"), "rt_acr_kqueue_apply", sym("kq"), sym("kevs"), 2],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_kqueue_wake",
            [[sym("kq"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("kev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]]],
                [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kev"), 1, -10, 0, 16777216, 0],
                [
                    sym("while"),
                    [
                        sym("<"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "kevent", 0, sym("kq"), sym("kev"), 1, 0, 0, 0]]
                        ],
                        0
                    ],
                    [sym("if"), [sym("!="), [sym("call"), "rt_pal_neg_errno"], -4], [sym("break")]]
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
                [[sym("kq"), sym("i64"), -1], [sym("kev"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("set!"),
                        sym("kq"),
                        [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "kqueue", 0]]]
                    ],
                    [sym("if"), [sym(">="), sym("kq"), 0], [sym("break")]],
                    [
                        sym("let"),
                        [[sym("e"), sym("i64"), [sym("call"), "rt_pal_neg_errno"]]],
                        [sym("if"), [sym("!="), sym("e"), -4], [sym("ret"), sym("e")]]
                    ]
                ],
                [sym("call-void"), "rt_pal_fcntl_cloexec", sym("kq")],
                [sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kev"), 1, -10, 33, 0, 0],
                [
                    sym("while"),
                    [
                        sym("<"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "kevent", 0, sym("kq"), sym("kev"), 1, 0, 0, 0]]
                        ],
                        0
                    ],
                    [
                        sym("let"),
                        [[sym("e"), sym("i64"), [sym("call"), "rt_pal_neg_errno"]]],
                        [
                            sym("if"),
                            [sym("!="), sym("e"), -4],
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
                [sym("=="), sym("op"), 2],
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
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ev")], 0]],
                            4294967295
                        ]
                    ],
                    [
                        sym("dat"),
                        sym("i64"),
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ev"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 4, 8]]],
                            0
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
                    [sym("if"), [sym("!="), [sym("and"), sym("em"), 2147483648], 0], 1, 0]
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
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("one"), sym("ptr"), [sym("alloca"), 32]],
                    [sym("ts_i"), sym("i64"), 0],
                    [sym("nk"), sym("i64"), [sym("shr"), sym("maxev"), 1]],
                    [sym("kbuf"), sym("i64"), sym("buf")],
                    [sym("stride"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 12, 16]],
                    [sym("n"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0],
                    [sym("o"), sym("i64"), 0]
                ],
                [sym("if"), [sym("<"), sym("maxev"), 1], [sym("ret"), -22]],
                [
                    sym("if"),
                    [sym(">="), sym("tmo"), 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("ts"), 0, [sym("sdiv"), sym("tmo"), 1000]],
                        [sym("store"), sym("i64"), sym("ts"), 8, [sym("*"), [sym("srem"), sym("tmo"), 1000], 1000000]],
                        [sym("set!"), sym("ts_i"), [sym("ptr->i64"), sym("ts")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("nk"), 1],
                    [
                        sym("progn"),
                        [sym("set!"), sym("nk"), 1],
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
                            [sym("call-ext-raw"), "kevent", 0, sym("kq"), 0, 0, sym("kbuf"), sym("nk"), sym("ts_i")]
                        ]
                    ]
                ],
                [sym("if"), [sym("<"), sym("n"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let*"),
                        [
                            [sym("kp"), sym("i64"), [sym("+"), sym("kbuf"), [sym("shl"), sym("i"), 5]]],
                            [
                                sym("filt"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("kp")], 8]]
                            ],
                            [
                                sym("kfl"),
                                sym("i64"),
                                [
                                    sym("and"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("kp")], 10]],
                                    65535
                                ]
                            ],
                            [
                                sym("kff"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("kp")], 12]]
                            ],
                            [sym("ud"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("kp")], 24]],
                            [sym("rev"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("filt"), -10],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("filt"), -1],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("rev"), 1],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("kfl"), 32768], 0],
                                            [sym("set!"), sym("rev"), [sym("or"), sym("rev"), 16]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("filt"), -2],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("rev"), 4],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), [sym("and"), sym("kfl"), 32768], 0], [sym("!="), sym("kff"), 0]],
                                            [sym("set!"), sym("rev"), [sym("or"), sym("rev"), 8]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("kfl"), 16384], 0],
                                    [sym("set!"), sym("rev"), [sym("or"), sym("rev"), 8]]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_acr_reactor_pack_ev",
                                    [sym("+"), sym("buf"), [sym("*"), sym("o"), sym("stride")]],
                                    sym("rev"),
                                    sym("ud")
                                ],
                                [sym("set!"), sym("o"), [sym("+"), sym("o"), 1]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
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
            [sym("ret"), -38]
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
                    [sym("lenp"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("off"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("offp")], 0]]
                ],
                [sym("store"), sym("i64"), sym("lenp"), 0, sym("count")],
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
                                        0,
                                        sym("ffd"),
                                        sym("fd"),
                                        sym("off"),
                                        [sym("ptr->i64"), sym("lenp")],
                                        0,
                                        0
                                    ]
                                ]
                            ]
                        ],
                        [sym("sent"), sym("i64"), [sym("load"), sym("i64"), sym("lenp"), 0]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("sent"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("offp")], 0, [sym("+"), sym("off"), sym("sent")]],
                            [sym("ret"), sym("sent")]
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                    [sym("ret"), 0]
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
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_acr_sys_io_uring_setup",
            [[sym("entries"), sym("i64")], [sym("params"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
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
            [sym("ret"), -38]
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
            [sym("ret"), -38]
        ]
    ]

# Return the signature allowlist for xa-acr-reactor-apple-routines (Apple manifests only).
def xa_acr_reactor_apple_expected_sigs():
    return [
        ["rt_acr_kqueue_pack_ev", ["i64", "i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_kqueue_apply", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_arm_fd", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_kqueue_del_fd", ["i64", "i64"], ["i64"]],
        ["rt_acr_kqueue_wake", ["i64"], None],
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
    ]

# Return the Apple-only reactor forms (kqueue shims) for target descriptor td, or nil for non-Apple targets.
def xa_acr_reactor_apple_forms_for(td):
    if (pairp(td) and al_truthy(xa_tgt_apple_p(td))):
        return xa_acr_reactor_apple_routines()
    else:
        return None

# Return the Apple-only reactor signatures for target descriptor td, or nil for non-Apple targets.
def xa_acr_reactor_apple_sigs_for(td):
    if (pairp(td) and al_truthy(xa_tgt_apple_p(td))):
        return xa_acr_reactor_apple_expected_sigs()
    else:
        return None

# Return the complete list of trusted Alien-S v2 forms for the ACR epoll reactor module.
def xa_acr_reactor_forms():
    return xa_acr_reactor_concat([
        xa_acr_reactor_data_forms(),
        xa_acr_reactor_uring_routines(),
        xa_acr_reactor_core_routines(),
        xa_acr_reactor_unix_routines(),
        xa_acr_reactor_tcp_routines(),
        xa_acr_reactor_v6_udp_routines(),
        xa_acr_reactor_node_data_forms(),
        xa_acr_reactor_node_routines()
    ])

# Return the exact signature allowlist matching every (routine ...) in xa-acr-reactor-forms.
def xa_acr_reactor_expected_sigs():
    return [
        ["rt_acr_uring_probe_multi", None, ["i64"]],
        ["rt_acr_uring_choose_mode", None, ["i64"]],
        ["rt_acr_uring_probe_mode", ["i64"], ["i64"]],
        ["rt_acr_uring_enable_locked", ["i64"], ["i64"]],
        ["rt_acr_uring_enter", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_clear_queue", ["i64"], None],
        ["rt_acr_uring_enqueue_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_submit_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_local_p", ["i64"], ["i64"]],
        ["rt_acr_uring_kick", ["i64"], None],
        ["rt_acr_uring_put_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_pending", ["i64"], ["i64"]],
        ["rt_acr_uring_flush_locked", ["i64"], ["i64"]],
        ["rt_acr_uring_unwatch_locked", ["i64", "i64"], None],
        ["rt_acr_uring_forget_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_cancel_token_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_watch_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_refresh_locked", ["i64", "i64", "i64", "i64"], None],
        ["rt_acr_uring_writer_left_locked", ["i64", "i64"], None],
        ["rt_acr_uring_migrate_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_retire", ["i64"], None],
        ["rt_acr_uring_harvest_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_bridge_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_cq_ready", ["i64"], ["i64"]],
        ["rt_acr_uring_needs_enter", ["i64"], ["i64"]],
        ["rt_acr_uring_wait", ["i64", "i64"], None],
        ["rt_acr_uring_spin", ["i64", "i64"], None],
        ["rt_acr_uring_peer_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_inline_poll", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_cache_edge_locked", ["i64", "i64", "i64"], None],
        ["rt_acr_uring_dispose", ["i64"], None],
        ["rt_acr_uring_open", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_init_shards", ["i64", "i64"], None],
        ["rt_acr_uring_queue_locked", ["i64", "i64"], None],
        ["rt_acr_uring_cancel_locked", ["i64", "i64", "i64"], None],
        ["rt_acr_uring_cancel_slot", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_cancel_done", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_sqe", ["i64", "i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_uring_find_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_token_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_expire_locked", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_reactor_dispatch_locked", ["i64", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_uring_stage_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64", "i64"]],
        ["rt_acr_uring_fail", ["i64", "i64"], None],
        ["rt_acr_uring_entry", ["i64"], None],
        ["rt_acr_uring_shards", None, ["i64"]],
        ["rt_acr_uring_test_stat", ["i64"], ["i64"]],
        ["rt_acr_reactor_shard_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_default_shard", ["i64"], ["i64"]],
        ["rt_acr_reactor_timeout_ns", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_publish_wait", ["i64", "i64", "i64", "i64"], None],
        ["rt_acr_reactor_fdsh_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_lock_home", ["i64"], ["i64"]],
        ["rt_acr_reactor_rehome", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_lock_route", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_pack_ev", ["i64", "i64", "i64"], None],
        ["rt_acr_reactor_fdwt_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_heap_place", ["i64", "i64", "i64", "i64"], None],
        ["rt_acr_reactor_heap_up", ["i64", "i64", "i64", "i64"], None],
        ["rt_acr_reactor_heap_down", ["i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_reactor_heap_push", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_heap_remove", ["i64", "i64"], None],
        ["rt_acr_reactor_poll_shard_ex", ["i64", "i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_reactor_poll_shard", ["i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_reactor_steal_poll_peers", ["i64", "i64", "i64", "i64"], None],
        ["rt_acr_reactor_peer_stalled", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_link_locked", ["i64", "i64"], None],
        ["rt_acr_reactor_unlink_locked", ["i64", "i64"], None],
        ["rt_acr_reactor_fd_iter", ["i64", "i64"], ["i64", "i64"]],
        ["rt_acr_reactor_rearm_or_del_locked", ["i64", "i64", "i64"], None],
        ["rt_acr_reactor_fdst_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_fd_et_locked", ["i64"], ["i64"]],
        ["rt_acr_reactor_wake_list", ["i64"], None],
        ["rt_acr_reactor_del_fd", ["i64"], None],
        ["rt_acr_reactor_cancel_where", ["i64", "i64", "i64"], None],
        ["rt_acr_reactor_cancel_key", ["i64"], None],
        ["rt_acr_reactor_cancel_key_fd", ["i64", "i64"], None],
        ["rt_acr_reactor_cancel_actor", ["i64"], None],
        ["rt_acr_reactor_expire", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_dispatch", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_entry", ["i64"], None],
        ["rt_acr_reactor_ensure", None, None],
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
        ["rt_acr_tcp_fd_put", ["i64"], None],
        ["rt_acr_net_wait_dl", ["i64", "i64"], ["i64", "i64"]],
        ["rt_acr_connect_wait", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_monotonic_ns", ["val"], ["val"]],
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
        ["rt_acr_uring_probe", None, ["i64"]],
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
        ["rt_acr_node_backoff", ["i64"], None],
        ["rt_acr_node_lock_peer", ["i64", "i64"], ["i64"]],
        ["rt_acr_node_wait_dl", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_xfer", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_node_client_hs", ["i64"], ["i64"]],
        ["rt_acr_node_dial", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_peer_get", ["i64"], ["i64"]],
        ["rt_acr_node_drop_fd_locked", ["i64", "i64"], None],
        ["rt_acr_node_write_frame", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_send_remote", ["i64", "i64", "val"], ["val"]],
        ["rt_acr_node_send_mon_req", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_read_exact_dl", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_ctrl_write_exact", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_ctrl_alloc", None, ["i64"]],
        ["rt_acr_ctrl_free", ["i64"], None],
        ["rt_acr_ctrl_worker_entry", ["i64"], None],
        ["rt_acr_ctrl_ensure", None, None],
        ["rt_acr_ctrl_submit", ["i64"], ["i64"]],
        ["rt_acr_node_send_down_async", ["i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_node_send_demon_async", ["i64", "i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_peer_watch_read_hdr", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_peer_watch_loop", ["i64"], None],
        ["rt_acr_node_read_hdr", ["i64", "i64"], ["i64"]],
        ["rt_acr_node_conn_loop", ["i64"], None],
        ["rt_acr_node_accept_loop", ["i64"], None],
        ["rt_acr_node_listen", ["val", "val"], ["val"]],
        ["rt_acr_node_connect", ["val", "val", "val"], ["val"]]
    ]

# Extend fn-lbl-map with first-class ACR non-blocking unix-*, and node-* builtin closure mappings.
def xa_acr_reactor_bclo_fn_lbls(fn_lbl_map):
    __th_1 = fn_lbl_map
    __th_2 = xa_sb_put("__acr_b_unix_listen", ["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1], __th_1)
    __th_3 = xa_sb_put("__acr_b_unix_connect", ["rt_acr_unix_connect", "rt_acr_clo_unix_connect", 1], __th_2)
    __th_4 = xa_sb_put("__acr_b_unix_accept", ["rt_acr_unix_accept", "rt_acr_clo_unix_accept", 1], __th_3)
    __th_5 = xa_sb_put(
        "__acr_b_unix_read_line",
        ["rt_acr_unix_read_line", "rt_acr_clo_unix_read_line", 1],
        __th_4
    )
    __th_6 = xa_sb_put(
        "__acr_b_unix_read_line_bounded",
        ["rt_acr_unix_read_line_bounded", "rt_acr_clo_unix_read_line_bounded", 3],
        __th_5
    )
    __th_7 = xa_sb_put("__acr_b_unix_write", ["rt_acr_unix_write", "rt_acr_clo_unix_write", 2], __th_6)
    __th_8 = xa_sb_put(
        "__acr_b_unix_write_bounded",
        ["rt_acr_unix_write_bounded", "rt_acr_clo_unix_write_bounded", 3],
        __th_7
    )
    __th_9 = xa_sb_put("__acr_b_unix_close", ["rt_acr_unix_close", "rt_acr_clo_unix_close", 1], __th_8)
    __th_10 = xa_sb_put("__acr_b_node_listen", ["rt_acr_node_listen", "rt_acr_clo_node_listen", 2], __th_9)
    return xa_sb_put("__acr_b_node_connect", ["rt_acr_node_connect", "rt_acr_clo_node_connect", 3], __th_10)

# Construct the standalone reactor manifest for a target descriptor or name ("x86-64", "aarch64", a triple).
# Raw Linux syscall stubs are emitted only for Linux-kernel targets; Apple gets the kqueue shims (zero svc).
def xa_acr_reactor_manifest_for(target):
    td = (xa_tgt_lookup(target) if stringp(target) else target)
    _chk = (raise_err(("acr-reactor: unsupported target: " + str(target))) if (td is None) else True)
    linux_k = xa_tgt_linux_kernel_p(td)
    isa = xa_tgt_isa(td)
    asm_ir = (None if (not al_truthy(linux_k)) else (xa_acr_reactor_x64_asm_ir() if al_equal(isa, "x86-64") else (xa_acr_reactor_a64_asm_ir() if al_equal(isa, "aarch64") else raise_err(("acr-reactor: unsupported arch: " + str(target))))))
    return xa_acr_mk_manifest(
        "xa_acr_reactor",
        xa_append_fast(xa_acr_reactor_forms(), xa_acr_reactor_apple_forms_for(td)),
        xa_append_fast(xa_acr_reactor_expected_sigs(), xa_acr_reactor_apple_sigs_for(td)),
        None,
        asm_ir,
        (xa_acr_reactor_asm_roots() if al_truthy(linux_k) else None),
        xa_append_fast(xa_acr_reactor_data_ir(), xa_acr_uring_data_ir()),
        xa_append_fast(xa_acr_reactor_data_labels(), xa_acr_uring_data_labels()),
        xa_acr_reactor_reloc_targets()
    )

# Construct the default x86-64 standalone reactor manifest.
def xa_acr_reactor_manifest():
    return xa_acr_reactor_manifest_for("x86-64")

# Collect label names defined by (lbl "name") forms in an AArch64 ASM IR list.
# local
def xa_acr_reactor_a64_lbls(insts, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        if (pairp(ins) and al_eq(head(ins), sym("lbl")) and pairp(tail(ins)) and stringp(nth(1, ins))):
            return xa_acr_reactor_a64_lbls(tail(insts), xa_sb_put(nth(1, ins), True, acc))
        else:
            return xa_acr_reactor_a64_lbls(tail(insts), acc)

# Verify every ASM root label is present in lbls-map.
# local
def xa_acr_reactor_check_lbls(roots, lbls_map):
    if (roots is None):
        return True
    elif (xa_sb_get(head(head(roots)), lbls_map) is None):
        raise RuntimeError(("acr-reactor-selftest: missing aarch64 ASM root: " + head(head(roots))))
    else:
        return xa_acr_reactor_check_lbls(tail(roots), lbls_map)

# Add ACR core runtime routine return signatures needed when lowering acr-reactor standalone.
# local
def xa_acr_reactor_rt_dep_sigs(sigs):
    __th_1 = sigs
    __th_2 = xa_sb_put("rt_acr_current_actor", ["i64"], __th_1)
    __th_3 = xa_sb_put("rt_acr_park_wait_io", None, __th_2)
    __th_4 = xa_sb_put("rt_acr_wake_from_io", None, __th_3)
    __th_5 = xa_sb_put("rt_acr_desc_release", None, __th_4)
    __th_6 = xa_sb_put("rt_acr_ctx_switch", None, __th_5)
    __th_7 = xa_sb_put("rt_acr_finish_handoff", None, __th_6)
    __th_8 = xa_sb_put("rt_acr_tbl_lookup", ["i64"], __th_7)
    __th_9 = xa_sb_put("rt_acr_deliver_msg", ["i64"], __th_8)
    __th_10 = xa_sb_put("rt_acr_ensure_sched", None, __th_9)
    __th_11 = xa_sb_put("rt_acr_conn_alloc", ["i64"], __th_10)
    __th_12 = xa_sb_put("rt_acr_conn_close", None, __th_11)
    __th_13 = xa_sb_put("rt_acr_conn_release", None, __th_12)
    __th_14 = xa_sb_put("rt_acr_rmon_add", ["i64"], __th_13)
    __th_15 = xa_sb_put("rt_acr_rmon_handle_down", None, __th_14)
    __th_16 = xa_sb_put("rt_acr_rmon_flush_node_gen", None, __th_15)
    __th_17 = xa_sb_put("rt_acr_rwatch_attach", ["i64"], __th_16)
    __th_18 = xa_sb_put("rt_acr_rwatch_remove", None, __th_17)
    __th_19 = xa_sb_put("rt_acr_rwatch_purge_conn", None, __th_18)
    __th_20 = xa_sb_put("rt_w2p_tcl_reserve", ["i64"], __th_19)
    __th_21 = xa_sb_put("rt_w2p_cpend_claim", ["i64"], __th_20)
    __th_22 = xa_sb_put("rt_acr_parse_env_u64", ["i64"], __th_21)
    __th_23 = xa_sb_put("rt_acr_parse_sim_seed", ["i64"], __th_22)
    __th_24 = xa_sb_put("rt_acr_claim_worker_wake_ex", ["i64"], __th_23)
    __th_25 = xa_sb_put("rt_acr_signal_worker", None, __th_24)
    __th_26 = xa_sb_put("rt_acr_signal_sleeping_peer", None, __th_25)
    __th_27 = xa_sb_put("rt_acr_wake_batch_on_worker", ["i64"], __th_26)
    __th_28 = xa_sb_put("rt_acr_dio_stat_fd", ["i64"], __th_27)
    return xa_sb_put("rt_acr_dio_detach_cstr", ["i64", "i64"], __th_28)

# Verify reactor manifest validation, dual-arch (x86-64 & aarch64) Alien-S v2 lowering,
# ASM root signatures, AArch64 ASM labels, bclo mappings, and privileged AIR verification.
def xa_acr_selftest_reactor():
    man_x64 = xa_acr_reactor_manifest_for("x86-64")
    man_a64 = xa_acr_reactor_manifest_for("aarch64")
    vr = xa_acr_validate_manifest(man_x64)
    if (not al_truthy(xa_acr_ok_p(vr))):
        raise RuntimeError(("acr-reactor-selftest: x64 manifest validation failed: " + tail(vr)))
    else:
        vv = tail(vr)
        opt_data = nth(0, vv)
        opt_rforms = nth(1, vv)
        opt_sigs = nth(2, vv)
        bmap = xa_acr_reactor_bclo_fn_lbls({})
        b_ul = xa_sb_get("__acr_b_unix_listen", bmap)
        b_uc = xa_sb_get("__acr_b_unix_close", bmap)
        a64_lbls = xa_acr_reactor_a64_lbls(xa_acr_man_extra_asm_ir(man_a64), {})
        _a64_ok = xa_acr_reactor_check_lbls(xa_acr_man_asm_roots(man_a64), a64_lbls)
        if (not (al_equal(tail(b_ul), ["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1]) and
            al_equal(tail(b_uc), ["rt_acr_unix_close", "rt_acr_clo_unix_close", 1]))):
            raise RuntimeError("acr-reactor-selftest: bclo-fn-lbls mismatch")
        else:
            stock_raw = xa_air_rt_full_raw_and_lbl_map()
            merged_sigs = xa_acr_reactor_rt_dep_sigs(xa_acr_merge_map(opt_sigs, nth(2, stock_raw)))
            fns_x640 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs)
            fns_x64 = xa_air_l_fix_effects_opts(fns_x640, True)
            _asm_x64 = xa_acr_check_asm_calls(fns_x64, xa_acr_man_asm_roots(man_x64))
            mod_x64 = xa_air_mk_mod("xa_acr_reactor_x64", opt_data, fns_x64, ["privileged"])
            ver_x64 = xa_air_verify_mod_opts(mod_x64, True)
            fns_a640 = xa_air_rt_lower_routines(opt_rforms, "aarch64", merged_sigs)
            fns_a64 = xa_air_l_fix_effects_opts(fns_a640, True)
            _asm_a64 = xa_acr_check_asm_calls(fns_a64, xa_acr_man_asm_roots(man_a64))
            mod_a64 = xa_air_mk_mod("xa_acr_reactor_a64", opt_data, fns_a64, ["privileged"])
            ver_a64 = xa_air_verify_mod_opts(mod_a64, True)
            if (nth(0, ver_x64) is None):
                raise RuntimeError(("acr-reactor-selftest: x86-64 AIR verify failed: " + xa_be_x64_join_errs(nth(1, ver_x64))))
            elif (nth(0, ver_a64) is None):
                raise RuntimeError(("acr-reactor-selftest: aarch64 AIR verify failed: " + xa_be_x64_join_errs(nth(1, ver_a64))))
            else:
                return ("acr-reactor-selftest ok (" + str(xa_list_len(fns_x64)) + " routines, " + str(xa_list_len(xa_acr_man_asm_roots(man_x64))) + " dual-arch asm roots, " + str(xa_list_len(xa_acr_man_data_labels(man_x64))) + " data labels, x86-64+aarch64 AIR verified)")

