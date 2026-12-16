// [Alien pure view (ts) | 66 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd */
export function xaBeA64CmodSetData(mod: unknown, dacc: unknown): unknown {
  const v = tail(tail(tail(mod)));
  return xaCmodWithV(mod, mapPut(v, 13n, dacc));
}

/** Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data. */
export function xaBeA64CmodResetCode(mod: unknown): unknown {
  return cons(null, cons(null, tail(tail(mod))));
}

/** Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms */
export function xaBeA64X86dataToA64Loop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const f = head(xs);
    const op = (pairp(f) ? head(f) : null);
    const nf = (numberp(op) ? (() => {
      switch (op) {
        case 0n:
        {
          return [sym("lbl"), nth(1n, f)];
        }
        case 46n:
        {
          return [sym("u64"), nth(1n, f)];
        }
        case 47n:
        {
          return [sym("addr"), nth(1n, f)];
        }
        case 48n:
        {
          return [sym("bytes"), nth(1n, f)];
        }
        case 49n:
        {
          return [sym("zeros"), nth(1n, f)];
        }
        case 50n:
        {
          return [sym("align8")];
        }
        case 51n:
        {
          return [sym("align16")];
        }
        default:
        {
          throw new Error(("Unsupported x86 data opcode for A64: " + al_str(op)));
        }
      }
    })() : f);
    return xaBeA64X86dataToA64Loop(tail(xs), cons(nf, acc));
  }
}

/** Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad). */
export function xaBeA64RtStrData(lbl: unknown, s: unknown): unknown {
  const n = al_len(s);
  const aligned = xaBeA64AlignUp((17n + n), 8n);
  const hdr = (16n + (aligned * 256n));
  const pad = (aligned - (16n + n));
  return [[sym("lbl"), lbl], [sym("u64"), hdr], [sym("u64"), n], [sym("bytes"), s], [sym("zeros"), pad]];
}

/** Build static AArch64 data forms for an 8B-aligned NUL-terminated C string. */
export function xaBeA64RtCstrData(lbl: unknown, s: unknown): unknown {
  const n = al_len(s);
  const pad = al_wrap((xaBeA64AlignUp((n + 1n), 8n) - n));
  return [[sym("lbl"), lbl], [sym("bytes"), s], [sym("zeros"), pad]];
}

/** Build static AArch64 data forms for a tightly packed NUL-terminated C string (1-byte aligned). */
export function xaBeA64RtPackedCstrData(lbl: unknown, s: unknown): unknown {
  return [[sym("lbl"), lbl], [sym("bytes"), s], [sym("zeros"), 1n]];
}

/** Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins. */
export function xaBeA64RtBcloDataLoop(refs: unknown, bcloTbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return reverse(acc);
  } else {
    const clbl = head(refs);
    if (seen.has(clbl)) {
      return xaBeA64RtBcloDataLoop(tail(refs), bcloTbl, seen, acc);
    } else {
      const info = (bcloTbl.get(clbl) ?? null);
      if ((info === null)) {
        return xaBeA64RtBcloDataLoop(tail(refs), bcloTbl, mapPut(seen, clbl, true), acc);
      } else {
        const flbl = nth(0n, info);
        const arity = nth(1n, info);
        const acc1 = (() => {
          const __th_1 = acc;
          const __th_2 = cons([sym("align8")], __th_1);
          const __th_3 = cons([sym("lbl"), clbl], __th_2);
          const __th_4 = cons([sym("u64"), 10272n], __th_3);
          const __th_5 = cons([sym("addr"), flbl], __th_4);
          const __th_6 = cons([sym("u64"), arity], __th_5);
          const __th_7 = cons([sym("u64"), 0n], __th_6);
          return cons([sym("u64"), 7n], __th_7);
        })();
        return xaBeA64RtBcloDataLoop(tail(refs), bcloTbl, mapPut(seen, clbl, true), acc1);
      }
    }
  }
}

/** Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels. */
// local
function xaBeA64ParseCstrs(s: unknown, i: bigint, n: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const bar = stringFind(s, "|", i);
    const end = ((bar < 0n) ? n : bar);
    const tb = stringFind(s, "\t", i);
    return xaBeA64ParseCstrs(s, al_wrap((end + 1n)), n, xaRevPrepend(xaBeA64RtPackedCstrData(al_sub(s, i, tb), al_sub(s, al_wrap((tb + 1n)), end)), acc));
  }
}

export function xaBeA64RtDataStrs(): unknown {
  const acc0 = xaAirRtPalConcatRev(
    [
      xaBeA64RtStrData("a64_d_msg_bad_try", "xa-try expects a 0-arg function\n"),
      xaBeA64RtStrData("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"),
      xaBeA64RtStrData("a64_d_msg_bad_ret", "return-val outside catch-return\n")
    ],
    null
  );
  const s = "a64_fl_sbworker\t--sandbox-worker|a64_fl_gcsize\t--gc-size|a64_fl_gcthresh\t--gc-thresh|a64_fl_call\t--call|a64_fl_arg\t--arg|a64_fl_intarg\t--int-arg|a64_fl_args\t--args|a64_fl_filearg\t--file-arg|a64_fl_filearg2\t--file-arg2|a64_fl_alnfilearg\t--aln-file-arg|a64_fl_alnmanifest\t--aln-manifest|a64_fl_out\t--out|a64_fl_outelf\t--out-elf|a64_fl_outelfhex\t--out-elf-hex|a64_fl_jitaln\t--jit-aln|a64_fl_bench\t--bench|a64_fl_gcstats\t--gc-stats|a64_fl_raw\t--raw|a64_fl_fmtprog\t--format-program|a64_fl_profile\t--profile|a64_fl_profjson\t--profile-json|a64_fl_compd\t--compile-daemon|a64_fl_rinit\t--repl-init|a64_fl_rstep\t--repl-step|a64_fl_rreply\t--repl-reply|a64_fl_tsep\t--turn-sep|a64_fl_sfile\t--script-file|a64_fl_dashdash\t--|a64_cstr_xa_cli_main\txa-cli-main|a64_msg_bench_pfx\tBENCH_MS=|a64_msg_gccoll_pfx\tGC_COLLECTIONS=|a64_msg_gc_minor\t MINOR=|a64_msg_gc_major\t MAJOR=|a64_msg_gc_alloc\t ALLOC_BYTES=|a64_msg_gc_live\t LIVE_BYTES=|a64_msg_gc_wswept\t WEAK_SWEPT=|a64_msg_gc_tpeak\t TRUE_PEAK_LIVE=|a64_msg_gc_plos\t PEAK_LOS=|a64_msg_gc_apeak\t ARENA_PEAK=|a64_msg_dot\t.|a64_msg_nl\t\n|a64_msg_bad_call\tUnknown --call function\n|a64_msg_init_oom\tOut of memory: cannot map the GC heap (try a smaller --gc-size)\n|a64_msg_bad_cli\tInvalid CLI option\n|";
  return reverse(xaBeA64ParseCstrs(s, 0n, al_len(s), acc0));
}

/** Pack a list of 32-bit unsigned words into little-endian raw bytes (tail-recursive helper). */
// local
function xaBeA64U32ListBytesLoop(ws: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xaBeA64U32ListBytesLoop(tail(ws), cons(bytesU32(head(ws)), acc));
  }
}

/** Return the 256-byte packed SHA-256 K64 round constant table in little-endian u32 order for ARMv8 SHA2. */
// local
function xaBeA64Sha256K64Bytes(): unknown {
  return xaBeA64U32ListBytesLoop([
    1116352408n,
    1899447441n,
    3049323471n,
    3921009573n,
    961987163n,
    1508970993n,
    2453635748n,
    2870763221n,
    3624381080n,
    310598401n,
    607225278n,
    1426881987n,
    1925078388n,
    2162078206n,
    2614888103n,
    3248222580n,
    3835390401n,
    4022224774n,
    264347078n,
    604807628n,
    770255983n,
    1249150122n,
    1555081692n,
    1996064986n,
    2554220882n,
    2821834349n,
    2952996808n,
    3210313671n,
    3336571891n,
    3584528711n,
    113926993n,
    338241895n,
    666307205n,
    773529912n,
    1294757372n,
    1396182291n,
    1695183700n,
    1986661051n,
    2177026350n,
    2456956037n,
    2730485921n,
    2820302411n,
    3259730800n,
    3345764771n,
    3516065817n,
    3600352804n,
    4094571909n,
    275423344n,
    430227734n,
    506948616n,
    659060556n,
    883997877n,
    958139571n,
    1322822218n,
    1537002063n,
    1747873779n,
    1955562222n,
    2024104815n,
    2227730452n,
    2361852424n,
    2428436474n,
    2756734187n,
    3204031479n,
    3329325298n
  ], null);
}

/**
 * Return true when `tgt-desc` and `minos` statically guarantee optional ARMv8.0 / mandatory ARMv8.1 CRC32
 * (macOS, iOS simulator, or iOS with `--minos >= 16`; iOS `< 16` includes A7/A8/A9 which lack CRC32).
 */
// local
function xaBeA64StaticCrc32P(tgtDesc: unknown, minos: unknown): unknown {
  if ((tgtDesc === null)) {
    return null;
  } else {
    const os = xaTgtOs(tgtDesc);
    if ((al_equal(os, "darwin") || al_equal(os, "ios-sim"))) {
      return true;
    } else if (al_equal(os, "ios")) {
      return al_bool((xaBeA64MinosMajor(minos) >= 16n));
    } else {
      return null;
    }
  }
}

/** Emit AArch64 hardware feature flags, optional SHA-256 K64 table, and CPU-override env prefixes. */
// local
function xaBeA64RtDataHwTailOpts(tgtDesc: unknown, minos: unknown, shaniP: unknown): unknown {
  const appleP = ((!(tgtDesc === null)) ? xaTgtAppleP(tgtDesc) : null);
  const crc32P = xaBeA64StaticCrc32P(tgtDesc, minos);
  return xaAppendFast(
    [
      [sym("lbl"), "rt_has_avx2_fma"],
      [sym("u64"), 1n],
      [sym("lbl"), "rt_bss_str_cache"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_has_sha_ni"],
      [sym("u64"), (al_truthy(appleP) ? 1n : 0n)],
      [sym("lbl"), "rt_has_sse42"],
      [
        sym("u64"),
        (al_truthy(crc32P) ? 1n : (((!(tgtDesc === null)) && al_truthy(xaTgtLinuxKernelP(tgtDesc))) ? 0n : 2n))
      ]
    ],
    xaAppendFast(
      (
        al_truthy(shaniP)
          ? [[sym("align16")], [sym("lbl"), "a64_sha256_k64"], [sym("bytes"), xaBeA64Sha256K64Bytes()]]
          : null
      ),
      xaAppendFast(
        xaBeA64RtPackedCstrData("a64_env_crc32", "ALIEN_A64_CRC32="),
        xaAppendFast(
          xaBeA64RtPackedCstrData("a64_env_sha2", "ALIEN_A64_SHA2="),
          xaBeA64RtPackedCstrData("a64_env_noshani", "ALIEN_NO_SHA_NI=")
        )
      )
    )
  );
}

/**
 * Emit AArch64 hardware feature flags, SHA-256 K64 table, and Linux/Android CPU-override env prefixes for
 * `tgt-desc` and `minos` (`rt_has_sha_ni=1` on Apple arm64; `rt_has_sse42=1` only when static CRC32 is guaranteed).
 */
// local
function xaBeA64RtDataHwTail(tgtDesc: unknown, minos: unknown): unknown {
  return xaBeA64RtDataHwTailOpts(tgtDesc, minos, true);
}

/** Emit core RW runtime data layout parameterized by `tgt-desc` and `minos` for static Apple HW feature baselines. */
export function xaBeA64RtDataGlobalsBaseTgt(tgtDesc: unknown, minos: unknown): unknown {
  return xaAppendFast(xaBeA64RtDataGlobalsBaseCore(), xaBeA64RtDataHwTail(tgtDesc, minos));
}

/**
 * Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
 * symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
 */
// local
function xaBeA64ParseUint(s: unknown, i: bigint, end: bigint, acc: bigint): unknown {
  if ((i >= end)) {
    return acc;
  } else {
    return xaBeA64ParseUint(s, al_wrap((i + 1n)), end, al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n)))));
  }
}

// local
function xaBeA64ParseRtData(s: unknown, i: bigint, n: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const sp = stringFind(s, " ", i);
    const end = ((sp < 0n) ? n : sp);
    if (((al_wrap((end - i)) === 1n) && (al_at(s, i) === 65n))) {
      return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("align8")], acc));
    } else {
      const co = stringFind(s, ":", i);
      const nm = al_sub(s, i, co);
      if (((al_wrap((co - i)) === 1n) && (al_at(s, i) === 66n))) {
        return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("bytes"), al_sub(s, al_wrap((co + 1n)), end)], acc));
      } else if (((al_wrap((co - i)) === 1n) && (al_at(s, i) === 85n))) {
        return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("u64"), xaBeA64ParseUint(s, al_wrap((co + 1n)), end, 0n)], acc));
      } else if (((al_wrap((co - i)) === 1n) && (al_at(s, i) === 90n))) {
        return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("zeros"), xaBeA64ParseUint(s, al_wrap((co + 1n)), end, 0n)], acc));
      } else {
        const tag = al_at(s, al_wrap((co + 1n)));
        const acc1 = cons([sym("lbl"), nm], acc);
        if ((tag === 48n)) {
          return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("u64"), 0n], acc1));
        } else if ((tag === 108n)) {
          return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, acc1);
        } else if ((tag === 117n)) {
          return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("u64"), xaBeA64ParseUint(s, al_wrap((co + 2n)), end, 0n)], acc1));
        } else if ((tag === 109n)) {
          return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("u64"), al_wrap((0n - xaBeA64ParseUint(s, al_wrap((co + 2n)), end, 0n)))], acc1));
        } else {
          return xaBeA64ParseRtData(s, al_wrap((end + 1n)), n, cons([sym("zeros"), xaBeA64ParseUint(s, al_wrap((co + 2n)), end, 0n)], acc1));
        }
      }
    }
  }
}

// local
function xaBeA64ParseRtDataStr(s: unknown): unknown {
  return xaBeA64ParseRtData(s, 0n, al_len(s), null);
}

// local
function xaBeA64RtDataGlobalsBaseCore(): unknown {
  return xaBeA64ParseRtDataStr("A a64_static_roots_start:l rt_static_roots_start:l rt_val_t:u7 rt_user_cli_list:u7 rt_cli_call_args:u7 rt_ffi_state_root:u7 rt_static_roots_end:l rt_cli_argc:0 rt_cli_argv:0 rt_cli_envp:0 rt_main_stk_limit:0 rt_nur_rsv_base:0 rt_nur_rsv_end:0 rt_arena_epoch_gen:0 rt_const_frozen:0 rt_perm_lock:0 rt_perm_ptr:0 rt_perm_end:0 rt_sym_lock:0 rt_sym_buckets:0 rt_hash_seed:0 rt_semi_size:u33554432 rt_multicore_active:0 rt_weak_swept:0 rt_node_id:0 rt_next_local_id:u2 rt_ffi_handle_next_gen:0 rt_actor_lock:0 rt_actor_buckets:z8192 rt_mon_fl_lock:0 rt_mon_freelist:0 rt_msg_slab_lock:0 rt_msg_slab_head:0 rt_msg_slab_cnt:0 rt_xf_blk_lock:0 rt_xf_blk_head:z40 rt_xf_blk_cnt:z40 rt_dead_thr_lock:0 rt_dead_thr_head:0 rt_pool_lock:0 rt_pool_inited:0 rt_pool_nworkers:0 rt_pool_wake_seq:0 rt_pool_l0_lock:0 rt_pool_l0_job:0 rt_pool_l0_gen:0 rt_pool_l0_done:0 rt_pool_l0_scratch:0 rt_pool_l0_inline_job:z2112 rt_pool_l1_lock:0 rt_pool_l1_job:0 rt_pool_l1_done:0 rt_pool_l1_helpers:0 rt_pool_l1_inline_job:z320 rt_pool_fut_lock:0 rt_pool_fut_ring:0 rt_pool_fut_head:0 rt_pool_fut_tail:0 rt_peer_lock:0 rt_peer_buckets:z2048 rt_listen_fd:m1 rt_ext_bytes_default_reg:l B:TYBTXE2R U:549755813889 U:0 U:1 U:1 U:536870912 U:0 Z:24 U:1 Z:40 rt_ext_bytes_reg_ptr:0 rt_ext_bytes_state:0 rt_mut_bytes_gen:0 rt_listen_port:0 rt_tcp_conn_cnt:0 rt_remote_pend:0 rt_cpend_next:0 rt_conn_pend:z2048 rt_hs_next:0 rt_hs_slots:z256 rt_ux_fd_lock:0 rt_ux_fd_generation:0 rt_unix_fd_tab:z32768 rt_shm_generation:0 rt_shm_tab:z2048 rt_proc_lock:0 rt_proc_generation:0 rt_rl_stdin_poison:0 rt_media_hw_flags:0 rt_proc_tab:z2048 rt_mmap_tab:z8208 rt_uring_tab:z8208 rt_slab_pool:z544 rt_opt_sbworker:0 a64_opt_call_cstr:0 a64_opt_out_cstr:0 a64_opt_outelf_cstr:0 a64_opt_outelfhex_cstr:0 a64_opt_jit_cstr:0 a64_opt_bench:0 a64_opt_gcstats:0 a64_opt_raw:0 a64_opt_fmtprog:0 a64_opt_profile:0 a64_opt_profjson:0 a64_opt_compd:0 a64_opt_rinit:0 a64_opt_rstep:0 a64_opt_rreply:0 a64_opt_tsep:0 a64_opt_sfile:0 a64_bench_t0:z16 a64_bench_t1:z16 ");
}

/** Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`. */
export function xaBeA64RtJsymStrsLoop(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const cstr = xaBeA64RtCstrData((".La_jsym_" + al_str(idx)), head(syms));
    return xaBeA64RtJsymStrsLoop(tail(syms), al_wrap((idx + 1n)), xaRevPrepend(cstr, acc));
  }
}

/** Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table. */
export function xaBeA64RtJsymEntsLoop(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return reverse(cons([sym("u64"), 0n], cons([sym("u64"), 0n], acc)));
  } else {
    const clbl = (".La_jsym_" + al_str(idx));
    return xaBeA64RtJsymEntsLoop(tail(syms), al_wrap((idx + 1n)), cons([sym("addr"), head(syms)], cons([sym("addr"), clbl], acc)));
  }
}

/** Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel. */
export function xaBeA64RtJitSymtabData(syms: unknown): unknown {
  const s0 = xaRevPrepend(xaBeA64RtCstrData(".La_jsym_arch", "__xa_arch_a64"), null);
  const s1 = reverse(xaBeA64RtJsymStrsLoop(syms, 0n, s0));
  const hdr = [[sym("align8")], [sym("lbl"), "rt_jit_symtab"], [sym("addr"), ".La_jsym_arch"], [sym("u64"), 1n]];
  const ents = xaBeA64RtJsymEntsLoop(syms, 0n, null);
  return xaAppendFast(s1, xaAppendFast(hdr, ents));
}

/**
 * Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab)
 * with `tgt-desc` and `minos` selecting static Apple HW feature baselines.
 */
export function xaBeA64RtDataForOptsTgt(bcloRefs: unknown, jitSyms: unknown, tgtDesc: unknown, minos: unknown): unknown {
  const bcloData = (
    (bcloRefs === null)
      ? null
      : xaBeA64RtBcloDataLoop(bcloRefs, xaAirRtBcloTable(), new Map(), null)
  );
  const symtabData = (
    (jitSyms === null)
      ? [[sym("align8")], [sym("lbl"), "rt_jit_symtab"], [sym("u64"), 0n], [sym("u64"), 0n]]
      : xaBeA64RtJitSymtabData(jitSyms)
  );
  return xaAppendFast(
    [
      [sym("align8")],
      [sym("lbl"), "a64_str_t_raw"],
      [sym("bytes"), "t"],
      [sym("zeros"), 7n],
      [sym("lbl"), "a64_str_ok_raw"],
      [sym("bytes"), "ok"],
      [sym("zeros"), 6n],
      [sym("lbl"), "a64_str_err_raw"],
      [sym("bytes"), "err"],
      [sym("zeros"), 5n],
      [sym("lbl"), "rt_str_empty"],
      [sym("u64"), 6160n],
      [sym("u64"), 0n],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_val_empty_str"],
      [sym("u64"), 7n]
    ],
    xaAppendFast(
      xaBeA64RtDataStrs(),
      xaAppendFast(xaBeA64RtDataGlobalsBaseTgt(tgtDesc, minos), xaAppendFast(bcloData, symtabData))
    )
  );
}

/** Assemble all static runtime `.data` forms with default Linux/Android conservative HW flags. */
export function xaBeA64RtDataForOpts(bcloRefs: unknown, jitSyms: unknown): unknown {
  return xaBeA64RtDataForOptsTgt(bcloRefs, jitSyms, null, null);
}

/**
 * Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
 * handle table, init error buffer) for relocatable AArch64 objects; the 8 KiB futex parking table only on Apple
 * targets. Static zero-libc ELF binaries never reference any of them.
 */
export function xaBeA64RtDataPal(appleP: unknown): unknown {
  return xaAppendFast(
    [
      [sym("align8")],
      [sym("lbl"), "rt_perm_chunk_head"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_lifecycle_lock"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_init_state"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_err_active"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_init_owner"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_tc_count"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_tc_key"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_thr_live"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_stopping"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_pool_stop"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_orphan_msgs"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_has_fsgsbase"],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_lib_pool_thr"],
      [sym("zeros"), 128n],
      [sym("lbl"), "rt_lib_init_errbuf"],
      [sym("zeros"), 256n]
    ],
    (
      al_truthy(appleP)
        ? [[sym("align16")], [sym("lbl"), "rt_pal_futex_table"], [sym("zeros"), 8192n]]
        : null
    )
  );
}

/** Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols. */
export function xaBeA64RtDataFor(bcloRefs: unknown): unknown {
  return xaBeA64RtDataForOpts(bcloRefs, null);
}

/**
 * Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
 * mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
 */
export function xaBeA64TrampStartIr(): unknown {
  return xaBeA64TrampStartIrOpts(null);
}

/** Emit `_start` and the CLI dispatcher for AArch64 Linux ELFs (`cli-main-p` drops generic CLI, `dd-p` keeps `--` scan). */
export function xaBeA64TrampStartIrOptsDd(cliMainP: unknown, ddP: unknown): unknown {
  return xaAppendFast(
    xaBeA64TrampStartIrP1(),
    xaAppendFast(
      xaBeA64TrampStartIrP2(),
      xaAppendFast(
        xaBeA64TrampStartIrP3Opts(cliMainP, ddP),
        (
          al_truthy(cliMainP)
            ? xaBeA64TrampStartExitIr()
            : xaAppendFast(
              xaBeA64TrampStartCliScanIr(),
              xaAppendFast(
                xaBeA64TrampStartIrP4(),
                xaAppendFast(
                  xaBeA64TrampStartIrP5(),
                  xaAppendFast(
                    xaBeA64TrampStartIrP6(),
                    xaAppendFast(
                      xaBeA64TrampStartIrP7(),
                      xaAppendFast(xaBeA64TrampStartIrP8(), xaBeA64TrampStartIrP9())
                    )
                  )
                )
              )
            )
        )
      )
    )
  );
}

/** Omit generic dispatch when the export table is known to contain the custom CLI entry. */
export function xaBeA64TrampStartIrOpts(cliMainP: unknown): unknown {
  return xaBeA64TrampStartIrOptsDd(cliMainP, true);
}

/** Part 1 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Helper: a64_cstr_eq(x0=s1, x1=s2) -> x0=1|0. */
// local
function xaBeA64TrampStartIrP1(): unknown {
  return xaStdParseLisp("(lbl\"a64_cstr_eq\")(movz 2 0 0)(lbl\".La_ceq_lp\")(ldr-rb 3 0 2 0)(ldr-rb 4 1 2 0)(cmp-r 3 4)(bcond\"ne\"\".La_ceq_no\")(add-i 2 2 1)(cbnz 3\".La_ceq_lp\")(movz 0 1 0)(ret)(lbl\".La_ceq_no\")(movz 0 0 0)(ret)(lbl\"a64_write_cstr_raw\")(movn 2 0 0)(lbl\".La_wcr_lp\")(add-i 2 2 1)(ldr-rb 3 1 2 0)(cbnz 3\".La_wcr_lp\")(movz 8 64 0)(svc 0)(ret)(lbl\"a64_write_u64\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(str-x 0 31 0)(mov-rr 3 29)(movz 4 10 0)(movz 5 0 0)(lbl\".La_wu_lp\")(udiv 6 1 4)(msub 7 6 4 1)(add-i 7 7 48)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(mov-rr 1 6)(cbnz 1\".La_wu_lp\")(lbl\".La_wu_pad\")(cmp-r 5 2)(bcond\"ge\"\".La_wu_wr\")(movz 7 48 0)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(b\".La_wu_pad\")(lbl\".La_wu_wr\")(ldr-x 0 31 0)(mov-rr 1 3)(mov-rr 2 5)(movz 8 64 0)(svc 0)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"a64_gc_kv\")(mov-rr 21 30)(movz 0 2 0)(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 19)(movz 2 1 0)(mov-rr 30 21)(b\"a64_write_u64\")(lbl\"_start\")(ldr-x 19 31 0)(add-i 20 31 8)(adr-lbl 16\"rt_cli_argc\")(str-x 19 16 0)(adr-lbl 16\"rt_cli_argv\")(str-x 20 16 0)(add-i 0 19 1)(add-r-lsl 0 20 0 3)(adr-lbl 16\"rt_cli_envp\")(str-x 0 16 0)(bl\"a64_detect_cpu_features\")(movz 21 64 1)(movz 23 0 0)(movz 22 1 0)(lbl\".La_m4a_arg_lp\")(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 1)(cmp-i 0 45)(bcond\"eq\"\".La_m4a_arg_dd\")(cmp-i 0 115)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_dd\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_dn\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_sbworker\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_m4a_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"rt_opt_sbworker\")(str-x 16 17 0)(b\".La_m4a_arg_nx\")(lbl\".La_m4a_chk_gcsz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_sz\")(add-i 22 22 1)(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)");
}

/** Part 2 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), continuing into: Allocate 131072B TC via mmap (syscall 222 on Linux AArch64). */
// local
function xaBeA64TrampStartIrP2(): unknown {
  return xaStdParseLisp("(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(movz 4 16384 1)(lbl\".La_m4a_num_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 48)(bcond\"lt\"\".La_m4a_num_dn\")(cmp-i 2 57)(bcond\"gt\"\".La_m4a_num_dn\")(cmp-i 1 18)(bcond\"lt\"\".La_m4a_num_dig\")(mov-rr 0 4)(b\".La_m4a_num_nx\")(lbl\".La_m4a_num_dig\")(sub-i 2 2 48)(mul 0 0 3)(add-r 0 0 2)(cmp-r 0 4)(bcond\"le\"\".La_m4a_num_nx\")(mov-rr 0 4)(lbl\".La_m4a_num_nx\")(add-i 1 1 1)(b\".La_m4a_num_lp\")(lbl\".La_m4a_num_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_m4a_arg_nx\")(movz 3 1 1)(cmp-r 0 3)(bcond\"cs\"\".La_m4a_num_ok\")(mov-rr 0 3)(lbl\".La_m4a_num_ok\")(add-i 0 0 4095)(and-bm 21 0 52 51)(movz 23 1 0)(lbl\".La_m4a_arg_nx\")(add-i 22 22 1)(b\".La_m4a_arg_lp\")(lbl\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 2 1)(movz 2 3 0)(movz 3 34 0)(movn 4 0 0)(movz 5 0 0)(movz 8 222 0)(svc 0)(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(mov-rr 28 0)(str-x 28 28 0)(msr-tpidr 28)(add-i12 16 28 15)(movz 17 7 0)(str-x 17 16 4040)(mov-rr 0 21)(bl\"rt_w1s_init_heap\")(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(add-r 1 0 21)(str-x 0 28 16)(str-x 1 28 24)(str-x 21 28 32)(mov-rr 27 0)(mov-rr 26 1)(cmp-i 23 0)(bcond\"eq\"\".La_m4a_semi_ok\")(adr-lbl 16\"rt_semi_size\")(str-x 21 16 0)(lbl\".La_m4a_semi_ok\")(mov-rr 0 31)(sub-i12 0 0 1536)(str-x 0 28 504)(adr-lbl 0\"rt_str_empty\")(add-i 0 0 2)(adr-lbl 16\"rt_val_empty_str\")(str-x 0 16 0)(movz 29 0 0)(movz 30 0 0)(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(movz 16 4 0)(stur-x 16 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(stur-x 16 29 -24)(stur-x 16 29 -32)(stur-x 16 29 -40)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)");
}

/** Initialize telemetry, the top-level program and argv, then look up the custom CLI entry. */
// local
function xaBeA64TrampStartIrP3Opts(cliMainP: unknown, ddP: unknown): unknown {
  return xaAppendFast(
    [
      [sym("bl"), "rt_sigaction_ign_pipe"],
      [sym("bl"), "rt_init_main_stk"],
      [sym("bl"), "rt_cli_env_telemetry"],
      [sym("tbz"), 0n, 0n, ".La_env_nogc"],
      [sym("movz"), 16n, 1n, 0n],
      [sym("adr-lbl"), 17n, "a64_opt_gcstats"],
      [sym("str-x"), 16n, 17n, 0n],
      [sym("lbl"), ".La_env_nogc"],
      [sym("tbz"), 0n, 1n, ".La_env_noprof"],
      [sym("movz"), 16n, 1n, 0n],
      [sym("adr-lbl"), 17n, "a64_opt_profile"],
      [sym("str-x"), 16n, 17n, 0n],
      [sym("adr-lbl"), 17n, "a64_opt_profjson"],
      [sym("str-x"), 16n, 17n, 0n],
      [sym("lbl"), ".La_env_noprof"],
      [sym("adr-lbl"), 0n, "a64_str_t_raw"],
      [sym("movz"), 1n, 1n, 0n],
      [sym("bl"), "rt_intern_buf"],
      [sym("adr-lbl"), 16n, "rt_val_t"],
      [sym("str-x"), 0n, 16n, 0n]
    ],
    xaAppendFast(
      (
        al_truthy(ddP)
          ? [
            [sym("movz"), 23n, 1n, 0n],
            [sym("adr-lbl"), 16n, "rt_cli_argc"],
            [sym("ldr-x"), 24n, 16n, 0n],
            [sym("adr-lbl"), 16n, "rt_cli_argv"],
            [sym("ldr-x"), 25n, 16n, 0n],
            [sym("lbl"), ".La_cli_dd_find"],
            [sym("cmp-r"), 23n, 24n],
            [sym("bcond"), "ge", ".La_cli_dd_done"],
            [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
            [sym("ldr-x"), 0n, 16n, 0n],
            [sym("cmp-i"), 0n, 0n],
            [sym("bcond"), "eq", ".La_cli_dd_done"],
            [sym("adr-lbl"), 1n, "a64_fl_dashdash"],
            [sym("bl"), "a64_cstr_eq"],
            [sym("cmp-i"), 0n, 0n],
            [sym("bcond"), "ne", ".La_cli_dd_found"],
            [sym("add-i"), 23n, 23n, 1n],
            [sym("b"), ".La_cli_dd_find"],
            [sym("lbl"), ".La_cli_dd_found"],
            [sym("add-i"), 23n, 23n, 1n],
            [sym("sub-i"), 24n, 24n, 1n],
            [sym("lbl"), ".La_cli_dd_build"],
            [sym("cmp-r"), 24n, 23n],
            [sym("bcond"), "lt", ".La_cli_dd_done"],
            [sym("add-r-lsl"), 16n, 25n, 24n, 3n],
            [sym("ldr-x"), 0n, 16n, 0n],
            [sym("bl"), "rt_w1s_str_from_cstr"],
            [sym("adr-lbl"), 16n, "rt_user_cli_list"],
            [sym("ldr-x"), 1n, 16n, 0n],
            [sym("bl"), "rt_b_cons"],
            [sym("adr-lbl"), 16n, "rt_user_cli_list"],
            [sym("str-x"), 0n, 16n, 0n],
            [sym("sub-i"), 24n, 24n, 1n],
            [sym("b"), ".La_cli_dd_build"],
            [sym("lbl"), ".La_cli_dd_done"]
          ]
          : null
      ),
      [
        [sym("bl"), "xa_init_program"],
        [sym("bl"), "rt_freeze_const_globals"],
        [sym("adr-lbl"), 16n, "rt_opt_sbworker"],
        [sym("ldr-x"), 16n, 16n, 0n],
        [sym("cmp-i"), 16n, 0n],
        [sym("bcond"), "eq", ".La_cli_sbw_done"],
        [sym("bl"), "rt_sandbox_worker_main"],
        [sym("b"), ".La_cli_exit0"],
        [sym("lbl"), ".La_cli_sbw_done"],
        [sym("adr-lbl"), 0n, "xa_exports_table"],
        [sym("adr-lbl"), 1n, "a64_cstr_xa_cli_main"],
        [sym("bl"), "rt_find_export"],
        [sym("cmp-i"), 0n, 0n],
        [sym("bcond"), "eq", (al_truthy(cliMainP) ? ".La_cli_exit0" : ".La_cli_nocli")],
        [sym("movz"), 1n, 0n, 0n],
        [sym("mov-rr"), 2n, 31n],
        [sym("bl"), "rt_call_clo"],
        [sym("mov-rr"), 25n, 0n],
        [sym("b"), ".La_cli_after_call"]
      ]
    )
  );
}

/** Without a custom CLI, validate and scan the native runtime options. */
// local
function xaBeA64TrampStartCliScanIr(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_nocli\")(bl\"rt_cli_validate_flags\")(movz 23 1 0)(adr-lbl 16\"rt_cli_argc\")(ldr-x 24 16 0)(adr-lbl 16\"rt_cli_argv\")(ldr-x 25 16 0)(lbl\".La_cli_fl_lp\")(cmp-r 23 24)(bcond\"ge\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_dn\")(adr-lbl 1\"a64_fl_dashdash\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_gcstats\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"a64_opt_gcstats\")(str-x 16 17 0)(b\".La_cli_fl_nx\")");
}

/** Part 4 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --gc-size / --gc-thresh / -s (skip value). */
// local
function xaBeA64TrampStartIrP4(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_chk_gcsz\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_cli_chk_raw\")(ldr-b 0 9 1)(cmp-i 0 115)(bcond\"ne\"\".La_cli_chk_gcsz2\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_cli_skip_val\")(b\".La_cli_chk_raw\")(lbl\".La_cli_chk_gcsz2\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_skip_val\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_raw\")(lbl\".La_cli_skip_val\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_raw\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_raw\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_call\")(movz 16 1 0)(adr-lbl 17\"a64_opt_raw\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_call\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_call\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_arg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_call_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_arg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_arg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_iarg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_iarg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_intarg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_args\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_string_to_number\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")");
}

/** Part 5 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --args. */
// local
function xaBeA64TrampStartIrP5(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_chk_args\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_args\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_bench\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_parse_lisp\")(bl\"rt_cli_args_list\")(stur-x 0 29 -32)(lbl\".La_cli_args_lp\")(ldur-x 0 29 -32)(and-bm 16 0 0 2)(cmp-i 16 1)(bcond\"ne\"\".La_cli_fl_nx\")(bl\"rt_b_car\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(ldur-x 0 29 -32)(bl\"rt_b_cdr\")(stur-x 0 29 -32)(b\".La_cli_args_lp\")(lbl\".La_cli_chk_bench\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_bench\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(lbl\".La_cli_bn_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 0)(bcond\"eq\"\".La_cli_bn_dn\")(sub-i 2 2 48)(cmp-i 2 9)(bcond\"hi\"\".La_cli_bad\")(mul 0 0 3)(add-r 0 0 2)(add-i 1 1 1)(cmp-i 1 18)(bcond\"hi\"\".La_cli_bad\")(b\".La_cli_bn_lp\")(lbl\".La_cli_bn_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_cli_bad\")(adr-lbl 16\"a64_opt_bench\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_do_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg2\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnfilearg\")(lbl\".La_cli_do_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_alnfilearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnfilearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnmanifest\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")");
}

/** Part 6 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --aln-manifest. */
// local
function xaBeA64TrampStartIrP6(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_chk_alnmanifest\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnmanifest\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_out\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_manifest\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_out\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_out\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelf\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_out_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelf\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelf\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelfhex\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelfhex\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelfhex\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_jitaln\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_jitaln\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_jitaln\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_prof\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_jit_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_prof\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_profj\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_profj\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profjson\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_fmtprog\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(adr-lbl 17\"a64_opt_profjson\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_fmtprog\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_fmtprog\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_compd\")(movz 16 1 0)(adr-lbl 17\"a64_opt_fmtprog\")(str-x 16 17 0)(b\".La_cli_fl_nx\")");
}

/** Part 7 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --compile-daemon. */
// local
function xaBeA64TrampStartIrP7(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_chk_compd\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_compd\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rinit\")(movz 16 1 0)(adr-lbl 17\"a64_opt_compd\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rinit\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rinit\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rstep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rinit\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rstep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rstep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rreply\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rstep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rreply\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rreply\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_tsep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rreply\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_tsep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_tsep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_sfile\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_tsep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_sfile\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_sfile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_nx\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_sfile\")(str-x 0 16 0)(lbl\".La_cli_fl_nx\")(add-i 23 23 1)(b\".La_cli_fl_lp\")(lbl\".La_cli_fl_dn\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 0 16 0)(bl\"rt_b_reverse\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(movz 25 7 0)(adr-lbl 16\"a64_opt_compd\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dorepl\")(bl\"rt_cli_run_comp_daemon\")(b\".La_cli_after_call\")");
}

/** Part 8 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Dispatch --repl-init if specified. */
// local
function xaBeA64TrampStartIrP8(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_chk_dorepl\")(adr-lbl 16\"a64_opt_rinit\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_rstep\")(ldr-x 1 16 0)(adr-lbl 16\"a64_opt_rreply\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_tsep\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_sfile\")(ldr-x 4 16 0)(adr-lbl 16\"a64_opt_raw\")(ldr-x 5 16 0)(bl\"rt_cli_run_repl\")(b\".La_cli_after_call\")(lbl\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_jit_cstr\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_docall\")(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 2 16 0)(bl\"rt_w2s_jit_cli_exec\")(stur-x 0 29 -24)(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(b\".La_cli_print_res\")(lbl\".La_cli_chk_docall\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(adr-lbl 0\"xa_exports_table\")(bl\"rt_find_export\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_bad_call\")(stur-x 0 29 -16)(adr-lbl 16\"a64_opt_bench\")(ldr-x 23 16 0)(cmp-i 23 0)(bcond\"gt\"\".La_cli_have_it\")(movz 23 1 0)(lbl\".La_cli_have_it\")(mov-rr 24 23)(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_blp\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t0\")(movz 8 113 0)(svc 0)(lbl\".La_cli_blp\")(ldur-x 0 29 -16)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_apply_list\")(stur-x 0 29 -24)(sub-i 23 23 1)(cmp-i 23 0)(bcond\"gt\"\".La_cli_blp\")(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_print_res\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t1\")(movz 8 113 0)(svc 0)(adr-lbl 16\"a64_bench_t0\")(adr-lbl 17\"a64_bench_t1\")(ldr-x 0 17 0)(ldr-x 1 16 0)(sub-r 0 0 1)(movz 2 51712 0)(movk 2 15258 1)(mul 0 0 2)(ldr-x 1 17 8)(ldr-x 2 16 8)(sub-r 1 1 2)(add-r 0 0 1)(movz 2 1000 0)(mul 1 24 2)(udiv 0 0 1)(udiv 23 0 2)(msub 24 23 2 0)(movz 0 2 0)(adr-lbl 1\"a64_msg_bench_pfx\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 23)(movz 2 1 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_dot\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 24)(movz 2 3 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")");
}

/** Emit/print the generic call result, clean up any JIT buffer, then emit the common epilogue. */
// local
function xaBeA64TrampStartIrP9(): unknown {
  return xaAppendFast(xaBeA64TrampStartResultIr(), xaBeA64TrampStartExitIr());
}

/** Emit the generic dispatcher's result and release any CLI-owned JIT buffer. */
// local
function xaBeA64TrampStartResultIr(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_print_res\")(ldur-x 0 29 -24)(adr-lbl 16\"a64_opt_fmtprog\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_use_raw\")(movz 1 2 0)(b\".La_cli_raw_ok\")(lbl\".La_cli_use_raw\")(adr-lbl 16\"a64_opt_raw\")(ldr-x 1 16 0)(lbl\".La_cli_raw_ok\")(adr-lbl 16\"a64_opt_out_cstr\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(ldr-x 4 16 0)(bl\"rt_cli_emit_result\")(bl\"rt_w2s_jit_cli_cleanup\")");
}

/** Share profile/GC reports, process exit, and startup failure handling across CLI layouts. */
// local
function xaBeA64TrampStartExitIr(): unknown {
  return xaStdParseLisp("(lbl\".La_cli_after_call\")(adr-lbl 16\"a64_opt_profile\")(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_profjson\")(ldr-x 1 16 0)(orr-r 16 0 1)(cmp-i 16 0)(bcond\"eq\"\".La_cli_chk_gcst\")(mov-rr 0 1)(bl\"rt_print_profile\")(lbl\".La_cli_chk_gcst\")(adr-lbl 16\"a64_opt_gcstats\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_exit_ret\")(ldr-x 19 28 144)(ldr-x 2 28 152)(add-r 19 19 2)(adr-lbl 1\"a64_msg_gccoll_pfx\")(bl\"a64_gc_kv\")(ldr-x 19 28 144)(adr-lbl 1\"a64_msg_gc_minor\")(bl\"a64_gc_kv\")(ldr-x 19 28 152)(adr-lbl 1\"a64_msg_gc_major\")(bl\"a64_gc_kv\")(ldr-x 19 28 160)(ldr-x 2 28 16)(sub-r 3 27 2)(add-r 19 19 3)(adr-lbl 1\"a64_msg_gc_alloc\")(bl\"a64_gc_kv\")(ldr-x 19 28 168)(adr-lbl 1\"a64_msg_gc_live\")(bl\"a64_gc_kv\")(adr-lbl 16\"rt_weak_swept\")(ldr-x 19 16 0)(adr-lbl 1\"a64_msg_gc_wswept\")(bl\"a64_gc_kv\")(movz 20 4432 0)(movk 20 1 1)(add-r 20 28 20)(ldr-x 19 20 0)(adr-lbl 1\"a64_msg_gc_tpeak\")(bl\"a64_gc_kv\")(ldr-x 19 20 8)(adr-lbl 1\"a64_msg_gc_plos\")(bl\"a64_gc_kv\")(ldr-x 19 20 16)(adr-lbl 1\"a64_msg_gc_apeak\")(bl\"a64_gc_kv\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")(lbl\".La_cli_exit_ret\")(and-bm 16 25 0 2)(cmp-i 16 0)(bcond\"ne\"\".La_cli_exit0\")(movz 16 3 0)(asrv 0 25 16)(movz 8 94 0)(svc 0)(lbl\".La_cli_exit0\")(movz 0 0 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad_call\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_call\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_cli\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(movz 8 94 0)(svc 0)(lbl\".La_m4a_oom\")(movz 0 2 0)(adr-lbl 1\"a64_msg_init_oom\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)");
}

/**
 * Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
 * `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
 */
export function xaBeA64TrampCoreIr(): unknown {
  return xaAppendFast(
    xaBeA64TrampCoreIrP1(),
    xaAppendFast(
      xaBeA64TrampCoreIrP2(),
      xaAppendFast(xaBeA64TrampCoreIrP3(), xaAppendFast(xaBeA64TrampCoreIrP4(), xaBeA64TrampCoreIrP5()))
    )
  );
}

/** Part 1 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: GC entrypoint (counted N=4 frame saving x19..x22). */
// local
function xaBeA64TrampCoreIrP1(): unknown {
  return [
    [sym("lbl"), "rt_gc_entry"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("movz"), 16n, 4n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("stur-x"), 22n, 29n, -40n],
    [sym("bl"), "rt_gc_run"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldp-off"), 22n, 21n, 29n, -5n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), "rt_call_clo"],
    [sym("and-bm"), 16n, 0n, 0n, 2n],
    [sym("cmp-i"), 16n, 4n],
    [sym("bcond"), "ne", "rt_err_notfn"],
    [sym("ldur-x"), 10n, 0n, 4n],
    [sym("ldur-x"), 11n, 0n, 12n],
    [sym("cmn-i"), 11n, 1n],
    [sym("bcond"), "ne", ".La_cclo_fixed"],
    [sym("mov-rr"), 9n, 0n],
    [sym("mov-rr"), 0n, 1n],
    [sym("mov-rr"), 1n, 2n],
    [sym("br"), 10n],
    [sym("lbl"), ".La_cclo_fixed"],
    [sym("cmp-r"), 1n, 11n],
    [sym("bcond"), "ne", "rt_err_arity_clo"],
    [sym("mov-rr"), 9n, 0n],
    [sym("cmp-i"), 1n, 8n],
    [sym("bcond"), "le", ".La_cclo_regs"],
    [sym("sub-i"), 12n, 1n, 8n],
    [sym("cmp-i"), 12n, 1024n],
    [sym("bcond"), "hi", "rt_err_arity"],
    [sym("str-x"), 12n, 28n, 200n],
    [sym("add-i"), 13n, 28n, 512n],
    [sym("add-i"), 14n, 2n, 64n],
    [sym("movz"), 15n, 0n, 0n],
    [sym("lbl"), ".La_cclo_xloop"],
    [sym("cmp-r"), 15n, 12n],
    [sym("bcond"), "cs", ".La_cclo_regs"],
    [sym("add-r-lsl"), 16n, 14n, 15n, 3n],
    [sym("ldr-x"), 17n, 16n, 0n],
    [sym("add-r-lsl"), 16n, 13n, 15n, 3n],
    [sym("str-x"), 17n, 16n, 0n],
    [sym("add-i"), 15n, 15n, 1n],
    [sym("b"), ".La_cclo_xloop"],
    [sym("lbl"), ".La_cclo_regs"],
    [sym("mov-rr"), 12n, 2n],
    [sym("mov-rr"), 13n, 1n],
    [sym("cmp-i"), 13n, 1n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 0n, 12n, 0n],
    [sym("cmp-i"), 13n, 2n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 1n, 12n, 8n],
    [sym("cmp-i"), 13n, 3n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 2n, 12n, 16n],
    [sym("cmp-i"), 13n, 4n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 3n, 12n, 24n],
    [sym("cmp-i"), 13n, 5n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 4n, 12n, 32n],
    [sym("cmp-i"), 13n, 6n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 5n, 12n, 40n],
    [sym("cmp-i"), 13n, 7n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 6n, 12n, 48n],
    [sym("cmp-i"), 13n, 8n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 7n, 12n, 56n],
    [sym("lbl"), ".La_cclo_go"],
    [sym("br"), 10n],
    [sym("lbl"), "rt_tail_guard"],
    [sym("adr-lbl"), 12n, "rt_tail_guard_ret"],
    [sym("cmp-r"), 30n, 12n],
    [sym("bcond"), "ne", ".La_tg_push_new"],
    [sym("cbz"), 11n, ".La_tg_go"],
    [sym("cmp-i"), 11n, 1n],
    [sym("bcond"), "ne", ".La_tg_upd_b"],
    [sym("ldur-x"), 14n, 29n, -16n],
    [sym("movz"), 15n, 65532n, 0n],
    [sym("movk"), 15n, 255n, 1n],
    [sym("and-r"), 13n, 14n, 15n],
    [sym("ubfm"), 13n, 13n, 39n, 38n],
    [sym("ubfm"), 14n, 14n, 24n, 63n],
    [sym("ubfm"), 14n, 14n, 40n, 39n],
    [sym("orr-r"), 14n, 14n, 13n],
    [sym("movz"), 15n, 256n, 1n],
    [sym("orr-r"), 14n, 14n, 15n],
    [sym("stur-x"), 14n, 29n, -16n],
    [sym("b"), ".La_tg_go"],
    [sym("lbl"), ".La_tg_upd_b"]
  ];
}

/** Part 2 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: code in 2..23: set bit `code` in mask_B. */
// local
function xaBeA64TrampCoreIrP2(): unknown {
  return xaStdParseLisp("(movz 13 1 0)(lslv 13 13 11)(ldur-x 14 29 -16)(orr-r 14 14 13)(stur-x 14 29 -16)(lbl\".La_tg_go\")(br 10)(lbl\".La_tg_push_new\")(cbz 11\".La_tg_push\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_init_b\")(movz 11 256 1)(b\".La_tg_push\")(lbl\".La_tg_init_b\")(movz 13 1 0)(lslv 11 13 11)(lbl\".La_tg_push\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 16)(movz 16 0 0)(stur-x 16 29 -8)(stur-x 11 29 -16)(blr 10)(lbl\"rt_tail_guard_ret\")(ldur-x 14 29 -16)(movz 15 65532 0)(movk 15 255 1)(and-r 12 14 15)(movz 11 0 0)(lbl\".La_tg_p1_lp\")(cbz 12\".La_tg_p2\")(tbz 12 0\".La_tg_p1_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p1_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p1_lp\")(lbl\".La_tg_p2\")(tbz 14 24\".La_tg_p3\")(movz 11 1 0)(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3\")(ubfm 12 14 25 63)(movz 11 0 0)(lbl\".La_tg_p3_lp\")(cbz 12\".La_tg_done\")(tbz 12 0\".La_tg_p3_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p3_lp\")(lbl\".La_tg_done\")(str-x 31 28 224)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_tail_guard_chk\")(str-x 31 28 224)(cbz 11\".La_tg_ok\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_c6\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(b\"rt_err_i64_val\")(lbl\".La_tg_c6\")(cmp-i 11 6)(bcond\"ne\"\".La_tg_c17\")(cmp-i 0 7)(bcond\"eq\"\".La_tg_ok\")(and-bm 17 0 0 2)(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c17\")(cmp-i 11 17)(bcond\"ne\"\".La_tg_c7\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c7\")(cmp-i 11 7)(bcond\"ne\"\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 104)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 11 3)(bcond\"ne\"\".La_tg_t4\")(cmp-i 17 2)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t4\")(cmp-i 11 4)(bcond\"ne\"\".La_tg_t5\")(cmp-i 17 3)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t5\")(cmp-i 11 5)(bcond\"ne\"\".La_tg_t9\")");
}

/** Part 3 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), continuing into: Vector closure trampoline: rt_call_clo_vec(x0=clo, x1=args_vec) -> x0... */
// local
function xaBeA64TrampCoreIrP3(): unknown {
  return xaStdParseLisp("(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t9\")(cmp-i 11 9)(bcond\"ne\"\".La_tg_t18\")(cmp-i 17 4)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t18\")(cmp-i 11 18)(bcond\"ne\"\".La_tg_sub\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_sub\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 11 2)(bcond\"ne\"\".La_tg_s8\")(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s8\")(cmp-i 11 8)(bcond\"ne\"\".La_tg_s10\")(cmp-i 17 168)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s10\")(cmp-i 11 10)(bcond\"ne\"\".La_tg_s11\")(cmp-i 17 200)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s11\")(cmp-i 11 11)(bcond\"ne\"\".La_tg_s12\")(cmp-i 17 72)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s12\")(cmp-i 11 12)(bcond\"ne\"\".La_tg_s13\")(cmp-i 17 136)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s13\")(cmp-i 11 13)(bcond\"ne\"\".La_tg_s14\")(cmp-i 17 56)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s14\")(cmp-i 11 14)(bcond\"ne\"\".La_tg_s15\")(cmp-i 17 88)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s15\")(cmp-i 11 15)(bcond\"ne\"\".La_tg_s16\")(cmp-i 17 184)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s16\")(cmp-i 11 16)(bcond\"ne\"\".La_tg_s19\")(cmp-i 17 248)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s19\")(cmp-i 11 19)(bcond\"ne\"\".La_tg_s20\")(cmp-i 17 176)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s20\")(cmp-i 11 20)(bcond\"ne\"\".La_tg_s21\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s21\")(cmp-i 11 21)(bcond\"ne\"\".La_tg_s22\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s22\")(cmp-i 11 22)(bcond\"ne\"\".La_tg_s23\")(cmp-i 17 64)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s23\")(cmp-i 11 23)(bcond\"ne\"\"rt_err_type\")(cmp-i 17 96)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_ok\")(ret)(lbl\"rt_call_clo_vec\")(and-bm 16 0 0 2)(cmp-i 16 4)(bcond\"ne\"\"rt_err_notfn\")(and-bm 16 1 0 2)(cmp-i 16 5)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 16 1 -5)(and-bm 16 16 61 4)(cmp-i 16 104)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 10 0 4)(ldur-x 11 0 12)(ldur-x 12 1 3)(add-i 13 1 11)(cmp-i 12 1032)(bcond\"hi\"\"rt_err_arity\")(cmn-i 11 1)(bcond\"eq\"\".La_ccv_var\")");
}

/** Part 4 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: Fixed-arity tail-jump path. */
// local
function xaBeA64TrampCoreIrP4(): unknown {
  return xaStdParseLisp("(cmp-r 12 11)(bcond\"ne\"\".La_ccv_arerr\")(mov-rr 9 0)(cmp-i 12 8)(bcond\"le\"\".La_ccv_regs\")(sub-i 14 12 8)(str-x 14 28 200)(add-i 15 28 512)(add-i 16 13 64)(movz 17 0 0)(lbl\".La_ccv_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_ccv_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_ccv_xlp\")(lbl\".La_ccv_regs\")(cmp-i 12 1)(bcond\"lt\"\".La_ccv_go\")(ldr-x 0 13 0)(cmp-i 12 2)(bcond\"lt\"\".La_ccv_go\")(ldr-x 1 13 8)(cmp-i 12 3)(bcond\"lt\"\".La_ccv_go\")(ldr-x 2 13 16)(cmp-i 12 4)(bcond\"lt\"\".La_ccv_go\")(ldr-x 3 13 24)(cmp-i 12 5)(bcond\"lt\"\".La_ccv_go\")(ldr-x 4 13 32)(cmp-i 12 6)(bcond\"lt\"\".La_ccv_go\")(ldr-x 5 13 40)(cmp-i 12 7)(bcond\"lt\"\".La_ccv_go\")(ldr-x 6 13 48)(cmp-i 12 8)(bcond\"lt\"\".La_ccv_go\")(ldr-x 7 13 56)(lbl\".La_ccv_go\")(br 10)(lbl\".La_ccv_arerr\")(mov-rr 1 12)(b\"rt_err_arity_clo\")(lbl\".La_ccv_var\")(orr-bm 14 12 0 0)(add-i 15 14 1)(movz 16 3 0)(lslv 15 15 16)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"eq\"\".La_ccv_stk_ok\")(add-i 16 16 16)(add-r 16 16 15)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(lbl\".La_ccv_stk_ok\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-ext 31 31 15)(stur-x 14 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(movz 15 0 0)(lbl\".La_ccv_vlp\")(cmp-r 15 12)(bcond\"cs\"\".La_ccv_vcall\")(add-r-lsl 16 13 15 3)(ldr-x 17 16 0)(movz 16 3 0)(lslv 16 15 16)(add-ext 16 31 16)(str-x 17 16 0)(add-i 15 15 1)(b\".La_ccv_vlp\")(lbl\".La_ccv_vcall\")(mov-rr 9 0)(mov-rr 0 12)(mov-rr 1 31)(blr 10)(ldr-x 16 28 224)(cmp-r 16 29)(bcond\"ne\"\".La_ccv_nomv\")(ldr-x 16 29 0)(str-x 16 28 224)(lbl\".La_ccv_nomv\")(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_clone_thread\")(and-bm 2 2 60 59)(sub-i 9 2 32)(str-x 0 9 0)(str-x 1 9 8)(str-x 3 9 16)(str-x 31 9 24)");
}

/** Part 5 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: clone(CLONE_VM|CLONE_FS|CLONE_FILES|CLONE_SIGHAND|CLONE_THREAD|CLONE_... */
// local
function xaBeA64TrampCoreIrP5(): unknown {
  return xaStdParseLisp("(movz 0 3840 0)(movk 0 5 1)(mov-rr 1 9)(movz 2 0 0)(movz 3 0 0)(movz 4 0 0)(movz 8 220 0)(svc 0)(cmp-i 0 0)(bcond\"eq\"\".La_clone_child\")(ret)(lbl\".La_clone_child\")(ldr-x 9 31 0)(ldr-x 0 31 8)(ldr-x 28 31 16)(add-i 31 31 32)(msr-tpidr 28)(str-x 28 28 0)(movz 29 0 0)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)(ldr-x 27 28 16)(ldr-x 26 28 24)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"ne\"\".La_clone_sg_ok\")(sub-i12 16 31 64)(str-x 16 28 504)(lbl\".La_clone_sg_ok\")(blr 9)(movz 0 0 0)(movz 8 93 0)(svc 0)");
}

/**
 * Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
 * `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
 */
export function xaBeA64TrampTryIr(): unknown {
  return xaBeA64TrampTryIrOpts(null);
}

/**
 * Emit the AArch64 try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
 * (ffi-cleanup-top) at try entry in the free frame slot [x29-248] and, when the try catches a trap, unwinds the
 * c-str buffers marshaled inside the thunk back to that saved top (static builds keep the plain trampoline).
 */
export function xaBeA64TrampTryIrOpts(ffiP: unknown): unknown {
  return xaAppendFast(
    xaBeA64TrampTryIrA(),
    xaAppendFast(
      (
        al_truthy(ffiP)
          ? [[sym("add-i12"), 16n, 28n, 17n], [sym("ldr-x"), 16n, 16n, 432n], [sym("stur-x"), 16n, 29n, -248n]]
          : null
      ),
      xaAppendFast(
        xaBeA64TrampTryIrB(),
        xaAppendFast((al_truthy(ffiP) ? xaBeA64TrampTryFfiUnwind() : null), xaBeA64TrampTryIrC())
      )
    )
  );
}

/** On a caught trap, unwind the c-str cleanup list (TC[70064]) back to the top saved at try entry. */
export function xaBeA64TrampTryFfiUnwind(): unknown {
  return [
    [sym("add-i12"), 16n, 28n, 17n],
    [sym("ldr-x"), 16n, 16n, 432n],
    [sym("ldur-x"), 0n, 29n, -248n],
    [sym("cmp-r"), 16n, 0n],
    [sym("bcond"), "eq", ".La_try_noffi"],
    [sym("bl"), "rt_ffi_cleanup_unwind"],
    [sym("lbl"), ".La_try_noffi"]
  ];
}

/** Try trampoline segment A: rt_b_xa_try entry, frame setup, and the callee-saved register and TC state saves. */
export function xaBeA64TrampTryIrA(): unknown {
  return [
    [sym("lbl"), "rt_b_xa_try"],
    [sym("ldr-x"), 16n, 28n, 320n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_try_mok"],
    [sym("cmp-i"), 16n, 3n],
    [sym("bcond"), "ne", ".La_try_nested_err"],
    [sym("lbl"), ".La_try_mok"],
    [sym("and-bm"), 16n, 0n, 0n, 2n],
    [sym("cmp-i"), 16n, 4n],
    [sym("bcond"), "ne", ".La_try_notfn"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 320n],
    [sym("movz"), 16n, 6n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stur-x"), 19n, 29n, -16n],
    [sym("stur-x"), 20n, 29n, -24n],
    [sym("stur-x"), 21n, 29n, -32n],
    [sym("stur-x"), 22n, 29n, -40n],
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -56n],
    [sym("stur-x"), 23n, 29n, -64n],
    [sym("stur-x"), 24n, 29n, -72n],
    [sym("stur-x"), 25n, 29n, -80n],
    [sym("stur-d"), 8n, 29n, -88n],
    [sym("stur-d"), 9n, 29n, -96n],
    [sym("stur-d"), 10n, 29n, -104n],
    [sym("stur-d"), 11n, 29n, -112n],
    [sym("stur-d"), 12n, 29n, -120n],
    [sym("stur-d"), 13n, 29n, -128n],
    [sym("stur-d"), 14n, 29n, -136n],
    [sym("stur-d"), 15n, 29n, -144n],
    [sym("ldr-x"), 16n, 28n, 320n],
    [sym("stur-x"), 16n, 29n, -152n],
    [sym("ldr-x"), 16n, 28n, 344n],
    [sym("stur-x"), 16n, 29n, -160n],
    [sym("ldr-x"), 16n, 28n, 352n],
    [sym("stur-x"), 16n, 29n, -168n],
    [sym("ldr-x"), 16n, 28n, 360n],
    [sym("stur-x"), 16n, 29n, -176n],
    [sym("ldr-x"), 16n, 28n, 376n],
    [sym("stur-x"), 16n, 29n, -184n],
    [sym("ldr-x"), 16n, 28n, 384n],
    [sym("stur-x"), 16n, 29n, -192n],
    [sym("ldr-x"), 16n, 28n, 392n],
    [sym("stur-x"), 16n, 29n, -200n],
    [sym("ldr-x"), 16n, 28n, 208n],
    [sym("stur-x"), 16n, 29n, -208n],
    [sym("ldr-x"), 16n, 28n, 224n],
    [sym("stur-x"), 16n, 29n, -216n],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("stur-x"), 16n, 29n, -224n],
    [sym("ldr-x"), 16n, 28n, 496n],
    [sym("stur-x"), 16n, 29n, -240n],
    [sym("add-i12"), 17n, 28n, 15n],
    [sym("ldr-x"), 16n, 17n, 4056n],
    [sym("stur-x"), 16n, 29n, -232n]
  ];
}

/**
 * Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
 * rt_try_catch TC restore.
 */
export function xaBeA64TrampTryIrB(): unknown {
  return xaAppendFast(xaBeA64TrampTryIrBP1(), xaBeA64TrampTryIrBP2());
}

/** Part 1 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), continuing into: Install catch barrier record on [x28+208] BEFORE publishing new unwin... */
// local
function xaBeA64TrampTryIrBP1(): unknown {
  return xaStdParseLisp("(ldr-x 16 17 1960)(str-x 16 31 0)(ldr-x 16 17 4088)(str-x 16 31 8)(ldr-x 16 17 1968)(str-x 16 31 24)(add-i12 17 28 17)(ldr-x 16 17 64)(str-x 16 31 16)(ldr-x 16 17 24)(str-x 16 31 32)(ldr-x 16 17 32)(str-x 16 31 40)(ldr-x 16 17 40)(str-x 16 31 48)(ldr-x 16 17 48)(str-x 16 31 56)(ldr-x 16 17 56)(str-x 16 31 64)(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_try_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_try_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_try_cb_push\")(lbl\".La_try_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_try_cb_push\")(lbl\".La_try_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_try_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_try_catch\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(add-i12 17 28 17)(str-x 31 17 24)(str-x 31 17 32)(str-x 31 17 40)(str-x 31 17 48)(str-x 31 17 56)(str-x 31 17 64)(ldr-x 16 28 400)(add-i12 17 28 15)(str-x 16 17 1968)(sub-i12 16 31 256)(mov-rr 17 31)(cmp-r 16 17)(bcond\"cc\"\".La_try_nw\")(movz 16 0 0)(lbl\".La_try_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_try_fok\")(cmp-r 16 17)(bcond\"cs\"\".La_try_fok\")(mov-rr 16 17)(lbl\".La_try_fok\")(str-x 16 28 504)(movz 16 3 0)(str-x 16 28 320)(ldur-x 0 29 -48)(movz 1 0 0)(mov-rr 2 31)(bl\"rt_call_clo\")");
}

/** Part 2 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), starting at: Normal return. */
// local
function xaBeA64TrampTryIrBP2(): unknown {
  return [
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("ldur-x"), 16n, 29n, -152n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("ldur-x"), 16n, 29n, -160n],
    [sym("str-x"), 16n, 28n, 344n],
    [sym("ldur-x"), 16n, 29n, -168n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("ldur-x"), 16n, 29n, -176n],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("ldur-x"), 16n, 29n, -184n],
    [sym("str-x"), 16n, 28n, 376n],
    [sym("ldur-x"), 16n, 29n, -192n],
    [sym("str-x"), 16n, 28n, 384n],
    [sym("ldur-x"), 16n, 29n, -200n],
    [sym("str-x"), 16n, 28n, 392n],
    [sym("ldur-x"), 16n, 29n, -208n],
    [sym("str-x"), 16n, 28n, 208n],
    [sym("ldur-x"), 16n, 29n, -216n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 16n, 29n, -224n],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("ldur-x"), 16n, 29n, -240n],
    [sym("str-x"), 16n, 28n, 496n],
    [sym("add-i12"), 17n, 28n, 15n],
    [sym("ldr-x"), 16n, 31n, 0n],
    [sym("str-x"), 16n, 17n, 1960n],
    [sym("ldr-x"), 16n, 31n, 8n],
    [sym("str-x"), 16n, 17n, 4088n],
    [sym("ldr-x"), 16n, 31n, 24n],
    [sym("str-x"), 16n, 17n, 1968n],
    [sym("add-i12"), 17n, 28n, 17n],
    [sym("ldr-x"), 16n, 31n, 16n],
    [sym("str-x"), 16n, 17n, 64n],
    [sym("ldr-x"), 16n, 31n, 32n],
    [sym("str-x"), 16n, 17n, 24n],
    [sym("ldr-x"), 16n, 31n, 40n],
    [sym("str-x"), 16n, 17n, 32n],
    [sym("ldr-x"), 16n, 31n, 48n],
    [sym("str-x"), 16n, 17n, 40n],
    [sym("ldr-x"), 16n, 31n, 56n],
    [sym("str-x"), 16n, 17n, 48n],
    [sym("ldr-x"), 16n, 31n, 64n],
    [sym("str-x"), 16n, 17n, 56n],
    [sym("str-x"), 31n, 28n, 200n],
    [sym("adr-lbl"), 0n, "a64_str_ok_raw"],
    [sym("movz"), 1n, 2n, 0n],
    [sym("bl"), "rt_intern_buf"],
    [sym("stur-x"), 0n, 29n, -56n],
    [sym("b"), ".La_try_mkvec"],
    [sym("lbl"), "rt_try_catch"],
    [sym("ldr-x"), 29n, 28n, 344n],
    [sym("ldr-x"), 16n, 28n, 352n],
    [sym("mov-rr"), 31n, 16n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("ldur-x"), 20n, 29n, -24n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("ldur-x"), 22n, 29n, -40n],
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("ldur-x"), 16n, 29n, -152n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("ldur-x"), 16n, 29n, -160n],
    [sym("str-x"), 16n, 28n, 344n],
    [sym("ldur-x"), 16n, 29n, -168n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("ldur-x"), 16n, 29n, -176n],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("ldur-x"), 16n, 29n, -184n],
    [sym("str-x"), 16n, 28n, 376n],
    [sym("ldur-x"), 16n, 29n, -192n],
    [sym("str-x"), 16n, 28n, 384n],
    [sym("ldur-x"), 16n, 29n, -200n],
    [sym("str-x"), 16n, 28n, 392n],
    [sym("ldur-x"), 16n, 29n, -208n],
    [sym("str-x"), 16n, 28n, 208n],
    [sym("ldur-x"), 16n, 29n, -216n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 16n, 29n, -224n],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("ldur-x"), 16n, 29n, -240n],
    [sym("str-x"), 16n, 28n, 496n],
    [sym("add-i12"), 17n, 28n, 15n],
    [sym("ldr-x"), 16n, 31n, 0n],
    [sym("str-x"), 16n, 17n, 1960n],
    [sym("ldr-x"), 16n, 31n, 8n],
    [sym("str-x"), 16n, 17n, 4088n],
    [sym("ldr-x"), 16n, 31n, 24n],
    [sym("str-x"), 16n, 17n, 1968n],
    [sym("add-i12"), 17n, 28n, 17n],
    [sym("ldr-x"), 16n, 31n, 16n],
    [sym("str-x"), 16n, 17n, 64n],
    [sym("ldr-x"), 16n, 31n, 32n],
    [sym("str-x"), 16n, 17n, 24n],
    [sym("ldr-x"), 16n, 31n, 40n],
    [sym("str-x"), 16n, 17n, 32n],
    [sym("ldr-x"), 16n, 31n, 48n],
    [sym("str-x"), 16n, 17n, 40n],
    [sym("ldr-x"), 16n, 31n, 56n],
    [sym("str-x"), 16n, 17n, 48n],
    [sym("ldr-x"), 16n, 31n, 64n],
    [sym("str-x"), 16n, 17n, 56n],
    [sym("str-x"), 31n, 28n, 200n]
  ];
}

/** Try trampoline segment C: arena unwind, result vector build, epilogue, rt_bad_ret, and rt_unwind_return. */
export function xaBeA64TrampTryIrC(): unknown {
  return [
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4056n],
    [sym("ldur-x"), 17n, 29n, -232n],
    [sym("cmp-r"), 16n, 17n],
    [sym("bcond"), "ls", ".La_try_noar"],
    [sym("mov-rr"), 0n, 29n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("bl"), "rt_arena_unwind_to"],
    [sym("lbl"), ".La_try_noar"],
    [sym("adr-lbl"), 0n, "a64_str_err_raw"],
    [sym("movz"), 1n, 3n, 0n],
    [sym("bl"), "rt_intern_buf"],
    [sym("stur-x"), 0n, 29n, -56n],
    [sym("lbl"), ".La_try_mkvec"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("sub-i"), 1n, 29n, 56n],
    [sym("bl"), "rt_b_vec"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldp-off"), 22n, 21n, 29n, -5n],
    [sym("ldur-x"), 23n, 29n, -64n],
    [sym("ldp-off"), 25n, 24n, 29n, -10n],
    [sym("ldp-d-off"), 9n, 8n, 29n, -12n],
    [sym("ldp-d-off"), 11n, 10n, 29n, -14n],
    [sym("ldp-d-off"), 13n, 12n, 29n, -16n],
    [sym("ldp-d-off"), 15n, 14n, 29n, -18n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), ".La_try_notfn"],
    [sym("adr-lbl"), 0n, "a64_d_msg_bad_try"],
    [sym("add-i"), 0n, 0n, 2n],
    [sym("b"), "rt_fatal_str"],
    [sym("lbl"), ".La_try_nested_err"],
    [sym("adr-lbl"), 0n, "a64_d_msg_sb_try"],
    [sym("add-i"), 0n, 0n, 2n],
    [sym("b"), "rt_fatal_str"],
    [sym("lbl"), "rt_bad_ret"],
    [sym("adr-lbl"), 0n, "a64_d_msg_bad_ret"],
    [sym("add-i"), 0n, 0n, 2n],
    [sym("b"), "rt_fatal_str"],
    [sym("lbl"), "rt_unwind_return"],
    [sym("ldr-x"), 9n, 28n, 208n],
    [sym("cmp-i"), 9n, 0n],
    [sym("bcond"), "eq", "rt_bad_ret"],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4056n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_ur_noarena"],
    [sym("stp-pre"), 0n, 9n, 31n, -2n],
    [sym("ldr-x"), 0n, 9n, 8n],
    [sym("mov-rr"), 1n, 9n],
    [sym("bl"), "rt_arena_unwind_to"],
    [sym("ldp-post"), 0n, 9n, 31n, 2n],
    [sym("lbl"), ".La_ur_noarena"],
    [sym("ldr-x"), 10n, 9n, 0n],
    [sym("str-x"), 10n, 28n, 208n],
    [sym("ldr-x"), 29n, 9n, 8n],
    [sym("ldr-x"), 16n, 9n, 16n],
    [sym("mov-rr"), 31n, 16n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldr-x"), 16n, 9n, 24n],
    [sym("br"), 16n]
  ];
}

/** Compact non-JIT AArch64 `rt_sb_longjmp` + raw-mode `rt_jit_invoke_tramp` (omits 1.6 KB sandbox JIT handler). */
export function xaBeA64TrampSbRawIr(sbljP: unknown, shaniP: unknown, crc32cP: unknown, cpuDetP: unknown): unknown {
  return xaAppendFast(
    (
      al_truthy(sbljP)
        ? [
          [sym("lbl"), "rt_jit_invoke_tramp"],
          [sym("cbnz"), 3n, ".La_jit_raw_deny"],
          [sym("mov-rr"), 10n, 0n],
          [sym("movz"), 16n, 0n, 0n],
          [sym("str-x"), 16n, 28n, 200n],
          [sym("cmp-i"), 1n, 8n],
          [sym("bcond"), "gt", "rt_err_arity"],
          [sym("b"), ".La_cclo_regs"],
          [sym("lbl"), ".La_jit_raw_deny"],
          [sym("movz"), 0n, 7n, 0n],
          [sym("ret")],
          [sym("lbl"), "rt_sb_longjmp"],
          [sym("ldr-x"), 29n, 28n, 344n],
          [sym("ldr-x"), 16n, 28n, 352n],
          [sym("mov-rr"), 31n, 16n],
          [sym("ldr-x"), 23n, 28n, 376n],
          [sym("ldr-x"), 24n, 28n, 384n],
          [sym("ldr-x"), 25n, 28n, 392n],
          [sym("ldr-x"), 16n, 28n, 360n],
          [sym("br"), 16n]
        ]
        : null
    ),
    xaAppendFast(
      (al_truthy(shaniP) ? xaBeA64TrampSha256HwIr() : null),
      xaAppendFast(
        (al_truthy(crc32cP) ? xaBeA64TrampCrc32cHwIr() : null),
        (al_truthy(cpuDetP) ? xaBeA64TrampCpuDetectIr() : null)
      )
    )
  );
}

/** Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256, CRC32C, and CPU detect. */
export function xaBeA64TrampSbIrOptsCpu(shaniP: unknown, crc32cP: unknown, cpuDetP: unknown): unknown {
  return xaAppendFast(
    xaBeA64TrampSbIrP1(),
    xaAppendFast(
      xaBeA64TrampSbIrP2(),
      xaAppendFast(
        xaBeA64TrampSbIrP3(),
        xaAppendFast(
          xaBeA64TrampSbIrP4(),
          xaAppendFast(
            (al_truthy(shaniP) ? xaBeA64TrampSha256HwIr() : null),
            xaAppendFast(
              (al_truthy(crc32cP) ? xaBeA64TrampCrc32cHwIr() : null),
              (al_truthy(cpuDetP) ? xaBeA64TrampCpuDetectIr() : null)
            )
          )
        )
      )
    )
  );
}

/** Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256 and CRC32C leaves. */
export function xaBeA64TrampSbIrOpts(shaniP: unknown, crc32cP: unknown): unknown {
  return xaBeA64TrampSbIrOptsCpu(shaniP, crc32cP, true);
}

/** Part 1 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: rt_jit_invoke_tramp(x0=entry, x1=argc, x2=argv_i, x3=sb_mode, x4=fuel... */
// local
function xaBeA64TrampSbIrP1(): unknown {
  return xaStdParseLisp("(lbl\"rt_jit_invoke_tramp\")(cmp-i 3 0)(bcond\"ne\"\".La_jit_sb\")(mov-rr 9 0)(mov-rr 13 1)(mov-rr 12 2)(cmp-i 13 8)(bcond\"le\"\".La_jit0_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit0_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit0_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit0_xlp\")(lbl\".La_jit0_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit0_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit0_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit0_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit0_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit0_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit0_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit0_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit0_go\")(ldr-x 7 12 56)(lbl\".La_jit0_go\")(br 9)(lbl\".La_jit_sb\")(ldr-x 16 28 504)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 336)(movz 16 6 0)(stp-off 19 16 29 -2)(stp-off 21 20 29 -4)(movz 16 7 0)(stp-off 16 22 29 -6)(stp-off 23 16 29 -8)(stp-off 25 24 29 -10)(stp-d-off 9 8 29 -12)(stp-d-off 11 10 29 -14)(stp-d-off 13 12 29 -16)(stp-d-off 15 14 29 -18)(ldr-x 16 28 320)(stur-x 16 29 -152)(ldr-x 16 28 344)(stur-x 16 29 -160)(ldr-x 16 28 352)(stur-x 16 29 -168)(ldr-x 16 28 360)(stur-x 16 29 -176)(ldr-x 16 28 376)(stur-x 16 29 -184)(ldr-x 16 28 384)(stur-x 16 29 -192)(ldr-x 16 28 392)(stur-x 16 29 -200)(ldr-x 16 28 208)(stur-x 16 29 -208)(ldr-x 16 28 224)(stur-x 16 29 -216)(ldr-x 16 28 496)(stur-x 16 29 -224)(ldr-x 16 28 504)(stur-x 16 29 -232)(add-i12 16 28 15)(ldr-x 16 16 4056)(stur-x 16 29 -240)(ldr-x 16 28 368)(stur-x 16 29 -248)(str-x 0 31 0)(str-x 1 31 8)(str-x 2 31 16)(str-x 3 31 24)(ldr-x 16 28 408)(str-x 16 31 32)(ldr-x 16 28 416)(str-x 16 31 40)(ldr-x 16 28 424)(str-x 16 31 48)(str-x 4 31 56)(str-x 5 31 64)(str-x 6 31 72)");
}

/** Part 2 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Push catch barrier on [x28+208] (continues into overflow segment TC+6... */
// local
function xaBeA64TrampSbIrP2(): unknown {
  return xaStdParseLisp("(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_jit_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_jit_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_jit_cb_push\")(lbl\".La_jit_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_jit_cb_push\")(lbl\".La_jit_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_jit_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_sb_catch_a64\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(ldr-x 16 31 56)(str-x 16 28 328)(ldr-x 16 31 64)(str-x 16 28 336)(ldr-x 16 31 72)(str-x 16 28 496)(ldr-x 16 31 24)(str-x 16 28 320)(cmp-i 16 2)(bcond\"ne\"\".La_jit_no_m2\")(str-x 27 28 408)(str-x 26 28 368)(str-x 31 28 416)(str-x 31 28 424)(ldr-x 16 31 64)(add-r 17 27 16)(cmp-r 17 27)(bcond\"cc\"\".La_jit_no_m2\")(cmp-r 17 26)(bcond\"cs\"\".La_jit_no_m2\")(mov-rr 26 17)(lbl\".La_jit_no_m2\")(ldr-x 9 31 0)(ldr-x 13 31 8)(ldr-x 12 31 16)(add-i12 16 28 15)(ldr-x 16 16 4032)(cmp-i 16 0)(bcond\"eq\"\".La_jit_nosbstk\")(str-x 16 28 504)(movz 17 65520 0)(movk 17 253 1)(add-r 16 16 17)(mov-rr 31 16)(b\".La_jit_stk_ok\")(lbl\".La_jit_nosbstk\")(mov-rr 16 31)(sub-i12 16 16 256)(cmp-sp 31 16)(bcond\"hi\"\".La_jit_nw\")(movz 16 0 0)(lbl\".La_jit_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_jit_set_sg\")(cmp-r 16 17)(bcond\"ls\"\".La_jit_stk_ok\")(lbl\".La_jit_set_sg\")(str-x 16 28 504)(lbl\".La_jit_stk_ok\")");
}

/** Part 3 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Unpack args from x12/x13 and invoke x9. */
// local
function xaBeA64TrampSbIrP3(): unknown {
  return xaStdParseLisp("(cmp-i 13 8)(bcond\"le\"\".La_jit_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit_xlp\")(lbl\".La_jit_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit_go\")(ldr-x 7 12 56)(lbl\".La_jit_go\")(blr 9)(ldr-x 16 28 352)(mov-rr 31 16)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_n2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_n2\")(mov-rr 26 16)(lbl\".La_jit_n2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar1\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar1\")(adr-lbl 0\"a64_str_ok_raw\")(movz 1 2 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(b\".La_jit_mkvec\")(lbl\"rt_sb_catch_a64\")");
}

/** Part 4 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Reload GC-updated callee-saved roots from our counted frame BEFORE an... */
// local
function xaBeA64TrampSbIrP4(): unknown {
  return xaStdParseLisp("(ldur-x 19 29 -16)(ldur-x 20 29 -24)(ldur-x 21 29 -32)(ldur-x 22 29 -40)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_c2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_c2\")(mov-rr 26 16)(lbl\".La_jit_c2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar2\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar2\")(adr-lbl 0\"a64_str_err_raw\")(movz 1 3 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(lbl\".La_jit_mkvec\")(movz 0 2 0)(sub-i 1 29 56)(bl\"rt_b_vec\")(ldp-off 20 19 29 -3)(ldp-off 22 21 29 -5)(ldur-x 23 29 -64)(ldp-off 25 24 29 -10)(ldp-d-off 9 8 29 -12)(ldp-d-off 11 10 29 -14)(ldp-d-off 13 12 29 -16)(ldp-d-off 15 14 29 -18)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_sb_longjmp\")(ldr-x 29 28 344)(ldr-x 16 28 352)(mov-rr 31 16)(ldr-x 23 28 376)(ldr-x 24 28 384)(ldr-x 25 28 392)(ldr-x 16 28 360)(br 16)");
}

/** Emit the 16 unrolled 4-round groups (64 rounds) of ARMv8 hardware SHA-256 compression. */
// local
function xaBeA64Sha256RoundsIr(g: unknown, acc: unknown): unknown {
  if ((g >= 16n)) {
    return reverse(acc);
  } else {
    const vm = al_wrap((4n + (g & 3n)));
    const a1 = (() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("ldr-q"), 18n, 3n, al_wrap((g * 16n))], __th_1);
      const __th_3 = cons([sym("v-add"), sym("s4"), 16n, vm, 18n], __th_2);
      const __th_4 = cons([sym("v-mov"), 17n, 0n], __th_3);
      const __th_5 = cons([sym("v-sha256h"), 0n, 1n, 16n], __th_4);
      return cons([sym("v-sha256h2"), 1n, 17n, 16n], __th_5);
    })();
    const a2 = (
      (g < 12n)
        ? (() => {
          const vm1 = al_wrap((4n + (al_wrap((g + 1n)) & 3n)));
          const vm2 = al_wrap((4n + (al_wrap((g + 2n)) & 3n)));
          const vm3 = al_wrap((4n + (al_wrap((g + 3n)) & 3n)));
          return cons([sym("v-sha256su1"), vm, vm2, vm3], cons([sym("v-sha256su0"), vm, vm1], a1));
        })()
        : a1
    );
    return xaBeA64Sha256RoundsIr(al_wrap((g + 1n)), a2);
  }
}

/**
 * Emit the frameless ARMv8 hardware SHA-256 multi-block compressor `rt_sha256_blocks_shani(x0=st, x1=blk, x2=nblocks)`;
 * the state, message and scratch vector registers are zeroed before return.
 */
// local
function xaBeA64TrampSha256HwIr(): unknown {
  return xaAppendFast(
    [
      [sym("lbl"), "rt_sha256_blocks_shani"],
      [sym("cmp-i"), 2n, 0n],
      [sym("bcond"), "le", ".La_sha256_done"],
      [sym("adr-lbl"), 3n, "a64_sha256_k64"],
      [sym("ldr-q"), 0n, 0n, 0n],
      [sym("ldr-q"), 1n, 0n, 16n],
      [sym("lbl"), ".La_sha256_blk"],
      [sym("v-mov"), 2n, 0n],
      [sym("v-mov"), 3n, 1n],
      [sym("ldr-q"), 4n, 1n, 0n],
      [sym("v-rev32"), 4n, 4n],
      [sym("ldr-q"), 5n, 1n, 16n],
      [sym("v-rev32"), 5n, 5n],
      [sym("ldr-q"), 6n, 1n, 32n],
      [sym("v-rev32"), 6n, 6n],
      [sym("ldr-q"), 7n, 1n, 48n],
      [sym("v-rev32"), 7n, 7n],
      [sym("add-i"), 1n, 1n, 64n]
    ],
    xaAppendFast(
      xaBeA64Sha256RoundsIr(0n, null),
      [
        [sym("v-add"), sym("s4"), 0n, 0n, 2n],
        [sym("v-add"), sym("s4"), 1n, 1n, 3n],
        [sym("subs-i"), 2n, 2n, 1n],
        [sym("bcond"), "ne", ".La_sha256_blk"],
        [sym("str-q"), 0n, 0n, 0n],
        [sym("str-q"), 1n, 0n, 16n],
        [sym("v-movi0"), 0n],
        [sym("v-movi0"), 1n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-movi0"), 4n],
        [sym("v-movi0"), 5n],
        [sym("v-movi0"), 6n],
        [sym("v-movi0"), 7n],
        [sym("v-movi0"), 16n],
        [sym("v-movi0"), 17n],
        [sym("v-movi0"), 18n],
        [sym("lbl"), ".La_sha256_done"],
        [sym("ret")]
      ]
    )
  );
}

/** Emit the frameless ARMv8.0 optional / ARMv8.1 mandatory CRC32C leaf `rt_crc32c_hw(x0=seed_u32, x1=ptr, x2=len) -> x0=crc_u32`. */
// local
function xaBeA64TrampCrc32cHwIr(): unknown {
  return xaStdParseLisp("(lbl\"rt_crc32c_hw\")(tbnz 2 63\".La_crc32c_probe\")(mvn-r 0 0)(cmp-i 2 8)(bcond\"lo\"\".La_crc32c_t4\")(lbl\".La_crc32c_q\")(ldr-x 3 1 0)(crc32cx 0 0 3)(add-i 1 1 8)(sub-i 2 2 8)(cmp-i 2 8)(bcond\"hs\"\".La_crc32c_q\")(lbl\".La_crc32c_t4\")(tbz 2 2\".La_crc32c_t2\")(ldr-w 3 1 0)(crc32cw 0 0 3)(add-i 1 1 4)(lbl\".La_crc32c_t2\")(tbz 2 1\".La_crc32c_t1\")(ldr-h 3 1 0)(crc32ch 0 0 3)(add-i 1 1 2)(lbl\".La_crc32c_t1\")(tbz 2 0\".La_crc32c_done\")(ldr-b 3 1 0)(crc32cb 0 0 3)(lbl\".La_crc32c_done\")(mvn-r 0 0)(ubfm 0 0 0 31)(ret)(lbl\".La_crc32c_probe\")(adr-lbl 16\"rt_has_sse42\")(ldr-x 0 16 0)(cbnz 0\".La_crc32c_pret\")(movz 0 2 0)(str-x 0 16 0)(lbl\".La_crc32c_pret\")(ret)");
}

/**
 * Emit `a64_env_prefix_val(x0=entry, x1=prefix) -> x0` (0 for '0', 1 for '1', -1 otherwise) and
 * `a64_detect_cpu_features(x0=envp)` for Linux/Android executables: probes `AT_HWCAP` CRC32/SHA2 bits and
 * honors `ALIEN_A64_CRC32=0/1`, `ALIEN_A64_SHA2=0/1` (gated by `AT_HWCAP`), and `ALIEN_NO_SHA_NI=1` (always wins).
 */
// local
function xaBeA64TrampCpuDetectIr(): unknown {
  return xaStdParseLisp("(lbl\"a64_env_prefix_val\")(lbl\".La_epv_lp\")(ldr-b 2 1 0)(cbz 2\".La_epv_val\")(ldr-b 3 0 0)(cmp-r 3 2)(bcond\"ne\"\".La_epv_no\")(add-i 0 0 1)(add-i 1 1 1)(b\".La_epv_lp\")(lbl\".La_epv_val\")(ldr-b 2 0 0)(cbz 2\".La_epv_no\")(ldr-b 3 0 1)(cbnz 3\".La_epv_no\")(cmp-i 2 48)(bcond\"eq\"\".La_epv_z\")(cmp-i 2 49)(bcond\"eq\"\".La_epv_o\")(lbl\".La_epv_no\")(movn 0 0 0)(ret)(lbl\".La_epv_z\")(movz 0 0 0)(ret)(lbl\".La_epv_o\")(movz 0 1 0)(ret)(lbl\"a64_detect_cpu_features\")(cbz 0\".La_cpu_ret_imm\")(mov-rr 4 0)(movn 5 0 0)(movn 6 0 0)(movz 9 0 0)(mov-rr 7 30)(lbl\".La_cpu_env_lp\")(ldr-x 8 4 0)(add-i 4 4 8)(cbz 8\".La_cpu_auxv\")(mov-rr 0 8)(adr-lbl 1\"a64_env_crc32\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_sha\")(movz 5 1 0)(cbnz 0\".La_cpu_env_lp\")(movz 5 2 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_sha\")(mov-rr 0 8)(adr-lbl 1\"a64_env_sha2\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_noshani\")(mov-rr 6 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_noshani\")(mov-rr 0 8)(adr-lbl 1\"a64_env_noshani\")(bl\"a64_env_prefix_val\")(cmp-i 0 1)(bcond\"ne\"\".La_cpu_env_lp\")(movz 9 1 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_auxv\")(movz 8 0 0)(lbl\".La_cpu_aux_lp\")(ldr-x 0 4 0)(ldr-x 1 4 8)(add-i 4 4 16)(cbz 0\".La_cpu_apply\")(cmp-i 0 16)(bcond\"ne\"\".La_cpu_aux_lp\")(mov-rr 8 1)(b\".La_cpu_aux_lp\")(lbl\".La_cpu_apply\")(cmp-i 5 2)(bcond\"eq\"\".La_cpu_crc_st\")(movz 5 2 0)(tbz 8 7\".La_cpu_crc_st\")(movz 5 1 0)(lbl\".La_cpu_crc_st\")(adr-lbl 16\"rt_has_sse42\")(str-x 5 16 0)(cbnz 9\".La_cpu_sha_off\")(cbz 6\".La_cpu_sha_st\")(tbz 8 6\".La_cpu_sha_off\")(movz 6 2 0)(tbz 8 5\".La_cpu_sha_st\")(movz 6 1 0)(b\".La_cpu_sha_st\")(lbl\".La_cpu_sha_off\")(movz 6 0 0)(lbl\".La_cpu_sha_st\")(adr-lbl 16\"rt_has_sha_ni\")(str-x 6 16 0)(mov-rr 30 7)(lbl\".La_cpu_ret_imm\")(ret)");
}

