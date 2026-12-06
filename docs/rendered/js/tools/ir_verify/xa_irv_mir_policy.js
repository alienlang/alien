// [Alien pure view (js) | 28 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Return true when `rt-tbls` carries the 7th-element `--strict-unpriv` policy flag (slot 5 is Wave-10 `mir-nhr`). */
/** @param {readonly unknown[]} rtTbls @returns {boolean} */
function xavRtStrictUnprivP(rtTbls) {
  return (al_bool((xavListLen(rtTbls) >= 7n)) && al_bool((!(nth(6n, rtTbls) === null))));
}

/** Construct `rt-tbls` with optional Tier B `--strict-unpriv` capability-free policy enabled (slot 5 = placeholder mir-nhr). */
/** @param {boolean} strictUnpriv @returns {readonly unknown[]} */
function xavMakeRtTablesOpts(strictUnpriv) {
  return append(xavMakeRtTables(), [new Map(), strictUnpriv]);
}

/** Build the `xjtbl_* -> exact .data slot span` map from a function's 6th-element jump-table slot manifests. */
/** @param {XaiStrIntMap} acc @returns {XaiStrIntMap} */
function xavAmirBuildJspanMap(jtbls, acc) {
  if ((!pairp(jtbls))) {
    return acc;
  } else {
    const jt = head(jtbls);
    if ((pairp(jt) && stringp(head(jt)))) {
      return xavAmirBuildJspanMap(tail(jtbls), mapPut(acc, head(jt), xavListLen(tail(jt))));
    } else {
      return xavAmirBuildJspanMap(tail(jtbls), acc);
    }
  }
}

/** Delete every unsigned upper bound key (40 + r) whose register bit is set in `mask`. */
/** @param {XaiFpMap} fpm @param {bigint} mask @param {bigint} r @returns {XaiFpMap} */
function xavUbndDelMaskLoop(fpm, mask, r) {
  if (((r >= 16n) || (mask === 0n))) {
    return fpm;
  } else if (((!((mask & xavBit(r)) === 0n)) && fpm.has(al_wrap((40n + r))))) {
    return xavUbndDelMaskLoop(mapDel(fpm, al_wrap((40n + r))), mask, al_wrap((r + 1n)));
  } else {
    return xavUbndDelMaskLoop(fpm, mask, al_wrap((r + 1n)));
  }
}

/** Clear all unsigned upper bounds (fpm keys 40..55), used on catch-handler entry edges. */
/** @param {XaiFpMap} fpm @returns {XaiFpMap} */
function xavUbndClearAll(fpm) {
  return xavUbndDelMaskLoop(fpm, 65535n, 0n);
}

/** Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`. */
/** @param {XaiFpMap} fpm @param {bigint} r @param {bigint} u @returns {XaiFpMap} */
function xavUbndTighten(fpm, r, u) {
  if (((r < 0n) || (r >= 16n) || (u <= 0n))) {
    return fpm;
  } else {
    const k = al_wrap((40n + r));
    if (fpm.has(k)) {
      const old = fpm.get(k);
      if ((u < old)) {
        return mapPut(fpm, k, u);
      } else {
        return fpm;
      }
    } else {
      return mapPut(fpm, k, u);
    }
  }
}

/** Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`). */
// local
/** @param {bigint} sh @returns {bigint} */
function xavUbndPow2(sh) {
  return al_wrap((1n << (sh & 63n)));
}

/**
 * Advance per-GPR exclusive unsigned upper bounds (`fpm` keys `40..55`) across one MIR instruction.
 * Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
 * 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
 * 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
 */
/** @param {readonly unknown[]} ins @param {XaiFpMap} fpm @returns {XaiFpMap} */
function xavUbndStepInst(ins, fpm) {
  const op = head(ins);
  if (((op === 0n) ||
    (op === 5n) ||
    (op === 6n) ||
    (op === 7n) ||
    (op === 8n) ||
    (op === 10n) ||
    (op === 13n) ||
    (op === 22n) ||
    (op === 28n) ||
    (op === 21n) ||
    (op === 60n))) {
    return fpm;
  } else if ((op === 4n)) {
    const d = nth(1n, ins);
    const imm = nth(2n, ins);
    if ((numberp(imm) && (imm >= 0n) && (imm <= 2147483646n))) {
      return mapPut(fpm, al_wrap((40n + d)), al_wrap((imm + 1n)));
    } else {
      return xavUbndDelMaskLoop(fpm, xavBit(d), 0n);
    }
  } else if ((
    (al_bool((op === 24n)) || (al_bool((op === 27n)) || al_bool((op === 163n)))) &&
    al_equal(nth(1n, ins), nth(2n, ins))
  )) {
    return mapPut(fpm, al_wrap((40n + nth(1n, ins))), 1n);
  } else if ((op === 1n)) {
    const d = nth(1n, ins);
    const s = nth(2n, ins);
    if (fpm.has(al_wrap((40n + s)))) {
      return mapPut(fpm, al_wrap((40n + d)), fpm.get(al_wrap((40n + s))));
    } else {
      return xavUbndDelMaskLoop(fpm, xavBit(d), 0n);
    }
  } else if ((op === 31n)) {
    const d = nth(1n, ins);
    const m = nth(2n, ins);
    if ((numberp(m) && (m >= 0n) && (m <= 2147483646n))) {
      return mapPut(fpm, al_wrap((40n + d)), al_wrap((m + 1n)));
    } else {
      return xavUbndDelMaskLoop(fpm, xavBit(d), 0n);
    }
  } else if ((op === 35n)) {
    const d = nth(1n, ins);
    const k = (numberp(nth(2n, ins)) ? (nth(2n, ins) & 63n) : 0n);
    if (((k >= 33n) && (k <= 63n))) {
      return mapPut(fpm, al_wrap((40n + d)), xavUbndPow2(al_wrap((64n - k))));
    } else {
      return xavUbndDelMaskLoop(fpm, xavBit(d), 0n);
    }
  } else if ((op === 141n)) {
    return mapPut(fpm, al_wrap((40n + nth(1n, ins))), 256n);
  } else if (((op === 9n) || (op === 59n))) {
    return xavUbndDelMaskLoop(fpm, 4039n, 0n);
  } else if ((op === 53n)) {
    return xavUbndDelMaskLoop(fpm, 4039n, 0n);
  } else {
    return xavUbndDelMaskLoop(fpm, xavGprWriteSuperset(ins), 0n);
  }
}

/**
 * Detect an adjacent `cmp-ri r, K` (`op 10`, `0 <= K < 2^31`) immediately followed by an unsigned conditional
 * jump (`op 5|6`, cc in ae/a/b/be/e) ending block `[s, e)` with distinct taken and fallthrough blocks.
 * Returns `(values target-blk reg exclusive-ubnd)`, or `(values -1 -1 0)` when no unsigned bound is proved.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk */
function xavUbndBranchEdge(imap, s, e, l2b, fallBlk) {
  const i0 = al_wrap((e - 1n));
  if ((i0 < al_wrap((s + 1n)))) {
    return [-1n, -1n, 0n];
  } else {
    const ins0 = al_at(imap, i0);
    const ins1 = al_at(imap, al_wrap((i0 - 1n)));
    const op0 = head(ins0);
    const op1 = head(ins1);
    if ((!((op1 === 10n) &&
      ((op0 === 5n) || (op0 === 6n)) &&
      numberp(nth(1n, ins1)) &&
      (nth(1n, ins1) >= 0n) &&
      (nth(1n, ins1) < 16n) &&
      numberp(nth(2n, ins1)) &&
      (nth(2n, ins1) >= 0n) &&
      (nth(2n, ins1) <= 2147483646n)))) {
      return [-1n, -1n, 0n];
    } else {
      const r = nth(1n, ins1);
      const k = nth(2n, ins1);
      const cc = nth(1n, ins0);
      const tk = xavLblKey(nth(2n, ins0));
      const tblk = (l2b.has(tk) ? l2b.get(tk) : -1n);
      if (((tblk < 0n) || (tblk === fallBlk))) {
        return [-1n, -1n, 0n];
      } else if ((al_equal(cc, "ae") && (k >= 1n))) {
        return [fallBlk, r, k];
      } else if (al_equal(cc, "a")) {
        return [fallBlk, r, al_wrap((k + 1n))];
      } else if ((al_equal(cc, "b") && (k >= 1n))) {
        return [tblk, r, k];
      } else if (al_equal(cc, "be")) {
        return [tblk, r, al_wrap((k + 1n))];
      } else if (al_equal(cc, "e")) {
        return [tblk, r, al_wrap((k + 1n))];
      } else {
        return [-1n, -1n, 0n];
      }
    }
  }
}

/** Apply an unsigned upper-bound refinement `(r < u)` to outgoing edges targeting `tgt-blk`. */
/** @param {XaiEdgeList} edges @param {bigint} tgtBlk @param {bigint} r @param {bigint} u @param {XaiEdgeList} acc @returns {XaiEdgeList} */
function xavUbndMarkEdges(edges, tgtBlk, r, u, acc) {
  if ((edges === null)) {
    return reverse(acc);
  } else {
    const ed = head(edges);
    const b = head(ed);
    const st = tail(ed);
    if ((b === tgtBlk)) {
      const nfpm = xavUbndTighten(nth(10n, st), r, u);
      return xavUbndMarkEdges(tail(edges), tgtBlk, r, u, cons(
        cons(
          b,
          xavAmirMkSt(
            nth(0n, st),
            nth(1n, st),
            nth(2n, st),
            nth(3n, st),
            nth(4n, st),
            nth(5n, st),
            nth(6n, st),
            nth(7n, st),
            nth(8n, st),
            nth(9n, st),
            nfpm
          )
        ),
        acc
      ));
    } else {
      return xavUbndMarkEdges(tail(edges), tgtBlk, r, u, cons(ed, acc));
    }
  }
}

/**
 * Locate the index of the `(44 dst base idx)` table-load instruction for a jump-table block ending at `e - 1`,
 * returning `(values load-idx tlbl)` or `(values -1 nil)`.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} cur @param {bigint} dstReg @param {bigint} rem */
function xavAmirJtblLoadSite(imap, s, cur, dstReg, rem) {
  if (((cur < s) || (rem < 0n))) {
    return [-1n, null];
  } else {
    const ins = al_at(imap, cur);
    const op = head(ins);
    if (((op === 44n) && (nth(1n, ins) === dstReg))) {
      if (((cur > s) && (xavListLen(ins) === 4n))) {
        const i2 = al_at(imap, al_wrap((cur - 1n)));
        if (((head(i2) === 15n) &&
          (nth(1n, i2) === nth(2n, ins)) &&
          stringp(nth(2n, i2)) &&
          al_truthy(xavAmirUserNsP(nth(2n, i2), "xjtbl_")))) {
          return [cur, nth(2n, i2)];
        } else {
          return [-1n, null];
        }
      } else {
        return [-1n, null];
      }
    } else if (((op === 9n) || (op === 59n) || (op === 53n) || (op === 54n) || (op === 55n))) {
      return [-1n, null];
    } else if ((!((xavGprWriteSuperset(ins) & xavBit(dstReg)) === 0n))) {
      return [-1n, null];
    } else {
      return xavAmirJtblLoadSite(imap, s, al_wrap((cur - 1n)), dstReg, al_wrap((rem - 1n)));
    }
  }
}

/** Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`. */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {string} tlbl @param {bigint} span @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirJtblBoundsErr(ins, st, tlbl, span, fnName, idx) {
  const ireg = nth(3n, ins);
  const fpm = nth(10n, st);
  const k = al_wrap((40n + ireg));
  if ((span <= 0n)) {
    return (fnName + "@" + al_str(idx) + ": jump-table dispatch " + tlbl + " has non-positive span");
  } else if ((!fpm.has(k))) {
    return (fnName + "@" + al_str(idx) + ": jump-table dispatch " + tlbl + " index " + xavRegName(ireg) + " not proven in [0, " + al_str(span) + ")");
  } else if ((fpm.get(k) > span)) {
    return (fnName + "@" + al_str(idx) + ": jump-table dispatch " + tlbl + " index " + xavRegName(ireg) + " bound " + al_str(fpm.get(k)) + " exceeds table span " + al_str(span));
  } else {
    return "";
  }
}

/** Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR. */
// local
/** @param {string} lbl @returns {boolean} */
function xavAmirRtCoreAllowP(lbl) {
  return xavAmirStrInP(
    lbl,
    [
      "rt_alloc",
      "rt_alloc_slow",
      "rt_alloc_clo",
      "rt_call_clo",
      "rt_call_clo_vec",
      "rt_tail_guard",
      "rt_tail_guard_chk",
      "rt_unwind_return",
      "rt_bad_ret",
      "rt_arena_enter",
      "rt_arena_exit",
      "rt_arena_exit_mv",
      "rt_arena_unwind_to",
      "rt_arena_unwind_to_depth",
      "rt_gc_oom",
      "rt_div_zero",
      "rt_fx_ovf",
      "rt_type_err",
      "rt_error",
      "rt_fatal_str",
      "rt_sandbox_fuel_err",
      "rt_sandbox_tick",
      "rt_sb_cap_err",
      "rt_sb_stack_err",
      "rt_add2",
      "rt_add2_fold",
      "rt_sub2",
      "rt_sub2_fold",
      "rt_mul2",
      "rt_mul2_fold",
      "rt_div2",
      "rt_mod2",
      "rt_neg",
      "rt_cmp",
      "rt_cmp_i",
      "rt_equal_bool",
      "rt_big_cmp_abs",
      "rt_f64_both",
      "rt_f64_box",
      "rt_f64_box_slow",
      "rt_f64_to_str_raw",
      "rt_f64_unbox",
      "rt_i64_to_val",
      "rt_u64_to_val",
      "rt_val_to_i64",
      "rt_val_to_raw_i64",
      "rt_cstr_to_num",
      "rt_el_core",
      "rt_ryu_ent_mv",
      "rt_crc32c_hw",
      "rt_sha256_blocks_shani",
      "rt_rem_slot",
      "rt_slice_chk",
      "rt_map_get_str_range",
      "rt_str_append2",
      "rt_str_range_eq",
      "rt_str_range_to_str",
      "rt_str_range_to_sym",
      "rt_vref_f64s",
      "rt_vref_i64s",
      "rt_w1d_in_nursery",
      "rt_w1d_vec_writable",
      "rt_w1d_strbuf_writable"
    ]
  );
}

/**
 * Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
 * (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
 */
// local
/** @param {string} lbl @returns {boolean} */
function xavAmirRtAcrAllowP(lbl) {
  return al_or(
    xavStrStartsWithP(lbl, "rt_acr_io_"),
    () => al_or(
      xavStrStartsWithP(lbl, "rt_acr_tcp"),
      () => al_or(
        xavStrStartsWithP(lbl, "rt_acr_udp_"),
        () => al_or(
          xavStrStartsWithP(lbl, "rt_acr_unix_"),
          () => al_or(
            xavStrStartsWithP(lbl, "rt_acr_node_"),
            () => al_or(
              xavStrStartsWithP(lbl, "rt_acr_recv"),
              () => xavAmirStrInP(
                lbl,
                [
                  "rt_acr_poll",
                  "rt_acr_spawn",
                  "rt_acr_send",
                  "rt_acr_send_move",
                  "rt_acr_self",
                  "rt_acr_link",
                  "rt_acr_unlink",
                  "rt_acr_monitor",
                  "rt_acr_demonitor",
                  "rt_acr_trap_exit",
                  "rt_acr_exit_signal",
                  "rt_acr_pid_alive",
                  "rt_acr_future",
                  "rt_acr_force",
                  "rt_acr_pmap",
                  "rt_acr_pmap_vec",
                  "rt_acr_pfold",
                  "rt_acr_par_run",
                  "rt_acr_monotonic_ns",
                  "rt_acr_epoll_wait_fd"
                ]
              )
            )
          )
        )
      )
    )
  );
}

/**
 * Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
 * Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
 * `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
 * `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
 */
/** @returns {boolean} */
function xavAmirRtCallableP(lbl) {
  if ((!stringp(lbl))) {
    return null;
  } else if ((!(al_truthy(xavStrStartsWithP(lbl, "rt_"))))) {
    return true;
  } else if (al_truthy(xavAmirInternalUnwindP(lbl))) {
    return null;
  } else if (al_truthy(xavAmirRtDataLblP(lbl))) {
    return null;
  } else if (al_truthy(xavTrapLabelP(lbl))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_b_"))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_err_"))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_prim_"))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_fbip_"))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_ffi_"))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_acr_"))) {
    return xavAmirRtAcrAllowP(lbl);
  } else {
    return xavAmirRtCoreAllowP(lbl);
  }
}

/** True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI). */
// local
/** @param {string} suf @returns {boolean} */
function xavAmirEffectfulBuiltinSuffixP(suf) {
  return al_or(
    xavStrStartsWithP(suf, "sys_"),
    () => al_or(
      xavStrStartsWithP(suf, "tcp_"),
      () => al_or(
        xavStrStartsWithP(suf, "tcp6_"),
        () => al_or(
          xavStrStartsWithP(suf, "udp_"),
          () => al_or(
            xavStrStartsWithP(suf, "unix_"),
            () => al_or(
              xavStrStartsWithP(suf, "node_"),
              () => al_or(
                xavStrStartsWithP(suf, "proc_"),
                () => al_or(
                  xavStrStartsWithP(suf, "fd_"),
                  () => al_or(
                    xavStrStartsWithP(suf, "shm_"),
                    () => al_or(
                      xavStrStartsWithP(suf, "uring_"),
                      () => al_or(
                        xavStrStartsWithP(suf, "ffi_"),
                        () => al_or(
                          xavStrStartsWithP(suf, "xa_jit_"),
                          () => al_or(
                            xavStrStartsWithP(suf, "print"),
                            () => al_or(
                              xavStrStartsWithP(suf, "read_"),
                              () => al_or(
                                xavStrStartsWithP(suf, "write_"),
                                () => al_or(
                                  xavStrStartsWithP(suf, "append_file"),
                                  () => al_or(
                                    xavStrStartsWithP(suf, "bytes_write_file"),
                                    () => al_or(
                                      xavStrStartsWithP(suf, "mmap_"),
                                      () => al_or(
                                        xavStrStartsWithP(suf, "spawn"),
                                        () => al_or(
                                          xavStrStartsWithP(suf, "send"),
                                          () => al_or(
                                            xavStrStartsWithP(suf, "recv"),
                                            () => al_or(
                                              xavStrStartsWithP(suf, "monitor"),
                                              () => al_or(
                                                xavStrStartsWithP(suf, "demonitor"),
                                                () => al_or(
                                                  xavStrStartsWithP(suf, "link"),
                                                  () => al_or(
                                                    xavStrStartsWithP(suf, "unlink"),
                                                    () => al_or(
                                                      xavStrStartsWithP(suf, "trap_exit"),
                                                      () => al_or(
                                                        xavStrStartsWithP(suf, "exit_signal"),
                                                        () => al_or(
                                                          xavStrStartsWithP(suf, "pid_alive"),
                                                          () => al_or(
                                                            xavStrStartsWithP(suf, "self"),
                                                            () => al_or(
                                                              xavStrStartsWithP(suf, "sleep"),
                                                              () => al_or(
                                                                xavStrStartsWithP(suf, "monotonic_"),
                                                                () => al_or(
                                                                  xavStrStartsWithP(suf, "wall_"),
                                                                  () => al_or(
                                                                    xavStrStartsWithP(suf, "cli_args"),
                                                                    () => al_or(
                                                                      xavStrStartsWithP(suf, "getenv"),
                                                                      () => al_or(
                                                                        xavStrStartsWithP(suf, "future"),
                                                                        () => al_or(
                                                                          xavStrStartsWithP(suf, "force"),
                                                                          () => al_or(
                                                                            xavStrStartsWithP(suf, "par_run"),
                                                                            () => al_or(
                                                                              xavStrStartsWithP(suf, "pmap"),
                                                                              () => al_or(
                                                                                xavStrStartsWithP(suf, "pfold"),
                                                                                () => al_or(
                                                                                  xavStrStartsWithP(suf, "xa_try"),
                                                                                  () => al_or(
                                                                                    xavStrStartsWithP(suf, "eval"),
                                                                                    () => al_or(xavStrStartsWithP(suf, "load"), () => xavStrStartsWithP(suf, "exit"))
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
              )
            )
          )
        )
      )
    )
  );
}

/**
 * Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
 * Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
 */
/** @returns {boolean} */
function xavAmirRtStrictUnprivP(lbl) {
  if ((!al_truthy(xavAmirRtCallableP(lbl)))) {
    return null;
  } else if ((!stringp(lbl))) {
    return null;
  } else if ((!(al_truthy(xavStrStartsWithP(lbl, "rt_"))))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_ffi_"))) {
    return null;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_fbip_ffi_"))) {
    return null;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_acr_"))) {
    return null;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_b_"))) {
    return al_bool((!(al_truthy(xavAmirEffectfulBuiltinSuffixP(al_sub(lbl, 5n, al_len(lbl)))))));
  } else {
    return true;
  }
}

/** Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized. */
/** @returns {boolean} */
function xavAmirCloStrictUnprivP(lbl) {
  if ((!stringp(lbl))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(lbl, "rt_acr_clo_"))) {
    return null;
  } else if ((!(al_truthy(xavStrStartsWithP(lbl, "rt_clo_"))))) {
    return true;
  } else {
    return al_bool((!(al_truthy(xavAmirEffectfulBuiltinSuffixP(al_sub(lbl, 7n, al_len(lbl)))))));
  }
}

/** Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`. */
/** @param {string} lbl @returns {boolean} */
function xavAmirRtVariadicP(lbl) {
  return xavAmirStrInP(
    lbl,
    [
      "rt_b_append",
      "rt_b_apply",
      "rt_b_add",
      "rt_b_error",
      "rt_b_funcall",
      "rt_b_fx_sub_v",
      "rt_b_list",
      "rt_b_mul",
      "rt_b_map_new",
      "rt_b_print",
      "rt_b_print_err",
      "rt_b_string_append",
      "rt_b_sub",
      "rt_b_vec",
      "rt_b_xa_jit_sandbox",
      "rt_b_xa_jit_sandbox_stats",
      "rt_b_xa_jit_sandbox_isolated"
    ]
  );
}

/**
 * Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
 * unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
 * MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
 * whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
 */
// local
/** @param {readonly unknown[]} st @param {bigint} cntReg @param {bigint} baseReg @param {string} tgt @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirStagedWindowErr(st, cntReg, baseReg, tgt, fnName, idx) {
  const fpm = nth(10n, st);
  const flags = nth(2n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  const nslots = nth(1n, st);
  const be = al_map_get_or(fpm, baseReg, null);
  const ck = al_wrap((40n + cntReg));
  if ((!fpm.has(ck))) {
    return (fnName + "@" + al_str(idx) + ": staged-array count in " + xavRegName(cntReg) + " has no proven upper bound for " + tgt);
  } else {
    const maxCnt = al_wrap((fpm.get(ck) - 1n));
    if ((maxCnt <= 0n)) {
      return "";
    } else if (((be === null) || (!al_truthy(framed)) || (!al_truthy(hasPushi)) || (!numberp(be)))) {
      return (fnName + "@" + al_str(idx) + ": staged-array base in " + xavRegName(baseReg) + " is not a counted frame pointer for " + tgt);
    } else {
      const rbpOff = al_wrap((be + 8n));
      const gcLo = al_wrap((-8n * al_wrap((nslots + 1n))));
      if (((rbpOff < gcLo) || (rbpOff >= -8n) || (!((rbpOff & 7n) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": staged-array base [rbp" + al_str(rbpOff) + "] outside counted GC window for " + tgt);
      } else if ((al_wrap((rbpOff + al_wrap((8n * maxCnt)))) > -8n)) {
        return (fnName + "@" + al_str(idx) + ": staged-array footprint [rbp" + al_str(rbpOff) + " + " + al_str(al_wrap((8n * maxCnt))) + ") overlaps protected frame header for " + tgt);
      } else {
        return "";
      }
    }
  }
}

/** Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil). */
// local
/** @param {bigint} r @param {readonly unknown[]} st @param {bigint} allowFrameR @param {bigint} allowElblR @param {bigint} allowTcR @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckArgReg(r, st, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx) {
  const fpm = nth(10n, st);
  const bit = xavBit(r);
  const tstr = ((tgt === null) ? "<indirect>" : al_str(tgt));
  if (((!(r === allowTcR)) && fpm.has(al_wrap((r + 16n))))) {
    return (fnName + "@" + al_str(idx) + ": thread-context pointer passed in " + xavRegName(r) + " to " + tstr);
  } else if ((!((al_map_get_or(fpm, 36n, 0n) & bit) === 0n))) {
    return (fnName + "@" + al_str(idx) + ": local code label passed in " + xavRegName(r) + " to " + tstr);
  } else if (((!(r === allowElblR)) && (!((al_map_get_or(fpm, 37n, 0n) & bit) === 0n)))) {
    return (fnName + "@" + al_str(idx) + ": rip-relative label address passed in " + xavRegName(r) + " to " + tstr);
  } else if (((!(r === allowFrameR)) && fpm.has(r))) {
    return (fnName + "@" + al_str(idx) + ": frame pointer passed in " + xavRegName(r) + " to " + tstr);
  } else {
    return "";
  }
}

/** Check a list of argument registers for provenance leaks at a call/jmp site. */
// local
/** @param {XaiIntList} regs @param {readonly unknown[]} st @param {bigint} allowFrameR @param {bigint} allowElblR @param {bigint} allowTcR @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckArgRegs(regs, st, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx) {
  if ((regs === null)) {
    return "";
  } else {
    const e = xavAmirCheckArgReg(head(regs), st, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
    if ((!(al_equal(e, "")))) {
      return e;
    } else {
      return xavAmirCheckArgRegs(tail(regs), st, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
    }
  }
}

/** Map fixed arity `n` (0..6) to the x86-64 System V GPR argument registers read by the callee. */
// local
/** @param {bigint} n @returns {XaiIntList} */
function xavAmirArityRegs(n) {
  switch (n) {
    case 0n:
    {
      return null;
    }
    case 1n:
    {
      return [7n];
    }
    case 2n:
    {
      return [7n, 6n];
    }
    case 3n:
    {
      return [7n, 6n, 2n];
    }
    case 4n:
    {
      return [7n, 6n, 2n, 1n];
    }
    case 5n:
    {
      return [7n, 6n, 2n, 1n, 8n];
    }
    default:
    {
      return [7n, 6n, 2n, 1n, 8n, 9n];
    }
  }
}

/** Exact fixed arity for `rt_b_*` helpers (low char buckets 'a'..'i', mirroring `xa-be-x64-rt-fixed-arity-b-lo`). */
// local
/** @param {string} nm @param {bigint} c5 @returns {bigint} */
function xavAmirRtArityBLo(nm, c5) {
  switch (c5) {
    case 97n:
    {
      if (al_equal(nm, "rt_b_assoc")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_append_file")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_at")) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 98n:
    {
      if ((al_equal(nm, "rt_b_bytes_byte") ||
        al_equal(nm, "rt_b_bytes_u32") ||
        al_equal(nm, "rt_b_bytes_u64") ||
        al_equal(nm, "rt_b_bytes_concat") ||
        al_equal(nm, "rt_b_bytes_crc32c"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_bytes_u32_at") ||
        al_equal(nm, "rt_b_bytes_u64_at") ||
        al_equal(nm, "rt_b_bytes_i64_at") ||
        al_equal(nm, "rt_b_bytes_u16_at") ||
        al_equal(nm, "rt_b_bytes_u56_at") ||
        al_equal(nm, "rt_b_bytes_u16be_at") ||
        al_equal(nm, "rt_b_bytes_u32be_at") ||
        al_equal(nm, "rt_b_bytes_f64_at") ||
        al_equal(nm, "rt_b_bytes_f32_at") ||
        al_equal(nm, "rt_b_bytes_f64be_at") ||
        al_equal(nm, "rt_b_bytes_skip_ws") ||
        al_equal(nm, "rt_b_bytes_find_non_ascii") ||
        al_equal(nm, "rt_b_bytes_scan_atom"))) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_bytes_patch_u32") ||
        al_equal(nm, "rt_b_bytes_write_file") ||
        al_equal(nm, "rt_b_bytes_find_byte"))) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 99n:
    {
      if (al_equal(nm, "rt_b_cons")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_char_code_at")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_cli_args")) {
        return 0n;
      } else if ((al_equal(nm, "rt_b_car") ||
        al_equal(nm, "rt_b_cdr") ||
        al_equal(nm, "rt_b_cadr") ||
        al_equal(nm, "rt_b_cddr") ||
        al_equal(nm, "rt_b_caar") ||
        al_equal(nm, "rt_b_cdar") ||
        al_equal(nm, "rt_b_char_code"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 101n:
    {
      if ((al_equal(nm, "rt_b_eq") || al_equal(nm, "rt_b_equal") || al_equal(nm, "rt_b_elt"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 102n:
    {
      if ((al_equal(nm, "rt_b_functionp") ||
        al_equal(nm, "rt_b_futurep") ||
        al_equal(nm, "rt_b_f64p") ||
        al_equal(nm, "rt_b_f64_vecp") ||
        al_equal(nm, "rt_b_f32_vecp") ||
        al_equal(nm, "rt_b_f64") ||
        al_equal(nm, "rt_b_f64_to_int") ||
        al_equal(nm, "rt_b_f64_to_str") ||
        al_equal(nm, "rt_b_f64_sqrt") ||
        al_equal(nm, "rt_b_format_sexp") ||
        al_equal(nm, "rt_b_format_program") ||
        al_equal(nm, "rt_b_force") ||
        al_equal(nm, "rt_b_future") ||
        al_equal(nm, "rt_b_f64_vec_from_list") ||
        al_equal(nm, "rt_b_f64_vec_len") ||
        al_equal(nm, "rt_b_f64_vec_sum") ||
        al_equal(nm, "rt_b_f32_vec_from_list") ||
        al_equal(nm, "rt_b_f32_vec_len") ||
        al_equal(nm, "rt_b_f32_vec_sum"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_f64_vec_axpy") ||
        al_equal(nm, "rt_b_f64_vec_set") ||
        al_equal(nm, "rt_b_f32_vec_set"))) {
        return 3n;
      } else if ((al_truthy(xavStrStartsWithP(nm, "rt_b_fx")) ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_f64_")) ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_f32_")))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 103n:
    {
      if ((al_equal(nm, "rt_b_gt") || al_equal(nm, "rt_b_ge") || al_equal(nm, "rt_b_get"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 104n:
    {
      if ((al_equal(nm, "rt_b_hmac_sha256") || al_equal(nm, "rt_b_has"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 105n:
    {
      if ((al_equal(nm, "rt_b_int") ||
        al_equal(nm, "rt_b_i64_vecp") ||
        al_equal(nm, "rt_b_i32_vecp") ||
        al_equal(nm, "rt_b_i64_vec_from_list") ||
        al_equal(nm, "rt_b_i64_vec_len") ||
        al_equal(nm, "rt_b_i64_vec_sum") ||
        al_equal(nm, "rt_b_i32_vec_from_list") ||
        al_equal(nm, "rt_b_i32_vec_len") ||
        al_equal(nm, "rt_b_i32_vec_sum"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_i64_vec_set") || al_equal(nm, "rt_b_i32_vec_set"))) {
        return 3n;
      } else if ((al_truthy(xavStrStartsWithP(nm, "rt_b_i64_vec_")) ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_i32_vec_")))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    default:
    {
      return -1n;
    }
  }
}

/** Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`). */
// local
/** @param {string} nm @param {bigint} c5 @returns {bigint} */
function xavAmirRtArityBHi(nm, c5) {
  switch (c5) {
    case 108n:
    {
      if ((al_equal(nm, "rt_b_len") || al_equal(nm, "rt_b_length"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_lt") || al_equal(nm, "rt_b_le"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 109n:
    {
      if (al_equal(nm, "rt_b_make_map")) {
        return 0n;
      } else if (al_equal(nm, "rt_b_monotonic_ns")) {
        return 0n;
      } else if (al_equal(nm, "rt_b_map_put")) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_mapp") ||
        al_equal(nm, "rt_b_map_len") ||
        al_equal(nm, "rt_b_map_keys") ||
        al_equal(nm, "rt_b_map_from_pairs") ||
        al_equal(nm, "rt_b_mmap_file") ||
        al_equal(nm, "rt_b_monitor"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_map_get") ||
        al_equal(nm, "rt_b_map_has") ||
        al_equal(nm, "rt_b_map_del") ||
        al_equal(nm, "rt_b_map_get_raw") ||
        al_equal(nm, "rt_b_map_has_raw") ||
        al_equal(nm, "rt_b_map_get_sym_raw") ||
        al_equal(nm, "rt_b_map_has_sym_raw") ||
        al_equal(nm, "rt_b_map_merge") ||
        al_equal(nm, "rt_b_member") ||
        al_equal(nm, "rt_b_make_pid"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 110n:
    {
      if (al_equal(nm, "rt_b_nth")) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_null") ||
        al_equal(nm, "rt_b_not") ||
        al_equal(nm, "rt_b_numberp") ||
        al_equal(nm, "rt_b_number_to_string"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_num_eq") || al_equal(nm, "rt_b_node_listen"))) {
        return 2n;
      } else if (al_equal(nm, "rt_b_node_connect")) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 112n:
    {
      if (al_equal(nm, "rt_b_pvec_new")) {
        return 0n;
      } else if (al_equal(nm, "rt_b_put")) {
        return 3n;
      } else if (al_equal(nm, "rt_b_pfold")) {
        return 4n;
      } else if ((al_equal(nm, "rt_b_pairp") ||
        al_equal(nm, "rt_b_pidp") ||
        al_equal(nm, "rt_b_parse_lisp") ||
        al_equal(nm, "rt_b_par_run") ||
        al_equal(nm, "rt_b_proc_spawn") ||
        al_equal(nm, "rt_b_proc_read_line") ||
        al_equal(nm, "rt_b_proc_wait") ||
        al_equal(nm, "rt_b_pvecp") ||
        al_equal(nm, "rt_b_pvec_len"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_pmap") ||
        al_equal(nm, "rt_b_pmap_vec") ||
        al_equal(nm, "rt_b_proc_write") ||
        al_equal(nm, "rt_b_pvec_ref") ||
        al_equal(nm, "rt_b_pvec_push"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 114n:
    {
      if ((al_equal(nm, "rt_b_read_line") ||
        al_equal(nm, "rt_b_recv") ||
        al_equal(nm, "rt_b_recv_stash_take"))) {
        return 0n;
      } else if ((al_equal(nm, "rt_b_reverse") ||
        al_equal(nm, "rt_b_read_file") ||
        al_equal(nm, "rt_b_sys_random_bytes") ||
        al_equal(nm, "rt_b_recv_timeout") ||
        al_equal(nm, "rt_b_recv_deadline") ||
        al_equal(nm, "rt_b_recv_mbox_raw") ||
        al_equal(nm, "rt_b_recv_stash_put"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 115n:
    {
      if ((al_equal(nm, "rt_b_sys_argv") ||
        al_equal(nm, "rt_b_sys_time_ns") ||
        al_equal(nm, "rt_b_sys_getcwd") ||
        al_equal(nm, "rt_b_self") ||
        al_equal(nm, "rt_b_strbuf_new"))) {
        return 0n;
      } else if (al_equal(nm, "rt_b_sys_fd_write_bytes")) {
        return 4n;
      } else if ((al_equal(nm, "rt_b_substring") ||
        al_equal(nm, "rt_b_string_eq_at") ||
        al_equal(nm, "rt_b_string_find") ||
        al_equal(nm, "rt_b_slice") ||
        al_equal(nm, "rt_b_shm_ring_call") ||
        al_equal(nm, "rt_b_sys_fd_read_ptr") ||
        al_equal(nm, "rt_b_sys_fd_read_exact_ptr") ||
        al_equal(nm, "rt_b_sys_fd_write_ptr"))) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_string_ref") ||
        al_equal(nm, "rt_b_string_join") ||
        al_equal(nm, "rt_b_spawn") ||
        al_equal(nm, "rt_b_send") ||
        al_equal(nm, "rt_b_sys_rename") ||
        al_equal(nm, "rt_b_sys_exec") ||
        al_equal(nm, "rt_b_sys_fd_read_bytes") ||
        al_equal(nm, "rt_b_slice_ref") ||
        al_equal(nm, "rt_b_slice_eq") ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_strbuf_push_")))) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_symbolp") ||
        al_equal(nm, "rt_b_stringp") ||
        al_equal(nm, "rt_b_slicep") ||
        al_equal(nm, "rt_b_string_length") ||
        al_equal(nm, "rt_b_slice_len") ||
        al_equal(nm, "rt_b_str") ||
        al_equal(nm, "rt_b_sym") ||
        al_equal(nm, "rt_b_string_downcase") ||
        al_equal(nm, "rt_b_string_to_symbol") ||
        al_equal(nm, "rt_b_symbol_to_string") ||
        al_equal(nm, "rt_b_string_to_number") ||
        al_equal(nm, "rt_b_sha256") ||
        al_equal(nm, "rt_b_sys_stat") ||
        al_equal(nm, "rt_b_sys_lstat") ||
        al_equal(nm, "rt_b_sys_readlink") ||
        al_equal(nm, "rt_b_sys_mkdir") ||
        al_equal(nm, "rt_b_sys_unlink") ||
        al_equal(nm, "rt_b_sys_readdir") ||
        al_equal(nm, "rt_b_slice_to_string") ||
        al_equal(nm, "rt_b_slice_to_symbol") ||
        al_equal(nm, "rt_b_shm_ring_attach") ||
        al_equal(nm, "rt_b_shm_ring_close") ||
        al_equal(nm, "rt_b_strbuf_len") ||
        al_equal(nm, "rt_b_strbuf_to_str"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 117n:
    {
      if ((al_equal(nm, "rt_b_unix_read_line_bounded") ||
        al_equal(nm, "rt_b_unix_write_bounded") ||
        al_equal(nm, "rt_b_u8_vec_set") ||
        al_equal(nm, "rt_b_u8_vec_find"))) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_unix_write") ||
        al_equal(nm, "rt_b_u8_vec_make") ||
        al_equal(nm, "rt_b_u8_vec_ref"))) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_unix_listen") ||
        al_equal(nm, "rt_b_unix_accept") ||
        al_equal(nm, "rt_b_unix_connect") ||
        al_equal(nm, "rt_b_unix_read_line") ||
        al_equal(nm, "rt_b_unix_close") ||
        al_equal(nm, "rt_b_u8_vecp") ||
        al_equal(nm, "rt_b_u8_vec_from_list") ||
        al_equal(nm, "rt_b_u8_vec_len") ||
        al_equal(nm, "rt_b_u8_vec_sum"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 118n:
    {
      if (al_equal(nm, "rt_b_vec_ref")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_vec_set")) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_vecp") || al_equal(nm, "rt_b_vec_len"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 119n:
    {
      if (al_equal(nm, "rt_b_write_stdout")) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_write_file") || al_equal(nm, "rt_b_write_elf_raw"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 120n:
    {
      if (al_equal(nm, "rt_b_xa_try")) {
        return 1n;
      } else if (al_equal(nm, "rt_b_xa_jit_call")) {
        return 3n;
      } else {
        return -1n;
      }
    }
    default:
    {
      return -1n;
    }
  }
}

/**
 * Return the SysV argument registers read by an `rt_*` target (using exact arity tables to avoid
 * false positives on dead scratch registers left by `h.catch.enter` or prior operations).
 */
// local
/** @returns {XaiIntList} */
function xavAmirRtCheckRegs(tgt) {
  if ((!stringp(tgt))) {
    return [7n, 6n, 2n, 1n, 8n, 9n];
  } else if (al_truthy(xavTrapLabelP(tgt))) {
    return null;
  } else if (al_equal(tgt, "rt_tail_guard")) {
    return [7n, 6n, 2n, 1n, 8n, 9n, 10n, 0n, 11n];
  } else if ((al_equal(tgt, "rt_call_clo") || al_equal(tgt, "rt_call_clo_vec"))) {
    return [7n, 6n, 2n, 10n];
  } else if (al_truthy(xavAmirRtVariadicP(tgt))) {
    return [7n, 6n];
  } else if (al_equal(tgt, "rt_arena_unwind_to")) {
    return [7n, 6n];
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    return [7n, 6n, 2n, 1n];
  } else if (((al_len(tgt) >= 6n) && al_truthy(xavStrStartsWithP(tgt, "rt_b_")))) {
    const c5 = al_at(tgt, 5n);
    const ar = ((c5 < 108n) ? xavAmirRtArityBLo(tgt, c5) : xavAmirRtArityBHi(tgt, c5));
    if ((ar >= 0n)) {
      return xavAmirArityRegs(ar);
    } else {
      return [7n, 6n, 2n, 1n, 8n, 9n];
    }
  } else if ((al_equal(tgt, "rt_arena_enter") ||
    al_equal(tgt, "rt_arena_exit_mv") ||
    al_equal(tgt, "rt_sandbox_tick") ||
    al_equal(tgt, "rt_acr_poll") ||
    al_equal(tgt, "rt_acr_self") ||
    al_equal(tgt, "rt_freeze_const_globals") ||
    al_equal(tgt, "rt_gc_entry"))) {
    return null;
  } else if ((al_equal(tgt, "rt_alloc") ||
    al_equal(tgt, "rt_alloc_slow") ||
    al_equal(tgt, "rt_arena_exit") ||
    al_equal(tgt, "rt_tail_guard_chk") ||
    al_equal(tgt, "rt_unwind_return") ||
    al_equal(tgt, "rt_bad_ret") ||
    al_equal(tgt, "rt_w1d_in_nursery") ||
    al_equal(tgt, "rt_w1d_vec_writable") ||
    al_equal(tgt, "rt_w1d_strbuf_writable") ||
    al_equal(tgt, "rt_f64_box") ||
    al_equal(tgt, "rt_f64_box_slow") ||
    al_equal(tgt, "rt_f64_unbox") ||
    al_equal(tgt, "rt_f64_to_str_raw") ||
    al_equal(tgt, "rt_i64_to_val") ||
    al_equal(tgt, "rt_u64_to_val") ||
    al_equal(tgt, "rt_val_to_i64") ||
    al_equal(tgt, "rt_val_to_raw_i64") ||
    al_equal(tgt, "rt_neg") ||
    al_equal(tgt, "rt_fbip_reverse") ||
    al_equal(tgt, "rt_ffi_alloc_buf"))) {
    return [7n];
  } else if ((al_equal(tgt, "rt_add2") ||
    al_equal(tgt, "rt_add2_fold") ||
    al_equal(tgt, "rt_sub2") ||
    al_equal(tgt, "rt_sub2_fold") ||
    al_equal(tgt, "rt_mul2") ||
    al_equal(tgt, "rt_mul2_fold") ||
    al_equal(tgt, "rt_div2") ||
    al_equal(tgt, "rt_mod2") ||
    al_equal(tgt, "rt_cmp") ||
    al_equal(tgt, "rt_cmp_i") ||
    al_equal(tgt, "rt_equal_bool") ||
    al_equal(tgt, "rt_str_append2") ||
    al_equal(tgt, "rt_rem_slot") ||
    al_equal(tgt, "rt_f64_both") ||
    al_equal(tgt, "rt_arena_unwind_to_depth") ||
    al_equal(tgt, "rt_cstr_to_num") ||
    al_equal(tgt, "rt_ffi_free_buf"))) {
    return [7n, 6n];
  } else if ((al_equal(tgt, "rt_fbip_map_put") ||
    al_equal(tgt, "rt_fbip_vec_set") ||
    al_equal(tgt, "rt_slice_chk") ||
    al_equal(tgt, "rt_str_range_to_str") ||
    al_equal(tgt, "rt_str_range_to_sym") ||
    al_equal(tgt, "rt_sha256_blocks_shani") ||
    al_equal(tgt, "rt_crc32c_hw"))) {
    return [7n, 6n, 2n];
  } else if ((al_equal(tgt, "rt_map_get_str_range") || al_equal(tgt, "rt_str_range_eq"))) {
    return [7n, 6n, 2n, 1n];
  } else {
    return [7n, 6n, 2n, 1n, 8n, 9n];
  }
}

/**
 * Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
 * (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
 */
// local
/** @param {bigint} treg @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckIndTgt(treg, st, fnName, idx) {
  const fpm = nth(10n, st);
  if (fpm.has(al_wrap((treg + 16n)))) {
    return (fnName + "@" + al_str(idx) + ": forbidden indirect transfer to thread-context pointer in " + xavRegName(treg));
  } else if (fpm.has(treg)) {
    return (fnName + "@" + al_str(idx) + ": forbidden indirect transfer to frame pointer in " + xavRegName(treg));
  } else {
    return "";
  }
}

/**
 * Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
 * Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
 * `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
 */
/** @param {bigint} op @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCallProvErr(op, tgt, st, fnName, idx) {
  if (((op === 59n) || (op === 60n))) {
    if (numberp(tgt)) {
      return xavAmirCheckIndTgt(tgt, st, fnName, idx);
    } else {
      return "";
    }
  } else if (((!stringp(tgt)) || (!(al_truthy(xavStrStartsWithP(tgt, "rt_")))))) {
    return "";
  } else if (al_truthy(xavTrapLabelP(tgt))) {
    return "";
  } else if (al_equal(tgt, "rt_arena_unwind_to")) {
    return (fnName + "@" + al_str(idx) + ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block");
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    return xavAmirCheckArgRegs([7n, 6n, 2n, 1n], st, tgt, -1n, 7n, -1n, fnName, idx);
  } else if (al_equal(tgt, "rt_tail_guard")) {
    return xavAmirCheckArgRegs([7n, 6n, 2n, 1n, 8n, 9n, 10n, 0n, 11n], st, tgt, -1n, 11n, -1n, fnName, idx);
  } else if (al_equal(tgt, "rt_call_clo")) {
    const we = xavAmirStagedWindowErr(st, 6n, 2n, tgt, fnName, idx);
    if ((!(al_equal(we, "")))) {
      return we;
    } else {
      return xavAmirCheckArgRegs([7n, 6n, 2n, 10n], st, tgt, 2n, -1n, -1n, fnName, idx);
    }
  } else if (al_truthy(xavAmirRtVariadicP(tgt))) {
    const we = xavAmirStagedWindowErr(st, 7n, 6n, tgt, fnName, idx);
    if ((!(al_equal(we, "")))) {
      return we;
    } else {
      return xavAmirCheckArgRegs([7n, 6n], st, tgt, 6n, -1n, -1n, fnName, idx);
    }
  } else {
    return xavAmirCheckArgRegs(xavAmirRtCheckRegs(tgt), st, tgt, -1n, -1n, -1n, fnName, idx);
  }
}

