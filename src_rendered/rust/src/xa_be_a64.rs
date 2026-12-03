// [Alien pure view (rust) | 598 fns, 0 structs | 6 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Backend AArch64 type aliases (Wave 1+2 parameterized containers).
pub type XaBeA64StrList = Vec<String>;

pub type XaBeA64I64List = Vec<i64>;

pub type XaBeA64I64Pair = (i64, i64);

pub type XaBeA64SlotMap = HashMap<i64, i64>;

pub type XaBeA64RegOffList = Vec<(String, i64)>;

pub type XaBeA64RegPairList = Vec<(i64, i64)>;

pub type XaBeA64Alist<K, V> = Vec<(K, V)>;

/// Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
/// ([-2^60, 2^60 - 1]) so immediate constants avoid heap bigint boxing.
pub fn xa_be_a64_fixnum_fits(n: Val) -> Val {
    ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

/// Check whether a signed integer fits in signed 32-bit range ([-2^31, 2^31 - 1]).
pub fn xa_be_a64_i32_fits(n: Val) -> Val {
    ((n >= -2147483648) && (n <= 2147483647))
}

/// Round a non-negative integer up to the next multiple of `align` (used for
/// 16B stack frames, 64KiB ELF segments, and static data object alignment).
pub fn xa_be_a64_align_up(n: i64, align: i64) -> i64 {
    if ((align <= 1) || (n <= 0)) {
        if (n < 0) {
            0
        } else {
            n
        }
    } else {
        let rem = al_mod(n, align);
        if (rem == 0) {
            n
        } else {
            (n + (align - rem))
        }
    }
}

/// Return the larger of two fixnums; used to compute peak frame staging slots.
pub fn xa_be_a64_max2(a: i64, b: i64) -> i64 {
    if (a >= b) {
        a
    } else {
        b
    }
}

/// Structural list membership predicate used for forbidden-register filtering and selftests.
pub fn xa_be_a64_in_list_p<A>(x: A, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_be_a64_in_list_p(x, tail(xs))
    }
}

/// Tail-recursive helper concatenating diagnostic entries with "; " separators.
pub fn xa_be_a64_join_errs_loop(errs: Val, acc: Val) -> Val {
    if errs.is_none() {
        acc
    } else if pairp(errs) {
        let s = (if stringp(head(errs)) { head(errs) } else { format_sexp(head(errs)) });
        xa_be_a64_join_errs_loop(tail(errs), (if (acc == "") { s } else { xa_cat3(acc, "; ", s) }))
    } else {
        if stringp(errs) {
            errs
        } else {
            format_sexp(errs)
        }
    }
}

/// Format a list of verifier or IR-checker error values into a single message string.
pub fn xa_be_a64_join_errs(errs: Val) -> Val {
    xa_be_a64_join_errs_loop(errs, "")
}

/// Decode an ASCII hex character ('0'-'9', 'a'-'f', 'A'-'F') to 0..15, or -1.
pub fn xa_be_a64_hex_digit(cc: i64) -> i64 {
    if ((cc >= 48) && (cc <= 57)) {
        al_wrap((cc - 48))
    } else if ((cc >= 97) && (cc <= 102)) {
        al_wrap((10 + al_wrap((cc - 97))))
    } else if ((cc >= 65) && (cc <= 70)) {
        al_wrap((10 + al_wrap((cc - 65))))
    } else {
        -1
    }
}

/// Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
pub fn xa_be_a64_parse_hex_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let d = xa_be_a64_hex_digit(al_at(s, i));
        if (d < 0) {
            acc
        } else {
            xa_be_a64_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))
        }
    }
}

/// Reinterpret an unsigned 64-bit value above INT64_MAX as a signed two's-complement i64.
pub fn xa_be_a64_u64_to_i64(u: Val) -> Val {
    if (u > 9223372036854775807) {
        (u - bigint("18446744073709551616"))
    } else {
        u
    }
}

/// Parse a "0x..." float bit-pattern literal into a signed 64-bit integer.
pub fn xa_be_a64_parse_hex_i64(s: Val) -> Val {
    xa_be_a64_u64_to_i64(xa_be_a64_parse_hex_loop(s, 2, s.len(), 0))
}

/// Map symbolic IEEE-754 special literals (+inf, -inf, nan) to their signed 64-bit encodings.
pub fn xa_be_a64_float_special_bits(s: Val) -> Val {
    let low = string_downcase(s);
    if ((low == "inf") || (low == "+inf")) {
        9218868437227405312
    } else if (low == "-inf") {
        -4503599627370496
    } else if (low == "nan") {
        9221120237041090560
    } else {
        None
    }
}

/// Push vector elements in reverse index order onto the quote-normalizer work stack.
pub fn xa_be_a64_norm_qval_push_vec(v: Val, i: Val, n: Val, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        xa_be_a64_norm_qval_push_vec(v, al_wrap((i - 1)), n, cons(vec![sym("eval"), al_vec_ref(v, i)], stk))
    }
}

/// Convert a compile-time map literal into an association list for quote initialization.
pub fn xa_be_a64_norm_qval_map_alist<Tk, Tv>(ks: Vec<Tk>, m: HashMap<Tk, Tv>, acc: XaBeA64Alist<Tk, Tv>) -> XaBeA64Alist<Tk, Tv> {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        xa_be_a64_norm_qval_map_alist(tail(ks), m, cons(cons(k, m.get(k)), acc))
    }
}

/// Iterative stack machine rewriting nested vectors and maps in quoted AIR data
/// into tagged __xa_vec_lit / __xa_map_lit lists for module quote interning.
pub fn xa_be_a64_norm_qval_loop(stk: Val, valstk: Val) -> Val {
    if stk.is_none() {
        if pairp(valstk) {
            head(valstk)
        } else {
            None
        }
    } else {
        let cmd = head(stk);
        let rem = tail(stk);
        let tag = head(cmd);
        if al_eq(tag, sym("eval")) {
            let x = nth(1, cmd);
            if mapp(x) {
                let alist = xa_be_a64_norm_qval_map_alist(map_keys(x), x, None);
                xa_be_a64_norm_qval_loop(cons(vec![sym("eval"), alist], cons(vec![sym("mkmap")], rem)), valstk)
            } else if vecp(x) {
                let n = x.len();
                xa_be_a64_norm_qval_loop(xa_be_a64_norm_qval_push_vec(x, al_wrap((n - 1)), n, cons(vec![sym("mkvec"), n], rem)), valstk)
            } else if pairp(x) {
                xa_be_a64_norm_qval_loop(cons(vec![sym("eval"), head(x)], cons(vec![sym("eval"), tail(x)], cons(vec![sym("mkcons")], rem))), valstk)
            } else {
                xa_be_a64_norm_qval_loop(rem, cons(x, valstk))
            }
        } else if al_eq(tag, sym("mkcons")) {
            let d = head(valstk);
            let a = head(tail(valstk));
            xa_be_a64_norm_qval_loop(rem, cons(cons(a, d), tail(tail(valstk))))
        } else if al_eq(tag, sym("mkmap")) {
            xa_be_a64_norm_qval_loop(rem, cons(cons(sym("__xa_map_lit"), head(valstk)), tail(valstk)))
        } else if al_eq(tag, sym("mkvec")) {
            xa_be_a64_norm_qval_take(nth(1, cmd), rem, valstk, None)
        } else {
            xa_be_a64_norm_qval_loop(rem, valstk)
        }
    }
}

/// Pop k normalized elements from the value stack and wrap them in a __xa_vec_lit list.
pub fn xa_be_a64_norm_qval_take(k: Val, rem: Val, valstk: Val, acc: Val) -> Val {
    if (k <= 0) {
        xa_be_a64_norm_qval_loop(rem, cons(cons(sym("__xa_vec_lit"), acc), valstk))
    } else {
        xa_be_a64_norm_qval_take(al_wrap((k - 1)), rem, tail(valstk), cons(head(valstk), acc))
    }
}

/// Normalize a quoted constant datum so xa-cmod-add-quote and init-qval can serialize it.
pub fn xa_be_a64_norm_qval(x: Val) -> Val {
    xa_be_a64_norm_qval_loop(vec![vec![sym("eval"), x]], None)
}

/// Resolve an AIR function name to its AArch64 code label, defaulting to "xfn_<name>".
pub fn xa_be_a64_fn_lbl(fname: Val, fn_lbl_map: Val) -> Val {
    let h = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
    if h.is_none() {
        concat("xfn_", fname)
    } else {
        nth(0, h)
    }
}

/// Resolve a function or __xa_b_ builtin name to its static closure label, keeping
/// builtin closures protected from user function-map overrides.
pub fn xa_be_a64_clo_lbl(fname: Val, fn_lbl_map: Val) -> Val {
    if ((fname.len() >= 7) && ((&fname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
        let bi = xa_builtin_info((&fname[7..fname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if (!bi.is_none()) {
            nth(2, bi)
        } else {
            None
        }
    } else {
        let h = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
        if (!h.is_none()) {
            nth(1, h)
        } else {
            let bi = xa_builtin_info(fname);
            if (!bi.is_none()) {
                nth(2, bi)
            } else {
                concat("xclo_", fname)
            }
        }
    }
}

/// Look up a compiled function's declared fixed arity in the label map, or -1.
pub fn xa_be_a64_fn_arity(fname: Val, fn_lbl_map: Val) -> Val {
    let h = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
    if h.is_none() {
        -1
    } else {
        nth(2, h)
    }
}

/// Tail-recursively copy elements of a vector into a list.
pub fn xa_be_a64_vec_to_list_loop<A>(v: Vec<A>, i: i64, n: i64, acc: Vec<A>) -> Vec<A> {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_a64_vec_to_list_loop(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))
    }
}

/// Convert a vector datum into a list (passing lists through unchanged) for data emission.
pub fn xa_be_a64_vec_to_list(v: Val) -> Val {
    if vecp(v) {
        xa_be_a64_vec_to_list_loop(v, 0, v.len(), None)
    } else {
        v
    }
}

/// Map AArch64 (and x86-alias) condition code strings or 4-bit integers to ARMv8 cond nibble 0..15.
pub fn xa_be_a64_cc_code(cc: Val) -> Val {
    if ((cc == "eq") || (cc == "e")) {
        0
    } else if (cc == "ne") {
        1
    } else if ((cc == "cs") || (cc == "hs") || (cc == "ae")) {
        2
    } else if ((cc == "cc") || (cc == "lo") || (cc == "b")) {
        3
    } else if ((cc == "mi") || (cc == "s")) {
        4
    } else if ((cc == "pl") || (cc == "ns")) {
        5
    } else if ((cc == "vs") || (cc == "o")) {
        6
    } else if ((cc == "vc") || (cc == "no")) {
        7
    } else if ((cc == "hi") || (cc == "a")) {
        8
    } else if ((cc == "ls") || (cc == "be")) {
        9
    } else if (cc == "ge") {
        10
    } else if ((cc == "lt") || (cc == "l")) {
        11
    } else if ((cc == "gt") || (cc == "g")) {
        12
    } else if (cc == "le") {
        13
    } else if (cc == "al") {
        14
    } else if (cc == "nv") {
        15
    } else if numberp(cc) {
        (cc & 15)
    } else {
        panic!("{}", concat("Unknown AArch64 cond: ", cc.to_string()));
    }
}

/// Return the inverted ARMv8 condition mnemonic (used for fallthrough branches and far-branch widening).
pub fn xa_be_a64_invert_cc(cc: Val) -> Val {
    match xa_be_a64_cc_code(cc) {
        0 => {
            "ne"
        }
        1 => {
            "eq"
        }
        2 => {
            "cc"
        }
        3 => {
            "cs"
        }
        4 => {
            "pl"
        }
        5 => {
            "mi"
        }
        6 => {
            "vc"
        }
        7 => {
            "vs"
        }
        8 => {
            "ls"
        }
        9 => {
            "hi"
        }
        10 => {
            "lt"
        }
        11 => {
            "ge"
        }
        12 => {
            "le"
        }
        13 => {
            "gt"
        }
        14 => {
            "nv"
        }
        15 => {
            "al"
        }
        _ => {
            "ne"
        }
    }
}

/// Validate that a hardware register index is an integer in 0..31 before bit-packing.
pub fn xa_be_a64_chk_reg31(r: Val, what: Val) -> Val {
    if (numberp(r) && (!f64p(r)) && al_truthy(xa_be_a64_fixnum_fits(r)) && (r >= 0) && (r <= 31)) {
        r
    } else {
        panic!("{}", concat("Invalid AArch64 register for ", concat(what, concat(": ", r.to_string()))));
    }
}

/// Bounds-check an unsigned immediate field against [0, max] during instruction encoding.
pub fn xa_be_a64_chk_u(v: Val, max_2: Val, what: Val) -> Val {
    if (numberp(v) && (v >= 0) && (v <= max_2)) {
        v
    } else {
        panic!("{}", concat("Invalid AArch64 ", concat(what, concat(": ", v.to_string()))));
    }
}

/// Bounds-check a signed immediate field against [lo, hi] during instruction encoding.
pub fn xa_be_a64_chk_s(v: Val, lo: Val, hi: Val, what: Val) -> Val {
    if (numberp(v) && (v >= lo) && (v <= hi)) {
        v
    } else {
        panic!("{}", concat("Invalid AArch64 ", concat(what, concat(": ", v.to_string()))));
    }
}

/// Mask an encoded AArch64 instruction word to 32 unsigned bits.
pub fn xa_be_a64_u32(w: Val) -> Val {
    (w & 4294967295)
}

/// Encode a 64-bit move-wide instruction (MOVZ/MOVK/MOVN) with imm16 and 16-bit lane shift hw (0..3).
pub fn xa_be_a64_movw_word(base: Val, rd: Val, imm16: Val, hw: Val) -> Val {
    xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_u(hw, 3, "movw hw") << 21)) | (al_wrap((xa_be_a64_chk_u(imm16, 65535, "movw imm16") << 5)) | xa_be_a64_chk_reg31(rd, "movw rd")))))
}

/// Encode a standard 3-register ARMv8 data-processing/FP instruction word (rd, rn, rm).
pub fn xa_be_a64_dproc2_word(base: Val, rd: Val, rn: Val, rm: Val) -> Val {
    xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_reg31(rm, "rm") << 16)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd")))))
}

/// Encode a 4-register ARMv8 multiply-accumulate instruction word (MADD/MSUB/FMADD: rd, rn, rm, ra).
pub fn xa_be_a64_dproc3_word(base: Val, rd: Val, rn: Val, rm: Val, ra: Val) -> Val {
    xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_reg31(rm, "rm") << 16)) | (al_wrap((xa_be_a64_chk_reg31(ra, "ra") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd"))))))
}

/// Encode an ARMv8 12-bit unsigned immediate ALU/load-store word (rd, rn, imm12).
pub fn xa_be_a64_imm12_word(base: Val, rd: Val, rn: Val, imm12: Val) -> Val {
    xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_u(imm12, 4095, "imm12") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd")))))
}

/// Encode an ARMv8 logical-immediate or bitfield instruction word (N, immr, imms, rn, rd).
pub fn xa_be_a64_bitm_word(base: Val, rd: Val, rn: Val, n: Val, immr: Val, imms: Val) -> Val {
    xa_be_a64_u32((base | (al_wrap(((n & 1) << 22)) | (al_wrap((xa_be_a64_chk_u(immr, 63, "immr") << 16)) | (al_wrap((xa_be_a64_chk_u(imms, 63, "imms") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd")))))))
}

/// Encode an ARMv8 unscaled load/store (LDUR*/STUR*) with 9-bit signed byte offset [-256, 255].
pub fn xa_be_a64_ldst_unscaled_word(base: Val, rt: Val, rn: Val, simm9: Val) -> Val {
    let s = xa_be_a64_chk_s(simm9, -256, 255, "simm9");
    xa_be_a64_u32((base | (al_wrap(((s & 511) << 12)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rt, "rt")))))
}

/// Encode an ARMv8 register-offset load/store `[Xn, Xm, LSL #scale]` with S-bit scaling toggle (0 or 1, else raises).
pub fn xa_be_a64_ldst_reg_word(base: Val, rt: Val, rn: Val, rm: Val, sbit: Val) -> Val {
    xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_reg31(rm, "rm") << 16)) | (al_wrap((xa_be_a64_chk_u(sbit, 1, "ldst-reg S bit") << 12)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rt, "rt"))))))
}

/// Encode an ARMv8 unsigned scaled-offset load/store (LDR*/STR*), verifying alignment and imm12 range.
pub fn xa_be_a64_ldst_scaled_word(base: Val, rt: Val, rn: Val, off: Val, scale: Val) -> Val {
    let u = xa_be_a64_chk_u(off, (4095 * scale), "scaled offset");
    let rem = al_mod(u, scale);
    if (!(rem == 0)) {
        panic!("{}", concat("Unaligned scaled offset: ", off.to_string()));
    } else {
        xa_be_a64_imm12_word(base, rt, rn, al_div(u, scale))
    }
}

/// Encode an ARMv8 64-bit register-pair load/store (STP/LDP pre, post, or signed offset) with simm7.
pub fn xa_be_a64_pair_word(base: Val, rt1: Val, rt2: Val, rn: Val, simm7: Val) -> Val {
    let s = xa_be_a64_chk_s(simm7, -64, 63, "pair simm7");
    xa_be_a64_u32((base | (al_wrap(((s & 127) << 15)) | (al_wrap((xa_be_a64_chk_reg31(rt2, "rt2") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rt1, "rt1"))))))
}

/// NEON (AdvSIMD) integer arrangement bits Q<<30 | size<<22 for `b8 b16 h4 h8 s2 s4 d2`; `d2-ok` is nil for the
/// ops that reserve 64-bit lanes (MUL, MLA). Raises on any other arrangement.
pub fn xa_be_a64_v_arr_bits(arr: Val, d2_ok: Val) -> Val {
    let __xar_case_k = arr;
    if __xar_case_k == sym("b8") {
        0
    } else if __xar_case_k == sym("b16") {
        1073741824
    } else if __xar_case_k == sym("h4") {
        4194304
    } else if __xar_case_k == sym("h8") {
        1077936128
    } else if __xar_case_k == sym("s2") {
        8388608
    } else if __xar_case_k == sym("s4") {
        1082130432
    } else if __xar_case_k == sym("d2") {
        if al_truthy(d2_ok) {
            1086324736
        } else {
            panic!("{}", "Invalid AArch64 NEON arrangement d2 for this op");
        }
    } else {
        panic!("{}", concat("Invalid AArch64 NEON arrangement: ", arr.to_string()));
    }
}

/// NEON floating-point arrangement bits Q<<30 | sz<<22 for `s2 s4 d2` (bit 23 belongs to the FP opcode).
pub fn xa_be_a64_v_fp_arr_bits(arr: Val) -> Val {
    let __xar_case_k = arr;
    if __xar_case_k == sym("s2") {
        0
    } else if __xar_case_k == sym("s4") {
        1073741824
    } else if __xar_case_k == sym("d2") {
        1077936128
    } else {
        panic!("{}", concat("Invalid AArch64 NEON FP arrangement: ", arr.to_string()));
    }
}

/// Element width in bits of a NEON arrangement symbol.
pub fn xa_be_a64_v_arr_ebits(arr: Val) -> Val {
    let __xar_case_k = arr;
    if __xar_case_k == sym("b8") || __xar_case_k == sym("b16") {
        8
    } else if __xar_case_k == sym("h4") || __xar_case_k == sym("h8") {
        16
    } else if __xar_case_k == sym("s2") || __xar_case_k == sym("s4") {
        32
    } else if __xar_case_k == sym("d2") {
        64
    } else {
        panic!("{}", concat("Invalid AArch64 NEON arrangement: ", arr.to_string()));
    }
}

/// NEON across-lanes (ADDV/SMINV/SMAXV) arrangement bits: as xa-be-a64-v-arr-bits minus the reserved s2 and d2.
pub fn xa_be_a64_v_across_bits(arr: Val) -> Val {
    if al_eq(arr, sym("s2")) {
        panic!("{}", "Invalid AArch64 NEON across-lanes arrangement s2");
    } else {
        xa_be_a64_v_arr_bits(arr, None)
    }
}

/// Encode a NEON shift-by-immediate (USHR/USRA): immh:immb = 2*esize - shift for a shift of 1..esize bits; only
/// the Q bit of the arrangement is used (immh carries the element size).
pub fn xa_be_a64_v_shr_word(base: Val, arr: Val, rd: Val, rn: Val, sh: Val) -> Val {
    let eb = xa_be_a64_v_arr_ebits(arr);
    let s = xa_be_a64_chk_s(sh, 1, eb, "NEON shift");
    let qbit = (xa_be_a64_v_arr_bits(arr, true) & 1073741824);
    xa_be_a64_dproc2_word(((base | qbit) | al_wrap((al_wrap((al_wrap((2 * eb)) - s)) << 16))), rd, rn, 0)
}

/// imm5 field of a NEON element copy (DUP/UMOV/SMOV): index << (log2(bytes) + 1) | 1 << log2(bytes), the index
/// ranging over one 128-bit register.
pub fn xa_be_a64_v_imm5(ebits: Val, idx: Val) -> Val {
    let lg = {
    match ebits {
        8 => {
            0
        }
        16 => {
            1
        }
        32 => {
            2
        }
        64 => {
            3
        }
        _ => {
            panic!("{}", "Invalid AArch64 NEON element width");
        }
    }
};
    (al_wrap((xa_be_a64_chk_u(idx, al_wrap(((16 >> (lg & 63)) - 1)), "NEON lane index") << (al_wrap((lg + 1)) & 63))) | al_wrap((1 << (lg & 63))))
}

/// Encode a NEON element copy word: base | imm5<<16 | Rn<<5 | Rd (imm5 occupies the 3-register Rm field).
pub fn xa_be_a64_v_copy_word(base: Val, ebits: Val, rd: Val, rn: Val, idx: Val) -> Val {
    xa_be_a64_dproc2_word(base, rd, rn, xa_be_a64_v_imm5(ebits, idx))
}

/// Look up a label's resolved virtual address in the assembler symbol table, enforcing code-label checks.
pub fn xa_be_a64_lookup_lbl(name: Val, lbls: Val, code_p: Val) -> Val {
    let info = (if lbls.is_none() { None } else { lbls.get(name) });
    if info.is_none() {
        panic!("{}", concat("Unknown AArch64 label: ", name.to_string()));
    } else if pairp(info) {
        if (al_truthy(code_p) && tail(info).is_none()) {
            panic!("{}", concat("AArch64 code label required: ", name.to_string()));
        } else {
            head(info)
        }
    } else {
        info
    }
}

/// Encode a 2-instruction `ADRP rd, page; ADD rd, rd, #pageoff` PC-relative address sequence (±4 GiB).
pub fn xa_be_a64_adrp_words_addr(rd: Val, tgt_vaddr: Val, pc_vaddr: Val) -> Val {
    let pc_page = (pc_vaddr >> 12);
    let tgt_page = (tgt_vaddr >> 12);
    let imm21 = (tgt_page - pc_page);
    let _chk = xa_be_a64_chk_s(imm21, -1048576, 1048575, "adrp imm21");
    let immlo = (imm21 & 3);
    let immhi = ((imm21 >> 2) & 524287);
    let w0 = xa_be_a64_u32((2415919104 | (al_wrap((immlo << 29)) | (al_wrap((immhi << 5)) | xa_be_a64_chk_reg31(rd, "adrp rd")))));
    let __th_1 = (tgt_vaddr & 4095);
    let __th_2 = xa_be_a64_imm12_word(2432696320, rd, rd, __th_1);
    cons(w0, __th_2)
}

/// Resolve a label address and encode its 2-word ADRP+ADD sequence relative to pc-vaddr.
pub fn xa_be_a64_adrp_words(rd: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    xa_be_a64_adrp_words_addr(rd, xa_be_a64_lookup_lbl(lbl, lbls, None), pc_vaddr)
}

/// Encode an unconditional PC-relative branch (`B`/`BL`) from a 4-byte-aligned ±128 MiB byte delta.
pub fn xa_be_a64_branch_delta_word(base: Val, delta: Val, lbl: Val) -> Val {
    if ((delta >= -134217728) && (delta < 134217728) && ((delta & 3) == 0)) {
        xa_be_a64_u32((base | ((delta >> 2) & 67108863)))
    } else {
        panic!("{}", concat("AArch64 branch target out of ±128MiB range: ", lbl.to_string()));
    }
}

/// Resolve a code label and encode a PC-relative `B` or `BL` instruction word.
pub fn xa_be_a64_branch_word(base: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let tgt = xa_be_a64_lookup_lbl(lbl, lbls, true);
    xa_be_a64_branch_delta_word(base, (tgt - pc_vaddr), lbl)
}

/// Encode `B.<cond> label` within ARMv8's ±1 MiB signed imm19 branch range.
pub fn xa_be_a64_bcond_word(cc: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let tgt = xa_be_a64_lookup_lbl(lbl, lbls, true);
    let delta = (tgt - pc_vaddr);
    let code = xa_be_a64_cc_code(cc);
    if ((delta >= -1048576) && (delta < 1048576) && ((delta & 3) == 0)) {
        xa_be_a64_u32((1409286144 | (al_wrap((((delta >> 2) & 524287) << 5)) | code)))
    } else {
        panic!("{}", concat("AArch64 b.cond target out of ±1MiB range: ", lbl.to_string()));
    }
}

/// Encode a widened 8-byte conditional branch (`B.!cond +8; B label`, or `B label; NOP` for AL/NV)
/// to reach targets beyond ±1 MiB up to ±128 MiB.
pub fn xa_be_a64_bcond_far_words(cc: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let c = xa_be_a64_cc_code(cc);
    if (c >= 14) {
        cons(xa_be_a64_branch_word(335544320, lbl, pc_vaddr, lbls), 3573751839)
    } else {
        let inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(cc));
        let w0 = xa_be_a64_u32((1409286144 | (al_wrap((2 << 5)) | inv)));
        let w1 = xa_be_a64_branch_word(335544320, lbl, (pc_vaddr + 4), lbls);
        cons(w0, w1)
    }
}

/// Encode `CBZ`/`CBNZ Xt, label` within ARMv8's ±1 MiB signed imm19 range.
pub fn xa_be_a64_cbz_word(is_nz: Val, rt: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let tgt = xa_be_a64_lookup_lbl(lbl, lbls, true);
    let delta = (tgt - pc_vaddr);
    let base = (if al_truthy(is_nz) { 3036676096 } else { 3019898880 });
    let r = xa_be_a64_chk_reg31(rt, "cbz rt");
    if ((delta >= -1048576) && (delta < 1048576) && ((delta & 3) == 0)) {
        xa_be_a64_u32((base | (al_wrap((((delta >> 2) & 524287) << 5)) | r)))
    } else {
        panic!("{}", concat("AArch64 cbz/cbnz target out of ±1MiB range: ", lbl.to_string()));
    }
}

/// Encode a widened 8-byte `CB(N)Z Xt, +8; B label` branch for targets beyond ±1 MiB.
pub fn xa_be_a64_cbz_far_words(is_nz: Val, rt: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let inv_base = (if al_truthy(is_nz) { 3019898880 } else { 3036676096 });
    let r = xa_be_a64_chk_reg31(rt, "cbz rt");
    let w0 = xa_be_a64_u32((inv_base | (al_wrap((2 << 5)) | r)));
    let w1 = xa_be_a64_branch_word(335544320, lbl, (pc_vaddr + 4), lbls);
    cons(w0, w1)
}

/// Encode `TBZ`/`TBNZ Xt, #bit, label` within ARMv8's ±32 KiB signed imm14 range.
pub fn xa_be_a64_tbz_word(is_nz: Val, rt: Val, bit: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let tgt = xa_be_a64_lookup_lbl(lbl, lbls, true);
    let delta = (tgt - pc_vaddr);
    let base = (if al_truthy(is_nz) { 922746880 } else { 905969664 });
    let b = xa_be_a64_chk_u(bit, 63, "tbz bit");
    let b5 = (b >> 5);
    let b40 = (b & 31);
    let r = xa_be_a64_chk_reg31(rt, "tbz rt");
    if ((delta >= -32768) && (delta < 32768) && ((delta & 3) == 0)) {
        xa_be_a64_u32((base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((((delta >> 2) & 16383) << 5)) | r)))))
    } else {
        panic!("{}", concat("AArch64 tbz/tbnz target out of ±32KiB range: ", lbl.to_string()));
    }
}

/// Encode a widened 8-byte `TB(N)Z Xt, #bit, +8; B label` branch for targets beyond ±32 KiB.
pub fn xa_be_a64_tbz_far_words(is_nz: Val, rt: Val, bit: Val, lbl: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let inv_base = (if al_truthy(is_nz) { 905969664 } else { 922746880 });
    let b = xa_be_a64_chk_u(bit, 63, "tbz bit");
    let b5 = (b >> 5);
    let b40 = (b & 31);
    let r = xa_be_a64_chk_reg31(rt, "tbz rt");
    let w0 = xa_be_a64_u32((inv_base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((2 << 5)) | r)))));
    let w1 = xa_be_a64_branch_word(335544320, lbl, (pc_vaddr + 4), lbls);
    cons(w0, w1)
}

/// Assemble one symbolic AArch64 IR instruction into its 32-bit little-endian ARMv8-A machine word.
pub fn xa_be_a64_inst_word(ins: Val, pc_vaddr: Val, lbls: Val) -> Val {
    let op = head(ins);
    let args = tail(ins);
    let a1 = (if pairp(args) { head(args) } else { None });
    let r1 = (if pairp(args) { tail(args) } else { None });
    let a2 = (if pairp(r1) { head(r1) } else { None });
    let r2 = (if pairp(r1) { tail(r1) } else { None });
    let a3 = (if pairp(r2) { head(r2) } else { None });
    let r3 = (if pairp(r2) { tail(r2) } else { None });
    let a4 = (if pairp(r3) { head(r3) } else { None });
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") {
        xa_be_a64_movw_word(3531603968, a1, a2, a3)
    } else if __xar_case_k == sym("movk") {
        xa_be_a64_movw_word(4068474880, a1, a2, a3)
    } else if __xar_case_k == sym("movn") {
        xa_be_a64_movw_word(2457862144, a1, a2, a3)
    } else if __xar_case_k == sym("mov-rr") {
        if ((a1 == 31) || (a2 == 31)) {
            xa_be_a64_imm12_word(2432696320, a1, a2, 0)
        } else {
            xa_be_a64_dproc2_word(2852126720, a1, 31, a2)
        }
    } else if __xar_case_k == sym("add-r") {
        xa_be_a64_dproc2_word(2332033024, a1, a2, a3)
    } else if __xar_case_k == sym("adds-r") {
        xa_be_a64_dproc2_word(2868903936, a1, a2, a3)
    } else if __xar_case_k == sym("sub-r") {
        xa_be_a64_dproc2_word(3405774848, a1, a2, a3)
    } else if __xar_case_k == sym("subs-r") {
        xa_be_a64_dproc2_word(3942645760, a1, a2, a3)
    } else if __xar_case_k == sym("add-r-lsl") {
        xa_be_a64_u32((xa_be_a64_dproc2_word(2332033024, a1, a2, a3) | al_wrap((xa_be_a64_chk_u(a4, 63, "lsl") << 10))))
    } else if __xar_case_k == sym("sub-r-lsl") {
        xa_be_a64_u32((xa_be_a64_dproc2_word(3405774848, a1, a2, a3) | al_wrap((xa_be_a64_chk_u(a4, 63, "lsl") << 10))))
    } else if __xar_case_k == sym("add-ext") {
        xa_be_a64_dproc2_word(2334154752, a1, a2, a3)
    } else if __xar_case_k == sym("sub-ext") {
        xa_be_a64_dproc2_word(3407896576, a1, a2, a3)
    } else if __xar_case_k == sym("cmp-sp") {
        xa_be_a64_dproc2_word(3944767488, 31, a1, a2)
    } else if __xar_case_k == sym("add-i") {
        xa_be_a64_imm12_word(2432696320, a1, a2, a3)
    } else if __xar_case_k == sym("add-i12") {
        xa_be_a64_imm12_word(2436890624, a1, a2, a3)
    } else if __xar_case_k == sym("sub-i") {
        xa_be_a64_imm12_word(3506438144, a1, a2, a3)
    } else if __xar_case_k == sym("sub-i12") {
        xa_be_a64_imm12_word(3510632448, a1, a2, a3)
    } else if __xar_case_k == sym("adds-i") {
        xa_be_a64_imm12_word(2969567232, a1, a2, a3)
    } else if __xar_case_k == sym("subs-i") {
        xa_be_a64_imm12_word(4043309056, a1, a2, a3)
    } else if __xar_case_k == sym("cmp-r") {
        xa_be_a64_dproc2_word(3942645760, 31, a1, a2)
    } else if __xar_case_k == sym("cmp-i") {
        xa_be_a64_imm12_word(4043309056, 31, a1, a2)
    } else if __xar_case_k == sym("cmn-i") {
        xa_be_a64_imm12_word(2969567232, 31, a1, a2)
    } else if __xar_case_k == sym("cmp-r-asr63") {
        xa_be_a64_dproc2_word(3951098880, 31, a1, a2)
    } else if __xar_case_k == sym("and-r") {
        xa_be_a64_dproc2_word(2315255808, a1, a2, a3)
    } else if __xar_case_k == sym("orr-r") {
        xa_be_a64_dproc2_word(2852126720, a1, a2, a3)
    } else if __xar_case_k == sym("eor-r") {
        xa_be_a64_dproc2_word(3388997632, a1, a2, a3)
    } else if __xar_case_k == sym("orn-r") {
        xa_be_a64_dproc2_word(2854223872, a1, a2, a3)
    } else if __xar_case_k == sym("mvn-r") {
        xa_be_a64_dproc2_word(2854223872, a1, 31, a2)
    } else if __xar_case_k == sym("tst-r") {
        xa_be_a64_dproc2_word(3925868544, 31, a1, a2)
    } else if __xar_case_k == sym("neg-r") {
        xa_be_a64_dproc2_word(3405774848, a1, 31, a2)
    } else if __xar_case_k == sym("and-bm") {
        xa_be_a64_bitm_word(2449473536, a1, a2, 1, a3, a4)
    } else if __xar_case_k == sym("orr-bm") {
        xa_be_a64_bitm_word(2986344448, a1, a2, 1, a3, a4)
    } else if __xar_case_k == sym("eor-bm") {
        xa_be_a64_bitm_word(3523215360, a1, a2, 1, a3, a4)
    } else if __xar_case_k == sym("tst-bm") {
        xa_be_a64_bitm_word(4060086272, 31, a1, 1, a2, a3)
    } else if __xar_case_k == sym("and-bm0") {
        xa_be_a64_bitm_word(2449473536, a1, a2, 0, a3, a4)
    } else if __xar_case_k == sym("orr-bm0") {
        xa_be_a64_bitm_word(2986344448, a1, a2, 0, a3, a4)
    } else if __xar_case_k == sym("eor-bm0") {
        xa_be_a64_bitm_word(3523215360, a1, a2, 0, a3, a4)
    } else if __xar_case_k == sym("tst-bm0") {
        xa_be_a64_bitm_word(4060086272, 31, a1, 0, a2, a3)
    } else if __xar_case_k == sym("mul") {
        xa_be_a64_dproc2_word(2600500224, a1, a2, a3)
    } else if __xar_case_k == sym("madd") {
        xa_be_a64_dproc3_word(2600468480, a1, a2, a3, a4)
    } else if __xar_case_k == sym("msub") {
        xa_be_a64_dproc3_word(2600501248, a1, a2, a3, a4)
    } else if __xar_case_k == sym("smulh") {
        xa_be_a64_dproc2_word(2604694528, a1, a2, a3)
    } else if __xar_case_k == sym("umulh") {
        xa_be_a64_dproc2_word(2613083136, a1, a2, a3)
    } else if __xar_case_k == sym("sdiv") {
        xa_be_a64_dproc2_word(2596277248, a1, a2, a3)
    } else if __xar_case_k == sym("udiv") {
        xa_be_a64_dproc2_word(2596276224, a1, a2, a3)
    } else if __xar_case_k == sym("lslv") {
        xa_be_a64_dproc2_word(2596282368, a1, a2, a3)
    } else if __xar_case_k == sym("lsrv") {
        xa_be_a64_dproc2_word(2596283392, a1, a2, a3)
    } else if __xar_case_k == sym("asrv") {
        xa_be_a64_dproc2_word(2596284416, a1, a2, a3)
    } else if __xar_case_k == sym("rorv") {
        xa_be_a64_dproc2_word(2596285440, a1, a2, a3)
    } else if __xar_case_k == sym("rorv32") {
        xa_be_a64_dproc2_word(448801792, a1, a2, a3)
    } else if __xar_case_k == sym("ror-i32") {
        let sh = xa_be_a64_chk_u(a3, 31, "ror-i32");
        xa_be_a64_u32((327155712 | (al_wrap((xa_be_a64_chk_reg31(a2, "rn") << 16)) | (al_wrap((sh << 10)) | (al_wrap((a2 << 5)) | xa_be_a64_chk_reg31(a1, "rd"))))))
    } else if __xar_case_k == sym("ubfm") {
        xa_be_a64_bitm_word(3544186880, a1, a2, 1, a3, a4)
    } else if __xar_case_k == sym("sbfm") {
        xa_be_a64_bitm_word(2470445056, a1, a2, 1, a3, a4)
    } else if __xar_case_k == sym("clz") {
        xa_be_a64_dproc2_word(3670020096, a1, a2, 0)
    } else if __xar_case_k == sym("rbit") {
        xa_be_a64_dproc2_word(3670016000, a1, a2, 0)
    } else if __xar_case_k == sym("rev") {
        xa_be_a64_dproc2_word(3670019072, a1, a2, 0)
    } else if __xar_case_k == sym("rev32") {
        xa_be_a64_dproc2_word(1522534400, a1, a2, 0)
    } else if __xar_case_k == sym("csel") {
        xa_be_a64_u32((xa_be_a64_dproc2_word(2592079872, a1, a2, a3) | al_wrap((xa_be_a64_cc_code(a4) << 12))))
    } else if __xar_case_k == sym("cset") {
        let inv = (xa_be_a64_cc_code(a2) ^ 1);
        xa_be_a64_u32((xa_be_a64_dproc2_word(2592080896, a1, 31, 31) | al_wrap((inv << 12))))
    } else if __xar_case_k == sym("ldur-x") {
        xa_be_a64_ldst_unscaled_word(4164943872, a1, a2, a3)
    } else if __xar_case_k == sym("stur-x") {
        xa_be_a64_ldst_unscaled_word(4160749568, a1, a2, a3)
    } else if __xar_case_k == sym("ldur-w") {
        xa_be_a64_ldst_unscaled_word(3091202048, a1, a2, a3)
    } else if __xar_case_k == sym("stur-w") {
        xa_be_a64_ldst_unscaled_word(3087007744, a1, a2, a3)
    } else if __xar_case_k == sym("ldursw-x") {
        xa_be_a64_ldst_unscaled_word(3095396352, a1, a2, a3)
    } else if __xar_case_k == sym("ldur-h") {
        xa_be_a64_ldst_unscaled_word(2017460224, a1, a2, a3)
    } else if __xar_case_k == sym("stur-h") {
        xa_be_a64_ldst_unscaled_word(2013265920, a1, a2, a3)
    } else if __xar_case_k == sym("ldursh-x") {
        xa_be_a64_ldst_unscaled_word(2021654528, a1, a2, a3)
    } else if __xar_case_k == sym("ldur-b") {
        xa_be_a64_ldst_unscaled_word(943718400, a1, a2, a3)
    } else if __xar_case_k == sym("stur-b") {
        xa_be_a64_ldst_unscaled_word(939524096, a1, a2, a3)
    } else if __xar_case_k == sym("ldursb-x") {
        xa_be_a64_ldst_unscaled_word(947912704, a1, a2, a3)
    } else if __xar_case_k == sym("ldur-d") {
        xa_be_a64_ldst_unscaled_word(4232052736, a1, a2, a3)
    } else if __xar_case_k == sym("stur-d") {
        xa_be_a64_ldst_unscaled_word(4227858432, a1, a2, a3)
    } else if __xar_case_k == sym("ldur-s") {
        xa_be_a64_ldst_unscaled_word(3158310912, a1, a2, a3)
    } else if __xar_case_k == sym("stur-s") {
        xa_be_a64_ldst_unscaled_word(3154116608, a1, a2, a3)
    } else if __xar_case_k == sym("ldur-q") {
        xa_be_a64_ldst_unscaled_word(1019215872, a1, a2, a3)
    } else if __xar_case_k == sym("stur-q") {
        xa_be_a64_ldst_unscaled_word(1015021568, a1, a2, a3)
    } else if __xar_case_k == sym("ldr-x") {
        xa_be_a64_ldst_scaled_word(4181721088, a1, a2, a3, 8)
    } else if __xar_case_k == sym("str-x") {
        xa_be_a64_ldst_scaled_word(4177526784, a1, a2, a3, 8)
    } else if __xar_case_k == sym("ldr-w") {
        xa_be_a64_ldst_scaled_word(3107979264, a1, a2, a3, 4)
    } else if __xar_case_k == sym("str-w") {
        xa_be_a64_ldst_scaled_word(3103784960, a1, a2, a3, 4)
    } else if __xar_case_k == sym("ldrsw-x") {
        xa_be_a64_ldst_scaled_word(3112173568, a1, a2, a3, 4)
    } else if __xar_case_k == sym("ldr-h") {
        xa_be_a64_ldst_scaled_word(2034237440, a1, a2, a3, 2)
    } else if __xar_case_k == sym("str-h") {
        xa_be_a64_ldst_scaled_word(2030043136, a1, a2, a3, 2)
    } else if __xar_case_k == sym("ldrsh-x") {
        xa_be_a64_ldst_scaled_word(2038431744, a1, a2, a3, 2)
    } else if __xar_case_k == sym("ldr-b") {
        xa_be_a64_ldst_scaled_word(960495616, a1, a2, a3, 1)
    } else if __xar_case_k == sym("str-b") {
        xa_be_a64_ldst_scaled_word(956301312, a1, a2, a3, 1)
    } else if __xar_case_k == sym("ldrsb-x") {
        xa_be_a64_ldst_scaled_word(964689920, a1, a2, a3, 1)
    } else if __xar_case_k == sym("ldr-d") {
        xa_be_a64_ldst_scaled_word(4248829952, a1, a2, a3, 8)
    } else if __xar_case_k == sym("str-d") {
        xa_be_a64_ldst_scaled_word(4244635648, a1, a2, a3, 8)
    } else if __xar_case_k == sym("ldr-s") {
        xa_be_a64_ldst_scaled_word(3175088128, a1, a2, a3, 4)
    } else if __xar_case_k == sym("str-s") {
        xa_be_a64_ldst_scaled_word(3170893824, a1, a2, a3, 4)
    } else if __xar_case_k == sym("ldr-q") {
        xa_be_a64_ldst_scaled_word(1035993088, a1, a2, a3, 16)
    } else if __xar_case_k == sym("str-q") {
        xa_be_a64_ldst_scaled_word(1031798784, a1, a2, a3, 16)
    } else if __xar_case_k == sym("ldr-rx") {
        xa_be_a64_ldst_reg_word(4167067648, a1, a2, a3, a4)
    } else if __xar_case_k == sym("str-rx") {
        xa_be_a64_ldst_reg_word(4162873344, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldr-rw") {
        xa_be_a64_ldst_reg_word(3093325824, a1, a2, a3, a4)
    } else if __xar_case_k == sym("str-rw") {
        xa_be_a64_ldst_reg_word(3089131520, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldrsw-rx") {
        xa_be_a64_ldst_reg_word(3097520128, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldr-rh") {
        xa_be_a64_ldst_reg_word(2019584000, a1, a2, a3, a4)
    } else if __xar_case_k == sym("str-rh") {
        xa_be_a64_ldst_reg_word(2015389696, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldrsh-rx") {
        xa_be_a64_ldst_reg_word(2023778304, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldr-rb") {
        xa_be_a64_ldst_reg_word(945842176, a1, a2, a3, a4)
    } else if __xar_case_k == sym("str-rb") {
        xa_be_a64_ldst_reg_word(941647872, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldrsb-rx") {
        xa_be_a64_ldst_reg_word(950036480, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldr-rd") {
        xa_be_a64_ldst_reg_word(4234176512, a1, a2, a3, a4)
    } else if __xar_case_k == sym("str-rd") {
        xa_be_a64_ldst_reg_word(4229982208, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldr-rs") {
        xa_be_a64_ldst_reg_word(3160434688, a1, a2, a3, a4)
    } else if __xar_case_k == sym("str-rs") {
        xa_be_a64_ldst_reg_word(3156240384, a1, a2, a3, a4)
    } else if __xar_case_k == sym("stp-pre") {
        xa_be_a64_pair_word(2843738112, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldp-post") {
        xa_be_a64_pair_word(2831155200, a1, a2, a3, a4)
    } else if __xar_case_k == sym("stp-off") {
        xa_be_a64_pair_word(2835349504, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldp-off") {
        xa_be_a64_pair_word(2839543808, a1, a2, a3, a4)
    } else if __xar_case_k == sym("ldar-x") {
        xa_be_a64_dproc2_word(3370122240, a1, a2, 0)
    } else if __xar_case_k == sym("stlr-x") {
        xa_be_a64_dproc2_word(3365927936, a1, a2, 0)
    } else if __xar_case_k == sym("ldaxr-x") {
        xa_be_a64_dproc2_word(3361733632, a1, a2, 0)
    } else if __xar_case_k == sym("stlxr-x") {
        xa_be_a64_dproc2_word(3355507712, a2, a3, a1)
    } else if __xar_case_k == sym("ldar-w") {
        xa_be_a64_dproc2_word(2296380416, a1, a2, 0)
    } else if __xar_case_k == sym("stlr-w") {
        xa_be_a64_dproc2_word(2292186112, a1, a2, 0)
    } else if __xar_case_k == sym("ldaxr-w") {
        xa_be_a64_dproc2_word(2287991808, a1, a2, 0)
    } else if __xar_case_k == sym("stlxr-w") {
        xa_be_a64_dproc2_word(2281765888, a2, a3, a1)
    } else if __xar_case_k == sym("ldar-h") {
        xa_be_a64_dproc2_word(1222638592, a1, a2, 0)
    } else if __xar_case_k == sym("stlr-h") {
        xa_be_a64_dproc2_word(1218444288, a1, a2, 0)
    } else if __xar_case_k == sym("ldaxr-h") {
        xa_be_a64_dproc2_word(1214249984, a1, a2, 0)
    } else if __xar_case_k == sym("stlxr-h") {
        xa_be_a64_dproc2_word(1208024064, a2, a3, a1)
    } else if __xar_case_k == sym("ldar-b") {
        xa_be_a64_dproc2_word(148896768, a1, a2, 0)
    } else if __xar_case_k == sym("stlr-b") {
        xa_be_a64_dproc2_word(144702464, a1, a2, 0)
    } else if __xar_case_k == sym("ldaxr-b") {
        xa_be_a64_dproc2_word(140508160, a1, a2, 0)
    } else if __xar_case_k == sym("stlxr-b") {
        xa_be_a64_dproc2_word(134282240, a2, a3, a1)
    } else if __xar_case_k == sym("dmb-ish") {
        3573758911
    } else if __xar_case_k == sym("dsb-ish") {
        3573758879
    } else if __xar_case_k == sym("isb") {
        3573759967
    } else if __xar_case_k == sym("yield") {
        3573751871
    } else if __xar_case_k == sym("clrex") {
        3573759839
    } else if __xar_case_k == sym("b") {
        xa_be_a64_branch_word(335544320, a1, pc_vaddr, lbls)
    } else if __xar_case_k == sym("bl") {
        xa_be_a64_branch_word(2483027968, a1, pc_vaddr, lbls)
    } else if __xar_case_k == sym("bcond") {
        xa_be_a64_bcond_word(a1, a2, pc_vaddr, lbls)
    } else if __xar_case_k == sym("cbz") {
        xa_be_a64_cbz_word(None, a1, a2, pc_vaddr, lbls)
    } else if __xar_case_k == sym("cbnz") {
        xa_be_a64_cbz_word(true, a1, a2, pc_vaddr, lbls)
    } else if __xar_case_k == sym("tbz") {
        xa_be_a64_tbz_word(None, a1, a2, a3, pc_vaddr, lbls)
    } else if __xar_case_k == sym("tbnz") {
        xa_be_a64_tbz_word(true, a1, a2, a3, pc_vaddr, lbls)
    } else if __xar_case_k == sym("br") {
        xa_be_a64_dproc2_word(3592355840, 0, a1, 0)
    } else if __xar_case_k == sym("blr") {
        xa_be_a64_dproc2_word(3594452992, 0, a1, 0)
    } else if __xar_case_k == sym("ret") {
        3596551104
    } else if __xar_case_k == sym("svc") {
        xa_be_a64_u32((3556769793 | al_wrap((xa_be_a64_chk_u(a1, 65535, "svc") << 5))))
    } else if __xar_case_k == sym("brk") {
        xa_be_a64_u32((3558866944 | al_wrap((xa_be_a64_chk_u(a1, 65535, "brk") << 5))))
    } else if __xar_case_k == sym("nop") {
        3573751839
    } else if __xar_case_k == sym("dc-cvau") {
        xa_be_a64_u32((3574299424 | xa_be_a64_chk_reg31(a1, "dc-cvau")))
    } else if __xar_case_k == sym("ic-ivau") {
        xa_be_a64_u32((3574297888 | xa_be_a64_chk_reg31(a1, "ic-ivau")))
    } else if __xar_case_k == sym("mrs-ctr-el0") {
        xa_be_a64_u32((3577413664 | xa_be_a64_chk_reg31(a1, "mrs-ctr-el0")))
    } else if __xar_case_k == sym("msr-tpidr") {
        xa_be_a64_u32((3575369792 | xa_be_a64_chk_reg31(a1, "msr")))
    } else if __xar_case_k == sym("mrs-tpidr") {
        xa_be_a64_u32((3577466944 | xa_be_a64_chk_reg31(a1, "mrs")))
    } else if __xar_case_k == sym("mrs-cntvct") {
        xa_be_a64_u32((3577471040 | xa_be_a64_chk_reg31(a1, "cntvct")))
    } else if __xar_case_k == sym("fadd-d") {
        xa_be_a64_dproc2_word(509618176, a1, a2, a3)
    } else if __xar_case_k == sym("fsub-d") {
        xa_be_a64_dproc2_word(509622272, a1, a2, a3)
    } else if __xar_case_k == sym("fmul-d") {
        xa_be_a64_dproc2_word(509609984, a1, a2, a3)
    } else if __xar_case_k == sym("fdiv-d") {
        xa_be_a64_dproc2_word(509614080, a1, a2, a3)
    } else if __xar_case_k == sym("fsqrt-d") {
        xa_be_a64_dproc2_word(509722624, a1, a2, 0)
    } else if __xar_case_k == sym("fmadd-d") {
        xa_be_a64_dproc3_word(524288000, a1, a2, a3, a4)
    } else if __xar_case_k == sym("fcmp-d") {
        xa_be_a64_dproc2_word(509616128, 0, a1, a2)
    } else if __xar_case_k == sym("fmov-dd") {
        xa_be_a64_dproc2_word(509624320, a1, a2, 0)
    } else if __xar_case_k == sym("fmov-dx") {
        xa_be_a64_dproc2_word(2657550336, a1, a2, 0)
    } else if __xar_case_k == sym("fmov-xd") {
        xa_be_a64_dproc2_word(2657484800, a1, a2, 0)
    } else if __xar_case_k == sym("scvtf-dx") {
        xa_be_a64_dproc2_word(2657222656, a1, a2, 0)
    } else if __xar_case_k == sym("fcvtzs-xd") {
        xa_be_a64_dproc2_word(2658664448, a1, a2, 0)
    } else if __xar_case_k == sym("fadd-s") {
        xa_be_a64_dproc2_word(505423872, a1, a2, a3)
    } else if __xar_case_k == sym("fsub-s") {
        xa_be_a64_dproc2_word(505427968, a1, a2, a3)
    } else if __xar_case_k == sym("fmul-s") {
        xa_be_a64_dproc2_word(505415680, a1, a2, a3)
    } else if __xar_case_k == sym("fdiv-s") {
        xa_be_a64_dproc2_word(505419776, a1, a2, a3)
    } else if __xar_case_k == sym("fsqrt-s") {
        xa_be_a64_dproc2_word(505528320, a1, a2, 0)
    } else if __xar_case_k == sym("fmadd-s") {
        xa_be_a64_dproc3_word(520093696, a1, a2, a3, a4)
    } else if __xar_case_k == sym("fcmp-s") {
        xa_be_a64_dproc2_word(505421824, 0, a1, a2)
    } else if __xar_case_k == sym("fmov-ss") {
        xa_be_a64_dproc2_word(505430016, a1, a2, 0)
    } else if __xar_case_k == sym("fmov-sx") {
        xa_be_a64_dproc2_word(505872384, a1, a2, 0)
    } else if __xar_case_k == sym("fmov-xs") {
        xa_be_a64_dproc2_word(505806848, a1, a2, 0)
    } else if __xar_case_k == sym("fcvt-ds") {
        xa_be_a64_dproc2_word(505593856, a1, a2, 0)
    } else if __xar_case_k == sym("fcvt-sd") {
        xa_be_a64_dproc2_word(509755392, a1, a2, 0)
    } else if __xar_case_k == sym("cnt-8b") {
        xa_be_a64_dproc2_word(237000704, a1, a2, 0)
    } else if __xar_case_k == sym("addv-8b") {
        xa_be_a64_dproc2_word(238139392, a1, a2, 0)
    } else if __xar_case_k == sym("v-add") {
        xa_be_a64_dproc2_word((237011968 | xa_be_a64_v_arr_bits(a1, true)), a2, a3, a4)
    } else if __xar_case_k == sym("v-mul") {
        xa_be_a64_dproc2_word((237018112 | xa_be_a64_v_arr_bits(a1, None)), a2, a3, a4)
    } else if __xar_case_k == sym("v-mla") {
        xa_be_a64_dproc2_word((237016064 | xa_be_a64_v_arr_bits(a1, None)), a2, a3, a4)
    } else if __xar_case_k == sym("v-cmeq") {
        xa_be_a64_dproc2_word((773884928 | xa_be_a64_v_arr_bits(a1, true)), a2, a3, a4)
    } else if __xar_case_k == sym("v-fadd") {
        xa_be_a64_dproc2_word((237032448 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    } else if __xar_case_k == sym("v-fmul") {
        xa_be_a64_dproc2_word((773905408 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    } else if __xar_case_k == sym("v-fmla") {
        xa_be_a64_dproc2_word((237030400 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    } else if __xar_case_k == sym("v-fcmeq") {
        xa_be_a64_dproc2_word((237036544 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    } else if __xar_case_k == sym("v-orr") {
        xa_be_a64_dproc2_word((245373952 | {
    let __xar_case_k_2 = a1;
    if __xar_case_k_2 == sym("b8") {
        0
    } else if __xar_case_k_2 == sym("b16") {
        1073741824
    } else {
        panic!("{}", "Invalid AArch64 NEON orr arrangement");
    }
}), a2, a3, a4)
    } else if __xar_case_k == sym("v-mov") {
        xa_be_a64_dproc2_word(1319115776, a1, a2, a2)
    } else if __xar_case_k == sym("v-fcvtl") {
        xa_be_a64_dproc2_word(241268736, a1, a2, 0)
    } else if __xar_case_k == sym("v-fcvtl2") {
        xa_be_a64_dproc2_word(1315010560, a1, a2, 0)
    } else if __xar_case_k == sym("v-sxtl") {
        xa_be_a64_dproc2_word(253797376, a1, a2, 0)
    } else if __xar_case_k == sym("v-ushr") {
        xa_be_a64_v_shr_word(788530176, a1, a2, a3, a4)
    } else if __xar_case_k == sym("v-usra") {
        xa_be_a64_v_shr_word(788534272, a1, a2, a3, a4)
    } else if __xar_case_k == sym("v-addv") {
        xa_be_a64_dproc2_word((238139392 | xa_be_a64_v_across_bits(a1)), a2, a3, 0)
    } else if __xar_case_k == sym("v-sminv") {
        xa_be_a64_dproc2_word((238135296 | xa_be_a64_v_across_bits(a1)), a2, a3, 0)
    } else if __xar_case_k == sym("v-smaxv") {
        xa_be_a64_dproc2_word((238069760 | xa_be_a64_v_across_bits(a1)), a2, a3, 0)
    } else if __xar_case_k == sym("v-addp-d") {
        xa_be_a64_dproc2_word(1592899584, a1, a2, 0)
    } else if __xar_case_k == sym("v-faddp-d") {
        xa_be_a64_dproc2_word(2121324544, a1, a2, 0)
    } else if __xar_case_k == sym("v-dup-gpr") {
        let ab = xa_be_a64_v_arr_bits(a1, true);
        xa_be_a64_v_copy_word((234884096 | (ab & 1073741824)), xa_be_a64_v_arr_ebits(a1), a2, a3, 0)
    } else if __xar_case_k == sym("v-dup-elt") {
        let ab = xa_be_a64_v_arr_bits(a1, true);
        xa_be_a64_v_copy_word((234882048 | (ab & 1073741824)), xa_be_a64_v_arr_ebits(a1), a2, a3, a4)
    } else if __xar_case_k == sym("v-dup-s") {
        xa_be_a64_v_copy_word(1577059328, 32, a1, a2, a3)
    } else if __xar_case_k == sym("v-dup-d") {
        xa_be_a64_v_copy_word(1577059328, 64, a1, a2, a3)
    } else if __xar_case_k == sym("v-umov-b") {
        xa_be_a64_v_copy_word(234896384, 8, a1, a2, a3)
    } else if __xar_case_k == sym("v-umov-h") {
        xa_be_a64_v_copy_word(234896384, 16, a1, a2, a3)
    } else if __xar_case_k == sym("v-umov-s") {
        xa_be_a64_v_copy_word(234896384, 32, a1, a2, a3)
    } else if __xar_case_k == sym("v-umov-d") {
        xa_be_a64_v_copy_word(1308638208, 64, a1, a2, a3)
    } else if __xar_case_k == sym("v-smov-b") {
        xa_be_a64_v_copy_word(1308634112, 8, a1, a2, a3)
    } else if __xar_case_k == sym("v-smov-h") {
        xa_be_a64_v_copy_word(1308634112, 16, a1, a2, a3)
    } else if __xar_case_k == sym("v-smov-s") {
        xa_be_a64_v_copy_word(1308634112, 32, a1, a2, a3)
    } else if __xar_case_k == sym("v-movi0") {
        xa_be_a64_u32((1862329344 | xa_be_a64_chk_reg31(a1, "rd")))
    } else if __xar_case_k == sym("ldr-rq") {
        xa_be_a64_ldst_reg_word(1021339648, a1, a2, a3, a4)
    } else if __xar_case_k == sym("str-rq") {
        xa_be_a64_ldst_reg_word(1017145344, a1, a2, a3, a4)
    } else {
        panic!("{}", concat("Unknown AArch64 opcode: ", op.to_string()));
    }
}

/// Split a 64-bit integer into its four 16-bit unsigned halfwords (hw0..hw3) for MOVZ/MOVN/MOVK synthesis.
pub fn xa_be_a64_u64_chunks(n: Val) -> Val {
    let w0 = al_mod(n, 65536);
    let q0 = al_div((n - w0), 65536);
    let w1 = al_mod(q0, 65536);
    let q1 = al_div((q0 - w1), 65536);
    let w2 = al_mod(q1, 65536);
    let q2 = al_div((q1 - w2), 65536);
    let w3 = al_mod(q2, 65536);
    vec![w0, w1, w2, w3]
}

/// Count how many 16-bit chunks equal 0 or 0xffff to choose the shorter MOVZ vs MOVN immediate sequence.
pub fn xa_be_a64_count_eq(xs: XaBeA64I64List, v: i64, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else {
        xa_be_a64_count_eq(tail(xs), v, (if (head(xs) == v) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// Emit minimal MOVZ/MOVN + MOVK instructions skipping all-zero (or all-one) 16-bit halfwords.
pub fn xa_be_a64_emit_imm64_movk_loop(rd: Val, chunks: Val, hw: Val, started: Val, inv_p: Val, acc: Val) -> Val {
    if chunks.is_none() {
        acc
    } else {
        let w = head(chunks);
        let skip = (if al_truthy(inv_p) { (w == 65535) } else { (w == 0) });
        if al_truthy(skip) {
            xa_be_a64_emit_imm64_movk_loop(rd, tail(chunks), al_wrap((hw + 1)), started, inv_p, acc)
        } else {
            let ins = (if al_truthy(started) { vec![sym("movk"), rd, w, hw] } else { (if al_truthy(inv_p) { vec![sym("movn"), rd, (w ^ 65535), hw] } else { vec![sym("movz"), rd, w, hw] }) });
            xa_be_a64_emit_imm64_movk_loop(rd, tail(chunks), al_wrap((hw + 1)), true, inv_p, cons(ins, acc))
        }
    }
}

/// Materialize any 64-bit constant into `rd` using 1-word logical-immediate ORR when encodable,
/// else the shortest MOVZ/MOVN + MOVK sequence.
pub fn xa_be_a64_emit_imm64_onto(rd: Val, val: Val, acc: Val) -> Val {
    let cs = xa_be_a64_u64_chunks(val);
    let n0 = xa_be_a64_count_eq(cs, 0, 0);
    let nf = xa_be_a64_count_eq(cs, 65535, 0);
    if (n0 == 4) {
        cons(vec![sym("movz"), rd, 0, 0], acc)
    } else if (nf == 4) {
        cons(vec![sym("movn"), rd, 0, 0], acc)
    } else if ((rd < 31) && (n0 < 3) && (nf < 3)) {
        let bm = xa_be_a64_encode_bitmask(val);
        if (!bm.is_none()) {
            cons(vec![(if (nth(0, bm) == 1) { sym("orr-bm") } else { sym("orr-bm0") }), rd, 31, nth(1, bm), nth(2, bm)], acc)
        } else if (nf > n0) {
            xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, true, acc)
        } else {
            xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, None, acc)
        }
    } else if (nf > n0) {
        xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, true, acc)
    } else {
        xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, None, acc)
    }
}

/// Bitmask encoder: returns (list n immr imms) for N=1 (64b) and N=0 (32/16/8/4/2b) or nil
/// Find the lowest set bit position `r` and shifted remainder of a candidate bitmask pattern.
pub fn xa_be_a64_bitmask_match_loop(w: Val, r: Val) -> Val {
    if (r >= 64) {
        None
    } else {
        let lsb = al_mod(w, 2);
        let next = al_div((w - lsb), 2);
        if (lsb == 1) {
            cons(r, w)
        } else {
            xa_be_a64_bitmask_match_loop(next, al_wrap((r + 1)))
        }
    }
}

/// Verify that a shifted value consists solely of a contiguous run of 1-bits and return its length, or nil.
pub fn xa_be_a64_count_ones_u64(w: Val, acc: Val) -> Val {
    if (w == 0) {
        acc
    } else {
        let b = al_mod(w, 2);
        if (b == 0) {
            None
        } else {
            xa_be_a64_count_ones_u64(al_div((w - 1), 2), al_wrap((acc + 1)))
        }
    }
}

/// Attempt ARMv8 N=0 repeating sub-element bitmask encoding (element width 2/4/8/16/32 bits).
pub fn xa_be_a64_encode_bitmask_sub_one(u: Val, esize: Val, mode: Val, mult: Val) -> Val {
    let pat = al_mod(u, mode);
    if ((pat == 0) || (pat == al_wrap((mode - 1))) || (!(u == (pat * mult)))) {
        None
    } else {
        let emask = al_wrap((mode - 1));
        if ((pat & 1) == 0) {
            let m = xa_be_a64_bitmask_match_loop(pat, 0);
            let r = head(m);
            let k = xa_be_a64_count_ones_u64(tail(m), 0);
            if ((!k.is_none()) && (k >= 1) && (k < esize)) {
                vec![0, (al_wrap((esize - r)) & al_wrap((esize - 1))), al_wrap((al_wrap((64 - al_wrap((2 * esize)))) + al_wrap((k - 1))))]
            } else {
                None
            }
        } else {
            let inv_p = al_wrap((emask - pat));
            let m = xa_be_a64_bitmask_match_loop(inv_p, 0);
            let r0 = head(m);
            let k0 = xa_be_a64_count_ones_u64(tail(m), 0);
            if ((!k0.is_none()) && (k0 >= 1) && (k0 < esize)) {
                let k = al_wrap((esize - k0));
                let r = (al_wrap((r0 + k0)) & al_wrap((esize - 1)));
                vec![0, (al_wrap((esize - r)) & al_wrap((esize - 1))), al_wrap((al_wrap((64 - al_wrap((2 * esize)))) + al_wrap((k - 1))))]
            } else {
                None
            }
        }
    }
}

/// Search ARMv8 sub-64-bit repeating element widths (32..2) for a valid N=0 logical immediate encoding.
pub fn xa_be_a64_encode_bitmask_sub(u: Val, esizes: Val) -> Val {
    if esizes.is_none() {
        None
    } else {
        let e = head(esizes);
        let mode = {
    match e {
        32 => {
            4294967296
        }
        16 => {
            65536
        }
        8 => {
            256
        }
        4 => {
            16
        }
        _ => {
            4
        }
    }
};
        let mult = {
    match e {
        32 => {
            4294967297
        }
        16 => {
            281479271743489
        }
        8 => {
            72340172838076673
        }
        4 => {
            1229782938247303441
        }
        _ => {
            6148914691236517205
        }
    }
};
        let hit = xa_be_a64_encode_bitmask_sub_one(u, e, mode, mult);
        if (!hit.is_none()) {
            hit
        } else {
            xa_be_a64_encode_bitmask_sub(u, tail(esizes))
        }
    }
}

/// Encode a 64-bit integer as an ARMv8 logical bitmask immediate `(N immr imms)` for AND/ORR/EOR/TST, or nil.
pub fn xa_be_a64_encode_bitmask(val: Val) -> Val {
    let u = al_mod(val, bigint("18446744073709551616"));
    if ((u == 0) || (u == bigint("18446744073709551615"))) {
        None
    } else {
        let inv_u = (bigint("18446744073709551615") - u);
        let lo1 = al_mod(u, 2);
        let n1 = (if (lo1 == 0) { {
    let m = xa_be_a64_bitmask_match_loop(u, 0);
    let r = head(m);
    let k = xa_be_a64_count_ones_u64(tail(m), 0);
    if ((!k.is_none()) && (k >= 1) && (k <= 63)) {
        vec![1, (al_wrap((64 - r)) & 63), al_wrap((k - 1))]
    } else {
        None
    }
} } else { {
    let m = xa_be_a64_bitmask_match_loop(inv_u, 0);
    let r0 = head(m);
    let k0 = xa_be_a64_count_ones_u64(tail(m), 0);
    if ((!k0.is_none()) && (k0 >= 1) && (k0 <= 63)) {
        let k = al_wrap((64 - k0));
        let r = al_mod(al_wrap((r0 + k0)), 64);
        vec![1, (al_wrap((64 - r)) & 63), al_wrap((k - 1))]
    } else {
        None
    }
} });
        if (!n1.is_none()) {
            n1
        } else {
            xa_be_a64_encode_bitmask_sub(u, vec![32, 16, 8, 4, 2])
        }
    }
}

/// Convert an N=1 bitmask opcode (`and-bm`/`orr-bm`/`eor-bm`/`tst-bm`) to its N=0 (`*-bm0`) variant.
pub fn xa_be_a64_bm0_op(bm_op: Val) -> Val {
    let __xar_case_k = bm_op;
    if __xar_case_k == sym("and-bm") {
        sym("and-bm0")
    } else if __xar_case_k == sym("orr-bm") {
        sym("orr-bm0")
    } else if __xar_case_k == sym("eor-bm") {
        sym("eor-bm0")
    } else if __xar_case_k == sym("tst-bm") {
        sym("tst-bm0")
    } else {
        bm_op
    }
}

/// Emit a single-instruction logical immediate when the mask encodes cleanly, else materialize via `tmp`.
pub fn xa_be_a64_emit_bitm_op_onto(bm_op: Val, rr_op: Val, rd: Val, rn: Val, val: Val, tmp: Val, acc: Val) -> Val {
    let bm = xa_be_a64_encode_bitmask(val);
    if (!bm.is_none()) {
        let op = (if (nth(0, bm) == 1) { bm_op } else { xa_be_a64_bm0_op(bm_op) });
        cons(vec![op, rd, rn, nth(1, bm), nth(2, bm)], acc)
    } else {
        let __th_1 = acc;
        let __th_2 = xa_be_a64_emit_imm64_onto(tmp, val, __th_1);
        cons(vec![rr_op, rd, rn, tmp], __th_2)
    }
}

/// Emit `rd = rn + off` using ADD/SUB imm12, shifted imm12 (<<12), 2-step 24-bit imm, or imm64 + ADD/ADD-EXT.
pub fn xa_be_a64_emit_add_off_onto(rd: Val, rn: Val, off: Val, tmp: Val, acc: Val) -> Val {
    if (off == 0) {
        if (rd == rn) {
            acc
        } else {
            cons(vec![sym("mov-rr"), rd, rn], acc)
        }
    } else if ((off > 0) && (off <= 4095)) {
        cons(vec![sym("add-i"), rd, rn, off], acc)
    } else if ((off < 0) && (off >= -4095)) {
        cons(vec![sym("sub-i"), rd, rn, (0 - off)], acc)
    } else if ((off > 0) && (off <= 16773120) && (al_mod(off, 4096) == 0)) {
        cons(vec![sym("add-i12"), rd, rn, al_div(off, 4096)], acc)
    } else if ((off < 0) && (off >= -16773120) && (al_mod((0 - off), 4096) == 0)) {
        cons(vec![sym("sub-i12"), rd, rn, al_div((0 - off), 4096)], acc)
    } else if ((off > 0) && (off <= 16777215)) {
        let hi = al_div(off, 4096);
        let lo = (off & 4095);
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("add-i12"), rd, rn, hi], __th_1);
        cons(vec![sym("add-i"), rd, rd, lo], __th_2)
    } else if ((off < 0) && (off >= -16777215)) {
        let a = (0 - off);
        let hi = al_div(a, 4096);
        let lo = (a & 4095);
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("sub-i12"), rd, rn, hi], __th_1);
        cons(vec![sym("sub-i"), rd, rd, lo], __th_2)
    } else {
        let treg = (if ((rd == rn) || (rd == 31)) { tmp } else { rd });
        let __th_1 = acc;
        let __th_2 = xa_be_a64_emit_imm64_onto(treg, off, __th_1);
        cons(vec![(if ((rd == 31) || (rn == 31)) { sym("add-ext") } else { sym("add-r") }), rd, rn, treg], __th_2)
    }
}

/// Smart load/store with arbitrary offset:
/// `width-kind`: 'x 'w 'sw 'h 'sh 'b 'sb 'd 's 'q
/// Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its unscaled LDUR* mnemonic.
pub fn xa_be_a64_ld_unscaled_op(wk: Val) -> Val {
    let __xar_case_k = wk;
    if __xar_case_k == sym("x") {
        sym("ldur-x")
    } else if __xar_case_k == sym("w") {
        sym("ldur-w")
    } else if __xar_case_k == sym("sw") {
        sym("ldursw-x")
    } else if __xar_case_k == sym("h") {
        sym("ldur-h")
    } else if __xar_case_k == sym("sh") {
        sym("ldursh-x")
    } else if __xar_case_k == sym("b") {
        sym("ldur-b")
    } else if __xar_case_k == sym("sb") {
        sym("ldursb-x")
    } else if __xar_case_k == sym("d") {
        sym("ldur-d")
    } else if __xar_case_k == sym("s") {
        sym("ldur-s")
    } else if __xar_case_k == sym("q") {
        sym("ldur-q")
    } else {
        sym("ldur-x")
    }
}

/// Map a width-kind symbol (`x/w/h/b/d/s/q`) to its unscaled STUR* mnemonic.
pub fn xa_be_a64_st_unscaled_op(wk: Val) -> Val {
    let __xar_case_k = wk;
    if __xar_case_k == sym("x") {
        sym("stur-x")
    } else if __xar_case_k == sym("w") {
        sym("stur-w")
    } else if __xar_case_k == sym("h") {
        sym("stur-h")
    } else if __xar_case_k == sym("b") {
        sym("stur-b")
    } else if __xar_case_k == sym("d") {
        sym("stur-d")
    } else if __xar_case_k == sym("s") {
        sym("stur-s")
    } else if __xar_case_k == sym("q") {
        sym("stur-q")
    } else {
        sym("stur-x")
    }
}

/// Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its scaled unsigned-offset LDR* mnemonic.
pub fn xa_be_a64_ld_scaled_op(wk: Val) -> Val {
    let __xar_case_k = wk;
    if __xar_case_k == sym("x") {
        sym("ldr-x")
    } else if __xar_case_k == sym("w") {
        sym("ldr-w")
    } else if __xar_case_k == sym("sw") {
        sym("ldrsw-x")
    } else if __xar_case_k == sym("h") {
        sym("ldr-h")
    } else if __xar_case_k == sym("sh") {
        sym("ldrsh-x")
    } else if __xar_case_k == sym("b") {
        sym("ldr-b")
    } else if __xar_case_k == sym("sb") {
        sym("ldrsb-x")
    } else if __xar_case_k == sym("d") {
        sym("ldr-d")
    } else if __xar_case_k == sym("s") {
        sym("ldr-s")
    } else if __xar_case_k == sym("q") {
        sym("ldr-q")
    } else {
        sym("ldr-x")
    }
}

/// Map a width-kind symbol (`x/w/h/b/d/s/q`) to its scaled unsigned-offset STR* mnemonic.
pub fn xa_be_a64_st_scaled_op(wk: Val) -> Val {
    let __xar_case_k = wk;
    if __xar_case_k == sym("x") {
        sym("str-x")
    } else if __xar_case_k == sym("w") {
        sym("str-w")
    } else if __xar_case_k == sym("h") {
        sym("str-h")
    } else if __xar_case_k == sym("b") {
        sym("str-b")
    } else if __xar_case_k == sym("d") {
        sym("str-d")
    } else if __xar_case_k == sym("s") {
        sym("str-s")
    } else if __xar_case_k == sym("q") {
        sym("str-q")
    } else {
        sym("str-x")
    }
}

/// Return the natural byte alignment/scale (1, 2, 4, 8, or 16) for a load/store width-kind.
pub fn xa_be_a64_wk_scale(wk: Val) -> Val {
    let __xar_case_k = wk;
    if __xar_case_k == sym("x") || __xar_case_k == sym("d") {
        8
    } else if __xar_case_k == sym("w") || __xar_case_k == sym("sw") || __xar_case_k == sym("s") {
        4
    } else if __xar_case_k == sym("h") || __xar_case_k == sym("sh") {
        2
    } else if __xar_case_k == sym("b") || __xar_case_k == sym("sb") {
        1
    } else if __xar_case_k == sym("q") {
        16
    } else {
        8
    }
}

/// Test whether an offset fits directly in either LDUR/STUR simm9 [-256, 255] or scaled imm12.
pub fn xa_be_a64_off_direct_p(off: Val, scale: Val) -> Val {
    (((off >= -256) && (off <= 255)) || ((off >= 0) && ((off <= (4095 * scale)) && (al_mod(off, scale) == 0))))
}

/// Emit a load from `[rn + off]` using LDUR/LDR when in range, else materialize the effective address first.
pub fn xa_be_a64_emit_load_off_onto(wk: Val, rt: Val, rn: Val, off: Val, tmp_hint: Val, acc: Val) -> Val {
    let scale = xa_be_a64_wk_scale(wk);
    if ((off >= -256) && (off <= 255)) {
        cons(vec![xa_be_a64_ld_unscaled_op(wk), rt, rn, off], acc)
    } else if ((off >= 0) && (off <= (4095 * scale)) && (al_mod(off, scale) == 0)) {
        cons(vec![xa_be_a64_ld_scaled_op(wk), rt, rn, off], acc)
    } else {
        let is_fp = (al_eq(wk, sym("d")) || (al_eq(wk, sym("s")) || al_eq(wk, sym("q"))));
        let areg = (if (!al_truthy(is_fp)) { (if ((rt >= 0) && (rt <= 30) && (!(rt == rn))) { rt } else { tmp_hint }) } else { tmp_hint });
        let acc1 = xa_be_a64_emit_add_off_onto(areg, rn, off, (if (areg == 17) { 16 } else { 17 }), acc);
        cons(vec![xa_be_a64_ld_scaled_op(wk), rt, areg, 0], acc1)
    }
}

/// Emit a store to `[rn + off]` using STUR/STR when in range, else compute the address cleanly
/// (preserving live `rt`/`rn` and adjusting `off` by +16 if an emergency stack push is needed when `rn == sp`).
pub fn xa_be_a64_emit_store_off_onto(wk: Val, rt: Val, rn: Val, off: Val, tmp_hint: Val, acc: Val) -> Val {
    let scale = xa_be_a64_wk_scale(wk);
    if ((off >= -256) && (off <= 255)) {
        cons(vec![xa_be_a64_st_unscaled_op(wk), rt, rn, off], acc)
    } else if ((off >= 0) && (off <= (4095 * scale)) && (al_mod(off, scale) == 0)) {
        cons(vec![xa_be_a64_st_scaled_op(wk), rt, rn, off], acc)
    } else {
        let is_fp = (al_eq(wk, sym("d")) || (al_eq(wk, sym("s")) || al_eq(wk, sym("q"))));
        let cand = (if ((!al_truthy(is_fp)) && (tmp_hint == rt)) { (if (tmp_hint == 17) { 16 } else { 17 }) } else { tmp_hint });
        let areg = (if (cand == rn) { (if (cand == 17) { 16 } else { 17 }) } else { cand });
        if (((!al_truthy(is_fp)) && (areg == rt)) || (areg == rn)) {
            let sreg = (if ((!(rt == 15)) && (!(rn == 15))) { 15 } else { (if ((!(rt == 14)) && (!(rn == 14))) { 14 } else { 13 }) });
            let __th_1 = acc;
            let __th_2 = cons(vec![sym("sub-i"), 31, 31, 16], __th_1);
            let __th_3 = cons(vec![sym("str-x"), sreg, 31, 0], __th_2);
            let __th_4 = xa_be_a64_emit_add_off_onto(sreg, rn, (if (rn == 31) { al_wrap((off + 16)) } else { off }), sreg, __th_3);
            let __th_5 = cons(vec![xa_be_a64_st_scaled_op(wk), rt, sreg, 0], __th_4);
            let __th_6 = cons(vec![sym("ldr-x"), sreg, 31, 0], __th_5);
            cons(vec![sym("add-i"), 31, 31, 16], __th_6)
        } else {
            let acc1 = xa_be_a64_emit_add_off_onto(areg, rn, off, (if (areg == 17) { 16 } else { 17 }), acc);
            cons(vec![xa_be_a64_st_scaled_op(wk), rt, areg, 0], acc1)
        }
    }
}

/// Compute the byte padding needed to advance `pos` to the next multiple of `align`.
pub fn xa_be_a64_align_pad(pos: Val, align: Val) -> Val {
    let rem = al_mod(pos, align);
    if (rem == 0) {
        0
    } else {
        (align - rem)
    }
}

/// Test whether an assembler form is a data/directive item rather than an executable instruction.
pub fn xa_be_a64_data_form_p(op: Val) -> Val {
    (al_eq(op, sym("lbl")) || (al_eq(op, sym("align8")) || (al_eq(op, sym("align16")) || (al_eq(op, sym("u64")) || (al_eq(op, sym("u64-lbl")) || (al_eq(op, sym("addr")) || (al_eq(op, sym("bytes")) || al_eq(op, sym("zeros")))))))))
}

/// Bind queued label names to a virtual address and code/data flag, rejecting duplicate definitions.
pub fn xa_be_a64_bind_pending(pending: Val, vaddr: Val, code_p: Val, lbls: Val) -> Val {
    if pending.is_none() {
        lbls
    } else {
        let nm = head(pending);
        if lbls.contains_key(nm) {
            panic!("{}", concat("Duplicate AArch64 label: ", nm.to_string()));
        } else {
            xa_be_a64_bind_pending(tail(pending), vaddr, code_p, map_put(lbls, nm, cons(vaddr, code_p)))
        }
    }
}

/// Return the encoded byte length of one AArch64 instruction, far-branch pair (8B), or data directive.
pub fn xa_be_a64_form_size(form: Val, pos: Val) -> Val {
    let op = head(form);
    let __xar_case_k = op;
    if __xar_case_k == sym("lbl") {
        0
    } else if __xar_case_k == sym("align8") {
        xa_be_a64_align_pad(pos, 8)
    } else if __xar_case_k == sym("align16") {
        xa_be_a64_align_pad(pos, 16)
    } else if __xar_case_k == sym("u64") || __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
        8
    } else if __xar_case_k == sym("bytes") {
        (nth(1, form)).len()
    } else if __xar_case_k == sym("zeros") {
        let cnt = nth(1, form);
        if (cnt > 0) {
            cnt
        } else {
            0
        }
    } else if __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz-far") {
        8
    } else {
        4
    }
}

/// Pass-1 layout walk assigning virtual addresses to all labels and checking 4-byte instruction alignment.
pub fn xa_be_a64_layout_loop(forms: Val, pos: Val, vbase: Val, pending: Val, lbls: Val) -> Val {
    if forms.is_none() {
        cons(pos, xa_be_a64_bind_pending(pending, (vbase + pos), None, lbls))
    } else {
        let form = head(forms);
        let op = head(form);
        if al_eq(op, sym("lbl")) {
            xa_be_a64_layout_loop(tail(forms), pos, vbase, cons(nth(1, form), pending), lbls)
        } else if (al_eq(op, sym("align8")) || al_eq(op, sym("align16"))) {
            let pad = xa_be_a64_align_pad(pos, (if al_eq(op, sym("align16")) { 16 } else { 8 }));
            xa_be_a64_layout_loop(tail(forms), (pos + pad), vbase, pending, lbls)
        } else if (al_eq(op, sym("u64")) || al_eq(op, sym("u64-lbl")) || al_eq(op, sym("addr")) || al_eq(op, sym("bytes")) || al_eq(op, sym("zeros"))) {
            let sz = xa_be_a64_form_size(form, pos);
            xa_be_a64_layout_loop(tail(forms), (pos + sz), vbase, None, xa_be_a64_bind_pending(pending, (vbase + pos), None, lbls))
        } else {
            if (!((pos & 3) == 0)) {
                panic!("{}", concat("Unaligned AArch64 instruction at ", pos.to_string()));
            } else {
                let sz = (if (al_eq(op, sym("adr-lbl")) || al_eq(op, sym("bcond-far")) || al_eq(op, sym("cbz-far")) || al_eq(op, sym("cbnz-far")) || al_eq(op, sym("tbz-far")) || al_eq(op, sym("tbnz-far"))) { 8 } else { 4 });
                xa_be_a64_layout_loop(tail(forms), (pos + sz), vbase, None, xa_be_a64_bind_pending(pending, (vbase + pos), true, lbls))
            }
        }
    }
}

/// Rewrite out-of-range conditional branches (`bcond`/`cbz`/`cbnz` > ±1 MiB, `tbz`/`tbnz` > ±32 KiB) to `*-far`.
pub fn xa_be_a64_widen_bcond_loop(forms: Val, pos: Val, vbase: Val, lbls: Val, changed: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(changed, reverse(acc))
    } else {
        let form = head(forms);
        let op = head(form);
        let sz = xa_be_a64_form_size(form, pos);
        if (al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) {
            let tgt = xa_be_a64_lookup_lbl(nth(2, form), lbls, true);
            let delta = (tgt - (vbase + pos));
            if ((delta < -1048576) || (delta >= 1048576)) {
                let far_op = {
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") {
        sym("bcond-far")
    } else if __xar_case_k == sym("cbz") {
        sym("cbz-far")
    } else {
        sym("cbnz-far")
    }
};
                xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, true, cons(vec![far_op, nth(1, form), nth(2, form)], acc))
            } else {
                xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc))
            }
        } else if (al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) {
            let tgt = xa_be_a64_lookup_lbl(nth(3, form), lbls, true);
            let delta = (tgt - (vbase + pos));
            if ((delta < -32768) || (delta >= 32768)) {
                let far_op = (if al_eq(op, sym("tbz")) { sym("tbz-far") } else { sym("tbnz-far") });
                xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, true, cons(vec![far_op, nth(1, form), nth(2, form), nth(3, form)], acc))
            } else {
                xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc))
            }
        } else {
            xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc))
        }
    }
}

/// Fast check for any `tbz`/`tbnz` exceeding ±32 KiB when total code span is between 32 KiB and 1 MiB.
pub fn xa_be_a64_has_oob_tbz_p(forms: Val, pos: Val, vbase: Val, lbls: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let form = head(forms);
        let op = head(form);
        let sz = xa_be_a64_form_size(form, pos);
        if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && al_truthy({
    let delta = (xa_be_a64_lookup_lbl(nth(3, form), lbls, true) - (vbase + pos));
    ((delta < -32768) || (delta >= 32768))
})) {
            true
        } else {
            xa_be_a64_has_oob_tbz_p(tail(forms), (pos + sz), vbase, lbls)
        }
    }
}

/// Iterate layout and conditional-branch widening until all branch displacements fit their instruction ranges.
pub fn xa_be_a64_layout_code_fixpoint(forms: Val, start_pos: Val, vbase: Val) -> Val {
    let lay = xa_be_a64_layout_loop(forms, start_pos, vbase, None, HashMap::new());
    let span = (head(lay) - start_pos);
    if (span < 32768) {
        vec![head(lay), tail(lay), forms]
    } else if ((span < 1048576) && (!(al_truthy(xa_be_a64_has_oob_tbz_p(forms, start_pos, vbase, tail(lay)))))) {
        vec![head(lay), tail(lay), forms]
    } else {
        let wr = xa_be_a64_widen_bcond_loop(forms, start_pos, vbase, tail(lay), None, None);
        if al_truthy(head(wr)) {
            xa_be_a64_layout_code_fixpoint(tail(wr), start_pos, vbase)
        } else {
            vec![head(lay), tail(lay), forms]
        }
    }
}

/// Pass-2 encoder converting laid-out code or data forms into packed little-endian byte chunks.
pub fn xa_be_a64_encode_loop(forms: Val, pos: Val, vbase: Val, lbls: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let form = head(forms);
        let op = head(form);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            xa_be_a64_encode_loop(tail(forms), pos, vbase, lbls, acc)
        } else if __xar_case_k == sym("align8") || __xar_case_k == sym("align16") {
            let pad = xa_be_a64_align_pad(pos, (if al_eq(op, sym("align16")) { 16 } else { 8 }));
            xa_be_a64_encode_loop(tail(forms), (pos + pad), vbase, lbls, xa_push_zeros_raw(pad, acc))
        } else if __xar_case_k == sym("zeros") {
            let cnt = nth(1, form);
            if (cnt > 0) {
                xa_be_a64_encode_loop(tail(forms), (pos + cnt), vbase, lbls, xa_push_zeros_raw(cnt, acc))
            } else {
                xa_be_a64_encode_loop(tail(forms), pos, vbase, lbls, acc)
            }
        } else if __xar_case_k == sym("bytes") {
            let s = nth(1, form);
            xa_be_a64_encode_loop(tail(forms), (pos + s.len()), vbase, lbls, xa_push_ascii_raw(s, acc))
        } else if __xar_case_k == sym("u64") {
            xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, xa_push_u64_raw(nth(1, form), acc))
        } else if __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
            let tgt = xa_be_a64_lookup_lbl(nth(1, form), lbls, None);
            let addend = (if (xa_list_len(form) >= 3) { nth(2, form) } else { 0 });
            xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, xa_push_u64_raw((tgt + addend), acc))
        } else if __xar_case_k == sym("adr-lbl") {
            let ws = xa_be_a64_adrp_words(nth(1, form), nth(2, form), (vbase + pos), lbls);
            xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        } else if __xar_case_k == sym("bcond-far") {
            let ws = xa_be_a64_bcond_far_words(nth(1, form), nth(2, form), (vbase + pos), lbls);
            xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        } else if __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz-far") {
            let ws = xa_be_a64_cbz_far_words(al_eq(op, sym("cbnz-far")), nth(1, form), nth(2, form), (vbase + pos), lbls);
            xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        } else if __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz-far") {
            let ws = xa_be_a64_tbz_far_words(al_eq(op, sym("tbnz-far")), nth(1, form), nth(2, form), nth(3, form), (vbase + pos), lbls);
            xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        } else {
            let w = xa_be_a64_inst_word(form, (vbase + pos), lbls);
            xa_be_a64_encode_loop(tail(forms), (pos + 4), vbase, lbls, cons(xa_pk_u32(w), acc))
        }
    }
}

/// Emit the 64-byte ELF64 executable header for Linux AArch64 (`e_machine = EM_AARCH64 = 183`).
pub fn xa_be_a64_push_ehdr(entry: Val, phnum: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(xa_pk4(127, 69, 76, 70), __th_1);
    let __th_3 = cons(xa_pk4(2, 1, 1, 0), __th_2);
    let __th_4 = cons(-8, __th_3);
    let __th_5 = cons(xa_pk4(2, 0, 183, 0), __th_4);
    let __th_6 = cons(xa_pk4(1, 0, 0, 0), __th_5);
    let __th_7 = xa_push_u64_raw(entry, __th_6);
    let __th_8 = xa_push_u64_raw(64, __th_7);
    let __th_9 = cons(-12, __th_8);
    let __th_10 = cons(xa_pk4(64, 0, 56, 0), __th_9);
    let __th_11 = cons(xa_pk_u32(phnum), __th_10);
    cons(-4, __th_11)
}

/// Emit one 56-byte `PT_LOAD` ELF64 program header describing an RX code or RW data+bss segment.
pub fn xa_be_a64_push_phdr(flags: Val, off: Val, vaddr: Val, filesz: Val, memsz: Val, align: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(xa_pk_u32(1), __th_1);
    let __th_3 = cons(xa_pk_u32(flags), __th_2);
    let __th_4 = xa_push_u64_raw(off, __th_3);
    let __th_5 = xa_push_u64_raw(vaddr, __th_4);
    let __th_6 = xa_push_u64_raw(vaddr, __th_5);
    let __th_7 = xa_push_u64_raw(filesz, __th_6);
    let __th_8 = xa_push_u64_raw(memsz, __th_7);
    xa_push_u64_raw(align, __th_8)
}

/// Two-segment static Linux AArch64 ELF64 writer:
/// Segment 0 (RX): ELF header + 2 Phdrs (176B) + code-forms
/// Segment 1 (RW): 64KiB-aligned data-forms + bss
pub fn xa_be_a64_emit_elf(code_forms: Val, data_forms: Val, bss_size: Val) -> Val {
    let vbase = 4194304;
    let code_off = 176;
    let cinfo = xa_be_a64_layout_code_fixpoint(code_forms, code_off, vbase);
    let code_end = nth(0, cinfo);
    let tbl1 = nth(1, cinfo);
    let wcode = nth(2, cinfo);
    let data_off = xa_be_a64_align_up(code_end, 65536);
    let data_vaddr = (vbase + data_off);
    let dlay = xa_be_a64_layout_loop(data_forms, 0, data_vaddr, None, tbl1);
    let data_sz = head(dlay);
    let tbl2 = tail(dlay);
    let bss_pad = xa_be_a64_align_pad(data_sz, 8);
    let bss_vaddr = ((data_vaddr + data_sz) + bss_pad);
    let tbl3 = map_put(tbl2, "xa_bss_base", cons(bss_vaddr, None));
    let entry = xa_be_a64_lookup_lbl("_start", tbl3, true);
    let dmemsz = ((data_sz + bss_pad) + bss_size);
    let r0 = xa_be_a64_push_ehdr(entry, 2, None);
    let r1 = xa_be_a64_push_phdr(5, 0, vbase, code_end, code_end, 65536, r0);
    let r2 = xa_be_a64_push_phdr(6, data_off, data_vaddr, data_sz, dmemsz, 65536, r1);
    let r3 = xa_be_a64_encode_loop(wcode, code_off, vbase, tbl3, r2);
    let gap = (data_off - code_end);
    let r4 = xa_push_zeros_raw(gap, r3);
    let r5 = xa_be_a64_encode_loop(data_forms, 0, data_vaddr, tbl3, r4);
    let tot_bytes = (data_off + data_sz);
    cons(tot_bytes, reverse(r5))
}

/// Peephole pass on lowered AArch64 IR list (tail-recursive, O(n)):
/// Prunes redundant mov-rr/add-i/sub-i/b->lbl, inverts branch-over-branch, folds cmp-i 0 + bcond -> cbz/cbnz,
/// folds add-i/sub-i + load offset, tracks copies/fp-slots (never xzr=31)/and-bm CSE across fallthrough labels.
/// Prunes redundant mov-rr/add-i/sub-i/b->lbl, forwards fp-slot store->load, cancels inverse mov-rr.
/// Identify algebraic no-op AArch64 IR instructions (`mov-rr r r`, `add-i/sub-i r r 0`) for pruning.
pub fn xa_be_a64_peep_nop_p(ins: Val) -> Val {
    if (!pairp(ins)) {
        None
    } else {
        let op = head(ins);
        if al_eq(op, sym("mov-rr")) {
            (nth(1, ins) == nth(2, ins))
        } else if (al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i"))) {
            ((nth(1, ins) == nth(2, ins)) && (nth(3, ins) == 0))
        } else {
            None
        }
    }
}

/// Local 2-instruction peephole combiner: elides jump-to-next-label, forwards `[x29+off]` store->load
/// (excluding XZR=31), and drops redundant/inverse `mov-rr` pairs.
/// Tail-recursive linear pass running `peep-nop-p` and `peep-emit` over an AArch64 IR list.
pub fn xa_be_a64_peep_al_get(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == k) {
        tail(head(al))
    } else {
        xa_be_a64_peep_al_get(k, tail(al))
    }
}

/// Remove all register-copy entries mentioning `r` as either destination or source.
pub fn xa_be_a64_peep_al_del_copy(r: i64, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if ((head(p) == r) || (tail(p) == r)) {
            xa_be_a64_peep_al_del_copy(r, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_copy(r, tail(al), cons(p, acc))
        }
    }
}

/// Remove all bitmask-AND cache entries whose target or source register equals `r`.
pub fn xa_be_a64_peep_al_del_and(r: i64, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if ((head(p) == r) || (head(tail(p)) == r)) {
            xa_be_a64_peep_al_del_and(r, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_and(r, tail(al), cons(p, acc))
        }
    }
}

/// Invalidate cached stack-slot entries holding register `r`.
pub fn xa_be_a64_peep_al_del_slot_reg(r: i64, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (tail(p) == r) {
            xa_be_a64_peep_al_del_slot_reg(r, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_slot_reg(r, tail(al), cons(p, acc))
        }
    }
}

/// Invalidate cached stack-slot entries for frame offset `off`.
pub fn xa_be_a64_peep_al_del_slot_off<V>(off: i64, al: XaBeA64Alist<i64, V>, acc: XaBeA64Alist<i64, V>) -> XaBeA64Alist<i64, V> {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (head(p) == off) {
            xa_be_a64_peep_al_del_slot_off(off, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_slot_off(off, tail(al), cons(p, acc))
        }
    }
}

pub fn xa_be_a64_peep_local_lbl_p(lbl: Val) -> Val {
    (numberp(lbl) || (stringp(lbl) && ((lbl.len() >= 2) && ((al_at(lbl, 0) == 46) && (al_at(lbl, 1) == 76)))))
}

pub fn xa_be_a64_peep_count_refs(xs: Val, ref_m: Val) -> Val {
    if xs.is_none() {
        ref_m
    } else {
        let ins = head(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
            let l = nth(1, ins);
            xa_be_a64_peep_count_refs(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }))
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("adr-lbl") {
            let l = nth(2, ins);
            xa_be_a64_peep_count_refs(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }))
        } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
            let l = nth(3, ins);
            xa_be_a64_peep_count_refs(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }))
        } else {
            xa_be_a64_peep_count_refs(tail(xs), ref_m)
        }
    }
}

pub fn xa_be_a64_peep_flag_sink_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("ret") || __xar_case_k == sym("svc") {
        true
    } else {
        None
    }
}

pub fn xa_be_a64_peep_flags_dead_after_p(rest: Val) -> Val {
    if rest.is_none() {
        true
    } else {
        let op1 = head(head(rest));
        if al_truthy(xa_be_a64_peep_flag_sink_p(op1)) {
            true
        } else if (al_eq(op1, sym("bcond")) || al_eq(op1, sym("bcond-far")) || al_eq(op1, sym("cset")) || al_eq(op1, sym("csel"))) {
            None
        } else if pairp(tail(rest)) {
            xa_be_a64_peep_flag_sink_p(head(head(tail(rest))))
        } else {
            None
        }
    }
}

pub fn xa_be_a64_peep_load_wk(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
        sym("x")
    } else if __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") {
        sym("w")
    } else if __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") {
        sym("sw")
    } else if __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") {
        sym("h")
    } else if __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") {
        sym("sh")
    } else if __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") {
        sym("b")
    } else if __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") {
        sym("sb")
    } else {
        None
    }
}

pub fn xa_be_a64_peep_fold_add_load(ins: Val, ins1: Val) -> Val {
    let op = head(ins);
    let rd = nth(1, ins);
    let base = nth(2, ins);
    let imm = nth(3, ins);
    let wk = xa_be_a64_peep_load_wk(head(ins1));
    if (wk.is_none() || (!(rd < 31)) || (!(base < 31)) || (!(nth(1, ins1) == rd)) || (!(nth(2, ins1) == rd))) {
        None
    } else {
        let delta = (if al_eq(op, sym("sub-i")) { (0 - imm) } else { imm });
        let sum_2 = (delta + nth(3, ins1));
        let sc = xa_be_a64_wk_scale(wk);
        if ((sum_2 >= 0) && (sum_2 <= al_wrap((4095 * sc))) && (al_mod(sum_2, sc) == 0)) {
            vec![xa_be_a64_ld_scaled_op(wk), rd, base, sum_2]
        } else if ((sum_2 >= -256) && (sum_2 <= 255)) {
            vec![xa_be_a64_ld_unscaled_op(wk), rd, base, sum_2]
        } else {
            None
        }
    }
}

/// Invert a conditional branch (`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz`) to jump to `tgt`, or nil for unconditional `al`/`nv`.
pub fn xa_be_a64_peep_invert_br(ins: Val, tgt: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") {
        let cc = nth(1, ins);
        if (xa_be_a64_cc_code(cc) >= 14) {
            None
        } else {
            vec![sym("bcond"), xa_be_a64_invert_cc(cc), tgt]
        }
    } else if __xar_case_k == sym("cbz") {
        vec![sym("cbnz"), nth(1, ins), tgt]
    } else if __xar_case_k == sym("cbnz") {
        vec![sym("cbz"), nth(1, ins), tgt]
    } else if __xar_case_k == sym("tbz") {
        vec![sym("tbnz"), nth(1, ins), nth(2, ins), tgt]
    } else if __xar_case_k == sym("tbnz") {
        vec![sym("tbz"), nth(1, ins), nth(2, ins), tgt]
    } else {
        None
    }
}

/// Extract the target label of a conditional branch instruction, or nil.
pub fn xa_be_a64_peep_br_tgt(ins: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") {
        nth(2, ins)
    } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
        nth(3, ins)
    } else {
        None
    }
}

/// Test whether `target-lbl` appears among consecutive leading `(lbl ...)` forms at the front of `xs`.
pub fn xa_be_a64_peep_leading_lbl_p(xs: Val, target_lbl: Val) -> Val {
    if xs.is_none() {
        None
    } else if (!(al_eq(head(head(xs)), sym("lbl")))) {
        None
    } else if (nth(1, head(xs)) == target_lbl) {
        true
    } else {
        xa_be_a64_peep_leading_lbl_p(tail(xs), target_lbl)
    }
}

/// Test whether `ins` unconditionally overwrites all 64 bits of GPR `d` without reading `d`.
pub fn xa_be_a64_peep_kills_gpr_p(ins: Val, d: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") {
        ((nth(1, ins) == d) && (!(nth(2, ins) == d)))
    } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") {
        (nth(1, ins) == d)
    } else if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") {
        ((nth(1, ins) == d) && (!(nth(2, ins) == d)))
    } else {
        None
    }
}

/// Fold two consecutive in-place `add-i`/`sub-i` instructions on GPR `d < 29` when their combined delta fits in `[-4095, 4095]`.
pub fn xa_be_a64_peep_fold_add_add(ins: Val, ins1: Val) -> Val {
    let op2 = head(ins1);
    if (!(al_eq(op2, sym("add-i")) || al_eq(op2, sym("sub-i")))) {
        None
    } else {
        let d = nth(1, ins);
        let rn1 = nth(2, ins);
        if ((!(d < 29)) || (!(rn1 == d)) || (!(nth(1, ins1) == d)) || (!(nth(2, ins1) == d))) {
            None
        } else {
            let d1 = (if al_eq(head(ins), sym("sub-i")) { al_wrap((0 - nth(3, ins))) } else { nth(3, ins) });
            let d2 = (if al_eq(op2, sym("sub-i")) { al_wrap((0 - nth(3, ins1))) } else { nth(3, ins1) });
            let tot = al_wrap((d1 + d2));
            if (tot == 0) {
                sym("nop")
            } else if ((tot > 0) && (tot <= 4095)) {
                vec![sym("add-i"), d, d, tot]
            } else if ((tot < 0) && (tot >= -4095)) {
                vec![sym("sub-i"), d, d, al_wrap((0 - tot))]
            } else {
                None
            }
        }
    }
}

pub fn xa_be_a64_peep_single_gpr_def_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("and-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("lsl-v") || __xar_case_k == sym("lsr-v") || __xar_case_k == sym("asr-v") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("extr") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rbit") || __xar_case_k == sym("clz") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("rev16") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        true
    } else {
        None
    }
}

/// Clean up fallthrough b/cond-br or cond-br-over-b at the tail of acc immediately before label lbl.
pub fn xa_be_a64_peep_trim_acc_lbl(acc: Val, lbl: Val) -> Val {
    if acc.is_none() {
        acc
    } else {
        let p0 = head(acc);
        let op0 = head(p0);
        if (al_eq(op0, sym("b")) && (nth(1, p0) == lbl)) {
            xa_be_a64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if ((al_eq(op0, sym("bcond")) || al_eq(op0, sym("cbz")) || al_eq(op0, sym("cbnz")) || al_eq(op0, sym("tbz")) || al_eq(op0, sym("tbnz"))) && (xa_be_a64_peep_br_tgt(p0) == lbl)) {
            xa_be_a64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if (al_eq(op0, sym("b")) && pairp(tail(acc)) && al_truthy({
    let p1 = head(tail(acc));
    let op1 = head(p1);
    ((al_eq(op1, sym("bcond")) || (al_eq(op1, sym("cbz")) || (al_eq(op1, sym("cbnz")) || (al_eq(op1, sym("tbz")) || al_eq(op1, sym("tbnz")))))) && (xa_be_a64_peep_br_tgt(p1) == lbl))
})) {
            let inv = xa_be_a64_peep_invert_br(head(tail(acc)), nth(1, p0));
            if (!inv.is_none()) {
                cons(inv, tail(tail(acc)))
            } else {
                acc
            }
        } else {
            acc
        }
    }
}

pub fn xa_be_a64_peep_run(xs: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            let lbl = nth(1, ins);
            let acc1 = xa_be_a64_peep_trim_acc_lbl(acc, nth(1, ins));
            if ((!al_truthy(has_jtbl_p)) && al_truthy(xa_be_a64_peep_local_lbl_p(lbl)) && (!ref_m.contains_key(lbl))) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc1))
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc1))
            }
        } else if __xar_case_k == sym("mov-rr") {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if (d == s) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            } else if ((d < 31) && (!(d == 29)) && pairp(r1) && al_truthy(xa_be_a64_peep_kills_gpr_p(head(r1), d))) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            } else if ((d < 31) && (s < 31) && (!copy_m.is_none()) && al_truthy({
    let c1 = xa_be_a64_peep_al_get(d, copy_m);
    let c2 = xa_be_a64_peep_al_get(s, copy_m);
    (((!c1.is_none()) && (c1 == s)) || ((!c2.is_none()) && (c2 == d)))
})) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            } else if ((d < 31) && (s < 31)) {
                let cm1 = cons(cons(d, s), (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(d, copy_m, None) }));
                let am1 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(d, and_m, None) });
                let sm1 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) });
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))
            }
        } else if __xar_case_k == sym("b") {
            if al_truthy(xa_be_a64_peep_leading_lbl_p(r1, nth(1, ins))) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            } else if (pairp(acc) && al_truthy({
    let op0 = head(head(acc));
    (if (al_eq(op0, sym("bcond")) || al_eq(op0, sym("cbz")) || al_eq(op0, sym("cbnz")) || al_eq(op0, sym("tbz")) || al_eq(op0, sym("tbnz"))) { xa_be_a64_peep_leading_lbl_p(r1, xa_be_a64_peep_br_tgt(head(acc))) } else { None })
})) {
                let inv = xa_be_a64_peep_invert_br(head(acc), nth(1, ins));
                if (!inv.is_none()) {
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(inv, tail(acc)))
                } else {
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))
                }
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))
            }
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
            let tgt = xa_be_a64_peep_br_tgt(ins);
            if al_truthy(xa_be_a64_peep_leading_lbl_p(r1, tgt)) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            } else if (pairp(r1) && al_eq(head(head(r1)), sym("b")) && al_truthy(xa_be_a64_peep_leading_lbl_p(tail(r1), tgt))) {
                let inv = xa_be_a64_peep_invert_br(ins, nth(1, head(r1)));
                if (!inv.is_none()) {
                    xa_be_a64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(inv, acc))
                } else {
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
                }
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            }
        } else if __xar_case_k == sym("cmp-i") {
            if ((nth(2, ins) == 0) && (nth(1, ins) < 31) && pairp(r1) && al_eq(head(head(r1)), sym("bcond")) && ((nth(1, head(r1)) == "eq") || (nth(1, head(r1)) == "ne")) && al_truthy(xa_be_a64_peep_flags_dead_after_p(tail(r1)))) {
                let cb = vec![(if (nth(1, head(r1)) == "eq") { sym("cbz") } else { sym("cbnz") }), nth(1, ins), nth(2, head(r1))];
                xa_be_a64_peep_run(cons(cb, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            }
        } else if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") {
            if ((nth(1, ins) == nth(2, ins)) && (nth(3, ins) == 0)) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            } else {
                let aa = (if pairp(r1) { xa_be_a64_peep_fold_add_add(ins, head(r1)) } else { None });
                if al_eq(aa, sym("nop")) {
                    xa_be_a64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                } else if (!aa.is_none()) {
                    xa_be_a64_peep_run(cons(aa, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                } else {
                    let folded = (if pairp(r1) { xa_be_a64_peep_fold_add_load(ins, head(r1)) } else { None });
                    if (!folded.is_none()) {
                        let rd = nth(1, folded);
                        let cm1 = (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(rd, copy_m, None) });
                        let am1 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(rd, and_m, None) });
                        let sm1 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(rd, slot_m, None) });
                        xa_be_a64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(folded, acc))
                    } else {
                        let d = nth(1, ins);
                        let cm1 = (if ((d < 31) && (!copy_m.is_none())) { xa_be_a64_peep_al_del_copy(d, copy_m, None) } else { copy_m });
                        let am1 = (if ((d < 31) && (!and_m.is_none())) { xa_be_a64_peep_al_del_and(d, and_m, None) } else { and_m });
                        let sm1 = (if (nth(2, ins) == 29) { None } else { (if ((d < 31) && (!slot_m.is_none())) { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) } else { slot_m }) });
                        xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
                    }
                }
            }
        } else if __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") {
            let d = nth(1, ins);
            let rn = nth(2, ins);
            if ((d < 31) && (rn < 31)) {
                let sig = vec![rn, op, nth(3, ins), nth(4, ins)];
                let cur = (if and_m.is_none() { None } else { xa_be_a64_peep_al_get(d, and_m) });
                if (cur == sig) {
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                } else {
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(d, copy_m, None) });
                    let am0 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(d, and_m, None) });
                    let am1 = (if (d == rn) { am0 } else { cons(cons(d, sig), am0) });
                    let sm1 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) });
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
                }
            } else if (d < 31) {
                let cm1 = (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(d, copy_m, None) });
                let am1 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(d, and_m, None) });
                let sm1 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) });
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            }
        } else if __xar_case_k == sym("ldur-x") {
            let rt = nth(1, ins);
            let rn = nth(2, ins);
            let off = nth(3, ins);
            if ((rn == 29) && (rt < 31) && (off < 0) && (off >= safe_slot_min)) {
                let cached = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_get(off, slot_m) });
                if ((!cached.is_none()) && (cached == rt)) {
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                } else if (!cached.is_none()) {
                    xa_be_a64_peep_run(cons(vec![sym("mov-rr"), rt, cached], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                } else {
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(rt, copy_m, None) });
                    let am1 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(rt, and_m, None) });
                    let sm0 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(rt, xa_be_a64_peep_al_del_slot_off(off, slot_m, None), None) });
                    let sm1 = (if (rt == 29) { sm0 } else { cons(cons(off, rt), sm0) });
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
                }
            } else {
                let cm1 = (if ((rt < 31) && (!copy_m.is_none())) { xa_be_a64_peep_al_del_copy(rt, copy_m, None) } else { copy_m });
                let am1 = (if ((rt < 31) && (!and_m.is_none())) { xa_be_a64_peep_al_del_and(rt, and_m, None) } else { and_m });
                let sm1 = (if ((rt < 31) && (!slot_m.is_none())) { xa_be_a64_peep_al_del_slot_reg(rt, slot_m, None) } else { slot_m });
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
            }
        } else if __xar_case_k == sym("stur-x") {
            let rt = nth(1, ins);
            let rn = nth(2, ins);
            let off = nth(3, ins);
            if (!(rn == 29)) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            } else if ((off < 0) && (off >= safe_slot_min)) {
                let cached = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_get(off, slot_m) });
                if ((rt < 31) && (!cached.is_none()) && (cached == rt)) {
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                } else {
                    let sm0 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_off(off, slot_m, None) });
                    let sm1 = (if ((rt < 31) && (!(rt == 29))) { cons(cons(off, rt), sm0) } else { sm0 });
                    xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, cons(ins, acc))
                }
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
            }
        } else if __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("v-add") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("v-dup-gpr") || __xar_case_k == sym("v-dup-elt") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-movi0") {
            xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
        } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") {
            if (!(nth(2, ins) == 29)) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
            }
        } else if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
            if ((nth(2, ins) == 29) || (nth(3, ins) == 29)) {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
            } else {
                xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            }
        } else if __xar_case_k == sym("stp-off") {
            xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
        } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("and-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("lsl-v") || __xar_case_k == sym("lsr-v") || __xar_case_k == sym("asr-v") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("extr") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rbit") || __xar_case_k == sym("clz") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("rev16") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
            let d = nth(1, ins);
            let cm1 = (if ((d < 31) && (!copy_m.is_none())) { xa_be_a64_peep_al_del_copy(d, copy_m, None) } else { copy_m });
            let am1 = (if ((d < 31) && (!and_m.is_none())) { xa_be_a64_peep_al_del_and(d, and_m, None) } else { and_m });
            let sm1 = (if (((al_eq(op, sym("add-r")) || al_eq(op, sym("sub-r")) || al_eq(op, sym("add-i12")) || al_eq(op, sym("sub-i12"))) && (nth(2, ins) == 29)) || (al_eq(op, sym("add-r")) && (nth(3, ins) == 29))) { None } else { (if ((d < 31) && (!slot_m.is_none())) { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) } else { slot_m }) });
            xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
        } else {
            xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))
        }
    }
}

pub fn xa_be_a64_peephole_ex(ir_list: Val, safe_slot_min: Val, has_jtbl_p: Val) -> Val {
    if ir_list.is_none() {
        ir_list
    } else {
        let ref_m = xa_be_a64_peep_count_refs(ir_list, HashMap::new());
        xa_be_a64_peep_run(ir_list, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None)
    }
}

/// Run the O(n) local AArch64 IR peephole optimizer before assembly.
pub fn xa_be_a64_peephole(ir_list: Val) -> Val {
    xa_be_a64_peephole_ex(ir_list, -1000000000, true)
}

/// Streaming & packed AArch64 assembler (fn-local ltbl, *-far external widening, NOP=0xd503201f)
/// Initialize a streaming per-function packed AArch64 assembler state `(pos gtbl acc rels widx sdefs)`.
pub fn xa_be_a64_stream_new(start_pos: Val, seed_gtbl: Val) -> Val {
    vec![start_pos, (if seed_gtbl.is_none() { HashMap::new() } else { seed_gtbl }), None, None, 0, None]
}

/// Append `n` AArch64 `NOP` words (`0xd503201f`) for executable alignment padding in packed chunks.
pub fn xa_be_a64_push_nop_words(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_be_a64_push_nop_words(al_wrap((n - 1)), cons(xa_pk_u32(3573751839), acc))
    }
}

/// Collect string labels defined inside a single function so inter-function branches can be identified.
pub fn xa_be_a64_fn_collect_str_lbls(forms: Val, tbl: Val) -> Val {
    if forms.is_none() {
        tbl
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("lbl")) && stringp(nth(1, f))) {
            xa_be_a64_fn_collect_str_lbls(tail(forms), map_put(tbl, nth(1, f), true))
        } else {
            xa_be_a64_fn_collect_str_lbls(tail(forms), tbl)
        }
    }
}

/// Pre-widen conditional branches targeting external string labels to `*-far` so chunk linking only needs 26-bit relocs.
pub fn xa_be_a64_fn_widen_ext_br(forms: Val, fn_str_lbls: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let op = head(f);
        let nf = (if ((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) && stringp(nth(2, f)) && (!(fn_str_lbls.contains_key(nth(2, f))))) { vec![{
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") {
        sym("bcond-far")
    } else if __xar_case_k == sym("cbz") {
        sym("cbz-far")
    } else {
        sym("cbnz-far")
    }
}, nth(1, f), nth(2, f)] } else { (if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && stringp(nth(3, f)) && (!(fn_str_lbls.contains_key(nth(3, f))))) { vec![(if al_eq(op, sym("tbz")) { sym("tbz-far") } else { sym("tbnz-far") }), nth(1, f), nth(2, f), nth(3, f)] } else { f }) });
        xa_be_a64_fn_widen_ext_br(tail(forms), fn_str_lbls, cons(nf, acc))
    }
}

/// Bind numeric labels into function-local `ltbl` and string labels into chunk `fn-gtbl` + export `sdefs`.
pub fn xa_be_a64_fn_bind_pending(pending: Val, pos: Val, vbase: Val, ltbl: Val, fn_gtbl: Val, sdefs: Val) -> Val {
    if pending.is_none() {
        vec![ltbl, fn_gtbl, sdefs]
    } else {
        let nm = head(pending);
        let vaddr = (vbase + pos);
        if numberp(nm) {
            if ltbl.contains_key(nm) {
                panic!("{}", concat("Duplicate AArch64 local label: ", nm.to_string()));
            } else {
                xa_be_a64_fn_bind_pending(tail(pending), pos, vbase, map_put(ltbl, nm, cons(vaddr, true)), fn_gtbl, sdefs)
            }
        } else if fn_gtbl.contains_key(nm) {
            panic!("{}", concat("Duplicate AArch64 label: ", nm.to_string()));
        } else {
            xa_be_a64_fn_bind_pending(tail(pending), pos, vbase, ltbl, map_put(fn_gtbl, nm, cons(vaddr, true)), cons(cons(nm, pos), sdefs))
        }
    }
}

/// Compute per-function instruction offsets and bind local/string labels in streaming packed assembly.
pub fn xa_be_a64_fn_layout_loop(forms: Val, pos: Val, vbase: Val, pending: Val, ltbl: Val, fn_gtbl: Val, sdefs: Val) -> Val {
    if forms.is_none() {
        let bs = xa_be_a64_fn_bind_pending(pending, pos, vbase, ltbl, fn_gtbl, sdefs);
        vec![pos, nth(0, bs), nth(1, bs), nth(2, bs)]
    } else {
        let form = head(forms);
        let op = head(form);
        if al_eq(op, sym("lbl")) {
            xa_be_a64_fn_layout_loop(tail(forms), pos, vbase, cons(nth(1, form), pending), ltbl, fn_gtbl, sdefs)
        } else if (al_eq(op, sym("align8")) || al_eq(op, sym("align16"))) {
            let pad = xa_be_a64_align_pad(pos, (if al_eq(op, sym("align16")) { 16 } else { 8 }));
            xa_be_a64_fn_layout_loop(tail(forms), (pos + pad), vbase, pending, ltbl, fn_gtbl, sdefs)
        } else if al_eq(op, sym("zeros")) {
            let cnt = nth(1, form);
            let sz = (if (cnt > 0) { xa_be_a64_align_up(cnt, 4) } else { 0 });
            xa_be_a64_fn_layout_loop(tail(forms), (pos + sz), vbase, pending, ltbl, fn_gtbl, sdefs)
        } else {
            if (!((pos & 3) == 0)) {
                panic!("{}", concat("Unaligned AArch64 instruction at ", pos.to_string()));
            } else {
                let sz = (if (al_eq(op, sym("adr-lbl")) || al_eq(op, sym("bcond-far")) || al_eq(op, sym("cbz-far")) || al_eq(op, sym("cbnz-far")) || al_eq(op, sym("tbz-far")) || al_eq(op, sym("tbnz-far"))) { 8 } else { 4 });
                let bs = xa_be_a64_fn_bind_pending(pending, pos, vbase, ltbl, fn_gtbl, sdefs);
                xa_be_a64_fn_layout_loop(tail(forms), (pos + sz), vbase, None, nth(0, bs), nth(1, bs), nth(2, bs))
            }
        }
    }
}

/// Check whether any function-local `tbz`/`tbnz` exceeds ±32 KiB during streaming function layout.
pub fn xa_be_a64_fn_has_oob_tbz_p(forms: Val, pos: Val, vbase: Val, ltbl: Val, fn_gtbl: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let form = head(forms);
        let op = head(form);
        let sz = (if al_eq(op, sym("zeros")) { (if (nth(1, form) > 0) { xa_be_a64_align_up(nth(1, form), 4) } else { 0 }) } else { xa_be_a64_form_size(form, pos) });
        if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && al_truthy({
    let lbl = nth(3, form);
    let tbl = (if numberp(lbl) { ltbl } else { fn_gtbl });
    let delta = (xa_be_a64_lookup_lbl(lbl, tbl, true) - (vbase + pos));
    ((delta < -32768) || (delta >= 32768))
})) {
            true
        } else {
            xa_be_a64_fn_has_oob_tbz_p(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl)
        }
    }
}

/// Widen out-of-range function-local `bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` to `*-far` in streaming assembly.
pub fn xa_be_a64_fn_widen_bcond_loop(forms: Val, pos: Val, vbase: Val, ltbl: Val, fn_gtbl: Val, changed: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(changed, reverse(acc))
    } else {
        let form = head(forms);
        let op = head(form);
        let sz = (if al_eq(op, sym("zeros")) { (if (nth(1, form) > 0) { xa_be_a64_align_up(nth(1, form), 4) } else { 0 }) } else { xa_be_a64_form_size(form, pos) });
        if (al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) {
            let lbl = nth(2, form);
            let tbl = (if numberp(lbl) { ltbl } else { fn_gtbl });
            let tgt = xa_be_a64_lookup_lbl(lbl, tbl, true);
            let delta = (tgt - (vbase + pos));
            if ((delta < -1048576) || (delta >= 1048576)) {
                let far_op = {
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") {
        sym("bcond-far")
    } else if __xar_case_k == sym("cbz") {
        sym("cbz-far")
    } else {
        sym("cbnz-far")
    }
};
                xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, true, cons(vec![far_op, nth(1, form), lbl], acc))
            } else {
                xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, changed, cons(form, acc))
            }
        } else if (al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) {
            let lbl = nth(3, form);
            let tbl = (if numberp(lbl) { ltbl } else { fn_gtbl });
            let tgt = xa_be_a64_lookup_lbl(lbl, tbl, true);
            let delta = (tgt - (vbase + pos));
            if ((delta < -32768) || (delta >= 32768)) {
                let far_op = (if al_eq(op, sym("tbz")) { sym("tbz-far") } else { sym("tbnz-far") });
                xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, true, cons(vec![far_op, nth(1, form), nth(2, form), lbl], acc))
            } else {
                xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, changed, cons(form, acc))
            }
        } else {
            xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, changed, cons(form, acc))
        }
    }
}

/// Run per-function layout + branch-widening fixpoint using split local/global label tables.
pub fn xa_be_a64_fn_layout_fixpoint(forms: Val, start_pos: Val, vbase: Val, gtbl: Val, sdefs: Val) -> Val {
    let lay = xa_be_a64_fn_layout_loop(forms, start_pos, vbase, None, HashMap::new(), gtbl, sdefs);
    let end_pos = nth(0, lay);
    let ltbl = nth(1, lay);
    let fn_gtbl = nth(2, lay);
    let sdefs1 = nth(3, lay);
    let span = (end_pos - start_pos);
    if (span < 32768) {
        vec![end_pos, ltbl, fn_gtbl, sdefs1, forms]
    } else if ((span < 1048576) && (!(al_truthy(xa_be_a64_fn_has_oob_tbz_p(forms, start_pos, vbase, ltbl, fn_gtbl))))) {
        vec![end_pos, ltbl, fn_gtbl, sdefs1, forms]
    } else {
        let wr = xa_be_a64_fn_widen_bcond_loop(forms, start_pos, vbase, ltbl, fn_gtbl, None, None);
        if al_truthy(head(wr)) {
            xa_be_a64_fn_layout_fixpoint(tail(wr), start_pos, vbase, gtbl, sdefs)
        } else {
            vec![end_pos, ltbl, fn_gtbl, sdefs1, forms]
        }
    }
}

/// Encode a `B`/`BL` immediately when its target is already known, else emit a placeholder + `'b26` relocation.
pub fn xa_be_a64_fn_enc_rel_br(base: Val, lbl: Val, pc_vaddr: Val, ltbl: Val, gtbl: Val, widx: Val, acc: Val, rels: Val) -> Val {
    let is_num = numberp(lbl);
    let tbl = (if al_truthy(is_num) { ltbl } else { gtbl });
    if (al_truthy(is_num) || tbl.contains_key(lbl)) {
        let w = xa_be_a64_branch_word(base, lbl, pc_vaddr, tbl);
        cons(cons(xa_pk_u32(w), acc), rels)
    } else {
        cons(cons(xa_pk_u32(0), acc), cons(vec![sym("b26"), widx, lbl, base], rels))
    }
}

/// Encode one laid-out function into packed 32-bit instruction words plus deferred `'b26`/`'adrp2` relocations.
pub fn xa_be_a64_fn_encode_loop(forms: Val, pos: Val, vbase: Val, ltbl: Val, gtbl: Val, acc: Val, rels: Val, widx: Val) -> Val {
    if forms.is_none() {
        vec![acc, rels, widx]
    } else {
        let form = head(forms);
        let op = head(form);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            xa_be_a64_fn_encode_loop(tail(forms), pos, vbase, ltbl, gtbl, acc, rels, widx)
        } else if __xar_case_k == sym("align8") || __xar_case_k == sym("align16") {
            let pad = xa_be_a64_align_pad(pos, (if al_eq(op, sym("align16")) { 16 } else { 8 }));
            let nw = al_div(pad, 4);
            xa_be_a64_fn_encode_loop(tail(forms), (pos + pad), vbase, ltbl, gtbl, xa_be_a64_push_nop_words(nw, acc), rels, al_wrap((widx + nw)))
        } else if __xar_case_k == sym("zeros") {
            let cnt = nth(1, form);
            let nw = (if (cnt > 0) { al_div(xa_be_a64_align_up(cnt, 4), 4) } else { 0 });
            xa_be_a64_fn_encode_loop(tail(forms), (pos + al_wrap((nw * 4))), vbase, ltbl, gtbl, xa_be_a64_push_nop_words(nw, acc), rels, al_wrap((widx + nw)))
        } else if __xar_case_k == sym("adr-lbl") {
            let albl = nth(2, form);
            let arel = (if numberp(albl) { vec![sym("adrp2-off"), widx, (xa_be_a64_lookup_lbl(albl, ltbl, None) - vbase), nth(1, form)] } else { vec![sym("adrp2"), widx, albl, nth(1, form)] });
            xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, cons(xa_pk_u32(0), cons(xa_pk_u32(0), acc)), cons(arel, rels), al_wrap((widx + 2)))
        } else if __xar_case_k == sym("bcond-far") {
            let cc = nth(1, form);
            let lbl = nth(2, form);
            let c = xa_be_a64_cc_code(cc);
            if (c >= 14) {
                let pr = xa_be_a64_fn_enc_rel_br(335544320, lbl, (vbase + pos), ltbl, gtbl, widx, acc, rels);
                xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, cons(xa_pk_u32(3573751839), head(pr)), tail(pr), al_wrap((widx + 2)))
            } else {
                let inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(cc));
                let w0 = xa_be_a64_u32((1409286144 | (al_wrap((2 << 5)) | inv)));
                let pr = xa_be_a64_fn_enc_rel_br(335544320, lbl, ((vbase + pos) + 4), ltbl, gtbl, al_wrap((widx + 1)), cons(xa_pk_u32(w0), acc), rels);
                xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2)))
            }
        } else if __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz-far") {
            let inv_base = (if al_eq(op, sym("cbnz-far")) { 3019898880 } else { 3036676096 });
            let r = xa_be_a64_chk_reg31(nth(1, form), "cbz rt");
            let w0 = xa_be_a64_u32((inv_base | (al_wrap((2 << 5)) | r)));
            let pr = xa_be_a64_fn_enc_rel_br(335544320, nth(2, form), ((vbase + pos) + 4), ltbl, gtbl, al_wrap((widx + 1)), cons(xa_pk_u32(w0), acc), rels);
            xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2)))
        } else if __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz-far") {
            let inv_base = (if al_eq(op, sym("tbnz-far")) { 905969664 } else { 922746880 });
            let b = xa_be_a64_chk_u(nth(2, form), 63, "tbz bit");
            let b5 = (b >> 5);
            let b40 = (b & 31);
            let r = xa_be_a64_chk_reg31(nth(1, form), "tbz rt");
            let w0 = xa_be_a64_u32((inv_base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((2 << 5)) | r)))));
            let pr = xa_be_a64_fn_enc_rel_br(335544320, nth(3, form), ((vbase + pos) + 4), ltbl, gtbl, al_wrap((widx + 1)), cons(xa_pk_u32(w0), acc), rels);
            xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2)))
        } else if __xar_case_k == sym("b") || __xar_case_k == sym("bl") {
            let base = (if al_eq(op, sym("b")) { 335544320 } else { 2483027968 });
            let pr = xa_be_a64_fn_enc_rel_br(base, nth(1, form), (vbase + pos), ltbl, gtbl, widx, acc, rels);
            xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 1)))
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") {
            let lbl = nth(2, form);
            let tbl = (if numberp(lbl) { ltbl } else { gtbl });
            let w = xa_be_a64_inst_word(form, (vbase + pos), tbl);
            xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, cons(xa_pk_u32(w), acc), rels, al_wrap((widx + 1)))
        } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
            let lbl = nth(3, form);
            let tbl = (if numberp(lbl) { ltbl } else { gtbl });
            let w = xa_be_a64_inst_word(form, (vbase + pos), tbl);
            xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, cons(xa_pk_u32(w), acc), rels, al_wrap((widx + 1)))
        } else {
            let w = xa_be_a64_inst_word(form, (vbase + pos), None);
            xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, cons(xa_pk_u32(w), acc), rels, al_wrap((widx + 1)))
        }
    }
}

/// Assemble one function's IR into a streaming chunk (external branch widening, fixpoint layout, and encoding).
pub fn xa_be_a64_stream_add_fn_ir(forms: Val, vbase: Val, sst: Val) -> Val {
    let pos = nth(0, sst);
    let gtbl = nth(1, sst);
    let acc = nth(2, sst);
    let rels = nth(3, sst);
    let widx = nth(4, sst);
    let sdefs = nth(5, sst);
    let fn_str_lbls = xa_be_a64_fn_collect_str_lbls(forms, HashMap::new());
    let pforms = xa_be_a64_fn_widen_ext_br(forms, fn_str_lbls, None);
    let lay = xa_be_a64_fn_layout_fixpoint(pforms, pos, vbase, gtbl, sdefs);
    let end_pos = nth(0, lay);
    let ltbl = nth(1, lay);
    let gtbl1 = nth(2, lay);
    let sdefs1 = nth(3, lay);
    let wforms = nth(4, lay);
    let enc = xa_be_a64_fn_encode_loop(wforms, pos, vbase, ltbl, gtbl1, acc, rels, widx);
    vec![end_pos, gtbl1, nth(0, enc), nth(1, enc), nth(2, enc), sdefs1]
}

/// Pad a streaming code chunk to 16-byte alignment with NOPs and pack its words into an `i64-vec`.
pub fn xa_be_a64_stream_finish_chunk(sst: Val) -> Val {
    let cpos0 = nth(0, sst);
    let acc0 = nth(2, sst);
    let cpad = xa_be_a64_align_pad(cpos0, 16);
    let nw = al_div(cpad, 4);
    let cpos = (cpos0 + cpad);
    let acc1 = xa_be_a64_push_nop_words(nw, acc0);
    let pvec = reverse(acc1).clone();
    let rels = reverse(nth(3, sst));
    let sdefs = reverse(nth(5, sst));
    vec![cpos, pvec, rels, sdefs]
}

/// Shift a chunk's relative string label offsets by its final virtual base address into the global symbol table.
pub fn xa_be_a64_shift_sdefs(sdefs: Val, cvbase: Val, gtbl: Val) -> Val {
    if sdefs.is_none() {
        gtbl
    } else {
        let ent = head(sdefs);
        let nm = head(ent);
        let vaddr = (cvbase + tail(ent));
        if gtbl.contains_key(nm) {
            panic!("{}", concat("Duplicate AArch64 label: ", nm.to_string()));
        } else {
            xa_be_a64_shift_sdefs(tail(sdefs), cvbase, map_put(gtbl, nm, cons(vaddr, true)))
        }
    }
}

/// Place all parallel-compiled packed code chunks contiguously starting at `code-off` and build the global symbol table.
pub fn xa_be_a64_shift_chunks_loop(chunks: Val, pos: Val, vbase: Val, gtbl: Val, rev_placed: Val) -> Val {
    if chunks.is_none() {
        vec![pos, gtbl, reverse(rev_placed)]
    } else {
        let ch = head(chunks);
        let cpos = nth(0, ch);
        let pvec = nth(1, ch);
        let rels = nth(2, ch);
        let sdefs = nth(3, ch);
        let cvbase = (vbase + pos);
        let gtbl1 = xa_be_a64_shift_sdefs(sdefs, cvbase, gtbl);
        xa_be_a64_shift_chunks_loop(tail(chunks), (pos + cpos), vbase, gtbl1, cons(vec![pvec, rels, cvbase], rev_placed))
    }
}

/// Resolve a chunk's `'b26`, `'adrp2`, and `'adrp2-off` relocations into `(word-idx, patched-u32)` pairs.
pub fn xa_be_a64_resolve_rels_loop(rels: Val, cvbase: Val, tbl3: Val, racc: Val) -> Val {
    if rels.is_none() {
        reverse(racc).clone()
    } else {
        let rel = head(rels);
        let kind = nth(0, rel);
        let widx = nth(1, rel);
        let lbl = nth(2, rel);
        let extra = nth(3, rel);
        let pc = (cvbase + al_wrap((widx * 4)));
        if al_eq(kind, sym("b26")) {
            let tgt = xa_be_a64_lookup_lbl(lbl, tbl3, true);
            let w = xa_be_a64_branch_delta_word(extra, (tgt - pc), lbl);
            xa_be_a64_resolve_rels_loop(tail(rels), cvbase, tbl3, cons(xa_pk_u32(w), cons(widx, racc)))
        } else if al_eq(kind, sym("adrp2-off")) {
            let ws = xa_be_a64_adrp_words_addr(extra, (cvbase + lbl), pc);
            xa_be_a64_resolve_rels_loop(tail(rels), cvbase, tbl3, cons(xa_pk_u32(tail(ws)), cons(al_wrap((widx + 1)), cons(xa_pk_u32(head(ws)), cons(widx, racc)))))
        } else {
            let ws = xa_be_a64_adrp_words(extra, lbl, pc, tbl3);
            xa_be_a64_resolve_rels_loop(tail(rels), cvbase, tbl3, cons(xa_pk_u32(tail(ws)), cons(al_wrap((widx + 1)), cons(xa_pk_u32(head(ws)), cons(widx, racc)))))
        }
    }
}

/// Attach each placed code chunk's resolved relocation patch vector for streaming ELF emission.
pub fn xa_be_a64_push_resolved_chunks(placed: Val, tbl3: Val, acc: Val) -> Val {
    if placed.is_none() {
        acc
    } else {
        let pl = head(placed);
        let pvec = nth(0, pl);
        let rels = nth(1, pl);
        let cvbase = nth(2, pl);
        let acc1 = (if (pvec.len() == 0) { acc } else { cons(vec![pvec, xa_be_a64_resolve_rels_loop(rels, cvbase, tbl3, None)], acc) });
        xa_be_a64_push_resolved_chunks(tail(placed), tbl3, acc1)
    }
}

/// Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a 2-segment static ELF64 image;
/// `jit-note-p` adds a third PT_NOTE PHDR carrying the `A64_AIR_JIT_V01` capability note (code then starts at 272).
pub fn xa_be_a64_par_merge_packed_opts(code_chunks: Val, data_forms: Val, bss_size: Val, jit_note_p: Val) -> Val {
    let vbase = 4194304;
    let code_off = (if al_truthy(jit_note_p) { xa_elf_air_jit_code_off() } else { 176 });
    let sh = xa_be_a64_shift_chunks_loop(code_chunks, code_off, vbase, HashMap::new(), None);
    let code_end = nth(0, sh);
    let tbl1 = nth(1, sh);
    let placed = nth(2, sh);
    let data_off = xa_be_a64_align_up(code_end, 65536);
    let data_vaddr = (vbase + data_off);
    let dlay = xa_be_a64_layout_loop(data_forms, 0, data_vaddr, None, tbl1);
    let data_sz = head(dlay);
    let tbl2 = tail(dlay);
    let bss_pad = xa_be_a64_align_pad(data_sz, 8);
    let bss_vaddr = ((data_vaddr + data_sz) + bss_pad);
    let tbl3 = map_put(tbl2, "xa_bss_base", cons(bss_vaddr, None));
    let entry = xa_be_a64_lookup_lbl("_start", tbl3, true);
    let dmemsz = ((data_sz + bss_pad) + bss_size);
    let r0 = xa_be_a64_push_ehdr(entry, (if al_truthy(jit_note_p) { 3 } else { 2 }), None);
    let r1 = xa_be_a64_push_phdr(5, 0, vbase, code_end, code_end, 65536, r0);
    let r2 = xa_be_a64_push_phdr(6, data_off, data_vaddr, data_sz, dmemsz, 65536, r1);
    let r2b = (if al_truthy(jit_note_p) { xa_push_air_jit_note_raw(vbase, concat("A64_AIR_", "JIT_V01"), r2) } else { r2 });
    let r3 = xa_be_a64_push_resolved_chunks(placed, tbl3, r2b);
    let gap = (data_off - code_end);
    let r4 = xa_push_zeros_raw(gap, r3);
    let r5 = xa_be_a64_encode_loop(data_forms, 0, data_vaddr, tbl3, r4);
    let tot_bytes = (data_off + data_sz);
    cons(tot_bytes, reverse(r5))
}

/// Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a plain 2-PHDR static ELF64 image.
pub fn xa_be_a64_par_merge_packed(code_chunks: Val, data_forms: Val, bss_size: Val) -> Val {
    xa_be_a64_par_merge_packed_opts(code_chunks, data_forms, bss_size, None)
}

/// Single-segment compatibility wrapper (for origin/arm64-style form lists)
/// Translate legacy/origin-style AArch64 mnemonic aliases (`label`, `adr`, `ldr`, `add`, etc.) to internal IR forms.
pub fn xa_be_a64_norm_raw_form(f: Val) -> Val {
    let op = head(f);
    let __xar_case_k = op;
    if __xar_case_k == sym("label") {
        vec![sym("lbl"), nth(1, f)]
    } else if __xar_case_k == sym("adr") {
        vec![sym("adr-lbl"), nth(1, f), nth(2, f)]
    } else if __xar_case_k == sym("adr-far") {
        vec![sym("adr-lbl"), nth(1, f), nth(2, f)]
    } else if __xar_case_k == sym("u64-address") {
        vec![sym("u64-lbl"), nth(1, f), nth(2, f)]
    } else if __xar_case_k == sym("cmp") {
        vec![sym("cmp-r"), nth(1, f), nth(2, f)]
    } else if __xar_case_k == sym("add") {
        vec![sym("add-r"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("adds") {
        vec![sym("adds-r"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("sub") {
        vec![sym("sub-r"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("and") {
        vec![sym("and-r"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("orr") {
        vec![sym("orr-r"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("eor") {
        vec![sym("eor-r"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("ldr") {
        vec![sym("ldr-x"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("str") {
        vec![sym("str-x"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("ldrb") {
        vec![sym("ldr-b"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("strb") {
        vec![sym("str-b"), nth(1, f), nth(2, f), nth(3, f)]
    } else if __xar_case_k == sym("movz") {
        vec![sym("movz"), nth(1, f), nth(2, f), 0]
    } else if __xar_case_k == sym("movk") {
        vec![sym("movk"), nth(1, f), nth(2, f), al_div(nth(3, f), 16)]
    } else {
        f
    }
}

/// Normalize a list of legacy raw AArch64 assembly forms.
pub fn xa_be_a64_norm_raw_forms(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        reverse(acc)
    } else {
        xa_be_a64_norm_raw_forms(tail(fs), cons(xa_be_a64_norm_raw_form(head(fs)), acc))
    }
}

/// Emit a minimal single-segment (RX) Linux AArch64 ELF64 binary from raw assembly forms (compatibility/tests).
pub fn xa_be_a64_emit_raw_elf(forms: Val) -> Val {
    xa_be_a64_emit_raw_elf_nfs(xa_be_a64_norm_raw_forms(forms, None))
}

/// Emit the single-segment raw ELF of already-normalized (internal-mnemonic) forms.
pub fn xa_be_a64_emit_raw_elf_nfs(nfs: Val) -> Val {
    let vbase = 4194304;
    let code_off = 120;
    let cinfo = xa_be_a64_layout_code_fixpoint(nfs, code_off, vbase);
    let sz = nth(0, cinfo);
    let lbls = nth(1, cinfo);
    let wforms = nth(2, cinfo);
    let entry = xa_be_a64_lookup_lbl("_start", lbls, true);
    let __th_1 = None;
    let __th_2 = xa_be_a64_push_ehdr(entry, 1, __th_1);
    let __th_3 = xa_be_a64_push_phdr(5, 0, vbase, sz, sz, 65536, __th_2);
    let __th_4 = xa_be_a64_encode_loop(wforms, code_off, vbase, lbls, __th_3);
    let __th_5 = reverse(__th_4);
    cons(sz, __th_5)
}

/// Test support for tests/run_air_m5a_selftest.aln: compile the privileged `(air-module ...)` form that heads `forms`
/// (full RA, or the fast RA after a leading `(fast-ra)` form) and emit a raw ELF of the remaining raw driver forms
/// (which define `_start`) followed by the compiled code, which skips the legacy raw-form normalization (its
/// `movz`/`movk` operands are already internal). Raises on a parse or compile error.
pub fn xa_be_a64_emit_air_raw_elf(forms: Val) -> Val {
    let fast_p = (head(forms) == vec![sym("fast-ra")]);
    let fs = (if al_truthy(fast_p) { tail(forms) } else { forms });
    let pr = xa_air_parse_mod(head(fs));
    let cr = (if al_truthy(head(pr)) { xa_be_a64_compile_mod_opts(tail(pr), HashMap::new(), xa_cmod_new(), fast_p, true) } else { xa_air_err(concat("parse: ", tail(pr).to_string())) });
    if al_truthy(xa_air_err_p(cr)) {
        panic!("{}", concat("xa-be-a64-emit-air-raw-elf: ", tail(cr).to_string()));
    } else {
        xa_be_a64_emit_raw_elf_nfs(xa_append_fast(xa_be_a64_norm_raw_forms(tail(fs), None), xa_be_a64_neon_cat_irs(nth(0, tail(cr)), None)))
    }
}

/// Return the 38 caller-saved AArch64 registers (x0..x15, d0..d7, d16..d29) clobbered across calls.
pub fn xa_be_a64_c_clobbers() -> XaBeA64StrList {
    vec!["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "d16", "d17", "d18", "d19", "d20", "d21", "d22", "d23", "d24", "d25", "d26", "d27", "d28", "d29"]
}

/// Identify runtime functions using the variadic `(x0=argc, x1=argv_ptr)` ABI rather than fixed arg regs.
pub fn xa_be_a64_rt_variadic_p(rt_name: String) -> bool {
    ((rt_name == "rt_b_vec") || ((rt_name == "rt_b_list") || ((rt_name == "rt_b_append") || ((rt_name == "rt_b_string_append") || ((rt_name == "rt_b_print") || ((rt_name == "rt_b_print_err") || ((rt_name == "rt_b_funcall") || ((rt_name == "rt_b_apply") || ((rt_name == "rt_b_error") || ((rt_name == "rt_b_add") || ((rt_name == "rt_b_sub") || ((rt_name == "rt_b_mul") || ((rt_name == "rt_b_fx_sub_v") || ((rt_name == "rt_b_xa_jit_sandbox") || ((rt_name == "rt_b_xa_jit_sandbox_stats") || (rt_name == "rt_b_xa_jit_sandbox_isolated"))))))))))))))))
}

/// Whitelist runtime helpers proven not to allocate or trigger GC so call.rt sites need no safepoint.
pub fn xa_be_a64_rt_nogc_p(rt_name: String) -> bool {
    ((rt_name == "rt_b_fx_add") || ((rt_name == "rt_b_fx_sub") || ((rt_name == "rt_b_fx_mul") || ((rt_name == "rt_b_fx_div") || ((rt_name == "rt_b_fx_mod") || ((rt_name == "rt_b_fx_lt") || ((rt_name == "rt_b_fx_gt") || ((rt_name == "rt_b_fx_le") || ((rt_name == "rt_b_fx_ge") || ((rt_name == "rt_b_fx_eq") || ((rt_name == "rt_b_fxand") || ((rt_name == "rt_b_fxor") || ((rt_name == "rt_b_fxxor") || ((rt_name == "rt_b_fxshl") || ((rt_name == "rt_b_fxshr") || ((rt_name == "rt_b_fx_sub_v") || ((rt_name == "rt_b_null") || ((rt_name == "rt_b_not") || ((rt_name == "rt_b_pairp") || ((rt_name == "rt_b_symbolp") || ((rt_name == "rt_b_stringp") || ((rt_name == "rt_b_numberp") || ((rt_name == "rt_b_functionp") || ((rt_name == "rt_b_vecp") || ((rt_name == "rt_b_mapp") || ((rt_name == "rt_b_pidp") || ((rt_name == "rt_b_slicep") || ((rt_name == "rt_b_futurep") || ((rt_name == "rt_b_f64p") || ((rt_name == "rt_b_f64_vecp") || ((rt_name == "rt_b_i64_vecp") || ((rt_name == "rt_b_f32_vecp") || ((rt_name == "rt_b_i32_vecp") || ((rt_name == "rt_b_u8_vecp") || ((rt_name == "rt_b_eq") || ((rt_name == "rt_b_equal") || ((rt_name == "rt_equal_bool") || ((rt_name == "rt_cmp") || ((rt_name == "rt_cmp_i") || ((rt_name == "rt_b_len") || ((rt_name == "rt_b_length") || ((rt_name == "rt_b_vec_len") || ((rt_name == "rt_b_string_length") || ((rt_name == "rt_b_slice_len") || ((rt_name == "rt_b_map_len") || ((rt_name == "rt_b_f64_vec_len") || ((rt_name == "rt_b_i64_vec_len") || ((rt_name == "rt_b_f32_vec_len") || ((rt_name == "rt_b_i32_vec_len") || ((rt_name == "rt_b_u8_vec_len") || ((rt_name == "rt_b_char_code") || ((rt_name == "rt_b_char_code_at") || ((rt_name == "rt_b_string_eq_at") || ((rt_name == "rt_b_string_find") || ((rt_name == "rt_b_f64_lt") || ((rt_name == "rt_b_f64_gt") || ((rt_name == "rt_b_f64_eq") || ((rt_name == "rt_b_i32_vec_ref") || ((rt_name == "rt_b_u8_vec_ref") || ((rt_name == "rt_b_u8_vec_find") || ((rt_name == "rt_b_u8_vec_sum") || ((rt_name == "rt_b_slice_ref") || ((rt_name == "rt_b_slice_eq") || ((rt_name == "rt_slice_chk") || ((rt_name == "rt_map_get_str_range") || ((rt_name == "rt_str_range_eq") || ((rt_name == "rt_b_map_has") || ((rt_name == "rt_b_map_get") || ((rt_name == "rt_b_map_get_raw") || ((rt_name == "rt_b_map_has_raw") || ((rt_name == "rt_b_map_get_sym_raw") || ((rt_name == "rt_b_map_has_sym_raw") || ((rt_name == "rt_b_bytes_byte") || ((rt_name == "rt_b_bytes_u32_at") || ((rt_name == "rt_b_bytes_find_byte") || ((rt_name == "rt_b_bytes_skip_ws") || ((rt_name == "rt_b_unix_close") || ((rt_name == "rt_rem_slot") || ((rt_name == "rt_arena_enter") || ((rt_name == "rt_arena_exit_mv") || ((rt_name == "rt_arena_unwind_to") || ((rt_name == "rt_arena_unwind_to_depth") || ((rt_name == "rt_f64_unbox") || ((rt_name == "rt_val_to_i64") || ((rt_name == "rt_val_to_raw_i64") || ((rt_name == "rt_b_recv_stash_take") || ((rt_name == "rt_b_recv_stash_put") || ((rt_name == "rt_b_recv_deadline") || ((rt_name == "rt_b_lt") || ((rt_name == "rt_b_gt") || ((rt_name == "rt_b_le") || ((rt_name == "rt_b_ge") || ((rt_name == "rt_b_num_eq") || ((rt_name == "rt_b_nth") || ((rt_name == "rt_f64_both") || ((rt_name == "rt_big_cmp_abs") || ((rt_name == "rt_el_core") || ((rt_name == "rt_ryu_ent_mv") || ((rt_name == "rt_ryu_format") || (rt_name == "rt_sha256_blocks_shani"))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))
}

/// Lookup table for 0- and 1-argument fixed-arity AArch64 runtime helpers (delegates >=2 to -2).
pub fn xa_be_a64_rt_fixed_arity_1(rt_name: Val) -> Val {
    if ((rt_name == "rt_b_make_map") || (rt_name == "rt_b_read_line") || (rt_name == "rt_b_cli_args") || (rt_name == "rt_b_sys_argv") || (rt_name == "rt_b_sys_time_ns") || (rt_name == "rt_b_sys_getcwd") || (rt_name == "rt_b_self") || (rt_name == "rt_b_recv") || (rt_name == "rt_b_recv_stash_take") || (rt_name == "rt_arena_enter") || (rt_name == "rt_arena_exit_mv")) {
        0
    } else if ((rt_name == "rt_b_car") || (rt_name == "rt_b_cdr") || (rt_name == "rt_b_cadr") || (rt_name == "rt_b_cddr") || (rt_name == "rt_b_caar") || (rt_name == "rt_b_cdar") || (rt_name == "rt_b_null") || (rt_name == "rt_b_not") || (rt_name == "rt_b_pairp") || (rt_name == "rt_b_symbolp") || (rt_name == "rt_b_stringp") || (rt_name == "rt_b_numberp") || (rt_name == "rt_b_functionp") || (rt_name == "rt_b_vecp") || (rt_name == "rt_b_mapp") || (rt_name == "rt_b_pidp") || (rt_name == "rt_b_slicep") || (rt_name == "rt_b_futurep") || (rt_name == "rt_b_f64p") || (rt_name == "rt_b_f64_vecp") || (rt_name == "rt_b_i64_vecp") || (rt_name == "rt_b_f32_vecp") || (rt_name == "rt_b_i32_vecp") || (rt_name == "rt_b_u8_vecp") || (rt_name == "rt_b_len") || (rt_name == "rt_b_length") || (rt_name == "rt_b_vec_len") || (rt_name == "rt_b_string_length") || (rt_name == "rt_b_slice_len") || (rt_name == "rt_b_map_len") || (rt_name == "rt_b_map_keys") || (rt_name == "rt_b_map_from_pairs") || (rt_name == "rt_b_reverse") || (rt_name == "rt_b_str") || (rt_name == "rt_b_sym") || (rt_name == "rt_b_int") || (rt_name == "rt_b_char_code") || (rt_name == "rt_b_string_downcase") || (rt_name == "rt_b_string_to_symbol") || (rt_name == "rt_b_symbol_to_string") || (rt_name == "rt_b_string_to_number") || (rt_name == "rt_b_number_to_string") || (rt_name == "rt_b_f64") || (rt_name == "rt_b_f64_to_int") || (rt_name == "rt_b_f64_to_str") || (rt_name == "rt_f64_to_str_raw") || (rt_name == "rt_b_f64_sqrt") || (rt_name == "rt_b_format_sexp") || (rt_name == "rt_b_format_program") || (rt_name == "rt_b_parse_lisp") || (rt_name == "rt_b_sha256") || (rt_name == "rt_b_read_file") || (rt_name == "rt_b_mmap_file") || (rt_name == "rt_b_write_stdout") || (rt_name == "rt_b_sys_stat") || (rt_name == "rt_b_sys_lstat") || (rt_name == "rt_b_sys_readlink") || (rt_name == "rt_b_sys_mkdir") || (rt_name == "rt_b_sys_unlink") || (rt_name == "rt_b_sys_readdir") || (rt_name == "rt_b_xa_try") || (rt_name == "rt_b_force") || (rt_name == "rt_b_future") || (rt_name == "rt_b_par_run") || (rt_name == "rt_b_monitor") || (rt_name == "rt_b_recv_timeout") || (rt_name == "rt_b_recv_deadline") || (rt_name == "rt_b_recv_mbox_raw") || (rt_name == "rt_b_recv_stash_put") || (rt_name == "rt_b_unix_listen") || (rt_name == "rt_b_unix_accept") || (rt_name == "rt_b_unix_connect") || (rt_name == "rt_b_unix_read_line") || (rt_name == "rt_b_unix_close") || (rt_name == "rt_b_proc_spawn") || (rt_name == "rt_b_proc_read_line") || (rt_name == "rt_b_proc_wait") || (rt_name == "rt_b_bytes_byte") || (rt_name == "rt_b_bytes_u32") || (rt_name == "rt_b_bytes_u64") || (rt_name == "rt_b_bytes_concat") || (rt_name == "rt_b_slice_to_string") || (rt_name == "rt_b_slice_to_symbol") || (rt_name == "rt_b_f64_vec_from_list") || (rt_name == "rt_b_f64_vec_len") || (rt_name == "rt_b_f64_vec_sum") || (rt_name == "rt_b_i64_vec_from_list") || (rt_name == "rt_b_i64_vec_len") || (rt_name == "rt_b_i64_vec_sum") || (rt_name == "rt_b_f32_vec_from_list") || (rt_name == "rt_b_f32_vec_len") || (rt_name == "rt_b_f32_vec_sum") || (rt_name == "rt_b_i32_vec_from_list") || (rt_name == "rt_b_i32_vec_len") || (rt_name == "rt_b_i32_vec_sum") || (rt_name == "rt_b_u8_vec_from_list") || (rt_name == "rt_b_u8_vec_len") || (rt_name == "rt_b_u8_vec_sum") || (rt_name == "rt_alloc") || (rt_name == "rt_neg") || (rt_name == "rt_arena_exit") || (rt_name == "rt_f64_unbox") || (rt_name == "rt_f64_box") || (rt_name == "rt_f64_box_slow") || (rt_name == "rt_val_to_i64") || (rt_name == "rt_val_to_raw_i64") || (rt_name == "rt_i64_to_val") || (rt_name == "rt_u64_to_val") || (rt_name == "rt_fbip_reverse") || (rt_name == "rt_sb_longjmp") || (rt_name == "rt_unwind_return")) {
        1
    } else {
        xa_be_a64_rt_fixed_arity_2(rt_name)
    }
}

/// Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity AArch64 runtime helpers, or -1 if unknown.
pub fn xa_be_a64_rt_fixed_arity_2(rt_name: Val) -> Val {
    if ((rt_name == "rt_b_cons") || (rt_name == "rt_b_eq") || (rt_name == "rt_b_equal") || (rt_name == "rt_b_at") || (rt_name == "rt_b_nth") || (rt_name == "rt_b_elt") || (rt_name == "rt_b_assoc") || (rt_name == "rt_b_member") || (rt_name == "rt_b_vec_ref") || (rt_name == "rt_b_map_get") || (rt_name == "rt_b_map_has") || (rt_name == "rt_b_map_del") || (rt_name == "rt_b_map_get_raw") || (rt_name == "rt_b_map_has_raw") || (rt_name == "rt_b_map_get_sym_raw") || (rt_name == "rt_b_map_has_sym_raw") || (rt_name == "rt_b_map_merge") || (rt_name == "rt_b_char_code_at") || (rt_name == "rt_b_string_ref") || (rt_name == "rt_b_string_join") || (rt_name == "rt_b_write_file") || (rt_name == "rt_b_append_file") || (rt_name == "rt_b_write_elf_raw") || (rt_name == "rt_b_make_pid") || (rt_name == "rt_b_spawn") || (rt_name == "rt_b_send") || (rt_name == "rt_b_node_listen") || (rt_name == "rt_b_pmap") || (rt_name == "rt_b_pmap_vec") || (rt_name == "rt_b_sys_rename") || (rt_name == "rt_b_sys_exec") || (rt_name == "rt_b_proc_write") || (rt_name == "rt_b_unix_write") || (rt_name == "rt_b_slice_ref") || (rt_name == "rt_b_slice_eq") || (rt_name == "rt_b_hmac_sha256") || (rt_name == "rt_b_bytes_u32_at") || (rt_name == "rt_b_bytes_u64_at") || (rt_name == "rt_b_bytes_i64_at") || (rt_name == "rt_b_bytes_skip_ws") || (rt_name == "rt_b_bytes_scan_atom") || (rt_name == "rt_b_fx_add") || (rt_name == "rt_b_fx_sub") || (rt_name == "rt_b_fx_mul") || (rt_name == "rt_b_fx_div") || (rt_name == "rt_b_fx_mod") || (rt_name == "rt_b_fx_lt") || (rt_name == "rt_b_fx_gt") || (rt_name == "rt_b_fx_le") || (rt_name == "rt_b_fx_ge") || (rt_name == "rt_b_fx_eq") || (rt_name == "rt_b_fxand") || (rt_name == "rt_b_fxor") || (rt_name == "rt_b_fxxor") || (rt_name == "rt_b_fxshl") || (rt_name == "rt_b_fxshr") || (rt_name == "rt_b_lt") || (rt_name == "rt_b_gt") || (rt_name == "rt_b_le") || (rt_name == "rt_b_ge") || (rt_name == "rt_b_num_eq") || (rt_name == "rt_b_f64_add") || (rt_name == "rt_b_f64_sub") || (rt_name == "rt_b_f64_mul") || (rt_name == "rt_b_f64_div") || (rt_name == "rt_b_f64_lt") || (rt_name == "rt_b_f64_gt") || (rt_name == "rt_b_f64_eq") || (rt_name == "rt_b_f64_vec_ref") || (rt_name == "rt_b_f64_vec_dot") || (rt_name == "rt_b_f64_vec_add") || (rt_name == "rt_b_f64_vec_mul") || (rt_name == "rt_b_f64_vec_scale") || (rt_name == "rt_b_i64_vec_make") || (rt_name == "rt_b_i64_vec_ref") || (rt_name == "rt_b_f32_vec_make") || (rt_name == "rt_b_f32_vec_ref") || (rt_name == "rt_b_f32_vec_dot") || (rt_name == "rt_b_f32_vec_add") || (rt_name == "rt_b_f32_vec_scale") || (rt_name == "rt_b_i32_vec_make") || (rt_name == "rt_b_i32_vec_ref") || (rt_name == "rt_b_i32_vec_add") || (rt_name == "rt_b_i32_vec_dot") || (rt_name == "rt_b_u8_vec_make") || (rt_name == "rt_b_u8_vec_ref") || (rt_name == "rt_vref_f64s") || (rt_name == "rt_vref_i64s") || (rt_name == "rt_cstr_to_num") || (rt_name == "rt_call_clo_vec") || (rt_name == "rt_add2") || (rt_name == "rt_sub2") || (rt_name == "rt_mul2") || (rt_name == "rt_div2") || (rt_name == "rt_mod2") || (rt_name == "rt_cmp") || (rt_name == "rt_cmp_i") || (rt_name == "rt_equal_bool") || (rt_name == "rt_str_append2") || (rt_name == "rt_rem_slot") || (rt_name == "rt_arena_unwind_to") || (rt_name == "rt_arena_unwind_to_depth")) {
        2
    } else if ((rt_name == "rt_b_vec_set") || (rt_name == "rt_b_map_put") || (rt_name == "rt_b_put") || (rt_name == "rt_b_substring") || (rt_name == "rt_b_string_eq_at") || (rt_name == "rt_b_string_find") || (rt_name == "rt_b_slice") || (rt_name == "rt_b_node_connect") || (rt_name == "rt_b_xa_jit_call") || (rt_name == "rt_b_bytes_patch_u32") || (rt_name == "rt_b_bytes_write_file") || (rt_name == "rt_b_bytes_find_byte") || (rt_name == "rt_b_unix_read_line_bounded") || (rt_name == "rt_b_unix_write_bounded") || (rt_name == "rt_b_f64_vec_axpy") || (rt_name == "rt_b_f64_vec_set") || (rt_name == "rt_b_i64_vec_set") || (rt_name == "rt_b_f32_vec_set") || (rt_name == "rt_b_i32_vec_set") || (rt_name == "rt_b_u8_vec_set") || (rt_name == "rt_b_u8_vec_find") || (rt_name == "rt_call_clo") || (rt_name == "rt_fbip_vec_set") || (rt_name == "rt_fbip_map_put") || (rt_name == "rt_slice_chk") || (rt_name == "rt_str_range_to_str") || (rt_name == "rt_str_range_to_sym") || (rt_name == "rt_ryu_format") || (rt_name == "rt_sha256_blocks_shani")) {
        3
    } else if ((rt_name == "rt_b_pfold") || (rt_name == "rt_alloc_clo") || (rt_name == "rt_map_get_str_range") || (rt_name == "rt_str_range_eq") || (rt_name == "rt_clone_thread")) {
        4
    } else if (rt_name == "rt_jit_invoke_tramp") {
        7
    } else {
        -1
    }
}

/// Build the AArch64 runtime ABI descriptor `(name arity variadic-p gc-p clobbers kind)`.
pub fn xa_be_a64_rt_abi(rt_name: Val) -> Val {
    let var_p = xa_be_a64_rt_variadic_p(rt_name);
    let arity = (if al_truthy(var_p) { -1 } else { xa_be_a64_rt_fixed_arity_1(rt_name) });
    let gc_p = (!al_truthy(xa_be_a64_rt_nogc_p(rt_name)));
    let clobs = xa_be_a64_c_clobbers();
    let kind = (if al_truthy(var_p) { sym("variadic") } else { sym("fixed") });
    vec![rt_name, arity, var_p, gc_p, clobs, kind]
}

/// Map an AArch64 GPR name (`"x0"`..`"x30"`, `"sp"`) to register number 0..31, or -1.
pub fn xa_be_a64_gpr_id(rname: Val) -> Val {
    if (!stringp(rname)) {
        -1
    } else {
        let n = rname.len();
        if (n == 2) {
            let c0 = al_at(rname, 0);
            let c1 = al_at(rname, 1);
            if ((c0 == 120) && (c1 >= 48) && (c1 <= 57)) {
                al_wrap((c1 - 48))
            } else if ((c0 == 115) && (c1 == 112)) {
                31
            } else {
                -1
            }
        } else if ((n == 3) && (al_at(rname, 0) == 120)) {
            let c1 = al_at(rname, 1);
            let c2 = al_at(rname, 2);
            if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((10 + al_wrap((c2 - 48))))
            } else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((20 + al_wrap((c2 - 48))))
            } else if ((c1 == 51) && (c2 == 48)) {
                30
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Map an AArch64 FP/SIMD register name (`"d0"`..`"d31"`) to register number 0..31, or -1.
pub fn xa_be_a64_fpr_id(rname: Val) -> Val {
    if (!stringp(rname)) {
        -1
    } else {
        let n = rname.len();
        if ((n == 2) && (al_at(rname, 0) == 100)) {
            let c1 = al_at(rname, 1);
            if ((c1 >= 48) && (c1 <= 57)) {
                al_wrap((c1 - 48))
            } else {
                -1
            }
        } else if ((n == 3) && (al_at(rname, 0) == 100)) {
            let c1 = al_at(rname, 1);
            let c2 = al_at(rname, 2);
            if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((10 + al_wrap((c2 - 48))))
            } else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((20 + al_wrap((c2 - 48))))
            } else if ((c1 == 51) && ((c2 == 48) || (c2 == 49))) {
                al_wrap((30 + al_wrap((c2 - 48))))
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Frame descriptor (26-element vector, indices 0..25):
/// (vec 'a64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
///      stage-start saved-roots saved-raw-offs saved-rawsave-offs saved-fpsave-offs
///      raw-off-map tmp0-off tmp1-off tmp2-off tmp3-off total-below vrep-m has-simd live-m
///      prof-fid prof-off alloca-base alloca-map pos-after-prof xloc-map)
/// Frame accessor: whether the prologue writes a GC-scanned slot count at `[x29 - 8]`.
pub fn xa_be_a64_fr_counted_p(fr: Val) -> Val {
    al_at(fr, 1)
}

/// Frame accessor: whether the leaf function omits `stp x29, x30` and stack frame allocation.
pub fn xa_be_a64_fr_frameless_p(fr: Val) -> Val {
    al_at(fr, 2)
}

/// Frame accessor: number of RA-allocated GC spill slots plus saved callee-root slots.
pub fn xa_be_a64_fr_n_gc_ra(fr: Val) -> Val {
    al_at(fr, 3)
}

/// Frame accessor: peak GC-rooted staging slots needed for variadic/closure calls, closures, or arena exits.
pub fn xa_be_a64_fr_max_stage(fr: Val) -> Val {
    al_at(fr, 4)
}

/// Frame accessor: total GC-scanned slots below `[x29 - 8]`, padded so `(1 + n-tot)` is even for 16B alignment.
pub fn xa_be_a64_fr_n_tot(fr: Val) -> Val {
    al_at(fr, 5)
}

/// Frame accessor: starting GC-slot index of the reusable call/closure staging area.
pub fn xa_be_a64_fr_stage_start(fr: Val) -> Val {
    al_at(fr, 6)
}

/// Frame accessor: callee-saved GC-root GPR names (`x19..x22`) preserved by this function.
pub fn xa_be_a64_fr_saved_roots(fr: Val) -> Val {
    al_at(fr, 7)
}

/// Frame accessor: `(reg . fp-off)` save offsets for callee-saved root GPRs in uncounted frames.
pub fn xa_be_a64_fr_saved_raw_offs(fr: Val) -> Val {
    al_at(fr, 8)
}

/// Frame accessor: `(reg . fp-off)` save offsets for raw callee-saved GPRs (`x23..x25`).
pub fn xa_be_a64_fr_saved_rawsave(fr: Val) -> Val {
    al_at(fr, 9)
}

/// Frame accessor: `(reg . fp-off)` save offsets for callee-saved FP registers (`d8..d15`).
pub fn xa_be_a64_fr_saved_fpsave(fr: Val) -> Val {
    al_at(fr, 10)
}

/// Frame accessor: map from RA raw/SIMD spill slot index to negative `x29` byte offset.
pub fn xa_be_a64_fr_raw_map(fr: Val) -> Val {
    al_at(fr, 11)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp0.
pub fn xa_be_a64_fr_tmp0(fr: Val) -> Val {
    al_at(fr, 12)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp1.
pub fn xa_be_a64_fr_tmp1(fr: Val) -> Val {
    al_at(fr, 13)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp2.
pub fn xa_be_a64_fr_tmp2(fr: Val) -> Val {
    al_at(fr, 14)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp3.
pub fn xa_be_a64_fr_tmp3(fr: Val) -> Val {
    al_at(fr, 15)
}

/// Frame accessor: total 16B-aligned bytes subtracted from `sp` below saved `(x29, x30)`.
pub fn xa_be_a64_fr_tot_below(fr: Val) -> Val {
    al_at(fr, 16)
}

/// Frame accessor: map from vreg id to normalized representation (`"val"`, `"f64"`, `"simd"`, etc.).
pub fn xa_be_a64_fr_vrep_m(fr: Val) -> Val {
    al_at(fr, 17)
}

/// Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte Q-register saves/moves.
pub fn xa_be_a64_fr_has_simd(fr: Val) -> Val {
    al_at(fr, 18)
}

/// Frame accessor: lookup set of live vreg ids used to elide stores to dead parameters/destinations.
pub fn xa_be_a64_fr_live_m(fr: Val) -> Val {
    al_at(fr, 19)
}

/// Frame accessor: profiler function id from `(prof-fid N)`, or nil when unprofiled.
pub fn xa_be_a64_fr_prof_fid(fr: Val) -> Val {
    al_at(fr, 20)
}

/// Frame accessor: negative `x29` offset of the 8-byte `CNTVCT_EL0` entry timestamp slot.
pub fn xa_be_a64_fr_prof_off(fr: Val) -> Val {
    al_at(fr, 21)
}

/// Frame accessor: lowest negative `x29` offset anchoring `l.alloca` raw stack buffers.
pub fn xa_be_a64_fr_alloca_base(fr: Val) -> Val {
    al_at(fr, 22)
}

/// Frame accessor: map from `l.alloca` destination vreg name to offset relative to `alloca-base`.
pub fn xa_be_a64_fr_alloca_map(fr: Val) -> Val {
    al_at(fr, 23)
}

/// Frame accessor: byte offset below `x29` immediately after spills and optional profiler slot.
pub fn xa_be_a64_fr_pos_after_prof(fr: Val) -> Val {
    al_at(fr, 24)
}

/// Frame accessor: pre-resolved `vname -> xloc` operand map built once per function.
pub fn xa_be_a64_fr_xloc_map(fr: Val) -> Val {
    al_at(fr, 25)
}

/// Test whether an AIR attribute list has a truthy flag (bare attribute or `(key val)`).
pub fn xa_be_a64_attr_flag_p(attrs: Val, key: Val) -> Val {
    let h = xa_air_v_get_attr(attrs, key);
    if h.is_none() {
        xa_air_v_has_attr_p(attrs, key)
    } else {
        (!tail(h).is_none())
    }
}

/// Validate that all switch arms have fixnum-sized integer keys and compute their `[min, max]` range.
pub fn xa_be_a64_switch_jtbl_scan(arms: Val, mn: Val, mx: Val, n: Val) -> Val {
    if arms.is_none() {
        vec![n, mn, mx]
    } else {
        let key = xa_air_v_op_arg1(head(arms));
        if ((!numberp(key)) || f64p(key) || (!al_truthy(xa_be_a64_fixnum_fits(key)))) {
            None
        } else {
            let nmn = (if (mn.is_none() || (key < mn)) { key } else { mn });
            let nmx = (if (mx.is_none() || (key > mx)) { key } else { mx });
            xa_be_a64_switch_jtbl_scan(tail(arms), nmn, nmx, al_wrap((n + 1)))
        }
    }
}

/// Check if a switch qualifies for dense jump-table dispatch (>=4 integer arms, span <= 256, dense)
/// and return its jump-table metadata.
pub fn xa_be_a64_switch_jtbl_info(args: Val, valtbl: Val) -> Val {
    if (!pairp(args)) {
        None
    } else {
        let op_scrut = head(args);
        let sty = xa_air_v_op_type(op_scrut, valtbl);
        let scrut_val_p = xa_air_v_type_is_p(sty, "val");
        let rev_rest = reverse(tail(args));
        let def_bref = head(rev_rest);
        let arms = reverse(tail(rev_rest));
        let sc = xa_be_a64_switch_jtbl_scan(arms, None, None, 0);
        if sc.is_none() {
            None
        } else {
            let n = nth(0, sc);
            let mn = nth(1, sc);
            let mx = nth(2, sc);
            let span = ((mx - mn) + 1);
            if ((n >= 4) && (span > 0) && (span <= 256) && (span <= (al_wrap((2 * n)) + 8))) {
                vec![op_scrut, scrut_val_p, mn, span, arms, def_bref]
            } else {
                None
            }
        }
    }
}

/// Find the maximum raw spill slot index across allocated vregs and mark which indices are 16B SIMD slots.
pub fn xa_be_a64_scan_raw_slots(vregs: Val, i: Val, n: Val, loc_map: Val, simd_m: Val, max_idx: Val) -> Val {
    if (i >= n) {
        cons(simd_m, max_idx)
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = xa_air_ra_vreg_id(vr);
        let rep = xa_air_ra_vreg_rep(vr);
        let loc = loc_map.get(vid);
        if ((!loc.is_none()) && al_truthy(xa_air_ra_raw_slot_p(loc))) {
            let sidx = nth(1, loc);
            let nmax = (if (sidx > max_idx) { sidx } else { max_idx });
            let nsm = (if (rep == "simd") { map_put(simd_m, sidx, true) } else { simd_m });
            xa_be_a64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, nsm, nmax)
        } else {
            xa_be_a64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, simd_m, max_idx)
        }
    }
}

/// Detect whether any MIR vreg has `"simd"` representation so FPR moves preserve all 128 bits.
pub fn xa_be_a64_vregs_has_simd_p(vregs: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if (xa_air_ra_vreg_rep(al_vec_ref(vregs, i)) == "simd") {
        true
    } else {
        xa_be_a64_vregs_has_simd_p(vregs, al_wrap((i + 1)), n)
    }
}

/// Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
pub fn xa_be_a64_split_raw_slots(i: i64, max_idx: i64, simd_m: Val, s16_acc: XaBeA64I64List, s8_acc: XaBeA64I64List) -> (XaBeA64I64List, XaBeA64I64List) {
    if (i > max_idx) {
        cons(reverse(s16_acc), reverse(s8_acc))
    } else if simd_m.contains_key(i) {
        xa_be_a64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, cons(i, s16_acc), s8_acc)
    } else {
        xa_be_a64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, s16_acc, cons(i, s8_acc))
    }
}

/// Assign 16-byte-aligned negative `x29` offsets to SIMD spill slots.
pub fn xa_be_a64_map_16b_slots(slots: XaBeA64I64List, base_pos: i64, m: XaBeA64SlotMap) -> XaBeA64SlotMap {
    if slots.is_none() {
        m
    } else {
        let npos = al_wrap((base_pos + 16));
        xa_be_a64_map_16b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))
    }
}

/// Assign 8-byte negative `x29` offsets to scalar raw spill slots.
pub fn xa_be_a64_map_8b_slots(slots: XaBeA64I64List, base_pos: i64, m: XaBeA64SlotMap) -> XaBeA64SlotMap {
    if slots.is_none() {
        m
    } else {
        let npos = al_wrap((base_pos + 8));
        xa_be_a64_map_8b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))
    }
}

/// Extract callee-saved GC-root register names from RA's `saved-roots` descriptor list.
pub fn xa_be_a64_extract_root_regs(saved_roots: Val, acc: XaBeA64StrList) -> XaBeA64StrList {
    if saved_roots.is_none() {
        reverse(acc)
    } else {
        let it = head(saved_roots);
        let r = (if pairp(it) { tail(it) } else { it });
        xa_be_a64_extract_root_regs(tail(saved_roots), cons(r, acc))
    }
}

/// Assign 8-byte negative `x29` save offsets to a list of callee-saved register names.
pub fn xa_be_a64_map_saved_regs(regs: XaBeA64StrList, base_pos: i64, acc: XaBeA64RegOffList) -> XaBeA64RegOffList {
    if regs.is_none() {
        reverse(acc)
    } else {
        let npos = al_wrap((base_pos + 8));
        xa_be_a64_map_saved_regs(tail(regs), npos, cons(cons(head(regs), al_wrap((0 - npos))), acc))
    }
}

/// Count GPR versus FP/SIMD function parameters.
pub fn xa_be_a64_count_params_kinds(params: Val, gcnt: i64, fcnt: i64) -> XaBeA64I64Pair {
    if params.is_none() {
        cons(gcnt, fcnt)
    } else {
        let pty = xa_air_v_param_type(head(params));
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if pty.is_none() { "val" } else { pty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            xa_be_a64_count_params_kinds(tail(params), gcnt, al_wrap((fcnt + 1)))
        } else {
            xa_be_a64_count_params_kinds(tail(params), al_wrap((gcnt + 1)), fcnt)
        }
    }
}

/// Count GPR versus FP/SIMD arguments to detect register-ABI overflow (>8 GPR or >8 FPR).
pub fn xa_be_a64_count_args_kinds(args: Val, gcnt: i64, fcnt: i64, valtbl: Val) -> XaBeA64I64Pair {
    if args.is_none() {
        cons(gcnt, fcnt)
    } else {
        let oty = xa_air_v_op_type(head(args), valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            xa_be_a64_count_args_kinds(tail(args), gcnt, al_wrap((fcnt + 1)), valtbl)
        } else {
            xa_be_a64_count_args_kinds(tail(args), al_wrap((gcnt + 1)), fcnt, valtbl)
        }
    }
}

/// Scan all blocks and terminators to determine if the function makes any call (disqualifying frameless leaves).
pub fn xa_be_a64_fn_has_any_call_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let term = xa_air_blk_term(blk);
        let tm_op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        if (al_truthy(xa_be_a64_insts_have_call_p(insts, 0, ni)) || (tm_op == "tailcall.clo") || (tm_op == "tailcall.rt") || (tm_op == "h.catch-ret") || ((tm_op == "trap") && pairp(xa_air_term_args(term)) && (xa_air_v_op_arg1(head(xa_air_term_args(term))).to_string() == "user"))) {
            true
        } else {
            xa_be_a64_fn_has_any_call_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Check whether a block contains any call, allocation, write barrier, arena, catch, or memset op.
pub fn xa_be_a64_insts_have_call_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        if ((op == "call") || (op == "call.u") || (op == "call.clo") || (op == "call.rt") || (op == "h.mv.call") || (op == "l.alloc") || (op == "l.alloc.fill") || (op == "l.store.wb") || (op == "h.arena.enter") || (op == "h.arena.exit") || (op == "h.catch.enter") || (op == "l.memset") || ((op == "h.clo.new") && (xa_list_len(args) > 1))) {
            true
        } else {
            xa_be_a64_insts_have_call_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Compute peak GC-rooted staging slots required by one instruction across a safepoint.
pub fn xa_be_a64_inst_stage_need(ins: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    if ((op == "call.clo") || (op == "h.mv.call")) {
        xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
    } else if (op == "call.rt") {
        let rt_name = xa_air_v_callee_name(args);
        if (stringp(rt_name) && al_truthy(xa_be_a64_rt_variadic_p(rt_name))) {
            xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
        } else {
            0
        }
    } else if (op == "h.arena.exit") {
        if (xa_list_len(dsts) > 1) {
            xa_list_len(args)
        } else {
            0
        }
    } else if ((op == "h.clo.new") && (xa_list_len(args) > 1)) {
        xa_list_len(args)
    } else if (op == "l.alloc.fill") {
        1
    } else {
        0
    }
}

/// Compute GC-rooted staging slots required by `tailcall.clo`, variadic `tailcall.rt`, or user `trap`.
pub fn xa_be_a64_term_stage_need(term: Val) -> Val {
    if term.is_none() {
        0
    } else {
        let op = xa_air_term_op(term).to_string();
        let args = xa_air_term_args(term);
        if (op == "tailcall.clo") {
            xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
        } else if (op == "tailcall.rt") {
            let rt_name = xa_air_v_callee_name(args);
            if (stringp(rt_name) && al_truthy(xa_be_a64_rt_variadic_p(rt_name))) {
                xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
            } else {
                0
            }
        } else if (op == "trap") {
            if (pairp(args) && (xa_air_v_op_arg1(head(args)).to_string() == "user")) {
                xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// Compute the maximum staging slot requirement across a block's instructions.
pub fn xa_be_a64_blk_max_stage(insts: Val, i: Val, n: Val, mx: Val) -> Val {
    if (i >= n) {
        mx
    } else {
        let need = xa_be_a64_inst_stage_need(xa_air_v_inst_at(insts, i));
        xa_be_a64_blk_max_stage(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need))
    }
}

/// Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
pub fn xa_be_a64_fn_max_stage(blks: Val, i: Val, n: Val, mx: Val) -> Val {
    if (i >= n) {
        mx
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_be_a64_blk_max_stage(insts, 0, xa_air_v_ninsts(insts), mx);
        let m2 = xa_be_a64_term_stage_need(xa_air_blk_term(blk));
        xa_be_a64_fn_max_stage(blks, al_wrap((i + 1)), n, xa_be_a64_max2(m1, m2))
    }
}

/// Check whether a resolved parallel-copy move list references frame-relative scratch slots.
pub fn xa_be_a64_movs_need_tmp_p(movs: Val) -> Val {
    if movs.is_none() {
        None
    } else if al_truthy({
    let d = nth(1, head(movs));
    let s = nth(2, head(movs));
    ((pairp(d) && (al_eq(head(d), sym("scratch-slot")) || (al_eq(head(d), sym("fp-tmp")) || (al_eq(head(d), sym("fp-tmp2")) || (al_eq(head(d), sym("simd-tmp")) || al_eq(head(d), sym("simd-tmp2"))))))) || (pairp(s) && (al_eq(head(s), sym("scratch-slot")) || (al_eq(head(s), sym("fp-tmp")) || (al_eq(head(s), sym("fp-tmp2")) || (al_eq(head(s), sym("simd-tmp")) || al_eq(head(s), sym("simd-tmp2"))))))))
}) {
        true
    } else {
        xa_be_a64_movs_need_tmp_p(tail(movs))
    }
}

/// Check whether any RA parallel copy in the function requires frame scratch slots.
pub fn xa_be_a64_parcopies_need_tmp_p(pcs: Val) -> Val {
    if pcs.is_none() {
        None
    } else if al_truthy(xa_be_a64_movs_need_tmp_p(nth(2, head(pcs)))) {
        true
    } else {
        xa_be_a64_parcopies_need_tmp_p(tail(pcs))
    }
}

/// Detect terminators (>8 GPR / >=2 FP tailcalls, jump-table switches, MV ret) that may need `x29` scratch slots.
pub fn xa_be_a64_term_may_use_tmp_p(tm: Val, valtbl: Val) -> Val {
    if tm.is_none() {
        None
    } else {
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        al_or((if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) { (if pairp(args) { {
    let kc = xa_be_a64_count_args_kinds(tail(args), 0, 0, valtbl);
    ((head(kc) > 8) || (tail(kc) >= 2))
} } else { None }) } else { None }), || (((op == "switch") && (pairp(args) && ((!(al_eq(xa_air_v_op_tag(head(args)), sym("var")))) || (!(xa_be_a64_switch_jtbl_info(args, valtbl)).is_none())))) || ((op == "ret") && (xa_list_len(args) > 1))))
    }
}

/// Check whether any block terminator in a function may require frame scratch slots.
pub fn xa_be_a64_fn_uses_tmp_p(blks: Val, i: Val, n: Val, valtbl: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        if al_truthy(xa_be_a64_term_may_use_tmp_p(xa_air_blk_term(blk), valtbl)) {
            true
        } else {
            xa_be_a64_fn_uses_tmp_p(blks, al_wrap((i + 1)), n, valtbl)
        }
    }
}

/// Build a lookup set of vreg ids with valid live-interval starts (filtering unused params/defs).
pub fn xa_be_a64_live_vids_map(ivs: Val, m: Val) -> Val {
    if ivs.is_none() {
        m
    } else {
        let iv = head(ivs);
        let s = xa_air_ra_iv_start(iv);
        xa_be_a64_live_vids_map(tail(ivs), (if (s >= 0) { map_put(m, xa_air_ra_iv_vid(iv), true) } else { m }))
    }
}

/// Single-pass scan for (cons max-stage has-call) over all A64 blocks/instructions
pub fn xa_be_a64_scan_blk_frame(insts: Val, i: Val, n: Val, mx: Val, hc: Val) -> Val {
    if (i >= n) {
        cons(mx, hc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let c0 = (if (op.len() > 0) { al_at(op, 0) } else { 0 });
        if (c0 == 99) {
            let need = (if (op == "call.clo") { xa_be_a64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1))) } else { (if (op == "call.rt") { {
    let args = xa_air_inst_args(ins);
    let rt_name = xa_air_v_callee_name(args);
    if (stringp(rt_name) && al_truthy(xa_be_a64_rt_variadic_p(rt_name))) {
        xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
    } else {
        0
    }
} } else { 0 }) });
            xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), true)
        } else if (c0 == 104) {
            if (op == "h.mv.call") {
                let need = xa_be_a64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1)));
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), true)
            } else if (op == "h.arena.exit") {
                let need = (if (xa_list_len(xa_air_inst_dsts(ins)) > 1) { xa_list_len(xa_air_inst_args(ins)) } else { 0 });
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), true)
            } else if (op == "h.clo.new") {
                let na = xa_list_len(xa_air_inst_args(ins));
                if (na > 1) {
                    xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, na), true)
                } else {
                    xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
                }
            } else if ((op == "h.arena.enter") || (op == "h.catch.enter")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
            } else {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            }
        } else if (c0 == 108) {
            let c2 = (if (op.len() > 2) { al_at(op, 2) } else { 0 });
            if (c2 == 97) {
                if (op == "l.alloc.fill") {
                    xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, 1), true)
                } else if (op == "l.alloc") {
                    xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
                } else {
                    xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
                }
            } else if ((c2 == 115) && (op == "l.store.wb")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
            } else if ((c2 == 109) && (op == "l.memset")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
            } else {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            }
        } else {
            xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        }
    }
}

pub fn xa_be_a64_scan_fn_frame(blks: Val, i: Val, n: Val, mx: Val, hc: Val) -> Val {
    if (i >= n) {
        cons(mx, hc)
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let r1 = xa_be_a64_scan_blk_frame(insts, 0, xa_air_v_ninsts(insts), mx, hc);
        let mx1 = head(r1);
        let hc1 = tail(r1);
        let term = xa_air_blk_term(blk);
        if term.is_none() {
            xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)
        } else {
            let tm_op = xa_air_term_op(term).to_string();
            let c0 = (if (tm_op.len() > 0) { al_at(tm_op, 0) } else { 0 });
            if (c0 == 116) {
                let targs = xa_air_term_args(term);
                let tneed = xa_be_a64_term_stage_need(term);
                let thc = (if al_truthy(hc1) { hc1 } else { ((tm_op == "tailcall.clo") || ((tm_op == "tailcall.rt") || ((tm_op == "trap") && (pairp(targs) && (xa_air_v_op_arg1(head(targs)).to_string() == "user"))))) });
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, xa_be_a64_max2(mx1, tneed), thc)
            } else if ((c0 == 104) && (tm_op == "h.catch-ret")) {
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, true)
            } else {
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)
            }
        }
    }
}

/// Pre-resolve every allocated vreg's concrete AArch64 operand into a single `vname -> xloc` map once per function.
pub fn xa_be_a64_build_xloc_map(vregs: Val, i: Val, n: Val, loc_map: Val, rmap1: Val, tmp0: Val, tmp1: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = xa_air_ra_vreg_id(vr);
        let loc = loc_map.get(vid);
        if loc.is_none() {
            xa_be_a64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, acc)
        } else {
            let vname = xa_air_ra_vreg_name(vr);
            let xloc = (if stringp(loc) { {
    let gid = xa_be_a64_gpr_id(loc);
    if (gid >= 0) {
        cons(sym("gpr"), gid)
    } else {
        let fid = xa_be_a64_fpr_id(loc);
        if (fid >= 0) {
            cons(sym("fpr"), fid)
        } else {
            None
        }
    }
} } else { (if pairp(loc) { {
    let tag = head(loc);
    if al_eq(tag, sym("gc-slot")) {
        cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
    } else if al_eq(tag, sym("raw-slot")) {
        let off = rmap1.get(nth(1, loc));
        if off.is_none() {
            None
        } else {
            cons((if (xa_air_ra_vreg_rep(vr) == "simd") { sym("mem-simd") } else { sym("mem") }), off)
        }
    } else if al_eq(tag, sym("simd-slot")) {
        let off = rmap1.get(nth(1, loc));
        if off.is_none() {
            None
        } else {
            cons(sym("mem-simd"), off)
        }
    } else if al_eq(tag, sym("scratch-slot")) {
        cons(sym("mem"), tmp0)
    } else if al_eq(tag, sym("fp-tmp")) {
        cons(sym("mem-16tmp"), tmp0)
    } else if al_eq(tag, sym("fp-tmp2")) {
        cons(sym("mem-16tmp"), tmp1)
    } else if al_eq(tag, sym("simd-tmp")) {
        cons(sym("mem-simd"), tmp0)
    } else if al_eq(tag, sym("simd-tmp2")) {
        cons(sym("mem-simd"), tmp1)
    } else {
        None
    }
} } else { None }) });
            let nacc = (if xloc.is_none() { acc } else { map_put(acc, vname, xloc) });
            xa_be_a64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, nacc)
        }
    }
}

/// Compute the complete 16B-aligned AArch64 stack frame layout: counted GC area, callee-saved
/// roots/raw/FP regs, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area.
pub fn xa_be_a64_build_frame_opts(air_fn: Val, mfn: Val, ra_res: Val, vrep_m: Val, force_frame_p: Val) -> Val {
    let blks = xa_air_fn_blocks(air_fn);
    let nb = xa_air_v_nblks(blks);
    let vregs = xa_air_ra_mfn_vregs(mfn);
    let nv = vregs.len();
    let loc_map = xa_air_ra_res_loc_map(ra_res);
    let ra_counted = xa_air_ra_res_counted_p(ra_res);
    let ra_ngc = xa_air_ra_res_n_gc_slots(ra_res);
    let fscan = xa_be_a64_scan_fn_frame(blks, 0, nb, 0, None);
    let max_stage = head(fscan);
    let has_call = tail(fscan);
    let has_simd = xa_be_a64_vregs_has_simd_p(vregs, 0, nv);
    let live_m = xa_be_a64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(ra_res)), HashMap::new());
    let saved_roots = xa_be_a64_extract_root_regs(xa_air_ra_res_saved_roots(ra_res), None);
    let saved_rawsave = xa_air_ra_res_saved_rawsave(ra_res);
    let saved_fpsave = xa_air_ra_res_saved_fpsave(ra_res);
    let k_roots = xa_list_len(saved_roots);
    let eff_counted = (if al_truthy(ra_counted) { ra_counted } else { (max_stage > 0) });
    let eff_ngc_ra = (if al_truthy(eff_counted) { (if al_truthy(ra_counted) { ra_ngc } else { k_roots }) } else { 0 });
    let n_tot0 = (if al_truthy(eff_counted) { al_wrap((eff_ngc_ra + max_stage)) } else { 0 });
    let n_tot = (if (al_truthy(eff_counted) && (al_mod(al_wrap((1 + n_tot0)), 2) == 1)) { al_wrap((n_tot0 + 1)) } else { n_tot0 });
    let stage_start = eff_ngc_ra;
    let rscan = xa_be_a64_scan_raw_slots(vregs, 0, nv, loc_map, HashMap::new(), -1);
    let simd_m = head(rscan);
    let max_raw_idx = tail(rscan);
    let has_raw = (max_raw_idx >= 0);
    let prof_h = xa_air_v_get_attr(xa_air_fn_attrs(air_fn), "prof-fid");
    let prof_fid = (if ((!prof_h.is_none()) && numberp(tail(prof_h))) { tail(prof_h) } else { None });
    let alloca_scan = xa_air_ra_scan_allocas(air_fn);
    let total_alloca_bytes = head(alloca_scan);
    let alloca_offs_map = tail(alloca_scan);
    let has_alloca = (total_alloca_bytes > 0);
    let can_frameless_base = ((!al_truthy(force_frame_p)) && ((!al_truthy(eff_counted)) && ((!al_truthy(has_call)) && ((!al_truthy(has_simd)) && (saved_roots.is_none() && (saved_rawsave.is_none() && (saved_fpsave.is_none() && ((!al_truthy(has_raw)) && (prof_fid.is_none() && (!al_truthy(has_alloca)))))))))));
    let frameless_p = (if al_truthy(can_frameless_base) { ((!al_truthy(xa_be_a64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(ra_res)))) && (!(al_truthy(xa_be_a64_fn_uses_tmp_p(blks, 0, nb, xa_air_fn_valtbl(air_fn)))))) } else { None });
    let rsplit = (if al_truthy(has_raw) { xa_be_a64_split_raw_slots(0, max_raw_idx, simd_m, None, None) } else { cons(None, None) });
    let s16 = head(rsplit);
    let s8 = tail(rsplit);
    let n16 = xa_list_len(s16);
    let n8 = xa_list_len(s8);
    let top_used = al_wrap((8 * al_wrap((1 + n_tot))));
    let pos_after_16 = (if (n16 > 0) { {
    let first16 = xa_be_a64_align_up(top_used, 16);
    al_wrap((first16 + al_wrap((16 * n16))))
} } else { top_used });
    let rmap0 = (if (n16 > 0) { xa_be_a64_map_16b_slots(s16, xa_be_a64_align_up(top_used, 16), HashMap::new()) } else { HashMap::new() });
    let saved_raw_regs = (if al_truthy(eff_counted) { None } else { saved_roots });
    let saved_raw_offs = xa_be_a64_map_saved_regs(saved_raw_regs, pos_after_16, None);
    let pos_after_rr = al_wrap((pos_after_16 + al_wrap((8 * xa_list_len(saved_raw_regs)))));
    let saved_rawsave_offs = xa_be_a64_map_saved_regs(saved_rawsave, pos_after_rr, None);
    let pos_after_rs = al_wrap((pos_after_rr + al_wrap((8 * xa_list_len(saved_rawsave)))));
    let saved_fpsave_offs = xa_be_a64_map_saved_regs(saved_fpsave, pos_after_rs, None);
    let pos_after_fs = al_wrap((pos_after_rs + al_wrap((8 * xa_list_len(saved_fpsave)))));
    let rmap1 = xa_be_a64_map_8b_slots(s8, pos_after_fs, rmap0);
    let pos_after_8 = al_wrap((pos_after_fs + al_wrap((8 * n8))));
    let prof_off = (if prof_fid.is_none() { 0 } else { al_wrap((0 - al_wrap((pos_after_8 + 8)))) });
    let pos_after_prof = (if prof_fid.is_none() { pos_after_8 } else { al_wrap((pos_after_8 + 8)) });
    let tmp_base = xa_be_a64_align_up(pos_after_prof, 16);
    let tmp0_off = al_wrap((0 - al_wrap((tmp_base + 16))));
    let tmp1_off = al_wrap((0 - al_wrap((tmp_base + 32))));
    let tmp2_off = al_wrap((0 - al_wrap((tmp_base + 48))));
    let tmp3_off = al_wrap((0 - al_wrap((tmp_base + 64))));
    let alloca_start_pos = xa_be_a64_align_up(al_wrap((tmp_base + 64)), 16);
    let alloca_end_pos = xa_be_a64_align_up(al_wrap((alloca_start_pos + total_alloca_bytes)), 16);
    let alloca_base_fp_off = (if al_truthy(has_alloca) { al_wrap((0 - alloca_end_pos)) } else { 0 });
    let total_below = (if al_truthy(frameless_p) { 0 } else { (if al_truthy(has_alloca) { alloca_end_pos } else { xa_be_a64_align_up(al_wrap((tmp_base + 64)), 16) }) });
    let xloc_map = xa_be_a64_build_xloc_map(vregs, 0, nv, loc_map, rmap1, tmp0_off, tmp1_off, HashMap::new());
    vec![sym("a64-frame"), eff_counted, frameless_p, eff_ngc_ra, max_stage, n_tot, stage_start, saved_roots, saved_raw_offs, saved_rawsave_offs, saved_fpsave_offs, rmap1, tmp0_off, tmp1_off, tmp2_off, tmp3_off, total_below, vrep_m, has_simd, live_m, prof_fid, prof_off, alloca_base_fp_off, alloca_offs_map, pos_after_prof, xloc_map]
}

/// Build an AArch64 frame descriptor allowing optimistic frameless leaf emission.
pub fn xa_be_a64_build_frame(air_fn: Val, mfn: Val, ra_res: Val, vrep_m: Val) -> Val {
    xa_be_a64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, None)
}

/// Convert an RA location (reg name, gc-slot, raw/simd-slot, scratch/tmp) into a concrete AArch64 operand.
pub fn xa_be_a64_resolve_loc_typed(loc: Val, simd_p: Val, fr: Val) -> Val {
    if stringp(loc) {
        let gid = xa_be_a64_gpr_id(loc);
        if (gid >= 0) {
            cons(sym("gpr"), gid)
        } else {
            let fid = xa_be_a64_fpr_id(loc);
            if (fid >= 0) {
                cons(sym("fpr"), fid)
            } else {
                panic!("{}", concat("Unknown A64 register: ", loc));
            }
        }
    } else if pairp(loc) {
        let tag = head(loc);
        if al_eq(tag, sym("gc-slot")) {
            cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
        } else if al_eq(tag, sym("raw-slot")) {
            let off = xa_be_a64_fr_raw_map(fr).get(nth(1, loc));
            if off.is_none() {
                panic!("{}", concat("Missing raw-slot offset: ", (nth(1, loc)).to_string()));
            } else {
                cons((if al_truthy(simd_p) { sym("mem-simd") } else { sym("mem") }), off)
            }
        } else if al_eq(tag, sym("simd-slot")) {
            let off = xa_be_a64_fr_raw_map(fr).get(nth(1, loc));
            if off.is_none() {
                panic!("{}", concat("Missing simd-slot offset: ", (nth(1, loc)).to_string()));
            } else {
                cons(sym("mem-simd"), off)
            }
        } else if al_eq(tag, sym("scratch-slot")) {
            cons(sym("mem"), xa_be_a64_fr_tmp0(fr))
        } else if al_eq(tag, sym("fp-tmp")) {
            cons(sym("mem-16tmp"), xa_be_a64_fr_tmp0(fr))
        } else if al_eq(tag, sym("fp-tmp2")) {
            cons(sym("mem-16tmp"), xa_be_a64_fr_tmp1(fr))
        } else if al_eq(tag, sym("simd-tmp")) {
            cons(sym("mem-simd"), xa_be_a64_fr_tmp0(fr))
        } else if al_eq(tag, sym("simd-tmp2")) {
            cons(sym("mem-simd"), xa_be_a64_fr_tmp1(fr))
        } else {
            panic!("{}", concat("Unsupported A64 loc: ", format_sexp(loc)));
        }
    } else {
        panic!("{}", concat("Invalid A64 loc: ", format_sexp(loc)));
    }
}

/// Resolve an RA location to a non-SIMD concrete AArch64 operand.
pub fn xa_be_a64_resolve_loc(loc: Val, fr: Val) -> Val {
    xa_be_a64_resolve_loc_typed(loc, None, fr)
}

/// Compute the `x29` byte offset for counted GC slot `s`: `-16 - 8*s` (below `[x29 - 8]` slot count).
pub fn xa_be_a64_gc_slot_off(s: Val) -> Val {
    al_wrap((-16 - al_wrap((8 * s))))
}

/// Compute the `x29` byte offset for reusable GC staging slot `idx`.
pub fn xa_be_a64_stage_slot_off(fr: Val, idx: Val) -> Val {
    xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + idx)))
}

/// Return the lowest `x29` offset of a reverse-staged argv array so `[argv + 8*j]` increases with `j`.
pub fn xa_be_a64_stage_argv_off(fr: Val, argc: Val) -> Val {
    xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + al_wrap((argc - 1)))))
}

/// State threaded through codegen: (list acc cold-acc cmod)
/// Prepend one AArch64 IR instruction onto the hot code accumulator.
pub fn xa_be_a64_emit(ins: Val, st: Val) -> Val {
    cons(cons(ins, head(st)), tail(st))
}

/// Prepend one AArch64 IR instruction onto the out-of-line cold code accumulator.
pub fn xa_be_a64_emit_cold(ins: Val, st: Val) -> Val {
    let t1 = tail(st);
    cons(head(st), cons(cons(ins, head(t1)), tail(t1)))
}

/// Allocate a fresh numeric/local code label from `cmod` while preserving codegen accumulators.
pub fn xa_be_a64_new_lbl(pfx: Val, st: Val) -> Val {
    let t1 = tail(st);
    let lp = xa_cmod_label(pfx, head(tail(t1)));
    cons(head(lp), cons(head(st), cons(head(t1), cons(tail(lp), None))))
}

/// Allocate a unique parallel-safe static data label carrying the module's object prefix.
pub fn xa_be_a64_new_data_lbl(pfx: Val, st: Val) -> Val {
    let t1 = tail(st);
    let lp = xa_cmod_next_id(head(tail(t1)));
    let cm1 = tail(lp);
    cons(xa_obj_sym(pfx, head(lp), cm1), cons(head(st), cons(head(t1), cons(cm1, None))))
}

/// Emit a 64-bit immediate load into `reg` directly onto codegen state.
pub fn xa_be_a64_emit_imm64(reg: Val, val: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_imm64_onto(reg, val, head(st)), tail(st))
}

/// Emit `rd = rn + off` directly onto codegen state.
pub fn xa_be_a64_emit_add_off(rd: Val, rn: Val, off: Val, tmp: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_add_off_onto(rd, rn, off, tmp, head(st)), tail(st))
}

/// Emit a typed load from `[rn + off]` directly onto codegen state.
pub fn xa_be_a64_emit_load_off(wk: Val, rt: Val, rn: Val, off: Val, tmp_hint: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_load_off_onto(wk, rt, rn, off, tmp_hint, head(st)), tail(st))
}

/// Emit a typed store to `[rn + off]` directly onto codegen state.
pub fn xa_be_a64_emit_store_off(wk: Val, rt: Val, rn: Val, off: Val, tmp_hint: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_store_off_onto(wk, rt, rn, off, tmp_hint, head(st)), tail(st))
}

/// Emit a logical bitmask operation (immediate or materialized via `tmp`) onto codegen state.
pub fn xa_be_a64_emit_bitm(bm_op: Val, rr_op: Val, rd: Val, rn: Val, val: Val, tmp: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_bitm_op_onto(bm_op, rr_op, rd, rn, val, tmp, head(st)), tail(st))
}

/// Extract the GPR number (0..30) from a resolved operand, or -1 if memory/FPR.
pub fn xa_be_a64_op_gpr_id(xloc: Val) -> Val {
    if (pairp(xloc) && al_eq(head(xloc), sym("gpr"))) {
        tail(xloc)
    } else {
        -1
    }
}

/// Extract the FPR/SIMD register number (0..31) from a resolved operand, or -1 if memory/GPR.
pub fn xa_be_a64_op_fpr_id(xloc: Val) -> Val {
    if (pairp(xloc) && al_eq(head(xloc), sym("fpr"))) {
        tail(xloc)
    } else {
        -1
    }
}

/// Return the first candidate register id not in the forbidden list (defaulting to x8).
pub fn xa_be_a64_pick_temp_loop(cands: XaBeA64I64List, forbid: XaBeA64I64List) -> i64 {
    if cands.is_none() {
        8
    } else if al_truthy(xa_be_a64_in_list_p(head(cands), forbid)) {
        xa_be_a64_pick_temp_loop(tail(cands), forbid)
    } else {
        head(cands)
    }
}

/// Scratch temps from caller-saved x8..x15, x0..x7 (never x16/x17/x18/x26..x31)
pub fn xa_be_a64_pick_gpr_temp(forbid: XaBeA64I64List) -> i64 {
    xa_be_a64_pick_temp_loop(vec![11, 12, 13, 14, 15, 8, 9, 10, 0, 1, 2, 3, 4, 5, 6, 7], forbid)
}

/// Pick a temporary caller-saved FPR outside the forbidden list (preferring d29..d22, never d30/d31).
pub fn xa_be_a64_pick_fpr_temp(forbid: XaBeA64I64List) -> i64 {
    xa_be_a64_pick_temp_loop(vec![29, 28, 27, 26, 25, 24, 23, 22, 0, 1, 2, 3, 4, 5], forbid)
}

/// Load a resolved GPR, `x29`-relative stack slot, or FPR operand into GPR `reg`.
pub fn xa_be_a64_load_gpr(xloc: Val, reg: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("gpr")) {
        if (val == reg) {
            st
        } else {
            xa_be_a64_emit(vec![sym("mov-rr"), reg, val], st)
        }
    } else if al_eq(tag, sym("mem")) {
        xa_be_a64_emit_load_off(sym("x"), reg, 29, val, (if (reg == 17) { 16 } else { 17 }), st)
    } else if al_eq(tag, sym("fpr")) {
        xa_be_a64_emit(vec![sym("fmov-xd"), reg, val], st)
    } else {
        st
    }
}

/// Store GPR `reg` into a resolved GPR, `x29`-relative stack slot, or FPR, preserving `x16`
/// via a temporary stack push if storing `x17` to a deep frame offset.
pub fn xa_be_a64_store_gpr(xloc: Val, reg: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("gpr")) {
        if (val == reg) {
            st
        } else {
            xa_be_a64_emit(vec![sym("mov-rr"), val, reg], st)
        }
    } else if al_eq(tag, sym("mem")) {
        if ((reg == 17) && (!(al_truthy(xa_be_a64_off_direct_p(val, 8))))) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 31, 0], __th_2);
            let __th_4 = xa_be_a64_emit_add_off(16, 29, val, 16, __th_3);
            let __th_5 = xa_be_a64_emit(vec![sym("str-x"), 17, 16, 0], __th_4);
            let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 31, 0], __th_5);
            xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_6)
        } else {
            xa_be_a64_emit_store_off(sym("x"), reg, 29, val, (if (reg == 17) { 16 } else { 17 }), st)
        }
    } else if al_eq(tag, sym("fpr")) {
        xa_be_a64_emit(vec![sym("fmov-dx"), val, reg], st)
    } else {
        st
    }
}

/// Load a resolved operand into FPR `freg`; FPR->FPR copies keep all 128 bits (`v-mov`) when SIMD is active.
pub fn xa_be_a64_load_fpr(xloc: Val, freg: Val, fr: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("fpr")) {
        if (val == freg) {
            st
        } else if al_truthy(xa_be_a64_fr_has_simd(fr)) {
            xa_be_a64_emit(vec![sym("v-mov"), freg, val], st)
        } else {
            xa_be_a64_emit(vec![sym("fmov-dd"), freg, val], st)
        }
    } else if al_eq(tag, sym("mem")) {
        xa_be_a64_emit_load_off(sym("d"), freg, 29, val, 17, st)
    } else if (al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        xa_be_a64_emit_load_off(sym("q"), freg, 29, val, 17, st)
    } else if al_eq(tag, sym("gpr")) {
        xa_be_a64_emit(vec![sym("fmov-dx"), freg, val], st)
    } else {
        st
    }
}

/// Save an FPR to `[base + off]` using 16B `str-q`/`stur-q` when SIMD is active, else 8B `str-d`/`stur-d`.
pub fn xa_be_a64_fpr_save_st(fr: Val, base: Val, off: Val, freg: Val, st: Val) -> Val {
    xa_be_a64_emit_store_off((if al_truthy(xa_be_a64_fr_has_simd(fr)) { sym("q") } else { sym("d") }), freg, base, off, 17, st)
}

/// Restore an FPR from `[base + off]` using 16B `ldr-q`/`ldur-q` when SIMD is active, else 8B `ldr-d`/`ldur-d`.
pub fn xa_be_a64_fpr_rest_st(fr: Val, freg: Val, base: Val, off: Val, st: Val) -> Val {
    xa_be_a64_emit_load_off((if al_truthy(xa_be_a64_fr_has_simd(fr)) { sym("q") } else { sym("d") }), freg, base, off, 17, st)
}

/// Store FPR `freg` into a resolved destination, preserving full 128-bit lanes when SIMD is active.
pub fn xa_be_a64_store_fpr(xloc: Val, freg: Val, fr: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("fpr")) {
        if (val == freg) {
            st
        } else if al_truthy(xa_be_a64_fr_has_simd(fr)) {
            xa_be_a64_emit(vec![sym("v-mov"), val, freg], st)
        } else {
            xa_be_a64_emit(vec![sym("fmov-dd"), val, freg], st)
        }
    } else if al_eq(tag, sym("mem")) {
        xa_be_a64_emit_store_off(sym("d"), freg, 29, val, 17, st)
    } else if (al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        xa_be_a64_emit_store_off(sym("q"), freg, 29, val, 17, st)
    } else if al_eq(tag, sym("gpr")) {
        xa_be_a64_emit(vec![sym("fmov-xd"), val, freg], st)
    } else {
        st
    }
}

/// Never clobbers x16 (parcopy cycle temp)!
/// Emit a move between any two resolved AArch64 locations (routing mem-to-mem via x17 or q30)
/// while strictly preserving parcopy cycle temporary `x16`.
pub fn xa_be_a64_mov_xloc(dst_xloc: Val, src_xloc: Val, fr: Val, st: Val) -> Val {
    if (dst_xloc == src_xloc) {
        st
    } else {
        let dt = head(dst_xloc);
        let dv = tail(dst_xloc);
        let s_t = head(src_xloc);
        let sv = tail(src_xloc);
        if al_eq(dt, sym("gpr")) {
            xa_be_a64_load_gpr(src_xloc, dv, st)
        } else if al_eq(s_t, sym("gpr")) {
            xa_be_a64_store_gpr(dst_xloc, sv, st)
        } else if al_eq(dt, sym("fpr")) {
            xa_be_a64_load_fpr(src_xloc, dv, fr, st)
        } else if al_eq(s_t, sym("fpr")) {
            xa_be_a64_store_fpr(dst_xloc, sv, fr, st)
        } else if ((al_eq(dt, sym("mem-simd")) || al_eq(dt, sym("mem-16tmp"))) && (al_eq(s_t, sym("mem-simd")) || al_eq(s_t, sym("mem-16tmp")))) {
            if (al_truthy(xa_be_a64_off_direct_p(sv, 16)) && al_truthy(xa_be_a64_off_direct_p(dv, 16))) {
                let __th_1 = st;
                let __th_2 = xa_be_a64_emit_load_off(sym("q"), 30, 29, sv, 17, __th_1);
                xa_be_a64_emit_store_off(sym("q"), 30, 29, dv, 17, __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 31, 0], __th_2);
                let __th_4 = xa_be_a64_emit_load_off(sym("q"), 30, 29, sv, 17, __th_3);
                let __th_5 = xa_be_a64_emit_store_off(sym("q"), 30, 29, dv, 17, __th_4);
                let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 31, 0], __th_5);
                xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_6)
            }
        } else {
            let st1 = xa_be_a64_emit_load_off(sym("x"), 17, 29, sv, 17, st);
            if al_truthy(xa_be_a64_off_direct_p(dv, 8)) {
                xa_be_a64_emit_store_off(sym("x"), 17, 29, dv, 17, st1)
            } else {
                let __th_1 = st1;
                let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 31, 0], __th_2);
                let __th_4 = xa_be_a64_emit_add_off(16, 29, dv, 16, __th_3);
                let __th_5 = xa_be_a64_emit(vec![sym("str-x"), 17, 16, 0], __th_4);
                let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 31, 0], __th_5);
                xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_6)
            }
        }
    }
}

/// Lower a cycle-free RA parallel-copy move list into AArch64 instructions.
pub fn xa_be_a64_emit_parcopy_movs(movs: Val, fr: Val, st: Val) -> Val {
    if movs.is_none() {
        st
    } else {
        let m = head(movs);
        let dloc = xa_be_a64_resolve_loc(nth(1, m), fr);
        let sloc = xa_be_a64_resolve_loc(nth(2, m), fr);
        xa_be_a64_emit_parcopy_movs(tail(movs), fr, xa_be_a64_mov_xloc(dloc, sloc, fr, st))
    }
}

/// Emit an 8B-aligned immutable f64 heap box (header 4312 + bits) in `.data` and load its tag-5 pointer.
pub fn xa_be_a64_emit_static_f64_box(bits: Val, reg: Val, st: Val) -> Val {
    let lp = xa_be_a64_new_data_lbl("xba_df64_", st);
    let lbl = head(lp);
    let st1 = tail(lp);
    let __th_1 = {
    let __th_1 = nth(2, st1);
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
    let __th_4 = xa_cmod_emit_data(vec![46, 4312], __th_3);
    xa_cmod_emit_data(vec![46, bits], __th_4)
};
    let __th_2 = vec![nth(0, st1), nth(1, st1), __th_1];
    let __th_3 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_2);
    xa_be_a64_emit(vec![sym("add-i"), reg, reg, 5], __th_3)
}

/// Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
/// 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
pub fn xa_be_a64_emit_raw_str_data(lbl: Val, payload: Val, cm: Val) -> Val {
    let n = payload.len();
    let __th_1 = cm;
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
    let __th_4 = xa_cmod_emit_data(vec![48, payload], __th_3);
    xa_cmod_emit_data(vec![49, (xa_be_a64_align_up((n + 1), 8) - n)], __th_4)
}

/// Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-a64-load-const-reg and laid
/// out by the AArch64 data pipeline from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
pub fn xa_be_a64_raw_str_align_ok_p(n: Val) -> Val {
    if (n < 0) {
        true
    } else {
        let dm = xa_sb_put("rs", vec!["raw", (&"0123456789abcdefghijklmnopqrstuvwxyz"[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)], HashMap::new());
        let st = xa_be_a64_load_const_reg(vec![sym("imm-data"), "rs"], 0, None, dm, vec![None, None, xa_cmod_new()]);
        let forms = xa_be_a64_x86data_to_a64_loop(reverse(xa_cmod_xcmdata(nth(2, st))), None);
        let lay = xa_be_a64_layout_loop(forms, 3, 0, None, HashMap::new());
        let li = nth(1, forms);
        if (al_eq(head(li), sym("lbl")) && (xa_be_a64_lookup_lbl(nth(1, li), tail(lay), None) == 8) && (head(lay) == (8 + xa_be_a64_align_up((n + 1), 8)))) {
            xa_be_a64_raw_str_align_ok_p((n - 1))
        } else {
            None
        }
    }
}

/// Self-test helper: an xa-rt-data-bclo static closure record, converted and laid out like AArch64 .data from an odd
/// offset, must self-align to 8 (its tagged value is address + 4) and span exactly 40 bytes.
pub fn xa_be_a64_bclo_align_ok_p() -> Val {
    let lay = xa_be_a64_layout_loop(xa_be_a64_x86data_to_a64_loop(reverse(xa_rt_data_bclo("c", "f", 1, None)), None), 3, 0, None, HashMap::new());
    ((xa_be_a64_lookup_lbl("c", tail(lay), None) == 8) && (head(lay) == 48))
}

/// Pack a list of bytes little-endian into 64-bit data words in the module data section.
pub fn xa_be_a64_emit_byte_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        let b0 = (head(xs) & 255);
        let r1 = tail(xs);
        let b1 = (if pairp(r1) { (head(r1) & 255) } else { 0 });
        let r2 = (if pairp(r1) { tail(r1) } else { None });
        let b2 = (if pairp(r2) { (head(r2) & 255) } else { 0 });
        let r3 = (if pairp(r2) { tail(r2) } else { None });
        let b3 = (if pairp(r3) { (head(r3) & 255) } else { 0 });
        let r4 = (if pairp(r3) { tail(r3) } else { None });
        let b4 = (if pairp(r4) { (head(r4) & 255) } else { 0 });
        let r5 = (if pairp(r4) { tail(r4) } else { None });
        let b5 = (if pairp(r5) { (head(r5) & 255) } else { 0 });
        let r6 = (if pairp(r5) { tail(r5) } else { None });
        let b6 = (if pairp(r6) { (head(r6) & 255) } else { 0 });
        let r7 = (if pairp(r6) { tail(r6) } else { None });
        let b7 = (if pairp(r7) { (head(r7) & 255) } else { 0 });
        let rest = (if pairp(r7) { tail(r7) } else { None });
        let lo32 = (b0 + ((b1 * 256) + ((b2 * 65536) + (b3 * 16777216))));
        let hi32 = (b4 + ((b5 * 256) + ((b6 * 65536) + (b7 * 16777216))));
        let qw = xa_be_a64_u64_to_i64((lo32 + (hi32 * 4294967296)));
        xa_be_a64_emit_byte_list_data(rest, xa_cmod_emit_data(vec![46, qw], cm))
    }
}

/// Emit a sequence of 64-bit integer words into the module data section.
pub fn xa_be_a64_emit_i64_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        xa_be_a64_emit_i64_list_data(tail(xs), xa_cmod_emit_data(vec![46, head(xs)], cm))
    }
}

/// Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
pub fn xa_be_a64_emit_i32_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        let w0 = al_mod((head(xs) + 4294967296), 4294967296);
        let w1 = (if pairp(tail(xs)) { al_mod((head(tail(xs)) + 4294967296), 4294967296) } else { 0 });
        let rest = (if pairp(tail(xs)) { tail(tail(xs)) } else { None });
        let qw = xa_be_a64_u64_to_i64((w0 + (w1 * 4294967296)));
        xa_be_a64_emit_i32_list_data(rest, xa_cmod_emit_data(vec![46, qw], cm))
    }
}

/// Load constant operand into GPR `reg` (reg != x17 if cmod load/adr needed)
pub fn xa_be_a64_load_const_reg(op: Val, reg: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    let a1 = xa_air_v_op_arg1(op);
    if al_eq(tag, sym("imm-nil")) {
        xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
    } else if al_eq(tag, sym("imm-t")) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, "rt_val_t"], __th_1);
        xa_be_a64_emit(vec![sym("ldr-x"), reg, reg, 0], __th_2)
    } else if al_eq(tag, sym("imm-i")) {
        if al_truthy(box_int_p) {
            if al_truthy(xa_be_a64_fixnum_fits(a1)) {
                xa_be_a64_emit_imm64(reg, (a1 * 8), st)
            } else {
                let pair = xa_cmod_intern_big(number_to_string(a1), nth(2, st));
                let lbl = xa_obj_sym("xbig_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                let __th_1 = st1;
                let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_1);
                xa_be_a64_emit(vec![sym("ldr-x"), reg, reg, 0], __th_2)
            }
        } else {
            xa_be_a64_emit_imm64(reg, a1, st)
        }
    } else if al_eq(tag, sym("imm-sym")) {
        let low = string_downcase(a1);
        if (low == "t") {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, "rt_val_t"], __th_1);
            xa_be_a64_emit(vec![sym("ldr-x"), reg, reg, 0], __th_2)
        } else {
            let pair = xa_cmod_intern_sym(low, nth(2, st));
            let lbl = xa_obj_sym("xsym_", head(pair), tail(pair));
            let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
            let __th_1 = st1;
            let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_1);
            xa_be_a64_emit(vec![sym("ldr-x"), reg, reg, 0], __th_2)
        }
    } else if al_eq(tag, sym("imm-str")) {
        if (a1.len() == 0) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, "rt_val_empty_str"], __th_1);
            xa_be_a64_emit(vec![sym("ldr-x"), reg, reg, 0], __th_2)
        } else {
            let pair = xa_cmod_intern_str(a1, nth(2, st));
            let lbl = xa_obj_sym("xstr_", head(pair), tail(pair));
            let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
            let __th_1 = st1;
            let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_1);
            xa_be_a64_emit(vec![sym("add-i"), reg, reg, 2], __th_2)
        }
    } else if al_eq(tag, sym("imm-f")) {
        let spbits = xa_be_a64_float_special_bits(a1);
        if (!spbits.is_none()) {
            if al_truthy(box_int_p) {
                xa_be_a64_emit_static_f64_box(spbits, reg, st)
            } else {
                xa_be_a64_emit_imm64(reg, spbits, st)
            }
        } else if al_truthy(xa_air_hex_imm_p(a1)) {
            let hbits = xa_be_a64_parse_hex_i64(a1);
            if al_truthy(box_int_p) {
                xa_be_a64_emit_static_f64_box(hbits, reg, st)
            } else {
                xa_be_a64_emit_imm64(reg, hbits, st)
            }
        } else {
            let bits = xa_be_a64_f64_to_bits(f64(a1));
            if al_truthy(box_int_p) {
                xa_be_a64_emit_static_f64_box(bits, reg, st)
            } else {
                xa_be_a64_emit_imm64(reg, bits, st)
            }
        }
    } else if al_eq(tag, sym("imm-data")) {
        let entry = (if data_map.is_none() { None } else { data_map.get(a1) });
        if entry.is_none() {
            xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
        } else {
            let kind = nth(0, entry);
            let payload = nth(1, entry);
            if (kind == "string") {
                xa_be_a64_load_const_reg(vec![sym("imm-str"), payload], reg, box_int_p, data_map, st)
            } else if (kind == "bytes") {
                if stringp(payload) {
                    xa_be_a64_load_const_reg(vec![sym("imm-str"), payload], reg, box_int_p, data_map, st)
                } else {
                    let lp = xa_be_a64_new_data_lbl("xba_db_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let bs = xa_be_a64_vec_to_list(payload);
                    let n = xa_list_len(bs);
                    let aligned = xa_be_a64_align_up((17 + n), 8);
                    let hdr = (16 + (aligned * 256));
                    let cm0 = {
    let __th_1 = nth(2, st1);
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
    let __th_4 = xa_cmod_emit_data(vec![46, hdr], __th_3);
    let __th_5 = xa_cmod_emit_data(vec![46, n], __th_4);
    xa_be_a64_emit_byte_list_data(bs, __th_5)
};
                    let cm1 = (if (al_mod(n, 8) == 0) { xa_cmod_emit_data(vec![46, 0], cm0) } else { cm0 });
                    let __th_1 = vec![nth(0, st1), nth(1, st1), cm1];
                    let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_1);
                    xa_be_a64_emit(vec![sym("add-i"), reg, reg, 2], __th_2)
                }
            } else if (kind == "raw") {
                if numberp(payload) {
                    xa_be_a64_emit_imm64(reg, payload, st)
                } else if stringp(payload) {
                    let lp = xa_be_a64_new_data_lbl("xba_dr_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let cm1 = xa_be_a64_emit_raw_str_data(lbl, payload, nth(2, st1));
                    xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], vec![nth(0, st1), nth(1, st1), cm1])
                } else if (pairp(payload) || vecp(payload)) {
                    let lp = xa_be_a64_new_data_lbl("xba_dr_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let bs = xa_be_a64_vec_to_list(payload);
                    let cm1 = xa_be_a64_emit_byte_list_data(bs, xa_cmod_emit_data(vec![0, lbl], xa_cmod_emit_data(vec![50], nth(2, st1))));
                    xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], vec![nth(0, st1), nth(1, st1), cm1])
                } else {
                    xa_be_a64_emit(vec![sym("movz"), reg, 0, 0], st)
                }
            } else if (kind == "symbol") {
                xa_be_a64_load_const_reg(vec![sym("imm-sym"), payload.to_string()], reg, box_int_p, data_map, st)
            } else if (kind == "bigint") {
                let dec = (if stringp(payload) { payload } else { number_to_string(payload) });
                let pair = xa_cmod_intern_big(dec, nth(2, st));
                let lbl = xa_obj_sym("xbig_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                let __th_1 = st1;
                let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_1);
                xa_be_a64_emit(vec![sym("ldr-x"), reg, reg, 0], __th_2)
            } else if (kind == "f64") {
                let s = (if f64p(payload) { f64_to_str(payload) } else { payload.to_string() });
                xa_be_a64_load_const_reg(vec![sym("imm-f"), s], reg, box_int_p, data_map, st)
            } else if ((kind == "u8-vec") || (kind == "i32-vec") || (kind == "i64-vec")) {
                let lp = xa_be_a64_new_data_lbl("xba_dtv_", st);
                let lbl = head(lp);
                let st1 = tail(lp);
                let xs = (if payload.is_none() { None } else { xa_be_a64_vec_to_list(payload) });
                let n = xa_list_len(xs);
                let knum = (if (kind == "u8-vec") { 248 } else { (if (kind == "i32-vec") { 184 } else { 136 }) });
                let eb = (if (kind == "u8-vec") { 1 } else { (if (kind == "i32-vec") { 4 } else { 8 }) });
                let aligned = xa_be_a64_align_up((16 + (n * eb)), 8);
                let hdr = (knum + (aligned * 256));
                let cm1 = {
    let __th_1 = nth(2, st1);
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
    let __th_4 = xa_cmod_emit_data(vec![46, hdr], __th_3);
    xa_cmod_emit_data(vec![46, n], __th_4)
};
                let __th_1 = (if (kind == "u8-vec") { xa_be_a64_emit_byte_list_data(xs, cm1) } else { (if (kind == "i32-vec") { xa_be_a64_emit_i32_list_data(xs, cm1) } else { xa_be_a64_emit_i64_list_data(xs, cm1) }) });
                let __th_2 = vec![nth(0, st1), nth(1, st1), __th_1];
                let __th_3 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_2);
                xa_be_a64_emit(vec![sym("add-i"), reg, reg, 5], __th_3)
            } else if ((kind == "pair") || (kind == "vec") || (kind == "map")) {
                let qv = xa_be_a64_norm_qval(payload);
                let pair = xa_cmod_add_quote(qv, nth(2, st));
                let lbl = xa_obj_sym("xq_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                let __th_1 = st1;
                let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], __th_1);
                xa_be_a64_emit(vec![sym("ldr-x"), reg, reg, 0], __th_2)
            } else {
                xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
            }
        }
    } else {
        xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
    }
}

/// Look up an AIR vreg's pre-resolved concrete AArch64 operand in O(1), falling back to exact error diagnostics on miss.
pub fn xa_be_a64_vreg_loc(vname: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    let xloc = (al_at(fr, 25)).get(vname);
    if (!xloc.is_none()) {
        xloc
    } else {
        let vid = vmap.get(vname);
        if vid.is_none() {
            panic!("{}", concat("Unknown AIR vreg: ", vname));
        } else {
            let loc = loc_map.get(vid);
            if loc.is_none() {
                panic!("{}", concat("Unallocated AIR vreg: ", vname));
            } else if stringp(loc) {
                let gid = xa_be_a64_gpr_id(loc);
                if (gid >= 0) {
                    cons(sym("gpr"), gid)
                } else {
                    let fid = xa_be_a64_fpr_id(loc);
                    if (fid >= 0) {
                        cons(sym("fpr"), fid)
                    } else {
                        panic!("{}", concat("Unknown A64 register: ", loc));
                    }
                }
            } else {
                let rep = xa_be_a64_fr_vrep_m(fr).get(vid);
                let simd_p = ((!rep.is_none()) && (rep == "simd"));
                xa_be_a64_resolve_loc_typed(loc, simd_p, fr)
            }
        }
    }
}

/// Load either a vreg or a constant AIR operand into target GPR `reg`.
pub fn xa_be_a64_load_op_gpr(op: Val, reg: Val, loc_map: Val, vmap: Val, fr: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_a64_load_gpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), reg, st)
    } else {
        xa_be_a64_load_const_reg(op, reg, box_int_p, data_map, st)
    }
}

/// Load a vreg or constant AIR operand into FPR `freg`, using `tmp-gpr` to stage constant bit patterns.
pub fn xa_be_a64_load_op_fpr_with_tmp(op: Val, freg: Val, tmp_gpr: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    if al_eq(tag, sym("var")) {
        xa_be_a64_load_fpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), freg, fr, st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_const_reg(op, tmp_gpr, None, data_map, __th_1);
        xa_be_a64_emit(vec![sym("fmov-dx"), freg, tmp_gpr], __th_2)
    }
}

/// Load a vreg or constant AIR operand into FPR `freg` using default scratch `x16`.
pub fn xa_be_a64_load_op_fpr(op: Val, freg: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_a64_load_op_fpr_with_tmp(op, freg, 16, loc_map, vmap, fr, data_map, st)
}

/// Materialize a constant AIR operand into a GPR or memory destination (routing mem stores through `x16`).
pub fn xa_be_a64_store_const_xloc(dst_xloc: Val, op: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(head(dst_xloc), sym("gpr")) {
        xa_be_a64_load_const_reg(op, tail(dst_xloc), box_int_p, data_map, st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_const_reg(op, 16, box_int_p, data_map, __th_1);
        xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
    }
}

/// Move any AIR operand (vreg or constant) into any resolved AArch64 destination.
pub fn xa_be_a64_move_op_to_xloc(dst_xloc: Val, op: Val, loc_map: Val, vmap: Val, fr: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        let sloc = xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr);
        xa_be_a64_mov_xloc(dst_xloc, sloc, fr, st)
    } else if al_eq(head(dst_xloc), sym("fpr")) {
        xa_be_a64_load_op_fpr(op, tail(dst_xloc), loc_map, vmap, fr, data_map, st)
    } else {
        xa_be_a64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st)
    }
}

pub fn xa_be_a64_mir_use_kind(opstr: Val) -> Val {
    let n = opstr.len();
    if ((n < 5) || (!(al_at(opstr, 0) == 108))) {
        0
    } else {
        match al_at(opstr, 2) {
            109 => {
                if ((opstr == "l.memcpy") || (opstr == "l.memset")) {
                    1
                } else {
                    0
                }
            }
            115 => {
                if (opstr == "l.sys") {
                    2
                } else {
                    0
                }
            }
            _ => {
                0
            }
        }
    }
}

/// Bundle per-instruction AArch64 RA use-constraint parameters (op name, arg/ret regs, FP regs, call flag).
pub fn xa_be_a64_mir_mk_use_cfg(opstr: Val, target: Val, fixed_call_p: Val, ret_p: Val) -> Val {
    let ukind = (if al_truthy(fixed_call_p) { 0 } else { xa_be_a64_mir_use_kind(opstr) });
    let arg_regs = (if al_truthy(fixed_call_p) { (if al_truthy(ret_p) { xa_air_ra_tgt_rets(target) } else { xa_air_ra_tgt_args(target) }) } else { None });
    let n_targs = (if arg_regs.is_none() { 0 } else { xa_list_len(arg_regs) });
    let tfp = (if al_truthy(fixed_call_p) { xa_air_ra_tgt_fp(target) } else { None });
    vec![ukind, arg_regs, tfp, fixed_call_p, n_targs]
}

pub fn xa_be_a64_mir_add_uses_nofixed(raw_args: Val, vmap: Val, vrep_m: Val, acc: Val) -> Val {
    if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
        } else {
            let vid = vmap.get(xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
            } else {
                let rh = vrep_m.get(vid);
                let con = (if ((!rh.is_none()) && ((rh == "f64") || (rh == "f32") || (rh == "simd"))) { sym("fp") } else { sym("any") });
                xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, cons(xa_air_ra_mk_use(vid, con), acc))
            }
        }
    }
}

/// Translate AIR operand uses into AArch64 RA constraints (x0..x7 / d0..d7 for calls/rets,
/// x0..x2 for memcpy/memset, x8+x0..x5 for Linux AArch64 syscalls), relaxing duplicate fixed vreg uses.
pub fn xa_be_a64_mir_add_uses_raw(raw_args: Val, raw_idx: Val, vmap: Val, vrep_m: Val, ucfg: Val, gidx: Val, fidx: Val, fixed_seen: Val, acc: Val) -> Val {
    if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
        } else {
            let vid = vmap.get(xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
            } else {
                let rh = vrep_m.get(vid);
                let fp_or_simd = ((!rh.is_none()) && ((rh == "f64") || ((rh == "f32") || (rh == "simd"))));
                let ukind = nth(0, ucfg);
                let targs = nth(1, ucfg);
                let tfp = nth(2, ucfg);
                let fixed_call_p = nth(3, ucfg);
                let n_targs = nth(4, ucfg);
                let con_raw = (if al_truthy(fixed_call_p) { (if al_truthy(fp_or_simd) { (if (fidx < 8) { vec![sym("fixed"), nth(fidx, tfp)] } else { sym("fp") }) } else { (if (gidx < n_targs) { vec![sym("fixed"), nth(gidx, targs)] } else { sym("any") }) }) } else { (if ((ukind == 1) && (raw_idx < 3)) { vec![sym("fixed"), nth(raw_idx, vec!["x0", "x1", "x2"])] } else { (if ((ukind == 2) && (raw_idx < 7)) { vec![sym("fixed"), nth(raw_idx, vec!["x8", "x0", "x1", "x2", "x3", "x4", "x5"])] } else { (if al_truthy(fp_or_simd) { sym("fp") } else { sym("any") }) }) }) });
                let is_fixed = (pairp(con_raw) && al_eq(head(con_raw), sym("fixed")));
                let dup_fixed = (if al_truthy(is_fixed) { ((!fixed_seen.is_none()) && fixed_seen.contains_key(vid)) } else { None });
                let con = (if al_truthy(dup_fixed) { (if al_truthy(fp_or_simd) { sym("fp") } else { sym("any") }) } else { con_raw });
                let fseen1 = (if (al_truthy(is_fixed) && (!al_truthy(dup_fixed))) { map_put((if fixed_seen.is_none() { HashMap::new() } else { fixed_seen }), vid, true) } else { fixed_seen });
                let gidx1 = (if (al_truthy(fixed_call_p) && (!al_truthy(fp_or_simd))) { al_wrap((gidx + 1)) } else { gidx });
                let fidx1 = (if (al_truthy(fixed_call_p) && al_truthy(fp_or_simd)) { al_wrap((fidx + 1)) } else { fidx });
                xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx1, fidx1, fseen1, cons(xa_air_ra_mk_use(vid, con), acc))
            }
        }
    }
}

/// Attach AArch64 RA definition constraints (x0 for `l.sys`, x0..x7 / d0..d7 for calls/rets) to instruction defs.
pub fn xa_be_a64_mir_build_defs_loop(dvids: Val, idx: Val, vrep_m: Val, sys_p: Val, trets: Val, n_trets: Val, tfp: Val, call_or_ret: Val, gidx: Val, fidx: Val, acc: Val) -> Val {
    if dvids.is_none() {
        reverse(acc)
    } else {
        let vid = head(dvids);
        let rh = vrep_m.get(vid);
        let fp_or_simd = ((!rh.is_none()) && ((rh == "f64") || ((rh == "f32") || (rh == "simd"))));
        let con = (if ((idx == 0) && al_truthy(sys_p)) { vec![sym("fixed"), "x0"] } else { (if al_truthy(call_or_ret) { (if al_truthy(fp_or_simd) { (if (fidx < 8) { vec![sym("fixed"), nth(fidx, tfp)] } else { sym("fp") }) } else { (if (gidx < n_trets) { vec![sym("fixed"), nth(gidx, trets)] } else { sym("any") }) }) } else { (if al_truthy(fp_or_simd) { sym("fp") } else { sym("any") }) }) });
        let gidx1 = (if (al_truthy(call_or_ret) && (!al_truthy(fp_or_simd))) { al_wrap((gidx + 1)) } else { gidx });
        let fidx1 = (if (al_truthy(call_or_ret) && al_truthy(fp_or_simd)) { al_wrap((fidx + 1)) } else { fidx });
        xa_be_a64_mir_build_defs_loop(tail(dvids), al_wrap((idx + 1)), vrep_m, sys_p, trets, n_trets, tfp, call_or_ret, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc))
    }
}

pub fn xa_be_a64_mir_build_defs(dvids: Val, idx: Val, vrep_m: Val, opstr: Val, target: Val, call_p: Val, ret_p: Val, gidx: Val, fidx: Val, acc: Val) -> Val {
    let call_or_ret = (if al_truthy(call_p) { call_p } else { ret_p });
    let sys_p = ((!al_truthy(call_or_ret)) && (opstr == "l.sys"));
    let trets = (if al_truthy(call_or_ret) { xa_air_ra_tgt_rets(target) } else { None });
    let n_trets = (if al_truthy(call_or_ret) { xa_list_len(trets) } else { 0 });
    let tfp = (if al_truthy(call_or_ret) { xa_air_ra_tgt_fp(target) } else { None });
    xa_be_a64_mir_build_defs_loop(dvids, idx, vrep_m, sys_p, trets, n_trets, tfp, call_or_ret, gidx, fidx, acc)
}

/// Lower one AIR instruction into an RA MIR instruction with safepoint/call/arena/catch flags and clobbers.
pub fn xa_be_a64_mir_inst(ins: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val) -> Val {
    let opstr = xa_air_inst_op(ins).to_string();
    let c0 = (if (opstr.len() > 0) { al_at(opstr, 0) } else { 0 });
    let raw_args = xa_air_inst_args(ins);
    let def_vids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None);
    if (c0 == 108) {
        let c2 = (if (opstr.len() > 2) { al_at(opstr, 2) } else { 0 });
        let alloc_p = ((c2 == 97) && ((opstr == "l.alloc") || (opstr == "l.alloc.fill")));
        let wb_p = ((c2 == 115) && (opstr == "l.store.wb"));
        let memset_p = ((c2 == 109) && (opstr == "l.memset"));
        let memcpy_p = ((c2 == 109) && (opstr == "l.memcpy"));
        let sys_p = ((c2 == 115) && (opstr == "l.sys"));
        let flags = (if al_truthy(alloc_p) { 1 } else { 0 });
        let clobbers = (if (al_truthy(alloc_p) || al_truthy(wb_p) || al_truthy(memset_p)) { all_caller_clobs } else { (if al_truthy(sys_p) { vec!["x0", "x1", "x2", "x3", "x4", "x5", "x8"] } else { (if al_truthy(memcpy_p) { vec!["x0", "x1", "x2", "x3"] } else { None }) }) });
        let ukind = (if (al_truthy(memcpy_p) || al_truthy(memset_p)) { 1 } else { (if al_truthy(sys_p) { 2 } else { 0 }) });
        let uses = (if (ukind == 0) { xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None) } else { xa_be_a64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, vec![ukind, None, None, None, 0], 0, 0, None, None) });
        let defs = (if (def_vids.is_none() || ((c2 == 99) && (opstr == "l.clo.self"))) { None } else { xa_be_a64_mir_build_defs_loop(def_vids, 0, vrep_m, sys_p, None, 0, None, None, 0, 0, None) });
        xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    } else if (c0 == 118) {
        let uses = xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None);
        let defs = (if def_vids.is_none() { None } else { xa_be_a64_mir_build_defs_loop(def_vids, 0, vrep_m, None, None, 0, None, None, 0, 0, None) });
        xa_air_ra_mk_minst(opstr, uses, defs, None, 0)
    } else {
        let attrs = xa_air_inst_attrs(ins);
        let call_p = (if (c0 == 99) { ((opstr == "call") || ((opstr == "call.u") || ((opstr == "call.clo") || (opstr == "call.rt")))) } else { (opstr == "h.mv.call") });
        let clo_call_p = ((opstr == "call.clo") || (opstr == "h.mv.call"));
        let rt_call_p = ((c0 == 99) && (opstr == "call.rt"));
        let rt_callee = (if (al_truthy(rt_call_p) && pairp(raw_args)) { xa_air_v_callee_name(raw_args) } else { None });
        let rt_gc_p = (if rt_callee.is_none() { true } else { (!al_truthy(xa_be_a64_rt_nogc_p(rt_callee))) });
        let nogc_call_p = (if al_truthy(rt_call_p) { (if al_truthy((if (!al_truthy(rt_gc_p)) { true } else { (if pairp(attrs) { {
    let ng_attr = xa_air_v_get_attr(attrs, "nogc");
    ((!ng_attr.is_none()) && ((!tail(ng_attr).is_none()) && ((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28) == 0)))
} } else { None }) })) { (attrs.is_none() || (xa_air_v_has_attr_p(attrs, "safepoint")).is_none()) } else { None }) } else { None });
        let arena_enter_p = ((c0 == 104) && (opstr == "h.arena.enter"));
        let arena_exit_p = ((c0 == 104) && (opstr == "h.arena.exit"));
        let catch_enter_p = ((c0 == 104) && (opstr == "h.catch.enter"));
        let catch_exit_p = ((c0 == 104) && (opstr == "h.catch.exit"));
        let clo_new_sp_p = ((c0 == 104) && ((opstr == "h.clo.new") && (xa_list_len(raw_args) > 1)));
        let safepoint_p = al_or((if al_truthy(call_p) { (!al_truthy(nogc_call_p)) } else { None }), || (if al_truthy(arena_exit_p) { arena_exit_p } else { (if al_truthy(catch_enter_p) { catch_enter_p } else { (if al_truthy(clo_new_sp_p) { clo_new_sp_p } else { (if (c0 == 104) { xa_air_ra_bridge_is_h_gc_op_p(opstr) } else { None }) }) }) }));
        let f0 = (if al_truthy(safepoint_p) { 1 } else { 0 });
        let f1 = (if al_truthy(call_p) { (f0 | 2) } else { f0 });
        let f4 = (if al_truthy(arena_enter_p) { (f1 | 16) } else { f1 });
        let f5 = (if al_truthy(arena_exit_p) { (f4 | 32) } else { f4 });
        let f6 = (if al_truthy(catch_enter_p) { (f5 | 64) } else { f5 });
        let flags = (if al_truthy(catch_exit_p) { (f6 | 128) } else { f6 });
        let clobbers = (if (al_truthy(call_p) || al_truthy(arena_exit_p) || al_truthy(safepoint_p) || al_truthy(arena_enter_p)) { all_caller_clobs } else { None });
        let var_rt_p = (if al_truthy(rt_call_p) { (if (!rt_callee.is_none()) { xa_be_a64_rt_variadic_p(rt_callee) } else { None }) } else { None });
        let fixed_call_p = (if al_truthy(call_p) { ((!al_truthy(clo_call_p)) && (!al_truthy(var_rt_p))) } else { None });
        let uses = (if al_truthy(fixed_call_p) { {
    let ucfg = xa_be_a64_mir_mk_use_cfg(opstr, target, true, None);
    xa_be_a64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, ucfg, 0, 0, None, None)
} } else { xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None) });
        let defs = (if def_vids.is_none() { None } else { xa_be_a64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, 0, 0, None) });
        xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    }
}

/// Collect `l.clo.self` destination vreg ids in one block so closure-self is captured from `x9` at entry.
pub fn xa_be_a64_collect_clo_self_insts(insts: Val, i: Val, n: Val, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins);
        if (al_eq(op, sym("l.clo.self")) || (op == "l.clo.self")) {
            let dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None);
            xa_be_a64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, xa_rev_prepend(dvids, acc))
        } else {
            xa_be_a64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, acc)
        }
    }
}

/// Scan all blocks for `l.clo.self` destinations to attach them to the entry block's live parameters.
pub fn xa_be_a64_collect_clo_self_blks(blocks: Val, i: Val, n: Val, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let insts = xa_air_blk_insts(blk);
        let acc1 = xa_be_a64_collect_clo_self_insts(insts, 0, xa_air_v_ninsts(insts), vmap, acc);
        xa_be_a64_collect_clo_self_blks(blocks, al_wrap((i + 1)), n, vmap, acc1)
    }
}

/// Lower a block's AIR instructions into a list of RA MIR instructions.
pub fn xa_be_a64_mir_insts_loop(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_a64_mir_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(xa_be_a64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs), acc))
    }
}

pub fn xa_be_a64_mir_insts_rev(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val, acc: Val, fmask: Val) -> Val {
    if (i >= n) {
        cons(acc, fmask)
    } else {
        let mi = xa_be_a64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs);
        xa_be_a64_mir_insts_rev(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(mi, acc), (fmask | xa_air_ra_minst_flags(mi)))
    }
}

/// Lower all AIR blocks and terminators into RA MIR blocks, marking frame-retaining tailcalls
/// (`tailcall.clo`, variadic `tailcall.rt`) as safepoints and attaching abnormal catch edges.
pub fn xa_be_a64_mir_blocks_loop(blocks: Val, i: Val, n: Val, bmap: Val, bpvids: Val, vmap: Val, vrep_m: Val, abn_edges_m: Val, target: Val, all_caller_clobs: Val, clo_self_vids: Val, blk_acc: Val, sp_p: Val, catch_p: Val) -> Val {
    if (i >= n) {
        vec![xa_air_list_to_vec(reverse(blk_acc)), sp_p, catch_p]
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let bname = xa_air_blk_name(blk);
        let battrs = xa_air_blk_attrs(blk);
        let cold_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "cold") } else { None });
        let handler_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "handler") } else { None });
        let params0 = al_vec_ref(bpvids, i);
        let params = (if ((i == 0) && pairp(clo_self_vids)) { xa_append_fast(params0, clo_self_vids) } else { params0 });
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let mi_res = xa_be_a64_mir_insts_rev(insts, 0, ni, vmap, vrep_m, target, all_caller_clobs, None, 0);
        let minsts_rev = head(mi_res);
        let body_fmask = tail(mi_res);
        let tm = xa_air_blk_term(blk);
        let tm_op = xa_air_term_op(tm).to_string();
        let tm_args = xa_air_term_args(tm);
        let tcall_p = xa_air_v_tailcall_op_p(tm_op);
        let clo_tcall_p = (tm_op == "tailcall.clo");
        let ret_p = (tm_op == "ret");
        let cret_p = (tm_op == "h.catch-ret");
        let user_trap_p = ((tm_op == "trap") && (pairp(tm_args) && (xa_air_v_op_arg1(head(tm_args)).to_string() == "user")));
        let var_trt_p = (if (tm_op == "tailcall.rt") { (if pairp(tm_args) { xa_be_a64_rt_variadic_p(xa_air_v_callee_name(tm_args)) } else { None }) } else { None });
        let tm_fixed_call_p = (if al_truthy((if al_truthy(ret_p) { ret_p } else { tcall_p })) { ((!al_truthy(clo_tcall_p)) && (!al_truthy(var_trt_p))) } else { None });
        let tm_uses = (if al_truthy(tm_fixed_call_p) { {
    let tm_ucfg = xa_be_a64_mir_mk_use_cfg(tm_op, target, true, ret_p);
    xa_be_a64_mir_add_uses_raw(tm_args, 0, vmap, vrep_m, tm_ucfg, 0, 0, None, None)
} } else { xa_be_a64_mir_add_uses_nofixed(tm_args, vmap, vrep_m, None) });
        let tm_flags = ((if al_truthy(tcall_p) { 2 } else { 0 }) | (if (al_truthy(clo_tcall_p) || al_truthy(var_trt_p) || al_truthy(cret_p) || al_truthy(user_trap_p)) { 1 } else { 0 }));
        let tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags);
        let minsts = reverse(cons(tm_minst, minsts_rev));
        let all_fmask = (body_fmask | tm_flags);
        let hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, ni, bmap, bpvids, vmap, None, None);
        let trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None);
        let abn_succs = abn_edges_m.get(i);
        let succs = xa_air_ra_iset_from_list(xa_append_fast(abn_succs, xa_append_fast(head(hcase_refs), head(trefs))));
        let ecs = xa_append_fast(tail(hcase_refs), tail(trefs));
        let blk_catch = (if al_truthy(handler_p) { handler_p } else { (if (!((all_fmask & 192) == 0)) { true } else { cret_p }) });
        let blk_sp = (if al_truthy(blk_catch) { blk_catch } else { (!((all_fmask & 1) == 0)) });
        let mblk = xa_air_ra_mk_mblk_h(i, bname, cold_p, handler_p, params, minsts, succs, ecs);
        xa_be_a64_mir_blocks_loop(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, cons(mblk, blk_acc), (if al_truthy(sp_p) { sp_p } else { blk_sp }), (if al_truthy(catch_p) { catch_p } else { blk_catch }))
    }
}

/// Fast pre-check for any `handler` block so catch-reachability worklist is skipped in non-catching functions.
pub fn xa_be_a64_any_handler_blk_p(blocks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(xa_air_v_blk_at(blocks, i)), "handler")) {
        true
    } else {
        xa_be_a64_any_handler_blk_p(blocks, al_wrap((i + 1)), n)
    }
}

/// Build the AArch64 MIR function, vreg/block maps, representation map, and closure-self vregs for RA.
pub fn xa_be_a64_build_mir(air_fn: Val, target: Val) -> Val {
    let blocks = xa_air_fn_blocks(air_fn);
    let nblks = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let vars = xa_air_v_ordered_vars(air_fn);
    let vr = xa_air_ra_bridge_vregs_loop(vars, valtbl, 0, HashMap::new(), HashMap::new(), None);
    let vmap = nth(0, vr);
    let vrep_m = nth(1, vr);
    let vregs = nth(2, vr);
    let bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, HashMap::new());
    let bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None);
    let clo_self_vids = xa_be_a64_collect_clo_self_blks(blocks, 0, nblks, vmap, None);
    let abn_edges_m = (if ((nblks == 0) || (!(al_truthy(xa_be_a64_any_handler_blk_p(blocks, 0, nblks))))) { HashMap::new() } else { xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, cons(None, None)), map_put(HashMap::new(), 0, true), blocks, bmap, map_put(HashMap::new(), 0, None), HashMap::new()) });
    let all_caller_clobs = xa_append_fast(xa_air_ra_tgt_scratch(target), xa_air_ra_tgt_fp(target));
    let bres = xa_be_a64_mir_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, None, None, None);
    vec![xa_air_ra_mk_mfn(xa_air_fn_name(air_fn), vregs, nth(0, bres), nth(1, bres), nth(2, bres), xa_air_fn_attrs(air_fn)), vmap, vrep_m, bmap, clo_self_vids]
}

/// Save callee-saved root GPRs into counted GC slots, pairing adjacent slots into `stp-off` when in simm7 range.
pub fn xa_be_a64_save_regs_onto_gc(regs: Val, idx: Val, st: Val) -> Val {
    if regs.is_none() {
        st
    } else {
        let rid0 = xa_be_a64_gpr_id(head(regs));
        let off0 = xa_be_a64_gc_slot_off(idx);
        if pairp(tail(regs)) {
            let rid1 = xa_be_a64_gpr_id(head(tail(regs)));
            let off1 = xa_be_a64_gc_slot_off(al_wrap((idx + 1)));
            if ((off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
                xa_be_a64_save_regs_onto_gc(tail(tail(regs)), al_wrap((idx + 2)), xa_be_a64_emit(vec![sym("stp-off"), rid1, rid0, 29, al_div(off1, 8)], st))
            } else {
                xa_be_a64_save_regs_onto_gc(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_store_off(sym("x"), rid0, 29, off0, 17, st))
            }
        } else {
            xa_be_a64_save_regs_onto_gc(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_store_off(sym("x"), rid0, 29, off0, 17, st))
        }
    }
}

/// Zero-initialize remaining counted GC slots with tagged nil (`x16 = 7`), pairing adjacent stores via `stp-off`.
pub fn xa_be_a64_init_nil_slots_loop(idx: Val, lim: Val, st: Val) -> Val {
    if (idx >= lim) {
        st
    } else if (al_wrap((idx + 1)) < lim) {
        let off1 = xa_be_a64_gc_slot_off(al_wrap((idx + 1)));
        if ((off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
            xa_be_a64_init_nil_slots_loop(al_wrap((idx + 2)), lim, xa_be_a64_emit(vec![sym("stp-off"), 16, 16, 29, al_div(off1, 8)], st))
        } else {
            xa_be_a64_init_nil_slots_loop(al_wrap((idx + 1)), lim, xa_be_a64_emit_store_off(sym("x"), 16, 29, xa_be_a64_gc_slot_off(idx), 17, st))
        }
    } else {
        xa_be_a64_init_nil_slots_loop(al_wrap((idx + 1)), lim, xa_be_a64_emit_store_off(sym("x"), 16, 29, xa_be_a64_gc_slot_off(idx), 17, st))
    }
}

/// Save raw callee-saved GPRs or FPRs to their frame slots, pairing adjacent GPRs into `stp-off` when in range.
pub fn xa_be_a64_save_raw_pairs(wk: Val, pairs: Val, st: Val) -> Val {
    if pairs.is_none() {
        st
    } else {
        let p0 = head(pairs);
        let r0 = (if al_eq(wk, sym("d")) { xa_be_a64_fpr_id(head(p0)) } else { xa_be_a64_gpr_id(head(p0)) });
        let off0 = tail(p0);
        if (al_eq(wk, sym("x")) && pairp(tail(pairs))) {
            let p1 = head(tail(pairs));
            let r1 = xa_be_a64_gpr_id(head(p1));
            let off1 = tail(p1);
            if ((off1 == al_wrap((off0 - 8))) && (off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
                xa_be_a64_save_raw_pairs(wk, tail(tail(pairs)), xa_be_a64_emit(vec![sym("stp-off"), r1, r0, 29, al_div(off1, 8)], st))
            } else {
                xa_be_a64_save_raw_pairs(wk, tail(pairs), xa_be_a64_emit_store_off(wk, r0, 29, off0, 17, st))
            }
        } else {
            xa_be_a64_save_raw_pairs(wk, tail(pairs), xa_be_a64_emit_store_off(wk, r0, 29, off0, 17, st))
        }
    }
}

/// Restore callee-saved root GPRs from counted GC slots, pairing adjacent loads into `ldp-off` when safe.
pub fn xa_be_a64_restore_roots_counted(regs: Val, idx: Val, st: Val) -> Val {
    if regs.is_none() {
        st
    } else {
        let rid0 = xa_be_a64_gpr_id(head(regs));
        let off0 = xa_be_a64_gc_slot_off(idx);
        if pairp(tail(regs)) {
            let rid1 = xa_be_a64_gpr_id(head(tail(regs)));
            let off1 = xa_be_a64_gc_slot_off(al_wrap((idx + 1)));
            if ((!(rid0 == rid1)) && (off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
                xa_be_a64_restore_roots_counted(tail(tail(regs)), al_wrap((idx + 2)), xa_be_a64_emit(vec![sym("ldp-off"), rid1, rid0, 29, al_div(off1, 8)], st))
            } else {
                xa_be_a64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_load_off(sym("x"), rid0, 29, off0, 17, st))
            }
        } else {
            xa_be_a64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_load_off(sym("x"), rid0, 29, off0, 17, st))
        }
    }
}

/// Restore raw callee-saved GPRs or FPRs from their frame slots, pairing adjacent GPR loads via `ldp-off`.
pub fn xa_be_a64_restore_raw_pairs(wk: Val, pairs: Val, st: Val) -> Val {
    if pairs.is_none() {
        st
    } else {
        let p0 = head(pairs);
        let r0 = (if al_eq(wk, sym("d")) { xa_be_a64_fpr_id(head(p0)) } else { xa_be_a64_gpr_id(head(p0)) });
        let off0 = tail(p0);
        if (al_eq(wk, sym("x")) && pairp(tail(pairs))) {
            let p1 = head(tail(pairs));
            let r1 = xa_be_a64_gpr_id(head(p1));
            let off1 = tail(p1);
            if ((!(r0 == r1)) && (off1 == al_wrap((off0 - 8))) && (off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
                xa_be_a64_restore_raw_pairs(wk, tail(tail(pairs)), xa_be_a64_emit(vec![sym("ldp-off"), r1, r0, 29, al_div(off1, 8)], st))
            } else {
                xa_be_a64_restore_raw_pairs(wk, tail(pairs), xa_be_a64_emit_load_off(wk, r0, 29, off0, 17, st))
            }
        } else {
            xa_be_a64_restore_raw_pairs(wk, tail(pairs), xa_be_a64_emit_load_off(wk, r0, 29, off0, 17, st))
        }
    }
}

/// When `(prof-fid N)` is set, increment `xpc_N_c` and record entry `CNTVCT_EL0` counter in the frame.
pub fn xa_be_a64_emit_prof_entry(fr: Val, st: Val) -> Val {
    let fid = xa_be_a64_fr_prof_fid(fr);
    if fid.is_none() {
        st
    } else {
        let clbl = concat("xpc_", fid.to_string(), "_c");
        let poff = xa_be_a64_fr_prof_off(fr);
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), 16, clbl], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("ldr-x"), 17, 16, 0], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("add-i"), 17, 17, 1], __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("str-x"), 17, 16, 0], __th_4);
        let __th_6 = xa_be_a64_emit(vec![sym("mrs-cntvct"), 16], __th_5);
        xa_be_a64_emit_store_off(sym("x"), 16, 29, poff, 17, __th_6)
    }
}

/// When `(prof-fid N)` is set, add elapsed `CNTVCT_EL0` ticks since entry into `xpc_N_t`.
pub fn xa_be_a64_emit_prof_exit(fr: Val, st: Val) -> Val {
    let fid = xa_be_a64_fr_prof_fid(fr);
    if fid.is_none() {
        st
    } else {
        let tlbl = concat("xpc_", fid.to_string(), "_t");
        let poff = xa_be_a64_fr_prof_off(fr);
        let t0 = xa_be_a64_pick_gpr_temp(None);
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("str-x"), t0, 31, 0], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("mrs-cntvct"), 16], __th_3);
        let __th_5 = xa_be_a64_emit_load_off(sym("x"), t0, 29, poff, 17, __th_4);
        let __th_6 = xa_be_a64_emit(vec![sym("sub-r"), 16, 16, t0], __th_5);
        let __th_7 = xa_be_a64_emit(vec![sym("adr-lbl"), t0, tlbl], __th_6);
        let __th_8 = xa_be_a64_emit(vec![sym("ldr-x"), 17, t0, 0], __th_7);
        let __th_9 = xa_be_a64_emit(vec![sym("add-r"), 16, 16, 17], __th_8);
        let __th_10 = xa_be_a64_emit(vec![sym("str-x"), 16, t0, 0], __th_9);
        let __th_11 = xa_be_a64_emit(vec![sym("ldr-x"), t0, 31, 0], __th_10);
        xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_11)
    }
}

/// Flatten string/symbol/list entry alias specs into assembly label names.
pub fn xa_be_a64_collect_entry_names(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let x = head(xs);
        if stringp(x) {
            xa_be_a64_collect_entry_names(tail(xs), cons(x, acc))
        } else if symbolp(x) {
            xa_be_a64_collect_entry_names(tail(xs), cons(symbol_to_string(x), acc))
        } else if pairp(x) {
            if al_truthy(xa_air_proper_list_p(x)) {
                xa_be_a64_collect_entry_names(xa_append_fast(x, tail(xs)), acc)
            } else {
                xa_be_a64_collect_entry_names(tail(xs), acc)
            }
        } else {
            xa_be_a64_collect_entry_names(tail(xs), acc)
        }
    }
}

/// Extract additional public entry labels declared via `(entry ...)` function attributes.
pub fn xa_be_a64_fn_entry_aliases(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else {
        let it = head(attrs);
        if (pairp(it) && (head(it).to_string() == "entry") && pairp(tail(it))) {
            xa_be_a64_fn_entry_aliases(tail(attrs), xa_be_a64_collect_entry_names(tail(it), acc))
        } else {
            xa_be_a64_fn_entry_aliases(tail(attrs), acc)
        }
    }
}

/// Emit label definitions for all extra function entry aliases.
pub fn xa_be_a64_emit_entry_aliases(aliases: Val, st: Val) -> Val {
    if aliases.is_none() {
        st
    } else {
        xa_be_a64_emit_entry_aliases(tail(aliases), xa_be_a64_emit(vec![sym("lbl"), head(aliases)], st))
    }
}

/// Emit `sp -= nbytes` using imm12, shifted imm12 (`sub-i12`), or `imm64 + sub-ext` for large frames.
pub fn xa_be_a64_sub_sp(nbytes: Val, st: Val) -> Val {
    if (nbytes <= 0) {
        st
    } else if (nbytes <= 4095) {
        xa_be_a64_emit(vec![sym("sub-i"), 31, 31, nbytes], st)
    } else if ((nbytes <= 16773120) && (al_mod(nbytes, 4096) == 0)) {
        xa_be_a64_emit(vec![sym("sub-i12"), 31, 31, al_div(nbytes, 4096)], st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_imm64(16, nbytes, __th_1);
        xa_be_a64_emit(vec![sym("sub-ext"), 31, 31, 16], __th_2)
    }
}

/// Emit a sandbox fuel decrement on `[x28 + 328]`, trapping to `rt_sandbox_fuel_err` when negative.
pub fn xa_be_a64_emit_sb_fuel(st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 28, 328], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("subs-i"), 16, 16, 1], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("str-x"), 16, 28, 328], __th_3);
    xa_be_a64_emit(vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"], __th_4)
}

/// Emit AArch64 function prologue: entry label(s), `[x28 + 504]` stack guard, optional sandbox fuel check,
/// counted/uncounted/frameless `stp x29, x30` setup, `[x29 - 8]` GC header, callee saves, and profiler hook.
pub fn xa_be_a64_emit_prologue_opts(fn_lbl: Val, aliases: Val, noguard_p: Val, fr: Val, st: Val) -> Val {
    let counted_p = xa_be_a64_fr_counted_p(fr);
    let frameless_p = xa_be_a64_fr_frameless_p(fr);
    let n_tot = xa_be_a64_fr_n_tot(fr);
    let saved_roots = xa_be_a64_fr_saved_roots(fr);
    let k_roots = xa_list_len(saved_roots);
    let tot_below = xa_be_a64_fr_tot_below(fr);
    let sb_p = (if (!al_truthy(noguard_p)) { xa_cmod_sandbox_p(nth(2, st)) } else { None });
    let _sb_fchk = (if (al_truthy(sb_p) && (tot_below > 32768)) { panic!("{}", "Sandbox frame size limit exceeded") } else { true });
    let st0 = xa_be_a64_emit_entry_aliases(aliases, xa_be_a64_emit(vec![sym("lbl"), fn_lbl], st));
    let st1a = (if al_truthy(noguard_p) { st0 } else { {
    let __th_1 = st0;
    let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 28, 504], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-sp"), 31, 16], __th_2);
    xa_be_a64_emit(vec![sym("bcond"), "ls", "rt_sb_stack_err"], __th_3)
} });
    let st1 = (if al_truthy(sb_p) { xa_be_a64_emit_sb_fuel(st1a) } else { st1a });
    if al_truthy(frameless_p) {
        st1
    } else {
        let st2 = {
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit(vec![sym("stp-pre"), 29, 30, 31, -2], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("mov-rr"), 29, 31], __th_2);
    let __th_4 = xa_be_a64_sub_sp(tot_below, __th_3);
    let __th_5 = xa_be_a64_emit_imm64(16, (if al_truthy(counted_p) { n_tot } else { 0 }), __th_4);
    xa_be_a64_emit(vec![sym("stur-x"), 16, 29, -8], __th_5)
};
        let st3 = (if al_truthy(counted_p) { {
    let s3a = xa_be_a64_save_regs_onto_gc(saved_roots, 0, st2);
    if (n_tot > k_roots) {
        let __th_1 = s3a;
        let __th_2 = xa_be_a64_emit(vec![sym("movz"), 16, 7, 0], __th_1);
        xa_be_a64_init_nil_slots_loop(k_roots, n_tot, __th_2)
    } else {
        s3a
    }
} } else { xa_be_a64_save_raw_pairs(sym("x"), xa_be_a64_fr_saved_raw_offs(fr), st2) });
        let __th_1 = st3;
        let __th_2 = xa_be_a64_save_raw_pairs(sym("x"), xa_be_a64_fr_saved_rawsave(fr), __th_1);
        let __th_3 = xa_be_a64_save_raw_pairs(sym("d"), xa_be_a64_fr_saved_fpsave(fr), __th_2);
        xa_be_a64_emit_prof_entry(fr, __th_3)
    }
}

/// Restore callee-saved GC/raw/FP registers and tear down the AArch64 frame (`mov sp, x29; ldp x29, x30`).
pub fn xa_be_a64_emit_epilogue(fr: Val, st: Val) -> Val {
    if al_truthy(xa_be_a64_fr_frameless_p(fr)) {
        st
    } else {
        let st1 = (if al_truthy(xa_be_a64_fr_counted_p(fr)) { xa_be_a64_restore_roots_counted(xa_be_a64_fr_saved_roots(fr), 0, st) } else { xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_raw_offs(fr), st) });
        let __th_1 = st1;
        let __th_2 = xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_rawsave(fr), __th_1);
        let __th_3 = xa_be_a64_restore_raw_pairs(sym("d"), xa_be_a64_fr_saved_fpsave(fr), __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("mov-rr"), 31, 29], __th_3);
        xa_be_a64_emit(vec![sym("ldp-post"), 29, 30, 31, 2], __th_4)
    }
}

/// Bounds-check an overflow parameter/argument slot against the 1024-qword `[x28 + 512..]` buffer.
pub fn xa_be_a64_extra_arg_slot_ok_p(eidx: Val, rk: Val) -> Val {
    let nq = (if al_eq(rk, sym("simd")) { 2 } else { 1 });
    (al_wrap((eidx + nq)) <= 1024)
}

/// Split incoming parameters into AAPCS64 register parcopy pairs (8 GPR, 8 FPR) and `[x28 + 512..]` overflow loads.
pub fn xa_be_a64_entry_param_split(params: Val, gidx: Val, fidx: Val, eidx: Val, loc_map: Val, vmap: Val, live_m: Val, target: Val, reg_pairs: Val, extras: Val) -> Val {
    if params.is_none() {
        if (eidx > 1024) {
            panic!("{}", concat("A64 entry extra-args overflow: max 1024 qwords, got ", eidx.to_string()));
        } else {
            vec![reverse(reg_pairs), reverse(extras), (eidx > 0)]
        }
    } else {
        let p = head(params);
        let pname = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let simd_p = al_eq(rk, sym("simd"));
        let vh = vmap.get(pname);
        let vid = (if vh.is_none() { -1 } else { vh });
        let live_p = ((vid >= 0) && live_m.contains_key(vid));
        let loc_raw = (if (!al_truthy(live_p)) { None } else { loc_map.get(vid) });
        let loc = (if ((!loc_raw.is_none()) && al_truthy(simd_p) && al_truthy(xa_air_ra_raw_slot_p(loc_raw))) { vec![sym("simd-slot"), nth(1, loc_raw)] } else { loc_raw });
        let targs = xa_air_ra_tgt_args(target);
        let tfp = xa_air_ra_tgt_fp(target);
        if al_truthy(fp_or_simd) {
            if (fidx < 8) {
                xa_be_a64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), eidx, loc_map, vmap, live_m, target, (if loc.is_none() { reg_pairs } else { cons(cons(loc, nth(fidx, tfp)), reg_pairs) }), extras)
            } else {
                let next_eidx = al_wrap((eidx + (if al_truthy(simd_p) { 2 } else { 1 })));
                if (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk)))) {
                    panic!("{}", concat("A64 entry extra-args overflow at slot ", eidx.to_string()));
                } else {
                    xa_be_a64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), next_eidx, loc_map, vmap, live_m, target, reg_pairs, (if loc.is_none() { extras } else { cons(vec![eidx, rk, loc], extras) }))
                }
            }
        } else if (gidx < 8) {
            xa_be_a64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, eidx, loc_map, vmap, live_m, target, (if loc.is_none() { reg_pairs } else { cons(cons(loc, nth(gidx, targs)), reg_pairs) }), extras)
        } else {
            if (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, sym("gpr"))))) {
                panic!("{}", concat("A64 entry extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_a64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), loc_map, vmap, live_m, target, reg_pairs, (if loc.is_none() { extras } else { cons(vec![eidx, rk, loc], extras) }))
            }
        }
    }
}

/// Load each overflow parameter from `[x28 + 512 + 8*eidx]` into its allocated GPR, FPR, or stack slot.
pub fn xa_be_a64_load_extra_params_loop(extras: Val, fr: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let it = head(extras);
        let eidx = nth(0, it);
        let rk = nth(1, it);
        let _chk = (if al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk)) { None } else { panic!("{}", concat("A64 callee extra-args overflow at slot ", eidx.to_string())) });
        let xloc = xa_be_a64_resolve_loc_typed(nth(2, it), al_eq(rk, sym("simd")), fr);
        let off = al_wrap((512 + al_wrap((8 * eidx))));
        let st1 = (if al_eq(rk, sym("simd")) { (if al_eq(head(xloc), sym("fpr")) { xa_be_a64_emit_load_off(sym("q"), tail(xloc), 28, off, 17, st) } else { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_load_off(sym("q"), 30, 28, off, 17, __th_1);
    xa_be_a64_store_fpr(xloc, 30, fr, __th_2)
} }) } else { (if al_eq(rk, sym("fp")) { (if al_eq(head(xloc), sym("fpr")) { xa_be_a64_emit_load_off(sym("d"), tail(xloc), 28, off, 17, st) } else { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 28, off, 17, __th_1);
    xa_be_a64_store_gpr(xloc, 16, __th_2)
} }) } else { (if al_eq(head(xloc), sym("gpr")) { xa_be_a64_emit_load_off(sym("x"), tail(xloc), 28, off, 17, st) } else { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 28, off, 17, __th_1);
    xa_be_a64_store_gpr(xloc, 16, __th_2)
} }) }) });
        xa_be_a64_load_extra_params_loop(tail(extras), fr, st1)
    }
}

/// Load overflow parameters (>8 GPR / >8 FPR) and clear `[x28 + 200]` (`extra-argc`) via XZR store.
pub fn xa_be_a64_load_extra_params(has_extra_p: Val, extras: Val, fr: Val, st: Val) -> Val {
    if (!al_truthy(has_extra_p)) {
        st
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_extra_params_loop(extras, fr, __th_1);
        xa_be_a64_emit(vec![sym("str-x"), 31, 28, 200], __th_2)
    }
}

/// Build entry parcopy pairs capturing closure-self from `x9` for live `l.clo.self` vregs.
pub fn xa_be_a64_clo_self_pairs(vids: Val, loc_map: Val, live_m: Val, acc: Val) -> Val {
    if vids.is_none() {
        reverse(acc)
    } else {
        let vid = head(vids);
        let live_p = live_m.contains_key(vid);
        let lh = (if al_truthy(live_p) { loc_map.get(vid) } else { None });
        xa_be_a64_clo_self_pairs(tail(vids), loc_map, live_m, (if lh.is_none() { acc } else { cons(cons(lh, "x9"), acc) }))
    }
}

/// Resolve and emit cycle-free entry parameter and `x9` closure-self copies plus overflow parameter loads.
pub fn xa_be_a64_emit_entry_params(air_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, target: Val, clo_self_vids: Val, st: Val) -> Val {
    let params = xa_air_fn_params(air_fn);
    let live_m = xa_be_a64_fr_live_m(fr);
    let sp = xa_be_a64_entry_param_split(params, 0, 0, 0, loc_map, vmap, live_m, target, None, None);
    let clo_pairs = xa_be_a64_clo_self_pairs(clo_self_vids, loc_map, live_m, None);
    let reg_pairs = xa_append_fast(nth(0, sp), clo_pairs);
    let extras = nth(1, sp);
    let has_extra_p = nth(2, sp);
    let movs = (if reg_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(reg_pairs, "x16") });
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("A64 entry parcopy error: ", nth(1, movs)));
    } else {
        let st1 = xa_be_a64_emit_parcopy_movs(movs, fr, st);
        xa_be_a64_load_extra_params(has_extra_p, extras, fr, st1)
    }
}

/// Width wrapping on GPR
/// Narrow and sign- or zero-extend a GPR via `sbfm`/`ubfm`/`and-bm` for i8, i16, i32, and b1 widths.
pub fn xa_be_a64_wrap_reg_width(reg: Val, wty: Val, signed_p: Val, st: Val) -> Val {
    if (wty == "i8") {
        xa_be_a64_emit(vec![(if al_truthy(signed_p) { sym("sbfm") } else { sym("ubfm") }), reg, reg, 0, 7], st)
    } else if (wty == "i16") {
        xa_be_a64_emit(vec![(if al_truthy(signed_p) { sym("sbfm") } else { sym("ubfm") }), reg, reg, 0, 15], st)
    } else if (wty == "i32") {
        xa_be_a64_emit(vec![(if al_truthy(signed_p) { sym("sbfm") } else { sym("ubfm") }), reg, reg, 0, 31], st)
    } else if (wty == "b1") {
        xa_be_a64_emit(vec![sym("and-bm"), reg, reg, 0, 0], st)
    } else {
        st
    }
}

/// Helper for 3-address GPR ALU
/// Lower 3-address GPR ALU ops (`l.add/sub/mul/and/or/xor`), exploiting commuted immediates,
/// 12-bit/shifted ADD/SUB immediates, and ARMv8 logical bitmask encodings before falling back to register ops.
pub fn xa_be_a64_emit_alu_gpr(rr_op: Val, kind: Val, dst_xloc: Val, op_a: Val, op_b: Val, dty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let swap_p = (al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) && ((!(al_eq(xa_air_v_op_tag(op_b), sym("imm-i")))) && (al_eq(kind, sym("add")) || (al_eq(kind, sym("and")) || (al_eq(kind, sym("or")) || al_eq(kind, sym("xor")))))));
    let lhs = (if al_truthy(swap_p) { op_b } else { op_a });
    let rhs = (if al_truthy(swap_p) { op_a } else { op_b });
    let l_var_p = al_eq(xa_air_v_op_tag(lhs), sym("var"));
    let r_var_p = al_eq(xa_air_v_op_tag(rhs), sym("var"));
    let l_xloc = (if al_truthy(l_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr) } else { None });
    let r_xloc = (if al_truthy(r_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr) } else { None });
    let dg = xa_be_a64_op_gpr_id(dst_xloc);
    let lg = (if al_truthy(l_var_p) { xa_be_a64_op_gpr_id(l_xloc) } else { -1 });
    let rg = (if al_truthy(r_var_p) { xa_be_a64_op_gpr_id(r_xloc) } else { -1 });
    let r_imm_p = al_eq(xa_air_v_op_tag(rhs), sym("imm-i"));
    let r_imm = (if al_truthy(r_imm_p) { xa_air_v_op_arg1(rhs) } else { 0 });
    let is_addsub = (al_eq(kind, sym("add")) || al_eq(kind, sym("sub")));
    let as_imm = (if (!(al_truthy(r_imm_p) && al_truthy(is_addsub))) { None } else { (if ((r_imm >= 0) && (r_imm <= 4095)) { cons((if al_eq(kind, sym("add")) { sym("add-i") } else { sym("sub-i") }), r_imm) } else { (if ((r_imm < 0) && (r_imm >= -4095)) { cons((if al_eq(kind, sym("add")) { sym("sub-i") } else { sym("add-i") }), (0 - r_imm)) } else { (if ((r_imm > 0) && (r_imm <= 16773120) && (al_mod(r_imm, 4096) == 0)) { cons((if al_eq(kind, sym("add")) { sym("add-i12") } else { sym("sub-i12") }), al_div(r_imm, 4096)) } else { (if ((r_imm < 0) && (r_imm >= -16773120) && (al_mod((0 - r_imm), 4096) == 0)) { cons((if al_eq(kind, sym("add")) { sym("sub-i12") } else { sym("add-i12") }), al_div((0 - r_imm), 4096)) } else { None }) }) }) }) });
    let bm = (if (al_truthy(r_imm_p) && (al_eq(kind, sym("and")) || al_eq(kind, sym("or")) || al_eq(kind, sym("xor")))) { xa_be_a64_encode_bitmask(r_imm) } else { None });
    let r_d = (if (dg >= 0) { dg } else { 16 });
    if (!as_imm.is_none()) {
        let ra = (if (lg >= 0) { lg } else { 16 });
        let __th_1 = (if (lg >= 0) { st } else { xa_be_a64_load_op_gpr(lhs, ra, loc_map, vmap, fr, None, data_map, st) });
        let __th_2 = xa_be_a64_emit(vec![head(as_imm), r_d, ra, tail(as_imm)], __th_1);
        let __th_3 = xa_be_a64_wrap_reg_width(r_d, dty, true, __th_2);
        xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
    } else if (!bm.is_none()) {
        let ra = (if (lg >= 0) { lg } else { 16 });
        let base_bm = {
    let __xar_case_k = kind;
    if __xar_case_k == sym("and") {
        sym("and-bm")
    } else if __xar_case_k == sym("or") {
        sym("orr-bm")
    } else {
        sym("eor-bm")
    }
};
        let bm_op = (if (nth(0, bm) == 1) { base_bm } else { xa_be_a64_bm0_op(base_bm) });
        let __th_1 = (if (lg >= 0) { st } else { xa_be_a64_load_op_gpr(lhs, ra, loc_map, vmap, fr, None, data_map, st) });
        let __th_2 = xa_be_a64_emit(vec![bm_op, r_d, ra, nth(1, bm), nth(2, bm)], __th_1);
        let __th_3 = xa_be_a64_wrap_reg_width(r_d, dty, true, __th_2);
        xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
    } else if ((lg >= 0) && (rg >= 0)) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![rr_op, r_d, lg, rg], __th_1);
        let __th_3 = xa_be_a64_wrap_reg_width(r_d, dty, true, __th_2);
        xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
    } else if (lg >= 0) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![rr_op, r_d, lg, 16], __th_2);
        let __th_4 = xa_be_a64_wrap_reg_width(r_d, dty, true, __th_3);
        xa_be_a64_store_gpr(dst_xloc, r_d, __th_4)
    } else if (rg >= 0) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(lhs, 16, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![rr_op, r_d, 16, rg], __th_2);
        let __th_4 = xa_be_a64_wrap_reg_width(r_d, dty, true, __th_3);
        xa_be_a64_store_gpr(dst_xloc, r_d, __th_4)
    } else {
        let t0 = xa_be_a64_pick_gpr_temp((if (dg >= 0) { vec![dg] } else { None }));
        let tmp0 = xa_be_a64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1);
        let __th_3 = xa_be_a64_load_op_gpr(lhs, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_a64_emit(vec![rr_op, r_d, t0, 16], __th_4);
        let __th_6 = xa_be_a64_wrap_reg_width(r_d, dty, true, __th_5);
        let __th_7 = xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_6);
        xa_be_a64_store_gpr(dst_xloc, r_d, __th_7)
    }
}

/// Overflow & Carry arithmetic: sets res_dst and NZCV; optionally materializes flag_dst
pub fn xa_be_a64_emit_alu_ovf_core(op_kind: Val, d_res: Val, d_flag: Val, mat_flag_p: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_a64_op_gpr_id(d_res);
    let fg = (if al_truthy(mat_flag_p) { xa_be_a64_op_gpr_id(d_flag) } else { 0 });
    let is_mul = al_eq(op_kind, sym("mul-ovf"));
    let comm_p = ((al_eq(op_kind, sym("add-ovf")) || al_eq(op_kind, sym("add-c"))) && (al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) && (!(al_eq(xa_air_v_op_tag(op_b), sym("imm-i"))))));
    let lhs = (if al_truthy(comm_p) { op_b } else { op_a });
    let rhs = (if al_truthy(comm_p) { op_a } else { op_b });
    let a_var_p = al_eq(xa_air_v_op_tag(lhs), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(rhs), sym("var"));
    let a_xloc = (if al_truthy(a_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr) } else { None });
    let b_xloc = (if al_truthy(b_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr) } else { None });
    let ag = (if al_truthy(a_var_p) { xa_be_a64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(b_var_p) { xa_be_a64_op_gpr_id(b_xloc) } else { -1 });
    let cc = {
    let __xar_case_k = op_kind;
    if __xar_case_k == sym("add-ovf") || __xar_case_k == sym("sub-ovf") {
        "vs"
    } else if __xar_case_k == sym("add-c") {
        "cs"
    } else if __xar_case_k == sym("sub-c") {
        "cc"
    } else {
        "ne"
    }
};
    if (!al_truthy(is_mul)) {
        let is_add = (al_eq(op_kind, sym("add-ovf")) || al_eq(op_kind, sym("add-c")));
        let is_ovf = (al_eq(op_kind, sym("add-ovf")) || al_eq(op_kind, sym("sub-ovf")));
        let b_imm_p = al_eq(xa_air_v_op_tag(rhs), sym("imm-i"));
        let b_imm = (if al_truthy(b_imm_p) { xa_air_v_op_arg1(rhs) } else { 0 });
        let imm_pair = (if (!al_truthy(b_imm_p)) { None } else { (if ((b_imm >= 0) && (b_imm <= 4095)) { cons((if al_truthy(is_add) { sym("adds-i") } else { sym("subs-i") }), b_imm) } else { (if (al_truthy(is_ovf) && (b_imm < 0) && (b_imm >= -4095)) { cons((if al_eq(op_kind, sym("add-ovf")) { sym("subs-i") } else { sym("adds-i") }), (0 - b_imm)) } else { None }) }) });
        let rr_op = (if al_truthy(is_add) { sym("adds-r") } else { sym("subs-r") });
        let r_res = (if (dg >= 0) { dg } else { 16 });
        let st1 = (if (!imm_pair.is_none()) { {
    let ra = (if (ag >= 0) { ag } else { 16 });
    let __th_1 = (if (ag >= 0) { st } else { xa_be_a64_load_op_gpr(lhs, ra, loc_map, vmap, fr, None, data_map, st) });
    xa_be_a64_emit(vec![head(imm_pair), r_res, ra, tail(imm_pair)], __th_1)
} } else { (if ((ag >= 0) && (bg >= 0)) { xa_be_a64_emit(vec![rr_op, r_res, ag, bg], st) } else { (if (ag >= 0) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_emit(vec![rr_op, r_res, ag, 16], __th_2)
} } else { (if (bg >= 0) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_gpr(lhs, 16, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_emit(vec![rr_op, r_res, 16, bg], __th_2)
} } else { {
    let t0 = xa_be_a64_pick_gpr_temp((if (dg >= 0) { vec![dg] } else { None }));
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1);
    let __th_3 = xa_be_a64_load_op_gpr(lhs, t0, loc_map, vmap, fr, None, data_map, __th_2);
    let __th_4 = xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_3);
    let __th_5 = xa_be_a64_emit(vec![rr_op, r_res, t0, 16], __th_4);
    xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_5)
} }) }) }) });
        let st2 = (if (dg < 0) { xa_be_a64_store_gpr(d_res, r_res, st1) } else { st1 });
        let st3 = (if (!al_truthy(mat_flag_p)) { st2 } else { {
    let r_flg = (if (fg >= 0) { fg } else { 16 });
    let __th_1 = st2;
    let __th_2 = xa_be_a64_emit(vec![sym("cset"), r_flg, cc], __th_1);
    xa_be_a64_store_gpr(d_flag, r_flg, __th_2)
} });
        cons(cc, st3)
    } else {
        let tmp0 = xa_be_a64_fr_tmp0(fr);
        let tmp1 = xa_be_a64_fr_tmp1(fr);
        let forb0 = {
    let f0 = (if (bg >= 0) { vec![bg] } else { None });
    if (dg >= 0) {
        cons(dg, f0)
    } else {
        f0
    }
};
        let t0 = (if (ag >= 0) { ag } else { xa_be_a64_pick_gpr_temp(forb0) });
        let forb1 = (if (dg >= 0) { vec![t0, dg] } else { vec![t0] });
        let t1 = (if (bg >= 0) { bg } else { xa_be_a64_pick_gpr_temp(forb1) });
        let save_t0 = (ag < 0);
        let save_t1 = ((bg < 0) && (!(t1 == t0)));
        let r_res = (if (dg >= 0) { dg } else { 17 });
        let s0 = (if al_truthy(save_t0) { xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, st) } else { st });
        let s1 = (if al_truthy(save_t1) { xa_be_a64_emit_store_off(sym("x"), t1, 29, tmp1, 17, s0) } else { s0 });
        let s2 = (if al_truthy(save_t0) { xa_be_a64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, s1) } else { s1 });
        let s3 = (if (bg < 0) { xa_be_a64_load_op_gpr(op_b, t1, loc_map, vmap, fr, None, data_map, s2) } else { s2 });
        let s4 = {
    let __th_1 = s3;
    let __th_2 = xa_be_a64_emit(vec![sym("smulh"), 16, t0, t1], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("mul"), r_res, t0, t1], __th_2);
    xa_be_a64_emit(vec![sym("cmp-r-asr63"), 16, r_res], __th_3)
};
        let s5 = (if al_truthy(save_t1) { xa_be_a64_emit_load_off(sym("x"), t1, 29, tmp1, 17, s4) } else { s4 });
        let s6 = (if al_truthy(save_t0) { xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, s5) } else { s5 });
        let s7 = (if (dg < 0) { xa_be_a64_store_gpr(d_res, r_res, s6) } else { s6 });
        let s8 = (if (!al_truthy(mat_flag_p)) { s7 } else { {
    let r_flg = (if (fg >= 0) { fg } else { 16 });
    let __th_1 = s7;
    let __th_2 = xa_be_a64_emit(vec![sym("cset"), r_flg, "ne"], __th_1);
    xa_be_a64_store_gpr(d_flag, r_flg, __th_2)
} });
        cons("ne", s8)
    }
}

pub fn xa_be_a64_swap_cc(cc: Val) -> Val {
    if (cc == "eq") {
        "eq"
    } else if (cc == "ne") {
        "ne"
    } else if (cc == "lt") {
        "gt"
    } else if (cc == "gt") {
        "lt"
    } else if (cc == "le") {
        "ge"
    } else if (cc == "ge") {
        "le"
    } else if ((cc == "lo") || (cc == "cc")) {
        "hi"
    } else if (cc == "hi") {
        "lo"
    } else if (cc == "ls") {
        "hs"
    } else if ((cc == "hs") || (cc == "cs")) {
        "ls"
    } else {
        None
    }
}

pub fn xa_be_a64_emit_cmp_flags_cc(cc0: Val, forbid: Val, op_a0: Val, op_b0: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let a_imm0 = (if al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) { xa_air_v_op_arg1(op_a0) } else { None });
    let swap_cc = (if ((!cc0.is_none()) && (!a_imm0.is_none()) && numberp(a_imm0) && (!f64p(a_imm0)) && (a_imm0 >= -4095) && (a_imm0 <= 4095) && al_eq(xa_air_v_op_tag(op_b0), sym("var"))) { xa_be_a64_swap_cc(cc0) } else { None });
    let cc = (if swap_cc.is_none() { cc0 } else { swap_cc });
    let op_a = (if swap_cc.is_none() { op_a0 } else { op_b0 });
    let op_b = (if swap_cc.is_none() { op_b0 } else { op_a0 });
    let st1 = xa_be_a64_emit_cmp_flags(forbid, op_a, op_b, loc_map, vmap, fr, data_map, st);
    cons(cc, st1)
}

/// Emit an integer comparison (`cmp-i`, `cmn-i`, or `cmp-r`) into NZCV flags without clobbering live vregs.
pub fn xa_be_a64_emit_cmp_flags(forbid: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let a_xloc = (if al_truthy(a_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) } else { None });
    let b_xloc = (if al_truthy(b_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) } else { None });
    let ag = (if al_truthy(a_var_p) { xa_be_a64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(b_var_p) { xa_be_a64_op_gpr_id(b_xloc) } else { -1 });
    let b_imm_p = al_eq(xa_air_v_op_tag(op_b), sym("imm-i"));
    let b_imm = (if al_truthy(b_imm_p) { xa_air_v_op_arg1(op_b) } else { 0 });
    if ((ag >= 0) && al_truthy(b_imm_p) && (b_imm >= 0) && (b_imm <= 4095)) {
        xa_be_a64_emit(vec![sym("cmp-i"), ag, b_imm], st)
    } else if ((ag >= 0) && al_truthy(b_imm_p) && (b_imm < 0) && (b_imm >= -4095)) {
        xa_be_a64_emit(vec![sym("cmn-i"), ag, (0 - b_imm)], st)
    } else if ((ag >= 0) && (bg >= 0)) {
        xa_be_a64_emit(vec![sym("cmp-r"), ag, bg], st)
    } else if (ag >= 0) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(op_b, 16, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_a64_emit(vec![sym("cmp-r"), ag, 16], __th_2)
    } else if (al_truthy(b_imm_p) && (b_imm >= 0) && (b_imm <= 4095)) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_a64_emit(vec![sym("cmp-i"), 16, b_imm], __th_2)
    } else if (al_truthy(b_imm_p) && (b_imm < 0) && (b_imm >= -4095)) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_a64_emit(vec![sym("cmn-i"), 16, (0 - b_imm)], __th_2)
    } else if (bg >= 0) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_a64_emit(vec![sym("cmp-r"), 16, bg], __th_2)
    } else {
        let t0 = xa_be_a64_pick_gpr_temp(forbid);
        let tmp0 = xa_be_a64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1);
        let __th_3 = xa_be_a64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_a64_load_op_gpr(op_b, 16, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("cmp-r"), t0, 16], __th_4);
        xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_5)
    }
}

/// Emit an integer comparison and materialize a 0/1 boolean via `cset`.
pub fn xa_be_a64_emit_cmp_b1(cc: Val, d_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_a64_op_gpr_id(d_xloc);
    let cres = xa_be_a64_emit_cmp_flags_cc(cc, (if (dg >= 0) { vec![dg] } else { None }), op_a, op_b, loc_map, vmap, fr, data_map, st);
    let eff_cc = head(cres);
    let st1 = tail(cres);
    let r_d = (if (dg >= 0) { dg } else { 16 });
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit(vec![sym("cset"), r_d, eff_cc], __th_1);
    xa_be_a64_store_gpr(d_xloc, r_d, __th_2)
}

/// Lower shifts with direct GPR sources when no input width normalization is needed.
pub fn xa_be_a64_emit_shift(skind: Val, dty: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_a64_op_gpr_id(dst_xloc);
    let r_d = (if (dg >= 0) { dg } else { 16 });
    let is_shr = (skind == "shr");
    let is_sar = (skind == "sar");
    let sub64_rshift = (if al_truthy((if al_truthy(is_shr) { is_shr } else { is_sar })) { ((dty == "i8") || ((dty == "i16") || (dty == "i32"))) } else { None });
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let ag = (if al_truthy(a_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) } else { -1 });
    let bg = (if al_truthy(b_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) } else { -1 });
    if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) {
        let cnt = al_mod(xa_air_v_op_arg1(op_b), 64);
        let direct = ((ag >= 0) && ((!al_truthy(sub64_rshift)) && (cnt > 0)));
        let ra = (if al_truthy(direct) { ag } else { r_d });
        let s0 = (if al_truthy(direct) { st } else { xa_be_a64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) });
        let s1 = (if al_truthy(sub64_rshift) { xa_be_a64_wrap_reg_width(r_d, dty, is_sar, s0) } else { s0 });
        let s2 = (if (cnt == 0) { s1 } else { (if (skind == "shl") { xa_be_a64_emit(vec![sym("ubfm"), r_d, ra, al_wrap((64 - cnt)), al_wrap((63 - cnt))], s1) } else { (if al_truthy(is_shr) { xa_be_a64_emit(vec![sym("ubfm"), r_d, ra, cnt, 63], s1) } else { xa_be_a64_emit(vec![sym("sbfm"), r_d, ra, cnt, 63], s1) }) }) });
        let __th_1 = s2;
        let __th_2 = xa_be_a64_wrap_reg_width(r_d, dty, true, __th_1);
        xa_be_a64_store_gpr(dst_xloc, r_d, __th_2)
    } else {
        let vop = (if (skind == "shl") { sym("lslv") } else { (if al_truthy(is_shr) { sym("lsrv") } else { sym("asrv") }) });
        let rb = (if (bg >= 0) { bg } else { 17 });
        let s0 = (if (bg < 0) { xa_be_a64_load_op_gpr(op_b, 17, loc_map, vmap, fr, None, data_map, st) } else { st });
        let ra = (if al_truthy(sub64_rshift) { 16 } else { (if (ag >= 0) { ag } else { 16 }) });
        let s1 = (if al_truthy(sub64_rshift) { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_wrap_reg_width(16, dty, is_sar, __th_2)
} } else { (if (ag < 0) { xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, s0) } else { s0 }) });
        let s2 = {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![vop, r_d, ra, rb], __th_1);
    xa_be_a64_wrap_reg_width(r_d, dty, true, __th_2)
};
        xa_be_a64_store_gpr(dst_xloc, r_d, s2)
    }
}

/// Signed/unsigned div/rem (AArch64 sdiv handles INT64_MIN/-1 -> INT64_MIN directly; must guard div0!)
pub fn xa_be_a64_emit_divrem(opstr: Val, d0_ty: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let signed_p = ((opstr == "l.sdiv") || (opstr == "l.srem"));
    let rem_p = ((opstr == "l.srem") || (opstr == "l.urem"));
    let wty = d0_ty.to_string();
    let dg = xa_be_a64_op_gpr_id(dst_xloc);
    let ag = (if al_eq(xa_air_v_op_tag(op_a), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) } else { -1 });
    let bg = (if al_eq(xa_air_v_op_tag(op_b), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) } else { -1 });
    let need_t0 = (if al_truthy(rem_p) { rem_p } else { ((ag < 0) || (bg < 0)) });
    let forb = {
    let f0 = (if (dg >= 0) { vec![dg] } else { None });
    let f1 = (if (ag >= 0) { cons(ag, f0) } else { f0 });
    if (bg >= 0) {
        cons(bg, f1)
    } else {
        f1
    }
};
    let t0 = xa_be_a64_pick_gpr_temp(forb);
    let t1 = xa_be_a64_pick_gpr_temp(cons(t0, forb));
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let tmp1 = xa_be_a64_fr_tmp1(fr);
    let ra = (if ((ag >= 0) && (!((wty == "i8") || (wty == "i16") || (wty == "i32")))) { ag } else { t0 });
    let rb = (if ((bg >= 0) && (!((wty == "i8") || (wty == "i16") || (wty == "i32")))) { bg } else { t1 });
    let save_t0 = (!(ra == ag));
    let save_t1 = (!(rb == bg));
    let r_d = (if (dg >= 0) { dg } else { 16 });
    let s0 = (if al_truthy(save_t0) { xa_be_a64_emit_store_off(sym("x"), ra, 29, tmp0, 17, st) } else { st });
    let s1 = (if al_truthy(save_t1) { xa_be_a64_emit_store_off(sym("x"), rb, 29, tmp1, 17, s0) } else { s0 });
    let s2 = (if al_truthy(save_t0) { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_load_op_gpr(op_a, ra, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_wrap_reg_width(ra, wty, signed_p, __th_2)
} } else { s1 });
    let s3 = (if al_truthy(save_t1) { {
    let __th_1 = s2;
    let __th_2 = xa_be_a64_load_op_gpr(op_b, rb, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_wrap_reg_width(rb, wty, signed_p, __th_2)
} } else { s2 });
    let div_op = (if al_truthy(signed_p) { sym("sdiv") } else { sym("udiv") });
    let lz_r = xa_be_a64_new_lbl(".La_divz_", s3);
    let ldivz = head(lz_r);
    let s4 = {
    let __th_1 = tail(lz_r);
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-i"), rb, 0], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("bcond"), "eq", ldivz], __th_2);
    let __th_4 = xa_be_a64_emit_cold(vec![sym("lbl"), ldivz], __th_3);
    xa_be_a64_emit_trap_call_cold("rt_div_zero", fr, __th_4)
};
    let s5 = (if al_truthy(rem_p) { {
    let __th_1 = s4;
    let __th_2 = xa_be_a64_emit(vec![div_op, 16, ra, rb], __th_1);
    xa_be_a64_emit(vec![sym("msub"), r_d, 16, rb, ra], __th_2)
} } else { xa_be_a64_emit(vec![div_op, r_d, ra, rb], s4) });
    let s6 = xa_be_a64_wrap_reg_width(r_d, wty, true, s5);
    let s7 = (if (al_truthy(save_t1) && (!(rb == r_d))) { xa_be_a64_emit_load_off(sym("x"), rb, 29, tmp1, 17, s6) } else { s6 });
    let s8 = (if (al_truthy(save_t0) && (!(ra == r_d))) { xa_be_a64_emit_load_off(sym("x"), ra, 29, tmp0, 17, s7) } else { s7 });
    xa_be_a64_store_gpr(dst_xloc, r_d, s8)
}

/// Compute effective address (base + off) into `addr-reg` (never clobbers addr-reg before reading base/off)
pub fn xa_be_a64_emit_addr_add(addr_reg: Val, op_base: Val, op_off: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = (if al_truthy(b_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) } else { None });
    let bg = (if al_truthy(b_var_p) { xa_be_a64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = al_eq(xa_air_v_op_tag(op_off), sym("imm-i"));
    let imm_off = (if al_truthy(off_imm_p) { xa_air_v_op_arg1(op_off) } else { 0 });
    if ((bg >= 0) && al_truthy(off_imm_p)) {
        xa_be_a64_emit_add_off(addr_reg, bg, imm_off, (if (addr_reg == 17) { 16 } else { 17 }), st)
    } else if al_truthy(off_imm_p) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_a64_emit_add_off(addr_reg, addr_reg, imm_off, (if (addr_reg == 17) { 16 } else { 17 }), __th_2)
    } else {
        let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
        let og = (if al_truthy(o_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) } else { -1 });
        if (al_truthy(o_var_p) && (og >= 0) && (!(og == addr_reg))) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_a64_emit(vec![sym("add-r"), addr_reg, addr_reg, og], __th_2)
        } else {
            let t0 = xa_be_a64_pick_gpr_temp((if (bg >= 0) { vec![addr_reg, bg] } else { vec![addr_reg] }));
            let tmp2 = xa_be_a64_fr_tmp2(fr);
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp2, 17, __th_1);
            let __th_3 = xa_be_a64_load_op_gpr(op_off, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_a64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_3);
            let __th_5 = xa_be_a64_emit(vec![sym("add-r"), addr_reg, addr_reg, t0], __th_4);
            xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp2, 17, __th_5)
        }
    }
}

/// Load a typed value (f64/f32/b1/i8/i16/i32/i64/val) from `[base + disp]` with sign extension or b1 normalization.
pub fn xa_be_a64_load_from_mem(dst_xloc: Val, ty: Val, base_reg: Val, disp: Val, fr: Val, st: Val) -> Val {
    if (ty == "f64") {
        let dx = xa_be_a64_op_fpr_id(dst_xloc);
        if (dx >= 0) {
            xa_be_a64_emit_load_off(sym("d"), dx, base_reg, disp, 17, st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, base_reg, disp, 17, __th_1);
            xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
        }
    } else if (ty == "f32") {
        let dx = xa_be_a64_op_fpr_id(dst_xloc);
        if (dx >= 0) {
            xa_be_a64_emit_load_off(sym("s"), dx, base_reg, disp, 17, st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit_load_off(sym("w"), 16, base_reg, disp, 17, __th_1);
            xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
        }
    } else if (ty == "b1") {
        let dg = xa_be_a64_op_gpr_id(dst_xloc);
        let rd = (if (dg >= 0) { dg } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_load_off(sym("b"), rd, base_reg, disp, 17, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), rd, 0], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("cset"), rd, "ne"], __th_3);
        xa_be_a64_store_gpr(dst_xloc, rd, __th_4)
    } else if ((ty == "i8") || (ty == "i16") || (ty == "i32")) {
        let dg = xa_be_a64_op_gpr_id(dst_xloc);
        let rd = (if (dg >= 0) { dg } else { 16 });
        let wk = (if (ty == "i8") { sym("sb") } else { (if (ty == "i16") { sym("sh") } else { sym("sw") }) });
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_load_off(wk, rd, base_reg, disp, 17, __th_1);
        xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
    } else {
        let dg = xa_be_a64_op_gpr_id(dst_xloc);
        let rd = (if (dg >= 0) { dg } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_load_off(sym("x"), rd, base_reg, disp, 17, __th_1);
        xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
    }
}

/// Lower `l.load*`: emits zero-offset `ldar-*` for acquire/SC atomics, direct `[base + disp]`, or computed address.
pub fn xa_be_a64_emit_load_ex(dst_xloc: Val, args: Val, dty: Val, atom_p: Val, zext_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { dty }).to_string();
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = (if al_truthy(b_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) } else { None });
    let bg = (if al_truthy(b_var_p) { xa_be_a64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = al_eq(xa_air_v_op_tag(op_off), sym("imm-i"));
    let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
    let og = (if al_truthy(o_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) } else { -1 });
    if al_truthy(atom_p) {
        let dg = xa_be_a64_op_gpr_id(dst_xloc);
        let rd = (if (dg >= 0) { dg } else { 16 });
        let ldar_op = (if ((mty == "b1") || (mty == "i8")) { sym("ldar-b") } else { (if (mty == "i16") { sym("ldar-h") } else { (if ((mty == "i32") || (mty == "f32")) { sym("ldar-w") } else { sym("ldar-x") }) }) });
        let s1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![ldar_op, rd, 16], __th_2)
};
        let s2 = (if (mty == "b1") { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-i"), rd, 0], __th_1);
    xa_be_a64_emit(vec![sym("cset"), rd, "ne"], __th_2)
} } else { (if ((!al_truthy(zext_p)) && ((mty == "i8") || (mty == "i16") || (mty == "i32"))) { xa_be_a64_wrap_reg_width(rd, mty, true, s1) } else { s1 }) });
        xa_be_a64_store_gpr(dst_xloc, rd, s2)
    } else if ((bg >= 0) && al_truthy(off_imm_p)) {
        let disp = xa_air_v_op_arg1(op_off);
        if (al_truthy(zext_p) && ((mty == "i8") || (mty == "i16") || (mty == "i32"))) {
            let dg = xa_be_a64_op_gpr_id(dst_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let wk = (if (mty == "i8") { sym("b") } else { (if (mty == "i16") { sym("h") } else { sym("w") }) });
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit_load_off(wk, rd, bg, disp, 17, __th_1);
            xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        } else {
            xa_be_a64_load_from_mem(dst_xloc, mty, bg, disp, fr, st)
        }
    } else if al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, og)) {
        if ((mty == "f64") || (mty == "f32")) {
            let dx = xa_be_a64_op_fpr_id(dst_xloc);
            let fop = (if (mty == "f64") { sym("ldr-rd") } else { sym("ldr-rs") });
            let gop = (if (mty == "f64") { sym("ldr-rx") } else { sym("ldr-rw") });
            if (dx >= 0) {
                xa_be_a64_emit(vec![fop, dx, bg, og, 0], st)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_a64_emit(vec![gop, 16, bg, og, 0], __th_1);
                xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
            }
        } else if (mty == "b1") {
            let dg = xa_be_a64_op_gpr_id(dst_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("ldr-rb"), rd, bg, og, 0], __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), rd, 0], __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("cset"), rd, "ne"], __th_3);
            xa_be_a64_store_gpr(dst_xloc, rd, __th_4)
        } else {
            let dg = xa_be_a64_op_gpr_id(dst_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let lop = (if (mty == "i8") { (if al_truthy(zext_p) { sym("ldr-rb") } else { sym("ldrsb-rx") }) } else { (if (mty == "i16") { (if al_truthy(zext_p) { sym("ldr-rh") } else { sym("ldrsh-rx") }) } else { (if (mty == "i32") { (if al_truthy(zext_p) { sym("ldr-rw") } else { sym("ldrsw-rx") }) } else { sym("ldr-rx") }) }) });
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![lop, rd, bg, og, 0], __th_1);
            xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        }
    } else {
        let s1 = xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, st);
        if (al_truthy(zext_p) && ((mty == "i8") || (mty == "i16") || (mty == "i32"))) {
            let dg = xa_be_a64_op_gpr_id(dst_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let wk = (if (mty == "i8") { sym("b") } else { (if (mty == "i16") { sym("h") } else { sym("w") }) });
            let __th_1 = s1;
            let __th_2 = xa_be_a64_emit_load_off(wk, rd, 16, 0, 17, __th_1);
            xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        } else {
            xa_be_a64_load_from_mem(dst_xloc, mty, 16, 0, fr, s1)
        }
    }
}

pub fn xa_be_a64_emit_load(dst_xloc: Val, args: Val, dty: Val, atom_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_a64_emit_load_ex(dst_xloc, args, dty, atom_p, None, loc_map, vmap, fr, data_map, st)
}

/// Load an operand into an FPR using `tmp-gpr` for constants, narrowing f64 immediates via `fcvt-sd` for f32.
pub fn xa_be_a64_load_op_fpr_typed_with_tmp(op: Val, ety: Val, freg: Val, tmp_gpr: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let st1 = xa_be_a64_load_op_fpr_with_tmp(op, freg, tmp_gpr, loc_map, vmap, fr, data_map, st);
    if ((ety == "f32") && (!(al_eq(xa_air_v_op_tag(op), sym("var"))))) {
        xa_be_a64_emit(vec![sym("fcvt-sd"), freg, freg], st1)
    } else {
        st1
    }
}

/// Load an operand into an FPR with f32 immediate narrowing, using default scratch `x16`.
pub fn xa_be_a64_load_op_fpr_typed(op: Val, ety: Val, freg: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_a64_load_op_fpr_typed_with_tmp(op, ety, freg, 16, loc_map, vmap, fr, data_map, st)
}

/// Store a typed value to `[base + disp]`, emitting `stlr-*` for release/SC atomics without clobbering `base`.
pub fn xa_be_a64_store_to_mem(ty: Val, base_reg: Val, disp: Val, op_val: Val, atom_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let v_xloc = (if al_truthy(v_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr) } else { None });
    let vg = (if al_truthy(v_var_p) { xa_be_a64_op_gpr_id(v_xloc) } else { -1 });
    let vx = (if al_truthy(v_var_p) { xa_be_a64_op_fpr_id(v_xloc) } else { -1 });
    let ctmp = (if (base_reg == 16) { 17 } else { 16 });
    if al_truthy(atom_p) {
        let areg = (if (base_reg == 17) { 16 } else { 17 });
        let stlr_op = (if ((ty == "b1") || (ty == "i8")) { sym("stlr-b") } else { (if (ty == "i16") { sym("stlr-h") } else { (if ((ty == "i32") || (ty == "f32")) { sym("stlr-w") } else { sym("stlr-x") }) }) });
        let t0 = xa_be_a64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_a64_fr_tmp1(fr);
        let s0 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, st);
        let s1 = (if (ty == "f32") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_load_op_fpr_typed_with_tmp(op_val, "f32", 30, ctmp, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("fmov-xs"), t0, 30], __th_2)
} } else { (if (ty == "f64") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_load_op_fpr_with_tmp(op_val, 30, ctmp, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("fmov-xd"), t0, 30], __th_2)
} } else { xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, s0) }) });
        let s2 = (if (ty == "b1") { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-i"), t0, 0], __th_1);
    xa_be_a64_emit(vec![sym("cset"), t0, "ne"], __th_2)
} } else { s1 });
        let __th_1 = s2;
        let __th_2 = xa_be_a64_emit_add_off(areg, base_reg, disp, (if (areg == 17) { 16 } else { 17 }), __th_1);
        let __th_3 = xa_be_a64_emit(vec![stlr_op, t0, areg], __th_2);
        xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, __th_3)
    } else if (ty == "f64") {
        if (vx >= 0) {
            xa_be_a64_emit_store_off(sym("d"), vx, base_reg, disp, (if (base_reg == 17) { 16 } else { 17 }), st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_fpr_with_tmp(op_val, 30, ctmp, loc_map, vmap, fr, data_map, __th_1);
            xa_be_a64_emit_store_off(sym("d"), 30, base_reg, disp, (if (base_reg == 17) { 16 } else { 17 }), __th_2)
        }
    } else if (ty == "f32") {
        if (vx >= 0) {
            xa_be_a64_emit_store_off(sym("s"), vx, base_reg, disp, (if (base_reg == 17) { 16 } else { 17 }), st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_fpr_typed_with_tmp(op_val, "f32", 30, ctmp, loc_map, vmap, fr, data_map, __th_1);
            xa_be_a64_emit_store_off(sym("s"), 30, base_reg, disp, (if (base_reg == 17) { 16 } else { 17 }), __th_2)
        }
    } else if (ty == "b1") {
        let th = (if (base_reg == 17) { 16 } else { 17 });
        if (!(base_reg == 16)) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(op_val, 16, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("cset"), 16, "ne"], __th_3);
            xa_be_a64_emit_store_off(sym("b"), 16, base_reg, disp, 17, __th_4)
        } else {
            let t0 = xa_be_a64_pick_gpr_temp(vec![base_reg]);
            let tmp1 = xa_be_a64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, __th_1);
            let __th_3 = xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("cmp-i"), t0, 0], __th_3);
            let __th_5 = xa_be_a64_emit(vec![sym("cset"), t0, "ne"], __th_4);
            let __th_6 = xa_be_a64_emit_store_off(sym("b"), t0, base_reg, disp, th, __th_5);
            xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, __th_6)
        }
    } else {
        let wk = (if (ty == "i8") { sym("b") } else { (if (ty == "i16") { sym("h") } else { (if (ty == "i32") { sym("w") } else { sym("x") }) }) });
        let th = (if (base_reg == 17) { 16 } else { 17 });
        if (vg >= 0) {
            xa_be_a64_emit_store_off(wk, vg, base_reg, disp, th, st)
        } else if (al_eq(xa_air_v_op_tag(op_val), sym("imm-i")) && (xa_air_v_op_arg1(op_val) == 0)) {
            xa_be_a64_emit_store_off(wk, 31, base_reg, disp, th, st)
        } else if (!(base_reg == 16)) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(op_val, 16, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_a64_emit_store_off(wk, 16, base_reg, disp, 17, __th_2)
        } else if (al_truthy(xa_be_a64_off_direct_p(disp, xa_be_a64_wk_scale(wk))) && (al_eq(xa_air_v_op_tag(op_val), sym("imm-i")) || al_eq(xa_air_v_op_tag(op_val), sym("imm-nil")))) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(op_val, 17, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_a64_emit_store_off(wk, 17, base_reg, disp, 17, __th_2)
        } else {
            let t0 = xa_be_a64_pick_gpr_temp(vec![base_reg]);
            let tmp1 = xa_be_a64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, __th_1);
            let __th_3 = xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_a64_emit_store_off(wk, t0, base_reg, disp, th, __th_3);
            xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, __th_4)
        }
    }
}

/// Lower `l.store` / `l.store.rel` / `l.store.sc` via direct `[base + disp]` or computed address in `x16`.
pub fn xa_be_a64_emit_store(args: Val, atom_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let op_val = nth(2, rem);
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { (if al_eq(xa_air_v_op_tag(op_val), sym("var")) { (if vmap.contains_key(xa_air_v_op_arg1(op_val)) { "val" } else { "i64" }) } else { "i64" }) }).to_string();
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = (if al_truthy(b_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) } else { None });
    let bg = (if al_truthy(b_var_p) { xa_be_a64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = al_eq(xa_air_v_op_tag(op_off), sym("imm-i"));
    let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
    let og = (if al_truthy(o_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) } else { -1 });
    if ((bg >= 0) && al_truthy(off_imm_p) && (!al_truthy(atom_p))) {
        xa_be_a64_store_to_mem(mty, bg, xa_air_v_op_arg1(op_off), op_val, None, loc_map, vmap, fr, data_map, st)
    } else if ((!al_truthy(atom_p)) && al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, og)) && (!(mty == "b1")) && (!(mty == "f64")) && (!(mty == "f32"))) {
        let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
        let vg = (if al_truthy(v_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)) } else { -1 });
        let sop = (if (mty == "i8") { sym("str-rb") } else { (if (mty == "i16") { sym("str-rh") } else { (if (mty == "i32") { sym("str-rw") } else { sym("str-rx") }) }) });
        if (vg >= 0) {
            xa_be_a64_emit(vec![sop, vg, bg, og, 0], st)
        } else if (al_eq(xa_air_v_op_tag(op_val), sym("imm-i")) && (xa_air_v_op_arg1(op_val) == 0)) {
            xa_be_a64_emit(vec![sop, 31, bg, og, 0], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(op_val, 16, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_a64_emit(vec![sop, 16, bg, og, 0], __th_2)
        }
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        xa_be_a64_store_to_mem(mty, 16, 0, op_val, atom_p, loc_map, vmap, fr, data_map, __th_2)
    }
}

/// Compute indexed byte address `base + idx * scale + disp` into `areg` without clobbering live vregs.
pub fn xa_be_a64_emit_idx_addr(areg: Val, op_base: Val, op_idx: Val, op_sc: Val, op_disp: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let bg = (if al_truthy(b_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) } else { -1 });
    let sc_var_p = ((!op_sc.is_none()) && al_eq(xa_air_v_op_tag(op_sc), sym("var")));
    let sg = (if al_truthy(sc_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr)) } else { -1 });
    let disp_var_p = ((!op_disp.is_none()) && al_eq(xa_air_v_op_tag(op_disp), sym("var")));
    let dg = (if al_truthy(disp_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr)) } else { -1 });
    let sc_imm_p = ((!op_sc.is_none()) && al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")));
    let sc_val = (if op_sc.is_none() { 8 } else { (if al_truthy(sc_imm_p) { xa_air_v_op_arg1(op_sc) } else { -1 }) });
    let disp_imm_p = (op_disp.is_none() || al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")));
    let disp_val = (if ((!op_disp.is_none()) && al_truthy(disp_imm_p)) { xa_air_v_op_arg1(op_disp) } else { 0 });
    let forb0 = (if (bg >= 0) { vec![areg, bg] } else { vec![areg] });
    let forb1 = (if (sg >= 0) { cons(sg, forb0) } else { forb0 });
    let forb = (if (dg >= 0) { cons(dg, forb1) } else { forb1 });
    let t0 = xa_be_a64_pick_gpr_temp(forb);
    let tmp1 = xa_be_a64_fr_tmp1(fr);
    let s0 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, st);
    let s1 = xa_be_a64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, None, data_map, s0);
    let s2 = (if (sc_val == 1) { s1 } else { (if (sc_val == 2) { xa_be_a64_emit(vec![sym("ubfm"), t0, t0, 63, 62], s1) } else { (if (sc_val == 4) { xa_be_a64_emit(vec![sym("ubfm"), t0, t0, 62, 61], s1) } else { (if (sc_val == 8) { xa_be_a64_emit(vec![sym("ubfm"), t0, t0, 61, 60], s1) } else { (if (sc_val >= 0) { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit_imm64(17, sc_val, __th_1);
    xa_be_a64_emit(vec![sym("mul"), t0, t0, 17], __th_2)
} } else { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_load_op_gpr(op_sc, 17, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_emit(vec![sym("mul"), t0, t0, 17], __th_2)
} }) }) }) }) });
    let s3 = (if ((!op_disp.is_none()) && (!al_truthy(disp_imm_p))) { {
    let __th_1 = s2;
    let __th_2 = xa_be_a64_load_op_gpr(op_disp, 17, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_emit(vec![sym("add-r"), t0, t0, 17], __th_2)
} } else { s2 });
    let s4 = {
    let __th_1 = s3;
    let __th_2 = xa_be_a64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_emit(vec![sym("add-r"), areg, areg, t0], __th_2)
};
    let s5 = (if (al_truthy(disp_imm_p) && (!(disp_val == 0))) { xa_be_a64_emit_add_off(areg, areg, disp_val, 17, s4) } else { s4 });
    xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, s5)
}

/// Test whether an optional indexed-memory displacement operand is absent or immediate zero.
pub fn xa_be_a64_zero_disp_p(op_disp: Val) -> Val {
    (op_disp.is_none() || (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) && (xa_air_v_op_arg1(op_disp) == 0)))
}

/// Extract an i32-bounded immediate displacement for indexed addressing, or nil if dynamic.
pub fn xa_be_a64_disp_imm(op_disp: Val) -> Val {
    if op_disp.is_none() {
        0
    } else if (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) && al_truthy(xa_be_a64_i32_fits(xa_air_v_op_arg1(op_disp)))) {
        xa_air_v_op_arg1(op_disp)
    } else {
        None
    }
}

/// Extract an immediate index scale factor (defaulting to 8 when omitted), or -1 if dynamic.
pub fn xa_be_a64_imm_scale(op_sc: Val) -> Val {
    if op_sc.is_none() {
        8
    } else if al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")) {
        xa_air_v_op_arg1(op_sc)
    } else {
        -1
    }
}

/// Verify base and index GPRs are valid non-scratch registers (0..30 excluding x16/x17) for register-offset loads/stores.
pub fn xa_be_a64_reg_off_regs_ok_p(bg: Val, ig: Val) -> Val {
    ((bg >= 0) && ((bg <= 30) && ((!(bg == 16)) && ((!(bg == 17)) && ((ig >= 0) && ((ig <= 30) && ((!(ig == 16)) && (!(ig == 17)))))))))
}

/// Return the natural byte width (1, 2, 4, or 8) of an AIR scalar memory type.
pub fn xa_be_a64_mty_access_size(mty: Val) -> Val {
    if ((mty == "f64") || (mty == "i64") || (mty == "val") || (mty == "ptr")) {
        8
    } else if ((mty == "f32") || (mty == "i32")) {
        4
    } else if (mty == "i16") {
        2
    } else if ((mty == "i8") || (mty == "b1")) {
        1
    } else {
        8
    }
}

/// Lower `l.loadx` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset loads when scale is 1 or access-size.
pub fn xa_be_a64_emit_loadx_ex(dst_xloc: Val, args: Val, dty: Val, zext_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { dty }).to_string();
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_idx = nth(1, rem);
    let nrem = xa_list_len(rem);
    let op_sc = (if (nrem >= 3) { nth(2, rem) } else { None });
    let op_disp = (if (nrem >= 4) { nth(3, rem) } else { None });
    let bg = (if al_eq(xa_air_v_op_tag(op_base), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) } else { -1 });
    let ig = (if al_eq(xa_air_v_op_tag(op_idx), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr)) } else { -1 });
    let sc_val = xa_be_a64_imm_scale(op_sc);
    let asz = xa_be_a64_mty_access_size(mty);
    let disp_val = xa_be_a64_disp_imm(op_disp);
    let regoff_ok = (if al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, ig)) { ((!disp_val.is_none()) && ((sc_val == 1) || (sc_val == asz))) } else { None });
    let sbit = (if (sc_val == 1) { 0 } else { 1 });
    if al_truthy(regoff_ok) {
        let has_disp = (!(disp_val == 0));
        let base = (if al_truthy(has_disp) { 16 } else { bg });
        let st0 = (if al_truthy(has_disp) { xa_be_a64_emit_add_off(16, bg, disp_val, 17, st) } else { st });
        if ((mty == "f64") || (mty == "f32")) {
            let dx = xa_be_a64_op_fpr_id(dst_xloc);
            let fop = (if (mty == "f64") { sym("ldr-rd") } else { sym("ldr-rs") });
            let gop = (if (mty == "f64") { sym("ldr-rx") } else { sym("ldr-rw") });
            if (dx >= 0) {
                xa_be_a64_emit(vec![fop, dx, base, ig, sbit], st0)
            } else {
                let __th_1 = st0;
                let __th_2 = xa_be_a64_emit(vec![gop, 16, base, ig, sbit], __th_1);
                xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
            }
        } else if (mty == "b1") {
            let dg = xa_be_a64_op_gpr_id(dst_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let __th_1 = st0;
            let __th_2 = xa_be_a64_emit(vec![sym("ldr-rb"), rd, base, ig, 0], __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), rd, 0], __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("cset"), rd, "ne"], __th_3);
            xa_be_a64_store_gpr(dst_xloc, rd, __th_4)
        } else {
            let dg = xa_be_a64_op_gpr_id(dst_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let lop = (if (mty == "i8") { (if al_truthy(zext_p) { sym("ldr-rb") } else { sym("ldrsb-rx") }) } else { (if (mty == "i16") { (if al_truthy(zext_p) { sym("ldr-rh") } else { sym("ldrsh-rx") }) } else { (if (mty == "i32") { (if al_truthy(zext_p) { sym("ldr-rw") } else { sym("ldrsw-rx") }) } else { sym("ldr-rx") }) }) });
            let __th_1 = st0;
            let __th_2 = xa_be_a64_emit(vec![lop, rd, base, ig, sbit], __th_1);
            xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        }
    } else {
        let s1 = xa_be_a64_emit_idx_addr(16, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st);
        if (al_truthy(zext_p) && ((mty == "i8") || (mty == "i16") || (mty == "i32"))) {
            let dg = xa_be_a64_op_gpr_id(dst_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let wk = (if (mty == "i8") { sym("b") } else { (if (mty == "i16") { sym("h") } else { sym("w") }) });
            let __th_1 = s1;
            let __th_2 = xa_be_a64_emit_load_off(wk, rd, 16, 0, 17, __th_1);
            xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        } else {
            xa_be_a64_load_from_mem(dst_xloc, mty, 16, 0, fr, s1)
        }
    }
}

pub fn xa_be_a64_emit_loadx(dst_xloc: Val, args: Val, dty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_a64_emit_loadx_ex(dst_xloc, args, dty, None, loc_map, vmap, fr, data_map, st)
}

/// Lower `l.storex` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset stores when scale is 1 or access-size.
pub fn xa_be_a64_emit_storex(args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_idx = nth(1, rem);
    let nrem = xa_list_len(rem);
    let op_val = head(reverse(rem));
    let vty = xa_air_v_op_type(op_val, valtbl);
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { (if (!vty.is_none()) { vty } else { "i64" }) }).to_string();
    let op_sc = (if (nrem >= 4) { nth(2, rem) } else { None });
    let op_disp = (if (nrem >= 5) { nth(3, rem) } else { None });
    let bg = (if al_eq(xa_air_v_op_tag(op_base), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) } else { -1 });
    let ig = (if al_eq(xa_air_v_op_tag(op_idx), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr)) } else { -1 });
    let sc_val = xa_be_a64_imm_scale(op_sc);
    let asz = xa_be_a64_mty_access_size(mty);
    let disp_val = xa_be_a64_disp_imm(op_disp);
    let regoff_ok = (if al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, ig)) { ((!disp_val.is_none()) && ((sc_val == 1) || (sc_val == asz))) } else { None });
    let sbit = (if (sc_val == 1) { 0 } else { 1 });
    if al_truthy(regoff_ok) {
        let has_disp = (!(disp_val == 0));
        let base = (if al_truthy(has_disp) { 16 } else { bg });
        let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
        let v_xloc = (if al_truthy(v_var_p) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr) } else { None });
        let vg = (if al_truthy(v_var_p) { xa_be_a64_op_gpr_id(v_xloc) } else { -1 });
        let vx = (if al_truthy(v_var_p) { xa_be_a64_op_fpr_id(v_xloc) } else { -1 });
        let vtmp = (if al_truthy(has_disp) { 17 } else { 16 });
        if ((mty == "f64") || (mty == "f32")) {
            let fop = (if (mty == "f64") { sym("str-rd") } else { sym("str-rs") });
            if (vx >= 0) {
                let st0 = (if al_truthy(has_disp) { xa_be_a64_emit_add_off(16, bg, disp_val, 17, st) } else { st });
                xa_be_a64_emit(vec![fop, vx, base, ig, sbit], st0)
            } else {
                let st0 = xa_be_a64_load_op_fpr_typed_with_tmp(op_val, mty, 30, 16, loc_map, vmap, fr, data_map, st);
                let __th_1 = (if al_truthy(has_disp) { xa_be_a64_emit_add_off(16, bg, disp_val, 17, st0) } else { st0 });
                xa_be_a64_emit(vec![fop, 30, base, ig, sbit], __th_1)
            }
        } else if (mty == "b1") {
            let st0 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_gpr(op_val, vtmp, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), vtmp, 0], __th_2);
    xa_be_a64_emit(vec![sym("cset"), vtmp, "ne"], __th_3)
};
            let __th_1 = (if al_truthy(has_disp) { xa_be_a64_emit_add_off(16, bg, disp_val, 17, st0) } else { st0 });
            xa_be_a64_emit(vec![sym("str-rb"), vtmp, base, ig, 0], __th_1)
        } else {
            let sop = (if (mty == "i8") { sym("str-rb") } else { (if (mty == "i16") { sym("str-rh") } else { (if (mty == "i32") { sym("str-rw") } else { sym("str-rx") }) }) });
            if (vg >= 0) {
                let st0 = (if al_truthy(has_disp) { xa_be_a64_emit_add_off(16, bg, disp_val, 17, st) } else { st });
                xa_be_a64_emit(vec![sop, vg, base, ig, sbit], st0)
            } else {
                let st0 = xa_be_a64_load_op_gpr(op_val, vtmp, loc_map, vmap, fr, None, data_map, st);
                let __th_1 = (if al_truthy(has_disp) { xa_be_a64_emit_add_off(16, bg, disp_val, 17, st0) } else { st0 });
                xa_be_a64_emit(vec![sop, vtmp, base, ig, sbit], __th_1)
            }
        }
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_idx_addr(16, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_1);
        xa_be_a64_store_to_mem(mty, 16, 0, op_val, None, loc_map, vmap, fr, data_map, __th_2)
    }
}

/// Lower `l.store.wb`: write slot, fast-skip fixnums/nil and nursery-only writes when no arena is active,
/// and call `rt_rem_slot` only for old-gen or arena-active pointer writes.
pub fn xa_be_a64_emit_store_wb(args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let op_val = nth(2, rem);
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let vg = (if al_truthy(v_var_p) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)) } else { -1 });
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let lskip_r = xa_be_a64_new_lbl(".Lwbs_", st);
    let lskip = head(lskip_r);
    let lcall_r = xa_be_a64_new_lbl(".Lwbc_", tail(lskip_r));
    let lcall = head(lcall_r);
    let st1 = (if (vg == 0) { {
    let __th_1 = tail(lcall_r);
    let __th_2 = xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp0, 17, __th_1);
    let __th_3 = xa_be_a64_emit_addr_add(0, op_base, op_off, loc_map, vmap, fr, data_map, __th_2);
    xa_be_a64_emit_load_off(sym("x"), 1, 29, tmp0, 17, __th_3)
} } else { {
    let __th_1 = tail(lcall_r);
    let __th_2 = xa_be_a64_emit_addr_add(0, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_load_op_gpr(op_val, 1, loc_map, vmap, fr, None, data_map, __th_2)
} });
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit(vec![sym("str-x"), 1, 0, 0], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("tst-bm"), 1, 0, 2], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "eq", lskip], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("cmp-i"), 1, 7], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("bcond"), "eq", lskip], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 28, 16], __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("sub-r"), 16, 0, 16], __th_7);
    let __th_9 = xa_be_a64_emit(vec![sym("ldr-x"), 17, 28, 32], __th_8);
    let __th_10 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 17], __th_9);
    let __th_11 = xa_be_a64_emit(vec![sym("bcond"), "cs", lcall], __th_10);
    let __th_12 = xa_be_a64_emit_load_off(sym("x"), 16, 28, 65496, 17, __th_11);
    let __th_13 = xa_be_a64_emit(vec![sym("cbnz"), 16, lcall], __th_12);
    let __th_14 = xa_be_a64_emit(vec![sym("lbl"), lskip], __th_13);
    let __th_15 = xa_be_a64_emit_cold(vec![sym("lbl"), lcall], __th_14);
    let __th_16 = xa_be_a64_emit_cold(vec![sym("bl"), "rt_rem_slot"], __th_15);
    xa_be_a64_emit_cold(vec![sym("b"), lskip], __th_16)
}

/// Emit fast bump-pointer allocation (`x27`/`x26`) for constant 8B-aligned sizes, supporting batched
/// nursery checks (`alloc-batch-total` / `alloc-batch-member`) and cold `rt_alloc` fallback.
pub fn xa_be_a64_emit_alloc_const_fast(dst_xloc: Val, n: Val, ntot: Val, hdr: Val, batch_member_p: Val, st: Val) -> Val {
    let dg = xa_be_a64_op_gpr_id(dst_xloc);
    let r_dst = (if (dg >= 0) { dg } else { 0 });
    if al_truthy(batch_member_p) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("mov-rr"), r_dst, 27], __th_1);
        let __th_3 = xa_be_a64_emit_add_off(27, 27, n, 16, __th_2);
        let __th_4 = xa_be_a64_emit_imm64(16, hdr, __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("str-x"), 16, r_dst, 0], __th_4);
        xa_be_a64_store_gpr(dst_xloc, r_dst, __th_5)
    } else {
        let lslow_r = xa_be_a64_new_lbl(".Lalslow_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_a64_new_lbl(".Laldon_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st1a = {
    let __th_1 = tail(ldone_r);
    let __th_2 = xa_be_a64_emit_add_off(16, 27, ntot, 17, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 26], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "hi", lslow], __th_3);
    xa_be_a64_emit(vec![sym("mov-rr"), r_dst, 27], __th_4)
};
        let st1 = (if (ntot == n) { xa_be_a64_emit(vec![sym("mov-rr"), 27, 16], st1a) } else { xa_be_a64_emit_add_off(27, 27, n, 17, st1a) });
        let st2 = {
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit_cold(vec![sym("lbl"), lslow], __th_1);
    xa_be_a64_emit_cold(vec![sym("mov-rr"), 0, 27], __th_2)
};
        let st2b = vec![nth(0, st2), xa_be_a64_emit_imm64_onto(0, ntot, nth(1, st2)), nth(2, st2)];
        let st2c = xa_be_a64_emit_cold(vec![sym("bl"), "rt_alloc"], st2b);
        let st3 = (if (ntot > n) { {
    let c3 = xa_be_a64_emit_add_off_onto(27, 0, n, 17, nth(1, st2c));
    vec![nth(0, st2c), c3, nth(2, st2c)]
} } else { st2c });
        let st4 = (if (r_dst == 0) { st3 } else { xa_be_a64_emit_cold(vec![sym("mov-rr"), r_dst, 0], st3) });
        let st5 = {
    let __th_1 = st4;
    let __th_2 = xa_be_a64_emit_cold(vec![sym("b"), ldone], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("lbl"), ldone], __th_2);
    let __th_4 = xa_be_a64_emit_imm64(16, hdr, __th_3);
    xa_be_a64_emit(vec![sym("str-x"), 16, r_dst, 0], __th_4)
};
        xa_be_a64_store_gpr(dst_xloc, r_dst, st5)
    }
}

/// Lower `l.alloc` and `l.alloc.fill`: const bump fast path or dynamic bounds/alignment check,
/// cold `rt_alloc` slow path, fill loop, and conditional old-gen/arena write-barrier recording.
pub fn xa_be_a64_emit_alloc(dst_xloc: Val, args: Val, attrs: Val, fill_p: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_sz = nth(0, args);
    let op_hdr = nth(1, args);
    let sz_imm_p = (if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i")) { xa_be_a64_i32_fits(xa_air_v_op_arg1(op_sz)) } else { None });
    let imm_raw_sz = (if al_truthy(sz_imm_p) { xa_air_v_op_arg1(op_sz) } else { 0 });
    let imm_oob = (if al_truthy(sz_imm_p) { ((imm_raw_sz < 0) || (imm_raw_sz > 536870912)) } else { None });
    let imm_eff_sz = (if (al_truthy(sz_imm_p) && (!al_truthy(imm_oob))) { {
    let a = xa_be_a64_align_up(imm_raw_sz, 8);
    if (a < 8) {
        8
    } else {
        a
    }
} } else { 0 });
    let const_fast_p = (if (!al_truthy(fill_p)) { (if al_truthy(sz_imm_p) { ((!al_truthy(imm_oob)) && ((imm_raw_sz > 0) && ((al_mod(imm_raw_sz, 8) == 0) && al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i"))))) } else { None }) } else { None });
    if al_truthy(const_fast_p) {
        let batch_member_p = xa_be_a64_attr_flag_p(attrs, "alloc-batch-member");
        let bt_h = xa_air_v_get_attr(attrs, "alloc-batch-total");
        let ntot = (if ((!bt_h.is_none()) && numberp(tail(bt_h)) && (tail(bt_h) >= imm_eff_sz) && (tail(bt_h) <= 32768)) { tail(bt_h) } else { imm_eff_sz });
        xa_be_a64_emit_alloc_const_fast(dst_xloc, imm_eff_sz, ntot, xa_air_v_op_arg1(op_hdr), batch_member_p, st)
    } else {
        let op_fill = (if al_truthy(fill_p) { nth(2, args) } else { None });
        let val_fill_p = (if al_truthy(fill_p) { {
    let ft = xa_air_v_op_tag(op_fill);
    if al_eq(ft, sym("var")) {
        let fty = xa_air_v_op_type(op_fill, valtbl);
        (fty.is_none() || (fty.to_string() == "val"))
    } else {
        (al_eq(ft, sym("imm-nil")) || (al_eq(ft, sym("imm-t")) || (al_eq(ft, sym("imm-sym")) || (al_eq(ft, sym("imm-str")) || (al_eq(ft, sym("imm-data")) || al_eq(ft, sym("imm-quote")))))))
    }
} } else { None });
        let lslow_r = xa_be_a64_new_lbl(".Lalslow_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_a64_new_lbl(".Laldon_", tail(lslow_r));
        let ldone = head(ldone_r);
        let tmp0 = xa_be_a64_fr_tmp0(fr);
        let tmp1 = xa_be_a64_fr_tmp1(fr);
        let tmp2 = xa_be_a64_fr_tmp2(fr);
        let tmp3 = xa_be_a64_fr_tmp3(fr);
        let fill_stage_off = xa_be_a64_stage_slot_off(fr, 0);
        let fill_slot = (if al_truthy(val_fill_p) { fill_stage_off } else { tmp2 });
        let st1 = {
    let __th_1 = tail(ldone_r);
    let __th_2 = xa_be_a64_load_op_gpr(op_sz, 16, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_store_off(sym("x"), 16, 29, tmp0, 17, __th_2);
    let __th_4 = xa_be_a64_load_op_gpr(op_hdr, 16, loc_map, vmap, fr, None, data_map, __th_3);
    xa_be_a64_emit_store_off(sym("x"), 16, 29, tmp1, 17, __th_4)
};
        let st2a = (if al_truthy(fill_p) { {
    let __th_1 = st1;
    let __th_2 = xa_be_a64_load_op_gpr(op_fill, 16, loc_map, vmap, fr, val_fill_p, data_map, __th_1);
    xa_be_a64_emit_store_off(sym("x"), 16, 29, fill_slot, 17, __th_2)
} } else { st1 });
        let st2 = {
    let __th_1 = st2a;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 0, 29, tmp0, 17, __th_1);
    xa_be_a64_emit_load_off(sym("x"), 1, 29, tmp1, 17, __th_2)
};
        let st3 = (if al_truthy(imm_oob) { xa_be_a64_emit(vec![sym("b"), lslow], st2) } else { (if al_truthy(sz_imm_p) { {
    let __th_1 = st2;
    let __th_2 = xa_be_a64_emit_imm64(16, imm_eff_sz, __th_1);
    let __th_3 = xa_be_a64_emit_store_off(sym("x"), 16, 29, tmp0, 17, __th_2);
    xa_be_a64_emit_add_off(16, 27, imm_eff_sz, 17, __th_3)
} } else { {
    let lnz_r = xa_be_a64_new_lbl(".Laln0_", st2);
    let lnz = head(lnz_r);
    let __th_1 = tail(lnz_r);
    let __th_2 = xa_be_a64_emit_imm64(16, 536870912, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-r"), 0, 16], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "hi", lslow], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("cmp-i"), 0, 0], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("bcond"), "gt", lnz], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("movz"), 0, 8, 0], __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("lbl"), lnz], __th_7);
    let __th_9 = xa_be_a64_emit(vec![sym("add-i"), 0, 0, 7], __th_8);
    let __th_10 = xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), 0, 0, -8, 16, __th_9);
    let __th_11 = xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp0, 17, __th_10);
    xa_be_a64_emit(vec![sym("add-r"), 16, 27, 0], __th_11)
} }) });
        let st4 = (if al_truthy(imm_oob) { st3 } else { {
    let __th_1 = st3;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 26], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("bcond"), "hi", lslow], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("mov-rr"), 0, 27], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("mov-rr"), 27, 16], __th_4);
    xa_be_a64_emit(vec![sym("str-x"), 1, 0, 0], __th_5)
} });
        let c_body = {
    let t_a = xa_be_a64_emit_load_off_onto(sym("x"), 0, 29, tmp0, 17, cons(vec![sym("lbl"), lslow], nth(1, st4)));
    t_a
};
        let st5a = vec![nth(0, st4), c_body, nth(2, st4)];
        let st5b = {
    let __th_1 = st5a;
    xa_be_a64_emit_cold(vec![sym("bl"), "rt_alloc"], __th_1)
};
        let c_body2 = {
    let l1 = xa_be_a64_emit_load_off_onto(sym("x"), 1, 29, tmp1, 17, nth(1, st5b));
    let l2 = cons(vec![sym("str-x"), 1, 0, 0], l1);
    let l3 = cons(vec![sym("b"), ldone], l2);
    l3
};
        let st5 = vec![nth(0, st5b), c_body2, nth(2, st5b)];
        let st6 = xa_be_a64_emit(vec![sym("lbl"), ldone], st5);
        if (!al_truthy(fill_p)) {
            xa_be_a64_store_gpr(dst_xloc, 0, st6)
        } else {
            let lloop_r = xa_be_a64_new_lbl(".Lalfill_", st6);
            let lloop = head(lloop_r);
            let lfend_r = xa_be_a64_new_lbl(".Lalfdn_", tail(lloop_r));
            let lfend = head(lfend_r);
            let st7 = {
    let __th_1 = tail(lfend_r);
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 1, 29, tmp0, 17, __th_1);
    let __th_3 = xa_be_a64_emit_load_off(sym("x"), 2, 29, fill_slot, 17, __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("add-i"), 3, 0, 8], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("add-r"), 4, 0, 1], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("lbl"), lloop], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("cmp-r"), 3, 4], __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("bcond"), "cs", lfend], __th_7);
    let __th_9 = xa_be_a64_emit(vec![sym("str-x"), 2, 3, 0], __th_8);
    let __th_10 = xa_be_a64_emit(vec![sym("add-i"), 3, 3, 8], __th_9);
    let __th_11 = xa_be_a64_emit(vec![sym("b"), lloop], __th_10);
    xa_be_a64_emit(vec![sym("lbl"), lfend], __th_11)
};
            if ((!al_truthy(val_fill_p)) || (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) && (!(al_truthy(xa_air_v_hdr_kind_has_val_p(al_mod(xa_air_v_op_arg1(op_hdr), 256))))))) {
                xa_be_a64_store_gpr(dst_xloc, 0, st7)
            } else {
                let lwb_r = xa_be_a64_new_lbl(".Lalwb_", st7);
                let lwb = head(lwb_r);
                let lwbn_r = xa_be_a64_new_lbl(".Lalwbn_", tail(lwb_r));
                let lwbn = head(lwbn_r);
                let lwbdn_r = xa_be_a64_new_lbl(".Lalwbdn_", tail(lwbn_r));
                let lwbdn = head(lwbdn_r);
                let lskip_r = xa_be_a64_new_lbl(".Lalwbsk_", tail(lwbdn_r));
                let lskip = head(lskip_r);
                let wb_start = (if (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) && (al_mod(xa_air_v_op_arg1(op_hdr), 256) == 104)) { 16 } else { 8 });
                let st8 = {
    let __th_1 = tail(lskip_r);
    let __th_2 = xa_be_a64_emit(vec![sym("tst-bm"), 2, 0, 2], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("bcond"), "eq", lskip], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("cmp-i"), 2, 7], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("bcond"), "eq", lskip], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 5, 28, 16], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("sub-r"), 16, 0, 5], __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("ldr-x"), 5, 28, 32], __th_7);
    let __th_9 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 5], __th_8);
    let __th_10 = xa_be_a64_emit(vec![sym("bcond"), "cs", lwb], __th_9);
    let __th_11 = xa_be_a64_emit_load_off(sym("x"), 16, 28, 65496, 17, __th_10);
    let __th_12 = xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_11);
    let __th_13 = xa_be_a64_emit(vec![sym("bcond"), "ne", lwb], __th_12);
    let __th_14 = xa_be_a64_emit(vec![sym("b"), lskip], __th_13);
    let __th_15 = xa_be_a64_emit(vec![sym("lbl"), lwb], __th_14);
    let __th_16 = xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp1, 17, __th_15);
    let __th_17 = xa_be_a64_emit(vec![sym("add-i"), 3, 0, wb_start], __th_16);
    let __th_18 = xa_be_a64_emit_store_off(sym("x"), 3, 29, tmp2, 17, __th_17);
    let __th_19 = xa_be_a64_emit_store_off(sym("x"), 4, 29, tmp3, 17, __th_18);
    let __th_20 = xa_be_a64_emit(vec![sym("lbl"), lwbn], __th_19);
    let __th_21 = xa_be_a64_emit_load_off(sym("x"), 3, 29, tmp2, 17, __th_20);
    let __th_22 = xa_be_a64_emit_load_off(sym("x"), 4, 29, tmp3, 17, __th_21);
    let __th_23 = xa_be_a64_emit(vec![sym("cmp-r"), 3, 4], __th_22);
    let __th_24 = xa_be_a64_emit(vec![sym("bcond"), "cs", lwbdn], __th_23);
    let __th_25 = xa_be_a64_emit(vec![sym("mov-rr"), 0, 3], __th_24);
    let __th_26 = xa_be_a64_emit_load_off(sym("x"), 1, 29, fill_stage_off, 17, __th_25);
    let __th_27 = xa_be_a64_emit(vec![sym("bl"), "rt_rem_slot"], __th_26);
    let __th_28 = xa_be_a64_emit_load_off(sym("x"), 3, 29, tmp2, 17, __th_27);
    let __th_29 = xa_be_a64_emit(vec![sym("add-i"), 3, 3, 8], __th_28);
    let __th_30 = xa_be_a64_emit_store_off(sym("x"), 3, 29, tmp2, 17, __th_29);
    let __th_31 = xa_be_a64_emit(vec![sym("b"), lwbn], __th_30);
    let __th_32 = xa_be_a64_emit(vec![sym("lbl"), lwbdn], __th_31);
    let __th_33 = xa_be_a64_emit_load_off(sym("x"), 0, 29, tmp1, 17, __th_32);
    let __th_34 = xa_be_a64_emit(vec![sym("lbl"), lskip], __th_33);
    let __th_35 = xa_be_a64_emit(vec![sym("movz"), 16, 7, 0], __th_34);
    xa_be_a64_emit_store_off(sym("x"), 16, 29, fill_stage_off, 17, __th_35)
};
                xa_be_a64_store_gpr(dst_xloc, 0, st8)
            }
        }
    }
}

/// Initialize captured environment slots of a newly allocated closure via `rt_rem_slot` write barriers.
pub fn xa_be_a64_emit_fill_clo_env(envs: Val, idx: Val, fr: Val, st: Val) -> Val {
    if envs.is_none() {
        st
    } else {
        let clo_off = xa_be_a64_stage_slot_off(fr, 0);
        let env_off = xa_be_a64_stage_slot_off(fr, al_wrap((idx + 1)));
        let slot_off = al_wrap((36 + al_wrap((8 * idx))));
        xa_be_a64_emit_fill_clo_env(tail(envs), al_wrap((idx + 1)), fr, {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 0, 29, clo_off, 17, __th_1);
    let __th_3 = xa_be_a64_emit_add_off(0, 0, slot_off, 17, __th_2);
    let __th_4 = xa_be_a64_emit_load_off(sym("x"), 1, 29, env_off, 17, __th_3);
    xa_be_a64_emit(vec![sym("bl"), "rt_rem_slot"], __th_4)
})
    }
}

/// Store operands sequentially into GC-rooted staging slots across a safepoint.
pub fn xa_be_a64_stage_args_loop(args: Val, idx: Val, base_slot: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else {
        let off = xa_be_a64_gc_slot_off(al_wrap((base_slot + idx)));
        xa_be_a64_stage_args_loop(tail(args), al_wrap((idx + 1)), base_slot, loc_map, vmap, fr, data_map, xa_be_a64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))
    }
}

/// Stage variadic/closure arguments in reverse GC-slot order so `[argv_ptr + 8*j]` ascends with `j`.
pub fn xa_be_a64_stage_argv_loop(args: Val, j: Val, argc: Val, fr: Val, loc_map: Val, vmap: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else {
        let off = xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + al_wrap((al_wrap((argc - 1)) - j)))));
        xa_be_a64_stage_argv_loop(tail(args), al_wrap((j + 1)), argc, fr, loc_map, vmap, data_map, xa_be_a64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))
    }
}

/// Tail-recursively overwrite staged GC slots with tagged nil (`x16 = 7`).
pub fn xa_be_a64_scrub_stage_slots_loop(idx: Val, cnt: Val, fr: Val, st: Val) -> Val {
    if (idx >= cnt) {
        st
    } else {
        let off = xa_be_a64_stage_slot_off(fr, idx);
        xa_be_a64_scrub_stage_slots_loop(al_wrap((idx + 1)), cnt, fr, xa_be_a64_emit_store_off(sym("x"), 16, 29, off, 17, st))
    }
}

/// Scrub used GC staging slots back to tagged nil after a call so dead pointers are not retained.
pub fn xa_be_a64_scrub_stage_slots(cnt: Val, fr: Val, st: Val) -> Val {
    if (cnt <= 0) {
        st
    } else {
        let st1 = xa_be_a64_emit(vec![sym("movz"), 16, 7, 0], st);
        xa_be_a64_scrub_stage_slots_loop(0, cnt, fr, st1)
    }
}

/// Lower `h.clo.new`: load static tag-4 closure pointer when 0 captures, else stage captures,
/// call `rt_alloc_clo`, populate env slots with write barriers, and scrub staging slots.
pub fn xa_be_a64_emit_clo_new(dst_xloc: Val, args: Val, fn_lbl_map: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let fname = xa_air_v_callee_name(args);
    let envs = tail(args);
    let nenv = xa_list_len(envs);
    if (nenv == 0) {
        let clbl = xa_be_a64_clo_lbl(fname, fn_lbl_map);
        if clbl.is_none() {
            panic!("{}", concat("Unknown builtin closure: ", fname));
        } else {
            let r_d = (if (xa_be_a64_op_gpr_id(dst_xloc) >= 0) { xa_be_a64_op_gpr_id(dst_xloc) } else { 16 });
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), r_d, clbl], __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("add-i"), r_d, r_d, 4], __th_2);
            xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
        }
    } else {
        let flbl = xa_be_a64_fn_lbl(fname, fn_lbl_map);
        let fh = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
        let arity = (if fh.is_none() { 0 } else { nth(2, fh) });
        let clo_off = xa_be_a64_stage_slot_off(fr, 0);
        let st1 = xa_be_a64_stage_args_loop(envs, 1, xa_be_a64_fr_stage_start(fr), loc_map, vmap, fr, data_map, st);
        let __th_1 = {
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), 0, flbl], __th_1);
    let __th_3 = xa_be_a64_emit_imm64(1, arity, __th_2);
    let __th_4 = xa_be_a64_emit_imm64(2, nenv, __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("movz"), 3, 7, 0], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("bl"), "rt_alloc_clo"], __th_5);
    xa_be_a64_emit_store_off(sym("x"), 0, 29, clo_off, 17, __th_6)
};
        let __th_2 = xa_be_a64_emit_fill_clo_env(envs, 0, fr, __th_1);
        let __th_3 = xa_be_a64_load_gpr(cons(sym("mem"), clo_off), 0, __th_2);
        let __th_4 = xa_be_a64_scrub_stage_slots(al_wrap((1 + nenv)), fr, __th_3);
        xa_be_a64_store_gpr(dst_xloc, 0, __th_4)
    }
}

/// Direct fixed-arg call setup (a0..a7 -> x0..x7, d0..d7, overflow -> [x28 + 512..])
pub fn xa_be_a64_split_call_args(args: Val, gidx: Val, fidx: Val, eidx: Val, vmap: Val, valtbl: Val, loc_map: Val, reg_pairs: Val, imm_regs: Val, extras: Val) -> Val {
    if args.is_none() {
        if (eidx > 1024) {
            panic!("{}", concat("A64 call extra-args overflow: max 1024 qwords, got ", eidx.to_string()));
        } else {
            vec![reverse(reg_pairs), reverse(imm_regs), reverse(extras), eidx]
        }
    } else {
        let op = head(args);
        let tag = xa_air_v_op_tag(op);
        let oty = xa_air_v_op_type(op, valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let simd_p = al_eq(rk, sym("simd"));
        let targs = vec!["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"];
        let tfp = vec!["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"];
        if al_truthy(fp_or_simd) {
            if (fidx < 8) {
                let dst_reg = nth(fidx, tfp);
                if al_eq(tag, sym("var")) {
                    let loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
                    let loc = (if (al_truthy(simd_p) && al_truthy(xa_air_ra_raw_slot_p(loc0))) { vec![sym("simd-slot"), nth(1, loc0)] } else { loc0 });
                    xa_be_a64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
                } else {
                    xa_be_a64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
                }
            } else if (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk)))) {
                panic!("{}", concat("A64 call extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_a64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), al_wrap((eidx + (if al_truthy(simd_p) { 2 } else { 1 }))), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons(vec![eidx, rk, op], extras))
            }
        } else if (gidx < 8) {
            let dst_reg = nth(gidx, targs);
            if al_eq(tag, sym("var")) {
                let loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
                xa_be_a64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
            } else {
                xa_be_a64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
            }
        } else {
            if (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, sym("gpr"))))) {
                panic!("{}", concat("A64 call extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_a64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons(vec![eidx, sym("gpr"), op], extras))
            }
        }
    }
}

/// Store each overflow call argument (>8 GPR / >8 FPR) into `[x28 + 512 + 8*eidx]`, preserving saved `t0`.
pub fn xa_be_a64_store_extra_call_args_loop(extras: Val, t0: Val, tmp0: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let it = head(extras);
        let eidx = nth(0, it);
        let rk = nth(1, it);
        let _chk = (if al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk)) { None } else { panic!("{}", concat("A64 call extra-args overflow at slot ", eidx.to_string())) });
        let op = nth(2, it);
        let off = al_wrap((512 + al_wrap((8 * eidx))));
        let st1 = (if al_eq(rk, sym("simd")) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_fpr(op, 30, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit_store_off(sym("q"), 30, 28, off, 17, __th_2)
} } else { (if al_eq(rk, sym("fp")) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_fpr(op, 30, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit_store_off(sym("d"), 30, 28, off, 17, __th_2)
} } else { {
    let in_t0_p = (al_eq(xa_air_v_op_tag(op), sym("var")) && (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr) == cons(sym("gpr"), t0)));
    let st0 = (if al_truthy(in_t0_p) { xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, st) } else { xa_be_a64_load_op_gpr(op, t0, loc_map, vmap, fr, None, data_map, st) });
    xa_be_a64_emit_store_off(sym("x"), t0, 28, off, 17, st0)
} }) });
        xa_be_a64_store_extra_call_args_loop(tail(extras), t0, tmp0, loc_map, vmap, fr, data_map, st1)
    }
}

/// Spill overflow call arguments into `[x28 + 512..]` and store the qword count in `[x28 + 200]`.
pub fn xa_be_a64_store_extra_call_args(extras: Val, n_qwords: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let t0 = xa_be_a64_pick_gpr_temp(None);
        let tmp0 = xa_be_a64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1);
        let __th_3 = xa_be_a64_store_extra_call_args_loop(extras, t0, tmp0, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_3);
        let __th_5 = xa_be_a64_emit_imm64(16, n_qwords, __th_4);
        xa_be_a64_emit(vec![sym("str-x"), 16, 28, 200], __th_5)
    }
}

/// Load immediate GPR and FPR call arguments after register-to-register parcopies finish.
pub fn xa_be_a64_load_imm_call_args(imm_regs: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if imm_regs.is_none() {
        st
    } else {
        let it = head(imm_regs);
        let rname = head(it);
        let op = tail(it);
        let gid = xa_be_a64_gpr_id(rname);
        if (gid >= 0) {
            xa_be_a64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_a64_load_const_reg(op, gid, None, data_map, st))
        } else {
            let fid = xa_be_a64_fpr_id(rname);
            xa_be_a64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_a64_load_op_fpr(op, fid, loc_map, vmap, fr, data_map, st))
        }
    }
}

/// Prepare arguments for a fixed-arity direct call: overflow args to `[x28 + 512..]`,
/// cycle-free parcopy into `x0..x7` / `d0..d7`, then immediate loads.
pub fn xa_be_a64_emit_fixed_args_setup(args: Val, extra_pairs: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let sp = xa_be_a64_split_call_args(args, 0, 0, 0, vmap, valtbl, loc_map, None, None, None);
    let reg_pairs = xa_append_fast(nth(0, sp), extra_pairs);
    let imm_regs = nth(1, sp);
    let extras = nth(2, sp);
    let n_qwords = nth(3, sp);
    let st1 = xa_be_a64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st);
    let movs = (if reg_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(reg_pairs, "x16") });
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("A64 call parcopy error: ", nth(1, movs)));
    } else {
        let __th_1 = st1;
        let __th_2 = xa_be_a64_emit_parcopy_movs(movs, fr, __th_1);
        xa_be_a64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)
    }
}

/// MV Return / Receive (MV_REG_COUNT = 8 -> x0..x7; overflow 8+ in [x28 + 232..])
/// Map multi-value return index 0..7 to its AAPCS64 return GPR (`"x0"`..`"x7"`).
pub fn xa_be_a64_mv_reg_for_idx(i: Val) -> Val {
    match i {
        0 => {
            "x0"
        }
        1 => {
            "x1"
        }
        2 => {
            "x2"
        }
        3 => {
            "x3"
        }
        4 => {
            "x4"
        }
        5 => {
            "x5"
        }
        6 => {
            "x6"
        }
        7 => {
            "x7"
        }
        _ => {
            None
        }
    }
}

/// Fill live secondary multi-value destinations with tagged nil when the callee returned a single value.
pub fn xa_be_a64_emit_recv_fill_nil_xlocs(xlocs: Val, lives: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else {
        xa_be_a64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(lives), (if al_truthy(head(lives)) { xa_be_a64_store_const_xloc(head(xlocs), vec![sym("imm-nil")], None, None, st) } else { st }))
    }
}

/// Build parcopy pairs moving secondary return values (`x1..x7`) into live destination locations.
pub fn xa_be_a64_mv_build_parcopy_1to7(raw_locs: Val, lives: Val, idx: Val, acc: Val) -> Val {
    if (raw_locs.is_none() || lives.is_none() || (idx >= 8)) {
        reverse(acc)
    } else if al_truthy(head(lives)) {
        xa_be_a64_mv_build_parcopy_1to7(tail(raw_locs), tail(lives), al_wrap((idx + 1)), cons(cons(head(raw_locs), xa_be_a64_mv_reg_for_idx(idx)), acc))
    } else {
        xa_be_a64_mv_build_parcopy_1to7(tail(raw_locs), tail(lives), al_wrap((idx + 1)), acc)
    }
}

/// Clamp unused secondary return registers (`x1..x7`) to tagged nil (`x16 = 7`) using `csel` against `mv-count`.
pub fn xa_be_a64_clamp_mv_regs_loop(idx: Val, n: Val, max_n: Val, st: Val) -> Val {
    if (idx > max_n) {
        st
    } else {
        xa_be_a64_clamp_mv_regs_loop(al_wrap((idx + 1)), n, max_n, {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-i"), 17, idx], __th_1);
    xa_be_a64_emit(vec![sym("csel"), idx, idx, 16, "gt"], __th_2)
})
    }
}

/// Bounds-check multi-value return index >=8 against the 4-qword thread-context mv-roots area (TC 232..263).
pub fn xa_be_a64_mv_off_ok_p(idx: Val) -> Val {
    (al_wrap((232 + al_wrap((8 * al_wrap((idx - 8)))))) < 264)
}

/// Verify FP/SIMD return count fits within `d0..d7` (max 8 registers).
pub fn xa_be_a64_fp_ret_count_ok_p(n: Val) -> Val {
    (n <= 8)
}

/// Receive multi-value return slots 8..11 from `[x28 + 232..256]`, clamping missing values to nil via `mv-count`.
pub fn xa_be_a64_emit_recv_mv_extra_8plus(xlocs: Val, lives: Val, idx: Val, fr: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else if (!al_truthy(xa_be_a64_mv_off_ok_p(idx))) {
        panic!("{}", concat("A64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else if (!al_truthy(head(lives))) {
        xa_be_a64_emit_recv_mv_extra_8plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st)
    } else {
        let xloc = head(xlocs);
        let tmp1 = xa_be_a64_fr_tmp1(fr);
        let tc_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 8))))));
        let lnil_r = xa_be_a64_new_lbl(".Lmv8n_", st);
        let lnil = head(lnil_r);
        let ldone_r = xa_be_a64_new_lbl(".Lmv8d_", tail(lnil_r));
        let ldone = head(ldone_r);
        let st1 = {
    let __th_1 = tail(ldone_r);
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp1, 17, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), 16, idx], __th_2);
    xa_be_a64_emit(vec![sym("bcond"), "le", lnil], __th_3)
};
        let st2 = (if al_eq(head(xloc), sym("gpr")) { xa_be_a64_emit_load_off(sym("x"), tail(xloc), 28, tc_off, 17, st1) } else { {
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 28, tc_off, 17, __th_1);
    xa_be_a64_store_gpr(xloc, 16, __th_2)
} });
        let st3 = {
    let __th_1 = st2;
    let __th_2 = xa_be_a64_emit(vec![sym("b"), ldone], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("lbl"), lnil], __th_2);
    let __th_4 = xa_be_a64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, __th_3);
    xa_be_a64_emit(vec![sym("lbl"), ldone], __th_4)
};
        xa_be_a64_emit_recv_mv_extra_8plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st3)
    }
}

/// Skip the first `n` elements of a list (used to slice return destinations 8+).
pub fn xa_be_a64_drop_first_n(xs: Val, n: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        xs
    } else {
        xa_be_a64_drop_first_n(tail(xs), al_wrap((n - 1)))
    }
}

/// Cycle-free multi-value GPR receiver shared by calls and catch handlers: checks `[x28+224] == x29`,
/// nil-clamps `x1..x7`, runs parcopy, loads overflow slots 8..11, and clears the MV marker.
pub fn xa_be_a64_emit_mv_gpr_recv_core(ra_locs: Val, xlocs: Val, live_flags: Val, fr: Val, skip_clear_marker_p: Val, st: Val) -> Val {
    let n = xa_list_len(xlocs);
    let lsng_r = xa_be_a64_new_lbl(".Lmvsng_", st);
    let lsng = head(lsng_r);
    let ldone_r = xa_be_a64_new_lbl(".Lmvdon_", tail(lsng_r));
    let ldone = head(ldone_r);
    let xloc0 = head(xlocs);
    let live0 = head(live_flags);
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let tmp1 = xa_be_a64_fr_tmp1(fr);
    let pairs17 = xa_be_a64_mv_build_parcopy_1to7(tail(ra_locs), tail(live_flags), 1, None);
    let movs17 = (if pairs17.is_none() { None } else { xa_air_ra_resolve_parcopy(pairs17, "x16") });
    let max_reg = (if (n > 8) { 7 } else { al_wrap((n - 1)) });
    let st1 = {
    let __th_1 = tail(ldone_r);
    let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 28, 224], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 29], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "ne", lsng], __th_3);
    let __th_5 = xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp0, 17, __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 17, 28, 216], __th_5);
    let __th_7 = xa_be_a64_emit_store_off(sym("x"), 17, 29, tmp1, 17, __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("movz"), 16, 7, 0], __th_7);
    xa_be_a64_clamp_mv_regs_loop(1, max_reg, 7, __th_8)
};
    let st2 = (if (pairp(movs17) && al_eq(head(movs17), sym("err"))) { panic!("{}", concat("A64 MV recv parcopy error: ", nth(1, movs17))) } else { xa_be_a64_emit_parcopy_movs(movs17, fr, st1) });
    let rest8 = xa_be_a64_drop_first_n(xlocs, 8);
    let rest8_l = xa_be_a64_drop_first_n(live_flags, 8);
    let st3 = xa_be_a64_emit_recv_mv_extra_8plus(rest8, rest8_l, 8, fr, st2);
    let st4 = (if al_truthy(live0) { {
    let __th_1 = st3;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp0, 17, __th_1);
    xa_be_a64_store_gpr(xloc0, 16, __th_2)
} } else { st3 });
    let st5 = {
    let __th_1 = st4;
    let __th_2 = xa_be_a64_emit(vec![sym("b"), ldone], __th_1);
    xa_be_a64_emit(vec![sym("lbl"), lsng], __th_2)
};
    let st6 = (if al_truthy(live0) { xa_be_a64_store_gpr(xloc0, 0, st5) } else { st5 });
    let st7 = {
    let __th_1 = st6;
    let __th_2 = xa_be_a64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(live_flags), __th_1);
    xa_be_a64_emit(vec![sym("lbl"), ldone], __th_2)
};
    if al_truthy(skip_clear_marker_p) {
        st7
    } else {
        xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], st7)
    }
}

/// Check whether a named vreg is live according to RA intervals.
pub fn xa_be_a64_vname_live_p(vname: Val, vmap: Val, live_m: Val) -> Val {
    let vid = vmap.get(vname);
    ((!vid.is_none()) && live_m.contains_key(vid))
}

/// Partition call return destinations into GPR return lanes and `d0..d7` FP/SIMD parcopy pairs.
pub fn xa_be_a64_split_recv_dsts(dsts: Val, loc_map: Val, vmap: Val, fr: Val, fidx: Val, gpr_ra: Val, gpr_xl: Val, gpr_live: Val, fp_pairs: Val) -> Val {
    if dsts.is_none() {
        vec![reverse(gpr_ra), reverse(gpr_xl), reverse(gpr_live), reverse(fp_pairs)]
    } else {
        let d = head(dsts);
        let dname = xa_air_v_dst_name(d);
        let dty = xa_air_v_dst_type(d);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(dty));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let vid = vmap.get(dname);
        let live_p = xa_be_a64_fr_live_m(fr).contains_key(vid);
        let loc0 = loc_map.get(vid);
        let loc = (if (al_eq(rk, sym("simd")) && al_truthy(xa_air_ra_raw_slot_p(loc0))) { vec![sym("simd-slot"), nth(1, loc0)] } else { loc0 });
        let tfp = vec!["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"];
        if al_truthy(fp_or_simd) {
            if (!(al_truthy(xa_be_a64_fp_ret_count_ok_p(al_wrap((fidx + 1)))))) {
                panic!("{}", concat("A64 recv FP overflow: max 8 FP/SIMD return regs, got idx ", fidx.to_string()));
            } else {
                let np = (if al_truthy(live_p) { cons(cons(loc, nth(fidx, tfp)), fp_pairs) } else { fp_pairs });
                xa_be_a64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, al_wrap((fidx + 1)), gpr_ra, gpr_xl, gpr_live, np)
            }
        } else {
            xa_be_a64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, fidx, cons(loc, gpr_ra), cons(xa_be_a64_resolve_loc(loc, fr), gpr_xl), cons(live_p, gpr_live), fp_pairs)
        }
    }
}

/// Lower single- or multi-value call return reception across both FPR and GPR/TC return lanes.
pub fn xa_be_a64_emit_recv_results(dsts: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    if dsts.is_none() {
        st
    } else {
        let sp = xa_be_a64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None);
        let gpr_ra = nth(0, sp);
        let gpr_xl = nth(1, sp);
        let gpr_live = nth(2, sp);
        let fp_pairs = nth(3, sp);
        let fp_movs = (if fp_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(fp_pairs, "x16") });
        let st1 = (if (pairp(fp_movs) && al_eq(head(fp_movs), sym("err"))) { panic!("{}", concat("A64 recv FP parcopy error: ", nth(1, fp_movs))) } else { xa_be_a64_emit_parcopy_movs(fp_movs, fr, st) });
        let ng = xa_list_len(gpr_xl);
        if (ng == 0) {
            st1
        } else if (ng == 1) {
            if al_truthy(head(gpr_live)) {
                xa_be_a64_store_gpr(head(gpr_xl), 0, st1)
            } else {
                st1
            }
        } else {
            xa_be_a64_emit_mv_gpr_recv_core(gpr_ra, gpr_xl, gpr_live, fr, None, st1)
        }
    }
}

/// Compute the base pointer to GC-staged argv slots (or 0 when `argc == 0`) into `reg`.
pub fn xa_be_a64_emit_argv_ptr(reg: Val, argc: Val, fr: Val, st: Val) -> Val {
    if (argc == 0) {
        xa_be_a64_emit(vec![sym("movz"), reg, 0, 0], st)
    } else {
        xa_be_a64_emit_add_off(reg, 29, xa_be_a64_stage_argv_off(fr, argc), 17, st)
    }
}

/// Check whether all closure-call arguments are GPR/val (eligible for the inline direct `blr` fast path).
pub fn xa_be_a64_args_all_gpr_p(args: Val, valtbl: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let oty = xa_air_v_op_type(head(args), valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            None
        } else {
            xa_be_a64_args_all_gpr_p(tail(args), valtbl)
        }
    }
}

/// Lower `call.clo` / `h.mv.call`: inline tag-4 + arity check with direct `blr` for <=8 GPR args,
/// falling back to GC-staged argv + `rt_call_clo` for variadic, mismatched, or multi-value calls.
pub fn xa_be_a64_emit_call_clo(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    let op_clo = head(args);
    let cargs = tail(args);
    let argc = xa_list_len(cargs);
    if ((argc <= 8) && (xa_list_len(dsts) <= 1) && al_truthy(xa_be_a64_args_all_gpr_p(cargs, valtbl))) {
        let lslow_r = xa_be_a64_new_lbl(".Lccslw_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_a64_new_lbl(".Lccdn_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st0 = tail(ldone_r);
        let st1a = {
    let __th_1 = st0;
    let __th_2 = xa_be_a64_load_op_gpr(op_clo, 16, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("and-bm"), 17, 16, 0, 2], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("cmp-i"), 17, 4], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("bcond"), "ne", lslow], __th_4);
    xa_be_a64_emit(vec![sym("ldur-x"), 17, 16, 12], __th_5)
};
        let st1 = (if (argc == 0) { xa_be_a64_emit(vec![sym("cbnz"), 17, lslow], st1a) } else { {
    let __th_1 = st1a;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-i"), 17, argc], __th_1);
    xa_be_a64_emit(vec![sym("bcond"), "ne", lslow], __th_2)
} });
        let clo_pair = (if al_eq(xa_air_v_op_tag(op_clo), sym("var")) { vec![cons("x9", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))] } else { None });
        let st2 = xa_be_a64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1);
        let st3 = (if al_eq(xa_air_v_op_tag(op_clo), sym("var")) { st2 } else { xa_be_a64_load_op_gpr(op_clo, 9, loc_map, vmap, fr, None, data_map, st2) });
        let st4 = {
    let __th_1 = st3;
    let __th_2 = xa_be_a64_emit(vec![sym("ldur-x"), 16, 9, 4], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("blr"), 16], __th_2);
    xa_be_a64_emit(vec![sym("lbl"), ldone], __th_3)
};
        let st5a = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, vec![cons(vec![sym("lbl"), lslow], nth(1, st4)), nth(0, st4), nth(2, st4)]);
        let st5b = {
    let __th_1 = st5a;
    let __th_2 = xa_be_a64_load_op_gpr(op_clo, 0, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_imm64(1, argc, __th_2);
    let __th_4 = xa_be_a64_emit_argv_ptr(2, argc, fr, __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("bl"), "rt_call_clo"], __th_4);
    let __th_6 = xa_be_a64_scrub_stage_slots(argc, fr, __th_5);
    xa_be_a64_emit(vec![sym("b"), ldone], __th_6)
};
        let st5 = vec![nth(1, st5b), nth(0, st5b), nth(2, st5b)];
        xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, st5)
    } else {
        let st0 = (if (xa_list_len(dsts) > 1) { xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], st) } else { st });
        let st1 = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0);
        let st2 = xa_be_a64_load_op_gpr(op_clo, 0, loc_map, vmap, fr, None, data_map, st1);
        let __th_1 = {
    let __th_1 = st2;
    let __th_2 = xa_be_a64_emit_imm64(1, argc, __th_1);
    let __th_3 = xa_be_a64_emit_argv_ptr(2, argc, fr, __th_2);
    xa_be_a64_emit(vec![sym("bl"), "rt_call_clo"], __th_3)
};
        let __th_2 = xa_be_a64_scrub_stage_slots(argc, fr, __th_1);
        xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    }
}

/// Lower `call.rt` via GC-staged `(argc, argv)` for variadic runtime entries or fixed AAPCS64 register setup.
pub fn xa_be_a64_emit_call_rt(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    let rt_name = xa_air_v_callee_name(args);
    let cargs = tail(args);
    let var_p = xa_be_a64_rt_variadic_p(rt_name);
    let st0 = (if (xa_list_len(dsts) > 1) { xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], st) } else { st });
    if al_truthy(var_p) {
        let argc = xa_list_len(cargs);
        let st1 = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0);
        let __th_1 = {
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit_imm64(0, argc, __th_1);
    let __th_3 = xa_be_a64_emit_argv_ptr(1, argc, fr, __th_2);
    xa_be_a64_emit(vec![sym("bl"), rt_name], __th_3)
};
        let __th_2 = xa_be_a64_scrub_stage_slots(argc, fr, __th_1);
        xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    } else {
        let st1 = {
    let __th_1 = st0;
    let __th_2 = xa_be_a64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("bl"), rt_name], __th_2)
};
        xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, st1)
    }
}

/// Write tagged nil into RA-scheduled dead GC slots before arena exit to avoid evacuating dead arena objects.
pub fn xa_be_a64_emit_scrub_list(locs: Val, fr: Val, st: Val) -> Val {
    if locs.is_none() {
        st
    } else {
        let xloc = xa_be_a64_resolve_loc(head(locs), fr);
        xa_be_a64_emit_scrub_list(tail(locs), fr, xa_be_a64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, st))
    }
}

/// Look up the GC locations scheduled for scrubbing at an arena-exit instruction position.
pub fn xa_be_a64_find_scrub_locs(ae_pos: Val, plan: Val) -> Val {
    if plan.is_none() {
        None
    } else if (nth(0, head(plan)) == ae_pos) {
        nth(1, head(plan))
    } else {
        xa_be_a64_find_scrub_locs(ae_pos, tail(plan))
    }
}

/// Copy evacuated multi-value results from GC staging slots into `h.arena.exit` destinations.
pub fn xa_be_a64_move_stage_to_dsts(dsts: Val, idx: Val, argc: Val, fr: Val, loc_map: Val, vmap: Val, st: Val) -> Val {
    if dsts.is_none() {
        st
    } else {
        let d = head(dsts);
        let xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(d), loc_map, vmap, fr);
        let st1 = (if (idx < argc) { xa_be_a64_mov_xloc(xloc, cons(sym("mem"), xa_be_a64_stage_slot_off(fr, idx)), fr, st) } else { xa_be_a64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, st) });
        xa_be_a64_move_stage_to_dsts(tail(dsts), al_wrap((idx + 1)), argc, fr, loc_map, vmap, st1)
    }
}

/// Lower `h.arena.exit`: scrub dead arena slots and call `rt_arena_exit` (single) or stage + `rt_arena_exit_mv` (multi).
pub fn xa_be_a64_emit_arena_exit(dsts: Val, args: Val, ipos: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let nd = xa_list_len(dsts);
    let slocs = xa_be_a64_find_scrub_locs(ipos, xa_air_ra_res_scrub_plan(ra_res));
    if (nd <= 1) {
        let st1 = (if pairp(args) { xa_be_a64_load_op_gpr(head(args), 0, loc_map, vmap, fr, None, data_map, st) } else { xa_be_a64_emit(vec![sym("movz"), 0, 7, 0], st) });
        let st2 = xa_be_a64_emit_scrub_list(slocs, fr, st1);
        let st3 = xa_be_a64_emit(vec![sym("bl"), "rt_arena_exit"], st2);
        if (nd == 1) {
            xa_be_a64_store_gpr(xa_be_a64_vreg_loc(xa_air_v_dst_name(head(dsts)), loc_map, vmap, fr), 0, st3)
        } else {
            st3
        }
    } else {
        let argc = xa_list_len(args);
        let __th_1 = st;
        let __th_2 = xa_be_a64_stage_args_loop(args, 0, xa_be_a64_fr_stage_start(fr), loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_a64_emit_scrub_list(slocs, fr, __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("bl"), "rt_arena_exit_mv"], __th_3);
        let __th_5 = xa_be_a64_move_stage_to_dsts(dsts, 0, argc, fr, loc_map, vmap, __th_4);
        xa_be_a64_scrub_stage_slots(argc, fr, __th_5)
    }
}

/// Lower `h.catch.enter`: push a 32-byte catch frame (prev, x29, sp, handler-pc) onto the
/// thread-context catch stack (`[x28 + 208]`) with overflow trap to `rt_err_catch_depth`.
pub fn xa_be_a64_emit_catch_enter(args: Val, blk_lbl_map: Val, bmap: Val, st: Val) -> Val {
    let bref = head(args);
    let hbid = bmap.get(xa_air_v_op_arg1(bref));
    let hlbl = blk_lbl_map.get(hbid);
    let lz_r = xa_be_a64_new_lbl(".Lctz_", st);
    let lzer = head(lz_r);
    let lp_r = xa_be_a64_new_lbl(".Lctp_", tail(lz_r));
    let lpush = head(lp_r);
    let le_r = xa_be_a64_new_lbl(".Lcte_", tail(lp_r));
    let lerr = head(le_r);
    let __th_1 = tail(le_r);
    let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 1, 28, 208], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), 1, 0], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "eq", lzer], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("add-i"), 2, 1, 32], __th_4);
    let __th_6 = xa_be_a64_emit_add_off(0, 28, 63392, 17, __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("cmp-r"), 2, 0], __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("bcond"), "cs", lerr], __th_7);
    let __th_9 = xa_be_a64_emit_cold(vec![sym("lbl"), lerr], __th_8);
    let __th_10 = xa_be_a64_emit_cold(vec![sym("bl"), "rt_err_catch_depth"], __th_9);
    let __th_11 = xa_be_a64_emit_cold(vec![sym("brk"), 0], __th_10);
    let __th_12 = xa_be_a64_emit(vec![sym("b"), lpush], __th_11);
    let __th_13 = xa_be_a64_emit(vec![sym("lbl"), lzer], __th_12);
    let __th_14 = xa_be_a64_emit_add_off(2, 28, 8704, 17, __th_13);
    let __th_15 = xa_be_a64_emit(vec![sym("lbl"), lpush], __th_14);
    let __th_16 = xa_be_a64_emit(vec![sym("str-x"), 1, 2, 0], __th_15);
    let __th_17 = xa_be_a64_emit(vec![sym("str-x"), 29, 2, 8], __th_16);
    let __th_18 = xa_be_a64_emit(vec![sym("mov-rr"), 0, 31], __th_17);
    let __th_19 = xa_be_a64_emit(vec![sym("str-x"), 0, 2, 16], __th_18);
    let __th_20 = xa_be_a64_emit(vec![sym("adr-lbl"), 0, hlbl], __th_19);
    let __th_21 = xa_be_a64_emit(vec![sym("str-x"), 0, 2, 24], __th_20);
    xa_be_a64_emit(vec![sym("str-x"), 2, 28, 208], __th_21)
}

/// Scalar FP & Conversions
/// Lower 3-address scalar FP binary ops (`l.fadd/fsub/fmul/fdiv`), promoting f32 through f64 to match x64 semantics.
pub fn xa_be_a64_emit_fpr_binop(ff_op: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val, ety: Val, f32_p: Val) -> Val {
    let dx = xa_be_a64_op_fpr_id(dst_xloc);
    let a_xloc = (if al_eq(xa_air_v_op_tag(op_a), sym("var")) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) } else { None });
    let b_xloc = (if al_eq(xa_air_v_op_tag(op_b), sym("var")) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) } else { None });
    let ax = (if a_xloc.is_none() { -1 } else { xa_be_a64_op_fpr_id(a_xloc) });
    let bx = (if b_xloc.is_none() { -1 } else { xa_be_a64_op_fpr_id(b_xloc) });
    let r_d = (if (dx >= 0) { dx } else { 30 });
    let same_ab = ((ax >= 0) && ((bx >= 0) && ((ax == bx) && al_eq(xa_air_v_op_tag(op_a), sym("var")))));
    let ra = (if ((ax >= 0) && (!al_truthy(f32_p))) { ax } else { (if (r_d == 30) { 31 } else { 30 }) });
    let s0 = (if ((ax >= 0) && (!al_truthy(f32_p))) { st } else { xa_be_a64_load_op_fpr_typed(op_a, ety, ra, loc_map, vmap, fr, data_map, st) });
    let rb = (if al_truthy(same_ab) { ra } else { (if ((bx >= 0) && (!al_truthy(f32_p))) { bx } else { (if (ra == 31) { 30 } else { 31 }) }) });
    let s1 = (if (al_truthy(same_ab) || ((bx >= 0) && (!al_truthy(f32_p)))) { s0 } else { xa_be_a64_load_op_fpr_typed(op_b, ety, rb, loc_map, vmap, fr, data_map, s0) });
    let s2 = (if al_truthy(f32_p) { {
    let s1a = xa_be_a64_emit(vec![sym("fcvt-ds"), ra, ra], s1);
    let s1b = (if al_truthy(same_ab) { s1a } else { xa_be_a64_emit(vec![sym("fcvt-ds"), rb, rb], s1a) });
    let __th_1 = s1b;
    let __th_2 = xa_be_a64_emit(vec![ff_op, r_d, ra, rb], __th_1);
    xa_be_a64_emit(vec![sym("fcvt-sd"), r_d, r_d], __th_2)
} } else { xa_be_a64_emit(vec![ff_op, r_d, ra, rb], s1) });
    xa_be_a64_store_fpr(dst_xloc, r_d, fr, s2)
}

/// Find the allocated FPR of an AIR operand, or report that it needs materialization.
pub fn xa_be_a64_op_fpr_reg(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Feed allocated operands directly to FMADD. Use d30/d31 for missing inputs and borrow
/// a third register only when all inputs and the result lack registers.
pub fn xa_be_a64_emit_fma(dst_xloc: Val, d0_ty: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let f32_p = (d0_ty.to_string() == "f32");
    let ety = (if al_truthy(f32_p) { "f32" } else { "f64" });
    let dx = xa_be_a64_op_fpr_id(dst_xloc);
    let ax = xa_be_a64_op_fpr_reg(op_a, loc_map, vmap, fr);
    let bx = xa_be_a64_op_fpr_reg(op_b, loc_map, vmap, fr);
    let cx = xa_be_a64_op_fpr_reg(op_c, loc_map, vmap, fr);
    let r_d = (if (dx >= 0) { dx } else { 30 });
    let ra = (if (ax >= 0) { ax } else { 30 });
    let rb = (if (bx >= 0) { bx } else { (if (ax < 0) { 31 } else { 30 }) });
    let borrow_p = ((cx < 0) && ((ax < 0) && ((bx < 0) && (dx < 0))));
    let rc = (if (cx >= 0) { cx } else { (if ((ax >= 0) && (bx >= 0)) { 30 } else { (if ((ax >= 0) || (bx >= 0)) { 31 } else { (if al_truthy(borrow_p) { xa_be_a64_pick_fpr_temp(vec![30, 31]) } else { dx }) }) }) });
    let tmp1 = xa_be_a64_fr_tmp1(fr);
    let s0 = (if al_truthy(borrow_p) { xa_be_a64_fpr_save_st(fr, 29, tmp1, rc, st) } else { st });
    let s1 = (if (ax < 0) { xa_be_a64_load_op_fpr_typed(op_a, ety, ra, loc_map, vmap, fr, data_map, s0) } else { s0 });
    let s2 = (if (bx < 0) { xa_be_a64_load_op_fpr_typed(op_b, ety, rb, loc_map, vmap, fr, data_map, s1) } else { s1 });
    let s3 = (if (cx < 0) { xa_be_a64_load_op_fpr_typed(op_c, ety, rc, loc_map, vmap, fr, data_map, s2) } else { s2 });
    let s4 = xa_be_a64_emit(vec![(if al_truthy(f32_p) { sym("fmadd-s") } else { sym("fmadd-d") }), r_d, ra, rb, rc], s3);
    let s5 = (if al_truthy(borrow_p) { xa_be_a64_fpr_rest_st(fr, rc, 29, tmp1, s4) } else { s4 });
    xa_be_a64_store_fpr(dst_xloc, r_d, fr, s5)
}

/// Convert directly from an allocated FP source, materializing only spilled or immediate operands.
pub fn xa_be_a64_emit_fcvt(opc: Val, ety: Val, dst: Val, op: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dx = xa_be_a64_op_fpr_id(dst);
    let rd = (if (dx >= 0) { dx } else { 30 });
    let sx = xa_be_a64_op_fpr_reg(op, loc_map, vmap, fr);
    let rs = (if (sx >= 0) { sx } else { rd });
    let s0 = (if (sx >= 0) { st } else { xa_be_a64_load_op_fpr_typed(op, ety, rs, loc_map, vmap, fr, data_map, st) });
    xa_be_a64_store_fpr(dst, rd, fr, xa_be_a64_emit(vec![opc, rd, rs], s0))
}

/// Emit `fcmp-d` (promoting f32 operands via `fcvt-ds`) into NZCV flags and return the normalized predicate.
pub fn xa_be_a64_emit_fcmp_flags(args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_pred = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")));
    let pred0 = (if al_truthy(has_pred) { string_downcase(xa_air_v_op_arg1(head(args))) } else { "eq" });
    let pred = (if (pred0 == "==") { "eq" } else { (if (pred0 == "!=") { "une" } else { (if (pred0 == "<") { "olt" } else { (if (pred0 == "<=") { "ole" } else { (if (pred0 == ">") { "ogt" } else { (if (pred0 == ">=") { "oge" } else { pred0 }) }) }) }) }) });
    let rem = (if al_truthy(has_pred) { tail(args) } else { args });
    let op_a = nth(0, rem);
    let op_b = nth(1, rem);
    let f32_p = al_or(xa_air_v_type_is_p(xa_air_v_op_type(op_a, valtbl), "f32"), || xa_air_v_type_is_p(xa_air_v_op_type(op_b, valtbl), "f32"));
    let ax = (if al_eq(xa_air_v_op_tag(op_a), sym("var")) { xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) } else { -1 });
    let bx = (if al_eq(xa_air_v_op_tag(op_b), sym("var")) { xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) } else { -1 });
    let la = (if ((ax >= 0) && (!al_truthy(f32_p))) { ax } else { 30 });
    let rb = (if ((bx >= 0) && (!al_truthy(f32_p))) { bx } else { 31 });
    let s0 = (if (la == 30) { xa_be_a64_load_op_fpr_typed(op_a, (if al_truthy(f32_p) { "f32" } else { "f64" }), 30, loc_map, vmap, fr, data_map, st) } else { st });
    let s0b = (if al_truthy(f32_p) { xa_be_a64_emit(vec![sym("fcvt-ds"), 30, 30], s0) } else { s0 });
    let s1 = (if (rb == 31) { xa_be_a64_load_op_fpr_typed(op_b, (if al_truthy(f32_p) { "f32" } else { "f64" }), 31, loc_map, vmap, fr, data_map, s0b) } else { s0b });
    let __th_1 = (if al_truthy(f32_p) { xa_be_a64_emit(vec![sym("fcvt-ds"), 31, 31], s1) } else { s1 });
    let __th_2 = xa_be_a64_emit(vec![sym("fcmp-d"), la, rb], __th_1);
    cons(pred, __th_2)
}

/// Map IEEE-754 float predicates representable by a single ARMv8 condition code after `fcmp-d` (all except `ueq`/`one`).
pub fn xa_be_a64_fcmp_single_cc(pred: Val) -> Val {
    if ((pred == "oeq") || (pred == "eq")) {
        "eq"
    } else if ((pred == "une") || (pred == "ne")) {
        "ne"
    } else if ((pred == "olt") || (pred == "lt")) {
        "mi"
    } else if ((pred == "ole") || (pred == "le")) {
        "ls"
    } else if ((pred == "ogt") || (pred == "gt")) {
        "gt"
    } else if ((pred == "oge") || (pred == "ge")) {
        "ge"
    } else if (pred == "ult") {
        "lt"
    } else if (pred == "ule") {
        "le"
    } else if (pred == "ugt") {
        "hi"
    } else if (pred == "uge") {
        "pl"
    } else if (pred == "ord") {
        "vc"
    } else if (pred == "uno") {
        "vs"
    } else {
        None
    }
}

/// Materialize an IEEE-754 floating-point comparison to 0/1 via `cset` (combining two `cset`s for `ueq`/`one`).
pub fn xa_be_a64_emit_fcmp(dst_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let res = xa_be_a64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st);
    let pred = head(res);
    let s0 = tail(res);
    let dg = xa_be_a64_op_gpr_id(dst_xloc);
    let r_d = (if (dg >= 0) { dg } else { 16 });
    let cc1 = xa_be_a64_fcmp_single_cc(pred);
    let s1 = (if (!cc1.is_none()) { xa_be_a64_emit(vec![sym("cset"), r_d, cc1], s0) } else { (if (pred == "ueq") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("cset"), 17, "eq"], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cset"), r_d, "vs"], __th_2);
    xa_be_a64_emit(vec![sym("orr-r"), r_d, r_d, 17], __th_3)
} } else { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("cset"), 17, "mi"], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cset"), r_d, "gt"], __th_2);
    xa_be_a64_emit(vec![sym("orr-r"), r_d, r_d, 17], __th_3)
} }) });
    xa_be_a64_store_gpr(dst_xloc, r_d, s1)
}

/// Atomic ops (<64b or 64b via ldaxr/stlxr)
pub fn xa_be_a64_emit_atomic(kind: Val, mty: Val, dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_base = nth(0, args);
    let op_off = nth(1, args);
    let is_cas = (kind == "cas");
    let is_xadd = (kind == "xadd");
    let op_old = (if al_truthy(is_cas) { nth(2, args) } else { None });
    let op_val = (if al_truthy(is_cas) { nth(3, args) } else { nth(2, args) });
    let d0_xloc = (if pairp(dsts) { xa_be_a64_vreg_loc(xa_air_v_dst_name(nth(0, dsts)), loc_map, vmap, fr) } else { None });
    let d1_xloc = (if (al_truthy(is_cas) && (xa_list_len(dsts) >= 2)) { xa_be_a64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr) } else { None });
    let bg = (if al_eq(xa_air_v_op_tag(op_base), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) } else { -1 });
    let og = (if al_eq(xa_air_v_op_tag(op_off), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) } else { -1 });
    let oldg = (if (al_truthy(is_cas) && al_eq(xa_air_v_op_tag(op_old), sym("var"))) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr)) } else { -1 });
    let vg = (if al_eq(xa_air_v_op_tag(op_val), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)) } else { -1 });
    let f0 = (if (bg >= 0) { vec![bg] } else { None });
    let f1 = (if (og >= 0) { cons(og, f0) } else { f0 });
    let f2 = (if (oldg >= 0) { cons(oldg, f1) } else { f1 });
    let forb_in = (if (vg >= 0) { cons(vg, f2) } else { f2 });
    let t0 = xa_be_a64_pick_gpr_temp(forb_in);
    let t1 = xa_be_a64_pick_gpr_temp(cons(t0, forb_in));
    let t2 = xa_be_a64_pick_gpr_temp(cons(t1, cons(t0, forb_in)));
    let t3 = xa_be_a64_pick_gpr_temp(cons(t2, cons(t1, cons(t0, forb_in))));
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let tmp1 = xa_be_a64_fr_tmp1(fr);
    let tmp2 = xa_be_a64_fr_tmp2(fr);
    let tmp3 = xa_be_a64_fr_tmp3(fr);
    let ldaxr_op = (if ((mty == "b1") || (mty == "i8")) { sym("ldaxr-b") } else { (if (mty == "i16") { sym("ldaxr-h") } else { (if ((mty == "i32") || (mty == "f32")) { sym("ldaxr-w") } else { sym("ldaxr-x") }) }) });
    let stlxr_op = (if ((mty == "b1") || (mty == "i8")) { sym("stlxr-b") } else { (if (mty == "i16") { sym("stlxr-h") } else { (if ((mty == "i32") || (mty == "f32")) { sym("stlxr-w") } else { sym("stlxr-x") }) }) });
    let lloop_r = xa_be_a64_new_lbl(".Latlp_", st);
    let lloop = head(lloop_r);
    let lfail_r = xa_be_a64_new_lbl(".Latfl_", tail(lloop_r));
    let lfail = head(lfail_r);
    let ldone_r = xa_be_a64_new_lbl(".Latdn_", tail(lfail_r));
    let ldone = head(ldone_r);
    let s0 = {
    let __th_1 = tail(ldone_r);
    let __th_2 = xa_be_a64_emit(vec![sym("stp-pre"), t2, t3, 31, -2], __th_1);
    let __th_3 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_2);
    xa_be_a64_emit_store_off(sym("x"), t1, 29, tmp1, 17, __th_3)
};
    let s1 = (if (mty == "f32") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_load_op_fpr_typed(op_val, "f32", 30, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("fmov-xs"), t0, 30], __th_2)
} } else { (if (mty == "f64") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_load_op_fpr(op_val, 30, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("fmov-xd"), t0, 30], __th_2)
} } else { xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, s0) }) });
    let s1b = (if (mty == "b1") { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-i"), t0, 0], __th_1);
    xa_be_a64_emit(vec![sym("cset"), t0, "ne"], __th_2)
} } else { s1 });
    let s2 = (if al_truthy(is_cas) { {
    let st_o = (if (mty == "f32") { {
    let __th_1 = s1b;
    let __th_2 = xa_be_a64_load_op_fpr_typed(op_old, "f32", 30, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("fmov-xs"), t1, 30], __th_2)
} } else { (if (mty == "f64") { {
    let __th_1 = s1b;
    let __th_2 = xa_be_a64_load_op_fpr(op_old, 30, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("fmov-xd"), t1, 30], __th_2)
} } else { xa_be_a64_load_op_gpr(op_old, t1, loc_map, vmap, fr, None, data_map, s1b) }) });
    if (mty == "b1") {
        let __th_1 = st_o;
        let __th_2 = xa_be_a64_emit(vec![sym("cmp-i"), t1, 0], __th_1);
        xa_be_a64_emit(vec![sym("cset"), t1, "ne"], __th_2)
    } else if (mty == "i8") {
        xa_be_a64_emit(vec![sym("and-bm"), t1, t1, 0, 7], st_o)
    } else if (mty == "i16") {
        xa_be_a64_emit(vec![sym("and-bm"), t1, t1, 0, 15], st_o)
    } else if ((mty == "i32") || (mty == "f32")) {
        xa_be_a64_emit(vec![sym("and-bm"), t1, t1, 0, 31], st_o)
    } else {
        st_o
    }
} } else { s1b });
    let s3 = {
    let __th_1 = s2;
    let __th_2 = xa_be_a64_emit_addr_add(t2, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("lbl"), lloop], __th_2);
    xa_be_a64_emit(vec![ldaxr_op, 16, t2], __th_3)
};
    let s4 = (if al_truthy(is_cas) { {
    let __th_1 = s3;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-r"), 16, t1], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("bcond"), "ne", lfail], __th_2);
    xa_be_a64_emit(vec![sym("mov-rr"), 17, t0], __th_3)
} } else { (if al_truthy(is_xadd) { xa_be_a64_emit(vec![sym("add-r"), 17, 16, t0], s3) } else { xa_be_a64_emit(vec![sym("mov-rr"), 17, t0], s3) }) });
    let s5 = {
    let __th_1 = s4;
    let __th_2 = xa_be_a64_emit(vec![stlxr_op, t3, 17, t2], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), t3, 0], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "ne", lloop], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("movz"), 17, 1, 0], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("b"), ldone], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("lbl"), lfail], __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("clrex")], __th_7);
    let __th_9 = xa_be_a64_emit(vec![sym("movz"), 17, 0, 0], __th_8);
    let __th_10 = xa_be_a64_emit(vec![sym("lbl"), ldone], __th_9);
    let __th_11 = xa_be_a64_emit(vec![sym("dmb-ish")], __th_10);
    let __th_12 = xa_be_a64_emit(vec![sym("ldp-post"), t2, t3, 31, 2], __th_11);
    let __th_13 = xa_be_a64_emit(vec![sym("mov-rr"), t0, 16], __th_12);
    let __th_14 = xa_be_a64_emit(vec![sym("mov-rr"), t1, 17], __th_13);
    let __th_15 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp3, 17, __th_14);
    let __th_16 = xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_15);
    let __th_17 = xa_be_a64_emit_store_off(sym("x"), t1, 29, tmp0, 17, __th_16);
    xa_be_a64_emit_load_off(sym("x"), t1, 29, tmp1, 17, __th_17)
};
    let s6 = (if d0_xloc.is_none() { s5 } else { {
    let sr = {
    let __th_1 = s5;
    xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp3, 17, __th_1)
};
    if (mty == "f32") {
        let __th_1 = sr;
        let __th_2 = xa_be_a64_emit(vec![sym("fmov-sx"), 30, 16], __th_1);
        xa_be_a64_store_fpr(d0_xloc, 30, fr, __th_2)
    } else if (mty == "f64") {
        let __th_1 = sr;
        let __th_2 = xa_be_a64_emit(vec![sym("fmov-dx"), 30, 16], __th_1);
        xa_be_a64_store_fpr(d0_xloc, 30, fr, __th_2)
    } else {
        let __th_1 = sr;
        let __th_2 = xa_be_a64_wrap_reg_width(16, mty, (!(mty == "b1")), __th_1);
        xa_be_a64_store_gpr(d0_xloc, 16, __th_2)
    }
} });
    if d1_xloc.is_none() {
        s6
    } else {
        let __th_1 = s6;
        let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp0, 17, __th_1);
        xa_be_a64_store_gpr(d1_xloc, 16, __th_2)
    }
}

/// SIMD: AIR-L `v.*` ops lower to AArch64 AdvSIMD (NEON). Vector operands stay in their allocated V registers;
/// v30/v31 (never allocated) stage spilled operands and results, x16/x17 are the GPR scratch. Every vector is at
/// most 16 bytes (wider ones fail closed in xa-be-a64-v-chk-inst). 4- and 8-byte vectors use the 64-bit
/// arrangement (i64/f64 lanes always 2D) and lanes past a vector's own are don't-care. Forms without a NEON
/// instruction (i64 multiply, most horizontal reductions) keep the lane-by-lane emulation on [x29+tmp0..tmp2].
/// Decode an AIR `(vec elem lanes)` type into `(elem-type lanes elem-bytes total-bytes)`.
pub fn xa_be_a64_vec_info(vty: Val) -> Val {
    if (pairp(vty) && al_eq(head(vty), sym("vec"))) {
        let ety = (nth(1, vty)).to_string();
        let lanes = nth(2, vty);
        let eb = xa_air_scalar_type_bytes(ety);
        vec![ety, lanes, eb, al_wrap((lanes * eb))]
    } else {
        vec!["f64", 2, 8, 16]
    }
}

/// NEON arrangement of an AIR vector type: the Q form for vectors over 8 bytes, the 64-bit form otherwise (i64/f64
/// lanes are always 2D, whose second lane a narrower vector ignores).
pub fn xa_be_a64_v_arr_of(vty: Val) -> Val {
    let vi = xa_be_a64_vec_info(vty);
    let eb = nth(2, vi);
    let q = (nth(3, vi) > 8);
    if (eb == 1) {
        if al_truthy(q) {
            sym("b16")
        } else {
            sym("b8")
        }
    } else if (eb == 2) {
        if al_truthy(q) {
            sym("h8")
        } else {
            sym("h4")
        }
    } else if (eb == 4) {
        if al_truthy(q) {
            sym("s4")
        } else {
            sym("s2")
        }
    } else {
        sym("d2")
    }
}

/// Load/store width kind for a vector's bytes (4 -> S, 8 -> D, else Q: the 4/8/16-byte forms the backends share).
pub fn xa_be_a64_v_mem_wk(vty: Val) -> Val {
    let tb = nth(3, xa_be_a64_vec_info(vty));
    if (tb <= 4) {
        sym("s")
    } else if (tb <= 8) {
        sym("d")
    } else {
        sym("q")
    }
}

/// V register holding a vector operand: its allocated register, else `scratch` after loading it. Returns (reg . st).
pub fn xa_be_a64_v_src(op: Val, scratch: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let r = xa_be_a64_op_fpr_reg(op, loc_map, vmap, fr);
    if (r >= 0) {
        cons(r, st)
    } else {
        cons(scratch, xa_be_a64_load_op_fpr(op, scratch, loc_map, vmap, fr, data_map, st))
    }
}

/// Register a vector result is computed into: its allocated V register, else `scratch` (see xa-be-a64-v-put).
pub fn xa_be_a64_v_dst_reg(d0_xloc: Val, scratch: Val) -> Val {
    let dx = xa_be_a64_op_fpr_id(d0_xloc);
    if (dx >= 0) {
        dx
    } else {
        scratch
    }
}

/// Move a result computed in V register `reg` to its destination unless it already is that register.
pub fn xa_be_a64_v_put(d0_xloc: Val, reg: Val, fr: Val, st: Val) -> Val {
    if (xa_be_a64_op_fpr_id(d0_xloc) == reg) {
        st
    } else {
        xa_be_a64_store_fpr(d0_xloc, reg, fr, st)
    }
}

/// GPR id of an AIR operand when it is a GPR-resident variable, else -1.
pub fn xa_be_a64_op_gpr_reg(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Resolve a `v.load`/`v.store` address: `(base disp nil)` for a GPR base plus an immediate offset, `(base nil off)`
/// for a GPR base and GPR offset, else the sum computed into x16 as `(16 0 nil)`. Returns (form . st).
pub fn xa_be_a64_v_addr(op_base: Val, op_off: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let bg = xa_be_a64_op_gpr_reg(op_base, loc_map, vmap, fr);
    let og = xa_be_a64_op_gpr_reg(op_off, loc_map, vmap, fr);
    if ((bg >= 0) && al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))) {
        cons(vec![bg, xa_air_v_op_arg1(op_off), None], st)
    } else if ((bg >= 0) && (og >= 0)) {
        cons(vec![bg, None, og], st)
    } else {
        cons(vec![16, 0, None], xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, st))
    }
}

/// Lower `v.load` of a 4/8/16-byte vector: one LDR S/D/Q from `[base, #disp]` or `[base, off]` into the result
/// register (or v30 for a spilled result).
pub fn xa_be_a64_emit_v_load(d0_xloc: Val, d0_ty: Val, rem: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let wk = xa_be_a64_v_mem_wk(d0_ty);
    let rd = xa_be_a64_v_dst_reg(d0_xloc, 30);
    let pa = xa_be_a64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, st);
    let ad = head(pa);
    xa_be_a64_v_put(d0_xloc, rd, fr, (if (nth(2, ad)).is_none() { xa_be_a64_emit_load_off(wk, rd, nth(0, ad), nth(1, ad), 17, tail(pa)) } else { xa_be_a64_emit(vec![{
    let __xar_case_k = wk;
    if __xar_case_k == sym("s") {
        sym("ldr-rs")
    } else if __xar_case_k == sym("d") {
        sym("ldr-rd")
    } else {
        sym("ldr-rq")
    }
}, rd, nth(0, ad), nth(2, ad), 0], tail(pa)) }))
}

/// Lower `v.store` of a 4/8/16-byte vector: one STR S/D/Q of the value's V register (or v30 when spilled).
pub fn xa_be_a64_emit_v_store(vty: Val, rem: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let wk = xa_be_a64_v_mem_wk(vty);
    let pv = xa_be_a64_v_src(nth(2, rem), 30, loc_map, vmap, fr, data_map, st);
    let pa = xa_be_a64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, tail(pv));
    let ad = head(pa);
    if (nth(2, ad)).is_none() {
        xa_be_a64_emit_store_off(wk, head(pv), nth(0, ad), nth(1, ad), 17, tail(pa))
    } else {
        xa_be_a64_emit(vec![{
    let __xar_case_k = wk;
    if __xar_case_k == sym("s") {
        sym("str-rs")
    } else if __xar_case_k == sym("d") {
        sym("str-rd")
    } else {
        sym("str-rq")
    }
}, head(pv), nth(0, ad), nth(2, ad), 0], tail(pa))
    }
}

/// Lower `v.broadcast`: MOVI for a zero literal, DUP from the scalar's V register (float lanes) or GPR (integer
/// lanes, truncated to the lane width), staging other sources in v31 (f32 literals narrowed) or x16.
pub fn xa_be_a64_emit_v_broadcast(d0_xloc: Val, d0_ty: Val, src_op: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let ety = nth(0, xa_be_a64_vec_info(d0_ty));
    let arr = xa_be_a64_v_arr_of(d0_ty);
    let tag = xa_air_v_op_tag(src_op);
    let zero_p = ((al_eq(tag, sym("imm-i")) && (xa_air_v_op_arg1(src_op) == 0)) || (al_eq(tag, sym("imm-f")) && (xa_air_v_op_arg1(src_op) == "0.0")));
    let rd = xa_be_a64_v_dst_reg(d0_xloc, 30);
    xa_be_a64_v_put(d0_xloc, rd, fr, (if al_truthy(zero_p) { xa_be_a64_emit(vec![sym("v-movi0"), rd], st) } else { (if ((ety == "f64") || (ety == "f32")) { {
    let sx = xa_be_a64_op_fpr_reg(src_op, loc_map, vmap, fr);
    let rs = (if (sx >= 0) { sx } else { 31 });
    let s0 = (if (sx >= 0) { st } else { xa_be_a64_load_op_fpr_typed(src_op, ety, 31, loc_map, vmap, fr, data_map, st) });
    xa_be_a64_emit(vec![sym("v-dup-elt"), arr, rd, rs, 0], s0)
} } else { {
    let sg = xa_be_a64_op_gpr_reg(src_op, loc_map, vmap, fr);
    let rs = (if (sg >= 0) { sg } else { 16 });
    let s0 = (if (sg >= 0) { st } else { xa_be_a64_load_op_gpr(src_op, 16, loc_map, vmap, fr, None, data_map, st) });
    xa_be_a64_emit(vec![sym("v-dup-gpr"), arr, rd, rs], s0)
} }) }))
}

/// Emit the scalar emulation of one i64 lane of `v.mul` / `v.fma` (a*b, or a*b + c, wrapping) in `tmp0..tmp2`.
pub fn xa_be_a64_simd_lane_step(opstr: Val, off: Val, tmp0: Val, tmp1: Val, tmp2: Val, t0: Val, st: Val) -> Val {
    let d_a = al_wrap((tmp0 + off));
    let s1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 29, d_a, 17, __th_1);
    let __th_3 = xa_be_a64_emit_load_off(sym("x"), t0, 29, al_wrap((tmp1 + off)), 17, __th_2);
    xa_be_a64_emit(vec![sym("mul"), 16, 16, t0], __th_3)
};
    let s2 = (if (opstr == "v.fma") { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit_load_off(sym("x"), t0, 29, al_wrap((tmp2 + off)), 17, __th_1);
    xa_be_a64_emit(vec![sym("add-r"), 16, 16, t0], __th_2)
} } else { s1 });
    xa_be_a64_emit_store_off(sym("x"), 16, 29, d_a, 17, s2)
}

/// Unroll the i64 lane emulation across lanes `0..lanes-1`.
pub fn xa_be_a64_simd_lane_loop(opstr: Val, idx: Val, lanes: Val, tmp0: Val, tmp1: Val, tmp2: Val, t0: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        xa_be_a64_simd_lane_loop(opstr, al_wrap((idx + 1)), lanes, tmp0, tmp1, tmp2, t0, xa_be_a64_simd_lane_step(opstr, al_wrap((idx * 8)), tmp0, tmp1, tmp2, t0, st))
    }
}

/// Lower `v.mul` / `v.fma` on i64 lanes, which NEON lacks: operands staged in `tmp0..tmp2`, lanes multiplied (and
/// accumulated) in x16 and a saved GPR temp, the result reloaded from `tmp0`. Raises for any other element type.
pub fn xa_be_a64_emit_v_lane_op(opstr: Val, d0_xloc: Val, vty: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_a64_vec_info(vty);
    let chk = (if (nth(0, vi) == "i64") { true } else { panic!("{}", concat("xa_be_a64: no lane emulation for ", opstr, " on ", nth(0, vi))) });
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let tmp1 = xa_be_a64_fr_tmp1(fr);
    let tmp2 = xa_be_a64_fr_tmp2(fr);
    let tmp3 = xa_be_a64_fr_tmp3(fr);
    let t0 = xa_be_a64_pick_gpr_temp(None);
    let s0 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_fpr(op_a, 30, loc_map, vmap, fr, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp0, 17, __th_2);
    let __th_4 = xa_be_a64_load_op_fpr(op_b, 30, loc_map, vmap, fr, data_map, __th_3);
    xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp1, 17, __th_4)
};
    let s1 = (if op_c.is_none() { s0 } else { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_load_op_fpr(op_c, 30, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp2, 17, __th_2)
} });
    let s2 = {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp3, 17, __th_1);
    let __th_3 = xa_be_a64_simd_lane_loop(opstr, 0, nth(1, vi), tmp0, tmp1, tmp2, t0, __th_2);
    xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp3, 17, __th_3)
};
    let dx = xa_be_a64_op_fpr_id(d0_xloc);
    if (dx >= 0) {
        xa_be_a64_emit_load_off(sym("q"), dx, 29, tmp0, 17, s2)
    } else {
        xa_be_a64_mov_xloc(d0_xloc, cons(sym("mem-simd"), tmp0), fr, s2)
    }
}

/// Fails closed (raises) when a `v.*` instruction's result or any operand (variable or `imm-type`) is a vector wider
/// than 128 bits: the AArch64 lowering stages vectors through 16-byte temps. Returns t otherwise.
pub fn xa_be_a64_v_chk_inst(opstr: Val, args: Val, d0_ty: Val, valtbl: Val) -> Val {
    if (al_truthy(xa_be_a64_v_wide_ty_p(d0_ty)) || al_truthy(xa_be_a64_v_wide_ops_p(args, valtbl))) {
        panic!("{}", concat("xa_be_a64: ", concat(opstr, " of a vector wider than 128 bits is x86-64 AVX only")));
    } else {
        true
    }
}

/// Whether an AIR type is a vector wider than 16 bytes.
pub fn xa_be_a64_v_wide_ty_p(ty: Val) -> Val {
    (pairp(ty) && (al_eq(head(ty), sym("vec")) && (nth(3, xa_be_a64_vec_info(ty)) > 16)))
}

/// Whether any operand is a vector wider than 16 bytes (an `imm-type` payload or a variable's declared type).
pub fn xa_be_a64_v_wide_ops_p(ops: Val, valtbl: Val) -> Val {
    if (!pairp(ops)) {
        None
    } else if al_truthy({
    let op = head(ops);
    (if pairp(op) { al_or((if al_eq(xa_air_v_op_tag(op), sym("imm-type")) { xa_be_a64_v_wide_ty_p(xa_air_v_op_arg1(op)) } else { None }), || (if al_eq(xa_air_v_op_tag(op), sym("var")) { xa_be_a64_v_wide_ty_p(xa_air_v_op_type(op, valtbl)) } else { None })) } else { None })
}) {
        true
    } else {
        xa_be_a64_v_wide_ops_p(tail(ops), valtbl)
    }
}

/// NEON mnemonic for a lane-wise `v.add`/`v.mul`/`v.cmpeq`/`v.fma`/`v.or` on element type `ety`, or nil where
/// NEON has no instruction (64-bit integer multiply), which keeps the lane emulation.
pub fn xa_be_a64_v_neon_mn(opstr: Val, ety: Val) -> Val {
    let fl = ((ety == "f64") || (ety == "f32"));
    if (opstr == "v.add") {
        if al_truthy(fl) {
            sym("v-fadd")
        } else {
            sym("v-add")
        }
    } else if (opstr == "v.mul") {
        if al_truthy(fl) {
            sym("v-fmul")
        } else if (ety == "i64") {
            None
        } else {
            sym("v-mul")
        }
    } else if (opstr == "v.cmpeq") {
        if al_truthy(fl) {
            sym("v-fcmeq")
        } else {
            sym("v-cmeq")
        }
    } else if (opstr == "v.fma") {
        if al_truthy(fl) {
            sym("v-fmla")
        } else if (ety == "i64") {
            None
        } else {
            sym("v-mla")
        }
    } else if (opstr == "v.or") {
        sym("v-orr")
    } else {
        None
    }
}

/// Arrangement operand of a lane-wise NEON op: bytes (b8/b16) for the bitwise ORR, else the vector's lanes.
pub fn xa_be_a64_v_op_arr(opstr: Val, vty: Val) -> Val {
    if (opstr == "v.or") {
        if (nth(3, xa_be_a64_vec_info(vty)) > 8) {
            sym("b16")
        } else {
            sym("b8")
        }
    } else {
        xa_be_a64_v_arr_of(vty)
    }
}

/// Lower `v.add`/`v.mul`/`v.cmpeq`/`v.or` as one NEON instruction vD = vA op vB (float lanes keep the a op b order,
/// so NaN-payload selection matches the scalar FADD/FMUL path); spilled operands stage in v30/v31.
pub fn xa_be_a64_emit_v_neon_bin(mn: Val, arr: Val, d0_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let pa = xa_be_a64_v_src(op_a, 30, loc_map, vmap, fr, data_map, st);
    let pb = xa_be_a64_v_src(op_b, 31, loc_map, vmap, fr, data_map, tail(pa));
    let rd = xa_be_a64_v_dst_reg(d0_xloc, 30);
    xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit(vec![mn, arr, rd, head(pa), head(pb)], tail(pb)))
}

/// Lower `v.fma` (a*b + c: FMLA single-rounding for float lanes, MLA wrapping for integer lanes) accumulating into
/// c's value: in place when the result shares c's register, else in the result register when it aliases neither
/// multiplicand, else in v31. A spilled multiplicand loads into v30; when both are spilled the second borrows a
/// caller-saved V register saved below sp.
pub fn xa_be_a64_emit_v_neon_fma(mn: Val, arr: Val, d0_xloc: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dx = xa_be_a64_op_fpr_id(d0_xloc);
    let ax = xa_be_a64_op_fpr_reg(op_a, loc_map, vmap, fr);
    let bx = xa_be_a64_op_fpr_reg(op_b, loc_map, vmap, fr);
    let cx = xa_be_a64_op_fpr_reg(op_c, loc_map, vmap, fr);
    let acc = (if ((dx >= 0) && ((dx == cx) || ((!(dx == ax)) && (!(dx == bx))))) { dx } else { 31 });
    let s0 = (if (cx == acc) { st } else { (if (cx >= 0) { xa_be_a64_emit(vec![sym("v-mov"), acc, cx], st) } else { xa_be_a64_load_op_fpr(op_c, acc, loc_map, vmap, fr, data_map, st) }) });
    let ra = (if (ax >= 0) { ax } else { 30 });
    let s1 = (if (ax >= 0) { s0 } else { xa_be_a64_load_op_fpr(op_a, 30, loc_map, vmap, fr, data_map, s0) });
    let same_ab = ((ax < 0) && ((bx < 0) && (op_a == op_b)));
    let borrow = ((ax < 0) && ((bx < 0) && (!al_truthy(same_ab))));
    let tf = (if al_truthy(borrow) { xa_be_a64_pick_fpr_temp(vec![cx, dx, acc, 30, 31]) } else { -1 });
    let rb = (if (bx >= 0) { bx } else { (if (ax < 0) { (if al_truthy(same_ab) { 30 } else { tf }) } else { 30 }) });
    let s2 = (if ((bx >= 0) || al_truthy(same_ab)) { s1 } else { (if al_truthy(borrow) { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("str-q"), tf, 31, 0], __th_2);
    xa_be_a64_load_op_fpr(op_b, tf, loc_map, vmap, fr, data_map, __th_3)
} } else { xa_be_a64_load_op_fpr(op_b, 30, loc_map, vmap, fr, data_map, s1) }) });
    let s3 = xa_be_a64_emit(vec![mn, arr, acc, ra, rb], s2);
    let s4 = (if al_truthy(borrow) { {
    let __th_1 = s3;
    let __th_2 = xa_be_a64_emit(vec![sym("ldr-q"), tf, 31, 0], __th_1);
    xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_2)
} } else { s3 });
    xa_be_a64_v_put(d0_xloc, acc, fr, s4)
}

/// Lower `v.widen` of the low lanes: f32 -> f64 exactly with FCVTL, i32 -> i64 sign-extended with SXTL.
pub fn xa_be_a64_emit_v_widen(d0_xloc: Val, d0_ty: Val, src_op: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let fl = (nth(0, xa_be_a64_vec_info(d0_ty)) == "f64");
    let ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st);
    let rd = xa_be_a64_v_dst_reg(d0_xloc, 30);
    xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit(vec![(if al_truthy(fl) { sym("v-fcvtl") } else { sym("v-sxtl") }), rd, head(ps)], tail(ps)))
}

/// Lower `v.extract` of lane k (scalar) or of the k-th 4/8/16-byte part (vector): from a V register by SMOV/UMOV
/// (integer lanes sign-extended like the scalar loads) or a scalar DUP / register copy; from a spill slot by one load.
pub fn xa_be_a64_emit_v_extract(d0_xloc: Val, d0_ty: Val, src_op: Val, k: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let sty = xa_air_v_op_type(src_op, valtbl);
    let svi = xa_be_a64_vec_info(sty);
    let ety = nth(0, svi);
    let eb = nth(2, svi);
    let vec_p = (pairp(d0_ty) && al_eq(head(d0_ty), sym("vec")));
    let db = (if al_truthy(vec_p) { nth(3, xa_be_a64_vec_info(d0_ty)) } else { eb });
    let fp_p = (if al_truthy(vec_p) { vec_p } else { ((ety == "f64") || (ety == "f32")) });
    let chk = (if ((!al_truthy(fp_p)) || (db == 4) || (db == 8) || (db == 16)) { true } else { panic!("{}", concat("xa_be_a64: v.extract of a ", concat(db.to_string(), "-byte part is unsupported"))) });
    let sx = xa_be_a64_op_fpr_reg(src_op, loc_map, vmap, fr);
    let sxl = (if al_eq(xa_air_v_op_tag(src_op), sym("var")) { xa_be_a64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr) } else { None });
    let moff = (if ((sx < 0) && pairp(sxl) && (al_eq(head(sxl), sym("mem-simd")) || al_eq(head(sxl), sym("mem-16tmp")))) { tail(sxl) } else { None });
    if ((!moff.is_none()) && al_truthy(fp_p)) {
        let rd = xa_be_a64_v_dst_reg(d0_xloc, 30);
        xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit_load_off((if (db == 16) { sym("q") } else { (if (db == 8) { sym("d") } else { sym("s") }) }), rd, 29, al_wrap((moff + al_wrap((k * db)))), 17, st))
    } else if (!moff.is_none()) {
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let rd = (if (dg >= 0) { dg } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_load_off((if (eb == 1) { sym("sb") } else { (if (eb == 2) { sym("sh") } else { (if (eb == 4) { sym("sw") } else { sym("x") }) }) }), rd, 29, al_wrap((moff + al_wrap((k * eb)))), 17, __th_1);
        xa_be_a64_store_gpr(d0_xloc, rd, __th_2)
    } else if al_truthy(fp_p) {
        let ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st);
        let rs = head(ps);
        let rd = xa_be_a64_v_dst_reg(d0_xloc, 31);
        xa_be_a64_v_put(d0_xloc, rd, fr, (if (db == 16) { (if (rd == rs) { tail(ps) } else { xa_be_a64_emit(vec![sym("v-mov"), rd, rs], tail(ps)) }) } else { (if (db == 8) { xa_be_a64_emit(vec![sym("v-dup-d"), rd, rs, k], tail(ps)) } else { xa_be_a64_emit(vec![sym("v-dup-s"), rd, rs, k], tail(ps)) }) }))
    } else {
        let ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st);
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let rd = (if (dg >= 0) { dg } else { 16 });
        let mn = (if (eb == 1) { sym("v-smov-b") } else { (if (eb == 2) { sym("v-smov-h") } else { (if (eb == 4) { sym("v-smov-s") } else { sym("v-umov-d") }) }) });
        let __th_1 = tail(ps);
        let __th_2 = xa_be_a64_emit(vec![mn, rd, head(ps), k], __th_1);
        xa_be_a64_store_gpr(d0_xloc, rd, __th_2)
    }
}

/// Fold movemask bits in v31: each step merges adjacent s-byte lanes (each holding s/eb mask bits in its low bits)
/// into 2s-byte lanes with USRA by 8s - s/eb, until each 64-bit lane holds its lanes' bits in its low byte.
pub fn xa_be_a64_v_mask_fold_loop(s: Val, eb: Val, q: Val, st: Val) -> Val {
    if (s >= 8) {
        st
    } else {
        let s2 = al_wrap((s * 2));
        let arr = (if (s2 == 8) { sym("d2") } else { (if (s2 == 4) { (if al_truthy(q) { sym("s4") } else { sym("s2") }) } else { (if al_truthy(q) { sym("h8") } else { sym("h4") }) }) });
        xa_be_a64_v_mask_fold_loop(s2, eb, q, xa_be_a64_emit(vec![sym("v-usra"), arr, 31, 31, al_wrap((al_wrap((8 * s)) - al_div(s, eb)))], st))
    }
}

/// Lower `v.movemask` (lane sign bits packed into the low bits of a GPR): USHR isolates each sign bit, USRA folds
/// lane pairs, then the low bytes of the two 64-bit halves are joined (masked to the vector's lane count).
pub fn xa_be_a64_emit_v_movemask(d0_xloc: Val, src_op: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vty = xa_air_v_op_type(src_op, valtbl);
    let vi = xa_be_a64_vec_info(vty);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let q = (nth(3, vi) > 8);
    let half = al_div(8, eb);
    let all = (if al_truthy(q) { al_wrap((2 * half)) } else { half });
    let ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st);
    let dg = xa_be_a64_op_gpr_id(d0_xloc);
    let rd = (if (dg >= 0) { dg } else { 16 });
    let s0 = {
    let __th_1 = tail(ps);
    let __th_2 = xa_be_a64_emit(vec![sym("v-ushr"), xa_be_a64_v_arr_of(vty), 31, head(ps), al_wrap((al_wrap((8 * eb)) - 1))], __th_1);
    let __th_3 = xa_be_a64_v_mask_fold_loop(eb, eb, q, __th_2);
    xa_be_a64_emit(vec![sym("v-umov-b"), rd, 31, 0], __th_3)
};
    let s1 = (if al_truthy(q) { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("v-umov-b"), 17, 31, 8], __th_1);
    xa_be_a64_emit(vec![sym("add-r-lsl"), rd, rd, 17, half], __th_2)
} } else { s0 });
    let s2 = (if (lanes < all) { xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), rd, rd, al_wrap((al_wrap((1 << (lanes & 63))) - 1)), 17, s1) } else { s1 });
    xa_be_a64_store_gpr(d0_xloc, rd, s2)
}

/// Lower `v.reduce` with an across-lanes NEON form where it computes the lane fold's exact value: integer add
/// (ADDV; ADDP for i64x2) and signed min/max (SMINV/SMAXV), sign-extended by SMOV; f64x2 add (FADDP); f32x4 add in
/// f64 (FCVTL halves, sequential lane order, one final rounding). Returns nil for every other form.
pub fn xa_be_a64_emit_v_neon_reduce(d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let a0 = head(args);
    let has_rop = (pairp(args) && al_eq(xa_air_v_op_tag(a0), sym("imm-sym")));
    let rop = (if al_truthy(has_rop) { string_downcase(xa_air_v_op_arg1(a0)) } else { "add" });
    let rem = (if al_truthy(has_rop) { tail(args) } else { args });
    let has_ty = (pairp(rem) && al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")));
    let src_op = (if al_truthy(has_ty) { nth(1, rem) } else { head(rem) });
    let vty = xa_air_v_op_type(src_op, valtbl);
    let vi = xa_be_a64_vec_info(vty);
    let ety = nth(0, vi);
    let eb = nth(2, vi);
    let tb = nth(3, vi);
    let int_p = (!((ety == "f64") || (ety == "f32")));
    let across = (if al_truthy(int_p) { ((eb < 8) && ((tb == 16) || ((tb == 8) && (eb < 4)))) } else { None });
    let kind = (if (al_truthy(across) && (rop == "add")) { sym("v-addv") } else { (if (al_truthy(across) && (rop == "min")) { sym("v-sminv") } else { (if (al_truthy(across) && (rop == "max")) { sym("v-smaxv") } else { (if ((ety == "i64") && (tb == 16) && (rop == "add")) { sym("i64-add") } else { (if ((ety == "f64") && (tb == 16) && (rop == "add")) { sym("f64-add") } else { (if ((ety == "f32") && (tb == 16) && (rop == "add")) { sym("f32-add") } else { None }) }) }) }) }) });
    if kind.is_none() {
        None
    } else {
        let ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st);
        let rs = head(ps);
        let s0 = tail(ps);
        if (al_eq(kind, sym("v-addv")) || al_eq(kind, sym("v-sminv")) || al_eq(kind, sym("v-smaxv")) || al_eq(kind, sym("i64-add"))) {
            let dg = xa_be_a64_op_gpr_id(d0_xloc);
            let rd = (if (dg >= 0) { dg } else { 16 });
            let s1 = (if al_eq(kind, sym("i64-add")) { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("v-addp-d"), 31, rs], __th_1);
    xa_be_a64_emit(vec![sym("v-umov-d"), rd, 31, 0], __th_2)
} } else { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![kind, xa_be_a64_v_arr_of(vty), 31, rs], __th_1);
    xa_be_a64_emit(vec![(if (eb == 1) { sym("v-smov-b") } else { (if (eb == 2) { sym("v-smov-h") } else { sym("v-smov-s") }) }), rd, 31, 0], __th_2)
} });
            xa_be_a64_store_gpr(d0_xloc, rd, s1)
        } else if al_eq(kind, sym("f64-add")) {
            let rd = xa_be_a64_v_dst_reg(d0_xloc, 31);
            xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit(vec![sym("v-faddp-d"), rd, rs], s0))
        } else {
            let rd = xa_be_a64_v_dst_reg(d0_xloc, 31);
            xa_be_a64_v_put(d0_xloc, rd, fr, {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("v-fcvtl"), 31, rs], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("v-faddp-d"), 31, 31], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("v-fcvtl2"), 30, rs], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("fadd-d"), 31, 31, 30], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("v-dup-d"), 30, 30, 1], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("fadd-d"), 31, 31, 30], __th_6);
    xa_be_a64_emit(vec![sym("fcvt-sd"), rd, 31], __th_7)
})
        }
    }
}

/// Emit one horizontal float reduction step (add, mul, or NaN-propagating min/max) on FPR accumulators.
pub fn xa_be_a64_simd_red_float_step(rop: Val, ety: Val, d_x: Val, tf: Val, st: Val) -> Val {
    let f32_p = (ety == "f32");
    let s0 = (if al_truthy(f32_p) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_load_off(sym("s"), 31, 29, d_x, 17, __th_1);
    xa_be_a64_emit(vec![sym("fcvt-ds"), 31, 31], __th_2)
} } else { xa_be_a64_emit_load_off(sym("d"), 31, 29, d_x, 17, st) });
    if (rop == "mul") {
        xa_be_a64_emit(vec![sym("fmul-d"), tf, tf, 31], s0)
    } else if ((rop == "min") || (rop == "max")) {
        let lsk_r = xa_be_a64_new_lbl(".Lvrfs_", s0);
        let lsk = head(lsk_r);
        let lcp_r = xa_be_a64_new_lbl(".Lvrfc_", tail(lsk_r));
        let lcp = head(lcp_r);
        let cc = (if (rop == "min") { "le" } else { "ge" });
        let __th_1 = tail(lcp_r);
        let __th_2 = xa_be_a64_emit(vec![sym("fcmp-d"), tf, tf], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("bcond"), "vs", lsk], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("fcmp-d"), 31, 31], __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("bcond"), "vs", lcp], __th_4);
        let __th_6 = xa_be_a64_emit(vec![sym("fcmp-d"), tf, 31], __th_5);
        let __th_7 = xa_be_a64_emit(vec![sym("bcond"), cc, lsk], __th_6);
        let __th_8 = xa_be_a64_emit(vec![sym("lbl"), lcp], __th_7);
        let __th_9 = xa_be_a64_emit(vec![sym("fmov-dd"), tf, 31], __th_8);
        xa_be_a64_emit(vec![sym("lbl"), lsk], __th_9)
    } else {
        xa_be_a64_emit(vec![sym("fadd-d"), tf, tf, 31], s0)
    }
}

/// Unroll horizontal floating-point vector reduction across lanes `1..lanes-1`.
pub fn xa_be_a64_simd_red_float_loop(rop: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, tf: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        xa_be_a64_simd_red_float_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tf, xa_be_a64_simd_red_float_step(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tf, st))
    }
}

/// Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes `1..lanes-1`.
pub fn xa_be_a64_simd_red_int_loop(rop: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, r_acc: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        let d_x = al_wrap((tmp0 + al_wrap((idx * eb))));
        let signed_p = ((rop == "min") || (rop == "max"));
        let wk = (if (ety == "i8") { (if al_truthy(signed_p) { sym("sb") } else { sym("b") }) } else { (if (ety == "i16") { (if al_truthy(signed_p) { sym("sh") } else { sym("h") }) } else { (if (ety == "i32") { (if al_truthy(signed_p) { sym("sw") } else { sym("w") }) } else { sym("x") }) }) });
        let s1 = xa_be_a64_emit_load_off(wk, 16, 29, d_x, 17, st);
        let s2 = (if (rop == "mul") { xa_be_a64_emit(vec![sym("mul"), r_acc, r_acc, 16], s1) } else { (if (rop == "and") { xa_be_a64_emit(vec![sym("and-r"), r_acc, r_acc, 16], s1) } else { (if (rop == "or") { xa_be_a64_emit(vec![sym("orr-r"), r_acc, r_acc, 16], s1) } else { (if (rop == "xor") { xa_be_a64_emit(vec![sym("eor-r"), r_acc, r_acc, 16], s1) } else { (if (rop == "min") { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-r"), 16, r_acc], __th_1);
    xa_be_a64_emit(vec![sym("csel"), r_acc, 16, r_acc, "lt"], __th_2)
} } else { (if (rop == "max") { {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![sym("cmp-r"), 16, r_acc], __th_1);
    xa_be_a64_emit(vec![sym("csel"), r_acc, 16, r_acc, "gt"], __th_2)
} } else { xa_be_a64_emit(vec![sym("add-r"), r_acc, r_acc, 16], s1) }) }) }) }) }) });
        xa_be_a64_simd_red_int_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, r_acc, s2)
    }
}

/// Lower `v.reduce` by spilling the vector to `tmp0` and folding all lanes into a scalar GPR or FPR.
pub fn xa_be_a64_emit_v_reduce(d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let a0 = head(args);
    let has_rop = (pairp(args) && al_eq(xa_air_v_op_tag(a0), sym("imm-sym")));
    let rop = (if al_truthy(has_rop) { string_downcase(xa_air_v_op_arg1(a0)) } else { "add" });
    let rem = (if al_truthy(has_rop) { tail(args) } else { args });
    let has_ty = (pairp(rem) && al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")));
    let src_op = (if al_truthy(has_ty) { nth(1, rem) } else { head(rem) });
    let vty = xa_air_v_op_type(src_op, valtbl);
    let vi = xa_be_a64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let is_fl = ((ety == "f64") || (ety == "f32"));
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let tmp1 = xa_be_a64_fr_tmp1(fr);
    if al_truthy(is_fl) {
        let dx = xa_be_a64_op_fpr_id(d0_xloc);
        let tf = (if (dx >= 0) { dx } else { 30 });
        let s0 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_fpr(src_op, 30, loc_map, vmap, fr, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp0, 17, __th_2);
    xa_be_a64_emit_load_off((if (ety == "f32") { sym("s") } else { sym("d") }), tf, 29, tmp0, 17, __th_3)
};
        let s1 = (if (ety == "f32") { xa_be_a64_emit(vec![sym("fcvt-ds"), tf, tf], s0) } else { s0 });
        let s2 = xa_be_a64_simd_red_float_loop(rop, ety, 1, lanes, eb, tmp0, tf, s1);
        let s3 = (if (ety == "f32") { xa_be_a64_emit(vec![sym("fcvt-sd"), tf, tf], s2) } else { s2 });
        xa_be_a64_store_fpr(d0_xloc, tf, fr, s3)
    } else {
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { xa_be_a64_pick_gpr_temp(None) });
        let signed_p = ((rop == "min") || (rop == "max"));
        let wk = (if (ety == "i8") { (if al_truthy(signed_p) { sym("sb") } else { sym("b") }) } else { (if (ety == "i16") { (if al_truthy(signed_p) { sym("sh") } else { sym("h") }) } else { (if (ety == "i32") { (if al_truthy(signed_p) { sym("sw") } else { sym("w") }) } else { sym("x") }) }) });
        let s0 = (if (dg < 0) { xa_be_a64_emit_store_off(sym("x"), r_d, 29, tmp1, 17, st) } else { st });
        let s1 = {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_load_op_fpr(src_op, 30, loc_map, vmap, fr, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp0, 17, __th_2);
    xa_be_a64_emit_load_off(wk, r_d, 29, tmp0, 17, __th_3)
};
        let s2 = xa_be_a64_simd_red_int_loop(rop, ety, 1, lanes, eb, tmp0, r_d, s1);
        let s3 = xa_be_a64_wrap_reg_width(r_d, ety, true, s2);
        let s4 = xa_be_a64_store_gpr(d0_xloc, r_d, s3);
        if (dg < 0) {
            xa_be_a64_emit_load_off(sym("x"), r_d, 29, tmp1, 17, s4)
        } else {
            s4
        }
    }
}

/// Linux AArch64 (asm-generic/unistd.h) syscall table
pub fn xa_be_a64_sys_num(sname: Val) -> Val {
    if (sname == "getcwd") {
        17
    } else if (sname == "dup") {
        23
    } else if (sname == "dup3") {
        24
    } else if (sname == "fcntl") {
        25
    } else if (sname == "ioctl") {
        29
    } else if (sname == "flock") {
        32
    } else if (sname == "mkdirat") {
        34
    } else if (sname == "unlinkat") {
        35
    } else if (sname == "renameat") {
        38
    } else if (sname == "ftruncate") {
        46
    } else if (sname == "chdir") {
        49
    } else if (sname == "fchmod") {
        52
    } else if (sname == "fchmodat") {
        53
    } else if (sname == "openat") {
        56
    } else if (sname == "close") {
        57
    } else if (sname == "pipe2") {
        59
    } else if (sname == "getdents64") {
        61
    } else if (sname == "lseek") {
        62
    } else if (sname == "read") {
        63
    } else if (sname == "write") {
        64
    } else if (sname == "readv") {
        65
    } else if (sname == "writev") {
        66
    } else if (sname == "pread64") {
        67
    } else if (sname == "pwrite64") {
        68
    } else if (sname == "ppoll") {
        73
    } else if (sname == "readlinkat") {
        78
    } else if (sname == "newfstatat") {
        79
    } else if (sname == "fstat") {
        80
    } else if (sname == "fsync") {
        82
    } else if (sname == "fdatasync") {
        83
    } else if (sname == "exit") {
        93
    } else if (sname == "exit_group") {
        94
    } else if (sname == "futex") {
        98
    } else if (sname == "nanosleep") {
        101
    } else if (sname == "clock_gettime") {
        113
    } else if (sname == "sched_yield") {
        124
    } else if (sname == "kill") {
        129
    } else if (sname == "rt_sigaction") {
        134
    } else if (sname == "getrlimit") {
        163
    } else if (sname == "umask") {
        166
    } else if (sname == "prctl") {
        167
    } else if (sname == "getpid") {
        172
    } else if (sname == "getppid") {
        173
    } else if (sname == "getuid") {
        174
    } else if (sname == "geteuid") {
        175
    } else if (sname == "getgid") {
        176
    } else if (sname == "getegid") {
        177
    } else if (sname == "gettid") {
        178
    } else if (sname == "socket") {
        198
    } else if (sname == "bind") {
        200
    } else if (sname == "listen") {
        201
    } else if (sname == "accept") {
        202
    } else if (sname == "connect") {
        203
    } else if (sname == "sendto") {
        206
    } else if (sname == "recvfrom") {
        207
    } else if (sname == "setsockopt") {
        208
    } else if (sname == "getsockopt") {
        209
    } else if (sname == "shutdown") {
        210
    } else if (sname == "brk") {
        214
    } else if (sname == "munmap") {
        215
    } else if (sname == "clone") {
        220
    } else if (sname == "execve") {
        221
    } else if (sname == "mmap") {
        222
    } else if (sname == "mprotect") {
        226
    } else if (sname == "accept4") {
        242
    } else if (sname == "wait4") {
        260
    } else if (sname == "prlimit64") {
        261
    } else if (sname == "renameat2") {
        276
    } else if (sname == "seccomp") {
        277
    } else if (sname == "getrandom") {
        278
    } else if (sname == "statx") {
        291
    } else if (sname == "close_range") {
        436
    } else {
        None
    }
}

/// Test whether an AIR opcode name is one of the 10 integer comparison ops (`l.eq`..`l.uge`).
pub fn xa_be_a64_cmp_op_p(opstr: Val) -> Val {
    let n = opstr.len();
    if ((n < 4) || (n > 5) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        match al_at(opstr, 2) {
            101 => {
                (opstr == "l.eq")
            }
            110 => {
                (opstr == "l.ne")
            }
            108 => {
                ((opstr == "l.lt") || (opstr == "l.le"))
            }
            103 => {
                ((opstr == "l.gt") || (opstr == "l.ge"))
            }
            117 => {
                ((opstr == "l.ult") || ((opstr == "l.ule") || ((opstr == "l.ugt") || (opstr == "l.uge"))))
            }
            _ => {
                None
            }
        }
    }
}

/// Map an AIR integer comparison opcode to its ARMv8 condition code (`eq/ne/lt/le/gt/ge/cc/ls/hi/cs`).
pub fn xa_be_a64_cmp_op_cc(opstr: Val) -> Val {
    if (opstr == "l.eq") {
        "eq"
    } else if (opstr == "l.ne") {
        "ne"
    } else if (opstr == "l.lt") {
        "lt"
    } else if (opstr == "l.le") {
        "le"
    } else if (opstr == "l.gt") {
        "gt"
    } else if (opstr == "l.ge") {
        "ge"
    } else if (opstr == "l.ult") {
        "cc"
    } else if (opstr == "l.ule") {
        "ls"
    } else if (opstr == "l.ugt") {
        "hi"
    } else {
        "cs"
    }
}

/// Main per-instruction lowering dispatcher
/// Classify a `l.select` arm (`gpr`, `zero` for XZR, `dmem`, `mem`, or `imm`) to choose branchless `csel` vs branch.
pub fn xa_be_a64_sel_arm_kind(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        let xloc = xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr);
        if al_eq(head(xloc), sym("gpr")) {
            cons(sym("gpr"), tail(xloc))
        } else if (al_eq(head(xloc), sym("mem")) && al_truthy(xa_be_a64_off_direct_p(tail(xloc), 8))) {
            cons(sym("dmem"), None)
        } else {
            cons(sym("mem"), None)
        }
    } else if (al_eq(xa_air_v_op_tag(op), sym("imm-i")) && (xa_air_v_op_arg1(op) == 0)) {
        cons(sym("zero"), 31)
    } else {
        cons(sym("imm"), None)
    }
}

/// Emit an unrolled 16B (`ldp`/`stp`), 8B, 4B, 2B, 1B copy sequence for constant `l.memcpy` lengths <= 64 bytes.
pub fn xa_be_a64_emit_memcpy_unroll(off: Val, rem: Val, st: Val) -> Val {
    if (rem <= 0) {
        st
    } else if (rem >= 16) {
        let q = al_div(off, 8);
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("ldp-off"), 16, 17, 1, q], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("stp-off"), 16, 17, 0, q], __th_2);
        xa_be_a64_emit_memcpy_unroll(al_wrap((off + 16)), al_wrap((rem - 16)), __th_3)
    } else if (rem >= 8) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 1, off], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 0, off], __th_2);
        xa_be_a64_emit_memcpy_unroll(al_wrap((off + 8)), al_wrap((rem - 8)), __th_3)
    } else if (rem >= 4) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("ldr-w"), 16, 1, off], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("str-w"), 16, 0, off], __th_2);
        xa_be_a64_emit_memcpy_unroll(al_wrap((off + 4)), al_wrap((rem - 4)), __th_3)
    } else if (rem >= 2) {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("ldr-h"), 16, 1, off], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("str-h"), 16, 0, off], __th_2);
        xa_be_a64_emit_memcpy_unroll(al_wrap((off + 2)), al_wrap((rem - 2)), __th_3)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("ldr-b"), 16, 1, off], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("str-b"), 16, 0, off], __th_2);
        xa_be_a64_emit_memcpy_unroll(al_wrap((off + 1)), al_wrap((rem - 1)), __th_3)
    }
}

/// Main per-instruction AArch64 lowering dispatcher covering all AIR-L ALU, FP, SIMD, memory,
/// atomic, closure, arena, catch, syscall, icache-flush (`dc-cvau`/`ic-ivau`), and call instructions.
pub fn xa_be_a64_lower_inst(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let opstr = (if stringp(op0) { op0 } else { op0.to_string() });
    let c0 = (if (opstr.len() > 0) { al_at(opstr, 0) } else { 0 });
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let fn_lbl_map = al_at(ctx, 0);
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    let ra_res = al_at(ctx, 5);
    let blk_lbl_map = al_at(ctx, 6);
    let bmap = al_at(ctx, 7);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let has_d0 = pairp(dsts);
    let d0 = (if al_truthy(has_d0) { head(dsts) } else { None });
    let d0_ty = (if al_truthy(has_d0) { xa_air_v_dst_type(d0) } else { "val" });
    let d0_xloc = (if al_truthy(has_d0) { xa_be_a64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr) } else { None });
    if (c0 == 99) {
        if ((opstr == "call") || (opstr == "call.u")) {
            let cname = xa_air_v_callee_name(args);
            let flbl = xa_be_a64_fn_lbl(cname, fn_lbl_map);
            let st0 = (if (xa_list_len(dsts) > 1) { xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], st) } else { st });
            let st1 = {
    let __th_1 = st0;
    let __th_2 = xa_be_a64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1);
    xa_be_a64_emit(vec![sym("bl"), flbl], __th_2)
};
            xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, st1)
        } else if (opstr == "call.rt") {
            xa_be_a64_emit_call_rt(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        } else if (opstr == "call.clo") {
            xa_be_a64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        } else {
            panic!("{}", concat("Unsupported AIR-L instruction in xa_be_a64: ", opstr));
        }
    } else if (c0 == 104) {
        if (opstr == "h.const") {
            xa_be_a64_store_const_xloc(d0_xloc, head(args), true, data_map, st)
        } else if (opstr == "h.refine") {
            xa_be_a64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        } else if (opstr == "h.clo.new") {
            xa_be_a64_emit_clo_new(d0_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "h.mv.call") {
            xa_be_a64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        } else if (opstr == "h.arena.enter") {
            xa_be_a64_emit(vec![sym("bl"), "rt_arena_enter"], st)
        } else if (opstr == "h.arena.exit") {
            xa_be_a64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "h.catch.enter") {
            xa_be_a64_emit_catch_enter(args, blk_lbl_map, bmap, st)
        } else if (opstr == "h.catch.exit") {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 28, 208], __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 16, 0], __th_2);
            xa_be_a64_emit(vec![sym("str-x"), 16, 28, 208], __th_3)
        } else {
            panic!("{}", concat("Unsupported AIR-L instruction in xa_be_a64: ", opstr));
        }
    } else if (c0 == 118) {
        if (!(al_truthy(xa_be_a64_v_chk_inst(opstr, args, d0_ty, valtbl)))) {
            st
        } else if (opstr == "v.load") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let rem = (if al_truthy(has_ty) { tail(args) } else { args });
            xa_be_a64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.store") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let rem = (if al_truthy(has_ty) { tail(args) } else { args });
            let vty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { xa_air_v_op_type(nth(2, rem), valtbl) });
            xa_be_a64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
        } else if ((opstr == "v.add") || (opstr == "v.mul") || (opstr == "v.cmpeq") || (opstr == "v.or")) {
            let op_a = nth(0, args);
            let op_b = nth(1, args);
            let vty = xa_air_v_op_type(op_a, valtbl);
            let mn = xa_be_a64_v_neon_mn(opstr, nth(0, xa_be_a64_vec_info(vty)));
            if mn.is_none() {
                xa_be_a64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, None, loc_map, vmap, fr, data_map, st)
            } else {
                xa_be_a64_emit_v_neon_bin(mn, xa_be_a64_v_op_arr(opstr, vty), d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st)
            }
        } else if (opstr == "v.fma") {
            let op_a = nth(0, args);
            let op_b = nth(1, args);
            let op_c = nth(2, args);
            let vty = xa_air_v_op_type(op_a, valtbl);
            let mn = xa_be_a64_v_neon_mn(opstr, nth(0, xa_be_a64_vec_info(vty)));
            if mn.is_none() {
                xa_be_a64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
            } else {
                xa_be_a64_emit_v_neon_fma(mn, xa_be_a64_v_arr_of(vty), d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
            }
        } else if (opstr == "v.movemask") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
            xa_be_a64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.broadcast") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
            xa_be_a64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.reduce") {
            let r = xa_be_a64_emit_v_neon_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st);
            if r.is_none() {
                xa_be_a64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
            } else {
                r
            }
        } else if (opstr == "v.widen") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
            xa_be_a64_emit_v_widen(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.extract") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let rem = (if al_truthy(has_ty) { tail(args) } else { args });
            xa_be_a64_emit_v_extract(d0_xloc, d0_ty, nth(0, rem), xa_air_v_op_arg1(nth(1, rem)), valtbl, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.zeroupper") {
            st
        } else {
            panic!("{}", concat("Unsupported AIR-L instruction in xa_be_a64: ", opstr));
        }
    } else if (opstr == "l.load") {
        xa_be_a64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.store") {
        xa_be_a64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.add") {
        xa_be_a64_emit_alu_gpr(sym("add-r"), sym("add"), d0_xloc, nth(0, args), nth(1, args), d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.and") {
        xa_be_a64_emit_alu_gpr(sym("and-r"), sym("and"), d0_xloc, nth(0, args), nth(1, args), d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.sub") {
        xa_be_a64_emit_alu_gpr(sym("sub-r"), sym("sub"), d0_xloc, nth(0, args), nth(1, args), d0_ty, loc_map, vmap, fr, data_map, st)
    } else if al_truthy(xa_be_a64_cmp_op_p(opstr)) {
        xa_be_a64_emit_cmp_b1(xa_be_a64_cmp_op_cc(opstr), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.clo.self") {
        st
    } else if ((opstr == "l.val.bits") || (opstr == "l.ptr.to.i64") || (opstr == "l.i64.to.ptr") || (opstr == "l.val.from.i64")) {
        xa_be_a64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.ptr.add") {
        xa_be_a64_emit_alu_gpr(sym("add-r"), sym("add"), d0_xloc, nth(0, args), nth(1, args), "i64", loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.hp.get") {
        xa_be_a64_store_gpr(d0_xloc, 27, st)
    } else if (opstr == "l.hp.set") {
        xa_be_a64_load_op_gpr(head(args), 27, loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.hl.get") {
        xa_be_a64_store_gpr(d0_xloc, 26, st)
    } else if (opstr == "l.hl.set") {
        xa_be_a64_load_op_gpr(head(args), 26, loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.fp.get") {
        xa_be_a64_store_gpr(d0_xloc, 29, st)
    } else if (opstr == "l.alloca") {
        let dname = xa_air_v_dst_name(d0).to_string();
        let aoff = xa_be_a64_fr_alloca_map(fr).get(dname);
        if aoff.is_none() {
            panic!("{}", concat("Missing A64 alloca frame slot for: ", dname));
        } else {
            let eff_off = (xa_be_a64_fr_alloca_base(fr) + aoff);
            let dg = xa_be_a64_op_gpr_id(d0_xloc);
            let r_d = (if (dg >= 0) { dg } else { 16 });
            let st1 = xa_be_a64_emit_add_off(r_d, 29, eff_off, 17, st);
            xa_be_a64_store_gpr(d0_xloc, r_d, st1)
        }
    } else if (opstr == "l.icache.flush") {
        let ldc_r = xa_be_a64_new_lbl(".La_icdc_", st);
        let ldc = head(ldc_r);
        let ldcd_r = xa_be_a64_new_lbl(".La_icdcd_", tail(ldc_r));
        let ldcd = head(ldcd_r);
        let lic_r = xa_be_a64_new_lbl(".La_icic_", tail(ldcd_r));
        let lic = head(lic_r);
        let licd_r = xa_be_a64_new_lbl(".La_icicd_", tail(lic_r));
        let licd = head(licd_r);
        let ldn_r = xa_be_a64_new_lbl(".La_icdn_", tail(licd_r));
        let ldn = head(ldn_r);
        let __th_1 = tail(ldn_r);
        let __th_2 = xa_be_a64_emit(vec![sym("stp-pre"), 9, 10, 31, -4], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("stp-off"), 11, 12, 31, 2], __th_2);
        let __th_4 = xa_be_a64_load_op_gpr(nth(0, args), 16, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_a64_load_op_gpr(nth(1, args), 10, loc_map, vmap, fr, None, data_map, __th_4);
        let __th_6 = xa_be_a64_emit(vec![sym("mov-rr"), 9, 16], __th_5);
        let __th_7 = xa_be_a64_emit(vec![sym("cmp-i"), 10, 0], __th_6);
        let __th_8 = xa_be_a64_emit(vec![sym("bcond"), "le", ldn], __th_7);
        let __th_9 = xa_be_a64_emit(vec![sym("add-r"), 10, 9, 10], __th_8);
        let __th_10 = xa_be_a64_emit(vec![sym("mrs-ctr-el0"), 11], __th_9);
        let __th_11 = xa_be_a64_emit(vec![sym("ubfm"), 12, 11, 16, 19], __th_10);
        let __th_12 = xa_be_a64_emit(vec![sym("movz"), 16, 4, 0], __th_11);
        let __th_13 = xa_be_a64_emit(vec![sym("lslv"), 12, 16, 12], __th_12);
        let __th_14 = xa_be_a64_emit(vec![sym("sub-i"), 16, 12, 1], __th_13);
        let __th_15 = xa_be_a64_emit(vec![sym("mvn-r"), 16, 16], __th_14);
        let __th_16 = xa_be_a64_emit(vec![sym("and-r"), 16, 9, 16], __th_15);
        let __th_17 = xa_be_a64_emit(vec![sym("lbl"), ldc], __th_16);
        let __th_18 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 10], __th_17);
        let __th_19 = xa_be_a64_emit(vec![sym("bcond"), "cs", ldcd], __th_18);
        let __th_20 = xa_be_a64_emit(vec![sym("dc-cvau"), 16], __th_19);
        let __th_21 = xa_be_a64_emit(vec![sym("add-r"), 16, 16, 12], __th_20);
        let __th_22 = xa_be_a64_emit(vec![sym("b"), ldc], __th_21);
        let __th_23 = xa_be_a64_emit(vec![sym("lbl"), ldcd], __th_22);
        let __th_24 = xa_be_a64_emit(vec![sym("dsb-ish")], __th_23);
        let __th_25 = xa_be_a64_emit(vec![sym("and-bm"), 12, 11, 0, 3], __th_24);
        let __th_26 = xa_be_a64_emit(vec![sym("movz"), 16, 4, 0], __th_25);
        let __th_27 = xa_be_a64_emit(vec![sym("lslv"), 12, 16, 12], __th_26);
        let __th_28 = xa_be_a64_emit(vec![sym("sub-i"), 16, 12, 1], __th_27);
        let __th_29 = xa_be_a64_emit(vec![sym("mvn-r"), 16, 16], __th_28);
        let __th_30 = xa_be_a64_emit(vec![sym("and-r"), 16, 9, 16], __th_29);
        let __th_31 = xa_be_a64_emit(vec![sym("lbl"), lic], __th_30);
        let __th_32 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 10], __th_31);
        let __th_33 = xa_be_a64_emit(vec![sym("bcond"), "cs", licd], __th_32);
        let __th_34 = xa_be_a64_emit(vec![sym("ic-ivau"), 16], __th_33);
        let __th_35 = xa_be_a64_emit(vec![sym("add-r"), 16, 16, 12], __th_34);
        let __th_36 = xa_be_a64_emit(vec![sym("b"), lic], __th_35);
        let __th_37 = xa_be_a64_emit(vec![sym("lbl"), licd], __th_36);
        let __th_38 = xa_be_a64_emit(vec![sym("dsb-ish")], __th_37);
        let __th_39 = xa_be_a64_emit(vec![sym("isb")], __th_38);
        let __th_40 = xa_be_a64_emit(vec![sym("lbl"), ldn], __th_39);
        let __th_41 = xa_be_a64_emit(vec![sym("ldp-off"), 11, 12, 31, 2], __th_40);
        xa_be_a64_emit(vec![sym("ldp-post"), 9, 10, 31, 4], __th_41)
    } else if (opstr == "l.sym.addr") {
        let lbl = (xa_air_v_op_arg1(nth(0, args))).to_string();
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), r_d, lbl], __th_1);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.fix.word") {
        if al_truthy(xa_be_a64_attr_flag_p(xa_air_inst_attrs(ins), "tag0")) {
            xa_be_a64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        } else {
            let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), r_d, r_d, -8, 17, __th_2);
            xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if (opstr == "l.bitcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let dty = d0_ty.to_string();
        if ((dty == "f32") && al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))) {
            let dx = xa_be_a64_op_fpr_id(d0_xloc);
            let tx = (if (dx >= 0) { dx } else { 30 });
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_fpr_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1);
            xa_be_a64_store_fpr(d0_xloc, tx, fr, __th_2)
        } else if (dty == "i32") {
            let s1 = xa_be_a64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st);
            let dg = xa_be_a64_op_gpr_id(d0_xloc);
            if (dg >= 0) {
                xa_be_a64_wrap_reg_width(dg, "i32", true, s1)
            } else {
                let __th_1 = s1;
                let __th_2 = xa_be_a64_load_gpr(d0_xloc, 16, __th_1);
                let __th_3 = xa_be_a64_wrap_reg_width(16, "i32", true, __th_2);
                xa_be_a64_store_gpr(d0_xloc, 16, __th_3)
            }
        } else {
            xa_be_a64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
        }
    } else if (opstr == "l.zext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let st1 = xa_be_a64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st);
        let __th_1 = (if (!(sty == "b1")) { xa_be_a64_wrap_reg_width(r_d, sty, None, st1) } else { (if al_truthy(xa_air_opt_l_cmp_result_p(src_op, valtbl)) { st1 } else { xa_be_a64_emit(vec![sym("and-bm"), r_d, r_d, 0, 0], st1) }) });
        let __th_2 = xa_be_a64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_1);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.sext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_wrap_reg_width(r_d, sty, true, __th_2);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    } else if (opstr == "l.trunc") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_2);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    } else if (opstr == "l.mul") {
        xa_be_a64_emit_alu_gpr(sym("mul"), sym("mul"), d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.or") {
        xa_be_a64_emit_alu_gpr(sym("orr-r"), sym("or"), d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.xor") {
        xa_be_a64_emit_alu_gpr(sym("eor-r"), sym("xor"), d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.not") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("mvn-r"), r_d, r_d], __th_2);
        let __th_4 = xa_be_a64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
    } else if (opstr == "l.neg") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("neg-r"), r_d, r_d], __th_2);
        let __th_4 = xa_be_a64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
    } else if ((opstr == "l.add.ovf") || (opstr == "l.sub.ovf") || (opstr == "l.mul.ovf") || (opstr == "l.add.c") || (opstr == "l.sub.c")) {
        let d1_xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        let kind = (if (opstr == "l.add.ovf") { sym("add-ovf") } else { (if (opstr == "l.sub.ovf") { sym("sub-ovf") } else { (if (opstr == "l.add.c") { sym("add-c") } else { (if (opstr == "l.sub.c") { sym("sub-c") } else { sym("mul-ovf") }) }) }) });
        tail(xa_be_a64_emit_alu_ovf_core(kind, d0_xloc, d1_xloc, true, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st))
    } else if (opstr == "l.shl") {
        xa_be_a64_emit_shift("shl", d0_ty.to_string(), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.shr") {
        xa_be_a64_emit_shift("shr", d0_ty.to_string(), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.sar") {
        xa_be_a64_emit_shift("sar", d0_ty.to_string(), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.sdiv") || (opstr == "l.udiv") || (opstr == "l.srem") || (opstr == "l.urem")) {
        xa_be_a64_emit_divrem(opstr, d0_ty, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.mulh") || (opstr == "l.umulh")) {
        let op_a = nth(0, args);
        let op_b = nth(1, args);
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let ag = (if al_eq(xa_air_v_op_tag(op_a), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) } else { -1 });
        let bg = (if al_eq(xa_air_v_op_tag(op_b), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) } else { -1 });
        let r_d = (if (dg >= 0) { dg } else { 16 });
        let ra = (if (ag >= 0) { ag } else { 16 });
        let rb = (if (bg >= 0) { bg } else { 17 });
        let mulh_op = (if (opstr == "l.mulh") { sym("smulh") } else { sym("umulh") });
        let st1 = (if (ag >= 0) { st } else { xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, st) });
        let st2 = (if (bg >= 0) { st1 } else { xa_be_a64_load_op_gpr(op_b, 17, loc_map, vmap, fr, None, data_map, st1) });
        let __th_1 = st2;
        let __th_2 = xa_be_a64_emit(vec![mulh_op, r_d, ra, rb], __th_1);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.select") {
        let op_c = nth(0, args);
        let op_t = nth(1, args);
        let op_f = nth(2, args);
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let kt = (if (dg >= 0) { xa_be_a64_sel_arm_kind(op_t, loc_map, vmap, fr) } else { None });
        let kf = (if (dg >= 0) { xa_be_a64_sel_arm_kind(op_f, loc_map, vmap, fr) } else { None });
        if ((dg >= 0) && (!al_truthy(xa_air_v_float_type_p(d0_ty))) && (!(al_eq(head(kt), sym("mem")) && al_eq(head(kf), sym("mem"))))) {
            let cg = (if al_eq(xa_air_v_op_tag(op_c), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr)) } else { -1 });
            let st1 = (if (cg >= 0) { xa_be_a64_emit(vec![sym("cmp-i"), cg, 0], st) } else { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_gpr(op_c, 16, loc_map, vmap, fr, None, data_map, __th_1);
    xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_2)
} });
            let rt = (if al_eq(head(kt), sym("gpr")) { tail(kt) } else { (if al_eq(head(kt), sym("zero")) { 31 } else { 16 }) });
            let rf = (if al_eq(head(kf), sym("gpr")) { tail(kf) } else { (if al_eq(head(kf), sym("zero")) { 31 } else { 17 }) });
            let st2 = (if al_eq(head(kf), sym("mem")) { {
    let s_f = xa_be_a64_load_op_gpr(op_f, 17, loc_map, vmap, fr, None, data_map, st1);
    if (rt == 16) {
        xa_be_a64_load_op_gpr(op_t, 16, loc_map, vmap, fr, None, data_map, s_f)
    } else {
        s_f
    }
} } else { {
    let s_t = (if (rt == 16) { xa_be_a64_load_op_gpr(op_t, 16, loc_map, vmap, fr, None, data_map, st1) } else { st1 });
    if (rf == 17) {
        xa_be_a64_load_op_gpr(op_f, 17, loc_map, vmap, fr, None, data_map, s_t)
    } else {
        s_t
    }
} });
            xa_be_a64_emit(vec![sym("csel"), dg, rt, rf, "ne"], st2)
        } else {
            let lf_r = xa_be_a64_new_lbl(".Lself_", st);
            let lf = head(lf_r);
            let ldn_r = xa_be_a64_new_lbl(".Lseldn_", tail(lf_r));
            let ldn = head(ldn_r);
            let __th_1 = tail(ldn_r);
            let __th_2 = xa_be_a64_load_op_gpr(op_c, 16, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "eq", lf], __th_3);
            let __th_5 = xa_be_a64_move_op_to_xloc(d0_xloc, op_t, loc_map, vmap, fr, None, data_map, __th_4);
            let __th_6 = xa_be_a64_emit(vec![sym("b"), ldn], __th_5);
            let __th_7 = xa_be_a64_emit(vec![sym("lbl"), lf], __th_6);
            let __th_8 = xa_be_a64_move_op_to_xloc(d0_xloc, op_f, loc_map, vmap, fr, None, data_map, __th_7);
            xa_be_a64_emit(vec![sym("lbl"), ldn], __th_8)
        }
    } else if (opstr == "l.alloc") {
        xa_be_a64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.alloc.fill") {
        xa_be_a64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), true, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.tag") {
        let tg = xa_air_v_op_arg1(nth(1, args));
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit_add_off(r_d, r_d, tg, 17, __th_2);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    } else if (opstr == "l.addr") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), r_d, r_d, -8, 17, __th_2);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    } else if ((opstr == "l.load.imm") || (opstr == "l.load.vol") || (opstr == "l.load.acq") || (opstr == "l.load.sc")) {
        xa_be_a64_emit_load(d0_xloc, args, d0_ty, ((opstr == "l.load.acq") || (opstr == "l.load.sc")), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.loadx") {
        xa_be_a64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.store.rel") || (opstr == "l.store.sc")) {
        xa_be_a64_emit_store(args, ((opstr == "l.store.rel") || (opstr == "l.store.sc")), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.storex") {
        xa_be_a64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.store.wb") {
        xa_be_a64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.tc.load") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(has_ty) { tail(args) } else { args });
        let sname = xa_air_v_tc_slot_name(head(rem));
        let sinfo = xa_air_tc_slot_info(sname);
        let off = nth(0, sinfo);
        let has_idx = (xa_list_len(rem) >= 2);
        let op_idx = (if al_truthy(has_idx) { nth(1, rem) } else { None });
        let idx_imm = (if al_truthy(has_idx) { al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) } else { None });
        let eff_off = (if al_truthy(idx_imm) { (off + (8 * xa_air_v_op_arg1(op_idx))) } else { off });
        let mty = (if al_truthy(xa_air_v_float_type_p(d0_ty)) { "f64" } else { "i64" });
        if ((!al_truthy(has_idx)) || al_truthy(idx_imm)) {
            xa_be_a64_load_from_mem(d0_xloc, mty, 28, eff_off, fr, st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(op_idx, 16, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("add-r-lsl"), 16, 28, 16, 3], __th_2);
            xa_be_a64_load_from_mem(d0_xloc, mty, 16, off, fr, __th_3)
        }
    } else if (opstr == "l.tc.store") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(has_ty) { tail(args) } else { args });
        let sname = xa_air_v_tc_slot_name(head(rem));
        let sinfo = xa_air_tc_slot_info(sname);
        let off = nth(0, sinfo);
        let nrem = xa_list_len(rem);
        let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)).to_string() } else { "i64" });
        if (nrem == 2) {
            xa_be_a64_store_to_mem(mty, 28, off, nth(1, rem), None, loc_map, vmap, fr, data_map, st)
        } else {
            let op_idx = nth(1, rem);
            let op_v = nth(2, rem);
            if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) {
                xa_be_a64_store_to_mem(mty, 28, (off + (8 * xa_air_v_op_arg1(op_idx))), op_v, None, loc_map, vmap, fr, data_map, st)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_a64_load_op_gpr(op_idx, 16, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("add-r-lsl"), 16, 28, 16, 3], __th_2);
                xa_be_a64_store_to_mem(mty, 16, off, op_v, None, loc_map, vmap, fr, data_map, __th_3)
            }
        }
    } else if (opstr == "l.memcpy") {
        let op_len = nth(2, args);
        let imm_p = (al_eq(xa_air_v_op_tag(op_len), sym("imm-i")) && (numberp(xa_air_v_op_arg1(op_len)) && (!f64p(xa_air_v_op_arg1(op_len)))));
        let imm_n = (if al_truthy(imm_p) { xa_air_v_op_arg1(op_len) } else { -1 });
        if (al_truthy(imm_p) && (imm_n <= 0)) {
            st
        } else if (al_truthy(imm_p) && (imm_n <= 64)) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit_fixed_args_setup(vec![nth(0, args), nth(1, args)], None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            xa_be_a64_emit_memcpy_unroll(0, imm_n, __th_2)
        } else {
            let l8_r = xa_be_a64_new_lbl(".Lmcp8_", st);
            let l8 = head(l8_r);
            let lt_r = xa_be_a64_new_lbl(".Lmcpt_", tail(l8_r));
            let lt = head(lt_r);
            let ltl_r = xa_be_a64_new_lbl(".Lmcptl_", tail(lt_r));
            let ltl = head(ltl_r);
            let ldn_r = xa_be_a64_new_lbl(".Lmcdn_", tail(ltl_r));
            let ldn = head(ldn_r);
            let __th_1 = tail(ldn_r);
            let __th_2 = xa_be_a64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), 2, 0], __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "le", ldn], __th_3);
            let __th_5 = xa_be_a64_emit(vec![sym("cmp-i"), 2, 8], __th_4);
            let __th_6 = xa_be_a64_emit(vec![sym("bcond"), "lo", lt], __th_5);
            let __th_7 = xa_be_a64_emit(vec![sym("lbl"), l8], __th_6);
            let __th_8 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 1, 0], __th_7);
            let __th_9 = xa_be_a64_emit(vec![sym("str-x"), 16, 0, 0], __th_8);
            let __th_10 = xa_be_a64_emit(vec![sym("add-i"), 1, 1, 8], __th_9);
            let __th_11 = xa_be_a64_emit(vec![sym("add-i"), 0, 0, 8], __th_10);
            let __th_12 = xa_be_a64_emit(vec![sym("sub-i"), 2, 2, 8], __th_11);
            let __th_13 = xa_be_a64_emit(vec![sym("cmp-i"), 2, 8], __th_12);
            let __th_14 = xa_be_a64_emit(vec![sym("bcond"), "cs", l8], __th_13);
            let __th_15 = xa_be_a64_emit(vec![sym("lbl"), lt], __th_14);
            let __th_16 = xa_be_a64_emit(vec![sym("cbz"), 2, ldn], __th_15);
            let __th_17 = xa_be_a64_emit(vec![sym("lbl"), ltl], __th_16);
            let __th_18 = xa_be_a64_emit(vec![sym("ldr-b"), 16, 1, 0], __th_17);
            let __th_19 = xa_be_a64_emit(vec![sym("str-b"), 16, 0, 0], __th_18);
            let __th_20 = xa_be_a64_emit(vec![sym("add-i"), 1, 1, 1], __th_19);
            let __th_21 = xa_be_a64_emit(vec![sym("add-i"), 0, 0, 1], __th_20);
            let __th_22 = xa_be_a64_emit(vec![sym("subs-i"), 2, 2, 1], __th_21);
            let __th_23 = xa_be_a64_emit(vec![sym("bcond"), "ne", ltl], __th_22);
            xa_be_a64_emit(vec![sym("lbl"), ldn], __th_23)
        }
    } else if (opstr == "l.memset") {
        let l8_r = xa_be_a64_new_lbl(".Lmset8_", st);
        let l8 = head(l8_r);
        let lt_r = xa_be_a64_new_lbl(".Lmsett_", tail(l8_r));
        let lt = head(lt_r);
        let ltl_r = xa_be_a64_new_lbl(".Lmsettl_", tail(lt_r));
        let ltl = head(ltl_r);
        let ldn_r = xa_be_a64_new_lbl(".Lmsdn_", tail(ltl_r));
        let ldn = head(ldn_r);
        let __th_1 = tail(ldn_r);
        let __th_2 = xa_be_a64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), 2, 0], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "le", ldn], __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("cmp-i"), 2, 8], __th_4);
        let __th_6 = xa_be_a64_emit(vec![sym("bcond"), "lo", lt], __th_5);
        let __th_7 = xa_be_a64_emit(vec![sym("and-bm"), 1, 1, 0, 7], __th_6);
        let __th_8 = xa_be_a64_emit_imm64(16, 72340172838076673, __th_7);
        let __th_9 = xa_be_a64_emit(vec![sym("mul"), 3, 1, 16], __th_8);
        let __th_10 = xa_be_a64_emit(vec![sym("lbl"), l8], __th_9);
        let __th_11 = xa_be_a64_emit(vec![sym("str-x"), 3, 0, 0], __th_10);
        let __th_12 = xa_be_a64_emit(vec![sym("add-i"), 0, 0, 8], __th_11);
        let __th_13 = xa_be_a64_emit(vec![sym("sub-i"), 2, 2, 8], __th_12);
        let __th_14 = xa_be_a64_emit(vec![sym("cmp-i"), 2, 8], __th_13);
        let __th_15 = xa_be_a64_emit(vec![sym("bcond"), "cs", l8], __th_14);
        let __th_16 = xa_be_a64_emit(vec![sym("lbl"), lt], __th_15);
        let __th_17 = xa_be_a64_emit(vec![sym("cbz"), 2, ldn], __th_16);
        let __th_18 = xa_be_a64_emit(vec![sym("lbl"), ltl], __th_17);
        let __th_19 = xa_be_a64_emit(vec![sym("str-b"), 1, 0, 0], __th_18);
        let __th_20 = xa_be_a64_emit(vec![sym("add-i"), 0, 0, 1], __th_19);
        let __th_21 = xa_be_a64_emit(vec![sym("subs-i"), 2, 2, 1], __th_20);
        let __th_22 = xa_be_a64_emit(vec![sym("bcond"), "ne", ltl], __th_21);
        xa_be_a64_emit(vec![sym("lbl"), ldn], __th_22)
    } else if ((opstr == "l.fadd") || (opstr == "l.fsub") || (opstr == "l.fmul") || (opstr == "l.fdiv")) {
        let f32_p = (d0_ty.to_string() == "f32");
        let fop = (if (opstr == "l.fadd") { sym("fadd-d") } else { (if (opstr == "l.fsub") { sym("fsub-d") } else { (if (opstr == "l.fmul") { sym("fmul-d") } else { sym("fdiv-d") }) }) });
        xa_be_a64_emit_fpr_binop(fop, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(f32_p) { "f32" } else { "f64" }), f32_p)
    } else if (opstr == "l.fsqrt") {
        let f32_p = (d0_ty.to_string() == "f32");
        let ety = (if al_truthy(f32_p) { "f32" } else { "f64" });
        let dx = xa_be_a64_op_fpr_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { 30 });
        let s0 = xa_be_a64_load_op_fpr_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, st);
        let s1 = (if al_truthy(f32_p) { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("fcvt-ds"), tx, tx], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("fsqrt-d"), tx, tx], __th_2);
    xa_be_a64_emit(vec![sym("fcvt-sd"), tx, tx], __th_3)
} } else { xa_be_a64_emit(vec![sym("fsqrt-d"), tx, tx], s0) });
        xa_be_a64_store_fpr(d0_xloc, tx, fr, s1)
    } else if (opstr == "l.fma") {
        xa_be_a64_emit_fma(d0_xloc, d0_ty, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.fcmp") {
        xa_be_a64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.cvt.i64.f64") {
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 17 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_fpr(head(args), 30, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("fcvtzs-xd"), r_d, 30], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("movz"), 16, 32768, 3], __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("adds-i"), 31, r_d, 1], __th_4);
        let __th_6 = xa_be_a64_emit(vec![sym("csel"), r_d, 16, r_d, "vs"], __th_5);
        let __th_7 = xa_be_a64_emit(vec![sym("fcmp-d"), 30, 30], __th_6);
        let __th_8 = xa_be_a64_emit(vec![sym("csel"), r_d, 16, r_d, "vs"], __th_7);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_8)
    } else if (opstr == "l.cvt.f64.i64") {
        let dx = xa_be_a64_op_fpr_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { 30 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(head(args), 16, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("scvtf-dx"), tx, 16], __th_2);
        xa_be_a64_store_fpr(d0_xloc, tx, fr, __th_3)
    } else if (opstr == "l.cvt.f32.f64") {
        xa_be_a64_emit_fcvt(sym("fcvt-sd"), "f64", d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.cvt.f64.f32") {
        xa_be_a64_emit_fcvt(sym("fcvt-ds"), "f32", d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.popcnt") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let dty = d0_ty.to_string();
        let s0 = xa_be_a64_load_op_gpr(head(args), 16, loc_map, vmap, fr, None, data_map, st);
        let s1 = (if (dty == "i8") { xa_be_a64_emit(vec![sym("and-bm"), 16, 16, 0, 7], s0) } else { (if (dty == "i16") { xa_be_a64_emit(vec![sym("and-bm"), 16, 16, 0, 15], s0) } else { (if (dty == "i32") { xa_be_a64_emit(vec![sym("and-bm"), 16, 16, 0, 31], s0) } else { s0 }) }) });
        let __th_1 = s1;
        let __th_2 = xa_be_a64_emit(vec![sym("fmov-dx"), 31, 16], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("cnt-8b"), 31, 31], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("addv-8b"), 31, 31], __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("fmov-xd"), r_d, 31], __th_4);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_5)
    } else if (opstr == "l.ctz") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("rbit"), r_d, r_d], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("clz"), r_d, r_d], __th_3);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
    } else if (opstr == "l.clz") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("clz"), r_d, r_d], __th_2);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    } else if (opstr == "l.bswap") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let dty = d0_ty.to_string();
        let s0 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, st);
        let s1 = (if (dty == "i8") { xa_be_a64_wrap_reg_width(r_d, "i8", true, s0) } else { (if (dty == "i16") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("rev"), r_d, r_d], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("ubfm"), r_d, r_d, 48, 63], __th_2);
    xa_be_a64_wrap_reg_width(r_d, "i16", true, __th_3)
} } else { (if (dty == "i32") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("rev32"), r_d, r_d], __th_1);
    xa_be_a64_wrap_reg_width(r_d, "i32", true, __th_2)
} } else { xa_be_a64_emit(vec![sym("rev"), r_d, r_d], s0) }) }) });
        xa_be_a64_store_gpr(d0_xloc, r_d, s1)
    } else if (opstr == "l.rotr32") {
        let dg = xa_be_a64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 16 });
        let wrap_ty = (if (d0_ty.to_string() == "i32") { "i32" } else { "i64" });
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("ror-i32"), r_d, r_d, al_mod(xa_air_v_op_arg1(nth(1, args)), 32)], __th_2);
            let __th_4 = xa_be_a64_wrap_reg_width(r_d, wrap_ty, true, __th_3);
            xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
        } else {
            let ag = (if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr)) } else { -1 });
            let bg = (if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr)) } else { -1 });
            let ra = (if (ag >= 0) { ag } else { 16 });
            let rb = (if (bg >= 0) { bg } else { 17 });
            let s0 = (if (ag < 0) { xa_be_a64_load_op_gpr(nth(0, args), ra, loc_map, vmap, fr, None, data_map, st) } else { st });
            let s1 = (if (bg < 0) { xa_be_a64_load_op_gpr(nth(1, args), rb, loc_map, vmap, fr, None, data_map, s0) } else { s0 });
            let __th_1 = s1;
            let __th_2 = xa_be_a64_emit(vec![sym("rorv32"), r_d, ra, rb], __th_1);
            let __th_3 = xa_be_a64_wrap_reg_width(r_d, wrap_ty, true, __th_2);
            xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if (opstr == "l.cycles") {
        let r_d = (if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) { xa_be_a64_op_gpr_id(d0_xloc) } else { 16 });
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit(vec![sym("mrs-cntvct"), r_d], __th_1);
        xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.cpu.has") {
        let a0 = (if pairp(args) { head(args) } else { None });
        let raw = (if ((!a0.is_none()) && stringp(xa_air_v_op_arg1(a0))) { string_downcase(xa_air_v_op_arg1(a0)) } else { "" });
        let v = (if ((raw == "asimd") || (raw == "neon") || (raw == "fp")) { 1 } else { 0 });
        xa_be_a64_store_const_xloc(d0_xloc, vec![sym("imm-i"), v], None, None, st)
    } else if (opstr == "l.sys") {
        let sys_regs = vec!["x8", "x0", "x1", "x2", "x3", "x4", "x5"];
        let a0 = head(args);
        let sys_args = (if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) { {
    let sname = string_downcase(xa_air_v_op_arg1(a0));
    let snum = xa_be_a64_sys_num(sname);
    if snum.is_none() {
        panic!("{}", concat("Unknown Linux AArch64 syscall name in l.sys: ", sname));
    } else {
        cons(vec![sym("imm-i"), snum], tail(args))
    }
} } else { args });
        let sp = xa_be_a64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None);
        let movs = (if head(sp).is_none() { None } else { xa_air_ra_resolve_parcopy(head(sp), "x16") });
        let __th_1 = (if (pairp(movs) && al_eq(head(movs), sym("err"))) { panic!("{}", concat("A64 syscall parcopy error: ", nth(1, movs))) } else { xa_be_a64_emit_parcopy_movs(movs, fr, st) });
        let __th_2 = xa_be_a64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("svc"), 0], __th_2);
        xa_be_a64_store_gpr(d0_xloc, 0, __th_3)
    } else if (opstr == "l.fence") {
        let ord = {
    let h = xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord");
    if h.is_none() {
        "sc"
    } else {
        tail(h).to_string()
    }
};
        if ((ord == "sc") || (ord == "acqrel")) {
            xa_be_a64_emit(vec![sym("dmb-ish")], st)
        } else {
            st
        }
    } else if (opstr == "l.spin-hint") {
        xa_be_a64_emit(vec![sym("yield")], st)
    } else if ((opstr == "l.xchg") || (opstr == "l.xadd") || (opstr == "l.cas")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)).to_string() } else { d0_ty.to_string() });
        let rem = (if al_truthy(has_ty) { tail(args) } else { args });
        let kind = (if (opstr == "l.cas") { "cas" } else { (if (opstr == "l.xadd") { "xadd" } else { "xchg" }) });
        xa_be_a64_emit_atomic(kind, mty, dsts, rem, loc_map, vmap, fr, data_map, st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_a64: ", opstr));
    }
}

/// Collect `(dst-param-loc . src-arg-loc)` parallel-copy pairs for variable arguments on a CFG edge.
pub fn xa_be_a64_bref_var_pairs(bparams: Val, arg_ops: Val, vmap: Val, loc_map: Val, vrep_m: Val, acc: Val) -> Val {
    if (bparams.is_none() || arg_ops.is_none()) {
        reverse(acc)
    } else {
        let p = head(bparams);
        let aop = head(arg_ops);
        if (!(al_eq(xa_air_v_op_tag(aop), sym("var")))) {
            xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
        } else {
            let dvid = vmap.get(xa_air_v_param_name(p));
            let svid = vmap.get(xa_air_v_op_arg1(aop));
            if (dvid.is_none() || svid.is_none()) {
                xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
            } else {
                let dl = loc_map.get(dvid);
                let sl = loc_map.get(svid);
                if (dl.is_none() || sl.is_none()) {
                    xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
                } else {
                    xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, cons(cons(xa_air_ra_parcopy_tag_loc(dvid, dl, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sl, vrep_m)), acc))
                }
            }
        }
    }
}

/// Resolve variable SSA block-argument transfers on a CFG edge into cycle-free moves using `x16` as cycle temp.
pub fn xa_be_a64_bref_edge_movs(bref: Val, air_fn: Val, ctx: Val) -> Val {
    let bname = xa_air_v_op_arg1(bref);
    let bargs = xa_air_v_op_arg2(bref);
    if bargs.is_none() {
        None
    } else {
        let dst_bid = (al_at(ctx, 7)).get(bname);
        let dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid);
        let loc_map = al_at(ctx, 2);
        let vmap = al_at(ctx, 3);
        let vrep_m = xa_be_a64_fr_vrep_m(al_at(ctx, 4));
        let pairs = xa_be_a64_bref_var_pairs(xa_air_blk_params(dblk), bargs, vmap, loc_map, vrep_m, None);
        if pairs.is_none() {
            None
        } else {
            let movs = xa_air_ra_resolve_parcopy(pairs, "x16");
            if (pairp(movs) && al_eq(head(movs), sym("err"))) {
                panic!("{}", concat("A64 edge parcopy error: ", nth(1, movs)));
            } else {
                movs
            }
        }
    }
}

/// Materialize constant block arguments into target block-parameter locations on an outgoing edge.
pub fn xa_be_a64_const_edge_args(bparams: Val, arg_ops: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if (bparams.is_none() || arg_ops.is_none()) {
        st
    } else {
        let p = head(bparams);
        let op = head(arg_ops);
        xa_be_a64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, (if al_eq(xa_air_v_op_tag(op), sym("var")) { st } else { {
    let d_xloc = xa_be_a64_vreg_loc(xa_air_v_param_name(p), loc_map, vmap, fr);
    let box_p = (xa_air_v_param_type(p).to_string() == "val");
    xa_be_a64_move_op_to_xloc(d_xloc, op, loc_map, vmap, fr, box_p, data_map, st)
} }))
    }
}

/// Return true if a block reference carries any non-variable (constant) edge argument.
pub fn xa_be_a64_edge_has_const_p(arg_ops: Val) -> Val {
    if arg_ops.is_none() {
        None
    } else if (!(al_eq(xa_air_v_op_tag(head(arg_ops)), sym("var")))) {
        true
    } else {
        xa_be_a64_edge_has_const_p(tail(arg_ops))
    }
}

/// Emit pre-resolved variable parcopies followed by constant edge argument materializations.
pub fn xa_be_a64_emit_edge_copies_movs(movs: Val, bref: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let bmap = al_at(ctx, 7);
    let bname = xa_air_v_op_arg1(bref);
    let dst_bid = bmap.get(bname);
    let bparams = xa_air_blk_params(xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid));
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_parcopy_movs(movs, fr, __th_1);
    xa_be_a64_const_edge_args(bparams, xa_air_v_op_arg2(bref), loc_map, vmap, fr, data_map, __th_2)
}

/// Resolve and emit all SSA block-argument transfers for one outgoing CFG edge.
pub fn xa_be_a64_emit_edge_copies(src_bid: Val, bref: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    xa_be_a64_emit_edge_copies_movs(xa_be_a64_bref_edge_movs(bref, air_fn, ctx), bref, air_fn, ctx, st)
}

/// Emit edge copies for a block reference and branch to it unless it falls through to `next-bid`.
pub fn xa_be_a64_emit_jump_to_bref(src_bid: Val, bref0: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let bjoin_m = al_at(ctx, 9);
    let bref = (if bjoin_m.is_none() { bref0 } else { xa_be_a64_resolve_bref(bref0, bjoin_m, 6) });
    let bmap = al_at(ctx, 7);
    let blk_lbl_map = al_at(ctx, 6);
    let dst_bid = bmap.get(xa_air_v_op_arg1(bref));
    let dst_lbl = blk_lbl_map.get(dst_bid);
    let st1 = xa_be_a64_emit_edge_copies(src_bid, bref, air_fn, ctx, st);
    if ((!next_bid.is_none()) && (dst_bid == next_bid)) {
        st1
    } else {
        xa_be_a64_emit(vec![sym("b"), dst_lbl], st1)
    }
}

/// Materialize typed immediate operands (GPR with optional boxing, or f32/f64 FPR) into target registers.
pub fn xa_be_a64_load_imm_typed_args(items: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if items.is_none() {
        st
    } else {
        let it = head(items);
        let rname = nth(0, it);
        let op = nth(1, it);
        let box_p = nth(2, it);
        let rk = nth(3, it);
        let gid = xa_be_a64_gpr_id(rname);
        if (gid >= 0) {
            xa_be_a64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_a64_load_op_gpr(op, gid, loc_map, vmap, fr, box_p, data_map, st))
        } else {
            let fid = xa_be_a64_fpr_id(rname);
            xa_be_a64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_a64_load_op_fpr_typed(op, rk.to_string(), fid, loc_map, vmap, fr, data_map, st))
        }
    }
}

/// Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
pub fn xa_be_a64_partition_ret_args(args: Val, rets: Val, valtbl: Val, gacc: Val, facc: Val) -> Val {
    if args.is_none() {
        cons(reverse(gacc), reverse(facc))
    } else {
        let op = head(args);
        let rty = (if pairp(rets) { head(rets) } else { xa_air_v_op_type(op, valtbl) });
        let nrets = (if pairp(rets) { tail(rets) } else { None });
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if rty.is_none() { "val" } else { rty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            xa_be_a64_partition_ret_args(tail(args), nrets, valtbl, gacc, cons(cons(op, rty), facc))
        } else {
            xa_be_a64_partition_ret_args(tail(args), nrets, valtbl, cons(cons(op, rty), gacc), facc)
        }
    }
}

/// Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
pub fn xa_be_a64_typed_reg_pairs(items: Val, regs: Val, rk_simd_p: Val, vmap: Val, loc_map: Val, reg_acc: Val, imm_acc: Val) -> Val {
    if (items.is_none() || regs.is_none()) {
        cons(reverse(reg_acc), reverse(imm_acc))
    } else {
        let it = head(items);
        let op = head(it);
        let ty = tail(it);
        let box_p = (ty.to_string() == "val");
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if ty.is_none() { "val" } else { ty })));
        let item_simd_p = (if al_truthy(rk_simd_p) { al_eq(rk, sym("simd")) } else { None });
        let rname = head(regs);
        if al_eq(xa_air_v_op_tag(op), sym("var")) {
            let loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
            let loc = (if (al_truthy(item_simd_p) && al_truthy(xa_air_ra_raw_slot_p(loc0))) { vec![sym("simd-slot"), nth(1, loc0)] } else { loc0 });
            xa_be_a64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, cons(cons(rname, loc), reg_acc), imm_acc)
        } else {
            xa_be_a64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, reg_acc, cons(vec![rname, op, box_p, ty], imm_acc))
        }
    }
}

/// Store multi-value GPR return values at indices 8..11 into thread-context mv-roots (`[x28 + 232..256]`).
pub fn xa_be_a64_store_mv_extra_typed(items: Val, idx: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if items.is_none() {
        st
    } else if (idx < 8) {
        xa_be_a64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, st)
    } else if (!al_truthy(xa_be_a64_mv_off_ok_p(idx))) {
        panic!("{}", concat("A64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else {
        let it = head(items);
        let op = head(it);
        let box_p = (tail(it).to_string() == "val");
        let tc_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 8))))));
        xa_be_a64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_gpr(op, 16, loc_map, vmap, fr, box_p, data_map, __th_1);
    xa_be_a64_emit_store_off(sym("x"), 16, 28, tc_off, 17, __th_2)
})
    }
}

/// Lower `ret`: populate `d0..d7` and `x0..x7` (setting `[x28+216]`/`[x28+224]` for MV returns
/// or clearing `[x28+224]` with XZR for single returns), run profiler exit + epilogue, and emit `ret`.
pub fn xa_be_a64_emit_ret(args: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let part = xa_be_a64_partition_ret_args(args, xa_air_fn_rets(air_fn), valtbl, None, None);
    let gpr_items = head(part);
    let fp_items = tail(part);
    let _fp_chk = (if al_truthy(xa_be_a64_fp_ret_count_ok_p(xa_list_len(fp_items))) { None } else { panic!("{}", concat("A64 ret FP overflow: max 8 FP/SIMD return regs, got ", xa_list_len(fp_items).to_string())) });
    let tfp = vec!["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"];
    let fp_sp = (if fp_items.is_none() { cons(None, None) } else { xa_be_a64_typed_reg_pairs(fp_items, tfp, true, vmap, loc_map, None, None) });
    let fp_movs = (if head(fp_sp).is_none() { None } else { xa_air_ra_resolve_parcopy(head(fp_sp), "x16") });
    let st_fp = (if (pairp(fp_movs) && al_eq(head(fp_movs), sym("err"))) { panic!("{}", concat("A64 ret FP parcopy error: ", nth(1, fp_movs))) } else { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_parcopy_movs(fp_movs, fr, __th_1);
    xa_be_a64_load_imm_typed_args(tail(fp_sp), loc_map, vmap, fr, data_map, __th_2)
} });
    let ng = xa_list_len(gpr_items);
    if (ng == 0) {
        let __th_1 = st_fp;
        let __th_2 = xa_be_a64_emit(vec![sym("movz"), 0, 7, 0], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], __th_2);
        let __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3);
        let __th_5 = xa_be_a64_emit_epilogue(fr, __th_4);
        xa_be_a64_emit(vec![sym("ret")], __th_5)
    } else if (ng == 1) {
        let it0 = head(gpr_items);
        let a0 = head(it0);
        let box0 = (tail(it0).to_string() == "val");
        let __th_1 = st_fp;
        let __th_2 = xa_be_a64_load_op_gpr(a0, 0, loc_map, vmap, fr, box0, data_map, __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], __th_2);
        let __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3);
        let __th_5 = xa_be_a64_emit_epilogue(fr, __th_4);
        xa_be_a64_emit(vec![sym("ret")], __th_5)
    } else {
        let st1 = xa_be_a64_store_mv_extra_typed(gpr_items, 0, loc_map, vmap, fr, data_map, st_fp);
        let tret = vec!["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"];
        let mv_pairs = xa_be_a64_typed_reg_pairs(gpr_items, tret, None, vmap, loc_map, None, None);
        let reg_pairs = head(mv_pairs);
        let imm_items = tail(mv_pairs);
        let movs = (if reg_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(reg_pairs, "x16") });
        let st2 = (if (pairp(movs) && al_eq(head(movs), sym("err"))) { panic!("{}", concat("A64 ret MV parcopy error: ", nth(1, movs))) } else { xa_be_a64_emit_parcopy_movs(movs, fr, st1) });
        let st3 = xa_be_a64_load_imm_typed_args(imm_items, loc_map, vmap, fr, data_map, st2);
        let frameless_p = xa_be_a64_fr_frameless_p(fr);
        let st4 = {
    let __th_1 = st3;
    let __th_2 = xa_be_a64_emit_imm64(16, ng, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 28, 216], __th_2);
    let __th_4 = xa_be_a64_emit((if al_truthy(frameless_p) { vec![sym("mov-rr"), 16, 29] } else { vec![sym("ldr-x"), 16, 29, 0] }), __th_3);
    xa_be_a64_emit(vec![sym("str-x"), 16, 28, 224], __th_4)
};
        let __th_1 = st4;
        let __th_2 = xa_be_a64_emit_prof_exit(fr, __th_1);
        let __th_3 = xa_be_a64_emit_epilogue(fr, __th_2);
        xa_be_a64_emit(vec![sym("ret")], __th_3)
    }
}

/// Store extra multi-value `h.catch-ret` operands (indices 8..11) into `[x28 + 232..256]`.
pub fn xa_be_a64_store_mv_extra(args: Val, idx: Val, box_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else if (idx < 8) {
        xa_be_a64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, st)
    } else if (!al_truthy(xa_be_a64_mv_off_ok_p(idx))) {
        panic!("{}", concat("A64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else {
        let tc_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 8))))));
        xa_be_a64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_op_gpr(head(args), 16, loc_map, vmap, fr, box_p, data_map, __th_1);
    xa_be_a64_emit_store_off(sym("x"), 16, 28, tc_off, 17, __th_2)
})
    }
}

/// Split operands for MV `h.catch-ret` or `l.sys` into fixed-register parcopy pairs and immediate items.
pub fn xa_be_a64_mv_reg_pairs_typed(args: Val, regs: Val, box_p: Val, loc_map: Val, vmap: Val, reg_acc: Val, imm_acc: Val) -> Val {
    if (args.is_none() || regs.is_none()) {
        cons(reverse(reg_acc), reverse(imm_acc))
    } else {
        let op = head(args);
        let rname = head(regs);
        if al_eq(xa_air_v_op_tag(op), sym("var")) {
            let loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
            xa_be_a64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, cons(cons(rname, loc), reg_acc), imm_acc)
        } else {
            xa_be_a64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, reg_acc, cons(vec![rname, op, box_p, "val"], imm_acc))
        }
    }
}

/// Forward an active multi-value return across a frame-retaining tailcall by updating `[x28+224]`
/// from `x29` to caller's saved `fp` (`[x29]`) before running epilogue and `ret`.
pub fn xa_be_a64_emit_mv_fwd_epilogue(fr: Val, st: Val) -> Val {
    let lskip_r = xa_be_a64_new_lbl(".Lmvfw_", st);
    let lskip = head(lskip_r);
    let __th_1 = tail(lskip_r);
    let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 28, 224], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-r"), 16, 29], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "ne", lskip], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 29, 0], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("str-x"), 16, 28, 224], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("lbl"), lskip], __th_6);
    let __th_8 = xa_be_a64_emit_prof_exit(fr, __th_7);
    let __th_9 = xa_be_a64_emit_epilogue(fr, __th_8);
    xa_be_a64_emit(vec![sym("ret")], __th_9)
}

/// Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its AArch64 `rt_tail_guard` descriptor code (0..21), or nil.
pub fn xa_be_a64_retguard_code(attrs: Val) -> Val {
    let a = xa_air_v_get_attr(attrs, "ret-guard");
    if a.is_none() {
        None
    } else {
        let k = tail(a);
        if (k == "any") {
            0
        } else if (k == "fix") {
            1
        } else if (k == "f64") {
            2
        } else if ((k == "string") || (k == "str")) {
            3
        } else if ((k == "symbol") || (k == "sym")) {
            4
        } else if (k == "pair") {
            5
        } else if (k == "list") {
            6
        } else if (k == "vec") {
            7
        } else if (k == "map") {
            8
        } else if ((k == "closure") || (k == "clo") || (k == "fn")) {
            9
        } else if (k == "slice") {
            10
        } else if (k == "pid") {
            11
        } else if (k == "i64-vec") {
            12
        } else if (k == "f64-vec") {
            13
        } else if (k == "f32-vec") {
            14
        } else if (k == "i32-vec") {
            15
        } else if (k == "u8-vec") {
            16
        } else if (k == "number") {
            17
        } else if (k == "bigint") {
            18
        } else if (k == "future") {
            19
        } else if (k == "raw-f64-struct") {
            20
        } else if (k == "raw-i64-struct") {
            21
        } else {
            None
        }
    }
}

/// Lower `tailcall.clo`: inline tag-4/arity check + true tail `br x16` (or `rt_tail_guard`) for matching closures,
/// falling back to GC-staged `rt_call_clo` + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
pub fn xa_be_a64_emit_tailcall_clo(args: Val, attrs: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let op_clo = head(args);
    let cargs = tail(args);
    let argc = xa_list_len(cargs);
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let tg = xa_be_a64_retguard_code(attrs);
    let lslow_r = xa_be_a64_new_lbl(".Ltcslw_", st);
    let lslow = head(lslow_r);
    let st1 = {
    let __th_1 = tail(lslow_r);
    let __th_2 = xa_be_a64_load_op_gpr(op_clo, 16, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("and-bm"), 17, 16, 0, 2], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("cmp-i"), 17, 4], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("bcond"), "ne", lslow], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("ldur-x"), 17, 16, 12], __th_5);
    let __th_7 = xa_be_a64_emit_imm64(16, argc, __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("cmp-r"), 17, 16], __th_7);
    xa_be_a64_emit(vec![sym("bcond"), "ne", lslow], __th_8)
};
    let clo_pair = (if al_eq(xa_air_v_op_tag(op_clo), sym("var")) { vec![cons("x9", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))] } else { None });
    let st2 = xa_be_a64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1);
    let st3 = (if al_eq(xa_air_v_op_tag(op_clo), sym("var")) { st2 } else { xa_be_a64_load_op_gpr(op_clo, 9, loc_map, vmap, fr, None, data_map, st2) });
    let st4a = {
    let __th_1 = st3;
    let __th_2 = xa_be_a64_emit_prof_exit(fr, __th_1);
    xa_be_a64_emit_epilogue(fr, __th_2)
};
    let st4 = (if tg.is_none() { {
    let __th_1 = st4a;
    let __th_2 = xa_be_a64_emit(vec![sym("ldur-x"), 16, 9, 4], __th_1);
    xa_be_a64_emit(vec![sym("br"), 16], __th_2)
} } else { {
    let __th_1 = st4a;
    let __th_2 = xa_be_a64_emit(vec![sym("ldur-x"), 10, 9, 4], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("movz"), 11, tg, 0], __th_2);
    xa_be_a64_emit(vec![sym("b"), "rt_tail_guard"], __th_3)
} });
    let st5 = {
    let __th_1 = st4;
    let __th_2 = xa_be_a64_emit(vec![sym("lbl"), lslow], __th_1);
    let __th_3 = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_2);
    let __th_4 = xa_be_a64_load_op_gpr(op_clo, 0, loc_map, vmap, fr, None, data_map, __th_3);
    let __th_5 = xa_be_a64_emit_imm64(1, argc, __th_4);
    let __th_6 = xa_be_a64_emit_argv_ptr(2, argc, fr, __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], __th_6);
    let __th_8 = xa_be_a64_emit(vec![sym("bl"), "rt_call_clo"], __th_7);
    xa_be_a64_scrub_stage_slots(argc, fr, __th_8)
};
    if tg.is_none() {
        xa_be_a64_emit_mv_fwd_epilogue(fr, st5)
    } else {
        let __th_1 = st5;
        let __th_2 = xa_be_a64_emit(vec![sym("movz"), 11, tg, 0], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("bl"), "rt_tail_guard_chk"], __th_2);
        let __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3);
        let __th_5 = xa_be_a64_emit_epilogue(fr, __th_4);
        xa_be_a64_emit(vec![sym("ret")], __th_5)
    }
}

/// Lower a sparse `switch` terminator as a linear chain of `cmp` + `b.eq` arm checks.
pub fn xa_be_a64_emit_switch_arms(src_bid: Val, op_scrut: Val, scrut_val_p: Val, arms: Val, def_bref: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if arms.is_none() {
        xa_be_a64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st)
    } else {
        let arm = head(arms);
        let key = xa_air_v_op_arg1(arm);
        let bref = xa_air_v_op_arg2(arm);
        let bname = xa_air_v_op_arg1(bref);
        let dst_bid = (al_at(ctx, 7)).get(bname);
        let dst_lbl = (al_at(ctx, 6)).get(dst_bid);
        let fr = al_at(ctx, 4);
        let loc_map = al_at(ctx, 2);
        let vmap = al_at(ctx, 3);
        let data_map = al_at(ctx, 1);
        let key_op = (if stringp(key) { vec![sym("imm-sym"), key] } else { vec![sym("imm-i"), key] });
        let sg = (if al_eq(xa_air_v_op_tag(op_scrut), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_scrut), loc_map, vmap, fr)) } else { -1 });
        let movs = xa_be_a64_bref_edge_movs(bref, air_fn, ctx);
        let has_ec = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(bref)), || pairp(movs));
        let st_cmp = (if ((sg >= 0) && numberp(key) && al_truthy({
    let kval = (if al_truthy(scrut_val_p) { (if al_truthy(xa_be_a64_fixnum_fits(key)) { (key * 8) } else { None }) } else { key });
    ((!kval.is_none()) && ((kval >= 0) && (kval <= 4095)))
})) { xa_be_a64_emit(vec![sym("cmp-i"), sg, (if al_truthy(scrut_val_p) { (key * 8) } else { key })], st) } else { (if (sg >= 0) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_load_const_reg(key_op, 16, scrut_val_p, data_map, __th_1);
    xa_be_a64_emit(vec![sym("cmp-r"), sg, 16], __th_2)
} } else { {
    let t0 = xa_be_a64_pick_gpr_temp(None);
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1);
    let __th_3 = xa_be_a64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2);
    let __th_4 = xa_be_a64_load_const_reg(key_op, 16, scrut_val_p, data_map, __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("cmp-r"), t0, 16], __th_4);
    xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_5)
} }) });
        if (!al_truthy(has_ec)) {
            xa_be_a64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, xa_be_a64_emit(vec![sym("bcond"), "eq", dst_lbl], st_cmp))
        } else {
            let lnxt_r = xa_be_a64_new_lbl(".Lswn_", st_cmp);
            let lnxt = head(lnxt_r);
            let st2 = {
    let __th_1 = tail(lnxt_r);
    let __th_2 = xa_be_a64_emit(vec![sym("bcond"), "ne", lnxt], __th_1);
    let __th_3 = xa_be_a64_emit_edge_copies_movs(movs, bref, air_fn, ctx, __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("b"), dst_lbl], __th_3);
    xa_be_a64_emit(vec![sym("lbl"), lnxt], __th_4)
};
            xa_be_a64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, st2)
        }
    }
}

/// Assign unique trampoline labels for each distinct jump-table switch key (preserving first arm on duplicates).
pub fn xa_be_a64_jtbl_prep_arms(src_bid: Val, arms: Val, kmap: Val, tramps: Val, ctx: Val, st: Val) -> Val {
    if arms.is_none() {
        vec![kmap, reverse(tramps), st]
    } else {
        let arm = head(arms);
        let key = xa_air_v_op_arg1(arm);
        let bref = xa_air_v_op_arg2(arm);
        if kmap.contains_key(key) {
            xa_be_a64_jtbl_prep_arms(src_bid, tail(arms), kmap, tramps, ctx, st)
        } else {
            let bname = xa_air_v_op_arg1(bref);
            let dst_bid = (al_at(ctx, 7)).get(bname);
            let dst_lbl = (al_at(ctx, 6)).get(dst_bid);
            let lp = xa_be_a64_new_data_lbl("xjta_", st);
            let tlbl = head(lp);
            xa_be_a64_jtbl_prep_arms(src_bid, tail(arms), map_put(kmap, key, tlbl), cons(vec![tlbl, bref, dst_lbl], tramps), ctx, tail(lp))
        }
    }
}

/// Emit contiguous 8-byte label address entries in `.data` for a dense switch jump table.
pub fn xa_be_a64_emit_jtbl_data(cur: Val, lim: Val, kmap: Val, def_target: Val, cm: Val) -> Val {
    if (cur >= lim) {
        cm
    } else {
        let hit = kmap.get(cur);
        xa_be_a64_emit_jtbl_data((cur + 1), lim, kmap, def_target, xa_cmod_emit_data(vec![47, (if hit.is_none() { def_target } else { hit })], cm))
    }
}

/// Emit per-arm jump-table landing pads that run SSA edge copies before branching to the target block.
pub fn xa_be_a64_emit_jtbl_tramps(src_bid: Val, tramps: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if tramps.is_none() {
        st
    } else {
        let tr = head(tramps);
        let tlbl = nth(0, tr);
        let bref = nth(1, tr);
        let dst_lbl = nth(2, tr);
        let st1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit(vec![sym("lbl"), tlbl], __th_1);
    let __th_3 = xa_be_a64_emit_edge_copies(src_bid, bref, air_fn, ctx, __th_2);
    xa_be_a64_emit(vec![sym("b"), dst_lbl], __th_3)
};
        xa_be_a64_emit_jtbl_tramps(src_bid, tail(tramps), air_fn, ctx, st1)
    }
}

/// Lower a dense integer `switch` into an O(1) bounds-checked jump table (`adr-lbl`, `add-r-lsl`, `br x16`),
/// handling fixnum tag checks for `val` scrutinees and restoring temp `t0` on both arm and default paths.
pub fn xa_be_a64_emit_switch_jtbl(src_bid: Val, info: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let op_scrut = nth(0, info);
    let scrut_val_p = nth(1, info);
    let mn = nth(2, info);
    let span = nth(3, info);
    let arms = nth(4, info);
    let def_bref = nth(5, info);
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let dl_r = xa_be_a64_new_lbl(".Lswdr_", st);
    let def_entry = head(dl_r);
    let dt_r = xa_be_a64_new_data_lbl("xjtd_", tail(dl_r));
    let def_target = head(dt_r);
    let pr = xa_be_a64_jtbl_prep_arms(src_bid, arms, HashMap::new(), None, ctx, tail(dt_r));
    let kmap = nth(0, pr);
    let tramps = nth(1, pr);
    let st1 = nth(2, pr);
    let jlp = xa_be_a64_new_data_lbl("xjtbl_", st1);
    let jtbl_lbl = head(jlp);
    let st2 = tail(jlp);
    let cm1 = {
    let __th_1 = nth(2, st2);
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, jtbl_lbl], __th_2);
    xa_be_a64_emit_jtbl_data(mn, (mn + span), kmap, def_target, __th_3)
};
    let st3 = vec![nth(0, st2), nth(1, st2), cm1];
    let t0 = xa_be_a64_pick_gpr_temp(None);
    let tmp0 = xa_be_a64_fr_tmp0(fr);
    let st4 = {
    let __th_1 = st3;
    let __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1);
    xa_be_a64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2)
};
    let st5 = (if al_truthy(scrut_val_p) { {
    let __th_1 = st4;
    let __th_2 = xa_be_a64_emit(vec![sym("and-bm"), 16, t0, 0, 2], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "ne", def_entry], __th_3);
    xa_be_a64_emit(vec![sym("sbfm"), t0, t0, 3, 63], __th_4)
} } else { st4 });
    let st6 = (if (mn == 0) { st5 } else { xa_be_a64_emit_add_off(t0, t0, (0 - mn), 16, st5) });
    let st7 = {
    let __th_1 = st6;
    let __th_2 = xa_be_a64_emit_imm64(16, span, __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-r"), t0, 16], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "cs", def_entry], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("adr-lbl"), 16, jtbl_lbl], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("add-r-lsl"), 16, 16, t0, 3], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 16, 0], __th_6);
    let __th_8 = xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_7);
    let __th_9 = xa_be_a64_emit(vec![sym("br"), 16], __th_8);
    let __th_10 = xa_be_a64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, __th_9);
    let __th_11 = xa_be_a64_emit(vec![sym("lbl"), def_entry], __th_10);
    let __th_12 = xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_11);
    xa_be_a64_emit(vec![sym("lbl"), def_target], __th_12)
};
    xa_be_a64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st7)
}

/// Construct a `bcond`, `cbz`/`cbnz`, or `tbz`/`tbnz` branch instruction depending on `zreg`.
pub fn xa_be_a64_mk_cond_br(cc: Val, zreg: Val, lbl: Val) -> Val {
    if zreg.is_none() {
        vec![sym("bcond"), cc, lbl]
    } else if pairp(zreg) {
        vec![(if (cc == "eq") { sym("tbz") } else { sym("tbnz") }), head(zreg), tail(zreg), lbl]
    } else {
        vec![(if (cc == "eq") { sym("cbz") } else { sym("cbnz") }), zreg, lbl]
    }
}

/// Emit a conditional branch (`bcond`/`cbz`/`tbz`) with fallthrough optimization and minimal edge-copy blocks.
pub fn xa_be_a64_emit_cond_br_core(cc: Val, zreg: Val, bid: Val, tbref0: Val, fbref0: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let blk_lbl_map = al_at(ctx, 6);
    let bmap = al_at(ctx, 7);
    let bjoin_m = al_at(ctx, 9);
    let tbref = (if bjoin_m.is_none() { tbref0 } else { xa_be_a64_resolve_bref(tbref0, bjoin_m, 6) });
    let fbref = (if bjoin_m.is_none() { fbref0 } else { xa_be_a64_resolve_bref(fbref0, bjoin_m, 6) });
    let tbid = bmap.get(xa_air_v_op_arg1(tbref));
    let fbid = bmap.get(xa_air_v_op_arg1(fbref));
    let tlbl = blk_lbl_map.get(tbid);
    let flbl = blk_lbl_map.get(fbid);
    let tmovs = xa_be_a64_bref_edge_movs(tbref, air_fn, ctx);
    let fmovs = xa_be_a64_bref_edge_movs(fbref, air_fn, ctx);
    let tec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(tbref)), || pairp(tmovs));
    let fec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(fbref)), || pairp(fmovs));
    let inv_cc = xa_be_a64_invert_cc(cc);
    if ((!al_truthy(tec_p)) && (!al_truthy(fec_p))) {
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            xa_be_a64_emit(xa_be_a64_mk_cond_br(cc, zreg, tlbl), st)
        } else if ((!next_bid.is_none()) && (tbid == next_bid)) {
            xa_be_a64_emit(xa_be_a64_mk_cond_br(inv_cc, zreg, flbl), st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(xa_be_a64_mk_cond_br(cc, zreg, tlbl), __th_1);
            xa_be_a64_emit(vec![sym("b"), flbl], __th_2)
        }
    } else if (al_truthy(tec_p) && (!al_truthy(fec_p))) {
        let st1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit(xa_be_a64_mk_cond_br(inv_cc, zreg, flbl), __th_1);
    xa_be_a64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)
};
        if ((!next_bid.is_none()) && (tbid == next_bid)) {
            st1
        } else {
            xa_be_a64_emit(vec![sym("b"), tlbl], st1)
        }
    } else if ((!al_truthy(tec_p)) && al_truthy(fec_p)) {
        let st1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit(xa_be_a64_mk_cond_br(cc, zreg, tlbl), __th_1);
    xa_be_a64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2)
};
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            st1
        } else {
            xa_be_a64_emit(vec![sym("b"), flbl], st1)
        }
    } else {
        let lf_r = xa_be_a64_new_lbl(".Lbrf_", st);
        let lf = head(lf_r);
        let st1 = {
    let __th_1 = tail(lf_r);
    let __th_2 = xa_be_a64_emit(xa_be_a64_mk_cond_br(inv_cc, zreg, lf), __th_1);
    let __th_3 = xa_be_a64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("b"), tlbl], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("lbl"), lf], __th_4);
    xa_be_a64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_5)
};
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            st1
        } else {
            xa_be_a64_emit(vec![sym("b"), flbl], st1)
        }
    }
}

/// Emit a flag-based conditional branch (`bcond`) with edge copies and fallthrough handling.
pub fn xa_be_a64_emit_cc_br(cc: Val, bid: Val, tbref: Val, fbref: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    xa_be_a64_emit_cond_br_core(cc, None, bid, tbref, fbref, next_bid, air_fn, ctx, st)
}

/// Emit a zero-test (`cbz`/`cbnz`) or bit-test (`tbz`/`tbnz`) conditional branch with edge copies.
pub fn xa_be_a64_emit_z_br(cc: Val, zreg: Val, bid: Val, tbref: Val, fbref: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    xa_be_a64_emit_cond_br_core(cc, zreg, bid, tbref, fbref, next_bid, air_fn, ctx, st)
}

/// Emit the 2-branch NZCV sequence required for compound AArch64 float predicates (`ueq`, `one`) after `fcmp-d`.
pub fn xa_be_a64_emit_fcmp2_br(pred: Val, bid: Val, tbref0: Val, fbref0: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let blk_lbl_map = al_at(ctx, 6);
    let bmap = al_at(ctx, 7);
    let bjoin_m = al_at(ctx, 9);
    let tbref = (if bjoin_m.is_none() { tbref0 } else { xa_be_a64_resolve_bref(tbref0, bjoin_m, 6) });
    let fbref = (if bjoin_m.is_none() { fbref0 } else { xa_be_a64_resolve_bref(fbref0, bjoin_m, 6) });
    let tbid = bmap.get(xa_air_v_op_arg1(tbref));
    let fbid = bmap.get(xa_air_v_op_arg1(fbref));
    let tlbl = blk_lbl_map.get(tbid);
    let flbl = blk_lbl_map.get(fbid);
    let tmovs = xa_be_a64_bref_edge_movs(tbref, air_fn, ctx);
    let fmovs = xa_be_a64_bref_edge_movs(fbref, air_fn, ctx);
    let tec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(tbref)), || pairp(tmovs));
    let fec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(fbref)), || pairp(fmovs));
    let tr_r = (if al_truthy(tec_p) { xa_be_a64_new_lbl(".Lft_", st) } else { cons(tlbl, st) });
    let t_edge = head(tr_r);
    let fr_r = (if al_truthy(fec_p) { xa_be_a64_new_lbl(".Lff_", tail(tr_r)) } else { cons(flbl, tail(tr_r)) });
    let f_edge = head(fr_r);
    let s0 = tail(fr_r);
    let s1 = (if (pred == "ueq") { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("bcond"), "eq", t_edge], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("bcond"), "vs", t_edge], __th_2);
    xa_be_a64_emit(vec![sym("b"), f_edge], __th_3)
} } else { {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_emit(vec![sym("bcond"), "mi", t_edge], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("bcond"), "gt", t_edge], __th_2);
    xa_be_a64_emit(vec![sym("b"), f_edge], __th_3)
} });
    let s2 = (if al_truthy(tec_p) { {
    let st1 = {
    let __th_1 = s1;
    let __th_2 = xa_be_a64_emit(vec![sym("lbl"), t_edge], __th_1);
    xa_be_a64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)
};
    if ((!next_bid.is_none()) && (tbid == next_bid) && (!al_truthy(fec_p))) {
        st1
    } else {
        xa_be_a64_emit(vec![sym("b"), tlbl], st1)
    }
} } else { s1 });
    if al_truthy(fec_p) {
        let st2 = {
    let __th_1 = s2;
    let __th_2 = xa_be_a64_emit(vec![sym("lbl"), f_edge], __th_1);
    xa_be_a64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2)
};
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            st2
        } else {
            xa_be_a64_emit(vec![sym("b"), flbl], st2)
        }
    } else {
        s2
    }
}

/// Worklist traversal counting vreg uses across operands, block refs, and switch arms.
pub fn xa_be_a64_count_ops_wl(wl: Val, m: Val) -> Val {
    if wl.is_none() {
        m
    } else {
        let op = head(wl);
        let rest = tail(wl);
        let tag = xa_air_v_op_tag(op);
        if al_eq(tag, sym("var")) {
            let vn = xa_air_v_op_arg1(op);
            let cnt = m.get(vn);
            xa_be_a64_count_ops_wl(rest, map_put(m, vn, (if cnt.is_none() { 1 } else { al_wrap((cnt + 1)) })))
        } else if al_eq(tag, sym("blk-ref")) {
            xa_be_a64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(op), rest), m)
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = xa_air_v_op_arg2(op);
            xa_be_a64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(bref), rest), m)
        } else {
            xa_be_a64_count_ops_wl(rest, m)
        }
    }
}

/// Accumulate vreg use counts across all instructions in a block.
pub fn xa_be_a64_count_insts_uses(insts: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        xa_be_a64_count_insts_uses(insts, al_wrap((i + 1)), n, xa_be_a64_count_ops_wl(xa_air_inst_args(ins), m))
    }
}

/// Compute per-vreg use counts across a function to enable `tbz`/`tst`/`cbz`/compare+branch fusion.
pub fn xa_be_a64_count_fn_uses_blks(blks: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_be_a64_count_insts_uses(insts, 0, xa_air_v_ninsts(insts), m);
        let tm = xa_air_blk_term(blk);
        let m2 = (if tm.is_none() { m1 } else { xa_be_a64_count_ops_wl(xa_air_term_args(tm), m1) });
        xa_be_a64_count_fn_uses_blks(blks, al_wrap((i + 1)), n, m2)
    }
}

/// Find the bit index `k` of a power-of-two unsigned integer, or nil if not a single set bit.
pub fn xa_be_a64_pow2_bit_loop(u: Val, k: Val) -> Val {
    if (k >= 64) {
        None
    } else if (u == 1) {
        k
    } else if (al_mod(u, 2) == 1) {
        None
    } else {
        xa_be_a64_pow2_bit_loop(al_div(u, 2), al_wrap((k + 1)))
    }
}

/// Return the bit position `0..63` if an integer constant is a single power of two (eligible for `tbz`/`tbnz`), else nil.
pub fn xa_be_a64_pow2_bit(val: Val) -> Val {
    if ((!numberp(val)) || f64p(val)) {
        None
    } else {
        let u = al_mod(val, bigint("18446744073709551616"));
        if (u <= 0) {
            None
        } else {
            xa_be_a64_pow2_bit_loop(u, 0)
        }
    }
}

/// Map an AIR integer type (`i8`/`i16`/`i32`/`i64`) to its bit width for masking and bit-test fusion guards.
pub fn xa_be_a64_type_bit_width(ty: Val) -> Val {
    let s = ty.to_string();
    if (s == "i8") {
        8
    } else if (s == "i16") {
        16
    } else if (s == "i32") {
        32
    } else {
        64
    }
}

/// Pattern-match `m = l.and x, (1<<k); c = l.eq/ne m, (0|1<<k); br c` for 3-op fusion into a single `tbz`/`tbnz`.
pub fn xa_be_a64_bref_var_count_loop(cname: Val, ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let op = head(ops);
        xa_be_a64_bref_var_count_loop(cname, tail(ops), (if (al_eq(xa_air_v_op_tag(op), sym("var")) && (xa_air_v_op_arg1(op) == cname)) { al_wrap((acc + 1)) } else { acc }))
    }
}

pub fn xa_be_a64_bref_subst_safe_loop(cname: Val, bparams: Val, ops: Val) -> Val {
    if (bparams.is_none() || ops.is_none()) {
        true
    } else if (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) && (xa_air_v_op_arg1(head(ops)) == cname) && al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(head(bparams)), "val"))) {
        None
    } else {
        xa_be_a64_bref_subst_safe_loop(cname, tail(bparams), tail(ops))
    }
}

pub fn xa_be_a64_bref_subst_safe_p(cname: Val, bref: Val, air_fn: Val, bmap: Val) -> Val {
    let bname = xa_air_v_op_arg1(bref);
    let bargs = xa_air_v_op_arg2(bref);
    if bargs.is_none() {
        true
    } else {
        let dst_bid = bmap.get(bname);
        let dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid);
        xa_be_a64_bref_subst_safe_loop(cname, xa_air_blk_params(dblk), bargs)
    }
}

pub fn xa_be_a64_bref_subst_args(cname: Val, imm_val: Val, ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        let op = head(ops);
        xa_be_a64_bref_subst_args(cname, imm_val, tail(ops), cons((if (al_eq(xa_air_v_op_tag(op), sym("var")) && (xa_air_v_op_arg1(op) == cname)) { vec![sym("imm-i"), imm_val] } else { op }), acc))
    }
}

pub fn xa_be_a64_bref_subst(cname: Val, imm_val: Val, bref: Val) -> Val {
    let bargs = xa_air_v_op_arg2(bref);
    if bargs.is_none() {
        bref
    } else {
        vec![sym("blk-ref"), xa_air_v_op_arg1(bref), xa_be_a64_bref_subst_args(cname, imm_val, bargs, None)]
    }
}

pub fn xa_be_a64_br_cond_only_in_term_p(cname: Val, targs: Val, use_cnt_m: Val, air_fn: Val, bmap: Val, from_bjoin_p: Val) -> Val {
    let uc = use_cnt_m.get(cname);
    let tbref = nth(1, targs);
    let fbref = nth(2, targs);
    let nt = (if al_truthy(from_bjoin_p) { 0 } else { xa_be_a64_bref_var_count_loop(cname, xa_air_v_op_arg2(tbref), 0) });
    let nf = (if al_truthy(from_bjoin_p) { 0 } else { xa_be_a64_bref_var_count_loop(cname, xa_air_v_op_arg2(fbref), 0) });
    let ne = al_wrap((nt + nf));
    (if (!uc.is_none()) { (if (uc == al_wrap((1 + ne))) { (if (ne == 0) { true } else { (if (!air_fn.is_none()) { (if al_truthy(xa_be_a64_bref_subst_safe_p(cname, tbref, air_fn, bmap)) { xa_be_a64_bref_subst_safe_p(cname, fbref, air_fn, bmap) } else { None }) } else { None }) }) } else { None }) } else { None })
}

pub fn xa_be_a64_match_tbz_br_ex(insts: Val, ni: Val, term: Val, use_cnt_m: Val, air_fn: Val, bmap: Val, from_bjoin_p: Val) -> Val {
    if ((ni < 2) || term.is_none() || (!(xa_air_term_op(term).to_string() == "br"))) {
        None
    } else {
        let targs = xa_air_term_args(term);
        if (targs.is_none() || (!(al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))) {
            None
        } else {
            let cname = xa_air_v_op_arg1(head(targs));
            let last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
            let lop = xa_air_inst_op(last_ins).to_string();
            let ldsts = xa_air_inst_dsts(last_ins);
            if ((!(al_truthy(xa_be_a64_br_cond_only_in_term_p(cname, targs, use_cnt_m, air_fn, bmap, from_bjoin_p)))) || (!((lop == "l.eq") || (lop == "l.ne"))) || (!pairp(ldsts)) || (!tail(ldsts).is_none()) || (!(xa_air_v_dst_name(head(ldsts)) == cname))) {
                None
            } else {
                let prev_ins = xa_air_v_inst_at(insts, al_wrap((ni - 2)));
                let pop = xa_air_inst_op(prev_ins).to_string();
                let pdsts = xa_air_inst_dsts(prev_ins);
                if ((!(pop == "l.and")) || (!pairp(pdsts)) || (!tail(pdsts).is_none())) {
                    None
                } else {
                    let mname = xa_air_v_dst_name(head(pdsts));
                    let muc = use_cnt_m.get(mname);
                    let largs = xa_air_inst_args(last_ins);
                    let la0 = nth(0, largs);
                    let la1 = nth(1, largs);
                    let cmp_val = (if (al_eq(xa_air_v_op_tag(la0), sym("var")) && (xa_air_v_op_arg1(la0) == mname) && al_eq(xa_air_v_op_tag(la1), sym("imm-i"))) { xa_air_v_op_arg1(la1) } else { (if (al_eq(xa_air_v_op_tag(la1), sym("var")) && (xa_air_v_op_arg1(la1) == mname) && al_eq(xa_air_v_op_tag(la0), sym("imm-i"))) { xa_air_v_op_arg1(la0) } else { None }) });
                    if (muc.is_none() || (!(muc == 1)) || cmp_val.is_none() || (!numberp(cmp_val)) || f64p(cmp_val)) {
                        None
                    } else {
                        let pargs = xa_air_inst_args(prev_ins);
                        let pa0 = nth(0, pargs);
                        let pa1 = nth(1, pargs);
                        let b0 = (if al_eq(xa_air_v_op_tag(pa1), sym("imm-i")) { xa_be_a64_pow2_bit(xa_air_v_op_arg1(pa1)) } else { None });
                        let b1 = (if (b0.is_none() && al_eq(xa_air_v_op_tag(pa0), sym("imm-i"))) { xa_be_a64_pow2_bit(xa_air_v_op_arg1(pa0)) } else { None });
                        let bit = (if (!b0.is_none()) { b0 } else { b1 });
                        let mask_val = (if (!b0.is_none()) { xa_air_v_op_arg1(pa1) } else { (if (!b1.is_none()) { xa_air_v_op_arg1(pa0) } else { None }) });
                        let src_op = (if (!b0.is_none()) { pa0 } else { pa1 });
                        let bw = xa_be_a64_type_bit_width(xa_air_v_dst_type(head(pdsts)));
                        if (bit.is_none() || (bit >= bw)) {
                            None
                        } else {
                            let wmod = {
    match bw {
        8 => {
            256
        }
        16 => {
            65536
        }
        32 => {
            4294967296
        }
        _ => {
            bigint("18446744073709551616")
        }
    }
};
                            let ucmp = al_mod(cmp_val, wmod);
                            let umsk = al_mod(mask_val, wmod);
                            if (ucmp == 0) {
                                vec![(if (lop == "l.eq") { "eq" } else { "ne" }), src_op, bit]
                            } else if (ucmp == umsk) {
                                vec![(if (lop == "l.eq") { "ne" } else { "eq" }), src_op, bit]
                            } else {
                                None
                            }
                        }
                    }
                }
            }
        }
    }
}

pub fn xa_be_a64_match_tbz_br(insts: Val, ni: Val, term: Val, use_cnt_m: Val) -> Val {
    xa_be_a64_match_tbz_br_ex(insts, ni, term, use_cnt_m, None, None, None)
}

/// Lower a matched single-bit mask+compare+branch directly into `tbz`/`tbnz`.
pub fn xa_be_a64_lower_tbz_br(cc: Val, src_op: Val, bit: Val, bid: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let targs = xa_air_term_args(term);
    let cname = xa_air_v_op_arg1(head(targs));
    let tbref = xa_be_a64_bref_subst(cname, 1, nth(1, targs));
    let fbref = xa_be_a64_bref_subst(cname, 0, nth(2, targs));
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    let sg = (if al_eq(xa_air_v_op_tag(src_op), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)) } else { -1 });
    let treg = (if (sg >= 0) { sg } else { 16 });
    let st1 = (if (sg >= 0) { st } else { xa_be_a64_load_op_gpr(src_op, 16, loc_map, vmap, fr, None, data_map, st) });
    xa_be_a64_emit_z_br(cc, cons(treg, bit), bid, tbref, fbref, next_bid, air_fn, ctx, st1)
}

/// Pattern-match `m = l.and x, mask; c = l.eq/ne m, 0; br c` for fusion into `tst-bm`/`tst-r` + `bcond`.
pub fn xa_be_a64_match_tst_br_ex(insts: Val, ni: Val, term: Val, use_cnt_m: Val, ctx: Val, air_fn: Val, from_bjoin_p: Val) -> Val {
    if ((ni < 2) || term.is_none() || (!(xa_air_term_op(term).to_string() == "br"))) {
        None
    } else {
        let targs = xa_air_term_args(term);
        if (targs.is_none() || (!(al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))) {
            None
        } else {
            let cname = xa_air_v_op_arg1(head(targs));
            let last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
            let lop = xa_air_inst_op(last_ins).to_string();
            let ldsts = xa_air_inst_dsts(last_ins);
            if ((!(al_truthy(xa_be_a64_br_cond_only_in_term_p(cname, targs, use_cnt_m, air_fn, al_at(ctx, 7), from_bjoin_p)))) || (!((lop == "l.eq") || (lop == "l.ne"))) || (!pairp(ldsts)) || (!tail(ldsts).is_none()) || (!(xa_air_v_dst_name(head(ldsts)) == cname))) {
                None
            } else {
                let prev_ins = xa_air_v_inst_at(insts, al_wrap((ni - 2)));
                let pop = xa_air_inst_op(prev_ins).to_string();
                let pdsts = xa_air_inst_dsts(prev_ins);
                if ((!(pop == "l.and")) || (!pairp(pdsts)) || (!tail(pdsts).is_none())) {
                    None
                } else {
                    let mname = xa_air_v_dst_name(head(pdsts));
                    let muc = use_cnt_m.get(mname);
                    let largs = xa_air_inst_args(last_ins);
                    let la0 = nth(0, largs);
                    let la1 = nth(1, largs);
                    let z_p = ((al_eq(xa_air_v_op_tag(la0), sym("var")) && ((xa_air_v_op_arg1(la0) == mname) && (al_eq(xa_air_v_op_tag(la1), sym("imm-i")) && (xa_air_v_op_arg1(la1) == 0)))) || (al_eq(xa_air_v_op_tag(la1), sym("var")) && ((xa_air_v_op_arg1(la1) == mname) && (al_eq(xa_air_v_op_tag(la0), sym("imm-i")) && (xa_air_v_op_arg1(la0) == 0)))));
                    if (muc.is_none() || (!(muc == 1)) || (!al_truthy(z_p))) {
                        None
                    } else {
                        let pargs = xa_air_inst_args(prev_ins);
                        let pa0 = nth(0, pargs);
                        let pa1 = nth(1, pargs);
                        let cc = (if (lop == "l.eq") { "eq" } else { "ne" });
                        let bw = xa_be_a64_type_bit_width(xa_air_v_dst_type(head(pdsts)));
                        let wmod = {
    match bw {
        8 => {
            256
        }
        16 => {
            65536
        }
        32 => {
            4294967296
        }
        _ => {
            bigint("18446744073709551616")
        }
    }
};
                        let i1_p = (al_eq(xa_air_v_op_tag(pa1), sym("imm-i")) && (numberp(xa_air_v_op_arg1(pa1)) && (!f64p(xa_air_v_op_arg1(pa1)))));
                        let i0_p = ((!al_truthy(i1_p)) && (al_eq(xa_air_v_op_tag(pa0), sym("imm-i")) && (numberp(xa_air_v_op_arg1(pa0)) && (!f64p(xa_air_v_op_arg1(pa0))))));
                        let src_op = (if al_truthy(i1_p) { pa0 } else { (if al_truthy(i0_p) { pa1 } else { None }) });
                        let raw_mask = (if al_truthy(i1_p) { xa_air_v_op_arg1(pa1) } else { (if al_truthy(i0_p) { xa_air_v_op_arg1(pa0) } else { None }) });
                        let umsk = (if raw_mask.is_none() { None } else { al_mod(raw_mask, wmod) });
                        let bm = (if (umsk.is_none() || (umsk == 0)) { None } else { xa_be_a64_encode_bitmask(umsk) });
                        if (!bm.is_none()) {
                            vec![sym("bm"), cc, src_op, bm]
                        } else if (bw == 64) {
                            let loc_map = al_at(ctx, 2);
                            let vmap = al_at(ctx, 3);
                            let fr = al_at(ctx, 4);
                            let g0 = (if al_eq(xa_air_v_op_tag(pa0), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(pa0), loc_map, vmap, fr)) } else { -1 });
                            let g1 = (if al_eq(xa_air_v_op_tag(pa1), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(pa1), loc_map, vmap, fr)) } else { -1 });
                            if ((g0 >= 0) || (g1 >= 0) || al_truthy(i0_p) || al_truthy(i1_p)) {
                                vec![sym("rr"), cc, pa0, pa1, g0, g1]
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    }
                }
            }
        }
    }
}

pub fn xa_be_a64_match_tst_br(insts: Val, ni: Val, term: Val, use_cnt_m: Val, ctx: Val) -> Val {
    xa_be_a64_match_tst_br_ex(insts, ni, term, use_cnt_m, ctx, None, None)
}

/// Lower a matched bitmask-test+branch into `tst-bm`/`tst-bm0`/`tst-r` followed by conditional branch.
pub fn xa_be_a64_lower_tst_br(m: Val, bid: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let kind = nth(0, m);
    let cc = nth(1, m);
    let targs = xa_air_term_args(term);
    let cname = xa_air_v_op_arg1(head(targs));
    let tbref = xa_be_a64_bref_subst(cname, 1, nth(1, targs));
    let fbref = xa_be_a64_bref_subst(cname, 0, nth(2, targs));
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    if al_eq(kind, sym("bm")) {
        let src_op = nth(2, m);
        let bm = nth(3, m);
        let sg = (if al_eq(xa_air_v_op_tag(src_op), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)) } else { -1 });
        let r0 = (if (sg >= 0) { sg } else { 16 });
        let st1 = (if (sg >= 0) { st } else { xa_be_a64_load_op_gpr(src_op, 16, loc_map, vmap, fr, None, data_map, st) });
        let top = (if (nth(0, bm) == 1) { sym("tst-bm") } else { sym("tst-bm0") });
        let st2 = xa_be_a64_emit(vec![top, r0, nth(1, bm), nth(2, bm)], st1);
        xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st2)
    } else {
        let pa0 = nth(2, m);
        let pa1 = nth(3, m);
        let g0 = nth(4, m);
        let g1 = nth(5, m);
        if (g0 >= 0) {
            let r1 = (if (g1 >= 0) { g1 } else { 17 });
            let __th_1 = (if (g1 >= 0) { st } else { xa_be_a64_load_op_gpr(pa1, 17, loc_map, vmap, fr, None, data_map, st) });
            let __th_2 = xa_be_a64_emit(vec![sym("tst-r"), g0, r1], __th_1);
            xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_2)
        } else if (g1 >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(pa0, 16, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("tst-r"), 16, g1], __th_2);
            xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_3)
        } else if al_eq(xa_air_v_op_tag(pa1), sym("imm-i")) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(pa0, 16, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_load_op_gpr(pa1, 17, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("tst-r"), 16, 17], __th_3);
            xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_4)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_a64_load_op_gpr(pa1, 16, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_a64_load_op_gpr(pa0, 17, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_a64_emit(vec![sym("tst-r"), 16, 17], __th_3);
            xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_4)
        }
    }
}

/// Check if a block's `br` consumes a single-use flag from the immediately preceding cmp/fcmp/ovf instruction.
pub fn xa_be_a64_fusible_br_p_ex(insts: Val, ni: Val, term: Val, use_cnt_m: Val, air_fn: Val, bmap: Val, from_bjoin_p: Val) -> Val {
    if ((ni <= 0) || term.is_none() || (!(xa_air_term_op(term).to_string() == "br"))) {
        None
    } else {
        let targs = xa_air_term_args(term);
        if (targs.is_none() || (!(al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))) {
            None
        } else {
            let cname = xa_air_v_op_arg1(head(targs));
            if (!(al_truthy(xa_be_a64_br_cond_only_in_term_p(cname, targs, use_cnt_m, air_fn, bmap, from_bjoin_p)))) {
                None
            } else {
                let last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
                let lop = xa_air_inst_op(last_ins).to_string();
                let ldsts = xa_air_inst_dsts(last_ins);
                if (al_truthy(xa_be_a64_cmp_op_p(lop)) || (lop == "l.fcmp")) {
                    (pairp(ldsts) && (tail(ldsts).is_none() && (xa_air_v_dst_name(head(ldsts)) == cname)))
                } else if ((lop == "l.add.ovf") || (lop == "l.sub.ovf") || (lop == "l.mul.ovf") || (lop == "l.add.c") || (lop == "l.sub.c")) {
                    (pairp(ldsts) && (pairp(tail(ldsts)) && (xa_air_v_dst_name(nth(1, ldsts)) == cname)))
                } else {
                    None
                }
            }
        }
    }
}

pub fn xa_be_a64_fusible_br_p(insts: Val, ni: Val, term: Val, use_cnt_m: Val) -> Val {
    xa_be_a64_fusible_br_p_ex(insts, ni, term, use_cnt_m, None, None, None)
}

/// Return the non-zero operand when a comparison tests against immediate 0 (eligible for `cbz`/`cbnz` fusion).
pub fn xa_be_a64_cmp_zero_arg(op_a: Val, op_b: Val) -> Val {
    if (al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) && (xa_air_v_op_arg1(op_b) == 0)) {
        op_a
    } else if (al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) && (xa_air_v_op_arg1(op_a) == 0)) {
        op_b
    } else {
        None
    }
}

/// Lower a fused compare/fcmp/ovf + `br` pair using `cbz`/`cbnz` or direct NZCV `bcond` without `cset`.
pub fn xa_be_a64_lower_fused_br(bid: Val, last_ins: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let lop = xa_air_inst_op(last_ins).to_string();
    let largs = xa_air_inst_args(last_ins);
    let ldsts = xa_air_inst_dsts(last_ins);
    let targs = xa_air_term_args(term);
    let cname = xa_air_v_op_arg1(head(targs));
    let tbref = xa_be_a64_bref_subst(cname, 1, nth(1, targs));
    let fbref = xa_be_a64_bref_subst(cname, 0, nth(2, targs));
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    let valtbl = xa_air_fn_valtbl(air_fn);
    if al_truthy(xa_be_a64_cmp_op_p(lop)) {
        let zarg = (if ((lop == "l.eq") || (lop == "l.ne")) { xa_be_a64_cmp_zero_arg(nth(0, largs), nth(1, largs)) } else { None });
        if (!zarg.is_none()) {
            let zg = (if al_eq(xa_air_v_op_tag(zarg), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(zarg), loc_map, vmap, fr)) } else { -1 });
            let zreg = (if (zg >= 0) { zg } else { 16 });
            let st1 = (if (zg >= 0) { st } else { xa_be_a64_load_op_gpr(zarg, 16, loc_map, vmap, fr, None, data_map, st) });
            xa_be_a64_emit_z_br(xa_be_a64_cmp_op_cc(lop), zreg, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else {
            let cres = xa_be_a64_emit_cmp_flags_cc(xa_be_a64_cmp_op_cc(lop), None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st);
            xa_be_a64_emit_cc_br(head(cres), bid, tbref, fbref, next_bid, air_fn, ctx, tail(cres))
        }
    } else if (lop == "l.fcmp") {
        let fres = xa_be_a64_emit_fcmp_flags(largs, valtbl, loc_map, vmap, fr, data_map, st);
        let pred = head(fres);
        let st1 = tail(fres);
        let cc1 = xa_be_a64_fcmp_single_cc(pred);
        if (!cc1.is_none()) {
            xa_be_a64_emit_cc_br(cc1, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else {
            xa_be_a64_emit_fcmp2_br(pred, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        }
    } else {
        let d0_xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(head(ldsts)), loc_map, vmap, fr);
        let kind = (if (lop == "l.add.ovf") { sym("add-ovf") } else { (if (lop == "l.sub.ovf") { sym("sub-ovf") } else { (if (lop == "l.add.c") { sym("add-c") } else { (if (lop == "l.sub.c") { sym("sub-c") } else { sym("mul-ovf") }) }) }) });
        let res = xa_be_a64_emit_alu_ovf_core(kind, d0_xloc, None, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st);
        xa_be_a64_emit_cc_br(head(res), bid, tbref, fbref, next_bid, air_fn, ctx, tail(res))
    }
}

/// Emit an inline trap call on AArch64, setting up an x29/x30 frame first when the enclosing function is frameless.
pub fn xa_be_a64_emit_trap_call(lbl: Val, fr: Val, st: Val) -> Val {
    let st1 = (if al_truthy(xa_be_a64_fr_frameless_p(fr)) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit(vec![sym("stp-pre"), 29, 30, 31, -2], __th_1);
    xa_be_a64_emit(vec![sym("mov-rr"), 29, 31], __th_2)
} } else { st });
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit(vec![sym("bl"), lbl], __th_1);
    xa_be_a64_emit(vec![sym("brk"), 0], __th_2)
}

/// Emit a cold-path AArch64 trap call with a minimal frame when frameless so backtraces include the trapping leaf.
pub fn xa_be_a64_emit_trap_call_cold(lbl: Val, fr: Val, st: Val) -> Val {
    let st1 = (if al_truthy(xa_be_a64_fr_frameless_p(fr)) { {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_cold(vec![sym("stp-pre"), 29, 30, 31, -2], __th_1);
    xa_be_a64_emit_cold(vec![sym("mov-rr"), 29, 31], __th_2)
} } else { st });
    let __th_1 = st1;
    let __th_2 = xa_be_a64_emit_cold(vec![sym("bl"), lbl], __th_1);
    xa_be_a64_emit_cold(vec![sym("brk"), 0], __th_2)
}

/// Map an AIR trap kind (`type`, `bounds`, `div0`, `arity`, `overflow`, `cap`, `stack`, `fuel`, `oom`, etc.) to its runtime label.
pub fn xa_be_a64_trap_label(kind: Val) -> Val {
    if (kind == "type") {
        "rt_err_type"
    } else if (kind == "pair") {
        "rt_err_pair"
    } else if (kind == "int") {
        "rt_err_not_num"
    } else if (kind == "i64") {
        "rt_err_i64_val"
    } else if (kind == "bounds") {
        "rt_prim_oob"
    } else if (kind == "div0") {
        "rt_div_zero"
    } else if (kind == "arity") {
        "rt_err_arity"
    } else if (kind == "overflow") {
        "rt_err_i64raw_ovf"
    } else if (kind == "cap") {
        "rt_sb_cap_err"
    } else if (kind == "stack") {
        "rt_sb_stack_err"
    } else if (kind == "fuel") {
        "rt_sandbox_fuel_err"
    } else if (kind == "oom") {
        "rt_gc_oom"
    } else {
        "rt_err_type"
    }
}

/// Lower all AIR block terminators (`jump`, `br` via `cbz`/`cbnz`, `switch`, `ret`, `tailcall/*`,
/// `h.catch-ret` with arena unwind, `trap`, and `unreachable`).
pub fn xa_be_a64_lower_term(bid: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if term.is_none() {
        st
    } else {
        let opstr = xa_air_term_op(term).to_string();
        let args = xa_air_term_args(term);
        let fn_lbl_map = al_at(ctx, 0);
        let data_map = al_at(ctx, 1);
        let loc_map = al_at(ctx, 2);
        let vmap = al_at(ctx, 3);
        let fr = al_at(ctx, 4);
        let valtbl = xa_air_fn_valtbl(air_fn);
        if (opstr == "jump") {
            xa_be_a64_emit_jump_to_bref(bid, head(args), next_bid, air_fn, ctx, st)
        } else if (opstr == "br") {
            let op_c = nth(0, args);
            let tbref = nth(1, args);
            let fbref = nth(2, args);
            let cg = (if al_eq(xa_air_v_op_tag(op_c), sym("var")) { xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr)) } else { -1 });
            let zreg = (if (cg >= 0) { cg } else { 16 });
            let st_tst = (if (cg >= 0) { st } else { xa_be_a64_load_op_gpr(op_c, 16, loc_map, vmap, fr, None, data_map, st) });
            xa_be_a64_emit_z_br("ne", zreg, bid, tbref, fbref, next_bid, air_fn, ctx, st_tst)
        } else if (opstr == "switch") {
            let jinfo = xa_be_a64_switch_jtbl_info(args, valtbl);
            if (!jinfo.is_none()) {
                xa_be_a64_emit_switch_jtbl(bid, jinfo, next_bid, air_fn, ctx, st)
            } else {
                let op_scrut = head(args);
                let sty = xa_air_v_op_type(op_scrut, valtbl);
                let scrut_val_p = xa_air_v_type_is_p(sty, "val");
                let rev_rest = reverse(tail(args));
                let def_bref = head(rev_rest);
                let arms = reverse(tail(rev_rest));
                xa_be_a64_emit_switch_arms(bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st)
            }
        } else if (opstr == "ret") {
            xa_be_a64_emit_ret(args, air_fn, ctx, st)
        } else if ((opstr == "tailcall") || (opstr == "tailcall.u")) {
            let cname = xa_air_v_callee_name(args);
            let flbl = xa_be_a64_fn_lbl(cname, fn_lbl_map);
            let tg = xa_be_a64_retguard_code(xa_air_term_attrs(term));
            let st1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_prof_exit(fr, __th_2);
    xa_be_a64_emit_epilogue(fr, __th_3)
};
            if tg.is_none() {
                xa_be_a64_emit(vec![sym("b"), flbl], st1)
            } else {
                let __th_1 = st1;
                let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), 10, flbl], __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("movz"), 11, tg, 0], __th_2);
                xa_be_a64_emit(vec![sym("b"), "rt_tail_guard"], __th_3)
            }
        } else if (opstr == "tailcall.clo") {
            xa_be_a64_emit_tailcall_clo(args, xa_air_term_attrs(term), air_fn, ctx, st)
        } else if (opstr == "tailcall.rt") {
            let rt_name = xa_air_v_callee_name(args);
            let cargs = tail(args);
            let var_p = xa_be_a64_rt_variadic_p(rt_name);
            let tg = xa_be_a64_retguard_code(xa_air_term_attrs(term));
            if al_truthy(var_p) {
                let argc = xa_list_len(cargs);
                let st1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_imm64(0, argc, __th_2);
    let __th_4 = xa_be_a64_emit_argv_ptr(1, argc, fr, __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("bl"), rt_name], __th_5);
    xa_be_a64_scrub_stage_slots(argc, fr, __th_6)
};
                if tg.is_none() {
                    xa_be_a64_emit_mv_fwd_epilogue(fr, st1)
                } else {
                    let __th_1 = st1;
                    let __th_2 = xa_be_a64_emit(vec![sym("movz"), 11, tg, 0], __th_1);
                    let __th_3 = xa_be_a64_emit(vec![sym("bl"), "rt_tail_guard_chk"], __th_2);
                    let __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3);
                    let __th_5 = xa_be_a64_emit_epilogue(fr, __th_4);
                    xa_be_a64_emit(vec![sym("ret")], __th_5)
                }
            } else {
                let st1 = {
    let __th_1 = st;
    let __th_2 = xa_be_a64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
    let __th_3 = xa_be_a64_emit_prof_exit(fr, __th_2);
    xa_be_a64_emit_epilogue(fr, __th_3)
};
                if tg.is_none() {
                    xa_be_a64_emit(vec![sym("b"), rt_name], st1)
                } else {
                    let __th_1 = st1;
                    let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), 10, rt_name], __th_1);
                    let __th_3 = xa_be_a64_emit(vec![sym("movz"), 11, tg, 0], __th_2);
                    xa_be_a64_emit(vec![sym("b"), "rt_tail_guard"], __th_3)
                }
            }
        } else if (opstr == "h.catch-ret") {
            let m = xa_list_len(args);
            if (m == 0) {
                let __th_1 = st;
                let __th_2 = xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("movz"), 0, 7, 0], __th_2);
                xa_be_a64_emit(vec![sym("b"), "rt_unwind_return"], __th_3)
            } else if (m == 1) {
                let __th_1 = st;
                let __th_2 = xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], __th_1);
                let __th_3 = xa_be_a64_load_op_gpr(head(args), 0, loc_map, vmap, fr, true, data_map, __th_2);
                xa_be_a64_emit(vec![sym("b"), "rt_unwind_return"], __th_3)
            } else {
                let lnoa_r = xa_be_a64_new_lbl(".Lcrna_", st);
                let lnoa = head(lnoa_r);
                let st1 = xa_be_a64_store_mv_extra(args, 0, true, loc_map, vmap, fr, data_map, tail(lnoa_r));
                let tret = vec!["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"];
                let mv_pairs = xa_be_a64_mv_reg_pairs_typed(args, tret, true, loc_map, vmap, None, None);
                let movs = (if head(mv_pairs).is_none() { None } else { xa_air_ra_resolve_parcopy(head(mv_pairs), "x16") });
                let __th_1 = (if (pairp(movs) && al_eq(head(movs), sym("err"))) { panic!("{}", concat("A64 catch-ret parcopy err: ", nth(1, movs))) } else { xa_be_a64_emit_parcopy_movs(movs, fr, st1) });
                let __th_2 = xa_be_a64_load_imm_typed_args(tail(mv_pairs), loc_map, vmap, fr, data_map, __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("ldr-x"), 9, 28, 208], __th_2);
                let __th_4 = xa_be_a64_emit(vec![sym("cmp-i"), 9, 0], __th_3);
                let __th_5 = xa_be_a64_emit(vec![sym("bcond"), "eq", "rt_unwind_return"], __th_4);
                let __th_6 = xa_be_a64_emit_load_off(sym("x"), 16, 28, 65496, 17, __th_5);
                let __th_7 = xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_6);
                let __th_8 = xa_be_a64_emit(vec![sym("bcond"), "eq", lnoa], __th_7);
                let __th_9 = xa_be_a64_emit(vec![sym("stp-pre"), 0, 1, 31, -2], __th_8);
                let __th_10 = xa_be_a64_emit(vec![sym("stp-pre"), 2, 3, 31, -2], __th_9);
                let __th_11 = xa_be_a64_emit(vec![sym("stp-pre"), 4, 5, 31, -2], __th_10);
                let __th_12 = xa_be_a64_emit(vec![sym("stp-pre"), 6, 7, 31, -2], __th_11);
                let __th_13 = xa_be_a64_emit(vec![sym("stp-pre"), 9, 30, 31, -2], __th_12);
                let __th_14 = xa_be_a64_emit(vec![sym("ldr-x"), 0, 9, 8], __th_13);
                let __th_15 = xa_be_a64_emit(vec![sym("mov-rr"), 1, 9], __th_14);
                let __th_16 = xa_be_a64_emit(vec![sym("bl"), "rt_arena_unwind_to"], __th_15);
                let __th_17 = xa_be_a64_emit(vec![sym("ldp-post"), 9, 30, 31, 2], __th_16);
                let __th_18 = xa_be_a64_emit(vec![sym("ldp-post"), 6, 7, 31, 2], __th_17);
                let __th_19 = xa_be_a64_emit(vec![sym("ldp-post"), 4, 5, 31, 2], __th_18);
                let __th_20 = xa_be_a64_emit(vec![sym("ldp-post"), 2, 3, 31, 2], __th_19);
                let __th_21 = xa_be_a64_emit(vec![sym("ldp-post"), 0, 1, 31, 2], __th_20);
                let __th_22 = xa_be_a64_emit(vec![sym("lbl"), lnoa], __th_21);
                let __th_23 = xa_be_a64_emit_imm64(16, m, __th_22);
                let __th_24 = xa_be_a64_emit(vec![sym("str-x"), 16, 28, 216], __th_23);
                let __th_25 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 9, 8], __th_24);
                let __th_26 = xa_be_a64_emit(vec![sym("str-x"), 16, 28, 224], __th_25);
                let __th_27 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 9, 0], __th_26);
                let __th_28 = xa_be_a64_emit(vec![sym("str-x"), 16, 28, 208], __th_27);
                let __th_29 = xa_be_a64_emit(vec![sym("ldr-x"), 29, 9, 8], __th_28);
                let __th_30 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 9, 16], __th_29);
                let __th_31 = xa_be_a64_emit(vec![sym("mov-rr"), 31, 16], __th_30);
                let __th_32 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 9, 24], __th_31);
                xa_be_a64_emit(vec![sym("br"), 16], __th_32)
            }
        } else if (opstr == "trap") {
            let kind = xa_air_v_op_arg1(head(args)).to_string();
            if (kind == "user") {
                let targs = tail(args);
                let argc = xa_list_len(targs);
                let __th_1 = st;
                let __th_2 = xa_be_a64_stage_argv_loop(targs, 0, argc, fr, loc_map, vmap, data_map, __th_1);
                let __th_3 = xa_be_a64_emit_imm64(0, argc, __th_2);
                let __th_4 = xa_be_a64_emit_argv_ptr(1, argc, fr, __th_3);
                let __th_5 = xa_be_a64_emit(vec![sym("bl"), "rt_b_error"], __th_4);
                let __th_6 = xa_be_a64_scrub_stage_slots(argc, fr, __th_5);
                xa_be_a64_emit_mv_fwd_epilogue(fr, __th_6)
            } else if ((kind == "i64") && pairp(tail(args))) {
                let __th_1 = st;
                let __th_2 = xa_be_a64_load_op_gpr(nth(1, args), 0, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_a64_emit_trap_call(xa_be_a64_trap_label(kind), fr, __th_2)
            } else {
                xa_be_a64_emit_trap_call(xa_be_a64_trap_label(kind), fr, st)
            }
        } else if (opstr == "unreachable") {
            xa_be_a64_emit_trap_call("rt_err_type", fr, st)
        } else {
            panic!("{}", concat("Unknown AIR terminator in xa_be_a64: ", opstr));
        }
    }
}

/// Gather RA locations, resolved AArch64 operands, and liveness flags for a catch handler block's parameters.
pub fn xa_be_a64_collect_handler_params(params: Val, loc_map: Val, vmap: Val, fr: Val, ra_acc: Val, xl_acc: Val, live_acc: Val) -> Val {
    if params.is_none() {
        vec![reverse(ra_acc), reverse(xl_acc), reverse(live_acc)]
    } else {
        let pname = xa_air_v_param_name(head(params));
        let vid = vmap.get(pname);
        let live_p = xa_be_a64_fr_live_m(fr).contains_key(vid);
        let raloc = loc_map.get(vid);
        let xloc = xa_be_a64_resolve_loc(raloc, fr);
        xa_be_a64_collect_handler_params(tail(params), loc_map, vmap, fr, cons(raloc, ra_acc), cons(xloc, xl_acc), cons(live_p, live_acc))
    }
}

/// Emit catch-handler landing-pad entry: restore all callee-saved GC/raw/FP registers and receive
/// single- or multi-value caught payloads while clearing `[x28 + 224]`.
pub fn xa_be_a64_emit_handler_entry(blk: Val, ctx: Val, st: Val) -> Val {
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let params = xa_air_blk_params(blk);
    let np = xa_list_len(params);
    let s0 = (if al_truthy(xa_be_a64_fr_counted_p(fr)) { xa_be_a64_restore_roots_counted(xa_be_a64_fr_saved_roots(fr), 0, st) } else { xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_raw_offs(fr), st) });
    let st1 = {
    let __th_1 = s0;
    let __th_2 = xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_rawsave(fr), __th_1);
    xa_be_a64_restore_raw_pairs(sym("d"), xa_be_a64_fr_saved_fpsave(fr), __th_2)
};
    if (np == 0) {
        xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], st1)
    } else if (np == 1) {
        let p0 = head(params);
        let pname = xa_air_v_param_name(p0);
        let live0 = xa_be_a64_vname_live_p(pname, vmap, xa_be_a64_fr_live_m(fr));
        let st2 = (if al_truthy(live0) { xa_be_a64_store_gpr(xa_be_a64_vreg_loc(pname, loc_map, vmap, fr), 0, st1) } else { st1 });
        xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], st2)
    } else {
        let hp = xa_be_a64_collect_handler_params(params, loc_map, vmap, fr, None, None, None);
        xa_be_a64_emit_mv_gpr_recv_core(nth(0, hp), nth(1, hp), nth(2, hp), fr, None, st1)
    }
}

pub fn xa_be_a64_bool_join_info(blk: Val, bid: Val, use_cnt_m: Val) -> Val {
    if (bid == 0) {
        None
    } else {
        let battrs = xa_air_blk_attrs(blk);
        if (pairp(battrs) && (al_truthy(xa_air_v_has_attr_p(battrs, "handler")) || al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")))) {
            None
        } else {
            let params = xa_air_blk_params(blk);
            let tm = xa_air_blk_term(blk);
            if (params.is_none() || pairp(tail(params)) || tm.is_none() || (!(xa_air_term_op(tm).to_string() == "br"))) {
                None
            } else {
                let p0 = head(params);
                let pname = xa_air_v_param_name(p0);
                let pty = xa_air_v_param_type(p0);
                let bname = xa_air_blk_name(blk);
                let targs = xa_air_term_args(tm);
                let tc = head(targs);
                let tbref = nth(1, targs);
                let fbref = nth(2, targs);
                let insts = xa_air_blk_insts(blk);
                let ni = xa_air_v_ninsts(insts);
                if (al_truthy(xa_air_v_type_is_p(pty, "val")) || (!(al_eq(xa_air_v_op_tag(tc), sym("var")))) || (!(use_cnt_m.get(pname) == 1)) || (xa_air_v_op_arg1(tbref) == bname) || (xa_air_v_op_arg1(fbref) == bname)) {
                    None
                } else {
                    let cname = xa_air_v_op_arg1(tc);
                    if ((ni == 0) && (cname == pname)) {
                        vec![tbref, fbref]
                    } else if (ni == 1) {
                        let ins0 = xa_air_v_inst_at(insts, 0);
                        let op0 = xa_air_inst_op(ins0).to_string();
                        let d0s = xa_air_inst_dsts(ins0);
                        let a0s = xa_air_inst_args(ins0);
                        if (!(pairp(d0s) && tail(d0s).is_none() && (xa_air_v_dst_name(head(d0s)) == cname) && (use_cnt_m.get(cname) == 1))) {
                            None
                        } else if (((op0 == "l.ne") || (op0 == "l.eq")) && al_truthy({
    let x0 = nth(0, a0s);
    let x1 = nth(1, a0s);
    ((al_eq(xa_air_v_op_tag(x0), sym("var")) && ((xa_air_v_op_arg1(x0) == pname) && (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) && (xa_air_v_op_arg1(x1) == 0)))) || (al_eq(xa_air_v_op_tag(x1), sym("var")) && ((xa_air_v_op_arg1(x1) == pname) && (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) && (xa_air_v_op_arg1(x0) == 0)))))
})) {
                            if (op0 == "l.eq") {
                                vec![fbref, tbref]
                            } else {
                                vec![tbref, fbref]
                            }
                        } else if (al_truthy(xa_air_v_type_is_p(pty, "b1")) && (op0 == "l.and") && al_truthy({
    let x0 = nth(0, a0s);
    let x1 = nth(1, a0s);
    ((al_eq(xa_air_v_op_tag(x0), sym("var")) && ((xa_air_v_op_arg1(x0) == pname) && (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) && (xa_air_v_op_arg1(x1) == 1)))) || (al_eq(xa_air_v_op_tag(x1), sym("var")) && ((xa_air_v_op_arg1(x1) == pname) && (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) && (xa_air_v_op_arg1(x0) == 1)))))
})) {
                            vec![tbref, fbref]
                        } else if (al_truthy(xa_air_v_type_is_p(pty, "b1")) && (op0 == "l.zext")) {
                            let has_ty = (pairp(a0s) && al_eq(xa_air_v_op_tag(head(a0s)), sym("imm-type")));
                            let s0 = (if al_truthy(has_ty) { nth(1, a0s) } else { head(a0s) });
                            if (al_eq(xa_air_v_op_tag(s0), sym("var")) && (xa_air_v_op_arg1(s0) == pname)) {
                                vec![tbref, fbref]
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }
}

pub fn xa_be_a64_build_bool_joins(blks: Val, i: Val, n: Val, use_cnt_m: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let info = xa_be_a64_bool_join_info(blk, i, use_cnt_m);
        xa_be_a64_build_bool_joins(blks, al_wrap((i + 1)), n, use_cnt_m, (if info.is_none() { m } else { map_put(m, xa_air_blk_name(blk), info) }))
    }
}

pub fn xa_be_a64_resolve_bref(bref: Val, bjoin_m: Val, hops: Val) -> Val {
    if ((hops <= 0) || bjoin_m.is_none()) {
        bref
    } else {
        let bname = xa_air_v_op_arg1(bref);
        let bargs = xa_air_v_op_arg2(bref);
        let ent = (if (pairp(bargs) && tail(bargs).is_none()) { bjoin_m.get(bname) } else { None });
        if ((!ent.is_none()) && al_eq(xa_air_v_op_tag(head(bargs)), sym("imm-i"))) {
            let nxt = (if (xa_air_v_op_arg1(head(bargs)) == 0) { nth(1, ent) } else { nth(0, ent) });
            xa_be_a64_resolve_bref(nxt, bjoin_m, al_wrap((hops - 1)))
        } else {
            bref
        }
    }
}

pub fn xa_be_a64_norm_term_bjoin(term: Val, bjoin_m: Val) -> Val {
    if (term.is_none() || bjoin_m.is_none() || (!(xa_air_term_op(term).to_string() == "jump"))) {
        term
    } else {
        let bref = head(xa_air_term_args(term));
        let bname = xa_air_v_op_arg1(bref);
        let bargs = xa_air_v_op_arg2(bref);
        let ent = (if (pairp(bargs) && tail(bargs).is_none()) { bjoin_m.get(bname) } else { None });
        if ent.is_none() {
            term
        } else {
            let a0 = head(bargs);
            if al_eq(xa_air_v_op_tag(a0), sym("var")) {
                xa_air_mk_term(sym("br"), vec![a0, xa_be_a64_resolve_bref(nth(0, ent), bjoin_m, 5), xa_be_a64_resolve_bref(nth(1, ent), bjoin_m, 5)], None, None)
            } else if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) {
                xa_air_mk_term(sym("jump"), vec![xa_be_a64_resolve_bref(bref, bjoin_m, 6)], None, None)
            } else {
                term
            }
        }
    }
}

pub fn xa_be_a64_fusible_load_zext_p(ins0: Val, ins1: Val, use_cnt_m: Val) -> Val {
    let op1 = xa_air_inst_op(ins1).to_string();
    if (!(op1 == "l.zext")) {
        None
    } else {
        let op0 = xa_air_inst_op(ins0).to_string();
        if (!((op0 == "l.load") || (op0 == "l.load.imm") || (op0 == "l.load.vol") || (op0 == "l.load.acq") || (op0 == "l.load.sc") || (op0 == "l.loadx"))) {
            None
        } else {
            let d0s = xa_air_inst_dsts(ins0);
            let d1s = xa_air_inst_dsts(ins1);
            if (!(pairp(d0s) && tail(d0s).is_none() && pairp(d1s) && tail(d1s).is_none())) {
                None
            } else {
                let ld0 = head(d0s);
                let vname = xa_air_v_dst_name(ld0);
                let dty0 = xa_air_v_dst_type(ld0).to_string();
                let args0 = xa_air_inst_args(ins0);
                let has_ty0 = (pairp(args0) && al_eq(xa_air_v_op_tag(head(args0)), sym("imm-type")));
                let mty0 = (if al_truthy(has_ty0) { xa_air_v_op_arg1(head(args0)).to_string() } else { dty0 });
                let args1 = xa_air_inst_args(ins1);
                let has_ty1 = (pairp(args1) && al_eq(xa_air_v_op_tag(head(args1)), sym("imm-type")));
                let src1 = (if al_truthy(has_ty1) { nth(1, args1) } else { head(args1) });
                let dty1 = xa_air_v_dst_type(head(d1s)).to_string();
                ((use_cnt_m.get(vname) == 1) && (al_eq(xa_air_v_op_tag(src1), sym("var")) && ((xa_air_v_op_arg1(src1) == vname) && (((mty0 == "i8") && ((dty0 == "i8") && ((dty1 == "i64") || ((dty1 == "i32") || (dty1 == "i16"))))) || (((mty0 == "i16") && ((dty0 == "i16") && ((dty1 == "i64") || (dty1 == "i32")))) || ((mty0 == "i32") && ((dty0 == "i32") && (dty1 == "i64"))))))))
            }
        }
    }
}

/// Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
pub fn xa_be_a64_lower_blk_insts(insts: Val, i: Val, n: Val, bstart: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        if ((al_wrap((i + 1)) < n) && al_truthy(xa_be_a64_fusible_load_zext_p(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), al_at(ctx, 8)))) {
            let ins1 = xa_air_v_inst_at(insts, al_wrap((i + 1)));
            let op0 = xa_air_inst_op(ins).to_string();
            let zd0 = head(xa_air_inst_dsts(ins1));
            let zd0_xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(zd0), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4));
            let dty0 = xa_air_v_dst_type(head(xa_air_inst_dsts(ins)));
            let st1 = (if (op0 == "l.loadx") { xa_be_a64_emit_loadx_ex(zd0_xloc, xa_air_inst_args(ins), dty0, true, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st) } else { xa_be_a64_emit_load_ex(zd0_xloc, xa_air_inst_args(ins), dty0, ((op0 == "l.load.acq") || (op0 == "l.load.sc")), true, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st) });
            xa_be_a64_lower_blk_insts(insts, al_wrap((i + 2)), n, bstart, air_fn, ctx, st1)
        } else {
            let ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))));
            let st1 = xa_be_a64_lower_inst(ins, ipos, air_fn, ctx, st);
            xa_be_a64_lower_blk_insts(insts, al_wrap((i + 1)), n, bstart, air_fn, ctx, st1)
        }
    }
}

/// Emit all blocks in hot-before-cold order with sandbox loop-header fuel checks, handler entries, and branch fusion.
pub fn xa_be_a64_lower_blks_loop(ord: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if ord.is_none() {
        st
    } else {
        let bid = head(ord);
        let next_bid = (if pairp(tail(ord)) { head(tail(ord)) } else { None });
        let blk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), bid);
        let blbl = (al_at(ctx, 6)).get(bid);
        let ivinfo = xa_air_ra_res_ivinfo(al_at(ctx, 5));
        let bsh = xa_air_ra_ivinfo_blk_spans(ivinfo).get(bid);
        let bstart = (if bsh.is_none() { 0 } else { head(bsh) });
        let st0 = xa_be_a64_emit(vec![sym("lbl"), blbl], st);
        let battrs = xa_air_blk_attrs(blk);
        let lh_tick_p = (if al_truthy(xa_cmod_sandbox_p(nth(2, st0))) { (if pairp(battrs) { (if al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")) { (!(al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "noguard")))) } else { None }) } else { None }) } else { None });
        let st0b = (if al_truthy(lh_tick_p) { xa_be_a64_emit_sb_fuel(st0) } else { st0 });
        let handler_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "handler") } else { None });
        let st1 = (if al_truthy(handler_p) { xa_be_a64_emit_handler_entry(blk, ctx, st0b) } else { st0b });
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let orig_term = xa_air_blk_term(blk);
        let term = xa_be_a64_norm_term_bjoin(orig_term, al_at(ctx, 9));
        let from_bjoin_p = (!(al_eq(term, orig_term)));
        let tbz_m = xa_be_a64_match_tbz_br_ex(insts, ni, term, al_at(ctx, 8), air_fn, al_at(ctx, 7), from_bjoin_p);
        let tst_m = (if tbz_m.is_none() { xa_be_a64_match_tst_br_ex(insts, ni, term, al_at(ctx, 8), ctx, air_fn, from_bjoin_p) } else { None });
        let fuse_p = (if (tbz_m.is_none() && tst_m.is_none()) { xa_be_a64_fusible_br_p_ex(insts, ni, term, al_at(ctx, 8), air_fn, al_at(ctx, 7), from_bjoin_p) } else { None });
        let emit_n = (if ((!tbz_m.is_none()) || (!tst_m.is_none())) { al_wrap((ni - 2)) } else { (if al_truthy(fuse_p) { al_wrap((ni - 1)) } else { ni }) });
        let st2 = xa_be_a64_lower_blk_insts(insts, 0, emit_n, bstart, air_fn, ctx, st1);
        let st3 = (if (!tbz_m.is_none()) { xa_be_a64_lower_tbz_br(nth(0, tbz_m), nth(1, tbz_m), nth(2, tbz_m), bid, term, next_bid, air_fn, ctx, st2) } else { (if (!tst_m.is_none()) { xa_be_a64_lower_tst_br(tst_m, bid, term, next_bid, air_fn, ctx, st2) } else { (if al_truthy(fuse_p) { xa_be_a64_lower_fused_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) } else { xa_be_a64_lower_term(bid, term, next_bid, air_fn, ctx, st2) }) }) });
        xa_be_a64_lower_blks_loop(tail(ord), air_fn, ctx, st3)
    }
}

/// Defer non-entry `cold` blocks after hot blocks to improve I-cache locality and keep branches short.
pub fn xa_be_a64_partition_cold_order_ex(ord: Val, blks: Val, bjoin_m: Val, hot_acc: Val, cold_acc: Val) -> Val {
    if ord.is_none() {
        xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    } else {
        let bid = head(ord);
        let blk = xa_air_v_blk_at(blks, bid);
        let cold_p = (if (!(bid == 0)) { al_or((if pairp(xa_air_blk_attrs(blk)) { xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold") } else { None }), || ((!bjoin_m.is_none()) && bjoin_m.contains_key(xa_air_blk_name(blk)))) } else { None });
        if al_truthy(cold_p) {
            xa_be_a64_partition_cold_order_ex(tail(ord), blks, bjoin_m, hot_acc, cons(bid, cold_acc))
        } else {
            xa_be_a64_partition_cold_order_ex(tail(ord), blks, bjoin_m, cons(bid, hot_acc), cold_acc)
        }
    }
}

pub fn xa_be_a64_partition_cold_order(ord: Val, blks: Val, hot_acc: Val, cold_acc: Val) -> Val {
    xa_be_a64_partition_cold_order_ex(ord, blks, None, hot_acc, cold_acc)
}

/// Pre-allocate a unique local label for every block id in the function.
pub fn xa_be_a64_alloc_blk_lbls(i: Val, n: Val, lbl_map: Val, cmod: Val) -> Val {
    if (i >= n) {
        cons(lbl_map, cmod)
    } else {
        let lp = xa_cmod_label(".Lb_", cmod);
        xa_be_a64_alloc_blk_lbls(al_wrap((i + 1)), n, map_put(lbl_map, i, head(lp)), tail(lp))
    }
}

/// Check that an IR immediate operand is an exact fixnum (rejecting floats and out-of-range BigInts).
pub fn xa_be_a64_chk_fx_p(x: Val) -> Val {
    (if numberp(x) { (if (!f64p(x)) { xa_be_a64_fixnum_fits(x) } else { None }) } else { None })
}

/// Validate that an IR register operand is an integer in 0..31.
pub fn xa_be_a64_chk_reg31_p(r: Val) -> Val {
    (if al_truthy(xa_be_a64_chk_fx_p(r)) { ((r >= 0) && (r <= 31)) } else { None })
}

/// Validate that an IR GPR operand is in 0..30 (rejecting SP/XZR=31 where disallowed, e.g. `cbz`/`tbz`).
pub fn xa_be_a64_chk_gpr30_p(r: Val) -> Val {
    (if al_truthy(xa_be_a64_chk_fx_p(r)) { ((r >= 0) && (r <= 30)) } else { None })
}

/// Validate that a condition code string is a legal ARMv8 condition mnemonic.
pub fn xa_be_a64_chk_cc_p(cc: Val) -> Val {
    (stringp(cc) && ((cc == "eq") || ((cc == "e") || ((cc == "ne") || ((cc == "cs") || ((cc == "hs") || ((cc == "ae") || ((cc == "cc") || ((cc == "lo") || ((cc == "b") || ((cc == "mi") || ((cc == "s") || ((cc == "pl") || ((cc == "ns") || ((cc == "vs") || ((cc == "o") || ((cc == "vc") || ((cc == "no") || ((cc == "hi") || ((cc == "a") || ((cc == "ls") || ((cc == "be") || ((cc == "ge") || ((cc == "lt") || ((cc == "l") || ((cc == "gt") || ((cc == "g") || ((cc == "le") || (cc == "al")))))))))))))))))))))))))))))
}

/// Validate one emitted AArch64 IR instruction's mnemonic, register ranges, immediate widths,
/// scaled alignment, and ARMv8 constraints (such as `stlxr` status reg != value/base reg).
pub fn xa_be_a64_chk_one_inst(ins: Val, idx: Val, errs: Val) -> Val {
    if (!pairp(ins)) {
        cons(concat("non-pair A64 IR instruction at #", idx.to_string()), errs)
    } else {
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            if (nth(1, ins)).is_none() {
                cons(concat("missing label name at #", idx.to_string()), errs)
            } else {
                errs
            }
        } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movk") || __xar_case_k == sym("movn") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) && (nth(2, ins) >= 0) && (nth(2, ins) <= 65535) && al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) && (nth(3, ins) >= 0) && (nth(3, ins) <= 3)) {
                errs
            } else {
                cons(concat("invalid movw operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("cnt-8b") || __xar_case_k == sym("addv-8b") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("stlr-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("tst-r") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid 2-reg operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && (!(nth(1, ins) == nth(2, ins))) && (!(nth(1, ins) == nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid stlxr operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("and-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid 3-reg operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("sub-r-lsl") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) && (nth(4, ins) >= 0) && (nth(4, ins) <= 63)) {
                errs
            } else {
                cons(concat("invalid shifted 3-reg operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("msub") || __xar_case_k == sym("madd") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmadd-s") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(4, ins)))) {
                errs
            } else {
                cons(concat("invalid 4-reg operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("add-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) && (nth(3, ins) >= 0) && (nth(3, ins) <= 4095)) {
                errs
            } else {
                cons(concat("invalid imm12 operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) && (nth(2, ins) >= 0) && (nth(2, ins) <= 4095)) {
                errs
            } else {
                cons(concat("invalid cmp-i operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("ror-i32") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) && (nth(3, ins) >= 0) && (nth(3, ins) <= 31)) {
                errs
            } else {
                cons(concat("invalid ror-i32 operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) && (nth(3, ins) >= 0) && (nth(3, ins) <= 63) && al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) && (nth(4, ins) >= 0) && (nth(4, ins) <= 63)) {
                errs
            } else {
                cons(concat("invalid bitfield operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) && (nth(2, ins) >= 0) && (nth(2, ins) <= 63) && al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) && (nth(3, ins) >= 0) && (nth(3, ins) <= 63)) {
                errs
            } else {
                cons(concat("invalid tst-bm operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("csel") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_cc_p(nth(4, ins)))) {
                errs
            } else {
                cons(concat("invalid csel operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("cset") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_cc_p(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid cset operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("stur-q") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) && (nth(3, ins) >= -256) && (nth(3, ins) <= 255)) {
                errs
            } else {
                cons(concat("invalid unscaled mem simm9 operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("str-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("str-q") {
            let sc = (if (al_eq(op, sym("ldr-x")) || al_eq(op, sym("str-x")) || al_eq(op, sym("ldr-d")) || al_eq(op, sym("str-d"))) { 8 } else { (if (al_eq(op, sym("ldr-w")) || al_eq(op, sym("str-w")) || al_eq(op, sym("ldrsw-x")) || al_eq(op, sym("ldr-s")) || al_eq(op, sym("str-s"))) { 4 } else { (if (al_eq(op, sym("ldr-h")) || al_eq(op, sym("str-h")) || al_eq(op, sym("ldrsh-x"))) { 2 } else { (if (al_eq(op, sym("ldr-q")) || al_eq(op, sym("str-q"))) { 16 } else { 1 }) }) }) });
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) && (nth(3, ins) >= 0) && (nth(3, ins) <= al_wrap((4095 * sc))) && (al_mod(nth(3, ins), sc) == 0)) {
                errs
            } else {
                cons(concat("invalid scaled mem operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rq") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) && ((nth(4, ins) == 0) || (nth(4, ins) == 1))) {
                errs
            } else {
                cons(concat("invalid reg-offset mem operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("ldp-off") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) && (nth(4, ins) >= -64) && (nth(4, ins) <= 63)) {
                errs
            } else {
                cons(concat("invalid stp/ldp pair operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("b") || __xar_case_k == sym("bl") {
            if (nth(1, ins)).is_none() {
                cons(concat("missing branch target at #", idx.to_string()), errs)
            } else {
                errs
            }
        } else if __xar_case_k == sym("bcond") {
            if (al_truthy(xa_be_a64_chk_cc_p(nth(1, ins))) && (!(nth(2, ins)).is_none())) {
                errs
            } else {
                cons(concat("invalid bcond operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") {
            if (al_truthy(xa_be_a64_chk_gpr30_p(nth(1, ins))) && (!(nth(2, ins)).is_none())) {
                errs
            } else {
                cons(concat("invalid cbz/cbnz operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
            if (al_truthy(xa_be_a64_chk_gpr30_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) && (nth(2, ins) >= 0) && (nth(2, ins) <= 63) && (!(nth(3, ins)).is_none())) {
                errs
            } else {
                cons(concat("invalid tbz/tbnz operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("adr-lbl") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && (!(nth(2, ins)).is_none())) {
                errs
            } else {
                cons(concat("invalid adr-lbl operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("br") || __xar_case_k == sym("blr") || __xar_case_k == sym("msr-tpidr") || __xar_case_k == sym("mrs-tpidr") || __xar_case_k == sym("mrs-cntvct") || __xar_case_k == sym("dc-cvau") || __xar_case_k == sym("ic-ivau") || __xar_case_k == sym("mrs-ctr-el0") {
            if al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) {
                errs
            } else {
                cons(concat("invalid single-reg operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("ret") || __xar_case_k == sym("nop") || __xar_case_k == sym("dmb-ish") || __xar_case_k == sym("dsb-ish") || __xar_case_k == sym("isb") || __xar_case_k == sym("yield") || __xar_case_k == sym("clrex") {
            errs
        } else if __xar_case_k == sym("svc") || __xar_case_k == sym("brk") {
            if (al_truthy(xa_be_a64_chk_fx_p(nth(1, ins))) && (nth(1, ins) >= 0) && (nth(1, ins) <= 65535)) {
                errs
            } else {
                cons(concat("invalid svc/brk imm at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("v-add") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-orr") {
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(4, ins)))) {
                errs
            } else {
                cons(concat("invalid NEON 3-reg operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid NEON 2-reg operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-dup-gpr") {
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid NEON arrangement/register operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") {
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) && (nth(4, ins) >= 1) && (nth(4, ins) <= xa_be_a64_v_arr_ebits(nth(1, ins)))) {
                errs
            } else {
                cons(concat("invalid NEON shift operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("v-dup-elt") {
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) && al_truthy(xa_be_a64_chk_v_lane_p(xa_be_a64_v_arr_ebits(nth(1, ins)), nth(4, ins)))) {
                errs
            } else {
                cons(concat("invalid NEON dup-element operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") {
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) && al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) && al_truthy(xa_be_a64_chk_v_lane_p({
    let __xar_case_k_2 = op;
    if __xar_case_k_2 == sym("v-umov-b") || __xar_case_k_2 == sym("v-smov-b") {
        8
    } else if __xar_case_k_2 == sym("v-umov-h") || __xar_case_k_2 == sym("v-smov-h") {
        16
    } else if __xar_case_k_2 == sym("v-dup-s") || __xar_case_k_2 == sym("v-umov-s") || __xar_case_k_2 == sym("v-smov-s") {
        32
    } else {
        64
    }
}, nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid NEON lane-move operand at #", idx.to_string()), errs)
            }
        } else if __xar_case_k == sym("v-movi0") {
            if al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) {
                errs
            } else {
                cons(concat("invalid NEON movi operand at #", idx.to_string()), errs)
            }
        } else {
            cons(concat("unknown A64 mnemonic at #", idx.to_string(), ": ", op.to_string()), errs)
        }
    }
}

/// Whether `arr` is a NEON arrangement symbol the vector mnemonic `op` accepts (the encodable forms of
/// xa-be-a64-inst-word: FP ops s2/s4/d2, MUL/MLA no d2, across-lanes no s2/d2, ORR b8/b16).
pub fn xa_be_a64_chk_v_arr_p(op: Val, arr: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fcmeq") {
        (al_eq(arr, sym("s2")) || (al_eq(arr, sym("s4")) || al_eq(arr, sym("d2"))))
    } else if __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") {
        (al_eq(arr, sym("b8")) || (al_eq(arr, sym("b16")) || (al_eq(arr, sym("h4")) || (al_eq(arr, sym("h8")) || (al_eq(arr, sym("s2")) || al_eq(arr, sym("s4")))))))
    } else if __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") {
        (al_eq(arr, sym("b8")) || (al_eq(arr, sym("b16")) || (al_eq(arr, sym("h4")) || (al_eq(arr, sym("h8")) || al_eq(arr, sym("s4"))))))
    } else if __xar_case_k == sym("v-orr") {
        (al_eq(arr, sym("b8")) || al_eq(arr, sym("b16")))
    } else {
        (al_eq(arr, sym("b8")) || (al_eq(arr, sym("b16")) || (al_eq(arr, sym("h4")) || (al_eq(arr, sym("h8")) || (al_eq(arr, sym("s2")) || (al_eq(arr, sym("s4")) || al_eq(arr, sym("d2"))))))))
    }
}

/// Whether `idx` is a valid lane index of a 128-bit register for `ebits`-wide elements (compared directly against
/// the last lane, so no product can wrap).
pub fn xa_be_a64_chk_v_lane_p(ebits: Val, idx: Val) -> Val {
    (if al_truthy(xa_be_a64_chk_fx_p(idx)) { ((idx >= 0) && (idx <= {
    match ebits {
        8 => {
            15
        }
        16 => {
            7
        }
        32 => {
            3
        }
        64 => {
            1
        }
        _ => {
            -1
        }
    }
})) } else { None })
}

/// Detect negative `[x29 - k]` frame accesses or `sub x29` instructions (illegal in frameless leaves).
pub fn xa_be_a64_chk_neg_fp_p(ins: Val) -> Val {
    if (!pairp(ins)) {
        None
    } else {
        let op = head(ins);
        al_or((if (al_eq(op, sym("ldur-x")) || al_eq(op, sym("stur-x")) || al_eq(op, sym("ldur-w")) || al_eq(op, sym("stur-w")) || al_eq(op, sym("ldursw-x")) || al_eq(op, sym("ldur-h")) || al_eq(op, sym("stur-h")) || al_eq(op, sym("ldursh-x")) || al_eq(op, sym("ldur-b")) || al_eq(op, sym("stur-b")) || al_eq(op, sym("ldursb-x")) || al_eq(op, sym("ldur-d")) || al_eq(op, sym("stur-d")) || al_eq(op, sym("ldur-s")) || al_eq(op, sym("stur-s")) || al_eq(op, sym("ldur-q")) || al_eq(op, sym("stur-q"))) { (if (nth(2, ins) == 29) { (if al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) { (nth(3, ins) < 0) } else { None }) } else { None }) } else { None }), || ((al_eq(op, sym("sub-i")) || al_eq(op, sym("sub-i12"))) && (nth(2, ins) == 29)))
    }
}

/// Scan an emitted AArch64 IR list for negative `x29` frame accesses to trigger 2-pass frameless retry.
pub fn xa_be_a64_ir_uses_neg_fp_p(ir: Val) -> Val {
    if ir.is_none() {
        None
    } else if al_truthy(xa_be_a64_chk_neg_fp_p(head(ir))) {
        true
    } else {
        xa_be_a64_ir_uses_neg_fp_p(tail(ir))
    }
}

/// Track constant `movz`/`movk` values loaded into `x16` so the checker can verify the `[x29 - 8]` GC slot count.
pub fn xa_be_a64_chk_update_x16(ins: Val, cur_x16: Val) -> Val {
    let op = (if pairp(ins) { head(ins) } else { None });
    if (al_eq(op, sym("movz")) && (nth(1, ins) == 16) && numberp(nth(2, ins)) && (!(f64p(nth(2, ins)))) && numberp(nth(3, ins)) && (!(f64p(nth(3, ins))))) {
        (nth(2, ins) * {
    match nth(3, ins) {
        0 => {
            1
        }
        1 => {
            65536
        }
        2 => {
            4294967296
        }
        _ => {
            281474976710656
        }
    }
})
    } else if (al_eq(op, sym("movk")) && (nth(1, ins) == 16) && numberp(cur_x16) && (!f64p(cur_x16)) && numberp(nth(2, ins)) && (!(f64p(nth(2, ins)))) && numberp(nth(3, ins)) && (!(f64p(nth(3, ins))))) {
        (cur_x16 + (nth(2, ins) * {
    match nth(3, ins) {
        0 => {
            1
        }
        1 => {
            65536
        }
        2 => {
            4294967296
        }
        _ => {
            281474976710656
        }
    }
}))
    } else if (al_eq(op, sym("movn")) && (nth(1, ins) == 16)) {
        -1
    } else if ((al_eq(op, sym("mov-rr")) || al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x")) || al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i")) || al_eq(op, sym("add-r")) || al_eq(op, sym("sub-r")) || al_eq(op, sym("adr-lbl"))) && (nth(1, ins) == 16)) {
        None
    } else {
        cur_x16
    }
}

/// Single-pass IR scanner verifying instruction legality, `[x28+504]` stack guard, `stp`/`mov x29, sp` order,
/// counted `[x29-8]` header value, negative-fp accesses, and local label definitions/references.
pub fn xa_be_a64_chk_scan_loop(xs: Val, idx: Val, has_guard: Val, has_stp: Val, has_movfp: Val, x16_val: Val, n_hdr: Val, uses_neg_fp: Val, defined_lbls: Val, ref_lbls: Val, errs: Val) -> Val {
    if xs.is_none() {
        vec![has_guard, has_stp, has_movfp, n_hdr, defined_lbls, ref_lbls, errs, uses_neg_fp]
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { None });
        let e1 = xa_be_a64_chk_one_inst(ins, idx, errs);
        let hg1 = (if al_truthy(has_guard) { has_guard } else { (pairp(tail(xs)) && (pairp(tail(tail(xs))) && ((ins == vec![sym("ldr-x"), 16, 28, 504]) && ((head(tail(xs)) == vec![sym("cmp-sp"), 31, 16]) && (head(tail(tail(xs))) == vec![sym("bcond"), "ls", "rt_sb_stack_err"]))))) });
        let hstp = (if al_truthy(has_stp) { has_stp } else { (ins == vec![sym("stp-pre"), 29, 30, 31, -2]) });
        let hmfp = (if al_truthy(has_movfp) { has_movfp } else { (if al_truthy(has_stp) { (ins == vec![sym("mov-rr"), 29, 31]) } else { None }) });
        let unfp = (if al_truthy(uses_neg_fp) { uses_neg_fp } else { xa_be_a64_chk_neg_fp_p(ins) });
        let nx16 = xa_be_a64_chk_update_x16(ins, x16_val);
        let n1 = (if (n_hdr.is_none() && (ins == vec![sym("stur-x"), 16, 29, -8]) && numberp(x16_val)) { x16_val } else { n_hdr });
        let dl1 = (if al_eq(op, sym("lbl")) { map_put(defined_lbls, nth(1, ins), true) } else { defined_lbls });
        let rl1 = (if (al_eq(op, sym("b")) || al_eq(op, sym("bl"))) { cons(nth(1, ins), ref_lbls) } else { (if (al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) { cons(nth(2, ins), ref_lbls) } else { (if (al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) { cons(nth(3, ins), ref_lbls) } else { ref_lbls }) }) });
        xa_be_a64_chk_scan_loop(tail(xs), al_wrap((idx + 1)), hg1, hstp, hmfp, nx16, n1, unfp, dl1, rl1, e1)
    }
}

/// Verify that every numeric or `.La_*` local branch target referenced in the IR is defined.
pub fn xa_be_a64_chk_local_refs(refs: Val, defined_lbls: Val, errs: Val) -> Val {
    if refs.is_none() {
        errs
    } else {
        let lbl = head(refs);
        if ((numberp(lbl) || (stringp(lbl) && (lbl.len() >= 4) && ((&lbl[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == ".La_"))) && (!defined_lbls.contains_key(lbl))) {
            xa_be_a64_chk_local_refs(tail(refs), defined_lbls, cons(concat("undefined local A64 label: ", lbl.to_string()), errs))
        } else {
            xa_be_a64_chk_local_refs(tail(refs), defined_lbls, errs)
        }
    }
}

/// Run post-emission structural verification on a compiled AArch64 IR function.
pub fn xa_be_a64_check_ir_opts(a64_ir_list: Val, counted_p: Val, n_gc_slots: Val, noguard_p: Val) -> Val {
    if (a64_ir_list.is_none() || (!pairp(head(a64_ir_list))) || (!(al_eq(head(head(a64_ir_list)), sym("lbl"))))) {
        cons(None, vec!["a64-ir-list must start with (lbl fn-lbl)"])
    } else {
        let sr = xa_be_a64_chk_scan_loop(a64_ir_list, 0, None, None, None, None, None, None, HashMap::new(), None, None);
        let has_guard = nth(0, sr);
        let has_stp = nth(1, sr);
        let has_movfp = nth(2, sr);
        let n_hdr = nth(3, sr);
        let def_lbls = nth(4, sr);
        let ref_lbls = nth(5, sr);
        let e0 = nth(6, sr);
        let uses_neg_fp = nth(7, sr);
        let e1 = (if (al_truthy(noguard_p) || al_truthy(has_guard)) { e0 } else { cons("missing entry stack guard ([x28 + 504])", e0) });
        let e1b = (if (al_truthy(uses_neg_fp) && (!(al_truthy(has_stp) && al_truthy(has_movfp)))) { cons("frameless function accesses negative [x29 - k] frame offset", e1) } else { e1 });
        let e2 = (if al_truthy(counted_p) { (if (!(al_truthy(has_stp) && al_truthy(has_movfp))) { cons("counted frame missing stp x29,x30,[sp,#-16]!; mov x29,sp", e1b) } else { (if (n_hdr.is_none() || (n_hdr < n_gc_slots)) { cons("counted frame [x29-8] header missing or smaller than n-gc-slots", e1b) } else { e1b }) }) } else { e1b });
        let e3 = xa_be_a64_chk_local_refs(ref_lbls, def_lbls, e2);
        let final_errs = reverse(e3);
        cons(final_errs.is_none(), final_errs)
    }
}

/// Run post-emission AArch64 IR verification with stack-guard checking enabled.
pub fn xa_be_a64_check_ir(a64_ir_list: Val, counted_p: Val, n_gc_slots: Val) -> Val {
    xa_be_a64_check_ir_opts(a64_ir_list, counted_p, n_gc_slots, None)
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one AArch64 IR list.
pub fn xa_be_a64_blk_has_fp_get_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy({
    let op = xa_air_inst_op(xa_air_v_inst_at(insts, i));
    (al_eq(op, sym("l.fp.get")) || (op == "l.fp.get"))
}) {
        true
    } else {
        xa_be_a64_blk_has_fp_get_p(insts, al_wrap((i + 1)), n)
    }
}

pub fn xa_be_a64_fn_has_jtbl_or_fp_p(blks: Val, i: Val, n: Val, has_sw: Val, has_fp: Val) -> Val {
    if (i >= n) {
        cons(has_sw, has_fp)
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let tm = xa_air_blk_term(blk);
        let sw1 = (if al_truthy(has_sw) { has_sw } else { ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "switch")) });
        let insts = xa_air_blk_insts(blk);
        let fp1 = (if al_truthy(has_fp) { has_fp } else { xa_be_a64_blk_has_fp_get_p(insts, 0, xa_air_v_ninsts(insts)) });
        xa_be_a64_fn_has_jtbl_or_fp_p(blks, al_wrap((i + 1)), n, sw1, fp1)
    }
}

pub fn xa_be_a64_ins_fp_below_p(ins: Val, limit: Val) -> Val {
    if (!pairp(ins)) {
        None
    } else {
        let op = head(ins);
        if (al_eq(op, sym("ldur-x")) || al_eq(op, sym("stur-x")) || al_eq(op, sym("ldur-w")) || al_eq(op, sym("stur-w")) || al_eq(op, sym("ldursw-x")) || al_eq(op, sym("ldur-h")) || al_eq(op, sym("stur-h")) || al_eq(op, sym("ldursh-x")) || al_eq(op, sym("ldur-b")) || al_eq(op, sym("stur-b")) || al_eq(op, sym("ldursb-x")) || al_eq(op, sym("ldur-d")) || al_eq(op, sym("stur-d")) || al_eq(op, sym("ldur-s")) || al_eq(op, sym("stur-s")) || al_eq(op, sym("ldur-q")) || al_eq(op, sym("stur-q"))) {
            (if (nth(2, ins) == 29) { (if al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) { (nth(3, ins) < limit) } else { None }) } else { None })
        } else if (al_eq(op, sym("stp-off")) || al_eq(op, sym("ldp-off"))) {
            (if (nth(3, ins) == 29) { (if al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) { (al_wrap((nth(4, ins) * 8)) < limit) } else { None }) } else { None })
        } else if al_eq(op, sym("sub-i")) {
            (if (nth(2, ins) == 29) { (if al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) { (al_wrap((0 - nth(3, ins))) < limit) } else { None }) } else { None })
        } else if (al_eq(op, sym("sub-i12")) || al_eq(op, sym("sub-r")) || al_eq(op, sym("add-r"))) {
            (nth(2, ins) == 29)
        } else {
            None
        }
    }
}

pub fn xa_be_a64_ir_uses_fp_below_p(ir: Val, limit: Val) -> Val {
    if ir.is_none() {
        None
    } else if al_truthy(xa_be_a64_ins_fp_below_p(head(ir), limit)) {
        true
    } else {
        xa_be_a64_ir_uses_fp_below_p(tail(ir), limit)
    }
}

pub fn xa_be_a64_patch_prologue_sub_sp(xs: Val, old_tot: Val, new_tot: Val, seen_fp: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (al_truthy(seen_fp) && al_eq(op, sym("sub-i")) && (nth(1, ins) == 31) && (nth(2, ins) == 31) && (nth(3, ins) == old_tot)) {
            if (new_tot > 0) {
                xa_rev_prepend(acc, cons(vec![sym("sub-i"), 31, 31, new_tot], tail(xs)))
            } else {
                xa_rev_prepend(acc, tail(xs))
            }
        } else if (al_truthy(seen_fp) && al_eq(op, sym("lbl"))) {
            xa_rev_prepend(acc, xs)
        } else {
            xa_be_a64_patch_prologue_sub_sp(tail(xs), old_tot, new_tot, (if al_truthy(seen_fp) { seen_fp } else { (al_eq(op, sym("mov-rr")) && ((nth(1, ins) == 29) && (nth(2, ins) == 31))) }), cons(ins, acc))
        }
    }
}

pub fn xa_be_a64_trim_frame(ir_list: Val, fr: Val) -> Val {
    let pos_prof = xa_be_a64_fr_pos_after_prof(fr);
    let old_tot = xa_be_a64_fr_tot_below(fr);
    if (al_truthy(xa_be_a64_fr_frameless_p(fr)) || (xa_be_a64_fr_alloca_base(fr) < 0) || pos_prof.is_none() || (old_tot > 4095)) {
        ir_list
    } else {
        let new_tot = xa_be_a64_align_up(pos_prof, 16);
        if ((new_tot >= 16) && (new_tot < old_tot) && (!(al_truthy(xa_be_a64_ir_uses_fp_below_p(ir_list, al_wrap((0 - pos_prof))))))) {
            xa_be_a64_patch_prologue_sub_sp(ir_list, old_tot, new_tot, None, None)
        } else {
            ir_list
        }
    }
}

pub fn xa_be_a64_emit_fn_body_ex(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, target: Val, clo_self_vids: Val, fn_lbl_map: Val, data_map: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, bjoin_m: Val, emit_ord: Val, cmod1: Val) -> Val {
    let fname = xa_air_fn_name(air_l_fn);
    let fn_lbl = xa_be_a64_fn_lbl(fname, fn_lbl_map);
    let fattrs = xa_air_fn_attrs(air_l_fn);
    let noguard_p = xa_air_v_has_attr_p(fattrs, "noguard");
    let entry_aliases = xa_be_a64_fn_entry_aliases(fattrs, None);
    let ctx = vec![fn_lbl_map, data_map, loc_map, vmap, fr, ra_res, blk_lbl_map, bmap, use_cnt_m, bjoin_m];
    let st0 = vec![None, None, cmod1];
    let st1 = xa_be_a64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0);
    let st2 = xa_be_a64_emit_entry_params(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st1);
    let st3 = xa_be_a64_lower_blks_loop(emit_ord, air_l_fn, ctx, st2);
    let ir_list = xa_append_fast(reverse(nth(0, st3)), reverse(nth(1, st3)));
    cons(ir_list, nth(2, st3))
}

pub fn xa_be_a64_emit_fn_body(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, target: Val, clo_self_vids: Val, fn_lbl_map: Val, data_map: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, emit_ord: Val, cmod1: Val) -> Val {
    xa_be_a64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, None, emit_ord, cmod1)
}

/// Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target: MIR build,
/// full or fast RA, optimistic frameless emission with automatic framed retry, and optional IR check.
pub fn xa_be_a64_compile_fn_with_tgt(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val) -> Val {
    let mir_res = xa_be_a64_build_mir(air_l_fn, target);
    let mfn = nth(0, mir_res);
    let vmap = nth(1, mir_res);
    let bmap = nth(3, mir_res);
    let clo_self_vids = nth(4, mir_res);
    let ra_res = (if al_truthy(fast_ra_p) { xa_air_ra_allocate_fast_opts(mfn, target, check_p) } else { xa_air_ra_allocate_opts(mfn, target, check_p) });
    let ra_chk = (if al_truthy(check_p) { xa_air_ra_check_result(mfn, target, ra_res) } else { vec![true, None] });
    if (nth(0, ra_chk)).is_none() {
        xa_air_err(concat("Post-RA check failed in ", concat(xa_air_fn_name(air_l_fn), concat(": ", xa_be_a64_join_errs(nth(1, ra_chk))))))
    } else {
        let fname = xa_air_fn_name(air_l_fn);
        let noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn), "noguard");
        let blks = xa_air_fn_blocks(air_l_fn);
        let nblks = xa_air_v_nblks(blks);
        let bl_res = xa_be_a64_alloc_blk_lbls(0, nblks, HashMap::new(), cmod);
        let blk_lbl_map = head(bl_res);
        let cmod1 = tail(bl_res);
        let loc_map = xa_air_ra_res_loc_map(ra_res);
        let use_cnt_m = xa_be_a64_count_fn_uses_blks(blks, 0, nblks, HashMap::new());
        let bjoin_m = xa_be_a64_build_bool_joins(blks, 0, nblks, use_cnt_m, HashMap::new());
        let emit_ord0 = xa_be_a64_partition_cold_order_ex(xa_air_ra_res_order(ra_res), blks, bjoin_m, None, None);
        let emit_ord = head(xa_air_opt_loop_layout(emit_ord0, blks, bmap, None, None));
        let fr0 = xa_be_a64_build_frame_opts(air_l_fn, mfn, ra_res, nth(2, mir_res), None);
        let em0 = xa_be_a64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr0, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, cmod1);
        let need_retry = (if al_truthy(xa_be_a64_fr_frameless_p(fr0)) { xa_be_a64_ir_uses_neg_fp_p(head(em0)) } else { None });
        let fr = (if al_truthy(need_retry) { xa_be_a64_build_frame_opts(air_l_fn, mfn, ra_res, nth(2, mir_res), true) } else { fr0 });
        let em = (if al_truthy(need_retry) { xa_be_a64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, cmod1) } else { em0 });
        let sf = xa_be_a64_fn_has_jtbl_or_fp_p(blks, 0, nblks, None, None);
        let safe_slot_min = (if al_truthy(tail(sf)) { 0 } else { (if (xa_be_a64_fr_alloca_base(fr) < 0) { xa_be_a64_fr_tmp3(fr) } else { -1000000000 }) });
        let ir_peep = xa_be_a64_peephole_ex(head(em), safe_slot_min, head(sf));
        let ir_list = xa_be_a64_trim_frame(ir_peep, fr);
        let new_cmod = tail(em);
        let n_vregs = xa_air_ra_mfn_vregs(mfn).len();
        let n_gc_slots = xa_be_a64_fr_n_tot(fr);
        let tot_bytes = xa_be_a64_fr_tot_below(fr);
        let chk = (if al_truthy(check_p) { xa_be_a64_check_ir_opts(ir_list, xa_be_a64_fr_counted_p(fr), n_gc_slots, noguard_p) } else { cons(true, None) });
        if head(chk).is_none() {
            xa_air_err(concat("Post-emission A64 IR check failed in ", concat(fname, concat(": ", xa_be_a64_join_errs(tail(chk))))))
        } else {
            xa_air_ok(vec![ir_list, new_cmod, vec![n_vregs, n_gc_slots, tot_bytes, xa_air_ra_res_mode(ra_res)]])
        }
    }
}

/// Compile one AIR-L function to peephole-optimized AArch64 IR using a fresh AArch64 RA target.
pub fn xa_be_a64_compile_fn_opts(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val) -> Val {
    xa_be_a64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64())
}

/// Compile one AIR-L function to AArch64 IR with post-RA and post-emission checks enabled.
pub fn xa_be_a64_compile_fn(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val) -> Val {
    xa_be_a64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, true)
}

/// Build a lookup map from AIR module `(data name kind payload)` declarations.
pub fn xa_be_a64_build_data_map_loop(entries: Val, dm: Val) -> Val {
    if entries.is_none() {
        dm
    } else {
        let d = head(entries);
        xa_be_a64_build_data_map_loop(tail(entries), map_put(dm, (nth(0, d)).to_string(), vec![(nth(1, d)).to_string(), nth(2, d)]))
    }
}

/// Compile a list of AIR-L functions sequentially with a hoisted RA target while threading `cmod`.
pub fn xa_be_a64_compile_mod_loop_with_tgt(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, acc: Val) -> Val {
    if funcs.is_none() {
        xa_air_ok(vec![reverse(acc), cmod])
    } else {
        let res = xa_be_a64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target);
        if al_truthy(xa_air_err_p(res)) {
            res
        } else {
            let payload = tail(res);
            let fn_ir = nth(0, payload);
            let cmod1 = nth(1, payload);
            xa_be_a64_compile_mod_loop_with_tgt(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, cons(fn_ir, acc))
        }
    }
}

/// Compile a list of AIR-L functions sequentially while hoisting the AArch64 RA target once.
pub fn xa_be_a64_compile_mod_loop_opts(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, acc: Val) -> Val {
    xa_be_a64_compile_mod_loop_with_tgt(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64(), acc)
}

/// Compile a module's functions sequentially with post-RA and post-emission checks enabled.
pub fn xa_be_a64_compile_mod_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, acc: Val) -> Val {
    xa_be_a64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, true, acc)
}

/// Fork a clean per-worker `cmod` with a disjoint label-id base and empty local intern logs for parallel compilation.
pub fn xa_be_a64_cmod_chunk_init(mod_: Val, base_id: Val) -> Val {
    let v = tail(tail(tail(mod_)));
    let nv = map_put(map_put(map_put(map_put(map_put(map_put(v, 5, None), 7, None), 9, None), 11, None), 12, None), 13, None);
    cons(None, cons(None, cons(base_id, nv)))
}

/// Write merged symbol/string/bigint/quote/data intern tables and advanced id counter back into `cmod`.
pub fn xa_be_a64_cmod_merge_final(mod_: Val, new_id: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val) -> Val {
    let v = tail(tail(tail(mod_)));
    let v1 = map_put(map_put(map_put(map_put(v, 6, syms), 7, symord), 8, strs), 9, strord);
    let v2 = map_put(map_put(map_put(map_put(v1, 10, bigs), 11, bigord), 12, quos), 13, data);
    cons(None, cons(None, cons(new_id, map_put(v2, 5, None))))
}

/// Split the first `k` items off a work list to partition functions across parallel compiler workers.
pub fn xa_be_a64_par_take_drop(xs: Val, k: Val, acc: Val) -> Val {
    if ((k <= 0) || xs.is_none()) {
        cons(reverse(acc), xs)
    } else {
        xa_be_a64_par_take_drop(tail(xs), (k - 1), cons(head(xs), acc))
    }
}

/// Merge a worker's newly interned symbol, string, or bigint entries into the master lookup map.
pub fn xa_be_a64_par_merge_intern(ord: Val, tbl: Val) -> Val {
    if ord.is_none() {
        tbl
    } else {
        let it = head(ord);
        let t0 = (if tbl.is_none() { HashMap::new() } else { tbl });
        if (!t0.contains_key(tail(it))) {
            xa_be_a64_par_merge_intern(tail(ord), map_put(t0, tail(it), head(it)))
        } else {
            xa_be_a64_par_merge_intern(tail(ord), t0)
        }
    }
}

/// Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges.
pub fn xa_be_a64_par_split_tasks(funcs: Val, k: Val, nworkers: Val, q: Val, r: Val, id0: Val, id_step: Val, cmod: Val, fn_lbl_map: Val, data_map: Val, fast_ra_p: Val, check_p: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ck = (q + (if (k < r) { 1 } else { 0 }));
        let pr = xa_be_a64_par_take_drop(funcs, ck, None);
        let task = vec![(id0 + ((k + 1) * id_step)), head(pr), cmod, fn_lbl_map, data_map, fast_ra_p, check_p];
        xa_be_a64_par_split_tasks(tail(pr), (k + 1), nworkers, q, r, id0, id_step, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, cons(task, acc))
    }
}

/// Worker entry point compiling one chunk of AIR-L functions to AArch64 IR lists.
pub fn xa_be_a64_par_compile_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let cmod = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let fast_ra_p = nth(5, task);
    let check_p = nth(6, task);
    let m0 = xa_be_a64_cmod_chunk_init(cmod, base_id);
    xa_be_a64_compile_mod_loop_opts(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, check_p, None)
}

/// Merge parallel worker IR lists and intern tables back into deterministic order.
pub fn xa_be_a64_par_merge_res(res_vec: Val, idx: Val, nchunks: Val, cmod: Val, new_id: Val, irs_rev: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val) -> Val {
    if (idx >= nchunks) {
        xa_air_ok(vec![reverse(irs_rev), xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data)])
    } else {
        let cr = al_at(res_vec, idx);
        if al_truthy(xa_air_err_p(cr)) {
            cr
        } else {
            let pl = tail(cr);
            let cirs = nth(0, pl);
            let cm = nth(1, pl);
            let csymord = xa_cmod_xcmsymord(cm);
            let cstrord = xa_cmod_xcmstrord(cm);
            let cbigord = xa_cmod_xcmbigord(cm);
            let cquos = xa_cmod_xcmquos(cm);
            let cdata = xa_cmod_xcmdata(cm);
            xa_be_a64_par_merge_res(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, xa_rev_prepend(cirs, irs_rev), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))
        }
    }
}

/// Compile an AIR-L function list using 8 parallel `pmap-vec` workers when `nfuncs >= 32`, else sequentially.
pub fn xa_be_a64_compile_mod_par(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val) -> Val {
    let nfuncs = xa_list_len(funcs);
    if (nfuncs < 32) {
        xa_be_a64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, None)
    } else {
        let nworkers = 8;
        let q = al_div(nfuncs, nworkers);
        let r = al_mod(nfuncs, nworkers);
        let id0 = xa_cmod_xcmid(cmod);
        let id_step = 10000000;
        let tasks = xa_be_a64_par_split_tasks(funcs, 0, nworkers, q, r, id0, id_step, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, None);
        let res_vec = pmap_vec(xa_be_a64_par_compile_chunk, tasks);
        let new_id = (id0 + ((nworkers + 1) * id_step));
        xa_be_a64_par_merge_res(res_vec, 0, nworkers, cmod, new_id, None, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod))
    }
}

/// Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk to bound peak memory.
pub fn xa_be_a64_compile_fns_packed_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sst: Val) -> Val {
    if funcs.is_none() {
        xa_air_ok(vec![xa_be_a64_stream_finish_chunk(sst), cmod])
    } else {
        let res = xa_be_a64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target);
        if al_truthy(xa_air_err_p(res)) {
            res
        } else {
            let payload = tail(res);
            let fn_ir = nth(0, payload);
            let cmod1 = nth(1, payload);
            let sst1 = xa_be_a64_stream_add_fn_ir(fn_ir, 0, sst);
            xa_be_a64_compile_fns_packed_loop(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, sst1)
        }
    }
}

/// Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
pub fn xa_be_a64_par_compile_packed_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let cmod = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let fast_ra_p = nth(5, task);
    let check_p = nth(6, task);
    let m0 = xa_be_a64_cmod_chunk_init(cmod, base_id);
    xa_be_a64_compile_fns_packed_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, check_p, xa_air_ra_target_a64(), xa_be_a64_stream_new(0, None))
}

/// Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
pub fn xa_be_a64_par_merge_packed_res(res_vec: Val, idx: Val, nchunks: Val, cmod: Val, new_id: Val, chunks_rev: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val) -> Val {
    if (idx >= nchunks) {
        xa_air_ok(vec![reverse(chunks_rev), xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data)])
    } else {
        let cr = al_at(res_vec, idx);
        if al_truthy(xa_air_err_p(cr)) {
            cr
        } else {
            let pl = tail(cr);
            let ch = nth(0, pl);
            let cm = nth(1, pl);
            let csymord = xa_cmod_xcmsymord(cm);
            let cstrord = xa_cmod_xcmstrord(cm);
            let cbigord = xa_cmod_xcmbigord(cm);
            let cquos = xa_cmod_xcmquos(cm);
            let cdata = xa_cmod_xcmdata(cm);
            xa_be_a64_par_merge_packed_res(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, cons(ch, chunks_rev), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))
        }
    }
}

/// Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
pub fn xa_be_a64_compile_mod_packed_par(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val) -> Val {
    let nfuncs = xa_list_len(funcs);
    if (nfuncs < 32) {
        let r = xa_be_a64_compile_fns_packed_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64(), xa_be_a64_stream_new(0, None));
        if al_truthy(xa_air_err_p(r)) {
            r
        } else {
            xa_air_ok(vec![vec![nth(0, tail(r))], nth(1, tail(r))])
        }
    } else {
        let nworkers = 8;
        let q = al_div(nfuncs, nworkers);
        let r = al_mod(nfuncs, nworkers);
        let id0 = xa_cmod_xcmid(cmod);
        let id_step = 10000000;
        let tasks = xa_be_a64_par_split_tasks(funcs, 0, nworkers, q, r, id0, id_step, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, None);
        let res_vec = pmap_vec(xa_be_a64_par_compile_packed_chunk, tasks);
        let new_id = (id0 + ((nworkers + 1) * id_step));
        xa_be_a64_par_merge_packed_res(res_vec, 0, nworkers, cmod, new_id, None, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod))
    }
}

/// Partition top-level AST definitions into 8 parallel tasks with disjoint label-id and data-id ranges
/// for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` rides along for `--profile`).
pub fn xa_be_a64_split_fused_chunks_loop(items: Val, k: Val, nworkers: Val, q: Val, r: Val, id0: Val, cmodp: Val, fn_sigs: Val, fn_lbl_map0: Val, top_fn: Val, prof: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ck = (q + (if (k < r) { 1 } else { 0 }));
        let pr = xa_be_a64_par_take_drop(items, ck, None);
        let task = vec![k, (id0 + ((k + 1) * 10000000)), ((k + 1) * 1000000), head(pr), cmodp, fn_sigs, fn_lbl_map0, top_fn, prof];
        xa_be_a64_split_fused_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, cons(task, acc))
    }
}

/// Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks.
pub fn xa_be_a64_dedup_refs_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(seen, acc)
    } else {
        let x = head(xs);
        if (stringp(x) && (!seen.contains_key(x))) {
            xa_be_a64_dedup_refs_loop(tail(xs), map_put(seen, x, true), cons(x, acc))
        } else {
            xa_be_a64_dedup_refs_loop(tail(xs), seen, acc)
        }
    }
}

/// Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
/// scanning, AArch64 codegen, and streaming assembly in one fused pass without retaining lowered AIR-L functions.
pub fn xa_be_a64_par_fused_chunk_loop(hfuncs: Val, data_kinds: Val, funs: Val, top_fn: Val, prof: Val, fn_lbl_map: Val, data_map: Val, bclo_tbl: Val, mod_: Val, sst: Val, target: Val, jit_p: Val, bclo_seen: Val, bclo_acc: Val, rt_seen: Val, rt_acc: Val) -> Val {
    if hfuncs.is_none() {
        vec![mod_, sst, jit_p, bclo_seen, bclo_acc, rt_acc]
    } else {
        let afn1 = xa_air_opt_h_fn(head(hfuncs));
        let afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds);
        let afn3 = xa_air_opt_l_fn(afn2);
        let afn4 = (if prof.is_none() { afn3 } else { xa_air_attach_prof_fid_one(afn3, funs, top_fn) });
        let blks = xa_air_fn_blocks(afn4);
        let nb = xa_air_v_nblks(blks);
        let fn_refs = (if al_truthy(jit_p) { None } else { xa_air_rt_shake_scan_blks(blks, 0, nb, None) });
        let br = (if al_truthy(jit_p) { cons(bclo_seen, bclo_acc) } else { xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc) });
        let nb_seen = head(br);
        let nb_acc = tail(br);
        let jit1 = (if al_truthy(jit_p) { jit_p } else { al_or(xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn4)), || al_or(xa_air_rt_any_jit_ref_p(fn_refs), || (if (!(al_eq(nb_acc, bclo_acc))) { xa_air_rt_any_jit_ref_p(nb_acc) } else { None }))) });
        let rr = (if al_truthy(jit1) { cons(rt_seen, rt_acc) } else { xa_be_a64_dedup_refs_loop(fn_refs, rt_seen, rt_acc) });
        let res = xa_be_a64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod_, None, None, target);
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let fn_ir = nth(0, payload);
            let new_mod = nth(1, payload);
            let nsst = xa_be_a64_stream_add_fn_ir(fn_ir, 0, sst);
            xa_be_a64_par_fused_chunk_loop(tail(hfuncs), data_kinds, funs, top_fn, prof, fn_lbl_map, data_map, bclo_tbl, xa_be_a64_cmod_reset_code(new_mod), nsst, target, jit1, nb_seen, nb_acc, head(rr), tail(rr))
        }
    }
}

/// Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
/// and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
pub fn xa_be_a64_par_fused_chunk(task: Val) -> Val {
    let k = nth(0, task);
    let base_id = nth(1, task);
    let base_did = nth(2, task);
    let chunk_defs = nth(3, task);
    let cmodp = nth(4, task);
    let fn_sigs = nth(5, task);
    let fn_lbl_map0 = nth(6, task);
    let top_fn = nth(7, task);
    let prof = nth(8, task);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, true, None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(xa_air_err_p(lr)) {
        panic!("{}", tail(lr));
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_map = xa_air_build_data_map_loop(chunk_data, HashMap::new());
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let objpfx = concat("_c", concat(k.to_string(), "_"));
        let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs, fn_lbl_map0, objpfx, 0);
        let m0a = xa_be_a64_cmod_chunk_init(cmodp, base_id);
        let m0 = xa_be_a64_cmod_set_data(m0a, xa_air_emit_lam_clos_loop(hfuncs, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a)));
        let bclo_tbl = xa_air_rt_bclo_table();
        let target = xa_air_ra_target_a64();
        let res = xa_be_a64_par_fused_chunk_loop(hfuncs, data_kinds, xa_cmod_xcmfuns(m0), top_fn, prof, fn_lbl_map, data_map, bclo_tbl, m0, xa_be_a64_stream_new(0, None), target, None, HashMap::new(), None, HashMap::new(), None);
        let mf = nth(0, res);
        let csst = nth(1, res);
        let jit0 = nth(2, res);
        let bseen0 = nth(3, res);
        let bacc0 = nth(4, res);
        let rt_refs = nth(5, res);
        let chunk = xa_be_a64_stream_finish_chunk(csst);
        let b1 = (if al_truthy(jit0) { cons(bseen0, bacc0) } else { xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0) });
        let b2 = (if al_truthy(jit0) { b1 } else { xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, head(b1), tail(b1)) });
        let b3 = (if al_truthy(jit0) { b2 } else { xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2)) });
        let bclo_refs = (if al_truthy(jit0) { None } else { reverse(tail(b3)) });
        let uses_jit_p = (if al_truthy(jit0) { jit0 } else { xa_air_rt_any_jit_ref_p(bclo_refs) });
        let u_refs = (if al_truthy(uses_jit_p) { None } else { rt_refs });
        xa_air_ok(vec![chunk, mf, u_refs, bclo_refs, uses_jit_p])
    }
}

/// Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
pub fn xa_be_a64_par_merge_fused_res(res_vec: Val, idx: Val, nchunks: Val, cmod: Val, new_id: Val, chunks_rev: Val, urefs_rev: Val, bclo_refs: Val, uses_jit_p: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val) -> Val {
    if (idx >= nchunks) {
        xa_air_ok(vec![reverse(chunks_rev), xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data), reverse(urefs_rev), bclo_refs, uses_jit_p])
    } else {
        let cr = al_at(res_vec, idx);
        if al_truthy(xa_air_err_p(cr)) {
            cr
        } else {
            let pl = tail(cr);
            let ch = nth(0, pl);
            let cm = nth(1, pl);
            let curefs = nth(2, pl);
            let cbclos = nth(3, pl);
            let cjit = nth(4, pl);
            let csymord = xa_cmod_xcmsymord(cm);
            let cstrord = xa_cmod_xcmstrord(cm);
            let cbigord = xa_cmod_xcmbigord(cm);
            let cquos = xa_cmod_xcmquos(cm);
            let cdata = xa_cmod_xcmdata(cm);
            xa_be_a64_par_merge_fused_res(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, cons(ch, chunks_rev), xa_rev_prepend(curefs, urefs_rev), xa_be_a64_merge_bclos(bclo_refs, cbclos), (if al_truthy(uses_jit_p) { uses_jit_p } else { cjit }), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))
        }
    }
}

/// Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
pub fn xa_be_a64_compile_mod_par_opts(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val, allow_priv_p: Val, verify_p: Val, check_p: Val) -> Val {
    let vres = (if al_truthy(verify_p) { xa_air_verify_mod_opts(air_l_mod, allow_priv_p) } else { vec![true, None] });
    if (nth(0, vres)).is_none() {
        xa_air_err(concat("AIR module verification failed: ", xa_be_a64_join_errs(nth(1, vres))))
    } else {
        let dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(air_l_mod), HashMap::new());
        xa_be_a64_compile_mod_par(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p)
    }
}

/// Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
pub fn xa_be_a64_compile_mod_full_opts(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val, allow_priv_p: Val, verify_p: Val, check_p: Val) -> Val {
    let vres = (if al_truthy(verify_p) { xa_air_verify_mod_opts(air_l_mod, allow_priv_p) } else { vec![true, None] });
    if (nth(0, vres)).is_none() {
        xa_air_err(concat("AIR module verification failed: ", xa_be_a64_join_errs(nth(1, vres))))
    } else {
        let dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(air_l_mod), HashMap::new());
        xa_be_a64_compile_mod_loop_opts(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p, None)
    }
}

/// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
pub fn xa_be_a64_compile_mod_opts(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val, allow_priv_p: Val) -> Val {
    xa_be_a64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, true, true)
}

/// Public entry point to verify and compile a standard AIR-L module to AArch64 IR lists.
pub fn xa_be_a64_compile_mod(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val) -> Val {
    xa_be_a64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, None)
}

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

/// Concatenate a list of IR instruction lists in reverse accumulator order.
pub fn xa_be_a64_flatten_irs(irs: Val, acc: Val) -> Val {
    if irs.is_none() {
        acc
    } else {
        xa_be_a64_flatten_irs(tail(irs), xa_rev_prepend(head(irs), acc))
    }
}

/// Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad).
pub fn xa_be_a64_rt_str_data(lbl: Val, s: Val) -> Val {
    let n = s.len();
    let aligned = xa_be_a64_align_up((17 + n), 8);
    let hdr = (16 + (aligned * 256));
    let pad = (aligned - (16 + n));
    vec![vec![sym("lbl"), lbl], vec![sym("u64"), hdr], vec![sym("u64"), n], vec![sym("bytes"), s], vec![sym("zeros"), pad]]
}

/// Build static AArch64 data forms for an 8B-aligned NUL-terminated C string.
pub fn xa_be_a64_rt_cstr_data(lbl: Val, s: Val) -> Val {
    let n = s.len();
    let pad = al_wrap((xa_be_a64_align_up((n + 1), 8) - n));
    vec![vec![sym("lbl"), lbl], vec![sym("bytes"), s], vec![sym("zeros"), pad]]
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
pub fn xa_be_a64_rt_data_strs() -> Val {
    reverse(xa_be_a64_flatten_irs(vec![xa_be_a64_rt_str_data("a64_d_msg_bad_try", "xa-try expects a 0-arg closure\n"), xa_be_a64_rt_str_data("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"), xa_be_a64_rt_str_data("a64_d_msg_bad_ret", "return-val outside catch-return\n"), xa_be_a64_rt_cstr_data("a64_fl_sbworker", "--sandbox-worker"), xa_be_a64_rt_cstr_data("a64_fl_gcsize", "--gc-size"), xa_be_a64_rt_cstr_data("a64_fl_gcthresh", "--gc-thresh"), xa_be_a64_rt_cstr_data("a64_fl_call", "--call"), xa_be_a64_rt_cstr_data("a64_fl_arg", "--arg"), xa_be_a64_rt_cstr_data("a64_fl_intarg", "--int-arg"), xa_be_a64_rt_cstr_data("a64_fl_args", "--args"), xa_be_a64_rt_cstr_data("a64_fl_filearg", "--file-arg"), xa_be_a64_rt_cstr_data("a64_fl_filearg2", "--file-arg2"), xa_be_a64_rt_cstr_data("a64_fl_alnfilearg", "--aln-file-arg"), xa_be_a64_rt_cstr_data("a64_fl_alnmanifest", "--aln-manifest"), xa_be_a64_rt_cstr_data("a64_fl_out", "--out"), xa_be_a64_rt_cstr_data("a64_fl_outelf", "--out-elf"), xa_be_a64_rt_cstr_data("a64_fl_outelfhex", "--out-elf-hex"), xa_be_a64_rt_cstr_data("a64_fl_jitaln", "--jit-aln"), xa_be_a64_rt_cstr_data("a64_fl_bench", "--bench"), xa_be_a64_rt_cstr_data("a64_fl_gcstats", "--gc-stats"), xa_be_a64_rt_cstr_data("a64_fl_raw", "--raw"), xa_be_a64_rt_cstr_data("a64_fl_fmtprog", "--format-program"), xa_be_a64_rt_cstr_data("a64_fl_profile", "--profile"), xa_be_a64_rt_cstr_data("a64_fl_profjson", "--profile-json"), xa_be_a64_rt_cstr_data("a64_fl_compd", "--compile-daemon"), xa_be_a64_rt_cstr_data("a64_fl_rinit", "--repl-init"), xa_be_a64_rt_cstr_data("a64_fl_rstep", "--repl-step"), xa_be_a64_rt_cstr_data("a64_fl_rreply", "--repl-reply"), xa_be_a64_rt_cstr_data("a64_fl_tsep", "--turn-sep"), xa_be_a64_rt_cstr_data("a64_fl_sfile", "--script-file"), xa_be_a64_rt_cstr_data("a64_fl_dashdash", "--"), xa_be_a64_rt_cstr_data("a64_cstr_xa_cli_main", "xa-cli-main"), xa_be_a64_rt_cstr_data("a64_msg_bench_pfx", "BENCH_MS="), xa_be_a64_rt_cstr_data("a64_msg_gccoll_pfx", "GC_COLLECTIONS="), xa_be_a64_rt_cstr_data("a64_msg_gc_minor", " MINOR="), xa_be_a64_rt_cstr_data("a64_msg_gc_major", " MAJOR="), xa_be_a64_rt_cstr_data("a64_msg_gc_alloc", " ALLOC_BYTES="), xa_be_a64_rt_cstr_data("a64_msg_gc_live", " LIVE_BYTES="), xa_be_a64_rt_cstr_data("a64_msg_gc_wswept", " WEAK_SWEPT="), xa_be_a64_rt_cstr_data("a64_msg_dot", "."), xa_be_a64_rt_cstr_data("a64_msg_nl", "\n"), xa_be_a64_rt_cstr_data("a64_msg_bad_call", "Unknown --call function\n"), xa_be_a64_rt_cstr_data("a64_msg_bad_cli", "Invalid CLI option\n")], None))
}

/// Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
/// symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
pub fn xa_be_a64_rt_data_globals_base() -> Val {
    vec![vec![sym("align8")], vec![sym("lbl"), "a64_static_roots_start"], vec![sym("lbl"), "rt_static_roots_start"], vec![sym("lbl"), "rt_val_t"], vec![sym("u64"), 7], vec![sym("lbl"), "rt_user_cli_list"], vec![sym("u64"), 7], vec![sym("lbl"), "rt_cli_call_args"], vec![sym("u64"), 7], vec![sym("lbl"), "rt_static_roots_end"], vec![sym("lbl"), "rt_cli_argc"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_cli_argv"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_cli_envp"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_main_stk_limit"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_nur_rsv_base"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_nur_rsv_end"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_const_frozen"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_perm_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_perm_ptr"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_perm_end"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_sym_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_sym_buckets"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_hash_seed"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_semi_size"], vec![sym("u64"), 33554432], vec![sym("lbl"), "rt_multicore_active"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_weak_swept"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_node_id"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_next_local_id"], vec![sym("u64"), 2], vec![sym("lbl"), "rt_actor_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_actor_buckets"], vec![sym("zeros"), 8192], vec![sym("lbl"), "rt_mon_fl_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_mon_freelist"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_msg_slab_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_msg_slab_head"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_msg_slab_cnt"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_xf_blk_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_xf_blk_head"], vec![sym("zeros"), 40], vec![sym("lbl"), "rt_xf_blk_cnt"], vec![sym("zeros"), 40], vec![sym("lbl"), "rt_dead_thr_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_dead_thr_head"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_inited"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_nworkers"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_wake_seq"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l0_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l0_job"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l0_gen"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l0_done"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l0_scratch"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l0_inline_job"], vec![sym("zeros"), 2112], vec![sym("lbl"), "rt_pool_l1_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l1_job"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l1_done"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l1_helpers"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_l1_inline_job"], vec![sym("zeros"), 320], vec![sym("lbl"), "rt_pool_fut_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_fut_ring"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_fut_head"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_pool_fut_tail"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_peer_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_peer_buckets"], vec![sym("zeros"), 2048], vec![sym("lbl"), "rt_listen_fd"], vec![sym("u64"), -1], vec![sym("lbl"), "rt_listen_port"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_tcp_conn_cnt"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_remote_pend"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_cpend_next"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_conn_pend"], vec![sym("zeros"), 2048], vec![sym("lbl"), "rt_hs_next"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_hs_slots"], vec![sym("zeros"), 256], vec![sym("lbl"), "rt_ux_fd_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_ux_fd_generation"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_unix_fd_tab"], vec![sym("zeros"), 32768], vec![sym("lbl"), "rt_proc_lock"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_proc_generation"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_rl_stdin_poison"], vec![sym("u64"), 0], vec![sym("lbl"), "rt_proc_tab"], vec![sym("zeros"), 2048], vec![sym("lbl"), "rt_opt_sbworker"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_call_cstr"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_out_cstr"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_outelf_cstr"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_outelfhex_cstr"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_jit_cstr"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_bench"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_gcstats"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_raw"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_fmtprog"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_profile"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_profjson"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_compd"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_rinit"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_rstep"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_rreply"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_tsep"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_opt_sfile"], vec![sym("u64"), 0], vec![sym("lbl"), "a64_bench_t0"], vec![sym("zeros"), 16], vec![sym("lbl"), "a64_bench_t1"], vec![sym("zeros"), 16], vec![sym("lbl"), "rt_has_avx2_fma"], vec![sym("u64"), 1], vec![sym("lbl"), "rt_has_sha_ni"], vec![sym("u64"), 0]]
}

/// Emit core runtime globals followed by an empty `rt_jit_symtab` terminator.
pub fn xa_be_a64_rt_data_globals() -> Val {
    xa_append_fast(xa_be_a64_rt_data_globals_base(), vec![vec![sym("lbl"), "rt_jit_symtab"], vec![sym("u64"), 0], vec![sym("u64"), 0]])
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
    let hdr = vec![vec![sym("align8")], vec![sym("lbl"), "rt_jit_symtab"], vec![sym("addr"), ".La_jsym_arch"], vec![sym("u64"), 1]];
    let ents = xa_be_a64_rt_jsym_ents_loop(syms, 0, None);
    xa_append_fast(s1, xa_append_fast(hdr, ents))
}

/// Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab).
pub fn xa_be_a64_rt_data_for_opts(bclo_refs: Val, jit_syms: Val) -> Val {
    let bclo_data = (if bclo_refs.is_none() { None } else { xa_be_a64_rt_bclo_data_loop(bclo_refs, xa_air_rt_bclo_table(), HashMap::new(), None) });
    let symtab_data = (if jit_syms.is_none() { vec![vec![sym("lbl"), "rt_jit_symtab"], vec![sym("u64"), 0], vec![sym("u64"), 0]] } else { xa_be_a64_rt_jit_symtab_data(jit_syms) });
    xa_append_fast(vec![vec![sym("align8")], vec![sym("lbl"), "a64_str_t_raw"], vec![sym("bytes"), "t"], vec![sym("zeros"), 7], vec![sym("lbl"), "a64_str_ok_raw"], vec![sym("bytes"), "ok"], vec![sym("zeros"), 6], vec![sym("lbl"), "a64_str_err_raw"], vec![sym("bytes"), "err"], vec![sym("zeros"), 5], vec![sym("lbl"), "rt_str_empty"], vec![sym("u64"), 6160], vec![sym("u64"), 0], vec![sym("u64"), 0], vec![sym("lbl"), "rt_val_empty_str"], vec![sym("u64"), 7]], xa_append_fast(xa_be_a64_rt_data_strs(), xa_append_fast(xa_be_a64_rt_data_globals_base(), xa_append_fast(bclo_data, symtab_data))))
}

/// Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols.
pub fn xa_be_a64_rt_data_for(bclo_refs: Val) -> Val {
    xa_be_a64_rt_data_for_opts(bclo_refs, None)
}

/// Assemble minimal static runtime `.data` forms with no extra builtin closures or JIT symbols.
pub fn xa_be_a64_rt_data() -> Val {
    xa_be_a64_rt_data_for(None)
}

/// Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
/// mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
pub fn xa_be_a64_tramp_start_ir() -> Val {
    vec![vec![sym("lbl"), "a64_cstr_eq"], vec![sym("movz"), 2, 0, 0], vec![sym("lbl"), ".La_ceq_lp"], vec![sym("add-r"), 16, 0, 2], vec![sym("ldr-b"), 3, 16, 0], vec![sym("add-r"), 16, 1, 2], vec![sym("ldr-b"), 4, 16, 0], vec![sym("cmp-r"), 3, 4], vec![sym("bcond"), "ne", ".La_ceq_no"], vec![sym("cmp-i"), 3, 0], vec![sym("bcond"), "eq", ".La_ceq_yes"], vec![sym("add-i"), 2, 2, 1], vec![sym("b"), ".La_ceq_lp"], vec![sym("lbl"), ".La_ceq_yes"], vec![sym("movz"), 0, 1, 0], vec![sym("ret")], vec![sym("lbl"), ".La_ceq_no"], vec![sym("movz"), 0, 0, 0], vec![sym("ret")], vec![sym("lbl"), "a64_write_cstr_raw"], vec![sym("movz"), 2, 0, 0], vec![sym("lbl"), ".La_wcr_lp"], vec![sym("add-r"), 16, 1, 2], vec![sym("ldr-b"), 3, 16, 0], vec![sym("cmp-i"), 3, 0], vec![sym("bcond"), "eq", ".La_wcr_go"], vec![sym("add-i"), 2, 2, 1], vec![sym("b"), ".La_wcr_lp"], vec![sym("lbl"), ".La_wcr_go"], vec![sym("movz"), 8, 64, 0], vec![sym("svc"), 0], vec![sym("ret")], vec![sym("lbl"), "a64_write_u64"], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31], vec![sym("sub-i"), 31, 31, 48], vec![sym("str-x"), 0, 31, 0], vec![sym("mov-rr"), 3, 29], vec![sym("movz"), 4, 10, 0], vec![sym("movz"), 5, 0, 0], vec![sym("lbl"), ".La_wu_lp"], vec![sym("udiv"), 6, 1, 4], vec![sym("msub"), 7, 6, 4, 1], vec![sym("add-i"), 7, 7, 48], vec![sym("sub-i"), 3, 3, 1], vec![sym("str-b"), 7, 3, 0], vec![sym("add-i"), 5, 5, 1], vec![sym("mov-rr"), 1, 6], vec![sym("cmp-i"), 1, 0], vec![sym("bcond"), "ne", ".La_wu_lp"], vec![sym("lbl"), ".La_wu_pad"], vec![sym("cmp-r"), 5, 2], vec![sym("bcond"), "ge", ".La_wu_wr"], vec![sym("movz"), 7, 48, 0], vec![sym("sub-i"), 3, 3, 1], vec![sym("str-b"), 7, 3, 0], vec![sym("add-i"), 5, 5, 1], vec![sym("b"), ".La_wu_pad"], vec![sym("lbl"), ".La_wu_wr"], vec![sym("ldr-x"), 0, 31, 0], vec![sym("mov-rr"), 1, 3], vec![sym("mov-rr"), 2, 5], vec![sym("movz"), 8, 64, 0], vec![sym("svc"), 0], vec![sym("mov-rr"), 31, 29], vec![sym("ldp-post"), 29, 30, 31, 2], vec![sym("ret")], vec![sym("lbl"), "_start"], vec![sym("ldr-x"), 19, 31, 0], vec![sym("add-i"), 20, 31, 8], vec![sym("adr-lbl"), 16, "rt_cli_argc"], vec![sym("str-x"), 19, 16, 0], vec![sym("adr-lbl"), 16, "rt_cli_argv"], vec![sym("str-x"), 20, 16, 0], vec![sym("add-i"), 0, 19, 1], vec![sym("add-r-lsl"), 0, 20, 0, 3], vec![sym("adr-lbl"), 16, "rt_cli_envp"], vec![sym("str-x"), 0, 16, 0], vec![sym("movz"), 21, 64, 1], vec![sym("movz"), 23, 0, 0], vec![sym("movz"), 22, 1, 0], vec![sym("lbl"), ".La_m4a_arg_lp"], vec![sym("cmp-r"), 22, 19], vec![sym("bcond"), "ge", ".La_m4a_arg_dn"], vec![sym("add-r-lsl"), 9, 20, 22, 3], vec![sym("ldr-x"), 9, 9, 0], vec![sym("cmp-i"), 9, 0], vec![sym("bcond"), "eq", ".La_m4a_arg_dn"], vec![sym("ldr-b"), 0, 9, 0], vec![sym("cmp-i"), 0, 45], vec![sym("bcond"), "ne", ".La_m4a_arg_nx"], vec![sym("ldr-b"), 0, 9, 1], vec![sym("cmp-i"), 0, 45], vec![sym("bcond"), "eq", ".La_m4a_arg_dd"], vec![sym("cmp-i"), 0, 115], vec![sym("bcond"), "ne", ".La_m4a_arg_nx"], vec![sym("ldr-b"), 0, 9, 2], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_m4a_arg_sz"], vec![sym("b"), ".La_m4a_arg_nx"], vec![sym("lbl"), ".La_m4a_arg_dd"], vec![sym("ldr-b"), 0, 9, 2], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_m4a_arg_dn"], vec![sym("mov-rr"), 0, 9], vec![sym("adr-lbl"), 1, "a64_fl_sbworker"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_m4a_chk_gcsz"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "rt_opt_sbworker"], vec![sym("str-x"), 16, 17, 0], vec![sym("b"), ".La_m4a_arg_nx"], vec![sym("lbl"), ".La_m4a_chk_gcsz"], vec![sym("mov-rr"), 0, 9], vec![sym("adr-lbl"), 1, "a64_fl_gcsize"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "ne", ".La_m4a_arg_sz"], vec![sym("mov-rr"), 0, 9], vec![sym("adr-lbl"), 1, "a64_fl_gcthresh"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "ne", ".La_m4a_arg_sz"], vec![sym("b"), ".La_m4a_arg_nx"], vec![sym("lbl"), ".La_m4a_arg_sz"], vec![sym("add-i"), 22, 22, 1], vec![sym("cmp-r"), 22, 19], vec![sym("bcond"), "ge", ".La_m4a_arg_dn"], vec![sym("add-r-lsl"), 9, 20, 22, 3], vec![sym("ldr-x"), 9, 9, 0], vec![sym("cmp-i"), 9, 0], vec![sym("bcond"), "eq", ".La_m4a_arg_dn"], vec![sym("movz"), 0, 0, 0], vec![sym("movz"), 1, 0, 0], vec![sym("movz"), 3, 10, 0], vec![sym("movz"), 4, 16384, 1], vec![sym("lbl"), ".La_m4a_num_lp"], vec![sym("add-r"), 16, 9, 1], vec![sym("ldr-b"), 2, 16, 0], vec![sym("cmp-i"), 2, 48], vec![sym("bcond"), "lt", ".La_m4a_num_dn"], vec![sym("cmp-i"), 2, 57], vec![sym("bcond"), "gt", ".La_m4a_num_dn"], vec![sym("cmp-i"), 1, 18], vec![sym("bcond"), "lt", ".La_m4a_num_dig"], vec![sym("mov-rr"), 0, 4], vec![sym("b"), ".La_m4a_num_nx"], vec![sym("lbl"), ".La_m4a_num_dig"], vec![sym("sub-i"), 2, 2, 48], vec![sym("mul"), 0, 0, 3], vec![sym("add-r"), 0, 0, 2], vec![sym("cmp-r"), 0, 4], vec![sym("bcond"), "le", ".La_m4a_num_nx"], vec![sym("mov-rr"), 0, 4], vec![sym("lbl"), ".La_m4a_num_nx"], vec![sym("add-i"), 1, 1, 1], vec![sym("b"), ".La_m4a_num_lp"], vec![sym("lbl"), ".La_m4a_num_dn"], vec![sym("cmp-i"), 1, 0], vec![sym("bcond"), "eq", ".La_m4a_arg_nx"], vec![sym("movz"), 3, 1, 1], vec![sym("cmp-r"), 0, 3], vec![sym("bcond"), "cs", ".La_m4a_num_ok"], vec![sym("mov-rr"), 0, 3], vec![sym("lbl"), ".La_m4a_num_ok"], vec![sym("add-i"), 0, 0, 4095], vec![sym("and-bm"), 21, 0, 52, 51], vec![sym("movz"), 23, 1, 0], vec![sym("lbl"), ".La_m4a_arg_nx"], vec![sym("add-i"), 22, 22, 1], vec![sym("b"), ".La_m4a_arg_lp"], vec![sym("lbl"), ".La_m4a_arg_dn"], vec![sym("movz"), 0, 0, 0], vec![sym("movz"), 1, 2, 1], vec![sym("movz"), 2, 3, 0], vec![sym("movz"), 3, 34, 0], vec![sym("movn"), 4, 0, 0], vec![sym("movz"), 5, 0, 0], vec![sym("movz"), 8, 222, 0], vec![sym("svc"), 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "le", ".La_m4a_oom"], vec![sym("mov-rr"), 28, 0], vec![sym("str-x"), 28, 28, 0], vec![sym("msr-tpidr"), 28], vec![sym("add-i12"), 16, 28, 15], vec![sym("movz"), 17, 7, 0], vec![sym("str-x"), 17, 16, 4040], vec![sym("mov-rr"), 0, 21], vec![sym("bl"), "rt_w1s_init_heap"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "le", ".La_m4a_oom"], vec![sym("add-r"), 1, 0, 21], vec![sym("str-x"), 0, 28, 16], vec![sym("str-x"), 1, 28, 24], vec![sym("str-x"), 21, 28, 32], vec![sym("mov-rr"), 27, 0], vec![sym("mov-rr"), 26, 1], vec![sym("cmp-i"), 23, 0], vec![sym("bcond"), "eq", ".La_m4a_semi_ok"], vec![sym("adr-lbl"), 16, "rt_semi_size"], vec![sym("str-x"), 21, 16, 0], vec![sym("lbl"), ".La_m4a_semi_ok"], vec![sym("mov-rr"), 0, 31], vec![sym("sub-i12"), 0, 0, 1536], vec![sym("str-x"), 0, 28, 504], vec![sym("adr-lbl"), 0, "rt_str_empty"], vec![sym("add-i"), 0, 0, 2], vec![sym("adr-lbl"), 16, "rt_val_empty_str"], vec![sym("str-x"), 0, 16, 0], vec![sym("movz"), 29, 0, 0], vec![sym("movz"), 30, 0, 0], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31], vec![sym("sub-i"), 31, 31, 48], vec![sym("movz"), 16, 4, 0], vec![sym("stur-x"), 16, 29, -8], vec![sym("movz"), 16, 7, 0], vec![sym("stur-x"), 16, 29, -16], vec![sym("stur-x"), 16, 29, -24], vec![sym("stur-x"), 16, 29, -32], vec![sym("stur-x"), 16, 29, -40], vec![sym("movz"), 19, 7, 0], vec![sym("movz"), 20, 7, 0], vec![sym("movz"), 21, 7, 0], vec![sym("movz"), 22, 7, 0], vec![sym("bl"), "rt_sigaction_ign_pipe"], vec![sym("bl"), "rt_init_main_stk"], vec![sym("bl"), "rt_cli_env_telemetry"], vec![sym("tbz"), 0, 0, ".La_env_nogc"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_gcstats"], vec![sym("str-x"), 16, 17, 0], vec![sym("lbl"), ".La_env_nogc"], vec![sym("tbz"), 0, 1, ".La_env_noprof"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_profile"], vec![sym("str-x"), 16, 17, 0], vec![sym("adr-lbl"), 17, "a64_opt_profjson"], vec![sym("str-x"), 16, 17, 0], vec![sym("lbl"), ".La_env_noprof"], vec![sym("adr-lbl"), 0, "a64_str_t_raw"], vec![sym("movz"), 1, 1, 0], vec![sym("bl"), "rt_intern_buf"], vec![sym("adr-lbl"), 16, "rt_val_t"], vec![sym("str-x"), 0, 16, 0], vec![sym("bl"), "xa_init_program"], vec![sym("bl"), "rt_freeze_const_globals"], vec![sym("movz"), 23, 1, 0], vec![sym("adr-lbl"), 16, "rt_cli_argc"], vec![sym("ldr-x"), 24, 16, 0], vec![sym("adr-lbl"), 16, "rt_cli_argv"], vec![sym("ldr-x"), 25, 16, 0], vec![sym("lbl"), ".La_cli_dd_find"], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_dd_done"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_dd_done"], vec![sym("adr-lbl"), 1, "a64_fl_dashdash"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "ne", ".La_cli_dd_found"], vec![sym("add-i"), 23, 23, 1], vec![sym("b"), ".La_cli_dd_find"], vec![sym("lbl"), ".La_cli_dd_found"], vec![sym("add-i"), 23, 23, 1], vec![sym("sub-i"), 24, 24, 1], vec![sym("lbl"), ".La_cli_dd_build"], vec![sym("cmp-r"), 24, 23], vec![sym("bcond"), "lt", ".La_cli_dd_done"], vec![sym("add-r-lsl"), 16, 25, 24, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_w1s_str_from_cstr"], vec![sym("adr-lbl"), 16, "rt_user_cli_list"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_b_cons"], vec![sym("adr-lbl"), 16, "rt_user_cli_list"], vec![sym("str-x"), 0, 16, 0], vec![sym("sub-i"), 24, 24, 1], vec![sym("b"), ".La_cli_dd_build"], vec![sym("lbl"), ".La_cli_dd_done"], vec![sym("adr-lbl"), 16, "rt_opt_sbworker"], vec![sym("ldr-x"), 16, 16, 0], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_cli_sbw_done"], vec![sym("bl"), "rt_sandbox_worker_main"], vec![sym("b"), ".La_cli_exit0"], vec![sym("lbl"), ".La_cli_sbw_done"], vec![sym("adr-lbl"), 0, "xa_exports_table"], vec![sym("adr-lbl"), 1, "a64_cstr_xa_cli_main"], vec![sym("bl"), "rt_find_export"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_nocli"], vec![sym("movz"), 1, 0, 0], vec![sym("mov-rr"), 2, 31], vec![sym("bl"), "rt_call_clo"], vec![sym("mov-rr"), 25, 0], vec![sym("b"), ".La_cli_after_call"], vec![sym("lbl"), ".La_cli_nocli"], vec![sym("bl"), "rt_cli_validate_flags"], vec![sym("movz"), 23, 1, 0], vec![sym("adr-lbl"), 16, "rt_cli_argc"], vec![sym("ldr-x"), 24, 16, 0], vec![sym("adr-lbl"), 16, "rt_cli_argv"], vec![sym("ldr-x"), 25, 16, 0], vec![sym("lbl"), ".La_cli_fl_lp"], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_fl_dn"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_fl_dn"], vec![sym("adr-lbl"), 1, "a64_fl_dashdash"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "ne", ".La_cli_fl_dn"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_gcstats"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_gcsz"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_gcstats"], vec![sym("str-x"), 16, 17, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_gcsz"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 9, 16, 0], vec![sym("ldr-b"), 0, 9, 0], vec![sym("cmp-i"), 0, 45], vec![sym("bcond"), "ne", ".La_cli_chk_raw"], vec![sym("ldr-b"), 0, 9, 1], vec![sym("cmp-i"), 0, 115], vec![sym("bcond"), "ne", ".La_cli_chk_gcsz2"], vec![sym("ldr-b"), 0, 9, 2], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_skip_val"], vec![sym("b"), ".La_cli_chk_raw"], vec![sym("lbl"), ".La_cli_chk_gcsz2"], vec![sym("mov-rr"), 0, 9], vec![sym("adr-lbl"), 1, "a64_fl_gcsize"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "ne", ".La_cli_skip_val"], vec![sym("mov-rr"), 0, 9], vec![sym("adr-lbl"), 1, "a64_fl_gcthresh"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_raw"], vec![sym("lbl"), ".La_cli_skip_val"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_raw"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_raw"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_call"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_raw"], vec![sym("str-x"), 16, 17, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_call"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_call"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_arg"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_call_cstr"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_arg"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_arg"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_iarg"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_w1s_str_from_cstr"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_b_cons"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_iarg"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_intarg"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_args"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_w1s_str_from_cstr"], vec![sym("bl"), "rt_b_string_to_number"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_b_cons"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_args"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_args"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_bench"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_w1s_str_from_cstr"], vec![sym("bl"), "rt_b_parse_lisp"], vec![sym("bl"), "rt_cli_args_list"], vec![sym("stur-x"), 0, 29, -32], vec![sym("lbl"), ".La_cli_args_lp"], vec![sym("ldur-x"), 0, 29, -32], vec![sym("and-bm"), 16, 0, 0, 2], vec![sym("cmp-i"), 16, 1], vec![sym("bcond"), "ne", ".La_cli_fl_nx"], vec![sym("bl"), "rt_b_car"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_b_cons"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("str-x"), 0, 16, 0], vec![sym("ldur-x"), 0, 29, -32], vec![sym("bl"), "rt_b_cdr"], vec![sym("stur-x"), 0, 29, -32], vec![sym("b"), ".La_cli_args_lp"], vec![sym("lbl"), ".La_cli_chk_bench"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_bench"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_filearg"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 9, 16, 0], vec![sym("movz"), 0, 0, 0], vec![sym("movz"), 1, 0, 0], vec![sym("movz"), 3, 10, 0], vec![sym("lbl"), ".La_cli_bn_lp"], vec![sym("add-r"), 16, 9, 1], vec![sym("ldr-b"), 2, 16, 0], vec![sym("cmp-i"), 2, 0], vec![sym("bcond"), "eq", ".La_cli_bn_dn"], vec![sym("sub-i"), 2, 2, 48], vec![sym("cmp-i"), 2, 9], vec![sym("bcond"), "hi", ".La_cli_bad"], vec![sym("mul"), 0, 0, 3], vec![sym("add-r"), 0, 0, 2], vec![sym("add-i"), 1, 1, 1], vec![sym("cmp-i"), 1, 18], vec![sym("bcond"), "hi", ".La_cli_bad"], vec![sym("b"), ".La_cli_bn_lp"], vec![sym("lbl"), ".La_cli_bn_dn"], vec![sym("cmp-i"), 1, 0], vec![sym("bcond"), "eq", ".La_cli_bad"], vec![sym("adr-lbl"), 16, "a64_opt_bench"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_filearg"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_filearg"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "ne", ".La_cli_do_filearg"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_filearg2"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_alnfilearg"], vec![sym("lbl"), ".La_cli_do_filearg"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_cli_file_arg"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_b_cons"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_alnfilearg"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_alnfilearg"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_alnmanifest"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_cli_aln_file_arg"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_b_cons"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_alnmanifest"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_alnmanifest"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_out"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_cli_aln_manifest"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_b_cons"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_out"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_out"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_outelf"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_out_cstr"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_outelf"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_outelf"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_outelfhex"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_outelf_cstr"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_outelfhex"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_outelfhex"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_jitaln"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_outelfhex_cstr"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_jitaln"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_jitaln"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_prof"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_jit_cstr"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_prof"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_profile"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_profj"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_profile"], vec![sym("str-x"), 16, 17, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_profj"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_profjson"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_fmtprog"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_profile"], vec![sym("str-x"), 16, 17, 0], vec![sym("adr-lbl"), 17, "a64_opt_profjson"], vec![sym("str-x"), 16, 17, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_fmtprog"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_fmtprog"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_compd"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_fmtprog"], vec![sym("str-x"), 16, 17, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_compd"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_compd"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_rinit"], vec![sym("movz"), 16, 1, 0], vec![sym("adr-lbl"), 17, "a64_opt_compd"], vec![sym("str-x"), 16, 17, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_rinit"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_rinit"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_rstep"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_rinit"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_rstep"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_rstep"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_rreply"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_rstep"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_rreply"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_rreply"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_tsep"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_rreply"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_tsep"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_tsep"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_sfile"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_tsep"], vec![sym("str-x"), 0, 16, 0], vec![sym("b"), ".La_cli_fl_nx"], vec![sym("lbl"), ".La_cli_chk_sfile"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 1, "a64_fl_sfile"], vec![sym("bl"), "a64_cstr_eq"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_fl_nx"], vec![sym("add-i"), 23, 23, 1], vec![sym("cmp-r"), 23, 24], vec![sym("bcond"), "ge", ".La_cli_bad"], vec![sym("add-r-lsl"), 16, 25, 23, 3], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_sfile"], vec![sym("str-x"), 0, 16, 0], vec![sym("lbl"), ".La_cli_fl_nx"], vec![sym("add-i"), 23, 23, 1], vec![sym("b"), ".La_cli_fl_lp"], vec![sym("lbl"), ".La_cli_fl_dn"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("bl"), "rt_b_reverse"], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("str-x"), 0, 16, 0], vec![sym("movz"), 25, 7, 0], vec![sym("adr-lbl"), 16, "a64_opt_compd"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_dorepl"], vec![sym("bl"), "rt_cli_run_comp_daemon"], vec![sym("b"), ".La_cli_after_call"], vec![sym("lbl"), ".La_cli_chk_dorepl"], vec![sym("adr-lbl"), 16, "a64_opt_rinit"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_dojit"], vec![sym("adr-lbl"), 16, "a64_opt_rstep"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_rreply"], vec![sym("ldr-x"), 2, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_tsep"], vec![sym("ldr-x"), 3, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_sfile"], vec![sym("ldr-x"), 4, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_raw"], vec![sym("ldr-x"), 5, 16, 0], vec![sym("bl"), "rt_cli_run_repl"], vec![sym("b"), ".La_cli_after_call"], vec![sym("lbl"), ".La_cli_chk_dojit"], vec![sym("adr-lbl"), 16, "a64_opt_jit_cstr"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_chk_docall"], vec![sym("bl"), "rt_cli_aln_file_arg"], vec![sym("adr-lbl"), 16, "a64_opt_call_cstr"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 2, 16, 0], vec![sym("bl"), "rt_w2s_jit_cli_exec"], vec![sym("stur-x"), 0, 29, -24], vec![sym("adr-lbl"), 16, "a64_opt_call_cstr"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("cmp-i"), 1, 0], vec![sym("bcond"), "eq", ".La_cli_after_call"], vec![sym("b"), ".La_cli_print_res"], vec![sym("lbl"), ".La_cli_chk_docall"], vec![sym("adr-lbl"), 16, "a64_opt_call_cstr"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("cmp-i"), 1, 0], vec![sym("bcond"), "eq", ".La_cli_after_call"], vec![sym("adr-lbl"), 0, "xa_exports_table"], vec![sym("bl"), "rt_find_export"], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_bad_call"], vec![sym("stur-x"), 0, 29, -16], vec![sym("adr-lbl"), 16, "a64_opt_bench"], vec![sym("ldr-x"), 23, 16, 0], vec![sym("cmp-i"), 23, 0], vec![sym("bcond"), "gt", ".La_cli_have_it"], vec![sym("movz"), 23, 1, 0], vec![sym("lbl"), ".La_cli_have_it"], vec![sym("mov-rr"), 24, 23], vec![sym("adr-lbl"), 16, "a64_opt_bench"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "le", ".La_cli_blp"], vec![sym("movz"), 0, 1, 0], vec![sym("adr-lbl"), 1, "a64_bench_t0"], vec![sym("movz"), 8, 113, 0], vec![sym("svc"), 0], vec![sym("lbl"), ".La_cli_blp"], vec![sym("ldur-x"), 0, 29, -16], vec![sym("adr-lbl"), 16, "rt_cli_call_args"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("bl"), "rt_apply_list"], vec![sym("stur-x"), 0, 29, -24], vec![sym("sub-i"), 23, 23, 1], vec![sym("cmp-i"), 23, 0], vec![sym("bcond"), "gt", ".La_cli_blp"], vec![sym("adr-lbl"), 16, "a64_opt_bench"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "le", ".La_cli_print_res"], vec![sym("movz"), 0, 1, 0], vec![sym("adr-lbl"), 1, "a64_bench_t1"], vec![sym("movz"), 8, 113, 0], vec![sym("svc"), 0], vec![sym("adr-lbl"), 16, "a64_bench_t0"], vec![sym("adr-lbl"), 17, "a64_bench_t1"], vec![sym("ldr-x"), 0, 17, 0], vec![sym("ldr-x"), 1, 16, 0], vec![sym("sub-r"), 0, 0, 1], vec![sym("movz"), 2, 51712, 0], vec![sym("movk"), 2, 15258, 1], vec![sym("mul"), 0, 0, 2], vec![sym("ldr-x"), 1, 17, 8], vec![sym("ldr-x"), 2, 16, 8], vec![sym("sub-r"), 1, 1, 2], vec![sym("add-r"), 0, 0, 1], vec![sym("movz"), 2, 1000, 0], vec![sym("mul"), 1, 24, 2], vec![sym("udiv"), 0, 0, 1], vec![sym("udiv"), 23, 0, 2], vec![sym("msub"), 24, 23, 2, 0], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_bench_pfx"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("movz"), 0, 2, 0], vec![sym("mov-rr"), 1, 23], vec![sym("movz"), 2, 1, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_dot"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("movz"), 0, 2, 0], vec![sym("mov-rr"), 1, 24], vec![sym("movz"), 2, 3, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_nl"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("lbl"), ".La_cli_print_res"], vec![sym("ldur-x"), 0, 29, -24], vec![sym("adr-lbl"), 16, "a64_opt_fmtprog"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("cmp-i"), 1, 0], vec![sym("bcond"), "eq", ".La_cli_use_raw"], vec![sym("movz"), 1, 2, 0], vec![sym("b"), ".La_cli_raw_ok"], vec![sym("lbl"), ".La_cli_use_raw"], vec![sym("adr-lbl"), 16, "a64_opt_raw"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("lbl"), ".La_cli_raw_ok"], vec![sym("adr-lbl"), 16, "a64_opt_out_cstr"], vec![sym("ldr-x"), 2, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_outelf_cstr"], vec![sym("ldr-x"), 3, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_outelfhex_cstr"], vec![sym("ldr-x"), 4, 16, 0], vec![sym("bl"), "rt_cli_emit_result"], vec![sym("bl"), "rt_w2s_jit_cli_cleanup"], vec![sym("lbl"), ".La_cli_after_call"], vec![sym("adr-lbl"), 16, "a64_opt_profile"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("adr-lbl"), 16, "a64_opt_profjson"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("orr-r"), 16, 0, 1], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_cli_chk_gcst"], vec![sym("mov-rr"), 0, 1], vec![sym("bl"), "rt_print_profile"], vec![sym("lbl"), ".La_cli_chk_gcst"], vec![sym("adr-lbl"), 16, "a64_opt_gcstats"], vec![sym("ldr-x"), 0, 16, 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_cli_exit_ret"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_gccoll_pfx"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("ldr-x"), 1, 28, 144], vec![sym("ldr-x"), 2, 28, 152], vec![sym("add-r"), 1, 1, 2], vec![sym("movz"), 0, 2, 0], vec![sym("movz"), 2, 1, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_gc_minor"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("movz"), 0, 2, 0], vec![sym("ldr-x"), 1, 28, 144], vec![sym("movz"), 2, 1, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_gc_major"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("movz"), 0, 2, 0], vec![sym("ldr-x"), 1, 28, 152], vec![sym("movz"), 2, 1, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_gc_alloc"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("ldr-x"), 1, 28, 160], vec![sym("ldr-x"), 2, 28, 16], vec![sym("sub-r"), 3, 27, 2], vec![sym("add-r"), 1, 1, 3], vec![sym("movz"), 0, 2, 0], vec![sym("movz"), 2, 1, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_gc_live"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("movz"), 0, 2, 0], vec![sym("ldr-x"), 1, 28, 168], vec![sym("movz"), 2, 1, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_gc_wswept"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("adr-lbl"), 16, "rt_weak_swept"], vec![sym("ldr-x"), 1, 16, 0], vec![sym("movz"), 0, 2, 0], vec![sym("movz"), 2, 1, 0], vec![sym("bl"), "a64_write_u64"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_nl"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("lbl"), ".La_cli_exit_ret"], vec![sym("and-bm"), 16, 25, 0, 2], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "ne", ".La_cli_exit0"], vec![sym("movz"), 16, 3, 0], vec![sym("asrv"), 0, 25, 16], vec![sym("movz"), 8, 94, 0], vec![sym("svc"), 0], vec![sym("lbl"), ".La_cli_exit0"], vec![sym("movz"), 0, 0, 0], vec![sym("movz"), 8, 94, 0], vec![sym("svc"), 0], vec![sym("lbl"), ".La_cli_bad_call"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_bad_call"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("movz"), 0, 1, 0], vec![sym("movz"), 8, 94, 0], vec![sym("svc"), 0], vec![sym("lbl"), ".La_cli_bad"], vec![sym("movz"), 0, 2, 0], vec![sym("adr-lbl"), 1, "a64_msg_bad_cli"], vec![sym("bl"), "a64_write_cstr_raw"], vec![sym("movz"), 0, 2, 0], vec![sym("movz"), 8, 94, 0], vec![sym("svc"), 0], vec![sym("lbl"), ".La_m4a_oom"], vec![sym("movz"), 0, 1, 0], vec![sym("movz"), 8, 94, 0], vec![sym("svc"), 0]]
}

/// Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
/// `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
pub fn xa_be_a64_tramp_core_ir() -> Val {
    vec![vec![sym("lbl"), "rt_gc_entry"], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31], vec![sym("sub-i"), 31, 31, 48], vec![sym("movz"), 16, 4, 0], vec![sym("stur-x"), 16, 29, -8], vec![sym("stur-x"), 19, 29, -16], vec![sym("stur-x"), 20, 29, -24], vec![sym("stur-x"), 21, 29, -32], vec![sym("stur-x"), 22, 29, -40], vec![sym("bl"), "rt_gc_run"], vec![sym("ldur-x"), 19, 29, -16], vec![sym("ldur-x"), 20, 29, -24], vec![sym("ldur-x"), 21, 29, -32], vec![sym("ldur-x"), 22, 29, -40], vec![sym("mov-rr"), 31, 29], vec![sym("ldp-post"), 29, 30, 31, 2], vec![sym("ret")], vec![sym("lbl"), "rt_call_clo"], vec![sym("and-bm"), 16, 0, 0, 2], vec![sym("cmp-i"), 16, 4], vec![sym("bcond"), "ne", "rt_err_notfn"], vec![sym("ldur-x"), 10, 0, 4], vec![sym("ldur-x"), 11, 0, 12], vec![sym("cmn-i"), 11, 1], vec![sym("bcond"), "ne", ".La_cclo_fixed"], vec![sym("mov-rr"), 9, 0], vec![sym("mov-rr"), 0, 1], vec![sym("mov-rr"), 1, 2], vec![sym("br"), 10], vec![sym("lbl"), ".La_cclo_fixed"], vec![sym("cmp-r"), 1, 11], vec![sym("bcond"), "ne", "rt_err_arity_clo"], vec![sym("mov-rr"), 9, 0], vec![sym("cmp-i"), 1, 8], vec![sym("bcond"), "le", ".La_cclo_regs"], vec![sym("sub-i"), 12, 1, 8], vec![sym("cmp-i"), 12, 1024], vec![sym("bcond"), "hi", "rt_err_arity"], vec![sym("str-x"), 12, 28, 200], vec![sym("add-i"), 13, 28, 512], vec![sym("add-i"), 14, 2, 64], vec![sym("movz"), 15, 0, 0], vec![sym("lbl"), ".La_cclo_xloop"], vec![sym("cmp-r"), 15, 12], vec![sym("bcond"), "cs", ".La_cclo_regs"], vec![sym("add-r-lsl"), 16, 14, 15, 3], vec![sym("ldr-x"), 17, 16, 0], vec![sym("add-r-lsl"), 16, 13, 15, 3], vec![sym("str-x"), 17, 16, 0], vec![sym("add-i"), 15, 15, 1], vec![sym("b"), ".La_cclo_xloop"], vec![sym("lbl"), ".La_cclo_regs"], vec![sym("mov-rr"), 12, 2], vec![sym("mov-rr"), 13, 1], vec![sym("cmp-i"), 13, 1], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 0, 12, 0], vec![sym("cmp-i"), 13, 2], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 1, 12, 8], vec![sym("cmp-i"), 13, 3], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 2, 12, 16], vec![sym("cmp-i"), 13, 4], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 3, 12, 24], vec![sym("cmp-i"), 13, 5], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 4, 12, 32], vec![sym("cmp-i"), 13, 6], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 5, 12, 40], vec![sym("cmp-i"), 13, 7], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 6, 12, 48], vec![sym("cmp-i"), 13, 8], vec![sym("bcond"), "lt", ".La_cclo_go"], vec![sym("ldr-x"), 7, 12, 56], vec![sym("lbl"), ".La_cclo_go"], vec![sym("br"), 10], vec![sym("lbl"), "rt_tail_guard"], vec![sym("adr-lbl"), 12, "rt_tail_guard_ret"], vec![sym("cmp-r"), 30, 12], vec![sym("bcond"), "ne", ".La_tg_push_new"], vec![sym("cbz"), 11, ".La_tg_go"], vec![sym("cmp-i"), 11, 1], vec![sym("bcond"), "ne", ".La_tg_upd_b"], vec![sym("ldur-x"), 14, 29, -16], vec![sym("movz"), 15, 65532, 0], vec![sym("movk"), 15, 63, 1], vec![sym("and-r"), 13, 14, 15], vec![sym("ubfm"), 13, 13, 41, 40], vec![sym("ubfm"), 14, 14, 22, 63], vec![sym("ubfm"), 14, 14, 42, 41], vec![sym("orr-r"), 14, 14, 13], vec![sym("movz"), 15, 64, 1], vec![sym("orr-r"), 14, 14, 15], vec![sym("stur-x"), 14, 29, -16], vec![sym("b"), ".La_tg_go"], vec![sym("lbl"), ".La_tg_upd_b"], vec![sym("movz"), 13, 1, 0], vec![sym("lslv"), 13, 13, 11], vec![sym("ldur-x"), 14, 29, -16], vec![sym("orr-r"), 14, 14, 13], vec![sym("stur-x"), 14, 29, -16], vec![sym("lbl"), ".La_tg_go"], vec![sym("br"), 10], vec![sym("lbl"), ".La_tg_push_new"], vec![sym("cbz"), 11, ".La_tg_push"], vec![sym("cmp-i"), 11, 1], vec![sym("bcond"), "ne", ".La_tg_init_b"], vec![sym("movz"), 11, 64, 1], vec![sym("b"), ".La_tg_push"], vec![sym("lbl"), ".La_tg_init_b"], vec![sym("movz"), 13, 1, 0], vec![sym("lslv"), 11, 13, 11], vec![sym("lbl"), ".La_tg_push"], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31], vec![sym("sub-i"), 31, 31, 16], vec![sym("movz"), 16, 0, 0], vec![sym("stur-x"), 16, 29, -8], vec![sym("stur-x"), 11, 29, -16], vec![sym("blr"), 10], vec![sym("lbl"), "rt_tail_guard_ret"], vec![sym("ldur-x"), 14, 29, -16], vec![sym("movz"), 15, 65532, 0], vec![sym("movk"), 15, 63, 1], vec![sym("and-r"), 12, 14, 15], vec![sym("movz"), 11, 0, 0], vec![sym("lbl"), ".La_tg_p1_lp"], vec![sym("cbz"), 12, ".La_tg_p2"], vec![sym("tbz"), 12, 0, ".La_tg_p1_sk"], vec![sym("bl"), "rt_tail_guard_chk"], vec![sym("lbl"), ".La_tg_p1_sk"], vec![sym("ubfm"), 12, 12, 1, 63], vec![sym("add-i"), 11, 11, 1], vec![sym("b"), ".La_tg_p1_lp"], vec![sym("lbl"), ".La_tg_p2"], vec![sym("tbz"), 14, 22, ".La_tg_p3"], vec![sym("movz"), 11, 1, 0], vec![sym("bl"), "rt_tail_guard_chk"], vec![sym("lbl"), ".La_tg_p3"], vec![sym("ubfm"), 12, 14, 23, 63], vec![sym("movz"), 11, 0, 0], vec![sym("lbl"), ".La_tg_p3_lp"], vec![sym("cbz"), 12, ".La_tg_done"], vec![sym("tbz"), 12, 0, ".La_tg_p3_sk"], vec![sym("bl"), "rt_tail_guard_chk"], vec![sym("lbl"), ".La_tg_p3_sk"], vec![sym("ubfm"), 12, 12, 1, 63], vec![sym("add-i"), 11, 11, 1], vec![sym("b"), ".La_tg_p3_lp"], vec![sym("lbl"), ".La_tg_done"], vec![sym("str-x"), 31, 28, 224], vec![sym("mov-rr"), 31, 29], vec![sym("ldp-post"), 29, 30, 31, 2], vec![sym("ret")], vec![sym("lbl"), "rt_tail_guard_chk"], vec![sym("str-x"), 31, 28, 224], vec![sym("cbz"), 11, ".La_tg_ok"], vec![sym("cmp-i"), 11, 1], vec![sym("bcond"), "ne", ".La_tg_c6"], vec![sym("and-bm"), 17, 0, 0, 2], vec![sym("cbz"), 17, ".La_tg_ok"], vec![sym("b"), "rt_err_i64_val"], vec![sym("lbl"), ".La_tg_c6"], vec![sym("cmp-i"), 11, 6], vec![sym("bcond"), "ne", ".La_tg_c17"], vec![sym("cmp-i"), 0, 7], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("and-bm"), 17, 0, 0, 2], vec![sym("cmp-i"), 17, 1], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_c17"], vec![sym("cmp-i"), 11, 17], vec![sym("bcond"), "ne", ".La_tg_c7"], vec![sym("and-bm"), 17, 0, 0, 2], vec![sym("cbz"), 17, ".La_tg_ok"], vec![sym("cmp-i"), 17, 6], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("cmp-i"), 17, 5], vec![sym("bcond"), "ne", "rt_err_type"], vec![sym("ldur-x"), 17, 0, -5], vec![sym("and-bm"), 17, 17, 61, 4], vec![sym("cmp-i"), 17, 216], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_c7"], vec![sym("cmp-i"), 11, 7], vec![sym("bcond"), "ne", ".La_tg_tags"], vec![sym("and-bm"), 17, 0, 0, 2], vec![sym("cmp-i"), 17, 5], vec![sym("bcond"), "ne", "rt_err_type"], vec![sym("ldur-x"), 17, 0, -5], vec![sym("and-bm"), 17, 17, 61, 4], vec![sym("cmp-i"), 17, 104], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("cmp-i"), 17, 120], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("cmp-i"), 17, 152], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_tags"], vec![sym("and-bm"), 17, 0, 0, 2], vec![sym("cmp-i"), 11, 3], vec![sym("bcond"), "ne", ".La_tg_t4"], vec![sym("cmp-i"), 17, 2], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_t4"], vec![sym("cmp-i"), 11, 4], vec![sym("bcond"), "ne", ".La_tg_t5"], vec![sym("cmp-i"), 17, 3], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_t5"], vec![sym("cmp-i"), 11, 5], vec![sym("bcond"), "ne", ".La_tg_t9"], vec![sym("cmp-i"), 17, 1], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_t9"], vec![sym("cmp-i"), 11, 9], vec![sym("bcond"), "ne", ".La_tg_t18"], vec![sym("cmp-i"), 17, 4], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_t18"], vec![sym("cmp-i"), 11, 18], vec![sym("bcond"), "ne", ".La_tg_sub"], vec![sym("cmp-i"), 17, 6], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_sub"], vec![sym("cmp-i"), 17, 5], vec![sym("bcond"), "ne", "rt_err_type"], vec![sym("ldur-x"), 17, 0, -5], vec![sym("and-bm"), 17, 17, 61, 4], vec![sym("cmp-i"), 11, 2], vec![sym("bcond"), "ne", ".La_tg_s8"], vec![sym("cmp-i"), 17, 216], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s8"], vec![sym("cmp-i"), 11, 8], vec![sym("bcond"), "ne", ".La_tg_s10"], vec![sym("cmp-i"), 17, 168], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s10"], vec![sym("cmp-i"), 11, 10], vec![sym("bcond"), "ne", ".La_tg_s11"], vec![sym("cmp-i"), 17, 200], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s11"], vec![sym("cmp-i"), 11, 11], vec![sym("bcond"), "ne", ".La_tg_s12"], vec![sym("cmp-i"), 17, 72], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s12"], vec![sym("cmp-i"), 11, 12], vec![sym("bcond"), "ne", ".La_tg_s13"], vec![sym("cmp-i"), 17, 136], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s13"], vec![sym("cmp-i"), 11, 13], vec![sym("bcond"), "ne", ".La_tg_s14"], vec![sym("cmp-i"), 17, 56], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s14"], vec![sym("cmp-i"), 11, 14], vec![sym("bcond"), "ne", ".La_tg_s15"], vec![sym("cmp-i"), 17, 88], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s15"], vec![sym("cmp-i"), 11, 15], vec![sym("bcond"), "ne", ".La_tg_s16"], vec![sym("cmp-i"), 17, 184], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s16"], vec![sym("cmp-i"), 11, 16], vec![sym("bcond"), "ne", ".La_tg_s19"], vec![sym("cmp-i"), 17, 248], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s19"], vec![sym("cmp-i"), 11, 19], vec![sym("bcond"), "ne", ".La_tg_s20"], vec![sym("cmp-i"), 17, 176], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s20"], vec![sym("cmp-i"), 11, 20], vec![sym("bcond"), "ne", ".La_tg_s21"], vec![sym("cmp-i"), 17, 120], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_s21"], vec![sym("cmp-i"), 11, 21], vec![sym("bcond"), "ne", "rt_err_type"], vec![sym("cmp-i"), 17, 152], vec![sym("bcond"), "eq", ".La_tg_ok"], vec![sym("b"), "rt_err_type"], vec![sym("lbl"), ".La_tg_ok"], vec![sym("ret")], vec![sym("lbl"), "rt_call_clo_vec"], vec![sym("and-bm"), 16, 0, 0, 2], vec![sym("cmp-i"), 16, 4], vec![sym("bcond"), "ne", "rt_err_notfn"], vec![sym("and-bm"), 16, 1, 0, 2], vec![sym("cmp-i"), 16, 5], vec![sym("bcond"), "ne", "rt_err_not_vec"], vec![sym("ldur-x"), 16, 1, -5], vec![sym("and-bm"), 16, 16, 61, 4], vec![sym("cmp-i"), 16, 104], vec![sym("bcond"), "ne", "rt_err_not_vec"], vec![sym("ldur-x"), 10, 0, 4], vec![sym("ldur-x"), 11, 0, 12], vec![sym("ldur-x"), 12, 1, 3], vec![sym("add-i"), 13, 1, 11], vec![sym("cmp-i"), 12, 1032], vec![sym("bcond"), "hi", "rt_err_arity"], vec![sym("cmn-i"), 11, 1], vec![sym("bcond"), "eq", ".La_ccv_var"], vec![sym("cmp-r"), 12, 11], vec![sym("bcond"), "ne", ".La_ccv_arerr"], vec![sym("mov-rr"), 9, 0], vec![sym("cmp-i"), 12, 8], vec![sym("bcond"), "le", ".La_ccv_regs"], vec![sym("sub-i"), 14, 12, 8], vec![sym("str-x"), 14, 28, 200], vec![sym("add-i"), 15, 28, 512], vec![sym("add-i"), 16, 13, 64], vec![sym("movz"), 17, 0, 0], vec![sym("lbl"), ".La_ccv_xlp"], vec![sym("cmp-r"), 17, 14], vec![sym("bcond"), "cs", ".La_ccv_regs"], vec![sym("add-r-lsl"), 0, 16, 17, 3], vec![sym("ldr-x"), 1, 0, 0], vec![sym("add-r-lsl"), 0, 15, 17, 3], vec![sym("str-x"), 1, 0, 0], vec![sym("add-i"), 17, 17, 1], vec![sym("b"), ".La_ccv_xlp"], vec![sym("lbl"), ".La_ccv_regs"], vec![sym("cmp-i"), 12, 1], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 0, 13, 0], vec![sym("cmp-i"), 12, 2], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 1, 13, 8], vec![sym("cmp-i"), 12, 3], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 2, 13, 16], vec![sym("cmp-i"), 12, 4], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 3, 13, 24], vec![sym("cmp-i"), 12, 5], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 4, 13, 32], vec![sym("cmp-i"), 12, 6], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 5, 13, 40], vec![sym("cmp-i"), 12, 7], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 6, 13, 48], vec![sym("cmp-i"), 12, 8], vec![sym("bcond"), "lt", ".La_ccv_go"], vec![sym("ldr-x"), 7, 13, 56], vec![sym("lbl"), ".La_ccv_go"], vec![sym("br"), 10], vec![sym("lbl"), ".La_ccv_arerr"], vec![sym("mov-rr"), 1, 12], vec![sym("b"), "rt_err_arity_clo"], vec![sym("lbl"), ".La_ccv_var"], vec![sym("orr-bm"), 14, 12, 0, 0], vec![sym("add-i"), 15, 14, 1], vec![sym("movz"), 16, 3, 0], vec![sym("lslv"), 15, 15, 16], vec![sym("ldr-x"), 16, 28, 504], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_ccv_stk_ok"], vec![sym("add-i"), 16, 16, 16], vec![sym("add-r"), 16, 16, 15], vec![sym("cmp-sp"), 31, 16], vec![sym("bcond"), "ls", "rt_sb_stack_err"], vec![sym("lbl"), ".La_ccv_stk_ok"], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31], vec![sym("sub-ext"), 31, 31, 15], vec![sym("stur-x"), 14, 29, -8], vec![sym("movz"), 16, 7, 0], vec![sym("stur-x"), 16, 29, -16], vec![sym("movz"), 15, 0, 0], vec![sym("lbl"), ".La_ccv_vlp"], vec![sym("cmp-r"), 15, 12], vec![sym("bcond"), "cs", ".La_ccv_vcall"], vec![sym("add-r-lsl"), 16, 13, 15, 3], vec![sym("ldr-x"), 17, 16, 0], vec![sym("movz"), 16, 3, 0], vec![sym("lslv"), 16, 15, 16], vec![sym("add-ext"), 16, 31, 16], vec![sym("str-x"), 17, 16, 0], vec![sym("add-i"), 15, 15, 1], vec![sym("b"), ".La_ccv_vlp"], vec![sym("lbl"), ".La_ccv_vcall"], vec![sym("mov-rr"), 9, 0], vec![sym("mov-rr"), 0, 12], vec![sym("mov-rr"), 1, 31], vec![sym("blr"), 10], vec![sym("ldr-x"), 16, 28, 224], vec![sym("cmp-r"), 16, 29], vec![sym("bcond"), "ne", ".La_ccv_nomv"], vec![sym("ldr-x"), 16, 29, 0], vec![sym("str-x"), 16, 28, 224], vec![sym("lbl"), ".La_ccv_nomv"], vec![sym("mov-rr"), 31, 29], vec![sym("ldp-post"), 29, 30, 31, 2], vec![sym("ret")], vec![sym("lbl"), "rt_clone_thread"], vec![sym("and-bm"), 2, 2, 60, 59], vec![sym("sub-i"), 9, 2, 32], vec![sym("str-x"), 0, 9, 0], vec![sym("str-x"), 1, 9, 8], vec![sym("str-x"), 3, 9, 16], vec![sym("str-x"), 31, 9, 24], vec![sym("movz"), 0, 3840, 0], vec![sym("movk"), 0, 5, 1], vec![sym("mov-rr"), 1, 9], vec![sym("movz"), 2, 0, 0], vec![sym("movz"), 3, 0, 0], vec![sym("movz"), 4, 0, 0], vec![sym("movz"), 8, 220, 0], vec![sym("svc"), 0], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", ".La_clone_child"], vec![sym("ret")], vec![sym("lbl"), ".La_clone_child"], vec![sym("ldr-x"), 9, 31, 0], vec![sym("ldr-x"), 0, 31, 8], vec![sym("ldr-x"), 28, 31, 16], vec![sym("add-i"), 31, 31, 32], vec![sym("msr-tpidr"), 28], vec![sym("str-x"), 28, 28, 0], vec![sym("movz"), 29, 0, 0], vec![sym("movz"), 19, 7, 0], vec![sym("movz"), 20, 7, 0], vec![sym("movz"), 21, 7, 0], vec![sym("movz"), 22, 7, 0], vec![sym("ldr-x"), 27, 28, 16], vec![sym("ldr-x"), 26, 28, 24], vec![sym("ldr-x"), 16, 28, 504], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "ne", ".La_clone_sg_ok"], vec![sym("sub-i12"), 16, 31, 64], vec![sym("str-x"), 16, 28, 504], vec![sym("lbl"), ".La_clone_sg_ok"], vec![sym("blr"), 9], vec![sym("movz"), 0, 0, 0], vec![sym("movz"), 8, 93, 0], vec![sym("svc"), 0]]
}

/// Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
/// `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
pub fn xa_be_a64_tramp_try_ir() -> Val {
    vec![vec![sym("lbl"), "rt_b_xa_try"], vec![sym("ldr-x"), 16, 28, 320], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_try_mok"], vec![sym("cmp-i"), 16, 3], vec![sym("bcond"), "ne", ".La_try_nested_err"], vec![sym("lbl"), ".La_try_mok"], vec![sym("and-bm"), 16, 0, 0, 2], vec![sym("cmp-i"), 16, 4], vec![sym("bcond"), "ne", ".La_try_notfn"], vec![sym("ldr-x"), 16, 28, 504], vec![sym("cmp-sp"), 31, 16], vec![sym("bcond"), "ls", "rt_sb_stack_err"], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31], vec![sym("sub-i"), 31, 31, 320], vec![sym("movz"), 16, 6, 0], vec![sym("stur-x"), 16, 29, -8], vec![sym("stur-x"), 19, 29, -16], vec![sym("stur-x"), 20, 29, -24], vec![sym("stur-x"), 21, 29, -32], vec![sym("stur-x"), 22, 29, -40], vec![sym("stur-x"), 0, 29, -48], vec![sym("movz"), 16, 7, 0], vec![sym("stur-x"), 16, 29, -56], vec![sym("stur-x"), 23, 29, -64], vec![sym("stur-x"), 24, 29, -72], vec![sym("stur-x"), 25, 29, -80], vec![sym("stur-d"), 8, 29, -88], vec![sym("stur-d"), 9, 29, -96], vec![sym("stur-d"), 10, 29, -104], vec![sym("stur-d"), 11, 29, -112], vec![sym("stur-d"), 12, 29, -120], vec![sym("stur-d"), 13, 29, -128], vec![sym("stur-d"), 14, 29, -136], vec![sym("stur-d"), 15, 29, -144], vec![sym("ldr-x"), 16, 28, 320], vec![sym("stur-x"), 16, 29, -152], vec![sym("ldr-x"), 16, 28, 344], vec![sym("stur-x"), 16, 29, -160], vec![sym("ldr-x"), 16, 28, 352], vec![sym("stur-x"), 16, 29, -168], vec![sym("ldr-x"), 16, 28, 360], vec![sym("stur-x"), 16, 29, -176], vec![sym("ldr-x"), 16, 28, 376], vec![sym("stur-x"), 16, 29, -184], vec![sym("ldr-x"), 16, 28, 384], vec![sym("stur-x"), 16, 29, -192], vec![sym("ldr-x"), 16, 28, 392], vec![sym("stur-x"), 16, 29, -200], vec![sym("ldr-x"), 16, 28, 208], vec![sym("stur-x"), 16, 29, -208], vec![sym("ldr-x"), 16, 28, 224], vec![sym("stur-x"), 16, 29, -216], vec![sym("ldr-x"), 16, 28, 504], vec![sym("stur-x"), 16, 29, -224], vec![sym("ldr-x"), 16, 28, 496], vec![sym("stur-x"), 16, 29, -240], vec![sym("add-i12"), 17, 28, 15], vec![sym("ldr-x"), 16, 17, 4056], vec![sym("stur-x"), 16, 29, -232], vec![sym("ldr-x"), 16, 17, 1960], vec![sym("str-x"), 16, 31, 0], vec![sym("ldr-x"), 16, 17, 4088], vec![sym("str-x"), 16, 31, 8], vec![sym("ldr-x"), 16, 17, 1968], vec![sym("str-x"), 16, 31, 24], vec![sym("add-i12"), 17, 28, 17], vec![sym("ldr-x"), 16, 17, 64], vec![sym("str-x"), 16, 31, 16], vec![sym("ldr-x"), 16, 17, 24], vec![sym("str-x"), 16, 31, 32], vec![sym("ldr-x"), 16, 17, 32], vec![sym("str-x"), 16, 31, 40], vec![sym("ldr-x"), 16, 17, 40], vec![sym("str-x"), 16, 31, 48], vec![sym("ldr-x"), 16, 17, 48], vec![sym("str-x"), 16, 31, 56], vec![sym("ldr-x"), 16, 17, 56], vec![sym("str-x"), 16, 31, 64], vec![sym("ldr-x"), 9, 28, 208], vec![sym("cmp-i"), 9, 0], vec![sym("bcond"), "eq", ".La_try_cb_zero"], vec![sym("add-i"), 10, 9, 32], vec![sym("add-i12"), 11, 28, 15], vec![sym("add-i"), 11, 11, 1952], vec![sym("cmp-r"), 10, 11], vec![sym("bcond"), "ne", ".La_try_cb_nj"], vec![sym("add-i12"), 10, 28, 16], vec![sym("add-i"), 10, 10, 1088], vec![sym("b"), ".La_try_cb_push"], vec![sym("lbl"), ".La_try_cb_nj"], vec![sym("add-i12"), 11, 28, 17], vec![sym("cmp-r"), 10, 11], vec![sym("bcond"), "cs", "rt_err_catch_depth"], vec![sym("b"), ".La_try_cb_push"], vec![sym("lbl"), ".La_try_cb_zero"], vec![sym("add-i12"), 10, 28, 2], vec![sym("add-i"), 10, 10, 512], vec![sym("lbl"), ".La_try_cb_push"], vec![sym("str-x"), 9, 10, 0], vec![sym("str-x"), 29, 10, 8], vec![sym("mov-rr"), 16, 31], vec![sym("str-x"), 16, 10, 16], vec![sym("adr-lbl"), 16, "rt_bad_ret"], vec![sym("str-x"), 16, 10, 24], vec![sym("str-x"), 10, 28, 208], vec![sym("str-x"), 29, 28, 344], vec![sym("mov-rr"), 16, 31], vec![sym("str-x"), 16, 28, 352], vec![sym("adr-lbl"), 16, "rt_try_catch"], vec![sym("str-x"), 16, 28, 360], vec![sym("str-x"), 23, 28, 376], vec![sym("str-x"), 24, 28, 384], vec![sym("str-x"), 25, 28, 392], vec![sym("add-i12"), 17, 28, 17], vec![sym("str-x"), 31, 17, 24], vec![sym("str-x"), 31, 17, 32], vec![sym("str-x"), 31, 17, 40], vec![sym("str-x"), 31, 17, 48], vec![sym("str-x"), 31, 17, 56], vec![sym("str-x"), 31, 17, 64], vec![sym("ldr-x"), 16, 28, 400], vec![sym("add-i12"), 17, 28, 15], vec![sym("str-x"), 16, 17, 1968], vec![sym("sub-i12"), 16, 31, 256], vec![sym("mov-rr"), 17, 31], vec![sym("cmp-r"), 16, 17], vec![sym("bcond"), "cc", ".La_try_nw"], vec![sym("movz"), 16, 0, 0], vec![sym("lbl"), ".La_try_nw"], vec![sym("ldr-x"), 17, 28, 504], vec![sym("cmp-i"), 17, 0], vec![sym("bcond"), "eq", ".La_try_fok"], vec![sym("cmp-r"), 16, 17], vec![sym("bcond"), "cs", ".La_try_fok"], vec![sym("mov-rr"), 16, 17], vec![sym("lbl"), ".La_try_fok"], vec![sym("str-x"), 16, 28, 504], vec![sym("movz"), 16, 3, 0], vec![sym("str-x"), 16, 28, 320], vec![sym("ldur-x"), 0, 29, -48], vec![sym("movz"), 1, 0, 0], vec![sym("mov-rr"), 2, 31], vec![sym("bl"), "rt_call_clo"], vec![sym("stur-x"), 0, 29, -48], vec![sym("ldur-x"), 16, 29, -152], vec![sym("str-x"), 16, 28, 320], vec![sym("ldur-x"), 16, 29, -160], vec![sym("str-x"), 16, 28, 344], vec![sym("ldur-x"), 16, 29, -168], vec![sym("str-x"), 16, 28, 352], vec![sym("ldur-x"), 16, 29, -176], vec![sym("str-x"), 16, 28, 360], vec![sym("ldur-x"), 16, 29, -184], vec![sym("str-x"), 16, 28, 376], vec![sym("ldur-x"), 16, 29, -192], vec![sym("str-x"), 16, 28, 384], vec![sym("ldur-x"), 16, 29, -200], vec![sym("str-x"), 16, 28, 392], vec![sym("ldur-x"), 16, 29, -208], vec![sym("str-x"), 16, 28, 208], vec![sym("ldur-x"), 16, 29, -216], vec![sym("str-x"), 16, 28, 224], vec![sym("ldur-x"), 16, 29, -224], vec![sym("str-x"), 16, 28, 504], vec![sym("ldur-x"), 16, 29, -240], vec![sym("str-x"), 16, 28, 496], vec![sym("add-i12"), 17, 28, 15], vec![sym("ldr-x"), 16, 31, 0], vec![sym("str-x"), 16, 17, 1960], vec![sym("ldr-x"), 16, 31, 8], vec![sym("str-x"), 16, 17, 4088], vec![sym("ldr-x"), 16, 31, 24], vec![sym("str-x"), 16, 17, 1968], vec![sym("add-i12"), 17, 28, 17], vec![sym("ldr-x"), 16, 31, 16], vec![sym("str-x"), 16, 17, 64], vec![sym("ldr-x"), 16, 31, 32], vec![sym("str-x"), 16, 17, 24], vec![sym("ldr-x"), 16, 31, 40], vec![sym("str-x"), 16, 17, 32], vec![sym("ldr-x"), 16, 31, 48], vec![sym("str-x"), 16, 17, 40], vec![sym("ldr-x"), 16, 31, 56], vec![sym("str-x"), 16, 17, 48], vec![sym("ldr-x"), 16, 31, 64], vec![sym("str-x"), 16, 17, 56], vec![sym("str-x"), 31, 28, 200], vec![sym("adr-lbl"), 0, "a64_str_ok_raw"], vec![sym("movz"), 1, 2, 0], vec![sym("bl"), "rt_intern_buf"], vec![sym("stur-x"), 0, 29, -56], vec![sym("b"), ".La_try_mkvec"], vec![sym("lbl"), "rt_try_catch"], vec![sym("ldr-x"), 29, 28, 344], vec![sym("ldr-x"), 16, 28, 352], vec![sym("mov-rr"), 31, 16], vec![sym("ldur-x"), 19, 29, -16], vec![sym("ldur-x"), 20, 29, -24], vec![sym("ldur-x"), 21, 29, -32], vec![sym("ldur-x"), 22, 29, -40], vec![sym("stur-x"), 0, 29, -48], vec![sym("ldur-x"), 16, 29, -152], vec![sym("str-x"), 16, 28, 320], vec![sym("ldur-x"), 16, 29, -160], vec![sym("str-x"), 16, 28, 344], vec![sym("ldur-x"), 16, 29, -168], vec![sym("str-x"), 16, 28, 352], vec![sym("ldur-x"), 16, 29, -176], vec![sym("str-x"), 16, 28, 360], vec![sym("ldur-x"), 16, 29, -184], vec![sym("str-x"), 16, 28, 376], vec![sym("ldur-x"), 16, 29, -192], vec![sym("str-x"), 16, 28, 384], vec![sym("ldur-x"), 16, 29, -200], vec![sym("str-x"), 16, 28, 392], vec![sym("ldur-x"), 16, 29, -208], vec![sym("str-x"), 16, 28, 208], vec![sym("ldur-x"), 16, 29, -216], vec![sym("str-x"), 16, 28, 224], vec![sym("ldur-x"), 16, 29, -224], vec![sym("str-x"), 16, 28, 504], vec![sym("ldur-x"), 16, 29, -240], vec![sym("str-x"), 16, 28, 496], vec![sym("add-i12"), 17, 28, 15], vec![sym("ldr-x"), 16, 31, 0], vec![sym("str-x"), 16, 17, 1960], vec![sym("ldr-x"), 16, 31, 8], vec![sym("str-x"), 16, 17, 4088], vec![sym("ldr-x"), 16, 31, 24], vec![sym("str-x"), 16, 17, 1968], vec![sym("add-i12"), 17, 28, 17], vec![sym("ldr-x"), 16, 31, 16], vec![sym("str-x"), 16, 17, 64], vec![sym("ldr-x"), 16, 31, 32], vec![sym("str-x"), 16, 17, 24], vec![sym("ldr-x"), 16, 31, 40], vec![sym("str-x"), 16, 17, 32], vec![sym("ldr-x"), 16, 31, 48], vec![sym("str-x"), 16, 17, 40], vec![sym("ldr-x"), 16, 31, 56], vec![sym("str-x"), 16, 17, 48], vec![sym("ldr-x"), 16, 31, 64], vec![sym("str-x"), 16, 17, 56], vec![sym("str-x"), 31, 28, 200], vec![sym("add-i12"), 16, 28, 15], vec![sym("ldr-x"), 16, 16, 4056], vec![sym("ldur-x"), 17, 29, -232], vec![sym("cmp-r"), 16, 17], vec![sym("bcond"), "ls", ".La_try_noar"], vec![sym("mov-rr"), 0, 29], vec![sym("movz"), 1, 0, 0], vec![sym("bl"), "rt_arena_unwind_to"], vec![sym("lbl"), ".La_try_noar"], vec![sym("adr-lbl"), 0, "a64_str_err_raw"], vec![sym("movz"), 1, 3, 0], vec![sym("bl"), "rt_intern_buf"], vec![sym("stur-x"), 0, 29, -56], vec![sym("lbl"), ".La_try_mkvec"], vec![sym("movz"), 0, 2, 0], vec![sym("sub-i"), 1, 29, 56], vec![sym("bl"), "rt_b_vec"], vec![sym("ldur-x"), 19, 29, -16], vec![sym("ldur-x"), 20, 29, -24], vec![sym("ldur-x"), 21, 29, -32], vec![sym("ldur-x"), 22, 29, -40], vec![sym("ldur-x"), 23, 29, -64], vec![sym("ldur-x"), 24, 29, -72], vec![sym("ldur-x"), 25, 29, -80], vec![sym("ldur-d"), 8, 29, -88], vec![sym("ldur-d"), 9, 29, -96], vec![sym("ldur-d"), 10, 29, -104], vec![sym("ldur-d"), 11, 29, -112], vec![sym("ldur-d"), 12, 29, -120], vec![sym("ldur-d"), 13, 29, -128], vec![sym("ldur-d"), 14, 29, -136], vec![sym("ldur-d"), 15, 29, -144], vec![sym("mov-rr"), 31, 29], vec![sym("ldp-post"), 29, 30, 31, 2], vec![sym("ret")], vec![sym("lbl"), ".La_try_notfn"], vec![sym("adr-lbl"), 0, "a64_d_msg_bad_try"], vec![sym("add-i"), 0, 0, 2], vec![sym("b"), "rt_fatal_str"], vec![sym("lbl"), ".La_try_nested_err"], vec![sym("adr-lbl"), 0, "a64_d_msg_sb_try"], vec![sym("add-i"), 0, 0, 2], vec![sym("b"), "rt_fatal_str"], vec![sym("lbl"), "rt_bad_ret"], vec![sym("adr-lbl"), 0, "a64_d_msg_bad_ret"], vec![sym("add-i"), 0, 0, 2], vec![sym("b"), "rt_fatal_str"], vec![sym("lbl"), "rt_unwind_return"], vec![sym("ldr-x"), 9, 28, 208], vec![sym("cmp-i"), 9, 0], vec![sym("bcond"), "eq", "rt_bad_ret"], vec![sym("add-i12"), 16, 28, 15], vec![sym("ldr-x"), 16, 16, 4056], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_ur_noarena"], vec![sym("stp-pre"), 0, 9, 31, -2], vec![sym("ldr-x"), 0, 9, 8], vec![sym("mov-rr"), 1, 9], vec![sym("bl"), "rt_arena_unwind_to"], vec![sym("ldp-post"), 0, 9, 31, 2], vec![sym("lbl"), ".La_ur_noarena"], vec![sym("ldr-x"), 10, 9, 0], vec![sym("str-x"), 10, 28, 208], vec![sym("ldr-x"), 29, 9, 8], vec![sym("ldr-x"), 16, 9, 16], vec![sym("mov-rr"), 31, 16], vec![sym("str-x"), 31, 28, 224], vec![sym("ldr-x"), 16, 9, 24], vec![sym("br"), 16]]
}

/// Emit AArch64 JIT/sandbox invocation and unwind trampolines: `rt_jit_invoke_tramp` (raw + sandboxed modes
/// with fuel/memory/stack isolation), `rt_sb_catch_a64`, and `rt_sb_longjmp`.
pub fn xa_be_a64_tramp_sb_ir() -> Val {
    vec![vec![sym("lbl"), "rt_jit_invoke_tramp"], vec![sym("cmp-i"), 3, 0], vec![sym("bcond"), "ne", ".La_jit_sb"], vec![sym("mov-rr"), 9, 0], vec![sym("mov-rr"), 13, 1], vec![sym("mov-rr"), 12, 2], vec![sym("cmp-i"), 13, 8], vec![sym("bcond"), "le", ".La_jit0_regs"], vec![sym("sub-i"), 14, 13, 8], vec![sym("cmp-i"), 14, 1024], vec![sym("bcond"), "hi", "rt_err_arity"], vec![sym("str-x"), 14, 28, 200], vec![sym("add-i"), 15, 28, 512], vec![sym("add-i"), 16, 12, 64], vec![sym("movz"), 17, 0, 0], vec![sym("lbl"), ".La_jit0_xlp"], vec![sym("cmp-r"), 17, 14], vec![sym("bcond"), "cs", ".La_jit0_regs"], vec![sym("add-r-lsl"), 0, 16, 17, 3], vec![sym("ldr-x"), 1, 0, 0], vec![sym("add-r-lsl"), 0, 15, 17, 3], vec![sym("str-x"), 1, 0, 0], vec![sym("add-i"), 17, 17, 1], vec![sym("b"), ".La_jit0_xlp"], vec![sym("lbl"), ".La_jit0_regs"], vec![sym("cmp-i"), 13, 1], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 0, 12, 0], vec![sym("cmp-i"), 13, 2], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 1, 12, 8], vec![sym("cmp-i"), 13, 3], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 2, 12, 16], vec![sym("cmp-i"), 13, 4], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 3, 12, 24], vec![sym("cmp-i"), 13, 5], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 4, 12, 32], vec![sym("cmp-i"), 13, 6], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 5, 12, 40], vec![sym("cmp-i"), 13, 7], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 6, 12, 48], vec![sym("cmp-i"), 13, 8], vec![sym("bcond"), "lt", ".La_jit0_go"], vec![sym("ldr-x"), 7, 12, 56], vec![sym("lbl"), ".La_jit0_go"], vec![sym("br"), 9], vec![sym("lbl"), ".La_jit_sb"], vec![sym("ldr-x"), 16, 28, 504], vec![sym("cmp-sp"), 31, 16], vec![sym("bcond"), "ls", "rt_sb_stack_err"], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31], vec![sym("sub-i"), 31, 31, 336], vec![sym("movz"), 16, 6, 0], vec![sym("stur-x"), 16, 29, -8], vec![sym("stur-x"), 19, 29, -16], vec![sym("stur-x"), 20, 29, -24], vec![sym("stur-x"), 21, 29, -32], vec![sym("stur-x"), 22, 29, -40], vec![sym("movz"), 16, 7, 0], vec![sym("stur-x"), 16, 29, -48], vec![sym("stur-x"), 16, 29, -56], vec![sym("stur-x"), 23, 29, -64], vec![sym("stur-x"), 24, 29, -72], vec![sym("stur-x"), 25, 29, -80], vec![sym("stur-d"), 8, 29, -88], vec![sym("stur-d"), 9, 29, -96], vec![sym("stur-d"), 10, 29, -104], vec![sym("stur-d"), 11, 29, -112], vec![sym("stur-d"), 12, 29, -120], vec![sym("stur-d"), 13, 29, -128], vec![sym("stur-d"), 14, 29, -136], vec![sym("stur-d"), 15, 29, -144], vec![sym("ldr-x"), 16, 28, 320], vec![sym("stur-x"), 16, 29, -152], vec![sym("ldr-x"), 16, 28, 344], vec![sym("stur-x"), 16, 29, -160], vec![sym("ldr-x"), 16, 28, 352], vec![sym("stur-x"), 16, 29, -168], vec![sym("ldr-x"), 16, 28, 360], vec![sym("stur-x"), 16, 29, -176], vec![sym("ldr-x"), 16, 28, 376], vec![sym("stur-x"), 16, 29, -184], vec![sym("ldr-x"), 16, 28, 384], vec![sym("stur-x"), 16, 29, -192], vec![sym("ldr-x"), 16, 28, 392], vec![sym("stur-x"), 16, 29, -200], vec![sym("ldr-x"), 16, 28, 208], vec![sym("stur-x"), 16, 29, -208], vec![sym("ldr-x"), 16, 28, 224], vec![sym("stur-x"), 16, 29, -216], vec![sym("ldr-x"), 16, 28, 496], vec![sym("stur-x"), 16, 29, -224], vec![sym("ldr-x"), 16, 28, 504], vec![sym("stur-x"), 16, 29, -232], vec![sym("add-i12"), 16, 28, 15], vec![sym("ldr-x"), 16, 16, 4056], vec![sym("stur-x"), 16, 29, -240], vec![sym("ldr-x"), 16, 28, 368], vec![sym("stur-x"), 16, 29, -248], vec![sym("str-x"), 0, 31, 0], vec![sym("str-x"), 1, 31, 8], vec![sym("str-x"), 2, 31, 16], vec![sym("str-x"), 3, 31, 24], vec![sym("ldr-x"), 16, 28, 408], vec![sym("str-x"), 16, 31, 32], vec![sym("ldr-x"), 16, 28, 416], vec![sym("str-x"), 16, 31, 40], vec![sym("ldr-x"), 16, 28, 424], vec![sym("str-x"), 16, 31, 48], vec![sym("str-x"), 4, 31, 56], vec![sym("str-x"), 5, 31, 64], vec![sym("str-x"), 6, 31, 72], vec![sym("ldr-x"), 9, 28, 208], vec![sym("cmp-i"), 9, 0], vec![sym("bcond"), "eq", ".La_jit_cb_zero"], vec![sym("add-i"), 10, 9, 32], vec![sym("add-i12"), 11, 28, 15], vec![sym("add-i"), 11, 11, 1952], vec![sym("cmp-r"), 10, 11], vec![sym("bcond"), "cs", "rt_err_catch_depth"], vec![sym("b"), ".La_jit_cb_push"], vec![sym("lbl"), ".La_jit_cb_zero"], vec![sym("add-i12"), 10, 28, 2], vec![sym("add-i"), 10, 10, 512], vec![sym("lbl"), ".La_jit_cb_push"], vec![sym("str-x"), 9, 10, 0], vec![sym("str-x"), 29, 10, 8], vec![sym("mov-rr"), 16, 31], vec![sym("str-x"), 16, 10, 16], vec![sym("adr-lbl"), 16, "rt_bad_ret"], vec![sym("str-x"), 16, 10, 24], vec![sym("str-x"), 10, 28, 208], vec![sym("str-x"), 29, 28, 344], vec![sym("mov-rr"), 16, 31], vec![sym("str-x"), 16, 28, 352], vec![sym("adr-lbl"), 16, "rt_sb_catch_a64"], vec![sym("str-x"), 16, 28, 360], vec![sym("str-x"), 23, 28, 376], vec![sym("str-x"), 24, 28, 384], vec![sym("str-x"), 25, 28, 392], vec![sym("ldr-x"), 16, 31, 56], vec![sym("str-x"), 16, 28, 328], vec![sym("ldr-x"), 16, 31, 64], vec![sym("str-x"), 16, 28, 336], vec![sym("ldr-x"), 16, 31, 72], vec![sym("str-x"), 16, 28, 496], vec![sym("ldr-x"), 16, 31, 24], vec![sym("str-x"), 16, 28, 320], vec![sym("cmp-i"), 16, 2], vec![sym("bcond"), "ne", ".La_jit_no_m2"], vec![sym("str-x"), 27, 28, 408], vec![sym("str-x"), 26, 28, 368], vec![sym("str-x"), 31, 28, 416], vec![sym("str-x"), 31, 28, 424], vec![sym("ldr-x"), 16, 31, 64], vec![sym("add-r"), 17, 27, 16], vec![sym("cmp-r"), 17, 27], vec![sym("bcond"), "cc", ".La_jit_no_m2"], vec![sym("cmp-r"), 17, 26], vec![sym("bcond"), "cs", ".La_jit_no_m2"], vec![sym("mov-rr"), 26, 17], vec![sym("lbl"), ".La_jit_no_m2"], vec![sym("ldr-x"), 9, 31, 0], vec![sym("ldr-x"), 13, 31, 8], vec![sym("ldr-x"), 12, 31, 16], vec![sym("add-i12"), 16, 28, 15], vec![sym("ldr-x"), 16, 16, 4032], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_jit_nosbstk"], vec![sym("str-x"), 16, 28, 504], vec![sym("movz"), 17, 65520, 0], vec![sym("movk"), 17, 253, 1], vec![sym("add-r"), 16, 16, 17], vec![sym("mov-rr"), 31, 16], vec![sym("b"), ".La_jit_stk_ok"], vec![sym("lbl"), ".La_jit_nosbstk"], vec![sym("mov-rr"), 16, 31], vec![sym("sub-i12"), 16, 16, 256], vec![sym("cmp-sp"), 31, 16], vec![sym("bcond"), "hi", ".La_jit_nw"], vec![sym("movz"), 16, 0, 0], vec![sym("lbl"), ".La_jit_nw"], vec![sym("ldr-x"), 17, 28, 504], vec![sym("cmp-i"), 17, 0], vec![sym("bcond"), "eq", ".La_jit_set_sg"], vec![sym("cmp-r"), 16, 17], vec![sym("bcond"), "ls", ".La_jit_stk_ok"], vec![sym("lbl"), ".La_jit_set_sg"], vec![sym("str-x"), 16, 28, 504], vec![sym("lbl"), ".La_jit_stk_ok"], vec![sym("cmp-i"), 13, 8], vec![sym("bcond"), "le", ".La_jit_regs"], vec![sym("sub-i"), 14, 13, 8], vec![sym("cmp-i"), 14, 1024], vec![sym("bcond"), "hi", "rt_err_arity"], vec![sym("str-x"), 14, 28, 200], vec![sym("add-i"), 15, 28, 512], vec![sym("add-i"), 16, 12, 64], vec![sym("movz"), 17, 0, 0], vec![sym("lbl"), ".La_jit_xlp"], vec![sym("cmp-r"), 17, 14], vec![sym("bcond"), "cs", ".La_jit_regs"], vec![sym("add-r-lsl"), 0, 16, 17, 3], vec![sym("ldr-x"), 1, 0, 0], vec![sym("add-r-lsl"), 0, 15, 17, 3], vec![sym("str-x"), 1, 0, 0], vec![sym("add-i"), 17, 17, 1], vec![sym("b"), ".La_jit_xlp"], vec![sym("lbl"), ".La_jit_regs"], vec![sym("cmp-i"), 13, 1], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 0, 12, 0], vec![sym("cmp-i"), 13, 2], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 1, 12, 8], vec![sym("cmp-i"), 13, 3], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 2, 12, 16], vec![sym("cmp-i"), 13, 4], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 3, 12, 24], vec![sym("cmp-i"), 13, 5], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 4, 12, 32], vec![sym("cmp-i"), 13, 6], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 5, 12, 40], vec![sym("cmp-i"), 13, 7], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 6, 12, 48], vec![sym("cmp-i"), 13, 8], vec![sym("bcond"), "lt", ".La_jit_go"], vec![sym("ldr-x"), 7, 12, 56], vec![sym("lbl"), ".La_jit_go"], vec![sym("blr"), 9], vec![sym("ldr-x"), 16, 28, 352], vec![sym("mov-rr"), 31, 16], vec![sym("stur-x"), 0, 29, -48], vec![sym("ldr-x"), 16, 31, 24], vec![sym("cmp-i"), 16, 2], vec![sym("bcond"), "ne", ".La_jit_n2"], vec![sym("ldr-x"), 16, 28, 368], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_jit_n2"], vec![sym("mov-rr"), 26, 16], vec![sym("lbl"), ".La_jit_n2"], vec![sym("ldur-x"), 16, 29, -152], vec![sym("str-x"), 16, 28, 320], vec![sym("ldur-x"), 16, 29, -160], vec![sym("str-x"), 16, 28, 344], vec![sym("ldur-x"), 16, 29, -168], vec![sym("str-x"), 16, 28, 352], vec![sym("ldur-x"), 16, 29, -176], vec![sym("str-x"), 16, 28, 360], vec![sym("ldur-x"), 16, 29, -184], vec![sym("str-x"), 16, 28, 376], vec![sym("ldur-x"), 16, 29, -192], vec![sym("str-x"), 16, 28, 384], vec![sym("ldur-x"), 16, 29, -200], vec![sym("str-x"), 16, 28, 392], vec![sym("ldur-x"), 16, 29, -208], vec![sym("str-x"), 16, 28, 208], vec![sym("ldur-x"), 16, 29, -216], vec![sym("str-x"), 16, 28, 224], vec![sym("ldur-x"), 16, 29, -224], vec![sym("str-x"), 16, 28, 496], vec![sym("ldur-x"), 16, 29, -232], vec![sym("str-x"), 16, 28, 504], vec![sym("ldur-x"), 16, 29, -248], vec![sym("str-x"), 16, 28, 368], vec![sym("str-x"), 31, 28, 200], vec![sym("add-i12"), 16, 28, 15], vec![sym("ldr-x"), 16, 16, 4056], vec![sym("ldur-x"), 17, 29, -240], vec![sym("cmp-r"), 16, 17], vec![sym("bcond"), "ls", ".La_jit_noar1"], vec![sym("ldur-x"), 0, 29, -240], vec![sym("movz"), 1, 0, 0], vec![sym("bl"), "rt_arena_unwind_to_depth"], vec![sym("lbl"), ".La_jit_noar1"], vec![sym("adr-lbl"), 0, "a64_str_ok_raw"], vec![sym("movz"), 1, 2, 0], vec![sym("bl"), "rt_intern_buf"], vec![sym("stur-x"), 0, 29, -56], vec![sym("b"), ".La_jit_mkvec"], vec![sym("lbl"), "rt_sb_catch_a64"], vec![sym("stur-x"), 0, 29, -48], vec![sym("ldr-x"), 16, 31, 24], vec![sym("cmp-i"), 16, 2], vec![sym("bcond"), "ne", ".La_jit_c2"], vec![sym("ldr-x"), 16, 28, 368], vec![sym("cmp-i"), 16, 0], vec![sym("bcond"), "eq", ".La_jit_c2"], vec![sym("mov-rr"), 26, 16], vec![sym("lbl"), ".La_jit_c2"], vec![sym("ldur-x"), 16, 29, -152], vec![sym("str-x"), 16, 28, 320], vec![sym("ldur-x"), 16, 29, -160], vec![sym("str-x"), 16, 28, 344], vec![sym("ldur-x"), 16, 29, -168], vec![sym("str-x"), 16, 28, 352], vec![sym("ldur-x"), 16, 29, -176], vec![sym("str-x"), 16, 28, 360], vec![sym("ldur-x"), 16, 29, -184], vec![sym("str-x"), 16, 28, 376], vec![sym("ldur-x"), 16, 29, -192], vec![sym("str-x"), 16, 28, 384], vec![sym("ldur-x"), 16, 29, -200], vec![sym("str-x"), 16, 28, 392], vec![sym("ldur-x"), 16, 29, -208], vec![sym("str-x"), 16, 28, 208], vec![sym("ldur-x"), 16, 29, -216], vec![sym("str-x"), 16, 28, 224], vec![sym("ldur-x"), 16, 29, -224], vec![sym("str-x"), 16, 28, 496], vec![sym("ldur-x"), 16, 29, -232], vec![sym("str-x"), 16, 28, 504], vec![sym("ldur-x"), 16, 29, -248], vec![sym("str-x"), 16, 28, 368], vec![sym("str-x"), 31, 28, 200], vec![sym("add-i12"), 16, 28, 15], vec![sym("ldr-x"), 16, 16, 4056], vec![sym("ldur-x"), 17, 29, -240], vec![sym("cmp-r"), 16, 17], vec![sym("bcond"), "ls", ".La_jit_noar2"], vec![sym("ldur-x"), 0, 29, -240], vec![sym("movz"), 1, 0, 0], vec![sym("bl"), "rt_arena_unwind_to_depth"], vec![sym("lbl"), ".La_jit_noar2"], vec![sym("adr-lbl"), 0, "a64_str_err_raw"], vec![sym("movz"), 1, 3, 0], vec![sym("bl"), "rt_intern_buf"], vec![sym("stur-x"), 0, 29, -56], vec![sym("lbl"), ".La_jit_mkvec"], vec![sym("movz"), 0, 2, 0], vec![sym("sub-i"), 1, 29, 56], vec![sym("bl"), "rt_b_vec"], vec![sym("ldur-x"), 19, 29, -16], vec![sym("ldur-x"), 20, 29, -24], vec![sym("ldur-x"), 21, 29, -32], vec![sym("ldur-x"), 22, 29, -40], vec![sym("ldur-x"), 23, 29, -64], vec![sym("ldur-x"), 24, 29, -72], vec![sym("ldur-x"), 25, 29, -80], vec![sym("ldur-d"), 8, 29, -88], vec![sym("ldur-d"), 9, 29, -96], vec![sym("ldur-d"), 10, 29, -104], vec![sym("ldur-d"), 11, 29, -112], vec![sym("ldur-d"), 12, 29, -120], vec![sym("ldur-d"), 13, 29, -128], vec![sym("ldur-d"), 14, 29, -136], vec![sym("ldur-d"), 15, 29, -144], vec![sym("mov-rr"), 31, 29], vec![sym("ldp-post"), 29, 30, 31, 2], vec![sym("ret")], vec![sym("lbl"), "rt_sb_longjmp"], vec![sym("ldr-x"), 29, 28, 344], vec![sym("ldr-x"), 16, 28, 352], vec![sym("mov-rr"), 31, 16], vec![sym("ldr-x"), 23, 28, 376], vec![sym("ldr-x"), 24, 28, 384], vec![sym("ldr-x"), 25, 28, 392], vec![sym("ldr-x"), 16, 28, 360], vec![sym("br"), 16], vec![sym("lbl"), "rt_sha256_blocks_shani"], vec![sym("ret")]]
}

/// Concatenate all hand-written AArch64 startup, GC, closure, thread, try/catch, and sandbox trampolines.
pub fn xa_be_a64_trampoline_ir() -> Val {
    xa_append_fast(xa_be_a64_tramp_start_ir(), xa_append_fast(xa_be_a64_tramp_core_ir(), xa_append_fast(xa_be_a64_tramp_try_ir(), xa_be_a64_tramp_sb_ir())))
}

/// Pure AArch64 initializer helpers (syms, bigs, quotes) without x86 codegen
/// Emit startup code interning every static symbol literal via `rt_intern_buf` into its `xsym_*` global.
pub fn xa_be_a64_init_syms_loop(symord: Val, cmod: Val, acc: Val) -> Val {
    if symord.is_none() {
        acc
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let nm = tail(ent);
        let slbl = xa_obj_sym("xsym_", sid, cmod);
        let nlbl = xa_obj_sym("xsymn_", sid, cmod);
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("adr-lbl"), 0, nlbl], __th_1);
        let __th_3 = xa_be_a64_emit_imm64_onto(1, nm.len(), __th_2);
        let __th_4 = cons(vec![sym("bl"), "rt_intern_buf"], __th_3);
        let __th_5 = cons(vec![sym("adr-lbl"), 16, slbl], __th_4);
        let __th_6 = cons(vec![sym("str-x"), 0, 16, 0], __th_5);
        xa_be_a64_init_syms_loop(tail(symord), cmod, __th_6)
    }
}

/// Emit startup code parsing every static bigint decimal literal via `rt_cstr_to_num` into its `xbig_*` global.
pub fn xa_be_a64_init_bigs_loop(bigord: Val, cmod: Val, acc: Val) -> Val {
    if bigord.is_none() {
        acc
    } else {
        let ent = head(bigord);
        let bid = head(ent);
        let dec = tail(ent);
        let blbl = xa_obj_sym("xbig_", bid, cmod);
        let nlbl = xa_obj_sym("xbign_", bid, cmod);
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("adr-lbl"), 0, nlbl], __th_1);
        let __th_3 = xa_be_a64_emit_imm64_onto(1, dec.len(), __th_2);
        let __th_4 = cons(vec![sym("bl"), "rt_cstr_to_num"], __th_3);
        let __th_5 = cons(vec![sym("adr-lbl"), 16, blbl], __th_4);
        let __th_6 = cons(vec![sym("str-x"), 0, 16, 0], __th_5);
        xa_be_a64_init_bigs_loop(tail(bigord), cmod, __th_6)
    }
}

/// Split a quoted list into reversed head elements and tail (stopping before `__xa_vec_lit`/`__xa_map_lit` markers).
pub fn xa_be_a64_q_list_split(xs: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        cons(acc, xs)
    } else if (symbolp(head(xs)) && ((head(xs).to_string() == "__xa_vec_lit") || (head(xs).to_string() == "__xa_map_lit"))) {
        cons(acc, xs)
    } else {
        xa_be_a64_q_list_split(tail(xs), cons(head(xs), acc))
    }
}

/// Return `2^64` as an f64 constant for pure-Lisp IEEE-754 exponent scaling.
pub fn xa_be_a64_f64_two64() -> Val {
    (f64(4294967296) * f64(4294967296))
}

/// Multiply an f64 by `2^k` in 64-bit and 1-bit steps without relying on C `libm` `ldexp`.
pub fn xa_be_a64_f64_ldexp(x: Val, k: Val) -> Val {
    if (k == 0) {
        x
    } else if (k >= 64) {
        xa_be_a64_f64_ldexp((x * xa_be_a64_f64_two64()), al_wrap((k - 64)))
    } else if (k >= 1) {
        xa_be_a64_f64_ldexp((x * f64(2)), al_wrap((k - 1)))
    } else if (k <= -64) {
        xa_be_a64_f64_ldexp((x / xa_be_a64_f64_two64()), al_wrap((k + 64)))
    } else {
        xa_be_a64_f64_ldexp((x / f64(2)), al_wrap((k + 1)))
    }
}

/// Normalize a positive normal f64 into `[2^52, 2^53)` while tracking its biased IEEE-754 exponent.
pub fn xa_be_a64_f64_scale_step(ax: Val, e: Val, lo: Val, hi: Val) -> Val {
    if (ax < lo) {
        xa_be_a64_f64_scale_step((ax * f64(2)), al_wrap((e - 1)), lo, hi)
    } else if (!(ax < hi)) {
        xa_be_a64_f64_scale_step((ax / f64(2)), al_wrap((e + 1)), lo, hi)
    } else {
        cons(ax, e)
    }
}

/// Pure-Lisp IEEE-754 binary64 serializer converting an f64 (including NaN, ±inf, -0.0, subnormals) to signed i64 bits.
pub fn xa_be_a64_f64_to_bits(x: Val) -> Val {
    if (!(x == x)) {
        9221120237041090560
    } else if (x == f64("inf")) {
        9218868437227405312
    } else if (x == f64("-inf")) {
        -4503599627370496
    } else if (x == f64(0)) {
        if ((f64(1) / x) < f64(0)) {
            xa_be_a64_u64_to_i64(bigint("9223372036854775808"))
        } else {
            0
        }
    } else {
        let sign = (if (x < f64(0)) { 1 } else { 0 });
        let ax = (if (sign == 1) { (x * f64(-1)) } else { x });
        let p52 = 4503599627370496;
        let min_norm = xa_be_a64_f64_ldexp(f64(1), -1022);
        let sign_bit = (if (sign == 1) { bigint("9223372036854775808") } else { 0 });
        if (ax < min_norm) {
            xa_be_a64_u64_to_i64((sign_bit + f64_to_int(xa_be_a64_f64_ldexp(ax, 1074))))
        } else {
            let lo = f64(p52);
            let hi = f64((p52 * 2));
            let sc = xa_be_a64_f64_scale_step(ax, 1075, lo, hi);
            let mant = f64_to_int(head(sc));
            let exp = tail(sc);
            let frac = (mant - p52);
            xa_be_a64_u64_to_i64((sign_bit + ((exp * p52) + frac)))
        }
    }
}

/// Emit startup code evaluating each element of a quoted vector into reverse-ordered GC slots.
pub fn xa_be_a64_q_init_vec_loop(elems: Val, slot: Val, sub_slot: Val, max_slot: Val, cmod: Val, acc: Val) -> Val {
    if elems.is_none() {
        vec![max_slot, cmod, acc]
    } else {
        let r0 = xa_be_a64_init_qval(head(elems), sub_slot, max_slot, cmod, acc);
        let m1 = nth(0, r0);
        let cm1 = nth(1, r0);
        let a1 = nth(2, r0);
        let off = xa_be_a64_gc_slot_off(slot);
        let a2 = xa_be_a64_emit_store_off_onto(sym("x"), 0, 29, off, 17, a1);
        xa_be_a64_q_init_vec_loop(tail(elems), al_wrap((slot - 1)), sub_slot, m1, cm1, a2)
    }
}

/// Emit startup code building a quoted cons list right-to-left via `rt_b_cons` with GC-rooted tail.
pub fn xa_be_a64_q_init_list_loop(revs: Val, stail: Val, slot: Val, max_slot: Val, cmod: Val, acc: Val) -> Val {
    if revs.is_none() {
        vec![max_slot, cmod, acc]
    } else {
        let r0 = xa_be_a64_init_qval(head(revs), slot, max_slot, cmod, acc);
        let m1 = nth(0, r0);
        let cm1 = nth(1, r0);
        let a1 = nth(2, r0);
        let toff = xa_be_a64_gc_slot_off(stail);
        let a2 = xa_be_a64_emit_load_off_onto(sym("x"), 1, 29, toff, 17, a1);
        let a3 = cons(vec![sym("bl"), "rt_b_cons"], a2);
        if tail(revs).is_none() {
            vec![m1, cm1, a3]
        } else {
            let a4 = xa_be_a64_emit_store_off_onto(sym("x"), 0, 29, toff, 17, a3);
            xa_be_a64_q_init_list_loop(tail(revs), stail, slot, m1, cm1, a4)
        }
    }
}

/// Emit startup code constructing a quoted map literal from its pair alist via `rt_b_map_from_pairs`.
pub fn xa_be_a64_init_qmap(qv: Val, next_slot: Val, max_slot: Val, cmod: Val, acc: Val) -> Val {
    let r0 = xa_be_a64_init_qval(tail(qv), next_slot, max_slot, cmod, acc);
    vec![nth(0, r0), nth(1, r0), cons(vec![sym("bl"), "rt_b_map_from_pairs"], nth(2, r0))]
}

/// Emit startup code constructing a quoted proper or dotted list in GC-rooted initializer slots.
pub fn xa_be_a64_init_qlist(qv: Val, next_slot: Val, max_slot: Val, cmod: Val, acc: Val) -> Val {
    let sp = xa_be_a64_q_list_split(qv, None);
    let revs = head(sp);
    let tail_2 = tail(sp);
    let m0 = xa_be_a64_max2(max_slot, al_wrap((next_slot + 1)));
    let rt = xa_be_a64_init_qval(tail_2, al_wrap((next_slot + 1)), m0, cmod, acc);
    let toff = xa_be_a64_gc_slot_off(next_slot);
    let a1 = xa_be_a64_emit_store_off_onto(sym("x"), 0, 29, toff, 17, nth(2, rt));
    xa_be_a64_q_init_list_loop(revs, next_slot, al_wrap((next_slot + 1)), nth(0, rt), nth(1, rt), a1)
}

/// Emit pure AArch64 startup IR materializing any quoted datum (nil, f64, fixnum/bigint, string, sym, vec, map, pair).
pub fn xa_be_a64_init_qval(qv: Val, next_slot: Val, max_slot: Val, cmod: Val, acc: Val) -> Val {
    if qv.is_none() {
        vec![max_slot, cmod, cons(vec![sym("movz"), 0, 7, 0], acc)]
    } else if f64p(qv) {
        let bits = xa_be_a64_f64_to_bits(qv);
        let lp = xa_cmod_next_id(cmod);
        let cm0 = tail(lp);
        let lbl = xa_obj_sym("xba_df64_", head(lp), cm0);
        let cm1 = {
    let __th_1 = cm0;
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
    let __th_4 = xa_cmod_emit_data(vec![46, 4312], __th_3);
    xa_cmod_emit_data(vec![46, bits], __th_4)
};
        let a1 = cons(vec![sym("add-i"), 0, 0, 5], cons(vec![sym("adr-lbl"), 0, lbl], acc));
        vec![max_slot, cm1, a1]
    } else if numberp(qv) {
        if al_truthy(xa_be_a64_fixnum_fits(qv)) {
            vec![max_slot, cmod, xa_be_a64_emit_imm64_onto(0, (qv * 8), acc)]
        } else {
            let pr = xa_cmod_intern_big(number_to_string(qv), cmod);
            let cm1 = tail(pr);
            let lbl = xa_obj_sym("xbig_", head(pr), cm1);
            let a1 = cons(vec![sym("ldr-x"), 0, 0, 0], cons(vec![sym("adr-lbl"), 0, lbl], acc));
            vec![max_slot, cm1, a1]
        }
    } else if stringp(qv) {
        if (qv.len() == 0) {
            vec![max_slot, cmod, cons(vec![sym("ldr-x"), 0, 0, 0], cons(vec![sym("adr-lbl"), 0, "rt_val_empty_str"], acc))]
        } else {
            let pr = xa_cmod_intern_str(qv, cmod);
            let cm1 = tail(pr);
            let lbl = xa_obj_sym("xstr_", head(pr), cm1);
            let a1 = cons(vec![sym("add-i"), 0, 0, 2], cons(vec![sym("adr-lbl"), 0, lbl], acc));
            vec![max_slot, cm1, a1]
        }
    } else if symbolp(qv) {
        let low = string_downcase(qv.to_string());
        if (low == "t") {
            vec![max_slot, cmod, cons(vec![sym("ldr-x"), 0, 0, 0], cons(vec![sym("adr-lbl"), 0, "rt_val_t"], acc))]
        } else {
            let pr = xa_cmod_intern_sym(low, cmod);
            let cm1 = tail(pr);
            let lbl = xa_obj_sym("xsym_", head(pr), cm1);
            let a1 = cons(vec![sym("ldr-x"), 0, 0, 0], cons(vec![sym("adr-lbl"), 0, lbl], acc));
            vec![max_slot, cm1, a1]
        }
    } else if (!pairp(qv)) {
        panic!("{}", concat("Unsupported A64 quoted literal: ", format_sexp(qv)));
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
        let elems = tail(qv);
        let n = xa_list_len(elems);
        if (n == 0) {
            vec![max_slot, cmod, {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("movz"), 0, 0, 0], __th_1);
    let __th_3 = cons(vec![sym("movz"), 1, 0, 0], __th_2);
    cons(vec![sym("bl"), "rt_b_vec"], __th_3)
}]
        } else {
            let sub_slot = al_wrap((next_slot + n));
            let topsl = al_wrap((sub_slot - 1));
            let m1 = xa_be_a64_max2(max_slot, sub_slot);
            let rv = xa_be_a64_q_init_vec_loop(elems, topsl, sub_slot, m1, cmod, acc);
            let toff = xa_be_a64_gc_slot_off(topsl);
            let __th_1 = rv;
            let __th_2 = nth(2, __th_1);
            let __th_3 = xa_be_a64_emit_imm64_onto(0, n, __th_2);
            let __th_4 = xa_be_a64_emit_add_off_onto(1, 29, toff, 17, __th_3);
            let __th_5 = cons(vec![sym("bl"), "rt_b_vec"], __th_4);
            vec![nth(0, rv), nth(1, rv), __th_5]
        }
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_map_lit")) {
        xa_be_a64_init_qmap(qv, next_slot, max_slot, cmod, acc)
    } else {
        xa_be_a64_init_qlist(qv, next_slot, max_slot, cmod, acc)
    }
}

/// Emit startup code initializing every `xq_*` quoted constant global while tracking peak GC slot depth.
pub fn xa_be_a64_init_quotes_loop(quos: Val, max_slot: Val, cmod: Val, acc: Val) -> Val {
    if quos.is_none() {
        vec![max_slot, cmod, acc]
    } else {
        let ent = head(quos);
        let qid = head(ent);
        let qv = tail(ent);
        let r0 = xa_be_a64_init_qval(qv, 0, max_slot, cmod, acc);
        let m1 = nth(0, r0);
        let cm1 = nth(1, r0);
        let qlbl = xa_obj_sym("xq_", qid, cm1);
        let __th_1 = cons(vec![sym("adr-lbl"), 16, qlbl], nth(2, r0));
        let __th_2 = cons(vec![sym("str-x"), 0, 16, 0], __th_1);
        xa_be_a64_init_quotes_loop(tail(quos), m1, cm1, __th_2)
    }
}

/// Synthesize module init IR under `initlbl` (counted GC frame, symbol/bigint/quote init, optional sandbox guard);
/// for XAO units, split `top-fn` invocation into `xa_top_<objid>` so the linker freezes all units' constants first.
pub fn xa_be_a64_init_program_ir_as(initlbl: Val, allowskip: Val, cmod: Val, top_fn: Val, fn_lbl_map: Val) -> Val {
    let qr = xa_be_a64_init_quotes_loop(reverse(xa_cmod_xcmquos(cmod)), 0, cmod, None);
    let nq0 = nth(0, qr);
    let cmod1 = nth(1, qr);
    let quocode_rev = nth(2, qr);
    let nslots = (if (al_mod(al_wrap((1 + nq0)), 2) == 1) { al_wrap((nq0 + 1)) } else { nq0 });
    let tot_below = al_wrap((8 * al_wrap((1 + nslots))));
    let sb_p = xa_cmod_sandbox_p(cmod1);
    let _sb_fchk = (if (al_truthy(sb_p) && (tot_below > 32768)) { panic!("{}", "Sandbox frame size limit exceeded") } else { true });
    let symbig_rev = {
    let __th_1 = None;
    let __th_2 = xa_be_a64_init_syms_loop(reverse(xa_cmod_xcmsymord(cmod1)), cmod1, __th_1);
    xa_be_a64_init_bigs_loop(reverse(xa_cmod_xcmbigord(cmod1)), cmod1, __th_2)
};
    let st0 = vec![None, None, cmod1];
    let st0a = xa_be_a64_emit(vec![sym("lbl"), initlbl], st0);
    let st0b = (if al_truthy(sb_p) { {
    let __th_1 = st0a;
    let __th_2 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 28, 504], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("cmp-sp"), 31, 16], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("bcond"), "ls", "rt_sb_stack_err"], __th_3);
    xa_be_a64_emit_sb_fuel(__th_4)
} } else { st0a });
    let st1 = {
    let __th_1 = st0b;
    let __th_2 = xa_be_a64_emit(vec![sym("stp-pre"), 29, 30, 31, -2], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("mov-rr"), 29, 31], __th_2);
    let __th_4 = xa_be_a64_sub_sp(tot_below, __th_3);
    let __th_5 = xa_be_a64_emit_imm64(16, nslots, __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("stur-x"), 16, 29, -8], __th_5);
    let __th_7 = xa_be_a64_emit(vec![sym("movz"), 16, 7, 0], __th_6);
    xa_be_a64_init_nil_slots_loop(0, nslots, __th_7)
};
    let st2 = vec![xa_rev_prepend(reverse(quocode_rev), xa_rev_prepend(reverse(symbig_rev), nth(0, st1))), None, cmod1];
    let split_xao = (if al_truthy(allowskip) { (sb_p.is_none() && (!(initlbl == "xa_init_program"))) } else { None });
    let has_top = ((!xa_cmod_xcmtops(cmod1).is_none()) || ((!fn_lbl_map.is_none()) && fn_lbl_map.contains_key(top_fn)));
    let skip_lbl = (if (xa_cmod_xcmobjpfx(cmod1).len() == 0) { ".La_skip_top" } else { concat(".La_skip_top_", xa_cmod_xcmobjpfx(cmod1)) });
    let st4 = (if al_truthy(split_xao) { {
    let st_end = {
    let __th_1 = st2;
    let __th_2 = xa_be_a64_emit(vec![sym("mov-rr"), 31, 29], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("ldp-post"), 29, 30, 31, 2], __th_2);
    xa_be_a64_emit(vec![sym("ret")], __th_3)
};
    if al_truthy(has_top) {
        let __th_1 = st_end;
        let __th_2 = xa_be_a64_emit(vec![sym("lbl"), concat("xa_top_", xa_cmod_xcmobjpfx(cmod1))], __th_1);
        let __th_3 = xa_be_a64_emit(vec![sym("stp-pre"), 29, 30, 31, -2], __th_2);
        let __th_4 = xa_be_a64_emit(vec![sym("mov-rr"), 29, 31], __th_3);
        let __th_5 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_4);
        let __th_6 = xa_be_a64_emit(vec![sym("movz"), 16, 0, 0], __th_5);
        let __th_7 = xa_be_a64_emit(vec![sym("stur-x"), 16, 29, -8], __th_6);
        let __th_8 = xa_be_a64_emit(vec![sym("adr-lbl"), 16, "rt_opt_sbworker"], __th_7);
        let __th_9 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 16, 0], __th_8);
        let __th_10 = xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_9);
        let __th_11 = xa_be_a64_emit(vec![sym("bcond"), "ne", skip_lbl], __th_10);
        let __th_12 = xa_be_a64_emit(vec![sym("bl"), xa_be_a64_fn_lbl(top_fn, fn_lbl_map)], __th_11);
        let __th_13 = xa_be_a64_emit(vec![sym("lbl"), skip_lbl], __th_12);
        let __th_14 = xa_be_a64_emit(vec![sym("mov-rr"), 31, 29], __th_13);
        let __th_15 = xa_be_a64_emit(vec![sym("ldp-post"), 29, 30, 31, 2], __th_14);
        xa_be_a64_emit(vec![sym("ret")], __th_15)
    } else {
        st_end
    }
} } else { {
    let st2b = (if (al_truthy(allowskip) && sb_p.is_none() && (initlbl == "xa_init_program")) { xa_be_a64_emit(vec![sym("bl"), "rt_freeze_const_globals"], st2) } else { st2 });
    let st3 = (if al_truthy(has_top) { (if (al_truthy(allowskip) && sb_p.is_none()) { {
    let __th_1 = st2b;
    let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), 16, "rt_opt_sbworker"], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 16, 0], __th_2);
    let __th_4 = xa_be_a64_emit(vec![sym("cmp-i"), 16, 0], __th_3);
    let __th_5 = xa_be_a64_emit(vec![sym("bcond"), "ne", skip_lbl], __th_4);
    let __th_6 = xa_be_a64_emit(vec![sym("bl"), xa_be_a64_fn_lbl(top_fn, fn_lbl_map)], __th_5);
    xa_be_a64_emit(vec![sym("lbl"), skip_lbl], __th_6)
} } else { xa_be_a64_emit(vec![sym("bl"), xa_be_a64_fn_lbl(top_fn, fn_lbl_map)], st2b) }) } else { st2b });
    let __th_1 = st3;
    let __th_2 = xa_be_a64_emit(vec![sym("mov-rr"), 31, 29], __th_1);
    let __th_3 = xa_be_a64_emit(vec![sym("ldp-post"), 29, 30, 31, 2], __th_2);
    xa_be_a64_emit(vec![sym("ret")], __th_3)
} });
    cons(cmod1, reverse(nth(0, st4)))
}

/// Synthesize the standard `xa_init_program` initializer with sandbox-worker top-level skip enabled.
pub fn xa_be_a64_init_program_ir(cmod: Val, top_fn: Val, fn_lbl_map: Val) -> Val {
    xa_be_a64_init_program_ir_as("xa_init_program", true, cmod, top_fn, fn_lbl_map)
}

/// Demand-driven runtime call-graph shaker: keeps only rt-mod functions reachable from
/// user-lmod + extra-roots + core GC/error/string/symbol runtime routines.
/// Resolve a `h.clo.new` target (including `__xa_b_*` builtins) into its runtime function and closure labels for shaking.
pub fn xa_be_a64_shake_add_clo_ref(cname: Val, acc: Val) -> Val {
    let subnm = (if ((cname.len() >= 7) && ((&cname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) { (&cname[7..cname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { cname });
    let bi = xa_builtin_info(subnm);
    if bi.is_none() {
        cons(cname, acc)
    } else {
        cons(nth(1, bi), cons(nth(2, bi), acc))
    }
}

/// Extract all runtime symbol references implied by one AIR instruction (calls, closures, allocs, traps, ryu).
pub fn xa_be_a64_shake_fn_refs_inst(ins: Val, acc: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    if ((op == "call") || (op == "call.u") || (op == "call.rt")) {
        let cn = xa_air_v_callee_name(args);
        if (cn == "rt_f64_to_str_raw") {
            cons("rt_ryu_format", cons(cn, acc))
        } else {
            cons(cn, acc)
        }
    } else if (op == "l.sym.addr") {
        cons((xa_air_v_op_arg1(nth(0, args))).to_string(), acc)
    } else if (op == "h.clo.new") {
        let acc1 = (if (xa_list_len(args) > 1) { cons("rt_alloc_clo", acc) } else { acc });
        xa_be_a64_shake_add_clo_ref(xa_air_v_callee_name(args), acc1)
    } else if (op == "h.const") {
        if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            cons(xa_air_v_op_arg1(head(args)).to_string(), acc)
        } else {
            acc
        }
    } else if (op == "h.arena.enter") {
        cons("rt_arena_enter", acc)
    } else if (op == "h.arena.exit") {
        cons("rt_arena_exit", cons("rt_arena_exit_mv", acc))
    } else if (op == "h.catch.enter") {
        cons("rt_err_catch_depth", acc)
    } else if ((op == "call.clo") || (op == "h.mv.call")) {
        cons("rt_call_clo", acc)
    } else if ((op == "l.alloc") || (op == "l.alloc.fill")) {
        cons("rt_alloc", cons("rt_alloc_slow", cons("rt_rem_slot", acc)))
    } else if (op == "l.store.wb") {
        cons("rt_rem_slot", acc)
    } else if ((op == "l.sdiv") || (op == "l.udiv") || (op == "l.srem") || (op == "l.urem")) {
        cons("rt_div_zero", acc)
    } else {
        acc
    }
}

/// Extract all runtime symbol references implied by one AIR terminator (tailcalls, catch-ret, traps, unreachable).
pub fn xa_be_a64_shake_fn_refs_term(tm: Val, acc: Val) -> Val {
    if tm.is_none() {
        acc
    } else {
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
            let cn = xa_air_v_callee_name(args);
            if (cn == "rt_f64_to_str_raw") {
                cons("rt_ryu_format", cons(cn, acc))
            } else {
                cons(cn, acc)
            }
        } else if (op == "tailcall.clo") {
            cons("rt_call_clo", acc)
        } else if (op == "h.catch-ret") {
            cons("rt_arena_unwind_to", cons("rt_unwind_return", acc))
        } else if (op == "trap") {
            if pairp(args) {
                let kind = xa_air_v_op_arg1(head(args)).to_string();
                cons((if (kind == "user") { "rt_b_error" } else { xa_be_a64_trap_label(kind) }), acc)
            } else {
                acc
            }
        } else if (op == "unreachable") {
            cons("rt_err_type", acc)
        } else {
            acc
        }
    }
}

/// Scan all instructions in a block and accumulate referenced runtime symbols.
pub fn xa_be_a64_shake_scan_insts(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_be_a64_shake_scan_insts(insts, al_wrap((i + 1)), n, xa_be_a64_shake_fn_refs_inst(xa_air_v_inst_at(insts, i), acc))
    }
}

/// Scan all blocks and terminators of a function to gather outgoing runtime symbol references.
pub fn xa_be_a64_shake_scan_blks(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let __th_1 = acc;
        let __th_2 = xa_be_a64_shake_scan_insts(insts, 0, xa_air_v_ninsts(insts), __th_1);
        let __th_3 = xa_be_a64_shake_fn_refs_term(xa_air_blk_term(blk), __th_2);
        xa_be_a64_shake_scan_blks(blks, al_wrap((i + 1)), n, __th_3)
    }
}

/// Collect all runtime symbol references across every function in a module.
pub fn xa_be_a64_shake_scan_mod_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        xa_be_a64_shake_scan_mod_fns(tail(fns), xa_be_a64_shake_scan_blks(xa_air_fn_blocks(head(fns)), 0, xa_air_v_nblks(xa_air_fn_blocks(head(fns))), acc))
    }
}

/// Map each `(entry ...)` alias of a runtime function back to its canonical function name.
pub fn xa_be_a64_shake_reg_aliases(aliases: Val, canon: Val, alias_m: Val) -> Val {
    if aliases.is_none() {
        alias_m
    } else {
        xa_be_a64_shake_reg_aliases(tail(aliases), canon, map_put(alias_m, head(aliases), canon))
    }
}

/// Index runtime functions by name and entry alias, and collect all `rt_err_*` handlers as permanent roots.
pub fn xa_be_a64_shake_build_rt_maps(fns: Val, fn_m: Val, alias_m: Val, always_acc: Val) -> Val {
    if fns.is_none() {
        vec![fn_m, alias_m, always_acc]
    } else {
        let fn_ = head(fns);
        let nm = xa_air_fn_name(fn_);
        let aliases = xa_be_a64_fn_entry_aliases(xa_air_fn_attrs(fn_), None);
        let fn_m1 = map_put(fn_m, nm, fn_);
        let alias_m1 = xa_be_a64_shake_reg_aliases(aliases, nm, map_put(alias_m, nm, nm));
        let alw1 = (if ((nm.len() >= 7) && ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_err_")) { cons(nm, always_acc) } else { always_acc });
        xa_be_a64_shake_build_rt_maps(tail(fns), fn_m1, alias_m1, alw1)
    }
}

/// BFS/worklist reachability closure over runtime functions starting from user/core/extra roots.
pub fn xa_be_a64_shake_worklist(wl: Val, visited: Val, alias_m: Val, fn_m: Val) -> Val {
    if wl.is_none() {
        visited
    } else {
        let sym_2 = head(wl);
        let rest = tail(wl);
        let cname = (if stringp(sym_2) { alias_m.get(sym_2) } else { None });
        if cname.is_none() {
            xa_be_a64_shake_worklist(rest, visited, alias_m, fn_m)
        } else if visited.contains_key(cname) {
            xa_be_a64_shake_worklist(rest, visited, alias_m, fn_m)
        } else {
            let visited1 = map_put(visited, cname, true);
            let fn_ = fn_m.get(cname);
            let blks = (if fn_.is_none() { None } else { xa_air_fn_blocks(fn_) });
            let refs = (if blks.is_none() { None } else { xa_be_a64_shake_scan_blks(blks, 0, xa_air_v_nblks(blks), None) });
            xa_be_a64_shake_worklist(xa_rev_prepend(refs, rest), visited1, alias_m, fn_m)
        }
    }
}

/// Filter a runtime module's function list down to those marked reachable in `visited`.
pub fn xa_be_a64_shake_filter_fns(fns: Val, visited: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        xa_be_a64_shake_filter_fns(tail(fns), visited, (if visited.contains_key(xa_air_fn_name(fn_)) { cons(fn_, acc) } else { acc }))
    }
}

/// Tree-shake the AArch64 AIR runtime module, retaining only functions reachable from user code and core roots.
pub fn xa_be_a64_shake_rt_fns(user_lmod: Val, rt_mod: Val, extra_roots: Val) -> Val {
    let rt_fns = xa_air_mod_funcs(rt_mod);
    let maps = xa_be_a64_shake_build_rt_maps(rt_fns, HashMap::new(), HashMap::new(), None);
    let fn_m = nth(0, maps);
    let alias_m = nth(1, maps);
    let err_roots = nth(2, maps);
    let core_roots = vec!["rt_alloc_slow", "rt_gc_run", "rt_gc_copy", "rt_gc_scan_obj", "rt_gc_scan_range", "rt_gc_sweep_syms", "rt_gc_grow_for", "rt_intern_buf", "rt_b_string_to_symbol", "rt_str_alloc", "rt_sb_stack_err", "rt_div_zero", "rt_prim_oob", "rt_b_error", "rt_fatal_str", "rt_err_notfn", "rt_err_arity", "rt_err_arity_clo", "rt_err_type", "rt_err_i64_val", "rt_err_catch_depth"];
    let u_refs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(user_lmod), None);
    let wl0 = xa_rev_prepend(err_roots, xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs)));
    let visited = xa_be_a64_shake_worklist(wl0, HashMap::new(), alias_m, fn_m);
    let kept_fns = xa_be_a64_shake_filter_fns(rt_fns, visited, None);
    xa_air_mk_mod(xa_air_mod_name(rt_mod), xa_air_mod_data(rt_mod), kept_fns, xa_air_mod_attrs(rt_mod))
}

/// Map referenced builtin closure labels to their underlying runtime implementation function labels.
pub fn xa_be_a64_collect_bclo_flbls(refs: Val, bclo_tbl: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let ent = bclo_tbl.get(head(refs));
        if ent.is_none() {
            xa_be_a64_collect_bclo_flbls(tail(refs), bclo_tbl, acc)
        } else {
            xa_be_a64_collect_bclo_flbls(tail(refs), bclo_tbl, cons(nth(0, ent), acc))
        }
    }
}

/// Deduplicate a list of builtin closure labels while preserving first-seen order.
pub fn xa_be_a64_merge_bclos_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if (!seen.contains_key(x)) {
            xa_be_a64_merge_bclos_loop(tail(xs), map_put(seen, x, true), cons(x, acc))
        } else {
            xa_be_a64_merge_bclos_loop(tail(xs), seen, acc)
        }
    }
}

/// Union and deduplicate two lists of referenced builtin closure labels.
pub fn xa_be_a64_merge_bclos(a: Val, b: Val) -> Val {
    xa_be_a64_merge_bclos_loop(xa_append_fast(a, b), HashMap::new(), None)
}

/// Insert every `'lbl` definition from an AArch64 code/data form list into a symbol set.
pub fn xa_be_a64_collect_lbls_into(forms: Val, tbl: Val) -> Val {
    if forms.is_none() {
        tbl
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("lbl")) && (!(nth(1, f)).is_none())) {
            xa_be_a64_collect_lbls_into(tail(forms), map_put(tbl, nth(1, f), true))
        } else {
            xa_be_a64_collect_lbls_into(tail(forms), tbl)
        }
    }
}

/// Assemble the required runtime shaker roots for `_start`/trampolines, builtin closures, quotes/bigints, and optional JIT.
pub fn xa_be_a64_extra_roots(cmod0c: Val, bclo_flbls: Val, uses_jit_p: Val) -> Val {
    let base_roots = vec!["rt_gc_run", "rt_intern_buf", "rt_err_notfn", "rt_err_arity", "rt_err_arity_clo", "rt_err_type", "rt_err_i64_val", "rt_err_catch_depth", "rt_err_not_vec", "rt_fatal_str", "rt_b_vec", "rt_arena_unwind_to", "rt_arena_unwind_to_depth", "rt_sigaction_ign_pipe", "rt_init_main_stk", "rt_w1s_init_heap", "rt_freeze_const_globals", "rt_find_export", "rt_b_format_sexp", "rt_write_cstr", "rt_b_string_to_number", "rt_w1s_str_from_cstr", "rt_b_cons", "rt_b_reverse", "rt_b_parse_lisp", "rt_cli_args_list", "rt_b_car", "rt_b_cdr", "rt_apply_list", "rt_sb_stack_err", "rt_cli_file_arg", "rt_cli_aln_file_arg", "rt_cli_aln_manifest", "rt_cli_env_telemetry", "rt_cli_validate_flags", "rt_cli_run_repl", "rt_cli_run_comp_daemon", "rt_cli_emit_result", "rt_print_profile"];
    let jit_roots = (if al_truthy(uses_jit_p) { cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", base_roots))) } else { base_roots });
    let r0 = xa_rev_prepend(bclo_flbls, jit_roots);
    let r1 = (if xa_cmod_xcmbigord(cmod0c).is_none() { r0 } else { cons("rt_cstr_to_num", r0) });
    let r2 = (if xa_cmod_xcmquos(cmod0c).is_none() { r1 } else { cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_cstr_to_num", r1))) });
    r2
}

/// Emit minimal exit/ret stubs for `rt_sandbox_worker_main` / `rt_w2s_jit_cli_*` when JIT was shaken out.
pub fn xa_be_a64_unused_jit_cli_stubs(rt_mod: Val) -> Val {
    let fns = xa_air_mod_funcs(rt_mod);
    let s0 = (if (xa_air_rt_find_fn(fns, "rt_sandbox_worker_main")).is_none() { vec![vec![sym("lbl"), "rt_sandbox_worker_main"], vec![sym("movz"), 0, 1, 0], vec![sym("movz"), 8, 94, 0], vec![sym("svc"), 0]] } else { None });
    let s1 = (if (xa_air_rt_find_fn(fns, "rt_w2s_jit_cli_exec")).is_none() { cons(vec![sym("lbl"), "rt_w2s_jit_cli_exec"], cons(vec![sym("movz"), 0, 1, 0], cons(vec![sym("movz"), 8, 94, 0], cons(vec![sym("svc"), 0], s0)))) } else { s0 });
    let s2 = (if (xa_air_rt_find_fn(fns, "rt_w2s_jit_cli_cleanup")).is_none() { cons(vec![sym("lbl"), "rt_w2s_jit_cli_cleanup"], cons(vec![sym("ret")], s1)) } else { s1 });
    s2
}

/// Insert a chunk's string symbol definitions into a defined-label lookup set.
pub fn xa_be_a64_collect_sdefs_into(sdefs: Val, tbl: Val) -> Val {
    if sdefs.is_none() {
        tbl
    } else {
        xa_be_a64_collect_sdefs_into(tail(sdefs), map_put(tbl, head(head(sdefs)), true))
    }
}

/// Gather all string symbol definitions across a list of packed code chunks.
pub fn xa_be_a64_collect_chunks_lbls(chunks: Val, tbl: Val) -> Val {
    if chunks.is_none() {
        tbl
    } else {
        xa_be_a64_collect_chunks_lbls(tail(chunks), xa_be_a64_collect_sdefs_into(nth(3, head(chunks)), tbl))
    }
}

/// Compile the shaken runtime, synthesize `xa_init_program` and JIT symtab, and link user+runtime+top chunks into ELF64.
pub fn xa_be_a64_finish_elf_from_user_opts(u_chunks: Val, top_chunks: Val, cmod0c: Val, uses_jit_p: Val, bclo_refs0: Val, rt_pr: Val, top_fn: Val, fn_lbl_map0: Val) -> Val {
    let bclo_tbl = xa_air_rt_bclo_table();
    let rt_mod = head(rt_pr);
    let rt_fn_lbl_map = tail(rt_pr);
    let bclo_refs = (if al_truthy(uses_jit_p) { map_keys(bclo_tbl) } else { xa_be_a64_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod0c)) });
    let rt_mod_data = xa_air_mod_data(rt_mod);
    let rt_dm = xa_be_a64_build_data_map_loop(rt_mod_data, HashMap::new());
    let cmod0p = xa_air_preintern_data_loop(rt_mod_data, cmod0c);
    let rt_res = xa_be_a64_compile_mod_packed_par(xa_air_mod_funcs(rt_mod), rt_fn_lbl_map, rt_dm, cmod0p, None, None);
    let rt_pl = (if al_truthy(xa_air_err_p(rt_res)) { panic!("{}", tail(rt_res)) } else { tail(rt_res) });
    let rt_chunks = nth(0, rt_pl);
    let cmod1 = xa_be_a64_cmod_reset_code(nth(1, rt_pl));
    let ipr = xa_be_a64_init_program_ir(cmod1, top_fn, fn_lbl_map0);
    let modf = head(ipr);
    let init_ir = tail(ipr);
    let bclo_refs_f = (if al_truthy(uses_jit_p) { bclo_refs } else { xa_be_a64_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf)) });
    let jit_stubs = xa_be_a64_unused_jit_cli_stubs(rt_mod);
    let pfx_ir = xa_append_fast(xa_be_a64_trampoline_ir(), jit_stubs);
    let pfx_chunk = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(pfx_ir, 0, xa_be_a64_stream_new(0, None)));
    let init_chunk = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(init_ir, 0, xa_be_a64_stream_new(0, None)));
    let jit_syms = (if al_truthy(uses_jit_p) { {
    let rt_data0 = xa_be_a64_rt_data_for_opts(bclo_refs_f, None);
    let def_lbls = {
    let __th_1 = map_put(HashMap::new(), "xa_bss_base", true);
    let __th_2 = xa_be_a64_collect_sdefs_into(nth(3, pfx_chunk), __th_1);
    let __th_3 = xa_be_a64_collect_chunks_lbls(rt_chunks, __th_2);
    xa_be_a64_collect_lbls_into(rt_data0, __th_3)
};
    xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
} } else { None });
    let code_chunks = cons(pfx_chunk, xa_append_fast(rt_chunks, xa_append_fast(u_chunks, cons(init_chunk, top_chunks))));
    let udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(modf), None);
    let data_forms = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs_f, jit_syms), udata);
    let jit_note_p = (if al_truthy(uses_jit_p) { xa_str_in_list_p("xa-jit-compile", xa_export_names_for(modf)) } else { None });
    xa_be_a64_par_merge_packed_opts(code_chunks, data_forms, 0, jit_note_p)
}

/// Link compiled user chunks into an AArch64 ELF64 binary with no separate post-init top chunks.
pub fn xa_be_a64_finish_elf_from_user(u_chunks: Val, cmod0c: Val, uses_jit_p: Val, bclo_refs0: Val, rt_pr: Val, top_fn: Val, fn_lbl_map0: Val) -> Val {
    xa_be_a64_finish_elf_from_user_opts(u_chunks, None, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map0)
}

/// Merge the top-init fused worker result into the main AArch64 fused payload while keeping its code chunks separate.
pub fn xa_be_a64_merge_top_fused(top_res: Val, mpl: Val, new_id: Val) -> Val {
    if top_res.is_none() {
        vec![None, nth(1, mpl), nth(2, mpl), nth(3, mpl), nth(4, mpl)]
    } else if al_truthy(xa_air_err_p(top_res)) {
        panic!("{}", tail(top_res));
    } else {
        let cmod = nth(1, mpl);
        let m2 = xa_be_a64_par_merge_fused_res(vec![top_res], 0, 1, cmod, new_id, None, reverse(nth(2, mpl)), nth(3, mpl), nth(4, mpl), xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod));
        if al_truthy(xa_air_err_p(m2)) {
            panic!("{}", tail(m2));
        } else {
            tail(m2)
        }
    }
}

/// Select the full AArch64 runtime when JIT is used, else tree-shake it (re-including sandbox worker if isolated sandbox is live).
pub fn xa_be_a64_shake_rt_for(uses_jit_p: Val, lmod: Val, extra_roots: Val) -> Val {
    if al_truthy(uses_jit_p) {
        xa_air_rt_full_mod_and_lbl_map("aarch64")
    } else {
        let pr1 = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", lmod, extra_roots, None);
        if ((!(xa_air_rt_find_fn(xa_air_mod_funcs(head(pr1)), "rt_b_xa_jit_sandbox_isolated")).is_none()) && (xa_air_rt_find_fn(xa_air_mod_funcs(head(pr1)), "rt_sandbox_worker_main")).is_none()) {
            xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", lmod, cons("rt_sandbox_worker_main", extra_roots), None)
        } else {
            pr1
        }
    }
}

/// End-to-end Linux AArch64 static ELF64 compiler from Alien AST forms (fused parallel pipeline for >=64 defs)
/// honoring `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
pub fn xa_be_a64_build_elf_from_air_opts(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    let cmod0 = xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, true);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let sb = xa_cmod_sandbox_p(cmod0);
    let bclo_tbl = xa_air_rt_bclo_table();
    if (sb.is_none() && (n_f0 >= 64)) {
        let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
        if al_truthy(xa_air_err_p(sr)) {
            panic!("{}", tail(sr));
        } else {
            let fn_sigs = nth(0, tail(sr));
            let d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None);
            let defs = head(d_sp);
            let top_defs = tail(d_sp);
            let n_defs = xa_list_len(defs);
            let nworkers = (if (n_f0 >= 160) { 8 } else { 4 });
            let qd = al_div(n_defs, nworkers);
            let rd = al_mod(n_defs, nworkers);
            let cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0));
            let cmodw = xa_be_a64_cmod_chunk_init(cmodp, 0);
            let id0 = xa_cmod_xcmid(cmodp);
            let tasks = xa_be_a64_split_fused_chunks_loop(defs, 0, nworkers, qd, rd, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, prof, None);
            let res_vec = pmap_vec(xa_be_a64_par_fused_chunk, tasks);
            let top_res = (if top_defs.is_none() { None } else { xa_be_a64_par_fused_chunk(vec![nworkers, (id0 + ((nworkers + 1) * 10000000)), ((nworkers + 1) * 1000000), top_defs, cmodw, fn_sigs, fn_lbl_map0, top_fn, prof]) });
            let new_id = (id0 + ((nworkers + 2) * 10000000));
            let mres = xa_be_a64_par_merge_fused_res(res_vec, 0, nworkers, cmodp, new_id, None, None, None, None, xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp));
            let mpl0 = (if al_truthy(xa_air_err_p(mres)) { panic!("{}", tail(mres)) } else { tail(mres) });
            let mpl = xa_be_a64_merge_top_fused(top_res, mpl0, new_id);
            let u_chunks = nth(0, mpl0);
            let top_chunks = nth(0, mpl);
            let cmod0c = nth(1, mpl);
            let u_refs = nth(2, mpl);
            let bclo_refs0 = nth(3, mpl);
            let uses_jit_p = nth(4, mpl);
            let bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None);
            let extra_roots = xa_append_fast(u_refs, xa_be_a64_extra_roots(cmod0c, bclo_flbls, uses_jit_p));
            let rt_pr = xa_be_a64_shake_rt_for(uses_jit_p, None, extra_roots);
            xa_be_a64_finish_elf_from_user_opts(u_chunks, top_chunks, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map0)
        }
    } else {
        let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
        let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
        let hfuncs0 = xa_air_mod_funcs(hmod);
        let mod_data = xa_air_mod_data(hmod);
        let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
        let lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod0), xa_cmod_xcmdata(cmod0));
        let cmod0b = xa_be_a64_cmod_set_data(cmod0, lam_dacc);
        let cmod0p = xa_air_preintern_data_loop(mod_data, cmod0b);
        let data_map = xa_be_a64_build_data_map_loop(mod_data, HashMap::new());
        let no_inl = ((!prof.is_none()) || (!xa_cmod_trace_fn(cmod0).is_none()));
        let lmod = xa_air_opt_compile_hmod_opts(None, hmod, no_inl);
        let lfuncs0 = xa_air_mod_funcs(lmod);
        let lfuncs = (if prof.is_none() { lfuncs0 } else { xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0p), top_fn, None) });
        let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0p), None, None);
        let u_res = xa_be_a64_compile_mod_packed_par(head(f_sp), fn_lbl_map, data_map, cmod0p, None, None);
        let u_pl = (if al_truthy(xa_air_err_p(u_res)) { panic!("{}", tail(u_res)) } else { tail(u_res) });
        let u_chunks = nth(0, u_pl);
        let cmod0c1 = nth(1, u_pl);
        let t_res = (if tail(f_sp).is_none() { xa_air_ok(vec![None, cmod0c1]) } else { xa_be_a64_compile_mod_packed_par(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None) });
        let t_pl = (if al_truthy(xa_air_err_p(t_res)) { panic!("{}", tail(t_res)) } else { tail(t_res) });
        let top_chunks = nth(0, t_pl);
        let cmod0c = nth(1, t_pl);
        let uses_jit_p = xa_air_rt_mod_uses_jit_p(lmod);
        let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0c);
        let bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None);
        let extra_roots = xa_be_a64_extra_roots(cmod0c, bclo_flbls, uses_jit_p);
        let rt_pr = xa_be_a64_shake_rt_for(uses_jit_p, lmod, extra_roots);
        xa_be_a64_finish_elf_from_user_opts(u_chunks, top_chunks, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map)
    }
}

/// Default-option AArch64 AIR ELF64 build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
pub fn xa_be_a64_build_elf_from_air(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, None, pure, o2, None, None)
}

/// Compile Alien AST forms to a packed Linux AArch64 ELF64 image with default full-caps, shaken, pure settings.
// !caps: (!jit !io !try)
pub fn xa_be_a64_compile_elf_packed(forms: Val) -> Val {
    xa_be_a64_build_elf_from_air(forms, "all", true, true, None)
}

/// Read an `.aln` source file, compile it to a standalone Linux AArch64 ELF64 binary, and write it to disk.
// !caps: (!jit !fs !io !try)
pub fn xa_be_a64_compile_to_elf_file(aln_path: Val, out_elf_path: Val) -> Val {
    let src = read_file(aln_path);
    let forms = xa_std_parse_lisp(src);
    let packed = xa_be_a64_build_elf_from_air(forms, "all", true, true, None);
    xa_write_elf_raw(out_elf_path, packed)
}

/// Build a fast lookup map from host runtime symbol names to absolute 64-bit addresses for JIT linking.
pub fn xa_be_a64_jit_ext_tbl(symalist: Val, tbl: Val) -> Val {
    if symalist.is_none() {
        tbl
    } else {
        let ent = head(symalist);
        xa_be_a64_jit_ext_tbl(tail(symalist), map_put(tbl, head(ent), tail(ent)))
    }
}

/// Look up an external host runtime symbol address in `ext-tbl`, erroring if unresolved.
pub fn xa_be_a64_jit_lookup_ext(sym_2: Val, ext_tbl: Val) -> Val {
    let hit = ext_tbl.get(sym_2);
    if hit.is_none() {
        panic!("{}", concat("Unknown AArch64 JIT symbol: ", sym_2.to_string()));
    } else {
        hit
    }
}

/// Emit a fixed `movz`/`movk` sequence materializing a 48/64-bit absolute host address into `rd`.
pub fn xa_be_a64_jit_emit_mov64_onto(rd: Val, addr: Val, acc: Val) -> Val {
    let w0 = (addr & 65535);
    let w1 = ((addr >> 16) & 65535);
    let w2 = ((addr >> 32) & 65535);
    let w3 = ((addr >> 48) & 65535);
    let a1 = {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("movz"), rd, w0, 0], __th_1);
    let __th_3 = cons(vec![sym("movk"), rd, w1, 1], __th_2);
    cons(vec![sym("movk"), rd, w2, 2], __th_3)
};
    if (w3 == 0) {
        a1
    } else {
        cons(vec![sym("movk"), rd, w3, 3], a1)
    }
}

/// Deduplicate and append a `movz/movk x16, #addr; br x16` trampoline veneer for out-of-range JIT calls/branches.
pub fn xa_be_a64_jit_add_veneer(sym_2: Val, ext_tbl: Val, next_id: Val, ven_map: Val, ven_rev: Val) -> Val {
    let hit = ven_map.get(sym_2);
    if (!hit.is_none()) {
        vec![hit, next_id, ven_map, ven_rev]
    } else {
        let addr = xa_be_a64_jit_lookup_ext(sym_2, ext_tbl);
        let vlbl = concat(".Ljit_ven_", next_id.to_string());
        let vforms = xa_be_a64_jit_emit_mov64_onto(16, addr, vec![vec![sym("lbl"), vlbl]]);
        let vforms2 = cons(vec![sym("br"), 16], vforms);
        vec![vlbl, al_wrap((next_id + 1)), map_put(ven_map, sym_2, vlbl), xa_append_fast(vforms2, ven_rev)]
    }
}

/// Rewrite external branches in JIT code to target local veneers and external `adr-lbl` to absolute 64-bit loads.
pub fn xa_be_a64_jit_rewrite_code(forms: Val, local_lbls: Val, ext_tbl: Val, next_id: Val, ven_map: Val, ven_rev: Val, acc: Val) -> Val {
    if forms.is_none() {
        xa_append_fast(reverse(acc), reverse(ven_rev))
    } else {
        let ins = head(forms);
        let op = head(ins);
        if ((al_eq(op, sym("bl")) || al_eq(op, sym("b"))) && (!(local_lbls.contains_key(nth(1, ins))))) {
            let vr = xa_be_a64_jit_add_veneer(nth(1, ins), ext_tbl, next_id, ven_map, ven_rev);
            xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, nth(1, vr), nth(2, vr), nth(3, vr), cons(vec![op, nth(0, vr)], acc))
        } else if ((al_eq(op, sym("bcond")) || al_eq(op, sym("bcond-far")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz")) || al_eq(op, sym("cbz-far")) || al_eq(op, sym("cbnz-far"))) && (!(local_lbls.contains_key(nth(2, ins))))) {
            let vr = xa_be_a64_jit_add_veneer(nth(2, ins), ext_tbl, next_id, ven_map, ven_rev);
            xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, nth(1, vr), nth(2, vr), nth(3, vr), cons(vec![op, nth(1, ins), nth(0, vr)], acc))
        } else if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz")) || al_eq(op, sym("tbz-far")) || al_eq(op, sym("tbnz-far"))) && (!(local_lbls.contains_key(nth(3, ins))))) {
            let vr = xa_be_a64_jit_add_veneer(nth(3, ins), ext_tbl, next_id, ven_map, ven_rev);
            xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, nth(1, vr), nth(2, vr), nth(3, vr), cons(vec![op, nth(1, ins), nth(2, ins), nth(0, vr)], acc))
        } else if (al_eq(op, sym("adr-lbl")) && (!(local_lbls.contains_key(nth(2, ins))))) {
            let addr = xa_be_a64_jit_lookup_ext(nth(2, ins), ext_tbl);
            let acc1 = xa_be_a64_jit_emit_mov64_onto(nth(1, ins), addr, acc);
            xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, next_id, ven_map, ven_rev, acc1)
        } else {
            xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, next_id, ven_map, ven_rev, cons(ins, acc))
        }
    }
}

/// Resolve external `addr`/`u64-lbl` relocations in JIT data forms to absolute `u64` host addresses.
pub fn xa_be_a64_jit_rewrite_data(forms: Val, local_lbls: Val, ext_tbl: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let form = head(forms);
        let op = head(form);
        if ((al_eq(op, sym("addr")) || al_eq(op, sym("u64-lbl"))) && (!(local_lbls.contains_key(nth(1, form))))) {
            let addr = xa_be_a64_jit_lookup_ext(nth(1, form), ext_tbl);
            let addend = (if (xa_list_len(form) >= 3) { nth(2, form) } else { 0 });
            xa_be_a64_jit_rewrite_data(tail(forms), local_lbls, ext_tbl, cons(vec![sym("u64"), (addr + addend)], acc))
        } else {
            xa_be_a64_jit_rewrite_data(tail(forms), local_lbls, ext_tbl, cons(form, acc))
        }
    }
}

/// Assemble and relocate AArch64 code and data into an in-process W^X JIT image at `jitvbase`
/// (64KiB-aligned RX code + RW data, returning entry/export/global addresses and packed bytes).
pub fn xa_be_a64_emit_jit(code_forms: Val, data_forms: Val, ext_tbl: Val, jitvbase: Val) -> Val {
    let local_lbls = xa_be_a64_collect_lbls_into(data_forms, xa_be_a64_collect_lbls_into(code_forms, HashMap::new()));
    let code_forms2 = xa_be_a64_jit_rewrite_code(code_forms, local_lbls, ext_tbl, 0, HashMap::new(), None, None);
    let data_forms2 = xa_be_a64_jit_rewrite_data(data_forms, local_lbls, ext_tbl, None);
    let cinfo = xa_be_a64_layout_code_fixpoint(code_forms2, 0, jitvbase);
    let codeend = nth(0, cinfo);
    let tbl1 = nth(1, cinfo);
    let wcode = nth(2, cinfo);
    let dataoff = xa_be_a64_align_up(codeend, 65536);
    let datavaddr = (jitvbase + dataoff);
    let dlay = xa_be_a64_layout_loop(data_forms2, 0, datavaddr, None, tbl1);
    let datasz = head(dlay);
    let tbl2 = tail(dlay);
    let initaddr = xa_be_a64_lookup_lbl("xa_init_program", tbl2, true);
    let expaddr = xa_be_a64_lookup_lbl("xa_exports_table", tbl2, None);
    let gsaddr = xa_be_a64_lookup_lbl("xa_user_globals_start", tbl2, None);
    let geaddr = xa_be_a64_lookup_lbl("xa_user_globals_end", tbl2, None);
    let r1 = xa_be_a64_encode_loop(wcode, 0, jitvbase, tbl2, None);
    let padlen = (dataoff - codeend);
    let r2 = xa_push_zeros_raw(padlen, r1);
    let r3 = xa_be_a64_encode_loop(data_forms2, 0, datavaddr, tbl2, r2);
    let chunks = reverse(r3);
    let totbytes = (dataoff + datasz);
    vec![totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks]
}

/// Lower a prepared `cmod` through AIR to AArch64 IR and emit a relocated in-process W^X JIT image.
pub fn xa_be_a64_compile_jit_from_cmod(cmod0: Val, symalist: Val, jitvbase: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["jit", true, None]);
    let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod0), xa_cmod_xcmdata(cmod0));
    let cmod0b = xa_be_a64_cmod_set_data(cmod0, lam_dacc);
    let data_map = xa_be_a64_build_data_map_loop(mod_data, HashMap::new());
    let sb = xa_cmod_sandbox_p(cmod0b);
    let lmod = (if al_truthy(sb) { xa_air_opt_verify_hmod(true, hmod) } else { xa_air_opt_compile_hmod(None, hmod) });
    let f_sp = xa_air_split_top_fn(xa_air_mod_funcs(lmod), top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let u_res = (if al_truthy(sb) { xa_be_a64_compile_mod_loop_opts(head(f_sp), fn_lbl_map, data_map, cmod0b, None, true, None) } else { xa_be_a64_compile_mod_par(head(f_sp), fn_lbl_map, data_map, cmod0b, None, None) });
    let u_pl = (if al_truthy(xa_air_err_p(u_res)) { panic!("{}", tail(u_res)) } else { tail(u_res) });
    let u_irs = nth(0, u_pl);
    let cmod0c1 = xa_be_a64_cmod_reset_code(nth(1, u_pl));
    let t_res = (if tail(f_sp).is_none() { xa_air_ok(vec![None, cmod0c1]) } else { (if al_truthy(sb) { xa_be_a64_compile_mod_loop_opts(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, true, None) } else { xa_be_a64_compile_mod_par(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None) }) });
    let t_pl = (if al_truthy(xa_air_err_p(t_res)) { panic!("{}", tail(t_res)) } else { tail(t_res) });
    let top_irs = nth(0, t_pl);
    let cmod0c = xa_be_a64_cmod_reset_code(nth(1, t_pl));
    let ipr = xa_be_a64_init_program_ir_as("xa_init_program", None, cmod0c, top_fn, fn_lbl_map);
    let modf = head(ipr);
    let init_ir = tail(ipr);
    let code_forms = reverse(xa_be_a64_flatten_irs(top_irs, xa_rev_prepend(init_ir, xa_be_a64_flatten_irs(u_irs, None))));
    let udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(modf), None);
    let ext_tbl = xa_be_a64_jit_ext_tbl(symalist, HashMap::new());
    xa_be_a64_emit_jit(code_forms, udata, ext_tbl, jitvbase)
}

/// Compile raw Alien AST forms (with macro/std expansion and type inference) into an in-process AArch64 JIT image.
// !caps: (!jit !io !try)
pub fn xa_be_a64_compile_jit(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    let uforms = xa_expand_user_macros(forms);
    let mforms = xa_prep_forms_with(uforms, xa_forms_use_std_p(vec![uforms]));
    let no_tc = xa_cli_no_typecheck_p();
    let mod0a = xa_cmod_new();
    let mod0 = (if al_truthy(no_tc) { xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_no_tc(None, true)]) } else { mod0a });
    let mod1 = xa_scan_top_loop(mforms, mod0);
    let mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None);
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_infer_types_mod(mod1f);
    xa_be_a64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)
}

/// Validate AST depth/purity/capabilities and compile untrusted forms into a fuel-checked AArch64 sandbox JIT image.
// !caps: !io
pub fn xa_be_a64_compile_jit_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    let forms = xa_norm_vec_lits(forms0);
    let _dchk = xa_sbx_check_depth(forms);
    let _chk = xa_check_no_internal_ops(forms);
    let _pchk = xa_check_pure_syntax(forms);
    let _sbok = xa_sb_validate_ast(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let mforms = (if al_truthy(xa_mod_has_forms_p(forms)) { xa_expand_modules(forms) } else { forms });
    let _nomac = (if al_truthy(xa_umac_has_defmacro_p(mforms)) { panic!("{}", "defmacro is not supported inside xa-jit-sandbox; pre-expand macros first") } else { true });
    let expanded = xa_expand_macros_lim(mforms, 20000);
    let _dchk2 = xa_sbx_check_depth(expanded);
    let _nstd = xa_sb_check_no_std_redef(expanded);
    let pforms = xa_append_fast(xa_prep_std_forms(expanded), expanded);
    let cspec = xa_sandbox_caps_spec(caps);
    let cf = xa_cflags_with_no_tc(vec![None, cspec, true], xa_cli_no_typecheck_direct_p());
    let mod0a = xa_cmod_new();
    let mod0 = xa_cmod_upd(mod0a, _pure, true, _o2, vec![None, None, None, cf]);
    let mod1 = xa_scan_top_loop(pforms, mod0);
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), true));
    let mod1s = xa_shake_mod(mod1u, None);
    let mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(mod1s, true));
    let mod1f = xa_infer_fixparams(mod1c);
    let mod1ty = xa_infer_types_mod(mod1f);
    xa_be_a64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)
}

/// Pre-widen conditional branches targeting external symbols to `*-far` so XAO1 only emits 26-bit text relocations.
pub fn xa_be_a64_xao_widen_ext_bcond(forms: Val, local_lbls: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let ins = head(forms);
        let op = head(ins);
        let nins = (if ((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) && (!(local_lbls.contains_key(nth(2, ins))))) { vec![{
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") {
        sym("bcond-far")
    } else if __xar_case_k == sym("cbz") {
        sym("cbz-far")
    } else {
        sym("cbnz-far")
    }
}, nth(1, ins), nth(2, ins)] } else { (if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && (!(local_lbls.contains_key(nth(3, ins))))) { vec![(if al_eq(op, sym("tbz")) { sym("tbz-far") } else { sym("tbnz-far") }), nth(1, ins), nth(2, ins), nth(3, ins)] } else { ins }) });
        xa_be_a64_xao_widen_ext_bcond(tail(forms), local_lbls, cons(nins, acc))
    }
}

/// Encode `bcond-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when the target is external.
pub fn xa_be_a64_enc_text_xao_bcond_far(cc: Val, sym_2: Val, pos: Val, tbl: Val, chs: Val, rels: Val) -> Val {
    if tbl.contains_key(sym_2) {
        let ws = xa_be_a64_bcond_far_words(cc, sym_2, pos, tbl);
        vec![cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), chs)), rels]
    } else {
        let c = xa_be_a64_cc_code(cc);
        if (c >= 14) {
            vec![cons(xa_pk_u32(3573751839), cons(xa_pk_u32(335544320), chs)), cons(vec!["TEXT_REL_A64_JUMP26", pos, sym_2], rels)]
        } else {
            let inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(cc));
            let w0 = xa_be_a64_u32((1409286144 | (al_wrap((2 << 5)) | inv)));
            vec![cons(xa_pk_u32(335544320), cons(xa_pk_u32(w0), chs)), cons(vec!["TEXT_REL_A64_JUMP26", (pos + 4), sym_2], rels)]
        }
    }
}

/// Encode `cbz-far`/`cbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
pub fn xa_be_a64_enc_text_xao_cbz_far(is_nz: Val, rt: Val, sym_2: Val, pos: Val, tbl: Val, chs: Val, rels: Val) -> Val {
    if tbl.contains_key(sym_2) {
        let ws = xa_be_a64_cbz_far_words(is_nz, rt, sym_2, pos, tbl);
        vec![cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), chs)), rels]
    } else {
        let inv_base = (if al_truthy(is_nz) { 3019898880 } else { 3036676096 });
        let r = xa_be_a64_chk_reg31(rt, "cbz rt");
        let w0 = xa_be_a64_u32((inv_base | (al_wrap((2 << 5)) | r)));
        vec![cons(xa_pk_u32(335544320), cons(xa_pk_u32(w0), chs)), cons(vec!["TEXT_REL_A64_JUMP26", (pos + 4), sym_2], rels)]
    }
}

/// Encode `tbz-far`/`tbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
pub fn xa_be_a64_enc_text_xao_tbz_far(is_nz: Val, rt: Val, bit: Val, sym_2: Val, pos: Val, tbl: Val, chs: Val, rels: Val) -> Val {
    if tbl.contains_key(sym_2) {
        let ws = xa_be_a64_tbz_far_words(is_nz, rt, bit, sym_2, pos, tbl);
        vec![cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), chs)), rels]
    } else {
        let inv_base = (if al_truthy(is_nz) { 905969664 } else { 922746880 });
        let b = xa_be_a64_chk_u(bit, 63, "tbz bit");
        let b5 = (b >> 5);
        let b40 = (b & 31);
        let r = xa_be_a64_chk_reg31(rt, "tbz rt");
        let w0 = xa_be_a64_u32((inv_base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((2 << 5)) | r)))));
        vec![cons(xa_pk_u32(335544320), cons(xa_pk_u32(w0), chs)), cons(vec!["TEXT_REL_A64_JUMP26", (pos + 4), sym_2], rels)]
    }
}

/// Encode AArch64 code forms into XAO1 `.text` chunks, collecting string symbol defs and CALL26/JUMP26/ADR21 relocs.
pub fn xa_be_a64_enc_text_xao_loop(forms: Val, pos: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if forms.is_none() {
        vec![pos, reverse(chs), reverse(defs), reverse(rels)]
    } else {
        let ins = head(forms);
        let op = head(ins);
        let rem = tail(forms);
        if al_eq(op, sym("lbl")) {
            let nm = nth(1, ins);
            xa_be_a64_enc_text_xao_loop(rem, pos, tbl, chs, (if stringp(nm) { cons(cons(nm, pos), defs) } else { defs }), rels)
        } else if (al_eq(op, sym("bl")) && (!(tbl.contains_key(nth(1, ins))))) {
            xa_be_a64_enc_text_xao_loop(rem, (pos + 4), tbl, cons(xa_pk_u32(2483027968), chs), defs, cons(vec!["TEXT_REL_A64_CALL26", pos, nth(1, ins)], rels))
        } else if (al_eq(op, sym("b")) && (!(tbl.contains_key(nth(1, ins))))) {
            xa_be_a64_enc_text_xao_loop(rem, (pos + 4), tbl, cons(xa_pk_u32(335544320), chs), defs, cons(vec!["TEXT_REL_A64_JUMP26", pos, nth(1, ins)], rels))
        } else if al_eq(op, sym("adr-lbl")) {
            let rd = nth(1, ins);
            let w0 = xa_be_a64_u32((2415919104 | xa_be_a64_chk_reg31(rd, "adrp rd")));
            let w1 = xa_be_a64_imm12_word(2432696320, rd, rd, 0);
            xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, cons(xa_pk_u32(w1), cons(xa_pk_u32(w0), chs)), defs, cons(vec!["TEXT_REL_A64_ADR21", pos, nth(2, ins)], rels))
        } else if al_eq(op, sym("bcond-far")) {
            let r = xa_be_a64_enc_text_xao_bcond_far(nth(1, ins), nth(2, ins), pos, tbl, chs, rels);
            xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
        } else if (al_eq(op, sym("cbz-far")) || al_eq(op, sym("cbnz-far"))) {
            let r = xa_be_a64_enc_text_xao_cbz_far(al_eq(op, sym("cbnz-far")), nth(1, ins), nth(2, ins), pos, tbl, chs, rels);
            xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
        } else if (al_eq(op, sym("tbz-far")) || al_eq(op, sym("tbnz-far"))) {
            let r = xa_be_a64_enc_text_xao_tbz_far(al_eq(op, sym("tbnz-far")), nth(1, ins), nth(2, ins), nth(3, ins), pos, tbl, chs, rels);
            xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
        } else if ((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) && (!(tbl.contains_key(nth(2, ins))))) {
            panic!("{}", concat("AArch64 XAO1 conditional branch to external symbol: ", (nth(2, ins)).to_string()));
        } else if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && (!(tbl.contains_key(nth(3, ins))))) {
            panic!("{}", concat("AArch64 XAO1 tbz/tbnz branch to external symbol: ", (nth(3, ins)).to_string()));
        } else {
            let w = xa_be_a64_inst_word(ins, pos, tbl);
            xa_be_a64_enc_text_xao_loop(rem, (pos + 4), tbl, cons(xa_pk_u32(w), chs), defs, rels)
        }
    }
}

/// Lay out and encode an AArch64 code stream into raw XAO1 `.text` chunks, symbol defs, and relocations.
pub fn xa_be_a64_enc_text_xao_chs(code_forms: Val) -> Val {
    let local_lbls = xa_be_a64_collect_lbls_into(code_forms, HashMap::new());
    let forms0 = xa_be_a64_xao_widen_ext_bcond(code_forms, local_lbls, None);
    let cinfo = xa_be_a64_layout_code_fixpoint(forms0, 0, 0);
    let tbl = nth(1, cinfo);
    let wcode = nth(2, cinfo);
    xa_be_a64_enc_text_xao_loop(wcode, 0, tbl, None, None, None)
}

/// Encode AArch64 code forms into a hex-string XAO1 `.text` payload for text-based object files.
pub fn xa_be_a64_enc_text_xao(code_forms: Val) -> Val {
    let r = xa_be_a64_enc_text_xao_chs(code_forms);
    vec![nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]
}

/// Encode AArch64 code forms into a binary-bytes XAO1 `.text` payload.
pub fn xa_be_a64_enc_text_xao_bin(code_forms: Val) -> Val {
    let r = xa_be_a64_enc_text_xao_chs(code_forms);
    vec![nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]
}

/// Encode AArch64 data forms into XAO1 `.data` chunks, emitting 64-bit `CDATA_REL64` relocations for symbol addresses.
pub fn xa_be_a64_enc_data_xao_loop(forms: Val, pos: Val, chs: Val, defs: Val, rel64s: Val) -> Val {
    if forms.is_none() {
        vec![pos, reverse(chs), reverse(defs), reverse(rel64s)]
    } else {
        let form = head(forms);
        let op = head(form);
        let rem = tail(forms);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            let nm = nth(1, form);
            xa_be_a64_enc_data_xao_loop(rem, pos, chs, (if stringp(nm) { cons(cons(nm, pos), defs) } else { defs }), rel64s)
        } else if __xar_case_k == sym("align8") || __xar_case_k == sym("align16") {
            let pad = xa_be_a64_align_pad(pos, (if al_eq(op, sym("align16")) { 16 } else { 8 }));
            xa_be_a64_enc_data_xao_loop(rem, (pos + pad), xa_push_zeros_raw(pad, chs), defs, rel64s)
        } else if __xar_case_k == sym("zeros") {
            let cnt = nth(1, form);
            if (cnt > 0) {
                xa_be_a64_enc_data_xao_loop(rem, (pos + cnt), xa_push_zeros_raw(cnt, chs), defs, rel64s)
            } else {
                xa_be_a64_enc_data_xao_loop(rem, pos, chs, defs, rel64s)
            }
        } else if __xar_case_k == sym("bytes") {
            let s = nth(1, form);
            xa_be_a64_enc_data_xao_loop(rem, (pos + s.len()), xa_push_ascii_raw(s, chs), defs, rel64s)
        } else if __xar_case_k == sym("u64") {
            xa_be_a64_enc_data_xao_loop(rem, (pos + 8), xa_push_u64_raw(nth(1, form), chs), defs, rel64s)
        } else if __xar_case_k == sym("addr") || __xar_case_k == sym("u64-lbl") {
            if ((xa_list_len(form) >= 3) && (!(nth(2, form) == 0))) {
                panic!("{}", concat("AArch64 XAO1 CDATA_REL64 does not support non-zero addend for: ", nth(1, form)));
            } else {
                xa_be_a64_enc_data_xao_loop(rem, (pos + 8), xa_push_zeros_raw(8, chs), defs, cons(cons(pos, nth(1, form)), rel64s))
            }
        } else {
            panic!("{}", concat("Unsupported AArch64 XAO1 data form: ", op.to_string()));
        }
    }
}

/// Encode AArch64 data forms into a hex-string XAO1 `.data` payload.
pub fn xa_be_a64_enc_data_xao(data_forms: Val) -> Val {
    let r = xa_be_a64_enc_data_xao_loop(data_forms, 0, None, None, None);
    vec![nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]
}

/// Encode AArch64 data forms into a binary-bytes XAO1 `.data` payload.
pub fn xa_be_a64_enc_data_xao_bin(data_forms: Val) -> Val {
    let r = xa_be_a64_enc_data_xao_loop(data_forms, 0, None, None, None);
    vec![nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]
}

/// Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`.
pub fn xa_be_a64_ir_has_op_p(ir: Val, op: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) && al_eq(head(head(ir)), op)) {
        true
    } else {
        xa_be_a64_ir_has_op_p(tail(ir), op)
    }
}

/// Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
pub fn xa_be_a64_ir_has_exact_op_p(ir: Val, pat: Val) -> Val {
    if ir.is_none() {
        None
    } else if (head(ir) == pat) {
        true
    } else {
        xa_be_a64_ir_has_exact_op_p(tail(ir), pat)
    }
}

/// Selftest helper: return the 0-based index of the first AArch64 IR instruction matching `pat`, or -1 if absent.
pub fn xa_be_a64_ir_index_exact(ir: Val, pat: Val, idx: Val) -> Val {
    if ir.is_none() {
        -1
    } else if (head(ir) == pat) {
        idx
    } else {
        xa_be_a64_ir_index_exact(tail(ir), pat, al_wrap((idx + 1)))
    }
}

/// Selftest helper: return the 0-based index of the first AArch64 IR instruction with mnemonic `op`, or -1 if absent.
pub fn xa_be_a64_ir_index_op(ir: Val, op: Val, idx: Val) -> Val {
    if ir.is_none() {
        -1
    } else if (pairp(head(ir)) && al_eq(head(head(ir)), op)) {
        idx
    } else {
        xa_be_a64_ir_index_op(tail(ir), op, al_wrap((idx + 1)))
    }
}

/// Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
pub fn xa_be_a64_ir_count_op_loop(ir: Val, op: Val, acc: Val) -> Val {
    if ir.is_none() {
        acc
    } else if (pairp(head(ir)) && al_eq(head(head(ir)), op)) {
        xa_be_a64_ir_count_op_loop(tail(ir), op, al_wrap((acc + 1)))
    } else {
        xa_be_a64_ir_count_op_loop(tail(ir), op, acc)
    }
}

/// Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`.
pub fn xa_be_a64_ir_has_lbl_def_p(ir: Val, lbl: Val) -> Val {
    if ir.is_none() {
        None
    } else if (head(ir) == vec![sym("lbl"), lbl]) {
        true
    } else {
        xa_be_a64_ir_has_lbl_def_p(tail(ir), lbl)
    }
}

/// Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`.
pub fn xa_be_a64_ir_has_lbl_ref_p(ir: Val, lbl: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) && al_truthy({
    let op = head(head(ir));
    (((al_eq(op, sym("b")) || al_eq(op, sym("bl"))) && (nth(1, head(ir)) == lbl)) || (((al_eq(op, sym("bcond")) || (al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz")))) && (nth(2, head(ir)) == lbl)) || ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && (nth(3, head(ir)) == lbl))))
})) {
        true
    } else {
        xa_be_a64_ir_has_lbl_ref_p(tail(ir), lbl)
    }
}

/// Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc.
pub fn xa_be_a64_selftest_src() -> Val {
    "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f 1.5))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))"
}

/// Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases.
pub fn xa_be_a64_selftest_priv_src() -> Val {
    "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))"
}

/// Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1.
pub fn xa_be_a64_far_unconditional_selftest() -> Val {
    let tbl = map_put(HashMap::new(), "far", cons(1048584, true));
    let expected = cons(335806466, 3573751839);
    let local = xa_be_a64_enc_text_xao_bcond_far("nv", "far", 0, tbl, None, None);
    let external = xa_be_a64_enc_text_xao_bcond_far(15, "external", 0, tbl, None, None);
    if ((expected == xa_be_a64_bcond_far_words("al", "far", 0, tbl)) && (expected == xa_be_a64_bcond_far_words(15, "far", 0, tbl)) && (local == vec![vec![xa_pk_u32(3573751839), xa_pk_u32(335806466)], None]) && (external == vec![vec![xa_pk_u32(3573751839), xa_pk_u32(335544320)], vec![vec!["TEXT_REL_A64_JUMP26", 0, "external"]]])) {
        true
    } else {
        panic!("{}", "AArch64 far AL/NV branch encoding failed");
    }
}

/// Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly.
pub fn xa_be_a64_packed_far_unconditional_selftest() -> Val {
    let ltbl = map_put(HashMap::new(), 1, cons(1048584, true));
    let local = xa_be_a64_fn_encode_loop(vec![vec![sym("bcond-far"), "nv", 1]], 0, 0, ltbl, HashMap::new(), None, None, 0);
    let external = xa_be_a64_fn_encode_loop(vec![vec![sym("bcond-far"), 15, "external"]], 0, 0, ltbl, HashMap::new(), None, None, 0);
    if ((local == vec![vec![xa_pk_u32(3573751839), xa_pk_u32(335806466)], None, 2]) && (external == vec![vec![xa_pk_u32(3573751839), xa_pk_u32(0)], vec![vec![sym("b26"), 0, "external", 335544320]], 2])) {
        true
    } else {
        panic!("{}", "AArch64 packed far NV branch encoding failed");
    }
}

/// LLVM-sourced (clang --target=aarch64-linux-gnu, objdump) words for the NEON forms of xa-be-a64-inst-word, covering
/// every mnemonic, arrangement class, shift/lane limit and register extreme the lowering emits.
pub fn xa_be_a64_neon_enc_table() -> Val {
    vec![vec![vec![sym("v-add"), sym("b8"), 0, 1, 2], 237143072], vec![vec![sym("v-add"), sym("b16"), 3, 4, 5], 1311081603], vec![vec![sym("v-add"), sym("h4"), 6, 7, 8], 241730790], vec![vec![sym("v-add"), sym("h8"), 9, 10, 11], 1315669321], vec![vec![sym("v-add"), sym("s2"), 12, 13, 14], 246318508], vec![vec![sym("v-add"), sym("s4"), 15, 16, 17], 1320257039], vec![vec![sym("v-add"), sym("d2"), 29, 30, 31], 1325369309], vec![vec![sym("v-mul"), sym("b16"), 0, 1, 2], 1310891040], vec![vec![sym("v-mul"), sym("h8"), 3, 4, 5], 1315282051], vec![vec![sym("v-mul"), sym("s2"), 6, 7, 8], 245931238], vec![vec![sym("v-mul"), sym("s4"), 30, 31, 0], 1319149566], vec![vec![sym("v-mla"), sym("h4"), 1, 2, 3], 241407041], vec![vec![sym("v-mla"), sym("s4"), 31, 30, 29], 1321048031], vec![vec![sym("v-cmeq"), sym("b16"), 0, 1, 2], 1847757856], vec![vec![sym("v-cmeq"), sym("s2"), 3, 4, 5], 782601347], vec![vec![sym("v-cmeq"), sym("d2"), 6, 7, 8], 1860734182], vec![vec![sym("v-fadd"), sym("s2"), 0, 1, 2], 237163552], vec![vec![sym("v-fadd"), sym("s4"), 3, 4, 5], 1311102083], vec![vec![sym("v-fadd"), sym("d2"), 30, 31, 29], 1316870142], vec![vec![sym("v-fmul"), sym("s4"), 6, 7, 8], 1848171750], vec![vec![sym("v-fmul"), sym("d2"), 9, 10, 11], 1852562761], vec![vec![sym("v-fmla"), sym("s2"), 12, 13, 14], 237948332], vec![vec![sym("v-fmla"), sym("s4"), 15, 16, 17], 1311886863], vec![vec![sym("v-fmla"), sym("d2"), 31, 30, 0], 1314967519], vec![vec![sym("v-fcmeq"), sym("s4"), 1, 2, 3], 1310975041], vec![vec![sym("v-fcmeq"), sym("d2"), 4, 5, 6], 1315366052], vec![vec![sym("v-orr"), sym("b8"), 7, 8, 9], 245964039], vec![vec![sym("v-orr"), sym("b16"), 10, 11, 12], 1319902570], vec![vec![sym("v-mov"), 30, 7], 1319574782], vec![vec![sym("v-mov"), 0, 31], 1321148384], vec![vec![sym("v-fcvtl"), 1, 2], 241268801], vec![vec![sym("v-fcvtl2"), 30, 31], 1315011582], vec![vec![sym("v-sxtl"), 3, 4], 253797507], vec![vec![sym("v-ushr"), sym("b8"), 0, 1, 1], 789513248], vec![vec![sym("v-ushr"), sym("b16"), 31, 30, 7], 1862862815], vec![vec![sym("v-ushr"), sym("h4"), 2, 3, 15], 789644386], vec![vec![sym("v-ushr"), sym("h8"), 4, 5, 16], 1863320740], vec![vec![sym("v-ushr"), sym("s2"), 6, 7, 31], 790693094], vec![vec![sym("v-ushr"), sym("s4"), 8, 9, 32], 1864369448], vec![vec![sym("v-ushr"), sym("d2"), 10, 11, 63], 1866532202], vec![vec![sym("v-ushr"), sym("d2"), 12, 13, 64], 1866466732], vec![vec![sym("v-usra"), sym("h4"), 31, 31, 7], 790173695], vec![vec![sym("v-usra"), sym("h8"), 31, 31, 7], 1863915519], vec![vec![sym("v-usra"), sym("s2"), 31, 31, 14], 791812095], vec![vec![sym("v-usra"), sym("s4"), 31, 31, 14], 1865553919], vec![vec![sym("v-usra"), sym("s4"), 31, 31, 15], 1865488383], vec![vec![sym("v-usra"), sym("d2"), 31, 31, 28], 1868830719], vec![vec![sym("v-usra"), sym("d2"), 31, 31, 31], 1868634111], vec![vec![sym("v-addv"), sym("b8"), 0, 1], 238139424], vec![vec![sym("v-addv"), sym("b16"), 2, 3], 1311881314], vec![vec![sym("v-addv"), sym("h4"), 4, 5], 242333860], vec![vec![sym("v-addv"), sym("h8"), 6, 7], 1316075750], vec![vec![sym("v-addv"), sym("s4"), 31, 30], 1320270815], vec![vec![sym("v-sminv"), sym("b16"), 0, 1], 1311877152], vec![vec![sym("v-sminv"), sym("h8"), 2, 3], 1316071522], vec![vec![sym("v-sminv"), sym("s4"), 4, 5], 1320265892], vec![vec![sym("v-sminv"), sym("b8"), 6, 7], 238135526], vec![vec![sym("v-smaxv"), sym("b16"), 31, 30], 1311812575], vec![vec![sym("v-smaxv"), sym("h4"), 8, 9], 242264360], vec![vec![sym("v-smaxv"), sym("s4"), 10, 11], 1320200554], vec![vec![sym("v-addp-d"), 31, 30], 1592900575], vec![vec![sym("v-faddp-d"), 1, 2], 2121324609], vec![vec![sym("v-dup-gpr"), sym("b8"), 0, 16], 234950144], vec![vec![sym("v-dup-gpr"), sym("b16"), 1, 17], 1308692001], vec![vec![sym("v-dup-gpr"), sym("h4"), 2, 3], 235015266], vec![vec![sym("v-dup-gpr"), sym("h8"), 4, 5], 1308757156], vec![vec![sym("v-dup-gpr"), sym("s2"), 6, 7], 235146470], vec![vec![sym("v-dup-gpr"), sym("s4"), 30, 0], 1308888094], vec![vec![sym("v-dup-gpr"), sym("d2"), 31, 16], 1309150751], vec![vec![sym("v-dup-elt"), sym("d2"), 0, 31, 0], 1309149152], vec![vec![sym("v-dup-elt"), sym("d2"), 1, 2, 1], 1310196801], vec![vec![sym("v-dup-elt"), sym("s4"), 3, 4, 3], 1310459011], vec![vec![sym("v-dup-elt"), sym("s2"), 5, 6, 0], 235144389], vec![vec![sym("v-dup-s"), 0, 1, 3], 1578894368], vec![vec![sym("v-dup-s"), 30, 31, 0], 1577322494], vec![vec![sym("v-dup-d"), 2, 3, 1], 1578632290], vec![vec![sym("v-dup-d"), 31, 30, 0], 1577584607], vec![vec![sym("v-umov-b"), 0, 1, 15], 236928032], vec![vec![sym("v-umov-b"), 16, 31, 0], 234962928], vec![vec![sym("v-umov-b"), 17, 31, 8], 236011505], vec![vec![sym("v-umov-h"), 2, 3, 7], 236862562], vec![vec![sym("v-umov-s"), 4, 5, 3], 236731556], vec![vec![sym("v-umov-d"), 6, 7, 1], 1310211302], vec![vec![sym("v-umov-d"), 16, 31, 0], 1309163504], vec![vec![sym("v-smov-b"), 0, 1, 15], 1310665760], vec![vec![sym("v-smov-b"), 16, 31, 0], 1308700656], vec![vec![sym("v-smov-h"), 2, 3, 7], 1310600290], vec![vec![sym("v-smov-s"), 4, 5, 3], 1310469284], vec![vec![sym("v-movi0"), 31], 1862329375], vec![vec![sym("v-movi0"), 0], 1862329344], vec![vec![sym("ldr-rq"), 0, 1, 2, 0], 1021470752], vec![vec![sym("ldr-rq"), 3, 4, 5, 1], 1021671555], vec![vec![sym("str-rq"), 6, 7, 8, 0], 1017669862], vec![vec![sym("str-rq"), 30, 16, 17, 1], 1018264094]]
}

/// NEON forms the A64 IR checker must reject: reserved or unknown arrangements, registers past 31, shifts outside
/// 1..esize, lane indices past the 128-bit register (including ones whose product with the lane width would wrap a
/// fixnum) and register-offset scales other than 0/1.
pub fn xa_be_a64_neon_bad_forms() -> Val {
    vec![vec![sym("v-mul"), sym("d2"), 0, 1, 2], vec![sym("v-mla"), sym("d2"), 0, 1, 2], vec![sym("v-addv"), sym("s2"), 0, 1], vec![sym("v-addv"), sym("d2"), 0, 1], vec![sym("v-sminv"), sym("d2"), 0, 1], vec![sym("v-orr"), sym("s4"), 0, 1, 2], vec![sym("v-fadd"), sym("b16"), 0, 1, 2], vec![sym("v-fmla"), sym("h8"), 0, 1, 2], vec![sym("v-add"), sym("q4"), 0, 1, 2], vec![sym("v-add"), sym("s4"), 32, 0, 0], vec![sym("v-ushr"), sym("b16"), 0, 1, 0], vec![sym("v-ushr"), sym("b16"), 0, 1, 9], vec![sym("v-usra"), sym("d2"), 0, 1, 65], vec![sym("v-dup-elt"), sym("d2"), 0, 1, 2], vec![sym("v-dup-elt"), sym("b16"), 0, 1, 16], vec![sym("v-umov-b"), 0, 1, 16], vec![sym("v-smov-s"), 0, 1, 4], vec![sym("v-dup-d"), 0, 1, 2], vec![sym("v-movi0"), 32], vec![sym("ldr-rq"), 0, 1, 2, 2], vec![sym("v-dup-gpr"), sym("x2"), 0, 1], vec![sym("v-mov"), 0, 32], vec![sym("v-umov-d"), 0, 1, 18014398509481984], vec![sym("v-umov-b"), 0, 1, 144115188075855872], vec![sym("v-dup-elt"), sym("d2"), 0, 1, 1152921504606846975]]
}

/// Collect the table entries whose encoding differs from LLVM or which the checker rejects.
pub fn xa_be_a64_neon_enc_loop(tbl: Val, acc: Val) -> Val {
    if tbl.is_none() {
        reverse(acc)
    } else {
        let ins = head(head(tbl));
        let want = nth(1, head(tbl));
        let got = xa_be_a64_inst_word(ins, 0, HashMap::new());
        let errs = xa_be_a64_chk_one_inst(ins, 0, None);
        xa_be_a64_neon_enc_loop(tail(tbl), (if ((got == want) && errs.is_none()) { acc } else { cons(vec![ins, want, got, errs], acc) }))
    }
}

/// Collect the forms of `forms` that the checker wrongly accepts.
pub fn xa_be_a64_neon_bad_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        xa_be_a64_neon_bad_loop(tail(forms), (if (xa_be_a64_chk_one_inst(head(forms), 0, None)).is_none() { cons(head(forms), acc) } else { acc }))
    }
}

/// Whether instruction `ins` matches `pat` element-wise, the symbol `_` matching any element.
pub fn xa_be_a64_ins_match_p(ins: Val, pat: Val) -> Val {
    if pat.is_none() {
        ins.is_none()
    } else if (!pairp(ins)) {
        None
    } else if (al_eq(head(pat), sym("_")) || (head(pat) == head(ins))) {
        xa_be_a64_ins_match_p(tail(ins), tail(pat))
    } else {
        None
    }
}

/// Whether some instruction of `ir` matches `pat` (see xa-be-a64-ins-match-p).
pub fn xa_be_a64_ir_match_p(ir: Val, pat: Val) -> Val {
    if ir.is_none() {
        None
    } else if al_truthy(xa_be_a64_ins_match_p(head(ir), pat)) {
        true
    } else {
        xa_be_a64_ir_match_p(tail(ir), pat)
    }
}

/// Concatenate a module's per-function IR lists.
pub fn xa_be_a64_neon_cat_irs(irs: Val, acc: Val) -> Val {
    if irs.is_none() {
        acc
    } else {
        xa_be_a64_neon_cat_irs(tail(irs), xa_append_fast(acc, head(irs)))
    }
}

/// Collect the patterns no instruction of `ir` matches.
pub fn xa_be_a64_neon_missing_loop(ir: Val, pats: Val, acc: Val) -> Val {
    if pats.is_none() {
        reverse(acc)
    } else {
        xa_be_a64_neon_missing_loop(ir, tail(pats), (if al_truthy(xa_be_a64_ir_match_p(ir, head(pats))) { acc } else { cons(head(pats), acc) }))
    }
}

/// AIR module whose f64x2/f32x4/i32x4/u8x16 `v.*` ops must take their NEON forms (i64x2 multiply and multiply-add keep
/// the lane emulation); its execution counterpart is the NEON step of tests/run_air_m5a_selftest.aln.
pub fn xa_be_a64_neon_selftest_src() -> Val {
    "(air-module a64_neon (attrs privileged)\n     (func n_f64 ((p ptr)) -> (f64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n         (= (b (vec f64 2)) (v.load (type (vec f64 2)) p (i 16)))\n         (= (c (vec f64 2)) (v.fma a b a))\n         (= (d (vec f64 2)) (v.mul c b))\n         (= (e (vec f64 2)) (v.add d a))\n         (= (z (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 0.0)))\n         (= (q (vec f64 2)) (v.cmpeq e z))\n         (v.store (type (vec f64 2)) p (i 32) q)\n         (= (k (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n         (v.store (type (vec f64 2)) p (i 48) k)\n         (= (h f64) (v.extract (type f64) e (i 1)))\n         (= (s f64) (v.reduce (sym add) (type (vec f64 2)) e))\n         (= (r f64) (l.fadd s h))\n         (ret r)))\n     (func n_f32 ((p ptr)) -> (f32)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n         (= (b (vec f32 4)) (v.fma a a a))\n         (= (w (vec f64 2)) (v.widen (type (vec f64 2)) b))\n         (v.store (type (vec f64 2)) p (i 16) w)\n         (= (s f32) (v.reduce (sym add) (type (vec f32 4)) b))\n         (ret s)))\n     (func n_i32 ((p ptr) (k i64)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr) (k i64))\n         (= (a (vec i32 4)) (v.load (type (vec i32 4)) p k))\n         (= (b (vec i32 4)) (v.mul a a))\n         (= (c (vec i32 4)) (v.fma a b a))\n         (= (d (vec i32 4)) (v.add c b))\n         (= (w (vec i64 2)) (v.widen (type (vec i64 2)) d))\n         (v.store (type (vec i64 2)) p k w)\n         (= (e i32) (v.extract (type i32) d (i 2)))\n         (= (s i32) (v.reduce (sym add) (type (vec i32 4)) d))\n         (= (s64 i64) (l.sext (type i64) s))\n         (= (e64 i64) (l.sext (type i64) e))\n         (= (r i64) (l.add s64 e64))\n         (ret r)))\n     (func n_u8 ((p ptr) (tg i64)) -> (i64)\n       (attrs (effects read) noguard)\n       (block b0 ((p ptr) (tg i64))\n         (= (tv (vec i8 16)) (v.broadcast (type (vec i8 16)) tg))\n         (= (a (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n         (= (e (vec i8 16)) (v.cmpeq a tv))\n         (= (o (vec i8 16)) (v.or e a))\n         (= (m i64) (v.movemask (type (vec i8 16)) o))\n         (= (lo i8) (v.reduce (sym min) (type (vec i8 16)) e))\n         (= (hi i8) (v.reduce (sym max) (type (vec i8 16)) e))\n         (= (lo64 i64) (l.sext (type i64) lo))\n         (= (hi64 i64) (l.sext (type i64) hi))\n         (= (r1 i64) (l.add m lo64))\n         (= (r i64) (l.add r1 hi64))\n         (ret r)))\n     (func n_i64 ((p ptr)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n         (= (b (vec i64 2)) (v.mul a a))\n         (v.store (type (vec i64 2)) p (i 16) b)\n         (= (c (vec i64 2)) (v.fma a b a))\n         (v.store (type (vec i64 2)) p (i 32) c)\n         (= (x i64) (v.extract (type i64) b (i 1)))\n         (= (s i64) (v.reduce (sym add) (type (vec i64 2)) a))\n         (= (r i64) (l.add s x))\n         (ret r))))"
}

/// NEON instruction shapes the lowering of xa-be-a64-neon-selftest-src must produce (`_` = any operand).
pub fn xa_be_a64_neon_lower_pats() -> Val {
    vec![vec![sym("v-fmla"), sym("d2"), sym("_"), sym("_"), sym("_")], vec![sym("v-fmul"), sym("d2"), sym("_"), sym("_"), sym("_")], vec![sym("v-fadd"), sym("d2"), sym("_"), sym("_"), sym("_")], vec![sym("v-fcmeq"), sym("d2"), sym("_"), sym("_"), sym("_")], vec![sym("v-movi0"), sym("_")], vec![sym("v-dup-d"), sym("_"), sym("_"), 1], vec![sym("v-dup-elt"), sym("d2"), sym("_"), 31, 0], vec![sym("v-faddp-d"), sym("_"), sym("_")], vec![sym("v-fmla"), sym("s4"), sym("_"), sym("_"), sym("_")], vec![sym("v-fcvtl"), sym("_"), sym("_")], vec![sym("v-fcvtl2"), 30, sym("_")], vec![sym("fcvt-sd"), sym("_"), 31], vec![sym("v-mul"), sym("s4"), sym("_"), sym("_"), sym("_")], vec![sym("v-mla"), sym("s4"), sym("_"), sym("_"), sym("_")], vec![sym("v-add"), sym("s4"), sym("_"), sym("_"), sym("_")], vec![sym("v-sxtl"), sym("_"), sym("_")], vec![sym("v-smov-s"), sym("_"), sym("_"), 2], vec![sym("v-addv"), sym("s4"), 31, sym("_")], vec![sym("v-smov-s"), sym("_"), 31, 0], vec![sym("v-dup-gpr"), sym("b16"), sym("_"), sym("_")], vec![sym("v-cmeq"), sym("b16"), sym("_"), sym("_"), sym("_")], vec![sym("v-orr"), sym("b16"), sym("_"), sym("_"), sym("_")], vec![sym("v-ushr"), sym("b16"), 31, sym("_"), 7], vec![sym("v-usra"), sym("h8"), 31, 31, 7], vec![sym("v-usra"), sym("s4"), 31, 31, 14], vec![sym("v-usra"), sym("d2"), 31, 31, 28], vec![sym("v-umov-b"), sym("_"), 31, 0], vec![sym("v-umov-b"), 17, 31, 8], vec![sym("add-r-lsl"), sym("_"), sym("_"), 17, 8], vec![sym("v-sminv"), sym("b16"), 31, sym("_")], vec![sym("v-smaxv"), sym("b16"), 31, sym("_")], vec![sym("v-smov-b"), sym("_"), 31, 0], vec![sym("v-addp-d"), 31, sym("_")], vec![sym("v-umov-d"), sym("_"), 31, 0], vec![sym("v-umov-d"), sym("_"), sym("_"), 1]]
}

/// Compile the NEON self-test module (full or fast RA) and return the problems: a compile error, the lowering shapes
/// it lacks, or an i64x2 multiply / multiply-add that left the lane emulation.
pub fn xa_be_a64_neon_lower_check(fast_p: Val) -> Val {
    let pr = xa_air_parse_str(xa_be_a64_neon_selftest_src());
    let cr = (if al_truthy(head(pr)) { xa_be_a64_compile_mod_opts(tail(pr), HashMap::new(), xa_cmod_new(), fast_p, true) } else { xa_air_err(concat("parse: ", tail(pr).to_string())) });
    let ir = (if al_truthy(xa_air_err_p(cr)) { None } else { xa_be_a64_neon_cat_irs(nth(0, tail(cr)), None) });
    if al_truthy(xa_air_err_p(cr)) {
        vec![sym("compile"), tail(cr)]
    } else if (al_truthy(xa_be_a64_ir_match_p(ir, vec![sym("v-mul"), sym("d2"), sym("_"), sym("_"), sym("_")])) || al_truthy(xa_be_a64_ir_match_p(ir, vec![sym("v-mla"), sym("d2"), sym("_"), sym("_"), sym("_")]))) {
        vec![sym("i64-mul-not-emulated")]
    } else {
        xa_be_a64_neon_missing_loop(ir, (if al_truthy(fast_p) { xa_be_a64_neon_lower_pats() } else { cons(vec![sym("ldr-rq"), sym("_"), sym("_"), sym("_"), 0], cons(vec![sym("str-rq"), sym("_"), sym("_"), sym("_"), 0], xa_be_a64_neon_lower_pats())) }), None)
    }
}

/// AArch64 NEON self-test: LLVM-checked encodings, checker rejections, and the NEON shapes of the v.* lowering under
/// both register allocators (i64x2 multiply stays emulated). Returns t or raises with the failures.
pub fn xa_be_a64_neon_selftest() -> Val {
    let enc_bad = xa_be_a64_neon_enc_loop(xa_be_a64_neon_enc_table(), None);
    let chk_bad = xa_be_a64_neon_bad_loop(xa_be_a64_neon_bad_forms(), None);
    let full_bad = xa_be_a64_neon_lower_check(None);
    let fast_bad = xa_be_a64_neon_lower_check(true);
    if (enc_bad.is_none() && chk_bad.is_none() && full_bad.is_none() && fast_bad.is_none()) {
        true
    } else {
        panic!("{}", concat("a64 NEON selftest failed: ", format_sexp(vec![sym("enc"), enc_bad, sym("chk"), chk_bad, sym("full"), full_bad, sym("fast"), fast_bad])));
    }
}

/// Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
/// full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
pub fn xa_be_a64_selftest() -> Val {
    let _tail_frame_check = xa_be_x64_tail_frame_selftest(true);
    let w_ret = xa_be_a64_inst_word(vec![sym("ret")], 4194480, None);
    let w_svc = xa_be_a64_inst_word(vec![sym("svc"), 0], 4194480, None);
    let w_cmp_asr63 = xa_be_a64_inst_word(vec![sym("cmp-r-asr63"), 16, 0], 4194480, None);
    let w_cmpsp = xa_be_a64_inst_word(vec![sym("cmp-sp"), 31, 16], 4194480, None);
    let w_cnt = xa_be_a64_inst_word(vec![sym("cnt-8b"), 31, 31], 4194480, None);
    let w_addext = xa_be_a64_inst_word(vec![sym("add-ext"), 31, 31, 16], 4194480, None);
    let w_subext = xa_be_a64_inst_word(vec![sym("sub-ext"), 31, 31, 16], 4194480, None);
    let w_brk = xa_be_a64_inst_word(vec![sym("brk"), 1], 4194480, None);
    let w_dccvau = xa_be_a64_inst_word(vec![sym("dc-cvau"), 16], 4194480, None);
    let w_icivau = xa_be_a64_inst_word(vec![sym("ic-ivau"), 16], 4194480, None);
    let w_ctr = xa_be_a64_inst_word(vec![sym("mrs-ctr-el0"), 11], 4194480, None);
    let lbls_t = map_put(HashMap::new(), "t", cons(4259840, None));
    let w_adrp = xa_be_a64_adrp_words(0, "t", 4194480, lbls_t);
    let enc_ok = ((w_ret == 3596551104) && ((w_svc == 3556769793) && ((w_cmp_asr63 == 3951099423) && ((w_cmpsp == 3945817087) && ((w_cnt == 237001727) && ((w_addext == 2335204351) && ((w_subext == 3408946175) && ((w_brk == 3558866976) && ((w_dccvau == 3574299440) && ((w_icivau == 3574297904) && ((w_ctr == 3577413675) && ((head(w_adrp) == 2415919232) && (tail(w_adrp) == 2432696320)))))))))))));
    let _e1 = (if al_truthy(enc_ok) { None } else { panic!("{}", concat("enc-ok failed: cmp-asr63=", w_cmp_asr63.to_string())) });
    let raw_elf = xa_be_a64_emit_raw_elf(vec![vec![sym("label"), "_start"], vec![sym("movz"), 0, 42, 0], vec![sym("movz"), 8, 93, 0], vec![sym("svc"), 0], vec![sym("ret")]]);
    let seg2_elf = xa_be_a64_emit_elf(vec![vec![sym("lbl"), "_start"], vec![sym("adr-lbl"), 0, "msg"], vec![sym("movz"), 0, 0, 0], vec![sym("movz"), 8, 94, 0], vec![sym("svc"), 0]], vec![vec![sym("lbl"), "msg"], vec![sym("bytes"), "ok"], vec![sym("zeros"), 6]], 0);
    let _e2 = (if ((head(raw_elf) > 120) && (head(seg2_elf) > 65536)) { None } else { panic!("{}", "elf size check failed") });
    let pr = xa_air_parse_str(xa_be_a64_selftest_src());
    let hmod = (if al_truthy(head(pr)) { tail(pr) } else { panic!("{}", concat("selftest parse error: ", tail(pr))) });
    let lr = xa_air_h2l_mod(hmod);
    let lmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
    let cmod0 = xa_cmod_new();
    let fmap = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), "reg_fixes", vec!["xfn_reg_fixes", "xclo_reg_fixes", 3]), "m3_features", vec!["xfn_m3_features", "xclo_m3_features", 2]), "tail_fp_swap", vec!["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]), "tail_fp_target", vec!["xfn_tail_fp_target", "xclo_tail_fp_target", 2]), "sys_demo", vec!["xfn_sys_demo", "xclo_sys_demo", 3]), "arena_catch_mv", vec!["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]), "simd_mem", vec!["xfn_simd_mem", "xclo_simd_mem", 2]), "fp10_mix", vec!["xfn_fp10_mix", "xclo_fp10_mix", 11]), "arith_ops", vec!["xfn_arith_ops", "xclo_arith_ops", 4]), "helper", vec!["xfn_helper", "xclo_helper", 7]);
    let cr_full = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, None, None);
    let cr_fast = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, true, None);
    let _full_chk = (if al_truthy(xa_air_err_p(cr_full)) { panic!("{}", tail(cr_full)) } else { None });
    let _fast_chk = (if al_truthy(xa_air_err_p(cr_fast)) { panic!("{}", tail(cr_fast)) } else { None });
    let pr_priv = xa_air_parse_str(xa_be_a64_selftest_priv_src());
    let priv_mod = (if al_truthy(head(pr_priv)) { tail(pr_priv) } else { panic!("{}", concat("priv parse error: ", tail(pr_priv))) });
    let cr_priv = xa_be_a64_compile_mod_opts(priv_mod, fmap, cmod0, None, true);
    let _priv_chk = (if al_truthy(xa_air_err_p(cr_priv)) { panic!("{}", tail(cr_priv)) } else { None });
    let irs = nth(0, tail(cr_full));
    let pirs = nth(0, tail(cr_priv));
    let ir_arith = nth(1, irs);
    let ir_reg = nth(8, irs);
    let ir_sys = nth(0, pirs);
    let ir_ok = (if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("smulh"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("cmp-r-asr63"))) { (if al_truthy(xa_be_a64_ir_has_lbl_ref_p(ir_arith, "rt_sb_stack_err")) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("fadd-d"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("fcvtzs-xd"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_sys, sym("svc"))) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(ir_sys, "my_sys_alias")) { (if (!(al_truthy(xa_be_a64_ir_has_lbl_ref_p(ir_sys, "rt_sb_stack_err")))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_reg, vec![sym("fmov-dx"), 30, 17])) { ((!(al_truthy(xa_be_a64_ir_has_exact_op_p(ir_reg, vec![sym("fmov-dx"), 30, 16])))) && (xa_be_a64_ir_count_op_loop(ir_reg, sym("fcvt-ds"), 0) == 1)) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let _e3 = (if al_truthy(ir_ok) { None } else { panic!("{}", "ir-ok check failed") });
    let mfr = vec![sym("a64-frame"), None, None, 0, 0, 0, 0, None, None, None, None, map_put(HashMap::new(), 0, -32), -48, -64, -80, -96, 96, HashMap::new(), None, HashMap::new(), None, 0, 0, HashMap::new(), None, HashMap::new()];
    let mfn = xa_air_mk_fn("m", None, None, None, None, None, HashMap::new(), None, HashMap::new(), None);
    let cvt_vm = map_put(map_put(HashMap::new(), "fx", 1), "d", 0);
    let cvt_lm = map_put(map_put(HashMap::new(), 1, "d0"), 0, vec![sym("raw-slot"), 0]);
    let cvt_ctx = vec![fmap, HashMap::new(), cvt_lm, cvt_vm, mfr, None, HashMap::new(), HashMap::new(), HashMap::new(), None];
    let cvt_ins = xa_air_mk_inst(vec![vec!["d", "i64"]], "l.cvt.i64.f64", vec![vec![sym("var"), "fx"]], None, None, None);
    let cvt_ir = reverse(nth(0, xa_be_a64_lower_inst(cvt_ins, 0, mfn, cvt_ctx, vec![None, None, cmod0])));
    let cvt_ok = (if al_truthy(xa_be_a64_ir_has_exact_op_p(cvt_ir, vec![sym("adds-i"), 31, 17, 1])) { (!(al_truthy(xa_be_a64_ir_has_exact_op_p(cvt_ir, vec![sym("adds-i"), 17, 17, 1])))) } else { None });
    let _e4a = (if al_truthy(cvt_ok) { None } else { panic!("{}", "l.cvt.i64.f64 spilled dst check failed") });
    let cas_vm = map_put(map_put(map_put(map_put(map_put(HashMap::new(), "n", 4), "o", 3), "p", 2), "ok", 1), "d", 0);
    let cas_lm = map_put(map_put(map_put(map_put(map_put(HashMap::new(), 4, "x3"), 3, "x2"), 2, "x11"), 1, "x1"), 0, "x0");
    let cas_ir = reverse(nth(0, xa_be_a64_emit_atomic("cas", "i64", vec![vec!["d", "i64"], vec!["ok", "b1"]], vec![vec![sym("var"), "p"], vec![sym("i"), 0], vec![sym("var"), "o"], vec![sym("var"), "n"]], cas_lm, cas_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let cas_ok = ((!(al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 11, 29, -48])))) && ((!(al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 11, 29, -64])))) && ((!(al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 11, 29, -80])))) && (!(al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("str-x"), 11, 31, 0])))))));
    let _e4b = (if al_truthy(cas_ok) { None } else { panic!("{}", "l.cas x11 preservation check failed") });
    let lep_st = xa_be_a64_load_extra_params(true, None, mfr, vec![None, None, cmod0]);
    let _e4c = (if al_truthy(xa_be_a64_ir_has_exact_op_p(nth(0, lep_st), vec![sym("str-x"), 31, 28, 200])) { None } else { panic!("{}", "load-extra-params stale [x28+200] check failed") });
    let qf_r = xa_be_a64_init_qval(f64(1.5), 0, 0, cmod0, None);
    let qv_r = xa_be_a64_init_qval(xa_be_a64_norm_qval(vec![10, vec![20, 30]]), 0, 0, cmod0, None);
    let _e4d = (if (al_truthy(xa_be_a64_ir_has_exact_op_p(nth(2, qf_r), vec![sym("add-i"), 0, 0, 5])) && (nth(0, qv_r) >= 4)) { None } else { panic!("{}", "init-qval f64/nested-vec check failed") });
    let sg17_ir = reverse(nth(0, xa_be_a64_store_gpr(cons(sym("mem"), -300), 17, vec![None, None, cmod0])));
    let _e4e = (if (al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, vec![sym("str-x"), 16, 31, 0])) && al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, vec![sym("ldr-x"), 16, 31, 0])) && al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, vec![sym("str-x"), 17, 16, 0]))) { None } else { panic!("{}", "store-gpr x17 deep-slot x16 save/restore check failed") });
    let _e4f = (if (al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stp-pre"), 14, 15, 31, -2])) && al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("ldp-post"), 14, 15, 31, 2])) && (!(al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 14, 29, -80]))))) { None } else { panic!("{}", "emit-atomic t2/t3 stack save check failed") });
    let sp_off_ir = reverse(xa_be_a64_emit_store_off_onto(sym("x"), 17, 31, -300, 31, None));
    let _e4g = (if al_truthy(xa_be_a64_ir_has_exact_op_p(sp_off_ir, vec![sym("sub-i"), 15, 31, 284])) { None } else { panic!("{}", "emit-store-off-onto rn=31 offset adjust check failed") });
    let _e4h = (if (al_truthy(xa_be_a64_raw_str_align_ok_p(24)) && al_truthy(xa_be_a64_bclo_align_ok_p())) { None } else { panic!("{}", "raw string / static closure .data 8-byte alignment check failed") });
    let bad_chk = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("ret")]], None, 0, None);
    let bad_big = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("movz"), 0, bigint("184467440737095516160"), 0], vec![sym("ret")]], None, 0, true);
    let bad_stl = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("stlxr-x"), 8, 8, 9], vec![sym("ret")]], None, 0, true);
    let bad_ord = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("mov-rr"), 29, 31], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("ret")]], true, 0, true);
    let m4b_sys_ok = ((xa_be_a64_sys_num("fchmod") == 52) && ((xa_be_a64_sys_num("fchmodat") == 53) && ((xa_be_a64_sys_num("prctl") == 167) && ((xa_be_a64_sys_num("accept4") == 242) && ((xa_be_a64_sys_num("prlimit64") == 261) && ((xa_be_a64_sys_num("seccomp") == 277) && ((xa_be_a64_sys_num("statx") == 291) && (xa_be_a64_sys_num("close_range") == 436))))))));
    let m4b_src = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))";
    let m4b_pr = xa_air_parse_str(m4b_src);
    let m4b_mod = (if al_truthy(head(m4b_pr)) { tail(m4b_pr) } else { panic!("{}", concat("m4b a64 parse: ", tail(m4b_pr))) });
    let m4b_cr = xa_be_a64_compile_mod_opts(m4b_mod, fmap, cmod0, None, true);
    let _m4b_chk = (if al_truthy(xa_air_err_p(m4b_cr)) { panic!("{}", tail(m4b_cr)) } else { None });
    let m4b_irs = nth(0, tail(m4b_cr));
    let ir_al = nth(0, m4b_irs);
    let ir_fl = nth(1, m4b_irs);
    let ir_sy = nth(2, m4b_irs);
    let tr_ir = xa_be_a64_trampoline_ir();
    let tr_stubs = vec![vec![sym("lbl"), "rt_sigaction_ign_pipe"], vec![sym("ret")], vec![sym("lbl"), "rt_init_main_stk"], vec![sym("ret")], vec![sym("lbl"), "rt_w1s_init_heap"], vec![sym("ret")], vec![sym("lbl"), "rt_intern_buf"], vec![sym("ret")], vec![sym("lbl"), "xa_init_program"], vec![sym("ret")], vec![sym("lbl"), "rt_freeze_const_globals"], vec![sym("ret")], vec![sym("lbl"), "rt_w1s_str_from_cstr"], vec![sym("ret")], vec![sym("lbl"), "rt_b_cons"], vec![sym("ret")], vec![sym("lbl"), "rt_sandbox_worker_main"], vec![sym("ret")], vec![sym("lbl"), "rt_find_export"], vec![sym("ret")], vec![sym("lbl"), "rt_b_string_to_number"], vec![sym("ret")], vec![sym("lbl"), "rt_b_parse_lisp"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_args_list"], vec![sym("ret")], vec![sym("lbl"), "rt_b_car"], vec![sym("ret")], vec![sym("lbl"), "rt_b_cdr"], vec![sym("ret")], vec![sym("lbl"), "rt_b_reverse"], vec![sym("ret")], vec![sym("lbl"), "rt_apply_list"], vec![sym("ret")], vec![sym("lbl"), "rt_b_format_sexp"], vec![sym("ret")], vec![sym("lbl"), "rt_write_cstr"], vec![sym("ret")], vec![sym("lbl"), "rt_gc_run"], vec![sym("ret")], vec![sym("lbl"), "rt_err_notfn"], vec![sym("ret")], vec![sym("lbl"), "rt_err_arity"], vec![sym("ret")], vec![sym("lbl"), "rt_err_arity_clo"], vec![sym("ret")], vec![sym("lbl"), "rt_err_type"], vec![sym("ret")], vec![sym("lbl"), "rt_err_i64_val"], vec![sym("ret")], vec![sym("lbl"), "rt_err_not_vec"], vec![sym("ret")], vec![sym("lbl"), "rt_sb_stack_err"], vec![sym("ret")], vec![sym("lbl"), "rt_err_catch_depth"], vec![sym("ret")], vec![sym("lbl"), "rt_arena_unwind_to"], vec![sym("ret")], vec![sym("lbl"), "rt_arena_unwind_to_depth"], vec![sym("ret")], vec![sym("lbl"), "rt_b_vec"], vec![sym("ret")], vec![sym("lbl"), "rt_fatal_str"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_file_arg"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_aln_file_arg"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_aln_manifest"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_env_telemetry"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_validate_flags"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_run_repl"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_run_comp_daemon"], vec![sym("ret")], vec![sym("lbl"), "rt_cli_emit_result"], vec![sym("ret")], vec![sym("lbl"), "rt_print_profile"], vec![sym("ret")], vec![sym("lbl"), "rt_w2s_jit_cli_exec"], vec![sym("ret")], vec![sym("lbl"), "rt_w2s_jit_cli_cleanup"], vec![sym("ret")]];
    let tr_elf = xa_be_a64_emit_elf(xa_append_fast(tr_ir, tr_stubs), xa_append_fast(xa_be_a64_rt_data_for(None), vec![vec![sym("lbl"), "xa_exports_table"], vec![sym("u64"), 0], vec![sym("u64"), 0], vec![sym("u64"), 0], vec![sym("lbl"), "xa_prof_table"], vec![sym("u64"), 0]]), 0);
    let shk_u_pr = xa_air_parse_str("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))");
    let shk_u = (if al_truthy(head(shk_u_pr)) { tail(shk_u_pr) } else { panic!("{}", "shk_u parse") });
    let shk_rt = xa_be_a64_shake_rt_fns(shk_u, xa_air_rt_core_mod("aarch64"), None);
    let shk_fns = xa_air_mod_funcs(shk_rt);
    let m4b_ok = (if al_truthy(m4b_sys_ok) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_al, sym("stp-pre"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_al, sym("sub-i"))) { (if al_truthy(head(xa_be_a64_check_ir_opts(ir_al, None, 0, None))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("mrs-ctr-el0"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("dc-cvau"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("dsb-ish"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("ic-ivau"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("isb"))) { (if al_truthy(head(xa_be_a64_check_ir_opts(ir_fl, None, 0, None))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_sy, sym("svc"))) { (if al_truthy(head(xa_be_a64_check_ir_opts(ir_sy, None, 0, None))) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard_chk")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo_vec")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_clone_thread")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_jit_invoke_tramp")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_sb_longjmp")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_b_xa_try")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_try_catch")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_unwind_return")) { (if (head(tr_elf) > 65536) { (if al_truthy(nth(3, xa_be_a64_rt_abi("rt_b_i64_vec_ref"))) { (if (nth(1, xa_be_a64_rt_abi("rt_call_clo_vec")) == 2) { (if (nth(1, xa_be_a64_rt_abi("rt_clone_thread")) == 4) { (if (nth(1, xa_be_a64_rt_abi("rt_jit_invoke_tramp")) == 7) { (if (nth(1, xa_be_a64_rt_abi("rt_sb_longjmp")) == 1) { (if (!(xa_air_rt_find_fn(shk_fns, "rt_b_cons")).is_none()) { (if (!(xa_air_rt_find_fn(shk_fns, "rt_gc_run")).is_none()) { (if (xa_air_rt_find_fn(shk_fns, "rt_b_reverse")).is_none() { (if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("movz"), 17, 65520, 0])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("movk"), 17, 253, 1])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("str-x"), 17, 16, 4040])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("mov-rr"), 17, 31])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("cmp-r"), 16, 17])) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("cmp-r"), 16, 31])))) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_nomv")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_stk_ok")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_cli_chk_raw")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(xa_be_a64_rt_data_for(None), "rt_opt_sbworker")) { xa_be_a64_ir_has_exact_op_p(tail(xa_be_a64_init_program_ir(cmod0, "helper", fmap)), vec![sym("bcond"), "ne", ".La_skip_top"]) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let lim_ok = (if al_truthy(xa_be_a64_mv_off_ok_p(11)) { (if (!al_truthy(xa_be_a64_mv_off_ok_p(12))) { (if al_truthy(xa_be_a64_fp_ret_count_ok_p(8)) { (if (!al_truthy(xa_be_a64_fp_ret_count_ok_p(9))) { (if al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, sym("gpr"))) { (if (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(1024, sym("gpr"))))) { (if al_truthy(xa_be_a64_extra_arg_slot_ok_p(1022, sym("simd"))) { (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, sym("simd"))))) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let er_nojit = xa_be_a64_extra_roots(cmod0, None, None);
    let er_jit = xa_be_a64_extra_roots(cmod0, None, true);
    let stubs_nj = xa_be_a64_unused_jit_cli_stubs(shk_rt);
    let gate_ok = (if (!(al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_nojit)))) { (if (!(al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_nojit)))) { (if (!(al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_nojit)))) { (if al_truthy(xa_be_a64_in_list_p("rt_cli_file_arg", er_nojit)) { (if al_truthy(xa_be_a64_in_list_p("rt_cli_aln_file_arg", er_nojit)) { (if al_truthy(xa_be_a64_in_list_p("rt_cli_emit_result", er_nojit)) { (if al_truthy(xa_be_a64_in_list_p("rt_b_format_sexp", er_nojit)) { (if al_truthy(xa_be_a64_in_list_p("rt_b_parse_lisp", er_nojit)) { (if al_truthy(xa_be_a64_in_list_p("rt_cli_args_list", er_nojit)) { (if al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_jit)) { (if al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_jit)) { (if al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_jit)) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_sandbox_worker_main")) { (if al_truthy(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_exec")) { xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_cleanup") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let rx_vm = map_put(map_put(map_put(HashMap::new(), "v", 2), "i", 1), "b", 0);
    let rx_lm = map_put(map_put(map_put(HashMap::new(), 2, "x2"), 1, "x1"), 0, "x0");
    let rx_l64 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), vec![vec![sym("imm-type"), "i64"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 8], vec![sym("imm-i"), 0]], "i64", rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let rx_l32 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), vec![vec![sym("imm-type"), "i32"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 4], vec![sym("imm-i"), 0]], "i32", rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let rx_l1 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), vec![vec![sym("imm-type"), "i64"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 1], vec![sym("imm-i"), 0]], "i64", rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let rx_lf64 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("fpr"), 0), vec![vec![sym("imm-type"), "f64"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 8], vec![sym("imm-i"), 0]], "f64", rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let rx_s64 = reverse(nth(0, xa_be_a64_emit_storex(vec![vec![sym("imm-type"), "i64"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 8], vec![sym("imm-i"), 0], vec![sym("var"), "v"]], HashMap::new(), rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let rx_s32 = reverse(nth(0, xa_be_a64_emit_storex(vec![vec![sym("imm-type"), "i32"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 4], vec![sym("imm-i"), 0], vec![sym("var"), "v"]], HashMap::new(), rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let rx_d16 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), vec![vec![sym("imm-type"), "i64"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 8], vec![sym("imm-i"), 16]], "i64", rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let rx_sc3 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), vec![vec![sym("imm-type"), "i64"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 3], vec![sym("imm-i"), 0]], "i64", rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let shift_b = vec![sym("var"), "b"];
    let shift_d = cons(sym("gpr"), 2);
    let shift_5 = vec![sym("imm-i"), 5];
    let shift_st = vec![None, None, cmod0];
    let shift_ok = ((head(xa_be_a64_emit_shift("shl", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, HashMap::new(), shift_st)) == vec![vec![sym("ubfm"), 2, 0, 59, 58]]) && ((head(xa_be_a64_emit_shift("shr", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, HashMap::new(), shift_st)) == vec![vec![sym("ubfm"), 2, 0, 5, 63]]) && ((head(xa_be_a64_emit_shift("sar", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, HashMap::new(), shift_st)) == vec![vec![sym("sbfm"), 2, 0, 5, 63]]) && ((head(xa_be_a64_emit_shift("sar", "i8", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, HashMap::new(), shift_st)) == vec![vec![sym("sbfm"), 2, 2, 0, 7], vec![sym("sbfm"), 2, 2, 5, 63], vec![sym("sbfm"), 2, 2, 0, 7], vec![sym("mov-rr"), 2, 0]]) && (head(xa_be_a64_emit_shift("shl", "i64", shift_d, shift_b, vec![sym("imm-i"), 64], rx_lm, rx_vm, mfr, HashMap::new(), shift_st)) == vec![vec![sym("mov-rr"), 2, 0]])))));
    let rx_ok = (if (xa_be_a64_inst_word(vec![sym("ldr-rx"), 0, 1, 2, 1], 0, HashMap::new()) == 4167202848) { (if (xa_be_a64_inst_word(vec![sym("ldrsw-rx"), 0, 1, 2, 1], 0, HashMap::new()) == 3097655328) { (if (xa_be_a64_inst_word(vec![sym("str-rx"), 0, 1, 2, 0], 0, HashMap::new()) == 4163004448) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l64, vec![sym("ldr-rx"), 2, 0, 1, 1])) { (if (xa_list_len(rx_l64) == 1) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l32, vec![sym("ldrsw-rx"), 2, 0, 1, 1])) { (if (xa_be_a64_ir_count_op_loop(rx_l32, sym("sbfm"), 0) == 0) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l1, vec![sym("ldr-rx"), 2, 0, 1, 0])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_lf64, vec![sym("ldr-rd"), 0, 0, 1, 1])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_s64, vec![sym("str-rx"), 2, 0, 1, 1])) { (if (xa_list_len(rx_s64) == 1) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_s32, vec![sym("str-rw"), 2, 0, 1, 1])) { (if (xa_list_len(rx_s32) == 1) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_d16, vec![sym("add-i"), 16, 0, 16])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_d16, vec![sym("ldr-rx"), 2, 16, 1, 1])) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(rx_sc3, sym("ldr-rx"))))) { (if al_truthy(head(xa_be_a64_check_ir_opts(cons(vec![sym("lbl"), "f"], xa_append_fast(rx_l64, vec![vec![sym("ret")]])), None, 0, true))) { (if al_truthy(head(xa_be_a64_check_ir_opts(cons(vec![sym("lbl"), "f"], xa_append_fast(rx_l32, vec![vec![sym("ret")]])), None, 0, true))) { head(xa_be_a64_check_ir_opts(cons(vec![sym("lbl"), "f"], xa_append_fast(rx_s64, vec![vec![sym("ret")]])), None, 0, true)) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let cbz_lbls = map_put(HashMap::new(), "t", cons(4194488, true));
    let w_cbz = xa_be_a64_inst_word(vec![sym("cbz"), 0, "t"], 4194480, cbz_lbls);
    let w_cbnz = xa_be_a64_inst_word(vec![sym("cbnz"), 1, "t"], 4194480, cbz_lbls);
    let w_cbz_far = xa_be_a64_cbz_far_words(None, 0, "t", 4194480, cbz_lbls);
    let bad_cbz = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("cbz"), 31, "f"], vec![sym("ret")]], None, 0, true);
    let widen_cbz = xa_be_a64_layout_code_fixpoint(vec![vec![sym("lbl"), "s"], vec![sym("cbz"), 0, "far"], vec![sym("zeros"), 1048580], vec![sym("lbl"), "far"], vec![sym("ret")]], 0, 0);
    let rt_full_pr = xa_air_rt_full_mod_and_lbl_map("aarch64");
    let rt_shk_pr = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", shk_u, None, None);
    let r3_src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= ((h i64) (ov b1)) (l.mul.ovf x (i 3)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))";
    let r3_pr = xa_air_parse_str(r3_src);
    let r3_mod = (if al_truthy(head(r3_pr)) { tail(r3_pr) } else { panic!("{}", concat("r3 parse: ", tail(r3_pr))) });
    let r3_fmap = map_put(map_put(map_put(map_put(map_put(HashMap::new(), "mem_ops", vec!["xfn_mem_ops", "xclo_mem_ops", 3]), "tbz_demo", vec!["xfn_tbz_demo", "xclo_tbz_demo", 2]), "leaf_mulh", vec!["xfn_leaf_mulh", "xclo_leaf_mulh", 2]), "leaf_need_frame", vec!["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2]), "leaf_ok", vec!["xfn_leaf_ok", "xclo_leaf_ok", 3]);
    let r3_cr = xa_be_a64_compile_mod_opts(r3_mod, r3_fmap, cmod0, None, true);
    let _r3_chk = (if al_truthy(xa_air_err_p(r3_cr)) { panic!("{}", tail(r3_cr)) } else { None });
    let r3_irs = nth(0, tail(r3_cr));
    let ir_leaf_ok = nth(0, r3_irs);
    let ir_leaf_fr = nth(1, r3_irs);
    let ir_leaf_mulh = nth(2, r3_irs);
    let ir_tbz = nth(3, r3_irs);
    let ir_mem = nth(4, r3_irs);
    let lf_fn = nth(1, xa_air_mod_funcs(r3_mod));
    let lf_2p = xa_be_a64_compile_fn_opts(lf_fn, r3_fmap, HashMap::new(), cmod0, None, true);
    let lf_id_2p = xa_cmod_xcmid(nth(1, tail(lf_2p)));
    let ir_helper = nth(0, irs);
    let skip_forms = vec![vec![sym("lbl"), "s"], vec![sym("bcond"), "eq", "e"], vec![sym("zeros"), 4096], vec![sym("lbl"), "e"], vec![sym("ret")]];
    let skip_lay = xa_be_a64_layout_code_fixpoint(skip_forms, 0, 0);
    let w_tbz = xa_be_a64_inst_word(vec![sym("tbz"), 0, 3, "t"], 4194480, cbz_lbls);
    let w_tbnz = xa_be_a64_inst_word(vec![sym("tbnz"), 1, 35, "t"], 4194480, cbz_lbls);
    let w_tbz_far = xa_be_a64_tbz_far_words(None, 0, 3, "t", 4194480, cbz_lbls);
    let bad_tbz = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("tbz"), 0, 64, "f"], vec![sym("ret")]], None, 0, true);
    let bad_numlbl = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("b"), 999999], vec![sym("ret")]], None, 0, true);
    let widen_tbz = xa_be_a64_layout_code_fixpoint(vec![vec![sym("lbl"), "s"], vec![sym("tbz"), 0, 3, "far"], vec![sym("zeros"), 32772], vec![sym("lbl"), "far"], vec![sym("ret")]], 0, 0);
    let lbl_new_r = xa_be_a64_new_lbl(".Ltst_", vec![None, None, cmod0]);
    let blk_lbl_r = xa_be_a64_alloc_blk_lbls(0, 2, HashMap::new(), cmod0);
    let xao_tbz_loc = xa_be_a64_enc_text_xao(vec![vec![sym("lbl"), "fn_t"], vec![sym("lbl"), 12345], vec![sym("tbz"), 0, 3, 12345], vec![sym("ret")]]);
    let xao_tbz_ext = xa_be_a64_enc_text_xao(vec![vec![sym("lbl"), "fn_e"], vec![sym("tbnz"), 1, 33, "ext_tgt"], vec![sym("ret")]]);
    let mh_vm = map_put(map_put(map_put(HashMap::new(), "b", 2), "a", 1), "d", 0);
    let mh_lm = map_put(map_put(map_put(HashMap::new(), 2, vec![sym("raw-slot"), 2]), 1, vec![sym("raw-slot"), 1]), 0, vec![sym("raw-slot"), 0]);
    let mh_fr = vec![sym("a64-frame"), None, None, 0, 0, 0, 0, None, None, None, None, map_put(map_put(map_put(HashMap::new(), 2, -32), 1, -24), 0, -16), -48, -64, -80, -96, 96, HashMap::new(), None, HashMap::new(), None, 0, 0, HashMap::new(), None, HashMap::new()];
    let mh_ctx = vec![fmap, HashMap::new(), mh_lm, mh_vm, mh_fr, None, HashMap::new(), HashMap::new(), HashMap::new(), None];
    let mh_ins = xa_air_mk_inst(vec![vec!["d", "i64"]], "l.umulh", vec![vec![sym("var"), "a"], vec![sym("var"), "b"]], None, None, None);
    let mh_ir = reverse(nth(0, xa_be_a64_lower_inst(mh_ins, 0, mfn, mh_ctx, vec![None, None, cmod0])));
    let mir_no_hnd = xa_be_a64_build_mir(nth(0, xa_air_mod_funcs(r3_mod)), xa_air_ra_target_a64());
    let mir_w_hnd = xa_be_a64_build_mir(nth(4, xa_air_mod_funcs(lmod)), xa_air_ra_target_a64());
    let r4_ok = (if al_eq(nth(2, skip_lay), skip_forms) { (if numberp(head(lbl_new_r)) { (if numberp(head(blk_lbl_r).get(0)) { (if numberp(head(blk_lbl_r).get(1)) { (if (nth(2, xao_tbz_loc) == vec![cons("fn_t", 0)]) { (if (nth(3, xao_tbz_loc)).is_none() { (if (nth(3, xao_tbz_ext) == vec![vec!["TEXT_REL_A64_JUMP26", 4, "ext_tgt"]]) { (if head(bad_tbz).is_none() { (if head(bad_numlbl).is_none() { (if (w_tbz == 907542592) { (if (w_tbnz == 3071803457) { (if (head(w_tbz_far) == 924319808) { (if (tail(w_tbz_far) == 335544321) { (if al_truthy(xa_be_a64_ir_has_op_p(nth(2, widen_tbz), sym("tbz-far"))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stp-pre"))))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("smulh"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("umulh"))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stur-x"))))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("ldur-x"), 16, 29, -24])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("ldur-x"), 17, 29, -32])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("umulh"), 16, 16, 17])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("stur-x"), 16, 29, -16])) { (if (xa_list_len(mh_ir) == 4) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("stur-x"), 11, 29, -48])))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, vec![sym("str-x"), 31, 28, 224])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_helper, vec![sym("str-x"), 16, 28, 224])) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_helper, sym("stp-off"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_helper, sym("ldp-off"))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("and-bm"))))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbnz"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbz"))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("movz"), 21, 64, 1])) { ((!(nth(0, mir_no_hnd)).is_none()) && (!(nth(0, mir_w_hnd)).is_none())) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let r3_ok = (if (w_cbz == 3019898944) { (if (w_cbnz == 3036676161) { (if (head(w_cbz_far) == 3036676160) { (if (tail(w_cbz_far) == 335544321) { (if head(bad_cbz).is_none() { (if al_truthy(xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far"))) { (if tail(rt_full_pr).contains_key("rt_call_clo_vec") { (if (!(xa_air_rt_find_fn(xa_air_mod_funcs(head(rt_shk_pr)), "rt_b_cons")).is_none()) { (if tail(rt_shk_pr).contains_key("rt_gc_entry") { (if (!(al_truthy(xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre"))))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre"))))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre"))) { (if (lf_id_2p == (xa_cmod_xcmid(cmod0) + 3)) { (if al_truthy(al_or(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbz")), || xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbnz")))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("csel"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel"))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, vec![sym("csel"), 2, 16, 31, "ne"])) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-x"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("str-x"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("cbz"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("subs-i"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-b"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("str-b"))) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_b_lt")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_b_gt")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_b_le")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_b_ge")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_b_num_eq")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_b_nth")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_f64_both")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_big_cmp_abs")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_el_core")) { (if al_truthy(xa_be_a64_rt_nogc_p("rt_ryu_ent_mv")) { ((!al_truthy(xa_be_a64_rt_nogc_p("rt_b_int"))) && ((!al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_to_int"))) && ((!al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_to_number"))) && ((!al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_ref"))) && (!al_truthy(xa_be_a64_rt_nogc_p("rt_b_elt"))))))) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let sb_tr_ir = xa_be_a64_tramp_sb_ir();
    let ir_clo = nth(4, irs);
    let abi_f64str = xa_be_a64_rt_abi("rt_f64_to_str_raw");
    let bm0 = xa_be_a64_encode_bitmask(6148914691236517205);
    let imm_bm0 = reverse(xa_be_a64_emit_imm64_onto(0, 6148914691236517205, None));
    let peep_in = vec![vec![sym("lbl"), "fn"], vec![sym("mov-rr"), 0, 0], vec![sym("add-i"), 1, 1, 0], vec![sym("sub-i"), 2, 2, 0], vec![sym("b"), 10], vec![sym("lbl"), 10], vec![sym("stur-x"), 2, 29, -16], vec![sym("ldur-x"), 3, 29, -16], vec![sym("mov-rr"), 3, 2], vec![sym("mov-rr"), 2, 3], vec![sym("stur-x"), 4, 29, -24], vec![sym("ldur-x"), 4, 29, -24], vec![sym("stur-x"), 31, 29, -16], vec![sym("ldur-x"), 0, 29, -16], vec![sym("ret")]];
    let peep_out = xa_be_a64_peephole(peep_in);
    let sd16_ir = reverse(nth(0, xa_be_a64_emit_storex(vec![vec![sym("imm-type"), "i64"], vec![sym("var"), "b"], vec![sym("var"), "i"], vec![sym("imm-i"), 8], vec![sym("imm-i"), 16], vec![sym("var"), "v"]], HashMap::new(), rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let ovf_add_r = xa_be_a64_emit_alu_ovf_core(sym("add-ovf"), cons(sym("gpr"), 0), None, None, vec![sym("var"), "b"], vec![sym("imm-i"), 42], rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0]);
    let addc_neg_r = xa_be_a64_emit_alu_ovf_core(sym("add-c"), cons(sym("gpr"), 0), None, None, vec![sym("var"), "b"], vec![sym("imm-i"), -1], rx_lm, rx_vm, mfr, HashMap::new(), vec![None, None, cmod0]);
    let fma_vm = map_put(map_put(map_put(map_put(HashMap::new(), "c", 3), "b", 2), "a", 1), "d", 0);
    let fma_lm = map_put(map_put(map_put(map_put(HashMap::new(), 3, vec![sym("raw-slot"), 0]), 2, "d2"), 1, "d1"), 0, "d0");
    let fma_ir = reverse(nth(0, xa_be_a64_emit_fma(cons(sym("gpr"), -1), "f64", vec![sym("var"), "a"], vec![sym("var"), "b"], vec![sym("var"), "c"], fma_lm, fma_vm, mfr, HashMap::new(), vec![None, None, cmod0])));
    let r5_src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))";
    let r5_pr = xa_air_parse_str(r5_src);
    let r5_mod = (if al_truthy(head(r5_pr)) { tail(r5_pr) } else { panic!("{}", concat("r5 parse: ", tail(r5_pr))) });
    let r5_fmap = map_put(map_put(map_put(map_put(map_put(HashMap::new(), "r5_trap_leaf", vec!["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1]), "r5_f64str", vec!["xfn_r5_f64str", "xclo_r5_f64str", 1]), "r5_mcp_big", vec!["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2]), "r5_mcp24", vec!["xfn_r5_mcp24", "xclo_r5_mcp24", 2]), "r5_tst", vec!["xfn_r5_tst", "xclo_r5_tst", 1]);
    let r5_cr = xa_be_a64_compile_mod_opts(r5_mod, r5_fmap, cmod0, None, true);
    let _r5_chk = (if al_truthy(xa_air_err_p(r5_cr)) { panic!("{}", tail(r5_cr)) } else { None });
    let r5_irs = nth(0, tail(r5_cr));
    let ir_r5_tst = nth(0, r5_irs);
    let ir_r5_mcp = nth(1, r5_irs);
    let ir_r5_mcp_big = nth(2, r5_irs);
    let ir_r5_f64 = nth(3, r5_irs);
    let ir_r5_trap = nth(4, r5_irs);
    let shk_f64 = xa_be_a64_shake_rt_fns(r5_mod, xa_air_rt_full_mod("aarch64"), None);
    let r1_src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))";
    let r1_pr = xa_air_parse_str(r1_src);
    let r1_mod = (if al_truthy(head(r1_pr)) { tail(r1_pr) } else { panic!("{}", concat("r1 parse: ", tail(r1_pr))) });
    let r1_fmap = map_put(map_put(map_put(map_put(HashMap::new(), "r1_udiv32", vec!["xfn_r1_udiv32", "xclo_r1_udiv32", 2]), "r1_urem16", vec!["xfn_r1_urem16", "xclo_r1_urem16", 2]), "r1_udiv8", vec!["xfn_r1_udiv8", "xclo_r1_udiv8", 2]), "r1_cret", vec!["xfn_r1_cret", "xclo_r1_cret", 2]);
    let r1_cr = xa_be_a64_compile_mod_opts(r1_mod, r1_fmap, cmod0, None, true);
    let _r1_chk = (if al_truthy(xa_air_err_p(r1_cr)) { panic!("{}", tail(r1_cr)) } else { None });
    let r1_irs = nth(0, tail(r1_cr));
    let ir_r1_cr = nth(0, r1_irs);
    let ir_r1_u8 = nth(1, r1_irs);
    let ir_r1_r16 = nth(2, r1_irs);
    let ir_r1_u32 = nth(3, r1_irs);
    let r1_auw_idx = xa_be_a64_ir_index_exact(ir_r1_cr, vec![sym("bl"), "rt_arena_unwind_to"], 0);
    let r1_mvc_idx = xa_be_a64_ir_index_exact(ir_r1_cr, vec![sym("str-x"), 16, 28, 216], 0);
    let r1_mvm_idx = xa_be_a64_ir_index_exact(ir_r1_cr, vec![sym("str-x"), 16, 28, 224], 0);
    let wb_only_pr = xa_air_parse_str("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))");
    let wb_only_mod = (if al_truthy(head(wb_only_pr)) { tail(wb_only_pr) } else { panic!("{}", concat("wb parse: ", tail(wb_only_pr))) });
    let wb_only_refs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(wb_only_mod), None);
    let r1_ok = (if (r1_auw_idx >= 0) { (if (r1_auw_idx < r1_mvc_idx) { (if (r1_auw_idx < r1_mvm_idx) { (if al_truthy(xa_be_a64_in_list_p("rt_rem_slot", wb_only_refs)) { ((xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) >= 0) && ((xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u8, sym("sbfm"), 0)) && ((xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) >= 0) && ((xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) < xa_be_a64_ir_index_op(ir_r1_r16, sym("sbfm"), 0)) && ((xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) >= 0) && (xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u32, sym("sbfm"), 0))))))) } else { None }) } else { None }) } else { None }) } else { None });
    let btbl_a64 = xa_be_a64_x86data_to_a64_loop(vec![vec![0, "xa_exports_table"], vec![46, 0], vec![46, 1112817986], vec![46, 0]], None);
    let pk_sst = xa_be_a64_stream_add_fn_ir(vec![vec![sym("lbl"), "_start"], vec![sym("lbl"), 1], vec![sym("adr-lbl"), 0, "msg"], vec![sym("cbz"), 0, 1], vec![sym("bcond"), "eq", "ext_miss"], vec![sym("movz"), 8, 93, 0], vec![sym("svc"), 0]], 0, xa_be_a64_stream_new(0, None));
    let pk_ch0 = xa_be_a64_stream_finish_chunk(pk_sst);
    let pk_ch1 = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(vec![vec![sym("lbl"), "ext_miss"], vec![sym("ret")]], 0, xa_be_a64_stream_new(0, None)));
    let pk_elf = xa_be_a64_par_merge_packed(vec![pk_ch0, pk_ch1], vec![vec![sym("lbl"), "msg"], vec![sym("bytes"), "ok"], vec![sym("zeros"), 6]], 0);
    let r5_ok = (if al_truthy(xa_be_a64_packed_far_unconditional_selftest()) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("ldur-x"), 0, 29, -240])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("bl"), "rt_arena_unwind_to_depth"])) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("bl"), "rt_arena_unwind_to"])))) { (if al_truthy(xa_be_a64_in_list_p("rt_arena_unwind_to_depth", er_nojit)) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_clo, vec![sym("blr"), 16])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_clo, vec![sym("bl"), "rt_call_clo"])) { (if (nth(1, abi_f64str) == 1) { (if (nth(2, abi_f64str)).is_none() { (if (nth(3, abi_f64str) == true) { (if (!(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_f64_to_str_raw")).is_none()) { (if (!(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_ryu_format")).is_none()) { (if (xa_be_a64_inst_word(vec![sym("madd"), 0, 1, 2, 3], 0, HashMap::new()) == 2600602656) { (if (!bm0.is_none()) { (if (nth(0, bm0) == 0) { (if (xa_list_len(imm_bm0) == 1) { (if al_truthy(xa_be_a64_ir_has_op_p(imm_bm0, sym("orr-bm0"))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("mov-rr"), 3, 2])) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("mov-rr"), 0, 0])))) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("mov-rr"), 2, 3])))) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("add-i"), 1, 1, 0])))) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("b"), 10])))) { (if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("ldur-x"), 4, 29, -24])))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("stur-x"), 31, 29, -16])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("ldur-x"), 0, 29, -16])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(sd16_ir, vec![sym("add-i"), 16, 0, 16])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(sd16_ir, vec![sym("str-rx"), 2, 16, 1, 1])) { (if al_truthy(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(ovf_add_r))), sym("adds-i"))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(addc_neg_r))), sym("subs-i"))))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(fma_ir, sym("stur-d"))))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(fma_ir, vec![sym("fmadd-d"), 30, 1, 2, 30])) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("tst-bm"))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("and-bm"))))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldp-off"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("stp-off"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldr-x"))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("str-x"))) { (if (!(al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("cmp-i"))))) { (if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp_big, sym("cmp-i"))) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_f64, vec![sym("bl"), "rt_f64_to_str_raw"])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("stp-pre"), 29, 30, 31, -2])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("mov-rr"), 29, 31])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("bl"), "rt_err_i64_val"])) { (if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("brk"), 0])) { (if (!(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_print_backtrace")).is_none()) { (if (!(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_any")).is_none()) { (if (!(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_tbl")).is_none()) { (if (nth(2, btbl_a64) == vec![sym("u64"), 1112817986]) { (if (head(pk_elf) > 65536) { r1_ok } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))");
    let bj_mod = (if al_truthy(head(bj_pr)) { tail(bj_pr) } else { panic!("{}", concat("a64 bj parse: ", tail(bj_pr))) });
    let bj_fmap = map_put(HashMap::new(), "bj_bug", vec!["xfn_bj_bug", "xclo_bj_bug", 2]);
    let bj_cr = xa_be_a64_compile_mod_opts(bj_mod, bj_fmap, cmod0, None, true);
    let bj_ir = (if al_truthy(xa_air_err_p(bj_cr)) { None } else { nth(0, nth(0, tail(bj_cr))) });
    let fl_peep = xa_be_a64_peephole(vec![vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "eq", 10], vec![sym("mov-rr"), 2, 3], vec![sym("csel"), 2, 1, 0, "eq"], vec![sym("lbl"), 10]]);
    let adv_ok = (if (!al_truthy(xa_air_err_p(bj_cr))) { (if al_truthy(xa_be_a64_ir_has_op_p(bj_ir, sym("cset"))) { xa_be_a64_ir_has_exact_op_p(fl_peep, vec![sym("cmp-i"), 0, 0]) } else { None }) } else { None });
    if (al_truthy(xa_be_a64_far_unconditional_selftest()) && al_truthy(xa_be_a64_neon_selftest()) && head(bad_chk).is_none() && head(bad_big).is_none() && head(bad_stl).is_none() && head(bad_ord).is_none() && al_truthy(m4b_ok) && al_truthy(lim_ok) && al_truthy(gate_ok) && al_truthy(rx_ok) && al_truthy(shift_ok) && al_truthy(r3_ok) && al_truthy(r4_ok) && al_truthy(r5_ok) && al_truthy(adv_ok)) {
        true
    } else {
        panic!("{}", concat("a64 selftest failed: ", format_sexp(vec![sym("m4b"), m4b_ok, sym("lim"), lim_ok, sym("gate"), gate_ok, sym("rx"), rx_ok, sym("shift"), shift_ok, sym("r3"), r3_ok, sym("r4"), r4_ok, sym("r5"), r5_ok, sym("wcbz"), w_cbz, sym("wcbnz"), w_cbnz, sym("wcfar"), w_cbz_far, sym("badcbz"), head(bad_cbz), sym("widen"), xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far")), sym("reg-stp"), xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre")), sym("leaf-stp"), xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre")), sym("lfr-stp"), xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre")), sym("lfid"), lf_id_2p, sym("c0id"), xa_cmod_xcmid(cmod0), sym("arith-csel"), xa_be_a64_ir_has_op_p(ir_arith, sym("csel")), sym("leaf-csel"), xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel")), sym("leaf-ir"), ir_leaf_ok, sym("mem-ir"), ir_mem, sym("w64"), xa_be_a64_inst_word(vec![sym("ldr-rx"), 0, 1, 2, 1], 0, HashMap::new()), sym("w32"), xa_be_a64_inst_word(vec![sym("ldrsw-rx"), 0, 1, 2, 1], 0, HashMap::new()), sym("ws64"), xa_be_a64_inst_word(vec![sym("str-rx"), 0, 1, 2, 0], 0, HashMap::new()), sym("l64"), rx_l64, sym("l32"), rx_l32, sym("l1"), rx_l1, sym("lf64"), rx_lf64, sym("s64"), rx_s64, sym("s32"), rx_s32, sym("d16"), rx_d16, sym("sc3"), rx_sc3])));
    }
}

