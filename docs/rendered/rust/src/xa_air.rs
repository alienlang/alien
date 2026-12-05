// [Alien pure view (rust) | 546 fns, 0 structs | 0 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;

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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of AIR identifiers, names, tokens, or verifier diagnostic messages.
pub type XaAirStrList = Vec<String>;

/// List of AIR integer block IDs or indices.
pub type XaAirIntList = Vec<i64>;

/// String-to-string AIR lookup map alias.
pub type XaAirStrMap = HashMap<String, String>;

/// String-to-integer AIR index map alias (e.g., block-name to block-ID maps).
pub type XaAirIdMap = HashMap<String, i64>;

/// String membership set alias for AIR passes.
pub type XaAirSet = HashMap<String, bool>;

/// Integer membership set alias for AIR CFG and verifier passes.
pub type XaAirIntSet = HashMap<i64, bool>;

/// Pair of fixnum integers for AIR bounds and counts.
pub type XaAirIntPair = (i64, i64);

/// Tagged AIR parse/verify result pair: `(t . val)` on success, `(nil . msg)` on error.
pub type XaAirRes = (Val, Val);

/// Checked unary mapping function type for AIR list transformers.
pub type XaAirMapper<A, B> = Box<dyn Fn(A) -> B>;

/// Wraps a successful AIR parse or verification result in a (t . value) pair.
pub fn xa_air_ok(v: Val) -> XaAirRes {
    cons(true, v)
}

/// Constructs a tagged AIR error result (nil . msg) for uniform failure propagation.
pub fn xa_air_err(msg: Val) -> XaAirRes {
    cons(None, msg)
}

/// Tests whether an AIR result pair represents an error (car is nil).
pub fn xa_air_err_p(res: XaAirRes) -> bool {
    head(res).is_none()
}

/// Converts a Lisp list into a fixed-length vector, handling the empty-list case. Lists of up to 16 elements build the
/// vector with one direct `vec` call: `apply` on the variadic `vec` walks the list twice and allocates twice.
pub fn xa_air_list_to_vec(xs: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        vec![]
    } else {
        let t1 = tail(xs);
        if t1.is_none() {
            vec![head(xs)]
        } else {
            let t2 = tail(t1);
            if t2.is_none() {
                vec![head(xs), head(t1)]
            } else {
                let t3 = tail(t2);
                if t3.is_none() {
                    vec![head(xs), head(t1), head(t2)]
                } else {
                    let t4 = tail(t3);
                    if t4.is_none() {
                        vec![head(xs), head(t1), head(t2), head(t3)]
                    } else {
                        let t5 = tail(t4);
                        if t5.is_none() {
                            vec![head(xs), head(t1), head(t2), head(t3), head(t4)]
                        } else {
                            let t6 = tail(t5);
                            if t6.is_none() {
                                vec![head(xs), head(t1), head(t2), head(t3), head(t4), head(t5)]
                            } else {
                                let t7 = tail(t6);
                                if t7.is_none() {
                                    vec![head(xs), head(t1), head(t2), head(t3), head(t4), head(t5), head(t6)]
                                } else if tail(t7).is_none() {
                                    vec![head(xs), head(t1), head(t2), head(t3), head(t4), head(t5), head(t6), head(t7)]
                                } else {
                                    xa_air_list_to_vec_long(xs, tail(t7))
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// xa-air-list-to-vec for a list of more than 8 elements (`t8`: the cell of its ninth): one direct `vec` call up to 16
/// elements, `apply` beyond.
pub fn xa_air_list_to_vec_long(xs: Vec<Val>, t8: Val) -> Vec<Val> {
    let c1 = tail(xs);
    let c2 = tail(c1);
    let c3 = tail(c2);
    let c4 = tail(c3);
    let c5 = tail(c4);
    let c6 = tail(c5);
    let c7 = tail(c6);
    let t9 = tail(t8);
    if t9.is_none() {
        vec![head(xs), head(c1), head(c2), head(c3), head(c4), head(c5), head(c6), head(c7), head(t8)]
    } else {
        let t10 = tail(t9);
        if t10.is_none() {
            vec![
                head(xs),
                head(c1),
                head(c2),
                head(c3),
                head(c4),
                head(c5),
                head(c6),
                head(c7),
                head(t8),
                head(t9)
            ]
        } else {
            let t11 = tail(t10);
            if t11.is_none() {
                vec![
                    head(xs),
                    head(c1),
                    head(c2),
                    head(c3),
                    head(c4),
                    head(c5),
                    head(c6),
                    head(c7),
                    head(t8),
                    head(t9),
                    head(t10)
                ]
            } else {
                let t12 = tail(t11);
                if t12.is_none() {
                    vec![
                        head(xs),
                        head(c1),
                        head(c2),
                        head(c3),
                        head(c4),
                        head(c5),
                        head(c6),
                        head(c7),
                        head(t8),
                        head(t9),
                        head(t10),
                        head(t11)
                    ]
                } else {
                    let t13 = tail(t12);
                    if t13.is_none() {
                        vec![
                            head(xs),
                            head(c1),
                            head(c2),
                            head(c3),
                            head(c4),
                            head(c5),
                            head(c6),
                            head(c7),
                            head(t8),
                            head(t9),
                            head(t10),
                            head(t11),
                            head(t12)
                        ]
                    } else {
                        let t14 = tail(t13);
                        if t14.is_none() {
                            vec![
                                head(xs),
                                head(c1),
                                head(c2),
                                head(c3),
                                head(c4),
                                head(c5),
                                head(c6),
                                head(c7),
                                head(t8),
                                head(t9),
                                head(t10),
                                head(t11),
                                head(t12),
                                head(t13)
                            ]
                        } else {
                            let t15 = tail(t14);
                            if t15.is_none() {
                                vec![
                                    head(xs),
                                    head(c1),
                                    head(c2),
                                    head(c3),
                                    head(c4),
                                    head(c5),
                                    head(c6),
                                    head(c7),
                                    head(t8),
                                    head(t9),
                                    head(t10),
                                    head(t11),
                                    head(t12),
                                    head(t13),
                                    head(t14)
                                ]
                            } else if tail(t15).is_none() {
                                vec![
                                    head(xs),
                                    head(c1),
                                    head(c2),
                                    head(c3),
                                    head(c4),
                                    head(c5),
                                    head(c6),
                                    head(c7),
                                    head(t8),
                                    head(t9),
                                    head(t10),
                                    head(t11),
                                    head(t12),
                                    head(t13),
                                    head(t14),
                                    head(t15)
                                ]
                            } else {
                                apply(vec, xs)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Tail-recursively maps a unary function over a list into an accumulator, preserving order.
pub fn xa_air_map_list_loop<A, B>(f: XaAirMapper<A, B>, xs: Vec<A>, acc: Vec<B>) -> Vec<B> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_map_list_loop(f, tail(xs), cons(f(head(xs)), acc))
    }
}

/// Validates that an S-expression is nil-terminated rather than an improper dotted pair.
pub fn xa_air_proper_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xa_air_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Normalizes a non-empty symbol or string into an AIR identifier string (downcasing strings).
pub fn xa_air_ident_str(x: Val) -> Val {
    if symbolp(x) {
        let s = symbol_to_string(x);
        if (s.len() > 0) {
            s
        } else {
            None
        }
    } else if stringp(x) {
        if (x.len() > 0) {
            string_downcase(x)
        } else {
            None
        }
    } else {
        None
    }
}

/// Extracts a valid SSA value identifier, rejecting empty names and the reserved boolean t.
pub fn xa_air_val_ident_str(x: Val) -> Val {
    let s = xa_air_ident_str(x);
    if (s.is_none() || (s == "t")) {
        None
    } else {
        s
    }
}

/// Formats a symbol name for canonical AIR printing, bar-escaping nil and t so they round-trip.
pub fn xa_air_sym_repr(s: Val) -> String {
    if (!stringp(s)) {
        xa_std_format_sexp(s)
    } else {
        let low = string_downcase(s);
        if ((low == "nil") || (low == "t")) {
            xa_std_sym_bar_esc(s, 0, s.len(), vec!["|"])
        } else {
            xa_std_sym_repr(s)
        }
    }
}

/// Tests whether an ASCII byte code is a valid hexadecimal digit (0-9, a-f, A-F).
pub fn xa_air_hex_char_p(c: i64) -> bool {
    (((c >= 48) && (c <= 57)) || (((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70))))
}

/// Tail-recursively checks that all remaining characters from the given index are hex digits.
pub fn xa_air_hex_digits_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else if al_truthy(&(xa_air_hex_char_p(al_at(s, i)))) {
        xa_air_hex_digits_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Recognizes #x... / #X... hexadecimal float bit-pattern immediates of 1 to 16 digits.
pub fn xa_air_hex_imm_p(s: String) -> bool {
    let n = s.len();
    if ((n < 3) || (n > 18)) {
        None
    } else {
        let c0 = al_at(s, 0);
        let c1 = al_at(s, 1);
        if ((c0 == 35) && ((c1 == 120) || (c1 == 88))) {
            xa_air_hex_digits_loop(s, 2, n)
        } else {
            None
        }
    }
}

/// Tail-recursively accumulates string tokens separated by single spaces in reverse order.
pub fn xa_air_join_sp_loop(xs: XaAirStrList, acc: XaAirStrList) -> String {
    if xs.is_none() {
        xa_join_rev(acc)
    } else {
        let nxt = tail(xs);
        if nxt.is_none() {
            xa_join_rev(cons(head(xs), acc))
        } else {
            xa_air_join_sp_loop(nxt, cons(" ", cons(head(xs), acc)))
        }
    }
}

/// Joins a list of string tokens with single spaces for canonical AIR rendering.
pub fn xa_air_join_sp(xs: XaAirStrList) -> String {
    if xs.is_none() {
        ""
    } else {
        xa_air_join_sp_loop(xs, None)
    }
}

/// Module: (list 'air-mod name data funcs attrs)
pub fn xa_air_mk_mod(name: Val, data: Val, funcs: Val, attrs: Val) -> Val {
    vec![sym("air-mod"), name, data, funcs, attrs]
}

/// Extracts the module name string from an air-mod record.
pub fn xa_air_mod_name(m: Val) -> Val {
    nth(1, m)
}

/// Extracts the list of static data definitions from an air-mod record.
pub fn xa_air_mod_data(m: Val) -> Val {
    nth(2, m)
}

/// Extracts the list of air-fn function records from an air-mod record.
pub fn xa_air_mod_funcs(m: Val) -> Val {
    nth(3, m)
}

/// Extracts the module-level attribute list from an air-mod record.
pub fn xa_air_mod_attrs(m: Val) -> Val {
    nth(3, (if pairp(m) { tail(m) } else { None }))
}

/// Function: (list 'air-fn name params rets effects caps blocks valtbl valord blkidx attrs)
pub fn xa_air_mk_fn(name: Val, params: Val, rets: Val, effects: Val, caps: Val, blocks: Val, valtbl: Val, valord: Val, blkidx: Val, attrs: Val) -> Val {
    vec![sym("air-fn"), name, params, rets, effects, caps, blocks, valtbl, valord, blkidx, attrs]
}

/// Extracts the function symbol name from an air-fn record.
pub fn xa_air_fn_name(f: Val) -> Val {
    nth(1, f)
}

/// Extracts the parameter specification list from an air-fn record.
pub fn xa_air_fn_params(f: Val) -> Val {
    nth(2, f)
}

/// Extracts the declared return type list from an air-fn record.
pub fn xa_air_fn_rets(f: Val) -> Val {
    nth(3, f)
}

/// Extracts the declared effect bitmask from an air-fn record.
pub fn xa_air_fn_effects(f: Val) -> Val {
    nth(3, (if pairp(f) { tail(f) } else { None }))
}

/// Extracts the declared capability bitmask from an air-fn record.
pub fn xa_air_fn_caps(f: Val) -> Val {
    let t1 = (if pairp(f) { tail(f) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    nth(3, t2)
}

/// Extracts the ordered list of air-blk basic blocks from an air-fn record.
pub fn xa_air_fn_blocks(f: Val) -> Val {
    let t1 = (if pairp(f) { tail(f) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    nth(3, t3)
}

/// Extracts the SSA value table mapping names to type and definition metadata.
pub fn xa_air_fn_valtbl(f: Val) -> Val {
    let t1 = (if pairp(f) { tail(f) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    let t4 = (if pairp(t3) { tail(t3) } else { None });
    nth(3, t4)
}

/// Extracts the canonical definition-order list of SSA value names in a function.
pub fn xa_air_fn_valord(f: Val) -> Val {
    let t1 = (if pairp(f) { tail(f) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    let t4 = (if pairp(t3) { tail(t3) } else { None });
    let t5 = (if pairp(t4) { tail(t4) } else { None });
    nth(3, t5)
}

/// Extracts the block-name-to-index map used for fast CFG target lookups.
pub fn xa_air_fn_blkidx(f: Val) -> Val {
    let t1 = (if pairp(f) { tail(f) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    let t4 = (if pairp(t3) { tail(t3) } else { None });
    let t5 = (if pairp(t4) { tail(t4) } else { None });
    let t6 = (if pairp(t5) { tail(t5) } else { None });
    nth(3, t6)
}

/// Extracts the function-level attribute list from an air-fn record.
pub fn xa_air_fn_attrs(f: Val) -> Val {
    let t1 = (if pairp(f) { tail(f) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    let t4 = (if pairp(t3) { tail(t3) } else { None });
    let t5 = (if pairp(t4) { tail(t4) } else { None });
    let t6 = (if pairp(t5) { tail(t5) } else { None });
    let t7 = (if pairp(t6) { tail(t6) } else { None });
    nth(3, t7)
}

/// Block: (list 'air-blk id name params insts term attrs). Share the immutable empty attribute tail.
pub fn xa_air_mk_blk(id: Val, name: Val, params: Val, insts: Val, term: Val, attrs: Val) -> Val {
    cons(
        sym("air-blk"),
        cons(
            id,
            cons(
                name,
                cons(params, cons(insts, cons(term, (if attrs.is_none() { vec![None] } else { vec![attrs] }))))
            )
        )
    )
}

/// Extracts the numeric block index from an air-blk record.
pub fn xa_air_blk_id(b: Val) -> Val {
    nth(1, b)
}

/// Extracts the label string from an air-blk record.
pub fn xa_air_blk_name(b: Val) -> Val {
    nth(2, b)
}

/// Extracts the block-argument (SSA phi) parameter list from an air-blk record.
pub fn xa_air_blk_params(b: Val) -> Val {
    nth(3, b)
}

/// Extracts the sequential air-inst instruction list from an air-blk record.
pub fn xa_air_blk_insts(b: Val) -> Val {
    nth(3, (if pairp(b) { tail(b) } else { None }))
}

/// Extracts the terminating air-term record that ends a basic block.
pub fn xa_air_blk_term(b: Val) -> Val {
    let t1 = (if pairp(b) { tail(b) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    nth(3, t2)
}

/// Extracts the block-level attribute list from an air-blk record.
pub fn xa_air_blk_attrs(b: Val) -> Val {
    let t1 = (if pairp(b) { tail(b) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    nth(3, t3)
}

/// Inst: (list 'air-inst dsts op args facts src attrs). Reuse absent metadata tails.
pub fn xa_air_mk_inst(dsts: Val, op: Val, args: Val, facts: Val, src: Val, attrs: Val) -> Val {
    let tail_2 = (if (!attrs.is_none()) { vec![facts, src, attrs] } else { (if (!src.is_none()) { cons(facts, cons(src, vec![None])) } else { (if (!facts.is_none()) { cons(facts, vec![None, None]) } else { vec![None, None, None] }) }) });
    cons(sym("air-inst"), cons(dsts, cons(op, cons(args, tail_2))))
}

/// Extracts the list of (name type) SSA destinations defined by an instruction.
pub fn xa_air_inst_dsts(ins: Val) -> Val {
    nth(1, ins)
}

/// Extracts the operation mnemonic string from an air-inst record.
pub fn xa_air_inst_op(ins: Val) -> Val {
    nth(2, ins)
}

/// Extracts the parsed operand list from an air-inst record.
pub fn xa_air_inst_args(ins: Val) -> Val {
    nth(3, ins)
}

/// Extracts the refinement facts attached to an instruction's result.
pub fn xa_air_inst_facts(ins: Val) -> Val {
    nth(3, (if pairp(ins) { tail(ins) } else { None }))
}

/// Extracts the optional source-location span tag from an air-inst record.
pub fn xa_air_inst_src(ins: Val) -> Val {
    let t1 = (if pairp(ins) { tail(ins) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    nth(3, t2)
}

/// Extracts the trailing (key value) attribute alist from an air-inst record.
pub fn xa_air_inst_attrs(ins: Val) -> Val {
    let t1 = (if pairp(ins) { tail(ins) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    nth(3, t3)
}

/// Term: (list 'air-term op args src attrs). Reuse absent metadata tails.
pub fn xa_air_mk_term(op: Val, args: Val, src: Val, attrs: Val) -> Val {
    let tail_2 = (if (!attrs.is_none()) { vec![src, attrs] } else { (if (!src.is_none()) { cons(src, vec![None]) } else { vec![None, None] }) });
    cons(sym("air-term"), cons(op, cons(args, tail_2)))
}

/// Extracts the terminator mnemonic string from an air-term record.
pub fn xa_air_term_op(tm: Val) -> Val {
    nth(1, tm)
}

/// Extracts the parsed operand and branch-target list from an air-term record.
pub fn xa_air_term_args(tm: Val) -> Val {
    nth(2, tm)
}

/// Extracts the optional source-location span tag from an air-term record.
pub fn xa_air_term_src(tm: Val) -> Val {
    nth(3, tm)
}

/// Extracts the trailing (key value) attribute alist from an air-term record.
pub fn xa_air_term_attrs(tm: Val) -> Val {
    nth(3, (if pairp(tm) { tail(tm) } else { None }))
}

/// Maximum object byte size (32 KiB) eligible for young-generation nursery allocation.
pub fn xa_air_young_max() -> i64 {
    32768
}

/// Maps each AIR scalar type name to its byte width (0 for b1, -1 if unknown).
pub fn xa_air_scalar_type_bytes(ty: String) -> i64 {
    if (ty == "val") {
        8
    } else if (ty == "i64") {
        8
    } else if (ty == "f64") {
        8
    } else if (ty == "ptr") {
        8
    } else if (ty == "i32") {
        4
    } else if (ty == "f32") {
        4
    } else if (ty == "i16") {
        2
    } else if (ty == "i8") {
        1
    } else if (ty == "b1") {
        0
    } else {
        -1
    }
}

/// Tests whether a scalar type is a valid SIMD vector lane element (i8..i64, f32, f64).
pub fn xa_air_vec_elem_type_p(ty: String) -> bool {
    (
        (ty == "i64") ||
        ((ty == "i32") || ((ty == "i16") || ((ty == "i8") || ((ty == "f64") || (ty == "f32")))))
    )
}

/// Validates that an AIR type is a known scalar or a (vec elem lanes) with 1..65536 lanes.
pub fn xa_air_type_valid_p(ty: Val) -> bool {
    if stringp(ty) {
        (xa_air_scalar_type_bytes(ty) >= 0)
    } else if (pairp(ty) &&
        (head(ty) == sym("vec")) &&
        pairp(tail(ty)) &&
        pairp(tail(tail(ty))) &&
        tail(tail(tail(ty))).is_none()) {
        let elem = nth(1, ty);
        let lanes = nth(2, ty);
        if stringp(elem) {
            if al_truthy(&(xa_air_vec_elem_type_p(elem))) {
                (numberp(lanes) && ((lanes >= 1) && (lanes <= 65536)))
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

/// Checks structural equality between two normalized AIR scalar or vector types.
pub fn xa_air_type_eq_p(t1: Val, t2: Val) -> bool {
    if (stringp(t1) && stringp(t2)) {
        (t1 == t2)
    } else if (pairp(t1) && pairp(t2) && (head(t1) == sym("vec")) && (head(t2) == sym("vec"))) {
        ((nth(1, t1) == nth(1, t2)) && (nth(2, t1) == nth(2, t2)))
    } else {
        None
    }
}

/// Computes the total storage size in bytes for a scalar or SIMD vector AIR type.
pub fn xa_air_type_bytes(ty: Val) -> i64 {
    if stringp(ty) {
        let b = xa_air_scalar_type_bytes(ty);
        if (b >= 0) {
            b
        } else {
            0
        }
    } else if (pairp(ty) &&
        (head(ty) == sym("vec")) &&
        pairp(tail(ty)) &&
        pairp(tail(tail(ty))) &&
        tail(tail(tail(ty))).is_none()) {
        let eb = (if stringp(nth(1, ty)) { xa_air_scalar_type_bytes(nth(1, ty)) } else { -1 });
        let lanes = nth(2, ty);
        if ((eb > 0) && numberp(lanes) && (lanes >= 1) && (lanes <= 65536)) {
            (eb * lanes)
        } else {
            0
        }
    } else {
        0
    }
}

/// Maps a canonical AIR effect name (read..noreturn) to its single-bit mask value.
pub fn xa_air_eff_bit(name: String) -> i64 {
    if (name == "read") {
        1
    } else if (name == "write") {
        2
    } else if (name == "alloc") {
        4
    } else if (name == "move") {
        8
    } else if (name == "hp") {
        16
    } else if (name == "trap") {
        32
    } else if (name == "div") {
        64
    } else if (name == "sync") {
        128
    } else if (name == "noreturn") {
        256
    } else {
        0
    }
}

/// Decodes a 9-bit effect bitmask into its canonical ordered list of effect names.
pub fn xa_air_eff_names(mask: Val) -> XaAirStrList {
    if ((!numberp(mask)) || (mask < 0) || (mask > 511)) {
        None
    } else {
        let e8 = (if (!((mask & 256) == 0)) { vec!["noreturn"] } else { None });
        let e7 = (if (!((mask & 128) == 0)) { cons("sync", e8) } else { e8 });
        let e6 = (if (!((mask & 64) == 0)) { cons("div", e7) } else { e7 });
        let e5 = (if (!((mask & 32) == 0)) { cons("trap", e6) } else { e6 });
        let e4 = (if (!((mask & 16) == 0)) { cons("hp", e5) } else { e5 });
        let e3 = (if (!((mask & 8) == 0)) { cons("move", e4) } else { e4 });
        let e2 = (if (!((mask & 4) == 0)) { cons("alloc", e3) } else { e3 });
        let e1 = (if (!((mask & 2) == 0)) { cons("write", e2) } else { e2 });
        if (!((mask & 1) == 0)) {
            cons("read", e1)
        } else {
            e1
        }
    }
}

/// Maps a capability name (io, fs-ro, fs-rw, fs, net, ..., ffi) to its bitmask value.
pub fn xa_air_cap_bit(name: String) -> i64 {
    if (name == "io") {
        1
    } else if (name == "fs-ro") {
        2
    } else if (name == "fs-rw") {
        4
    } else if (name == "fs") {
        6
    } else if (name == "net") {
        8
    } else if (name == "exec") {
        16
    } else if (name == "actors") {
        32
    } else if (name == "jit") {
        64
    } else if (name == "try") {
        128
    } else if (name == "dyn") {
        256
    } else if (name == "ffi") {
        512
    } else if (name == "io+ffi") {
        513
    } else if (name == "io+fs-ro") {
        3
    } else if (name == "io+fs-rw") {
        5
    } else {
        0
    }
}

/// Decodes a 10-bit capability bitmask (0..1023) into its canonical ordered list of capability names.
pub fn xa_air_cap_names(mask: Val) -> XaAirStrList {
    if ((!numberp(mask)) || (mask < 0) || (mask > 1023)) {
        None
    } else {
        let c9 = (if (!((mask & 512) == 0)) { vec!["ffi"] } else { None });
        let c8 = (if (!((mask & 256) == 0)) { cons("dyn", c9) } else { c9 });
        let c7 = (if (!((mask & 128) == 0)) { cons("try", c8) } else { c8 });
        let c6 = (if (!((mask & 64) == 0)) { cons("jit", c7) } else { c7 });
        let c5 = (if (!((mask & 32) == 0)) { cons("actors", c6) } else { c6 });
        let c4 = (if (!((mask & 16) == 0)) { cons("exec", c5) } else { c5 });
        let c3 = (if (!((mask & 8) == 0)) { cons("net", c4) } else { c4 });
        let c2 = (if (!((mask & 4) == 0)) { cons("fs-rw", c3) } else { c3 });
        let c1 = (if (!((mask & 2) == 0)) { cons("fs-ro", c2) } else { c2 });
        if (!((mask & 1) == 0)) {
            cons("io", c1)
        } else {
            c1
        }
    }
}

/// Checks whether required capabilities are permitted, treating fs-rw as implying fs-ro.
pub fn xa_air_cap_allowed_p(req: Val, allowed: Val) -> bool {
    if ((!numberp(req)) ||
        (!numberp(allowed)) ||
        (req < 0) ||
        (req > 1023) ||
        (allowed < 0) ||
        (allowed > 1023)) {
        None
    } else {
        let eff = (if (!((allowed & 4) == 0)) { (allowed | 2) } else { allowed });
        ((req & eff) == req)
    }
}

/// Named target capability-deny bitmasks derived directly from canonical capability bits (io=1..ffi=512).
pub fn xa_tgt_cap_deny_ios() -> AlienInt {
    (xa_air_cap_bit("exec") | xa_air_cap_bit("jit"))
}

/// Return the Windows x64 denied capability bitmask (!jit until W^X JIT support is added).
pub fn xa_tgt_cap_deny_win64() -> AlienInt {
    xa_air_cap_bit("jit")
}

/// Return the Android NDK denied capability bitmask (!exec | !jit): app sandboxes forbid exec and W^X JIT pages, while
/// actors run on Bionic pthreads (stock OS-thread actors and the --acr epoll green-actor runtime).
pub fn xa_tgt_cap_deny_android() -> AlienInt {
    (xa_air_cap_bit("exec") | xa_air_cap_bit("jit"))
}

/// Reject capabilities without a runtime implementation on browser wasm32.
pub fn xa_tgt_cap_deny_wasm_unknown() -> AlienInt {
    (xa_air_cap_bit("try") | (xa_air_cap_bit("fs-ro") | (xa_air_cap_bit("fs-rw") | (xa_air_cap_bit("net") | (xa_air_cap_bit("exec") | (xa_air_cap_bit("actors") | xa_air_cap_bit("jit")))))))
}

/// WASI implements stdio and clocks but not filesystem access or xa-try, so use the same deny mask.
pub fn xa_tgt_cap_deny_wasm_wasi() -> AlienInt {
    xa_tgt_cap_deny_wasm_unknown()
}

/// Lookup canonical target descriptor (name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain) or nil.
pub fn xa_tgt_lookup(raw_name: Val) -> Val {
    if (!stringp(raw_name)) {
        None
    } else {
        let s = string_downcase(raw_name);
        if ((s == "x86-64-linux") || (s == "x86_64-linux") || (s == "x86-64")) {
            vec![
                "x86-64-linux",
                "x86-64",
                "linux",
                "elf64",
                "",
                0,
                0,
                vec!["x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"]
            ]
        } else if ((s == "aarch64-linux") || (s == "arm64-linux") || (s == "aarch64")) {
            vec![
                "aarch64-linux",
                "aarch64",
                "linux",
                "elf64",
                "",
                0,
                0,
                vec!["aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"]
            ]
        } else if ((s == "aarch64-apple-darwin") || (s == "arm64-apple-darwin") || (s == "arm64-macos")) {
            vec![
                "aarch64-apple-darwin",
                "aarch64",
                "darwin",
                "macho64",
                "_",
                1,
                0,
                vec!["aarch64-apple-darwin", "darwin", "apple", "aarch64", "portable"]
            ]
        } else if ((s == "aarch64-apple-ios") || (s == "arm64-ios")) {
            vec![
                "aarch64-apple-ios",
                "aarch64",
                "ios",
                "macho64",
                "_",
                2,
                xa_tgt_cap_deny_ios(),
                vec!["aarch64-apple-ios", "ios", "apple", "aarch64", "portable"]
            ]
        } else if ((s == "aarch64-apple-ios-sim") || (s == "arm64-ios-sim")) {
            vec![
                "aarch64-apple-ios-sim",
                "aarch64",
                "ios-sim",
                "macho64",
                "_",
                7,
                xa_tgt_cap_deny_ios(),
                vec!["aarch64-apple-ios-sim", "ios-sim", "ios", "apple", "aarch64", "portable"]
            ]
        } else if ((s == "aarch64-linux-android") || (s == "arm64-android") || (s == "android-arm64")) {
            vec![
                "aarch64-linux-android",
                "aarch64",
                "android",
                "elf64",
                "",
                0,
                xa_tgt_cap_deny_android(),
                vec!["aarch64-linux-android", "android", "linux-kernel", "aarch64", "portable"]
            ]
        } else if ((s == "x86-64-linux-android") || (s == "x86_64-linux-android") || (s == "android-x64")) {
            vec![
                "x86-64-linux-android",
                "x86-64",
                "android",
                "elf64",
                "",
                0,
                xa_tgt_cap_deny_android(),
                vec!["x86-64-linux-android", "android", "linux-kernel", "x86-64", "portable"]
            ]
        } else if ((s == "x86-64-pc-windows-msvc") ||
            (s == "x86_64-pc-windows-msvc") ||
            (s == "x86-64-windows") ||
            (s == "win64")) {
            vec![
                "x86-64-pc-windows-msvc",
                "x86-64",
                "windows",
                "coff64",
                "",
                0,
                xa_tgt_cap_deny_win64(),
                vec!["x86-64-pc-windows-msvc", "windows", "x86-64", "portable"]
            ]
        } else if ((s == "wasm32-unknown-unknown") || (s == "wasm32") || (s == "wasm32-web")) {
            vec![
                "wasm32-unknown-unknown",
                "wasm32",
                "wasm",
                "wasm32",
                "",
                0,
                xa_tgt_cap_deny_wasm_unknown(),
                vec!["wasm32-unknown-unknown", "wasm32", "portable"]
            ]
        } else if ((s == "wasm32-wasi") || (s == "wasm32-wasip1")) {
            vec![
                "wasm32-wasi",
                "wasm32",
                "wasi",
                "wasm32",
                "",
                0,
                xa_tgt_cap_deny_wasm_wasi(),
                vec!["wasm32-wasi", "wasi", "wasm32", "portable"]
            ]
        } else {
            None
        }
    }
}

/// Return the canonical triple name string of a target descriptor.
pub fn xa_tgt_name(td: Val) -> Val {
    nth(0, td)
}

/// Return the ISA string ("x86-64", "aarch64", or "wasm32") of a target descriptor.
pub fn xa_tgt_isa(td: Val) -> Val {
    nth(1, td)
}

/// Return the OS string ("linux", "darwin", "ios", "ios-sim", "android", "windows", "wasm", or "wasi").
pub fn xa_tgt_os(td: Val) -> Val {
    nth(2, td)
}

/// Return the object format string ("elf64", "macho64", "coff64", or "wasm32") of a target descriptor.
pub fn xa_tgt_obj_fmt(td: Val) -> Val {
    nth(3, td)
}

/// Return the C symbol prefix string ("" on Linux/Android/Win64/Wasm32, "_" on Apple).
pub fn xa_tgt_sym_pfx(td: Val) -> Val {
    nth(4, td)
}

/// Return the Mach-O LC_BUILD_VERSION platform ID (0 non-Apple, 1 macOS, 2 iOS, 7 iOS-sim).
pub fn xa_tgt_macho_plat(td: Val) -> Val {
    nth(5, td)
}

/// Return the bitmask of capabilities denied at compile time on this target.
pub fn xa_tgt_caps_deny(td: Val) -> Val {
    nth(6, td)
}

/// Return the ordered (impl ...) fallback key chain for this target descriptor.
pub fn xa_tgt_impl_chain(td: Val) -> Val {
    nth(7, td)
}

/// Return true when target descriptor represents any Apple OS (macOS, iOS, or iOS Simulator).
pub fn xa_tgt_apple_p(td: Val) -> Val {
    (nth(3, td) == "macho64")
}

/// Return true when target descriptor represents macOS (aarch64-apple-darwin).
pub fn xa_tgt_darwin_p(td: Val) -> Val {
    (nth(2, td) == "darwin")
}

/// Return true when target descriptor represents iOS device or iOS Simulator.
pub fn xa_tgt_ios_p(td: Val) -> Val {
    ((nth(2, td) == "ios") || (nth(2, td) == "ios-sim"))
}

/// Return true when target descriptor represents pure GNU/static Linux (x86-64 or AArch64).
pub fn xa_tgt_linux_p(td: Val) -> Val {
    (nth(2, td) == "linux")
}

/// Return true when target descriptor represents Android NDK (aarch64 or x86-64).
pub fn xa_tgt_android_p(td: Val) -> Val {
    (nth(2, td) == "android")
}

/// Return true when target descriptor uses the Linux kernel ABI (Linux or Android).
pub fn xa_tgt_linux_kernel_p(td: Val) -> Val {
    al_or(xa_tgt_linux_p(td), || xa_tgt_android_p(td))
}

/// Return true when target descriptor represents Windows x64.
pub fn xa_tgt_windows_p(td: Val) -> Val {
    (nth(2, td) == "windows")
}

/// Return true when target descriptor uses the Windows x64 ABI.
pub fn xa_tgt_win64_abi_p(td: Val) -> Val {
    (if al_truthy(&(xa_tgt_x64_p(td))) { xa_tgt_windows_p(td) } else { None })
}

/// Return true when x86-64 target pins r15 as TC instead of gs: (Windows x64 and x86-64 Android).
pub fn xa_tgt_tc_r15_p(td: Val) -> Val {
    al_or(
        xa_tgt_win64_abi_p(td),
        || (if al_truthy(&(xa_tgt_x64_p(td))) { xa_tgt_android_p(td) } else { None })
    )
}

/// Return true when target descriptor uses the WebAssembly 32-bit ISA.
pub fn xa_tgt_wasm_p(td: Val) -> Val {
    (nth(1, td) == "wasm32")
}

/// Return true when target descriptor represents WASI Preview 1 (wasm32-wasi).
pub fn xa_tgt_wasi_p(td: Val) -> Val {
    (nth(2, td) == "wasi")
}

/// Return true when target descriptor emits ELF64 relocatable objects.
pub fn xa_tgt_elf_p(td: Val) -> Val {
    (nth(3, td) == "elf64")
}

/// Return true when target descriptor emits PE/COFF x86-64 relocatable objects.
pub fn xa_tgt_coff_p(td: Val) -> Val {
    (nth(3, td) == "coff64")
}

/// Return true when target descriptor uses the x86-64 ISA.
pub fn xa_tgt_x64_p(td: Val) -> Val {
    (nth(1, td) == "x86-64")
}

/// Return true when target descriptor uses the AArch64 ISA.
pub fn xa_tgt_a64_p(td: Val) -> Val {
    (nth(1, td) == "aarch64")
}

/// Validates that a trap reason name belongs to the fixed set of AIR runtime traps.
pub fn xa_air_trap_valid_p(name: String) -> bool {
    (
        (name == "type") ||
        (
            (name == "pair") ||
            (
                (name == "int") ||
                (
                    (name == "i64") ||
                    (
                        (name == "bounds") ||
                        (
                            (name == "div0") ||
                            (
                                (name == "arity") ||
                                (
                                    (name == "overflow") ||
                                    (
                                        (name == "cap") ||
                                        ((name == "stack") || ((name == "fuel") || ((name == "oom") || (name == "user"))))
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

/// Validates that an atomic memory ordering is one of rlx, acq, rel, acqrel, or sc.
pub fn xa_air_ord_valid_p(name: Val) -> bool {
    (
        (name == "rlx") ||
        ((name == "acq") || ((name == "rel") || ((name == "acqrel") || (name == "sc"))))
    )
}

/// Returns (list kind-num tag min-off max-off var-size-p) or nil
pub fn xa_air_kind_info_lo(name: Val) -> Val {
    if (name == "bigint") {
        vec![48, 6, -6, -1, true]
    } else if (name == "cell") {
        vec![40, 5, -5, 3, None]
    } else if (name == "closure") {
        vec![32, 4, -4, -1, true]
    } else if (name == "f32-vec") {
        vec![88, 5, -5, -1, true]
    } else if (name == "f64") {
        vec![216, 5, -5, 3, None]
    } else if (name == "f64-vec") {
        vec![56, 5, -5, -1, true]
    } else if (name == "future") {
        vec![176, 5, -5, 11, None]
    } else if (name == "hnode") {
        vec![232, 5, -5, -1, true]
    } else if (name == "i32-vec") {
        vec![184, 5, -5, -1, true]
    } else if (name == "i64-vec") {
        vec![136, 5, -5, -1, true]
    } else if (name == "map") {
        vec![168, 5, -5, 11, None]
    } else {
        None
    }
}

/// Upper lookup partition (pair..vec) mapping heap header kinds to (kind-num tag min-off max-off var-size-p).
pub fn xa_air_kind_info_hi(name: Val) -> Val {
    if (name == "pair") {
        vec![8, 1, -1, 15, None]
    } else if (name == "pid") {
        vec![72, 5, -5, 3, None]
    } else if (name == "raw-f64-struct") {
        vec![120, 5, -5, -1, true]
    } else if (name == "raw-i64-struct") {
        vec![152, 5, -5, -1, true]
    } else if (name == "slice") {
        vec![200, 5, -5, 19, None]
    } else if (name == "strbuf") {
        vec![208, 5, -5, -1, true]
    } else if (name == "string") {
        vec![16, 2, -2, -1, true]
    } else if (name == "symbol") {
        vec![24, 3, -3, 21, None]
    } else if (name == "u8-vec") {
        vec![248, 5, -5, -1, true]
    } else if (name == "vec") {
        vec![104, 5, -5, -1, true]
    } else {
        None
    }
}

/// Dispatches heap object header kind metadata lookup across the split alphabetical tables.
pub fn xa_air_kind_info(name: Val) -> Val {
    if ((!stringp(name)) || (name.len() == 0)) {
        None
    } else if (al_at(name, 0) < 112) {
        xa_air_kind_info_lo(name)
    } else {
        xa_air_kind_info_hi(name)
    }
}

/// Returns (list off scanned-p) or nil
pub fn xa_air_tc_slot_info_lo(name: Val) -> Val {
    if (name == "arena-base") {
        vec![65488, None]
    } else if (name == "arena-depth") {
        vec![65496, None]
    } else if (name == "arena-stack") {
        vec![63424, None]
    } else if (name == "base") {
        vec![0, None]
    } else if (name == "caps-mask") {
        vec![496, None]
    } else if (name == "catch-records") {
        vec![8704, None]
    } else if (name == "catch-top") {
        vec![208, None]
    } else if (name == "efw") {
        vec![66560, None]
    } else if (name == "equal-depth") {
        vec![440, None]
    } else if (name == "errbuf") {
        vec![65536, None]
    } else if (name == "extra-argc") {
        vec![200, None]
    } else if (name == "extra-args") {
        vec![512, true]
    } else if (name == "ffi-cleanup-top") {
        vec![70064, None]
    } else if (name == "ffi-depth") {
        vec![70040, None]
    } else if (name == "ffi-host-gs") {
        vec![70032, None]
    } else if (name == "ffi-last-err") {
        vec![70048, None]
    } else if (name == "ffi-saved-fp") {
        vec![70056, None]
    } else if (name == "ffi-saved-hl") {
        vec![70024, None]
    } else if (name == "ffi-saved-hp") {
        vec![70016, None]
    } else if (name == "ffi-tramp-prev") {
        vec![70072, None]
    } else if (name == "fmt-depth") {
        vec![448, None]
    } else if (name == "gc-bytes-alloc") {
        vec![160, None]
    } else if (name == "gc-bytes-live") {
        vec![168, None]
    } else if (name == "gc-major-cnt") {
        vec![152, None]
    } else if (name == "gc-minor-cnt") {
        vec![144, None]
    } else {
        None
    }
}

/// Middle lookup partition (is-major..old-start) mapping TC slot names to (offset scanned-p).
pub fn xa_air_tc_slot_info_mid(name: Val) -> Val {
    if (name == "is-major") {
        vec![96, None]
    } else if (name == "jit-chain") {
        vec![400, true]
    } else if (name == "jit-roots") {
        vec![280, true]
    } else if (name == "mv-count") {
        vec![216, None]
    } else if (name == "mv-marker") {
        vec![224, None]
    } else if (name == "mv-roots") {
        vec![232, true]
    } else if (name == "non-main") {
        vec![272, None]
    } else if (name == "nursery-end") {
        vec![24, None]
    } else if (name == "nursery-size") {
        vec![32, None]
    } else if (name == "nursery-start") {
        vec![16, None]
    } else if (name == "old-alt-end") {
        vec![72, None]
    } else if (name == "old-alt-start") {
        vec![64, None]
    } else if (name == "old-bump") {
        vec![56, None]
    } else if (name == "old-end") {
        vec![48, None]
    } else if (name == "old-start") {
        vec![40, None]
    } else {
        None
    }
}

/// Upper lookup partition (remset-buf..weak-sym-head) mapping TC slot names to (offset scanned-p).
pub fn xa_air_tc_slot_info_hi(name: Val) -> Val {
    if (name == "remset-buf") {
        vec![120, None]
    } else if (name == "remset-cap") {
        vec![136, None]
    } else if (name == "remset-count") {
        vec![128, None]
    } else if (name == "root-stash") {
        vec![65480, true]
    } else if (name == "sandbox") {
        vec![320, None]
    } else if (name == "sb-stack-limit") {
        vec![65472, None]
    } else if (name == "semi-size") {
        vec![80, None]
    } else if (name == "stack-limit") {
        vec![504, None]
    } else if (name == "thread-kind") {
        vec![8, None]
    } else if (name == "weak-sym-dirty") {
        vec![112, None]
    } else if (name == "weak-sym-head") {
        vec![104, None]
    } else {
        None
    }
}

/// Dispatches thread-context (TC) slot metadata lookup by first character across three partitions.
pub fn xa_air_tc_slot_info(name: Val) -> Val {
    if ((!stringp(name)) || (name.len() == 0)) {
        None
    } else {
        let c0 = al_at(name, 0);
        if (c0 < 105) {
            xa_air_tc_slot_info_lo(name)
        } else if (c0 < 114) {
            xa_air_tc_slot_info_mid(name)
        } else {
            xa_air_tc_slot_info_hi(name)
        }
    }
}

/// Identifies the small set of TC slots accessible to non-privileged AIR code (extra-args and mv slots).
pub fn xa_air_tc_slot_public_p(slot: Val) -> Val {
    (
        (slot == "extra-args") ||
        (
            (slot == "mv-roots") ||
            ((slot == "extra-argc") || ((slot == "mv-count") || (slot == "mv-marker")))
        )
    )
}

/// Returns the 64-bit word count of a named TC slot for bounds-checking indexed TC accesses.
pub fn xa_air_tc_slot_qwords(slot: Val) -> Val {
    if (slot == "mv-roots") {
        4
    } else if (slot == "extra-args") {
        1024
    } else if (slot == "jit-roots") {
        2
    } else if (slot == "sandbox") {
        10
    } else if (slot == "catch-records") {
        6836
    } else if (slot == "arena-stack") {
        256
    } else if (slot == "errbuf") {
        128
    } else if (slot == "efw") {
        8
    } else if (!xa_air_tc_slot_info(slot).is_none()) {
        1
    } else {
        0
    }
}

/// Validates an atomic or structured AIR refinement fact (fix, kind, tag, range, len-of, etc.).
pub fn xa_air_fact_valid_p(f: Val) -> Val {
    if stringp(f) {
        (
            (f == "fix") ||
            (
                (f == "nonzero") ||
                ((f == "immutable") || ((f == "unique") || ((f == "young") || (f == "noescape"))))
            )
        )
    } else if (pairp(f) && al_truthy(&(xa_air_proper_list_p(f)))) {
        let hd = head(f);
        let n = xa_list_len(f);
        if ((hd == "kind") && (n == 2)) {
            (stringp(nth(1, f)) && (!(xa_air_kind_info(nth(1, f))).is_none()))
        } else if ((hd == "tag") && (n == 2)) {
            let tg = nth(1, f);
            (numberp(tg) && ((tg >= 0) && (tg <= 7)))
        } else if ((hd == "range") && (n == 3)) {
            let lo = nth(1, f);
            let hi = nth(2, f);
            (numberp(lo) && (numberp(hi) && (lo <= hi)))
        } else if ((hd == "len-of") && (n == 2)) {
            (stringp(nth(1, f)) && ((nth(1, f)).len() > 0))
        } else {
            None
        }
    } else {
        None
    }
}

/// Tests whether a valid AIR fact is dynamically checkable at runtime vs. static ownership metadata.
pub fn xa_air_fact_dyn_p(f: Val) -> Val {
    if (!al_truthy(&(xa_air_fact_valid_p(f)))) {
        None
    } else if stringp(f) {
        ((f == "fix") || (f == "nonzero"))
    } else {
        true
    }
}

/// Operation metadata table for AIR-H fixnum arithmetic, bitwise, and comparison ops (h.fx.*).
pub fn xa_air_op_info_h_fx(op: Val) -> Val {
    if (op == "h.fx.add") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.sub") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.mul") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.div") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.mod") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.and") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.or") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.xor") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.shl") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.shr") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.eq") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.lt") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.le") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.gt") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.fx.ge") {
        vec!["h", "op", 2, 2, 32, 0]
    } else {
        None
    }
}

/// Operation metadata table for AIR-H h.c* ops (constants, checks, pairs, closures, catches, cases).
pub fn xa_air_op_info_h_c(op: Val) -> Val {
    if (op == "h.const") {
        vec!["h", "op", 1, 1, 0, 0]
    } else if (op == "h.check") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.cons") {
        vec!["h", "op", 2, 2, 28, 17]
    } else if (op == "h.car") {
        vec!["h", "op", 1, 1, 33, 16]
    } else if (op == "h.cdr") {
        vec!["h", "op", 1, 1, 33, 16]
    } else if (op == "h.clo.new") {
        vec!["h", "op", 1, -1, 28, 17]
    } else if (op == "h.catch.enter") {
        vec!["h", "op", 1, 1, 56, 128]
    } else if (op == "h.catch.exit") {
        vec!["h", "op", 0, -1, 24, 273]
    } else if (op == "h.catch-ret") {
        vec!["h", "term", 0, -1, 280, 17]
    } else if (op == "h.case") {
        vec!["h", "op", 2, -1, 32, 0]
    } else {
        None
    }
}

/// Operation metadata table for AIR-H h.a*..h.m* ops (generic arithmetic, arenas, f64 box, maps, mv-call).
pub fn xa_air_op_info_h_am(op: Val) -> Val {
    if (op == "h.add") {
        vec!["h", "op", 2, 2, 60, 17]
    } else if (op == "h.arena.enter") {
        vec!["h", "op", 0, 0, 48, 32]
    } else if (op == "h.arena.exit") {
        vec!["h", "op", 1, -1, 60, 65]
    } else if (op == "h.div") {
        vec!["h", "op", 2, 2, 60, 17]
    } else if (op == "h.eq") {
        vec!["h", "op", 2, 2, 0, 0]
    } else if (op == "h.equal") {
        vec!["h", "op", 2, 2, 1, 16]
    } else if (op == "h.f64.box") {
        vec!["h", "op", 1, 1, 28, 17]
    } else if (op == "h.f64.unbox") {
        vec!["h", "op", 1, 1, 32, 0]
    } else if (op == "h.fuel") {
        vec!["h", "op", 0, 1, 32, 16]
    } else if (op == "h.ge") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.gt") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.is") {
        vec!["h", "op", 2, 2, 0, 0]
    } else if (op == "h.le") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.lt") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.mul") {
        vec!["h", "op", 2, 2, 60, 17]
    } else if (op == "h.mod") {
        vec!["h", "op", 2, 2, 60, 17]
    } else if (op == "h.map.get") {
        vec!["h", "op", 2, 2, 33, 16]
    } else if (op == "h.map.put") {
        vec!["h", "op", 3, 3, 60, 17]
    } else if (op == "h.map.put.reuse") {
        vec!["h", "op", 3, 3, 62, 19]
    } else if (op == "h.mv.call") {
        vec!["h", "op", 1, -1, 127, 17]
    } else {
        None
    }
}

/// Operation metadata table for AIR-H h.n*..h.z* ops (predicates, refinement, strings, structs, vectors).
pub fn xa_air_op_info_h_nz(op: Val) -> Val {
    if (op == "h.null?") {
        vec!["h", "op", 1, 1, 0, 0]
    } else if (op == "h.num.eq") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.ne") {
        vec!["h", "op", 2, 2, 0, 0]
    } else if (op == "h.refine") {
        vec!["h", "op", 2, 2, 0, 4]
    } else if (op == "h.rev.reuse") {
        vec!["h", "op", 1, 2, 62, 19]
    } else if (op == "h.sub") {
        vec!["h", "op", 2, 2, 60, 17]
    } else if (op == "h.str.len") {
        vec!["h", "op", 1, 1, 32, 0]
    } else if (op == "h.str.byte") {
        vec!["h", "op", 2, 2, 32, 0]
    } else if (op == "h.str.cat") {
        vec!["h", "op", 2, -1, 60, 17]
    } else if (op == "h.struct.new") {
        vec!["h", "op", 1, -1, 60, 17]
    } else if (op == "h.struct.get") {
        vec!["h", "op", 2, 3, 32, 0]
    } else if (op == "h.vec.new") {
        vec!["h", "op", 0, -1, 60, 17]
    } else if (op == "h.vec.ref") {
        vec!["h", "op", 2, 2, 33, 16]
    } else if (op == "h.vec.len") {
        vec!["h", "op", 1, 1, 32, 0]
    } else if (op == "h.vec.set") {
        vec!["h", "op", 3, 3, 60, 17]
    } else if (op == "h.vec.set.reuse") {
        vec!["h", "op", 3, 3, 62, 19]
    } else {
        None
    }
}

/// Dispatches AIR-H operation descriptor lookup by prefix character to keep Stage-0 cond chains shallow.
pub fn xa_air_op_info_h(op: Val) -> Val {
    if ((op.len() < 3) || (!(al_at(op, 1) == 46))) {
        None
    } else {
        let c2 = al_at(op, 2);
        if (c2 == 99) {
            xa_air_op_info_h_c(op)
        } else if (c2 == 102) {
            if ((op.len() >= 4) && (al_at(op, 3) == 120)) {
                xa_air_op_info_h_fx(op)
            } else {
                xa_air_op_info_h_am(op)
            }
        } else if (c2 <= 109) {
            xa_air_op_info_h_am(op)
        } else {
            xa_air_op_info_h_nz(op)
        }
    }
}

/// Operation metadata table for AIR-L l.a*..l.e* ops (integer arithmetic, alloc, bitcasts, CAS, casts).
pub fn xa_air_op_info_l_ae(op: Val) -> Val {
    if (op == "l.add") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.add.ovf") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.add.c") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.and") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.alloc") {
        vec!["l", "op", 2, 2, 28, 17]
    } else if (op == "l.alloc.fill") {
        vec!["l", "op", 3, 3, 28, 17]
    } else if (op == "l.addr") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.alloca") {
        vec!["l", "op", 1, 1, 0, 1024]
    } else if (op == "l.bitcast") {
        vec!["l", "op", 1, 2, 0, 0]
    } else if (op == "l.bswap") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.cas") {
        vec!["l", "op", 5, 5, 131, 24]
    } else if (op == "l.clz") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.ctz") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.cycles") {
        vec!["l", "op", 0, 0, 129, 528]
    } else if (op == "l.clo.self") {
        vec!["l", "op", 0, 0, 0, 0]
    } else if (op == "l.cpu.has") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.cvt.i64.f64") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.cvt.f64.i64") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.cvt.f32.f64") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.cvt.f64.f32") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.eq") {
        vec!["l", "op", 2, 2, 0, 0]
    } else {
        None
    }
}

/// Operation metadata table for AIR-L l.f*..l.l* ops (floats, fences, heap/frame pointers, loads).
pub fn xa_air_op_info_l_fl(op: Val) -> Val {
    if (op == "l.fadd") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.fsub") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.fmul") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.fdiv") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.fsqrt") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.fma") {
        vec!["l", "op", 3, 3, 0, 0]
    } else if (op == "l.fcmp") {
        vec!["l", "op", 2, 3, 0, 0]
    } else if (op == "l.fence") {
        vec!["l", "op", 0, 1, 128, 24]
    } else if (op == "l.fp.get") {
        vec!["l", "op", 0, 0, 1, 1040]
    } else if (op == "l.fix.word") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.ge") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.gt") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.hp.get") {
        vec!["l", "op", 0, 0, 1, 1040]
    } else if (op == "l.hp.set") {
        vec!["l", "op", 1, 1, 16, 1040]
    } else if (op == "l.hl.get") {
        vec!["l", "op", 0, 0, 1, 1040]
    } else if (op == "l.hl.set") {
        vec!["l", "op", 1, 1, 16, 1040]
    } else if (op == "l.i64.to.ptr") {
        vec!["l", "op", 1, 1, 0, 1024]
    } else if (op == "l.icache.flush") {
        vec!["l", "op", 2, 2, 128, 1024]
    } else if (op == "l.le") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.lt") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.load") {
        vec!["l", "op", 3, 3, 1, 16]
    } else if (op == "l.load.imm") {
        vec!["l", "op", 3, 3, 0, 0]
    } else if (op == "l.load.vol") {
        vec!["l", "op", 3, 3, 129, 528]
    } else if (op == "l.loadx") {
        vec!["l", "op", 4, 5, 1, 16]
    } else if (op == "l.load.acq") {
        vec!["l", "op", 3, 3, 129, 24]
    } else if (op == "l.load.sc") {
        vec!["l", "op", 3, 3, 129, 24]
    } else {
        None
    }
}

/// Operation metadata table for AIR-L l.m*..l.p* ops (memcpy/memset, multiply, bitwise, raw pointer math).
pub fn xa_air_op_info_l_mp(op: Val) -> Val {
    if (op == "l.memcpy") {
        vec!["l", "op", 3, 3, 3, 16]
    } else if (op == "l.memset") {
        vec!["l", "op", 3, 3, 2, 16]
    } else if (op == "l.mul") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.mul.ovf") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.mulh") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.ne") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.neg") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.not") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.or") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.popcnt") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.ptr.to.i64") {
        vec!["l", "op", 1, 1, 0, 1024]
    } else if (op == "l.ptr.add") {
        vec!["l", "op", 2, 2, 0, 1024]
    } else {
        None
    }
}

/// Operation metadata table for AIR-L l.r*..l.s* ops (shifts, signed div/rem, select, stores, syscalls).
pub fn xa_air_op_info_l_rs(op: Val) -> Val {
    if (op == "l.rotr32") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.sar") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.sdiv") {
        vec!["l", "op", 2, 2, 32, 0]
    } else if (op == "l.select") {
        vec!["l", "op", 3, 3, 0, 0]
    } else if (op == "l.sext") {
        vec!["l", "op", 1, 2, 0, 0]
    } else if (op == "l.shl") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.shr") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.spin-hint") {
        vec!["l", "op", 0, 0, 128, 24]
    } else if (op == "l.srem") {
        vec!["l", "op", 2, 2, 32, 0]
    } else if (op == "l.store") {
        vec!["l", "op", 4, 4, 2, 16]
    } else if (op == "l.storex") {
        vec!["l", "op", 5, 6, 2, 16]
    } else if (op == "l.store.wb") {
        vec!["l", "op", 3, 4, 2, 16]
    } else if (op == "l.store.rel") {
        vec!["l", "op", 4, 4, 130, 24]
    } else if (op == "l.store.sc") {
        vec!["l", "op", 4, 4, 130, 24]
    } else if (op == "l.sub") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.sub.ovf") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.sub.c") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.sym.addr") {
        vec!["l", "op", 1, 1, 0, 1024]
    } else if (op == "l.sys") {
        vec!["l", "op", 1, 7, 227, 16]
    } else {
        None
    }
}

/// Operation metadata table for AIR-L l.t*..l.z* ops (tagging, TC access, unsigned div/rem, atomics, casts).
pub fn xa_air_op_info_l_tz(op: Val) -> Val {
    if (op == "l.tag") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.tc.load") {
        vec!["l", "op", 1, 3, 1, 16]
    } else if (op == "l.tc.store") {
        vec!["l", "op", 2, 4, 2, 16]
    } else if (op == "l.trunc") {
        vec!["l", "op", 1, 2, 0, 0]
    } else if (op == "l.udiv") {
        vec!["l", "op", 2, 2, 32, 0]
    } else if (op == "l.uge") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.ugt") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.ule") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.ult") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.umulh") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.urem") {
        vec!["l", "op", 2, 2, 32, 0]
    } else if (op == "l.val.bits") {
        vec!["l", "op", 1, 1, 0, 0]
    } else if (op == "l.val.from.i64") {
        vec!["l", "op", 1, 1, 0, 1024]
    } else if (op == "l.xadd") {
        vec!["l", "op", 4, 4, 131, 24]
    } else if (op == "l.xchg") {
        vec!["l", "op", 4, 4, 131, 24]
    } else if (op == "l.xor") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "l.zext") {
        vec!["l", "op", 1, 2, 0, 0]
    } else {
        None
    }
}

/// Dispatches AIR-L operation descriptor lookup across the five alphabetical sub-tables.
pub fn xa_air_op_info_l(op: Val) -> Val {
    if ((op.len() < 3) || (!(al_at(op, 1) == 46))) {
        None
    } else {
        let c2 = al_at(op, 2);
        if (c2 <= 101) {
            xa_air_op_info_l_ae(op)
        } else if (c2 <= 108) {
            xa_air_op_info_l_fl(op)
        } else if (c2 <= 112) {
            xa_air_op_info_l_mp(op)
        } else if (c2 <= 115) {
            xa_air_op_info_l_rs(op)
        } else {
            xa_air_op_info_l_tz(op)
        }
    }
}

/// Operation metadata table for AIR-L SIMD vector ops (v.*). `v.widen` widens the low lanes of a vector to
/// double-width lanes (f32 -> f64 exactly, i32 -> i64 sign-extended); `v.or` is the lane-wise bitwise OR; `v.extract` reads lane k (scalar type) or the k-th narrower sub-vector (vector type);
/// `v.zeroupper` marks the end of a 256-bit region (x86-64 `vzeroupper`, a no-op elsewhere).
pub fn xa_air_op_info_v(op: Val) -> Val {
    if (op == "v.load") {
        vec!["l", "op", 3, 3, 1, 16]
    } else if (op == "v.store") {
        vec!["l", "op", 4, 4, 2, 16]
    } else if (op == "v.add") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "v.mul") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "v.or") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "v.fma") {
        vec!["l", "op", 3, 3, 0, 0]
    } else if (op == "v.broadcast") {
        vec!["l", "op", 1, 2, 0, 0]
    } else if (op == "v.cmpeq") {
        vec!["l", "op", 2, 2, 0, 0]
    } else if (op == "v.movemask") {
        vec!["l", "op", 1, 2, 0, 0]
    } else if (op == "v.reduce") {
        vec!["l", "op", 1, 3, 0, 0]
    } else if (op == "v.widen") {
        vec!["l", "op", 1, 2, 0, 0]
    } else if (op == "v.extract") {
        vec!["l", "op", 3, 3, 0, 0]
    } else if (op == "v.zeroupper") {
        vec!["l", "op", 0, 0, 128, 0]
    } else {
        None
    }
}

/// Operation metadata table for direct, unboxed, closure, runtime, and external C call instructions.
pub fn xa_air_op_info_call(op: Val) -> Val {
    if (op == "call") {
        vec!["both", "op", 1, -1, 127, 17]
    } else if (op == "call.u") {
        vec!["both", "op", 1, -1, 127, 17]
    } else if (op == "call.clo") {
        vec!["both", "op", 1, -1, 127, 17]
    } else if (op == "call.rt") {
        vec!["both", "op", 1, -1, 127, 17]
    } else if (op == "call.ext") {
        vec!["l", "op", 2, -1, 127, 1041]
    } else if (op == "call.ext.raw") {
        vec!["l", "op", 2, -1, 35, 1040]
    } else {
        None
    }
}

/// Operation metadata table for all AIR block terminators (jump, br, switch, ret, tailcalls, trap, etc.).
pub fn xa_air_op_info_term(op: Val) -> Val {
    if (op == "jump") {
        vec!["both", "term", 1, -1, 0, 0]
    } else if (op == "br") {
        vec!["both", "term", 3, 3, 0, 0]
    } else if (op == "switch") {
        vec!["both", "term", 2, -1, 0, 0]
    } else if (op == "ret") {
        vec!["both", "term", 0, -1, 0, 0]
    } else if (op == "tailcall") {
        vec!["both", "term", 1, -1, 127, 16]
    } else if (op == "tailcall.u") {
        vec!["both", "term", 1, -1, 127, 16]
    } else if (op == "tailcall.clo") {
        vec!["both", "term", 1, -1, 127, 16]
    } else if (op == "tailcall.rt") {
        vec!["both", "term", 1, -1, 127, 16]
    } else if (op == "h.catch-ret") {
        vec!["h", "term", 0, -1, 280, 17]
    } else if (op == "trap") {
        vec!["both", "term", 1, -1, 288, 16]
    } else if (op == "unreachable") {
        vec!["both", "term", 0, 0, 256, 0]
    } else {
        None
    }
}

/// Top-level operation table lookup returning (level cat min-args max-args eff-mask flags) for any opcode.
pub fn xa_air_op_info(op: Val) -> Val {
    if ((!stringp(op)) || (op.len() == 0)) {
        None
    } else {
        let c0 = al_at(op, 0);
        if (c0 == 104) {
            xa_air_op_info_h(op)
        } else if (c0 == 108) {
            xa_air_op_info_l(op)
        } else if (c0 == 118) {
            xa_air_op_info_v(op)
        } else if (c0 == 99) {
            xa_air_op_info_call(op)
        } else {
            xa_air_op_info_term(op)
        }
    }
}

/// Parses an S-expression scalar or (v/vec elem lanes) vector type into canonical AIR representation.
pub fn xa_air_parse_type(form: Val) -> Val {
    if symbolp(form) {
        let s = symbol_to_string(form);
        if al_truthy(&(xa_air_type_valid_p(s))) {
            xa_air_ok(s)
        } else {
            xa_air_err(concat("air-parse: invalid type ", s))
        }
    } else if stringp(form) {
        if al_truthy(&(xa_air_type_valid_p(form))) {
            xa_air_ok(form)
        } else {
            xa_air_err(concat("air-parse: invalid type ", form))
        }
    } else if (pairp(form) && al_truthy(&(xa_air_proper_list_p(form))) && (xa_list_len(form) == 3)) {
        let hd = xa_air_ident_str(head(form));
        let el = xa_air_ident_str(nth(1, form));
        let lanes = nth(2, form);
        if (((hd == "v") || (hd == "vec")) && stringp(el)) {
            let vty = vec![sym("vec"), el, lanes];
            if al_truthy(&(xa_air_type_valid_p(vty))) {
                xa_air_ok(vty)
            } else {
                xa_air_err("air-parse: invalid vector type")
            }
        } else {
            xa_air_err("air-parse: invalid type form")
        }
    } else {
        xa_air_err("air-parse: invalid type form")
    }
}

/// Parses an S-expression refinement fact (fix, kind, tag, range, len-of, etc.) with domain validation.
pub fn xa_air_parse_fact(form: Val) -> Val {
    if symbolp(form) {
        let s = symbol_to_string(form);
        if al_truthy(&(xa_air_fact_valid_p(s))) {
            xa_air_ok(s)
        } else {
            xa_air_err(concat("air-parse: invalid fact ", s))
        }
    } else if stringp(form) {
        if al_truthy(&(xa_air_fact_valid_p(form))) {
            xa_air_ok(form)
        } else {
            xa_air_err(concat("air-parse: invalid fact ", form))
        }
    } else if (pairp(form) && al_truthy(&(xa_air_proper_list_p(form)))) {
        let hd = xa_air_ident_str(head(form));
        let n = xa_list_len(form);
        if ((hd == "kind") && (n == 2)) {
            let k = xa_air_ident_str(nth(1, form));
            if (stringp(k) && (!xa_air_kind_info(k).is_none())) {
                xa_air_ok(vec!["kind", k])
            } else {
                xa_air_err("air-parse: invalid kind in fact")
            }
        } else if ((hd == "tag") && (n == 2)) {
            let tg = nth(1, form);
            if (numberp(tg) && (tg >= 0) && (tg <= 7)) {
                xa_air_ok(vec!["tag", tg])
            } else {
                xa_air_err("air-parse: invalid tag in fact")
            }
        } else if ((hd == "range") && (n == 3)) {
            let lo = nth(1, form);
            let hi = nth(2, form);
            if (numberp(lo) && numberp(hi) && (lo <= hi)) {
                xa_air_ok(vec!["range", lo, hi])
            } else {
                xa_air_err("air-parse: invalid range in fact")
            }
        } else if ((hd == "len-of") && (n == 2)) {
            let vn = xa_air_val_ident_str(nth(1, form));
            if stringp(vn) {
                xa_air_ok(vec!["len-of", vn])
            } else {
                xa_air_err("air-parse: invalid len-of in fact")
            }
        } else {
            xa_air_err("air-parse: invalid fact form")
        }
    } else {
        xa_air_err("air-parse: invalid fact form")
    }
}

/// Tail-recursively parses a list of refinement facts, short-circuiting on the first error.
pub fn xa_air_parse_facts_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let fr = xa_air_parse_fact(head(xs));
        if al_truthy(&(xa_air_err_p(fr))) {
            fr
        } else {
            xa_air_parse_facts_loop(tail(xs), cons(tail(fr), acc))
        }
    }
}

/// Parses a function or block parameter (bare name defaulting to val, or typed with optional facts).
pub fn xa_air_parse_param(form: Val) -> Val {
    if symbolp(form) {
        let nm = xa_air_val_ident_str(form);
        if nm.is_none() {
            xa_air_err("air-parse: invalid param name")
        } else {
            xa_air_ok(vec![nm, "val", None])
        }
    } else if (pairp(form) && al_truthy(&(xa_air_proper_list_p(form))) && (xa_list_len(form) >= 2)) {
        let nm = xa_air_val_ident_str(head(form));
        if nm.is_none() {
            xa_air_err("air-parse: param name must be non-empty symbol or string (not t)")
        } else {
            let tr = xa_air_parse_type(nth(1, form));
            if al_truthy(&(xa_air_err_p(tr))) {
                tr
            } else {
                let rest = tail(tail(form));
                if rest.is_none() {
                    xa_air_ok(vec![nm, tail(tr), None])
                } else if tail(rest).is_none() {
                    let f1 = head(rest);
                    if f1.is_none() {
                        xa_air_ok(vec![nm, tail(tr), None])
                    } else {
                        let sfr = xa_air_parse_fact(f1);
                        if (!al_truthy(&(xa_air_err_p(sfr)))) {
                            xa_air_ok(vec![nm, tail(tr), vec![tail(sfr)]])
                        } else if (pairp(f1) && al_truthy(&(xa_air_proper_list_p(f1)))) {
                            let lfr = xa_air_parse_facts_loop(f1, None);
                            if al_truthy(&(xa_air_err_p(lfr))) {
                                lfr
                            } else {
                                xa_air_ok(vec![nm, tail(tr), tail(lfr)])
                            }
                        } else {
                            sfr
                        }
                    }
                } else {
                    let fr = xa_air_parse_facts_loop(rest, None);
                    if al_truthy(&(xa_air_err_p(fr))) {
                        fr
                    } else {
                        xa_air_ok(vec![nm, tail(tr), tail(fr)])
                    }
                }
            }
        }
    } else {
        xa_air_err("air-parse: malformed parameter")
    }
}

/// Tail-recursively parses a parameter list into canonical (name type facts) entries.
pub fn xa_air_parse_params_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let pr = xa_air_parse_param(head(xs));
        if al_truthy(&(xa_air_err_p(pr))) {
            pr
        } else {
            xa_air_parse_params_loop(tail(xs), cons(tail(pr), acc))
        }
    }
}

/// Rejects duplicate SSA value names within a parameter list using a balanced string map.
pub fn xa_air_check_dup_params_loop(ps: Val, seen: Val) -> Val {
    if ps.is_none() {
        xa_air_ok(true)
    } else {
        let nm = nth(0, head(ps));
        if al_truthy(&(xa_sb_has_p(nm, seen))) {
            xa_air_err(concat("air-parse: duplicate SSA value ", nm))
        } else {
            xa_air_check_dup_params_loop(tail(ps), xa_sb_put(nm, true, seen))
        }
    }
}

/// Tail-recursively parses a function's return type signature list.
pub fn xa_air_parse_rets_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let tr = xa_air_parse_type(head(xs));
        if al_truthy(&(xa_air_err_p(tr))) {
            tr
        } else {
            xa_air_parse_rets_loop(tail(xs), cons(tail(tr), acc))
        }
    }
}

/// Folds a list of effect names or integer masks into a validated 9-bit effect bitmask.
pub fn xa_air_parse_effs_loop(xs: Val, mask: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(mask)
    } else {
        let x = head(xs);
        if numberp(x) {
            if ((x >= 0) && (x <= 511)) {
                xa_air_parse_effs_loop(tail(xs), (mask | x))
            } else {
                xa_air_err("air-parse: effect mask out of range 0..511")
            }
        } else {
            let s = xa_air_ident_str(x);
            if s.is_none() {
                xa_air_err("air-parse: invalid effect entry")
            } else {
                let b = xa_air_eff_bit(s);
                if (b == 0) {
                    xa_air_err(concat("air-parse: unknown effect ", s))
                } else {
                    xa_air_parse_effs_loop(tail(xs), (mask | b))
                }
            }
        }
    }
}

/// Folds a list of capability names or integer masks into a validated 10-bit capability bitmask (0..1023).
pub fn xa_air_parse_caps_loop(xs: Val, mask: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(mask)
    } else {
        let x = head(xs);
        if numberp(x) {
            if ((x >= 0) && (x <= 1023)) {
                xa_air_parse_caps_loop(tail(xs), (mask | x))
            } else {
                xa_air_err("air-parse: cap mask out of range 0..1023")
            }
        } else {
            let s = xa_air_ident_str(x);
            if s.is_none() {
                xa_air_err("air-parse: invalid cap entry")
            } else {
                let b = xa_air_cap_bit(s);
                if (b == 0) {
                    xa_air_err(concat("air-parse: unknown cap ", s))
                } else {
                    xa_air_parse_caps_loop(tail(xs), (mask | b))
                }
            }
        }
    }
}

/// Canonicalizes textual special floating-point literals (inf, +inf, -inf, nan).
pub fn xa_air_special_float_str(s: Val) -> Val {
    let low = string_downcase(s);
    if ((low == "inf") || (low == "+inf")) {
        "inf"
    } else if (low == "-inf") {
        "-inf"
    } else if (low == "nan") {
        "nan"
    } else {
        None
    }
}

/// Parses an (f ...) float immediate payload, accepting numbers, hex bit patterns, and special floats.
pub fn xa_air_parse_operand_f(v: Val) -> Val {
    if f64p(v) {
        xa_air_ok(vec![sym("imm-f"), f64_to_str(v)])
    } else if numberp(v) {
        xa_air_ok(vec![sym("imm-f"), f64_to_str(f64(v))])
    } else if symbolp(v) {
        let s = symbol_to_string(v);
        if al_truthy(&(xa_air_hex_imm_p(s))) {
            xa_air_ok(vec![sym("imm-f"), s])
        } else {
            let sp = xa_air_special_float_str(s);
            if stringp(sp) {
                xa_air_ok(vec![sym("imm-f"), sp])
            } else {
                xa_air_err(concat("air-parse: invalid (f ...) float literal ", s))
            }
        }
    } else if stringp(v) {
        if al_truthy(&(xa_air_hex_imm_p(v))) {
            xa_air_ok(vec![sym("imm-f"), v])
        } else if al_truthy(&(xa_std_fl_lit_p(v))) {
            xa_air_ok(vec![sym("imm-f"), f64_to_str(f64(v))])
        } else {
            let sp = xa_air_special_float_str(v);
            if stringp(sp) {
                xa_air_ok(vec![sym("imm-f"), sp])
            } else {
                xa_air_err(concat("air-parse: invalid (f ...) float literal ", v))
            }
        }
    } else {
        xa_air_err("air-parse: invalid (f ...) operand")
    }
}

/// Parses a non-block-ref AIR operand (literals, SSA vars, and tagged immediate forms).
pub fn xa_air_parse_simple_operand(form: Val) -> Val {
    if form.is_none() {
        xa_air_ok(vec![sym("imm-nil")])
    } else if (form == true) {
        xa_air_ok(vec![sym("imm-t")])
    } else if symbolp(form) {
        let s = symbol_to_string(form);
        if (s.len() > 0) {
            xa_air_ok(vec![sym("var"), s])
        } else {
            xa_air_err("air-parse: empty var name")
        }
    } else if numberp(form) {
        xa_air_ok(vec![sym("imm-i"), form])
    } else if f64p(form) {
        xa_air_ok(vec![sym("imm-f"), f64_to_str(form)])
    } else if stringp(form) {
        xa_air_ok(vec![sym("imm-str"), form])
    } else if (pairp(form) && al_truthy(&(xa_air_proper_list_p(form)))) {
        let hd = xa_air_ident_str(head(form));
        let n = xa_list_len(form);
        if ((hd == "i") && (n == 2) && numberp(nth(1, form))) {
            xa_air_ok(vec![sym("imm-i"), nth(1, form)])
        } else if ((hd == "f") && (n == 2)) {
            xa_air_parse_operand_f(nth(1, form))
        } else if ((hd == "sym") && (n == 2)) {
            let v = nth(1, form);
            if symbolp(v) {
                xa_air_ok(vec![sym("imm-sym"), symbol_to_string(v)])
            } else if stringp(v) {
                xa_air_ok(vec![sym("imm-sym"), string_downcase(v)])
            } else {
                xa_air_err("air-parse: invalid (sym ...) operand")
            }
        } else if ((hd == "str") && (n == 2) && stringp(nth(1, form))) {
            xa_air_ok(vec![sym("imm-str"), nth(1, form)])
        } else if ((hd == "data") && (n == 2)) {
            let lbl = xa_air_ident_str(nth(1, form));
            if lbl.is_none() {
                xa_air_err("air-parse: invalid (data ...) operand")
            } else {
                xa_air_ok(vec![sym("imm-data"), lbl])
            }
        } else if ((hd == "type") && (n == 2)) {
            let tr = xa_air_parse_type(nth(1, form));
            if al_truthy(&(xa_air_err_p(tr))) {
                tr
            } else {
                xa_air_ok(vec![sym("imm-type"), tail(tr)])
            }
        } else if ((hd == "kind") && (n == 2)) {
            let k = xa_air_ident_str(nth(1, form));
            if al_truthy(&(xa_air_guard_kind_p(k))) {
                xa_air_ok(vec![sym("imm-kind"), k])
            } else {
                xa_air_err("air-parse: unknown kind in (kind ...)")
            }
        } else if ((hd == "fact") && (n == 2)) {
            let fr = xa_air_parse_fact(nth(1, form));
            if al_truthy(&(xa_air_err_p(fr))) {
                fr
            } else {
                xa_air_ok(vec![sym("imm-fact"), tail(fr)])
            }
        } else if (hd == "blk") {
            xa_air_err("air-parse: nested (blk ...) not allowed inside block-ref args")
        } else if ((hd == "v") || (hd == "vec")) {
            let tr = xa_air_parse_type(form);
            if al_truthy(&(xa_air_err_p(tr))) {
                tr
            } else {
                xa_air_ok(vec![sym("imm-type"), tail(tr)])
            }
        } else {
            xa_air_err("air-parse: malformed operand form")
        }
    } else {
        xa_air_err("air-parse: malformed operand")
    }
}

/// Tail-recursively parses the argument operands passed to a block target reference.
pub fn xa_air_parse_blk_ref_args(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let or1 = xa_air_parse_simple_operand(head(xs));
        if al_truthy(&(xa_air_err_p(or1))) {
            or1
        } else {
            xa_air_parse_blk_ref_args(tail(xs), cons(tail(or1), acc))
        }
    }
}

/// Parses a block jump target as either a bare label or (label arg...) carrying block arguments.
pub fn xa_air_parse_blk_ref(form: Val) -> Val {
    if (symbolp(form) || stringp(form)) {
        let bn = xa_air_ident_str(form);
        if bn.is_none() {
            xa_air_err("air-parse: block ref name must be non-empty symbol or string")
        } else {
            xa_air_ok(vec![sym("blk-ref"), bn, None])
        }
    } else if (pairp(form) && al_truthy(&(xa_air_proper_list_p(form)))) {
        let bn = xa_air_ident_str(head(form));
        if bn.is_none() {
            xa_air_err("air-parse: block ref name must be non-empty symbol or string")
        } else {
            let ar = xa_air_parse_blk_ref_args(tail(form), None);
            if al_truthy(&(xa_air_err_p(ar))) {
                ar
            } else {
                xa_air_ok(vec![sym("blk-ref"), bn, tail(ar)])
            }
        }
    } else {
        xa_air_err("air-parse: malformed block ref")
    }
}

/// Parses any instruction operand, routing (blk ...) forms to block-ref parsing and others to simple operands.
pub fn xa_air_parse_operand(form: Val) -> Val {
    if (pairp(form) &&
        al_truthy(&(xa_air_proper_list_p(form))) &&
        (xa_list_len(form) >= 2) &&
        (xa_air_ident_str(head(form)) == "blk")) {
        xa_air_parse_blk_ref(tail(form))
    } else {
        xa_air_parse_simple_operand(form)
    }
}

/// Tests whether an S-expression is a trailing metadata clause (facts, src, ord, reuse, cap, eff, attr).
pub fn xa_air_clause_head_p(x: Val) -> Val {
    if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x)))) {
        let hd = xa_air_ident_str(head(x));
        (
            (hd == "facts") ||
            (
                (hd == "src") ||
                ((hd == "ord") || ((hd == "reuse") || ((hd == "cap") || ((hd == "eff") || (hd == "attr")))))
            )
        )
    } else {
        None
    }
}

/// Rejects (attr k v) keys that have dedicated first-class clause syntax.
pub fn xa_air_reserved_attr_key_p(k: Val) -> Val {
    (
        (k == "ord") ||
        ((k == "reuse") || ((k == "cap") || ((k == "eff") || ((k == "facts") || (k == "src")))))
    )
}

/// Checks whether an attribute alist already contains a key to detect duplicate clauses.
pub fn xa_air_attr_has_key_p(attrs: Val, k: Val) -> Val {
    if attrs.is_none() {
        None
    } else if (nth(0, head(attrs)) == k) {
        true
    } else {
        xa_air_attr_has_key_p(tail(attrs), k)
    }
}

/// Strips trailing metadata clauses off a reversed raw argument list, separating operands from clauses.
pub fn xa_air_split_tail_clauses_loop(rev_xs: Val, clauses: Val) -> Val {
    if (pairp(rev_xs) && al_truthy(&(xa_air_clause_head_p(head(rev_xs))))) {
        xa_air_split_tail_clauses_loop(tail(rev_xs), cons(head(rev_xs), clauses))
    } else {
        cons(reverse(rev_xs), clauses)
    }
}

/// Parses trailing instruction/terminator clauses into (facts src attrs), enforcing uniqueness and domains.
pub fn xa_air_parse_clauses_loop(xs: Val, facts: Val, src: Val, attrs: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(vec![facts, src, reverse(attrs)])
    } else {
        let cl = head(xs);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_err("air-parse: malformed trailing clause")
        } else {
            let hd = xa_air_ident_str(head(cl));
            let n = xa_list_len(cl);
            if (hd == "facts") {
                let fr = xa_air_parse_facts_loop(tail(cl), None);
                if al_truthy(&(xa_air_err_p(fr))) {
                    fr
                } else {
                    xa_air_parse_clauses_loop(tail(xs), xa_append_fast(facts, tail(fr)), src, attrs)
                }
            } else if ((hd == "src") && (n == 2)) {
                let v = nth(1, cl);
                if (v.is_none() || (numberp(v) && (v >= 0) && (v <= 2305843009213693951))) {
                    xa_air_parse_clauses_loop(tail(xs), facts, v, attrs)
                } else {
                    xa_air_err("air-parse: (src ...) expects non-negative fixnum or nil")
                }
            } else if ((hd == "ord") && (n == 2)) {
                let o = xa_air_ident_str(nth(1, cl));
                if ((!stringp(o)) || (!al_truthy(&(xa_air_ord_valid_p(o))))) {
                    xa_air_err("air-parse: invalid (ord ...) clause")
                } else if al_truthy(&(xa_air_attr_has_key_p(attrs, "ord"))) {
                    xa_air_err("air-parse: duplicate (ord ...) clause")
                } else {
                    xa_air_parse_clauses_loop(tail(xs), facts, src, cons(vec!["ord", o], attrs))
                }
            } else if ((hd == "reuse") && (n <= 2)) {
                let rv = (if (n == 2) { nth(1, cl) } else { true });
                if ((!rv.is_none()) && (!(rv == true))) {
                    xa_air_err("air-parse: (reuse ...) expects boolean or no args")
                } else if al_truthy(&(xa_air_attr_has_key_p(attrs, "reuse"))) {
                    xa_air_err("air-parse: duplicate (reuse ...) clause")
                } else {
                    xa_air_parse_clauses_loop(tail(xs), facts, src, cons(vec!["reuse", (if rv.is_none() { None } else { true })], attrs))
                }
            } else if ((hd == "cap") && (n == 2)) {
                let cp = xa_air_ident_str(nth(1, cl));
                if ((!stringp(cp)) || (xa_air_cap_bit(cp) == 0)) {
                    xa_air_err(concat("air-parse: invalid (cap ...) clause ", (if stringp(cp) { cp } else { "" })))
                } else if al_truthy(&(xa_air_attr_has_key_p(attrs, "cap"))) {
                    xa_air_err("air-parse: duplicate (cap ...) clause")
                } else {
                    xa_air_parse_clauses_loop(tail(xs), facts, src, cons(vec!["cap", cp], attrs))
                }
            } else if ((hd == "eff") && (n >= 2)) {
                if al_truthy(&(xa_air_attr_has_key_p(attrs, "eff"))) {
                    xa_air_err("air-parse: duplicate (eff ...) clause")
                } else {
                    let er = xa_air_parse_effs_loop(tail(cl), 0);
                    if al_truthy(&(xa_air_err_p(er))) {
                        er
                    } else {
                        xa_air_parse_clauses_loop(tail(xs), facts, src, cons(vec!["eff", tail(er)], attrs))
                    }
                }
            } else if ((hd == "attr") && (n == 3)) {
                let ak = xa_air_ident_str(nth(1, cl));
                if (!stringp(ak)) {
                    xa_air_err("air-parse: invalid (attr ...) key")
                } else if al_truthy(&(xa_air_reserved_attr_key_p(ak))) {
                    xa_air_err(concat("air-parse: reserved attr key ", ak))
                } else {
                    xa_air_parse_clauses_loop(tail(xs), facts, src, cons(vec![ak, nth(2, cl)], attrs))
                }
            } else {
                xa_air_err(concat("air-parse: invalid or unknown clause ", (if stringp(hd) { hd } else { "" })))
            }
        }
    }
}

/// Tail-recursively parses a homogeneous list of general AIR operands.
pub fn xa_air_parse_op_list_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let or1 = xa_air_parse_operand(head(xs));
        if al_truthy(&(xa_air_err_p(or1))) {
            or1
        } else {
            xa_air_parse_op_list_loop(tail(xs), cons(tail(or1), acc))
        }
    }
}

/// Identifies memory and atomic ops whose first argument is a type token rather than a regular operand.
pub fn xa_air_op_takes_type0_p(op: Val) -> Val {
    (
        (op == "l.load") ||
        (
            (op == "l.load.imm") ||
            (
                (op == "l.load.vol") ||
                (
                    (op == "l.store") ||
                    (
                        (op == "l.loadx") ||
                        (
                            (op == "l.storex") ||
                            (
                                (op == "l.load.acq") ||
                                (
                                    (op == "l.load.sc") ||
                                    (
                                        (op == "l.store.rel") ||
                                        (
                                            (op == "l.store.sc") ||
                                            (
                                                (op == "l.cas") ||
                                                ((op == "l.xchg") || ((op == "l.xadd") || ((op == "v.load") || (op == "v.store"))))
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

/// Identifies call, trap, syscall, and symbol ops whose first argument is a bare symbol name.
pub fn xa_air_op_takes_sym0_p(op: Val) -> Val {
    (
        (op == "call") ||
        (
            (op == "call.u") ||
            (
                (op == "call.rt") ||
                (
                    (op == "call.ext") ||
                    (
                        (op == "call.ext.raw") ||
                        (
                            (op == "tailcall") ||
                            (
                                (op == "tailcall.u") ||
                                (
                                    (op == "tailcall.rt") ||
                                    (
                                        (op == "h.clo.new") ||
                                        ((op == "l.cpu.has") || ((op == "l.sys") || ((op == "l.sym.addr") || (op == "trap"))))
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

/// Identifies guard ops (h.is, h.check) whose first argument is a runtime kind tag.
pub fn xa_air_op_takes_kind0_p(op: Val) -> Val {
    ((op == "h.is") || (op == "h.check"))
}

/// Tests whether a raw argument parses as an explicit (type ...) form or a bare AIR type name.
pub fn xa_air_type_form_p(x: Val) -> Val {
    al_or(
        if pairp(x) {
            if al_truthy(&(xa_air_proper_list_p(x))) {
                (xa_air_ident_str(head(x)) == "type")
            } else {
                None
            }
        } else {
            None
        },
        || (!al_truthy(&(xa_air_err_p(xa_air_parse_type(x)))))
    )
}

/// Parses a leading type argument, accepting either bare type syntax or explicit (type ...).
pub fn xa_air_parse_type_arg0(a0: Val) -> Val {
    if (pairp(a0) && al_truthy(&(xa_air_proper_list_p(a0))) && (xa_air_ident_str(head(a0)) == "type")) {
        xa_air_parse_simple_operand(a0)
    } else {
        let tr = xa_air_parse_type(a0);
        if al_truthy(&(xa_air_err_p(tr))) {
            tr
        } else {
            xa_air_ok(vec![sym("imm-type"), tail(tr)])
        }
    }
}

/// Parses a leading symbol argument, promoting bare symbols or strings to (imm-sym ...) immediates.
pub fn xa_air_parse_sym_arg0(a0: Val) -> Val {
    if (symbolp(a0) && (!(a0 == true))) {
        let s = symbol_to_string(a0);
        if (s.len() > 0) {
            xa_air_ok(vec![sym("imm-sym"), s])
        } else {
            xa_air_err("air-parse: empty symbol arg")
        }
    } else if stringp(a0) {
        if (a0.len() > 0) {
            xa_air_ok(vec![sym("imm-sym"), a0])
        } else {
            xa_air_err("air-parse: empty string arg")
        }
    } else {
        xa_air_parse_operand(a0)
    }
}

/// Checks whether a string is a valid runtime guard kind (header kinds plus fix, nil, number, and list).
pub fn xa_air_guard_kind_p(k: Val) -> Val {
    (
        stringp(k) &&
        (
            (!(k == "t")) &&
            (
                (k == "fix") ||
                ((k == "nil") || ((k == "number") || ((k == "list") || (!xa_air_kind_info(k).is_none()))))
            )
        )
    )
}

/// Parses a leading kind argument for h.is/h.check, accepting bare names or (kind ...).
pub fn xa_air_parse_kind_arg0(a0: Val) -> Val {
    if (pairp(a0) && al_truthy(&(xa_air_proper_list_p(a0))) && (xa_air_ident_str(head(a0)) == "kind")) {
        xa_air_parse_simple_operand(a0)
    } else {
        let k = xa_air_ident_str(a0);
        if al_truthy(&(xa_air_guard_kind_p(k))) {
            xa_air_ok(vec![sym("imm-kind"), k])
        } else {
            xa_air_err(concat("air-parse: unknown kind ", (if stringp(k) { k } else { "" })))
        }
    }
}

/// Parses the refinement fact argument of h.refine, accepting bare fact syntax or (fact ...).
pub fn xa_air_parse_fact_arg(a1: Val) -> Val {
    if (pairp(a1) && al_truthy(&(xa_air_proper_list_p(a1))) && (xa_air_ident_str(head(a1)) == "fact")) {
        xa_air_parse_simple_operand(a1)
    } else {
        let fr = xa_air_parse_fact(a1);
        if al_truthy(&(xa_air_err_p(fr))) {
            fr
        } else {
            xa_air_ok(vec![sym("imm-fact"), tail(fr)])
        }
    }
}

/// Parses a switch or h.case arm key (integer, symbol, string, (i ...), or (sym ...)).
pub fn xa_air_parse_sw_key(k: Val) -> Val {
    if numberp(k) {
        xa_air_ok(k)
    } else if symbolp(k) {
        let s = symbol_to_string(k);
        if (s.len() > 0) {
            xa_air_ok(s)
        } else {
            xa_air_err("air-parse: empty switch key")
        }
    } else if stringp(k) {
        if (k.len() > 0) {
            xa_air_ok(k)
        } else {
            xa_air_err("air-parse: empty switch key")
        }
    } else if (pairp(k) &&
        al_truthy(&(xa_air_proper_list_p(k))) &&
        (xa_air_ident_str(head(k)) == "sym") &&
        (xa_list_len(k) == 2)) {
        let s = xa_air_ident_str(nth(1, k));
        if stringp(s) {
            xa_air_ok(s)
        } else {
            xa_air_err("air-parse: invalid switch key")
        }
    } else if (pairp(k) &&
        al_truthy(&(xa_air_proper_list_p(k))) &&
        (xa_air_ident_str(head(k)) == "i") &&
        (xa_list_len(k) == 2) &&
        numberp(nth(1, k))) {
        xa_air_ok(nth(1, k))
    } else {
        xa_air_err("air-parse: invalid switch key")
    }
}

/// Parses a single (key target) branch arm into a (sw-arm key blk-ref) record.
pub fn xa_air_parse_sw_arm(arm: Val) -> Val {
    if (!(pairp(arm) && al_truthy(&(xa_air_proper_list_p(arm))) && (xa_list_len(arm) == 2))) {
        xa_air_err("air-parse: malformed switch arm")
    } else {
        let kr = xa_air_parse_sw_key(head(arm));
        if al_truthy(&(xa_air_err_p(kr))) {
            kr
        } else {
            let br1 = xa_air_parse_blk_ref(nth(1, arm));
            if al_truthy(&(xa_air_err_p(br1))) {
                br1
            } else {
                xa_air_ok(vec![sym("sw-arm"), tail(kr), tail(br1)])
            }
        }
    }
}

/// Tail-recursively parses a list of switch arms into sw-arm records.
pub fn xa_air_parse_sw_arms_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let ar = xa_air_parse_sw_arm(head(xs));
        if al_truthy(&(xa_air_err_p(ar))) {
            ar
        } else {
            xa_air_parse_sw_arms_loop(tail(xs), cons(tail(ar), acc))
        }
    }
}

/// Checks whether an element has the 2-item proper-list shape of a grouped switch arm.
pub fn xa_air_grouped_sw_arm_elem_p(a: Val) -> Val {
    if pairp(a) {
        (if al_truthy(&(xa_air_proper_list_p(a))) { (xa_list_len(a) == 2) } else { None })
    } else {
        None
    }
}

/// Verifies that every entry in a candidate grouped switch-arm list has valid 2-item arm shape.
pub fn xa_air_all_sw_arms_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xa_air_grouped_sw_arm_elem_p(head(xs)))) {
        xa_air_all_sw_arms_p(tail(xs))
    } else {
        None
    }
}

/// Distinguishes grouped ((k blk) ...) switch syntax from flat arm lists or tagged (i/sym ...) operands.
pub fn xa_air_grouped_sw_arms_p(r1: Val) -> Val {
    if r1.is_none() {
        true
    } else if (pairp(r1) && al_truthy(&(xa_air_proper_list_p(r1))) && al_truthy(&(xa_air_all_sw_arms_p(r1)))) {
        let a0 = head(r1);
        let hd = xa_air_ident_str(head(a0));
        (((!(hd == "i")) && (!(hd == "sym"))) || pairp(nth(1, a0)))
    } else {
        None
    }
}

/// Recognizes a (default target) clause in switch and h.case forms.
pub fn xa_air_default_clause_p(x: Val) -> Val {
    if pairp(x) {
        if al_truthy(&(xa_air_proper_list_p(x))) {
            ((xa_list_len(x) == 2) && (xa_air_ident_str(head(x)) == "default"))
        } else {
            None
        }
    } else {
        None
    }
}

/// Identifies S-expression heads that denote tagged AIR operands rather than h.case dispatch arms.
pub fn xa_air_operand_tag_hd_p(hd: Val) -> Val {
    (
        (hd == "i") ||
        (
            (hd == "f") ||
            (
                (hd == "sym") ||
                (
                    (hd == "str") ||
                    ((hd == "data") || ((hd == "type") || ((hd == "kind") || ((hd == "fact") || (hd == "blk")))))
                )
            )
        )
    )
}

/// Parses flat h.case arguments, disambiguating (default ...), tagged operands, and (key target) arms.
pub fn xa_air_parse_hcase_flat_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let x = head(xs);
        if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x))) && (xa_list_len(x) == 2)) {
            let hd = xa_air_ident_str(head(x));
            let x1 = nth(1, x);
            if (hd == "default") {
                let dr = xa_air_parse_blk_ref(x1);
                if al_truthy(&(xa_air_err_p(dr))) {
                    dr
                } else {
                    xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(dr), acc))
                }
            } else if (al_truthy(&(xa_air_operand_tag_hd_p(hd))) && (!pairp(x1))) {
                let or1 = xa_air_parse_operand(x);
                if al_truthy(&(xa_air_err_p(or1))) {
                    or1
                } else {
                    xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(or1), acc))
                }
            } else {
                let ar = xa_air_parse_sw_arm(x);
                if al_truthy(&(xa_air_err_p(ar))) {
                    ar
                } else {
                    xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(ar), acc))
                }
            }
        } else {
            let or1 = xa_air_parse_operand(x);
            if al_truthy(&(xa_air_err_p(or1))) {
                or1
            } else {
                xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(or1), acc))
            }
        }
    }
}

/// Parses h.case arms and optional default target in either grouped or flat textual syntax.
pub fn xa_air_parse_hcase_tail(rest: Val) -> Val {
    if rest.is_none() {
        xa_air_ok(None)
    } else {
        let r1 = head(rest);
        let tail_2 = tail(rest);
        if (al_truthy(&(xa_air_grouped_sw_arms_p(r1))) &&
            (tail_2.is_none() || al_truthy(&(xa_air_default_clause_p(head(tail_2)))))) {
            let ar = xa_air_parse_sw_arms_loop(r1, None);
            if al_truthy(&(xa_air_err_p(ar))) {
                ar
            } else if tail_2.is_none() {
                xa_air_ok(tail(ar))
            } else {
                let dr = xa_air_parse_blk_ref(nth(1, head(tail_2)));
                let rr = xa_air_parse_op_list_loop(tail(tail_2), None);
                if al_truthy(&(xa_air_err_p(dr))) {
                    dr
                } else if al_truthy(&(xa_air_err_p(rr))) {
                    rr
                } else {
                    xa_air_ok(xa_append_fast(tail(ar), cons(tail(dr), tail(rr))))
                }
            }
        } else {
            xa_air_parse_hcase_flat_loop(rest, None)
        }
    }
}

/// Parses a leading type argument followed by standard operands for typed memory and cast ops.
pub fn xa_air_parse_typed0_and_rest(a0: Val, rest: Val) -> Val {
    let r0 = xa_air_parse_type_arg0(a0);
    if al_truthy(&(xa_air_err_p(r0))) {
        r0
    } else {
        let rr = xa_air_parse_op_list_loop(rest, None);
        if al_truthy(&(xa_air_err_p(rr))) {
            rr
        } else {
            xa_air_ok(cons(tail(r0), tail(rr)))
        }
    }
}

/// Parses a leading symbol argument followed by standard operands for calls, traps, and intrinsics.
pub fn xa_air_parse_sym0_and_rest(a0: Val, rest: Val) -> Val {
    let r0 = xa_air_parse_sym_arg0(a0);
    if al_truthy(&(xa_air_err_p(r0))) {
        r0
    } else {
        let rr = xa_air_parse_op_list_loop(rest, None);
        if al_truthy(&(xa_air_err_p(rr))) {
            rr
        } else {
            xa_air_ok(cons(tail(r0), tail(rr)))
        }
    }
}

/// Parses l.tc.load/l.tc.store arguments, handling the optional leading type before the TC slot name.
pub fn xa_air_parse_tc_args(op: Val, a0: Val, rest: Val, n: Val) -> Val {
    if (((op == "l.tc.load") && ((n == 2) || (n == 3))) ||
        ((op == "l.tc.store") && ((n == 3) || (n == 4)))) {
        if al_truthy(&(xa_air_type_form_p(a0))) {
            let r0 = xa_air_parse_type_arg0(a0);
            let r1 = xa_air_parse_sym_arg0(head(rest));
            let rr = xa_air_parse_op_list_loop(tail(rest), None);
            if al_truthy(&(xa_air_err_p(r0))) {
                r0
            } else if al_truthy(&(xa_air_err_p(r1))) {
                r1
            } else if al_truthy(&(xa_air_err_p(rr))) {
                rr
            } else {
                xa_air_ok(cons(tail(r0), cons(tail(r1), tail(rr))))
            }
        } else {
            xa_air_parse_sym0_and_rest(a0, rest)
        }
    } else {
        xa_air_parse_sym0_and_rest(a0, rest)
    }
}

/// Identifies conversion and broadcast ops that accept an optional leading target-type argument.
pub fn xa_air_parse_opt_width_op_p(op: Val) -> Val {
    (
        (op == "l.zext") ||
        (
            (op == "l.sext") ||
            (
                (op == "l.trunc") ||
                (
                    (op == "l.bitcast") ||
                    ((op == "v.broadcast") || ((op == "v.movemask") || ((op == "v.widen") || (op == "v.extract"))))
                )
            )
        )
    )
}

/// Dispatches op-specific argument parsing so bare types, symbols, kinds, facts, and h.case arms normalize cleanly.
pub fn xa_air_parse_op_args(op: Val, raw_args: Val) -> Val {
    if raw_args.is_none() {
        xa_air_ok(None)
    } else {
        let a0 = head(raw_args);
        let rest = tail(raw_args);
        let n = xa_list_len(raw_args);
        if al_truthy(&(xa_air_op_takes_type0_p(op))) {
            xa_air_parse_typed0_and_rest(a0, rest)
        } else if ((op == "l.tc.load") || (op == "l.tc.store")) {
            xa_air_parse_tc_args(op, a0, rest, n)
        } else if ((op == "l.store.wb") && (n == 4) && al_truthy(&(xa_air_type_form_p(a0)))) {
            xa_air_parse_typed0_and_rest(a0, rest)
        } else if (al_truthy(&(xa_air_parse_opt_width_op_p(op))) &&
            (n == 2) &&
            al_truthy(&(xa_air_type_form_p(a0)))) {
            xa_air_parse_typed0_and_rest(a0, rest)
        } else if al_truthy(&(xa_air_op_takes_sym0_p(op))) {
            xa_air_parse_sym0_and_rest(a0, rest)
        } else if al_truthy(&(xa_air_op_takes_kind0_p(op))) {
            let r0 = xa_air_parse_kind_arg0(a0);
            if al_truthy(&(xa_air_err_p(r0))) {
                r0
            } else {
                let rr = xa_air_parse_op_list_loop(rest, None);
                if al_truthy(&(xa_air_err_p(rr))) {
                    rr
                } else {
                    xa_air_ok(cons(tail(r0), tail(rr)))
                }
            }
        } else if ((op == "h.refine") && (n == 2)) {
            let r0 = xa_air_parse_operand(a0);
            if al_truthy(&(xa_air_err_p(r0))) {
                r0
            } else {
                let r1 = xa_air_parse_fact_arg(nth(1, raw_args));
                if al_truthy(&(xa_air_err_p(r1))) {
                    r1
                } else {
                    xa_air_ok(vec![tail(r0), tail(r1)])
                }
            }
        } else if ((op == "h.catch.enter") && (n == 1)) {
            let br1 = if (pairp(a0) && al_truthy(&(xa_air_proper_list_p(a0))) && (xa_air_ident_str(head(a0)) == "blk")) {
                xa_air_parse_blk_ref(tail(a0))
            } else {
                xa_air_parse_blk_ref(a0)
            };
            if al_truthy(&(xa_air_err_p(br1))) {
                br1
            } else {
                xa_air_ok(vec![tail(br1)])
            }
        } else if ((op == "l.fcmp") &&
            (n == 3) &&
            (symbolp(a0) ||
                stringp(a0) ||
                (pairp(a0) && al_truthy(&(xa_air_proper_list_p(a0))) && (xa_air_ident_str(head(a0)) == "sym")))) {
            xa_air_parse_sym0_and_rest(a0, rest)
        } else if ((op == "v.reduce") &&
            ((n == 2) || (n == 3)) &&
            (symbolp(a0) ||
                stringp(a0) ||
                (pairp(a0) && al_truthy(&(xa_air_proper_list_p(a0))) && (xa_air_ident_str(head(a0)) == "sym")))) {
            xa_air_parse_sym0_and_rest(a0, rest)
        } else if ((op == "l.fence") && (n == 1) && symbolp(a0)) {
            let s = xa_air_ident_str(a0);
            if s.is_none() {
                xa_air_err("air-parse: empty fence ordering")
            } else {
                xa_air_ok(vec![vec![sym("imm-sym"), s]])
            }
        } else if (op == "h.struct.new") {
            let k0 = xa_air_ident_str(a0);
            if (stringp(k0) && (!xa_air_kind_info(k0).is_none())) {
                let rr = xa_air_parse_op_list_loop(rest, None);
                if al_truthy(&(xa_air_err_p(rr))) {
                    rr
                } else {
                    xa_air_ok(cons(vec![sym("imm-kind"), k0], tail(rr)))
                }
            } else {
                xa_air_parse_op_list_loop(raw_args, None)
            }
        } else if ((op == "h.struct.get") && (n == 3)) {
            let k0 = xa_air_ident_str(a0);
            if (stringp(k0) && (!xa_air_kind_info(k0).is_none())) {
                let rr = xa_air_parse_op_list_loop(rest, None);
                if al_truthy(&(xa_air_err_p(rr))) {
                    rr
                } else {
                    xa_air_ok(cons(vec![sym("imm-kind"), k0], tail(rr)))
                }
            } else {
                xa_air_parse_op_list_loop(raw_args, None)
            }
        } else if (op == "h.case") {
            let r0 = xa_air_parse_operand(a0);
            if al_truthy(&(xa_air_err_p(r0))) {
                r0
            } else {
                let rr = xa_air_parse_hcase_tail(rest);
                if al_truthy(&(xa_air_err_p(rr))) {
                    rr
                } else {
                    xa_air_ok(cons(tail(r0), tail(rr)))
                }
            }
        } else {
            xa_air_parse_op_list_loop(raw_args, None)
        }
    }
}

/// Parses a single SSA destination as either a bare name (defaulting to val) or (name type).
pub fn xa_air_parse_dst_spec(spec: Val) -> Val {
    if symbolp(spec) {
        let nm = xa_air_val_ident_str(spec);
        if nm.is_none() {
            xa_air_err("air-parse: invalid dst name")
        } else {
            xa_air_ok(vec![nm, "val"])
        }
    } else if stringp(spec) {
        let nm = xa_air_val_ident_str(spec);
        if nm.is_none() {
            xa_air_err("air-parse: invalid dst name")
        } else {
            xa_air_ok(vec![nm, "val"])
        }
    } else if (pairp(spec) && al_truthy(&(xa_air_proper_list_p(spec))) && (xa_list_len(spec) == 2)) {
        let nm = xa_air_val_ident_str(head(spec));
        if nm.is_none() {
            xa_air_err("air-parse: dst name must be non-empty symbol or string (not t)")
        } else {
            let tr = xa_air_parse_type(nth(1, spec));
            if al_truthy(&(xa_air_err_p(tr))) {
                tr
            } else {
                xa_air_ok(vec![nm, tail(tr)])
            }
        }
    } else {
        xa_air_err("air-parse: malformed dst spec")
    }
}

/// Tail-recursively parses a multi-destination list for instructions returning multiple SSA values.
pub fn xa_air_parse_dsts_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let dr = xa_air_parse_dst_spec(head(xs));
        if al_truthy(&(xa_air_err_p(dr))) {
            dr
        } else {
            xa_air_parse_dsts_loop(tail(xs), cons(tail(dr), acc))
        }
    }
}

/// Disambiguates a single typed destination (v i64) from a 2-element list of untyped destinations.
pub fn xa_air_single_typed_dst_p(dst_form: Val) -> Val {
    if (pairp(dst_form) &&
        al_truthy(&(xa_air_proper_list_p(dst_form))) &&
        (xa_list_len(dst_form) == 2)) {
        let nm = head(dst_form);
        let ty = nth(1, dst_form);
        ((!xa_air_val_ident_str(nm).is_none()) && (!al_truthy(&(xa_air_err_p(xa_air_parse_type(ty))))))
    } else {
        None
    }
}

/// Parses the destination clause of (= dst ...) for bare, single-typed, or multi-value bindings.
pub fn xa_air_parse_dsts(dst_form: Val) -> Val {
    if dst_form.is_none() {
        xa_air_ok(None)
    } else if symbolp(dst_form) {
        let nm = xa_air_val_ident_str(dst_form);
        if nm.is_none() {
            xa_air_err("air-parse: invalid dst name")
        } else {
            xa_air_ok(vec![vec![nm, "val"]])
        }
    } else if al_truthy(&(xa_air_single_typed_dst_p(dst_form))) {
        let tr = xa_air_parse_type(nth(1, dst_form));
        xa_air_ok(vec![vec![xa_air_val_ident_str(head(dst_form)), tail(tr)]])
    } else if (pairp(dst_form) && al_truthy(&(xa_air_proper_list_p(dst_form)))) {
        xa_air_parse_dsts_loop(dst_form, None)
    } else {
        xa_air_err("air-parse: malformed dst list")
    }
}

/// Parses a single AIR instruction in either (= dst (op ...)) or void (op ...) form with trailing clauses.
pub fn xa_air_parse_inst(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))))) {
        xa_air_err("air-parse: malformed instruction")
    } else {
        let hd = xa_air_ident_str(head(form));
        if (hd == "=") {
            if (xa_list_len(form) < 3) {
                xa_air_err("air-parse: (= dst (op ...)) requires dst and op form")
            } else {
                let dr = xa_air_parse_dsts(nth(1, form));
                let opform = nth(2, form);
                let clauses = tail(tail(tail(form)));
                if al_truthy(&(xa_air_err_p(dr))) {
                    dr
                } else if tail(dr).is_none() {
                    xa_air_err("air-parse: = requires at least one destination")
                } else if (!(pairp(opform) && al_truthy(&(xa_air_proper_list_p(opform))))) {
                    xa_air_err("air-parse: expected (op args...) in =")
                } else {
                    let op = xa_air_ident_str(head(opform));
                    if op.is_none() {
                        xa_air_err("air-parse: op must be non-empty symbol or string")
                    } else {
                        let ar = xa_air_parse_op_args(op, tail(opform));
                        let cr = xa_air_parse_clauses_loop(clauses, None, None, None);
                        if al_truthy(&(xa_air_err_p(ar))) {
                            ar
                        } else if al_truthy(&(xa_air_err_p(cr))) {
                            cr
                        } else {
                            let cinfo = tail(cr);
                            xa_air_ok(xa_air_mk_inst(tail(dr), op, tail(ar), nth(0, cinfo), nth(1, cinfo), nth(2, cinfo)))
                        }
                    }
                }
            }
        } else {
            let split = xa_air_split_tail_clauses_loop(reverse(tail(form)), None);
            let raw_args = head(split);
            let clauses = tail(split);
            if hd.is_none() {
                xa_air_err("air-parse: op must be non-empty symbol or string")
            } else {
                let ar = xa_air_parse_op_args(hd, raw_args);
                let cr = xa_air_parse_clauses_loop(clauses, None, None, None);
                if al_truthy(&(xa_air_err_p(ar))) {
                    ar
                } else if al_truthy(&(xa_air_err_p(cr))) {
                    cr
                } else {
                    let cinfo = tail(cr);
                    xa_air_ok(xa_air_mk_inst(None, hd, tail(ar), nth(0, cinfo), nth(1, cinfo), nth(2, cinfo)))
                }
            }
        }
    }
}

/// Parses a jump terminator supporting both (jump (blk args...)) and shorthand (jump blk args...).
pub fn xa_air_parse_jump_term(raw_args: Val) -> Val {
    if raw_args.is_none() {
        xa_air_err("air-parse: jump requires target block")
    } else if ((xa_list_len(raw_args) == 1) && pairp(head(raw_args))) {
        let br1 = xa_air_parse_blk_ref(head(raw_args));
        if al_truthy(&(xa_air_err_p(br1))) {
            br1
        } else {
            xa_air_ok(vec![tail(br1)])
        }
    } else {
        let bn = xa_air_ident_str(head(raw_args));
        if bn.is_none() {
            xa_air_err("air-parse: jump target must be block name")
        } else {
            let ar = xa_air_parse_blk_ref_args(tail(raw_args), None);
            if al_truthy(&(xa_air_err_p(ar))) {
                ar
            } else {
                xa_air_ok(vec![vec![sym("blk-ref"), bn, tail(ar)]])
            }
        }
    }
}

/// Parses a conditional br terminator's condition operand and true/false block references.
pub fn xa_air_parse_br_term(raw_args: Val) -> Val {
    if (!(xa_list_len(raw_args) == 3)) {
        xa_air_err("air-parse: br requires cond and 2 branch targets")
    } else {
        let cnd = xa_air_parse_operand(nth(0, raw_args));
        let b1 = xa_air_parse_blk_ref(nth(1, raw_args));
        let b2 = xa_air_parse_blk_ref(nth(2, raw_args));
        if al_truthy(&(xa_air_err_p(cnd))) {
            cnd
        } else if al_truthy(&(xa_air_err_p(b1))) {
            b1
        } else if al_truthy(&(xa_air_err_p(b2))) {
            b2
        } else {
            xa_air_ok(vec![tail(cnd), tail(b1), tail(b2)])
        }
    }
}

/// Splits flat switch arguments at the (default ...) clause into arms, default, and trailing clauses.
pub fn xa_air_split_switch_flat(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_err("air-parse: switch missing (default ...) clause")
    } else if al_truthy(&(xa_air_default_clause_p(head(xs)))) {
        xa_air_ok(vec![reverse(acc), head(xs), tail(xs)])
    } else {
        xa_air_split_switch_flat(tail(xs), cons(head(xs), acc))
    }
}

/// Parses a switch terminator in grouped or flat arm syntax along with its default target and clauses.
pub fn xa_air_parse_switch_term(raw_args: Val) -> Val {
    if (xa_list_len(raw_args) < 2) {
        xa_air_err("air-parse: switch requires value, arms, and default")
    } else {
        let vr = xa_air_parse_operand(head(raw_args));
        let rest = tail(raw_args);
        if al_truthy(&(xa_air_err_p(vr))) {
            vr
        } else {
            let r1 = head(rest);
            if (al_truthy(&(xa_air_grouped_sw_arms_p(r1))) &&
                (xa_list_len(rest) >= 2) &&
                al_truthy(&(xa_air_default_clause_p(nth(1, rest))))) {
                let ar = xa_air_parse_sw_arms_loop(r1, None);
                let dr = xa_air_parse_blk_ref(nth(1, nth(1, rest)));
                let cr = xa_air_parse_clauses_loop(tail(tail(rest)), None, None, None);
                if al_truthy(&(xa_air_err_p(ar))) {
                    ar
                } else if al_truthy(&(xa_air_err_p(dr))) {
                    dr
                } else if al_truthy(&(xa_air_err_p(cr))) {
                    cr
                } else {
                    xa_air_ok(vec![cons(tail(vr), xa_append_fast(tail(ar), vec![tail(dr)])), tail(cr)])
                }
            } else {
                let sr = xa_air_split_switch_flat(rest, None);
                if al_truthy(&(xa_air_err_p(sr))) {
                    sr
                } else {
                    let sinfo = tail(sr);
                    let ar = xa_air_parse_sw_arms_loop(nth(0, sinfo), None);
                    let dr = xa_air_parse_blk_ref(nth(1, nth(1, sinfo)));
                    let cr = xa_air_parse_clauses_loop(nth(2, sinfo), None, None, None);
                    if al_truthy(&(xa_air_err_p(ar))) {
                        ar
                    } else if al_truthy(&(xa_air_err_p(dr))) {
                        dr
                    } else if al_truthy(&(xa_air_err_p(cr))) {
                        cr
                    } else {
                        xa_air_ok(vec![cons(tail(vr), xa_append_fast(tail(ar), vec![tail(dr)])), tail(cr)])
                    }
                }
            }
        }
    }
}

/// Validates that a parsed terminator carries no (facts ...) clause and constructs the air-term record.
pub fn xa_air_finish_term(op: Val, args: Val, ci: Val) -> Val {
    if (!(nth(0, ci)).is_none()) {
        xa_air_err("air-parse: terminators cannot have (facts ...) clause")
    } else {
        xa_air_ok(xa_air_mk_term(op, args, nth(1, ci), nth(2, ci)))
    }
}

/// Parses a basic block's final terminator form (br, switch, jump, ret, tailcall, trap, unreachable, h.catch-ret).
pub fn xa_air_parse_term(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))))) {
        xa_air_err("air-parse: malformed terminator")
    } else {
        let op = xa_air_ident_str(head(form));
        if op.is_none() {
            xa_air_err("air-parse: terminator op must be symbol or string")
        } else if (op == "=") {
            xa_air_err("air-parse: block cannot end with = instruction")
        } else if (op == "br") {
            let raw = tail(form);
            if (xa_list_len(raw) < 3) {
                xa_air_err("air-parse: br requires cond and 2 targets")
            } else {
                let fixed = vec![nth(0, raw), nth(1, raw), nth(2, raw)];
                let clauses = tail(tail(tail(raw)));
                let brr = xa_air_parse_br_term(fixed);
                let cr = xa_air_parse_clauses_loop(clauses, None, None, None);
                if al_truthy(&(xa_air_err_p(brr))) {
                    brr
                } else if al_truthy(&(xa_air_err_p(cr))) {
                    cr
                } else {
                    xa_air_finish_term(op, tail(brr), tail(cr))
                }
            }
        } else if (op == "switch") {
            let swr = xa_air_parse_switch_term(tail(form));
            if al_truthy(&(xa_air_err_p(swr))) {
                swr
            } else {
                let swi = tail(swr);
                xa_air_finish_term(op, nth(0, swi), nth(1, swi))
            }
        } else if (op == "jump") {
            let raw = tail(form);
            if raw.is_none() {
                xa_air_err("air-parse: jump requires target block")
            } else {
                let split = xa_air_split_tail_clauses_loop(reverse(tail(raw)), None);
                let raw_args = cons(head(raw), head(split));
                let clauses = tail(split);
                let ar = xa_air_parse_jump_term(raw_args);
                let cr = xa_air_parse_clauses_loop(clauses, None, None, None);
                if al_truthy(&(xa_air_err_p(ar))) {
                    ar
                } else if al_truthy(&(xa_air_err_p(cr))) {
                    cr
                } else {
                    xa_air_finish_term(op, tail(ar), tail(cr))
                }
            }
        } else {
            let split = xa_air_split_tail_clauses_loop(reverse(tail(form)), None);
            let raw_args = head(split);
            let clauses = tail(split);
            let ar = xa_air_parse_op_args(op, raw_args);
            let cr = xa_air_parse_clauses_loop(clauses, None, None, None);
            if al_truthy(&(xa_air_err_p(ar))) {
                ar
            } else if al_truthy(&(xa_air_err_p(cr))) {
                cr
            } else {
                xa_air_finish_term(op, tail(ar), tail(cr))
            }
        }
    }
}

/// Tests whether an opcode mnemonic names a block terminator rather than an ordinary instruction.
pub fn xa_air_term_op_p(op: Val) -> Val {
    let info = xa_air_op_info_term(op);
    (!info.is_none())
}

/// Tail-recursively parses a list of non-empty symbol or string attribute tags.
pub fn xa_air_parse_str_attrs_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(reverse(acc))
    } else {
        let s = xa_air_ident_str(head(xs));
        if stringp(s) {
            xa_air_parse_str_attrs_loop(tail(xs), cons(s, acc))
        } else {
            xa_air_err("air-parse: attr must be non-empty symbol or string")
        }
    }
}

/// Parses a block's body forms into sequential instructions and requires the final form to be a terminator.
pub fn xa_air_parse_blk_insts_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_err("air-parse: block missing terminator")
    } else if tail(xs).is_none() {
        let lastf = head(xs);
        if (!(pairp(lastf) && al_truthy(&(xa_air_proper_list_p(lastf))))) {
            xa_air_err("air-parse: malformed block terminator")
        } else {
            let hd = xa_air_ident_str(head(lastf));
            if (hd == "=") {
                xa_air_err("air-parse: block cannot end with = instruction")
            } else if (stringp(hd) && (!al_truthy(&(xa_air_term_op_p(hd)))) && (!xa_air_op_info(hd).is_none())) {
                xa_air_err(concat("air-parse: block missing terminator after ", hd))
            } else {
                let tr = xa_air_parse_term(lastf);
                if al_truthy(&(xa_air_err_p(tr))) {
                    tr
                } else {
                    xa_air_ok(cons(reverse(acc), tail(tr)))
                }
            }
        }
    } else {
        let ir = xa_air_parse_inst(head(xs));
        if al_truthy(&(xa_air_err_p(ir))) {
            ir
        } else {
            xa_air_parse_blk_insts_loop(tail(xs), cons(tail(ir), acc))
        }
    }
}

/// Parses a (block name (params...) [(attrs ...)] insts... term) form into an air-blk record.
pub fn xa_air_parse_block(form: Val, blk_id: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))) && (xa_list_len(form) >= 4))) {
        xa_air_err("air-parse: malformed block form")
    } else {
        let hd = xa_air_ident_str(head(form));
        let bname = xa_air_ident_str(nth(1, form));
        let pforms = nth(2, form);
        let rest = tail(tail(tail(form)));
        if (!(hd == "block")) {
            xa_air_err("air-parse: expected (block ...)")
        } else if bname.is_none() {
            xa_air_err("air-parse: block name must be non-empty symbol or string")
        } else if (!al_truthy(&(xa_air_proper_list_p(pforms)))) {
            xa_air_err("air-parse: block params must be a proper list")
        } else {
            let pr = xa_air_parse_params_loop(pforms, None);
            if al_truthy(&(xa_air_err_p(pr))) {
                pr
            } else {
                let has_attrs = if pairp(rest) {
                    if pairp(head(rest)) {
                        if al_truthy(&(xa_air_proper_list_p(head(rest)))) {
                            (xa_air_ident_str(head(head(rest))) == "attrs")
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                };
                let ar = if al_truthy(&(has_attrs)) {
                    xa_air_parse_str_attrs_loop(tail(head(rest)), None)
                } else {
                    xa_air_ok(None)
                };
                let body = (if al_truthy(&(has_attrs)) { tail(rest) } else { rest });
                if al_truthy(&(xa_air_err_p(ar))) {
                    ar
                } else {
                    let br1 = xa_air_parse_blk_insts_loop(body, None);
                    if al_truthy(&(xa_air_err_p(br1))) {
                        br1
                    } else {
                        let ilist = head(tail(br1));
                        let term = tail(tail(br1));
                        xa_air_ok(xa_air_mk_blk(blk_id, bname, tail(pr), xa_air_list_to_vec(ilist), term, tail(ar)))
                    }
                }
            }
        }
    }
}

/// Registers block parameter SSA bindings into the function value table, rejecting duplicate names.
pub fn xa_air_reg_params_valtbl(params: Val, blk_id: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if params.is_none() {
        xa_air_ok(vec![valtbl, valord_rev, vid])
    } else {
        let p = head(params);
        let pname = nth(0, p);
        let pty = nth(1, p);
        let pfacts = nth(2, p);
        if al_truthy(&(xa_sb_has_p(pname, valtbl))) {
            xa_air_err(concat("air-parse: duplicate SSA value ", pname))
        } else {
            xa_air_reg_params_valtbl(tail(params), blk_id, xa_sb_put(pname, vec![vid, pty, pfacts, blk_id, -1, "param"], valtbl), cons(pname, valord_rev), al_wrap((vid + 1)))
        }
    }
}

/// Registers an instruction's SSA destination bindings into the value table, rejecting duplicate names.
pub fn xa_air_reg_dsts_valtbl(dsts: Val, op: Val, facts: Val, blk_id: Val, idx: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if dsts.is_none() {
        xa_air_ok(vec![valtbl, valord_rev, vid])
    } else {
        let d = head(dsts);
        let dname = nth(0, d);
        let dty = nth(1, d);
        if al_truthy(&(xa_sb_has_p(dname, valtbl))) {
            xa_air_err(concat("air-parse: duplicate SSA value ", dname))
        } else {
            xa_air_reg_dsts_valtbl(tail(dsts), op, facts, blk_id, idx, xa_sb_put(dname, vec![vid, dty, facts, blk_id, idx, op], valtbl), cons(dname, valord_rev), al_wrap((vid + 1)))
        }
    }
}

/// Walks all instructions in a block to populate the function's SSA value table and definition order.
pub fn xa_air_reg_insts_valtbl(insts: Val, i: Val, n: Val, blk_id: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if (i >= n) {
        xa_air_ok(vec![valtbl, valord_rev, vid])
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let op = xa_air_inst_op(ins);
        let facts = xa_air_inst_facts(ins);
        let str_2 = xa_air_reg_dsts_valtbl(dsts, op, facts, blk_id, i, valtbl, valord_rev, vid);
        if al_truthy(&(xa_air_err_p(str_2))) {
            str_2
        } else {
            let st = tail(str_2);
            xa_air_reg_insts_valtbl(insts, al_wrap((i + 1)), n, blk_id, nth(0, st), nth(1, st), nth(2, st))
        }
    }
}

/// Parses all blocks in a function while building its value table, definition order, and block-name index.
pub fn xa_air_parse_blocks_loop(bforms: Val, blk_id: Val, blk_acc: Val, valtbl: Val, valord_rev: Val, vid: Val, blkidx: Val) -> Val {
    if bforms.is_none() {
        xa_air_ok(vec![reverse(blk_acc), valtbl, reverse(valord_rev), blkidx])
    } else {
        let br1 = xa_air_parse_block(head(bforms), blk_id);
        if al_truthy(&(xa_air_err_p(br1))) {
            br1
        } else {
            let blk = tail(br1);
            let bname = xa_air_blk_name(blk);
            let nblkidx = if (!(al_truthy(&(xa_sb_has_p(bname, blkidx))))) {
                xa_sb_put(bname, blk_id, blkidx)
            } else {
                blkidx
            };
            let stpr = xa_air_reg_params_valtbl(xa_air_blk_params(blk), blk_id, valtbl, valord_rev, vid);
            if al_truthy(&(xa_air_err_p(stpr))) {
                stpr
            } else {
                let stp = tail(stpr);
                let insts = xa_air_blk_insts(blk);
                let stir = xa_air_reg_insts_valtbl(insts, 0, insts.len(), blk_id, nth(0, stp), nth(1, stp), nth(2, stp));
                if al_truthy(&(xa_air_err_p(stir))) {
                    stir
                } else {
                    let sti = tail(stir);
                    xa_air_parse_blocks_loop(tail(bforms), al_wrap((blk_id + 1)), cons(blk, blk_acc), nth(0, sti), nth(1, sti), nth(2, sti), nblkidx)
                }
            }
        }
    }
}

/// Validates that an (entry ...) function attribute lists at least one valid exported alias.
pub fn xa_air_entry_attr_valid_p(xs: Val) -> Val {
    (if pairp(xs) { xa_air_entry_aliases_ok_p(xs) } else { None })
}

/// Checks that every entry-point alias in an (entry ...) attribute is a non-empty string or non-t symbol.
pub fn xa_air_entry_aliases_ok_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else {
        let a = head(xs);
        if ((stringp(a) && (a.len() > 0)) ||
            (symbolp(a) && (!(a == true)) && (symbol_to_string(a).len() > 0))) {
            xa_air_entry_aliases_ok_p(tail(xs))
        } else {
            None
        }
    }
}

/// Parses a function's (attrs ...) clause, folding effects/caps bitmasks and preserving extra attributes.
pub fn xa_air_parse_fn_attrs_loop(xs: Val, effs: Val, caps: Val, attrs: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(vec![effs, caps, reverse(attrs)])
    } else {
        let x = head(xs);
        if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x))) && (xa_air_ident_str(head(x)) == "effects")) {
            let er = xa_air_parse_effs_loop(tail(x), effs);
            if al_truthy(&(xa_air_err_p(er))) {
                er
            } else {
                xa_air_parse_fn_attrs_loop(tail(xs), tail(er), caps, attrs)
            }
        } else if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x))) && (xa_air_ident_str(head(x)) == "caps")) {
            let cr = xa_air_parse_caps_loop(tail(x), caps);
            if al_truthy(&(xa_air_err_p(cr))) {
                cr
            } else {
                xa_air_parse_fn_attrs_loop(tail(xs), effs, tail(cr), attrs)
            }
        } else if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x))) && (xa_air_ident_str(head(x)) == "entry")) {
            if al_truthy(&(xa_air_entry_attr_valid_p(tail(x)))) {
                xa_air_parse_fn_attrs_loop(tail(xs), effs, caps, cons(cons(sym("entry"), tail(x)), attrs))
            } else {
                xa_air_err("air-parse: (entry ...) requires non-empty string or symbol aliases")
            }
        } else if (symbolp(x) || stringp(x)) {
            let s = xa_air_ident_str(x);
            if stringp(s) {
                xa_air_parse_fn_attrs_loop(tail(xs), effs, caps, cons(s, attrs))
            } else {
                xa_air_err("air-parse: empty function attr")
            }
        } else if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x)))) {
            xa_air_parse_fn_attrs_loop(tail(xs), effs, caps, cons(x, attrs))
        } else {
            xa_air_err("air-parse: invalid function attr")
        }
    }
}

/// Parses a (func name (params) [-> (rets)] [(attrs ...)] blocks...) form into an air-fn record.
pub fn xa_air_parse_func(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))) && (xa_list_len(form) >= 4))) {
        xa_air_err("air-parse: malformed func form")
    } else {
        let hd = xa_air_ident_str(head(form));
        let fname = xa_air_ident_str(nth(1, form));
        let pforms = nth(2, form);
        let after_p = tail(tail(tail(form)));
        if (!(hd == "func")) {
            xa_air_err("air-parse: expected (func ...)")
        } else if fname.is_none() {
            xa_air_err("air-parse: func name must be non-empty symbol or string")
        } else if (!al_truthy(&(xa_air_proper_list_p(pforms)))) {
            xa_air_err("air-parse: func params must be a proper list")
        } else {
            let pr = xa_air_parse_params_loop(pforms, None);
            if al_truthy(&(xa_air_err_p(pr))) {
                pr
            } else {
                let dpr = xa_air_check_dup_params_loop(tail(pr), None);
                if al_truthy(&(xa_air_err_p(dpr))) {
                    dpr
                } else {
                    let has_arrow = (pairp(after_p) && (xa_air_ident_str(head(after_p)) == "->"));
                    let rr = if al_truthy(&(has_arrow)) {
                        if (pairp(tail(after_p)) && al_truthy(&(xa_air_proper_list_p(nth(1, after_p))))) {
                            xa_air_parse_rets_loop(nth(1, after_p), None)
                        } else {
                            xa_air_err("air-parse: -> must be followed by proper return type list")
                        }
                    } else {
                        xa_air_ok(None)
                    };
                    let body0 = (if al_truthy(&(has_arrow)) { tail(tail(after_p)) } else { after_p });
                    if al_truthy(&(xa_air_err_p(rr))) {
                        rr
                    } else {
                        let has_attrs = if pairp(body0) {
                            if pairp(head(body0)) {
                                if al_truthy(&(xa_air_proper_list_p(head(body0)))) {
                                    (xa_air_ident_str(head(head(body0))) == "attrs")
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        };
                        let ar = if al_truthy(&(has_attrs)) {
                            xa_air_parse_fn_attrs_loop(tail(head(body0)), 0, 0, None)
                        } else {
                            xa_air_ok(vec![0, 0, None])
                        };
                        let bforms = (if al_truthy(&(has_attrs)) { tail(body0) } else { body0 });
                        if al_truthy(&(xa_air_err_p(ar))) {
                            ar
                        } else if bforms.is_none() {
                            xa_air_err("air-parse: func requires at least one block")
                        } else {
                            let br1 = xa_air_parse_blocks_loop(bforms, 0, None, None, None, 0, None);
                            if al_truthy(&(xa_air_err_p(br1))) {
                                br1
                            } else {
                                let ai = tail(ar);
                                let bi = tail(br1);
                                xa_air_ok(xa_air_mk_fn(fname, tail(pr), tail(rr), nth(0, ai), nth(1, ai), xa_air_list_to_vec(nth(0, bi)), nth(1, bi), nth(2, bi), nth(3, bi), nth(2, ai)))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Tests whether a value is a non-float integer in the unsigned byte range 0..255.
pub fn xa_air_v_byte_int_p(x: Val) -> Val {
    (numberp(x) && ((!f64p(x)) && ((x >= 0) && (x <= 255))))
}

/// Validates that a proper list contains only unsigned byte integers (0..255) for static data payloads.
pub fn xa_air_v_byte_list_ok_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if al_truthy(&(xa_air_v_byte_int_p(head(xs)))) {
            xa_air_v_byte_list_ok_p(tail(xs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Tail-recursively verifies that every element of a vector is an unsigned byte (0..255).
pub fn xa_air_v_byte_vec_ok_loop(v: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(&(xa_air_v_byte_int_p(al_vec_ref(v, i)))) {
        xa_air_v_byte_vec_ok_loop(v, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Tests whether a value is a vector of valid unsigned bytes (0..255).
pub fn xa_air_v_byte_vec_ok_p(v: Val) -> Val {
    (if vecp(v) { xa_air_v_byte_vec_ok_loop(v, 0, v.len()) } else { None })
}

/// Validates static (data ...) payload shapes for bytes (string/byte-list/byte-vec) and raw (plus integers).
pub fn xa_air_v_data_payload_ok_p(kind: Val, payload: Val) -> Val {
    if (kind == "bytes") {
        if stringp(payload) {
            true
        } else {
            al_or(xa_air_v_byte_list_ok_p(payload), || xa_air_v_byte_vec_ok_p(payload))
        }
    } else if (kind == "raw") {
        if (numberp(payload) && (!f64p(payload))) {
            true
        } else {
            if stringp(payload) {
                true
            } else {
                al_or(xa_air_v_byte_list_ok_p(payload), || xa_air_v_byte_vec_ok_p(payload))
            }
        }
    } else {
        true
    }
}

/// Checks whether a static data kind is a known heap header kind, bytes, or raw.
pub fn xa_air_data_kind_valid_p(k: Val) -> Val {
    ((!xa_air_kind_info(k).is_none()) || ((k == "bytes") || (k == "raw")))
}

/// Parses a module-level (data label kind payload) declaration after validating its kind and payload.
pub fn xa_air_parse_data(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))) && (xa_list_len(form) == 4))) {
        xa_air_err("air-parse: (data LABEL KIND PAYLOAD) expects 3 arguments")
    } else {
        let lbl = xa_air_ident_str(nth(1, form));
        let kind = xa_air_ident_str(nth(2, form));
        let payload = nth(3, form);
        if ((!stringp(lbl)) || (!stringp(kind))) {
            xa_air_err("air-parse: data label and kind must be non-empty symbols or strings")
        } else if (!al_truthy(&(xa_air_data_kind_valid_p(kind)))) {
            xa_air_err(concat("air-parse: invalid data kind ", kind))
        } else if (!(al_truthy(&(xa_air_v_data_payload_ok_p(kind, payload))))) {
            xa_air_err(xa_cat4("air-parse: invalid ", kind, " data payload on ", lbl))
        } else {
            xa_air_ok(vec![lbl, kind, payload])
        }
    }
}

/// Partitions top-level module body forms into (attrs ...), (data ...), and (func ...) lists.
pub fn xa_air_parse_mod_items(items: Val, data_acc: Val, fn_acc: Val, attr_acc: Val) -> Val {
    if items.is_none() {
        xa_air_ok(vec![reverse(data_acc), reverse(fn_acc), reverse(attr_acc)])
    } else {
        let it = head(items);
        if (!(pairp(it) && al_truthy(&(xa_air_proper_list_p(it))))) {
            xa_air_err("air-parse: malformed module item")
        } else {
            let hd = xa_air_ident_str(head(it));
            if (hd == "attrs") {
                let ar = xa_air_parse_str_attrs_loop(tail(it), None);
                if al_truthy(&(xa_air_err_p(ar))) {
                    ar
                } else {
                    xa_air_parse_mod_items(tail(items), data_acc, fn_acc, xa_rev_prepend(tail(ar), attr_acc))
                }
            } else if (hd == "data") {
                let dr = xa_air_parse_data(it);
                if al_truthy(&(xa_air_err_p(dr))) {
                    dr
                } else {
                    xa_air_parse_mod_items(tail(items), cons(tail(dr), data_acc), fn_acc, attr_acc)
                }
            } else if (hd == "func") {
                let fr = xa_air_parse_func(it);
                if al_truthy(&(xa_air_err_p(fr))) {
                    fr
                } else {
                    xa_air_parse_mod_items(tail(items), data_acc, cons(tail(fr), fn_acc), attr_acc)
                }
            } else {
                xa_air_err(concat("air-parse: unknown module item ", (if stringp(hd) { hd } else { "" })))
            }
        }
    }
}

/// Parses an (air-module name ...) S-expression into a complete air-mod record.
pub fn xa_air_parse_mod(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))) && (xa_list_len(form) >= 2))) {
        xa_air_err("air-parse: expected (air-module NAME ...)")
    } else {
        let hd = xa_air_ident_str(head(form));
        let mname = xa_air_ident_str(nth(1, form));
        if (!(hd == "air-module")) {
            xa_air_err("air-parse: expected air-module")
        } else if mname.is_none() {
            xa_air_err("air-parse: module name must be non-empty symbol or string")
        } else {
            let ir = xa_air_parse_mod_items(tail(tail(form)), None, None, None);
            if al_truthy(&(xa_air_err_p(ir))) {
                ir
            } else {
                let info = tail(ir);
                xa_air_ok(xa_air_mk_mod(mname, nth(0, info), nth(1, info), nth(2, info)))
            }
        }
    }
}

/// Reads textual AIR source via xa-std-parse-lisp and parses its single top-level air-module.
pub fn xa_air_parse_str(src: Val) -> Val {
    if (!stringp(src)) {
        xa_air_err("air-parse: expected string source")
    } else {
        let forms = xa_std_parse_lisp(src);
        if forms.is_none() {
            xa_air_err("air-parse: empty input")
        } else if (!al_truthy(&(xa_air_proper_list_p(forms)))) {
            xa_air_err("air-parse: malformed top-level forms")
        } else if pairp(tail(forms)) {
            xa_air_err("air-parse: expected single air-module form")
        } else {
            xa_air_parse_mod(head(forms))
        }
    }
}

/// Renders a normalized scalar or SIMD vector AIR type to its canonical S-expression string.
pub fn xa_air_fmt_type(ty: Val) -> String {
    if stringp(ty) {
        xa_air_sym_repr(ty)
    } else if (pairp(ty) && (head(ty) == sym("vec"))) {
        xa_cat5("(v ", xa_air_sym_repr(nth(1, ty)), " ", number_to_string(nth(2, ty)), ")")
    } else {
        "val"
    }
}

/// Renders an atomic or structured AIR refinement fact (kind, tag, range, len-of) to canonical text.
pub fn xa_air_fmt_fact(f: Val) -> String {
    if stringp(f) {
        xa_air_sym_repr(f)
    } else if pairp(f) {
        let hd = head(f);
        if (hd == "kind") {
            concat("(kind ", concat(xa_air_sym_repr(nth(1, f)), ")"))
        } else if (hd == "tag") {
            concat("(tag ", concat(number_to_string(nth(1, f)), ")"))
        } else if (hd == "range") {
            xa_cat5("(range ", number_to_string(nth(1, f)), " ", number_to_string(nth(2, f)), ")")
        } else if (hd == "len-of") {
            concat("(len-of ", concat(xa_air_sym_repr(nth(1, f)), ")"))
        } else {
            xa_std_format_sexp(f)
        }
    } else {
        xa_std_format_sexp(f)
    }
}

/// Tail-recursively formats a list of refinement facts into printable strings.
pub fn xa_air_fmt_facts_loop(fs: Vec<Val>, acc: XaAirStrList) -> XaAirStrList {
    xa_air_map_list_loop(xa_air_fmt_fact, fs, acc)
}

/// Formats a function or block parameter as (name type) or (name type (facts...)).
pub fn xa_air_fmt_param(p: Vec<Val>) -> String {
    let nm = xa_air_sym_repr(nth(0, p));
    let ty = xa_air_fmt_type(nth(1, p));
    let fs = nth(2, p);
    if fs.is_none() {
        xa_cat5("(", nm, " ", ty, ")")
    } else {
        xa_cat5("(", nm, " ", ty, xa_cat3(" (", xa_air_join_sp(xa_air_fmt_facts_loop(fs, None)), "))"))
    }
}

/// Formats a parameter list as a parenthesized, space-separated sequence.
pub fn xa_air_fmt_params_loop(ps: Vec<Val>, acc: XaAirStrList) -> String {
    if ps.is_none() {
        xa_cat3("(", xa_air_join_sp(reverse(acc)), ")")
    } else {
        xa_air_fmt_params_loop(tail(ps), cons(xa_air_fmt_param(head(ps)), acc))
    }
}

/// Formats a function's return type list as a parenthesized, space-separated sequence.
pub fn xa_air_fmt_rets_loop(rs: Vec<Val>, acc: XaAirStrList) -> String {
    if rs.is_none() {
        xa_cat3("(", xa_air_join_sp(reverse(acc)), ")")
    } else {
        xa_air_fmt_rets_loop(tail(rs), cons(xa_air_fmt_type(head(rs)), acc))
    }
}

/// Renders a float immediate as (f literal) for hex/numeric literals or (f "str") for special values.
pub fn xa_air_fmt_imm_f(s: String) -> String {
    if (al_truthy(&(xa_air_hex_imm_p(s))) || al_truthy(&(xa_std_fl_lit_p(s)))) {
        xa_cat3("(f ", s, ")")
    } else {
        xa_cat3("(f ", xa_std_escape_str(s), ")")
    }
}

/// Renders a non-block-ref AIR operand (SSA var or tagged immediate) into canonical syntax.
pub fn xa_air_fmt_simple_operand(opnd: Val) -> String {
    if (!pairp(opnd)) {
        xa_std_format_sexp(opnd)
    } else {
        let tag = head(opnd);
        if (tag == sym("var")) {
            xa_air_sym_repr(nth(1, opnd))
        } else if (tag == sym("imm-i")) {
            xa_cat3("(i ", number_to_string(nth(1, opnd)), ")")
        } else if (tag == sym("imm-f")) {
            xa_air_fmt_imm_f(nth(1, opnd))
        } else if (tag == sym("imm-nil")) {
            "nil"
        } else if (tag == sym("imm-t")) {
            "t"
        } else if (tag == sym("imm-sym")) {
            xa_cat3("(sym ", xa_air_sym_repr(nth(1, opnd)), ")")
        } else if (tag == sym("imm-str")) {
            xa_cat3("(str ", xa_std_escape_str(nth(1, opnd)), ")")
        } else if (tag == sym("imm-data")) {
            xa_cat3("(data ", xa_air_sym_repr(nth(1, opnd)), ")")
        } else if (tag == sym("imm-type")) {
            xa_cat3("(type ", xa_air_fmt_type(nth(1, opnd)), ")")
        } else if (tag == sym("imm-kind")) {
            xa_cat3("(kind ", xa_air_sym_repr(nth(1, opnd)), ")")
        } else if (tag == sym("imm-fact")) {
            xa_cat3("(fact ", xa_air_fmt_fact(nth(1, opnd)), ")")
        } else if (tag == sym("blk-ref")) {
            panic!("{}", "air-print: nested blk-ref not allowed in block-ref args");
        } else {
            xa_std_format_sexp(opnd)
        }
    }
}

/// Tail-recursively formats a list of simple operands into canonical text fragments.
pub fn xa_air_fmt_simple_op_list_loop(xs: Vec<Val>, acc: XaAirStrList) -> XaAirStrList {
    xa_air_map_list_loop(xa_air_fmt_simple_operand, xs, acc)
}

/// Renders a block reference as a parenthesized (label args...) form (used in switch and h.case arms).
pub fn xa_air_fmt_blk_ref_list(br1: Vec<Val>) -> String {
    let bn = xa_air_sym_repr(nth(1, br1));
    let args = nth(2, br1);
    if args.is_none() {
        xa_cat3("(", bn, ")")
    } else {
        xa_cat4("(", bn, " ", concat(xa_air_join_sp(xa_air_fmt_simple_op_list_loop(args, None)), ")"))
    }
}

/// Renders a br target as bare label when nullary or (label args...) when passing block arguments.
pub fn xa_air_fmt_blk_ref_br(br1: Vec<Val>) -> String {
    let bn = xa_air_sym_repr(nth(1, br1));
    let args = nth(2, br1);
    if args.is_none() {
        bn
    } else {
        xa_cat4("(", bn, " ", concat(xa_air_join_sp(xa_air_fmt_simple_op_list_loop(args, None)), ")"))
    }
}

/// Renders a switch arm key as a decimal integer or canonical AIR symbol.
pub fn xa_air_fmt_sw_key(k: Val) -> String {
    if numberp(k) {
        number_to_string(k)
    } else {
        xa_air_sym_repr(k)
    }
}

/// Renders a (sw-arm key blk-ref) entry as (key (label args...)).
pub fn xa_air_fmt_sw_arm(arm: Vec<Val>) -> String {
    let k = xa_air_fmt_sw_key(nth(1, arm));
    let br1 = xa_air_fmt_blk_ref_list(nth(2, arm));
    xa_cat5("(", k, " ", br1, ")")
}

/// Renders any instruction operand, including (blk label args...) references and sw-arm entries.
pub fn xa_air_fmt_operand(opnd: Val) -> String {
    if (!pairp(opnd)) {
        xa_std_format_sexp(opnd)
    } else {
        let tag = head(opnd);
        if (tag == sym("blk-ref")) {
            let bn = xa_air_sym_repr(nth(1, opnd));
            let args = nth(2, opnd);
            if args.is_none() {
                xa_cat3("(blk ", bn, ")")
            } else {
                xa_cat3(
                    "(blk ",
                    bn,
                    concat(" ", concat(xa_air_join_sp(xa_air_fmt_simple_op_list_loop(args, None)), ")"))
                )
            }
        } else if (tag == sym("sw-arm")) {
            xa_air_fmt_sw_arm(opnd)
        } else {
            xa_air_fmt_simple_operand(opnd)
        }
    }
}

/// Tail-recursively formats a list of general AIR operands into canonical strings.
pub fn xa_air_fmt_op_list_loop(xs: Vec<Val>, acc: XaAirStrList) -> XaAirStrList {
    xa_air_map_list_loop(xa_air_fmt_operand, xs, acc)
}

/// Renders an attribute entry as its dedicated clause (ord/reuse/cap/eff) or generic (attr k v).
pub fn xa_air_fmt_attr(kv: Val) -> Val {
    if (!(pairp(kv) && pairp(tail(kv)))) {
        xa_cat3("(attr unknown ", xa_std_format_sexp(kv), ")")
    } else {
        let k = nth(0, kv);
        let v = nth(1, kv);
        if (k == "ord") {
            xa_cat3("(ord ", (if stringp(v) { xa_air_sym_repr(v) } else { xa_std_format_sexp(v) }), ")")
        } else if (k == "reuse") {
            if v.is_none() {
                "(reuse nil)"
            } else {
                "(reuse t)"
            }
        } else if (k == "cap") {
            xa_cat3("(cap ", (if stringp(v) { xa_air_sym_repr(v) } else { xa_std_format_sexp(v) }), ")")
        } else if (k == "eff") {
            if numberp(v) {
                let names = xa_air_eff_names(v);
                if names.is_none() {
                    "(eff 0)"
                } else {
                    xa_cat3("(eff ", xa_air_join_sp(names), ")")
                }
            } else {
                xa_cat3("(eff ", (if stringp(v) { xa_air_sym_repr(v) } else { xa_std_format_sexp(v) }), ")")
            }
        } else {
            xa_cat5(
                "(attr ",
                (if stringp(k) { xa_air_sym_repr(k) } else { xa_std_format_sexp(k) }),
                " ",
                xa_std_format_sexp(v),
                ")"
            )
        }
    }
}

/// Tail-recursively formats an instruction or terminator attribute list into trailing clause strings.
pub fn xa_air_fmt_attrs_clauses(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else {
        xa_air_fmt_attrs_clauses(tail(attrs), cons(xa_air_fmt_attr(head(attrs)), acc))
    }
}

/// Assembles trailing (facts ...), (src ...), and attribute clauses for canonical printing.
pub fn xa_air_fmt_tail_clauses(facts: Val, src: Val, attrs: Val) -> Val {
    let c1 = if facts.is_none() {
        None
    } else {
        vec![xa_cat3("(facts ", xa_air_join_sp(xa_air_fmt_facts_loop(facts, None)), ")")]
    };
    let c2 = if src.is_none() {
        c1
    } else {
        xa_append_fast(c1, vec![xa_cat3("(src ", number_to_string(src), ")")])
    };
    let c3 = (if attrs.is_none() { c2 } else { xa_append_fast(c2, xa_air_fmt_attrs_clauses(attrs, None)) });
    c3
}

/// Formats a single SSA destination binding as (name type).
pub fn xa_air_fmt_dst(d: Val) -> Val {
    xa_cat5("(", xa_air_sym_repr(nth(0, d)), " ", xa_air_fmt_type(nth(1, d)), ")")
}

/// Formats a multi-value SSA destination list as ((v1 t1) (v2 t2) ...).
pub fn xa_air_fmt_dsts_loop(ds: Val, acc: Val) -> Val {
    if ds.is_none() {
        xa_cat3("(", xa_air_join_sp(reverse(acc)), ")")
    } else {
        xa_air_fmt_dsts_loop(tail(ds), cons(xa_air_fmt_dst(head(ds)), acc))
    }
}

/// Formats an instruction's destination list, omitting outer parens for single-result bindings.
pub fn xa_air_fmt_dsts(ds: Val) -> Val {
    if tail(ds).is_none() {
        xa_air_fmt_dst(head(ds))
    } else {
        xa_air_fmt_dsts_loop(ds, None)
    }
}

/// Separates h.case arguments into formatted arms, the optional default block ref, and trailing operands.
pub fn xa_air_split_hcase_args(xs: Val, arms_acc: Val, def_blk: Val, extra_acc: Val) -> Val {
    if xs.is_none() {
        vec![reverse(arms_acc), def_blk, reverse(extra_acc)]
    } else {
        let x = head(xs);
        if (pairp(x) && (head(x) == sym("sw-arm")) && def_blk.is_none() && extra_acc.is_none()) {
            xa_air_split_hcase_args(tail(xs), cons(xa_air_fmt_sw_arm(x), arms_acc), def_blk, extra_acc)
        } else if (pairp(x) && (head(x) == sym("blk-ref")) && def_blk.is_none() && extra_acc.is_none()) {
            xa_air_split_hcase_args(tail(xs), arms_acc, x, extra_acc)
        } else {
            xa_air_split_hcase_args(tail(xs), arms_acc, def_blk, cons(xa_air_fmt_operand(x), extra_acc))
        }
    }
}

/// Formats h.case into its canonical grouped-arms and (default ...) token sequence.
pub fn xa_air_fmt_hcase_parts(args: Val) -> Val {
    if args.is_none() {
        vec!["h.case"]
    } else {
        let vstr = xa_air_fmt_operand(head(args));
        let hc = xa_air_split_hcase_args(tail(args), None, None, None);
        let arms = nth(0, hc);
        let def_blk = nth(1, hc);
        let extras = nth(2, hc);
        let arms_str = xa_cat3("(", xa_air_join_sp(arms), ")");
        let p1 = vec!["h.case", vstr, arms_str];
        let p2 = if def_blk.is_none() {
            p1
        } else {
            xa_append_fast(p1, vec![xa_cat3("(default ", xa_air_fmt_blk_ref_list(def_blk), ")")])
        };
        xa_append_fast(p2, extras)
    }
}

/// Renders the (op args...) RHS expression of an assignment instruction, special-casing h.case.
pub fn xa_air_fmt_call_str(op: Val, args: Val) -> Val {
    if (op == "h.case") {
        xa_cat3("(", xa_air_join_sp(xa_air_fmt_hcase_parts(args)), ")")
    } else {
        let sop = xa_air_sym_repr(op);
        if args.is_none() {
            xa_cat3("(", sop, ")")
        } else {
            xa_cat5("(", sop, " ", xa_air_join_sp(xa_air_fmt_op_list_loop(args, None)), ")")
        }
    }
}

/// Renders a single AIR instruction line (assignment or void form) with 6-space indentation and clauses.
pub fn xa_air_fmt_inst(ins: Val) -> Val {
    let dsts = xa_air_inst_dsts(ins);
    let op = xa_air_inst_op(ins);
    let args = xa_air_inst_args(ins);
    let facts = xa_air_inst_facts(ins);
    let src = xa_air_inst_src(ins);
    let attrs = xa_air_inst_attrs(ins);
    let clauses = xa_air_fmt_tail_clauses(facts, src, attrs);
    if dsts.is_none() {
        let base_parts = if (op == "h.case") {
            xa_air_fmt_hcase_parts(args)
        } else {
            cons(xa_air_sym_repr(op), xa_air_fmt_op_list_loop(args, None))
        };
        let parts = xa_append_fast(base_parts, clauses);
        xa_cat3("      (", xa_air_join_sp(parts), ")")
    } else {
        let dstr = xa_air_fmt_dsts(dsts);
        let cstr = xa_air_fmt_call_str(op, args);
        if clauses.is_none() {
            xa_cat5("      (= ", dstr, " ", cstr, ")")
        } else {
            xa_cat5("      (= ", dstr, concat(" ", cstr), concat(" ", xa_air_join_sp(clauses)), ")")
        }
    }
}

/// Splits a switch terminator's argument tail into formatted arms and the final default block ref.
pub fn xa_air_fmt_switch_arms(xs: Val, arms_acc: Val) -> Val {
    if xs.is_none() {
        cons(reverse(arms_acc), None)
    } else if tail(xs).is_none() {
        cons(reverse(arms_acc), head(xs))
    } else {
        xa_air_fmt_switch_arms(tail(xs), cons(xa_air_fmt_sw_arm(head(xs)), arms_acc))
    }
}

/// Renders a block's terminator line with canonical syntax for jump, br, switch, and general terminators.
pub fn xa_air_fmt_term(tm: Val) -> Val {
    let op = xa_air_term_op(tm);
    let args = xa_air_term_args(tm);
    let src = xa_air_term_src(tm);
    let attrs = xa_air_term_attrs(tm);
    let clauses = xa_air_fmt_tail_clauses(None, src, attrs);
    let core = (if ((op == "jump") && pairp(args) && pairp(head(args)) && (head(head(args)) == sym("blk-ref"))) { {
        let br1 = head(args);
        let bn = xa_air_sym_repr(nth(1, br1));
        let bargs = nth(2, br1);
        cons("jump", cons(bn, xa_air_fmt_simple_op_list_loop(bargs, None)))
    } } else { (if ((op == "br") && (xa_list_len(args) == 3)) { vec![
        "br",
        xa_air_fmt_operand(nth(0, args)),
        xa_air_fmt_blk_ref_br(nth(1, args)),
        xa_air_fmt_blk_ref_br(nth(2, args))
    ] } else { (if ((op == "switch") && (xa_list_len(args) >= 2)) { {
        let vstr = xa_air_fmt_operand(head(args));
        let sa = xa_air_fmt_switch_arms(tail(args), None);
        let arms_str = xa_cat3("(", xa_air_join_sp(head(sa)), ")");
        let def_str = xa_cat3("(default ", xa_air_fmt_blk_ref_list(tail(sa)), ")");
        vec!["switch", vstr, arms_str, def_str]
    } } else { cons(xa_air_sym_repr(op), xa_air_fmt_op_list_loop(args, None)) }) }) });
    xa_cat3("      (", xa_air_join_sp(xa_append_fast(core, clauses)), ")")
}

/// Tail-recursively formats a list of attribute symbol names using canonical escaping.
pub fn xa_air_fmt_sym_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_fmt_sym_list(tail(xs), cons(xa_air_sym_repr(head(xs)), acc))
    }
}

/// Appends all formatted instructions of a basic block onto a reversed string accumulator.
pub fn xa_air_fmt_blk_insts(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_fmt_blk_insts(insts, al_wrap((i + 1)), n, cons("\n", cons(xa_air_fmt_inst(al_vec_ref(insts, i)), acc)))
    }
}

/// Appends a formatted (block ...) form (header, attrs, instructions, terminator) onto a reversed accumulator.
pub fn xa_air_fmt_block(blk: Val, acc: Val) -> Val {
    let bname = xa_air_sym_repr(xa_air_blk_name(blk));
    let pstr = xa_air_fmt_params_loop(xa_air_blk_params(blk), None);
    let attrs = xa_air_blk_attrs(blk);
    let insts = xa_air_blk_insts(blk);
    let term = xa_air_blk_term(blk);
    let acc1 = cons("\n", cons(xa_cat4("    (block ", bname, " ", pstr), acc));
    let acc2 = if attrs.is_none() {
        acc1
    } else {
        cons(
            "\n",
            cons(xa_cat3("      (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(attrs, None)), ")"), acc1)
        )
    };
    let acc3 = xa_air_fmt_blk_insts(insts, 0, insts.len(), acc2);
    let acc4 = cons(")", cons(xa_air_fmt_term(term), acc3));
    acc4
}

/// Appends all formatted basic blocks of a function onto a reversed string accumulator.
pub fn xa_air_fmt_fn_blocks(blocks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_fmt_fn_blocks(blocks, al_wrap((i + 1)), n, xa_air_fmt_block(al_vec_ref(blocks, i), cons("\n", acc)))
    }
}

/// Formats non-effects/non-caps function attributes for inclusion in a function's (attrs ...) clause.
pub fn xa_air_fmt_fn_extra_attrs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        xa_air_fmt_fn_extra_attrs(tail(xs), cons((if stringp(x) { xa_air_sym_repr(x) } else { xa_std_format_sexp(x) }), acc))
    }
}

/// Collects formatted (effects ...), (caps ...), and extra attribute entries for a function header.
pub fn xa_air_fmt_fn_attrs(fn_: Val) -> Val {
    let effs = xa_air_fn_effects(fn_);
    let caps = xa_air_fn_caps(fn_);
    let extra = xa_air_fn_attrs(fn_);
    let p1 = if (effs == 0) {
        None
    } else {
        vec![xa_cat3("(effects ", xa_air_join_sp(xa_air_eff_names(effs)), ")")]
    };
    let p2 = if (caps == 0) {
        p1
    } else {
        xa_append_fast(p1, vec![xa_cat3("(caps ", xa_air_join_sp(xa_air_cap_names(caps)), ")")])
    };
    let p3 = (if extra.is_none() { p2 } else { xa_append_fast(p2, xa_air_fmt_fn_extra_attrs(extra, None)) });
    p3
}

/// Appends a complete formatted (func ...) definition onto a reversed string accumulator.
pub fn xa_air_fmt_fn_into(fn_: Val, acc: Val) -> Val {
    let fname = xa_air_sym_repr(xa_air_fn_name(fn_));
    let pstr = xa_air_fmt_params_loop(xa_air_fn_params(fn_), None);
    let rstr = xa_air_fmt_rets_loop(xa_air_fn_rets(fn_), None);
    let fattrs = xa_air_fmt_fn_attrs(fn_);
    let blocks = xa_air_fn_blocks(fn_);
    let hdr = xa_cat5("  (func ", fname, " ", pstr, concat(" -> ", rstr));
    let acc1 = cons(hdr, acc);
    let __th_1 = if fattrs.is_none() {
        acc1
    } else {
        cons(xa_cat3("    (attrs ", xa_air_join_sp(fattrs), ")"), cons("\n", acc1))
    };
    let __th_2 = xa_air_fmt_fn_blocks(blocks, 0, blocks.len(), __th_1);
    cons(")", __th_2)
}

/// Renders a single air-fn record to a canonical S-expression string.
pub fn xa_air_print_fn(fn_: Val) -> Val {
    xa_join_rev(xa_air_fmt_fn_into(fn_, None))
}

/// Appends all formatted (data ...) declarations of a module onto a reversed string accumulator.
pub fn xa_air_fmt_mod_data(ds: Val, acc: Val) -> Val {
    if ds.is_none() {
        acc
    } else {
        let d = head(ds);
        let line = xa_cat5(
            "  (data ",
            xa_air_sym_repr(nth(0, d)),
            " ",
            xa_air_sym_repr(nth(1, d)),
            concat(" ", concat(xa_std_format_sexp(nth(2, d)), ")"))
        );
        xa_air_fmt_mod_data(tail(ds), cons(line, cons("\n", acc)))
    }
}

/// Appends all formatted (func ...) definitions of a module onto a reversed string accumulator.
pub fn xa_air_fmt_mod_funcs(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        xa_air_fmt_mod_funcs(tail(fns), xa_air_fmt_fn_into(head(fns), cons("\n", acc)))
    }
}

/// Renders a complete air-mod record to a canonical round-trippable S-expression string.
pub fn xa_air_print_mod(mod_: Val) -> Val {
    let mname = xa_air_sym_repr(xa_air_mod_name(mod_));
    let attrs = xa_air_mod_attrs(mod_);
    let data = xa_air_mod_data(mod_);
    let funcs = xa_air_mod_funcs(mod_);
    let acc0 = vec![concat("(air-module ", mname)];
    let __th_1 = if attrs.is_none() {
        acc0
    } else {
        cons(xa_cat3("  (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(attrs, None)), ")"), cons("\n", acc0))
    };
    let __th_2 = xa_air_fmt_mod_data(data, __th_1);
    let __th_3 = xa_air_fmt_mod_funcs(funcs, __th_2);
    let __th_4 = cons(")", __th_3);
    xa_join_rev(__th_4)
}

/// Formats a verifier diagnostic prefixed with [AIR verify], function name, optional block, and src span.
pub fn xa_air_v_err_fmt(fn_name: Val, blk_name: Val, src: Val, msg: String) -> String {
    let p0 = concat("[AIR verify] ", fn_name.to_string());
    let p1 = (if blk_name.is_none() { p0 } else { xa_cat4(p0, " (", blk_name.to_string(), ")") });
    let p2 = (if src.is_none() { p1 } else { xa_cat4(p1, " (src ", src.to_string(), ")") });
    xa_cat3(p2, ": ", msg)
}

/// Prepends a formatted AIR verifier diagnostic message to the accumulated error list.
pub fn xa_air_v_push_err(errs: XaAirStrList, fn_name: Val, blk_name: Val, src: Val, msg: String) -> XaAirStrList {
    cons(xa_air_v_err_fmt(fn_name, blk_name, src, msg), errs)
}

/// Returns the number of basic blocks whether stored as a vector or a plain list.
pub fn xa_air_v_nblks(blocks: Val) -> i64 {
    if vecp(blocks) {
        blocks.len()
    } else {
        xa_list_len(blocks)
    }
}

/// Indexes the i-th basic block in the compiler's vector representation or in a list fixture.
pub fn xa_air_v_blk_at(blocks: Val, i: i64) -> Val {
    if pairp(blocks) {
        nth(i, blocks)
    } else if blocks.is_none() {
        None
    } else {
        al_vec_ref(blocks, i)
    }
}

/// Returns the instruction count of a block whether stored as a vector or a list.
pub fn xa_air_v_ninsts(insts: Val) -> i64 {
    if vecp(insts) {
        insts.len()
    } else {
        xa_list_len(insts)
    }
}

/// Indexes the i-th instruction in the compiler's vector representation or in a list fixture.
pub fn xa_air_v_inst_at(insts: Val, i: i64) -> Val {
    if pairp(insts) {
        nth(i, insts)
    } else if insts.is_none() {
        None
    } else {
        al_vec_ref(insts, i)
    }
}

/// Safely extracts the SSA name from a (name type [facts]) parameter entry.
pub fn xa_air_v_param_name(p: Val) -> Val {
    if pairp(p) {
        head(p)
    } else {
        None
    }
}

/// Safely extracts the AIR type from a parameter entry.
pub fn xa_air_v_param_type(p: Val) -> Val {
    if (pairp(p) && pairp(tail(p))) {
        nth(1, p)
    } else {
        None
    }
}

/// Safely extracts the refinement fact list from a parameter entry.
pub fn xa_air_v_param_facts(p: Val) -> Val {
    if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
        nth(2, p)
    } else {
        None
    }
}

/// Safely extracts the SSA variable name from a (name type) instruction destination.
pub fn xa_air_v_dst_name(d: Val) -> Val {
    if pairp(d) {
        head(d)
    } else {
        None
    }
}

/// Safely extracts the AIR type from a (name type) instruction destination.
pub fn xa_air_v_dst_type(d: Val) -> Val {
    if (pairp(d) && pairp(tail(d))) {
        nth(1, d)
    } else {
        None
    }
}

/// Safely extracts the leading tag symbol (var, imm-i, blk-ref, etc.) from a parsed operand.
pub fn xa_air_v_op_tag(op: Val) -> Val {
    if pairp(op) {
        head(op)
    } else {
        None
    }
}

/// Reads the first payload field, returning nil on a short or malformed operand.
pub fn xa_air_v_op_arg1(op: Val) -> Val {
    nth(1, op)
}

/// Reads the second payload field, returning nil on a short or malformed operand.
pub fn xa_air_v_op_arg2(op: Val) -> Val {
    nth(2, op)
}

/// Linearly tests whether a value is equal to any element of a list.
pub fn xa_air_v_in_list_p<A>(x: A, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_air_v_in_list_p(x, tail(xs))
    }
}

/// Tail-recursively deduplicates a list of integer block IDs while preserving first-seen order.
pub fn xa_air_v_dedup_ints_loop(xs: XaAirIntList, seen: Val, acc: XaAirIntList) -> XaAirIntList {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if (!(al_truthy(&(xa_sb_has_p(x, seen))))) {
            xa_air_v_dedup_ints_loop(tail(xs), xa_sb_put(x, true, seen), cons(x, acc))
        } else {
            xa_air_v_dedup_ints_loop(tail(xs), seen, acc)
        }
    }
}

/// Removes duplicate integer IDs from a list while preserving order.
pub fn xa_air_v_dedup_ints(xs: XaAirIntList) -> XaAirIntList {
    xa_air_v_dedup_ints_loop(xs, None, None)
}

/// Tests bare tags and pair heads without formatting the whole pair for a normal tag key.
pub fn xa_air_v_has_tag_p(items: Vec<Val>, key: String) -> bool {
    if items.is_none() {
        None
    } else {
        let it = head(items);
        if al_truthy(&(if pairp(it) {
            if (head(it).to_string() == key) {
                true
            } else {
                if al_truthy(&(al_or(string_eq_at(key, 0, "("), || string_eq_at(key, 0, "'")))) {
                    (it.to_string() == key)
                } else {
                    None
                }
            }
        } else {
            (it.to_string() == key)
        })) {
            true
        } else {
            xa_air_v_has_tag_p(tail(items), key)
        }
    }
}

/// Looks up a (key val) pair in an attribute or fact list, returning (t . val) or nil.
pub fn xa_air_v_get_tag_val(items: Vec<Val>, key: String) -> Val {
    if items.is_none() {
        None
    } else {
        let it = head(items);
        let tail_2 = (if pairp(it) { tail(it) } else { None });
        if (pairp(tail_2) && (head(it).to_string() == key)) {
            cons(true, head(tail_2))
        } else {
            xa_air_v_get_tag_val(tail(items), key)
        }
    }
}

/// Counts how many (key ...) pair entries in a list match a given tag name.
pub fn xa_air_v_count_tag(items: Vec<Val>, key: String, acc: i64) -> i64 {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && (head(it).to_string() == key)) {
            xa_air_v_count_tag(tail(items), key, al_wrap((acc + 1)))
        } else {
            xa_air_v_count_tag(tail(items), key, acc)
        }
    }
}

/// Tests whether an attribute list contains a given attribute key.
pub fn xa_air_v_has_attr_p(attrs: Vec<Val>, key: String) -> bool {
    xa_air_v_has_tag_p(attrs, key)
}

/// Retrieves the value associated with a key in an attribute list as (t . val) or nil.
pub fn xa_air_v_get_attr(attrs: Vec<Val>, key: String) -> Val {
    xa_air_v_get_tag_val(attrs, key)
}

/// Tests whether a refinement fact list contains a given fact name.
pub fn xa_air_v_has_fact_p(facts: Vec<Val>, fname: String) -> bool {
    xa_air_v_has_tag_p(facts, fname)
}

/// Retrieves the payload of a structured refinement fact as (t . val) or nil.
pub fn xa_air_v_get_fact(facts: Vec<Val>, fname: String) -> Val {
    xa_air_v_get_tag_val(facts, fname)
}

/// Removes a key from a map-backed verifier set, treating nil as the empty set.
pub fn xa_air_v_set_del(k: Val, m: Val) -> Val {
    if m.is_none() {
        None
    } else {
        map_del(m, k)
    }
}

/// Removes all block parameter SSA names from a map set (killing block-entry definitions).
pub fn xa_air_v_set_del_params(params: Val, m: Val) -> Val {
    if params.is_none() {
        m
    } else {
        xa_air_v_set_del_params(tail(params), xa_air_v_set_del(xa_air_v_param_name(head(params)), m))
    }
}

/// Removes all instruction destination SSA names from a map set (killing instruction definitions).
pub fn xa_air_v_set_del_dsts(dsts: Val, m: Val) -> Val {
    if dsts.is_none() {
        m
    } else {
        xa_air_v_set_del_dsts(tail(dsts), xa_air_v_set_del(xa_air_v_dst_name(head(dsts)), m))
    }
}

/// Merges keys from the first map into an accumulator map during verifier set union.
pub fn xa_air_v_set_union_loop(keys: Val, m1: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let h = xa_sb_get(k, m1);
        if h.is_none() {
            xa_air_v_set_union_loop(tail(keys), m1, acc)
        } else {
            xa_air_v_set_union_loop(tail(keys), m1, xa_sb_put(k, tail(h), acc))
        }
    }
}

/// Inserts only keys absent from the accumulator map so first-map values win on union.
pub fn xa_air_v_set_union_missing_loop(keys: Val, m2: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        if al_truthy(&(xa_sb_has_p(k, acc))) {
            xa_air_v_set_union_missing_loop(tail(keys), m2, acc)
        } else {
            let h = xa_sb_get(k, m2);
            if h.is_none() {
                xa_air_v_set_union_missing_loop(tail(keys), m2, acc)
            } else {
                xa_air_v_set_union_missing_loop(tail(keys), m2, xa_sb_put(k, tail(h), acc))
            }
        }
    }
}

/// Computes the union of two map-backed verifier sets, scanning the smaller map for speed.
pub fn xa_air_v_set_union(m1: Val, m2: Val, ordered_keys: Val) -> Val {
    if (m1.is_none() || (m1.len() == 0)) {
        if m2.is_none() {
            HashMap::new()
        } else {
            m2
        }
    } else if (m2.is_none() || (m2.len() == 0)) {
        m1
    } else if (m1.len() <= m2.len()) {
        xa_air_v_set_union_loop(map_keys(m1), m1, m2)
    } else {
        xa_air_v_set_union_missing_loop(map_keys(m2), m2, m1)
    }
}

/// Retains keys present in both maps while keeping values from the first map.
pub fn xa_air_v_set_inter_loop(keys: Val, m1: Val, m2: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let h1 = xa_sb_get(k, m1);
        if ((!h1.is_none()) && al_truthy(&(xa_sb_has_p(k, m2)))) {
            xa_air_v_set_inter_loop(tail(keys), m1, m2, xa_sb_put(k, tail(h1), acc))
        } else {
            xa_air_v_set_inter_loop(tail(keys), m1, m2, acc)
        }
    }
}

/// Computes the intersection of two map-backed verifier sets by scanning the smaller map.
pub fn xa_air_v_set_inter(m1: Val, m2: Val, ordered_keys: Val) -> Val {
    if (m1.is_none() || (m1.len() == 0)) {
        HashMap::new()
    } else if (m2.is_none() || (m2.len() == 0)) {
        HashMap::new()
    } else if (m1.len() <= m2.len()) {
        xa_air_v_set_inter_loop(map_keys(m1), m1, m2, HashMap::new())
    } else {
        xa_air_v_set_inter_loop(map_keys(m2), m1, m2, HashMap::new())
    }
}

/// Checks whether every key present in the first map also exists in the second.
pub fn xa_air_v_set_subset_loop(keys: Val, m1: Val, m2: Val) -> Val {
    if keys.is_none() {
        true
    } else {
        let k = head(keys);
        if (al_truthy(&(xa_sb_has_p(k, m1))) && (!(al_truthy(&(xa_sb_has_p(k, m2)))))) {
            None
        } else {
            xa_air_v_set_subset_loop(tail(keys), m1, m2)
        }
    }
}

/// Tests set equality between two map-backed sets via cardinality and key containment.
pub fn xa_air_v_set_eq_p(m1: Val, m2: Val, ordered_keys: Val) -> Val {
    let n1 = (if m1.is_none() { 0 } else { m1.len() });
    let n2 = (if m2.is_none() { 0 } else { m2.len() });
    if (!(n1 == n2)) {
        None
    } else if (n1 == 0) {
        true
    } else {
        xa_air_v_set_subset_loop(map_keys(m1), m1, m2)
    }
}

/// True when `new`, the xa-air-v-set-union of the set `old` (nil for empty) with another set, has more members than
/// `old`: a union contains `old`, so equal sizes mean equal sets and no key scan is needed.
pub fn xa_air_v_set_grew_p(old: Val, new: Val) -> Val {
    (!((if old.is_none() { 0 } else { old.len() }) == (if new.is_none() { 0 } else { new.len() })))
}

/// Pushes a block ID onto a dataflow worklist if not already queued, updating the membership map.
pub fn xa_air_v_wl_push(b: Val, wl: Val, in_wl: Val) -> Val {
    if (!(al_truthy(&(xa_sb_has_p(b, in_wl))))) {
        cons(cons(b, wl), xa_sb_put(b, true, in_wl))
    } else {
        cons(wl, in_wl)
    }
}

/// Enqueues a list of block IDs onto a deduplicated dataflow worklist.
pub fn xa_air_v_wl_push_list(bs: Val, wl: Val, in_wl: Val) -> Val {
    if bs.is_none() {
        cons(wl, in_wl)
    } else {
        let p = xa_air_v_wl_push(head(bs), wl, in_wl);
        xa_air_v_wl_push_list(tail(bs), head(p), tail(p))
    }
}

/// Initializes a deduplicated dataflow worklist and membership map from an ordered block list.
pub fn xa_air_v_wl_init_loop(bs: Val, wl: Val, in_wl: Val) -> Val {
    if bs.is_none() {
        cons(reverse(wl), in_wl)
    } else {
        let b = head(bs);
        if (!(al_truthy(&(xa_sb_has_p(b, in_wl))))) {
            xa_air_v_wl_init_loop(tail(bs), cons(b, wl), xa_sb_put(b, true, in_wl))
        } else {
            xa_air_v_wl_init_loop(tail(bs), wl, in_wl)
        }
    }
}

/// Records unique SSA destination names of an instruction into a seen-set and ordered list.
pub fn xa_air_v_collect_all_vars_dsts(dsts: Val, seen: Val, acc: Val) -> Val {
    if dsts.is_none() {
        cons(seen, acc)
    } else {
        let nm = xa_air_v_dst_name(head(dsts));
        if (!(al_truthy(&(xa_sb_has_p(nm, seen))))) {
            xa_air_v_collect_all_vars_dsts(tail(dsts), xa_sb_put(nm, true, seen), cons(nm, acc))
        } else {
            xa_air_v_collect_all_vars_dsts(tail(dsts), seen, acc)
        }
    }
}

/// Records unique SSA parameter names into a seen-set and ordered list.
pub fn xa_air_v_collect_all_vars_params(params: Val, seen: Val, acc: Val) -> Val {
    if params.is_none() {
        cons(seen, acc)
    } else {
        let nm = xa_air_v_param_name(head(params));
        if (!(al_truthy(&(xa_sb_has_p(nm, seen))))) {
            xa_air_v_collect_all_vars_params(tail(params), xa_sb_put(nm, true, seen), cons(nm, acc))
        } else {
            xa_air_v_collect_all_vars_params(tail(params), seen, acc)
        }
    }
}

/// Collects unique SSA variable names defined across a block's instruction array.
pub fn xa_air_v_collect_all_vars_insts(insts: Val, i: Val, n: Val, seen: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(seen, acc)
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let res = xa_air_v_collect_all_vars_dsts(xa_air_inst_dsts(inst), seen, acc);
        xa_air_v_collect_all_vars_insts(insts, al_wrap((i + 1)), n, head(res), tail(res))
    }
}

/// Collects all SSA variable names defined across every block when valord is not pre-populated.
pub fn xa_air_v_collect_all_vars_blks(blocks: Val, b: Val, nb: Val, seen: Val, acc: Val) -> Val {
    if (b >= nb) {
        reverse(acc)
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let r1 = xa_air_v_collect_all_vars_params(xa_air_blk_params(blk), seen, acc);
        let insts = xa_air_blk_insts(blk);
        let r2 = xa_air_v_collect_all_vars_insts(insts, 0, xa_air_v_ninsts(insts), head(r1), tail(r1));
        xa_air_v_collect_all_vars_blks(blocks, al_wrap((b + 1)), nb, head(r2), tail(r2))
    }
}

/// Returns the function's canonical SSA variable order, scanning blocks if valord is absent.
pub fn xa_air_v_ordered_vars(fn_: Val) -> Val {
    let vo = xa_air_fn_valord(fn_);
    if (!vo.is_none()) {
        vo
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        xa_air_v_collect_all_vars_blks(blocks, 0, xa_air_v_nblks(blocks), None, None)
    }
}

/// Looks up an SSA variable's metadata tuple (vid ty facts blk idx op) in valtbl (nil when absent or without a table).
pub fn xa_air_v_val_entry(vname: Val, valtbl: Val) -> Val {
    if valtbl.is_none() {
        None
    } else {
        valtbl.get(vname)
    }
}

/// Looks up an SSA variable's declared AIR type from valtbl; nth already handles an absent entry.
pub fn xa_air_v_val_type(vname: Val, valtbl: Val) -> Val {
    nth(1, (if valtbl.is_none() { None } else { valtbl.get(vname) }))
}

/// Looks up an SSA variable's declared refinement facts from valtbl.
pub fn xa_air_v_val_facts(vname: Val, valtbl: Val) -> Val {
    nth(2, (if valtbl.is_none() { None } else { valtbl.get(vname) }))
}

/// Infers an operand's AIR type from valtbl for SSA vars or from immediate literal tags.
pub fn xa_air_v_op_type(op: Val, valtbl: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    if al_eq(tag, sym("var")) {
        xa_air_v_val_type(xa_air_v_op_arg1(op), valtbl)
    } else if al_eq(tag, sym("imm-i")) {
        "i64"
    } else if al_eq(tag, sym("imm-f")) {
        "f64"
    } else if al_eq(tag, sym("imm-nil")) {
        "val"
    } else if al_eq(tag, sym("imm-t")) {
        "val"
    } else if al_eq(tag, sym("imm-sym")) {
        "val"
    } else if al_eq(tag, sym("imm-str")) {
        "val"
    } else if al_eq(tag, sym("imm-data")) {
        "val"
    } else {
        None
    }
}

/// Tests whether a non-nil AIR type equals a given scalar type name.
pub fn xa_air_v_type_is_p(ty: Val, name: Val) -> Val {
    ((!ty.is_none()) && (ty.to_string() == name))
}

/// Checks whether a static data kind represents a tagged heap `val` constant.
pub fn xa_air_v_data_kind_val_p(kind: Val) -> Val {
    (
        (kind == "string") ||
        (
            (kind == "bytes") ||
            (
                (kind == "symbol") ||
                (
                    (kind == "bigint") ||
                    (
                        (kind == "u8-vec") ||
                        (
                            (kind == "i32-vec") ||
                            ((kind == "i64-vec") || ((kind == "pair") || ((kind == "vec") || (kind == "map"))))
                        )
                    )
                )
            )
        )
    )
}

/// Checks whether an operand evaluates to a tagged `val`, resolving `imm-data` via the module data-kind map.
pub fn xa_air_v_op_is_val_p(op: Val, valtbl: Val, data_map: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("imm-data")) {
        let kind = xa_sb_get_val(xa_air_v_op_arg1(op), data_map);
        xa_air_v_data_kind_val_p(kind)
    } else {
        xa_air_v_type_is_p(xa_air_v_op_type(op, valtbl), "val")
    }
}

/// Tests whether a type is one of the unboxed raw integer types (i8, i16, i32, i64).
pub fn xa_air_v_raw_int_type_p(ty: Val) -> Val {
    let s = (if stringp(ty) { ty } else { (if symbolp(ty) { ty.to_string() } else { "" }) });
    ((s == "i64") || ((s == "i32") || ((s == "i16") || (s == "i8"))))
}

/// Tests whether a type is an unboxed scalar float type (f32 or f64).
pub fn xa_air_v_float_type_p(ty: Val) -> Val {
    let s = (if stringp(ty) { ty } else { (if symbolp(ty) { ty.to_string() } else { "" }) });
    ((s == "f64") || (s == "f32"))
}

/// Tests whether a type is a structured (vec elem lanes) SIMD vector type.
pub fn xa_air_v_vec_type_p(ty: Val) -> Val {
    (pairp(ty) && ((head(ty) == sym("vec")) && (pairp(tail(ty)) && pairp(tail(tail(ty))))))
}

/// Whether a `v.extract` sub-vector result is 4, 8 or 16 bytes (the part sizes both backends move as one unit).
pub fn xa_air_v_extract_part_bytes_ok_p(vty: Val) -> Val {
    let ety = (nth(1, vty)).to_string();
    let eb = (if ((ety == "i8") || (ety == "u8")) { 1 } else { (if (ety == "i16") { 2 } else { (if ((ety == "i32") || (ety == "f32")) { 4 } else { 8 }) }) });
    let nb = (eb * nth(2, vty));
    ((nb == 4) || ((nb == 8) || (nb == 16)))
}

/// Tests whether a type belongs to the FP/SIMD register class (scalar float or vector).
pub fn xa_air_v_fp_type_p(ty: Val) -> Val {
    al_or(xa_air_v_float_type_p(ty), || xa_air_v_vec_type_p(ty))
}

/// Enforces the ABI limit of at most 8 GPR-class and 8 FP-class multi-value returns.
pub fn xa_air_v_check_mv_counts(gcnt: Val, fcnt: Val, ctx: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    let e1 = if (gcnt > 8) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(ctx, " exceeds max 8 GPR-class return values (got ", gcnt.to_string(), ")"))
    } else {
        errs
    };
    if (fcnt > 8) {
        xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4(ctx, " exceeds max 8 FP-class return values (got ", fcnt.to_string(), ")"))
    } else {
        e1
    }
}

/// Tallies GPR-class vs. FP-class return slots across a function's return type signature.
pub fn xa_air_v_count_mv_types(tys: Val, gcnt: Val, fcnt: Val) -> Val {
    if tys.is_none() {
        cons(gcnt, fcnt)
    } else if al_truthy(&(xa_air_v_fp_type_p(head(tys)))) {
        xa_air_v_count_mv_types(tail(tys), gcnt, al_wrap((fcnt + 1)))
    } else {
        xa_air_v_count_mv_types(tail(tys), al_wrap((gcnt + 1)), fcnt)
    }
}

/// Tallies GPR-class vs. FP-class return slots across the operands of a ret terminator.
pub fn xa_air_v_count_mv_ops(ops: Val, valtbl: Val, gcnt: Val, fcnt: Val) -> Val {
    if ops.is_none() {
        cons(gcnt, fcnt)
    } else {
        let ty = xa_air_v_op_type(head(ops), valtbl);
        if al_truthy(&(xa_air_v_fp_type_p(ty))) {
            xa_air_v_count_mv_ops(tail(ops), valtbl, gcnt, al_wrap((fcnt + 1)))
        } else {
            xa_air_v_count_mv_ops(tail(ops), valtbl, al_wrap((gcnt + 1)), fcnt)
        }
    }
}

/// Tallies GPR-class vs. FP-class return slots across the destinations of a multi-value call.
pub fn xa_air_v_count_mv_dsts(dsts: Val, gcnt: Val, fcnt: Val) -> Val {
    if dsts.is_none() {
        cons(gcnt, fcnt)
    } else {
        let ty = xa_air_v_dst_type(head(dsts));
        if al_truthy(&(xa_air_v_fp_type_p(ty))) {
            xa_air_v_count_mv_dsts(tail(dsts), gcnt, al_wrap((fcnt + 1)))
        } else {
            xa_air_v_count_mv_dsts(tail(dsts), al_wrap((gcnt + 1)), fcnt)
        }
    }
}

/// Counts overflow qwords spilled into TC extra-args beyond 6 GPR and 8 XMM parameter registers.
pub fn xa_air_v_extra_qwords_params(params: Val, gidx: Val, fidx: Val, eidx: Val) -> Val {
    if params.is_none() {
        eidx
    } else {
        let ty = xa_air_v_param_type(head(params));
        if al_truthy(&(xa_air_v_vec_type_p(ty))) {
            if (fidx < 8) {
                xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), eidx)
            } else {
                xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), al_wrap((eidx + 2)))
            }
        } else if al_truthy(&(xa_air_v_float_type_p(ty))) {
            if (fidx < 8) {
                xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), eidx)
            } else {
                xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), al_wrap((eidx + 1)))
            }
        } else if (gidx < 6) {
            xa_air_v_extra_qwords_params(tail(params), al_wrap((gidx + 1)), fidx, eidx)
        } else {
            xa_air_v_extra_qwords_params(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)))
        }
    }
}

/// Counts overflow qwords needed in TC extra-args for a call site's argument operands.
pub fn xa_air_v_extra_qwords_ops(ops: Val, valtbl: Val, gidx: Val, fidx: Val, eidx: Val) -> Val {
    if ops.is_none() {
        eidx
    } else {
        let ty = xa_air_v_op_type(head(ops), valtbl);
        if al_truthy(&(xa_air_v_vec_type_p(ty))) {
            if (fidx < 8) {
                xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), eidx)
            } else {
                xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), al_wrap((eidx + 2)))
            }
        } else if al_truthy(&(xa_air_v_float_type_p(ty))) {
            if (fidx < 8) {
                xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), eidx)
            } else {
                xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), al_wrap((eidx + 1)))
            }
        } else if (gidx < 6) {
            xa_air_v_extra_qwords_ops(tail(ops), valtbl, al_wrap((gidx + 1)), fidx, eidx)
        } else {
            xa_air_v_extra_qwords_ops(tail(ops), valtbl, al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)))
        }
    }
}

/// Verifies that overflow call arguments fit within the 1024-qword TC extra-args buffer.
pub fn xa_air_v_check_extra_args(eidx: Val, ctx: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (eidx > 1024) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, concat(ctx, ": Too many call arguments (max 1030; extra-args exceeds 1024 qwords)"))
    } else {
        errs
    }
}

/// Extracts all referenced SSA variable names from operands, descending into blk-ref and sw-arm args.
pub fn xa_air_v_collect_vars_wl(wl: Val, acc: Val) -> Val {
    if wl.is_none() {
        reverse(acc)
    } else {
        let op = head(wl);
        let rem = tail(wl);
        let tag = xa_air_v_op_tag(op);
        if al_eq(tag, sym("var")) {
            xa_air_v_collect_vars_wl(rem, cons(xa_air_v_op_arg1(op), acc))
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_v_collect_vars_wl(xa_append_fast(xa_air_v_op_arg2(op), rem), acc)
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = xa_air_v_op_arg2(op);
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")) {
                xa_air_v_collect_vars_wl(xa_append_fast(xa_air_v_op_arg2(bref), rem), acc)
            } else {
                xa_air_v_collect_vars_wl(rem, acc)
            }
        } else {
            xa_air_v_collect_vars_wl(rem, acc)
        }
    }
}

/// Returns all SSA variable names read by an instruction's operands.
pub fn xa_air_v_inst_vars(inst: Val) -> Val {
    xa_air_v_collect_vars_wl(xa_air_inst_args(inst), None)
}

/// Returns all SSA variable names read by a block terminator's operands and branch arguments.
pub fn xa_air_v_term_vars(term: Val) -> Val {
    xa_air_v_collect_vars_wl(xa_air_term_args(term), None)
}

/// Extracts the flags bitmask (field 5) from an xa-air-op-info descriptor.
pub fn xa_air_v_op_flags(info: Val) -> Val {
    if pairp(info) {
        let t5 = tail(tail(tail(tail(tail(info)))));
        if pairp(t5) {
            head(t5)
        } else {
            0
        }
    } else {
        0
    }
}

/// Extracts the default effect bitmask (field 4) from an xa-air-op-info descriptor.
pub fn xa_air_v_op_eff(info: Val) -> Val {
    if pairp(info) {
        let t4 = tail(tail(tail(tail(info))));
        if pairp(t4) {
            head(t4)
        } else {
            0
        }
    } else {
        0
    }
}

/// Extracts an optional extra capability tag (field 6) from an op descriptor if present.
pub fn xa_air_v_op_extra_cap(info: Val) -> Val {
    if pairp(info) {
        let t5 = tail(tail(tail(tail(tail(info)))));
        if (pairp(t5) && pairp(tail(t5))) {
            head(tail(t5))
        } else {
            None
        }
    } else {
        None
    }
}

/// Extracts the target function or runtime symbol name from the leading argument of a call op.
pub fn xa_air_v_callee_name(args: Val) -> Val {
    if args.is_none() {
        None
    } else {
        let a0 = head(args);
        let tag = xa_air_v_op_tag(a0);
        if (al_eq(tag, sym("imm-sym")) || al_eq(tag, sym("imm-str"))) {
            xa_air_v_op_arg1(a0).to_string()
        } else if stringp(a0) {
            a0
        } else if symbolp(a0) {
            a0.to_string()
        } else {
            None
        }
    }
}

/// Tests whether an opcode is a direct function call or tailcall (call, call.u, tailcall, tailcall.u).
pub fn xa_air_v_call_op_p(opstr: Val) -> Val {
    (
        (opstr == "call") ||
        ((opstr == "call.u") || ((opstr == "tailcall") || (opstr == "tailcall.u")))
    )
}

/// Tests whether an instruction opcode is any non-tail call (call, call.u, call.clo, call.rt, call.ext, call.ext.raw, h.mv.call).
pub fn xa_air_v_any_call_op_p(opstr: Val) -> Val {
    (
        (opstr == "call") ||
        (
            (opstr == "call.u") ||
            (
                (opstr == "call.clo") ||
                (
                    (opstr == "call.rt") ||
                    ((opstr == "call.ext") || ((opstr == "call.ext.raw") || (opstr == "h.mv.call")))
                )
            )
        )
    )
}

/// Tests whether a terminator opcode is any tailcall variant.
pub fn xa_air_v_tailcall_op_p(opstr: Val) -> Val {
    (
        (opstr == "tailcall") ||
        ((opstr == "tailcall.u") || ((opstr == "tailcall.clo") || (opstr == "tailcall.rt")))
    )
}

/// Extracts and ORs numeric (eff ...)/(effects ...) override masks from an instruction's attributes.
pub fn xa_air_v_attr_eff_mask(attrs: Val, acc: Val, found_p: Val) -> Val {
    if attrs.is_none() {
        cons(found_p, acc)
    } else {
        let a = head(attrs);
        if (pairp(a) &&
            ((head(a).to_string() == "eff") || (head(a).to_string() == "effects")) &&
            pairp(tail(a))) {
            let v = nth(1, a);
            if numberp(v) {
                xa_air_v_attr_eff_mask(tail(attrs), (acc | v), true)
            } else {
                xa_air_v_attr_eff_mask(tail(attrs), acc, found_p)
            }
        } else {
            xa_air_v_attr_eff_mask(tail(attrs), acc, found_p)
        }
    }
}

/// Shares the safepoint rules with callers that have already decoded the opcode flags.
pub fn xa_air_v_safepoint_op_p(inst: Val, opstr: Val, flags: Val, fn_map: Val, priv_p: Val) -> Val {
    if ((opstr == "call") || (opstr == "call.u")) {
        let cname = xa_air_v_callee_name(xa_air_inst_args(inst));
        let callee = (if cname.is_none() { None } else { xa_sb_get_val(cname, fn_map) });
        if callee.is_none() {
            true
        } else {
            let ceff = xa_air_fn_effects(callee);
            if (!ceff.is_none()) {
                if (!((ceff & 28) == 0)) {
                    true
                } else {
                    xa_air_v_has_attr_p(xa_air_inst_attrs(inst), "safepoint")
                }
            } else {
                None
            }
        }
    } else if ((opstr == "call.clo") || (opstr == "h.mv.call")) {
        true
    } else if (opstr == "call.ext") {
        true
    } else if (opstr == "call.ext.raw") {
        None
    } else if (opstr == "call.rt") {
        if priv_p.is_none() {
            true
        } else {
            let attrs = xa_air_inst_attrs(inst);
            let ng = xa_air_v_get_attr(attrs, "nogc");
            (!((!ng.is_none()) &&
                (!tail(ng).is_none()) &&
                ((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28) == 0) &&
                (xa_air_v_has_attr_p(attrs, "safepoint")).is_none()))
        }
    } else if ((opstr == "l.alloc") || (opstr == "l.alloc.fill")) {
        true
    } else {
        ((!((flags & 65) == 0)) || (opstr == "h.arena.exit"))
    }
}

/// Determines whether an instruction can trigger GC, honoring callee effects and privileged nogc attrs.
pub fn xa_air_v_is_safepoint_p(inst: Val, fn_map: Val, priv_p: Val) -> Val {
    let op = xa_air_inst_op(inst);
    xa_air_v_safepoint_op_p(inst, op.to_string(), xa_air_v_op_flags(xa_air_op_info(op)), fn_map, priv_p)
}

/// Determines whether the opcode or its attributes consume a unique operand in place.
pub fn xa_air_v_consuming_op_p(opstr: Val, flags: Val, attrs: Val) -> Val {
    if (!((flags & 2) == 0)) {
        true
    } else {
        if (opstr == "h.vec.set.reuse") {
            true
        } else {
            if (opstr == "h.map.put.reuse") {
                true
            } else {
                if (opstr == "h.rev.reuse") {
                    true
                } else {
                    if (!attrs.is_none()) {
                        {
                            let rattr = xa_air_v_get_attr(attrs, "reuse");
                            if ((!rattr.is_none()) && (!tail(rattr).is_none())) {
                                true
                            } else {
                                al_or(xa_air_v_in_list_p("reuse", attrs), || xa_air_v_in_list_p(sym("reuse"), attrs))
                            }
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Determines whether an instruction consumes a unique operand in place (reuse flag, op, or attr).
pub fn xa_air_v_is_consuming_p(inst: Val) -> Val {
    let op = xa_air_inst_op(inst);
    xa_air_v_consuming_op_p(op.to_string(), xa_air_v_op_flags(xa_air_op_info(op)), xa_air_inst_attrs(inst))
}

/// For an SSA value defined by h.refine, returns (parent-var . refined-fact) for refinement-chain walks.
pub fn xa_air_v_refine_info(vname: Val, valtbl: Val, blocks: Val) -> Val {
    let ve = xa_air_v_val_entry(vname, valtbl);
    if ve.is_none() {
        None
    } else {
        let def_op = (nth(5, ve)).to_string();
        let def_blk = nth(3, ve);
        let def_idx = nth(4, ve);
        if ((def_op == "h.refine") && (def_blk >= 0) && (def_idx >= 0)) {
            let blk = xa_air_v_blk_at(blocks, def_blk);
            let inst = xa_air_v_inst_at(xa_air_blk_insts(blk), def_idx);
            let args = xa_air_inst_args(inst);
            let p_op = (if pairp(args) { head(args) } else { None });
            let f_op = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
            let pname = (if al_eq(xa_air_v_op_tag(p_op), sym("var")) { xa_air_v_op_arg1(p_op) } else { None });
            let rfact = (if al_eq(xa_air_v_op_tag(f_op), sym("imm-fact")) { xa_air_v_op_arg1(f_op) } else { None });
            cons(pname, rfact)
        } else {
            None
        }
    }
}

/// Walks an SSA value's h.refine chain (up to 64 steps, cycle-guarded) to fetch a structured fact by key.
pub fn xa_air_v_chain_get_fact_loop(vname: Val, key: Val, valtbl: Val, blocks: Val, visited: Val, steps: Val) -> Val {
    if (vname.is_none() || (steps >= 64) || al_truthy(&(xa_sb_has_p(vname, visited)))) {
        None
    } else {
        let vf = xa_air_v_val_facts(vname, valtbl);
        let h0 = xa_air_v_get_fact(vf, key);
        if (!h0.is_none()) {
            h0
        } else {
            let ri = xa_air_v_refine_info(vname, valtbl, blocks);
            if ri.is_none() {
                None
            } else {
                let rf = tail(ri);
                let h1 = (if rf.is_none() { None } else { xa_air_v_get_fact(vec![rf], key) });
                if (!h1.is_none()) {
                    h1
                } else {
                    xa_air_v_chain_get_fact_loop(head(ri), key, valtbl, blocks, xa_sb_put(vname, true, visited), al_wrap((steps + 1)))
                }
            }
        }
    }
}

/// Walks an SSA value's h.refine chain to test whether a named refinement fact holds on it or an ancestor.
pub fn xa_air_v_chain_has_fact_loop(vname: Val, key: Val, valtbl: Val, blocks: Val, visited: Val, steps: Val) -> Val {
    if (vname.is_none() || (steps >= 64) || al_truthy(&(xa_sb_has_p(vname, visited)))) {
        None
    } else {
        let vf = xa_air_v_val_facts(vname, valtbl);
        if al_truthy(&(xa_air_v_has_fact_p(vf, key))) {
            true
        } else {
            let ri = xa_air_v_refine_info(vname, valtbl, blocks);
            if ri.is_none() {
                None
            } else {
                let rf = tail(ri);
                if ((!rf.is_none()) && al_truthy(&(xa_air_v_has_fact_p(vec![rf], key)))) {
                    true
                } else {
                    xa_air_v_chain_has_fact_loop(head(ri), key, valtbl, blocks, xa_sb_put(vname, true, visited), al_wrap((steps + 1)))
                }
            }
        }
    }
}

/// Follows h.refine parents to test whether an SSA value originates from h.const or static imm-data.
pub fn xa_air_v_val_const_origin_loop(vname: Val, valtbl: Val, blocks: Val, visited: Val, steps: Val) -> Val {
    if (vname.is_none() || (steps >= 64) || al_truthy(&(xa_sb_has_p(vname, visited)))) {
        None
    } else {
        let ve = xa_air_v_val_entry(vname, valtbl);
        if ve.is_none() {
            None
        } else {
            let def_op = (nth(5, ve)).to_string();
            if ((def_op == "h.const") || (def_op == "imm-data")) {
                true
            } else if (def_op == "h.refine") {
                let ri = xa_air_v_refine_info(vname, valtbl, blocks);
                if ri.is_none() {
                    None
                } else {
                    xa_air_v_val_const_origin_loop(head(ri), valtbl, blocks, xa_sb_put(vname, true, visited), al_wrap((steps + 1)))
                }
            } else {
                None
            }
        }
    }
}

/// Checks whether an SSA value is guaranteed immutable via an immutable fact or constant/static-data origin.
pub fn xa_air_v_val_immutable_p(vname: Val, valtbl: Val, blocks: Val) -> Val {
    al_or(
        xa_air_v_chain_has_fact_loop(vname, "immutable", valtbl, blocks, HashMap::new(), 0),
        || xa_air_v_val_const_origin_loop(vname, valtbl, blocks, HashMap::new(), 0)
    )
}

/// Walks h.refine links back to the underlying root SSA value for aliasing and ownership tracking.
pub fn xa_air_v_refine_root(vname: Val, valtbl: Val, blocks: Val, visited: Val, steps: Val) -> Val {
    if (vname.is_none() || (steps >= 64) || al_truthy(&(xa_sb_has_p(vname, visited)))) {
        vname
    } else {
        let ri = xa_air_v_refine_info(vname, valtbl, blocks);
        if (ri.is_none() || head(ri).is_none()) {
            vname
        } else {
            xa_air_v_refine_root(head(ri), valtbl, blocks, xa_sb_put(vname, true, visited), al_wrap((steps + 1)))
        }
    }
}

/// Tests whether an instruction's operand list contains any static imm-data reference.
pub fn xa_air_v_has_imm_data_arg_p(args: Val) -> Val {
    if args.is_none() {
        None
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")) {
        true
    } else {
        xa_air_v_has_imm_data_arg_p(tail(args))
    }
}

/// Validates every refinement fact in a list against xa-air-fact-valid-p, recording verifier errors.
pub fn xa_air_v_check_facts_list(facts: Val, fn_name: Val, blk_name: Val, src: Val, ctx: Val, errs: Val) -> Val {
    if facts.is_none() {
        errs
    } else {
        let f = head(facts);
        if al_truthy(&(xa_air_fact_valid_p(f))) {
            xa_air_v_check_facts_list(tail(facts), fn_name, blk_name, src, ctx, errs)
        } else {
            xa_air_v_check_facts_list(tail(facts), fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Invalid fact ", format_sexp(f), " on ", ctx)))
        }
    }
}

/// Validates function parameter uniqueness, types, and facts, rejecting imported young or unique facts.
pub fn xa_air_v_check_fn_params(params: Val, seen: Val, fn_name: Val, errs: Val) -> Val {
    if params.is_none() {
        errs
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p);
        let facts = xa_air_v_param_facts(p);
        let e0 = if (!(al_truthy(&(xa_sb_has_p(nm, seen))))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, None, None, concat("Duplicate function param ", nm.to_string()))
        };
        let e1 = if al_truthy(&(xa_air_type_valid_p(ty))) {
            e0
        } else {
            xa_air_v_push_err(e0, fn_name, None, None, xa_cat4("Invalid type on function param ", nm.to_string(), ": ", format_sexp(ty)))
        };
        let e2 = xa_air_v_check_facts_list(facts, fn_name, None, None, concat("function param ", nm.to_string()), e1);
        let e3 = if al_truthy(&(xa_air_v_has_fact_p(facts, "young"))) {
            xa_air_v_push_err(e2, fn_name, None, None, concat("Function param ", concat(nm.to_string(), " cannot carry imported young fact")))
        } else {
            e2
        };
        let e4 = if al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))) {
            xa_air_v_push_err(e3, fn_name, None, None, concat("Function param ", concat(nm.to_string(), " cannot carry imported unique fact")))
        } else {
            e3
        };
        xa_air_v_check_fn_params(tail(params), xa_sb_put(nm, true, seen), fn_name, e4)
    }
}

/// Validates that every declared return type in a function signature is a well-formed AIR type.
pub fn xa_air_v_check_fn_rets(rets: Val, idx: Val, fn_name: Val, errs: Val) -> Val {
    if rets.is_none() {
        errs
    } else {
        let ty = head(rets);
        let e1 = if al_truthy(&(xa_air_type_valid_p(ty))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, None, None, xa_cat4("Invalid return type #", idx.to_string(), ": ", format_sexp(ty)))
        };
        xa_air_v_check_fn_rets(tail(rets), al_wrap((idx + 1)), fn_name, e1)
    }
}

/// Checks whether every refinement fact in the first list is structurally present in the second.
pub fn xa_air_v_fact_set_eq_loop(fs: Val, other: Val) -> Val {
    if fs.is_none() {
        true
    } else if al_truthy(&(xa_air_v_in_list_p(head(fs), other))) {
        xa_air_v_fact_set_eq_loop(tail(fs), other)
    } else {
        None
    }
}

/// Tests order-independent set equality between two refinement fact lists.
pub fn xa_air_v_facts_eq_p(f1: Val, f2: Val) -> Val {
    if al_truthy(&(xa_air_v_fact_set_eq_loop(f1, f2))) {
        xa_air_v_fact_set_eq_loop(f2, f1)
    } else {
        None
    }
}

/// Verifies that the entry block's parameters match the function signature in count, names, types, and facts.
pub fn xa_air_v_check_entry_params_loop(fparams: Val, eparams: Val, idx: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if (fparams.is_none() && eparams.is_none()) {
        errs
    } else if (fparams.is_none() || eparams.is_none()) {
        xa_air_v_push_err(errs, fn_name, blk_name, None, "Entry block parameter count does not match function parameter count")
    } else {
        let fp = head(fparams);
        let ep = head(eparams);
        let fnm = xa_air_v_param_name(fp);
        let fty = xa_air_v_param_type(fp);
        let ffacts = xa_air_v_param_facts(fp);
        let enm = xa_air_v_param_name(ep);
        let ety = xa_air_v_param_type(ep);
        let efacts = xa_air_v_param_facts(ep);
        let e1 = if (fnm == enm) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, None, xa_cat4(
                "Entry block param #",
                idx.to_string(),
                " name ",
                xa_cat3(enm.to_string(), " does not match function param ", fnm.to_string())
            ))
        };
        let e2 = if (al_truthy(&(xa_air_type_valid_p(fty))) &&
                al_truthy(&(xa_air_type_valid_p(ety))) &&
                al_truthy(&(xa_air_type_eq_p(fty, ety)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, None, xa_cat4(
                "Entry block param ",
                enm.to_string(),
                " type ",
                xa_cat3(format_sexp(ety), " does not match function param type ", format_sexp(fty))
            ))
        };
        let e3 = if al_truthy(&(xa_air_v_facts_eq_p(ffacts, efacts))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, None, concat("Entry block param ", concat(enm.to_string(), " facts do not match function param facts")))
        };
        xa_air_v_check_entry_params_loop(tail(fparams), tail(eparams), al_wrap((idx + 1)), fn_name, blk_name, e3)
    }
}

/// Verifies that every valtbl entry has a valid type, valid facts, and a live defining site in the CFG.
pub fn xa_air_v_check_valtbl_entries(vnames: Val, valtbl: Val, seen_defs: Val, fn_name: Val, errs: Val) -> Val {
    if vnames.is_none() {
        errs
    } else {
        let vn = head(vnames);
        let e = xa_air_v_val_entry(vn, valtbl);
        if e.is_none() {
            xa_air_v_check_valtbl_entries(tail(vnames), valtbl, seen_defs, fn_name, xa_air_v_push_err(errs, fn_name, None, None, concat("Missing valtbl entry for ", vn.to_string())))
        } else {
            let ty = nth(1, e);
            let facts = nth(2, e);
            let e1 = if al_truthy(&(xa_air_type_valid_p(ty))) {
                errs
            } else {
                xa_air_v_push_err(errs, fn_name, None, None, xa_cat4("Invalid valtbl type for ", vn.to_string(), ": ", format_sexp(ty)))
            };
            let e2 = xa_air_v_check_facts_list(facts, fn_name, None, None, concat("value ", vn.to_string()), e1);
            let e3 = if (!(al_truthy(&(xa_sb_has_p(vn, seen_defs))))) {
                xa_air_v_push_err(e2, fn_name, None, None, concat("Orphan valtbl entry without defining site: ", vn.to_string()))
            } else {
                e2
            };
            xa_air_v_check_valtbl_entries(tail(vnames), valtbl, seen_defs, fn_name, e3)
        }
    }
}

/// Checks block-argument arity and type compatibility along a CFG edge into a target block.
pub fn xa_air_v_check_edge_args(arg_ops: Val, bparams: Val, idx: Val, bname: Val, blocks: Val, blkidx: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (arg_ops.is_none() && bparams.is_none()) {
        errs
    } else if (arg_ops.is_none() || bparams.is_none()) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
            "Block-param arity mismatch on edge to block ",
            bname.to_string(),
            xa_cat3(" (got ", (al_wrap((idx + xa_list_len(arg_ops)))).to_string(), ", expected "),
            concat((al_wrap((idx + xa_list_len(bparams)))).to_string(), ")")
        ))
    } else {
        let aop = head(arg_ops);
        let bp = head(bparams);
        let pty = xa_air_v_param_type(bp);
        let aty = xa_air_v_op_type(aop, valtbl);
        let e1 = if (aty.is_none() ||
                pty.is_none() ||
                (!al_truthy(&(xa_air_type_valid_p(pty)))) ||
                al_truthy(&(xa_air_type_eq_p(aty, pty)))) {
            if (aty.is_none() && (!(al_eq(xa_air_v_op_tag(aop), sym("var"))))) {
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                    "Invalid operand on edge to ",
                    bname.to_string(),
                    concat(" param ", xa_air_v_param_name(bp).to_string()),
                    concat(" for expected type ", format_sexp(pty))
                ))
            } else {
                errs
            }
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                "Block-param type mismatch on edge to ",
                bname.to_string(),
                xa_cat3(" param ", xa_air_v_param_name(bp).to_string(), ": expected "),
                xa_cat3(format_sexp(pty), ", got ", format_sexp(aty))
            ))
        };
        xa_air_v_check_edge_args(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), bname, blocks, blkidx, valtbl, fn_name, blk_name, src, e1)
    }
}

/// Tests whether every parameter of a block has type val (required for omitted-arg catch handlers).
pub fn xa_air_v_all_val_params_p(bparams: Val) -> Val {
    if bparams.is_none() {
        true
    } else if (xa_air_v_param_type(head(bparams)) == "val") {
        xa_air_v_all_val_params_p(tail(bparams))
    } else {
        None
    }
}

/// Verifies that a block reference names an existing block and satisfies handler or normal edge-arg rules.
pub fn xa_air_v_check_blkref(bname: Val, arg_ops: Val, blocks: Val, blkidx: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, allow_handler_omit_p: Val, errs: Val) -> Val {
    let tid = xa_sb_get_val(bname, blkidx);
    if tid.is_none() {
        xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Unknown target block ", bname.to_string()))
    } else {
        let tblk = xa_air_v_blk_at(blocks, tid);
        let bparams = xa_air_blk_params(tblk);
        let is_hnd = xa_air_v_has_attr_p(xa_air_blk_attrs(tblk), "handler");
        if al_truthy(&(allow_handler_omit_p)) {
            if (!al_truthy(&(is_hnd))) {
                xa_air_v_push_err(errs, fn_name, blk_name, src, concat("h.catch.enter target block must carry (attrs handler): ", bname.to_string()))
            } else if (arg_ops.is_none() && al_truthy(&(xa_air_v_all_val_params_p(bparams)))) {
                errs
            } else {
                xa_air_v_check_edge_args(arg_ops, bparams, 0, bname, blocks, blkidx, valtbl, fn_name, blk_name, src, errs)
            }
        } else {
            xa_air_v_check_edge_args(arg_ops, bparams, 0, bname, blocks, blkidx, valtbl, fn_name, blk_name, src, errs)
        }
    }
}

/// Recursively validates all operands in an instruction or terminator (vars, types, facts, data, block refs).
pub fn xa_air_v_check_op_list(ops: Val, blocks: Val, blkidx: Val, valtbl: Val, data_map: Val, fn_name: Val, blk_name: Val, src: Val, allow_handler_omit_p: Val, errs: Val) -> Val {
    if ops.is_none() {
        errs
    } else {
        let op = head(ops);
        let tag = xa_air_v_op_tag(op);
        if al_eq(tag, sym("var")) {
            let vn = xa_air_v_op_arg1(op);
            if (!(al_truthy(&(xa_sb_has_p(vn, valtbl))))) {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Undefined variable ", vn.to_string())))
            } else {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
            }
        } else if al_eq(tag, sym("imm-type")) {
            let ty = xa_air_v_op_arg1(op);
            if xa_air_type_valid_p(ty).is_none() {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Invalid imm-type ", format_sexp(ty))))
            } else {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
            }
        } else if al_eq(tag, sym("imm-fact")) {
            let f = xa_air_v_op_arg1(op);
            if xa_air_fact_valid_p(f).is_none() {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Invalid imm-fact ", format_sexp(f))))
            } else {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
            }
        } else if al_eq(tag, sym("imm-data")) {
            let lbl = xa_air_v_op_arg1(op).to_string();
            if (!(al_truthy(&(xa_sb_has_p(lbl, data_map))))) {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Unknown data label ", lbl)))
            } else {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
            }
        } else if al_eq(tag, sym("blk-ref")) {
            let bname = xa_air_v_op_arg1(op);
            let arg_ops = xa_air_v_op_arg2(op);
            let e1 = xa_air_v_check_blkref(bname, arg_ops, blocks, blkidx, valtbl, fn_name, blk_name, src, allow_handler_omit_p, errs);
            xa_air_v_check_op_list(xa_append_fast(arg_ops, tail(ops)), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, e1)
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = xa_air_v_op_arg2(op);
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")) {
                let bname = xa_air_v_op_arg1(bref);
                let arg_ops = xa_air_v_op_arg2(bref);
                let e1 = xa_air_v_check_blkref(bname, arg_ops, blocks, blkidx, valtbl, fn_name, blk_name, src, None, errs);
                xa_air_v_check_op_list(xa_append_fast(arg_ops, tail(ops)), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, e1)
            } else {
                xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, xa_air_v_push_err(errs, fn_name, blk_name, src, "Invalid sw-arm target (expected blk-ref)"))
            }
        } else {
            xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
        }
    }
}

/// Lists AIR opcodes that allocate or tag fresh storage eligible to introduce a unique fact.
pub fn xa_air_v_unique_alloc_op_p(opstr: Val) -> Val {
    (
        (opstr == "h.cons") ||
        (
            (opstr == "h.vec.new") ||
            (
                (opstr == "h.vec.set") ||
                (
                    (opstr == "h.vec.set.reuse") ||
                    (
                        (opstr == "h.map.put") ||
                        (
                            (opstr == "h.map.put.reuse") ||
                            (
                                (opstr == "h.rev.reuse") ||
                                (
                                    (opstr == "h.str.cat") ||
                                    (
                                        (opstr == "h.struct.new") ||
                                        (
                                            (opstr == "h.clo.new") ||
                                            (
                                                (opstr == "h.f64.box") ||
                                                ((opstr == "l.alloc") || ((opstr == "l.alloc.fill") || (opstr == "l.tag")))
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

/// Fresh-allocating runtime calls (results never alias an input)
pub fn xa_air_v_unique_alloc_rt_p(cname: Val) -> Val {
    (
        (cname == "rt_b_map_put") ||
        (
            (cname == "rt_b_vec_set") ||
            (
                (cname == "rt_b_vec") ||
                ((cname == "rt_str_append2") || ((cname == "rt_b_string_append") || (cname == "rt_f64_box")))
            )
        )
    )
}

/// In-place FBIP runtime calls: may only produce unique when marked consuming (reuse)
pub fn xa_air_v_fbip_rt_p(cname: Val) -> Val {
    ((cname == "rt_fbip_map_put") || ((cname == "rt_fbip_vec_set") || (cname == "rt_fbip_reverse")))
}

/// Tests whether an instruction's attributes mark it as in-place consuming via (reuse t) or reuse.
pub fn xa_air_v_reuse_attr_p(attrs: Val) -> Val {
    let rattr = xa_air_v_get_attr(attrs, "reuse");
    if ((!rattr.is_none()) && (!tail(rattr).is_none())) {
        true
    } else {
        al_or(xa_air_v_in_list_p("reuse", attrs), || xa_air_v_in_list_p(sym("reuse"), attrs))
    }
}

/// Checks whether an instruction (AIR op or fresh/FBIP call.rt) may legally produce a unique result.
pub fn xa_air_v_unique_alloc_inst_p(opstr: Val, args: Val, attrs: Val) -> Val {
    al_or(
        xa_air_v_unique_alloc_op_p(opstr),
        || if (opstr == "call.rt") {
            {
                let cn = xa_air_v_callee_name(args);
                if stringp(cn) {
                    al_or(
                        xa_air_v_unique_alloc_rt_p(cn),
                        || (if al_truthy(&(xa_air_v_fbip_rt_p(cn))) { xa_air_v_reuse_attr_p(attrs) } else { None })
                    )
                } else {
                    None
                }
            }
        } else {
            None
        }
    )
}

/// Verifies that the defining site of a unique-annotated SSA value is a legal fresh or consuming allocation.
pub fn xa_air_v_unique_def_ok_p(e: Val, blocks: Val) -> Val {
    let def_op = (nth(5, e)).to_string();
    if al_truthy(&(xa_air_v_unique_alloc_op_p(def_op))) {
        true
    } else if ((def_op == "call.rt") && (!blocks.is_none())) {
        let b = nth(3, e);
        let i = nth(4, e);
        if ((b >= 0) && (b < xa_air_v_nblks(blocks))) {
            let insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, b));
            if ((i >= 0) && (i < xa_air_v_ninsts(insts))) {
                let ins = xa_air_v_inst_at(insts, i);
                xa_air_v_unique_alloc_inst_p(def_op, xa_air_inst_args(ins), xa_air_inst_attrs(ins))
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

/// Audits valtbl entries to reject illegal unique facts on constants, entry params, h.refine, or non-alloc ops.
pub fn xa_air_v_check_unique_const_valtbl_blks(vnames: Val, valtbl: Val, blocks: Val, fn_name: Val, errs: Val) -> Val {
    if vnames.is_none() {
        errs
    } else {
        let vn = head(vnames);
        let e = xa_air_v_val_entry(vn, valtbl);
        if e.is_none() {
            xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)
        } else {
            let facts = nth(2, e);
            let def_op = (nth(5, e)).to_string();
            if al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))) {
                if ((def_op == "h.const") || (def_op == "imm-data") || (def_op == "h.refine")) {
                    xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, xa_air_v_push_err(errs, fn_name, None, None, xa_cat3("Illegal unique fact on ", def_op, concat(" value ", vn.to_string()))))
                } else if (def_op == "param") {
                    if (nth(3, e) <= 0) {
                        xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, xa_air_v_push_err(errs, fn_name, None, None, concat("Illegal unique fact on param value ", vn.to_string())))
                    } else {
                        xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)
                    }
                } else if (!(al_truthy(&(xa_air_v_unique_def_ok_p(e, blocks))))) {
                    xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, xa_air_v_push_err(errs, fn_name, None, None, xa_cat3("Illegal unique fact on non-allocating op ", def_op, concat(" value ", vn.to_string()))))
                } else {
                    xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)
                }
            } else {
                xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)
            }
        }
    }
}

/// Convenience wrapper invoking xa-air-v-check-unique-const-valtbl-blks without block lookup.
pub fn xa_air_v_check_unique_const_valtbl(vnames: Val, valtbl: Val, fn_name: Val, errs: Val) -> Val {
    xa_air_v_check_unique_const_valtbl_blks(vnames, valtbl, None, fn_name, errs)
}

/// Identifies fixed-offset AIR-L memory and atomic instructions subject to constant-offset bounds checking.
pub fn xa_air_v_mem_op_p(opstr: Val) -> Val {
    (
        (opstr == "l.load") ||
        (
            (opstr == "l.load.imm") ||
            (
                (opstr == "l.load.vol") ||
                (
                    (opstr == "l.store") ||
                    (
                        (opstr == "l.store.wb") ||
                        (
                            (opstr == "v.load") ||
                            (
                                (opstr == "v.store") ||
                                (
                                    (opstr == "l.load.acq") ||
                                    (
                                        (opstr == "l.load.sc") ||
                                        (
                                            (opstr == "l.store.rel") ||
                                            (
                                                (opstr == "l.store.sc") ||
                                                ((opstr == "l.cas") || ((opstr == "l.xchg") || (opstr == "l.xadd")))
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

/// Normalizes memory instruction operands into (imm-type base offset val) with or without a leading type.
pub fn xa_air_v_mem_operands(args: Val) -> Val {
    if args.is_none() {
        vec![None, None, None, None]
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) {
        vec![
            xa_air_v_op_arg1(head(args)),
            (if pairp(tail(args)) { nth(1, args) } else { None }),
            (if pairp(tail(tail(args))) { nth(2, args) } else { None }),
            (if pairp(tail(tail(tail(args)))) { nth(3, args) } else { None })
        ]
    } else {
        vec![
            None,
            head(args),
            (if pairp(tail(args)) { nth(1, args) } else { None }),
            (if pairp(tail(tail(args))) { nth(2, args) } else { None })
        ]
    }
}

/// Resolves the heap-layout window governing a constant-offset access on a val base: the nearest `kind`
/// refinement, or only the header word of a tag-N object when a `tag` refinement contradicts that kind. Facts that
/// disagree describe a path no value takes, and the one access the compiler emits there is a union member guard
/// reading the header of a tag-5 object it statically knows as a string, so every other offset fails closed and a
/// contradicting non-pointer tag (0 or 7) admits none. Returns `(name tag min-off max-off var-size-p)`, or nil when
/// no layout is known.
pub fn xa_air_v_offset_window(bname: Val, valtbl: Val, blocks: Val) -> Val {
    let kf = xa_air_v_chain_get_fact_loop(bname, "kind", valtbl, blocks, HashMap::new(), 0);
    if kf.is_none() {
        None
    } else {
        let kname = tail(kf);
        let kinfo = xa_air_kind_info(kname);
        if kinfo.is_none() {
            None
        } else {
            let tf = xa_air_v_chain_get_fact_loop(bname, "tag", valtbl, blocks, HashMap::new(), 0);
            let tg = (if tf.is_none() { None } else { tail(tf) });
            if ((!numberp(tg)) || (tg == nth(1, kinfo))) {
                vec![kname, nth(1, kinfo), nth(2, kinfo), nth(3, kinfo), nth(4, kinfo)]
            } else if ((tg >= 1) && (tg <= 6)) {
                vec![concat(kname, concat(" refined to tag ", tg.to_string())), tg, (0 - tg), (0 - tg), None]
            } else {
                vec![concat(kname, concat(" refined to non-pointer tag ", tg.to_string())), tg, 0, -8, None]
            }
        }
    }
}

/// Verifies constant byte offsets against known heap object kind bounds (min-off..max-off) and access width.
pub fn xa_air_v_check_const_offset(opstr: Val, args: Val, valtbl: Val, blocks: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if xa_air_v_mem_op_p(opstr).is_none() {
        errs
    } else {
        let mops = xa_air_v_mem_operands(args);
        let mty = nth(0, mops);
        let base_op = nth(1, mops);
        let off_op = nth(2, mops);
        if (al_eq(xa_air_v_op_tag(base_op), sym("var")) && al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))) {
            let bname = xa_air_v_op_arg1(base_op);
            let bty = xa_air_v_val_type(bname, valtbl);
            let off = xa_air_v_op_arg1(off_op);
            let win = xa_air_v_offset_window(bname, valtbl, blocks);
            if win.is_none() {
                errs
            } else {
                let kname = nth(0, win);
                let tag = nth(1, win);
                let min_off = nth(2, win);
                let max_off = nth(3, win);
                let var_p = nth(4, win);
                let tb = (if mty.is_none() { 8 } else { xa_air_type_bytes(mty) });
                let w = (if (tb > 0) { tb } else { 8 });
                let lo = (if al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))) { (min_off + tag) } else { min_off });
                let hi_end = if al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))) {
                    ((max_off + tag) + 8)
                } else {
                    (max_off + 8)
                };
                if ((off < lo) || (var_p.is_none() && ((off + w) > hi_end))) {
                    xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                        "Constant offset ",
                        off.to_string(),
                        " (width ",
                        w.to_string(),
                        xa_cat5(
                            ") out of bounds for kind ",
                            kname.to_string(),
                            " [",
                            lo.to_string(),
                            concat("..", concat((hi_end - w).to_string(), "]"))
                        )
                    ))
                } else {
                    errs
                }
            }
        } else {
            errs
        }
    }
}

/// Extracts the thread-context slot name string from a symbol, string, or kind immediate operand.
pub fn xa_air_v_tc_slot_name(slot_op: Val) -> Val {
    let stag = xa_air_v_op_tag(slot_op);
    if (al_eq(stag, sym("imm-sym")) || al_eq(stag, sym("imm-str")) || al_eq(stag, sym("imm-kind"))) {
        xa_air_v_op_arg1(slot_op).to_string()
    } else if (stringp(slot_op) || symbolp(slot_op)) {
        slot_op.to_string()
    } else {
        None
    }
}

/// Validates an indexed TC slot access (i64 index, array-sized slot, bounds check, privileged dynamic index).
pub fn xa_air_v_check_tc_idx(idx_op: Val, opstr: Val, sname: Val, qwords: Val, priv_p: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    let ity = xa_air_v_op_type(idx_op, valtbl);
    let e0 = if al_truthy(&(xa_air_v_type_is_p(ity, "i64"))) {
        errs
    } else {
        xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " index must have type i64"))
    };
    if (qwords == 1) {
        xa_air_v_push_err(e0, fn_name, blk_name, src, concat(opstr, concat(" indexed form not allowed on scalar slot ", sname)))
    } else if al_eq(xa_air_v_op_tag(idx_op), sym("imm-i")) {
        let k = xa_air_v_op_arg1(idx_op);
        if ((k < 0) || (k >= qwords)) {
            xa_air_v_push_err(e0, fn_name, blk_name, src, xa_cat4(opstr, " index out of bounds for TC slot ", sname, concat(": ", k.to_string())))
        } else {
            e0
        }
    } else if priv_p.is_none() {
        xa_air_v_push_err(e0, fn_name, blk_name, src, concat(opstr, " dynamic TC index requires privileged module"))
    } else {
        e0
    }
}

/// Loads that copy a memory word into their destination (plain, indexed, ordered, TC, and atomic old-value reads).
pub fn xa_air_v_ptr_mem_load_op_p(opstr: Val) -> Val {
    (
        (opstr == "l.load") ||
        (
            (opstr == "l.load.imm") ||
            (
                (opstr == "l.load.vol") ||
                (
                    (opstr == "l.load.acq") ||
                    (
                        (opstr == "l.load.sc") ||
                        (
                            (opstr == "l.loadx") ||
                            ((opstr == "l.tc.load") || ((opstr == "l.cas") || ((opstr == "l.xchg") || (opstr == "l.xadd"))))
                        )
                    )
                )
            )
        )
    )
}

/// Stores and atomics whose last operand is the word written to memory (plain, indexed, ordered, and TC stores).
pub fn xa_air_v_ptr_mem_store_op_p(opstr: Val) -> Val {
    (
        (opstr == "l.store") ||
        (
            (opstr == "l.storex") ||
            (
                (opstr == "l.store.rel") ||
                (
                    (opstr == "l.store.sc") ||
                    (
                        (opstr == "l.tc.store") ||
                        ((opstr == "l.cas") || ((opstr == "l.xchg") || (opstr == "l.xadd")))
                    )
                )
            )
        )
    )
}

/// Returns the last operand of an operand list (the value a store or atomic writes), or nil when empty.
pub fn xa_air_v_last_arg(args: Val) -> Val {
    if (!pairp(args)) {
        None
    } else if tail(args).is_none() {
        head(args)
    } else {
        xa_air_v_last_arg(tail(args))
    }
}

/// True when any instruction destination is declared with type `ptr`.
pub fn xa_air_v_any_ptr_dst_p(dsts: Val) -> Val {
    if dsts.is_none() {
        None
    } else if al_truthy(&(xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "ptr"))) {
        true
    } else {
        xa_air_v_any_ptr_dst_p(tail(dsts))
    }
}

/// Rejects a raw `ptr` moved through memory (a `(type ptr)` access, a ptr loaded into a dst, or a ptr operand stored)
/// outside privileged modules: Rule P1 sees only SSA values there (mirrors alien-ir-verify; lowering never emits one).
pub fn xa_air_v_check_ptr_mem(opstr: Val, args: Val, dsts: Val, valtbl: Val, priv_p: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (al_truthy(&(priv_p)) ||
        (!(al_truthy(&(xa_air_v_ptr_mem_load_op_p(opstr))) ||
            al_truthy(&(xa_air_v_ptr_mem_store_op_p(opstr)))))) {
        errs
    } else {
        let mty = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) {
            xa_air_v_op_arg1(head(args))
        } else {
            None
        };
        let ld_ptr = if al_truthy(&(xa_air_v_ptr_mem_load_op_p(opstr))) {
            xa_air_v_any_ptr_dst_p(dsts)
        } else {
            None
        };
        let st_ptr = if al_truthy(&(xa_air_v_ptr_mem_store_op_p(opstr))) {
            xa_air_v_type_is_p(xa_air_v_op_type(xa_air_v_last_arg(args), valtbl), "ptr")
        } else {
            None
        };
        if (al_truthy(&(xa_air_v_type_is_p(mty, "ptr"))) || al_truthy(&(ld_ptr)) || al_truthy(&(st_ptr))) {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " moves a raw ptr through memory, which requires a privileged module (Rule P1 cannot track it)"))
        } else {
            errs
        }
    }
}

/// Verifies l.tc.load/l.tc.store slot existence, privilege level, GC-scanned val typing, and index bounds.
/// Sandboxed builtin fast paths may read the sandbox mode, but only privileged code can write it.
pub fn xa_air_v_check_tc_op(opstr: Val, args: Val, dsts: Val, valtbl: Val, priv_p: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (!((opstr == "l.tc.load") || (opstr == "l.tc.store"))) {
        errs
    } else {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let slot_op = (if pairp(rem) { head(rem) } else { None });
        let sname = xa_air_v_tc_slot_name(slot_op);
        let sinfo = (if sname.is_none() { None } else { xa_air_tc_slot_info(sname) });
        if sinfo.is_none() {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Unknown or invalid TC slot in ", concat(opstr, concat(": ", format_sexp(slot_op)))))
        } else {
            let scanned_p = nth(1, sinfo);
            let qwords = xa_air_tc_slot_qwords(sname);
            let nrem = xa_list_len(rem);
            let read_sandbox_p = if (sname == "sandbox") {
                if (opstr == "l.tc.load") {
                    if (nrem == 1) {
                        (if pairp(dsts) { xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "i64") } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let ep = if (priv_p.is_none() && xa_air_tc_slot_public_p(sname).is_none() && read_sandbox_p.is_none()) {
                xa_air_v_push_err(errs, fn_name, blk_name, src, concat("l.tc.load/store on privileged TC slot requires privileged module: ", sname))
            } else {
                errs
            };
            if (opstr == "l.tc.load") {
                let e1 = if (xa_list_len(dsts) == 1) {
                    ep
                } else {
                    xa_air_v_push_err(ep, fn_name, blk_name, src, "l.tc.load must have 1 dst")
                };
                let e2 = if pairp(dsts) {
                    {
                        let dty = xa_air_v_dst_type(head(dsts));
                        let ea = if (mty.is_none() || al_truthy(&(xa_air_type_eq_p(dty, mty)))) {
                            e1
                        } else {
                            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.tc.load dst type mismatches imm-type")
                        };
                        if (al_truthy(&(scanned_p)) && (xa_air_v_type_is_p(dty, "val")).is_none()) {
                            xa_air_v_push_err(ea, fn_name, blk_name, src, concat("GC-scanned TC slot ", concat(sname, " requires val dst")))
                        } else {
                            ea
                        }
                    }
                } else {
                    e1
                };
                if (nrem == 1) {
                    e2
                } else if (nrem == 2) {
                    xa_air_v_check_tc_idx(nth(1, rem), opstr, sname, qwords, priv_p, valtbl, fn_name, blk_name, src, e2)
                } else {
                    xa_air_v_push_err(e2, fn_name, blk_name, src, "Malformed l.tc.load operands")
                }
            } else {
                let e0 = if dsts.is_none() {
                    ep
                } else {
                    xa_air_v_push_err(ep, fn_name, blk_name, src, "l.tc.store cannot have dsts")
                };
                if (nrem == 2) {
                    let val_op = nth(1, rem);
                    let vty = xa_air_v_op_type(val_op, valtbl);
                    let e1 = if (mty.is_none() || ((!vty.is_none()) && al_truthy(&(xa_air_type_eq_p(vty, mty))))) {
                        e0
                    } else {
                        xa_air_v_push_err(e0, fn_name, blk_name, src, "l.tc.store value type mismatches imm-type")
                    };
                    if (al_truthy(&(scanned_p)) && (vty.is_none() || (xa_air_v_type_is_p(vty, "val")).is_none())) {
                        xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4("Cannot store non-val type ", format_sexp(vty), " into GC-scanned TC slot ", sname))
                    } else {
                        e1
                    }
                } else if (nrem == 3) {
                    let idx_op = nth(1, rem);
                    let val_op = nth(2, rem);
                    let vty = xa_air_v_op_type(val_op, valtbl);
                    let e1 = xa_air_v_check_tc_idx(idx_op, opstr, sname, qwords, priv_p, valtbl, fn_name, blk_name, src, e0);
                    let e2 = if (mty.is_none() || ((!vty.is_none()) && al_truthy(&(xa_air_type_eq_p(vty, mty))))) {
                        e1
                    } else {
                        xa_air_v_push_err(e1, fn_name, blk_name, src, "l.tc.store value type mismatches imm-type")
                    };
                    if (al_truthy(&(scanned_p)) && (vty.is_none() || (xa_air_v_type_is_p(vty, "val")).is_none())) {
                        xa_air_v_push_err(e2, fn_name, blk_name, src, xa_cat4("Cannot store non-val type ", format_sexp(vty), " into GC-scanned TC slot ", sname))
                    } else {
                        e2
                    }
                } else {
                    xa_air_v_push_err(e0, fn_name, blk_name, src, "Malformed l.tc.store operands")
                }
            }
        }
    }
}

/// Rejects memory orderings that are semantically illegal for a specific atomic load, store, or fence op.
pub fn xa_air_v_atomic_ord_bad_p(opstr: Val, ostr: Val) -> Val {
    if (opstr == "l.load.acq") {
        (
            (ostr == "rel") ||
            (
                (ostr == "release") ||
                ((ostr == "acqrel") || ((ostr == "acq_rel") || ((ostr == "rlx") || (ostr == "relaxed"))))
            )
        )
    } else if (opstr == "l.load.sc") {
        (
            (ostr == "rel") ||
            (
                (ostr == "release") ||
                (
                    (ostr == "acqrel") ||
                    (
                        (ostr == "acq_rel") ||
                        ((ostr == "acq") || ((ostr == "acquire") || ((ostr == "rlx") || (ostr == "relaxed"))))
                    )
                )
            )
        )
    } else if (opstr == "l.store.rel") {
        (
            (ostr == "acq") ||
            (
                (ostr == "acquire") ||
                ((ostr == "acqrel") || ((ostr == "acq_rel") || ((ostr == "rlx") || (ostr == "relaxed"))))
            )
        )
    } else if (opstr == "l.store.sc") {
        (
            (ostr == "acq") ||
            (
                (ostr == "acquire") ||
                (
                    (ostr == "acqrel") ||
                    (
                        (ostr == "acq_rel") ||
                        ((ostr == "rel") || ((ostr == "release") || ((ostr == "rlx") || (ostr == "relaxed"))))
                    )
                )
            )
        )
    } else if (opstr == "l.fence") {
        ((ostr == "rlx") || (ostr == "relaxed"))
    } else {
        None
    }
}

/// Extracts the byte-offset operand from an atomic memory instruction's remaining arguments.
pub fn xa_air_v_atomic_off_op(opstr: Val, rem: Val) -> Val {
    let n = xa_list_len(rem);
    if ((opstr == "l.load.acq") || (opstr == "l.load.sc")) {
        if (n >= 2) {
            nth(1, rem)
        } else {
            None
        }
    } else if ((opstr == "l.store.rel") ||
        (opstr == "l.store.sc") ||
        (opstr == "l.xchg") ||
        (opstr == "l.xadd")) {
        if (n >= 3) {
            nth(1, rem)
        } else {
            None
        }
    } else if (opstr == "l.cas") {
        if (n >= 4) {
            nth(1, rem)
        } else {
            None
        }
    } else {
        None
    }
}

/// Identifies atomic RMW and fence ops (l.cas, l.xchg, l.xadd, l.fence) requiring an explicit (ord ...) clause.
pub fn xa_air_v_atomic_needs_ord_p(opstr: Val) -> Val {
    ((opstr == "l.cas") || ((opstr == "l.xchg") || ((opstr == "l.xadd") || (opstr == "l.fence"))))
}

/// Resolves the 3-bit runtime pointer tag for a val base from its tag or kind refinement chain.
pub fn xa_air_v_val_tag_num(bname: Val, valtbl: Val, blocks: Val) -> Val {
    let th = xa_air_v_chain_get_fact_loop(bname, "tag", valtbl, blocks, HashMap::new(), 0);
    if (!th.is_none()) {
        tail(th)
    } else {
        let kh = xa_air_v_chain_get_fact_loop(bname, "kind", valtbl, blocks, HashMap::new(), 0);
        if kh.is_none() {
            None
        } else {
            let ki = xa_air_kind_info(tail(kh));
            if ki.is_none() {
                None
            } else {
                nth(1, ki)
            }
        }
    }
}

/// Verifies atomic ordering clauses and natural alignment of constant offsets (accounting for tagged val pointers).
pub fn xa_air_v_check_atomic(opstr: Val, flags: Val, args: Val, attrs: Val, valtbl: Val, blocks: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if ((flags & 8) == 0) {
        errs
    } else {
        let ord_cnt = al_wrap((xa_air_v_count_tag(attrs, "ord", 0) + xa_air_v_count_tag(attrs, "ordering", 0)));
        let e0 = if (ord_cnt > 1) {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Duplicate ord attribute on atomic op ", opstr))
        } else {
            errs
        };
        let oa1 = xa_air_v_get_attr(attrs, "ord");
        let oa2 = (if oa1.is_none() { xa_air_v_get_attr(attrs, "ordering") } else { oa1 });
        let oa = if (oa2.is_none() &&
                (opstr == "l.fence") &&
                pairp(args) &&
                (al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) ||
                    al_eq(xa_air_v_op_tag(head(args)), sym("imm-str")))) {
            cons(true, xa_air_v_op_arg1(head(args)))
        } else {
            oa2
        };
        let e1 = (if oa.is_none() { if al_truthy(&(xa_air_v_atomic_needs_ord_p(opstr))) {
            xa_air_v_push_err(e0, fn_name, blk_name, src, concat("Atomic op ", concat(opstr, " requires explicit ordering (ord ...)")))
        } else {
            e0
        } } else { {
            let ord = tail(oa);
            if xa_air_ord_valid_p(ord).is_none() {
                xa_air_v_push_err(e0, fn_name, blk_name, src, concat("Invalid atomic ordering ", format_sexp(ord)))
            } else if al_truthy(&(xa_air_v_atomic_ord_bad_p(opstr, ord.to_string()))) {
                xa_air_v_push_err(e0, fn_name, blk_name, src, xa_cat4("Illegal ordering ", ord.to_string(), " for atomic op ", opstr))
            } else {
                e0
            }
        } });
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let tb = (if mty.is_none() { 8 } else { xa_air_type_bytes(mty) });
        let align = (if (tb > 0) { tb } else { 8 });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let base_op = (if pairp(rem) { head(rem) } else { None });
        let off_op = xa_air_v_atomic_off_op(opstr, rem);
        if (al_eq(xa_air_v_op_tag(base_op), sym("var")) && al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))) {
            let bname = xa_air_v_op_arg1(base_op);
            let bty = xa_air_v_val_type(bname, valtbl);
            let off = xa_air_v_op_arg1(off_op);
            if al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))) {
                if (!(al_mod(off, align) == 0)) {
                    xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat5(
                        "Misaligned atomic offset ",
                        off.to_string(),
                        " (align ",
                        align.to_string(),
                        concat(") on ptr in ", opstr)
                    ))
                } else {
                    e1
                }
            } else if al_truthy(&(xa_air_v_type_is_p(bty, "val"))) {
                let tg = xa_air_v_val_tag_num(bname, valtbl, blocks);
                if tg.is_none() {
                    xa_air_v_push_err(e1, fn_name, blk_name, src, concat("Atomic op on val base without known tag/kind in ", opstr))
                } else if (!(al_mod((off + tg), align) == 0)) {
                    xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat5(
                        "Misaligned atomic offset ",
                        off.to_string(),
                        " (tag ",
                        tg.to_string(),
                        concat(", align ", concat(align.to_string(), concat(") on val in ", opstr)))
                    ))
                } else {
                    e1
                }
            } else {
                e1
            }
        } else {
            e1
        }
    }
}

/// Verifies that every operand in a list has the exact expected AIR type.
pub fn xa_air_v_check_all_args_type(args: Val, expected: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if args.is_none() {
        errs
    } else {
        let aty = xa_air_v_op_type(head(args), valtbl);
        if ((!aty.is_none()) && al_truthy(&(xa_air_type_eq_p(aty, expected)))) {
            xa_air_v_check_all_args_type(tail(args), expected, valtbl, fn_name, blk_name, src, opstr, errs)
        } else {
            xa_air_v_check_all_args_type(tail(args), expected, valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(opstr, " expects arg of type ", format_sexp(expected), ", got ", format_sexp(aty))))
        }
    }
}

/// Verifies that every operand in a list has an unboxed raw integer type (i8..i64).
pub fn xa_air_v_check_all_args_raw_int(args: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if args.is_none() {
        errs
    } else {
        let aty = xa_air_v_op_type(head(args), valtbl);
        if ((!aty.is_none()) && al_truthy(&(xa_air_v_raw_int_type_p(aty)))) {
            xa_air_v_check_all_args_raw_int(tail(args), valtbl, fn_name, blk_name, src, opstr, errs)
        } else {
            xa_air_v_check_all_args_raw_int(tail(args), valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " expects raw integer arg, got ", format_sexp(aty), "")))
        }
    }
}

/// Verifies that every operand in a list has a raw integer or ptr type for low-level comparisons.
pub fn xa_air_v_check_all_args_int_or_ptr(args: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if args.is_none() {
        errs
    } else {
        let aty = xa_air_v_op_type(head(args), valtbl);
        if ((!aty.is_none()) &&
            (al_truthy(&(xa_air_v_raw_int_type_p(aty))) || al_truthy(&(xa_air_v_type_is_p(aty, "ptr"))))) {
            xa_air_v_check_all_args_int_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, errs)
        } else {
            xa_air_v_check_all_args_int_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " expects raw integer or ptr arg, got ", format_sexp(aty), "")))
        }
    }
}

/// Checks direct call argument count and types against the callee function's declared parameters.
pub fn xa_air_v_check_call_sig_args(cargs: Val, fparams: Val, idx: Val, cname: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if (cargs.is_none() && fparams.is_none()) {
        errs
    } else if (cargs.is_none() || fparams.is_none()) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " arity mismatch"))
    } else {
        let aty = xa_air_v_op_type(head(cargs), valtbl);
        let pty = xa_air_v_param_type(head(fparams));
        let e1 = if ((!aty.is_none()) && (!pty.is_none()) && al_truthy(&(xa_air_type_eq_p(aty, pty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                opstr,
                " to ",
                cname,
                " arg #",
                xa_cat3(idx.to_string(), " type mismatch: expected ", format_sexp(pty))
            ))
        };
        xa_air_v_check_call_sig_args(tail(cargs), tail(fparams), al_wrap((idx + 1)), cname, valtbl, fn_name, blk_name, src, opstr, e1)
    }
}

/// Checks direct call destination count and types against the callee function's declared return types.
pub fn xa_air_v_check_call_sig_rets(dsts: Val, frets: Val, idx: Val, cname: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if (dsts.is_none() && frets.is_none()) {
        errs
    } else if (dsts.is_none() || frets.is_none()) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " return arity mismatch"))
    } else {
        let dty = xa_air_v_dst_type(head(dsts));
        let rty = head(frets);
        let e1 = if ((!dty.is_none()) && (!rty.is_none()) && al_truthy(&(xa_air_type_eq_p(dty, rty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                opstr,
                " to ",
                cname,
                " ret #",
                xa_cat3(idx.to_string(), " type mismatch: expected ", format_sexp(rty))
            ))
        };
        xa_air_v_check_call_sig_rets(tail(dsts), tail(frets), al_wrap((idx + 1)), cname, fn_name, blk_name, src, opstr, e1)
    }
}

/// Verifies that a tail-callee's return type list matches the enclosing caller's return signature.
pub fn xa_air_v_check_type_lists_match(t1: Val, t2: Val, idx: Val, cname: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if (t1.is_none() && t2.is_none()) {
        errs
    } else if (t1.is_none() || t2.is_none()) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " return arity does not match caller"))
    } else {
        let e1 = if al_truthy(&(xa_air_type_eq_p(head(t1), head(t2)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                opstr,
                " to ",
                cname,
                " ret #",
                concat(idx.to_string(), " does not match caller return type")
            ))
        };
        xa_air_v_check_type_lists_match(tail(t1), tail(t2), al_wrap((idx + 1)), cname, fn_name, blk_name, src, opstr, e1)
    }
}

/// Verifies that syscall arguments passed to l.sys are all i64 or ptr.
pub fn xa_air_v_check_all_args_i64_or_ptr(args: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if args.is_none() {
        errs
    } else {
        let aty = xa_air_v_op_type(head(args), valtbl);
        if ((!aty.is_none()) &&
            (al_truthy(&(xa_air_v_type_is_p(aty, "i64"))) || al_truthy(&(xa_air_v_type_is_p(aty, "ptr"))))) {
            xa_air_v_check_all_args_i64_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, errs)
        } else {
            xa_air_v_check_all_args_i64_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " expects i64 or ptr arg, got ", format_sexp(aty), "")))
        }
    }
}

/// Whitelists the supported Linux x86-64 syscall names permitted in l.sys instructions.
pub fn xa_air_v_known_sys_p(sname: Val) -> Val {
    (
        (sname == "read") ||
        (
            (sname == "write") ||
            (
                (sname == "open") ||
                (
                    (sname == "close") ||
                    (
                        (sname == "stat") ||
                        (
                            (sname == "fstat") ||
                            (
                                (sname == "lstat") ||
                                (
                                    (sname == "poll") ||
                                    (
                                        (sname == "lseek") ||
                                        (
                                            (sname == "mmap") ||
                                            (
                                                (sname == "mprotect") ||
                                                (
                                                    (sname == "munmap") ||
                                                    (
                                                        (sname == "madvise") ||
                                                        (
                                                            (sname == "brk") ||
                                                            (
                                                                (sname == "rt_sigaction") ||
                                                                (
                                                                    (sname == "ioctl") ||
                                                                    (
                                                                        (sname == "pread64") ||
                                                                        (
                                                                            (sname == "pwrite64") ||
                                                                            (
                                                                                (sname == "pipe") ||
                                                                                (
                                                                                    (sname == "sched_yield") ||
                                                                                    (
                                                                                        (sname == "dup") ||
                                                                                        (
                                                                                            (sname == "dup2") ||
                                                                                            (
                                                                                                (sname == "nanosleep") ||
                                                                                                (
                                                                                                    (sname == "getpid") ||
                                                                                                    (
                                                                                                        (sname == "socket") ||
                                                                                                        (
                                                                                                            (sname == "connect") ||
                                                                                                            (
                                                                                                                (sname == "accept") ||
                                                                                                                (
                                                                                                                    (sname == "sendto") ||
                                                                                                                    (
                                                                                                                        (sname == "recvfrom") ||
                                                                                                                        (
                                                                                                                            (sname == "shutdown") ||
                                                                                                                            (
                                                                                                                                (sname == "bind") ||
                                                                                                                                (
                                                                                                                                    (sname == "listen") ||
                                                                                                                                    (
                                                                                                                                        (sname == "setsockopt") ||
                                                                                                                                        (
                                                                                                                                            (sname == "getsockopt") ||
                                                                                                                                            (
                                                                                                                                                (sname == "clone") ||
                                                                                                                                                (
                                                                                                                                                    (sname == "fork") ||
                                                                                                                                                    (
                                                                                                                                                        (sname == "execve") ||
                                                                                                                                                        (
                                                                                                                                                            (sname == "exit") ||
                                                                                                                                                            (
                                                                                                                                                                (sname == "wait4") ||
                                                                                                                                                                (
                                                                                                                                                                    (sname == "waitid") ||
                                                                                                                                                                    (
                                                                                                                                                                        (sname == "kill") ||
                                                                                                                                                                        (
                                                                                                                                                                            (sname == "setpgid") ||
                                                                                                                                                                            (
                                                                                                                                                                                (sname == "fcntl") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (sname == "flock") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (sname == "fsync") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (sname == "fdatasync") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (sname == "ftruncate") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (sname == "getcwd") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (sname == "chdir") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (sname == "rename") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (sname == "mkdir") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (sname == "rmdir") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (sname == "unlink") ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (sname == "readlink") ||
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (sname == "chmod") ||
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (sname == "umask") ||
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        (sname == "getrlimit") ||
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            (sname == "getuid") ||
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                (sname == "getgid") ||
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    (sname == "geteuid") ||
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        (sname == "getegid") ||
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            (sname == "getppid") ||
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                (sname == "arch_prctl") ||
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    (sname == "gettid") ||
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        (sname == "futex") ||
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            (sname == "getdents64") ||
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                (sname == "clock_gettime") ||
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    (sname == "exit_group") ||
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        (sname == "openat") ||
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            (sname == "mkdirat") ||
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                (sname == "newfstatat") ||
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    (sname == "unlinkat") ||
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        (sname == "readlinkat") ||
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            (sname == "renameat") ||
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                (sname == "fchmodat") ||
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    (sname == "ppoll") ||
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        (sname == "dup3") ||
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            (sname == "pipe2") ||
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                (sname == "renameat2") ||
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    (sname == "getrandom") ||
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        (sname == "statx") ||
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            (sname == "prctl") ||
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                (sname == "accept4") ||
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    (sname == "prlimit64") ||
                                                                                                                                                                                                                                                                                                                                                    ((sname == "seccomp") || ((sname == "close_range") || (sname == "fchmod")))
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
                )
            )
        )
    )
}

/// Checks whether an operand refers to static imm-data or an immutable SSA value.
pub fn xa_air_v_op_immutable_p(op: Val, valtbl: Val, blocks: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("imm-data")) {
        true
    } else {
        if al_eq(xa_air_v_op_tag(op), sym("var")) {
            xa_air_v_val_immutable_p(xa_air_v_op_arg1(op), valtbl, blocks)
        } else {
            None
        }
    }
}

/// Performs per-opcode operand, destination, immutability, and call-signature type checks across AIR instructions.
pub fn xa_air_v_check_inst_typing(inst: Val, valtbl: Val, blocks: Val, data_map: Val, fn_map: Val, priv_p: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    let opstr = xa_air_inst_op(inst).to_string();
    let args = xa_air_inst_args(inst);
    let dsts = xa_air_inst_dsts(inst);
    let src = xa_air_inst_src(inst);
    let ndsts = xa_list_len(dsts);
    let d0ty = (if pairp(dsts) { xa_air_v_dst_type(head(dsts)) } else { None });
    if ((opstr == "l.load") ||
        (opstr == "l.load.imm") ||
        (opstr == "l.load.vol") ||
        (opstr == "l.load.acq") ||
        (opstr == "l.load.sc")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let base_op = (if pairp(rem) { head(rem) } else { None });
        let off_op = (if (pairp(rem) && pairp(tail(rem))) { nth(1, rem) } else { None });
        let bty = xa_air_v_op_type(base_op, valtbl);
        let oty = xa_air_v_op_type(off_op, valtbl);
        let e1 = if (ndsts == 1) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " requires 1 dst"))
        };
        let e2 = if (mty.is_none() || d0ty.is_none() || al_truthy(&(xa_air_type_eq_p(d0ty, mty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " dst type mismatches imm-type"))
        };
        let e3 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, concat(opstr, " base must be val or ptr"))
        };
        let e4 = if ((!oty.is_none()) && al_truthy(&(xa_air_v_type_is_p(oty, "i64")))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, concat(opstr, " offset must be i64"))
        };
        if (opstr == "l.load.imm") {
            if (al_eq(xa_air_v_op_tag(base_op), sym("var")) &&
                al_truthy(&(xa_air_v_val_immutable_p(xa_air_v_op_arg1(base_op), valtbl, blocks)))) {
                e4
            } else if al_eq(xa_air_v_op_tag(base_op), sym("imm-data")) {
                e4
            } else {
                xa_air_v_push_err(e4, fn_name, blk_name, src, "l.load.imm requires immutable or constant base")
            }
        } else {
            e4
        }
    } else if (opstr == "l.loadx") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let bty = (if pairp(rem) { xa_air_v_op_type(head(rem), valtbl) } else { None });
        let ity = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let e1 = if (ndsts == 1) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.loadx requires 1 dst")
        };
        let e2 = if (mty.is_none() || d0ty.is_none() || al_truthy(&(xa_air_type_eq_p(d0ty, mty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.loadx dst type mismatches imm-type")
        };
        let e3 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.loadx base must be val or ptr")
        };
        if ((!ity.is_none()) && al_truthy(&(xa_air_v_type_is_p(ity, "i64")))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "l.loadx index must be i64")
        }
    } else if ((opstr == "l.store") || (opstr == "l.store.rel") || (opstr == "l.store.sc")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let bty = (if pairp(rem) { xa_air_v_op_type(head(rem), valtbl) } else { None });
        let oty = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let vop = (if (pairp(rem) && pairp(tail(tail(rem)))) { nth(2, rem) } else { None });
        let vty = xa_air_v_op_type(vop, valtbl);
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " cannot have dsts"))
        };
        let e2 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " base must be val or ptr"))
        };
        let e3 = if ((!oty.is_none()) && al_truthy(&(xa_air_v_type_is_p(oty, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, concat(opstr, " offset must be i64"))
        };
        let e4 = if ((!vty.is_none()) && (mty.is_none() || al_truthy(&(xa_air_type_eq_p(vty, mty))))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, concat(opstr, " stored value mismatches imm-type"))
        };
        if (al_truthy(&(xa_air_v_type_is_p(mty, "val"))) &&
            (!(al_truthy(&(xa_air_v_op_is_val_p(vop, valtbl, data_map)))))) {
            xa_air_v_push_err(e4, fn_name, blk_name, src, concat(opstr, " val store requires tagged val operand"))
        } else {
            e4
        }
    } else if (opstr == "l.storex") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let bty = (if pairp(rem) { xa_air_v_op_type(head(rem), valtbl) } else { None });
        let ity = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let vop = (if pairp(rem) { head(reverse(rem)) } else { None });
        let vty = xa_air_v_op_type(vop, valtbl);
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.storex cannot have dsts")
        };
        let e2 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.storex base must be val or ptr")
        };
        let e3 = if ((!ity.is_none()) && al_truthy(&(xa_air_v_type_is_p(ity, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.storex index must be i64")
        };
        let e4 = if ((!vty.is_none()) && (mty.is_none() || al_truthy(&(xa_air_type_eq_p(vty, mty))))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "l.storex stored value mismatches imm-type")
        };
        if (al_truthy(&(xa_air_v_type_is_p(mty, "val"))) &&
            (!(al_truthy(&(xa_air_v_op_is_val_p(vop, valtbl, data_map)))))) {
            xa_air_v_push_err(e4, fn_name, blk_name, src, "l.storex val store requires tagged val operand")
        } else {
            e4
        }
    } else if (opstr == "l.store.wb") {
        let mops = xa_air_v_mem_operands(args);
        let mty = nth(0, mops);
        let base_op = nth(1, mops);
        let off_op = nth(2, mops);
        let val_op = nth(3, mops);
        let bty = xa_air_v_op_type(base_op, valtbl);
        let oty = xa_air_v_op_type(off_op, valtbl);
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.store.wb cannot have dsts")
        };
        let e2 = if (mty.is_none() || al_truthy(&(xa_air_v_type_is_p(mty, "val")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.store.wb imm-type must be val")
        };
        let e3 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.store.wb base must be val or ptr")
        };
        let e4 = if ((!oty.is_none()) && al_truthy(&(xa_air_v_type_is_p(oty, "i64")))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "l.store.wb offset must be i64")
        };
        let e5 = if al_truthy(&(xa_air_v_op_is_val_p(val_op, valtbl, data_map))) {
            e4
        } else {
            xa_air_v_push_err(e4, fn_name, blk_name, src, "l.store.wb value must have tagged val type")
        };
        if (al_eq(xa_air_v_op_tag(base_op), sym("imm-data")) ||
            (al_eq(xa_air_v_op_tag(base_op), sym("var")) &&
                al_truthy(&(xa_air_v_val_immutable_p(xa_air_v_op_arg1(base_op), valtbl, blocks))))) {
            xa_air_v_push_err(e5, fn_name, blk_name, src, "l.store.wb illegal on immutable or constant base")
        } else {
            e5
        }
    } else if (opstr == "l.bitcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let src_op = if al_truthy(&(has_ty)) {
            (if pairp(tail(args)) { nth(1, args) } else { None })
        } else {
            head(args)
        };
        let sty = xa_air_v_op_type(src_op, valtbl);
        let e1 = if (ndsts == 1) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.bitcast requires 1 dst")
        };
        let e2 = if (mty.is_none() || d0ty.is_none() || al_truthy(&(xa_air_type_eq_p(d0ty, mty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.bitcast dst type mismatches imm-type")
        };
        let bad_d = if d0ty.is_none() {
            true
        } else {
            al_or(
                xa_air_v_type_is_p(d0ty, "val"),
                || al_or(
                    xa_air_v_type_is_p(d0ty, "ptr"),
                    || al_or(xa_air_v_type_is_p(d0ty, "b1"), || xa_air_v_vec_type_p(d0ty))
                )
            )
        };
        let bad_s = if sty.is_none() {
            true
        } else {
            al_or(
                xa_air_v_type_is_p(sty, "val"),
                || al_or(
                    xa_air_v_type_is_p(sty, "ptr"),
                    || al_or(xa_air_v_type_is_p(sty, "b1"), || xa_air_v_vec_type_p(sty))
                )
            )
        };
        if (al_truthy(&(bad_d)) ||
            al_truthy(&(bad_s)) ||
            (!(xa_air_type_bytes(d0ty) == xa_air_type_bytes(sty)))) {
            xa_air_v_push_err(e2, fn_name, blk_name, src, xa_cat4("Illegal l.bitcast between ", format_sexp(sty), " and ", format_sexp(d0ty)))
        } else {
            e2
        }
    } else if (opstr == "l.val.bits") {
        let vty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "i64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.val.bits must produce 1 i64 dst")
        };
        if ((!vty.is_none()) && al_truthy(&(xa_air_v_type_is_p(vty, "val")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.val.bits arg0 must have type val")
        }
    } else if (opstr == "l.fix.word") {
        let wty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.fix.word must produce 1 val dst")
        };
        if ((!wty.is_none()) && al_truthy(&(xa_air_v_type_is_p(wty, "i64")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.fix.word arg0 must have type i64")
        }
    } else if ((opstr == "l.alloc") || (opstr == "l.alloc.fill")) {
        let nty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let hty = (if (pairp(args) && pairp(tail(args))) { xa_air_v_op_type(nth(1, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "ptr")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 ptr dst"))
        };
        let e2 = if ((!nty.is_none()) && al_truthy(&(xa_air_v_type_is_p(nty, "i64")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " size must be i64"))
        };
        let e3 = if ((!hty.is_none()) && al_truthy(&(xa_air_v_type_is_p(hty, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, concat(opstr, " header must be i64"))
        };
        if (opstr == "l.alloc.fill") {
            let fty = if (pairp(args) && pairp(tail(tail(args)))) {
                xa_air_v_op_type(nth(2, args), valtbl)
            } else {
                None
            };
            if (fty.is_none() ||
                al_truthy(&(xa_air_v_vec_type_p(fty))) ||
                al_truthy(&(xa_air_v_type_is_p(fty, "ptr")))) {
                xa_air_v_push_err(e3, fn_name, blk_name, src, "l.alloc.fill fill operand must be a non-ptr scalar or val")
            } else {
                e3
            }
        } else {
            e3
        }
    } else if (opstr == "l.tag") {
        let pty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let t_op = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.tag must produce 1 val dst")
        };
        let e2 = if ((!pty.is_none()) && al_truthy(&(xa_air_v_type_is_p(pty, "ptr")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.tag arg0 must have type ptr")
        };
        if al_eq(xa_air_v_op_tag(t_op), sym("imm-i")) {
            let tg = xa_air_v_op_arg1(t_op);
            if ((tg >= 1) && (tg <= 6)) {
                e2
            } else {
                xa_air_v_push_err(e2, fn_name, blk_name, src, concat("l.tag immediate tag must be in 1..6, got ", tg.to_string()))
            }
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.tag arg1 must be imm-i in 1..6")
        }
    } else if (opstr == "l.addr") {
        let vty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "ptr")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.addr must produce 1 ptr dst")
        };
        if ((!vty.is_none()) && al_truthy(&(xa_air_v_type_is_p(vty, "val")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.addr arg0 must have type val")
        }
    } else if ((opstr == "l.add") ||
        (opstr == "l.sub") ||
        (opstr == "l.mul") ||
        (opstr == "l.and") ||
        (opstr == "l.or") ||
        (opstr == "l.xor") ||
        (opstr == "l.shl") ||
        (opstr == "l.shr") ||
        (opstr == "l.sar") ||
        (opstr == "l.sdiv") ||
        (opstr == "l.udiv") ||
        (opstr == "l.srem") ||
        (opstr == "l.urem") ||
        (opstr == "l.mulh") ||
        (opstr == "l.umulh") ||
        (opstr == "l.not") ||
        (opstr == "l.neg") ||
        (opstr == "l.popcnt") ||
        (opstr == "l.clz") ||
        (opstr == "l.ctz") ||
        (opstr == "l.bswap") ||
        (opstr == "l.rotr32")) {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_raw_int_type_p(d0ty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 raw integer dst"))
        };
        xa_air_v_check_all_args_raw_int(args, valtbl, fn_name, blk_name, src, opstr, e1)
    } else if ((opstr == "l.zext") || (opstr == "l.sext") || (opstr == "l.trunc")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let src_op = if al_truthy(&(has_ty)) {
            (if pairp(tail(args)) { nth(1, args) } else { None })
        } else {
            head(args)
        };
        let sty = xa_air_v_op_type(src_op, valtbl);
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_raw_int_type_p(d0ty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 raw integer dst"))
        };
        let e2 = if (mty.is_none() || d0ty.is_none() || al_truthy(&(xa_air_type_eq_p(d0ty, mty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " dst type mismatches imm-type"))
        };
        if ((!sty.is_none()) &&
            (al_truthy(&(xa_air_v_raw_int_type_p(sty))) ||
                ((opstr == "l.zext") && al_truthy(&(xa_air_v_type_is_p(sty, "b1")))))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, concat(opstr, " invalid source type ", format_sexp(sty)))
        }
    } else if ((opstr == "l.add.ovf") ||
        (opstr == "l.sub.ovf") ||
        (opstr == "l.mul.ovf") ||
        (opstr == "l.add.c") ||
        (opstr == "l.sub.c")) {
        let e1 = if ((ndsts == 2) &&
                al_truthy(&(xa_air_v_type_is_p(xa_air_v_dst_type(nth(0, dsts)), "i64"))) &&
                al_truthy(&(xa_air_v_type_is_p(xa_air_v_dst_type(nth(1, dsts)), "b1")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must have dsts (i64 b1)"))
        };
        xa_air_v_check_all_args_type(args, "i64", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if ((opstr == "l.eq") ||
        (opstr == "l.ne") ||
        (opstr == "l.lt") ||
        (opstr == "l.le") ||
        (opstr == "l.gt") ||
        (opstr == "l.ge") ||
        (opstr == "l.ult") ||
        (opstr == "l.ule") ||
        (opstr == "l.ugt") ||
        (opstr == "l.uge")) {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "b1")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 b1 dst"))
        };
        xa_air_v_check_all_args_int_or_ptr(args, valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "l.fcmp") {
        let rem = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            tail(args)
        } else {
            args
        };
        let a0ty = (if pairp(rem) { xa_air_v_op_type(nth(0, rem), valtbl) } else { None });
        let a1ty = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "b1")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.fcmp must produce 1 b1 dst")
        };
        if (al_truthy(&(xa_air_v_float_type_p(a0ty))) &&
            al_truthy(&(xa_air_v_float_type_p(a1ty))) &&
            al_truthy(&(xa_air_type_eq_p(a0ty, a1ty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.fcmp expects matching float operands")
        }
    } else if (opstr == "l.select") {
        let cty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let t1 = (if (pairp(args) && pairp(tail(args))) { xa_air_v_op_type(nth(1, args), valtbl) } else { None });
        let t2 = if (pairp(args) && pairp(tail(tail(args)))) {
            xa_air_v_op_type(nth(2, args), valtbl)
        } else {
            None
        };
        let e1 = if (ndsts == 1) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.select requires 1 dst")
        };
        let e2 = if ((!cty.is_none()) && al_truthy(&(xa_air_v_type_is_p(cty, "b1")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.select cond must be b1")
        };
        if ((!d0ty.is_none()) &&
            (!t1.is_none()) &&
            (!t2.is_none()) &&
            al_truthy(&(xa_air_type_eq_p(d0ty, t1))) &&
            al_truthy(&(xa_air_type_eq_p(d0ty, t2)))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.select arm types must match dst type")
        }
    } else if ((opstr == "l.fadd") ||
        (opstr == "l.fsub") ||
        (opstr == "l.fmul") ||
        (opstr == "l.fdiv") ||
        (opstr == "l.fsqrt") ||
        (opstr == "l.fma")) {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_float_type_p(d0ty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 float dst"))
        };
        xa_air_v_check_all_args_type(args, d0ty, valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "l.cvt.i64.f64") {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "i64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.i64.f64 must produce i64")
        };
        xa_air_v_check_all_args_type(args, "f64", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "l.cvt.f64.i64") {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "f64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.f64.i64 must produce f64")
        };
        xa_air_v_check_all_args_type(args, "i64", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "l.cvt.f32.f64") {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "f32")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.f32.f64 must produce f32")
        };
        xa_air_v_check_all_args_type(args, "f64", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "l.cvt.f64.f32") {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "f64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.f64.f32 must produce f64")
        };
        xa_air_v_check_all_args_type(args, "f32", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "l.cas") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let bty = (if pairp(rem) { xa_air_v_op_type(nth(0, rem), valtbl) } else { None });
        let oty = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let oldty = if (pairp(rem) && pairp(tail(tail(rem)))) {
            xa_air_v_op_type(nth(2, rem), valtbl)
        } else {
            None
        };
        let newty = if (pairp(rem) && pairp(tail(tail(tail(rem))))) {
            xa_air_v_op_type(nth(3, rem), valtbl)
        } else {
            None
        };
        let e1 = if ((ndsts == 1) || (ndsts == 2)) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cas must have 1 or 2 dsts")
        };
        let e2 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.cas base must be val or ptr")
        };
        let e3 = if ((!oty.is_none()) && al_truthy(&(xa_air_v_type_is_p(oty, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.cas offset must be i64")
        };
        if ((!mty.is_none()) &&
            (!oldty.is_none()) &&
            (!newty.is_none()) &&
            al_truthy(&(xa_air_type_eq_p(oldty, mty))) &&
            al_truthy(&(xa_air_type_eq_p(newty, mty)))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "l.cas old/new types must match imm-type")
        }
    } else if ((opstr == "l.xchg") || (opstr == "l.xadd")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let bty = (if pairp(rem) { xa_air_v_op_type(nth(0, rem), valtbl) } else { None });
        let oty = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let vty = if (pairp(rem) && pairp(tail(tail(rem)))) {
            xa_air_v_op_type(nth(2, rem), valtbl)
        } else {
            None
        };
        let e1 = if ((ndsts == 1) && (mty.is_none() || al_truthy(&(xa_air_type_eq_p(d0ty, mty))))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " dst must match imm-type"))
        };
        let e2 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " base must be val or ptr"))
        };
        let e3 = if ((!oty.is_none()) && al_truthy(&(xa_air_v_type_is_p(oty, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, concat(opstr, " offset must be i64"))
        };
        if ((!vty.is_none()) && (mty.is_none() || al_truthy(&(xa_air_type_eq_p(vty, mty))))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, concat(opstr, " value must match imm-type"))
        }
    } else if (opstr == "h.refine") {
        let a0 = (if pairp(args) { nth(0, args) } else { None });
        let a1 = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
        let a0ty = xa_air_v_op_type(a0, valtbl);
        let e1 = if ((ndsts == 1) && (!a0ty.is_none()) && al_truthy(&(xa_air_type_eq_p(d0ty, a0ty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "h.refine dst type must match input type")
        };
        if (al_eq(xa_air_v_op_tag(a1), sym("imm-fact")) &&
            al_truthy(&(xa_air_fact_dyn_p(xa_air_v_op_arg1(a1))))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "h.refine fact must be dynamically checkable (unique/young/immutable/noescape forbidden)")
        }
    } else if (opstr == "h.f64.unbox") {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "f64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "h.f64.unbox must produce f64")
        };
        xa_air_v_check_all_args_type(args, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "h.f64.box") {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "h.f64.box must produce val")
        };
        xa_air_v_check_all_args_type(args, "f64", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if ((opstr == "h.is") ||
        (opstr == "h.null?") ||
        (opstr == "h.fx.eq") ||
        (opstr == "h.fx.lt") ||
        (opstr == "h.fx.le") ||
        (opstr == "h.fx.gt") ||
        (opstr == "h.fx.ge") ||
        (opstr == "h.num.eq") ||
        (opstr == "h.lt") ||
        (opstr == "h.le") ||
        (opstr == "h.gt") ||
        (opstr == "h.ge") ||
        (opstr == "h.eq") ||
        (opstr == "h.ne") ||
        (opstr == "h.equal")) {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "b1")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce b1"))
        };
        let vargs = if ((opstr == "h.is") && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))) {
            tail(args)
        } else {
            args
        };
        xa_air_v_check_all_args_type(vargs, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "h.const") {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "h.const must produce 1 val dst")
        };
        let a0 = (if pairp(args) { head(args) } else { None });
        if (priv_p.is_none() && al_eq(xa_air_v_op_tag(a0), sym("imm-data"))) {
            let dk = xa_sb_get_val(xa_air_v_op_arg1(a0), data_map);
            if (al_truthy(&(xa_air_v_data_kind_val_p(dk))) || (dk == "f64")) {
                e1
            } else {
                xa_air_v_push_err(e1, fn_name, blk_name, src, concat("h.const cannot load non-val data kind ", dk.to_string()))
            }
        } else {
            e1
        }
    } else if ((opstr == "h.check") ||
        (opstr == "h.add") ||
        (opstr == "h.sub") ||
        (opstr == "h.mul") ||
        (opstr == "h.div") ||
        (opstr == "h.mod") ||
        (opstr == "h.fx.add") ||
        (opstr == "h.fx.sub") ||
        (opstr == "h.fx.mul") ||
        (opstr == "h.fx.div") ||
        (opstr == "h.fx.mod") ||
        (opstr == "h.fx.and") ||
        (opstr == "h.fx.or") ||
        (opstr == "h.fx.xor") ||
        (opstr == "h.fx.shl") ||
        (opstr == "h.fx.shr") ||
        (opstr == "h.cons") ||
        (opstr == "h.car") ||
        (opstr == "h.cdr") ||
        (opstr == "h.vec.new") ||
        (opstr == "h.vec.len") ||
        (opstr == "h.str.len") ||
        (opstr == "h.str.cat") ||
        (opstr == "h.map.get") ||
        (opstr == "h.map.put") ||
        (opstr == "h.map.put.reuse") ||
        (opstr == "h.rev.reuse")) {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 val dst"))
        };
        let vargs = if ((opstr == "h.check") && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))) {
            tail(args)
        } else {
            args
        };
        xa_air_v_check_all_args_type(vargs, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if ((opstr == "h.vec.ref") ||
        (opstr == "h.vec.set") ||
        (opstr == "h.vec.set.reuse") ||
        (opstr == "h.str.byte")) {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 val dst"))
        };
        let a0ty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let a1ty = (if (pairp(args) && pairp(tail(args))) { xa_air_v_op_type(nth(1, args), valtbl) } else { None });
        let e2 = if ((!a0ty.is_none()) && al_truthy(&(xa_air_v_type_is_p(a0ty, "val")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " arg0 must be val"))
        };
        let e3 = if ((!a1ty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(a1ty, "val"))) || al_truthy(&(xa_air_v_type_is_p(a1ty, "i64"))))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, concat(opstr, " index must be val or i64"))
        };
        if ((opstr == "h.vec.set") || (opstr == "h.vec.set.reuse")) {
            let a2ty = if (pairp(args) && pairp(tail(tail(args)))) {
                xa_air_v_op_type(nth(2, args), valtbl)
            } else {
                None
            };
            if ((!a2ty.is_none()) && al_truthy(&(xa_air_v_type_is_p(a2ty, "val")))) {
                e3
            } else {
                xa_air_v_push_err(e3, fn_name, blk_name, src, concat(opstr, " elem must be val"))
            }
        } else {
            e3
        }
    } else if (opstr == "h.arena.exit") {
        let e1 = if (ndsts == xa_list_len(args)) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "h.arena.exit dst count must equal arg count")
        };
        xa_air_v_check_all_args_type(args, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "v.load") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let bty = (if pairp(rem) { xa_air_v_op_type(nth(0, rem), valtbl) } else { None });
        let oty = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_vec_type_p(d0ty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.load must produce vec dst")
        };
        let e2 = if (mty.is_none() || d0ty.is_none() || al_truthy(&(xa_air_type_eq_p(d0ty, mty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "v.load dst mismatches imm-type")
        };
        let e3 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "v.load base must be val or ptr")
        };
        if ((!oty.is_none()) && al_truthy(&(xa_air_v_type_is_p(oty, "i64")))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "v.load offset must be i64")
        }
    } else if (opstr == "v.store") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let bty = (if pairp(rem) { xa_air_v_op_type(nth(0, rem), valtbl) } else { None });
        let oty = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_type(nth(1, rem), valtbl) } else { None });
        let vty = if (pairp(rem) && pairp(tail(tail(rem)))) {
            xa_air_v_op_type(nth(2, rem), valtbl)
        } else {
            None
        };
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.store cannot have dsts")
        };
        let e2 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) || al_truthy(&(xa_air_v_type_is_p(bty, "ptr"))))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "v.store base must be val or ptr")
        };
        let e3 = if ((!oty.is_none()) && al_truthy(&(xa_air_v_type_is_p(oty, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "v.store offset must be i64")
        };
        if (al_truthy(&(xa_air_v_vec_type_p(vty))) &&
            (mty.is_none() || al_truthy(&(xa_air_type_eq_p(vty, mty))))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "v.store value must be vec matching imm-type")
        }
    } else if ((opstr == "v.add") ||
        (opstr == "v.mul") ||
        (opstr == "v.fma") ||
        (opstr == "v.cmpeq") ||
        (opstr == "v.or")) {
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_vec_type_p(d0ty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce vec dst"))
        };
        xa_air_v_check_all_args_type(args, d0ty, valtbl, fn_name, blk_name, src, opstr, e1)
    } else if (opstr == "v.broadcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = if al_truthy(&(has_ty)) {
            (if pairp(tail(args)) { nth(1, args) } else { None })
        } else {
            head(args)
        };
        let sty = xa_air_v_op_type(src_op, valtbl);
        let ety = (if al_truthy(&(xa_air_v_vec_type_p(d0ty))) { nth(1, d0ty) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_vec_type_p(d0ty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.broadcast must produce vec dst")
        };
        if ((!ety.is_none()) &&
            (!sty.is_none()) &&
            (al_truthy(&(xa_air_type_eq_p(sty, ety))) ||
                (al_truthy(&(xa_air_v_type_is_p(sty, "i64"))) &&
                    ((ety == "i8") || (ety == "i16") || (ety == "i32"))) ||
                ((ety == "f32") && al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "v.broadcast arg must match vec element type")
        }
    } else if (opstr == "v.widen") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let src_op = (if pairp(rem) { head(rem) } else { None });
        let sty = xa_air_v_op_type(src_op, valtbl);
        let pair_ok = if al_truthy(&(xa_air_v_vec_type_p(sty))) {
            if al_truthy(&(xa_air_v_vec_type_p(d0ty))) {
                (
                    (
                        ((nth(1, sty) == "f32") && (nth(1, d0ty) == "f64")) ||
                        ((nth(1, sty) == "i32") && (nth(1, d0ty) == "i64"))
                    ) &&
                    (nth(2, sty) >= nth(2, d0ty))
                )
            } else {
                None
            }
        } else {
            None
        };
        let e0 = if (pairp(rem) && tail(rem).is_none()) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.widen expects exactly 1 vector operand")
        };
        let e1 = if (ndsts == 1) {
            e0
        } else {
            xa_air_v_push_err(e0, fn_name, blk_name, src, "v.widen must produce one vec dst")
        };
        let e2 = if (mty.is_none() || d0ty.is_none() || al_truthy(&(xa_air_type_eq_p(d0ty, mty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "v.widen dst mismatches imm-type")
        };
        if al_truthy(&(pair_ok)) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "v.widen needs (vec f32 M)->(vec f64 N) or (vec i32 M)->(vec i64 N), M >= N")
        }
    } else if (opstr == "v.extract") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let src_op = (if pairp(rem) { head(rem) } else { None });
        let k_op = (if (pairp(rem) && pairp(tail(rem))) { nth(1, rem) } else { None });
        let sty = xa_air_v_op_type(src_op, valtbl);
        let k = if ((!k_op.is_none()) && al_eq(xa_air_v_op_tag(k_op), sym("imm-i"))) {
            xa_air_v_op_arg1(k_op)
        } else {
            -1
        };
        let e0 = if (al_truthy(&(has_ty)) &&
                (ndsts == 1) &&
                (!d0ty.is_none()) &&
                al_truthy(&(xa_air_type_eq_p(d0ty, mty)))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.extract needs one dst of its imm-type")
        };
        let e1 = if (pairp(rem) && pairp(tail(rem)) && tail(tail(rem)).is_none() && (k >= 0)) {
            e0
        } else {
            xa_air_v_push_err(e0, fn_name, blk_name, src, "v.extract expects a vector and an immediate index")
        };
        if (!al_truthy(&(xa_air_v_vec_type_p(sty)))) {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "v.extract arg must be vec")
        } else if al_truthy(&(xa_air_v_vec_type_p(d0ty))) {
            if ((nth(1, d0ty) == nth(1, sty)) &&
                (al_wrap((nth(2, d0ty) * al_wrap((k + 1)))) <= nth(2, sty)) &&
                al_truthy(&(xa_air_v_extract_part_bytes_ok_p(d0ty)))) {
                e1
            } else {
                xa_air_v_push_err(e1, fn_name, blk_name, src, "v.extract sub-vector out of range, element mismatch, or not 4, 8 or 16 bytes")
            }
        } else if ((!d0ty.is_none()) && al_truthy(&(xa_air_type_eq_p(d0ty, nth(1, sty)))) && (k < nth(2, sty))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "v.extract lane out of range or element mismatch")
        }
    } else if (opstr == "v.zeroupper") {
        if ((ndsts == 0) && args.is_none()) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.zeroupper takes no operands and no dsts")
        }
    } else if (opstr == "v.movemask") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let src_op = (if pairp(rem) { head(rem) } else { None });
        let sty = xa_air_v_op_type(src_op, valtbl);
        let e0 = if (pairp(rem) && tail(rem).is_none()) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.movemask expects exactly 1 vector operand")
        };
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "i64")))) {
            e0
        } else {
            xa_air_v_push_err(e0, fn_name, blk_name, src, "v.movemask must produce i64 dst")
        };
        let e2 = if (mty.is_none() || sty.is_none() || al_truthy(&(xa_air_type_eq_p(sty, mty)))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "v.movemask arg mismatches imm-type")
        };
        if al_truthy(&(xa_air_v_vec_type_p(sty))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "v.movemask arg must be vec")
        }
    } else if (opstr == "v.reduce") {
        let has_rop = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")));
        let rop = (if al_truthy(&(has_rop)) { string_downcase(xa_air_v_op_arg1(head(args))) } else { "add" });
        let rem0 = (if al_truthy(&(has_rop)) { tail(args) } else { args });
        let has_ty = (pairp(rem0) && al_eq(xa_air_v_op_tag(head(rem0)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(rem0)) } else { None });
        let rem = (if al_truthy(&(has_ty)) { tail(rem0) } else { rem0 });
        let src_op = (if pairp(rem) { head(rem) } else { None });
        let sty = xa_air_v_op_type(src_op, valtbl);
        let e0 = if (pairp(rem) && tail(rem).is_none()) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "v.reduce expects exactly 1 vector operand")
        };
        let e1 = if (mty.is_none() || sty.is_none() || al_truthy(&(xa_air_type_eq_p(sty, mty)))) {
            e0
        } else {
            xa_air_v_push_err(e0, fn_name, blk_name, src, "v.reduce arg mismatches imm-type")
        };
        let ety = (if al_truthy(&(xa_air_v_vec_type_p(sty))) { nth(1, sty) } else { None });
        let rop_ok = (if ((rop == "add") || (rop == "mul") || (rop == "min") || (rop == "max")) { true } else { (if ((rop == "and") || (rop == "or") || (rop == "xor")) { (!al_truthy(&(xa_air_v_float_type_p(ety)))) } else { None }) });
        let e2 = if (ety.is_none() || al_truthy(&(rop_ok))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4("v.reduce invalid reduction op ", rop, " for element type ", ety.to_string()))
        };
        if ((ndsts == 1) &&
            al_truthy(&(xa_air_v_vec_type_p(sty))) &&
            al_truthy(&(xa_air_type_eq_p(d0ty, ety)))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "v.reduce dst must match vec element type")
        }
    } else if (opstr == "l.clo.self") {
        if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.clo.self must produce 1 val dst")
        }
    } else if (opstr == "l.ptr.to.i64") {
        let pty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "i64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.ptr.to.i64 must produce 1 i64 dst")
        };
        if ((!pty.is_none()) && al_truthy(&(xa_air_v_type_is_p(pty, "ptr")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.ptr.to.i64 arg0 must have type ptr")
        }
    } else if (opstr == "l.i64.to.ptr") {
        let ity = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "ptr")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.i64.to.ptr must produce 1 ptr dst")
        };
        if ((!ity.is_none()) && al_truthy(&(xa_air_v_type_is_p(ity, "i64")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.i64.to.ptr arg0 must have type i64")
        }
    } else if (opstr == "l.ptr.add") {
        let pty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let ity = (if (pairp(args) && pairp(tail(args))) { xa_air_v_op_type(nth(1, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "ptr")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.ptr.add must produce 1 ptr dst")
        };
        let e2 = if ((!pty.is_none()) && al_truthy(&(xa_air_v_type_is_p(pty, "ptr")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.ptr.add arg0 must have type ptr")
        };
        if ((!ity.is_none()) && al_truthy(&(xa_air_v_type_is_p(ity, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.ptr.add arg1 must have type i64")
        }
    } else if (opstr == "l.val.from.i64") {
        let wty = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "val")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.val.from.i64 must produce 1 val dst")
        };
        if ((!wty.is_none()) && al_truthy(&(xa_air_v_type_is_p(wty, "i64")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.val.from.i64 arg0 must have type i64")
        }
    } else if ((opstr == "l.hp.get") || (opstr == "l.hl.get") || (opstr == "l.fp.get")) {
        if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "i64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " must produce 1 i64 dst"))
        }
    } else if ((opstr == "l.hp.set") || (opstr == "l.hl.set")) {
        let ity = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " cannot have dsts"))
        };
        if ((!ity.is_none()) && al_truthy(&(xa_air_v_type_is_p(ity, "i64")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " arg0 must have type i64"))
        }
    } else if (opstr == "l.sym.addr") {
        let a0 = (if pairp(args) { nth(0, args) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "i64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.sym.addr must produce 1 i64 dst")
        };
        if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.sym.addr arg0 must be (sym LABEL)")
        }
    } else if (opstr == "l.alloca") {
        let a0 = (if pairp(args) { nth(0, args) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "ptr")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.alloca must produce 1 ptr dst")
        };
        if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) {
            let n = xa_air_v_op_arg1(a0);
            if (numberp(n) && (!f64p(n)) && (n >= 1) && (n <= 65536)) {
                e1
            } else {
                xa_air_v_push_err(e1, fn_name, blk_name, src, concat("l.alloca size must be in 1..65536, got ", n.to_string()))
            }
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.alloca arg0 must be (i N) in 1..65536")
        }
    } else if (opstr == "l.icache.flush") {
        let t0 = (if pairp(args) { xa_air_v_op_type(nth(0, args), valtbl) } else { None });
        let t1 = (if (pairp(args) && pairp(tail(args))) { xa_air_v_op_type(nth(1, args), valtbl) } else { None });
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.icache.flush cannot have dsts")
        };
        let e2 = if ((!t0.is_none()) && al_truthy(&(xa_air_v_type_is_p(t0, "i64")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.icache.flush arg0 must have type i64")
        };
        if ((!t1.is_none()) && al_truthy(&(xa_air_v_type_is_p(t1, "i64")))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.icache.flush arg1 must have type i64")
        }
    } else if (opstr == "l.sys") {
        let a0 = (if pairp(args) { nth(0, args) } else { None });
        let e1 = if ((ndsts == 1) && al_truthy(&(xa_air_v_type_is_p(d0ty, "i64")))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.sys must produce 1 i64 dst")
        };
        let e2 = (if (!(al_eq(xa_air_v_op_tag(a0), sym("imm-sym")))) { xa_air_v_push_err(e1, fn_name, blk_name, src, "l.sys arg0 must be syscall symbol") } else { (if (!al_truthy(&(xa_air_v_known_sys_p(xa_air_v_op_arg1(a0).to_string())))) { xa_air_v_push_err(e1, fn_name, blk_name, src, concat("Unknown syscall name in l.sys: ", xa_air_v_op_arg1(a0).to_string())) } else { e1 }) });
        if pairp(args) {
            xa_air_v_check_all_args_i64_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, e2)
        } else {
            e2
        }
    } else if (opstr == "l.memcpy") {
        let dst_op = (if pairp(args) { nth(0, args) } else { None });
        let src_op = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
        let dty = xa_air_v_op_type(dst_op, valtbl);
        let sty = xa_air_v_op_type(src_op, valtbl);
        let nty = if (pairp(args) && pairp(tail(tail(args)))) {
            xa_air_v_op_type(nth(2, args), valtbl)
        } else {
            None
        };
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.memcpy cannot have dsts")
        };
        let e2 = if ((!dty.is_none()) && al_truthy(&(xa_air_v_type_is_p(dty, "ptr")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.memcpy dst must be ptr")
        };
        let e2b = if al_truthy(&(xa_air_v_op_immutable_p(dst_op, valtbl, blocks))) {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.memcpy dst cannot be immutable or constant")
        } else {
            e2
        };
        let e3 = if ((!sty.is_none()) && al_truthy(&(xa_air_v_type_is_p(sty, "ptr")))) {
            e2b
        } else {
            xa_air_v_push_err(e2b, fn_name, blk_name, src, "l.memcpy src must be ptr")
        };
        if ((!nty.is_none()) && al_truthy(&(xa_air_v_type_is_p(nty, "i64")))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "l.memcpy size must be i64")
        }
    } else if (opstr == "l.memset") {
        let dst_op = (if pairp(args) { nth(0, args) } else { None });
        let dty = xa_air_v_op_type(dst_op, valtbl);
        let bty = (if (pairp(args) && pairp(tail(args))) { xa_air_v_op_type(nth(1, args), valtbl) } else { None });
        let nty = if (pairp(args) && pairp(tail(tail(args)))) {
            xa_air_v_op_type(nth(2, args), valtbl)
        } else {
            None
        };
        let e1 = if (ndsts == 0) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "l.memset cannot have dsts")
        };
        let e2 = if ((!dty.is_none()) && al_truthy(&(xa_air_v_type_is_p(dty, "ptr")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, "l.memset dst must be ptr")
        };
        let e2b = if al_truthy(&(xa_air_v_op_immutable_p(dst_op, valtbl, blocks))) {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.memset dst cannot be immutable or constant")
        } else {
            e2
        };
        let e3 = if ((!bty.is_none()) &&
                (al_truthy(&(xa_air_v_type_is_p(bty, "i64"))) || al_truthy(&(xa_air_v_type_is_p(bty, "i8"))))) {
            e2b
        } else {
            xa_air_v_push_err(e2b, fn_name, blk_name, src, "l.memset byte must be i64 or i8")
        };
        if ((!nty.is_none()) && al_truthy(&(xa_air_v_type_is_p(nty, "i64")))) {
            e3
        } else {
            xa_air_v_push_err(e3, fn_name, blk_name, src, "l.memset size must be i64")
        }
    } else if al_truthy(&(xa_air_v_any_call_op_p(opstr))) {
        if ((opstr == "call.ext") || (opstr == "call.ext.raw")) {
            xa_air_v_check_inst_types_call_ext_hook(opstr, args, dsts, valtbl, fn_name, blk_name, src, errs)
        } else {
            let mvc = xa_air_v_count_mv_dsts(dsts, 0, 0);
            let e0 = xa_air_v_check_mv_counts(head(mvc), tail(mvc), concat(opstr, " result"), fn_name, blk_name, src, errs);
            let xargs = (if (opstr == "call.rt") { if ((xa_air_v_callee_name(args) == "rt_b_funcall") && pairp(args) && pairp(tail(args))) {
                tail(tail(args))
            } else {
                None
            } } else { (if pairp(args) { tail(args) } else { None }) });
            let exqw = (if xargs.is_none() { 0 } else { xa_air_v_extra_qwords_ops(xargs, valtbl, 0, 0, 0) });
            let e1 = xa_air_v_check_extra_args(exqw, opstr, fn_name, blk_name, src, e0);
            if ((opstr == "call") || (opstr == "call.u")) {
                let cname = xa_air_v_callee_name(args);
                let callee = (if cname.is_none() { None } else { xa_sb_get_val(cname, fn_map) });
                if callee.is_none() {
                    e1
                } else {
                    let e2 = xa_air_v_check_call_sig_args(tail(args), xa_air_fn_params(callee), 0, cname, valtbl, fn_name, blk_name, src, opstr, e1);
                    xa_air_v_check_call_sig_rets(dsts, xa_air_fn_rets(callee), 0, cname, fn_name, blk_name, src, opstr, e2)
                }
            } else {
                e1
            }
        }
    } else {
        errs
    }
}

/// Validate that every argument of call.ext/call.ext.raw is a raw machine scalar (never val), and variadic tail args are promoted (i64/ptr/f64).
pub fn xa_air_v_check_ext_args(cargs: Val, idx: Val, nfixed: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    if cargs.is_none() {
        errs
    } else {
        let a = head(cargs);
        let aty = xa_air_v_op_type(a, valtbl);
        let raw_ok = if (!aty.is_none()) {
            al_or(
                xa_air_v_type_is_p(aty, "i64"),
                || al_or(
                    xa_air_v_type_is_p(aty, "ptr"),
                    || al_or(xa_air_v_type_is_p(aty, "f64"), || xa_air_v_type_is_p(aty, "f32"))
                )
            )
        } else {
            None
        };
        let e1 = if al_truthy(&(raw_ok)) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " arg must be raw i64/ptr/f64/f32 (never val)"))
        };
        let e2 = if ((nfixed > 0) &&
                (idx >= nfixed) &&
                (!aty.is_none()) &&
                al_truthy(&(xa_air_v_type_is_p(aty, "f32")))) {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " variadic arg must be promoted (i64/ptr/f64, not f32)"))
        } else {
            e1
        };
        xa_air_v_check_ext_args(tail(cargs), al_wrap((idx + 1)), nfixed, valtbl, fn_name, blk_name, src, opstr, e2)
    }
}

/// Validate call.ext / call.ext.raw metadata (sym name, non-negative i nfixed), raw args, and optional single raw return.
pub fn xa_air_v_check_ext_call(args: Val, dsts: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val) -> Val {
    let a0 = (if pairp(args) { head(args) } else { None });
    let a1 = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
    let e0 = if ((!a0.is_none()) && al_eq(xa_air_v_op_tag(a0), sym("imm-sym"))) {
        errs
    } else {
        xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " arg0 must be (sym C_NAME)"))
    };
    let nf_ok = (
        (!a1.is_none()) &&
        (
            al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
            (numberp(xa_air_v_op_arg1(a1)) && (xa_air_v_op_arg1(a1) >= 0))
        )
    );
    let nfixed = (if al_truthy(&(nf_ok)) { xa_air_v_op_arg1(a1) } else { 0 });
    let e1 = if al_truthy(&(nf_ok)) {
        e0
    } else {
        xa_air_v_push_err(e0, fn_name, blk_name, src, concat(opstr, " arg1 must be non-negative (i nfixed)"))
    };
    let e2 = (if (pairp(dsts) && pairp(tail(dsts))) { xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " supports at most 1 return value")) } else { (if pairp(dsts) { {
        let rty = xa_air_v_dst_type(head(dsts));
        if (al_truthy(&(xa_air_v_type_is_p(rty, "i64"))) ||
            al_truthy(&(xa_air_v_type_is_p(rty, "ptr"))) ||
            al_truthy(&(xa_air_v_type_is_p(rty, "f64"))) ||
            al_truthy(&(xa_air_v_type_is_p(rty, "f32")))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " return must be raw i64/ptr/f64/f32 (never val)"))
        }
    } } else { e1 }) });
    let cargs = (if (pairp(args) && pairp(tail(args))) { tail(tail(args)) } else { None });
    xa_air_v_check_ext_args(cargs, 0, nfixed, valtbl, fn_name, blk_name, src, opstr, e2)
}

/// Verifies instruction operand/result types across arithmetic, memory, control, and call operations.
pub fn xa_air_v_check_inst_types_call_ext_hook(opstr: Val, args: Val, dsts: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if ((opstr == "call.ext") || (opstr == "call.ext.raw")) {
        xa_air_v_check_ext_call(args, dsts, valtbl, fn_name, blk_name, src, opstr, errs)
    } else {
        errs
    }
}

/// Verifies ret operand count and types against the function's return signature (honoring var-results).
pub fn xa_air_v_check_ret_types(targs: Val, rets: Val, var_results: Val, idx: Val, fn_name: Val, blk_name: Val, src: Val, valtbl: Val, errs: Val) -> Val {
    if (targs.is_none() && (al_truthy(&(var_results)) || rets.is_none())) {
        errs
    } else if (targs.is_none() || rets.is_none()) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, "Return operand count does not match function signature")
    } else {
        let aty = xa_air_v_op_type(head(targs), valtbl);
        let rty = head(rets);
        let e1 = if (aty.is_none() ||
                rty.is_none() ||
                (!al_truthy(&(xa_air_type_valid_p(rty)))) ||
                al_truthy(&(xa_air_type_eq_p(aty, rty)))) {
            if (aty.is_none() && (!(al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))) {
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Invalid ret operand #", idx.to_string(), " for expected type ", format_sexp(rty)))
            } else {
                errs
            }
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                "Return type mismatch at #",
                idx.to_string(),
                ": expected ",
                xa_cat3(format_sexp(rty), ", got ", format_sexp(aty))
            ))
        };
        xa_air_v_check_ret_types(tail(targs), tail(rets), var_results, al_wrap((idx + 1)), fn_name, blk_name, src, valtbl, e1)
    }
}

/// Verifies that a trap terminator supplies a recognized AIR runtime trap kind.
pub fn xa_air_v_check_trap_term(targs: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if targs.is_none() {
        xa_air_v_push_err(errs, fn_name, blk_name, src, "trap terminator missing kind operand")
    } else {
        let a0 = head(targs);
        let tag = xa_air_v_op_tag(a0);
        let k = (if (al_eq(tag, sym("imm-kind")) || al_eq(tag, sym("imm-sym")) || al_eq(tag, sym("imm-str"))) { xa_air_v_op_arg1(a0) } else { (if (stringp(a0) || symbolp(a0)) { a0.to_string() } else { None }) });
        if (k.is_none() || xa_air_trap_valid_p(k).is_none()) {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Invalid trap kind ", format_sexp(a0)))
        } else {
            errs
        }
    }
}

/// Verifies that a switch terminator has unique arm keys and ends with a default blk-ref.
pub fn xa_air_v_check_switch_arms(rest: Val, seen_keys: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if rest.is_none() {
        xa_air_v_push_err(errs, fn_name, blk_name, src, "switch missing default blk-ref")
    } else if tail(rest).is_none() {
        if al_eq(xa_air_v_op_tag(head(rest)), sym("blk-ref")) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "switch final arg must be default blk-ref")
        }
    } else {
        let a = head(rest);
        if (!(al_eq(xa_air_v_op_tag(a), sym("sw-arm")))) {
            xa_air_v_push_err(errs, fn_name, blk_name, src, "switch arm must be sw-arm")
        } else {
            let k = xa_air_v_op_arg1(a);
            if al_truthy(&(xa_sb_has_p(k, seen_keys))) {
                xa_air_v_check_switch_arms(tail(rest), seen_keys, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Duplicate switch arm key ", format_sexp(k))))
            } else {
                xa_air_v_check_switch_arms(tail(rest), xa_sb_put(k, true, seen_keys), fn_name, blk_name, src, errs)
            }
        }
    }
}

/// Computes a feature bitmask (ptr, young, unique) over a parameter list to gate optional verifier passes.
pub fn xa_air_v_params_feat_mask(params: Val, valtbl: Val, mask: Val) -> Val {
    if params.is_none() {
        mask
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p);
        let facts = xa_air_v_param_facts(p);
        let vty = xa_air_v_val_type(nm, valtbl);
        let vfacts = xa_air_v_val_facts(nm, valtbl);
        let b2 = if (al_truthy(&(xa_air_v_type_is_p(ty, "ptr"))) || al_truthy(&(xa_air_v_type_is_p(vty, "ptr")))) {
            2
        } else {
            0
        };
        let b4 = if (al_truthy(&(xa_air_v_has_fact_p(facts, "young"))) ||
                al_truthy(&(xa_air_v_has_fact_p(vfacts, "young")))) {
            4
        } else {
            0
        };
        let b16 = if (al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))) ||
                al_truthy(&(xa_air_v_has_fact_p(vfacts, "unique")))) {
            16
        } else {
            0
        };
        xa_air_v_params_feat_mask(tail(params), valtbl, (mask | ((b2 | b4) | b16)))
    }
}

/// Validates block parameters for SSA uniqueness, valid types/facts, valtbl consistency, and entry unique bans.
pub fn xa_air_v_reg_check_blk_params(params: Val, b: Val, valtbl: Val, seen_defs: Val, fmask: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if params.is_none() {
        vec![seen_defs, errs, fmask]
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p);
        let facts = xa_air_v_param_facts(p);
        let e0 = if (!(al_truthy(&(xa_sb_has_p(nm, seen_defs))))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, None, concat("Duplicate SSA definition of ", nm.to_string()))
        };
        let ns = if (!(al_truthy(&(xa_sb_has_p(nm, seen_defs))))) {
            xa_sb_put(nm, vec![ty, b, -1], seen_defs)
        } else {
            seen_defs
        };
        let e1 = if al_truthy(&(xa_air_type_valid_p(ty))) {
            e0
        } else {
            xa_air_v_push_err(e0, fn_name, blk_name, None, xa_cat4("Invalid block param type on ", nm.to_string(), ": ", format_sexp(ty)))
        };
        let e2 = xa_air_v_check_facts_list(facts, fn_name, blk_name, None, concat("block param ", nm.to_string()), e1);
        let ve = xa_air_v_val_entry(nm, valtbl);
        let e2u = if ((b == 0) &&
                (al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))) ||
                    ((!ve.is_none()) && al_truthy(&(xa_air_v_has_fact_p(nth(2, ve), "unique")))))) {
            xa_air_v_push_err(e2, fn_name, blk_name, None, concat("Entry block param ", concat(nm.to_string(), " cannot carry imported unique fact")))
        } else {
            e2
        };
        let e3 = (if ve.is_none() { xa_air_v_push_err(e2u, fn_name, blk_name, None, concat("Block param missing from valtbl: ", nm.to_string())) } else { (if (((!al_truthy(&(xa_air_type_valid_p(ty)))) ||
                (!(al_truthy(&(xa_air_type_valid_p(nth(1, ve)))))) ||
                al_truthy(&(xa_air_type_eq_p(ty, nth(1, ve))))) &&
            (nth(3, ve) == b) &&
            ((nth(4, ve) < 0) || ((nth(5, ve)).to_string() == "param"))) { e2u } else { xa_air_v_push_err(e2u, fn_name, blk_name, None, concat("valtbl metadata mismatch for block param ", nm.to_string())) }) });
        let b2 = if (al_truthy(&(xa_air_v_type_is_p(ty, "ptr"))) ||
                ((!ve.is_none()) && al_truthy(&(xa_air_v_type_is_p(nth(1, ve), "ptr"))))) {
            2
        } else {
            0
        };
        let b4 = if (al_truthy(&(xa_air_v_has_fact_p(facts, "young"))) ||
                ((!ve.is_none()) && al_truthy(&(xa_air_v_has_fact_p(nth(2, ve), "young"))))) {
            4
        } else {
            0
        };
        let b16 = if (al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))) ||
                ((!ve.is_none()) && al_truthy(&(xa_air_v_has_fact_p(nth(2, ve), "unique"))))) {
            16
        } else {
            0
        };
        let nmask = (fmask | ((b2 | b4) | b16));
        xa_air_v_reg_check_blk_params(tail(params), b, valtbl, ns, nmask, fn_name, blk_name, e3)
    }
}

/// Validates instruction destinations for SSA uniqueness, valid types, valtbl consistency, and feature flags.
pub fn xa_air_v_reg_check_dsts(dsts: Val, b: Val, i: Val, valtbl: Val, seen_defs: Val, fmask: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if dsts.is_none() {
        vec![seen_defs, errs, fmask]
    } else {
        let d = head(dsts);
        let nm = xa_air_v_dst_name(d);
        let ty = xa_air_v_dst_type(d);
        let e0 = if (!(al_truthy(&(xa_sb_has_p(nm, seen_defs))))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Duplicate SSA definition of ", nm.to_string()))
        };
        let ns = if (!(al_truthy(&(xa_sb_has_p(nm, seen_defs))))) {
            xa_sb_put(nm, vec![ty, b, i], seen_defs)
        } else {
            seen_defs
        };
        let e1 = if al_truthy(&(xa_air_type_valid_p(ty))) {
            e0
        } else {
            xa_air_v_push_err(e0, fn_name, blk_name, src, xa_cat4("Invalid dst type on ", nm.to_string(), ": ", format_sexp(ty)))
        };
        let ve = xa_air_v_val_entry(nm, valtbl);
        let e2 = (if ve.is_none() { xa_air_v_push_err(e1, fn_name, blk_name, src, concat("Dst variable missing from valtbl: ", nm.to_string())) } else { (if (((!al_truthy(&(xa_air_type_valid_p(ty)))) ||
                (!(al_truthy(&(xa_air_type_valid_p(nth(1, ve)))))) ||
                al_truthy(&(xa_air_type_eq_p(ty, nth(1, ve))))) &&
            (nth(3, ve) == b) &&
            (nth(4, ve) == i)) { e1 } else { xa_air_v_push_err(e1, fn_name, blk_name, src, concat("valtbl metadata mismatch for dst ", nm.to_string())) }) });
        let b2 = if (al_truthy(&(xa_air_v_type_is_p(ty, "ptr"))) ||
                ((!ve.is_none()) && al_truthy(&(xa_air_v_type_is_p(nth(1, ve), "ptr"))))) {
            2
        } else {
            0
        };
        let b4 = if ((!ve.is_none()) && al_truthy(&(xa_air_v_has_fact_p(nth(2, ve), "young")))) {
            4
        } else {
            0
        };
        let b16 = if ((!ve.is_none()) && al_truthy(&(xa_air_v_has_fact_p(nth(2, ve), "unique")))) {
            16
        } else {
            0
        };
        let nmask = (fmask | ((b2 | b4) | b16));
        xa_air_v_reg_check_dsts(tail(dsts), b, i, valtbl, ns, nmask, fn_name, blk_name, src, e2)
    }
}

/// Rejects unique facts attached to destinations of h.const, h.refine, or imm-data operations.
pub fn xa_air_v_check_unique_const_dsts(dsts: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if dsts.is_none() {
        errs
    } else {
        let nm = xa_air_v_dst_name(head(dsts));
        let facts = xa_air_v_val_facts(nm, valtbl);
        if al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))) {
            xa_air_v_check_unique_const_dsts(tail(dsts), valtbl, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Illegal unique fact on constant/refined value ", nm.to_string())))
        } else {
            xa_air_v_check_unique_const_dsts(tail(dsts), valtbl, fn_name, blk_name, src, errs)
        }
    }
}

/// Rejects unique facts attached to destinations of non-allocating instructions.
pub fn xa_air_v_check_unique_nonalloc_dsts(dsts: Val, opstr: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if dsts.is_none() {
        errs
    } else {
        let nm = xa_air_v_dst_name(head(dsts));
        let facts = xa_air_v_val_facts(nm, valtbl);
        if al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))) {
            xa_air_v_check_unique_nonalloc_dsts(tail(dsts), opstr, valtbl, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Illegal unique fact on non-allocating op ", opstr, " value ", nm.to_string())))
        } else {
            xa_air_v_check_unique_nonalloc_dsts(tail(dsts), opstr, valtbl, fn_name, blk_name, src, errs)
        }
    }
}

/// Walks a block's instructions checking op validity, arity, prefix pinning, unique, TC, offsets, atomics, and typing.
pub fn xa_air_v_check_insts_struct(insts: Val, i: Val, n: Val, b: Val, seen_non_refine: Val, blocks: Val, blkidx: Val, valtbl: Val, data_map: Val, fn_map: Val, seen_defs: Val, fmask: Val, fn_name: Val, blk_name: Val, priv_p: Val, errs: Val) -> Val {
    if (i >= n) {
        vec![seen_defs, errs, fmask]
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        let opstr = op.to_string();
        let args = xa_air_inst_args(inst);
        let dsts = xa_air_inst_dsts(inst);
        let facts = xa_air_inst_facts(inst);
        let attrs = xa_air_inst_attrs(inst);
        let src = xa_air_inst_src(inst);
        let info = xa_air_op_info(op);
        let nargs = xa_list_len(args);
        let e1 = if info.is_none() {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Unknown instruction op ", opstr))
        } else {
            {
                let catstr = (nth(1, info)).to_string();
                let min_a = nth(2, info);
                let max_a = nth(3, info);
                let ea = if (catstr == "op") {
                    errs
                } else {
                    xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Expected op category \"op\" for ", opstr, ", got ", catstr))
                };
                let eb = if ((nargs >= min_a) && (max_a.is_none() || (max_a < 0) || (nargs <= max_a))) {
                    ea
                } else {
                    xa_air_v_push_err(ea, fn_name, blk_name, src, xa_cat5(
                        "Arg count mismatch for ",
                        opstr,
                        ": got ",
                        nargs.to_string(),
                        xa_cat5(", expected [", min_a.to_string(), "..", max_a.to_string(), "]")
                    ))
                };
                eb
            }
        };
        let flags = xa_air_v_op_flags(info);
        let is_refine = ((opstr == "h.refine") || (!((flags & 4) == 0)));
        let e2 = if (al_truthy(&(is_refine)) && al_truthy(&(seen_non_refine))) {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat("Pinned op ", opstr, " must appear only in the leading prefix of block"))
        } else {
            e1
        };
        let next_non_refine = (if al_truthy(&(is_refine)) { seen_non_refine } else { true });
        let dres = xa_air_v_reg_check_dsts(dsts, b, i, valtbl, seen_defs, fmask, fn_name, blk_name, src, e2);
        let ns = nth(0, dres);
        let e3 = nth(1, dres);
        let fmask1 = nth(2, dres);
        let is_catch_ent = ((!((flags & 128) == 0)) || (opstr == "h.catch.enter"));
        let b32 = (if al_truthy(&(is_catch_ent)) { 32 } else { 0 });
        let b64 = (if ((!((flags & 256) == 0)) || (opstr == "h.catch.exit")) { 64 } else { 0 });
        let b1 = if ((!((flags & 96) == 0)) || (opstr == "h.arena.enter") || (opstr == "h.arena.exit")) {
            1
        } else {
            0
        };
        let is_ptr_op = (
            (opstr == "l.alloc") ||
            ((opstr == "l.alloc.fill") || ((opstr == "l.addr") || (opstr == "l.tag")))
        );
        let b2 = (if al_truthy(&(is_ptr_op)) { 2 } else { 0 });
        let b4 = if (al_truthy(&(is_ptr_op)) ||
                al_truthy(&(xa_air_v_wb_op_p(opstr))) ||
                al_truthy(&(xa_air_v_has_fact_p(facts, "young"))) ||
                ((opstr == "h.refine") && al_truthy(&(xa_air_v_args_have_young_fact_p(args))))) {
            4
        } else {
            0
        };
        let b8 = (if al_truthy(&(xa_air_v_consuming_op_p(opstr, flags, attrs))) { 8 } else { 0 });
        let unique_fact_p = xa_air_v_has_fact_p(facts, "unique");
        let b16 = (if al_truthy(&(unique_fact_p)) { 16 } else { 0 });
        let nmask = (fmask1 | ((b1 | b2) | ((b4 | b8) | (b16 | (b32 | b64)))));
        let e4a = if facts.is_none() {
            e3
        } else {
            xa_air_v_check_facts_list(facts, fn_name, blk_name, src, concat("inst ", opstr), e3)
        };
        let e4 = if (xa_air_v_get_attr(attrs, "ret-guard")).is_none() {
            e4a
        } else {
            xa_air_v_push_err(e4a, fn_name, blk_name, src, concat("ret-guard attribute is only valid on tailcall terminators, not ", opstr))
        };
        let e5 = xa_air_v_check_op_list(args, blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, is_catch_ent, e4);
        let e6 = (if ((opstr == "h.const") ||
            (opstr == "h.refine") ||
            (al_truthy(&(xa_air_v_has_imm_data_arg_p(args))) &&
                ((opstr == "l.addr") || (opstr == "l.tag") || (opstr == "l.copy")))) { {
            let ea = xa_air_v_check_unique_const_dsts(dsts, valtbl, fn_name, blk_name, src, e5);
            if al_truthy(&(unique_fact_p)) {
                xa_air_v_push_err(ea, fn_name, blk_name, src, concat("Illegal unique fact on ", opstr))
            } else {
                ea
            }
        } } else { (if (!(al_truthy(&(xa_air_v_unique_alloc_inst_p(opstr, args, attrs))))) { {
            let ea = xa_air_v_check_unique_nonalloc_dsts(dsts, opstr, valtbl, fn_name, blk_name, src, e5);
            if al_truthy(&(unique_fact_p)) {
                xa_air_v_push_err(ea, fn_name, blk_name, src, concat("Illegal unique fact on non-allocating op ", opstr))
            } else {
                ea
            }
        } } else { e5 }) });
        let __th_1 = if al_truthy(&(is_catch_ent)) {
            if ((nargs == 1) && al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref"))) {
                e6
            } else {
                xa_air_v_push_err(e6, fn_name, blk_name, src, "h.catch.enter requires exactly 1 (blk HANDLER) argument")
            }
        } else {
            e6
        };
        let __th_2 = xa_air_v_check_tc_op(opstr, args, dsts, valtbl, priv_p, fn_name, blk_name, src, __th_1);
        let __th_3 = xa_air_v_check_ptr_mem(opstr, args, dsts, valtbl, priv_p, fn_name, blk_name, src, __th_2);
        let __th_4 = xa_air_v_check_const_offset(opstr, args, valtbl, blocks, fn_name, blk_name, src, __th_3);
        let __th_5 = xa_air_v_check_atomic(opstr, flags, args, attrs, valtbl, blocks, fn_name, blk_name, src, __th_4);
        let __th_6 = xa_air_v_check_inst_typing(inst, valtbl, blocks, data_map, fn_map, priv_p, fn_name, blk_name, __th_5);
        xa_air_v_check_insts_struct(insts, al_wrap((i + 1)), n, b, next_non_refine, blocks, blkidx, valtbl, data_map, fn_map, ns, nmask, fn_name, blk_name, priv_p, __th_6)
    }
}

/// Returns true when every element of a return/parameter type list is tagged `val`.
pub fn xa_air_v_all_val_types_p(ts: Val) -> Val {
    if ts.is_none() {
        true
    } else if al_truthy(&(xa_air_v_type_is_p(head(ts), "val"))) {
        xa_air_v_all_val_types_p(tail(ts))
    } else {
        None
    }
}

/// Validates a tailcall `(attr ret-guard <kind>)` descriptor against the supported runtime guard codes.
pub fn xa_air_v_ret_guard_kind_valid_p(k: Val) -> Val {
    (
        stringp(k) &&
        (
            (k == "any") ||
            (
                (k == "fix") ||
                (
                    (k == "f64") ||
                    (
                        (k == "string") ||
                        (
                            (k == "symbol") ||
                            (
                                (k == "pair") ||
                                (
                                    (k == "list") ||
                                    (
                                        (k == "vec") ||
                                        (
                                            (k == "map") ||
                                            (
                                                (k == "closure") ||
                                                (
                                                    (k == "slice") ||
                                                    (
                                                        (k == "strbuf") ||
                                                        (
                                                            (k == "pid") ||
                                                            (
                                                                (k == "i64-vec") ||
                                                                (
                                                                    (k == "f64-vec") ||
                                                                    (
                                                                        (k == "f32-vec") ||
                                                                        (
                                                                            (k == "i32-vec") ||
                                                                            (
                                                                                (k == "u8-vec") ||
                                                                                (
                                                                                    (k == "number") ||
                                                                                    ((k == "bigint") || ((k == "future") || ((k == "raw-f64-struct") || (k == "raw-i64-struct"))))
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
}

/// Verifies that a `tailcall.rt` target with `(attr ret-guard ...)` returns tagged `val` results.
pub fn xa_air_v_rt_returns_val_p(cname: Val, fn_map: Val) -> Val {
    let callee = (if cname.is_none() { None } else { xa_sb_get_val(cname, fn_map) });
    if (!callee.is_none()) {
        xa_air_v_all_val_types_p(xa_air_fn_rets(callee))
    } else if (!stringp(cname)) {
        None
    } else if ((cname == "rt_call_clo") || (cname == "rt_call_clo_vec")) {
        true
    } else if ((cname.len() >= 5) &&
        ((&cname[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_b_")) {
        true
    } else {
        None
    }
}

/// Verifies a block's terminator opcode, arity, operands, ret/catch-ret ABI limits, br/switch/trap, and tailcall sigs.
pub fn xa_air_v_check_term_struct(term: Val, blocks: Val, blkidx: Val, valtbl: Val, data_map: Val, fn_map: Val, fn_rets: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if term.is_none() {
        xa_air_v_push_err(errs, fn_name, blk_name, None, "Block is missing a terminator")
    } else {
        let op = xa_air_term_op(term);
        let opstr = op.to_string();
        let args = xa_air_term_args(term);
        let src = xa_air_term_src(term);
        let info = xa_air_op_info(op);
        let nargs = xa_list_len(args);
        let e1 = if info.is_none() {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Unknown terminator op ", opstr))
        } else {
            {
                let catstr = (nth(1, info)).to_string();
                let min_a = nth(2, info);
                let max_a = nth(3, info);
                let ea = if (catstr == "term") {
                    errs
                } else {
                    xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Expected term category \"term\" for ", opstr, ", got ", catstr))
                };
                let eb = if ((nargs >= min_a) && (max_a.is_none() || (max_a < 0) || (nargs <= max_a))) {
                    ea
                } else {
                    xa_air_v_push_err(ea, fn_name, blk_name, src, xa_cat5(
                        "Terminator arg count mismatch for ",
                        opstr,
                        ": got ",
                        nargs.to_string(),
                        xa_cat5(", expected [", min_a.to_string(), "..", max_a.to_string(), "]")
                    ))
                };
                eb
            }
        };
        let e2a = xa_air_v_check_op_list(args, blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, e1);
        let e2 = if ((!al_truthy(&(xa_air_v_tailcall_op_p(opstr)))) &&
                (!(xa_air_v_get_attr(xa_air_term_attrs(term), "ret-guard")).is_none())) {
            xa_air_v_push_err(e2a, fn_name, blk_name, src, concat("ret-guard attribute is only valid on tailcall terminators, not ", opstr))
        } else {
            e2a
        };
        let e3 = (if (opstr == "ret") { {
            let mvc = xa_air_v_count_mv_ops(args, valtbl, 0, 0);
            let ea = xa_air_v_check_mv_counts(head(mvc), tail(mvc), "ret", fn_name, blk_name, src, e2);
            xa_air_v_check_ret_types(args, fn_rets, xa_air_v_has_attr_p(xa_air_fn_attrs(xa_sb_get_val(fn_name, fn_map)), "var-results"), 0, fn_name, blk_name, src, valtbl, ea)
        } } else { (if (opstr == "h.catch-ret") { {
            let mvc = xa_air_v_count_mv_ops(args, valtbl, 0, 0);
            let ea = xa_air_v_check_mv_counts(head(mvc), 0, "h.catch-ret", fn_name, blk_name, src, e2);
            if (tail(mvc) > 0) {
                xa_air_v_push_err(ea, fn_name, blk_name, src, "h.catch-ret does not support FP/SIMD operands")
            } else {
                ea
            }
        } } else { (if (opstr == "jump") { if ((nargs == 1) && al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref"))) {
            e2
        } else {
            xa_air_v_push_err(e2, fn_name, blk_name, src, "jump requires single blk-ref argument")
        } } else { (if (opstr == "br") { {
            let ea = if (nargs == 3) {
                {
                    let cty = xa_air_v_op_type(head(args), valtbl);
                    if ((!cty.is_none()) && al_truthy(&(xa_air_v_type_is_p(cty, "b1")))) {
                        e2
                    } else {
                        xa_air_v_push_err(e2, fn_name, blk_name, src, concat("br condition must have type b1, got ", format_sexp(cty)))
                    }
                }
            } else {
                e2
            };
            if ((nargs == 3) &&
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("blk-ref")) &&
                al_eq(xa_air_v_op_tag(nth(2, args)), sym("blk-ref"))) {
                ea
            } else {
                xa_air_v_push_err(ea, fn_name, blk_name, src, "br requires two blk-ref targets")
            }
        } } else { (if (opstr == "switch") { if pairp(args) {
            {
                let sty = xa_air_v_op_type(head(args), valtbl);
                let ea = if ((!sty.is_none()) &&
                        (al_truthy(&(xa_air_v_type_is_p(sty, "val"))) || al_truthy(&(xa_air_v_raw_int_type_p(sty))))) {
                    e2
                } else {
                    xa_air_v_push_err(e2, fn_name, blk_name, src, concat("switch scrutinee must be val or raw integer, got ", format_sexp(sty)))
                };
                xa_air_v_check_switch_arms(tail(args), HashMap::new(), fn_name, blk_name, src, ea)
            }
        } else {
            e2
        } } else { (if (opstr == "trap") { xa_air_v_check_trap_term(args, fn_name, blk_name, src, e2) } else { (if al_truthy(&(xa_air_v_tailcall_op_p(opstr))) { {
            let xargs = (if (opstr == "tailcall.rt") { if ((xa_air_v_callee_name(args) == "rt_b_funcall") && pairp(args) && pairp(tail(args))) {
                tail(tail(args))
            } else {
                None
            } } else { (if pairp(args) { tail(args) } else { None }) });
            let exqw = (if xargs.is_none() { 0 } else { xa_air_v_extra_qwords_ops(xargs, valtbl, 0, 0, 0) });
            let ea0 = xa_air_v_check_extra_args(exqw, opstr, fn_name, blk_name, src, e2);
            let rg_a = xa_air_v_get_attr(xa_air_term_attrs(term), "ret-guard");
            let ea = if rg_a.is_none() {
                ea0
            } else {
                {
                    let rk = tail(rg_a);
                    let cur_fn = xa_sb_get_val(fn_name, fn_map);
                    let vr_p = if cur_fn.is_none() {
                        None
                    } else {
                        xa_air_v_has_attr_p(xa_air_fn_attrs(cur_fn), "var-results")
                    };
                    if (!al_truthy(&(xa_air_v_ret_guard_kind_valid_p(rk)))) {
                        xa_air_v_push_err(ea0, fn_name, blk_name, src, concat("Invalid ret-guard kind on ", opstr))
                    } else if (al_truthy(&(vr_p)) ||
                        (!(pairp(fn_rets) &&
                            tail(fn_rets).is_none() &&
                            al_truthy(&(xa_air_v_type_is_p(head(fn_rets), "val")))))) {
                        xa_air_v_push_err(ea0, fn_name, blk_name, src, concat(opstr, " ret-guard requires single val return signature"))
                    } else {
                        ea0
                    }
                }
            };
            if ((opstr == "tailcall") || (opstr == "tailcall.u")) {
                let cname = xa_air_v_callee_name(args);
                let callee = (if cname.is_none() { None } else { xa_sb_get_val(cname, fn_map) });
                if callee.is_none() {
                    ea
                } else {
                    let eb = xa_air_v_check_call_sig_args(tail(args), xa_air_fn_params(callee), 0, cname, valtbl, fn_name, blk_name, src, opstr, ea);
                    if (!rg_a.is_none()) {
                        if al_truthy(&(xa_air_v_all_val_types_p(xa_air_fn_rets(callee)))) {
                            eb
                        } else {
                            xa_air_v_push_err(eb, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " ret-guard callee must return val results"))
                        }
                    } else {
                        let cre_ts = xa_air_fn_rets(callee);
                        if (al_truthy(&(xa_air_v_all_val_types_p(cre_ts))) &&
                            al_truthy(&(xa_air_v_all_val_types_p(fn_rets))) &&
                            (xa_list_len(cre_ts) <= xa_list_len(fn_rets))) {
                            eb
                        } else {
                            xa_air_v_check_type_lists_match(cre_ts, fn_rets, 0, cname, fn_name, blk_name, src, opstr, eb)
                        }
                    }
                }
            } else if ((opstr == "tailcall.rt") && (!rg_a.is_none())) {
                let cname = xa_air_v_callee_name(args);
                if al_truthy(&(xa_air_v_rt_returns_val_p(cname, fn_map))) {
                    ea
                } else {
                    xa_air_v_push_err(ea, fn_name, blk_name, src, concat("tailcall.rt ret-guard target must return tagged val: ", cname.to_string()))
                }
            } else {
                ea
            }
        } } else { e2 }) }) }) }) }) }) });
        e3
    }
}

/// Iterates over all basic blocks to verify blkidx consistency, block params, instructions, and terminators.
pub fn xa_air_v_check_blks_struct(blocks: Val, b: Val, nb: Val, blkidx: Val, valtbl: Val, data_map: Val, fn_map: Val, fn_rets: Val, seen_defs: Val, fmask: Val, fn_name: Val, priv_p: Val, errs: Val) -> Val {
    if (b >= nb) {
        vec![seen_defs, errs, fmask]
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let bid0 = xa_sb_get_val(bname, blkidx);
        let e1 = if (bid0.is_none() || (!(bid0 == b))) {
            xa_air_v_push_err(errs, fn_name, bname, None, "Block index mismatch in blkidx")
        } else {
            errs
        };
        let pres = xa_air_v_reg_check_blk_params(xa_air_blk_params(blk), b, valtbl, seen_defs, fmask, fn_name, bname, e1);
        let ns1 = nth(0, pres);
        let e2 = nth(1, pres);
        let fm1 = nth(2, pres);
        let ires = xa_air_v_check_insts_struct(insts, 0, xa_air_v_ninsts(insts), b, None, blocks, blkidx, valtbl, data_map, fn_map, ns1, fm1, fn_name, bname, priv_p, e2);
        let ns2 = nth(0, ires);
        let fm2 = nth(2, ires);
        let __th_1 = ires;
        let __th_2 = nth(1, __th_1);
        let __th_3 = xa_air_v_check_term_struct(xa_air_blk_term(blk), blocks, blkidx, valtbl, data_map, fn_map, fn_rets, fn_name, bname, __th_2);
        xa_air_v_check_blks_struct(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, data_map, fn_map, fn_rets, ns2, fm2, fn_name, priv_p, __th_3)
    }
}

/// Extracts outgoing CFG edges (target-bid arg-ops nil) from a terminator's blk-ref and sw-arm arguments.
pub fn xa_air_v_term_edges_loop(args: Val, blkidx: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let tag = xa_air_v_op_tag(a);
        if al_eq(tag, sym("blk-ref")) {
            let bid = xa_sb_get_val(xa_air_v_op_arg1(a), blkidx);
            if bid.is_none() {
                xa_air_v_term_edges_loop(tail(args), blkidx, acc)
            } else {
                xa_air_v_term_edges_loop(tail(args), blkidx, cons(vec![bid, xa_air_v_op_arg2(a), None], acc))
            }
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = xa_air_v_op_arg2(a);
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")) {
                let bid = xa_sb_get_val(xa_air_v_op_arg1(bref), blkidx);
                if bid.is_none() {
                    xa_air_v_term_edges_loop(tail(args), blkidx, acc)
                } else {
                    xa_air_v_term_edges_loop(tail(args), blkidx, cons(vec![bid, xa_air_v_op_arg2(bref), None], acc))
                }
            } else {
                xa_air_v_term_edges_loop(tail(args), blkidx, acc)
            }
        } else {
            xa_air_v_term_edges_loop(tail(args), blkidx, acc)
        }
    }
}

/// Extracts exception handler CFG edges (target-bid arg-ops t) from h.catch.enter arguments.
pub fn xa_air_v_inst_handler_edges_args(args: Val, blkidx: Val, acc: Val) -> Val {
    if args.is_none() {
        acc
    } else {
        let a = head(args);
        if al_eq(xa_air_v_op_tag(a), sym("blk-ref")) {
            let bid = xa_sb_get_val(xa_air_v_op_arg1(a), blkidx);
            if bid.is_none() {
                xa_air_v_inst_handler_edges_args(tail(args), blkidx, acc)
            } else {
                xa_air_v_inst_handler_edges_args(tail(args), blkidx, cons(vec![bid, xa_air_v_op_arg2(a), true], acc))
            }
        } else {
            xa_air_v_inst_handler_edges_args(tail(args), blkidx, acc)
        }
    }
}

/// Scans for the sole catch-enter opcode, collecting handler CFG edges and target IDs.
pub fn xa_air_v_catch_edges_insts(insts: Val, i: Val, n: Val, blkidx: Val, acc: Val, targets_m: Val) -> Val {
    if (i >= n) {
        cons(reverse(acc), targets_m)
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        if ((if stringp(op) { op } else { op.to_string() }) == "h.catch.enter") {
            let hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None);
            let ntm = (if pairp(hes) { xa_sb_put(head(head(hes)), true, targets_m) } else { targets_m });
            xa_air_v_catch_edges_insts(insts, al_wrap((i + 1)), n, blkidx, xa_rev_prepend(hes, acc), ntm)
        } else {
            xa_air_v_catch_edges_insts(insts, al_wrap((i + 1)), n, blkidx, acc, targets_m)
        }
    }
}

/// Projects an edge list to unique successors in first-seen order, without a map for ordinary branches.
pub fn xa_air_v_edges_to_succs(edges: Val, acc: Val) -> Val {
    if edges.is_none() {
        xa_air_v_dedup_ints(reverse(acc))
    } else if (acc.is_none() && tail(edges).is_none()) {
        vec![head(head(edges))]
    } else if (acc.is_none() && tail(tail(edges)).is_none()) {
        let first = head(head(edges));
        let second = head(head(tail(edges)));
        if (first == second) {
            vec![first]
        } else {
            vec![first, second]
        }
    } else {
        xa_air_v_edges_to_succs(tail(edges), cons(head(head(edges)), acc))
    }
}

/// Records a source block as a predecessor of each target block in the CFG predecessor map.
pub fn xa_air_v_add_preds(from_b: Val, tos: Val, preds_map: Val) -> Val {
    if tos.is_none() {
        preds_map
    } else {
        let to_b = head(tos);
        let cur = xa_sb_get_val(to_b, preds_map);
        xa_air_v_add_preds(from_b, tail(tos), xa_sb_put(to_b, cons(from_b, cur), preds_map))
    }
}

/// Records outgoing edges (from-b arg-ops handler-p) into each target block's incoming-edge list.
pub fn xa_air_v_add_in_edges(from_b: Val, edges: Val, in_edges_map: Val) -> Val {
    if edges.is_none() {
        in_edges_map
    } else {
        let ed = head(edges);
        let to_b = head(ed);
        let arg_ops = nth(1, ed);
        let handler_p = nth(2, ed);
        let cur = xa_sb_get_val(to_b, in_edges_map);
        xa_air_v_add_in_edges(from_b, tail(edges), xa_sb_put(to_b, cons(vec![from_b, arg_ops, handler_p], cur), in_edges_map))
    }
}

/// Reverses accumulated predecessor or incoming-edge lists across all blocks to restore block order.
pub fn xa_air_v_rev_map_lists(b: Val, nb: Val, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let xs = xa_sb_get_val(b, m);
        if (xs.is_none() || tail(xs).is_none()) {
            xa_air_v_rev_map_lists(al_wrap((b + 1)), nb, m)
        } else {
            xa_air_v_rev_map_lists(al_wrap((b + 1)), nb, xa_sb_put(b, reverse(xs), m))
        }
    }
}

/// Builds the full CFG representation (edges, succs, preds, in-edges, handler-targets) across all blocks.
/// A fresh build can prepend from the last block down; incremental callers retain the original accumulation order.
pub fn xa_air_v_build_cfg_loop(blocks: Val, b: Val, nb: Val, blkidx: Val, edges_m: Val, succs_m: Val, preds_m: Val, in_edges_m: Val, htargets_m: Val) -> Val {
    if ((b == 0) &&
        mapp(edges_m) &&
        mapp(succs_m) &&
        mapp(preds_m) &&
        mapp(in_edges_m) &&
        mapp(htargets_m) &&
        (edges_m.len() == 0) &&
        (succs_m.len() == 0) &&
        (preds_m.len() == 0) &&
        (in_edges_m.len() == 0) &&
        (htargets_m.len() == 0)) {
        xa_air_v_build_cfg_desc(blocks, al_wrap((nb - 1)), blkidx, edges_m, succs_m, preds_m, in_edges_m, htargets_m, true)
    } else {
        xa_air_v_build_cfg_opts(blocks, b, nb, blkidx, edges_m, succs_m, preds_m, in_edges_m, htargets_m, true)
    }
}

/// Build fresh predecessor and incoming-edge tables directly in canonical order. Reverse just a source's
/// edges when it has more than one: duplicate-target switch arms and handler edges must keep their order.
// local
fn xa_air_v_build_cfg_desc(blocks: Val, b: Val, blkidx: Val, edges_m: Val, succs_m: Val, preds_m: Val, in_edges_m: Val, htargets_m: Val, catch_p: Val) -> Val {
    if (b < 0) {
        vec![edges_m, succs_m, preds_m, in_edges_m, htargets_m]
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let term = xa_air_blk_term(blk);
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let cres = if al_truthy(&(catch_p)) {
            {
                let insts = xa_air_blk_insts(blk);
                xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, htargets_m)
            }
        } else {
            None
        };
        let alledges = (if cres.is_none() { tedges } else { xa_append_fast(tedges, head(cres)) });
        let succs = xa_air_v_edges_to_succs(alledges, None);
        let incoming = (if (pairp(alledges) && pairp(tail(alledges))) { reverse(alledges) } else { alledges });
        xa_air_v_build_cfg_desc(blocks, al_wrap((b - 1)), blkidx, xa_sb_put(b, alledges, edges_m), xa_sb_put(b, succs, succs_m), xa_air_v_add_preds(b, succs, preds_m), xa_air_v_add_in_edges(b, incoming, in_edges_m), (if cres.is_none() { htargets_m } else { tail(cres) }), catch_p)
    }
}

/// Shares the CFG construction path while eliding the catch-edge rescan for a known catch-free function.
pub fn xa_air_v_build_cfg_opts(blocks: Val, b: Val, nb: Val, blkidx: Val, edges_m: Val, succs_m: Val, preds_m: Val, in_edges_m: Val, htargets_m: Val, catch_p: Val) -> Val {
    if (b >= nb) {
        vec![
            edges_m,
            succs_m,
            xa_air_v_rev_map_lists(0, nb, preds_m),
            xa_air_v_rev_map_lists(0, nb, in_edges_m),
            htargets_m
        ]
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let term = xa_air_blk_term(blk);
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let cres = if al_truthy(&(catch_p)) {
            {
                let insts = xa_air_blk_insts(blk);
                xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, htargets_m)
            }
        } else {
            None
        };
        let alledges = (if cres.is_none() { tedges } else { xa_append_fast(tedges, head(cres)) });
        let succs = xa_air_v_edges_to_succs(alledges, None);
        xa_air_v_build_cfg_opts(blocks, al_wrap((b + 1)), nb, blkidx, xa_sb_put(b, alledges, edges_m), xa_sb_put(b, succs, succs_m), xa_air_v_add_preds(b, succs, preds_m), xa_air_v_add_in_edges(b, alledges, in_edges_m), (if cres.is_none() { htargets_m } else { tail(cres) }), catch_p)
    }
}

/// Iterative DFS computing reverse postorder (RPO) over reachable CFG blocks from the entry block.
pub fn xa_air_v_dfs_rpo_loop(stk: Val, visited: Val, post: Val, succs_m: Val) -> Val {
    if stk.is_none() {
        post
    } else {
        let top = head(stk);
        xa_air_v_dfs_rpo_cursor(head(top), tail(top), tail(stk), visited, post, succs_m)
    }
}

/// Keep the current DFS frame in arguments. Only descent saves a frame; already-visited edges
/// advance their cursor without allocating, preserving the original successor and RPO order.
// local
fn xa_air_v_dfs_rpo_cursor(b: Val, rem_s: Val, parents: Val, visited: Val, post: Val, succs_m: Val) -> Val {
    if rem_s.is_none() {
        let next = cons(b, post);
        if parents.is_none() {
            next
        } else {
            let top = head(parents);
            xa_air_v_dfs_rpo_cursor(head(top), tail(top), tail(parents), visited, next, succs_m)
        }
    } else {
        let s = head(rem_s);
        let rest = tail(rem_s);
        if al_truthy(&(xa_sb_has_p(s, visited))) {
            xa_air_v_dfs_rpo_cursor(b, rest, parents, visited, post, succs_m)
        } else {
            xa_air_v_dfs_rpo_cursor(s, xa_sb_get_val(s, succs_m), cons(cons(b, rest), parents), xa_sb_put(s, true, visited), post, succs_m)
        }
    }
}

/// Maps each reachable block ID to its 0-based RPO index for Cooper-Harvey-Kennedy dominator computation.
pub fn xa_air_v_build_rpo_num(rpo: Val, idx: Val, m: Val) -> Val {
    if rpo.is_none() {
        m
    } else {
        xa_air_v_build_rpo_num(tail(rpo), al_wrap((idx + 1)), xa_sb_put(head(rpo), idx, m))
    }
}

/// Walks a dominator-tree finger upward along idom links until its RPO index is at or before the target.
pub fn xa_air_v_chk_up(f: Val, target: Val, idom: Val, rpo_num: Val) -> Val {
    let rf = xa_sb_get_val(f, rpo_num);
    let rt = xa_sb_get_val(target, rpo_num);
    if (rf > rt) {
        xa_air_v_chk_up(xa_sb_get_val(f, idom), target, idom, rpo_num)
    } else {
        f
    }
}

/// Computes the nearest common dominator of two blocks using the Cooper-Harvey-Kennedy two-finger algorithm.
pub fn xa_air_v_chk_intersect(b1: Val, b2: Val, idom: Val, rpo_num: Val) -> Val {
    if (b1 == b2) {
        b1
    } else {
        let f1 = xa_air_v_chk_up(b1, b2, idom, rpo_num);
        let f2 = xa_air_v_chk_up(b2, f1, idom, rpo_num);
        xa_air_v_chk_intersect(f1, f2, idom, rpo_num)
    }
}

/// Finds the first predecessor of a block that already has a computed idom entry.
pub fn xa_air_v_chk_first_pred(preds: Val, idom: Val) -> Val {
    if preds.is_none() {
        None
    } else if (!(al_truthy(&(xa_sb_has_p(head(preds), idom))))) {
        xa_air_v_chk_first_pred(tail(preds), idom)
    } else {
        cons(head(preds), tail(preds))
    }
}

/// Intersects all processed predecessors' dominator chains to compute a block's new immediate dominator.
pub fn xa_air_v_chk_merge_preds(preds: Val, cur_idom: Val, idom: Val, rpo_num: Val) -> Val {
    if preds.is_none() {
        cur_idom
    } else {
        let p = head(preds);
        if (!(al_truthy(&(xa_sb_has_p(p, idom))))) {
            xa_air_v_chk_merge_preds(tail(preds), cur_idom, idom, rpo_num)
        } else {
            xa_air_v_chk_merge_preds(tail(preds), xa_air_v_chk_intersect(p, cur_idom, idom, rpo_num), idom, rpo_num)
        }
    }
}

/// Runs one iterative Cooper-Harvey-Kennedy pass over RPO blocks, returning updated idom map and changed flag.
pub fn xa_air_v_chk_pass(rpo: Val, preds_m: Val, idom: Val, rpo_num: Val, changed: Val) -> Val {
    if rpo.is_none() {
        cons(idom, changed)
    } else {
        let b = head(rpo);
        if (b == 0) {
            xa_air_v_chk_pass(tail(rpo), preds_m, idom, rpo_num, changed)
        } else {
            let ps = xa_sb_get_val(b, preds_m);
            let fp = xa_air_v_chk_first_pred(ps, idom);
            if fp.is_none() {
                xa_air_v_chk_pass(tail(rpo), preds_m, idom, rpo_num, changed)
            } else {
                let new_id = xa_air_v_chk_merge_preds(tail(fp), head(fp), idom, rpo_num);
                let old_id = xa_sb_get_val(b, idom);
                if (old_id.is_none() || (!(old_id == new_id))) {
                    xa_air_v_chk_pass(tail(rpo), preds_m, xa_sb_put(b, new_id, idom), rpo_num, true)
                } else {
                    xa_air_v_chk_pass(tail(rpo), preds_m, idom, rpo_num, changed)
                }
            }
        }
    }
}

/// Iterates CHK dominator passes until convergence to produce the exact immediate-dominator tree.
pub fn xa_air_v_compute_idom_loop(rpo: Val, preds_m: Val, idom: Val, rpo_num: Val) -> Val {
    let res = xa_air_v_chk_pass(rpo, preds_m, idom, rpo_num, None);
    if tail(res).is_none() {
        head(res)
    } else {
        xa_air_v_compute_idom_loop(rpo, preds_m, head(res), rpo_num)
    }
}

/// Tests whether block a dominates block b by walking idom links toward the entry block.
pub fn xa_air_v_dom_p(a: Val, b: Val, idom: Val) -> Val {
    if (a == b) {
        true
    } else if (b == 0) {
        None
    } else {
        let p = xa_sb_get_val(b, idom);
        if p.is_none() {
            None
        } else if (p == b) {
            None
        } else {
            xa_air_v_dom_p(a, p, idom)
        }
    }
}

/// Verifies that every SSA variable used at (b, idx) is strictly dominated by its defining site.
pub fn xa_air_v_check_var_dom(vars: Val, b: Val, idx: Val, reachable_p: Val, valtbl: Val, idom: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if vars.is_none() {
        errs
    } else {
        let vn = head(vars);
        let ve = xa_air_v_val_entry(vn, valtbl);
        if ve.is_none() {
            xa_air_v_check_var_dom(tail(vars), b, idx, reachable_p, valtbl, idom, fn_name, blk_name, src, errs)
        } else {
            let def_blk = nth(3, ve);
            let def_idx = nth(4, ve);
            let def_op = (nth(5, ve)).to_string();
            let ok = (if (def_blk == b) { ((def_idx < 0) || ((def_idx < idx) || (def_op == "param"))) } else { (if reachable_p.is_none() { true } else { xa_air_v_dom_p(def_blk, b, idom) }) });
            if al_truthy(&(ok)) {
                xa_air_v_check_var_dom(tail(vars), b, idx, reachable_p, valtbl, idom, fn_name, blk_name, src, errs)
            } else {
                xa_air_v_check_var_dom(tail(vars), b, idx, reachable_p, valtbl, idom, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                    "SSA dominance violation: use of ",
                    vn.to_string(),
                    " (defined in blk ",
                    def_blk.to_string(),
                    xa_cat3(" idx ", def_idx.to_string(), ") not dominated")
                )))
            }
        }
    }
}

/// Checks SSA dominance for all operand uses across a block's instruction sequence.
pub fn xa_air_v_check_dom_insts(insts: Val, i: Val, n: Val, b: Val, reachable_p: Val, valtbl: Val, idom: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if (i >= n) {
        errs
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let vars = xa_air_v_inst_vars(inst);
        let e1 = xa_air_v_check_var_dom(vars, b, i, reachable_p, valtbl, idom, fn_name, blk_name, xa_air_inst_src(inst), errs);
        xa_air_v_check_dom_insts(insts, al_wrap((i + 1)), n, b, reachable_p, valtbl, idom, fn_name, blk_name, e1)
    }
}

/// Checks SSA dominance across all blocks and rejects orphan handler blocks untargeted by reachable h.catch.enter.
pub fn xa_air_v_check_dom_blks(blocks: Val, b: Val, nb: Val, rpo_num: Val, valtbl: Val, idom: Val, htargets_m: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let n = xa_air_v_ninsts(insts);
        let reachable_p = xa_sb_has_p(b, rpo_num);
        let is_h = xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler");
        let e0 = if (al_truthy(&(is_h)) && (reachable_p.is_none() || (!(al_truthy(&(xa_sb_has_p(b, htargets_m))))))) {
            xa_air_v_push_err(errs, fn_name, bname, None, "Orphan handler block not targeted by any reachable h.catch.enter")
        } else {
            errs
        };
        let e1 = xa_air_v_check_dom_insts(insts, 0, n, b, reachable_p, valtbl, idom, fn_name, bname, e0);
        let term = xa_air_blk_term(blk);
        let e2 = if term.is_none() {
            e1
        } else {
            xa_air_v_check_var_dom(xa_air_v_term_vars(term), b, n, reachable_p, valtbl, idom, fn_name, bname, xa_air_term_src(term), e1)
        };
        xa_air_v_check_dom_blks(blocks, al_wrap((b + 1)), nb, rpo_num, valtbl, idom, htargets_m, fn_name, e2)
    }
}

/// Enforces that edges into a unique block param pass a single-use, non-constant unique variable.
pub fn xa_air_v_check_unique_edge_params(arg_ops: Val, bparams: Val, idx: Val, valtbl: Val, blocks: Val, uses_m: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if (arg_ops.is_none() || bparams.is_none()) {
        errs
    } else {
        let bp = head(bparams);
        let aop = head(arg_ops);
        let bfacts = xa_air_v_param_facts(bp);
        let bname = xa_air_v_param_name(bp);
        let is_u = al_or(
            xa_air_v_has_fact_p(bfacts, "unique"),
            || xa_air_v_has_fact_p(xa_air_v_val_facts(bname, valtbl), "unique")
        );
        if is_u.is_none() {
            xa_air_v_check_unique_edge_params(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), valtbl, blocks, uses_m, fn_name, blk_name, errs)
        } else if (al_eq(xa_air_v_op_tag(aop), sym("var")) &&
            al_truthy(&({
                let anm = xa_air_v_op_arg1(aop);
                if al_truthy(&(xa_air_v_has_fact_p(xa_air_v_val_facts(anm, valtbl), "unique"))) {
                    (xa_air_v_val_const_origin_loop(anm, valtbl, blocks, HashMap::new(), 0)).is_none()
                } else {
                    None
                }
            }))) {
            let anm = xa_air_v_op_arg1(aop);
            let aroot = xa_air_v_refine_root(anm, valtbl, blocks, HashMap::new(), 0);
            let uc = {
                let u = xa_sb_get_val(aroot, uses_m);
                if u.is_none() {
                    0
                } else {
                    u
                }
            };
            let e1 = if (uc > 1) {
                xa_air_v_push_err(errs, fn_name, blk_name, None, concat("Block param ", concat(bname.to_string(), concat(" carries unique fact but edge arg ", concat(anm.to_string(), " has multiple uses")))))
            } else {
                errs
            };
            xa_air_v_check_unique_edge_params(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), valtbl, blocks, uses_m, fn_name, blk_name, e1)
        } else {
            xa_air_v_check_unique_edge_params(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), valtbl, blocks, uses_m, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, None, concat("Block param ", concat(bname.to_string(), " carries unique fact but edge passes non-unique or constant arg"))))
        }
    }
}

/// Checks all incoming CFG edges to a block against its unique block parameters.
pub fn xa_air_v_check_unique_edges_loop(in_edges: Val, bparams: Val, valtbl: Val, blocks: Val, uses_m: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if in_edges.is_none() {
        errs
    } else {
        let ed = head(in_edges);
        xa_air_v_check_unique_edges_loop(tail(in_edges), bparams, valtbl, blocks, uses_m, fn_name, blk_name, xa_air_v_check_unique_edge_params(nth(1, ed), bparams, 0, valtbl, blocks, uses_m, fn_name, blk_name, errs))
    }
}

/// Audits unique block-parameter ownership transfer across all non-entry blocks using root use counts.
pub fn xa_air_v_check_unique_blks_uses(blocks: Val, b: Val, nb: Val, in_edges_m: Val, valtbl: Val, uses_m: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let bparams = xa_air_blk_params(blk);
        let ies = xa_sb_get_val(b, in_edges_m);
        let e1 = if ((b == 0) || ies.is_none()) {
            errs
        } else {
            xa_air_v_check_unique_edges_loop(ies, bparams, valtbl, blocks, uses_m, fn_name, bname, errs)
        };
        xa_air_v_check_unique_blks_uses(blocks, al_wrap((b + 1)), nb, in_edges_m, valtbl, uses_m, fn_name, e1)
    }
}

/// Convenience wrapper invoking xa-air-v-check-unique-blks-uses with an empty use-count map.
pub fn xa_air_v_check_unique_blks(blocks: Val, b: Val, nb: Val, in_edges_m: Val, valtbl: Val, fn_name: Val, errs: Val) -> Val {
    xa_air_v_check_unique_blks_uses(blocks, b, nb, in_edges_m, valtbl, HashMap::new(), fn_name, errs)
}

/// Counts the number of active arena frames currently nested on a LIFO region stack.
pub fn xa_air_v_stack_arena_depth(rstk: Val, acc: Val) -> Val {
    if rstk.is_none() {
        acc
    } else if al_eq(head(rstk), sym("arena")) {
        xa_air_v_stack_arena_depth(tail(rstk), al_wrap((acc + 1)))
    } else {
        xa_air_v_stack_arena_depth(tail(rstk), acc)
    }
}

/// Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil.
pub fn xa_air_v_stack_catch_frame(rstk: Val) -> Val {
    if rstk.is_none() {
        None
    } else if (pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch"))) {
        head(rstk)
    } else {
        xa_air_v_stack_catch_frame(tail(rstk))
    }
}

/// Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`.
pub fn xa_air_v_stack_catch_arena_depth(rstk: Val) -> Val {
    if rstk.is_none() {
        0
    } else if (pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch"))) {
        xa_air_v_stack_arena_depth(tail(rstk), 0)
    } else {
        xa_air_v_stack_catch_arena_depth(tail(rstk))
    }
}

/// Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site.
pub fn xa_air_v_check_late_catch_vars(vars: Val, ce_blk: Val, ce_idx: Val, valtbl: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if vars.is_none() {
        errs
    } else {
        let vn = head(vars);
        let ve = xa_air_v_val_entry(vn, valtbl);
        if ve.is_none() {
            xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs)
        } else {
            let def_blk = nth(3, ve);
            let def_idx = nth(4, ve);
            if ((def_blk == ce_blk) && (def_idx >= ce_idx)) {
                xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Catch handler uses value ", concat(vn.to_string(), " defined after h.catch.enter"))))
            } else {
                xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs)
            }
        }
    }
}

/// Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions.
pub fn xa_air_v_check_late_handler_blk(hblk: Val, ce_blk: Val, ce_idx: Val, valtbl: Val, fn_name: Val, errs: Val) -> Val {
    let bname = xa_air_blk_name(hblk);
    let insts = xa_air_blk_insts(hblk);
    let n = xa_air_v_ninsts(insts);
    let e1 = xa_air_v_check_late_handler_insts(insts, 0, n, ce_blk, ce_idx, valtbl, fn_name, bname, errs);
    let term = xa_air_blk_term(hblk);
    if term.is_none() {
        e1
    } else {
        xa_air_v_check_late_catch_vars(xa_air_v_term_vars(term), ce_blk, ce_idx, valtbl, fn_name, bname, xa_air_term_src(term), e1)
    }
}

/// Checks all instructions in a handler-reachable block for illegal late-catch variable uses.
pub fn xa_air_v_check_late_handler_insts(insts: Val, i: Val, n: Val, ce_blk: Val, ce_idx: Val, valtbl: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if (i >= n) {
        errs
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        xa_air_v_check_late_handler_insts(insts, al_wrap((i + 1)), n, ce_blk, ce_idx, valtbl, fn_name, blk_name, xa_air_v_check_late_catch_vars(xa_air_v_inst_vars(inst), ce_blk, ce_idx, valtbl, fn_name, blk_name, xa_air_inst_src(inst), errs))
    }
}

/// Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set.
pub fn xa_air_v_push_unvisited(succs: Val, wl: Val, visited: Val) -> Val {
    if succs.is_none() {
        cons(wl, visited)
    } else {
        let s = head(succs);
        if al_truthy(&(xa_sb_has_p(s, visited))) {
            xa_air_v_push_unvisited(tail(succs), wl, visited)
        } else {
            xa_air_v_push_unvisited(tail(succs), cons(s, wl), xa_sb_put(s, true, visited))
        }
    }
}

/// Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses.
pub fn xa_air_v_check_late_handler_wl(wl: Val, visited: Val, ce_blk: Val, ce_idx: Val, blocks: Val, succs_m: Val, valtbl: Val, fn_name: Val, errs: Val) -> Val {
    if wl.is_none() {
        errs
    } else {
        let bid = head(wl);
        let rem = tail(wl);
        let blk = xa_air_v_blk_at(blocks, bid);
        let e1 = xa_air_v_check_late_handler_blk(blk, ce_blk, ce_idx, valtbl, fn_name, errs);
        let succs = xa_sb_get_val(bid, succs_m);
        let pr = xa_air_v_push_unvisited(succs, rem, visited);
        xa_air_v_check_late_handler_wl(head(pr), tail(pr), ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, e1)
    }
}

/// Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses.
pub fn xa_air_v_check_late_handler_reach(hid: Val, ce_blk: Val, ce_idx: Val, blocks: Val, succs_m: Val, valtbl: Val, fn_name: Val, errs: Val) -> Val {
    if (hid == ce_blk) {
        errs
    } else {
        let vis = xa_sb_put(hid, true, xa_sb_put(ce_blk, true, HashMap::new()));
        xa_air_v_check_late_handler_wl(vec![hid], vis, ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, errs)
    }
}

/// Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches.
pub fn xa_air_v_step_region_insts(insts: Val, i: Val, n: Val, b: Val, rstk: Val, blocks: Val, blkidx: Val, succs_m: Val, valtbl: Val, fn_name: Val, blk_name: Val, errs: Val, handler_targets: Val) -> Val {
    if (i >= n) {
        vec![rstk, errs, reverse(handler_targets)]
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        let opstr = op.to_string();
        let flags = xa_air_v_op_flags(xa_air_op_info(op));
        let src = xa_air_inst_src(inst);
        if ((!((flags & 128) == 0)) || (opstr == "h.catch.enter")) {
            let hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None);
            let hid = (if pairp(hes) { head(head(hes)) } else { None });
            let e1 = (if hid.is_none() { errs } else { (if succs_m.is_none() { xa_air_v_check_late_handler_blk(xa_air_v_blk_at(blocks, hid), b, i, valtbl, fn_name, errs) } else { xa_air_v_check_late_handler_reach(hid, b, i, blocks, succs_m, valtbl, fn_name, errs) }) });
            let nht = (if hid.is_none() { handler_targets } else { cons(vec![hid, rstk], handler_targets) });
            let nr = cons(vec![sym("catch"), hid, b, i], rstk);
            xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, nr, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, e1, nht)
        } else if ((!((flags & 256) == 0)) || (opstr == "h.catch.exit")) {
            if (rstk.is_none() || (!(pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch"))))) {
                xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, src, "h.catch.exit without matching active catch frame (non-LIFO)"), handler_targets)
            } else {
                xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, tail(rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
            }
        } else if ((!((flags & 32) == 0)) || (opstr == "h.arena.enter")) {
            xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, cons(sym("arena"), rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        } else if ((!((flags & 64) == 0)) || (opstr == "h.arena.exit")) {
            if (rstk.is_none() || (!(al_eq(head(rstk), sym("arena"))))) {
                xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, src, "h.arena.exit without matching active arena frame (non-LIFO)"), handler_targets)
            } else {
                xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, tail(rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
            }
        } else {
            xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        }
    }
}

/// Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points.
pub fn xa_air_v_prop_rstack_targets(targets: Val, rstk: Val, blocks: Val, rstack_m: Val, wl: Val, in_wl: Val, fn_name: Val, src: Val, errs: Val) -> Val {
    if targets.is_none() {
        vec![rstack_m, wl, in_wl, errs]
    } else {
        let tb = head(targets);
        let rh = xa_sb_get(tb, rstack_m);
        if rh.is_none() {
            let wp = xa_air_v_wl_push(tb, wl, in_wl);
            xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, xa_sb_put(tb, rstk, rstack_m), head(wp), tail(wp), fn_name, src, errs)
        } else if (tail(rh) == rstk) {
            xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, rstack_m, wl, in_wl, fn_name, src, errs)
        } else {
            let tbname = xa_air_blk_name(xa_air_v_blk_at(blocks, tb));
            xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, rstack_m, wl, in_wl, fn_name, src, xa_air_v_push_err(errs, fn_name, tbname, src, concat("Region stack mismatch at merge block ", tbname.to_string())))
        }
    }
}

/// Propagates the pre-catch region stack to each h.catch.enter handler target.
pub fn xa_air_v_prop_rstack_handlers(hlist: Val, blocks: Val, rstack_m: Val, wl: Val, in_wl: Val, fn_name: Val, errs: Val) -> Val {
    if hlist.is_none() {
        vec![rstack_m, wl, in_wl, errs]
    } else {
        let h = head(hlist);
        let res = xa_air_v_prop_rstack_targets(vec![head(h)], nth(1, h), blocks, rstack_m, wl, in_wl, fn_name, None, errs);
        xa_air_v_prop_rstack_handlers(tail(hlist), blocks, head(res), nth(1, res), nth(2, res), fn_name, nth(3, res))
    }
}

/// Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit.
pub fn xa_air_v_region_depth_loop(wl: Val, in_wl: Val, blocks: Val, blkidx: Val, succs_m: Val, valtbl: Val, rstack_m: Val, fn_name: Val, errs: Val) -> Val {
    if wl.is_none() {
        cons(rstack_m, errs)
    } else {
        let b = head(wl);
        let rem_wl = tail(wl);
        let rem_iwl = xa_air_v_set_del(b, in_wl);
        let rh = xa_sb_get(b, rstack_m);
        let rstk = tail(rh);
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let sres = xa_air_v_step_region_insts(insts, 0, xa_air_v_ninsts(insts), b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, bname, errs, None);
        let orstk = head(sres);
        let e1 = nth(1, sres);
        let htargets = nth(2, sres);
        let term = xa_air_blk_term(blk);
        let e2 = if term.is_none() {
            e1
        } else {
            {
                let top = xa_air_term_op(term).to_string();
                let tsrc = xa_air_term_src(term);
                if (top == "ret") {
                    if orstk.is_none() {
                        e1
                    } else {
                        xa_air_v_push_err(e1, fn_name, bname, tsrc, "ret with non-empty catch/arena region stack")
                    }
                } else if al_truthy(&(xa_air_v_tailcall_op_p(top))) {
                    if orstk.is_none() {
                        e1
                    } else {
                        xa_air_v_push_err(e1, fn_name, bname, tsrc, concat(top, " illegal inside catch/arena region"))
                    }
                } else {
                    e1
                }
            }
        };
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let tsuccs = xa_air_v_edges_to_succs(tedges, None);
        let pres1 = xa_air_v_prop_rstack_targets(tsuccs, orstk, blocks, rstack_m, rem_wl, rem_iwl, fn_name, (if term.is_none() { None } else { xa_air_term_src(term) }), e2);
        let pres2 = xa_air_v_prop_rstack_handlers(htargets, blocks, head(pres1), nth(1, pres1), nth(2, pres1), fn_name, nth(3, pres1));
        xa_air_v_region_depth_loop(nth(1, pres2), nth(2, pres2), blocks, blkidx, succs_m, valtbl, head(pres2), fn_name, nth(3, pres2))
    }
}

/// Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set.
pub fn xa_air_v_kill_arena_above(vnames: Val, avals: Val, killed: Val, new_ad: Val) -> Val {
    if vnames.is_none() {
        cons(avals, killed)
    } else {
        let vn = head(vnames);
        let ad = xa_sb_get_val(vn, avals);
        if ((!ad.is_none()) && (ad > new_ad)) {
            xa_air_v_kill_arena_above(tail(vnames), xa_air_v_set_del(vn, avals), xa_sb_put(vn, true, killed), new_ad)
        } else {
            xa_air_v_kill_arena_above(tail(vnames), avals, killed, new_ad)
        }
    }
}

/// Records newly defined val destinations at the current arena depth and clears them from the killed set.
pub fn xa_air_v_add_arena_dsts(dsts: Val, ad: Val, avals: Val, killed: Val) -> Val {
    if dsts.is_none() {
        cons(avals, killed)
    } else {
        let d = head(dsts);
        let nm = xa_air_v_dst_name(d);
        let ty = xa_air_v_dst_type(d);
        let k2 = xa_air_v_set_del(nm, killed);
        let a2 = if ((ad > 0) && al_truthy(&(xa_air_v_type_is_p(ty, "val")))) {
            xa_sb_put(nm, ad, avals)
        } else {
            avals
        };
        xa_air_v_add_arena_dsts(tail(dsts), ad, a2, k2)
    }
}

/// Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit.
pub fn xa_air_v_check_killed_vars(vars: Val, killed: Val, emit_p: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (emit_p.is_none() || vars.is_none()) {
        errs
    } else {
        let vn = head(vars);
        if (!(al_truthy(&(xa_sb_has_p(vn, killed))))) {
            xa_air_v_check_killed_vars(tail(vars), killed, emit_p, fn_name, blk_name, src, errs)
        } else {
            xa_air_v_check_killed_vars(tail(vars), killed, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Use of killed arena val ", concat(vn.to_string(), " after h.arena.exit"))))
        }
    }
}

/// Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots.
pub fn xa_air_v_step_arena_insts(insts: Val, i: Val, n: Val, rstk: Val, avals: Val, killed: Val, ordered_vars: Val, blkidx: Val, emit_p: Val, fn_name: Val, blk_name: Val, errs: Val, handler_outs: Val) -> Val {
    if (i >= n) {
        vec![rstk, avals, killed, errs, handler_outs]
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        let opstr = op.to_string();
        let flags = xa_air_v_op_flags(xa_air_op_info(op));
        let dsts = xa_air_inst_dsts(inst);
        let src = xa_air_inst_src(inst);
        let ad = xa_air_v_stack_arena_depth(rstk, 0);
        let e1 = xa_air_v_check_killed_vars(xa_air_v_inst_vars(inst), killed, emit_p, fn_name, blk_name, src, errs);
        let cf = xa_air_v_stack_catch_frame(rstk);
        let nh1 = if ((!cf.is_none()) && (!(nth(1, cf)).is_none()) && al_truthy(&(xa_air_v_any_call_op_p(opstr)))) {
            {
                let hid = nth(1, cf);
                let h_ad = xa_air_v_stack_catch_arena_depth(rstk);
                let akeys = (if (avals.is_none() || (avals.len() == 0)) { None } else { map_keys(avals) });
                let kres = xa_air_v_kill_arena_above(akeys, avals, killed, h_ad);
                cons(vec![vec![vec![hid, None, true]], head(kres), tail(kres)], handler_outs)
            }
        } else {
            handler_outs
        };
        if ((!((flags & 128) == 0)) || (opstr == "h.catch.enter")) {
            let hedges = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None);
            let akeys = (if (avals.is_none() || (avals.len() == 0)) { None } else { map_keys(avals) });
            let res = xa_air_v_kill_arena_above(akeys, avals, killed, ad);
            let hout = vec![hedges, head(res), tail(res)];
            let dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed);
            let hid = (if pairp(hedges) { head(head(hedges)) } else { None });
            let nr = cons(vec![sym("catch"), hid, 0, 0], rstk);
            xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, cons(hout, nh1))
        } else if ((!((flags & 256) == 0)) || (opstr == "h.catch.exit")) {
            let nr = if (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch"))) {
                tail(rstk)
            } else {
                rstk
            };
            let nad = xa_air_v_stack_arena_depth(nr, 0);
            let dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed);
            xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        } else if ((!((flags & 32) == 0)) || (opstr == "h.arena.enter")) {
            let nr = cons(sym("arena"), rstk);
            let nad = al_wrap((ad + 1));
            let dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed);
            xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        } else if ((!((flags & 64) == 0)) || (opstr == "h.arena.exit")) {
            let nr = (if (pairp(rstk) && al_eq(head(rstk), sym("arena"))) { tail(rstk) } else { rstk });
            let nad = xa_air_v_stack_arena_depth(nr, 0);
            let akeys = (if (avals.is_none() || (avals.len() == 0)) { None } else { map_keys(avals) });
            let kres = xa_air_v_kill_arena_above(akeys, avals, killed, nad);
            let dk = xa_air_v_add_arena_dsts(dsts, nad, head(kres), tail(kres));
            xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        } else {
            let dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed);
            xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, rstk, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        }
    }
}

/// Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value.
pub fn xa_air_v_merge_arena_vals_loop(keys: Val, m1: Val, m2: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let v1 = xa_sb_get_val(k, m1);
        let v2 = xa_sb_get_val(k, m2);
        if (v1.is_none() && v2.is_none()) {
            xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, acc)
        } else if v1.is_none() {
            xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v2, acc))
        } else if v2.is_none() {
            xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v1, acc))
        } else {
            let v = (if (v1 >= v2) { v1 } else { v2 });
            xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v, acc))
        }
    }
}

/// Checks key-by-key depth equality between two arena-value depth maps of equal size.
pub fn xa_air_v_arena_vals_eq_loop(keys: Val, m1: Val, m2: Val) -> Val {
    if keys.is_none() {
        true
    } else {
        let k = head(keys);
        let v1 = xa_sb_get_val(k, m1);
        let v2 = xa_sb_get_val(k, m2);
        if (v1.is_none() && v2.is_none()) {
            xa_air_v_arena_vals_eq_loop(tail(keys), m1, m2)
        } else if (v1.is_none() || v2.is_none()) {
            None
        } else if (v1 == v2) {
            xa_air_v_arena_vals_eq_loop(tail(keys), m1, m2)
        } else {
            None
        }
    }
}

/// Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence.
pub fn xa_air_v_arena_vals_eq_p(m1: Val, m2: Val, ordered_vars: Val) -> Val {
    let n1 = (if m1.is_none() { 0 } else { m1.len() });
    let n2 = (if m2.is_none() { 0 } else { m2.len() });
    if (!(n1 == n2)) {
        None
    } else if (n1 == 0) {
        true
    } else {
        xa_air_v_arena_vals_eq_loop(map_keys(m1), m1, m2)
    }
}

/// Transfers arena-depth and killed status from edge arguments to a successor block's parameters.
pub fn xa_air_v_arena_edge_params(arg_ops: Val, params: Val, tb_ad: Val, aout: Val, kout: Val, aacc: Val, kacc: Val) -> Val {
    if (arg_ops.is_none() || params.is_none()) {
        cons(aacc, kacc)
    } else {
        let aop = head(arg_ops);
        let bp = head(params);
        let bnm = xa_air_v_param_name(bp);
        let bty = xa_air_v_param_type(bp);
        if al_eq(xa_air_v_op_tag(aop), sym("var")) {
            let anm = xa_air_v_op_arg1(aop);
            let k2 = (if (!(al_truthy(&(xa_sb_has_p(anm, kout))))) { kacc } else { xa_sb_put(bnm, true, kacc) });
            let ad = xa_sb_get_val(anm, aout);
            let a2 = if (al_truthy(&(xa_air_v_type_is_p(bty, "val"))) && (!ad.is_none())) {
                xa_sb_put(bnm, ad, aacc)
            } else {
                aacc
            };
            xa_air_v_arena_edge_params(tail(arg_ops), tail(params), tb_ad, aout, kout, a2, k2)
        } else {
            xa_air_v_arena_edge_params(tail(arg_ops), tail(params), tb_ad, aout, kout, aacc, kacc)
        }
    }
}

/// Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes.
pub fn xa_air_v_prop_arena_edges(edges: Val, aout: Val, kout: Val, blocks: Val, rstack_m: Val, ain_m: Val, kin_m: Val, wl: Val, in_wl: Val, ordered_vars: Val) -> Val {
    if edges.is_none() {
        vec![ain_m, kin_m, wl, in_wl]
    } else {
        let ed = head(edges);
        let tb = head(ed);
        let arg_ops = nth(1, ed);
        let tblk = xa_air_v_blk_at(blocks, tb);
        let tparams = xa_air_blk_params(tblk);
        let rh = xa_sb_get(tb, rstack_m);
        let tb_ad = (if rh.is_none() { 0 } else { xa_air_v_stack_arena_depth(tail(rh), 0) });
        let aclean = xa_air_v_set_del_params(tparams, aout);
        let kclean = xa_air_v_set_del_params(tparams, kout);
        let ep = xa_air_v_arena_edge_params(arg_ops, tparams, tb_ad, aout, kout, aclean, kclean);
        let edge_a = head(ep);
        let edge_k = tail(ep);
        let old_ah = xa_sb_get(tb, ain_m);
        let old_kh = xa_sb_get(tb, kin_m);
        let seen_p = (!old_ah.is_none());
        let new_a = (if seen_p.is_none() { edge_a } else { (if (tail(old_ah).is_none() || (tail(old_ah).len() == 0)) { edge_a } else { (if (edge_a.is_none() || (edge_a.len() == 0)) { tail(old_ah) } else { xa_air_v_merge_arena_vals_loop(map_keys(edge_a), tail(old_ah), edge_a, tail(old_ah)) }) }) });
        let new_k = (if seen_p.is_none() { edge_k } else { xa_air_v_set_union(tail(old_kh), edge_k, ordered_vars) });
        let changed = if seen_p.is_none() {
            true
        } else {
            if (!(al_truthy(&(xa_air_v_arena_vals_eq_p(tail(old_ah), new_a, ordered_vars))))) {
                true
            } else {
                xa_air_v_set_grew_p(tail(old_kh), new_k)
            }
        };
        let wp = (if al_truthy(&(changed)) { xa_air_v_wl_push(tb, wl, in_wl) } else { cons(wl, in_wl) });
        xa_air_v_prop_arena_edges(tail(edges), aout, kout, blocks, rstack_m, xa_sb_put(tb, new_a, ain_m), xa_sb_put(tb, new_k, kin_m), head(wp), tail(wp), ordered_vars)
    }
}

/// Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow.
pub fn xa_air_v_prop_arena_handlers(houts: Val, blocks: Val, rstack_m: Val, ain_m: Val, kin_m: Val, wl: Val, in_wl: Val, ordered_vars: Val) -> Val {
    if houts.is_none() {
        vec![ain_m, kin_m, wl, in_wl]
    } else {
        let ho = head(houts);
        let res = xa_air_v_prop_arena_edges(head(ho), nth(1, ho), nth(2, ho), blocks, rstack_m, ain_m, kin_m, wl, in_wl, ordered_vars);
        xa_air_v_prop_arena_handlers(tail(houts), blocks, rstack_m, head(res), nth(1, res), nth(2, res), nth(3, res), ordered_vars)
    }
}

/// Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks.
pub fn xa_air_v_arena_df_loop(wl: Val, in_wl: Val, blocks: Val, blkidx: Val, rstack_m: Val, ain_m: Val, kin_m: Val, ordered_vars: Val) -> Val {
    if wl.is_none() {
        cons(ain_m, kin_m)
    } else {
        let b = head(wl);
        let rem_wl = tail(wl);
        let rem_iwl = xa_air_v_set_del(b, in_wl);
        let rh = xa_sb_get(b, rstack_m);
        if rh.is_none() {
            xa_air_v_arena_df_loop(rem_wl, rem_iwl, blocks, blkidx, rstack_m, ain_m, kin_m, ordered_vars)
        } else {
            let rstk = tail(rh);
            let blk = xa_air_v_blk_at(blocks, b);
            let insts = xa_air_blk_insts(blk);
            let ai = {
                let h = xa_sb_get(b, ain_m);
                if h.is_none() {
                    HashMap::new()
                } else {
                    tail(h)
                }
            };
            let ki = {
                let h = xa_sb_get(b, kin_m);
                if h.is_none() {
                    HashMap::new()
                } else {
                    tail(h)
                }
            };
            let sres = xa_air_v_step_arena_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ai, ki, ordered_vars, blkidx, None, None, None, None, None);
            let orstk = head(sres);
            let aout = nth(1, sres);
            let kout = nth(2, sres);
            let houts0 = nth(4, sres);
            let term = xa_air_blk_term(blk);
            let cf = xa_air_v_stack_catch_frame(orstk);
            let houts = if ((!term.is_none()) &&
                    (!cf.is_none()) &&
                    (!(nth(1, cf)).is_none()) &&
                    (xa_air_term_op(term).to_string() == "h.catch-ret")) {
                {
                    let hid = nth(1, cf);
                    let h_ad = xa_air_v_stack_catch_arena_depth(orstk);
                    let akeys = (if (aout.is_none() || (aout.len() == 0)) { None } else { map_keys(aout) });
                    let kres = xa_air_v_kill_arena_above(akeys, aout, kout, h_ad);
                    cons(vec![vec![vec![hid, None, true]], head(kres), tail(kres)], houts0)
                }
            } else {
                houts0
            };
            let tedges = if term.is_none() {
                None
            } else {
                xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
            };
            let p1 = xa_air_v_prop_arena_edges(tedges, aout, kout, blocks, rstack_m, ain_m, kin_m, rem_wl, rem_iwl, ordered_vars);
            let p2 = xa_air_v_prop_arena_handlers(houts, blocks, rstack_m, head(p1), nth(1, p1), nth(2, p1), nth(3, p1), ordered_vars);
            xa_air_v_arena_df_loop(nth(2, p2), nth(3, p2), blocks, blkidx, rstack_m, head(p2), nth(1, p2), ordered_vars)
        }
    }
}

/// Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result.
pub fn xa_air_v_arena_emit_blks(blocks: Val, b: Val, nb: Val, rstack_m: Val, ain_m: Val, kin_m: Val, ordered_vars: Val, blkidx: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else {
        let rh = xa_sb_get(b, rstack_m);
        let rstk = (if rh.is_none() { None } else { tail(rh) });
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let ai = {
            let h = xa_sb_get(b, ain_m);
            if h.is_none() {
                HashMap::new()
            } else {
                tail(h)
            }
        };
        let ki = {
            let h = xa_sb_get(b, kin_m);
            if h.is_none() {
                HashMap::new()
            } else {
                tail(h)
            }
        };
        let sres = xa_air_v_step_arena_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ai, ki, ordered_vars, blkidx, true, fn_name, bname, errs, None);
        let kout = nth(2, sres);
        let e1 = nth(3, sres);
        let term = xa_air_blk_term(blk);
        let e2 = if term.is_none() {
            e1
        } else {
            xa_air_v_check_killed_vars(xa_air_v_term_vars(term), kout, true, fn_name, bname, xa_air_term_src(term), e1)
        };
        xa_air_v_arena_emit_blks(blocks, al_wrap((b + 1)), nb, rstack_m, ain_m, kin_m, ordered_vars, blkidx, fn_name, e2)
    }
}

/// Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions.
pub fn xa_air_v_check_unreach_regions(blocks: Val, b: Val, nb: Val, rstack_m: Val, blkidx: Val, succs_m: Val, valtbl: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else if al_truthy(&(xa_sb_has_p(b, rstack_m))) {
        xa_air_v_check_unreach_regions(blocks, al_wrap((b + 1)), nb, rstack_m, blkidx, succs_m, valtbl, fn_name, errs)
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let sres = xa_air_v_step_region_insts(insts, 0, xa_air_v_ninsts(insts), b, None, blocks, blkidx, succs_m, valtbl, fn_name, bname, errs, None);
        let orstk = head(sres);
        let e1 = nth(1, sres);
        let term = xa_air_blk_term(blk);
        let e2 = if term.is_none() {
            e1
        } else {
            {
                let top = xa_air_term_op(term).to_string();
                let tsrc = xa_air_term_src(term);
                if ((top == "ret") && (!orstk.is_none())) {
                    xa_air_v_push_err(e1, fn_name, bname, tsrc, "ret with non-empty catch/arena region stack")
                } else if (al_truthy(&(xa_air_v_tailcall_op_p(top))) && (!orstk.is_none())) {
                    xa_air_v_push_err(e1, fn_name, bname, tsrc, concat(top, " illegal inside catch/arena region"))
                } else {
                    e1
                }
            }
        };
        xa_air_v_check_unreach_regions(blocks, al_wrap((b + 1)), nb, rstack_m, blkidx, succs_m, valtbl, fn_name, e2)
    }
}

/// Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking.
pub fn xa_air_v_check_regions_cfg(fn_: Val, ordered_vars: Val, check_arena_p: Val, succs_m: Val, errs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let blkidx = xa_air_fn_blkidx(fn_);
    let valtbl = xa_air_fn_valtbl(fn_);
    let fn_name = xa_air_fn_name(fn_);
    let dres = xa_air_v_region_depth_loop(vec![0], xa_sb_put(0, true, HashMap::new()), blocks, blkidx, succs_m, valtbl, xa_sb_put(0, None, HashMap::new()), fn_name, errs);
    let rstack_m = head(dres);
    let e1 = tail(dres);
    let e2 = xa_air_v_check_unreach_regions(blocks, 0, nb, rstack_m, blkidx, succs_m, valtbl, fn_name, e1);
    if check_arena_p.is_none() {
        cons(rstack_m, e2)
    } else {
        let ares = xa_air_v_arena_df_loop(vec![0], xa_sb_put(0, true, HashMap::new()), blocks, blkidx, rstack_m, xa_sb_put(0, HashMap::new(), HashMap::new()), xa_sb_put(0, HashMap::new(), HashMap::new()), ordered_vars);
        cons(
            rstack_m,
            xa_air_v_arena_emit_blks(blocks, 0, nb, rstack_m, head(ares), tail(ares), ordered_vars, blkidx, fn_name, e2)
        )
    }
}

/// Builds the CFG and runs region verification with optional arena-kill checking.
pub fn xa_air_v_check_regions_ext(fn_: Val, ordered_vars: Val, check_arena_p: Val, errs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let blkidx = xa_air_fn_blkidx(fn_);
    let cfg = xa_air_v_build_cfg_loop(blocks, 0, nb, blkidx, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    xa_air_v_check_regions_cfg(fn_, ordered_vars, check_arena_p, nth(1, cfg), errs)
}

/// Runs full catch/arena region and arena-kill verification on a function.
pub fn xa_air_v_check_regions(fn_: Val, ordered_vars: Val, errs: Val) -> Val {
    xa_air_v_check_regions_ext(fn_, ordered_vars, true, errs)
}

/// Tests whether any var operand in an argument list is present in a taint or tracking map.
pub fn xa_air_v_args_any_in_map_p(args: Val, m: Val) -> Val {
    if args.is_none() {
        None
    } else {
        let a = head(args);
        if (al_eq(xa_air_v_op_tag(a), sym("var")) && al_truthy(&(xa_sb_has_p(xa_air_v_op_arg1(a), m)))) {
            true
        } else {
            xa_air_v_args_any_in_map_p(tail(args), m)
        }
    }
}

/// Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input).
pub fn xa_air_v_inst_defines_heap_ptr_p(inst: Val, hptrs: Val) -> Val {
    let dsts = xa_air_inst_dsts(inst);
    let opstr = xa_air_inst_op(inst).to_string();
    if dsts.is_none() {
        None
    } else if ((opstr == "l.addr") || (opstr == "l.alloc") || (opstr == "l.alloc.fill")) {
        true
    } else if al_truthy(&(xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "ptr"))) {
        xa_air_v_args_any_in_map_p(xa_air_inst_args(inst), hptrs)
    } else {
        None
    }
}

/// Scans a block's instructions to taint newly defined heap-derived ptr SSA values.
pub fn xa_air_v_heap_ptr_insts(insts: Val, i: Val, n: Val, m: Val, changed: Val) -> Val {
    if (i >= n) {
        cons(m, changed)
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let dsts = xa_air_inst_dsts(inst);
        if (pairp(dsts) && al_truthy(&(xa_air_v_inst_defines_heap_ptr_p(inst, m)))) {
            let dnm = xa_air_v_dst_name(head(dsts));
            if (!(al_truthy(&(xa_sb_has_p(dnm, m))))) {
                xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, xa_sb_put(dnm, true, m), true)
            } else {
                xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, m, changed)
            }
        } else {
            xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, m, changed)
        }
    }
}

/// Propagates heap-pointer taint from CFG edge arguments into successor block parameters.
pub fn xa_air_v_heap_ptr_edge_params(arg_ops: Val, params: Val, hptrs: Val, changed: Val) -> Val {
    if (arg_ops.is_none() || params.is_none()) {
        cons(hptrs, changed)
    } else {
        let aop = head(arg_ops);
        let pname = xa_air_v_param_name(head(params));
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) &&
            al_truthy(&(xa_sb_has_p(xa_air_v_op_arg1(aop), hptrs))) &&
            (!(al_truthy(&(xa_sb_has_p(pname, hptrs)))))) {
            xa_air_v_heap_ptr_edge_params(tail(arg_ops), tail(params), xa_sb_put(pname, true, hptrs), true)
        } else {
            xa_air_v_heap_ptr_edge_params(tail(arg_ops), tail(params), hptrs, changed)
        }
    }
}

/// Propagates heap-pointer taint along all outgoing CFG edges of a block.
pub fn xa_air_v_heap_ptr_prop_edges(edges: Val, blocks: Val, hptrs: Val, changed: Val) -> Val {
    if edges.is_none() {
        cons(hptrs, changed)
    } else {
        let ed = head(edges);
        let tb = head(ed);
        let tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb));
        let res = xa_air_v_heap_ptr_edge_params(nth(1, ed), tparams, hptrs, changed);
        xa_air_v_heap_ptr_prop_edges(tail(edges), blocks, head(res), tail(res))
    }
}

/// Iterates heap-pointer taint propagation over all blocks and edges until fixpoint.
pub fn xa_air_v_heap_ptr_fixpoint(blocks: Val, b: Val, nb: Val, edges_m: Val, hptrs: Val, changed: Val) -> Val {
    if (b >= nb) {
        if changed.is_none() {
            hptrs
        } else {
            xa_air_v_heap_ptr_fixpoint(blocks, 0, nb, edges_m, hptrs, None)
        }
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r1 = xa_air_v_heap_ptr_insts(insts, 0, xa_air_v_ninsts(insts), hptrs, changed);
        let edges = xa_sb_get_val(b, edges_m);
        let r2 = xa_air_v_heap_ptr_prop_edges(edges, blocks, head(r1), tail(r1));
        xa_air_v_heap_ptr_fixpoint(blocks, al_wrap((b + 1)), nb, edges_m, head(r2), tail(r2))
    }
}

/// Computes the set of all SSA ptr values that may point into the GC-managed heap.
pub fn xa_air_v_compute_heap_ptrs(blocks: Val, edges_m: Val) -> Val {
    xa_air_v_heap_ptr_fixpoint(blocks, 0, xa_air_v_nblks(blocks), edges_m, HashMap::new(), None)
}

/// Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores.
pub fn xa_air_v_wb_op_p(opstr: Val) -> Val {
    (
        (opstr == "l.store") ||
        (
            (opstr == "l.storex") ||
            (
                (opstr == "l.store.rel") ||
                (
                    (opstr == "l.store.sc") ||
                    ((opstr == "l.cas") || ((opstr == "l.xchg") || (opstr == "v.store")))
                )
            )
        )
    )
}

/// Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction.
pub fn xa_air_v_wb_val_ops(opstr: Val, args: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    if ((opstr == "l.store") ||
        (opstr == "l.store.rel") ||
        (opstr == "l.store.sc") ||
        (opstr == "l.xchg")) {
        if (pairp(rem) && pairp(tail(tail(rem)))) {
            vec![nth(2, rem)]
        } else {
            None
        }
    } else if (opstr == "l.cas") {
        if (pairp(rem) && pairp(tail(tail(tail(rem))))) {
            vec![nth(2, rem), nth(3, rem)]
        } else {
            None
        }
    } else if ((opstr == "l.storex") || (opstr == "v.store")) {
        if pairp(rem) {
            vec![head(reverse(rem))]
        } else {
            None
        }
    } else {
        None
    }
}

/// Tests whether any operand in a list has GC-managed val type.
pub fn xa_air_v_any_op_is_val_p(ops: Val, valtbl: Val) -> Val {
    if ops.is_none() {
        None
    } else if al_truthy(&(xa_air_v_type_is_p(xa_air_v_op_type(head(ops), valtbl), "val"))) {
        true
    } else {
        xa_air_v_any_op_is_val_p(tail(ops), valtbl)
    }
}

/// Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb).
pub fn xa_air_v_check_wb_inst(inst: Val, valtbl: Val, hptrs: Val, yset: Val, emit_p: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if emit_p.is_none() {
        errs
    } else {
        let opstr = xa_air_inst_op(inst).to_string();
        if xa_air_v_wb_op_p(opstr).is_none() {
            errs
        } else {
            let args = xa_air_inst_args(inst);
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { None });
            let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
            let base_op = (if pairp(rem) { head(rem) } else { None });
            let val_ops = xa_air_v_wb_val_ops(opstr, args);
            let is_val_store = al_or(xa_air_v_type_is_p(mty, "val"), || xa_air_v_any_op_is_val_p(val_ops, valtbl));
            if (is_val_store.is_none() || (!(al_eq(xa_air_v_op_tag(base_op), sym("var"))))) {
                errs
            } else {
                let bname = xa_air_v_op_arg1(base_op);
                let bty = xa_air_v_val_type(bname, valtbl);
                let needs_young = al_or(xa_air_v_type_is_p(bty, "val"), || xa_sb_has_p(bname, hptrs));
                if (al_truthy(&(needs_young)) && (!(al_truthy(&(xa_sb_has_p(bname, yset)))))) {
                    xa_air_v_push_err(errs, fn_name, blk_name, xa_air_inst_src(inst), xa_cat4(
                        "Plain ",
                        opstr,
                        " of val into non-young base ",
                        concat(bname.to_string(), " (requires l.store.wb)")
                    ))
                } else {
                    errs
                }
            }
        }
    }
}

/// Tests whether an h.refine operand list attempts to assert the young fact.
pub fn xa_air_v_args_have_young_fact_p(args: Val) -> Val {
    if args.is_none() {
        None
    } else {
        let a = head(args);
        if (al_eq(xa_air_v_op_tag(a), sym("imm-fact")) && (xa_air_v_op_arg1(a).to_string() == "young")) {
            true
        } else {
            xa_air_v_args_have_young_fact_p(tail(args))
        }
    }
}

/// Rejects destinations carrying a young fact not backed by the verifier's recomputed young set.
pub fn xa_air_v_check_young_dsts(dsts: Val, opstr: Val, args: Val, valtbl: Val, inst_facts: Val, yset: Val, emit_p: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (emit_p.is_none() || dsts.is_none()) {
        errs
    } else {
        let dname = xa_air_v_dst_name(head(dsts));
        let vfacts = xa_air_v_val_facts(dname, valtbl);
        let has_y = al_or(
            xa_air_v_has_fact_p(vfacts, "young"),
            || al_or(
                xa_air_v_has_fact_p(inst_facts, "young"),
                || (if (opstr == "h.refine") { xa_air_v_args_have_young_fact_p(args) } else { None })
            )
        );
        if (al_truthy(&(has_y)) && (!(al_truthy(&(xa_sb_has_p(dname, yset)))))) {
            xa_air_v_check_young_dsts(tail(dsts), opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Value ", concat(dname.to_string(), " carries young fact but is not provably young"))))
        } else {
            xa_air_v_check_young_dsts(tail(dsts), opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, errs)
        }
    }
}

/// Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc.
pub fn xa_air_v_step_young_insts(insts: Val, i: Val, n: Val, yset: Val, valtbl: Val, hptrs: Val, fn_map: Val, priv_p: Val, emit_p: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if (i >= n) {
        cons(yset, errs)
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        let opstr = op.to_string();
        let args = xa_air_inst_args(inst);
        let dsts = xa_air_inst_dsts(inst);
        let ifacts = xa_air_inst_facts(inst);
        let src = xa_air_inst_src(inst);
        let flags = xa_air_v_op_flags(xa_air_op_info(op));
        let e1 = if al_truthy(&(priv_p)) {
            errs
        } else {
            xa_air_v_check_wb_inst(inst, valtbl, hptrs, yset, emit_p, fn_name, blk_name, errs)
        };
        let kills_y = al_or(
            xa_air_v_safepoint_op_p(inst, opstr, flags, fn_map, priv_p),
            || ((!((flags & 96) == 0)) || ((opstr == "h.arena.enter") || (opstr == "h.arena.exit")))
        );
        let y1 = (if al_truthy(&(kills_y)) { HashMap::new() } else { yset });
        let y2 = (if ((opstr == "l.alloc") || (opstr == "l.alloc.fill")) { if (pairp(dsts) && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-i"))) {
            {
                let sz = xa_air_v_op_arg1(head(args));
                if ((sz > 0) && (sz <= xa_air_young_max()) && (al_mod(sz, 8) == 0)) {
                    xa_sb_put(xa_air_v_dst_name(head(dsts)), true, y1)
                } else {
                    y1
                }
            }
        } else {
            y1
        } } else { (if (opstr == "l.tag") { if (pairp(dsts) &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
                al_truthy(&(xa_sb_has_p(xa_air_v_op_arg1(head(args)), y1)))) {
            xa_sb_put(xa_air_v_dst_name(head(dsts)), true, y1)
        } else {
            y1
        } } else { xa_air_v_set_del_dsts(dsts, y1) }) });
        let e2 = xa_air_v_check_young_dsts(dsts, opstr, args, valtbl, ifacts, y2, emit_p, fn_name, blk_name, src, e1);
        xa_air_v_step_young_insts(insts, al_wrap((i + 1)), n, y2, valtbl, hptrs, fn_map, priv_p, emit_p, fn_name, blk_name, e2)
    }
}

/// Propagates provably young membership from CFG edge arguments to successor block parameters.
pub fn xa_air_v_young_edge_params(arg_ops: Val, params: Val, yout: Val, m: Val) -> Val {
    if (arg_ops.is_none() || params.is_none()) {
        m
    } else {
        let aop = head(arg_ops);
        let pname = xa_air_v_param_name(head(params));
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) &&
            al_truthy(&(xa_sb_has_p(xa_air_v_op_arg1(aop), yout)))) {
            xa_air_v_young_edge_params(tail(arg_ops), tail(params), yout, xa_sb_put(pname, true, m))
        } else {
            xa_air_v_young_edge_params(tail(arg_ops), tail(params), yout, m)
        }
    }
}

/// Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges).
pub fn xa_air_v_young_meet_in(in_edges: Val, bparams: Val, yout_m: Val, ordered_vars: Val, acc: Val, has_any: Val) -> Val {
    if in_edges.is_none() {
        if al_truthy(&(has_any)) {
            acc
        } else {
            HashMap::new()
        }
    } else {
        let ed = head(in_edges);
        let pred = head(ed);
        let arg_ops = nth(1, ed);
        let handler_p = nth(2, ed);
        let ph = xa_sb_get(pred, yout_m);
        if ph.is_none() {
            xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, acc, has_any)
        } else if al_truthy(&(handler_p)) {
            HashMap::new()
        } else {
            let py = tail(ph);
            let clean_py = xa_air_v_set_del_params(bparams, py);
            let edge_y = xa_air_v_young_edge_params(arg_ops, bparams, py, clean_py);
            if has_any.is_none() {
                xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, edge_y, true)
            } else {
                xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, xa_air_v_set_inter(acc, edge_y, ordered_vars), true)
            }
        }
    }
}

/// Tests whether a block's instruction sequence contains any non-tail call instruction.
pub fn xa_air_v_blk_has_catch_call_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let opstr = (xa_air_inst_op(xa_air_v_inst_at(insts, i))).to_string();
        if al_truthy(&(xa_air_v_any_call_op_p(opstr))) {
            true
        } else {
            xa_air_v_blk_has_catch_call_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks.
pub fn xa_air_v_young_df_loop(wl: Val, in_wl: Val, blocks: Val, succs_m: Val, in_edges_m: Val, yin_m: Val, yout_m: Val, valtbl: Val, hptrs: Val, fn_map: Val, priv_p: Val, ordered_vars: Val) -> Val {
    if wl.is_none() {
        cons(yin_m, yout_m)
    } else {
        let b = head(wl);
        let rem_wl = tail(wl);
        let rem_iwl = xa_air_v_set_del(b, in_wl);
        let blk = xa_air_v_blk_at(blocks, b);
        let bparams = xa_air_blk_params(blk);
        let new_yin = if (b == 0) {
            HashMap::new()
        } else {
            {
                let ies = xa_sb_get_val(b, in_edges_m);
                xa_air_v_young_meet_in(ies, bparams, yout_m, ordered_vars, None, None)
            }
        };
        let old_yin_h = xa_sb_get(b, yin_m);
        let old_yout_h = xa_sb_get(b, yout_m);
        let need_run = (
            old_yout_h.is_none() ||
            (
                old_yin_h.is_none() ||
                (!(al_truthy(&(xa_air_v_set_eq_p(tail(old_yin_h), new_yin, ordered_vars)))))
            )
        );
        if need_run.is_none() {
            xa_air_v_young_df_loop(rem_wl, rem_iwl, blocks, succs_m, in_edges_m, yin_m, yout_m, valtbl, hptrs, fn_map, priv_p, ordered_vars)
        } else {
            let insts = xa_air_blk_insts(blk);
            let sres = xa_air_v_step_young_insts(insts, 0, xa_air_v_ninsts(insts), new_yin, valtbl, hptrs, fn_map, priv_p, None, None, None, None);
            let new_yout = head(sres);
            let succs = xa_sb_get_val(b, succs_m);
            let wp = if (old_yout_h.is_none() ||
                    (!(al_truthy(&(xa_air_v_set_eq_p(tail(old_yout_h), new_yout, ordered_vars)))))) {
                xa_air_v_wl_push_list(succs, rem_wl, rem_iwl)
            } else {
                cons(rem_wl, rem_iwl)
            };
            xa_air_v_young_df_loop(head(wp), tail(wp), blocks, succs_m, in_edges_m, xa_sb_put(b, new_yin, yin_m), xa_sb_put(b, new_yout, yout_m), valtbl, hptrs, fn_map, priv_p, ordered_vars)
        }
    }
}

/// Rejects block parameters carrying a young fact that does not hold on all incoming paths.
pub fn xa_air_v_check_young_blk_params(params: Val, yin: Val, valtbl: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if params.is_none() {
        errs
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let pfacts = xa_air_v_param_facts(p);
        let vfacts = xa_air_v_val_facts(nm, valtbl);
        let has_y = al_or(xa_air_v_has_fact_p(pfacts, "young"), || xa_air_v_has_fact_p(vfacts, "young"));
        if (al_truthy(&(has_y)) && (!(al_truthy(&(xa_sb_has_p(nm, yin)))))) {
            xa_air_v_check_young_blk_params(tail(params), yin, valtbl, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, None, concat("Parameter ", concat(nm.to_string(), " carries young fact but is not provably young on all paths"))))
        } else {
            xa_air_v_check_young_blk_params(tail(params), yin, valtbl, fn_name, blk_name, errs)
        }
    }
}

/// Emits young-fact and write-barrier violations across all blocks using converged young entry sets.
pub fn xa_air_v_young_emit_blks(blocks: Val, b: Val, nb: Val, rpo_num: Val, yin_m: Val, valtbl: Val, hptrs: Val, fn_map: Val, priv_p: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let yin = if (!(al_truthy(&(xa_sb_has_p(b, rpo_num))))) {
            HashMap::new()
        } else {
            {
                let h = xa_sb_get(b, yin_m);
                if h.is_none() {
                    HashMap::new()
                } else {
                    tail(h)
                }
            }
        };
        let e1 = xa_air_v_check_young_blk_params(xa_air_blk_params(blk), yin, valtbl, fn_name, bname, errs);
        let insts = xa_air_blk_insts(blk);
        let sres = xa_air_v_step_young_insts(insts, 0, xa_air_v_ninsts(insts), yin, valtbl, hptrs, fn_map, priv_p, true, fn_name, bname, e1);
        xa_air_v_young_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, yin_m, valtbl, hptrs, fn_map, priv_p, fn_name, tail(sres))
    }
}

/// Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants.
pub fn xa_air_v_check_young_and_wb(fn_: Val, rpo: Val, rpo_num: Val, succs_m: Val, in_edges_m: Val, hptrs: Val, fn_map: Val, priv_p: Val, ordered_vars: Val, errs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(fn_);
    let fn_name = xa_air_fn_name(fn_);
    let winit = xa_air_v_wl_init_loop(rpo, None, HashMap::new());
    let dfres = xa_air_v_young_df_loop(head(winit), tail(winit), blocks, succs_m, in_edges_m, HashMap::new(), HashMap::new(), valtbl, hptrs, fn_map, priv_p, ordered_vars);
    xa_air_v_young_emit_blks(blocks, 0, nb, rpo_num, head(dfres), valtbl, hptrs, fn_map, priv_p, fn_name, errs)
}

/// Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint.
pub fn xa_air_v_check_p1_vars(vars: Val, poisoned: Val, emit_p: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (emit_p.is_none() || vars.is_none()) {
        errs
    } else {
        let vn = head(vars);
        if (!(al_truthy(&(xa_sb_has_p(vn, poisoned))))) {
            xa_air_v_check_p1_vars(tail(vars), poisoned, emit_p, fn_name, blk_name, src, errs)
        } else {
            xa_air_v_check_p1_vars(tail(vars), poisoned, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Rule P1 violation: ptr ", concat(vn.to_string(), " used after a safepoint"))))
        }
    }
}

/// Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call.
pub fn xa_air_v_check_p1_call_ptrs(vars: Val, defd: Val, emit_p: Val, opstr: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (emit_p.is_none() || vars.is_none()) {
        errs
    } else {
        let vn = head(vars);
        if (!(al_truthy(&(xa_sb_has_p(vn, defd))))) {
            xa_air_v_check_p1_call_ptrs(tail(vars), defd, emit_p, opstr, fn_name, blk_name, src, errs)
        } else {
            xa_air_v_check_p1_call_ptrs(tail(vars), defd, emit_p, opstr, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Rule P1 violation: live heap ptr ", vn.to_string(), " passed to safepointing ", opstr)))
        }
    }
}

/// Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint.
pub fn xa_air_v_poison_all(keys: Val, defd: Val, poisoned: Val) -> Val {
    if keys.is_none() {
        poisoned
    } else {
        let k = head(keys);
        if (!(al_truthy(&(xa_sb_has_p(k, defd))))) {
            xa_air_v_poison_all(tail(keys), defd, poisoned)
        } else {
            xa_air_v_poison_all(tail(keys), defd, xa_sb_put(k, true, poisoned))
        }
    }
}

/// Records newly defined ptr-typed instruction destinations into the live defd set.
pub fn xa_air_v_add_ptr_dsts(dsts: Val, defd: Val) -> Val {
    if dsts.is_none() {
        defd
    } else {
        let d = head(dsts);
        let nd = if al_truthy(&(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr"))) {
            xa_sb_put(xa_air_v_dst_name(d), true, defd)
        } else {
            defd
        };
        xa_air_v_add_ptr_dsts(tail(dsts), nd)
    }
}

/// Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands.
pub fn xa_air_v_poison_ptr_dsts(dsts: Val, poisoned: Val) -> Val {
    if dsts.is_none() {
        poisoned
    } else {
        let d = head(dsts);
        let np = if al_truthy(&(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr"))) {
            xa_sb_put(xa_air_v_dst_name(d), true, poisoned)
        } else {
            poisoned
        };
        xa_air_v_poison_ptr_dsts(tail(dsts), np)
    }
}

/// Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
/// live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
pub fn xa_air_v_p1_mem_key() -> Val {
    "(mem)"
}

/// True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory.
pub fn xa_air_v_p1_stores_ptr_p(opstr: Val, args: Val, defd: Val) -> Val {
    if al_truthy(&(xa_air_v_ptr_mem_store_op_p(opstr))) {
        {
            let v = xa_air_v_last_arg(args);
            if al_eq(xa_air_v_op_tag(v), sym("var")) {
                xa_sb_has_p(xa_air_v_op_arg1(v), defd)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges.
pub fn xa_air_v_step_p1_insts(insts: Val, i: Val, n: Val, rstk: Val, defd: Val, poisoned: Val, fn_map: Val, priv_p: Val, ordered_vars: Val, blkidx: Val, emit_p: Val, fn_name: Val, blk_name: Val, errs: Val, handler_states: Val) -> Val {
    if (i >= n) {
        vec![rstk, defd, poisoned, errs, handler_states]
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        let opstr = op.to_string();
        let args = xa_air_inst_args(inst);
        let dsts = xa_air_inst_dsts(inst);
        let src = xa_air_inst_src(inst);
        let flags = xa_air_v_op_flags(xa_air_op_info(op));
        let ivars = xa_air_v_inst_vars(inst);
        let e1 = xa_air_v_check_p1_vars(ivars, poisoned, emit_p, fn_name, blk_name, src, errs);
        let sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p);
        let is_call = xa_air_v_any_call_op_p(opstr);
        let callee_known = if ((opstr == "call") || (opstr == "call.u")) {
            {
                let cn = xa_air_v_callee_name(args);
                (if (!cn.is_none()) { xa_sb_has_p(cn, fn_map) } else { None })
            }
        } else {
            None
        };
        let e2 = if (al_truthy(&(sp_p)) && al_truthy(&(is_call)) && callee_known.is_none()) {
            xa_air_v_check_p1_call_ptrs(ivars, defd, emit_p, opstr, fn_name, blk_name, src, e1)
        } else {
            e1
        };
        let p1 = if al_truthy(&(sp_p)) {
            if (defd.is_none() || (defd.len() == 0)) {
                poisoned
            } else {
                xa_air_v_poison_all(map_keys(defd), defd, poisoned)
            }
        } else {
            poisoned
        };
        let p2 = xa_air_v_set_del_dsts(dsts, p1);
        let defd_base = (if al_truthy(&(sp_p)) { HashMap::new() } else { defd });
        let d0 = xa_air_v_add_ptr_dsts(dsts, defd_base);
        let d1 = if al_truthy(&(xa_air_v_p1_stores_ptr_p(opstr, args, defd))) {
            xa_sb_put(xa_air_v_p1_mem_key(), true, d0)
        } else {
            d0
        };
        let p3 = if (al_truthy(&(xa_air_v_args_any_in_map_p(args, poisoned))) ||
                (al_truthy(&(xa_air_v_ptr_mem_load_op_p(opstr))) &&
                    al_truthy(&(xa_sb_has_p(xa_air_v_p1_mem_key(), poisoned))))) {
            xa_air_v_poison_ptr_dsts(dsts, p2)
        } else {
            p2
        };
        let cf = xa_air_v_stack_catch_frame(rstk);
        let is_ce = ((!((flags & 128) == 0)) || (opstr == "h.catch.enter"));
        let need_hs = if al_truthy(&(is_ce)) {
            is_ce
        } else {
            (if (!cf.is_none()) { (if (!(nth(1, cf)).is_none()) { is_call } else { None }) } else { None })
        };
        let p3_catch = if al_truthy(&(need_hs)) {
            (if (d1.is_none() || (d1.len() == 0)) { p3 } else { xa_air_v_poison_all(map_keys(d1), d1, p3) })
        } else {
            p3
        };
        let hs1 = if ((!cf.is_none()) && (!(nth(1, cf)).is_none()) && al_truthy(&(is_call))) {
            {
                let hid = nth(1, cf);
                cons(vec![vec![vec![hid, None, true]], d1, p3_catch], handler_states)
            }
        } else {
            handler_states
        };
        if al_truthy(&(is_ce)) {
            let hes = xa_air_v_inst_handler_edges_args(args, blkidx, None);
            let hid = (if pairp(hes) { head(head(hes)) } else { None });
            let hs2 = cons(vec![hes, d1, p3_catch], hs1);
            let nr = cons(vec![sym("catch"), hid, 0, 0], rstk);
            xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs2)
        } else if ((!((flags & 256) == 0)) || (opstr == "h.catch.exit")) {
            let nr = if (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch"))) {
                tail(rstk)
            } else {
                rstk
            };
            xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        } else if ((!((flags & 32) == 0)) || (opstr == "h.arena.enter")) {
            xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, cons(sym("arena"), rstk), d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        } else if ((!((flags & 64) == 0)) || (opstr == "h.arena.exit")) {
            let nr = (if (pairp(rstk) && al_eq(head(rstk), sym("arena"))) { tail(rstk) } else { rstk });
            xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        } else {
            xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, rstk, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        }
    }
}

/// Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters.
pub fn xa_air_v_p1_edge_params(arg_ops: Val, params: Val, dout: Val, pout: Val, dacc: Val, pacc: Val) -> Val {
    if (arg_ops.is_none() || params.is_none()) {
        cons(dacc, pacc)
    } else {
        let aop = head(arg_ops);
        let pname = xa_air_v_param_name(head(params));
        if al_eq(xa_air_v_op_tag(aop), sym("var")) {
            let anm = xa_air_v_op_arg1(aop);
            let d2 = (if (!(al_truthy(&(xa_sb_has_p(anm, dout))))) { dacc } else { xa_sb_put(pname, true, dacc) });
            let p2 = (if (!(al_truthy(&(xa_sb_has_p(anm, pout))))) { pacc } else { xa_sb_put(pname, true, pacc) });
            xa_air_v_p1_edge_params(tail(arg_ops), tail(params), dout, pout, d2, p2)
        } else {
            xa_air_v_p1_edge_params(tail(arg_ops), tail(params), dout, pout, dacc, pacc)
        }
    }
}

/// Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth.
pub fn xa_air_v_p1_prop_edges(edges: Val, dout: Val, pout: Val, blocks: Val, din_m: Val, pin_m: Val, wl: Val, in_wl: Val, ordered_vars: Val) -> Val {
    if edges.is_none() {
        vec![din_m, pin_m, wl, in_wl]
    } else {
        let ed = head(edges);
        let tb = head(ed);
        let arg_ops = nth(1, ed);
        let tblk = xa_air_v_blk_at(blocks, tb);
        let tparams = xa_air_blk_params(tblk);
        let dclean = xa_air_v_set_del_params(tparams, dout);
        let pclean = xa_air_v_set_del_params(tparams, pout);
        let ep = xa_air_v_p1_edge_params(arg_ops, tparams, dout, pout, dclean, pclean);
        let edge_d = head(ep);
        let edge_p = tail(ep);
        let old_dh = xa_sb_get(tb, din_m);
        let old_ph = xa_sb_get(tb, pin_m);
        let seen_p = (!old_dh.is_none());
        let new_d = (if seen_p.is_none() { edge_d } else { xa_air_v_set_union(tail(old_dh), edge_d, ordered_vars) });
        let new_p = (if seen_p.is_none() { edge_p } else { xa_air_v_set_union(tail(old_ph), edge_p, ordered_vars) });
        let changed = if seen_p.is_none() {
            true
        } else {
            al_or(xa_air_v_set_grew_p(tail(old_dh), new_d), || xa_air_v_set_grew_p(tail(old_ph), new_p))
        };
        let wp = (if al_truthy(&(changed)) { xa_air_v_wl_push(tb, wl, in_wl) } else { cons(wl, in_wl) });
        xa_air_v_p1_prop_edges(tail(edges), dout, pout, blocks, xa_sb_put(tb, new_d, din_m), xa_sb_put(tb, new_p, pin_m), head(wp), tail(wp), ordered_vars)
    }
}

/// Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets.
pub fn xa_air_v_p1_prop_handlers(hstates: Val, blkidx: Val, blocks: Val, din_m: Val, pin_m: Val, wl: Val, in_wl: Val, ordered_vars: Val) -> Val {
    if hstates.is_none() {
        vec![din_m, pin_m, wl, in_wl]
    } else {
        let hs = head(hstates);
        let raw = head(hs);
        let hedges = if (pairp(raw) && pairp(head(raw)) && numberp(head(head(raw)))) {
            raw
        } else {
            xa_air_v_inst_handler_edges_args(raw, blkidx, None)
        };
        let res = xa_air_v_p1_prop_edges(hedges, nth(1, hs), nth(2, hs), blocks, din_m, pin_m, wl, in_wl, ordered_vars);
        xa_air_v_p1_prop_handlers(tail(hstates), blkidx, blocks, head(res), nth(1, res), nth(2, res), nth(3, res), ordered_vars)
    }
}

/// Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks.
pub fn xa_air_v_p1_df_loop(wl: Val, in_wl: Val, blocks: Val, blkidx: Val, rstack_m: Val, din_m: Val, pin_m: Val, fn_map: Val, priv_p: Val, ordered_vars: Val) -> Val {
    if wl.is_none() {
        cons(din_m, pin_m)
    } else {
        let b = head(wl);
        let rem_wl = tail(wl);
        let rem_iwl = xa_air_v_set_del(b, in_wl);
        let rh = xa_sb_get(b, rstack_m);
        let rstk = (if rh.is_none() { None } else { tail(rh) });
        let blk = xa_air_v_blk_at(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let di = {
            let h = xa_sb_get(b, din_m);
            if h.is_none() {
                HashMap::new()
            } else {
                tail(h)
            }
        };
        let pi = {
            let h = xa_sb_get(b, pin_m);
            if h.is_none() {
                HashMap::new()
            } else {
                tail(h)
            }
        };
        let sres = xa_air_v_step_p1_insts(insts, 0, xa_air_v_ninsts(insts), rstk, di, pi, fn_map, priv_p, ordered_vars, blkidx, None, None, None, None, None);
        let orstk = head(sres);
        let dout = nth(1, sres);
        let pout = nth(2, sres);
        let hstates0 = nth(4, sres);
        let term = xa_air_blk_term(blk);
        let cf = xa_air_v_stack_catch_frame(orstk);
        let hstates = if ((!term.is_none()) &&
                (!cf.is_none()) &&
                (!(nth(1, cf)).is_none()) &&
                (xa_air_term_op(term).to_string() == "h.catch-ret")) {
            {
                let dkeys = (if (dout.is_none() || (dout.len() == 0)) { None } else { map_keys(dout) });
                cons(
                    vec![vec![vec![nth(1, cf), None, true]], dout, xa_air_v_poison_all(dkeys, dout, pout)],
                    hstates0
                )
            }
        } else {
            hstates0
        };
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let r1 = xa_air_v_p1_prop_edges(tedges, dout, pout, blocks, din_m, pin_m, rem_wl, rem_iwl, ordered_vars);
        let r2 = xa_air_v_p1_prop_handlers(hstates, blkidx, blocks, head(r1), nth(1, r1), nth(2, r1), nth(3, r1), ordered_vars);
        xa_air_v_p1_df_loop(nth(2, r2), nth(3, r2), blocks, blkidx, rstack_m, head(r2), nth(1, r2), fn_map, priv_p, ordered_vars)
    }
}

/// Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc.
pub fn xa_air_v_tailcall_safepoint_p(term: Val, fn_map: Val, priv_p: Val) -> Val {
    let opstr = xa_air_term_op(term).to_string();
    let args = xa_air_term_args(term);
    let attrs = xa_air_term_attrs(term);
    if ((opstr == "tailcall") || (opstr == "tailcall.u")) {
        let cname = xa_air_v_callee_name(args);
        if cname.is_none() {
            true
        } else {
            let callee = xa_sb_get_val(cname, fn_map);
            if callee.is_none() {
                true
            } else {
                let ceff = xa_air_fn_effects(callee);
                if ceff.is_none() {
                    None
                } else {
                    (!((ceff & 28) == 0))
                }
            }
        }
    } else if (opstr == "tailcall.clo") {
        true
    } else if (opstr == "tailcall.rt") {
        let ng = xa_air_v_get_attr(attrs, "nogc");
        let aeres = xa_air_v_attr_eff_mask(attrs, 0, None);
        if (al_truthy(&(priv_p)) && (!ng.is_none()) && (!tail(ng).is_none()) && ((tail(aeres) & 28) == 0)) {
            None
        } else {
            true
        }
    } else {
        None
    }
}

/// Emits final Rule P1 diagnostics for instructions and terminators across all blocks.
pub fn xa_air_v_p1_emit_blks(blocks: Val, b: Val, nb: Val, rpo_num: Val, rstack_m: Val, din_m: Val, pin_m: Val, blkidx: Val, fn_map: Val, priv_p: Val, ordered_vars: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let rh = xa_sb_get(b, rstack_m);
        let rstk = (if rh.is_none() { None } else { tail(rh) });
        let reach = xa_sb_has_p(b, rpo_num);
        let di = if al_truthy(&(reach)) {
            {
                let h = xa_sb_get(b, din_m);
                if h.is_none() {
                    HashMap::new()
                } else {
                    tail(h)
                }
            }
        } else {
            HashMap::new()
        };
        let pi = if al_truthy(&(reach)) {
            {
                let h = xa_sb_get(b, pin_m);
                if h.is_none() {
                    HashMap::new()
                } else {
                    tail(h)
                }
            }
        } else {
            HashMap::new()
        };
        let sres = xa_air_v_step_p1_insts(insts, 0, xa_air_v_ninsts(insts), rstk, di, pi, fn_map, priv_p, ordered_vars, blkidx, true, fn_name, bname, errs, None);
        let dout = nth(1, sres);
        let pout = nth(2, sres);
        let e1 = nth(3, sres);
        let term = xa_air_blk_term(blk);
        if term.is_none() {
            xa_air_v_p1_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, e1)
        } else {
            let tvars = xa_air_v_term_vars(term);
            let e2 = xa_air_v_check_p1_vars(tvars, pout, true, fn_name, bname, xa_air_term_src(term), e1);
            let tc_op = xa_air_term_op(term).to_string();
            let tc_known = if ((tc_op == "tailcall") || (tc_op == "tailcall.u")) {
                {
                    let cn = xa_air_v_callee_name(xa_air_term_args(term));
                    (if (!cn.is_none()) { xa_sb_has_p(cn, fn_map) } else { None })
                }
            } else {
                None
            };
            let e3 = if (tc_known.is_none() && al_truthy(&(xa_air_v_tailcall_safepoint_p(term, fn_map, priv_p)))) {
                xa_air_v_check_p1_call_ptrs(tvars, dout, true, tc_op, fn_name, bname, xa_air_term_src(term), e2)
            } else {
                e2
            };
            xa_air_v_p1_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, e3)
        }
    }
}

/// Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag.
pub fn xa_air_v_hdr_kind_tag(kind: Val) -> Val {
    if (kind == 8) {
        1
    } else if (kind == 16) {
        2
    } else if (kind == 24) {
        3
    } else if (kind == 32) {
        4
    } else if (kind == 48) {
        6
    } else {
        5
    }
}

/// Validates that an allocation header's low kind byte matches a defined heap object kind.
pub fn xa_air_v_hdr_kind_valid_p(kind: Val) -> Val {
    (
        (kind == 8) ||
        (
            (kind == 16) ||
            (
                (kind == 24) ||
                (
                    (kind == 32) ||
                    (
                        (kind == 40) ||
                        (
                            (kind == 48) ||
                            (
                                (kind == 56) ||
                                (
                                    (kind == 72) ||
                                    (
                                        (kind == 88) ||
                                        (
                                            (kind == 104) ||
                                            (
                                                (kind == 120) ||
                                                (
                                                    (kind == 136) ||
                                                    (
                                                        (kind == 152) ||
                                                        (
                                                            (kind == 168) ||
                                                            (
                                                                (kind == 176) ||
                                                                (
                                                                    (kind == 184) ||
                                                                    ((kind == 200) || ((kind == 216) || ((kind == 208) || ((kind == 232) || (kind == 248)))))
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

/// Identifies heap object header kinds that contain at least one GC-traced `val` field.
pub fn xa_air_v_hdr_kind_has_val_p(kind: Val) -> Val {
    (
        (kind == 8) ||
        (
            (kind == 24) ||
            (
                (kind == 32) ||
                (
                    (kind == 40) ||
                    (
                        (kind == 104) ||
                        (
                            (kind == 120) ||
                            ((kind == 152) || ((kind == 168) || ((kind == 176) || ((kind == 200) || (kind == 232)))))
                        )
                    )
                )
            )
        )
    )
}

/// Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind.
pub fn xa_air_v_hdr_kind_size_ok_p(kind: Val, sz: Val) -> Val {
    if (kind == 8) {
        (sz == 24)
    } else if ((kind == 40) || (kind == 72) || (kind == 216)) {
        (sz == 16)
    } else if ((kind == 168) || (kind == 176)) {
        (sz == 24)
    } else if ((kind == 24) || (kind == 200)) {
        (sz == 32)
    } else if (kind == 48) {
        (sz >= 24)
    } else if (kind == 32) {
        (sz >= 40)
    } else if (kind == 208) {
        (sz >= 56)
    } else if ((kind == 16) ||
        (kind == 56) ||
        (kind == 88) ||
        (kind == 104) ||
        (kind == 120) ||
        (kind == 136) ||
        (kind == 152) ||
        (kind == 184) ||
        (kind == 232) ||
        (kind == 248)) {
        (sz >= 16)
    } else {
        None
    }
}

/// Identifies internal runtime header kinds whose allocation is restricted to privileged modules.
pub fn xa_air_v_hdr_kind_priv_alloc_p(kind: Val) -> Val {
    (
        (kind == 24) ||
        (
            (kind == 32) ||
            ((kind == 168) || ((kind == 176) || ((kind == 200) || ((kind == 208) || (kind == 232)))))
        )
    )
}

/// Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`.
pub fn xa_air_v_hdr_kind_no_fill_p(kind: Val) -> Val {
    al_or(xa_air_v_hdr_kind_priv_alloc_p(kind), || ((kind == 120) || (kind == 152)))
}

/// Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size.
pub fn xa_air_v_hdr_range_hits_val_p(kind: Val, hsz: Val, off: Val, width: Val) -> Val {
    let end = (off + width);
    if (kind == 8) {
        ((off < 24) && (end > 8))
    } else if ((kind == 24) ||
        (kind == 40) ||
        (kind == 120) ||
        (kind == 152) ||
        (kind == 176) ||
        (kind == 200)) {
        ((off < 16) && (end > 8))
    } else if (kind == 168) {
        ((off < 24) && (end > 16))
    } else if (kind == 32) {
        ((off < hsz) && (end > 32))
    } else if ((kind == 104) || (kind == 232)) {
        ((off < hsz) && (end > 16))
    } else {
        None
    }
}

/// Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil.
pub fn xa_air_v_write_base_op(opstr: Val, args: Val) -> Val {
    if ((opstr == "l.memset") || (opstr == "l.memcpy")) {
        if pairp(args) {
            head(args)
        } else {
            None
        }
    } else if ((opstr == "l.storex") ||
        (opstr == "v.store") ||
        (opstr == "l.cas") ||
        (opstr == "l.xadd") ||
        (opstr == "l.xchg")) {
        let rem = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) {
            tail(args)
        } else {
            args
        };
        if pairp(rem) {
            head(rem)
        } else {
            None
        }
    } else {
        None
    }
}

/// Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking.
pub fn xa_air_v_seq_offs(off: Val, lim: Val, acc: Val) -> Val {
    if (off >= lim) {
        reverse(acc)
    } else {
        xa_air_v_seq_offs(al_wrap((off + 8)), lim, cons(off, acc))
    }
}

/// Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects).
pub fn xa_air_v_req_init_offsets(hdr: Val) -> Val {
    if (hdr.is_none() || (!numberp(hdr)) || (hdr < 0) || (!(al_mod(hdr, 8) == 0))) {
        None
    } else {
        let kind = al_mod(hdr, 256);
        let sz = al_div((hdr - al_mod(hdr, 256)), 256);
        if (kind == 8) {
            vec![8, 16]
        } else if (kind == 24) {
            vec![8]
        } else if (kind == 40) {
            vec![8]
        } else if (kind == 120) {
            vec![8]
        } else if (kind == 152) {
            vec![8]
        } else if (kind == 168) {
            vec![16]
        } else if (kind == 176) {
            vec![8]
        } else if (kind == 200) {
            vec![8]
        } else if (kind == 32) {
            if (sz > 4096) {
                vec![sym("fill-only")]
            } else if (sz >= 40) {
                xa_air_v_seq_offs(32, sz, None)
            } else {
                None
            }
        } else if ((kind == 104) || (kind == 232)) {
            if (sz > 4096) {
                vec![sym("fill-only")]
            } else if (sz >= 24) {
                xa_air_v_seq_offs(16, sz, None)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag.
pub fn xa_air_v_check_req_offs(req: Val, wmap: Val, any_p: Val, pname: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (al_truthy(&(any_p)) || req.is_none()) {
        errs
    } else if al_eq(head(req), sym("fill-only")) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Large variable-size val allocation ", concat(pname.to_string(), " requires l.alloc.fill before l.tag")))
    } else {
        let off = head(req);
        if (!(al_truthy(&(xa_sb_has_p(off, wmap))))) {
            xa_air_v_check_req_offs(tail(req), wmap, any_p, pname, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                "l.alloc ptr ",
                pname.to_string(),
                " missing val l.store init at offset ",
                xa_cat3(off.to_string(), " before l.tag", "")
            )))
        } else {
            xa_air_v_check_req_offs(tail(req), wmap, any_p, pname, fn_name, blk_name, src, errs)
        }
    }
}

/// Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit.
pub fn xa_air_v_emit_untagged_errs(keys: Val, untagged: Val, msg_sfx: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if keys.is_none() {
        errs
    } else {
        let k = head(keys);
        if (!(al_truthy(&(xa_sb_has_p(k, untagged))))) {
            xa_air_v_emit_untagged_errs(tail(keys), untagged, msg_sfx, fn_name, blk_name, src, errs)
        } else {
            xa_air_v_emit_untagged_errs(tail(keys), untagged, msg_sfx, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat3("l.alloc result ", k.to_string(), msg_sfx)))
        }
    }
}

/// Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement.
pub fn xa_air_v_check_alloc_imm_args(opstr: Val, args: Val, valtbl: Val, data_map: Val, priv_p: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    let a0 = (if pairp(args) { nth(0, args) } else { None });
    let a1 = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
    let a2 = if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
        nth(2, args)
    } else {
        None
    };
    let is_fill = (opstr == "l.alloc.fill");
    let fill_val_p = (if al_truthy(&(is_fill)) { xa_air_v_op_is_val_p(a2, valtbl, data_map) } else { None });
    let has_sz = al_eq(xa_air_v_op_tag(a0), sym("imm-i"));
    let sz = (if al_truthy(&(has_sz)) { xa_air_v_op_arg1(a0) } else { None });
    let e1 = if (al_truthy(&(has_sz)) && ((sz < 8) || (!(al_mod(sz, 8) == 0)))) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " constant size must be >= 8 and 8-byte aligned"))
    } else {
        errs
    };
    let has_hdr = al_eq(xa_air_v_op_tag(a1), sym("imm-i"));
    let hdr = (if al_truthy(&(has_hdr)) { xa_air_v_op_arg1(a1) } else { None });
    if has_hdr.is_none() {
        if priv_p.is_none() {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " requires constant header in unprivileged mode"))
        } else {
            e1
        }
    } else if ((hdr < 0) || (!(al_mod(hdr, 8) == 0))) {
        xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, " constant header must be >= 0 and multiple of 8"))
    } else {
        let kind = al_mod(hdr, 256);
        let hsz = al_div((hdr - kind), 256);
        let ea = if al_truthy(&(xa_air_v_hdr_kind_valid_p(kind))) {
            e1
        } else {
            xa_air_v_push_err(e1, fn_name, blk_name, src, concat(opstr, concat(" unknown header kind ", kind.to_string())))
        };
        let ea2 = if (al_truthy(&(xa_air_v_hdr_kind_valid_p(kind))) &&
                (!(al_truthy(&(xa_air_v_hdr_kind_size_ok_p(kind, hsz)))))) {
            xa_air_v_push_err(ea, fn_name, blk_name, src, xa_cat4(opstr, " header kind ", kind.to_string(), concat(" invalid size ", hsz.to_string())))
        } else {
            ea
        };
        let eb = (if (al_truthy(&(has_sz)) && (!(hsz == sz))) { xa_air_v_push_err(ea2, fn_name, blk_name, src, xa_cat4(
            opstr,
            " header size ",
            hsz.to_string(),
            concat(" does not match alloc size ", sz.to_string())
        )) } else { (if (has_sz.is_none() && priv_p.is_none()) { xa_air_v_push_err(ea2, fn_name, blk_name, src, concat(opstr, " with constant header requires matching constant size")) } else { ea2 }) });
        let ec = (if (priv_p.is_none() && al_truthy(&(xa_air_v_hdr_kind_priv_alloc_p(kind)))) { xa_air_v_push_err(eb, fn_name, blk_name, src, xa_cat4(opstr, " on header kind ", kind.to_string(), " requires privileged module")) } else { (if (priv_p.is_none() && al_truthy(&(is_fill)) && al_truthy(&(xa_air_v_hdr_kind_no_fill_p(kind)))) { xa_air_v_push_err(eb, fn_name, blk_name, src, concat("l.alloc.fill not allowed on mixed-layout header kind ", kind.to_string())) } else { eb }) });
        if (al_truthy(&(is_fill)) &&
            (!al_truthy(&(fill_val_p))) &&
            (al_truthy(&(xa_air_v_hdr_kind_has_val_p(kind))) || (!xa_air_v_req_init_offsets(hdr).is_none()))) {
            xa_air_v_push_err(ec, fn_name, blk_name, src, concat("l.alloc.fill on GC-scanned header kind ", concat(kind.to_string(), " requires tagged val fill operand")))
        } else if (priv_p.is_none() &&
            al_truthy(&(is_fill)) &&
            al_truthy(&(fill_val_p)) &&
            (!al_truthy(&(xa_air_v_hdr_kind_has_val_p(kind))))) {
            xa_air_v_push_err(ec, fn_name, blk_name, src, concat("l.alloc.fill with tagged val fill not allowed on raw header kind ", kind.to_string()))
        } else {
            ec
        }
    }
}

/// Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores.
pub fn xa_air_v_check_untagged_store(opstr: Val, args: Val, st: Val, valtbl: Val, data_map: Val, priv_p: Val, fn_name: Val, blk_name: Val, src: Val, emit_p: Val, errs: Val) -> Val {
    let mops = xa_air_v_mem_operands(args);
    let mty = nth(0, mops);
    let off_op = nth(2, mops);
    let val_op = nth(3, mops);
    let vty = xa_air_v_op_type(val_op, valtbl);
    let val_store_ok = if al_truthy(&(if (opstr == "l.store.wb") {
            true
        } else {
            (if mty.is_none() { true } else { xa_air_v_type_is_p(mty, "val") })
        })) {
        xa_air_v_op_is_val_p(val_op, valtbl, data_map)
    } else {
        None
    };
    let hdr = head(st);
    let wmap = nth(1, st);
    let pref = nth(2, st);
    let has_hdr = (numberp(hdr) && ((hdr >= 0) && (al_mod(hdr, 8) == 0)));
    let kind = (if al_truthy(&(has_hdr)) { al_mod(hdr, 256) } else { -1 });
    let hsz = (if al_truthy(&(has_hdr)) { al_div((hdr - kind), 256) } else { 0 });
    let tb = (if (!mty.is_none()) { xa_air_type_bytes(mty) } else { (if (!vty.is_none()) { xa_air_type_bytes(vty) } else { 8 }) });
    let sw = (if (tb > 0) { tb } else { 8 });
    if (!(al_eq(xa_air_v_op_tag(off_op), sym("imm-i")))) {
        let e1 = if (al_truthy(&(emit_p)) && priv_p.is_none()) {
            xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " to untagged l.alloc ptr requires constant offset"))
        } else {
            errs
        };
        cons(st, e1)
    } else {
        let off = xa_air_v_op_arg1(off_op);
        if (priv_p.is_none() && al_truthy(&(has_hdr)) && ((off < 8) || ((off + sw) > hsz))) {
            let e1 = if al_truthy(&(emit_p)) {
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to untagged l.alloc ptr offset ", off.to_string(), " out of payload bounds"))
            } else {
                errs
            };
            cons(st, e1)
        } else if (al_truthy(&(has_hdr)) && al_truthy(&(xa_air_v_hdr_range_hits_val_p(kind, hsz, off, sw)))) {
            if (al_truthy(&(val_store_ok)) && (sw == 8) && (al_mod(off, 8) == 0)) {
                cons(vec![hdr, xa_sb_put(off, true, wmap), pref], errs)
            } else {
                let e1 = if (al_truthy(&(emit_p)) && priv_p.is_none()) {
                    xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                        opstr,
                        " non-val or unaligned write to GC-scanned offset ",
                        off.to_string(),
                        " of untagged l.alloc ptr"
                    ))
                } else {
                    errs
                };
                cons(vec![hdr, xa_air_v_set_del(off, wmap), pref], e1)
            }
        } else if (priv_p.is_none() && al_truthy(&(has_hdr)) && (kind == 104) && (off < 16)) {
            if ((off == 8) &&
                (sw == 8) &&
                al_truthy(&(xa_air_v_type_is_p(vty, "i64"))) &&
                al_eq(xa_air_v_op_tag(val_op), sym("imm-i")) &&
                (xa_air_v_op_arg1(val_op) >= 0) &&
                (xa_air_v_op_arg1(val_op) <= al_div((hsz - 16), 8))) {
                cons(vec![hdr, xa_sb_put(sym("vec-len-ok"), true, wmap), pref], errs)
            } else {
                let e1 = if al_truthy(&(emit_p)) {
                    xa_air_v_push_err(errs, fn_name, blk_name, src, concat(opstr, " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8"))
                } else {
                    errs
                };
                cons(vec![hdr, xa_air_v_set_del(sym("vec-len-ok"), wmap), pref], e1)
            }
        } else if al_truthy(&(val_store_ok)) {
            cons(vec![hdr, xa_sb_put(off, true, wmap), pref], errs)
        } else {
            cons(st, errs)
        }
    }
}

/// Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety.
pub fn xa_air_v_step_alloc_insts(insts: Val, i: Val, n: Val, rstk: Val, untagged: Val, valtbl: Val, data_map: Val, fn_map: Val, priv_p: Val, ordered_vars: Val, emit_p: Val, fn_name: Val, blk_name: Val, errs: Val) -> Val {
    if (i >= n) {
        vec![rstk, untagged, errs]
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        let opstr = op.to_string();
        let args = xa_air_inst_args(inst);
        let dsts = xa_air_inst_dsts(inst);
        let src = xa_air_inst_src(inst);
        let flags = xa_air_v_op_flags(xa_air_op_info(op));
        let sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p);
        if ((opstr == "l.alloc") || (opstr == "l.alloc.fill")) {
            let e0 = if al_truthy(&(emit_p)) {
                xa_air_v_check_alloc_imm_args(opstr, args, valtbl, data_map, priv_p, fn_name, blk_name, src, errs)
            } else {
                errs
            };
            let e1 = if (al_truthy(&(emit_p)) && (untagged.len() > 0)) {
                xa_air_v_emit_untagged_errs(ordered_vars, untagged, " not tagged with l.tag before safepoint", fn_name, blk_name, src, e0)
            } else {
                e0
            };
            let u1 = (if al_truthy(&(sp_p)) { HashMap::new() } else { untagged });
            let hdr = if (pairp(args) && pairp(tail(args)) && al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
                xa_air_v_op_arg1(nth(1, args))
            } else {
                None
            };
            let prefilled = if (opstr == "l.alloc.fill") {
                if pairp(args) {
                    if pairp(tail(args)) {
                        if pairp(tail(tail(args))) {
                            xa_air_v_op_is_val_p(nth(2, args), valtbl, data_map)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let u2 = if pairp(dsts) {
                xa_sb_put(xa_air_v_dst_name(head(dsts)), vec![hdr, HashMap::new(), prefilled], u1)
            } else {
                u1
            };
            xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u2, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)
        } else if ((opstr == "l.store") ||
            (opstr == "l.store.rel") ||
            (opstr == "l.store.sc") ||
            (opstr == "l.store.wb")) {
            let mops = xa_air_v_mem_operands(args);
            let base_op = nth(1, mops);
            let bnm = (if al_eq(xa_air_v_op_tag(base_op), sym("var")) { xa_air_v_op_arg1(base_op) } else { None });
            let st = (if bnm.is_none() { None } else { xa_sb_get_val(bnm, untagged) });
            if st.is_none() {
                xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, untagged, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, errs)
            } else {
                let sr = xa_air_v_check_untagged_store(opstr, args, st, valtbl, data_map, priv_p, fn_name, blk_name, src, emit_p, errs);
                let u1 = xa_sb_put(bnm, head(sr), untagged);
                xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, tail(sr))
            }
        } else if (opstr == "l.tag") {
            let p_op = (if pairp(args) { head(args) } else { None });
            let t_op = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
            let pname = (if al_eq(xa_air_v_op_tag(p_op), sym("var")) { xa_air_v_op_arg1(p_op) } else { None });
            let st = (if pname.is_none() { None } else { xa_sb_get_val(pname, untagged) });
            let e1 = if (emit_p.is_none() || st.is_none()) {
                errs
            } else {
                {
                    let hdr = head(st);
                    let e_tag = if (numberp(hdr) &&
                            (hdr >= 0) &&
                            (al_mod(hdr, 8) == 0) &&
                            al_eq(xa_air_v_op_tag(t_op), sym("imm-i"))) {
                        {
                            let kind = al_mod(hdr, 256);
                            let exp_tg = xa_air_v_hdr_kind_tag(kind);
                            let got_tg = xa_air_v_op_arg1(t_op);
                            if (got_tg == exp_tg) {
                                errs
                            } else {
                                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                                    "l.tag tag ",
                                    got_tg.to_string(),
                                    " does not match header kind ",
                                    kind.to_string(),
                                    concat(" (expected ", concat(exp_tg.to_string(), ")"))
                                ))
                            }
                        }
                    } else {
                        errs
                    };
                    let e_vlen = if (priv_p.is_none() &&
                            numberp(hdr) &&
                            (hdr >= 0) &&
                            (al_mod(hdr, 8) == 0) &&
                            (al_mod(hdr, 256) == 104) &&
                            (!(al_truthy(&(xa_sb_has_p(sym("vec-len-ok"), nth(1, st))))))) {
                        xa_air_v_push_err(e_tag, fn_name, blk_name, src, concat("vec allocation ", concat(pname.to_string(), " missing valid i64 length store at offset 8 before l.tag")))
                    } else {
                        e_tag
                    };
                    let req = (if al_truthy(&(nth(2, st))) { None } else { xa_air_v_req_init_offsets(hdr) });
                    xa_air_v_check_req_offs(req, nth(1, st), nth(2, st), pname, fn_name, blk_name, src, e_vlen)
                }
            };
            let u1 = (if pname.is_none() { untagged } else { xa_air_v_set_del(pname, untagged) });
            xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)
        } else {
            let wbase = if (al_truthy(&(emit_p)) && priv_p.is_none()) {
                xa_air_v_write_base_op(opstr, args)
            } else {
                None
            };
            let e0 = if ((!wbase.is_none()) &&
                    al_eq(xa_air_v_op_tag(wbase), sym("var")) &&
                    al_truthy(&(xa_sb_has_p(xa_air_v_op_arg1(wbase), untagged)))) {
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat3("Illegal ", opstr, " on untagged l.alloc ptr before l.tag"))
            } else {
                errs
            };
            let is_ce = ((!((flags & 128) == 0)) || (opstr == "h.catch.enter"));
            let in_catch = (!xa_air_v_stack_catch_frame(rstk).is_none());
            let is_catch_call = (if al_truthy(&(in_catch)) { xa_air_v_any_call_op_p(opstr) } else { None });
            let e1 = if (al_truthy(&(emit_p)) &&
                    (al_truthy(&(sp_p)) || al_truthy(&(is_ce)) || al_truthy(&(is_catch_call))) &&
                    (untagged.len() > 0)) {
                xa_air_v_emit_untagged_errs(ordered_vars, untagged, if (al_truthy(&(is_ce)) || al_truthy(&(is_catch_call))) {
                    " not tagged with l.tag before catch handler edge"
                } else {
                    " not tagged with l.tag before safepoint"
                }, fn_name, blk_name, src, e0)
            } else {
                e0
            };
            let nr = (if al_truthy(&(is_ce)) { cons(vec![sym("catch"), None, 0, 0], rstk) } else { (if ((!((flags & 256) == 0)) || (opstr == "h.catch.exit")) { if (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch"))) {
                tail(rstk)
            } else {
                rstk
            } } else { (if ((!((flags & 32) == 0)) || (opstr == "h.arena.enter")) { cons(sym("arena"), rstk) } else { (if ((!((flags & 64) == 0)) || (opstr == "h.arena.exit")) { (if (pairp(rstk) && al_eq(head(rstk), sym("arena"))) { tail(rstk) } else { rstk }) } else { rstk }) }) }) });
            let u1 = (if al_truthy(&(sp_p)) { HashMap::new() } else { xa_air_v_set_del_dsts(dsts, untagged) });
            xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, nr, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)
        }
    }
}

/// Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven.
pub fn xa_air_v_alloc_merge_wmap_loop(offs: Val, w1: Val, w2: Val, acc: Val) -> Val {
    if offs.is_none() {
        acc
    } else {
        let off = head(offs);
        if (al_truthy(&(xa_sb_has_p(off, w1))) && al_truthy(&(xa_sb_has_p(off, w2)))) {
            xa_air_v_alloc_merge_wmap_loop(tail(offs), w1, w2, xa_sb_put(off, true, acc))
        } else {
            xa_air_v_alloc_merge_wmap_loop(tail(offs), w1, w2, acc)
        }
    }
}

/// Tests equality between two initialized-offset sets for allocation dataflow convergence.
pub fn xa_air_v_alloc_wmap_eq_p(w1: Val, w2: Val) -> Val {
    let n1 = w1.len();
    let n2 = w2.len();
    if (!(n1 == n2)) {
        None
    } else if (n1 == 0) {
        true
    } else {
        ((xa_air_v_alloc_merge_wmap_loop(map_keys(w1), w1, w2, HashMap::new())).len() == n1)
    }
}

/// Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join.
pub fn xa_air_v_alloc_merge_one(st1: Val, st2: Val) -> Val {
    let hdr = (if (head(st1) == head(st2)) { head(st1) } else { None });
    let w1 = nth(1, st1);
    let w2 = nth(1, st2);
    let w = xa_air_v_alloc_merge_wmap_loop(map_keys(w1), w1, w2, HashMap::new());
    let anyp = (if al_truthy(&(nth(2, st1))) { nth(2, st2) } else { None });
    vec![hdr, w, anyp]
}

/// Joins two untagged-allocation maps at a merge point, combining records for shared pointers.
pub fn xa_air_v_alloc_merge_loop(keys: Val, u1: Val, u2: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let s1 = xa_sb_get_val(k, u1);
        let s2 = xa_sb_get_val(k, u2);
        if (s1.is_none() && s2.is_none()) {
            xa_air_v_alloc_merge_loop(tail(keys), u1, u2, acc)
        } else if s1.is_none() {
            xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, s2, acc))
        } else if s2.is_none() {
            xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, s1, acc))
        } else {
            xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, xa_air_v_alloc_merge_one(s1, s2), acc))
        }
    }
}

/// Checks key-by-key equality between two untagged-allocation tracking maps of equal size.
pub fn xa_air_v_alloc_eq_loop(keys: Val, u1: Val, u2: Val) -> Val {
    if keys.is_none() {
        true
    } else {
        let k = head(keys);
        let s1 = xa_sb_get_val(k, u1);
        let s2 = xa_sb_get_val(k, u2);
        if (s1.is_none() && s2.is_none()) {
            xa_air_v_alloc_eq_loop(tail(keys), u1, u2)
        } else if (s1.is_none() || s2.is_none()) {
            None
        } else {
            if ((head(s1) == head(s2)) &&
                (nth(2, s1) == nth(2, s2)) &&
                al_truthy(&(xa_air_v_alloc_wmap_eq_p(nth(1, s1), nth(1, s2))))) {
                xa_air_v_alloc_eq_loop(tail(keys), u1, u2)
            } else {
                None
            }
        }
    }
}

/// Tests whether two untagged-allocation maps are identical for fixpoint termination.
pub fn xa_air_v_alloc_eq_p(u1: Val, u2: Val, ordered_vars: Val) -> Val {
    let n1 = (if u1.is_none() { 0 } else { u1.len() });
    let n2 = (if u2.is_none() { 0 } else { u2.len() });
    if (!(n1 == n2)) {
        None
    } else if (n1 == 0) {
        true
    } else {
        xa_air_v_alloc_eq_loop(map_keys(u1), u1, u2)
    }
}

/// Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters.
pub fn xa_air_v_alloc_edge_params(arg_ops: Val, params: Val, uout: Val, acc: Val) -> Val {
    if (arg_ops.is_none() || params.is_none()) {
        acc
    } else {
        let aop = head(arg_ops);
        let pname = xa_air_v_param_name(head(params));
        if al_eq(xa_air_v_op_tag(aop), sym("var")) {
            let st = xa_sb_get_val(xa_air_v_op_arg1(aop), uout);
            if st.is_none() {
                xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, acc)
            } else {
                xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, xa_sb_put(pname, st, acc))
            }
        } else {
            xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, acc)
        }
    }
}

/// Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes.
pub fn xa_air_v_alloc_prop_edges(edges: Val, uout: Val, blocks: Val, uin_m: Val, wl: Val, in_wl: Val, ordered_vars: Val) -> Val {
    if edges.is_none() {
        vec![uin_m, wl, in_wl]
    } else {
        let ed = head(edges);
        let tb = head(ed);
        let arg_ops = nth(1, ed);
        let tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb));
        let uclean = xa_air_v_set_del_params(tparams, uout);
        let edge_u = xa_air_v_alloc_edge_params(arg_ops, tparams, uout, uclean);
        let old_h = xa_sb_get(tb, uin_m);
        let new_u = (if old_h.is_none() { edge_u } else { (if (tail(old_h).is_none() || (tail(old_h).len() == 0)) { edge_u } else { (if (edge_u.is_none() || (edge_u.len() == 0)) { tail(old_h) } else { xa_air_v_alloc_merge_loop(map_keys(edge_u), tail(old_h), edge_u, tail(old_h)) }) }) });
        let changed = (old_h.is_none() || (!(al_truthy(&(xa_air_v_alloc_eq_p(tail(old_h), new_u, ordered_vars))))));
        let wp = (if al_truthy(&(changed)) { xa_air_v_wl_push(tb, wl, in_wl) } else { cons(wl, in_wl) });
        xa_air_v_alloc_prop_edges(tail(edges), uout, blocks, xa_sb_put(tb, new_u, uin_m), head(wp), tail(wp), ordered_vars)
    }
}

/// Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks.
pub fn xa_air_v_alloc_df_loop(wl: Val, in_wl: Val, blocks: Val, blkidx: Val, rstack_m: Val, uin_m: Val, valtbl: Val, data_map: Val, fn_map: Val, priv_p: Val, ordered_vars: Val) -> Val {
    if wl.is_none() {
        uin_m
    } else {
        let b = head(wl);
        let rem_wl = tail(wl);
        let rem_iwl = xa_air_v_set_del(b, in_wl);
        let rh = xa_sb_get(b, rstack_m);
        let rstk = (if rh.is_none() { None } else { tail(rh) });
        let blk = xa_air_v_blk_at(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ui = {
            let h = xa_sb_get(b, uin_m);
            if h.is_none() {
                HashMap::new()
            } else {
                tail(h)
            }
        };
        let sres = xa_air_v_step_alloc_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ui, valtbl, data_map, fn_map, priv_p, ordered_vars, None, None, None, None);
        let uout = nth(1, sres);
        let term = xa_air_blk_term(blk);
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let r1 = xa_air_v_alloc_prop_edges(tedges, uout, blocks, uin_m, rem_wl, rem_iwl, ordered_vars);
        xa_air_v_alloc_df_loop(nth(1, r1), nth(2, r1), blocks, blkidx, rstack_m, head(r1), valtbl, data_map, fn_map, priv_p, ordered_vars)
    }
}

/// Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden.
pub fn xa_air_v_alloc_exit_term_p(top: Val) -> Val {
    if (top == "ret") {
        true
    } else {
        if (top == "trap") {
            true
        } else {
            (if (top == "h.catch-ret") { true } else { xa_air_v_tailcall_op_p(top) })
        }
    }
}

/// Emits final allocation-initialization and untagged-pointer diagnostics across all blocks.
pub fn xa_air_v_alloc_emit_blks(blocks: Val, b: Val, nb: Val, rpo_num: Val, rstack_m: Val, uin_m: Val, valtbl: Val, data_map: Val, fn_map: Val, priv_p: Val, ordered_vars: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let rh = xa_sb_get(b, rstack_m);
        let rstk = (if rh.is_none() { None } else { tail(rh) });
        let ui = if (!(al_truthy(&(xa_sb_has_p(b, rpo_num))))) {
            HashMap::new()
        } else {
            {
                let h = xa_sb_get(b, uin_m);
                if h.is_none() {
                    HashMap::new()
                } else {
                    tail(h)
                }
            }
        };
        let sres = xa_air_v_step_alloc_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ui, valtbl, data_map, fn_map, priv_p, ordered_vars, true, fn_name, bname, errs);
        let uout = nth(1, sres);
        let e1 = nth(2, sres);
        let term = xa_air_blk_term(blk);
        if ((!term.is_none()) &&
            al_truthy(&(xa_air_v_alloc_exit_term_p(xa_air_term_op(term).to_string()))) &&
            (uout.len() > 0)) {
            xa_air_v_alloc_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, xa_air_v_emit_untagged_errs(ordered_vars, uout, concat(" not tagged with l.tag before ", xa_air_term_op(term).to_string()), fn_name, bname, xa_air_term_src(term), e1))
        } else {
            xa_air_v_alloc_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, e1)
        }
    }
}

/// Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters.
pub fn xa_air_v_seed_ptr_params(params: Val, valtbl: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p);
        let vty = xa_air_v_val_type(nm, valtbl);
        let nacc = if (al_truthy(&(xa_air_v_type_is_p(ty, "ptr"))) || al_truthy(&(xa_air_v_type_is_p(vty, "ptr")))) {
            xa_sb_put(nm, true, acc)
        } else {
            acc
        };
        xa_air_v_seed_ptr_params(tail(params), valtbl, nacc)
    }
}

/// Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags.
pub fn xa_air_v_check_p1_and_alloc_ext(fn_: Val, rpo_num: Val, rstack_m: Val, data_map: Val, fn_map: Val, priv_p: Val, ordered_vars: Val, do_p1: Val, do_alloc: Val, errs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let blkidx = xa_air_fn_blkidx(fn_);
    let valtbl = xa_air_fn_valtbl(fn_);
    let fn_name = xa_air_fn_name(fn_);
    let e1 = if do_p1.is_none() {
        errs
    } else {
        {
            let p1_b0_in0 = xa_air_v_seed_ptr_params(xa_air_fn_params(fn_), valtbl, HashMap::new());
            let p1_b0_in = if (nb > 0) {
                xa_air_v_seed_ptr_params(xa_air_blk_params(xa_air_v_blk_at(blocks, 0)), valtbl, p1_b0_in0)
            } else {
                p1_b0_in0
            };
            let p1res = xa_air_v_p1_df_loop(vec![0], xa_sb_put(0, true, HashMap::new()), blocks, blkidx, rstack_m, xa_sb_put(0, p1_b0_in, HashMap::new()), xa_sb_put(0, HashMap::new(), HashMap::new()), fn_map, priv_p, ordered_vars);
            xa_air_v_p1_emit_blks(blocks, 0, nb, rpo_num, rstack_m, head(p1res), tail(p1res), blkidx, fn_map, priv_p, ordered_vars, fn_name, errs)
        }
    };
    if do_alloc.is_none() {
        e1
    } else {
        let uin_m = xa_air_v_alloc_df_loop(vec![0], xa_sb_put(0, true, HashMap::new()), blocks, blkidx, rstack_m, xa_sb_put(0, HashMap::new(), HashMap::new()), valtbl, data_map, fn_map, priv_p, ordered_vars);
        xa_air_v_alloc_emit_blks(blocks, 0, nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, e1)
    }
}

/// Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function.
pub fn xa_air_v_check_p1_and_alloc(fn_: Val, rpo_num: Val, rstack_m: Val, fn_map: Val, priv_p: Val, ordered_vars: Val, errs: Val) -> Val {
    xa_air_v_check_p1_and_alloc_ext(fn_, rpo_num, rstack_m, HashMap::new(), fn_map, priv_p, ordered_vars, true, true, errs)
}

/// Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op.
pub fn xa_air_v_var_consumed_p(vn: Val, consumed: Val, valtbl: Val, blocks: Val) -> Val {
    let root = xa_air_v_refine_root(vn, valtbl, blocks, HashMap::new(), 0);
    al_or(xa_sb_has_p(vn, consumed), || xa_sb_has_p(root, consumed))
}

/// Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op.
pub fn xa_air_v_check_consumed_vars(vars: Val, consumed: Val, valtbl: Val, blocks: Val, emit_p: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if (emit_p.is_none() || vars.is_none()) {
        errs
    } else {
        let vn = head(vars);
        if (xa_air_v_var_consumed_p(vn, consumed, valtbl, blocks)).is_none() {
            xa_air_v_check_consumed_vars(tail(vars), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs)
        } else {
            xa_air_v_check_consumed_vars(tail(vars), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Use of consumed value ", concat(vn.to_string(), " after reuse op"))))
        }
    }
}

/// Increments root SSA use counts for each variable operand after resolving through h.refine chains.
pub fn xa_air_v_inc_use_vars(vars: Val, valtbl: Val, blocks: Val, uses_m: Val) -> Val {
    if vars.is_none() {
        uses_m
    } else {
        let root = xa_air_v_refine_root(head(vars), valtbl, blocks, HashMap::new(), 0);
        let cur = xa_sb_get_val(root, uses_m);
        let nuses = xa_sb_put(root, (if cur.is_none() { 1 } else { al_wrap((cur + 1)) }), uses_m);
        xa_air_v_inc_use_vars(tail(vars), valtbl, blocks, nuses)
    }
}

/// Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks.
pub fn xa_air_v_count_uses_insts(insts: Val, i: Val, n: Val, valtbl: Val, blocks: Val, uses_m: Val) -> Val {
    if (i >= n) {
        uses_m
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let opstr = xa_air_inst_op(inst).to_string();
        let nuses = if (opstr == "h.refine") {
            uses_m
        } else {
            xa_air_v_inc_use_vars(xa_air_v_inst_vars(inst), valtbl, blocks, uses_m)
        };
        xa_air_v_count_uses_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nuses)
    }
}

/// Computes total root SSA use counts across all blocks' instructions and terminators in a function.
pub fn xa_air_v_count_fn_uses(blocks: Val, b: Val, nb: Val, valtbl: Val, uses_m: Val) -> Val {
    if (b >= nb) {
        uses_m
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let u1 = xa_air_v_count_uses_insts(insts, 0, xa_air_v_ninsts(insts), valtbl, blocks, uses_m);
        let term = xa_air_blk_term(blk);
        let u2 = if term.is_none() {
            u1
        } else {
            xa_air_v_inc_use_vars(xa_air_v_term_vars(term), valtbl, blocks, u1)
        };
        xa_air_v_count_fn_uses(blocks, al_wrap((b + 1)), nb, valtbl, u2)
    }
}

/// Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots.
pub fn xa_air_v_step_consume_insts(insts: Val, i: Val, n: Val, rstk: Val, consumed: Val, valtbl: Val, blocks: Val, blkidx: Val, uses_m: Val, emit_p: Val, fn_name: Val, blk_name: Val, errs: Val, houts: Val) -> Val {
    if (i >= n) {
        vec![rstk, consumed, errs, houts]
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(inst);
        let opstr = op.to_string();
        let flags = xa_air_v_op_flags(xa_air_op_info(op));
        let args = xa_air_inst_args(inst);
        let dsts = xa_air_inst_dsts(inst);
        let src = xa_air_inst_src(inst);
        let e1 = xa_air_v_check_consumed_vars(xa_air_v_inst_vars(inst), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs);
        let is_cons = xa_air_v_is_consuming_p(inst);
        let cargs = if (((opstr == "call.rt") ||
                    (opstr == "tailcall.rt") ||
                    (opstr == "call") ||
                    (opstr == "call.u") ||
                    (opstr == "tailcall")) &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            tail(args)
        } else {
            args
        };
        let e2 = if (al_truthy(&(emit_p)) && al_truthy(&(is_cons))) {
            if (pairp(cargs) && al_eq(xa_air_v_op_tag(head(cargs)), sym("var"))) {
                {
                    let xnm = xa_air_v_op_arg1(head(cargs));
                    let ea = if (al_truthy(&(xa_air_v_chain_has_fact_loop(xnm, "unique", valtbl, blocks, HashMap::new(), 0))) &&
                            (xa_air_v_val_const_origin_loop(xnm, valtbl, blocks, HashMap::new(), 0)).is_none()) {
                        e1
                    } else {
                        xa_air_v_push_err(e1, fn_name, blk_name, src, concat("Consuming reuse op requires unique non-constant operand on ", xnm.to_string()))
                    };
                    let rest_vars = xa_air_v_collect_vars_wl(tail(cargs), None);
                    let eb = if al_truthy(&(xa_air_v_in_list_p(xnm, rest_vars))) {
                        xa_air_v_push_err(ea, fn_name, blk_name, src, concat("Consumed value ", concat(xnm.to_string(), " reused in same instruction args")))
                    } else {
                        ea
                    };
                    let root = xa_air_v_refine_root(xnm, valtbl, blocks, HashMap::new(), 0);
                    let uc = {
                        let u = xa_sb_get_val(root, uses_m);
                        if u.is_none() {
                            0
                        } else {
                            u
                        }
                    };
                    if (uc > 1) {
                        xa_air_v_push_err(eb, fn_name, blk_name, src, concat("Consuming reuse op requires single-use unique operand on ", concat(xnm.to_string(), concat(" (uses=", concat(uc.to_string(), ")")))))
                    } else {
                        eb
                    }
                }
            } else {
                xa_air_v_push_err(e1, fn_name, blk_name, src, "Consuming reuse op requires var as first operand")
            }
        } else {
            e1
        };
        let c1 = xa_air_v_set_del_dsts(dsts, consumed);
        let c2 = if (al_truthy(&(is_cons)) && pairp(cargs) && al_eq(xa_air_v_op_tag(head(cargs)), sym("var"))) {
            {
                let xnm = xa_air_v_op_arg1(head(cargs));
                let root = xa_air_v_refine_root(xnm, valtbl, blocks, HashMap::new(), 0);
                xa_sb_put(root, true, xa_sb_put(xnm, true, c1))
            }
        } else {
            c1
        };
        let cf = xa_air_v_stack_catch_frame(rstk);
        let nh1 = if ((!cf.is_none()) && (!(nth(1, cf)).is_none()) && al_truthy(&(xa_air_v_any_call_op_p(opstr)))) {
            cons(vec![vec![vec![nth(1, cf), None, true]], c2], houts)
        } else {
            houts
        };
        if ((!((flags & 128) == 0)) || (opstr == "h.catch.enter")) {
            let hes = xa_air_v_inst_handler_edges_args(args, blkidx, None);
            let hid = (if pairp(hes) { head(head(hes)) } else { None });
            xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, cons(vec![sym("catch"), hid, 0, 0], rstk), c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, cons(vec![hes, c2], nh1))
        } else if ((!((flags & 256) == 0)) || (opstr == "h.catch.exit")) {
            let nr = if (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch"))) {
                tail(rstk)
            } else {
                rstk
            };
            xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, nr, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        } else if ((!((flags & 32) == 0)) || (opstr == "h.arena.enter")) {
            xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, cons(sym("arena"), rstk), c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        } else if ((!((flags & 64) == 0)) || (opstr == "h.arena.exit")) {
            let nr = (if (pairp(rstk) && al_eq(head(rstk), sym("arena"))) { tail(rstk) } else { rstk });
            xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, nr, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        } else {
            xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, rstk, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        }
    }
}

/// Propagates consumed-value status from CFG edge arguments to successor block parameters.
pub fn xa_air_v_consume_edge_params(arg_ops: Val, params: Val, cout: Val, valtbl: Val, blocks: Val, acc: Val) -> Val {
    if (arg_ops.is_none() || params.is_none()) {
        acc
    } else {
        let aop = head(arg_ops);
        let pname = xa_air_v_param_name(head(params));
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) &&
            al_truthy(&(xa_air_v_var_consumed_p(xa_air_v_op_arg1(aop), cout, valtbl, blocks)))) {
            xa_air_v_consume_edge_params(tail(arg_ops), tail(params), cout, valtbl, blocks, xa_sb_put(pname, true, acc))
        } else {
            xa_air_v_consume_edge_params(tail(arg_ops), tail(params), cout, valtbl, blocks, acc)
        }
    }
}

/// Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth.
pub fn xa_air_v_consume_prop(edges: Val, cout: Val, blocks: Val, cin_m: Val, wl: Val, in_wl: Val, valtbl: Val, ordered_vars: Val) -> Val {
    if edges.is_none() {
        vec![cin_m, wl, in_wl]
    } else {
        let ed = head(edges);
        let tb = head(ed);
        let arg_ops = nth(1, ed);
        let tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb));
        let cclean = xa_air_v_set_del_params(tparams, cout);
        let edge_c = xa_air_v_consume_edge_params(arg_ops, tparams, cout, valtbl, blocks, cclean);
        let old_h = xa_sb_get(tb, cin_m);
        let new_c = (if old_h.is_none() { edge_c } else { xa_air_v_set_union(tail(old_h), edge_c, ordered_vars) });
        let changed = (if old_h.is_none() { true } else { xa_air_v_set_grew_p(tail(old_h), new_c) });
        let wp = (if al_truthy(&(changed)) { xa_air_v_wl_push(tb, wl, in_wl) } else { cons(wl, in_wl) });
        xa_air_v_consume_prop(tail(edges), cout, blocks, xa_sb_put(tb, new_c, cin_m), head(wp), tail(wp), valtbl, ordered_vars)
    }
}

/// Propagates mid-block consumed sets to catch handler targets along exception edges.
pub fn xa_air_v_consume_prop_handlers(houts: Val, blocks: Val, cin_m: Val, wl: Val, in_wl: Val, valtbl: Val, ordered_vars: Val) -> Val {
    if houts.is_none() {
        vec![cin_m, wl, in_wl]
    } else {
        let ho = head(houts);
        let res = xa_air_v_consume_prop(head(ho), nth(1, ho), blocks, cin_m, wl, in_wl, valtbl, ordered_vars);
        xa_air_v_consume_prop_handlers(tail(houts), blocks, head(res), nth(1, res), nth(2, res), valtbl, ordered_vars)
    }
}

/// Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks.
pub fn xa_air_v_consume_df_loop(wl: Val, in_wl: Val, blocks: Val, blkidx: Val, rstack_m: Val, cin_m: Val, valtbl: Val, ordered_vars: Val) -> Val {
    if wl.is_none() {
        cin_m
    } else {
        let b = head(wl);
        let rem_wl = tail(wl);
        let rem_iwl = xa_air_v_set_del(b, in_wl);
        let rh = xa_sb_get(b, rstack_m);
        let rstk = (if rh.is_none() { None } else { tail(rh) });
        let blk = xa_air_v_blk_at(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ci = {
            let h = xa_sb_get(b, cin_m);
            if h.is_none() {
                HashMap::new()
            } else {
                tail(h)
            }
        };
        let sres = xa_air_v_step_consume_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ci, valtbl, blocks, blkidx, None, None, None, None, None, None);
        let orstk = head(sres);
        let cout = nth(1, sres);
        let houts0 = nth(3, sres);
        let term = xa_air_blk_term(blk);
        let cf = xa_air_v_stack_catch_frame(orstk);
        let houts = if ((!term.is_none()) &&
                (!cf.is_none()) &&
                (!(nth(1, cf)).is_none()) &&
                (xa_air_term_op(term).to_string() == "h.catch-ret")) {
            cons(vec![vec![vec![nth(1, cf), None, true]], cout], houts0)
        } else {
            houts0
        };
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let p1 = xa_air_v_consume_prop(tedges, cout, blocks, cin_m, rem_wl, rem_iwl, valtbl, ordered_vars);
        let p2 = xa_air_v_consume_prop_handlers(houts, blocks, head(p1), nth(1, p1), nth(2, p1), valtbl, ordered_vars);
        xa_air_v_consume_df_loop(nth(1, p2), nth(2, p2), blocks, blkidx, rstack_m, head(p2), valtbl, ordered_vars)
    }
}

/// Emits final use-after-consume and reuse-precondition diagnostics across all blocks.
pub fn xa_air_v_consume_emit_blks(blocks: Val, b: Val, nb: Val, rpo_num: Val, rstack_m: Val, cin_m: Val, valtbl: Val, blkidx: Val, uses_m: Val, fn_name: Val, errs: Val) -> Val {
    if (b >= nb) {
        errs
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let rh = xa_sb_get(b, rstack_m);
        let rstk = (if rh.is_none() { None } else { tail(rh) });
        let ci = if (!(al_truthy(&(xa_sb_has_p(b, rpo_num))))) {
            HashMap::new()
        } else {
            {
                let h = xa_sb_get(b, cin_m);
                if h.is_none() {
                    HashMap::new()
                } else {
                    tail(h)
                }
            }
        };
        let sres = xa_air_v_step_consume_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ci, valtbl, blocks, blkidx, uses_m, true, fn_name, bname, errs, None);
        let cout = nth(1, sres);
        let e1 = nth(2, sres);
        let term = xa_air_blk_term(blk);
        let e2 = if term.is_none() {
            e1
        } else {
            xa_air_v_check_consumed_vars(xa_air_v_term_vars(term), cout, valtbl, blocks, true, fn_name, bname, xa_air_term_src(term), e1)
        };
        xa_air_v_consume_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, e2)
    }
}

/// Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map.
pub fn xa_air_v_check_consume_uses(fn_: Val, rpo_num: Val, rstack_m: Val, ordered_vars: Val, uses_m: Val, errs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let blkidx = xa_air_fn_blkidx(fn_);
    let valtbl = xa_air_fn_valtbl(fn_);
    let fn_name = xa_air_fn_name(fn_);
    let cin_m = xa_air_v_consume_df_loop(vec![0], xa_sb_put(0, true, HashMap::new()), blocks, blkidx, rstack_m, xa_sb_put(0, HashMap::new(), HashMap::new()), valtbl, ordered_vars);
    xa_air_v_consume_emit_blks(blocks, 0, nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, errs)
}

/// Counts root SSA uses and runs full consume-on-reuse verification on a function.
pub fn xa_air_v_check_consume(fn_: Val, rpo_num: Val, rstack_m: Val, ordered_vars: Val, errs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(fn_);
    let uses_m = xa_air_v_count_fn_uses(blocks, 0, nb, valtbl, HashMap::new());
    xa_air_v_check_consume_uses(fn_, rpo_num, rstack_m, ordered_vars, uses_m, errs)
}

/// Converts a list of capability names or bitmasks into a combined mask, reporting unknown capabilities.
pub fn xa_air_v_caps_to_mask(caps: Val, acc: Val, fn_name: Val, blk_name: Val, src: Val, errs: Val) -> Val {
    if caps.is_none() {
        cons(acc, errs)
    } else {
        let c = head(caps);
        if numberp(c) {
            xa_air_v_caps_to_mask(tail(caps), (acc | c), fn_name, blk_name, src, errs)
        } else {
            let b = xa_air_cap_bit(c.to_string());
            if (numberp(b) && (!(b == 0))) {
                xa_air_v_caps_to_mask(tail(caps), (acc | b), fn_name, blk_name, src, errs)
            } else {
                xa_air_v_caps_to_mask(tail(caps), acc, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Unknown capability ", c.to_string())))
            }
        }
    }
}

/// Verifies each required capability in a list against a function's allowed capability set.
pub fn xa_air_v_check_req_cap_list(reqs: Val, allowed: Val, fn_name: Val, blk_name: Val, src: Val, ctx: Val, errs: Val) -> Val {
    if reqs.is_none() {
        errs
    } else {
        let r = head(reqs);
        if numberp(r) {
            if ((r == 0) || al_truthy(&(xa_air_cap_allowed_p(r, allowed)))) {
                xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, errs)
            } else {
                xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", r.to_string())))
            }
        } else if (xa_air_cap_bit(r.to_string()) == 0) {
            xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Unknown capability ", r.to_string(), " in ", ctx)))
        } else if al_truthy(&(xa_air_cap_allowed_p(r.to_string(), allowed))) {
            xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, errs)
        } else {
            xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", r.to_string())))
        }
    }
}

/// Checks whether a single capability, list, or bitmask is permitted by a function's declared capabilities.
pub fn xa_air_v_check_cap_allowed(req: Val, allowed: Val, fn_name: Val, blk_name: Val, src: Val, ctx: Val, errs: Val) -> Val {
    if (req.is_none() || (req == 0)) {
        errs
    } else if numberp(allowed) {
        if numberp(req) {
            if ((req == 0) || al_truthy(&(xa_air_cap_allowed_p(req, allowed)))) {
                errs
            } else {
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", format_sexp(req)))
            }
        } else if pairp(req) {
            let mr = xa_air_v_caps_to_mask(req, 0, fn_name, blk_name, src, errs);
            let rmask = head(mr);
            let e1 = tail(mr);
            if ((rmask == 0) || al_truthy(&(xa_air_cap_allowed_p(rmask, allowed)))) {
                e1
            } else {
                xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", format_sexp(req)))
            }
        } else {
            let rmask = xa_air_cap_bit(req.to_string());
            if (rmask.is_none() || (rmask == 0)) {
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Unknown capability ", req.to_string(), " in ", ctx))
            } else if al_truthy(&(xa_air_cap_allowed_p(rmask, allowed))) {
                errs
            } else {
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", req.to_string()))
            }
        }
    } else if pairp(req) {
        xa_air_v_check_req_cap_list(req, allowed, fn_name, blk_name, src, ctx, errs)
    } else {
        if (xa_air_cap_bit(req.to_string()) == 0) {
            xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Unknown capability ", req.to_string(), " in ", ctx))
        } else if al_truthy(&(xa_air_cap_allowed_p(req.to_string(), allowed))) {
            errs
        } else {
            xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", req.to_string()))
        }
    }
}

/// Validates (cap ...) and (caps ...) instruction/terminator attributes against the function's capabilities.
pub fn xa_air_v_check_attr_caps(attrs: Val, allowed: Val, fn_name: Val, blk_name: Val, src: Val, opstr: Val, errs: Val, has_cap: Val) -> Val {
    if attrs.is_none() {
        cons(has_cap, errs)
    } else {
        let a = head(attrs);
        if (pairp(a) && (head(a).to_string() == "cap") && pairp(tail(a))) {
            let e1 = xa_air_v_check_cap_allowed(nth(1, a), allowed, fn_name, blk_name, src, opstr, errs);
            xa_air_v_check_attr_caps(tail(attrs), allowed, fn_name, blk_name, src, opstr, e1, true)
        } else if (pairp(a) && (head(a).to_string() == "caps")) {
            let e1 = xa_air_v_check_cap_allowed(tail(a), allowed, fn_name, blk_name, src, opstr, errs);
            xa_air_v_check_attr_caps(tail(attrs), allowed, fn_name, blk_name, src, opstr, e1, (if al_truthy(&(has_cap)) { has_cap } else { (!tail(a).is_none()) }))
        } else {
            xa_air_v_check_attr_caps(tail(attrs), allowed, fn_name, blk_name, src, opstr, errs, has_cap)
        }
    }
}

/// Checks privilege/capability constraints for one op or terminator and accumulates its effect bitmask.
pub fn xa_air_v_check_op_caps_eff(op: Val, args: Val, attrs: Val, src: Val, priv_p: Val, fn_caps: Val, fn_map: Val, fn_name: Val, blk_name: Val, used_eff: Val, errs: Val) -> Val {
    let opstr = op.to_string();
    let info = xa_air_op_info(op);
    let op_eff = xa_air_v_op_eff(info);
    let op_flags = xa_air_v_op_flags(info);
    let aeres = xa_air_v_attr_eff_mask(attrs, 0, None);
    let has_attr_eff = head(aeres);
    let attr_eff = tail(aeres);
    let extra_cap = xa_air_v_op_extra_cap(info);
    let ffi_i2p_p = if (opstr == "l.i64.to.ptr") {
        {
            let ca = xa_air_v_get_attr(attrs, "cap");
            ((!ca.is_none()) && (tail(ca).to_string() == "ffi"))
        }
    } else {
        None
    };
    let e0 = if (priv_p.is_none() && ffi_i2p_p.is_none() && (!((op_flags & 1024) == 0))) {
        xa_air_v_push_err(errs, fn_name, blk_name, src, concat("Privileged op ", concat(opstr, " requires privileged module")))
    } else {
        errs
    };
    let e1 = if al_truthy(&(priv_p)) {
        e0
    } else {
        {
            let ea = xa_air_v_check_cap_allowed(extra_cap, fn_caps, fn_name, blk_name, src, opstr, e0);
            let cr = xa_air_v_check_attr_caps(attrs, fn_caps, fn_name, blk_name, src, opstr, ea, None);
            let has_cap = head(cr);
            let eb = tail(cr);
            let ec = if ((opstr == "l.sys") && has_cap.is_none()) {
                xa_air_v_push_err(eb, fn_name, blk_name, src, "l.sys requires explicit (cap ...) attribute in non-privileged module")
            } else {
                eb
            };
            if ((opstr == "call.clo") || (opstr == "tailcall.clo") || (opstr == "h.mv.call")) {
                let pa = xa_air_v_get_attr(attrs, "pure");
                if ((!pa.is_none()) && (!tail(pa).is_none())) {
                    ec
                } else {
                    xa_air_v_check_cap_allowed("dyn", fn_caps, fn_name, blk_name, src, opstr, ec)
                }
            } else if (opstr == "h.clo.new") {
                let cname = xa_air_v_callee_name(args);
                let ch = (if cname.is_none() { None } else { xa_sb_has_p(cname, fn_map) });
                if ch.is_none() {
                    ec
                } else {
                    xa_air_v_check_cap_allowed(xa_air_fn_caps(xa_sb_get_val(cname, fn_map)), fn_caps, fn_name, blk_name, src, xa_cat3(opstr, " ", cname), ec)
                }
            } else {
                ec
            }
        }
    };
    let rg_a = xa_air_v_get_attr(attrs, "ret-guard");
    let rg_trap = (if ((!rg_a.is_none()) && (!(tail(rg_a) == "any"))) { 32 } else { 0 });
    if al_truthy(&(xa_air_v_call_op_p(opstr))) {
        let cname = xa_air_v_callee_name(args);
        let is_nontail = ((opstr == "call") || (opstr == "call.u"));
        let call_trap = ((if al_truthy(&(is_nontail)) { 32 } else { 0 }) | rg_trap);
        let callee = (if cname.is_none() { None } else { xa_sb_get_val(cname, fn_map) });
        let rec_div = (if (cname == fn_name) { 64 } else { 0 });
        if callee.is_none() {
            cons((((used_eff | op_eff) | attr_eff) | call_trap), e1)
        } else {
            let ceff = {
                let ce = xa_air_fn_effects(callee);
                if ce.is_none() {
                    0
                } else {
                    ce
                }
            };
            let u2 = ((((used_eff | ceff) | attr_eff) | call_trap) | rec_div);
            let e2 = if al_truthy(&(priv_p)) {
                e1
            } else {
                xa_air_v_check_cap_allowed(xa_air_fn_caps(callee), fn_caps, fn_name, blk_name, src, xa_cat3(opstr, " ", cname), e1)
            };
            cons(u2, e2)
        }
    } else if ((opstr == "call.rt") || (opstr == "tailcall.rt")) {
        let call_trap = ((if (opstr == "call.rt") { 32 } else { 0 }) | rg_trap);
        let u1 = if (al_truthy(&(priv_p)) && al_truthy(&(has_attr_eff))) {
            ((used_eff | attr_eff) | call_trap)
        } else {
            (((used_eff | op_eff) | attr_eff) | call_trap)
        };
        cons(u1, e1)
    } else if ((opstr == "call.clo") || (opstr == "h.mv.call")) {
        cons((((used_eff | op_eff) | attr_eff) | 32), e1)
    } else {
        cons((((used_eff | op_eff) | attr_eff) | rg_trap), e1)
    }
}

/// Accumulates effect masks and checks privilege/capability rules across all instructions in a block.
pub fn xa_air_v_caps_eff_insts(insts: Val, i: Val, n: Val, priv_p: Val, fn_caps: Val, fn_map: Val, fn_name: Val, blk_name: Val, used_eff: Val, errs: Val) -> Val {
    if (i >= n) {
        cons(used_eff, errs)
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let res = xa_air_v_check_op_caps_eff(xa_air_inst_op(inst), xa_air_inst_args(inst), xa_air_inst_attrs(inst), xa_air_inst_src(inst), priv_p, fn_caps, fn_map, fn_name, blk_name, used_eff, errs);
        xa_air_v_caps_eff_insts(insts, al_wrap((i + 1)), n, priv_p, fn_caps, fn_map, fn_name, blk_name, head(res), tail(res))
    }
}

/// Accumulates effect masks and checks privilege/capability rules across all blocks' instructions and terminators.
pub fn xa_air_v_caps_eff_blks(blocks: Val, b: Val, nb: Val, priv_p: Val, fn_caps: Val, fn_map: Val, fn_name: Val, used_eff: Val, errs: Val) -> Val {
    if (b >= nb) {
        cons(used_eff, errs)
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let r1 = xa_air_v_caps_eff_insts(insts, 0, xa_air_v_ninsts(insts), priv_p, fn_caps, fn_map, fn_name, bname, used_eff, errs);
        let term = xa_air_blk_term(blk);
        let r2 = if term.is_none() {
            r1
        } else {
            xa_air_v_check_op_caps_eff(xa_air_term_op(term), xa_air_term_args(term), xa_air_term_attrs(term), xa_air_term_src(term), priv_p, fn_caps, fn_map, fn_name, bname, head(r1), tail(r1))
        };
        xa_air_v_caps_eff_blks(blocks, al_wrap((b + 1)), nb, priv_p, fn_caps, fn_map, fn_name, head(r2), tail(r2))
    }
}

/// Tests whether any successor block has an RPO index <= the predecessor's (indicating a CFG back-edge).
pub fn xa_air_v_has_back_edge_succs(succs: Val, pred_rpo: Val, rpo_num: Val) -> Val {
    if succs.is_none() {
        None
    } else {
        let srpo = xa_sb_get_val(head(succs), rpo_num);
        if ((!srpo.is_none()) && (srpo <= pred_rpo)) {
            true
        } else {
            xa_air_v_has_back_edge_succs(tail(succs), pred_rpo, rpo_num)
        }
    }
}

/// Detects whether a function's reachable CFG contains any loop back-edge (requiring div unless total).
pub fn xa_air_v_has_back_edge_p(rpo: Val, succs_m: Val, rpo_num: Val) -> Val {
    if rpo.is_none() {
        None
    } else {
        let b = head(rpo);
        let brpo = xa_sb_get_val(b, rpo_num);
        let succs = xa_sb_get_val(b, succs_m);
        if ((!succs.is_none()) && al_truthy(&(xa_air_v_has_back_edge_succs(succs, brpo, rpo_num)))) {
            true
        } else {
            xa_air_v_has_back_edge_p(tail(rpo), succs_m, rpo_num)
        }
    }
}

/// Verifies that declared function effects cover all body, callee, and loop effects and that capability checks hold.
pub fn xa_air_v_check_caps_and_effects(fn_: Val, mod_attrs: Val, allow_priv_p: Val, fn_map: Val, rpo: Val, succs_m: Val, rpo_num: Val, errs: Val) -> Val {
    let fn_name = xa_air_fn_name(fn_);
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let priv_p = (if al_truthy(&(allow_priv_p)) { xa_air_v_has_attr_p(mod_attrs, "privileged") } else { None });
    let fn_caps = xa_air_fn_caps(fn_);
    let decl_eff = {
        let de = xa_air_fn_effects(fn_);
        if de.is_none() {
            0
        } else {
            de
        }
    };
    let res = xa_air_v_caps_eff_blks(blocks, 0, nb, priv_p, fn_caps, fn_map, fn_name, 0, errs);
    let loop_div = if ((xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "total")).is_none() &&
            al_truthy(&(xa_air_v_has_back_edge_p(rpo, succs_m, rpo_num)))) {
        64
    } else {
        0
    };
    let used_eff = (head(res) | loop_div);
    let e1 = tail(res);
    if ((used_eff & decl_eff) == used_eff) {
        e1
    } else {
        let missing = al_wrap(((used_eff | decl_eff) - decl_eff));
        xa_air_v_push_err(e1, fn_name, None, None, xa_cat4(
            "Effect summary mismatch: declared mask ",
            decl_eff.to_string(),
            " does not cover used effects ",
            concat(used_eff.to_string(), concat(" (missing bits ", concat(missing.to_string(), ")")))
        ))
    }
}

/// Runs the full target-neutral AIR verifier pipeline on one function (structure, SSA, dom, regions, P1, alloc, reuse, caps).
pub fn xa_air_v_verify_fn_opts(fn_: Val, mod_attrs: Val, fn_map: Val, data_map: Val, allow_priv_p: Val) -> Val {
    let fn_name = xa_air_fn_name(fn_);
    let blocks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(fn_);
    let blkidx = xa_air_fn_blkidx(fn_);
    let fparams = xa_air_fn_params(fn_);
    let frets = xa_air_fn_rets(fn_);
    let ordered_vars = xa_air_v_ordered_vars(fn_);
    let priv_p = (if al_truthy(&(allow_priv_p)) { xa_air_v_has_attr_p(mod_attrs, "privileged") } else { None });
    let fattrs = xa_air_fn_attrs(fn_);
    let e0 = xa_air_v_check_fn_params(fparams, HashMap::new(), fn_name, None);
    let e0p = xa_air_v_check_extra_args(xa_air_v_extra_qwords_params(fparams, 0, 0, 0), "Function parameters", fn_name, None, None, e0);
    let e0a = if (priv_p.is_none() && al_truthy(&(xa_air_v_has_attr_p(fattrs, "noguard")))) {
        xa_air_v_push_err(e0p, fn_name, None, None, "Function attr noguard requires privileged module")
    } else {
        e0p
    };
    let e0b = if (priv_p.is_none() && al_truthy(&(xa_air_v_has_attr_p(fattrs, "entry")))) {
        xa_air_v_push_err(e0a, fn_name, None, None, "Function attr entry requires privileged module")
    } else {
        e0a
    };
    let e1a = xa_air_v_check_fn_rets(frets, 0, fn_name, e0b);
    let rmvc = xa_air_v_count_mv_types(frets, 0, 0);
    let e1b = if (al_truthy(&(xa_air_v_has_attr_p(fattrs, "var-results"))) &&
            (!(frets == vec!["val", "val", "val", "val", "val", "val", "val", "val"]))) {
        xa_air_v_push_err(e1a, fn_name, None, None, "Function attr var-results requires eight val result slots")
    } else {
        e1a
    };
    let e1 = xa_air_v_check_mv_counts(head(rmvc), tail(rmvc), "Function return signature", fn_name, None, None, e1b);
    if (nb <= 0) {
        let errs = reverse(xa_air_v_push_err(e1, fn_name, None, None, "Function has no basic blocks"));
        vec![errs.is_none(), errs]
    } else {
        let blk0 = xa_air_v_blk_at(blocks, 0);
        let e2 = xa_air_v_check_entry_params_loop(fparams, xa_air_blk_params(blk0), 0, fn_name, xa_air_blk_name(blk0), e1);
        let feat_mask0 = xa_air_v_params_feat_mask(fparams, valtbl, 0);
        let sres = xa_air_v_check_blks_struct(blocks, 0, nb, blkidx, valtbl, data_map, fn_map, frets, HashMap::new(), feat_mask0, fn_name, priv_p, e2);
        let seen_defs = nth(0, sres);
        let e3 = nth(1, sres);
        let feat_mask = nth(2, sres);
        let e4 = xa_air_v_check_valtbl_entries(ordered_vars, valtbl, seen_defs, fn_name, e3);
        let e5 = xa_air_v_check_unique_const_valtbl_blks(ordered_vars, valtbl, blocks, fn_name, e4);
        let cfg = xa_air_v_build_cfg_opts(blocks, 0, nb, blkidx, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), (!((feat_mask & 32) == 0)));
        let edges_m = nth(0, cfg);
        let succs_m = nth(1, cfg);
        let preds_m = nth(2, cfg);
        let in_edges_m = nth(3, cfg);
        let htargets_m = nth(4, cfg);
        let s0 = xa_sb_get_val(0, succs_m);
        let rpo = xa_air_v_dfs_rpo_loop(vec![cons(0, s0)], xa_sb_put(0, true, HashMap::new()), None, succs_m);
        let rpo_num = xa_air_v_build_rpo_num(rpo, 0, HashMap::new());
        let idom = xa_air_v_compute_idom_loop(rpo, preds_m, xa_sb_put(0, 0, HashMap::new()), rpo_num);
        let e6 = xa_air_v_check_dom_blks(blocks, 0, nb, rpo_num, valtbl, idom, htargets_m, fn_name, e5);
        let uses_m = if (!((feat_mask & 24) == 0)) {
            xa_air_v_count_fn_uses(blocks, 0, nb, valtbl, HashMap::new())
        } else {
            HashMap::new()
        };
        let e7 = xa_air_v_check_unique_blks_uses(blocks, 0, nb, in_edges_m, valtbl, uses_m, fn_name, e6);
        let rres = if (e7.is_none() && ((feat_mask & 97) == 0)) {
            cons(HashMap::new(), e7)
        } else {
            xa_air_v_check_regions_cfg(fn_, ordered_vars, (!((feat_mask & 1) == 0)), succs_m, e7)
        };
        let rstack_m = head(rres);
        let e8 = tail(rres);
        let do_young_wb = (if al_truthy(&(allow_priv_p)) { allow_priv_p } else { (!((feat_mask & 4) == 0)) });
        let do_p1 = (if al_truthy(&(allow_priv_p)) { allow_priv_p } else { (!((feat_mask & 2) == 0)) });
        let hptrs = if al_truthy(&(do_young_wb)) {
            xa_air_v_compute_heap_ptrs(blocks, edges_m)
        } else {
            HashMap::new()
        };
        let e9 = if al_truthy(&(do_young_wb)) {
            xa_air_v_check_young_and_wb(fn_, rpo, rpo_num, succs_m, in_edges_m, hptrs, fn_map, priv_p, ordered_vars, e8)
        } else {
            e8
        };
        let e10 = xa_air_v_check_p1_and_alloc_ext(fn_, rpo_num, rstack_m, data_map, fn_map, priv_p, ordered_vars, do_p1, do_young_wb, e9);
        let e11 = if (!((feat_mask & 8) == 0)) {
            xa_air_v_check_consume_uses(fn_, rpo_num, rstack_m, ordered_vars, uses_m, e10)
        } else {
            e10
        };
        let e12 = xa_air_v_check_caps_and_effects(fn_, mod_attrs, allow_priv_p, fn_map, rpo, succs_m, rpo_num, e11);
        let errs = reverse(e12);
        vec![errs.is_none(), errs]
    }
}

/// Verifies a single AIR function with privileged mode enabled and an empty static data map.
pub fn xa_air_verify_fn(fn_: Val, mod_attrs: Val, fn_map: Val) -> Val {
    xa_air_v_verify_fn_opts(fn_, mod_attrs, fn_map, HashMap::new(), true)
}

/// Builds the module's static data label map while checking for duplicate labels, valid kinds, and valid payloads.
pub fn xa_air_v_build_data_map_opts(data_list: Val, data_map: Val, priv_p: Val, errs: Val) -> Val {
    if data_list.is_none() {
        cons(data_map, errs)
    } else {
        let d = head(data_list);
        let lbl = (nth(0, d)).to_string();
        let kind = (nth(1, d)).to_string();
        let has_pl = (pairp(tail(d)) && pairp(tail(tail(d))));
        let payload = (if al_truthy(&(has_pl)) { nth(2, d) } else { None });
        let e1 = if (!(al_truthy(&(xa_sb_has_p(lbl, data_map))))) {
            errs
        } else {
            xa_air_v_push_err(errs, "<module>", None, None, concat("Duplicate data label ", lbl))
        };
        let e2 = if (al_truthy(&(xa_air_data_kind_valid_p(kind))) || al_truthy(&(xa_air_type_valid_p(kind)))) {
            e1
        } else {
            xa_air_v_push_err(e1, "<module>", None, None, xa_cat4("Invalid data kind ", kind, " on ", lbl))
        };
        let e3 = if (has_pl.is_none() || al_truthy(&(xa_air_v_data_payload_ok_p(kind, payload)))) {
            e2
        } else {
            xa_air_v_push_err(e2, "<module>", None, None, xa_cat4("Invalid ", kind, " data payload on ", lbl))
        };
        let e4 = if (priv_p.is_none() && (kind == "raw")) {
            xa_air_v_push_err(e3, "<module>", None, None, concat("Raw data section requires privileged module on ", lbl))
        } else {
            e3
        };
        xa_air_v_build_data_map_opts(tail(data_list), xa_sb_put(lbl, kind, data_map), priv_p, e4)
    }
}

/// Builds the module static-data kind map with privileged data kinds enabled by default.
pub fn xa_air_v_build_data_map(data_list: Val, data_map: Val, errs: Val) -> Val {
    xa_air_v_build_data_map_opts(data_list, data_map, true, errs)
}

/// Builds the module's function lookup table while rejecting duplicate function names.
pub fn xa_air_v_build_fn_map(funcs: Val, fn_map: Val, errs: Val) -> Val {
    if funcs.is_none() {
        cons(fn_map, errs)
    } else {
        let fn_ = head(funcs);
        let nm = xa_air_fn_name(fn_);
        if (!(al_truthy(&(xa_sb_has_p(nm, fn_map))))) {
            xa_air_v_build_fn_map(tail(funcs), xa_sb_put(nm, fn_, fn_map), errs)
        } else {
            xa_air_v_build_fn_map(tail(funcs), fn_map, xa_air_v_push_err(errs, nm, None, None, "Duplicate function name in module"))
        }
    }
}

/// Identifies runtime-reserved linker labels (_start, rt_gc_entry, xa_init_program) forbidden as entry aliases.
pub fn xa_air_v_reserved_entry_lbl_p(lbl: Val) -> Val {
    ((lbl == "_start") || ((lbl == "rt_gc_entry") || (lbl == "xa_init_program")))
}

/// Validates exported (entry ...) alias names against duplicates, function names, and reserved labels.
pub fn xa_air_v_check_entry_names_loop(xs: Val, fn_name: Val, fn_map: Val, seen_aliases: Val, errs: Val) -> Val {
    if xs.is_none() {
        cons(seen_aliases, errs)
    } else {
        let x = head(xs);
        if (stringp(x) || symbolp(x)) {
            let anm = (if stringp(x) { x } else { symbol_to_string(x) });
            let e1 = if (!(al_truthy(&(xa_sb_has_p(anm, seen_aliases))))) {
                errs
            } else {
                xa_air_v_push_err(errs, fn_name, None, None, concat("Duplicate entry alias ", anm))
            };
            let e2 = if (!(al_truthy(&(xa_sb_has_p(anm, fn_map))))) {
                e1
            } else {
                xa_air_v_push_err(e1, fn_name, None, None, concat("Entry alias collides with function name ", anm))
            };
            let e3 = if xa_air_v_reserved_entry_lbl_p(anm).is_none() {
                e2
            } else {
                xa_air_v_push_err(e2, fn_name, None, None, concat("Entry alias collides with reserved label ", anm))
            };
            let nsa = if (!(al_truthy(&(xa_sb_has_p(anm, seen_aliases))))) {
                xa_sb_put(anm, true, seen_aliases)
            } else {
                seen_aliases
            };
            xa_air_v_check_entry_names_loop(tail(xs), fn_name, fn_map, nsa, e3)
        } else if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x)))) {
            xa_air_v_check_entry_names_loop(xa_append_fast(x, tail(xs)), fn_name, fn_map, seen_aliases, errs)
        } else {
            xa_air_v_check_entry_names_loop(tail(xs), fn_name, fn_map, seen_aliases, errs)
        }
    }
}

/// Scans a function's attribute list to verify all (entry ...) alias declarations.
pub fn xa_air_v_check_fn_entry_aliases(attrs: Val, fn_name: Val, fn_map: Val, seen_aliases: Val, errs: Val) -> Val {
    if attrs.is_none() {
        cons(seen_aliases, errs)
    } else {
        let it = head(attrs);
        if (pairp(it) && (string_downcase(head(it).to_string()) == "entry") && pairp(tail(it))) {
            let res = xa_air_v_check_entry_names_loop(tail(it), fn_name, fn_map, seen_aliases, errs);
            xa_air_v_check_fn_entry_aliases(tail(attrs), fn_name, fn_map, head(res), tail(res))
        } else {
            xa_air_v_check_fn_entry_aliases(tail(attrs), fn_name, fn_map, seen_aliases, errs)
        }
    }
}

/// Verifies uniqueness and non-collision of (entry ...) aliases across every function in a module.
pub fn xa_air_v_check_all_entry_aliases(funcs: Val, fn_map: Val, seen_aliases: Val, errs: Val) -> Val {
    if funcs.is_none() {
        errs
    } else {
        let fn_ = head(funcs);
        let res = xa_air_v_check_fn_entry_aliases(xa_air_fn_attrs(fn_), xa_air_fn_name(fn_), fn_map, seen_aliases, errs);
        xa_air_v_check_all_entry_aliases(tail(funcs), fn_map, head(res), tail(res))
    }
}

/// Verifies every function in a module sequentially and accumulates all verifier diagnostics.
pub fn xa_air_v_verify_funcs_loop(funcs: Val, mod_attrs: Val, fn_map: Val, data_map: Val, allow_priv_p: Val, acc_errs: Val) -> Val {
    if funcs.is_none() {
        acc_errs
    } else {
        let res = xa_air_v_verify_fn_opts(head(funcs), mod_attrs, fn_map, data_map, allow_priv_p);
        let ferrs = nth(1, res);
        xa_air_v_verify_funcs_loop(tail(funcs), mod_attrs, fn_map, data_map, allow_priv_p, xa_rev_prepend(ferrs, acc_errs))
    }
}

/// Verifies an AIR module's attributes, static data, entry aliases, and functions with optional privilege allowance.
pub fn xa_air_verify_mod_opts(mod_: Val, allow_priv_p: Val) -> Val {
    let funcs = xa_air_mod_funcs(mod_);
    let mod_attrs = xa_air_mod_attrs(mod_);
    let data_list = xa_air_mod_data(mod_);
    let ep = if (allow_priv_p.is_none() && al_truthy(&(xa_air_v_has_attr_p(mod_attrs, "privileged")))) {
        vec![concat("[AIR verify] ", concat(xa_air_mod_name(mod_).to_string(), ": Module declares privileged attr without allow-privileged-p"))]
    } else {
        None
    };
    let mod_priv_p = (if al_truthy(&(allow_priv_p)) { xa_air_v_has_attr_p(mod_attrs, "privileged") } else { None });
    let dm_res = xa_air_v_build_data_map_opts(data_list, HashMap::new(), mod_priv_p, ep);
    let data_map = head(dm_res);
    let e0 = tail(dm_res);
    let fm_res = xa_air_v_build_fn_map(funcs, HashMap::new(), e0);
    let fn_map = head(fm_res);
    let e1 = tail(fm_res);
    let e1b = xa_air_v_check_all_entry_aliases(funcs, fn_map, HashMap::new(), e1);
    let e2 = xa_air_v_verify_funcs_loop(funcs, mod_attrs, fn_map, data_map, allow_priv_p, e1b);
    let errs = reverse(e2);
    vec![errs.is_none(), errs]
}

/// Public entry point verifying an unprivileged air-mod record.
pub fn xa_air_verify_mod(mod_: Val) -> Val {
    xa_air_verify_mod_opts(mod_, None)
}

/// Parses and verifies textual AIR source as an unprivileged module.
pub fn xa_air_verify_str(src: Val) -> Val {
    let pr = xa_air_parse_str(src);
    if head(pr).is_none() {
        vec![None, vec![tail(pr)]]
    } else {
        xa_air_verify_mod(tail(pr))
    }
}

/// Parses and verifies textual AIR source with privileged module features permitted.
pub fn xa_air_verify_str_priv(src: Val) -> Val {
    let pr = xa_air_parse_str(src);
    if head(pr).is_none() {
        vec![None, vec![tail(pr)]]
    } else {
        xa_air_verify_mod_opts(tail(pr), true)
    }
}

/// Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots.
pub fn xa_air_m4a_check_tc_slots(slots: Val, errs: Val) -> Val {
    if slots.is_none() {
        errs
    } else {
        let s = head(slots);
        let nm = head(s);
        let off = nth(1, s);
        let info = xa_air_tc_slot_info(nm);
        let e1 = if (pairp(info) && (head(info) == off) && (nth(1, info)).is_none()) {
            errs
        } else {
            cons(concat("tc-slot mismatch: ", nm), errs)
        };
        xa_air_m4a_check_tc_slots(tail(slots), e1)
    }
}

/// Self-test helper asserting that every negative AIR test case parses cleanly but fails verification.
pub fn xa_air_m4a_check_reject_all(cases: Val, priv_opt: Val, errs: Val) -> Val {
    if cases.is_none() {
        errs
    } else {
        let c = head(cases);
        let tag = head(c);
        let src = nth(1, c);
        let pr = xa_air_parse_str(src);
        let e1 = if head(pr).is_none() {
            cons(concat(tag, ": parse failed"), errs)
        } else {
            {
                let vr = xa_air_verify_mod_opts(tail(pr), priv_opt);
                if head(vr).is_none() {
                    errs
                } else {
                    cons(concat(tag, ": expected reject, got pass"), errs)
                }
            }
        };
        xa_air_m4a_check_reject_all(tail(cases), priv_opt, e1)
    }
}

/// Self-test helper asserting that every positive AIR test case parses and passes verification cleanly.
pub fn xa_air_m4a_check_pass_all(cases: Val, priv_opt: Val, errs: Val) -> Val {
    if cases.is_none() {
        errs
    } else {
        let c = head(cases);
        let tag = head(c);
        let src = nth(1, c);
        let pr = xa_air_parse_str(src);
        let e1 = if head(pr).is_none() {
            cons(xa_cat3(tag, ": parse failed: ", tail(pr).to_string()), errs)
        } else {
            {
                let vr = xa_air_verify_mod_opts(tail(pr), priv_opt);
                if al_truthy(&(head(vr))) {
                    errs
                } else {
                    cons(xa_cat3(tag, ": expected pass, got ", (nth(1, vr)).to_string()), errs)
                }
            }
        };
        xa_air_m4a_check_pass_all(tail(cases), priv_opt, e1)
    }
}

/// Self-test helper asserting that every malformed AIR test case is rejected by the parser.
pub fn xa_air_m4a_check_parse_reject(cases: Val, errs: Val) -> Val {
    if cases.is_none() {
        errs
    } else {
        let c = head(cases);
        let tag = head(c);
        let src = nth(1, c);
        let pr = xa_air_parse_str(src);
        let e1 = if head(pr).is_none() {
            errs
        } else {
            cons(concat(tag, ": expected parse reject, got pass"), errs)
        };
        xa_air_m4a_check_parse_reject(tail(cases), e1)
    }
}

/// True when some verifier error string in `vr-errs` contains `needle`.
pub fn xa_air_m4a_errs_have_p(vr_errs: Val, needle: Val) -> Val {
    if (!pairp(vr_errs)) {
        None
    } else if (stringp(head(vr_errs)) && (string_find(head(vr_errs), needle, 0) >= 0)) {
        true
    } else {
        xa_air_m4a_errs_have_p(tail(vr_errs), needle)
    }
}

/// Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
/// unrelated rejection cannot mask a missing check.
pub fn xa_air_m4a_check_reject_msg(cases: Val, priv_opt: Val, errs: Val) -> Val {
    if cases.is_none() {
        errs
    } else {
        let c = head(cases);
        let tag = head(c);
        let pr = xa_air_parse_str(nth(1, c));
        let e1 = if head(pr).is_none() {
            cons(concat(tag, ": parse failed"), errs)
        } else {
            {
                let vr = xa_air_verify_mod_opts(tail(pr), priv_opt);
                if al_truthy(&(head(vr))) {
                    cons(concat(tag, ": expected reject, got pass"), errs)
                } else if al_truthy(&(xa_air_m4a_errs_have_p(nth(1, vr), nth(2, c)))) {
                    errs
                } else {
                    cons(xa_cat3(tag, ": rejected without the expected error: ", (nth(1, vr)).to_string()), errs)
                }
            }
        };
        xa_air_m4a_check_reject_msg(tail(cases), priv_opt, e1)
    }
}

/// Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
/// safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
pub fn xa_air_m4a_ptr_mem_errs(errs: Val) -> Val {
    let helper = "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))";
    let sig = "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) ";
    let via_mem = concat(sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))");
    let neg_unpriv = vec![
        vec![
            "unpriv-ptr-through-memory",
            concat("(air-module m ", helper, " ", via_mem, ")"),
            "moves a raw ptr through memory"
        ],
        vec![
            "unpriv-ptr-loadx",
            concat("(air-module m ", sig, "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) ", "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
            "l.loadx moves a raw ptr"
        ],
        vec![
            "unpriv-ptr-storex",
            concat("(air-module m ", sig, "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
            "l.storex moves a raw ptr"
        ]
    ];
    let neg_priv = vec![
        vec![
            "p1-ptr-through-memory",
            concat("(air-module m (attrs privileged) ", helper, " ", via_mem, ")"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ],
        vec![
            "p1-ptr-through-memory-join",
            concat("(air-module m (attrs privileged) ", helper, " ", "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) ", "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) ", "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) ", "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) ", "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ]
    ];
    let pos_priv = vec![
        vec![
            "p1-ptr-memory-before-safepoint",
            concat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) ", "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))")
        ],
        vec![
            "p1-ptr-memory-laundered-i64",
            concat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))")
        ]
    ];
    xa_air_m4a_check_pass_all(pos_priv, true, xa_air_m4a_check_reject_msg(neg_priv, true, xa_air_m4a_check_reject_msg(neg_unpriv, None, errs)))
}

/// End-to-end M4a self-test covering privileged ops, round-trip printing, and negative privilege/P1/TC/data/entry cases.
pub fn xa_air_m4a_selftest() -> Val {
    let e0 = xa_air_m4a_check_tc_slots(vec![
        vec!["thread-kind", 8],
        vec!["old-alt-start", 64],
        vec!["old-alt-end", 72],
        vec!["semi-size", 80],
        vec!["is-major", 96],
        vec!["weak-sym-head", 104],
        vec!["weak-sym-dirty", 112],
        vec!["gc-minor-cnt", 144],
        vec!["gc-major-cnt", 152],
        vec!["gc-bytes-alloc", 160],
        vec!["gc-bytes-live", 168],
        vec!["non-main", 272],
        vec!["equal-depth", 440],
        vec!["fmt-depth", 448],
        vec!["errbuf", 65536],
        vec!["efw", 66560]
    ], None);
    let priv_src = "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))";
    let p1 = xa_air_parse_str(priv_src);
    let e1 = if head(p1).is_none() {
        cons(concat("priv-parse: ", tail(p1).to_string()), e0)
    } else {
        {
            let s1 = xa_air_print_mod(tail(p1));
            let p2 = xa_air_parse_str(s1);
            let vpriv = xa_air_verify_str_priv(s1);
            let vunpriv = xa_air_verify_str(s1);
            let e_rt = if (al_truthy(&(head(p2))) && (s1 == xa_air_print_mod(tail(p2)))) {
                e0
            } else {
                cons("priv-roundtrip mismatch", e0)
            };
            let e_vp = if al_truthy(&(head(vpriv))) {
                e_rt
            } else {
                cons(concat("priv-verify failed: ", (nth(1, vpriv)).to_string()), e_rt)
            };
            if head(vunpriv).is_none() {
                e_vp
            } else {
                cons("priv-mod unexpectedly passed unpriv verify", e_vp)
            }
        }
    };
    let pos_unpriv_tc = xa_air_verify_str("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))");
    let e1b = if al_truthy(&(head(pos_unpriv_tc))) {
        e1
    } else {
        cons(concat("pos-unpriv-tc failed: ", (nth(1, pos_unpriv_tc)).to_string()), e1)
    };
    let neg_unpriv = vec![
        vec![
            "unpriv-ptr-to-i64",
            "(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))"
        ],
        vec![
            "unpriv-i64-to-ptr",
            "(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))"
        ],
        vec![
            "unpriv-ptr-add",
            "(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))"
        ],
        vec![
            "unpriv-val-from-i64",
            "(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))"
        ],
        vec![
            "unpriv-hp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))"
        ],
        vec![
            "unpriv-hp-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))"
        ],
        vec![
            "unpriv-hl-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))"
        ],
        vec![
            "unpriv-hl-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))"
        ],
        vec![
            "unpriv-fp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))"
        ],
        vec![
            "unpriv-sym-addr",
            "(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))"
        ],
        vec![
            "unpriv-noguard",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))"
        ],
        vec![
            "unpriv-entry",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        vec![
            "unpriv-entry-upper",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        vec![
            "unpriv-tc-caps-mask",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))"
        ],
        vec![
            "unpriv-tc-sandbox-store",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))"
        ],
        vec![
            "unpriv-tc-sandbox-index",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))"
        ],
        vec![
            "unpriv-tc-neg-idx",
            "(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))"
        ],
        vec![
            "unpriv-tc-oob-idx",
            "(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))"
        ],
        vec![
            "unpriv-tc-dyn-idx",
            "(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))"
        ],
        vec![
            "unpriv-alloca",
            "(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))"
        ],
        vec![
            "unpriv-icache-flush",
            "(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ]
    ];
    let e2 = xa_air_m4a_check_reject_all(neg_unpriv, true, e1b);
    let neg_priv = vec![
        vec![
            "p1-i64-to-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        vec![
            "p1-ptr-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        vec![
            "p1-ptr-add-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        vec![
            "p1-load-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        vec![
            "priv-tc-scalar-idx",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))"
        ],
        vec![
            "priv-tc-mv-oob",
            "(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))"
        ],
        vec![
            "bad-sym-addr-imm",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))"
        ],
        vec![
            "bad-ptr-to-i64",
            "(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))"
        ],
        vec![
            "bad-sys-arg-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))"
        ],
        vec![
            "bad-sys-too-many",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))"
        ],
        vec![
            "bad-sys-bogus",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))"
        ],
        vec![
            "bad-memcpy-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))"
        ],
        vec![
            "bad-memcpy-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))"
        ],
        vec![
            "bad-memset-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))"
        ],
        vec![
            "bad-memset-data",
            "(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))"
        ],
        vec![
            "dup-entry-alias",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))"
        ],
        vec![
            "entry-fn-collision",
            "(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))"
        ],
        vec![
            "entry-reserved-collision",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))"
        ],
        vec![
            "bad-alloca-zero",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))"
        ],
        vec![
            "bad-alloca-too-big",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))"
        ],
        vec![
            "bad-alloca-dyn",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))"
        ],
        vec![
            "bad-alloca-dst-i64",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))"
        ],
        vec![
            "bad-icache-arg0-ptr",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))"
        ],
        vec![
            "bad-icache-no-sync",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ],
        vec![
            "p1-alloca-across-call",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ]
    ];
    let e3 = xa_air_m4a_ptr_mem_errs(xa_air_m4a_check_reject_all(neg_priv, true, e2));
    let bad_data_parse = vec![
        vec![
            "bad-bytes-int",
            "(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        vec![
            "bad-bytes-300",
            "(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        vec![
            "bad-raw-sym",
            "(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ]
    ];
    let e3b = xa_air_m4a_check_parse_reject(bad_data_parse, e3);
    let ast_bad_data = xa_air_verify_mod(xa_air_mk_mod("m_bad_data", vec![vec!["b", "bytes", 123]], None, None));
    let e3c = if head(ast_bad_data).is_none() {
        e3b
    } else {
        cons("ast-bad-data unexpectedly verified", e3b)
    };
    let bad_entry = xa_air_parse_str("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))");
    let e4 = (if head(bad_entry).is_none() { e3c } else { cons("empty (entry) unexpectedly parsed", e3c) });
    let r1_neg_unpriv = vec![
        vec![
            "r1-3a-fill-raw-pair",
            "(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "r1-3a-fill-raw-vec",
            "(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "r1-3b-dyn-sz-const-hdr",
            "(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "r1-3b-fill-dyn-sz-const-hdr",
            "(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "r1-3c-dyn-hdr-unpriv",
            "(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "r1-7-vmovemask-bad-imm-type",
            "(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))"
        ],
        vec![
            "r1-7-vreduce-bad-imm-type",
            "(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))"
        ],
        vec![
            "rev-c1-fill-raw-data",
            "(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "rev-c1-fill-f64-data",
            "(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "rev-c1-store-f64-data",
            "(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "rev-c2-small-pair",
            "(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "rev-c2-small-cell",
            "(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "rev-c3-vec-fill-no-len",
            "(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "rev-c3-vec-fill-oob-len",
            "(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "rev-c3-empty-vec-no-len",
            "(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "rev-c3-clo-fill",
            "(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))"
        ],
        vec![
            "rev-c3-rawstruct-fill",
            "(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "rev-c4-raw-store-untagged-pair",
            "(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "rev-c4-hdr-store-untagged",
            "(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "rev-h1-fill-ptr",
            "(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))"
        ],
        vec![
            "rev-h2-vreduce-bogus-op",
            "(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
        ],
        vec![
            "rev-h2-vreduce-two-vecs",
            "(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))"
        ],
        vec![
            "rev-h2-vreduce-float-and",
            "(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
        ],
        vec![
            "rev-h3-vmovemask-extra-arg",
            "(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
        ],
        vec![
            "rev-h3-vreduce-extra-arg",
            "(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))"
        ],
        vec![
            "rev-h3-vreduce-type-extra-arg",
            "(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))"
        ]
    ];
    let e5 = xa_air_m4a_check_reject_all(r1_neg_unpriv, None, e4);
    let r1_pos_unpriv = vec![
        vec![
            "r1-3-pos-fill-val-pair",
            "(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        vec![
            "r1-3-pos-fill-raw-i64vec",
            "(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "rev-c3-pos-vec-fill-with-len",
            "(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        vec![
            "rev-h2-pos-vreduce-upper-min",
            "(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
        ],
        vec![
            "r1-7-pos-vreduce-sym",
            "(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))"
        ],
        vec![
            "r1-7-pos-vmovemask-type",
            "(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))"
        ]
    ];
    let e6 = xa_air_m4a_check_pass_all(r1_pos_unpriv, None, e5);
    let ow_neg = vec![
        vec![
            "rev-ow-pair-tag5-far",
            "(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))"
        ],
        vec![
            "rev-ow-pair-tag5-car",
            "(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))"
        ],
        vec![
            "rev-ow-string-tag5-past-hdr",
            "(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))"
        ],
        vec![
            "rev-ow-pair-tag0-word",
            "(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))"
        ]
    ];
    let e7 = xa_air_m4a_check_reject_all(ow_neg, None, e6);
    let ow_pos = vec![
        vec![
            "rev-ow-pos-string-tag5-hdr",
            "(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))"
        ],
        vec![
            "rev-ow-pos-pair-tag1-cdr",
            "(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))"
        ]
    ];
    let e8 = xa_air_m4a_check_pass_all(ow_pos, None, e7);
    if e8.is_none() {
        vec![true, "xa-air-m4a-selftest"]
    } else {
        vec![None, "xa-air-m4a-selftest", reverse(e8)]
    }
}

