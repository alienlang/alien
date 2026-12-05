// [Alien pure view (rust) | 84 fns, 0 structs | 1 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Valtype byte for i32 values.
pub fn xa_obj_wasm_i32() -> Val {
    127
}

/// Valtype byte for i64 values.
pub fn xa_obj_wasm_i64() -> Val {
    126
}

/// Valtype byte for f32 values.
pub fn xa_obj_wasm_f32() -> Val {
    125
}

/// Valtype byte for f64 values.
pub fn xa_obj_wasm_f64() -> Val {
    124
}

/// Block type byte for an empty (void) structured block.
pub fn xa_obj_wasm_bt_void() -> Val {
    64
}

/// Prepend one byte (masked to 0..255) onto a reversed accumulator.
pub fn xa_obj_wasm_b(x: Val, acc: Val) -> Val {
    cons((x & 255), acc)
}

/// Prepend a list of literal bytes (in forward order) onto a reversed accumulator.
pub fn xa_obj_wasm_bs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_obj_wasm_bs(tail(xs), cons(head(xs), acc))
    }
}

/// Prepend an unsigned LEB128 integer (any non-negative magnitude, BigInt-safe) onto a reversed accumulator.
pub fn xa_obj_wasm_uleb(v: Val, acc: Val) -> Val {
    if (v < 0) {
        panic!("{}", "xa-obj-wasm: negative unsigned LEB128 immediate");
    } else {
        xa_obj_wasm_uleb_loop(v, acc)
    }
}

/// Emit the remaining groups after checking the unsigned LEB128 input.
pub fn xa_obj_wasm_uleb_loop(v: Val, acc: Val) -> Val {
    let byte = al_mod(v, 128);
    let rest = al_div((v - byte), 128);
    if (rest == 0) {
        cons(byte, acc)
    } else {
        xa_obj_wasm_uleb_loop(rest, cons((byte + 128), acc))
    }
}

/// Prepend a signed LEB128 integer (BigInt-safe, floored arithmetic) onto a reversed accumulator.
pub fn xa_obj_wasm_sleb(v: Val, acc: Val) -> Val {
    let byte = al_mod(v, 128);
    let rest = al_div((v - byte), 128);
    let sign = (byte & 64);
    if (((rest == 0) && (sign == 0)) || ((rest == -1) && (sign == 64))) {
        cons(byte, acc)
    } else {
        xa_obj_wasm_sleb(rest, cons((byte + 128), acc))
    }
}

/// Normalize a raw 64-bit bit pattern for the signed LEB128 representation.
pub fn xa_obj_wasm_norm_i64(v: Val) -> Val {
    if ((v >= -9223372036854775808) && (v < 9223372036854775808i128)) {
        v
    } else {
        let m = al_mod(v, 18446744073709551616i128);
        if (m >= 9223372036854775808i128) {
            (m - 18446744073709551616i128)
        } else {
            m
        }
    }
}

/// Normalize an integer into the signed 32-bit range.
pub fn xa_obj_wasm_norm_i32(v: Val) -> Val {
    let m = al_mod(v, 4294967296);
    if (m >= 2147483648) {
        (m - 4294967296)
    } else {
        m
    }
}

/// Prepend a little-endian fixed-width unsigned integer of `n` bytes onto a reversed accumulator.
pub fn xa_obj_wasm_le(v: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        let byte = al_mod(v, 256);
        xa_obj_wasm_le(al_div((v - byte), 256), al_wrap((n - 1)), cons(byte, acc))
    }
}

/// Prepend the raw bytes of a string (length-prefixed as a wasm `name`) onto a reversed accumulator.
pub fn xa_obj_wasm_name(s: Val, acc: Val) -> Val {
    xa_obj_wasm_str_bytes(s, 0, s.len(), xa_obj_wasm_uleb(s.len(), acc))
}

/// Prepend the bytes of `s[i..n)` onto a reversed accumulator.
pub fn xa_obj_wasm_str_bytes(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_obj_wasm_str_bytes(s, al_wrap((i + 1)), n, cons(al_at(s, i), acc))
    }
}

/// Prepend a forward byte list onto a reversed accumulator (alias of xa-obj-wasm-bs for clarity at call sites).
pub fn xa_obj_wasm_fwd(xs: Val, acc: Val) -> Val {
    xa_obj_wasm_bs(xs, acc)
}

/// Return the length of a list without Stage-0 recursion.
pub fn xa_obj_wasm_len(xs: Val) -> Val {
    xa_obj_wasm_len_loop(xs, 0)
}

/// Tail-recursive list length counter.
pub fn xa_obj_wasm_len_loop(xs: Val, n: Val) -> Val {
    if xs.is_none() {
        n
    } else {
        xa_obj_wasm_len_loop(tail(xs), al_wrap((n + 1)))
    }
}

/// Reverse a list (forward bytes from a reversed accumulator).
pub fn xa_obj_wasm_rev(xs: Val) -> Val {
    reverse(xs)
}

/// Emit a one-byte opcode.
pub fn xa_obj_wasm_op(code: Val, acc: Val) -> Val {
    cons(code, acc)
}

/// Emit an opcode followed by one unsigned LEB immediate (local/global/func/label indices).
pub fn xa_obj_wasm_op_u(code: Val, x: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(x, cons(code, acc))
}

/// Emit an opcode followed by two unsigned LEB immediates (call_indirect, memarg).
pub fn xa_obj_wasm_op_uu(code: Val, x: Val, y: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(y, xa_obj_wasm_uleb(x, cons(code, acc)))
}

/// Emit `i32.const v`.
pub fn xa_obj_wasm_i32_const(v: Val, acc: Val) -> Val {
    xa_obj_wasm_sleb(xa_obj_wasm_norm_i32(v), cons(65, acc))
}

/// Emit `i64.const v`.
pub fn xa_obj_wasm_i64_const(v: Val, acc: Val) -> Val {
    xa_obj_wasm_sleb(xa_obj_wasm_norm_i64(v), cons(66, acc))
}

/// Emit `f64.const` from a raw 64-bit IEEE bit pattern (any integer; normalized to u64 little-endian).
pub fn xa_obj_wasm_f64_const_bits(bits: Val, acc: Val) -> Val {
    xa_obj_wasm_le(al_mod(bits, 18446744073709551616i128), 8, cons(68, acc))
}

/// Emit `f32.const` from a raw 32-bit IEEE bit pattern.
pub fn xa_obj_wasm_f32_const_bits(bits: Val, acc: Val) -> Val {
    xa_obj_wasm_le(al_mod(bits, 4294967296), 4, cons(67, acc))
}

/// Emit `local.get i`.
pub fn xa_obj_wasm_local_get(i: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(i, cons(32, acc))
}

/// Emit `local.set i`.
pub fn xa_obj_wasm_local_set(i: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(i, cons(33, acc))
}

/// Emit `local.tee i`.
pub fn xa_obj_wasm_local_tee(i: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(i, cons(34, acc))
}

/// Emit `global.get i`.
pub fn xa_obj_wasm_global_get(i: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(i, cons(35, acc))
}

/// Emit `global.set i`.
pub fn xa_obj_wasm_global_set(i: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(i, cons(36, acc))
}

/// Emit `call f`.
pub fn xa_obj_wasm_call(f: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(f, cons(16, acc))
}

/// Emit `return_call f` (tail-call proposal).
pub fn xa_obj_wasm_return_call(f: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(f, cons(18, acc))
}

/// Emit `call_indirect type table0`.
pub fn xa_obj_wasm_call_indirect(ty: Val, acc: Val) -> Val {
    cons(0, xa_obj_wasm_uleb(ty, cons(17, acc)))
}

/// Emit `return_call_indirect type table0` (tail-call proposal).
pub fn xa_obj_wasm_return_call_indirect(ty: Val, acc: Val) -> Val {
    cons(0, xa_obj_wasm_uleb(ty, cons(19, acc)))
}

/// Emit `br depth`.
pub fn xa_obj_wasm_br(d: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(d, cons(12, acc))
}

/// Emit `br_if depth`.
pub fn xa_obj_wasm_br_if(d: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(d, cons(13, acc))
}

/// Emit `br_table` with a forward list of label depths and a default depth.
pub fn xa_obj_wasm_br_table(depths: Val, dflt: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(dflt, xa_obj_wasm_br_table_loop(depths, xa_obj_wasm_uleb(xa_obj_wasm_len(depths), cons(14, acc))))
}

/// Emit each br_table target depth.
pub fn xa_obj_wasm_br_table_loop(ds: Val, acc: Val) -> Val {
    if ds.is_none() {
        acc
    } else {
        xa_obj_wasm_br_table_loop(tail(ds), xa_obj_wasm_uleb(head(ds), acc))
    }
}

/// Emit `block` with a block type byte (64 = void, or a valtype byte).
pub fn xa_obj_wasm_block(bt: Val, acc: Val) -> Val {
    cons(bt, cons(2, acc))
}

/// Emit `loop` with a block type byte.
pub fn xa_obj_wasm_loop(bt: Val, acc: Val) -> Val {
    cons(bt, cons(3, acc))
}

/// Emit `if` with a block type byte.
pub fn xa_obj_wasm_if(bt: Val, acc: Val) -> Val {
    cons(bt, cons(4, acc))
}

/// Emit `else`.
pub fn xa_obj_wasm_else(acc: Val) -> Val {
    cons(5, acc)
}

/// Emit `end`.
pub fn xa_obj_wasm_end(acc: Val) -> Val {
    cons(11, acc)
}

/// Emit `return`.
pub fn xa_obj_wasm_return(acc: Val) -> Val {
    cons(15, acc)
}

/// Emit `unreachable`.
pub fn xa_obj_wasm_unreachable(acc: Val) -> Val {
    cons(0, acc)
}

/// Emit `drop`.
pub fn xa_obj_wasm_drop(acc: Val) -> Val {
    cons(26, acc)
}

/// Emit `select` (numeric operands).
pub fn xa_obj_wasm_select(acc: Val) -> Val {
    cons(27, acc)
}

/// Emit a load/store opcode with memarg (align log2, offset).
pub fn xa_obj_wasm_mem(code: Val, align: Val, off: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, cons(code, acc)))
}

/// Emit `memory.size 0`.
pub fn xa_obj_wasm_memory_size(acc: Val) -> Val {
    cons(0, cons(63, acc))
}

/// Emit `memory.grow 0`.
pub fn xa_obj_wasm_memory_grow(acc: Val) -> Val {
    cons(0, cons(64, acc))
}

/// Emit a 0xFC-prefixed opcode (saturating truncation and bulk memory) with sub-opcode `sub`.
pub fn xa_obj_wasm_fc(sub: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(sub, cons(252, acc))
}

/// Emit `memory.copy 0 0`.
pub fn xa_obj_wasm_memory_copy(acc: Val) -> Val {
    cons(0, cons(0, xa_obj_wasm_fc(10, acc)))
}

/// Emit `memory.fill 0`.
pub fn xa_obj_wasm_memory_fill(acc: Val) -> Val {
    cons(0, xa_obj_wasm_fc(11, acc))
}

/// Emit legacy-EH `try` with a block type.
pub fn xa_obj_wasm_try(bt: Val, acc: Val) -> Val {
    cons(bt, cons(6, acc))
}

/// Emit legacy-EH `catch tag`.
pub fn xa_obj_wasm_catch(tag: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(tag, cons(7, acc))
}

/// Emit legacy-EH `catch_all`.
pub fn xa_obj_wasm_catch_all(acc: Val) -> Val {
    cons(25, acc)
}

/// Emit legacy-EH `throw tag`.
pub fn xa_obj_wasm_throw(tag: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(tag, cons(8, acc))
}

/// Emit legacy-EH `rethrow depth`.
pub fn xa_obj_wasm_rethrow(d: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(d, cons(9, acc))
}

/// Fetch an alist entry value from a module spec, or nil.
pub fn xa_obj_wasm_spec_get(spec: Val, k: Val) -> Val {
    if spec.is_none() {
        None
    } else if al_eq(head(head(spec)), k) {
        tail(head(spec))
    } else {
        xa_obj_wasm_spec_get(tail(spec), k)
    }
}

/// Prepend a vector of valtypes (length-prefixed) onto a reversed accumulator.
pub fn xa_obj_wasm_valtypes(vs: Val, acc: Val) -> Val {
    xa_obj_wasm_bs(vs, xa_obj_wasm_uleb(xa_obj_wasm_len(vs), acc))
}

/// Encode the type section entries.
pub fn xa_obj_wasm_enc_types(ts: Val, acc: Val) -> Val {
    if ts.is_none() {
        acc
    } else {
        let t0 = head(ts);
        xa_obj_wasm_enc_types(tail(ts), xa_obj_wasm_valtypes(nth(1, t0), xa_obj_wasm_valtypes(nth(0, t0), cons(96, acc))))
    }
}

/// Encode function import entries.
pub fn xa_obj_wasm_enc_imports(is: Val, acc: Val) -> Val {
    if is.is_none() {
        acc
    } else {
        let i0 = head(is);
        xa_obj_wasm_enc_imports(tail(is), xa_obj_wasm_uleb(nth(2, i0), cons(0, xa_obj_wasm_name(nth(1, i0), xa_obj_wasm_name(nth(0, i0), acc)))))
    }
}

/// Encode the function section (type index per defined function).
pub fn xa_obj_wasm_enc_funcsec(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        xa_obj_wasm_enc_funcsec(tail(fs), xa_obj_wasm_uleb(nth(0, head(fs)), acc))
    }
}

/// Encode resizable limits (min, optional max).
pub fn xa_obj_wasm_limits(mn: Val, mx: Val, acc: Val) -> Val {
    if mx.is_none() {
        xa_obj_wasm_uleb(mn, cons(0, acc))
    } else {
        xa_obj_wasm_uleb(mx, xa_obj_wasm_uleb(mn, cons(1, acc)))
    }
}

/// Encode global entries.
pub fn xa_obj_wasm_enc_globals(gs: Val, acc: Val) -> Val {
    if gs.is_none() {
        acc
    } else {
        let g = head(gs);
        xa_obj_wasm_enc_globals(tail(gs), cons(
            11,
            xa_obj_wasm_bs(nth(2, g), cons((if al_truthy(&(nth(1, g))) { 1 } else { 0 }), cons(nth(0, g), acc)))
        ))
    }
}

/// Reject duplicate names across all export kinds before producing an invalid module.
pub fn xa_obj_wasm_check_exports(es: Val, seen: Val) -> Val {
    if es.is_none() {
        true
    } else {
        let name = nth(0, head(es));
        if seen.contains_key(name) {
            panic!("{}", concat("unsupported on wasm32: duplicate export name ", name));
        } else {
            xa_obj_wasm_check_exports(tail(es), map_put(seen, name, true))
        }
    }
}

/// Encode export entries.
pub fn xa_obj_wasm_enc_exports(es: Val, acc: Val) -> Val {
    if es.is_none() {
        acc
    } else {
        let e = head(es);
        xa_obj_wasm_enc_exports(tail(es), xa_obj_wasm_uleb(nth(2, e), cons(nth(1, e), xa_obj_wasm_name(nth(0, e), acc))))
    }
}

/// Encode a list of unsigned indices (length-prefixed).
pub fn xa_obj_wasm_idx_vec(xs: Val, acc: Val) -> Val {
    xa_obj_wasm_idx_loop(xs, xa_obj_wasm_uleb(xa_obj_wasm_len(xs), acc))
}

/// Encode each index of an index vector.
pub fn xa_obj_wasm_idx_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_obj_wasm_idx_loop(tail(xs), xa_obj_wasm_uleb(head(xs), acc))
    }
}

/// Encode active element segments for table 0 (flags 0, i32.const offset).
pub fn xa_obj_wasm_enc_elems(es: Val, acc: Val) -> Val {
    if es.is_none() {
        acc
    } else {
        let e = head(es);
        xa_obj_wasm_enc_elems(tail(es), xa_obj_wasm_idx_vec(nth(1, e), cons(11, xa_obj_wasm_i32_const(nth(0, e), cons(0, acc)))))
    }
}

/// Encode active data segments for memory 0 (flags 0, i32.const offset).
pub fn xa_obj_wasm_enc_datas(ds: Val, acc: Val) -> Val {
    if ds.is_none() {
        acc
    } else {
        let d = head(ds);
        let bs = nth(1, d);
        xa_obj_wasm_enc_datas(tail(ds), xa_obj_wasm_bs(bs, xa_obj_wasm_uleb(xa_obj_wasm_len(bs), cons(11, xa_obj_wasm_i32_const(nth(0, d), cons(0, acc))))))
    }
}

/// Compress a list of local valtypes into (count type) runs (reversed run list).
pub fn xa_obj_wasm_local_runs(ls: Val, cur: Val, cnt: Val, acc: Val) -> Val {
    if ls.is_none() {
        if (cnt > 0) {
            cons(vec![cnt, cur], acc)
        } else {
            acc
        }
    } else if ((cnt > 0) && (head(ls) == cur)) {
        xa_obj_wasm_local_runs(tail(ls), cur, al_wrap((cnt + 1)), acc)
    } else {
        xa_obj_wasm_local_runs(tail(ls), head(ls), 1, (if (cnt > 0) { cons(vec![cnt, cur], acc) } else { acc }))
    }
}

/// Encode local declaration runs (already in forward order).
pub fn xa_obj_wasm_enc_local_runs(rs: Val, acc: Val) -> Val {
    if rs.is_none() {
        acc
    } else {
        xa_obj_wasm_enc_local_runs(tail(rs), cons(nth(1, head(rs)), xa_obj_wasm_uleb(nth(0, head(rs)), acc)))
    }
}

/// Encode one function body (locals + instructions + end) as a size-prefixed entry.
pub fn xa_obj_wasm_enc_body(f: Val, acc: Val) -> Val {
    let runs = reverse(xa_obj_wasm_local_runs(nth(1, f), 0, 0, None));
    let hdr = xa_obj_wasm_enc_local_runs(runs, xa_obj_wasm_uleb(xa_obj_wasm_len(runs), None));
    let body = nth(2, f);
    let sz = al_wrap((al_wrap((xa_obj_wasm_len(hdr) + xa_obj_wasm_len(body))) + 1));
    cons(11, xa_obj_wasm_bs(body, xa_obj_wasm_bs(reverse(hdr), xa_obj_wasm_uleb(sz, acc))))
}

/// Encode all function bodies of the code section.
pub fn xa_obj_wasm_enc_code(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        xa_obj_wasm_enc_code(tail(fs), xa_obj_wasm_enc_body(head(fs), acc))
    }
}

/// Encode the function-name subsection entries (index, name).
pub fn xa_obj_wasm_enc_fnames(ns: Val, i: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        xa_obj_wasm_enc_fnames(tail(ns), al_wrap((i + 1)), xa_obj_wasm_name(head(ns), xa_obj_wasm_uleb(i, acc)))
    }
}

/// Append a section `(id size content)` given its REVERSED content accumulator; skipped when `emit-p` is nil.
pub fn xa_obj_wasm_section(id: Val, content_rev: Val, emit_p: Val, acc: Val) -> Val {
    if (!al_truthy(&(emit_p))) {
        acc
    } else {
        xa_obj_wasm_bs(reverse(content_rev), xa_obj_wasm_uleb(xa_obj_wasm_len(content_rev), cons(id, acc)))
    }
}

/// Encode a module spec alist into the forward byte list of a binary .wasm module.
pub fn xa_obj_wasm_emit(spec: Val) -> Val {
    let types = xa_obj_wasm_spec_get(spec, sym("types"));
    let imports = xa_obj_wasm_spec_get(spec, sym("imports"));
    let funcs = xa_obj_wasm_spec_get(spec, sym("funcs"));
    let table = xa_obj_wasm_spec_get(spec, sym("table"));
    let memory = xa_obj_wasm_spec_get(spec, sym("memory"));
    let tags = xa_obj_wasm_spec_get(spec, sym("tags"));
    let globals = xa_obj_wasm_spec_get(spec, sym("globals"));
    let exports = xa_obj_wasm_spec_get(spec, sym("exports"));
    let _ = xa_obj_wasm_check_exports(exports, HashMap::new());
    let start = xa_obj_wasm_spec_get(spec, sym("start"));
    let elems = xa_obj_wasm_spec_get(spec, sym("elems"));
    let datas = xa_obj_wasm_spec_get(spec, sym("datas"));
    let names = xa_obj_wasm_spec_get(spec, sym("names"));
    let customs = xa_obj_wasm_spec_get(spec, sym("customs"));
    let a0 = xa_obj_wasm_bs(vec![0, 97, 115, 109, 1, 0, 0, 0], None);
    let a1 = xa_obj_wasm_section(1, xa_obj_wasm_enc_types(types, xa_obj_wasm_uleb(xa_obj_wasm_len(types), None)), (!types.is_none()), a0);
    let a2 = xa_obj_wasm_section(2, xa_obj_wasm_enc_imports(imports, xa_obj_wasm_uleb(xa_obj_wasm_len(imports), None)), (!imports.is_none()), a1);
    let a3 = xa_obj_wasm_section(3, xa_obj_wasm_enc_funcsec(funcs, xa_obj_wasm_uleb(xa_obj_wasm_len(funcs), None)), (!funcs.is_none()), a2);
    let a4 = xa_obj_wasm_section(4, if table.is_none() {
        None
    } else {
        xa_obj_wasm_limits(nth(0, table), nth(1, table), vec![112, 1])
    }, (!table.is_none()), a3);
    let a5 = xa_obj_wasm_section(5, if memory.is_none() {
        None
    } else {
        xa_obj_wasm_limits(nth(0, memory), nth(1, memory), vec![1])
    }, (!memory.is_none()), a4);
    let a5t = xa_obj_wasm_section(13, xa_obj_wasm_enc_tags(tags, xa_obj_wasm_uleb(xa_obj_wasm_len(tags), None)), (!tags.is_none()), a5);
    let a6 = xa_obj_wasm_section(6, xa_obj_wasm_enc_globals(globals, xa_obj_wasm_uleb(xa_obj_wasm_len(globals), None)), (!globals.is_none()), a5t);
    let a7 = xa_obj_wasm_section(7, xa_obj_wasm_enc_exports(exports, xa_obj_wasm_uleb(xa_obj_wasm_len(exports), None)), (!exports.is_none()), a6);
    let a8 = xa_obj_wasm_section(8, (if start.is_none() { None } else { xa_obj_wasm_uleb(start, None) }), (!start.is_none()), a7);
    let a9 = xa_obj_wasm_section(9, xa_obj_wasm_enc_elems(elems, xa_obj_wasm_uleb(xa_obj_wasm_len(elems), None)), (!elems.is_none()), a8);
    let a10 = xa_obj_wasm_section(10, xa_obj_wasm_enc_code(funcs, xa_obj_wasm_uleb(xa_obj_wasm_len(funcs), None)), (!funcs.is_none()), a9);
    let a11 = xa_obj_wasm_section(11, xa_obj_wasm_enc_datas(datas, xa_obj_wasm_uleb(xa_obj_wasm_len(datas), None)), (!datas.is_none()), a10);
    let __th_1 = if names.is_none() {
        a11
    } else {
        {
            let sub = xa_obj_wasm_enc_fnames(names, 0, xa_obj_wasm_uleb(xa_obj_wasm_len(names), None));
            let sub1 = xa_obj_wasm_bs(reverse(sub), xa_obj_wasm_uleb(xa_obj_wasm_len(sub), vec![1]));
            let content = xa_obj_wasm_name("name", None);
            xa_obj_wasm_section(0, xa_obj_wasm_bs(reverse(sub1), content), true, a11)
        }
    };
    let __th_2 = xa_obj_wasm_enc_customs(customs, __th_1);
    reverse(__th_2)
}

/// Append custom sections (name, raw string payload).
pub fn xa_obj_wasm_enc_customs(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        let c = head(cs);
        xa_obj_wasm_enc_customs(tail(cs), xa_obj_wasm_section(0, xa_obj_wasm_str_bytes(nth(1, c), 0, (nth(1, c)).len(), xa_obj_wasm_name(nth(0, c), None)), true, acc))
    }
}

/// Encode exception tag entries (attribute 0 = exception, function type index).
pub fn xa_obj_wasm_enc_tags(ts: Val, acc: Val) -> Val {
    if ts.is_none() {
        acc
    } else {
        xa_obj_wasm_enc_tags(tail(ts), xa_obj_wasm_uleb(head(ts), cons(0, acc)))
    }
}

/// Build a small module exercising every section and the tail-call, br_table, memory and EH encoders.
pub fn xa_obj_wasm_selftest_spec() -> Val {
    let i64_2 = xa_obj_wasm_i64();
    let i32 = xa_obj_wasm_i32();
    let b0 = {
        let __th_1 = None;
        let __th_2 = xa_obj_wasm_i64_const(0, __th_1);
        let __th_3 = xa_obj_wasm_local_set(1, __th_2);
        let __th_4 = xa_obj_wasm_block(64, __th_3);
        let __th_5 = xa_obj_wasm_loop(64, __th_4);
        let __th_6 = xa_obj_wasm_local_get(0, __th_5);
        let __th_7 = xa_obj_wasm_op(80, __th_6);
        let __th_8 = xa_obj_wasm_br_if(1, __th_7);
        let __th_9 = xa_obj_wasm_block(64, __th_8);
        let __th_10 = xa_obj_wasm_i32_const(0, __th_9);
        let __th_11 = xa_obj_wasm_br_table(vec![0, 0], 0, __th_10);
        let __th_12 = xa_obj_wasm_end(__th_11);
        let __th_13 = xa_obj_wasm_local_get(1, __th_12);
        let __th_14 = xa_obj_wasm_local_get(0, __th_13);
        let __th_15 = xa_obj_wasm_op(124, __th_14);
        let __th_16 = xa_obj_wasm_local_set(1, __th_15);
        let __th_17 = xa_obj_wasm_local_get(0, __th_16);
        let __th_18 = xa_obj_wasm_i64_const(1, __th_17);
        let __th_19 = xa_obj_wasm_op(125, __th_18);
        let __th_20 = xa_obj_wasm_local_set(0, __th_19);
        let __th_21 = xa_obj_wasm_br(0, __th_20);
        let __th_22 = xa_obj_wasm_end(__th_21);
        let __th_23 = xa_obj_wasm_end(__th_22);
        let __th_24 = xa_obj_wasm_local_get(1, __th_23);
        xa_obj_wasm_return_call(2, __th_24)
    };
    let b1 = {
        let __th_1 = None;
        let __th_2 = xa_obj_wasm_i32_const(4096, __th_1);
        let __th_3 = xa_obj_wasm_local_get(0, __th_2);
        let __th_4 = xa_obj_wasm_mem(55, 3, 0, __th_3);
        let __th_5 = xa_obj_wasm_i32_const(4096, __th_4);
        let __th_6 = xa_obj_wasm_mem(41, 3, 0, __th_5);
        let __th_7 = xa_obj_wasm_memory_size(__th_6);
        xa_obj_wasm_drop(__th_7)
    };
    let b2 = {
        let __th_1 = None;
        let __th_2 = xa_obj_wasm_try(64, __th_1);
        let __th_3 = xa_obj_wasm_throw(0, __th_2);
        let __th_4 = xa_obj_wasm_catch(0, __th_3);
        let __th_5 = xa_obj_wasm_end(__th_4);
        let __th_6 = xa_obj_wasm_i64_const(-7046029254386353131, __th_5);
        let __th_7 = xa_obj_wasm_drop(__th_6);
        let __th_8 = xa_obj_wasm_i64_const(5, __th_7);
        let __th_9 = xa_obj_wasm_i32_const(0, __th_8);
        xa_obj_wasm_return_call_indirect(0, __th_9)
    };
    let b3 = {
        let __th_1 = None;
        let __th_2 = xa_obj_wasm_call(0, __th_1);
        let __th_3 = xa_obj_wasm_i64_const(9223372036854775808i128, __th_2);
        let __th_4 = xa_obj_wasm_op(133, __th_3);
        let __th_5 = xa_obj_wasm_global_set(0, __th_4);
        let __th_6 = xa_obj_wasm_i32_const(1, __th_5);
        let __th_7 = xa_obj_wasm_memory_grow(__th_6);
        xa_obj_wasm_drop(__th_7)
    };
    vec![
        cons(sym("types"), vec![vec![vec![i64_2], vec![i64_2]], vec![None, vec![i64_2]], vec![None, None]]),
        cons(sym("imports"), vec![vec!["fixture", "init", 1]]),
        cons(
            sym("funcs"),
            vec![
                vec![0, vec![i64_2], reverse(b0)],
                vec![0, None, reverse(b1)],
                vec![1, None, reverse(b2)],
                vec![2, None, reverse(b3)]
            ]
        ),
        cons(sym("table"), vec![1, 1]),
        cons(sym("memory"), vec![1, 16]),
        cons(sym("tags"), vec![2]),
        cons(sym("globals"), vec![vec![i64_2, true, reverse(xa_obj_wasm_i64_const(0, None))]]),
        cons(
            sym("exports"),
            vec![vec!["sum", 0, 1], vec!["eh", 0, 3], vec!["memory", 2, 0], vec!["g0", 3, 0]]
        ),
        cons(sym("start"), 4),
        cons(sym("elems"), vec![vec![0, vec![2]]]),
        cons(sym("datas"), vec![vec![8192, vec![104, 105]]]),
        cons(sym("names"), vec!["fixture_init", "sum", "mem_rt", "eh", "fixture_start"]),
        cons(sym("customs"), vec![vec!["alien.fixture", "encoder"]])
    ]
}

/// Encode the self-test module (validated live by tests/multi_target/wasm32_e2e_test.aln under node/bun).
pub fn xa_obj_wasm_selftest_bytes() -> Val {
    xa_obj_wasm_emit(xa_obj_wasm_selftest_spec())
}

/// CLI entry (`alien-compiler --call xa-obj-wasm-selftest-cli -- <out.wasm>`) writing the encoder self-test module.
// !caps: (!io !fs)
pub fn xa_obj_wasm_selftest_cli() -> Val {
    let av = xa_obj_cli_after_dd(sys_argv());
    let out = (if pairp(av) { head(av) } else { "selftest.wasm" });
    xa_obj_write_file(out, xa_obj_wasm_selftest_bytes());
    0
}

