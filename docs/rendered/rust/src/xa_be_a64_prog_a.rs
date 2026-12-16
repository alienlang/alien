// [Alien pure view (rust) | 66 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd
pub fn xa_be_a64_cmod_set_data(mod_: Val, dacc: Val) -> Val {
    let v = tail(tail(tail(mod_)));
    xa_cmod_with_v(mod_, map_put(v, 13, dacc))
}

/// Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data.
pub fn xa_be_a64_cmod_reset_code(mod_: Val) -> Val {
    cons(None, cons(None, tail(tail(mod_))))
}

/// Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms
pub fn xa_be_a64_x86data_to_a64_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let f = head(xs);
        let op = (if pairp(f) { head(f) } else { None });
        let nf = (if numberp(op) { {
            match op {
                0 => {
                    vec![sym("lbl"), nth(1, f)]
                }
                46 => {
                    vec![sym("u64"), nth(1, f)]
                }
                47 => {
                    vec![sym("addr"), nth(1, f)]
                }
                48 => {
                    vec![sym("bytes"), nth(1, f)]
                }
                49 => {
                    vec![sym("zeros"), nth(1, f)]
                }
                50 => {
                    vec![sym("align8")]
                }
                51 => {
                    vec![sym("align16")]
                }
                _ => {
                    panic!("{}", concat("Unsupported x86 data opcode for A64: ", op.to_string()));
                }
            }
        } } else { f });
        xa_be_a64_x86data_to_a64_loop(tail(xs), cons(nf, acc))
    }
}

/// Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad).
pub fn xa_be_a64_rt_str_data(lbl: Val, s: Val) -> Val {
    let n = s.len();
    let aligned = xa_be_a64_align_up((17 + n), 8);
    let hdr = (16 + (aligned * 256));
    let pad = (aligned - (16 + n));
    vec![
        vec![sym("lbl"), lbl],
        vec![sym("u64"), hdr],
        vec![sym("u64"), n],
        vec![sym("bytes"), s],
        vec![sym("zeros"), pad]
    ]
}

/// Build static AArch64 data forms for an 8B-aligned NUL-terminated C string.
pub fn xa_be_a64_rt_cstr_data(lbl: Val, s: Val) -> Val {
    let n = s.len();
    let pad = al_wrap((xa_be_a64_align_up((n + 1), 8) - n));
    vec![vec![sym("lbl"), lbl], vec![sym("bytes"), s], vec![sym("zeros"), pad]]
}

/// Build static AArch64 data forms for a tightly packed NUL-terminated C string (1-byte aligned).
pub fn xa_be_a64_rt_packed_cstr_data(lbl: Val, s: Val) -> Val {
    vec![vec![sym("lbl"), lbl], vec![sym("bytes"), s], vec![sym("zeros"), 1]]
}

/// Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins.
pub fn xa_be_a64_rt_bclo_data_loop(refs: Val, bclo_tbl: Val, seen: Val, acc: Val) -> Val {
    if refs.is_none() {
        reverse(acc)
    } else {
        let clbl = head(refs);
        if seen.contains_key(clbl) {
            xa_be_a64_rt_bclo_data_loop(tail(refs), bclo_tbl, seen, acc)
        } else {
            let info = bclo_tbl.get(clbl);
            if info.is_none() {
                xa_be_a64_rt_bclo_data_loop(tail(refs), bclo_tbl, map_put(seen, clbl, true), acc)
            } else {
                let flbl = nth(0, info);
                let arity = nth(1, info);
                let acc1 = {
                    let __th_1 = acc;
                    let __th_2 = cons(vec![sym("align8")], __th_1);
                    let __th_3 = cons(vec![sym("lbl"), clbl], __th_2);
                    let __th_4 = cons(vec![sym("u64"), 10272], __th_3);
                    let __th_5 = cons(vec![sym("addr"), flbl], __th_4);
                    let __th_6 = cons(vec![sym("u64"), arity], __th_5);
                    let __th_7 = cons(vec![sym("u64"), 0], __th_6);
                    cons(vec![sym("u64"), 7], __th_7)
                };
                xa_be_a64_rt_bclo_data_loop(tail(refs), bclo_tbl, map_put(seen, clbl, true), acc1)
            }
        }
    }
}

/// Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels.
// local
fn xa_be_a64_parse_cstrs(s: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let bar = string_find(s, "|", i);
        let end = (if (bar < 0) { n } else { bar });
        let tb = string_find(s, "\t", i);
        xa_be_a64_parse_cstrs(s, al_wrap((end + 1)), n, xa_rev_prepend(
            xa_be_a64_rt_packed_cstr_data((&s[i..tb] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&s[al_wrap((tb + 1))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            acc
        ))
    }
}

pub fn xa_be_a64_rt_data_strs() -> Val {
    let acc0 = xa_air_rt_pal_concat_rev(
        vec![
            xa_be_a64_rt_str_data("a64_d_msg_bad_try", "xa-try expects a 0-arg function\n"),
            xa_be_a64_rt_str_data("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"),
            xa_be_a64_rt_str_data("a64_d_msg_bad_ret", "return-val outside catch-return\n")
        ],
        None
    );
    let s = "a64_fl_sbworker\t--sandbox-worker|a64_fl_gcsize\t--gc-size|a64_fl_gcthresh\t--gc-thresh|a64_fl_call\t--call|a64_fl_arg\t--arg|a64_fl_intarg\t--int-arg|a64_fl_args\t--args|a64_fl_filearg\t--file-arg|a64_fl_filearg2\t--file-arg2|a64_fl_alnfilearg\t--aln-file-arg|a64_fl_alnmanifest\t--aln-manifest|a64_fl_out\t--out|a64_fl_outelf\t--out-elf|a64_fl_outelfhex\t--out-elf-hex|a64_fl_jitaln\t--jit-aln|a64_fl_bench\t--bench|a64_fl_gcstats\t--gc-stats|a64_fl_raw\t--raw|a64_fl_fmtprog\t--format-program|a64_fl_profile\t--profile|a64_fl_profjson\t--profile-json|a64_fl_compd\t--compile-daemon|a64_fl_rinit\t--repl-init|a64_fl_rstep\t--repl-step|a64_fl_rreply\t--repl-reply|a64_fl_tsep\t--turn-sep|a64_fl_sfile\t--script-file|a64_fl_dashdash\t--|a64_cstr_xa_cli_main\txa-cli-main|a64_msg_bench_pfx\tBENCH_MS=|a64_msg_gccoll_pfx\tGC_COLLECTIONS=|a64_msg_gc_minor\t MINOR=|a64_msg_gc_major\t MAJOR=|a64_msg_gc_alloc\t ALLOC_BYTES=|a64_msg_gc_live\t LIVE_BYTES=|a64_msg_gc_wswept\t WEAK_SWEPT=|a64_msg_gc_tpeak\t TRUE_PEAK_LIVE=|a64_msg_gc_plos\t PEAK_LOS=|a64_msg_gc_apeak\t ARENA_PEAK=|a64_msg_dot\t.|a64_msg_nl\t\n|a64_msg_bad_call\tUnknown --call function\n|a64_msg_init_oom\tOut of memory: cannot map the GC heap (try a smaller --gc-size)\n|a64_msg_bad_cli\tInvalid CLI option\n|";
    reverse(xa_be_a64_parse_cstrs(s, 0, s.len(), acc0))
}

/// Pack a list of 32-bit unsigned words into little-endian raw bytes (tail-recursive helper).
// local
fn xa_be_a64_u32_list_bytes_loop(ws: Val, acc: Val) -> Val {
    if ws.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xa_be_a64_u32_list_bytes_loop(tail(ws), cons(bytes_u32(head(ws)), acc))
    }
}

/// Return the 256-byte packed SHA-256 K64 round constant table in little-endian u32 order for ARMv8 SHA2.
// local
fn xa_be_a64_sha256_k64_bytes() -> Val {
    xa_be_a64_u32_list_bytes_loop(vec![
        1116352408,
        1899447441,
        3049323471,
        3921009573,
        961987163,
        1508970993,
        2453635748,
        2870763221,
        3624381080,
        310598401,
        607225278,
        1426881987,
        1925078388,
        2162078206,
        2614888103,
        3248222580,
        3835390401,
        4022224774,
        264347078,
        604807628,
        770255983,
        1249150122,
        1555081692,
        1996064986,
        2554220882,
        2821834349,
        2952996808,
        3210313671,
        3336571891,
        3584528711,
        113926993,
        338241895,
        666307205,
        773529912,
        1294757372,
        1396182291,
        1695183700,
        1986661051,
        2177026350,
        2456956037,
        2730485921,
        2820302411,
        3259730800,
        3345764771,
        3516065817,
        3600352804,
        4094571909,
        275423344,
        430227734,
        506948616,
        659060556,
        883997877,
        958139571,
        1322822218,
        1537002063,
        1747873779,
        1955562222,
        2024104815,
        2227730452,
        2361852424,
        2428436474,
        2756734187,
        3204031479,
        3329325298
    ], None)
}

/// Return true when `tgt-desc` and `minos` statically guarantee optional ARMv8.0 / mandatory ARMv8.1 CRC32
/// (macOS, iOS simulator, or iOS with `--minos >= 16`; iOS `< 16` includes A7/A8/A9 which lack CRC32).
// local
fn xa_be_a64_static_crc32_p(tgt_desc: Val, minos: Val) -> Val {
    if tgt_desc.is_none() {
        None
    } else {
        let os = xa_tgt_os(tgt_desc);
        if ((os == "darwin") || (os == "ios-sim")) {
            true
        } else if (os == "ios") {
            (xa_be_a64_minos_major(minos) >= 16)
        } else {
            None
        }
    }
}

/// Emit AArch64 hardware feature flags, optional SHA-256 K64 table, and CPU-override env prefixes.
// local
fn xa_be_a64_rt_data_hw_tail_opts(tgt_desc: Val, minos: Val, shani_p: Val) -> Val {
    let apple_p = (if (!tgt_desc.is_none()) { xa_tgt_apple_p(tgt_desc) } else { None });
    let crc32_p = xa_be_a64_static_crc32_p(tgt_desc, minos);
    xa_append_fast(
        vec![
            vec![sym("lbl"), "rt_has_avx2_fma"],
            vec![sym("u64"), 1],
            vec![sym("lbl"), "rt_bss_str_cache"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_has_sha_ni"],
            vec![sym("u64"), (if al_truthy(&(apple_p)) { 1 } else { 0 })],
            vec![sym("lbl"), "rt_has_sse42"],
            vec![
                sym("u64"),
                (if al_truthy(&(crc32_p)) { 1 } else { (if ((!tgt_desc.is_none()) && al_truthy(&(xa_tgt_linux_kernel_p(tgt_desc)))) { 0 } else { 2 }) })
            ]
        ],
        xa_append_fast(
            if al_truthy(&(shani_p)) {
                vec![
                    vec![sym("align16")],
                    vec![sym("lbl"), "a64_sha256_k64"],
                    vec![sym("bytes"), xa_be_a64_sha256_k64_bytes()]
                ]
            } else {
                None
            },
            xa_append_fast(
                xa_be_a64_rt_packed_cstr_data("a64_env_crc32", "ALIEN_A64_CRC32="),
                xa_append_fast(
                    xa_be_a64_rt_packed_cstr_data("a64_env_sha2", "ALIEN_A64_SHA2="),
                    xa_be_a64_rt_packed_cstr_data("a64_env_noshani", "ALIEN_NO_SHA_NI=")
                )
            )
        )
    )
}

/// Emit AArch64 hardware feature flags, SHA-256 K64 table, and Linux/Android CPU-override env prefixes for
/// `tgt-desc` and `minos` (`rt_has_sha_ni=1` on Apple arm64; `rt_has_sse42=1` only when static CRC32 is guaranteed).
// local
fn xa_be_a64_rt_data_hw_tail(tgt_desc: Val, minos: Val) -> Val {
    xa_be_a64_rt_data_hw_tail_opts(tgt_desc, minos, true)
}

/// Emit core RW runtime data layout parameterized by `tgt-desc` and `minos` for static Apple HW feature baselines.
pub fn xa_be_a64_rt_data_globals_base_tgt(tgt_desc: Val, minos: Val) -> Val {
    xa_append_fast(xa_be_a64_rt_data_globals_base_core(), xa_be_a64_rt_data_hw_tail(tgt_desc, minos))
}

/// Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
/// symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
// local
fn xa_be_a64_parse_uint(s: Val, i: i64, end: i64, acc: i64) -> Val {
    if (i >= end) {
        acc
    } else {
        xa_be_a64_parse_uint(s, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48)))))
    }
}

// local
fn xa_be_a64_parse_rt_data(s: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let sp = string_find(s, " ", i);
        let end = (if (sp < 0) { n } else { sp });
        if ((al_wrap((end - i)) == 1) && (al_at(s, i) == 65)) {
            xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(vec![sym("align8")], acc))
        } else {
            let co = string_find(s, ":", i);
            let nm = (&s[i..co] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((al_wrap((co - i)) == 1) && (al_at(s, i) == 66)) {
                xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(
                    vec![
                        sym("bytes"),
                        (&s[al_wrap((co + 1))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    ],
                    acc
                ))
            } else if ((al_wrap((co - i)) == 1) && (al_at(s, i) == 85)) {
                xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(vec![sym("u64"), xa_be_a64_parse_uint(s, al_wrap((co + 1)), end, 0)], acc))
            } else if ((al_wrap((co - i)) == 1) && (al_at(s, i) == 90)) {
                xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(vec![sym("zeros"), xa_be_a64_parse_uint(s, al_wrap((co + 1)), end, 0)], acc))
            } else {
                let tag = al_at(s, al_wrap((co + 1)));
                let acc1 = cons(vec![sym("lbl"), nm], acc);
                if (tag == 48) {
                    xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(vec![sym("u64"), 0], acc1))
                } else if (tag == 108) {
                    xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, acc1)
                } else if (tag == 117) {
                    xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(vec![sym("u64"), xa_be_a64_parse_uint(s, al_wrap((co + 2)), end, 0)], acc1))
                } else if (tag == 109) {
                    xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(vec![sym("u64"), al_wrap((0 - xa_be_a64_parse_uint(s, al_wrap((co + 2)), end, 0)))], acc1))
                } else {
                    xa_be_a64_parse_rt_data(s, al_wrap((end + 1)), n, cons(vec![sym("zeros"), xa_be_a64_parse_uint(s, al_wrap((co + 2)), end, 0)], acc1))
                }
            }
        }
    }
}

// local
fn xa_be_a64_parse_rt_data_str(s: Val) -> Val {
    xa_be_a64_parse_rt_data(s, 0, s.len(), None)
}

// local
fn xa_be_a64_rt_data_globals_base_core() -> Val {
    xa_be_a64_parse_rt_data_str("A a64_static_roots_start:l rt_static_roots_start:l rt_val_t:u7 rt_user_cli_list:u7 rt_cli_call_args:u7 rt_ffi_state_root:u7 rt_static_roots_end:l rt_cli_argc:0 rt_cli_argv:0 rt_cli_envp:0 rt_main_stk_limit:0 rt_nur_rsv_base:0 rt_nur_rsv_end:0 rt_arena_epoch_gen:0 rt_const_frozen:0 rt_perm_lock:0 rt_perm_ptr:0 rt_perm_end:0 rt_sym_lock:0 rt_sym_buckets:0 rt_hash_seed:0 rt_semi_size:u33554432 rt_multicore_active:0 rt_weak_swept:0 rt_node_id:0 rt_next_local_id:u2 rt_ffi_handle_next_gen:0 rt_actor_lock:0 rt_actor_buckets:z8192 rt_mon_fl_lock:0 rt_mon_freelist:0 rt_msg_slab_lock:0 rt_msg_slab_head:0 rt_msg_slab_cnt:0 rt_xf_blk_lock:0 rt_xf_blk_head:z40 rt_xf_blk_cnt:z40 rt_dead_thr_lock:0 rt_dead_thr_head:0 rt_pool_lock:0 rt_pool_inited:0 rt_pool_nworkers:0 rt_pool_wake_seq:0 rt_pool_l0_lock:0 rt_pool_l0_job:0 rt_pool_l0_gen:0 rt_pool_l0_done:0 rt_pool_l0_scratch:0 rt_pool_l0_inline_job:z2112 rt_pool_l1_lock:0 rt_pool_l1_job:0 rt_pool_l1_done:0 rt_pool_l1_helpers:0 rt_pool_l1_inline_job:z320 rt_pool_fut_lock:0 rt_pool_fut_ring:0 rt_pool_fut_head:0 rt_pool_fut_tail:0 rt_peer_lock:0 rt_peer_buckets:z2048 rt_listen_fd:m1 rt_ext_bytes_default_reg:l B:TYBTXE2R U:549755813889 U:0 U:1 U:1 U:536870912 U:0 Z:24 U:1 Z:40 rt_ext_bytes_reg_ptr:0 rt_ext_bytes_state:0 rt_mut_bytes_gen:0 rt_listen_port:0 rt_tcp_conn_cnt:0 rt_remote_pend:0 rt_cpend_next:0 rt_conn_pend:z2048 rt_hs_next:0 rt_hs_slots:z256 rt_ux_fd_lock:0 rt_ux_fd_generation:0 rt_unix_fd_tab:z32768 rt_shm_generation:0 rt_shm_tab:z2048 rt_proc_lock:0 rt_proc_generation:0 rt_rl_stdin_poison:0 rt_media_hw_flags:0 rt_proc_tab:z2048 rt_mmap_tab:z8208 rt_uring_tab:z8208 rt_slab_pool:z544 rt_opt_sbworker:0 a64_opt_call_cstr:0 a64_opt_out_cstr:0 a64_opt_outelf_cstr:0 a64_opt_outelfhex_cstr:0 a64_opt_jit_cstr:0 a64_opt_bench:0 a64_opt_gcstats:0 a64_opt_raw:0 a64_opt_fmtprog:0 a64_opt_profile:0 a64_opt_profjson:0 a64_opt_compd:0 a64_opt_rinit:0 a64_opt_rstep:0 a64_opt_rreply:0 a64_opt_tsep:0 a64_opt_sfile:0 a64_bench_t0:z16 a64_bench_t1:z16 ")
}

/// Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`.
pub fn xa_be_a64_rt_jsym_strs_loop(syms: Val, idx: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let cstr = xa_be_a64_rt_cstr_data(concat(".La_jsym_", idx.to_string()), head(syms));
        xa_be_a64_rt_jsym_strs_loop(tail(syms), al_wrap((idx + 1)), xa_rev_prepend(cstr, acc))
    }
}

/// Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table.
pub fn xa_be_a64_rt_jsym_ents_loop(syms: Val, idx: Val, acc: Val) -> Val {
    if syms.is_none() {
        reverse(cons(vec![sym("u64"), 0], cons(vec![sym("u64"), 0], acc)))
    } else {
        let clbl = concat(".La_jsym_", idx.to_string());
        xa_be_a64_rt_jsym_ents_loop(tail(syms), al_wrap((idx + 1)), cons(vec![sym("addr"), head(syms)], cons(vec![sym("addr"), clbl], acc)))
    }
}

/// Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel.
pub fn xa_be_a64_rt_jit_symtab_data(syms: Val) -> Val {
    let s0 = xa_rev_prepend(xa_be_a64_rt_cstr_data(".La_jsym_arch", "__xa_arch_a64"), None);
    let s1 = reverse(xa_be_a64_rt_jsym_strs_loop(syms, 0, s0));
    let hdr = vec![
        vec![sym("align8")],
        vec![sym("lbl"), "rt_jit_symtab"],
        vec![sym("addr"), ".La_jsym_arch"],
        vec![sym("u64"), 1]
    ];
    let ents = xa_be_a64_rt_jsym_ents_loop(syms, 0, None);
    xa_append_fast(s1, xa_append_fast(hdr, ents))
}

/// Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab)
/// with `tgt-desc` and `minos` selecting static Apple HW feature baselines.
pub fn xa_be_a64_rt_data_for_opts_tgt(bclo_refs: Val, jit_syms: Val, tgt_desc: Val, minos: Val) -> Val {
    let bclo_data = if bclo_refs.is_none() {
        None
    } else {
        xa_be_a64_rt_bclo_data_loop(bclo_refs, xa_air_rt_bclo_table(), HashMap::new(), None)
    };
    let symtab_data = if jit_syms.is_none() {
        vec![
            vec![sym("align8")],
            vec![sym("lbl"), "rt_jit_symtab"],
            vec![sym("u64"), 0],
            vec![sym("u64"), 0]
        ]
    } else {
        xa_be_a64_rt_jit_symtab_data(jit_syms)
    };
    xa_append_fast(
        vec![
            vec![sym("align8")],
            vec![sym("lbl"), "a64_str_t_raw"],
            vec![sym("bytes"), "t"],
            vec![sym("zeros"), 7],
            vec![sym("lbl"), "a64_str_ok_raw"],
            vec![sym("bytes"), "ok"],
            vec![sym("zeros"), 6],
            vec![sym("lbl"), "a64_str_err_raw"],
            vec![sym("bytes"), "err"],
            vec![sym("zeros"), 5],
            vec![sym("lbl"), "rt_str_empty"],
            vec![sym("u64"), 6160],
            vec![sym("u64"), 0],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_val_empty_str"],
            vec![sym("u64"), 7]
        ],
        xa_append_fast(
            xa_be_a64_rt_data_strs(),
            xa_append_fast(
                xa_be_a64_rt_data_globals_base_tgt(tgt_desc, minos),
                xa_append_fast(bclo_data, symtab_data)
            )
        )
    )
}

/// Assemble all static runtime `.data` forms with default Linux/Android conservative HW flags.
pub fn xa_be_a64_rt_data_for_opts(bclo_refs: Val, jit_syms: Val) -> Val {
    xa_be_a64_rt_data_for_opts_tgt(bclo_refs, jit_syms, None, None)
}

/// Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
/// handle table, init error buffer) for relocatable AArch64 objects; the 8 KiB futex parking table only on Apple
/// targets. Static zero-libc ELF binaries never reference any of them.
pub fn xa_be_a64_rt_data_pal(apple_p: Val) -> Val {
    xa_append_fast(
        vec![
            vec![sym("align8")],
            vec![sym("lbl"), "rt_perm_chunk_head"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_lifecycle_lock"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_init_state"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_err_active"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_init_owner"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_tc_count"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_tc_key"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_thr_live"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_stopping"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_pool_stop"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_orphan_msgs"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_has_fsgsbase"],
            vec![sym("u64"), 0],
            vec![sym("lbl"), "rt_lib_pool_thr"],
            vec![sym("zeros"), 128],
            vec![sym("lbl"), "rt_lib_init_errbuf"],
            vec![sym("zeros"), 256]
        ],
        if al_truthy(&(apple_p)) {
            vec![vec![sym("align16")], vec![sym("lbl"), "rt_pal_futex_table"], vec![sym("zeros"), 8192]]
        } else {
            None
        }
    )
}

/// Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols.
pub fn xa_be_a64_rt_data_for(bclo_refs: Val) -> Val {
    xa_be_a64_rt_data_for_opts(bclo_refs, None)
}

/// Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
/// mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
pub fn xa_be_a64_tramp_start_ir() -> Val {
    xa_be_a64_tramp_start_ir_opts(None)
}

/// Emit `_start` and the CLI dispatcher for AArch64 Linux ELFs (`cli-main-p` drops generic CLI, `dd-p` keeps `--` scan).
pub fn xa_be_a64_tramp_start_ir_opts_dd(cli_main_p: Val, dd_p: Val) -> Val {
    xa_append_fast(
        xa_be_a64_tramp_start_ir_p1(),
        xa_append_fast(
            xa_be_a64_tramp_start_ir_p2(),
            xa_append_fast(
                xa_be_a64_tramp_start_ir_p3_opts(cli_main_p, dd_p),
                if al_truthy(&(cli_main_p)) {
                    xa_be_a64_tramp_start_exit_ir()
                } else {
                    xa_append_fast(
                        xa_be_a64_tramp_start_cli_scan_ir(),
                        xa_append_fast(
                            xa_be_a64_tramp_start_ir_p4(),
                            xa_append_fast(
                                xa_be_a64_tramp_start_ir_p5(),
                                xa_append_fast(
                                    xa_be_a64_tramp_start_ir_p6(),
                                    xa_append_fast(
                                        xa_be_a64_tramp_start_ir_p7(),
                                        xa_append_fast(xa_be_a64_tramp_start_ir_p8(), xa_be_a64_tramp_start_ir_p9())
                                    )
                                )
                            )
                        )
                    )
                }
            )
        )
    )
}

/// Omit generic dispatch when the export table is known to contain the custom CLI entry.
pub fn xa_be_a64_tramp_start_ir_opts(cli_main_p: Val) -> Val {
    xa_be_a64_tramp_start_ir_opts_dd(cli_main_p, true)
}

/// Part 1 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Helper: a64_cstr_eq(x0=s1, x1=s2) -> x0=1|0.
// local
fn xa_be_a64_tramp_start_ir_p1() -> Val {
    xa_std_parse_lisp("(lbl\"a64_cstr_eq\")(movz 2 0 0)(lbl\".La_ceq_lp\")(ldr-rb 3 0 2 0)(ldr-rb 4 1 2 0)(cmp-r 3 4)(bcond\"ne\"\".La_ceq_no\")(add-i 2 2 1)(cbnz 3\".La_ceq_lp\")(movz 0 1 0)(ret)(lbl\".La_ceq_no\")(movz 0 0 0)(ret)(lbl\"a64_write_cstr_raw\")(movn 2 0 0)(lbl\".La_wcr_lp\")(add-i 2 2 1)(ldr-rb 3 1 2 0)(cbnz 3\".La_wcr_lp\")(movz 8 64 0)(svc 0)(ret)(lbl\"a64_write_u64\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(str-x 0 31 0)(mov-rr 3 29)(movz 4 10 0)(movz 5 0 0)(lbl\".La_wu_lp\")(udiv 6 1 4)(msub 7 6 4 1)(add-i 7 7 48)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(mov-rr 1 6)(cbnz 1\".La_wu_lp\")(lbl\".La_wu_pad\")(cmp-r 5 2)(bcond\"ge\"\".La_wu_wr\")(movz 7 48 0)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(b\".La_wu_pad\")(lbl\".La_wu_wr\")(ldr-x 0 31 0)(mov-rr 1 3)(mov-rr 2 5)(movz 8 64 0)(svc 0)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"a64_gc_kv\")(mov-rr 21 30)(movz 0 2 0)(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 19)(movz 2 1 0)(mov-rr 30 21)(b\"a64_write_u64\")(lbl\"_start\")(ldr-x 19 31 0)(add-i 20 31 8)(adr-lbl 16\"rt_cli_argc\")(str-x 19 16 0)(adr-lbl 16\"rt_cli_argv\")(str-x 20 16 0)(add-i 0 19 1)(add-r-lsl 0 20 0 3)(adr-lbl 16\"rt_cli_envp\")(str-x 0 16 0)(bl\"a64_detect_cpu_features\")(movz 21 64 1)(movz 23 0 0)(movz 22 1 0)(lbl\".La_m4a_arg_lp\")(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 1)(cmp-i 0 45)(bcond\"eq\"\".La_m4a_arg_dd\")(cmp-i 0 115)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_dd\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_dn\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_sbworker\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_m4a_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"rt_opt_sbworker\")(str-x 16 17 0)(b\".La_m4a_arg_nx\")(lbl\".La_m4a_chk_gcsz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_sz\")(add-i 22 22 1)(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)")
}

/// Part 2 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), continuing into: Allocate 131072B TC via mmap (syscall 222 on Linux AArch64).
// local
fn xa_be_a64_tramp_start_ir_p2() -> Val {
    xa_std_parse_lisp("(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(movz 4 16384 1)(lbl\".La_m4a_num_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 48)(bcond\"lt\"\".La_m4a_num_dn\")(cmp-i 2 57)(bcond\"gt\"\".La_m4a_num_dn\")(cmp-i 1 18)(bcond\"lt\"\".La_m4a_num_dig\")(mov-rr 0 4)(b\".La_m4a_num_nx\")(lbl\".La_m4a_num_dig\")(sub-i 2 2 48)(mul 0 0 3)(add-r 0 0 2)(cmp-r 0 4)(bcond\"le\"\".La_m4a_num_nx\")(mov-rr 0 4)(lbl\".La_m4a_num_nx\")(add-i 1 1 1)(b\".La_m4a_num_lp\")(lbl\".La_m4a_num_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_m4a_arg_nx\")(movz 3 1 1)(cmp-r 0 3)(bcond\"cs\"\".La_m4a_num_ok\")(mov-rr 0 3)(lbl\".La_m4a_num_ok\")(add-i 0 0 4095)(and-bm 21 0 52 51)(movz 23 1 0)(lbl\".La_m4a_arg_nx\")(add-i 22 22 1)(b\".La_m4a_arg_lp\")(lbl\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 2 1)(movz 2 3 0)(movz 3 34 0)(movn 4 0 0)(movz 5 0 0)(movz 8 222 0)(svc 0)(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(mov-rr 28 0)(str-x 28 28 0)(msr-tpidr 28)(add-i12 16 28 15)(movz 17 7 0)(str-x 17 16 4040)(mov-rr 0 21)(bl\"rt_w1s_init_heap\")(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(add-r 1 0 21)(str-x 0 28 16)(str-x 1 28 24)(str-x 21 28 32)(mov-rr 27 0)(mov-rr 26 1)(cmp-i 23 0)(bcond\"eq\"\".La_m4a_semi_ok\")(adr-lbl 16\"rt_semi_size\")(str-x 21 16 0)(lbl\".La_m4a_semi_ok\")(mov-rr 0 31)(sub-i12 0 0 1536)(str-x 0 28 504)(adr-lbl 0\"rt_str_empty\")(add-i 0 0 2)(adr-lbl 16\"rt_val_empty_str\")(str-x 0 16 0)(movz 29 0 0)(movz 30 0 0)(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(movz 16 4 0)(stur-x 16 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(stur-x 16 29 -24)(stur-x 16 29 -32)(stur-x 16 29 -40)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)")
}

/// Initialize telemetry, the top-level program and argv, then look up the custom CLI entry.
// local
fn xa_be_a64_tramp_start_ir_p3_opts(cli_main_p: Val, dd_p: Val) -> Val {
    xa_append_fast(
        vec![
            vec![sym("bl"), "rt_sigaction_ign_pipe"],
            vec![sym("bl"), "rt_init_main_stk"],
            vec![sym("bl"), "rt_cli_env_telemetry"],
            vec![sym("tbz"), 0, 0, ".La_env_nogc"],
            vec![sym("movz"), 16, 1, 0],
            vec![sym("adr-lbl"), 17, "a64_opt_gcstats"],
            vec![sym("str-x"), 16, 17, 0],
            vec![sym("lbl"), ".La_env_nogc"],
            vec![sym("tbz"), 0, 1, ".La_env_noprof"],
            vec![sym("movz"), 16, 1, 0],
            vec![sym("adr-lbl"), 17, "a64_opt_profile"],
            vec![sym("str-x"), 16, 17, 0],
            vec![sym("adr-lbl"), 17, "a64_opt_profjson"],
            vec![sym("str-x"), 16, 17, 0],
            vec![sym("lbl"), ".La_env_noprof"],
            vec![sym("adr-lbl"), 0, "a64_str_t_raw"],
            vec![sym("movz"), 1, 1, 0],
            vec![sym("bl"), "rt_intern_buf"],
            vec![sym("adr-lbl"), 16, "rt_val_t"],
            vec![sym("str-x"), 0, 16, 0]
        ],
        xa_append_fast(
            if al_truthy(&(dd_p)) {
                vec![
                    vec![sym("movz"), 23, 1, 0],
                    vec![sym("adr-lbl"), 16, "rt_cli_argc"],
                    vec![sym("ldr-x"), 24, 16, 0],
                    vec![sym("adr-lbl"), 16, "rt_cli_argv"],
                    vec![sym("ldr-x"), 25, 16, 0],
                    vec![sym("lbl"), ".La_cli_dd_find"],
                    vec![sym("cmp-r"), 23, 24],
                    vec![sym("bcond"), "ge", ".La_cli_dd_done"],
                    vec![sym("add-r-lsl"), 16, 25, 23, 3],
                    vec![sym("ldr-x"), 0, 16, 0],
                    vec![sym("cmp-i"), 0, 0],
                    vec![sym("bcond"), "eq", ".La_cli_dd_done"],
                    vec![sym("adr-lbl"), 1, "a64_fl_dashdash"],
                    vec![sym("bl"), "a64_cstr_eq"],
                    vec![sym("cmp-i"), 0, 0],
                    vec![sym("bcond"), "ne", ".La_cli_dd_found"],
                    vec![sym("add-i"), 23, 23, 1],
                    vec![sym("b"), ".La_cli_dd_find"],
                    vec![sym("lbl"), ".La_cli_dd_found"],
                    vec![sym("add-i"), 23, 23, 1],
                    vec![sym("sub-i"), 24, 24, 1],
                    vec![sym("lbl"), ".La_cli_dd_build"],
                    vec![sym("cmp-r"), 24, 23],
                    vec![sym("bcond"), "lt", ".La_cli_dd_done"],
                    vec![sym("add-r-lsl"), 16, 25, 24, 3],
                    vec![sym("ldr-x"), 0, 16, 0],
                    vec![sym("bl"), "rt_w1s_str_from_cstr"],
                    vec![sym("adr-lbl"), 16, "rt_user_cli_list"],
                    vec![sym("ldr-x"), 1, 16, 0],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("adr-lbl"), 16, "rt_user_cli_list"],
                    vec![sym("str-x"), 0, 16, 0],
                    vec![sym("sub-i"), 24, 24, 1],
                    vec![sym("b"), ".La_cli_dd_build"],
                    vec![sym("lbl"), ".La_cli_dd_done"]
                ]
            } else {
                None
            },
            vec![
                vec![sym("bl"), "xa_init_program"],
                vec![sym("bl"), "rt_freeze_const_globals"],
                vec![sym("adr-lbl"), 16, "rt_opt_sbworker"],
                vec![sym("ldr-x"), 16, 16, 0],
                vec![sym("cmp-i"), 16, 0],
                vec![sym("bcond"), "eq", ".La_cli_sbw_done"],
                vec![sym("bl"), "rt_sandbox_worker_main"],
                vec![sym("b"), ".La_cli_exit0"],
                vec![sym("lbl"), ".La_cli_sbw_done"],
                vec![sym("adr-lbl"), 0, "xa_exports_table"],
                vec![sym("adr-lbl"), 1, "a64_cstr_xa_cli_main"],
                vec![sym("bl"), "rt_find_export"],
                vec![sym("cmp-i"), 0, 0],
                vec![sym("bcond"), "eq", (if al_truthy(&(cli_main_p)) { ".La_cli_exit0" } else { ".La_cli_nocli" })],
                vec![sym("movz"), 1, 0, 0],
                vec![sym("mov-rr"), 2, 31],
                vec![sym("bl"), "rt_call_clo"],
                vec![sym("mov-rr"), 25, 0],
                vec![sym("b"), ".La_cli_after_call"]
            ]
        )
    )
}

/// Without a custom CLI, validate and scan the native runtime options.
// local
fn xa_be_a64_tramp_start_cli_scan_ir() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_nocli\")(bl\"rt_cli_validate_flags\")(movz 23 1 0)(adr-lbl 16\"rt_cli_argc\")(ldr-x 24 16 0)(adr-lbl 16\"rt_cli_argv\")(ldr-x 25 16 0)(lbl\".La_cli_fl_lp\")(cmp-r 23 24)(bcond\"ge\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_dn\")(adr-lbl 1\"a64_fl_dashdash\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_gcstats\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"a64_opt_gcstats\")(str-x 16 17 0)(b\".La_cli_fl_nx\")")
}

/// Part 4 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --gc-size / --gc-thresh / -s (skip value).
// local
fn xa_be_a64_tramp_start_ir_p4() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_chk_gcsz\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_cli_chk_raw\")(ldr-b 0 9 1)(cmp-i 0 115)(bcond\"ne\"\".La_cli_chk_gcsz2\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_cli_skip_val\")(b\".La_cli_chk_raw\")(lbl\".La_cli_chk_gcsz2\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_skip_val\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_raw\")(lbl\".La_cli_skip_val\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_raw\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_raw\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_call\")(movz 16 1 0)(adr-lbl 17\"a64_opt_raw\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_call\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_call\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_arg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_call_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_arg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_arg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_iarg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_iarg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_intarg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_args\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_string_to_number\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")")
}

/// Part 5 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --args.
// local
fn xa_be_a64_tramp_start_ir_p5() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_chk_args\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_args\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_bench\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_parse_lisp\")(bl\"rt_cli_args_list\")(stur-x 0 29 -32)(lbl\".La_cli_args_lp\")(ldur-x 0 29 -32)(and-bm 16 0 0 2)(cmp-i 16 1)(bcond\"ne\"\".La_cli_fl_nx\")(bl\"rt_b_car\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(ldur-x 0 29 -32)(bl\"rt_b_cdr\")(stur-x 0 29 -32)(b\".La_cli_args_lp\")(lbl\".La_cli_chk_bench\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_bench\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(lbl\".La_cli_bn_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 0)(bcond\"eq\"\".La_cli_bn_dn\")(sub-i 2 2 48)(cmp-i 2 9)(bcond\"hi\"\".La_cli_bad\")(mul 0 0 3)(add-r 0 0 2)(add-i 1 1 1)(cmp-i 1 18)(bcond\"hi\"\".La_cli_bad\")(b\".La_cli_bn_lp\")(lbl\".La_cli_bn_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_cli_bad\")(adr-lbl 16\"a64_opt_bench\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_do_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg2\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnfilearg\")(lbl\".La_cli_do_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_alnfilearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnfilearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnmanifest\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")")
}

/// Part 6 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --aln-manifest.
// local
fn xa_be_a64_tramp_start_ir_p6() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_chk_alnmanifest\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnmanifest\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_out\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_manifest\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_out\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_out\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelf\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_out_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelf\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelf\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelfhex\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelfhex\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelfhex\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_jitaln\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_jitaln\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_jitaln\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_prof\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_jit_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_prof\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_profj\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_profj\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profjson\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_fmtprog\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(adr-lbl 17\"a64_opt_profjson\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_fmtprog\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_fmtprog\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_compd\")(movz 16 1 0)(adr-lbl 17\"a64_opt_fmtprog\")(str-x 16 17 0)(b\".La_cli_fl_nx\")")
}

/// Part 7 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --compile-daemon.
// local
fn xa_be_a64_tramp_start_ir_p7() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_chk_compd\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_compd\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rinit\")(movz 16 1 0)(adr-lbl 17\"a64_opt_compd\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rinit\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rinit\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rstep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rinit\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rstep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rstep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rreply\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rstep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rreply\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rreply\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_tsep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rreply\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_tsep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_tsep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_sfile\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_tsep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_sfile\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_sfile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_nx\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_sfile\")(str-x 0 16 0)(lbl\".La_cli_fl_nx\")(add-i 23 23 1)(b\".La_cli_fl_lp\")(lbl\".La_cli_fl_dn\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 0 16 0)(bl\"rt_b_reverse\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(movz 25 7 0)(adr-lbl 16\"a64_opt_compd\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dorepl\")(bl\"rt_cli_run_comp_daemon\")(b\".La_cli_after_call\")")
}

/// Part 8 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Dispatch --repl-init if specified.
// local
fn xa_be_a64_tramp_start_ir_p8() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_chk_dorepl\")(adr-lbl 16\"a64_opt_rinit\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_rstep\")(ldr-x 1 16 0)(adr-lbl 16\"a64_opt_rreply\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_tsep\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_sfile\")(ldr-x 4 16 0)(adr-lbl 16\"a64_opt_raw\")(ldr-x 5 16 0)(bl\"rt_cli_run_repl\")(b\".La_cli_after_call\")(lbl\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_jit_cstr\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_docall\")(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 2 16 0)(bl\"rt_w2s_jit_cli_exec\")(stur-x 0 29 -24)(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(b\".La_cli_print_res\")(lbl\".La_cli_chk_docall\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(adr-lbl 0\"xa_exports_table\")(bl\"rt_find_export\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_bad_call\")(stur-x 0 29 -16)(adr-lbl 16\"a64_opt_bench\")(ldr-x 23 16 0)(cmp-i 23 0)(bcond\"gt\"\".La_cli_have_it\")(movz 23 1 0)(lbl\".La_cli_have_it\")(mov-rr 24 23)(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_blp\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t0\")(movz 8 113 0)(svc 0)(lbl\".La_cli_blp\")(ldur-x 0 29 -16)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_apply_list\")(stur-x 0 29 -24)(sub-i 23 23 1)(cmp-i 23 0)(bcond\"gt\"\".La_cli_blp\")(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_print_res\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t1\")(movz 8 113 0)(svc 0)(adr-lbl 16\"a64_bench_t0\")(adr-lbl 17\"a64_bench_t1\")(ldr-x 0 17 0)(ldr-x 1 16 0)(sub-r 0 0 1)(movz 2 51712 0)(movk 2 15258 1)(mul 0 0 2)(ldr-x 1 17 8)(ldr-x 2 16 8)(sub-r 1 1 2)(add-r 0 0 1)(movz 2 1000 0)(mul 1 24 2)(udiv 0 0 1)(udiv 23 0 2)(msub 24 23 2 0)(movz 0 2 0)(adr-lbl 1\"a64_msg_bench_pfx\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 23)(movz 2 1 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_dot\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 24)(movz 2 3 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")")
}

/// Emit/print the generic call result, clean up any JIT buffer, then emit the common epilogue.
// local
fn xa_be_a64_tramp_start_ir_p9() -> Val {
    xa_append_fast(xa_be_a64_tramp_start_result_ir(), xa_be_a64_tramp_start_exit_ir())
}

/// Emit the generic dispatcher's result and release any CLI-owned JIT buffer.
// local
fn xa_be_a64_tramp_start_result_ir() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_print_res\")(ldur-x 0 29 -24)(adr-lbl 16\"a64_opt_fmtprog\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_use_raw\")(movz 1 2 0)(b\".La_cli_raw_ok\")(lbl\".La_cli_use_raw\")(adr-lbl 16\"a64_opt_raw\")(ldr-x 1 16 0)(lbl\".La_cli_raw_ok\")(adr-lbl 16\"a64_opt_out_cstr\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(ldr-x 4 16 0)(bl\"rt_cli_emit_result\")(bl\"rt_w2s_jit_cli_cleanup\")")
}

/// Share profile/GC reports, process exit, and startup failure handling across CLI layouts.
// local
fn xa_be_a64_tramp_start_exit_ir() -> Val {
    xa_std_parse_lisp("(lbl\".La_cli_after_call\")(adr-lbl 16\"a64_opt_profile\")(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_profjson\")(ldr-x 1 16 0)(orr-r 16 0 1)(cmp-i 16 0)(bcond\"eq\"\".La_cli_chk_gcst\")(mov-rr 0 1)(bl\"rt_print_profile\")(lbl\".La_cli_chk_gcst\")(adr-lbl 16\"a64_opt_gcstats\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_exit_ret\")(ldr-x 19 28 144)(ldr-x 2 28 152)(add-r 19 19 2)(adr-lbl 1\"a64_msg_gccoll_pfx\")(bl\"a64_gc_kv\")(ldr-x 19 28 144)(adr-lbl 1\"a64_msg_gc_minor\")(bl\"a64_gc_kv\")(ldr-x 19 28 152)(adr-lbl 1\"a64_msg_gc_major\")(bl\"a64_gc_kv\")(ldr-x 19 28 160)(ldr-x 2 28 16)(sub-r 3 27 2)(add-r 19 19 3)(adr-lbl 1\"a64_msg_gc_alloc\")(bl\"a64_gc_kv\")(ldr-x 19 28 168)(adr-lbl 1\"a64_msg_gc_live\")(bl\"a64_gc_kv\")(adr-lbl 16\"rt_weak_swept\")(ldr-x 19 16 0)(adr-lbl 1\"a64_msg_gc_wswept\")(bl\"a64_gc_kv\")(movz 20 4432 0)(movk 20 1 1)(add-r 20 28 20)(ldr-x 19 20 0)(adr-lbl 1\"a64_msg_gc_tpeak\")(bl\"a64_gc_kv\")(ldr-x 19 20 8)(adr-lbl 1\"a64_msg_gc_plos\")(bl\"a64_gc_kv\")(ldr-x 19 20 16)(adr-lbl 1\"a64_msg_gc_apeak\")(bl\"a64_gc_kv\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")(lbl\".La_cli_exit_ret\")(and-bm 16 25 0 2)(cmp-i 16 0)(bcond\"ne\"\".La_cli_exit0\")(movz 16 3 0)(asrv 0 25 16)(movz 8 94 0)(svc 0)(lbl\".La_cli_exit0\")(movz 0 0 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad_call\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_call\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_cli\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(movz 8 94 0)(svc 0)(lbl\".La_m4a_oom\")(movz 0 2 0)(adr-lbl 1\"a64_msg_init_oom\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)")
}

/// Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
/// `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
pub fn xa_be_a64_tramp_core_ir() -> Val {
    xa_append_fast(
        xa_be_a64_tramp_core_ir_p1(),
        xa_append_fast(
            xa_be_a64_tramp_core_ir_p2(),
            xa_append_fast(
                xa_be_a64_tramp_core_ir_p3(),
                xa_append_fast(xa_be_a64_tramp_core_ir_p4(), xa_be_a64_tramp_core_ir_p5())
            )
        )
    )
}

/// Part 1 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: GC entrypoint (counted N=4 frame saving x19..x22).
// local
fn xa_be_a64_tramp_core_ir_p1() -> Val {
    vec![
        vec![sym("lbl"), "rt_gc_entry"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 48],
        vec![sym("movz"), 16, 4, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("stur-x"), 22, 29, -40],
        vec![sym("bl"), "rt_gc_run"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldp-off"), 22, 21, 29, -5],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_call_clo"],
        vec![sym("and-bm"), 16, 0, 0, 2],
        vec![sym("cmp-i"), 16, 4],
        vec![sym("bcond"), "ne", "rt_err_notfn"],
        vec![sym("ldur-x"), 10, 0, 4],
        vec![sym("ldur-x"), 11, 0, 12],
        vec![sym("cmn-i"), 11, 1],
        vec![sym("bcond"), "ne", ".La_cclo_fixed"],
        vec![sym("mov-rr"), 9, 0],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("mov-rr"), 1, 2],
        vec![sym("br"), 10],
        vec![sym("lbl"), ".La_cclo_fixed"],
        vec![sym("cmp-r"), 1, 11],
        vec![sym("bcond"), "ne", "rt_err_arity_clo"],
        vec![sym("mov-rr"), 9, 0],
        vec![sym("cmp-i"), 1, 8],
        vec![sym("bcond"), "le", ".La_cclo_regs"],
        vec![sym("sub-i"), 12, 1, 8],
        vec![sym("cmp-i"), 12, 1024],
        vec![sym("bcond"), "hi", "rt_err_arity"],
        vec![sym("str-x"), 12, 28, 200],
        vec![sym("add-i"), 13, 28, 512],
        vec![sym("add-i"), 14, 2, 64],
        vec![sym("movz"), 15, 0, 0],
        vec![sym("lbl"), ".La_cclo_xloop"],
        vec![sym("cmp-r"), 15, 12],
        vec![sym("bcond"), "cs", ".La_cclo_regs"],
        vec![sym("add-r-lsl"), 16, 14, 15, 3],
        vec![sym("ldr-x"), 17, 16, 0],
        vec![sym("add-r-lsl"), 16, 13, 15, 3],
        vec![sym("str-x"), 17, 16, 0],
        vec![sym("add-i"), 15, 15, 1],
        vec![sym("b"), ".La_cclo_xloop"],
        vec![sym("lbl"), ".La_cclo_regs"],
        vec![sym("mov-rr"), 12, 2],
        vec![sym("mov-rr"), 13, 1],
        vec![sym("cmp-i"), 13, 1],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 0, 12, 0],
        vec![sym("cmp-i"), 13, 2],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 1, 12, 8],
        vec![sym("cmp-i"), 13, 3],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 2, 12, 16],
        vec![sym("cmp-i"), 13, 4],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 3, 12, 24],
        vec![sym("cmp-i"), 13, 5],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 4, 12, 32],
        vec![sym("cmp-i"), 13, 6],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 5, 12, 40],
        vec![sym("cmp-i"), 13, 7],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 6, 12, 48],
        vec![sym("cmp-i"), 13, 8],
        vec![sym("bcond"), "lt", ".La_cclo_go"],
        vec![sym("ldr-x"), 7, 12, 56],
        vec![sym("lbl"), ".La_cclo_go"],
        vec![sym("br"), 10],
        vec![sym("lbl"), "rt_tail_guard"],
        vec![sym("adr-lbl"), 12, "rt_tail_guard_ret"],
        vec![sym("cmp-r"), 30, 12],
        vec![sym("bcond"), "ne", ".La_tg_push_new"],
        vec![sym("cbz"), 11, ".La_tg_go"],
        vec![sym("cmp-i"), 11, 1],
        vec![sym("bcond"), "ne", ".La_tg_upd_b"],
        vec![sym("ldur-x"), 14, 29, -16],
        vec![sym("movz"), 15, 65532, 0],
        vec![sym("movk"), 15, 255, 1],
        vec![sym("and-r"), 13, 14, 15],
        vec![sym("ubfm"), 13, 13, 39, 38],
        vec![sym("ubfm"), 14, 14, 24, 63],
        vec![sym("ubfm"), 14, 14, 40, 39],
        vec![sym("orr-r"), 14, 14, 13],
        vec![sym("movz"), 15, 256, 1],
        vec![sym("orr-r"), 14, 14, 15],
        vec![sym("stur-x"), 14, 29, -16],
        vec![sym("b"), ".La_tg_go"],
        vec![sym("lbl"), ".La_tg_upd_b"]
    ]
}

/// Part 2 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: code in 2..23: set bit `code` in mask_B.
// local
fn xa_be_a64_tramp_core_ir_p2() -> Val {
    xa_std_parse_lisp("(movz 13 1 0)(lslv 13 13 11)(ldur-x 14 29 -16)(orr-r 14 14 13)(stur-x 14 29 -16)(lbl\".La_tg_go\")(br 10)(lbl\".La_tg_push_new\")(cbz 11\".La_tg_push\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_init_b\")(movz 11 256 1)(b\".La_tg_push\")(lbl\".La_tg_init_b\")(movz 13 1 0)(lslv 11 13 11)(lbl\".La_tg_push\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 16)(movz 16 0 0)(stur-x 16 29 -8)(stur-x 11 29 -16)(blr 10)(lbl\"rt_tail_guard_ret\")(ldur-x 14 29 -16)(movz 15 65532 0)(movk 15 255 1)(and-r 12 14 15)(movz 11 0 0)(lbl\".La_tg_p1_lp\")(cbz 12\".La_tg_p2\")(tbz 12 0\".La_tg_p1_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p1_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p1_lp\")(lbl\".La_tg_p2\")(tbz 14 24\".La_tg_p3\")(movz 11 1 0)(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3\")(ubfm 12 14 25 63)(movz 11 0 0)(lbl\".La_tg_p3_lp\")(cbz 12\".La_tg_done\")(tbz 12 0\".La_tg_p3_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p3_lp\")(lbl\".La_tg_done\")(str-x 31 28 224)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_tail_guard_chk\")(str-x 31 28 224)(cbz 11\".La_tg_ok\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_c6\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(b\"rt_err_i64_val\")(lbl\".La_tg_c6\")(cmp-i 11 6)(bcond\"ne\"\".La_tg_c17\")(cmp-i 0 7)(bcond\"eq\"\".La_tg_ok\")(and-bm 17 0 0 2)(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c17\")(cmp-i 11 17)(bcond\"ne\"\".La_tg_c7\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c7\")(cmp-i 11 7)(bcond\"ne\"\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 104)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 11 3)(bcond\"ne\"\".La_tg_t4\")(cmp-i 17 2)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t4\")(cmp-i 11 4)(bcond\"ne\"\".La_tg_t5\")(cmp-i 17 3)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t5\")(cmp-i 11 5)(bcond\"ne\"\".La_tg_t9\")")
}

/// Part 3 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), continuing into: Vector closure trampoline: rt_call_clo_vec(x0=clo, x1=args_vec) -> x0...
// local
fn xa_be_a64_tramp_core_ir_p3() -> Val {
    xa_std_parse_lisp("(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t9\")(cmp-i 11 9)(bcond\"ne\"\".La_tg_t18\")(cmp-i 17 4)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t18\")(cmp-i 11 18)(bcond\"ne\"\".La_tg_sub\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_sub\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 11 2)(bcond\"ne\"\".La_tg_s8\")(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s8\")(cmp-i 11 8)(bcond\"ne\"\".La_tg_s10\")(cmp-i 17 168)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s10\")(cmp-i 11 10)(bcond\"ne\"\".La_tg_s11\")(cmp-i 17 200)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s11\")(cmp-i 11 11)(bcond\"ne\"\".La_tg_s12\")(cmp-i 17 72)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s12\")(cmp-i 11 12)(bcond\"ne\"\".La_tg_s13\")(cmp-i 17 136)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s13\")(cmp-i 11 13)(bcond\"ne\"\".La_tg_s14\")(cmp-i 17 56)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s14\")(cmp-i 11 14)(bcond\"ne\"\".La_tg_s15\")(cmp-i 17 88)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s15\")(cmp-i 11 15)(bcond\"ne\"\".La_tg_s16\")(cmp-i 17 184)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s16\")(cmp-i 11 16)(bcond\"ne\"\".La_tg_s19\")(cmp-i 17 248)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s19\")(cmp-i 11 19)(bcond\"ne\"\".La_tg_s20\")(cmp-i 17 176)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s20\")(cmp-i 11 20)(bcond\"ne\"\".La_tg_s21\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s21\")(cmp-i 11 21)(bcond\"ne\"\".La_tg_s22\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s22\")(cmp-i 11 22)(bcond\"ne\"\".La_tg_s23\")(cmp-i 17 64)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s23\")(cmp-i 11 23)(bcond\"ne\"\"rt_err_type\")(cmp-i 17 96)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_ok\")(ret)(lbl\"rt_call_clo_vec\")(and-bm 16 0 0 2)(cmp-i 16 4)(bcond\"ne\"\"rt_err_notfn\")(and-bm 16 1 0 2)(cmp-i 16 5)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 16 1 -5)(and-bm 16 16 61 4)(cmp-i 16 104)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 10 0 4)(ldur-x 11 0 12)(ldur-x 12 1 3)(add-i 13 1 11)(cmp-i 12 1032)(bcond\"hi\"\"rt_err_arity\")(cmn-i 11 1)(bcond\"eq\"\".La_ccv_var\")")
}

/// Part 4 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: Fixed-arity tail-jump path.
// local
fn xa_be_a64_tramp_core_ir_p4() -> Val {
    xa_std_parse_lisp("(cmp-r 12 11)(bcond\"ne\"\".La_ccv_arerr\")(mov-rr 9 0)(cmp-i 12 8)(bcond\"le\"\".La_ccv_regs\")(sub-i 14 12 8)(str-x 14 28 200)(add-i 15 28 512)(add-i 16 13 64)(movz 17 0 0)(lbl\".La_ccv_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_ccv_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_ccv_xlp\")(lbl\".La_ccv_regs\")(cmp-i 12 1)(bcond\"lt\"\".La_ccv_go\")(ldr-x 0 13 0)(cmp-i 12 2)(bcond\"lt\"\".La_ccv_go\")(ldr-x 1 13 8)(cmp-i 12 3)(bcond\"lt\"\".La_ccv_go\")(ldr-x 2 13 16)(cmp-i 12 4)(bcond\"lt\"\".La_ccv_go\")(ldr-x 3 13 24)(cmp-i 12 5)(bcond\"lt\"\".La_ccv_go\")(ldr-x 4 13 32)(cmp-i 12 6)(bcond\"lt\"\".La_ccv_go\")(ldr-x 5 13 40)(cmp-i 12 7)(bcond\"lt\"\".La_ccv_go\")(ldr-x 6 13 48)(cmp-i 12 8)(bcond\"lt\"\".La_ccv_go\")(ldr-x 7 13 56)(lbl\".La_ccv_go\")(br 10)(lbl\".La_ccv_arerr\")(mov-rr 1 12)(b\"rt_err_arity_clo\")(lbl\".La_ccv_var\")(orr-bm 14 12 0 0)(add-i 15 14 1)(movz 16 3 0)(lslv 15 15 16)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"eq\"\".La_ccv_stk_ok\")(add-i 16 16 16)(add-r 16 16 15)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(lbl\".La_ccv_stk_ok\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-ext 31 31 15)(stur-x 14 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(movz 15 0 0)(lbl\".La_ccv_vlp\")(cmp-r 15 12)(bcond\"cs\"\".La_ccv_vcall\")(add-r-lsl 16 13 15 3)(ldr-x 17 16 0)(movz 16 3 0)(lslv 16 15 16)(add-ext 16 31 16)(str-x 17 16 0)(add-i 15 15 1)(b\".La_ccv_vlp\")(lbl\".La_ccv_vcall\")(mov-rr 9 0)(mov-rr 0 12)(mov-rr 1 31)(blr 10)(ldr-x 16 28 224)(cmp-r 16 29)(bcond\"ne\"\".La_ccv_nomv\")(ldr-x 16 29 0)(str-x 16 28 224)(lbl\".La_ccv_nomv\")(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_clone_thread\")(and-bm 2 2 60 59)(sub-i 9 2 32)(str-x 0 9 0)(str-x 1 9 8)(str-x 3 9 16)(str-x 31 9 24)")
}

/// Part 5 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: clone(CLONE_VM|CLONE_FS|CLONE_FILES|CLONE_SIGHAND|CLONE_THREAD|CLONE_...
// local
fn xa_be_a64_tramp_core_ir_p5() -> Val {
    xa_std_parse_lisp("(movz 0 3840 0)(movk 0 5 1)(mov-rr 1 9)(movz 2 0 0)(movz 3 0 0)(movz 4 0 0)(movz 8 220 0)(svc 0)(cmp-i 0 0)(bcond\"eq\"\".La_clone_child\")(ret)(lbl\".La_clone_child\")(ldr-x 9 31 0)(ldr-x 0 31 8)(ldr-x 28 31 16)(add-i 31 31 32)(msr-tpidr 28)(str-x 28 28 0)(movz 29 0 0)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)(ldr-x 27 28 16)(ldr-x 26 28 24)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"ne\"\".La_clone_sg_ok\")(sub-i12 16 31 64)(str-x 16 28 504)(lbl\".La_clone_sg_ok\")(blr 9)(movz 0 0 0)(movz 8 93 0)(svc 0)")
}

/// Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
/// `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
pub fn xa_be_a64_tramp_try_ir() -> Val {
    xa_be_a64_tramp_try_ir_opts(None)
}

/// Emit the AArch64 try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
/// (ffi-cleanup-top) at try entry in the free frame slot [x29-248] and, when the try catches a trap, unwinds the
/// c-str buffers marshaled inside the thunk back to that saved top (static builds keep the plain trampoline).
pub fn xa_be_a64_tramp_try_ir_opts(ffi_p: Val) -> Val {
    xa_append_fast(
        xa_be_a64_tramp_try_ir_a(),
        xa_append_fast(
            if al_truthy(&(ffi_p)) {
                vec![
                    vec![sym("add-i12"), 16, 28, 17],
                    vec![sym("ldr-x"), 16, 16, 432],
                    vec![sym("stur-x"), 16, 29, -248]
                ]
            } else {
                None
            },
            xa_append_fast(
                xa_be_a64_tramp_try_ir_b(),
                xa_append_fast(
                    (if al_truthy(&(ffi_p)) { xa_be_a64_tramp_try_ffi_unwind() } else { None }),
                    xa_be_a64_tramp_try_ir_c()
                )
            )
        )
    )
}

/// On a caught trap, unwind the c-str cleanup list (TC[70064]) back to the top saved at try entry.
pub fn xa_be_a64_tramp_try_ffi_unwind() -> Val {
    vec![
        vec![sym("add-i12"), 16, 28, 17],
        vec![sym("ldr-x"), 16, 16, 432],
        vec![sym("ldur-x"), 0, 29, -248],
        vec![sym("cmp-r"), 16, 0],
        vec![sym("bcond"), "eq", ".La_try_noffi"],
        vec![sym("bl"), "rt_ffi_cleanup_unwind"],
        vec![sym("lbl"), ".La_try_noffi"]
    ]
}

/// Try trampoline segment A: rt_b_xa_try entry, frame setup, and the callee-saved register and TC state saves.
pub fn xa_be_a64_tramp_try_ir_a() -> Val {
    vec![
        vec![sym("lbl"), "rt_b_xa_try"],
        vec![sym("ldr-x"), 16, 28, 320],
        vec![sym("cmp-i"), 16, 0],
        vec![sym("bcond"), "eq", ".La_try_mok"],
        vec![sym("cmp-i"), 16, 3],
        vec![sym("bcond"), "ne", ".La_try_nested_err"],
        vec![sym("lbl"), ".La_try_mok"],
        vec![sym("and-bm"), 16, 0, 0, 2],
        vec![sym("cmp-i"), 16, 4],
        vec![sym("bcond"), "ne", ".La_try_notfn"],
        vec![sym("ldr-x"), 16, 28, 504],
        vec![sym("cmp-sp"), 31, 16],
        vec![sym("bcond"), "ls", "rt_sb_stack_err"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 320],
        vec![sym("movz"), 16, 6, 0],
        vec![sym("stur-x"), 16, 29, -8],
        vec![sym("stur-x"), 19, 29, -16],
        vec![sym("stur-x"), 20, 29, -24],
        vec![sym("stur-x"), 21, 29, -32],
        vec![sym("stur-x"), 22, 29, -40],
        vec![sym("stur-x"), 0, 29, -48],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -56],
        vec![sym("stur-x"), 23, 29, -64],
        vec![sym("stur-x"), 24, 29, -72],
        vec![sym("stur-x"), 25, 29, -80],
        vec![sym("stur-d"), 8, 29, -88],
        vec![sym("stur-d"), 9, 29, -96],
        vec![sym("stur-d"), 10, 29, -104],
        vec![sym("stur-d"), 11, 29, -112],
        vec![sym("stur-d"), 12, 29, -120],
        vec![sym("stur-d"), 13, 29, -128],
        vec![sym("stur-d"), 14, 29, -136],
        vec![sym("stur-d"), 15, 29, -144],
        vec![sym("ldr-x"), 16, 28, 320],
        vec![sym("stur-x"), 16, 29, -152],
        vec![sym("ldr-x"), 16, 28, 344],
        vec![sym("stur-x"), 16, 29, -160],
        vec![sym("ldr-x"), 16, 28, 352],
        vec![sym("stur-x"), 16, 29, -168],
        vec![sym("ldr-x"), 16, 28, 360],
        vec![sym("stur-x"), 16, 29, -176],
        vec![sym("ldr-x"), 16, 28, 376],
        vec![sym("stur-x"), 16, 29, -184],
        vec![sym("ldr-x"), 16, 28, 384],
        vec![sym("stur-x"), 16, 29, -192],
        vec![sym("ldr-x"), 16, 28, 392],
        vec![sym("stur-x"), 16, 29, -200],
        vec![sym("ldr-x"), 16, 28, 208],
        vec![sym("stur-x"), 16, 29, -208],
        vec![sym("ldr-x"), 16, 28, 224],
        vec![sym("stur-x"), 16, 29, -216],
        vec![sym("ldr-x"), 16, 28, 504],
        vec![sym("stur-x"), 16, 29, -224],
        vec![sym("ldr-x"), 16, 28, 496],
        vec![sym("stur-x"), 16, 29, -240],
        vec![sym("add-i12"), 17, 28, 15],
        vec![sym("ldr-x"), 16, 17, 4056],
        vec![sym("stur-x"), 16, 29, -232]
    ]
}

/// Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
/// rt_try_catch TC restore.
pub fn xa_be_a64_tramp_try_ir_b() -> Val {
    xa_append_fast(xa_be_a64_tramp_try_ir_b_p1(), xa_be_a64_tramp_try_ir_b_p2())
}

/// Part 1 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), continuing into: Install catch barrier record on [x28+208] BEFORE publishing new unwin...
// local
fn xa_be_a64_tramp_try_ir_b_p1() -> Val {
    xa_std_parse_lisp("(ldr-x 16 17 1960)(str-x 16 31 0)(ldr-x 16 17 4088)(str-x 16 31 8)(ldr-x 16 17 1968)(str-x 16 31 24)(add-i12 17 28 17)(ldr-x 16 17 64)(str-x 16 31 16)(ldr-x 16 17 24)(str-x 16 31 32)(ldr-x 16 17 32)(str-x 16 31 40)(ldr-x 16 17 40)(str-x 16 31 48)(ldr-x 16 17 48)(str-x 16 31 56)(ldr-x 16 17 56)(str-x 16 31 64)(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_try_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_try_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_try_cb_push\")(lbl\".La_try_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_try_cb_push\")(lbl\".La_try_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_try_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_try_catch\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(add-i12 17 28 17)(str-x 31 17 24)(str-x 31 17 32)(str-x 31 17 40)(str-x 31 17 48)(str-x 31 17 56)(str-x 31 17 64)(ldr-x 16 28 400)(add-i12 17 28 15)(str-x 16 17 1968)(sub-i12 16 31 256)(mov-rr 17 31)(cmp-r 16 17)(bcond\"cc\"\".La_try_nw\")(movz 16 0 0)(lbl\".La_try_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_try_fok\")(cmp-r 16 17)(bcond\"cs\"\".La_try_fok\")(mov-rr 16 17)(lbl\".La_try_fok\")(str-x 16 28 504)(movz 16 3 0)(str-x 16 28 320)(ldur-x 0 29 -48)(movz 1 0 0)(mov-rr 2 31)(bl\"rt_call_clo\")")
}

/// Part 2 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), starting at: Normal return.
// local
fn xa_be_a64_tramp_try_ir_b_p2() -> Val {
    vec![
        vec![sym("stur-x"), 0, 29, -48],
        vec![sym("ldur-x"), 16, 29, -152],
        vec![sym("str-x"), 16, 28, 320],
        vec![sym("ldur-x"), 16, 29, -160],
        vec![sym("str-x"), 16, 28, 344],
        vec![sym("ldur-x"), 16, 29, -168],
        vec![sym("str-x"), 16, 28, 352],
        vec![sym("ldur-x"), 16, 29, -176],
        vec![sym("str-x"), 16, 28, 360],
        vec![sym("ldur-x"), 16, 29, -184],
        vec![sym("str-x"), 16, 28, 376],
        vec![sym("ldur-x"), 16, 29, -192],
        vec![sym("str-x"), 16, 28, 384],
        vec![sym("ldur-x"), 16, 29, -200],
        vec![sym("str-x"), 16, 28, 392],
        vec![sym("ldur-x"), 16, 29, -208],
        vec![sym("str-x"), 16, 28, 208],
        vec![sym("ldur-x"), 16, 29, -216],
        vec![sym("str-x"), 16, 28, 224],
        vec![sym("ldur-x"), 16, 29, -224],
        vec![sym("str-x"), 16, 28, 504],
        vec![sym("ldur-x"), 16, 29, -240],
        vec![sym("str-x"), 16, 28, 496],
        vec![sym("add-i12"), 17, 28, 15],
        vec![sym("ldr-x"), 16, 31, 0],
        vec![sym("str-x"), 16, 17, 1960],
        vec![sym("ldr-x"), 16, 31, 8],
        vec![sym("str-x"), 16, 17, 4088],
        vec![sym("ldr-x"), 16, 31, 24],
        vec![sym("str-x"), 16, 17, 1968],
        vec![sym("add-i12"), 17, 28, 17],
        vec![sym("ldr-x"), 16, 31, 16],
        vec![sym("str-x"), 16, 17, 64],
        vec![sym("ldr-x"), 16, 31, 32],
        vec![sym("str-x"), 16, 17, 24],
        vec![sym("ldr-x"), 16, 31, 40],
        vec![sym("str-x"), 16, 17, 32],
        vec![sym("ldr-x"), 16, 31, 48],
        vec![sym("str-x"), 16, 17, 40],
        vec![sym("ldr-x"), 16, 31, 56],
        vec![sym("str-x"), 16, 17, 48],
        vec![sym("ldr-x"), 16, 31, 64],
        vec![sym("str-x"), 16, 17, 56],
        vec![sym("str-x"), 31, 28, 200],
        vec![sym("adr-lbl"), 0, "a64_str_ok_raw"],
        vec![sym("movz"), 1, 2, 0],
        vec![sym("bl"), "rt_intern_buf"],
        vec![sym("stur-x"), 0, 29, -56],
        vec![sym("b"), ".La_try_mkvec"],
        vec![sym("lbl"), "rt_try_catch"],
        vec![sym("ldr-x"), 29, 28, 344],
        vec![sym("ldr-x"), 16, 28, 352],
        vec![sym("mov-rr"), 31, 16],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("ldur-x"), 20, 29, -24],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("ldur-x"), 22, 29, -40],
        vec![sym("stur-x"), 0, 29, -48],
        vec![sym("ldur-x"), 16, 29, -152],
        vec![sym("str-x"), 16, 28, 320],
        vec![sym("ldur-x"), 16, 29, -160],
        vec![sym("str-x"), 16, 28, 344],
        vec![sym("ldur-x"), 16, 29, -168],
        vec![sym("str-x"), 16, 28, 352],
        vec![sym("ldur-x"), 16, 29, -176],
        vec![sym("str-x"), 16, 28, 360],
        vec![sym("ldur-x"), 16, 29, -184],
        vec![sym("str-x"), 16, 28, 376],
        vec![sym("ldur-x"), 16, 29, -192],
        vec![sym("str-x"), 16, 28, 384],
        vec![sym("ldur-x"), 16, 29, -200],
        vec![sym("str-x"), 16, 28, 392],
        vec![sym("ldur-x"), 16, 29, -208],
        vec![sym("str-x"), 16, 28, 208],
        vec![sym("ldur-x"), 16, 29, -216],
        vec![sym("str-x"), 16, 28, 224],
        vec![sym("ldur-x"), 16, 29, -224],
        vec![sym("str-x"), 16, 28, 504],
        vec![sym("ldur-x"), 16, 29, -240],
        vec![sym("str-x"), 16, 28, 496],
        vec![sym("add-i12"), 17, 28, 15],
        vec![sym("ldr-x"), 16, 31, 0],
        vec![sym("str-x"), 16, 17, 1960],
        vec![sym("ldr-x"), 16, 31, 8],
        vec![sym("str-x"), 16, 17, 4088],
        vec![sym("ldr-x"), 16, 31, 24],
        vec![sym("str-x"), 16, 17, 1968],
        vec![sym("add-i12"), 17, 28, 17],
        vec![sym("ldr-x"), 16, 31, 16],
        vec![sym("str-x"), 16, 17, 64],
        vec![sym("ldr-x"), 16, 31, 32],
        vec![sym("str-x"), 16, 17, 24],
        vec![sym("ldr-x"), 16, 31, 40],
        vec![sym("str-x"), 16, 17, 32],
        vec![sym("ldr-x"), 16, 31, 48],
        vec![sym("str-x"), 16, 17, 40],
        vec![sym("ldr-x"), 16, 31, 56],
        vec![sym("str-x"), 16, 17, 48],
        vec![sym("ldr-x"), 16, 31, 64],
        vec![sym("str-x"), 16, 17, 56],
        vec![sym("str-x"), 31, 28, 200]
    ]
}

/// Try trampoline segment C: arena unwind, result vector build, epilogue, rt_bad_ret, and rt_unwind_return.
pub fn xa_be_a64_tramp_try_ir_c() -> Val {
    vec![
        vec![sym("add-i12"), 16, 28, 15],
        vec![sym("ldr-x"), 16, 16, 4056],
        vec![sym("ldur-x"), 17, 29, -232],
        vec![sym("cmp-r"), 16, 17],
        vec![sym("bcond"), "ls", ".La_try_noar"],
        vec![sym("mov-rr"), 0, 29],
        vec![sym("movz"), 1, 0, 0],
        vec![sym("bl"), "rt_arena_unwind_to"],
        vec![sym("lbl"), ".La_try_noar"],
        vec![sym("adr-lbl"), 0, "a64_str_err_raw"],
        vec![sym("movz"), 1, 3, 0],
        vec![sym("bl"), "rt_intern_buf"],
        vec![sym("stur-x"), 0, 29, -56],
        vec![sym("lbl"), ".La_try_mkvec"],
        vec![sym("movz"), 0, 2, 0],
        vec![sym("sub-i"), 1, 29, 56],
        vec![sym("bl"), "rt_b_vec"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldp-off"), 22, 21, 29, -5],
        vec![sym("ldur-x"), 23, 29, -64],
        vec![sym("ldp-off"), 25, 24, 29, -10],
        vec![sym("ldp-d-off"), 9, 8, 29, -12],
        vec![sym("ldp-d-off"), 11, 10, 29, -14],
        vec![sym("ldp-d-off"), 13, 12, 29, -16],
        vec![sym("ldp-d-off"), 15, 14, 29, -18],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), ".La_try_notfn"],
        vec![sym("adr-lbl"), 0, "a64_d_msg_bad_try"],
        vec![sym("add-i"), 0, 0, 2],
        vec![sym("b"), "rt_fatal_str"],
        vec![sym("lbl"), ".La_try_nested_err"],
        vec![sym("adr-lbl"), 0, "a64_d_msg_sb_try"],
        vec![sym("add-i"), 0, 0, 2],
        vec![sym("b"), "rt_fatal_str"],
        vec![sym("lbl"), "rt_bad_ret"],
        vec![sym("adr-lbl"), 0, "a64_d_msg_bad_ret"],
        vec![sym("add-i"), 0, 0, 2],
        vec![sym("b"), "rt_fatal_str"],
        vec![sym("lbl"), "rt_unwind_return"],
        vec![sym("ldr-x"), 9, 28, 208],
        vec![sym("cmp-i"), 9, 0],
        vec![sym("bcond"), "eq", "rt_bad_ret"],
        vec![sym("add-i12"), 16, 28, 15],
        vec![sym("ldr-x"), 16, 16, 4056],
        vec![sym("cmp-i"), 16, 0],
        vec![sym("bcond"), "eq", ".La_ur_noarena"],
        vec![sym("stp-pre"), 0, 9, 31, -2],
        vec![sym("ldr-x"), 0, 9, 8],
        vec![sym("mov-rr"), 1, 9],
        vec![sym("bl"), "rt_arena_unwind_to"],
        vec![sym("ldp-post"), 0, 9, 31, 2],
        vec![sym("lbl"), ".La_ur_noarena"],
        vec![sym("ldr-x"), 10, 9, 0],
        vec![sym("str-x"), 10, 28, 208],
        vec![sym("ldr-x"), 29, 9, 8],
        vec![sym("ldr-x"), 16, 9, 16],
        vec![sym("mov-rr"), 31, 16],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ldr-x"), 16, 9, 24],
        vec![sym("br"), 16]
    ]
}

/// Compact non-JIT AArch64 `rt_sb_longjmp` + raw-mode `rt_jit_invoke_tramp` (omits 1.6 KB sandbox JIT handler).
pub fn xa_be_a64_tramp_sb_raw_ir(sblj_p: Val, shani_p: Val, crc32c_p: Val, cpu_det_p: Val) -> Val {
    xa_append_fast(
        if al_truthy(&(sblj_p)) {
            vec![
                vec![sym("lbl"), "rt_jit_invoke_tramp"],
                vec![sym("cbnz"), 3, ".La_jit_raw_deny"],
                vec![sym("mov-rr"), 10, 0],
                vec![sym("movz"), 16, 0, 0],
                vec![sym("str-x"), 16, 28, 200],
                vec![sym("cmp-i"), 1, 8],
                vec![sym("bcond"), "gt", "rt_err_arity"],
                vec![sym("b"), ".La_cclo_regs"],
                vec![sym("lbl"), ".La_jit_raw_deny"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("lbl"), "rt_sb_longjmp"],
                vec![sym("ldr-x"), 29, 28, 344],
                vec![sym("ldr-x"), 16, 28, 352],
                vec![sym("mov-rr"), 31, 16],
                vec![sym("ldr-x"), 23, 28, 376],
                vec![sym("ldr-x"), 24, 28, 384],
                vec![sym("ldr-x"), 25, 28, 392],
                vec![sym("ldr-x"), 16, 28, 360],
                vec![sym("br"), 16]
            ]
        } else {
            None
        },
        xa_append_fast(
            (if al_truthy(&(shani_p)) { xa_be_a64_tramp_sha256_hw_ir() } else { None }),
            xa_append_fast(
                (if al_truthy(&(crc32c_p)) { xa_be_a64_tramp_crc32c_hw_ir() } else { None }),
                (if al_truthy(&(cpu_det_p)) { xa_be_a64_tramp_cpu_detect_ir() } else { None })
            )
        )
    )
}

/// Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256, CRC32C, and CPU detect.
pub fn xa_be_a64_tramp_sb_ir_opts_cpu(shani_p: Val, crc32c_p: Val, cpu_det_p: Val) -> Val {
    xa_append_fast(
        xa_be_a64_tramp_sb_ir_p1(),
        xa_append_fast(
            xa_be_a64_tramp_sb_ir_p2(),
            xa_append_fast(
                xa_be_a64_tramp_sb_ir_p3(),
                xa_append_fast(
                    xa_be_a64_tramp_sb_ir_p4(),
                    xa_append_fast(
                        (if al_truthy(&(shani_p)) { xa_be_a64_tramp_sha256_hw_ir() } else { None }),
                        xa_append_fast(
                            (if al_truthy(&(crc32c_p)) { xa_be_a64_tramp_crc32c_hw_ir() } else { None }),
                            (if al_truthy(&(cpu_det_p)) { xa_be_a64_tramp_cpu_detect_ir() } else { None })
                        )
                    )
                )
            )
        )
    )
}

/// Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256 and CRC32C leaves.
pub fn xa_be_a64_tramp_sb_ir_opts(shani_p: Val, crc32c_p: Val) -> Val {
    xa_be_a64_tramp_sb_ir_opts_cpu(shani_p, crc32c_p, true)
}

/// Part 1 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: rt_jit_invoke_tramp(x0=entry, x1=argc, x2=argv_i, x3=sb_mode, x4=fuel...
// local
fn xa_be_a64_tramp_sb_ir_p1() -> Val {
    xa_std_parse_lisp("(lbl\"rt_jit_invoke_tramp\")(cmp-i 3 0)(bcond\"ne\"\".La_jit_sb\")(mov-rr 9 0)(mov-rr 13 1)(mov-rr 12 2)(cmp-i 13 8)(bcond\"le\"\".La_jit0_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit0_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit0_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit0_xlp\")(lbl\".La_jit0_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit0_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit0_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit0_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit0_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit0_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit0_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit0_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit0_go\")(ldr-x 7 12 56)(lbl\".La_jit0_go\")(br 9)(lbl\".La_jit_sb\")(ldr-x 16 28 504)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 336)(movz 16 6 0)(stp-off 19 16 29 -2)(stp-off 21 20 29 -4)(movz 16 7 0)(stp-off 16 22 29 -6)(stp-off 23 16 29 -8)(stp-off 25 24 29 -10)(stp-d-off 9 8 29 -12)(stp-d-off 11 10 29 -14)(stp-d-off 13 12 29 -16)(stp-d-off 15 14 29 -18)(ldr-x 16 28 320)(stur-x 16 29 -152)(ldr-x 16 28 344)(stur-x 16 29 -160)(ldr-x 16 28 352)(stur-x 16 29 -168)(ldr-x 16 28 360)(stur-x 16 29 -176)(ldr-x 16 28 376)(stur-x 16 29 -184)(ldr-x 16 28 384)(stur-x 16 29 -192)(ldr-x 16 28 392)(stur-x 16 29 -200)(ldr-x 16 28 208)(stur-x 16 29 -208)(ldr-x 16 28 224)(stur-x 16 29 -216)(ldr-x 16 28 496)(stur-x 16 29 -224)(ldr-x 16 28 504)(stur-x 16 29 -232)(add-i12 16 28 15)(ldr-x 16 16 4056)(stur-x 16 29 -240)(ldr-x 16 28 368)(stur-x 16 29 -248)(str-x 0 31 0)(str-x 1 31 8)(str-x 2 31 16)(str-x 3 31 24)(ldr-x 16 28 408)(str-x 16 31 32)(ldr-x 16 28 416)(str-x 16 31 40)(ldr-x 16 28 424)(str-x 16 31 48)(str-x 4 31 56)(str-x 5 31 64)(str-x 6 31 72)")
}

/// Part 2 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Push catch barrier on [x28+208] (continues into overflow segment TC+6...
// local
fn xa_be_a64_tramp_sb_ir_p2() -> Val {
    xa_std_parse_lisp("(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_jit_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_jit_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_jit_cb_push\")(lbl\".La_jit_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_jit_cb_push\")(lbl\".La_jit_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_jit_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_sb_catch_a64\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(ldr-x 16 31 56)(str-x 16 28 328)(ldr-x 16 31 64)(str-x 16 28 336)(ldr-x 16 31 72)(str-x 16 28 496)(ldr-x 16 31 24)(str-x 16 28 320)(cmp-i 16 2)(bcond\"ne\"\".La_jit_no_m2\")(str-x 27 28 408)(str-x 26 28 368)(str-x 31 28 416)(str-x 31 28 424)(ldr-x 16 31 64)(add-r 17 27 16)(cmp-r 17 27)(bcond\"cc\"\".La_jit_no_m2\")(cmp-r 17 26)(bcond\"cs\"\".La_jit_no_m2\")(mov-rr 26 17)(lbl\".La_jit_no_m2\")(ldr-x 9 31 0)(ldr-x 13 31 8)(ldr-x 12 31 16)(add-i12 16 28 15)(ldr-x 16 16 4032)(cmp-i 16 0)(bcond\"eq\"\".La_jit_nosbstk\")(str-x 16 28 504)(movz 17 65520 0)(movk 17 253 1)(add-r 16 16 17)(mov-rr 31 16)(b\".La_jit_stk_ok\")(lbl\".La_jit_nosbstk\")(mov-rr 16 31)(sub-i12 16 16 256)(cmp-sp 31 16)(bcond\"hi\"\".La_jit_nw\")(movz 16 0 0)(lbl\".La_jit_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_jit_set_sg\")(cmp-r 16 17)(bcond\"ls\"\".La_jit_stk_ok\")(lbl\".La_jit_set_sg\")(str-x 16 28 504)(lbl\".La_jit_stk_ok\")")
}

/// Part 3 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Unpack args from x12/x13 and invoke x9.
// local
fn xa_be_a64_tramp_sb_ir_p3() -> Val {
    xa_std_parse_lisp("(cmp-i 13 8)(bcond\"le\"\".La_jit_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit_xlp\")(lbl\".La_jit_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit_go\")(ldr-x 7 12 56)(lbl\".La_jit_go\")(blr 9)(ldr-x 16 28 352)(mov-rr 31 16)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_n2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_n2\")(mov-rr 26 16)(lbl\".La_jit_n2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar1\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar1\")(adr-lbl 0\"a64_str_ok_raw\")(movz 1 2 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(b\".La_jit_mkvec\")(lbl\"rt_sb_catch_a64\")")
}

/// Part 4 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Reload GC-updated callee-saved roots from our counted frame BEFORE an...
// local
fn xa_be_a64_tramp_sb_ir_p4() -> Val {
    xa_std_parse_lisp("(ldur-x 19 29 -16)(ldur-x 20 29 -24)(ldur-x 21 29 -32)(ldur-x 22 29 -40)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_c2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_c2\")(mov-rr 26 16)(lbl\".La_jit_c2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar2\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar2\")(adr-lbl 0\"a64_str_err_raw\")(movz 1 3 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(lbl\".La_jit_mkvec\")(movz 0 2 0)(sub-i 1 29 56)(bl\"rt_b_vec\")(ldp-off 20 19 29 -3)(ldp-off 22 21 29 -5)(ldur-x 23 29 -64)(ldp-off 25 24 29 -10)(ldp-d-off 9 8 29 -12)(ldp-d-off 11 10 29 -14)(ldp-d-off 13 12 29 -16)(ldp-d-off 15 14 29 -18)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_sb_longjmp\")(ldr-x 29 28 344)(ldr-x 16 28 352)(mov-rr 31 16)(ldr-x 23 28 376)(ldr-x 24 28 384)(ldr-x 25 28 392)(ldr-x 16 28 360)(br 16)")
}

/// Emit the 16 unrolled 4-round groups (64 rounds) of ARMv8 hardware SHA-256 compression.
// local
fn xa_be_a64_sha256_rounds_ir(g: Val, acc: Val) -> Val {
    if (g >= 16) {
        reverse(acc)
    } else {
        let vm = al_wrap((4 + (g & 3)));
        let a1 = {
            let __th_1 = acc;
            let __th_2 = cons(vec![sym("ldr-q"), 18, 3, al_wrap((g * 16))], __th_1);
            let __th_3 = cons(vec![sym("v-add"), sym("s4"), 16, vm, 18], __th_2);
            let __th_4 = cons(vec![sym("v-mov"), 17, 0], __th_3);
            let __th_5 = cons(vec![sym("v-sha256h"), 0, 1, 16], __th_4);
            cons(vec![sym("v-sha256h2"), 1, 17, 16], __th_5)
        };
        let a2 = if (g < 12) {
            {
                let vm1 = al_wrap((4 + (al_wrap((g + 1)) & 3)));
                let vm2 = al_wrap((4 + (al_wrap((g + 2)) & 3)));
                let vm3 = al_wrap((4 + (al_wrap((g + 3)) & 3)));
                cons(vec![sym("v-sha256su1"), vm, vm2, vm3], cons(vec![sym("v-sha256su0"), vm, vm1], a1))
            }
        } else {
            a1
        };
        xa_be_a64_sha256_rounds_ir(al_wrap((g + 1)), a2)
    }
}

/// Emit the frameless ARMv8 hardware SHA-256 multi-block compressor `rt_sha256_blocks_shani(x0=st, x1=blk, x2=nblocks)`;
/// the state, message and scratch vector registers are zeroed before return.
// local
fn xa_be_a64_tramp_sha256_hw_ir() -> Val {
    xa_append_fast(
        vec![
            vec![sym("lbl"), "rt_sha256_blocks_shani"],
            vec![sym("cmp-i"), 2, 0],
            vec![sym("bcond"), "le", ".La_sha256_done"],
            vec![sym("adr-lbl"), 3, "a64_sha256_k64"],
            vec![sym("ldr-q"), 0, 0, 0],
            vec![sym("ldr-q"), 1, 0, 16],
            vec![sym("lbl"), ".La_sha256_blk"],
            vec![sym("v-mov"), 2, 0],
            vec![sym("v-mov"), 3, 1],
            vec![sym("ldr-q"), 4, 1, 0],
            vec![sym("v-rev32"), 4, 4],
            vec![sym("ldr-q"), 5, 1, 16],
            vec![sym("v-rev32"), 5, 5],
            vec![sym("ldr-q"), 6, 1, 32],
            vec![sym("v-rev32"), 6, 6],
            vec![sym("ldr-q"), 7, 1, 48],
            vec![sym("v-rev32"), 7, 7],
            vec![sym("add-i"), 1, 1, 64]
        ],
        xa_append_fast(
            xa_be_a64_sha256_rounds_ir(0, None),
            vec![
                vec![sym("v-add"), sym("s4"), 0, 0, 2],
                vec![sym("v-add"), sym("s4"), 1, 1, 3],
                vec![sym("subs-i"), 2, 2, 1],
                vec![sym("bcond"), "ne", ".La_sha256_blk"],
                vec![sym("str-q"), 0, 0, 0],
                vec![sym("str-q"), 1, 0, 16],
                vec![sym("v-movi0"), 0],
                vec![sym("v-movi0"), 1],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-movi0"), 4],
                vec![sym("v-movi0"), 5],
                vec![sym("v-movi0"), 6],
                vec![sym("v-movi0"), 7],
                vec![sym("v-movi0"), 16],
                vec![sym("v-movi0"), 17],
                vec![sym("v-movi0"), 18],
                vec![sym("lbl"), ".La_sha256_done"],
                vec![sym("ret")]
            ]
        )
    )
}

/// Emit the frameless ARMv8.0 optional / ARMv8.1 mandatory CRC32C leaf `rt_crc32c_hw(x0=seed_u32, x1=ptr, x2=len) -> x0=crc_u32`.
// local
fn xa_be_a64_tramp_crc32c_hw_ir() -> Val {
    xa_std_parse_lisp("(lbl\"rt_crc32c_hw\")(tbnz 2 63\".La_crc32c_probe\")(mvn-r 0 0)(cmp-i 2 8)(bcond\"lo\"\".La_crc32c_t4\")(lbl\".La_crc32c_q\")(ldr-x 3 1 0)(crc32cx 0 0 3)(add-i 1 1 8)(sub-i 2 2 8)(cmp-i 2 8)(bcond\"hs\"\".La_crc32c_q\")(lbl\".La_crc32c_t4\")(tbz 2 2\".La_crc32c_t2\")(ldr-w 3 1 0)(crc32cw 0 0 3)(add-i 1 1 4)(lbl\".La_crc32c_t2\")(tbz 2 1\".La_crc32c_t1\")(ldr-h 3 1 0)(crc32ch 0 0 3)(add-i 1 1 2)(lbl\".La_crc32c_t1\")(tbz 2 0\".La_crc32c_done\")(ldr-b 3 1 0)(crc32cb 0 0 3)(lbl\".La_crc32c_done\")(mvn-r 0 0)(ubfm 0 0 0 31)(ret)(lbl\".La_crc32c_probe\")(adr-lbl 16\"rt_has_sse42\")(ldr-x 0 16 0)(cbnz 0\".La_crc32c_pret\")(movz 0 2 0)(str-x 0 16 0)(lbl\".La_crc32c_pret\")(ret)")
}

/// Emit `a64_env_prefix_val(x0=entry, x1=prefix) -> x0` (0 for '0', 1 for '1', -1 otherwise) and
/// `a64_detect_cpu_features(x0=envp)` for Linux/Android executables: probes `AT_HWCAP` CRC32/SHA2 bits and
/// honors `ALIEN_A64_CRC32=0/1`, `ALIEN_A64_SHA2=0/1` (gated by `AT_HWCAP`), and `ALIEN_NO_SHA_NI=1` (always wins).
// local
fn xa_be_a64_tramp_cpu_detect_ir() -> Val {
    xa_std_parse_lisp("(lbl\"a64_env_prefix_val\")(lbl\".La_epv_lp\")(ldr-b 2 1 0)(cbz 2\".La_epv_val\")(ldr-b 3 0 0)(cmp-r 3 2)(bcond\"ne\"\".La_epv_no\")(add-i 0 0 1)(add-i 1 1 1)(b\".La_epv_lp\")(lbl\".La_epv_val\")(ldr-b 2 0 0)(cbz 2\".La_epv_no\")(ldr-b 3 0 1)(cbnz 3\".La_epv_no\")(cmp-i 2 48)(bcond\"eq\"\".La_epv_z\")(cmp-i 2 49)(bcond\"eq\"\".La_epv_o\")(lbl\".La_epv_no\")(movn 0 0 0)(ret)(lbl\".La_epv_z\")(movz 0 0 0)(ret)(lbl\".La_epv_o\")(movz 0 1 0)(ret)(lbl\"a64_detect_cpu_features\")(cbz 0\".La_cpu_ret_imm\")(mov-rr 4 0)(movn 5 0 0)(movn 6 0 0)(movz 9 0 0)(mov-rr 7 30)(lbl\".La_cpu_env_lp\")(ldr-x 8 4 0)(add-i 4 4 8)(cbz 8\".La_cpu_auxv\")(mov-rr 0 8)(adr-lbl 1\"a64_env_crc32\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_sha\")(movz 5 1 0)(cbnz 0\".La_cpu_env_lp\")(movz 5 2 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_sha\")(mov-rr 0 8)(adr-lbl 1\"a64_env_sha2\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_noshani\")(mov-rr 6 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_noshani\")(mov-rr 0 8)(adr-lbl 1\"a64_env_noshani\")(bl\"a64_env_prefix_val\")(cmp-i 0 1)(bcond\"ne\"\".La_cpu_env_lp\")(movz 9 1 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_auxv\")(movz 8 0 0)(lbl\".La_cpu_aux_lp\")(ldr-x 0 4 0)(ldr-x 1 4 8)(add-i 4 4 16)(cbz 0\".La_cpu_apply\")(cmp-i 0 16)(bcond\"ne\"\".La_cpu_aux_lp\")(mov-rr 8 1)(b\".La_cpu_aux_lp\")(lbl\".La_cpu_apply\")(cmp-i 5 2)(bcond\"eq\"\".La_cpu_crc_st\")(movz 5 2 0)(tbz 8 7\".La_cpu_crc_st\")(movz 5 1 0)(lbl\".La_cpu_crc_st\")(adr-lbl 16\"rt_has_sse42\")(str-x 5 16 0)(cbnz 9\".La_cpu_sha_off\")(cbz 6\".La_cpu_sha_st\")(tbz 8 6\".La_cpu_sha_off\")(movz 6 2 0)(tbz 8 5\".La_cpu_sha_st\")(movz 6 1 0)(b\".La_cpu_sha_st\")(lbl\".La_cpu_sha_off\")(movz 6 0 0)(lbl\".La_cpu_sha_st\")(adr-lbl 16\"rt_has_sha_ni\")(str-x 6 16 0)(mov-rr 30 7)(lbl\".La_cpu_ret_imm\")(ret)")
}

