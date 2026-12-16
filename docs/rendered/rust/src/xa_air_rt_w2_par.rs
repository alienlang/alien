// [Alien pure view (rust) | 53 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

/// Stage-0 tail-recursive list append preserving element order without stack growth.
pub fn xa_air_rt_w2p_append(xs: Val, ys: Val) -> Val {
    xa_obj_wasm_bs(reverse(xs), ys)
}

/// Tail-recursively folds a list of routine groups into a single reversed accumulator.
pub fn xa_air_rt_w2p_concat_rev(groups: Val, acc: Val) -> Val {
    if groups.is_none() {
        acc
    } else {
        xa_air_rt_w2p_concat_rev(tail(groups), xa_obj_wasm_bs(head(groups), acc))
    }
}

/// Flattens Wave 2 Parallel routine-group lists in declaration order.
pub fn xa_air_rt_w2p_concat(groups: Val) -> Val {
    reverse(xa_air_rt_w2p_concat_rev(groups, None))
}

/// Builds the 256-byte ASCII lowercase map rt_intern_buf_ptr folds 1..4-byte names through (A-Z -> a-z, every
/// other byte unchanged, matching rt_w2p_copy_lower) in reverse countdown order.
pub fn xa_air_rt_w2p_lc256_rev(i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_air_rt_w2p_lc256_rev((i - 1), cons((if ((i < 65) || (i > 90)) { i } else { (i + 32) }), acc))
    }
}

/// Appends 8 little-endian mask bytes for one entry of rt_d_w2p_mask8 (low k bytes 255, high 8-k bytes 0).
pub fn xa_air_rt_w2p_mask8_entry_rev(k: Val, b: Val, acc: Val) -> Val {
    if (b < 0) {
        acc
    } else {
        xa_air_rt_w2p_mask8_entry_rev(k, (b - 1), cons((if (b < k) { 255 } else { 0 }), acc))
    }
}

/// Builds the 64-byte little-endian u64 mask table rt_d_w2p_mask8[0..7] = (1 << (8*k)) - 1 for branchless 1..7B loads.
pub fn xa_air_rt_w2p_mask8_rev(k: Val, acc: Val) -> Val {
    if (k < 0) {
        acc
    } else {
        xa_air_rt_w2p_mask8_rev((k - 1), xa_air_rt_w2p_mask8_entry_rev(k, 7, acc))
    }
}

/// Public export returning Wave 2 Parallel static (data ...) forms: actor/future/network errors,
/// monitor/result symbols, ALNODE02 handshake tags, /proc or /sys paths, and the symbol-interning lowercase/mask maps.
pub fn xa_air_rt_w2p_data() -> Val {
    cons(
        vec![sym("data"), "rt_d_w2p_lc256", "raw", xa_air_rt_w2p_lc256_rev(255, None)],
        cons(
            vec![sym("data"), "rt_d_w2p_mask8", "raw", xa_air_rt_w2p_mask8_rev(7, None)],
            vec![
                vec![sym("data"), "rt_d_w2p_msg_not_pid", "string", "Expected pid\n"],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_pid_rng",
                    "string",
                    "make-pid expects node and local ids in 0..4294967295\n"
                ],
                vec![sym("data"), "rt_d_w2p_msg_not_fut", "string", "Expected future\n"],
                vec![sym("data"), "rt_d_w2p_msg_msg_err", "string", "Message encoding/decoding error"],
                vec![sym("data"), "rt_d_w2p_msg_unser", "string", "Unserializable message value\n"],
                vec![sym("data"), "rt_d_w2p_msg_clone_err", "string", "Thread spawn/pool error"],
                vec![sym("data"), "rt_d_w2p_msg_jit_spawn", "string", "spawn is not allowed inside xa-jit-call"],
                vec![sym("data"), "rt_d_w2p_spawn_list", "string", "spawn: expected proper list, got "],
                vec![sym("data"), "rt_d_w2p_msg_net_err", "string", "Actor network error"],
                vec![sym("data"), "rt_d_w2p_msg_sb_fut", "string", "Cannot force pending future inside sandbox"],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_cookie",
                    "string",
                    "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_bind",
                    "string",
                    "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_nc_cap",
                    "string",
                    "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_nc_to",
                    "string",
                    "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_nc_sh",
                    "string",
                    "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_nc_rst",
                    "string",
                    "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_auth",
                    "string",
                    "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_id0",
                    "string",
                    "node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_xfer_big",
                    "string",
                    "Task value too large to transfer between threads (over 512 MiB)\n"
                ],
                vec![
                    sym("data"),
                    "rt_d_w2p_msg_xfer_cell",
                    "string",
                    "Task value holds a mutable cell and cannot be transferred between threads\n"
                ],
                vec![sym("data"), "rt_d_w2p_msg_xfer_bad", "string", "Task value has a corrupt object header\n"],
                vec![
                    sym("data"),
                    "rt_d_w2p_eb_escape",
                    "string",
                    "ext-bytes: cannot escape thread-local host-mapped view\n"
                ],
                vec![sym("data"), "rt_d_w2p_msg_intern_heap", "string", "rt_intern_buf: on-heap buffer > 512 bytes"],
                vec![sym("data"), "rt_d_w2p_sym_ok", "string", "ok"],
                vec![sym("data"), "rt_d_w2p_sym_err", "string", "err"],
                vec![sym("data"), "rt_d_w2p_sym_down", "string", "down"],
                vec![sym("data"), "rt_d_w2p_sym_normal", "string", "normal"],
                vec![sym("data"), "rt_d_w2p_sym_error", "string", "error"],
                vec![sym("data"), "rt_d_w2p_sym_noproc", "string", "noproc"],
                vec![sym("data"), "rt_d_w2p_nsec_magic", "raw", vec![65, 76, 78, 79, 68, 69, 48, 50]],
                vec![sym("data"), "rt_d_w2p_nsec_lbl_c", "raw", vec![65, 76, 78, 79, 68, 69, 45, 67]],
                vec![sym("data"), "rt_d_w2p_nsec_lbl_s", "raw", vec![65, 76, 78, 79, 68, 69, 45, 83]],
                vec![sym("data"), "rt_d_w2p_env_cookie", "raw", "ALIEN_NODE_COOKIE="],
                vec![sym("data"), "rt_d_w2p_env_bind", "raw", "ALIEN_NODE_BIND="],
                vec![sym("data"), "rt_d_w2p_env_max_workers", "raw", "ALIEN_POOL_MAX_WORKERS="],
                vec![sym("data"), "rt_d_w2p_thread_status", "raw", "/proc/thread-self/status"],
                vec![sym("data"), "rt_d_w2p_cpu_online", "raw", "/sys/devices/system/cpu/online"],
                vec![sym("data"), "rt_d_w2p_proc_task", "raw", "/proc/self/task/"],
                vec![sym("data"), "rt_d_w2p_localhost", "raw", "localhost"]
            ]
        )
    )
}

/// Alien-S let* bindings for t = w & 0x7f.. and out = the i64 variable w with every ASCII A-Z byte lane folded to
/// a-z: the lane test ((t + 0x3f..) ^ (t + 0x25..)) & ~(w | 0x7f..) is branch-free and exact for all 256 byte
/// values (lanes >= 0x80 never fold), matching rt_w2p_copy_lower and rt_d_w2p_lc256.
pub fn xa_air_rt_w2p_lc_binds(w: Val, tv: Val, out: Val) -> Val {
    vec![
        vec![tv, sym("i64"), vec![sym("and"), w, 9187201950435737471]],
        vec![
            out,
            sym("i64"),
            vec![
                sym("or"),
                w,
                vec![
                    sym("shr"),
                    vec![
                        sym("and"),
                        vec![sym("xor"), vec![sym("+"), tv, 4557430888798830399], vec![sym("+"), tv, 2676586395008836901]],
                        vec![sym("xor"), vec![sym("or"), w, 9187201950435737471], -1]
                    ],
                    2
                ]
            ]
        ]
    ]
}

/// Alien-S let* bindings of the 2..4-byte class word lw: without fold, raw little-endian bytes (using a masked i32
/// load for k=3 when str-safe guarantees an Alien string with NUL terminator); with fold, SWAR-lowercased in place.
pub fn xa_air_rt_w2p_cls_binds(fold: Val, str_safe: Val, k: Val) -> Val {
    let raw_expr = (if (k == 2) { vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("bp"), 0]] } else { (if (k == 3) { if al_truthy(&(str_safe)) {
        vec![
            sym("and"),
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("bp"), 0]],
            16777215
        ]
    } else {
        vec![
            sym("or"),
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("bp"), 0]],
            vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), 2]], 16]
        ]
    } } else { vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("bp"), 0]] }) });
    if al_truthy(&(fold)) {
        cons(vec![sym("w"), sym("i64"), raw_expr], xa_air_rt_w2p_lc_binds(sym("w"), sym("t1"), sym("lw")))
    } else {
        vec![vec![sym("lw"), sym("i64"), raw_expr]]
    }
}

/// Alien-S statements probing the symbol table with hash h bound by the enclosing let*: load the bucket head (plain
/// indexed load on x86-64, whose loads already have acquire order; load-acq elsewhere), filter each node by its
/// inline 64-bit hash [cur+16] == h before chasing nvp = [cur+8] (eliminating name-string cache misses on collisions).
/// When `peel` is non-nil (hot raw paths), peel the head node so first-hit lookups fall straight through.
pub fn xa_air_rt_w2p_sym_probe_opt(peel: Val, match_: Val, miss: Val) -> Val {
    let probe = vec![
        sym("if"),
        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("h")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("nvp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                ]
            ],
            vec![sym("if"), match_, vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("cur"), 3]]]]
        ]
    ];
    let next = vec![
        sym("set!"),
        sym("cur"),
        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]
    ];
    vec![
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("set!"),
                    sym("cur"),
                    vec![
                        sym("loadx"),
                        sym("i64"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                        ],
                        vec![sym("and"), sym("h"), 16383],
                        8,
                        0
                    ]
                ]
            ],
            vec![
                sym("portable"),
                vec![
                    sym("set!"),
                    sym("cur"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![
                            sym("i64->ptr"),
                            vec![
                                sym("+"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                                vec![sym("shl"), vec![sym("and"), sym("h"), 16383], 3]
                            ]
                        ],
                        0
                    ]
                ]
            ]
        ],
        if al_truthy(&(peel)) {
            vec![
                sym("if"),
                vec![sym("!="), sym("cur"), 0],
                vec![sym("progn"), probe, next, vec![sym("while"), vec![sym("!="), sym("cur"), 0], probe, next]]
            ]
        } else {
            vec![sym("while"), vec![sym("!="), sym("cur"), 0], probe, next]
        },
        miss
    ]
}

/// Default hot symbol-table probe with peeled head node.
pub fn xa_air_rt_w2p_sym_probe(match_: Val, miss: Val) -> Val {
    xa_air_rt_w2p_sym_probe_opt(true, match_, miss)
}

/// Alien-S let* bindings computing `out` = non-zero iff any byte lane of qword `w` is an ASCII uppercase letter A-Z.
pub fn xa_air_rt_w2p_up_binds(w: Val, tv: Val, out: Val) -> Val {
    vec![
        vec![tv, sym("i64"), vec![sym("and"), w, 9187201950435737471]],
        vec![
            out,
            sym("i64"),
            vec![
                sym("and"),
                vec![sym("xor"), vec![sym("+"), tv, 4557430888798830399], vec![sym("+"), tv, 2676586395008836901]],
                vec![sym("xor"), vec![sym("or"), w, 9187201950435737471], -1]
            ]
        ]
    ]
}

/// Miss statement of a class lookup: case-folding lookups insert directly through rt_intern_buf_miss; raw lookups
/// tailcall compact cold helpers (rt_w2p_short_miss / rt_w2p_long_miss) that check ASCII A-Z once instead of
/// duplicating SWAR uppercase checks into every length arm, keeping hot lookup routines compact for I-cache and ELF diet.
pub fn xa_air_rt_w2p_cls_miss(fold: Val, nlen: Val, twin: Val, up_kind: Val) -> Val {
    let ins = vec![
        sym("tailcall"),
        "rt_intern_buf_miss",
        vec![sym("ptr->i64"), sym("bp")],
        nlen,
        vec![sym("and"), sym("h"), 16383],
        sym("h")
    ];
    let retry = vec![sym("tailcall"), twin, vec![sym("ptr->i64"), sym("bp")], sym("n")];
    if al_truthy(&(fold)) {
        ins
    } else if (up_kind == sym("byte")) {
        vec![sym("if"), vec![sym("u<"), vec![sym("-"), sym("lw"), 65], 26], retry, ins]
    } else if (up_kind == sym("w1")) {
        vec![
            sym("tailcall"),
            "rt_w2p_short_miss",
            vec![sym("ptr->i64"), sym("bp")],
            nlen,
            sym("lw"),
            sym("h")
        ]
    } else if (up_kind == sym("w2")) {
        vec![
            sym("tailcall"),
            "rt_w2p_long_miss",
            vec![sym("ptr->i64"), sym("bp")],
            sym("n"),
            sym("lw"),
            sym("b"),
            sym("h")
        ]
    } else {
        retry
    }
}

/// One 1-imul keyed bijective lookup for 0..4B classes (where input fits in 32 bits and multiplier y is independent
/// of input bytes, so m = (x_expr ^ seed) * (y_expr | 1), h = m ^ (m >> 32) achieves full SAC avalanche across all
/// bucket/HAMT bits without 128-bit mul/umulh), then probes the bucket for `match` or runs `miss`.
pub fn xa_air_rt_w2p_sym_lookup_short(peel: Val, binds: Val, x_expr: Val, y_expr: Val, match_: Val, miss: Val) -> Val {
    cons(
        sym("let*"),
        cons(
            xa_air_rt_w2p_append(binds, vec![
                vec![
                    sym("seed"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0]
                ],
                vec![
                    sym("hm"),
                    sym("i64"),
                    vec![sym("*"), vec![sym("xor"), x_expr, sym("seed")], vec![sym("or"), y_expr, 1]]
                ],
                vec![sym("h"), sym("i64"), vec![sym("xor"), sym("hm"), vec![sym("shr"), sym("hm"), 32]]],
                vec![sym("cur"), sym("i64"), 0]
            ]),
            xa_air_rt_w2p_sym_probe_opt(peel, match_, miss)
        )
    )
}

/// One 128-bit wymix lookup for 5..16B names (64-bit packed inputs needing full 128-bit product mixing):
/// m = wymix(lw ^ seed, y), h = m ^ (m >> 32), then probes the bucket for `match` or runs `miss`.
pub fn xa_air_rt_w2p_sym_lookup(peel: Val, binds: Val, y: Val, match_: Val, miss: Val) -> Val {
    cons(
        sym("let*"),
        cons(
            xa_air_rt_w2p_append(binds, vec![
                vec![
                    sym("seed"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0]
                ],
                vec![sym("x"), sym("i64"), vec![sym("xor"), sym("lw"), sym("seed")]],
                vec![sym("y"), sym("i64"), y],
                vec![
                    sym("hm"),
                    sym("i64"),
                    vec![sym("xor"), vec![sym("*"), sym("x"), sym("y")], vec![sym("umulh"), sym("x"), sym("y")]]
                ],
                vec![sym("h"), sym("i64"), vec![sym("xor"), sym("hm"), vec![sym("shr"), sym("hm"), 32]]],
                vec![sym("cur"), sym("i64"), 0]
            ]),
            xa_air_rt_w2p_sym_probe_opt(peel, match_, miss)
        )
    )
}

/// Match test of the 1..4-byte classes: the stored name has length nlen and its word `sword` equals lw.
pub fn xa_air_rt_w2p_sym_match(nlen: Val, sword: Val) -> Val {
    vec![
        sym("and"),
        vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], nlen],
        vec![sym("=="), sword, sym("lw")]
    ]
}

/// Alien-S dispatch over length classes 0..7 for bp and n < 8 (when long-opt is non-nil, n >= 8 branches to long-opt).
/// 0..4B hashes lw with 1-imul keyed mix; 5..7B packs the overlapping u32 halves into 64-bit lw and hashes with
/// 128-bit wymix(lw ^ seed, seed + K + n) for unbiased SAC across all bits; fold=t SWAR-lowercases first.
pub fn xa_air_rt_w2p_intern_short_classes(fold: Val, str_safe: Val, long_opt: Val) -> Val {
    let peel = (if (!al_truthy(&(fold))) { str_safe } else { None });
    let cls4_7 = vec![
        sym("if"),
        vec![sym("=="), sym("n"), 4],
        xa_air_rt_w2p_sym_lookup_short(peel, xa_air_rt_w2p_cls_binds(fold, str_safe, 4), sym("lw"), vec![sym("+"), sym("seed"), 2135587865], xa_air_rt_w2p_sym_match(4, vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("nvp"), 14]]), xa_air_rt_w2p_cls_miss(fold, 4, "rt_w2p_intern_fold", sym("w1"))),
        xa_air_rt_w2p_sym_lookup(peel, if al_truthy(&(fold)) {
            cons(
                vec![
                    sym("w0"),
                    sym("i64"),
                    vec![
                        sym("or"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("bp"), 0]],
                        vec![
                            sym("shl"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i32"), vec![sym("ptr+"), sym("bp"), sym("n")], -4]
                            ],
                            32
                        ]
                    ]
                ],
                xa_air_rt_w2p_lc_binds(sym("w0"), sym("t1"), sym("lw"))
            )
        } else {
            vec![
                vec![
                    sym("lw"),
                    sym("i64"),
                    vec![
                        sym("or"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("bp"), 0]],
                        vec![
                            sym("shl"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i32"), vec![sym("ptr+"), sym("bp"), sym("n")], -4]
                            ],
                            32
                        ]
                    ]
                ]
            ]
        }, vec![sym("+"), vec![sym("+"), sym("seed"), sym("n")], 2135587861], vec![
            sym("and"),
            vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
            vec![
                sym("=="),
                vec![
                    sym("or"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("nvp"), 14]],
                    vec![
                        sym("shl"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load"), sym("i32"), vec![sym("ptr+"), sym("nvp"), sym("n")], 10]
                        ],
                        32
                    ]
                ],
                sym("lw")
            ]
        ], xa_air_rt_w2p_cls_miss(fold, sym("n"), "rt_w2p_intern_fold", sym("w1")))
    ];
    vec![
        sym("if"),
        vec![sym("u<"), sym("n"), 4],
        vec![
            sym("if"),
            vec![sym("=="), sym("n"), 3],
            xa_air_rt_w2p_sym_lookup_short(peel, xa_air_rt_w2p_cls_binds(fold, str_safe, 3), sym("lw"), vec![sym("+"), sym("seed"), 2135587864], xa_air_rt_w2p_sym_match(3, vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("nvp"), 14]]), xa_air_rt_w2p_cls_miss(fold, 3, "rt_w2p_intern_fold", sym("w1"))),
            vec![
                sym("if"),
                vec![sym("=="), sym("n"), 2],
                xa_air_rt_w2p_sym_lookup_short(peel, xa_air_rt_w2p_cls_binds(fold, str_safe, 2), sym("lw"), vec![sym("+"), sym("seed"), 2135587863], xa_air_rt_w2p_sym_match(2, vec![
                    sym("and"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("nvp"), 14]],
                    65535
                ]), xa_air_rt_w2p_cls_miss(fold, 2, "rt_w2p_intern_fold", sym("w1"))),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![sym("tailcall"), "rt_w2p_intern_empty", vec![sym("ptr->i64"), sym("bp")]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lw"),
                                sym("i64"),
                                if al_truthy(&(fold)) {
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("loadx"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_lc256"]]],
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), 0]],
                                            1,
                                            0
                                        ]
                                    ]
                                } else {
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), 0]]
                                }
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("lw"), 116],
                            vec![
                                sym("let"),
                                vec![vec![sym("tv"), sym("i64"), vec![sym("val->i64"), vec![sym("true")]]]],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("tv"), 0], vec![sym("!="), sym("tv"), 7]],
                                    vec![sym("ret"), vec![sym("i64->val"), sym("tv")]]
                                ]
                            ]
                        ],
                        xa_air_rt_w2p_sym_lookup_short(peel, None, sym("lw"), vec![sym("+"), sym("seed"), 2135587862], xa_air_rt_w2p_sym_match(1, vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("nvp"), 14]]), xa_air_rt_w2p_cls_miss(fold, 1, "rt_w2p_intern_fold", sym("byte")))
                    ]
                ]
            ]
        ],
        if long_opt.is_none() {
            cls4_7
        } else {
            vec![sym("if"), vec![sym("u>="), sym("n"), 8], long_opt, cls4_7]
        }
    ]
}

/// rt_w2p_intern_ptr_core (fold nil), the lock-free bucket-table lookup behind arbitrary-buffer interning, and its
/// case-folding twin rt_w2p_intern_fold (fold t): n >= 8 routes to rt_intern_buf_long / rt_w2p_intern_long_fold.
pub fn xa_air_rt_w2p_intern_ptr_routine(fold: Val) -> Val {
    vec![
        sym("routine"),
        (if al_truthy(&(fold)) { "rt_w2p_intern_fold" } else { "rt_w2p_intern_ptr_core" }),
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]]],
            xa_air_rt_w2p_intern_short_classes(fold, None, vec![
                sym("tailcall"),
                (if al_truthy(&(fold)) { "rt_w2p_intern_long_fold" } else { "rt_intern_buf_long" }),
                vec![sym("ptr->i64"), sym("bp")],
                sym("n")
            ])
        ]
    ]
}

/// rt_w2p_intern_str_short: compact frameless 2-arg n < 8 bucket-table lookup for known Alien string buffers
/// (miss path of rt_str_range_to_sym); omits n >= 8 and uses a masked 32-bit load for n == 3.
pub fn xa_air_rt_w2p_intern_str_short_routine() -> Val {
    vec![
        sym("routine"),
        "rt_w2p_intern_str_short",
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]]],
            xa_air_rt_w2p_intern_short_classes(None, true, None)
        ]
    ]
}

/// rt_str_range_to_sym, the fused (sym (slice s i j)) entry (overrides W1): frameless tag/bounds checks and
/// zero-taken-jump fall-through direct-mapped 1..7B cache hit (TC+81920, 1024x16B); 8..512B tailcalls
/// rt_intern_buf_long (probing C2 8..16B at TC+98304 and C3 17..32B at TC+106496).
pub fn xa_air_rt_w2p_srsym_routine() -> Val {
    vec![
        sym("routine"),
        "rt_str_range_to_sym",
        vec![vec![sym("s"), sym("val")], vec![sym("i"), sym("val")], vec![sym("j"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("p"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]],
                vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("i")]],
                vec![sym("wj"), sym("i64"), vec![sym("val->i64"), sym("j")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("or"), sym("p"), vec![sym("or"), sym("wi"), sym("wj")]], 7],
                    0
                ],
                vec![
                    sym("tailcall"),
                    "rt_w2p_srsym_slow",
                    vec![sym("i64->val"), vec![sym("-"), sym("p"), 14]],
                    vec![sym("i64->val"), sym("wi")],
                    vec![sym("i64->val"), sym("wj")]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], -8]],
                    vec![sym("si"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                    vec![sym("sj"), sym("i64"), vec![sym("sar"), sym("wj"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("u>"), sym("si"), sym("sj")], vec![sym("u>"), sym("sj"), sym("slen")]],
                    vec![
                        sym("tailcall"),
                        "rt_w2p_srsym_slow",
                        vec![sym("i64->val"), vec![sym("-"), sym("p"), 14]],
                        vec![sym("i64->val"), sym("wi")],
                        vec![sym("i64->val"), sym("wj")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("-"), sym("sj"), sym("si")]],
                        vec![sym("buf"), sym("i64"), vec![sym("+"), sym("p"), sym("si")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), vec![sym("-"), sym("n"), 1], 7],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("u<="), vec![sym("-"), sym("n"), 8], 504],
                                vec![sym("tailcall"), "rt_intern_buf_long", sym("buf"), sym("n")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("n"), 0],
                                vec![sym("tailcall"), "rt_w2p_intern_empty", sym("buf")]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_w2p_srsym_slow",
                                vec![sym("i64->val"), vec![sym("-"), sym("p"), 14]],
                                vec![sym("i64->val"), sym("wi")],
                                vec![sym("i64->val"), sym("wj")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), vec![sym("+"), sym("si"), 8], sym("slen")],
                        vec![sym("tailcall"), "rt_w2p_intern_str_short", sym("buf"), sym("n")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("raw"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("buf")], 0]],
                            vec![
                                sym("mask"),
                                sym("i64"),
                                vec![
                                    sym("loadx"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_mask8"]]],
                                    sym("n"),
                                    8,
                                    0
                                ]
                            ],
                            vec![
                                sym("key"),
                                sym("i64"),
                                vec![sym("or"), vec![sym("and"), sym("raw"), sym("mask")], vec![sym("shl"), sym("n"), 56]]
                            ],
                            vec![
                                sym("off"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("key"), -7046029254386353131], 50], 16368]
                            ],
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![
                                sym("ep"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                    1
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73712]], 0],
                                sym("ep")
                            ],
                            vec![sym("tailcall"), "rt_w2p_sym_c1_miss", sym("buf"), sym("n"), sym("key"), sym("off")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ent"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("tc"), 81920], sym("off")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("load"), sym("i64"), sym("ent"), 0], sym("key")],
                                vec![sym("tailcall"), "rt_w2p_sym_c1_miss", sym("buf"), sym("n"), sym("key"), sym("off")]
                            ],
                            vec![sym("ret"), vec![sym("load"), sym("val"), sym("ent"), 8]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// rt_w2p_intern_long_core (fold nil) and its case-folding twin rt_w2p_intern_long_fold (fold t), frameless 2-arg
/// 8..16-byte bucket-table lookups hashing lw = q[0], b = q[n-8] with [cur+16]==h filter and lowercase skip-fold.
pub fn xa_air_rt_w2p_intern_long_routine(fold: Val) -> Val {
    vec![
        sym("routine"),
        (if al_truthy(&(fold)) { "rt_w2p_intern_long_fold" } else { "rt_w2p_intern_long_core" }),
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]]],
            vec![
                sym("if"),
                vec![sym("u>"), sym("n"), 16],
                vec![
                    sym("tailcall"),
                    (if al_truthy(&(fold)) { "rt_w2p_intern_xlong_fold" } else { "rt_w2p_intern_xlong" }),
                    vec![sym("ptr->i64"), sym("bp")],
                    sym("n")
                ]
            ],
            xa_air_rt_w2p_sym_lookup((!al_truthy(&(fold))), if al_truthy(&(fold)) {
                cons(
                    vec![sym("wa"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 0]],
                    xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("wa"), sym("ta"), sym("lw")), cons(
                        vec![
                            sym("wb"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -8]
                        ],
                        xa_air_rt_w2p_lc_binds(sym("wb"), sym("tb"), sym("b"))
                    ))
                )
            } else {
                vec![
                    vec![sym("lw"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 0]],
                    vec![
                        sym("b"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -8]
                    ]
                ]
            }, vec![sym("xor"), sym("b"), vec![sym("+"), vec![sym("+"), sym("seed"), sym("n")], 2135587861]], vec![
                sym("and"),
                vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 14], sym("lw")],
                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], 6], sym("b")]
            ], xa_air_rt_w2p_cls_miss(fold, sym("n"), "rt_w2p_intern_long_fold", sym("w2")))
        ]
    ]
}

/// Final let* bindings of the n >= 17-byte hash, from the last two qwords la and lb and the absorbed acc.
pub fn xa_air_rt_w2p_sym_hash_tail() -> Val {
    vec![
        vec![sym("xa"), sym("i64"), vec![sym("xor"), sym("la"), sym("seed")]],
        vec![sym("yb"), sym("i64"), vec![sym("xor"), sym("lb"), sym("acc")]],
        vec![
            sym("hm"),
            sym("i64"),
            vec![sym("xor"), vec![sym("*"), sym("xa"), sym("yb")], vec![sym("umulh"), sym("xa"), sym("yb")]]
        ],
        vec![sym("h"), sym("i64"), vec![sym("xor"), sym("hm"), vec![sym("shr"), sym("hm"), 32]]]
    ]
}

/// Alien-S let* binding h, the keyed wymix hash of the n >= 17-byte name at buf, around `body`: acc = seed + K + n
/// absorbs each prefix qword before the last 16 bytes via keyed 128-bit wymix(acc, q ^ seed), then finishes with
/// 128-bit keyed wymix(q[n-16] ^ seed, q[n-8] ^ acc), h = m ^ (m >> 32).
pub fn xa_air_rt_w2p_sym_hash_let(fold: Val, body: Val) -> Val {
    vec![
        sym("let*"),
        vec![
            vec![
                sym("seed"),
                sym("i64"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0]
            ],
            vec![sym("acc"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("seed"), sym("n")], 2135587861]],
            vec![sym("p"), sym("i64"), sym("buf")],
            vec![sym("e"), sym("i64"), vec![sym("+"), sym("buf"), vec![sym("-"), sym("n"), 16]]]
        ],
        vec![
            sym("while"),
            vec![sym("u<"), sym("p"), sym("e")],
            vec![
                sym("let*"),
                if al_truthy(&(fold)) {
                    cons(
                        vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0]],
                        xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("w"), sym("t1"), sym("lw")), vec![vec![sym("x"), sym("i64"), vec![sym("xor"), sym("lw"), sym("seed")]]])
                    )
                } else {
                    vec![
                        vec![
                            sym("x"),
                            sym("i64"),
                            vec![sym("xor"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0], sym("seed")]
                        ]
                    ]
                },
                vec![
                    sym("set!"),
                    sym("acc"),
                    vec![sym("xor"), vec![sym("*"), sym("acc"), sym("x")], vec![sym("umulh"), sym("acc"), sym("x")]]
                ],
                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 8]]
            ]
        ],
        cons(
            sym("let*"),
            cons(
                if al_truthy(&(fold)) {
                    cons(
                        vec![sym("wa"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0]],
                        xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("wa"), sym("ta"), sym("la")), cons(
                            vec![sym("wb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 8]],
                            xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("wb"), sym("tb"), sym("lb")), xa_air_rt_w2p_sym_hash_tail())
                        ))
                    )
                } else {
                    cons(
                        vec![sym("la"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0]],
                        cons(
                            vec![sym("lb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 8]],
                            xa_air_rt_w2p_sym_hash_tail()
                        )
                    )
                },
                body
            )
        )
    ]
}

/// rt_w2p_sym_hash, the case-folding n >= 17-byte name hash (rt_w2p_intern_xlong_fold and the cold string->symbol path).
pub fn xa_air_rt_w2p_sym_hash_routine() -> Val {
    vec![
        sym("routine"),
        "rt_w2p_sym_hash",
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        xa_air_rt_w2p_sym_hash_let(true, vec![vec![sym("ret"), sym("h")]])
    ]
}

/// rt_w2p_intern_xlong_core: compact frameless 2-arg bucket lookup for 17..32B names (miss path of C3 cache).
/// Handles 17..24B (3 qwords, 0 loops) and 25..32B (4 qwords, 0 loops) with [cur+16]==h filtering and zero spills.
pub fn xa_air_rt_w2p_intern_xlong_core_routine() -> Val {
    vec![
        sym("routine"),
        "rt_w2p_intern_xlong_core",
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("u<="), sym("n"), 24],
            vec![
                sym("let*"),
                vec![
                    vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                    vec![
                        sym("seed"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0]
                    ],
                    vec![sym("acc0"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("seed"), sym("n")], 2135587861]],
                    vec![
                        sym("x0"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("bp"), 0], sym("seed")]
                    ],
                    vec![
                        sym("acc1"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("*"), sym("acc0"), sym("x0")], vec![sym("umulh"), sym("acc0"), sym("x0")]]
                    ],
                    vec![sym("e"), sym("ptr"), vec![sym("ptr+"), sym("bp"), vec![sym("-"), sym("n"), 16]]],
                    vec![
                        sym("xa"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("e"), 0], sym("seed")]
                    ],
                    vec![
                        sym("yb"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("e"), 8], sym("acc1")]
                    ],
                    vec![
                        sym("hm"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("*"), sym("xa"), sym("yb")], vec![sym("umulh"), sym("xa"), sym("yb")]]
                    ],
                    vec![sym("h"), sym("i64"), vec![sym("xor"), sym("hm"), vec![sym("shr"), sym("hm"), 32]]],
                    vec![sym("cur"), sym("i64"), 0]
                ],
                cons(
                    sym("progn"),
                    xa_air_rt_w2p_sym_probe_opt(None, vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), sym("nvp"), 14],
                            vec![sym("load"), sym("i64"), sym("bp"), 0]
                        ],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], -2],
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -16]
                        ],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], 6],
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -8]
                        ]
                    ], vec![sym("tailcall"), "rt_w2p_xlong_miss", vec![sym("ptr->i64"), sym("bp")], sym("n"), sym("h")])
                )
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                    vec![
                        sym("seed"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0]
                    ],
                    vec![sym("acc0"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("seed"), sym("n")], 2135587861]],
                    vec![
                        sym("x0"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("bp"), 0], sym("seed")]
                    ],
                    vec![
                        sym("acc1"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("*"), sym("acc0"), sym("x0")], vec![sym("umulh"), sym("acc0"), sym("x0")]]
                    ],
                    vec![
                        sym("x1"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("bp"), 8], sym("seed")]
                    ],
                    vec![
                        sym("acc2"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("*"), sym("acc1"), sym("x1")], vec![sym("umulh"), sym("acc1"), sym("x1")]]
                    ],
                    vec![sym("e"), sym("ptr"), vec![sym("ptr+"), sym("bp"), vec![sym("-"), sym("n"), 16]]],
                    vec![
                        sym("xa"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("e"), 0], sym("seed")]
                    ],
                    vec![
                        sym("yb"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("e"), 8], sym("acc2")]
                    ],
                    vec![
                        sym("hm"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("*"), sym("xa"), sym("yb")], vec![sym("umulh"), sym("xa"), sym("yb")]]
                    ],
                    vec![sym("h"), sym("i64"), vec![sym("xor"), sym("hm"), vec![sym("shr"), sym("hm"), 32]]],
                    vec![sym("cur"), sym("i64"), 0]
                ],
                cons(
                    sym("progn"),
                    xa_air_rt_w2p_sym_probe_opt(None, vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), sym("nvp"), 14],
                            vec![sym("load"), sym("i64"), sym("bp"), 0]
                        ],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), sym("nvp"), 22],
                            vec![sym("load"), sym("i64"), sym("bp"), 8]
                        ],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], -2],
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -16]
                        ],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], 6],
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -8]
                        ]
                    ], vec![sym("tailcall"), "rt_w2p_xlong_miss", vec![sym("ptr->i64"), sym("bp")], sym("n"), sym("h")])
                )
            ]
        ]
    ]
}

/// Compact cold raw-miss helpers shared across 2..7B, 8..16B, and 17..32B symbol lookups: skip the redundant
/// case-folding bucket walk whenever the input bytes contain zero ASCII A-Z characters.
pub fn xa_air_rt_w2p_raw_miss_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_short_miss",
            vec![
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("lw"), sym("i64")],
                vec![sym("h"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                xa_air_rt_w2p_up_binds(sym("lw"), sym("tu1"), sym("up1")),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("up1"), 0],
                    vec![
                        sym("tailcall"),
                        "rt_intern_buf_miss",
                        sym("buf"),
                        sym("n"),
                        vec![sym("and"), sym("h"), 16383],
                        sym("h")
                    ],
                    vec![sym("tailcall"), "rt_w2p_intern_fold", sym("buf"), sym("n")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_long_miss",
            vec![
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("lw"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("h"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                xa_air_rt_w2p_append(xa_air_rt_w2p_up_binds(sym("lw"), sym("tu1"), sym("up1")), xa_air_rt_w2p_up_binds(sym("b"), sym("tu2"), sym("up2"))),
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("or"), sym("up1"), sym("up2")], 0],
                    vec![
                        sym("tailcall"),
                        "rt_intern_buf_miss",
                        sym("buf"),
                        sym("n"),
                        vec![sym("and"), sym("h"), 16383],
                        sym("h")
                    ],
                    vec![sym("tailcall"), "rt_w2p_intern_long_fold", sym("buf"), sym("n")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_xlong_miss",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("i64"), sym("buf")],
                    vec![sym("e"), sym("i64"), vec![sym("+"), sym("buf"), vec![sym("-"), sym("n"), 8]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("p"), sym("e")],
                    vec![
                        sym("let*"),
                        cons(
                            vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0]],
                            xa_air_rt_w2p_up_binds(sym("w"), sym("tu"), sym("u"))
                        ),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("u"), 0],
                            vec![sym("tailcall"), "rt_w2p_intern_xlong_fold", sym("buf"), sym("n")]
                        ]
                    ],
                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 8]]
                ],
                vec![
                    sym("let*"),
                    cons(
                        vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0]],
                        xa_air_rt_w2p_up_binds(sym("w"), sym("tu"), sym("u"))
                    ),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("u"), 0],
                        vec![
                            sym("tailcall"),
                            "rt_intern_buf_miss",
                            sym("buf"),
                            sym("n"),
                            vec![sym("and"), sym("h"), 16383],
                            sym("h")
                        ],
                        vec![sym("tailcall"), "rt_w2p_intern_xlong_fold", sym("buf"), sym("n")]
                    ]
                ]
            ]
        ]
    ]
}

/// rt_w2p_intern_xlong, the frameless n >= 17 lookup: 17..32B tailcalls loop-free hash-filtered rt_w2p_intern_xlong_core.
pub fn xa_air_rt_w2p_intern_xlong_routine() -> Val {
    vec![
        sym("routine"),
        "rt_w2p_intern_xlong",
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("u<="), sym("n"), 32],
            vec![sym("tailcall"), "rt_w2p_intern_xlong_core", sym("buf"), sym("n")]
        ],
        vec![
            sym("if"),
            vec![sym("u>"), sym("n"), 1024],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_w2p_sb_sym_cap"]
            ]
        ],
        xa_air_rt_w2p_sym_hash_let(None, vec![
            vec![
                sym("let"),
                vec![
                    vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                    vec![sym("cur"), sym("i64"), 0]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("loadx"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                                ],
                                vec![sym("and"), sym("h"), 16383],
                                8,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                                        vec![sym("shl"), vec![sym("and"), sym("h"), 16383], 3]
                                    ]
                                ],
                                0
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("h")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nvp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![
                                            sym("=="),
                                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], -2],
                                            sym("la")
                                        ],
                                        vec![
                                            sym("=="),
                                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], 6],
                                            sym("lb")
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("j"), sym("i64"), 0],
                                            vec![sym("jn"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("n"), 9], 3]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("j"), sym("jn")],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("!="),
                                                    vec![sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8, 0],
                                                    vec![sym("loadx"), sym("i64"), sym("nvp"), sym("j"), 8, 14]
                                                ],
                                                vec![sym("tailcall"), "rt_w2p_intern_xlong_fold", vec![sym("ptr->i64"), sym("bp")], sym("n")]
                                            ],
                                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("cur"), 3]]]
                                    ],
                                    vec![sym("tailcall"), "rt_w2p_intern_xlong_fold", vec![sym("ptr->i64"), sym("bp")], sym("n")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]
                    ]
                ],
                vec![sym("tailcall"), "rt_w2p_intern_xlong_fold", vec![sym("ptr->i64"), sym("bp")], sym("n")]
            ]
        ])
    ]
}

/// Case-folding n >= 17 lookup (rt_w2p_intern_xlong's retry): hashes via rt_w2p_sym_hash, then compares each
/// qword SWAR-lowercased so mixed-case long symbols hit directly without deferring to rt_w2p_intern_ci.
pub fn xa_air_rt_w2p_intern_xlong_fold_routine() -> Val {
    vec![
        sym("routine"),
        "rt_w2p_intern_xlong_fold",
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("h"), sym("i64"), vec![sym("call"), "rt_w2p_sym_hash", sym("buf"), sym("n")]],
                vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                vec![sym("cur"), sym("i64"), 0]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![
                            sym("loadx"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ],
                            vec![sym("and"), sym("h"), 16383],
                            8,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![
                                    sym("+"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                                    vec![sym("shl"), vec![sym("and"), sym("h"), 16383], 3]
                                ]
                            ],
                            0
                        ]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("!="), sym("cur"), 0],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("h")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("nvp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("j"), sym("i64"), 0],
                                    vec![sym("jn"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("n"), 1], 3]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("j"), sym("jn")],
                                    vec![
                                        sym("let*"),
                                        cons(
                                            vec![sym("w"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8, 0]],
                                            xa_air_rt_w2p_lc_binds(sym("w"), sym("t1"), sym("lw"))
                                        ),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("lw"), vec![sym("loadx"), sym("i64"), sym("nvp"), sym("j"), 8, 14]],
                                            vec![sym("tailcall"), "rt_w2p_intern_ci", vec![sym("ptr->i64"), sym("bp")], sym("n"), sym("h")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                ],
                                vec![
                                    sym("let*"),
                                    cons(
                                        vec![
                                            sym("wt"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -8]
                                        ],
                                        xa_air_rt_w2p_lc_binds(sym("wt"), sym("tt"), sym("lwt"))
                                    ),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("=="),
                                            sym("lwt"),
                                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("nvp"), sym("n")], 6]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("cur"), 3]]]
                                    ],
                                    vec![sym("tailcall"), "rt_w2p_intern_ci", vec![sym("ptr->i64"), sym("bp")], sym("n"), sym("h")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("cur"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]
                ]
            ],
            vec![
                sym("tailcall"),
                "rt_intern_buf_miss",
                vec![sym("ptr->i64"), sym("bp")],
                sym("n"),
                vec![sym("and"), sym("h"), 16383],
                sym("h")
            ]
        ]
    ]
}

/// Compact Wave 2 symbol interning tail routines (part 1).
// local
fn xa_air_rt_w2p_stail_g_1() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_sym_c1_miss",
            vec![vec![sym("$x7"), sym("buf"), sym("n"), sym("key"), sym("off")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("res"), sym("val"), vec![sym("call"), "rt_w2p_intern_str_short", sym("buf"), sym("n")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7], 3],
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 1],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("ep"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                1
                            ],
                            sym("cur_ep"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73712]], 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), sym("cur_ep"), sym("ep")],
                            vec![
                                sym("$x12"),
                                sym("cur_ep"),
                                vec![
                                    sym("memset"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 81920]],
                                    vec![sym("trunc"), sym("i8"), 0],
                                    16384
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73712]],
                                0,
                                sym("ep")
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ent"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("tc"), 81920], sym("off")]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("ent"), 0, sym("key")],
                            vec![sym("store"), sym("val"), sym("ent"), 8, sym("res")]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sym_c1_ptr_miss",
            vec![vec![sym("$x7"), sym("buf"), sym("n"), sym("key"), sym("off")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("res"), sym("val"), vec![sym("call"), "rt_w2p_intern_ptr_core", sym("buf"), sym("n")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7], 3],
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 1],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("ep"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                1
                            ],
                            sym("cur_ep"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73712]], 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), sym("cur_ep"), sym("ep")],
                            vec![
                                sym("$x12"),
                                sym("cur_ep"),
                                vec![
                                    sym("memset"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 81920]],
                                    vec![sym("trunc"), sym("i8"), 0],
                                    16384
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73712]],
                                0,
                                sym("ep")
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ent"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("tc"), 81920], sym("off")]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("ent"), 0, sym("key")],
                            vec![sym("store"), sym("val"), sym("ent"), 8, sym("res")]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sym_c2_miss",
            vec![vec![sym("$x7"), sym("buf"), sym("n"), sym("q0"), sym("q1"), sym("off")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("res"), sym("val"), vec![sym("call"), "rt_w2p_intern_long_core", sym("buf"), sym("n")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7], 3],
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 1],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("ep"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                1
                            ],
                            sym("cur_ep"),
                            vec![sym("$x6"), vec![sym("+"), sym("tc"), 73720], 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), sym("cur_ep"), sym("ep")],
                            vec![
                                sym("$x12"),
                                sym("cur_ep"),
                                vec![
                                    sym("memset"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 98304]],
                                    vec![sym("trunc"), sym("i8"), 0],
                                    16384
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73720]],
                                0,
                                sym("ep")
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("ent"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("$x40"), sym("tc"), 98304, sym("off")]]]],
                            vec![sym("$x3"), sym("ent"), 0, sym("q0"), 8, sym("q1"), 16, sym("n")],
                            vec![sym("store"), sym("val"), sym("ent"), 24, sym("res")]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sym_c3_miss",
            vec![vec![sym("$x7"), sym("buf"), sym("n"), sym("q0"), sym("q1"), sym("q2"), sym("q3")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("res"), sym("val"), vec![sym("call"), "rt_w2p_intern_xlong_core", sym("buf"), sym("n")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7], 3],
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 1],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("ep"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                1
                            ],
                            sym("cur_ep"),
                            vec![sym("$x6"), vec![sym("+"), sym("tc"), 73720], 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), sym("cur_ep"), sym("ep")],
                            vec![
                                sym("$x12"),
                                sym("cur_ep"),
                                vec![
                                    sym("memset"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 98304]],
                                    vec![sym("trunc"), sym("i8"), 0],
                                    16384
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73720]],
                                0,
                                sym("ep")
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("$x2"),
                                    sym("h"),
                                    vec![
                                        sym("*"),
                                        vec![
                                            sym("xor"),
                                            vec![sym("xor"), sym("q0"), vec![sym("shl"), sym("q1"), 5]],
                                            vec![
                                                sym("xor"),
                                                vec![sym("shl"), sym("q2"), 11],
                                                vec![sym("xor"), vec![sym("shl"), sym("q3"), 17], sym("n")]
                                            ]
                                        ],
                                        -7046029254386353131
                                    ],
                                    sym("off"),
                                    vec![sym("$x21"), sym("h"), 51, 8128]
                                ],
                                vec![
                                    sym("ent"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("$x40"), sym("tc"), 106496, sym("off")]]
                                ]
                            ],
                            vec![sym("$x3"), sym("ent"), 0, sym("q0"), 8, sym("q1"), 16, sym("q2"), 24, sym("q3"), 32, sym("n")],
                            vec![sym("store"), sym("val"), sym("ent"), 40, sym("res")]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_intern_buf_long",
            vec![vec![sym("$x7"), sym("buf"), sym("n")]],
            sym("val"),
            vec![
                sym("$x11"),
                vec![sym("u>"), sym("n"), 16],
                vec![sym("$x16"), vec![sym("u>"), sym("n"), 32], "rt_w2p_intern_xlong", sym("buf"), sym("n")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                        vec![
                            sym("$x2"),
                            sym("q0"),
                            vec![sym("load"), sym("i64"), sym("bp"), 0],
                            sym("q1"),
                            vec![sym("load"), sym("i64"), sym("bp"), 8],
                            sym("q2"),
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -16],
                            sym("q3"),
                            vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -8],
                            sym("off"),
                            vec![
                                sym("$x21"),
                                vec![
                                    sym("*"),
                                    vec![
                                        sym("xor"),
                                        vec![sym("xor"), sym("q0"), vec![sym("shl"), sym("q1"), 5]],
                                        vec![
                                            sym("xor"),
                                            vec![sym("shl"), sym("q2"), 11],
                                            vec![sym("xor"), vec![sym("shl"), sym("q3"), 17], sym("n")]
                                        ]
                                    ],
                                    -7046029254386353131
                                ],
                                51,
                                8128
                            ],
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("ep"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("!="), vec![sym("$x6"), vec![sym("+"), sym("tc"), 73720], 0], sym("ep")],
                        "rt_w2p_sym_c3_miss",
                        sym("buf"),
                        sym("n"),
                        sym("q0"),
                        sym("q1"),
                        sym("q2"),
                        sym("q3")
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ent"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("$x40"), sym("tc"), 106496, sym("off")]]
                            ]
                        ],
                        vec![
                            sym("$x14"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 32], sym("n")],
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 0], sym("q0")],
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 8], sym("q1")],
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 16], sym("q2")],
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 24], sym("q3")]
                            ],
                            vec![sym("load"), sym("val"), sym("ent"), 40]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w2p_sym_c3_miss",
                            sym("buf"),
                            sym("n"),
                            sym("q0"),
                            sym("q1"),
                            sym("q2"),
                            sym("q3")
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                    vec![
                        sym("$x2"),
                        sym("q0"),
                        vec![sym("load"), sym("i64"), sym("bp"), 0],
                        sym("q1"),
                        vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("bp"), sym("n")], -8],
                        sym("off"),
                        vec![
                            sym("$x21"),
                            vec![
                                sym("*"),
                                vec![sym("xor"), vec![sym("xor"), sym("q0"), vec![sym("shl"), sym("q1"), 5]], sym("n")],
                                -7046029254386353131
                            ],
                            51,
                            8160
                        ],
                        sym("tc"),
                        vec![sym("tc-load"), sym("base")],
                        sym("ep"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                            1
                        ]
                    ]
                ],
                vec![
                    sym("$x16"),
                    vec![sym("!="), vec![sym("$x6"), vec![sym("+"), sym("tc"), 73720], 0], sym("ep")],
                    "rt_w2p_sym_c2_miss",
                    sym("buf"),
                    sym("n"),
                    sym("q0"),
                    sym("q1"),
                    sym("off")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ent"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("$x40"), sym("tc"), 98304, sym("off")]]]],
                    vec![
                        sym("$x14"),
                        vec![
                            sym("and"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 16], sym("n")],
                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 0], sym("q0")],
                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 8], sym("q1")]
                        ],
                        vec![sym("load"), sym("val"), sym("ent"), 24]
                    ],
                    vec![sym("tailcall"), "rt_w2p_sym_c2_miss", sym("buf"), sym("n"), sym("q0"), sym("q1"), sym("off")]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 symbol interning tail routines (part 2).
// local
fn xa_air_rt_w2p_stail_g_2() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_intern_buf_ptr",
            vec![vec![sym("$x7"), sym("buf"), sym("n")]],
            sym("val"),
            vec![
                sym("if"),
                vec![sym("u>="), sym("n"), 8],
                vec![sym("tailcall"), "rt_intern_buf_long", sym("buf"), sym("n")]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("n"), 0],
                vec![sym("tailcall"), "rt_w2p_intern_empty", sym("buf")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                    vec![sym("raw"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("n"), 4],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("n"), 3],
                        vec![
                            sym("set!"),
                            sym("raw"),
                            vec![
                                sym("or"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("bp"), 0]],
                                vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), 2]], 16]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 2],
                            vec![
                                sym("$x10"),
                                sym("raw"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("bp"), 0]],
                                sym("raw"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), 0]]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("n"), 4],
                        vec![
                            sym("$x10"),
                            sym("raw"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("bp"), 0]],
                            sym("raw"),
                            vec![
                                sym("$x20"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("bp"), 0]],
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i32"), vec![sym("ptr+"), sym("bp"), sym("n")], -4]
                                ],
                                vec![sym("shl"), vec![sym("-"), sym("n"), 4], 3]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("key"),
                        vec![sym("or"), sym("raw"), vec![sym("shl"), sym("n"), 56]],
                        sym("off"),
                        vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("key"), -7046029254386353131], 50], 16368],
                        sym("tc"),
                        vec![sym("tc-load"), sym("base")],
                        sym("ep"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                            1
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73712]], 0],
                            sym("ep")
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ent"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("tc"), 81920], sym("off")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("ent"), 0], sym("key")],
                                vec![sym("ret"), vec![sym("load"), sym("val"), sym("ent"), 8]]
                            ]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w2p_sym_c1_ptr_miss", sym("buf"), sym("n"), sym("key"), sym("off")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_intern_buf",
            vec![vec![sym("$x7"), sym("buf"), sym("n")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
        ],
        vec![
            sym("routine"),
            "rt_b_string_to_symbol",
            vec![vec![sym("s"), sym("val")]],
            sym("val"),
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2], "rt_w2p_s2sym_bad"],
                vec![
                    sym("let"),
                    vec![vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]],
                    vec![
                        sym("$x16"),
                        vec![sym("u<"), sym("slen"), 8],
                        "rt_intern_buf_ptr",
                        vec![sym("+"), sym("ws"), 14],
                        sym("slen")
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("u<="), sym("slen"), 512],
                            vec![
                                sym("!="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                    0
                                ],
                                0
                            ],
                            vec![sym(">"), vec![sym("tc-load"), sym("arena-depth")], 0]
                        ],
                        "rt_intern_buf_long",
                        vec![sym("+"), sym("ws"), 14],
                        sym("slen")
                    ],
                    vec![sym("tailcall"), "rt_w2p_s2sym_cold", sym("s"), sym("slen")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_s2sym_bad",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_err_not_str"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sb_sym_cap",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_sandbox_mem_err"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w2p_s2sym_cold",
            vec![vec![sym("s"), sym("val")], vec![sym("slen"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("slen"), 1024],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("tailcall"), "rt_w2p_sb_sym_cap"]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("h"),
                        vec![
                            sym("call"),
                            "rt_w2p_sym_hash",
                            vec![sym("+"), vec![sym("val->i64"), sym("s")], 14],
                            sym("slen")
                        ],
                        sym("bkt"),
                        vec![sym("and"), sym("h"), 16383]
                    ],
                    vec![
                        sym("found"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_w2p_sym_find_bucket",
                            sym("bkt"),
                            vec![sym("+"), vec![sym("val->i64"), sym("s")], 14],
                            sym("slen"),
                            sym("h"),
                            1
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("val->i64"), sym("found")], 7],
                    vec![sym("ret"), sym("found")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("nm"), sym("val"), vec![sym("call"), "rt_b_string_downcase", sym("s")]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 32]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![
                            sym("$x2"),
                            sym("slot_a"),
                            vec![
                                sym("+"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                                vec![sym("shl"), sym("bkt"), 3]
                            ],
                            sym("head"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, 8216],
                    vec![sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                    vec![sym("$x3"), sym("pp"), 16, sym("h"), 24, sym("head")],
                    vec![sym("call-void"), "rt_rem_slot", vec![sym("+"), sym("p"), 8], vec![sym("val->i64"), sym("nm")]],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                    vec![sym("call-void"), "rt_w2p_sym_young", sym("bkt")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_srsym_slow",
            vec![vec![sym("s"), sym("val")], vec![sym("i"), sym("val")], vec![sym("j"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x9"),
                vec![sym("wi"), vec![sym("val->i64"), sym("i")], sym("wj"), vec![sym("val->i64"), sym("j")]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wj"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("si"),
                        vec![sym("sar"), sym("wi"), 3],
                        sym("sj"),
                        vec![sym("sar"), sym("wj"), 3],
                        sym("ws"),
                        vec![sym("val->i64"), sym("s")],
                        sym("ts"),
                        vec![sym("and"), sym("ws"), 7],
                        sym("slen"),
                        0,
                        sym("is_slice"),
                        0
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ts"), 2],
                        vec![
                            sym("set!"),
                            sym("slen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("ts"), 5],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 0],
                                        248
                                    ],
                                    200
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("$x10"),
                                    sym("slen"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 24],
                                    sym("is_slice"),
                                    1
                                ]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("si"), 0],
                            vec![sym(">"), sym("si"), sym("sj")],
                            vec![sym(">"), sym("sj"), sym("slen")]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rlen"), sym("i64"), vec![sym("-"), sym("sj"), sym("si")]]],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("rlen"), 512],
                            vec![
                                sym("$x9"),
                                vec![sym("src"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("is_slice"), 0],
                                    vec![
                                        sym("set!"),
                                        sym("src"),
                                        vec![sym("+"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16], sym("si")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("sp"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 5]]
                                            ],
                                            vec![sym("bstr"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 8]],
                                            vec![sym("off"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 16]]
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("src"),
                                            vec![
                                                sym("+"),
                                                vec![
                                                    sym("+"),
                                                    vec![sym("-"), vec![sym("val->i64"), sym("bstr")], 2],
                                                    vec![sym("+"), 16, sym("off")]
                                                ],
                                                sym("si")
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_intern_buf_ptr", sym("src"), sym("rlen")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("tmp"), sym("val"), vec![sym("call"), "rt_str_range_to_str", sym("s"), sym("i"), sym("j")]]],
                                vec![sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Raw compact symbol interning tail routine group for w2_par.
// local
fn xa_air_rt_w2p_stail_raw() -> Val {
    append(xa_air_rt_w2p_stail_g_1(), xa_air_rt_w2p_stail_g_2())
}

/// Public export returning Wave 2 symbol interning tail routines (eagerly expanded).
pub fn xa_air_rt_w2p_sym_tail_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_stail_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Returns the symbol interning fast paths: rt_intern_buf_ptr, rt_w2p_intern_str_short, rt_intern_buf_long,
/// rt_w2p_intern_xlong with its 17..32B core and case-folding twins, rt_w2p_intern_empty, rt_intern_buf,
/// string->symbol, and the fused (sym (slice ...)) entry rt_str_range_to_sym with its slow path.
pub fn xa_air_rt_w2p_sym_routines() -> Val {
    cons(
        xa_air_rt_w2p_sym_hash_routine(),
        xa_air_rt_w2p_append(vec![
            vec![
                sym("routine"),
                "rt_w2p_intern_ci",
                vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("h"), sym("i64")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("found"),
                            sym("val"),
                            vec![
                                sym("call"),
                                "rt_w2p_sym_find_bucket",
                                vec![sym("and"), sym("h"), 16383],
                                sym("buf"),
                                sym("n"),
                                sym("h"),
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("val->i64"), sym("found")], 7],
                        vec![sym("ret"), sym("found")]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_intern_buf_miss",
                        sym("buf"),
                        sym("n"),
                        vec![sym("and"), sym("h"), 16383],
                        sym("h")
                    ]
                ]
            ],
            xa_air_rt_w2p_intern_xlong_fold_routine()
        ], cons(
            vec![
                sym("routine"),
                "rt_w2p_intern_empty",
                vec![vec![sym("buf"), sym("i64")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]], vec![sym("lw"), sym("i64"), 0]],
                    xa_air_rt_w2p_sym_lookup_short(None, None, sym("lw"), vec![sym("+"), sym("seed"), 2135587861], vec![sym("=="), vec![sym("load"), sym("i64"), sym("nvp"), 6], 0], xa_air_rt_w2p_cls_miss(true, 0, None, None))
                ]
            ],
            xa_air_rt_w2p_append(xa_air_rt_w2p_raw_miss_routines(), cons(
                xa_air_rt_w2p_intern_xlong_core_routine(),
                cons(
                    xa_air_rt_w2p_intern_xlong_routine(),
                    cons(
                        xa_air_rt_w2p_intern_long_routine(true),
                        cons(
                            xa_air_rt_w2p_intern_long_routine(None),
                            cons(
                                xa_air_rt_w2p_intern_str_short_routine(),
                                cons(
                                    xa_air_rt_w2p_intern_ptr_routine(true),
                                    cons(
                                        xa_air_rt_w2p_intern_ptr_routine(None),
                                        cons(xa_air_rt_w2p_srsym_routine(), xa_air_rt_w2p_sym_tail_routines())
                                    )
                                )
                            )
                        )
                    )
                )
            ))
        ))
    )
}

/// Compact Wave 2 actor runtime routines (part 1).
// local
fn xa_air_rt_w2p_actor_g_1() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_mon_alloc",
            None,
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "rt_mon_fl_lock"]],
                    vec![sym("fl"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_mon_freelist"]]]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("$x9"),
                    vec![sym("n"), vec![sym("load"), sym("i64"), sym("fl"), 0]],
                    vec![
                        sym("$x12"),
                        sym("n"),
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("fl"), 0, vec![sym("$x6"), sym("n"), 8]],
                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                            vec![sym("ret"), sym("n")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![sym("ret"), vec![sym("call"), "rt_perm_alloc", 16]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_mon_free",
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "rt_mon_fl_lock"]],
                    vec![sym("fl"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_mon_freelist"]]]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("n")],
                    8,
                    vec![sym("load"), sym("i64"), sym("fl"), 0]
                ],
                vec![sym("store"), sym("i64"), sym("fl"), 0, sym("n")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_actor_ensure_self",
            None,
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("tc"),
                    vec![sym("tc-load"), sym("base")],
                    sym("cur_act"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0]
                ],
                vec![sym("$x14"), vec![sym("!="), sym("cur_act"), 0], sym("cur_act")],
                vec![
                    sym("$x9"),
                    vec![
                        sym("tk"),
                        vec![sym("tc-load"), sym("thread-kind")],
                        sym("nid"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
                        sym("lid"),
                        0
                    ],
                    vec![sym("set!"), sym("lid"), vec![sym("and"), sym("tk"), 4294967295]],
                    vec![
                        sym("$x11"),
                        vec![sym("=="), sym("lid"), 0],
                        vec![
                            sym("set!"),
                            sym("lid"),
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 0],
                                vec![sym("call"), "rt_w2p_alloc_local_id"],
                                1
                            ]
                        ],
                        vec![
                            sym("tc-store"),
                            sym("thread-kind"),
                            vec![sym("or"), vec![sym("shl"), sym("nid"), 32], sym("lid")]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("act"), vec![sym("call"), "rt_perm_alloc", 120]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("act"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
                        ],
                        vec![sym("memset"), vec![sym("i64->ptr"), sym("act")], vec![sym("trunc"), sym("i8"), 0], 120],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0, sym("lid")],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, 1],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("$x2"),
                                    sym("alk"),
                                    vec![sym("sym-addr"), "rt_actor_lock"],
                                    sym("bkt"),
                                    vec![sym("and"), sym("lid"), 1023]
                                ],
                                vec![
                                    sym("slot"),
                                    sym("ptr"),
                                    vec![
                                        sym("i64->ptr"),
                                        vec![sym("+"), vec![sym("sym-addr"), "rt_actor_buckets"], vec![sym("shl"), sym("bkt"), 3]]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_lock", sym("alk")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("act")],
                                8,
                                vec![sym("load"), sym("i64"), sym("slot"), 0]
                            ],
                            vec![sym("store-rel"), sym("i64"), sym("slot"), 0, sym("act")],
                            vec![sym("call-void"), "rt_spin_unlock", sym("alk")]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0, sym("act")],
                        vec![sym("ret"), sym("act")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_actor_lookup",
            vec![vec![sym("local_id"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("lid"), vec![sym("and"), sym("local_id"), 4294967295], sym("cur"), 0],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("loadx"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                                vec![sym("and"), sym("lid"), 1023],
                                8,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sym-addr"), "rt_actor_buckets"],
                                        vec![sym("shl"), vec![sym("and"), sym("lid"), 1023], 3]
                                    ]
                                ],
                                0
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], sym("lid")],
                        vec![sym("ret"), sym("cur")]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_actor_unlink",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("lid"),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295],
                        sym("alk"),
                        vec![sym("sym-addr"), "rt_actor_lock"],
                        sym("bkt"),
                        vec![sym("and"), sym("lid"), 1023]
                    ],
                    vec![
                        sym("slot"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("+"), vec![sym("sym-addr"), "rt_actor_buckets"], vec![sym("shl"), sym("bkt"), 3]]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("alk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("slot"), 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("cur"), sym("act")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), sym("slot"), 0, sym("nxt")],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                    ],
                                    vec![sym("break")]
                                ]
                            ],
                            vec![sym("set!"), sym("prev"), sym("cur")],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("alk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_actor_push_msg",
            vec![vec![sym("$x7"), sym("act"), sym("msg")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]],
                    vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), sym("msg")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("hd"), vec![sym("load-acq"), sym("i64"), sym("ap"), 16]],
                        vec![
                            sym("$x11"),
                            vec![sym("=="), sym("hd"), 1],
                            vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                            vec![sym("ret")]
                        ],
                        vec![sym("store"), sym("i64"), sym("mp"), 0, sym("hd")],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                            vec![sym("cas"), sym("i64"), sym("ap"), 16, sym("hd"), sym("msg")],
                            vec![sym("if"), sym("ok"), vec![sym("break")]]
                        ]
                    ]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("and"), vec![sym("xadd"), sym("i64"), sym("ap"), 32, 2], 1],
                    vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 32], 129, 1, 0, 0, 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_actor_send_if_alive",
            vec![vec![sym("$x7"), sym("act"), sym("msg")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]],
                    vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), sym("msg")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("hd"), vec![sym("load-acq"), sym("i64"), sym("ap"), 16]],
                        vec![sym("if"), vec![sym("=="), sym("hd"), 1], vec![sym("ret"), 0]],
                        vec![sym("store"), sym("i64"), sym("mp"), 0, sym("hd")],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                            vec![sym("cas"), sym("i64"), sym("ap"), 16, sym("hd"), sym("msg")],
                            vec![sym("if"), sym("ok"), vec![sym("break")]]
                        ]
                    ]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("and"), vec![sym("xadd"), sym("i64"), sym("ap"), 32, 2], 1],
                    vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 32], 129, 1, 0, 0, 0]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_actor_drain_lifo",
            vec![vec![sym("act"), sym("i64")]],
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]],
                    vec![sym("cur"), sym("i64"), vec![sym("xchg"), sym("i64"), sym("ap"), 16, 0]]
                ],
                vec![sym("if"), vec![sym("=="), sym("cur"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![vec![sym("rev"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("rev")],
                            vec![sym("$x10"), sym("rev"), sym("cur"), sym("cur"), sym("nxt")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("ap"), 24, sym("rev")],
                    vec![sym("ret"), sym("rev")]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 actor runtime routines (part 2).
// local
fn xa_air_rt_w2p_actor_g_2() -> Val {
    vec![vec![sym("routine"), "rt_w2p_cap_copy_one", vec![
        vec![
            sym("$x7"),
            sym("vw"),
            sym("ns"),
            sym("hp"),
            sym("os"),
            sym("ob"),
            sym("n_used"),
            sym("memo_base"),
            sym("bump_slot"),
            sym("dst_tc")
        ]
    ], sym("i64"), vec![sym("let"), vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("vw"), 7]]], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("vw"), 7]],
        vec![sym("ret"), sym("vw")]
    ], vec![
        sym("$x9"),
        vec![sym("obj"), vec![sym("-"), sym("vw"), sym("tg")], sym("midx"), -1],
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("!="), sym("ns"), 0],
                vec![sym("u>="), sym("obj"), sym("ns")],
                vec![sym("u<"), sym("obj"), sym("hp")]
            ],
            vec![sym("set!"), sym("midx"), vec![sym("shr"), vec![sym("-"), sym("obj"), sym("ns")], 3]],
            vec![
                sym("$x15"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("os"), 0],
                    vec![sym("u>="), sym("obj"), sym("os")],
                    vec![sym("u<"), sym("obj"), sym("ob")]
                ],
                sym("midx"),
                vec![
                    sym("+"),
                    vec![sym("shr"), sym("n_used"), 3],
                    vec![sym("shr"), vec![sym("-"), sym("obj"), sym("os")], 3]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("midx"), 0],
            vec![
                sym("progn"),
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("tg"), 5],
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0], 248],
                            40
                        ]
                    ],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 2], vec![sym("=="), sym("tg"), 5]],
                    vec![
                        sym("let"),
                        vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("hdr"), 4], 0],
                                vec![sym("=="), vec![sym("and"), sym("hdr"), 248], 144]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("call"), "rt_w2p_sbin_register_tc", sym("dst_tc"), vec![sym("-"), sym("obj"), 16]],
                                    0
                                ],
                                vec![sym("ret"), -3]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("tg"), 5],
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0], 248],
                            176
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("pend"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("pend"), 0],
                                vec![sym("!="), sym("pend"), 1],
                                vec![sym("!="), sym("pend"), 2]
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pend"), 64]], 0, 1]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("vw")]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("mp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("memo_base"), vec![sym("shl"), sym("midx"), 3]]]
                ],
                vec![sym("cached"), sym("i64"), vec![sym("load"), sym("i64"), sym("mp"), 0]]
            ],
            vec![sym("if"), vec![sym("!="), sym("cached"), 0], vec![sym("ret"), sym("cached")]],
            vec![
                sym("$x8"),
                vec![
                    sym("hdr"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0],
                    sym("sub"),
                    vec![sym("and"), sym("hdr"), 248],
                    sym("totb"),
                    vec![sym("shr"), sym("hdr"), 8]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("tg"), 5], vec![sym("=="), sym("sub"), 40]],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("tg"), 5], vec![sym("=="), sym("sub"), 176]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("pend"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("pend"), 0],
                                vec![sym("!="), sym("pend"), 1],
                                vec![sym("!="), sym("pend"), 2]
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pend"), 64]], 0, 1]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("bump_slot")]],
                        vec![
                            sym("$x2"),
                            sym("dst"),
                            vec![sym("load"), sym("i64"), sym("bp"), 0],
                            sym("nv"),
                            vec![sym("or"), sym("dst"), sym("tg")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("bp"), 0, vec![sym("+"), sym("dst"), sym("totb")]],
                    vec![sym("store"), sym("i64"), sym("mp"), 0, sym("nv")],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("dst")],
                        vec![sym("i64->ptr"), sym("obj")],
                        sym("totb")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("tg"), 5], vec![sym("=="), sym("sub"), 176]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("pend2"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("dst")], 16]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("pend2"), 0],
                                    vec![sym("!="), sym("pend2"), 1],
                                    vec![sym("!="), sym("pend2"), 2]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("call"), "rt_w1s_fut_weak_reg_tc", sym("dst_tc"), sym("dst"), sym("pend2"), 0],
                                        0
                                    ],
                                    vec![sym("ret"), -3],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pend2"), 56]], 0, 1]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("nv")]
                ]
            ]
        ]
    ]]], vec![sym("routine"), "rt_w2p_copy_capture", vec![vec![sym("clo"), sym("val")], vec![sym("dst_tc"), sym("i64")]], sym("->"), vec![sym("val"), sym("i64"), sym("i64"), sym("i64")], vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![
        vec![
            sym("$x2"),
            sym("cw"),
            vec![sym("val->i64"), sym("clo")],
            sym("cobj"),
            vec![sym("-"), sym("cw"), 4],
            sym("ns"),
            vec![sym("tc-load"), sym("nursery-start")],
            sym("hp"),
            vec![sym("hp-get")],
            sym("os"),
            vec![sym("tc-load"), sym("old-start")],
            sym("ob"),
            vec![sym("tc-load"), sym("old-bump")]
        ],
        vec![
            sym("in_n"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), sym("ns"), 0],
                vec![sym("u>="), sym("cobj"), sym("ns")],
                vec![sym("u<"), sym("cobj"), sym("hp")]
            ]
        ],
        vec![
            sym("in_o"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), sym("os"), 0],
                vec![sym("u>="), sym("cobj"), sym("os")],
                vec![sym("u<"), sym("cobj"), sym("ob")]
            ]
        ]
    ], vec![
        sym("if"),
        vec![sym("not"), vec![sym("or"), sym("in_n"), sym("in_o")]],
        vec![sym("ret"), sym("clo"), 0, 0, 0]
    ], vec![sym("$x8"), vec![
        sym("n_used"),
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>"), sym("hp"), sym("ns")]],
            vec![sym("and"), vec![sym("+"), vec![sym("-"), sym("hp"), sym("ns")], 7], -8],
            0
        ],
        sym("o_used"),
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("ob"), sym("os")]],
            vec![sym("and"), vec![sym("+"), vec![sym("-"), sym("ob"), sym("os")], 7], -8],
            0
        ],
        sym("pgz"),
        vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096],
        sym("cap_sz0"),
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("arch-id")], 1],
            vec![sym("and"), vec![sym("$x40"), sym("n_used"), sym("o_used"), 16383], -16384],
            vec![sym("and"), vec![sym("$x40"), sym("n_used"), sym("o_used"), 4095], -4096]
        ],
        sym("cap_sz"),
        vec![sym("if"), vec![sym("u<"), sym("cap_sz0"), sym("pgz")], sym("pgz"), sym("cap_sz0")],
        sym("tot_map"),
        vec![sym("shl"), sym("cap_sz"), 1],
        sym("m"),
        vec![sym("sys"), sym("mmap"), 0, sym("tot_map"), 3, 34, -1, 0]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
        vec![sym("ret"), vec![None], -3, 0, 0]
    ], vec![
        sym("$x8"),
        vec![
            sym("memo_base"),
            vec![sym("+"), sym("m"), sym("cap_sz")],
            sym("bump_slot"),
            vec![sym("ptr->i64"), vec![sym("alloca"), 8]]
        ],
        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("bump_slot")], 0, sym("m")],
        vec![
            sym("$x9"),
            vec![
                sym("ncw"),
                vec![
                    sym("call"),
                    "rt_w2p_cap_copy_one",
                    sym("cw"),
                    sym("ns"),
                    sym("hp"),
                    sym("os"),
                    sym("ob"),
                    sym("n_used"),
                    sym("memo_base"),
                    sym("bump_slot"),
                    sym("dst_tc")
                ]
            ],
            vec![
                sym("$x11"),
                vec![sym("or"), vec![sym("=="), sym("ncw"), -1], vec![sym("=="), sym("ncw"), -3]],
                vec![sym("sys-void"), sym("munmap"), sym("m"), sym("tot_map")],
                vec![sym("ret"), vec![None], sym("ncw"), 0, 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("scan"), sym("m")],
                vec![
                    sym("while"),
                    vec![
                        sym("u<"),
                        sym("scan"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bump_slot")], 0]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("hdr"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scan")], 0],
                            sym("sub"),
                            vec![sym("and"), sym("hdr"), 248],
                            sym("totb"),
                            vec![sym("shr"), sym("hdr"), 8],
                            sym("sbeg"),
                            0,
                            sym("send"),
                            0
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 8],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("sbeg"), vec![sym("+"), sym("scan"), 8]],
                                vec![sym("set!"), sym("send"), vec![sym("+"), sym("scan"), 24]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("sub"), 24],
                                    vec![sym("=="), sym("sub"), 64],
                                    vec![sym("=="), sym("sub"), 120],
                                    vec![sym("=="), sym("sub"), 152],
                                    vec![sym("=="), sym("sub"), 176],
                                    vec![sym("=="), sym("sub"), 200]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("sbeg"), vec![sym("+"), sym("scan"), 8]],
                                    vec![sym("set!"), sym("send"), vec![sym("+"), sym("scan"), 16]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 168],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("sbeg"), vec![sym("+"), sym("scan"), 16]],
                                        vec![sym("set!"), sym("send"), vec![sym("+"), sym("scan"), 24]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sub"), 32],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("sbeg"), vec![sym("+"), sym("scan"), 32]],
                                            vec![sym("set!"), sym("send"), vec![sym("+"), sym("scan"), sym("totb")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("=="), sym("sub"), 104], vec![sym("=="), sym("sub"), 232]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("sbeg"), vec![sym("+"), sym("scan"), 16]],
                                                vec![sym("set!"), sym("send"), vec![sym("+"), sym("scan"), sym("totb")]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("p"), sym("i64"), sym("sbeg")]],
                            vec![
                                sym("while"),
                                vec![sym("u<"), sym("p"), sym("send")],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("ov"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0],
                                        sym("nv"),
                                        vec![
                                            sym("call"),
                                            "rt_w2p_cap_copy_one",
                                            sym("ov"),
                                            sym("ns"),
                                            sym("hp"),
                                            sym("os"),
                                            sym("ob"),
                                            sym("n_used"),
                                            sym("memo_base"),
                                            sym("bump_slot"),
                                            sym("dst_tc")
                                        ]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("or"), vec![sym("=="), sym("nv"), -1], vec![sym("=="), sym("nv"), -3]],
                                        vec![sym("sys-void"), sym("munmap"), sym("m"), sym("tot_map")],
                                        vec![sym("ret"), vec![None], sym("nv"), 0, 0]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0, sym("nv")]
                                ],
                                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 8]]
                            ]
                        ],
                        vec![sym("set!"), sym("scan"), vec![sym("+"), sym("scan"), sym("totb")]]
                    ]
                ]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("final_bump"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bump_slot")], 0],
                    sym("keep_end"),
                    vec![
                        sym("+"),
                        sym("m"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("arch-id")], 1],
                            vec![sym("and"), vec![sym("+"), vec![sym("-"), sym("final_bump"), sym("m")], 16383], -16384],
                            vec![sym("and"), vec![sym("+"), vec![sym("-"), sym("final_bump"), sym("m")], 4095], -4096]
                        ]
                    ],
                    sym("unmap_beg"),
                    sym("keep_end"),
                    sym("unmap_sz"),
                    vec![sym("-"), vec![sym("+"), sym("m"), sym("tot_map")], sym("unmap_beg")]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("unmap_sz"), 0],
                    vec![sym("sys-void"), sym("munmap"), sym("unmap_beg"), sym("unmap_sz")]
                ],
                vec![sym("ret"), vec![sym("i64->val"), sym("ncw")], sym("m"), sym("final_bump"), sym("keep_end")]
            ]
        ]
    ]]]], vec![
        sym("routine"),
        "rt_b_make_pid",
        vec![vec![sym("node"), sym("val")], vec![sym("local"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 8],
        vec![
            sym("$x9"),
            vec![sym("wn"), vec![sym("val->i64"), sym("node")], sym("wl"), vec![sym("val->i64"), sym("local")]],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
                    vec![sym("!="), vec![sym("and"), sym("wl"), 7], 0]
                ],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_pid_rng"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x9"),
                vec![sym("ni"), vec![sym("sar"), sym("wn"), 3], sym("li"), vec![sym("sar"), sym("wl"), 3]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("<"), sym("ni"), 0],
                        vec![sym("u>"), sym("ni"), 4294967295],
                        vec![sym("<"), sym("li"), 0],
                        vec![sym("u>"), sym("li"), 4294967295]
                    ],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_pid_rng"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("raw"),
                        vec![sym("or"), vec![sym("shl"), sym("ni"), 32], vec![sym("and"), sym("li"), 4294967295]],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", 16]
                    ],
                    vec![sym("$x3"), vec![sym("i64->ptr"), sym("p")], 0, 4168, 8, sym("raw")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ]
    ]]
}

/// Compact Wave 2 actor runtime routines (part 3).
// local
fn xa_air_rt_w2p_actor_g_3() -> Val {
    vec![vec![
        sym("routine"),
        "rt_b_pidp",
        vec![vec![sym("x"), sym("val")]],
        sym("val"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), vec![None]]],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("and"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                        248
                    ],
                    72
                ],
                vec![sym("ret"), vec![sym("true")]]
            ],
            vec![sym("ret"), vec![None]]
        ]
    ], vec![
        sym("routine"),
        "rt_b_self",
        None,
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 32],
        vec![sym("call"), "rt_w2p_actor_ensure_self"],
        vec![
            sym("$x8"),
            vec![
                sym("nid"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
                sym("lid"),
                vec![sym("and"), vec![sym("tc-load"), sym("thread-kind")], 4294967295],
                sym("raw"),
                vec![sym("or"), vec![sym("shl"), sym("nid"), 32], sym("lid")],
                sym("p"),
                vec![sym("call"), "rt_alloc", 16]
            ],
            vec![sym("$x3"), vec![sym("i64->ptr"), sym("p")], 0, 4168, 8, sym("raw")],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
        ]
    ], vec![sym("routine"), "rt_w2p_actor_exit_cleanup", vec![vec![sym("$x7"), sym("act"), sym("err_flag")]], sym("->"), None, vec![sym("call-void"), "rt_w2p_actor_unlink", sym("act")], vec![
        sym("$x9"),
        vec![sym("mlk"), vec![sym("+"), sym("act"), 48], sym("mons"), 0],
        vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, 0],
        vec![sym("set!"), sym("mons"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56]],
        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56, 0],
        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
        vec![
            sym("$x9"),
            vec![sym("pend_amsg"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 88]],
            vec![
                sym("$x12"),
                sym("pend_amsg"),
                vec![
                    sym("progn"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 88, 0],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("pend_amsg")]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("fcur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24, 0],
            vec![
                sym("while"),
                vec![sym("!="), sym("fcur"), 0],
                vec![
                    sym("$x9"),
                    vec![sym("nxt"), vec![sym("$x6"), sym("fcur"), 0]],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("fcur")],
                    vec![sym("set!"), sym("fcur"), sym("nxt")]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("lcur"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1]],
            vec![
                sym("while"),
                vec![sym("and"), vec![sym("!="), sym("lcur"), 0], vec![sym("!="), sym("lcur"), 1]],
                vec![
                    sym("$x9"),
                    vec![sym("nxt"), vec![sym("$x6"), sym("lcur"), 0]],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("lcur")],
                    vec![sym("set!"), sym("lcur"), sym("nxt")]
                ]
            ]
        ],
        vec![sym("call-void"), "rt_w2p_sbin_release_all", 1],
        vec![
            sym("let"),
            vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
            vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
            vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
            vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")]
        ],
        vec![
            sym("$x12"),
            sym("mons"),
            vec![
                sym("$x8"),
                vec![
                    sym("nid"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
                    sym("lid"),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295],
                    sym("raw_pid"),
                    vec![sym("or"), vec![sym("shl"), sym("nid"), 32], sym("lid")],
                    sym("mc"),
                    sym("mons")
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("mc"), 0],
                    vec![
                        sym("$x9"),
                        vec![sym("wid"), vec![sym("$x6"), sym("mc"), 0], sym("nxt"), vec![sym("$x6"), sym("mc"), 8]],
                        vec![sym("call-void"), "rt_w2p_mon_free", sym("mc")],
                        vec![
                            sym("$x9"),
                            vec![sym("wact"), vec![sym("call"), "rt_w2p_actor_lookup", sym("wid")]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("wact"), 0],
                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("wact")], 40], 0]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_w2p_msg_alloc", 0]]],
                                    vec![
                                        sym("$x12"),
                                        sym("enc"),
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("enc"), 24]]],
                                                vec![sym("plen"), sym("i64"), 33]
                                            ],
                                            vec![sym("store"), sym("i8"), sym("p"), 0, vec![sym("trunc"), sym("i8"), 5]],
                                            vec![sym("store"), sym("i8"), sym("p"), 1, vec![sym("trunc"), sym("i8"), 4]],
                                            vec![sym("store"), sym("i32"), sym("p"), 2, vec![sym("trunc"), sym("i32"), 4]],
                                            vec![sym("$x4"), sym("p"), 6, 100],
                                            vec![sym("$x4"), sym("p"), 7, 111],
                                            vec![sym("$x4"), sym("p"), 8, 119],
                                            vec![sym("$x4"), sym("p"), 9, 110],
                                            vec![sym("store"), sym("i8"), sym("p"), 10, vec![sym("trunc"), sym("i8"), 5]],
                                            vec![sym("store"), sym("i8"), sym("p"), 11, vec![sym("trunc"), sym("i8"), 8]],
                                            vec![sym("store"), sym("i64"), sym("p"), 12, sym("raw_pid")],
                                            vec![sym("store"), sym("i8"), sym("p"), 20, vec![sym("trunc"), sym("i8"), 5]],
                                            vec![sym("store"), sym("i8"), sym("p"), 21, vec![sym("trunc"), sym("i8"), 4]],
                                            vec![
                                                sym("$x13"),
                                                sym("err_flag"),
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i32"), sym("p"), 22, vec![sym("trunc"), sym("i32"), 6]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 26, vec![sym("trunc"), sym("i8"), 110]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 27, vec![sym("trunc"), sym("i8"), 111]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 28, vec![sym("trunc"), sym("i8"), 114]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 29, vec![sym("trunc"), sym("i8"), 109]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 30, vec![sym("trunc"), sym("i8"), 97]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 31, vec![sym("trunc"), sym("i8"), 108]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 32, vec![sym("trunc"), sym("i8"), 0]],
                                                    vec![sym("set!"), sym("plen"), 33]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i32"), sym("p"), 22, vec![sym("trunc"), sym("i32"), 5]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 26, vec![sym("trunc"), sym("i8"), 101]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 27, vec![sym("trunc"), sym("i8"), 114]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 28, vec![sym("trunc"), sym("i8"), 114]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 29, vec![sym("trunc"), sym("i8"), 111]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 30, vec![sym("trunc"), sym("i8"), 114]],
                                                    vec![sym("store"), sym("i8"), sym("p"), 31, vec![sym("trunc"), sym("i8"), 0]],
                                                    vec![sym("set!"), sym("plen"), 32]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("enc")], 16, sym("plen")],
                                            vec![
                                                sym("$x13"),
                                                vec![sym("call"), "rt_w2p_actor_send_if_alive", sym("wact"), sym("enc")],
                                                vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("mc"), sym("nxt")]
                    ]
                ]
            ]
        ]
    ]]]
}

/// Compact Wave 2 actor runtime routines (part 4).
// local
fn xa_air_rt_w2p_actor_g_4() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_actor_child_entry",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0, sym("act")],
                vec![
                    sym("impl"),
                    vec![sym("static"), vec![sym("progn")]],
                    vec![sym("linux"), vec![sym("call-void"), "rt_lib_thr_key_set", sym("tc")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("wclo"),
                            sym("val"),
                            vec![
                                sym("call"),
                                "rt_alloc_clo",
                                vec![sym("sym-addr"), "rt_w2p_apply_list_entry"],
                                0,
                                0,
                                vec![None]
                            ]
                        ],
                        vec![sym("res"), sym("val"), vec![sym("call-rt"), "rt_b_xa_try", sym("wclo")]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 63392]],
                        0,
                        0
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 96, 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("tag"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("res")], 5]],
                                    16
                                ]
                            ],
                            vec![
                                sym("$x2"),
                                sym("is_err"),
                                vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0], 0, 1],
                                sym("tc1"),
                                vec![sym("tc-load"), sym("base")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("$x6"), vec![sym("+"), sym("tc1"), 69632], 0], 0],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("ns"),
                                    vec![sym("tc-load"), sym("nursery-start")],
                                    sym("nsz"),
                                    vec![sym("tc-load"), sym("nursery-size")],
                                    sym("os"),
                                    vec![sym("tc-load"), sym("old-start")],
                                    sym("oe"),
                                    vec![sym("tc-load"), sym("old-end")],
                                    sym("alt_s"),
                                    vec![sym("tc-load"), sym("old-alt-start")],
                                    sym("alt_e"),
                                    vec![sym("tc-load"), sym("old-alt-end")],
                                    sym("rb"),
                                    vec![sym("tc-load"), sym("remset-buf")],
                                    sym("rc"),
                                    vec![sym("tc-load"), sym("remset-cap")]
                                ],
                                vec![sym("hp-set"), 0],
                                vec![sym("hl-set"), 0],
                                vec![sym("tc-store"), sym("nursery-start"), 0],
                                vec![sym("tc-store"), sym("nursery-end"), 0],
                                vec![sym("tc-store"), sym("nursery-size"), 0],
                                vec![sym("tc-store"), sym("old-start"), 0],
                                vec![sym("tc-store"), sym("old-end"), 0],
                                vec![sym("tc-store"), sym("old-bump"), 0],
                                vec![sym("tc-store"), sym("old-alt-start"), 0],
                                vec![sym("tc-store"), sym("old-alt-end"), 0],
                                vec![sym("tc-store"), sym("remset-buf"), 0],
                                vec![sym("tc-store"), sym("remset-count"), 0],
                                vec![sym("tc-store"), sym("remset-cap"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym(">"), sym("nsz"), 0]],
                                    vec![sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("alt_s"), 0],
                                        vec![sym("!="), sym("alt_s"), sym("os")],
                                        vec![sym("!="), sym("alt_s"), sym("ns")],
                                        vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                                    ],
                                    vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rc"), 0]],
                                    vec![sym("sys-void"), sym("munmap"), sym("rb"), vec![sym("shl"), sym("rc"), 3]]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w2p_actor_exit_cleanup", sym("act"), sym("is_err")]
                    ]
                ]
            ],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("progn")]],
                vec![
                    sym("linux"),
                    vec![sym("call-void"), "rt_ffi_cleanup_unwind", 0],
                    vec![sym("call-void"), "rt_lib_thr_key_clear", vec![sym("tc-load"), sym("base")]]
                ],
                vec![sym("apple"), vec![sym("call-void"), "rt_ffi_cleanup_unwind", 0]],
                vec![sym("android"), vec![sym("call-void"), "rt_ffi_cleanup_unwind", 0]]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("sb"),
                    vec![sym("$x6"), sym("act"), 64],
                    sym("ssz"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 72],
                    sym("tc"),
                    vec![sym("tc-load"), sym("base")],
                    sym("tid"),
                    vec![sym("call"), "rt_pal_thread_handle"]
                ],
                vec![sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
            ]
        ]
    ]
}

/// Compact Wave 2 actor runtime routines (sub-part 5.1).
// local
fn xa_air_rt_w2p_actor_g_5_s1() -> Val {
    vec![sym("$x9"), vec![sym("amsg"), vec![sym("call"), "rt_wire_encode", sym("args"), 256]], vec![sym("$x9"), vec![
        sym("lid"),
        vec![sym("call"), "rt_w2p_alloc_local_id"],
        sym("act"),
        vec![sym("call"), "rt_perm_alloc_try", 120]
    ], vec![
        sym("$x11"),
        vec![sym("=="), sym("act"), 0],
        vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
        vec![sym("call-void"), "rt_gc_oom"],
        vec![sym("ret"), vec![None]]
    ], vec![sym("impl"), vec![sym("apple"), vec![
        sym("$x8"),
        vec![
            sym("semi"),
            vec![sym("call"), "rt_w2p_semi_sz"],
            sym("nsz"),
            vec![sym("if"), vec![sym("u>"), sym("semi"), 2097152], 2097152, sym("semi")],
            sym("tc"),
            vec![sym("call"), "rt_w2p_alloc_thread_tc", sym("lid"), 1, sym("nsz"), 0, 0, 0, 0]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("tc"), 0],
            vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("let-mv"),
            vec![
                vec![sym("c_fn"), sym("val")],
                vec![sym("cap_b"), sym("i64")],
                vec![sym("cap_bump"), sym("i64")],
                vec![sym("cap_e"), sym("i64")]
            ],
            vec![sym("call"), "rt_w2p_copy_capture", sym("fn"), sym("tc")],
            vec![
                sym("$x11"),
                vec![sym("<"), sym("cap_b"), 0],
                vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ns0"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16],
                        sym("rb0"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 120],
                        sym("rc0"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 136]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("ns0"), 0],
                        vec![sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("rb0"), 0], vec![sym(">"), sym("rc0"), 0]],
                        vec![sym("sys-void"), sym("munmap"), sym("rb0"), vec![sym("shl"), sym("rc0"), 3]]
                    ]
                ],
                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cap_b"), -3],
                    vec![sym("call-void"), "rt_gc_oom"],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_msg_err"]]
                ],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("cap_b"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]]],
                    vec![sym("store"), sym("i64"), sym("tp"), 40, sym("cap_b")],
                    vec![sym("store"), sym("i64"), sym("tp"), 48, sym("cap_e")],
                    vec![sym("store"), sym("i64"), sym("tp"), 56, sym("cap_bump")],
                    vec![sym("store"), sym("i64"), sym("tp"), 64, 0],
                    vec![sym("store"), sym("i64"), sym("tp"), 72, 0]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]]],
                vec![sym("memset"), sym("ap"), vec![sym("trunc"), sym("i8"), 0], 120],
                vec![sym("store"), sym("i64"), sym("ap"), 0, sym("lid")],
                vec![sym("store-rel"), sym("i64"), sym("ap"), 40, 1],
                vec![sym("$x3"), sym("ap"), 64, 0, 72, 0],
                vec![sym("store"), sym("val"), sym("ap"), 80, sym("c_fn")],
                vec![
                    sym("$x3"),
                    sym("ap"),
                    88,
                    sym("amsg"),
                    96,
                    sym("cap_b"),
                    104,
                    sym("cap_bump"),
                    112,
                    sym("cap_e")
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("alk"),
                        vec![sym("sym-addr"), "rt_actor_lock"],
                        sym("bkt"),
                        vec![sym("and"), sym("lid"), 1023]
                    ],
                    vec![
                        sym("slot"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("+"), vec![sym("sym-addr"), "rt_actor_buckets"], vec![sym("shl"), sym("bkt"), 3]]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("alk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("act")],
                    8,
                    vec![sym("load"), sym("i64"), sym("slot"), 0]
                ],
                vec![sym("store-rel"), sym("i64"), sym("slot"), 0, sym("act")],
                vec![sym("call-void"), "rt_spin_unlock", sym("alk")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("tid"),
                    vec![
                        sym("call"),
                        "rt_pal_thread_spawn_tc_lib",
                        vec![sym("sym-addr"), "rt_w2p_actor_child_entry"],
                        sym("act"),
                        sym("tc"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                        1
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("<"), sym("tid"), 0],
                    vec![sym("call-void"), "rt_w2p_actor_unlink", sym("act")],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, 0],
                    vec![
                        sym("$x9"),
                        vec![sym("lcur"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1]],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym("!="), sym("lcur"), 0], vec![sym("!="), sym("lcur"), 1]],
                            vec![
                                sym("$x9"),
                                vec![sym("nxt"), vec![sym("$x6"), sym("lcur"), 0]],
                                vec![sym("call-void"), "rt_w2p_msg_free", sym("lcur")],
                                vec![sym("set!"), sym("lcur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                    vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                    vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                    vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ns0"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16],
                            sym("rb0"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 120],
                            sym("rc0"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 136]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("ns0"), 0],
                            vec![sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("rb0"), 0], vec![sym(">"), sym("rc0"), 0]],
                            vec![sym("sys-void"), sym("munmap"), sym("rb0"), vec![sym("shl"), sym("rc0"), 3]]
                        ]
                    ],
                    vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("cap_b"), 0],
                        vec![sym("sys-void"), sym("munmap"), sym("cap_b"), vec![sym("-"), sym("cap_e"), sym("cap_b")]]
                    ],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("nid"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
                        sym("raw"),
                        vec![sym("or"), vec![sym("shl"), sym("nid"), 32], vec![sym("and"), sym("lid"), 4294967295]],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", 16]
                    ],
                    vec![sym("$x3"), vec![sym("i64->ptr"), sym("p")], 0, 4168, 8, sym("raw")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ]
    ]], vec![sym("portable"), vec![sym("let"), vec![vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]], vec![
        sym("$x11"),
        vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
        vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
        vec![sym("ret"), vec![None]]
    ], vec![
        sym("$x11"),
        vec![sym("<"), vec![sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
        vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
        vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
        vec![sym("ret"), vec![None]]
    ], vec![
        sym("$x8"),
        vec![
            sym("semi"),
            vec![sym("call"), "rt_w2p_semi_sz"],
            sym("nsz"),
            vec![sym("if"), vec![sym("u>"), sym("semi"), 2097152], 2097152, sym("semi")],
            sym("tc"),
            vec![
                sym("call"),
                "rt_w2p_alloc_thread_tc",
                sym("lid"),
                1,
                sym("nsz"),
                vec![sym("+"), sym("stk"), 131072],
                0,
                0,
                0
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("tc"), 0],
            vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
            vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("let-mv"),
            vec![
                vec![sym("c_fn"), sym("val")],
                vec![sym("cap_b"), sym("i64")],
                vec![sym("cap_bump"), sym("i64")],
                vec![sym("cap_e"), sym("i64")]
            ],
            vec![sym("call"), "rt_w2p_copy_capture", sym("fn"), sym("tc")],
            vec![
                sym("$x11"),
                vec![sym("<"), sym("cap_b"), 0],
                vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ns0"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16],
                        sym("rb0"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 120],
                        sym("rc0"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 136]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("ns0"), 0],
                        vec![sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("rb0"), 0], vec![sym(">"), sym("rc0"), 0]],
                        vec![sym("sys-void"), sym("munmap"), sym("rb0"), vec![sym("shl"), sym("rc0"), 3]]
                    ]
                ],
                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cap_b"), -3],
                    vec![sym("call-void"), "rt_gc_oom"],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_msg_err"]]
                ],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("cap_b"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]]],
                    vec![sym("store"), sym("i64"), sym("tp"), 40, sym("cap_b")],
                    vec![sym("store"), sym("i64"), sym("tp"), 48, sym("cap_e")],
                    vec![sym("store"), sym("i64"), sym("tp"), 56, sym("cap_bump")],
                    vec![sym("store"), sym("i64"), sym("tp"), 64, 0],
                    vec![sym("store"), sym("i64"), sym("tp"), 72, 0]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]]],
                vec![sym("memset"), sym("ap"), vec![sym("trunc"), sym("i8"), 0], 120],
                vec![sym("store"), sym("i64"), sym("ap"), 0, sym("lid")],
                vec![sym("store-rel"), sym("i64"), sym("ap"), 40, 1],
                vec![sym("$x3"), sym("ap"), 64, sym("stk"), 72, 2097152],
                vec![sym("store"), sym("val"), sym("ap"), 80, sym("c_fn")],
                vec![
                    sym("$x3"),
                    sym("ap"),
                    88,
                    sym("amsg"),
                    96,
                    sym("cap_b"),
                    104,
                    sym("cap_bump"),
                    112,
                    sym("cap_e")
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("alk"),
                        vec![sym("sym-addr"), "rt_actor_lock"],
                        sym("bkt"),
                        vec![sym("and"), sym("lid"), 1023]
                    ],
                    vec![
                        sym("slot"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("+"), vec![sym("sym-addr"), "rt_actor_buckets"], vec![sym("shl"), sym("bkt"), 3]]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("alk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("act")],
                    8,
                    vec![sym("load"), sym("i64"), sym("slot"), 0]
                ],
                vec![sym("store-rel"), sym("i64"), sym("slot"), 0, sym("act")],
                vec![sym("call-void"), "rt_spin_unlock", sym("alk")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("tid"),
                    vec![
                        sym("call"),
                        "rt_pal_spawn_thread",
                        vec![sym("sym-addr"), "rt_w2p_actor_child_entry"],
                        sym("act"),
                        sym("stk"),
                        2097152,
                        sym("tc"),
                        1
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("u>"), sym("tid"), -4096],
                    vec![sym("call-void"), "rt_w2p_actor_unlink", sym("act")],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, 0],
                    vec![
                        sym("$x9"),
                        vec![sym("lcur"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1]],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym("!="), sym("lcur"), 0], vec![sym("!="), sym("lcur"), 1]],
                            vec![
                                sym("$x9"),
                                vec![sym("nxt"), vec![sym("$x6"), sym("lcur"), 0]],
                                vec![sym("call-void"), "rt_w2p_msg_free", sym("lcur")],
                                vec![sym("set!"), sym("lcur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                    vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                    vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                    vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ns0"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16],
                            sym("rb0"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 120],
                            sym("rc0"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 136]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("ns0"), 0],
                            vec![sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("rb0"), 0], vec![sym(">"), sym("rc0"), 0]],
                            vec![sym("sys-void"), sym("munmap"), sym("rb0"), vec![sym("shl"), sym("rc0"), 3]]
                        ]
                    ],
                    vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                    vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("cap_b"), 0],
                        vec![sym("sys-void"), sym("munmap"), sym("cap_b"), vec![sym("-"), sym("cap_e"), sym("cap_b")]]
                    ],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("nid"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
                        sym("raw"),
                        vec![sym("or"), vec![sym("shl"), sym("nid"), 32], vec![sym("and"), sym("lid"), 4294967295]],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", 16]
                    ],
                    vec![sym("$x3"), vec![sym("i64->ptr"), sym("p")], 0, 4168, 8, sym("raw")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ]
    ]]]]]]
}

/// Compact Wave 2 actor runtime routines (part 5).
// local
fn xa_air_rt_w2p_actor_g_5() -> Val {
    vec![
        append(
            vec![
                sym("routine"),
                "rt_b_spawn",
                vec![vec![sym("fn"), sym("val")], vec![sym("args"), sym("val")]],
                sym("val")
            ],
            vec![
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_jit_spawn"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fn")], 7], 4],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("args")]]],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("val->i64"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), sym("cur"), 7],
                        vec![sym("call-void"), "rt_err_expects", vec![sym("data"), "rt_d_w2p_spawn_list"], sym("cur")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("fn")]],
                vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("args")]],
                vec![
                    sym("impl"),
                    vec![sym("static"), vec![sym("progn")]],
                    vec![sym("linux"), vec![sym("call-void"), "rt_lib_stop_check"]],
                    vec![sym("apple"), vec![sym("call-void"), "rt_lib_stop_check"]],
                    vec![sym("android"), vec![sym("call-void"), "rt_lib_stop_check"]]
                ],
                vec![sym("call-void"), "rt_w2p_reap_dead_threads"],
                vec![sym("call-void"), "rt_w2p_enter_multicore"],
                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_ok"]],
                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_err"]],
                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_down"]],
                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_normal"]],
                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_error"]],
                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_noproc"]],
                vec![sym("call"), "rt_w2p_actor_ensure_self"],
                xa_air_rt_w2p_actor_g_5_s1()
            ]
        )
    ]
}

/// Compact Wave 2 actor runtime routines (part 6).
// local
fn xa_air_rt_w2p_actor_g_6() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_sb_cap_err_val",
            None,
            sym("val"),
            vec![sym("call-void"), "rt_sb_cap_err"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w2p_err_type_val",
            None,
            sym("val"),
            vec![sym("call-void"), "rt_err_type"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w2p_send_remote",
            vec![vec![sym("$x7"), sym("raw_pid"), sym("dst_node")], vec![sym("msg"), sym("val")]],
            sym("val"),
            vec![
                sym("let"),
                vec![vec![sym("peer"), sym("i64"), vec![sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("peer"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_net_err"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("enc"),
                            vec![sym("call"), "rt_wire_encode", sym("msg"), 1],
                            sym("plen"),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("enc")], 16], 4294967295]
                        ],
                        vec![sym("hdr"), sym("ptr"), vec![sym("alloca"), 16]],
                        vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("now"), 0],
                        vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_net_err"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("dl"), vec![sym("+"), sym("now"), 999999999]],
                        vec![
                            sym("$x12"),
                            vec![sym("call"), "rt_w2p_tcp_lock_until", vec![sym("+"), sym("peer"), 16], sym("dl")],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_net_err"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("fd"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8]],
                            vec![
                                sym("$x11"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]],
                                vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_net_err"]],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![sym("store"), sym("i32"), sym("hdr"), 0, vec![sym("trunc"), sym("i32"), sym("plen")]],
                            vec![sym("store"), sym("i64"), sym("hdr"), 4, sym("raw_pid")],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("ok1"),
                                    vec![
                                        sym("call"),
                                        "rt_w2p_tcp_write_until",
                                        sym("fd"),
                                        vec![sym("ptr->i64"), sym("hdr")],
                                        12,
                                        sym("dl")
                                    ],
                                    sym("ok2"),
                                    vec![
                                        sym("$x13"),
                                        sym("ok1"),
                                        vec![
                                            sym("call"),
                                            "rt_w2p_tcp_write_until",
                                            sym("fd"),
                                            vec![sym("+"), sym("enc"), 24],
                                            sym("plen"),
                                            sym("dl")
                                        ],
                                        -1
                                    ]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![sym("<"), sym("ok2"), 0],
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8, -1],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]],
                                    vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_net_err"]],
                                    vec![sym("ret"), vec![None]]
                                ],
                                vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]],
                                vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                vec![sym("ret"), sym("msg")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_send",
            vec![vec![sym("pid"), sym("val")], vec![sym("msg"), sym("val")]],
            sym("val"),
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 32], 0]
                ],
                vec![sym("tailcall"), "rt_w2p_sb_cap_err_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pid")]]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_not_pid"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_w2p_enter_multicore"]
                    ],
                    vec![
                        sym("$x13"),
                        vec![sym("$x6"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 264], 0],
                        vec![sym("call"), "rt_w2p_actor_ensure_self"]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("dst_node"),
                            vec![sym("shr"), sym("raw_pid"), 32],
                            sym("dst_local"),
                            vec![sym("and"), sym("raw_pid"), 4294967295],
                            sym("my_node"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("dst_node"), sym("my_node")],
                                vec![sym("!="), sym("dst_node"), 0]
                            ],
                            "rt_w2p_send_remote",
                            sym("raw_pid"),
                            sym("dst_node"),
                            sym("msg")
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("mw"), sym("i64"), vec![sym("val->i64"), sym("msg")]],
                                vec![sym("is_fx"), sym("b1"), vec![sym("=="), vec![sym("and"), sym("mw"), 7], 0]],
                                vec![sym("is_nil"), sym("b1"), vec![sym("=="), sym("mw"), 7]],
                                vec![sym("is_t"), sym("b1"), vec![sym("=="), sym("mw"), vec![sym("val->i64"), vec![sym("true")]]]],
                                vec![sym("enc"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), sym("is_fx"), sym("is_nil"), sym("is_t")],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("enc"), vec![sym("call"), "rt_w2p_msg_alloc", 0]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("enc"), 0],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![
                                        sym("$x3"),
                                        vec![sym("i64->ptr"), sym("enc")],
                                        16,
                                        vec![sym("if"), sym("is_t"), vec![sym("or"), vec![sym("shl"), 1, 59], 1], vec![sym("shl"), 1, 59]],
                                        24,
                                        vec![sym("if"), sym("is_t"), 0, sym("mw")]
                                    ]
                                ],
                                vec![sym("set!"), sym("enc"), vec![sym("call"), "rt_wire_encode", sym("msg"), 256]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("act"), 0],
                                        vec![sym("=="), vec![sym("call"), "rt_w2p_actor_send_if_alive", sym("act"), sym("enc")], 0]
                                    ],
                                    vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                ]
                            ],
                            vec![sym("ret"), sym("msg")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 actor runtime routines (part 7).
// local
fn xa_air_rt_w2p_actor_g_7() -> Val {
    vec![vec![sym("routine"), "rt_w2p_recv_mbox_impl", vec![vec![sym("dl_ns"), sym("i64")]], sym("->"), vec![sym("val"), sym("i64")], vec![sym("let"), vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]], vec![
        sym("$x12"),
        vec![sym("$x6"), vec![sym("+"), sym("tc0"), 69720], 0],
        vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc0")]
    ], vec![sym("$x9"), vec![
        sym("act"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 264]], 0],
        sym("ts_i"),
        vec![sym("ptr->i64"), vec![sym("alloca"), 16]]
    ], vec![
        sym("$x15"),
        vec![sym("=="), sym("act"), 0],
        sym("act"),
        vec![sym("call"), "rt_w2p_actor_ensure_self"]
    ], vec![sym("while"), vec![sym("=="), 1, 1], vec![
        sym("let*"),
        vec![
            vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]],
            vec![sym("m"), sym("i64"), vec![sym("load"), sym("i64"), sym("ap"), 24]]
        ],
        vec![
            sym("$x13"),
            sym("m"),
            vec![
                sym("progn"),
                vec![
                    sym("$x12"),
                    vec![sym("load-acq"), sym("i64"), sym("ap"), 16],
                    vec![
                        sym("$x9"),
                        vec![sym("raw"), vec![sym("xchg"), sym("i64"), sym("ap"), 16, 0]],
                        vec![
                            sym("$x12"),
                            sym("raw"),
                            vec![
                                sym("$x13"),
                                vec![sym("$x6"), sym("raw"), 0],
                                vec![sym("set!"), sym("m"), sym("raw")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("rev"), 0, sym("c"), sym("raw")],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("c"), 0],
                                        vec![
                                            sym("$x9"),
                                            vec![sym("nx"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 0]],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 0, sym("rev")],
                                            vec![sym("$x10"), sym("rev"), sym("c"), sym("c"), sym("nx")]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("ap"), 24, vec![sym("$x6"), sym("rev"), 0]],
                                    vec![sym("set!"), sym("m"), sym("rev")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("m"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("if"), vec![sym("=="), sym("dl_ns"), 0], vec![sym("ret"), vec![None], 0]],
                        vec![
                            sym("$x9"),
                            vec![sym("s1"), vec![sym("+"), vec![sym("xadd"), sym("i64"), sym("ap"), 32, 1], 1]],
                            vec![
                                sym("$x12"),
                                vec![sym("load-acq"), sym("i64"), sym("ap"), 16],
                                vec![sym("progn"), vec![sym("xadd"), sym("i64"), sym("ap"), 32, -1], vec![sym("continue")]]
                            ],
                            vec![
                                sym("impl"),
                                vec![sym("static"), vec![sym("progn")]],
                                vec![
                                    sym("linux"),
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                                0
                                            ],
                                            0
                                        ],
                                        vec![sym("xadd"), sym("i64"), sym("ap"), 32, -1],
                                        vec![sym("call-void"), "rt_lib_stop_check"],
                                        vec![sym("ret"), vec![None], 0]
                                    ]
                                ],
                                vec![
                                    sym("apple"),
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                                0
                                            ],
                                            0
                                        ],
                                        vec![sym("xadd"), sym("i64"), sym("ap"), 32, -1],
                                        vec![sym("call-void"), "rt_lib_stop_check"],
                                        vec![sym("ret"), vec![None], 0]
                                    ]
                                ],
                                vec![
                                    sym("android"),
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                                0
                                            ],
                                            0
                                        ],
                                        vec![sym("xadd"), sym("i64"), sym("ap"), 32, -1],
                                        vec![sym("call-void"), "rt_lib_stop_check"],
                                        vec![sym("ret"), vec![None], 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("dl_ns"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl_ns")]],
                                        vec![sym("xadd"), sym("i64"), sym("ap"), 32, -1],
                                        vec![sym("ret"), vec![None], 0]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("$x2"),
                                                sym("rem"),
                                                vec![sym("-"), sym("dl_ns"), sym("now")],
                                                sym("sec"),
                                                vec![sym("udiv"), sym("rem"), 1000000000],
                                                sym("nsec"),
                                                vec![sym("-"), sym("rem"), vec![sym("*"), sym("sec"), 1000000000]]
                                            ],
                                            vec![sym("tsp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]
                                        ],
                                        vec![sym("$x3"), sym("tsp"), 0, sym("sec"), 8, sym("nsec")],
                                        vec![
                                            sym("sys-void"),
                                            sym("futex"),
                                            vec![sym("+"), sym("act"), 32],
                                            128,
                                            vec![sym("and"), sym("s1"), 4294967295],
                                            sym("ts_i"),
                                            0,
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("sys-void"),
                                    sym("futex"),
                                    vec![sym("+"), sym("act"), 32],
                                    128,
                                    vec![sym("and"), sym("s1"), 4294967295],
                                    0,
                                    0,
                                    0
                                ]
                            ],
                            vec![sym("xadd"), sym("i64"), sym("ap"), 32, -1]
                        ],
                        vec![sym("continue")]
                    ]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("ap"),
                24,
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 0]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("fl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 16]]],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("fl"), vec![sym("shl"), 1, 59]],
                vec![
                    sym("$x9"),
                    vec![sym("imm"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 24]],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("m")],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("fl"), 1],
                        vec![sym("ret"), vec![sym("true")], 1],
                        vec![sym("ret"), vec![sym("i64->val"), sym("imm")], 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("tcr"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts_i")], 0, vec![sym("or"), sym("m"), 1]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69656]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69664]], 0, 0],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69672]],
                0,
                sym("ts_i")
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69680]], 0, 1],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69688]], 0, 0]
        ],
        vec![
            sym("let-mv"),
            vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
            vec![sym("call"), "rt_wire_decode", sym("m")],
            vec![sym("call"), "rt_w2p_pool_rec_clear"],
            vec![sym("call-void"), "rt_w2p_msg_free", sym("m")],
            vec![
                sym("let"),
                vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69720]], 0],
                        0
                    ],
                    vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")]
                ]
            ],
            vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("ret"), sym("mv"), 1]]
        ]
    ]], vec![sym("ret"), vec![None], 0]]]], vec![
        sym("routine"),
        "rt_b_recv",
        None,
        sym("val"),
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 32], 0]
            ],
            vec![sym("tailcall"), "rt_w2p_sb_cap_err_val"]
        ],
        vec![
            sym("let"),
            vec![vec![sym("st"), sym("val"), vec![sym("tc-load"), sym("root-stash")]]],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("st")], 7], 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hd"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                8
                            ]
                        ],
                        vec![
                            sym("tl"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("hd")], 7], 1],
                        vec![sym("tailcall"), "rt_w2p_err_type_val"]
                    ],
                    vec![sym("tc-store"), sym("root-stash"), sym("tl")],
                    vec![
                        sym("ret"),
                        vec![
                            sym("load"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("hd")], 1]],
                            8
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let-mv"),
            vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
            vec![sym("call"), "rt_w2p_recv_mbox_impl", -1],
            vec![sym("ret"), sym("mv")]
        ]
    ], vec![
        sym("routine"),
        "rt_b_recv_timeout",
        vec![vec![sym("ms"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 32], 0]
            ],
            vec![sym("tailcall"), "rt_w2p_sb_cap_err_val"]
        ],
        vec![
            sym("let"),
            vec![vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("ms")]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("wm"), 7], 0],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("st"), sym("val"), vec![sym("tc-load"), sym("root-stash")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("st")], 7], 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("env"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                    8
                                ]
                            ],
                            vec![
                                sym("tl"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                    16
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("env")], 7], 1],
                            vec![sym("tailcall"), "rt_w2p_err_type_val"]
                        ],
                        vec![sym("tc-store"), sym("root-stash"), sym("tl")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("hd"),
                                    sym("val"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("env")], 1]],
                                        8
                                    ]
                                ],
                                vec![
                                    sym("ok_s"),
                                    sym("val"),
                                    vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_ok"]]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("ok_s"), sym("hd")]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x8"),
                vec![sym("m"), vec![sym("sar"), sym("wm"), 3], sym("dl"), 0],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("m"), 0],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("mc"),
                            vec![sym("if"), vec![sym(">"), sym("m"), 4611686018427], 4611686018427, sym("m")],
                            sym("now"),
                            vec![sym("call"), "rt_w1s_now_ns"]
                        ],
                        vec![
                            sym("$x15"),
                            vec![sym(">="), sym("now"), 0],
                            sym("dl"),
                            vec![sym("+"), sym("now"), vec![sym("*"), sym("mc"), 1000000]]
                        ]
                    ]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
                    vec![sym("call"), "rt_w2p_recv_mbox_impl", sym("dl")],
                    vec![sym("if"), vec![sym("=="), sym("ok"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("mv_keep"), sym("val"), sym("mv")],
                            vec![
                                sym("ok_s"),
                                sym("val"),
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_ok"]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_recv_stash_take",
        None,
        sym("val"),
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 32], 0]
            ],
            vec![sym("tailcall"), "rt_w2p_sb_cap_err_val"]
        ],
        vec![
            sym("let"),
            vec![vec![sym("st"), sym("val"), vec![sym("tc-load"), sym("root-stash")]]],
            vec![sym("tc-store"), sym("root-stash"), vec![None]],
            vec![
                sym("ret"),
                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("st")], 0], vec![None], sym("st")]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_recv_stash_put",
        vec![vec![sym("lst"), sym("val")]],
        sym("val"),
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 32], 0]
            ],
            vec![sym("tailcall"), "rt_w2p_sb_cap_err_val"]
        ],
        vec![
            sym("$x11"),
            vec![sym("!="), vec![sym("val->i64"), sym("lst")], 7],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("lst")], 7], 1],
                vec![sym("tailcall"), "rt_w2p_err_type_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ad"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("ad"), 0],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("obj"),
                            vec![sym("-"), vec![sym("val->i64"), sym("lst")], 1],
                            sym("a0"),
                            vec![sym("$x6"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 63424], 0],
                            sym("cur_hp"),
                            vec![sym("hp-get")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u>="), sym("obj"), sym("a0")],
                                vec![sym("u<"), sym("obj"), sym("cur_hp")]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("top"),
                                        sym("ptr"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), vec![sym("+"), sym("tc"), 63424], vec![sym("shl"), vec![sym("-"), sym("ad"), 1], 5]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("top"),
                                    16,
                                    vec![sym("or"), vec![sym("load"), sym("i64"), sym("top"), 16], 1]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("tc-store"), sym("root-stash"), sym("lst")],
        vec![sym("ret"), vec![None]]
    ]]
}

/// Compact Wave 2 actor runtime routines (part 8).
// local
fn xa_air_rt_w2p_actor_g_8() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_recv_deadline",
            vec![vec![sym("ms"), sym("val")]],
            sym("val"),
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 32], 0]
                ],
                vec![sym("tailcall"), "rt_w2p_sb_cap_err_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("ms")]]],
                vec![sym("if"), vec![sym("=="), sym("wm"), 7], vec![sym("ret"), vec![sym("i64->val"), -8]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wm"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("m"), sym("i64"), vec![sym("sar"), sym("wm"), 3]]],
                    vec![sym("if"), vec![sym("<="), sym("m"), 0], vec![sym("ret"), vec![sym("i64->val"), 0]]],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("mc"),
                            vec![sym("if"), vec![sym(">"), sym("m"), 1000000000], 1000000000, sym("m")],
                            sym("now"),
                            vec![sym("call"), "rt_w1s_now_ns"]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), vec![sym("i64->val"), 0]]],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("dl"),
                                vec![sym("+"), sym("now"), vec![sym("*"), sym("mc"), 1000000]],
                                sym("mx"),
                                1152921504606846975,
                                sym("clamped"),
                                vec![sym("if"), vec![sym("u>"), sym("dl"), sym("mx")], sym("mx"), sym("dl")]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("clamped"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_recv_mbox_raw",
            vec![vec![sym("dl"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 32], 0]
                ],
                vec![sym("tailcall"), "rt_w2p_sb_cap_err_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("dl")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wd"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
                    vec![sym("call"), "rt_w2p_recv_mbox_impl", vec![sym("sar"), sym("wd"), 3]],
                    vec![sym("if"), vec![sym("=="), sym("ok"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("mv_keep"), sym("val"), sym("mv")],
                            vec![
                                sym("ok_s"),
                                sym("val"),
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_ok"]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_monitor",
            vec![vec![sym("pid"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pid")]]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_not_pid"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("call-void"), "rt_w2p_enter_multicore"],
                vec![
                    sym("$x8"),
                    vec![
                        sym("self_act"),
                        vec![sym("call"), "rt_w2p_actor_ensure_self"],
                        sym("raw_pid"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("pid")], 5]],
                            8
                        ],
                        sym("dst_node"),
                        vec![sym("shr"), sym("raw_pid"), 32],
                        sym("dst_local"),
                        vec![sym("and"), sym("raw_pid"), 4294967295],
                        sym("my_node"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("dst_node"), sym("my_node")],
                            vec![sym("=="), sym("dst_node"), 0]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("target"), vec![sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]],
                            vec![
                                sym("$x12"),
                                sym("target"),
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("mn"),
                                        vec![sym("call"), "rt_w2p_mon_alloc"],
                                        sym("mlk"),
                                        vec![sym("+"), sym("target"), 48]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("mn"), 0],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                                    vec![
                                        sym("$x12"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 40],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("$x3"),
                                                vec![sym("i64->ptr"), sym("mn")],
                                                0,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 0],
                                                8,
                                                vec![sym("$x6"), sym("target"), 56]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 56, sym("mn")],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            vec![sym("ret"), vec![sym("true")]]
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                    vec![sym("call-void"), "rt_w2p_mon_free", sym("mn")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("np"),
                                sym("val"),
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_noproc"]]
                            ],
                            vec![
                                sym("dn"),
                                sym("val"),
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w2p_sym_down"]]
                            ],
                            vec![
                                sym("msg_val"),
                                sym("val"),
                                vec![
                                    sym("call"),
                                    "rt_b_cons",
                                    sym("dn"),
                                    vec![sym("call"), "rt_b_cons", sym("pid"), vec![sym("call"), "rt_b_cons", sym("np"), vec![None]]]
                                ]
                            ],
                            vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_wire_encode", sym("msg_val"), 0]]
                        ],
                        vec![sym("call-void"), "rt_w2p_actor_push_msg", sym("self_act"), sym("enc")],
                        vec![sym("ret"), vec![sym("true")]]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 symbol sweep routines (part 1).
// local
fn xa_air_rt_w2p_sweep_g_1() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_sym_young",
            vec![vec![sym("bkt"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![
                    sym("wa"),
                    vec![
                        sym("$x40"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                        131072,
                        vec![sym("shl"), vec![sym("shr"), sym("bkt"), 6], 3]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("wa")],
                    0,
                    vec![sym("$x20"), vec![sym("$x6"), sym("wa"), 0], 1, vec![sym("and"), sym("bkt"), 63]]
                ],
                vec![
                    sym("tc-store"),
                    sym("weak-sym-dirty"),
                    vec![sym("or"), vec![sym("tc-load"), sym("weak-sym-dirty")], 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sym_young_clear",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tc-store"), sym("weak-sym-dirty"), 0],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("bkts"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("bkts"),
                    vec![
                        sym("memset"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), 131072]],
                        vec![sym("trunc"), sym("i8"), 0],
                        2048
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sym_sweep_chain",
            vec![vec![sym("$x7"), sym("bp"), sym("ns"), sym("nsz"), sym("os"), sym("osz")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("scur"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], 0],
                    sym("pa"),
                    sym("bp"),
                    sym("any_surv"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("scur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("snxt"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("scur"), 24]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u<"), vec![sym("-"), sym("scur"), sym("ns")], sym("nsz")],
                                vec![sym("u<"), vec![sym("-"), sym("scur"), sym("os")], sym("osz")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scur")], 0]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("moved"), sym("i64"), vec![sym("-"), sym("hdr"), 1]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("moved")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("moved"), 24]],
                                            0,
                                            sym("snxt")
                                        ],
                                        vec![sym("set!"), sym("pa"), vec![sym("+"), sym("moved"), 24]],
                                        vec![sym("set!"), sym("any_surv"), 1]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("wsp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_weak_swept"]]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("snxt")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("wsp"),
                                            0,
                                            vec![sym("+"), vec![sym("load"), sym("i64"), sym("wsp"), 0], 1]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("pa"), vec![sym("+"), sym("scur"), 24]]
                        ],
                        vec![sym("set!"), sym("scur"), sym("snxt")]
                    ]
                ],
                vec![sym("ret"), sym("any_surv")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sym_sweep_table",
            vec![vec![sym("$x7"), sym("ns"), sym("nsz"), sym("os"), sym("osz"), sym("is_maj")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("bkts"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                    sym("bm"),
                    vec![sym("+"), sym("bkts"), 131072],
                    sym("keep"),
                    vec![sym("if"), vec![sym("=="), vec![sym("tc-load"), sym("old-start")], 0], 1, 0],
                    sym("any_surv"),
                    0,
                    sym("w"),
                    0
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), sym("is_maj"), 0],
                    vec![sym("memset"), vec![sym("i64->ptr"), sym("bm")], vec![sym("trunc"), sym("i8"), 0], 2048],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("w"), 256],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("wa"),
                            vec![sym("+"), sym("bm"), vec![sym("shl"), sym("w"), 3]],
                            sym("bits"),
                            vec![sym("$x6"), sym("wa"), 0],
                            sym("left"),
                            0
                        ],
                        vec![
                            sym("$x12"),
                            sym("bits"),
                            vec![
                                sym("progn"),
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("bits"), 0],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("b"), vec![sym("ctz"), sym("bits")]],
                                        vec![
                                            sym("$x12"),
                                            vec![
                                                sym("call"),
                                                "rt_w2p_sym_sweep_chain",
                                                vec![
                                                    sym("+"),
                                                    sym("bkts"),
                                                    vec![sym("shl"), vec![sym("+"), vec![sym("shl"), sym("w"), 6], sym("b")], 3]
                                                ],
                                                sym("ns"),
                                                sym("nsz"),
                                                sym("os"),
                                                sym("osz")
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("any_surv"), 1],
                                                vec![
                                                    sym("$x12"),
                                                    sym("keep"),
                                                    vec![sym("set!"), sym("left"), vec![sym("$x20"), sym("left"), 1, sym("b")]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("bits"), vec![sym("and"), sym("bits"), vec![sym("-"), sym("bits"), 1]]]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 0, sym("left")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("w"), vec![sym("+"), sym("w"), 1]]
                ],
                vec![sym("ret"), sym("any_surv")]
            ]
        ]
    ]
}

/// Compact Wave 2 single-threaded symbol routines (part 1).
// local
fn xa_air_rt_w2p_stsym_g_1() -> Val {
    vec![vec![
        sym("routine"),
        "rt_st_sym_hash",
        vec![vec![sym("$x7"), sym("buf"), sym("n")]],
        sym("i64"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("h"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0]
                ],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("c0"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                            ]
                        ],
                        vec![
                            sym("c"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                vec![sym("+"), sym("c0"), 32],
                                sym("c0")
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("h"), vec![sym("*"), vec![sym("xor"), sym("h"), sym("c")], 1099511628211]],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ],
            vec![sym("ret"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 33]]]
        ]
    ], vec![
        sym("routine"),
        "rt_st_intern_probe",
        vec![vec![sym("$x7"), sym("cur_in"), sym("buf"), sym("n"), sym("h"), sym("ci")]],
        sym("val"),
        vec![
            sym("$x9"),
            vec![sym("cur"), sym("cur_in")],
            vec![
                sym("while"),
                vec![sym("!="), sym("cur"), 0],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("h")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("nm"),
                            vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8], 2],
                            sym("nlen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("nm")], 8]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("nlen"), sym("n")],
                            vec![
                                sym("$x9"),
                                vec![sym("k"), 0, sym("eqp"), 1],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("n")],
                                    vec![
                                        sym("$x8"),
                                        vec![
                                            sym("c0"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("k")]
                                            ],
                                            sym("c"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("!="), sym("ci"), 0],
                                                    vec![sym(">="), sym("c0"), 65],
                                                    vec![sym("<="), sym("c0"), 90]
                                                ],
                                                vec![sym("+"), sym("c0"), 32],
                                                sym("c0")
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                sym("c"),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("nm"), 16]], sym("k")]
                                                ]
                                            ],
                                            vec![sym("progn"), vec![sym("set!"), sym("eqp"), 0], vec![sym("break")]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("eqp"), 0],
                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 3]]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
            ],
            vec![sym("ret"), vec![None]]
        ]
    ], vec![
        sym("routine"),
        "rt_st_intern_str",
        vec![vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
            vec![sym("tailcall"), "rt_str_alloc", sym("n")]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("sz"),
                    vec![sym("and"), vec![sym("+"), vec![sym("+"), sym("n"), 16], 8], -8],
                    sym("p"),
                    vec![sym("call"), "rt_old_alloc", sym("sz")]
                ],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
            ],
            vec![
                sym("$x3"),
                sym("pp"),
                0,
                vec![sym("or"), vec![sym("shl"), sym("sz"), 8], 16],
                8,
                sym("n"),
                vec![sym("-"), sym("sz"), 8],
                0
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
        ]
    ], vec![
        sym("routine"),
        "rt_st_intern_link",
        vec![vec![sym("nm"), sym("val")], vec![sym("h"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("in_ar"),
                    vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0], 1, 0],
                    sym("p"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("in_ar"), 0],
                        vec![sym("call"), "rt_old_alloc", 32],
                        vec![sym("call"), "rt_alloc", 32]
                    ]
                ],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                vec![
                    sym("$x2"),
                    sym("bkt"),
                    vec![sym("and"), sym("h"), 16383],
                    sym("slot_a"),
                    vec![
                        sym("+"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                        vec![sym("shl"), sym("bkt"), 3]
                    ],
                    sym("head"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0]
                ]
            ],
            vec![sym("store"), sym("i64"), sym("pp"), 0, 8216],
            vec![sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
            vec![sym("$x3"), sym("pp"), 16, sym("h"), 24, sym("head")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
            vec![
                sym("if"),
                vec![sym("!="), sym("in_ar"), 0],
                vec![
                    sym("tc-store"),
                    sym("weak-sym-dirty"),
                    vec![sym("or"), vec![sym("tc-load"), sym("weak-sym-dirty")], 2]
                ],
                vec![sym("call-void"), "rt_w2p_sym_young", sym("bkt")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 3]]]
        ]
    ], vec![
        sym("routine"),
        "rt_st_intern_buf_ptr",
        vec![vec![sym("$x7"), sym("buf"), sym("n")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("if"),
            vec![sym("<="), sym("n"), 512],
            vec![
                sym("$x9"),
                vec![
                    sym("tmp_i"),
                    vec![sym("ptr->i64"), vec![sym("alloca"), 512]],
                    sym("h"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0],
                    sym("i"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("c0"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                            ],
                            sym("c"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                vec![sym("+"), sym("c0"), 32],
                                sym("c0")
                            ]
                        ],
                        vec![sym("$x4"), vec![sym("i64->ptr"), sym("tmp_i")], sym("i"), sym("c")],
                        vec![sym("set!"), sym("h"), vec![sym("*"), vec![sym("xor"), sym("h"), sym("c")], 1099511628211]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("h"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 33]]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("bkts"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                        sym("bkt"),
                        vec![sym("and"), sym("h"), 16383],
                        sym("slot_a"),
                        vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("bkt"), 3]],
                        sym("head"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("head"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("hit"),
                                    sym("val"),
                                    vec![sym("call"), "rt_st_intern_probe", sym("head"), sym("tmp_i"), sym("n"), sym("h"), 0]
                                ]
                            ],
                            vec![sym("if"), vec![sym("!="), vec![sym("val->i64"), sym("hit")], 7], vec![sym("ret"), sym("hit")]]
                        ]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("=="), sym("n"), 0],
                        "rt_st_intern_link",
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_empty_str"]], 0],
                        sym("h")
                    ],
                    vec![
                        sym("$x13"),
                        vec![sym("tc-load"), sym("arena-depth")],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("ssz"),
                                vec![sym("and"), vec![sym("+"), sym("n"), 24], -8],
                                sym("hp"),
                                vec![sym("hp-get")],
                                sym("end"),
                                vec![sym("$x40"), sym("hp"), sym("ssz"), 32]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("end"), sym("hp")],
                                    vec![sym("u<="), sym("end"), vec![sym("hl-get")]]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]],
                                        vec![sym("yp"), sym("i64"), vec![sym("+"), sym("hp"), sym("ssz")]],
                                        vec![sym("ypp"), sym("ptr"), vec![sym("i64->ptr"), sym("yp")]],
                                        vec![
                                            sym("wa"),
                                            sym("i64"),
                                            vec![
                                                sym("+"),
                                                vec![sym("+"), sym("bkts"), 131072],
                                                vec![sym("shl"), vec![sym("shr"), sym("bkt"), 6], 3]
                                            ]
                                        ]
                                    ],
                                    vec![sym("hp-set"), sym("end")],
                                    vec![
                                        sym("$x3"),
                                        sym("sp"),
                                        0,
                                        vec![sym("$x28"), sym("ssz"), 8, 16],
                                        8,
                                        sym("n"),
                                        vec![sym("-"), sym("ssz"), 8],
                                        0
                                    ],
                                    vec![sym("memcpy"), vec![sym("ptr+"), sym("sp"), 16], vec![sym("i64->ptr"), sym("tmp_i")], sym("n")],
                                    vec![
                                        sym("$x3"),
                                        sym("ypp"),
                                        0,
                                        8216,
                                        8,
                                        vec![sym("or"), sym("hp"), 2],
                                        16,
                                        sym("h"),
                                        24,
                                        sym("head")
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0, sym("yp")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("wa")],
                                        0,
                                        vec![sym("$x20"), vec![sym("$x6"), sym("wa"), 0], 1, vec![sym("and"), sym("bkt"), 63]]
                                    ],
                                    vec![
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        vec![sym("or"), vec![sym("tc-load"), sym("weak-sym-dirty")], 1]
                                    ],
                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("yp"), 3]]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("nm"), sym("val"), vec![sym("call"), "rt_st_intern_str", sym("n")]]],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]],
                            vec![sym("i64->ptr"), sym("tmp_i")],
                            sym("n")
                        ],
                        vec![sym("tailcall"), "rt_st_intern_link", sym("nm"), sym("h")]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("h"),
                vec![sym("call"), "rt_st_sym_hash", sym("buf"), sym("n")],
                sym("bkts"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                sym("head"),
                vec![
                    sym("load"),
                    sym("i64"),
                    vec![
                        sym("i64->ptr"),
                        vec![sym("+"), sym("bkts"), vec![sym("shl"), vec![sym("and"), sym("h"), 16383], 3]]
                    ],
                    0
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("head"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hit"),
                            sym("val"),
                            vec![sym("call"), "rt_st_intern_probe", sym("head"), sym("buf"), sym("n"), sym("h"), 1]
                        ]
                    ],
                    vec![sym("if"), vec![sym("!="), vec![sym("val->i64"), sym("hit")], 7], vec![sym("ret"), sym("hit")]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("nm"), sym("val"), vec![sym("call"), "rt_st_intern_str", sym("n")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("c0"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                ]
                            ],
                            vec![
                                sym("c"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                    vec![sym("+"), sym("c0"), 32],
                                    sym("c0")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]],
                            sym("i"),
                            vec![sym("trunc"), sym("i8"), sym("c")]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("tailcall"), "rt_st_intern_link", sym("nm"), sym("h")]
            ]
        ]
    ]]
}

/// Compact Wave 2 single-threaded symbol routines (part 2).
// local
fn xa_air_rt_w2p_stsym_g_2() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_st_string_to_symbol",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("<="), sym("slen"), 512],
                        "rt_st_intern_buf_ptr",
                        vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16],
                        sym("slen")
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("h"),
                            vec![sym("call"), "rt_st_sym_hash", vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16], sym("slen")],
                            sym("bkts"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                            sym("head"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), sym("bkts"), vec![sym("shl"), vec![sym("and"), sym("h"), 16383], 3]]
                                ],
                                0
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("head"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("hit"),
                                        sym("val"),
                                        vec![
                                            sym("call"),
                                            "rt_st_intern_probe",
                                            sym("head"),
                                            vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16],
                                            sym("slen"),
                                            sym("h"),
                                            1
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("!="), vec![sym("val->i64"), sym("hit")], 7], vec![sym("ret"), sym("hit")]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("nm"), sym("val"), vec![sym("call"), "rt_st_intern_str", sym("slen")]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("src"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]],
                                    vec![
                                        sym("dst"),
                                        sym("i64"),
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("slen")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("c0"),
                                                sym("i64"),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("src")], sym("i")]
                                                ]
                                            ],
                                            vec![
                                                sym("c"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                                    vec![sym("+"), sym("c0"), 32],
                                                    sym("c0")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("dst")],
                                            sym("i"),
                                            vec![sym("trunc"), sym("i8"), sym("c")]
                                        ],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_st_intern_link", sym("nm"), sym("h")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Raw compact actor routine group for w2_par.
// local
fn xa_air_rt_w2p_actor_raw() -> Val {
    append(
        xa_air_rt_w2p_actor_g_1(),
        append(
            xa_air_rt_w2p_actor_g_2(),
            append(
                xa_air_rt_w2p_actor_g_3(),
                append(
                    xa_air_rt_w2p_actor_g_4(),
                    append(
                        xa_air_rt_w2p_actor_g_5(),
                        append(xa_air_rt_w2p_actor_g_6(), append(xa_air_rt_w2p_actor_g_7(), xa_air_rt_w2p_actor_g_8()))
                    )
                )
            )
        )
    )
}

/// Raw compact symbol sweep routine group for w2_par.
// local
fn xa_air_rt_w2p_sweep_raw() -> Val {
    xa_air_rt_w2p_sweep_g_1()
}

/// Raw compact single-threaded symbol routine group for w2_par.
// local
fn xa_air_rt_w2p_stsym_raw() -> Val {
    append(xa_air_rt_w2p_stsym_g_1(), xa_air_rt_w2p_stsym_g_2())
}

/// Public export returning Wave 2 actor Alien-S v2 routines (eagerly expanded).
pub fn xa_air_rt_w2p_actor_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_actor_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Public export returning Wave 2 symbol sweep Alien-S v2 routines (eagerly expanded).
pub fn xa_air_rt_w2p_sym_sweep_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_sweep_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Assemble compact single-threaded symbol interner routines (eagerly expanded).
// local
fn xa_air_rt_w2p_st_sym_core() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_stsym_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Public export concatenating all Wave 2 Parallel Alien-S v2 routines across the 4 shards
/// in exact template order.
pub fn xa_air_rt_w2p_routines() -> Val {
    xa_air_rt_w2p_concat(vec![
        xa_air_rt_w2p_lock_codec_routines(),
        xa_air_rt_w2p_xfer_routines(),
        xa_air_rt_w2p_sym_routines(),
        xa_air_rt_w2p_pool_routines(),
        xa_air_rt_w2p_actor_routines(),
        xa_air_rt_w2p_tcp_routines(),
        xa_air_rt_w2p_pool_grow_routines(),
        xa_air_rt_w2p_sym_sweep_routines(),
        xa_air_rt_w2p_st_sym_core()
    ])
}

/// Lazy Wave 2 Parallel routine aggregator keeping lock/xfer/pool/actor/tcp/grow/sweep/stsym bodies unexpanded until reachable.
pub fn xa_air_rt_w2p_routines_lazy() -> Val {
    xa_air_rt_w2p_concat(vec![
        xa_air_rt_w2p_lock_codec_routines_lazy(),
        xa_air_rt_w2p_xfer_routines_lazy(),
        xa_air_rt_w2p_sym_routines(),
        xa_air_rt_w2p_pool_routines_lazy(),
        xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_actor_raw(), sym("w2p"), None, None),
        xa_air_rt_w2p_tcp_routines_lazy(),
        xa_air_rt_w2p_pool_grow_routines_lazy(),
        xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_sweep_raw(), sym("w2p"), None, None),
        xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_stsym_raw(), sym("w2p"), None, None)
    ])
}

