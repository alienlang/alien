// [Alien pure view (rust) | 232 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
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

/// True when outlined shadow-frame prologue/epilogue helpers may be emitted strictly as a matched pair.
/// Disabled for functions with catch/try handlers (`has-hnd`) so `$fp`/`tprev` always use local-based restoration.
pub fn xa_be_wasm_outlined_frame_p(fx: Val, mc: Val) -> Val {
    let ng = fx.get("noguard");
    (
        (!al_truthy(&(fx.get("has-hnd")))) &&
        (
            (!(xa_be_wasm_fn_info("__wasm_epi", mc)).is_none()) &&
            (
                (!(xa_be_wasm_fn_info("__wasm_epi1", mc)).is_none()) &&
                (
                    (!(xa_be_wasm_fn_info((if al_truthy(&(ng)) { "__wasm_pro_ng" } else { "__wasm_pro" }), mc)).is_none()) &&
                    (!(xa_be_wasm_fn_info((if al_truthy(&(ng)) { "__wasm_pro0_ng" } else { "__wasm_pro0" }), mc)).is_none())
                )
            )
        )
    )
}

/// Emit the frame epilogue (restore $fp and $ssp from [$fp] and $fp + 8 via `__wasm_epi`, paired with `__wasm_pro*`).
pub fn xa_be_wasm_epi(fx: Val, mc: Val, acc: Val) -> Val {
    if (!al_truthy(&(fx.get("framed")))) {
        acc
    } else if al_truthy(&(xa_be_wasm_outlined_frame_p(fx, mc))) {
        xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("__wasm_epi", mc)), acc)
    } else {
        xa_be_wasm_asm(
            acc,
            lget(fx.get("tprev")),
            gset(xa_be_wasm_g_fp()),
            lget(fx.get("tsb")),
            op(173),
            i64(al_wrap((8 * al_wrap((fx.get("N") + 2))))),
            op(124),
            gset(xa_be_wasm_g_ssp())
        )
    }
}

/// Emit the frame prologue via outlined `__wasm_pro0` (strictly N=0, R=0, tot=16) or `__wasm_pro`, paired with epilogue.
pub fn xa_be_wasm_pro(fx: Val, mc: Val, acc: Val) -> Val {
    if (!al_truthy(&(fx.get("framed")))) {
        acc
    } else {
        let n = fx.get("N");
        let rb = fx.get("R");
        let tot = al_wrap((al_wrap((8 * al_wrap((n + 2)))) + rb));
        let ng = fx.get("noguard");
        let out_p = xa_be_wasm_outlined_frame_p(fx, mc);
        if (al_truthy(&(out_p)) && (n == 0) && (rb == 0)) {
            let _chk = (if (tot == 16) { true } else { panic!("{}", "xa-be-wasm: __wasm_pro0 requires tot == 16") });
            xa_obj_wasm_call(
                nth(0, xa_be_wasm_fn_info((if al_truthy(&(ng)) { "__wasm_pro0_ng" } else { "__wasm_pro0" }), mc)),
                acc
            )
        } else if (al_truthy(&(out_p)) &&
            (n == 0) &&
            (fx.get("alloca").len() == 0) &&
            (!(xa_be_wasm_fn_info((if al_truthy(&(ng)) { "__wasm_pro_nat_ng" } else { "__wasm_pro_nat" }), mc)).is_none())) {
            xa_be_wasm_asm(
                acc,
                i32(tot),
                call(
                    nth(
                        0,
                        xa_be_wasm_fn_info((if al_truthy(&(ng)) { "__wasm_pro_nat_ng" } else { "__wasm_pro_nat" }), mc)
                    )
                )
            )
        } else if al_truthy(&(out_p)) {
            let pinfo = xa_be_wasm_fn_info((if al_truthy(&(ng)) { "__wasm_pro_ng" } else { "__wasm_pro" }), mc);
            let a0 = xa_be_wasm_asm(acc, i32(tot), i32(rb), i32(n), call(nth(0, pinfo)));
            if ((rb > 0) && (fx.get("alloca").len() > 0)) {
                xa_be_wasm_asm(a0, ltee(fx.get("tsb")), i32(rb), op(107), lset(fx.get("tlow")))
            } else {
                xa_obj_wasm_local_set(fx.get("tsb"), a0)
            }
        } else {
            let ta = fx.get("ta");
            let lim = (if al_truthy(&(ng)) { xa_be_wasm_shadow_lo() } else { xa_be_wasm_shadow_soft() });
            let err = xa_be_wasm_fidx((if al_truthy(&(ng)) { "rt_wasm_stack_trap" } else { "rt_sb_stack_err" }), mc);
            let a0 = xa_be_wasm_asm(
                acc,
                gget(xa_be_wasm_g_ssp()),
                i64(tot),
                op(125),
                ltee(ta),
                i64(lim),
                op(83),
                if_(64),
                call(err),
                unreach(),
                end(),
                lget(ta),
                op(167),
                lset(fx.get("tlow")),
                lget(ta),
                i64(rb),
                op(124),
                op(167),
                lset(fx.get("tsb")),
                gget(xa_be_wasm_g_fp()),
                lset(fx.get("tprev")),
                lget(fx.get("tsb")),
                lget(fx.get("tprev")),
                mem(55, 3, al_wrap((8 * al_wrap((n + 1))))),
                lget(fx.get("tsb")),
                i64(n),
                mem(55, 3, al_wrap((8 * n)))
            );
            let a1 = if (n > 0) {
                xa_be_wasm_asm(a0, lget(fx.get("tsb")), i32(0), i32(al_wrap((8 * n))), mfill())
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
}

/// Index of an edge target in the emitted block order.
pub fn xa_be_wasm_edge_idx(bref: Val, fx: Val) -> Val {
    fx.get("bidx").get(xa_air_v_op_arg1(bref))
}

/// Number of structured labels already closed upon entering b.
pub fn xa_be_wasm_label_level(fx: Val, b: Val) -> Val {
    fx.get("label-levels").get(b)
}

/// Translate a forward edge into its Wasm label depth, using `lstack` under structured CFG or failing closed.
pub fn xa_be_wasm_fwd_depth(bi: Val, j: Val, d: Val, fx: Val) -> Val {
    let ls = fx.get("lstack");
    if (!ls.is_none()) {
        xa_be_wasm_scfg_depth(sym("blk"), j, d, ls)
    } else {
        let level = xa_be_wasm_label_level(fx, j);
        if (level <= xa_be_wasm_label_level(fx, al_wrap((j - 1)))) {
            panic!("{}", "xa-be-wasm: missing forward branch label");
        } else {
            al_wrap((al_wrap((al_wrap((level - xa_be_wasm_label_level(fx, bi))) - 1)) + d))
        }
    }
}

/// Emit just the parallel copy of an edge. The stack holds all arguments before any destination is written.
pub fn xa_be_wasm_edge_copy(bref: Val, j: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let params = fx.get("bparams").get(j);
    let r = xa_be_wasm_edge_push(xa_air_v_op_arg2(bref), params, fx, mc, acc);
    cons(xa_be_wasm_edge_pop(reverse(params), fx, head(r)), tail(r))
}

/// Assign block-parameter locals and branch, omitting the jump on a top-level fallthrough.
pub fn xa_be_wasm_edge(bref: Val, bi: Val, d: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let j = xa_be_wasm_edge_idx(bref, fx);
    let r = xa_be_wasm_edge_copy(bref, j, fx, mc, acc);
    let a1 = head(r);
    cons(
        (if ((j == al_wrap((bi + 1))) && (d == 0)) { a1 } else { (if (j > bi) { xa_obj_wasm_br(xa_be_wasm_fwd_depth(bi, j, d, fx), a1) } else { xa_be_wasm_back_edge(bi, j, d, fx, a1) }) }),
        tail(r)
    )
}

/// Jump back to the enclosing Wasm loop directly under structured CFG, or via `$tpc` dispatch for irreducible CFGs.
pub fn xa_be_wasm_back_edge(bi: Val, j: Val, d: Val, fx: Val, acc: Val) -> Val {
    let ls = fx.get("lstack");
    if (!ls.is_none()) {
        xa_obj_wasm_br(xa_be_wasm_scfg_depth(sym("loop"), j, d, ls), acc)
    } else {
        let route = fx.get("dispatch");
        let a1 = if route.is_none() {
            acc
        } else {
            xa_obj_wasm_local_set(fx.get("tpc"), xa_obj_wasm_i32_const(route.get(j), acc))
        };
        let depth = al_wrap((fx.get("nlabels") - xa_be_wasm_label_level(fx, bi)));
        xa_obj_wasm_br(al_wrap((depth + d)), a1)
    }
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

/// Pop edge values into the target parameter locals or shadow slots (reverse order).
pub fn xa_be_wasm_edge_pop(rparams: Val, fx: Val, acc: Val) -> Val {
    if rparams.is_none() {
        acc
    } else {
        let nm = head(rparams);
        let srm = fx.get("slot-res");
        let sk = (if srm.is_none() { None } else { srm.get(nm) });
        if (!sk.is_none()) {
            let ta = fx.get("ta");
            xa_be_wasm_edge_pop(tail(rparams), fx, {
                let __th_1 = acc;
                let __th_2 = xa_obj_wasm_local_set(ta, __th_1);
                let __th_3 = xa_obj_wasm_local_get(fx.get("tsb"), __th_2);
                let __th_4 = xa_obj_wasm_local_get(ta, __th_3);
                xa_obj_wasm_mem(55, 3, al_wrap((8 * sk)), __th_4)
            })
        } else {
            xa_be_wasm_edge_pop(tail(rparams), fx, xa_obj_wasm_local_set(xa_be_wasm_loc(nm, fx), acc))
        }
    }
}

/// A no-argument forward non-fallthrough edge (or structured back-edge) can branch on i32 directly via `br_if`.
pub fn xa_be_wasm_brif_p(bref: Val, bi: Val, fx: Val) -> Val {
    let j = xa_be_wasm_edge_idx(bref, fx);
    (
        xa_air_v_op_arg2(bref).is_none() &&
        ((j > al_wrap((bi + 1))) || ((!fx.get("lstack").is_none()) && (j <= bi)))
    )
}

/// Emit `br_if` to the compact label of a no-argument forward edge or structured loop header.
pub fn xa_be_wasm_brif(bref: Val, bi: Val, d: Val, fx: Val, acc: Val) -> Val {
    let j = xa_be_wasm_edge_idx(bref, fx);
    if (j <= bi) {
        xa_obj_wasm_br_if(xa_be_wasm_scfg_depth(sym("loop"), j, d, fx.get("lstack")), acc)
    } else {
        xa_obj_wasm_br_if(xa_be_wasm_fwd_depth(bi, j, d, fx), acc)
    }
}

/// An edge to the next emitted block can fall through after assigning its arguments.
pub fn xa_be_wasm_fall_p(bref: Val, bi: Val, fx: Val) -> Val {
    (xa_be_wasm_edge_idx(bref, fx) == al_wrap((bi + 1)))
}

/// Emit a conditional arm, treating the immediate successor as fallthrough out of the `if`.
pub fn xa_be_wasm_br_arm(bref: Val, bi: Val, d: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if al_truthy(&(xa_be_wasm_fall_p(bref, bi, fx))) {
        xa_be_wasm_edge_copy(bref, al_wrap((bi + 1)), fx, mc, acc)
    } else {
        xa_be_wasm_edge(bref, bi, d, fx, mc, acc)
    }
}

/// Emit a top-level conditional terminator, folding negated treed comparisons directly into inverted opcodes.
pub fn xa_be_wasm_emit_br(args: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let c0 = nth(0, args);
    let bt = nth(1, args);
    let bf = nth(2, args);
    let tf = xa_be_wasm_fall_p(bt, bi, fx);
    let ff = xa_be_wasm_fall_p(bf, bi, fx);
    if al_truthy(&(xa_be_wasm_brif_p(bt, bi, fx))) {
        let r0 = xa_be_wasm_push_br_cond(c0, None, fx, mc, acc);
        xa_be_wasm_edge(bf, bi, 0, fx, tail(r0), xa_be_wasm_brif(bt, bi, 0, fx, head(r0)))
    } else if al_truthy(&(xa_be_wasm_brif_p(bf, bi, fx))) {
        let r0 = xa_be_wasm_push_br_cond(c0, true, fx, mc, acc);
        xa_be_wasm_edge(bt, bi, 0, fx, tail(r0), xa_be_wasm_brif(bf, bi, 0, fx, head(r0)))
    } else if (al_truthy(&(ff)) && xa_air_v_op_arg2(bf).is_none()) {
        let r0 = xa_be_wasm_push_br_cond(c0, None, fx, mc, acc);
        let r1 = xa_be_wasm_br_arm(bt, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)));
        cons(xa_obj_wasm_end(head(r1)), tail(r1))
    } else if (al_truthy(&(tf)) && xa_air_v_op_arg2(bt).is_none()) {
        let r0 = xa_be_wasm_push_br_cond(c0, true, fx, mc, acc);
        let r1 = xa_be_wasm_br_arm(bf, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)));
        cons(xa_obj_wasm_end(head(r1)), tail(r1))
    } else {
        let r0 = xa_be_wasm_push_br_cond(c0, None, fx, mc, acc);
        let r1 = xa_be_wasm_br_arm(bt, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)));
        let r2 = xa_be_wasm_br_arm(bf, bi, 1, fx, tail(r1), xa_obj_wasm_else(head(r1)));
        let a1 = xa_obj_wasm_end(head(r2));
        cons(
            (if (al_truthy(&(tf)) || al_truthy(&(ff))) { a1 } else { xa_obj_wasm_unreachable(a1) }),
            tail(r2)
        )
    }
}

/// Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
pub fn xa_be_wasm_emit_ret(vals: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let res = fx.get("res");
    let r0 = (if res.is_none() { cons(acc, mc) } else { (if vals.is_none() { cons(xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)), mc) } else { xa_be_wasm_op(head(vals), head(res), None, fx, mc, acc) }) });
    let r1 = xa_be_wasm_ret_extra((if vals.is_none() { None } else { tail(vals) }), 1, fx, tail(r0), head(r0));
    let cnt = (if vals.is_none() { 1 } else { xa_list_len(vals) });
    let skip_mvn = ((cnt == 1) && (res.is_none() || ((head(res) == 124) || (head(res) == 125))));
    let e1 = if (al_truthy(&(fx.get("framed"))) &&
            (cnt == 1) &&
            (!al_truthy(&(skip_mvn))) &&
            al_truthy(&(xa_be_wasm_outlined_frame_p(fx, tail(r1))))) {
        xa_be_wasm_fn_info("__wasm_epi1", tail(r1))
    } else {
        None
    };
    if (!e1.is_none()) {
        cons(xa_obj_wasm_return(xa_obj_wasm_call(nth(0, e1), head(r1))), tail(r1))
    } else if al_truthy(&(skip_mvn)) {
        cons(xa_obj_wasm_return(xa_be_wasm_epi(fx, tail(r1), head(r1))), tail(r1))
    } else {
        cons(
            {
                let __th_1 = head(r1);
                let __th_2 = xa_obj_wasm_i32_const(cnt, __th_1);
                let __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2);
                let __th_4 = xa_be_wasm_epi(fx, tail(r1), __th_3);
                xa_obj_wasm_return(__th_4)
            },
            tail(r1)
        )
    }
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
pub fn xa_be_wasm_ret_after_call(pvt: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let res = fx.get("res");
    let a1 = (if res.is_none() { (if pvt.is_none() { acc } else { xa_obj_wasm_drop(acc) }) } else { (if pvt.is_none() { xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)) } else { xa_be_wasm_conv(pvt, head(res), acc) }) });
    let __th_1 = a1;
    let __th_2 = xa_be_wasm_epi(fx, mc, __th_1);
    xa_obj_wasm_return(__th_2)
}

/// Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
pub fn xa_be_wasm_retguard(attrs: Val) -> Val {
    xa_be_a64_retguard_code(attrs)
}

/// Tail call f: `return_call`, or `call` + `return` under --wasm-no-tail-call (hosts without the tail-call proposal).
pub fn xa_be_wasm_rcall(f: Val, mc: Val, acc: Val) -> Val {
    if al_truthy(&(xa_be_wasm_o(mc, "no-tail-call"))) {
        xa_obj_wasm_return(xa_obj_wasm_call(f, acc))
    } else {
        xa_obj_wasm_return_call(f, acc)
    }
}

/// Tail call through the closure table at type ty: `return_call_indirect`, or `call_indirect` + `return`.
pub fn xa_be_wasm_ricall(ty: Val, mc: Val, acc: Val) -> Val {
    if al_truthy(&(xa_be_wasm_o(mc, "no-tail-call"))) {
        xa_obj_wasm_return(xa_obj_wasm_call_indirect(ty, acc))
    } else {
        xa_obj_wasm_return_call_indirect(ty, acc)
    }
}

/// Lower tailcall / tailcall.u: wasm `return_call` (call + return under --wasm-no-tail-call) when result types
/// match, else call + return.
pub fn xa_be_wasm_emit_tailcall(tm: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_term_args(tm);
    let nm = xa_air_v_callee_name(args);
    let info = xa_be_wasm_fn_info(nm, mc);
    let _ = if info.is_none() {
        panic!("{}", concat("unsupported on wasm32: tail call to unknown function ", nm.to_string()))
    } else {
        true
    };
    let res = fx.get("res");
    let same = (res == xa_be_wasm_info_rvts(info));
    let tg = xa_be_wasm_retguard(xa_air_term_attrs(tm));
    if (al_truthy(&(same)) && tg.is_none() && (!(al_truthy(&(xa_be_wasm_variadic_p(nm, mc)))))) {
        let r = xa_be_wasm_ops(tail(args), xa_be_wasm_info_pvts(info), fx, mc, acc);
        cons(xa_be_wasm_rcall(nth(0, info), tail(r), xa_be_wasm_epi(fx, tail(r), head(r))), tail(r))
    } else {
        let cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, acc);
        cons(
            xa_be_wasm_guard_ret(tg, nth(2, cr), fx, nth(1, cr), xa_be_wasm_call_legacy(info, nth(0, cr))),
            nth(1, cr)
        )
    }
}

/// Apply an optional return guard to the call result on the stack, then return it.
pub fn xa_be_wasm_guard_ret(tg: Val, pvt: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (tg.is_none() || pvt.is_none()) {
        xa_be_wasm_ret_after_call(pvt, fx, mc, acc)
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
        xa_be_wasm_ret_after_call((if (tg == 0) { pvt } else { 126 }), fx, mc, __th_3)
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
    let r1 = if al_truthy(&(tail_p)) {
        xa_be_wasm_stage_tail(cargs, 0, fx, mc, acc)
    } else {
        xa_be_wasm_stage(cargs, 0, fx, mc, acc)
    };
    let r2 = xa_be_wasm_clo_callee(head(args), argc, tail_p, fx, tail(r1), head(r1));
    if al_truthy(&(tail_p)) {
        cons(
            xa_be_wasm_ricall(xa_be_wasm_clo_type(), tail(r2), xa_be_wasm_epi(fx, tail(r2), head(r2))),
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
    if (kind == "user_str") {
        "rt_wasm_error_str"
    } else {
        xa_be_a64_trap_label(kind)
    }
}

/// Lower a block's terminator at the outer level of its structured body.
pub fn xa_be_wasm_lower_term(tm: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let op = xa_air_term_op(tm).to_string();
    let args = xa_air_term_args(tm);
    if (op == "jump") {
        xa_be_wasm_edge(head(args), bi, 0, fx, mc, acc)
    } else if (op == "br") {
        xa_be_wasm_emit_br(args, bi, fx, mc, acc)
    } else if (op == "switch") {
        xa_be_wasm_emit_switch(args, bi, 0, fx, mc, acc)
    } else if (op == "ret") {
        let res = fx.get("res");
        if (!pairp(tail(res))) {
            xa_be_wasm_emit_ret(args, fx, mc, acc)
        } else {
            let r = xa_be_wasm_ops(args, res, fx, mc, acc);
            cons(xa_obj_wasm_return(xa_be_wasm_epi(fx, tail(r), head(r))), tail(r))
        }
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
        let r1 = (if stringp(key) { xa_be_wasm_sym_const(key, tail(r0), head(r0)) } else { (if al_truthy(&(valp)) { xa_be_wasm_int_val(key, tail(r0), head(r0)) } else { cons(xa_obj_wasm_i64_const(key, head(r0)), tail(r0)) }) });
        let r2 = xa_be_wasm_edge(bref, bi, al_wrap((d + 1)), fx, tail(r1), xa_obj_wasm_if(64, cons(81, head(r1))));
        xa_be_wasm_switch_arms(scrut, valp, tail(arms), dflt, bi, d, fx, tail(r2), xa_obj_wasm_end(head(r2)))
    }
}

/// Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
pub fn xa_be_wasm_op_supported_p(op: Val) -> Val {
    if (op == "h.const") {
        true
    } else {
        if (op == "h.refine") {
            true
        } else {
            if (op == "h.clo.new") {
                true
            } else {
                if (op == "h.arena.enter") {
                    true
                } else {
                    if (op == "h.arena.exit") {
                        true
                    } else {
                        if (op == "h.mv.call") {
                            true
                        } else {
                            if (op == "call") {
                                true
                            } else {
                                if (op == "call.u") {
                                    true
                                } else {
                                    if (op == "call.rt") {
                                        true
                                    } else {
                                        if (op == "call.clo") {
                                            true
                                        } else {
                                            if (op == "call.ext") {
                                                true
                                            } else {
                                                if (op == "call.ext.raw") {
                                                    true
                                                } else {
                                                    if (op == "v.load") {
                                                        true
                                                    } else {
                                                        if (op == "v.store") {
                                                            true
                                                        } else {
                                                            if (op == "v.zeroupper") {
                                                                true
                                                            } else {
                                                                al_or(
                                                                    xa_be_wasm_simd_op_p(op),
                                                                    || (
                                                                        (op.len() >= 2) &&
                                                                        (
                                                                            ((&op[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "l.") &&
                                                                            (
                                                                                (!xa_air_op_info(op).is_none()) &&
                                                                                (
                                                                                    (!(op == "l.alloca.dyn")) &&
                                                                                    ((!(op == "l.load.vol")) && ((!(op == "l.store.vol")) && (!(op == "l.isa"))))
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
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
        let m = (if (!al_truthy(&(xa_be_wasm_op_supported_p(op)))) { concat("AIR-L op ", op) } else { (if (al_truthy(&(xa_be_wasm_vop_p(op))) &&
            (!(op == "v.zeroupper")) &&
            al_truthy(&(xa_be_wasm_o(mc, "no-simd")))) { concat("SIMD op ", op, " under --wasm-no-simd") } else { (if (al_truthy(&(xa_be_wasm_vop_p(op))) &&
            al_truthy(&(xa_be_wasm_v_wide_p(op, args, xa_air_inst_dsts(ins))))) { concat(op, " of a vector that is not 128 bits wide") } else { (if ((op == "l.fence") && al_truthy(&(xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins))))) { "native hardware I/O fence" } else { (if (op == "call.ext.raw") { concat("native-only call.ext.raw ", xa_air_v_op_arg1(head(args)).to_string()) } else { (if (op == "call.ext") { {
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
                (!(al_truthy(&(xa_be_wasm_data_lbl_known_p(s, mc)))))) {
                concat("address of native-only symbol ", s)
            } else {
                None
            }
        } } else { (if ((op == "h.clo.new") && tail(args).is_none()) { if (xa_be_a64_clo_lbl(xa_air_v_callee_name(args), mc.get("flm-any"))).is_none() {
            concat("closure of ", xa_air_v_callee_name(args))
        } else {
            None
        } } else { None }) }) }) }) }) }) }) }) });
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
        if al_truthy(&(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc))) {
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
            if al_truthy(&(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc))) {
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
        let asz = if al_truthy(&(alloca_p)) {
            {
                let a0 = head(xa_air_inst_args(ins));
                xa_be_wasm_align(
                    (if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) { xa_air_v_op_arg1(a0) } else { 8 }),
                    16
                )
            }
        } else {
            0
        };
        let am1 = if al_truthy(&(alloca_p)) {
            map_put(am, xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), r)
        } else {
            am
        };
        xa_be_wasm_scan_insts(insts, al_wrap((i + 1)), n, mc, s1, al_wrap((r + asz)), am1, (if al_truthy(&(fpp)) { fpp } else { (op == "l.fp.get") }), (if al_truthy(&(cp)) { cp } else { xa_be_wasm_call_op_p(op) }))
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

/// Mark forward targets that need a label and backward targets that need a dispatcher case, excluding entry.
pub fn xa_be_wasm_label_targets(succs: Val, i: Val, min_j: Val, marks: Val, back: Val) -> Val {
    if succs.is_none() {
        cons(marks, back)
    } else {
        let j = head(succs);
        if (j <= i) {
            xa_be_wasm_label_targets(tail(succs), i, min_j, (if (j == 0) { marks } else { map_put(marks, j, true) }), map_put(back, j, true))
        } else if (j >= min_j) {
            xa_be_wasm_label_targets(tail(succs), i, min_j, map_put(marks, j, true), back)
        } else {
            xa_be_wasm_label_targets(tail(succs), i, min_j, marks, back)
        }
    }
}

/// Ignore normal fallthroughs and native 2-block loop bodies. An immediate successor of a switch can still be the target of a nested arm.
pub fn xa_be_wasm_label_marks(blks: Val, infos: Val, nlb: Val, i: Val, n: Val, layout: Val) -> Val {
    if (i >= n) {
        layout
    } else if (!nlb.get(i).is_none()) {
        xa_be_wasm_label_marks(blks, infos, nlb, al_wrap((i + 1)), n, layout)
    } else {
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
        let min_j = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "switch")) {
            al_wrap((i + 1))
        } else {
            al_wrap((i + 2))
        };
        xa_be_wasm_label_marks(blks, infos, nlb, al_wrap((i + 1)), n, xa_be_wasm_label_targets(nth(0, infos.get(i)), i, min_j, head(layout), tail(layout)))
    }
}

/// Map each block to the prefix count of used labels through its entry.
pub fn xa_be_wasm_label_levels(marks: Val, i: Val, n: Val, level: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let level1 = (if marks.get(i).is_none() { level } else { al_wrap((level + 1)) });
        xa_be_wasm_label_levels(marks, al_wrap((i + 1)), n, level1, map_put(acc, i, level1))
    }
}

/// Assign compact PCs to actual backward targets. The extra innermost block gives entry label depth 0.
pub fn xa_be_wasm_dispatch_plan(back: Val, levels: Val, i: Val, n: Val, pc: Val, routes: Val, depths: Val) -> Val {
    if (i >= n) {
        cons(routes, reverse(depths))
    } else if ((i == 0) || (!back.get(i).is_none())) {
        xa_be_wasm_dispatch_plan(back, levels, al_wrap((i + 1)), n, al_wrap((pc + 1)), map_put(routes, i, pc), cons(levels.get(i), depths))
    } else {
        xa_be_wasm_dispatch_plan(back, levels, al_wrap((i + 1)), n, pc, routes, depths)
    }
}

/// True when any instruction in block `insts` is a catch/try handler op requiring local-based frame epilogues.
pub fn xa_be_wasm_insts_has_hnd_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let op = (xa_air_inst_op(xa_air_v_inst_at(insts, i))).to_string();
        if ((op == "h.catch.enter") ||
            (op == "h.catch.exit") ||
            (op == "l.catch.enter") ||
            (op == "h.try") ||
            (op == "l.try")) {
            true
        } else {
            xa_be_wasm_insts_has_hnd_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// True when any block in `blks` is a catch handler or contains a catch/try handler instruction.
pub fn xa_be_wasm_fn_has_hnd_p(blks: Val, bi: Val, nb: Val) -> Val {
    if (bi >= nb) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(blk);
        if (al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
            al_truthy(&(xa_be_wasm_insts_has_hnd_p(insts, 0, xa_air_v_ninsts(insts))))) {
            true
        } else {
            xa_be_wasm_fn_has_hnd_p(blks, al_wrap((bi + 1)), nb)
        }
    }
}

/// Build the function context map (locals, liveness, slots, frame layout, structured CFG, bounds plan) for an AIR fn.
pub fn xa_be_wasm_mk_fx(fn_: Val, dm: Val, flm: Val, rt_p: Val, mc: Val) -> Val {
    let blks0 = xa_air_fn_blocks(fn_);
    let nb0 = xa_air_v_nblks(blks0);
    let has_hnd = xa_be_wasm_fn_has_hnd_p(blks0, 0, nb0);
    let scfg = xa_be_wasm_scfg_plan(blks0, nb0, has_hnd);
    let blks = (if scfg.is_none() { blks0 } else { nth(0, scfg) });
    let nb = xa_air_v_nblks(blks);
    let valtbl = xa_air_fn_valtbl(fn_);
    let fps = xa_air_fn_params(fn_);
    let np = xa_list_len(fps);
    let eps = (if (nb > 0) { xa_air_blk_params(xa_air_v_blk_at(blks, 0)) } else { None });
    let sp = xa_be_wasm_seed_params(fps, eps, 0, HashMap::new(), HashMap::new());
    let al = xa_be_wasm_assign_locals(blks, 0, nb, head(sp), tail(sp), np, None);
    let next = nth(2, al);
    let uses = xa_be_wasm_kconst_uses(blks, 0, nb, HashMap::new());
    let kcs = xa_be_wasm_kconst_map(blks, nb, nth(1, al), dm);
    let kc = head(kcs);
    let lvtbl = if (tail(kcs).len() == 0) {
        valtbl
    } else {
        xa_be_wasm_kconst_valtbl(map_keys(tail(kcs)), valtbl)
    };
    let cfg = xa_be_wasm_cfg_info(blks, lvtbl);
    let infos = nth(2, cfg);
    let nloops = if scfg.is_none() {
        xa_be_wasm_nloops(blks, infos, nth(1, cfg), nb)
    } else {
        cons(HashMap::new(), HashMap::new())
    };
    let layout = if scfg.is_none() {
        xa_be_wasm_label_marks(blks, infos, tail(nloops), 0, nb, cons(HashMap::new(), HashMap::new()))
    } else {
        cons(nth(2, scfg), HashMap::new())
    };
    let levels = if scfg.is_none() {
        xa_be_wasm_label_levels(head(layout), 0, nb, 0, HashMap::new())
    } else {
        HashMap::new()
    };
    let back = tail(layout);
    let entry_only = ((!scfg.is_none()) || al_eq(back.len(), (if back.get(0).is_none() { 0 } else { 1 })));
    let dispatch = if al_truthy(&(entry_only)) {
        None
    } else {
        xa_be_wasm_dispatch_plan(back, levels, 0, nb, 0, HashMap::new(), None)
    };
    let livein = xa_be_wasm_live_fix(infos, HashMap::new(), nb);
    let across = xa_be_wasm_across_all(blks, infos, livein, 0, nb, lvtbl, mc.get("nogc"), HashMap::new());
    let sl = xa_be_wasm_assign_slots(map_keys(across), across, HashMap::new(), 0);
    let srm = xa_be_wasm_slot_res_map(head(sl), across, uses, blks);
    let vpair = xa_be_wasm_vpair_plan(blks, nb, nth(1, al), valtbl, uses, srm, head(sl));
    let mchk = xa_be_wasm_mchk_plan(blks, infos, nb, scfg, mc.get("nogc"), valtbl);
    let ilb = (if scfg.is_none() { None } else { nth(4, scfg) });
    let use_tlim8 = (
        (!(al_truthy(&(xa_be_wasm_o(mc, "compact"))))) &&
        ((!al_truthy(&(rt_p))) && ((!ilb.is_none()) && (ilb.len() > 0)))
    );
    let bparams = xa_be_wasm_bparams(blks, 0, nb, HashMap::new());
    let k = tail(sl);
    let scan = xa_be_wasm_scan_fn(blks, 0, nb, mc, 0, 0, HashMap::new(), None, None);
    let s = nth(0, scan);
    let r = nth(1, scan);
    let has_v128 = al_or(xa_be_wasm_has_v128_local_p(nth(3, al)), || xa_be_wasm_fn_has_sdot_p(blks, 0, nb));
    let temps = if al_truthy(&(has_v128)) {
        vec![126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126, 123, 123]
    } else {
        vec![126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126]
    };
    let nat = if al_truthy(&(nth(4, scan))) {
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
    let __th_4 = xa_be_wasm_mput("kconst", kc, __th_3);
    let __th_5 = xa_be_wasm_mput("tree", xa_be_wasm_build_trees(blks, nb, kc, srm, head(sl)), __th_4);
    let __th_6 = xa_be_wasm_mput("vpair-pos", head(vpair), __th_5);
    let __th_7 = xa_be_wasm_mput("dead-add16", tail(vpair), __th_6);
    let __th_8 = xa_be_wasm_mput("nloop-hdr", head(nloops), __th_7);
    let __th_9 = xa_be_wasm_mput("nloop-body", tail(nloops), __th_8);
    let __th_10 = xa_be_wasm_mput("scfg", scfg, __th_9);
    let __th_11 = xa_be_wasm_mput("in-loop-blks", ilb, __th_10);
    let __th_12 = xa_be_wasm_mput("use-tlim8", use_tlim8, __th_11);
    let __th_13 = xa_be_wasm_mput("mchk-skip", head(mchk), __th_12);
    let __th_14 = xa_be_wasm_mput("mchk-span", tail(mchk), __th_13);
    let __th_15 = xa_be_wasm_mput("lvtbl", lvtbl, __th_14);
    let __th_16 = xa_be_wasm_mput("loc", nth(0, al), __th_15);
    let __th_17 = xa_be_wasm_mput("lvt", nth(1, al), __th_16);
    let __th_18 = xa_be_wasm_mput("ltypes", xa_be_wasm_revcat(temps, nth(3, al)), __th_17);
    let __th_19 = xa_be_wasm_mput("ta", next, __th_18);
    let __th_20 = xa_be_wasm_mput("tb", al_wrap((next + 1)), __th_19);
    let __th_21 = xa_be_wasm_mput("tc", al_wrap((next + 2)), __th_20);
    let __th_22 = xa_be_wasm_mput("tf", al_wrap((next + 3)), __th_21);
    let __th_23 = xa_be_wasm_mput("tf2", al_wrap((next + 4)), __th_22);
    let __th_24 = xa_be_wasm_mput("tg", al_wrap((next + 5)), __th_23);
    let __th_25 = xa_be_wasm_mput("tg2", al_wrap((next + 6)), __th_24);
    let __th_26 = xa_be_wasm_mput("ti", al_wrap((next + 7)), __th_25);
    let __th_27 = xa_be_wasm_mput("ti2", al_wrap((next + 8)), __th_26);
    let __th_28 = xa_be_wasm_mput("tpc", al_wrap((next + 9)), __th_27);
    let __th_29 = xa_be_wasm_mput("tsb", al_wrap((next + 10)), __th_28);
    let __th_30 = xa_be_wasm_mput("tlow", al_wrap((next + 11)), __th_29);
    let __th_31 = xa_be_wasm_mput("tprev", al_wrap((next + 12)), __th_30);
    let __th_32 = xa_be_wasm_mput("tlim8", al_wrap((next + 13)), __th_31);
    let __th_33 = xa_be_wasm_mput("tv0", (if al_truthy(&(has_v128)) { al_wrap((next + 14)) } else { None }), __th_32);
    let __th_34 = xa_be_wasm_mput("tv1", (if al_truthy(&(has_v128)) { al_wrap((next + 15)) } else { None }), __th_33);
    let __th_35 = xa_be_wasm_mput("slots", head(sl), __th_34);
    let __th_36 = xa_be_wasm_mput("slot-res", srm, __th_35);
    let __th_37 = xa_be_wasm_mput("K", k, __th_36);
    let __th_38 = xa_be_wasm_mput("S", s, __th_37);
    let __th_39 = xa_be_wasm_mput("N", al_wrap((k + s)), __th_38);
    let __th_40 = xa_be_wasm_mput("R", al_wrap((xa_be_wasm_align(r, 16) + nat)), __th_39);
    let __th_41 = xa_be_wasm_mput("alloca", nth(2, scan), __th_40);
    let __th_42 = xa_be_wasm_mput("framed", framed, __th_41);
    let __th_43 = xa_be_wasm_mput("has-hnd", has_hnd, __th_42);
    let __th_44 = xa_be_wasm_mput("noguard", xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "noguard"), __th_43);
    let __th_45 = xa_be_wasm_mput("across", across, __th_44);
    let __th_46 = xa_be_wasm_mput("ssync", xa_be_wasm_ssync_skip(blks, infos, nb, across, bparams), __th_45);
    let __th_47 = xa_be_wasm_mput("bidx", nth(1, cfg), __th_46);
    let __th_48 = xa_be_wasm_mput("bparams", bparams, __th_47);
    let __th_49 = xa_be_wasm_mput("nb", nb, __th_48);
    let __th_50 = xa_be_wasm_mput("back", (back.len() > 0), __th_49);
    let __th_51 = xa_be_wasm_mput("dispatch", head(dispatch), __th_50);
    let __th_52 = xa_be_wasm_mput("dispatch-depths", tail(dispatch), __th_51);
    let __th_53 = xa_be_wasm_mput("label-levels", levels, __th_52);
    let __th_54 = xa_be_wasm_mput("nlabels", head(layout).len(), __th_53);
    let __th_55 = xa_be_wasm_mput(
        "res",
        {
            let info = (if mc.get("fns").is_none() { None } else { xa_be_wasm_fn_info(xa_air_fn_name(fn_), mc) });
            if info.is_none() {
                xa_be_wasm_res_vts(rets)
            } else {
                xa_be_wasm_info_rvts(info)
            }
        },
        __th_54
    );
    let __th_56 = xa_be_wasm_mput("rets", rets, __th_55);
    let __th_57 = xa_be_wasm_mput("dm", dm, __th_56);
    let __th_58 = xa_be_wasm_mput("flm", flm, __th_57);
    xa_be_wasm_mput("rt-p", rt_p, __th_58)
}

/// Emit one block's instructions and terminator, wrapping native 2-block loops in a direct Wasm `loop ... br 0 ... end`.
pub fn xa_be_wasm_emit_blk(b: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let hdr = fx.get("nloop-hdr").get(bi);
    let body_h = fx.get("nloop-body").get(bi);
    let a0 = (if hdr.is_none() { acc } else { xa_obj_wasm_loop(64, acc) });
    let insts = xa_air_blk_insts(b);
    let r = xa_be_wasm_emit_insts(insts, 0, xa_air_v_ninsts(insts), bi, fx, mc, a0);
    let tm = xa_air_blk_term(b);
    let r1 = (if tm.is_none() { cons(xa_obj_wasm_unreachable(head(r)), tail(r)) } else { (if (!hdr.is_none()) { xa_be_wasm_emit_nloop_br(tm, bi, fx, tail(r), head(r)) } else { (if (!body_h.is_none()) { xa_be_wasm_emit_nloop_back(tm, body_h, fx, tail(r), head(r)) } else { xa_be_wasm_lower_term(tm, bi, fx, tail(r), head(r)) }) }) });
    if body_h.is_none() {
        r1
    } else {
        cons(xa_obj_wasm_end(head(r1)), tail(r1))
    }
}

/// Emit a block's instructions in order (skipping treed or fused-add16 defs, and fusing paired 2x128-bit vector accesses).
pub fn xa_be_wasm_emit_insts(insts: Val, i: Val, n: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, mc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let dn = (if (pairp(ds) && tail(ds).is_none()) { xa_air_v_dst_name(head(ds)) } else { None });
        if ((!dn.is_none()) &&
            ((!(xa_be_wasm_tree_of(dn, fx)).is_none()) || (!fx.get("dead-add16").get(dn).is_none()))) {
            xa_be_wasm_emit_insts(insts, al_wrap((i + 1)), n, bi, fx, mc, acc)
        } else if (!(fx.get("vpair-pos").get(al_wrap((al_wrap((bi * 4294967296)) + i)))).is_none()) {
            let r = xa_be_wasm_emit_vpair(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), fx, mc, acc);
            xa_be_wasm_emit_insts(insts, al_wrap((i + 2)), n, bi, fx, tail(r), head(r))
        } else {
            let src = xa_air_inst_src(ins);
            let acc0 = if ((!src.is_none()) && (!(xa_be_wasm_o(mc, "dbg")).is_none())) {
                cons(vec![sym("dbg"), src], acc)
            } else {
                acc
            };
            let r = xa_be_wasm_lower_inst(ins, bi, i, fx, mc, acc0);
            let a1 = if (al_truthy(&(fx.get("use-tlim8"))) &&
                    al_truthy(&(xa_be_wasm_may_grow_p(ins, tail(r).get("nogc"))))) {
                xa_obj_wasm_local_set(fx.get("tlim8"), xa_obj_wasm_global_get(xa_be_wasm_g_lim(8), head(r)))
            } else {
                head(r)
            };
            xa_be_wasm_emit_insts(insts, al_wrap((i + 1)), n, bi, fx, tail(r), a1)
        }
    }
}

/// Emit all blocks in order, closing a Wasm label only when the next block has one.
pub fn xa_be_wasm_emit_blks(blks: Val, i: Val, n: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, i), i, fx, mc, acc);
        let close = (
            (i < al_wrap((n - 1))) &&
            (xa_be_wasm_label_level(fx, i) < xa_be_wasm_label_level(fx, al_wrap((i + 1))))
        );
        let a1 = (if al_truthy(&(close)) { xa_obj_wasm_end(head(r)) } else { head(r) });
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

/// Force a collection at the slow allocator boundary when the host enables the test mode.
pub fn xa_be_wasm_alloc_pro(nm: Val, mc: Val, acc: Val) -> Val {
    if (nm == "rt_alloc") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1);
        let __th_3 = xa_obj_wasm_if(64, __th_2);
        let __th_4 = xa_obj_wasm_local_get(0, __th_3);
        let __th_5 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_alloc_slow", mc), mc, __th_4);
        xa_obj_wasm_end(__th_5)
    } else if (nm == "rt_b_cons") {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1);
        let __th_3 = xa_obj_wasm_if(64, __th_2);
        let __th_4 = xa_obj_wasm_local_get(0, __th_3);
        let __th_5 = xa_obj_wasm_local_get(1, __th_4);
        let __th_6 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_cons_slow", mc), mc, __th_5);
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

/// Enter the loop's first block or the block selected by a previously taken backward edge.
pub fn xa_be_wasm_emit_dispatch(fx: Val, acc: Val) -> Val {
    let depths = fx.get("dispatch-depths");
    if depths.is_none() {
        acc
    } else {
        let __th_1 = acc;
        let __th_2 = xa_obj_wasm_block(64, __th_1);
        let __th_3 = xa_obj_wasm_local_get(fx.get("tpc"), __th_2);
        let __th_4 = xa_obj_wasm_br_table(depths, 0, __th_3);
        xa_obj_wasm_end(__th_4)
    }
}

/// Spill entry parameters that are slot-resident into their shadow slots once after the frame prologue.
pub fn xa_be_wasm_init_slot_params_loop(fps: Val, eps: Val, i: Val, srm: Val, tsb: Val, acc: Val) -> Val {
    if fps.is_none() {
        acc
    } else {
        let fnm = xa_air_v_param_name(head(fps));
        let enm = (if pairp(eps) { xa_air_v_param_name(head(eps)) } else { None });
        let k1 = srm.get(fnm);
        let k2 = (if ((!enm.is_none()) && (!(enm == fnm))) { srm.get(enm) } else { None });
        let a1 = if k1.is_none() {
            acc
        } else {
            {
                let __th_1 = acc;
                let __th_2 = xa_obj_wasm_local_get(tsb, __th_1);
                let __th_3 = xa_obj_wasm_local_get(i, __th_2);
                xa_obj_wasm_mem(55, 3, al_wrap((8 * k1)), __th_3)
            }
        };
        let a2 = if k2.is_none() {
            a1
        } else {
            {
                let __th_1 = a1;
                let __th_2 = xa_obj_wasm_local_get(tsb, __th_1);
                let __th_3 = xa_obj_wasm_local_get(i, __th_2);
                xa_obj_wasm_mem(55, 3, al_wrap((8 * k2)), __th_3)
            }
        };
        xa_be_wasm_init_slot_params_loop(tail(fps), (if pairp(eps) { tail(eps) } else { None }), al_wrap((i + 1)), srm, tsb, a2)
    }
}

/// Spill any slot-resident entry parameters into their shadow slots before entering the CFG loop.
pub fn xa_be_wasm_init_slot_params(fn_: Val, fx: Val, acc: Val) -> Val {
    let srm = fx.get("slot-res");
    if (srm.is_none() || (srm.len() == 0)) {
        acc
    } else {
        let blks = xa_air_fn_blocks(fn_);
        let eps = (if (xa_air_v_nblks(blks) > 0) { xa_air_blk_params(xa_air_v_blk_at(blks, 0)) } else { None });
        xa_be_wasm_init_slot_params_loop(xa_air_fn_params(fn_), eps, 0, srm, fx.get("tsb"), acc)
    }
}

/// Emit the whole function body (prologue + structured reducible CFG or fallback dispatcher), returning (body-rev . mc).
pub fn xa_be_wasm_emit_body(fn_: Val, fx: Val, mc: Val) -> Val {
    if (!fx.get("scfg").is_none()) {
        xa_be_wasm_scfg_emit_body(fn_, fx, mc)
    } else {
        let blks = xa_air_fn_blocks(fn_);
        let a0 = xa_be_wasm_init_slot_params(fn_, fx, xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn_), mc, None)));
        let back = fx.get("back");
        let a1 = xa_be_wasm_open_blocks(fx.get("nlabels"), (if al_truthy(&(back)) { xa_obj_wasm_loop(64, a0) } else { a0 }));
        let r = xa_be_wasm_emit_blks(blks, 0, fx.get("nb"), fx, mc, xa_be_wasm_emit_dispatch(fx, a1));
        let a2 = (if al_truthy(&(back)) { xa_obj_wasm_end(head(r)) } else { head(r) });
        cons(xa_obj_wasm_unreachable(a2), tail(r))
    }
}

/// Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. Dual-width AVX2
/// selects legalize to 2x128-bit SIMD128 loops (failing closed to xa-air-opt-lv-avx2-strip-fn on unsupported shapes);
/// under --wasm-no-simd they strip to 128-bit, scalarize 128-bit copies, and reject any remaining v128 value.
pub fn xa_be_wasm_compile_fn(fn00: Val, dm: Val, flm: Val, rt_p: Val, mc: Val) -> Val {
    let ns = xa_be_wasm_o(mc, "no-simd");
    let leaf = (if al_truthy(&(rt_p)) { xa_be_wasm_media_leaf_rec(xa_air_fn_name(fn00), ns) } else { None });
    if (!leaf.is_none()) {
        cons(leaf, mc)
    } else {
        let fn0 = if al_truthy(&(ns)) {
            xa_air_opt_lv_avx2_strip_fn(fn00)
        } else {
            xa_be_wasm_w256_fn(fn00, mc)
        };
        let fn1 = (if al_truthy(&(ns)) { xa_be_wasm_nosimd_fn(fn0) } else { fn0 });
        let fn_ = xa_be_wasm_prune_fn(fn1);
        let nm = xa_air_fn_name(fn_);
        let pv = xa_be_wasm_param_vts(xa_air_fn_params(fn_), None);
        let msg = xa_be_wasm_fn_unsup(fn_, mc);
        if (!msg.is_none()) {
            panic!("{}", concat("unsupported on wasm32: ", msg, " in ", nm.to_string()));
        } else {
            let fx = xa_be_wasm_mk_fx(fn_, dm, flm, rt_p, mc);
            let _ = if (al_truthy(&(ns)) &&
                    (al_truthy(&(xa_air_v_in_list_p(123, pv))) ||
                        al_truthy(&(xa_air_v_in_list_p(123, fx.get("res")))) ||
                        al_truthy(&(xa_air_v_in_list_p(123, fx.get("ltypes")))))) {
                panic!("{}", concat("unsupported on wasm32 with --wasm-no-simd: v128 value in ", nm.to_string()))
            } else {
                true
            };
            let r = xa_be_wasm_emit_body(fn_, fx, mc);
            let mc1 = xa_obj_wasm_rec_dbg_vmap(tail(r), rt_p, nm, fn_, fx, pv);
            cons(vec![nm, pv, fx.get("res"), reverse(fx.get("ltypes")), head(r)], mc1)
        }
    }
}

/// Add one reference to each of names in the count map m.
pub fn xa_be_wasm_ns_bump(names: Val, m: Val) -> Val {
    if names.is_none() {
        m
    } else {
        let c = m.get(head(names));
        xa_be_wasm_ns_bump(tail(names), map_put(m, head(names), (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
    }
}

/// --wasm-no-simd use counts of a block's instructions, threading (all references, v.store value references, names
/// defined by 128-bit v.load).
pub fn xa_be_wasm_ns_count_insts(insts: Val, i: Val, n: Val, c: Val) -> Val {
    if (i >= n) {
        c
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let d = head(xa_air_inst_dsts(ins));
        let v = (if (op == "v.store") { nth(3, args) } else { None });
        xa_be_wasm_ns_count_insts(insts, al_wrap((i + 1)), n, vec![
            xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(args, None), nth(0, c)),
            if al_eq(xa_air_v_op_tag(v), sym("var")) {
                xa_be_wasm_ns_bump(vec![nth(1, v)], nth(1, c))
            } else {
                nth(1, c)
            },
            if ((op == "v.load") && al_truthy(&(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d))))) {
                map_put(nth(2, c), xa_air_v_dst_name(d), true)
            } else {
                nth(2, c)
            }
        ])
    }
}

/// Use counts of all blocks, terminator operands included.
pub fn xa_be_wasm_ns_count(blks: Val, i: Val, n: Val, c: Val) -> Val {
    if (i >= n) {
        c
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(b);
        let c1 = xa_be_wasm_ns_count_insts(insts, 0, xa_air_v_ninsts(insts), c);
        let tm = xa_air_blk_term(b);
        xa_be_wasm_ns_count(blks, al_wrap((i + 1)), n, if tm.is_none() {
            c1
        } else {
            cons(xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(xa_air_term_args(tm), None), head(c1)), tail(c1))
        })
    }
}

/// Whether 128-bit value nm is scalarized: a v.load result whose every reference is a v.store value.
pub fn xa_be_wasm_ns_p(nm: Val, c: Val) -> Val {
    if (!nm.is_none()) {
        if al_truthy(&((nth(2, c)).get(nm))) {
            ((nth(0, c)).get(nm) == (nth(1, c)).get(nm))
        } else {
            None
        }
    } else {
        None
    }
}

/// Rewrite a scalarized v.load (v.store) into two i64 l.load (l.store) at off and off + 8, adding the offset in a
/// fresh i64 when it is not an immediate. Returns (insts-rev . valtbl).
pub fn xa_be_wasm_ns_split(ins: Val, nm: Val, bi: Val, i: Val, vt: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ld = (xa_air_inst_op(ins).to_string() == "v.load");
    let off = nth(2, args);
    let imm = al_eq(xa_air_v_op_tag(off), sym("imm-i"));
    let tmp = concat(nm.to_string(), concat("%o", concat(bi.to_string(), concat("_", i.to_string()))));
    let off8 = (if al_truthy(&(imm)) { vec![sym("imm-i"), (nth(1, off) + 8)] } else { vec![sym("var"), tmp] });
    let pre = if al_truthy(&(imm)) {
        acc
    } else {
        cons(
            xa_air_mk_inst(vec![vec![tmp, "i64"]], "l.add", vec![off, vec![sym("imm-i"), 8]], None, None, None),
            acc
        )
    };
    let lo = concat(nm.to_string(), "%lo");
    let hi = concat(nm.to_string(), "%hi");
    let ty = vec![sym("imm-type"), "i64"];
    let base = nth(1, args);
    let vt0 = (if al_truthy(&(imm)) { vt } else { xa_be_wasm_mput(tmp, vec![tmp, "i64", None], vt) });
    let vt1 = {
        let __th_1 = vt0;
        let __th_2 = xa_be_wasm_mput(lo, vec![lo, "i64", None], __th_1);
        xa_be_wasm_mput(hi, vec![hi, "i64", None], __th_2)
    };
    cons(
        if al_truthy(&(ld)) {
            cons(
                xa_air_mk_inst(vec![vec![hi, "i64"]], "l.load", vec![ty, base, off8], None, None, None),
                cons(xa_air_mk_inst(vec![vec![lo, "i64"]], "l.load", vec![ty, base, off], None, None, None), pre)
            )
        } else {
            cons(
                xa_air_mk_inst(None, "l.store", vec![ty, base, off8, vec![sym("var"), hi]], None, None, None),
                cons(
                    xa_air_mk_inst(None, "l.store", vec![ty, base, off, vec![sym("var"), lo]], None, None, None),
                    pre
                )
            )
        },
        vt1
    )
}

/// Scalarize one block's instructions. Returns (insts-rev . valtbl).
pub fn xa_be_wasm_ns_insts(insts: Val, i: Val, n: Val, bi: Val, c: Val, vt: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, vt)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let v = nth(3, xa_air_inst_args(ins));
        let nm = (if (op == "v.load") { xa_air_v_dst_name(head(xa_air_inst_dsts(ins))) } else { (if ((op == "v.store") && al_eq(xa_air_v_op_tag(v), sym("var"))) { nth(1, v) } else { None }) });
        let r = if al_truthy(&(xa_be_wasm_ns_p(nm, c))) {
            xa_be_wasm_ns_split(ins, nm, bi, i, vt, acc)
        } else {
            cons(cons(ins, acc), vt)
        };
        xa_be_wasm_ns_insts(insts, al_wrap((i + 1)), n, bi, c, tail(r), head(r))
    }
}

/// Scalarize every block. Returns (blocks-rev . valtbl).
pub fn xa_be_wasm_ns_blks(blks: Val, i: Val, n: Val, c: Val, vt: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, vt)
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(b);
        let r = xa_be_wasm_ns_insts(insts, 0, xa_air_v_ninsts(insts), i, c, vt, None);
        let b1 = xa_air_mk_blk(
            xa_air_blk_id(b),
            xa_air_blk_name(b),
            xa_air_blk_params(b),
            xa_air_list_to_vec(reverse(head(r))),
            xa_air_blk_term(b),
            xa_air_blk_attrs(b)
        );
        xa_be_wasm_ns_blks(blks, al_wrap((i + 1)), n, c, tail(r), cons(b1, acc))
    }
}

/// --wasm-no-simd: lower the 128-bit copies of the runtime (a v.load feeding only v.stores, as in the GC's object
/// moves) to scalar i64 loads and stores; any other vector code is left for the fail-closed pre-scan.
pub fn xa_be_wasm_nosimd_fn(fn_: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blks);
    let c = xa_be_wasm_ns_count(blks, 0, nb, vec![HashMap::new(), HashMap::new(), HashMap::new()]);
    if ((nth(2, c)).len() == 0) {
        fn_
    } else {
        let r = xa_be_wasm_ns_blks(blks, 0, nb, c, {
            let vt = xa_air_fn_valtbl(fn_);
            if vt.is_none() {
                HashMap::new()
            } else {
                vt
            }
        }, None);
        xa_air_mk_fn(
            xa_air_fn_name(fn_),
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            xa_air_fn_effects(fn_),
            xa_air_fn_caps(fn_),
            xa_air_list_to_vec(reverse(head(r))),
            tail(r),
            xa_air_fn_valord(fn_),
            xa_air_fn_blkidx(fn_),
            xa_air_fn_attrs(fn_)
        )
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

/// (ety lanes lane-bytes bytes) of a 16-byte AIR vector type, failing closed on any other type or width: wasm32
/// SIMD128 has only 128-bit vectors (256-bit AIR vectors are x86-64 AVX only).
pub fn xa_be_wasm_vinfo(vty: Val) -> Val {
    if (pairp(vty) && al_eq(head(vty), sym("vec")) && (nth(3, xa_be_a64_vec_info(vty)) == 16)) {
        xa_be_a64_vec_info(vty)
    } else {
        panic!("{}", concat("unsupported on wasm32: ", concat(format_sexp(vty), " is not a 128-bit vector type")));
    }
}

/// Declared AIR type of operand op (a vector variable's (vec T N) type).
pub fn xa_be_wasm_vop_ty(op: Val, fx: Val) -> Val {
    xa_air_v_op_type(op, fx.get("valtbl"))
}

/// Whether a lane element type is f32 or f64.
pub fn xa_be_wasm_vfl_p(ety: Val) -> Val {
    ((ety == "f32") || (ety == "f64"))
}

/// SIMD128 sub-opcode of a lane-wise binary AIR op on element type ety, or nil where the op needs an expansion
/// (float and i64 min/max, i8 multiply). Integer compares and min/max are signed.
pub fn xa_be_wasm_vbin_code(op: Val, ety: Val) -> Val {
    let k = (if (ety == "i8") { 0 } else { (if (ety == "i16") { 1 } else { (if (ety == "i32") { 2 } else { (if (ety == "i64") { 3 } else { (if (ety == "f32") { 4 } else { 5 }) }) }) }) });
    xa_be_wasm_str_case(
        op,
        "v.add"(nth(k, vec![110, 142, 174, 206, 228, 240])),
        "v.sub"(nth(k, vec![113, 145, 177, 209, 229, 241])),
        "v.mul"(nth(k, vec![None, 149, 181, 213, 230, 242])),
        "v.div"(nth(k, vec![None, None, None, None, 231, 243])),
        "v.cmpeq"(nth(k, vec![35, 45, 55, 214, 65, 71])),
        "v.cmpgt"(nth(k, vec![39, 49, 59, 217, 68, 74])),
        "v.min"(nth(k, vec![118, 150, 182, None, None, None])),
        "v.max"(nth(k, vec![120, 152, 184, None, None, None])),
        "v.and"(78),
        "v.or"(80),
        "v.xor"(81),
        else_(None)
    )
}

/// Push vector operands x then y and apply SIMD128 sub-opcode code. Returns (acc . mc).
pub fn xa_be_wasm_vpush2(x: Val, y: Val, code: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(x, 123, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(y, 123, None, fx, tail(r0), head(r0));
    cons(xa_obj_wasm_simd(code, head(r1)), tail(r1))
}

/// pmin/pmax sub-opcode for f32/f64 lanes, applied to (b, a): pmin(b, a) = (a < b) ? a : b and pmax(b, a) =
/// (a > b) ? a : b, exactly AIR float v.min/v.max (b on NaN or equal lanes, like minps/maxps with a as destination).
pub fn xa_be_wasm_vfmm_code(min_p: Val, ety: Val) -> Val {
    if (ety == "f32") {
        if al_truthy(&(min_p)) {
            234
        } else {
            235
        }
    } else if al_truthy(&(min_p)) {
        246
    } else {
        247
    }
}

/// i64x2 signed min/max: v128.bitselect(a, b, i64x2.gt_s(b, a)) for min, bitselect(a, b, gt_s(a, b)) for max.
pub fn xa_be_wasm_emit_v_i64mm(min_p: Val, a: Val, b: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(a, 123, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(b, 123, None, fx, tail(r0), head(r0));
    let r2 = if al_truthy(&(min_p)) {
        xa_be_wasm_vpush2(b, a, 217, fx, tail(r1), head(r1))
    } else {
        xa_be_wasm_vpush2(a, b, 217, fx, tail(r1), head(r1))
    };
    cons(xa_obj_wasm_simd(82, head(r2)), tail(r2))
}

/// i8x16 wrapping multiply: the even (low) bytes of the i16x8.extmul_low/high_i8x16_s products, by one shuffle.
pub fn xa_be_wasm_emit_v_i8mul(a: Val, b: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_vpush2(a, b, 156, fx, mc, acc);
    let r1 = xa_be_wasm_vpush2(a, b, 157, fx, tail(r0), head(r0));
    cons(
        xa_obj_wasm_simd_bytes(
            13,
            vec![0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30],
            head(r1)
        ),
        tail(r1)
    )
}

/// Push a lane-wise binary v.* op (add sub mul div min max and or xor cmpeq cmpgt) onto the Wasm stack, keeping
/// the exact AIR operand order of every float op so NaN payload selection matches the scalar -O1 code.
pub fn xa_be_wasm_push_vbin(ins: Val, op: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let a = nth(0, args);
    let b = nth(1, args);
    let ety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(a, fx)));
    let code = xa_be_wasm_vbin_code(op, ety);
    let mm = ((op == "v.min") || (op == "v.max"));
    if (!code.is_none()) {
        xa_be_wasm_vpush2(a, b, code, fx, mc, acc)
    } else if (al_truthy(&(mm)) && al_truthy(&(xa_be_wasm_vfl_p(ety)))) {
        xa_be_wasm_vpush2(b, a, xa_be_wasm_vfmm_code((op == "v.min"), ety), fx, mc, acc)
    } else if (al_truthy(&(mm)) && (ety == "i64")) {
        xa_be_wasm_emit_v_i64mm((op == "v.min"), a, b, fx, mc, acc)
    } else if ((op == "v.mul") && (ety == "i8")) {
        xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc)
    } else {
        panic!("{}", concat("unsupported on wasm32: ", concat(op, concat(" on ", ety))));
    }
}

/// Lower a lane-wise binary v.* op into its v128 destination.
pub fn xa_be_wasm_emit_vbin(ins: Val, op: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let r = xa_be_wasm_push_vbin(ins, op, fx, mc, acc);
    cons(xa_be_wasm_set(d0, 123, fx, head(r)), tail(r))
}

/// Push `v.sqrt` of `(vec f32 4)` (`f32x4.sqrt`, 227) or `(vec f64 2)` (`f64x2.sqrt`, 239) onto the Wasm stack.
pub fn xa_be_wasm_push_vsqrt(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let src = head(xa_air_inst_args(ins));
    let ety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)));
    let code = (if (ety == "f32") { 227 } else { (if (ety == "f64") { 239 } else { panic!("{}", concat("unsupported on wasm32: v.sqrt on ", ety)) }) });
    let r = xa_be_wasm_op(src, 123, None, fx, mc, acc);
    cons(xa_obj_wasm_simd(code, head(r)), tail(r))
}

/// Lower `v.sqrt` into its v128 destination, lane-wise IEEE-754 exactly like `l.fsqrt`.
pub fn xa_be_wasm_emit_vsqrt(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let r = xa_be_wasm_push_vsqrt(ins, fx, mc, acc);
    cons(xa_be_wasm_set(d0, 123, fx, head(r)), tail(r))
}

/// Push lane k of float vector op as an f64 (f32 lanes promoted exactly). Returns (acc . mc).
pub fn xa_be_wasm_vlane_f64(op: Val, ety: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_op(op, 123, None, fx, mc, acc);
    cons(
        if (ety == "f32") {
            cons(187, xa_obj_wasm_simd_lane(31, k, head(r)))
        } else {
            xa_obj_wasm_simd_lane(33, k, head(r))
        },
        tail(r)
    )
}

/// Push lane k of integer vector op as an i64, sign-extended from the lane width. Returns (acc . mc).
pub fn xa_be_wasm_vlane_i64(op: Val, ety: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_op(op, 123, None, fx, mc, acc);
    cons(
        xa_be_wasm_str_case(
            ety,
            "i8"(cons(172, xa_obj_wasm_simd_lane(21, k, head(r)))),
            "i16"(cons(172, xa_obj_wasm_simd_lane(24, k, head(r)))),
            "i32"(cons(172, xa_obj_wasm_simd_lane(27, k, head(r)))),
            else_(xa_obj_wasm_simd_lane(29, k, head(r)))
        ),
        tail(r)
    )
}

/// Prepend n lanes of the eb-byte little-endian two's-complement image of integer v (v128.const immediate bytes).
pub fn xa_be_wasm_vconst_rep(v: Val, eb: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_be_wasm_vconst_rep(v, eb, al_wrap((n - 1)), xa_obj_wasm_le(v, eb, acc))
    }
}

/// Lower v.broadcast: an integer immediate on integer lanes becomes v128.const (the low lane bits of the value), any
/// other source a splat (i64 sources wrapped to i32 for i8/i16/i32 lanes, which keeps the low lane bits exactly).
pub fn xa_be_wasm_emit_vbcast(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let has_ty = al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"));
    let src = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
    let d = head(xa_air_inst_dsts(ins));
    let vi = xa_be_wasm_vinfo((if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { xa_air_v_dst_type(d) }));
    let ety = nth(0, vi);
    let fl = xa_be_wasm_vfl_p(ety);
    let r = if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) && (!al_truthy(&(fl)))) {
        cons(
            xa_be_wasm_vconst_rep(xa_air_v_op_arg1(src), nth(2, vi), nth(1, vi), xa_obj_wasm_simd(12, acc)),
            mc
        )
    } else {
        {
            let r0 = xa_be_wasm_op(src, (if (ety == "f64") { 124 } else { (if (ety == "f32") { 125 } else { 126 }) }), None, fx, mc, acc);
            let a0 = (if (al_truthy(&(fl)) || (ety == "i64")) { head(r0) } else { cons(167, head(r0)) });
            cons(
                xa_obj_wasm_simd(
                    xa_be_wasm_str_case(ety, "i8"(15), "i16"(16), "i32"(17), "i64"(18), "f32"(19), else_(20)),
                    a0
                ),
                tail(r0)
            )
        }
    };
    cons(xa_be_wasm_set(xa_air_v_dst_name(d), 123, fx, head(r)), tail(r))
}

/// Lower v.extract of scalar lane k: integer lanes sign-extended into the i64 local (the canonical narrow form, as
/// AArch64 SMOV), float lanes into their f32/f64 local. Vector-part extraction needs a 256-bit source and fails closed.
pub fn xa_be_wasm_emit_vextract(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let rem = (if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) { tail(args) } else { args });
    let src = nth(0, rem);
    let k = xa_air_v_op_arg1(nth(1, rem));
    let d = head(xa_air_inst_dsts(ins));
    let vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx));
    let ety = nth(0, vi);
    let chk = if (pairp(xa_air_v_dst_type(d)) || (!numberp(k)) || (k < 0) || (k >= nth(1, vi))) {
        panic!("{}", concat("unsupported on wasm32: v.extract lane ", format_sexp(nth(1, rem))))
    } else {
        true
    };
    let r = if al_truthy(&(xa_be_wasm_vfl_p(ety))) {
        xa_be_wasm_op(src, 123, None, fx, mc, acc)
    } else {
        xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc)
    };
    let pr = (if (ety == "f32") { cons(125, xa_obj_wasm_simd_lane(31, k, head(r))) } else { (if (ety == "f64") { cons(124, xa_obj_wasm_simd_lane(33, k, head(r))) } else { cons(126, head(r)) }) });
    cons(xa_be_wasm_set(xa_air_v_dst_name(d), head(pr), fx, tail(pr)), tail(r))
}

/// Lower v.movemask: the lane sign bits in lane order (bit i from lane i, like pmovmskb / movmskps) through
/// i8x16/i16x8/i32x4/i64x2.bitmask, zero-extended to the i64 destination.
pub fn xa_be_wasm_emit_vmovemask(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let src = (if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) { nth(1, args) } else { head(args) });
    let ety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)));
    let code = (if (ety == "i8") { 100 } else { (if (ety == "i16") { 132 } else { (if ((ety == "i32") || (ety == "f32")) { 164 } else { 196 }) }) });
    let r = xa_be_wasm_op(src, 123, None, fx, mc, acc);
    cons(
        xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, cons(173, xa_obj_wasm_simd(code, head(r)))),
        tail(r)
    )
}

/// Lower v.widen of the low lanes to double width (the verified forms): i64x2.extend_low_i32x4_s for i32 -> i64 and
/// f64x2.promote_low_f32x4 for f32 -> f64.
pub fn xa_be_wasm_emit_vwiden(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let has_ty = al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"));
    let src = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
    let d = head(xa_air_inst_dsts(ins));
    let dety = nth(
        0,
        xa_be_wasm_vinfo((if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { xa_air_v_dst_type(d) }))
    );
    let sety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)));
    let code = (if ((dety == "i64") && (sety == "i32")) { 199 } else { (if ((dety == "f64") && (sety == "f32")) { 95 } else { panic!("{}", concat("unsupported on wasm32: v.widen ", concat(sety, concat(" -> ", dety)))) }) });
    let r = xa_be_wasm_op(src, 123, None, fx, mc, acc);
    cons(xa_be_wasm_set(xa_air_v_dst_name(d), 123, fx, xa_obj_wasm_simd(code, head(r))), tail(r))
}

/// Fold integer lanes k..n-1 of src into the i64 accumulator local tb with reduction rop (min/max select the lane
/// on lane < acc / lane > acc, as the AArch64 csel fold).
pub fn xa_be_wasm_vred_i(rop: Val, src: Val, ety: Val, k: Val, n: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (k >= n) {
        cons(acc, mc)
    } else {
        let tb = fx.get("tb");
        let tc = fx.get("tc");
        let r = xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc);
        let a1 = if ((rop == "min") || (rop == "max")) {
            xa_be_wasm_asm(
                head(r),
                lset(tc),
                lget(tc),
                lget(tb),
                lget(tc),
                lget(tb),
                op((if (rop == "min") { 83 } else { 85 })),
                select(),
                lset(tb)
            )
        } else {
            xa_be_wasm_asm(
                head(r),
                lget(tb),
                op(
                    xa_be_wasm_str_case(
                        rop,
                        "mul"(126),
                        "and"(131),
                        "or"(132),
                        "xor"(133),
                        "add"(124),
                        else_(panic!("{}", concat("unsupported on wasm32: v.reduce ", rop)))
                    )
                ),
                lset(tb)
            )
        };
        xa_be_wasm_vred_i(rop, src, ety, al_wrap((k + 1)), n, fx, tail(r), a1)
    }
}

/// Fold float lanes k..n-1 of src into the f64 accumulator local tf: add/mul in lane order, min/max keeping a NaN
/// accumulator, else taking a NaN lane, else the ordered min/max (the AArch64 kit's fold, bit for bit).
pub fn xa_be_wasm_vred_f(rop: Val, src: Val, ety: Val, k: Val, n: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (k >= n) {
        cons(acc, mc)
    } else {
        let tf = fx.get("tf");
        let tf2 = fx.get("tf2");
        let r = xa_be_wasm_vlane_f64(src, ety, k, fx, mc, acc);
        let a1 = if ((rop == "min") || (rop == "max")) {
            xa_be_wasm_asm(
                head(r),
                lset(tf2),
                lget(tf),
                lget(tf2),
                lget(tf),
                lget(tf),
                op(98),
                lget(tf),
                lget(tf2),
                op((if (rop == "min") { 101 } else { 102 })),
                op(114),
                select(),
                lset(tf)
            )
        } else {
            xa_be_wasm_asm(
                head(r),
                lset(tf2),
                lget(tf),
                lget(tf2),
                op(
                    xa_be_wasm_str_case(
                        rop,
                        "mul"(162),
                        "add"(160),
                        else_(panic!("{}", concat("unsupported on wasm32: v.reduce ", rop)))
                    )
                ),
                lset(tf)
            )
        };
        xa_be_wasm_vred_f(rop, src, ety, al_wrap((k + 1)), n, fx, tail(r), a1)
    }
}

/// Keep the reduction accumulator on the stack in lane order, including f32's wide intermediate.
pub fn xa_be_wasm_vred_stack(code: Val, src: Val, ety: Val, k: Val, n: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (k >= n) {
        cons(acc, mc)
    } else {
        let r = if al_truthy(&(xa_be_wasm_vfl_p(ety))) {
            xa_be_wasm_vlane_f64(src, ety, k, fx, mc, acc)
        } else {
            xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc)
        };
        xa_be_wasm_vred_stack(code, src, ety, al_wrap((k + 1)), n, fx, tail(r), (if (k == 0) { head(r) } else { cons(code, head(r)) }))
    }
}

/// Select a stack-fold instruction only where the scalar lane order and operand types stay unchanged.
pub fn xa_be_wasm_vred_stack_op(rop: Val, ety: Val) -> Val {
    if al_truthy(&(xa_be_wasm_vfl_p(ety))) {
        xa_be_wasm_str_case(rop, "add"(160), "mul"(162), else_(None))
    } else {
        xa_be_wasm_str_case(rop, "add"(124), "mul"(126), "and"(131), "or"(132), "xor"(133), else_(None))
    }
}

/// Lower v.reduce (add mul and or xor min max, default add) of all lanes in lane order: integer lanes in i64 then
/// wrapped to the lane width, float lanes in f64 with one final rounding for f32.
pub fn xa_be_wasm_emit_vreduce(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let has_rop = al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"));
    let rop = if al_truthy(&(has_rop)) {
        string_downcase(xa_air_v_op_arg1(head(args)).to_string())
    } else {
        "add"
    };
    let rem = (if al_truthy(&(has_rop)) { tail(args) } else { args });
    let src = (if al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")) { nth(1, rem) } else { head(rem) });
    let vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx));
    let ety = nth(0, vi);
    let d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let code = xa_be_wasm_vred_stack_op(rop, ety);
    if (!code.is_none()) {
        let r = xa_be_wasm_vred_stack(code, src, ety, 0, nth(1, vi), fx, mc, acc);
        let a = head(r);
        cons(
            (if (ety == "f32") { xa_be_wasm_set(d0, 125, fx, cons(182, a)) } else { (if (ety == "f64") { xa_be_wasm_set(d0, 124, fx, a) } else { xa_be_wasm_set(d0, 126, fx, xa_be_wasm_wrap(ety, a)) }) }),
            tail(r)
        )
    } else if al_truthy(&(xa_be_wasm_vfl_p(ety))) {
        let tf = fx.get("tf");
        let r0 = xa_be_wasm_vlane_f64(src, ety, 0, fx, mc, acc);
        let r1 = xa_be_wasm_vred_f(rop, src, ety, 1, nth(1, vi), fx, tail(r0), xa_obj_wasm_local_set(tf, head(r0)));
        let a2 = xa_obj_wasm_local_get(tf, head(r1));
        cons(
            if (ety == "f32") {
                xa_be_wasm_set(d0, 125, fx, cons(182, a2))
            } else {
                xa_be_wasm_set(d0, 124, fx, a2)
            },
            tail(r1)
        )
    } else {
        let tb = fx.get("tb");
        let r0 = xa_be_wasm_vlane_i64(src, ety, 0, fx, mc, acc);
        let r1 = xa_be_wasm_vred_i(rop, src, ety, 1, nth(1, vi), fx, tail(r0), xa_obj_wasm_local_set(tb, head(r0)));
        cons(
            xa_be_wasm_set(d0, 126, fx, xa_be_wasm_wrap(ety, xa_obj_wasm_local_get(tb, head(r1)))),
            tail(r1)
        )
    }
}

/// SIMD128-lowered v.* ops beyond v.load / v.store / v.zeroupper (used by the fail-closed pre-scan).
pub fn xa_be_wasm_simd_op_p(op: Val) -> Val {
    (
        (op == "v.add") ||
        (
            (op == "v.sub") ||
            (
                (op == "v.mul") ||
                (
                    (op == "v.min") ||
                    (
                        (op == "v.max") ||
                        (
                            (op == "v.and") ||
                            (
                                (op == "v.or") ||
                                (
                                    (op == "v.xor") ||
                                    (
                                        (op == "v.cmpeq") ||
                                        (
                                            (op == "v.cmpgt") ||
                                            (
                                                (op == "v.fma") ||
                                                (
                                                    (op == "v.sdot") ||
                                                    (
                                                        (op == "v.broadcast") ||
                                                        (
                                                            (op == "v.extract") ||
                                                            (
                                                                (op == "v.movemask") ||
                                                                (
                                                                    (op == "v.widen") ||
                                                                    (
                                                                        (op == "v.reduce") ||
                                                                        ((op == "v.div") || ((op == "v.sqrt") || ((op == "v.f16.widen") || (op == "v.f16.narrow"))))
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

/// Whether op is a v.* vector op (the fail-closed pre-scan width-checks every one of them).
pub fn xa_be_wasm_vop_p(op: Val) -> Val {
    (
        stringp(op) &&
        (
            (op.len() > 2) &&
            ((&op[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "v.")
        )
    )
}

/// Whether vector type ty is a 16-byte (vec T N), the only width SIMD128 holds in one v128.
pub fn xa_be_wasm_v128_ty_p(ty: Val) -> Val {
    (pairp(ty) && (al_eq(head(ty), sym("vec")) && (nth(3, xa_be_a64_vec_info(ty)) == 16)))
}

/// Whether any vector type among the dsts types is not 16 bytes wide.
pub fn xa_be_wasm_v_wide_dsts_p(dsts: Val) -> Val {
    if dsts.is_none() {
        None
    } else if al_truthy(&(xa_be_wasm_v_wide_ty_p(xa_air_v_dst_type(head(dsts))))) {
        true
    } else {
        xa_be_wasm_v_wide_dsts_p(tail(dsts))
    }
}

/// Whether ty is a (vec T N) type that is not 16 bytes wide (scalar types are never wide).
pub fn xa_be_wasm_v_wide_ty_p(ty: Val) -> Val {
    (pairp(ty) && (al_eq(head(ty), sym("vec")) && (!al_truthy(&(xa_be_wasm_v128_ty_p(ty))))))
}

/// Whether v.* op names a vector type SIMD128 cannot hold: a v.load / v.store whose leading imm-type is not a 16-byte
/// vector, any other v.* op whose leading imm-type or result is a vector of another width (every vector operand is
/// some v.* op's result, so checking all of them covers every operand too).
pub fn xa_be_wasm_v_wide_p(op: Val, args: Val, dsts: Val) -> Val {
    let a0 = (if pairp(args) { head(args) } else { None });
    let ty = (if al_eq(xa_air_v_op_tag(a0), sym("imm-type")) { xa_air_v_op_arg1(a0) } else { None });
    if ((op == "v.load") || (op == "v.store")) {
        (!al_truthy(&(xa_be_wasm_v128_ty_p(ty))))
    } else if al_truthy(&(xa_be_wasm_v_wide_ty_p(ty))) {
        true
    } else {
        xa_be_wasm_v_wide_dsts_p(dsts)
    }
}

