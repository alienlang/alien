// [Alien pure view (rust) | 15 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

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
            let nm = (if (!al_truthy(ext_p)) { None } else { (if stringp(nth(1, f)) { nth(1, f) } else { (if (pairp(tail(tail(f))) && stringp(nth(2, f))) { nth(2, f) } else { None }) }) });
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
                        ]
                    ],
                    vec![
                        sym("aarch64-linux"),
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
                    vec![sym("if"), vec![sym("=="), sym("e"), 35], vec![sym("ret"), 11]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 63], vec![sym("ret"), 36]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 78], vec![sym("ret"), 38]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 54], vec![sym("ret"), 104]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 60], vec![sym("ret"), 110]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 61], vec![sym("ret"), 111]],
                    vec![sym("if"), vec![sym("=="), sym("e"), 36], vec![sym("ret"), 115]],
                    vec![sym("ret"), vec![sym("if"), vec![sym("<="), sym("e"), 0], 22, sym("e")]]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]],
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]],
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
                                vec![sym("call-ext-raw"), "mprotect", 0, sym("addr"), sym("sz"), sym("prot")]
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
                                    vec![sym("call-ext-raw"), "open", 2, sym("path"), sym("os_fl"), sym("mode")]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "close", 0, sym("fd")]]],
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
                                    vec![sym("call-ext-raw"), "lstat", 0, sym("path"), sym("sb_i")],
                                    vec![sym("call-ext-raw"), "stat", 0, sym("path"), sym("sb_i")]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sbp"), sym("ptr"), vec![sym("i64->ptr"), sym("sb_i")]],
                                vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]]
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
                            vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "fstat", 0, sym("fd"), sym("sb_i")]]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sbp"), sym("ptr"), vec![sym("i64->ptr"), sym("sb_i")]],
                                vec![sym("out"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "mkdir", 0, sym("path"), sym("mode")]]],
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "unlink", 0, sym("path")]]],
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "rename", 0, sym("src"), sym("dst")]]],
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "chmod", 0, sym("path"), sym("mode")]]],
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
                        vec![vec![sym("fl"), sym("i64"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]],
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
                                vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 4, sym("nfl")]]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 2, 1]]],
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
                            vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "clock_gettime", 0, 6, sym("ts_i")]]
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
                            vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "nanosleep", 0, sym("ts_i"), 0]]],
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "pipe", 0, sym("fds_ptr")]]],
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
                                    vec![sym("call-ext-raw"), "_NSGetExecutablePath", 0, sym("buf"), sym("sz_i")]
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
                vec![sym("portable"), vec![sym("ret"), -38]]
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
                                vec![sym("call-ext-raw"), "pthread_create", 0, sym("out_tid"), 0, sym("fn_ptr"), sym("arg")]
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
                            vec![vec![sym("arc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_attr_init", 0, sym("attr_i")]]],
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
                                        sym("call-ext-raw"),
                                        "pthread_attr_setstack",
                                        0,
                                        sym("attr_i"),
                                        vec![sym("+"), sym("sbase"), 4096],
                                        vec![sym("-"), sym("ssz"), 4160]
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
                                        sym("call-ext-raw"),
                                        "pthread_create",
                                        0,
                                        sym("hout_i"),
                                        sym("attr_i"),
                                        vec![sym("sym-addr"), "rt_thr_pthread_start"],
                                        sym("desc")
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
                        vec![sym("=="), vec![sym("call-ext-raw"), "pthread_tryjoin_np", 0, sym("h"), 0], 0],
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
                vec![sym("portable"), vec![sym("ret")]]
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
                            vec![sym("_rc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_threadid_np", 0, 0, sym("tid_i")]]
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
                                vec![sym("call-ext-raw"), "pthread_getattr_np", 0, sym("self"), sym("attr_i")]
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
                                        vec![sym("call-ext-raw"), "pthread_attr_getstack", 0, sym("attr_i"), sym("addr_i"), sym("sz_i")]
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
                                    vec![sym("rc1"), sym("i64"), vec![sym("call-ext-raw"), "pthread_mutex_init", 0, sym("b"), 0]]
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
                                            vec![sym("call-ext-raw"), "pthread_cond_init", 0, vec![sym("+"), sym("b"), 64], 0]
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
                            vec![sym("rc_lk"), sym("i64"), vec![sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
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
                                    vec![sym("call-ext-raw"), "pthread_cond_wait", 0, vec![sym("+"), sym("b"), 64], sym("b")]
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
                                            sym("call-ext-raw"),
                                            "pthread_cond_timedwait_relative_np",
                                            0,
                                            vec![sym("+"), sym("b"), 64],
                                            sym("b"),
                                            sym("ts_i")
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
                            vec![sym("rc_lk"), sym("i64"), vec![sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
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
                                    vec![sym("call-ext-raw"), "pthread_cond_broadcast", 0, vec![sym("+"), sym("b"), 64]]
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
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("b1"), 0],
                        vec![sym("or"), vec![sym("=="), sym("b0"), 1], vec![sym("=="), sym("b0"), 2]]
                    ],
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
                            vec![sym("trunc"), sym("i8"), sym("b0")]
                        ]
                    ]
                ]
            ],
            vec![sym("ret"), sym("dst")]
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
                            vec![sym("base_ty"), sym("i64"), vec![sym("and"), sym("stype"), 255]],
                            vec![sym("want_nb"), sym("b1"), vec![sym("!="), vec![sym("and"), sym("stype"), 2048], 0]],
                            vec![sym("want_ce"), sym("b1"), vec![sym("!="), vec![sym("and"), sym("stype"), 524288], 0]],
                            vec![
                                sym("fd"),
                                sym("i64"),
                                vec![sym("call-ext-raw"), "socket", 0, sym("domain"), sym("base_ty"), sym("proto")]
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
                                vec![sym("call-ext-raw"), "bind", 0, sym("fd"), sym("p"), sym("addrlen")]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "listen", 0, sym("fd"), sym("backlog")]]],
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
                                vec![sym("call-ext-raw"), "accept", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("cfd"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("call-void"), "rt_pal_fcntl_cloexec", sym("cfd")],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("flags"), 2048], 0],
                            vec![sym("call-void"), "rt_pal_fcntl_nonblock", sym("cfd"), 1]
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
                                vec![sym("call-ext-raw"), "connect", 0, sym("fd"), sym("p"), sym("addrlen")]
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
                            vec![sym("dfl"), sym("i64"), vec![sym("and"), sym("flags"), -16385]],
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
                                    sym("addrlen")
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
                        sym("let"),
                        vec![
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
                                    sym("flags"),
                                    sym("addr"),
                                    sym("addrlen_ptr")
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
                            vec![sym("dopt"), sym("i64"), sym("optname")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("level"), 1],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("=="), sym("optname"), 2], vec![sym("set!"), sym("dopt"), 4]],
                                vec![sym("if"), vec![sym("=="), sym("optname"), 4], vec![sym("set!"), sym("dopt"), 4103]],
                                vec![sym("if"), vec![sym("=="), sym("optname"), 20], vec![sym("set!"), sym("dopt"), 4102]],
                                vec![sym("if"), vec![sym("=="), sym("optname"), 21], vec![sym("set!"), sym("dopt"), 4101]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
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
                            vec![sym("dopt"), sym("i64"), sym("optname")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("level"), 1],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("=="), sym("optname"), 2], vec![sym("set!"), sym("dopt"), 4]],
                                vec![sym("if"), vec![sym("=="), sym("optname"), 4], vec![sym("set!"), sym("dopt"), 4103]],
                                vec![sym("if"), vec![sym("=="), sym("optname"), 20], vec![sym("set!"), sym("dopt"), 4102]],
                                vec![sym("if"), vec![sym("=="), sym("optname"), 21], vec![sym("set!"), sym("dopt"), 4101]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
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
                                vec![sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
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
                                vec![sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), -22]],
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "shutdown", 0, sym("fd"), sym("how")]]],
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
                                vec![sym("call-ext-raw"), "poll", 0, sym("fds"), sym("nfds"), sym("timeout_ms")]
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
                        vec![vec![sym("dfl"), sym("i64"), 2]],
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
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 131072], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 128]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("lfl"), 65536], 0],
                            vec![sym("set!"), sym("pfl"), vec![sym("or"), sym("pfl"), 256]]
                        ],
                        vec![sym("tailcall"), "rt_pal_open", sym("path"), sym("pfl"), sym("mode")]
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
                            vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "clock_gettime", 0, sym("dclk"), sym("ts_i")]]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "nanosleep", 0, sym("req"), sym("rem")]]],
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
                    vec![sym("=="), sym("cmd"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ts_i"), 0],
                        vec![sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), -1],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]],
                                vec![
                                    sym("ns"),
                                    sym("i64"),
                                    vec![
                                        sym("+"),
                                        vec![sym("*"), vec![sym("load"), sym("i64"), sym("tp"), 0], 1000000000],
                                        vec![sym("load"), sym("i64"), sym("tp"), 8]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("ns")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cmd"), 1],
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
                        sym("if"),
                        vec![sym("=="), sym("cmd"), 2],
                        vec![sym("tailcall"), "rt_pal_fcntl_cloexec", sym("fd")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cmd"), 3],
                        vec![
                            sym("let"),
                            vec![vec![sym("fl"), sym("i64"), vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]],
                            vec![sym("if"), vec![sym("<"), sym("fl"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                            vec![sym("ret"), vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0], 2048, 0]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cmd"), 4],
                        vec![
                            sym("tailcall"),
                            "rt_pal_fcntl_nonblock",
                            sym("fd"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("arg"), 2048], 0], 1, 0]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("call-ext-raw"), "fcntl", 2, sym("fd"), sym("cmd"), sym("arg")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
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
            vec![sym("tailcall"), "rt_pal_pipe", sym("fds")]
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
            vec![sym("tailcall"), "rt_pal_unlink", sym("path")]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "fchmod", 0, sym("fd"), sym("mode")]]],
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
                                vec![sym("call-ext-raw"), "waitpid", 0, sym("pid"), sym("st_ptr"), sym("opts")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "kill", 0, sym("pid"), sym("sig")]]],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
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
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "dup2", 0, sym("oldfd"), sym("newfd")]]],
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
                                vec![sym("call-ext-raw"), "ioctl", 2, sym("fd"), sym("req"), sym("arg")]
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
            vec![sym("ret"), -38]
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
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_getrlimit",
            vec![vec![sym("res"), sym("i64")], vec![sym("rlim"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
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
            vec![sym("ret"), -38]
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
            vec![sym("ret"), -38]
        ]
    ]
}

/// Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2).
pub fn xa_air_rt_pal_ffi_routines() -> Val {
    vec![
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
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), sym("p")],
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 16]],
                                        sym("n")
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
                                sym("memcpy"),
                                vec![sym("i64->ptr"), sym("p")],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 16]],
                                sym("n")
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
                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("d")], vec![sym("i64->ptr"), sym("s")], sym("n")]
                ],
                vec![sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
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
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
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
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("tailcall"), "rt_ffi_read_f64_vec", sym("pv"), sym("nv")]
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
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 16]],
                                vec![sym("i64->ptr"), sym("p")],
                                vec![sym("shl"), sym("n"), 3]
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
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 16]],
                                    vec![sym("shl"), sym("n"), 3]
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
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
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
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 16]],
                                    vec![sym("shl"), sym("n"), 3]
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
            "rt_ffi_alloc_buf",
            vec![vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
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
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", -9]],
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
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", -9]],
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
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("tailcall"), "rt_ffi_i64_to_val", -9]],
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
                vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("sc")]]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ns"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 0]],
                        vec![sym("nsz"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 16]],
                        vec![sym("os"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 24]],
                        vec![sym("oe"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 32]],
                        vec![sym("rb"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 48]],
                        vec![sym("rcap"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 56]]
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
                    vec![sym("store"), sym("i64"), sym("sp"), 0, 0],
                    vec![sym("store"), sym("i64"), sym("sp"), 8, 0],
                    vec![sym("store"), sym("i64"), sym("sp"), 24, 0],
                    vec![sym("store"), sym("i64"), sym("sp"), 32, 0],
                    vec![sym("store"), sym("i64"), sym("sp"), 48, 0],
                    vec![sym("store"), sym("i64"), sym("sp"), 56, 0]
                ]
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
                            ]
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
                                    vec![sym(">"), sym("ab"), 0],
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
                vec![sym("tc-store"), sym("ffi-saved-hl"), vec![sym("hl-get")]]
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
                                    sym("call-ext-raw"),
                                    "pthread_key_create",
                                    0,
                                    vec![sym("sym-addr"), "rt_lib_tc_key"],
                                    vec![sym("sym-addr"), "rt_lib_tc_destroy"]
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
                                        vec![sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), sym("tc")]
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
                            vec![vec![sym("rc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), 0]]],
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
                            vec![sym("alp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_actor_lock"]]],
                            vec![sym("bkts"), sym("i64"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("alp"), 0, 1], 0],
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
                        vec![sym("store-rel"), sym("i64"), sym("alp"), 0, 0]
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
                                    vec![
                                        sym("sp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]]
                                    ],
                                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("sp"), 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("e_bit")]],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![sym("cas"), sym("i64"), sym("sp"), 0, sym("cur"), vec![sym("or"), sym("cur"), sym("e_bit")]],
                                        vec![
                                            sym("if"),
                                            sym("ok"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("shutdown"), vec![sym("-"), sym("cur"), 1], 2],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    sym("sp"),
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
                vec![sym("portable"), vec![sym("ret")]]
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
                                        vec![
                                            sym("ep"),
                                            sym("ptr"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 4]]]
                                        ],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), sym("ep"), 0]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), sym("ep"), 8]]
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
                                    vec![sym("store"), sym("i64"), sym("ep"), 0, 0],
                                    vec![sym("store"), sym("i64"), sym("ep"), 8, 0]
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
                        vec![vec![sym("waited"), sym("i64"), 0], vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]],
                        vec![sym("store"), sym("i64"), sym("ts"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("ts"), 8, 1000000],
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
                            vec![sym("sys-void"), sym("nanosleep"), vec![sym("ptr->i64"), sym("ts")], 0],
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

/// Return the complete list of Alien-S v2 PAL, FFI, and --lib lifecycle runtime routines.
pub fn xa_air_rt_pal_routines() -> Val {
    xa_air_rt_pal_concat(vec![
        xa_air_rt_pal_core_routines(),
        xa_air_rt_pal_fs_routines(),
        xa_air_rt_pal_sync_net_routines(),
        xa_air_rt_pal_compat_routines(),
        xa_air_rt_pal_ffi_routines(),
        xa_air_rt_pal_lib_routines()
    ])
}

