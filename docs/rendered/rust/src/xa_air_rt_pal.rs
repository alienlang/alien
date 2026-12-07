// [Alien pure view (rust) | 40 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored

/// Return the canonical PAL open-flag bit for the named flag (for cross-target translation).
pub fn xa_pal_open_flag_bit(name: Val) -> Val {
    if (name == "rdonly") {
        0
    } else if (name == "wronly") {
        1
    } else if (name == "rdwr") {
        2
    } else if (name == "creat") {
        4
    } else if (name == "trunc") {
        8
    } else if (name == "append") {
        16
    } else if (name == "nonblock") {
        32
    } else if (name == "cloexec") {
        64
    } else if (name == "nofollow") {
        128
    } else if (name == "directory") {
        256
    } else if (name == "excl") {
        512
    } else {
        -1
    }
}

/// Build a list of n zero bytes tail-recursively for static zero-initialized AIR data buffers.
pub fn xa_air_rt_pal_zeros(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_air_rt_pal_zeros((n - 1), cons(0, acc))
    }
}

/// Tail-recursively flatten a list of routine lists into one list in declaration order.
pub fn xa_air_rt_pal_concat_rev(groups: Val, acc: Val) -> Val {
    if groups.is_none() {
        acc
    } else {
        xa_air_rt_pal_concat_rev(tail(groups), xa_rev_prepend(head(groups), acc))
    }
}

/// Flatten PAL routine groups preserving declaration order.
pub fn xa_air_rt_pal_concat(groups: Val) -> Val {
    reverse(xa_air_rt_pal_concat_rev(groups, None))
}

/// Extract k little-endian bytes from an unsigned 64-bit integer for static table emission.
// local
fn xa_air_rt_pal_u64_bytes(v: Val, k: Val, acc: Val) -> Val {
    if (k <= 0) {
        reverse(acc)
    } else {
        let q = al_div(v, 256);
        xa_air_rt_pal_u64_bytes(q, (k - 1), cons((v - (q * 256)), acc))
    }
}

/// Flatten a list of 64-bit unsigned words into contiguous little-endian raw bytes.
// local
fn xa_air_rt_pal_u64s_bytes(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let bs = xa_air_rt_pal_u64_bytes(head(xs), 8, None);
        xa_air_rt_pal_u64s_bytes(tail(xs), xa_rev_prepend(bs, acc))
    }
}

/// Return static AIR data declarations for tracked perm slabs, --lib lifecycle and library-thread state, the Darwin
/// futex table, and FFI errors. Static zero-libc ELF builds never reference (or emit) the non-string PAL globals.
pub fn xa_air_rt_pal_data() -> Val {
    vec![
        vec![sym("data"), "rt_perm_chunk_head", "raw", 0],
        vec![sym("data"), "rt_lib_lifecycle_lock", "raw", 0],
        vec![sym("data"), "rt_lib_init_state", "raw", 0],
        vec![sym("data"), "rt_lib_err_active", "raw", 0],
        vec![sym("data"), "rt_lib_init_owner", "raw", 0],
        vec![sym("data"), "rt_lib_tc_count", "raw", 0],
        vec![sym("data"), "rt_lib_tc_key", "raw", 0],
        vec![sym("data"), "rt_lib_thr_live", "raw", 0],
        vec![sym("data"), "rt_lib_stopping", "raw", 0],
        vec![sym("data"), "rt_pool_stop", "raw", 0],
        vec![sym("data"), "rt_lib_orphan_msgs", "raw", 0],
        vec![sym("data"), "rt_has_fsgsbase", "raw", 0],
        vec![sym("data"), "rt_lib_pool_thr", "bytes", xa_air_rt_pal_zeros(128, None)],
        vec![sym("data"), "rt_lib_init_errbuf", "bytes", xa_air_rt_pal_zeros(256, None)],
        vec![sym("data"), "rt_pal_futex_table", "bytes", xa_air_rt_pal_zeros(8192, None)],
        vec![sym("data"), "rt_d_sym_t", "string", "t"],
        vec![sym("data"), "rt_d_ffi_generic_err", "string", "Alien runtime error"],
        vec![sym("data"), "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"],
        vec![sym("data"), "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"],
        vec![sym("data"), "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"],
        vec![sym("data"), "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"],
        vec![sym("data"), "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"],
        vec![sym("data"), "rt_d_ffi_not_u8v_or_str", "string", "FFI: expected u8-vec or str\n"],
        vec![sym("data"), "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"],
        vec![
            sym("data"),
            "rt_d_ffi_state_thread",
            "string",
            "FFI: ffi-state-get/set requires main thread\n"
        ],
        vec![sym("data"), "rt_d_ffi_bmi2_flags", "raw", vec![0, 0, 0, 0, 0, 0, 0, 0]],
        vec![
            sym("data"),
            "rt_d_pow10_16",
            "raw",
            xa_air_rt_pal_u64s_bytes(vec![
                4607182418800017408,
                4621819117588971520,
                4636737291354636288,
                4652007308841189376,
                4666723172467343360,
                4681608360884174848,
                4696837146684686336,
                4711630319722168320,
                4726483295884279808,
                4741671816366391296,
                4756540486875873280,
                4771362005757984768,
                4786511204640096256,
                4801453603149578240,
                4816244402031689728,
                4831355200913801216
            ], None)
        ],
        vec![sym("data"), "rt_d_lib_init_fail", "string", "alien_lib_init: initialization failed"],
        vec![
            sym("data"),
            "rt_d_lib_init_reent",
            "string",
            "alien_lib_init: re-entrant call during library initialization"
        ],
        vec![sym("data"), "rt_d_lib_attach_fail", "string", "alien_lib: thread TC attach failed"],
        vec![sym("data"), "rt_d_lib_stopping_msg", "string", "alien_lib: library is shutting down"],
        vec![sym("data"), "rt_d_lib_shutdown_msg", "string", "alien_lib: library has been shut down"]
    ]
}

/// Collect every C symbol named by a call-ext form inside one PAL form tree (explicit worklist, zero recursion).
/// Untyped forms carry the symbol at index 1, the `-ty` variants at index 2 after the return type.
pub fn xa_air_rt_pal_ext_names_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (pairp(f) && symbolp(head(f))) {
            let hd = head(f).to_string();
            let ext_p = (
                (hd.len() >= 8) &&
                (
                    ((&hd[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "call-ext") &&
                    pairp(tail(f))
                )
            );
            let nm = (if (!al_truthy(&(ext_p))) { None } else { (if stringp(nth(1, f)) { nth(1, f) } else { (if (pairp(tail(tail(f))) && stringp(nth(2, f))) { nth(2, f) } else { None }) }) });
            let acc2 = (if (stringp(nm) && (xa_air_rt_pal_str_in_p(nm, acc)).is_none()) { cons(nm, acc) } else { acc });
            xa_air_rt_pal_ext_names_loop(xa_rev_prepend(tail(f), rest), acc2)
        } else if pairp(f) {
            xa_air_rt_pal_ext_names_loop(xa_rev_prepend(f, rest), acc)
        } else {
            xa_air_rt_pal_ext_names_loop(rest, acc)
        }
    }
}

/// Test whether string s occurs in the string list xs.
pub fn xa_air_rt_pal_str_in_p(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_air_rt_pal_str_in_p(s, tail(xs))
    }
}

/// Return the deduplicated libc/libSystem symbols the runtime itself imports (every PAL call-ext target): the
/// complete set of legitimate non-user external references of a relocatable object, also reserved from export-c.
pub fn xa_air_rt_pal_import_names() -> Val {
    xa_air_rt_pal_ext_names_loop(xa_air_rt_pal_routines(), None)
}

/// Probe FSGSBASE and translate PAL open flags to native flag bits.
// local
fn xa_air_rt_pal_core_open_flags() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_init_fsgsbase",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("x86-64-linux"),
                    vec![
                        sym("let"),
                        vec![vec![sym("hw2"), sym("i64"), vec![sym("call-ext-raw"), "getauxval", 0, 26]]],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_fsgsbase"]],
                            0,
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("hw2"), 2], 0], 1, 0]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_map_open_flags",
            vec![vec![sym("pal_flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("out"), sym("i64"), vec![sym("and"), sym("pal_flags"), 3]]],
                vec![
                    sym("impl"),
                    vec![
                        sym("apple"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 4], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 512]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 8], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 1024]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 16], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 32], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 4]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 64], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 16777216]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 128], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 256]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 256], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 1048576]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 512], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 2048]]
                        ]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 4], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 64]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 8], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 512]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 16], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 1024]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 32], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 2048]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 64], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 524288]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 128], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 32768]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 256], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 16384]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 512], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 128]]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 4], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 64]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 8], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 512]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 16], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 1024]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 32], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 2048]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 64], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 524288]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 128], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 131072]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 256], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 65536]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("pal_flags"), 512], 0],
                            vec![sym("set!"), sym("out"), vec![sym("or"), sym("out"), 128]]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]
}

/// Normalize host errno values for guarded and raw callers.
// local
fn xa_air_rt_pal_core_errno() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_map_os_errno",
            vec![vec![sym("e"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![sym("if"), vec![sym("<="), sym("e"), 0], vec![sym("ret"), 22]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 11], vec![sym("ret"), 35]],
                    vec![sym("if"), vec![sym("<"), sym("e"), 35], vec![sym("ret"), sym("e")]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 35], vec![sym("ret"), 11]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 36], vec![sym("ret"), 115]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 37], vec![sym("ret"), 114]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 38], vec![sym("ret"), 88]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 39], vec![sym("ret"), 89]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 40], vec![sym("ret"), 90]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 41], vec![sym("ret"), 91]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 42], vec![sym("ret"), 92]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 43], vec![sym("ret"), 93]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 44], vec![sym("ret"), 94]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 45], vec![sym("ret"), 95]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 47], vec![sym("ret"), 97]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 48], vec![sym("ret"), 98]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 49], vec![sym("ret"), 99]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 50], vec![sym("ret"), 100]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 51], vec![sym("ret"), 101]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 52], vec![sym("ret"), 102]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 53], vec![sym("ret"), 103]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 54], vec![sym("ret"), 104]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 55], vec![sym("ret"), 105]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 56], vec![sym("ret"), 106]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 57], vec![sym("ret"), 107]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 58], vec![sym("ret"), 108]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 59], vec![sym("ret"), 109]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 60], vec![sym("ret"), 110]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 61], vec![sym("ret"), 111]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 62], vec![sym("ret"), 40]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 63], vec![sym("ret"), 36]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 64], vec![sym("ret"), 112]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 65], vec![sym("ret"), 113]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 66], vec![sym("ret"), 39]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 69], vec![sym("ret"), 122]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 70], vec![sym("ret"), 116]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 77], vec![sym("ret"), 37]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 78], vec![sym("ret"), 38]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 84], vec![sym("ret"), 75]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 89], vec![sym("ret"), 125]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 90], vec![sym("ret"), 43]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 91], vec![sym("ret"), 42]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 92], vec![sym("ret"), 84]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 94], vec![sym("ret"), 74]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 96], vec![sym("ret"), 61]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 100], vec![sym("ret"), 71]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 101], vec![sym("ret"), 62]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 102], vec![sym("ret"), 95]],
                    vec![sym("ret"), 5]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("if"), vec![sym("<="), sym("e"), 0], 22, sym("e")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_neg_errno",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("ep"), sym("i64"), vec![sym("call-ext-raw"), "__error", 0]]],
                        vec![sym("if"), vec![sym("=="), sym("ep"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("e"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ep")], 0]]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                        ]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![vec![sym("ep"), sym("i64"), vec![sym("call-ext-raw"), "__errno", 0]]],
                        vec![sym("if"), vec![sym("=="), sym("ep"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("e"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ep")], 0]]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("if"), vec![sym("<="), sym("e"), 0], 22, sym("e")]]]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -22]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_neg_errno_raw",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("ep"), sym("i64"), vec![sym("call-ext-raw"), "__error", 0]]],
                        vec![sym("if"), vec![sym("=="), sym("ep"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("e"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ep")], 0]]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                        ]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![vec![sym("ep"), sym("i64"), vec![sym("call-ext-raw"), "__errno", 0]]],
                        vec![sym("if"), vec![sym("=="), sym("ep"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("e"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ep")], 0]]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("if"), vec![sym("<="), sym("e"), 0], 22, sym("e")]]]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -22]]
            ]
        ]
    ]
}

/// Provide PAL mappings, page advice, protection, and JIT memory primitives.
// local
fn xa_air_rt_pal_core_memory() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_mmap_anon",
            vec![vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 3, 4098, -1, 0]]],
                        vec![sym("if"), vec![sym("=="), sym("m"), -1], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("m")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]],
                        vec![sym("ret"), sym("m")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mmap_anon_raw",
            vec![vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 3, 4098, -1, 0]]],
                        vec![sym("if"), vec![sym("=="), sym("m"), -1], vec![sym("tailcall"), "rt_pal_neg_errno_raw"]],
                        vec![sym("ret"), sym("m")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]],
                        vec![sym("ret"), sym("m")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_munmap",
            vec![vec![sym("addr"), sym("i64")], vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("munmap"), sym("addr"), sym("sz")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_munmap_raw",
            vec![vec![sym("addr"), sym("i64")], vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno_raw"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("munmap"), sym("addr"), sym("sz")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mprotect",
            vec![vec![sym("addr"), sym("i64")], vec![sym("sz"), sym("i64")], vec![sym("prot"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "mprotect", 0, sym("addr"), sym("sz"), sym("prot")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("mprotect"), sym("addr"), sym("sz"), sym("prot")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_madvise",
            vec![vec![sym("addr"), sym("i64")], vec![sym("sz"), sym("i64")], vec![sym("advice"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("ret"), 0]],
                vec![sym("windows"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("madvise"), sym("addr"), sym("sz"), sym("advice")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mlock",
            vec![vec![sym("addr"), sym("i64")], vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("ret"), -38]],
                vec![sym("windows"), vec![sym("ret"), -38]],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("mlock"), sym("addr"), sym("sz")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mmap_file_ro",
            vec![vec![sym("fd"), sym("i64")], vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 1, 2, sym("fd"), 0]]],
                        vec![sym("if"), vec![sym("=="), sym("m"), -1], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("m")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("mmap"), 0, sym("sz"), 1, 2, sym("fd"), 0]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_jit_wx",
            vec![vec![sym("write_p"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("let"),
                        vec![vec![sym("prot_on"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("write_p"), 0], 0, 1]]],
                        vec![sym("call-ext-raw-void"), "pthread_jit_write_protect_np", 0, sym("prot_on")]
                    ]
                ],
                vec![sym("ios"), vec![sym("ret")]],
                vec![sym("ios-sim"), vec![sym("ret")]],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_jit_alloc",
            vec![vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 7, 6146, -1, 0]]],
                        vec![sym("if"), vec![sym("=="), sym("m"), -1], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("m")]
                    ]
                ],
                vec![sym("ios"), vec![sym("ret"), -38]],
                vec![sym("ios-sim"), vec![sym("ret"), -38]],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("mmap"), 0, sym("sz"), 7, 34, -1, 0]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_jit_write_protect",
            vec![vec![sym("write_p"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("let"),
                        vec![vec![sym("prot_on"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("write_p"), 0], 0, 1]]],
                        vec![sym("call-ext-raw-void"), "pthread_jit_write_protect_np", 0, sym("prot_on")]
                    ]
                ],
                vec![sym("ios"), vec![sym("ret")]],
                vec![sym("ios-sim"), vec![sym("ret")]],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_jit_icache_invalidate",
            vec![vec![sym("addr"), sym("i64")], vec![sym("sz"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![sym("call-ext-raw-void"), "sys_icache_invalidate", 0, sym("addr"), sym("sz")]
                ],
                vec![sym("ios"), vec![sym("ret")]],
                vec![sym("ios-sim"), vec![sym("ret")]],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ]
    ]
}

/// Return PAL flag translation, 4-class error normalization, and memory management routines.
pub fn xa_air_rt_pal_core_routines() -> Val {
    let __th_1 = xa_air_rt_pal_core_memory();
    let __th_2 = xa_append_fast(xa_air_rt_pal_core_errno(), __th_1);
    xa_append_fast(xa_air_rt_pal_core_open_flags(), __th_2)
}

/// Provide fd I/O and normalize path and fd stat results.
// local
fn xa_air_rt_pal_fs_file_io() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_open",
            vec![
                vec![sym("path"), sym("i64")],
                vec![sym("pal_flags"), sym("i64")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("os_fl"), sym("i64"), vec![sym("call"), "rt_pal_map_open_flags", sym("pal_flags")]]],
                vec![
                    sym("impl"),
                    vec![
                        sym("apple"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("fd"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "open", 2, sym("path"), sym("os_fl"), sym("mode")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), sym("fd")]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![sym("ret"), vec![sym("sys"), sym("openat"), -100, sym("path"), sym("os_fl"), sym("mode")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_close",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "close", 0, sym("fd")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("close"), sym("fd")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_read",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "read", 0, sym("fd"), sym("buf"), sym("n")]]],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("read"), sym("fd"), sym("buf"), sym("n")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_write",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "write", 0, sym("fd"), sym("buf"), sym("n")]]],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("write"), sym("fd"), sym("buf"), sym("n")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_stat",
            vec![
                vec![sym("path"), sym("i64")],
                vec![sym("nofollow"), sym("i64")],
                vec![sym("out_i"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sb_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 160]]],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("nofollow"), 0],
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "lstat", 0, sym("path"), sym("sb_i")]]
                                    ],
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "stat", 0, sym("path"), sym("sb_i")]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("sbp"), sym("ptr"), vec![sym("i64->ptr"), sym("sb_i")]],
                                vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]],
                                vec![
                                    sym("sdev"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("sbp"), 0]]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                vec![sym("zext"), sym("i32"), vec![sym("load"), sym("i16"), sym("sbp"), 4]]
                            ],
                            vec![sym("store"), sym("i32"), sym("out"), 4, vec![sym("trunc"), sym("i32"), 0]],
                            vec![sym("store"), sym("i64"), sym("out"), 8, vec![sym("load"), sym("i64"), sym("sbp"), 96]],
                            vec![sym("store"), sym("i64"), sym("out"), 16, vec![sym("load"), sym("i64"), sym("sbp"), 48]],
                            vec![sym("store"), sym("i64"), sym("out"), 24, vec![sym("load"), sym("i64"), sym("sbp"), 56]],
                            vec![sym("store"), sym("i64"), sym("out"), 32, vec![sym("load"), sym("i64"), sym("sbp"), 8]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                40,
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("sdev"), 24], 255], 32],
                                    vec![sym("and"), sym("sdev"), 16777215]
                                ]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 48]],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("call"), "rt_w1s_stat_path", sym("path"), sym("nofollow"), sym("tmp")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("rc"), 0], vec![sym("ret"), sym("rc")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                vec![sym("trunc"), sym("i32"), vec![sym("load"), sym("i64"), sym("tmp"), 0]]
                            ],
                            vec![sym("store"), sym("i32"), sym("out"), 4, vec![sym("trunc"), sym("i32"), 0]],
                            vec![sym("store"), sym("i64"), sym("out"), 8, vec![sym("load"), sym("i64"), sym("tmp"), 8]],
                            vec![sym("store"), sym("i64"), sym("out"), 16, vec![sym("load"), sym("i64"), sym("tmp"), 16]],
                            vec![sym("store"), sym("i64"), sym("out"), 24, 0],
                            vec![sym("store"), sym("i64"), sym("out"), 32, vec![sym("load"), sym("i64"), sym("tmp"), 24]],
                            vec![sym("store"), sym("i64"), sym("out"), 40, vec![sym("load"), sym("i64"), sym("tmp"), 32]],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_fstat",
            vec![vec![sym("fd"), sym("i64")], vec![sym("out_i"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sb_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 160]]],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fstat", 0, sym("fd"), sym("sb_i")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("sbp"), sym("ptr"), vec![sym("i64->ptr"), sym("sb_i")]],
                                vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]],
                                vec![
                                    sym("sdev"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("sbp"), 0]]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                vec![sym("zext"), sym("i32"), vec![sym("load"), sym("i16"), sym("sbp"), 4]]
                            ],
                            vec![sym("store"), sym("i32"), sym("out"), 4, vec![sym("trunc"), sym("i32"), 0]],
                            vec![sym("store"), sym("i64"), sym("out"), 8, vec![sym("load"), sym("i64"), sym("sbp"), 96]],
                            vec![sym("store"), sym("i64"), sym("out"), 16, vec![sym("load"), sym("i64"), sym("sbp"), 48]],
                            vec![sym("store"), sym("i64"), sym("out"), 24, vec![sym("load"), sym("i64"), sym("sbp"), 56]],
                            vec![sym("store"), sym("i64"), sym("out"), 32, vec![sym("load"), sym("i64"), sym("sbp"), 8]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                40,
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("sdev"), 24], 255], 32],
                                    vec![sym("and"), sym("sdev"), 16777215]
                                ]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 48]],
                            vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("tmp")]]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("rc"), 0], vec![sym("ret"), sym("rc")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                vec![sym("trunc"), sym("i32"), vec![sym("load"), sym("i64"), sym("tmp"), 0]]
                            ],
                            vec![sym("store"), sym("i32"), sym("out"), 4, vec![sym("trunc"), sym("i32"), 0]],
                            vec![sym("store"), sym("i64"), sym("out"), 8, vec![sym("load"), sym("i64"), sym("tmp"), 8]],
                            vec![sym("store"), sym("i64"), sym("out"), 16, vec![sym("load"), sym("i64"), sym("tmp"), 16]],
                            vec![sym("store"), sym("i64"), sym("out"), 24, 0],
                            vec![sym("store"), sym("i64"), sym("out"), 32, vec![sym("load"), sym("i64"), sym("tmp"), 24]],
                            vec![sym("store"), sym("i64"), sym("out"), 40, vec![sym("load"), sym("i64"), sym("tmp"), 32]],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Wrap path operations and descriptor flag changes in the PAL ABI.
// local
fn xa_air_rt_pal_fs_paths_and_flags() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_mkdir",
            vec![vec![sym("path"), sym("i64")], vec![sym("mode"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "mkdir", 0, sym("path"), sym("mode")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("mkdirat"), -100, sym("path"), sym("mode")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_unlink",
            vec![vec![sym("path"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "unlink", 0, sym("path")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("unlinkat"), -100, sym("path"), 0]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_rename",
            vec![vec![sym("src"), sym("i64")], vec![sym("dst"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "rename", 0, sym("src"), sym("dst")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("renameat"), -100, sym("src"), -100, sym("dst")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_readlink",
            vec![vec![sym("path"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("buflen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("call-ext-raw"), "readlink", 0, sym("path"), sym("buf"), sym("buflen")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("readlinkat"), -100, sym("path"), sym("buf"), sym("buflen")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getcwd",
            vec![vec![sym("buf"), sym("i64")], vec![sym("buflen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("i64"), vec![sym("call-ext-raw"), "getcwd", 0, sym("buf"), sym("buflen")]]],
                        vec![sym("if"), vec![sym("=="), sym("p"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![
                                    sym("and"),
                                    vec![sym("<"), sym("n"), sym("buflen")],
                                    vec![
                                        sym("!="),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("buf"), sym("n")]], 0]
                                        ],
                                        0
                                    ]
                                ],
                                vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                            ],
                            vec![sym("ret"), vec![sym("+"), sym("n"), 1]]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("getcwd"), sym("buf"), sym("buflen")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_chmod",
            vec![vec![sym("path"), sym("i64")], vec![sym("mode"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "chmod", 0, sym("path"), sym("mode")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("fchmodat"), -100, sym("path"), sym("mode"), 0]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_fcntl_nonblock",
            vec![vec![sym("fd"), sym("i64")], vec![sym("on"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("fl"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("fl"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("nfl"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("on"), 0],
                                        vec![sym("or"), sym("fl"), 4],
                                        vec![sym("and"), sym("fl"), -5]
                                    ]
                                ],
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 4, sym("nfl")]]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("fl"), sym("i64"), vec![sym("sys"), sym("fcntl"), sym("fd"), 3, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("fl"), 0], vec![sym("ret"), sym("fl")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nfl"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("on"), 0],
                                        vec![sym("or"), sym("fl"), 2048],
                                        vec![sym("and"), sym("fl"), -2049]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("sys"), sym("fcntl"), sym("fd"), 4, sym("nfl")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_fcntl_cloexec",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 2, 1]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("fcntl"), sym("fd"), 2, 1]]]
            ]
        ]
    ]
}

/// Provide clocks, RNG, exit, pipes, and executable path lookup.
// local
fn xa_air_rt_pal_fs_process_basics() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_clock_ns",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "clock_gettime", 0, 6, sym("ts_i")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("let"),
                            vec![vec![sym("ts"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("+"),
                                    vec![sym("*"), vec![sym("load"), sym("i64"), sym("ts"), 0], 1000000000],
                                    vec![sym("load"), sym("i64"), sym("ts"), 8]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]],
                            vec![
                                sym("_rc"),
                                sym("i64"),
                                vec![sym("sys"), sym("clock_gettime"), 1, vec![sym("ptr->i64"), sym("ts")]]
                            ]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("+"),
                                vec![sym("*"), vec![sym("load"), sym("i64"), sym("ts"), 0], 1000000000],
                                vec![sym("load"), sym("i64"), sym("ts"), 8]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_nanosleep",
            vec![vec![sym("ns"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<="), sym("ns"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("ts"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]
                ],
                vec![sym("store"), sym("i64"), sym("ts"), 0, vec![sym("sdiv"), sym("ns"), 1000000000]],
                vec![sym("store"), sym("i64"), sym("ts"), 8, vec![sym("srem"), sym("ns"), 1000000000]],
                vec![
                    sym("impl"),
                    vec![
                        sym("apple"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "nanosleep", 0, sym("ts_i"), 0]]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("nanosleep"), sym("ts_i"), 0]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getrandom",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![sym("call-ext-raw-void"), "arc4random_buf", 0, sym("buf"), sym("n")],
                    vec![sym("ret"), sym("n")]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("getrandom"), sym("buf"), sym("n"), 0]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_exit",
            vec![vec![sym("code"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("call-ext-raw-void"), "_exit", 0, sym("code")]],
                vec![sym("portable"), vec![sym("sys-void"), sym("exit_group"), sym("code")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_pipe",
            vec![vec![sym("fds_ptr"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pipe", 0, sym("fds_ptr")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rfd"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("fds_ptr")], 0]
                                    ]
                                ],
                                vec![
                                    sym("wfd"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("fds_ptr")], 4]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_pal_fcntl_cloexec", sym("rfd")],
                            vec![sym("call-void"), "rt_pal_fcntl_cloexec", sym("wfd")],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("pipe2"), sym("fds_ptr"), 524288]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_self_exe",
            vec![vec![sym("buf"), sym("i64")], vec![sym("buflen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("let"),
                        vec![vec![sym("sz_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("sz_i")],
                            0,
                            vec![sym("trunc"), sym("i32"), sym("buflen")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "_NSGetExecutablePath", 0, sym("buf"), sym("sz_i")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("!="), sym("rc"), 0], vec![sym("ret"), -34]],
                            vec![
                                sym("let"),
                                vec![vec![sym("n"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<"), sym("n"), sym("buflen")],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("buf"), sym("n")]], 0]
                                            ],
                                            0
                                        ]
                                    ],
                                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                                ],
                                vec![sym("ret"), sym("n")]
                            ]
                        ]
                    ]
                ],
                vec![sym("ios"), vec![sym("ret"), -38]],
                vec![sym("ios-sim"), vec![sym("ret"), -38]],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ]
    ]
}

/// Enumerate directory entries through the native filesystem ABI.
// local
fn xa_air_rt_pal_fs_directory_list() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_dir_list",
            vec![vec![sym("path_cstr"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("dirp"), sym("i64"), vec![sym("call-ext-raw"), "opendir", 0, sym("path_cstr")]]],
                        vec![sym("if"), vec![sym("=="), sym("dirp"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("buf"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 65536, 3, 34, -1, 0]],
                                vec![sym("cap"), sym("i64"), 65536],
                                vec![sym("used"), sym("i64"), 0],
                                vec![sym("oom"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                    vec![sym("call-void"), "rt_gc_oom"],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ent"), sym("i64"), vec![sym("call-ext-raw"), "readdir", 0, sym("dirp")]]],
                                    vec![sym("if"), vec![sym("=="), sym("ent"), 0], vec![sym("break")]],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("namlen"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("ent")], 18]]
                                            ],
                                            vec![sym("name_p"), sym("i64"), vec![sym("+"), sym("ent"), 21]],
                                            vec![sym("skip"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("namlen"), 1],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("=="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 0]],
                                                    46
                                                ],
                                                vec![sym("set!"), sym("skip"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("namlen"), 2],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 0]],
                                                        46
                                                    ],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 1]],
                                                        46
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("skip"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("skip"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u>"), vec![sym("+"), vec![sym("+"), sym("used"), sym("namlen")], 2], sym("cap")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("nb"),
                                                                sym("i64"),
                                                                vec![sym("sys"), sym("mmap"), 0, vec![sym("shl"), sym("cap"), 1], 3, 34, -1, 0]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("or"), vec![sym("<="), sym("nb"), 0], vec![sym("u>"), sym("nb"), -4096]],
                                                            vec![sym("progn"), vec![sym("set!"), sym("oom"), 1], vec![sym("break")]]
                                                        ],
                                                        vec![
                                                            sym("memcpy"),
                                                            vec![sym("i64->ptr"), sym("nb")],
                                                            vec![sym("i64->ptr"), sym("buf")],
                                                            sym("used")
                                                        ],
                                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                        vec![sym("set!"), sym("buf"), sym("nb")],
                                                        vec![sym("set!"), sym("cap"), vec![sym("shl"), sym("cap"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("buf"), sym("used")]],
                                                    0,
                                                    vec![sym("trunc"), sym("i16"), sym("namlen")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("namlen"), 0],
                                                    vec![
                                                        sym("memcpy"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("buf"), sym("used")], 2]],
                                                        vec![sym("i64->ptr"), sym("name_p")],
                                                        sym("namlen")
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("used"), vec![sym("+"), vec![sym("+"), sym("used"), sym("namlen")], 2]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("oom"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                    vec![sym("call-void"), "rt_gc_oom"],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                    vec![sym("acc"), sym("val"), vec![None]],
                                    vec![sym("off"), sym("i64"), 0]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, sym("buf")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, sym("cap")],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("off"), sym("used")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("nl"),
                                                sym("i64"),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("buf"), sym("off")]], 0]
                                                ]
                                            ],
                                            vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("nl")]],
                                            vec![sym("dst"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("nl"), 0],
                                            vec![
                                                sym("memcpy"),
                                                vec![sym("i64->ptr"), sym("dst")],
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("buf"), sym("off")], 2]],
                                                sym("nl")
                                            ]
                                        ],
                                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
                                        vec![sym("set!"), sym("off"), vec![sym("+"), vec![sym("+"), sym("off"), sym("nl")], 2]]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                vec![sym("ret"), sym("acc")]
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![None]]]
            ]
        ]
    ]
}

/// Provide process spawning and PATH-based executable lookup.
// local
fn xa_air_rt_pal_fs_spawn() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_posix_spawn",
            vec![
                vec![sym("pid_out"), sym("i64")],
                vec![sym("path"), sym("i64")],
                vec![sym("file_actions"), sym("i64")],
                vec![sym("attrp"), sym("i64")],
                vec![sym("argv"), sym("i64")],
                vec![sym("envp"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("call-ext-raw"),
                                            "posix_spawn",
                                            0,
                                            sym("pid_out"),
                                            sym("path"),
                                            sym("file_actions"),
                                            sym("attrp"),
                                            sym("argv"),
                                            sym("envp")
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("rc"), 0],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc")]]]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("ios"), vec![sym("ret"), -38]],
                vec![sym("ios-sim"), vec![sym("ret"), -38]],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_spawn_exec",
            vec![
                vec![sym("path"), sym("i64")],
                vec![sym("argv"), sym("i64")],
                vec![sym("envp"), sym("i64")],
                vec![sym("in_fd"), sym("i64")],
                vec![sym("out_fd"), sym("i64")],
                vec![sym("err_fd"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("attr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("fa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("sigset_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("pid_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![
                                sym("rc1"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "posix_spawnattr_init", 0, sym("attr_i")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("rc1"), 0],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                        ],
                        vec![sym("call-ext-raw-void"), "posix_spawnattr_setflags", 0, sym("attr_i"), 16388],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("sigset_i")],
                            0,
                            vec![sym("trunc"), sym("i32"), 16781312]
                        ],
                        vec![sym("call-ext-raw-void"), "posix_spawnattr_setsigdefault", 0, sym("attr_i"), sym("sigset_i")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc2"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "posix_spawn_file_actions_init", 0, sym("fa_i")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc2"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-ext-raw-void"), "posix_spawnattr_destroy", 0, sym("attr_i")],
                                    vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("in_fd"), 0], vec![sym("!="), sym("in_fd"), 0]],
                                vec![sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0, sym("fa_i"), sym("in_fd"), 0],
                                vec![sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, sym("fa_i"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("out_fd"), 0], vec![sym("!="), sym("out_fd"), 1]],
                                vec![sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0, sym("fa_i"), sym("out_fd"), 1],
                                vec![sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, sym("fa_i"), 1]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("err_fd"), 0], vec![sym("!="), sym("err_fd"), 2]],
                                vec![sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0, sym("fa_i"), sym("err_fd"), 2],
                                vec![sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, sym("fa_i"), 2]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("pid_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 0]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc3"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![
                                                    sym("call-ext-raw"),
                                                    "posix_spawn",
                                                    0,
                                                    sym("pid_i"),
                                                    sym("path"),
                                                    sym("fa_i"),
                                                    sym("attr_i"),
                                                    sym("argv"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("envp"), 0],
                                                        sym("envp"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("call-ext-raw"), "_NSGetEnviron", 0]],
                                                            0
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("call-ext-raw-void"), "posix_spawn_file_actions_destroy", 0, sym("fa_i")],
                                vec![sym("call-ext-raw-void"), "posix_spawnattr_destroy", 0, sym("attr_i")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("rc3"), 0],
                                    vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                                ],
                                vec![
                                    sym("ret"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("pid_i")], 0]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("ios"), vec![sym("ret"), -38]],
                vec![sym("ios-sim"), vec![sym("ret"), -38]],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_spawn_exec_search",
            vec![
                vec![sym("cmd"), sym("i64")],
                vec![sym("argv"), sym("i64")],
                vec![sym("envp"), sym("i64")],
                vec![sym("in_fd"), sym("i64")],
                vec![sym("out_fd"), sym("i64")],
                vec![sym("err_fd"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("clen"), sym("i64"), 0],
                            vec![sym("has_slash"), sym("i64"), 0],
                            vec![sym("pid"), sym("i64"), -2],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("pbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]],
                            vec![sym("st_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 160]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("clen"), 4096],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd")], sym("clen")]
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("c"), 0], vec![sym("break")]],
                                vec![sym("if"), vec![sym("=="), sym("c"), 47], vec![sym("set!"), sym("has_slash"), 1]]
                            ],
                            vec![sym("set!"), sym("clen"), vec![sym("+"), sym("clen"), 1]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("clen"), 0], vec![sym("ret"), -2]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("has_slash"), 0],
                            vec![
                                sym("tailcall"),
                                "rt_pal_spawn_exec",
                                sym("cmd"),
                                sym("argv"),
                                sym("envp"),
                                sym("in_fd"),
                                sym("out_fd"),
                                sym("err_fd")
                            ]
                        ],
                        vec![sym("if"), vec![sym(">="), sym("clen"), 480], vec![sym("ret"), -36]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), 3],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("pv"),
                                        sym("val"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("k"), 0],
                                            vec![sym("data"), "rt_d_w1s_usrbin"],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("k"), 1],
                                                vec![sym("data"), "rt_d_w1s_bin"],
                                                vec![sym("data"), "rt_d_w1s_usrlocbin"]
                                            ]
                                        ]
                                    ],
                                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("pv")], 2]],
                                    vec![sym("pl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]]
                                ],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("pbuf")],
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("po"), 16]],
                                    sym("pl")
                                ],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("pbuf"), sym("pl")]],
                                    vec![sym("i64->ptr"), sym("cmd")],
                                    vec![sym("+"), sym("clen"), 1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "stat", 0, sym("pbuf"), sym("st_buf")]]
                                        ],
                                        0
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("set!"),
                                            sym("pid"),
                                            vec![
                                                sym("call"),
                                                "rt_pal_spawn_exec",
                                                sym("pbuf"),
                                                sym("argv"),
                                                sym("envp"),
                                                sym("in_fd"),
                                                sym("out_fd"),
                                                sym("err_fd")
                                            ]
                                        ],
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("ret"), sym("pid")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ]
    ]
}

/// Return PAL file, filesystem, time, RNG, and process routines.
pub fn xa_air_rt_pal_fs_routines() -> Val {
    let __th_1 = xa_air_rt_pal_fs_spawn();
    let __th_2 = xa_append_fast(xa_air_rt_pal_fs_directory_list(), __th_1);
    let __th_3 = xa_append_fast(xa_air_rt_pal_fs_process_basics(), __th_2);
    let __th_4 = xa_append_fast(xa_air_rt_pal_fs_paths_and_flags(), __th_3);
    xa_append_fast(xa_air_rt_pal_fs_file_io(), __th_4)
}

/// Provide basic thread creation, handle lookup, and joins.
// local
fn xa_air_rt_pal_sync_net_threads() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_thread_spawn",
            vec![
                vec![sym("fn_ptr"), sym("i64")],
                vec![sym("arg"), sym("i64")],
                vec![sym("out_tid"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "pthread_create", 0, sym("out_tid"), 0, sym("fn_ptr"), sym("arg")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("rc"), 0],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc")]]]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("call"), "rt_clone_thread", sym("fn_ptr"), sym("arg"), sym("out_tid"), 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), sym("rc")]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_spawn_thread",
            vec![
                vec![sym("entry"), sym("i64")],
                vec![sym("arg"), sym("i64")],
                vec![sym("sbase"), sym("i64")],
                vec![sym("ssz"), sym("i64")],
                vec![sym("tc"), sym("i64")],
                vec![sym("counted"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("tailcall"),
                        "rt_clone_thread",
                        sym("entry"),
                        sym("arg"),
                        vec![sym("+"), sym("sbase"), vec![sym("-"), sym("ssz"), 16]],
                        sym("tc")
                    ]
                ],
                vec![
                    sym("linux"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("desc"), sym("i64"), vec![sym("+"), sym("sbase"), vec![sym("-"), sym("ssz"), 64]]],
                            vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("desc")]],
                            vec![sym("attr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                            vec![sym("hout_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("entry")],
                        vec![sym("store"), sym("i64"), sym("dp"), 8, sym("arg")],
                        vec![sym("store"), sym("i64"), sym("dp"), 16, sym("tc")],
                        vec![sym("store"), sym("i64"), sym("dp"), 24, vec![sym("tc-load"), sym("ffi-host-gs")]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hout_i")], 0, 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("arc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_attr_init", 0, sym("attr_i")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("arc"), 0],
                                vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("arc")]]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("src"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![
                                                sym("call-ext-raw"),
                                                "pthread_attr_setstack",
                                                0,
                                                sym("attr_i"),
                                                vec![sym("+"), sym("sbase"), 4096],
                                                vec![sym("-"), sym("ssz"), 4160]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("src"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                    vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("src")]]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("counted"), 0],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]], 0, 1]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("crc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![
                                                sym("call-ext-raw"),
                                                "pthread_create",
                                                0,
                                                sym("hout_i"),
                                                sym("attr_i"),
                                                vec![sym("sym-addr"), "rt_thr_pthread_start"],
                                                sym("desc")
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("crc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("counted"), 0],
                                        vec![
                                            sym("xadd"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                            0,
                                            -1
                                        ]
                                    ],
                                    vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("crc")]]]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hout_i")], 0]]
                        ]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("hout_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                            vec![
                                sym("lib_p"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("counted"), 0],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                                0
                                            ],
                                            0
                                        ]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            vec![sym("rc"), sym("i64"), 0]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hout_i")], 0, 0],
                        vec![
                            sym("set!"),
                            sym("rc"),
                            vec![
                                sym("call"),
                                "rt_pal_thread_spawn_tc_opts",
                                sym("entry"),
                                sym("arg"),
                                sym("tc"),
                                sym("hout_i"),
                                sym("lib_p"),
                                sym("lib_p")
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), sym("rc")]],
                        vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hout_i")], 0]]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("tailcall"),
                        "rt_clone_thread",
                        sym("entry"),
                        sym("arg"),
                        vec![sym("+"), sym("sbase"), vec![sym("-"), sym("ssz"), 16]],
                        sym("tc")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_thread_handle",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), vec![sym("sys"), sym("gettid")]]],
                vec![sym("linux"), vec![sym("ret"), vec![sym("call-ext-raw"), "pthread_self", 0]]],
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            0
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("or"), vec![sym("call-ext-raw"), "pthread_self", 0], vec![sym("shl"), 1, 63]]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            0
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("or"), vec![sym("call-ext-raw"), "pthread_self", 0], vec![sym("shl"), 1, 63]]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("gettid")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_thread_tryjoin",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("linux"),
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("sext"),
                                sym("i64"),
                                vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_tryjoin_np", 0, sym("h"), 0]]
                            ],
                            0
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_thread_join",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("h"), 0],
                        vec![sym("call-ext-raw-void"), "pthread_join", 0, sym("h"), 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("h"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-ext-raw-void"),
                                "pthread_join",
                                0,
                                vec![sym("and"), sym("h"), 9223372036854775807],
                                0
                            ],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("h"), 0],
                        vec![sym("call-ext-raw-void"), "pthread_join", 0, sym("h"), 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("h"), 0],
                        vec![
                            sym("call-ext-raw-void"),
                            "pthread_join",
                            0,
                            vec![sym("and"), sym("h"), 9223372036854775807],
                            0
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ]
    ]
}

/// Provide pthread trampoline setup, teardown, and the fail-closed fallback.
// local
fn xa_air_rt_pal_sync_net_trampoline() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_pthread_trampoline_prep",
            vec![vec![sym("pkt"), sym("i64")], vec![sym("out_buf"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("pkt")]],
                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("out_buf")]],
                            vec![sym("entry_fn"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 0]],
                            vec![sym("arg"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 8]],
                            vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 16]]
                        ],
                        vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                        vec![sym("store"), sym("i64"), sym("op"), 0, sym("entry_fn")],
                        vec![sym("store"), sym("i64"), sym("op"), 8, sym("arg")],
                        vec![sym("store"), sym("i64"), sym("op"), 16, sym("tc")],
                        vec![sym("store"), sym("i64"), sym("op"), 24, 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("slim"), sym("i64"), vec![sym("call"), "rt_pal_stack_limit_raw"]]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 504]],
                                0,
                                sym("slim")
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0, 1],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ],
                                1
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("key"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                vec![sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), sym("tc")],
                                vec![sym("store"), sym("i64"), sym("op"), 24, 1]
                            ]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("pkt")]],
                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("out_buf")]],
                            vec![sym("entry_fn"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 0]],
                            vec![sym("arg"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 8]],
                            vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 16]]
                        ],
                        vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                        vec![sym("store"), sym("i64"), sym("op"), 0, sym("entry_fn")],
                        vec![sym("store"), sym("i64"), sym("op"), 8, sym("arg")],
                        vec![sym("store"), sym("i64"), sym("op"), 16, sym("tc")],
                        vec![sym("store"), sym("i64"), sym("op"), 24, 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("slim"), sym("i64"), vec![sym("call"), "rt_pal_stack_limit_raw"]]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 504]],
                                0,
                                sym("slim")
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0, 1],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ],
                                1
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("key"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                vec![sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), sym("tc")],
                                vec![sym("store"), sym("i64"), sym("op"), 24, 1]
                            ]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_pthread_trampoline_fini",
            vec![vec![sym("tls_bound"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tls_bound"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("key"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ]
                            ],
                            vec![sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tls_bound"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("key"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ]
                            ],
                            vec![sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_pthread_trampoline",
            vec![vec![sym("pkt"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("call-ext-raw-void"), "abort", 0], vec![sym("ret"), 0]],
                vec![sym("android"), vec![sym("call-ext-raw-void"), "abort", 0], vec![sym("ret"), 0]],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ]
    ]
}

/// Start runtime threads with a thread context and optional join handle.
// local
fn xa_air_rt_pal_sync_net_spawn_tc() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_thread_spawn_tc_opts",
            vec![
                vec![sym("entry_fn"), sym("i64")],
                vec![sym("arg"), sym("i64")],
                vec![sym("tc"), sym("i64")],
                vec![sym("out_tid"), sym("i64")],
                vec![sym("joinable"), sym("i64")],
                vec![sym("counted"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("entry_fn"), vec![sym("sym-addr"), "rt_pal_pthread_trampoline_prep"]],
                            vec![sym("=="), sym("entry_fn"), vec![sym("sym-addr"), "rt_pal_pthread_trampoline_fini"]]
                        ],
                        vec![sym("ret"), -22]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("pkt"), sym("i64"), vec![sym("call-ext-raw"), "malloc", 0, 32]]],
                        vec![sym("if"), vec![sym("=="), sym("pkt"), 0], vec![sym("ret"), -12]],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("pkt")]]],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, sym("entry_fn")],
                            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("arg")],
                            vec![sym("store"), sym("i64"), sym("pp"), 16, sym("tc")],
                            vec![sym("store"), sym("i64"), sym("pp"), 24, 0]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("attr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
                                vec![
                                    sym("rc1"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_attr_init", 0, sym("attr_i")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc1"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                    vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("joinable"), 0],
                                vec![sym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0, sym("attr_i"), 2]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc2"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![sym("call-ext-raw"), "pthread_attr_setstacksize", 0, sym("attr_i"), 8388608]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("rc2"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                        vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                        vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("counted"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]], 0, 1]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rc3"),
                                            sym("i64"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    vec![
                                                        sym("call-ext-raw"),
                                                        "pthread_create",
                                                        0,
                                                        sym("out_tid"),
                                                        sym("attr_i"),
                                                        vec![sym("sym-addr"), "rt_pal_pthread_trampoline"],
                                                        sym("pkt")
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("rc3"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("counted"), 0],
                                                vec![
                                                    sym("xadd"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                                    0,
                                                    -1
                                                ]
                                            ],
                                            vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                                        ]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("entry_fn"), vec![sym("sym-addr"), "rt_pal_pthread_trampoline_prep"]],
                            vec![sym("=="), sym("entry_fn"), vec![sym("sym-addr"), "rt_pal_pthread_trampoline_fini"]]
                        ],
                        vec![sym("ret"), -22]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("pkt"), sym("i64"), vec![sym("call-ext-raw"), "malloc", 0, 32]]],
                        vec![sym("if"), vec![sym("=="), sym("pkt"), 0], vec![sym("ret"), -12]],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("pkt")]]],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, sym("entry_fn")],
                            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("arg")],
                            vec![sym("store"), sym("i64"), sym("pp"), 16, sym("tc")],
                            vec![sym("store"), sym("i64"), sym("pp"), 24, 0]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("attr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
                                vec![
                                    sym("rc1"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_attr_init", 0, sym("attr_i")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc1"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                    vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("joinable"), 0],
                                    vec![sym("!="), sym("entry_fn"), vec![sym("sym-addr"), "rt_pool_worker_entry"]]
                                ],
                                vec![sym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0, sym("attr_i"), 1]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc2"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![sym("call-ext-raw"), "pthread_attr_setstacksize", 0, sym("attr_i"), 8388608]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("rc2"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                        vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                        vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("counted"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]], 0, 1]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rc3"),
                                            sym("i64"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    vec![
                                                        sym("call-ext-raw"),
                                                        "pthread_create",
                                                        0,
                                                        sym("out_tid"),
                                                        sym("attr_i"),
                                                        vec![sym("sym-addr"), "rt_pal_pthread_trampoline"],
                                                        sym("pkt")
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("rc3"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("counted"), 0],
                                                vec![
                                                    sym("xadd"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                                    0,
                                                    -1
                                                ]
                                            ],
                                            vec![sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                                        ]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_thread_spawn_tc",
            vec![
                vec![sym("entry_fn"), sym("i64")],
                vec![sym("arg"), sym("i64")],
                vec![sym("tc"), sym("i64")],
                vec![sym("out_tid"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_pal_thread_spawn_tc_opts",
                sym("entry_fn"),
                sym("arg"),
                sym("tc"),
                sym("out_tid"),
                0,
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_thread_spawn_tc_lib",
            vec![
                vec![sym("entry_fn"), sym("i64")],
                vec![sym("arg"), sym("i64")],
                vec![sym("tc"), sym("i64")],
                vec![sym("out_tid"), sym("i64")],
                vec![sym("counted"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            0
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_pal_thread_spawn_tc_opts",
                            sym("entry_fn"),
                            sym("arg"),
                            sym("tc"),
                            sym("out_tid"),
                            1,
                            sym("counted")
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_pal_thread_spawn_tc_opts",
                        sym("entry_fn"),
                        sym("arg"),
                        sym("tc"),
                        sym("out_tid"),
                        0,
                        0
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ]
    ]
}

/// Expose thread identity, stack bounds, and scheduler yield.
// local
fn xa_air_rt_pal_sync_net_stack_and_yield() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_tid",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tid_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![
                                sym("_rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_threadid_np", 0, 0, sym("tid_i")]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tid_i")], 0]]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("gettid")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_stack_limit",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("self"), sym("i64"), vec![sym("call-ext-raw"), "pthread_self", 0]],
                            vec![sym("top"), sym("i64"), vec![sym("call-ext-raw"), "pthread_get_stackaddr_np", 0, sym("self")]],
                            vec![sym("sz"), sym("i64"), vec![sym("call-ext-raw"), "pthread_get_stacksize_np", 0, sym("self")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("u>"), sym("top"), sym("sz")], vec![sym("u>"), sym("sz"), 131072]],
                            vec![sym("ret"), vec![sym("+"), vec![sym("-"), sym("top"), sym("sz")], 65536]]
                        ],
                        vec![sym("ret"), vec![sym("-"), vec![sym("fp-get")], 524288]]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lim"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_main_stk_limit"]], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("lim"), 0], vec![sym("ret"), sym("lim")]],
                        vec![sym("ret"), vec![sym("-"), vec![sym("fp-get")], 6291456]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_stack_limit_raw",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lim"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_main_stk_limit"]], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("lim"), 0], vec![sym("ret"), sym("lim")]],
                        vec![sym("ret"), vec![sym("-"), vec![sym("fp-get")], 524288]]
                    ]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("self"), sym("i64"), vec![sym("call-ext-raw"), "pthread_self", 0]],
                            vec![sym("top"), sym("i64"), vec![sym("call-ext-raw"), "pthread_get_stackaddr_np", 0, sym("self")]],
                            vec![sym("sz"), sym("i64"), vec![sym("call-ext-raw"), "pthread_get_stacksize_np", 0, sym("self")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("u>"), sym("top"), sym("sz")], vec![sym("u>"), sym("sz"), 131072]],
                            vec![sym("ret"), vec![sym("+"), vec![sym("-"), sym("top"), sym("sz")], 65536]]
                        ],
                        vec![sym("ret"), vec![sym("-"), vec![sym("fp-get")], 524288]]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("attr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
                            vec![sym("addr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("sz_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("self"), sym("i64"), vec![sym("call-ext-raw"), "pthread_self", 0]],
                            vec![
                                sym("rc1"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "pthread_getattr_np", 0, sym("self"), sym("attr_i")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc1"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc2"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![sym("call-ext-raw"), "pthread_attr_getstack", 0, sym("attr_i"), sym("addr_i"), sym("sz_i")]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("rc2"), 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("base"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("addr_i")], 0]
                                            ],
                                            vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sz_i")], 0]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("!="), sym("base"), 0], vec![sym("u>"), sym("sz"), 131072]],
                                            vec![sym("ret"), vec![sym("+"), sym("base"), 65536]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("-"), vec![sym("fp-get")], 524288]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sched_yield",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("call-ext-raw-void"), "sched_yield", 0]],
                vec![sym("portable"), vec![sym("sys-void"), sym("sched_yield")]]
            ]
        ]
    ]
}

/// Provide futex setup, teardown, wait, and wake across native ABIs.
// local
fn xa_air_rt_pal_sync_net_futex() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_futex_table_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("base"), sym("i64"), vec![sym("sym-addr"), "rt_pal_futex_table"]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 64],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("b"), sym("i64"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("i"), 7]]],
                                    vec![
                                        sym("rc1"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_mutex_init", 0, sym("b"), 0]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("rc1"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("j"), sym("i64"), vec![sym("-"), sym("i"), 1]]],
                                            vec![
                                                sym("while"),
                                                vec![sym(">="), sym("j"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("bj"), sym("i64"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("j"), 7]]]],
                                                    vec![sym("call-ext-raw-void"), "pthread_cond_destroy", 0, vec![sym("+"), sym("bj"), 64]],
                                                    vec![sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("bj")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("bj"), 112]], 0, 0]
                                                ],
                                                vec![sym("set!"), sym("j"), vec![sym("-"), sym("j"), 1]]
                                            ]
                                        ],
                                        vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rc2"),
                                            sym("i64"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    vec![sym("call-ext-raw"), "pthread_cond_init", 0, vec![sym("+"), sym("b"), 64], 0]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("rc2"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("b")],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("j"), sym("i64"), vec![sym("-"), sym("i"), 1]]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym(">="), sym("j"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("bj"), sym("i64"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("j"), 7]]]],
                                                        vec![sym("call-ext-raw-void"), "pthread_cond_destroy", 0, vec![sym("+"), sym("bj"), 64]],
                                                        vec![sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("bj")],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("bj"), 112]], 0, 0]
                                                    ],
                                                    vec![sym("set!"), sym("j"), vec![sym("-"), sym("j"), 1]]
                                                ]
                                            ],
                                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                        ]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 112]], 0, 1]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_futex_table_destroy",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("base"), sym("i64"), vec![sym("sym-addr"), "rt_pal_futex_table"]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 64],
                            vec![
                                sym("let"),
                                vec![vec![sym("b"), sym("i64"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("i"), 7]]]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 112]], 0],
                                        0
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-ext-raw-void"), "pthread_cond_destroy", 0, vec![sym("+"), sym("b"), 64]],
                                        vec![sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("b")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 112]], 0, 0]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_futex_wait",
            vec![
                vec![sym("addr"), sym("i64")],
                vec![sym("expected"), sym("i64")],
                vec![sym("timeout_ns"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("idx"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("addr"), 3], 63]],
                            vec![
                                sym("b"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], vec![sym("shl"), sym("idx"), 7]]
                            ],
                            vec![
                                sym("rc_lk"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("rc_lk"), 0],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc_lk")]]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cur"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("load-acq"), sym("i32"), vec![sym("i64->ptr"), sym("addr")], 0]
                                    ]
                                ],
                                vec![
                                    sym("exp32"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("trunc"), sym("i32"), sym("expected")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("cur"), sym("exp32")],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")],
                                    vec![sym("ret"), -11]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("timeout_ns"), -1],
                            vec![
                                sym("progn"),
                                vec![sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")],
                                vec![sym("ret"), -22]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("rc_w"), sym("i64"), 0]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("timeout_ns"), -1],
                                vec![
                                    sym("set!"),
                                    sym("rc_w"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "pthread_cond_wait", 0, vec![sym("+"), sym("b"), 64], sym("b")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                        vec![sym("ts"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("ts"), 0, vec![sym("sdiv"), sym("timeout_ns"), 1000000000]],
                                    vec![sym("store"), sym("i64"), sym("ts"), 8, vec![sym("srem"), sym("timeout_ns"), 1000000000]],
                                    vec![
                                        sym("set!"),
                                        sym("rc_w"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![
                                                    sym("call-ext-raw"),
                                                    "pthread_cond_timedwait_relative_np",
                                                    0,
                                                    vec![sym("+"), sym("b"), 64],
                                                    sym("b"),
                                                    sym("ts_i")
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")],
                            vec![sym("if"), vec![sym("=="), sym("rc_w"), 0], vec![sym("ret"), 0]],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc_w")]]]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("if"), vec![sym("<"), sym("timeout_ns"), -1], vec![sym("ret"), -22]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("timeout_ns"), -1],
                        vec![sym("ret"), vec![sym("sys"), sym("futex"), sym("addr"), 128, sym("expected"), 0, 0, 0]],
                        vec![
                            sym("let*"),
                            vec![vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]],
                            vec![sym("store"), sym("i64"), sym("ts"), 0, vec![sym("sdiv"), sym("timeout_ns"), 1000000000]],
                            vec![sym("store"), sym("i64"), sym("ts"), 8, vec![sym("srem"), sym("timeout_ns"), 1000000000]],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("sys"),
                                    sym("futex"),
                                    sym("addr"),
                                    128,
                                    sym("expected"),
                                    vec![sym("ptr->i64"), sym("ts")],
                                    0,
                                    0
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_futex_wake",
            vec![vec![sym("addr"), sym("i64")], vec![sym("count"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("idx"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("addr"), 3], 63]],
                            vec![
                                sym("b"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], vec![sym("shl"), sym("idx"), 7]]
                            ],
                            vec![
                                sym("rc_lk"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("rc_lk"), 0],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc_lk")]]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc_w"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "pthread_cond_broadcast", 0, vec![sym("+"), sym("b"), 64]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")],
                            vec![sym("if"), vec![sym("=="), sym("rc_w"), 0], vec![sym("ret"), 0]],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("rc_w")]]]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("futex"), sym("addr"), 129, sym("count"), 0, 0, 0]]
                ]
            ]
        ]
    ]
}

/// Translate socket address buffers between the PAL and Darwin layouts.
// local
fn xa_air_rt_pal_sync_net_sockaddr() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_sockaddr_to_darwin",
            vec![vec![sym("src"), sym("i64")], vec![sym("slen"), sym("i64")], vec![sym("dst"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("src"), 0],
                    vec![sym("<"), sym("slen"), 2],
                    vec![sym(">"), sym("slen"), 128]
                ],
                vec![sym("ret"), sym("src")]
            ],
            vec![
                sym("memcpy"),
                vec![sym("i64->ptr"), sym("dst")],
                vec![sym("i64->ptr"), sym("src")],
                sym("slen")
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("b0"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("dst")], 0]]
                    ],
                    vec![
                        sym("b1"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("dst")], 1]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("b1"), 0],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("b0"), 1], vec![sym("=="), sym("b0"), 2]],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("dst")],
                                0,
                                vec![
                                    sym("trunc"),
                                    sym("i8"),
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("=="), sym("b0"), 1], vec![sym(">"), sym("slen"), 106]],
                                        106,
                                        sym("slen")
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("dst")],
                                1,
                                vec![sym("trunc"), sym("i8"), sym("b0")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("b0"), 10],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("dst")],
                                    0,
                                    vec![sym("trunc"), sym("i8"), sym("slen")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("dst")],
                                    1,
                                    vec![sym("trunc"), sym("i8"), 30]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("ret"), sym("dst")]
        ],
        vec![
            sym("routine"),
            "rt_pal_sun_path_too_long",
            vec![vec![sym("sa"), sym("i64")], vec![sym("slen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("sa"), 0], vec![sym("<"), sym("slen"), 3]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("sa")], 0]],
                    1
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), 0], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("slen"), 2]]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("n"), sym("lim")],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("sa"), 2]], sym("n")]
                            ],
                            0
                        ],
                        vec![sym("break")]
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                ],
                vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("n"), 103], 1, 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sockaddr_len_darwin",
            vec![vec![sym("sa"), sym("i64")], vec![sym("slen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("sa"), 0], vec![sym("<"), sym("slen"), 2]],
                vec![sym("ret"), sym("slen")]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![
                        sym("=="),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa")], 1]],
                        1
                    ],
                    vec![sym(">"), sym("slen"), 106]
                ],
                vec![sym("ret"), 106]
            ],
            vec![sym("ret"), sym("slen")]
        ],
        vec![
            sym("routine"),
            "rt_pal_sockaddr_from_darwin",
            vec![vec![sym("addr"), sym("i64")], vec![sym("addrlen_ptr"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("addr"), 0], vec![sym("ret")]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("addrlen_ptr"), 0],
                    vec![
                        sym("<"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("addrlen_ptr")], 0]
                        ],
                        2
                    ]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("fam"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("addr")], 1]]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("fam"), 30], vec![sym("set!"), sym("fam"), 10]],
                vec![
                    sym("store"),
                    sym("i16"),
                    vec![sym("i64->ptr"), sym("addr")],
                    0,
                    vec![sym("trunc"), sym("i16"), sym("fam")]
                ]
            ],
            vec![sym("ret")]
        ]
    ]
}

/// Provide socket creation and connection setup on each native ABI.
// local
fn xa_air_rt_pal_sync_net_connections() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_socket",
            vec![
                vec![sym("domain"), sym("i64")],
                vec![sym("stype"), sym("i64")],
                vec![sym("proto"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ddom"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("domain"), 10], 30, sym("domain")]
                            ],
                            vec![sym("base_ty"), sym("i64"), vec![sym("and"), sym("stype"), 255]],
                            vec![sym("want_nb"), sym("b1"), vec![sym("!="), vec![sym("and"), sym("stype"), 2048], 0]],
                            vec![sym("want_ce"), sym("b1"), vec![sym("!="), vec![sym("and"), sym("stype"), 524288], 0]],
                            vec![
                                sym("fd"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "socket", 0, sym("ddom"), sym("base_ty"), sym("proto")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let"),
                            vec![vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("one_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 1]
                            ],
                            vec![sym("call-ext-raw-void"), "setsockopt", 0, sym("fd"), 65535, 4130, sym("one_i"), 4]
                        ],
                        vec![sym("if"), sym("want_ce"), vec![sym("call-void"), "rt_pal_fcntl_cloexec", sym("fd")]],
                        vec![sym("if"), sym("want_nb"), vec![sym("call-void"), "rt_pal_fcntl_nonblock", sym("fd"), 1]],
                        vec![sym("ret"), sym("fd")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("socket"), sym("domain"), sym("stype"), sym("proto")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_bind",
            vec![vec![sym("fd"), sym("i64")], vec![sym("addr"), sym("i64")], vec![sym("addrlen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0],
                        vec![sym("ret"), -36]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                            vec![
                                sym("p"),
                                sym("i64"),
                                vec![sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("call-ext-raw"),
                                            "bind",
                                            0,
                                            sym("fd"),
                                            sym("p"),
                                            vec![sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("bind"), sym("fd"), sym("addr"), sym("addrlen")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_listen",
            vec![vec![sym("fd"), sym("i64")], vec![sym("backlog"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "listen", 0, sym("fd"), sym("backlog")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("listen"), sym("fd"), sym("backlog")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_accept",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("addr"), sym("i64")],
                vec![sym("addrlen_ptr"), sym("i64")],
                vec![sym("flags"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cfd"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "accept", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("cfd"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
                        vec![sym("call-void"), "rt_pal_fcntl_cloexec", sym("cfd")],
                        vec![
                            sym("call-void"),
                            "rt_pal_fcntl_nonblock",
                            sym("cfd"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("flags"), 2048], 0], 1, 0]
                        ],
                        vec![sym("ret"), sym("cfd")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![sym("sys"), sym("accept4"), sym("fd"), sym("addr"), sym("addrlen_ptr"), sym("flags")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_connect",
            vec![vec![sym("fd"), sym("i64")], vec![sym("addr"), sym("i64")], vec![sym("addrlen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0],
                        vec![sym("ret"), -36]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                            vec![
                                sym("p"),
                                sym("i64"),
                                vec![sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("call-ext-raw"),
                                            "connect",
                                            0,
                                            sym("fd"),
                                            sym("p"),
                                            vec![sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("connect"), sym("fd"), sym("addr"), sym("addrlen")]]
                ]
            ]
        ]
    ]
}

/// Provide socket message I/O and map Darwin socket option numbers.
// local
fn xa_air_rt_pal_sync_net_messages() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_sendto",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("addr"), sym("i64")],
                vec![sym("addrlen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0],
                        vec![sym("ret"), -36]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                            vec![
                                sym("p"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("addr"), 0],
                                    vec![sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")],
                                    0
                                ]
                            ],
                            vec![sym("dfl0"), sym("i64"), vec![sym("and"), sym("flags"), -16449]],
                            vec![
                                sym("dfl"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("flags"), 64], 0],
                                    vec![sym("or"), sym("dfl0"), 128],
                                    sym("dfl0")
                                ]
                            ],
                            vec![
                                sym("dlen"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("p"), 0],
                                    vec![sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")],
                                    0
                                ]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("call-ext-raw"),
                                    "sendto",
                                    0,
                                    sym("fd"),
                                    sym("buf"),
                                    sym("n"),
                                    sym("dfl"),
                                    sym("p"),
                                    sym("dlen")
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("sys"),
                            sym("sendto"),
                            sym("fd"),
                            sym("buf"),
                            sym("n"),
                            sym("flags"),
                            sym("addr"),
                            sym("addrlen")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sendmsg",
            vec![vec![sym("fd"), sym("i64")], vec![sym("mh"), sym("i64")], vec![sym("flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("dfl0"), sym("i64"), vec![sym("and"), sym("flags"), -16449]],
                            vec![
                                sym("dfl"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("flags"), 64], 0],
                                    vec![sym("or"), sym("dfl0"), 128],
                                    sym("dfl0")
                                ]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("call-ext-raw"), "sendmsg", 0, sym("fd"), sym("mh"), sym("dfl")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_recvfrom",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("addr"), sym("i64")],
                vec![sym("addrlen_ptr"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("dfl0"), sym("i64"), vec![sym("and"), sym("flags"), -65]],
                            vec![
                                sym("dfl"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("flags"), 64], 0],
                                    vec![sym("or"), sym("dfl0"), 128],
                                    sym("dfl0")
                                ]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("call-ext-raw"),
                                    "recvfrom",
                                    0,
                                    sym("fd"),
                                    sym("buf"),
                                    sym("n"),
                                    sym("dfl"),
                                    sym("addr"),
                                    sym("addrlen_ptr")
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("sys"),
                            sym("recvfrom"),
                            sym("fd"),
                            sym("buf"),
                            sym("n"),
                            sym("flags"),
                            sym("addr"),
                            sym("addrlen_ptr")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_darwin_so_opt",
            vec![vec![sym("optname"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("optname"), 1], vec![sym("ret"), 1]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 2], vec![sym("ret"), 4]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 3], vec![sym("ret"), 4104]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 4], vec![sym("ret"), 4103]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 5], vec![sym("ret"), 16]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 6], vec![sym("ret"), 32]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 7], vec![sym("ret"), 4097]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 8], vec![sym("ret"), 4098]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 9], vec![sym("ret"), 8]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 10], vec![sym("ret"), 256]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 13], vec![sym("ret"), 4224]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 15], vec![sym("ret"), 512]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 18], vec![sym("ret"), 4100]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 19], vec![sym("ret"), 4099]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 20], vec![sym("ret"), 4102]],
            vec![sym("if"), vec![sym("=="), sym("optname"), 21], vec![sym("ret"), 4101]],
            vec![sym("ret"), -1]
        ]
    ]
}

/// Provide socket option access, name queries, shutdown, and polling.
// local
fn xa_air_rt_pal_sync_net_options_and_poll() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_setsockopt",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("level"), sym("i64")],
                vec![sym("optname"), sym("i64")],
                vec![sym("optval"), sym("i64")],
                vec![sym("optlen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dlvl"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("level"), 1], 65535, sym("level")]
                            ],
                            vec![
                                sym("dopt"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("level"), 1],
                                    vec![sym("call"), "rt_pal_darwin_so_opt", sym("optname")],
                                    sym("optname")
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("dopt"), 0], vec![sym("ret"), -92]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("=="), sym("level"), 41], vec![sym("=="), sym("optname"), 26]],
                            vec![sym("set!"), sym("dopt"), 27]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![
                                                sym("call-ext-raw"),
                                                "setsockopt",
                                                0,
                                                sym("fd"),
                                                sym("dlvl"),
                                                sym("dopt"),
                                                sym("optval"),
                                                sym("optlen")
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("sys"),
                            sym("setsockopt"),
                            sym("fd"),
                            sym("level"),
                            sym("optname"),
                            sym("optval"),
                            sym("optlen")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getsockopt",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("level"), sym("i64")],
                vec![sym("optname"), sym("i64")],
                vec![sym("optval"), sym("i64")],
                vec![sym("optlen_ptr"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dlvl"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("level"), 1], 65535, sym("level")]
                            ],
                            vec![
                                sym("dopt"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("level"), 1],
                                    vec![sym("call"), "rt_pal_darwin_so_opt", sym("optname")],
                                    sym("optname")
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("dopt"), 0], vec![sym("ret"), -92]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("=="), sym("level"), 41], vec![sym("=="), sym("optname"), 26]],
                            vec![sym("set!"), sym("dopt"), 27]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![
                                                sym("call-ext-raw"),
                                                "getsockopt",
                                                0,
                                                sym("fd"),
                                                sym("dlvl"),
                                                sym("dopt"),
                                                sym("optval"),
                                                sym("optlen_ptr")
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("sys"),
                            sym("getsockopt"),
                            sym("fd"),
                            sym("level"),
                            sym("optname"),
                            sym("optval"),
                            sym("optlen_ptr")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getsockname",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("addr"), sym("i64")],
                vec![sym("addrlen_ptr"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), -38]],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_shutdown",
            vec![vec![sym("fd"), sym("i64")], vec![sym("how"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "shutdown", 0, sym("fd"), sym("how")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("shutdown"), sym("fd"), sym("how")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_poll",
            vec![
                vec![sym("fds"), sym("i64")],
                vec![sym("nfds"), sym("i64")],
                vec![sym("timeout_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "poll", 0, sym("fds"), sym("nfds"), sym("timeout_ms")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("timeout_ms"), 0],
                        vec![sym("ret"), vec![sym("sys"), sym("ppoll"), sym("fds"), sym("nfds"), 0, 0, 8]],
                        vec![
                            sym("let"),
                            vec![vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]],
                            vec![sym("store"), sym("i64"), sym("ts"), 0, vec![sym("sdiv"), sym("timeout_ms"), 1000]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("ts"),
                                8,
                                vec![sym("*"), vec![sym("srem"), sym("timeout_ms"), 1000], 1000000]
                            ],
                            vec![
                                sym("ret"),
                                vec![sym("sys"), sym("ppoll"), sym("fds"), sym("nfds"), vec![sym("ptr->i64"), sym("ts")], 0, 8]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
pub fn xa_air_rt_pal_sync_net_routines() -> Val {
    let __th_1 = xa_air_rt_pal_sync_net_options_and_poll();
    let __th_2 = xa_append_fast(xa_air_rt_pal_sync_net_messages(), __th_1);
    let __th_3 = xa_append_fast(xa_air_rt_pal_sync_net_connections(), __th_2);
    let __th_4 = xa_append_fast(xa_air_rt_pal_sync_net_sockaddr(), __th_3);
    let __th_5 = xa_append_fast(xa_air_rt_pal_sync_net_futex(), __th_4);
    let __th_6 = xa_append_fast(xa_air_rt_pal_sync_net_stack_and_yield(), __th_5);
    let __th_7 = xa_append_fast(xa_air_rt_pal_sync_net_spawn_tc(), __th_6);
    let __th_8 = xa_append_fast(xa_air_rt_pal_sync_net_trampoline(), __th_7);
    xa_append_fast(xa_air_rt_pal_sync_net_threads(), __th_8)
}

/// Bridge Linux memory, open, RNG, clock, and futex calls to native APIs.
// local
fn xa_air_rt_pal_compat_memory_and_time() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_sys_mmap",
            vec![
                vec![sym("addr"), sym("i64")],
                vec![sym("sz"), sym("i64")],
                vec![sym("prot"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("off"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dfl"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("flags"), 1], 0], 1, 2]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("flags"), 16], 0],
                            vec![sym("set!"), sym("dfl"), vec![sym("or"), sym("dfl"), 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("flags"), 32], 0],
                            vec![sym("set!"), sym("dfl"), vec![sym("or"), sym("dfl"), 4096]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("m"),
                                    sym("i64"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "mmap",
                                        0,
                                        sym("addr"),
                                        sym("sz"),
                                        sym("prot"),
                                        sym("dfl"),
                                        sym("fd"),
                                        sym("off")
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("m"), -1], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), sym("m")]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("sys"),
                            sym("mmap"),
                            sym("addr"),
                            sym("sz"),
                            sym("prot"),
                            sym("flags"),
                            sym("fd"),
                            sym("off")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_openat",
            vec![
                vec![sym("dirfd"), sym("i64")],
                vec![sym("path"), sym("i64")],
                vec![sym("lfl"), sym("i64")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("pfl"), sym("i64"), vec![sym("and"), sym("lfl"), 3]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 64], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 4]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 128], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 512]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 512], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 1024], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 2048], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 32]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 524288], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 64]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 32768], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 128]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 16384], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 256]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("dfd"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]],
                                vec![sym("os_fl"), sym("i64"), vec![sym("call"), "rt_pal_map_open_flags", sym("pfl")]],
                                vec![
                                    sym("fd"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "openat", 3, sym("dfd"), sym("path"), sym("os_fl"), sym("mode")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), sym("fd")]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![sym("sys"), sym("openat"), sym("dirfd"), sym("path"), sym("lfl"), sym("mode")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_getrandom",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_getrandom", sym("buf"), sym("n")]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_clock_gettime",
            vec![vec![sym("clk"), sym("i64")], vec![sym("ts_i"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("dclk"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("clk"), 1], 6, sym("clk")]],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "clock_gettime", 0, sym("dclk"), sym("ts_i")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("clock_gettime"), sym("clk"), sym("ts_i")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_nanosleep",
            vec![vec![sym("req"), sym("i64")], vec![sym("rem"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "nanosleep", 0, sym("req"), sym("rem")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("nanosleep"), sym("req"), sym("rem")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_futex",
            vec![
                vec![sym("addr"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("val"), sym("i64")],
                vec![sym("ts_i"), sym("i64")],
                vec![sym("u2"), sym("i64")],
                vec![sym("v3"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cmd"), sym("i64"), vec![sym("and"), sym("op"), 127]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("cmd"), 0], vec![sym("=="), sym("cmd"), 9]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ts_i"), 0],
                        vec![sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), -1],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]],
                                vec![sym("sec"), sym("i64"), vec![sym("load"), sym("i64"), sym("tp"), 0]],
                                vec![sym("nsec"), sym("i64"), vec![sym("load"), sym("i64"), sym("tp"), 8]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("<"), sym("sec"), 0],
                                    vec![sym("<"), sym("nsec"), 0],
                                    vec![sym(">="), sym("nsec"), 1000000000]
                                ],
                                vec![sym("ret"), -22]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ns"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym(">"), sym("sec"), 9223372036],
                                                vec![sym("and"), vec![sym("=="), sym("sec"), 9223372036], vec![sym(">"), sym("nsec"), 854775807]]
                                            ],
                                            9223372036854775807,
                                            vec![sym("+"), vec![sym("*"), sym("sec"), 1000000000], sym("nsec")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("cmd"), 9],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("now_ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                            vec![
                                                sym("crc"),
                                                sym("i64"),
                                                vec![
                                                    sym("call"),
                                                    "rt_pal_sys_clock_gettime",
                                                    vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("op"), 256], 0], 0, 1],
                                                    sym("now_ts")
                                                ]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("<"), sym("crc"), 0], vec![sym("ret"), sym("crc")]],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("now"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("*"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("now_ts")], 0], 1000000000],
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("now_ts")], 8]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("ns"),
                                                vec![sym("if"), vec![sym(">"), sym("ns"), sym("now")], vec![sym("-"), sym("ns"), sym("now")], 0]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("ns")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("cmd"), 1], vec![sym("=="), sym("cmd"), 10]],
                    vec![sym("tailcall"), "rt_pal_futex_wake", sym("addr"), sym("val")]
                ],
                vec![sym("ret"), -38]
            ]
        ]
    ]
}

/// Bridge legacy fd, polling, and path operations to native APIs.
// local
fn xa_air_rt_pal_compat_fd_and_paths() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_sys_fcntl",
            vec![vec![sym("fd"), sym("i64")], vec![sym("cmd"), sym("i64")], vec![sym("arg"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dcmd"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("cmd"), 1030],
                                    67,
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("cmd"), 0], vec![sym("=="), sym("cmd"), 1]],
                                        sym("cmd"),
                                        -1
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("dcmd"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), sym("dcmd"), sym("arg")]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                                vec![sym("ret"), sym("rc")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cmd"), 2],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 2, vec![sym("and"), sym("arg"), 1]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("cmd"), 3], vec![sym("=="), sym("cmd"), 4]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("fl"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("fl"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("cmd"), 3],
                                vec![
                                    sym("ret"),
                                    vec![
                                        sym("or"),
                                        vec![sym("and"), sym("fl"), 3],
                                        vec![
                                            sym("or"),
                                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0], 2048, 0],
                                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("fl"), 8], 0], 1024, 0]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("nfl"),
                                        sym("i64"),
                                        vec![
                                            sym("or"),
                                            vec![sym("and"), sym("fl"), -13],
                                            vec![
                                                sym("or"),
                                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("arg"), 2048], 0], 4, 0],
                                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("arg"), 1024], 0], 8, 0]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 4, sym("nfl")]]
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ],
                    vec![sym("ret"), -22]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("fcntl"), sym("fd"), sym("cmd"), sym("arg")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_accept4",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("addr"), sym("i64")],
                vec![sym("addrlen"), sym("i64")],
                vec![sym("flags"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_accept", sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_ppoll",
            vec![
                vec![sym("fds"), sym("i64")],
                vec![sym("nfds"), sym("i64")],
                vec![sym("ts_i"), sym("i64")],
                vec![sym("sm"), sym("i64")],
                vec![sym("ssz"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("ts_i"), 0],
                vec![sym("tailcall"), "rt_pal_poll", sym("fds"), sym("nfds"), -1],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]],
                        vec![
                            sym("ms"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("*"), vec![sym("load"), sym("i64"), sym("tp"), 0], 1000],
                                vec![sym("sdiv"), vec![sym("load"), sym("i64"), sym("tp"), 8], 1000000]
                            ]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_pal_poll", sym("fds"), sym("nfds"), sym("ms")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_pipe2",
            vec![vec![sym("fds"), sym("i64")], vec![sym("flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pipe", 0, sym("fds")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rfd"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("fds")], 0]]
                                ],
                                vec![
                                    sym("wfd"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("fds")], 4]]
                                ],
                                vec![sym("err"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("flags"), 524288], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("err"), vec![sym("call"), "rt_pal_fcntl_cloexec", sym("rfd")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("err"), 0],
                                        vec![sym("set!"), sym("err"), vec![sym("call"), "rt_pal_fcntl_cloexec", sym("wfd")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("err"), 0],
                                    vec![sym("!="), vec![sym("and"), sym("flags"), 2048], 0]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("err"), vec![sym("call"), "rt_pal_fcntl_nonblock", sym("rfd"), 1]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("err"), 0],
                                        vec![sym("set!"), sym("err"), vec![sym("call"), "rt_pal_fcntl_nonblock", sym("wfd"), 1]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("err"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_pal_close", sym("rfd")],
                                    vec![sym("call-void"), "rt_pal_close", sym("wfd")],
                                    vec![sym("ret"), sym("err")]
                                ]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("pipe2"), sym("fds"), sym("flags")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_mkdirat",
            vec![vec![sym("dirfd"), sym("i64")], vec![sym("path"), sym("i64")], vec![sym("mode"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_mkdir", sym("path"), sym("mode")]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_unlinkat",
            vec![vec![sym("dirfd"), sym("i64")], vec![sym("path"), sym("i64")], vec![sym("flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("dfd"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]],
                            vec![
                                sym("dfl"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("flags"), 512], 0], 128, 0]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "unlinkat", 0, sym("dfd"), sym("path"), sym("dfl")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("unlinkat"), sym("dirfd"), sym("path"), sym("flags")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_renameat",
            vec![
                vec![sym("d1"), sym("i64")],
                vec![sym("src"), sym("i64")],
                vec![sym("d2"), sym("i64")],
                vec![sym("dst"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_rename", sym("src"), sym("dst")]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_readlinkat",
            vec![
                vec![sym("dirfd"), sym("i64")],
                vec![sym("path"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("buflen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_readlink", sym("path"), sym("buf"), sym("buflen")]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_fchmod",
            vec![vec![sym("fd"), sym("i64")], vec![sym("mode"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fchmod", 0, sym("fd"), sym("mode")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("fchmod"), sym("fd"), sym("mode")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_fchmodat",
            vec![
                vec![sym("dirfd"), sym("i64")],
                vec![sym("path"), sym("i64")],
                vec![sym("mode"), sym("i64")],
                vec![sym("flags"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_chmod", sym("path"), sym("mode")]
        ]
    ]
}

/// Bridge wait, signal delivery, and descriptor calls; supply ENOSYS stubs.
// local
fn xa_air_rt_pal_compat_process() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_sys_wait4",
            vec![
                vec![sym("pid"), sym("i64")],
                vec![sym("st_ptr"), sym("i64")],
                vec![sym("opts"), sym("i64")],
                vec![sym("ru"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "waitpid", 0, sym("pid"), sym("st_ptr"), sym("opts")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">"), sym("rc"), 0], vec![sym("!="), sym("st_ptr"), 0]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("ws"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("st_ptr")], 0]
                                        ]
                                    ],
                                    vec![sym("lo"), sym("i64"), vec![sym("and"), sym("ws"), 127]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("lo"), 127],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("ls"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_pal_unmap_sig", vec![sym("and"), vec![sym("shr"), sym("ws"), 8], 255]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("ls"), 0],
                                            vec![
                                                sym("store"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), sym("st_ptr")],
                                                0,
                                                vec![
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    vec![sym("or"), vec![sym("and"), sym("ws"), -65281], vec![sym("shl"), sym("ls"), 8]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("lo"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("ls"), sym("i64"), vec![sym("call"), "rt_pal_unmap_sig", sym("lo")]]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("ls"), 0],
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), sym("st_ptr")],
                                                    0,
                                                    vec![sym("trunc"), sym("i32"), vec![sym("or"), vec![sym("and"), sym("ws"), -128], sym("ls")]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("wait4"), sym("pid"), sym("st_ptr"), sym("opts"), sym("ru")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_waitid_exited_nowait",
            vec![vec![sym("pid"), sym("i64")], vec![sym("si"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "waitid", 0, 1, sym("pid"), sym("si"), 36]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_waitid_exited_nowait_nohang",
            vec![vec![sym("pid"), sym("i64")], vec![sym("si"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "waitid", 0, 1, sym("pid"), sym("si"), 37]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -38]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_kill",
            vec![vec![sym("pid"), sym("i64")], vec![sym("sig"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dsig"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("sig"), 0], 0, vec![sym("call"), "rt_pal_map_sig", sym("sig")]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("dsig"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "kill", 0, sym("pid"), sym("dsig")]]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("kill"), sym("pid"), sym("sig")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_dup3",
            vec![vec![sym("oldfd"), sym("i64")], vec![sym("newfd"), sym("i64")], vec![sym("flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "dup2", 0, sym("oldfd"), sym("newfd")]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("dup3"), sym("oldfd"), sym("newfd"), sym("flags")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_ioctl",
            vec![vec![sym("fd"), sym("i64")], vec![sym("req"), sym("i64")], vec![sym("arg"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "ioctl", 2, sym("fd"), sym("req"), sym("arg")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![sym("ret"), vec![sym("sys"), sym("ioctl"), sym("fd"), sym("req"), sym("arg")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_enosys0",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_enosys1",
            vec![vec![sym("a0"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_enosys2",
            vec![vec![sym("a0"), sym("i64")], vec![sym("a1"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_enosys3",
            vec![vec![sym("a0"), sym("i64")], vec![sym("a1"), sym("i64")], vec![sym("a2"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_enosys4",
            vec![
                vec![sym("a0"), sym("i64")],
                vec![sym("a1"), sym("i64")],
                vec![sym("a2"), sym("i64")],
                vec![sym("a3"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_enosys5",
            vec![
                vec![sym("a0"), sym("i64")],
                vec![sym("a1"), sym("i64")],
                vec![sym("a2"), sym("i64")],
                vec![sym("a3"), sym("i64")],
                vec![sym("a4"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_enosys6",
            vec![
                vec![sym("a0"), sym("i64")],
                vec![sym("a1"), sym("i64")],
                vec![sym("a2"), sym("i64")],
                vec![sym("a3"), sym("i64")],
                vec![sym("a4"), sym("i64")],
                vec![sym("a5"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ]
    ]
}

/// Translate resource IDs, signals, masks, and sigaction layouts.
// local
fn xa_air_rt_pal_compat_signal_layout() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_map_rlimit_res",
            vec![vec![sym("res"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("res"), 0], vec![sym("ret"), 0]],
            vec![sym("if"), vec![sym("=="), sym("res"), 1], vec![sym("ret"), 1]],
            vec![sym("if"), vec![sym("=="), sym("res"), 2], vec![sym("ret"), 2]],
            vec![sym("if"), vec![sym("=="), sym("res"), 3], vec![sym("ret"), 3]],
            vec![sym("if"), vec![sym("=="), sym("res"), 4], vec![sym("ret"), 4]],
            vec![sym("if"), vec![sym("=="), sym("res"), 5], vec![sym("ret"), 5]],
            vec![sym("if"), vec![sym("=="), sym("res"), 6], vec![sym("ret"), 7]],
            vec![sym("if"), vec![sym("=="), sym("res"), 7], vec![sym("ret"), 8]],
            vec![sym("if"), vec![sym("=="), sym("res"), 8], vec![sym("ret"), 6]],
            vec![sym("if"), vec![sym("=="), sym("res"), 9], vec![sym("ret"), 5]],
            vec![sym("ret"), -1]
        ],
        vec![
            sym("routine"),
            "rt_pal_map_sig",
            vec![vec![sym("sig"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("sig"), 1], vec![sym(">"), sym("sig"), 31]],
                vec![sym("ret"), -1]
            ],
            vec![sym("if"), vec![sym("=="), sym("sig"), 7], vec![sym("ret"), 10]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 10], vec![sym("ret"), 30]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 12], vec![sym("ret"), 31]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 16], vec![sym("ret"), -1]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 17], vec![sym("ret"), 20]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 18], vec![sym("ret"), 19]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 19], vec![sym("ret"), 17]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 20], vec![sym("ret"), 18]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 23], vec![sym("ret"), 16]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 29], vec![sym("ret"), 23]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 30], vec![sym("ret"), -1]],
            vec![sym("if"), vec![sym("=="), sym("sig"), 31], vec![sym("ret"), 12]],
            vec![sym("ret"), sym("sig")]
        ],
        vec![
            sym("routine"),
            "rt_pal_unmap_sig",
            vec![vec![sym("dsig"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("dsig"), 1], vec![sym(">"), sym("dsig"), 31]],
                vec![sym("ret"), -1]
            ],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 7], vec![sym("ret"), -1]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 10], vec![sym("ret"), 7]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 12], vec![sym("ret"), 31]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 16], vec![sym("ret"), 23]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 17], vec![sym("ret"), 19]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 18], vec![sym("ret"), 20]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 19], vec![sym("ret"), 18]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 20], vec![sym("ret"), 17]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 23], vec![sym("ret"), 29]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 29], vec![sym("ret"), -1]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 30], vec![sym("ret"), 10]],
            vec![sym("if"), vec![sym("=="), sym("dsig"), 31], vec![sym("ret"), 12]],
            vec![sym("ret"), sym("dsig")]
        ],
        vec![
            sym("routine"),
            "rt_pal_xlate_sigmask",
            vec![vec![sym("m"), sym("i64")], vec![sym("dir"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("out"), sym("i64"), 0], vec![sym("n"), sym("i64"), 1]],
                vec![
                    sym("while"),
                    vec![sym("<="), sym("n"), 31],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("m"), vec![sym("shl"), 1, vec![sym("-"), sym("n"), 1]]], 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("t2"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("dir"), 0],
                                        vec![sym("call"), "rt_pal_map_sig", sym("n")],
                                        vec![sym("call"), "rt_pal_unmap_sig", sym("n")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("t2"), 0],
                                vec![
                                    sym("set!"),
                                    sym("out"),
                                    vec![sym("or"), sym("out"), vec![sym("shl"), 1, vec![sym("-"), sym("t2"), 1]]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_sigaction",
            vec![
                vec![sym("sig"), sym("i64")],
                vec![sym("act"), sym("i64")],
                vec![sym("oldact"), sym("i64")],
                vec![sym("sigsetsize"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("dsig"), sym("i64"), vec![sym("call"), "rt_pal_map_sig", sym("sig")]]],
                        vec![sym("if"), vec![sym("<"), sym("dsig"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dact_i"), sym("i64"), 0],
                                vec![sym("dold_i"), sym("i64"), 0],
                                vec![sym("dact_buf"), sym("ptr"), vec![sym("alloca"), 16]],
                                vec![sym("dold_buf"), sym("ptr"), vec![sym("alloca"), 16]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("act"), 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), sym("ap"), 0]],
                                        vec![sym("lf"), sym("i64"), vec![sym("load"), sym("i64"), sym("ap"), 8]],
                                        vec![sym("lm"), sym("i64"), vec![sym("load"), sym("i64"), sym("ap"), 24]],
                                        vec![sym("df"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("lf"), 1], 0],
                                        vec![sym("set!"), sym("df"), vec![sym("or"), sym("df"), 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("lf"), 2], 0],
                                        vec![sym("set!"), sym("df"), vec![sym("or"), sym("df"), 32]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("lf"), 4], 0],
                                        vec![sym("set!"), sym("df"), vec![sym("or"), sym("df"), 64]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("lf"), 134217728], 0],
                                        vec![sym("set!"), sym("df"), vec![sym("or"), sym("df"), 1]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("lf"), 268435456], 0],
                                        vec![sym("set!"), sym("df"), vec![sym("or"), sym("df"), 2]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("lf"), 2147483648], 0],
                                        vec![sym("set!"), sym("df"), vec![sym("or"), sym("df"), 4]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("lf"), 1073741824], 0],
                                        vec![sym("set!"), sym("df"), vec![sym("or"), sym("df"), 16]]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("dact_buf"), 0, sym("h")],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        sym("dact_buf"),
                                        8,
                                        vec![sym("trunc"), sym("i32"), vec![sym("call"), "rt_pal_xlate_sigmask", sym("lm"), 0]]
                                    ],
                                    vec![sym("store"), sym("i32"), sym("dact_buf"), 12, vec![sym("trunc"), sym("i32"), sym("df")]],
                                    vec![sym("set!"), sym("dact_i"), vec![sym("ptr->i64"), sym("dact_buf")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("oldact"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("memset"), sym("dold_buf"), vec![sym("trunc"), sym("i8"), 0], 16],
                                    vec![sym("set!"), sym("dold_i"), vec![sym("ptr->i64"), sym("dold_buf")]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![sym("call-ext-raw"), "sigaction", 0, sym("dsig"), sym("dact_i"), sym("dold_i")]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("oldact"), 0],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("oldact")]],
                                            vec![
                                                sym("df"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("dold_buf"), 12]]
                                            ],
                                            vec![sym("lf"), sym("i64"), 0]
                                        ],
                                        vec![sym("memset"), sym("op"), vec![sym("trunc"), sym("i8"), 0], 32],
                                        vec![sym("store"), sym("i64"), sym("op"), 0, vec![sym("load"), sym("i64"), sym("dold_buf"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("df"), 8], 0],
                                            vec![sym("set!"), sym("lf"), vec![sym("or"), sym("lf"), 1]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("df"), 32], 0],
                                            vec![sym("set!"), sym("lf"), vec![sym("or"), sym("lf"), 2]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("df"), 64], 0],
                                            vec![sym("set!"), sym("lf"), vec![sym("or"), sym("lf"), 4]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("df"), 1], 0],
                                            vec![sym("set!"), sym("lf"), vec![sym("or"), sym("lf"), 134217728]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("df"), 2], 0],
                                            vec![sym("set!"), sym("lf"), vec![sym("or"), sym("lf"), 268435456]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("df"), 4], 0],
                                            vec![sym("set!"), sym("lf"), vec![sym("or"), sym("lf"), 2147483648]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("df"), 16], 0],
                                            vec![sym("set!"), sym("lf"), vec![sym("or"), sym("lf"), 1073741824]]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("op"), 8, sym("lf")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("op"),
                                            24,
                                            vec![
                                                sym("call"),
                                                "rt_pal_xlate_sigmask",
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("dold_buf"), 8]],
                                                1
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![sym("sys"), sym("rt_sigaction"), sym("sig"), sym("act"), sym("oldact"), sym("sigsetsize")]
                    ]
                ]
            ]
        ]
    ]
}

/// Bridge resource limit queries and Linux stat layouts to native APIs.
// local
fn xa_air_rt_pal_compat_limits_and_stat() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_sys_getrlimit",
            vec![vec![sym("res"), sym("i64")], vec![sym("rlim"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("dres"), sym("i64"), vec![sym("call"), "rt_pal_map_rlimit_res", sym("res")]]],
                        vec![sym("if"), vec![sym("<"), sym("dres"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "getrlimit", 0, sym("dres"), sym("rlim")]]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("rp"), sym("ptr"), vec![sym("i64->ptr"), sym("rlim")]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("rp"), 0]],
                                    vec![sym("mx"), sym("i64"), vec![sym("load"), sym("i64"), sym("rp"), 8]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("cur"), 9223372036854775807],
                                    vec![sym("store"), sym("i64"), sym("rp"), 0, -1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("mx"), 9223372036854775807],
                                    vec![sym("store"), sym("i64"), sym("rp"), 8, -1]
                                ]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![sym("sys"), sym("getrlimit"), sym("res"), sym("rlim")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_prlimit64",
            vec![
                vec![sym("pid"), sym("i64")],
                vec![sym("res"), sym("i64")],
                vec![sym("newlim"), sym("i64")],
                vec![sym("oldlim"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![sym("if"), vec![sym("!="), sym("pid"), 0], vec![sym("ret"), -38]],
                    vec![
                        sym("let"),
                        vec![vec![sym("dres"), sym("i64"), vec![sym("call"), "rt_pal_map_rlimit_res", sym("res")]]],
                        vec![sym("if"), vec![sym("<"), sym("dres"), 0], vec![sym("ret"), -22]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("oldlim"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("rc1"), sym("i64"), vec![sym("call"), "rt_pal_sys_getrlimit", sym("res"), sym("oldlim")]]],
                                vec![sym("if"), vec![sym("<"), sym("rc1"), 0], vec![sym("ret"), sym("rc1")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("newlim"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("np"), sym("ptr"), vec![sym("i64->ptr"), sym("newlim")]],
                                    vec![sym("dnew"), sym("ptr"), vec![sym("alloca"), 16]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("np"), 0]],
                                    vec![sym("mx"), sym("i64"), vec![sym("load"), sym("i64"), sym("np"), 8]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("dnew"),
                                    0,
                                    vec![sym("if"), vec![sym("=="), sym("cur"), -1], 9223372036854775807, sym("cur")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("dnew"),
                                    8,
                                    vec![sym("if"), vec![sym("=="), sym("mx"), -1], 9223372036854775807, sym("mx")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rc2"),
                                            sym("i64"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    vec![sym("call-ext-raw"), "setrlimit", 0, sym("dres"), vec![sym("ptr->i64"), sym("dnew")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("<"), sym("rc2"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![sym("sys"), sym("prlimit64"), sym("pid"), sym("res"), sym("newlim"), sym("oldlim")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_fstatat",
            vec![
                vec![sym("dirfd"), sym("i64")],
                vec![sym("path"), sym("i64")],
                vec![sym("out_buf"), sym("i64")],
                vec![sym("flags"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ddirfd"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]
                            ],
                            vec![
                                sym("dflags"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("flags"), 256], 0], 32, 0]
                            ],
                            vec![sym("sb"), sym("ptr"), vec![sym("alloca"), 160]],
                            vec![sym("sb_i"), sym("i64"), vec![sym("ptr->i64"), sym("sb")]],
                            vec![
                                sym("use_fstat"),
                                sym("b1"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("and"), sym("flags"), 4096], 0],
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("path"), 0],
                                        vec![
                                            sym("=="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("path")], 0]],
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    sym("use_fstat"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fstat", 0, sym("ddirfd"), sym("sb_i")]]
                                    ],
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "fstatat", 0, sym("ddirfd"), sym("path"), sym("sb_i"), sym("dflags")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let"),
                            vec![vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_buf")]]],
                            vec![sym("memset"), sym("out"), vec![sym("trunc"), sym("i8"), 0], 128],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                0,
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("sb"), 0]]
                            ],
                            vec![sym("store"), sym("i64"), sym("out"), 8, vec![sym("load"), sym("i64"), sym("sb"), 8]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                16,
                                vec![sym("zext"), sym("i32"), vec![sym("load"), sym("i16"), sym("sb"), 4]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                20,
                                vec![sym("zext"), sym("i32"), vec![sym("load"), sym("i16"), sym("sb"), 6]]
                            ],
                            vec![sym("store"), sym("i32"), sym("out"), 24, vec![sym("load"), sym("i32"), sym("sb"), 16]],
                            vec![sym("store"), sym("i32"), sym("out"), 28, vec![sym("load"), sym("i32"), sym("sb"), 20]],
                            vec![sym("store"), sym("i64"), sym("out"), 48, vec![sym("load"), sym("i64"), sym("sb"), 96]],
                            vec![sym("store"), sym("i64"), sym("out"), 72, vec![sym("load"), sym("i64"), sym("sb"), 32]],
                            vec![sym("store"), sym("i64"), sym("out"), 80, vec![sym("load"), sym("i64"), sym("sb"), 40]],
                            vec![sym("store"), sym("i64"), sym("out"), 88, vec![sym("load"), sym("i64"), sym("sb"), 48]],
                            vec![sym("store"), sym("i64"), sym("out"), 96, vec![sym("load"), sym("i64"), sym("sb"), 56]],
                            vec![sym("store"), sym("i64"), sym("out"), 104, vec![sym("load"), sym("i64"), sym("sb"), 64]],
                            vec![sym("store"), sym("i64"), sym("out"), 112, vec![sym("load"), sym("i64"), sym("sb"), 72]],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![sym("sys"), sym("newfstatat"), sym("dirfd"), sym("path"), sym("out_buf"), sym("flags")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_statx",
            vec![
                vec![sym("dirfd"), sym("i64")],
                vec![sym("path"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("mask"), sym("i64")],
                vec![sym("out_buf"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ddirfd"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]
                            ],
                            vec![
                                sym("dflags"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("flags"), 256], 0], 32, 0]
                            ],
                            vec![sym("sb"), sym("ptr"), vec![sym("alloca"), 160]],
                            vec![sym("sb_i"), sym("i64"), vec![sym("ptr->i64"), sym("sb")]],
                            vec![
                                sym("use_fstat"),
                                sym("b1"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("and"), sym("flags"), 4096], 0],
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("path"), 0],
                                        vec![
                                            sym("=="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("path")], 0]],
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    sym("use_fstat"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "fstat", 0, sym("ddirfd"), sym("sb_i")]]
                                    ],
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "fstatat", 0, sym("ddirfd"), sym("path"), sym("sb_i"), sym("dflags")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_buf")]],
                                vec![
                                    sym("sdev"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("sb"), 0]]
                                ]
                            ],
                            vec![sym("memset"), sym("out"), vec![sym("trunc"), sym("i8"), 0], 256],
                            vec![sym("store"), sym("i32"), sym("out"), 0, vec![sym("trunc"), sym("i32"), 2047]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                16,
                                vec![sym("zext"), sym("i32"), vec![sym("load"), sym("i16"), sym("sb"), 6]]
                            ],
                            vec![sym("store"), sym("i32"), sym("out"), 20, vec![sym("load"), sym("i32"), sym("sb"), 16]],
                            vec![sym("store"), sym("i32"), sym("out"), 24, vec![sym("load"), sym("i32"), sym("sb"), 20]],
                            vec![sym("store"), sym("i16"), sym("out"), 28, vec![sym("load"), sym("i16"), sym("sb"), 4]],
                            vec![sym("store"), sym("i64"), sym("out"), 32, vec![sym("load"), sym("i64"), sym("sb"), 8]],
                            vec![sym("store"), sym("i64"), sym("out"), 40, vec![sym("load"), sym("i64"), sym("sb"), 96]],
                            vec![sym("store"), sym("i64"), sym("out"), 64, vec![sym("load"), sym("i64"), sym("sb"), 32]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                72,
                                vec![sym("trunc"), sym("i32"), vec![sym("load"), sym("i64"), sym("sb"), 40]]
                            ],
                            vec![sym("store"), sym("i64"), sym("out"), 80, vec![sym("load"), sym("i64"), sym("sb"), 80]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                88,
                                vec![sym("trunc"), sym("i32"), vec![sym("load"), sym("i64"), sym("sb"), 88]]
                            ],
                            vec![sym("store"), sym("i64"), sym("out"), 96, vec![sym("load"), sym("i64"), sym("sb"), 64]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                104,
                                vec![sym("trunc"), sym("i32"), vec![sym("load"), sym("i64"), sym("sb"), 72]]
                            ],
                            vec![sym("store"), sym("i64"), sym("out"), 112, vec![sym("load"), sym("i64"), sym("sb"), 48]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                120,
                                vec![sym("trunc"), sym("i32"), vec![sym("load"), sym("i64"), sym("sb"), 56]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                136,
                                vec![sym("trunc"), sym("i32"), vec![sym("and"), vec![sym("shr"), sym("sdev"), 24], 255]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                140,
                                vec![sym("trunc"), sym("i32"), vec![sym("and"), sym("sdev"), 16777215]]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![sym("sys"), sym("statx"), sym("dirfd"), sym("path"), sym("flags"), sym("mask"), sym("out_buf")]
                    ]
                ]
            ]
        ]
    ]
}

/// Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS.
pub fn xa_air_rt_pal_compat_routines() -> Val {
    let __th_1 = xa_air_rt_pal_compat_limits_and_stat();
    let __th_2 = xa_append_fast(xa_air_rt_pal_compat_signal_layout(), __th_1);
    let __th_3 = xa_append_fast(xa_air_rt_pal_compat_process(), __th_2);
    let __th_4 = xa_append_fast(xa_air_rt_pal_compat_fd_and_paths(), __th_3);
    xa_append_fast(xa_air_rt_pal_compat_memory_and_time(), __th_4)
}

/// Return the Apple AArch64 machine-level pthread start routine rt_pal_pthread_trampoline (C ABI, x0 = start
/// packet) as AArch64 ASM IR: saves x19..x30, unpacks the packet through rt_pal_pthread_trampoline_prep, sets
/// x28 = tc, x27 = [tc+16] (hp), x26 = [tc+24] (hl), x19..x22 = nil and a hard-terminated counted frame
/// ([x29] = 0, [x29-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
/// (store-release, last: a reaper or shutdown that sees it may free the TC and delete rt_lib_tc_key) and returns NULL.
/// Appended to Apple and Android objects only (never writes TPIDR_EL0, so Bionic's thread pointer stays intact).
pub fn xa_air_rt_pal_a64_pthread_tramp_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_pal_pthread_trampoline"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("stp-pre"), 19, 20, 31, -2],
        vec![sym("stp-pre"), 21, 22, 31, -2],
        vec![sym("stp-pre"), 23, 24, 31, -2],
        vec![sym("stp-pre"), 25, 26, 31, -2],
        vec![sym("stp-pre"), 27, 28, 31, -2],
        vec![sym("sub-i"), 31, 31, 48],
        vec![sym("add-i"), 1, 31, 0],
        vec![sym("bl"), "rt_pal_pthread_trampoline_prep"],
        vec![sym("ldr-x"), 9, 31, 0],
        vec![sym("ldr-x"), 0, 31, 8],
        vec![sym("ldr-x"), 28, 31, 16],
        vec![sym("str-x"), 28, 28, 0],
        vec![sym("ldr-x"), 27, 28, 16],
        vec![sym("ldr-x"), 26, 28, 24],
        vec![sym("movz"), 19, 7, 0],
        vec![sym("movz"), 20, 7, 0],
        vec![sym("movz"), 21, 7, 0],
        vec![sym("movz"), 22, 7, 0],
        vec![sym("add-i"), 29, 31, 40],
        vec![sym("str-x"), 31, 29, 0],
        vec![sym("stur-x"), 31, 29, -8],
        vec![sym("blr"), 9],
        vec![sym("ldr-x"), 0, 31, 24],
        vec![sym("bl"), "rt_pal_pthread_trampoline_fini"],
        vec![sym("ldr-x"), 16, 31, 16],
        vec![sym("add-i"), 16, 16, 192],
        vec![sym("movz"), 17, 1, 0],
        vec![sym("stlr-x"), 17, 16],
        vec![sym("add-i"), 31, 31, 48],
        vec![sym("ldp-post"), 27, 28, 31, 2],
        vec![sym("ldp-post"), 25, 26, 31, 2],
        vec![sym("ldp-post"), 23, 24, 31, 2],
        vec![sym("ldp-post"), 21, 22, 31, 2],
        vec![sym("ldp-post"), 19, 20, 31, 2],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("ret")]
    ]
}

/// Return the x86-64 Android (tc-r15) machine-level pthread start routine rt_pal_pthread_trampoline (SysV C ABI, rdi =
/// start packet) as x86-64 IR: saves rbx/rbp/r12..r15, unpacks the packet through rt_pal_pthread_trampoline_prep,
/// sets r15 = tc ([tc] = tc), r12 = [tc+16] (hp), r13 = [tc+24] (hl), rbx/r14 = nil and a terminated counted frame
/// ([rbp] = 0, [rbp-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
/// (a plain x86-64 store is a release store; last, since a reaper or shutdown that sees it may free the TC and delete
/// rt_lib_tc_key), restores the callee-saved registers and returns NULL. Never touches %gs, FSGSBASE or arch_prctl (Bionic owns the thread's TLS).
pub fn xa_air_rt_pal_x64_pthread_tramp_ir() -> Val {
    vec![
        vec![0, "rt_pal_pthread_trampoline"],
        vec![18, 3],
        vec![18, 5],
        vec![18, 12],
        vec![18, 13],
        vec![18, 14],
        vec![18, 15],
        vec![12, 4, 40],
        vec![1, 6, 4],
        vec![9, "rt_pal_pthread_trampoline_prep"],
        vec![2, 15, 4, 16],
        vec![3, 15, 0, 15],
        vec![2, 12, 15, 16],
        vec![2, 13, 15, 24],
        vec![4, 3, 7],
        vec![4, 14, 7],
        vec![2, 0, 4, 0],
        vec![2, 7, 4, 8],
        vec![20, 0],
        vec![1, 5, 4],
        vec![20, 0],
        vec![59, 0],
        vec![11, 4, 16],
        vec![2, 7, 4, 24],
        vec![9, "rt_pal_pthread_trampoline_fini"],
        vec![2, 10, 4, 16],
        vec![4, 11, 1],
        vec![3, 10, 192, 11],
        vec![11, 4, 40],
        vec![19, 15],
        vec![19, 14],
        vec![19, 13],
        vec![19, 12],
        vec![19, 5],
        vec![19, 3],
        vec![163, 0, 0],
        vec![21]
    ]
}

/// Drop the fail-closed AIR rt_pal_pthread_trampoline from a lowered runtime function list, for object writers
/// that append the machine-level trampoline (xa-air-rt-pal-a64-pthread-tramp-ir, xa-air-rt-pal-x64-pthread-tramp-ir)
/// under the same label.
pub fn xa_air_rt_pal_drop_fallback_tramp(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else if (xa_air_fn_name(head(fns)) == "rt_pal_pthread_trampoline") {
        xa_air_rt_pal_drop_fallback_tramp(tail(fns), acc)
    } else {
        xa_air_rt_pal_drop_fallback_tramp(tail(fns), cons(head(fns), acc))
    }
}

/// Return the complete list of Alien-S v2 PAL, FFI, and --lib lifecycle runtime routines.
pub fn xa_air_rt_pal_routines() -> Val {
    xa_air_rt_pal_concat(vec![
        xa_air_rt_pal_core_routines(),
        xa_air_rt_pal_fs_routines(),
        xa_air_rt_pal_sync_net_routines(),
        xa_air_rt_pal_compat_routines(),
        xa_air_rt_pal_ffi_routines(),
        xa_air_rt_pal_ffi_scan_routines(),
        xa_air_rt_pal_lib_routines()
    ])
}

