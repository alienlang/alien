// [Alien pure view (rust) | 127 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Local index of an SSA value in the current function (error when unknown).
pub fn xa_be_wasm_loc(name: Val, fx: Val) -> Val {
    let i = fx.get("loc").get(name);
    if i.is_none() {
        panic!("{}", concat("xa-be-wasm: unknown SSA value ", name.to_string(), " in ", fx.get("name").to_string()));
    } else {
        i
    }
}

/// Tagged word of SSA value name when it is a rematerialized constant (xa-be-wasm-kconst-map), else nil.
pub fn xa_be_wasm_kconst_of(name: Val, fx: Val) -> Val {
    let km = fx.get("kconst");
    if km.is_none() {
        None
    } else {
        km.get(name)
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
    } else if al_truthy(&(xa_air_hex_imm_p(a1))) {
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

/// Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val, deduplicated by raw bits.
pub fn xa_be_wasm_static_f64_box(bits: Val, mc: Val, acc: Val) -> Val {
    let fmap = mc.get("f64-lbls");
    let hit = (if fmap.is_none() { None } else { fmap.get(bits) });
    if (!hit.is_none()) {
        cons(xa_be_wasm_addr64(hit, 5, acc), mc)
    } else {
        let lp = xa_be_wasm_new_lbl("xbw_df64_", mc);
        let lbl = head(lp);
        let mc1 = {
            let __th_1 = tail(lp);
            let __th_2 = xa_be_wasm_emit_data(vec![50], __th_1);
            let __th_3 = xa_be_wasm_emit_data(vec![0, lbl], __th_2);
            let __th_4 = xa_be_wasm_emit_data(vec![46, 4312], __th_3);
            xa_be_wasm_emit_data(vec![46, bits], __th_4)
        };
        let mc2 = (if fmap.is_none() { mc1 } else { map_put(mc1, "f64-lbls", map_put(fmap, bits, lbl)) });
        cons(xa_be_wasm_addr64(lbl, 5, acc), mc2)
    }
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
    if al_truthy(&(xa_be_a64_fixnum_fits(n))) {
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
            } else if (stringp(payload) || pairp(payload) || vecp(payload)) {
                let rmap = mc.get("raw-lbls");
                let rkey = if rmap.is_none() {
                    None
                } else {
                    concat((if al_truthy(&(fx.get("rt-p"))) { "r:" } else { "u:" }), lbl.to_string())
                };
                let hit = (if rkey.is_none() { None } else { rmap.get(rkey) });
                if (!hit.is_none()) {
                    if (head(hit) == payload) {
                        cons(xa_be_wasm_addr64(tail(hit), 0, acc), mc)
                    } else {
                        panic!("{}", concat("xa-be-wasm: conflicting raw data payload for label ", rkey));
                    }
                } else {
                    let lp = xa_be_wasm_new_lbl("xbw_dr_", mc);
                    let l2 = head(lp);
                    let mc1 = tail(lp);
                    let mc2 = if stringp(payload) {
                        map_put(mc1, "cmod", xa_be_a64_emit_raw_str_data(l2, payload, mc1.get("cmod")))
                    } else {
                        {
                            let m1 = {
                                let __th_1 = mc1;
                                let __th_2 = xa_be_wasm_emit_data(vec![50], __th_1);
                                xa_be_wasm_emit_data(vec![0, l2], __th_2)
                            };
                            let cm = xa_be_a64_emit_byte_list_data(xa_be_a64_vec_to_list(payload), m1.get("cmod"));
                            map_put(m1, "cmod", cm)
                        }
                    };
                    let mc3 = if rkey.is_none() {
                        mc2
                    } else {
                        map_put(mc2, "raw-lbls", map_put(rmap, rkey, cons(payload, l2)))
                    };
                    cons(xa_be_wasm_addr64(l2, 0, acc), mc3)
                }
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
            if al_truthy(&(boxed)) {
                xa_be_wasm_static_f64_box(bits, mc, acc)
            } else {
                cons(xa_obj_wasm_i64_const(bits, acc), mc)
            }
        } else if ((kind == "u8-vec") || (kind == "i32-vec") || (kind == "i64-vec")) {
            xa_be_wasm_tvec_const(kind, payload, mc, acc)
        } else if ((kind == "pair") || (kind == "vec") || (kind == "map")) {
            let pr = xa_be_a64_data_quote(kind, lbl, payload, mc.get("cmod"));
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
        let tr = xa_be_wasm_tree_of(a1, fx);
        if (!tr.is_none()) {
            xa_be_wasm_emit_tree(tr, want, fx, mc, acc)
        } else {
            let kw = xa_be_wasm_kconst_of(a1, fx);
            if (!kw.is_none()) {
                cons(xa_be_wasm_conv(126, want, xa_obj_wasm_i64_const(kw, acc)), mc)
            } else {
                let srm = fx.get("slot-res");
                let sk = (if srm.is_none() { None } else { srm.get(a1) });
                if (!sk.is_none()) {
                    cons(
                        xa_be_wasm_conv(126, want, xa_obj_wasm_mem(41, 3, al_wrap((8 * sk)), xa_obj_wasm_local_get(fx.get("tsb"), acc))),
                        mc
                    )
                } else {
                    cons(
                        xa_be_wasm_conv(xa_be_wasm_lvt(a1, fx), want, xa_obj_wasm_local_get(xa_be_wasm_loc(a1, fx), acc)),
                        mc
                    )
                }
            }
        }
    } else if al_eq(tag, sym("imm-i")) {
        if al_truthy(&(boxed)) {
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
        if al_truthy(&(boxed)) {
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

/// Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name` (or its shadow slot when slot-resident).
pub fn xa_be_wasm_set(name: Val, from: Val, fx: Val, acc: Val) -> Val {
    let srm = fx.get("slot-res");
    let sk = (if srm.is_none() { None } else { srm.get(name) });
    if (!sk.is_none()) {
        let ta = fx.get("ta");
        let __th_1 = xa_be_wasm_conv(from, 126, acc);
        let __th_2 = xa_obj_wasm_local_set(ta, __th_1);
        let __th_3 = xa_obj_wasm_local_get(fx.get("tsb"), __th_2);
        let __th_4 = xa_obj_wasm_local_get(ta, __th_3);
        xa_obj_wasm_mem(55, 3, al_wrap((8 * sk)), __th_4)
    } else {
        xa_obj_wasm_local_set(
            xa_be_wasm_loc(name, fx),
            xa_be_wasm_conv(from, xa_be_wasm_lvt(name, fx), acc)
        )
    }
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

/// Name of the outlined bounds-check helper for access width nb, or nil.
pub fn xa_be_wasm_chk_stub(nb: Val) -> Val {
    if (nb == 1) {
        "__wasm_chk1"
    } else if (nb == 2) {
        "__wasm_chk2"
    } else if (nb == 4) {
        "__wasm_chk4"
    } else if (nb == 8) {
        "__wasm_chk8"
    } else if (nb == 16) {
        "__wasm_chk16"
    } else {
        None
    }
}

/// Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes. Calls the low-index
/// outlined `__wasm_chkN` helper when present, falling back to inline checking for custom widths or unit fixtures.
pub fn xa_be_wasm_chk_addr(nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let snm = xa_be_wasm_chk_stub(nb);
    let info = (if snm.is_none() { None } else { xa_be_wasm_fn_info(snm, mc) });
    if (!info.is_none()) {
        xa_obj_wasm_call(nth(0, info), acc)
    } else {
        let ta = fx.get("ta");
        let lim = xa_be_wasm_g_lim(nb);
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_local_tee(ta, __th_1);
        let __th_3 = xa_obj_wasm_i64_const(4096, __th_2);
        let __th_4 = xa_obj_wasm_op(125, __th_3);
        let __th_5 = xa_be_wasm_chk_limit(nb, lim, __th_4);
        let __th_6 = xa_be_wasm_oob_br(__th_5);
        let __th_7 = xa_obj_wasm_local_get(ta, __th_6);
        xa_obj_wasm_op(167, __th_7)
    }
}

/// Biased form of xa-be-wasm-chk-addr: the i64 on the stack is already addr - 4096, and the checked i32 it leaves
/// is that biased value, so the access adds 4096 back through its memarg offset (xa-be-wasm-moff).
pub fn xa_be_wasm_chk_addr_b(nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let ta = fx.get("ta");
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_tee(ta, __th_1);
    let __th_3 = xa_be_wasm_chk_limit(nb, xa_be_wasm_g_lim(nb), __th_2);
    let __th_4 = xa_be_wasm_oob_br(__th_3);
    let __th_5 = xa_obj_wasm_local_get(ta, __th_4);
    xa_obj_wasm_op(167, __th_5)
}

/// Does a load or store with offset operand off use the biased address form? Only a nonzero immediate offset folds
/// the -4096 bias into its own constant for free; the access then carries memarg offset 4096.
pub fn xa_be_wasm_bias_p(off: Val) -> Val {
    (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (!(xa_air_v_op_arg1(off) == 0)))
}

/// Memarg offset of a load or store addressed by xa-be-wasm-addr-b / xa-be-wasm-addrx-b with offset operand off.
pub fn xa_be_wasm_moff(off: Val) -> Val {
    if al_truthy(&(xa_be_wasm_bias_p(off))) {
        4096
    } else {
        0
    }
}

/// Compare addr - 4096 (on the stack) against the nb-byte access limit, from global lim when present.
pub fn xa_be_wasm_chk_limit(nb: Val, lim: Val, acc: Val) -> Val {
    if lim.is_none() {
        xa_be_wasm_chk_span(nb, xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), acc))
    } else {
        xa_obj_wasm_op(86, xa_obj_wasm_global_get(lim, acc))
    }
}

/// Branch to the function's shared memory-fault trap block (rt_wasm_oob_trap) when the i32 on the stack is nonzero:
/// a `(tbr)` placeholder that xa-obj-wasm-pp-body turns into `br_if` once the body's nesting depth is known.
pub fn xa_be_wasm_oob_br(acc: Val) -> Val {
    cons(vec![sym("tbr")], acc)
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
    xa_be_wasm_oob_br(__th_8)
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

/// Fold 1..4096 into a SIMD memarg: a passing biased check proves base did not wrap and fits wasm32.
pub fn xa_be_wasm_vmem_addr(base: Val, off: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let k = (if al_eq(xa_air_v_op_tag(off), sym("imm-i")) { xa_air_v_op_arg1(off) } else { 0 });
    let info = xa_be_wasm_fn_info("__wasm_chk16_off", mc);
    if ((!info.is_none()) && (1 <= k) && (k <= 4096)) {
        let r = xa_be_wasm_op(base, 126, None, fx, mc, acc);
        vec![xa_obj_wasm_call(nth(0, info), xa_obj_wasm_i64_const((4096 - k), head(r))), tail(r), k]
    } else {
        let r = xa_be_wasm_addr(base, off, 16, fx, mc, acc);
        vec![head(r), tail(r), 0]
    }
}

/// Load/store addressing: like xa-be-wasm-addr, but a nonzero immediate offset k is pushed as k - 4096 and checked
/// biased (xa-be-wasm-chk-addr-b), saving the separate bias subtraction; pair with memarg offset xa-be-wasm-moff.
pub fn xa_be_wasm_addr_b(base: Val, off: Val, nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if al_truthy(&(xa_be_wasm_bias_p(off))) {
        let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
        cons(
            xa_be_wasm_chk_addr_b(nb, fx, tail(r0), cons(124, xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), head(r0)))),
            tail(r0)
        )
    } else {
        xa_be_wasm_addr(base, off, nb, fx, mc, acc)
    }
}

/// Indexed form of xa-be-wasm-addr-b: base + idx*scale + off (a zero immediate offset adds nothing).
pub fn xa_be_wasm_addrx_b(base: Val, idx: Val, scale: Val, off: Val, nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0));
    let r2 = xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1));
    let a2 = cons(124, cons(126, head(r2)));
    if al_truthy(&(xa_be_wasm_bias_p(off))) {
        cons(
            xa_be_wasm_chk_addr_b(nb, fx, tail(r2), cons(124, xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), a2))),
            tail(r2)
        )
    } else if al_eq(xa_air_v_op_tag(off), sym("imm-i")) {
        cons(xa_be_wasm_chk_addr(nb, fx, tail(r2), a2), tail(r2))
    } else {
        let r3 = xa_be_wasm_op(off, 126, None, fx, tail(r2), a2);
        cons(xa_be_wasm_chk_addr(nb, fx, tail(r3), cons(124, head(r3))), tail(r3))
    }
}

/// Push the i32 address base + idx*scale + off, checked for an nb-byte access (skips `* 1` and `+ 0`).
pub fn xa_be_wasm_addrx(base: Val, idx: Val, scale: Val, off: Val, nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0));
    let sk = (if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) { xa_air_v_op_arg1(scale) } else { 0 });
    let r2 = (if (sk == 1) { r1 } else { (if (sk == 2) { cons(cons(134, xa_obj_wasm_i64_const(1, head(r1))), tail(r1)) } else { (if (sk == 4) { cons(cons(134, xa_obj_wasm_i64_const(2, head(r1))), tail(r1)) } else { (if (sk == 8) { cons(cons(134, xa_obj_wasm_i64_const(3, head(r1))), tail(r1)) } else { {
        let rs = xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1));
        cons(cons(126, head(rs)), tail(rs))
    } }) }) }) });
    let a2 = cons(124, head(r2));
    let r3 = if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
        cons(a2, tail(r2))
    } else {
        {
            let ro = xa_be_wasm_op(off, 126, None, fx, tail(r2), a2);
            cons(cons(124, head(ro)), tail(ro))
        }
    };
    cons(xa_be_wasm_chk_addr(nb, fx, tail(r3), head(r3)), tail(r3))
}

/// Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
pub fn xa_be_wasm_load_ty(ty: Val, acc: Val) -> Val {
    xa_be_wasm_load_ty_o(ty, 0, acc)
}

/// xa-be-wasm-load-ty with static memarg offset mo.
pub fn xa_be_wasm_load_ty_o(ty: Val, mo: Val, acc: Val) -> Val {
    if (ty == "f64") {
        xa_obj_wasm_mem(43, 3, mo, acc)
    } else if (ty == "f32") {
        xa_obj_wasm_mem(42, 2, mo, acc)
    } else if (ty == "i32") {
        xa_obj_wasm_mem(52, 2, mo, acc)
    } else if (ty == "i16") {
        xa_obj_wasm_mem(50, 1, mo, acc)
    } else if (ty == "i8") {
        xa_obj_wasm_mem(48, 0, mo, acc)
    } else if (ty == "b1") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_mem(45, 0, mo, __th_1);
        let __th_3 = xa_obj_wasm_i32_const(0, __th_2);
        xa_obj_wasm_op(71, __th_3)
    } else if (ty == "vec") {
        xa_obj_wasm_uleb(mo, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(0, cons(253, acc))))
    } else {
        xa_obj_wasm_mem(41, 3, mo, acc)
    }
}

/// Emit a typed store of (i32 address, value) on the stack.
pub fn xa_be_wasm_store_ty(ty: Val, acc: Val) -> Val {
    xa_be_wasm_store_ty_o(ty, 0, acc)
}

/// xa-be-wasm-store-ty with static memarg offset mo.
pub fn xa_be_wasm_store_ty_o(ty: Val, mo: Val, acc: Val) -> Val {
    if (ty == "f64") {
        xa_obj_wasm_mem(57, 3, mo, acc)
    } else if (ty == "f32") {
        xa_obj_wasm_mem(56, 2, mo, acc)
    } else if (ty == "i32") {
        xa_obj_wasm_mem(62, 2, mo, acc)
    } else if (ty == "i16") {
        xa_obj_wasm_mem(61, 1, mo, acc)
    } else if (ty == "i8") {
        xa_obj_wasm_mem(60, 0, mo, acc)
    } else if (ty == "b1") {
        xa_obj_wasm_mem(58, 0, mo, acc)
    } else if (ty == "vec") {
        xa_obj_wasm_uleb(mo, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(11, cons(253, acc))))
    } else {
        xa_obj_wasm_mem(55, 3, mo, acc)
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

/// Spill the given val names to their shadow slots (skipping slot-resident vals, already written on definition).
pub fn xa_be_wasm_spill(names: Val, fx: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let nm = head(names);
        let srm = fx.get("slot-res");
        if ((!srm.is_none()) && (!srm.get(nm).is_none())) {
            xa_be_wasm_spill(tail(names), fx, acc)
        } else {
            let k = fx.get("slots").get(nm);
            xa_be_wasm_spill(tail(names), fx, {
                let __th_1 = acc;
                let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
                let __th_3 = xa_obj_wasm_local_get(xa_be_wasm_loc(nm, fx), __th_2);
                xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_3)
            })
        }
    }
}

/// Reload the given val names from their shadow slots (skipping slot-resident vals, always read directly from their slot).
pub fn xa_be_wasm_reload(names: Val, fx: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let nm = head(names);
        let srm = fx.get("slot-res");
        if ((!srm.is_none()) && (!srm.get(nm).is_none())) {
            xa_be_wasm_reload(tail(names), fx, acc)
        } else {
            let k = fx.get("slots").get(nm);
            xa_be_wasm_reload(tail(names), fx, {
                let __th_1 = acc;
                let __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1);
                let __th_3 = xa_obj_wasm_mem(41, 3, al_wrap((8 * k)), __th_2);
                xa_obj_wasm_local_set(xa_be_wasm_loc(nm, fx), __th_3)
            })
        }
    }
}

/// True when at least one name in `names` is NOT slot-resident (needs local spill/reload around a safepoint).
pub fn xa_be_wasm_any_local_val_p(names: Val, fx: Val) -> Val {
    let srm = fx.get("slot-res");
    xa_be_wasm_any_local_val_loop(names, srm)
}

/// Tail-recursive check of xa-be-wasm-any-local-val-p.
pub fn xa_be_wasm_any_local_val_loop(names: Val, srm: Val) -> Val {
    if names.is_none() {
        None
    } else if (srm.is_none() || srm.get(head(names)).is_none()) {
        true
    } else {
        xa_be_wasm_any_local_val_loop(tail(names), srm)
    }
}

/// Val names live across the safepoint at (bi, ii).
pub fn xa_be_wasm_across(bi: Val, ii: Val, fx: Val) -> Val {
    fx.get("across").get(al_wrap((al_wrap((bi * 100000)) + ii)))
}

/// The names of xs to spill at safepoint (bi, ii): those whose slot does not already hold their current local value
/// on every path there (xa-be-wasm-ssync-skip), in order.
pub fn xa_be_wasm_unsynced(bi: Val, ii: Val, xs: Val, fx: Val) -> Val {
    let sk = fx.get("ssync").get(al_wrap((al_wrap((bi * 100000)) + ii)));
    if sk.is_none() {
        xs
    } else {
        xa_be_wasm_ssync_drop(xs, sk, None)
    }
}

/// Names of xs that set map sk does not hold, in order.
pub fn xa_be_wasm_ssync_drop(xs: Val, sk: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if sk.get(head(xs)).is_none() {
        xa_be_wasm_ssync_drop(tail(xs), sk, cons(head(xs), acc))
    } else {
        xa_be_wasm_ssync_drop(tail(xs), sk, acc)
    }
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

/// Require explicit, fixed-arity returns; tail forwarding still uses the legacy result ABI.
pub fn xa_be_wasm_native_rets_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= xa_air_v_nblks(blks)) {
        true
    } else {
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
        let op = xa_air_term_op(tm).to_string();
        if al_truthy(&((if (op == "ret") { (n == xa_list_len(xa_air_term_args(tm))) } else { (
                (op == "br") ||
                ((op == "jump") || ((op == "switch") || ((op == "trap") || (op == "unreachable"))))
            ) }))) {
            xa_be_wasm_native_rets_p(blks, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Plan stack pops in reverse order; also collect destinations that need nil padding.
pub fn xa_be_wasm_native_pops(vts: Val, ds: Val, acc: Val) -> Val {
    if vts.is_none() {
        cons(acc, ds)
    } else {
        xa_be_wasm_native_pops(tail(vts), (if ds.is_none() { None } else { tail(ds) }), cons(vec![head(vts), (if ds.is_none() { None } else { xa_air_v_dst_name(head(ds)) })], acc))
    }
}

/// Consume native results before any safepoint, rooting tagged results exactly as for single-result calls.
pub fn xa_be_wasm_native_recv(pops: Val, fx: Val, acc: Val) -> Val {
    if pops.is_none() {
        acc
    } else {
        let p = head(pops);
        xa_be_wasm_native_recv(tail(pops), fx, if (nth(1, p)).is_none() {
            xa_obj_wasm_drop(acc)
        } else {
            xa_be_wasm_set(nth(1, p), head(p), fx, acc)
        })
    }
}

/// Pad missing fixed results without reading or mutating the legacy multiple-value state.
pub fn xa_be_wasm_native_pad(ds: Val, k: Val, fx: Val, acc: Val) -> Val {
    if (ds.is_none() || (k > 7)) {
        acc
    } else {
        xa_be_wasm_native_pad(tail(ds), al_wrap((k + 1)), fx, xa_be_wasm_set(xa_air_v_dst_name(head(ds)), 126, fx, xa_obj_wasm_i64_const(7, acc)))
    }
}

/// Stash typed extra results into the legacy globals, leaving the primary result on the stack.
pub fn xa_be_wasm_native_to_mv(vts: Val, k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_be_wasm_native_to_mv(tail(vts), al_wrap((k - 1)), xa_obj_wasm_global_set(xa_be_wasm_g_mv(k), xa_be_wasm_conv(head(vts), 126, acc)))
    }
}

/// Bridge native results at legacy tail calls, closure thunks, and generated entry points.
pub fn xa_be_wasm_call_legacy(info: Val, acc: Val) -> Val {
    if (!(al_truthy(&(nth(4, info))))) {
        acc
    } else {
        let vts = xa_be_wasm_info_rvts(info);
        let n = xa_list_len(vts);
        let __th_1 = acc;
        let __th_2 = xa_be_wasm_native_to_mv(reverse(vts), al_wrap((n - 1)), __th_1);
        let __th_3 = xa_obj_wasm_i32_const(n, __th_2);
        xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_3)
    }
}

/// Actual Wasm result vector of a callable, including all fixed native results when enabled.
pub fn xa_be_wasm_info_rvts(info: Val) -> Val {
    if al_truthy(&(nth(4, info))) {
        xa_be_wasm_tys_to_vts(nth(2, info), None)
    } else {
        xa_be_wasm_res_vts(nth(2, info))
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
    if al_truthy(&(nth(3, info))) {
        None
    } else {
        xa_list_len(nth(2, info))
    }
}

/// Is runtime routine `nm` called with the variadic (argc, argv) ABI?
pub fn xa_be_wasm_variadic_p(nm: Val, mc: Val) -> Val {
    let info = xa_be_wasm_fn_info(nm, mc);
    if (!info.is_none()) {
        if al_truthy(&(xa_be_a64_rt_variadic_p(nm))) {
            (xa_list_len(nth(1, info)) == 2)
        } else {
            None
        }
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
    } else if al_truthy(&(xa_be_wasm_variadic_p(nm, mc))) {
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

/// Lower call / call.u / call.rt: inline hot writable/nursery probes when eligible, else spill, call, receive, reload.
pub fn xa_be_wasm_emit_call(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let inl = xa_be_wasm_emit_call_inline(ins, bi, fx, mc, acc);
    if (!inl.is_none()) {
        inl
    } else {
        let args = xa_air_inst_args(ins);
        let nm = xa_air_v_callee_name(args);
        let sp = xa_be_wasm_safepoint_p(ins, mc.get("nogc"));
        let xs = (if al_truthy(&(sp)) { xa_be_wasm_across(bi, ii, fx) } else { None });
        let a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
        let cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, a0);
        let info = nth(3, cr);
        let ds = xa_air_inst_dsts(ins);
        let a1 = if al_truthy(&(nth(4, info))) {
            {
                let p = xa_be_wasm_native_pops(xa_be_wasm_info_rvts(info), ds, None);
                xa_be_wasm_native_pad(tail(p), xa_be_wasm_info_nres(info), fx, xa_be_wasm_native_recv(head(p), fx, nth(0, cr)))
            }
        } else {
            xa_be_wasm_recv(ds, nth(2, cr), xa_be_wasm_info_nres(info), fx, nth(0, cr))
        };
        cons(xa_be_wasm_reload(xs, fx, a1), nth(1, cr))
    }
}

/// Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
pub fn xa_be_wasm_clo_callee(clo: Val, argc: Val, tail_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_op(clo, 126, None, fx, mc, acc);
    let ta = fx.get("ta");
    let a1 = xa_be_wasm_asm(
        head(r),
        ltee(ta),
        i64(7),
        op(131),
        i64(4),
        op(82),
        if_(64),
        call(nth(0, xa_be_wasm_fn_info("rt_err_notfn", mc))),
        unreach(),
        end(),
        lget(ta),
        xa_be_wasm_clo_argv(tail_p, fx),
        i32(argc),
        xa_be_wasm_load_clo_index(ta, fx, mc)
    );
    cons(a1, tail(r))
}

/// Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
pub fn xa_be_wasm_clo_argv(tail_p: Val, fx: Val, acc: Val) -> Val {
    if al_truthy(&(tail_p)) {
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
    let a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
    let r1 = xa_be_wasm_stage(cargs, 0, fx, mc, a0);
    let r2 = xa_be_wasm_clo_callee(head(args), xa_list_len(cargs), None, fx, tail(r1), head(r1));
    let a3 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), head(r2));
    let a4 = xa_be_wasm_recv(xa_air_inst_dsts(ins), 126, None, fx, xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a3));
    cons(xa_be_wasm_reload(xs, fx, a4), tail(r2))
}

/// Lower l.alloc: outlined bump fast path via `__wasm_alloc_hdr` (empty live-set) or `__wasm_try_alloc`, storing hdr.
pub fn xa_be_wasm_emit_alloc(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let op_n = nth(0, args);
    let op_h = nth(1, args);
    let xs = xa_be_wasm_across(bi, ii, fx);
    let ta = fx.get("ta");
    let tb = fx.get("tb");
    let imm_p = xa_be_wasm_alloc_imm_p(op_n);
    let try_info = xa_be_wasm_fn_info("__wasm_try_alloc", mc);
    let hdr_info = xa_be_wasm_fn_info("__wasm_alloc_hdr", mc);
    let slow_idx = nth(0, xa_be_wasm_fn_info("rt_alloc_slow", mc));
    if (al_truthy(&(imm_p)) &&
        al_eq(xa_air_v_op_tag(op_h), sym("imm-i")) &&
        (!(al_truthy(&(xa_be_wasm_any_local_val_p(xs, fx))))) &&
        (!hdr_info.is_none())) {
        let sz = xa_be_wasm_align(xa_air_v_op_arg1(op_n), 8);
        let r1 = xa_be_wasm_op(op_h, 126, None, fx, mc, xa_obj_wasm_i64_const(sz, acc));
        cons(
            xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, xa_obj_wasm_call(nth(0, hdr_info), head(r1))),
            tail(r1)
        )
    } else {
        let r0 = if al_truthy(&(imm_p)) {
            {
                let sz = xa_be_wasm_align(xa_air_v_op_arg1(op_n), 8);
                if (!try_info.is_none()) {
                    cons(
                        xa_be_wasm_asm(
                            acc,
                            i64(sz),
                            call(nth(0, try_info)),
                            ltee(tb),
                            op(80),
                            if_(64),
                            xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
                            i64(sz),
                            call(slow_idx),
                            lset(tb),
                            xa_be_wasm_reload(xs, fx),
                            end(),
                            lget(tb)
                        ),
                        mc
                    )
                } else {
                    cons(
                        xa_be_wasm_asm(
                            acc,
                            gget(xa_be_wasm_g_hp()),
                            i64(sz),
                            op(124),
                            ltee(ta),
                            gget(xa_be_wasm_g_hl()),
                            op(88),
                            gget(xa_be_wasm_g_gc_stress()),
                            op(69),
                            op(113),
                            if_(126),
                            gget(xa_be_wasm_g_hp()),
                            lget(ta),
                            gset(xa_be_wasm_g_hp()),
                            else_(),
                            xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
                            i64(sz),
                            call(slow_idx),
                            xa_be_wasm_reload(xs, fx),
                            end()
                        ),
                        mc
                    )
                }
            }
        } else {
            {
                let a1 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
                let r = xa_be_wasm_op(op_n, 126, None, fx, mc, a1);
                cons(
                    xa_be_wasm_reload(xs, fx, xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc", mc)), head(r))),
                    tail(r)
                )
            }
        };
        let a2 = xa_be_wasm_asm(head(r0), ltee(tb), op(167));
        let r3 = xa_be_wasm_op(op_h, 126, None, fx, tail(r0), a2);
        let a4 = xa_be_wasm_asm(head(r3), mem(55, 3, 0), lget(tb));
        cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, a4), tail(r3))
    }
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
        xa_be_wasm_val_p(xa_air_v_op_arg1(op_v), fx.get("lvtbl"))
    } else {
        None
    };
    let wbs = if (al_eq(xa_air_v_op_tag(op_h), sym("imm-i")) && (al_mod(xa_air_v_op_arg1(op_h), 256) == 104)) {
        16
    } else {
        8
    };
    let a1 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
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
        let __th_3 = xa_obj_wasm_i64_const((if al_truthy(&(vfill)) { 1 } else { 0 }), __th_2);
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
        let tfnm = (if tnm.is_none() { fname } else { tnm });
        let xs = xa_be_wasm_across(bi, ii, fx);
        let tb = fx.get("tb");
        let a1 = {
            let __th_1 = acc;
            let __th_2 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, __th_1);
            let __th_3 = cons(vec![sym("tslot"), tfnm], __th_2);
            let __th_4 = xa_obj_wasm_i64_const(arity, __th_3);
            let __th_5 = xa_obj_wasm_i64_const(nenv, __th_4);
            let __th_6 = xa_obj_wasm_i64_const(7, __th_5);
            let __th_7 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc_clo", mc)), __th_6);
            let __th_8 = xa_be_wasm_reload(xs, fx, __th_7);
            xa_obj_wasm_local_set(tb, __th_8)
        };
        let r = xa_be_wasm_clo_fill(envs, 0, fx, mc, a1);
        cons(xa_be_wasm_set(dname, 126, fx, xa_obj_wasm_local_get(tb, head(r))), tail(r))
    }
}

/// Store closure captures at tagged offset 36+8i through `rt_rem_slot` (which stores and records 2-gen/arena barriers).
pub fn xa_be_wasm_clo_fill(envs: Val, i: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if envs.is_none() {
        cons(acc, mc)
    } else {
        let tb = fx.get("tb");
        let off = al_wrap((36 + al_wrap((8 * i))));
        let a0 = {
            let __th_1 = acc;
            let __th_2 = xa_obj_wasm_local_get(tb, __th_1);
            let __th_3 = xa_obj_wasm_i64_const(off, __th_2);
            xa_obj_wasm_op(124, __th_3)
        };
        let r = xa_be_wasm_op(head(envs), 126, None, fx, mc, a0);
        let a2 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", mc)), head(r));
        xa_be_wasm_clo_fill(tail(envs), al_wrap((i + 1)), fx, tail(r), a2)
    }
}

/// Push both operands of a binary op converted to valtype vt.
pub fn xa_be_wasm_op2(args: Val, vt: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(nth(0, args), vt, None, fx, mc, acc);
    xa_be_wasm_op(nth(1, args), vt, None, fx, tail(r0), head(r0))
}

/// Lower a two-operand integer ALU op (delegates to `xa-be-wasm-push-alu` for `& 0xffffffff` and `+/- 0` peepholes).
pub fn xa_be_wasm_alu(ins: Val, op64: Val, op32: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let r = xa_be_wasm_push_alu(ins, op64, op32, fx, mc, acc);
    cons(xa_be_wasm_set(dn, nth(2, r), fx, nth(0, r)), nth(1, r))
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

/// Lower an integer compare producing b1 (uses `xa-be-wasm-push-cmp` for 1-byte `i64.eqz`/`i32.eqz`).
pub fn xa_be_wasm_cmp(ins: Val, op64: Val, op32: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_push_cmp(xa_air_inst_op(ins).to_string(), xa_air_inst_args(ins), None, fx, mc, acc);
    let dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    cons(xa_be_wasm_set(dn, 127, fx, head(r)), tail(r))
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

/// Detect signed overflow by shifting the wrapped product back, avoiding division for positive powers of two.
pub fn xa_be_wasm_mul_pow2_ovf(ins: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_op(head(xa_air_inst_args(ins)), 126, None, fx, mc, acc);
    let ds = xa_air_inst_dsts(ins);
    let x = fx.get("ta");
    let p = fx.get("tc");
    let a = xa_be_wasm_asm(head(r), ltee(x), i64(k), op(134), ltee(p), i64(k), op(135), lget(x), op(82));
    let a1 = if tail(ds).is_none() {
        xa_obj_wasm_drop(a)
    } else {
        xa_be_wasm_set(xa_air_v_dst_name(nth(1, ds)), 127, fx, a)
    };
    cons(xa_be_wasm_set(xa_air_v_dst_name(head(ds)), 126, fx, xa_obj_wasm_local_get(p, a1)), tail(r))
}

/// Avoid the generic multiply/divide overflow check for hot fixnum boxing and other constant shifts.
pub fn xa_be_wasm_mul_ovf(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let b = nth(1, xa_air_inst_args(ins));
    let k = if al_eq(xa_air_v_op_tag(b), sym("imm-i")) {
        xa_air_opt_u64_pow2_exp(xa_air_v_op_arg1(b))
    } else {
        -1
    };
    if ((k > 0) && (k < 63)) {
        xa_be_wasm_mul_pow2_ovf(ins, k, fx, mc, acc)
    } else {
        xa_be_wasm_ovf(ins, "mul", fx, mc, acc)
    }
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
    let a2 = xa_be_wasm_str_case(
        kind,
        "add"(
            xa_be_wasm_asm(
                a1,
                lget(ta),
                lget(tb),
                op(124),
                ltee(tc),
                lget(ta),
                op(133),
                lget(tc),
                lget(tb),
                op(133),
                op(131),
                i64(0),
                op(83)
            )
        ),
        "sub"(
            xa_be_wasm_asm(
                a1,
                lget(ta),
                lget(tb),
                op(125),
                lset(tc),
                lget(ta),
                lget(tb),
                op(133),
                lget(ta),
                lget(tc),
                op(133),
                op(131),
                i64(0),
                op(83)
            )
        ),
        "addc"(xa_be_wasm_asm(a1, lget(ta), lget(tb), op(124), ltee(tc), lget(ta), op(84))),
        "subc"(xa_be_wasm_asm(a1, lget(ta), lget(tb), op(125), lset(tc), lget(ta), lget(tb), op(84))),
        else_(
            xa_be_wasm_asm(
                a1,
                lget(ta),
                lget(tb),
                op(126),
                lset(tc),
                lget(ta),
                op(80),
                if_(127),
                i32(0),
                else_(),
                lget(ta),
                i64(-1),
                op(81),
                if_(127),
                lget(tb),
                i64(-9223372036854775808),
                op(81),
                else_(),
                lget(tc),
                lget(ta),
                op(127),
                lget(tb),
                op(82),
                end(),
                end()
            )
        )
    );
    let a3 = (if fn0.is_none() { xa_obj_wasm_drop(a2) } else { xa_be_wasm_set(fn0, 127, fx, a2) });
    let a4 = xa_be_wasm_set(rn, 126, fx, xa_obj_wasm_local_get(tc, a3));
    cons(a4, tail(r1))
}

/// Lower l.sdiv/l.udiv/l.srem/l.urem via compact constant-divisor fast path or outlined stubs.
pub fn xa_be_wasm_divrem(ins: Val, kind: Val, fx: Val, mc: Val, acc: Val) -> Val {
    xa_be_wasm_divrem_diet(ins, kind, fx, mc, acc)
}

/// Inline fallback for l.sdiv/l.udiv/l.srem/l.urem when outlined stubs are absent (unit fixtures).
pub fn xa_be_wasm_divrem_fallback(ins: Val, kind: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let zm = xa_be_wasm_zmask(dt);
    let unsigned = ((kind == "udiv") || (kind == "urem"));
    let ta = fx.get("ta");
    let tb = fx.get("tb");
    let r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc);
    let a0 = xa_obj_wasm_local_set(ta, xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r0)));
    let r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a0);
    let a1 = xa_obj_wasm_local_set(tb, xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r1)));
    let a2 = xa_be_wasm_asm(
        a1,
        lget(tb),
        op(80),
        if_(64),
        call(nth(0, xa_be_wasm_fn_info("rt_div_zero", mc))),
        unreach(),
        end()
    );
    let a3 = xa_be_wasm_str_case(
        kind,
        "udiv"(xa_be_wasm_asm(a2, lget(ta), lget(tb), op(128))),
        "urem"(xa_be_wasm_asm(a2, lget(ta), lget(tb), op(130))),
        else_(
            xa_be_wasm_asm(
                a2,
                lget(tb),
                i64(-1),
                op(81),
                if_(126),
                i64(0),
                lget(ta),
                op(125),
                xa_be_wasm_sdiv_m1_fix(kind),
                else_(),
                lget(ta),
                lget(tb),
                op((if (kind == "sdiv") { 127 } else { 129 })),
                end()
            )
        )
    );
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
    let vt = (if al_truthy(&(f32p)) { 125 } else { 124 });
    let r = xa_be_wasm_op2(xa_air_inst_args(ins), vt, fx, mc, acc);
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, cons((if al_truthy(&(f32p)) { o32 } else { o64 }), head(r))),
        tail(r)
    )
}

/// Lower l.fmin / l.fmax (exact `(a < b) ? a : b` / `(a > b) ? a : b`) as `select a b (f64.lt|f64.gt a b)`: the
/// ordered compare is false on NaN, so NaN and equal (signed-zero) operands pick `b` as on x86-64 and AArch64 (never
/// the NaN-propagating, zero-ordering `f64.min` / `f64.max`).
pub fn xa_be_wasm_fminmax(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let tf = fx.get("tf");
    let tf2 = fx.get("tf2");
    let r0 = xa_be_wasm_op(nth(0, args), 124, None, fx, mc, acc);
    let a0 = xa_obj_wasm_local_set(tf, head(r0));
    let r1 = xa_be_wasm_op(nth(1, args), 124, None, fx, tail(r0), a0);
    let a1 = xa_obj_wasm_local_set(tf2, head(r1));
    let ab = xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, a1));
    let cmp = cons(
        (if (xa_air_inst_op(ins).to_string() == "l.fmin") { 99 } else { 100 }),
        xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, ab))
    );
    cons(xa_be_wasm_set(xa_air_v_dst_name(d), 124, fx, xa_obj_wasm_select(cmp)), tail(r1))
}

/// Lower l.fcmp (pred a b) producing b1 (delegates to stack-direct `xa-be-wasm-fcmp-diet`).
pub fn xa_be_wasm_fcmp(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    xa_be_wasm_fcmp_diet(ins, fx, mc, acc)
}

/// AIR type name of an operand (vars from the value table, immediates by tag).
pub fn xa_be_wasm_opty(op: Val, fx: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_wasm_vty(xa_air_v_op_arg1(op), fx.get("valtbl"))
    } else {
        xa_be_wasm_tyname(xa_air_v_op_type(op, None))
    }
}

/// Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
pub fn xa_be_wasm_move(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d = head(xa_air_inst_dsts(ins));
    let dn = xa_air_v_dst_name(d);
    let vt = xa_be_wasm_lvt(dn, fx);
    let r = xa_be_wasm_op(head(xa_air_inst_args(ins)), vt, None, fx, mc, acc);
    cons(xa_be_wasm_set(dn, vt, fx, head(r)), tail(r))
}

/// Name of the specialized 1-arg 64-bit load helper for constant offset `k`, or nil.
pub fn xa_be_wasm_ld64_off_stub(k: Val) -> Val {
    if (k == 0) {
        "__wasm_ld64"
    } else if (k == -5) {
        "__wasm_ld64_m5"
    } else if (k == 3) {
        "__wasm_ld64_3"
    } else if (k == 6) {
        "__wasm_ld64_6"
    } else if (k == 7) {
        "__wasm_ld64_7"
    } else if (k == 8) {
        "__wasm_ld64_8"
    } else if (k == 11) {
        "__wasm_ld64_11"
    } else if (k == 14) {
        "__wasm_ld64_14"
    } else if (k == 15) {
        "__wasm_ld64_15"
    } else if (k == 16) {
        "__wasm_ld64_16"
    } else if (k == 19) {
        "__wasm_ld64_19"
    } else if (k == 24) {
        "__wasm_ld64_24"
    } else if (k == 27) {
        "__wasm_ld64_27"
    } else {
        None
    }
}

/// Name of the specialized 2-arg 64-bit store helper for constant offset `k`, or nil.
pub fn xa_be_wasm_st64_off_stub(k: Val) -> Val {
    if (k == 0) {
        "__wasm_st64"
    } else if (k == 8) {
        "__wasm_st64_8"
    } else if (k == 16) {
        "__wasm_st64_16"
    } else if (k == 24) {
        "__wasm_st64_24"
    } else if (k == 32) {
        "__wasm_st64_32"
    } else {
        None
    }
}

/// Lower l.load family: (type T) base off. Outlines 64-bit and i8 loads to low-index helpers.
pub fn xa_be_wasm_emit_load(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
    let off = (if pairp(tail(rest)) { nth(1, rest) } else { vec![sym("imm-i"), 0] });
    let ld_info = xa_be_wasm_fn_info("__wasm_ld64_o", mc);
    let ld8_info = xa_be_wasm_fn_info("__wasm_ld8_o", mc);
    let chk_p = (!(xa_be_wasm_fn_info("__wasm_chk8", mc)).is_none());
    if ((!ld_info.is_none()) && (xa_be_wasm_mem_vt(mty) == 126) && (xa_be_wasm_mem_width(mty) == 8)) {
        let spec = if al_eq(xa_air_v_op_tag(off), sym("imm-i")) {
            xa_be_wasm_ld64_off_stub(xa_air_v_op_arg1(off))
        } else {
            None
        };
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        if (!spec.is_none()) {
            cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx(spec, tail(r0)), head(r0))),
                tail(r0)
            )
        } else {
            let r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, ld_info), head(r1))),
                tail(r1)
            )
        }
    } else if ((!ld8_info.is_none()) && (mty == "i8")) {
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
            cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld8", tail(r0)), head(r0))),
                tail(r0)
            )
        } else {
            let r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, ld8_info), head(r1))),
                tail(r1)
            )
        }
    } else if ((!(xa_be_wasm_fn_info("__wasm_ld32_o", mc)).is_none()) && (mty == "i32")) {
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
            cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32", tail(r0)), head(r0))),
                tail(r0)
            )
        } else {
            let r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32_o", tail(r1)), head(r1))),
                tail(r1)
            )
        }
    } else if al_truthy(&(chk_p)) {
        let r = xa_be_wasm_addr(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
            tail(r)
        )
    } else {
        let r = xa_be_wasm_addr_b(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))),
            tail(r)
        )
    }
}

/// Lower l.store family: (type T) base off val. Outlines 64-bit and i8 stores to low-index helpers.
pub fn xa_be_wasm_emit_store(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let off = nth(1, rest);
    let vop = nth(2, rest);
    let mty = (if ty.is_none() { xa_be_wasm_opty(vop, fx) } else { ty });
    let st_info = xa_be_wasm_fn_info("__wasm_st64_o", mc);
    let st8_info = xa_be_wasm_fn_info("__wasm_st8_o", mc);
    let chk_p = (!(xa_be_wasm_fn_info("__wasm_chk8", mc)).is_none());
    if ((!st_info.is_none()) && (xa_be_wasm_mem_vt(mty) == 126) && (xa_be_wasm_mem_width(mty) == 8)) {
        let spec = if al_eq(xa_air_v_op_tag(off), sym("imm-i")) {
            xa_be_wasm_st64_off_stub(xa_air_v_op_arg1(off))
        } else {
            None
        };
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        if (!spec.is_none()) {
            let r1 = xa_be_wasm_op(vop, 126, None, fx, tail(r0), head(r0));
            cons(xa_obj_wasm_call(xa_be_wasm_fidx(spec, tail(r1)), head(r1)), tail(r1))
        } else {
            let r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            let r2 = xa_be_wasm_op(vop, 126, None, fx, tail(r1), head(r1));
            cons(xa_obj_wasm_call(nth(0, st_info), head(r2)), tail(r2))
        }
    } else if ((!st8_info.is_none()) && (mty == "i8")) {
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
            let r1 = xa_be_wasm_op(vop, 126, None, fx, tail(r0), head(r0));
            cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st8", tail(r1)), head(r1)), tail(r1))
        } else {
            let r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            let r2 = xa_be_wasm_op(vop, 126, None, fx, tail(r1), head(r1));
            cons(xa_obj_wasm_call(nth(0, st8_info), head(r2)), tail(r2))
        }
    } else if ((!(xa_be_wasm_fn_info("__wasm_st32_o", mc)).is_none()) && (mty == "i32")) {
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
            let r1 = xa_be_wasm_op(vop, 126, None, fx, tail(r0), head(r0));
            cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32", tail(r1)), head(r1)), tail(r1))
        } else {
            let r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            let r2 = xa_be_wasm_op(vop, 126, None, fx, tail(r1), head(r1));
            cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32_o", tail(r2)), head(r2)), tail(r2))
        }
    } else if al_truthy(&(chk_p)) {
        let r0 = xa_be_wasm_addr(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
    } else {
        let r0 = xa_be_wasm_addr_b(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    }
}

/// Lower l.loadx: (type T) base idx scale off (delegates to outlined `x8`/`x4` stubs when available).
pub fn xa_be_wasm_emit_loadx(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc)
}

/// Lower l.storex: (type T) base idx scale off val (delegates to outlined `x8`/`x4` stubs when available).
pub fn xa_be_wasm_emit_storex(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    xa_be_wasm_emit_storex_diet(ins, fx, mc, acc)
}

/// Lower l.store.wb obj off v: single `rt_rem_slot` call (performs the store and records 2-gen/arena barriers).
pub fn xa_be_wasm_emit_store_wb(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let obj = nth(0, args);
    let off = nth(1, args);
    let v = nth(2, args);
    let r0 = xa_be_wasm_op(obj, 126, None, fx, mc, acc);
    let r1 = if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
        r0
    } else {
        {
            let ro = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
            cons(cons(124, head(ro)), tail(ro))
        }
    };
    let r2 = xa_be_wasm_op(v, 126, None, fx, tail(r1), head(r1));
    cons(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", tail(r2))), head(r2)), tail(r2))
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

/// Lower l.tc.load: [(type T)] slot [idx] (folds fixed `base` = 4096 and Wasm32 `sandbox` = 0).
pub fn xa_be_wasm_emit_tc_load(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rem = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let sn = xa_air_v_tc_slot_name(head(rem));
    let has_idx = pairp(tail(rem));
    let mty = (if al_truthy(&(xa_air_v_float_type_p(xa_air_v_dst_type(d)))) { "f64" } else { "i64" });
    if ((!al_truthy(&(has_idx))) && (sn == "base")) {
        cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_i64_const(xa_be_wasm_tc_base(), acc)),
            mc
        )
    } else if ((!al_truthy(&(has_idx))) && (sn == "sandbox")) {
        cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_i64_const(0, acc)), mc)
    } else {
        let r = xa_be_wasm_tc_addr(sn, (if al_truthy(&(has_idx)) { nth(1, rem) } else { None }), fx, mc, acc);
        cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
            tail(r)
        )
    }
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

/// Lower l.memcpy dst src n / l.memset dst byte n: calls outlined `__wasm_memcpy`/`__wasm_memset` when present.
pub fn xa_be_wasm_emit_mem_bulk(ins: Val, copy_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let sinfo = xa_be_wasm_fn_info((if al_truthy(&(copy_p)) { "__wasm_memcpy" } else { "__wasm_memset" }), mc);
    if (!sinfo.is_none()) {
        let r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc);
        let r1 = xa_be_wasm_op(nth(1, args), (if al_truthy(&(copy_p)) { 126 } else { 127 }), None, fx, tail(r0), head(r0));
        let r2 = xa_be_wasm_op(nth(2, args), 126, None, fx, tail(r1), head(r1));
        cons(xa_obj_wasm_call(nth(0, sinfo), head(r2)), tail(r2))
    } else {
        let tc = fx.get("tc");
        let r0 = xa_be_wasm_op(nth(2, args), 126, None, fx, mc, acc);
        let a0 = xa_be_wasm_asm(
            head(r0),
            ltee(tc),
            i64(0),
            op(85),
            if_(64),
            lget(tc),
            gget(xa_be_wasm_g_memlim()),
            op(86),
            xa_be_wasm_oob_br()
        );
        let r1 = xa_be_wasm_op(nth(0, args), 126, None, fx, tail(r0), a0);
        let a1 = xa_be_wasm_chk_range(tc, fx, tail(r1), xa_be_wasm_chk_addr(1, fx, tail(r1), xa_obj_wasm_local_tee(fx.get("ta"), head(r1))));
        let r2 = if al_truthy(&(copy_p)) {
            {
                let r = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r1), a1);
                cons(
                    xa_be_wasm_chk_range(tc, fx, tail(r), xa_be_wasm_chk_addr(1, fx, tail(r), xa_obj_wasm_local_tee(fx.get("ta"), head(r)))),
                    tail(r)
                )
            }
        } else {
            xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r1), a1)
        };
        let a3 = xa_be_wasm_asm(head(r2), lget(tc), op(167));
        let a4 = (if al_truthy(&(copy_p)) { xa_obj_wasm_memory_copy(a3) } else { xa_obj_wasm_memory_fill(a3) });
        cons(xa_obj_wasm_end(a4), tail(r2))
    }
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
    xa_be_wasm_str_case(
        nm,
        ("futex"(
            "sched_yield",
            "nanosleep",
            "madvise",
            "mprotect",
            "rt_sigaction",
            "rt_sigprocmask",
            "sigaltstack",
            "close",
            "fsync",
            "membarrier",
            "set_robust_list",
            "munlock",
            "mlock",
            "getuid",
            "geteuid",
            "getgid",
            "getegid"
        ))(0),
        ("getpid"("gettid", "getppid"))(1),
        else_(None)
    )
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
        (nm == "fallocate") ||
        (nm == "lseek")) {
        concat("unsupported on ", (if al_truthy(&(wasi)) { "wasm32-wasi" } else { "wasm32" }), ": filesystem access (", (if (nm == "openat") { "open" } else { (if (nm == "statx") { "stat" } else { nm }) }), ")")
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
    if (al_truthy(&(xa_be_wasm_sys_routine_p(nm))) && (!(xa_be_wasm_fn_info(rnm, mc)).is_none())) {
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
    let a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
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
    xa_be_wasm_str_case(
        op,
        "l.zext"(
            if (sty == "b1") {
                {
                    let r = xa_be_wasm_op(src, 127, None, fx, mc, acc);
                    cons(xa_be_wasm_set(dn, 126, fx, cons(173, head(r))), tail(r))
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    let zm = xa_be_wasm_zmask(sty);
                    cons(
                        xa_be_wasm_set(dn, 126, fx, (if zm.is_none() { head(r) } else { (if (zm == 4294967295) { cons(173, cons(167, head(r))) } else { cons(131, xa_obj_wasm_i64_const(zm, head(r))) }) })),
                        tail(r)
                    )
                }
            }
        ),
        "l.sext"(
            if (sty == "b1") {
                {
                    let r = xa_be_wasm_op(src, 127, None, fx, mc, xa_obj_wasm_i64_const(0, acc));
                    cons(xa_be_wasm_set(dn, 126, fx, cons(125, cons(173, head(r)))), tail(r))
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, head(r)))), tail(r))
                }
            }
        ),
        "l.trunc"(
            if (dt == "b1") {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    cons(xa_be_wasm_set(dn, 127, fx, cons(113, xa_obj_wasm_i32_const(1, cons(167, head(r))))), tail(r))
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, head(r))), tail(r))
                }
            }
        ),
        "l.bitcast"(
            {
                let svt = xa_be_wasm_vt(sty);
                let dvt = xa_be_wasm_vt(dt);
                if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) && (dvt == 124)) {
                    cons(xa_be_wasm_set(dn, 124, fx, xa_obj_wasm_f64_const_bits(xa_air_v_op_arg1(src), acc)), mc)
                } else if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) && (dvt == 125)) {
                    cons(xa_be_wasm_set(dn, 125, fx, xa_obj_wasm_f32_const_bits(xa_air_v_op_arg1(src), acc)), mc)
                } else {
                    let r = xa_be_wasm_op(src, svt, None, fx, mc, acc);
                    let a1 = (if ((svt == 125) && (dvt == 126)) { cons(172, cons(188, head(r))) } else { (if ((svt == 126) && (dvt == 125)) { cons(190, cons(167, head(r))) } else { xa_be_wasm_conv(svt, dvt, head(r)) }) });
                    let a2 = (if ((dvt == 126) && (dt == "i32") && (!(svt == 125))) { cons(196, a1) } else { a1 });
                    cons(xa_be_wasm_set(dn, dvt, fx, a2), tail(r))
                }
            }
        ),
        "l.not"(
            if (dt == "b1") {
                {
                    let r = xa_be_wasm_op(src, 127, None, fx, mc, acc);
                    cons(xa_be_wasm_set(dn, 127, fx, cons(69, head(r))), tail(r))
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    cons(
                        xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(133, xa_obj_wasm_i64_const(-1, head(r))))),
                        tail(r)
                    )
                }
            }
        ),
        "l.neg"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, xa_obj_wasm_i64_const(0, acc));
                cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(125, head(r)))), tail(r))
            }
        ),
        "l.clz"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                cons(xa_be_wasm_set(dn, 126, fx, cons(121, head(r))), tail(r))
            }
        ),
        "l.ctz"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                cons(xa_be_wasm_set(dn, 126, fx, cons(122, head(r))), tail(r))
            }
        ),
        "l.popcnt"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                let zm = xa_be_wasm_zmask(dt);
                let a1 = (if zm.is_none() { head(r) } else { cons(131, xa_obj_wasm_i64_const(zm, head(r))) });
                cons(xa_be_wasm_set(dn, 126, fx, cons(123, a1)), tail(r))
            }
        ),
        "l.bswap"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                let a1 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_bswap64", mc)), head(r));
                let a2 = xa_be_wasm_str_case(
                    dt,
                    "i8"(cons(194, head(r))),
                    "i16"(cons(195, cons(135, xa_obj_wasm_i64_const(48, a1)))),
                    "i32"(cons(196, cons(135, xa_obj_wasm_i64_const(32, a1)))),
                    else_(a1)
                );
                cons(xa_be_wasm_set(dn, 126, fx, a2), tail(r))
            }
        ),
        "l.fsqrt"(
            {
                let f32p = (dt == "f32");
                let r = xa_be_wasm_op(src, (if al_truthy(&(f32p)) { 125 } else { 124 }), None, fx, mc, acc);
                cons(
                    xa_be_wasm_set(dn, (if al_truthy(&(f32p)) { 125 } else { 124 }), fx, cons((if al_truthy(&(f32p)) { 145 } else { 159 }), head(r))),
                    tail(r)
                )
            }
        ),
        "l.cvt.i64.f64"(
            {
                let sinfo = xa_be_wasm_fn_info("__wasm_f64_to_i64", mc);
                let r = xa_be_wasm_op(src, 124, None, fx, mc, acc);
                if (!sinfo.is_none()) {
                    cons(xa_be_wasm_set(dn, 126, fx, xa_obj_wasm_call(nth(0, sinfo), head(r))), tail(r))
                } else {
                    let tf = fx.get("tf");
                    let a1 = xa_be_wasm_asm(
                        head(r),
                        ltee(tf),
                        lget(tf),
                        op(97),
                        lget(tf),
                        f64b(-4332462841530417152),
                        op(102),
                        op(113),
                        lget(tf),
                        f64b(4890909195324358656),
                        op(99),
                        op(113),
                        if_(126),
                        lget(tf),
                        op(176),
                        else_(),
                        i64(-9223372036854775808),
                        end()
                    );
                    cons(xa_be_wasm_set(dn, 126, fx, a1), tail(r))
                }
            }
        ),
        "l.cvt.f64.i64"(
            {
                let f32p = (dt == "f32");
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                cons(
                    xa_be_wasm_set(dn, (if al_truthy(&(f32p)) { 125 } else { 124 }), fx, cons((if al_truthy(&(f32p)) { 180 } else { 185 }), head(r))),
                    tail(r)
                )
            }
        ),
        "l.cvt.f32.f64"(
            {
                let r = xa_be_wasm_op(src, 124, None, fx, mc, acc);
                cons(xa_be_wasm_set(dn, 125, fx, cons(182, head(r))), tail(r))
            }
        ),
        "l.cvt.f64.f32"(
            {
                let r = xa_be_wasm_op(src, 125, None, fx, mc, acc);
                cons(xa_be_wasm_set(dn, 124, fx, cons(187, head(r))), tail(r))
            }
        ),
        else_(panic!("{}", concat("unsupported on wasm32: ", op)))
    )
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

/// Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
pub fn xa_be_wasm_emit_sym_addr(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let lbl = xa_air_v_op_arg1(head(xa_air_inst_args(ins))).to_string();
    let dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let fnm = xa_be_wasm_code_lbl_name(lbl, mc);
    if fnm.is_none() {
        cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_addr64(lbl, 0, acc)), mc)
    } else {
        cons(xa_be_wasm_set(dn, 126, fx, cons(vec![sym("tslot"), fnm], acc)), mc)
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
    xa_be_wasm_str_case(
        op,
        "h.const"(
            if (!(xa_be_wasm_kconst_of(d0, fx)).is_none()) {
                cons(acc, mc)
            } else {
                {
                    let r = xa_be_wasm_op(head(args), xa_be_wasm_lvt(d0, fx), true, fx, mc, acc);
                    cons(xa_be_wasm_set(d0, xa_be_wasm_lvt(d0, fx), fx, head(r)), tail(r))
                }
            }
        ),
        "l.add"("l.ptr.add")(xa_be_wasm_alu(ins, 124, 106, fx, mc, acc)),
        "l.sub"(xa_be_wasm_alu(ins, 125, 107, fx, mc, acc)),
        "l.mul"(xa_be_wasm_alu(ins, 126, 108, fx, mc, acc)),
        "l.and"(xa_be_wasm_alu(ins, 131, 113, fx, mc, acc)),
        "l.or"(xa_be_wasm_alu(ins, 132, 114, fx, mc, acc)),
        "l.xor"(xa_be_wasm_alu(ins, 133, 115, fx, mc, acc)),
        "l.eq"(xa_be_wasm_cmp(ins, 81, 70, fx, mc, acc)),
        "l.ne"(xa_be_wasm_cmp(ins, 82, 71, fx, mc, acc)),
        "l.lt"(xa_be_wasm_cmp(ins, 83, 72, fx, mc, acc)),
        "l.le"(xa_be_wasm_cmp(ins, 87, 76, fx, mc, acc)),
        "l.gt"(xa_be_wasm_cmp(ins, 85, 74, fx, mc, acc)),
        "l.ge"(xa_be_wasm_cmp(ins, 89, 78, fx, mc, acc)),
        "l.ult"(xa_be_wasm_cmp(ins, 84, 73, fx, mc, acc)),
        "l.ule"(xa_be_wasm_cmp(ins, 88, 77, fx, mc, acc)),
        "l.ugt"(xa_be_wasm_cmp(ins, 86, 75, fx, mc, acc)),
        "l.uge"(xa_be_wasm_cmp(ins, 90, 79, fx, mc, acc)),
        "l.shl"(xa_be_wasm_shift(ins, "shl", fx, mc, acc)),
        "l.shr"(xa_be_wasm_shift(ins, "shr", fx, mc, acc)),
        "l.sar"(xa_be_wasm_shift(ins, "sar", fx, mc, acc)),
        "l.add.ovf"(xa_be_wasm_ovf(ins, "add", fx, mc, acc)),
        "l.sub.ovf"(xa_be_wasm_ovf(ins, "sub", fx, mc, acc)),
        "l.mul.ovf"(xa_be_wasm_mul_ovf(ins, fx, mc, acc)),
        "l.add.c"(xa_be_wasm_ovf(ins, "addc", fx, mc, acc)),
        "l.sub.c"(xa_be_wasm_ovf(ins, "subc", fx, mc, acc)),
        "l.sdiv"(xa_be_wasm_divrem(ins, "sdiv", fx, mc, acc)),
        "l.udiv"(xa_be_wasm_divrem(ins, "udiv", fx, mc, acc)),
        "l.srem"(xa_be_wasm_divrem(ins, "srem", fx, mc, acc)),
        "l.urem"(xa_be_wasm_divrem(ins, "urem", fx, mc, acc)),
        "l.mulh"("l.umulh")(
            {
                let r = xa_be_wasm_op2(args, 126, fx, mc, acc);
                cons(
                    xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_call(
                        nth(0, xa_be_wasm_fn_info((if (op == "l.mulh") { "rt_wasm_mulh" } else { "rt_wasm_umulh" }), mc)),
                        head(r)
                    )),
                    tail(r)
                )
            }
        ),
        "l.select"(xa_be_wasm_emit_select(ins, fx, mc, acc)),
        ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(xa_be_wasm_move(ins, fx, mc, acc)),
        "l.fix.word"(
            if (!(xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0")).is_none()) {
                xa_be_wasm_move(ins, fx, mc, acc)
            } else {
                {
                    let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                    cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
                }
            }
        ),
        "l.tag"(
            {
                let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                cons(
                    xa_be_wasm_set(d0, 126, fx, cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(nth(1, args)), head(r)))),
                    tail(r)
                )
            }
        ),
        "l.addr"(
            {
                let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
            }
        ),
        ("l.load"("l.load.imm", "l.load.acq", "l.load.sc"))(xa_be_wasm_emit_load_opt(ins, bi, ii, fx, mc, acc)),
        ("l.store"("l.store.rel", "l.store.sc"))(xa_be_wasm_emit_store_opt(ins, bi, ii, fx, mc, acc)),
        "l.loadx"(xa_be_wasm_emit_loadx_opt(ins, bi, ii, fx, mc, acc)),
        "l.storex"(xa_be_wasm_emit_storex_opt(ins, bi, ii, fx, mc, acc)),
        "l.store.wb"(xa_be_wasm_emit_store_wb(ins, fx, mc, acc)),
        "l.alloc"(xa_be_wasm_emit_alloc(ins, bi, ii, fx, mc, acc)),
        "l.alloc.fill"(xa_be_wasm_emit_alloc_fill(ins, bi, ii, fx, mc, acc)),
        "l.alloca"(
            {
                let off = fx.get("alloca").get(d0);
                cons(
                    xa_be_wasm_set(d0, 126, fx, if (off == 0) {
                        xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173))
                    } else {
                        xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173), i64(off), op(124))
                    }),
                    mc
                )
            }
        ),
        "l.hp.get"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hp(), acc)), mc)),
        "l.hl.get"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hl(), acc)), mc)),
        "l.fp.get"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_fp(), acc)), mc)),
        "l.clo.self"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_clo(), acc)), mc)),
        "l.hp.set"(
            {
                let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                cons(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), head(r)), tail(r))
            }
        ),
        "l.hl.set"(
            {
                let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                cons(xa_obj_wasm_global_set(xa_be_wasm_g_hl(), head(r)), tail(r))
            }
        ),
        "l.sym.addr"(xa_be_wasm_emit_sym_addr(ins, fx, mc, acc)),
        "l.tc.load"(xa_be_wasm_emit_tc_load(ins, fx, mc, acc)),
        "l.tc.store"(xa_be_wasm_emit_tc_store(ins, fx, mc, acc)),
        "l.memcpy"(xa_be_wasm_emit_mem_bulk(ins, true, fx, mc, acc)),
        "l.memset"(xa_be_wasm_emit_mem_bulk(ins, None, fx, mc, acc)),
        "l.cas"(xa_be_wasm_emit_atomic(ins, "cas", fx, mc, acc)),
        "l.xadd"(xa_be_wasm_emit_atomic(ins, "xadd", fx, mc, acc)),
        "l.xchg"(xa_be_wasm_emit_atomic(ins, "xchg", fx, mc, acc)),
        "l.fadd"(xa_be_wasm_fbin(ins, 160, 146, fx, mc, acc)),
        "l.fsub"(xa_be_wasm_fbin(ins, 161, 147, fx, mc, acc)),
        "l.fmul"(xa_be_wasm_fbin(ins, 162, 148, fx, mc, acc)),
        "l.fdiv"(xa_be_wasm_fbin(ins, 163, 149, fx, mc, acc)),
        "l.fma"(xa_be_wasm_emit_fma(ins, None, fx, mc, acc)),
        "l.fmsub"(xa_be_wasm_emit_fma(ins, true, fx, mc, acc)),
        "l.f16.widen"(xa_be_wasm_emit_f16(ins, true, fx, mc, acc)),
        "l.f16.narrow"(xa_be_wasm_emit_f16(ins, None, fx, mc, acc)),
        "l.fcmp"(xa_be_wasm_fcmp(ins, fx, mc, acc)),
        "l.fmin"("l.fmax")(xa_be_wasm_fminmax(ins, fx, mc, acc)),
        ("l.zext"(
            "l.sext",
            "l.trunc",
            "l.bitcast",
            "l.not",
            "l.neg",
            "l.clz",
            "l.ctz",
            "l.popcnt",
            "l.bswap",
            "l.fsqrt",
            "l.cvt.i64.f64",
            "l.cvt.f64.i64",
            "l.cvt.f32.f64",
            "l.cvt.f64.f32"
        ))(xa_be_wasm_emit_unary(ins, op, fx, mc, acc)),
        "l.rotr32"(xa_be_wasm_emit_rotr32(ins, fx, mc, acc)),
        "l.cycles"(xa_be_wasm_emit_nullary_call(ins, "rt_wasm_clock_ns", xa_obj_wasm_i64_const(1, None), fx, mc, acc)),
        "l.cpu.has"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_i64_const(0, acc)), mc)),
        "l.fence"(
            if al_truthy(&(xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins)))) {
                panic!("{}", "unsupported on wasm32: native hardware I/O fence")
            } else {
                cons(acc, mc)
            }
        ),
        ("l.spin-hint"("l.icache.flush", "v.zeroupper"))(cons(acc, mc)),
        "l.sys"(xa_be_wasm_emit_sys(ins, bi, ii, fx, mc, acc)),
        ("call"("call.u", "call.rt"))(xa_be_wasm_emit_call(ins, bi, ii, fx, mc, acc)),
        "call.clo"("h.mv.call")(xa_be_wasm_emit_call_clo(ins, bi, ii, fx, mc, acc)),
        "call.ext"("call.ext.raw")(xa_be_wasm_emit_call_ext(ins, bi, ii, fx, mc, acc)),
        "h.clo.new"(xa_be_wasm_emit_clo_new(ins, bi, ii, fx, mc, acc)),
        "h.arena.enter"(
            {
                let xs = xa_be_wasm_across(bi, ii, fx);
                cons(
                    xa_be_wasm_asm(
                        acc,
                        xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
                        call(nth(0, xa_be_wasm_fn_info("rt_arena_enter", mc))),
                        xa_be_wasm_reload(xs, fx)
                    ),
                    mc
                )
            }
        ),
        "h.arena.exit"(xa_be_wasm_emit_arena_exit(ins, bi, ii, fx, mc, acc)),
        ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(xa_be_wasm_emit_vbin(ins, op, fx, mc, acc)),
        "v.sqrt"(xa_be_wasm_emit_vsqrt(ins, fx, mc, acc)),
        "v.fma"(xa_be_wasm_emit_vfma(ins, fx, mc, acc)),
        "v.f16.widen"(xa_be_wasm_emit_vf16(ins, true, fx, mc, acc)),
        "v.f16.narrow"(xa_be_wasm_emit_vf16(ins, None, fx, mc, acc)),
        "v.sdot"(xa_be_wasm_emit_vsdot(ins, fx, mc, acc)),
        "v.broadcast"(xa_be_wasm_emit_vbcast(ins, fx, mc, acc)),
        "v.extract"(xa_be_wasm_emit_vextract(ins, fx, mc, acc)),
        "v.movemask"(xa_be_wasm_emit_vmovemask(ins, fx, mc, acc)),
        "v.widen"(xa_be_wasm_emit_vwiden(ins, fx, mc, acc)),
        "v.reduce"(xa_be_wasm_emit_vreduce(ins, fx, mc, acc)),
        "v.load"(
            {
                let _vi = xa_be_wasm_vinfo(xa_air_v_dst_type(head(dsts)));
                let r = xa_be_wasm_vmem_addr(nth(1, args), nth(2, args), fx, mc, acc);
                cons(xa_be_wasm_set(d0, 123, fx, xa_be_wasm_load_ty_o("vec", nth(2, r), head(r))), nth(1, r))
            }
        ),
        "v.store"(
            {
                let _vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(nth(3, args), fx));
                let r0 = xa_be_wasm_vmem_addr(nth(1, args), nth(2, args), fx, mc, acc);
                let r1 = xa_be_wasm_op(nth(3, args), 123, None, fx, nth(1, r0), head(r0));
                cons(xa_be_wasm_store_ty_o("vec", nth(2, r0), head(r1)), tail(r1))
            }
        ),
        else_(panic!("{}", concat("unsupported on wasm32: AIR-L op ", op)))
    )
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
        let a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
        let r = xa_be_wasm_ext_args(cargs, pvts, fx, mc, a0);
        let a1 = {
            let __th_1 = head(r);
            let __th_2 = xa_be_wasm_host_enter(fx, mc, __th_1);
            let __th_3 = xa_obj_wasm_call(nth(0, imp), __th_2);
            xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_return", mc), __th_3)
        };
        let rvt = nth(2, imp);
        let dsts = xa_air_inst_dsts(ins);
        let a2 = (if dsts.is_none() { (if rvt.is_none() { a1 } else { xa_obj_wasm_drop(a1) }) } else { (if rvt.is_none() { xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(0, a1)) } else { (if (rvt == 127) { xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, cons((if al_truthy(&(nth(3, imp))) { 172 } else { 173 }), a1)) } else { xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), rvt, fx, a1) }) }) });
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
    xa_be_wasm_asm(
        acc,
        gget(xa_be_wasm_g_ssp()),
        i64(xa_be_wasm_host_rec_size()),
        op(125),
        ltee(ta),
        i64(xa_be_wasm_shadow_soft()),
        op(83),
        trap_if("rt_sb_stack_err", mc),
        lget(ta),
        gset(xa_be_wasm_g_ssp()),
        lget(ta),
        op(167),
        gget(xa_be_wasm_g_imp_rec()),
        mem(55, 3, 0),
        lget(ta),
        op(167),
        gget(xa_be_wasm_g_fp()),
        mem(55, 3, 8),
        lget(ta),
        op(167),
        i32(xa_be_wasm_tc_arena_depth()),
        mem(41, 3, 0),
        mem(55, 3, 16),
        lget(ta),
        op(167),
        i32(xa_be_wasm_tc_ffi_top()),
        mem(41, 3, 0),
        mem(55, 3, 24),
        lget(ta),
        op(167),
        i32(xa_be_wasm_tc_cstr_top()),
        mem(41, 3, 0),
        mem(55, 3, 32),
        lget(ta),
        op(167),
        gget(xa_be_wasm_g_act()),
        op(173),
        mem(55, 3, 40),
        lget(ta),
        gset(xa_be_wasm_g_imp_rec()),
        i32(0),
        gset(xa_be_wasm_g_act())
    )
}

