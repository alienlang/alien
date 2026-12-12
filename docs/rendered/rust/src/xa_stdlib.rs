// [Alien pure view (rust) | 161 fns, 0 structs | 0 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;
pub fn al_int_add(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_add(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_sub(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_sub(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_mul(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_mul(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,
// as Alien raises a type error.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum AlienNum {
    Int(AlienInt),
    F64(f64),
}
impl From<i32> for AlienNum {
    fn from(x: i32) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i64> for AlienNum {
    fn from(x: i64) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i128> for AlienNum {
    fn from(x: i128) -> Self {
        AlienNum::Int(x)
    }
}
impl From<f64> for AlienNum {
    fn from(x: f64) -> Self {
        AlienNum::F64(x)
    }
}
impl PartialOrd for AlienNum {
    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {
        match (self, o) {
            (AlienNum::Int(a), AlienNum::Int(b)) => a.partial_cmp(b),
            (AlienNum::F64(a), AlienNum::F64(b)) => a.partial_cmp(b),
            _ => panic!("Alien num comparison: cannot mix int and f64"),
        }
    }
}
impl std::fmt::Display for AlienNum {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            AlienNum::Int(v) => write!(f, "{}", v),
            AlienNum::F64(v) => write!(f, "{:?}", v),
        }
    }
}
pub fn al_num_from<T: Into<AlienNum>>(x: T) -> AlienNum {
    x.into()
}
pub fn al_num_arith(a: AlienNum, b: AlienNum, op: char) -> AlienNum {
    match (a, b) {
        (AlienNum::Int(x), AlienNum::Int(y)) => AlienNum::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),
        (AlienNum::F64(x), AlienNum::F64(y)) => AlienNum::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),
        _ => panic!("Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)"),
    }
}
pub fn al_num_add(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '+')
}
impl std::ops::Add for AlienNum {
    type Output = AlienNum;
    fn add(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '+')
    }
}
pub fn al_num_sub(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '-')
}
impl std::ops::Sub for AlienNum {
    type Output = AlienNum;
    fn sub(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '-')
    }
}
pub fn al_num_mul(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '*')
}
impl std::ops::Mul for AlienNum {
    type Output = AlienNum;
    fn mul(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '*')
    }
}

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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Derives a literal "(" without embedding raw unbalanced parens in Stage-0 source strings.
pub fn xa_std_lparen() -> Val {
    string_ref("()", 0)
}

/// Derives a literal ")" without embedding raw unbalanced parens in Stage-0 source strings.
pub fn xa_std_rparen() -> Val {
    string_ref("()", 1)
}

/// Merges adjacent string pairs in one pass for O(N log N) balanced-tree string concatenation.
pub fn xa_std_join_pass(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if tail(xs).is_none() {
        reverse(cons(head(xs), acc))
    } else {
        let m = concat(head(xs), nth(1, xs));
        xa_std_join_pass(tail(tail(xs)), cons(m, acc))
    }
}

/// Joins a list of string chunks in one linear O(N) pass via native string-join.
pub fn xa_std_join_chunks(xs: Val) -> Val {
    string_join(xs, "")
}

/// Reverses an accumulated chunk list and joins it in one linear O(N) pass via native string-join.
pub fn xa_std_join_rev(rxs: Val) -> Val {
    string_join(reverse(rxs), "")
}

/// Builds an indentation string in 8-space chunks then single spaces to minimize conses.
pub fn xa_std_spaces_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        xa_std_join_rev(acc)
    } else if (n >= 8) {
        xa_std_spaces_loop((n - 8), cons("        ", acc))
    } else {
        xa_std_spaces_loop((n - 1), cons(" ", acc))
    }
}

/// Returns a string of n ASCII spaces for pretty-printer indentation.
pub fn xa_std_spaces(n: Val) -> Val {
    xa_std_spaces_loop(n, None)
}

/// Tail-recursively counts list elements for pretty-printer arity dispatch.
pub fn xa_std_list_len_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_std_list_len_loop(tail(xs), (acc + 1))
    }
}

/// Checks whether a value is nil-terminated so dotted pairs are formatted flat instead of as special forms.
pub fn xa_std_proper_list_p(v: Val) -> Val {
    if v.is_none() {
        true
    } else if pairp(v) {
        xa_std_proper_list_p(tail(v))
    } else {
        None
    }
}

/// Maps backslash, quote, newline, tab, and CR byte codes to Lisp string escapes; passes others through.
pub fn xa_std_esc_char(cc: Val, ch: Val) -> Val {
    if (cc == 92) {
        "\\\\"
    } else if (cc == 34) {
        "\\\""
    } else if (cc == 10) {
        "\\n"
    } else if (cc == 9) {
        "\\t"
    } else if (cc == 13) {
        "\\r"
    } else {
        ch
    }
}

/// Scans ahead to the next byte needing string escaping so plain runs can be sliced verbatim.
pub fn xa_std_esc_run(s: Val, idx: Val, lim: Val) -> Val {
    if (idx >= lim) {
        idx
    } else {
        let cc = al_at(s, idx);
        if ((cc == 92) || (cc == 34) || (cc == 10) || (cc == 9) || (cc == 13)) {
            idx
        } else {
            xa_std_esc_run(s, al_wrap((idx + 1)), lim)
        }
    }
}

/// Alternates raw string slices with escaped characters and appends the closing quote at lim.
pub fn xa_std_esc_loop(s: Val, idx: Val, lim: Val, acc: Val) -> Val {
    let e = xa_std_esc_run(s, idx, lim);
    let acc2 = if (e > idx) {
        cons((&s[idx..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
    } else {
        acc
    };
    if (e >= lim) {
        xa_std_join_rev(cons("\"", acc2))
    } else {
        xa_std_esc_loop(s, al_wrap((e + 1)), lim, cons(xa_std_esc_char(al_at(s, e), None), acc2))
    }
}

/// Formats a string as a double-quoted, backslash-escaped Lisp literal.
pub fn xa_std_escape_str(s: Val) -> Val {
    xa_std_esc_loop(s, 0, s.len(), vec!["\""])
}

/// Recognizes 2-element (quote x) lists so the formatter prints them concisely as 'x.
pub fn xa_std_is_quote_form(v: Val) -> Val {
    if pairp(v).is_none() {
        None
    } else {
        let hd = head(v);
        if (!(hd == sym("quote"))) {
            None
        } else {
            let tl = tail(v);
            if pairp(tl).is_none() {
                None
            } else {
                tail(tl).is_none()
            }
        }
    }
}

/// Splits a proper or improper list into (values reversed-elements final-tail) iteratively.
pub fn xa_std_collect_list(cur: Val, acc: Vec<Val>) -> (Vec<Val>, Val) {
    if pairp(cur) {
        xa_std_collect_list(tail(cur), cons(head(cur), acc))
    } else {
        (acc, cur)
    }
}

/// Pushes formatter jobs in print order; tag 2 emits a leading space before its datum.
pub fn xa_std_push_rev_elems(relems: Val, stk: Val) -> Val {
    if relems.is_none() {
        stk
    } else {
        let itm = head(relems);
        let nxt = tail(relems);
        if nxt.is_none() {
            cons(cons(1, itm), stk)
        } else {
            xa_std_push_rev_elems(nxt, cons(cons(2, itm), stk))
        }
    }
}

/// Formats a cons cell as 'x for quote forms or schedules its parenthesized/dotted elements on the worklist.
pub fn xa_std_fmt_pair(item: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    if al_truthy(&(xa_std_is_quote_form(item))) {
        xa_std_fmt_loop(cons(cons(1, nth(1, item)), stk), cons("'", out), lp, rp)
    } else {
        let (relems, tail_2): (Vec<Val>, _) = xa_std_collect_list(item, None);
        let s1 = cons(cons(0, rp), stk);
        let s2 = xa_std_fmt_pair_tail(tail_2, s1);
        let s3 = xa_std_push_rev_elems(relems, s2);
        xa_std_fmt_loop(s3, cons(lp, out), lp, rp)
    }
}

/// Pushes " . " and a non-nil dotted tail onto the formatter worklist before the closing paren.
pub fn xa_std_fmt_pair_tail(tail_2: Val, stk: Val) -> Val {
    if tail_2.is_none() {
        stk
    } else {
        let s1 = cons(cons(1, tail_2), stk);
        cons(cons(0, " . "), s1)
    }
}

/// Iterative formatter worklist: raw text (0), datum (1), or space then datum (2).
/// Unknown runtime handles use builtin format-sexp.
pub fn xa_std_fmt_loop(stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    if stk.is_none() {
        xa_std_join_rev(out)
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        let item = tail(top);
        let out1 = (if (tag == 2) { cons(" ", out) } else { out });
        if (tag == 0) {
            xa_std_fmt_loop(rem, cons(item, out1), lp, rp)
        } else if item.is_none() {
            xa_std_fmt_loop(rem, cons("nil", out1), lp, rp)
        } else if symbolp(item) {
            xa_std_fmt_loop(rem, cons(xa_std_sym_repr(item.to_string()), out1), lp, rp)
        } else if numberp(item) {
            xa_std_fmt_loop(rem, cons(item.to_string(), out1), lp, rp)
        } else if stringp(item) {
            xa_std_fmt_loop(rem, cons(xa_std_escape_str(item), out1), lp, rp)
        } else if pairp(item) {
            xa_std_fmt_pair(item, rem, out1, lp, rp)
        } else {
            xa_std_fmt_loop(rem, cons(format_sexp(item), out1), lp, rp)
        }
    }
}

/// Tail-recursive single-line S-expression serializer safe on arbitrarily deep structures.
pub fn xa_std_format_sexp(val: Val) -> Val {
    let lp = xa_std_lparen();
    let rp = xa_std_rparen();
    let job = cons(1, val);
    xa_std_fmt_loop(vec![job], None, lp, rp)
}

/// Pushes reversed subforms onto the pretty-printer stack with a shared column indent and separator.
pub fn xa_std_push_pretty_rev(ritems: Val, ind: Val, sep: Val, stk: Val) -> Val {
    if ritems.is_none() {
        stk
    } else {
        let itm = head(ritems);
        let __th_1 = stk;
        let __th_2 = cons(vec![1, itm, ind], __th_1);
        let __th_3 = cons(vec![0, sep, 0], __th_2);
        xa_std_push_pretty_rev(tail(ritems), ind, sep, __th_3)
    }
}

/// Joins single-line representations of a defun body with spaces to test whether it fits in 88 columns.
pub fn xa_std_fmt_defun_flat(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_std_join_rev(acc)
    } else {
        let s = xa_std_format_sexp(head(xs));
        let nxt = tail(xs);
        if nxt.is_none() {
            xa_std_join_rev(cons(s, acc))
        } else {
            xa_std_fmt_defun_flat(nxt, cons(" ", cons(s, acc)))
        }
    }
}

/// Formats (defun ...) flat when within 88 columns, otherwise breaks body forms at ind + 2.
pub fn xa_std_pr_defun(val: Val, ind: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    let nm = xa_std_format_sexp(nth(1, val));
    let ps = nth(2, val);
    let body = tail(tail(tail(val)));
    let pstr = xa_std_pr_params(ps, lp, rp);
    let hdr = concat(lp, concat("defun ", concat(nm, concat(" ", pstr))));
    let bflat = xa_std_fmt_defun_flat(body, None);
    let flat = concat(hdr, concat(" ", concat(bflat, rp)));
    let totlen = (flat.len() + ind);
    if (totlen <= 88) {
        xa_std_pr_loop(stk, cons(flat, out), lp, rp)
    } else {
        let nind = (ind + 2);
        let pad = concat("\n", xa_std_spaces(nind));
        let s1 = cons(vec![0, rp, 0], stk);
        let s2 = xa_std_push_pretty_rev(reverse(body), nind, pad, s1);
        xa_std_pr_loop(s2, cons(hdr, out), lp, rp)
    }
}

/// Formats a defun parameter list as () when empty instead of nil.
pub fn xa_std_pr_params(ps: Val, lp: Val, rp: Val) -> Val {
    if ps.is_none() {
        concat(lp, rp)
    } else {
        xa_std_format_sexp(ps)
    }
}

/// Multi-line layout for let aligning bindings at ind + 6 and body forms at ind + 2.
pub fn xa_std_pr_let(val: Val, ind: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    let bnds = nth(1, val);
    let body = tail(tail(val));
    let bindind = (ind + 6);
    let bodyind = (ind + 2);
    let bpad = concat("\n", xa_std_spaces(bindind));
    let pad = concat("\n", xa_std_spaces(bodyind));
    let s1 = cons(vec![0, rp, 0], stk);
    let s2 = xa_std_push_pretty_rev(reverse(body), bodyind, pad, s1);
    let s3 = cons(vec![0, rp, 0], s2);
    let s4 = xa_std_push_pretty_rev(reverse(tail(bnds)), bindind, bpad, s3);
    let s5 = cons(vec![1, head(bnds), bindind], s4);
    let open = concat(lp, concat("let ", lp));
    xa_std_pr_loop(s5, cons(open, out), lp, rp)
}

/// Multi-line layout for if placing the test at ind + 4 and then/else branches at ind + 2.
pub fn xa_std_pr_if(val: Val, ind: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    let tst = nth(1, val);
    let thn = nth(2, val);
    let r3 = tail(tail(tail(val)));
    let pad = concat("\n", xa_std_spaces((ind + 2)));
    let s1 = cons(vec![0, rp, 0], stk);
    let s2 = xa_std_pr_if_alt(r3, (ind + 2), pad, s1);
    let s3 = cons(vec![1, thn, (ind + 2)], s2);
    let s4 = cons(vec![0, pad, 0], s3);
    let s5 = cons(vec![1, tst, (ind + 4)], s4);
    let open = concat(lp, "if ");
    xa_std_pr_loop(s5, cons(open, out), lp, rp)
}

/// Pushes the optional else branch of an if form onto the pretty-printer worklist when present.
pub fn xa_std_pr_if_alt(r3: Val, ind: Val, pad: Val, stk: Val) -> Val {
    if r3.is_none() {
        stk
    } else {
        let s1 = cons(vec![1, head(r3), ind], stk);
        cons(vec![0, pad, 0], s1)
    }
}

/// Generic multi-line layout placing each argument of a head form (progn/list/and/or/catch-return) at ind + 2.
pub fn xa_std_pr_block(name: Val, items: Val, ind: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    let nind = (ind + 2);
    let pad = concat("\n", xa_std_spaces(nind));
    let s1 = cons(vec![0, rp, 0], stk);
    let s2 = xa_std_push_pretty_rev(reverse(items), nind, pad, s1);
    let open = concat(lp, name);
    xa_std_pr_loop(s2, cons(open, out), lp, rp)
}

/// Multi-line layout for while keeping the condition inline at ind + 7 and indenting body forms at ind + 2.
pub fn xa_std_pr_while(val: Val, ind: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    let cond = nth(1, val);
    let body = tail(tail(val));
    let nind = (ind + 2);
    let pad = concat("\n", xa_std_spaces(nind));
    let s1 = cons(vec![0, rp, 0], stk);
    let s2 = xa_std_push_pretty_rev(reverse(body), nind, pad, s1);
    let s3 = cons(vec![1, cond, (ind + 7)], s2);
    let open = concat(lp, "while ");
    xa_std_pr_loop(s3, cons(open, out), lp, rp)
}

/// Chooses between 88-column single-line output and form-specific multi-line layouts.
pub fn xa_std_pr_dispatch(val: Val, ind: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    let hd = head(val);
    let n = xa_std_list_len_loop(val, 0);
    if ((hd == sym("defun")) && (n >= 4)) {
        xa_std_pr_defun(val, ind, stk, out, lp, rp)
    } else {
        let flat = xa_std_format_sexp(val);
        let totlen = (flat.len() + ind);
        if (totlen <= 88) {
            xa_std_pr_loop(stk, cons(flat, out), lp, rp)
        } else if ((hd == sym("let")) && (n >= 3) && pairp(nth(1, val))) {
            xa_std_pr_let(val, ind, stk, out, lp, rp)
        } else if ((hd == sym("if")) && (n == 3)) {
            xa_std_pr_if(val, ind, stk, out, lp, rp)
        } else if ((hd == sym("if")) && (n == 4)) {
            xa_std_pr_if(val, ind, stk, out, lp, rp)
        } else if ((hd == sym("list")) && (n >= 4)) {
            xa_std_pr_block("list", tail(val), ind, stk, out, lp, rp)
        } else if ((hd == sym("catch-return")) && (n >= 2)) {
            xa_std_pr_block("catch-return", tail(val), ind, stk, out, lp, rp)
        } else if ((hd == sym("while")) && (n >= 3)) {
            xa_std_pr_while(val, ind, stk, out, lp, rp)
        } else if ((hd == sym("progn")) && (n >= 2)) {
            xa_std_pr_block("progn", tail(val), ind, stk, out, lp, rp)
        } else if ((hd == sym("and")) && (n >= 3)) {
            xa_std_pr_block("and", tail(val), ind, stk, out, lp, rp)
        } else if ((hd == sym("or")) && (n >= 3)) {
            xa_std_pr_block("or", tail(val), ind, stk, out, lp, rp)
        } else {
            xa_std_pr_loop(stk, cons(flat, out), lp, rp)
        }
    }
}

/// Iterative worklist driver (tag 0 = raw text, tag 1 = form + indent) for 88-column pretty-printing.
pub fn xa_std_pr_loop(stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    if stk.is_none() {
        xa_std_join_rev(out)
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        let val = nth(1, top);
        let ind = nth(2, top);
        if (tag == 0) {
            xa_std_pr_loop(rem, cons(val, out), lp, rp)
        } else if pairp(val).is_none() {
            xa_std_pr_loop(rem, cons(xa_std_format_sexp(val), out), lp, rp)
        } else if xa_std_proper_list_p(val).is_none() {
            xa_std_pr_loop(rem, cons(xa_std_format_sexp(val), out), lp, rp)
        } else {
            xa_std_pr_dispatch(val, ind, rem, out, lp, rp)
        }
    }
}

/// Pretty-prints top-level forms separated by blank lines with a single trailing newline.
pub fn xa_std_format_prog_loop(forms: Val, acc: Val, lp: Val, rp: Val) -> Val {
    if forms.is_none() {
        xa_std_join_rev(cons("\n", acc))
    } else {
        let job = vec![1, head(forms), 0];
        let fstr = xa_std_pr_loop(vec![job], None, lp, rp);
        let nxt = tail(forms);
        if nxt.is_none() {
            xa_std_format_prog_loop(nxt, cons(fstr, acc), lp, rp)
        } else {
            xa_std_format_prog_loop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp)
        }
    }
}

/// Formats a list of top-level forms into an 88-column program string, or "" when empty.
pub fn xa_std_format_program(forms: Val) -> Val {
    if forms.is_none() {
        ""
    } else {
        let lp = xa_std_lparen();
        let rp = xa_std_rparen();
        xa_std_format_prog_loop(forms, None, lp, rp)
    }
}

/// Recognizes ASCII whitespace bytes (space, LF, tab, CR) for the Lisp tokenizer.
pub fn xa_std_is_ws(cc: Val) -> Val {
    ((cc == 32) || ((cc == 10) || ((cc == 9) || (cc == 13))))
}

/// Advances past contiguous ASCII whitespace in a tight 3-argument loop (Stage-0 compliant).
pub fn xa_std_skip_ws(s: String, idx: i64, n: i64) -> i64 {
    if (idx >= n) {
        idx
    } else {
        let cc = al_at(s, idx);
        if ((cc == 32) || (cc == 10) || (cc == 9) || (cc == 13)) {
            xa_std_skip_ws(s, al_wrap((idx + 1)), n)
        } else {
            idx
        }
    }
}

/// Recognizes whitespace and punctuation that terminate a bare atom. The mask marks bytes
/// 9, 10, 13, 32, 34, 39, 40, 41, 44, 59; backtick (96) is outside fixnum-mask range.
pub fn xa_std_is_delim(cc: Val) -> Val {
    (((cc < 60) && (!(((576482214255011328 >> (cc & 63)) & 1) == 0))) || (cc == 96))
}

/// Advances past a ';' line comment up to (without consuming) the terminating LF or EOF.
pub fn xa_std_skip_comment(s: Val, idx: Val, n: Val) -> Val {
    let end = string_find(s, "\n", idx);
    if (end < 0) {
        n
    } else {
        end
    }
}

/// Scans from after a bare atom's first byte to its delimiter or EOF, with inlined delimiter test.
pub fn xa_std_scan_atom(s: String, idx: i64, n: i64) -> i64 {
    if (idx >= n) {
        idx
    } else {
        let cc = al_at(s, idx);
        if (cc > 96) {
            xa_std_scan_atom(s, al_wrap((idx + 1)), n)
        } else if (cc >= 60) {
            if (cc == 96) {
                idx
            } else {
                xa_std_scan_atom(s, al_wrap((idx + 1)), n)
            }
        } else if (((576482214255011328 >> (cc & 63)) & 1) == 0) {
            xa_std_scan_atom(s, al_wrap((idx + 1)), n)
        } else {
            idx
        }
    }
}

/// Decodes single-character escape codes (n, t, r, ", \), passing unrecognized escaped chars literally.
pub fn xa_std_unesc(ch: Val) -> Val {
    if (ch == "n") {
        "\n"
    } else if (ch == "t") {
        "\t"
    } else if (ch == "r") {
        "\r"
    } else if (ch == "\"") {
        "\""
    } else if (ch == "\\") {
        "\\"
    } else {
        ch
    }
}

/// Scans a string or |symbol| body up to its closing delimiter or backslash without allocating slices.
pub fn xa_std_scan_run(s: Val, idx: Val, n: Val, term: Val) -> Val {
    if (idx >= n) {
        idx
    } else {
        let cc = al_at(s, idx);
        if ((cc == term) || (cc == 92)) {
            idx
        } else {
            xa_std_scan_run(s, al_wrap((idx + 1)), n, term)
        }
    }
}

/// Scans a delimited string (34) or |symbol| (124) into (values next-idx text), or (values nil msg) if unterminated.
pub fn xa_std_scan_str(s: String, idx: i64, n: i64, acc: Vec<Val>, term: i64) -> (Option<i64>, String) {
    let e = xa_std_scan_run(s, idx, n, term);
    let acc2 = if (e > idx) {
        cons((&s[idx..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
    } else {
        acc
    };
    if (al_wrap((e + 1)) >= n) {
        if ((e < n) && (al_at(s, e) == term)) {
            (al_wrap((e + 1)), xa_std_join_rev(acc2))
        } else {
            xa_std_unclosed_token(term)
        }
    } else if (al_at(s, e) == term) {
        (al_wrap((e + 1)), xa_std_join_rev(acc2))
    } else {
        xa_std_scan_str(s, al_wrap((e + 2)), n, cons(xa_std_unesc(string_ref(s, al_wrap((e + 1)))), acc2), term)
    }
}

/// Consumes one backslash-escaped character; kept for bootstrap stdlib parity (xa-std-scan-str is self-tail-recursive).
pub fn xa_std_scan_str_esc(s: String, idx: i64, n: i64, acc: Vec<Val>, term: i64) -> (Option<i64>, String) {
    xa_std_scan_str(s, al_wrap((idx + 2)), n, cons(xa_std_unesc(string_ref(s, al_wrap((idx + 1)))), acc), term)
}

/// Slices one delimited token with no temporary chunk list on the common unescaped path.
pub fn xa_std_read_delimited(s: String, idx: i64, n: i64, term: i64) -> (Option<i64>, String) {
    let end = xa_std_scan_run(s, idx, n, term);
    if (end >= n) {
        xa_std_unclosed_token(term)
    } else if (al_at(s, end) == term) {
        (al_wrap((end + 1)), (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (al_wrap((end + 1)) >= n) {
        xa_std_unclosed_token(term)
    } else {
        xa_std_scan_str(s, al_wrap((end + 2)), n, cons(
            xa_std_unesc(string_ref(s, al_wrap((end + 1)))),
            if (end > idx) {
                vec![(&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)]
            } else {
                None
            }
        ), term)
    }
}

/// Reads one string token, preserving its case and bytes.
pub fn xa_std_tok_str(s: String, idx: i64, n: i64) -> (Option<i64>, String) {
    xa_std_read_delimited(s, idx, n, 34)
}

/// Reads one bar symbol token; the caller interns the text after a successful read.
pub fn xa_std_tok_bar(s: String, idx: i64, n: i64) -> (Option<i64>, String) {
    xa_std_read_delimited(s, idx, n, 124)
}

/// Advances from the start of a comment's body to EOF or the next line.
pub fn xa_std_tok_comment(s: String, idx: i64, n: i64) -> i64 {
    let end = xa_std_skip_comment(s, idx, n);
    if (end < n) {
        al_wrap((end + 1))
    } else {
        n
    }
}

/// Selects the same diagnostic at EOF whether or not the token contained escapes.
pub fn xa_std_unclosed_token(term: i64) -> (Option<i64>, String) {
    (None, (if (term == 34) { "Unterminated string literal" } else { "Unterminated |symbol|" }))
}

/// Checks the suffix for lexical errors, which take precedence over an earlier structural error.
/// Kept under the tokenizer's name so an older compiler can bootstrap this stdlib.
pub fn xa_std_tok_loop(s: String, idx: i64, n: i64, msg: String) -> (Symbol, Val) {
    if (idx >= n) {
        vec![sym("err"), msg]
    } else {
        let cc = al_at(s, idx);
        let next = al_wrap((idx + 1));
        if (cc == 59) {
            xa_std_tok_loop(s, xa_std_skip_comment(s, next, n), n, msg)
        } else if ((cc == 34) || (cc == 124)) {
            let (nidx, sv): (Option<i64>, String) = xa_std_read_delimited(s, next, n, cc);
            if nidx.is_none() {
                vec![sym("err"), sv]
            } else {
                xa_std_tok_loop(s, nidx, n, msg)
            }
        } else if ((cc == 44) && (next < n) && (al_at(s, next) == 64)) {
            xa_std_tok_loop(s, al_wrap((next + 1)), n, msg)
        } else if al_truthy(&(xa_std_is_delim(cc))) {
            xa_std_tok_loop(s, next, n, msg)
        } else {
            xa_std_tok_loop(s, xa_std_scan_atom(s, next, n), n, msg)
        }
    }
}

/// Checks that every byte in [idx, n) is an ASCII decimal digit '0'..'9'.
pub fn xa_std_all_digits(s: String, idx: i64, n: i64) -> bool {
    if (idx >= n) {
        true
    } else {
        let cc = al_at(s, idx);
        if ((cc < 48) || (cc > 57)) {
            None
        } else {
            xa_std_all_digits(s, al_wrap((idx + 1)), n)
        }
    }
}

/// Recognizes base-10 integer literals (optional leading '-' followed by one or more digits).
pub fn xa_std_is_int_str(s: String) -> bool {
    let n = s.len();
    if (n > 0) {
        xa_std_all_digits(s, (if ((n > 1) && (al_at(s, 0) == 45)) { 1 } else { 0 }), n)
    } else {
        None
    }
}

/// ---- f64 literal syntax ----
/// An atom token is an f64 literal iff it is  [+-]? DIGITS ( "." DIGITS )? ( [eE] [+-]? DIGITS )?  with at least one of
/// the fraction / the exponent present and nothing left over (1.5  -0.5  1e5  1.0e+22  2E-3).  "1." ".5" "1e" "e5"
/// "1.2.3" "0x1f" "a.b" "1/2" stay symbols; inf / nan have no literal.  Value: xa-std-f64-parse (correctly rounded).
/// Validates an optional [eE][+-]?DIGITS exponent suffix, returning -1 if malformed or i unchanged if absent.
pub fn xa_std_fl_exp_end(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && ((al_at(s, i) == 101) || (al_at(s, i) == 69))) {
        let j = if (((i + 1) < n) && ((al_at(s, (i + 1)) == 45) || (al_at(s, (i + 1)) == 43))) {
            (i + 2)
        } else {
            (i + 1)
        };
        let k = xa_std_f64_scan_digits(s, j, n);
        if (k == j) {
            -1
        } else {
            k
        }
    } else {
        i
    }
}

/// Tests whether an atom matches the exact f64 literal grammar (digits with fraction and/or exponent).
pub fn xa_std_fl_lit_p(s: Val) -> Val {
    let n = s.len();
    let c0 = (if (n > 0) { al_at(s, 0) } else { 0 });
    let i1 = (if ((c0 == 45) || (c0 == 43)) { 1 } else { 0 });
    let e1 = xa_std_f64_scan_digits(s, i1, n);
    if (e1 == i1) {
        None
    } else {
        let dot = ((e1 < n) && (al_at(s, e1) == 46));
        let e2 = (if al_truthy(&(dot)) { xa_std_f64_scan_digits(s, (e1 + 1), n) } else { e1 });
        if (al_truthy(&(dot)) && (e2 == (e1 + 1))) {
            None
        } else {
            let e3 = xa_std_fl_exp_end(s, e2, n);
            (if (e3 == n) { (if al_truthy(&(dot)) { dot } else { (e3 > e2) }) } else { None })
        }
    }
}

/// Folds up to 18 ASCII decimal digits directly from s[idx..end) without slicing; returns -1 on any non-digit.
pub fn xa_std_parse_fixnum(s: String, idx: i64, end: i64, acc: i64) -> i64 {
    if (idx >= end) {
        acc
    } else {
        let d = al_wrap((al_at(s, idx) - 48));
        if ((d >= 0) && (d <= 9)) {
            xa_std_parse_fixnum(s, al_wrap((idx + 1)), end, al_wrap((al_wrap((acc * 10)) + d)))
        } else {
            -1
        }
    }
}

/// Converts an atom span with zero heap allocation for t, nil, +, -, and <=18-digit fixnums.
pub fn xa_std_parse_atom(s: Val, idx: Val, end: Val, cc: Val) -> Val {
    let n = al_wrap((end - idx));
    if ((cc >= 48) && (cc <= 57)) {
        if (n == 1) {
            al_wrap((cc - 48))
        } else if (n <= 18) {
            let v = xa_std_parse_fixnum(s, al_wrap((idx + 1)), end, al_wrap((cc - 48)));
            if (v >= 0) {
                v
            } else {
                let text = (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if al_truthy(&(xa_std_fl_lit_p(text))) {
                    xa_std_f64_parse(text)
                } else {
                    string_to_symbol(text)
                }
            }
        } else {
            let text = (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if al_truthy(&(xa_std_is_int_str(text))) {
                (text as i64)
            } else if al_truthy(&(xa_std_fl_lit_p(text))) {
                xa_std_f64_parse(text)
            } else {
                string_to_symbol(text)
            }
        }
    } else if (cc == 45) {
        if (n == 1) {
            sym("-")
        } else if (n <= 19) {
            let v = xa_std_parse_fixnum(s, al_wrap((idx + 1)), end, 0);
            if (v >= 0) {
                al_wrap((0 - v))
            } else {
                let text = (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if al_truthy(&(xa_std_fl_lit_p(text))) {
                    xa_std_f64_parse(text)
                } else {
                    string_to_symbol(text)
                }
            }
        } else {
            let text = (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if al_truthy(&(xa_std_is_int_str(text))) {
                (text as i64)
            } else if al_truthy(&(xa_std_fl_lit_p(text))) {
                xa_std_f64_parse(text)
            } else {
                string_to_symbol(text)
            }
        }
    } else if ((n == 1) && ((cc == 116) || (cc == 84))) {
        true
    } else if ((n == 3) &&
        ((cc == 110) || (cc == 78)) &&
        al_truthy(&({
            let c1 = al_at(s, al_wrap((idx + 1)));
            let c2 = al_at(s, al_wrap((idx + 2)));
            (((c1 == 105) || (c1 == 73)) && ((c2 == 108) || (c2 == 76)))
        }))) {
        None
    } else if (cc == 43) {
        if (n == 1) {
            sym("+")
        } else {
            let text = (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if al_truthy(&(xa_std_fl_lit_p(text))) {
                xa_std_f64_parse(text)
            } else {
                string_to_symbol(text)
            }
        }
    } else if ((n == 1) && (cc == 46)) {
        xa_std_dot_marker()
    } else {
        string_to_symbol((&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Wraps a datum in accumulated reader-prefix symbols (quote/quasiquote/unquote*) from innermost out.
pub fn xa_std_wrap_quotes(val: Val, pfxs: Val) -> Val {
    if pfxs.is_none() {
        val
    } else {
        xa_std_wrap_quotes(vec![head(pfxs), val], tail(pfxs))
    }
}

/// A bare unescaped "." token is read as the dotted-pair marker: an f64 NaN, a value no other token can produce (there is
/// no NaN literal). Where it is not the penultimate item of a list it turns back into the symbol '.; the quoted token
/// |.| and (quote .) are ordinary symbols and never mark a dot.
pub fn xa_std_dot_marker() -> Val {
    (f64(0) / f64(0))
}

/// Identifies the NaN dotted-pair sentinel via x != x (unique because NaN has no reader literal).
pub fn xa_std_dot_p(x: Val) -> Val {
    if f64p(x) {
        (!(x == x))
    } else {
        None
    }
}

/// Restores a dotted-pair sentinel to the ordinary symbol '. when not acting as a cons separator.
pub fn xa_std_undot(x: Val) -> Val {
    if al_truthy(&(xa_std_dot_p(x))) {
        sym(".")
    } else {
        x
    }
}

/// Reverses accumulated frame elements into forward order while turning any stray dot sentinels into '.
pub fn xa_std_fix_dots(ritems: Val, acc: Val) -> Val {
    if ritems.is_none() {
        acc
    } else {
        xa_std_fix_dots(tail(ritems), cons(xa_std_undot(head(ritems)), acc))
    }
}

/// Folds reversed head items onto an explicit dotted tail while normalizing any stray dot sentinels.
pub fn xa_std_build_list_rev(ritems: Val, acc: Val) -> Val {
    if ritems.is_none() {
        acc
    } else {
        xa_std_build_list_rev(tail(ritems), cons(xa_std_undot(head(ritems)), acc))
    }
}

/// Checks whether a reversed frame has >= 3 items with a bare dot sentinel in penultimate position.
pub fn xa_std_dot_penult_p(ritems: Val) -> Val {
    if pairp(ritems) {
        if pairp(tail(ritems)) {
            (if pairp(tail(tail(ritems))) { xa_std_dot_p(nth(1, ritems)) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Closes a (...) frame into a dotted pair list when penultimate is a bare dot, else a proper list.
pub fn xa_std_close_list(ritems: Val) -> Val {
    if al_truthy(&(xa_std_dot_penult_p(ritems))) {
        xa_std_build_list_rev(tail(tail(ritems)), xa_std_undot(head(ritems)))
    } else {
        xa_std_fix_dots(ritems, None)
    }
}

/// Closes a vector after the caller has rejected dotted-pair syntax.
pub fn xa_std_close_vec(items: Vec<Val>) -> Val {
    apply(vec, xa_std_fix_dots(items, None))
}

/// Constructs the active frame's value: dot-free frames use native reverse directly without scanning for sentinels.
pub fn xa_std_close_frame(kind: i64, items: Vec<Val>) -> Val {
    if (kind == 1) {
        reverse(items)
    } else if (kind == 2) {
        apply(vec, reverse(items))
    } else if (kind == 5) {
        xa_std_close_list(items)
    } else {
        xa_std_close_vec(items)
    }
}

/// Finalizes the top-level frame or reports an unmatched opening delimiter or prefix.
pub fn xa_std_parse_end(items: Val, pfx: Val, parents: Val) -> (Symbol, Val) {
    if ((!parents.is_none()) || (!pfx.is_none())) {
        vec![sym("err"), "Unclosed '(' or '#(' or dangling quote"]
    } else {
        vec![sym("ok"), xa_std_fix_dots(items, None)]
    }
}

/// Wraps pending prefixes and adds a non-dot value to the current frame (kept for bootstrap stdlib parity).
pub fn xa_std_attach(val: Val, s: String, idx: i64, n: i64, items: Val, pfx: Val, kind: i64, parents: Val) -> (Symbol, Val) {
    let v = (if pfx.is_none() { val } else { xa_std_wrap_quotes(val, pfx) });
    xa_std_parse_loop(s, idx, n, cons(v, items), None, kind, parents)
}

/// Closes the active frame (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
pub fn xa_std_parse_rparen(s: String, idx: i64, n: i64, items: Val, pfx: Val, kind: i64, parents: Val) -> (Symbol, Val) {
    if parents.is_none() {
        xa_std_tok_loop(s, idx, n, "Unexpected ')'")
    } else if (!pfx.is_none()) {
        xa_std_tok_loop(s, idx, n, "Dangling quote before ')'")
    } else if ((kind == 6) && al_truthy(&(xa_std_dot_penult_p(items)))) {
        xa_std_tok_loop(s, idx, n, "Dotted pair syntax not allowed inside vector literal")
    } else {
        let val = xa_std_close_frame(kind, items);
        let parent = head(parents);
        let head_2 = head(parent);
        let ppfx = tail(parent);
        let v = (if ppfx.is_none() { val } else { xa_std_wrap_quotes(val, ppfx) });
        xa_std_parse_loop(s, idx, n, cons(v, tail(head_2)), None, head(head_2), tail(parents))
    }
}

/// Reads an escaped string or symbol (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
pub fn xa_std_parse_delimited(s: String, idx: i64, n: i64, items: Val, pfx: Val, kind: i64, parents: Val, cc: i64) -> (Symbol, Val) {
    let (nidx, sv): (Option<i64>, String) = xa_std_read_delimited(s, idx, n, cc);
    if nidx.is_none() {
        vec![sym("err"), sv]
    } else {
        let val = (if (cc == 124) { string_to_symbol(sv) } else { sv });
        let v = (if pfx.is_none() { val } else { xa_std_wrap_quotes(val, pfx) });
        xa_std_parse_loop(s, nidx, n, cons(v, items), None, kind, parents)
    }
}

/// Reads directly into reversed frame elements; bit 2 of kind marks frames containing a bare '.' sentinel.
/// Strictly self-tail-recursive so Wasm32 `--wasm-no-tail-call` parses arbitrarily large inputs in O(1) stack.
pub fn xa_std_parse_loop(s: String, idx: i64, n: i64, items: Val, pfx: Val, kind: i64, parents: Val) -> (Symbol, Val) {
    let idx_2 = xa_std_skip_ws(s, idx, n);
    if (idx_2 >= n) {
        if (parents.is_none() && pfx.is_none() && (kind == 0)) {
            vec![sym("ok"), reverse(items)]
        } else {
            xa_std_parse_end(items, pfx, parents)
        }
    } else {
        let cc = al_at(s, idx_2);
        let next = al_wrap((idx_2 + 1));
        if (cc == 40) {
            xa_std_parse_loop(s, next, n, None, None, 1, cons(cons(cons(kind, items), pfx), parents))
        } else if (cc == 41) {
            if parents.is_none() {
                xa_std_tok_loop(s, next, n, "Unexpected ')'")
            } else if (!pfx.is_none()) {
                xa_std_tok_loop(s, next, n, "Dangling quote before ')'")
            } else if ((kind == 6) && al_truthy(&(xa_std_dot_penult_p(items)))) {
                xa_std_tok_loop(s, next, n, "Dotted pair syntax not allowed inside vector literal")
            } else {
                let val = xa_std_close_frame(kind, items);
                let parent = head(parents);
                let head_2 = head(parent);
                let ppfx = tail(parent);
                let v = (if ppfx.is_none() { val } else { xa_std_wrap_quotes(val, ppfx) });
                xa_std_parse_loop(s, next, n, cons(v, tail(head_2)), None, head(head_2), tail(parents))
            }
        } else if (cc == 59) {
            xa_std_parse_loop(s, xa_std_skip_comment(s, next, n), n, items, pfx, kind, parents)
        } else if ((cc == 35) && (next < n) && (al_at(s, next) == 40)) {
            xa_std_parse_loop(s, al_wrap((next + 1)), n, None, None, 2, cons(cons(cons(kind, items), pfx), parents))
        } else if (cc == 39) {
            xa_std_parse_loop(s, next, n, items, cons(sym("quote"), pfx), kind, parents)
        } else if (cc == 96) {
            xa_std_parse_loop(s, next, n, items, cons(sym("quasiquote"), pfx), kind, parents)
        } else if (cc == 44) {
            if ((next < n) && (al_at(s, next) == 64)) {
                xa_std_parse_loop(s, al_wrap((next + 1)), n, items, cons(sym("unquote-splicing"), pfx), kind, parents)
            } else {
                xa_std_parse_loop(s, next, n, items, cons(sym("unquote"), pfx), kind, parents)
            }
        } else if ((cc == 34) || (cc == 124)) {
            let (nidx, sv): (Option<i64>, String) = xa_std_read_delimited(s, next, n, cc);
            if nidx.is_none() {
                vec![sym("err"), sv]
            } else {
                let val = (if (cc == 124) { string_to_symbol(sv) } else { sv });
                let v = (if pfx.is_none() { val } else { xa_std_wrap_quotes(val, pfx) });
                xa_std_parse_loop(s, nidx, n, cons(v, items), None, kind, parents)
            }
        } else {
            let end = xa_std_scan_atom(s, next, n);
            if ((end == next) && (cc == 46)) {
                if pfx.is_none() {
                    xa_std_parse_loop(s, end, n, cons(xa_std_dot_marker(), items), None, (kind | 4), parents)
                } else {
                    xa_std_parse_loop(s, end, n, cons(xa_std_wrap_quotes(sym("."), pfx), items), None, kind, parents)
                }
            } else {
                let val = xa_std_parse_atom(s, idx_2, end, cc);
                let v = (if pfx.is_none() { val } else { xa_std_wrap_quotes(val, pfx) });
                xa_std_parse_loop(s, end, n, cons(v, items), None, kind, parents)
            }
        }
    }
}

/// Pure shared reader core, skipping a line-0 shebang and returning #(ok forms) or #(err msg).
pub fn xa_std_parse_lisp_try(src: Val) -> (Symbol, Val) {
    let n = src.len();
    let start = if ((n >= 2) && al_truthy(&(string_eq_at(src, 0, "#!")))) {
        xa_std_tok_comment(src, 2, n)
    } else {
        0
    };
    xa_std_parse_loop(src, start, n, None, None, 0, None)
}

/// Tail-recursive Lisp reader that raises the shared reader's syntax diagnostic.
pub fn xa_std_parse_lisp(src: Val) -> Vec<Val> {
    let r = xa_std_parse_lisp_try(src);
    if al_eq(r[0], sym("ok")) {
        r[1]
    } else {
        panic!("{}", r[1]);
    }
}

/// ---- Symbol printing: |bars| only when the plain name would not read back as the same symbol ----
/// A plain symbol prints as its name. A name that is empty, "nil", integer-like (xa-std-is-int-str), float-like (xa-std-fl-lit-p), ".",
/// starts with "#", or contains whitespace / ( ) ; ' " ` , | \ prints as |name| with "|" and "\" escaped
/// as \| and \\ (every other byte raw). Both readers read |...| (at the start of a token) as that symbol.
/// Tests whether a byte requires bar quoting, using the same delimiter set as the reader.
pub fn xa_std_sym_bad_char(cc: Val) -> Val {
    al_or(xa_std_is_delim(cc), || ((cc == 124) || (cc == 92)))
}

/// Scans a symbol's bytes to detect any character that forces |...| bar-quoting.
pub fn xa_std_sym_scan(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_std_sym_bad_char(al_at(s, i)))) {
        true
    } else {
        xa_std_sym_scan(s, (i + 1), n)
    }
}

/// Decides whether a symbol must print with bars to round-trip as a symbol.
pub fn xa_std_sym_needs_bar(s: Val) -> Val {
    let n = s.len();
    let cc = (if (n == 0) { 0 } else { al_at(s, 0) });
    if (n == 0) {
        true
    } else {
        if (cc == 35) {
            true
        } else {
            if ((cc == 46) && (n == 1)) {
                true
            } else {
                if (s == "nil") {
                    true
                } else {
                    al_or(
                        if ((cc == 45) || (cc == 43) || ((cc >= 48) && (cc <= 57))) {
                            al_or(xa_std_is_int_str(s), || xa_std_fl_lit_p(s))
                        } else {
                            None
                        },
                        || xa_std_sym_scan(s, 0, n)
                    )
                }
            }
        }
    }
}

/// Scans ahead inside a bar-quoted symbol name to the next '|' or '\' requiring a backslash escape.
pub fn xa_std_sym_bar_run(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        i
    } else {
        let cc = al_at(s, i);
        if ((cc == 124) || (cc == 92)) {
            i
        } else {
            xa_std_sym_bar_run(s, (i + 1), n)
        }
    }
}

/// Wraps a symbol name in |...| while escaping only '|' and '\' and slicing plain spans verbatim.
pub fn xa_std_sym_bar_esc(s: Val, i: Val, n: Val, acc: Val) -> Val {
    let e = xa_std_sym_bar_run(s, i, n);
    let acc2 = if (e > i) {
        cons((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
    } else {
        acc
    };
    if (e >= n) {
        xa_std_join_rev(cons("|", acc2))
    } else {
        xa_std_sym_bar_esc(s, (e + 1), n, cons((if (al_at(s, e) == 124) { "\\|" } else { "\\\\" }), acc2))
    }
}

/// Returns a symbol's round-trip-safe printed form, bar-quoting only when plain syntax would misparse.
pub fn xa_std_sym_repr(s: Val) -> Val {
    if al_truthy(&(xa_std_sym_needs_bar(s))) {
        xa_std_sym_bar_esc(s, 0, s.len(), vec!["|"])
    } else {
        s
    }
}

/// ---- exact big-integer helper for the f64 parser fallback (f64 -> text is native: Ryu in the runtime, rt_ryu) ----
/// Tail-recursive exponentiation by squaring for exact BigInt powers of 2 and 10.
pub fn xa_std_pow(b: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else if (al_mod(n, 2) == 1) {
        xa_std_pow((b * b), al_div(n, 2), (acc * b))
    } else {
        xa_std_pow((b * b), al_div(n, 2), acc)
    }
}

/// Returns exact 2^64 as an f64 for 64-bit exponent steps in xa-std-f64-ldexp.
pub fn xa_std_f_two64() -> Val {
    (f64(4294967296) * f64(4294967296))
}

/// ---- string -> f64, correctly rounded (nearest, ties to even): the exact fallback of the f64 parser. The runtime's fast
/// path handles <= 15 digits with |exponent| <= 22; everything else goes to the native Eisel-Lemire (rt_el_scan), which
/// hands the rare undecided cases (subnormals, values within rounding distance of a halfway point) here through the
/// hook xfn___xa_f64_parse ----
/// Computes the bit-length of a positive integer one bit at a time once below 2^64.
pub fn xa_std_bitlen_lo(n: Val, acc: Val) -> Val {
    if (n < 1) {
        acc
    } else {
        xa_std_bitlen_lo(al_div(n, 2), (acc + 1))
    }
}

/// Computes exact BigInt bit-length in 64-bit chunks before falling through to xa-std-bitlen-lo.
pub fn xa_std_bitlen(n: Val, acc: Val, p64: Val) -> Val {
    if (n >= p64) {
        xa_std_bitlen(al_div(n, p64), (acc + 64), p64)
    } else {
        xa_std_bitlen_lo(n, acc)
    }
}

/// Scales an exact ratio (num/den) by 2^k, shifting numerator for k >= 0 or denominator for k < 0.
pub fn xa_std_nd_scaled(num: Val, den: Val, k: i64) -> (Val, Val) {
    if (k >= 0) {
        ((num * xa_std_pow(2, k, 1)), den)
    } else {
        (num, (den * xa_std_pow(2, (0 - k), 1)))
    }
}

/// Multiplies an f64 by 2^(-k) using exact power-of-two steps (2^64 and 2) without introducing rounding error.
pub fn xa_std_f64_ldexp(x: Val, k: Val) -> Val {
    if (k >= 64) {
        xa_std_f64_ldexp((x / xa_std_f_two64()), (k - 64))
    } else if (k >= 1) {
        xa_std_f64_ldexp((x / f64(2)), (k - 1))
    } else if (k <= -64) {
        xa_std_f64_ldexp((x * xa_std_f_two64()), (k + 64))
    } else if (k <= -1) {
        xa_std_f64_ldexp((x * f64(2)), (k + 1))
    } else {
        x
    }
}

/// Scales the rounded 53-bit significand q by 2^(-k) and applies sign, overflowing to +-inf past 2^1024.
pub fn xa_std_f64_build(q: Val, k: Val, neg: Val) -> Val {
    let x = (if ((xa_std_bitlen_lo(q, 0) - k) > 1024) { f64("inf") } else { xa_std_f64_ldexp(f64(q), k) });
    if al_truthy(&(neg)) {
        (x * f64(-1))
    } else {
        x
    }
}

/// Rounds exact scaled ratio (num/den)*2^k via IEEE-754 nearest-even before assembling the f64.
pub fn xa_std_f64_round(num: Val, den: Val, k: i64, neg: Val) -> Val {
    let (nn, dd) = xa_std_nd_scaled(num, den, k);
    let q = al_div(nn, dd);
    let r2 = (al_mod(nn, dd) * 2);
    xa_std_f64_build((if (r2 > dd) { (q + 1) } else { (if (r2 < dd) { q } else { (if (al_mod(q, 2) == 1) { (q + 1) } else { q }) }) }), k, neg)
}

/// Picks the binary shift placing num/den into the 53-bit normal significand band (clamping at subnormal 1074).
pub fn xa_std_f64_from_ratio(num: Val, den: Val, neg: Val) -> Val {
    let p64 = xa_std_pow(2, 64, 1);
    let k0 = (52 - (xa_std_bitlen(num, 0, p64) - xa_std_bitlen(den, 0, p64)));
    let (nn, dd) = xa_std_nd_scaled(num, den, k0);
    let k1 = (if (al_div(nn, dd) < 4503599627370496) { (k0 + 1) } else { k0 });
    xa_std_f64_round(num, den, (if (k1 > 1074) { 1074 } else { k1 }), neg)
}

/// Converts decimal d * 10^e to f64, short-circuiting guaranteed overflow/underflow before exact BigInt scaling.
pub fn xa_std_f64_conv(d: Val, e: Val, l: Val, neg: Val) -> Val {
    if (((l - 1) + e) >= 309) {
        if al_truthy(&(neg)) {
            f64("-inf")
        } else {
            f64("inf")
        }
    } else if ((l + e) <= -326) {
        if al_truthy(&(neg)) {
            (f64(0) * f64(-1))
        } else {
            f64(0)
        }
    } else if (e >= 0) {
        xa_std_f64_from_ratio((d * xa_std_pow(10, e, 1)), 1, neg)
    } else {
        xa_std_f64_from_ratio(d, xa_std_pow(10, (0 - e), 1), neg)
    }
}

/// Advances past leading ASCII whitespace before parsing an f64 string.
pub fn xa_std_f64_skipws(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 9) || (c == 10) || (c == 13)) {
            xa_std_f64_skipws(s, (i + 1), n)
        } else {
            i
        }
    }
}

/// Scans a maximal contiguous run of ASCII decimal digits and returns the stopping index.
pub fn xa_std_f64_scan_digits(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xa_std_f64_scan_digits(s, (i + 1), n)
        } else {
            i
        }
    }
}

/// Parses an unsigned exponent, saturating past 10^14 to avoid huge BigInt exponents while preserving overflow/underflow.
pub fn xa_std_f64_exp_val(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xa_std_f64_exp_val(s, (i + 1), n, (if (acc > 100000000000000) { acc } else { ((acc * 10) + (c - 48)) }))
        } else {
            acc
        }
    }
}

/// Parses an optional signed [eE][+-]?DIGITS exponent suffix, returning 0 if absent.
pub fn xa_std_f64_exp(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && ((al_at(s, i) == 101) || (al_at(s, i) == 69))) {
        let c = (if ((i + 1) < n) { al_at(s, (i + 1)) } else { 0 });
        if (c == 45) {
            (0 - xa_std_f64_exp_val(s, (i + 2), n, 0))
        } else if (c == 43) {
            xa_std_f64_exp_val(s, (i + 2), n, 0)
        } else {
            xa_std_f64_exp_val(s, (i + 1), n, 0)
        }
    } else {
        0
    }
}

/// Advances past leading '0' characters in the concatenated decimal significand.
pub fn xa_std_f64_lead0(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && (al_at(s, i) == 48)) {
        xa_std_f64_lead0(s, (i + 1), n)
    } else {
        i
    }
}

/// Checks whether any truncated trailing digit is nonzero to compute the sticky rounding digit.
pub fn xa_std_f64_any_nz(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if (al_at(s, i) == 48) {
        xa_std_f64_any_nz(s, (i + 1), n)
    } else {
        true
    }
}

/// Normalizes decimal significand digits (preserving -0.0) and truncates past 800 digits with a sticky digit.
pub fn xa_std_f64_from_digits(all: Val, f: Val, ex: Val, neg: Val) -> Val {
    let nl = all.len();
    let z = xa_std_f64_lead0(all, 0, nl);
    if (z >= nl) {
        if al_truthy(&(neg)) {
            (f64(0) * f64(-1))
        } else {
            f64(0)
        }
    } else {
        let sig = (nl - z);
        if (sig > 800) {
            let d = ((concat((&all[z..(z + 800)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (if al_truthy(&(xa_std_f64_any_nz(all, (z + 800), nl))) { "1" } else { "0" }))) as i64);
            xa_std_f64_conv(d, ((ex - f) + (sig - 801)), 801, neg)
        } else {
            xa_std_f64_conv(((&all[z..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64), (ex - f), sig, neg)
        }
    }
}

/// Exact round-to-nearest-even decimal string to f64 parser backing parse-lisp and runtime hook xfn___xa_f64_parse.
pub fn xa_std_f64_parse(s: Val) -> Val {
    let n = s.len();
    let i0 = xa_std_f64_skipws(s, 0, n);
    let c0 = (if (i0 < n) { al_at(s, i0) } else { 0 });
    let i1 = (if ((c0 == 45) || (c0 == 43)) { (i0 + 1) } else { i0 });
    let e1 = xa_std_f64_scan_digits(s, i1, n);
    let dot = ((e1 < n) && (al_at(s, e1) == 46));
    let e2 = (if al_truthy(&(dot)) { xa_std_f64_scan_digits(s, (e1 + 1), n) } else { e1 });
    let fs = if al_truthy(&(dot)) {
        (&s[(e1 + 1)..e2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        ""
    };
    xa_std_f64_from_digits(concat((&s[i1..e1] /* approximate: byte-string sub, panics off a UTF-8 boundary */), fs), fs.len(), xa_std_f64_exp(s, e2, n), ((c0 == 45) && ((e1 > i1) || (e2 > (e1 + 1)))))
}

/// Maps a 4-bit nibble (0..15) to its lowercase hex digit for JSON \u00xx escapes.
pub fn xa_std_jx_hex(d: Val) -> Val {
    (&"0123456789abcdef"[d..al_wrap((d + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Encodes a single byte as a JSON \u00xx escape sequence.
pub fn xa_std_jx_u00(c: Val) -> Val {
    concat("\\u00", concat(xa_std_jx_hex((c >> 4)), xa_std_jx_hex((c & 15))))
}

/// Tests whether byte i is a valid UTF-8 continuation byte (0x80..0xBF).
pub fn xa_std_jx_cont(s: Val, i: Val, n: Val) -> Val {
    if (i < n) {
        let b = al_at(s, i);
        ((b >= 128) && (b < 192))
    } else {
        None
    }
}

/// Checks that byte i is in bounds and within [lo, hi] for UTF-8 boundary validation.
pub fn xa_std_jx_in(s: Val, i: Val, n: Val, lo: Val, hi: Val) -> Val {
    if (i < n) {
        let b = al_at(s, i);
        ((b >= lo) && (b <= hi))
    } else {
        None
    }
}

/// Validates a 4-byte UTF-8 sequence (0xF0..0xF4), rejecting overlong encodings and > U+10FFFF.
pub fn xa_std_jx_seq4(s: Val, i: Val, n: Val, c: Val) -> Val {
    if al_truthy(&((if (c == 240) { xa_std_jx_in(s, al_wrap((i + 1)), n, 144, 191) } else { (if (c == 244) { xa_std_jx_in(s, al_wrap((i + 1)), n, 128, 143) } else { xa_std_jx_cont(s, al_wrap((i + 1)), n) }) }))) {
        if al_truthy(&(xa_std_jx_cont(s, al_wrap((i + 2)), n))) {
            xa_std_jx_cont(s, al_wrap((i + 3)), n)
        } else {
            None
        }
    } else {
        None
    }
}

/// Validates a 3-byte UTF-8 sequence (0xE0..0xEF), rejecting overlong encodings and UTF-16 surrogates.
pub fn xa_std_jx_seq3(s: Val, i: Val, n: Val, c: Val) -> Val {
    if (c == 224) {
        if al_truthy(&(xa_std_jx_in(s, al_wrap((i + 1)), n, 160, 191))) {
            xa_std_jx_cont(s, al_wrap((i + 2)), n)
        } else {
            None
        }
    } else if (c == 237) {
        if al_truthy(&(xa_std_jx_in(s, al_wrap((i + 1)), n, 128, 159))) {
            xa_std_jx_cont(s, al_wrap((i + 2)), n)
        } else {
            None
        }
    } else {
        if al_truthy(&(xa_std_jx_cont(s, al_wrap((i + 1)), n))) {
            xa_std_jx_cont(s, al_wrap((i + 2)), n)
        } else {
            None
        }
    }
}

/// Returns the byte width (2, 3, or 4) of a valid multi-byte UTF-8 sequence at i, or 0 if invalid.
pub fn xa_std_jx_seq(s: Val, i: Val, n: Val, c: Val) -> Val {
    if ((c >= 194) && (c <= 223)) {
        if al_truthy(&(xa_std_jx_cont(s, al_wrap((i + 1)), n))) {
            2
        } else {
            0
        }
    } else if ((c >= 224) && (c <= 239)) {
        if al_truthy(&(xa_std_jx_seq3(s, i, n, c))) {
            3
        } else {
            0
        }
    } else if ((c >= 240) && (c <= 244) && al_truthy(&(xa_std_jx_seq4(s, i, n, c)))) {
        4
    } else {
        0
    }
}

/// Escapes JSON-special ASCII bytes and control characters (< 0x20) while passing printable ASCII raw.
pub fn xa_std_jx_ascii(s: Val, i: Val, c: Val) -> Val {
    if (c == 34) {
        "\\\""
    } else if (c == 92) {
        "\\\\"
    } else if (c == 10) {
        "\\n"
    } else if (c == 13) {
        "\\r"
    } else if (c == 9) {
        "\\t"
    } else if (c < 32) {
        xa_std_jx_u00(c)
    } else {
        (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Scans a run of ordinary ASCII for the compiler's JSON writer, outside the embedded stdlib interface.
pub fn xa_json_ascii_end(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if ((c < 32) || (c >= 128) || (c == 34) || (c == 92)) {
            i
        } else {
            xa_json_ascii_end(s, al_wrap((i + 1)), n)
        }
    }
}

/// Walks string bytes, preserving valid multi-byte UTF-8 and escaping control or invalid bytes as \u00xx.
pub fn xa_std_jx_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_std_join_rev(acc)
    } else {
        let c = al_at(s, i);
        if ((c >= 32) && (c < 128) && (!(c == 34)) && (!(c == 92))) {
            let end = xa_json_ascii_end(s, al_wrap((i + 1)), n);
            xa_std_jx_loop(s, end, n, cons((&s[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else if (c < 128) {
            xa_std_jx_loop(s, al_wrap((i + 1)), n, cons(xa_std_jx_ascii(s, i, c), acc))
        } else {
            let k = xa_std_jx_seq(s, i, n, c);
            if (k > 0) {
                xa_std_jx_loop(s, al_wrap((i + k)), n, cons((&s[i..al_wrap((i + k))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
            } else {
                xa_std_jx_loop(s, al_wrap((i + 1)), n, cons(xa_std_jx_u00(c), acc))
            }
        }
    }
}

/// Serializes an Alien string as a double-quoted, UTF-8-safe JSON string literal.
pub fn xa_std_json_str(s: Val) -> Val {
    concat("\"", concat(xa_std_jx_loop(s, 0, s.len(), None), "\""))
}

/// --- map-keys canonical order -------------------------------------------------------------------------------------
/// (map-keys m) hands the raw HAMT key list (whose order depends on the per-process hash seed) to xa-std-sort-keys
/// through the runtime hook xfn___xa_sort_keys. Canonical order: integers (fixnum/BigInt, numeric), f64 (numeric,
/// -0.0 before +0.0, NaN last), strings (bytewise), symbols (by name, bytewise), nil, pairs (car then cdr), vectors
/// (length, then elements), maps (size, then sorted key list, then values in that key order), slices (bytes), i64-vecs
/// (length, then elements), f64-vecs (11), f32-vecs (12), i32-vecs (13), u8-vecs (14) by kind rank, length, then
/// elements, and every other handle (pids, futures, closures) at rank 10 by printed form. Note: pure Lisp here has no
/// f64->bits builtin, so distinct NaN payloads and closures with identical printed forms tie; Stage-0 VM orders f64/NaN
/// ties by raw IEEE bits and handle ties by stable per-object ID.
/// Identifies an f64-vec by its "#<f64-vec:" printed prefix where no dedicated Lisp predicate exists.
pub fn xa_std_f64v_name_p(s: Val) -> Val {
    if (s.len() >= 10) {
        ((&s[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "#<f64-vec:")
    } else {
        None
    }
}

/// Classifies remaining types without fast predicates (slices, packed typed vectors, handles, f64) via format-sexp.
pub fn xa_std_kr_tail(v: Val) -> Val {
    let s = format_sexp(v);
    let c = al_at(s, 0);
    let n = s.len();
    if (c == 34) {
        8
    } else if (c == 35) {
        if al_truthy(&(xa_std_f64v_name_p(s))) {
            11
        } else if ((n >= 10) &&
            ((&s[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "#<f32-vec:")) {
            12
        } else if ((n >= 10) &&
            ((&s[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "#<i32-vec:")) {
            13
        } else if ((n >= 9) &&
            ((&s[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "#<u8-vec:")) {
            14
        } else {
            10
        }
    } else {
        1
    }
}

/// Assigns each Alien value its canonical type rank (0..14) for deterministic map-keys ordering.
pub fn xa_std_kr(v: Val) -> Val {
    if stringp(v) {
        2
    } else if numberp(v) {
        0
    } else if symbolp(v) {
        3
    } else if v.is_none() {
        4
    } else if pairp(v) {
        5
    } else if vecp(v) {
        6
    } else if mapp(v) {
        7
    } else if i64_vecp(v) {
        9
    } else {
        xa_std_kr_tail(v)
    }
}

/// Three-way numeric comparator (-1, 0, 1) for exact integers (fixnums and BigInts).
pub fn xa_std_cmp_num(a: Val, b: Val) -> Val {
    if (a < b) {
        -1
    } else if (a > b) {
        1
    } else {
        0
    }
}

/// Total three-way f64 order placing -0.0 before +0.0 (via reciprocal sign) and NaN last.
pub fn xa_std_cmp_f64(a: Val, b: Val) -> Val {
    if (a < b) {
        -1
    } else if (a > b) {
        1
    } else if (a == b) {
        if (a == f64(0)) {
            let ra = (f64(1) / a);
            let rb = (f64(1) / b);
            if (ra < rb) {
                -1
            } else if (ra > rb) {
                1
            } else {
                0
            }
        } else {
            0
        }
    } else if (a == a) {
        -1
    } else if (b == b) {
        1
    } else {
        0
    }
}

/// Tail-recursive unsigned bytewise comparison over [i, lim), returning -1, 1, or 0 on tie.
pub fn xa_std_cmp_str_loop(a: Val, b: Val, i: Val, lim: Val) -> Val {
    if (i >= lim) {
        0
    } else {
        let d = al_wrap((al_at(a, i) - al_at(b, i)));
        if (d == 0) {
            xa_std_cmp_str_loop(a, b, al_wrap((i + 1)), lim)
        } else if (d < 0) {
            -1
        } else {
            1
        }
    }
}

/// Stage-0 prefix comparator stub delegating to bytewise xa-std-cmp-str-loop (embedded stdlib uses bytes-u32-at).
pub fn xa_std_cmp_str_u32(a: Val, b: Val, i: Val, lim: Val) -> Val {
    xa_std_cmp_str_loop(a, b, i, lim)
}

/// Unsigned bytewise three-way string comparator with eq and byte-0 fast paths.
pub fn xa_std_cmp_str(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        0
    } else {
        let na = a.len();
        let nb = b.len();
        if (na > 0) {
            if (nb > 0) {
                let d0 = al_wrap((al_at(a, 0) - al_at(b, 0)));
                if (d0 == 0) {
                    let lim = (if (na < nb) { na } else { nb });
                    let c = (if (lim >= 5) { xa_std_cmp_str_u32(a, b, 1, lim) } else { xa_std_cmp_str_loop(a, b, 1, lim) });
                    if (c == 0) {
                        if (na < nb) {
                            -1
                        } else if (na > nb) {
                            1
                        } else {
                            0
                        }
                    } else {
                        c
                    }
                } else if (d0 < 0) {
                    -1
                } else {
                    1
                }
            } else {
                1
            }
        } else if (nb == 0) {
            0
        } else {
            -1
        }
    }
}

/// Element-wise integer comparator for equal-length packed integer vectors (i64/i32/u8-vec).
pub fn xa_std_pk_loop(r: Val, a: Val, b: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        0
    } else {
        let va = (if (r == 9) { al_vec_ref(a, i) } else { al_at(a, i) });
        let vb = (if (r == 9) { al_vec_ref(b, i) } else { al_at(b, i) });
        let c = xa_std_cmp_num(va, vb);
        if (c == 0) {
            xa_std_pk_loop(r, a, b, al_wrap((i + 1)), n)
        } else {
            c
        }
    }
}

/// Compares packed integer vectors by length first, then element-wise.
pub fn xa_std_pk_cmp(r: Val, a: Val, b: Val) -> Val {
    let la = (if (r == 9) { a.len() } else { a.len() });
    let lb = (if (r == 9) { b.len() } else { b.len() });
    if (la < lb) {
        -1
    } else if (la > lb) {
        1
    } else {
        xa_std_pk_loop(r, a, b, 0, la)
    }
}

/// Dispatches same-rank comparisons for atomic ranks (int, f64, str, symbol name, nil).
pub fn xa_std_atom_cmp(r: Val, a: Val, b: Val) -> Val {
    if (r == 2) {
        xa_std_cmp_str(a, b)
    } else if (r == 0) {
        xa_std_cmp_num(a, b)
    } else if (r == 3) {
        xa_std_cmp_str(a.to_string(), b.to_string())
    } else if (r == 1) {
        xa_std_cmp_f64(a, b)
    } else {
        0
    }
}

/// Pushes paired vector elements in reverse index order onto the worklist so index 0 compares first.
pub fn xa_std_push_elems(a: Val, b: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_std_push_elems(a, b, al_wrap((i - 1)), cons(cons(al_vec_ref(a, i), al_vec_ref(b, i)), acc))
    }
}

/// Collects map values aligned with its sorted key list for canonical map-to-map comparison.
pub fn xa_std_map_vals(m: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        xa_std_map_vals(m, tail(ks), cons(m.get(head(ks)), acc))
    }
}

/// Compares two vectors by length first, then schedules element pairs on the comparison stack.
pub fn xa_std_kcmp_vec(a: Val, b: Val, la: Val, lb: Val, rest: Val) -> Val {
    if (la < lb) {
        -1
    } else if (la > lb) {
        1
    } else {
        xa_std_kcmp_loop(xa_std_push_elems(a, b, al_wrap((la - 1)), rest))
    }
}

/// Compares two maps by size, then by sorted key lists, then by values in that canonical key order.
pub fn xa_std_kcmp_map(a: Val, b: Val, rest: Val) -> Val {
    let la = a.len();
    let lb = b.len();
    if (la < lb) {
        -1
    } else if (la > lb) {
        1
    } else {
        let ka = map_keys(a);
        let kb = map_keys(b);
        xa_std_kcmp_loop(cons(cons(ka, kb), cons(cons(xa_std_map_vals(a, ka, None), xa_std_map_vals(b, kb, None)), rest)))
    }
}

/// Element-wise total f64 comparator for equal-length packed float vectors (f64/f32-vec).
pub fn xa_std_fv_loop(r: Val, a: Val, b: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        0
    } else {
        let va = (if (r == 11) { al_vec_ref(a, i) } else { al_at(a, i) });
        let vb = (if (r == 11) { al_vec_ref(b, i) } else { al_at(b, i) });
        let c = xa_std_cmp_f64(va, vb);
        if (c == 0) {
            xa_std_fv_loop(r, a, b, al_wrap((i + 1)), n)
        } else {
            c
        }
    }
}

/// Compares packed float vectors by length first, then element-wise via xa-std-cmp-f64.
pub fn xa_std_fv_cmp(r: Val, a: Val, b: Val) -> Val {
    let la = (if (r == 11) { a.len() } else { a.len() });
    let lb = (if (r == 11) { b.len() } else { b.len() });
    if (la < lb) {
        -1
    } else if (la > lb) {
        1
    } else {
        xa_std_fv_loop(r, a, b, 0, la)
    }
}

/// Compares packed numeric vectors, slices, and opaque handles, continuing the stack on ties.
pub fn xa_std_kcmp_raw(r: Val, a: Val, b: Val, rest: Val) -> Val {
    let c = (if ((r == 9) || (r == 13) || (r == 14)) { xa_std_pk_cmp(r, a, b) } else { (if ((r == 11) || (r == 12)) { xa_std_fv_cmp(r, a, b) } else { xa_std_cmp_str(a.to_string(), b.to_string()) }) });
    if (c == 0) {
        xa_std_kcmp_loop(rest)
    } else {
        c
    }
}

/// Expands same-rank compound keys (pair, vec, map) onto the worklist or delegates to xa-std-kcmp-raw.
pub fn xa_std_kcmp_step(r: Val, a: Val, b: Val, rest: Val) -> Val {
    if (r == 5) {
        xa_std_kcmp_loop(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rest)))
    } else if (r == 6) {
        xa_std_kcmp_vec(a, b, a.len(), b.len(), rest)
    } else if (r == 7) {
        xa_std_kcmp_map(a, b, rest)
    } else {
        xa_std_kcmp_raw(r, a, b, rest)
    }
}

/// Iterative worklist comparator over (a . b) pairs preventing stack overflow on deeply nested keys.
pub fn xa_std_kcmp_loop(stk: Val) -> Val {
    if stk.is_none() {
        0
    } else {
        let pr = head(stk);
        let a = head(pr);
        let b = tail(pr);
        if (stringp(a) && stringp(b)) {
            let c = xa_std_cmp_str(a, b);
            if (c == 0) {
                xa_std_kcmp_loop(tail(stk))
            } else {
                c
            }
        } else {
            let ra = xa_std_kr(a);
            let rb = xa_std_kr(b);
            if (ra < rb) {
                -1
            } else if (ra > rb) {
                1
            } else if (ra < 5) {
                let c = xa_std_atom_cmp(ra, a, b);
                if (c == 0) {
                    xa_std_kcmp_loop(tail(stk))
                } else {
                    c
                }
            } else {
                xa_std_kcmp_step(ra, a, b, tail(stk))
            }
        }
    }
}

/// Each key is classified once (decorated as (rank aux . key), aux = the printed/raw bytes or the number to compare) so the
/// merge sort never re-classifies or re-prints a key; only nested elements of compound keys go through xa-std-kr.
pub fn xa_std_deco(k: Val) -> Val {
    let r = xa_std_kr(k);
    cons(
        r,
        cons(
            (if (r == 3) { k.to_string() } else { (if (r == 8) { k.to_string() } else { (if (r == 10) { k.to_string() } else { k }) }) }),
            k
        )
    )
}

/// Dispatches using the ranks already computed when decorating the keys.
pub fn xa_std_dcmp_aux(r: i64, x: Val, y: Val) -> i64 {
    let a = head(tail(x));
    let b = head(tail(y));
    if ((r == 2) || (r == 3) || (r == 8) || (r == 10)) {
        xa_std_cmp_str(a, b)
    } else if (r == 0) {
        xa_std_cmp_num(a, b)
    } else if (r == 1) {
        xa_std_cmp_f64(a, b)
    } else if (r == 4) {
        0
    } else {
        xa_std_kcmp_step(r, a, b, None)
    }
}

/// Three-way comparator on (rank aux . key) tuples comparing rank before delegating to xa-std-dcmp-aux.
pub fn xa_std_dcmp(x: Val, y: Val) -> Val {
    let rx = head(x);
    let ry = head(y);
    if (rx < ry) {
        -1
    } else if (rx > ry) {
        1
    } else {
        xa_std_dcmp_aux(rx, x, y)
    }
}

/// Bottom-up merge sort over runs. Runs alternate direction every pass: merging ascending runs while consing yields
/// descending runs and vice versa, so no per-pass reverse is needed (dir is 1 for ascending runs, -1 for descending).
/// Tail-recursively reverses the remaining elements of a merge run onto the accumulator.
pub fn xa_std_ms_rev_onto(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_std_ms_rev_onto(tail(xs), cons(head(xs), acc))
    }
}

/// Merges two sorted runs of direction dir (1 asc / -1 desc) into one reversed-direction run without extra reversing.
pub fn xa_std_ms_merge(a: Val, b: Val, acc: Val, dir: Val) -> Val {
    if a.is_none() {
        xa_std_ms_rev_onto(b, acc)
    } else if b.is_none() {
        xa_std_ms_rev_onto(a, acc)
    } else if al_truthy(&({
        let c = xa_std_dcmp(head(a), head(b));
        if (dir == 1) {
            (c <= 0)
        } else {
            (c >= 0)
        }
    })) {
        xa_std_ms_merge(tail(a), b, cons(head(a), acc), dir)
    } else {
        xa_std_ms_merge(a, tail(b), cons(head(b), acc), dir)
    }
}

/// Merges adjacent pairs of runs in one bottom-up pass, reversing any odd trailing run to match the flipped direction.
pub fn xa_std_ms_pass(runs: Val, dir: Val, acc: Val) -> Val {
    if runs.is_none() {
        acc
    } else if tail(runs).is_none() {
        cons(reverse(head(runs)), acc)
    } else {
        xa_std_ms_pass(tail(tail(runs)), dir, cons(xa_std_ms_merge(head(runs), head(tail(runs)), None, dir), acc))
    }
}

/// Strips (rank aux . key) decoration while reversing a descending run into final ascending order.
pub fn xa_std_undeco_rev(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_std_undeco_rev(tail(xs), cons(tail(tail(head(xs))), acc))
    }
}

/// Iterates alternating-direction bottom-up merge passes until one run remains, then undecorates to ascending order.
pub fn xa_std_ms_loop(runs: Val, dir: Val) -> Val {
    if tail(runs).is_none() {
        xa_std_undeco_rev((if (dir == 1) { reverse(head(runs)) } else { head(runs) }), None)
    } else {
        xa_std_ms_loop(xa_std_ms_pass(runs, dir, None), al_wrap((0 - dir)))
    }
}

/// Initializes tiny decorated sorts with singleton runs in the original reversed order.
pub fn xa_std_ms_singles(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_std_ms_singles(tail(ks), cons(cons(xa_std_deco(head(ks)), None), acc))
    }
}

/// Seeds the decorated sort after its first merge pass, preserving that pass's tie order.
pub fn xa_std_ms_pairs(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        let tail_2 = tail(ks);
        let a = xa_std_deco(head(ks));
        let b = xa_std_deco(head(tail_2));
        let run = (if (xa_std_dcmp(b, a) <= 0) { vec![a, b] } else { vec![b, a] });
        xa_std_ms_pairs(tail(tail_2), cons(run, acc))
    }
}

/// With an odd count, the first merge pass would leave the original first key as a singleton.
pub fn xa_std_sort_decorated(ks: Val) -> Val {
    let runs = if ((ks.len() & 1) == 0) {
        xa_std_ms_pairs(ks, None)
    } else {
        xa_std_ms_pairs(tail(ks), vec![vec![xa_std_deco(head(ks))]])
    };
    xa_std_ms_loop(runs, -1)
}

/// Tests whether every key in ks is a string so map-keys can use the undecorated string fast path.
pub fn xa_std_all_str_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if stringp(head(xs)) {
        xa_std_all_str_p(tail(xs))
    } else {
        None
    }
}

/// Sorts a 2-key list directly with zero allocations when already ordered and no decoration overhead.
pub fn xa_std_sort2(a: Val, b: Val, ks: Val) -> Val {
    if (stringp(a) && stringp(b)) {
        if (xa_std_cmp_str(a, b) <= 0) {
            ks
        } else {
            cons(b, cons(a, None))
        }
    } else if (numberp(a) && numberp(b)) {
        if (a <= b) {
            ks
        } else {
            cons(b, cons(a, None))
        }
    } else if (xa_std_kcmp_loop(cons(cons(a, b), None)) <= 0) {
        ks
    } else {
        cons(b, cons(a, None))
    }
}

/// Sorts 3 string keys ascending with 2-3 comparisons; returns ks unallocated when already sorted.
pub fn xa_std_sort3_str(a: Val, b: Val, c: Val, ks: Val) -> Val {
    if (xa_std_cmp_str(a, b) <= 0) {
        if (xa_std_cmp_str(b, c) <= 0) {
            ks
        } else if (xa_std_cmp_str(a, c) <= 0) {
            cons(a, cons(c, cons(b, None)))
        } else {
            cons(c, cons(a, cons(b, None)))
        }
    } else if (xa_std_cmp_str(a, c) <= 0) {
        cons(b, cons(a, cons(c, None)))
    } else if (xa_std_cmp_str(b, c) <= 0) {
        cons(b, cons(c, cons(a, None)))
    } else {
        cons(c, cons(b, cons(a, None)))
    }
}

/// Sorts 3 string keys descending into 3 cons cells for zero-reverse merge in the 7-key fast path.
pub fn xa_std_sort3_str_desc(a: Val, b: Val, c: Val) -> Val {
    if (xa_std_cmp_str(a, b) <= 0) {
        if (xa_std_cmp_str(b, c) <= 0) {
            cons(c, cons(b, cons(a, None)))
        } else if (xa_std_cmp_str(a, c) <= 0) {
            cons(b, cons(c, cons(a, None)))
        } else {
            cons(b, cons(a, cons(c, None)))
        }
    } else if (xa_std_cmp_str(a, c) <= 0) {
        cons(c, cons(a, cons(b, None)))
    } else if (xa_std_cmp_str(b, c) <= 0) {
        cons(a, cons(c, cons(b, None)))
    } else {
        cons(a, cons(b, cons(c, None)))
    }
}

/// Sorts 4 string keys ascending with 4-5 comparisons and exactly 4 cons cells.
pub fn xa_std_sort4_str(a: Val, b: Val, c: Val, d: Val) -> Val {
    let ab = (xa_std_cmp_str(a, b) <= 0);
    let lo1 = (if al_truthy(&(ab)) { a } else { b });
    let hi1 = (if al_truthy(&(ab)) { b } else { a });
    let cd = (xa_std_cmp_str(c, d) <= 0);
    let lo2 = (if al_truthy(&(cd)) { c } else { d });
    let hi2 = (if al_truthy(&(cd)) { d } else { c });
    if (xa_std_cmp_str(lo1, lo2) <= 0) {
        if (xa_std_cmp_str(hi1, lo2) <= 0) {
            cons(lo1, cons(hi1, cons(lo2, cons(hi2, None))))
        } else if (xa_std_cmp_str(hi1, hi2) <= 0) {
            cons(lo1, cons(lo2, cons(hi1, cons(hi2, None))))
        } else {
            cons(lo1, cons(lo2, cons(hi2, cons(hi1, None))))
        }
    } else if (xa_std_cmp_str(hi2, lo1) <= 0) {
        cons(lo2, cons(hi2, cons(lo1, cons(hi1, None))))
    } else if (xa_std_cmp_str(hi2, hi1) <= 0) {
        cons(lo2, cons(lo1, cons(hi2, cons(hi1, None))))
    } else {
        cons(lo2, cons(lo1, cons(hi1, cons(hi2, None))))
    }
}

/// Sorts 4 string keys descending so merging two descending runs yields ascending order with zero reverse.
pub fn xa_std_sort4_str_desc(a: Val, b: Val, c: Val, d: Val) -> Val {
    let ab = (xa_std_cmp_str(a, b) <= 0);
    let lo1 = (if al_truthy(&(ab)) { a } else { b });
    let hi1 = (if al_truthy(&(ab)) { b } else { a });
    let cd = (xa_std_cmp_str(c, d) <= 0);
    let lo2 = (if al_truthy(&(cd)) { c } else { d });
    let hi2 = (if al_truthy(&(cd)) { d } else { c });
    if (xa_std_cmp_str(lo1, lo2) <= 0) {
        if (xa_std_cmp_str(hi1, lo2) <= 0) {
            cons(hi2, cons(lo2, cons(hi1, cons(lo1, None))))
        } else if (xa_std_cmp_str(hi1, hi2) <= 0) {
            cons(hi2, cons(hi1, cons(lo2, cons(lo1, None))))
        } else {
            cons(hi1, cons(hi2, cons(lo2, cons(lo1, None))))
        }
    } else if (xa_std_cmp_str(hi2, lo1) <= 0) {
        cons(hi1, cons(lo1, cons(hi2, cons(lo2, None))))
    } else if (xa_std_cmp_str(hi2, hi1) <= 0) {
        cons(hi1, cons(hi2, cons(lo1, cons(lo2, None))))
    } else {
        cons(hi2, cons(hi1, cons(lo1, cons(lo2, None))))
    }
}

/// Merges two ascending string runs into one descending run onto acc without decoration.
pub fn xa_std_sms_merge_asc(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_std_ms_rev_onto(b, acc)
    } else if b.is_none() {
        xa_std_ms_rev_onto(a, acc)
    } else if (xa_std_cmp_str(head(a), head(b)) <= 0) {
        xa_std_sms_merge_asc(tail(a), b, cons(head(a), acc))
    } else {
        xa_std_sms_merge_asc(a, tail(b), cons(head(b), acc))
    }
}

/// Merges two descending string runs into one ascending run onto acc without decoration or final reverse.
pub fn xa_std_sms_merge_desc(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_std_ms_rev_onto(b, acc)
    } else if b.is_none() {
        xa_std_ms_rev_onto(a, acc)
    } else if (xa_std_cmp_str(head(a), head(b)) >= 0) {
        xa_std_sms_merge_desc(tail(a), b, cons(head(a), acc))
    } else {
        xa_std_sms_merge_desc(a, tail(b), cons(head(b), acc))
    }
}

/// Merges adjacent pairs of ascending string runs into descending runs in one bottom-up pass.
pub fn xa_std_sms_pass_asc(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        acc
    } else if tail(runs).is_none() {
        cons(reverse(head(runs)), acc)
    } else {
        xa_std_sms_pass_asc(tail(tail(runs)), cons(xa_std_sms_merge_asc(head(runs), head(tail(runs)), None), acc))
    }
}

/// Merges adjacent pairs of descending string runs into ascending runs in one bottom-up pass.
pub fn xa_std_sms_pass_desc(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        acc
    } else if tail(runs).is_none() {
        cons(reverse(head(runs)), acc)
    } else {
        xa_std_sms_pass_desc(tail(tail(runs)), cons(xa_std_sms_merge_desc(head(runs), head(tail(runs)), None), acc))
    }
}

/// Alternates ascending and descending undecorated string merge passes until one ascending run remains.
pub fn xa_std_sms_loop(runs: Val, asc: Val) -> Val {
    if tail(runs).is_none() {
        if al_truthy(&(asc)) {
            head(runs)
        } else {
            reverse(head(runs))
        }
    } else if al_truthy(&(asc)) {
        xa_std_sms_loop(xa_std_sms_pass_asc(runs, None), None)
    } else {
        xa_std_sms_loop(xa_std_sms_pass_desc(runs, None), true)
    }
}

/// Chunks a string key list into pre-sorted ascending 4-element runs to skip the first two merge passes.
pub fn xa_std_sms_runs4(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let a = head(ks);
        let t1 = tail(ks);
        if t1.is_none() {
            cons(ks, acc)
        } else {
            let b = head(t1);
            let t2 = tail(t1);
            if t2.is_none() {
                cons((if (xa_std_cmp_str(a, b) <= 0) { ks } else { cons(b, cons(a, None)) }), acc)
            } else {
                let c = head(t2);
                let t3 = tail(t2);
                if t3.is_none() {
                    cons(xa_std_sort3_str(a, b, c, ks), acc)
                } else {
                    xa_std_sms_runs4(tail(t3), cons(xa_std_sort4_str(a, b, c, head(t3)), acc))
                }
            }
        }
    }
}

/// Sorts an all-string key list of length >= 5 using zero-reverse 2-run merge for 5..8 keys and 4-run merge sort above.
pub fn xa_std_sort_str_keys(a: Val, b: Val, c: Val, d: Val, r4: Val) -> Val {
    let e = head(r4);
    let t5 = tail(r4);
    if t5.is_none() {
        xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), r4, None)
    } else {
        let f = head(t5);
        let t6 = tail(t5);
        if t6.is_none() {
            xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), (if (xa_std_cmp_str(e, f) >= 0) { r4 } else { cons(f, cons(e, None)) }), None)
        } else {
            let g = head(t6);
            let t7 = tail(t6);
            if t7.is_none() {
                xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), xa_std_sort3_str_desc(e, f, g), None)
            } else if tail(t7).is_none() {
                xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), xa_std_sort4_str_desc(e, f, g, head(t7)), None)
            } else {
                xa_std_sms_loop(xa_std_sms_runs4(r4, cons(xa_std_sort4_str(a, b, c, d), None)), true)
            }
        }
    }
}

/// Compares two pairs directly with eq and string fast paths before falling back to the iterative worklist.
pub fn xa_std_cmp_pair(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        0
    } else {
        let ah = head(a);
        let bh = head(b);
        if al_eq(ah, bh) {
            let at = tail(a);
            let bt = tail(b);
            if al_eq(at, bt) {
                0
            } else if (stringp(at) && stringp(bt)) {
                xa_std_cmp_str(at, bt)
            } else {
                xa_std_kcmp_loop(cons(cons(at, bt), None))
            }
        } else if (stringp(ah) && stringp(bh)) {
            let c = xa_std_cmp_str(ah, bh);
            if (c == 0) {
                xa_std_kcmp_loop(cons(cons(tail(a), tail(b)), None))
            } else {
                c
            }
        } else {
            xa_std_kcmp_loop(cons(cons(ah, bh), cons(cons(tail(a), tail(b)), None)))
        }
    }
}

/// Compares equal-length vectors from index i with eq and string fast paths, falling back to the iterative worklist.
pub fn xa_std_cmp_vec_at(a: Val, b: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        0
    } else {
        let av = al_vec_ref(a, i);
        let bv = al_vec_ref(b, i);
        let next = al_wrap((i + 1));
        if al_eq(av, bv) {
            xa_std_cmp_vec_at(a, b, next, n)
        } else if (stringp(av) && stringp(bv)) {
            let c = xa_std_cmp_str(av, bv);
            if (c == 0) {
                xa_std_cmp_vec_at(a, b, next, n)
            } else {
                c
            }
        } else {
            xa_std_kcmp_loop(xa_std_push_elems(a, b, al_wrap((n - 1)), None))
        }
    }
}

/// Compares two vectors directly by length then elements without rank decoration overhead.
pub fn xa_std_cmp_vec(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        0
    } else {
        let la = a.len();
        let lb = b.len();
        if (la < lb) {
            -1
        } else if (la > lb) {
            1
        } else {
            xa_std_cmp_vec_at(a, b, 0, la)
        }
    }
}

/// Merges two same-rank undecorated runs of direction dir (1 asc / -1 desc) into a reversed-direction run.
pub fn xa_std_rms_merge(r: Val, a: Val, b: Val, acc: Val, dir: Val) -> Val {
    if a.is_none() {
        xa_std_ms_rev_onto(b, acc)
    } else if b.is_none() {
        xa_std_ms_rev_onto(a, acc)
    } else if al_truthy(&({
        let c = (if (r == 5) { xa_std_cmp_pair(head(a), head(b)) } else { (if (r == 6) { xa_std_cmp_vec(head(a), head(b)) } else { (if (r == 0) { xa_std_cmp_num(head(a), head(b)) } else { xa_std_cmp_f64(head(a), head(b)) }) }) });
        if (dir == 1) {
            (c <= 0)
        } else {
            (c >= 0)
        }
    })) {
        xa_std_rms_merge(r, tail(a), b, cons(head(a), acc), dir)
    } else {
        xa_std_rms_merge(r, a, tail(b), cons(head(b), acc), dir)
    }
}

/// Merges adjacent pairs of undecorated same-rank runs in one bottom-up pass.
pub fn xa_std_rms_pass(r: Val, runs: Val, dir: Val, acc: Val) -> Val {
    if runs.is_none() {
        acc
    } else if tail(runs).is_none() {
        cons(reverse(head(runs)), acc)
    } else {
        xa_std_rms_pass(r, tail(tail(runs)), dir, cons(xa_std_rms_merge(r, head(runs), head(tail(runs)), None, dir), acc))
    }
}

/// Alternates bottom-up merge passes over same-rank runs until one ascending list remains.
pub fn xa_std_rms_loop(r: Val, runs: Val, dir: Val) -> Val {
    if tail(runs).is_none() {
        if (dir == 1) {
            head(runs)
        } else {
            reverse(head(runs))
        }
    } else {
        xa_std_rms_loop(r, xa_std_rms_pass(r, runs, dir, None), al_wrap((0 - dir)))
    }
}

/// Pairs raw keys into descending 2-element runs to skip pass 1 of undecorated same-rank merge sort.
pub fn xa_std_rms_pairs(r: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let a = head(ks);
        let t1 = tail(ks);
        if t1.is_none() {
            cons(ks, acc)
        } else {
            let b = head(t1);
            let c = (if (r == 5) { xa_std_cmp_pair(a, b) } else { (if (r == 6) { xa_std_cmp_vec(a, b) } else { (if (r == 0) { xa_std_cmp_num(a, b) } else { xa_std_cmp_f64(a, b) }) }) });
            xa_std_rms_pairs(r, tail(t1), cons((if (c <= 0) { vec![b, a] } else { vec![a, b] }), acc))
        }
    }
}

/// Sorts a homogeneous same-rank bucket without allocating decoration tuples.
pub fn xa_std_sort_rank(r: Val, ks: Val) -> Val {
    if (ks.is_none() || tail(ks).is_none()) {
        ks
    } else {
        xa_std_rms_loop(r, xa_std_rms_pairs(r, ks, None), -1)
    }
}

/// Concatenates two sorted rank buckets without copying when either side is empty.
pub fn xa_std_cat_bucket(a: Val, b: Val) -> Val {
    if a.is_none() {
        b
    } else if b.is_none() {
        a
    } else {
        append(a, b)
    }
}

/// Partitions mixed keys by canonical type rank in one pass, sorts each non-empty bucket undecorated, and joins them.
pub fn xa_std_bucket_loop(ks: Val, b0: Val, b1: Val, b2: Val, b3: Val, b4: Val, b5: Val, b6: Val, b7: Val) -> Val {
    if ks.is_none() {
        let __th_1 = (if (b7.is_none() || tail(b7).is_none()) { b7 } else { xa_std_sort_decorated(b7) });
        let __th_2 = xa_std_cat_bucket(xa_std_sort_rank(6, b6), __th_1);
        let __th_3 = xa_std_cat_bucket(xa_std_sort_rank(5, b5), __th_2);
        let __th_4 = xa_std_cat_bucket(b4, __th_3);
        let __th_5 = xa_std_cat_bucket((if (b3.is_none() || tail(b3).is_none()) { b3 } else { xa_std_sort_decorated(b3) }), __th_4);
        let __th_6 = xa_std_cat_bucket(xa_std_sort_keys(b2), __th_5);
        let __th_7 = xa_std_cat_bucket(xa_std_sort_rank(1, b1), __th_6);
        xa_std_cat_bucket(xa_std_sort_rank(0, b0), __th_7)
    } else {
        let k = head(ks);
        let rest = tail(ks);
        if stringp(k) {
            xa_std_bucket_loop(rest, b0, b1, cons(k, b2), b3, b4, b5, b6, b7)
        } else if numberp(k) {
            xa_std_bucket_loop(rest, cons(k, b0), b1, b2, b3, b4, b5, b6, b7)
        } else if symbolp(k) {
            xa_std_bucket_loop(rest, b0, b1, b2, cons(k, b3), b4, b5, b6, b7)
        } else if pairp(k) {
            xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, cons(k, b5), b6, b7)
        } else if vecp(k) {
            xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, b5, cons(k, b6), b7)
        } else if k.is_none() {
            xa_std_bucket_loop(rest, b0, b1, b2, b3, cons(k, b4), b5, b6, b7)
        } else if f64p(k) {
            xa_std_bucket_loop(rest, b0, cons(k, b1), b2, b3, b4, b5, b6, b7)
        } else {
            xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, b5, b6, cons(k, b7))
        }
    }
}

/// Runtime hook (xfn___xa_sort_keys) sorting raw HAMT map-keys into deterministic canonical order.
pub fn xa_std_sort_keys(ks: Val) -> Val {
    if ks.is_none() {
        None
    } else {
        let t1 = tail(ks);
        if t1.is_none() {
            ks
        } else {
            let a = head(ks);
            let b = head(t1);
            let t2 = tail(t1);
            if t2.is_none() {
                xa_std_sort2(a, b, ks)
            } else {
                let c = head(t2);
                let t3 = tail(t2);
                if t3.is_none() {
                    if (stringp(a) && stringp(b) && stringp(c)) {
                        xa_std_sort3_str(a, b, c, ks)
                    } else {
                        xa_std_bucket_loop(ks, None, None, None, None, None, None, None, None)
                    }
                } else {
                    let d = head(t3);
                    let t4 = tail(t3);
                    if t4.is_none() {
                        if (stringp(a) && stringp(b) && stringp(c) && stringp(d)) {
                            xa_std_sort4_str(a, b, c, d)
                        } else {
                            xa_std_bucket_loop(ks, None, None, None, None, None, None, None, None)
                        }
                    } else if (stringp(a) && stringp(b) && stringp(c) && stringp(d) && al_truthy(&(xa_std_all_str_p(t4)))) {
                        xa_std_sort_str_keys(a, b, c, d, t4)
                    } else {
                        xa_std_bucket_loop(ks, None, None, None, None, None, None, None, None)
                    }
                }
            }
        }
    }
}

