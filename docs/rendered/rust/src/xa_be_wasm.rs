// [Alien pure view (rust) | 316 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Thread-context base address (TC slots of docs/AIR.md Appendix B, 128 KiB).
pub fn xa_be_wasm_tc_base() -> Val {
    4096
}

/// Lowest address of the shadow root stack (1 MiB, grows down from xa-be-wasm-shadow-hi).
pub fn xa_be_wasm_shadow_lo() -> Val {
    135168
}

/// One-past-highest shadow stack address (initial $ssp).
pub fn xa_be_wasm_shadow_hi() -> Val {
    1183744
}

/// Output capture buffer used by wasm32-unknown-unknown writes (1 MiB).
pub fn xa_be_wasm_outbuf() -> Val {
    1183744
}

/// Output capture buffer capacity in bytes.
pub fn xa_be_wasm_outbuf_cap() -> Val {
    1048576
}

/// NUL-terminated last-error buffer returned by `alien_last_error` (4 KiB).
pub fn xa_be_wasm_lasterr() -> Val {
    2232320
}

/// Scratch cells for capture length, exit code, WASI ciovec, errno scratch and the clock result.
pub fn xa_be_wasm_scratch() -> Val {
    2236416
}

/// Base address of the static data image (runtime + user data).
pub fn xa_be_wasm_data_base() -> Val {
    2240512
}

/// Initial extent of the non-moving host FFI exchange arena, placed right after static data.
pub fn xa_be_wasm_ffi_size() -> Val {
    4194304
}

/// Maximum linear memory pages (256 MiB ceiling).
pub fn xa_be_wasm_max_pages() -> Val {
    4096
}

/// Global index of the heap pointer ($hp).
pub fn xa_be_wasm_g_hp() -> Val {
    0
}

/// Global index of the heap limit ($hl).
pub fn xa_be_wasm_g_hl() -> Val {
    1
}

/// Global index of the current shadow frame pointer ($fp, 0 = none).
pub fn xa_be_wasm_g_fp() -> Val {
    2
}

/// Global index of the shadow stack pointer ($ssp, lowest used byte).
pub fn xa_be_wasm_g_ssp() -> Val {
    3
}

/// Global index of the current closure ($clo, read by l.clo.self).
pub fn xa_be_wasm_g_clo() -> Val {
    4
}

/// Global index of the dynamic result count ($mvn, i32).
pub fn xa_be_wasm_g_mvn() -> Val {
    5
}

/// Global index of extra result register k (1..7).
pub fn xa_be_wasm_g_mv(k: Val) -> Val {
    al_wrap((5 + k))
}

/// Global index of the memory limit minus the 4 KiB guard ($memlim4k, i64).
pub fn xa_be_wasm_g_memlim() -> Val {
    13
}

/// Global index of the runtime-initialized flag ($inited, i32).
pub fn xa_be_wasm_g_inited() -> Val {
    14
}

/// Global index of the FFI arena bump pointer ($ffibrk, i64).
pub fn xa_be_wasm_g_ffibrk() -> Val {
    15
}

/// Global index of the FFI arena end ($ffiend, i64).
pub fn xa_be_wasm_g_ffiend() -> Val {
    16
}

/// Global index of the allocation stress flag (i32, off by default).
pub fn xa_be_wasm_g_gc_stress() -> Val {
    17
}

/// Global index of the number of collections requested by the stress flag.
pub fn xa_be_wasm_g_gc_stress_count() -> Val {
    18
}

/// Global index of the in-wasm flag ($act, i32): set while an export-c wrapper or the entry point runs wasm code and
/// cleared around host import calls, so a host entry that still finds it set knows an uncatchable trap killed the
/// previous activation.
pub fn xa_be_wasm_g_act() -> Val {
    19
}

/// Global index of the innermost suspended host import record ($imp_rec, i64 shadow-stack address, 0 = none).
pub fn xa_be_wasm_g_imp_rec() -> Val {
    20
}

/// Lowest shadow-stack address ordinary functions may allocate down to; the 64 KiB red zone below it is reserved for
/// noguard runtime routines (the fatal-error path) so reporting an overflow never needs more stack.
pub fn xa_be_wasm_shadow_soft() -> Val {
    al_wrap((xa_be_wasm_shadow_lo() + 65536))
}

/// Absolute address of the with-arena depth TC slot (TC[65496]).
pub fn xa_be_wasm_tc_arena_depth() -> Val {
    al_wrap((xa_be_wasm_tc_base() + 65496))
}

/// Absolute address of the FFI cleanup list head TC slot (TC[70064], ffi-cleanup-top).
pub fn xa_be_wasm_tc_ffi_top() -> Val {
    al_wrap((xa_be_wasm_tc_base() + 70064))
}

/// Absolute address of the c-str scratch arena top offset (TC[70080]).
pub fn xa_be_wasm_tc_cstr_top() -> Val {
    al_wrap((xa_be_wasm_tc_base() + 70080))
}

/// Bytes of a host import record on the shadow stack: {prev record, $fp, arena depth, FFI cleanup head, c-str scratch
/// top, $act} at offsets 0..40.
pub fn xa_be_wasm_host_rec_size() -> Val {
    48
}

/// Static message reported by rt_wasm_oob_trap (formatted like rt_fatal_str output).
pub fn xa_be_wasm_msg_oob() -> Val {
    "LispError: Memory access out of bounds\n"
}

/// Static message reported by rt_wasm_stack_trap when the shadow stack floor is reached.
pub fn xa_be_wasm_msg_stk() -> Val {
    "LispError: Stack overflow\n"
}

/// Type index of the uniform closure signature (env i64, argv i32, argc i32) -> i64.
pub fn xa_be_wasm_clo_type() -> Val {
    0
}

/// Type index of the empty () -> () signature (exception tags).
pub fn xa_be_wasm_void_type() -> Val {
    1
}

/// Exception tag index used to unwind the wasm stack on process exit (unknown-unknown and lib modes).
pub fn xa_be_wasm_exit_tag() -> Val {
    0
}

/// Exception tag index used by catch-return / xa-try non-local exits.
pub fn xa_be_wasm_nlx_tag() -> Val {
    1
}

/// Round up to a multiple of a power-of-two alignment.
pub fn xa_be_wasm_align(n: Val, a: Val) -> Val {
    (al_div((n + (a - 1)), a) * a)
}

/// Thread-last friendly map update (`(->> m (xa-be-wasm-mput k v))` == `(put m k v)`).
pub fn xa_be_wasm_mput(k: Val, v: Val, m: Val) -> Val {
    map_put(m, k, v)
}

/// Fetch a string-keyed entry from a persistent map context, or nil.
pub fn xa_be_wasm_mg(m: Val, k: Val) -> Val {
    m.get(k)
}

/// Concatenate three strings.
pub fn xa_be_wasm_cat3(a: Val, b: Val, c: Val) -> Val {
    concat(a, concat(b, c))
}

/// Prepend every element of a forward list onto a reversed accumulator.
pub fn xa_be_wasm_revcat(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_be_wasm_revcat(tail(xs), cons(head(xs), acc))
    }
}

/// Append a reversed-accumulator fragment (newest first) onto another reversed accumulator.
pub fn xa_be_wasm_acc_append(frag_rev: Val, acc: Val) -> Val {
    xa_be_wasm_revcat(reverse(frag_rev), acc)
}

/// Map an AIR type to its wasm valtype byte (126 i64 for val/int/ptr, 127 i32 for b1, 124 f64, 125 f32, 123 v128).
pub fn xa_be_wasm_vt(ty: Val) -> Val {
    let s = (if stringp(ty) { ty } else { (if symbolp(ty) { ty.to_string() } else { (if pairp(ty) { "vec" } else { "val" }) }) });
    if (s == "f64") {
        124
    } else if (s == "f32") {
        125
    } else if (s == "b1") {
        127
    } else if (s == "vec") {
        123
    } else {
        126
    }
}

/// Normalize an AIR type to a plain string name ("vec" for SIMD vector types).
pub fn xa_be_wasm_tyname(ty: Val) -> Val {
    if stringp(ty) {
        ty
    } else if symbolp(ty) {
        ty.to_string()
    } else if pairp(ty) {
        "vec"
    } else {
        "val"
    }
}

/// Map an AIR result-type list to the wasm result list (first result only; extras travel in $mv globals).
pub fn xa_be_wasm_res_vts(rets: Val) -> Val {
    if rets.is_none() {
        None
    } else {
        vec![xa_be_wasm_vt(head(rets))]
    }
}

/// Map an AIR parameter list ((name type facts) ...) to wasm valtypes.
pub fn xa_be_wasm_param_vts(params: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_param_vts(tail(params), cons(xa_be_wasm_vt(xa_air_v_param_type(head(params))), acc))
    }
}

/// Return a list of n copies of x.
pub fn xa_be_wasm_repeat(x: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_be_wasm_repeat(x, al_wrap((n - 1)), cons(x, acc))
    }
}

/// Push an address placeholder for data label `lbl` + `addend` as an `i64.const` (resolved after data layout).
pub fn xa_be_wasm_addr64(lbl: Val, addend: Val, acc: Val) -> Val {
    cons(vec![sym("a64"), lbl, addend], acc)
}

/// Push an address placeholder for data label `lbl` + `addend` as an `i32.const`.
pub fn xa_be_wasm_addr32(lbl: Val, addend: Val, acc: Val) -> Val {
    cons(vec![sym("a32"), lbl, addend], acc)
}

/// Expand a reversed body accumulator with address placeholders into a forward byte list using `amap`.
pub fn xa_be_wasm_resolve_body(rev: Val, amap: Val, out: Val) -> Val {
    if rev.is_none() {
        out
    } else {
        let x = head(rev);
        if pairp(x) {
            let lbl = nth(1, x);
            let a = amap.get(lbl);
            let _ = if a.is_none() {
                panic!("{}", concat("xa-be-wasm: unresolved data label ", lbl.to_string()))
            } else {
                true
            };
            let v = (a + nth(2, x));
            let bs = if al_eq(head(x), sym("a64")) {
                xa_obj_wasm_i64_const(v, None)
            } else {
                xa_obj_wasm_i32_const(v, None)
            };
            xa_be_wasm_resolve_body(tail(rev), amap, xa_be_wasm_revcat(bs, out))
        } else {
            xa_be_wasm_resolve_body(tail(rev), amap, cons(x, out))
        }
    }
}

/// Return types of the hand-written wasm intrinsics called from Alien-S routines (added to the lowering sigs).
pub fn xa_be_wasm_intrinsic_sigs(m: Val) -> Val {
    let __th_1 = m;
    let __th_2 = xa_sb_put("rt_wasm_memory_size", vec!["i64"], __th_1);
    let __th_3 = xa_sb_put("rt_wasm_memory_grow", vec!["i64"], __th_2);
    let __th_4 = xa_sb_put("rt_wasm_host_write", vec!["i64"], __th_3);
    let __th_5 = xa_sb_put("rt_wasm_host_read", vec!["i64"], __th_4);
    let __th_6 = xa_sb_put("rt_wasm_host_exit", None, __th_5);
    xa_sb_put("rt_wasm_clock_ns", vec!["i64"], __th_6)
}

/// Wasm emulation of the Linux syscalls the portable runtime issues, plus fail-closed reporting helpers.
pub fn xa_be_wasm_rt_sys_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_wasm_sys_mmap",
            vec![
                vec![sym("addr"), sym("i64")],
                vec![sym("len"), sym("i64")],
                vec![sym("prot"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("off"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("!="), sym("fd"), -1], vec![sym("ret"), -19]],
            vec![sym("if"), vec![sym("<="), sym("len"), 0], vec![sym("ret"), -22]],
            vec![sym("if"), vec![sym("u>"), sym("len"), 1073741824], vec![sym("ret"), -12]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("len"), 4095], -4096]],
                    vec![sym("prev"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_mm_free"]],
                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("csz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("csz"), sym("sz")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("u>"), sym("csz"), sym("sz")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("rem"), sym("i64"), vec![sym("+"), sym("cur"), sym("sz")]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rem")], 0, sym("nxt")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("rem")],
                                            8,
                                            vec![sym("-"), sym("csz"), sym("sz")]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("rem")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                ],
                                vec![sym("memset"), vec![sym("i64->ptr"), sym("cur")], 0, sym("sz")],
                                vec![sym("ret"), sym("cur")]
                            ]
                        ],
                        vec![sym("set!"), sym("prev"), sym("cur")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("brk"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_wasm_mm_brk"]], 0]
                        ],
                        vec![sym("top"), sym("i64"), vec![sym("shl"), vec![sym("call"), "rt_wasm_memory_size"], 16]],
                        vec![sym("need"), sym("i64"), vec![sym("+"), sym("brk"), sym("sz")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("need"), sym("top")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("pages"),
                                    sym("i64"),
                                    vec![sym("shr"), vec![sym("-"), vec![sym("+"), sym("need"), 65535], sym("top")], 16]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("call"), "rt_wasm_memory_grow", sym("pages")], 0],
                                vec![sym("ret"), -12]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_wasm_mm_brk"]],
                        0,
                        sym("need")
                    ],
                    vec![sym("ret"), sym("brk")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_sys_munmap",
            vec![vec![sym("addr"), sym("i64")], vec![sym("len"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<="), sym("len"), 0],
                    vec![sym("!="), vec![sym("and"), sym("addr"), 4095], 0]
                ],
                vec![sym("ret"), -22]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("len"), 4095], -4096]],
                    vec![sym("head"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_mm_free"]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("addr")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("head")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("addr")], 8, sym("sz")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("head")], 0, sym("addr")],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_sys_write",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("ret"), -22]],
            vec![sym("tailcall"), "rt_wasm_host_write", sym("fd"), sym("buf"), sym("n")]
        ],
        vec![
            sym("routine"),
            "rt_wasm_sys_read",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("ret"), -22]],
            vec![sym("tailcall"), "rt_wasm_host_read", sym("fd"), sym("buf"), sym("n")]
        ],
        vec![
            sym("routine"),
            "rt_wasm_sys_exit_group",
            vec![vec![sym("code"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_wasm_host_exit", sym("code")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_wasm_sys_exit",
            vec![vec![sym("code"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_wasm_host_exit", sym("code")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_wasm_sys_clock_gettime",
            vec![vec![sym("clk"), sym("i64")], vec![sym("ts"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ns"), sym("i64"), vec![sym("call"), "rt_wasm_clock_ns", sym("clk")]]],
                vec![sym("if"), vec![sym("<"), sym("ns"), 0], vec![sym("ret"), sym("ns")]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("ts")],
                    0,
                    vec![sym("udiv"), sym("ns"), 1000000000]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("ts")],
                    8,
                    vec![sym("urem"), sym("ns"), 1000000000]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_retguard",
            vec![vec![sym("v"), sym("val")], vec![sym("code"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]],
                    vec![
                        sym("kd"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tg"), 5],
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                248
                            ],
                            -1
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("code"), 0], vec![sym("ret"), sym("v")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 1],
                    vec![
                        sym("progn"),
                        vec![sym("if"), vec![sym("=="), sym("tg"), 0], vec![sym("ret"), sym("v")]],
                        vec![sym("call-void"), "rt_err_i64_val", sym("w")],
                        vec![sym("ret"), sym("v")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 2],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 216], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 3],
                    vec![sym("if"), vec![sym("=="), sym("tg"), 2], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 4],
                    vec![sym("if"), vec![sym("=="), sym("tg"), 3], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 5],
                    vec![sym("if"), vec![sym("=="), sym("tg"), 1], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 6],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("w"), 7], vec![sym("=="), sym("tg"), 1]],
                        vec![sym("ret"), sym("v")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 7],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("kd"), 104],
                            vec![sym("=="), sym("kd"), 120],
                            vec![sym("=="), sym("kd"), 152]
                        ],
                        vec![sym("ret"), sym("v")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 8],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 168], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 9],
                    vec![sym("if"), vec![sym("=="), sym("tg"), 4], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 10],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 200], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 11],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 72], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 12],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 136], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 13],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 56], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 14],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 88], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 15],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 184], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 16],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 248], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 17],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("tg"), 0],
                            vec![sym("=="), sym("tg"), 6],
                            vec![sym("=="), sym("kd"), 216]
                        ],
                        vec![sym("ret"), sym("v")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 18],
                    vec![sym("if"), vec![sym("=="), sym("tg"), 6], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 19],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 176], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 20],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 120], vec![sym("ret"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("code"), 21],
                    vec![sym("if"), vec![sym("=="), sym("kd"), 152], vec![sym("ret"), sym("v")]]
                ],
                vec![sym("call-void"), "rt_err_type"],
                vec![sym("ret"), sym("v")]
            ]
        ]
    ]
}

/// Wasm replacements for portable runtime routines whose portable bodies need host libc or native stacks.
pub fn xa_be_wasm_rt_override_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_stack_limit_raw",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("ret"), 266240]
        ],
        vec![
            sym("routine"),
            "rt_pal_stack_limit",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 266240]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_time_ns",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("let"),
                vec![vec![sym("ns"), sym("i64"), vec![sym("call"), "rt_wasm_clock_ns", 1]]],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("ns"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("ns"), 3], 3], sym("ns")],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("ns"), 3]]]
                ],
                vec![sym("tailcall"), "rt_u64_to_val", sym("ns")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_print_backtrace",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_pal_init_fsgsbase",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_sigaction_ign_pipe",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_init_main_stk",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_main_stk_limit"]],
                0,
                266240
            ],
            vec![sym("tc-store"), sym("stack-limit"), 266240],
            vec![sym("ret")]
        ]
    ]
}

/// Collect every SSA variable name referenced by a parsed operand (vars, block refs, switch arms) onto acc.
pub fn xa_be_wasm_op_vars(op: Val, acc: Val) -> Val {
    if (!pairp(op)) {
        acc
    } else if al_eq(head(op), sym("var")) {
        cons(nth(1, op), acc)
    } else if al_eq(head(op), sym("blk-ref")) {
        xa_be_wasm_ops_vars(nth(2, op), acc)
    } else if symbolp(head(op)) {
        xa_be_wasm_ops_vars(tail(op), acc)
    } else {
        xa_be_wasm_ops_vars(op, acc)
    }
}

/// Collect SSA variable names referenced by a list of operands.
pub fn xa_be_wasm_ops_vars(ops: Val, acc: Val) -> Val {
    if (!pairp(ops)) {
        acc
    } else {
        xa_be_wasm_ops_vars(tail(ops), xa_be_wasm_op_vars(head(ops), acc))
    }
}

/// Collect block-ref target names reachable from an operand tree onto acc.
pub fn xa_be_wasm_op_brefs(op: Val, acc: Val) -> Val {
    if (!pairp(op)) {
        acc
    } else if al_eq(head(op), sym("blk-ref")) {
        cons(nth(1, op), acc)
    } else if al_eq(head(op), sym("var")) {
        acc
    } else if symbolp(head(op)) {
        xa_be_wasm_ops_brefs(tail(op), acc)
    } else {
        xa_be_wasm_ops_brefs(op, acc)
    }
}

/// Collect block-ref target names from a list of operands.
pub fn xa_be_wasm_ops_brefs(ops: Val, acc: Val) -> Val {
    if (!pairp(ops)) {
        acc
    } else {
        xa_be_wasm_ops_brefs(tail(ops), xa_be_wasm_op_brefs(head(ops), acc))
    }
}

/// Return the successor block names of a terminator (empty for ret/tailcall/trap/unreachable).
pub fn xa_be_wasm_term_succs(tm: Val) -> Val {
    if tm.is_none() {
        None
    } else {
        reverse(xa_be_wasm_ops_brefs(xa_air_term_args(tm), None))
    }
}

/// Return the AIR type string of a value name from the function value table (defaults to "val").
pub fn xa_be_wasm_vty(name: Val, valtbl: Val) -> Val {
    let e = (if valtbl.is_none() { None } else { valtbl.get(name) });
    if e.is_none() {
        "val"
    } else {
        xa_be_wasm_tyname(nth(1, e))
    }
}

/// Test whether a value name is GC-traced (AIR type val).
pub fn xa_be_wasm_val_p(name: Val, valtbl: Val) -> Val {
    (xa_be_wasm_vty(name, valtbl) == "val")
}

/// Runtime routines proven not to collect (wasm intrinsics, sys emulation, and the AArch64 kit's nogc list).
pub fn xa_be_wasm_rt_nogc_p(nm: Val) -> Val {
    if ((nm.len() >= 8) &&
            ((&nm[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_wasm_") &&
            (!(nm == "rt_wasm_retguard"))) {
        true
    } else {
        (if (nm == "rt_rem_slot") { true } else { xa_be_a64_rt_nogc_p(nm) })
    }
}

/// Classify whether an instruction is a GC safepoint (may allocate or move objects).
pub fn xa_be_wasm_safepoint_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    if ((op == "call") ||
        (op == "call.u") ||
        (op == "call.clo") ||
        (op == "h.mv.call") ||
        (op == "call.ext") ||
        (op == "l.alloc") ||
        (op == "l.alloc.fill") ||
        (op == "h.arena.enter") ||
        (op == "h.arena.exit")) {
        true
    } else if (op == "h.clo.new") {
        (xa_list_len(args) > 1)
    } else if (op == "call.rt") {
        let nm = xa_air_v_callee_name(args);
        (!(stringp(nm) && al_truthy(xa_be_wasm_rt_nogc_p(nm))))
    } else {
        None
    }
}

/// Val operands that must survive (be reloaded after) a safepoint because the op consumes them after allocating.
pub fn xa_be_wasm_post_uses(ins: Val, valtbl: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    if (op == "h.clo.new") {
        xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(tail(args), None), valtbl, None)
    } else if (op == "l.alloc.fill") {
        xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(tail(tail(args)), None), valtbl, None)
    } else {
        None
    }
}

/// Keep only val-typed names from a list.
pub fn xa_be_wasm_filter_vals(names: Val, valtbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else if al_truthy(xa_be_wasm_val_p(head(names), valtbl)) {
        xa_be_wasm_filter_vals(tail(names), valtbl, cons(head(names), acc))
    } else {
        xa_be_wasm_filter_vals(tail(names), valtbl, acc)
    }
}

/// Add a list of names to a set map.
pub fn xa_be_wasm_set_add_list(names: Val, m: Val) -> Val {
    if names.is_none() {
        m
    } else {
        xa_be_wasm_set_add_list(tail(names), map_put(m, head(names), true))
    }
}

/// Remove a list of names from a set map.
pub fn xa_be_wasm_set_del_list(names: Val, m: Val) -> Val {
    if names.is_none() {
        m
    } else {
        xa_be_wasm_set_del_list(tail(names), map_del(m, head(names)))
    }
}

/// Union of set maps b into a.
pub fn xa_be_wasm_set_union(a: Val, b: Val) -> Val {
    xa_be_wasm_set_add_list(map_keys(b), a)
}

/// Names of an instruction's destinations.
pub fn xa_be_wasm_dst_names(dsts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_dst_names(tail(dsts), cons(xa_air_v_dst_name(head(dsts)), acc))
    }
}

/// Names of a block's parameters.
pub fn xa_be_wasm_param_names(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_param_names(tail(ps), cons(xa_air_v_param_name(head(ps)), acc))
    }
}

/// Compute (gen . kill) val sets of one block (gen = upward-exposed val uses).
pub fn xa_be_wasm_blk_genkill(blk: Val, valtbl: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let kill0 = xa_be_wasm_set_add_list(xa_be_wasm_param_names(xa_air_blk_params(blk), None), HashMap::new());
    let r = xa_be_wasm_genkill_loop(insts, 0, xa_air_v_ninsts(insts), valtbl, HashMap::new(), kill0);
    let tm = xa_air_blk_term(blk);
    let tuses = if tm.is_none() {
        None
    } else {
        xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_term_args(tm), None), valtbl, None)
    };
    let gen = xa_be_wasm_gen_add(tuses, tail(r), head(r));
    cons(gen, tail(r))
}

/// Add uses not yet killed to gen.
pub fn xa_be_wasm_gen_add(uses: Val, kill: Val, gen: Val) -> Val {
    if uses.is_none() {
        gen
    } else if (!kill.get(head(uses)).is_none()) {
        xa_be_wasm_gen_add(tail(uses), kill, gen)
    } else {
        xa_be_wasm_gen_add(tail(uses), kill, map_put(gen, head(uses), true))
    }
}

/// Walk a block's instructions forward accumulating (gen . kill).
pub fn xa_be_wasm_genkill_loop(insts: Val, i: Val, n: Val, valtbl: Val, gen: Val, kill: Val) -> Val {
    if (i >= n) {
        cons(gen, kill)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let uses = xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_inst_args(ins), None), valtbl, None);
        let gen1 = xa_be_wasm_gen_add(uses, kill, gen);
        let kill1 = xa_be_wasm_set_add_list(xa_be_wasm_dst_names(xa_air_inst_dsts(ins), None), kill);
        xa_be_wasm_genkill_loop(insts, al_wrap((i + 1)), n, valtbl, gen1, kill1)
    }
}

/// Build per-block vectors: names, succ index lists, gen and kill sets.
pub fn xa_be_wasm_cfg_info(blks: Val, valtbl: Val) -> Val {
    let n = xa_air_v_nblks(blks);
    let bidx = xa_be_wasm_bidx_loop(blks, 0, n, HashMap::new());
    vec![n, bidx, xa_be_wasm_blk_infos(blks, 0, n, bidx, valtbl, HashMap::new())]
}

/// Map block names to dispatcher indices.
pub fn xa_be_wasm_bidx_loop(blks: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_be_wasm_bidx_loop(blks, al_wrap((i + 1)), n, map_put(m, xa_air_blk_name(xa_air_v_blk_at(blks, i)), i))
    }
}

/// Per-block (succ-indices gen kill) records as an index-keyed map.
pub fn xa_be_wasm_blk_infos(blks: Val, i: Val, n: Val, bidx: Val, valtbl: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let succs = xa_be_wasm_names_to_idx(xa_be_wasm_term_succs(xa_air_blk_term(b)), bidx, None);
        let gk = xa_be_wasm_blk_genkill(b, valtbl);
        xa_be_wasm_blk_infos(blks, al_wrap((i + 1)), n, bidx, valtbl, map_put(acc, i, vec![succs, head(gk), tail(gk)]))
    }
}

/// Translate block names to indices.
pub fn xa_be_wasm_names_to_idx(names: Val, bidx: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let i = bidx.get(head(names));
        if i.is_none() {
            panic!("{}", concat("xa-be-wasm: unknown block target ", head(names).to_string()));
        } else {
            xa_be_wasm_names_to_idx(tail(names), bidx, cons(i, acc))
        }
    }
}

/// Fetch the live-in set of block i (empty map when not yet computed).
pub fn xa_be_wasm_set_of(livein: Val, i: Val) -> Val {
    let s = livein.get(i);
    if s.is_none() {
        HashMap::new()
    } else {
        s
    }
}

/// Live-out of block i = union of successor live-ins.
pub fn xa_be_wasm_live_out(succs: Val, livein: Val, acc: Val) -> Val {
    if succs.is_none() {
        acc
    } else {
        xa_be_wasm_live_out(tail(succs), livein, xa_be_wasm_set_union(acc, xa_be_wasm_set_of(livein, head(succs))))
    }
}

/// One backward sweep of live-in recomputation; returns (changed-p . livein-vec).
pub fn xa_be_wasm_live_sweep(infos: Val, livein: Val, i: Val, changed: Val) -> Val {
    if (i < 0) {
        cons(changed, livein)
    } else {
        let inf = infos.get(i);
        let out = xa_be_wasm_live_out(nth(0, inf), livein, HashMap::new());
        let in_ = xa_be_wasm_set_union(nth(1, inf), xa_be_wasm_set_del_list(map_keys(nth(2, inf)), out));
        let old = xa_be_wasm_set_of(livein, i);
        let same = (map_keys(in_).len() == map_keys(old).len());
        if al_truthy(same) {
            xa_be_wasm_live_sweep(infos, livein, al_wrap((i - 1)), changed)
        } else {
            xa_be_wasm_live_sweep(infos, map_put(livein, i, in_), al_wrap((i - 1)), true)
        }
    }
}

/// Iterate live-in sweeps to a fixed point (sets only grow, so equal sizes mean equal sets).
pub fn xa_be_wasm_live_fix(infos: Val, livein: Val, n: Val) -> Val {
    let r = xa_be_wasm_live_sweep(infos, livein, al_wrap((n - 1)), None);
    if al_truthy(head(r)) {
        xa_be_wasm_live_fix(infos, tail(r), n)
    } else {
        tail(r)
    }
}

/// Backward walk over one block recording, for each safepoint instruction, the val names live across it.
pub fn xa_be_wasm_across_blk(insts: Val, i: Val, live: Val, valtbl: Val, bi: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let dn = xa_be_wasm_dst_names(xa_air_inst_dsts(ins), None);
        let after = xa_be_wasm_set_del_list(dn, live);
        let acc1 = if al_truthy(xa_be_wasm_safepoint_p(ins)) {
            {
                let xs = xa_be_wasm_set_add_list(xa_be_wasm_post_uses(ins, valtbl), after);
                map_put(acc, al_wrap((al_wrap((bi * 100000)) + i)), map_keys(xs))
            }
        } else {
            acc
        };
        let uses = xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_inst_args(ins), None), valtbl, None);
        let before = xa_be_wasm_set_add_list(uses, after);
        xa_be_wasm_across_blk(insts, al_wrap((i - 1)), before, valtbl, bi, acc1)
    }
}

/// Compute the across map (key bi*100000+ii -> val names) over all blocks.
pub fn xa_be_wasm_across_all(blks: Val, infos: Val, livein: Val, i: Val, n: Val, valtbl: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let inf = infos.get(i);
        let out = xa_be_wasm_live_out(nth(0, inf), livein, HashMap::new());
        let tm = xa_air_blk_term(b);
        let tuses = if tm.is_none() {
            None
        } else {
            xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_term_args(tm), None), valtbl, None)
        };
        let live = xa_be_wasm_set_add_list(tuses, out);
        let insts = xa_air_blk_insts(b);
        xa_be_wasm_across_all(blks, infos, livein, al_wrap((i + 1)), n, valtbl, xa_be_wasm_across_blk(insts, al_wrap((xa_air_v_ninsts(insts) - 1)), live, valtbl, i, acc))
    }
}

/// Assign one shadow slot per val name appearing in any across set, returning (slot-map . K).
pub fn xa_be_wasm_assign_slots(keys: Val, across: Val, m: Val, k: Val) -> Val {
    if keys.is_none() {
        cons(m, k)
    } else {
        let r = xa_be_wasm_assign_names(across.get(head(keys)), m, k);
        xa_be_wasm_assign_slots(tail(keys), across, head(r), tail(r))
    }
}

/// Assign slots to fresh names.
pub fn xa_be_wasm_assign_names(names: Val, m: Val, k: Val) -> Val {
    if names.is_none() {
        cons(m, k)
    } else if (!m.get(head(names)).is_none()) {
        xa_be_wasm_assign_names(tail(names), m, k)
    } else {
        xa_be_wasm_assign_names(tail(names), map_put(m, head(names), k), al_wrap((k + 1)))
    }
}

/// Local index of an SSA value in the current function (error when unknown).
pub fn xa_be_wasm_loc(name: Val, fx: Val) -> Val {
    let i = fx.get("loc").get(name);
    if i.is_none() {
        panic!("{}", concat("xa-be-wasm: unknown SSA value ", name.to_string(), " in ", fx.get("name").to_string()));
    } else {
        i
    }
}

/// Wasm valtype of an SSA value's local.
pub fn xa_be_wasm_lvt(name: Val, fx: Val) -> Val {
    let v = fx.get("lvt").get(name);
    if v.is_none() {
        126
    } else {
        v
    }
}

/// Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
pub fn xa_be_wasm_conv(from: Val, to: Val, acc: Val) -> Val {
    if (from == to) {
        acc
    } else if ((from == 127) && (to == 126)) {
        cons(173, acc)
    } else if ((from == 126) && (to == 127)) {
        cons(167, acc)
    } else if ((from == 126) && (to == 124)) {
        cons(191, acc)
    } else if ((from == 124) && (to == 126)) {
        cons(189, acc)
    } else if ((from == 126) && (to == 125)) {
        cons(190, cons(167, acc))
    } else if ((from == 125) && (to == 126)) {
        cons(172, cons(188, acc))
    } else if ((from == 127) && (to == 125)) {
        cons(190, acc)
    } else if ((from == 125) && (to == 127)) {
        cons(188, acc)
    } else if ((from == 124) && (to == 125)) {
        cons(182, acc)
    } else if ((from == 125) && (to == 124)) {
        cons(187, acc)
    } else if ((from == 127) && (to == 124)) {
        cons(191, cons(173, acc))
    } else if ((from == 124) && (to == 127)) {
        cons(167, cons(189, acc))
    } else {
        panic!("{}", concat("xa-be-wasm: unsupported value conversion ", from.to_string(), " -> ", to.to_string()));
    }
}

/// Load an 8-byte cell at a data label (`i32.const addr; i64.load`).
pub fn xa_be_wasm_load_cell(lbl: Val, acc: Val) -> Val {
    xa_obj_wasm_mem(41, 3, 0, xa_be_wasm_addr32(lbl, 0, acc))
}

/// Decode an imm-f payload string into its IEEE-754 64-bit pattern.
pub fn xa_be_wasm_fbits(a1: Val) -> Val {
    let sp = xa_be_a64_float_special_bits(a1);
    if (!sp.is_none()) {
        sp
    } else if al_truthy(xa_air_hex_imm_p(a1)) {
        xa_be_a64_parse_hex_i64(a1)
    } else {
        xa_be_a64_f64_to_bits(f64(a1))
    }
}

/// Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc).
pub fn xa_be_wasm_new_lbl(pfx: Val, mc: Val) -> Val {
    let lp = xa_cmod_next_id(mc.get("cmod"));
    let cm = tail(lp);
    cons(xa_obj_sym(pfx, head(lp), cm), map_put(mc, "cmod", cm))
}

/// Append one data IR record to the cmod data section held in mc.
pub fn xa_be_wasm_emit_data(rec: Val, mc: Val) -> Val {
    map_put(mc, "cmod", xa_cmod_emit_data(rec, mc.get("cmod")))
}

/// Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val.
pub fn xa_be_wasm_static_f64_box(bits: Val, mc: Val, acc: Val) -> Val {
    let lp = xa_be_wasm_new_lbl("xbw_df64_", mc);
    let lbl = head(lp);
    let mc1 = {
        let __th_1 = tail(lp);
        let __th_2 = xa_be_wasm_emit_data(vec![50], __th_1);
        let __th_3 = xa_be_wasm_emit_data(vec![0, lbl], __th_2);
        let __th_4 = xa_be_wasm_emit_data(vec![46, 4312], __th_3);
        xa_be_wasm_emit_data(vec![46, bits], __th_4)
    };
    cons(xa_be_wasm_addr64(lbl, 5, acc), mc1)
}

/// Push a static string object pointer (tag 2), using the empty-string singleton for "".
pub fn xa_be_wasm_str_const(s: Val, mc: Val, acc: Val) -> Val {
    if (s.len() == 0) {
        cons(xa_be_wasm_load_cell("rt_val_empty_str", acc), mc)
    } else {
        let pr = xa_cmod_intern_str(s, mc.get("cmod"));
        let cm = tail(pr);
        let lbl = xa_obj_sym("xstr_", head(pr), cm);
        cons(xa_be_wasm_addr64(lbl, 2, acc), map_put(mc, "cmod", cm))
    }
}

/// Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t).
pub fn xa_be_wasm_sym_const(s: Val, mc: Val, acc: Val) -> Val {
    let low = string_downcase(s);
    if (low == "t") {
        cons(xa_be_wasm_load_cell("rt_val_t", acc), mc)
    } else {
        let pr = xa_cmod_intern_sym(low, mc.get("cmod"));
        let cm = tail(pr);
        let lbl = xa_obj_sym("xsym_", head(pr), cm);
        cons(xa_be_wasm_load_cell(lbl, acc), map_put(mc, "cmod", cm))
    }
}

/// Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot.
pub fn xa_be_wasm_int_val(n: Val, mc: Val, acc: Val) -> Val {
    if al_truthy(xa_be_a64_fixnum_fits(n)) {
        cons(xa_obj_wasm_i64_const((n * 8), acc), mc)
    } else {
        let pr = xa_cmod_intern_big(number_to_string(n), mc.get("cmod"));
        let cm = tail(pr);
        let lbl = xa_obj_sym("xbig_", head(pr), cm);
        cons(xa_be_wasm_load_cell(lbl, acc), map_put(mc, "cmod", cm))
    }
}

/// Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val.
pub fn xa_be_wasm_tvec_const(kind: Val, payload: Val, mc: Val, acc: Val) -> Val {
    let lp = xa_be_wasm_new_lbl("xbw_dtv_", mc);
    let lbl = head(lp);
    let xs = (if payload.is_none() { None } else { xa_be_a64_vec_to_list(payload) });
    let n = xa_list_len(xs);
    let knum = (if (kind == "u8-vec") { 248 } else { (if (kind == "i32-vec") { 184 } else { 136 }) });
    let eb = (if (kind == "u8-vec") { 1 } else { (if (kind == "i32-vec") { 4 } else { 8 }) });
    let aligned = xa_be_a64_align_up((16 + (n * eb)), 8);
    let hdr = (knum + (aligned * 256));
    let mc1 = {
        let __th_1 = tail(lp);
        let __th_2 = xa_be_wasm_emit_data(vec![50], __th_1);
        let __th_3 = xa_be_wasm_emit_data(vec![0, lbl], __th_2);
        let __th_4 = xa_be_wasm_emit_data(vec![46, hdr], __th_3);
        xa_be_wasm_emit_data(vec![46, n], __th_4)
    };
    let cm = mc1.get("cmod");
    let cm2 = (if (kind == "u8-vec") { xa_be_a64_emit_byte_list_data(xs, cm) } else { (if (kind == "i32-vec") { xa_be_a64_emit_i32_list_data(xs, cm) } else { xa_be_a64_emit_i64_list_data(xs, cm) }) });
    cons(xa_be_wasm_addr64(lbl, 5, acc), map_put(mc1, "cmod", cm2))
}

/// Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules).
pub fn xa_be_wasm_data_const(lbl: Val, boxed: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let dm = fx.get("dm");
    let entry = (if dm.is_none() { None } else { dm.get(lbl) });
    if entry.is_none() {
        panic!("{}", concat("unsupported on wasm32: unresolved AIR data label ", lbl.to_string()));
    } else {
        let kind = nth(0, entry);
        let payload = nth(1, entry);
        if (kind == "string") {
            xa_be_wasm_str_const(payload, mc, acc)
        } else if (kind == "bytes") {
            if stringp(payload) {
                xa_be_wasm_str_const(payload, mc, acc)
            } else {
                xa_be_wasm_str_const(xa_be_wasm_bytes_to_str(xa_be_a64_vec_to_list(payload), None), mc, acc)
            }
        } else if (kind == "raw") {
            if numberp(payload) {
                cons(xa_obj_wasm_i64_const(payload, acc), mc)
            } else if stringp(payload) {
                let lp = xa_be_wasm_new_lbl("xbw_dr_", mc);
                let l2 = head(lp);
                let mc1 = tail(lp);
                let cm = xa_be_a64_emit_raw_str_data(l2, payload, mc1.get("cmod"));
                cons(xa_be_wasm_addr64(l2, 0, acc), map_put(mc1, "cmod", cm))
            } else if (pairp(payload) || vecp(payload)) {
                let lp = xa_be_wasm_new_lbl("xbw_dr_", mc);
                let l2 = head(lp);
                let mc1 = {
                    let __th_1 = tail(lp);
                    let __th_2 = xa_be_wasm_emit_data(vec![50], __th_1);
                    xa_be_wasm_emit_data(vec![0, l2], __th_2)
                };
                let cm = xa_be_a64_emit_byte_list_data(xa_be_a64_vec_to_list(payload), mc1.get("cmod"));
                cons(xa_be_wasm_addr64(l2, 0, acc), map_put(mc1, "cmod", cm))
            } else {
                cons(xa_obj_wasm_i64_const(0, acc), mc)
            }
        } else if (kind == "symbol") {
            xa_be_wasm_sym_const(payload.to_string(), mc, acc)
        } else if (kind == "bigint") {
            let dec = (if stringp(payload) { payload } else { number_to_string(payload) });
            let pr = xa_cmod_intern_big(dec, mc.get("cmod"));
            let cm = tail(pr);
            cons(xa_be_wasm_load_cell(xa_obj_sym("xbig_", head(pr), cm), acc), map_put(mc, "cmod", cm))
        } else if (kind == "f64") {
            let bits = xa_be_wasm_fbits((if f64p(payload) { f64_to_str(payload) } else { payload.to_string() }));
            if al_truthy(boxed) {
                xa_be_wasm_static_f64_box(bits, mc, acc)
            } else {
                cons(xa_obj_wasm_i64_const(bits, acc), mc)
            }
        } else if ((kind == "u8-vec") || (kind == "i32-vec") || (kind == "i64-vec")) {
            xa_be_wasm_tvec_const(kind, payload, mc, acc)
        } else if ((kind == "pair") || (kind == "vec") || (kind == "map")) {
            let qv = xa_be_a64_norm_qval(payload);
            let pr = xa_cmod_add_quote(qv, mc.get("cmod"));
            let cm = tail(pr);
            cons(xa_be_wasm_load_cell(xa_obj_sym("xq_", head(pr), cm), acc), map_put(mc, "cmod", cm))
        } else {
            cons(xa_obj_wasm_i64_const(7, acc), mc)
        }
    }
}

/// Convert a list of byte integers into a byte string.
pub fn xa_be_wasm_bytes_to_str(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xa_be_wasm_bytes_to_str(tail(xs), cons(bytes_byte(head(xs)), acc))
    }
}

/// Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
/// (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
pub fn xa_be_wasm_op(op: Val, want: Val, boxed: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    let a1 = xa_air_v_op_arg1(op);
    if al_eq(tag, sym("var")) {
        cons(
            xa_be_wasm_conv(xa_be_wasm_lvt(a1, fx), want, xa_obj_wasm_local_get(xa_be_wasm_loc(a1, fx), acc)),
            mc
        )
    } else if al_eq(tag, sym("imm-i")) {
        if al_truthy(boxed) {
            let r = xa_be_wasm_int_val(a1, mc, acc);
            cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
        } else if (want == 127) {
            cons(xa_obj_wasm_i32_const(a1, acc), mc)
        } else if (want == 124) {
            cons(xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(f64(a1)), acc), mc)
        } else if (want == 125) {
            cons(cons(182, xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(f64(a1)), acc)), mc)
        } else {
            cons(xa_obj_wasm_i64_const(a1, acc), mc)
        }
    } else if al_eq(tag, sym("imm-f")) {
        let bits = xa_be_wasm_fbits(a1);
        if al_truthy(boxed) {
            let r = xa_be_wasm_static_f64_box(bits, mc, acc);
            cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
        } else if (want == 124) {
            cons(xa_obj_wasm_f64_const_bits(bits, acc), mc)
        } else if (want == 125) {
            cons(cons(182, xa_obj_wasm_f64_const_bits(bits, acc)), mc)
        } else if (want == 127) {
            cons(xa_obj_wasm_i32_const(al_mod(bits, 4294967296), acc), mc)
        } else {
            cons(xa_obj_wasm_i64_const(bits, acc), mc)
        }
    } else if al_eq(tag, sym("imm-nil")) {
        cons(xa_be_wasm_conv(126, want, xa_obj_wasm_i64_const(7, acc)), mc)
    } else if al_eq(tag, sym("imm-t")) {
        cons(xa_be_wasm_conv(126, want, xa_be_wasm_load_cell("rt_val_t", acc)), mc)
    } else if al_eq(tag, sym("imm-sym")) {
        let r = xa_be_wasm_sym_const(a1.to_string(), mc, acc);
        cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    } else if al_eq(tag, sym("imm-str")) {
        let r = xa_be_wasm_str_const(a1, mc, acc);
        cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    } else if al_eq(tag, sym("imm-data")) {
        let r = xa_be_wasm_data_const(a1, boxed, fx, mc, acc);
        cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    } else {
        panic!("{}", concat("xa-be-wasm: unsupported operand ", op.to_string()));
    }
}

/// Push a list of operands converted to the given valtype list (raw immediates).
pub fn xa_be_wasm_ops(ops: Val, wants: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if ops.is_none() {
        cons(acc, mc)
    } else if wants.is_none() {
        panic!("{}", concat("xa-be-wasm: too many call arguments in ", fx.get("name").to_string()));
    } else {
        let r = xa_be_wasm_op(head(ops), head(wants), None, fx, mc, acc);
        xa_be_wasm_ops(tail(ops), tail(wants), fx, tail(r), head(r))
    }
}

/// Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name`.
pub fn xa_be_wasm_set(name: Val, from: Val, fx: Val, acc: Val) -> Val {
    xa_obj_wasm_local_set(
        xa_be_wasm_loc(name, fx),
        xa_be_wasm_conv(from, xa_be_wasm_lvt(name, fx), acc)
    )
}

/// Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types).
pub fn xa_be_wasm_wrap(ty: Val, acc: Val) -> Val {
    if (ty == "i8") {
        cons(194, acc)
    } else if (ty == "i16") {
        cons(195, acc)
    } else if (ty == "i32") {
        cons(196, acc)
    } else {
        acc
    }
}

/// Byte mask for zero-extending a narrow source type (nil for 64-bit types).
pub fn xa_be_wasm_zmask(ty: Val) -> Val {
    if (ty == "i8") {
        255
    } else if (ty == "i16") {
        65535
    } else if (ty == "i32") {
        4294967295
    } else {
        None
    }
}

/// Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8).
pub fn xa_be_wasm_mem_width(ty: Val) -> Val {
    if ((ty == "i8") || (ty == "b1")) {
        1
    } else if (ty == "i16") {
        2
    } else if ((ty == "i32") || (ty == "f32")) {
        4
    } else if (ty == "vec") {
        16
    } else {
        8
    }
}

/// Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes (its width plus any
/// static memarg offset). An address below 4 KiB, or one whose last byte lies past memory, raises the recoverable
/// memory-fault error (rt_wasm_oob_trap leaves through the exit tag) instead of an uncatchable wasm trap, so export-c
/// wrappers still unwind their shadow frames, arenas and FFI buffers. The test is (addr - 4096) >u ($memlim4k - nb);
/// $memlim4k is always far above nb, so the right side cannot wrap.
pub fn xa_be_wasm_chk_addr(nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let ta = fx.get("ta");
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_tee(ta, __th_1);
    let __th_3 = xa_obj_wasm_i64_const(4096, __th_2);
    let __th_4 = xa_obj_wasm_op(125, __th_3);
    let __th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_4);
    let __th_6 = xa_be_wasm_chk_span(nb, __th_5);
    let __th_7 = xa_obj_wasm_if(64, __th_6);
    let __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_7);
    let __th_9 = xa_obj_wasm_unreachable(__th_8);
    let __th_10 = xa_obj_wasm_end(__th_9);
    let __th_11 = xa_obj_wasm_local_get(ta, __th_10);
    xa_obj_wasm_op(167, __th_11)
}

/// Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
/// traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
pub fn xa_be_wasm_chk_span(nb: Val, acc: Val) -> Val {
    if (nb <= 1) {
        xa_obj_wasm_op(90, acc)
    } else {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_i64_const(nb, __th_1);
        let __th_3 = xa_obj_wasm_op(125, __th_2);
        xa_obj_wasm_op(86, __th_3)
    }
}

/// Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
/// accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
pub fn xa_be_wasm_chk_range(n: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_get(fx.get("ta"), __th_1);
    let __th_3 = xa_obj_wasm_i64_const(4096, __th_2);
    let __th_4 = xa_obj_wasm_op(125, __th_3);
    let __th_5 = xa_obj_wasm_local_get(n, __th_4);
    let __th_6 = xa_obj_wasm_op(124, __th_5);
    let __th_7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_6);
    let __th_8 = xa_obj_wasm_op(86, __th_7);
    let __th_9 = xa_obj_wasm_if(64, __th_8);
    let __th_10 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_9);
    let __th_11 = xa_obj_wasm_unreachable(__th_10);
    xa_obj_wasm_end(__th_11)
}

/// Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
pub fn xa_be_wasm_addr(base: Val, off: Val, nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let r1 = if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
        r0
    } else {
        {
            let r = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            cons(cons(124, head(r)), tail(r))
        }
    };
    cons(xa_be_wasm_chk_addr(nb, fx, tail(r1), head(r1)), tail(r1))
}

/// Push the i32 address base + idx*scale + off, checked for an nb-byte access.
pub fn xa_be_wasm_addrx(base: Val, idx: Val, scale: Val, off: Val, nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0));
    let r2 = xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1));
    let a2 = cons(124, cons(126, head(r2)));
    let r3 = xa_be_wasm_op(off, 126, None, fx, tail(r2), a2);
    cons(xa_be_wasm_chk_addr(nb, fx, tail(r3), cons(124, head(r3))), tail(r3))
}

/// Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
pub fn xa_be_wasm_load_ty(ty: Val, acc: Val) -> Val {
    if (ty == "f64") {
        xa_obj_wasm_mem(43, 3, 0, acc)
    } else if (ty == "f32") {
        xa_obj_wasm_mem(42, 2, 0, acc)
    } else if (ty == "i32") {
        xa_obj_wasm_mem(52, 2, 0, acc)
    } else if (ty == "i16") {
        xa_obj_wasm_mem(50, 1, 0, acc)
    } else if (ty == "i8") {
        xa_obj_wasm_mem(48, 0, 0, acc)
    } else if (ty == "b1") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_mem(45, 0, 0, __th_1);
        let __th_3 = xa_obj_wasm_i32_const(0, __th_2);
        xa_obj_wasm_op(71, __th_3)
    } else if (ty == "vec") {
        xa_obj_wasm_uleb(0, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(0, cons(253, acc))))
    } else {
        xa_obj_wasm_mem(41, 3, 0, acc)
    }
}

/// Emit a typed store of (i32 address, value) on the stack.
pub fn xa_be_wasm_store_ty(ty: Val, acc: Val) -> Val {
    if (ty == "f64") {
        xa_obj_wasm_mem(57, 3, 0, acc)
    } else if (ty == "f32") {
        xa_obj_wasm_mem(56, 2, 0, acc)
    } else if (ty == "i32") {
        xa_obj_wasm_mem(62, 2, 0, acc)
    } else if (ty == "i16") {
        xa_obj_wasm_mem(61, 1, 0, acc)
    } else if (ty == "i8") {
        xa_obj_wasm_mem(60, 0, 0, acc)
    } else if (ty == "b1") {
        xa_obj_wasm_mem(58, 0, 0, acc)
    } else if (ty == "vec") {
        xa_obj_wasm_uleb(0, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(11, cons(253, acc))))
    } else {
        xa_obj_wasm_mem(55, 3, 0, acc)
    }
}

/// Valtype produced by xa-be-wasm-load-ty for an AIR memory type.
pub fn xa_be_wasm_mem_vt(ty: Val) -> Val {
    if (ty == "f64") {
        124
    } else if (ty == "f32") {
        125
    } else if (ty == "b1") {
        127
    } else if (ty == "vec") {
        123
    } else {
        126
    }
}

/// Extract the AIR type name of an (imm-type T) first operand, or nil.
pub fn xa_be_wasm_imm_type(args: Val) -> Val {
    if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) {
        xa_be_wasm_tyname(xa_air_v_op_arg1(head(args)))
    } else {
        None
    }
}

/// Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name.
pub fn xa_be_wasm_fn_info(name: Val, mc: Val) -> Val {
    mc.get("fns").get(name)
}

/// Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc).
pub fn xa_be_wasm_thunk_slot(name: Val, mc: Val) -> Val {
    let hit = mc.get("thunks").get(name);
    if (!hit.is_none()) {
        cons(hit, mc)
    } else if (xa_be_wasm_fn_info(name, mc)).is_none() {
        panic!("{}", concat("xa-be-wasm: address of unknown function ", name.to_string()));
    } else {
        let k = al_wrap((mc.get("nthunk") + 1));
        cons(
            k,
            {
                let __th_1 = mc;
                let __th_2 = xa_be_wasm_mput("nthunk", k, __th_1);
                let __th_3 = xa_be_wasm_mput("thunks", map_put(mc.get("thunks"), name, k), __th_2);
                xa_be_wasm_mput("thunk-ord", cons(name, mc.get("thunk-ord")), __th_3)
            }
        )
    }
}

/// Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels.
pub fn xa_be_wasm_code_lbl_name(lbl: Val, mc: Val) -> Val {
    let nm = mc.get("lbl2name").get(lbl);
    if (!nm.is_none()) {
        nm
    } else if (!(xa_be_wasm_fn_info(lbl, mc)).is_none()) {
        lbl
    } else {
        None
    }
}

/// Spill the given val names to their shadow slots.
pub fn xa_be_wasm_spill(names: Val, fx: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let k = fx.get("slots").get(head(names));
        xa_be_wasm_spill(tail(names), fx, {
            let __th_1 = acc;
            let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
            let __th_3 = xa_obj_wasm_local_get(xa_be_wasm_loc(head(names), fx), __th_2);
            xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_3)
        })
    }
}

/// Reload the given val names from their shadow slots (the GC may have moved them).
pub fn xa_be_wasm_reload(names: Val, fx: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let k = fx.get("slots").get(head(names));
        xa_be_wasm_reload(tail(names), fx, {
            let __th_1 = acc;
            let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
            let __th_3 = xa_obj_wasm_mem(41, 3, al_wrap((8 * k)), __th_2);
            let __th_4 = xa_obj_wasm_local_set(xa_be_wasm_loc(head(names), fx), __th_3);
            let __th_5 = xa_obj_wasm_local_get(fx.get("tsb"), __th_4);
            let __th_6 = xa_obj_wasm_i64_const(0, __th_5);
            xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_6)
        })
    }
}

/// Val names live across the safepoint at (bi, ii).
pub fn xa_be_wasm_across(bi: Val, ii: Val, fx: Val) -> Val {
    fx.get("across").get(al_wrap((al_wrap((bi * 100000)) + ii)))
}

/// Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
pub fn xa_be_wasm_stage(args: Val, j: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(acc, mc)
    } else {
        let a0 = xa_obj_wasm_local_get(fx.get("tsb"), acc);
        let r = xa_be_wasm_op(head(args), 126, None, fx, mc, a0);
        let a1 = xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((fx.get("K") + j)))), head(r));
        xa_be_wasm_stage(tail(args), al_wrap((j + 1)), fx, tail(r), a1)
    }
}

/// Push the i32 argv pointer of the stage area.
pub fn xa_be_wasm_argv32(fx: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
    let __th_3 = xa_obj_wasm_i32_const(al_wrap((8 * fx.get("K"))), __th_2);
    xa_obj_wasm_op(106, __th_3)
}

/// Clear expired stage roots after their consumer returns, without disturbing the primary result.
pub fn xa_be_wasm_clear_stage(n: Val, fx: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        let __th_1 = acc;
        let __th_2 = xa_be_wasm_argv32(fx, __th_1);
        let __th_3 = xa_obj_wasm_i32_const(0, __th_2);
        let __th_4 = xa_obj_wasm_i32_const(al_wrap((n * 8)), __th_3);
        xa_obj_wasm_memory_fill(__th_4)
    }
}

/// Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
pub fn xa_be_wasm_recv(dsts: Val, pvt: Val, fixed_n: Val, fx: Val, acc: Val) -> Val {
    if dsts.is_none() {
        if pvt.is_none() {
            acc
        } else {
            xa_obj_wasm_drop(acc)
        }
    } else {
        let a0 = if pvt.is_none() {
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(7, acc))
        } else {
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), pvt, fx, acc)
        };
        xa_be_wasm_recv_extra(tail(dsts), 1, fixed_n, fx, a0)
    }
}

/// Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
pub fn xa_be_wasm_recv_extra(dsts: Val, k: Val, fixed_n: Val, fx: Val, acc: Val) -> Val {
    if (dsts.is_none() || (k > 7)) {
        acc
    } else {
        let nm = xa_air_v_dst_name(head(dsts));
        let a1 = if ((!fixed_n.is_none()) && (fixed_n > k)) {
            xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), acc)
        } else {
            {
                let __th_1 = acc;
                let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_mvn(), __th_1);
                let __th_3 = xa_obj_wasm_i32_const(k, __th_2);
                let __th_4 = xa_obj_wasm_op(74, __th_3);
                let __th_5 = xa_obj_wasm_if(126, __th_4);
                let __th_6 = xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), __th_5);
                let __th_7 = xa_obj_wasm_else(__th_6);
                let __th_8 = xa_obj_wasm_i64_const(7, __th_7);
                xa_obj_wasm_end(__th_8)
            }
        };
        xa_be_wasm_recv_extra(tail(dsts), al_wrap((k + 1)), fixed_n, fx, xa_be_wasm_set(nm, 126, fx, a1))
    }
}

/// Wasm param valtypes of a callable record.
pub fn xa_be_wasm_info_pvts(info: Val) -> Val {
    xa_be_wasm_tys_to_vts(nth(1, info), None)
}

/// Map a list of AIR types to valtypes.
pub fn xa_be_wasm_tys_to_vts(tys: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_tys_to_vts(tail(tys), cons(xa_be_wasm_vt(head(tys)), acc))
    }
}

/// Wasm primary result valtype of a callable record (nil when void).
pub fn xa_be_wasm_info_rvt(info: Val) -> Val {
    let rs = nth(2, info);
    if rs.is_none() {
        None
    } else {
        xa_be_wasm_vt(head(rs))
    }
}

/// Fixed result count of a callable record (nil when var-results).
pub fn xa_be_wasm_info_nres(info: Val) -> Val {
    if al_truthy(nth(3, info)) {
        None
    } else {
        xa_list_len(nth(2, info))
    }
}

/// Is runtime routine `nm` called with the variadic (argc, argv) ABI?
pub fn xa_be_wasm_variadic_p(nm: Val, mc: Val) -> Val {
    let info = xa_be_wasm_fn_info(nm, mc);
    if (!info.is_none()) {
        (if al_truthy(xa_be_a64_rt_variadic_p(nm)) { (xa_list_len(nth(1, info)) == 2) } else { None })
    } else {
        None
    }
}

/// Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
/// Leaves the primary result on the stack; returns (acc mc pvt info).
pub fn xa_be_wasm_emit_call_core(nm: Val, cargs: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let info = xa_be_wasm_fn_info(nm, mc);
    if info.is_none() {
        panic!("{}", concat("unsupported on wasm32: call to unknown function ", nm.to_string()));
    } else if al_truthy(xa_be_wasm_variadic_p(nm, mc)) {
        let r = xa_be_wasm_stage(cargs, 0, fx, mc, acc);
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_obj_wasm_i64_const(xa_list_len(cargs), __th_1);
            let __th_3 = xa_be_wasm_argv32(fx, __th_2);
            let __th_4 = xa_obj_wasm_op(173, __th_3);
            xa_obj_wasm_call(nth(0, info), __th_4)
        };
        vec![xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a1), tail(r), xa_be_wasm_info_rvt(info), info]
    } else {
        let pv = xa_be_wasm_info_pvts(info);
        let _ = if (!(xa_list_len(pv) == xa_list_len(cargs))) {
            panic!("{}", concat("xa-be-wasm: arity mismatch calling ", concat(nm.to_string(), concat(" from ", fx.get("name").to_string()))))
        } else {
            true
        };
        let r = xa_be_wasm_ops(cargs, pv, fx, mc, acc);
        vec![xa_obj_wasm_call(nth(0, info), head(r)), tail(r), xa_be_wasm_info_rvt(info), info]
    }
}

/// Lower call / call.u / call.rt: spill live vals, call, receive results, reload.
pub fn xa_be_wasm_emit_call(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let nm = xa_air_v_callee_name(args);
    let sp = xa_be_wasm_safepoint_p(ins);
    let xs = (if al_truthy(sp) { xa_be_wasm_across(bi, ii, fx) } else { None });
    let a0 = xa_be_wasm_spill(xs, fx, acc);
    let cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, a0);
    let a1 = xa_be_wasm_recv(xa_air_inst_dsts(ins), nth(2, cr), xa_be_wasm_info_nres(nth(3, cr)), fx, nth(0, cr));
    cons(xa_be_wasm_reload(xs, fx, a1), nth(1, cr))
}

/// Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
pub fn xa_be_wasm_clo_callee(clo: Val, argc: Val, tail_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_op(clo, 126, None, fx, mc, acc);
    let ta = fx.get("ta");
    let a1 = {
        let __th_1 = head(r);
        let __th_2 = xa_obj_wasm_local_tee(ta, __th_1);
        let __th_3 = xa_obj_wasm_i64_const(7, __th_2);
        let __th_4 = xa_obj_wasm_op(131, __th_3);
        let __th_5 = xa_obj_wasm_i64_const(4, __th_4);
        let __th_6 = xa_obj_wasm_op(82, __th_5);
        let __th_7 = xa_obj_wasm_if(64, __th_6);
        let __th_8 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_err_notfn", mc)), __th_7);
        let __th_9 = xa_obj_wasm_unreachable(__th_8);
        let __th_10 = xa_obj_wasm_end(__th_9);
        let __th_11 = xa_obj_wasm_local_get(ta, __th_10);
        let __th_12 = xa_be_wasm_clo_argv(tail_p, fx, __th_11);
        let __th_13 = xa_obj_wasm_i32_const(argc, __th_12);
        let __th_14 = xa_obj_wasm_local_get(ta, __th_13);
        let __th_15 = xa_obj_wasm_i64_const(-8, __th_14);
        let __th_16 = xa_obj_wasm_op(131, __th_15);
        let __th_17 = xa_be_wasm_chk_addr(16, fx, mc, __th_16);
        let __th_18 = xa_obj_wasm_mem(41, 3, 8, __th_17);
        xa_obj_wasm_op(167, __th_18)
    };
    cons(a1, tail(r))
}

/// Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
pub fn xa_be_wasm_clo_argv(tail_p: Val, fx: Val, acc: Val) -> Val {
    if al_truthy(tail_p) {
        xa_be_wasm_addr32("rt_wasm_tail_argv", 0, acc)
    } else {
        xa_be_wasm_argv32(fx, acc)
    }
}

/// Lower call.clo / h.mv.call through the uniform closure signature.
pub fn xa_be_wasm_emit_call_clo(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let cargs = tail(args);
    let xs = xa_be_wasm_across(bi, ii, fx);
    let a0 = xa_be_wasm_spill(xs, fx, acc);
    let r1 = xa_be_wasm_stage(cargs, 0, fx, mc, a0);
    let r2 = xa_be_wasm_clo_callee(head(args), xa_list_len(cargs), None, fx, tail(r1), head(r1));
    let a3 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), head(r2));
    let a4 = xa_be_wasm_recv(xa_air_inst_dsts(ins), 126, None, fx, xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a3));
    cons(xa_be_wasm_reload(xs, fx, a4), tail(r2))
}

/// Lower l.alloc: inline bump fast path for constant sizes, rt_alloc otherwise; stores the header.
pub fn xa_be_wasm_emit_alloc(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let op_n = nth(0, args);
    let op_h = nth(1, args);
    let xs = xa_be_wasm_across(bi, ii, fx);
    let ta = fx.get("ta");
    let tb = fx.get("tb");
    let imm_p = (
        al_eq(xa_air_v_op_tag(op_n), sym("imm-i")) &&
        ((xa_air_v_op_arg1(op_n) > 0) && (xa_air_v_op_arg1(op_n) <= 536870912))
    );
    let slow_idx = nth(0, xa_be_wasm_fn_info("rt_alloc_slow", mc));
    let r0 = if al_truthy(imm_p) {
        {
            let sz = xa_be_wasm_align(xa_air_v_op_arg1(op_n), 8);
            cons(
                {
                    let __th_1 = acc;
                    let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_hp(), __th_1);
                    let __th_3 = xa_obj_wasm_i64_const(sz, __th_2);
                    let __th_4 = xa_obj_wasm_op(124, __th_3);
                    let __th_5 = xa_obj_wasm_local_tee(ta, __th_4);
                    let __th_6 = xa_obj_wasm_global_get(xa_be_wasm_g_hl(), __th_5);
                    let __th_7 = xa_obj_wasm_op(88, __th_6);
                    let __th_8 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_7);
                    let __th_9 = xa_obj_wasm_op(69, __th_8);
                    let __th_10 = xa_obj_wasm_op(113, __th_9);
                    let __th_11 = xa_obj_wasm_if(126, __th_10);
                    let __th_12 = xa_obj_wasm_global_get(xa_be_wasm_g_hp(), __th_11);
                    let __th_13 = xa_obj_wasm_local_get(ta, __th_12);
                    let __th_14 = xa_obj_wasm_global_set(xa_be_wasm_g_hp(), __th_13);
                    let __th_15 = xa_obj_wasm_else(__th_14);
                    let __th_16 = xa_be_wasm_spill(xs, fx, __th_15);
                    let __th_17 = xa_obj_wasm_i64_const(sz, __th_16);
                    let __th_18 = xa_obj_wasm_call(slow_idx, __th_17);
                    let __th_19 = xa_be_wasm_reload(xs, fx, __th_18);
                    xa_obj_wasm_end(__th_19)
                },
                mc
            )
        }
    } else {
        {
            let a1 = xa_be_wasm_spill(xs, fx, acc);
            let r = xa_be_wasm_op(op_n, 126, None, fx, mc, a1);
            cons(
                xa_be_wasm_reload(xs, fx, xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc", mc)), head(r))),
                tail(r)
            )
        }
    };
    let a2 = {
        let __th_1 = head(r0);
        let __th_2 = xa_obj_wasm_local_tee(tb, __th_1);
        xa_obj_wasm_op(167, __th_2)
    };
    let r3 = xa_be_wasm_op(op_h, 126, None, fx, tail(r0), a2);
    let a4 = {
        let __th_1 = head(r3);
        let __th_2 = xa_obj_wasm_mem(55, 3, 0, __th_1);
        xa_obj_wasm_local_get(tb, __th_2)
    };
    cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, a4), tail(r3))
}

/// Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
pub fn xa_be_wasm_emit_alloc_fill(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let op_n = nth(0, args);
    let op_h = nth(1, args);
    let op_v = nth(2, args);
    let xs = xa_be_wasm_across(bi, ii, fx);
    let tb = fx.get("tb");
    let vfill = if al_eq(xa_air_v_op_tag(op_v), sym("var")) {
        xa_be_wasm_val_p(xa_air_v_op_arg1(op_v), fx.get("valtbl"))
    } else {
        None
    };
    let wbs = if (al_eq(xa_air_v_op_tag(op_h), sym("imm-i")) && (al_mod(xa_air_v_op_arg1(op_h), 256) == 104)) {
        16
    } else {
        8
    };
    let a1 = xa_be_wasm_spill(xs, fx, acc);
    let r1 = xa_be_wasm_op(op_n, 126, None, fx, mc, a1);
    let a2 = {
        let __th_1 = head(r1);
        let __th_2 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc", mc)), __th_1);
        let __th_3 = xa_be_wasm_reload(xs, fx, __th_2);
        let __th_4 = xa_obj_wasm_local_tee(tb, __th_3);
        xa_obj_wasm_op(167, __th_4)
    };
    let r2 = xa_be_wasm_op(op_h, 126, None, fx, tail(r1), a2);
    let a3 = xa_obj_wasm_local_get(tb, xa_obj_wasm_mem(55, 3, 0, head(r2)));
    let r3 = xa_be_wasm_op(op_n, 126, None, fx, tail(r2), a3);
    let r4 = xa_be_wasm_op(op_v, 126, vfill, fx, tail(r3), head(r3));
    let a5 = {
        let __th_1 = head(r4);
        let __th_2 = xa_obj_wasm_i64_const(wbs, __th_1);
        let __th_3 = xa_obj_wasm_i64_const((if al_truthy(vfill) { 1 } else { 0 }), __th_2);
        let __th_4 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_alloc_fill", tail(r4))), __th_3);
        xa_obj_wasm_local_get(tb, __th_4)
    };
    cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, a5), tail(r4))
}

/// Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
pub fn xa_be_wasm_emit_clo_new(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let fname = xa_air_v_callee_name(args);
    let envs = tail(args);
    let dname = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    if envs.is_none() {
        let clbl = xa_be_a64_clo_lbl(fname, fx.get("flm"));
        if clbl.is_none() {
            panic!("{}", concat("unsupported on wasm32: unknown builtin closure ", fname.to_string()));
        } else {
            cons(xa_be_wasm_set(dname, 126, fx, xa_be_wasm_addr64(clbl, 4, acc)), mc)
        }
    } else {
        let nenv = xa_list_len(envs);
        let h = fx.get("flm").get(fname);
        let arity = (if h.is_none() { 0 } else { nth(2, h) });
        let tnm = if ((!(xa_be_wasm_fn_info(fname, mc)).is_none()) || h.is_none()) {
            fname
        } else {
            xa_be_wasm_code_lbl_name(nth(0, h), mc)
        };
        let sr = xa_be_wasm_thunk_slot((if tnm.is_none() { fname } else { tnm }), mc);
        let xs = xa_be_wasm_across(bi, ii, fx);
        let tb = fx.get("tb");
        let a1 = {
            let __th_1 = acc;
            let __th_2 = xa_be_wasm_spill(xs, fx, __th_1);
            let __th_3 = xa_obj_wasm_i64_const(head(sr), __th_2);
            let __th_4 = xa_obj_wasm_i64_const(arity, __th_3);
            let __th_5 = xa_obj_wasm_i64_const(nenv, __th_4);
            let __th_6 = xa_obj_wasm_i64_const(7, __th_5);
            let __th_7 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc_clo", mc)), __th_6);
            let __th_8 = xa_be_wasm_reload(xs, fx, __th_7);
            xa_obj_wasm_local_set(tb, __th_8)
        };
        let r = xa_be_wasm_clo_fill(envs, 0, fx, tail(sr), a1);
        cons(xa_be_wasm_set(dname, 126, fx, xa_obj_wasm_local_get(tb, head(r))), tail(r))
    }
}

/// Store closure captures at tagged offset 36+8i through the rt_rem_slot barrier.
pub fn xa_be_wasm_clo_fill(envs: Val, i: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if envs.is_none() {
        cons(acc, mc)
    } else {
        let tb = fx.get("tb");
        let a0 = {
            let __th_1 = acc;
            let __th_2 = xa_obj_wasm_local_get(tb, __th_1);
            xa_obj_wasm_op(167, __th_2)
        };
        let r = xa_be_wasm_op(head(envs), 126, None, fx, mc, a0);
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_obj_wasm_mem(55, 3, al_wrap((36 + al_wrap((8 * i)))), __th_1);
            let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
            let __th_4 = xa_obj_wasm_i64_const(al_wrap((36 + al_wrap((8 * i)))), __th_3);
            xa_obj_wasm_op(124, __th_4)
        };
        let r2 = xa_be_wasm_op(head(envs), 126, None, fx, tail(r), a1);
        let a2 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", mc)), head(r2));
        xa_be_wasm_clo_fill(tail(envs), al_wrap((i + 1)), fx, tail(r2), a2)
    }
}

/// Push both operands of a binary op converted to valtype vt.
pub fn xa_be_wasm_op2(args: Val, vt: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(nth(0, args), vt, None, fx, mc, acc);
    xa_be_wasm_op(nth(1, args), vt, None, fx, tail(r0), head(r0))
}

/// Lower a two-operand integer ALU op (i64 opcode, or i32 opcode when the destination is b1), wrapping narrow types.
pub fn xa_be_wasm_alu(ins: Val, op64: Val, op32: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d = head(xa_air_inst_dsts(ins));
    let dn = xa_air_v_dst_name(d);
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let b1p = (dt == "b1");
    let r = xa_be_wasm_op2(xa_air_inst_args(ins), (if al_truthy(b1p) { 127 } else { 126 }), fx, mc, acc);
    if al_truthy(b1p) {
        cons(xa_be_wasm_set(dn, 127, fx, cons(op32, head(r))), tail(r))
    } else {
        cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(op64, head(r)))), tail(r))
    }
}

/// Operand valtype used for an integer compare (i32 when an operand is a b1 value).
pub fn xa_be_wasm_cmp_vt(args: Val, fx: Val) -> Val {
    let a = nth(0, args);
    let b = nth(1, args);
    if ((al_eq(xa_air_v_op_tag(a), sym("var")) && (xa_be_wasm_lvt(xa_air_v_op_arg1(a), fx) == 127)) ||
        (al_eq(xa_air_v_op_tag(b), sym("var")) && (xa_be_wasm_lvt(xa_air_v_op_arg1(b), fx) == 127))) {
        127
    } else {
        126
    }
}

/// Lower an integer compare producing b1.
pub fn xa_be_wasm_cmp(ins: Val, op64: Val, op32: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let vt = xa_be_wasm_cmp_vt(args, fx);
    let r = xa_be_wasm_op2(args, vt, fx, mc, acc);
    let dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    cons(xa_be_wasm_set(dn, 127, fx, cons((if (vt == 127) { op32 } else { op64 }), head(r))), tail(r))
}

/// Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
pub fn xa_be_wasm_shift(ins: Val, kind: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc);
    let zm = xa_be_wasm_zmask(dt);
    let a1 = (if ((kind == "shr") && (!zm.is_none())) { cons(131, xa_obj_wasm_i64_const(zm, head(r0))) } else { head(r0) });
    let r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a1);
    let opc = (if (kind == "shl") { 134 } else { (if (kind == "shr") { 136 } else { 135 }) });
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_be_wasm_wrap(dt, cons(opc, head(r1)))),
        tail(r1)
    )
}

/// Lower overflow-checked and carry ops producing (result, flag).
pub fn xa_be_wasm_ovf(ins: Val, kind: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let rn = xa_air_v_dst_name(nth(0, dsts));
    let fn0 = (if (xa_list_len(dsts) >= 2) { xa_air_v_dst_name(nth(1, dsts)) } else { None });
    let ta = fx.get("ta");
    let tb = fx.get("tb");
    let tc = fx.get("tc");
    let r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc);
    let a0 = xa_obj_wasm_local_set(ta, head(r0));
    let r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a0);
    let a1 = xa_obj_wasm_local_set(tb, head(r1));
    let a2 = (if (kind == "add") { {
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
        let __th_4 = xa_obj_wasm_op(124, __th_3);
        let __th_5 = xa_obj_wasm_local_tee(tc, __th_4);
        let __th_6 = xa_obj_wasm_local_get(ta, __th_5);
        let __th_7 = xa_obj_wasm_op(133, __th_6);
        let __th_8 = xa_obj_wasm_local_get(tc, __th_7);
        let __th_9 = xa_obj_wasm_local_get(tb, __th_8);
        let __th_10 = xa_obj_wasm_op(133, __th_9);
        let __th_11 = xa_obj_wasm_op(131, __th_10);
        let __th_12 = xa_obj_wasm_i64_const(0, __th_11);
        xa_obj_wasm_op(83, __th_12)
    } } else { (if (kind == "sub") { {
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
        let __th_4 = xa_obj_wasm_op(125, __th_3);
        let __th_5 = xa_obj_wasm_local_set(tc, __th_4);
        let __th_6 = xa_obj_wasm_local_get(ta, __th_5);
        let __th_7 = xa_obj_wasm_local_get(tb, __th_6);
        let __th_8 = xa_obj_wasm_op(133, __th_7);
        let __th_9 = xa_obj_wasm_local_get(ta, __th_8);
        let __th_10 = xa_obj_wasm_local_get(tc, __th_9);
        let __th_11 = xa_obj_wasm_op(133, __th_10);
        let __th_12 = xa_obj_wasm_op(131, __th_11);
        let __th_13 = xa_obj_wasm_i64_const(0, __th_12);
        xa_obj_wasm_op(83, __th_13)
    } } else { (if (kind == "addc") { {
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
        let __th_4 = xa_obj_wasm_op(124, __th_3);
        let __th_5 = xa_obj_wasm_local_tee(tc, __th_4);
        let __th_6 = xa_obj_wasm_local_get(ta, __th_5);
        xa_obj_wasm_op(84, __th_6)
    } } else { (if (kind == "subc") { {
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
        let __th_4 = xa_obj_wasm_op(125, __th_3);
        let __th_5 = xa_obj_wasm_local_set(tc, __th_4);
        let __th_6 = xa_obj_wasm_local_get(ta, __th_5);
        let __th_7 = xa_obj_wasm_local_get(tb, __th_6);
        xa_obj_wasm_op(84, __th_7)
    } } else { {
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
        let __th_4 = xa_obj_wasm_op(126, __th_3);
        let __th_5 = xa_obj_wasm_local_set(tc, __th_4);
        let __th_6 = xa_obj_wasm_local_get(ta, __th_5);
        let __th_7 = xa_obj_wasm_op(80, __th_6);
        let __th_8 = xa_obj_wasm_if(127, __th_7);
        let __th_9 = xa_obj_wasm_i32_const(0, __th_8);
        let __th_10 = xa_obj_wasm_else(__th_9);
        let __th_11 = xa_obj_wasm_local_get(ta, __th_10);
        let __th_12 = xa_obj_wasm_i64_const(-1, __th_11);
        let __th_13 = xa_obj_wasm_op(81, __th_12);
        let __th_14 = xa_obj_wasm_if(127, __th_13);
        let __th_15 = xa_obj_wasm_local_get(tb, __th_14);
        let __th_16 = xa_obj_wasm_i64_const(-9223372036854775808, __th_15);
        let __th_17 = xa_obj_wasm_op(81, __th_16);
        let __th_18 = xa_obj_wasm_else(__th_17);
        let __th_19 = xa_obj_wasm_local_get(tc, __th_18);
        let __th_20 = xa_obj_wasm_local_get(ta, __th_19);
        let __th_21 = xa_obj_wasm_op(127, __th_20);
        let __th_22 = xa_obj_wasm_local_get(tb, __th_21);
        let __th_23 = xa_obj_wasm_op(82, __th_22);
        let __th_24 = xa_obj_wasm_end(__th_23);
        xa_obj_wasm_end(__th_24)
    } }) }) }) });
    let a3 = (if fn0.is_none() { xa_obj_wasm_drop(a2) } else { xa_be_wasm_set(fn0, 127, fx, a2) });
    let a4 = xa_be_wasm_set(rn, 126, fx, xa_obj_wasm_local_get(tc, a3));
    cons(a4, tail(r1))
}

/// Lower l.sdiv/l.udiv/l.srem/l.urem with div0 trap and MIN/-1 -> MIN (rem 0) semantics.
pub fn xa_be_wasm_divrem(ins: Val, kind: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let zm = xa_be_wasm_zmask(dt);
    let unsigned = ((kind == "udiv") || (kind == "urem"));
    let ta = fx.get("ta");
    let tb = fx.get("tb");
    let r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc);
    let a0 = xa_obj_wasm_local_set(
        ta,
        if (al_truthy(unsigned) && al_truthy(zm)) {
            cons(131, xa_obj_wasm_i64_const(zm, head(r0)))
        } else {
            head(r0)
        }
    );
    let r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a0);
    let a1 = xa_obj_wasm_local_set(
        tb,
        if (al_truthy(unsigned) && al_truthy(zm)) {
            cons(131, xa_obj_wasm_i64_const(zm, head(r1)))
        } else {
            head(r1)
        }
    );
    let a2 = {
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(tb, __th_1);
        let __th_3 = xa_obj_wasm_op(80, __th_2);
        let __th_4 = xa_obj_wasm_if(64, __th_3);
        let __th_5 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_div_zero", mc)), __th_4);
        let __th_6 = xa_obj_wasm_unreachable(__th_5);
        xa_obj_wasm_end(__th_6)
    };
    let a3 = (if (kind == "udiv") { {
        let __th_1 = a2;
        let __th_2 = xa_obj_wasm_local_get(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
        xa_obj_wasm_op(128, __th_3)
    } } else { (if (kind == "urem") { {
        let __th_1 = a2;
        let __th_2 = xa_obj_wasm_local_get(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(tb, __th_2);
        xa_obj_wasm_op(130, __th_3)
    } } else { {
        let __th_1 = a2;
        let __th_2 = xa_obj_wasm_local_get(tb, __th_1);
        let __th_3 = xa_obj_wasm_i64_const(-1, __th_2);
        let __th_4 = xa_obj_wasm_op(81, __th_3);
        let __th_5 = xa_obj_wasm_if(126, __th_4);
        let __th_6 = xa_obj_wasm_i64_const(0, __th_5);
        let __th_7 = xa_obj_wasm_local_get(ta, __th_6);
        let __th_8 = xa_obj_wasm_op(125, __th_7);
        let __th_9 = xa_be_wasm_sdiv_m1_fix(kind, __th_8);
        let __th_10 = xa_obj_wasm_else(__th_9);
        let __th_11 = xa_obj_wasm_local_get(ta, __th_10);
        let __th_12 = xa_obj_wasm_local_get(tb, __th_11);
        let __th_13 = xa_obj_wasm_op((if (kind == "sdiv") { 127 } else { 129 }), __th_12);
        xa_obj_wasm_end(__th_13)
    } }) });
    cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_be_wasm_wrap(dt, a3)), tail(r1))
}

/// For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN).
pub fn xa_be_wasm_sdiv_m1_fix(kind: Val, acc: Val) -> Val {
    if (kind == "srem") {
        xa_obj_wasm_i64_const(0, xa_obj_wasm_drop(acc))
    } else {
        acc
    }
}

/// Lower a float binary op on f64 or f32 by destination type.
pub fn xa_be_wasm_fbin(ins: Val, o64: Val, o32: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d = head(xa_air_inst_dsts(ins));
    let f32p = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) == "f32");
    let vt = (if al_truthy(f32p) { 125 } else { 124 });
    let r = xa_be_wasm_op2(xa_air_inst_args(ins), vt, fx, mc, acc);
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, cons((if al_truthy(f32p) { o32 } else { o64 }), head(r))),
        tail(r)
    )
}

/// Lower l.fcmp (pred a b) producing b1, covering ordered and unordered IEEE predicates.
pub fn xa_be_wasm_fcmp(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let has_pred = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")));
    let p0 = (if al_truthy(has_pred) { string_downcase(xa_air_v_op_arg1(head(args))) } else { "eq" });
    let pred = (if (p0 == "==") { "eq" } else { (if (p0 == "!=") { "une" } else { (if (p0 == "<") { "olt" } else { (if (p0 == "<=") { "ole" } else { (if (p0 == ">") { "ogt" } else { (if (p0 == ">=") { "oge" } else { p0 }) }) }) }) }) });
    let rem = (if al_truthy(has_pred) { tail(args) } else { args });
    let f32p = ((xa_be_wasm_opty(nth(0, rem), fx) == "f32") || (xa_be_wasm_opty(nth(1, rem), fx) == "f32"));
    let vt = (if al_truthy(f32p) { 125 } else { 124 });
    let tf = (if al_truthy(f32p) { fx.get("tg") } else { fx.get("tf") });
    let tf2 = (if al_truthy(f32p) { fx.get("tg2") } else { fx.get("tf2") });
    let r0 = xa_be_wasm_op(nth(0, rem), vt, None, fx, mc, acc);
    let a0 = xa_obj_wasm_local_set(tf, head(r0));
    let r1 = xa_be_wasm_op(nth(1, rem), vt, None, fx, tail(r0), a0);
    let a1 = xa_obj_wasm_local_set(tf2, head(r1));
    let o = (if al_truthy(f32p) { -6 } else { 0 });
    let ab = xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, None));
    let a2 = (if ((pred == "eq") || (pred == "oeq")) { xa_be_wasm_acc_append(cons((97 + o), ab), a1) } else { (if ((pred == "ne") || (pred == "une")) { xa_be_wasm_acc_append(cons((98 + o), ab), a1) } else { (if ((pred == "lt") || (pred == "olt")) { xa_be_wasm_acc_append(cons((99 + o), ab), a1) } else { (if ((pred == "gt") || (pred == "ogt")) { xa_be_wasm_acc_append(cons((100 + o), ab), a1) } else { (if ((pred == "le") || (pred == "ole")) { xa_be_wasm_acc_append(cons((101 + o), ab), a1) } else { (if ((pred == "ge") || (pred == "oge")) { xa_be_wasm_acc_append(cons((102 + o), ab), a1) } else { (if (pred == "ult") { xa_be_wasm_acc_append(cons(69, cons((102 + o), ab)), a1) } else { (if (pred == "ule") { xa_be_wasm_acc_append(cons(69, cons((100 + o), ab)), a1) } else { (if (pred == "ugt") { xa_be_wasm_acc_append(cons(69, cons((101 + o), ab)), a1) } else { (if (pred == "uge") { xa_be_wasm_acc_append(cons(69, cons((99 + o), ab)), a1) } else { (if ((pred == "ord") || (pred == "uno") || (pred == "ueq") || (pred == "one")) { {
        let ord = {
            let __th_1 = None;
            let __th_2 = xa_obj_wasm_local_get(tf, __th_1);
            let __th_3 = xa_obj_wasm_local_get(tf, __th_2);
            let __th_4 = cons((97 + o), __th_3);
            let __th_5 = xa_obj_wasm_local_get(tf2, __th_4);
            let __th_6 = xa_obj_wasm_local_get(tf2, __th_5);
            let __th_7 = cons((97 + o), __th_6);
            cons(113, __th_7)
        };
        let one = {
            let __th_1 = None;
            let __th_2 = xa_obj_wasm_local_get(tf, __th_1);
            let __th_3 = xa_obj_wasm_local_get(tf2, __th_2);
            let __th_4 = cons((99 + o), __th_3);
            let __th_5 = xa_obj_wasm_local_get(tf, __th_4);
            let __th_6 = xa_obj_wasm_local_get(tf2, __th_5);
            let __th_7 = cons((100 + o), __th_6);
            cons(114, __th_7)
        };
        if (pred == "ord") {
            xa_be_wasm_acc_append(ord, a1)
        } else if (pred == "uno") {
            xa_be_wasm_acc_append(cons(69, ord), a1)
        } else if (pred == "one") {
            xa_be_wasm_acc_append(one, a1)
        } else {
            xa_be_wasm_acc_append(cons(69, one), a1)
        }
    } } else { panic!("{}", concat("unsupported on wasm32: fcmp predicate ", pred)) }) }) }) }) }) }) }) }) }) }) });
    cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 127, fx, a2), tail(r1))
}

/// AIR type name of an operand (vars from the value table, immediates by tag).
pub fn xa_be_wasm_opty(op: Val, fx: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_wasm_vty(xa_air_v_op_arg1(op), fx.get("valtbl"))
    } else {
        xa_be_wasm_tyname(xa_air_v_op_type(op, None))
    }
}

/// Lower a unary op that calls a one-argument wasm runtime helper with i64 operand and result.
pub fn xa_be_wasm_unary_call(ins: Val, helper: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_op(head(xa_air_inst_args(ins)), 126, None, fx, mc, acc);
    let d = head(xa_air_inst_dsts(ins));
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info(helper, mc)), head(r))),
        tail(r)
    )
}

/// Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
pub fn xa_be_wasm_move(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d = head(xa_air_inst_dsts(ins));
    let dn = xa_air_v_dst_name(d);
    let vt = xa_be_wasm_lvt(dn, fx);
    let r = xa_be_wasm_op(head(xa_air_inst_args(ins)), vt, None, fx, mc, acc);
    cons(xa_be_wasm_set(dn, vt, fx, head(r)), tail(r))
}

/// Lower l.load family: (type T) base off.
pub fn xa_be_wasm_emit_load(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
    let r = xa_be_wasm_addr(nth(0, rest), (if pairp(tail(rest)) { nth(1, rest) } else { vec![sym("imm-i"), 0] }), xa_be_wasm_mem_width(mty), fx, mc, acc);
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
        tail(r)
    )
}

/// Lower l.store family: (type T) base off val.
pub fn xa_be_wasm_emit_store(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let vop = nth(2, rest);
    let mty = (if ty.is_none() { xa_be_wasm_opty(vop, fx) } else { ty });
    let r0 = xa_be_wasm_addr(nth(0, rest), nth(1, rest), xa_be_wasm_mem_width(mty), fx, mc, acc);
    let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
    cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
}

/// Lower l.loadx: (type T) base idx scale off.
pub fn xa_be_wasm_emit_loadx(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
    let off = (if (xa_list_len(rest) >= 4) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
    let r = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
        tail(r)
    )
}

/// Lower l.storex: (type T) base idx scale off val.
pub fn xa_be_wasm_emit_storex(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let n = xa_list_len(rest);
    let vop = nth(al_wrap((n - 1)), rest);
    let off = (if (n >= 5) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
    let mty = (if ty.is_none() { xa_be_wasm_opty(vop, fx) } else { ty });
    let r0 = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
    let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
    cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
}

/// Lower l.store.wb obj off v: plain store followed by the rt_rem_slot generational/arena barrier.
pub fn xa_be_wasm_emit_store_wb(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let obj = nth(0, args);
    let off = nth(1, args);
    let v = nth(2, args);
    let r0 = xa_be_wasm_addr(obj, off, 8, fx, mc, acc);
    let r1 = xa_be_wasm_op(v, 126, None, fx, tail(r0), head(r0));
    let a2 = xa_obj_wasm_mem(55, 3, 0, head(r1));
    let r3 = xa_be_wasm_op(obj, 126, None, fx, tail(r1), a2);
    let r4 = xa_be_wasm_op(off, 126, None, fx, tail(r3), head(r3));
    let r5 = xa_be_wasm_op(v, 126, None, fx, tail(r4), cons(124, head(r4)));
    cons(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", mc)), head(r5)), tail(r5))
}

/// Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
pub fn xa_be_wasm_tc_addr(sname: Val, idx: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let sinfo = xa_air_tc_slot_info(sname);
    let _ = if sinfo.is_none() {
        panic!("{}", concat("unsupported on wasm32: unknown TC slot ", sname.to_string()))
    } else {
        true
    };
    let off = (xa_be_wasm_tc_base() + nth(0, sinfo));
    if idx.is_none() {
        cons(xa_obj_wasm_i32_const(off, acc), mc)
    } else if al_eq(xa_air_v_op_tag(idx), sym("imm-i")) {
        cons(xa_obj_wasm_i32_const((off + (8 * xa_air_v_op_arg1(idx))), acc), mc)
    } else {
        let r = xa_be_wasm_op(idx, 126, None, fx, mc, xa_obj_wasm_i64_const(off, acc));
        cons(
            xa_be_wasm_chk_addr(8, fx, tail(r), cons(124, cons(134, xa_obj_wasm_i64_const(3, head(r))))),
            tail(r)
        )
    }
}

/// Lower l.tc.load: [(type T)] slot [idx].
pub fn xa_be_wasm_emit_tc_load(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rem = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let mty = (if al_truthy(xa_air_v_float_type_p(xa_air_v_dst_type(d))) { "f64" } else { "i64" });
    let r = xa_be_wasm_tc_addr(xa_air_v_tc_slot_name(head(rem)), (if pairp(tail(rem)) { nth(1, rem) } else { None }), fx, mc, acc);
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
        tail(r)
    )
}

/// Lower l.tc.store: [(type T)] slot [idx] value.
pub fn xa_be_wasm_emit_tc_store(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rem = (if ty.is_none() { args } else { tail(args) });
    let n = xa_list_len(rem);
    let mty0 = (if ty.is_none() { "i64" } else { ty });
    let mty = (if (mty0 == "f64") { "f64" } else { "i64" });
    let r0 = xa_be_wasm_tc_addr(xa_air_v_tc_slot_name(head(rem)), (if (n == 3) { nth(1, rem) } else { None }), fx, mc, acc);
    let r1 = xa_be_wasm_op(nth(al_wrap((n - 1)), rem), xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
    cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
}

/// Lower l.memcpy dst src n / l.memset dst byte n: a non-positive count is a no-op (as on x86-64 and AArch64), and a
/// positive count or range outside linear memory raises the recoverable memory fault before memory.copy/fill can trap.
pub fn xa_be_wasm_emit_mem_bulk(ins: Val, copy_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let tc = fx.get("tc");
    let r0 = xa_be_wasm_op(nth(2, args), 126, None, fx, mc, acc);
    let a0 = {
        let __th_1 = head(r0);
        let __th_2 = xa_obj_wasm_local_tee(tc, __th_1);
        let __th_3 = xa_obj_wasm_i64_const(0, __th_2);
        let __th_4 = xa_obj_wasm_op(85, __th_3);
        let __th_5 = xa_obj_wasm_if(64, __th_4);
        let __th_6 = xa_obj_wasm_local_get(tc, __th_5);
        let __th_7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_6);
        let __th_8 = xa_obj_wasm_op(86, __th_7);
        let __th_9 = xa_obj_wasm_if(64, __th_8);
        let __th_10 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_9);
        let __th_11 = xa_obj_wasm_unreachable(__th_10);
        xa_obj_wasm_end(__th_11)
    };
    let r1 = xa_be_wasm_op(nth(0, args), 126, None, fx, tail(r0), a0);
    let a1 = xa_be_wasm_chk_range(tc, fx, tail(r1), xa_be_wasm_chk_addr(1, fx, tail(r1), head(r1)));
    let r2 = if al_truthy(copy_p) {
        {
            let r = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r1), a1);
            cons(xa_be_wasm_chk_range(tc, fx, tail(r), xa_be_wasm_chk_addr(1, fx, tail(r), head(r))), tail(r))
        }
    } else {
        xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r1), a1)
    };
    let a3 = {
        let __th_1 = head(r2);
        let __th_2 = xa_obj_wasm_local_get(tc, __th_1);
        xa_obj_wasm_op(167, __th_2)
    };
    let a4 = (if al_truthy(copy_p) { xa_obj_wasm_memory_copy(a3) } else { xa_obj_wasm_memory_fill(a3) });
    cons(xa_obj_wasm_end(a4), tail(r2))
}

/// Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
pub fn xa_be_wasm_emit_atomic(ins: Val, kind: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rem = (if ty.is_none() { args } else { tail(args) });
    let dsts = xa_air_inst_dsts(ins);
    let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(head(dsts))) } else { ty });
    let mvt = xa_be_wasm_mem_vt(mty);
    let ta = fx.get("ta");
    let ti = fx.get("ti");
    let tb = fx.get("tb");
    let r0 = xa_be_wasm_addr(nth(0, rem), nth(1, rem), xa_be_wasm_mem_width(mty), fx, mc, acc);
    let a0 = xa_obj_wasm_local_set(ti, head(r0));
    let old_a = xa_be_wasm_load_ty(mty, xa_obj_wasm_local_get(ti, a0));
    let a1 = xa_obj_wasm_local_set(tb, xa_be_wasm_conv(mvt, 126, old_a));
    if (kind == "cas") {
        let r1 = xa_be_wasm_op(nth(2, rem), 126, None, fx, tail(r0), xa_obj_wasm_local_get(tb, a1));
        let a2 = {
            let __th_1 = xa_be_wasm_wrap(mty, head(r1));
            let __th_2 = xa_obj_wasm_op(81, __th_1);
            let __th_3 = xa_obj_wasm_local_tee(fx.get("ti2"), __th_2);
            let __th_4 = xa_obj_wasm_if(64, __th_3);
            xa_obj_wasm_local_get(ti, __th_4)
        };
        let r2 = xa_be_wasm_op(nth(3, rem), mvt, None, fx, tail(r1), a2);
        let a3 = {
            let __th_1 = head(r2);
            let __th_2 = xa_be_wasm_store_ty(mty, __th_1);
            xa_obj_wasm_end(__th_2)
        };
        let a4 = if pairp(dsts) {
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_local_get(tb, a3))
        } else {
            a3
        };
        let a5 = if (xa_list_len(dsts) >= 2) {
            xa_be_wasm_set(xa_air_v_dst_name(nth(1, dsts)), 127, fx, xa_obj_wasm_local_get(fx.get("ti2"), a4))
        } else {
            a4
        };
        cons(a5, tail(r2))
    } else {
        let a2 = xa_obj_wasm_local_get(ti, a1);
        let r1 = xa_be_wasm_op(nth(2, rem), 126, None, fx, tail(r0), (if (kind == "xadd") { xa_obj_wasm_local_get(tb, a2) } else { a2 }));
        let a3 = (if (kind == "xadd") { cons(124, head(r1)) } else { head(r1) });
        let a4 = xa_be_wasm_store_ty(mty, xa_be_wasm_conv(126, mvt, a3));
        let a5 = if pairp(dsts) {
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_local_get(tb, a4))
        } else {
            a4
        };
        cons(a5, tail(r1))
    }
}

/// Syscall names emulated by `rt_wasm_sys_<name>` routines.
pub fn xa_be_wasm_sys_routine_p(nm: Val) -> Val {
    (
        (nm == "mmap") ||
        (
            (nm == "munmap") ||
            (
                (nm == "write") ||
                ((nm == "read") || ((nm == "exit_group") || ((nm == "exit") || (nm == "clock_gettime"))))
            )
        )
    )
}

/// Model the few portable runtime probes with defined single-instance behavior.
pub fn xa_be_wasm_sys_const(nm: Val) -> Val {
    if ((nm == "futex") ||
        (nm == "sched_yield") ||
        (nm == "nanosleep") ||
        (nm == "madvise") ||
        (nm == "mprotect") ||
        (nm == "rt_sigaction") ||
        (nm == "rt_sigprocmask") ||
        (nm == "sigaltstack") ||
        (nm == "close") ||
        (nm == "fsync") ||
        (nm == "membarrier") ||
        (nm == "set_robust_list") ||
        (nm == "munlock") ||
        (nm == "mlock")) {
        0
    } else if ((nm == "getpid") || (nm == "gettid") || (nm == "getppid")) {
        1
    } else if ((nm == "getuid") || (nm == "geteuid") || (nm == "getgid") || (nm == "getegid")) {
        0
    } else {
        None
    }
}

/// Format a user-facing diagnostic for an unsupported syscall on wasm32.
pub fn xa_be_wasm_unsup_sys_msg(nm: Val, wasi: Val) -> Val {
    if ((nm == "openat") ||
        (nm == "open") ||
        (nm == "statx") ||
        (nm == "newfstatat") ||
        (nm == "fstat") ||
        (nm == "stat") ||
        (nm == "lstat") ||
        (nm == "unlinkat") ||
        (nm == "unlink") ||
        (nm == "mkdirat") ||
        (nm == "mkdir") ||
        (nm == "renameat") ||
        (nm == "rename") ||
        (nm == "getdents64") ||
        (nm == "readlinkat") ||
        (nm == "getcwd") ||
        (nm == "ftruncate") ||
        (nm == "lseek")) {
        concat("unsupported on ", (if al_truthy(wasi) { "wasm32-wasi" } else { "wasm32" }), ": filesystem access (", (if (nm == "openat") { "open" } else { (if (nm == "statx") { "stat" } else { nm }) }), ")")
    } else {
        concat("unsupported on wasm32: syscall ", nm)
    }
}

/// Lower a supported syscall to emulation or a documented probe result.
pub fn xa_be_wasm_emit_sys(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let nm = string_downcase(xa_air_v_op_arg1(head(args)).to_string());
    let dsts = xa_air_inst_dsts(ins);
    let rnm = concat("rt_wasm_sys_", nm);
    if (al_truthy(xa_be_wasm_sys_routine_p(nm)) && (!(xa_be_wasm_fn_info(rnm, mc)).is_none())) {
        let info = xa_be_wasm_fn_info(rnm, mc);
        let np = xa_list_len(nth(1, info));
        let cargs = xa_be_wasm_take_pad(tail(args), np, None);
        let r = xa_be_wasm_ops(cargs, xa_be_wasm_info_pvts(info), fx, mc, acc);
        let a1 = xa_obj_wasm_call(nth(0, info), head(r));
        cons(
            if pairp(dsts) {
                xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
            } else {
                xa_obj_wasm_drop(a1)
            },
            tail(r)
        )
    } else {
        let v = xa_be_wasm_sys_const(nm);
        if v.is_none() {
            panic!("{}", xa_be_wasm_unsup_sys_msg(nm, mc.get("wasi")));
        } else {
            cons(
                if pairp(dsts) {
                    xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(v, acc))
                } else {
                    acc
                },
                mc
            )
        }
    }
}

/// Take exactly n operands, padding with (imm-i 0).
pub fn xa_be_wasm_take_pad(xs: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        reverse(acc)
    } else if xs.is_none() {
        xa_be_wasm_take_pad(None, al_wrap((n - 1)), cons(vec![sym("imm-i"), 0], acc))
    } else {
        xa_be_wasm_take_pad(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))
    }
}

/// Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub).
pub fn xa_be_wasm_scrub(live: Val, fx: Val, acc: Val) -> Val {
    xa_be_wasm_scrub_loop(0, fx.get("N"), xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, None), HashMap::new()), fx, acc)
}

/// Map live names to their slot indices.
pub fn xa_be_wasm_slot_ids(names: Val, fx: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_be_wasm_slot_ids(tail(names), fx, cons(fx.get("slots").get(head(names)), acc))
    }
}

/// Scrub loop over slot indices.
pub fn xa_be_wasm_scrub_loop(k: Val, n: Val, keep: Val, fx: Val, acc: Val) -> Val {
    if (k >= n) {
        acc
    } else {
        xa_be_wasm_scrub_loop(al_wrap((k + 1)), n, keep, fx, if (!keep.get(k).is_none()) {
            acc
        } else {
            {
                let __th_1 = acc;
                let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
                let __th_3 = xa_obj_wasm_i64_const(7, __th_2);
                xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_3)
            }
        })
    }
}

/// Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
pub fn xa_be_wasm_emit_arena_exit(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let xs = xa_be_wasm_across(bi, ii, fx);
    let a0 = xa_be_wasm_spill(xs, fx, acc);
    if (xa_list_len(dsts) <= 1) {
        let r = if pairp(args) {
            xa_be_wasm_op(head(args), 126, None, fx, mc, a0)
        } else {
            cons(xa_obj_wasm_i64_const(7, a0), mc)
        };
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_obj_wasm_local_set(fx.get("ta"), __th_1);
            let __th_3 = xa_be_wasm_scrub(xs, fx, __th_2);
            let __th_4 = xa_obj_wasm_local_get(fx.get("ta"), __th_3);
            xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_exit", mc)), __th_4)
        };
        let a2 = if pairp(dsts) {
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
        } else {
            xa_obj_wasm_drop(a1)
        };
        cons(xa_be_wasm_reload(xs, fx, a2), tail(r))
    } else {
        let r = xa_be_wasm_stage(args, 0, fx, mc, a0);
        let keep = xa_be_wasm_scrub_keep_stage(xs, xa_list_len(args), fx);
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_be_wasm_scrub_loop(0, fx.get("N"), keep, fx, __th_1);
            xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_exit_mv", mc)), __th_2)
        };
        let a2 = xa_be_wasm_clear_stage(xa_list_len(args), fx, xa_be_wasm_unstage(dsts, 0, fx, a1));
        cons(xa_be_wasm_reload(xs, fx, a2), tail(r))
    }
}

/// Keep-set for multi-value arena exit: live slots plus the staged result slots.
pub fn xa_be_wasm_scrub_keep_stage(live: Val, n: Val, fx: Val) -> Val {
    xa_be_wasm_keep_range(fx.get("K"), n, xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, None), HashMap::new()))
}

/// Add slot indices base..base+n-1 to a keep set.
pub fn xa_be_wasm_keep_range(base: Val, n: Val, m: Val) -> Val {
    if (n <= 0) {
        m
    } else {
        xa_be_wasm_keep_range(al_wrap((base + 1)), al_wrap((n - 1)), map_put(m, base, true))
    }
}

/// Move staged stage-slot values back into destinations.
pub fn xa_be_wasm_unstage(dsts: Val, j: Val, fx: Val, acc: Val) -> Val {
    if dsts.is_none() {
        acc
    } else {
        xa_be_wasm_unstage(tail(dsts), al_wrap((j + 1)), fx, xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, {
            let __th_1 = acc;
            let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
            xa_obj_wasm_mem(41, 3, al_wrap((8 * al_wrap((fx.get("K") + j)))), __th_2)
        }))
    }
}

/// Lower conversion/bit ops with a single operand.
pub fn xa_be_wasm_emit_unary(ins: Val, op: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let src = (if ty.is_none() { head(args) } else { nth(1, args) });
    let d = head(xa_air_inst_dsts(ins));
    let dn = xa_air_v_dst_name(d);
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let sty = xa_be_wasm_opty(src, fx);
    if (op == "l.zext") {
        if (sty == "b1") {
            let r = xa_be_wasm_op(src, 127, None, fx, mc, acc);
            cons(xa_be_wasm_set(dn, 126, fx, cons(173, head(r))), tail(r))
        } else {
            let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
            let zm = xa_be_wasm_zmask(sty);
            cons(
                xa_be_wasm_set(dn, 126, fx, (if zm.is_none() { head(r) } else { cons(131, xa_obj_wasm_i64_const(zm, head(r))) })),
                tail(r)
            )
        }
    } else if (op == "l.sext") {
        if (sty == "b1") {
            let r = xa_be_wasm_op(src, 127, None, fx, mc, xa_obj_wasm_i64_const(0, acc));
            cons(xa_be_wasm_set(dn, 126, fx, cons(125, cons(173, head(r)))), tail(r))
        } else {
            let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
            cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, head(r)))), tail(r))
        }
    } else if (op == "l.trunc") {
        if (dt == "b1") {
            let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
            cons(xa_be_wasm_set(dn, 127, fx, cons(113, xa_obj_wasm_i32_const(1, cons(167, head(r))))), tail(r))
        } else {
            let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
            cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, head(r))), tail(r))
        }
    } else if (op == "l.bitcast") {
        let svt = xa_be_wasm_vt(sty);
        let dvt = xa_be_wasm_vt(dt);
        let r = xa_be_wasm_op(src, svt, None, fx, mc, acc);
        let a1 = (if ((svt == 125) && (dvt == 126)) { cons(172, cons(188, head(r))) } else { (if ((svt == 126) && (dvt == 125)) { cons(190, cons(167, head(r))) } else { xa_be_wasm_conv(svt, dvt, head(r)) }) });
        let a2 = (if ((dvt == 126) && (dt == "i32") && (!(svt == 125))) { cons(196, a1) } else { a1 });
        cons(xa_be_wasm_set(dn, dvt, fx, a2), tail(r))
    } else if (op == "l.not") {
        if (dt == "b1") {
            let r = xa_be_wasm_op(src, 127, None, fx, mc, acc);
            cons(xa_be_wasm_set(dn, 127, fx, cons(69, head(r))), tail(r))
        } else {
            let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
            cons(
                xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(133, xa_obj_wasm_i64_const(-1, head(r))))),
                tail(r)
            )
        }
    } else if (op == "l.neg") {
        let r = xa_be_wasm_op(src, 126, None, fx, mc, xa_obj_wasm_i64_const(0, acc));
        cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(125, head(r)))), tail(r))
    } else if (op == "l.clz") {
        let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
        cons(xa_be_wasm_set(dn, 126, fx, cons(121, head(r))), tail(r))
    } else if (op == "l.ctz") {
        let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
        cons(xa_be_wasm_set(dn, 126, fx, cons(122, head(r))), tail(r))
    } else if (op == "l.popcnt") {
        let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
        let zm = xa_be_wasm_zmask(dt);
        let a1 = (if zm.is_none() { head(r) } else { cons(131, xa_obj_wasm_i64_const(zm, head(r))) });
        cons(xa_be_wasm_set(dn, 126, fx, cons(123, a1)), tail(r))
    } else if (op == "l.bswap") {
        let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
        let a1 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_bswap64", mc)), head(r));
        let a2 = (if (dt == "i8") { cons(194, head(r)) } else { (if (dt == "i16") { cons(195, cons(135, xa_obj_wasm_i64_const(48, a1))) } else { (if (dt == "i32") { cons(196, cons(135, xa_obj_wasm_i64_const(32, a1))) } else { a1 }) }) });
        cons(xa_be_wasm_set(dn, 126, fx, a2), tail(r))
    } else if (op == "l.fsqrt") {
        let f32p = (dt == "f32");
        let r = xa_be_wasm_op(src, (if al_truthy(f32p) { 125 } else { 124 }), None, fx, mc, acc);
        cons(
            xa_be_wasm_set(dn, (if al_truthy(f32p) { 125 } else { 124 }), fx, cons((if al_truthy(f32p) { 145 } else { 159 }), head(r))),
            tail(r)
        )
    } else if (op == "l.cvt.i64.f64") {
        let tf = fx.get("tf");
        let r = xa_be_wasm_op(src, 124, None, fx, mc, acc);
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_obj_wasm_local_tee(tf, __th_1);
            let __th_3 = xa_obj_wasm_local_get(tf, __th_2);
            let __th_4 = xa_obj_wasm_op(97, __th_3);
            let __th_5 = xa_obj_wasm_local_get(tf, __th_4);
            let __th_6 = xa_obj_wasm_f64_const_bits(-4332462841530417152, __th_5);
            let __th_7 = xa_obj_wasm_op(102, __th_6);
            let __th_8 = xa_obj_wasm_op(113, __th_7);
            let __th_9 = xa_obj_wasm_local_get(tf, __th_8);
            let __th_10 = xa_obj_wasm_f64_const_bits(4890909195324358656, __th_9);
            let __th_11 = xa_obj_wasm_op(99, __th_10);
            let __th_12 = xa_obj_wasm_op(113, __th_11);
            let __th_13 = xa_obj_wasm_if(126, __th_12);
            let __th_14 = xa_obj_wasm_local_get(tf, __th_13);
            let __th_15 = xa_obj_wasm_op(176, __th_14);
            let __th_16 = xa_obj_wasm_else(__th_15);
            let __th_17 = xa_obj_wasm_i64_const(-9223372036854775808, __th_16);
            xa_obj_wasm_end(__th_17)
        };
        cons(xa_be_wasm_set(dn, 126, fx, a1), tail(r))
    } else if (op == "l.cvt.f64.i64") {
        let f32p = (dt == "f32");
        let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
        cons(
            xa_be_wasm_set(dn, (if al_truthy(f32p) { 125 } else { 124 }), fx, cons((if al_truthy(f32p) { 180 } else { 185 }), head(r))),
            tail(r)
        )
    } else if (op == "l.cvt.f32.f64") {
        let r = xa_be_wasm_op(src, 124, None, fx, mc, acc);
        cons(xa_be_wasm_set(dn, 125, fx, cons(182, head(r))), tail(r))
    } else if (op == "l.cvt.f64.f32") {
        let r = xa_be_wasm_op(src, 125, None, fx, mc, acc);
        cons(xa_be_wasm_set(dn, 124, fx, cons(187, head(r))), tail(r))
    } else {
        panic!("{}", concat("unsupported on wasm32: ", op));
    }
}

/// Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
pub fn xa_be_wasm_emit_rotr32(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let r0 = xa_be_wasm_op(nth(0, args), 127, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r0), head(r0));
    let a2 = cons(
        (if (xa_be_wasm_tyname(xa_air_v_dst_type(d)) == "i32") { 172 } else { 173 }),
        cons(120, head(r1))
    );
    cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, a2), tail(r1))
}

/// Lower l.select c a b with numeric wasm `select`.
pub fn xa_be_wasm_emit_select(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let dn = xa_air_v_dst_name(d);
    let vt = xa_be_wasm_lvt(dn, fx);
    let r0 = xa_be_wasm_op(nth(1, args), vt, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(nth(2, args), vt, None, fx, tail(r0), head(r0));
    let r2 = xa_be_wasm_op(nth(0, args), 127, None, fx, tail(r1), head(r1));
    cons(xa_be_wasm_set(dn, vt, fx, xa_obj_wasm_select(head(r2))), tail(r2))
}

/// Lower l.fma a b c through the software fused multiply-add helper (f32 via exact f64 product).
pub fn xa_be_wasm_emit_fma(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let f32p = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) == "f32");
    let vt = (if al_truthy(f32p) { 125 } else { 124 });
    let r0 = xa_be_wasm_op(nth(0, args), vt, None, fx, mc, acc);
    let a0 = (if al_truthy(f32p) { cons(187, head(r0)) } else { head(r0) });
    let r1 = xa_be_wasm_op(nth(1, args), vt, None, fx, tail(r0), a0);
    let a1 = (if al_truthy(f32p) { cons(187, head(r1)) } else { head(r1) });
    let r2 = xa_be_wasm_op(nth(2, args), vt, None, fx, tail(r1), a1);
    let a2 = (if al_truthy(f32p) { cons(187, head(r2)) } else { head(r2) });
    let a3 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_fma", mc)), a2);
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, (if al_truthy(f32p) { cons(182, a3) } else { a3 })),
        tail(r2)
    )
}

/// Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
pub fn xa_be_wasm_emit_sym_addr(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let lbl = xa_air_v_op_arg1(head(xa_air_inst_args(ins))).to_string();
    let dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let fnm = xa_be_wasm_code_lbl_name(lbl, mc);
    if fnm.is_none() {
        cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_addr64(lbl, 0, acc)), mc)
    } else {
        let sr = xa_be_wasm_thunk_slot(fnm, mc);
        cons(xa_be_wasm_set(dn, 126, fx, xa_obj_wasm_i64_const(head(sr), acc)), tail(sr))
    }
}

/// Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
pub fn xa_be_wasm_emit_nullary_call(ins: Val, nm: Val, pre: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let a1 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info(nm, mc)), xa_be_wasm_acc_append(pre, acc));
    let dsts = xa_air_inst_dsts(ins);
    cons(
        if pairp(dsts) {
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
        } else {
            xa_obj_wasm_drop(a1)
        },
        mc
    )
}

/// Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
pub fn xa_be_wasm_lower_inst(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
    if (op == "h.const") {
        let r = xa_be_wasm_op(head(args), xa_be_wasm_lvt(d0, fx), true, fx, mc, acc);
        cons(xa_be_wasm_set(d0, xa_be_wasm_lvt(d0, fx), fx, head(r)), tail(r))
    } else if (op == "l.add") {
        xa_be_wasm_alu(ins, 124, 106, fx, mc, acc)
    } else if (op == "l.sub") {
        xa_be_wasm_alu(ins, 125, 107, fx, mc, acc)
    } else if (op == "l.mul") {
        xa_be_wasm_alu(ins, 126, 108, fx, mc, acc)
    } else if (op == "l.and") {
        xa_be_wasm_alu(ins, 131, 113, fx, mc, acc)
    } else if (op == "l.or") {
        xa_be_wasm_alu(ins, 132, 114, fx, mc, acc)
    } else if (op == "l.xor") {
        xa_be_wasm_alu(ins, 133, 115, fx, mc, acc)
    } else if (op == "l.ptr.add") {
        xa_be_wasm_alu(ins, 124, 106, fx, mc, acc)
    } else if (op == "l.eq") {
        xa_be_wasm_cmp(ins, 81, 70, fx, mc, acc)
    } else if (op == "l.ne") {
        xa_be_wasm_cmp(ins, 82, 71, fx, mc, acc)
    } else if (op == "l.lt") {
        xa_be_wasm_cmp(ins, 83, 72, fx, mc, acc)
    } else if (op == "l.le") {
        xa_be_wasm_cmp(ins, 87, 76, fx, mc, acc)
    } else if (op == "l.gt") {
        xa_be_wasm_cmp(ins, 85, 74, fx, mc, acc)
    } else if (op == "l.ge") {
        xa_be_wasm_cmp(ins, 89, 78, fx, mc, acc)
    } else if (op == "l.ult") {
        xa_be_wasm_cmp(ins, 84, 73, fx, mc, acc)
    } else if (op == "l.ule") {
        xa_be_wasm_cmp(ins, 88, 77, fx, mc, acc)
    } else if (op == "l.ugt") {
        xa_be_wasm_cmp(ins, 86, 75, fx, mc, acc)
    } else if (op == "l.uge") {
        xa_be_wasm_cmp(ins, 90, 79, fx, mc, acc)
    } else if (op == "l.shl") {
        xa_be_wasm_shift(ins, "shl", fx, mc, acc)
    } else if (op == "l.shr") {
        xa_be_wasm_shift(ins, "shr", fx, mc, acc)
    } else if (op == "l.sar") {
        xa_be_wasm_shift(ins, "sar", fx, mc, acc)
    } else if (op == "l.add.ovf") {
        xa_be_wasm_ovf(ins, "add", fx, mc, acc)
    } else if (op == "l.sub.ovf") {
        xa_be_wasm_ovf(ins, "sub", fx, mc, acc)
    } else if (op == "l.mul.ovf") {
        xa_be_wasm_ovf(ins, "mul", fx, mc, acc)
    } else if (op == "l.add.c") {
        xa_be_wasm_ovf(ins, "addc", fx, mc, acc)
    } else if (op == "l.sub.c") {
        xa_be_wasm_ovf(ins, "subc", fx, mc, acc)
    } else if (op == "l.sdiv") {
        xa_be_wasm_divrem(ins, "sdiv", fx, mc, acc)
    } else if (op == "l.udiv") {
        xa_be_wasm_divrem(ins, "udiv", fx, mc, acc)
    } else if (op == "l.srem") {
        xa_be_wasm_divrem(ins, "srem", fx, mc, acc)
    } else if (op == "l.urem") {
        xa_be_wasm_divrem(ins, "urem", fx, mc, acc)
    } else if ((op == "l.mulh") || (op == "l.umulh")) {
        let r = xa_be_wasm_op2(args, 126, fx, mc, acc);
        cons(
            xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_call(
                nth(0, xa_be_wasm_fn_info((if (op == "l.mulh") { "rt_wasm_mulh" } else { "rt_wasm_umulh" }), mc)),
                head(r)
            )),
            tail(r)
        )
    } else if (op == "l.select") {
        xa_be_wasm_emit_select(ins, fx, mc, acc)
    } else if ((op == "l.val.bits") ||
        (op == "l.ptr.to.i64") ||
        (op == "l.i64.to.ptr") ||
        (op == "l.val.from.i64") ||
        (op == "h.refine")) {
        xa_be_wasm_move(ins, fx, mc, acc)
    } else if (op == "l.fix.word") {
        if (!(xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0")).is_none()) {
            xa_be_wasm_move(ins, fx, mc, acc)
        } else {
            let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
            cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
        }
    } else if (op == "l.tag") {
        let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
        cons(
            xa_be_wasm_set(d0, 126, fx, cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(nth(1, args)), head(r)))),
            tail(r)
        )
    } else if (op == "l.addr") {
        let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
        cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
    } else if ((op == "l.load") ||
        (op == "l.load.imm") ||
        (op == "l.load.vol") ||
        (op == "l.load.acq") ||
        (op == "l.load.sc")) {
        xa_be_wasm_emit_load(ins, fx, mc, acc)
    } else if ((op == "l.store") || (op == "l.store.rel") || (op == "l.store.sc")) {
        xa_be_wasm_emit_store(ins, fx, mc, acc)
    } else if (op == "l.loadx") {
        xa_be_wasm_emit_loadx(ins, fx, mc, acc)
    } else if (op == "l.storex") {
        xa_be_wasm_emit_storex(ins, fx, mc, acc)
    } else if (op == "l.store.wb") {
        xa_be_wasm_emit_store_wb(ins, fx, mc, acc)
    } else if (op == "l.alloc") {
        xa_be_wasm_emit_alloc(ins, bi, ii, fx, mc, acc)
    } else if (op == "l.alloc.fill") {
        xa_be_wasm_emit_alloc_fill(ins, bi, ii, fx, mc, acc)
    } else if (op == "l.alloca") {
        let off = fx.get("alloca").get(d0);
        cons(
            xa_be_wasm_set(d0, 126, fx, {
                let __th_1 = acc;
                let __th_2 = xa_obj_wasm_local_get(fx.get("tlow"), __th_1);
                let __th_3 = xa_obj_wasm_op(173, __th_2);
                let __th_4 = xa_obj_wasm_i64_const(off, __th_3);
                xa_obj_wasm_op(124, __th_4)
            }),
            mc
        )
    } else if (op == "l.hp.get") {
        cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hp(), acc)), mc)
    } else if (op == "l.hl.get") {
        cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hl(), acc)), mc)
    } else if (op == "l.fp.get") {
        cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_fp(), acc)), mc)
    } else if (op == "l.clo.self") {
        cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_clo(), acc)), mc)
    } else if (op == "l.hp.set") {
        let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
        cons(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), head(r)), tail(r))
    } else if (op == "l.hl.set") {
        let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
        cons(xa_obj_wasm_global_set(xa_be_wasm_g_hl(), head(r)), tail(r))
    } else if (op == "l.sym.addr") {
        xa_be_wasm_emit_sym_addr(ins, fx, mc, acc)
    } else if (op == "l.tc.load") {
        xa_be_wasm_emit_tc_load(ins, fx, mc, acc)
    } else if (op == "l.tc.store") {
        xa_be_wasm_emit_tc_store(ins, fx, mc, acc)
    } else if (op == "l.memcpy") {
        xa_be_wasm_emit_mem_bulk(ins, true, fx, mc, acc)
    } else if (op == "l.memset") {
        xa_be_wasm_emit_mem_bulk(ins, None, fx, mc, acc)
    } else if (op == "l.cas") {
        xa_be_wasm_emit_atomic(ins, "cas", fx, mc, acc)
    } else if (op == "l.xadd") {
        xa_be_wasm_emit_atomic(ins, "xadd", fx, mc, acc)
    } else if (op == "l.xchg") {
        xa_be_wasm_emit_atomic(ins, "xchg", fx, mc, acc)
    } else if (op == "l.fadd") {
        xa_be_wasm_fbin(ins, 160, 146, fx, mc, acc)
    } else if (op == "l.fsub") {
        xa_be_wasm_fbin(ins, 161, 147, fx, mc, acc)
    } else if (op == "l.fmul") {
        xa_be_wasm_fbin(ins, 162, 148, fx, mc, acc)
    } else if (op == "l.fdiv") {
        xa_be_wasm_fbin(ins, 163, 149, fx, mc, acc)
    } else if (op == "l.fma") {
        xa_be_wasm_emit_fma(ins, fx, mc, acc)
    } else if (op == "l.fcmp") {
        xa_be_wasm_fcmp(ins, fx, mc, acc)
    } else if ((op == "l.zext") ||
        (op == "l.sext") ||
        (op == "l.trunc") ||
        (op == "l.bitcast") ||
        (op == "l.not") ||
        (op == "l.neg") ||
        (op == "l.clz") ||
        (op == "l.ctz") ||
        (op == "l.popcnt") ||
        (op == "l.bswap") ||
        (op == "l.fsqrt") ||
        (op == "l.cvt.i64.f64") ||
        (op == "l.cvt.f64.i64") ||
        (op == "l.cvt.f32.f64") ||
        (op == "l.cvt.f64.f32")) {
        xa_be_wasm_emit_unary(ins, op, fx, mc, acc)
    } else if (op == "l.rotr32") {
        xa_be_wasm_emit_rotr32(ins, fx, mc, acc)
    } else if (op == "l.cycles") {
        xa_be_wasm_emit_nullary_call(ins, "rt_wasm_clock_ns", xa_obj_wasm_i64_const(1, None), fx, mc, acc)
    } else if (op == "l.cpu.has") {
        cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_i64_const(0, acc)), mc)
    } else if ((op == "l.fence") ||
        (op == "l.spin-hint") ||
        (op == "l.icache.flush") ||
        (op == "v.zeroupper")) {
        cons(acc, mc)
    } else if (op == "l.sys") {
        xa_be_wasm_emit_sys(ins, bi, ii, fx, mc, acc)
    } else if ((op == "call") || (op == "call.u") || (op == "call.rt")) {
        xa_be_wasm_emit_call(ins, bi, ii, fx, mc, acc)
    } else if ((op == "call.clo") || (op == "h.mv.call")) {
        xa_be_wasm_emit_call_clo(ins, bi, ii, fx, mc, acc)
    } else if ((op == "call.ext") || (op == "call.ext.raw")) {
        xa_be_wasm_emit_call_ext(ins, bi, ii, fx, mc, acc)
    } else if (op == "h.clo.new") {
        xa_be_wasm_emit_clo_new(ins, bi, ii, fx, mc, acc)
    } else if (op == "h.arena.enter") {
        let xs = xa_be_wasm_across(bi, ii, fx);
        cons(
            {
                let __th_1 = acc;
                let __th_2 = xa_be_wasm_spill(xs, fx, __th_1);
                let __th_3 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_enter", mc)), __th_2);
                xa_be_wasm_reload(xs, fx, __th_3)
            },
            mc
        )
    } else if (op == "h.arena.exit") {
        xa_be_wasm_emit_arena_exit(ins, bi, ii, fx, mc, acc)
    } else if (op == "v.load") {
        let r = xa_be_wasm_addr(nth(1, args), nth(2, args), 16, fx, mc, acc);
        cons(xa_be_wasm_set(d0, 123, fx, xa_be_wasm_load_ty("vec", head(r))), tail(r))
    } else if (op == "v.store") {
        let r0 = xa_be_wasm_addr(nth(1, args), nth(2, args), 16, fx, mc, acc);
        let r1 = xa_be_wasm_op(nth(3, args), 123, None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty("vec", head(r1)), tail(r1))
    } else {
        panic!("{}", concat("unsupported on wasm32: AIR-L op ", op));
    }
}

/// Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32).
pub fn xa_be_wasm_ffi_vt(ty: Val) -> Val {
    let s = ty.to_string();
    if ((s == "i64") || (s == "u64") || (s == "int")) {
        126
    } else if (s == "f64") {
        124
    } else if (s == "f32") {
        125
    } else {
        127
    }
}

/// Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
/// inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
/// on its own shadow frame and arena state even if the host caught a trap of a nested export.
pub fn xa_be_wasm_emit_call_ext(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let sym_2 = xa_air_v_op_arg1(head(args)).to_string();
    let imp = mc.get("imports").get(sym_2);
    if imp.is_none() {
        panic!("{}", concat("unsupported on wasm32: call.ext ", sym_2, " (only declared extern-c host imports are callable)"));
    } else {
        let cargs = tail(tail(args));
        let pvts = nth(1, imp);
        let xs = xa_be_wasm_across(bi, ii, fx);
        let a0 = xa_be_wasm_spill(xs, fx, acc);
        let r = xa_be_wasm_ext_args(cargs, pvts, fx, mc, a0);
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_be_wasm_host_enter(fx, mc, __th_1);
            let __th_3 = xa_obj_wasm_call(nth(0, imp), __th_2);
            xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_return", mc), __th_3)
        };
        let rvt = nth(2, imp);
        let dsts = xa_air_inst_dsts(ins);
        let a2 = (if dsts.is_none() { (if rvt.is_none() { a1 } else { xa_obj_wasm_drop(a1) }) } else { (if rvt.is_none() { xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(0, a1)) } else { (if (rvt == 127) { xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, cons((if al_truthy(nth(3, imp)) { 172 } else { 173 }), a1)) } else { xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), rvt, fx, a1) }) }) });
        cons(xa_be_wasm_reload(xs, fx, a2), tail(r))
    }
}

/// Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
pub fn xa_be_wasm_ext_args(ops: Val, vts: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (ops.is_none() || vts.is_none()) {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_op(head(ops), (if (head(vts) == 127) { 126 } else { head(vts) }), None, fx, mc, acc);
        xa_be_wasm_ext_args(tail(ops), tail(vts), fx, tail(r), (if (head(vts) == 127) { cons(167, head(r)) } else { head(r) }))
    }
}

/// Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
/// $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
/// stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
/// rt_wasm_host_return pops the record once the import returns.
pub fn xa_be_wasm_host_enter(fx: Val, mc: Val, acc: Val) -> Val {
    let ta = fx.get("ta");
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), __th_1);
    let __th_3 = xa_obj_wasm_i64_const(xa_be_wasm_host_rec_size(), __th_2);
    let __th_4 = xa_obj_wasm_op(125, __th_3);
    let __th_5 = xa_obj_wasm_local_tee(ta, __th_4);
    let __th_6 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_soft(), __th_5);
    let __th_7 = xa_obj_wasm_op(83, __th_6);
    let __th_8 = xa_obj_wasm_if(64, __th_7);
    let __th_9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_sb_stack_err", mc), __th_8);
    let __th_10 = xa_obj_wasm_unreachable(__th_9);
    let __th_11 = xa_obj_wasm_end(__th_10);
    let __th_12 = xa_obj_wasm_local_get(ta, __th_11);
    let __th_13 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_12);
    let __th_14 = xa_obj_wasm_local_get(ta, __th_13);
    let __th_15 = xa_obj_wasm_op(167, __th_14);
    let __th_16 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_15);
    let __th_17 = xa_obj_wasm_mem(55, 3, 0, __th_16);
    let __th_18 = xa_obj_wasm_local_get(ta, __th_17);
    let __th_19 = xa_obj_wasm_op(167, __th_18);
    let __th_20 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), __th_19);
    let __th_21 = xa_obj_wasm_mem(55, 3, 8, __th_20);
    let __th_22 = xa_obj_wasm_local_get(ta, __th_21);
    let __th_23 = xa_obj_wasm_op(167, __th_22);
    let __th_24 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), __th_23);
    let __th_25 = xa_obj_wasm_mem(41, 3, 0, __th_24);
    let __th_26 = xa_obj_wasm_mem(55, 3, 16, __th_25);
    let __th_27 = xa_obj_wasm_local_get(ta, __th_26);
    let __th_28 = xa_obj_wasm_op(167, __th_27);
    let __th_29 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), __th_28);
    let __th_30 = xa_obj_wasm_mem(41, 3, 0, __th_29);
    let __th_31 = xa_obj_wasm_mem(55, 3, 24, __th_30);
    let __th_32 = xa_obj_wasm_local_get(ta, __th_31);
    let __th_33 = xa_obj_wasm_op(167, __th_32);
    let __th_34 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), __th_33);
    let __th_35 = xa_obj_wasm_mem(41, 3, 0, __th_34);
    let __th_36 = xa_obj_wasm_mem(55, 3, 32, __th_35);
    let __th_37 = xa_obj_wasm_local_get(ta, __th_36);
    let __th_38 = xa_obj_wasm_op(167, __th_37);
    let __th_39 = xa_obj_wasm_global_get(xa_be_wasm_g_act(), __th_38);
    let __th_40 = xa_obj_wasm_op(173, __th_39);
    let __th_41 = xa_obj_wasm_mem(55, 3, 40, __th_40);
    let __th_42 = xa_obj_wasm_local_get(ta, __th_41);
    let __th_43 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_42);
    let __th_44 = xa_obj_wasm_i32_const(0, __th_43);
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_44)
}

/// Emit the frame epilogue (restore $fp and $ssp) when the function owns a shadow frame.
pub fn xa_be_wasm_epi(fx: Val, acc: Val) -> Val {
    if (!al_truthy(fx.get("framed"))) {
        acc
    } else {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_local_get(fx.get("tprev"), __th_1);
        let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_2);
        let __th_4 = xa_obj_wasm_local_get(fx.get("tsb"), __th_3);
        let __th_5 = xa_obj_wasm_op(173, __th_4);
        let __th_6 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((fx.get("N") + 2)))), __th_5);
        let __th_7 = xa_obj_wasm_op(124, __th_6);
        xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_7)
    }
}

/// Emit the frame prologue: check the shadow stack, allocate [raw area | N GC slots | N | prev-fp], zero slots, link
/// $fp. Ordinary functions must stay above the 64 KiB red zone (rt_sb_stack_err raises the recoverable Stack overflow
/// error); noguard runtime routines, the whole fatal-error path among them, may use the red zone down to the shadow
/// floor, where rt_wasm_stack_trap reports the overflow without a frame, so reporting it never recurses. The signed
/// compare keeps a frame larger than $ssp from wrapping past the check.
pub fn xa_be_wasm_pro(fx: Val, mc: Val, acc: Val) -> Val {
    if (!al_truthy(fx.get("framed"))) {
        acc
    } else {
        let n = fx.get("N");
        let rb = fx.get("R");
        let ta = fx.get("ta");
        let tot = al_wrap((al_wrap((8 * al_wrap((n + 2)))) + rb));
        let ng = fx.get("noguard");
        let lim = (if al_truthy(ng) { xa_be_wasm_shadow_lo() } else { xa_be_wasm_shadow_soft() });
        let err = xa_be_wasm_fidx((if al_truthy(ng) { "rt_wasm_stack_trap" } else { "rt_sb_stack_err" }), mc);
        let a0 = {
            let __th_1 = acc;
            let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), __th_1);
            let __th_3 = xa_obj_wasm_i64_const(tot, __th_2);
            let __th_4 = xa_obj_wasm_op(125, __th_3);
            let __th_5 = xa_obj_wasm_local_tee(ta, __th_4);
            let __th_6 = xa_obj_wasm_i64_const(lim, __th_5);
            let __th_7 = xa_obj_wasm_op(83, __th_6);
            let __th_8 = xa_obj_wasm_if(64, __th_7);
            let __th_9 = xa_obj_wasm_call(err, __th_8);
            let __th_10 = xa_obj_wasm_unreachable(__th_9);
            let __th_11 = xa_obj_wasm_end(__th_10);
            let __th_12 = xa_obj_wasm_local_get(ta, __th_11);
            let __th_13 = xa_obj_wasm_op(167, __th_12);
            let __th_14 = xa_obj_wasm_local_set(fx.get("tlow"), __th_13);
            let __th_15 = xa_obj_wasm_local_get(ta, __th_14);
            let __th_16 = xa_obj_wasm_i64_const(rb, __th_15);
            let __th_17 = xa_obj_wasm_op(124, __th_16);
            let __th_18 = xa_obj_wasm_op(167, __th_17);
            let __th_19 = xa_obj_wasm_local_set(fx.get("tsb"), __th_18);
            let __th_20 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), __th_19);
            let __th_21 = xa_obj_wasm_local_set(fx.get("tprev"), __th_20);
            let __th_22 = xa_obj_wasm_local_get(fx.get("tsb"), __th_21);
            let __th_23 = xa_obj_wasm_local_get(fx.get("tprev"), __th_22);
            let __th_24 = xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((n + 1)))), __th_23);
            let __th_25 = xa_obj_wasm_local_get(fx.get("tsb"), __th_24);
            let __th_26 = xa_obj_wasm_i64_const(n, __th_25);
            xa_obj_wasm_mem(55, 3, al_wrap((8 * n)), __th_26)
        };
        let a1 = if (n > 0) {
            {
                let __th_1 = a0;
                let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
                let __th_3 = xa_obj_wasm_i32_const(0, __th_2);
                let __th_4 = xa_obj_wasm_i32_const(al_wrap((8 * n)), __th_3);
                xa_obj_wasm_memory_fill(__th_4)
            }
        } else {
            a0
        };
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
        let __th_3 = xa_obj_wasm_op(173, __th_2);
        let __th_4 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((n + 1)))), __th_3);
        let __th_5 = xa_obj_wasm_op(124, __th_4);
        let __th_6 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_5);
        let __th_7 = xa_obj_wasm_local_get(ta, __th_6);
        xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_7)
    }
}

/// Assign block-parameter locals from jump arguments (stack-based parallel copy) and branch to the target.
pub fn xa_be_wasm_edge(bref: Val, bi: Val, d: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let name = xa_air_v_op_arg1(bref);
    let eargs = xa_air_v_op_arg2(bref);
    let j = fx.get("bidx").get(name);
    let params = fx.get("bparams").get(j);
    let r = xa_be_wasm_edge_push(eargs, params, fx, mc, acc);
    let a1 = xa_be_wasm_edge_pop(reverse(params), fx, head(r));
    let nb = fx.get("nb");
    cons(
        (if ((j == al_wrap((bi + 1))) && (d == 0)) { a1 } else { (if (j > bi) { xa_obj_wasm_br(al_wrap((al_wrap((al_wrap((j - bi)) - 1)) + d)), a1) } else { {
            let __th_1 = a1;
            let __th_2 = xa_obj_wasm_i32_const(j, __th_1);
            let __th_3 = xa_obj_wasm_local_set(fx.get("tpc"), __th_2);
            xa_obj_wasm_br(al_wrap((al_wrap((al_wrap((nb - 1)) - bi)) + d)), __th_3)
        } }) }),
        tail(r)
    )
}

/// Push edge arguments converted to the target parameters' valtypes.
pub fn xa_be_wasm_edge_push(eargs: Val, params: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (eargs.is_none() && params.is_none()) {
        cons(acc, mc)
    } else if (eargs.is_none() || params.is_none()) {
        panic!("{}", concat("xa-be-wasm: block argument count mismatch in ", fx.get("name").to_string()));
    } else {
        let r = xa_be_wasm_op(head(eargs), xa_be_wasm_lvt(head(params), fx), None, fx, mc, acc);
        xa_be_wasm_edge_push(tail(eargs), tail(params), fx, tail(r), head(r))
    }
}

/// Pop edge values into the target parameter locals (reverse order).
pub fn xa_be_wasm_edge_pop(rparams: Val, fx: Val, acc: Val) -> Val {
    if rparams.is_none() {
        acc
    } else {
        xa_be_wasm_edge_pop(tail(rparams), fx, xa_obj_wasm_local_set(xa_be_wasm_loc(head(rparams), fx), acc))
    }
}

/// Is a block ref a no-argument fallthrough to the next block?
pub fn xa_be_wasm_fall_p(bref: Val, bi: Val, fx: Val) -> Val {
    (
        xa_air_v_op_arg2(bref).is_none() &&
        (fx.get("bidx").get(xa_air_v_op_arg1(bref)) == al_wrap((bi + 1)))
    )
}

/// Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
pub fn xa_be_wasm_emit_ret(vals: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let res = fx.get("res");
    let r0 = (if res.is_none() { cons(acc, mc) } else { (if vals.is_none() { cons(xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)), mc) } else { xa_be_wasm_op(head(vals), head(res), None, fx, mc, acc) }) });
    let r1 = xa_be_wasm_ret_extra((if vals.is_none() { None } else { tail(vals) }), 1, fx, tail(r0), head(r0));
    let cnt = (if vals.is_none() { 1 } else { xa_list_len(vals) });
    cons(
        {
            let __th_1 = head(r1);
            let __th_2 = xa_obj_wasm_i32_const(cnt, __th_1);
            let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2);
            let __th_4 = xa_be_wasm_epi(fx, __th_3);
            xa_obj_wasm_return(__th_4)
        },
        tail(r1)
    )
}

/// Store extra results into $mv_k (as raw 64-bit words).
pub fn xa_be_wasm_ret_extra(vals: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (vals.is_none() || (k > 7)) {
        cons(acc, mc)
    } else {
        let vt = xa_be_wasm_vt(xa_be_wasm_opty(head(vals), fx));
        let r = xa_be_wasm_op(head(vals), (if (vt == 124) { 124 } else { 126 }), None, fx, mc, acc);
        let a1 = xa_obj_wasm_global_set(xa_be_wasm_g_mv(k), (if (vt == 124) { cons(189, head(r)) } else { head(r) }));
        xa_be_wasm_ret_extra(tail(vals), al_wrap((k + 1)), fx, tail(r), a1)
    }
}

/// After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
pub fn xa_be_wasm_ret_after_call(pvt: Val, fx: Val, acc: Val) -> Val {
    let res = fx.get("res");
    let a1 = (if res.is_none() { (if pvt.is_none() { acc } else { xa_obj_wasm_drop(acc) }) } else { (if pvt.is_none() { xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)) } else { xa_be_wasm_conv(pvt, head(res), acc) }) });
    let __th_1 = a1;
    let __th_2 = xa_be_wasm_epi(fx, __th_1);
    xa_obj_wasm_return(__th_2)
}

/// Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
pub fn xa_be_wasm_retguard(attrs: Val) -> Val {
    xa_be_a64_retguard_code(attrs)
}

/// Lower tailcall / tailcall.u: wasm `return_call` when result types match, else call + return.
pub fn xa_be_wasm_emit_tailcall(tm: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_term_args(tm);
    let nm = xa_air_v_callee_name(args);
    let info = xa_be_wasm_fn_info(nm, mc);
    let _ = if info.is_none() {
        panic!("{}", concat("unsupported on wasm32: tail call to unknown function ", nm.to_string()))
    } else {
        true
    };
    let rvt = xa_be_wasm_info_rvt(info);
    let res = fx.get("res");
    let same = ((res.is_none() && rvt.is_none()) || (pairp(res) && ((!rvt.is_none()) && (head(res) == rvt))));
    let tg = xa_be_wasm_retguard(xa_air_term_attrs(tm));
    if (al_truthy(same) && tg.is_none() && (!(al_truthy(xa_be_wasm_variadic_p(nm, mc))))) {
        let r = xa_be_wasm_ops(tail(args), xa_be_wasm_info_pvts(info), fx, mc, acc);
        cons(xa_obj_wasm_return_call(nth(0, info), xa_be_wasm_epi(fx, head(r))), tail(r))
    } else {
        let cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, acc);
        cons(xa_be_wasm_guard_ret(tg, nth(2, cr), fx, nth(1, cr), nth(0, cr)), nth(1, cr))
    }
}

/// Apply an optional return guard to the call result on the stack, then return it.
pub fn xa_be_wasm_guard_ret(tg: Val, pvt: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (tg.is_none() || pvt.is_none()) {
        xa_be_wasm_ret_after_call(pvt, fx, acc)
    } else {
        let a1 = if (tg == 0) {
            acc
        } else {
            {
                let __th_1 = acc;
                let __th_2 = xa_be_wasm_conv(pvt, 126, __th_1);
                let __th_3 = xa_obj_wasm_i64_const(tg, __th_2);
                xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_retguard", mc)), __th_3)
            }
        };
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_i32_const(1, __th_1);
        let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2);
        xa_be_wasm_ret_after_call((if (tg == 0) { pvt } else { 126 }), fx, __th_3)
    }
}

/// Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
pub fn xa_be_wasm_stage_tail(args: Val, j: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(acc, mc)
    } else {
        let a0 = xa_be_wasm_addr32("rt_wasm_tail_argv", (8 * j), acc);
        let r = xa_be_wasm_op(head(args), 126, None, fx, mc, a0);
        xa_be_wasm_stage_tail(tail(args), al_wrap((j + 1)), fx, tail(r), xa_obj_wasm_mem(55, 3, 0, head(r)))
    }
}

/// Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
pub fn xa_be_wasm_emit_tailcall_clo(tm: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_term_args(tm);
    let cargs = tail(args);
    let tg = xa_be_wasm_retguard(xa_air_term_attrs(tm));
    let argc = xa_list_len(cargs);
    let tail_p = (tg.is_none() && ((argc <= 1024) && (fx.get("res") == vec![126])));
    let r1 = if al_truthy(tail_p) {
        xa_be_wasm_stage_tail(cargs, 0, fx, mc, acc)
    } else {
        xa_be_wasm_stage(cargs, 0, fx, mc, acc)
    };
    let r2 = xa_be_wasm_clo_callee(head(args), argc, tail_p, fx, tail(r1), head(r1));
    if al_truthy(tail_p) {
        cons(
            xa_obj_wasm_return_call_indirect(xa_be_wasm_clo_type(), xa_be_wasm_epi(fx, head(r2))),
            tail(r2)
        )
    } else {
        cons(
            xa_be_wasm_guard_ret(tg, 126, fx, tail(r2), xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), head(r2))),
            tail(r2)
        )
    }
}

/// Map a trap kind to its runtime error routine.
pub fn xa_be_wasm_trap_fn(kind: Val) -> Val {
    xa_be_a64_trap_label(kind)
}

/// Lower a block terminator at extra structured-nesting depth d.
pub fn xa_be_wasm_lower_term(tm: Val, bi: Val, d: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let op = xa_air_term_op(tm).to_string();
    let args = xa_air_term_args(tm);
    if (op == "jump") {
        xa_be_wasm_edge(head(args), bi, d, fx, mc, acc)
    } else if (op == "br") {
        let r0 = xa_be_wasm_op(nth(0, args), 127, None, fx, mc, acc);
        let bt = nth(1, args);
        let bf = nth(2, args);
        if ((d == 0) && al_truthy(xa_be_wasm_fall_p(bf, bi, fx))) {
            let r1 = xa_be_wasm_edge(bt, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)));
            cons(xa_obj_wasm_end(head(r1)), tail(r1))
        } else if ((d == 0) && al_truthy(xa_be_wasm_fall_p(bt, bi, fx))) {
            let r1 = xa_be_wasm_edge(bf, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, cons(69, head(r0))));
            cons(xa_obj_wasm_end(head(r1)), tail(r1))
        } else {
            let r1 = xa_be_wasm_edge(bt, bi, al_wrap((d + 1)), fx, tail(r0), xa_obj_wasm_if(64, head(r0)));
            let r2 = xa_be_wasm_edge(bf, bi, al_wrap((d + 1)), fx, tail(r1), xa_obj_wasm_else(head(r1)));
            cons(xa_obj_wasm_unreachable(xa_obj_wasm_end(head(r2))), tail(r2))
        }
    } else if (op == "switch") {
        xa_be_wasm_emit_switch(args, bi, d, fx, mc, acc)
    } else if (op == "ret") {
        xa_be_wasm_emit_ret(args, fx, mc, acc)
    } else if ((op == "tailcall") || (op == "tailcall.u")) {
        xa_be_wasm_emit_tailcall(tm, fx, mc, acc)
    } else if (op == "tailcall.rt") {
        xa_be_wasm_emit_tailcall(tm, fx, mc, acc)
    } else if (op == "tailcall.clo") {
        xa_be_wasm_emit_tailcall_clo(tm, fx, mc, acc)
    } else if (op == "trap") {
        let kind = xa_air_v_op_arg1(head(args)).to_string();
        if (kind == "user") {
            let targs = tail(args);
            let r = xa_be_wasm_stage(targs, 0, fx, mc, acc);
            cons(
                {
                    let __th_1 = head(r);
                    let __th_2 = xa_obj_wasm_i64_const(xa_list_len(targs), __th_1);
                    let __th_3 = xa_be_wasm_argv32(fx, __th_2);
                    let __th_4 = xa_obj_wasm_op(173, __th_3);
                    let __th_5 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_b_error", tail(r))), __th_4);
                    xa_obj_wasm_unreachable(__th_5)
                },
                tail(r)
            )
        } else {
            let fnm = xa_be_wasm_trap_fn(kind);
            let info = xa_be_wasm_fn_info(fnm, mc);
            let _ = if info.is_none() {
                panic!("{}", concat("unsupported on wasm32: trap stub ", fnm))
            } else {
                true
            };
            let np = xa_list_len(nth(1, info));
            let r = xa_be_wasm_ops(xa_be_wasm_take_pad(tail(args), np, None), xa_be_wasm_info_pvts(info), fx, mc, acc);
            let a1 = xa_obj_wasm_call(nth(0, info), head(r));
            let a2 = (if xa_be_wasm_info_rvt(info).is_none() { a1 } else { xa_obj_wasm_drop(a1) });
            cons(xa_obj_wasm_unreachable(a2), tail(r))
        }
    } else if (op == "unreachable") {
        cons(
            xa_obj_wasm_unreachable(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_err_type", mc)), acc)),
            mc
        )
    } else {
        panic!("{}", concat("unsupported on wasm32: AIR terminator ", op));
    }
}

/// Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees).
pub fn xa_be_wasm_emit_switch(args: Val, bi: Val, d: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let scrut = head(args);
    let rev_rest = reverse(tail(args));
    let dflt = head(rev_rest);
    let arms = reverse(tail(rev_rest));
    let valp = (xa_be_wasm_opty(scrut, fx) == "val");
    xa_be_wasm_switch_arms(scrut, valp, arms, dflt, bi, d, fx, mc, acc)
}

/// Emit each switch arm test, then the default edge.
pub fn xa_be_wasm_switch_arms(scrut: Val, valp: Val, arms: Val, dflt: Val, bi: Val, d: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if arms.is_none() {
        xa_be_wasm_edge(dflt, bi, d, fx, mc, acc)
    } else {
        let arm = head(arms);
        let key = xa_air_v_op_arg1(arm);
        let bref = xa_air_v_op_arg2(arm);
        let r0 = xa_be_wasm_op(scrut, 126, None, fx, mc, acc);
        let r1 = (if stringp(key) { xa_be_wasm_sym_const(key, tail(r0), head(r0)) } else { (if al_truthy(valp) { xa_be_wasm_int_val(key, tail(r0), head(r0)) } else { cons(xa_obj_wasm_i64_const(key, head(r0)), tail(r0)) }) });
        let r2 = xa_be_wasm_edge(bref, bi, al_wrap((d + 1)), fx, tail(r1), xa_obj_wasm_if(64, cons(81, head(r1))));
        xa_be_wasm_switch_arms(scrut, valp, tail(arms), dflt, bi, d, fx, tail(r2), xa_obj_wasm_end(head(r2)))
    }
}

/// Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
pub fn xa_be_wasm_op_supported_p(op: Val) -> Val {
    (
        (op == "h.const") ||
        (
            (op == "h.refine") ||
            (
                (op == "h.clo.new") ||
                (
                    (op == "h.arena.enter") ||
                    (
                        (op == "h.arena.exit") ||
                        (
                            (op == "h.mv.call") ||
                            (
                                (op == "call") ||
                                (
                                    (op == "call.u") ||
                                    (
                                        (op == "call.rt") ||
                                        (
                                            (op == "call.clo") ||
                                            (
                                                (op == "call.ext") ||
                                                (
                                                    (op == "call.ext.raw") ||
                                                    (
                                                        (op == "v.load") ||
                                                        (
                                                            (op == "v.store") ||
                                                            (
                                                                (op == "v.zeroupper") ||
                                                                (
                                                                    (op.len() >= 2) &&
                                                                    (
                                                                        ((&op[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "l.") &&
                                                                        ((!xa_air_op_info(op).is_none()) && (!(op == "l.alloca.dyn")))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil.
pub fn xa_be_wasm_fn_unsup(fn_: Val, mc: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    xa_be_wasm_unsup_blks(blks, 0, xa_air_v_nblks(blks), mc)
}

/// Scan blocks for unsupported constructs.
pub fn xa_be_wasm_unsup_blks(blks: Val, i: Val, n: Val, mc: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(b);
        let m1 = xa_be_wasm_unsup_insts(insts, 0, xa_air_v_ninsts(insts), mc);
        if (!m1.is_none()) {
            m1
        } else {
            let m2 = xa_be_wasm_unsup_term(xa_air_blk_term(b), mc);
            if (!m2.is_none()) {
                m2
            } else {
                xa_be_wasm_unsup_blks(blks, al_wrap((i + 1)), n, mc)
            }
        }
    }
}

/// Format a user-facing reason for calling a native-only runtime routine on wasm32.
pub fn xa_be_wasm_unsup_rt_msg(nm: Val, kind: Val) -> Val {
    if (nm == "rt_b_xa_try") {
        "xa-try"
    } else {
        concat(kind, " to native-only routine ", nm.to_string())
    }
}

/// Scan instructions for unsupported constructs.
pub fn xa_be_wasm_unsup_insts(insts: Val, i: Val, n: Val, mc: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let m = (if (!al_truthy(xa_be_wasm_op_supported_p(op))) { concat("AIR-L op ", op) } else { (if (op == "call.ext.raw") { concat("native-only call.ext.raw ", xa_air_v_op_arg1(head(args)).to_string()) } else { (if (op == "call.ext") { {
            let s = xa_air_v_op_arg1(head(args)).to_string();
            let imp = mc.get("imports").get(s);
            if (imp.is_none() ||
                (!(xa_air_v_op_arg1(nth(1, args)) == 0)) ||
                (!(xa_list_len(tail(tail(args))) == xa_list_len(nth(1, imp))))) {
                concat("undeclared or mismatched host import ", s)
            } else {
                None
            }
        } } else { (if ((op == "call") || (op == "call.u") || (op == "call.rt")) { {
            let nm = xa_air_v_callee_name(args);
            if (xa_be_wasm_fn_info(nm, mc)).is_none() {
                xa_be_wasm_unsup_rt_msg(nm, "call")
            } else {
                None
            }
        } } else { (if (op == "l.sym.addr") { {
            let s = xa_air_v_op_arg1(head(args)).to_string();
            if ((xa_be_wasm_code_lbl_name(s, mc)).is_none() &&
                (!(al_truthy(xa_be_wasm_data_lbl_known_p(s, mc))))) {
                concat("address of native-only symbol ", s)
            } else {
                None
            }
        } } else { (if ((op == "h.clo.new") && tail(args).is_none()) { if (xa_be_a64_clo_lbl(xa_air_v_callee_name(args), mc.get("flm-any"))).is_none() {
            concat("closure of ", xa_air_v_callee_name(args))
        } else {
            None
        } } else { None }) }) }) }) }) });
        if (!m.is_none()) {
            m
        } else {
            xa_be_wasm_unsup_insts(insts, al_wrap((i + 1)), n, mc)
        }
    }
}

/// Scan a terminator for unsupported constructs.
pub fn xa_be_wasm_unsup_term(tm: Val, mc: Val) -> Val {
    if tm.is_none() {
        None
    } else {
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        if ((op == "jump") ||
            (op == "br") ||
            (op == "switch") ||
            (op == "ret") ||
            (op == "unreachable") ||
            (op == "tailcall.clo")) {
            None
        } else if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
            let nm = xa_air_v_callee_name(args);
            if (xa_be_wasm_fn_info(nm, mc)).is_none() {
                xa_be_wasm_unsup_rt_msg(nm, "tail call")
            } else {
                None
            }
        } else if (op == "trap") {
            let kind = xa_air_v_op_arg1(head(args)).to_string();
            if ((kind == "user") || (!(xa_be_wasm_fn_info(xa_be_wasm_trap_fn(kind), mc)).is_none())) {
                None
            } else {
                concat("trap stub ", xa_be_wasm_trap_fn(kind))
            }
        } else {
            concat("AIR terminator ", op)
        }
    }
}

/// Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)?
pub fn xa_be_wasm_data_lbl_known_p(s: Val, mc: Val) -> Val {
    (!mc.get("data-lbls").get(s).is_none())
}

/// Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev).
pub fn xa_be_wasm_assign_locals(blks: Val, i: Val, n: Val, loc: Val, lvt: Val, next: Val, lts: Val) -> Val {
    if (i >= n) {
        vec![loc, lvt, next, lts]
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let r1 = if (i == 0) {
            vec![loc, lvt, next, lts]
        } else {
            xa_be_wasm_assign_params(xa_air_blk_params(b), loc, lvt, next, lts)
        };
        let insts = xa_air_blk_insts(b);
        let r2 = xa_be_wasm_assign_dsts(insts, 0, xa_air_v_ninsts(insts), nth(0, r1), nth(1, r1), nth(2, r1), nth(3, r1));
        xa_be_wasm_assign_locals(blks, al_wrap((i + 1)), n, nth(0, r2), nth(1, r2), nth(2, r2), nth(3, r2))
    }
}

/// Assign locals to block parameters.
pub fn xa_be_wasm_assign_params(ps: Val, loc: Val, lvt: Val, next: Val, lts: Val) -> Val {
    if ps.is_none() {
        vec![loc, lvt, next, lts]
    } else {
        let nm = xa_air_v_param_name(head(ps));
        let vt = xa_be_wasm_vt(xa_air_v_param_type(head(ps)));
        if (!loc.get(nm).is_none()) {
            xa_be_wasm_assign_params(tail(ps), loc, lvt, next, lts)
        } else {
            xa_be_wasm_assign_params(tail(ps), map_put(loc, nm, next), map_put(lvt, nm, vt), al_wrap((next + 1)), cons(vt, lts))
        }
    }
}

/// Assign locals to instruction destinations of a block.
pub fn xa_be_wasm_assign_dsts(insts: Val, i: Val, n: Val, loc: Val, lvt: Val, next: Val, lts: Val) -> Val {
    if (i >= n) {
        vec![loc, lvt, next, lts]
    } else {
        let r = xa_be_wasm_assign_dlist(xa_air_inst_dsts(xa_air_v_inst_at(insts, i)), loc, lvt, next, lts);
        xa_be_wasm_assign_dsts(insts, al_wrap((i + 1)), n, nth(0, r), nth(1, r), nth(2, r), nth(3, r))
    }
}

/// Assign locals to one destination list.
pub fn xa_be_wasm_assign_dlist(ds: Val, loc: Val, lvt: Val, next: Val, lts: Val) -> Val {
    if ds.is_none() {
        vec![loc, lvt, next, lts]
    } else {
        let nm = xa_air_v_dst_name(head(ds));
        let vt = xa_be_wasm_vt(xa_air_v_dst_type(head(ds)));
        if (!loc.get(nm).is_none()) {
            xa_be_wasm_assign_dlist(tail(ds), loc, lvt, next, lts)
        } else {
            xa_be_wasm_assign_dlist(tail(ds), map_put(loc, nm, next), map_put(lvt, nm, vt), al_wrap((next + 1)), cons(vt, lts))
        }
    }
}

/// Seed param locals (function params, aliased by the entry block's parameter names).
pub fn xa_be_wasm_seed_params(fps: Val, eps: Val, i: Val, loc: Val, lvt: Val) -> Val {
    if fps.is_none() {
        cons(loc, lvt)
    } else {
        let vt = xa_be_wasm_vt(xa_air_v_param_type(head(fps)));
        let l1 = map_put(loc, xa_air_v_param_name(head(fps)), i);
        let v1 = map_put(lvt, xa_air_v_param_name(head(fps)), vt);
        let l2 = (if pairp(eps) { map_put(l1, xa_air_v_param_name(head(eps)), i) } else { l1 });
        let v2 = (if pairp(eps) { map_put(v1, xa_air_v_param_name(head(eps)), vt) } else { v1 });
        xa_be_wasm_seed_params(tail(fps), (if pairp(eps) { tail(eps) } else { None }), al_wrap((i + 1)), l2, v2)
    }
}

/// Peak stage-slot need of one instruction.
pub fn xa_be_wasm_inst_stage(ins: Val, mc: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    if ((op == "call.clo") || (op == "h.mv.call")) {
        al_wrap((xa_list_len(args) - 1))
    } else if ((op == "call.rt") || (op == "call") || (op == "call.u")) {
        if al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc)) {
            al_wrap((xa_list_len(args) - 1))
        } else {
            0
        }
    } else if (op == "h.arena.exit") {
        if (xa_list_len(xa_air_inst_dsts(ins)) > 1) {
            xa_list_len(args)
        } else {
            0
        }
    } else {
        0
    }
}

/// Peak stage-slot need of a terminator.
pub fn xa_be_wasm_term_stage(tm: Val, mc: Val) -> Val {
    if tm.is_none() {
        0
    } else {
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        if (op == "tailcall.clo") {
            al_wrap((xa_list_len(args) - 1))
        } else if ((op == "tailcall.rt") || (op == "tailcall") || (op == "tailcall.u")) {
            if al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc)) {
                al_wrap((xa_list_len(args) - 1))
            } else {
                0
            }
        } else if ((op == "trap") && (xa_air_v_op_arg1(head(args)).to_string() == "user")) {
            al_wrap((xa_list_len(args) - 1))
        } else {
            0
        }
    }
}

/// Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
/// (S R alloca-map fp-p calls-p).
pub fn xa_be_wasm_scan_fn(blks: Val, i: Val, n: Val, mc: Val, s: Val, r: Val, am: Val, fpp: Val, cp: Val) -> Val {
    if (i >= n) {
        vec![s, r, am, fpp, cp]
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(b);
        let res = xa_be_wasm_scan_insts(insts, 0, xa_air_v_ninsts(insts), mc, s, r, am, fpp, cp);
        let s2 = {
            let ts = xa_be_wasm_term_stage(xa_air_blk_term(b), mc);
            if (ts > nth(0, res)) {
                ts
            } else {
                nth(0, res)
            }
        };
        xa_be_wasm_scan_fn(blks, al_wrap((i + 1)), n, mc, s2, nth(1, res), nth(2, res), nth(3, res), nth(4, res))
    }
}

/// True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
/// (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
pub fn xa_be_wasm_call_op_p(op: Val) -> Val {
    (
        (op == "call") ||
        (
            (op == "call.u") ||
            (
                (op == "call.rt") ||
                ((op == "call.clo") || ((op == "h.mv.call") || ((op == "call.ext") || (op == "call.ext.raw"))))
            )
        )
    )
}

/// Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
/// plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
/// holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
/// error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
pub fn xa_be_wasm_native_reserve(nvars: Val) -> Val {
    xa_be_wasm_align(al_wrap((al_wrap((10 * nvars)) + 128)), 16)
}

/// Scan instructions of one block (see xa-be-wasm-scan-fn).
pub fn xa_be_wasm_scan_insts(insts: Val, i: Val, n: Val, mc: Val, s: Val, r: Val, am: Val, fpp: Val, cp: Val) -> Val {
    if (i >= n) {
        vec![s, r, am, fpp, cp]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let st = xa_be_wasm_inst_stage(ins, mc);
        let s1 = (if (st > s) { st } else { s });
        let alloca_p = (op == "l.alloca");
        let asz = if al_truthy(alloca_p) {
            {
                let a0 = head(xa_air_inst_args(ins));
                xa_be_wasm_align((if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) { xa_air_v_op_arg1(a0) } else { 8 }), 16)
            }
        } else {
            0
        };
        let am1 = if al_truthy(alloca_p) {
            map_put(am, xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), r)
        } else {
            am
        };
        xa_be_wasm_scan_insts(insts, al_wrap((i + 1)), n, mc, s1, al_wrap((r + asz)), am1, (if al_truthy(fpp) { fpp } else { (op == "l.fp.get") }), (if al_truthy(cp) { cp } else { xa_be_wasm_call_op_p(op) }))
    }
}

/// Does any block have a backward (or self) edge in block order?
pub fn xa_be_wasm_has_back_p(infos: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(xa_be_wasm_any_le(nth(0, infos.get(i)), i)) {
        true
    } else {
        xa_be_wasm_has_back_p(infos, al_wrap((i + 1)), n)
    }
}

/// Is any element <= i?
pub fn xa_be_wasm_any_le(xs: Val, i: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) <= i) {
        true
    } else {
        xa_be_wasm_any_le(tail(xs), i)
    }
}

/// Map block index -> parameter names (entry block uses its own parameter names, aliased to function params).
pub fn xa_be_wasm_bparams(blks: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_be_wasm_bparams(blks, al_wrap((i + 1)), n, map_put(m, i, xa_be_wasm_param_names(xa_air_blk_params(xa_air_v_blk_at(blks, i)), None)))
    }
}

/// Build the function context map (locals, liveness, slots, frame layout) for an AIR function.
pub fn xa_be_wasm_mk_fx(fn_: Val, dm: Val, flm: Val, rt_p: Val, mc: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blks);
    let valtbl = xa_air_fn_valtbl(fn_);
    let fps = xa_air_fn_params(fn_);
    let np = xa_list_len(fps);
    let eps = (if (nb > 0) { xa_air_blk_params(xa_air_v_blk_at(blks, 0)) } else { None });
    let sp = xa_be_wasm_seed_params(fps, eps, 0, HashMap::new(), HashMap::new());
    let al = xa_be_wasm_assign_locals(blks, 0, nb, head(sp), tail(sp), np, None);
    let next = nth(2, al);
    let cfg = xa_be_wasm_cfg_info(blks, valtbl);
    let infos = nth(2, cfg);
    let livein = xa_be_wasm_live_fix(infos, HashMap::new(), nb);
    let across = xa_be_wasm_across_all(blks, infos, livein, 0, nb, valtbl, HashMap::new());
    let sl = xa_be_wasm_assign_slots(map_keys(across), across, HashMap::new(), 0);
    let k = tail(sl);
    let scan = xa_be_wasm_scan_fn(blks, 0, nb, mc, 0, 0, HashMap::new(), None, None);
    let s = nth(0, scan);
    let r = nth(1, scan);
    let temps = vec![126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126];
    let nat = if al_truthy(nth(4, scan)) {
        xa_be_wasm_native_reserve(al_wrap((np + al_wrap((xa_list_len(temps) + xa_list_len(nth(3, al)))))))
    } else {
        0
    };
    let framed = if (al_wrap((k + s)) > 0) {
        true
    } else {
        (if (r > 0) { true } else { al_or(nth(3, scan), || (nat > 0)) })
    };
    let rets = xa_air_fn_rets(fn_);
    let __th_1 = HashMap::new();
    let __th_2 = xa_be_wasm_mput("name", xa_air_fn_name(fn_), __th_1);
    let __th_3 = xa_be_wasm_mput("valtbl", valtbl, __th_2);
    let __th_4 = xa_be_wasm_mput("loc", nth(0, al), __th_3);
    let __th_5 = xa_be_wasm_mput("lvt", nth(1, al), __th_4);
    let __th_6 = xa_be_wasm_mput("ltypes", xa_be_wasm_revcat(temps, nth(3, al)), __th_5);
    let __th_7 = xa_be_wasm_mput("ta", next, __th_6);
    let __th_8 = xa_be_wasm_mput("tb", al_wrap((next + 1)), __th_7);
    let __th_9 = xa_be_wasm_mput("tc", al_wrap((next + 2)), __th_8);
    let __th_10 = xa_be_wasm_mput("tf", al_wrap((next + 3)), __th_9);
    let __th_11 = xa_be_wasm_mput("tf2", al_wrap((next + 4)), __th_10);
    let __th_12 = xa_be_wasm_mput("tg", al_wrap((next + 5)), __th_11);
    let __th_13 = xa_be_wasm_mput("tg2", al_wrap((next + 6)), __th_12);
    let __th_14 = xa_be_wasm_mput("ti", al_wrap((next + 7)), __th_13);
    let __th_15 = xa_be_wasm_mput("ti2", al_wrap((next + 8)), __th_14);
    let __th_16 = xa_be_wasm_mput("tpc", al_wrap((next + 9)), __th_15);
    let __th_17 = xa_be_wasm_mput("tsb", al_wrap((next + 10)), __th_16);
    let __th_18 = xa_be_wasm_mput("tlow", al_wrap((next + 11)), __th_17);
    let __th_19 = xa_be_wasm_mput("tprev", al_wrap((next + 12)), __th_18);
    let __th_20 = xa_be_wasm_mput("slots", head(sl), __th_19);
    let __th_21 = xa_be_wasm_mput("K", k, __th_20);
    let __th_22 = xa_be_wasm_mput("S", s, __th_21);
    let __th_23 = xa_be_wasm_mput("N", al_wrap((k + s)), __th_22);
    let __th_24 = xa_be_wasm_mput("R", al_wrap((xa_be_wasm_align(r, 16) + nat)), __th_23);
    let __th_25 = xa_be_wasm_mput("alloca", nth(2, scan), __th_24);
    let __th_26 = xa_be_wasm_mput("framed", framed, __th_25);
    let __th_27 = xa_be_wasm_mput("noguard", xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "noguard"), __th_26);
    let __th_28 = xa_be_wasm_mput("across", across, __th_27);
    let __th_29 = xa_be_wasm_mput("bidx", nth(1, cfg), __th_28);
    let __th_30 = xa_be_wasm_mput("bparams", xa_be_wasm_bparams(blks, 0, nb, HashMap::new()), __th_29);
    let __th_31 = xa_be_wasm_mput("nb", nb, __th_30);
    let __th_32 = xa_be_wasm_mput("back", xa_be_wasm_has_back_p(infos, 0, nb), __th_31);
    let __th_33 = xa_be_wasm_mput("res", xa_be_wasm_res_vts(rets), __th_32);
    let __th_34 = xa_be_wasm_mput("rets", rets, __th_33);
    let __th_35 = xa_be_wasm_mput("dm", dm, __th_34);
    let __th_36 = xa_be_wasm_mput("flm", flm, __th_35);
    xa_be_wasm_mput("rt-p", rt_p, __th_36)
}

/// Emit one block's instructions and terminator.
pub fn xa_be_wasm_emit_blk(b: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let insts = xa_air_blk_insts(b);
    let r = xa_be_wasm_emit_insts(insts, 0, xa_air_v_ninsts(insts), bi, fx, mc, acc);
    let tm = xa_air_blk_term(b);
    if tm.is_none() {
        cons(xa_obj_wasm_unreachable(head(r)), tail(r))
    } else {
        xa_be_wasm_lower_term(tm, bi, 0, fx, tail(r), head(r))
    }
}

/// Emit a block's instructions in order.
pub fn xa_be_wasm_emit_insts(insts: Val, i: Val, n: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_lower_inst(xa_air_v_inst_at(insts, i), bi, i, fx, mc, acc);
        xa_be_wasm_emit_insts(insts, al_wrap((i + 1)), n, bi, fx, tail(r), head(r))
    }
}

/// Emit all blocks in order, closing one structured block label after each.
pub fn xa_be_wasm_emit_blks(blks: Val, i: Val, n: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, i), i, fx, mc, acc);
        let a1 = (if (i < al_wrap((n - 1))) { xa_obj_wasm_end(head(r)) } else { head(r) });
        xa_be_wasm_emit_blks(blks, al_wrap((i + 1)), n, fx, tail(r), a1)
    }
}

/// Open k nested void blocks.
pub fn xa_be_wasm_open_blocks(k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_be_wasm_open_blocks(al_wrap((k - 1)), xa_obj_wasm_block(64, acc))
    }
}

/// Ascending list 0..n-1.
pub fn xa_be_wasm_iota(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_be_wasm_iota(al_wrap((n - 1)), cons(al_wrap((n - 1)), acc))
    }
}

/// Force a collection at the slow allocator boundary when the host enables the test mode.
pub fn xa_be_wasm_alloc_pro(nm: Val, mc: Val, acc: Val) -> Val {
    if (nm == "rt_alloc") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1);
        let __th_3 = xa_obj_wasm_if(64, __th_2);
        let __th_4 = xa_obj_wasm_local_get(0, __th_3);
        let __th_5 = xa_obj_wasm_return_call(xa_be_wasm_fidx("rt_alloc_slow", mc), __th_4);
        xa_obj_wasm_end(__th_5)
    } else if (nm == "rt_b_cons") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1);
        let __th_3 = xa_obj_wasm_if(64, __th_2);
        let __th_4 = xa_obj_wasm_local_get(0, __th_3);
        let __th_5 = xa_obj_wasm_local_get(1, __th_4);
        let __th_6 = xa_obj_wasm_return_call(xa_be_wasm_fidx("rt_cons_slow", mc), __th_5);
        xa_obj_wasm_end(__th_6)
    } else if (nm == "rt_alloc_slow") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1);
        let __th_3 = xa_obj_wasm_if(64, __th_2);
        let __th_4 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_entry", mc), __th_3);
        let __th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), __th_4);
        let __th_6 = xa_obj_wasm_i64_const(1, __th_5);
        let __th_7 = xa_obj_wasm_op(124, __th_6);
        let __th_8 = xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress_count(), __th_7);
        xa_obj_wasm_end(__th_8)
    } else {
        acc
    }
}

/// Emit the whole function body (prologue + structured CFG), returning (body-rev . mc).
pub fn xa_be_wasm_emit_body(fn_: Val, fx: Val, mc: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = fx.get("nb");
    let a0 = xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn_), mc, None));
    let back = fx.get("back");
    if (nb == 1) {
        let r = xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, 0), 0, fx, mc, a0);
        cons(xa_obj_wasm_unreachable(head(r)), tail(r))
    } else if al_truthy(back) {
        let a1 = {
            let __th_1 = a0;
            let __th_2 = xa_obj_wasm_loop(64, __th_1);
            let __th_3 = xa_be_wasm_open_blocks(nb, __th_2);
            let __th_4 = xa_obj_wasm_local_get(fx.get("tpc"), __th_3);
            let __th_5 = xa_obj_wasm_br_table(xa_be_wasm_iota(nb, None), 0, __th_4);
            xa_obj_wasm_end(__th_5)
        };
        let r = xa_be_wasm_emit_blks(blks, 0, nb, fx, mc, a1);
        cons(xa_obj_wasm_unreachable(xa_obj_wasm_end(head(r))), tail(r))
    } else {
        let a1 = xa_be_wasm_open_blocks(al_wrap((nb - 1)), a0);
        let r = xa_be_wasm_emit_blks(blks, 0, nb, fx, mc, a1);
        cons(xa_obj_wasm_unreachable(head(r)), tail(r))
    }
}

/// Compile one AIR function to (list name type-params type-results locals body-rev), threading mc.
pub fn xa_be_wasm_compile_fn(fn_: Val, dm: Val, flm: Val, rt_p: Val, mc: Val) -> Val {
    let nm = xa_air_fn_name(fn_);
    let pv = xa_be_wasm_param_vts(xa_air_fn_params(fn_), None);
    let rv = xa_be_wasm_res_vts(xa_air_fn_rets(fn_));
    let msg = xa_be_wasm_fn_unsup(fn_, mc);
    if (!msg.is_none()) {
        panic!("{}", concat("unsupported on wasm32: ", msg, " in ", nm.to_string()));
    } else {
        let fx = xa_be_wasm_mk_fx(fn_, dm, flm, rt_p, mc);
        let r = xa_be_wasm_emit_body(fn_, fx, mc);
        cons(vec![nm, pv, rv, reverse(fx.get("ltypes")), head(r)], tail(r))
    }
}

/// Compile a list of AIR functions, accumulating compiled records (reversed).
pub fn xa_be_wasm_compile_fns(fns: Val, dm: Val, flm: Val, rt_p: Val, mc: Val, acc: Val) -> Val {
    if fns.is_none() {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_compile_fn(head(fns), dm, flm, rt_p, mc);
        xa_be_wasm_compile_fns(tail(fns), dm, flm, rt_p, tail(r), cons(head(r), acc))
    }
}

/// Arithmetic/memory helpers the lowering calls (byte swap, high multiply, software FMA, alloc fill + barrier).
pub fn xa_be_wasm_rt_helper_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_wasm_bswap64",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("a"),
                        sym("i64"),
                        vec![
                            sym("or"),
                            vec![sym("and"), vec![sym("shr"), sym("x"), 8], 71777214294589695],
                            vec![sym("shl"), vec![sym("and"), sym("x"), 71777214294589695], 8]
                        ]
                    ],
                    vec![
                        sym("b"),
                        sym("i64"),
                        vec![
                            sym("or"),
                            vec![sym("and"), vec![sym("shr"), sym("a"), 16], 281470681808895],
                            vec![sym("shl"), vec![sym("and"), sym("a"), 281470681808895], 16]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("or"), vec![sym("shr"), sym("b"), 32], vec![sym("shl"), sym("b"), 32]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_umulh",
            vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("alo"), sym("i64"), vec![sym("and"), sym("a"), 4294967295]],
                    vec![sym("ahi"), sym("i64"), vec![sym("shr"), sym("a"), 32]],
                    vec![sym("blo"), sym("i64"), vec![sym("and"), sym("b"), 4294967295]],
                    vec![sym("bhi"), sym("i64"), vec![sym("shr"), sym("b"), 32]],
                    vec![sym("p0"), sym("i64"), vec![sym("*"), sym("alo"), sym("blo")]],
                    vec![sym("p1"), sym("i64"), vec![sym("*"), sym("alo"), sym("bhi")]],
                    vec![sym("p2"), sym("i64"), vec![sym("*"), sym("ahi"), sym("blo")]],
                    vec![sym("p3"), sym("i64"), vec![sym("*"), sym("ahi"), sym("bhi")]],
                    vec![
                        sym("mid"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("shr"), sym("p0"), 32], vec![sym("and"), sym("p1"), 4294967295]],
                            vec![sym("and"), sym("p2"), 4294967295]
                        ]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("+"),
                        vec![
                            sym("+"),
                            vec![sym("+"), sym("p3"), vec![sym("shr"), sym("p1"), 32]],
                            vec![sym("shr"), sym("p2"), 32]
                        ],
                        vec![sym("shr"), sym("mid"), 32]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_mulh",
            vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("h"), sym("i64"), vec![sym("call"), "rt_wasm_umulh", sym("a"), sym("b")]]],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("a"), 0],
                    vec![sym("set!"), sym("h"), vec![sym("-"), sym("h"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("b"), 0],
                    vec![sym("set!"), sym("h"), vec![sym("-"), sym("h"), sym("a")]]
                ],
                vec![sym("ret"), sym("h")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_fma",
            vec![vec![sym("a"), sym("f64")], vec![sym("b"), sym("f64")], vec![sym("c"), sym("f64")]],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("f64"), vec![sym("fmul"), sym("a"), sym("b")]],
                    vec![sym("sa"), sym("f64"), vec![sym("fmul"), sym("a"), vec![sym("f"), 134217729.0]]],
                    vec![sym("ah"), sym("f64"), vec![sym("fsub"), sym("sa"), vec![sym("fsub"), sym("sa"), sym("a")]]],
                    vec![sym("al"), sym("f64"), vec![sym("fsub"), sym("a"), sym("ah")]],
                    vec![sym("sb"), sym("f64"), vec![sym("fmul"), sym("b"), vec![sym("f"), 134217729.0]]],
                    vec![sym("bh"), sym("f64"), vec![sym("fsub"), sym("sb"), vec![sym("fsub"), sym("sb"), sym("b")]]],
                    vec![sym("bl"), sym("f64"), vec![sym("fsub"), sym("b"), sym("bh")]],
                    vec![
                        sym("e"),
                        sym("f64"),
                        vec![
                            sym("fadd"),
                            vec![
                                sym("fadd"),
                                vec![
                                    sym("fadd"),
                                    vec![sym("fsub"), vec![sym("fmul"), sym("ah"), sym("bh")], sym("p")],
                                    vec![sym("fmul"), sym("ah"), sym("bl")]
                                ],
                                vec![sym("fmul"), sym("al"), sym("bh")]
                            ],
                            vec![sym("fmul"), sym("al"), sym("bl")]
                        ]
                    ],
                    vec![sym("s"), sym("f64"), vec![sym("fadd"), sym("p"), sym("c")]],
                    vec![sym("bb"), sym("f64"), vec![sym("fsub"), sym("s"), sym("p")]],
                    vec![
                        sym("err"),
                        sym("f64"),
                        vec![
                            sym("fadd"),
                            vec![sym("fsub"), sym("p"), vec![sym("fsub"), sym("s"), sym("bb")]],
                            vec![sym("fsub"), sym("c"), sym("bb")]
                        ]
                    ],
                    vec![sym("r"), sym("f64"), vec![sym("fadd"), sym("s"), vec![sym("fadd"), sym("e"), sym("err")]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("f=="), vec![sym("fsub"), sym("r"), sym("r")], vec![sym("f"), 0.0]],
                    vec![
                        sym("if"),
                        vec![sym("f=="), vec![sym("fsub"), sym("e"), sym("e")], vec![sym("f"), 0.0]],
                        vec![sym("ret"), sym("r")]
                    ]
                ],
                vec![sym("ret"), vec![sym("fadd"), vec![sym("fmul"), sym("a"), sym("b")], sym("c")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_alloc_fill",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("v"), sym("i64")],
                vec![sym("wbs"), sym("i64")],
                vec![sym("valp"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("sz"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("<="), sym("n"), 0], 8, vec![sym("and"), vec![sym("+"), sym("n"), 7], -8]]
                    ],
                    vec![sym("i"), sym("i64"), 8],
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("i"), sym("sz")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("i")]],
                        0,
                        sym("v")
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("valp"), 0],
                        vec![sym("!="), vec![sym("and"), sym("v"), 7], 0],
                        vec![sym("!="), sym("v"), 7]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![
                                sym("u>="),
                                vec![
                                    sym("-"),
                                    sym("p"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0]
                                ],
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 32]], 0]
                            ],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65496]], 0],
                                0
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("i"), sym("wbs")],
                            vec![
                                sym("while"),
                                vec![sym("u<"), sym("i"), sym("sz")],
                                vec![sym("call-void"), "rt_rem_slot", vec![sym("+"), sym("p"), sym("i")], sym("v")],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// Names of every Alien-S override routine (they replace same-named portable runtime routines).
pub fn xa_be_wasm_override_names() -> Val {
    xa_be_wasm_routine_names(xa_be_wasm_rt_override_routines(), HashMap::new())
}

/// Collect routine names of a form list into a set.
pub fn xa_be_wasm_routine_names(forms: Val, m: Val) -> Val {
    if forms.is_none() {
        m
    } else {
        xa_be_wasm_routine_names(tail(forms), map_put(m, xa_air_rt_routine_name(head(forms)), true))
    }
}

/// Lower all wasm-specific Alien-S routines with runtime-wide signatures.
pub fn xa_be_wasm_lower_own(td: Val) -> Val {
    let own = xa_append_fast(
        xa_be_wasm_rt_sys_routines(),
        xa_append_fast(
            xa_be_wasm_rt_override_routines(),
            xa_append_fast(xa_be_wasm_rt_helper_routines(), xa_be_wasm_rt_ffi_routines())
        )
    );
    let all = xa_append_fast(xa_air_rt_full_merged_forms_for(td), own);
    let sigs = xa_be_wasm_intrinsic_sigs(xa_air_rt_scan_mod_sigs(all, xa_air_rt_default_sigs()));
    xa_air_rt_lower_routines(own, td, sigs)
}

/// Index of a callable by name (error when missing).
pub fn xa_be_wasm_fidx(nm: Val, mc: Val) -> Val {
    let info = xa_be_wasm_fn_info(nm, mc);
    if info.is_none() {
        panic!("{}", concat("xa-be-wasm: missing function ", nm));
    } else {
        nth(0, info)
    }
}

/// Hand-written wasm stub specs: (name air-param-types air-rets wasm-params wasm-results).
pub fn xa_be_wasm_stub_specs() -> Val {
    vec![
        vec!["rt_gc_entry", None, None, None, None],
        vec!["rt_call_clo", vec!["val", "i64", "ptr"], vec!["val"], vec![126, 126, 126], vec![126]],
        vec!["rt_call_clo_vec", vec!["val", "val"], vec!["val"], vec![126, 126], vec![126]],
        vec!["rt_sha256_blocks_shani", vec!["i64", "i64", "i64"], None, vec![126, 126, 126], None],
        vec!["rt_wasm_memory_size", None, vec!["i64"], None, vec![126]],
        vec!["rt_wasm_memory_grow", vec!["i64"], vec!["i64"], vec![126], vec![126]],
        vec!["rt_wasm_host_write", vec!["i64", "i64", "i64"], vec!["i64"], vec![126, 126, 126], vec![126]],
        vec!["rt_wasm_host_read", vec!["i64", "i64", "i64"], vec!["i64"], vec![126, 126, 126], vec![126]],
        vec!["rt_wasm_host_exit", vec!["i64"], None, vec![126], None],
        vec!["rt_wasm_clock_ns", vec!["i64"], vec!["i64"], vec![126], vec![126]],
        vec!["rt_sb_longjmp", vec!["i64"], None, vec![126], None],
        vec![
            "rt_jit_invoke_tramp",
            vec!["i64", "i64", "i64", "i64", "i64", "i64", "i64"],
            vec!["val"],
            vec![126, 126, 126, 126, 126, 126, 126],
            vec![126]
        ],
        vec![
            "rt_clone_thread",
            vec!["i64", "i64", "i64", "i64"],
            vec!["i64"],
            vec![126, 126, 126, 126],
            vec![126]
        ],
        vec!["rt_lib_run_init_on_tc", vec!["i64"], vec!["i64"], vec![126], vec![126]],
        vec!["rt_wasm_oob_trap", None, None, None, None],
        vec!["rt_wasm_stack_trap", None, None, None, None],
        vec!["rt_wasm_reset_state", None, None, None, None],
        vec![
            "rt_wasm_restore_state",
            vec!["i64", "i64", "i64", "i64", "i64", "i64"],
            None,
            vec![126, 126, 126, 126, 126, 126],
            None
        ],
        vec!["rt_wasm_host_return", None, None, None, None]
    ]
}

/// Append bytes copying [src, src+n) (i64 locals) to the last-error buffer (capped at 4095, NUL-terminated).
pub fn xa_be_wasm_lasterr_append(lsrc: Val, ln: Val, lt: Val, acc: Val) -> Val {
    let scr = xa_be_wasm_scratch();
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_i32_const(4095, __th_1);
    let __th_3 = xa_obj_wasm_i32_const((scr + 24), __th_2);
    let __th_4 = xa_obj_wasm_mem(40, 2, 0, __th_3);
    let __th_5 = xa_obj_wasm_op(107, __th_4);
    let __th_6 = xa_obj_wasm_local_get(ln, __th_5);
    let __th_7 = xa_obj_wasm_op(167, __th_6);
    let __th_8 = xa_obj_wasm_local_tee(lt, __th_7);
    let __th_9 = xa_obj_wasm_i32_const(4095, __th_8);
    let __th_10 = xa_obj_wasm_i32_const((scr + 24), __th_9);
    let __th_11 = xa_obj_wasm_mem(40, 2, 0, __th_10);
    let __th_12 = xa_obj_wasm_op(107, __th_11);
    let __th_13 = xa_obj_wasm_local_get(lt, __th_12);
    let __th_14 = xa_obj_wasm_op(73, __th_13);
    let __th_15 = xa_obj_wasm_select(__th_14);
    let __th_16 = xa_obj_wasm_local_set(lt, __th_15);
    let __th_17 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_16);
    let __th_18 = xa_obj_wasm_i32_const((scr + 24), __th_17);
    let __th_19 = xa_obj_wasm_mem(40, 2, 0, __th_18);
    let __th_20 = xa_obj_wasm_op(106, __th_19);
    let __th_21 = xa_obj_wasm_local_get(lsrc, __th_20);
    let __th_22 = xa_obj_wasm_op(167, __th_21);
    let __th_23 = xa_obj_wasm_local_get(lt, __th_22);
    let __th_24 = xa_obj_wasm_memory_copy(__th_23);
    let __th_25 = xa_obj_wasm_i32_const((scr + 24), __th_24);
    let __th_26 = xa_obj_wasm_i32_const((scr + 24), __th_25);
    let __th_27 = xa_obj_wasm_mem(40, 2, 0, __th_26);
    let __th_28 = xa_obj_wasm_local_get(lt, __th_27);
    let __th_29 = xa_obj_wasm_op(106, __th_28);
    let __th_30 = xa_obj_wasm_local_tee(lt, __th_29);
    let __th_31 = xa_obj_wasm_mem(54, 2, 0, __th_30);
    let __th_32 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_31);
    let __th_33 = xa_obj_wasm_local_get(lt, __th_32);
    let __th_34 = xa_obj_wasm_op(106, __th_33);
    let __th_35 = xa_obj_wasm_i32_const(0, __th_34);
    xa_obj_wasm_mem(58, 0, 0, __th_35)
}

/// Load the table index only after checking the untagged closure address.
pub fn xa_be_wasm_load_clo_index(clo: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_get(clo, __th_1);
    let __th_3 = xa_obj_wasm_i64_const(-8, __th_2);
    let __th_4 = xa_obj_wasm_op(131, __th_3);
    let __th_5 = xa_be_wasm_chk_addr(16, fx, mc, __th_4);
    let __th_6 = xa_obj_wasm_mem(41, 3, 8, __th_5);
    xa_obj_wasm_op(167, __th_6)
}

/// Dispatch apply's vector through a counted, non-moving copy of its argument values.
pub fn xa_be_wasm_call_vector_body(mc: Val) -> Val {
    let fx = xa_be_wasm_gen_fx(2, 1030);
    let vec_2 = fx.get("ti");
    let argc = fx.get("ti2");
    vec![
        xa_be_wasm_gen_locals(),
        {
            let __th_1 = None;
            let __th_2 = xa_obj_wasm_local_get(0, __th_1);
            let __th_3 = xa_obj_wasm_i64_const(7, __th_2);
            let __th_4 = xa_obj_wasm_op(131, __th_3);
            let __th_5 = xa_obj_wasm_i64_const(4, __th_4);
            let __th_6 = xa_obj_wasm_op(82, __th_5);
            let __th_7 = xa_obj_wasm_if(64, __th_6);
            let __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_notfn", mc), __th_7);
            let __th_9 = xa_obj_wasm_unreachable(__th_8);
            let __th_10 = xa_obj_wasm_end(__th_9);
            let __th_11 = xa_obj_wasm_local_get(1, __th_10);
            let __th_12 = xa_obj_wasm_i64_const(7, __th_11);
            let __th_13 = xa_obj_wasm_op(131, __th_12);
            let __th_14 = xa_obj_wasm_i64_const(5, __th_13);
            let __th_15 = xa_obj_wasm_op(82, __th_14);
            let __th_16 = xa_obj_wasm_if(64, __th_15);
            let __th_17 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_not_vec", mc), __th_16);
            let __th_18 = xa_obj_wasm_unreachable(__th_17);
            let __th_19 = xa_obj_wasm_end(__th_18);
            let __th_20 = xa_obj_wasm_local_get(1, __th_19);
            let __th_21 = xa_obj_wasm_i64_const(5, __th_20);
            let __th_22 = xa_obj_wasm_op(125, __th_21);
            let __th_23 = xa_be_wasm_chk_addr(16, fx, mc, __th_22);
            let __th_24 = xa_obj_wasm_local_tee(vec_2, __th_23);
            let __th_25 = xa_obj_wasm_mem(41, 3, 0, __th_24);
            let __th_26 = xa_obj_wasm_i64_const(248, __th_25);
            let __th_27 = xa_obj_wasm_op(131, __th_26);
            let __th_28 = xa_obj_wasm_i64_const(104, __th_27);
            let __th_29 = xa_obj_wasm_op(82, __th_28);
            let __th_30 = xa_obj_wasm_if(64, __th_29);
            let __th_31 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_not_vec", mc), __th_30);
            let __th_32 = xa_obj_wasm_unreachable(__th_31);
            let __th_33 = xa_obj_wasm_end(__th_32);
            let __th_34 = xa_obj_wasm_local_get(vec_2, __th_33);
            let __th_35 = xa_obj_wasm_mem(41, 3, 8, __th_34);
            let __th_36 = xa_obj_wasm_local_tee(fx.get("tb"), __th_35);
            let __th_37 = xa_obj_wasm_i64_const(1030, __th_36);
            let __th_38 = xa_obj_wasm_op(86, __th_37);
            let __th_39 = xa_obj_wasm_if(64, __th_38);
            let __th_40 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_prim_oob", mc), __th_39);
            let __th_41 = xa_obj_wasm_unreachable(__th_40);
            let __th_42 = xa_obj_wasm_end(__th_41);
            let __th_43 = xa_obj_wasm_local_get(fx.get("tb"), __th_42);
            let __th_44 = xa_obj_wasm_op(167, __th_43);
            let __th_45 = xa_obj_wasm_local_set(argc, __th_44);
            let __th_46 = xa_obj_wasm_local_get(vec_2, __th_45);
            let __th_47 = xa_obj_wasm_op(173, __th_46);
            let __th_48 = xa_obj_wasm_i64_const(4080, __th_47);
            let __th_49 = xa_obj_wasm_op(125, __th_48);
            let __th_50 = xa_obj_wasm_local_get(fx.get("tb"), __th_49);
            let __th_51 = xa_obj_wasm_i64_const(3, __th_50);
            let __th_52 = xa_obj_wasm_op(134, __th_51);
            let __th_53 = xa_obj_wasm_op(124, __th_52);
            let __th_54 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_53);
            let __th_55 = xa_obj_wasm_op(86, __th_54);
            let __th_56 = xa_obj_wasm_if(64, __th_55);
            let __th_57 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_56);
            let __th_58 = xa_obj_wasm_unreachable(__th_57);
            let __th_59 = xa_obj_wasm_end(__th_58);
            let __th_60 = xa_be_wasm_pro(fx, mc, __th_59);
            let __th_61 = xa_obj_wasm_local_get(fx.get("tsb"), __th_60);
            let __th_62 = xa_obj_wasm_local_get(vec_2, __th_61);
            let __th_63 = xa_obj_wasm_i32_const(16, __th_62);
            let __th_64 = xa_obj_wasm_op(106, __th_63);
            let __th_65 = xa_obj_wasm_local_get(argc, __th_64);
            let __th_66 = xa_obj_wasm_i32_const(3, __th_65);
            let __th_67 = xa_obj_wasm_op(116, __th_66);
            let __th_68 = xa_obj_wasm_memory_copy(__th_67);
            let __th_69 = xa_obj_wasm_local_get(0, __th_68);
            let __th_70 = xa_obj_wasm_local_get(fx.get("tsb"), __th_69);
            let __th_71 = xa_obj_wasm_local_get(argc, __th_70);
            let __th_72 = xa_be_wasm_load_clo_index(0, fx, mc, __th_71);
            let __th_73 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), __th_72);
            xa_be_wasm_epi(fx, __th_73)
        }
    ]
}

/// Build the wasm body (reversed) of a handwritten runtime intrinsic; returns (locals body-rev).
pub fn xa_be_wasm_stub_body(nm: Val, mc: Val) -> Val {
    let wasi = mc.get("wasi");
    let scr = xa_be_wasm_scratch();
    if (nm == "rt_gc_entry") {
        vec![None, xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_run", mc), None)]
    } else if (nm == "rt_call_clo") {
        vec![
            vec![126],
            {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_local_get(0, __th_1);
                let __th_3 = xa_obj_wasm_i64_const(7, __th_2);
                let __th_4 = xa_obj_wasm_op(131, __th_3);
                let __th_5 = xa_obj_wasm_i64_const(4, __th_4);
                let __th_6 = xa_obj_wasm_op(82, __th_5);
                let __th_7 = xa_obj_wasm_if(64, __th_6);
                let __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_notfn", mc), __th_7);
                let __th_9 = xa_obj_wasm_unreachable(__th_8);
                let __th_10 = xa_obj_wasm_end(__th_9);
                let __th_11 = xa_obj_wasm_local_get(0, __th_10);
                let __th_12 = xa_obj_wasm_local_get(2, __th_11);
                let __th_13 = xa_obj_wasm_op(167, __th_12);
                let __th_14 = xa_obj_wasm_local_get(1, __th_13);
                let __th_15 = xa_obj_wasm_op(167, __th_14);
                let __th_16 = xa_be_wasm_load_clo_index(0, map_put(HashMap::new(), "ta", 3), mc, __th_15);
                xa_obj_wasm_return_call_indirect(xa_be_wasm_clo_type(), __th_16)
            }
        ]
    } else if (nm == "rt_call_clo_vec") {
        xa_be_wasm_call_vector_body(mc)
    } else if ((nm == "rt_sha256_blocks_shani") ||
        (nm == "rt_sb_longjmp") ||
        (nm == "rt_jit_invoke_tramp") ||
        (nm == "rt_lib_run_init_on_tc")) {
        vec![None, xa_obj_wasm_unreachable(None)]
    } else if (nm == "rt_clone_thread") {
        vec![None, xa_obj_wasm_i64_const(-38, None)]
    } else if (nm == "rt_wasm_memory_size") {
        vec![
            vec![126],
            {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_memory_size(__th_1);
                let __th_3 = xa_obj_wasm_op(173, __th_2);
                let __th_4 = xa_obj_wasm_local_tee(0, __th_3);
                let __th_5 = xa_obj_wasm_i64_const(16, __th_4);
                let __th_6 = xa_obj_wasm_op(134, __th_5);
                let __th_7 = xa_obj_wasm_i64_const(4096, __th_6);
                let __th_8 = xa_obj_wasm_op(125, __th_7);
                let __th_9 = xa_obj_wasm_global_set(xa_be_wasm_g_memlim(), __th_8);
                xa_obj_wasm_local_get(0, __th_9)
            }
        ]
    } else if (nm == "rt_wasm_memory_grow") {
        vec![
            vec![127],
            {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_local_get(0, __th_1);
                let __th_3 = xa_obj_wasm_op(167, __th_2);
                let __th_4 = xa_obj_wasm_memory_grow(__th_3);
                let __th_5 = xa_obj_wasm_local_tee(1, __th_4);
                let __th_6 = xa_obj_wasm_i32_const(-1, __th_5);
                let __th_7 = xa_obj_wasm_op(71, __th_6);
                let __th_8 = xa_obj_wasm_if(64, __th_7);
                let __th_9 = xa_obj_wasm_memory_size(__th_8);
                let __th_10 = xa_obj_wasm_op(173, __th_9);
                let __th_11 = xa_obj_wasm_i64_const(16, __th_10);
                let __th_12 = xa_obj_wasm_op(134, __th_11);
                let __th_13 = xa_obj_wasm_i64_const(4096, __th_12);
                let __th_14 = xa_obj_wasm_op(125, __th_13);
                let __th_15 = xa_obj_wasm_global_set(xa_be_wasm_g_memlim(), __th_14);
                let __th_16 = xa_obj_wasm_end(__th_15);
                let __th_17 = xa_obj_wasm_local_get(1, __th_16);
                xa_obj_wasm_op(172, __th_17)
            }
        ]
    } else if (nm == "rt_wasm_host_write") {
        let pre = {
            let __th_1 = None;
            let __th_2 = xa_obj_wasm_local_get(0, __th_1);
            let __th_3 = xa_obj_wasm_i64_const(2, __th_2);
            let __th_4 = xa_obj_wasm_op(81, __th_3);
            let __th_5 = xa_obj_wasm_if(64, __th_4);
            let __th_6 = xa_be_wasm_lasterr_append(1, 2, 3, __th_5);
            xa_obj_wasm_end(__th_6)
        };
        if al_truthy(wasi) {
            vec![
                vec![127],
                {
                    let __th_1 = pre;
                    let __th_2 = xa_obj_wasm_i32_const((scr + 16), __th_1);
                    let __th_3 = xa_obj_wasm_local_get(1, __th_2);
                    let __th_4 = xa_obj_wasm_op(167, __th_3);
                    let __th_5 = xa_obj_wasm_mem(54, 2, 0, __th_4);
                    let __th_6 = xa_obj_wasm_i32_const((scr + 20), __th_5);
                    let __th_7 = xa_obj_wasm_local_get(2, __th_6);
                    let __th_8 = xa_obj_wasm_op(167, __th_7);
                    let __th_9 = xa_obj_wasm_mem(54, 2, 0, __th_8);
                    let __th_10 = xa_obj_wasm_local_get(0, __th_9);
                    let __th_11 = xa_obj_wasm_op(167, __th_10);
                    let __th_12 = xa_obj_wasm_i32_const((scr + 16), __th_11);
                    let __th_13 = xa_obj_wasm_i32_const(1, __th_12);
                    let __th_14 = xa_obj_wasm_i32_const((scr + 32), __th_13);
                    let __th_15 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_fd_write", mc), __th_14);
                    let __th_16 = xa_obj_wasm_local_tee(3, __th_15);
                    let __th_17 = xa_obj_wasm_if(126, __th_16);
                    let __th_18 = xa_obj_wasm_i64_const(0, __th_17);
                    let __th_19 = xa_obj_wasm_local_get(3, __th_18);
                    let __th_20 = xa_obj_wasm_op(173, __th_19);
                    let __th_21 = xa_obj_wasm_op(125, __th_20);
                    let __th_22 = xa_obj_wasm_else(__th_21);
                    let __th_23 = xa_obj_wasm_i32_const((scr + 32), __th_22);
                    let __th_24 = xa_obj_wasm_mem(53, 2, 0, __th_23);
                    xa_obj_wasm_end(__th_24)
                }
            ]
        } else {
            vec![
                vec![127],
                {
                    let __th_1 = pre;
                    let __th_2 = xa_obj_wasm_local_get(0, __th_1);
                    let __th_3 = xa_obj_wasm_i64_const(1, __th_2);
                    let __th_4 = xa_obj_wasm_op(81, __th_3);
                    let __th_5 = xa_obj_wasm_local_get(0, __th_4);
                    let __th_6 = xa_obj_wasm_i64_const(2, __th_5);
                    let __th_7 = xa_obj_wasm_op(81, __th_6);
                    let __th_8 = xa_obj_wasm_op(114, __th_7);
                    let __th_9 = xa_obj_wasm_op(69, __th_8);
                    let __th_10 = xa_obj_wasm_if(64, __th_9);
                    let __th_11 = xa_obj_wasm_i64_const(-9, __th_10);
                    let __th_12 = xa_obj_wasm_return(__th_11);
                    let __th_13 = xa_obj_wasm_end(__th_12);
                    let __th_14 = xa_obj_wasm_i32_const(xa_be_wasm_outbuf_cap(), __th_13);
                    let __th_15 = xa_obj_wasm_i32_const(scr, __th_14);
                    let __th_16 = xa_obj_wasm_mem(40, 2, 0, __th_15);
                    let __th_17 = xa_obj_wasm_op(107, __th_16);
                    let __th_18 = xa_obj_wasm_local_get(2, __th_17);
                    let __th_19 = xa_obj_wasm_op(167, __th_18);
                    let __th_20 = xa_obj_wasm_local_tee(3, __th_19);
                    let __th_21 = xa_obj_wasm_i32_const(xa_be_wasm_outbuf_cap(), __th_20);
                    let __th_22 = xa_obj_wasm_i32_const(scr, __th_21);
                    let __th_23 = xa_obj_wasm_mem(40, 2, 0, __th_22);
                    let __th_24 = xa_obj_wasm_op(107, __th_23);
                    let __th_25 = xa_obj_wasm_local_get(3, __th_24);
                    let __th_26 = xa_obj_wasm_op(73, __th_25);
                    let __th_27 = xa_obj_wasm_select(__th_26);
                    let __th_28 = xa_obj_wasm_local_set(3, __th_27);
                    let __th_29 = xa_obj_wasm_i32_const(xa_be_wasm_outbuf(), __th_28);
                    let __th_30 = xa_obj_wasm_i32_const(scr, __th_29);
                    let __th_31 = xa_obj_wasm_mem(40, 2, 0, __th_30);
                    let __th_32 = xa_obj_wasm_op(106, __th_31);
                    let __th_33 = xa_obj_wasm_local_get(1, __th_32);
                    let __th_34 = xa_obj_wasm_op(167, __th_33);
                    let __th_35 = xa_obj_wasm_local_get(3, __th_34);
                    let __th_36 = xa_obj_wasm_memory_copy(__th_35);
                    let __th_37 = xa_obj_wasm_i32_const(scr, __th_36);
                    let __th_38 = xa_obj_wasm_i32_const(scr, __th_37);
                    let __th_39 = xa_obj_wasm_mem(40, 2, 0, __th_38);
                    let __th_40 = xa_obj_wasm_local_get(3, __th_39);
                    let __th_41 = xa_obj_wasm_op(106, __th_40);
                    let __th_42 = xa_obj_wasm_mem(54, 2, 0, __th_41);
                    xa_obj_wasm_local_get(2, __th_42)
                }
            ]
        }
    } else if (nm == "rt_wasm_host_read") {
        if al_truthy(wasi) {
            vec![
                vec![127],
                {
                    let __th_1 = None;
                    let __th_2 = xa_obj_wasm_i32_const((scr + 16), __th_1);
                    let __th_3 = xa_obj_wasm_local_get(1, __th_2);
                    let __th_4 = xa_obj_wasm_op(167, __th_3);
                    let __th_5 = xa_obj_wasm_mem(54, 2, 0, __th_4);
                    let __th_6 = xa_obj_wasm_i32_const((scr + 20), __th_5);
                    let __th_7 = xa_obj_wasm_local_get(2, __th_6);
                    let __th_8 = xa_obj_wasm_op(167, __th_7);
                    let __th_9 = xa_obj_wasm_mem(54, 2, 0, __th_8);
                    let __th_10 = xa_obj_wasm_local_get(0, __th_9);
                    let __th_11 = xa_obj_wasm_op(167, __th_10);
                    let __th_12 = xa_obj_wasm_i32_const((scr + 16), __th_11);
                    let __th_13 = xa_obj_wasm_i32_const(1, __th_12);
                    let __th_14 = xa_obj_wasm_i32_const((scr + 32), __th_13);
                    let __th_15 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_fd_read", mc), __th_14);
                    let __th_16 = xa_obj_wasm_local_tee(3, __th_15);
                    let __th_17 = xa_obj_wasm_if(126, __th_16);
                    let __th_18 = xa_obj_wasm_i64_const(0, __th_17);
                    let __th_19 = xa_obj_wasm_local_get(3, __th_18);
                    let __th_20 = xa_obj_wasm_op(173, __th_19);
                    let __th_21 = xa_obj_wasm_op(125, __th_20);
                    let __th_22 = xa_obj_wasm_else(__th_21);
                    let __th_23 = xa_obj_wasm_i32_const((scr + 32), __th_22);
                    let __th_24 = xa_obj_wasm_mem(53, 2, 0, __th_23);
                    xa_obj_wasm_end(__th_24)
                }
            ]
        } else {
            vec![None, xa_obj_wasm_i64_const(0, None)]
        }
    } else if (nm == "rt_wasm_host_exit") {
        if (al_truthy(wasi) && (!al_truthy(mc.get("lib-p")))) {
            vec![
                None,
                {
                    let __th_1 = None;
                    let __th_2 = xa_obj_wasm_local_get(0, __th_1);
                    let __th_3 = xa_obj_wasm_op(167, __th_2);
                    let __th_4 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_proc_exit", mc), __th_3);
                    xa_obj_wasm_unreachable(__th_4)
                }
            ]
        } else {
            vec![
                None,
                {
                    let __th_1 = None;
                    let __th_2 = xa_obj_wasm_i32_const((scr + 8), __th_1);
                    let __th_3 = xa_obj_wasm_local_get(0, __th_2);
                    let __th_4 = xa_obj_wasm_mem(55, 3, 0, __th_3);
                    xa_obj_wasm_throw(xa_be_wasm_exit_tag(), __th_4)
                }
            ]
        }
    } else if (nm == "rt_wasm_clock_ns") {
        if al_truthy(wasi) {
            vec![
                None,
                {
                    let __th_1 = None;
                    let __th_2 = xa_obj_wasm_local_get(0, __th_1);
                    let __th_3 = xa_obj_wasm_i64_const(3, __th_2);
                    let __th_4 = xa_obj_wasm_op(86, __th_3);
                    let __th_5 = xa_obj_wasm_if(127, __th_4);
                    let __th_6 = xa_obj_wasm_i32_const(1, __th_5);
                    let __th_7 = xa_obj_wasm_else(__th_6);
                    let __th_8 = xa_obj_wasm_local_get(0, __th_7);
                    let __th_9 = xa_obj_wasm_op(167, __th_8);
                    let __th_10 = xa_obj_wasm_end(__th_9);
                    let __th_11 = xa_obj_wasm_i64_const(1, __th_10);
                    let __th_12 = xa_obj_wasm_i32_const((scr + 48), __th_11);
                    let __th_13 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_clock_time_get", mc), __th_12);
                    let __th_14 = xa_obj_wasm_if(126, __th_13);
                    let __th_15 = xa_obj_wasm_i64_const(-5, __th_14);
                    let __th_16 = xa_obj_wasm_else(__th_15);
                    let __th_17 = xa_obj_wasm_i32_const((scr + 48), __th_16);
                    let __th_18 = xa_obj_wasm_mem(41, 3, 0, __th_17);
                    xa_obj_wasm_end(__th_18)
                }
            ]
        } else {
            vec![
                None,
                {
                    let __th_1 = None;
                    let __th_2 = xa_obj_wasm_i32_const((scr + 48), __th_1);
                    let __th_3 = xa_obj_wasm_i32_const((scr + 48), __th_2);
                    let __th_4 = xa_obj_wasm_mem(41, 3, 0, __th_3);
                    let __th_5 = xa_obj_wasm_i64_const(1000, __th_4);
                    let __th_6 = xa_obj_wasm_op(124, __th_5);
                    let __th_7 = xa_obj_wasm_mem(55, 3, 0, __th_6);
                    let __th_8 = xa_obj_wasm_i32_const((scr + 48), __th_7);
                    xa_obj_wasm_mem(41, 3, 0, __th_8)
                }
            ]
        }
    } else if (nm == "rt_wasm_oob_trap") {
        vec![None, xa_be_wasm_fatal_stub_body("rt_wasm_msg_oob", xa_be_wasm_msg_oob().len(), mc)]
    } else if (nm == "rt_wasm_stack_trap") {
        vec![None, xa_be_wasm_fatal_stub_body("rt_wasm_msg_stk", xa_be_wasm_msg_stk().len(), mc)]
    } else if (nm == "rt_wasm_reset_state") {
        vec![vec![127], xa_be_wasm_reset_state_body(mc)]
    } else if (nm == "rt_wasm_restore_state") {
        vec![None, xa_be_wasm_restore_state_body(mc)]
    } else if (nm == "rt_wasm_host_return") {
        vec![vec![127], xa_be_wasm_host_return_body(mc)]
    } else {
        panic!("{}", concat("xa-be-wasm: no stub body for ", nm));
    }
}

/// Report a fatal runtime error from the static message at data label lbl (n bytes) without touching the shadow stack:
/// write it to stderr (also the last-error buffer of export-c callers), then leave through rt_wasm_host_exit (WASI
/// proc_exit in a standalone WASI module, else the exit tag that export-c wrappers and the entry point catch).
pub fn xa_be_wasm_fatal_stub_body(lbl: Val, n: Val, mc: Val) -> Val {
    let __th_1 = None;
    let __th_2 = xa_obj_wasm_i64_const(2, __th_1);
    let __th_3 = xa_be_wasm_addr64(lbl, 0, __th_2);
    let __th_4 = xa_obj_wasm_i64_const(n, __th_3);
    let __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_write", mc), __th_4);
    let __th_6 = xa_obj_wasm_drop(__th_5);
    let __th_7 = xa_obj_wasm_i64_const(1, __th_6);
    let __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_exit", mc), __th_7);
    xa_obj_wasm_unreachable(__th_8)
}

/// Unwind the with-arena depth to the i64 pushed by the reversed fragment tgt, calling rt_arena_unwind_to_depth only
/// when it differs from TC[65496].
pub fn xa_be_wasm_unwind_arena_to(tgt: Val, mc: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), __th_1);
    let __th_3 = xa_obj_wasm_mem(41, 3, 0, __th_2);
    let __th_4 = xa_be_wasm_acc_append(tgt, __th_3);
    let __th_5 = xa_obj_wasm_op(82, __th_4);
    let __th_6 = xa_obj_wasm_if(64, __th_5);
    let __th_7 = xa_be_wasm_acc_append(tgt, __th_6);
    let __th_8 = xa_obj_wasm_i64_const(1, __th_7);
    let __th_9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_arena_unwind_to_depth", mc), __th_8);
    xa_obj_wasm_end(__th_9)
}

/// Release FFI cleanup buffers down to the list head pushed by the reversed fragment tgt, calling rt_ffi_cleanup_unwind
/// only when it differs from TC[70064].
pub fn xa_be_wasm_unwind_ffi_to(tgt: Val, mc: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), __th_1);
    let __th_3 = xa_obj_wasm_mem(41, 3, 0, __th_2);
    let __th_4 = xa_be_wasm_acc_append(tgt, __th_3);
    let __th_5 = xa_obj_wasm_op(82, __th_4);
    let __th_6 = xa_obj_wasm_if(64, __th_5);
    let __th_7 = xa_be_wasm_acc_append(tgt, __th_6);
    let __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_cleanup_unwind", mc), __th_7);
    xa_obj_wasm_end(__th_8)
}

/// Store the i64 pushed by the reversed fragment tgt as the c-str scratch arena top (TC[70080]).
pub fn xa_be_wasm_set_cstr_top(tgt: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), __th_1);
    let __th_3 = xa_be_wasm_acc_append(tgt, __th_2);
    xa_obj_wasm_mem(55, 3, 0, __th_3)
}

/// Body of rt_wasm_restore_state(ssp fp ad fc cs ir): reinstate the activation state an export-c wrapper or the entry
/// point saved on entry, releasing the arenas and FFI buffers the activation left behind.
pub fn xa_be_wasm_restore_state_body(mc: Val) -> Val {
    let __th_1 = None;
    let __th_2 = xa_obj_wasm_local_get(0, __th_1);
    let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_2);
    let __th_4 = xa_obj_wasm_local_get(1, __th_3);
    let __th_5 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_4);
    let __th_6 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_local_get(2, None), mc, __th_5);
    let __th_7 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_local_get(3, None), mc, __th_6);
    let __th_8 = xa_be_wasm_set_cstr_top(xa_obj_wasm_local_get(4, None), __th_7);
    let __th_9 = xa_obj_wasm_local_get(5, __th_8);
    xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_9)
}

/// Body of rt_wasm_host_return: pop the host import record at $imp_rec once the import returned, restoring the caller's
/// $ssp, $fp and in-wasm flag and unwinding arena or FFI state a nested export left behind if the host caught its trap
/// (the import result stays on the caller's operand stack). $fp is back on the caller's live frame before the unwind
/// routines run (a collection they trigger walks that chain), and the record stays reserved until its fields are read.
pub fn xa_be_wasm_host_return_body(mc: Val) -> Val {
    let rec = xa_obj_wasm_local_get(0, None);
    let __th_1 = None;
    let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_1);
    let __th_3 = xa_obj_wasm_op(167, __th_2);
    let __th_4 = xa_obj_wasm_local_set(0, __th_3);
    let __th_5 = xa_obj_wasm_local_get(0, __th_4);
    let __th_6 = xa_obj_wasm_op(173, __th_5);
    let __th_7 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_6);
    let __th_8 = xa_obj_wasm_local_get(0, __th_7);
    let __th_9 = xa_obj_wasm_mem(41, 3, 8, __th_8);
    let __th_10 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_9);
    let __th_11 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_mem(41, 3, 16, rec), mc, __th_10);
    let __th_12 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_mem(41, 3, 24, rec), mc, __th_11);
    let __th_13 = xa_be_wasm_set_cstr_top(xa_obj_wasm_mem(41, 3, 32, rec), __th_12);
    let __th_14 = xa_obj_wasm_local_get(0, __th_13);
    let __th_15 = xa_obj_wasm_mem(41, 3, 40, __th_14);
    let __th_16 = xa_obj_wasm_op(167, __th_15);
    let __th_17 = xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_16);
    let __th_18 = xa_obj_wasm_local_get(0, __th_17);
    let __th_19 = xa_obj_wasm_mem(41, 3, 0, __th_18);
    let __th_20 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_19);
    let __th_21 = xa_obj_wasm_local_get(0, __th_20);
    let __th_22 = xa_obj_wasm_op(173, __th_21);
    let __th_23 = xa_obj_wasm_i64_const(xa_be_wasm_host_rec_size(), __th_22);
    let __th_24 = xa_obj_wasm_op(124, __th_23);
    xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_24)
}

/// Body of rt_wasm_reset_state, run when a host entry finds the in-wasm flag still set (an uncatchable trap killed the
/// previous activation): with no suspended host import return to the idle baseline, else roll back to the innermost
/// import record, whose caller may still be live. Clears the flag.
pub fn xa_be_wasm_reset_state_body(mc: Val) -> Val {
    let rec = xa_obj_wasm_local_get(0, None);
    let zero = xa_obj_wasm_i64_const(0, None);
    let __th_1 = None;
    let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_1);
    let __th_3 = xa_obj_wasm_op(80, __th_2);
    let __th_4 = xa_obj_wasm_if(64, __th_3);
    let __th_5 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), __th_4);
    let __th_6 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_5);
    let __th_7 = xa_obj_wasm_i64_const(0, __th_6);
    let __th_8 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_7);
    let __th_9 = xa_be_wasm_unwind_arena_to(zero, mc, __th_8);
    let __th_10 = xa_be_wasm_unwind_ffi_to(zero, mc, __th_9);
    let __th_11 = xa_be_wasm_set_cstr_top(zero, __th_10);
    let __th_12 = xa_obj_wasm_else(__th_11);
    let __th_13 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_12);
    let __th_14 = xa_obj_wasm_op(167, __th_13);
    let __th_15 = xa_obj_wasm_local_set(0, __th_14);
    let __th_16 = xa_obj_wasm_local_get(0, __th_15);
    let __th_17 = xa_obj_wasm_op(173, __th_16);
    let __th_18 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_17);
    let __th_19 = xa_obj_wasm_local_get(0, __th_18);
    let __th_20 = xa_obj_wasm_mem(41, 3, 8, __th_19);
    let __th_21 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_20);
    let __th_22 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_mem(41, 3, 16, rec), mc, __th_21);
    let __th_23 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_mem(41, 3, 24, rec), mc, __th_22);
    let __th_24 = xa_be_wasm_set_cstr_top(xa_obj_wasm_mem(41, 3, 32, rec), __th_23);
    let __th_25 = xa_obj_wasm_end(__th_24);
    let __th_26 = xa_obj_wasm_i32_const(0, __th_25);
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_26)
}

/// Root a variadic tail handoff before calling code that can allocate or enter another closure.
pub fn xa_be_wasm_thunk_var(info: Val, rvt: Val, mc: Val, acc: Val) -> Val {
    let fx = xa_be_wasm_gen_fx(3, 1024);
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_get(1, __th_1);
    let __th_3 = xa_be_wasm_addr32("rt_wasm_tail_argv", 0, __th_2);
    let __th_4 = xa_obj_wasm_op(70, __th_3);
    let __th_5 = xa_obj_wasm_if((if rvt.is_none() { 64 } else { rvt }), __th_4);
    let __th_6 = xa_be_wasm_pro(fx, mc, __th_5);
    let __th_7 = xa_obj_wasm_local_get(fx.get("tsb"), __th_6);
    let __th_8 = xa_obj_wasm_local_get(1, __th_7);
    let __th_9 = xa_obj_wasm_local_get(2, __th_8);
    let __th_10 = xa_obj_wasm_i32_const(3, __th_9);
    let __th_11 = xa_obj_wasm_op(116, __th_10);
    let __th_12 = xa_obj_wasm_memory_copy(__th_11);
    let __th_13 = xa_obj_wasm_local_get(2, __th_12);
    let __th_14 = xa_obj_wasm_op(173, __th_13);
    let __th_15 = xa_obj_wasm_local_get(fx.get("tsb"), __th_14);
    let __th_16 = xa_obj_wasm_op(173, __th_15);
    let __th_17 = xa_obj_wasm_call(nth(0, info), __th_16);
    let __th_18 = xa_be_wasm_epi(fx, __th_17);
    let __th_19 = xa_obj_wasm_else(__th_18);
    let __th_20 = xa_obj_wasm_local_get(2, __th_19);
    let __th_21 = xa_obj_wasm_op(173, __th_20);
    let __th_22 = xa_obj_wasm_local_get(1, __th_21);
    let __th_23 = xa_obj_wasm_op(173, __th_22);
    let __th_24 = xa_obj_wasm_call(nth(0, info), __th_23);
    xa_obj_wasm_end(__th_24)
}

/// Build the closure-entry thunk (env i64, argv i32, argc i32) -> i64 for callable `nm`.
pub fn xa_be_wasm_thunk_body(nm: Val, mc: Val) -> Val {
    let info = xa_be_wasm_fn_info(nm, mc);
    let ptys = nth(1, info);
    let n = xa_list_len(ptys);
    let rvt = xa_be_wasm_info_rvt(info);
    if al_truthy(xa_be_wasm_variadic_p(nm, mc)) {
        let a = {
            let __th_1 = None;
            let __th_2 = xa_obj_wasm_local_get(0, __th_1);
            let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_clo(), __th_2);
            xa_be_wasm_thunk_var(info, rvt, mc, __th_3)
        };
        xa_be_wasm_thunk_ret(rvt, a)
    } else {
        let a0 = {
            let __th_1 = None;
            let __th_2 = xa_obj_wasm_local_get(2, __th_1);
            let __th_3 = xa_obj_wasm_i32_const(n, __th_2);
            let __th_4 = xa_obj_wasm_op(71, __th_3);
            let __th_5 = xa_obj_wasm_if(64, __th_4);
            let __th_6 = xa_obj_wasm_local_get(0, __th_5);
            let __th_7 = xa_obj_wasm_local_get(2, __th_6);
            let __th_8 = xa_obj_wasm_op(173, __th_7);
            let __th_9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_arity_clo", mc), __th_8);
            let __th_10 = xa_obj_wasm_unreachable(__th_9);
            let __th_11 = xa_obj_wasm_end(__th_10);
            let __th_12 = xa_obj_wasm_local_get(0, __th_11);
            xa_obj_wasm_global_set(xa_be_wasm_g_clo(), __th_12)
        };
        let a1 = xa_be_wasm_thunk_args(ptys, 0, a0);
        if ((!rvt.is_none()) && (rvt == 126)) {
            xa_obj_wasm_return_call(nth(0, info), a1)
        } else {
            xa_be_wasm_thunk_ret(rvt, xa_obj_wasm_call(nth(0, info), a1))
        }
    }
}

/// Load thunk arguments argv[i] converted to the callee's parameter valtypes.
pub fn xa_be_wasm_thunk_args(ptys: Val, i: Val, acc: Val) -> Val {
    if ptys.is_none() {
        acc
    } else {
        xa_be_wasm_thunk_args(tail(ptys), al_wrap((i + 1)), xa_be_wasm_conv(126, xa_be_wasm_vt(head(ptys)), xa_obj_wasm_mem(41, 3, al_wrap((8 * i)), xa_obj_wasm_local_get(1, acc))))
    }
}

/// Convert a thunk callee's primary result to the uniform i64 result.
pub fn xa_be_wasm_thunk_ret(rvt: Val, acc: Val) -> Val {
    if rvt.is_none() {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_i32_const(1, __th_1);
        let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2);
        xa_obj_wasm_i64_const(7, __th_3)
    } else {
        xa_be_wasm_conv(rvt, 126, acc)
    }
}

/// The exchange starts at 4 MiB and grows from the linear-memory tail shared with mmap. The 256 MiB
/// instance limit includes runtime/heap, static data, and headers. Hosts must refresh views after growth.
/// Allocate contiguous, non-moving FFI blocks and return 0 if no range can satisfy a request.
pub fn xa_be_wasm_rt_ffi_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_wasm_ffi_take",
            vec![
                vec![sym("h"), sym("i64")],
                vec![sym("sz"), sym("i64")],
                vec![sym("avail"), sym("i64")],
                vec![sym("link"), sym("i64")],
                vec![sym("next"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("avail"), sym("sz")],
                vec![
                    sym("let"),
                    vec![vec![sym("rem"), sym("i64"), vec![sym("+"), sym("h"), sym("sz")]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rem")], 0, sym("next")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("rem")],
                        8,
                        vec![sym("-"), sym("avail"), sym("sz")]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("link")], 0, sym("rem")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("link")], 0, sym("next")]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 8, vec![sym("or"), sym("sz"), 1]],
            vec![sym("ret"), vec![sym("+"), sym("h"), 16]]
        ],
        vec![
            sym("routine"),
            "rt_wasm_ffi_grow",
            vec![vec![sym("sz"), sym("i64")], vec![sym("last"), sym("i64")], vec![sym("last-link"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("head"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_ffi_free_head"]],
                    vec![sym("extent-cell"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_ffi_extent"]],
                    vec![
                        sym("extent"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("extent-cell")], 0]
                    ],
                    vec![sym("end"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("extent")], 8]],
                    vec![sym("mm"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_mm_brk"]],
                    vec![sym("brk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("mm")], 0]],
                    vec![sym("h"), sym("i64"), vec![sym("+"), sym("brk"), 16]],
                    vec![sym("link"), sym("i64"), sym("last")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("brk"), sym("end")],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("h"), sym("brk")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("last"), sym("head")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("+"), sym("last"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 8]],
                                    sym("brk")
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("h"), sym("last")],
                                    vec![sym("set!"), sym("link"), sym("last-link")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("need"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("h"), sym("sz"), 65535], -65536]],
                        vec![sym("top"), sym("i64"), vec![sym("shl"), vec![sym("call"), "rt_wasm_memory_size"], 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("need"), sym("top")],
                        vec![
                            sym("if"),
                            vec![
                                sym("<"),
                                vec![
                                    sym("call"),
                                    "rt_wasm_memory_grow",
                                    vec![sym("shr"), vec![sym("-"), sym("need"), sym("top")], 16]
                                ],
                                0
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("brk"), sym("end")],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("brk")], 0, sym("extent")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("extent-cell")], 0, sym("brk")],
                            vec![sym("set!"), sym("extent"), sym("brk")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("extent")], 8, sym("need")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mm")], 0, sym("need")],
                    vec![
                        sym("ret"),
                        vec![
                            sym("call"),
                            "rt_wasm_ffi_take",
                            sym("h"),
                            sym("sz"),
                            vec![sym("-"), sym("need"), sym("h")],
                            sym("link"),
                            0
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_ffi_alloc",
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("set!"), sym("n"), 16]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sz"), sym("i64"), vec![sym("+"), vec![sym("and"), vec![sym("+"), sym("n"), 15], -16], 16]],
                    vec![sym("prev"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_ffi_free_head"]],
                    vec![sym("prev-link"), sym("i64"), sym("prev")],
                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("csz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("csz"), sym("sz")],
                            vec![
                                sym("ret"),
                                vec![sym("call"), "rt_wasm_ffi_take", sym("cur"), sym("sz"), sym("csz"), sym("prev"), sym("nxt")]
                            ]
                        ],
                        vec![sym("set!"), sym("prev-link"), sym("prev")],
                        vec![sym("set!"), sym("prev"), sym("cur")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("ret"), vec![sym("call"), "rt_wasm_ffi_grow", sym("sz"), sym("prev"), sym("prev-link")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_ffi_free",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("base"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_ffi_base"]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u<"), sym("p"), vec![sym("+"), sym("base"), 32]],
                        vec![sym("!="), vec![sym("and"), sym("p"), 15], 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("set!"), sym("n"), 16]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("h"), sym("i64"), vec![sym("-"), sym("p"), 16]],
                        vec![sym("sz"), sym("i64"), vec![sym("+"), vec![sym("and"), vec![sym("+"), sym("n"), 15], -16], 16]],
                        vec![sym("end"), sym("i64"), vec![sym("+"), sym("h"), sym("sz")]],
                        vec![
                            sym("extent"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_wasm_ffi_extent"]], 0]
                        ],
                        vec![sym("head"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_ffi_free_head"]],
                        vec![sym("prev"), sym("i64"), sym("head")],
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("head")], 0]],
                        vec![sym("left-sz"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("extent"), 0],
                            vec![sym("u<"), sym("h"), vec![sym("+"), sym("extent"), 16]]
                        ],
                        vec![
                            sym("set!"),
                            sym("extent"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("extent")], 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("extent"), 0], vec![sym("ret")]],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("end"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("extent")], 8]],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 8],
                            vec![sym("or"), sym("sz"), 1]
                        ],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("h")]],
                        vec![sym("set!"), sym("prev"), sym("cur")],
                        vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u>"), sym("end"), sym("cur")]],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("prev"), sym("head")],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("left-sz"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 8]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), vec![sym("+"), sym("prev"), sym("left-sz")], sym("h")],
                                vec![sym("ret")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("end"), sym("cur")],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("sz"),
                                vec![sym("+"), sym("sz"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                            ],
                            vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("prev"), sym("head")],
                            vec![sym("=="), vec![sym("+"), sym("prev"), sym("left-sz")], sym("h")]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 8, 0],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("prev")],
                                8,
                                vec![sym("+"), sym("left-sz"), sym("sz")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("cur")]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 8, sym("sz")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 0, sym("cur")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("h")]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ]
    ]
}

/// A minimal framed function context for generated code with np params and n GC slots.
pub fn xa_be_wasm_gen_fx(np: Val, n: Val) -> Val {
    let __th_1 = HashMap::new();
    let __th_2 = xa_be_wasm_mput("name", "__wasm_gen", __th_1);
    let __th_3 = xa_be_wasm_mput("loc", HashMap::new(), __th_2);
    let __th_4 = xa_be_wasm_mput("lvt", HashMap::new(), __th_3);
    let __th_5 = xa_be_wasm_mput("ta", np, __th_4);
    let __th_6 = xa_be_wasm_mput("tb", al_wrap((np + 1)), __th_5);
    let __th_7 = xa_be_wasm_mput("tc", al_wrap((np + 2)), __th_6);
    let __th_8 = xa_be_wasm_mput("tf", al_wrap((np + 3)), __th_7);
    let __th_9 = xa_be_wasm_mput("tf2", al_wrap((np + 4)), __th_8);
    let __th_10 = xa_be_wasm_mput("tg", al_wrap((np + 5)), __th_9);
    let __th_11 = xa_be_wasm_mput("tg2", al_wrap((np + 6)), __th_10);
    let __th_12 = xa_be_wasm_mput("ti", al_wrap((np + 7)), __th_11);
    let __th_13 = xa_be_wasm_mput("ti2", al_wrap((np + 8)), __th_12);
    let __th_14 = xa_be_wasm_mput("tpc", al_wrap((np + 9)), __th_13);
    let __th_15 = xa_be_wasm_mput("tsb", al_wrap((np + 10)), __th_14);
    let __th_16 = xa_be_wasm_mput("tlow", al_wrap((np + 11)), __th_15);
    let __th_17 = xa_be_wasm_mput("tprev", al_wrap((np + 12)), __th_16);
    let __th_18 = xa_be_wasm_mput("slots", HashMap::new(), __th_17);
    let __th_19 = xa_be_wasm_mput("K", n, __th_18);
    let __th_20 = xa_be_wasm_mput("S", 0, __th_19);
    let __th_21 = xa_be_wasm_mput("N", n, __th_20);
    let __th_22 = xa_be_wasm_mput("R", 0, __th_21);
    let __th_23 = xa_be_wasm_mput("framed", true, __th_22);
    xa_be_wasm_mput("res", None, __th_23)
}

/// Local valtypes of a generated function context (the 13 standard temps).
pub fn xa_be_wasm_gen_locals() -> Val {
    vec![126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126]
}

/// Push frame slot k's value.
pub fn xa_be_wasm_slot_get(k: Val, fx: Val, acc: Val) -> Val {
    xa_obj_wasm_mem(41, 3, al_wrap((8 * k)), xa_obj_wasm_local_get(fx.get("tsb"), acc))
}

/// Store the i64 produced by `push-rev` (a reversed fragment) into frame slot k.
pub fn xa_be_wasm_slot_put(k: Val, push_rev: Val, fx: Val, acc: Val) -> Val {
    xa_obj_wasm_mem(
        55,
        3,
        al_wrap((8 * k)),
        xa_be_wasm_acc_append(push_rev, xa_obj_wasm_local_get(fx.get("tsb"), acc))
    )
}

/// Pre-intern every symbol, BigInt and string a quoted literal mentions (so startup init sees final tables).
pub fn xa_be_wasm_q_intern(qv: Val, mc: Val) -> Val {
    if qv.is_none() {
        mc
    } else if symbolp(qv) {
        if (string_downcase(qv.to_string()) == "t") {
            mc
        } else {
            map_put(mc, "cmod", tail(xa_cmod_intern_sym(string_downcase(qv.to_string()), mc.get("cmod"))))
        }
    } else if (numberp(qv) && (!f64p(qv)) && (!al_truthy(xa_be_a64_fixnum_fits(qv)))) {
        map_put(mc, "cmod", tail(xa_cmod_intern_big(number_to_string(qv), mc.get("cmod"))))
    } else if pairp(qv) {
        xa_be_wasm_q_intern_list(qv, mc)
    } else {
        mc
    }
}

/// Pre-intern each element of a quoted list spine (and its dotted tail).
pub fn xa_be_wasm_q_intern_list(xs: Val, mc: Val) -> Val {
    if xs.is_none() {
        mc
    } else if pairp(xs) {
        xa_be_wasm_q_intern_list(tail(xs), xa_be_wasm_q_intern(head(xs), mc))
    } else {
        xa_be_wasm_q_intern(xs, mc)
    }
}

/// Pre-intern all quotes of the cmod.
pub fn xa_be_wasm_q_intern_all(quos: Val, mc: Val) -> Val {
    if quos.is_none() {
        mc
    } else {
        xa_be_wasm_q_intern_all(tail(quos), xa_be_wasm_q_intern(tail(head(quos)), mc))
    }
}

/// Schedule reversed list elements without consuming one shadow slot per spine node.
pub fn xa_be_wasm_q_pairs(elems: Val, d: Val, tasks: Val) -> Val {
    if elems.is_none() {
        tasks
    } else {
        xa_be_wasm_q_pairs(tail(elems), d, cons(vec![sym("visit"), al_wrap((d + 1)), head(elems)], cons(vec![sym("pair"), d, None], tasks)))
    }
}

/// Schedule vector elements into consecutive, GC-visible shadow slots.
pub fn xa_be_wasm_q_vector(rev: Val, k: Val, tasks: Val) -> Val {
    if rev.is_none() {
        tasks
    } else {
        xa_be_wasm_q_vector(tail(rev), al_wrap((k - 1)), cons(vec![sym("visit"), k, head(rev)], tasks))
    }
}

/// Emit an atomic quote value; compound values are handled by the worklist.
pub fn xa_be_wasm_q_atom(qv: Val, mc: Val) -> Val {
    if qv.is_none() {
        cons(xa_obj_wasm_i64_const(7, None), mc)
    } else if stringp(qv) {
        xa_be_wasm_str_const(qv, mc, None)
    } else if symbolp(qv) {
        xa_be_wasm_sym_const(qv.to_string(), mc, None)
    } else if f64p(qv) {
        xa_be_wasm_static_f64_box(xa_be_a64_f64_to_bits(qv), mc, None)
    } else if numberp(qv) {
        xa_be_wasm_int_val(qv, mc, None)
    } else {
        panic!("{}", concat("unsupported on wasm32: quoted literal ", format_sexp(qv)));
    }
}

/// Construct quote objects in postorder, leaving every intermediate rooted across calls.
pub fn xa_be_wasm_q_work(tasks: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if tasks.is_none() {
        cons(acc, mc)
    } else {
        let op = nth(0, head(tasks));
        let d = nth(1, head(tasks));
        let rest = tail(tasks);
        let qv = nth(2, head(tasks));
        if al_eq(op, sym("pair")) {
            let call = {
                let __th_1 = None;
                let __th_2 = xa_be_wasm_slot_get(al_wrap((d + 1)), fx, __th_1);
                let __th_3 = xa_be_wasm_slot_get(d, fx, __th_2);
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_b_cons", mc), __th_3)
            };
            xa_be_wasm_q_work(rest, fx, mc, xa_be_wasm_slot_put(d, call, fx, acc))
        } else if al_eq(op, sym("map")) {
            let call = xa_obj_wasm_call(
                xa_be_wasm_fidx("rt_b_map_from_pairs", mc),
                xa_be_wasm_slot_get(al_wrap((d + 1)), fx, None)
            );
            xa_be_wasm_q_work(rest, fx, mc, xa_be_wasm_slot_put(d, call, fx, acc))
        } else if al_eq(op, sym("vec")) {
            let call = {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_i64_const(qv, __th_1);
                let __th_3 = xa_obj_wasm_local_get(fx.get("tsb"), __th_2);
                let __th_4 = xa_obj_wasm_i32_const(al_wrap((8 * al_wrap((d + 1)))), __th_3);
                let __th_5 = xa_obj_wasm_op(106, __th_4);
                let __th_6 = xa_obj_wasm_op(173, __th_5);
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_b_vec", mc), __th_6)
            };
            xa_be_wasm_q_work(rest, fx, mc, xa_be_wasm_slot_put(d, call, fx, acc))
        } else if (d >= fx.get("N")) {
            panic!("{}", "unsupported on wasm32: quoted literal exceeds startup shadow slots");
        } else if (pairp(qv) && al_eq(head(qv), sym("__xa_vec_lit"))) {
            let n = xa_list_len(tail(qv));
            if (al_wrap((d + n)) >= fx.get("N")) {
                panic!("{}", "unsupported on wasm32: quoted vector exceeds startup shadow slots");
            } else {
                xa_be_wasm_q_work(xa_be_wasm_q_vector(reverse(tail(qv)), al_wrap((d + n)), cons(vec![sym("vec"), d, n], rest)), fx, mc, acc)
            }
        } else if (pairp(qv) && al_eq(head(qv), sym("__xa_map_lit"))) {
            xa_be_wasm_q_work(cons(vec![sym("visit"), al_wrap((d + 1)), tail(qv)], cons(vec![sym("map"), d, None], rest)), fx, mc, acc)
        } else if pairp(qv) {
            let sp = xa_qpair_split(qv, None);
            xa_be_wasm_q_work(cons(vec![sym("visit"), d, tail(sp)], xa_be_wasm_q_pairs(reverse(head(sp)), d, rest)), fx, mc, acc)
        } else {
            let r = xa_be_wasm_q_atom(qv, mc);
            xa_be_wasm_q_work(rest, fx, tail(r), xa_be_wasm_slot_put(d, head(r), fx, acc))
        }
    }
}

/// Build a quoted value into one slot, using higher slots as rooted scratch.
pub fn xa_be_wasm_qbuild(qv: Val, d: Val, fx: Val, mc: Val, acc: Val) -> Val {
    xa_be_wasm_q_work(vec![vec![sym("visit"), d, qv]], fx, mc, acc)
}

/// Emit symbol interning for every module symbol (xsym_N = rt_intern_buf(xsymn_N, len)).
pub fn xa_be_wasm_init_syms(symord: Val, mc: Val, acc: Val) -> Val {
    if symord.is_none() {
        acc
    } else {
        let ent = head(symord);
        let cm = mc.get("cmod");
        let slbl = xa_obj_sym("xsym_", head(ent), cm);
        let nlbl = xa_obj_sym("xsymn_", head(ent), cm);
        xa_be_wasm_init_syms(tail(symord), mc, {
            let __th_1 = acc;
            let __th_2 = xa_be_wasm_addr32(slbl, 0, __th_1);
            let __th_3 = xa_be_wasm_addr64(nlbl, 0, __th_2);
            let __th_4 = xa_obj_wasm_i64_const(tail(ent).len(), __th_3);
            let __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_intern_buf", mc), __th_4);
            xa_obj_wasm_mem(55, 3, 0, __th_5)
        })
    }
}

/// Emit BigInt literal parsing (xbig_N = rt_cstr_to_num(xbign_N, len)).
pub fn xa_be_wasm_init_bigs(bigord: Val, mc: Val, acc: Val) -> Val {
    if bigord.is_none() {
        acc
    } else {
        let ent = head(bigord);
        let cm = mc.get("cmod");
        let blbl = xa_obj_sym("xbig_", head(ent), cm);
        let nlbl = xa_obj_sym("xbign_", head(ent), cm);
        xa_be_wasm_init_bigs(tail(bigord), mc, {
            let __th_1 = acc;
            let __th_2 = xa_be_wasm_addr32(blbl, 0, __th_1);
            let __th_3 = xa_be_wasm_addr64(nlbl, 0, __th_2);
            let __th_4 = xa_obj_wasm_i64_const(tail(ent).len(), __th_3);
            let __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_cstr_to_num", mc), __th_4);
            xa_obj_wasm_mem(55, 3, 0, __th_5)
        })
    }
}

/// Emit construction of every quoted aggregate into its xq_N slot.
pub fn xa_be_wasm_init_quotes(quos: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if quos.is_none() {
        cons(acc, mc)
    } else {
        let ent = head(quos);
        let r = xa_be_wasm_qbuild(tail(ent), 0, fx, mc, acc);
        let lbl = xa_obj_sym("xq_", head(ent), tail(r).get("cmod"));
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_be_wasm_addr32(lbl, 0, __th_1);
            let __th_3 = xa_be_wasm_slot_get(0, fx, __th_2);
            xa_obj_wasm_mem(55, 3, 0, __th_3)
        };
        xa_be_wasm_init_quotes(tail(quos), fx, tail(r), a1)
    }
}

/// Generate xa_init_program: symbols, BigInts, quotes, then top-level forms. Returns (record . mc).
pub fn xa_be_wasm_gen_init_program(top_fn: Val, mc0: Val) -> Val {
    let mc = xa_be_wasm_q_intern_all(xa_cmod_xcmquos(mc0.get("cmod")), mc0);
    let cm = mc.get("cmod");
    let fx = xa_be_wasm_gen_fx(0, 256);
    let a0 = xa_be_wasm_pro(fx, mc, None);
    let a1 = xa_be_wasm_init_syms(reverse(xa_cmod_xcmsymord(cm)), mc, a0);
    let a2 = xa_be_wasm_init_bigs(reverse(xa_cmod_xcmbigord(cm)), mc, a1);
    let r3 = xa_be_wasm_init_quotes(reverse(xa_cmod_xcmquos(cm)), fx, mc, a2);
    let mc3 = tail(r3);
    let has_top = (
        (!xa_cmod_xcmtops(mc3.get("cmod")).is_none()) &&
        (!(xa_be_wasm_fn_info(top_fn, mc3)).is_none())
    );
    let a4 = if al_truthy(has_top) {
        {
            let a = xa_obj_wasm_call(xa_be_wasm_fidx(top_fn, mc3), head(r3));
            if (xa_be_wasm_info_rvt(xa_be_wasm_fn_info(top_fn, mc3))).is_none() {
                a
            } else {
                xa_obj_wasm_drop(a)
            }
        }
    } else {
        head(r3)
    };
    let a5 = xa_be_wasm_epi(fx, a4);
    cons(vec!["xa_init_program", None, None, xa_be_wasm_gen_locals(), a5], mc3)
}

/// Generate the one-time runtime initializer (TC, shadow stack, heap via rt_init_main_tc with the --gc-size nursery
/// recorded in mc, program init).
pub fn xa_be_wasm_gen_rt_init(mc: Val) -> Val {
    let tc = xa_be_wasm_tc_base();
    let a = {
        let __th_1 = None;
        let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_inited(), __th_1);
        let __th_3 = xa_obj_wasm_i32_const(2, __th_2);
        let __th_4 = xa_obj_wasm_op(70, __th_3);
        let __th_5 = xa_obj_wasm_if(64, __th_4);
        let __th_6 = xa_obj_wasm_return(__th_5);
        let __th_7 = xa_obj_wasm_end(__th_6);
        let __th_8 = xa_obj_wasm_global_get(xa_be_wasm_g_inited(), __th_7);
        let __th_9 = xa_obj_wasm_if(64, __th_8);
        let __th_10 = xa_obj_wasm_throw(xa_be_wasm_exit_tag(), __th_9);
        let __th_11 = xa_obj_wasm_end(__th_10);
        let __th_12 = xa_obj_wasm_i32_const(1, __th_11);
        let __th_13 = xa_obj_wasm_global_set(xa_be_wasm_g_inited(), __th_12);
        let __th_14 = xa_obj_wasm_try(64, __th_13);
        let __th_15 = xa_obj_wasm_i32_const(tc, __th_14);
        let __th_16 = xa_obj_wasm_i64_const(tc, __th_15);
        let __th_17 = xa_obj_wasm_mem(55, 3, 0, __th_16);
        let __th_18 = xa_obj_wasm_i32_const((tc + 504), __th_17);
        let __th_19 = xa_obj_wasm_i64_const(266240, __th_18);
        let __th_20 = xa_obj_wasm_mem(55, 3, 0, __th_19);
        let __th_21 = xa_be_wasm_addr32("rt_wasm_mm_brk", 0, __th_20);
        let __th_22 = xa_be_wasm_addr64("rt_wasm_mmap_base", 0, __th_21);
        let __th_23 = xa_obj_wasm_mem(55, 3, 0, __th_22);
        let __th_24 = xa_be_wasm_addr32("rt_wasm_ffi_extent", 0, __th_23);
        let __th_25 = xa_be_wasm_addr64("rt_wasm_ffi_base", 0, __th_24);
        let __th_26 = xa_obj_wasm_mem(55, 3, 0, __th_25);
        let __th_27 = xa_be_wasm_addr32("rt_wasm_ffi_base", 0, __th_26);
        let __th_28 = xa_be_wasm_addr64("rt_wasm_ffi_limit", 0, __th_27);
        let __th_29 = xa_obj_wasm_mem(55, 3, 8, __th_28);
        let __th_30 = xa_be_wasm_addr32("rt_wasm_ffi_free_head", 0, __th_29);
        let __th_31 = xa_be_wasm_addr64("rt_wasm_ffi_base", 16, __th_30);
        let __th_32 = xa_obj_wasm_mem(55, 3, 0, __th_31);
        let __th_33 = xa_be_wasm_addr32("rt_wasm_ffi_base", 16, __th_32);
        let __th_34 = xa_obj_wasm_i64_const((xa_be_wasm_ffi_size() - 16), __th_33);
        let __th_35 = xa_obj_wasm_mem(55, 3, 8, __th_34);
        let __th_36 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), __th_35);
        let __th_37 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_36);
        let __th_38 = xa_obj_wasm_i64_const(0, __th_37);
        let __th_39 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_38);
        let __th_40 = xa_obj_wasm_i64_const(0, __th_39);
        let __th_41 = xa_obj_wasm_i64_const(0, __th_40);
        let __th_42 = xa_obj_wasm_i64_const(xa_be_wasm_mg(mc, "nursery"), __th_41);
        let __th_43 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_main_tc", mc), __th_42);
        let __th_44 = xa_obj_wasm_call(xa_be_wasm_fidx("xa_init_program", mc), __th_43);
        let __th_45 = xa_obj_wasm_i32_const(2, __th_44);
        let __th_46 = xa_obj_wasm_global_set(xa_be_wasm_g_inited(), __th_45);
        let __th_47 = xa_obj_wasm_catch_all(__th_46);
        let __th_48 = xa_obj_wasm_i32_const(-1, __th_47);
        let __th_49 = xa_obj_wasm_global_set(xa_be_wasm_g_inited(), __th_48);
        let __th_50 = xa_obj_wasm_rethrow(0, __th_49);
        xa_obj_wasm_end(__th_50)
    };
    vec!["__wasm_rt_init", None, None, None, a]
}

/// Enter wasm from the host: when the in-wasm flag is still set, an uncatchable trap killed the previous activation, so
/// rt_wasm_reset_state recovers its shadow stack, arenas and FFI buffers first; then mark wasm code as running.
pub fn xa_be_wasm_enter(mc: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_act(), __th_1);
    let __th_3 = xa_obj_wasm_if(64, __th_2);
    let __th_4 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_reset_state", mc), __th_3);
    let __th_5 = xa_obj_wasm_end(__th_4);
    let __th_6 = xa_obj_wasm_i32_const(1, __th_5);
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_6)
}

/// Leave wasm for the host: clear the in-wasm flag.
pub fn xa_be_wasm_leave(acc: Val) -> Val {
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), xa_obj_wasm_i32_const(0, acc))
}

/// Save the activation state into six i64 locals from sv: $ssp, $fp, the with-arena depth, the FFI cleanup list head,
/// the c-str scratch top and the host import record ($imp_rec).
pub fn xa_be_wasm_save_state(sv: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), __th_1);
    let __th_3 = xa_obj_wasm_local_set(sv, __th_2);
    let __th_4 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), __th_3);
    let __th_5 = xa_obj_wasm_local_set(al_wrap((sv + 1)), __th_4);
    let __th_6 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), __th_5);
    let __th_7 = xa_obj_wasm_mem(41, 3, 0, __th_6);
    let __th_8 = xa_obj_wasm_local_set(al_wrap((sv + 2)), __th_7);
    let __th_9 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), __th_8);
    let __th_10 = xa_obj_wasm_mem(41, 3, 0, __th_9);
    let __th_11 = xa_obj_wasm_local_set(al_wrap((sv + 3)), __th_10);
    let __th_12 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), __th_11);
    let __th_13 = xa_obj_wasm_mem(41, 3, 0, __th_12);
    let __th_14 = xa_obj_wasm_local_set(al_wrap((sv + 4)), __th_13);
    let __th_15 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_14);
    xa_obj_wasm_local_set(al_wrap((sv + 5)), __th_15)
}

/// Restore the state xa-be-wasm-save-state stored at sv (stack-neutral, so a pending result stays on the stack).
pub fn xa_be_wasm_restore_state(sv: Val, mc: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_get(sv, __th_1);
    let __th_3 = xa_obj_wasm_local_get(al_wrap((sv + 1)), __th_2);
    let __th_4 = xa_obj_wasm_local_get(al_wrap((sv + 2)), __th_3);
    let __th_5 = xa_obj_wasm_local_get(al_wrap((sv + 3)), __th_4);
    let __th_6 = xa_obj_wasm_local_get(al_wrap((sv + 4)), __th_5);
    let __th_7 = xa_obj_wasm_local_get(al_wrap((sv + 5)), __th_6);
    xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_restore_state", mc), __th_7)
}

/// Wasm valtypes of the six saved-state locals of an export-c wrapper or the entry point.
pub fn xa_be_wasm_state_locals() -> Val {
    vec![126, 126, 126, 126, 126, 126]
}

/// Generate the standalone entry: init + entry function, exit code from a fixnum result, exit-tag catch. Like an
/// export-c wrapper it follows the activation protocol, so exports called later start from clean state even after
/// the program exited through the exit tag, a host exception (catch_all) or an uncatchable trap.
pub fn xa_be_wasm_gen_main(entry: Val, mc: Val) -> Val {
    let scr = xa_be_wasm_scratch();
    let wasi = mc.get("wasi");
    let sv = (if al_truthy(wasi) { 2 } else { 1 });
    let einfo = (if entry.is_none() { None } else { xa_be_wasm_fn_info(entry, mc) });
    let _ = if (pairp(einfo) && pairp(nth(1, einfo))) {
        panic!("{}", concat("unsupported on wasm32: entry function requires arguments: ", entry))
    } else {
        true
    };
    let call_entry = (if einfo.is_none() { xa_obj_wasm_i64_const(7, None) } else { (if xa_be_wasm_info_rvt(einfo).is_none() { xa_obj_wasm_i64_const(7, xa_obj_wasm_call(nth(0, einfo), None)) } else { xa_be_wasm_conv(xa_be_wasm_info_rvt(einfo), 126, xa_obj_wasm_call(nth(0, einfo), None)) }) });
    let a0 = {
        let __th_1 = None;
        let __th_2 = xa_be_wasm_enter(mc, __th_1);
        let __th_3 = xa_be_wasm_save_state(sv, __th_2);
        let __th_4 = xa_obj_wasm_try(127, __th_3);
        let __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_rt_init", mc), __th_4);
        let __th_6 = xa_be_wasm_acc_append(call_entry, __th_5);
        let __th_7 = xa_obj_wasm_local_tee(0, __th_6);
        let __th_8 = xa_obj_wasm_i64_const(7, __th_7);
        let __th_9 = xa_obj_wasm_op(131, __th_8);
        let __th_10 = xa_obj_wasm_op(80, __th_9);
        let __th_11 = xa_obj_wasm_if(127, __th_10);
        let __th_12 = xa_obj_wasm_local_get(0, __th_11);
        let __th_13 = xa_obj_wasm_i64_const(3, __th_12);
        let __th_14 = xa_obj_wasm_op(135, __th_13);
        let __th_15 = xa_obj_wasm_op(167, __th_14);
        let __th_16 = xa_obj_wasm_else(__th_15);
        let __th_17 = xa_obj_wasm_i32_const(0, __th_16);
        let __th_18 = xa_obj_wasm_end(__th_17);
        let __th_19 = xa_obj_wasm_catch(xa_be_wasm_exit_tag(), __th_18);
        let __th_20 = xa_obj_wasm_i32_const((scr + 8), __th_19);
        let __th_21 = xa_obj_wasm_mem(40, 2, 0, __th_20);
        let __th_22 = xa_obj_wasm_catch_all(__th_21);
        let __th_23 = xa_be_wasm_restore_state(sv, mc, __th_22);
        let __th_24 = xa_be_wasm_leave(__th_23);
        let __th_25 = xa_obj_wasm_rethrow(0, __th_24);
        let __th_26 = xa_obj_wasm_end(__th_25);
        let __th_27 = xa_be_wasm_restore_state(sv, mc, __th_26);
        xa_be_wasm_leave(__th_27)
    };
    if al_truthy(wasi) {
        vec![
            "_start",
            None,
            None,
            xa_append_fast(vec![126, 127], xa_be_wasm_state_locals()),
            {
                let __th_1 = a0;
                let __th_2 = xa_obj_wasm_local_tee(1, __th_1);
                let __th_3 = xa_obj_wasm_if(64, __th_2);
                let __th_4 = xa_obj_wasm_local_get(1, __th_3);
                let __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_proc_exit", mc), __th_4);
                xa_obj_wasm_end(__th_5)
            }
        ]
    } else {
        vec!["main", None, vec![127], cons(126, xa_be_wasm_state_locals()), a0]
    }
}

/// Runtime routine converting an FFI parameter of type ty (wasm valtype already on stack) into a val; a bool keeps only
/// its C ABI low byte (as the native movzbq / ldrb loads do), so dirty upper bits never read as true.
pub fn xa_be_wasm_ffi_in(ty: Val, mc: Val, acc: Val) -> Val {
    let s = ty.to_string();
    if ((s == "i64") || (s == "int")) {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_i64_to_val", mc), acc)
    } else if (s == "u64") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_u64_to_val", mc), acc)
    } else if (s == "i32") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_i64_to_val", mc), cons(172, acc))
    } else if ((s == "u32") || (s == "c-ptr")) {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_u64_to_val", mc), cons(173, acc))
    } else if (s == "bool") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_i32_const(255, __th_1);
        let __th_3 = cons(113, __th_2);
        let __th_4 = cons(173, __th_3);
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_bool_to_val", mc), __th_4)
    } else if (s == "f64") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_box_f64", mc), acc)
    } else if (s == "f32") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_box_f64", mc), cons(187, acc))
    } else if (s == "c-str") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_cstr_to_val", mc), cons(173, acc))
    } else {
        panic!("{}", concat("unsupported on wasm32: export-c parameter type ", s));
    }
}

/// Convert the val on the stack to an FFI result of type ty (wasm valtype), or drop for void.
pub fn xa_be_wasm_ffi_out(ty: Val, mc: Val, acc: Val) -> Val {
    let s = ty.to_string();
    if ((s == "i64") || (s == "int")) {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_i64", mc), acc)
    } else if (s == "u64") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u64", mc), acc)
    } else if (s == "i32") {
        cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_i32", mc), acc))
    } else if (s == "u32") {
        cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u32", mc), acc))
    } else if (s == "c-ptr") {
        cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u32", mc), acc))
    } else if (s == "bool") {
        cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_bool", mc), acc))
    } else if (s == "f64") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_f64", mc), acc)
    } else if (s == "f32") {
        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_f32", mc), acc)
    } else if (s == "void") {
        xa_obj_wasm_drop(acc)
    } else if (s == "c-str") {
        panic!("{}", "unsupported on wasm32: export-c returning c-str (moving-heap pointers never cross wasm exports)");
    } else {
        panic!("{}", concat("unsupported on wasm32: export-c result type ", s));
    }
}

/// Zero/sentinel value of an FFI result valtype for error returns.
pub fn xa_be_wasm_ffi_zero(ty: Val, acc: Val) -> Val {
    let vt = xa_be_wasm_ffi_vt(ty);
    let s = ty.to_string();
    if (s == "void") {
        acc
    } else if (vt == 126) {
        xa_obj_wasm_i64_const(0, acc)
    } else if (vt == 124) {
        xa_obj_wasm_f64_const_bits(0, acc)
    } else if (vt == 125) {
        xa_obj_wasm_f32_const_bits(0, acc)
    } else {
        xa_obj_wasm_i32_const(0, acc)
    }
}

/// Convert each export parameter into a val stored in frame slot i.
pub fn xa_be_wasm_exp_params(ps: Val, i: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        xa_be_wasm_exp_params(tail(ps), al_wrap((i + 1)), fx, mc, xa_be_wasm_slot_put(i, xa_be_wasm_ffi_in(tail(head(ps)), mc, xa_obj_wasm_local_get(i, None)), fx, acc))
    }
}

/// Push frame slots 0..n-1.
pub fn xa_be_wasm_push_slots(i: Val, n: Val, fx: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_be_wasm_push_slots(al_wrap((i + 1)), n, fx, xa_be_wasm_slot_get(i, fx, acc))
    }
}

/// Generate one export-c wrapper: recover from a trapped previous activation, init, marshal params into GC slots, call,
/// marshal the result. Every exit (return, the exit tag of an Alien error, or a host exception through catch_all)
/// restores the entry shadow stack, arena depth, FFI cleanup list and c-str scratch top, so a failed call leaks nothing.
pub fn xa_be_wasm_gen_export(d: Val, mc: Val) -> Val {
    let csym = xa_ffi_exp_c_sym(d);
    let afn = xa_ffi_exp_alien_fn(d);
    let ps = xa_ffi_exp_params(d);
    let ret = xa_ffi_exp_ret(d);
    let np = xa_list_len(ps);
    let pvts = xa_be_wasm_ffi_pvts(ps, None);
    let rvt = (if (ret.to_string() == "void") { None } else { xa_be_wasm_ffi_vt(ret) });
    let info = xa_be_wasm_fn_info(afn, mc);
    let _ = if info.is_none() {
        panic!("{}", concat("xa-be-wasm: export-c target not found: ", afn.to_string()))
    } else {
        true
    };
    let fx = xa_be_wasm_gen_fx(np, (if (np > 0) { np } else { 1 }));
    let sv = al_wrap((np + 13));
    let bt = (if rvt.is_none() { 64 } else { rvt });
    let call = {
        let a = xa_obj_wasm_call(nth(0, info), xa_be_wasm_push_slots(0, np, fx, None));
        if xa_be_wasm_info_rvt(info).is_none() {
            xa_obj_wasm_i64_const(7, a)
        } else {
            xa_be_wasm_conv(xa_be_wasm_info_rvt(info), 126, a)
        }
    };
    let a0 = {
        let __th_1 = None;
        let __th_2 = xa_be_wasm_enter(mc, __th_1);
        let __th_3 = xa_be_wasm_save_state(sv, __th_2);
        let __th_4 = xa_obj_wasm_try(bt, __th_3);
        let __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_rt_init", mc), __th_4);
        let __th_6 = xa_obj_wasm_i32_const((xa_be_wasm_scratch() + 24), __th_5);
        let __th_7 = xa_obj_wasm_i32_const(0, __th_6);
        let __th_8 = xa_obj_wasm_mem(54, 2, 0, __th_7);
        let __th_9 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_8);
        let __th_10 = xa_obj_wasm_i32_const(0, __th_9);
        let __th_11 = xa_obj_wasm_mem(58, 0, 0, __th_10);
        let __th_12 = xa_be_wasm_pro(fx, mc, __th_11);
        let __th_13 = xa_be_wasm_exp_params(ps, 0, fx, mc, __th_12);
        let __th_14 = xa_be_wasm_acc_append(call, __th_13);
        let __th_15 = xa_be_wasm_ffi_out(ret, mc, __th_14);
        let __th_16 = xa_obj_wasm_catch(xa_be_wasm_exit_tag(), __th_15);
        let __th_17 = xa_be_wasm_ffi_zero(ret, __th_16);
        let __th_18 = xa_obj_wasm_catch_all(__th_17);
        let __th_19 = xa_be_wasm_restore_state(sv, mc, __th_18);
        let __th_20 = xa_be_wasm_leave(__th_19);
        let __th_21 = xa_obj_wasm_rethrow(0, __th_20);
        let __th_22 = xa_obj_wasm_end(__th_21);
        let __th_23 = xa_be_wasm_restore_state(sv, mc, __th_22);
        xa_be_wasm_leave(__th_23)
    };
    vec![
        csym,
        pvts,
        (if rvt.is_none() { None } else { vec![rvt] }),
        xa_append_fast(xa_be_wasm_gen_locals(), xa_be_wasm_state_locals()),
        a0
    ]
}

/// Wasm valtypes of FFI parameters.
pub fn xa_be_wasm_ffi_pvts(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_ffi_pvts(tail(ps), cons(xa_be_wasm_ffi_vt(tail(head(ps))), acc))
    }
}

/// Wrap a host helper body under the activation protocol of export-c wrappers: recover a trapped previous activation,
/// save the state into the six locals from sv, run the reversed fragment body (leaving a bt-typed value) inside try,
/// yield the reversed fragment dflt on the exit tag, and restore the state on every exit.
pub fn xa_be_wasm_helper_guard(sv: Val, bt: Val, body: Val, dflt: Val, mc: Val) -> Val {
    let __th_1 = None;
    let __th_2 = xa_be_wasm_enter(mc, __th_1);
    let __th_3 = xa_be_wasm_save_state(sv, __th_2);
    let __th_4 = xa_obj_wasm_try(bt, __th_3);
    let __th_5 = xa_be_wasm_acc_append(body, __th_4);
    let __th_6 = xa_obj_wasm_catch(xa_be_wasm_exit_tag(), __th_5);
    let __th_7 = xa_be_wasm_acc_append(dflt, __th_6);
    let __th_8 = xa_obj_wasm_catch_all(__th_7);
    let __th_9 = xa_be_wasm_restore_state(sv, mc, __th_8);
    let __th_10 = xa_be_wasm_leave(__th_9);
    let __th_11 = xa_obj_wasm_rethrow(0, __th_10);
    let __th_12 = xa_obj_wasm_end(__th_11);
    let __th_13 = xa_be_wasm_restore_state(sv, mc, __th_12);
    xa_be_wasm_leave(__th_13)
}

/// Generate the host helper exports (allocator, prefixed lifecycle, last error, output capture, exit code, and the
/// alien_wasm_reset recovery call). The helpers that run wasm code follow the export-c activation protocol.
pub fn xa_be_wasm_gen_helpers(mc: Val, lib_pfx: Val) -> Val {
    let scr = xa_be_wasm_scratch();
    let init = xa_be_wasm_fidx("__wasm_rt_init", mc);
    let pfx = (if stringp(lib_pfx) { lib_pfx } else { "" });
    vec![
        vec![
            "alien_wasm_alloc",
            vec![127],
            vec![127],
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(1, 127, {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_call(init, __th_1);
                let __th_3 = xa_obj_wasm_local_get(0, __th_2);
                let __th_4 = xa_obj_wasm_op(173, __th_3);
                let __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_ffi_alloc", mc), __th_4);
                xa_obj_wasm_op(167, __th_5)
            }, xa_obj_wasm_i32_const(0, None), mc)
        ],
        vec![
            "alien_wasm_free",
            vec![127, 127],
            None,
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(2, 64, {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_call(init, __th_1);
                let __th_3 = xa_obj_wasm_local_get(0, __th_2);
                let __th_4 = xa_obj_wasm_op(173, __th_3);
                let __th_5 = xa_obj_wasm_local_get(1, __th_4);
                let __th_6 = xa_obj_wasm_op(173, __th_5);
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_ffi_free", mc), __th_6)
            }, None, mc)
        ],
        vec![
            "alien_wasm_reset",
            None,
            None,
            None,
            {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_i64_const(0, __th_1);
                let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_2);
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_reset_state", mc), __th_3)
            }
        ],
        vec![concat(pfx, "alien_abi_version"), None, vec![127], None, xa_obj_wasm_i32_const(1, None)],
        vec![
            concat(pfx, "alien_last_error"),
            None,
            vec![127],
            None,
            {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_1);
                let __th_3 = xa_obj_wasm_mem(45, 0, 0, __th_2);
                let __th_4 = xa_obj_wasm_if(127, __th_3);
                let __th_5 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_4);
                let __th_6 = xa_obj_wasm_else(__th_5);
                let __th_7 = xa_obj_wasm_i32_const(0, __th_6);
                xa_obj_wasm_end(__th_7)
            }
        ],
        vec![
            "alien_wasm_gc_stress",
            vec![127],
            None,
            None,
            xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress(), xa_obj_wasm_local_get(0, None))
        ],
        vec![
            "alien_wasm_gc_stress_count",
            None,
            vec![126],
            None,
            xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), None)
        ],
        vec!["alien_out_ptr", None, vec![127], None, xa_obj_wasm_i32_const(xa_be_wasm_outbuf(), None)],
        vec![
            "alien_out_len",
            None,
            vec![127],
            None,
            xa_obj_wasm_mem(40, 2, 0, xa_obj_wasm_i32_const(scr, None))
        ],
        vec![
            "alien_out_reset",
            None,
            None,
            None,
            {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_i32_const(scr, __th_1);
                let __th_3 = xa_obj_wasm_i32_const(0, __th_2);
                xa_obj_wasm_mem(54, 2, 0, __th_3)
            }
        ],
        vec![
            "alien_exit_code",
            None,
            vec![127],
            None,
            xa_obj_wasm_mem(40, 2, 0, xa_obj_wasm_i32_const((scr + 8), None))
        ],
        vec![
            concat(pfx, "alien_lib_init"),
            None,
            vec![127],
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(0, 127, {
                let __th_1 = None;
                let __th_2 = xa_obj_wasm_call(init, __th_1);
                xa_obj_wasm_i32_const(0, __th_2)
            }, xa_obj_wasm_i32_const(-1, None), mc)
        ],
        vec![concat(pfx, "alien_lib_thread_detach"), None, vec![127], None, xa_obj_wasm_i32_const(0, None)],
        vec![concat(pfx, "alien_lib_shutdown"), None, vec![127], None, xa_obj_wasm_i32_const(0, None)]
    ]
}

/// Pass 1: assign addresses to every data label (quad 8, ascii len, zero-bytes n, align8/16).
pub fn xa_be_wasm_data_pass1(ins: Val, pos: Val, amap: Val) -> Val {
    if ins.is_none() {
        cons(pos, amap)
    } else {
        let x = head(ins);
        let op = head(x);
        if (op == 0) {
            xa_be_wasm_data_pass1(tail(ins), pos, map_put(amap, nth(1, x), pos))
        } else if ((op == 46) || (op == 47)) {
            xa_be_wasm_data_pass1(tail(ins), al_wrap((pos + 8)), amap)
        } else if (op == 48) {
            xa_be_wasm_data_pass1(tail(ins), al_wrap((pos + (nth(1, x)).len())), amap)
        } else if (op == 49) {
            xa_be_wasm_data_pass1(tail(ins), al_wrap((pos + nth(1, x))), amap)
        } else if (op == 50) {
            xa_be_wasm_data_pass1(tail(ins), xa_be_wasm_align(pos, 8), amap)
        } else if (op == 51) {
            xa_be_wasm_data_pass1(tail(ins), xa_be_wasm_align(pos, 16), amap)
        } else {
            panic!("{}", concat("xa-be-wasm: unsupported data IR op ", op.to_string()));
        }
    }
}

/// Pass 2: emit data bytes (reversed) resolving quad-labels to addresses or closure-thunk table slots.
pub fn xa_be_wasm_data_pass2(ins: Val, pos: Val, amap: Val, mc: Val, acc: Val) -> Val {
    if ins.is_none() {
        cons(acc, mc)
    } else {
        let x = head(ins);
        let op = head(x);
        if (op == 0) {
            xa_be_wasm_data_pass2(tail(ins), pos, amap, mc, acc)
        } else if (op == 46) {
            xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + 8)), amap, mc, xa_obj_wasm_le(al_mod(nth(1, x), bigint("18446744073709551616")), 8, acc))
        } else if (op == 47) {
            let lbl = nth(1, x);
            let fnm = xa_be_wasm_code_lbl_name(lbl, mc);
            if (!fnm.is_none()) {
                let sr = xa_be_wasm_thunk_slot(fnm, mc);
                xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + 8)), amap, tail(sr), xa_obj_wasm_le(head(sr), 8, acc))
            } else {
                let a = amap.get(lbl);
                if a.is_none() {
                    panic!("{}", concat("xa-be-wasm: unresolved data label ", lbl.to_string()));
                } else {
                    xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + 8)), amap, mc, xa_obj_wasm_le(a, 8, acc))
                }
            }
        } else if (op == 48) {
            xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + (nth(1, x)).len())), amap, mc, xa_obj_wasm_str_bytes(nth(1, x), 0, (nth(1, x)).len(), acc))
        } else if (op == 49) {
            xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + nth(1, x))), amap, mc, xa_be_wasm_repeat(0, nth(1, x), acc))
        } else if (op == 50) {
            let np = xa_be_wasm_align(pos, 8);
            xa_be_wasm_data_pass2(tail(ins), np, amap, mc, xa_be_wasm_repeat(0, al_wrap((np - pos)), acc))
        } else if (op == 51) {
            let np = xa_be_wasm_align(pos, 16);
            xa_be_wasm_data_pass2(tail(ins), np, amap, mc, xa_be_wasm_repeat(0, al_wrap((np - pos)), acc))
        } else {
            panic!("{}", concat("xa-be-wasm: unsupported data IR op ", op.to_string()));
        }
    }
}

/// Split a forward byte list into (offset bytes) segments, skipping zero runs of 64+ bytes.
pub fn xa_be_wasm_segments(bs: Val, pos: Val, cur: Val, cur_start: Val, zrun: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(
            if cur.is_none() {
                acc
            } else {
                cons(vec![cur_start, reverse(xa_be_wasm_drop_n(cur, zrun))], acc)
            }
        )
    } else if (head(bs) == 0) {
        if cur.is_none() {
            xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), None, cur_start, 0, acc)
        } else if (al_wrap((zrun + 1)) >= 64) {
            xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), None, 0, 0, cons(vec![cur_start, reverse(xa_be_wasm_drop_n(cur, zrun))], acc))
        } else {
            xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), cons(0, cur), cur_start, al_wrap((zrun + 1)), acc)
        }
    } else {
        if cur.is_none() {
            xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), vec![head(bs)], pos, 0, acc)
        } else {
            xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), cons(head(bs), cur), cur_start, 0, acc)
        }
    }
}

/// Drop the first n elements of a list.
pub fn xa_be_wasm_drop_n(xs: Val, n: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        xs
    } else {
        xa_be_wasm_drop_n(tail(xs), al_wrap((n - 1)))
    }
}

/// Wasm-specific static cells appended to the data image (allocator heads, tail-call handoff buffer, and the messages of
/// the frameless fatal-error stubs).
pub fn xa_be_wasm_own_data() -> Val {
    vec![
        vec![50],
        vec![0, "rt_wasm_mm_free"],
        vec![46, 0],
        vec![0, "rt_wasm_mm_brk"],
        vec![46, 0],
        vec![0, "rt_wasm_ffi_extent"],
        vec![46, 0],
        vec![0, "rt_wasm_ffi_free_head"],
        vec![46, 0],
        vec![0, "rt_wasm_tail_argv"],
        vec![49, 8192],
        vec![0, "rt_wasm_msg_oob"],
        vec![48, xa_be_wasm_msg_oob()],
        vec![0, "rt_wasm_msg_stk"],
        vec![48, xa_be_wasm_msg_stk()],
        vec![50],
        vec![0, "rt_wasm_image_end"]
    ]
}

/// Collect the label set defined by a normalized data IR list.
pub fn xa_be_wasm_data_lbls(ins: Val, m: Val) -> Val {
    if ins.is_none() {
        m
    } else {
        xa_be_wasm_data_lbls(tail(ins), (if (head(head(ins)) == 0) { map_put(m, nth(1, head(ins)), true) } else { m }))
    }
}

/// Register a list of AIR functions as callables with consecutive indices, returning (mc . next-idx).
pub fn xa_be_wasm_reg_air(fns: Val, idx: Val, mc: Val) -> Val {
    if fns.is_none() {
        cons(mc, idx)
    } else {
        let f = head(fns);
        let rec = vec![
            idx,
            xa_be_wasm_ptypes(xa_air_fn_params(f), None),
            xa_air_fn_rets(f),
            (!(xa_air_v_has_attr_p(xa_air_fn_attrs(f), "var-results")).is_none())
        ];
        xa_be_wasm_reg_air(tail(fns), al_wrap((idx + 1)), map_put(mc, "fns", map_put(mc.get("fns"), xa_air_fn_name(f), rec)))
    }
}

/// AIR parameter type names of a parameter list.
pub fn xa_be_wasm_ptypes(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_ptypes(tail(ps), cons(xa_be_wasm_tyname(xa_air_v_param_type(head(ps))), acc))
    }
}

/// Register named callables with explicit records (name air-params air-rets) at consecutive indices.
pub fn xa_be_wasm_reg_named(specs: Val, idx: Val, mc: Val) -> Val {
    if specs.is_none() {
        cons(mc, idx)
    } else {
        let s = head(specs);
        xa_be_wasm_reg_named(tail(specs), al_wrap((idx + 1)), map_put(mc, "fns", map_put(mc.get("fns"), nth(0, s), vec![idx, nth(1, s), nth(2, s), None])))
    }
}

/// Drop runtime functions that a wasm override replaces.
pub fn xa_be_wasm_drop_overridden(fns: Val, names: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else if (!names.get(xa_air_fn_name(head(fns))).is_none()) {
        xa_be_wasm_drop_overridden(tail(fns), names, acc)
    } else {
        xa_be_wasm_drop_overridden(tail(fns), names, cons(head(fns), acc))
    }
}

/// Label -> AIR name map from a fn-lbl-map (flbl and clbl both resolve to the function).
pub fn xa_be_wasm_lbl_map(flm: Val, ks: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let h = flm.get(head(ks));
        xa_be_wasm_lbl_map(flm, tail(ks), (if h.is_none() { m } else { map_put(m, nth(0, h), head(ks)) }))
    }
}

/// Add identity label entries for a runtime label map (routine name -> label).
pub fn xa_be_wasm_rt_lbl_map(rlm: Val, ks: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let l = rlm.get(head(ks));
        xa_be_wasm_rt_lbl_map(rlm, tail(ks), (if stringp(l) { map_put(m, l, head(ks)) } else { m }))
    }
}

/// Extern-c imports: (list import-entries imports-map) with entries (module field pvts rvts).
pub fn xa_be_wasm_ext_imports(exts: Val, idx: Val, ents: Val, m: Val) -> Val {
    if exts.is_none() {
        vec![reverse(ents), m, idx]
    } else {
        let d = head(exts);
        let sym_2 = xa_ffi_ext_c_sym(d);
        let pvts = xa_be_wasm_ffi_pvts(xa_ffi_ext_params(d), None);
        let rt = xa_ffi_ext_ret(d);
        let rvt = (if (rt.to_string() == "void") { None } else { xa_be_wasm_ffi_vt(rt) });
        let signed = ((rt.to_string() == "i32") || (rt.to_string() == "int"));
        if (!m.get(sym_2).is_none()) {
            xa_be_wasm_ext_imports(tail(exts), idx, ents, m)
        } else {
            xa_be_wasm_ext_imports(tail(exts), al_wrap((idx + 1)), cons(vec!["env", sym_2, pvts, (if rvt.is_none() { None } else { vec![rvt] })], ents), map_put(m, sym_2, vec![idx, pvts, rvt, signed]))
        }
    }
}

/// Intern a function type (params . results) returning (typeidx . mc).
pub fn xa_be_wasm_type_idx(pv: Val, rv: Val, mc: Val) -> Val {
    let key = format_sexp(cons(pv, rv));
    let hit = mc.get("types").get(key);
    if (!hit.is_none()) {
        cons(hit, mc)
    } else {
        let k = mc.get("ntypes");
        cons(
            k,
            {
                let __th_1 = mc;
                let __th_2 = xa_be_wasm_mput("types", map_put(mc.get("types"), key, k), __th_1);
                let __th_3 = xa_be_wasm_mput("ntypes", al_wrap((k + 1)), __th_2);
                xa_be_wasm_mput("typelist", cons(vec![pv, rv], mc.get("typelist")), __th_3)
            }
        )
    }
}

/// Turn compiled records (name pv rv locals body-rev) into encoder funcs with resolved bodies and type indices.
pub fn xa_be_wasm_finish_funcs(recs: Val, amap: Val, mc: Val, acc: Val, names: Val) -> Val {
    if recs.is_none() {
        vec![reverse(acc), mc, reverse(names)]
    } else {
        let r = head(recs);
        let tr = xa_be_wasm_type_idx(nth(1, r), nth(2, r), mc);
        let body = xa_be_wasm_resolve_body(nth(4, r), amap, None);
        xa_be_wasm_finish_funcs(tail(recs), amap, tail(tr), cons(vec![head(tr), nth(3, r), body], acc), cons(nth(0, r), names))
    }
}

/// Build thunk records for every allocated closure slot (slot order 1..n).
pub fn xa_be_wasm_thunk_recs(ord: Val, mc: Val, acc: Val) -> Val {
    if ord.is_none() {
        acc
    } else {
        let nm = head(ord);
        let locals = (if al_truthy(xa_be_wasm_variadic_p(nm, mc)) { xa_be_wasm_gen_locals() } else { None });
        xa_be_wasm_thunk_recs(tail(ord), mc, cons(
            vec![concat("__thunk_", nm), vec![126, 127, 127], vec![126], locals, xa_be_wasm_thunk_body(nm, mc)],
            acc
        ))
    }
}

/// Stub records from stub specs.
pub fn xa_be_wasm_stub_recs(specs: Val, mc: Val, acc: Val) -> Val {
    if specs.is_none() {
        reverse(acc)
    } else {
        let s = head(specs);
        let b = xa_be_wasm_stub_body(nth(0, s), mc);
        xa_be_wasm_stub_recs(tail(specs), mc, cons(vec![nth(0, s), nth(3, s), nth(4, s), nth(0, b), nth(1, b)], acc))
    }
}

/// Export entries for generated helper and entry records.
pub fn xa_be_wasm_exports_for(names: Val, idx: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_exports_for(tail(names), al_wrap((idx + 1)), cons(vec![head(names), 0, idx], acc))
    }
}

/// Record names of a record list.
pub fn xa_be_wasm_rec_names(recs: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_rec_names(tail(recs), cons(nth(0, head(recs)), acc))
    }
}

/// Entry function choice (xa-cli-main, else main) among compiled user functions.
pub fn xa_be_wasm_entry_name(mc: Val) -> Val {
    if (!(xa_be_wasm_fn_info("xa-cli-main", mc)).is_none()) {
        "xa-cli-main"
    } else if (!(xa_be_wasm_fn_info("main", mc)).is_none()) {
        "main"
    } else {
        None
    }
}

/// Specs (name air-params air-rets) of the generated functions in emission order.
pub fn xa_be_wasm_gen_specs(lib_p: Val, exps: Val) -> Val {
    let base = vec![vec!["xa_init_program", None, None], vec!["__wasm_rt_init", None, None]];
    let especs = xa_be_wasm_exp_specs(exps, None);
    xa_append_fast(
        base,
        (if al_truthy(lib_p) { especs } else { cons(vec!["__wasm_main", None, None], especs) })
    )
}

/// Specs of export-c wrappers.
pub fn xa_be_wasm_exp_specs(exps: Val, acc: Val) -> Val {
    if exps.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_exp_specs(tail(exps), cons(vec![concat("__wasm_exp_", xa_ffi_exp_c_sym(head(exps))), None, None], acc))
    }
}

/// Generate export-c wrapper records.
pub fn xa_be_wasm_gen_exports(exps: Val, mc: Val, acc: Val) -> Val {
    if exps.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_gen_exports(tail(exps), mc, cons(xa_be_wasm_gen_export(head(exps), mc), acc))
    }
}

/// Runtime `.data` forms of a wasm32 module: the portable M4b runtime data plus the PAL-only globals (perm slab head,
/// library lifecycle state) that relocatable builds keep out of the static zero-libc table.
pub fn xa_be_wasm_rt_data(bclo_refs: Val) -> Val {
    xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), xa_air_m4b_rt_data_pal())
}

/// Compile a verified AIR-L module (plus the shaken portable runtime) to a binary .wasm module byte list.
pub fn xa_be_wasm_compile_mod(cmod: Val, lmod: Val, top_fn: Val, fn_lbl_map: Val, data_map: Val, lib_p: Val, lib_pfx: Val, exps: Val, exts: Val, tgt_desc: Val, nursery_bytes: Val) -> Val {
    let check = xa_air_verify_mod_opts(lmod, true);
    let _ = if al_truthy(head(check)) {
        true
    } else {
        panic!("{}", xa_air_drv_join_errs(nth(1, check), ""))
    };
    let td = tgt_desc;
    let wasi = xa_tgt_wasi_p(td);
    let has_ffi = ((!exps.is_none()) || (!exts.is_none()));
    let bclo_tbl = xa_air_rt_bclo_table();
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod);
    let bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None);
    let extra_roots = xa_append_fast(
        xa_obj_rt_extra_roots(None, has_ffi, bclo_flbls),
        vec![
            "rt_init_main_tc",
            "rt_intern_buf",
            "rt_cstr_to_num",
            "rt_b_cons",
            "rt_b_vec",
            "rt_b_map_from_pairs",
            "rt_err_arity_clo",
            "rt_err_notfn",
            "rt_err_not_vec",
            "rt_fatal_str",
            "rt_alloc_clo",
            "rt_rem_slot",
            "rt_arena_enter",
            "rt_arena_exit",
            "rt_arena_exit_mv",
            "rt_arena_unwind_to_depth",
            "rt_ffi_cleanup_unwind",
            "rt_div_zero",
            "rt_err_type",
            "rt_b_error",
            "rt_sb_stack_err",
            "rt_gc_run",
            "rt_w1s_io_err",
            "rt_w1s_chk_cap",
            "rt_u64_to_val",
            "rt_ffi_i64_to_val",
            "rt_ffi_u64_to_val",
            "rt_ffi_val_to_i64",
            "rt_ffi_val_to_u64",
            "rt_ffi_val_to_i32",
            "rt_ffi_val_to_u32",
            "rt_ffi_box_f64",
            "rt_ffi_val_to_f64",
            "rt_ffi_val_to_f32",
            "rt_ffi_val_to_bool",
            "rt_ffi_bool_to_val",
            "rt_ffi_cstr_to_val"
        ]
    );
    let rt_pr = xa_air_rt_shaken_mod_and_lbl_map_opts(td, lmod, extra_roots, None);
    let rt_mod = head(rt_pr);
    let rt_lbl_map = tail(rt_pr);
    let bclo_refs1 = xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod));
    let rt_mod_data = xa_air_mod_data(rt_mod);
    let rt_dm = xa_air_build_data_map_loop(rt_mod_data, HashMap::new());
    let cmod1 = xa_air_preintern_data_loop(rt_mod_data, cmod);
    let own_fns = xa_be_wasm_lower_own(td);
    let ovr = xa_be_wasm_override_names();
    let ufns = xa_air_mod_funcs(lmod);
    let rfns = xa_be_wasm_drop_overridden(xa_air_mod_funcs(rt_mod), ovr, None);
    let wasi_imps = if al_truthy(wasi) {
        vec![
            vec!["wasi_snapshot_preview1", "fd_write", vec![127, 127, 127, 127], vec![127]],
            vec!["wasi_snapshot_preview1", "fd_read", vec![127, 127, 127, 127], vec![127]],
            vec!["wasi_snapshot_preview1", "clock_time_get", vec![127, 126, 127], vec![127]],
            vec!["wasi_snapshot_preview1", "proc_exit", vec![127], None]
        ]
    } else {
        None
    };
    let nwi = xa_list_len(wasi_imps);
    let ei = xa_be_wasm_ext_imports(exts, nwi, None, HashMap::new());
    let imports = xa_append_fast(wasi_imps, nth(0, ei));
    let nimp = nth(2, ei);
    let mc0 = {
        let __th_1 = HashMap::new();
        let __th_2 = xa_be_wasm_mput("cmod", cmod1, __th_1);
        let __th_3 = xa_be_wasm_mput("fns", HashMap::new(), __th_2);
        let __th_4 = xa_be_wasm_mput("thunks", HashMap::new(), __th_3);
        let __th_5 = xa_be_wasm_mput("thunk-ord", None, __th_4);
        let __th_6 = xa_be_wasm_mput("nthunk", 0, __th_5);
        let __th_7 = xa_be_wasm_mput("wasi", wasi, __th_6);
        let __th_8 = xa_be_wasm_mput("lib-p", lib_p, __th_7);
        let __th_9 = xa_be_wasm_mput("imports", nth(1, ei), __th_8);
        let __th_10 = xa_be_wasm_mput("types", map_put(map_put(HashMap::new(), format_sexp(cons(vec![126, 127, 127], vec![126])), 0), format_sexp(cons(None, None)), 1), __th_9);
        let __th_11 = xa_be_wasm_mput("ntypes", 2, __th_10);
        let __th_12 = xa_be_wasm_mput("typelist", vec![vec![None, None], vec![vec![126, 127, 127], vec![126]]], __th_11);
        let __th_13 = xa_be_wasm_mput("flm-any", fn_lbl_map, __th_12);
        xa_be_wasm_mput("nursery", (if numberp(nursery_bytes) { nursery_bytes } else { 4194304 }), __th_13)
    };
    let mc0b = if al_truthy(wasi) {
        head(xa_be_wasm_reg_named(vec![
            vec!["wasi_fd_write", None, None],
            vec!["wasi_fd_read", None, None],
            vec!["wasi_clock_time_get", None, None],
            vec!["wasi_proc_exit", None, None]
        ], 0, mc0))
    } else {
        mc0
    };
    let r1 = xa_be_wasm_reg_air(ufns, nimp, mc0b);
    let r2 = xa_be_wasm_reg_air(rfns, tail(r1), head(r1));
    let r3 = xa_be_wasm_reg_air(own_fns, tail(r2), head(r2));
    let stub_specs = xa_be_wasm_stub_specs();
    let r4 = xa_be_wasm_reg_named(stub_specs, tail(r3), head(r3));
    let gspecs = xa_be_wasm_gen_specs(lib_p, exps);
    let r5 = xa_be_wasm_reg_named(gspecs, tail(r4), head(r4));
    let helpers_n = 14;
    let gen_base = tail(r4);
    let thunk_base = al_wrap((tail(r5) + helpers_n));
    let lbl2 = xa_be_wasm_rt_lbl_map(rt_lbl_map, map_keys(rt_lbl_map), xa_be_wasm_lbl_map(fn_lbl_map, map_keys(fn_lbl_map), map_put(HashMap::new(), "xa_init_program", "xa_init_program")));
    let rtdata0 = xa_norm_insts(xa_be_wasm_rt_data(bclo_refs1));
    let dlbls = xa_be_wasm_data_lbls(xa_norm_insts(xa_build_user_data(cmod1)), xa_be_wasm_data_lbls(rtdata0, xa_be_wasm_data_lbls(xa_be_wasm_own_data(), HashMap::new())));
    let dlbls2 = {
        let __th_1 = dlbls;
        let __th_2 = xa_be_wasm_mput("rt_wasm_scratch_cells", true, __th_1);
        let __th_3 = xa_be_wasm_mput("rt_wasm_mmap_base", true, __th_2);
        let __th_4 = xa_be_wasm_mput("rt_wasm_ffi_base", true, __th_3);
        xa_be_wasm_mput("rt_wasm_ffi_limit", true, __th_4)
    };
    let mc1 = {
        let __th_1 = head(r5);
        let __th_2 = xa_be_wasm_mput("lbl2name", lbl2, __th_1);
        xa_be_wasm_mput("data-lbls", dlbls2, __th_2)
    };
    let cu = xa_be_wasm_compile_fns(ufns, data_map, fn_lbl_map, None, mc1, None);
    let cr = xa_be_wasm_compile_fns(rfns, rt_dm, rt_lbl_map, true, tail(cu), None);
    let co = xa_be_wasm_compile_fns(own_fns, rt_dm, rt_lbl_map, true, tail(cr), None);
    let mc2 = tail(co);
    let stubs = xa_be_wasm_stub_recs(stub_specs, mc2, None);
    let gi = xa_be_wasm_gen_init_program(top_fn, mc2);
    let mc3 = tail(gi);
    let rti = xa_be_wasm_gen_rt_init(mc3);
    let exp_recs = xa_be_wasm_gen_exports(exps, mc3, None);
    let gens = if al_truthy(lib_p) {
        exp_recs
    } else {
        cons(xa_be_wasm_gen_main(xa_be_wasm_entry_name(mc3), mc3), exp_recs)
    };
    let helpers = xa_be_wasm_gen_helpers(mc3, lib_pfx);
    let _hn = if (xa_list_len(helpers) == helpers_n) {
        true
    } else {
        panic!("{}", concat("xa-be-wasm: ", concat(xa_list_len(helpers).to_string(), " host helper exports, but helpers-n reserves ", helpers_n.to_string())))
    };
    let cm3 = mc3.get("cmod");
    let udata = xa_norm_insts(xa_build_user_data(cm3));
    let rtdata = xa_norm_insts(xa_be_wasm_rt_data(bclo_refs1));
    let data_all = xa_append_fast(rtdata, xa_append_fast(udata, xa_be_wasm_own_data()));
    let base = xa_be_wasm_data_base();
    let p1 = xa_be_wasm_data_pass1(data_all, base, HashMap::new());
    let data_end = head(p1);
    let ffi_base = xa_be_wasm_align(data_end, 65536);
    let ffi_limit = (ffi_base + xa_be_wasm_ffi_size());
    let mmap_base = ffi_limit;
    let amap = {
        let __th_1 = tail(p1);
        let __th_2 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(), __th_1);
        let __th_3 = xa_be_wasm_mput("rt_wasm_mmap_base", mmap_base, __th_2);
        let __th_4 = xa_be_wasm_mput("rt_wasm_ffi_base", ffi_base, __th_3);
        xa_be_wasm_mput("rt_wasm_ffi_limit", ffi_limit, __th_4)
    };
    let p2 = xa_be_wasm_data_pass2(data_all, base, amap, mc3, None);
    let mc4 = tail(p2);
    let segs = xa_be_wasm_segments(reverse(head(p2)), base, None, 0, 0, None);
    let thunks = xa_be_wasm_thunk_recs(mc4.get("thunk-ord"), mc4, None);
    let all_recs = xa_append_fast(
        reverse(head(cu)),
        xa_append_fast(
            reverse(head(cr)),
            xa_append_fast(
                reverse(head(co)),
                xa_append_fast(
                    stubs,
                    xa_append_fast(vec![head(gi), rti], xa_append_fast(gens, xa_append_fast(helpers, thunks)))
                )
            )
        )
    );
    let fin = xa_be_wasm_finish_funcs(all_recs, amap, mc4, None, None);
    let mc5 = nth(1, fin);
    let imp_r = xa_be_wasm_import_types(imports, mc5, None);
    let mc6 = tail(imp_r);
    let image_pages = al_div(mmap_base, 65536);
    let init_pages = (if (image_pages > 128) { image_pages } else { 128 });
    let nthunk = mc6.get("nthunk");
    let gen_names = xa_be_wasm_rec_names(xa_append_fast(gens, helpers), None);
    let exports = cons(vec!["memory", 2, 0], xa_be_wasm_exports_for(gen_names, al_wrap((gen_base + 2)), None));
    let spec = vec![
        cons(sym("types"), reverse(mc6.get("typelist"))),
        cons(sym("imports"), head(imp_r)),
        cons(sym("funcs"), nth(0, fin)),
        cons(sym("table"), vec![al_wrap((nthunk + 1)), al_wrap((nthunk + 1))]),
        cons(sym("memory"), vec![init_pages, xa_be_wasm_max_pages()]),
        cons(sym("tags"), vec![xa_be_wasm_void_type(), xa_be_wasm_void_type()]),
        cons(sym("globals"), xa_be_wasm_globals(((init_pages * 65536) - 4096), ffi_base, ffi_limit)),
        cons(sym("exports"), exports),
        cons(sym("start"), None),
        cons(
            sym("elems"),
            if (nthunk == 0) {
                None
            } else {
                vec![vec![1, xa_be_wasm_iota_from(thunk_base, nthunk, None)]]
            }
        ),
        cons(sym("datas"), segs),
        cons(sym("names"), xa_append_fast(xa_be_wasm_import_names(imports, None), nth(2, fin)))
    ];
    if (init_pages >= xa_be_wasm_max_pages()) {
        panic!("{}", "xa-be-wasm: static image exceeds the 256 MiB wasm32 memory ceiling");
    } else {
        xa_obj_wasm_emit(spec)
    }
}

/// Encoder import entries with interned type indices.
pub fn xa_be_wasm_import_types(imps: Val, mc: Val, acc: Val) -> Val {
    if imps.is_none() {
        cons(reverse(acc), mc)
    } else {
        let i = head(imps);
        let tr = xa_be_wasm_type_idx(nth(2, i), nth(3, i), mc);
        xa_be_wasm_import_types(tail(imps), tail(tr), cons(vec![nth(0, i), nth(1, i), head(tr)], acc))
    }
}

/// Debug names for imported functions.
pub fn xa_be_wasm_import_names(imps: Val, acc: Val) -> Val {
    if imps.is_none() {
        reverse(acc)
    } else {
        xa_be_wasm_import_names(tail(imps), cons(concat("import:", nth(1, head(imps))), acc))
    }
}

/// List base, base+1, ..., base+n-1.
pub fn xa_be_wasm_iota_from(base: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        reverse(acc)
    } else {
        xa_be_wasm_iota_from(al_wrap((base + 1)), al_wrap((n - 1)), cons(base, acc))
    }
}

/// Global declarations (indices match xa-be-wasm-g-*).
pub fn xa_be_wasm_globals(memlim: Val, ffi_base: Val, ffi_limit: Val) -> Val {
    let z64 = reverse(xa_obj_wasm_i64_const(0, None));
    let z32 = reverse(xa_obj_wasm_i32_const(0, None));
    vec![
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, reverse(xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), None))],
        vec![126, true, z64],
        vec![127, true, z32],
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, z64],
        vec![126, true, reverse(xa_obj_wasm_i64_const(memlim, None))],
        vec![127, true, z32],
        vec![126, true, reverse(xa_obj_wasm_i64_const(ffi_base, None))],
        vec![126, true, reverse(xa_obj_wasm_i64_const(ffi_limit, None))],
        vec![127, true, z32],
        vec![126, true, z64],
        vec![127, true, z32],
        vec![126, true, z64]
    ]
}

