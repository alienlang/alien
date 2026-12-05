// [Alien pure view (rust) | 19 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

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

/// Return PAL flag translation, 4-class error normalization, and memory management routines.
pub fn xa_air_rt_pal_core_routines() -> Val {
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
        ],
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
        ],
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

/// Return PAL file, filesystem, time, RNG, and process routines.
pub fn xa_air_rt_pal_fs_routines() -> Val {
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
        ],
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
        ],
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
        ],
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
        ],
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

/// Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
pub fn xa_air_rt_pal_sync_net_routines() -> Val {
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
        ],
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
        ],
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
        ],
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
        ],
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
        ],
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
        ],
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
        ],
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
        ],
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

/// Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS.
pub fn xa_air_rt_pal_compat_routines() -> Val {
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
        ],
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
        ],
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
        ],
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

/// Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2). Every builtin that
/// reads, writes, copies, allocates or frees foreign memory (and the raw-pointer sys-fd-*-ptr ones) starts with the
/// Tier-1 gate (sandbox == 2 tail-calls rt_ffi_sb_cap_val): a host closure handed to a sandbox reaches these entries
/// past every static check. So do the c-str marshalers (rt_ffi_val_to_cstr_buf, rt_ffi_cstr_to_val), behind the gate
/// air-lower emits ahead of every extern-c call and ffi-callback address. ffi-ptr-add, ffi-null-ptr, ffi-ptr-null?
/// and the scalar marshalers only compute, compare or convert integers and floats.
pub fn xa_air_rt_pal_ffi_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_ffi_sb_cap_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_sb_cap_err"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_ffi_sb_cap_i64",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_sb_cap_err"],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_ffi_trap_msg",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_fatal_str", sym("msg")]
        ],
        vec![
            sym("routine"),
            "rt_ffi_i64_to_val",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_i64_to_val", sym("x")]
        ],
        vec![
            sym("routine"),
            "rt_ffi_u64_to_val",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_u64_to_val", sym("x")]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_i64",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_val_to_raw_i64", sym("v")]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_u64",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("w"), 3]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("n"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_int_ovf"]],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![sym("ret"), sym("n")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tg"), 6],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 6]],
                        vec![sym("sign"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
                        vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("sign"), 0], vec![sym("u>"), sym("nl"), 2]],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_int_ovf"]],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("u"), sym("i64"), 0]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("nl"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 24]]]],
                                vec![
                                    sym("set!"),
                                    sym("u"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lp"), 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("nl"), 2],
                                    vec![
                                        sym("set!"),
                                        sym("u"),
                                        vec![
                                            sym("or"),
                                            sym("u"),
                                            vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lp"), 4]], 32]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("u")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_i32",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("x"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("x"), -2147483648], vec![sym(">"), sym("x"), 2147483647]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_int_ovf"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("ret"), sym("x")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_u32",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("x"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("x"), 4294967295],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_int_ovf"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("ret"), sym("x")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_f64",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_f64_unbox", sym("v")]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_f32",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("f32")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("d"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("v")]]],
                vec![sym("ret"), vec![sym("f64->f32"), sym("d")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_bool",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("val->i64"), sym("v")], 7],
                vec![sym("ret"), 0],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_box_f64",
            vec![vec![sym("x"), sym("f64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_f64_box", sym("x")]
        ],
        vec![
            sym("routine"),
            "rt_ffi_bool_to_val",
            vec![vec![sym("b"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("b"), 0],
                vec![sym("ret"), vec![None]],
                vec![
                    sym("ret"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_t"]], 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_cstr_to_val",
            vec![vec![sym("p"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("p"), 0],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), 0], vec![sym("found"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("n"), 16777216],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("n")]], 0]
                            ],
                            0
                        ],
                        vec![sym("progn"), vec![sym("set!"), sym("found"), 1], vec![sym("break")]]
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("found"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_cstr_term"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("n")]],
                        vec![sym("dst"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dst")], vec![sym("i64->ptr"), sym("p")], sym("n")]
                    ],
                    vec![sym("ret"), sym("s")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_val_to_cstr_buf",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_i64"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 2]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
                        vec![sym("src"), sym("i64"), vec![sym("+"), sym("obj"), 16]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("slen"), 268435456],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u<="), vec![sym("+"), sym("i"), 8], sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("x"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("src"), sym("i")]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("and"),
                                        vec![sym("and"), vec![sym("-"), sym("x"), 72340172838076673], vec![sym("xor"), sym("x"), -1]],
                                        -9187201950435737472
                                    ],
                                    0
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_cstr_nul"]],
                                    vec![sym("ret"), 0]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("src"), sym("i")]], 0]
                                ],
                                0
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_cstr_nul"]],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("slen"), 1024],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                vec![
                                    sym("top"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70080]], 0]
                                ],
                                vec![sym("need"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("slen"), 32], -16]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym(">="), sym("top"), 0],
                                    vec![sym("u<="), vec![sym("+"), sym("top"), sym("need")], 2048]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("node"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("tc"), 70144], sym("top")]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("node")],
                                        0,
                                        vec![sym("tc-load"), sym("ffi-cleanup-top")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("node")], 8, 0],
                                    vec![sym("tc-store"), sym("ffi-cleanup-top"), sym("node")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70080]],
                                        0,
                                        vec![sym("+"), sym("top"), sym("need")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("slen"), 0],
                                        vec![
                                            sym("memcpy"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 16]],
                                            vec![sym("i64->ptr"), sym("src")],
                                            sym("slen")
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("node"), 16], sym("slen")]],
                                        0,
                                        vec![sym("trunc"), sym("i8"), 0]
                                    ],
                                    vec![sym("ret"), vec![sym("+"), sym("node"), 16]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("tot"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("+"), vec![sym("+"), sym("slen"), 17], 4095], -4096]
                            ],
                            vec![sym("m"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon", sym("tot")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("prev"), sym("i64"), vec![sym("tc-load"), sym("ffi-cleanup-top")]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 0, sym("prev")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 8, sym("tot")],
                            vec![sym("tc-store"), sym("ffi-cleanup-top"), sym("m")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("slen"), 0],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 16]],
                                vec![sym("i64->ptr"), sym("src")],
                                sym("slen")
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 16], sym("slen")]],
                            0,
                            vec![sym("trunc"), sym("i8"), 0]
                        ],
                        vec![sym("ret"), vec![sym("+"), sym("m"), 16]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_cleanup_free_node",
            vec![vec![sym("node"), sym("i64")], vec![sym("sz"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("sz"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70080]],
                        0,
                        vec![sym("-"), sym("node"), vec![sym("+"), sym("tc"), 70144]]
                    ],
                    vec![sym("ret")]
                ]
            ],
            vec![sym("call-void"), "rt_pal_munmap_raw", sym("node"), sym("sz")]
        ],
        vec![
            sym("routine"),
            "rt_ffi_cleanup_pop_one",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), vec![sym("tc-load"), sym("ffi-cleanup-top")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("prev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        vec![sym("tc-store"), sym("ffi-cleanup-top"), sym("prev")],
                        vec![sym("call-void"), "rt_ffi_cleanup_free_node", sym("cur"), sym("sz")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_cleanup_unwind",
            vec![vec![sym("target_top"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), vec![sym("tc-load"), sym("ffi-cleanup-top")]]],
                vec![
                    sym("while"),
                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("!="), sym("cur"), sym("target_top")]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("prev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        vec![sym("tc-store"), sym("ffi-cleanup-top"), sym("prev")],
                        vec![sym("call-void"), "rt_ffi_cleanup_free_node", sym("cur"), sym("sz")],
                        vec![sym("set!"), sym("cur"), sym("prev")]
                    ]
                ],
                vec![sym("tc-store"), sym("ffi-cleanup-top"), sym("target_top")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_err_active_add",
            vec![vec![sym("delta"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_err_active"]],
                        0,
                        sym("delta")
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_set_last_err",
            vec![vec![sym("msg_ptr"), sym("i64")], vec![sym("msg_len"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("dst"), sym("i64"), vec![sym("+"), sym("tc"), 65536]],
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("msg_len"), 0],
                            0,
                            vec![sym("if"), vec![sym(">"), sym("msg_len"), 1023], 1023, sym("msg_len")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("msg_ptr"), 0], vec![sym(">"), sym("n"), 0]],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("dst")],
                        vec![sym("i64->ptr"), sym("msg_ptr")],
                        sym("n")
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i8"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("n")]],
                    0,
                    vec![sym("trunc"), sym("i8"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("ffi-last-err")], 0],
                    vec![
                        sym("progn"),
                        vec![sym("tc-store"), sym("ffi-last-err"), 1],
                        vec![sym("call-void"), "rt_lib_err_active_add", 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_clear_last_err",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("tc-load"), sym("ffi-last-err")], 0],
                vec![
                    sym("progn"),
                    vec![sym("tc-store"), sym("ffi-last-err"), 0],
                    vec![sym("call-void"), "rt_lib_err_active_add", -1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_set_last_err_val",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 2]],
                            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]]
                        ],
                        vec![sym("call-void"), "rt_ffi_set_last_err", vec![sym("+"), sym("obj"), 16], sym("slen")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("fb"),
                            sym("i64"),
                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ffi_generic_err"]], 2]
                        ],
                        vec![sym("fblen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fb")], 8]]
                    ],
                    vec![sym("call-void"), "rt_ffi_set_last_err", vec![sym("+"), sym("fb"), 16], sym("fblen")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_ptr_add_raw",
            vec![vec![sym("p"), sym("i64")], vec![sym("off"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("p"), 0],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                    vec![sym("ret"), 0]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("res"), sym("i64"), vec![sym("+"), sym("p"), sym("off")]]],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym(">="), sym("off"), 0], vec![sym("u<"), sym("res"), sym("p")]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_ptr_ovf"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("<"), sym("off"), 0], vec![sym("u>"), sym("res"), sym("p")]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_ptr_ovf"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_ptr_add",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wp"), sym("wo")], 7], 0],
                        vec![sym(">"), sym("wp"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sum"), sym("i64"), vec![sym("+"), sym("wp"), sym("wo")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("sum"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("wo"), 0],
                                    vec![sym(">="), sym("sum"), sym("wp")],
                                    vec![sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), sym("sum")]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    vec![sym("res"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                vec![sym("tailcall"), "rt_ffi_u64_to_val", sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_bytes",
            vec![vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8]],
                        vec![sym("raw"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("raw")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("raw"), 16]],
                                vec![sym("i64->ptr"), sym("p")],
                                sym("n")
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("raw"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_write_bytes",
            vec![vec![sym("pv"), sym("val")], vec![sym("capv"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("cap"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("b")]],
                        vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tg"), 5],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 5]],
                                vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("hdr"), 248], 248],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_not_u8v_or_str"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]]],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<"), sym("cap"), 0], vec![sym("u>"), sym("n"), sym("cap")]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("n"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                                        vec![
                                            sym("memcpy"),
                                            vec![sym("i64->ptr"), sym("p")],
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 16]],
                                            sym("n")
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tg"), 2],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_not_u8v_or_str"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 2]],
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("cap"), 0], vec![sym("u>"), sym("n"), sym("cap")]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 16]],
                                    sym("n")
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_str",
            vec![vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("n")]],
                        vec![sym("dst"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dst")], vec![sym("i64->ptr"), sym("p")], sym("n")]
                    ],
                    vec![sym("ret"), sym("s")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_cstr",
            vec![vec![sym("pv"), sym("val")], vec![sym("maxv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("max_n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("maxv")]]
                ],
                vec![sym("if"), vec![sym("=="), sym("p"), 0], vec![sym("ret"), vec![None]]],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("max_n"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("lim"),
                            sym("i64"),
                            vec![sym("if"), vec![sym(">"), sym("max_n"), 16777216], 16777216, sym("max_n")]
                        ],
                        vec![sym("n"), sym("i64"), 0],
                        vec![sym("found"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("n"), sym("lim")],
                        vec![
                            sym("let"),
                            vec![vec![sym("addr"), sym("i64"), vec![sym("+"), sym("p"), sym("n")]]],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">"), sym("n"), 0], vec![sym("u<"), sym("addr"), sym("p")]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_ptr_ovf"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("addr")], 0]],
                                    0
                                ],
                                vec![sym("progn"), vec![sym("set!"), sym("found"), 1], vec![sym("break")]]
                            ]
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("found"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_cstr_term"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("n")]],
                            vec![sym("dst"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dst")], vec![sym("i64->ptr"), sym("p")], sym("n")]
                        ],
                        vec![sym("ret"), sym("s")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_i64",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wp"), sym("wo")], 7], 0],
                        vec![sym(">"), sym("wp"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sum"), sym("i64"), vec![sym("+"), sym("wp"), sym("wo")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("sum"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("wo"), 0],
                                    vec![sym(">="), sym("sum"), sym("wp")],
                                    vec![sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("x"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sar"), sym("sum"), 3]], 0]
                                    ],
                                    vec![sym("s"), sym("i64"), vec![sym("shl"), sym("x"), 3]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("sar"), sym("s"), 3], sym("x")],
                                    vec![sym("ret"), vec![sym("i64->val"), sym("s")]]
                                ],
                                vec![sym("tailcall"), "rt_i64_to_val", sym("x")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    vec![sym("addr"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("addr"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("x"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("addr")], 0]]],
                    vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("x")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_write_i64",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")], vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]],
                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("or"), vec![sym("or"), sym("wp"), sym("wo")], sym("wv")], 7],
                            0
                        ],
                        vec![sym(">"), sym("wp"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sum"), sym("i64"), vec![sym("+"), sym("wp"), sym("wo")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("sum"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("wo"), 0],
                                    vec![sym(">="), sym("sum"), sym("wp")],
                                    vec![sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sar"), sym("sum"), 3]],
                                    0,
                                    vec![sym("sar"), sym("wv"), 3]
                                ],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    vec![sym("addr"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("addr"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("x"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("v")]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("addr")], 0, sym("x")],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_f64",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wp"), sym("wo")], 7], 0],
                        vec![sym(">"), sym("wp"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sum"), sym("i64"), vec![sym("+"), sym("wp"), sym("wo")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("sum"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("wo"), 0],
                                    vec![sym(">="), sym("sum"), sym("wp")],
                                    vec![sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_f64_box",
                                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("sar"), sym("sum"), 3]], 0]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    vec![sym("addr"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("addr"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("x"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("addr")], 0]]],
                    vec![sym("tailcall"), "rt_f64_box", sym("x")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_write_f64",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")], vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wp"), sym("wo")], 7], 0],
                        vec![sym(">"), sym("wp"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sum"), sym("i64"), vec![sym("+"), sym("wp"), sym("wo")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("sum"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("wo"), 0],
                                    vec![sym(">="), sym("sum"), sym("wp")],
                                    vec![sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("x"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("v")]]],
                                vec![sym("store"), sym("f64"), vec![sym("i64->ptr"), vec![sym("sar"), sym("sum"), 3]], 0, sym("x")],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    vec![sym("addr"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("addr"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("x"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("v")]]],
                    vec![sym("store"), sym("f64"), vec![sym("i64->ptr"), sym("addr")], 0, sym("x")],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_u8",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wp"), sym("wo")], 7], 0],
                        vec![sym(">"), sym("wp"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sum"), sym("i64"), vec![sym("+"), sym("wp"), sym("wo")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("sum"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("wo"), 0],
                                    vec![sym(">="), sym("sum"), sym("wp")],
                                    vec![sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("b"),
                                        sym("i8"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("sar"), sym("sum"), 3]], 0]
                                    ]
                                ],
                                vec![
                                    sym("ret"),
                                    vec![sym("i64->val"), vec![sym("shl"), vec![sym("zext"), sym("i64"), sym("b")], 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    vec![sym("addr"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("addr"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("b"), sym("i8"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("addr")], 0]]],
                    vec![
                        sym("ret"),
                        vec![sym("i64->val"), vec![sym("shl"), vec![sym("zext"), sym("i64"), sym("b")], 3]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_write_u8",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")], vec![sym("bv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("bv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("or"), vec![sym("or"), sym("wp"), sym("wo")], sym("wb")], 7],
                            0
                        ],
                        vec![sym(">"), sym("wp"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sum"), sym("i64"), vec![sym("+"), sym("wp"), sym("wo")]],
                            vec![sym("bi"), sym("i64"), vec![sym("sar"), sym("wb"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![
                                    sym("and"),
                                    vec![sym(">"), sym("sum"), 0],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("wo"), 0],
                                        vec![sym(">="), sym("sum"), sym("wp")],
                                        vec![sym("<="), sym("sum"), sym("wp")]
                                    ]
                                ],
                                vec![sym("and"), vec![sym(">="), sym("bi"), 0], vec![sym("<="), sym("bi"), 255]]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), vec![sym("sar"), sym("sum"), 3]],
                                    0,
                                    vec![sym("trunc"), sym("i8"), sym("bi")]
                                ],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    vec![sym("addr"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
                    vec![sym("bi"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("bv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("addr"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("bi"), 0], vec![sym(">"), sym("bi"), 255]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_int_ovf"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i8"),
                    vec![sym("i64->ptr"), sym("addr")],
                    0,
                    vec![sym("trunc"), sym("i8"), sym("bi")]
                ],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_memcpy",
            vec![vec![sym("dstv"), sym("val")], vec![sym("srcv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("dstv")]],
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("srcv")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("or"), vec![sym("or"), sym("wd"), sym("ws")], sym("wn")], 7],
                            0
                        ],
                        vec![
                            sym("and"),
                            vec![sym(">"), sym("wd"), 0],
                            vec![sym("and"), vec![sym(">"), sym("ws"), 0], vec![sym(">="), sym("wn"), 0]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("d"), sym("i64"), vec![sym("sar"), sym("wd"), 3]],
                            vec![sym("s"), sym("i64"), vec![sym("sar"), sym("ws"), 3]],
                            vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u<="), sym("n"), 268435456],
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), vec![sym("+"), sym("d"), sym("n")], sym("d")],
                                    vec![sym("u>="), vec![sym("+"), sym("s"), sym("n")], sym("s")]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("d"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("dstv")]],
                    vec![sym("s"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("srcv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("d"), 0], vec![sym("=="), sym("s"), 0]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
                        vec![sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
                    ]
                ],
                vec![sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_memset",
            vec![vec![sym("dstv"), sym("val")], vec![sym("bv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("d"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("dstv")]],
                    vec![sym("bi"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("bv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("d"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("bi"), 0], vec![sym(">"), sym("bi"), 255]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_int_ovf"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("i"), sym("i64"), 0],
                                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                                vec![sym("bb"), sym("i8"), vec![sym("trunc"), sym("i8"), sym("bi")]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("n")],
                                vec![sym("store"), sym("i8"), sym("dp"), sym("i"), sym("bb")],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_f64_vec",
            vec![vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 33554432]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), vec![sym("shl"), sym("n"), 3]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                        vec![sym("raw"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("raw")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("raw"), 16]],
                            vec![sym("i64->ptr"), sym("p")],
                            vec![sym("shl"), sym("n"), 3]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("raw"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_f64_vec_into",
            vec![vec![sym("dstv"), sym("val")], vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("dstv")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wd"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ov"), sym("i64"), vec![sym("-"), sym("wd"), 5]],
                        vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("hdr"), 248], 56],
                        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nchk"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                            vec![sym("dlen0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("nchk"), 0], vec![sym("!="), sym("nchk"), sym("dlen0")]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_ffi_read_f64_vec", sym("pv"), sym("nv")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_ffi_read_f64_vec_into",
            vec![vec![sym("dstv"), sym("val")], vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("dstv")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wd"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ov"), sym("i64"), vec![sym("-"), sym("wd"), 5]],
                        vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("hdr"), 248], 56],
                        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nchk"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                            vec![
                                sym("dlen0"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wd"), 5]], 8]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("nchk"), 0], vec![sym("!="), sym("nchk"), sym("dlen0")]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                            vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                            vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                            vec![
                                sym("lo"),
                                sym("i64"),
                                vec![sym("select"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("or"), vec![sym("u<"), sym("ov"), sym("lo")], vec![sym("u>="), sym("ov"), sym("ne")]],
                                vec![
                                    sym("or"),
                                    vec![sym("!="), sym("ab"), 0],
                                    vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 3]
                                    ],
                                    vec![sym("u<"), sym("ov"), vec![sym("tc-load"), sym("old-start")]],
                                    vec![sym("u>="), sym("ov"), vec![sym("tc-load"), sym("old-bump")]]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_ffi_read_f64_vec", sym("pv"), sym("nv")]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                            vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                            vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("p"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("!="), sym("n"), sym("dlen")]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), vec![sym("shl"), sym("n"), 3]],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 16]],
                                    vec![sym("i64->ptr"), sym("p")],
                                    vec![sym("shl"), sym("n"), 3]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("dstv")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_write_f64_vec",
            vec![vec![sym("pv"), sym("val")], vec![sym("capv"), sym("val")], vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("cap"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]],
                            vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("hdr"), 248], 56],
                            vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("cap"), 0], vec![sym("u>"), sym("n"), sym("cap")]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("n"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), vec![sym("shl"), sym("n"), 3]],
                                    vec![
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), sym("p")],
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 16]],
                                        vec![sym("shl"), sym("n"), 3]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_read_i64_vec",
            vec![vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 33554432]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), vec![sym("shl"), sym("n"), 3]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                        vec![sym("raw"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("raw")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("raw"), 16]],
                            vec![sym("i64->ptr"), sym("p")],
                            vec![sym("shl"), sym("n"), 3]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("raw"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_write_i64_vec",
            vec![vec![sym("pv"), sym("val")], vec![sym("capv"), sym("val")], vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("cap"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]],
                            vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("hdr"), 248], 136],
                            vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("cap"), 0], vec![sym("u>"), sym("n"), sym("cap")]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("n"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), vec![sym("shl"), sym("n"), 3]],
                                    vec![
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), sym("p")],
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 16]],
                                        vec![sym("shl"), sym("n"), 3]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_f64_dot_avx",
            vec![vec![sym("pa"), sym("ptr")], vec![sym("pb"), sym("ptr")], vec![sym("m"), sym("i64")]],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("y0"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("y1"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("y2"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("y3"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]],
                            vec![sym("lim32"), sym("i64"), vec![sym("and"), sym("m"), -32]],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim32")],
                            vec![
                                sym("set!"),
                                sym("y0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 0],
                                    sym("y0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y1"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 32],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 32],
                                    sym("y1")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y2"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 64],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 64],
                                    sym("y2")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y3"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 96],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 96],
                                    sym("y3")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 128],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 128],
                                    sym("y0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y1"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 160],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 160],
                                    sym("y1")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y2"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 192],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 192],
                                    sym("y2")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y3"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 224],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 224],
                                    sym("y3")
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 256]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 256]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 32]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("k"), sym("lim16")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("set!"),
                                    sym("y0"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 0],
                                        sym("y0")
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("y1"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 32],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 32],
                                        sym("y1")
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("y2"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 64],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 64],
                                        sym("y2")
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("y3"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 96],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 96],
                                        sym("y3")
                                    ]
                                ],
                                vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 128]],
                                vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 128]],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
                            ]
                        ],
                        vec![sym("set!"), sym("y0"), vec![sym("vadd"), sym("y0"), sym("y1")]],
                        vec![sym("set!"), sym("y2"), vec![sym("vadd"), sym("y2"), sym("y3")]],
                        vec![sym("set!"), sym("y0"), vec![sym("vadd"), sym("y0"), sym("y2")]],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
                            vec![
                                sym("set!"),
                                sym("y0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 0],
                                    sym("y0")
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 32]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 32]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("hi"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("y0"), 1]
                                ],
                                vec![
                                    sym("lo"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("y0"), 0]
                                ]
                            ],
                            vec![sym("vzeroupper")],
                            vec![
                                sym("let"),
                                vec![vec![sym("x"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("lo"), sym("hi")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("set!"),
                                            sym("x"),
                                            vec![
                                                sym("vadd"),
                                                sym("x"),
                                                vec![
                                                    sym("vmul"),
                                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                                        vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("res"),
                                    vec![
                                        sym("fadd"),
                                        vec![sym("vget"), sym("f64"), sym("x"), 0],
                                        vec![sym("vget"), sym("f64"), sym("x"), 1]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("k"), sym("m")],
                                    vec![
                                        sym("set!"),
                                        sym("res"),
                                        vec![
                                            sym("fadd"),
                                            sym("res"),
                                            vec![
                                                sym("fmul"),
                                                vec![sym("load"), sym("f64"), sym("ca"), 0],
                                                vec![sym("load"), sym("f64"), sym("cb"), 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("a0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("a1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("a2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("a3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim16")],
                            vec![
                                sym("set!"),
                                sym("a0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("a1"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 32],
                                    sym("a1")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b1"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 48],
                                    sym("b1")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("a2"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 64],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 64],
                                    sym("a2")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b2"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 80],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 80],
                                    sym("b2")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("a3"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 96],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 96],
                                    sym("a3")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b3"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 112],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 112],
                                    sym("b3")
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 128]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 128]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
                        ],
                        vec![sym("set!"), sym("a0"), vec![sym("vadd"), sym("a0"), sym("a1")]],
                        vec![sym("set!"), sym("b0"), vec![sym("vadd"), sym("b0"), sym("b1")]],
                        vec![sym("set!"), sym("a2"), vec![sym("vadd"), sym("a2"), sym("a3")]],
                        vec![sym("set!"), sym("b2"), vec![sym("vadd"), sym("b2"), sym("b3")]],
                        vec![sym("set!"), sym("a0"), vec![sym("vadd"), sym("a0"), sym("a2")]],
                        vec![sym("set!"), sym("b0"), vec![sym("vadd"), sym("b0"), sym("b2")]],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
                            vec![
                                sym("set!"),
                                sym("a0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 32]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 32]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("x"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("a0"), sym("b0")]]],
                            vec![
                                sym("if"),
                                vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("set!"),
                                        sym("x"),
                                        vec![
                                            sym("vadd"),
                                            sym("x"),
                                            vec![
                                                sym("vmul"),
                                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                                    vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("res"),
                                vec![
                                    sym("fadd"),
                                    vec![sym("vget"), sym("f64"), sym("x"), 0],
                                    vec![sym("vget"), sym("f64"), sym("x"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("k"), sym("m")],
                                vec![
                                    sym("set!"),
                                    sym("res"),
                                    vec![
                                        sym("fadd"),
                                        sym("res"),
                                        vec![
                                            sym("fmul"),
                                            vec![sym("load"), sym("f64"), sym("ca"), 0],
                                            vec![sym("load"), sym("f64"), sym("cb"), 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("set!"),
                                sym("res"),
                                vec![
                                    sym("fadd"),
                                    sym("res"),
                                    vec![
                                        sym("fmul"),
                                        vec![sym("load"), sym("f64"), sym("ca"), 0],
                                        vec![sym("load"), sym("f64"), sym("cb"), 0]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 8]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 8]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_f64_dot_sse",
            vec![vec![sym("pa"), sym("ptr")], vec![sym("pb"), sym("ptr")], vec![sym("m"), sym("i64")]],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("x2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("x3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim8"), sym("i64"), vec![sym("and"), sym("m"), -8]],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim8")],
                            vec![
                                sym("set!"),
                                sym("x0"),
                                vec![
                                    sym("vadd"),
                                    sym("x0"),
                                    vec![
                                        sym("vmul"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("x1"),
                                vec![
                                    sym("vadd"),
                                    sym("x1"),
                                    vec![
                                        sym("vmul"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("x2"),
                                vec![
                                    sym("vadd"),
                                    sym("x2"),
                                    vec![
                                        sym("vmul"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 32]
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("x3"),
                                vec![
                                    sym("vadd"),
                                    sym("x3"),
                                    vec![
                                        sym("vmul"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 48]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 64]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 64]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                        ],
                        vec![sym("set!"), sym("x0"), vec![sym("vadd"), sym("x0"), sym("x1")]],
                        vec![sym("set!"), sym("x2"), vec![sym("vadd"), sym("x2"), sym("x3")]],
                        vec![sym("set!"), sym("x0"), vec![sym("vadd"), sym("x0"), sym("x2")]],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                            vec![
                                sym("set!"),
                                sym("x0"),
                                vec![
                                    sym("vadd"),
                                    sym("x0"),
                                    vec![
                                        sym("vmul"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                        ],
                        vec![
                            sym("set!"),
                            sym("res"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("x0"), 0],
                                vec![sym("vget"), sym("f64"), sym("x0"), 1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("set!"),
                                sym("res"),
                                vec![
                                    sym("fadd"),
                                    sym("res"),
                                    vec![
                                        sym("fmul"),
                                        vec![sym("load"), sym("f64"), sym("ca"), 0],
                                        vec![sym("load"), sym("f64"), sym("cb"), 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("a0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("a1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("a2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("a3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("b3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim16")],
                            vec![
                                sym("set!"),
                                sym("a0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("a1"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 32],
                                    sym("a1")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b1"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 48],
                                    sym("b1")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("a2"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 64],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 64],
                                    sym("a2")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b2"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 80],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 80],
                                    sym("b2")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("a3"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 96],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 96],
                                    sym("a3")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b3"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 112],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 112],
                                    sym("b3")
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 128]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 128]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
                        ],
                        vec![sym("set!"), sym("a0"), vec![sym("vadd"), sym("a0"), sym("a1")]],
                        vec![sym("set!"), sym("b0"), vec![sym("vadd"), sym("b0"), sym("b1")]],
                        vec![sym("set!"), sym("a2"), vec![sym("vadd"), sym("a2"), sym("a3")]],
                        vec![sym("set!"), sym("b2"), vec![sym("vadd"), sym("b2"), sym("b3")]],
                        vec![sym("set!"), sym("a0"), vec![sym("vadd"), sym("a0"), sym("a2")]],
                        vec![sym("set!"), sym("b0"), vec![sym("vadd"), sym("b0"), sym("b2")]],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
                            vec![
                                sym("set!"),
                                sym("a0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b0"),
                                vec![
                                    sym("vfma"),
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 32]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 32]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("x"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("a0"), sym("b0")]]],
                            vec![
                                sym("if"),
                                vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("set!"),
                                        sym("x"),
                                        vec![
                                            sym("vadd"),
                                            sym("x"),
                                            vec![
                                                sym("vmul"),
                                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                                    vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("res"),
                                vec![
                                    sym("fadd"),
                                    vec![sym("vget"), sym("f64"), sym("x"), 0],
                                    vec![sym("vget"), sym("f64"), sym("x"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("k"), sym("m")],
                                vec![
                                    sym("set!"),
                                    sym("res"),
                                    vec![
                                        sym("fadd"),
                                        sym("res"),
                                        vec![
                                            sym("fmul"),
                                            vec![sym("load"), sym("f64"), sym("ca"), 0],
                                            vec![sym("load"), sym("f64"), sym("cb"), 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("set!"),
                                sym("res"),
                                vec![
                                    sym("fadd"),
                                    sym("res"),
                                    vec![
                                        sym("fmul"),
                                        vec![sym("load"), sym("f64"), sym("ca"), 0],
                                        vec![sym("load"), sym("f64"), sym("cb"), 0]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 8]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 8]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_f64_dot_norm_avx",
            vec![vec![sym("pa"), sym("ptr")], vec![sym("pb"), sym("ptr")], vec![sym("m"), sym("i64")]],
            sym("->"),
            vec![sym("f64"), sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64-pc-windows-msvc"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dres"),
                                sym("f64"),
                                vec![sym("call"), "rt_pal_f64_dot_avx", sym("pa"), sym("pb"), sym("m")]
                            ],
                            vec![
                                sym("nres"),
                                sym("f64"),
                                vec![sym("call"), "rt_pal_f64_dot_avx", sym("pb"), sym("pb"), sym("m")]
                            ]
                        ],
                        vec![sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                vec![
                    sym("x86-64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("d0"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("d1"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("d2"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("d3"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("n0"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("n1"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("n2"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![
                                sym("n3"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 4]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]],
                            vec![sym("dres"), sym("f64"), vec![sym("f"), 0.0]],
                            vec![sym("nres"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim16")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb0"),
                                        vec![sym("vec"), sym("f64"), 4],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                        sym("vb0"),
                                        sym("d0")
                                    ]
                                ],
                                vec![sym("set!"), sym("n0"), vec![sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb1"),
                                        vec![sym("vec"), sym("f64"), 4],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 32]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d1"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 32],
                                        sym("vb1"),
                                        sym("d1")
                                    ]
                                ],
                                vec![sym("set!"), sym("n1"), vec![sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb2"),
                                        vec![sym("vec"), sym("f64"), 4],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 64]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d2"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 64],
                                        sym("vb2"),
                                        sym("d2")
                                    ]
                                ],
                                vec![sym("set!"), sym("n2"), vec![sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb3"),
                                        vec![sym("vec"), sym("f64"), 4],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 96]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d3"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 96],
                                        sym("vb3"),
                                        sym("d3")
                                    ]
                                ],
                                vec![sym("set!"), sym("n3"), vec![sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 128]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 128]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
                        ],
                        vec![sym("set!"), sym("d0"), vec![sym("vadd"), sym("d0"), sym("d1")]],
                        vec![sym("set!"), sym("d2"), vec![sym("vadd"), sym("d2"), sym("d3")]],
                        vec![sym("set!"), sym("d0"), vec![sym("vadd"), sym("d0"), sym("d2")]],
                        vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), sym("n1")]],
                        vec![sym("set!"), sym("n2"), vec![sym("vadd"), sym("n2"), sym("n3")]],
                        vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), sym("n2")]],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb"),
                                        vec![sym("vec"), sym("f64"), 4],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                        sym("vb"),
                                        sym("d0")
                                    ]
                                ],
                                vec![sym("set!"), sym("n0"), vec![sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 32]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 32]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("dhi"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("d0"), 1]
                                ],
                                vec![
                                    sym("dlo"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("d0"), 0]
                                ],
                                vec![
                                    sym("nhi"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("n0"), 1]
                                ],
                                vec![
                                    sym("nlo"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("n0"), 0]
                                ]
                            ],
                            vec![sym("vzeroupper")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("dx"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("dlo"), sym("dhi")]],
                                    vec![sym("nx"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("nlo"), sym("nhi")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("vb"),
                                                vec![sym("vec"), sym("f64"), 2],
                                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                            ]
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("dx"),
                                            vec![
                                                sym("vadd"),
                                                sym("dx"),
                                                vec![sym("vmul"), vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb")]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("nx"), vec![sym("vadd"), sym("nx"), vec![sym("vmul"), sym("vb"), sym("vb")]]],
                                        vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                                        vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("dres"),
                                    vec![
                                        sym("fadd"),
                                        vec![sym("vget"), sym("f64"), sym("dx"), 0],
                                        vec![sym("vget"), sym("f64"), sym("dx"), 1]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("nres"),
                                    vec![
                                        sym("fadd"),
                                        vec![sym("vget"), sym("f64"), sym("nx"), 0],
                                        vec![sym("vget"), sym("f64"), sym("nx"), 1]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("k"), sym("m")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("sb"), sym("f64"), vec![sym("load"), sym("f64"), sym("cb"), 0]]],
                                        vec![
                                            sym("set!"),
                                            sym("dres"),
                                            vec![
                                                sym("fadd"),
                                                sym("dres"),
                                                vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]
                                            ]
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("nres"),
                                            vec![sym("fadd"), sym("nres"), vec![sym("fmul"), sym("sb"), sym("sb")]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("d0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("d1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("d2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("d3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim8"), sym("i64"), vec![sym("and"), sym("m"), -8]],
                            vec![sym("dres"), sym("f64"), vec![sym("f"), 0.0]],
                            vec![sym("nres"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim8")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb0"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        sym("vb0"),
                                        sym("d0")
                                    ]
                                ],
                                vec![sym("set!"), sym("n0"), vec![sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb1"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d1"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                        sym("vb1"),
                                        sym("d1")
                                    ]
                                ],
                                vec![sym("set!"), sym("n1"), vec![sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb2"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 32]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d2"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                        sym("vb2"),
                                        sym("d2")
                                    ]
                                ],
                                vec![sym("set!"), sym("n2"), vec![sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb3"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 48]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d3"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                        sym("vb3"),
                                        sym("d3")
                                    ]
                                ],
                                vec![sym("set!"), sym("n3"), vec![sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 64]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 64]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                        ],
                        vec![sym("set!"), sym("d0"), vec![sym("vadd"), sym("d0"), sym("d1")]],
                        vec![sym("set!"), sym("d2"), vec![sym("vadd"), sym("d2"), sym("d3")]],
                        vec![sym("set!"), sym("d0"), vec![sym("vadd"), sym("d0"), sym("d2")]],
                        vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), sym("n1")]],
                        vec![sym("set!"), sym("n2"), vec![sym("vadd"), sym("n2"), sym("n3")]],
                        vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), sym("n2")]],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        sym("vb"),
                                        sym("d0")
                                    ]
                                ],
                                vec![sym("set!"), sym("n0"), vec![sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                        ],
                        vec![
                            sym("set!"),
                            sym("dres"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("d0"), 0],
                                vec![sym("vget"), sym("f64"), sym("d0"), 1]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("nres"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("n0"), 0],
                                vec![sym("vget"), sym("f64"), sym("n0"), 1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("let"),
                                vec![vec![sym("sb"), sym("f64"), vec![sym("load"), sym("f64"), sym("cb"), 0]]],
                                vec![
                                    sym("set!"),
                                    sym("dres"),
                                    vec![
                                        sym("fadd"),
                                        sym("dres"),
                                        vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("nres"),
                                    vec![sym("fadd"), sym("nres"), vec![sym("fmul"), sym("sb"), sym("sb")]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("dres"), sym("f64"), vec![sym("f"), 0.0]],
                            vec![sym("nres"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("let"),
                                vec![vec![sym("sb"), sym("f64"), vec![sym("load"), sym("f64"), sym("cb"), 0]]],
                                vec![
                                    sym("set!"),
                                    sym("dres"),
                                    vec![
                                        sym("fadd"),
                                        sym("dres"),
                                        vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("nres"),
                                    vec![sym("fadd"), sym("nres"), vec![sym("fmul"), sym("sb"), sym("sb")]]
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 8]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 8]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("ret"), sym("dres"), sym("nres")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_f64_dot_norm_sse",
            vec![vec![sym("pa"), sym("ptr")], vec![sym("pb"), sym("ptr")], vec![sym("m"), sym("i64")]],
            sym("->"),
            vec![sym("f64"), sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("d0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("d1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim4"), sym("i64"), vec![sym("and"), sym("m"), -4]],
                            vec![sym("dres"), sym("f64"), vec![sym("f"), 0.0]],
                            vec![sym("nres"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim4")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb0"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vadd"),
                                        sym("d0"),
                                        vec![sym("vmul"), vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb0")]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("n0"),
                                    vec![sym("vadd"), sym("n0"), vec![sym("vmul"), sym("vb0"), sym("vb0")]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb1"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d1"),
                                    vec![
                                        sym("vadd"),
                                        sym("d1"),
                                        vec![sym("vmul"), vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16], sym("vb1")]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("n1"),
                                    vec![sym("vadd"), sym("n1"), vec![sym("vmul"), sym("vb1"), sym("vb1")]]
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 32]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 32]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
                        ],
                        vec![sym("set!"), sym("d0"), vec![sym("vadd"), sym("d0"), sym("d1")]],
                        vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), sym("n1")]],
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vadd"),
                                        sym("d0"),
                                        vec![sym("vmul"), vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb")]
                                    ]
                                ],
                                vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), vec![sym("vmul"), sym("vb"), sym("vb")]]],
                                vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                                vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("dres"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("d0"), 0],
                                vec![sym("vget"), sym("f64"), sym("d0"), 1]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("nres"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("n0"), 0],
                                vec![sym("vget"), sym("f64"), sym("n0"), 1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("let"),
                                vec![vec![sym("sb"), sym("f64"), vec![sym("load"), sym("f64"), sym("cb"), 0]]],
                                vec![
                                    sym("set!"),
                                    sym("dres"),
                                    vec![
                                        sym("fadd"),
                                        sym("dres"),
                                        vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("nres"),
                                    vec![sym("fadd"), sym("nres"), vec![sym("fmul"), sym("sb"), sym("sb")]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("d0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("d1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("d2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("d3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![
                                sym("n3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vzero"), vec![sym("vec"), sym("f64"), 2]]
                            ],
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("lim8"), sym("i64"), vec![sym("and"), sym("m"), -8]],
                            vec![sym("dres"), sym("f64"), vec![sym("f"), 0.0]],
                            vec![sym("nres"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("lim8")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb0"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        sym("vb0"),
                                        sym("d0")
                                    ]
                                ],
                                vec![sym("set!"), sym("n0"), vec![sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb1"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d1"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                        sym("vb1"),
                                        sym("d1")
                                    ]
                                ],
                                vec![sym("set!"), sym("n1"), vec![sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb2"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 32]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d2"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                        sym("vb2"),
                                        sym("d2")
                                    ]
                                ],
                                vec![sym("set!"), sym("n2"), vec![sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb3"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 48]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d3"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                        sym("vb3"),
                                        sym("d3")
                                    ]
                                ],
                                vec![sym("set!"), sym("n3"), vec![sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 64]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 64]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                        ],
                        vec![sym("set!"), sym("d0"), vec![sym("vadd"), sym("d0"), sym("d1")]],
                        vec![sym("set!"), sym("d2"), vec![sym("vadd"), sym("d2"), sym("d3")]],
                        vec![sym("set!"), sym("d0"), vec![sym("vadd"), sym("d0"), sym("d2")]],
                        vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), sym("n1")]],
                        vec![sym("set!"), sym("n2"), vec![sym("vadd"), sym("n2"), sym("n3")]],
                        vec![sym("set!"), sym("n0"), vec![sym("vadd"), sym("n0"), sym("n2")]],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("vb"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("d0"),
                                    vec![
                                        sym("vfma"),
                                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        sym("vb"),
                                        sym("d0")
                                    ]
                                ],
                                vec![sym("set!"), sym("n0"), vec![sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                        ],
                        vec![
                            sym("set!"),
                            sym("dres"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("d0"), 0],
                                vec![sym("vget"), sym("f64"), sym("d0"), 1]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("nres"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("n0"), 0],
                                vec![sym("vget"), sym("f64"), sym("n0"), 1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("let"),
                                vec![vec![sym("sb"), sym("f64"), vec![sym("load"), sym("f64"), sym("cb"), 0]]],
                                vec![
                                    sym("set!"),
                                    sym("dres"),
                                    vec![
                                        sym("fadd"),
                                        sym("dres"),
                                        vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("nres"),
                                    vec![sym("fadd"), sym("nres"), vec![sym("fmul"), sym("sb"), sym("sb")]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ca"), sym("ptr"), sym("pa")],
                            vec![sym("cb"), sym("ptr"), sym("pb")],
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("dres"), sym("f64"), vec![sym("f"), 0.0]],
                            vec![sym("nres"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("m")],
                            vec![
                                sym("let"),
                                vec![vec![sym("sb"), sym("f64"), vec![sym("load"), sym("f64"), sym("cb"), 0]]],
                                vec![
                                    sym("set!"),
                                    sym("dres"),
                                    vec![
                                        sym("fadd"),
                                        sym("dres"),
                                        vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("nres"),
                                    vec![sym("fadd"), sym("nres"), vec![sym("fmul"), sym("sb"), sym("sb")]]
                                ]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 8]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 8]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("ret"), sym("dres"), sym("nres")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_f64_box2",
            vec![vec![sym("x"), sym("f64")], vec![sym("y"), sym("f64")]],
            sym("->"),
            vec![sym("val"), sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), 32]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]],
                    vec![
                        sym("progn"),
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, 4312],
                            vec![sym("store"), sym("f64"), sym("pp"), 8, sym("x")],
                            vec![sym("store"), sym("i64"), sym("pp"), 16, 4312],
                            vec![sym("store"), sym("f64"), sym("pp"), 24, sym("y")],
                            vec![
                                sym("ret"),
                                vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]],
                                vec![sym("i64->val"), vec![sym("or"), vec![sym("+"), sym("cur"), 16], 5]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("xb"), sym("i64"), vec![sym("f64->bits"), sym("x")]],
                            vec![sym("yb"), sym("i64"), vec![sym("f64->bits"), sym("y")]],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 32]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, 4312],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("xb")],
                        vec![sym("store"), sym("i64"), sym("pp"), 16, 4312],
                        vec![sym("store"), sym("i64"), sym("pp"), 24, sym("yb")],
                        vec![
                            sym("ret"),
                            vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]],
                            vec![sym("i64->val"), vec![sym("or"), vec![sym("+"), sym("p"), 16], 5]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_f64_dot_ptr",
            vec![vec![sym("ap"), sym("val")], vec![sym("bp"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                vec![sym("call-void"), "rt_w1s_chk_cap", 512]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("ap")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("bp")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("or"), sym("wa"), vec![sym("or"), sym("wb"), sym("wn")]], 7],
                            0
                        ],
                        vec![sym(">="), vec![sym("or"), sym("wa"), sym("wb")], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 0],
                            vec![sym("tailcall"), "rt_f64_box", vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("a"), sym("i64"), vec![sym("sar"), sym("wa"), 3]],
                                vec![sym("b"), sym("i64"), vec![sym("sar"), sym("wb"), 3]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("=="), sym("a"), 0], vec![sym("=="), sym("b"), 0]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym(">="), sym("n"), 4],
                                    vec![
                                        sym("!="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_f64_box",
                                    vec![
                                        sym("call"),
                                        "rt_pal_f64_dot_avx",
                                        vec![sym("i64->ptr"), sym("a")],
                                        vec![sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ]
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_f64_box",
                                    vec![
                                        sym("call"),
                                        "rt_pal_f64_dot_sse",
                                        vec![sym("i64->ptr"), sym("a")],
                                        vec![sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("a"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("ap")]],
                    vec![sym("b"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("bp")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![sym("tailcall"), "rt_f64_box", vec![sym("f"), 0.0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("a"), 0], vec![sym("=="), sym("b"), 0]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("n"), 4],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_f64_box",
                        vec![
                            sym("call"),
                            "rt_pal_f64_dot_avx",
                            vec![sym("i64->ptr"), sym("a")],
                            vec![sym("i64->ptr"), sym("b")],
                            sym("n")
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_f64_box",
                        vec![
                            sym("call"),
                            "rt_pal_f64_dot_sse",
                            vec![sym("i64->ptr"), sym("a")],
                            vec![sym("i64->ptr"), sym("b")],
                            sym("n")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_f64_dot_norm_ptr",
            vec![vec![sym("ap"), sym("val")], vec![sym("bp"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val"), sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                vec![sym("call-void"), "rt_w1s_chk_cap", 512]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("ap")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("bp")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("or"), sym("wa"), vec![sym("or"), sym("wb"), sym("wn")]], 7],
                            0
                        ],
                        vec![sym(">="), vec![sym("or"), sym("wa"), sym("wb")], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                vec![sym("ret"), vec![None], vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 0],
                            vec![sym("tailcall"), "rt_pal_f64_box2", vec![sym("f"), 0.0], vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("a"), sym("i64"), vec![sym("sar"), sym("wa"), 3]],
                                vec![sym("b"), sym("i64"), vec![sym("sar"), sym("wb"), 3]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("=="), sym("a"), 0], vec![sym("=="), sym("b"), 0]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                                    vec![sym("ret"), vec![None], vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym(">="), sym("n"), 4],
                                    vec![
                                        sym("!="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("d"), sym("f64")], vec![sym("n2"), sym("f64")]],
                                    vec![
                                        sym("call"),
                                        "rt_pal_f64_dot_norm_avx",
                                        vec![sym("i64->ptr"), sym("a")],
                                        vec![sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ],
                                    vec![sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("d"), sym("f64")], vec![sym("n2"), sym("f64")]],
                                    vec![
                                        sym("call"),
                                        "rt_pal_f64_dot_norm_sse",
                                        vec![sym("i64->ptr"), sym("a")],
                                        vec![sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ],
                                    vec![sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("a"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("ap")]],
                    vec![sym("b"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("bp")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None], vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![sym("tailcall"), "rt_pal_f64_box2", vec![sym("f"), 0.0], vec![sym("f"), 0.0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("a"), 0], vec![sym("=="), sym("b"), 0]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None], vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("n"), 4],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("d"), sym("f64")], vec![sym("n2"), sym("f64")]],
                        vec![
                            sym("call"),
                            "rt_pal_f64_dot_norm_avx",
                            vec![sym("i64->ptr"), sym("a")],
                            vec![sym("i64->ptr"), sym("b")],
                            sym("n")
                        ],
                        vec![sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("d"), sym("f64")], vec![sym("n2"), sym("f64")]],
                        vec![
                            sym("call"),
                            "rt_pal_f64_dot_norm_sse",
                            vec![sym("i64->ptr"), sym("a")],
                            vec![sym("i64->ptr"), sym("b")],
                            sym("n")
                        ],
                        vec![sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_alloc_buf",
            vec![vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("n"), 4095], -4096]],
                        vec![sym("m"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon", sym("sz")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("tailcall"), "rt_ffi_u64_to_val", sym("m")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_free_buf",
            vec![vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("n"), 4095], -4096]]],
                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("sz")],
                    vec![sym("call"), "rt_pal_munmap", sym("p"), sym("sz")],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_fd_read_ptr",
            vec![vec![sym("fdv"), sym("val")], vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym(">"), sym("fd"), 2147483647]],
                    vec![sym("tailcall"), "rt_ffi_i64_to_val", -9]
                ],
                vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", 0]],
                vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                vec![
                    sym("let"),
                    vec![vec![sym("r"), sym("i64"), -4]],
                    vec![
                        sym("while"),
                        vec![sym("=="), sym("r"), -4],
                        vec![sym("set!"), sym("r"), vec![sym("call"), "rt_pal_read", sym("fd"), sym("p"), sym("n")]]
                    ],
                    vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("r")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_fd_read_exact_ptr",
            vec![vec![sym("fdv"), sym("val")], vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym(">"), sym("fd"), 2147483647]],
                    vec![sym("tailcall"), "rt_ffi_i64_to_val", -9]
                ],
                vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", 0]],
                vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                vec![
                    sym("let"),
                    vec![vec![sym("got"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("got"), sym("n")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("r"),
                                    sym("i64"),
                                    vec![
                                        sym("call"),
                                        "rt_pal_read",
                                        sym("fd"),
                                        vec![sym("+"), sym("p"), sym("got")],
                                        vec![sym("-"), sym("n"), sym("got")]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("r"), -4], vec![sym("continue")]],
                            vec![sym("if"), vec![sym("<"), sym("r"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("r")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("r"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("got"), 0],
                                    vec![sym("tailcall"), "rt_ffi_i64_to_val", 0],
                                    vec![sym("tailcall"), "rt_ffi_i64_to_val", -1]
                                ]
                            ],
                            vec![sym("set!"), sym("got"), vec![sym("+"), sym("got"), sym("r")]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("got")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_fd_write_ptr",
            vec![vec![sym("fdv"), sym("val")], vec![sym("pv"), sym("val")], vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym(">"), sym("fd"), 2147483647]],
                    vec![sym("tailcall"), "rt_ffi_i64_to_val", -9]
                ],
                vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", 0]],
                vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                vec![
                    sym("let"),
                    vec![vec![sym("sent"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("sent"), sym("n")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("w"),
                                    sym("i64"),
                                    vec![
                                        sym("call"),
                                        "rt_pal_write",
                                        sym("fd"),
                                        vec![sym("+"), sym("p"), sym("sent")],
                                        vec![sym("-"), sym("n"), sym("sent")]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("w"), -4], vec![sym("continue")]],
                            vec![sym("if"), vec![sym("<"), sym("w"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("w")]],
                            vec![sym("if"), vec![sym("=="), sym("w"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", -5]],
                            vec![sym("set!"), sym("sent"), vec![sym("+"), sym("sent"), sym("w")]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("sent")]
                ]
            ]
        ]
    ]
}

/// Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
pub fn xa_air_rt_pal_lib_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_abi_version",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("ret"), 1]
        ],
        vec![
            sym("routine"),
            "rt_lib_lock_acquire",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_lifecycle_lock"]]]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                vec![sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                                vec![sym("if"), sym("ok"), vec![sym("break")]]
                            ],
                            vec![sym("spin-hint")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_lock_release",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_lifecycle_lock"]],
                        0,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_set_init_err",
            vec![vec![sym("src_i"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("dst"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("src_i"), 0],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), 255],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("b"),
                                            sym("i8"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("src_i"), sym("i")]], 0]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), vec![sym("zext"), sym("i64"), sym("b")], 0], vec![sym("break")]],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("i")]],
                                        0,
                                        sym("b")
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("i")]],
                            0,
                            vec![sym("trunc"), sym("i8"), 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_perm_slabs",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_chunk_head"]], 0]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                    vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_chunk_head"]],
                            0,
                            0
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_ptr"]], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_end"]], 0, 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_scratch",
            vec![vec![sym("sc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("sc"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 0]],
                    vec![sym("nsz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 16]],
                    vec![sym("os"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 24]],
                    vec![sym("oe"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 32]],
                    vec![sym("rb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 48]],
                    vec![sym("rcap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 56]],
                    vec![
                        sym("nc"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2152]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym(">"), sym("nsz"), 0]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("ns"), sym("nsz")]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rcap"), 0]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("rb"), vec![sym("shl"), sym("rcap"), 3]]
                ],
                vec![sym("if"), vec![sym("u>"), sym("nc"), 64], vec![sym("set!"), sym("nc"), 64]],
                vec![
                    sym("let"),
                    vec![vec![sym("ci"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("ci"), sym("nc")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("slot"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("+"), sym("sc"), 2160], vec![sym("shl"), sym("ci"), 3]]
                                ],
                                vec![sym("ch"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("ch"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0, 0],
                                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("ch"), 16384]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 8, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 24, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 32, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 48, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 56, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2136]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2144]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2152]], 0, 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_release_msgs",
            vec![vec![sym("head"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("cur"), sym("i64"), sym("head")],
                            vec![sym("oh"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_orphan_msgs"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("!="), sym("cur"), 1]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                    vec![sym("fl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                    vec![sym("ab"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("fl"), 3746994889972252672], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("done"), sym("i64"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), sym("done"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("old"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("oh"), 0]]],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("old")],
                                                vec![
                                                    sym("let-mv"),
                                                    vec![vec![sym("o2"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                                    vec![sym("cas"), sym("i64"), sym("oh"), 0, sym("old"), sym("cur")],
                                                    vec![sym("if"), sym("ok"), vec![sym("set!"), sym("done"), 1]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("ab"), 0],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                    ]
                                ],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_drain_orphans",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("oh"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_orphan_msgs"]]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("oh"), 0], 0],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("xchg"), sym("i64"), sym("oh"), 0, 0]]],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                    vec![sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_orphans_raw",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![
                                    sym("xchg"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_orphan_msgs"]],
                                    0,
                                    0
                                ]
                            ],
                            vec![sym("nsz"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                    vec![sym("ab"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("ab"), sym("nsz")],
                                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                ],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_actor_detach",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("ret")]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]],
                            vec![
                                sym("lid"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("load"), sym("i64"), sym("ap"), 0], 4294967295]
                            ],
                            vec![sym("alp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_actor_lock"]]],
                            vec![
                                sym("slot"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sym-addr"), "rt_actor_buckets"],
                                        vec![sym("shl"), vec![sym("and"), sym("lid"), 1023], 3]
                                    ]
                                ]
                            ],
                            vec![sym("mlp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("act"), 48]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("alp"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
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
                        vec![sym("store-rel"), sym("i64"), sym("alp"), 0, 0],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("mlp"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![sym("store-rel"), sym("i64"), sym("ap"), 40, 0],
                        vec![sym("store-rel"), sym("i64"), sym("mlp"), 0, 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("stash"), sym("i64"), vec![sym("load"), sym("i64"), sym("ap"), 24]]],
                            vec![sym("store"), sym("i64"), sym("ap"), 24, 0],
                            vec![sym("call-void"), "rt_lib_release_msgs", sym("stash")]
                        ],
                        vec![sym("call-void"), "rt_lib_release_msgs", vec![sym("xchg"), sym("i64"), sym("ap"), 16, 1]]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_tc_free",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret")]],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0],
                    0
                ],
                vec![
                    sym("progn"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0, 0],
                    vec![sym("call-void"), "rt_lib_err_active_add", -1]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("act"), 0],
                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40], 0]
                    ],
                    vec![sym("call-void"), "rt_lib_actor_detach", sym("act")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0, 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("cur"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0, 0],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sz"), 0],
                            vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
            vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 1],
            vec![
                sym("call-void"),
                "rt_lib_free_scratch",
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69640]], 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rb"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 120]], 0]
                    ],
                    vec![
                        sym("rcap"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 136]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rcap"), 0]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("rb"), vec![sym("shl"), sym("rcap"), 3]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("os"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 40]], 0]
                    ],
                    vec![
                        sym("oe"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 48]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("as"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 64]], 0]
                    ],
                    vec![
                        sym("ae"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("as"), 0], vec![sym("u>"), sym("ae"), sym("as")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("as"), vec![sym("-"), sym("ae"), sym("as")]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("ns"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0]
                    ],
                    vec![
                        sym("ne"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 24]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>"), sym("ne"), sym("ns")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("ns"), vec![sym("-"), sym("ne"), sym("ns")]]
                ]
            ],
            vec![sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072]
        ],
        vec![
            sym("routine"),
            "rt_lib_tc_destroy",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret")]],
                    vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]],
                            vec![sym("c"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("c"), 0],
                            vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("-"), sym("c"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_lock_release"]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_alloc_tc_raw",
            vec![vec![sym("non_main"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("tc"), 0], vec![sym("u>"), sym("tc"), -4096]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nur"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 4194304]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("nur"), 0], vec![sym("u>"), sym("nur"), -4096]],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0, sym("nur")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 24]],
                        0,
                        vec![sym("+"), sym("nur"), 4194304]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 32]], 0, 4194304],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 80]], 0, 4194304],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 272]],
                        0,
                        sym("non_main")
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0, 3],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70016]],
                        0,
                        sym("nur")
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70024]],
                        0,
                        vec![sym("+"), sym("nur"), 4194304]
                    ],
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
                    vec![sym("ret"), sym("tc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_init_main_tc",
            vec![
                vec![sym("argc"), sym("i64")],
                vec![sym("argv"), sym("i64")],
                vec![sym("nursery_bytes"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("nur"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("nur"), 0], vec![sym("u>"), sym("nur"), -4096]],
                    vec![sym("call-void"), "rt_pal_exit", 1]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_semi_size"]],
                    0,
                    sym("nursery_bytes")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("end"), sym("i64"), vec![sym("+"), sym("nur"), sym("nursery_bytes")]]],
                    vec![sym("tc-store"), sym("nursery-start"), sym("nur")],
                    vec![sym("tc-store"), sym("nursery-end"), sym("end")],
                    vec![sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
                    vec![sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
                    vec![sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
                    vec![sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
                    vec![sym("hp-set"), sym("nur")],
                    vec![sym("hl-set"), sym("end")]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argc"]],
                    0,
                    sym("argc")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]],
                    0,
                    sym("argv")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]],
                    0,
                    -7046029254386353131
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tab"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("tab"), 0], vec![sym("u>"), sym("tab"), -4096]],
                        vec![sym("call-void"), "rt_pal_exit", 1]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]],
                        0,
                        sym("tab")
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_empty_str"]],
                    0,
                    vec![sym("+"), vec![sym("sym-addr"), "rt_str_empty"], 2]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("tv"),
                            sym("val"),
                            vec![
                                sym("call"),
                                "rt_intern_buf",
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sym_t"]], 2], 16],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_t"]],
                        0,
                        sym("tv")
                    ]
                ],
                vec![sym("tc-store"), sym("ffi-saved-hp"), vec![sym("hp-get")]],
                vec![sym("tc-store"), sym("ffi-saved-hl"), vec![sym("hl-get")]],
                vec![sym("tc-store"), sym("ffi-tramp-prev"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_init_globals_on_tc",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]],
                0,
                -7046029254386353131
            ],
            vec![
                sym("let"),
                vec![vec![sym("tab"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("tab"), 0], vec![sym("u>"), sym("tab"), -4096]],
                    vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]],
                    0,
                    sym("tab")
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_empty_str"]],
                0,
                vec![sym("+"), vec![sym("sym-addr"), "rt_str_empty"], 2]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tv"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_intern_buf",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sym_t"]], 2], 16],
                            1
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_t"]],
                    0,
                    sym("tv")
                ]
            ],
            vec![sym("call-void"), "xa_init_program"],
            vec![sym("call-void"), "rt_freeze_const_globals"]
        ],
        vec![
            sym("routine"),
            "rt_lib_release_globals",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sb"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sb"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                                vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072]
                            ]
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]],
                        0,
                        0
                    ],
                    vec![sym("call-void"), "rt_lib_free_orphans_raw"],
                    vec![sym("call-void"), "rt_lib_free_perm_slabs"],
                    vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_init_rollback",
            vec![vec![sym("itc"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), -1]],
                vec![sym("acr-lib"), vec![sym("tailcall"), "rt_acr_lib_init_rollback", sym("itc")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("src"), sym("i64"), vec![sym("call"), "rt_lib_stop_threads"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("itc"), 0],
                            vec![sym("call-void"), "rt_lib_tc_free", sym("itc")]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("src"), 0], vec![sym("ret"), -3]],
                        vec![sym("call-void"), "rt_lib_release_globals"],
                        vec![sym("ret"), -1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_do_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), -1]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_pal_init_fsgsbase"],
                    vec![
                        sym("let"),
                        vec![vec![sym("frc"), sym("i64"), vec![sym("call"), "rt_pal_futex_table_init"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("frc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                        16
                                    ]
                                ],
                                vec![sym("ret"), -1]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("itc"), sym("i64"), vec![sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("itc"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                        16
                                    ]
                                ],
                                vec![sym("ret"), -1]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("irc"), sym("i64"), vec![sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("irc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("itc"), 65536]], 0]
                                            ],
                                            0
                                        ],
                                        vec![sym("call-void"), "rt_lib_set_init_err", vec![sym("+"), sym("itc"), 65536]],
                                        vec![
                                            sym("call-void"),
                                            "rt_lib_set_init_err",
                                            vec![
                                                sym("+"),
                                                vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                                16
                                            ]
                                        ]
                                    ],
                                    vec![sym("ret"), vec![sym("call"), "rt_lib_init_rollback", sym("itc")]]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_tc_free", sym("itc")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("krc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("call-ext-raw"),
                                            "pthread_key_create",
                                            0,
                                            vec![sym("sym-addr"), "rt_lib_tc_key"],
                                            vec![sym("sym-addr"), "rt_lib_tc_destroy"]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("krc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                        16
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("call"), "rt_lib_init_rollback", 0]]
                            ]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_ensure_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), -1]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("spins"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![sym("call-void"), "rt_lib_lock_acquire"],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("st"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("st"), 1],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("st"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_owner"]],
                                            0,
                                            vec![sym("call-ext-raw"), "pthread_self", 0]
                                        ],
                                        vec![
                                            sym("store-rel"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                            0,
                                            2
                                        ],
                                        vec![sym("call-void"), "rt_lib_lock_release"],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_lib_do_init"]]],
                                            vec![sym("call-void"), "rt_lib_lock_acquire"],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_owner"]],
                                                0,
                                                0
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("rc"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]],
                                                        0,
                                                        1
                                                    ],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                                        0,
                                                        1
                                                    ],
                                                    vec![
                                                        sym("store"),
                                                        sym("i8"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]],
                                                        0,
                                                        vec![sym("trunc"), sym("i8"), 0]
                                                    ],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                                        0,
                                                        1
                                                    ]
                                                ],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                                    0,
                                                    sym("rc")
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_lib_lock_release"],
                                            vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("rc"), 0], 0, -1]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("st"), 2],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_owner"]], 0],
                                                vec![sym("call-ext-raw"), "pthread_self", 0]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_lib_set_init_err",
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_reent"]], 2],
                                                        16
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_lib_lock_release"],
                                                vec![sym("ret"), -1]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_lib_lock_release"],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("spins"), 64],
                                            vec![sym("spin-hint")],
                                            vec![sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ],
                                        vec![sym("set!"), sym("spins"), vec![sym("+"), sym("spins"), 1]],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("=="), sym("st"), -2], vec![sym("=="), sym("st"), 3]],
                                    vec![
                                        sym("call-void"),
                                        "rt_lib_set_init_err",
                                        vec![
                                            sym("+"),
                                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_shutdown_msg"]], 2],
                                            16
                                        ]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), -1]
                            ]
                        ],
                        vec![sym("ret"), -1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_lib_ensure_init"]
        ],
        vec![
            sym("routine"),
            "rt_lib_attach_tc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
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
                            sym("let*"),
                            vec![
                                vec![
                                    sym("key"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ],
                                vec![sym("tc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                            ],
                            vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("ret"), sym("tc")]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_lib_ensure_init"], 0], vec![sym("ret"), 0]],
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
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
                            1
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                vec![
                                    sym("+"),
                                    vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_stopping_msg"]], 2],
                                    16
                                ]
                            ],
                            vec![sym("call-void"), "rt_lib_lock_release"],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("key"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ],
                            vec![sym("tc0"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("tc0"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), sym("tc0")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("tc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("call-void"),
                                        "rt_lib_set_init_err",
                                        vec![
                                            sym("+"),
                                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_attach_fail"]], 2],
                                            16
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_lib_lock_release"],
                                    vec![sym("ret"), 0]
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
                                                vec![sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), sym("tc")]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("src"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                        vec![
                                            sym("call-void"),
                                            "rt_lib_set_init_err",
                                            vec![
                                                sym("+"),
                                                vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_attach_fail"]], 2],
                                                16
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_lib_lock_release"],
                                        vec![sym("ret"), 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("cp"),
                                    0,
                                    vec![sym("+"), vec![sym("load"), sym("i64"), sym("cp"), 0], 1]
                                ]
                            ],
                            vec![sym("call-void"), "rt_lib_lock_release"],
                            vec![sym("ret"), sym("tc")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_thread_detach",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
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
                            1
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("key"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ],
                            vec![sym("tc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tc"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70040]], 0],
                                    0
                                ],
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0],
                                    0
                                ]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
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
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), 0]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                        vec![sym("call-void"), "rt_lib_lock_acquire"],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]],
                                vec![sym("c"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("c"), 0],
                                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("-"), sym("c"), 1]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sched_yield_raw",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("call-ext-raw-void"), "sched_yield", 0]],
                vec![sym("portable"), vec![sym("sys-void"), sym("sched_yield")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_thr_key_set",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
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
                            sym("call-ext-raw-void"),
                            "pthread_setspecific",
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0],
                            sym("tc")
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_thr_key_clear",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("st"), 1], vec![sym("=="), sym("st"), 3]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("key"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")], sym("tc")],
                                    vec![sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_stop_check",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("if"),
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
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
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
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    vec![sym("ret")]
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
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_wake_actors",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("alp"), sym("i64"), vec![sym("sym-addr"), "rt_actor_lock"]],
                            vec![sym("bkts"), sym("i64"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("b"), 1024],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cur"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("cur"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, 2],
                                    vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    vec![
                                        sym("set!"),
                                        sym("cur"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("alp"), sym("i64"), vec![sym("sym-addr"), "rt_actor_lock"]],
                            vec![sym("bkts"), sym("i64"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("b"), 1024],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cur"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("cur"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, 2],
                                    vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    vec![
                                        sym("set!"),
                                        sym("cur"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("alp"), sym("i64"), vec![sym("sym-addr"), "rt_actor_lock"]],
                            vec![sym("bkts"), sym("i64"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("b"), 1024],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cur"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("cur"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, 2],
                                    vec![sym("call-void"), "rt_pal_futex_wake", vec![sym("+"), sym("cur"), 32], 2147483647],
                                    vec![
                                        sym("set!"),
                                        sym("cur"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_evict_handshakes",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("slots"), sym("i64"), vec![sym("sym-addr"), "rt_hs_slots"]],
                            vec![sym("e_bit"), sym("i64"), vec![sym("shl"), 1, 40]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 32],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sp"), sym("i64"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("e_bit")]],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![
                                            sym("cas"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            vec![sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        vec![
                                            sym("if"),
                                            sym("ok"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("shutdown"), vec![sym("-"), sym("cur"), 1], 2],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    vec![sym("or"), sym("cur"), vec![sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("slots"), sym("i64"), vec![sym("sym-addr"), "rt_hs_slots"]],
                            vec![sym("e_bit"), sym("i64"), vec![sym("shl"), 1, 40]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 32],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sp"), sym("i64"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("e_bit")]],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![
                                            sym("cas"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            vec![sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        vec![
                                            sym("if"),
                                            sym("ok"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("shutdown"), vec![sym("-"), sym("cur"), 1], 2],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    vec![sym("or"), sym("cur"), vec![sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("slots"), sym("i64"), vec![sym("sym-addr"), "rt_hs_slots"]],
                            vec![sym("e_bit"), sym("i64"), vec![sym("shl"), 1, 40]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 32],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sp"), sym("i64"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("e_bit")]],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![
                                            sym("cas"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            vec![sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        vec![
                                            sym("if"),
                                            sym("ok"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("shutdown"), vec![sym("-"), sym("cur"), 1], 2],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    vec![sym("or"), sym("cur"), vec![sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_reap_all",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_lock"]]],
                            vec![sym("hd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("hd"), 0]]],
                            vec![sym("store"), sym("i64"), sym("hd"), 0, 0],
                            vec![sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32]],
                                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_lock"]]],
                            vec![sym("hd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("hd"), 0]]],
                            vec![sym("store"), sym("i64"), sym("hd"), 0, 0],
                            vec![sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32]],
                                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("h"), 0], vec![sym("!="), sym("tc"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 192]], 0],
                                                0
                                            ],
                                            vec![sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_lock"]]],
                            vec![sym("hd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("hd"), 0]]],
                            vec![sym("store"), sym("i64"), sym("hd"), 0, 0],
                            vec![sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32]],
                                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("h"), 0], vec![sym("!="), sym("tc"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 192]], 0],
                                                0
                                            ],
                                            vec![sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_msg_slabs",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hd"), sym("i64"), vec![sym("sym-addr"), "rt_msg_slab_head"]],
                    vec![sym("nsz"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096]],
                    vec![sym("cur"), sym("i64"), 0]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_msg_slab_cnt"]],
                    0,
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("nsz")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_xf_blks",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![vec![sym("cls"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("cls"), 5],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("sym-addr"), "rt_xf_blk_head"], vec![sym("shl"), sym("cls"), 3]]
                            ],
                            vec![sym("bytes"), sym("i64"), vec![sym("shl"), 65536, vec![sym("shl"), sym("cls"), 1]]],
                            vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("sym-addr"), "rt_xf_blk_cnt"], vec![sym("shl"), sym("cls"), 3]]
                            ],
                            0,
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("bytes")],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cls"), vec![sym("+"), sym("cls"), 1]]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_stop_pool",
            None,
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
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nw"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                        0
                                    ]
                                ],
                                vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_lib_pool_thr"]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                1
                            ],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                                0,
                                1
                            ],
                            vec![
                                sym("sys-void"),
                                sym("futex"),
                                vec![sym("sym-addr"), "rt_pool_wake_seq"],
                                129,
                                2147483647,
                                0,
                                0,
                                0
                            ],
                            vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("set!"), sym("nw"), 8]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nw")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 4]]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("h"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            vec![sym("call-void"), "rt_pal_munmap_raw", vec![sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                            0,
                            0
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_free_msg_slabs"],
                    vec![sym("call-void"), "rt_lib_free_xf_blks"],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nw"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                        0
                                    ]
                                ],
                                vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_lib_pool_thr"]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                1
                            ],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                                0,
                                1
                            ],
                            vec![sym("call-void"), "rt_pal_futex_wake", vec![sym("sym-addr"), "rt_pool_wake_seq"], 2147483647],
                            vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("set!"), sym("nw"), 8]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nw")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 4]]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("h"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            vec![sym("call-void"), "rt_pal_munmap_raw", vec![sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                            0,
                            0
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_free_msg_slabs"],
                    vec![sym("call-void"), "rt_lib_free_xf_blks"],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nw"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                        0
                                    ]
                                ],
                                vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_lib_pool_thr"]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                1
                            ],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                                0,
                                1
                            ],
                            vec![
                                sym("sys-void"),
                                sym("futex"),
                                vec![sym("sym-addr"), "rt_pool_wake_seq"],
                                129,
                                2147483647,
                                0,
                                0,
                                0
                            ],
                            vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("set!"), sym("nw"), 8]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nw")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 4]]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("h"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            vec![sym("call-void"), "rt_pal_munmap_raw", vec![sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                            0,
                            0
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_free_msg_slabs"],
                    vec![sym("call-void"), "rt_lib_free_xf_blks"],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_stop_threads",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("linux"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        1
                    ],
                    vec![sym("call-void"), "rt_lib_wake_actors"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd"), 0],
                            vec![sym("sys-void"), sym("shutdown"), sym("lfd"), 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_evict_handshakes"],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("waited"), sym("i64"), 0],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                        vec![
                            sym("while"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                    0
                                ],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("waited"), 5000],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                        0,
                                        0
                                    ],
                                    vec![sym("ret"), -1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("waited"), 63], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_lib_wake_actors"],
                                    vec![sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            vec![sym("set!"), sym("waited"), vec![sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_reap_all"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd2"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                    0,
                                    -1
                                ],
                                vec![sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_stop_pool"],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        1
                    ],
                    vec![sym("call-void"), "rt_lib_wake_actors"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd"), 0],
                            vec![sym("sys-void"), sym("shutdown"), sym("lfd"), 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_evict_handshakes"],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("waited"), sym("i64"), 0],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                        vec![
                            sym("while"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                    0
                                ],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("waited"), 5000],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                        0,
                                        0
                                    ],
                                    vec![sym("ret"), -1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("waited"), 63], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_lib_wake_actors"],
                                    vec![sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            vec![sym("set!"), sym("waited"), vec![sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_reap_all"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd2"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                    0,
                                    -1
                                ],
                                vec![sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_stop_pool"],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        1
                    ],
                    vec![sym("call-void"), "rt_lib_wake_actors"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd"), 0],
                            vec![sym("sys-void"), sym("shutdown"), sym("lfd"), 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_evict_handshakes"],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("waited"), sym("i64"), 0],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                        vec![
                            sym("while"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                    0
                                ],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("waited"), 5000],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                        0,
                                        0
                                    ],
                                    vec![sym("ret"), -1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("waited"), 63], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_lib_wake_actors"],
                                    vec![sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            vec![sym("set!"), sym("waited"), vec![sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_reap_all"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd2"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                    0,
                                    -1
                                ],
                                vec![sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_stop_pool"],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_shutdown",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), -2],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    -2
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), -1],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                                0
                                            ],
                                            0
                                        ],
                                        vec![
                                            sym("!="),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                                            0
                                        ]
                                    ],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    -2
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), -3],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    4
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("frc"), sym("i64"), vec![sym("call"), "rt_lib_stop_threads"]]],
                                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("frc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store-rel"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                                0,
                                                -3
                                            ],
                                            vec![sym("call-void"), "rt_lib_lock_release"],
                                            vec![sym("ret"), -1]
                                        ]
                                    ],
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                        0,
                                        -2
                                    ],
                                    vec![sym("call-void"), "rt_lib_release_globals"],
                                    vec![sym("call-void"), "rt_lib_lock_release"],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("st"), 1],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]], 0],
                                0
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                        ],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0,
                            3
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("src"), sym("i64"), vec![sym("call"), "rt_lib_stop_threads"]]],
                        vec![sym("call-void"), "rt_lib_lock_acquire"],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("!="), sym("src"), 0],
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]], 0],
                                    0
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    1
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), -1]
                            ]
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0,
                        -2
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
                        vec![sym("call-ext-raw-void"), "pthread_key_delete", 0, sym("key")]
                    ],
                    vec![sym("call-void"), "rt_lib_release_globals"],
                    vec![sym("call-void"), "rt_lib_lock_release"],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_last_error",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ]
                            ],
                            vec![sym("res"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), 0],
                            vec![sym("set!"), sym("res"), 0],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("st"), 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("eb"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("eb")], 0]],
                                            0
                                        ],
                                        vec![sym("set!"), sym("res"), sym("eb")]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("key"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                        ],
                                        vec![sym("tc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tc"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("eb"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("!="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("eb")], 0]],
                                                    0
                                                ],
                                                vec![sym("set!"), sym("res"), sym("eb")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0],
                                                0
                                            ],
                                            vec![sym("set!"), sym("res"), vec![sym("+"), sym("tc"), 65536]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ]
    ]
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

/// Zero-copy FFI scan, span-eq & short-span memcpy routines (tier-1 sandbox=2 gated, bounds/wrap checked).
pub fn xa_air_rt_pal_ffi_scan_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_ffi_memcpy_raw",
            vec![vec![sym("d"), sym("i64")], vec![sym("s"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("n"), 32],
                vec![
                    sym("progn"),
                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("d")], vec![sym("i64->ptr"), sym("s")], sym("n")],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                ]
            ],
            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret"), vec![sym("fix-word"), 0]]],
            vec![
                sym("let"),
                vec![
                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("s")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), sym("n"), 8],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 1],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i8"), sym("dp"), 0, vec![sym("load"), sym("i8"), sym("sp"), 0]],
                                vec![sym("ret"), vec![sym("fix-word"), 8]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 2],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i16"), sym("dp"), 0, vec![sym("load"), sym("i16"), sym("sp"), 0]],
                                vec![sym("ret"), vec![sym("fix-word"), 16]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 3],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("h"), sym("i16"), vec![sym("load"), sym("i16"), sym("sp"), 0]],
                                    vec![sym("b"), sym("i8"), vec![sym("load"), sym("i8"), sym("sp"), 2]]
                                ],
                                vec![sym("store"), sym("i16"), sym("dp"), 0, sym("h")],
                                vec![sym("store"), sym("i8"), sym("dp"), 2, sym("b")],
                                vec![sym("ret"), vec![sym("fix-word"), 24]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 4],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i32"), sym("dp"), 0, vec![sym("load"), sym("i32"), sym("sp"), 0]],
                                vec![sym("ret"), vec![sym("fix-word"), 32]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("a0"), sym("i32"), vec![sym("load"), sym("i32"), sym("sp"), 0]],
                                vec![sym("a1"), sym("i32"), vec![sym("load"), sym("i32"), sym("sp"), vec![sym("-"), sym("n"), 4]]]
                            ],
                            vec![sym("store"), sym("i32"), sym("dp"), 0, sym("a0")],
                            vec![sym("store"), sym("i32"), sym("dp"), vec![sym("-"), sym("n"), 4], sym("a1")],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), sym("n"), 16],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("b0"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 0]],
                            vec![sym("b1"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), vec![sym("-"), sym("n"), 8]]]
                        ],
                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("b0")],
                        vec![sym("store"), sym("i64"), sym("dp"), vec![sym("-"), sym("n"), 8], sym("b1")],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                    ]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("v0"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), 0]
                                ],
                                vec![
                                    sym("v1"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("-"), sym("n"), 16]]
                                ]
                            ],
                            vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("i8"), 16],
                                sym("dp"),
                                vec![sym("-"), sym("n"), 16],
                                sym("v1")
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                        ]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("v0"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), 0]
                                ],
                                vec![
                                    sym("v1"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("-"), sym("n"), 16]]
                                ]
                            ],
                            vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("i8"), 16],
                                sym("dp"),
                                vec![sym("-"), sym("n"), 16],
                                sym("v1")
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("q0"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 0]],
                                vec![sym("q1"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 8]],
                                vec![sym("q2"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), vec![sym("-"), sym("n"), 16]]],
                                vec![sym("q3"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), vec![sym("-"), sym("n"), 8]]]
                            ],
                            vec![sym("store"), sym("i64"), sym("dp"), 0, sym("q0")],
                            vec![sym("store"), sym("i64"), sym("dp"), 8, sym("q1")],
                            vec![sym("store"), sym("i64"), sym("dp"), vec![sym("-"), sym("n"), 16], sym("q2")],
                            vec![sym("store"), sym("i64"), sym("dp"), vec![sym("-"), sym("n"), 8], sym("q3")],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_find_json_special",
            vec![vec![sym("pv"), sym("val")], vec![sym("sv"), sym("val")], vec![sym("ev"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("sv")]],
                    vec![sym("we"), sym("i64"), vec![sym("val->i64"), sym("ev")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("or"), vec![sym("or"), sym("wp"), sym("ws")], sym("we")], 7],
                            0
                        ],
                        vec![sym(">"), sym("wp"), 0],
                        vec![sym(">="), sym("ws"), 0],
                        vec![sym(">="), sym("we"), sym("ws")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("p"), sym("i64"), vec![sym("shr"), sym("wp"), 3]],
                            vec![sym("lo"), sym("i64"), vec![sym("shr"), sym("ws"), 3]],
                            vec![sym("hi"), sym("i64"), vec![sym("shr"), sym("we"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u<="), sym("hi"), 268435456],
                                vec![sym("u>="), vec![sym("+"), sym("p"), sym("hi")], sym("p")]
                            ],
                            vec![sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("lo"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("sv")]],
                    vec![sym("hi"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("ev")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("or"), vec![sym("<"), sym("lo"), 0], vec![sym("<"), sym("hi"), sym("lo")]],
                        vec![sym("u>"), sym("hi"), 268435456]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("hi"), 0],
                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("hi")]
                ],
                vec![sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_skip_json_ws",
            vec![vec![sym("pv"), sym("val")], vec![sym("sv"), sym("val")], vec![sym("ev"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("sv")]],
                    vec![sym("we"), sym("i64"), vec![sym("val->i64"), sym("ev")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("or"), vec![sym("or"), sym("wp"), sym("ws")], sym("we")], 7],
                            0
                        ],
                        vec![sym(">"), sym("wp"), 0],
                        vec![sym(">="), sym("ws"), 0],
                        vec![sym(">="), sym("we"), sym("ws")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("p"), sym("i64"), vec![sym("shr"), sym("wp"), 3]],
                            vec![sym("lo"), sym("i64"), vec![sym("shr"), sym("ws"), 3]],
                            vec![sym("hi"), sym("i64"), vec![sym("shr"), sym("we"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u<="), sym("hi"), 268435456],
                                vec![sym("u>="), vec![sym("+"), sym("p"), sym("hi")], sym("p")]
                            ],
                            vec![sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("lo"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("sv")]],
                    vec![sym("hi"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("ev")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("or"), vec![sym("<"), sym("lo"), 0], vec![sym("<"), sym("hi"), sym("lo")]],
                        vec![sym("u>"), sym("hi"), 268435456]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("hi"), 0],
                    vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("hi")]
                ],
                vec![sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_span_eq",
            vec![vec![sym("pv"), sym("val")], vec![sym("offv"), sym("val")], vec![sym("litv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("wl"), sym("i64"), vec![sym("val->i64"), sym("litv")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wl"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pv")]],
                        vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("offv")]],
                        vec![sym("lobj"), sym("i64"), vec![sym("-"), sym("wl"), 2]],
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("lobj")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wp"), sym("wo")], 7], 0],
                            vec![sym(">"), sym("wp"), 0],
                            vec![sym(">="), sym("wo"), 0],
                            vec![sym("u<="), sym("n"), 268435456]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("p"), sym("i64"), vec![sym("shr"), sym("wp"), 3]],
                                vec![sym("off"), sym("i64"), vec![sym("shr"), sym("wo"), 3]],
                                vec![sym("addr"), sym("i64"), vec![sym("+"), sym("p"), sym("off")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("addr"), sym("p")],
                                    vec![sym("u>="), vec![sym("+"), sym("addr"), sym("n")], sym("addr")]
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1d_eq_bytes_val",
                                    sym("addr"),
                                    sym("n"),
                                    vec![sym("+"), sym("lobj"), 16],
                                    sym("n")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                            vec![sym("off"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("offv")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("p"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("off"), 0], vec![sym("u>"), sym("n"), 268435456]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("addr"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("n"), 0],
                                vec![sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), sym("n")]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_eq_bytes_val",
                                sym("addr"),
                                sym("n"),
                                vec![sym("+"), sym("lobj"), 16],
                                sym("n")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_copy_at",
            vec![
                vec![sym("dpv"), sym("val")],
                vec![sym("dov"), sym("val")],
                vec![sym("spv"), sym("val")],
                vec![sym("sov"), sym("val")],
                vec![sym("nv"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wdp"), sym("i64"), vec![sym("val->i64"), sym("dpv")]],
                    vec![sym("wdo"), sym("i64"), vec![sym("val->i64"), sym("dov")]],
                    vec![sym("wsp"), sym("i64"), vec![sym("val->i64"), sym("spv")]],
                    vec![sym("wso"), sym("i64"), vec![sym("val->i64"), sym("sov")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![
                                sym("and"),
                                vec![
                                    sym("or"),
                                    vec![sym("or"), vec![sym("or"), sym("wdp"), sym("wdo")], vec![sym("or"), sym("wsp"), sym("wso")]],
                                    sym("wn")
                                ],
                                7
                            ],
                            0
                        ],
                        vec![sym(">"), sym("wdp"), 0],
                        vec![sym(">"), sym("wsp"), 0],
                        vec![sym(">="), sym("wn"), 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("dp"), sym("i64"), vec![sym("shr"), sym("wdp"), 3]],
                            vec![sym("doff"), sym("i64"), vec![sym("sar"), sym("wdo"), 3]],
                            vec![sym("sp"), sym("i64"), vec![sym("shr"), sym("wsp"), 3]],
                            vec![sym("soff"), sym("i64"), vec![sym("sar"), sym("wso"), 3]],
                            vec![sym("n"), sym("i64"), vec![sym("shr"), sym("wn"), 3]],
                            vec![sym("d"), sym("i64"), vec![sym("+"), sym("dp"), sym("doff")]],
                            vec![sym("s"), sym("i64"), vec![sym("+"), sym("sp"), sym("soff")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u<="), sym("n"), 268435456],
                                vec![sym(">"), sym("d"), 0],
                                vec![sym(">"), sym("s"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("doff"), 0],
                                    vec![sym("u>="), sym("d"), sym("dp")],
                                    vec![sym("u<"), sym("d"), sym("dp")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("soff"), 0],
                                    vec![sym("u>="), sym("s"), sym("sp")],
                                    vec![sym("u<"), sym("s"), sym("sp")]
                                ],
                                vec![sym("u>="), vec![sym("+"), sym("d"), sym("n")], sym("d")],
                                vec![sym("u>="), vec![sym("+"), sym("s"), sym("n")], sym("s")]
                            ],
                            vec![sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("dp"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("dpv")]],
                    vec![sym("doff"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("dov")]],
                    vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("spv")]],
                    vec![sym("soff"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("sov")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("dp"), 0], vec![sym("=="), sym("sp"), 0]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym("u>"), sym("n"), 268435456]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_oob"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("d"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("dp"), sym("doff")]],
                        vec![sym("s"), sym("i64"), vec![sym("call"), "rt_ffi_ptr_add_raw", sym("sp"), sym("soff")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("d"), 0], vec![sym("=="), sym("s"), 0]],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_ffi_trap_msg", vec![sym("data"), "rt_d_ffi_null_ptr"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
                            vec![sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
                ]
            ]
        ]
    ]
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

