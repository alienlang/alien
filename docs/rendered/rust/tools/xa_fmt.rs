// [Alien pure view (rust) | 469 fns, 0 structs | 35 effectful]
// effects: sys-exec=24, pmap=2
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Rebuild CST item replacing its node while preserving lead-triv & eol-cmt (single-eval).
// macro
pub fn xaf_item_with_node(it: Val, nd: Val) -> Val {
    vec![sym("let"), vec![vec![sym("it#"), it]], vec![sym("xaf-mk-item"), vec![sym("xaf-item-triv"), sym("it#")], nd, vec![sym("xaf-item-eol"), sym("it#")]]]
}

/// Return (values t (xaf-mk-list-node items trail)) if chg, else (values nil orig).
// macro
pub fn xaf_ret_list_if(chg: Val, items: Val, trail: Val, orig: Val) -> Val {
    vec![sym("if"), chg, vec![sym("values"), vec![sym("not"), None], vec![sym("xaf-mk-list-node"), items, trail]], vec![sym("values"), None, orig]]
}

/// Eager self-test runner (runs every form without short-circuiting) + unchanged helper.
// macro
pub fn xaf_all_pass(forms: Val) -> Val {
    if forms.is_none() {
        vec![sym("not"), None]
    } else if tail(forms).is_none() {
        head(forms)
    } else {
        vec![sym("let"), vec![vec![sym("ok#"), head(forms)], vec![sym("rest#"), vec![sym("xaf-all-pass"), unquote_splicing(tail(forms))]]], vec![sym("and"), sym("ok#"), sym("rest#")]]
    }
}

/// Self-test helper asserting that formatting leaves a source snippet byte-identical.
// macro
pub fn xaf_st_unchanged(name: Val, src: Val, flags: Val) -> Val {
    vec![sym("let"), vec![vec![sym("s#"), src]], vec![sym("xaf-st-case"), name, sym("s#"), sym("s#"), flags]]
}

/// Shared type aliases for common formatter containers and pure higher-order callbacks.
pub type XafStrList = Vec<String>;

pub type XafStrSet = HashMap<String, bool>;

pub type XafStrMap = HashMap<String, String>;

pub type XafParseRes = (bool, Val);

pub type XafPred<A> = Box<dyn Fn(A) -> bool>;

pub type XafCmp<A> = Box<dyn Fn(A, A) -> bool>;

/// Classify ASCII whitespace bytes (space, tab, LF, CR) for tokenization.
pub fn xaf_ws_p(cc: i64) -> bool {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Identify delimiter bytes that terminate plain atoms in the Alien reader grammar.
pub fn xaf_delim_p(cc: i64) -> bool {
    al_or(
        xaf_ws_p(cc),
        || (
            (cc == 40) ||
            ((cc == 41) || ((cc == 59) || ((cc == 34) || ((cc == 39) || ((cc == 44) || (cc == 96))))))
        )
    )
}

/// Tail-recursive accumulator measuring list length without stack growth.
pub fn xaf_list_len_loop<A>(xs: Vec<A>, n: i64) -> i64 {
    if xs.is_none() {
        n
    } else {
        xaf_list_len_loop(tail(xs), al_wrap((n + 1)))
    }
}

/// Compute proper list length for AST/CST arity and bounds checks.
pub fn xaf_list_len<A>(xs: Vec<A>) -> i64 {
    xaf_list_len_loop(xs, 0)
}

/// Prepend reversed elements onto a tail list in linear time.
pub fn xaf_rev_append<A>(rxs: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if rxs.is_none() {
        tail_2
    } else {
        xaf_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Non-destructively concatenate two lists for trivia and AST item splicing.
pub fn xaf_append<A>(xs: Vec<A>, ys: Vec<A>) -> Vec<A> {
    xaf_rev_append(reverse(xs), ys)
}

/// Check whether a pure predicate holds for at least one element of a list.
pub fn xaf_any_p<A>(xs: Vec<A>, pred: XafPred<A>) -> bool {
    if xs.is_none() {
        None
    } else if al_truthy(&(pred(head(xs)))) {
        true
    } else {
        xaf_any_p(tail(xs), pred)
    }
}

/// Check whether a pure predicate holds for every element of a list.
pub fn xaf_all_p<A>(xs: Vec<A>, pred: XafPred<A>) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(&(pred(head(xs)))) {
        xaf_all_p(tail(xs), pred)
    } else {
        None
    }
}

/// Build an indentation string using 16-, 4-, and 1-space chunks to cut allocations.
pub fn xaf_spaces_loop(n: i64, acc: XafStrList) -> String {
    if (n <= 0) {
        bytes_concat(acc)
    } else if (n >= 16) {
        xaf_spaces_loop(al_wrap((n - 16)), cons("                ", acc))
    } else if (n >= 4) {
        xaf_spaces_loop(al_wrap((n - 4)), cons("    ", acc))
    } else {
        xaf_spaces_loop(al_wrap((n - 1)), cons(" ", acc))
    }
}

/// Produce an indentation prefix of ASCII spaces for emitted lines.
pub fn xaf_spaces(n: i64) -> String {
    if (n <= 0) {
        ""
    } else {
        xaf_spaces_loop(n, None)
    }
}

/// Scan backward from a byte offset to the preceding newline to find its column.
pub fn xaf_line_col_loop(src: String, pos: i64, i: i64) -> i64 {
    if (i < 0) {
        pos
    } else if (al_at(src, i) == 10) {
        al_wrap((pos - al_wrap((i + 1))))
    } else {
        xaf_line_col_loop(src, pos, al_wrap((i - 1)))
    }
}

/// Compute the 0-based source column of a token for span-preserving reindentation.
pub fn xaf_line_col(src: String, pos: i64) -> i64 {
    xaf_line_col_loop(src, pos, al_wrap((pos - 1)))
}

/// Check whether a rendered fragment spans multiple lines to decide inline vs. block layout.
pub fn xaf_has_nl(s: String) -> bool {
    (bytes_find_byte(s, 0, 10) >= 0)
}

/// Strip trailing horizontal whitespace and CR bytes from the end of a comment slice.
pub fn xaf_trim_right_loop(s: String, i: i64) -> String {
    if (i <= 0) {
        ""
    } else {
        let c = al_at(s, al_wrap((i - 1)));
        if ((c == 32) || (c == 9) || (c == 13)) {
            xaf_trim_right_loop(s, al_wrap((i - 1)))
        } else {
            (&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Normalize captured comment text by removing trailing spaces, tabs, and CR.
pub fn xaf_trim_right(s: String) -> String {
    xaf_trim_right_loop(s, s.len())
}

/// Locate the first newline byte in a string, or -1 if single-line.
pub fn xaf_first_nl_pos(s: String) -> i64 {
    bytes_find_byte(s, 0, 10)
}

/// Scanner state shared by every raw-text scanner below; it mirrors the builtin reader's tokenizer (parse-lisp) exactly.
/// Mode: nil = at a token start (after whitespace, a delimiter or a closed literal), 1 = inside a plain atom (a `|` there is an
/// ordinary byte), 34 = inside "string", 124 = inside |symbol|. Inside a literal a backslash escapes the next byte and only the
/// matching unescaped terminator closes it (`;` `(` `"` ... are ordinary bytes there). `esc` = previous byte was an escaping
/// backslash.
/// Check whether the raw-text scanner is currently inside a string or |symbol| literal.
pub fn xaf_lit_p(m: Val) -> Val {
    (if al_truthy(&(m)) { ((m == 34) || (m == 124)) } else { None })
}

/// Advance the raw-text scanner mode on one non-literal, non-comment byte.
pub fn xaf_step_mode(c: Val) -> Val {
    if (c == 34) {
        34
    } else if (c == 124) {
        124
    } else if al_truthy(&(xaf_delim_p(c))) {
        None
    } else {
        1
    }
}

/// Mode after consuming s[i,end). A `;` outside a literal skips to the end of its line. Mode 1 never survives a line end.
pub fn xaf_scan_mode(s: Val, i: Val, end: Val, m: Val, esc: Val) -> Val {
    if (i >= end) {
        if al_eq(m, 1) {
            None
        } else {
            m
        }
    } else {
        let c = al_at(s, i);
        if al_truthy(&(xaf_lit_p(m))) {
            if al_truthy(&(esc)) {
                xaf_scan_mode(s, al_wrap((i + 1)), end, m, None)
            } else if (c == 92) {
                xaf_scan_mode(s, al_wrap((i + 1)), end, m, true)
            } else if (c == m) {
                xaf_scan_mode(s, al_wrap((i + 1)), end, None, None)
            } else {
                xaf_scan_mode(s, al_wrap((i + 1)), end, m, None)
            }
        } else if (c == 59) {
            let nl = bytes_find_byte(s, i, 10);
            if ((nl < 0) || (nl >= end)) {
                None
            } else {
                xaf_scan_mode(s, nl, end, None, None)
            }
        } else if (al_eq(m, 1) && (c == 124)) {
            xaf_scan_mode(s, al_wrap((i + 1)), end, 1, None)
        } else {
            xaf_scan_mode(s, al_wrap((i + 1)), end, xaf_step_mode(c), None)
        }
    }
}

/// Does s[i,n) (one line, starting in mode m) contain a `;` comment outside any literal?
pub fn xaf_line_has_cmt_loop(s: Val, i: Val, n: Val, m: Val, esc: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if al_truthy(&(xaf_lit_p(m))) {
            if al_truthy(&(esc)) {
                xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, m, None)
            } else if (c == 92) {
                xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, m, true)
            } else if (c == m) {
                xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, None, None)
            } else {
                xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, m, None)
            }
        } else if (c == 59) {
            true
        } else if (al_eq(m, 1) && (c == 124)) {
            xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, 1, None)
        } else {
            xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, xaf_step_mode(c), None)
        }
    }
}

/// Detect a live `;` comment on a rendered block's final line so closing parens break safely.
pub fn xaf_has_trailing_line_cmt(s: Val) -> Val {
    if (bytes_find_byte(s, 0, 59) < 0) {
        None
    } else {
        let n = s.len();
        let ls = xaf_find_last_nl(s, al_wrap((n - 1)));
        let st = al_wrap((ls + 1));
        let m0 = xaf_scan_mode(s, 0, st, None, None);
        xaf_line_has_cmt_loop(s, st, n, m0, None)
    }
}

/// Scan backward for the final newline byte to isolate a string's last line.
pub fn xaf_find_last_nl(s: Val, i: Val) -> Val {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 10) {
        i
    } else {
        xaf_find_last_nl(s, al_wrap((i - 1)))
    }
}

/// Construct a CST item pairing a node with its leading trivia and end-of-line comment.
pub fn xaf_mk_item(triv: Val, node: Val, eol: Val) -> Val {
    vec![sym("item"), triv, node, eol]
}

/// Access the leading comments and blank-line markers attached to a CST item.
pub fn xaf_item_triv(it: Val) -> Val {
    al_at(it, 1)
}

/// Access the underlying CST node wrapped by an item.
pub fn xaf_item_node(it: Val) -> Val {
    al_at(it, 2)
}

/// Access the trailing same-line comment string attached to a CST item.
pub fn xaf_item_eol(it: Val) -> Val {
    al_at(it, 3)
}

/// Read the structural tag ('atom, 'quote, 'list, 'vec, or 'dot) of a CST node.
pub fn xaf_node_kind(nd: Val) -> Val {
    al_at(nd, 0)
}

/// Read a CST node's original source start offset (-1 for rewritten synthetic nodes).
pub fn xaf_node_start(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        al_at(nd, 3)
    } else if al_eq(k, sym("quote")) {
        al_at(nd, 3)
    } else if al_eq(k, sym("dot")) {
        al_at(nd, 4)
    } else {
        al_at(nd, 3)
    }
}

/// Read a CST node's original source end offset for verbatim span emission.
pub fn xaf_node_end(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        al_at(nd, 4)
    } else if al_eq(k, sym("quote")) {
        al_at(nd, 4)
    } else if al_eq(k, sym("dot")) {
        al_at(nd, 5)
    } else {
        al_at(nd, 4)
    }
}

/// Read a CST node's original starting column to compute reindentation deltas.
pub fn xaf_node_col(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        al_at(nd, 5)
    } else if al_eq(k, sym("quote")) {
        al_at(nd, 5)
    } else if al_eq(k, sym("dot")) {
        al_at(nd, 6)
    } else {
        al_at(nd, 5)
    }
}

/// Distinguish symbol atoms (including |...| escapes) from strings and numeric literals.
pub fn xaf_is_sym_node(nd: Val) -> Val {
    (if al_eq(al_at(nd, 0), sym("atom")) { al_at(nd, 6) } else { None })
}

/// Exactly parse-lisp's number grammar (xa-std-is-int-str / xa-std-fl-lit-p): an integer is -?DIGITS; an f64 literal is
/// [+-]?DIGITS(.DIGITS)?([eE][+-]?DIGITS)? with a fraction or an exponent and nothing left over. Everything else (`+5`, `1.`,
/// `.5`, `1e`, `1abc`, `0x1f`, `-`) is a symbol.
/// Scan past a contiguous ASCII digit run for reader-exact number classification.
pub fn xaf_digits_end(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xaf_digits_end(s, al_wrap((i + 1)), n)
        } else {
            i
        }
    }
}

/// Validate and advance past an optional float exponent (`e`/`E` with sign and digits).
pub fn xaf_exp_end(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && ((al_at(s, i) == 101) || (al_at(s, i) == 69))) {
        let j = if ((al_wrap((i + 1)) < n) &&
                ((al_at(s, al_wrap((i + 1))) == 45) || (al_at(s, al_wrap((i + 1))) == 43))) {
            al_wrap((i + 2))
        } else {
            al_wrap((i + 1))
        };
        let k = xaf_digits_end(s, j, n);
        if (k == j) {
            -1
        } else {
            k
        }
    } else {
        i
    }
}

/// Classify whether an unquoted atom token parses as an integer or f64 literal in parse-lisp.
pub fn xaf_atom_is_num_p(raw: Val) -> Val {
    let n = raw.len();
    if (n == 0) {
        None
    } else {
        let c0 = al_at(raw, 0);
        if (!(((c0 >= 48) && (c0 <= 57)) || (c0 == 45) || (c0 == 43))) {
            None
        } else {
            let i1 = (if ((c0 == 45) || (c0 == 43)) { 1 } else { 0 });
            let e1 = xaf_digits_end(raw, i1, n);
            if (e1 == i1) {
                None
            } else {
                let dot = ((e1 < n) && (al_at(raw, e1) == 46));
                let e2 = (if al_truthy(&(dot)) { xaf_digits_end(raw, al_wrap((e1 + 1)), n) } else { e1 });
                if (al_truthy(&(dot)) && (e2 == al_wrap((e1 + 1)))) {
                    None
                } else if ((!al_truthy(&(dot))) && (e1 == n)) {
                    (!(c0 == 43))
                } else {
                    let e3 = xaf_exp_end(raw, e2, n);
                    (if (e3 == n) { (if al_truthy(&(dot)) { dot } else { (e3 > e2) }) } else { None })
                }
            }
        }
    }
}

/// Name of a |...| symbol token: the bytes between the bars with `\n` `\t` `\r` unescaped and any other `\x` read as x.
pub fn xaf_bar_name_loop(raw: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= al_wrap((n - 1))) {
        bytes_concat(reverse(acc))
    } else if (al_at(raw, i) == 92) {
        let e = al_at(raw, al_wrap((i + 1)));
        xaf_bar_name_loop(raw, al_wrap((i + 2)), n, cons(
            (if (e == 110) { "\n" } else { (if (e == 116) { "\t" } else { (if (e == 114) { "\r" } else { (&raw[al_wrap((i + 1))..al_wrap((i + 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }) }),
            acc
        ))
    } else {
        xaf_bar_name_loop(raw, al_wrap((i + 1)), n, cons(
            (&raw[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            acc
        ))
    }
}

/// Matching key of a symbol token. A plain atom is its lower-cased text; |name| is the SAME symbol as the plain atom `name`
/// (so it keys like it, including |t| / |T| -> "t"), except that names the reader would not read back as a symbol (nil,
/// numbers, `.`, `"`-leading names, the empty name) or names already starting with "|" get a "|" prefix so the map is
/// bijective and no plain atom, string literal, or distinct bar symbol can ever alias another.
pub fn xaf_bar_low(raw: Val) -> Val {
    let name = xaf_bar_name_loop(raw, 1, raw.len(), None);
    let low = string_downcase(name);
    if ((low == "nil") ||
        (name == ".") ||
        (name.len() == 0) ||
        (al_at(low, 0) == 124) ||
        (al_at(low, 0) == 34) ||
        al_truthy(&(xaf_atom_is_num_p(name)))) {
        concat("|", low)
    } else {
        low
    }
}

/// Return the canonical lowercased matching key of a symbol node, or nil for non-symbols.
pub fn xaf_sym_low(nd: Val) -> Val {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        al_at(nd, 2)
    } else {
        None
    }
}

/// Extract the lowercased head symbol name of a non-empty list node for form dispatch.
pub fn xaf_list_head_low(nd: Vec<Val>) -> Val {
    if al_eq(al_at(nd, 0), sym("list")) {
        let hd = al_list_head_or(al_at(nd, 1), None);
        if hd.is_none() {
            None
        } else {
            xaf_sym_low(xaf_item_node(hd))
        }
    } else {
        None
    }
}

/// Scan an escaped string or |symbol| in one pass, carrying the last line start.
pub fn xaf_skip_lit_loop(src: String, i: i64, n: i64, term: i64, ls: i64) -> Val {
    if (i >= n) {
        (None, (if (term == 34) { "Unterminated string literal" } else { "Unterminated |symbol|" }), ls)
    } else {
        let c = al_at(src, i);
        let next = al_wrap((i + 1));
        if (c == term) {
            (true, next, ls)
        } else if (c == 92) {
            if (next >= n) {
                xaf_skip_lit_loop(src, n, n, term, ls)
            } else {
                let after = al_wrap((next + 1));
                xaf_skip_lit_loop(src, after, n, term, (if (al_at(src, next) == 10) { after } else { ls }))
            }
        } else {
            xaf_skip_lit_loop(src, next, n, term, (if (c == 10) { next } else { ls }))
        }
    }
}

/// Check whether an ASCII string contains any uppercase A..Z byte, avoiding string-downcase allocation when already lowercase.
// local
fn xaf_has_upper_p(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if ((c >= 65) && (c <= 90)) {
            true
        } else {
            xaf_has_upper_p(s, al_wrap((i + 1)), n)
        }
    }
}

/// Return `s` unchanged when already lowercase, falling back to `string-downcase` only when A..Z is present.
// local
fn xaf_fast_downcase(s: String) -> String {
    if al_truthy(&(xaf_has_upper_p(s, 0, s.len()))) {
        string_downcase(s)
    } else {
        s
    }
}

/// Advance past contiguous horizontal ASCII whitespace (` `, `\t`, `\r`) in a tight loop.
// local
fn xaf_skip_horiz_ws(src: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else {
        let c = al_at(src, i);
        if ((c == 32) || (c == 9) || (c == 13)) {
            xaf_skip_horiz_ws(src, al_wrap((i + 1)), n)
        } else {
            i
        }
    }
}

/// Consume horizontal whitespace and an optional trailing `;` comment on the same line.
pub fn xaf_scan_eol_cmt(src: String, i: i64, n: i64) -> Val {
    let p = xaf_skip_horiz_ws(src, i, n);
    if ((p < n) && (al_at(src, p) == 59)) {
        let nl = bytes_find_byte(src, p, 10);
        let end = (if (nl < 0) { n } else { nl });
        let txt = xaf_trim_right((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        (txt, end)
    } else {
        ("", p)
    }
}

/// Advance past leading trivia, also tracking current line-start offset ls in O(1).
/// Collect leading comments and blank-line separators preceding the next token.
pub fn xaf_scan_trivia_loop(src: String, i: i64, n: i64, nls: i64, ls: i64, acc: Val) -> Val {
    if (i >= n) {
        (reverse(acc), i, ls)
    } else {
        let c = al_at(src, i);
        if ((c == 32) || (c == 9) || (c == 13)) {
            xaf_scan_trivia_loop(src, xaf_skip_horiz_ws(src, al_wrap((i + 1)), n), n, nls, ls, acc)
        } else if (c == 10) {
            let next = bytes_skip_ws(src, al_wrap((i + 1)));
            let last = xaf_find_last_nl(src, al_wrap((next - 1)));
            let blank = ((nls > 0) || (last > i));
            let n2 = (if al_truthy(&(blank)) { 2 } else { 1 });
            xaf_scan_trivia_loop(src, next, n, n2, al_wrap((last + 1)), (if (al_truthy(&(blank)) && (nls < 2)) { cons(cons(sym("blank"), 1), acc) } else { acc }))
        } else if (c == 59) {
            let nl = bytes_find_byte(src, i, 10);
            let end = (if (nl < 0) { n } else { nl });
            let txt = xaf_trim_right((&src[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
            let ls2 = (if (nl < 0) { ls } else { al_wrap((nl + 1)) });
            xaf_scan_trivia_loop(src, nxt, n, 1, ls2, cons(cons(sym("cmt"), txt), acc))
        } else {
            (reverse(acc), i, ls)
        }
    }
}

/// Wrap pending quote prefixes inside-out, scanning for trailing comments only on the complete item.
// local
fn xaf_attach_node(src: String, node: Vec<Val>, end_pos: i64, quotes: Vec<Vec<Val>>, triv: Vec<(Val, Val)>) -> Val {
    if quotes.is_none() {
        let (eol, nxt) = xaf_scan_eol_cmt(src, end_pos, src.len());
        (nxt, xaf_mk_item(triv, node, eol))
    } else {
        let q = head(quotes);
        let inner = xaf_mk_item(triv, node, "");
        let wrapped = vec![sym("quote"), al_at(q, 0), inner, al_at(q, 1), end_pos, al_at(q, 2)];
        xaf_attach_node(src, wrapped, end_pos, tail(quotes), al_at(q, 3))
    }
}

/// Dotted pairs follow parse-lisp exactly: a bare unquoted `.` token is a normal item until its list closes; it is the
/// dotted-pair marker only when it is the PENULTIMATE item and at least one item precedes it (so `(. a)`, `(a . b c)` and
/// `#(. 1)` keep `.` as an ordinary symbol, while `(a . b)` is dotted and `#(a . b)` is rejected). A quoted dot (`'.`) or
/// the symbol |.| is never a marker (those are quote / bar nodes, not the bare atom ".").
/// Recognize a bare unquoted `.` atom that may serve as a dotted-pair separator on list close.
pub fn xaf_bare_dot_item_p(it: Val) -> Val {
    let nd = xaf_item_node(it);
    (al_eq(al_at(nd, 0), sym("atom")) && (al_at(nd, 1) == "."))
}

/// Check whether a reversed list's penultimate item is a bare `.` with at least one head element.
pub fn xaf_dot_penult_p(ritems: Val) -> Val {
    if pairp(ritems) {
        if pairp(tail(ritems)) {
            (if pairp(tail(tail(ritems))) { xaf_bare_dot_item_p(head(tail(ritems))) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Fold any leading/EOL comments on the `.` separator into the dotted tail item so none are lost.
pub fn xaf_merge_dot_tail(dot_it: Val, tail_it: Val) -> Val {
    let eol = xaf_item_eol(dot_it);
    let extra = (if (eol.len() > 0) { vec![cons(sym("cmt"), eol)] } else { None });
    xaf_mk_item(xaf_append(xaf_item_triv(dot_it), xaf_append(extra, xaf_item_triv(tail_it))), xaf_item_node(tail_it), xaf_item_eol(tail_it))
}

/// Finish one streaming item at top level; otherwise tail-call the specialized reader.
// macro
pub fn xaf_parse_next(single: Val, loop_: Val, src: Val, pos: Val, n: Val, ls: Val, frames: Val, item: Val, ritems: Val) -> Val {
    let resume = vec![loop_, src, pos, n, ls, frames, None, vec![sym("cons"), item, ritems]];
    if al_truthy(&(single)) {
        vec![sym("if"), vec![sym("null"), frames], vec![sym("values"), vec![sym("quote"), sym("ok")], item, pos, ls], resume]
    } else {
        resume
    }
}

/// Preserve the two reader result protocols without branching on mode at runtime.
// macro
pub fn xaf_parse_error(single: Val, msg: Val, pos: Val, ls: Val) -> Val {
    if al_truthy(&(single)) {
        vec![sym("values"), vec![sym("quote"), sym("err")], msg, pos, ls]
    } else {
        vec![sym("values"), None, msg, None]
    }
}

/// Generate the shared EOL fast path, with the appropriate top-level continuation.
// macro
pub fn xaf_define_parse_add(single: Val, name: Val, loop_: Val) -> Val {
    vec![sym("def-"), name, vec![vec![sym("src"), sym("str")], vec![sym("end-pos"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("ls"), sym("i64")], vec![sym("frames"), vec![sym("list"), sym("vec")]], vec![sym("quotes"), vec![sym("list"), sym("vec")]], vec![sym("triv"), vec![sym("list"), sym("pair")]], vec![sym("ritems"), vec![sym("list"), sym("vec")]], vec![sym("node"), sym("vec")]], vec![sym("cond"), vec![vec![sym("not"), vec![sym("null"), sym("quotes")]], vec![sym("bind"), vec![sym("next"), sym("item")], vec![sym("xaf-attach-node"), sym("src"), sym("node"), sym("end-pos"), sym("quotes"), sym("triv")], vec![sym("xaf-parse-next"), single, loop_, sym("src"), sym("next"), sym("n"), sym("ls"), sym("frames"), sym("item"), sym("ritems")]]], vec![vec![sym("fx>="), sym("end-pos"), sym("n")], vec![sym("xaf-parse-next"), single, loop_, sym("src"), sym("n"), sym("n"), sym("ls"), sym("frames"), vec![sym("vec"), vec![sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], vec![true, vec![sym("let"), vec![vec![sym("c1"), vec![sym("byte"), sym("src"), sym("end-pos")]]], vec![sym("cond"), vec![vec![sym("or"), vec![sym("fx="), sym("c1"), 41], vec![sym("fx="), sym("c1"), 10]], vec![sym("xaf-parse-next"), single, loop_, sym("src"), sym("end-pos"), sym("n"), sym("ls"), sym("frames"), vec![sym("vec"), vec![sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], vec![vec![sym("and"), vec![sym("fx="), sym("c1"), 32], vec![sym("fx<"), vec![sym("fx+"), sym("end-pos"), 1], sym("n")], vec![sym("let"), vec![vec![sym("c2"), vec![sym("byte"), sym("src"), vec![sym("fx+"), sym("end-pos"), 1]]]], vec![sym("and"), vec![sym("fx>"), sym("c2"), 32], vec![sym("not"), vec![sym("fx="), sym("c2"), 59]]]]], vec![sym("xaf-parse-next"), single, loop_, sym("src"), vec![sym("fx+"), sym("end-pos"), 1], sym("n"), sym("ls"), sym("frames"), vec![sym("vec"), vec![sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], vec![true, vec![sym("bind"), vec![sym("eol"), sym("next")], vec![sym("xaf-scan-eol-cmt"), sym("src"), sym("end-pos"), sym("n")], vec![sym("xaf-parse-next"), single, loop_, sym("src"), sym("next"), sym("n"), sym("ls"), sym("frames"), vec![sym("vec"), vec![sym("quote"), sym("item")], sym("triv"), sym("node"), sym("eol")], sym("ritems")]]]]]]]]
}

/// Generate both readers from one scanner so full and streaming mode recognize identical tokens.
// macro
pub fn xaf_define_parse_loop(single: Val, loop_: Val, attach: Val) -> Val {
    vec![sym("def-"), loop_, vec![vec![sym("src"), sym("str")], vec![sym("i"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("ls"), sym("i64")], vec![sym("frames"), vec![sym("list"), sym("vec")]], vec![sym("quotes"), vec![sym("list"), sym("vec")]], vec![sym("ritems"), vec![sym("list"), sym("vec")]]], vec![sym("bind"), vec![sym("triv"), sym("p"), sym("ls1")], vec![sym("if"), vec![sym("and"), vec![sym("fx<"), sym("i"), sym("n")], vec![sym("let"), vec![vec![sym("c0"), vec![sym("byte"), sym("src"), sym("i")]]], vec![sym("and"), vec![sym("fx>"), sym("c0"), 32], vec![sym("not"), vec![sym("fx="), sym("c0"), 59]]]]], vec![sym("values"), None, sym("i"), sym("ls")], vec![sym("xaf-scan-trivia-loop"), sym("src"), sym("i"), sym("n"), 0, sym("ls"), None]], vec![sym("if"), vec![sym("fx>="), sym("p"), sym("n")], vec![sym("if"), vec![sym("or"), vec![sym("pairp"), sym("frames")], vec![sym("pairp"), sym("quotes")]], vec![sym("xaf-parse-error"), single, "Unclosed '(' or '#(' or dangling quote", sym("n"), sym("ls1")], if al_truthy(&(single)) {
        vec![sym("values"), vec![sym("quote"), sym("eof")], None, sym("n"), sym("ls1")]
    } else {
        vec![sym("values"), true, vec![sym("reverse"), sym("ritems")], sym("triv")]
    }], vec![sym("let"), vec![vec![sym("c"), vec![sym("byte"), sym("src"), sym("p")]]], vec![sym("cond"), vec![vec![sym("or"), vec![sym("fx="), sym("c"), 39], vec![sym("fx="), sym("c"), 96], vec![sym("fx="), sym("c"), 44]], vec![sym("let*"), vec![vec![sym("splice"), vec![sym("and"), vec![sym("fx="), sym("c"), 44], vec![sym("fx<"), vec![sym("fx+"), sym("p"), 1], sym("n")], vec![sym("fx="), vec![sym("byte"), sym("src"), vec![sym("fx+"), sym("p"), 1]], 64]]], vec![sym("qstr"), vec![sym("cond"), vec![vec![sym("fx="), sym("c"), 39], "'"], vec![vec![sym("fx="), sym("c"), 96], "`"], vec![sym("splice"), ",@"], vec![true, ","]]], vec![sym("next"), vec![sym("fx+"), sym("p"), vec![sym("if"), sym("splice"), 2, 1]]]], vec![loop_, sym("src"), sym("next"), sym("n"), sym("ls1"), sym("frames"), vec![sym("cons"), vec![sym("vec"), sym("qstr"), sym("p"), vec![sym("fx-"), sym("p"), sym("ls1")], sym("triv")], sym("quotes")], sym("ritems")]]], vec![vec![sym("or"), vec![sym("fx="), sym("c"), 40], vec![sym("and"), vec![sym("fx="), sym("c"), 35], vec![sym("fx<"), vec![sym("fx+"), sym("p"), 1], sym("n")], vec![sym("fx="), vec![sym("byte"), sym("src"), vec![sym("fx+"), sym("p"), 1]], 40]]], vec![sym("let"), vec![vec![sym("fr"), vec![sym("vec"), vec![sym("if"), vec![sym("fx="), sym("c"), 40], vec![sym("quote"), sym("list")], vec![sym("quote"), sym("vec")]], sym("p"), vec![sym("fx-"), sym("p"), sym("ls1")], sym("ritems"), sym("quotes"), sym("triv")]]], vec![loop_, sym("src"), vec![sym("fx+"), sym("p"), vec![sym("if"), vec![sym("fx="), sym("c"), 40], 1, 2]], sym("n"), sym("ls1"), vec![sym("cons"), sym("fr"), sym("frames")], None, None]]], vec![vec![sym("fx="), sym("c"), 41], vec![sym("if"), vec![sym("or"), vec![sym("null"), sym("frames")], vec![sym("pairp"), sym("quotes")]], vec![sym("xaf-parse-error"), single, "Unexpected ')'", sym("p"), sym("ls1")], vec![sym("let*"), vec![vec![sym("fr"), vec![sym("car"), sym("frames")]], vec![sym("kind"), vec![sym("at"), sym("fr"), 0]], vec![sym("start"), vec![sym("at"), sym("fr"), 1]], vec![sym("col"), vec![sym("at"), sym("fr"), 2]], vec![sym("end-pos"), vec![sym("fx+"), sym("p"), 1]], vec![sym("dotted"), vec![sym("xaf-dot-penult-p"), sym("ritems")]]], vec![sym("if"), vec![sym("and"), sym("dotted"), vec![sym("eq"), sym("kind"), vec![sym("quote"), sym("vec")]]], vec![sym("xaf-parse-error"), single, "Dotted pair syntax not allowed inside vector literal", sym("p"), sym("ls1")], vec![sym("let"), vec![vec![sym("node"), vec![sym("if"), sym("dotted"), vec![sym("vec"), vec![sym("quote"), sym("dot")], vec![sym("reverse"), vec![sym("cddr"), sym("ritems")]], vec![sym("xaf-merge-dot-tail"), vec![sym("cadr"), sym("ritems")], vec![sym("car"), sym("ritems")]], sym("triv"), sym("start"), sym("end-pos"), sym("col")], vec![sym("vec"), sym("kind"), vec![sym("reverse"), sym("ritems")], sym("triv"), sym("start"), sym("end-pos"), sym("col")]]]], vec![attach, sym("src"), sym("end-pos"), sym("n"), sym("ls1"), vec![sym("cdr"), sym("frames")], vec![sym("at"), sym("fr"), 4], vec![sym("at"), sym("fr"), 5], vec![sym("at"), sym("fr"), 3], sym("node")]]]]]], vec![vec![sym("or"), vec![sym("fx="), sym("c"), 34], vec![sym("fx="), sym("c"), 124]], vec![sym("bind"), vec![sym("ok"), sym("end-pos"), sym("ls2")], vec![sym("xaf-skip-lit-loop"), sym("src"), vec![sym("fx+"), sym("p"), 1], sym("n"), sym("c"), sym("ls1")], vec![sym("if"), vec![sym("null"), sym("ok")], vec![sym("xaf-parse-error"), single, sym("end-pos"), sym("p"), sym("ls1")], vec![sym("let*"), vec![vec![sym("raw"), vec![sym("sub"), sym("src"), sym("p"), sym("end-pos")]], vec![sym("node"), vec![sym("vec"), vec![sym("quote"), sym("atom")], sym("raw"), vec![sym("if"), vec![sym("fx="), sym("c"), 34], sym("raw"), vec![sym("xaf-bar-low"), sym("raw")]], sym("p"), sym("end-pos"), vec![sym("fx-"), sym("p"), sym("ls1")], vec![sym("not"), vec![sym("fx="), sym("c"), 34]]]]], vec![attach, sym("src"), sym("end-pos"), sym("n"), sym("ls2"), sym("frames"), sym("quotes"), sym("triv"), sym("ritems"), sym("node")]]]]], vec![true, vec![sym("let*"), vec![vec![sym("end-pos"), vec![sym("bytes-scan-atom"), sym("src"), sym("p")]], vec![sym("raw"), vec![sym("sub"), sym("src"), sym("p"), sym("end-pos")]], vec![sym("numeric"), vec![sym("and"), vec![sym("or"), vec![sym("fx="), sym("c"), 45], vec![sym("fx="), sym("c"), 43], vec![sym("and"), vec![sym("fx>="), sym("c"), 48], vec![sym("fx<="), sym("c"), 57]]], vec![sym("xaf-atom-is-num-p"), sym("raw")]]], vec![sym("node"), vec![sym("vec"), vec![sym("quote"), sym("atom")], sym("raw"), vec![sym("xaf-fast-downcase"), sym("raw")], sym("p"), sym("end-pos"), vec![sym("fx-"), sym("p"), sym("ls1")], vec![sym("not"), sym("numeric")]]]], vec![attach, sym("src"), sym("end-pos"), sym("n"), sym("ls1"), sym("frames"), sym("quotes"), sym("triv"), sym("ritems"), sym("node")]]]]]]]]
}

/// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
pub fn xaf_shebang_end(src: String) -> i64 {
    let n = src.len();
    if ((n >= 2) && (al_at(src, 0) == 35) && (al_at(src, 1) == 33)) {
        let nl = bytes_find_byte(src, 2, 10);
        if (nl < 0) {
            n
        } else {
            al_wrap((nl + 1))
        }
    } else {
        0
    }
}

/// Parse Alien source text into top-level CST items plus trailing end-of-file trivia.
pub fn xaf_parse_cst(src: Val) -> Val {
    let n = src.len();
    let sb_end = xaf_shebang_end(src);
    let start = if ((sb_end > 0) && (al_at(src, al_wrap((sb_end - 1))) == 10)) {
        al_wrap((sb_end - 1))
    } else {
        sb_end
    };
    xaf_parse_loop(src, start, n, sb_end, None, None, None)
}

/// Reject special forms and control constructs that cannot be safely rewritten into `->>` steps.
pub fn xaf_thread_bad_head_p(hn: Val) -> Val {
    (
        (hn == "quote") ||
        (
            (hn == "quasiquote") ||
            (
                (hn == "unquote") ||
                (
                    (hn == "unquote-splicing") ||
                    (
                        (hn == "defmacro") ||
                        (
                            (hn == "__xa_vec_lit") ||
                            (
                                (hn == "if") ||
                                (
                                    (hn == "cond") ||
                                    (
                                        (hn == "case") ||
                                        (
                                            (hn == "match") ||
                                            (
                                                (hn == "recv-match") ||
                                                (
                                                    (hn == "let") ||
                                                    (
                                                        (hn == "let*") ||
                                                        (
                                                            (hn == "par-let") ||
                                                            (
                                                                (hn == "mv-let") ||
                                                                (
                                                                    (hn == "bind") ||
                                                                    (
                                                                        (hn == "lambda") ||
                                                                        (
                                                                            (hn == "progn") ||
                                                                            (
                                                                                (hn == "and") ||
                                                                                (
                                                                                    (hn == "or") ||
                                                                                    (
                                                                                        (hn == "def") ||
                                                                                        (
                                                                                            (hn == "defun") ||
                                                                                            (
                                                                                                (hn == "def-") ||
                                                                                                (
                                                                                                    (hn == "defun-local") ||
                                                                                                    (
                                                                                                        (hn == "struct") ||
                                                                                                        (
                                                                                                            (hn == "defstruct") ||
                                                                                                            (
                                                                                                                (hn == "data") ||
                                                                                                                (
                                                                                                                    (hn == "module") ||
                                                                                                                    (
                                                                                                                        (hn == "trait") ||
                                                                                                                        (
                                                                                                                            (hn == "impl") ||
                                                                                                                            (
                                                                                                                                (hn == "import") ||
                                                                                                                                (
                                                                                                                                    (hn == "export") ||
                                                                                                                                    (
                                                                                                                                        (hn == "extern-c") ||
                                                                                                                                        (
                                                                                                                                            (hn == "export-c") ||
                                                                                                                                            (
                                                                                                                                                (hn == "ffi-callback") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "c-fn") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "setq") ||
                                                                                                                                                        (
                                                                                                                                                            (hn == "defvar") ||
                                                                                                                                                            (
                                                                                                                                                                (hn == "while") ||
                                                                                                                                                                (
                                                                                                                                                                    (hn == "with-arena") ||
                                                                                                                                                                    (
                                                                                                                                                                        (hn == "catch-return") ||
                                                                                                                                                                        (
                                                                                                                                                                            (hn == "return-val") ||
                                                                                                                                                                            ((hn == "values") || ((hn == "future") || ((hn == "map") || (hn == "->>"))))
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

/// Check whether a node is a colon-prefixed keyword symbol (e.g., `:field`).
pub fn xaf_is_kw_sym_p(nd: Val) -> Val {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        {
            let s = al_at(nd, 2);
            ((s.len() > 1) && (al_at(s, 0) == 58))
        }
    } else {
        None
    }
}

/// Detect keyword arguments in a call so keyword-macro invocations are never threaded.
pub fn xaf_has_kw_arg_p(items: Vec<Vec<Val>>) -> bool {
    xaf_any_p(items, (|it| {
        xaf_is_kw_sym_p(xaf_item_node(it))
    }))
}

/// Test whether `name` is registered in `bound`'s macro set without allocating a prefixed lookup key.
// local
fn xaf_has_mac_p(name: String, bound: HashMap<Val, Val>) -> bool {
    let ms = bound.get("__xaf_mac_set__");
    ((!ms.is_none()) && ms.contains_key(name))
}

/// Record one macro name into `bound`'s `"__xaf_mac_set__"` sub-map.
// local
fn xaf_put_mac(bmap: HashMap<Val, Val>, name: String) -> HashMap<Val, Val> {
    let ms = bmap.get("__xaf_mac_set__");
    map_put(bmap, "__xaf_mac_set__", map_put((if ms.is_none() { HashMap::new() } else { ms }), name, true))
}

/// Record one local top-level def name into `bound`'s `"__xaf_ldef_set__"` sub-map.
// local
fn xaf_put_ldef(bmap: HashMap<Val, Val>, name: String) -> HashMap<Val, Val> {
    let ls = bmap.get("__xaf_ldef_set__");
    map_put(bmap, "__xaf_ldef_set__", map_put((if ls.is_none() { HashMap::new() } else { ls }), name, true))
}

/// Identify calls to user-defined, compiler-internal, or opaque imported macros to block unsafe rewrites.
pub fn xaf_is_user_mac_p(hn: Val, bound: Val) -> Val {
    if (!hn.is_none()) {
        if ((hn.len() > 2) &&
                (al_at(hn, 0) == 120) &&
                ((hn == "xa-asm") || (hn == "xa-emit") || (hn == "xa-cmod-upd") || (hn == "xa-fnctx-upd"))) {
            true
        } else {
            al_or(
                xaf_has_mac_p(hn, bound),
                || if bound.contains_key("__xaf_ext_imp__") {
                    if al_truthy(&({
                            let ls = bound.get("__xaf_ldef_set__");
                            (ls.is_none() || (!ls.contains_key(hn)))
                        })) {
                        ((!al_truthy(&(xaf_thread_bad_head_p(hn)))) && (!al_truthy(&(xaf_is_core_fn_p(hn)))))
                    } else {
                        None
                    }
                } else {
                    None
                }
            )
        }
    } else {
        None
    }
}

/// Whitelist built-in core functions known not to be macros even when opaque imports are present.
pub fn xaf_is_core_fn_p(hn: Val) -> Val {
    (
        (hn == "+") ||
        (
            (hn == "-") ||
            (
                (hn == "*") ||
                (
                    (hn == "/") ||
                    (
                        (hn == "mod") ||
                        (
                            (hn == "=") ||
                            (
                                (hn == "<") ||
                                (
                                    (hn == ">") ||
                                    (
                                        (hn == "<=") ||
                                        (
                                            (hn == ">=") ||
                                            (
                                                (hn == "fx+") ||
                                                (
                                                    (hn == "fx-") ||
                                                    (
                                                        (hn == "fx*") ||
                                                        (
                                                            (hn == "fx/") ||
                                                            (
                                                                (hn == "fxmod") ||
                                                                (
                                                                    (hn == "fx=") ||
                                                                    (
                                                                        (hn == "fx<") ||
                                                                        (
                                                                            (hn == "fx>") ||
                                                                            (
                                                                                (hn == "fx<=") ||
                                                                                (
                                                                                    (hn == "fx>=") ||
                                                                                    (
                                                                                        (hn == "cons") ||
                                                                                        (
                                                                                            (hn == "car") ||
                                                                                            (
                                                                                                (hn == "cdr") ||
                                                                                                (
                                                                                                    (hn == "cadr") ||
                                                                                                    (
                                                                                                        (hn == "cddr") ||
                                                                                                        (
                                                                                                            (hn == "list") ||
                                                                                                            (
                                                                                                                (hn == "null") ||
                                                                                                                (
                                                                                                                    (hn == "not") ||
                                                                                                                    (
                                                                                                                        (hn == "eq") ||
                                                                                                                        (
                                                                                                                            (hn == "equal") ||
                                                                                                                            (
                                                                                                                                (hn == "pairp") ||
                                                                                                                                (
                                                                                                                                    (hn == "symbolp") ||
                                                                                                                                    (
                                                                                                                                        (hn == "stringp") ||
                                                                                                                                        (
                                                                                                                                            (hn == "numberp") ||
                                                                                                                                            (
                                                                                                                                                (hn == "append") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "reverse") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "nth") ||
                                                                                                                                                        (
                                                                                                                                                            (hn == "len") ||
                                                                                                                                                            (
                                                                                                                                                                (hn == "at") ||
                                                                                                                                                                (
                                                                                                                                                                    (hn == "put") ||
                                                                                                                                                                    (
                                                                                                                                                                        (hn == "get") ||
                                                                                                                                                                        (
                                                                                                                                                                            (hn == "has") ||
                                                                                                                                                                            (
                                                                                                                                                                                (hn == "del") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (hn == "cat") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (hn == "sub") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (hn == "str") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (hn == "sym") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (hn == "int") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (hn == "vec") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (hn == "map-get-or") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (hn == "get-or") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (hn == "vec-get-or") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (hn == "pvec-get-or") ||
                                                                                                                                                                                                                        ((hn == "list-head-or") || ((hn == "try-parse-lisp") || ((hn == "print") || (hn == "error"))))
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

/// Register macro names (bare or module-prefixed) into the lexical bound/macro tracking map.
pub fn xaf_add_mac_names(pfx: Val, mns: Val, acc: Val) -> Val {
    if mns.is_none() {
        acc
    } else {
        xaf_add_mac_names(pfx, tail(mns), xaf_put_mac(acc, (if pfx.is_none() { head(mns) } else { concat(pfx, "/", head(mns)) })))
    }
}

/// Gather `defmacro` names declared directly inside a `(module ...)` body.
pub fn xaf_collect_mod_macs(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "defmacro") && pairp(tail(xs))) {
                let mn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                xaf_collect_mod_macs(tail(items), (if mn.is_none() { acc } else { cons(mn, acc) }))
            } else {
                xaf_collect_mod_macs(tail(items), acc)
            }
        } else {
            xaf_collect_mod_macs(tail(items), acc)
        }
    }
}

/// Collect exported symbol names listed inside an `(export ...)` clause.
pub fn xaf_collect_export_syms(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let s = xaf_sym_low(xaf_item_node(head(items)));
        xaf_collect_export_syms(tail(items), (if s.is_none() { acc } else { cons(s, acc) }))
    }
}

/// Aggregate all symbols exported by a `(module ...)` body for import resolution.
pub fn xaf_collect_mod_exports(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if (hn == "export") {
                xaf_collect_mod_exports(tail(items), xaf_collect_export_syms(tail(xs), acc))
            } else {
                xaf_collect_mod_exports(tail(items), acc)
            }
        } else {
            xaf_collect_mod_exports(tail(items), acc)
        }
    }
}

/// First-pass scope scan indexing top-level macros, local defs, and in-file module definitions.
pub fn xaf_collect_top_pass1(items: Val, bmap: Val, mmods: Val, mexports: Val) -> Val {
    if items.is_none() {
        (bmap, mmods, mexports)
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "defmacro") && pairp(tail(xs))) {
                let mn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                xaf_collect_top_pass1(tail(items), (if mn.is_none() { bmap } else { xaf_put_mac(bmap, mn) }), mmods, mexports)
            } else if (al_truthy(&(xaf_defun_head_p(hn))) && pairp(tail(xs))) {
                let fn_ = xaf_type_hdr_name(xaf_item_node(head(tail(xs))));
                xaf_collect_top_pass1(tail(items), (if fn_.is_none() { bmap } else { xaf_put_ldef(bmap, fn_) }), mmods, mexports)
            } else if ((hn == "module") && pairp(tail(xs))) {
                let modn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                if modn.is_none() {
                    xaf_collect_top_pass1(tail(items), bmap, mmods, mexports)
                } else {
                    let mmacs = xaf_collect_mod_macs(tail(tail(xs)), None);
                    let mexps = xaf_collect_mod_exports(tail(tail(xs)), None);
                    let b2 = xaf_add_mac_names(modn, mmacs, bmap);
                    xaf_collect_top_pass1(tail(items), b2, map_put(mmods, modn, mmacs), map_put(mexports, modn, mexps))
                }
            } else {
                xaf_collect_top_pass1(tail(items), bmap, mmods, mexports)
            }
        } else {
            xaf_collect_top_pass1(tail(items), bmap, mmods, mexports)
        }
    }
}

/// Second-pass scan resolving `(import ...)` forms to propagate module macro visibility and external-import flags.
pub fn xaf_collect_imports_pass2(items: Val, mmods: Val, bmap: Val) -> Val {
    if items.is_none() {
        bmap
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "import") && pairp(tail(xs))) {
                let modn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                if modn.is_none() {
                    xaf_collect_imports_pass2(tail(items), mmods, bmap)
                } else if (!mmods.contains_key(modn)) {
                    xaf_collect_imports_pass2(tail(items), mmods, map_put(bmap, "__xaf_ext_imp__", true))
                } else {
                    let mmacs = al_map_get_or(mmods, modn, None);
                    let rest = tail(tail(xs));
                    let r0 = al_list_head_or(rest, None);
                    let kw = (if r0.is_none() { None } else { xaf_sym_low(xaf_item_node(r0)) });
                    let b2 = (if ((kw == ":as") && pairp(tail(rest))) { {
                        let al = xaf_sym_low(xaf_item_node(head(tail(rest))));
                        if al.is_none() {
                            bmap
                        } else {
                            xaf_add_mac_names(al, mmacs, bmap)
                        }
                    } } else { xaf_add_mac_names(None, mmacs, bmap) });
                    xaf_collect_imports_pass2(tail(items), mmods, b2)
                }
            } else if ((hn == "module") && pairp(tail(xs)) && pairp(tail(tail(xs)))) {
                xaf_collect_imports_pass2(tail(items), mmods, xaf_collect_imports_pass2(tail(tail(xs)), mmods, bmap))
            } else {
                xaf_collect_imports_pass2(tail(items), mmods, bmap)
            }
        } else {
            xaf_collect_imports_pass2(tail(items), mmods, bmap)
        }
    }
}

/// Collect direct `(type ...)` alias definitions and nominal `struct`/`data` declarations in one scope.
pub fn xaf_collect_scope_types(items: Val, owner: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "type") && (xaf_list_len(xs) == 3)) {
                let hdr_nd = xaf_item_node(head(tail(xs)));
                let tname = xaf_type_hdr_name(hdr_nd);
                xaf_collect_scope_types(tail(items), owner, if tname.is_none() {
                    acc
                } else {
                    map_put(acc, tname, vec![xaf_type_hdr_tparams(hdr_nd), xaf_item_node(nth(2, xs)), owner, tname])
                })
            } else if (((hn == "struct") || (hn == "defstruct") || (hn == "data")) && pairp(tail(xs))) {
                let sname = xaf_type_hdr_name(xaf_item_node(head(tail(xs))));
                xaf_collect_scope_types(tail(items), owner, if (sname.is_none() || acc.contains_key(sname)) {
                    acc
                } else {
                    map_put(acc, sname, sym("nominal"))
                })
            } else {
                xaf_collect_scope_types(tail(items), owner, acc)
            }
        } else {
            xaf_collect_scope_types(tail(items), owner, acc)
        }
    }
}

/// Collect raw local type and struct/data tables for every top-level `(module ...)` body in the file.
pub fn xaf_collect_mod_raw_types(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "module") && pairp(tail(xs))) {
                let modn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                if modn.is_none() {
                    xaf_collect_mod_raw_types(tail(items), acc)
                } else {
                    let mt = xaf_collect_scope_types(tail(tail(xs)), modn, HashMap::new());
                    xaf_collect_mod_raw_types(tail(items), (if (mt.len() > 0) { map_put(acc, modn, mt) } else { acc }))
                }
            } else {
                xaf_collect_mod_raw_types(tail(items), acc)
            }
        } else {
            xaf_collect_mod_raw_types(tail(items), acc)
        }
    }
}

/// Overlay all key-value entries from one scope map onto another.
pub fn xaf_merge_map_keys(ks: Val, src: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        let k = head(ks);
        xaf_merge_map_keys(tail(ks), src, map_put(dst, k, src.get(k)))
    }
}

/// Bind exported module type aliases and nominal types into an importing scope map respecting `:as` and `:only`.
pub fn xaf_bind_imp_types_loop(exps: Val, mt: Val, pfx: Val, alias: Val, onlymap: Val, has_only: Val, tmap: Val) -> Val {
    if exps.is_none() {
        tmap
    } else {
        let tn = head(exps);
        if (!mt.contains_key(tn)) {
            xaf_bind_imp_types_loop(tail(exps), mt, pfx, alias, onlymap, has_only, tmap)
        } else {
            let ent = mt.get(tn);
            let in_only = ((!al_truthy(&(has_only))) || onlymap.contains_key(tn));
            let t1 = if (alias.is_none() || al_truthy(&(in_only))) {
                map_put(tmap, concat(pfx, "/", tn), ent)
            } else {
                tmap
            };
            let t2 = (if (alias.is_none() && al_truthy(&(in_only))) { map_put(t1, tn, ent) } else { t1 });
            xaf_bind_imp_types_loop(tail(exps), mt, pfx, alias, onlymap, has_only, t2)
        }
    }
}

/// Apply in-file `(import ...)` clauses in one scope to bring exported module type aliases into view.
pub fn xaf_apply_type_imports(items: Val, raw_mtypes: Val, mexports: Val, tmap: Val) -> Val {
    if items.is_none() {
        tmap
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "import") && pairp(tail(xs))) {
                let modn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                if (modn.is_none() || (!raw_mtypes.contains_key(modn))) {
                    xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)
                } else {
                    let (ok, alias, onlymap, onlykeys, has_only) = xaf_parse_macros_imp_opts(tail(tail(xs)), None, HashMap::new(), None, None);
                    if ok.is_none() {
                        xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)
                    } else {
                        let pfx = (if alias.is_none() { modn } else { alias });
                        let exps = al_map_get_or(mexports, modn, None);
                        let mt = raw_mtypes.get(modn);
                        xaf_apply_type_imports(tail(items), raw_mtypes, mexports, xaf_bind_imp_types_loop(exps, mt, pfx, alias, onlymap, has_only, tmap))
                    }
                }
            } else {
                xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)
            }
        } else {
            xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)
        }
    }
}

/// Build per-module effective type maps combining top-level types, module imports, and local overrides.
pub fn xaf_build_mod_type_maps(items: Val, top_raw: Val, raw_mtypes: Val, mexports: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "module") && pairp(tail(xs))) {
                let modn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                if modn.is_none() {
                    xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, acc)
                } else {
                    let m_raw = al_map_get_or(raw_mtypes, modn, HashMap::new());
                    let m_imp = xaf_apply_type_imports(tail(tail(xs)), raw_mtypes, mexports, top_raw);
                    let m_tmap = xaf_merge_map_keys(map_keys(m_raw), m_raw, m_imp);
                    xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, map_put(acc, modn, m_tmap))
                }
            } else {
                xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, acc)
            }
        } else {
            xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, acc)
        }
    }
}

/// Collect the `!`-prefixed effect-variable names of one parameterized header `(Name !e ...)`.
pub fn xaf_collect_hdr_evars(pitems: Val, acc: Val) -> Val {
    if pitems.is_none() {
        acc
    } else {
        let pn = xaf_item_node(head(pitems));
        if (al_truthy(&(xaf_is_sym_node(pn))) &&
            al_truthy(&({
                let s = al_at(pn, 2);
                ((s.len() > 1) && (al_at(s, 0) == 33))
            }))) {
            xaf_collect_hdr_evars(tail(pitems), map_put(acc, al_at(pn, 2), true))
        } else {
            xaf_collect_hdr_evars(tail(pitems), acc)
        }
    }
}

/// Scan a scope's `type`/`struct`/`data`/`def` headers (descending into inline modules) for declared
/// effect variables, so `!e` in a type argument is never mistaken for a unique `!Type` marker.
pub fn xaf_collect_evars_items(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let nd = xaf_item_node(head(items));
        if (!(al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1)))) {
            xaf_collect_evars_items(tail(items), acc)
        } else {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "module") && pairp(tail(xs))) {
                xaf_collect_evars_items(tail(items), xaf_collect_evars_items(tail(tail(xs)), acc))
            } else if (al_truthy(&(xaf_trait_impl_head_p(hn))) && pairp(tail(xs))) {
                let (hdr, members) = xaf_split_trait_impl_hdr(hn, tail(xs));
                let h0 = xaf_item_node(head(hdr));
                let acc1 = (if ((hn == "trait") && al_eq(al_at(h0, 0), sym("list")) && pairp(al_at(h0, 1))) { xaf_collect_hdr_evars(tail(al_at(h0, 1)), acc) } else { (if ((hn == "impl") && pairp(tail(hdr)) && al_eq(al_at(h0, 0), sym("list")) && pairp(al_at(h0, 1))) { xaf_collect_hdr_evars(al_at(h0, 1), acc) } else { acc }) });
                xaf_collect_evars_items(tail(items), xaf_collect_evars_items(members, acc1))
            } else if (((hn == "type") ||
                    (hn == "struct") ||
                    (hn == "defstruct") ||
                    (hn == "data") ||
                    (hn == "def") ||
                    (hn == "def-") ||
                    (hn == "defun") ||
                    (hn == "defun-local")) &&
                pairp(tail(xs))) {
                let hdr = xaf_item_node(head(tail(xs)));
                xaf_collect_evars_items(tail(items), if (al_eq(al_at(hdr, 0), sym("list")) && pairp(al_at(hdr, 1))) {
                    xaf_collect_hdr_evars(tail(al_at(hdr, 1)), acc)
                } else {
                    acc
                })
            } else {
                xaf_collect_evars_items(tail(items), acc)
            }
        }
    }
}

/// Attach top-level and per-module type-alias maps onto the scope map when any type declarations exist.
pub fn xaf_attach_type_maps(items: Val, mexports: Val, bmap: Val) -> Val {
    let top_raw = xaf_collect_scope_types(items, "", HashMap::new());
    let raw_mtypes = xaf_collect_mod_raw_types(items, HashMap::new());
    if ((top_raw.len() == 0) && (raw_mtypes.len() == 0)) {
        bmap
    } else {
        let top_tmap = xaf_apply_type_imports(items, raw_mtypes, mexports, top_raw);
        let all_tmaps = xaf_build_mod_type_maps(items, top_raw, raw_mtypes, mexports, map_put(HashMap::new(), "", top_tmap));
        map_put(map_put(bmap, "__xaf_types__", top_tmap), "__xaf_mtypes__", all_tmaps)
    }
}

/// Run both collection passes to build the macro/def/type-alias map alongside per-module macro and export tables.
pub fn xaf_collect_macros_with_mods(items: Val, acc: Val) -> Val {
    let (b1, mmods, mexports) = xaf_collect_top_pass1(items, acc, HashMap::new(), HashMap::new());
    let b2 = xaf_collect_imports_pass2(items, mmods, b1);
    let evars = xaf_collect_evars_items(items, HashMap::new());
    let b2e = (if (evars.len() == 0) { b2 } else { map_put(b2, "__xaf_evars__", evars) });
    let b3 = xaf_attach_type_maps(items, mexports, b2e);
    (b3, mmods, mexports)
}

/// Convenience wrapper returning the collected macro map and per-module macro table.
pub fn xaf_collect_macros_with_mmods(items: Val, acc: Val) -> Val {
    let (b2, mmods, mexports) = xaf_collect_macros_with_mods(items, acc);
    (b2, mmods)
}

/// Convenience wrapper returning only the collected macro/def visibility map.
pub fn xaf_collect_macros_loop(items: Val, acc: Val) -> Val {
    let (b2, mmods, mexports) = xaf_collect_macros_with_mods(items, acc);
    b2
}

/// Push the CST nodes of an item list onto an explicit traversal stack.
pub fn xaf_push_item_nodes(items: Val, stk: Val) -> Val {
    if items.is_none() {
        stk
    } else {
        xaf_push_item_nodes(tail(items), cons(xaf_item_node(head(items)), stk))
    }
}

/// Push CST nodes paired with their current quasiquote nesting depth onto a traversal stack.
pub fn xaf_push_item_nodes_qq(items: Val, qq: Val, stk: Val) -> Val {
    if items.is_none() {
        stk
    } else {
        xaf_push_item_nodes_qq(tail(items), qq, cons(cons(xaf_item_node(head(items)), qq), stk))
    }
}

/// Expand a compound CST node onto the mention-search stack while updating quasiquote depth accurately.
pub fn xaf_mentions_push_children(nd: Val, qq: Val, rem: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("quote")) {
        let qstr = al_at(nd, 1);
        let inner = xaf_item_node(al_at(nd, 2));
        if (qstr == "'") {
            if (qq == 0) {
                rem
            } else {
                cons(cons(inner, qq), rem)
            }
        } else if (qstr == "`") {
            cons(cons(inner, al_wrap((qq + 1))), rem)
        } else if ((qstr == ",") || (qstr == ",@")) {
            cons(cons(inner, (if (qq > 0) { al_wrap((qq - 1)) } else { 0 })), rem)
        } else {
            cons(cons(inner, qq), rem)
        }
    } else if al_eq(k, sym("vec")) {
        xaf_push_item_nodes_qq(al_at(nd, 1), qq, rem)
    } else if al_eq(k, sym("dot")) {
        cons(cons(xaf_item_node(al_at(nd, 2)), qq), xaf_push_item_nodes_qq(al_at(nd, 1), qq, rem))
    } else if al_eq(k, sym("list")) {
        let items = al_at(nd, 1);
        if items.is_none() {
            rem
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if (hn == "quote") {
                if (qq == 0) {
                    rem
                } else {
                    xaf_push_item_nodes_qq(tail(items), qq, rem)
                }
            } else if (hn == "quasiquote") {
                xaf_push_item_nodes_qq(tail(items), al_wrap((qq + 1)), rem)
            } else if ((hn == "unquote") || (hn == "unquote-splicing")) {
                xaf_push_item_nodes_qq(tail(items), (if (qq > 0) { al_wrap((qq - 1)) } else { 0 }), rem)
            } else {
                xaf_push_item_nodes_qq(items, qq, rem)
            }
        }
    } else {
        rem
    }
}

/// Explicit-stack search checking whether a target symbol appears evaluated (qq=0) in a subtree.
pub fn xaf_mentions_sym_loop(stk: Val, target: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let ent = head(stk);
        let nd = head(ent);
        let qq = tail(ent);
        let rem = tail(stk);
        if al_eq(al_at(nd, 0), sym("atom")) {
            if ((qq == 0) && al_truthy(&(xaf_is_sym_node(nd))) && (al_at(nd, 2) == target)) {
                true
            } else {
                xaf_mentions_sym_loop(rem, target)
            }
        } else {
            xaf_mentions_sym_loop(xaf_mentions_push_children(nd, qq, rem), target)
        }
    }
}

/// Determine if a CST subtree references a symbol in evaluated position (guarding against capture).
pub fn xaf_mentions_sym(nd: Val, target: Val) -> Val {
    xaf_mentions_sym_loop(vec![cons(nd, 0)], target)
}

/// Explicit-stack search checking if any symbol from a map appears evaluated in a subtree.
pub fn xaf_mentions_any_loop(stk: Val, tmap: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let ent = head(stk);
        let nd = head(ent);
        let qq = tail(ent);
        let rem = tail(stk);
        if al_eq(al_at(nd, 0), sym("atom")) {
            if ((qq == 0) && al_truthy(&(xaf_is_sym_node(nd))) && tmap.contains_key(al_at(nd, 2))) {
                true
            } else {
                xaf_mentions_any_loop(rem, tmap)
            }
        } else {
            xaf_mentions_any_loop(xaf_mentions_push_children(nd, qq, rem), tmap)
        }
    }
}

/// Determine if a CST subtree references any symbol in a set (used for parallel-let safety).
pub fn xaf_mentions_any(nd: Val, tmap: Val) -> Val {
    if (tmap.len() == 0) {
        None
    } else {
        xaf_mentions_any_loop(vec![cons(nd, 0)], tmap)
    }
}

/// t if nd contains (at quasiquote depth 0, outside quotes) a call whose head is a user/opaque macro.
/// Such calls may expand to arbitrary symbols, so textual capture checks are unsound.
pub fn xaf_has_user_mac_call_loop(stk: Val, bound: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let ent = head(stk);
        let nd = head(ent);
        let qq = tail(ent);
        let rem = tail(stk);
        let k = al_at(nd, 0);
        if (al_eq(k, sym("list")) && (qq == 0)) {
            let items = al_at(nd, 1);
            let hn = (if pairp(items) { xaf_sym_low(xaf_item_node(head(items))) } else { None });
            if (hn == "quote") {
                xaf_has_user_mac_call_loop(rem, bound)
            } else if al_truthy(&(xaf_is_user_mac_p(hn, bound))) {
                true
            } else {
                xaf_has_user_mac_call_loop(xaf_mentions_push_children(nd, qq, rem), bound)
            }
        } else if (al_eq(k, sym("quote")) ||
            al_eq(k, sym("vec")) ||
            al_eq(k, sym("dot")) ||
            al_eq(k, sym("list"))) {
            xaf_has_user_mac_call_loop(xaf_mentions_push_children(nd, qq, rem), bound)
        } else {
            xaf_has_user_mac_call_loop(rem, bound)
        }
    }
}

/// Check whether an expression contains an unquoted user/opaque macro call whose expansion could capture variables.
pub fn xaf_has_user_mac_call_p(nd: Val, bound: Val) -> Val {
    xaf_has_user_mac_call_loop(vec![cons(nd, 0)], bound)
}

/// Check whether any item in a list contains an unquoted user or opaque macro call.
pub fn xaf_items_have_user_mac_call_p(items: Val, bound: Val) -> Val {
    if items.is_none() {
        None
    } else if al_truthy(&(xaf_has_user_mac_call_p(xaf_item_node(head(items)), bound))) {
        true
    } else {
        xaf_items_have_user_mac_call_p(tail(items), bound)
    }
}

/// t if nd contains (anywhere, including inside quotes) a compiler-internal __xa*/__xam* symbol.
pub fn xaf_has_internal_sym_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let nd = head(stk);
        let rem = tail(stk);
        let k = al_at(nd, 0);
        if al_eq(k, sym("atom")) {
            let low = al_at(nd, 2);
            if (al_truthy(&(xaf_is_sym_node(nd))) &&
                (low.len() >= 4) &&
                al_truthy(&(string_eq_at(low, 0, "__xa")))) {
                true
            } else {
                xaf_has_internal_sym_loop(rem)
            }
        } else if al_eq(k, sym("quote")) {
            xaf_has_internal_sym_loop(cons(xaf_item_node(al_at(nd, 2)), rem))
        } else if (al_eq(k, sym("list")) || al_eq(k, sym("vec"))) {
            xaf_has_internal_sym_loop(xaf_push_item_nodes(al_at(nd, 1), rem))
        } else if al_eq(k, sym("dot")) {
            xaf_has_internal_sym_loop(cons(xaf_item_node(al_at(nd, 2)), xaf_push_item_nodes(al_at(nd, 1), rem)))
        } else {
            xaf_has_internal_sym_loop(rem)
        }
    }
}

/// Check whether any item in a list references compiler-internal `__xa*` symbols.
pub fn xaf_items_have_internal_sym_p(items: Val) -> Val {
    xaf_has_internal_sym_loop(xaf_push_item_nodes(items, None))
}

/// Test whether any item in a list references a given symbol in evaluated position.
pub fn xaf_items_mention_sym(items: Val, target: Val) -> Val {
    if items.is_none() {
        None
    } else if al_truthy(&(xaf_mentions_sym(xaf_item_node(head(items)), target))) {
        true
    } else {
        xaf_items_mention_sym(tail(items), target)
    }
}

/// Check whether a node is an atom or simple quote that cannot have evaluation side effects.
pub fn xaf_pure_atom_p(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        true
    } else if al_eq(k, sym("quote")) {
        (al_at(nd, 1) == "'")
    } else if (al_eq(k, sym("list")) && (xaf_list_head_low(nd) == "quote")) {
        true
    } else {
        None
    }
}

/// Verify that all intermediate arguments in a nested call are pure atoms so unwrapping preserves evaluation order.
pub fn xaf_all_pure_atoms_p(items: Vec<Vec<Val>>) -> bool {
    xaf_all_p(items, (|it| {
        xaf_pure_atom_p(xaf_item_node(it))
    }))
}

/// Recognize pure constant literals (nil, t, numbers, strings, quoted atoms) safe to deduplicate in guards.
pub fn xaf_pure_literal_p(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        let raw = al_at(nd, 1);
        let low = al_at(nd, 2);
        if (low == "nil") {
            true
        } else {
            if (low == "t") {
                true
            } else {
                (if ((raw.len() > 0) && (al_at(raw, 0) == 34)) { true } else { xaf_atom_is_num_p(raw) })
            }
        }
    } else if al_eq(k, sym("quote")) {
        ((al_at(nd, 1) == "'") && al_eq(al_at(xaf_item_node(al_at(nd, 2)), 0), sym("atom")))
    } else if (al_eq(k, sym("list")) &&
        (xaf_list_head_low(nd) == "quote") &&
        (xaf_list_len(al_at(nd, 1)) == 2)) {
        al_eq(al_at(xaf_item_node(head(tail(al_at(nd, 1)))), 0), sym("atom"))
    } else {
        None
    }
}

/// Recursively compare two item lists for structural AST equality ignoring comments and spans.
pub fn xaf_node_struct_eq_list(xs: Val, ys: Val) -> Val {
    if (xs.is_none() && ys.is_none()) {
        true
    } else if (xs.is_none() || ys.is_none()) {
        None
    } else if al_truthy(&(xaf_node_struct_eq(xaf_item_node(head(xs)), xaf_item_node(head(ys))))) {
        xaf_node_struct_eq_list(tail(xs), tail(ys))
    } else {
        None
    }
}

/// Compare two CST nodes for canonical structural equality (using lowercased symbol keys and atom-kind parity).
pub fn xaf_node_struct_eq(a: Val, b: Val) -> Val {
    let ka = al_at(a, 0);
    let kb = al_at(b, 0);
    if (!(al_eq(ka, kb))) {
        None
    } else if al_eq(ka, sym("atom")) {
        (al_eq(xaf_is_sym_node(a), xaf_is_sym_node(b)) && (al_at(a, 2) == al_at(b, 2)))
    } else if al_eq(ka, sym("quote")) {
        if (al_at(a, 1) == al_at(b, 1)) {
            xaf_node_struct_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
        } else {
            None
        }
    } else if (al_eq(ka, sym("list")) || al_eq(ka, sym("vec"))) {
        xaf_node_struct_eq_list(al_at(a, 1), al_at(b, 1))
    } else if al_eq(ka, sym("dot")) {
        if al_truthy(&(xaf_node_struct_eq_list(al_at(a, 1), al_at(b, 1)))) {
            xaf_node_struct_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract the bound variable name from either a plain `x` or typed `(x Type)` binding LHS.
pub fn xaf_bnd_lhs_sym(bnd_nd: Val) -> Val {
    if (al_eq(al_at(bnd_nd, 0), sym("list")) && (xaf_list_len(al_at(bnd_nd, 1)) == 2)) {
        let lhs = xaf_item_node(head(al_at(bnd_nd, 1)));
        if al_truthy(&(xaf_is_sym_node(lhs))) {
            al_at(lhs, 2)
        } else if (al_eq(al_at(lhs, 0), sym("list")) &&
            pairp(al_at(lhs, 1)) &&
            al_truthy(&(xaf_is_sym_node(xaf_item_node(head(al_at(lhs, 1))))))) {
            al_at(xaf_item_node(head(al_at(lhs, 1))), 2)
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract the bound variable name only when the binding LHS is an untyped plain symbol.
pub fn xaf_bnd_plain_sym(bnd_nd: Val) -> Val {
    if (al_eq(al_at(bnd_nd, 0), sym("list")) && (xaf_list_len(al_at(bnd_nd, 1)) == 2)) {
        let lhs = xaf_item_node(head(al_at(bnd_nd, 1)));
        if al_truthy(&(xaf_is_sym_node(lhs))) {
            al_at(lhs, 2)
        } else {
            None
        }
    } else {
        None
    }
}

/// Return the RHS expression item of a two-element `(lhs rhs)` let-binding node.
pub fn xaf_bnd_rhs_item(bnd_nd: Val) -> Val {
    head(tail(al_at(bnd_nd, 1)))
}

/// Verify that a let-binding node is a well-formed 2-element list with a recognizable LHS symbol.
pub fn xaf_bnd_valid_p(bnd_nd: Val) -> Val {
    (
        al_eq(al_at(bnd_nd, 0), sym("list")) &&
        ((xaf_list_len(al_at(bnd_nd, 1)) == 2) && (!xaf_bnd_lhs_sym(bnd_nd).is_none()))
    )
}

/// Ensure every binding in a let/let* header is well-formed before attempting flattening.
pub fn xaf_all_bnds_valid_p(bitems: Vec<Vec<Val>>) -> bool {
    xaf_all_p(bitems, (|it| {
        xaf_bnd_valid_p(xaf_item_node(it))
    }))
}

/// Walk parallel `let` bindings checking that no RHS mentions an earlier binder in the same header.
pub fn xaf_par_let_seq_safe_loop(bitems: Val, seen: Val, bound: Val) -> Val {
    if bitems.is_none() {
        true
    } else {
        let bnd = xaf_item_node(head(bitems));
        let nm = xaf_bnd_lhs_sym(bnd);
        let rhs = xaf_item_node(xaf_bnd_rhs_item(bnd));
        if (al_truthy(&(xaf_mentions_any(rhs, seen))) ||
            ((seen.len() > 0) && al_truthy(&(xaf_has_user_mac_call_p(rhs, bound))))) {
            None
        } else {
            xaf_par_let_seq_safe_loop(tail(bitems), (if nm.is_none() { seen } else { map_put(seen, nm, true) }), bound)
        }
    }
}

/// Decide whether a parallel `let` can be safely converted to sequential `let*` without changing scoping.
pub fn xaf_par_let_seq_safe_p(bitems: Val, bound: Val) -> Val {
    if (bitems.is_none() || tail(bitems).is_none()) {
        true
    } else {
        xaf_par_let_seq_safe_loop(bitems, HashMap::new(), bound)
    }
}

/// Distinguish effect capability markers (`!io`, `!fs`, `!ffi`, etc.) from linear/unique `!Type` annotations.
pub fn xaf_cap_sym_p(s: Val) -> Val {
    (
        (s == "!io") ||
        (
            (s == "!fs") ||
            (
                (s == "!fs-ro") ||
                (
                    (s == "!fs-rw") ||
                    (
                        (s == "!net") ||
                        (
                            (s == "!exec") ||
                            (
                                (s == "!actors") ||
                                ((s == "!jit") || ((s == "!try") || ((s == "!dyn") || ((s == "!ffi") || (s == "!pure")))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Recognize built-in Alien type names and keywords so unresolved external types can be distinguished.
pub fn xaf_is_builtin_type_name_p(s: Val) -> Val {
    (
        (s == "any") ||
        (
            (s == "t") ||
            (
                (s == "nil") ||
                (
                    (s == "_") ||
                    (
                        (s == "i64") ||
                        (
                            (s == "int") ||
                            (
                                (s == "fixnum") ||
                                (
                                    (s == "num") ||
                                    (
                                        (s == "number") ||
                                        (
                                            (s == "f64") ||
                                            (
                                                (s == "float") ||
                                                (
                                                    (s == "bool") ||
                                                    (
                                                        (s == "boolean") ||
                                                        (
                                                            (s == "str") ||
                                                            (
                                                                (s == "string") ||
                                                                (
                                                                    (s == "sym") ||
                                                                    (
                                                                        (s == "symbol") ||
                                                                        (
                                                                            (s == "slice") ||
                                                                            (
                                                                                (s == "bytes") ||
                                                                                (
                                                                                    (s == "chan") ||
                                                                                    (
                                                                                        (s == "f64-vec") ||
                                                                                        (
                                                                                            (s == "i64-vec") ||
                                                                                            (
                                                                                                (s == "f32-vec") ||
                                                                                                (
                                                                                                    (s == "i32-vec") ||
                                                                                                    (
                                                                                                        (s == "u8-vec") ||
                                                                                                        (
                                                                                                            (s == "vec") ||
                                                                                                            (
                                                                                                                (s == "vector") ||
                                                                                                                (
                                                                                                                    (s == "pvec") ||
                                                                                                                    (
                                                                                                                        (s == "map") ||
                                                                                                                        (
                                                                                                                            (s == "pid") ||
                                                                                                                            (
                                                                                                                                (s == "pair") ||
                                                                                                                                (
                                                                                                                                    (s == "list") ||
                                                                                                                                    (
                                                                                                                                        (s == "?") ||
                                                                                                                                        (
                                                                                                                                            (s == "or") ||
                                                                                                                                            (
                                                                                                                                                (s == "tuple") ||
                                                                                                                                                (
                                                                                                                                                    (s == "future") ||
                                                                                                                                                    (
                                                                                                                                                        (s == "fn") ||
                                                                                                                                                        (
                                                                                                                                                            (s == "function") ||
                                                                                                                                                            (
                                                                                                                                                                (s == "values") ||
                                                                                                                                                                ((s == "struct") || ((s == "data") || ((s == "type") || ((s == "module") || (s == "import")))))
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

/// Test whether a symbol string is a non-capability linear/unique `!Type` marker.
pub fn xaf_bang_type_sym_p(s: Val) -> Val {
    ((s.len() > 1) && ((al_at(s, 0) == 33) && (!al_truthy(&(xaf_cap_sym_p(s))))))
}

/// Push type-argument CST nodes onto the uniqueness-resolution worklist under the caller's scope.
pub fn xaf_push_type_items(items: Val, tmap: Val, tps: Val, top_p: Val, stk: Val) -> Val {
    if items.is_none() {
        stk
    } else {
        xaf_push_type_items(tail(items), tmap, tps, top_p, cons(vec![xaf_item_node(head(items)), tmap, tps, top_p], stk))
    }
}

/// Return true when a parameterized type alias body can expose a type argument at top-level position.
pub fn xaf_type_alias_arg_top_p(ebody: Val, etps: Val, ntmap: Val) -> Val {
    if al_truthy(&(xaf_is_sym_node(ebody))) {
        etps.contains_key(al_at(ebody, 2))
    } else if (al_eq(al_at(ebody, 0), sym("list")) && pairp(al_at(ebody, 1))) {
        let hd = xaf_item_node(head(al_at(ebody, 1)));
        if (!al_truthy(&(xaf_is_sym_node(hd)))) {
            None
        } else {
            let hs = al_at(hd, 2);
            (
                (hs == "or") ||
                (
                    (!al_truthy(&(xaf_is_builtin_type_name_p(hs)))) &&
                    (!((!ntmap.is_none()) && al_eq(ntmap.get(hs), sym("nominal"))))
                )
            )
        }
    } else {
        None
    }
}

/// True when a `!`-prefixed type argument names an effect variable declared by a header in this file
/// (`(struct (Router !e) ...)`) rather than a linear/unique `!Type` ownership marker.
pub fn xaf_evar_sym_p(s: Val, evars: Val) -> bool {
    ((!evars.is_none()) && evars.contains_key(s))
}

/// Search a type annotation AST (resolving local and module-scoped `(type ...)` aliases safely
/// with cycle/DAG memoization) for any linear/unique `!Type` ownership marker.
pub fn xaf_node_has_bang_type_loop(stk: Val, all_tmaps: Val, has_ext_imp: Val, evars: Val, seen: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let fr = head(stk);
        let rem = tail(stk);
        let nd = al_at(fr, 0);
        let tmap = al_at(fr, 1);
        let tps = al_at(fr, 2);
        let top_p = al_at(fr, 3);
        let k = al_at(nd, 0);
        if al_truthy(&(xaf_is_sym_node(nd))) {
            let s = al_at(nd, 2);
            if al_truthy(&(xaf_bang_type_sym_p(s))) {
                if al_truthy(&(xaf_evar_sym_p(s, evars))) {
                    xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                } else {
                    true
                }
            } else if ((!tps.is_none()) && tps.contains_key(s)) {
                xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
            } else if ((!tmap.is_none()) && tmap.contains_key(s)) {
                let ent = tmap.get(s);
                if (al_eq(ent, sym("nominal")) || ((al_at(ent, 0)).len() > 0)) {
                    xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                } else {
                    let eowner = al_at(ent, 2);
                    let ckey = concat(eowner.len().to_string(), ":", eowner, ":", al_at(ent, 3));
                    if seen.contains_key(ckey) {
                        xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                    } else {
                        let ntmap = (if all_tmaps.is_none() { tmap } else { al_map_get_or(all_tmaps, eowner, tmap) });
                        xaf_node_has_bang_type_loop(cons(vec![al_at(ent, 1), ntmap, al_at(ent, 0), top_p], rem), all_tmaps, has_ext_imp, evars, map_put(seen, ckey, true))
                    }
                }
            } else if (al_truthy(&(top_p)) &&
                al_truthy(&(has_ext_imp)) &&
                (!al_truthy(&(xaf_is_builtin_type_name_p(s))))) {
                true
            } else {
                xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
            }
        } else if al_eq(k, sym("list")) {
            let items = al_at(nd, 1);
            if items.is_none() {
                xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
            } else {
                let hd_nd = xaf_item_node(head(items));
                let args = tail(items);
                if (!al_truthy(&(xaf_is_sym_node(hd_nd)))) {
                    xaf_node_has_bang_type_loop(xaf_push_type_items(items, tmap, tps, None, rem), all_tmaps, has_ext_imp, evars, seen)
                } else {
                    let hs = al_at(hd_nd, 2);
                    if al_truthy(&(xaf_bang_type_sym_p(hs))) {
                        true
                    } else if ((hs == "struct") || (hs == "fn") || (hs == "function")) {
                        xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                    } else if ((!((!tps.is_none()) && tps.contains_key(hs))) && (!tmap.is_none()) && tmap.contains_key(hs)) {
                        let ent = tmap.get(hs);
                        if al_eq(ent, sym("nominal")) {
                            xaf_node_has_bang_type_loop(xaf_push_type_items(args, tmap, tps, None, rem), all_tmaps, has_ext_imp, evars, seen)
                        } else {
                            let etps = al_at(ent, 0);
                            let ebody = al_at(ent, 1);
                            let eowner = al_at(ent, 2);
                            let ntmap = (if all_tmaps.is_none() { tmap } else { al_map_get_or(all_tmaps, eowner, tmap) });
                            let arg_top = (if al_truthy(&(top_p)) { xaf_type_alias_arg_top_p(ebody, etps, ntmap) } else { None });
                            let rem1 = xaf_push_type_items(args, tmap, tps, arg_top, rem);
                            let ckey = concat(eowner.len().to_string(), ":", eowner, ":", al_at(ent, 3));
                            if seen.contains_key(ckey) {
                                xaf_node_has_bang_type_loop(rem1, all_tmaps, has_ext_imp, evars, seen)
                            } else {
                                xaf_node_has_bang_type_loop(cons(vec![ebody, ntmap, etps, top_p], rem1), all_tmaps, has_ext_imp, evars, map_put(seen, ckey, true))
                            }
                        }
                    } else if (al_truthy(&(top_p)) &&
                        al_truthy(&(has_ext_imp)) &&
                        (!((!tps.is_none()) && tps.contains_key(hs))) &&
                        (!al_truthy(&(xaf_is_builtin_type_name_p(hs))))) {
                        true
                    } else {
                        xaf_node_has_bang_type_loop(xaf_push_type_items(args, tmap, tps, (if (hs == "or") { top_p } else { None }), rem), all_tmaps, has_ext_imp, evars, seen)
                    }
                }
            }
        } else {
            xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
        }
    }
}

/// Walk the CST list spines to find uniqueness annotations or imports without a work cell per token.
// local
fn xaf_items_have_uq_or_imp_loop(items: Vec<Vec<Val>>, stack: Vec<Vec<Vec<Val>>>) -> bool {
    if items.is_none() {
        (if pairp(stack) { xaf_items_have_uq_or_imp_loop(head(stack), tail(stack)) } else { None })
    } else {
        let nd = xaf_item_node(head(items));
        let rest = tail(items);
        let kind = al_at(nd, 0);
        if al_eq(kind, sym("list")) {
            let children = al_at(nd, 1);
            if children.is_none() {
                xaf_items_have_uq_or_imp_loop(rest, stack)
            } else if (xaf_sym_low(xaf_item_node(head(children))) == "import") {
                true
            } else {
                xaf_items_have_uq_or_imp_loop(children, (if rest.is_none() { stack } else { cons(rest, stack) }))
            }
        } else if (al_eq(kind, sym("atom")) &&
            al_truthy(&(al_at(nd, 6))) &&
            al_truthy(&({
                let name = al_at(nd, 2);
                ((name.len() > 1) && ((al_at(name, 0) == 33) && (!al_truthy(&(xaf_cap_sym_p(name))))))
            }))) {
            true
        } else {
            xaf_items_have_uq_or_imp_loop(rest, stack)
        }
    }
}

/// Check whether a typed binding or parameter carries (directly or via `(type ...)` aliases) a unique `!Type` annotation.
pub fn xaf_lhs_is_uniq_p(lhs_nd: Val, bmap: Val) -> Val {
    if al_eq(al_at(lhs_nd, 0), sym("list")) {
        if pairp(al_at(lhs_nd, 1)) {
            if pairp(tail(al_at(lhs_nd, 1))) {
                {
                    let tmap = (if bmap.is_none() { None } else { bmap.get("__xaf_types__") });
                    let all_tmaps = (if bmap.is_none() { None } else { bmap.get("__xaf_mtypes__") });
                    let fn_tps = (if bmap.is_none() { None } else { bmap.get("__xaf_fn_tparams__") });
                    let evars = (if bmap.is_none() { None } else { bmap.get("__xaf_evars__") });
                    let has_ext = ((!bmap.is_none()) && bmap.contains_key("__xaf_ext_imp__"));
                    xaf_node_has_bang_type_loop(vec![vec![xaf_item_node(head(tail(al_at(lhs_nd, 1)))), tmap, fn_tps, true]], all_tmaps, has_ext, evars, HashMap::new())
                }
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

/// Record function/lambda/bind parameter names (tagging unique `!Type` params and skipping `&rest`) in the lexical scope map.
pub fn xaf_bind_params_map(pitems: Val, bmap: Val) -> Val {
    if pitems.is_none() {
        bmap
    } else {
        let pn = xaf_item_node(head(pitems));
        if al_truthy(&(xaf_is_sym_node(pn))) {
            let s = al_at(pn, 2);
            xaf_bind_params_map(tail(pitems), (if (s == "&rest") { bmap } else { map_put(bmap, s, true) }))
        } else if (al_eq(al_at(pn, 0), sym("list")) &&
            pairp(al_at(pn, 1)) &&
            al_truthy(&(xaf_is_sym_node(xaf_item_node(head(al_at(pn, 1))))))) {
            let nm = al_at(xaf_item_node(head(al_at(pn, 1))), 2);
            if (nm == "&rest") {
                xaf_bind_params_map(tail(pitems), bmap)
            } else {
                let tag = (if al_truthy(&(xaf_lhs_is_uniq_p(pn, bmap))) { sym("uniq") } else { true });
                xaf_bind_params_map(tail(pitems), map_put(bmap, nm, tag))
            }
        } else {
            xaf_bind_params_map(tail(pitems), bmap)
        }
    }
}

/// Record let-binding LHS names (tagging unique `!Type` bindings) in the lexical scope map.
pub fn xaf_bind_let_bnds_map(bitems: Val, bmap: Val) -> Val {
    if bitems.is_none() {
        bmap
    } else {
        let bnd = xaf_item_node(head(bitems));
        let nm = xaf_bnd_lhs_sym(bnd);
        if nm.is_none() {
            xaf_bind_let_bnds_map(tail(bitems), bmap)
        } else {
            let lhs_nd = xaf_item_node(head(al_at(bnd, 1)));
            let tag = (if al_truthy(&(xaf_lhs_is_uniq_p(lhs_nd, bmap))) { sym("uniq") } else { true });
            xaf_bind_let_bnds_map(tail(bitems), map_put(bmap, nm, tag))
        }
    }
}

/// Record let-binding LHS names as shadowed in the lexical scope map.
pub fn xaf_bind_bnds_map(bitems: Val, bmap: Val) -> Val {
    if bitems.is_none() {
        bmap
    } else {
        let nm = xaf_bnd_lhs_sym(xaf_item_node(head(bitems)));
        xaf_bind_bnds_map(tail(bitems), (if nm.is_none() { bmap } else { map_put(bmap, nm, true) }))
    }
}

/// Filter blank-line entries out of trivia lists, retaining only actual comment entries.
pub fn xaf_strip_blank_triv(triv: Val, acc: Val) -> Val {
    if triv.is_none() {
        reverse(acc)
    } else if al_eq(head(head(triv)), sym("cmt")) {
        xaf_strip_blank_triv(tail(triv), cons(head(triv), acc))
    } else {
        xaf_strip_blank_triv(tail(triv), acc)
    }
}

/// Attach relocated comments to the front of a CST item's leading trivia so comments survive rewrites.
pub fn xaf_prepend_triv_to_item(extra: Val, it: Val) -> Val {
    if extra.is_none() {
        it
    } else {
        xaf_mk_item(xaf_append(extra, xaf_item_triv(it)), xaf_item_node(it), xaf_item_eol(it))
    }
}

/// Collect both leading and EOL comments from an absorbed wrapper item for lossless relocation.
pub fn xaf_item_extra_cmts(it: Val) -> Val {
    let lead = xaf_strip_blank_triv(xaf_item_triv(it), None);
    let eol = xaf_item_eol(it);
    if (eol.len() > 0) {
        xaf_append(lead, vec![cons(sym("cmt"), eol)])
    } else {
        lead
    }
}

/// Create a synthetic symbol CST item with no trivia for newly synthesized form heads.
pub fn xaf_mk_sym_item(name: Val) -> Val {
    xaf_mk_item(None, vec![sym("atom"), name, string_downcase(name), -1, -1, -1, true], "")
}

/// Create a synthetic list CST node (start=-1) that will be formatted by the emitter.
pub fn xaf_mk_list_node(items: Val, trail: Val) -> Val {
    vec![sym("list"), items, trail, -1, -1, -1]
}

/// Split a non-empty list into its leading prefix elements and its final element.
pub fn xaf_split_last_loop<A>(xs: Vec<A>, acc: Vec<A>) -> Val {
    if tail(xs).is_none() {
        (reverse(acc), head(xs))
    } else {
        xaf_split_last_loop(tail(xs), cons(head(xs), acc))
    }
}

/// Check whether a CST item carries any leading or end-of-line comments.
pub fn xaf_item_has_cmts_p(it: Vec<Val>) -> bool {
    ((!(xaf_strip_blank_triv(xaf_item_triv(it), None)).is_none()) || (xaf_item_eol(it).len() > 0))
}

/// Check whether any item in a list carries comments that would be lost or reordered by a rewrite.
pub fn xaf_items_have_cmts_p(items: Vec<Vec<Val>>) -> bool {
    xaf_any_p(items, xaf_item_has_cmts_p)
}

/// Match call (fn a1 ... ak target) or nested pure-arg (fn1 a... (fn2 b... target))
/// where target does not occur in intermediate args and comments will not be dropped/reordered.
/// Returns (values t step-pairs-list) in execution order, or (values nil nil).
pub fn xaf_match_thread_step(nd: Val, target: Val, allow_unwrap: Val, bound: Val) -> Val {
    if ((!(al_eq(al_at(nd, 0), sym("list")))) ||
        (!(xaf_strip_blank_triv(al_at(nd, 2), None)).is_none())) {
        (None, None)
    } else {
        let items = al_at(nd, 1);
        if (items.is_none() || tail(items).is_none()) {
            (None, None)
        } else {
            let hd_it = head(items);
            let hd_nd = xaf_item_node(hd_it);
            let hn = xaf_sym_low(hd_nd);
            if (hn.is_none() ||
                (hn == target) ||
                al_truthy(&(xaf_thread_bad_head_p(hn))) ||
                al_truthy(&(xaf_is_user_mac_p(hn, bound))) ||
                al_truthy(&(xaf_has_kw_arg_p(tail(items)))) ||
                al_truthy(&(xaf_item_has_cmts_p(hd_it)))) {
                (None, None)
            } else {
                let (mid, last_it) = xaf_split_last_loop(tail(items), None);
                let last_nd = xaf_item_node(last_it);
                if (al_truthy(&(xaf_items_mention_sym(mid, target))) || al_truthy(&(xaf_item_has_cmts_p(last_it)))) {
                    (None, None)
                } else if (al_truthy(&(xaf_is_sym_node(last_nd))) && (al_at(last_nd, 2) == target)) {
                    let step_nd = if mid.is_none() {
                        hd_nd
                    } else {
                        xaf_mk_list_node(cons(xaf_mk_item(None, hd_nd, ""), mid), None)
                    };
                    (true, vec![cons(None, step_nd)])
                } else if (al_truthy(&(allow_unwrap)) &&
                    (!(hn == "f64-vec-axpy")) &&
                    al_eq(al_at(last_nd, 0), sym("list")) &&
                    al_truthy(&(xaf_all_pure_atoms_p(mid))) &&
                    (!al_truthy(&(xaf_items_have_cmts_p(mid))))) {
                    let (ok, inner_pairs) = xaf_match_thread_step(last_nd, target, allow_unwrap, bound);
                    if ok.is_none() {
                        (None, None)
                    } else {
                        let step_nd = if mid.is_none() {
                            hd_nd
                        } else {
                            xaf_mk_list_node(cons(xaf_mk_item(None, hd_nd, ""), mid), None)
                        };
                        (true, xaf_append(inner_pairs, vec![cons(None, step_nd)]))
                    }
                } else {
                    (None, None)
                }
            }
        }
    }
}

/// Convert matched thread-step nodes into CST items, attaching absorbed leading and EOL comments.
pub fn xaf_pairs_to_step_items(pairs: Val, lead_cmts: Val, tail_eol: Val, firstp: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let p = head(pairs);
        let extra = head(p);
        let nd = tail(p);
        let triv = (if al_truthy(&(firstp)) { xaf_append(lead_cmts, extra) } else { extra });
        let eol = (if tail(pairs).is_none() { tail_eol } else { "" });
        let it = xaf_mk_item(triv, nd, eol);
        xaf_pairs_to_step_items(tail(pairs), lead_cmts, tail_eol, None, cons(it, acc))
    }
}

/// Walk bindings backwards from body to find longest sound thread-last suffix.
/// rbitems: reversed list of binding items (b_N, b_{N-1}, ...)
/// cur-step-items: accumulated step items (in forward order)
/// absorbed: number of bindings absorbed so far
/// Returns (values prefix-bitems-rev init-item steps-items absorbed-cnt)
pub fn xaf_thread_suffix_loop(rbitems: Val, cur_var: Val, cur_step_items: Val, absorbed: Val, allow_unwrap: Val, bound: Val) -> Val {
    if rbitems.is_none() {
        (None, None, cur_step_items, absorbed)
    } else {
        let bi = head(rbitems);
        let bnd = xaf_item_node(bi);
        let vnm = xaf_bnd_plain_sym(bnd);
        if (vnm.is_none() || (!(vnm == cur_var))) {
            (rbitems, None, cur_step_items, absorbed)
        } else {
            let lhs_it = head(al_at(bnd, 1));
            let rhs_it = xaf_bnd_rhs_item(bnd);
            let rhs_nd = xaf_item_node(rhs_it);
            let rem_rb = tail(rbitems);
            let b_pre = xaf_append(xaf_strip_blank_triv(xaf_item_triv(bi), None), xaf_item_extra_cmts(lhs_it));
            let b_post = xaf_append(xaf_strip_blank_triv(al_at(bnd, 2), None), (if (xaf_item_eol(bi).len() > 0) { vec![cons(sym("cmt"), xaf_item_eol(bi))] } else { None }));
            let steps_post = if (pairp(cur_step_items) && (!b_post.is_none())) {
                cons(xaf_prepend_triv_to_item(b_post, head(cur_step_items)), tail(cur_step_items))
            } else {
                cur_step_items
            };
            if rem_rb.is_none() {
                (None, xaf_prepend_triv_to_item(b_pre, rhs_it), steps_post, al_wrap((absorbed + 1)))
            } else {
                let prev_bnd = xaf_item_node(head(rem_rb));
                let prev_var = xaf_bnd_plain_sym(prev_bnd);
                if prev_var.is_none() {
                    (rem_rb, xaf_prepend_triv_to_item(b_pre, rhs_it), steps_post, al_wrap((absorbed + 1)))
                } else {
                    let (ok, st_pairs) = xaf_match_thread_step(rhs_nd, prev_var, allow_unwrap, bound);
                    if (ok.is_none() ||
                        ((!(prev_var == cur_var)) && al_truthy(&(xaf_items_mention_sym(steps_post, prev_var))))) {
                        (rem_rb, xaf_prepend_triv_to_item(b_pre, rhs_it), steps_post, al_wrap((absorbed + 1)))
                    } else {
                        let lead = xaf_append(b_pre, xaf_strip_blank_triv(xaf_item_triv(rhs_it), None));
                        let new_its = xaf_pairs_to_step_items(st_pairs, lead, xaf_item_eol(rhs_it), true, None);
                        xaf_thread_suffix_loop(rem_rb, prev_var, xaf_append(new_its, steps_post), al_wrap((absorbed + 1)), allow_unwrap, bound)
                    }
                }
            }
        }
    }
}

/// Return the peelable leaf symbol key if an initial call peels safely to a non-unique symbol
/// without reordering side effects, borrows, or comments; otherwise nil.
pub fn xaf_peel_leaf_safe_sym(nd: Val, bound: Val) -> Val {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        let s = al_at(nd, 2);
        if al_eq(bound.get(s), sym("uniq")) {
            None
        } else {
            s
        }
    } else if (al_eq(al_at(nd, 0), sym("list")) &&
        (xaf_strip_blank_triv(al_at(nd, 2), None)).is_none() &&
        pairp(al_at(nd, 1)) &&
        pairp(tail(al_at(nd, 1)))) {
        let items = al_at(nd, 1);
        let hd_it = head(items);
        let hn = xaf_sym_low(xaf_item_node(hd_it));
        if (hn.is_none() ||
            (hn == "f64-vec-axpy") ||
            al_truthy(&(xaf_thread_bad_head_p(hn))) ||
            al_truthy(&(xaf_is_user_mac_p(hn, bound))) ||
            al_truthy(&(xaf_has_kw_arg_p(tail(items)))) ||
            al_truthy(&(xaf_item_has_cmts_p(hd_it)))) {
            None
        } else {
            let (mid, last_it) = xaf_split_last_loop(tail(items), None);
            if (al_truthy(&(xaf_all_pure_atoms_p(mid))) &&
                (!al_truthy(&(xaf_items_have_cmts_p(mid)))) &&
                (!al_truthy(&(xaf_item_has_cmts_p(last_it))))) {
                let leaf = xaf_peel_leaf_safe_sym(xaf_item_node(last_it), bound);
                if ((!leaf.is_none()) && (!(al_truthy(&(xaf_items_mention_sym(mid, leaf)))))) {
                    leaf
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Optionally peel init-item = (fn a1 ... ak init0) -> init0 + (fn a1 ... ak)
/// recursively while evaluation order, borrow/consume order, comment order, and !T uniqueness are preserved.
pub fn xaf_maybe_peel_init(init_it: Val, steps: Val, bound: Val, allow_nested: Val) -> Val {
    let nd = xaf_item_node(init_it);
    if ((!(al_eq(al_at(nd, 0), sym("list")))) ||
        (!(xaf_strip_blank_triv(al_at(nd, 2), None)).is_none())) {
        (init_it, steps)
    } else {
        let items = al_at(nd, 1);
        if (items.is_none() || tail(items).is_none()) {
            (init_it, steps)
        } else {
            let hd_it = head(items);
            let hd_nd = xaf_item_node(hd_it);
            let hn = xaf_sym_low(hd_nd);
            if (hn.is_none() ||
                (hn == "f64-vec-axpy") ||
                al_truthy(&(xaf_thread_bad_head_p(hn))) ||
                al_truthy(&(xaf_is_user_mac_p(hn, bound))) ||
                al_truthy(&(xaf_has_kw_arg_p(tail(items)))) ||
                al_truthy(&(xaf_item_has_cmts_p(hd_it)))) {
                (init_it, steps)
            } else {
                let (mid, last_it) = xaf_split_last_loop(tail(items), None);
                let last_nd = xaf_item_node(last_it);
                let ok_sym = if al_truthy(&(xaf_is_sym_node(last_nd))) {
                    (
                        (!(al_eq(bound.get(al_at(last_nd, 2)), sym("uniq")))) &&
                        (
                            (!(al_truthy(&(xaf_items_mention_sym(mid, al_at(last_nd, 2)))))) &&
                            (!(al_truthy(&(xaf_items_have_user_mac_call_p(mid, bound)))))
                        )
                    )
                } else {
                    None
                };
                let nest_leaf = if (al_truthy(&(allow_nested)) &&
                        al_eq(al_at(last_nd, 0), sym("list")) &&
                        al_truthy(&(xaf_all_pure_atoms_p(mid)))) {
                    xaf_peel_leaf_safe_sym(last_nd, bound)
                } else {
                    None
                };
                let ok_nest = ((!nest_leaf.is_none()) && (!(al_truthy(&(xaf_items_mention_sym(mid, nest_leaf))))));
                if ((al_truthy(&(ok_sym)) || al_truthy(&(ok_nest))) &&
                    (!al_truthy(&(xaf_item_has_cmts_p(last_it)))) &&
                    (!al_truthy(&(xaf_items_have_cmts_p(mid))))) {
                    let init_cmts = xaf_strip_blank_triv(xaf_item_triv(init_it), None);
                    let st_nd = if mid.is_none() {
                        hd_nd
                    } else {
                        xaf_mk_list_node(cons(xaf_mk_item(None, hd_nd, ""), mid), None)
                    };
                    let st_it = xaf_mk_item(None, st_nd, xaf_item_eol(init_it));
                    let new_init = xaf_mk_item(init_cmts, last_nd, "");
                    xaf_maybe_peel_init(new_init, cons(st_it, steps), bound, allow_nested)
                } else {
                    (init_it, steps)
                }
            }
        }
    }
}

/// Match body against last-var: either a normal call (fn ... last-var) OR an existing (->> init s1 ...)
/// where init is last-var (or matches last-var) and last-var does not occur in s1...
pub fn xaf_match_thread_body(body_it: Val, last_var: Val, allow_unwrap: Val, bound: Val) -> Val {
    let bnd = xaf_item_node(body_it);
    if ((xaf_list_head_low(bnd) == "->>") &&
        pairp(tail(al_at(bnd, 1))) &&
        (!(al_truthy(&(xaf_item_has_cmts_p(head(al_at(bnd, 1)))))))) {
        let args = tail(al_at(bnd, 1));
        let init_it = head(args);
        let init_nd = xaf_item_node(init_it);
        let steps = tail(args);
        let blead = xaf_strip_blank_triv(xaf_item_triv(body_it), None);
        let beol = if (xaf_item_eol(body_it).len() > 0) {
            vec![cons(sym("cmt"), xaf_item_eol(body_it))]
        } else {
            None
        };
        let btr = xaf_append(xaf_strip_blank_triv(al_at(bnd, 2), None), beol);
        if al_truthy(&(xaf_items_mention_sym(steps, last_var))) {
            (None, None, None)
        } else if (al_truthy(&(xaf_is_sym_node(init_nd))) && (al_at(init_nd, 2) == last_var) && pairp(steps)) {
            let icmts = xaf_append(blead, xaf_item_extra_cmts(init_it));
            let steps2 = cons(xaf_prepend_triv_to_item(icmts, head(steps)), tail(steps));
            (true, steps2, btr)
        } else {
            let (ok, bpairs) = xaf_match_thread_step(init_nd, last_var, allow_unwrap, bound);
            if ok.is_none() {
                (None, None, None)
            } else {
                let ilead = xaf_append(blead, xaf_strip_blank_triv(xaf_item_triv(init_it), None));
                let psteps = xaf_pairs_to_step_items(bpairs, ilead, xaf_item_eol(init_it), true, None);
                (true, xaf_append(psteps, steps), btr)
            }
        }
    } else {
        let (ok, bpairs) = xaf_match_thread_step(bnd, last_var, allow_unwrap, bound);
        if ok.is_none() {
            (None, None, None)
        } else {
            let blead = xaf_strip_blank_triv(xaf_item_triv(body_it), None);
            let first_steps = xaf_pairs_to_step_items(bpairs, blead, xaf_item_eol(body_it), true, None);
            (true, first_steps, None)
        }
    }
}

/// Try turning suffix of (let* bnds-it body-it) into (->> ...)
/// Requires >= 2 chained bindings (i.e. >= 3 expressions) so trivial 1-let stays readable.
pub fn xaf_try_thread_letstar(hd_it: Val, bnds_it: Val, body_it: Val, trail: Val, bound: Val) -> Val {
    if bound.contains_key("->>") {
        (None, None)
    } else {
        let bnds_nd = xaf_item_node(bnds_it);
        let bitems = al_at(bnds_nd, 1);
        let allow_unwrap = bound.get("__xaf_uq_file__").is_none();
        if (bitems.is_none() || tail(bitems).is_none()) {
            (None, None)
        } else {
            let rbitems = reverse(bitems);
            let last_bnd = xaf_item_node(head(rbitems));
            let last_var = xaf_bnd_plain_sym(last_bnd);
            if last_var.is_none() {
                (None, None)
            } else {
                let (ok, first_steps0, btrail) = xaf_match_thread_body(body_it, last_var, allow_unwrap, bound);
                if ok.is_none() {
                    (None, None)
                } else {
                    let b_after = xaf_append(xaf_strip_blank_triv(al_at(bnds_nd, 2), None), if (xaf_item_eol(bnds_it).len() > 0) {
                        vec![cons(sym("cmt"), xaf_item_eol(bnds_it))]
                    } else {
                        None
                    });
                    let first_steps = if (pairp(first_steps0) && (!b_after.is_none())) {
                        cons(xaf_prepend_triv_to_item(b_after, head(first_steps0)), tail(first_steps0))
                    } else {
                        first_steps0
                    };
                    let (rem_rb, init_it, steps, absorbed) = xaf_thread_suffix_loop(rbitems, last_var, first_steps, 0, allow_unwrap, bound);
                    if (absorbed < 2) {
                        (None, None)
                    } else {
                        let hd_cmts = xaf_append(xaf_item_extra_cmts(hd_it), xaf_strip_blank_triv(xaf_item_triv(bnds_it), None));
                        let pfx = reverse(rem_rb);
                        let init_bound = xaf_bind_let_bnds_map(pfx, bound);
                        if (init_bound.contains_key("->>") ||
                            ((!pfx.is_none()) && (!tail(pfx).is_none()) && bound.contains_key("let*"))) {
                            (None, None)
                        } else {
                            let (init2, steps2) = xaf_maybe_peel_init(init_it, steps, init_bound, allow_unwrap);
                            let init3 = if (pfx.is_none() && (!hd_cmts.is_none())) {
                                xaf_prepend_triv_to_item(hd_cmts, init2)
                            } else {
                                init2
                            };
                            let th_nd = xaf_mk_list_node(cons(xaf_mk_sym_item("->>"), cons(init3, steps2)), xaf_append(btrail, trail));
                            if pfx.is_none() {
                                (true, th_nd)
                            } else {
                                let hd_sym = (if tail(pfx).is_none() { "let" } else { "let*" });
                                let pfx2 = if hd_cmts.is_none() {
                                    pfx
                                } else {
                                    cons(xaf_prepend_triv_to_item(hd_cmts, head(pfx)), tail(pfx))
                                };
                                (true, xaf_mk_list_node(vec![
                                    xaf_mk_sym_item(hd_sym),
                                    xaf_mk_item(None, xaf_mk_list_node(pfx2, None), ""),
                                    xaf_mk_item(None, th_nd, "")
                                ], None))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Transform A: Flatten nested (let ...) / (let* ...) into a single (let* ...)
/// Preserves every comment in exact source order!
pub fn xaf_flatten_let_loop(cur_nd: Val, acc_bnds: Val, acc_trail: Val, any_merged: Val, bound: Val) -> Val {
    let items = al_at(cur_nd, 1);
    let body = tail(tail(items));
    if (any_merged.is_none() &&
        (body.is_none() ||
            (!tail(body).is_none()) ||
            al_truthy(&({
                let b0_hn = xaf_list_head_low(xaf_item_node(head(body)));
                (!((b0_hn == "let") || (b0_hn == "let*")))
            })))) {
        (None, cur_nd)
    } else {
        let hd_it = head(items);
        let hn = xaf_sym_low(xaf_item_node(hd_it));
        let bnds_it = head(tail(items));
        let bnds_nd = xaf_item_node(bnds_it);
        let cur_trail = xaf_strip_blank_triv(al_at(cur_nd, 2), None);
        if ((!(al_eq(al_at(bnds_nd, 0), sym("list")))) ||
            body.is_none() ||
            (!(al_truthy(&(xaf_all_bnds_valid_p(al_at(bnds_nd, 1))))))) {
            (None, cur_nd)
        } else {
            let bitems = al_at(bnds_nd, 1);
            let is_let = (hn == "let");
            let seq_ok = (if al_truthy(&(is_let)) { xaf_par_let_seq_safe_p(bitems, bound) } else { true });
            if (any_merged.is_none() && (!al_truthy(&(seq_ok)))) {
                (None, cur_nd)
            } else {
                let pre_bnds = xaf_append(xaf_item_extra_cmts(hd_it), xaf_strip_blank_triv(xaf_item_triv(bnds_it), None));
                let bitems2 = if (pairp(bitems) && (!pre_bnds.is_none())) {
                    cons(xaf_prepend_triv_to_item(pre_bnds, head(bitems)), tail(bitems))
                } else {
                    bitems
                };
                let nacc = xaf_append(acc_bnds, bitems2);
                let after_bnds0 = xaf_append((if bitems.is_none() { pre_bnds } else { None }), xaf_strip_blank_triv(al_at(bnds_nd, 2), None));
                let after_bnds = if (xaf_item_eol(bnds_it).len() > 0) {
                    xaf_append(after_bnds0, vec![cons(sym("cmt"), xaf_item_eol(bnds_it))])
                } else {
                    after_bnds0
                };
                let ntrail = xaf_append(cur_trail, acc_trail);
                if tail(body).is_none() {
                    let b0_it = head(body);
                    let b0_nd = xaf_item_node(b0_it);
                    let b0_hn = xaf_list_head_low(b0_nd);
                    if (((b0_hn == "let") || (b0_hn == "let*")) &&
                        (xaf_list_len(al_at(b0_nd, 1)) >= 3) &&
                        al_truthy(&({
                            let ib = xaf_item_node(head(tail(al_at(b0_nd, 1))));
                            if al_eq(al_at(ib, 0), sym("list")) {
                                if al_truthy(&(xaf_all_bnds_valid_p(al_at(ib, 1)))) {
                                    (if (b0_hn == "let*") { true } else { xaf_par_let_seq_safe_p(al_at(ib, 1), bound) })
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        }))) {
                        let b0_lead = xaf_append(after_bnds, xaf_strip_blank_triv(xaf_item_triv(b0_it), None));
                        let b0_eol = if (xaf_item_eol(b0_it).len() > 0) {
                            vec![cons(sym("cmt"), xaf_item_eol(b0_it))]
                        } else {
                            None
                        };
                        let iitems = al_at(b0_nd, 1);
                        let ihd_it = xaf_prepend_triv_to_item(b0_lead, head(iitems));
                        let next_nd = xaf_mk_list_node(cons(ihd_it, tail(iitems)), al_at(b0_nd, 2));
                        xaf_flatten_let_loop(next_nd, nacc, xaf_append(b0_eol, ntrail), true, bound)
                    } else if al_truthy(&(any_merged)) {
                        let body2 = if after_bnds.is_none() {
                            body
                        } else {
                            cons(xaf_prepend_triv_to_item(after_bnds, head(body)), tail(body))
                        };
                        (true, xaf_mk_list_node(cons(xaf_mk_sym_item("let*"), cons(xaf_mk_item(None, xaf_mk_list_node(nacc, None), ""), body2)), ntrail))
                    } else {
                        (None, cur_nd)
                    }
                } else if al_truthy(&(any_merged)) {
                    let body2 = if after_bnds.is_none() {
                        body
                    } else {
                        cons(xaf_prepend_triv_to_item(after_bnds, head(body)), tail(body))
                    };
                    (true, xaf_mk_list_node(cons(xaf_mk_sym_item("let*"), cons(xaf_mk_item(None, xaf_mk_list_node(nacc, None), ""), body2)), ntrail))
                } else {
                    (None, cur_nd)
                }
            }
        }
    }
}

/// Transform C: Nested else-if chains -> (cond ...)
/// Reject `t`/`else`/`otherwise` as `if` tests when building `cond` so default clauses aren't misread.
pub fn xaf_cond_test_safe_p(tst_nd: Val) -> Val {
    let low = xaf_sym_low(tst_nd);
    (!((low == "t") || (low == "else") || (low == "otherwise")))
}

/// Flatten a right-nested chain of 3-arg `if` forms (and trailing `cond`) into `cond` clauses while preserving comments.
pub fn xaf_collect_elseif_loop(cur_nd: Val, acc_cls: Val, acc_trail: Val) -> Val {
    let hn = xaf_list_head_low(cur_nd);
    if ((hn == "if") && (xaf_list_len(al_at(cur_nd, 1)) == 4)) {
        let items = al_at(cur_nd, 1);
        let hd_it = head(items);
        let tst_it = head(tail(items));
        let thn_it = nth(2, items);
        let els_it = nth(3, items);
        if (!al_truthy(&(xaf_cond_test_safe_p(xaf_item_node(tst_it))))) {
            (reverse(acc_cls), xaf_mk_item(None, cur_nd, ""), acc_trail)
        } else {
            let cl_lead = xaf_append(xaf_item_extra_cmts(hd_it), xaf_strip_blank_triv(xaf_item_triv(tst_it), None));
            let cl_nd = xaf_mk_list_node(vec![xaf_mk_item(None, xaf_item_node(tst_it), xaf_item_eol(tst_it)), thn_it], None);
            let cl_it = xaf_mk_item(cl_lead, cl_nd, "");
            let els_cmts = xaf_strip_blank_triv(xaf_item_triv(els_it), None);
            let els_eol = if (xaf_item_eol(els_it).len() > 0) {
                vec![cons(sym("cmt"), xaf_item_eol(els_it))]
            } else {
                None
            };
            let els_nd = xaf_item_node(els_it);
            let cur_tr = xaf_strip_blank_triv(al_at(cur_nd, 2), None);
            let ntrail = xaf_append(cur_tr, acc_trail);
            if ((xaf_list_head_low(els_nd) == "if") &&
                (xaf_list_len(al_at(els_nd, 1)) == 4) &&
                al_truthy(&(xaf_cond_test_safe_p(xaf_item_node(head(tail(al_at(els_nd, 1)))))))) {
                let eitems = al_at(els_nd, 1);
                let ehd = xaf_prepend_triv_to_item(els_cmts, head(eitems));
                let nxt = xaf_mk_list_node(cons(ehd, tail(eitems)), al_at(els_nd, 2));
                xaf_collect_elseif_loop(nxt, cons(cl_it, acc_cls), xaf_append(els_eol, ntrail))
            } else if ((xaf_list_head_low(els_nd) == "cond") && pairp(tail(al_at(els_nd, 1)))) {
                let icls = tail(al_at(els_nd, 1));
                let ihd_cmts = xaf_append(els_cmts, xaf_item_extra_cmts(head(al_at(els_nd, 1))));
                let icls2 = if ihd_cmts.is_none() {
                    icls
                } else {
                    cons(xaf_prepend_triv_to_item(ihd_cmts, head(icls)), tail(icls))
                };
                let all_cls = xaf_append(reverse(cons(cl_it, acc_cls)), icls2);
                let inner_tr = xaf_strip_blank_triv(al_at(els_nd, 2), None);
                (all_cls, None, xaf_append(inner_tr, xaf_append(els_eol, ntrail)))
            } else {
                (reverse(cons(cl_it, acc_cls)), els_it, ntrail)
            }
        }
    } else {
        (reverse(acc_cls), xaf_mk_item(None, cur_nd, ""), acc_trail)
    }
}

/// Transform C: rewrite nested else-if chains into `(cond ...)` when `t` and `cond` are unshadowed.
pub fn xaf_try_elseif_to_cond(nd: Val, bound: Val) -> Val {
    if (bound.contains_key("t") || bound.contains_key("cond")) {
        (None, nd)
    } else {
        let items = al_at(nd, 1);
        if (!(xaf_list_len(items) == 4)) {
            (None, nd)
        } else {
            let els_nd = xaf_item_node(nth(3, items));
            let ehn = xaf_list_head_low(els_nd);
            if (((ehn == "if") && (xaf_list_len(al_at(els_nd, 1)) == 4)) ||
                ((ehn == "cond") && pairp(tail(al_at(els_nd, 1))))) {
                let (cls, last_els, trail) = xaf_collect_elseif_loop(nd, None, None);
                if (cls.is_none() || ((!last_els.is_none()) && tail(cls).is_none())) {
                    (None, nd)
                } else {
                    let all_cls = if last_els.is_none() {
                        cls
                    } else {
                        {
                            let t_cl = xaf_mk_item(xaf_strip_blank_triv(xaf_item_triv(last_els), None), xaf_mk_list_node(vec![xaf_mk_sym_item("t"), xaf_mk_item(None, xaf_item_node(last_els), xaf_item_eol(last_els))], None), "");
                            xaf_append(cls, vec![t_cl])
                        }
                    };
                    (true, xaf_mk_list_node(cons(xaf_mk_sym_item("cond"), all_cls), trail))
                }
            } else {
                (None, nd)
            }
        }
    }
}

/// Transform D: (if c1 (if c2 body alt) alt) -> (if (and c1 c2) body alt)
/// Check that an existing `(and ...)` test has no inner wrapper comments blocking argument splicing.
pub fn xaf_and_splice_ok_p(nd: Val) -> Val {
    if ((xaf_list_head_low(nd) == "and") && pairp(tail(al_at(nd, 1)))) {
        (
            (!(al_truthy(&(xaf_item_has_cmts_p(head(al_at(nd, 1))))))) &&
            (xaf_strip_blank_triv(al_at(nd, 2), None)).is_none()
        )
    } else {
        true
    }
}

/// Extract the operand list of an `(and ...)` node, or wrap a non-`and` test as a singleton list.
pub fn xaf_and_parts(nd: Val) -> Val {
    if ((xaf_list_head_low(nd) == "and") && pairp(tail(al_at(nd, 1)))) {
        tail(al_at(nd, 1))
    } else {
        vec![xaf_mk_item(None, nd, "")]
    }
}

/// Transform D: collapse `(if c1 (if c2 body alt) alt)` with identical pure-literal `alt` into `(if (and c1 c2) body alt)`.
pub fn xaf_try_then_guard(nd: Val, bound: Val) -> Val {
    if bound.contains_key("and") {
        (None, nd)
    } else {
        let items = al_at(nd, 1);
        if (!(xaf_list_len(items) == 4)) {
            (None, nd)
        } else {
            let hd1_it = head(items);
            let tst1_it = head(tail(items));
            let thn1_it = nth(2, items);
            let els1_it = nth(3, items);
            let thn1_nd = xaf_item_node(thn1_it);
            let els1_nd = xaf_item_node(els1_it);
            if ((xaf_list_head_low(thn1_nd) == "if") &&
                (xaf_list_len(al_at(thn1_nd, 1)) == 4) &&
                al_truthy(&(xaf_pure_literal_p(els1_nd))) &&
                al_truthy(&(xaf_node_struct_eq(els1_nd, xaf_item_node(nth(3, al_at(thn1_nd, 1))))))) {
                let titems = al_at(thn1_nd, 1);
                let hd2_it = head(titems);
                let tst2_it = head(tail(titems));
                let body_it = nth(2, titems);
                let els2_it = nth(3, titems);
                if (al_truthy(&(xaf_item_has_cmts_p(hd1_it))) ||
                    al_truthy(&(xaf_item_has_cmts_p(hd2_it))) ||
                    (xaf_item_eol(tst1_it).len() > 0) ||
                    (xaf_item_eol(tst2_it).len() > 0) ||
                    (xaf_item_eol(thn1_it).len() > 0) ||
                    al_truthy(&(xaf_item_has_cmts_p(els2_it))) ||
                    (!(xaf_strip_blank_triv(al_at(thn1_nd, 2), None)).is_none()) ||
                    (!al_truthy(&(xaf_and_splice_ok_p(xaf_item_node(tst1_it))))) ||
                    (!al_truthy(&(xaf_and_splice_ok_p(xaf_item_node(tst2_it)))))) {
                    (None, nd)
                } else {
                    let p1 = xaf_and_parts(xaf_item_node(tst1_it));
                    let p2 = xaf_and_parts(xaf_item_node(tst2_it));
                    let and_nd = xaf_mk_list_node(cons(xaf_mk_sym_item("and"), xaf_append(p1, p2)), None);
                    let cmts = xaf_append(xaf_strip_blank_triv(xaf_item_triv(tst1_it), None), xaf_append(xaf_strip_blank_triv(xaf_item_triv(thn1_it), None), xaf_strip_blank_triv(xaf_item_triv(tst2_it), None)));
                    (true, xaf_mk_list_node(vec![xaf_mk_sym_item("if"), xaf_mk_item(cmts, and_nd, ""), body_it, els1_it], al_at(nd, 2)))
                }
            } else {
                (None, nd)
            }
        }
    }
}

/// Exact match with lib/macros.aln valid-binder-p on lowercased symbol name.
pub fn xaf_valid_macro_binder_p(low: Val) -> Val {
    if low.is_none() {
        None
    } else {
        let n = low.len();
        if (n == 0) {
            None
        } else if (low == "nil") {
            None
        } else if (low == "|nil") {
            None
        } else if (low == "|") {
            None
        } else if (low == "t") {
            None
        } else if (al_at(low, 0) == 58) {
            None
        } else if (al_at(low, 0) == 33) {
            None
        } else if (low == "&rest") {
            None
        } else if (low == "quote") {
            None
        } else if (low == "quasiquote") {
            None
        } else if (low == "unquote") {
            None
        } else if (low == "unquote-splicing") {
            None
        } else if ((n >= 5) &&
            ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")) {
            None
        } else if ((n >= 6) &&
            ((&low[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")) {
            None
        } else if ((n >= 7) &&
            ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")) {
            None
        } else if (bytes_find_byte(low, 0, 47) >= 0) {
            None
        } else {
            true
        }
    }
}

/// Check whether a lowercased symbol ends with `#` (auto-gensym suffix syntax).
pub fn xaf_has_trailing_hash_p(low: Val) -> Val {
    if low.is_none() {
        None
    } else {
        let n = low.len();
        ((n >= 2) && (al_at(low, al_wrap((n - 1))) == 35))
    }
}

/// Test whether a CST node is a symbol ending with `#`.
pub fn xaf_has_trailing_hash_node_p(nd: Val) -> Val {
    (if al_truthy(&(xaf_is_sym_node(nd))) { xaf_has_trailing_hash_p(al_at(nd, 2)) } else { None })
}

/// Identify valid auto-gensym names (`foo#`, excluding keywords, caps, and qualified paths).
pub fn xaf_is_gs_sym_p(low: Val) -> Val {
    if low.is_none() {
        None
    } else {
        let n = low.len();
        (
            (n >= 2) &&
            (
                (al_at(low, al_wrap((n - 1))) == 35) &&
                ((!(al_at(low, 0) == 58)) && ((!(al_at(low, 0) == 33)) && (bytes_find_byte(low, 0, 47) < 0)))
            )
        )
    }
}

/// Test whether a CST node is a valid auto-gensym symbol.
pub fn xaf_is_gs_node_p(nd: Val) -> Val {
    (if al_truthy(&(xaf_is_sym_node(nd))) { xaf_is_gs_sym_p(al_at(nd, 2)) } else { None })
}

/// Extract the parameter name from either a plain symbol or a typed `(name Type)` parameter.
pub fn xaf_param_lhs_sym(nd: Val) -> Val {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        al_at(nd, 2)
    } else if (al_eq(al_at(nd, 0), sym("list")) &&
        pairp(al_at(nd, 1)) &&
        al_truthy(&(xaf_is_sym_node(xaf_item_node(head(al_at(nd, 1))))))) {
        al_at(xaf_item_node(head(al_at(nd, 1))), 2)
    } else {
        None
    }
}

/// Unwrap the template body of either `` `form `` or `(quasiquote form)`.
pub fn xaf_qq_inner(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if (al_eq(k, sym("quote")) && (al_at(nd, 1) == "`")) {
        xaf_item_node(al_at(nd, 2))
    } else if (al_eq(k, sym("list")) &&
        (xaf_list_len(al_at(nd, 1)) == 2) &&
        (xaf_list_head_low(nd) == "quasiquote")) {
        xaf_item_node(head(tail(al_at(nd, 1))))
    } else {
        None
    }
}

/// Unwrap the expression inside either `,expr` or `(unquote expr)`.
pub fn xaf_unq_inner(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if (al_eq(k, sym("quote")) && (al_at(nd, 1) == ",")) {
        xaf_item_node(al_at(nd, 2))
    } else if (al_eq(k, sym("list")) &&
        (xaf_list_len(al_at(nd, 1)) == 2) &&
        (xaf_list_head_low(nd) == "unquote")) {
        xaf_item_node(head(tail(al_at(nd, 1))))
    } else {
        None
    }
}

/// Detect unquote-splicing forms (`,@x` or `(unquote-splicing x)`), which Tier 2 templates forbid.
pub fn xaf_is_unq_splice_p(nd: Val) -> Val {
    let k = al_at(nd, 0);
    (
        (al_eq(k, sym("quote")) && (al_at(nd, 1) == ",@")) ||
        (al_eq(k, sym("list")) && (xaf_list_head_low(nd) == "unquote-splicing"))
    )
}

/// Detect nested quasiquote forms, which Tier 2 template validation rejects.
pub fn xaf_is_any_qq_p(nd: Val) -> Val {
    let k = al_at(nd, 0);
    (
        (al_eq(k, sym("quote")) && (al_at(nd, 1) == "`")) ||
        (al_eq(k, sym("list")) && (xaf_list_head_low(nd) == "quasiquote"))
    )
}

/// Sum AST node counts across a list of CST items for shrinkage gating.
pub fn xaf_ast_node_count_items(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        xaf_ast_node_count_items(tail(items), al_wrap((acc + xaf_ast_node_count(xaf_item_node(head(items))))))
    }
}

/// Count total CST nodes in a subtree to ensure macro folds strictly reduce AST size.
pub fn xaf_ast_node_count(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        1
    } else if al_eq(k, sym("quote")) {
        al_wrap((1 + xaf_ast_node_count(xaf_item_node(al_at(nd, 2)))))
    } else if (al_eq(k, sym("list")) || al_eq(k, sym("vec"))) {
        xaf_ast_node_count_items(al_at(nd, 1), 1)
    } else if al_eq(k, sym("dot")) {
        al_wrap((xaf_ast_node_count_items(al_at(nd, 1), 1) + xaf_ast_node_count(xaf_item_node(al_at(nd, 2)))))
    } else {
        1
    }
}

/// Accumulate comment strings from a trivia list in source order.
pub fn xaf_cst_cmts_append_triv(triv: Val, acc: Val) -> Val {
    if triv.is_none() {
        acc
    } else {
        let t0 = head(triv);
        xaf_cst_cmts_append_triv(tail(triv), (if al_eq(head(t0), sym("cmt")) { cons(tail(t0), acc) } else { acc }))
    }
}

/// Collect all comments attached to a CST item (leading trivia, inner node, and EOL).
pub fn xaf_cst_item_cmts(it: Val, acc: Val) -> Val {
    let a1 = xaf_cst_cmts_append_triv(xaf_item_triv(it), acc);
    let a2 = xaf_cst_node_cmts_acc(xaf_item_node(it), a1);
    let eol = xaf_item_eol(it);
    if (eol.len() > 0) {
        cons(eol, a2)
    } else {
        a2
    }
}

/// Collect all comments across a sequence of CST items in source order.
pub fn xaf_cst_items_cmts(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        xaf_cst_items_cmts(tail(items), xaf_cst_item_cmts(head(items), acc))
    }
}

/// Recursively collect every comment inside a CST node to verify lossless preservation.
pub fn xaf_cst_node_cmts_acc(nd: Val, acc: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        acc
    } else if al_eq(k, sym("quote")) {
        xaf_cst_item_cmts(al_at(nd, 2), acc)
    } else if (al_eq(k, sym("list")) || al_eq(k, sym("vec"))) {
        xaf_cst_cmts_append_triv(al_at(nd, 2), xaf_cst_items_cmts(al_at(nd, 1), acc))
    } else if al_eq(k, sym("dot")) {
        xaf_cst_cmts_append_triv(al_at(nd, 3), xaf_cst_item_cmts(al_at(nd, 2), xaf_cst_items_cmts(al_at(nd, 1), acc)))
    } else {
        acc
    }
}

/// Fast-path check for whether a trivia list holds any `'cmt` entry so macro folding can skip comment-diffing when none exist.
pub fn xaf_triv_has_cmt_p(triv: Val) -> Val {
    if triv.is_none() {
        None
    } else if al_eq(head(head(triv)), sym("cmt")) {
        true
    } else {
        xaf_triv_has_cmt_p(tail(triv))
    }
}

/// Check whether a CST item carries leading, end-of-line, or nested comments so lossless folding can short-circuit on comment-free nodes.
pub fn xaf_cst_item_has_cmts_p(it: Val) -> Val {
    al_or(
        xaf_triv_has_cmt_p(xaf_item_triv(it)),
        || (if (xaf_item_eol(it).len() > 0) { true } else { xaf_cst_has_cmts_p(xaf_item_node(it)) })
    )
}

/// Return true on the first CST item in a list that contains any comment.
pub fn xaf_cst_items_has_cmts_p(items: Val) -> Val {
    if items.is_none() {
        None
    } else if al_truthy(&(xaf_cst_item_has_cmts_p(head(items)))) {
        true
    } else {
        xaf_cst_items_has_cmts_p(tail(items))
    }
}

/// Recursively detect whether any comment lives inside a CST node (quotes, lists, vectors, and dotted pairs).
pub fn xaf_cst_has_cmts_p(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        None
    } else if al_eq(k, sym("quote")) {
        xaf_cst_item_has_cmts_p(al_at(nd, 2))
    } else if (al_eq(k, sym("list")) || al_eq(k, sym("vec"))) {
        al_or(xaf_triv_has_cmt_p(al_at(nd, 2)), || xaf_cst_items_has_cmts_p(al_at(nd, 1)))
    } else if al_eq(k, sym("dot")) {
        al_or(
            xaf_triv_has_cmt_p(al_at(nd, 3)),
            || al_or(xaf_cst_item_has_cmts_p(al_at(nd, 2)), || xaf_cst_items_has_cmts_p(al_at(nd, 1)))
        )
    } else {
        None
    }
}

/// Return the ordered list of all comment strings inside a CST node for equality checking.
pub fn xaf_cst_node_cmts(nd: Val) -> Val {
    reverse(xaf_cst_node_cmts_acc(nd, None))
}

/// Check whether a trait method declaration or an impl member definition in this file binds a name.
/// This set only ever blocks a fold (a call to such a name resolves to the method, not to a macro);
/// it is deliberately separate from `topdefs`, which `xaf-tmpl-sym-mod-unsafe-p` also reads to permit folds.
// local
fn xaf_tim_shadowed_p(sym_2: Val, bound: Val) -> Val {
    if (sym_2.is_none() || bound.is_none()) {
        None
    } else {
        let m = bound.get("__xaf_tim_defs__");
        ((!m.is_none()) && (!m.get(sym_2).is_none()))
    }
}

/// Verify a core operator or target macro name is not shadowed by locals, top-level defs, or macros.
pub fn xaf_core_unshadowed_p(sym_2: Val, bound: Val, fctx: Val) -> Val {
    let topdefs = al_at(fctx, 2);
    let mcnts = al_at(fctx, 3);
    (
        bound.get(sym_2).is_none() &&
        (
            topdefs.get(sym_2).is_none() &&
            (
                mcnts.get(sym_2).is_none() &&
                (
                    (!(al_truthy(&(xaf_tim_shadowed_p(sym_2, bound))))) &&
                    (!(al_truthy(&(xaf_has_mac_p(sym_2, bound)))))
                )
            )
        )
    )
}

/// Whitelist side-effect-free pure operations safe to duplicate when collapsing repeated macro parameters.
pub fn xaf_pure_op_p(hn: Val) -> Val {
    (
        (hn == "+") ||
        (
            (hn == "-") ||
            (
                (hn == "*") ||
                (
                    (hn == "fx+") ||
                    (
                        (hn == "fx-") ||
                        (
                            (hn == "fx*") ||
                            (
                                (hn == "f64+") ||
                                (
                                    (hn == "f64-") ||
                                    (
                                        (hn == "f64*") ||
                                        (
                                            (hn == "bitand") ||
                                            (
                                                (hn == "bitor") ||
                                                (
                                                    (hn == "bitxor") ||
                                                    (
                                                        (hn == "shl") ||
                                                        (
                                                            (hn == "shr") ||
                                                            (
                                                                (hn == "fxand") ||
                                                                (
                                                                    (hn == "fxor") ||
                                                                    (
                                                                        (hn == "fxxor") ||
                                                                        (
                                                                            (hn == "fxshl") ||
                                                                            (
                                                                                (hn == "fxshr") ||
                                                                                (
                                                                                    (hn == "=") ||
                                                                                    (
                                                                                        (hn == "<") ||
                                                                                        (
                                                                                            (hn == ">") ||
                                                                                            (
                                                                                                (hn == "<=") ||
                                                                                                (
                                                                                                    (hn == ">=") ||
                                                                                                    (
                                                                                                        (hn == "fx=") ||
                                                                                                        (
                                                                                                            (hn == "fx<") ||
                                                                                                            (
                                                                                                                (hn == "fx>") ||
                                                                                                                (
                                                                                                                    (hn == "fx<=") ||
                                                                                                                    (
                                                                                                                        (hn == "fx>=") ||
                                                                                                                        (
                                                                                                                            (hn == "f64=") ||
                                                                                                                            (
                                                                                                                                (hn == "f64<") ||
                                                                                                                                (
                                                                                                                                    (hn == "f64>") ||
                                                                                                                                    (
                                                                                                                                        (hn == "f64<=") ||
                                                                                                                                        (
                                                                                                                                            (hn == "f64>=") ||
                                                                                                                                            (
                                                                                                                                                (hn == "eq") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "equal") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "null") ||
                                                                                                                                                        (
                                                                                                                                                            (hn == "not") ||
                                                                                                                                                            (
                                                                                                                                                                (hn == "pairp") ||
                                                                                                                                                                (
                                                                                                                                                                    (hn == "symbolp") ||
                                                                                                                                                                    (
                                                                                                                                                                        (hn == "stringp") ||
                                                                                                                                                                        (
                                                                                                                                                                            (hn == "numberp") ||
                                                                                                                                                                            (
                                                                                                                                                                                (hn == "vecp") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (hn == "mapp") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (hn == "cons") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (hn == "list") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (hn == "vec") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (hn == "len") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (hn == "cat") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (hn == "str") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (hn == "string-downcase") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (hn == "string-upcase") ||
                                                                                                                                                                                                                    ((hn == "reverse") || ((hn == "append") || ((hn == "and") || ((hn == "or") || (hn == "if")))))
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

/// Identify built-in core symbols and keywords that remain safe even in scopes with opaque imports.
pub fn xaf_is_core_sym_p(s: Val) -> Val {
    if (s == "t") {
        true
    } else {
        if (s == "nil") {
            true
        } else {
            if (s == "else") {
                true
            } else {
                if (s == "otherwise") {
                    true
                } else {
                    if (s == "_") {
                        true
                    } else {
                        if ((s.len() > 0) && (al_at(s, 0) == 58)) {
                            true
                        } else {
                            al_or(
                                xaf_thread_bad_head_p(s),
                                || al_or(
                                    xaf_is_core_fn_p(s),
                                    || al_or(
                                        xaf_pure_op_p(s),
                                        || (
                                            (s == "f64/") ||
                                            (
                                                (s == "bytes-concat") ||
                                                (
                                                    (s == "bytes-find-byte") ||
                                                    (
                                                        (s == "string-find") ||
                                                        (
                                                            (s == "char-code-at") ||
                                                            (
                                                                (s == "read-file") ||
                                                                (
                                                                    (s == "write-file") ||
                                                                    (
                                                                        (s == "map-keys") ||
                                                                        (
                                                                            (s == "map-len") ||
                                                                            (
                                                                                (s == "map-get") ||
                                                                                (
                                                                                    (s == "map-has") ||
                                                                                    (
                                                                                        (s == "map-put") ||
                                                                                        (
                                                                                            (s == "map-del") ||
                                                                                            (
                                                                                                (s == "make-map") ||
                                                                                                (
                                                                                                    (s == "vec-len") ||
                                                                                                    (
                                                                                                        (s == "vec-ref") ||
                                                                                                        (
                                                                                                            (s == "pvecp") ||
                                                                                                            (
                                                                                                                (s == "pvec-empty") ||
                                                                                                                (
                                                                                                                    (s == "pvec-len") ||
                                                                                                                    (
                                                                                                                        (s == "pvec-ref") ||
                                                                                                                        (
                                                                                                                            (s == "pvec-set") ||
                                                                                                                            (
                                                                                                                                (s == "pvec-push") ||
                                                                                                                                (
                                                                                                                                    (s == "i64") ||
                                                                                                                                    (
                                                                                                                                        (s == "f64") ||
                                                                                                                                        (
                                                                                                                                            (s == "num") ||
                                                                                                                                            (
                                                                                                                                                (s == "number") ||
                                                                                                                                                (
                                                                                                                                                    (s == "bool") ||
                                                                                                                                                    (
                                                                                                                                                        (s == "any") ||
                                                                                                                                                        (
                                                                                                                                                            (s == "pvec") ||
                                                                                                                                                            (
                                                                                                                                                                (s == "f64-vec") ||
                                                                                                                                                                ((s == "i64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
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
                    }
                }
            }
        }
    }
}

/// Reject template symbols that module qualification or opaque imports could rebind at expansion time.
pub fn xaf_tmpl_sym_mod_unsafe_p(sym_2: Val, fctx: Val) -> Val {
    if (fctx.is_none() || sym_2.is_none()) {
        None
    } else {
        let sl = xaf_find_last_slash(sym_2, al_wrap((sym_2.len() - 1)));
        if ((sl > 0) && (!(sym_2 == "/")) && (!(sym_2 == "fx/")) && (!(sym_2 == "f64/"))) {
            (al_at(fctx, 6)).contains_key((&sym_2[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            let mod_locals = al_at(fctx, 4);
            let imp_syms = al_at(fctx, 5);
            let has_opaque = al_at(fctx, 7);
            let file_topdefs = al_at(fctx, 8);
            if ((!mod_locals.is_none()) && mod_locals.contains_key(sym_2)) {
                true
            } else {
                if imp_syms.contains_key(sym_2) {
                    true
                } else {
                    if al_truthy(&(has_opaque)) {
                        ((!al_truthy(&(xaf_is_core_sym_p(sym_2)))) && (!file_topdefs.contains_key(sym_2)))
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Reject literal binders in templates or `when-let` that would shadow module-local or imported symbols.
pub fn xaf_binder_mod_unsafe_p(v: Val, fctx: Val) -> Val {
    if (fctx.is_none() || v.is_none()) {
        None
    } else {
        let mod_locals = al_at(fctx, 4);
        let imp_syms = al_at(fctx, 5);
        let has_opaque = al_at(fctx, 7);
        if al_truthy(&(has_opaque)) {
            has_opaque
        } else {
            (((!mod_locals.is_none()) && mod_locals.contains_key(v)) || imp_syms.contains_key(v))
        }
    }
}

/// Check that all sub-patterns in a list avoid module-unsafe binder shadowing.
pub fn xaf_pat_binders_mod_ok_items(items: Val, fctx: Val) -> Val {
    if items.is_none() {
        true
    } else if al_truthy(&(xaf_pat_binders_mod_ok_p(xaf_item_node(head(items)), fctx))) {
        xaf_pat_binders_mod_ok_items(tail(items), fctx)
    } else {
        None
    }
}

/// Verify a `match` pattern binds no symbol that collides with module-local or imported names.
pub fn xaf_pat_binders_mod_ok_p(pat_nd: Val, fctx: Val) -> Val {
    if fctx.is_none() {
        true
    } else {
        let k = al_at(pat_nd, 0);
        if al_eq(k, sym("atom")) {
            if al_truthy(&(xaf_is_sym_node(pat_nd))) {
                let low = al_at(pat_nd, 2);
                if ((low == "_") || (low == "nil") || (low == "t") || ((low.len() > 0) && (al_at(low, 0) == 58))) {
                    true
                } else {
                    (!(al_truthy(&(xaf_binder_mod_unsafe_p(low, fctx)))))
                }
            } else {
                true
            }
        } else if al_eq(k, sym("quote")) {
            true
        } else if al_eq(k, sym("vec")) {
            xaf_pat_binders_mod_ok_items(al_at(pat_nd, 1), fctx)
        } else if al_eq(k, sym("dot")) {
            if al_truthy(&(xaf_pat_binders_mod_ok_items(al_at(pat_nd, 1), fctx))) {
                xaf_pat_binders_mod_ok_p(xaf_item_node(al_at(pat_nd, 2)), fctx)
            } else {
                None
            }
        } else if al_eq(k, sym("list")) {
            let items = al_at(pat_nd, 1);
            if (items.is_none() || (xaf_sym_low(xaf_item_node(head(items))) == "quote")) {
                true
            } else {
                xaf_pat_binders_mod_ok_items(tail(items), fctx)
            }
        } else {
            true
        }
    }
}

/// Check that every argument item in a call is provably side-effect-free.
pub fn xaf_expr_pure_items_p(items: Val, bound: Val, fctx: Val) -> Val {
    if items.is_none() {
        true
    } else if al_truthy(&(xaf_expr_pure_p(xaf_item_node(head(items)), bound, fctx))) {
        xaf_expr_pure_items_p(tail(items), bound, fctx)
    } else {
        None
    }
}

/// Determine if an expression is provably pure so duplicating it across repeated macro parameters preserves semantics.
pub fn xaf_expr_pure_p(nd: Val, bound: Val, fctx: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        true
    } else if al_eq(k, sym("quote")) {
        (al_at(nd, 1) == "'")
    } else if al_eq(k, sym("vec")) {
        true
    } else if al_eq(k, sym("list")) {
        let items = al_at(nd, 1);
        if items.is_none() {
            None
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if hn.is_none() {
                None
            } else if (hn == "quote") {
                xaf_core_unshadowed_p("quote", bound, fctx)
            } else if (al_truthy(&(xaf_pure_op_p(hn))) &&
                al_truthy(&(xaf_core_unshadowed_p(hn, bound, fctx))) &&
                (!(al_truthy(&(xaf_is_user_mac_p(hn, bound)))))) {
                xaf_expr_pure_items_p(tail(items), bound, fctx)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Add all pattern-bound variables across a list of sub-patterns to the lexical bound map.
pub fn xaf_bind_pat_vars_items(items: Val, bound: Val) -> Val {
    if items.is_none() {
        bound
    } else {
        xaf_bind_pat_vars_items(tail(items), xaf_bind_pat_vars(xaf_item_node(head(items)), bound))
    }
}

/// Collect variables bound by a `match` pattern into the lexical scope map.
pub fn xaf_bind_pat_vars(pat_nd: Val, bound: Val) -> Val {
    let k = al_at(pat_nd, 0);
    if al_eq(k, sym("atom")) {
        if al_truthy(&(xaf_is_sym_node(pat_nd))) {
            let low = al_at(pat_nd, 2);
            if ((low == "_") || (low == "nil") || ((low.len() > 0) && (al_at(low, 0) == 58))) {
                bound
            } else {
                map_put(bound, low, true)
            }
        } else {
            bound
        }
    } else if al_eq(k, sym("quote")) {
        bound
    } else if al_eq(k, sym("vec")) {
        xaf_bind_pat_vars_items(al_at(pat_nd, 1), bound)
    } else if al_eq(k, sym("dot")) {
        xaf_bind_pat_vars(xaf_item_node(al_at(pat_nd, 2)), xaf_bind_pat_vars_items(al_at(pat_nd, 1), bound))
    } else if al_eq(k, sym("list")) {
        let items = al_at(pat_nd, 1);
        if items.is_none() {
            bound
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if (hn == "quote") {
                bound
            } else {
                xaf_bind_pat_vars_items(tail(items), bound)
            }
        }
    } else {
        bound
    }
}

/// Scope definition & macro harvesting for Tier 1 and Tier 2
/// Extract the type or field name from either a plain symbol or parameterized `(Name T...)` header.
pub fn xaf_type_hdr_name(nd: Val) -> Val {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        al_at(nd, 2)
    } else if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
        xaf_sym_low(xaf_item_node(head(al_at(nd, 1))))
    } else {
        None
    }
}

/// Resolve one generic header element to its type variable: bare `a` or constrained `(a Ord Show)`.
/// Returns nil for `!`-prefixed effect variables and anything that is not a type variable.
// local
fn xaf_tparam_name(pn: Val) -> Val {
    let snd = (if al_truthy(&(xaf_is_sym_node(pn))) { pn } else { (if (al_eq(al_at(pn, 0), sym("list")) && pairp(al_at(pn, 1))) { {
        let h = xaf_item_node(head(al_at(pn, 1)));
        if al_truthy(&(xaf_is_sym_node(h))) {
            h
        } else {
            None
        }
    } } else { None }) });
    if snd.is_none() {
        None
    } else {
        let s = al_at(snd, 2);
        if ((s.len() > 0) && (!(al_at(s, 0) == 33))) {
            s
        } else {
            None
        }
    }
}

/// Collect value type parameter names from a header list, skipping `!`-prefixed effect variables.
pub fn xaf_bind_tparams_map(pitems: Val, bmap: Val) -> Val {
    if pitems.is_none() {
        bmap
    } else {
        let nm = xaf_tparam_name(xaf_item_node(head(pitems)));
        if nm.is_none() {
            xaf_bind_tparams_map(tail(pitems), bmap)
        } else {
            xaf_bind_tparams_map(tail(pitems), map_put(bmap, nm, true))
        }
    }
}

/// Collect generic value type parameter names from a parameterized `def`/`struct`/`data` header (excluding `!e` effect vars).
pub fn xaf_type_hdr_tparams(nd: Val) -> Val {
    if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1)) && pairp(tail(al_at(nd, 1)))) {
        xaf_bind_tparams_map(tail(al_at(nd, 1)), HashMap::new())
    } else {
        HashMap::new()
    }
}

/// Recognize built-in, `!Type`, compound, or type-parameter annotations in struct field specs.
pub fn xaf_is_builtin_type_node_p(nd: Val, tparams: Val) -> Val {
    if al_eq(al_at(nd, 0), sym("list")) {
        true
    } else if al_truthy(&(xaf_is_sym_node(nd))) {
        let s = al_at(nd, 2);
        (
            tparams.contains_key(s) ||
            (
                ((s.len() > 1) && (al_at(s, 0) == 33)) ||
                (
                    (s == "int") ||
                    (
                        (s == "i64") ||
                        (
                            (s == "f64") ||
                            (
                                (s == "num") ||
                                (
                                    (s == "number") ||
                                    (
                                        (s == "str") ||
                                        (
                                            (s == "string") ||
                                            (
                                                (s == "bool") ||
                                                (
                                                    (s == "any") ||
                                                    (
                                                        (s == "list") ||
                                                        (
                                                            (s == "vec") ||
                                                            (
                                                                (s == "pvec") ||
                                                                (
                                                                    (s == "map") ||
                                                                    (
                                                                        (s == "pair") ||
                                                                        (
                                                                            (s == "tuple") ||
                                                                            (
                                                                                (s == "future") ||
                                                                                (
                                                                                    (s == "f64-vec") ||
                                                                                    (
                                                                                        (s == "i64-vec") ||
                                                                                        (
                                                                                            (s == "f32-vec") ||
                                                                                            (
                                                                                                (s == "i32-vec") ||
                                                                                                (
                                                                                                    (s == "u8-vec") ||
                                                                                                    (
                                                                                                        (s == "bytes") ||
                                                                                                        ((s == "chan") || ((s == "pid") || ((s == "symbol") || ((s == "sym") || (s == "fn")))))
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
    } else {
        None
    }
}

/// Register generated `struct-field` accessor and `struct-with-field` updater names in topdefs.
pub fn xaf_add_struct_field(sname: Val, fn_: Val, topdefs: Val) -> Val {
    if fn_.is_none() {
        topdefs
    } else {
        map_put(map_put(topdefs, concat(sname, "-", fn_), true), concat(sname, "-with-", fn_), true)
    }
}

/// Register field accessors/updaters for every field spec in a `struct` definition.
pub fn xaf_add_struct_topdefs(sname: Val, fields: Val, topdefs: Val) -> Val {
    if fields.is_none() {
        topdefs
    } else {
        let fnd = xaf_item_node(head(fields));
        let fn_ = xaf_type_hdr_name(fnd);
        xaf_add_struct_topdefs(sname, tail(fields), xaf_add_struct_field(sname, fn_, topdefs))
    }
}

/// Register constructor, predicate, and field helpers generated by a `struct`/`defstruct` form.
pub fn xaf_add_struct_form_defs(sn: Val, hdr_nd: Val, r2: Val, topdefs: Val) -> Val {
    let t1 = map_put(map_put(map_put(topdefs, sn, true), concat("make-", sn), true), concat(sn, "-p"), true);
    if r2.is_none() {
        t1
    } else if (tail(r2).is_none() && al_eq(al_at(xaf_item_node(head(r2)), 0), sym("list"))) {
        let f0its = al_at(xaf_item_node(head(r2)), 1);
        if f0its.is_none() {
            t1
        } else if al_eq(al_at(xaf_item_node(head(f0its)), 0), sym("list")) {
            xaf_add_struct_topdefs(sn, f0its, t1)
        } else if (!(xaf_list_len(f0its) == 2)) {
            xaf_add_struct_topdefs(sn, f0its, t1)
        } else {
            let tparams = xaf_type_hdr_tparams(hdr_nd);
            let a0 = xaf_sym_low(xaf_item_node(head(f0its)));
            let b_nd = xaf_item_node(head(tail(f0its)));
            let t2 = xaf_add_struct_field(sn, a0, t1);
            if al_truthy(&(xaf_is_builtin_type_node_p(b_nd, tparams))) {
                t2
            } else {
                xaf_add_struct_field(sn, xaf_sym_low(b_nd), t2)
            }
        }
    } else {
        xaf_add_struct_topdefs(sn, r2, t1)
    }
}

/// Register field accessor names generated for an ADT variant's payload fields.
pub fn xaf_add_data_var_fields(vname: Val, fspecs: Val, topdefs: Val) -> Val {
    if fspecs.is_none() {
        topdefs
    } else {
        let fnd = xaf_item_node(head(fspecs));
        let fn_ = xaf_type_hdr_name(fnd);
        xaf_add_data_var_fields(vname, tail(fspecs), (if fn_.is_none() { topdefs } else { map_put(topdefs, concat(vname, "-", fn_), true) }))
    }
}

/// Register constructors, predicates, and field accessors for every variant of a `data` definition.
pub fn xaf_add_data_topdefs(vars: Val, topdefs: Val) -> Val {
    if vars.is_none() {
        topdefs
    } else {
        let vnd = xaf_item_node(head(vars));
        let vn = xaf_type_hdr_name(vnd);
        if vn.is_none() {
            xaf_add_data_topdefs(tail(vars), topdefs)
        } else {
            let t1 = map_put(map_put(topdefs, vn, true), concat(vn, "-p"), true);
            let t2 = if (al_eq(al_at(vnd, 0), sym("list")) && pairp(tail(al_at(vnd, 1)))) {
                xaf_add_data_var_fields(vn, tail(al_at(vnd, 1)), t1)
            } else {
                t1
            };
            xaf_add_data_topdefs(tail(vars), t2)
        }
    }
}

/// Harvest all top-level/module value definitions and macro occurrence counts for shadowing checks.
pub fn xaf_collect_scope_defs(items: Val, topdefs: Val, mcnts: Val) -> Val {
    if items.is_none() {
        (topdefs, mcnts)
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "defmacro") && pairp(tail(xs))) {
                let mn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                if mn.is_none() {
                    xaf_collect_scope_defs(tail(items), topdefs, mcnts)
                } else {
                    xaf_collect_scope_defs(tail(items), topdefs, map_put(mcnts, mn, al_wrap((al_map_get_or(mcnts, mn, 0) + 1))))
                }
            } else if (al_truthy(&(xaf_defun_head_p(hn))) && pairp(tail(xs))) {
                let fn_ = xaf_type_hdr_name(xaf_item_node(head(tail(xs))));
                xaf_collect_scope_defs(tail(items), (if fn_.is_none() { topdefs } else { map_put(topdefs, fn_, true) }), mcnts)
            } else if ((hn == "defvar") && pairp(tail(xs))) {
                let fn_ = xaf_sym_low(xaf_item_node(head(tail(xs))));
                xaf_collect_scope_defs(tail(items), (if fn_.is_none() { topdefs } else { map_put(topdefs, fn_, true) }), mcnts)
            } else if (((hn == "struct") || (hn == "defstruct")) && pairp(tail(xs))) {
                let hdr_nd = xaf_item_node(head(tail(xs)));
                let sn = xaf_type_hdr_name(hdr_nd);
                let t2 = if sn.is_none() {
                    topdefs
                } else {
                    xaf_add_struct_form_defs(sn, hdr_nd, tail(tail(xs)), topdefs)
                };
                xaf_collect_scope_defs(tail(items), t2, mcnts)
            } else if ((hn == "data") && pairp(tail(xs))) {
                let dn = xaf_type_hdr_name(xaf_item_node(head(tail(xs))));
                let t1 = if dn.is_none() {
                    topdefs
                } else {
                    map_put(map_put(topdefs, dn, true), concat(dn, "-p"), true)
                };
                let t2 = xaf_add_data_topdefs(tail(tail(xs)), t1);
                xaf_collect_scope_defs(tail(items), t2, mcnts)
            } else if ((hn == "type") && pairp(tail(xs))) {
                let tn = xaf_type_hdr_name(xaf_item_node(head(tail(xs))));
                xaf_collect_scope_defs(tail(items), (if tn.is_none() { topdefs } else { map_put(topdefs, tn, true) }), mcnts)
            } else {
                xaf_collect_scope_defs(tail(items), topdefs, mcnts)
            }
        } else {
            xaf_collect_scope_defs(tail(items), topdefs, mcnts)
        }
    }
}

/// Insert a list of string keys into a HAMT map with value `t`.
pub fn xaf_put_str_list(ks: XafStrList, m: XafStrSet) -> XafStrSet {
    if ks.is_none() {
        m
    } else {
        xaf_put_str_list(tail(ks), map_put(m, head(ks), true))
    }
}

/// Return the canonical list of macro names exported by standard `lib/macros.aln`.
pub fn xaf_macros_exports_list() -> XafStrList {
    vec![
        "when",
        "unless",
        "if-let",
        "when-let",
        "->",
        "doto",
        "let-ok",
        "cond-let",
        "some->",
        "as->",
        "cond->",
        "and-let*",
        "let-result",
        "let-some",
        "newtype",
        "do-with"
    ]
}

/// Validate a module alias or `:only` symbol name (non-keyword, non-cap, unqualified).
pub fn xaf_valid_alias_sym_p(low: Val) -> Val {
    (
        (!low.is_none()) &&
        (
            (low.len() > 0) &&
            ((!(al_at(low, 0) == 58)) && ((!(al_at(low, 0) == 33)) && (bytes_find_byte(low, 0, 47) < 0)))
        )
    )
}

/// Parse the symbol list following `:only` in an `(import ...)` form.
pub fn xaf_parse_only_syms(items: Val, acc: Val, ks: Val) -> Val {
    if items.is_none() {
        (true, acc, reverse(ks))
    } else {
        let s = xaf_sym_low(xaf_item_node(head(items)));
        if ((!s.is_none()) && al_truthy(&(xaf_valid_alias_sym_p(s)))) {
            xaf_parse_only_syms(tail(items), map_put(acc, s, true), cons(s, ks))
        } else {
            (None, None, None)
        }
    }
}

/// Parse `:as` and `:only` options on an `(import ...)` form, failing closed on unknown options.
pub fn xaf_parse_macros_imp_opts(opts: Val, alias: Val, onlymap: Val, onlykeys: Val, has_only: Val) -> Val {
    if opts.is_none() {
        (true, alias, onlymap, onlykeys, has_only)
    } else {
        let kw = xaf_sym_low(xaf_item_node(head(opts)));
        if (kw == ":as") {
            if ((!alias.is_none()) || tail(opts).is_none()) {
                (None, None, None, None, None)
            } else {
                let al = xaf_sym_low(xaf_item_node(head(tail(opts))));
                if (!al_truthy(&(xaf_valid_alias_sym_p(al)))) {
                    (None, None, None, None, None)
                } else {
                    xaf_parse_macros_imp_opts(tail(tail(opts)), al, onlymap, onlykeys, has_only)
                }
            }
        } else if (kw == ":only") {
            if (al_truthy(&(has_only)) || tail(opts).is_none()) {
                (None, None, None, None, None)
            } else {
                let ond = xaf_item_node(head(tail(opts)));
                if (!(al_eq(al_at(ond, 0), sym("list")))) {
                    (None, None, None, None, None)
                } else {
                    let (ok, om, oks) = xaf_parse_only_syms(al_at(ond, 1), HashMap::new(), None);
                    if ok.is_none() {
                        (None, None, None, None, None)
                    } else {
                        xaf_parse_macros_imp_opts(tail(tail(opts)), alias, om, oks, true)
                    }
                }
            }
        } else {
            (None, None, None, None, None)
        }
    }
}

/// Extract the `:as` alias symbol from an import option list, if present.
pub fn xaf_find_imp_alias(opts: Val) -> Val {
    if opts.is_none() {
        None
    } else {
        let kw = xaf_sym_low(xaf_item_node(head(opts)));
        if ((kw == ":as") && pairp(tail(opts))) {
            xaf_sym_low(xaf_item_node(head(tail(opts))))
        } else {
            xaf_find_imp_alias(tail(opts))
        }
    }
}

/// Detect module alias collisions across imports so Tier 1 folding never emits an ambiguous prefix.
pub fn xaf_collect_alias_conflicts(items: Val, mmods: Val, amap: Val) -> Val {
    if items.is_none() {
        amap
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "import") && pairp(tail(xs))) {
                let modn = xaf_sym_low(xaf_item_node(head(tail(xs))));
                if modn.is_none() {
                    xaf_collect_alias_conflicts(tail(items), mmods, amap)
                } else {
                    let al0 = xaf_find_imp_alias(tail(tail(xs)));
                    let al = (if al0.is_none() { modn } else { al0 });
                    let prev = amap.get(al);
                    let val = (if (mmods.contains_key(al) && (!(al == modn))) { "__conflict__" } else { (if ((!prev.is_none()) && (!(prev == modn))) { "__conflict__" } else { modn }) });
                    xaf_collect_alias_conflicts(tail(items), mmods, map_put(amap, al, val))
                }
            } else {
                xaf_collect_alias_conflicts(tail(items), mmods, amap)
            }
        } else {
            xaf_collect_alias_conflicts(tail(items), mmods, amap)
        }
    }
}

/// Activate a Tier 1 macro (`when`/`unless`/`when-let`/`if-let`) in the fold table unless shadowed or filtered.
pub fn xaf_t1_put_if_allowed(t1_map: XafStrMap, cname: String, pfx: String, onlymap: Val, has_only: Val, imp_syms: XafStrSet, alias: Val) -> XafStrMap {
    if (t1_map.contains_key(cname) ||
        (alias.is_none() && imp_syms.contains_key(cname)) ||
        (al_truthy(&(has_only)) && onlymap.get(cname).is_none())) {
        t1_map
    } else {
        map_put(t1_map, cname, concat(pfx, cname))
    }
}

/// Update the fold context in source order upon encountering an `(import ...)` form.
pub fn xaf_apply_import_to_fctx(nd: Val, fctx: Val, mmods: Val, mod_exports: Val, aconf: Val) -> Val {
    if (fctx.is_none() || (!(al_eq(al_at(nd, 0), sym("list"))))) {
        fctx
    } else {
        let xs = al_at(nd, 1);
        if (xs.is_none() || tail(xs).is_none() || (!(xaf_sym_low(xaf_item_node(head(xs))) == "import"))) {
            fctx
        } else {
            let t1_map = al_at(fctx, 0);
            let t2_list = al_at(fctx, 1);
            let topdefs = al_at(fctx, 2);
            let mcnts = al_at(fctx, 3);
            let mod_locals = al_at(fctx, 4);
            let imp_syms = al_at(fctx, 5);
            let imp_aliases = al_at(fctx, 6);
            let has_opaque = al_at(fctx, 7);
            let file_topdefs = al_at(fctx, 8);
            let modn = xaf_sym_low(xaf_item_node(head(tail(xs))));
            if modn.is_none() {
                vec![t1_map, t2_list, topdefs, mcnts, mod_locals, imp_syms, imp_aliases, true, file_topdefs]
            } else {
                let (ok, alias, onlymap, onlykeys, has_only) = xaf_parse_macros_imp_opts(tail(tail(xs)), None, None, None, None);
                if ok.is_none() {
                    let al0 = xaf_find_imp_alias(tail(tail(xs)));
                    let aliases2 = (if al0.is_none() { imp_aliases } else { map_put(imp_aliases, al0, true) });
                    vec![t1_map, t2_list, topdefs, mcnts, mod_locals, imp_syms, aliases2, true, file_topdefs]
                } else {
                    let aliases2 = (if alias.is_none() { imp_aliases } else { map_put(imp_aliases, alias, true) });
                    let is_local_mod = mod_exports.contains_key(modn);
                    let is_std_macros = ((modn == "macros") && ((!mmods.contains_key("macros")) && (!al_truthy(&(is_local_mod)))));
                    let t1_new = if (al_truthy(&(is_std_macros)) && (alias.is_none() || (aconf.get(alias) == "macros"))) {
                        {
                            let pfx = (if alias.is_none() { "" } else { concat(alias, "/") });
                            let m1 = xaf_t1_put_if_allowed(t1_map, "when", pfx, onlymap, has_only, imp_syms, alias);
                            let m2 = xaf_t1_put_if_allowed(m1, "unless", pfx, onlymap, has_only, imp_syms, alias);
                            let m3 = xaf_t1_put_if_allowed(m2, "when-let", pfx, onlymap, has_only, imp_syms, alias);
                            let m4 = xaf_t1_put_if_allowed(m3, "if-let", pfx, onlymap, has_only, imp_syms, alias);
                            m4
                        }
                    } else {
                        t1_map
                    };
                    if (!alias.is_none()) {
                        vec![t1_new, t2_list, topdefs, mcnts, mod_locals, imp_syms, aliases2, has_opaque, file_topdefs]
                    } else if al_truthy(&(has_only)) {
                        vec![
                            t1_new,
                            t2_list,
                            topdefs,
                            mcnts,
                            mod_locals,
                            xaf_put_str_list(onlykeys, imp_syms),
                            aliases2,
                            has_opaque,
                            file_topdefs
                        ]
                    } else if al_truthy(&(is_local_mod)) {
                        vec![
                            t1_new,
                            t2_list,
                            topdefs,
                            mcnts,
                            mod_locals,
                            xaf_put_str_list(mod_exports.get(modn), imp_syms),
                            aliases2,
                            has_opaque,
                            file_topdefs
                        ]
                    } else if al_truthy(&(is_std_macros)) {
                        vec![
                            t1_new,
                            t2_list,
                            topdefs,
                            mcnts,
                            mod_locals,
                            xaf_put_str_list(xaf_macros_exports_list(), imp_syms),
                            aliases2,
                            has_opaque,
                            file_topdefs
                        ]
                    } else {
                        vec![t1_new, t2_list, topdefs, mcnts, mod_locals, imp_syms, aliases2, true, file_topdefs]
                    }
                }
            }
        }
    }
}

/// Check whether a head symbol matches any currently active Tier 1 macro name (bare or aliased).
pub fn xaf_t1_uses_name_p(t1_map: XafStrMap, nm: String) -> bool {
    (
        (t1_map.get("when") == nm) ||
        (
            (t1_map.get("unless") == nm) ||
            ((t1_map.get("when-let") == nm) || (t1_map.get("if-let") == nm))
        )
    )
}

/// Test whether a list head is an active Tier 1 macro in the current lexical scope.
pub fn xaf_is_t1_active_head_p(hn: Val, bound: Val) -> Val {
    let fctx = bound.get("__xaf_fold_ctx__");
    if (fctx.is_none() || hn.is_none()) {
        None
    } else {
        xaf_t1_uses_name_p(al_at(fctx, 0), hn)
    }
}

/// Resolve the emitted name for a Tier 1 macro if imported and unshadowed in the current scope.
pub fn xaf_t1_target(cname: Val, bound: Val, fctx: Val) -> Val {
    let target = (al_at(fctx, 0)).get(cname);
    if target.is_none() {
        None
    } else if al_truthy(&(xaf_core_unshadowed_p(target, bound, fctx))) {
        target
    } else {
        None
    }
}

/// Tier 2 harvesting: validate pure quasiquote template macros
/// Check string membership in a list (used for gensym scope tracking).
pub fn xaf_list_mem_str(xs: XafStrList, s: String) -> bool {
    xaf_any_p(xs, (|x| {
        (x == s)
    }))
}

/// Reject special forms, contracts, and proof directives as Tier 2 foldable macro names.
pub fn xaf_t2_reserved_name_p(nm: Val) -> Val {
    al_or(
        xaf_thread_bad_head_p(nm),
        || (
            (nm == "requires") ||
            (
                (nm == "ensures") ||
                (
                    (nm == "decreases") ||
                    (
                        (nm == "invariant") ||
                        (
                            (nm == "law") ||
                            ((nm == "bidi-law") || ((nm == "verify-theorem") || ((nm == "nil") || (nm == "t"))))
                        )
                    )
                )
            )
        )
    )
}

/// Validate a Tier 2 macro's parameter list (unique plain binders, no `&rest` or `#` suffix).
pub fn xaf_t2_parse_params(pitems: Val, seen: Val, acc: Val) -> Val {
    if pitems.is_none() {
        if acc.is_none() {
            (None, None, None)
        } else {
            (true, reverse(acc), seen)
        }
    } else {
        let pnd = xaf_item_node(head(pitems));
        if (!al_truthy(&(xaf_is_sym_node(pnd)))) {
            (None, None, None)
        } else {
            let low = al_at(pnd, 2);
            if ((!al_truthy(&(xaf_valid_macro_binder_p(low)))) ||
                al_truthy(&(xaf_has_trailing_hash_p(low))) ||
                seen.contains_key(low)) {
                (None, None, None)
            } else {
                xaf_t2_parse_params(tail(pitems), map_put(seen, low, true), cons(low, acc))
            }
        }
    }
}

/// Check that all items inside a quoted list literal in a template contain no unquotes or `#` symbols.
pub fn xaf_t2_quote_literal_ok_items(items: Vec<Vec<Val>>) -> bool {
    xaf_all_p(items, (|it| {
        xaf_t2_quote_literal_ok_p(xaf_item_node(it))
    }))
}

/// Verify a quoted datum inside a Tier 2 template is a pure constant without unquotes or gensym suffixes.
pub fn xaf_t2_quote_literal_ok_p(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        (!al_truthy(&(xaf_has_trailing_hash_node_p(nd))))
    } else if al_eq(k, sym("quote")) {
        if (al_at(nd, 1) == "'") {
            xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(nd, 2)))
        } else {
            None
        }
    } else if al_eq(k, sym("list")) {
        if (!al_truthy(&(xaf_is_unq_splice_p(nd)))) {
            if (!al_truthy(&(xaf_is_any_qq_p(nd)))) {
                (if xaf_unq_inner(nd).is_none() { xaf_t2_quote_literal_ok_items(al_at(nd, 1)) } else { None })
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

/// Validate `let`/`let*` bindings in a Tier 2 template, tracking in-scope auto-gensyms and module safety.
pub fn xaf_t2_validate_let_bnds(bitems: Val, pset: Val, gs_scope: Val, seq_p: Val, used: Val, seen_lhs: Val, new_gs: Val, fctx: Val) -> Val {
    if bitems.is_none() {
        (true, used, (if al_truthy(&(seq_p)) { gs_scope } else { xaf_append(new_gs, gs_scope) }))
    } else {
        let bnd = xaf_item_node(head(bitems));
        if ((!(al_eq(al_at(bnd, 0), sym("list")))) || (!(xaf_list_len(al_at(bnd, 1)) == 2))) {
            (None, None, None)
        } else {
            let lhs = xaf_item_node(head(al_at(bnd, 1)));
            let rhs = xaf_item_node(head(tail(al_at(bnd, 1))));
            let (ok1, u1) = xaf_t2_validate_tmpl(rhs, pset, gs_scope, used, fctx);
            if ok1.is_none() {
                (None, None, None)
            } else if al_truthy(&(xaf_is_gs_node_p(lhs))) {
                let gs = al_at(lhs, 2);
                if (al_truthy(&(xaf_list_mem_str(gs_scope, gs))) || al_truthy(&(xaf_list_mem_str(seen_lhs, gs)))) {
                    (None, None, None)
                } else {
                    xaf_t2_validate_let_bnds(tail(bitems), pset, (if al_truthy(&(seq_p)) { cons(gs, gs_scope) } else { gs_scope }), seq_p, u1, cons(gs, seen_lhs), cons(gs, new_gs), fctx)
                }
            } else {
                let (ok2, u2) = xaf_t2_validate_binder_node(lhs, pset, gs_scope, u1, fctx);
                if ok2.is_none() {
                    (None, None, None)
                } else {
                    xaf_t2_validate_let_bnds(tail(bitems), pset, gs_scope, seq_p, u2, seen_lhs, new_gs, fctx)
                }
            }
        }
    }
}

/// Verify that a list of CST items inside a Tier-2 static type position is static and module-safe.
pub fn xaf_t2_static_type_items_ok_p(items: Val, fctx: Val) -> Val {
    if items.is_none() {
        true
    } else if al_truthy(&(xaf_t2_static_type_ok_p(xaf_item_node(head(items)), fctx))) {
        xaf_t2_static_type_items_ok_p(tail(items), fctx)
    } else {
        None
    }
}

/// Verify that a Tier-2 template static type CST node (lambda return type or typed binder annotation)
/// is purely static (no `,`, `,@`, `` ` ``, `'`, `(quote ...)`, or `x#`) and has no module-unsafe symbols.
pub fn xaf_t2_static_type_ok_p(nd: Val, fctx: Val) -> Val {
    if (!xaf_unq_inner(nd).is_none()) {
        None
    } else if al_truthy(&(xaf_is_unq_splice_p(nd))) {
        None
    } else if al_truthy(&(xaf_is_any_qq_p(nd))) {
        None
    } else if al_truthy(&(xaf_has_trailing_hash_node_p(nd))) {
        None
    } else if al_eq(al_at(nd, 0), sym("quote")) {
        None
    } else if al_eq(al_at(nd, 0), sym("atom")) {
        if al_truthy(&(xaf_is_sym_node(nd))) {
            (!(al_truthy(&(xaf_tmpl_sym_mod_unsafe_p(al_at(nd, 2), fctx)))))
        } else {
            true
        }
    } else if al_eq(al_at(nd, 0), sym("list")) {
        if (xaf_list_head_low(nd) == "quote") {
            None
        } else {
            xaf_t2_static_type_items_ok_p(al_at(nd, 1), fctx)
        }
    } else if al_eq(al_at(nd, 0), sym("vec")) {
        xaf_t2_static_type_items_ok_p(al_at(nd, 1), fctx)
    } else if al_eq(al_at(nd, 0), sym("dot")) {
        if al_truthy(&(xaf_t2_static_type_items_ok_p(al_at(nd, 1), fctx))) {
            xaf_t2_static_type_ok_p(xaf_item_node(al_at(nd, 2)), fctx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Validate a non-gensym, non-&rest Tier-2 binder (unquoted param, plain sym, or typed `(var Type)` with static type).
// local
fn xaf_t2_validate_binder_node(nd: Val, pset: Val, gs_scope: Val, used: Val, fctx: Val) -> Val {
    if (!xaf_unq_inner(nd).is_none()) {
        xaf_t2_validate_tmpl(nd, pset, gs_scope, used, fctx)
    } else if al_truthy(&(xaf_is_sym_node(nd))) {
        let bnm = al_at(nd, 2);
        if (al_truthy(&(xaf_valid_macro_binder_p(bnm))) &&
            (!al_truthy(&(xaf_has_trailing_hash_p(bnm)))) &&
            (!(al_truthy(&(xaf_binder_mod_unsafe_p(bnm, fctx))))) &&
            (!(al_truthy(&(xaf_tmpl_sym_mod_unsafe_p(bnm, fctx)))))) {
            (true, used)
        } else {
            (None, None)
        }
    } else if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1)) && pairp(tail(al_at(nd, 1)))) {
        let v0 = xaf_item_node(head(al_at(nd, 1)));
        if (!al_truthy(&(xaf_is_sym_node(v0)))) {
            (None, None)
        } else {
            let bnm = al_at(v0, 2);
            if (al_truthy(&(xaf_valid_macro_binder_p(bnm))) &&
                (!al_truthy(&(xaf_has_trailing_hash_p(bnm)))) &&
                (!(al_truthy(&(xaf_binder_mod_unsafe_p(bnm, fctx))))) &&
                (!(al_truthy(&(xaf_tmpl_sym_mod_unsafe_p(bnm, fctx))))) &&
                al_truthy(&(xaf_t2_static_type_items_ok_p(tail(al_at(nd, 1)), fctx)))) {
                (true, used)
            } else {
                (None, None)
            }
        }
    } else {
        (None, None)
    }
}

/// Validate `lambda`/`bind` parameter lists in a Tier 2 template for unique gensyms, static typed binders, and trailing `&rest`.
pub fn xaf_t2_validate_sym_binders(vitems: Val, pset: Val, gs_scope: Val, used: Val, seen_lhs: Val, new_gs: Val, fctx: Val, allow_rest: Val) -> Val {
    if vitems.is_none() {
        (true, used, xaf_append(new_gs, gs_scope))
    } else {
        let vnd = xaf_item_node(head(vitems));
        if (al_truthy(&(xaf_is_sym_node(vnd))) && (al_at(vnd, 2) == "&rest")) {
            if (al_truthy(&(allow_rest)) && pairp(tail(vitems)) && tail(tail(vitems)).is_none()) {
                xaf_t2_validate_sym_binders(tail(vitems), pset, gs_scope, used, seen_lhs, new_gs, fctx, None)
            } else {
                (None, None, None)
            }
        } else if al_truthy(&(xaf_is_gs_node_p(vnd))) {
            let gs = al_at(vnd, 2);
            if (al_truthy(&(xaf_list_mem_str(gs_scope, gs))) || al_truthy(&(xaf_list_mem_str(seen_lhs, gs)))) {
                (None, None, None)
            } else {
                xaf_t2_validate_sym_binders(tail(vitems), pset, gs_scope, used, cons(gs, seen_lhs), cons(gs, new_gs), fctx, allow_rest)
            }
        } else {
            let (ok1, u1) = xaf_t2_validate_binder_node(vnd, pset, gs_scope, used, fctx);
            if ok1.is_none() {
                (None, None, None)
            } else {
                xaf_t2_validate_sym_binders(tail(vitems), pset, gs_scope, u1, seen_lhs, new_gs, fctx, allow_rest)
            }
        }
    }
}

/// Validate `case` clauses in a Tier 2 template, allowing constant tags or unquoted parameter tags.
pub fn xaf_t2_validate_case_cls(cls: Val, pset: Val, gs_scope: Val, used: Val, fctx: Val) -> Val {
    if cls.is_none() {
        (true, used)
    } else {
        let cnd = xaf_item_node(head(cls));
        if ((!(al_eq(al_at(cnd, 0), sym("list")))) || (al_at(cnd, 1)).is_none()) {
            (None, None)
        } else {
            let tag = xaf_item_node(head(al_at(cnd, 1)));
            let body = tail(al_at(cnd, 1));
            if (!xaf_unq_inner(tag).is_none()) {
                let (okt, ut) = xaf_t2_validate_tmpl(tag, pset, gs_scope, used, fctx);
                if okt.is_none() {
                    (None, None)
                } else {
                    let (okb, ub) = xaf_t2_validate_items(body, pset, gs_scope, ut, fctx);
                    if okb.is_none() {
                        (None, None)
                    } else {
                        xaf_t2_validate_case_cls(tail(cls), pset, gs_scope, ub, fctx)
                    }
                }
            } else if (!al_truthy(&(xaf_t2_quote_literal_ok_p(tag)))) {
                (None, None)
            } else {
                let (okb, ub) = xaf_t2_validate_items(body, pset, gs_scope, used, fctx);
                if okb.is_none() {
                    (None, None)
                } else {
                    xaf_t2_validate_case_cls(tail(cls), pset, gs_scope, ub, fctx)
                }
            }
        }
    }
}

/// Validate `match`/`recv-match` clauses in a Tier 2 template, checking pattern binder safety.
pub fn xaf_t2_validate_match_cls(cls: Val, pset: Val, gs_scope: Val, used: Val, fctx: Val, is_recv: Val) -> Val {
    if cls.is_none() {
        (true, used)
    } else {
        let cnd = xaf_item_node(head(cls));
        if ((!(al_eq(al_at(cnd, 0), sym("list")))) ||
            (al_at(cnd, 1)).is_none() ||
            (tail(al_at(cnd, 1))).is_none()) {
            (None, None)
        } else {
            let pat = xaf_item_node(head(al_at(cnd, 1)));
            let rest = tail(al_at(cnd, 1));
            let is_after = if al_truthy(&(is_recv)) {
                (
                    al_eq(al_at(pat, 0), sym("list")) &&
                    (pairp(al_at(pat, 1)) && (xaf_sym_low(xaf_item_node(head(al_at(pat, 1)))) == ":after"))
                )
            } else {
                None
            };
            if ((!al_truthy(&(is_after))) && (!(al_truthy(&(xaf_pat_binders_mod_ok_p(pat, fctx)))))) {
                (None, None)
            } else {
                let (okp, up) = xaf_t2_validate_tmpl(pat, pset, gs_scope, used, fctx);
                if okp.is_none() {
                    (None, None)
                } else {
                    let (okb, ub) = xaf_t2_validate_items(rest, pset, gs_scope, up, fctx);
                    if okb.is_none() {
                        (None, None)
                    } else {
                        xaf_t2_validate_match_cls(tail(cls), pset, gs_scope, ub, fctx, is_recv)
                    }
                }
            }
        }
    }
}

/// Validate every item in a Tier 2 template list and accumulate which macro parameters are referenced.
pub fn xaf_t2_validate_items(items: Val, pset: Val, gs_scope: Val, used: Val, fctx: Val) -> Val {
    if items.is_none() {
        (true, used)
    } else {
        let (ok1, u1) = xaf_t2_validate_tmpl(xaf_item_node(head(items)), pset, gs_scope, used, fctx);
        if ok1.is_none() {
            (None, None)
        } else {
            xaf_t2_validate_items(tail(items), pset, gs_scope, u1, fctx)
        }
    }
}

/// Certify that a quasiquoted `defmacro` body is a pure, hygienic Tier 2 template safe for anti-unification.
pub fn xaf_t2_validate_tmpl(nd: Val, pset: Val, gs_scope: Val, used: Val, fctx: Val) -> Val {
    if (al_truthy(&(xaf_is_unq_splice_p(nd))) || al_truthy(&(xaf_is_any_qq_p(nd)))) {
        (None, None)
    } else if (!xaf_unq_inner(nd).is_none()) {
        let u = xaf_unq_inner(nd);
        if (al_truthy(&(xaf_is_sym_node(u))) && pset.contains_key(al_at(u, 2))) {
            (true, map_put(used, al_at(u, 2), true))
        } else {
            (None, None)
        }
    } else {
        let k = al_at(nd, 0);
        if al_eq(k, sym("atom")) {
            if al_truthy(&(xaf_is_gs_node_p(nd))) {
                if al_truthy(&(xaf_list_mem_str(gs_scope, al_at(nd, 2)))) {
                    (true, used)
                } else {
                    (None, None)
                }
            } else if al_truthy(&(xaf_has_trailing_hash_node_p(nd))) {
                (None, None)
            } else if (al_truthy(&(xaf_is_sym_node(nd))) &&
                al_truthy(&(xaf_tmpl_sym_mod_unsafe_p(al_at(nd, 2), fctx)))) {
                (None, None)
            } else {
                (true, used)
            }
        } else if al_eq(k, sym("quote")) {
            if ((al_at(nd, 1) == "'") && al_truthy(&(xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(nd, 2)))))) {
                (true, used)
            } else {
                (None, None)
            }
        } else if al_eq(k, sym("list")) {
            let items = al_at(nd, 1);
            if items.is_none() {
                (true, used)
            } else {
                let hd = xaf_item_node(head(items));
                let hn = xaf_sym_low(hd);
                if (hn == "quote") {
                    if ((xaf_list_len(items) == 2) &&
                        al_truthy(&(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(items))))))) {
                        (true, used)
                    } else {
                        (None, None)
                    }
                } else if (((hn == "let") ||
                        (hn == "let*") ||
                        ((hn == "par-let") &&
                            (xaf_list_len(items) >= 3) &&
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list")) &&
                            al_truthy(&(xaf_all_bnds_valid_p(al_at(xaf_item_node(head(tail(items))), 1)))))) &&
                    (xaf_list_len(items) >= 3) &&
                    al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                    let (okb, ub, gs2) = xaf_t2_validate_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), pset, gs_scope, (hn == "let*"), used, None, None, fctx);
                    if okb.is_none() {
                        (None, None)
                    } else {
                        xaf_t2_validate_items(tail(tail(items)), pset, gs2, ub, fctx)
                    }
                } else if ((hn == "lambda") &&
                    (xaf_list_len(items) >= 3) &&
                    al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                    let (okp, up, gs2) = xaf_t2_validate_sym_binders(al_at(xaf_item_node(head(tail(items))), 1), pset, gs_scope, used, None, None, fctx, true);
                    if okp.is_none() {
                        (None, None)
                    } else {
                        let (lhdr, lbody) = xaf_skip_lambda_header(tail(tail(items)));
                        if (!(al_truthy(&(xaf_t2_static_type_items_ok_p(lhdr, fctx))))) {
                            (None, None)
                        } else {
                            xaf_t2_validate_items(lbody, pset, gs2, up, fctx)
                        }
                    }
                } else if (((hn == "mv-let") || (hn == "bind")) &&
                    (xaf_list_len(items) >= 4) &&
                    al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                    let (okpr, upr) = xaf_t2_validate_tmpl(xaf_item_node(nth(2, items)), pset, gs_scope, used, fctx);
                    if okpr.is_none() {
                        (None, None)
                    } else {
                        let (okv, uv, gs2) = xaf_t2_validate_sym_binders(al_at(xaf_item_node(head(tail(items))), 1), pset, gs_scope, upr, None, None, fctx, None);
                        if okv.is_none() {
                            (None, None)
                        } else {
                            xaf_t2_validate_items(tail(tail(tail(items))), pset, gs2, uv, fctx)
                        }
                    }
                } else if ((hn == "case") && (xaf_list_len(items) >= 2)) {
                    let (okk, uk) = xaf_t2_validate_tmpl(xaf_item_node(head(tail(items))), pset, gs_scope, used, fctx);
                    if okk.is_none() {
                        (None, None)
                    } else {
                        xaf_t2_validate_case_cls(tail(tail(items)), pset, gs_scope, uk, fctx)
                    }
                } else if ((hn == "match") && (xaf_list_len(items) >= 2)) {
                    let (oks, us) = xaf_t2_validate_tmpl(xaf_item_node(head(tail(items))), pset, gs_scope, used, fctx);
                    if oks.is_none() {
                        (None, None)
                    } else {
                        xaf_t2_validate_match_cls(tail(tail(items)), pset, gs_scope, us, fctx, None)
                    }
                } else if (hn == "recv-match") {
                    xaf_t2_validate_match_cls(tail(items), pset, gs_scope, used, fctx, true)
                } else {
                    xaf_t2_validate_items(items, pset, gs_scope, used, fctx)
                }
            }
        } else {
            (None, None)
        }
    }
}

/// Ensure every declared Tier 2 macro parameter appears at least once in its template.
pub fn xaf_t2_all_params_used_p(params: Val, used: Val) -> Val {
    if params.is_none() {
        true
    } else if used.contains_key(head(params)) {
        xaf_t2_all_params_used_p(tail(params), used)
    } else {
        None
    }
}

/// Recognize a bare type-variable symbol valid in a parameterized `impl` constraint list
/// (plain non-builtin, non-keyword, non-`!`, unqualified identifier).
// local
fn xaf_impl_tyvar_sym_p(nd: Vec<Val>) -> bool {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        {
            let s = al_at(nd, 2);
            (
                (s.len() > 0) &&
                (
                    (!(al_at(s, 0) == 58)) &&
                    (
                        (!(al_at(s, 0) == 33)) &&
                        ((bytes_find_byte(s, 0, 47) < 0) && (!al_truthy(&(xaf_is_builtin_type_name_p(s)))))
                    )
                )
            )
        }
    } else {
        None
    }
}

/// Recognize a trait name symbol inside a `(tyvar Trait ...)` constraint clause.
// local
fn xaf_impl_trait_sym_p(nd: Vec<Val>) -> bool {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        {
            let s = al_at(nd, 2);
            ((s.len() > 0) && ((!(al_at(s, 0) == 58)) && (!(al_at(s, 0) == 33))))
        }
    } else {
        None
    }
}

/// Check whether one element of an `impl` constraint list is `(tyvar Trait ...)`, a bare tyvar, or an `!e` effect var.
// local
fn xaf_impl_cons_elem_p(it: Vec<Val>) -> bool {
    let nd = xaf_item_node(it);
    if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
        let xs = al_at(nd, 1);
        if al_truthy(&(xaf_impl_tyvar_sym_p(xaf_item_node(head(xs))))) {
            xaf_all_p(tail(xs), (|t_it| {
                xaf_impl_trait_sym_p(xaf_item_node(t_it))
            }))
        } else {
            None
        }
    } else if al_truthy(&(xaf_impl_tyvar_sym_p(nd))) {
        true
    } else if al_truthy(&(xaf_is_sym_node(nd))) {
        let s = al_at(nd, 2);
        ((s.len() > 1) && ((al_at(s, 0) == 33) && (!al_truthy(&(xaf_cap_sym_p(s))))))
    } else {
        None
    }
}

/// Recognize the leading constraint list `((a Ord) ...)` (or single bare tyvar `(a)`) of a parameterized `impl`,
/// distinguishing it from concrete `(Trait Type ...)` headers even when the first body form is a macro call.
// local
fn xaf_impl_cons_shape_p(nd: Vec<Val>) -> bool {
    if al_eq(al_at(nd, 0), sym("list")) {
        if pairp(al_at(nd, 1)) {
            {
                let xs = al_at(nd, 1);
                let x0 = xaf_item_node(head(xs));
                if (al_eq(al_at(x0, 0), sym("list")) || tail(xs).is_none()) {
                    xaf_all_p(xs, (|it| {
                        xaf_impl_cons_elem_p(it)
                    }))
                } else {
                    None
                }
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Split the arguments after `trait` or `impl` into `(values hdr-items member-items)`, keeping
/// `:super <arg>` on `trait` and a leading `<constraints> <trait-app>` pair on parameterized `impl` as header.
// local
fn xaf_split_trait_impl_hdr(hn: String, args: Vec<Vec<Val>>) -> Val {
    if args.is_none() {
        (None, None)
    } else {
        let a0 = head(args);
        let rest = tail(args);
        if ((hn == "trait") &&
            pairp(rest) &&
            (xaf_sym_low(xaf_item_node(head(rest))) == ":super") &&
            pairp(tail(rest))) {
            (vec![a0, head(rest), head(tail(rest))], tail(tail(rest)))
        } else if ((hn == "impl") &&
            pairp(rest) &&
            al_truthy(&(xaf_impl_cons_shape_p(xaf_item_node(a0)))) &&
            al_truthy(&({
                let a1_nd = xaf_item_node(head(rest));
                if al_eq(al_at(a1_nd, 0), sym("list")) {
                    if pairp(al_at(a1_nd, 1)) {
                        if pairp(tail(al_at(a1_nd, 1))) {
                            {
                                let h1 = xaf_sym_low(xaf_item_node(head(al_at(a1_nd, 1))));
                                ((!h1.is_none()) && (!al_truthy(&(xaf_defun_head_p(h1)))))
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }))) {
            (vec![a0, head(rest)], tail(rest))
        } else {
            (vec![a0], rest)
        }
    }
}

/// Name bound by one `trait` or `impl` member: the head of a bodyless method declaration, or the
/// defined name of a `def`/`def-`/`defun`/`defun-local` member (plain or parameterized header).
// local
fn xaf_trait_impl_member_name(nd: Val) -> Val {
    if (!(al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1)))) {
        None
    } else {
        let xs = al_at(nd, 1);
        let hn = xaf_sym_low(xaf_item_node(head(xs)));
        if hn.is_none() {
            None
        } else if al_truthy(&(xaf_defun_head_p(hn))) {
            if pairp(tail(xs)) {
                xaf_type_hdr_name(xaf_item_node(head(tail(xs))))
            } else {
                None
            }
        } else {
            hn
        }
    }
}

/// Collect the member names declared by every `trait` and defined by every `impl` in a scope,
/// descending into inline modules, so folding never emits a call those methods would capture.
// local
fn xaf_collect_trait_impl_defs(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let nd = xaf_item_node(head(items));
        if (!(al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1)))) {
            xaf_collect_trait_impl_defs(tail(items), acc)
        } else {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if ((hn == "module") && pairp(tail(xs))) {
                xaf_collect_trait_impl_defs(tail(items), xaf_collect_trait_impl_defs(tail(tail(xs)), acc))
            } else if (al_truthy(&(xaf_trait_impl_head_p(hn))) && pairp(tail(xs))) {
                let (_hdr, members) = xaf_split_trait_impl_hdr(hn, tail(xs));
                xaf_collect_trait_impl_defs(tail(items), xaf_collect_member_names(members, acc))
            } else {
                xaf_collect_trait_impl_defs(tail(items), acc)
            }
        }
    }
}

/// Fold one trait/impl body into the shadow set, skipping members that declare no name.
// local
fn xaf_collect_member_names(members: Val, acc: Val) -> Val {
    if members.is_none() {
        acc
    } else {
        let nm = xaf_trait_impl_member_name(xaf_item_node(head(members)));
        xaf_collect_member_names(tail(members), (if nm.is_none() { acc } else { map_put(acc, nm, true) }))
    }
}

/// Recognize the `trait` and `impl` declaration heads, whose headers and method declarations
/// are never expression sites for rewriting, folding, or discovery.
// local
fn xaf_trait_impl_head_p(name: Val) -> Val {
    ((name == "trait") || (name == "impl"))
}

/// Reject top-level definition forms, quotes, and unquoted heads as Tier 2 template roots.
pub fn xaf_t2_bad_tmpl_head_p(hd: Val) -> Val {
    if (!xaf_unq_inner(hd).is_none()) {
        true
    } else {
        al_or(
            xaf_is_unq_splice_p(hd),
            || al_or(
                xaf_is_any_qq_p(hd),
                || al_or(
                    xaf_has_trailing_hash_node_p(hd),
                    || {
                        let hn = xaf_sym_low(hd);
                        if (hn == "def") {
                            true
                        } else {
                            if (hn == "defun") {
                                true
                            } else {
                                if (hn == "def-") {
                                    true
                                } else {
                                    if (hn == "defun-local") {
                                        true
                                    } else {
                                        if (hn == "defmacro") {
                                            true
                                        } else {
                                            if (hn == "defvar") {
                                                true
                                            } else {
                                                if (hn == "struct") {
                                                    true
                                                } else {
                                                    if (hn == "defstruct") {
                                                        true
                                                    } else {
                                                        if (hn == "data") {
                                                            true
                                                        } else {
                                                            if (hn == "module") {
                                                                true
                                                            } else {
                                                                if (hn == "import") {
                                                                    true
                                                                } else {
                                                                    if (hn == "export") {
                                                                        true
                                                                    } else {
                                                                        if (hn == "extern-c") {
                                                                            true
                                                                        } else {
                                                                            if (hn == "export-c") {
                                                                                true
                                                                            } else {
                                                                                al_or(
                                                                                    xaf_trait_impl_head_p(hn),
                                                                                    || ((hn == "quote") || ((hn == "quasiquote") || ((hn == "unquote") || (hn == "unquote-splicing"))))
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
                )
            )
        )
    }
}

/// Harvest unique, unshadowed pure quasiquote `defmacro` definitions in a scope as Tier 2 fold specs.
pub fn xaf_collect_t2_macros(items: Val, topdefs: Val, mcnts: Val, fctx0: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) &&
            (xaf_list_len(al_at(nd, 1)) == 4) &&
            (xaf_list_head_low(nd) == "defmacro")) {
            let xs = al_at(nd, 1);
            let mnd = xaf_item_node(head(tail(xs)));
            let pnd = xaf_item_node(nth(2, xs));
            let bnd = xaf_item_node(nth(3, xs));
            let mlow = xaf_sym_low(mnd);
            if ((!mlow.is_none()) &&
                al_truthy(&(xaf_valid_macro_binder_p(mlow))) &&
                (!al_truthy(&(xaf_t2_reserved_name_p(mlow)))) &&
                (mcnts.get(mlow) == 1) &&
                topdefs.get(mlow).is_none() &&
                al_eq(al_at(pnd, 0), sym("list"))) {
                let (okp, params, pset) = xaf_t2_parse_params(al_at(pnd, 1), HashMap::new(), None);
                let tmpl = (if al_truthy(&(okp)) { xaf_qq_inner(bnd) } else { None });
                if (al_truthy(&(okp)) &&
                    (!tmpl.is_none()) &&
                    al_eq(al_at(tmpl, 0), sym("list")) &&
                    pairp(al_at(tmpl, 1)) &&
                    (!(al_truthy(&(xaf_t2_bad_tmpl_head_p(xaf_item_node(head(al_at(tmpl, 1))))))))) {
                    let (okt, used) = xaf_t2_validate_tmpl(tmpl, pset, None, HashMap::new(), fctx0);
                    if (al_truthy(&(okt)) && al_truthy(&(xaf_t2_all_params_used_p(params, used)))) {
                        xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, cons(
                            vec![al_at(mnd, 1), mlow, params, tmpl, xaf_disc_tmpl_free_syms(tmpl, HashMap::new(), None)],
                            acc
                        ))
                    } else {
                        xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)
                    }
                } else {
                    xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)
                }
            } else {
                xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)
            }
        } else {
            xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)
        }
    }
}

/// Initialize a scope's fold context with harvested definitions, module-local tables, and Tier 2 macro specs.
pub fn xaf_build_fold_ctx_init(items: Val, is_mod: Val, file_topdefs: Val) -> Val {
    let (topdefs, mcnts) = xaf_collect_scope_defs(items, HashMap::new(), HashMap::new());
    let mod_locals = (if al_truthy(&(is_mod)) { xaf_put_str_list(map_keys(mcnts), topdefs) } else { None });
    let ftd = (if file_topdefs.is_none() { topdefs } else { file_topdefs });
    let fctx0 = vec![HashMap::new(), None, topdefs, mcnts, mod_locals, HashMap::new(), HashMap::new(), None, ftd];
    let t2_list = xaf_collect_t2_macros(items, topdefs, mcnts, fctx0, None);
    vec![HashMap::new(), t2_list, topdefs, mcnts, mod_locals, HashMap::new(), HashMap::new(), None, ftd]
}

/// Tier 1 Folding: when, unless, when-let, if-let
/// Check whether a `(progn ...)` branch can be spliced into `when`/`unless`/`when-let` without losing comments.
pub fn xaf_progn_unwrap_ok_p(nd: Val, it: Val, nb: Val, fctx: Val) -> Val {
    if al_eq(al_at(nd, 0), sym("list")) {
        if (xaf_list_head_low(nd) == "progn") {
            if pairp(tail(al_at(nd, 1))) {
                if al_truthy(&(xaf_core_unshadowed_p("progn", nb, fctx))) {
                    (
                        (!(al_truthy(&(xaf_item_has_cmts_p(head(al_at(nd, 1))))))) &&
                        ((xaf_strip_blank_triv(al_at(nd, 2), None)).is_none() && (xaf_item_eol(it).len() == 0))
                    )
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
    }
}

/// Tier 1 fold: rewrite `(if c body nil)` to `when` and `(if c nil body)` to `unless` with shrinkage/comment checks.
pub fn xaf_try_fold_if_t1(nd: Val, bound: Val) -> Val {
    let fctx = bound.get("__xaf_fold_ctx__");
    if (fctx.is_none() ||
        (!(al_eq(al_at(nd, 0), sym("list")))) ||
        (!(xaf_list_len(al_at(nd, 1)) == 4))) {
        (None, nd)
    } else {
        let items = al_at(nd, 1);
        let hd_it = head(items);
        let c_it = head(tail(items));
        let thn_it = nth(2, items);
        let els_it = nth(3, items);
        let thn_nd = xaf_item_node(thn_it);
        let els_nd = xaf_item_node(els_it);
        let thn_nil = (xaf_sym_low(thn_nd) == "nil");
        let els_nil = (xaf_sym_low(els_nd) == "nil");
        if ((!(xaf_sym_low(xaf_item_node(hd_it)) == "if")) ||
            al_truthy(&(xaf_item_has_cmts_p(hd_it))) ||
            (!(al_truthy(&(xaf_core_unshadowed_p("if", bound, fctx))))) ||
            (!(al_truthy(&(xaf_core_unshadowed_p("nil", bound, fctx)))))) {
            (None, nd)
        } else if (al_truthy(&(els_nil)) && (!al_truthy(&(thn_nil)))) {
            let tgt = xaf_t1_target("when", bound, fctx);
            if (tgt.is_none() || al_truthy(&(xaf_item_has_cmts_p(els_it)))) {
                (None, nd)
            } else {
                let body_its = if al_truthy(&(xaf_progn_unwrap_ok_p(thn_nd, thn_it, bound, fctx))) {
                    {
                        let pargs = tail(al_at(thn_nd, 1));
                        let plead = xaf_strip_blank_triv(xaf_item_triv(thn_it), None);
                        if plead.is_none() {
                            pargs
                        } else {
                            cons(xaf_prepend_triv_to_item(plead, head(pargs)), tail(pargs))
                        }
                    }
                } else {
                    vec![thn_it]
                };
                let res = xaf_mk_list_node(cons(xaf_mk_sym_item(tgt), cons(c_it, body_its)), al_at(nd, 2));
                if ((xaf_ast_node_count(res) < xaf_ast_node_count(nd)) &&
                    (xaf_cst_node_cmts(nd) == xaf_cst_node_cmts(res))) {
                    (true, res)
                } else {
                    (None, nd)
                }
            }
        } else if (al_truthy(&(thn_nil)) && (!al_truthy(&(els_nil)))) {
            let tgt = xaf_t1_target("unless", bound, fctx);
            if (tgt.is_none() || al_truthy(&(xaf_item_has_cmts_p(thn_it)))) {
                (None, nd)
            } else {
                let body_its = if al_truthy(&(xaf_progn_unwrap_ok_p(els_nd, els_it, bound, fctx))) {
                    {
                        let pargs = tail(al_at(els_nd, 1));
                        let plead = xaf_strip_blank_triv(xaf_item_triv(els_it), None);
                        if plead.is_none() {
                            pargs
                        } else {
                            cons(xaf_prepend_triv_to_item(plead, head(pargs)), tail(pargs))
                        }
                    }
                } else {
                    vec![els_it]
                };
                let res = xaf_mk_list_node(cons(xaf_mk_sym_item(tgt), cons(c_it, body_its)), al_at(nd, 2));
                if ((xaf_ast_node_count(res) < xaf_ast_node_count(nd)) &&
                    (xaf_cst_node_cmts(nd) == xaf_cst_node_cmts(res))) {
                    (true, res)
                } else {
                    (None, nd)
                }
            }
        } else {
            (None, nd)
        }
    }
}

/// Tier 1 fold: rewrite `(let ((v expr)) (if v then else))` to `when-let` or `if-let` when hygiene and comments hold.
pub fn xaf_try_fold_let_t1(nd: Val, bound: Val, flags: Val) -> Val {
    let fctx = bound.get("__xaf_fold_ctx__");
    if (fctx.is_none() ||
        (!(al_eq(al_at(nd, 0), sym("list")))) ||
        (!(xaf_list_len(al_at(nd, 1)) == 3))) {
        (None, nd)
    } else {
        let items = al_at(nd, 1);
        let hd_it = head(items);
        let bnds_it = head(tail(items));
        let body_it = nth(2, items);
        let bnds_nd = xaf_item_node(bnds_it);
        let body_nd = xaf_item_node(body_it);
        if ((!(xaf_sym_low(xaf_item_node(hd_it)) == "let")) ||
            (!(al_eq(al_at(bnds_nd, 0), sym("list")))) ||
            (!(xaf_list_len(al_at(bnds_nd, 1)) == 1)) ||
            (!(al_eq(al_at(body_nd, 0), sym("list")))) ||
            (!(xaf_list_len(al_at(body_nd, 1)) == 4)) ||
            (!(xaf_list_head_low(body_nd) == "if")) ||
            al_truthy(&(xaf_item_has_cmts_p(hd_it))) ||
            al_truthy(&(xaf_item_has_cmts_p(bnds_it))) ||
            (!(xaf_strip_blank_triv(al_at(bnds_nd, 2), None)).is_none()) ||
            (xaf_item_eol(body_it).len() > 0) ||
            (!(xaf_strip_blank_triv(al_at(body_nd, 2), None)).is_none()) ||
            (!(al_truthy(&(xaf_core_unshadowed_p("let", bound, fctx))))) ||
            (!(al_truthy(&(xaf_core_unshadowed_p("if", bound, fctx))))) ||
            (!(al_truthy(&(xaf_core_unshadowed_p("nil", bound, fctx)))))) {
            (None, nd)
        } else {
            let bi = head(al_at(bnds_nd, 1));
            let bnd_nd = xaf_item_node(bi);
            let v = xaf_bnd_plain_sym(bnd_nd);
            let if_its = al_at(body_nd, 1);
            let if_hd_it = head(if_its);
            let cond_it = head(tail(if_its));
            let thn_it = nth(2, if_its);
            let els_it = nth(3, if_its);
            let cond_sym = xaf_sym_low(xaf_item_node(cond_it));
            let thn_nd = xaf_item_node(thn_it);
            let els_nd = xaf_item_node(els_it);
            let thn_nil = (xaf_sym_low(thn_nd) == "nil");
            let els_nil = (xaf_sym_low(els_nd) == "nil");
            if (v.is_none() ||
                (!al_truthy(&(xaf_valid_macro_binder_p(v)))) ||
                al_truthy(&(xaf_binder_mod_unsafe_p(v, fctx))) ||
                (v == "if") ||
                (v == "let") ||
                (!(cond_sym == v)) ||
                al_truthy(&(xaf_item_has_cmts_p(if_hd_it))) ||
                al_truthy(&(xaf_item_has_cmts_p(cond_it)))) {
                (None, nd)
            } else {
                let nb = map_put(bound, v, true);
                let lhs_it = head(al_at(bnd_nd, 1));
                let rhs_it = head(tail(al_at(bnd_nd, 1)));
                let body_lead = xaf_strip_blank_triv(xaf_item_triv(body_it), None);
                if (al_truthy(&(els_nil)) && (!al_truthy(&(thn_nil)))) {
                    let tgt = xaf_t1_target("when-let", bound, fctx);
                    if (tgt.is_none() || al_truthy(&(xaf_item_has_cmts_p(els_it)))) {
                        (None, nd)
                    } else {
                        let (rchg, rhs2) = xaf_xform_node(xaf_item_node(rhs_it), bound, flags);
                        let bi2 = if al_truthy(&(rchg)) {
                            xaf_item_with_node(bi, xaf_mk_list_node(vec![lhs_it, xaf_item_with_node(rhs_it, rhs2)], al_at(bnd_nd, 2)))
                        } else {
                            bi
                        };
                        if al_truthy(&(xaf_progn_unwrap_ok_p(thn_nd, thn_it, nb, fctx))) {
                            let (pchg, pbody2) = xaf_xform_items(tail(al_at(thn_nd, 1)), nb, flags);
                            let lead = xaf_append(body_lead, xaf_strip_blank_triv(xaf_item_triv(thn_it), None));
                            let b_its = if lead.is_none() {
                                pbody2
                            } else {
                                cons(xaf_prepend_triv_to_item(lead, head(pbody2)), tail(pbody2))
                            };
                            let res = xaf_mk_list_node(cons(xaf_mk_sym_item(tgt), cons(bi2, b_its)), al_at(nd, 2));
                            let post_cnt = al_wrap((9 + al_wrap((xaf_ast_node_count(xaf_item_node(bi2)) + xaf_ast_node_count_items(pbody2, 0)))));
                            if ((xaf_ast_node_count(res) < post_cnt) && (xaf_cst_node_cmts(nd) == xaf_cst_node_cmts(res))) {
                                (true, res)
                            } else {
                                (None, nd)
                            }
                        } else {
                            let (tchg, thn2) = xaf_xform_node(thn_nd, nb, flags);
                            let thn_it2 = xaf_prepend_triv_to_item(body_lead, (if al_truthy(&(tchg)) { xaf_item_with_node(thn_it, thn2) } else { thn_it }));
                            let res = xaf_mk_list_node(vec![xaf_mk_sym_item(tgt), bi2, thn_it2], al_at(nd, 2));
                            let post_cnt = al_wrap((7 + al_wrap((xaf_ast_node_count(xaf_item_node(bi2)) + xaf_ast_node_count(thn2)))));
                            if ((!(xaf_sym_low(thn2) == "nil")) &&
                                (xaf_ast_node_count(res) < post_cnt) &&
                                (xaf_cst_node_cmts(nd) == xaf_cst_node_cmts(res))) {
                                (true, res)
                            } else {
                                (None, nd)
                            }
                        }
                    }
                } else if (!al_truthy(&(els_nil))) {
                    let tgt = xaf_t1_target("if-let", bound, fctx);
                    if (tgt.is_none() ||
                        al_truthy(&(xaf_mentions_sym(els_nd, v))) ||
                        al_truthy(&(xaf_has_user_mac_call_p(els_nd, bound)))) {
                        (None, nd)
                    } else {
                        let (rchg, rhs2) = xaf_xform_node(xaf_item_node(rhs_it), bound, flags);
                        let (tchg, thn2) = xaf_xform_node(thn_nd, nb, flags);
                        let (echg, els2) = xaf_xform_node(els_nd, nb, flags);
                        if ((xaf_sym_low(els2) == "nil") || al_truthy(&(xaf_mentions_sym(els2, v)))) {
                            (None, nd)
                        } else {
                            let bi2 = if al_truthy(&(rchg)) {
                                xaf_item_with_node(bi, xaf_mk_list_node(vec![lhs_it, xaf_item_with_node(rhs_it, rhs2)], al_at(bnd_nd, 2)))
                            } else {
                                bi
                            };
                            let thn_it2 = xaf_prepend_triv_to_item(body_lead, (if al_truthy(&(tchg)) { xaf_item_with_node(thn_it, thn2) } else { thn_it }));
                            let els_it2 = (if al_truthy(&(echg)) { xaf_item_with_node(els_it, els2) } else { els_it });
                            let res = xaf_mk_list_node(vec![xaf_mk_sym_item(tgt), bi2, thn_it2, els_it2], al_at(nd, 2));
                            let post_cnt = al_wrap((6 + al_wrap((xaf_ast_node_count(xaf_item_node(bi2)) + al_wrap((xaf_ast_node_count(thn2) + xaf_ast_node_count(els2)))))));
                            if ((xaf_ast_node_count(res) < post_cnt) && (xaf_cst_node_cmts(nd) == xaf_cst_node_cmts(res))) {
                                (true, res)
                            } else {
                                (None, nd)
                            }
                        }
                    }
                } else {
                    (None, nd)
                }
            }
        }
    }
}

/// Tier 2 Folding: Pure Template Macro Anti-Unification + Self-Certifying Round-Trip
/// menv = #(bound fctx gs-scope tloc)
/// mst  = #(pmap gsmap revgs)  (pmap maps param -> (cons nd bound))
/// Check whether a template literal symbol is shadowed by an in-scope auto-gensym binding.
pub fn xaf_gs_scope_collides_sym_p(sym_2: Val, gs_scope: Val, gsmap: Val) -> Val {
    if gs_scope.is_none() {
        None
    } else if (gsmap.get(head(gs_scope)) == sym_2) {
        true
    } else {
        xaf_gs_scope_collides_sym_p(sym_2, tail(gs_scope), gsmap)
    }
}

/// Check whether a matched macro argument references a local variable bound by an enclosing template gensym.
pub fn xaf_gs_scope_captured_by_arg_p(arg_nd: Val, gs_scope: Val, gsmap: Val) -> Val {
    if gs_scope.is_none() {
        None
    } else if al_truthy(&({
        let mapped = gsmap.get(head(gs_scope));
        (if (!mapped.is_none()) { xaf_mentions_sym(arg_nd, mapped) } else { None })
    })) {
        true
    } else {
        xaf_gs_scope_captured_by_arg_p(arg_nd, tail(gs_scope), gsmap)
    }
}

/// Match a template auto-gensym binder against a source symbol, enforcing a 1-to-1 bijection across bindings.
pub fn xaf_match_gs_binder(gs: Val, cand_nd: Val, gsmap: Val, revgs: Val, new_gs: Val) -> Val {
    if ((!al_truthy(&(xaf_is_sym_node(cand_nd)))) || al_truthy(&(xaf_list_mem_str(new_gs, gs)))) {
        (None, None, None, None)
    } else {
        let sym_2 = al_at(cand_nd, 2);
        if (!al_truthy(&(xaf_valid_macro_binder_p(sym_2)))) {
            (None, None, None, None)
        } else {
            let prev = gsmap.get(gs);
            if (!prev.is_none()) {
                if (prev == sym_2) {
                    (true, gsmap, revgs, cons(gs, new_gs))
                } else {
                    (None, None, None, None)
                }
            } else if revgs.contains_key(sym_2) {
                (None, None, None, None)
            } else {
                (true, map_put(gsmap, gs, sym_2), map_put(revgs, sym_2, gs), cons(gs, new_gs))
            }
        }
    }
}

/// Match a non-gensym template binder (plain, typed, or unquoted param) against a source binding LHS.
pub fn xaf_match_literal_binder_node(tlhs: Val, nlhs: Val, eval_menv: Val, mst: Val) -> Val {
    if (!xaf_unq_inner(tlhs).is_none()) {
        let name = xaf_sym_low(nlhs);
        let fctx = al_at(eval_menv, 1);
        if ((al_truthy(&(xaf_valid_macro_binder_p(name))) && (!al_truthy(&(xaf_has_trailing_hash_p(name))))) ||
            (al_eq(al_at(nlhs, 0), sym("list")) &&
                pairp(al_at(nlhs, 1)) &&
                pairp(tail(al_at(nlhs, 1))) &&
                al_truthy(&({
                    let pnm = xaf_param_lhs_sym(nlhs);
                    if al_truthy(&(xaf_valid_macro_binder_p(pnm))) {
                        (!al_truthy(&(xaf_has_trailing_hash_p(pnm))))
                    } else {
                        None
                    }
                })) &&
                al_truthy(&(xaf_t2_static_type_items_ok_p(tail(al_at(nlhs, 1)), fctx))) &&
                (al_at(fctx, 4)).is_none() &&
                (al_at(fctx, 7)).is_none() &&
                (map_keys(al_at(fctx, 5))).is_none() &&
                (map_keys(al_at(fctx, 6))).is_none())) {
            xaf_match_tmpl(tlhs, nlhs, eval_menv, mst, None)
        } else {
            None
        }
    } else if (al_eq(al_at(tlhs, 0), sym("list")) &&
        al_eq(al_at(nlhs, 0), sym("list")) &&
        pairp(al_at(tlhs, 1)) &&
        pairp(al_at(nlhs, 1)) &&
        (xaf_list_len(al_at(tlhs, 1)) == xaf_list_len(al_at(nlhs, 1)))) {
        let mst1 = xaf_match_tmpl(xaf_item_node(head(al_at(tlhs, 1))), xaf_item_node(head(al_at(nlhs, 1))), eval_menv, mst, None);
        if ((!mst1.is_none()) &&
            al_truthy(&(xaf_node_struct_eq_list(tail(al_at(tlhs, 1)), tail(al_at(nlhs, 1)))))) {
            mst1
        } else {
            None
        }
    } else {
        xaf_match_tmpl(tlhs, nlhs, eval_menv, mst, None)
    }
}

/// Unify `let`/`let*`/`par-let` binding lists between a Tier 2 template and candidate AST while updating scope.
pub fn xaf_match_let_bnds(titems: Val, nitems: Val, outer_menv: Val, cur_menv: Val, mst: Val, seq_p: Val, new_gs: Val, seen_par: Val) -> Val {
    if (titems.is_none() && nitems.is_none()) {
        let ogs = al_at(outer_menv, 2);
        let cbound = al_at(cur_menv, 0);
        let fctx = al_at(cur_menv, 1);
        let cgs = al_at(cur_menv, 2);
        let ctloc = al_at(cur_menv, 3);
        let fin_gs = (if al_truthy(&(seq_p)) { cgs } else { xaf_append(new_gs, ogs) });
        (mst, vec![cbound, fctx, fin_gs, ctloc])
    } else if (titems.is_none() || nitems.is_none()) {
        (None, None)
    } else {
        let tb = xaf_item_node(head(titems));
        let nb = xaf_item_node(head(nitems));
        if ((!(al_eq(al_at(tb, 0), sym("list")))) ||
            (!(al_eq(al_at(nb, 0), sym("list")))) ||
            (!(xaf_list_len(al_at(tb, 1)) == 2)) ||
            (!(xaf_list_len(al_at(nb, 1)) == 2))) {
            (None, None)
        } else {
            let tlhs = xaf_item_node(head(al_at(tb, 1)));
            let trhs = xaf_item_node(head(tail(al_at(tb, 1))));
            let nlhs = xaf_item_node(head(al_at(nb, 1)));
            let nrhs = xaf_item_node(head(tail(al_at(nb, 1))));
            let bnm = xaf_bnd_lhs_sym(nb);
            let fctx = al_at(cur_menv, 1);
            if ((!al_truthy(&(seq_p))) && (!bnm.is_none()) && seen_par.contains_key(bnm)) {
                (None, None)
            } else {
                let seen_par2 = (if (al_truthy(&(seq_p)) || bnm.is_none()) { seen_par } else { map_put(seen_par, bnm, true) });
                let eval_menv = (if al_truthy(&(seq_p)) { cur_menv } else { outer_menv });
                let mst1 = xaf_match_tmpl(trhs, nrhs, eval_menv, mst, None);
                if mst1.is_none() {
                    (None, None)
                } else {
                    let cbound = al_at(cur_menv, 0);
                    let cgs = al_at(cur_menv, 2);
                    let ctloc = al_at(cur_menv, 3);
                    if al_truthy(&(xaf_is_gs_node_p(tlhs))) {
                        let (ok2, g2, r2, ng2) = xaf_match_gs_binder(al_at(tlhs, 2), nlhs, al_at(mst1, 1), al_at(mst1, 2), new_gs);
                        if ok2.is_none() {
                            (None, None)
                        } else {
                            let mst2 = vec![al_at(mst1, 0), g2, r2];
                            let cbound2 = (if bnm.is_none() { cbound } else { map_put(cbound, bnm, true) });
                            let cgs2 = (if al_truthy(&(seq_p)) { cons(al_at(tlhs, 2), cgs) } else { cgs });
                            let cur2 = vec![cbound2, fctx, cgs2, ctloc];
                            xaf_match_let_bnds(tail(titems), tail(nitems), outer_menv, cur2, mst2, seq_p, ng2, seen_par2)
                        }
                    } else {
                        let tbnm = xaf_bnd_lhs_sym(tb);
                        if ((xaf_unq_inner(tlhs).is_none() &&
                                (!tbnm.is_none()) &&
                                al_truthy(&(xaf_binder_mod_unsafe_p(tbnm, fctx)))) ||
                            ((!xaf_unq_inner(tlhs).is_none()) &&
                                (!bnm.is_none()) &&
                                al_truthy(&(xaf_binder_mod_unsafe_p(bnm, fctx))))) {
                            (None, None)
                        } else {
                            let mst2 = xaf_match_literal_binder_node(tlhs, nlhs, eval_menv, mst1);
                            if mst2.is_none() {
                                (None, None)
                            } else {
                                let cbound2 = (if bnm.is_none() { cbound } else { map_put(cbound, bnm, true) });
                                let ctloc2 = if (xaf_unq_inner(tlhs).is_none() && (!tbnm.is_none())) {
                                    map_put(ctloc, tbnm, true)
                                } else {
                                    ctloc
                                };
                                let cur2 = vec![cbound2, fctx, cgs, ctloc2];
                                xaf_match_let_bnds(tail(titems), tail(nitems), outer_menv, cur2, mst2, seq_p, new_gs, seen_par2)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Unify `lambda`/`mv-let`/`bind` parameter lists between a Tier 2 template and candidate AST.
pub fn xaf_match_sym_binders(titems: Val, nitems: Val, outer_menv: Val, cur_menv: Val, mst: Val, new_gs: Val, seen_par: Val, allow_rest: Val) -> Val {
    if (titems.is_none() && nitems.is_none()) {
        let cbound = al_at(cur_menv, 0);
        let fctx = al_at(cur_menv, 1);
        let ctloc = al_at(cur_menv, 3);
        (mst, vec![cbound, fctx, xaf_append(new_gs, al_at(outer_menv, 2)), ctloc])
    } else if (titems.is_none() || nitems.is_none()) {
        (None, None)
    } else {
        let tn = xaf_item_node(head(titems));
        let nn = xaf_item_node(head(nitems));
        let t_rest = (if al_truthy(&(xaf_is_sym_node(tn))) { (al_at(tn, 2) == "&rest") } else { None });
        let n_rest = (if al_truthy(&(xaf_is_sym_node(nn))) { (al_at(nn, 2) == "&rest") } else { None });
        if (al_truthy(&(t_rest)) || al_truthy(&(n_rest))) {
            if (al_truthy(&(allow_rest)) &&
                al_truthy(&(t_rest)) &&
                al_truthy(&(n_rest)) &&
                pairp(tail(titems)) &&
                tail(tail(titems)).is_none() &&
                pairp(tail(nitems)) &&
                tail(tail(nitems)).is_none()) {
                xaf_match_sym_binders(tail(titems), tail(nitems), outer_menv, cur_menv, mst, new_gs, seen_par, None)
            } else {
                (None, None)
            }
        } else {
            let bnm = xaf_param_lhs_sym(nn);
            let cbound = al_at(cur_menv, 0);
            let fctx = al_at(cur_menv, 1);
            let cgs = al_at(cur_menv, 2);
            let ctloc = al_at(cur_menv, 3);
            if ((!bnm.is_none()) && seen_par.contains_key(bnm)) {
                (None, None)
            } else {
                let seen_par2 = (if bnm.is_none() { seen_par } else { map_put(seen_par, bnm, true) });
                if al_truthy(&(xaf_is_gs_node_p(tn))) {
                    let (ok1, g1, r1, ng1) = xaf_match_gs_binder(al_at(tn, 2), nn, al_at(mst, 1), al_at(mst, 2), new_gs);
                    if ok1.is_none() {
                        (None, None)
                    } else {
                        let mst1 = vec![al_at(mst, 0), g1, r1];
                        let cbound2 = (if bnm.is_none() { cbound } else { map_put(cbound, bnm, true) });
                        let cur2 = vec![cbound2, fctx, cgs, ctloc];
                        xaf_match_sym_binders(tail(titems), tail(nitems), outer_menv, cur2, mst1, ng1, seen_par2, allow_rest)
                    }
                } else {
                    let tbnm = xaf_param_lhs_sym(tn);
                    if ((xaf_unq_inner(tn).is_none() &&
                            (!tbnm.is_none()) &&
                            al_truthy(&(xaf_binder_mod_unsafe_p(tbnm, fctx)))) ||
                        ((!xaf_unq_inner(tn).is_none()) &&
                            (!bnm.is_none()) &&
                            al_truthy(&(xaf_binder_mod_unsafe_p(bnm, fctx))))) {
                        (None, None)
                    } else {
                        let mst1 = xaf_match_literal_binder_node(tn, nn, outer_menv, mst);
                        if mst1.is_none() {
                            (None, None)
                        } else {
                            let cbound2 = (if bnm.is_none() { cbound } else { map_put(cbound, bnm, true) });
                            let ctloc2 = if (xaf_unq_inner(tn).is_none() && (!tbnm.is_none())) {
                                map_put(ctloc, tbnm, true)
                            } else {
                                ctloc
                            };
                            let cur2 = vec![cbound2, fctx, cgs, ctloc2];
                            xaf_match_sym_binders(tail(titems), tail(nitems), outer_menv, cur2, mst1, new_gs, seen_par2, allow_rest)
                        }
                    }
                }
            }
        }
    }
}

/// Unify `case` clauses between a Tier 2 template and candidate AST.
pub fn xaf_match_case_cls(tcls: Val, ncls: Val, menv: Val, mst: Val) -> Val {
    if (tcls.is_none() && ncls.is_none()) {
        mst
    } else if (tcls.is_none() || ncls.is_none()) {
        None
    } else {
        let tc = xaf_item_node(head(tcls));
        let nc = xaf_item_node(head(ncls));
        if ((!(al_eq(al_at(tc, 0), sym("list")))) ||
            (!(al_eq(al_at(nc, 0), sym("list")))) ||
            (al_at(tc, 1)).is_none() ||
            (al_at(nc, 1)).is_none() ||
            (!(xaf_list_len(al_at(tc, 1)) == xaf_list_len(al_at(nc, 1))))) {
            None
        } else {
            let ttag = xaf_item_node(head(al_at(tc, 1)));
            let ntag = xaf_item_node(head(al_at(nc, 1)));
            let tbody = tail(al_at(tc, 1));
            let nbody = tail(al_at(nc, 1));
            let mst1 = (if (!xaf_unq_inner(ttag).is_none()) { xaf_match_tmpl(ttag, ntag, menv, mst, None) } else { (if (al_truthy(&(xaf_t2_quote_literal_ok_p(ttag))) && al_truthy(&(xaf_node_struct_eq(ttag, ntag)))) { mst } else { None }) });
            if mst1.is_none() {
                None
            } else {
                let mst2 = xaf_match_tmpl_items(tbody, nbody, menv, mst1);
                if mst2.is_none() {
                    None
                } else {
                    xaf_match_case_cls(tail(tcls), tail(ncls), menv, mst2)
                }
            }
        }
    }
}

/// Unify `match`/`recv-match` clauses between a Tier 2 template and candidate AST, binding pattern vars.
pub fn xaf_match_match_cls(tcls: Val, ncls: Val, menv: Val, mst: Val, is_recv: Val) -> Val {
    if (tcls.is_none() && ncls.is_none()) {
        mst
    } else if (tcls.is_none() || ncls.is_none()) {
        None
    } else {
        let tc = xaf_item_node(head(tcls));
        let nc = xaf_item_node(head(ncls));
        if ((!(al_eq(al_at(tc, 0), sym("list")))) ||
            (!(al_eq(al_at(nc, 0), sym("list")))) ||
            (al_at(tc, 1)).is_none() ||
            (al_at(nc, 1)).is_none() ||
            (tail(al_at(tc, 1))).is_none() ||
            (tail(al_at(nc, 1))).is_none() ||
            (!(xaf_list_len(al_at(tc, 1)) == xaf_list_len(al_at(nc, 1))))) {
            None
        } else {
            let tpat = xaf_item_node(head(al_at(tc, 1)));
            let npat = xaf_item_node(head(al_at(nc, 1)));
            let trest = tail(al_at(tc, 1));
            let nrest = tail(al_at(nc, 1));
            let fctx = al_at(menv, 1);
            let is_after = if al_truthy(&(is_recv)) {
                (
                    al_eq(al_at(tpat, 0), sym("list")) &&
                    (pairp(al_at(tpat, 1)) && (xaf_sym_low(xaf_item_node(head(al_at(tpat, 1)))) == ":after"))
                )
            } else {
                None
            };
            if ((!al_truthy(&(is_after))) &&
                ((!(al_truthy(&(xaf_pat_binders_mod_ok_p(tpat, fctx))))) ||
                    (!(al_truthy(&(xaf_pat_binders_mod_ok_p(npat, fctx))))))) {
                None
            } else {
                let mst1 = xaf_match_tmpl(tpat, npat, menv, mst, None);
                if mst1.is_none() {
                    None
                } else {
                    let bmenv = if al_truthy(&(is_after)) {
                        menv
                    } else {
                        vec![
                            xaf_bind_pat_vars(npat, al_at(menv, 0)),
                            fctx,
                            al_at(menv, 2),
                            xaf_bind_pat_vars(tpat, al_at(menv, 3))
                        ]
                    };
                    let mst2 = xaf_match_tmpl_items(trest, nrest, bmenv, mst1);
                    if mst2.is_none() {
                        None
                    } else {
                        xaf_match_match_cls(tail(tcls), tail(ncls), menv, mst2, is_recv)
                    }
                }
            }
        }
    }
}

/// Sequentially unify corresponding items of a template list and candidate list.
pub fn xaf_match_tmpl_items(titems: Val, nitems: Val, menv: Val, mst: Val) -> Val {
    if (titems.is_none() && nitems.is_none()) {
        mst
    } else if (titems.is_none() || nitems.is_none()) {
        None
    } else {
        let mst1 = xaf_match_tmpl(xaf_item_node(head(titems)), xaf_item_node(head(nitems)), menv, mst, None);
        if mst1.is_none() {
            None
        } else {
            xaf_match_tmpl_items(tail(titems), tail(nitems), menv, mst1)
        }
    }
}

/// Anti-unify a Tier 2 macro template against a candidate CST node with capture, purity, and shadowing guards.
pub fn xaf_match_tmpl(tnd: Val, nd: Val, menv: Val, mst: Val, is_head: Val) -> Val {
    let unq = xaf_unq_inner(tnd);
    let bound = al_at(menv, 0);
    let fctx = al_at(menv, 1);
    let gs_scope = al_at(menv, 2);
    let tloc = al_at(menv, 3);
    if (!unq.is_none()) {
        let p = al_at(unq, 2);
        let pmap = al_at(mst, 0);
        let gsmap = al_at(mst, 1);
        let revgs = al_at(mst, 2);
        if (al_truthy(&(xaf_gs_scope_captured_by_arg_p(nd, gs_scope, gsmap))) ||
            ((!gs_scope.is_none()) && al_truthy(&(xaf_has_user_mac_call_p(nd, bound))))) {
            None
        } else if pmap.contains_key(p) {
            let prev = pmap.get(p);
            if (al_truthy(&(xaf_node_struct_eq(head(prev), nd))) &&
                al_truthy(&(xaf_expr_pure_p(head(prev), tail(prev), fctx))) &&
                al_truthy(&(xaf_expr_pure_p(nd, bound, fctx)))) {
                mst
            } else {
                None
            }
        } else {
            vec![map_put(pmap, p, cons(nd, bound)), gsmap, revgs]
        }
    } else {
        let tk = al_at(tnd, 0);
        let nk = al_at(nd, 0);
        if (!(al_eq(tk, nk))) {
            None
        } else if al_eq(tk, sym("atom")) {
            let gsmap = al_at(mst, 1);
            if al_truthy(&(xaf_is_gs_node_p(tnd))) {
                let gs = al_at(tnd, 2);
                if (al_truthy(&(xaf_list_mem_str(gs_scope, gs))) &&
                    al_truthy(&(xaf_is_sym_node(nd))) &&
                    ((!al_truthy(&(is_head))) || (!(al_truthy(&(xaf_is_core_sym_p(al_at(nd, 2))))))) &&
                    (al_at(nd, 2) == gsmap.get(gs))) {
                    mst
                } else {
                    None
                }
            } else if al_truthy(&(xaf_has_trailing_hash_node_p(tnd))) {
                None
            } else if al_truthy(&(xaf_is_sym_node(tnd))) {
                let sym_2 = al_at(tnd, 2);
                if (al_truthy(&(xaf_is_sym_node(nd))) &&
                    (sym_2 == al_at(nd, 2)) &&
                    (!(al_truthy(&(xaf_gs_scope_collides_sym_p(sym_2, gs_scope, gsmap))))) &&
                    ((!al_truthy(&(is_head))) || bound.get(sym_2).is_none() || tloc.contains_key(sym_2)) &&
                    (tloc.contains_key(sym_2) || (!(al_truthy(&(xaf_tmpl_sym_mod_unsafe_p(sym_2, fctx))))))) {
                    mst
                } else {
                    None
                }
            } else {
                if ((!al_truthy(&(xaf_is_sym_node(nd)))) && (al_at(tnd, 2) == al_at(nd, 2))) {
                    mst
                } else {
                    None
                }
            }
        } else if al_eq(tk, sym("quote")) {
            if ((al_at(tnd, 1) == "'") &&
                al_truthy(&(xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(tnd, 2))))) &&
                al_truthy(&(xaf_node_struct_eq(tnd, nd)))) {
                mst
            } else {
                None
            }
        } else if al_eq(tk, sym("list")) {
            let tits = al_at(tnd, 1);
            let nits = al_at(nd, 1);
            if (tits.is_none() && nits.is_none()) {
                mst
            } else if (tits.is_none() || nits.is_none()) {
                None
            } else {
                let tlen = xaf_list_len(tits);
                if (!(tlen == xaf_list_len(nits))) {
                    None
                } else {
                    let thd = xaf_item_node(head(tits));
                    let nhd = xaf_item_node(head(nits));
                    let thn = xaf_sym_low(thd);
                    if (thn == "quote") {
                        if ((tlen == 2) &&
                            al_truthy(&(xaf_core_unshadowed_p("quote", bound, fctx))) &&
                            al_truthy(&(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(tits)))))) &&
                            al_truthy(&(xaf_node_struct_eq(tnd, nd)))) {
                            mst
                        } else {
                            None
                        }
                    } else {
                        let mst1 = xaf_match_tmpl(thd, nhd, menv, mst, true);
                        if mst1.is_none() {
                            None
                        } else if (((thn == "let") ||
                                (thn == "let*") ||
                                ((thn == "par-let") &&
                                    (tlen >= 3) &&
                                    al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) &&
                                    al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) &&
                                    al_truthy(&(xaf_all_bnds_valid_p(al_at(xaf_item_node(head(tail(tits))), 1)))) &&
                                    al_truthy(&(xaf_all_bnds_valid_p(al_at(xaf_item_node(head(tail(nits))), 1)))))) &&
                            (tlen >= 3) &&
                            al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) &&
                            al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) &&
                            al_truthy(&(xaf_core_unshadowed_p(thn, bound, fctx)))) {
                            let (mst2, bmenv) = xaf_match_let_bnds(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), menv, menv, mst1, (thn == "let*"), None, HashMap::new());
                            if mst2.is_none() {
                                None
                            } else {
                                xaf_match_tmpl_items(tail(tail(tits)), tail(tail(nits)), bmenv, mst2)
                            }
                        } else if ((thn == "lambda") &&
                            (tlen >= 3) &&
                            al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) &&
                            al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) &&
                            al_truthy(&(xaf_core_unshadowed_p("lambda", bound, fctx)))) {
                            let (lhdr_t, lbody_t) = xaf_skip_lambda_header(tail(tail(tits)));
                            let (lhdr_n, lbody_n) = xaf_skip_lambda_header(tail(tail(nits)));
                            if (!(al_truthy(&(xaf_node_struct_eq_list(lhdr_t, lhdr_n))))) {
                                None
                            } else {
                                let (mst2, bmenv) = xaf_match_sym_binders(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), menv, menv, mst1, None, HashMap::new(), true);
                                if mst2.is_none() {
                                    None
                                } else {
                                    xaf_match_tmpl_items(lbody_t, lbody_n, bmenv, mst2)
                                }
                            }
                        } else if (((thn == "mv-let") || (thn == "bind")) &&
                            (tlen >= 4) &&
                            al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) &&
                            al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) &&
                            al_truthy(&(xaf_core_unshadowed_p(thn, bound, fctx)))) {
                            let mst2 = xaf_match_tmpl(xaf_item_node(nth(2, tits)), xaf_item_node(nth(2, nits)), menv, mst1, None);
                            if mst2.is_none() {
                                None
                            } else {
                                let (mst3, bmenv) = xaf_match_sym_binders(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), menv, menv, mst2, None, HashMap::new(), None);
                                if mst3.is_none() {
                                    None
                                } else {
                                    xaf_match_tmpl_items(tail(tail(tail(tits))), tail(tail(tail(nits))), bmenv, mst3)
                                }
                            }
                        } else if ((thn == "case") && (tlen >= 2) && al_truthy(&(xaf_core_unshadowed_p("case", bound, fctx)))) {
                            let mst2 = xaf_match_tmpl(xaf_item_node(head(tail(tits))), xaf_item_node(head(tail(nits))), menv, mst1, None);
                            if mst2.is_none() {
                                None
                            } else {
                                xaf_match_case_cls(tail(tail(tits)), tail(tail(nits)), menv, mst2)
                            }
                        } else if ((thn == "match") && (tlen >= 2) && al_truthy(&(xaf_core_unshadowed_p("match", bound, fctx)))) {
                            let mst2 = xaf_match_tmpl(xaf_item_node(head(tail(tits))), xaf_item_node(head(tail(nits))), menv, mst1, None);
                            if mst2.is_none() {
                                None
                            } else {
                                xaf_match_match_cls(tail(tail(tits)), tail(tail(nits)), menv, mst2, None)
                            }
                        } else if ((thn == "recv-match") && al_truthy(&(xaf_core_unshadowed_p("recv-match", bound, fctx)))) {
                            xaf_match_match_cls(tail(tits), tail(nits), menv, mst1, true)
                        } else {
                            xaf_match_tmpl_items(tail(tits), tail(nits), menv, mst1)
                        }
                    }
                }
            }
        } else {
            None
        }
    }
}

/// Instantiate every item of a template list for round-trip certification.
pub fn xaf_inst_tmpl_items(titems: Val, pmap: Val, gsmap: Val, acc: Val) -> Val {
    if titems.is_none() {
        reverse(acc)
    } else {
        let nd2 = xaf_inst_tmpl(xaf_item_node(head(titems)), pmap, gsmap);
        xaf_inst_tmpl_items(tail(titems), pmap, gsmap, cons(xaf_mk_item(None, nd2, ""), acc))
    }
}

/// Re-expand a matched Tier 2 template with its captured arguments and gensyms to certify structural equality.
pub fn xaf_inst_tmpl(tnd: Val, pmap: Val, gsmap: Val) -> Val {
    let unq = xaf_unq_inner(tnd);
    if (!unq.is_none()) {
        head(pmap.get(al_at(unq, 2)))
    } else {
        let k = al_at(tnd, 0);
        if al_eq(k, sym("atom")) {
            if al_truthy(&(xaf_is_gs_node_p(tnd))) {
                let mapped = gsmap.get(al_at(tnd, 2));
                vec![sym("atom"), mapped, mapped, -1, -1, -1, true]
            } else {
                tnd
            }
        } else if al_eq(k, sym("quote")) {
            tnd
        } else if al_eq(k, sym("list")) {
            if (xaf_list_head_low(tnd) == "quote") {
                tnd
            } else {
                xaf_mk_list_node(xaf_inst_tmpl_items(al_at(tnd, 1), pmap, gsmap, None), None)
            }
        } else {
            tnd
        }
    }
}

/// Assemble the ordered macro call argument items from a matched parameter map.
pub fn xaf_build_t2_args(params: Val, pmap: Val, acc: Val) -> Val {
    if params.is_none() {
        (true, reverse(acc))
    } else {
        let p = head(params);
        if (!pmap.contains_key(p)) {
            (None, None)
        } else {
            xaf_build_t2_args(tail(params), pmap, cons(xaf_mk_item(None, head(pmap.get(p)), ""), acc))
        }
    }
}

/// Core Tier 2 macro-folding matcher that checks shadowing, opaque imports, hygiene, AST shrinkage, comment preservation, and round-trip structural equality.
pub fn xaf_try_one_t2_core(spec: Val, nd: Val, bound: Val, fctx: Val, skip_tmpl_int: Val, file_has_int: Val, site_has_cmts: Val, known_sz: Val) -> Val {
    let m_raw = al_at(spec, 0);
    let m_low = al_at(spec, 1);
    let params = al_at(spec, 2);
    let tmpl = al_at(spec, 3);
    if ((!bound.get(m_low).is_none()) ||
        al_truthy(&(xaf_tim_shadowed_p(m_low, bound))) ||
        al_truthy(&(al_at(fctx, 7))) ||
        al_truthy(&(xaf_t1_uses_name_p(al_at(fctx, 0), m_low))) ||
        (al_at(fctx, 5)).contains_key(m_low)) {
        (None, None, 0)
    } else {
        let em = HashMap::new();
        let menv0 = vec![bound, fctx, None, em];
        let mst0 = vec![em, em, em];
        let mst = xaf_match_tmpl(tmpl, nd, menv0, mst0, None);
        if (mst.is_none() ||
            al_truthy(&(xaf_has_user_mac_call_p(tmpl, bound))) ||
            ((!al_truthy(&(skip_tmpl_int))) && al_truthy(&(xaf_has_internal_sym_loop(vec![tmpl]))))) {
            (None, None, 0)
        } else {
            let pmap = al_at(mst, 0);
            let gsmap = al_at(mst, 1);
            let (oka, arg_its) = xaf_build_t2_args(params, pmap, None);
            if (oka.is_none() ||
                (al_truthy(&(file_has_int)) && al_truthy(&(xaf_items_have_internal_sym_p(arg_its))))) {
                (None, None, 0)
            } else {
                let old_cnt = (if (known_sz > 0) { known_sz } else { xaf_ast_node_count(nd) });
                let new_cnt = al_wrap((2 + xaf_ast_node_count_items(arg_its, 0)));
                if (!(new_cnt < old_cnt)) {
                    (None, None, 0)
                } else {
                    let call_nd = xaf_mk_list_node(cons(xaf_mk_sym_item(m_raw), arg_its), al_at(nd, 2));
                    if (al_truthy(&(site_has_cmts)) &&
                        al_truthy(&(xaf_cst_has_cmts_p(nd))) &&
                        (!(xaf_cst_node_cmts(nd) == xaf_cst_node_cmts(call_nd)))) {
                        (None, None, 0)
                    } else {
                        let inst = xaf_inst_tmpl(tmpl, pmap, gsmap);
                        if al_truthy(&(xaf_node_struct_eq(inst, nd))) {
                            (true, call_nd, new_cnt)
                        } else {
                            (None, None, 0)
                        }
                    }
                }
            }
        }
    }
}

/// Attempt to fold a CST node with one Tier 2 macro spec and verify round-trip equality, shrinkage, and comments.
pub fn xaf_try_one_t2(spec: Val, nd: Val, bound: Val, fctx: Val) -> Val {
    xaf_try_one_t2_core(spec, nd, bound, fctx, None, true, true, 0)
}

/// Try all candidate Tier 2 macros against a node and pick the smallest valid fold.
pub fn xaf_try_fold_t2_loop(specs: Val, nd: Val, bound: Val, fctx: Val, discovery_p: Val, best_nd: Val, best_cnt: Val) -> Val {
    if specs.is_none() {
        if best_nd.is_none() {
            (None, nd)
        } else {
            (true, best_nd)
        }
    } else {
        let spec = head(specs);
        if (al_truthy(&(discovery_p)) && al_truthy(&(xaf_disc_captures_bound_p(al_at(spec, 4), bound)))) {
            xaf_try_fold_t2_loop(tail(specs), nd, bound, fctx, discovery_p, best_nd, best_cnt)
        } else {
            let (ok, cand, cnt) = xaf_try_one_t2(spec, nd, bound, fctx);
            if (al_truthy(&(ok)) && (best_nd.is_none() || (cnt < best_cnt))) {
                xaf_try_fold_t2_loop(tail(specs), nd, bound, fctx, discovery_p, cand, cnt)
            } else {
                xaf_try_fold_t2_loop(tail(specs), nd, bound, fctx, discovery_p, best_nd, best_cnt)
            }
        }
    }
}

/// Entry point attempting Tier 2 macro folding on a list node when a fold context is active.
pub fn xaf_try_fold_t2(nd: Val, bound: Val, discovery_p: Val) -> Val {
    let fctx = bound.get("__xaf_fold_ctx__");
    if (fctx.is_none() || (!(al_eq(al_at(nd, 0), sym("list")))) || (al_at(fctx, 1)).is_none()) {
        (None, nd)
    } else {
        xaf_try_fold_t2_loop(al_at(fctx, 1), nd, bound, fctx, discovery_p, None, 0)
    }
}

/// Finalize a transformed list node and optionally run Tier 2 macro folding when enabled.
pub fn xaf_finish_list_node(chg: Val, items: Val, trail: Val, orig: Val, bound: Val, flags: Val) -> Val {
    let cur = (if al_truthy(&(chg)) { xaf_mk_list_node(items, trail) } else { orig });
    if (al_truthy(&(al_at(flags, 4))) && (!(al_truthy(&(al_at(flags, 5)))))) {
        let (fchg, fnd) = xaf_try_fold_t2(cur, bound, None);
        if al_truthy(&(fchg)) {
            (true, fnd)
        } else {
            (chg, cur)
        }
    } else {
        (chg, cur)
    }
}

/// ->> steps: a symbol-headed step is never macro-expanded by the expander, so only
/// transform its arguments, never the step node itself (no fold of the step head).
pub fn xaf_xform_thread_steps(items: Val, bound: Val, flags: Val, acc: Val, any_chg: Val) -> Val {
    if items.is_none() {
        (any_chg, reverse(acc))
    } else {
        let it = head(items);
        let snd = xaf_item_node(it);
        if (al_eq(al_at(snd, 0), sym("list")) &&
            pairp(al_at(snd, 1)) &&
            al_truthy(&(xaf_is_sym_node(xaf_item_node(head(al_at(snd, 1))))))) {
            let (chg, args2) = xaf_xform_items(tail(al_at(snd, 1)), bound, flags);
            let it2 = if al_truthy(&(chg)) {
                xaf_item_with_node(it, xaf_mk_list_node(cons(head(al_at(snd, 1)), args2), al_at(snd, 2)))
            } else {
                it
            };
            xaf_xform_thread_steps(tail(items), bound, flags, cons(it2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
        } else {
            let (chg, nd2) = xaf_xform_node(snd, bound, flags);
            let it2 = (if al_truthy(&(chg)) { xaf_item_with_node(it, nd2) } else { it });
            xaf_xform_thread_steps(tail(items), bound, flags, cons(it2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
        }
    }
}

/// Transform siblings bottom-up, then reverse the rebuilt list after the first edit.
// local
fn xaf_xform_items_changed(items: Vec<Vec<Val>>, bound: HashMap<Val, Val>, flags: Vec<Val>, acc: Vec<Vec<Val>>) -> Val {
    if items.is_none() {
        (true, reverse(acc))
    } else {
        let it = head(items);
        let nd = xaf_item_node(it);
        if al_eq(al_at(nd, 0), sym("list")) {
            let (chg, nd2) = xaf_xform_node(nd, bound, flags);
            xaf_xform_items_changed(tail(items), bound, flags, cons((if al_truthy(&(chg)) { xaf_item_with_node(it, nd2) } else { it }), acc))
        } else {
            xaf_xform_items_changed(tail(items), bound, flags, cons(it, acc))
        }
    }
}

/// Copy only the prefix that precedes an actual rewrite.
// local
fn xaf_xform_items_prefix(items: Vec<Vec<Val>>, n: i64, acc: Vec<Vec<Val>>) -> Vec<Vec<Val>> {
    if (n == 0) {
        acc
    } else {
        xaf_xform_items_prefix(tail(items), al_wrap((n - 1)), cons(head(items), acc))
    }
}

/// Scan unchanged siblings without allocating; only list nodes are transformable.
// local
fn xaf_xform_items_loop(items: Vec<Vec<Val>>, bound: HashMap<Val, Val>, flags: Vec<Val>, orig: Vec<Vec<Val>>, n: i64) -> Val {
    if items.is_none() {
        (None, orig)
    } else {
        let it = head(items);
        let nd = xaf_item_node(it);
        if al_eq(al_at(nd, 0), sym("list")) {
            let (chg, nd2) = xaf_xform_node(nd, bound, flags);
            if al_truthy(&(chg)) {
                xaf_xform_items_changed(tail(items), bound, flags, cons(xaf_item_with_node(it, nd2), xaf_xform_items_prefix(orig, n, None)))
            } else {
                xaf_xform_items_loop(tail(items), bound, flags, orig, al_wrap((n + 1)))
            }
        } else {
            xaf_xform_items_loop(tail(items), bound, flags, orig, al_wrap((n + 1)))
        }
    }
}

/// Transform siblings under one lexical scope, sharing the input list when no node changed.
// local
fn xaf_xform_items(items: Vec<Vec<Val>>, bound: HashMap<Val, Val>, flags: Vec<Val>) -> Val {
    xaf_xform_items_loop(items, bound, flags, items, 0)
}

/// Recognize function definition heads (`def`, `defun`, `def-`, `defun-local`).
pub fn xaf_defun_head_p(name: Val) -> Val {
    ((name == "def") || ((name == "defun") || ((name == "def-") || (name == "defun-local"))))
}

/// Transform top-level or direct `(module ...)` declaration items, preserving `(type ...)` aliases untouched.
pub fn xaf_xform_decl_items(items: Val, bound: Val, flags: Val, acc: Val, any_chg: Val) -> Val {
    if items.is_none() {
        (any_chg, reverse(acc))
    } else {
        let it = head(items);
        let nd = xaf_item_node(it);
        if (xaf_list_head_low(nd) == "type") {
            xaf_xform_decl_items(tail(items), bound, flags, cons(it, acc), any_chg)
        } else {
            let (chg, nd2) = xaf_xform_node(nd, bound, flags);
            let it2 = (if al_truthy(&(chg)) { xaf_item_with_node(it, nd2) } else { it });
            xaf_xform_decl_items(tail(items), bound, flags, cons(it2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
        }
    }
}

/// Transform top-level or module items in source order, updating the fold context at each `import`.
pub fn xaf_xform_scope_items(items: Val, bound: Val, flags: Val, mmods: Val, mexports: Val, aconf: Val, acc: Val, any_chg: Val) -> Val {
    if items.is_none() {
        (any_chg, reverse(acc))
    } else {
        let it = head(items);
        let nd = xaf_item_node(it);
        let name = xaf_list_head_low(nd);
        if (name == "import") {
            let fctx2 = xaf_apply_import_to_fctx(nd, bound.get("__xaf_fold_ctx__"), mmods, mexports, aconf);
            let b2 = map_put(bound, "__xaf_fold_ctx__", fctx2);
            xaf_xform_scope_items(tail(items), b2, flags, mmods, mexports, aconf, cons(it, acc), any_chg)
        } else if (name == "type") {
            xaf_xform_scope_items(tail(items), bound, flags, mmods, mexports, aconf, cons(it, acc), any_chg)
        } else if (al_truthy(&(al_at(flags, 5))) && (!al_truthy(&(xaf_defun_head_p(name))))) {
            xaf_xform_scope_items(tail(items), bound, flags, mmods, mexports, aconf, cons(it, acc), any_chg)
        } else {
            let (chg, nd2) = xaf_xform_node(nd, bound, flags);
            let it2 = (if al_truthy(&(chg)) { xaf_item_with_node(it, nd2) } else { it });
            xaf_xform_scope_items(tail(items), bound, flags, mmods, mexports, aconf, cons(it2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
        }
    }
}

/// Transform RHS expressions of `let`/`let*`/`par-let` bindings under the appropriate parallel or sequential scope.
pub fn xaf_xform_let_bnds(bitems: Val, eval_bound: Val, cur_bound: Val, seq_p: Val, flags: Val, acc: Val, any_chg: Val) -> Val {
    if bitems.is_none() {
        (any_chg, reverse(acc), cur_bound)
    } else {
        let bi = head(bitems);
        let bnd = xaf_item_node(bi);
        if (al_eq(al_at(bnd, 0), sym("list")) &&
            al_truthy(&({
                let bs = al_at(bnd, 1);
                (pairp(bs) && (pairp(tail(bs)) && tail(tail(bs)).is_none()))
            }))) {
            let bs = al_at(bnd, 1);
            let lhs_it = head(bs);
            let rhs_it = head(tail(bs));
            let lhs_nd = xaf_item_node(lhs_it);
            let rhs_nd = xaf_item_node(rhs_it);
            let nm = (if al_truthy(&(xaf_is_sym_node(lhs_nd))) { al_at(lhs_nd, 2) } else { (if (al_eq(al_at(lhs_nd, 0), sym("list")) &&
                pairp(al_at(lhs_nd, 1)) &&
                al_truthy(&(xaf_is_sym_node(xaf_item_node(head(al_at(lhs_nd, 1))))))) { al_at(xaf_item_node(head(al_at(lhs_nd, 1))), 2) } else { None }) });
            let tag = if (al_eq(al_at(lhs_nd, 0), sym("list")) && al_truthy(&(xaf_lhs_is_uniq_p(lhs_nd, cur_bound)))) {
                sym("uniq")
            } else {
                true
            };
            let eb = (if al_truthy(&(seq_p)) { cur_bound } else { eval_bound });
            let nb = (if nm.is_none() { cur_bound } else { map_put(cur_bound, nm, tag) });
            if al_eq(al_at(rhs_nd, 0), sym("list")) {
                let (chg, rhs2) = xaf_xform_node(rhs_nd, eb, flags);
                let bi2 = if al_truthy(&(chg)) {
                    xaf_item_with_node(bi, xaf_mk_list_node(vec![lhs_it, xaf_item_with_node(rhs_it, rhs2)], al_at(bnd, 2)))
                } else {
                    bi
                };
                xaf_xform_let_bnds(tail(bitems), eval_bound, nb, seq_p, flags, cons(bi2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
            } else {
                xaf_xform_let_bnds(tail(bitems), eval_bound, nb, seq_p, flags, cons(bi, acc), any_chg)
            }
        } else {
            xaf_xform_let_bnds(tail(bitems), eval_bound, cur_bound, seq_p, flags, cons(bi, acc), any_chg)
        }
    }
}

/// Transform clause expressions, skipping the literal key in `case` but visiting the test in `cond`.
// local
fn xaf_xform_clauses(keep_key: bool, cls: Vec<Vec<Val>>, bound: HashMap<Val, Val>, flags: Vec<Val>, acc: Vec<Vec<Val>>, any_chg: bool) -> Val {
    if cls.is_none() {
        (any_chg, reverse(acc))
    } else {
        let ci = head(cls);
        let cnd = xaf_item_node(ci);
        if (al_eq(al_at(cnd, 0), sym("list")) && ((!al_truthy(&(keep_key))) || pairp(al_at(cnd, 1)))) {
            let items = al_at(cnd, 1);
            let (chg, body) = xaf_xform_items((if al_truthy(&(keep_key)) { tail(items) } else { items }), bound, flags);
            let ci2 = if al_truthy(&(chg)) {
                xaf_item_with_node(ci, xaf_mk_list_node((if al_truthy(&(keep_key)) { cons(head(items), body) } else { body }), al_at(cnd, 2)))
            } else {
                ci
            };
            xaf_xform_clauses(keep_key, tail(cls), bound, flags, cons(ci2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
        } else {
            xaf_xform_clauses(keep_key, tail(cls), bound, flags, cons(ci, acc), any_chg)
        }
    }
}

/// Mark rewrite targets found in a pattern as shadowed in its clause.
// local
fn xaf_bind_pat_specials_loop(pat_nd: Val, bound: HashMap<Val, Val>, names: XafStrList) -> HashMap<Val, Val> {
    if names.is_none() {
        bound
    } else {
        let name = head(names);
        xaf_bind_pat_specials_loop(pat_nd, (if al_truthy(&(xaf_mentions_sym(pat_nd, name))) { map_put(bound, name, true) } else { bound }), tail(names))
    }
}

/// Keep formatter-introduced special forms from capturing pattern variables.
pub fn xaf_bind_pat_specials(pat_nd: Val, bound: Val) -> Val {
    xaf_bind_pat_specials_loop(pat_nd, bound, vec!["t", "cond", "and", "or", "->>", "let*"])
}

/// Transform `match`/`recv-match` clause guards and bodies with pattern variables added to the bound map.
pub fn xaf_xform_match_cls(cls: Val, bound: Val, flags: Val, acc: Val, any_chg: Val) -> Val {
    if cls.is_none() {
        (any_chg, reverse(acc))
    } else {
        let ci = head(cls);
        let cnd = xaf_item_node(ci);
        if (al_eq(al_at(cnd, 0), sym("list")) && pairp(al_at(cnd, 1)) && pairp(tail(al_at(cnd, 1)))) {
            let pat_nd = xaf_item_node(head(al_at(cnd, 1)));
            let b1 = xaf_bind_pat_specials(pat_nd, bound);
            let b2 = (if al_truthy(&(al_at(flags, 4))) { xaf_bind_pat_vars(pat_nd, b1) } else { b1 });
            let rest = tail(al_at(cnd, 1));
            if ((xaf_sym_low(xaf_item_node(head(rest))) == ":when") &&
                pairp(tail(rest)) &&
                pairp(tail(tail(rest)))) {
                let (chg1, g2) = xaf_xform_node(xaf_item_node(head(tail(rest))), b2, flags);
                let (chg2, bd2) = xaf_xform_items(tail(tail(rest)), b2, flags);
                let chg = (if al_truthy(&(chg1)) { chg1 } else { chg2 });
                let ci2 = if al_truthy(&(chg)) {
                    xaf_item_with_node(ci, xaf_mk_list_node(cons(head(al_at(cnd, 1)), cons(head(rest), cons(xaf_item_with_node(head(tail(rest)), g2), bd2))), al_at(cnd, 2)))
                } else {
                    ci
                };
                xaf_xform_match_cls(tail(cls), bound, flags, cons(ci2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
            } else {
                let (chg, bd2) = xaf_xform_items(rest, b2, flags);
                let ci2 = if al_truthy(&(chg)) {
                    xaf_item_with_node(ci, xaf_mk_list_node(cons(head(al_at(cnd, 1)), bd2), al_at(cnd, 2)))
                } else {
                    ci
                };
                xaf_xform_match_cls(tail(cls), bound, flags, cons(ci2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
            }
        } else {
            xaf_xform_match_cls(tail(cls), bound, flags, cons(ci, acc), any_chg)
        }
    }
}

/// Orchestrate Tier 1 let-folding, iterative `let`/`let*` flattening, `->>` threading, and Tier 2 folding on let forms.
pub fn xaf_xform_let_form(nd: Val, hn: Val, bound: Val, flags: Val) -> Val {
    let items = al_at(nd, 1);
    let bnds_it = head(tail(items));
    let bnds_nd = xaf_item_node(bnds_it);
    let body = tail(tail(items));
    let is_star = (hn == "let*");
    if (!(al_eq(al_at(bnds_nd, 0), sym("list")))) {
        (None, nd)
    } else {
        let (lt1_chg, lt1_nd) = if (al_truthy(&(al_at(flags, 4))) && (!(al_truthy(&(al_at(flags, 5))))) && (hn == "let")) {
    xaf_try_fold_let_t1(nd, bound, flags)
} else {
    (None, nd)
};
        if al_truthy(&(lt1_chg)) {
            (true, lt1_nd)
        } else {
            let (flat_chg, fnd) = if (al_truthy(&(al_at(flags, 0))) &&
        (!bound.contains_key("let*")) &&
        ((hn == "let") || (hn == "let*"))) {
    xaf_flatten_let_loop(nd, None, None, None, bound)
} else {
    (None, nd)
};
            let fitems = al_at(fnd, 1);
            let fhn = xaf_sym_low(xaf_item_node(head(fitems)));
            let fbnds_it = head(tail(fitems));
            let fbnds_nd = xaf_item_node(fbnds_it);
            let fbody = tail(tail(fitems));
            let fstar = (fhn == "let*");
            let (bchg, b2, nb) = xaf_xform_let_bnds(al_at(fbnds_nd, 1), bound, bound, fstar, flags, None, None);
            let (bdchg, bd2) = xaf_xform_items(fbody, nb, flags);
            let any1 = if al_truthy(&(flat_chg)) {
                flat_chg
            } else {
                (if al_truthy(&(bchg)) { bchg } else { bdchg })
            };
            let cur = if al_truthy(&(any1)) {
                xaf_mk_list_node(cons(
                    head(fitems),
                    cons(
                        xaf_item_with_node(fbnds_it, (if al_truthy(&(bchg)) { xaf_mk_list_node(b2, al_at(fbnds_nd, 2)) } else { fbnds_nd })),
                        bd2
                    )
                ), al_at(fnd, 2))
            } else {
                nd
            };
            let (flat2, fnd2) = if (al_truthy(&(bdchg)) &&
        al_truthy(&(al_at(flags, 0))) &&
        (!bound.contains_key("let*")) &&
        ((fhn == "let") || (fhn == "let*"))) {
    xaf_flatten_let_loop(cur, None, None, None, bound)
} else {
    (None, cur)
};
            let any2 = (if al_truthy(&(any1)) { any1 } else { flat2 });
            let c2items = al_at(fnd2, 1);
            let c2hn = xaf_sym_low(xaf_item_node(head(c2items)));
            let c2bnds = xaf_item_node(head(tail(c2items)));
            let c2body = tail(tail(c2items));
            let (res_chg, res_nd) = if (al_truthy(&(al_at(flags, 1))) &&
        (c2hn == "let*") &&
        pairp(c2body) &&
        tail(c2body).is_none() &&
        al_eq(al_at(c2bnds, 0), sym("list"))) {
    {
        let (tchg, tnd) = xaf_try_thread_letstar(head(c2items), head(tail(c2items)), head(c2body), al_at(fnd2, 2), bound);
        if al_truthy(&(tchg)) {
            (true, tnd)
        } else {
            (any2, fnd2)
        }
    }
} else {
    (any2, fnd2)
};
            if (al_truthy(&(al_at(flags, 4))) && (!(al_truthy(&(al_at(flags, 5)))))) {
                let (m2chg, m2nd) = xaf_try_fold_t2(res_nd, bound, None);
                if al_truthy(&(m2chg)) {
                    (true, m2nd)
                } else {
                    (res_chg, res_nd)
                }
            } else {
                (res_chg, res_nd)
            }
        }
    }
}

/// Orchestrate then-guard `and` folding, else-if `cond` flattening, and Tier 1/Tier 2 folding on `if` forms.
pub fn xaf_xform_if_form(nd: Val, bound: Val, flags: Val) -> Val {
    let items = al_at(nd, 1);
    let (achg, a2) = xaf_xform_items(tail(items), bound, flags);
    let cur = (if al_truthy(&(achg)) { xaf_mk_list_node(cons(head(items), a2), al_at(nd, 2)) } else { nd });
    let (gchg, gnd) = (if al_truthy(&(al_at(flags, 3))) { xaf_try_then_guard(cur, bound) } else { (None, cur) });
    let cur2 = (if al_truthy(&(gchg)) { gnd } else { cur });
    let (cchg, cnd) = (if al_truthy(&(al_at(flags, 2))) { xaf_try_elseif_to_cond(cur2, bound) } else { (None, cur2) });
    let cur3 = (if al_truthy(&(cchg)) { cnd } else { cur2 });
    let any1 = (if al_truthy(&(achg)) { achg } else { (if al_truthy(&(gchg)) { gchg } else { cchg }) });
    if ((!(al_truthy(&(al_at(flags, 4))))) || al_truthy(&(al_at(flags, 5)))) {
        (any1, cur3)
    } else {
        let (t1chg, t1nd) = (if (xaf_list_head_low(cur3) == "if") { xaf_try_fold_if_t1(cur3, bound) } else { (None, cur3) });
        if al_truthy(&(t1chg)) {
            (true, t1nd)
        } else {
            let (t2chg, t2nd) = xaf_try_fold_t2(cur3, bound, None);
            if al_truthy(&(t2chg)) {
                (true, t2nd)
            } else {
                (any1, cur3)
            }
        }
    }
}

/// Partition optional `-> RetType` and `!cap` annotations from a function definition's body items.
pub fn xaf_skip_defun_header(rest: Val) -> Val {
    let h1 = if (pairp(rest) &&
            (xaf_sym_low(xaf_item_node(head(rest))) == "->") &&
            pairp(tail(rest)) &&
            pairp(tail(tail(rest)))) {
        vec![head(rest), head(tail(rest))]
    } else {
        None
    };
    let r1 = (if h1.is_none() { rest } else { tail(tail(rest)) });
    let c0 = (if (pairp(r1) && pairp(tail(r1))) { xaf_item_node(head(r1)) } else { None });
    let is_cap = if (!c0.is_none()) {
        al_or(
            if al_truthy(&(xaf_is_sym_node(c0))) {
                (((al_at(c0, 2)).len() > 0) && (al_at(al_at(c0, 2), 0) == 33))
            } else {
                None
            },
            || if al_eq(al_at(c0, 0), sym("list")) {
                if pairp(al_at(c0, 1)) {
                    {
                        let s = xaf_sym_low(xaf_item_node(head(al_at(c0, 1))));
                        ((!s.is_none()) && ((s.len() > 0) && (al_at(s, 0) == 33)))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        )
    } else {
        None
    };
    if al_truthy(&(is_cap)) {
        (xaf_append(h1, vec![head(r1)]), tail(r1))
    } else {
        (h1, r1)
    }
}

/// Partition an optional `-> RetType` return-type annotation from a `lambda` body list.
pub fn xaf_skip_lambda_header(rest: Val) -> Val {
    if (pairp(rest) &&
        (xaf_sym_low(xaf_item_node(head(rest))) == "->") &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest)))) {
        (vec![head(rest), head(tail(rest))], tail(tail(rest)))
    } else {
        (None, rest)
    }
}

/// Separate leading `requires`/`ensures`/`decreases`/`invariant` contracts so formatting does not rewrite them.
pub fn xaf_skip_defun_contracts(rest: Val, acc: Val) -> Val {
    if (pairp(rest) && pairp(tail(rest))) {
        let hn = xaf_list_head_low(xaf_item_node(head(rest)));
        if ((hn == "requires") || (hn == "ensures") || (hn == "decreases") || (hn == "invariant")) {
            xaf_skip_defun_contracts(tail(rest), cons(head(rest), acc))
        } else {
            (reverse(acc), rest)
        }
    } else {
        (reverse(acc), rest)
    }
}

/// Transform only the member definitions (`def`, `def-`, `defun`, `defun-local` with a body, fixed-arity or
/// rest-symbol) of a `trait` or `impl` body; headers and bodyless declarations keep their source form.
// local
fn xaf_xform_trait_members(items: Val, bound: Val, flags: Val, acc: Val, any_chg: Val) -> Val {
    if items.is_none() {
        (any_chg, reverse(acc))
    } else {
        let it = head(items);
        let nd = xaf_item_node(it);
        let xs = (if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) { al_at(nd, 1) } else { None });
        let defp = if (!xs.is_none()) {
            if al_truthy(&(xaf_defun_head_p(xaf_sym_low(xaf_item_node(head(xs)))))) {
                (if (xaf_list_len(xs) >= 4) { xaf_param_spec_node_p(xaf_item_node(nth(2, xs))) } else { None })
            } else {
                None
            }
        } else {
            None
        };
        if defp.is_none() {
            xaf_xform_trait_members(tail(items), bound, flags, cons(it, acc), any_chg)
        } else {
            let (chg, nd2) = xaf_xform_node(nd, bound, flags);
            let it2 = (if al_truthy(&(chg)) { xaf_item_with_node(it, nd2) } else { it });
            xaf_xform_trait_members(tail(items), bound, flags, cons(it2, acc), (if al_truthy(&(any_chg)) { any_chg } else { chg }))
        }
    }
}

/// Declaration-level handler for `(trait (C a) [:super ...] ...)` and `(impl [<constraints>] (C T) ...)`:
/// never rewrite or fold the form itself, its header, or a bodyless method declaration; only descend into member bodies.
// local
fn xaf_xform_trait_impl_form(nd: Val, hn: Val, items: Val, bound: Val, flags: Val) -> Val {
    let (hdr, members) = xaf_split_trait_impl_hdr(hn, tail(items));
    let h0 = xaf_item_node(head(hdr));
    let b0 = (if ((hn == "trait") &&
        al_eq(al_at(h0, 0), sym("list")) &&
        pairp(al_at(h0, 1)) &&
        pairp(tail(al_at(h0, 1)))) { map_put(bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(tail(al_at(h0, 1)), al_map_get_or(bound, "__xaf_fn_tparams__", HashMap::new()))) } else { (if ((hn == "impl") && pairp(tail(hdr)) && al_eq(al_at(h0, 0), sym("list")) && pairp(al_at(h0, 1))) { map_put(bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(al_at(h0, 1), al_map_get_or(bound, "__xaf_fn_tparams__", HashMap::new()))) } else { bound }) });
    let (chg, ms) = xaf_xform_trait_members(members, b0, flags, None, None);
    xaf_ret_list_if(chg, cons(head(items), xaf_append(hdr, ms)), al_at(nd, 2), nd)
}

/// Top-level CST node transformer; folds discovered templates in preorder before descending.
pub fn xaf_xform_node(nd: Val, bound: Val, flags: Val) -> Val {
    if (al_truthy(&(al_at(flags, 5))) && al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
        let head_2 = xaf_item_node(head(al_at(nd, 1)));
        let name = xaf_sym_low(head_2);
        if (name.is_none() ||
            al_truthy(&(xaf_disc_skip_form_p(name, bound))) ||
            al_truthy(&(xaf_t2_bad_tmpl_head_p(head_2)))) {
            xaf_xform_node_inner(nd, bound, flags)
        } else {
            let (folded, result) = xaf_try_fold_t2(nd, bound, true);
            if al_truthy(&(folded)) {
                (true, result)
            } else {
                xaf_xform_node_inner(nd, bound, flags)
            }
        }
    } else {
        xaf_xform_node_inner(nd, bound, flags)
    }
}

/// Check whether a head symbol belongs to the skip-untouched special/declaration forms (fast first-byte dispatch).
// local
fn xaf_skip_head_p(hn: String, c0: i64) -> bool {
    match c0 {
        113 => {
            ((hn == "quote") || (hn == "quasiquote"))
        }
        117 => {
            ((hn == "unquote") || (hn == "unquote-splicing"))
        }
        100 => {
            ((hn == "defmacro") || ((hn == "defstruct") || (hn == "data")))
        }
        95 => {
            (hn == "__xa_vec_lit")
        }
        115 => {
            (hn == "struct")
        }
        101 => {
            ((hn == "export") || ((hn == "extern-c") || (hn == "export-c")))
        }
        105 => {
            (hn == "import")
        }
        108 => {
            (hn == "law")
        }
        98 => {
            (hn == "bidi-law")
        }
        118 => {
            (hn == "verify-theorem")
        }
        _ => {
            None
        }
    }
}

/// Transform a normal function-call list node, skipping head inspection and `xaf-finish-list-node` in standard mode.
// local
fn xaf_xform_call_default(nd: Val, items: Val, bound: Val, flags: Val) -> Val {
    if ((!(al_truthy(&(al_at(flags, 4))))) &&
        (!(al_eq(al_at(xaf_item_node(head(items)), 0), sym("list"))))) {
        let (chg, xs2) = xaf_xform_items(tail(items), bound, flags);
        if al_truthy(&(chg)) {
            (true, xaf_mk_list_node(cons(head(items), xs2), al_at(nd, 2)))
        } else {
            (None, nd)
        }
    } else {
        let (chg, xs2) = xaf_xform_items(items, bound, flags);
        xaf_finish_list_node(chg, xs2, al_at(nd, 2), nd, bound, flags)
    }
}

/// Recognize a `def` or `lambda` parameter-list node: a parenthesized list, `nil`, or a bare rest symbol.
// local
fn xaf_param_spec_node_p(nd: Val) -> Val {
    (if al_eq(al_at(nd, 0), sym("list")) { true } else { xaf_is_sym_node(nd) })
}

/// Extend `bmap` with all parameter names from a list, empty `nil`, or bare rest-symbol parameter spec.
// local
fn xaf_bind_param_spec(nd: Val, bmap: Val) -> Val {
    if al_eq(al_at(nd, 0), sym("list")) {
        xaf_bind_params_map(al_at(nd, 1), bmap)
    } else if al_truthy(&(xaf_is_sym_node(nd))) {
        let s = al_at(nd, 2);
        if (s == "nil") {
            bmap
        } else {
            map_put(bmap, s, true)
        }
    } else {
        bmap
    }
}

/// Dispatch lexical-scope-aware AST transformations across all Alien special forms and function calls.
pub fn xaf_xform_node_inner(nd: Val, bound: Val, flags: Val) -> Val {
    let k = al_at(nd, 0);
    if (!(al_eq(k, sym("list")))) {
        (None, nd)
    } else {
        let items = al_at(nd, 1);
        if items.is_none() {
            (None, nd)
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if (hn.is_none() || (hn.len() == 0)) {
                xaf_xform_call_default(nd, items, bound, flags)
            } else {
                let c0 = al_at(hn, 0);
                if (al_truthy(&(xaf_skip_head_p(hn, c0))) ||
                    al_truthy(&(xaf_is_user_mac_p(hn, bound))) ||
                    (al_truthy(&(al_at(flags, 4))) &&
                        ((hn == "requires") ||
                            (hn == "ensures") ||
                            (hn == "decreases") ||
                            (hn == "invariant") ||
                            al_truthy(&(xaf_is_t1_active_head_p(hn, bound)))))) {
                    (None, nd)
                } else {
                    match c0 {
                        100 => {
                            if (al_truthy(&(xaf_defun_head_p(hn))) &&
                                (xaf_list_len(items) >= 4) &&
                                al_truthy(&(xaf_param_spec_node_p(xaf_item_node(nth(2, items)))))) {
                                let hdr_nd = xaf_item_node(head(tail(items)));
                                let p_nd = xaf_item_node(nth(2, items));
                                let b1 = if (al_eq(al_at(hdr_nd, 0), sym("list")) &&
                                        pairp(al_at(hdr_nd, 1)) &&
                                        pairp(tail(al_at(hdr_nd, 1)))) {
                                    map_put(bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(tail(al_at(hdr_nd, 1)), al_map_get_or(bound, "__xaf_fn_tparams__", HashMap::new())))
                                } else {
                                    bound
                                };
                                let b2 = xaf_bind_param_spec(p_nd, b1);
                                let (hdr, rest1) = xaf_skip_defun_header(tail(tail(tail(items))));
                                let (ctrs, body) = xaf_skip_defun_contracts(rest1, None);
                                let (chg, body2) = xaf_xform_items(body, b2, flags);
                                xaf_ret_list_if(chg, cons(
                                    head(items),
                                    cons(head(tail(items)), cons(nth(2, items), xaf_append(hdr, xaf_append(ctrs, body2))))
                                ), al_at(nd, 2), nd)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        109 => {
                            if ((hn == "module") && (xaf_list_len(items) >= 3)) {
                                let modn = xaf_sym_low(xaf_item_node(head(tail(items))));
                                let mmacs = xaf_collect_mod_macs(tail(tail(items)), None);
                                let mtypes = bound.get("__xaf_mtypes__");
                                let mb00 = xaf_add_mac_names(None, mmacs, bound);
                                let mb0 = if ((!modn.is_none()) && (!mtypes.is_none()) && mtypes.contains_key(modn)) {
                                    map_put(mb00, "__xaf_types__", mtypes.get(modn))
                                } else {
                                    mb00
                                };
                                if al_truthy(&(al_at(flags, 4))) {
                                    let mmods = bound.get("__xaf_mmods__");
                                    let mexports = bound.get("__xaf_mexports__");
                                    let ftd = bound.get("__xaf_file_topdefs__");
                                    let mfctx = xaf_build_fold_ctx_init(tail(tail(items)), true, ftd);
                                    let maconf = xaf_collect_alias_conflicts(tail(tail(items)), mmods, HashMap::new());
                                    let mb = map_put(mb0, "__xaf_fold_ctx__", mfctx);
                                    let (chg, b2) = xaf_xform_scope_items(tail(tail(items)), mb, flags, mmods, mexports, maconf, None, None);
                                    xaf_ret_list_if(chg, cons(head(items), cons(head(tail(items)), b2)), al_at(nd, 2), nd)
                                } else {
                                    let (chg, b2) = xaf_xform_decl_items(tail(tail(items)), mb0, flags, None, None);
                                    xaf_ret_list_if(chg, cons(head(items), cons(head(tail(items)), b2)), al_at(nd, 2), nd)
                                }
                            } else if ((hn == "mv-let") &&
                                (xaf_list_len(items) >= 4) &&
                                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                                let vitems = al_at(xaf_item_node(head(tail(items))), 1);
                                let b2 = xaf_bind_params_map(vitems, bound);
                                let (chg1, p2) = xaf_xform_node(xaf_item_node(nth(2, items)), bound, flags);
                                let (chg2, bd2) = xaf_xform_items(tail(tail(tail(items))), b2, flags);
                                xaf_finish_list_node((if al_truthy(&(chg1)) { chg1 } else { chg2 }), cons(head(items), cons(head(tail(items)), cons(xaf_item_with_node(nth(2, items), p2), bd2))), al_at(nd, 2), nd, bound, flags)
                            } else if ((hn == "match") && (xaf_list_len(items) >= 2)) {
                                let (chg1, s2) = xaf_xform_node(xaf_item_node(head(tail(items))), bound, flags);
                                let (chg2, c2) = xaf_xform_match_cls(tail(tail(items)), bound, flags, None, None);
                                xaf_finish_list_node((if al_truthy(&(chg1)) { chg1 } else { chg2 }), cons(head(items), cons(xaf_item_with_node(head(tail(items)), s2), c2)), al_at(nd, 2), nd, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        108 => {
                            if (((hn == "let") || (hn == "let*")) && (xaf_list_len(items) >= 3)) {
                                xaf_xform_let_form(nd, hn, bound, flags)
                            } else if ((hn == "lambda") &&
                                (xaf_list_len(items) >= 3) &&
                                al_truthy(&(xaf_param_spec_node_p(xaf_item_node(head(tail(items))))))) {
                                let b2 = xaf_bind_param_spec(xaf_item_node(head(tail(items))), bound);
                                let (lhdr, lbody) = xaf_skip_lambda_header(tail(tail(items)));
                                let (chg, bd2) = xaf_xform_items(lbody, b2, flags);
                                xaf_finish_list_node(chg, cons(head(items), cons(head(tail(items)), xaf_append(lhdr, bd2))), al_at(nd, 2), nd, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        112 => {
                            if ((hn == "par-let") && (xaf_list_len(items) >= 3)) {
                                xaf_xform_let_form(nd, hn, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        98 => {
                            if ((hn == "bind") &&
                                (xaf_list_len(items) >= 4) &&
                                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                                let vitems = al_at(xaf_item_node(head(tail(items))), 1);
                                let b2 = xaf_bind_params_map(vitems, bound);
                                let (chg1, p2) = xaf_xform_node(xaf_item_node(nth(2, items)), bound, flags);
                                let (chg2, bd2) = xaf_xform_items(tail(tail(tail(items))), b2, flags);
                                xaf_finish_list_node((if al_truthy(&(chg1)) { chg1 } else { chg2 }), cons(head(items), cons(head(tail(items)), cons(xaf_item_with_node(nth(2, items), p2), bd2))), al_at(nd, 2), nd, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        105 => {
                            if (hn == "if") {
                                xaf_xform_if_form(nd, bound, flags)
                            } else if ((hn == "impl") && bound.get(hn).is_none() && (xaf_list_len(items) >= 2)) {
                                xaf_xform_trait_impl_form(nd, hn, items, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        116 => {
                            if ((hn == "trait") && bound.get(hn).is_none() && (xaf_list_len(items) >= 2)) {
                                xaf_xform_trait_impl_form(nd, hn, items, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        99 => {
                            if (hn == "cond") {
                                let (chg, cls2) = xaf_xform_clauses(None, tail(items), bound, flags, None, None);
                                xaf_finish_list_node(chg, cons(head(items), cls2), al_at(nd, 2), nd, bound, flags)
                            } else if ((hn == "case") && (xaf_list_len(items) >= 2)) {
                                let (chg1, k2) = xaf_xform_node(xaf_item_node(head(tail(items))), bound, flags);
                                let (chg2, c2) = xaf_xform_clauses(true, tail(tail(items)), bound, flags, None, None);
                                xaf_finish_list_node((if al_truthy(&(chg1)) { chg1 } else { chg2 }), cons(head(items), cons(xaf_item_with_node(head(tail(items)), k2), c2)), al_at(nd, 2), nd, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        114 => {
                            if (hn == "recv-match") {
                                let (chg, c2) = xaf_xform_match_cls(tail(items), bound, flags, None, None);
                                xaf_finish_list_node(chg, cons(head(items), c2), al_at(nd, 2), nd, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        45 => {
                            if ((hn == "->>") && pairp(tail(items))) {
                                let (chg1, init2) = xaf_xform_node(xaf_item_node(head(tail(items))), bound, flags);
                                let (chg2, steps2) = xaf_xform_thread_steps(tail(tail(items)), bound, flags, None, None);
                                xaf_finish_list_node((if al_truthy(&(chg1)) { chg1 } else { chg2 }), cons(
                                    head(items),
                                    cons(
                                        if al_truthy(&(chg1)) {
                                            xaf_item_with_node(head(tail(items)), init2)
                                        } else {
                                            head(tail(items))
                                        },
                                        steps2
                                    )
                                ), al_at(nd, 2), nd, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        97 | 111 => {
                            if (al_truthy(&(al_at(flags, 3))) &&
                                ((hn == "and") || (hn == "or")) &&
                                (!bound.contains_key(hn)) &&
                                pairp(tail(items))) {
                                let (achg, a2) = xaf_xform_items(tail(items), bound, flags);
                                let (fchg, flat_a, ftrail) = xaf_flatten_andor_items(a2, hn, None, None, al_at(nd, 2), None);
                                xaf_finish_list_node((if al_truthy(&(achg)) { achg } else { fchg }), cons(head(items), flat_a), ftrail, nd, bound, flags)
                            } else {
                                xaf_xform_call_default(nd, items, bound, flags)
                            }
                        }
                        _ => {
                            xaf_xform_call_default(nd, items, bound, flags)
                        }
                    }
                }
            }
        }
    }
}

/// Splice nested same-operator `(and ...)` or `(or ...)` children while preserving comments and skipping 0-arg forms.
pub fn xaf_flatten_andor_items(items: Val, op: Val, acc: Val, acc_trail: Val, orig_trail: Val, chg: Val) -> Val {
    if items.is_none() {
        (chg, reverse(acc), xaf_append(acc_trail, orig_trail))
    } else {
        let it = head(items);
        let nd = xaf_item_node(it);
        if ((xaf_list_head_low(nd) == op) && pairp(tail(al_at(nd, 1)))) {
            let cargs = tail(al_at(nd, 1));
            let lead = xaf_append(xaf_strip_blank_triv(xaf_item_triv(it), None), xaf_item_extra_cmts(head(al_at(nd, 1))));
            let eol = xaf_item_eol(it);
            let cargs2 = if lead.is_none() {
                cargs
            } else {
                cons(xaf_prepend_triv_to_item(lead, head(cargs)), tail(cargs))
            };
            let ctrail0 = xaf_strip_blank_triv(al_at(nd, 2), None);
            let ctrail = (if (eol.len() > 0) { xaf_append(ctrail0, vec![cons(sym("cmt"), eol)]) } else { ctrail0 });
            let rem = tail(items);
            if (pairp(rem) && (!ctrail.is_none())) {
                xaf_flatten_andor_items(cons(xaf_prepend_triv_to_item(ctrail, head(rem)), tail(rem)), op, xaf_rev_append(cargs2, acc), acc_trail, orig_trail, true)
            } else {
                xaf_flatten_andor_items(rem, op, xaf_rev_append(cargs2, acc), xaf_append(acc_trail, ctrail), orig_trail, true)
            }
        } else {
            xaf_flatten_andor_items(tail(items), op, cons(it, acc), acc_trail, orig_trail, chg)
        }
    }
}

/// Scan string literal state across [i, end)
/// Count leading ASCII space characters on a line to compute relative indentation shifts.
pub fn xaf_count_lead_spaces(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        0
    } else if (al_at(s, i) == 32) {
        al_wrap((1 + xaf_count_lead_spaces(s, al_wrap((i + 1)), n)))
    } else {
        0
    }
}

/// Shift indentation of subsequent lines in a verbatim span while leaving multi-line string/|symbol| bodies untouched.
pub fn xaf_reindent_lines(s: Val, i: Val, n: Val, delta: Val, instr: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let nl = bytes_find_byte(s, i, 10);
        let lend = (if (nl < 0) { n } else { nl });
        let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
        let line = (&s[i..lend] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let nl_s = (if (nl < 0) { "" } else { "\n" });
        let instr2 = xaf_scan_mode(s, i, lend, instr, None);
        if (al_truthy(&(xaf_lit_p(instr))) || (line.len() == 0)) {
            xaf_reindent_lines(s, nxt, n, delta, instr2, cons(concat(line, nl_s), acc))
        } else {
            let lsp = xaf_count_lead_spaces(s, i, lend);
            let nind = al_wrap((lsp + delta));
            let cind = (if (nind < 0) { 0 } else { nind });
            let rest = (&s[al_wrap((i + lsp))..lend] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            xaf_reindent_lines(s, nxt, n, delta, instr2, cons(concat(xaf_spaces(cind), rest, nl_s), acc))
        }
    }
}

/// Emit an untouched source span verbatim, reindenting continuation lines only when its starting column changed.
pub fn xaf_reindent_span(src: Val, st: Val, en: Val, old_col: Val, new_col: Val) -> Val {
    let raw = (&src[st..en] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    if ((old_col == new_col) || (!al_truthy(&(xaf_has_nl(raw))))) {
        raw
    } else {
        let nl = bytes_find_byte(raw, 0, 10);
        let first = (&raw[0..al_wrap((nl + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let instr1 = xaf_scan_mode(raw, 0, nl, None, None);
        let delta = al_wrap((new_col - old_col));
        concat(first, xaf_reindent_lines(raw, al_wrap((nl + 1)), raw.len(), delta, instr1, None))
    }
}

/// Render leading blank lines and `;` comments aligned to the target column.
pub fn xaf_emit_triv(triv: Val, col: Val, acc: Val) -> Val {
    if triv.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let t0 = head(triv);
        if al_eq(head(t0), sym("blank")) {
            xaf_emit_triv(tail(triv), col, cons("\n", acc))
        } else {
            xaf_emit_triv(tail(triv), col, cons(concat(xaf_spaces(col), tail(t0), "\n"), acc))
        }
    }
}

/// Close a formatted S-expression, breaking onto a new indented line if trailing comments are present.
pub fn xaf_emit_close(body_s: Val, trail: Val, col: Val) -> Val {
    let tr_s = xaf_emit_triv(xaf_strip_blank_triv(trail, None), col, None);
    let need_nl = (if (tr_s.len() > 0) { true } else { xaf_has_trailing_line_cmt(body_s) });
    if al_truthy(&(need_nl)) {
        concat(body_s, "\n", tr_s, xaf_spaces(col), ")")
    } else {
        concat(body_s, ")")
    }
}

/// Emit a CST item's node followed by any attached same-line EOL comment.
pub fn xaf_emit_item_body(src: Val, it: Val, col: Val) -> Val {
    let s = xaf_emit_node(src, xaf_item_node(it), col);
    let eol = xaf_item_eol(it);
    if (eol.len() > 0) {
        concat(s, " ", eol)
    } else {
        s
    }
}

/// Render a sequence of CST items one per line aligned to a common column.
pub fn xaf_emit_lines_loop(src: Val, items: Val, col: Val, acc: Val) -> Val {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let it = head(items);
        let tr = xaf_emit_triv(xaf_item_triv(it), col, None);
        let bs = xaf_emit_item_body(src, it, col);
        let sep = (if tail(items).is_none() { "" } else { "\n" });
        xaf_emit_lines_loop(src, tail(items), col, cons(concat(tr, xaf_spaces(col), bs, sep), acc))
    }
}

/// Render `let`/`let*` binding pairs aligned under the opening binding paren, keeping comments intact.
pub fn xaf_emit_let_bnds(src: Val, bitems: Val, bcol: Val, acc: Val, firstp: Val) -> Val {
    if bitems.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let it = head(bitems);
        let tr = xaf_emit_triv(xaf_item_triv(it), bcol, None);
        let bs = xaf_emit_item_body(src, it, bcol);
        let sep = (if tail(bitems).is_none() { "" } else { "\n" });
        if (al_truthy(&(firstp)) && (tr.len() == 0)) {
            xaf_emit_let_bnds(src, tail(bitems), bcol, cons(concat(bs, sep), acc), None)
        } else {
            let pfx = if al_truthy(&(firstp)) {
                concat("\n", tr, xaf_spaces(bcol))
            } else {
                concat(tr, xaf_spaces(bcol))
            };
            xaf_emit_let_bnds(src, tail(bitems), bcol, cons(concat(pfx, bs, sep), acc), None)
        }
    }
}

/// Render one `cond` clause inline if short and comment-free, otherwise as a multi-line indented block.
pub fn xaf_emit_cond_clause(src: Val, ci: Val, col: Val) -> Val {
    let cnd = xaf_item_node(ci);
    let tr = xaf_emit_triv(xaf_item_triv(ci), col, None);
    let eol = xaf_item_eol(ci);
    let eol_s = (if (eol.len() > 0) { concat(" ", eol) } else { "" });
    if (!(al_eq(al_at(cnd, 0), sym("list")))) {
        concat(tr, xaf_spaces(col), xaf_emit_node(src, cnd, col), eol_s)
    } else {
        let citems = al_at(cnd, 1);
        if (citems.is_none() || (xaf_node_start(cnd) >= 0)) {
            concat(tr, xaf_spaces(col), xaf_emit_node(src, cnd, col), eol_s)
        } else if (xaf_list_len(citems) == 2) {
            let t_it = head(citems);
            let b_it = head(tail(citems));
            let t_tr = xaf_strip_blank_triv(xaf_item_triv(t_it), None);
            let ts = xaf_emit_item_body(src, t_it, al_wrap((col + 1)));
            let b_tr = xaf_item_triv(b_it);
            let bs_inline = xaf_emit_item_body(src, b_it, (col + 2 + ts.len()));
            let inline_ok = (
                t_tr.is_none() &&
                (
                    b_tr.is_none() &&
                    (
                        (al_at(cnd, 2)).is_none() &&
                        (
                            (!al_truthy(&(xaf_has_nl(ts)))) &&
                            (
                                (!al_truthy(&(xaf_has_trailing_line_cmt(ts)))) &&
                                (
                                    (!al_truthy(&(xaf_has_nl(bs_inline)))) &&
                                    (
                                        (!al_truthy(&(xaf_has_trailing_line_cmt(bs_inline)))) &&
                                        ((col + 3 + ts.len() + bs_inline.len()) <= 78)
                                    )
                                )
                            )
                        )
                    )
                )
            );
            if al_truthy(&(inline_ok)) {
                concat(tr, xaf_spaces(col), "(", ts, " ", bs_inline, ")", eol_s)
            } else {
                let bcol = al_wrap((col + 1));
                let ttr_s = xaf_emit_triv(t_tr, bcol, None);
                let t_hdr = (if t_tr.is_none() { concat("(", ts) } else { concat("(\n", ttr_s, xaf_spaces(bcol), ts) });
                let btr_s = xaf_emit_triv(b_tr, bcol, None);
                let bs = xaf_emit_item_body(src, b_it, bcol);
                let inner = concat(t_hdr, "\n", btr_s, xaf_spaces(bcol), bs);
                concat(tr, xaf_spaces(col), xaf_emit_close(inner, al_at(cnd, 2), bcol), eol_s)
            }
        } else {
            let t_it = head(citems);
            let t_tr = xaf_strip_blank_triv(xaf_item_triv(t_it), None);
            let bcol = al_wrap((col + 1));
            let ts = xaf_emit_item_body(src, t_it, bcol);
            let t_hdr = if t_tr.is_none() {
                concat("(", ts)
            } else {
                concat("(\n", xaf_emit_triv(t_tr, bcol, None), xaf_spaces(bcol), ts)
            };
            let rest_s = xaf_emit_lines_loop(src, tail(citems), bcol, None);
            let inner = concat(t_hdr, "\n", rest_s);
            concat(tr, xaf_spaces(col), xaf_emit_close(inner, al_at(cnd, 2), bcol), eol_s)
        }
    }
}

/// Render all clauses of a `cond` form separated by newlines.
pub fn xaf_emit_cond_clauses(src: Val, cls: Val, col: Val, acc: Val) -> Val {
    if cls.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = xaf_emit_cond_clause(src, head(cls), col);
        let sep = (if tail(cls).is_none() { "" } else { "\n" });
        xaf_emit_cond_clauses(src, tail(cls), col, cons(concat(s, sep), acc))
    }
}

/// Scan backward for `/` to separate module prefixes from base symbol names.
pub fn xaf_find_last_slash(s: Val, i: Val) -> Val {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 47) {
        i
    } else {
        xaf_find_last_slash(s, al_wrap((i - 1)))
    }
}

/// Strip any `mod/` qualifier from a symbol to recognize aliased Tier 1 layout forms.
pub fn xaf_base_sym_name(hn: Val) -> Val {
    if hn.is_none() {
        None
    } else {
        let sl = xaf_find_last_slash(hn, al_wrap((hn.len() - 1)));
        if (sl < 0) {
            hn
        } else {
            (&hn[al_wrap((sl + 1))..hn.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Try rendering call arguments onto one line; return nil if any argument has comments or newlines.
pub fn xaf_emit_inline_args(src: Val, items: Val, col: Val, acc: Val) -> Val {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let it = head(items);
        let tr = xaf_item_triv(it);
        let eol = xaf_item_eol(it);
        let s = xaf_emit_node(src, xaf_item_node(it), col);
        if ((!tr.is_none()) || (eol.len() > 0) || al_truthy(&(xaf_has_nl(s)))) {
            None
        } else {
            xaf_emit_inline_args(src, tail(items), (col + 1 + s.len()), cons(concat(" ", s), acc))
        }
    }
}

/// Render a function definition's optional `-> RetType` and `!cap` annotations inline when single-line, or cleanly aligned when multiline.
pub fn xaf_emit_defun_hdr(src: Val, hdr: Val, col: Val, hdr_col: Val) -> Val {
    if hdr.is_none() {
        ""
    } else {
        let hs = xaf_emit_inline_args(src, hdr, hdr_col, None);
        if (!hs.is_none()) {
            hs
        } else {
            let hcol = al_wrap((col + 2));
            let a_it = head(hdr);
            if (pairp(tail(hdr)) &&
                (xaf_sym_low(xaf_item_node(a_it)) == "->") &&
                (xaf_item_eol(a_it).len() == 0) &&
                xaf_item_triv(head(tail(hdr))).is_none()) {
                let a_tr = xaf_emit_triv(xaf_item_triv(a_it), hcol, None);
                let r_s = xaf_emit_item_body(src, head(tail(hdr)), al_wrap((hcol + 3)));
                let rest = tail(tail(hdr));
                let rest_s = (if rest.is_none() { "" } else { concat("\n", xaf_emit_lines_loop(src, rest, hcol, None)) });
                concat("\n", a_tr, xaf_spaces(hcol), "-> ", r_s, rest_s)
            } else {
                concat("\n", xaf_emit_lines_loop(src, hdr, hcol, None))
            }
        }
    }
}

/// Render additional `trait` (`:super <arg>`) or parameterized `impl` (`<trait-app>`) header items
/// on the opening line when comment-free, breaking to `col + 2` only for leading trivia or prior EOL comments.
// local
fn xaf_emit_trait_hdr_rest(src: String, items: Vec<Vec<Val>>, col: i64, cur_col: i64, acc: XafStrList) -> String {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let it = head(items);
        let tr = xaf_item_triv(it);
        let eol = xaf_item_eol(it);
        let need_nl = ((cur_col < 0) || (!tr.is_none()));
        let icol = (if al_truthy(&(need_nl)) { al_wrap((col + 2)) } else { al_wrap((cur_col + 1)) });
        let pfx = if al_truthy(&(need_nl)) {
            concat("\n", xaf_emit_triv(tr, icol, None), xaf_spaces(icol))
        } else {
            " "
        };
        let bs = xaf_emit_item_body(src, it, icol);
        let next_col = if ((eol.len() > 0) || al_truthy(&(xaf_has_nl(bs)))) {
            -1
        } else {
            al_wrap((icol + bs.len()))
        };
        xaf_emit_trait_hdr_rest(src, tail(items), col, next_col, cons(concat(pfx, bs), acc))
    }
}

/// Wave-T11 trait and impl arm of `xaf-emit-node`: lays out a `trait`/`impl` form's header items and its members,
/// keeping the first header item on the head line when it carries no leading trivia.
pub fn xaf_emit_trait_impl(src: Val, hn: Val, args: Val, hd_s: Val, trail: Val, col: Val) -> Val {
    let (hdr, members) = xaf_split_trait_impl_hdr(hn, args);
    let a0 = head(hdr);
    let hdr_s = if xaf_item_triv(a0).is_none() {
        {
            let a0_col = (col + hn.len() + 2);
            let a0_s = xaf_emit_item_body(src, a0, a0_col);
            let end_col = if ((xaf_item_eol(a0).len() > 0) || al_truthy(&(xaf_has_nl(a0_s)))) {
                -1
            } else {
                al_wrap((a0_col + a0_s.len()))
            };
            concat(" ", a0_s, xaf_emit_trait_hdr_rest(src, tail(hdr), col, end_col, None))
        }
    } else {
        xaf_emit_trait_hdr_rest(src, hdr, col, -1, None)
    };
    let rest_s = if members.is_none() {
        ""
    } else {
        concat("\n", xaf_emit_lines_loop(src, members, al_wrap((col + 2)), None))
    };
    xaf_emit_close(concat("(", hd_s, hdr_s, rest_s), trail, al_wrap((col + 2)))
}

/// Pretty-print a CST node: verbatim-reindent unmodified spans and lay out rewritten forms cleanly.
pub fn xaf_emit_node(src: Val, nd: Val, col: Val) -> Val {
    let st = xaf_node_start(nd);
    if (st >= 0) {
        xaf_reindent_span(src, st, xaf_node_end(nd), xaf_node_col(nd), col)
    } else {
        let k = al_at(nd, 0);
        if al_eq(k, sym("atom")) {
            al_at(nd, 1)
        } else if al_eq(k, sym("quote")) {
            let qi = al_at(nd, 2);
            let qtr = xaf_strip_blank_triv(xaf_item_triv(qi), None);
            if qtr.is_none() {
                concat(al_at(nd, 1), xaf_emit_item_body(src, qi, al_wrap((col + (al_at(nd, 1)).len()))))
            } else {
                concat(al_at(nd, 1), "\n", xaf_emit_triv(qtr, col, None), xaf_spaces(col), xaf_emit_item_body(src, qi, col))
            }
        } else if al_eq(k, sym("dot")) {
            let items = al_at(nd, 1);
            let tail_it = al_at(nd, 2);
            let trail = al_at(nd, 3);
            let inl_hd = if trail.is_none() {
                xaf_emit_inline_args(src, items, al_wrap((col + 1)), None)
            } else {
                None
            };
            let t_tr = xaf_item_triv(tail_it);
            let t_eol = xaf_item_eol(tail_it);
            let t_s = if ((!inl_hd.is_none()) && t_tr.is_none() && (t_eol.len() == 0)) {
                xaf_emit_node(src, xaf_item_node(tail_it), (col + 4 + inl_hd.len()))
            } else {
                None
            };
            if ((!inl_hd.is_none()) &&
                (!t_s.is_none()) &&
                (!al_truthy(&(xaf_has_nl(t_s)))) &&
                ((col + 5 + inl_hd.len() + t_s.len()) <= 80)) {
                concat("(", (&inl_hd[1..inl_hd.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), " . ", t_s, ")")
            } else {
                let bcol = al_wrap((col + 2));
                let hd_s = xaf_emit_lines_loop(src, items, bcol, None);
                let t_tr_s = xaf_emit_triv(t_tr, bcol, None);
                let t_bs = xaf_emit_item_body(src, tail_it, al_wrap((bcol + 2)));
                xaf_emit_close(concat("(\n", hd_s, "\n", t_tr_s, xaf_spaces(bcol), ". ", t_bs), trail, bcol)
            }
        } else if al_eq(k, sym("vec")) {
            let items = al_at(nd, 1);
            let trail = al_at(nd, 2);
            if items.is_none() {
                xaf_emit_close("#(", trail, al_wrap((col + 2)))
            } else {
                let inl = if trail.is_none() {
                    xaf_emit_inline_args(src, items, al_wrap((col + 2)), None)
                } else {
                    None
                };
                if ((!inl.is_none()) && ((col + 2 + inl.len()) <= 78)) {
                    concat("#(", (&inl[1..inl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ")")
                } else {
                    xaf_emit_close(concat("#(\n", xaf_emit_lines_loop(src, items, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
                }
            }
        } else if al_eq(k, sym("list")) {
            let items = al_at(nd, 1);
            let trail = al_at(nd, 2);
            if items.is_none() {
                xaf_emit_close("(", trail, al_wrap((col + 2)))
            } else {
                let hd_it = head(items);
                let hd_nd = xaf_item_node(hd_it);
                let hn = xaf_sym_low(hd_nd);
                let args = tail(items);
                let hd_s = xaf_emit_node(src, hd_nd, al_wrap((col + 1)));
                if al_truthy(&(xaf_item_has_cmts_p(hd_it))) {
                    let hd_tr = xaf_strip_blank_triv(xaf_item_triv(hd_it), None);
                    let hd_b = xaf_emit_item_body(src, hd_it, (if hd_tr.is_none() { al_wrap((col + 1)) } else { al_wrap((col + 2)) }));
                    let pfx = if hd_tr.is_none() {
                        concat("(", hd_b)
                    } else {
                        concat("(\n", xaf_emit_triv(hd_tr, al_wrap((col + 2)), None), xaf_spaces(al_wrap((col + 2))), hd_b)
                    };
                    let rest_s = if args.is_none() {
                        ""
                    } else {
                        concat("\n", xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None))
                    };
                    xaf_emit_close(concat(pfx, rest_s), trail, al_wrap((col + 2)))
                } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                    pairp(args) &&
                    pairp(tail(args)) &&
                    al_eq(al_at(xaf_item_node(head(args)), 0), sym("list"))) {
                    let bnds_it = head(args);
                    let bnds_nd = xaf_item_node(bnds_it);
                    let bitems = al_at(bnds_nd, 1);
                    let bnds_tr = xaf_strip_blank_triv(xaf_item_triv(bnds_it), None);
                    let bnds_eol = xaf_item_eol(bnds_it);
                    let bnds_eol_s = (if (bnds_eol.len() > 0) { concat(" ", bnds_eol) } else { "" });
                    let bcol = (if bnds_tr.is_none() { (col + hn.len() + 3) } else { al_wrap((col + 3)) });
                    let bstr = if bitems.is_none() {
                        xaf_emit_close("(", al_at(bnds_nd, 2), bcol)
                    } else {
                        xaf_emit_close(concat("(", xaf_emit_let_bnds(src, bitems, bcol, None, true)), al_at(bnds_nd, 2), bcol)
                    };
                    let body_s = xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None);
                    let inner = if bnds_tr.is_none() {
                        concat("(", hd_s, " ", bstr, bnds_eol_s, "\n", body_s)
                    } else {
                        concat("(", hd_s, "\n", xaf_emit_triv(bnds_tr, al_wrap((col + 2)), None), xaf_spaces(al_wrap((col + 2))), bstr, bnds_eol_s, "\n", body_s)
                    };
                    xaf_emit_close(inner, trail, al_wrap((col + 2)))
                } else if ((hn == "->>") && pairp(args)) {
                    let init_it = head(args);
                    let steps = tail(args);
                    let init_tr = xaf_strip_blank_triv(xaf_item_triv(init_it), None);
                    let init_s = xaf_emit_item_body(src, init_it, al_wrap((col + 5)));
                    if steps.is_none() {
                        if init_tr.is_none() {
                            xaf_emit_close(concat("(->> ", init_s), trail, al_wrap((col + 2)))
                        } else {
                            xaf_emit_close(concat("(->>\n", xaf_emit_triv(init_tr, al_wrap((col + 2)), None), xaf_spaces(al_wrap((col + 2))), xaf_emit_item_body(src, init_it, al_wrap((col + 2)))), trail, al_wrap((col + 2)))
                        }
                    } else {
                        let st_s = xaf_emit_lines_loop(src, steps, al_wrap((col + 2)), None);
                        let hdr = if (init_tr.is_none() && (!al_truthy(&(xaf_has_nl(init_s))))) {
                            concat("(->> ", init_s, "\n")
                        } else {
                            concat("(->>\n", xaf_emit_triv(init_tr, al_wrap((col + 2)), None), xaf_spaces(al_wrap((col + 2))), xaf_emit_item_body(src, init_it, al_wrap((col + 2))), "\n")
                        };
                        xaf_emit_close(concat(hdr, st_s), trail, al_wrap((col + 2)))
                    }
                } else if (hn == "cond") {
                    if args.is_none() {
                        xaf_emit_close("(cond", trail, al_wrap((col + 2)))
                    } else {
                        let cs = xaf_emit_cond_clauses(src, args, al_wrap((col + 2)), None);
                        xaf_emit_close(concat("(cond\n", cs), trail, al_wrap((col + 2)))
                    }
                } else if ((hn == "if") && (xaf_list_len(args) >= 2)) {
                    let t_it = head(args);
                    let t_s = xaf_emit_item_body(src, t_it, al_wrap((col + 4)));
                    let t_tr = xaf_strip_blank_triv(xaf_item_triv(t_it), None);
                    let b_s = xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None);
                    let hdr = if t_tr.is_none() {
                        concat("(if ", t_s, "\n")
                    } else {
                        concat("(if\n", xaf_emit_triv(t_tr, al_wrap((col + 2)), None), xaf_spaces(al_wrap((col + 2))), xaf_emit_item_body(src, t_it, al_wrap((col + 2))), "\n")
                    };
                    xaf_emit_close(concat(hdr, b_s), trail, al_wrap((col + 2)))
                } else if (al_truthy(&(xaf_defun_head_p(hn))) &&
                    (xaf_list_len(args) >= 3) &&
                    (!al_truthy(&(xaf_item_has_cmts_p(head(args))))) &&
                    (!al_truthy(&(xaf_item_has_cmts_p(head(tail(args))))))) {
                    let (hdr, body) = xaf_skip_defun_header(tail(tail(args)));
                    let nm_col = (col + hn.len() + 2);
                    let nm_s = xaf_emit_item_body(src, head(args), nm_col);
                    let nm_ml = xaf_has_nl(nm_s);
                    let ps_col = if al_truthy(&(nm_ml)) {
                        al_wrap((col + 2))
                    } else {
                        al_wrap((al_wrap((nm_col + nm_s.len())) + 1))
                    };
                    let ps_sep = (if al_truthy(&(nm_ml)) { concat("\n", xaf_spaces(ps_col)) } else { " " });
                    let ps_s = xaf_emit_item_body(src, head(tail(args)), ps_col);
                    let hdr_col = if al_truthy(&(xaf_has_nl(ps_s))) {
                        al_wrap((col + 2))
                    } else {
                        al_wrap((al_wrap((ps_col + ps_s.len())) + 1))
                    };
                    let hdr_s = xaf_emit_defun_hdr(src, hdr, col, hdr_col);
                    let b_s = xaf_emit_lines_loop(src, body, al_wrap((col + 2)), None);
                    xaf_emit_close(concat("(", hd_s, " ", nm_s, ps_sep, ps_s, hdr_s, "\n", b_s), trail, al_wrap((col + 2)))
                } else if (((hn == "mv-let") || (hn == "bind")) &&
                    (xaf_list_len(args) >= 3) &&
                    (!al_truthy(&(xaf_item_has_cmts_p(head(args)))))) {
                    let vs_s = xaf_emit_item_body(src, head(args), (col + hn.len() + 2));
                    let pr_it = head(tail(args));
                    let pr_s = xaf_emit_item_body(src, pr_it, (col + hn.len() + 3 + vs_s.len()));
                    let b_s = xaf_emit_lines_loop(src, tail(tail(args)), al_wrap((col + 2)), None);
                    let hdr = if (xaf_item_triv(pr_it).is_none() &&
                            (!al_truthy(&(xaf_has_nl(pr_s)))) &&
                            ((col + hn.len() + 4 + vs_s.len() + pr_s.len()) <= 84)) {
                        concat("(", hd_s, " ", vs_s, " ", pr_s, "\n")
                    } else {
                        concat("(", hd_s, " ", vs_s, "\n", xaf_emit_triv(xaf_item_triv(pr_it), al_wrap((col + 2)), None), xaf_spaces(al_wrap((col + 2))), xaf_emit_item_body(src, pr_it, al_wrap((col + 2))), "\n")
                    };
                    xaf_emit_close(concat(hdr, b_s), trail, al_wrap((col + 2)))
                } else if ((hn == "lambda") && pairp(args) && (!al_truthy(&(xaf_item_has_cmts_p(head(args)))))) {
                    let (lhdr, lbody) = xaf_skip_lambda_header(tail(args));
                    let ps_col = (col + hn.len() + 2);
                    let ps_s = xaf_emit_item_body(src, head(args), ps_col);
                    let hdr_col = if al_truthy(&(xaf_has_nl(ps_s))) {
                        al_wrap((col + 2))
                    } else {
                        al_wrap((al_wrap((ps_col + ps_s.len())) + 1))
                    };
                    let hdr_s = xaf_emit_defun_hdr(src, lhdr, col, hdr_col);
                    let rest_s = if lbody.is_none() {
                        ""
                    } else {
                        concat("\n", xaf_emit_lines_loop(src, lbody, al_wrap((col + 2)), None))
                    };
                    xaf_emit_close(concat("(", hd_s, " ", ps_s, hdr_s, rest_s), trail, al_wrap((col + 2)))
                } else if (pairp(args) &&
                    ((hn == "case") || (hn == "match") || (hn == "module")) &&
                    (!al_truthy(&(xaf_item_has_cmts_p(head(args)))))) {
                    let a0_s = xaf_emit_item_body(src, head(args), (col + hn.len() + 2));
                    let rest_s = if tail(args).is_none() {
                        ""
                    } else {
                        concat("\n", xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None))
                    };
                    xaf_emit_close(concat("(", hd_s, " ", a0_s, rest_s), trail, al_wrap((col + 2)))
                } else if (pairp(args) &&
                    al_truthy(&(xaf_trait_impl_head_p(hn))) &&
                    al_eq(al_at(xaf_item_node(head(args)), 0), sym("list"))) {
                    xaf_emit_trait_impl(src, hn, args, hd_s, trail, col)
                } else if ((hn == "progn") || (hn == "with-arena") || (hn == "recv-match")) {
                    if args.is_none() {
                        xaf_emit_close(concat("(", hd_s), trail, al_wrap((col + 2)))
                    } else {
                        xaf_emit_close(concat("(", hd_s, "\n", xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
                    }
                } else if al_truthy(&({
                    let bn = xaf_base_sym_name(hn);
                    (
                        pairp(args) &&
                        (
                            (xaf_list_len(args) >= 3) &&
                            ((bn == "if-let") || ((bn == "when") || ((bn == "unless") || (bn == "when-let"))))
                        )
                    )
                })) {
                    let a0_it = head(args);
                    let a0_s = xaf_emit_item_body(src, a0_it, (col + 2 + hd_s.len()));
                    let rest_s = xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None);
                    if (xaf_item_triv(a0_it).is_none() &&
                        (!al_truthy(&(xaf_has_nl(a0_s)))) &&
                        ((col + 3 + hd_s.len() + a0_s.len()) <= 76)) {
                        xaf_emit_close(concat("(", hd_s, " ", a0_s, "\n", rest_s), trail, al_wrap((col + 2)))
                    } else {
                        xaf_emit_close(concat("(", hd_s, "\n", xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
                    }
                } else {
                    let inl = if (trail.is_none() && (!al_truthy(&(xaf_has_nl(hd_s))))) {
                        xaf_emit_inline_args(src, args, (col + 1 + hd_s.len()), None)
                    } else {
                        None
                    };
                    if ((!inl.is_none()) && ((col + 2 + hd_s.len() + inl.len()) <= 80)) {
                        concat("(", hd_s, inl, ")")
                    } else if args.is_none() {
                        xaf_emit_close(concat("(", hd_s), trail, al_wrap((col + 2)))
                    } else {
                        let a0_it = head(args);
                        let a0_s = xaf_emit_item_body(src, a0_it, (col + 2 + hd_s.len()));
                        if (xaf_item_triv(a0_it).is_none() &&
                            (!al_truthy(&(xaf_has_nl(a0_s)))) &&
                            ((col + 3 + hd_s.len() + a0_s.len()) <= 76)) {
                            let rest_s = if tail(args).is_none() {
                                ""
                            } else {
                                concat("\n", xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None))
                            };
                            xaf_emit_close(concat("(", hd_s, " ", a0_s, rest_s), trail, al_wrap((col + 2)))
                        } else {
                            xaf_emit_close(concat("(", hd_s, "\n", xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
                        }
                    }
                }
            }
        } else {
            ""
        }
    }
}

/// Render top-level CST items as fragments for a single final join with the shebang and trailing trivia.
pub fn xaf_emit_top_loop(src: Val, items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        let tr = xaf_emit_triv(xaf_item_triv(it), 0, None);
        let bs = xaf_emit_item_body(src, it, 0);
        xaf_emit_top_loop(src, tail(items), cons("\n", cons(bs, cons(tr, acc))))
    }
}

/// Join formatted fragments once before checking the output against the compiler reader.
pub fn xaf_emit_checked(src: String, sb_pfx: String, items: Val, trail: Val) -> Val {
    let gitems = xaf_guard_lead_shebang(sb_pfx, items);
    let body = xaf_emit_top_loop(src, gitems, vec![sb_pfx]);
    let out = bytes_concat(reverse(cons(xaf_emit_triv(trail, 0, None), body)));
    xaf_checked_out(sb_pfx, out)
}

/// The compiler's own reader (pure builtin try-parse-lisp) is the oracle for what is valid source. Run it inside
/// an arena and drop the parsed AST immediately on ok so large files never pin tens of MB on the GC heap.
pub fn xaf_ref_parse(src: String) -> XafParseRes {
    {
        // with-arena
        let r = try_parse_lisp(src);
        if al_eq(al_at(r, 0), sym("ok")) {
            cons(true, None)
        } else {
            cons(None, al_at(r, 1))
        }
    }
}

/// Bar-quote a bare atom (escaping '|' and '\') so a leading `#!` symbol cannot become a byte-0 shebang.
pub fn xaf_bar_escape_atom(s: String, i: i64, n: i64, acc: XafStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(cons("|", acc)))
    } else {
        let c = al_at(s, i);
        if (c == 124) {
            xaf_bar_escape_atom(s, al_wrap((i + 1)), n, cons("\\|", acc))
        } else if (c == 92) {
            xaf_bar_escape_atom(s, al_wrap((i + 1)), n, cons("\\\\", acc))
        } else {
            xaf_bar_escape_atom(s, al_wrap((i + 1)), n, cons((&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Guard the first top-level item against starting at byte offset 0 with `#!` when the input had no shebang.
pub fn xaf_guard_lead_shebang(sb_pfx: String, items: Val) -> Val {
    if ((sb_pfx.len() > 0) || items.is_none()) {
        items
    } else {
        let it = head(items);
        let nd = xaf_item_node(it);
        if (xaf_item_triv(it).is_none() &&
            al_eq(al_at(nd, 0), sym("atom")) &&
            al_truthy(&({
                let raw = al_at(nd, 1);
                ((raw.len() >= 2) && ((al_at(raw, 0) == 35) && (al_at(raw, 1) == 33)))
            }))) {
            let raw = al_at(nd, 1);
            let qraw = xaf_bar_escape_atom(raw, 0, raw.len(), vec!["|"]);
            let nnd = vec![sym("atom"), qraw, al_at(nd, 2), -1, -1, 0, true];
            cons(xaf_mk_item(None, nnd, xaf_item_eol(it)), tail(items))
        } else {
            items
        }
    }
}

/// Advance past ASCII whitespace and `;`-to-newline comments during zero-CST raw prescanning.
// local
fn xaf_raw_skip_ws(src: String, i: i64, n: i64) -> i64 {
    let p = bytes_skip_ws(src, i);
    if (p >= n) {
        n
    } else if (al_at(src, p) == 59) {
        let nl = bytes_find_byte(src, al_wrap((p + 1)), 10);
        if (nl < 0) {
            n
        } else {
            xaf_raw_skip_ws(src, al_wrap((nl + 1)), n)
        }
    } else {
        p
    }
}

/// Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, returning `(values ok next-pos)` without CST allocation.
// local
fn xaf_raw_skip_balanced(src: String, i: i64, n: i64, depth: i64) -> Val {
    let p = xaf_raw_skip_ws(src, i, n);
    if (p >= n) {
        (None, n)
    } else {
        let c = al_at(src, p);
        if (c == 41) {
            if (depth <= 1) {
                (true, al_wrap((p + 1)))
            } else {
                xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, al_wrap((depth - 1)))
            }
        } else if (c == 40) {
            xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, al_wrap((depth + 1)))
        } else if ((c == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, al_wrap((depth + 1)))
        } else if ((c == 34) || (c == 124)) {
            let (ok, end_pos, _ls) = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, c, 0);
            if ok.is_none() {
                (None, n)
            } else {
                xaf_raw_skip_balanced(src, end_pos, n, depth)
            }
        } else if ((c == 39) || (c == 96)) {
            xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, depth)
        } else if (c == 44) {
            let step = (if ((al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 64)) { 2 } else { 1 });
            xaf_raw_skip_balanced(src, al_wrap((p + step)), n, depth)
        } else {
            let end = bytes_scan_atom(src, p);
            xaf_raw_skip_balanced(src, (if (end <= p) { al_wrap((p + 1)) } else { end }), n, depth)
        }
    }
}

/// Skip one single raw datum (used for quoted forms that `xaf-items-have-uq-or-imp-loop` does not descend into).
// local
fn xaf_raw_skip_datum(src: String, i: i64, n: i64) -> Val {
    let p = xaf_raw_skip_ws(src, i, n);
    if (p >= n) {
        (None, n)
    } else {
        let c = al_at(src, p);
        if (c == 41) {
            (None, p)
        } else if (c == 40) {
            xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, 1)
        } else if ((c == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, 1)
        } else if ((c == 34) || (c == 124)) {
            let (ok, end_pos, _ls) = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, c, 0);
            if ok.is_none() {
                (None, n)
            } else {
                (true, end_pos)
            }
        } else if ((c == 39) || (c == 96)) {
            xaf_raw_skip_datum(src, al_wrap((p + 1)), n)
        } else if (c == 44) {
            let step = (if ((al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 64)) { 2 } else { 1 });
            xaf_raw_skip_datum(src, al_wrap((p + step)), n)
        } else {
            let end = bytes_scan_atom(src, p);
            (true, (if (end <= p) { al_wrap((p + 1)) } else { end }))
        }
    }
}

/// Scan a balanced list body (`depth >= 1`) without building CST nodes, tracking whether any unquoted `(import ...)` or non-cap `!Type` appears.
// local
fn xaf_scan_uq_and_skip(src: String, i: i64, n: i64, depth: i64, at_head: bool, has_uq: bool) -> Val {
    let p = xaf_raw_skip_ws(src, i, n);
    if (p >= n) {
        (None, n, has_uq)
    } else {
        let c = al_at(src, p);
        if (c == 41) {
            if (depth <= 1) {
                (true, al_wrap((p + 1)), has_uq)
            } else {
                xaf_scan_uq_and_skip(src, al_wrap((p + 1)), n, al_wrap((depth - 1)), None, has_uq)
            }
        } else if (c == 40) {
            if al_truthy(&(has_uq)) {
                let (ok, end) = xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, al_wrap((depth + 1)));
                (ok, end, true)
            } else {
                xaf_scan_uq_and_skip(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), true, None)
            }
        } else if ((c == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            let (ok, end) = xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, 1);
            if ok.is_none() {
                (None, n, has_uq)
            } else {
                xaf_scan_uq_and_skip(src, end, n, depth, None, has_uq)
            }
        } else if ((c == 39) || (c == 96) || (c == 44)) {
            let step = if ((c == 44) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 64)) {
                2
            } else {
                1
            };
            let (ok, end) = xaf_raw_skip_datum(src, al_wrap((p + step)), n);
            if ok.is_none() {
                (None, n, has_uq)
            } else {
                xaf_scan_uq_and_skip(src, end, n, depth, None, has_uq)
            }
        } else if (c == 34) {
            let (ok, end, _ls) = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 34, 0);
            if ok.is_none() {
                (None, n, has_uq)
            } else {
                xaf_scan_uq_and_skip(src, end, n, depth, None, has_uq)
            }
        } else if (c == 124) {
            let (ok, end, _ls) = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 124, 0);
            if ok.is_none() {
                (None, n, has_uq)
            } else {
                let nuq = if al_truthy(&(has_uq)) {
                    true
                } else {
                    {
                        let low = xaf_bar_low((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                        al_or(
                            (if al_truthy(&(at_head)) { (low == "import") } else { None }),
                            || ((low.len() > 1) && ((al_at(low, 0) == 33) && (!al_truthy(&(xaf_cap_sym_p(low))))))
                        )
                    }
                };
                if al_truthy(&(nuq)) {
                    let (ok2, end2) = xaf_raw_skip_balanced(src, end, n, depth);
                    (ok2, end2, true)
                } else {
                    xaf_scan_uq_and_skip(src, end, n, depth, None, None)
                }
            }
        } else {
            let end = bytes_scan_atom(src, p);
            let nuq = (if al_truthy(&(has_uq)) { true } else { (if ((c == 33) && (al_wrap((end - p)) > 1)) { (!(al_truthy(&(xaf_cap_sym_p(xaf_fast_downcase((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))))) } else { (if (al_truthy(&(at_head)) && (al_wrap((end - p)) == 6) && ((c == 105) || (c == 73))) { (xaf_fast_downcase((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) == "import") } else { None }) }) });
            if al_truthy(&(nuq)) {
                let (ok2, end2) = xaf_raw_skip_balanced(src, end, n, depth);
                (ok2, end2, true)
            } else {
                xaf_scan_uq_and_skip(src, end, n, depth, None, None)
            }
        }
    }
}

/// Extract the lowercased function name (second token or `(name ...)` head) from a raw `(def* ...)` header.
// local
fn xaf_raw_peek_defun_name(src: String, i: i64, n: i64) -> Val {
    let p0 = xaf_raw_skip_ws(src, i, n);
    if (p0 >= n) {
        None
    } else {
        let c0 = al_at(src, p0);
        let p = (if (c0 == 40) { xaf_raw_skip_ws(src, al_wrap((p0 + 1)), n) } else { p0 });
        if (p >= n) {
            None
        } else {
            let c = al_at(src, p);
            if ((c == 40) || (c == 41) || (c == 34) || (c == 39) || (c == 96) || (c == 44)) {
                None
            } else if (c == 124) {
                let (ok, end, _ls) = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 124, 0);
                if al_truthy(&(ok)) {
                    xaf_bar_low((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                } else {
                    None
                }
            } else {
                let end = bytes_scan_atom(src, p);
                let raw = (&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if (((c == 45) || (c == 43) || ((c >= 48) && (c <= 57))) && al_truthy(&(xaf_atom_is_num_p(raw)))) {
                    None
                } else {
                    xaf_fast_downcase(raw)
                }
            }
        }
    }
}

/// Confirm a raw `has-uq` hit on one top-level form at offset `p` via exact CST `xaf-items-have-uq-or-imp-loop` inside an arena.
// local
fn xaf_stream_confirm_uq(src: String, p: i64, n: i64) -> Symbol {
    {
        // with-arena
        let (st, it, _end, _ls) = xaf_parse_one_loop(src, p, n, 0, None, None, None);
        if (!(al_eq(st, sym("ok")))) {
            sym("err")
        } else if al_truthy(&(xaf_items_have_uq_or_imp_loop(vec![it], None))) {
            sym("yes")
        } else {
            sym("no")
        }
    }
}

/// Preserve declarations for scope analysis instead of skipping them as raw data.
// local
fn xaf_prescan_decl(src: String, pos: i64, n: i64, decls: Vec<Vec<Val>>, ldefs: HashMap<Val, Val>, has_uq: bool) -> Val {
    let (st, item, end, _ls) = xaf_parse_one_loop(src, pos, n, 0, None, None, None);
    if al_eq(st, sym("ok")) {
        xaf_stream_prescan(src, end, n, cons(item, decls), ldefs, has_uq)
    } else {
        (sym("err"), None, ldefs, has_uq)
    }
}

/// Skip a non-declaration list, confirming the first suspected unique type or import against exact CST syntax.
// local
fn xaf_prescan_list_body(src: String, start: i64, body: i64, n: i64, decls: Vec<Vec<Val>>, ldefs: HashMap<Val, Val>, has_uq: bool, scan_uq: bool) -> Val {
    let (ok, end, found_uq) = xaf_scan_uq_and_skip(src, body, n, 1, None, scan_uq);
    if ok.is_none() {
        (sym("err"), None, ldefs, has_uq)
    } else if ((!al_truthy(&(has_uq))) && al_truthy(&(found_uq))) {
        let cf = xaf_stream_confirm_uq(src, start, n);
        if al_eq(cf, sym("err")) {
            (sym("err"), None, ldefs, has_uq)
        } else {
            xaf_stream_prescan(src, end, n, decls, ldefs, al_eq(cf, sym("yes")))
        }
    } else {
        xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)
    }
}

/// Pass 1 of streaming formatter: scan top-level forms collecting declaration CST items, local def names, and `!Type`/`import` presence.
// local
fn xaf_stream_prescan(src: String, i: i64, n: i64, decls: Vec<Vec<Val>>, ldefs: HashMap<Val, Val>, has_uq: bool) -> Val {
    let p = xaf_raw_skip_ws(src, i, n);
    if (p >= n) {
        (sym("ok"), reverse(decls), ldefs, has_uq)
    } else {
        let c = al_at(src, p);
        if (c == 41) {
            (sym("err"), None, ldefs, has_uq)
        } else if ((c == 39) || (c == 96) || (c == 44)) {
            let step = if ((c == 44) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 64)) {
                2
            } else {
                1
            };
            let (ok, end) = xaf_raw_skip_datum(src, al_wrap((p + step)), n);
            if ok.is_none() {
                (sym("err"), None, ldefs, has_uq)
            } else {
                xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)
            }
        } else if ((c == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            let (ok, end) = xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, 1);
            if ok.is_none() {
                (sym("err"), None, ldefs, has_uq)
            } else {
                xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)
            }
        } else if (c == 34) {
            let (ok, end, _ls) = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 34, 0);
            if ok.is_none() {
                (sym("err"), None, ldefs, has_uq)
            } else {
                xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)
            }
        } else if (c == 124) {
            let (ok, end, _ls) = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 124, 0);
            if ok.is_none() {
                (sym("err"), None, ldefs, has_uq)
            } else {
                let nuq = if al_truthy(&(has_uq)) {
                    has_uq
                } else {
                    {
                        let low = xaf_bar_low((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                        ((low.len() > 1) && ((al_at(low, 0) == 33) && (!al_truthy(&(xaf_cap_sym_p(low))))))
                    }
                };
                xaf_stream_prescan(src, end, n, decls, ldefs, nuq)
            }
        } else if (c == 40) {
            let hp = xaf_raw_skip_ws(src, al_wrap((p + 1)), n);
            if (hp >= n) {
                (sym("err"), None, ldefs, has_uq)
            } else {
                let hc = al_at(src, hp);
                if (hc == 41) {
                    xaf_stream_prescan(src, al_wrap((hp + 1)), n, decls, ldefs, has_uq)
                } else if (hc == 124) {
                    xaf_prescan_decl(src, p, n, decls, ldefs, has_uq)
                } else if ((hc == 40) ||
                    (hc == 34) ||
                    (hc == 39) ||
                    (hc == 96) ||
                    (hc == 44) ||
                    ((hc == 35) && (al_wrap((hp + 1)) < n) && (al_at(src, al_wrap((hp + 1))) == 40))) {
                    xaf_prescan_list_body(src, p, hp, n, decls, ldefs, has_uq, has_uq)
                } else {
                    let hend = bytes_scan_atom(src, hp);
                    let hlen = al_wrap((hend - hp));
                    let hn = xaf_fast_downcase((&src[hp..hend] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                    if (hn == "module") {
                        let (ok, end) = xaf_raw_skip_balanced(src, hend, n, 1);
                        if ok.is_none() {
                            (sym("err"), None, ldefs, has_uq)
                        } else if (al_wrap((al_wrap((end - p)) * 4)) > n) {
                            (sym("fallback"), None, ldefs, has_uq)
                        } else {
                            xaf_prescan_decl(src, p, n, decls, ldefs, has_uq)
                        }
                    } else if ((hn == "defmacro") ||
                        (hn == "import") ||
                        (hn == "type") ||
                        (hn == "struct") ||
                        (hn == "defstruct") ||
                        (hn == "data") ||
                        (hn == "trait") ||
                        (hn == "impl")) {
                        xaf_prescan_decl(src, p, n, decls, ldefs, has_uq)
                    } else if al_truthy(&(xaf_defun_head_p(hn))) {
                        let hp2 = xaf_raw_skip_ws(src, hend, n);
                        let poly_hdr = ((hp2 < n) && (al_at(src, hp2) == 40));
                        let fn_ = xaf_raw_peek_defun_name(src, hend, n);
                        let ldefs2 = (if fn_.is_none() { ldefs } else { map_put(ldefs, fn_, true) });
                        if al_truthy(&(poly_hdr)) {
                            xaf_prescan_decl(src, p, n, decls, ldefs2, has_uq)
                        } else {
                            xaf_prescan_list_body(src, p, hend, n, decls, ldefs2, has_uq, has_uq)
                        }
                    } else {
                        let nuq0 = if al_truthy(&(has_uq)) {
                            has_uq
                        } else {
                            ((hc == 33) && ((hlen > 1) && (!al_truthy(&(xaf_cap_sym_p(hn))))))
                        };
                        xaf_prescan_list_body(src, p, hend, n, decls, ldefs, has_uq, nuq0)
                    }
                }
            }
        } else {
            let end = bytes_scan_atom(src, p);
            let nuq = if al_truthy(&(has_uq)) {
                has_uq
            } else {
                (
                    (c == 33) &&
                    (
                        (al_wrap((end - p)) > 1) &&
                        (!(al_truthy(&(xaf_cap_sym_p(xaf_fast_downcase((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))))))
                    )
                )
            };
            xaf_stream_prescan(src, end, n, decls, ldefs, nuq)
        }
    }
}

/// Pass 2 of streaming formatter: parse and check one top-level form at a time inside its own small arena.
// local
fn xaf_stream_check_loop(src: String, pos: i64, n: i64, ls: i64, b0: HashMap<Val, Val>, flags: Vec<Val>) -> Symbol {
    let step = {
        let (st, it, next_pos, next_ls) = xaf_parse_one_loop(src, pos, n, ls, None, None, None);
        if al_eq(st, sym("eof")) {
            vec![sym("eof"), next_pos, next_ls]
        } else if al_eq(st, sym("err")) {
            vec![sym("err"), 0, 0]
        } else {
            let nd = xaf_item_node(it);
            if (xaf_list_head_low(nd) == "type") {
                vec![sym("ok"), next_pos, next_ls]
            } else {
                let (chg, _nd2) = xaf_xform_node(nd, b0, flags);
                vec![(if al_truthy(&(chg)) { sym("changed") } else { sym("ok") }), next_pos, next_ls]
            }
        }
    };
    let st = al_at(step, 0);
    if al_eq(st, sym("ok")) {
        xaf_stream_check_loop(src, al_at(step, 1), n, al_at(step, 2), b0, flags)
    } else if al_eq(st, sym("eof")) {
        sym("clean")
    } else if al_eq(st, sym("changed")) {
        sym("changed")
    } else {
        sym("err")
    }
}

/// Format already-parsed CST items (building scope tables, transforming, emitting, and checking rewritten output).
// local
fn xaf_format_parsed(src: String, flags: Vec<Val>, items: Val, trail: Val) -> Val {
    let sb_pfx = (&src[0..xaf_shebang_end(src)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    let has_uq = xaf_items_have_uq_or_imp_loop(items, None);
    let init_b = if al_truthy(&(has_uq)) {
        map_put(HashMap::new(), "__xaf_uq_file__", true)
    } else {
        HashMap::new()
    };
    let (b0, mmods, mexports) = xaf_collect_macros_with_mods(items, init_b);
    if al_truthy(&(al_vec_get_or(flags, 4, None))) {
        let fctx0 = xaf_build_fold_ctx_init(items, None, None);
        let aconf = xaf_collect_alias_conflicts(items, mmods, HashMap::new());
        let tim = xaf_collect_trait_impl_defs(items, HashMap::new());
        let b0t = (if (tim.len() == 0) { b0 } else { map_put(b0, "__xaf_tim_defs__", tim) });
        let b1 = map_put(map_put(map_put(map_put(b0t, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", al_at(fctx0, 2)), "__xaf_fold_ctx__", fctx0);
        let (chg, items2) = xaf_xform_scope_items(items, b1, flags, mmods, mexports, aconf, None, None);
        if (!al_truthy(&(chg))) {
            (true, None, src)
        } else {
            xaf_emit_checked(src, sb_pfx, items2, trail)
        }
    } else {
        let (chg, items2) = xaf_xform_decl_items(items, b0, flags, None, None);
        if (!al_truthy(&(chg))) {
            (true, None, src)
        } else {
            xaf_emit_checked(src, sb_pfx, items2, trail)
        }
    }
}

/// Parse, collect scope/macro tables, transform, emit, and re-parse-check a source string.
pub fn xaf_format_checked(src: String, flags: Vec<Val>) -> Val {
    let (ok, items, trail) = xaf_parse_cst(src);
    if ok.is_none() {
        (None, concat("internal reader disagreement (parse-lisp accepts this source): ", items), None)
    } else {
        xaf_format_parsed(src, flags, items, trail)
    }
}

/// Run full-file CST formatting inside an arena, deferring `xaf-ref-parse` to syntax-error fallback and rewritten-output validation.
// local
fn xaf_format_full(src: String, flags: Vec<Val>) -> Val {
    let res = {
        let (ok, items, trail) = xaf_parse_cst(src);
        if ok.is_none() {
            vec![sym("parse-err"), items, None]
        } else {
            let (fok, chg, out) = xaf_format_parsed(src, flags, items, trail);
            vec![fok, chg, out]
        }
    };
    if al_eq(al_at(res, 0), sym("parse-err")) {
        let ref_ = xaf_ref_parse(src);
        if al_truthy(&(head(ref_))) {
            (None, concat("internal reader disagreement (parse-lisp accepts this source): ", al_at(res, 1)), None)
        } else {
            (None, tail(ref_), None)
        }
    } else {
        (al_at(res, 0), al_at(res, 1), al_at(res, 2))
    }
}

/// Verify rewritten output still parses and preserves the exact byte-0 shebang prefix (fail closed).
pub fn xaf_checked_out(sb_pfx: String, out: String) -> Val {
    let chk = xaf_ref_parse(out);
    let out_sb = (&out[0..xaf_shebang_end(out)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    if head(chk).is_none() {
        (None, concat("internal error: rewritten output does not parse: ", tail(chk)), None)
    } else if (!(out_sb == sb_pfx)) {
        (None, "internal error: rewritten output altered byte-0 shebang prefix", None)
    } else {
        (true, true, out)
    }
}

/// Public formatting pipeline: use per-form arena streaming on large standard-mode inputs, falling back to full-file CST emit on edits or `try-parse-lisp` on parse errors.
pub fn xaf_format_source(src: String, flags: Vec<Val>) -> Val {
    let n = src.len();
    if (al_truthy(&(al_vec_get_or(flags, 4, None))) || (n <= 4096)) {
        xaf_format_full(src, flags)
    } else {
        let sb_end = xaf_shebang_end(src);
        let start = if ((sb_end > 0) && (al_at(src, al_wrap((sb_end - 1))) == 10)) {
            al_wrap((sb_end - 1))
        } else {
            sb_end
        };
        let (pst, decls, ldefs, has_uq0) = xaf_stream_prescan(src, sb_end, n, None, HashMap::new(), None);
        if al_eq(pst, sym("err")) {
            xaf_format_full(src, flags)
        } else if al_eq(pst, sym("fallback")) {
            xaf_format_full(src, flags)
        } else {
            let has_uq = (if al_truthy(&(has_uq0)) { has_uq0 } else { xaf_items_have_uq_or_imp_loop(decls, None) });
            let init_b0 = if al_truthy(&(has_uq)) {
                map_put(HashMap::new(), "__xaf_uq_file__", true)
            } else {
                HashMap::new()
            };
            let init_b = (if (ldefs.len() > 0) { map_put(init_b0, "__xaf_ldef_set__", ldefs) } else { init_b0 });
            let (b0, _mm, _me) = xaf_collect_macros_with_mods(decls, init_b);
            let res = xaf_stream_check_loop(src, start, n, sb_end, b0, flags);
            if al_eq(res, sym("clean")) {
                (true, None, src)
            } else {
                xaf_format_full(src, flags)
            }
        }
    }
}

/// Lexicographically compare two strings byte-by-byte for deterministic candidate tie-breaking.
pub fn xaf_disc_str_cmp_loop(a: String, b: String, i: i64, na: i64, nb: i64) -> i64 {
    if ((i >= na) && (i >= nb)) {
        0
    } else if (i >= na) {
        -1
    } else if (i >= nb) {
        1
    } else {
        let ca = al_at(a, i);
        let cb = al_at(b, i);
        if (ca < cb) {
            -1
        } else if (ca > cb) {
            1
        } else {
            xaf_disc_str_cmp_loop(a, b, al_wrap((i + 1)), na, nb)
        }
    }
}

/// Compare two canonical template strings to guarantee deterministic MDL ranking order.
pub fn xaf_disc_str_cmp(a: String, b: String) -> i64 {
    xaf_disc_str_cmp_loop(a, b, 0, a.len(), b.len())
}

/// Check that a CLI argument consists solely of ASCII decimal digits.
pub fn xaf_disc_all_digits_p(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xaf_disc_all_digits_p(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Parse a bounded non-negative CLI integer (<= 9 digits, rejecting BigInt overflow).
pub fn xaf_disc_parse_nonneg_int(s: Val) -> Val {
    let n = s.len();
    if ((n > 0) && (n <= 9) && al_truthy(&(xaf_disc_all_digits_p(s, 0, n)))) {
        (true, (s as i64))
    } else {
        (None, 0)
    }
}

/// Verify that a `--discover-prefix` string contains only printable non-delimiter, non-slash ASCII bytes.
pub fn xaf_disc_valid_prefix_chars_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let c = al_at(s, i);
        if ((c > 32) && (c < 127) && (!al_truthy(&(xaf_delim_p(c)))) && (!(c == 47))) {
            xaf_disc_valid_prefix_chars_p(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Validate `--discover-prefix` so generated macro names are legal, non-reserved, non-gensym identifiers.
pub fn xaf_disc_valid_prefix_p(pfx: Val) -> Val {
    let n = pfx.len();
    if ((n == 0) || (!(al_truthy(&(xaf_disc_valid_prefix_chars_p(pfx, 0, n)))))) {
        None
    } else {
        let sample = concat(pfx, "1");
        let low = string_downcase(sample);
        if (!al_truthy(&(xaf_atom_is_num_p(sample)))) {
            if al_truthy(&(xaf_valid_macro_binder_p(low))) {
                ((!al_truthy(&(xaf_t2_reserved_name_p(low)))) && (!al_truthy(&(xaf_is_gs_sym_p(low)))))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Explicit-stack node counter that stops early once a subtree exceeds the size cap.
pub fn xaf_disc_node_count_loop(stk: Val, acc: Val, cap: Val) -> Val {
    if stk.is_none() {
        acc
    } else if (acc > cap) {
        acc
    } else {
        let nd = head(stk);
        let rem = tail(stk);
        let k = al_at(nd, 0);
        let acc1 = al_wrap((acc + 1));
        if al_eq(k, sym("atom")) {
            xaf_disc_node_count_loop(rem, acc1, cap)
        } else if al_eq(k, sym("quote")) {
            xaf_disc_node_count_loop(cons(xaf_item_node(al_at(nd, 2)), rem), acc1, cap)
        } else if (al_eq(k, sym("list")) || al_eq(k, sym("vec"))) {
            xaf_disc_node_count_loop(xaf_push_item_nodes(al_at(nd, 1), rem), acc1, cap)
        } else if al_eq(k, sym("dot")) {
            xaf_disc_node_count_loop(cons(xaf_item_node(al_at(nd, 2)), xaf_push_item_nodes(al_at(nd, 1), rem)), acc1, cap)
        } else {
            xaf_disc_node_count_loop(rem, acc1, cap)
        }
    }
}

/// Measure AST node count up to a cap to filter out tiny or oversized discovery sites quickly.
pub fn xaf_disc_node_count_capped(nd: Val, cap: Val) -> Val {
    xaf_disc_node_count_loop(vec![nd], 0, cap)
}

/// Strip source spans and trivia from a list of CST items.
pub fn xaf_disc_strip_spans_items(items: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let nd2 = xaf_disc_strip_spans(xaf_item_node(head(items)));
        xaf_disc_strip_spans_items(tail(items), cons(xaf_mk_item(None, nd2, ""), acc))
    }
}

/// Remove original source spans and comments from a CST node to produce a clean synthetic template.
pub fn xaf_disc_strip_spans(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        vec![sym("atom"), al_at(nd, 1), al_at(nd, 2), -1, -1, -1, al_at(nd, 6)]
    } else if al_eq(k, sym("quote")) {
        vec![
            sym("quote"),
            al_at(nd, 1),
            xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(al_at(nd, 2))), ""),
            -1,
            -1,
            -1
        ]
    } else if al_eq(k, sym("list")) {
        xaf_mk_list_node(xaf_disc_strip_spans_items(al_at(nd, 1), None), None)
    } else if al_eq(k, sym("vec")) {
        vec![sym("vec"), xaf_disc_strip_spans_items(al_at(nd, 1), None), None, -1, -1, -1]
    } else if al_eq(k, sym("dot")) {
        vec![
            sym("dot"),
            xaf_disc_strip_spans_items(al_at(nd, 1), None),
            xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(al_at(nd, 2))), ""),
            None,
            -1,
            -1,
            -1
        ]
    } else {
        nd
    }
}

/// Render list items into a canonical single-spaced string for template deduplication.
pub fn xaf_disc_canon_items(items: Val, acc: Val) -> Val {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = xaf_disc_canon_str(xaf_item_node(head(items)));
        let acc2 = (if acc.is_none() { vec![s] } else { cons(s, cons(" ", acc)) });
        xaf_disc_canon_items(tail(items), acc2)
    }
}

/// Serialize a normalized AST/template into a canonical string key for dedup and tie-breaking.
pub fn xaf_disc_canon_str(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        al_at(nd, 1)
    } else if al_eq(k, sym("quote")) {
        concat(al_at(nd, 1), xaf_disc_canon_str(xaf_item_node(al_at(nd, 2))))
    } else if al_eq(k, sym("list")) {
        concat("(", xaf_disc_canon_items(al_at(nd, 1), None), ")")
    } else if al_eq(k, sym("vec")) {
        concat("#(", xaf_disc_canon_items(al_at(nd, 1), None), ")")
    } else if al_eq(k, sym("dot")) {
        concat("(", xaf_disc_canon_items(al_at(nd, 1), None), " . ", xaf_disc_canon_str(xaf_item_node(al_at(nd, 2))), ")")
    } else {
        ""
    }
}

/// Remove a shadowed symbol from an alpha-renaming map if present.
pub fn xaf_disc_del_if_has(m: Val, k: Val) -> Val {
    if ((!k.is_none()) && m.contains_key(k)) {
        map_del(m, k)
    } else {
        m
    }
}

/// Check whether a local binder node can be safely alpha-renamed to a fresh `vN#` auto-gensym.
pub fn xaf_disc_fresh_binder_p(nd: Val, used: Val) -> Val {
    if al_truthy(&(xaf_is_sym_node(nd))) {
        if al_truthy(&(xaf_valid_macro_binder_p(al_at(nd, 2)))) {
            (
                (!(al_truthy(&(xaf_is_core_sym_p(al_at(nd, 2)))))) &&
                ((!al_truthy(&(xaf_is_gs_node_p(nd)))) && (!(used.contains_key(al_at(nd, 2)))))
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Alpha-normalize `lambda`/`bind` parameter lists (renaming binders when scoped discovery is active).
pub fn xaf_disc_alpha_params(pitems: Val, rmap: Val, used: Val, gcnt: Val, acc: Val) -> Val {
    if pitems.is_none() {
        (xaf_mk_list_node(reverse(acc), None), rmap, used, gcnt)
    } else {
        let pn = xaf_item_node(head(pitems));
        let nm = xaf_param_lhs_sym(pn);
        if (rmap.contains_key(sym("scoped-binders")) && al_truthy(&(xaf_disc_fresh_binder_p(pn, used)))) {
            let gs = concat("v", gcnt.to_string(), "#");
            xaf_disc_alpha_params(tail(pitems), map_put(rmap, nm, gs), map_put(used, nm, true), al_wrap((gcnt + 1)), cons(xaf_mk_sym_item(gs), acc))
        } else {
            xaf_disc_alpha_params(tail(pitems), xaf_disc_del_if_has(rmap, nm), used, gcnt, cons(xaf_mk_item(None, xaf_disc_strip_spans(pn), ""), acc))
        }
    }
}

/// Drop pattern-bound symbols across a list of sub-patterns from the alpha-renaming map.
pub fn xaf_disc_del_pat_vars_items(items: Val, rmap: Val) -> Val {
    if items.is_none() {
        rmap
    } else {
        xaf_disc_del_pat_vars_items(tail(items), xaf_disc_del_pat_vars(xaf_item_node(head(items)), rmap))
    }
}

/// Remove `match` pattern binders from the alpha-renaming map so inner references stay unrenamed.
pub fn xaf_disc_del_pat_vars(pat_nd: Val, rmap: Val) -> Val {
    let k = al_at(pat_nd, 0);
    if al_eq(k, sym("atom")) {
        if al_truthy(&(xaf_is_sym_node(pat_nd))) {
            let low = al_at(pat_nd, 2);
            if ((low == "_") || (low == "nil") || ((low.len() > 0) && (al_at(low, 0) == 58))) {
                rmap
            } else {
                xaf_disc_del_if_has(rmap, low)
            }
        } else {
            rmap
        }
    } else if al_eq(k, sym("quote")) {
        rmap
    } else if al_eq(k, sym("vec")) {
        xaf_disc_del_pat_vars_items(al_at(pat_nd, 1), rmap)
    } else if al_eq(k, sym("dot")) {
        xaf_disc_del_pat_vars(xaf_item_node(al_at(pat_nd, 2)), xaf_disc_del_pat_vars_items(al_at(pat_nd, 1), rmap))
    } else if al_eq(k, sym("list")) {
        let items = al_at(pat_nd, 1);
        if (items.is_none() || (xaf_sym_low(xaf_item_node(head(items))) == "quote")) {
            rmap
        } else {
            xaf_disc_del_pat_vars_items(tail(items), rmap)
        }
    } else {
        rmap
    }
}

/// Alpha-rename fresh `let`/`let*` binders to canonical `v0#`, `v1#`, ... auto-gensyms.
pub fn xaf_disc_alpha_let_bnds(bitems: Val, outer_rmap: Val, cur_rmap: Val, used_orig: Val, gcnt: Val, seq_p: Val, acc: Val) -> Val {
    if bitems.is_none() {
        (reverse(acc), cur_rmap, used_orig, gcnt)
    } else {
        let bi = head(bitems);
        let bnd = xaf_item_node(bi);
        if (al_eq(al_at(bnd, 0), sym("list")) && (xaf_list_len(al_at(bnd, 1)) == 2)) {
            let lhs = xaf_item_node(head(al_at(bnd, 1)));
            let rhs = xaf_item_node(head(tail(al_at(bnd, 1))));
            let eval_rmap = (if al_truthy(&(seq_p)) { cur_rmap } else { outer_rmap });
            let (rhs2, u1, g1) = xaf_disc_alpha_node(rhs, eval_rmap, used_orig, gcnt);
            if al_truthy(&(xaf_disc_fresh_binder_p(lhs, u1))) {
                let sym_2 = al_at(lhs, 2);
                let gs = concat("v", g1.to_string(), "#");
                let lhs2 = vec![sym("atom"), gs, gs, -1, -1, -1, true];
                let nbnd = xaf_mk_list_node(vec![xaf_mk_item(None, lhs2, ""), xaf_mk_item(None, rhs2, "")], None);
                xaf_disc_alpha_let_bnds(tail(bitems), outer_rmap, map_put(cur_rmap, sym_2, gs), map_put(u1, sym_2, true), al_wrap((g1 + 1)), seq_p, cons(xaf_mk_item(None, nbnd, ""), acc))
            } else {
                let nm = xaf_bnd_lhs_sym(bnd);
                let lhs2 = xaf_disc_strip_spans(lhs);
                let nbnd = xaf_mk_list_node(vec![xaf_mk_item(None, lhs2, ""), xaf_mk_item(None, rhs2, "")], None);
                xaf_disc_alpha_let_bnds(tail(bitems), outer_rmap, xaf_disc_del_if_has(cur_rmap, nm), u1, g1, seq_p, cons(xaf_mk_item(None, nbnd, ""), acc))
            }
        } else {
            xaf_disc_alpha_let_bnds(tail(bitems), outer_rmap, cur_rmap, used_orig, gcnt, seq_p, cons(xaf_mk_item(None, xaf_disc_strip_spans(bnd), ""), acc))
        }
    }
}

/// Alpha-normalize every item in a list, threading the fresh-gensym counter.
pub fn xaf_disc_alpha_items(items: Val, rmap: Val, used_orig: Val, gcnt: Val, acc: Val) -> Val {
    if items.is_none() {
        (reverse(acc), used_orig, gcnt)
    } else {
        let (nd2, u1, g1) = xaf_disc_alpha_node(xaf_item_node(head(items)), rmap, used_orig, gcnt);
        xaf_disc_alpha_items(tail(items), rmap, u1, g1, cons(xaf_mk_item(None, nd2, ""), acc))
    }
}

/// Alpha-normalize `case` clause bodies while preserving literal datum keys verbatim.
pub fn xaf_disc_alpha_case_cls(cls: Val, rmap: Val, used_orig: Val, gcnt: Val, acc: Val) -> Val {
    if cls.is_none() {
        (reverse(acc), used_orig, gcnt)
    } else {
        let cnd = xaf_item_node(head(cls));
        if (al_eq(al_at(cnd, 0), sym("list")) && pairp(al_at(cnd, 1))) {
            let k2 = xaf_disc_strip_spans(xaf_item_node(head(al_at(cnd, 1))));
            let (b2, u1, g1) = xaf_disc_alpha_items(tail(al_at(cnd, 1)), rmap, used_orig, gcnt, None);
            let nc = xaf_mk_list_node(cons(xaf_mk_item(None, k2, ""), b2), None);
            xaf_disc_alpha_case_cls(tail(cls), rmap, u1, g1, cons(xaf_mk_item(None, nc, ""), acc))
        } else {
            xaf_disc_alpha_case_cls(tail(cls), rmap, used_orig, gcnt, cons(xaf_mk_item(None, xaf_disc_strip_spans(cnd), ""), acc))
        }
    }
}

/// Alpha-normalize `match`/`recv-match` clause guards and bodies while respecting pattern shadowing.
pub fn xaf_disc_alpha_match_cls(cls: Val, rmap: Val, used_orig: Val, gcnt: Val, acc: Val) -> Val {
    if cls.is_none() {
        (reverse(acc), used_orig, gcnt)
    } else {
        let cnd = xaf_item_node(head(cls));
        if (al_eq(al_at(cnd, 0), sym("list")) && pairp(al_at(cnd, 1)) && pairp(tail(al_at(cnd, 1)))) {
            let pat = xaf_item_node(head(al_at(cnd, 1)));
            let pat2 = xaf_disc_strip_spans(pat);
            let rmap2 = xaf_disc_del_pat_vars(pat, rmap);
            let rest = tail(al_at(cnd, 1));
            if ((xaf_sym_low(xaf_item_node(head(rest))) == ":when") &&
                pairp(tail(rest)) &&
                pairp(tail(tail(rest)))) {
                let (g2, u1, gc1) = xaf_disc_alpha_node(xaf_item_node(head(tail(rest))), rmap2, used_orig, gcnt);
                let (bd2, u2, gc2) = xaf_disc_alpha_items(tail(tail(rest)), rmap2, u1, gc1, None);
                let nc = xaf_mk_list_node(cons(
                    xaf_mk_item(None, pat2, ""),
                    cons(xaf_mk_sym_item(":when"), cons(xaf_mk_item(None, g2, ""), bd2))
                ), None);
                xaf_disc_alpha_match_cls(tail(cls), rmap, u2, gc2, cons(xaf_mk_item(None, nc, ""), acc))
            } else {
                let (bd2, u1, gc1) = xaf_disc_alpha_items(rest, rmap2, used_orig, gcnt, None);
                let nc = xaf_mk_list_node(cons(xaf_mk_item(None, pat2, ""), bd2), None);
                xaf_disc_alpha_match_cls(tail(cls), rmap, u1, gc1, cons(xaf_mk_item(None, nc, ""), acc))
            }
        } else {
            xaf_disc_alpha_match_cls(tail(cls), rmap, used_orig, gcnt, cons(xaf_mk_item(None, xaf_disc_strip_spans(cnd), ""), acc))
        }
    }
}

/// Normalize local binders to canonical `vN#` names so structurally identical expressions cluster together.
pub fn xaf_disc_alpha_node(nd: Val, rmap: Val, used_orig: Val, gcnt: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("atom")) {
        if (al_truthy(&(xaf_is_sym_node(nd))) && rmap.contains_key(al_at(nd, 2))) {
            let gs = rmap.get(al_at(nd, 2));
            (vec![sym("atom"), gs, gs, -1, -1, -1, true], used_orig, gcnt)
        } else {
            (vec![sym("atom"), al_at(nd, 1), al_at(nd, 2), -1, -1, -1, al_at(nd, 6)], used_orig, gcnt)
        }
    } else if al_eq(k, sym("quote")) {
        (xaf_disc_strip_spans(nd), used_orig, gcnt)
    } else if al_eq(k, sym("list")) {
        let items = al_at(nd, 1);
        if items.is_none() {
            (xaf_mk_list_node(None, None), used_orig, gcnt)
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if (hn == "quote") {
                (xaf_disc_strip_spans(nd), used_orig, gcnt)
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (b2, r2, u1, g1) = xaf_disc_alpha_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), rmap, rmap, used_orig, gcnt, (hn == "let*"), None);
                let (bd2, u2, g2) = xaf_disc_alpha_items(tail(tail(items)), r2, u1, g1, None);
                (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)
                ), None), u2, g2)
            } else if ((hn == "lambda") &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (ps2, rmap2, u1, g1) = xaf_disc_alpha_params(al_at(xaf_item_node(head(tail(items))), 1), rmap, used_orig, gcnt, None);
                let (lhdr, lbody) = xaf_skip_lambda_header(tail(tail(items)));
                let lhdr2 = xaf_disc_strip_spans_items(lhdr, None);
                let (bd2, u2, g2) = xaf_disc_alpha_items(lbody, rmap2, u1, g1, None);
                (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, ps2, ""), xaf_append(lhdr2, bd2))
                ), None), u2, g2)
            } else if (((hn == "mv-let") || (hn == "bind")) &&
                (xaf_list_len(items) >= 4) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (p2, u1, g1) = xaf_disc_alpha_node(xaf_item_node(nth(2, items)), rmap, used_orig, gcnt);
                let (vs2, rmap2, u2, g2) = xaf_disc_alpha_params(al_at(xaf_item_node(head(tail(items))), 1), rmap, u1, g1, None);
                let (bd2, u3, g3) = xaf_disc_alpha_items(tail(tail(tail(items))), rmap2, u2, g2, None);
                (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, vs2, ""), cons(xaf_mk_item(None, p2, ""), bd2))
                ), None), u3, g3)
            } else if ((hn == "case") && (xaf_list_len(items) >= 2)) {
                let (k2, u1, g1) = xaf_disc_alpha_node(xaf_item_node(head(tail(items))), rmap, used_orig, gcnt);
                let (c2, u2, g2) = xaf_disc_alpha_case_cls(tail(tail(items)), rmap, u1, g1, None);
                (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, k2, ""), c2)
                ), None), u2, g2)
            } else if ((hn == "match") && (xaf_list_len(items) >= 2)) {
                let (s2, u1, g1) = xaf_disc_alpha_node(xaf_item_node(head(tail(items))), rmap, used_orig, gcnt);
                let (c2, u2, g2) = xaf_disc_alpha_match_cls(tail(tail(items)), rmap, u1, g1, None);
                (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, s2, ""), c2)
                ), None), u2, g2)
            } else if (hn == "recv-match") {
                let (c2, u1, g1) = xaf_disc_alpha_match_cls(tail(items), rmap, used_orig, gcnt, None);
                (xaf_mk_list_node(cons(xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""), c2), None), u1, g1)
            } else {
                let (xs2, u1, g1) = xaf_disc_alpha_items(items, rmap, used_orig, gcnt, None);
                (xaf_mk_list_node(xs2, None), u1, g1)
            }
        }
    } else {
        (xaf_disc_strip_spans(nd), used_orig, gcnt)
    }
}

/// Entry point for alpha-normalizing a candidate site (optionally renaming lambda/bind parameters in scoped mode).
pub fn xaf_disc_alpha_norm(nd: Val, scoped_p: Val) -> Val {
    let (nd2, u, g) = xaf_disc_alpha_node(nd, if al_truthy(&(scoped_p)) {
    map_put(HashMap::new(), sym("scoped-binders"), true)
} else {
    HashMap::new()
}, HashMap::new(), 0);
    nd2
}

/// Push reversed items as `'enter` frames onto the discovery DFS stack in source order.
pub fn xaf_disc_push_rev_frames(ritems: Val, bound: Val, fctx: Val, stk: Val) -> Val {
    if ritems.is_none() {
        stk
    } else {
        xaf_disc_push_rev_frames(tail(ritems), bound, fctx, cons(vec![sym("enter"), xaf_item_node(head(ritems)), bound, fctx], stk))
    }
}

/// Schedule a list of expression items for left-to-right preorder DFS site extraction.
pub fn xaf_disc_push_items(items: Val, bound: Val, fctx: Val, stk: Val) -> Val {
    xaf_disc_push_rev_frames(reverse(items), bound, fctx, stk)
}

/// Collect `(rhs . eval-bound)` pairs and the body scope for `let`/`let*`/`par-let` during site extraction.
pub fn xaf_disc_prep_let_bnds(bitems: Val, eval_bound: Val, cur_bound: Val, seq_p: Val, acc: Val) -> Val {
    if bitems.is_none() {
        (reverse(acc), cur_bound)
    } else {
        let bnd = xaf_item_node(head(bitems));
        if (al_eq(al_at(bnd, 0), sym("list")) && (xaf_list_len(al_at(bnd, 1)) == 2)) {
            let lhs_it = head(al_at(bnd, 1));
            let rhs_nd = xaf_item_node(head(tail(al_at(bnd, 1))));
            let nm = xaf_bnd_lhs_sym(bnd);
            let tag = if al_truthy(&(xaf_lhs_is_uniq_p(xaf_item_node(lhs_it), cur_bound))) {
                sym("uniq")
            } else {
                true
            };
            let eb = (if al_truthy(&(seq_p)) { cur_bound } else { eval_bound });
            let nb = (if nm.is_none() { cur_bound } else { map_put(cur_bound, nm, tag) });
            xaf_disc_prep_let_bnds(tail(bitems), eval_bound, nb, seq_p, cons(cons(rhs_nd, eb), acc))
        } else {
            xaf_disc_prep_let_bnds(tail(bitems), eval_bound, cur_bound, seq_p, acc)
        }
    }
}

/// Push reversed `(node . bound)` pairs onto the discovery DFS stack.
pub fn xaf_disc_push_pairs_rev(rpairs: Val, fctx: Val, stk: Val) -> Val {
    if rpairs.is_none() {
        stk
    } else {
        let p = head(rpairs);
        xaf_disc_push_pairs_rev(tail(rpairs), fctx, cons(vec![sym("enter"), head(p), tail(p), fctx], stk))
    }
}

/// Schedule `case` clause body expressions onto the discovery DFS stack.
pub fn xaf_disc_push_case_cls(rcls: Val, bound: Val, fctx: Val, stk: Val) -> Val {
    if rcls.is_none() {
        stk
    } else {
        let cnd = xaf_item_node(head(rcls));
        if (al_eq(al_at(cnd, 0), sym("list")) && pairp(al_at(cnd, 1))) {
            xaf_disc_push_case_cls(tail(rcls), bound, fctx, xaf_disc_push_items(tail(al_at(cnd, 1)), bound, fctx, stk))
        } else {
            xaf_disc_push_case_cls(tail(rcls), bound, fctx, stk)
        }
    }
}

/// Schedule `match`/`recv-match` clause guards and bodies with pattern variables bound.
pub fn xaf_disc_push_match_cls(rcls: Val, bound: Val, fctx: Val, stk: Val) -> Val {
    if rcls.is_none() {
        stk
    } else {
        let cnd = xaf_item_node(head(rcls));
        if (al_eq(al_at(cnd, 0), sym("list")) && pairp(al_at(cnd, 1)) && pairp(tail(al_at(cnd, 1)))) {
            let pat_nd = xaf_item_node(head(al_at(cnd, 1)));
            let b1 = xaf_bind_pat_specials(pat_nd, bound);
            let b2 = xaf_bind_pat_vars(pat_nd, b1);
            let rest = tail(al_at(cnd, 1));
            if ((xaf_sym_low(xaf_item_node(head(rest))) == ":when") &&
                pairp(tail(rest)) &&
                pairp(tail(tail(rest)))) {
                let __th_1 = stk;
                let __th_2 = xaf_disc_push_items(tail(tail(rest)), b2, fctx, __th_1);
                let __th_3 = cons(vec![sym("enter"), xaf_item_node(head(tail(rest))), b2, fctx], __th_2);
                xaf_disc_push_match_cls(tail(rcls), bound, fctx, __th_3)
            } else {
                xaf_disc_push_match_cls(tail(rcls), bound, fctx, xaf_disc_push_items(rest, b2, fctx, stk))
            }
        } else {
            xaf_disc_push_match_cls(tail(rcls), bound, fctx, stk)
        }
    }
}

/// Schedule all test and body expressions of `cond` clauses onto the discovery DFS stack.
pub fn xaf_disc_push_cond_cls(rcls: Val, bound: Val, fctx: Val, stk: Val) -> Val {
    if rcls.is_none() {
        stk
    } else {
        let cnd = xaf_item_node(head(rcls));
        if al_eq(al_at(cnd, 0), sym("list")) {
            xaf_disc_push_cond_cls(tail(rcls), bound, fctx, xaf_disc_push_items(al_at(cnd, 1), bound, fctx, stk))
        } else {
            xaf_disc_push_cond_cls(tail(rcls), bound, fctx, stk)
        }
    }
}

/// ->> steps: the expander never macro-expands a symbol step head, so never record
/// the step node itself as a fold site; only its argument subtrees.
pub fn xaf_disc_push_thread_steps(rsteps: Val, bound: Val, fctx: Val, stk: Val) -> Val {
    if rsteps.is_none() {
        stk
    } else {
        let snd = xaf_item_node(head(rsteps));
        if (al_eq(al_at(snd, 0), sym("list")) &&
            pairp(al_at(snd, 1)) &&
            al_truthy(&(xaf_is_sym_node(xaf_item_node(head(al_at(snd, 1))))))) {
            xaf_disc_push_thread_steps(tail(rsteps), bound, fctx, xaf_disc_push_items(tail(al_at(snd, 1)), bound, fctx, stk))
        } else if al_eq(al_at(snd, 0), sym("list")) {
            xaf_disc_push_thread_steps(tail(rsteps), bound, fctx, cons(vec![sym("enter"), snd, bound, fctx], stk))
        } else {
            xaf_disc_push_thread_steps(tail(rsteps), bound, fctx, stk)
        }
    }
}

/// Skip non-expression forms, quotes, contracts, defs, trait/impl declarations, and user/Tier-1 macros during discovery site extraction.
pub fn xaf_disc_skip_form_p(hn: Val, bound: Val) -> Val {
    if (hn == "quote") {
        true
    } else {
        if (hn == "quasiquote") {
            true
        } else {
            if (hn == "unquote") {
                true
            } else {
                if (hn == "unquote-splicing") {
                    true
                } else {
                    if (hn == "defmacro") {
                        true
                    } else {
                        if (hn == "__xa_vec_lit") {
                            true
                        } else {
                            if (hn == "struct") {
                                true
                            } else {
                                if (hn == "defstruct") {
                                    true
                                } else {
                                    if (hn == "data") {
                                        true
                                    } else {
                                        if (hn == "export") {
                                            true
                                        } else {
                                            if (hn == "import") {
                                                true
                                            } else {
                                                if (hn == "extern-c") {
                                                    true
                                                } else {
                                                    if (hn == "export-c") {
                                                        true
                                                    } else {
                                                        if (hn == "law") {
                                                            true
                                                        } else {
                                                            if (hn == "bidi-law") {
                                                                true
                                                            } else {
                                                                if (hn == "verify-theorem") {
                                                                    true
                                                                } else {
                                                                    if (hn == "requires") {
                                                                        true
                                                                    } else {
                                                                        if (hn == "ensures") {
                                                                            true
                                                                        } else {
                                                                            if (hn == "decreases") {
                                                                                true
                                                                            } else {
                                                                                if (hn == "invariant") {
                                                                                    true
                                                                                } else {
                                                                                    if (hn == "def") {
                                                                                        true
                                                                                    } else {
                                                                                        if (hn == "defun") {
                                                                                            true
                                                                                        } else {
                                                                                            if (hn == "def-") {
                                                                                                true
                                                                                            } else {
                                                                                                if (hn == "defun-local") {
                                                                                                    true
                                                                                                } else {
                                                                                                    al_or(
                                                                                                        (if al_truthy(&(xaf_trait_impl_head_p(hn))) { bound.get(hn).is_none() } else { None }),
                                                                                                        || al_or(xaf_is_user_mac_p(hn, bound), || xaf_is_t1_active_head_p(hn, bound))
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
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Explicit-stack DFS over expressions inside a file.
/// Records raw sites #(file-idx in-id nd bound fctx fn-has-cmts file-has-int) in sites-rev and out-id in out-map[in-id].
pub fn xaf_disc_walk_loop(stk: Val, file_idx: Val, fn_has_cmts: Val, file_has_int: Val, seq: Val, sites_rev: Val, out_map: Val) -> Val {
    if stk.is_none() {
        (seq, sites_rev, out_map)
    } else {
        let fr = head(stk);
        let rem = tail(stk);
        let tag = al_at(fr, 0);
        if al_eq(tag, sym("exit")) {
            xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, map_put(out_map, al_at(fr, 1), seq))
        } else {
            let nd = al_at(fr, 1);
            let bound = al_at(fr, 2);
            let fctx = al_at(fr, 3);
            let k = al_at(nd, 0);
            if (!(al_eq(k, sym("list")))) {
                xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, out_map)
            } else {
                let items = al_at(nd, 1);
                if items.is_none() {
                    xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, out_map)
                } else {
                    let hd = xaf_item_node(head(items));
                    let hn = xaf_sym_low(hd);
                    if al_truthy(&(xaf_disc_skip_form_p(hn, bound))) {
                        xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, out_map)
                    } else {
                        let in_id = al_wrap((seq + 1));
                        let rec_ok = ((!hn.is_none()) && (!al_truthy(&(xaf_t2_bad_tmpl_head_p(hd)))));
                        let sites2 = if al_truthy(&(rec_ok)) {
                            cons(vec![file_idx, in_id, nd, bound, fctx, fn_has_cmts, file_has_int], sites_rev)
                        } else {
                            sites_rev
                        };
                        let rem1 = cons(vec![sym("exit"), in_id], rem);
                        let stk2 = (if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                            (xaf_list_len(items) >= 3) &&
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) { {
                            let (rhs_pairs, nb) = xaf_disc_prep_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), bound, bound, (hn == "let*"), None);
                            let s1 = xaf_disc_push_items(tail(tail(items)), nb, fctx, rem1);
                            xaf_disc_push_pairs_rev(reverse(rhs_pairs), fctx, s1)
                        } } else { (if (((hn == "mv-let") || (hn == "bind")) &&
                            (xaf_list_len(items) >= 4) &&
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) { {
                            let b2 = xaf_bind_params_map(al_at(xaf_item_node(head(tail(items))), 1), bound);
                            let s1 = xaf_disc_push_items(tail(tail(tail(items))), b2, fctx, rem1);
                            cons(vec![sym("enter"), xaf_item_node(nth(2, items)), bound, fctx], s1)
                        } } else { (if ((hn == "lambda") &&
                            (xaf_list_len(items) >= 3) &&
                            al_truthy(&(xaf_param_spec_node_p(xaf_item_node(head(tail(items))))))) { {
                            let b2 = xaf_bind_param_spec(xaf_item_node(head(tail(items))), bound);
                            let (_lhdr, lbody) = xaf_skip_lambda_header(tail(tail(items)));
                            xaf_disc_push_items(lbody, b2, fctx, rem1)
                        } } else { (if ((hn == "case") && (xaf_list_len(items) >= 2)) { {
                            let s1 = xaf_disc_push_case_cls(reverse(tail(tail(items))), bound, fctx, rem1);
                            cons(vec![sym("enter"), xaf_item_node(head(tail(items))), bound, fctx], s1)
                        } } else { (if ((hn == "match") && (xaf_list_len(items) >= 2)) { {
                            let s1 = xaf_disc_push_match_cls(reverse(tail(tail(items))), bound, fctx, rem1);
                            cons(vec![sym("enter"), xaf_item_node(head(tail(items))), bound, fctx], s1)
                        } } else { (if (hn == "recv-match") { xaf_disc_push_match_cls(reverse(tail(items)), bound, fctx, rem1) } else { (if (hn == "cond") { xaf_disc_push_cond_cls(reverse(tail(items)), bound, fctx, rem1) } else { (if ((hn == "->>") && pairp(tail(items))) { {
                            let s1 = xaf_disc_push_thread_steps(reverse(tail(tail(items))), bound, fctx, rem1);
                            cons(vec![sym("enter"), xaf_item_node(head(tail(items))), bound, fctx], s1)
                        } } else { xaf_disc_push_items((if hn.is_none() { items } else { tail(items) }), bound, fctx, rem1) }) }) }) }) }) }) }) });
                        xaf_disc_walk_loop(stk2, file_idx, fn_has_cmts, file_has_int, in_id, sites2, out_map)
                    }
                }
            }
        }
    }
}

/// Attach each site's DFS exit timestamp (`out-id`) for O(1) non-overlapping match skipping.
pub fn xaf_disc_finalize_sites(raw_sites: Val, out_map: Val, acc: Val) -> Val {
    if raw_sites.is_none() {
        acc
    } else {
        let s = head(raw_sites);
        let in_id = al_at(s, 1);
        let out_id = out_map.get(in_id);
        xaf_disc_finalize_sites(tail(raw_sites), out_map, cons(
            vec![
                al_at(s, 0),
                in_id,
                (if out_id.is_none() { in_id } else { out_id }),
                al_at(s, 2),
                al_at(s, 3),
                al_at(s, 4),
                al_at(s, 5),
                al_at(s, 6),
                0
            ],
            acc
        ))
    }
}

/// Collect every symbol occurring anywhere in a file so generated macro names never collide.
pub fn xaf_disc_collect_syms_loop(stk: Val, used: Val) -> Val {
    if stk.is_none() {
        used
    } else {
        let nd = head(stk);
        let rem = tail(stk);
        let k = al_at(nd, 0);
        if al_eq(k, sym("atom")) {
            if al_truthy(&(xaf_is_sym_node(nd))) {
                xaf_disc_collect_syms_loop(rem, map_put(used, al_at(nd, 2), true))
            } else {
                xaf_disc_collect_syms_loop(rem, used)
            }
        } else if al_eq(k, sym("quote")) {
            xaf_disc_collect_syms_loop(cons(xaf_item_node(al_at(nd, 2)), rem), used)
        } else if (al_eq(k, sym("list")) || al_eq(k, sym("vec"))) {
            xaf_disc_collect_syms_loop(xaf_push_item_nodes(al_at(nd, 1), rem), used)
        } else if al_eq(k, sym("dot")) {
            xaf_disc_collect_syms_loop(xaf_push_item_nodes(al_at(nd, 1), cons(xaf_item_node(al_at(nd, 2)), rem)), used)
        } else {
            xaf_disc_collect_syms_loop(rem, used)
        }
    }
}

/// Walk top-level definitions in a file, updating import fold contexts and extracting expression sites from function bodies.
pub fn xaf_disc_collect_top_forms(items: Val, bound: Val, fctx: Val, mmods: Val, mexports: Val, aconf: Val, file_idx: Val, seq: Val, sites_rev: Val, out_map: Val) -> Val {
    if items.is_none() {
        (seq, sites_rev, out_map)
    } else {
        let nd = xaf_item_node(head(items));
        if (al_eq(al_at(nd, 0), sym("list")) && pairp(al_at(nd, 1))) {
            let xs = al_at(nd, 1);
            let hn = xaf_sym_low(xaf_item_node(head(xs)));
            if (hn == "import") {
                let fctx2 = xaf_apply_import_to_fctx(nd, fctx, mmods, mexports, aconf);
                let b2 = map_put(bound, "__xaf_fold_ctx__", fctx2);
                xaf_disc_collect_top_forms(tail(items), b2, fctx2, mmods, mexports, aconf, file_idx, seq, sites_rev, out_map)
            } else if (al_truthy(&(xaf_defun_head_p(hn))) &&
                (xaf_list_len(xs) >= 4) &&
                al_truthy(&(xaf_param_spec_node_p(xaf_item_node(nth(2, xs)))))) {
                let hdr_nd = xaf_item_node(head(tail(xs)));
                let p_nd = xaf_item_node(nth(2, xs));
                let b1 = if al_eq(al_at(hdr_nd, 0), sym("list")) {
                    map_put(bound, "__xaf_fn_tparams__", xaf_type_hdr_tparams(hdr_nd))
                } else {
                    bound
                };
                let b2 = xaf_bind_param_spec(p_nd, b1);
                let fn_has_cmts = xaf_cst_has_cmts_p(nd);
                let fn_has_int = xaf_has_internal_sym_loop(vec![nd]);
                let (hdr, rest1) = xaf_skip_defun_header(tail(tail(tail(xs))));
                let (ctrs, body) = xaf_skip_defun_contracts(rest1, None);
                let stk0 = xaf_disc_push_items(body, b2, fctx, None);
                let (seq2, sites2, om2) = xaf_disc_walk_loop(stk0, file_idx, fn_has_cmts, fn_has_int, seq, sites_rev, out_map);
                xaf_disc_collect_top_forms(tail(items), bound, fctx, mmods, mexports, aconf, file_idx, seq2, sites2, om2)
            } else {
                xaf_disc_collect_top_forms(tail(items), bound, fctx, mmods, mexports, aconf, file_idx, seq, sites_rev, out_map)
            }
        } else {
            xaf_disc_collect_top_forms(tail(items), bound, fctx, mmods, mexports, aconf, file_idx, seq, sites_rev, out_map)
        }
    }
}

/// Parse all input files, extract expression sites with lexical contexts, and collect all used symbol names.
pub fn xaf_disc_parse_all_files(src_pairs: Val, file_idx: Val, acc_sites: Val, used: Val) -> Val {
    if src_pairs.is_none() {
        (true, reverse(acc_sites), used)
    } else {
        let pair = head(src_pairs);
        let path = head(pair);
        let src = tail(pair);
        let (ok, items, trail) = xaf_parse_cst(src);
        if ok.is_none() {
            (None, concat("alien-fmt parse error in ", path, ": ", items), used)
        } else {
            let has_uq = xaf_items_have_uq_or_imp_loop(items, None);
            let init_b = if al_truthy(&(has_uq)) {
                map_put(HashMap::new(), "__xaf_uq_file__", true)
            } else {
                HashMap::new()
            };
            let (b0, mmods, mexports) = xaf_collect_macros_with_mods(items, init_b);
            let fctx0 = xaf_build_fold_ctx_init(items, None, None);
            let aconf = xaf_collect_alias_conflicts(items, mmods, HashMap::new());
            let b1 = map_put(map_put(map_put(map_put(b0, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", al_at(fctx0, 2)), "__xaf_fold_ctx__", fctx0);
            let u1 = xaf_put_str_list(map_keys(al_at(fctx0, 2)), xaf_put_str_list(map_keys(al_at(fctx0, 3)), xaf_put_str_list(map_keys(mmods), used)));
            let u2 = xaf_disc_collect_syms_loop(xaf_push_item_nodes(items, None), u1);
            let (seq, sites_rev, out_map) = xaf_disc_collect_top_forms(items, b1, fctx0, mmods, mexports, aconf, file_idx, 0, None, HashMap::new());
            let fsites = xaf_disc_finalize_sites(sites_rev, out_map, None);
            let acc2 = xaf_rev_append(fsites, acc_sites);
            xaf_disc_parse_all_files(tail(src_pairs), al_wrap((file_idx + 1)), acc2, u2)
        }
    }
}

/// Produce the skeleton token for an atom (preserving gensyms, booleans, keywords, and optionally short literals).
pub fn xaf_disc_skel_atom(nd: Val, exact_lit_p: Val) -> Val {
    let raw = al_at(nd, 1);
    let low = al_at(nd, 2);
    if al_truthy(&(xaf_is_gs_node_p(nd))) {
        low
    } else if ((low == "nil") || (low == "t")) {
        low
    } else if ((raw.len() > 0) && (al_at(raw, 0) == 58)) {
        low
    } else if ((raw.len() > 0) && (al_at(raw, 0) == 34)) {
        if (al_truthy(&(exact_lit_p)) && (raw.len() <= 18)) {
            raw
        } else {
            "$S"
        }
    } else if al_truthy(&(xaf_atom_is_num_p(raw))) {
        if al_truthy(&(exact_lit_p)) {
            raw
        } else {
            "$N"
        }
    } else {
        "_"
    }
}

/// Build the skeleton string for a `let`/`let*` binding header.
pub fn xaf_disc_skel_let_bnds(bitems: Val, d: Val, exact_lit_p: Val, mask_rhs_p: Val, acc: Val) -> Val {
    if bitems.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let bnd = xaf_item_node(head(bitems));
        let s = if (al_eq(al_at(bnd, 0), sym("list")) && (xaf_list_len(al_at(bnd, 1)) == 2)) {
            {
                let lhs = xaf_item_node(head(al_at(bnd, 1)));
                let rhs = xaf_item_node(head(tail(al_at(bnd, 1))));
                let ls = (if al_truthy(&(xaf_is_gs_node_p(lhs))) { al_at(lhs, 2) } else { "_" });
                let rs = (if al_truthy(&(mask_rhs_p)) { "_" } else { xaf_disc_skel(rhs, al_wrap((d - 1)), exact_lit_p) });
                concat("(", ls, " ", rs, ")")
            }
        } else {
            "_"
        };
        let acc2 = (if acc.is_none() { vec![s] } else { cons(s, cons(" ", acc)) });
        xaf_disc_skel_let_bnds(tail(bitems), d, exact_lit_p, mask_rhs_p, acc2)
    }
}

/// Build the skeleton string for `cond` clauses at a bounded depth.
pub fn xaf_disc_skel_cond_cls(cls: Val, d: Val, exact_lit_p: Val, acc: Val) -> Val {
    if cls.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let cnd = xaf_item_node(head(cls));
        let s = if al_eq(al_at(cnd, 0), sym("list")) {
            concat("(", xaf_disc_skel_items(al_at(cnd, 1), al_wrap((d - 1)), exact_lit_p, None), ")")
        } else {
            "_"
        };
        let acc2 = (if acc.is_none() { vec![s] } else { cons(s, cons(" ", acc)) });
        xaf_disc_skel_cond_cls(tail(cls), d, exact_lit_p, acc2)
    }
}

/// Build the space-separated skeleton string for a sequence of CST items.
pub fn xaf_disc_skel_items(items: Val, d: Val, exact_lit_p: Val, acc: Val) -> Val {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = xaf_disc_skel(xaf_item_node(head(items)), d, exact_lit_p);
        let acc2 = (if acc.is_none() { vec![s] } else { cons(s, cons(" ", acc)) });
        xaf_disc_skel_items(tail(items), d, exact_lit_p, acc2)
    }
}

/// Compute a depth-bounded structural skeleton key to bucket potentially anti-unifiable sites.
pub fn xaf_disc_skel(nd: Val, d: Val, exact_lit_p: Val) -> Val {
    let k = al_at(nd, 0);
    if (d <= 0) {
        if al_eq(k, sym("atom")) {
            let low = al_at(nd, 2);
            if (al_truthy(&(xaf_is_gs_node_p(nd))) || (low == "nil") || (low == "t")) {
                low
            } else {
                "_"
            }
        } else if (al_eq(k, sym("quote")) && (al_at(nd, 1) == "'")) {
            "'_"
        } else {
            "_"
        }
    } else if al_eq(k, sym("atom")) {
        xaf_disc_skel_atom(nd, exact_lit_p)
    } else if al_eq(k, sym("quote")) {
        if (al_at(nd, 1) == "'") {
            let in_ = xaf_item_node(al_at(nd, 2));
            if (al_eq(al_at(in_, 0), sym("atom")) && (al_truthy(&(exact_lit_p)) || (d >= 2))) {
                concat("'", al_at(in_, 1))
            } else {
                "'_"
            }
        } else {
            "_"
        }
    } else if al_eq(k, sym("list")) {
        let items = al_at(nd, 1);
        if items.is_none() {
            "()"
        } else {
            let hd = xaf_item_node(head(items));
            let hn = xaf_sym_low(hd);
            if (hn == "quote") {
                if ((xaf_list_len(items) == 2) && al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("atom"))) {
                    concat("'", al_at(xaf_item_node(head(tail(items))), 1))
                } else {
                    "'_"
                }
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), d, exact_lit_p, None, None);
                let bds = xaf_disc_skel_items(tail(tail(items)), al_wrap((d - 1)), exact_lit_p, None);
                concat("(", hn, " (", bs, ") ", bds, ")")
            } else if ((hn == "cond") && pairp(tail(items))) {
                concat("(cond ", xaf_disc_skel_cond_cls(tail(items), d, exact_lit_p, None), ")")
            } else {
                let hs = (if hn.is_none() { xaf_disc_skel(hd, al_wrap((d - 1)), exact_lit_p) } else { al_at(hd, 1) });
                let as_ = if tail(items).is_none() {
                    ""
                } else {
                    concat(" ", xaf_disc_skel_items(tail(items), al_wrap((d - 1)), exact_lit_p, None))
                };
                concat("(", hs, as_, ")")
            }
        }
    } else {
        "_"
    }
}

/// Coarse skeleton focusing on let-body or first-child/if-guard shape.
pub fn xaf_disc_skel_coarse(nd: Val) -> Val {
    let items = al_at(nd, 1);
    let hd = xaf_item_node(head(items));
    let hn = xaf_sym_low(hd);
    let n = xaf_list_len(items);
    if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
        (n >= 3) &&
        al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
        let bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), 1, None, true, None);
        let bds = xaf_disc_skel_items(tail(tail(items)), 2, None, None);
        concat("1:(", hn, " (", bs, ") ", bds, ")")
    } else if ((hn == "if") && (n == 4)) {
        let ts = xaf_disc_skel(xaf_item_node(head(tail(items))), 1, None);
        let s1 = xaf_disc_skel(xaf_item_node(nth(2, items)), 0, None);
        let s2 = xaf_disc_skel(xaf_item_node(nth(3, items)), 0, None);
        concat("1:(if ", ts, " ", s1, " ", s2, ")")
    } else if (n >= 2) {
        let a0 = xaf_disc_skel(xaf_item_node(head(tail(items))), 1, None);
        concat("1:(", al_at(hd, 1), "/", n.to_string(), " ", a0, ")")
    } else {
        None
    }
}

/// Compute an extra shallow skeleton key capturing `let`/`let*` shape and `if`-with-nil/t idioms.
pub fn xaf_disc_skel_extra(nd: Val) -> Val {
    let items = al_at(nd, 1);
    let hd = xaf_item_node(head(items));
    let hn = xaf_sym_low(hd);
    let n = xaf_list_len(items);
    if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
        (n >= 3) &&
        al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
        let bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), 1, None, true, None);
        let bds = xaf_disc_skel_items(tail(tail(items)), 1, None, None);
        concat("4:(", hn, " (", bs, ") ", bds, ")")
    } else if ((hn == "if") && (n == 4)) {
        let s1 = xaf_disc_skel(xaf_item_node(nth(2, items)), 0, None);
        let s2 = xaf_disc_skel(xaf_item_node(nth(3, items)), 0, None);
        if ((s1 == "nil") || (s2 == "nil") || (s1 == "t") || (s2 == "t")) {
            concat("4:(if _ ", s1, " ", s2, ")")
        } else {
            None
        }
    } else {
        None
    }
}

/// Repeated-arg equality-class key for lists with 2..6 args (catches (* e e) etc.).
/// Find the earliest index of a structurally equal argument to assign repetition equivalence classes.
pub fn xaf_disc_find_eq_arg(nd: Val, seen: Val, idx: Val) -> Val {
    if seen.is_none() {
        -1
    } else if al_truthy(&(xaf_node_struct_eq(nd, head(seen)))) {
        idx
    } else {
        xaf_disc_find_eq_arg(nd, tail(seen), al_wrap((idx + 1)))
    }
}

/// Encode repeated-argument positions (e.g., `0,0`) for calls with 2-6 arguments, or nil if none repeat.
pub fn xaf_disc_rep_classes(args: Val, seen: Val, next_c: Val, has_dup: Val, acc: Val) -> Val {
    if args.is_none() {
        if al_truthy(&(has_dup)) {
            bytes_concat(reverse(acc))
        } else {
            None
        }
    } else {
        let nd = xaf_item_node(head(args));
        let found = xaf_disc_find_eq_arg(nd, seen, 0);
        let sep = (if acc.is_none() { "" } else { "," });
        if (found >= 0) {
            xaf_disc_rep_classes(tail(args), seen, next_c, true, cons(concat(sep, found.to_string()), acc))
        } else {
            xaf_disc_rep_classes(tail(args), xaf_append(seen, vec![nd]), al_wrap((next_c + 1)), has_dup, cons(concat(sep, next_c.to_string()), acc))
        }
    }
}

/// Build a repeated-argument bucket key (catching patterns like `(* e e)` across distinct subtrees).
pub fn xaf_disc_skel_rep(nd: Val) -> Val {
    let items = al_at(nd, 1);
    let n = xaf_list_len(items);
    if ((n >= 3) && (n <= 7)) {
        let cls = xaf_disc_rep_classes(tail(items), None, 0, None, None);
        if cls.is_none() {
            None
        } else {
            concat("R:", al_at(xaf_item_node(head(items)), 1), "/", n.to_string(), ":", cls)
        }
    } else {
        None
    }
}

/// Insert an expression instance into a skeleton bucket while preserving first-seen key order.
pub fn xaf_disc_add_bucket(bmap: Val, bkeys: Val, key: Val, inst: Val) -> Val {
    if key.is_none() {
        (bmap, bkeys)
    } else if bmap.contains_key(key) {
        (map_put(bmap, key, cons(inst, bmap.get(key))), bkeys)
    } else {
        (map_put(bmap, key, vec![inst]), cons(key, bkeys))
    }
}

/// Build a `head#arity` index key to narrow whole-program match counting to compatible sites.
pub fn xaf_disc_head_arity_key(nd: Val) -> Val {
    let items = al_at(nd, 1);
    let hn = xaf_sym_low(xaf_item_node(head(items)));
    concat(hn, "#", xaf_list_len(items).to_string())
}

/// Reverse each accumulated candidate-site list into source order and prepend its count for O(1) bucket pruning during discovery.
pub fn xaf_disc_finalize_site_idx(ks: Val, site_idx: Val) -> Val {
    if ks.is_none() {
        site_idx
    } else {
        let k = head(ks);
        let rs = site_idx.get(k);
        let fs = reverse(rs);
        xaf_disc_finalize_site_idx(tail(ks), map_put(site_idx, k, cons(xaf_list_len(fs), fs)))
    }
}

/// Secondary exact index key for sites whose child-1 is a non-empty list with symbol head or an atom.
pub fn xaf_disc_site_subkey(hak: Val, nd: Val) -> Val {
    let its = al_at(nd, 1);
    if (!pairp(tail(its))) {
        None
    } else {
        let c1 = xaf_item_node(head(tail(its)));
        let k = al_at(c1, 0);
        if al_eq(k, sym("atom")) {
            concat(hak, ":A:", al_at(c1, 2))
        } else if (al_eq(k, sym("list")) && pairp(al_at(c1, 1))) {
            let hd = xaf_item_node(head(al_at(c1, 1)));
            if al_truthy(&(xaf_is_sym_node(hd))) {
                concat(hak, ":L:", (xaf_list_len(al_at(c1, 1))).to_string(), ":", al_at(hd, 2))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Index extracted sites by `head#arity` and assign medium-sized sites to multi-depth skeleton buckets.
pub fn xaf_disc_index_sites(sites: Val, scoped_p: Val, site_idx: Val, bmap: Val, bkeys: Val) -> Val {
    if sites.is_none() {
        (xaf_disc_finalize_site_idx(map_keys(site_idx), site_idx), bmap, reverse(bkeys))
    } else {
        let s = head(sites);
        let nd = al_at(s, 3);
        let bound = al_at(s, 4);
        let fctx = al_at(s, 5);
        let sz = xaf_disc_node_count_capped(nd, 81);
        let s2 = if (sz <= 80) {
            vec![al_at(s, 0), al_at(s, 1), al_at(s, 2), nd, bound, fctx, al_at(s, 6), al_at(s, 7), sz]
        } else {
            s
        };
        let hak = xaf_disc_head_arity_key(nd);
        let site_idx1 = map_put(site_idx, hak, cons(s2, al_map_get_or(site_idx, hak, None)));
        let subk = xaf_disc_site_subkey(hak, nd);
        let site_idx2 = if subk.is_none() {
            site_idx1
        } else {
            map_put(site_idx1, subk, cons(s2, al_map_get_or(site_idx1, subk, None)))
        };
        if ((sz < 5) || (sz > 80)) {
            xaf_disc_index_sites(tail(sites), scoped_p, site_idx2, bmap, bkeys)
        } else {
            let anorm = xaf_disc_alpha_norm(nd, scoped_p);
            let inst = vec![anorm, bound, fctx];
            let k1 = xaf_disc_skel_coarse(anorm);
            let k2 = concat("2:", xaf_disc_skel(anorm, 2, None));
            let k3 = concat("3:", xaf_disc_skel(anorm, 3, true));
            let k4 = xaf_disc_skel_extra(anorm);
            let kr = xaf_disc_skel_rep(anorm);
            let (bm1, bk1) = xaf_disc_add_bucket(bmap, bkeys, k1, inst);
            let (bm2, bk2) = xaf_disc_add_bucket(bm1, bk1, k2, inst);
            let (bm3, bk3) = xaf_disc_add_bucket(bm2, bk2, k3, inst);
            let (bm4, bk4) = xaf_disc_add_bucket(bm3, bk3, k4, inst);
            let (bm5, bk5) = xaf_disc_add_bucket(bm4, bk4, kr, inst);
            xaf_disc_index_sites(tail(sites), scoped_p, site_idx2, bm5, bk5)
        }
    }
}

/// Compare two item lists for exact raw-text and structure equality during LGG computation.
pub fn xaf_disc_exact_eq_list(xs: Val, ys: Val) -> Val {
    if (xs.is_none() && ys.is_none()) {
        true
    } else if (xs.is_none() || ys.is_none()) {
        None
    } else if al_truthy(&(xaf_disc_exact_eq(xaf_item_node(head(xs)), xaf_item_node(head(ys))))) {
        xaf_disc_exact_eq_list(tail(xs), tail(ys))
    } else {
        None
    }
}

/// Compare two CST nodes for exact raw-text and tag equality (stricter than case-insensitive structural equality).
pub fn xaf_disc_exact_eq(a: Val, b: Val) -> Val {
    let ka = al_at(a, 0);
    let kb = al_at(b, 0);
    if (!(al_eq(ka, kb))) {
        None
    } else if al_eq(ka, sym("atom")) {
        (al_eq(xaf_is_sym_node(a), xaf_is_sym_node(b)) && (al_at(a, 1) == al_at(b, 1)))
    } else if al_eq(ka, sym("quote")) {
        if (al_at(a, 1) == al_at(b, 1)) {
            xaf_disc_exact_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
        } else {
            None
        }
    } else if (al_eq(ka, sym("list")) || al_eq(ka, sym("vec"))) {
        xaf_disc_exact_eq_list(al_at(a, 1), al_at(b, 1))
    } else if al_eq(ka, sym("dot")) {
        if al_truthy(&(xaf_disc_exact_eq_list(al_at(a, 1), al_at(b, 1)))) {
            xaf_disc_exact_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether a generalized LGG node is a placeholder `hole`.
pub fn xaf_disc_is_hole_p(nd: Val) -> Val {
    al_eq(al_at(nd, 0), sym("hole"))
}

/// Identify AST nodes (vectors, dotted pairs, quotes/unquotes) that cannot appear literally inside a template.
pub fn xaf_disc_non_tmpl_node_p(nd: Val) -> Val {
    let k = al_at(nd, 0);
    if al_eq(k, sym("vec")) {
        true
    } else {
        if al_eq(k, sym("dot")) {
            true
        } else {
            al_or(
                xaf_is_any_qq_p(nd),
                || al_or(
                    xaf_is_unq_splice_p(nd),
                    || (
                        (!xaf_unq_inner(nd).is_none()) ||
                        (
                            al_eq(k, sym("quote")) &&
                            (!((al_at(nd, 1) == "'") && al_truthy(&(xaf_t2_quote_literal_ok_p(nd)))))
                        )
                    )
                )
            )
        }
    }
}

/// Sanitize a list of CST items by replacing non-template nodes with holes.
pub fn xaf_disc_sanitize_items(items: Val, hcnt: Val, acc: Val) -> Val {
    if items.is_none() {
        (reverse(acc), hcnt)
    } else {
        let (nd2, hc2) = xaf_disc_sanitize_init(xaf_item_node(head(items)), hcnt);
        xaf_disc_sanitize_items(tail(items), hc2, cons(xaf_mk_item(None, nd2, ""), acc))
    }
}

/// Sanitize `let`/`let*` bindings before starting LGG folding, failing on non-template LHS nodes.
pub fn xaf_disc_sanitize_let_bnds(bitems: Val, hcnt: Val, acc: Val) -> Val {
    if bitems.is_none() {
        (true, reverse(acc), hcnt)
    } else {
        let bnd = xaf_item_node(head(bitems));
        if (al_eq(al_at(bnd, 0), sym("list")) && (xaf_list_len(al_at(bnd, 1)) == 2)) {
            let lhs = xaf_item_node(head(al_at(bnd, 1)));
            let rhs = xaf_item_node(head(tail(al_at(bnd, 1))));
            if al_truthy(&(xaf_disc_non_tmpl_node_p(lhs))) {
                (None, None, hcnt)
            } else {
                let (rhs2, hc2) = xaf_disc_sanitize_init(rhs, hcnt);
                let nb = xaf_mk_list_node(vec![xaf_mk_item(None, xaf_disc_strip_spans(lhs), ""), xaf_mk_item(None, rhs2, "")], None);
                xaf_disc_sanitize_let_bnds(tail(bitems), hc2, cons(xaf_mk_item(None, nb, ""), acc))
            }
        } else {
            (None, None, hcnt)
        }
    }
}

/// Convert a bucket's first instance into an initial LGG template with non-template subtrees replaced by holes.
pub fn xaf_disc_sanitize_init(nd: Val, hcnt: Val) -> Val {
    if al_truthy(&(xaf_disc_non_tmpl_node_p(nd))) {
        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
    } else if al_eq(al_at(nd, 0), sym("atom")) {
        (vec![sym("atom"), al_at(nd, 1), al_at(nd, 2), -1, -1, -1, al_at(nd, 6)], hcnt)
    } else if al_eq(al_at(nd, 0), sym("quote")) {
        (xaf_disc_strip_spans(nd), hcnt)
    } else if al_eq(al_at(nd, 0), sym("list")) {
        let items = al_at(nd, 1);
        if items.is_none() {
            (xaf_mk_list_node(None, None), hcnt)
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if (hn == "quote") {
                if ((xaf_list_len(items) == 2) &&
                    al_truthy(&(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(items))))))) {
                    (xaf_disc_strip_spans(nd), hcnt)
                } else {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                }
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (okb, b2, hc1) = xaf_disc_sanitize_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), hcnt, None);
                if okb.is_none() {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                } else {
                    let (bd2, hc2) = xaf_disc_sanitize_items(tail(tail(items)), hc1, None);
                    (xaf_mk_list_node(cons(
                        xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                        cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)
                    ), None), hc2)
                }
            } else {
                let (xs2, hc1) = xaf_disc_sanitize_items(items, hcnt, None);
                (xaf_mk_list_node(xs2, None), hc1)
            }
        }
    } else {
        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
    }
}

/// Compute pairwise LGG across two equal-length item lists, aborting if holes exceed 16.
pub fn xaf_disc_lgg_items(aitems: Val, bitems: Val, hcnt: Val, acc: Val) -> Val {
    if (hcnt > 16) {
        (None, None, hcnt)
    } else if (aitems.is_none() && bitems.is_none()) {
        (true, reverse(acc), hcnt)
    } else if (aitems.is_none() || bitems.is_none()) {
        (None, None, hcnt)
    } else {
        let (n2, hc2) = xaf_disc_lgg_pair(xaf_item_node(head(aitems)), xaf_item_node(head(bitems)), hcnt);
        if (hc2 > 16) {
            (None, None, hc2)
        } else {
            xaf_disc_lgg_items(tail(aitems), tail(bitems), hc2, cons(xaf_mk_item(None, n2, ""), acc))
        }
    }
}

/// Compute pairwise LGG across `let`/`let*` bindings, requiring identical binder symbols on the LHS.
pub fn xaf_disc_lgg_let_bnds(aitems: Val, bitems: Val, hcnt: Val, acc: Val) -> Val {
    if (hcnt > 16) {
        (None, None, hcnt)
    } else if (aitems.is_none() && bitems.is_none()) {
        (true, reverse(acc), hcnt)
    } else if (aitems.is_none() || bitems.is_none()) {
        (None, None, hcnt)
    } else {
        let ab = xaf_item_node(head(aitems));
        let bb = xaf_item_node(head(bitems));
        if ((!(al_eq(al_at(ab, 0), sym("list")))) ||
            (!(al_eq(al_at(bb, 0), sym("list")))) ||
            (!(xaf_list_len(al_at(ab, 1)) == 2)) ||
            (!(xaf_list_len(al_at(bb, 1)) == 2))) {
            (None, None, hcnt)
        } else {
            let alhs = xaf_item_node(head(al_at(ab, 1)));
            let arhs = xaf_item_node(head(tail(al_at(ab, 1))));
            let blhs = xaf_item_node(head(al_at(bb, 1)));
            let brhs = xaf_item_node(head(tail(al_at(bb, 1))));
            if (!(al_eq(al_at(alhs, 0), sym("atom")) &&
                al_eq(al_at(blhs, 0), sym("atom")) &&
                al_eq(xaf_is_sym_node(alhs), xaf_is_sym_node(blhs)) &&
                (al_at(alhs, 1) == al_at(blhs, 1)))) {
                (None, None, hcnt)
            } else {
                let (rhs2, hc2) = xaf_disc_lgg_pair(arhs, brhs, hcnt);
                if (hc2 > 16) {
                    (None, None, hc2)
                } else {
                    let nb = xaf_mk_list_node(vec![
                        xaf_mk_item(None, vec![sym("atom"), al_at(alhs, 1), al_at(alhs, 2), -1, -1, -1, al_at(alhs, 6)], ""),
                        xaf_mk_item(None, rhs2, "")
                    ], None);
                    xaf_disc_lgg_let_bnds(tail(aitems), tail(bitems), hc2, cons(xaf_mk_item(None, nb, ""), acc))
                }
            }
        }
    }
}

/// Compute pairwise LGG across `cond` clauses of matching length.
pub fn xaf_disc_lgg_cond_cls(acls: Val, bcls: Val, hcnt: Val, acc: Val) -> Val {
    if (hcnt > 16) {
        (None, None, hcnt)
    } else if (acls.is_none() && bcls.is_none()) {
        (true, reverse(acc), hcnt)
    } else if (acls.is_none() || bcls.is_none()) {
        (None, None, hcnt)
    } else {
        let ac = xaf_item_node(head(acls));
        let bc = xaf_item_node(head(bcls));
        if ((!(al_eq(al_at(ac, 0), sym("list")))) ||
            (!(al_eq(al_at(bc, 0), sym("list")))) ||
            (!(xaf_list_len(al_at(ac, 1)) == xaf_list_len(al_at(bc, 1))))) {
            (None, None, hcnt)
        } else {
            let (okc, xs2, hc2) = xaf_disc_lgg_items(al_at(ac, 1), al_at(bc, 1), hcnt, None);
            if okc.is_none() {
                (None, None, hc2)
            } else {
                xaf_disc_lgg_cond_cls(tail(acls), tail(bcls), hc2, cons(xaf_mk_item(None, xaf_mk_list_node(xs2, None), ""), acc))
            }
        }
    }
}

/// Compute pairwise LGG across `case` clauses, requiring identical datum keys.
pub fn xaf_disc_lgg_case_cls(acls: Val, bcls: Val, hcnt: Val, acc: Val) -> Val {
    if (hcnt > 16) {
        (None, None, hcnt)
    } else if (acls.is_none() && bcls.is_none()) {
        (true, reverse(acc), hcnt)
    } else if (acls.is_none() || bcls.is_none()) {
        (None, None, hcnt)
    } else {
        let ac = xaf_item_node(head(acls));
        let bc = xaf_item_node(head(bcls));
        if ((!(al_eq(al_at(ac, 0), sym("list")))) ||
            (!(al_eq(al_at(bc, 0), sym("list")))) ||
            (!(xaf_list_len(al_at(ac, 1)) == xaf_list_len(al_at(bc, 1)))) ||
            (al_at(ac, 1)).is_none() ||
            (!(al_truthy(&(xaf_disc_exact_eq(xaf_item_node(head(al_at(ac, 1))), xaf_item_node(head(al_at(bc, 1))))))))) {
            (None, None, hcnt)
        } else {
            let (okb, b2, hc2) = xaf_disc_lgg_items(tail(al_at(ac, 1)), tail(al_at(bc, 1)), hcnt, None);
            if okb.is_none() {
                (None, None, hc2)
            } else {
                let nc = xaf_mk_list_node(cons(head(al_at(ac, 1)), b2), None);
                xaf_disc_lgg_case_cls(tail(acls), tail(bcls), hc2, cons(xaf_mk_item(None, nc, ""), acc))
            }
        }
    }
}

/// Compute Plotkin's least general generalization (anti-unification) of two AST nodes with a 16-hole cap.
pub fn xaf_disc_lgg_pair(a: Val, b: Val, hcnt: Val) -> Val {
    if al_truthy(&(xaf_disc_is_hole_p(a))) {
        (a, hcnt)
    } else if (al_truthy(&(xaf_disc_non_tmpl_node_p(a))) || al_truthy(&(xaf_disc_non_tmpl_node_p(b)))) {
        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
    } else if (!(al_eq(al_at(a, 0), al_at(b, 0)))) {
        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
    } else if al_eq(al_at(a, 0), sym("atom")) {
        if (al_eq(xaf_is_sym_node(a), xaf_is_sym_node(b)) && (al_at(a, 1) == al_at(b, 1))) {
            (vec![sym("atom"), al_at(a, 1), al_at(a, 2), -1, -1, -1, al_at(a, 6)], hcnt)
        } else {
            (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
        }
    } else if al_eq(al_at(a, 0), sym("quote")) {
        if ((al_at(a, 1) == "'") &&
            (al_at(b, 1) == "'") &&
            al_truthy(&(xaf_t2_quote_literal_ok_p(a))) &&
            al_truthy(&(xaf_disc_exact_eq(a, b)))) {
            (xaf_disc_strip_spans(a), hcnt)
        } else {
            (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
        }
    } else if al_eq(al_at(a, 0), sym("list")) {
        let aitems = al_at(a, 1);
        let bitems = al_at(b, 1);
        if (aitems.is_none() && bitems.is_none()) {
            (xaf_mk_list_node(None, None), hcnt)
        } else if (aitems.is_none() || bitems.is_none() || (!(xaf_list_len(aitems) == xaf_list_len(bitems)))) {
            (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
        } else {
            let ahd = xaf_item_node(head(aitems));
            let bhd = xaf_item_node(head(bitems));
            let ahn = xaf_sym_low(ahd);
            let bhn = xaf_sym_low(bhd);
            if (ahn.is_none() || bhn.is_none() || (!(al_at(ahd, 1) == al_at(bhd, 1)))) {
                (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
            } else if (ahn == "quote") {
                if ((xaf_list_len(aitems) == 2) &&
                    al_truthy(&(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(aitems)))))) &&
                    al_truthy(&(xaf_disc_exact_eq(a, b)))) {
                    (xaf_disc_strip_spans(a), hcnt)
                } else {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                }
            } else if (((ahn == "let") || (ahn == "let*") || (ahn == "par-let")) &&
                (xaf_list_len(aitems) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(aitems))), 0), sym("list")) &&
                al_eq(al_at(xaf_item_node(head(tail(bitems))), 0), sym("list"))) {
                let (okb, b2, hc1) = xaf_disc_lgg_let_bnds(al_at(xaf_item_node(head(tail(aitems))), 1), al_at(xaf_item_node(head(tail(bitems))), 1), hcnt, None);
                if okb.is_none() {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                } else {
                    let (okbd, bd2, hc2) = xaf_disc_lgg_items(tail(tail(aitems)), tail(tail(bitems)), hc1, None);
                    if okbd.is_none() {
                        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    } else {
                        (xaf_mk_list_node(cons(
                            xaf_mk_item(None, vec![sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, true], ""),
                            cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)
                        ), None), hc2)
                    }
                }
            } else if ((ahn == "cond") && pairp(tail(aitems))) {
                let (okc, c2, hc1) = xaf_disc_lgg_cond_cls(tail(aitems), tail(bitems), hcnt, None);
                if okc.is_none() {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                } else {
                    (xaf_mk_list_node(cons(xaf_mk_item(None, vec![sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, true], ""), c2), None), hc1)
                }
            } else if ((ahn == "lambda") &&
                (xaf_list_len(aitems) >= 3) &&
                al_truthy(&(xaf_disc_exact_eq(xaf_item_node(head(tail(aitems))), xaf_item_node(head(tail(bitems))))))) {
                let (lhdr_a, lbody_a) = xaf_skip_lambda_header(tail(tail(aitems)));
                let (lhdr_b, lbody_b) = xaf_skip_lambda_header(tail(tail(bitems)));
                if (!(al_truthy(&(xaf_disc_exact_eq_list(lhdr_a, lhdr_b))))) {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                } else {
                    let (okbd, bd2, hc1) = xaf_disc_lgg_items(lbody_a, lbody_b, hcnt, None);
                    if okbd.is_none() {
                        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    } else {
                        (xaf_mk_list_node(cons(
                            xaf_mk_item(None, vec![sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, true], ""),
                            cons(head(tail(aitems)), xaf_append(lhdr_a, bd2))
                        ), None), hc1)
                    }
                }
            } else if (((ahn == "mv-let") || (ahn == "bind")) &&
                (xaf_list_len(aitems) >= 4) &&
                al_truthy(&(xaf_disc_exact_eq(xaf_item_node(head(tail(aitems))), xaf_item_node(head(tail(bitems))))))) {
                let (p2, hc1) = xaf_disc_lgg_pair(xaf_item_node(nth(2, aitems)), xaf_item_node(nth(2, bitems)), hcnt);
                if (hc1 > 16) {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                } else {
                    let (okbd, bd2, hc2) = xaf_disc_lgg_items(tail(tail(tail(aitems))), tail(tail(tail(bitems))), hc1, None);
                    if okbd.is_none() {
                        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    } else {
                        (xaf_mk_list_node(cons(
                            xaf_mk_item(None, vec![sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, true], ""),
                            cons(head(tail(aitems)), cons(xaf_mk_item(None, p2, ""), bd2))
                        ), None), hc2)
                    }
                }
            } else if (((ahn == "case") || (ahn == "match")) && (xaf_list_len(aitems) >= 2)) {
                let (k2, hc1) = xaf_disc_lgg_pair(xaf_item_node(head(tail(aitems))), xaf_item_node(head(tail(bitems))), hcnt);
                if (hc1 > 16) {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                } else {
                    let (okc, c2, hc2) = xaf_disc_lgg_case_cls(tail(tail(aitems)), tail(tail(bitems)), hc1, None);
                    if okc.is_none() {
                        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    } else {
                        (xaf_mk_list_node(cons(
                            xaf_mk_item(None, vec![sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, true], ""),
                            cons(xaf_mk_item(None, k2, ""), c2)
                        ), None), hc2)
                    }
                }
            } else if ((ahn == "lambda") ||
                (ahn == "mv-let") ||
                (ahn == "bind") ||
                (ahn == "case") ||
                (ahn == "match") ||
                (ahn == "recv-match")) {
                (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
            } else {
                let (oka, as2, hc1) = xaf_disc_lgg_items(tail(aitems), tail(bitems), hcnt, None);
                if oka.is_none() {
                    (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
                } else {
                    (xaf_mk_list_node(cons(xaf_mk_item(None, vec![sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, true], ""), as2), None), hc1)
                }
            }
        }
    } else {
        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
    }
}

/// Re-index holes in deterministic left-to-right DFS order so hole IDs are contiguous 0..H-1.
pub fn xaf_disc_reindex_holes_items(items: Val, hcnt: Val, acc: Val) -> Val {
    if items.is_none() {
        (reverse(acc), hcnt)
    } else {
        let (nd2, hc2) = xaf_disc_reindex_holes(xaf_item_node(head(items)), hcnt);
        xaf_disc_reindex_holes_items(tail(items), hc2, cons(xaf_mk_item(None, nd2, ""), acc))
    }
}

/// Relabel LGG holes sequentially (0..H-1) in deterministic left-to-right DFS order.
pub fn xaf_disc_reindex_holes(nd: Val, hcnt: Val) -> Val {
    if al_truthy(&(xaf_disc_is_hole_p(nd))) {
        (vec![sym("hole"), hcnt], al_wrap((hcnt + 1)))
    } else if al_eq(al_at(nd, 0), sym("list")) {
        let (xs2, hc2) = xaf_disc_reindex_holes_items(al_at(nd, 1), hcnt, None);
        (xaf_mk_list_node(xs2, None), hc2)
    } else {
        (nd, hcnt)
    }
}

/// Fold pairwise LGG over all instances in a bucket and reindex the resulting holes.
pub fn xaf_disc_lgg_fold(cur: Val, rest: Val, hcnt: Val) -> Val {
    if (al_truthy(&(xaf_disc_is_hole_p(cur))) || (hcnt > 16)) {
        (None, None, 0)
    } else if rest.is_none() {
        let (cur2, hc2) = xaf_disc_reindex_holes(cur, 0);
        if ((hc2 >= 1) && (hc2 <= 16) && al_eq(al_at(cur2, 0), sym("list")) && pairp(al_at(cur2, 1))) {
            (true, cur2, hc2)
        } else {
            (None, None, 0)
        }
    } else {
        let (nxt, hc2) = xaf_disc_lgg_pair(cur, al_at(head(rest), 0), hcnt);
        xaf_disc_lgg_fold(nxt, tail(rest), hc2)
    }
}

/// Generalize a bucket of alpha-normalized instances into a single hole-bearing template.
pub fn xaf_disc_lgg_bucket(insts: Val) -> Val {
    let (t0, hc0) = xaf_disc_sanitize_init(al_at(head(insts), 0), 0);
    xaf_disc_lgg_fold(t0, tail(insts), hc0)
}

/// Track enclosing binding dependencies and exact lexical scope for purity checks.
/// Extract hole values and track enclosing gensym/lexical scopes across `let`/`let*` bindings.
pub fn xaf_disc_extract_let_bnds(titems: Val, nitems: Val, gs_map: Val, outer_b: Val, cur_b: Val, seq_p: Val, new_gs: Val, hmap: Val) -> Val {
    if (titems.is_none() && nitems.is_none()) {
        (true, hmap, (if al_truthy(&(seq_p)) { gs_map } else { new_gs }), cur_b)
    } else if (titems.is_none() || nitems.is_none()) {
        (None, None, None, None)
    } else {
        let tb = xaf_item_node(head(titems));
        let nb = xaf_item_node(head(nitems));
        if ((!(al_eq(al_at(tb, 0), sym("list")))) ||
            (!(al_eq(al_at(nb, 0), sym("list")))) ||
            (!(xaf_list_len(al_at(tb, 1)) == 2)) ||
            (!(xaf_list_len(al_at(nb, 1)) == 2))) {
            (None, None, None, None)
        } else {
            let tlhs = xaf_item_node(head(al_at(tb, 1)));
            let trhs = xaf_item_node(head(tail(al_at(tb, 1))));
            let nrhs = xaf_item_node(head(tail(al_at(nb, 1))));
            let eval_b = (if al_truthy(&(seq_p)) { cur_b } else { outer_b });
            let bnm = xaf_bnd_lhs_sym(nb);
            let cur_b2 = (if bnm.is_none() { cur_b } else { map_put(cur_b, bnm, true) });
            let (ok1, hm1) = xaf_disc_extract_holes(trhs, nrhs, gs_map, eval_b, hmap);
            if ok1.is_none() {
                (None, None, None, None)
            } else if al_truthy(&(xaf_is_gs_node_p(tlhs))) {
                let gs = al_at(tlhs, 2);
                xaf_disc_extract_let_bnds(tail(titems), tail(nitems), (if al_truthy(&(seq_p)) { map_put(gs_map, gs, true) } else { gs_map }), outer_b, cur_b2, seq_p, map_put(new_gs, gs, true), hm1)
            } else {
                xaf_disc_extract_let_bnds(tail(titems), tail(nitems), gs_map, outer_b, cur_b2, seq_p, new_gs, hm1)
            }
        }
    }
}

/// Recursively extract concrete hole expressions across parallel template and instance item lists.
pub fn xaf_disc_extract_items(titems: Val, nitems: Val, gs_map: Val, cur_b: Val, hmap: Val) -> Val {
    if (titems.is_none() && nitems.is_none()) {
        (true, hmap)
    } else if (titems.is_none() || nitems.is_none()) {
        (None, None)
    } else {
        let (ok1, hm1) = xaf_disc_extract_holes(xaf_item_node(head(titems)), xaf_item_node(head(nitems)), gs_map, cur_b, hmap);
        if ok1.is_none() {
            (None, None)
        } else {
            xaf_disc_extract_items(tail(titems), tail(nitems), gs_map, cur_b, hm1)
        }
    }
}

/// Record auto-gensym parameter names from a template `lambda`/`bind` header into the active gensym map.
pub fn xaf_disc_param_gensyms(items: Val, gs_map: Val) -> Val {
    if items.is_none() {
        gs_map
    } else {
        let param = xaf_item_node(head(items));
        xaf_disc_param_gensyms(tail(items), if al_truthy(&(xaf_is_gs_node_p(param))) {
            map_put(gs_map, al_at(param, 2), true)
        } else {
            gs_map
        })
    }
}

/// Record any enclosing template gensym symbols referenced inside a hole's concrete expression.
pub fn xaf_disc_note_captures(names: Val, nd: Val, captures: Val) -> Val {
    if names.is_none() {
        captures
    } else {
        let name = head(names);
        xaf_disc_note_captures(tail(names), nd, if (captures.contains_key(name) || (!(al_truthy(&(xaf_mentions_sym(nd, name)))))) {
            captures
        } else {
            map_put(captures, name, true)
        })
    }
}

/// Extract concrete hole expressions across `match` clauses while extending lexical scope with pattern variables.
pub fn xaf_disc_extract_match_cls(tcls: Val, ncls: Val, gs_map: Val, cur_b: Val, hmap: Val) -> Val {
    if (tcls.is_none() && ncls.is_none()) {
        (true, hmap)
    } else if (tcls.is_none() || ncls.is_none()) {
        (None, None)
    } else {
        let tc = xaf_item_node(head(tcls));
        let nc = xaf_item_node(head(ncls));
        if ((!(al_eq(al_at(tc, 0), sym("list")))) ||
            (!(al_eq(al_at(nc, 0), sym("list")))) ||
            (al_at(tc, 1)).is_none() ||
            (al_at(nc, 1)).is_none() ||
            (!(xaf_list_len(al_at(tc, 1)) == xaf_list_len(al_at(nc, 1))))) {
            (None, None)
        } else {
            let npat = xaf_item_node(head(al_at(nc, 1)));
            let b2 = xaf_bind_pat_vars(npat, cur_b);
            let (ok1, hm1) = xaf_disc_extract_items(tail(al_at(tc, 1)), tail(al_at(nc, 1)), gs_map, b2, hmap);
            if ok1.is_none() {
                (None, None)
            } else {
                xaf_disc_extract_match_cls(tail(tcls), tail(ncls), gs_map, cur_b, hm1)
            }
        }
    }
}

/// Map each template hole ID to its concrete subtree and lexical bound map, recording any captured template gensyms.
pub fn xaf_disc_extract_holes(tnd: Val, nd: Val, gs_map: Val, cur_b: Val, hmap: Val) -> Val {
    if al_truthy(&(xaf_disc_is_hole_p(tnd))) {
        let next = map_put(hmap, al_at(tnd, 1), cons(nd, cur_b));
        let captures = hmap.get(sym("captures"));
        (true, if al_truthy(&(xaf_mentions_any(nd, gs_map))) {
            map_put(next, sym("captures"), xaf_disc_note_captures(map_keys(gs_map), nd, captures))
        } else {
            next
        })
    } else if (al_eq(al_at(tnd, 0), sym("list")) && al_eq(al_at(nd, 0), sym("list"))) {
        let tits = al_at(tnd, 1);
        let nits = al_at(nd, 1);
        if (tits.is_none() || (!(xaf_list_len(tits) == xaf_list_len(nits)))) {
            if (tits.is_none() && nits.is_none()) {
                (true, hmap)
            } else {
                (None, None)
            }
        } else {
            let thn = xaf_sym_low(xaf_item_node(head(tits)));
            if (thn == "quote") {
                (true, hmap)
            } else if (((thn == "let") || (thn == "let*") || (thn == "par-let")) &&
                (xaf_list_len(tits) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) &&
                al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list"))) {
                let (okb, hm1, gs2, b2) = xaf_disc_extract_let_bnds(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), gs_map, cur_b, cur_b, (thn == "let*"), gs_map, hmap);
                if okb.is_none() {
                    (None, None)
                } else {
                    xaf_disc_extract_items(tail(tail(tits)), tail(tail(nits)), gs2, b2, hm1)
                }
            } else if ((thn == "lambda") &&
                (xaf_list_len(tits) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list"))) {
                let b2 = xaf_bind_params_map(al_at(xaf_item_node(head(tail(nits))), 1), cur_b);
                let gs2 = xaf_disc_param_gensyms(al_at(xaf_item_node(head(tail(tits))), 1), gs_map);
                let (_lhdr_t, lbody_t) = xaf_skip_lambda_header(tail(tail(tits)));
                let (_lhdr_n, lbody_n) = xaf_skip_lambda_header(tail(tail(nits)));
                xaf_disc_extract_items(lbody_t, lbody_n, gs2, b2, hmap)
            } else if (((thn == "mv-let") || (thn == "bind")) &&
                (xaf_list_len(tits) >= 4) &&
                al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list"))) {
                let (okp, hm1) = xaf_disc_extract_holes(xaf_item_node(nth(2, tits)), xaf_item_node(nth(2, nits)), gs_map, cur_b, hmap);
                if okp.is_none() {
                    (None, None)
                } else {
                    let b2 = xaf_bind_params_map(al_at(xaf_item_node(head(tail(nits))), 1), cur_b);
                    let gs2 = xaf_disc_param_gensyms(al_at(xaf_item_node(head(tail(tits))), 1), gs_map);
                    xaf_disc_extract_items(tail(tail(tail(tits))), tail(tail(tail(nits))), gs2, b2, hm1)
                }
            } else if ((thn == "match") && (xaf_list_len(tits) >= 2)) {
                let (ok1, hm1) = xaf_disc_extract_holes(xaf_item_node(head(tail(tits))), xaf_item_node(head(tail(nits))), gs_map, cur_b, hmap);
                if ok1.is_none() {
                    (None, None)
                } else {
                    xaf_disc_extract_match_cls(tail(tail(tits)), tail(tail(nits)), gs_map, cur_b, hm1)
                }
            } else {
                xaf_disc_extract_items(tits, nits, gs_map, cur_b, hmap)
            }
        }
    } else {
        (true, hmap)
    }
}

/// Purity-safe repeated-param collapsing across all instances in the bucket.
/// Intersect hole purity flags across instances so only holes pure at every site can be merged.
pub fn xaf_disc_update_purity(i: Val, hcnt: Val, hmap: Val, fctx: Val, pmap: Val) -> Val {
    if (i >= hcnt) {
        pmap
    } else {
        let prev = pmap.get(i);
        let ent = hmap.get(i);
        let keep = (if al_truthy(&(prev)) { xaf_expr_pure_p(head(ent), tail(ent), fctx) } else { None });
        xaf_disc_update_purity(al_wrap((i + 1)), hcnt, hmap, fctx, map_put(pmap, i, keep))
    }
}

/// Initialize all hole purity flags to `t` before intersecting across bucket instances.
// !unique: pmap: (!map i64 bool), -> (!map i64 bool)
pub fn xaf_disc_init_pure_map(i: i64, hcnt: i64, pmap: HashMap<i64, bool>) -> HashMap<i64, bool> {
    if (i >= hcnt) {
        pmap
    } else {
        xaf_disc_init_pure_map(al_wrap((i + 1)), hcnt, map_put(pmap, i, true))
    }
}

/// Seed candidate mergeable hole pairs `(i . j)` from the first instance where both holes are pure and identical.
pub fn xaf_disc_init_pairs_inner(i: Val, j: Val, hcnt: Val, hmap: Val, pmap: Val, acc: Val) -> Val {
    if (j >= hcnt) {
        acc
    } else {
        let ok = if al_truthy(&(pmap.get(i))) {
            if al_truthy(&(pmap.get(j))) {
                xaf_disc_exact_eq(head(hmap.get(i)), head(hmap.get(j)))
            } else {
                None
            }
        } else {
            None
        };
        xaf_disc_init_pairs_inner(i, al_wrap((j + 1)), hcnt, hmap, pmap, (if al_truthy(&(ok)) { cons(cons(i, j), acc) } else { acc }))
    }
}

/// Collect all initial pure identical hole pairs `(i . j)` across `0 <= i < j < hcnt`.
pub fn xaf_disc_init_pairs_outer(i: Val, hcnt: Val, hmap: Val, pmap: Val, acc: Val) -> Val {
    if (i >= hcnt) {
        reverse(acc)
    } else {
        xaf_disc_init_pairs_outer(al_wrap((i + 1)), hcnt, hmap, pmap, xaf_disc_init_pairs_inner(i, al_wrap((i + 1)), hcnt, hmap, pmap, acc))
    }
}

/// Retain only hole pairs that remain pure and structurally identical in the current instance.
pub fn xaf_disc_filter_pairs(pairs: Val, hmap: Val, pmap: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let pr = head(pairs);
        let h1 = head(pr);
        let h2 = tail(pr);
        let keep = if al_truthy(&(pmap.get(h1))) {
            if al_truthy(&(pmap.get(h2))) {
                xaf_disc_exact_eq(head(hmap.get(h1)), head(hmap.get(h2)))
            } else {
                None
            }
        } else {
            None
        };
        xaf_disc_filter_pairs(tail(pairs), hmap, pmap, (if al_truthy(&(keep)) { cons(pr, acc) } else { acc }))
    }
}

/// Extract holes across every bucket instance to compute mergeable pure pairs and captured binders.
pub fn xaf_disc_check_bucket_loop(tnd: Val, insts: Val, hcnt: Val, first_p: Val, pmap: Val, pairs: Val, captures: Val, scoped_p: Val) -> Val {
    if insts.is_none() {
        (true, pairs, captures)
    } else {
        let inst = head(insts);
        let nd = al_at(inst, 0);
        let bound = al_at(inst, 1);
        let fctx = al_at(inst, 2);
        let (ok, hmap) = xaf_disc_extract_holes(tnd, nd, HashMap::new(), bound, map_put(HashMap::new(), sym("captures"), captures));
        if (ok.is_none() ||
            ((!al_truthy(&(scoped_p))) && (!map_keys(hmap.get(sym("captures"))).is_none()))) {
            (None, None, None)
        } else {
            let pmap2 = xaf_disc_update_purity(0, hcnt, hmap, fctx, pmap);
            let pairs2 = if al_truthy(&(first_p)) {
                xaf_disc_init_pairs_outer(0, hcnt, hmap, pmap2, None)
            } else {
                xaf_disc_filter_pairs(pairs, hmap, pmap2, None)
            };
            xaf_disc_check_bucket_loop(tnd, tail(insts), hcnt, None, pmap2, pairs2, hmap.get(sym("captures")), scoped_p)
        }
    }
}

/// Find the earliest canonical hole ID that a repeated pure hole merges into, or -1 if distinct.
pub fn xaf_disc_find_merge_parent(h: Val, pairs: Val) -> Val {
    if pairs.is_none() {
        -1
    } else if (tail(head(pairs)) == h) {
        head(head(pairs))
    } else {
        xaf_disc_find_merge_parent(h, tail(pairs))
    }
}

/// Assign parameter names `p0..p5` to unique/merged holes, rejecting templates outside 1..6 parameters.
pub fn xaf_disc_assign_params_loop(h: Val, hcnt: Val, pairs: Val, h_to_p: Val, pcnt: Val, params_rev: Val) -> Val {
    if (h >= hcnt) {
        if ((pcnt >= 1) && (pcnt <= 6)) {
            (true, h_to_p, reverse(params_rev))
        } else {
            (None, None, None)
        }
    } else {
        let par = xaf_disc_find_merge_parent(h, pairs);
        if (par >= 0) {
            xaf_disc_assign_params_loop(al_wrap((h + 1)), hcnt, pairs, map_put(h_to_p, h, h_to_p.get(par)), pcnt, params_rev)
        } else if (pcnt >= 6) {
            (None, None, None)
        } else {
            let pname = concat("p", pcnt.to_string());
            xaf_disc_assign_params_loop(al_wrap((h + 1)), hcnt, pairs, map_put(h_to_p, h, pname), al_wrap((pcnt + 1)), cons(pname, params_rev))
        }
    }
}

/// Expose a binder as a syntax argument only when a hole uses it. The macro
/// reuses the caller's binder and splices its dependent fragment verbatim.
pub fn xaf_disc_binder_params(names: Val, idx: Val, lifted: Val, params: Val) -> Val {
    if names.is_none() {
        (lifted, params)
    } else {
        let pname = concat("b", idx.to_string());
        xaf_disc_binder_params(tail(names), al_wrap((idx + 1)), map_put(lifted, head(names), pname), cons(pname, params))
    }
}

/// Build a synthetic `,param` unquote node for inserting a macro parameter into a quasiquote template.
pub fn xaf_disc_unquote_param(name: Val) -> Val {
    vec![sym("quote"), ",", xaf_mk_sym_item(name), -1, -1, -1]
}

/// Replace holes and lifted binders with unquoted parameters across a list of template items.
pub fn xaf_disc_fill_holes_items(items: Val, h_to_p: Val, lifted: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let nd2 = xaf_disc_fill_holes(xaf_item_node(head(items)), h_to_p, lifted);
        xaf_disc_fill_holes_items(tail(items), h_to_p, lifted, cons(xaf_mk_item(None, nd2, ""), acc))
    }
}

/// Substitute LGG holes and captured scoped binders with `,pN` / `,bN` unquotes to form a macro template.
pub fn xaf_disc_fill_holes(nd: Val, h_to_p: Val, lifted: Val) -> Val {
    if al_truthy(&(xaf_disc_is_hole_p(nd))) {
        xaf_disc_unquote_param(h_to_p.get(al_at(nd, 1)))
    } else if (al_truthy(&(xaf_is_gs_node_p(nd))) && lifted.contains_key(al_at(nd, 2))) {
        xaf_disc_unquote_param(lifted.get(al_at(nd, 2)))
    } else if (al_eq(al_at(nd, 0), sym("list")) && (!(xaf_list_head_low(nd) == "quote"))) {
        xaf_mk_list_node(xaf_disc_fill_holes_items(al_at(nd, 1), h_to_p, lifted, None), None)
    } else {
        nd
    }
}

/// Canonical renumbering of surviving auto-gensyms to v0#, v1#, ...
/// Renumber surviving auto-gensym binders inside `let`/`let*` headers to canonical `v0#`, `v1#`, ... order.
pub fn xaf_disc_renum_let_bnds(bitems: Val, outer_ren: Val, cur_ren: Val, gcnt: Val, seq_p: Val, acc: Val) -> Val {
    if bitems.is_none() {
        (reverse(acc), cur_ren, gcnt)
    } else {
        let bnd = xaf_item_node(head(bitems));
        if (al_eq(al_at(bnd, 0), sym("list")) && (xaf_list_len(al_at(bnd, 1)) == 2)) {
            let lhs = xaf_item_node(head(al_at(bnd, 1)));
            let rhs = xaf_item_node(head(tail(al_at(bnd, 1))));
            let eval_ren = (if al_truthy(&(seq_p)) { cur_ren } else { outer_ren });
            let (rhs2, g1) = xaf_disc_renum_gs(rhs, eval_ren, gcnt);
            if al_truthy(&(xaf_is_gs_node_p(lhs))) {
                let old = al_at(lhs, 2);
                let ngs = concat("v", g1.to_string(), "#");
                let lhs2 = vec![sym("atom"), ngs, ngs, -1, -1, -1, true];
                let nb = xaf_mk_list_node(vec![xaf_mk_item(None, lhs2, ""), xaf_mk_item(None, rhs2, "")], None);
                xaf_disc_renum_let_bnds(tail(bitems), outer_ren, map_put(cur_ren, old, ngs), al_wrap((g1 + 1)), seq_p, cons(xaf_mk_item(None, nb, ""), acc))
            } else {
                let nb = xaf_mk_list_node(vec![xaf_mk_item(None, lhs, ""), xaf_mk_item(None, rhs2, "")], None);
                xaf_disc_renum_let_bnds(tail(bitems), outer_ren, cur_ren, g1, seq_p, cons(xaf_mk_item(None, nb, ""), acc))
            }
        } else {
            xaf_disc_renum_let_bnds(tail(bitems), outer_ren, cur_ren, gcnt, seq_p, cons(head(bitems), acc))
        }
    }
}

/// Apply canonical auto-gensym renumbering across a list of template items.
pub fn xaf_disc_renum_items(items: Val, ren: Val, gcnt: Val, acc: Val) -> Val {
    if items.is_none() {
        (reverse(acc), gcnt)
    } else {
        let (nd2, g1) = xaf_disc_renum_gs(xaf_item_node(head(items)), ren, gcnt);
        xaf_disc_renum_items(tail(items), ren, g1, cons(xaf_mk_item(None, nd2, ""), acc))
    }
}

/// Renumber surviving auto-gensym parameters in `lambda`/`bind` headers to canonical `vN#` names.
pub fn xaf_disc_renum_params(items: Val, ren: Val, gcnt: Val, acc: Val) -> Val {
    if items.is_none() {
        (xaf_mk_list_node(reverse(acc), None), ren, gcnt)
    } else {
        let param = xaf_item_node(head(items));
        if al_truthy(&(xaf_is_gs_node_p(param))) {
            let gs = concat("v", gcnt.to_string(), "#");
            xaf_disc_renum_params(tail(items), map_put(ren, al_at(param, 2), gs), al_wrap((gcnt + 1)), cons(xaf_mk_sym_item(gs), acc))
        } else {
            xaf_disc_renum_params(tail(items), ren, gcnt, cons(head(items), acc))
        }
    }
}

/// Walk a template to canonically renumber remaining auto-gensyms in deterministic DFS order.
pub fn xaf_disc_renum_gs(nd: Val, ren: Val, gcnt: Val) -> Val {
    if (!xaf_unq_inner(nd).is_none()) {
        (nd, gcnt)
    } else if al_eq(al_at(nd, 0), sym("atom")) {
        if (al_truthy(&(xaf_is_gs_node_p(nd))) && ren.contains_key(al_at(nd, 2))) {
            let ngs = ren.get(al_at(nd, 2));
            (vec![sym("atom"), ngs, ngs, -1, -1, -1, true], gcnt)
        } else {
            (nd, gcnt)
        }
    } else if al_eq(al_at(nd, 0), sym("quote")) {
        (nd, gcnt)
    } else if al_eq(al_at(nd, 0), sym("list")) {
        let items = al_at(nd, 1);
        if items.is_none() {
            (nd, gcnt)
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if (hn == "quote") {
                (nd, gcnt)
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (b2, ren2, g1) = xaf_disc_renum_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), ren, ren, gcnt, (hn == "let*"), None);
                let (bd2, g2) = xaf_disc_renum_items(tail(tail(items)), ren2, g1, None);
                (xaf_mk_list_node(cons(head(items), cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)), None), g2)
            } else if ((hn == "lambda") &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (params, ren2, g1) = xaf_disc_renum_params(al_at(xaf_item_node(head(tail(items))), 1), ren, gcnt, None);
                let (lhdr, lbody) = xaf_skip_lambda_header(tail(tail(items)));
                let (body, g2) = xaf_disc_renum_items(lbody, ren2, g1, None);
                (xaf_mk_list_node(cons(head(items), cons(xaf_mk_item(None, params, ""), xaf_append(lhdr, body))), None), g2)
            } else if (((hn == "mv-let") || (hn == "bind")) &&
                (xaf_list_len(items) >= 4) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (producer, g1) = xaf_disc_renum_gs(xaf_item_node(nth(2, items)), ren, gcnt);
                let (params, ren2, g2) = xaf_disc_renum_params(al_at(xaf_item_node(head(tail(items))), 1), ren, g1, None);
                let (body, g3) = xaf_disc_renum_items(tail(tail(tail(items))), ren2, g2, None);
                (xaf_mk_list_node(cons(head(items), cons(xaf_mk_item(None, params, ""), cons(xaf_mk_item(None, producer, ""), body))), None), g3)
            } else {
                let (xs2, g1) = xaf_disc_renum_items(items, ren, gcnt, None);
                (xaf_mk_list_node(xs2, None), g1)
            }
        }
    } else {
        (nd, gcnt)
    }
}

/// Build a lookup map of a candidate template's declared parameter names.
pub fn xaf_disc_make_pset(params: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        xaf_disc_make_pset(tail(params), map_put(acc, head(params), true))
    }
}

/// Certify a discovered `(params, tmpl)` pair using the same Tier 2 validator used by `--fold-macros`.
pub fn xaf_disc_validate_cand(params: Val, tmpl: Val) -> Val {
    let k = xaf_list_len(params);
    if ((k < 1) ||
        (k > 6) ||
        (!(al_eq(al_at(tmpl, 0), sym("list")))) ||
        (al_at(tmpl, 1)).is_none() ||
        al_truthy(&(xaf_t2_bad_tmpl_head_p(xaf_item_node(head(al_at(tmpl, 1))))))) {
        None
    } else {
        let pset = xaf_disc_make_pset(params, HashMap::new());
        let fctx0 = vec![
            HashMap::new(),
            None,
            HashMap::new(),
            HashMap::new(),
            None,
            HashMap::new(),
            HashMap::new(),
            None,
            HashMap::new()
        ];
        let (okt, used) = xaf_t2_validate_tmpl(tmpl, pset, None, HashMap::new(), fctx0);
        (if al_truthy(&(okt)) { xaf_t2_all_params_used_p(params, used) } else { None })
    }
}

/// Collect free literal symbols in a candidate template (for non-anaphoric check)
/// Collect free literal symbols from `let`/`let*` binding RHSs while adding LHS binders to template-local scope.
pub fn xaf_disc_tmpl_free_let_bnds(bitems: Val, outer_l: Val, cur_l: Val, seq_p: Val, acc: Val) -> Val {
    if bitems.is_none() {
        (cur_l, acc)
    } else {
        let bnd = xaf_item_node(head(bitems));
        if (al_eq(al_at(bnd, 0), sym("list")) && (xaf_list_len(al_at(bnd, 1)) == 2)) {
            let lhs = xaf_item_node(head(al_at(bnd, 1)));
            let rhs = xaf_item_node(head(tail(al_at(bnd, 1))));
            let acc1 = xaf_disc_tmpl_free_syms(rhs, (if al_truthy(&(seq_p)) { cur_l } else { outer_l }), acc);
            let bnm = xaf_bnd_lhs_sym(bnd);
            let cur_l2 = (if bnm.is_none() { cur_l } else { map_put(cur_l, bnm, true) });
            xaf_disc_tmpl_free_let_bnds(tail(bitems), outer_l, cur_l2, seq_p, acc1)
        } else {
            xaf_disc_tmpl_free_let_bnds(tail(bitems), outer_l, cur_l, seq_p, acc)
        }
    }
}

/// Accumulate free literal symbols across a list of template items.
pub fn xaf_disc_tmpl_free_items(items: Val, tloc: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        xaf_disc_tmpl_free_items(tail(items), tloc, xaf_disc_tmpl_free_syms(xaf_item_node(head(items)), tloc, acc))
    }
}

/// Collect all free literal symbols in a candidate template to filter out anaphoric captures.
pub fn xaf_disc_tmpl_free_syms(nd: Val, tloc: Val, acc: Val) -> Val {
    if (!xaf_unq_inner(nd).is_none()) {
        acc
    } else if al_eq(al_at(nd, 0), sym("quote")) {
        acc
    } else if al_eq(al_at(nd, 0), sym("atom")) {
        if (al_truthy(&(xaf_is_sym_node(nd))) && (!al_truthy(&(xaf_is_gs_node_p(nd))))) {
            let low = al_at(nd, 2);
            if ((low == "nil") ||
                (low == "t") ||
                (al_at(low, 0) == 58) ||
                (al_at(low, 0) == 33) ||
                tloc.contains_key(low)) {
                acc
            } else {
                cons(low, acc)
            }
        } else {
            acc
        }
    } else if al_eq(al_at(nd, 0), sym("list")) {
        let items = al_at(nd, 1);
        if items.is_none() {
            acc
        } else {
            let hn = xaf_sym_low(xaf_item_node(head(items)));
            if (hn == "quote") {
                acc
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (tloc2, acc1) = xaf_disc_tmpl_free_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), tloc, tloc, (hn == "let*"), acc);
                xaf_disc_tmpl_free_items(tail(tail(items)), tloc2, acc1)
            } else if ((hn == "lambda") &&
                (xaf_list_len(items) >= 3) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let (_lhdr, lbody) = xaf_skip_lambda_header(tail(tail(items)));
                xaf_disc_tmpl_free_items(lbody, xaf_bind_params_map(al_at(xaf_item_node(head(tail(items))), 1), tloc), acc)
            } else if (((hn == "mv-let") || (hn == "bind")) &&
                (xaf_list_len(items) >= 4) &&
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) {
                let acc1 = xaf_disc_tmpl_free_syms(xaf_item_node(nth(2, items)), tloc, acc);
                xaf_disc_tmpl_free_items(tail(tail(tail(items))), xaf_bind_params_map(al_at(xaf_item_node(head(tail(items))), 1), tloc), acc1)
            } else {
                xaf_disc_tmpl_free_items(items, tloc, acc)
            }
        }
    } else {
        acc
    }
}

/// Test whether any free literal symbol in a template is shadowed by a site's lexical bindings.
pub fn xaf_disc_captures_bound_p(fsyms: Val, bound: Val) -> Val {
    if fsyms.is_none() {
        None
    } else if bound.contains_key(head(fsyms)) {
        true
    } else {
        xaf_disc_captures_bound_p(tail(fsyms), bound)
    }
}

/// Exact O(1) structural pre-filter on child 1 & child 2 of a template list.
/// Returns nil (wildcard) or #(list len head-low) / #(list-len len) / #(atom low).
pub fn xaf_disc_child_flt(tc: Val) -> Val {
    if (!xaf_unq_inner(tc).is_none()) {
        None
    } else if al_eq(al_at(tc, 0), sym("atom")) {
        if al_truthy(&(xaf_is_gs_node_p(tc))) {
            None
        } else {
            vec![sym("atom"), al_at(tc, 2)]
        }
    } else if al_eq(al_at(tc, 0), sym("list")) {
        let its = al_at(tc, 1);
        if its.is_none() {
            vec![sym("list-len"), 0]
        } else {
            let hd = xaf_item_node(head(its));
            if (xaf_unq_inner(hd).is_none() &&
                al_truthy(&(xaf_is_sym_node(hd))) &&
                (!al_truthy(&(xaf_is_gs_node_p(hd))))) {
                vec![sym("list"), xaf_list_len(its), al_at(hd, 2)]
            } else {
                vec![sym("list-len"), xaf_list_len(its)]
            }
        }
    } else {
        None
    }
}

/// Evaluate a precomputed O(1) structural child filter (`'atom`, `'list`, or `'list-len`) against a candidate CST child node.
pub fn xaf_disc_child_match_p(flt: Val, nc: Val) -> Val {
    if flt.is_none() {
        true
    } else {
        let fk = al_at(flt, 0);
        if al_eq(fk, sym("atom")) {
            (al_eq(al_at(nc, 0), sym("atom")) && (al_at(nc, 2) == al_at(flt, 1)))
        } else if al_eq(fk, sym("list")) {
            if al_eq(al_at(nc, 0), sym("list")) {
                {
                    let its = al_at(nc, 1);
                    if pairp(its) {
                        {
                            let hd = xaf_item_node(head(its));
                            if al_truthy(&(xaf_is_sym_node(hd))) {
                                ((al_at(hd, 2) == al_at(flt, 2)) && (xaf_list_len(its) == al_at(flt, 1)))
                            } else {
                                None
                            }
                        }
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else {
            (al_eq(al_at(nc, 0), sym("list")) && (xaf_list_len(al_at(nc, 1)) == al_at(flt, 1)))
        }
    }
}

/// Apply child-1 and child-2 structural pre-filters to reject non-matching macro sites before running the full Tier 2 matcher.
pub fn xaf_disc_node_flt_ok(f1: Val, f2: Val, nd: Val) -> Val {
    let its = al_at(nd, 1);
    if al_truthy(&((if f1.is_none() { true } else { xaf_disc_child_match_p(f1, xaf_item_node(head(tail(its)))) }))) {
        (if f2.is_none() { true } else { xaf_disc_child_match_p(f2, xaf_item_node(nth(2, its))) })
    } else {
        None
    }
}

/// Count non-overlapping Tier 2 foldable matches and exact AST node savings across candidate sites.
pub fn xaf_disc_count_matches_loop(spec: Val, fsyms: Val, f1: Val, f2: Val, sites: Val, rem_cnt: Val, min_need: Val, cur_file: Val, skip_until: Val, cnt: Val, savings: Val) -> Val {
    if sites.is_none() {
        (cnt, savings)
    } else if (al_wrap((cnt + rem_cnt)) < min_need) {
        (0, 0)
    } else {
        let s = head(sites);
        let fidx = al_at(s, 0);
        let in_id = al_at(s, 1);
        let out_id = al_at(s, 2);
        let nd = al_at(s, 3);
        let bound = al_at(s, 4);
        let fctx = al_at(s, 5);
        let sk = (if (fidx == cur_file) { skip_until } else { -1 });
        if ((in_id <= sk) ||
            (!(al_truthy(&(xaf_disc_node_flt_ok(f1, f2, nd))))) ||
            al_truthy(&(xaf_disc_captures_bound_p(fsyms, bound)))) {
            xaf_disc_count_matches_loop(spec, fsyms, f1, f2, tail(sites), al_wrap((rem_cnt - 1)), min_need, fidx, sk, cnt, savings)
        } else {
            let (ok, call_nd, ncnt) = xaf_try_one_t2_core(spec, nd, bound, fctx, true, al_at(s, 7), al_at(s, 6), al_at(s, 8));
            if al_truthy(&(ok)) {
                let old_sz = (if (al_at(s, 8) > 0) { al_at(s, 8) } else { xaf_ast_node_count(nd) });
                xaf_disc_count_matches_loop(spec, fsyms, f1, f2, tail(sites), al_wrap((rem_cnt - 1)), min_need, fidx, out_id, al_wrap((cnt + 1)), al_wrap((savings + al_wrap((old_sz - ncnt)))))
            } else {
                xaf_disc_count_matches_loop(spec, fsyms, f1, f2, tail(sites), al_wrap((rem_cnt - 1)), min_need, fidx, sk, cnt, savings)
            }
        }
    }
}

/// Build the secondary site-index key (`:A:<atom>` or `:L:<len>:<head>`) from a template's child-1 filter to narrow candidate site lookups.
pub fn xaf_disc_tmpl_subkey(hak: Val, f1: Val) -> Val {
    if f1.is_none() {
        None
    } else if al_eq(al_at(f1, 0), sym("atom")) {
        concat(hak, ":A:", al_at(f1, 1))
    } else if al_eq(al_at(f1, 0), sym("list")) {
        concat(hak, ":L:", (al_at(f1, 1)).to_string(), ":", al_at(f1, 2))
    } else {
        None
    }
}

/// Measure true non-overlapping match count and AST savings for a candidate template using the Tier 2 matcher.
pub fn xaf_disc_count_matches(params: Val, tmpl: Val, site_idx: Val, min_need: Val) -> Val {
    let hak = xaf_disc_head_arity_key(tmpl);
    let tits = al_at(tmpl, 1);
    let f1 = (if pairp(tail(tits)) { xaf_disc_child_flt(xaf_item_node(head(tail(tits)))) } else { None });
    let subk = xaf_disc_tmpl_subkey(hak, f1);
    let ent = site_idx.get((if subk.is_none() { hak } else { subk }));
    if (ent.is_none() || (head(ent) < min_need) || al_truthy(&(xaf_has_internal_sym_loop(vec![tmpl])))) {
        (0, 0)
    } else {
        let tot = head(ent);
        let sites = tail(ent);
        let f1_chk = (if subk.is_none() { f1 } else { None });
        let f2 = if (pairp(tail(tits)) && pairp(tail(tail(tits)))) {
            xaf_disc_child_flt(xaf_item_node(nth(2, tits)))
        } else {
            None
        };
        let fsyms = xaf_disc_tmpl_free_syms(tmpl, HashMap::new(), None);
        let spec = vec!["__xaf_disc_cand__", "__xaf_disc_cand__", params, tmpl];
        xaf_disc_count_matches_loop(spec, fsyms, f1_chk, f2, sites, tot, min_need, -1, -1, 0, 0)
    }
}

/// Validate, deduplicate, and score a candidate template by MDL net node gain (`savings - def_overhead`).
pub fn xaf_disc_score_template(params: Val, tmpl: Val, site_idx: Val, min_gain: Val, scoped_p: Val, seen: Val, cands: Val) -> Val {
    if (!(al_truthy(&(xaf_disc_validate_cand(params, tmpl))))) {
        (seen, cands)
    } else {
        let canon = xaf_disc_canon_str(tmpl);
        if seen.contains_key(canon) {
            (seen, cands)
        } else {
            let seen2 = map_put(seen, canon, true);
            let arity = xaf_list_len(params);
            let tmpl_sz = xaf_ast_node_count(tmpl);
            let unit_savings = al_wrap((tmpl_sz - al_wrap((1 + arity))));
            let def_ov = al_wrap(((if al_truthy(&(scoped_p)) { 5 } else { 4 }) + al_wrap((arity + tmpl_sz))));
            if ((!al_truthy(&(scoped_p))) && (unit_savings <= 0)) {
                (seen2, cands)
            } else {
                let need_gain = al_wrap((min_gain + def_ov));
                let min_need = if (al_truthy(&(scoped_p)) || (need_gain <= 0)) {
                    3
                } else {
                    {
                        let ceil_m = al_wrap(al_div(al_wrap((need_gain + al_wrap((unit_savings - 1)))), unit_savings));
                        if (ceil_m > 3) {
                            ceil_m
                        } else {
                            3
                        }
                    }
                };
                let (matches, savings) = xaf_disc_count_matches(params, tmpl, site_idx, min_need);
                let gain = al_wrap(((if al_truthy(&(scoped_p)) { savings } else { al_wrap((matches * unit_savings)) }) - def_ov));
                if ((matches >= 3) && (gain >= min_gain)) {
                    (seen2, cons(vec![gain, matches, arity, tmpl_sz, canon, params, tmpl], cands))
                } else {
                    (seen2, cands)
                }
            }
        }
    }
}

/// Generalize a family of instances via LGG, collapse pure repeated holes, renumber gensyms, and score the candidate.
pub fn xaf_disc_eval_family(insts: Val, site_idx: Val, min_gain: Val, scoped_p: Val, seen: Val, cands: Val) -> Val {
    let (okl, tnd, hcnt) = xaf_disc_lgg_bucket(insts);
    if okl.is_none() {
        (seen, cands)
    } else {
        let (okp, pairs, captures) = xaf_disc_check_bucket_loop(tnd, insts, hcnt, true, xaf_disc_init_pure_map(0, hcnt, HashMap::new()), None, HashMap::new(), scoped_p);
        if okp.is_none() {
            (seen, cands)
        } else {
            let (oka, h_to_p, params) = xaf_disc_assign_params_loop(0, hcnt, pairs, HashMap::new(), 0, None);
            if oka.is_none() {
                (seen, cands)
            } else {
                let (lifted, binders) = xaf_disc_binder_params(map_keys(captures), 0, HashMap::new(), None);
                let tmpl0 = xaf_disc_fill_holes(tnd, h_to_p, lifted);
                let all_params = xaf_rev_append(binders, params);
                let (tmpl, gfin) = xaf_disc_renum_gs(tmpl0, HashMap::new(), 0);
                xaf_disc_score_template(all_params, tmpl, site_idx, min_gain, scoped_p, seen, cands)
            }
        }
    }
}

/// Use at most five evenly spaced seeds, including the endpoints. Each pair
/// proposes a template whose support is checked against all eligible sites.
pub fn xaf_disc_sample_seeds(insts: Val, last: Val, pos: Val, picked: Val, acc: Val) -> Val {
    if (picked == 5) {
        reverse(acc)
    } else if (pos == al_wrap(al_div(al_wrap((last * picked)), 4))) {
        xaf_disc_sample_seeds(tail(insts), last, al_wrap((pos + 1)), al_wrap((picked + 1)), cons(head(insts), acc))
    } else {
        xaf_disc_sample_seeds(tail(insts), last, al_wrap((pos + 1)), picked, acc)
    }
}

/// Propose pairwise higher-order templates between one seed and remaining seeds to overcome noisy buckets.
pub fn xaf_disc_eval_seed_pairs(seed: Val, rest: Val, site_idx: Val, min_gain: Val, seen: Val, cands: Val) -> Val {
    if rest.is_none() {
        (seen, cands)
    } else {
        let (seen2, cands2) = xaf_disc_eval_family(vec![seed, head(rest)], site_idx, min_gain, true, seen, cands);
        xaf_disc_eval_seed_pairs(seed, tail(rest), site_idx, min_gain, seen2, cands2)
    }
}

/// Evaluate all unordered pairs of sampled bucket seeds in higher-order discovery mode.
pub fn xaf_disc_eval_seeds(seeds: Val, site_idx: Val, min_gain: Val, seen: Val, cands: Val) -> Val {
    if tail(seeds).is_none() {
        (seen, cands)
    } else {
        let (seen2, cands2) = xaf_disc_eval_seed_pairs(head(seeds), tail(seeds), site_idx, min_gain, seen, cands);
        xaf_disc_eval_seeds(tail(seeds), site_idx, min_gain, seen2, cands2)
    }
}

/// Run template generalization and scoring over every skeleton bucket with at least 3 instances.
pub fn xaf_disc_eval_buckets(bkeys: Val, bmap: Val, site_idx: Val, min_gain: Val, scoped_p: Val, seen: Val, cands: Val) -> Val {
    if bkeys.is_none() {
        cands
    } else {
        let rinsts = bmap.get(head(bkeys));
        if (rinsts.is_none() || tail(rinsts).is_none() || tail(tail(rinsts)).is_none()) {
            xaf_disc_eval_buckets(tail(bkeys), bmap, site_idx, min_gain, scoped_p, seen, cands)
        } else {
            let insts = reverse(rinsts);
            let (seen2, cands2) = xaf_disc_eval_family(insts, site_idx, min_gain, scoped_p, seen, cands);
            if (al_truthy(&(scoped_p)) && pairp(tail(tail(tail(insts))))) {
                let size = xaf_list_len(insts);
                let seeds = if (size <= 5) {
                    insts
                } else {
                    xaf_disc_sample_seeds(insts, al_wrap((size - 1)), 0, 0, None)
                };
                let (seen3, cands3) = xaf_disc_eval_seeds(seeds, site_idx, min_gain, seen2, cands2);
                xaf_disc_eval_buckets(tail(bkeys), bmap, site_idx, min_gain, scoped_p, seen3, cands3)
            } else {
                xaf_disc_eval_buckets(tail(bkeys), bmap, site_idx, min_gain, scoped_p, seen2, cands2)
            }
        }
    }
}

/// Total order comparator ranking candidates by MDL gain DESC, match count DESC, then canonical string ASC.
pub fn xaf_disc_cand_better_p(a: Vec<Val>, b: Vec<Val>) -> bool {
    let ga = al_at(a, 0);
    let gb = al_at(b, 0);
    if (ga > gb) {
        true
    } else if (ga < gb) {
        None
    } else {
        let ma = al_at(a, 1);
        let mb = al_at(b, 1);
        if (ma > mb) {
            true
        } else if (ma < mb) {
            None
        } else {
            (xaf_disc_str_cmp(al_at(a, 4), al_at(b, 4)) < 0)
        }
    }
}

/// Split a list into two alternating halves for deterministic merge sort.
pub fn xaf_disc_split_loop<A>(xs: Vec<A>, left: Vec<A>, right: Vec<A>, toggle: bool) -> Val {
    if xs.is_none() {
        (left, right)
    } else if al_truthy(&(toggle)) {
        xaf_disc_split_loop(tail(xs), cons(head(xs), left), right, None)
    } else {
        xaf_disc_split_loop(tail(xs), left, cons(head(xs), right), true)
    }
}

/// Merge two sorted lists under a checked binary comparator.
pub fn xaf_disc_merge_loop<A>(xs: Vec<A>, ys: Vec<A>, cmp: XafCmp<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        xaf_rev_append(acc, ys)
    } else if ys.is_none() {
        xaf_rev_append(acc, xs)
    } else if al_truthy(&(cmp(head(xs), head(ys)))) {
        xaf_disc_merge_loop(tail(xs), ys, cmp, cons(head(xs), acc))
    } else {
        xaf_disc_merge_loop(xs, tail(ys), cmp, cons(head(ys), acc))
    }
}

/// Generic deterministic merge sort parameterized by a checked binary comparator.
pub fn xaf_disc_merge_sort<A>(xs: Vec<A>, cmp: XafCmp<A>) -> Vec<A> {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        let (l, r) = xaf_disc_split_loop(xs, None, None, true);
        xaf_disc_merge_loop(xaf_disc_merge_sort(l, cmp), xaf_disc_merge_sort(r, cmp), cmp, None)
    }
}

/// Deterministically merge-sort discovered macro candidates.
pub fn xaf_disc_sort_cands(xs: Vec<Vec<Val>>) -> Vec<Vec<Val>> {
    xaf_disc_merge_sort(xs, xaf_disc_cand_better_p)
}

/// Take the top-N highest-ranked items from a list.
pub fn xaf_disc_take_loop<A>(xs: Vec<A>, n: i64, acc: Vec<A>) -> Vec<A> {
    if (xs.is_none() || (n <= 0)) {
        reverse(acc)
    } else {
        xaf_disc_take_loop(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))
    }
}

/// Format a macro parameter list as space-separated names.
pub fn xaf_disc_join_params(params: XafStrList, acc: XafStrList) -> String {
    if params.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let acc2 = (if acc.is_none() { vec![head(params)] } else { cons(head(params), cons(" ", acc)) });
        xaf_disc_join_params(tail(params), acc2)
    }
}

/// Allocate the next `<prefix><idx>` macro name unused anywhere in the input files.
pub fn xaf_disc_next_free_name(prefix: String, idx: i64, used: XafStrSet) -> Val {
    let cand = concat(prefix, idx.to_string());
    let low = string_downcase(cand);
    if used.contains_key(low) {
        xaf_disc_next_free_name(prefix, al_wrap((idx + 1)), used)
    } else {
        (cand, al_wrap((idx + 1)), map_put(used, low, true))
    }
}

/// Pretty-print ranked macro candidates as ready-to-paste `(defmacro ...)` blocks with MDL stats.
pub fn xaf_disc_format_cands(cands: Val, prefix: Val, rank: Val, name_idx: Val, used: Val, acc: Val) -> Val {
    if cands.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let c = head(cands);
        let gain = al_at(c, 0);
        let matches = al_at(c, 1);
        let arity = al_at(c, 2);
        let tmpl_sz = al_at(c, 3);
        let params = al_at(c, 5);
        let tmpl = al_at(c, 6);
        let (mname, next_idx, used2) = xaf_disc_next_free_name(prefix, name_idx, used);
        let pstr = xaf_disc_join_params(params, None);
        let qq_nd = vec![sym("quote"), "`", xaf_mk_item(None, tmpl, ""), -1, -1, -1];
        let body_s = xaf_emit_node("", qq_nd, 2);
        let block = concat("\n\n;; [", rank.to_string(), "] gain=", gain.to_string(), " matches=", matches.to_string(), " arity=", arity.to_string(), " tmpl_nodes=", tmpl_sz.to_string(), "\n(defmacro ", mname, " (", pstr, ")\n  ", body_s, ")");
        xaf_disc_format_cands(tail(cands), prefix, al_wrap((rank + 1)), next_idx, used2, cons(block, acc))
    }
}

/// End-to-end macro discovery pipeline over `(path . src)` pairs returning formatted `defmacro` suggestions.
pub fn xaf_discover_sources(src_pairs: Vec<(String, String)>, dcfg: Vec<Val>) -> Val {
    let prefix = al_vec_get_or(dcfg, 1, "auto-mac-");
    let min_gain = al_vec_get_or(dcfg, 2, 25);
    let max_cnt = al_vec_get_or(dcfg, 3, 15);
    let scoped_p = al_vec_get_or(dcfg, 4, None);
    if (!al_truthy(&(xaf_disc_valid_prefix_p(prefix)))) {
        (None, concat("alien-fmt: invalid --discover-prefix: ", prefix), None)
    } else {
        let (ok, sites, used) = xaf_disc_parse_all_files(src_pairs, 0, None, HashMap::new());
        if ok.is_none() {
            (None, sites, None)
        } else {
            let (site_idx, bmap, bkeys) = xaf_disc_index_sites(sites, scoped_p, HashMap::new(), HashMap::new(), None);
            let raw_cands = xaf_disc_eval_buckets(bkeys, bmap, site_idx, min_gain, scoped_p, HashMap::new(), None);
            let sorted = xaf_disc_sort_cands(raw_cands);
            let top = xaf_disc_take_loop(sorted, max_cnt, None);
            let mode = (if al_truthy(&(scoped_p)) { "--discover-higher-order" } else { "--discover-macros" });
            let hdr = concat(";; alien-fmt ", mode, ": ", xaf_list_len(top).to_string(), " candidate(s) (files=", xaf_list_len(src_pairs).to_string(), " min_gain=", min_gain.to_string(), " max=", max_cnt.to_string(), ")");
            let out = concat(hdr, xaf_disc_format_cands(top, prefix, 1, 1, used, None));
            (true, out, top)
        }
    }
}

/// Read all input file paths into `(path . content)` pairs for multi-file macro discovery.
// !caps: !fs
pub fn xaf_disc_read_files(files: XafStrList, acc: Vec<(String, String)>) -> Vec<(String, String)> {
    if files.is_none() {
        reverse(acc)
    } else {
        let path = head(files);
        let src = read_file(path);
        xaf_disc_read_files(tail(files), cons(cons(path, src), acc))
    }
}

/// CLI runner for `--discover-macros` / `--discover-higher-order` that reads files and prints candidates.
// !caps: (!io !fs)
pub fn xaf_discover_files(files: XafStrList, dcfg: Vec<Val>) -> i64 {
    let src_pairs = xaf_disc_read_files(files, None);
    let (ok, out, top) = xaf_discover_sources(src_pairs, dcfg);
    if ok.is_none() {
        panic!("{}", out);
    } else {
        print(out);
        0
    }
}

/// Extract every `;` comment outside literals, skipping whole whitespace and atom runs.
// local
fn xaf_collect_cmts_loop(s: String, i: i64, n: i64, acc: XafStrList) -> XafStrList {
    let p = bytes_skip_ws(s, i);
    if (p >= n) {
        reverse(acc)
    } else {
        let c = al_at(s, p);
        if (c == 59) {
            let nl = bytes_find_byte(s, p, 10);
            let end = (if (nl < 0) { n } else { nl });
            let txt = xaf_trim_right((&s[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
            xaf_collect_cmts_loop(s, nxt, n, cons(txt, acc))
        } else if ((c == 34) || (c == 124)) {
            let (ok, end, ls) = xaf_skip_lit_loop(s, al_wrap((p + 1)), n, c, 0);
            if al_truthy(&(ok)) {
                xaf_collect_cmts_loop(s, end, n, acc)
            } else {
                reverse(acc)
            }
        } else {
            let end = bytes_scan_atom(s, p);
            xaf_collect_cmts_loop(s, (if (p == end) { al_wrap((p + 1)) } else { end }), n, acc)
        }
    }
}

/// Verify that formatting neither dropped, altered, nor reordered any shebang line or comment.
pub fn xaf_check_comments_preserved(before: String, after: String) -> bool {
    if (before == after) {
        true
    } else {
        {
            let sb_b = xaf_shebang_end(before);
            let sb_a = xaf_shebang_end(after);
            (
                ((&before[0..sb_b] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == (&after[0..sb_a] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) &&
                (xaf_collect_cmts_loop(before, sb_b, before.len(), None) == xaf_collect_cmts_loop(after, sb_a, after.len(), None))
            )
        }
    }
}

/// Self-test assertion checking exact formatted output, lossless comment preservation, and idempotency.
// !caps: !io
pub fn xaf_st_case(name: String, src: String, expected: String, flags: Vec<Val>) -> bool {
    let (ok, chg, out) = xaf_format_source(src, flags);
    if ok.is_none() {
        print(concat("[FAIL] ", name, ": parse error: ", chg));
        None
    } else if (!(out == expected)) {
        print(concat("[FAIL] ", name, "\n  expected:\n", expected, "\n  got:\n", out));
        None
    } else if (!(al_truthy(&(xaf_check_comments_preserved(src, out))))) {
        print(concat("[FAIL] ", name, ": comment mismatch"));
        None
    } else {
        let (ok2, chg2, out2) = xaf_format_source(out, flags);
        if (ok2.is_none() || (!(out2 == out))) {
            print(concat("[FAIL] ", name, ": not idempotent\n", out2));
            None
        } else {
            print(concat("  [PASS] ", name));
            true
        }
    }
}

/// Self-test assertion verifying parse success, comment preservation, and idempotency without pinning exact layout.
// !caps: !io
pub fn xaf_st_cmt_ok(name: String, src: String, flags: Vec<Val>) -> bool {
    let (ok, chg, out) = xaf_format_source(src, flags);
    if ok.is_none() {
        print(concat("[FAIL] ", name, ": parse error: ", chg));
        None
    } else if (!(al_truthy(&(xaf_check_comments_preserved(src, out))))) {
        print(concat("[FAIL] ", name, ": comment mismatch\n  got:\n", out));
        None
    } else {
        let (ok2, chg2, out2) = xaf_format_source(out, flags);
        if (ok2.is_none() || (!(out2 == out))) {
            print(concat("[FAIL] ", name, ": not idempotent\n  out1:\n", out, "\n  out2:\n", out2));
            None
        } else {
            print(concat("  [PASS] ", name));
            true
        }
    }
}

/// Self-test assertion verifying that malformed source is cleanly rejected by the parser.
// !caps: !io
pub fn xaf_st_parse_err(name: String, src: String, flags: Vec<Val>) -> bool {
    let (ok, chg, out) = xaf_format_source(src, flags);
    if ok.is_none() {
        print(concat("  [PASS] ", name));
        true
    } else {
        print(concat("[FAIL] ", name, ": expected parse error, got ok"));
        None
    }
}

/// Self-test suite covering Tier 1 (`when`/`unless`/`when-let`/`if-let`) and Tier 2 template macro folding.
// !caps: (!io !fs !exec)
pub fn xaf_run_fold_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    xaf_all_pass(xaf_st_case("fold-t1-when-single", "(import macros)\n(def f (x)\n  (if (> x 0)\n    (print x)\n    nil))\n", "(import macros)\n(def f (x)\n  (when (> x 0) (print x)))\n", all_fold), xaf_st_case("fold-t1-when-progn", "(import macros)\n(def f (x)\n  (if (> x 0)\n    (progn\n      (a x)\n      (b x))\n    nil))\n", "(import macros)\n(def f (x)\n  (when (> x 0)\n    (a x)\n    (b x)))\n", all_fold), xaf_st_case("fold-t1-unless-single", "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (print x)))\n", "(import macros)\n(def f (x)\n  (unless (= x 0) (print x)))\n", all_fold), xaf_st_case("fold-t1-unless-progn", "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (progn\n      (a x)\n      (b x))))\n", "(import macros)\n(def f (x)\n  (unless (= x 0)\n    (a x)\n    (b x)))\n", all_fold), xaf_st_case("fold-t1-when-let-single", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      nil)))\n", "(import macros)\n(def f (m k)\n  (when-let (v (get m k)) (+ v 1)))\n", all_fold), xaf_st_case("fold-t1-when-let-progn", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (progn\n        (print v)\n        (+ v 1))\n      nil)))\n", "(import macros)\n(def f (m k)\n  (when-let (v (get m k))\n    (print v)\n    (+ v 1)))\n", all_fold), xaf_st_case("fold-t1-if-let", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      0)))\n", "(import macros)\n(def f (m k)\n  (if-let (v (get m k))\n    (+ v 1)\n    0))\n", all_fold), xaf_st_case("fold-t1-qualified-alias", "(import macros :as m)\n(def f (a b tbl k)\n  (list\n    (if a (g1) nil)\n    (if b nil (g2))\n    (let ((v (get tbl k)))\n      (if v (+ v 1) nil))\n    (let ((w (get tbl k)))\n      (if w (+ w 2) 0))))\n", "(import macros :as m)\n(def f (a b tbl k)\n  (list (m/when a (g1))\n    (m/unless b (g2))\n    (m/when-let (v (get tbl k)) (+ v 1))\n    (m/if-let (w (get tbl k))\n      (+ w 2)\n      0)))\n", all_fold), xaf_st_case("fold-t1-only-filter", "(import macros :only (when))\n(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", "(import macros :only (when))\n(def f (a b m k)\n  (list (when a 1)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", all_fold), xaf_st_unchanged("fold-t1-default-flag-off", "(import macros)\n(def f (a m k)\n  (list\n    (if a 1 nil)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", all), xaf_st_unchanged("fold-t1-no-import-macros", "(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) nil))\n    (let ((w (get m k)))\n      (if w (+ w 1) 0))))\n", all_fold), xaf_st_unchanged("fold-t1-if-let-free-in-else-blocked", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (list v))))\n", all_fold), xaf_st_case("fold-t1-shadowed-blocked", "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (if x (progn 1 2) nil))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n", "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (when x (progn 1 2)))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n", all_fold), xaf_st_unchanged("fold-t1-skip-quote-contract-defmacro-vec", "(import macros)\n(defmacro my-m (c)\n  `(if ,c 1 nil))\n(def f ((x int)) -> int\n  (requires (if (> x 0) t nil))\n  (ensures (if (> result 0) t nil))\n  (list '(if x 1 nil) #((if x 1 nil))))\n", all_fold), xaf_st_unchanged("fold-t1-comment-in-discarded-wrapper", "(import macros)\n(def f (c m k)\n  (list\n    (if c\n      (a)\n      ;; keep-else-cmt\n      nil)\n    (if c (a) nil ; keep-eol\n      )\n    (let ((v (get m k))) ; keep-bnds-eol\n      (if v (+ v 1) 0))))\n", all_fold), xaf_st_case("fold-t1-nested-compose-idempotent", "(import macros)\n(def f (a b)\n  (let ((v (if a 1 nil)))\n    (if v\n      (progn\n        (if b nil 2)\n        (let ((x 1))\n          (let ((y 2))\n            (+ v x y))))\n      nil)))\n", "(import macros)\n(def f (a b)\n  (when-let (v (when a 1))\n    (unless b 2)\n    (let* ((x 1)\n           (y 2))\n      (+ v x y))))\n", all_fold), xaf_st_case("fold-t2-1arg-and-2arg", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (+ n 1) (+ (* n 2) (+ y 1))))\n", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (inc1 n) (add-mul n (inc1 y))))\n", all_fold), xaf_st_case("fold-t2-repeated-param-pure-vs-impure", "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (* (+ a 1) (+ a 1)) (* (next-id) (next-id))))\n", "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (sq (+ a 1)) (* (next-id) (next-id))))\n", all_fold), xaf_st_case("fold-t2-keeps-typed-binder-arguments", "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n) (let (((x i64) n)) (+ (* 100 2) 500)))\n", "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n)\n  (bind-some (x i64) n))\n", all_fold), xaf_st_unchanged("fold-t2-keeps-special-form-head-under-shadowing", "(defmacro guarded-lambda (value) `(lambda (fn#) (list (fn# t 120 232) (+ ,value 99) 130)))\n(def demo (n)\n  (lambda (if) (list (if t 120 232) (+ n 99) 130)))\n", all_fold), xaf_st_case("fold-t2-auto-gensym", "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (let ((v (compute y)))\n    (+ v v)))\n", "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (dbl-let (compute y)))\n", all_fold), xaf_st_case("fold-t2-auto-gensym-capture-blocked", "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let ((v 10))\n      (+ v (+ y 1)))))\n", "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let-plus 10 (+ y 1))))\n", all_fold), xaf_st_unchanged("fold-t2-shadowed-macro-and-head-blocked", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (inc1 n)\n  (+ n 1))\n(def g (+ n)\n  (+ n 1))\n", all_fold), xaf_st_cmt_ok("fold-t2-wrapper-comment-preserved", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (a b)\n  (list\n    (+ a ; keep-wrapper-cmt\n       1)\n    (+ (* a ; inside-arg\n          b)\n       1)))\n", all_fold), xaf_st_unchanged("fold-t1-fail-closed-except-and-local-macros", "(import macros :except (when))\n(def f (x)\n  (if x 1 nil))\n", all_fold), xaf_st_case("fold-t1-module-scoping", "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (if x 1 nil)))\n(def top (x)\n  (if x 1 nil))\n", "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (mm/when x 1)))\n(def top (x)\n  (when x 1))\n", all_fold), xaf_st_unchanged("fold-t1-invalid-binders-blocked", "(import macros)\n(def f (m k)\n  (list\n    (let (((v int) (get m k)))\n      (if v (+ v 1) 0))\n    (let ((__xa_v (get m k)))\n      (if __xa_v (+ __xa_v 1) 0))))\n", all_fold), xaf_st_case("fold-t2-gs-bijection-and-literal-collision", "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list\n    (let ((u 1) (v 2))\n      (+ u v))\n    (let ((y 10))\n      (+ y y))\n    (let ((v 10))\n      (+ v y))))\n", "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list (pair-add 1 2)\n    (let ((y 10))\n      (+ y y))\n    (add-y 10)))\n", all_fold), xaf_st_unchanged("fold-t2-invalid-templates-and-cmt-reorder-blocked", "(defmacro bad-rest (x &rest ys) `(+ ,x 1))\n(defmacro bad-spl (xs) `(list ,@xs))\n(defmacro bad-unused (x y) `(+ ,x 1))\n(defmacro bad-gs (x) `(+ free# ,x))\n(defmacro dup (x) `(+ ,x 1))\n(defmacro dup (x) `(+ ,x 2))\n(defmacro rev-sub (a b) `(- ,b ,a))\n(def f (x y)\n  (list (+ x 1) (+ x 2)\n    (- (+ x ; c1\n          1)\n       (+ y ; c2\n          2))))\n", all_fold))
}

/// Count non-overlapping occurrences of a substring to verify folded macro call counts in tests.
pub fn xaf_st_count_substr(hay: Val, needle: Val, pos: Val, acc: Val) -> Val {
    let hit = string_find(hay, needle, pos);
    if (hit < 0) {
        acc
    } else {
        xaf_st_count_substr(hay, needle, al_wrap((hit + needle.len())), al_wrap((acc + 1)))
    }
}

/// Self-test helper verifying macro discovery, expected match/arity stats, round-trip folding, and idempotency.
// !caps: !io
pub fn xaf_st_disc_roundtrip(name: Val, src: Val, dcfg: Val, exp_matches: Val, exp_arity: Val, req_substr: Val) -> Val {
    let (ok, out, top) = xaf_discover_sources(vec![cons("test.aln", src)], dcfg);
    if ok.is_none() {
        print(concat("[FAIL] ", name, ": discover error: ", out));
        None
    } else if top.is_none() {
        print(concat("[FAIL] ", name, ": no candidates discovered\n", out));
        None
    } else {
        let c0 = head(top);
        let gain = al_at(c0, 0);
        let matches = al_at(c0, 1);
        let arity = al_at(c0, 2);
        let pfx = al_at(dcfg, 1);
        let mcall = concat("(", pfx, "1 ");
        let combined = concat(out, "\n\n", src);
        let all_fold = if al_truthy(&(al_at(dcfg, 4))) {
            vec![None, None, None, None, true, true]
        } else {
            vec![true, true, true, true, true, None]
        };
        if (!(matches == exp_matches)) {
            print(concat("[FAIL] ", name, ": expected matches=", exp_matches.to_string(), " got ", matches.to_string(), "\n", out));
            None
        } else if (!(arity == exp_arity)) {
            print(concat("[FAIL] ", name, ": expected arity=", exp_arity.to_string(), " got ", arity.to_string(), "\n", out));
            None
        } else if (gain <= 0) {
            print(concat("[FAIL] ", name, ": expected gain>0 got ", gain.to_string()));
            None
        } else if ((req_substr.len() > 0) && (string_find(out, req_substr, 0) < 0)) {
            print(concat("[FAIL] ", name, ": missing '", req_substr, "' in:\n", out));
            None
        } else {
            let (fok, fchg, fout) = xaf_format_source(combined, all_fold);
            if (fok.is_none() || fchg.is_none()) {
                print(concat("[FAIL] ", name, ": fold-macros failed or made no change\n", out));
                None
            } else if (!(xaf_st_count_substr(fout, mcall, 0, 0) == exp_matches)) {
                print(concat("[FAIL] ", name, ": expected ", exp_matches.to_string(), " folded calls, got:\n", fout));
                None
            } else if (!(al_truthy(&(xaf_check_comments_preserved(combined, fout))))) {
                print(concat("[FAIL] ", name, ": comment drift during fold"));
                None
            } else {
                let (fok2, fchg2, fout2) = xaf_format_source(fout, all_fold);
                if (fok2.is_none() || (!(fout2 == fout))) {
                    print(concat("[FAIL] ", name, ": fold not idempotent"));
                    None
                } else {
                    print(concat("  [PASS] ", name));
                    true
                }
            }
        }
    }
}

/// Self-test suite covering LGG discovery, purity-safe collapsing, scoped holes, tie-breaking, and guards.
// !caps: (!io !fs !exec)
pub fn xaf_run_discover_self_tests() -> Val {
    let dcfg1 = vec![true, "auto-mac-", 10, 1, None];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    let higher = vec![true, "auto-mac-", 1, 1, true];
    xaf_all_pass(xaf_st_disc_roundtrip("discover-pure-pattern-and-fold", "(def f (a b c d)\n  ;; keep-fn-cmt\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n", dcfg1, 4, 1, "(defmacro auto-mac-1 (p0)"), xaf_st_disc_roundtrip("discover-auto-gensym-let-and-fold", "(def g (x y z w)\n  ;; keep-let-cmt\n  (list\n    (let ((a (f1 x))) (if (null a) 0 (+ a 1)))\n    (let ((b (f2 y))) (if (null b) 0 (+ b 1)))\n    (let ((c (f3 z))) (if (null c) 0 (+ c 1)))\n    (let ((d (f4 w))) (if (null d) 0 (+ d 1)))))\n", dcfg1, 4, 1, "v0#"), xaf_st_disc_roundtrip("discover-impure-no-merge", "(def h (x y z w)\n  (list\n    (if (eq (tick1 x) 0) (+ (tick1 x) 1) -1)\n    (if (eq (tick2 y) 0) (+ (tick2 y) 1) -1)\n    (if (eq (tick3 z) 0) (+ (tick3 z) 1) -1)\n    (if (eq (tick4 w) 0) (+ (tick4 w) 1) -1)))\n", dcfg1, 4, 2, "(defmacro auto-mac-1 (p0 p1)"), xaf_st_disc_roundtrip("discover-pure-repeated-param-merge", "(def p (x y z w)\n  (list\n    (if (eq (+ x 1) 0) (* (+ x 1) 2) -1)\n    (if (eq (- y 2) 0) (* (- y 2) 2) -1)\n    (if (eq (* z 3) 0) (* (* z 3) 2) -1)\n    (if (eq (fx+ w 4) 0) (* (fx+ w 4) 2) -1)))\n", dcfg1, 4, 1, "(defmacro auto-mac-1 (p0)"), xaf_st_disc_roundtrip("discover-scoped-let-hole", "(def demo ()\n  (list\n    (let ((a (list 1 2 3)))\n      (if (and (pairp a) (pairp (cdr a)))\n        (list 'ok (car a) (len a) (+ (len a) 1))\n        (list 'empty nil 0 0)))\n    (let ((b (list 4 5 6)))\n      (if (and (pairp b) (pairp (cdr b)))\n        (list 'ok (car b) (len b) (len (reverse b)))\n        (list 'empty nil 0 0)))\n    (let ((c (list 7 8 9)))\n      (if (and (pairp c) (pairp (cdr c)))\n        (list 'ok (car c) (len c) (* (len c) 2))\n        (list 'empty nil 0 0)))\n    (let ((d (list 10 11 12)))\n      (if (and (pairp d) (pairp (cdr d)))\n        (list 'ok (car d) (len d) (car (reverse d)))\n        (list 'empty nil 0 0)))))\n", higher, 4, 5, "(let ((,b0"), xaf_st_disc_roundtrip("discover-scoped-lambda-hole", "(def f ()\n  (list\n    (lambda (a) (if (and (pairp a) (pairp (cdr a))) (list 'ok (car a) (len a) (+ (len a) 1)) (list 'empty nil 0 0)))\n    (lambda (b) (if (and (pairp b) (pairp (cdr b))) (list 'ok (car b) (len b) (len (reverse b))) (list 'empty nil 0 0)))\n    (lambda (c) (if (and (pairp c) (pairp (cdr c))) (list 'ok (car c) (len c) (* (len c) 2)) (list 'empty nil 0 0)))\n    (lambda (d) (if (and (pairp d) (pairp (cdr d))) (list 'ok (car d) (len d) (car (reverse d))) (list 'empty nil 0 0)))))\n", higher, 4, 2, "(lambda (,b0)"), xaf_st_disc_roundtrip("discover-refine-outlier-bucket", "(def demo (x y z w)\n  (list\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr x))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr y))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr z))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (mod w 8) 10) 20) 30) 41)))\n", higher, 3, 1, "(mod (* (+ (fx+ (fx* (len (reverse (cdr ,p0)))"), xaf_st_disc_roundtrip("discover-fold-before-formatting", "(def demo (a b c d)\n  (list (if (pairp a) (if (pairp (cdr a)) (+ (len a) 1) 0) 0)\n        (if (pairp b) (if (pairp (cdr b)) (+ (len b) 1) 0) 0)\n        (if (pairp c) (if (pairp (cdr c)) (+ (len c) 1) 0) 0)\n        (if (pairp d) (if (pairp (cdr d)) (+ (len d) 1) 0) 0)))\n", higher, 4, 1, "(if (pairp ,p0)"), xaf_st_disc_roundtrip("discover-fold-excludes-shadowing", "(defvar z 2)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) z) (car (cons z a)))\n        (if (pairp b) (+ (len b) z) (car (cons z b)))\n        (if (pairp c) (+ (len c) z) (car (cons z c)))\n        (let ((z 9))\n          (if (pairp d) (+ (len d) z) (car (cons z d))))))\n", higher, 3, 1, "(+ (len ,p0) z)"), {
        let src = "(import external)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) 2) (car (cons 3 a)))\n        (if (pairp b) (+ (len b) 2) (car (cons 3 b)))\n        (if (pairp c) (+ (len c) 2) (car (cons 3 c)))\n        (if (pairp d) (+ (len d) 2) (car (cons 3 d)))))\n";
        let macro_ = "(defmacro auto-mac-1 (p0) `(if (pairp ,p0) (+ (len ,p0) 2) (car (cons 3 ,p0))))\n";
        let (ok, out, top) = xaf_discover_sources(vec![cons("test.aln", src)], higher);
        if (al_truthy(&(ok)) && top.is_none()) {
            xaf_st_unchanged("discover-blocks-opaque-import-collision", concat(macro_, src), vec![None, None, None, None, true, true])
        } else {
            print(concat("[FAIL] discover-blocks-opaque-import-collision:\n", out));
            None
        }
    }, {
        let src_skip = "(defmacro m (x) `(if (null ,x) 0 ,x))\n(def f ((a int) (b int)) -> int\n  (requires (if (null a) 0 a))\n  (ensures (if (null b) 0 b))\n  (list\n    '(if (null a) 0 a)\n    #((if (null a) 0 a) (if (null b) 0 b))\n    (if (null a) 0 a)\n    (if (null b) 0 b)\n    (if (null a) ; wrapper-cmt-1\n      0 a)\n    (if (null b) ; wrapper-cmt-2\n      0 b)))\n";
        let (ok, out, top) = xaf_discover_sources(vec![cons("skip.aln", src_skip)], dcfg_low);
        if (al_truthy(&(ok)) && top.is_none()) {
            print("  [PASS] discover-skip-nonexpr-and-wrapper-cmt");
            true
        } else {
            print(concat("[FAIL] discover-skip-nonexpr-and-wrapper-cmt: expected 0 cands\n", out));
            None
        }
    }, {
        let s1 = "(def f1 (a b)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (+ (* a 2) 3)\n    (+ (* b 2) 3)))\n";
        let s2 = "(def f2 (c d)\n  (list\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))\n    (+ (* c 2) 3)\n    (+ (* d 2) 3)))\n";
        let pairs = vec![cons("a.aln", s1), cons("b.aln", s2)];
        let dcfg_c = vec![true, "my-mac-", 1, 1, None];
        let (ok1, out1, top1) = xaf_discover_sources(pairs, dcfg_c);
        let (ok2, out2, top2) = xaf_discover_sources(pairs, dcfg_c);
        if (al_truthy(&(ok1)) &&
            al_truthy(&(ok2)) &&
            (out1 == out2) &&
            (xaf_list_len(top1) == 1) &&
            (string_find(out1, "(defmacro my-mac-1 ", 0) >= 0) &&
            (string_find(out1, "files=2", 0) >= 0)) {
            print("  [PASS] discover-deterministic-multifile-prefix-max");
            true
        } else {
            print(concat("[FAIL] discover-deterministic-multifile-prefix-max:\n", out1));
            None
        }
    }, {
        let src_tie = "(def t1 (a b c d)\n  (list\n    (zb (+ a 1) 2) (zb (+ b 1) 2) (zb (+ c 1) 2) (zb (+ d 1) 2)\n    (za (+ a 1) 2) (za (+ b 1) 2) (za (+ c 1) 2) (za (+ d 1) 2)))\n";
        let (ok, out, top) = xaf_discover_sources(vec![cons("tie.aln", src_tie)], dcfg_low);
        if (al_truthy(&(ok)) &&
            (xaf_list_len(top) == 2) &&
            (al_at(head(top), 4) == "(za (+ ,p0 1) 2)") &&
            (al_at(head(tail(top)), 4) == "(zb (+ ,p0 1) 2)")) {
            print("  [PASS] discover-tiebreak-lexicographic");
            true
        } else {
            print(concat("[FAIL] discover-tiebreak-lexicographic:\n", out));
            None
        }
    })
}

/// Regression suite locking in adversarial-audit fixes for module scoping, capture, gensym bijection, and `->>` safety.
// !caps: (!io !fs !exec)
pub fn xaf_run_audit_regression_tests() -> Val {
    let all_fold = vec![true, true, true, true, true, None];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    xaf_all_pass(xaf_st_unchanged("audit-c1-mod-local-t2-blocked", "(def helper (x) (+ x 1000))\n(module m (export run)\n  (def helper (x) (+ x 1))\n  (defmacro inc-h (x) `(helper (+ ,x 2)))\n  (def run () (helper (+ 5 2))))\n", all_fold), xaf_st_unchanged("audit-c1-imported-and-aliased-t2-blocked", "(module foo (export bar) (def bar (x) (+ x 10)))\n(import foo)\n(import foo :as f)\n(defmacro m1 (x) `(bar (+ ,x 1)))\n(defmacro m2 (x) `(f/bar (+ ,x 1)))\n(def main () (list (bar (+ 5 1)) (f/bar (+ 5 1))))\n", all_fold), xaf_st_case("audit-c2-binder-shadows-import-blocked", "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list\n    (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7)) (if bar (+ bar 1) nil))\n    (let ((bar 5)) (+ bar 1))))\n", "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7))\n      (when bar (+ bar 1)))\n    (let ((bar 5)) (+ bar 1))))\n", all_fold), {
        let s_t2 = "(defmacro m (x) `(list ,x :k#))\n(def main () (list 1 :k#))\n";
        let s_d = "(def f (a b c d)\n  (list\n    (list (+ a 2) ':tag# 0)\n    (list (+ b 2) ':tag# 0)\n    (list (+ c 2) ':tag# 0)\n    (list (+ d 2) ':tag# 0)))\n";
        let ok1 = xaf_st_unchanged("audit-c3-t2-trailing-hash-blocked", s_t2, all_fold);
        let (dok, dout, dtop) = xaf_discover_sources(vec![cons("c3.aln", s_d)], dcfg_low);
        if (al_truthy(&(ok1)) && al_truthy(&(dok)) && (string_find(dout, ":tag#", 0) < 0)) {
            print("  [PASS] audit-c3-discover-trailing-hash-blocked");
            true
        } else {
            print(concat("[FAIL] audit-c3-discover-trailing-hash-blocked:\n", dout));
            None
        }
    }, xaf_st_case("audit-h4-import-source-order", "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (if x 1 nil) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (if x nil 42))\n", "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (when x 1) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (m/unless x 42))\n", all_fold), {
        let s_t2 = "(defmacro m (x) `(lambda (+) (list ,x ,x 0 0)))\n(def f (a) (lambda (+) (list (+ a) (+ a) 0 0)))\n";
        let s_d = "(def f (a b c d)\n  (list\n    (lambda (+) (list (+ a) (+ a) 0 0))\n    (lambda (+) (list (+ b) (+ b) 0 0))\n    (lambda (+) (list (+ c) (+ c) 0 0))\n    (lambda (+) (list (+ d) (+ d) 0 0))))\n";
        let ok1 = xaf_st_unchanged("audit-h5-t2-nested-shadowed-purity", s_t2, all_fold);
        let (dok, dout, dtop) = xaf_discover_sources(vec![cons("h5.aln", s_d)], dcfg_low);
        if (al_truthy(&(ok1)) && al_truthy(&(dok)) && (string_find(dout, "(list ,p0 ,p0 0 0)", 0) < 0)) {
            print("  [PASS] audit-h5-discover-nested-shadowed-purity");
            true
        } else {
            print(concat("[FAIL] audit-h5-discover-nested-shadowed-purity:\n", dout));
            None
        }
    }, {
        let s_col = "(def auto-mac-1 (x) (+ x 99))\n(def f (a b c d)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n";
        let (dok, dout, dtop) = xaf_discover_sources(vec![cons("h6.aln", s_col)], vec![true, "auto-mac-", 10, 1, None]);
        if (al_truthy(&(dok)) &&
            (string_find(dout, "(defmacro auto-mac-2 (p0)", 0) >= 0) &&
            (string_find(dout, "(defmacro auto-mac-1 ", 0) < 0)) {
            print("  [PASS] audit-h6-discover-collision-free-name");
            true
        } else {
            print(concat("[FAIL] audit-h6-discover-collision-free-name:\n", dout));
            None
        }
    }, xaf_st_unchanged("audit-m7-parallel-dup-binder-blocked", "(defmacro m (x y) `(let ((a# ,x) (u ,y)) a#))\n(def f () (let ((u 10) (u 20)) u))\n", all_fold), {
        let (okb, vb) = xaf_disc_parse_nonneg_int("999999999999999999999999999");
        if okb.is_none() {
            print("  [PASS] audit-m8-bigint-cli-rejected");
            true
        } else {
            print("[FAIL] audit-m8-bigint-cli-rejected");
            None
        }
    }, {
        let s_st = "(import macros)\n(struct when x y)\n(def f (v) (if v 1 nil))\n";
        let s_an = "(def f (r0)\n  (list\n    (if (and (not (null r0)) (eq (car r0) 'a)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'b)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'c)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'd)) (cdr r0) nil)))\n";
        let ok1 = xaf_st_unchanged("audit-m9-untyped-struct-shadows-when", s_st, all_fold);
        let (dok, dout, dtop) = xaf_discover_sources(vec![cons("an.aln", s_an)], dcfg_low);
        if (al_truthy(&(ok1)) && al_truthy(&(dok)) && dtop.is_none()) {
            print("  [PASS] audit-non-anaphoric-r0-filtered");
            true
        } else {
            print(concat("[FAIL] audit-non-anaphoric-r0-filtered:\n", dout));
            None
        }
    }, xaf_st_unchanged("audit-r2-h1-anaphoric-mac-t1-blocked", "(import macros)\n(defmacro getv () `v)\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v (+ v 1) (getv))))\n", all_fold), xaf_st_unchanged("audit-r2-h1-anaphoric-mac-t2-blocked", "(defmacro getv () `v)\n(defmacro or2 (e d) `(let ((r# ,e)) (if r# r# ,d)))\n(def k3 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n", all_fold), xaf_st_unchanged("audit-r2-h2-thread-step-not-folded", "(defmacro inc1 (a) `(+ ,a 1))\n(def f () (->> 10 (+ 5 1)))\n", all_fold), {
        let s_j = "(defmacro inc1 (a) `(+ ,a 1))\n(def f (x)\n  (let* ((a (g x))\n         (a (+ a 1)))\n    (h a)))\n";
        let (ok1, c1, o1) = xaf_format_source(s_j, all_fold);
        let (ok2, c2, o2) = xaf_format_source(o1, all_fold);
        if (al_truthy(&(ok1)) &&
            al_truthy(&(ok2)) &&
            c2.is_none() &&
            ((string_find(o1, "->>", 0) < 0) || (string_find(o1, "(inc1", 0) < 0))) {
            print("  [PASS] audit-r2-h2-thread-then-fold-idempotent");
            true
        } else {
            print(concat("[FAIL] audit-r2-h2-thread-then-fold-idempotent:\n", o1, "\n---\n", o2));
            None
        }
    }, xaf_st_unchanged("audit-r2-m3-internal-sym-arg-blocked", "(defmacro pair1 (a) `(cons ,a 1))\n(def f () (cons '__xa_mod_top 1))\n", all_fold), xaf_st_unchanged("audit-r3-h4-template-user-mac-blocked", "(defmacro getv () `v)\n(defmacro or3 (e)\n  `(let ((r# ,e))\n     (if r# r# (list (getv) 0))))\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n", all_fold), xaf_st_unchanged("audit-r3-m5-shadowed-thread-step-not-folded", "(defmacro inc1 (a) `(+ ,a 1))\n(def f (->> x) (->> x (+ 5 1)))\n", all_fold), xaf_st_unchanged("audit-r3-l6-internal-sym-template-blocked", "(defmacro pair1 (a) `(cons ,a '__xa_mod_top))\n(def f () (cons 1 '__xa_mod_top))\n", all_fold), {
        let s_up = "(def f1 (a) (+ (+ a 10) (+ __XA_FOO 20)))\n(def f2 (b) (+ (+ b 10) (+ __XA_BAR 20)))\n(def f3 (c) (+ (+ c 10) (+ __XA_BAZ 20)))\n(def f4 (d) (+ (+ d 10) (+ __XA_QUX 20)))\n";
        let s_bar = "(def f1 (a) (+ (+ a 10) (+ |\\_\\_xa_foo| 20)))\n(def f2 (b) (+ (+ b 10) (+ |\\_\\_xa_bar| 20)))\n(def f3 (c) (+ (+ c 10) (+ |\\_\\_xa_baz| 20)))\n(def f4 (d) (+ (+ d 10) (+ |\\_\\_xa_qux| 20)))\n";
        let (ok1, _o1, t1) = xaf_discover_sources(vec![cons("up.aln", s_up)], dcfg_low);
        let (ok2, _o2, t2) = xaf_discover_sources(vec![cons("bar.aln", s_bar)], dcfg_low);
        if (al_truthy(&(ok1)) && al_truthy(&(ok2)) && t1.is_none() && t2.is_none()) {
            print("  [PASS] audit-r4-h1-upper-bar-internal-sym-discover-blocked");
            true
        } else {
            print("[FAIL] audit-r4-h1-upper-bar-internal-sym-discover-blocked");
            None
        }
    }, {
        let all_def = vec![true, true, true, true, None, None];
        xaf_all_pass(xaf_st_unchanged("audit-r4-4-cond-bar-t-let-blocked", "(def f (a b)\n  (let ((|t| nil))\n    (if a 1 (if b 2 3))))\n", all_def), xaf_st_unchanged("audit-r4-4-cond-bar-T-param-blocked", "(def f (|T| a b)\n  (if a 1 (if b 2 3)))\n", all_def), xaf_st_unchanged("audit-r4-4-cond-bar-t-test-blocked", "(def f (a b)\n  (if |t| 1 (if b 2 3)))\n", all_def), xaf_st_unchanged("audit-r4-4-fold-iflet-bar-t-blocked", "(import macros)\n(def f (x)\n  (let ((|t| x))\n    (if |t| (+ |t| 1) 99)))\n", all_fold), xaf_st_unchanged("audit-r4-4-fold-iflet-bar-nil-empty-blocked", "(import macros)\n(def f (x)\n  (list\n    (let ((|nil| x)) (if |nil| (+ |nil| 1) 99))\n    (let ((|| x)) (if || (+ || 1) 99))))\n", all_fold), xaf_st_case("audit-rev-h4-bar-pipe-bijective-let", "(def f (x)\n  (let ((|\\|12| x) (|12| 99))\n    (let ((z (+ |\\|12| |12|)))\n      z)))\n", "(def f (x)\n  (let* ((|\\|12| x)\n         (|12| 99)\n         (z (+ |\\|12| |12|)))\n    z))\n", all_def), xaf_st_case("audit-rev-h4-fold-bar-pipe-nil-valid-binder", "(import macros)\n(def f (x)\n  (let ((|\\|nil| x))\n    (if |\\|nil| (+ |\\|nil| 1) 99)))\n", "(import macros)\n(def f (x)\n  (if-let (|\\|nil| x)\n    (+ |\\|nil| 1)\n    99))\n", all_fold), xaf_st_unchanged("audit-sol-4-par-let-inner-macro-not-letstar", "(defmacro get-x () `x)\n(def main ()\n  (let ((x 10))\n    (let ((x 20) (y (get-x)))\n      (list x y))))\n", all_def), xaf_st_unchanged("audit-sol-4-par-let-outer-macro-not-letstar", "(defmacro get-x () `x)\n(def main (x)\n  (let ((x 20) (y (get-x)))\n    (let ((z 30))\n      (list x y z))))\n", all_def))
    })
}

/// Regression: the in-place writer must refuse hard-linked and read-only files and leave them untouched.
// !caps: (!io !fs !exec)
pub fn xaf_st_atomic_guards() -> Val {
    let d0 = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_st.XXXXXX\") && printf %s \"$d\""
        ],
        ""
    );
    let d = nth(1, d0);
    let setup = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; cd \"$1\" && printf old > plain && printf old > hl && ln hl hl2 && printf old > ro && chmod 444 ro",
            "_",
            d
        ],
        ""
    );
    let r_plain = sys_exec(vec!["/bin/sh", "-c", xaf_atomic_script(), "_", concat(d, "/plain")], "new");
    let r_hl = sys_exec(vec!["/bin/sh", "-c", xaf_atomic_script(), "_", concat(d, "/hl")], "new");
    let r_ro = sys_exec(vec!["/bin/sh", "-c", xaf_atomic_script(), "_", concat(d, "/ro")], "new");
    let chk = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; cd \"$1\" && [ \"$(cat plain)\" = new ] && [ \"$(cat hl)\" = old ] && [ \"$(cat hl2)\" = old ] && [ \"$(cat ro)\" = old ]",
            "_",
            d
        ],
        ""
    );
    let _rm = sys_exec(
        vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; chmod -R -- u+w \"$1\"; rm -rf -- \"$1\"", "_", d],
        ""
    );
    let ok = (
        (nth(0, setup) == 0) &&
        ((nth(0, r_plain) == 0) && ((nth(0, r_hl) == 1) && ((nth(0, r_ro) == 1) && (nth(0, chk) == 0))))
    );
    if al_truthy(&(ok)) {
        print("  [PASS] in-place writer refuses hard-linked and read-only files");
        true
    } else {
        print("[FAIL] in-place writer guards (hard link / read-only)");
        None
    }
}

/// Regression (Sol #1 + Rev-H1): CLI stdout preserves EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair, and separates multi-file stdout.
// !caps: (!io !fs !exec !try)
pub fn xaf_st_shebang_eof_stdout() -> Val {
    let d0 = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_sb.XXXXXX\") && printf %s \"$d\""
        ],
        ""
    );
    let d = nth(1, d0);
    let self_r = xa_try(
        (|| {
            sys_readlink("/proc/self/exe")
        })
    );
    let self_exe = if (al_eq(al_at(self_r, 0), sym("ok")) &&
            stringp(al_at(self_r, 1)) &&
            ((al_at(self_r, 1)).len() > 0)) {
        al_at(self_r, 1)
    } else {
        head(sys_argv())
    };
    let f_sb = concat(d, "/shebang.aln");
    let f_ok = concat(d, "/ok.aln");
    let f_out = concat(d, "/out.bin");
    let f_cmp = concat(d, "/cmp.bin");
    let u_dir = concat(d, "/u");
    let _w1 = write_file(f_sb, "#!");
    let _w2 = write_file(f_ok, "(def f () 1)\n");
    let _mu = sys_mkdir(u_dir);
    let r_pipe = sys_exec(vec![self_exe, f_sb], "");
    let r_file = sys_exec(vec!["/bin/sh", "-c", "\"$1\" \"$2\" > \"$3\"", "_", self_exe, f_sb, f_out], "");
    let file_bytes = (if (nth(0, r_file) == 0) { read_file(f_out) } else { "" });
    let r_cmp = sys_exec(
        vec!["/bin/sh", "-c", "(\"$1\" \"$2\"; printf 'AFTER\\n') > \"$3\"", "_", self_exe, f_sb, f_cmp],
        ""
    );
    let cmp_bytes = (if (nth(0, r_cmp) == 0) { read_file(f_cmp) } else { "" });
    let r_unlk = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
            "_",
            self_exe,
            f_sb,
            u_dir
        ],
        ""
    );
    let u_entries = sys_readdir(u_dir);
    let r_sock = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
            "_",
            self_exe,
            f_sb
        ],
        ""
    );
    let r_multi = sys_exec(vec![self_exe, f_sb, f_ok], "");
    let _rm = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; rm -rf -- \"$1\"", "_", d], "");
    let ok = (
        (nth(0, d0) == 0) &&
        (
            (nth(0, r_pipe) == 0) &&
            (
                (nth(1, r_pipe) == "#!") &&
                (
                    (nth(0, r_file) == 0) &&
                    (
                        (file_bytes == "#!") &&
                        (
                            (nth(0, r_cmp) == 0) &&
                            (
                                (cmp_bytes == "#!AFTER\n") &&
                                (
                                    (nth(0, r_unlk) == 0) &&
                                    (
                                        (nth(1, r_unlk) == "#!") &&
                                        (
                                            u_entries.is_none() &&
                                            ((nth(0, r_sock) == 0) && ((nth(0, r_multi) == 0) && (nth(1, r_multi) == "#!\n(def f () 1)\n")))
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
    if al_truthy(&(ok)) {
        print("  [PASS] cli-stdout-preserves-eof-only-shebang");
        true
    } else {
        print(concat("[FAIL] cli-stdout-preserves-eof-only-shebang (pipe=", format_sexp(nth(1, r_pipe)), " file=", format_sexp(file_bytes), " cmp=", format_sexp(cmp_bytes), " unlk=", format_sexp(nth(1, r_unlk)), " u-ent=", format_sexp(u_entries), " sock-rc=", (nth(0, r_sock)).to_string(), " multi=", format_sexp(nth(1, r_multi)), ")"));
        None
    }
}

/// Self-test suite verifying Wave 2 Haskell-style typing parity: type aliases, explicit fn type params, and checked `(fn ...)` types.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave2_typing_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    xaf_all_pass(xaf_st_unchanged("wave2-type-aliases-top-level", ";; Map variable names to integers.\n(type Env (map str i64))\n\n;; Parameterized table alias.\n(type (Table v) (map str v))\n", all), xaf_st_unchanged("wave2-type-aliases-skip-fold", "(defmacro mk-map (k v) `(map ,k ,v))\n(type Env (map str i64))\n(type (Table v) (map str v))\n(type Pred (fn (i64 str) bool))\n", all_fold), {
        let s_disc = "(type T1 (map str (list i64)))\n(type T2 (map str (list i64)))\n(type T3 (map str (list i64)))\n(type T4 (map str (list i64)))\n";
        let (ok, out, top) = xaf_discover_sources(vec![cons("w2.aln", s_disc)], dcfg_low);
        if (al_truthy(&(ok)) && top.is_none()) {
            print("  [PASS] wave2-type-aliases-skip-discover");
            true
        } else {
            print(concat("[FAIL] wave2-type-aliases-skip-discover:\n", out));
            None
        }
    }, xaf_st_unchanged("wave2-def-tparams-swap-unchanged", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n", all), xaf_st_case("wave2-def-tparams-swap-letstar", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n", all), xaf_st_unchanged("wave2-def-local-tparams-id-unchanged", "(def- (id a) ((x a)) -> a x)\n", all), xaf_st_case("wave2-def-local-tparams-thread", "(def- (pipe-id a) ((x a)) -> a\n  (let* ((y (f1 x))\n         (z (f2 y)))\n    (f3 z)))\n", "(def- (pipe-id a) ((x a)) -> a\n  (->> x\n    f1\n    f2\n    f3))\n", all), xaf_st_case("wave2-defun-and-defun-local-tparams", "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let ((r x))\n    (let ((out r))\n      out)))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (if (null x)\n    (funcall f x)\n    (if (pairp x)\n      (funcall f x)\n      (funcall f x))))\n", "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let* ((r x)\n         (out r))\n    out))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (cond\n    ((null x) (funcall f x))\n    ((pairp x) (funcall f x))\n    (t (funcall f x))))\n", all), xaf_st_case("wave2-checked-fn-types-all-positions", "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let ((v (funcall f)))\n    (let ((w (+ v 1)))\n      w)))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0))))\n      (let ((ys (map-impl xs f)))\n        ys))))\n", "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let* ((v (funcall f))\n         (w (+ v 1)))\n    w))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let* (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0)))\n           (ys (map-impl xs f)))\n      ys)))\n", all), xaf_st_case("wave2-module-types-and-generic-defs", "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x))))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n", "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x)))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n", all), xaf_st_unchanged("wave2-generic-def-shadows-tier1-macro", "(import macros)\n(def (when a) ((x a)) -> a x)\n(def f (c)\n  (if c 1 nil))\n", all_fold), xaf_st_case("wave2-generic-def-registers-local-def", "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (let* ((b (step acc))\n         (c (step b)))\n    (step c)))\n", "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (->> acc\n    step\n    step\n    step))\n", all), xaf_st_unchanged("wave2-ext-import-type-blocks-letstar", "(import ext)\n(def f (a)\n  (let ((x 1) (y (type a)))\n    (let ((z 3))\n      (list x y z))))\n", all), xaf_st_unchanged("wave2-ext-import-type-blocks-if-let", "(import macros)\n(import ext)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (type))))\n", all_fold), xaf_st_case("wave2-expr-type-call-formatted-and-folded", "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type (let ((a x)) (let ((b (+ a 1))) b)))\n    (type (+ x 1))))\n", "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type\n      (let* ((a x)\n             (b (+ a 1)))\n        b))\n    (inc-type x)))\n", all_fold), xaf_st_disc_roundtrip("wave2-expr-type-call-discovered", "(def type (x) (+ x 1))\n(def f (a b c d)\n  (list\n    (type (+ a 1))\n    (type (+ b 1))\n    (type (+ c 1))\n    (type (+ d 1))))\n", vec![true, "auto-mac-", 1, 15, None], 4, 1, "(defmacro auto-mac-1 (p0)"), xaf_st_case("wave2-multiline-generic-hdr-and-params", "(def (swap a\n           b) ((p (pair a b))\n               (q (pair b a))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x)))))\n", "(def (swap a\n           b)\n  ((p (pair a b))\n   (q (pair b a))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x))))\n", all))
}

/// Self-test suite covering N-08 (->> init peeling borrow/uniqueness order and type alias resolution) and N-09 (bar-quoted symbol vs literal distinction).
// !caps: (!io !fs !exec)
pub fn xaf_run_n08_n09_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    xaf_all_pass(xaf_st_case("n08-no-peel-alias-borrow-order", "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n", all), xaf_st_case("n08-no-peel-untyped-mid-mentions-sym", "(def f (v)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(def f (v)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n", all), xaf_st_case("n08-no-peel-imported-alias-borrow-and-consume", "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n(def- f2 ((v U)) -> (vec i64)\n  (let* ((a (consume v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n(def- f2 ((v U)) -> (vec i64)\n  (->> (consume v)\n    (step2 10)\n    (step3 20)))\n", all), xaf_st_case("n08-no-peel-transitive-and-param-uniq-aliases", "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (let* ((a (consume1 v))\n         (b (g a)))\n    (h b)))\n(def- use-u ((v (U i64)))\n  (let* ((a (consume2 v))\n         (b (g a)))\n    (h b)))\n(def- use-let ()\n  (let* (((w B) (vec 1 2 3))\n         (a (consume1 w))\n         (b (g a)))\n    (h b)))\n", "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (->> (consume1 v)\n    g\n    h))\n(def- use-u ((v (U i64)))\n  (->> (consume2 v)\n    g\n    h))\n(def- use-let ()\n  (let (((w B) (vec 1 2 3)))\n    (->> (consume1 w)\n      g\n      h)))\n", all), xaf_st_case("n08-no-peel-module-scoped-uniq-aliases", "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (let* ((a (consume v))\n           (b (g a)))\n      (h b)))\n  (def- f2 ((p Priv))\n    (let* ((a (consume p))\n           (b (g a)))\n      (h b))))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (let* ((a (consume-top v))\n         (b (g a)))\n    (h b)))\n", "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (->> (consume v)\n      g\n      h))\n  (def- f2 ((p Priv))\n    (->> (consume p)\n      g\n      h)))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (->> (consume-top v)\n    g\n    h))\n", all), xaf_st_case("n08-cyclic-alias-safe-and-tparam-shadows-alias", "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n(def (f-gen a) ((x a)) -> a\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n", "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (->> x\n    g1\n    g2\n    g3))\n(def (f-gen a) ((x a)) -> a\n  (->> x\n    g1\n    g2\n    g3))\n", all), xaf_st_unchanged("n09-no-fold-bar-quoted-str-sym-vs-str", "(def f ((c1 bool) (c2 bool))\n  (let ((|\"foo\"| 999))\n    (if c1\n      (if c2\n        42\n        |\"foo\"|)\n      \"foo\")))\n", all), xaf_st_unchanged("n09-no-fold-bar-num-sym-vs-num", "(def f ((c1 bool) (c2 bool))\n  (let ((|123| 999))\n    (if c1\n      (if c2\n        42\n        |123|)\n      123)))\n", all), xaf_st_unchanged("n09-no-fold-quoted-bar-str-and-bar-nil", "(def f (c1 c2)\n  (list\n    (if c1 (if c2 42 '|\"foo\"|) '\"foo\")\n    (if c1 (if c2 42 '|123|) '123)\n    (if c1 (if c2 42 |nil|) nil)))\n", all), xaf_st_unchanged("n09-no-fold-t2-macro-bar-str-vs-str", "(defmacro dup (x) `(list ,x ,x))\n(def f ()\n  (let ((|\"foo\"| 999))\n    (list \"foo\" |\"foo\"|)))\n", all_fold), xaf_st_case("n09-fold-same-str-and-same-bar-sym-literals", "(def f (c1 c2)\n  (list\n    (if c1\n      (if c2\n        42\n        \"foo\")\n      \"foo\")\n    (if c1\n      (if c2\n        42\n        '|x|)\n      'x)\n    (if c1\n      (if c2\n        42\n        |t|)\n      t)))\n", "(def f (c1 c2)\n  (list\n    (if (and c1 c2)\n      42\n      \"foo\")\n    (if (and c1 c2)\n      42\n      'x)\n    (if (and c1 c2)\n      42\n      t)))\n", all), if al_truthy(&(xaf_st_unchanged("n09-nonliteral-bar-x-if-unchanged", "(def f (c1 c2 x)\n  (if c1\n    (if c2\n      42\n      |x|)\n    x))\n", all))) {
        {
            let (ok, its, _tr) = xaf_parse_cst("\"foo\" |\"foo\"| |\"FOO\"| 123 |123| nil |nil| x |x|");
            let a0 = xaf_item_node(nth(0, its));
            let a1 = xaf_item_node(nth(1, its));
            let a2 = xaf_item_node(nth(2, its));
            let a3 = xaf_item_node(nth(3, its));
            let a4 = xaf_item_node(nth(4, its));
            let a5 = xaf_item_node(nth(5, its));
            let a6 = xaf_item_node(nth(6, its));
            let a7 = xaf_item_node(nth(7, its));
            let a8 = xaf_item_node(nth(8, its));
            let chk = if al_truthy(&(ok)) {
                if (!(al_truthy(&(xaf_node_struct_eq(a0, a1))))) {
                    if al_truthy(&(xaf_node_struct_eq(a1, a2))) {
                        if (!(al_truthy(&(xaf_node_struct_eq(a3, a4))))) {
                            (if (!(al_truthy(&(xaf_node_struct_eq(a5, a6))))) { xaf_node_struct_eq(a7, a8) } else { None })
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
            print(concat((if al_truthy(&(chk)) { "  [PASS] " } else { "[FAIL] " }), "n09-struct-eq-atom-kinds"));
            chk
        }
    } else {
        None
    })
}

/// Self-test suite covering Wave-T7 typing & effect enhancements: typed `lambda` with `-> RetType`,
/// typed `bind`/`mv-let`, effect-polymorphic `(def (f a !e) ... !e)`, `(? T)`, `(tuple ...)`, `(future T)`,
/// `(values ...)`, and 3-arg `(fn ... eff)` across flattening, folding, and macro discovery.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave_t7_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    xaf_all_pass(xaf_st_unchanged("t7-typed-lambda-unchanged", "(def make-fn () -> (fn (i64 any) (? i64))\n  (lambda ((x i64) y) -> (? i64)\n    (if (null y) nil (+ x y))))\n", all), xaf_st_case("t7-typed-lambda-letstar-and-header", "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let ((a (+ x 1)))\n      (let ((b (* a 2)))\n        #(b \"ok\")))))\n", "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let* ((a (+ x 1))\n           (b (* a 2)))\n      #(b \"ok\"))))\n", all), xaf_st_case("t7-typed-lambda-shadowing-safe", "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (if a 1 (if b 2 3)))))\n", "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n", all), xaf_st_case("t7-typed-bind-and-mvlet-flatten", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let ((x (+ c 1)))\n        (let ((y (+ x d)))\n          y)))))\n", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let* ((x (+ c 1))\n             (y (+ x d)))\n        y))))\n", all), xaf_st_case("t7-typed-bind-shadowing-safe", "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (if a 1 (if b 2 3)))))\n", "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n", all), xaf_st_case("t7-effect-poly-def-and-3arg-fn", "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let ((x o))\n    (let ((y x))\n      (match y\n        (None None)\n        ((Some v) (Some (funcall f v)))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n", "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let* ((x o)\n         (y x))\n    (match y\n      (None None)\n      ((Some v) (Some (funcall f v))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n", all), xaf_st_unchanged("t7-new-types-no-false-fold", "(defmacro mk-tup (a b) `(tuple ,a ,b))\n(type MaybeInt (? i64))\n(type Triple (tuple i64 str bool))\n(type IntFut (future i64))\n(type AnyFut future)\n(type Cb (fn (i64) str !io))\n(type PureCb (fn () i64 ()))\n(type Ret (values i64 str))\n(def f ((x (? i64))) -> (tuple i64 str)\n  (funcall (lambda ((a (? i64))) -> (tuple i64 str) #(1 \"ok\")) x))\n", all_fold), {
        let s_disc = concat("(def f ()\n", "  (list\n", "    (lambda ((a i64)) -> (tuple i64 str) #(a \"a\"))\n", "    (lambda ((b str)) -> (tuple i64 str) #(1 b))\n", "    (lambda ((c i64) (d str)) -> (tuple i64 str) #(c d))\n", "    (lambda () -> (tuple i64 str) #(0 \"\"))))\n");
        let (ok, out, top) = xaf_discover_sources(vec![cons("t7.aln", s_disc)], dcfg_low);
        if (al_truthy(&(ok)) && top.is_none()) {
            print("  [PASS] t7-typed-lambda-skip-discover");
            true
        } else {
            print(concat("[FAIL] t7-typed-lambda-skip-discover:\n", out));
            None
        }
    }, xaf_st_case("t7-ext-import-new-types-thread", "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (let* ((a (step1 x))\n         (b (step2 a)))\n    (step3 b)))\n", "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (->> x\n    step1\n    step2\n    step3))\n", all), xaf_st_case("t7-typed-lambda-and-bind-thread", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (let* ((p (g1 x))\n               (q (g2 p)))\n          (g3 q)))\n      a\n      b)))\n", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (->> x\n          g1\n          g2\n          g3))\n      a\n      b)))\n", all), xaf_st_unchanged("t7-t2-reject-unquote-in-lambda-ret-type", "(defmacro m-splice (k) `(lambda (x) -> (tuple ,@k) (+ x ,k)))\n(def f () (lambda (x) -> (tuple ,@k) (+ x 10)))\n", all_fold), xaf_st_unchanged("w8-fmt1-lambda-ret-mod-local-struct-no-fold", "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> Box (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p Box) (q Box)) -> Box\n    (funcall (lambda (x) -> Box (if (> x 0) p q)) 1)))\n", all_fold), xaf_st_unchanged("w8-fmt1-lambda-ret-compound-mod-local-no-fold", "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> (? (list Box)) (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p (? (list Box))) (q (? (list Box)))) -> (? (list Box))\n    (funcall (lambda (x) -> (? (list Box)) (if (> x 0) p q)) 1)))\n", all_fold), xaf_st_unchanged("w8-fmt2-type-alias-mod-local-no-fold", "(module m\n  (export run)\n  (type MyTy str)\n  (defmacro mk (b)\n    `(lambda ((x MyTy)) (if (null x) ,b x)))\n  (def (run MyTy) ((p MyTy) (q MyTy)) -> MyTy\n    (funcall (lambda ((x MyTy)) (if (null x) q x)) p)))\n", all_fold), xaf_st_unchanged("w8-fmt2-generic-type-alias-mod-local-no-fold", "(module m\n  (export run)\n  (type (MyBox a) (list a))\n  (defmacro mk (b)\n    `(lambda ((x (MyBox i64))) (if (null x) ,b x)))\n  (def (run MyBox) ((p (MyBox i64)) (q (MyBox i64))) -> (MyBox i64)\n    (funcall (lambda ((x (MyBox i64))) (if (null x) q x)) p)))\n", all_fold), xaf_st_unchanged("ffi-extern-c-export-c-cap-preserve", "(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n(def my-norm ((x f64) (y f64)) -> f64 !ffi\n  (c-hypot x y))\n(def pure-add ((a i64) (b i64)) -> i64\n  (+ a b))\n(export-c \"exact_add\" pure-add ((a i64) (b i64)) -> i64)\n", all_fold), xaf_st_unchanged("ffi-v2-c-fn-ffi-callback-preserve", "(extern-c c-apply \"c_apply\" ((f (c-fn ((a i64) (b i64)) -> i64)) (x i64)) -> i64)\n(def add2 ((a i64) (b i64)) -> i64\n  (+ a b))\n(def run ((x i64)) -> i64 !ffi\n  (let* ((cb (ffi-callback add2 ((a i64) (b i64)) -> i64))\n         (r (c-apply cb x)))\n    (c-apply (ffi-callback add2 ((a i64) (b i64)) -> i64) r)))\n", all_fold))
}

/// Pad a fixture by joining identical lines without hand-unrolling the concatenation.
// local
fn xaf_st_repeat(n: i64, line: String, acc: XafStrList) -> String {
    if (n <= 0) {
        bytes_concat(acc)
    } else {
        xaf_st_repeat(al_wrap((n - 1)), line, cons(line, acc))
    }
}

/// Keep byte-exact fixture prefixes shared without using the formatter to build expected output.
// local
// !caps: !io
fn xaf_st_case_with_prefix(name: String, prefix: String, src: String, expected: String, flags: Vec<Val>) -> bool {
    xaf_st_case(name, concat(prefix, src), concat(prefix, expected), flags)
}

/// Both discovery modes must leave repeated type syntax out of their candidate sets.
// local
// !caps: !io
fn xaf_st_no_type_candidates(name: String, path: String, src: String, low: Vec<Val>, ho: Vec<Val>) -> bool {
    let inputs = vec![cons(path, src)];
    let (ok1, out1, top1) = xaf_discover_sources(inputs, low);
    let (ok2, out2, top2) = xaf_discover_sources(inputs, ho);
    if (al_truthy(&(ok1)) && top1.is_none() && al_truthy(&(ok2)) && top2.is_none()) {
        print(concat("  [PASS] ", name));
        true
    } else {
        print(concat("[FAIL] ", name, ":\n", out1, "\n", out2));
        None
    }
}

/// Render a controlled three-step pipeline fixture independent of the formatter under test.
/// Rows are (header input first-binding second-binding keep-first); `keep-first` is true for unpeeled inputs.
// macro
pub fn xaf_st_thread_typing(name: Val, flags: Val, prelude: Val, defs: Val) -> Val {
    let steps = "(def step1 (x) x)\n(def step2 (x) x)\n(def step3 (x) x)\n";
    let build = (|self_, rows, src, expected| {
        if rows.is_none() {
            vec![src, expected]
        } else {
            let row = head(rows);
            let header = head(row);
            let input = head(tail(row));
            let binders = tail(tail(row));
            let b1 = head(binders);
            let b2 = head(tail(binders));
            let keep_first = head(tail(tail(binders)));
            let before = concat(header, "\n  (let* ((", b1, " (step1 ", input, ")) (", b2, " (step2 ", b1, "))) (step3 ", b2, ")))\n");
            let after = concat(header, "\n  (->> ", if al_truthy(&(keep_first)) {
                concat("(step1 ", input, ")")
            } else {
                concat(input, "\n    step1")
            }, "\n    step2\n    step3))\n");
            self_(self_, tail(rows), concat(src, before), concat(expected, after))
        }
    });
    let parts = build(build, defs, "", "");
    vec![sym("xaf-st-case-with-prefix"), name, vec![sym("cat"), prelude, steps], head(parts), head(tail(parts)), flags]
}

/// Self-test suite covering Wave-T9A typing features: closed unions `(or ...)`, typed actors `(pid M)`,
/// and typed `&rest` parameters across idempotent formatting, folding, discovery, and Tier-2 safety.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave_t9a_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let fold_disc = vec![None, None, None, None, true, true];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    let dcfg_ho = vec![true, "auto-mac-", 1, 15, true];
    xaf_all_pass(xaf_st_cmt_ok("t9a-idempotent-unions-pids-rest", concat(";; Leading doc for union type\n", "(type IntOrStr (or i64 str))\n", "(type NestedUnion (or i64 ; int arm\n", "                      (or str bool) ; nested arm\n", "                      (pid (or i64 str))))\n", "(type ComplexU (list (map str (? (fn ((pid (or i64 str))) (or bool str))))))\n", "(def tell ((p (pid i64)) (n i64)) -> bool !actors\n", "  (pidp p))\n", "(def sum-all\n", "  ((a i64) ; first param\n", "   ;; rest marker\n", "   &rest ; eol on rest\n", "   (xs (list (or i64 (or str bool))))) ; eol on rest param\n", "  ;; lead before arrow\n", "  -> (or i64\n", "         (or str (pid (or i64 bool))))\n", "  (let ((x a))\n", "    (let ((y (len xs)))\n", "      (or x (or y 0)))))\n", "(def- priv-rest ((x (or i64 str)) &rest (xs (list (pid (or i64 str))))) -> (pid (or i64 str))\n", "  (car xs))\n", "(defun old-rest ((a i64) &rest (xs (list i64))) -> i64\n", "  (let ((s a)) (let ((n (len xs))) (+ s n))))\n", "(defun-local old-local ((p (pid (or i64 str))) &rest (rs (list (or i64 str)))) -> (or i64 str)\n", "  (funcall (lambda ((k (or i64 (or str bool))) &rest (ys (list i64))) -> (or i64 str)\n", "             (or k (or (car ys) 0)))\n", "    (car rs)))\n", "(defmacro with-rest (a &rest body)\n", "  `(let ((x# ,a)) ,@body))\n"), all), xaf_st_case("t9a-or-type-preserved-vs-value-flattened", concat("(type NestedU (or i64 (or str bool)))\n", "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n", "(data Msg (Ping (v (or i64 (or str bool)))))\n", "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "  (let (((y (or i64 (or str bool))) (or x (or 1 2))))\n", "    (par-let (((z (or i64 (or str bool))) (or y (or 3 4))))\n", "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool))))) (values z (self))\n", "        (funcall\n", "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "            (or k (or w (car rs))))\n", "          w)))))\n"), concat("(type NestedU (or i64 (or str bool)))\n", "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n", "(data Msg (Ping (v (or i64 (or str bool)))))\n", "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "  (let (((y (or i64 (or str bool))) (or x 1 2)))\n", "    (par-let (((z (or i64 (or str bool))) (or y 3 4)))\n", "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n", "        (values z (self))\n", "        (funcall\n", "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "            (or k w (car rs)))\n", "          w)))))\n"), all), xaf_st_case_with_prefix("t9a-no-false-fold-macros", concat("(defmacro wrap-or (x) `(or ,x str bool))\n", "(defmacro wrap-pid (m) `(pid (or ,m str)))\n", "(defmacro wrap-list (ty) `(list (or ,ty str)))\n", "(type U1 (or i64 str bool))\n", "(type P1 (pid (or i64 str)))\n", "(type L1 (list (or i64 str)))\n", "(def f ((x (or i64 str bool)) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 str bool)\n", "  (let (((y (or i64 str bool)) x))\n", "    (bind ((z (or i64 str bool)) (q (pid (or i64 str)))) (values y p)\n", "      (funcall\n", "        (lambda ((k (or i64 str bool)) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n"), "          (or k str bool))\n        z))))\n", "          (wrap-or k))\n        z))))\n", all_fold), xaf_st_unchanged("t9a-no-false-fold-discovered", concat("(defmacro wrap-or (x) `(or ,x (or str bool)))\n", "(defmacro wrap-pid (m) `(pid (or ,m str)))\n", "(defmacro wrap-list (ty) `(list (or ,ty str)))\n", "(type U1 (or i64 (or str bool)))\n", "(type P1 (pid (or i64 str)))\n", "(def f ((x (or i64 (or str bool))) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 (or str bool))\n", "  (let (((y (or i64 (or str bool))) x))\n", "    (bind ((z (or i64 (or str bool))) (q (pid (or i64 str)))) (values y p)\n", "      (funcall\n", "        (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n", "          q)\n", "        z))))\n"), fold_disc), {
        let s_disc = concat("(type U1 (or i64 (or str (pid (or bool i64)))))\n", "(type U2 (or i64 (or str (pid (or bool i64)))))\n", "(type U3 (or i64 (or str (pid (or bool i64)))))\n", "(type U4 (or i64 (or str (pid (or bool i64)))))\n", "(def f1 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def f2 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def f3 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def f4 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def g (p)\n", "  (list\n", "    (lambda ((a (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) a)\n", "    (lambda ((b (or i64 (or str (pid bool)))) &rest (ys (list (or i64 str)))) -> (or i64 (pid str)) b)\n", "    (lambda ((c (or i64 (or str (pid bool)))) &rest (zs (list (or i64 str)))) -> (or i64 (pid str)) c)\n", "    (lambda ((d (or i64 (or str (pid bool)))) &rest (ws (list (or i64 str)))) -> (or i64 (pid str)) d)\n", "    (let (((a (or i64 (or str (pid bool)))) 1)) a)\n", "    (let (((b (or i64 (or str (pid bool)))) 2)) b)\n", "    (let (((c (or i64 (or str (pid bool)))) 3)) c)\n", "    (let (((d (or i64 (or str (pid bool)))) 4)) d)\n", "    (par-let (((x (or i64 str)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (par-let (((x (or i64 bool)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (par-let (((x (or i64 f64)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (par-let (((x (or i64 sym)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (bind ((a (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 1 p) a)\n", "    (bind ((b (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 2 p) b)\n", "    (bind ((c (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 3 p) c)\n", "    (bind ((d (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 4 p) d)))\n");
        xaf_st_no_type_candidates("t9a-no-false-discover-macros-and-ho", "t9a.aln", s_disc, dcfg_low, dcfg_ho)
    }, xaf_st_unchanged("t9a-t2-reject-unquoted-and-modlocal-types", concat("(module m\n", "  (export run)\n", "  (type MyTy str)\n", "  (defmacro m-unq-param (ty v) `(lambda ((x (or i64 ,ty))) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-unq-let (ty v) `(let (((x (or i64 ,ty)) ,v)) (+ (+ x 1) 2)))\n", "  (defmacro m-unq-rest (ty v) `(lambda ((a i64) &rest (xs (list ,ty))) (+ (+ a (len xs)) (+ ,v 2))))\n", "  (defmacro m-unq-ret-or (ty v) `(lambda (x) -> (or i64 ,ty) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-unq-ret-pid (ty v) `(lambda (x) -> (pid ,ty) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-mod-or (v) `(lambda ((x (or MyTy i64))) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-mod-pid (v) `(lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ ,v 2))))\n", "  (defmacro m-mod-rest (v) `(lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ ,v 2))))\n", "  (def (run MyTy) ((p MyTy)) -> i64\n", "    (list\n", "      (lambda ((x (or i64 MyTy))) (+ (+ x 1) (+ 9 2)))\n", "      (let (((x (or i64 MyTy)) 10)) (+ (+ x 1) 2))\n", "      (lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ 9 2)))\n", "      (lambda (x) -> (or i64 MyTy) (+ (+ x 1) (+ 9 2)))\n", "      (lambda (x) -> (pid MyTy) (+ (+ x 1) (+ 9 2)))\n", "      (lambda ((x (or MyTy i64))) (+ (+ x 1) (+ 9 2)))\n", "      (lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ 9 2))))))\n"), all_fold), xaf_st_unchanged("t9a-t2-reject-invalid-rest-positions", concat("(defmacro m-bind-rest (v) `(bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ ,v 2))))\n", "(defmacro m-bad-rest-pos (v) `(lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ ,v 2))))\n", "(defmacro m-dangling-rest (v) `(lambda ((a i64) &rest) (+ (+ a 1) (+ ,v 2))))\n", "(defmacro m-unq-match-rest (r v) `(lambda ((a i64) ,r) (+ (+ a 1) (+ ,v 2))))\n", "(def f ()\n", "  (list\n", "    (bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ 9 2)))\n", "    (lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ 9 2)))\n", "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 9 2)))\n", "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 8 2)))))\n"), all_fold), xaf_st_case("t9a-t2-allow-valid-static-union-pid-rest", concat("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n", "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n", "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n", "(def f (or pid q)\n", "  (list\n", "    (lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ 9 2)))\n", "    (lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p q))\n", "    (lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ 9 2)))))\n"), concat("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n", "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n", "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n", "(def f (or pid q)\n", "  (list (mk-or 9) (mk-pid q) (mk-rest 9)))\n"), all_fold), xaf_st_thread_typing("t9a-ext-import-union-pid-rest-thread", all, "(import ext)\n(type (OrStr a) (or a str))\n", ("(def f-or ((x (or i64 str))) -> (or i64 str)")("x", "a", "b", None), ("(def f-or-ext ((x (or ExtU str))) -> (or ExtU str)")("x", "a", "b", true), ("(def f-or-alias-ext ((x (OrStr ExtU))) -> (OrStr ExtU)")("x", "a", "b", true), ("(def f-or-uniq ((x (or (!vec i64) str))) -> (or (!vec i64) str)")("x", "a", "b", true), ("(def f-pid ((p (pid i64))) -> (pid i64)")("p", "a", "b", None), ("(def f-rest ((a i64) &rest (xs (list i64))) -> (list i64)")("xs", "p", "q", None)), xaf_st_unchanged("t9a-typed-rest-shadowing-safe", concat("(def f-t ((a i64) &rest (t (list i64))) -> i64\n", "  (if (= a 1) 10 (if (= a 2) 20 (len t))))\n", "(def f-or ((a i64) &rest (or (list i64))) -> i64\n", "  (or a (or 1 2)))\n", "(def f-lam (a b)\n", "  (lambda ((x i64) &rest (t (list i64))) -> i64\n", "    (if a 1 (if b 2 (len t)))))\n"), all))
}

/// Self-test suite covering Wave-T9B typing features: effect-parameterized `struct`/`data`/`type`
/// headers and their `!io` applications, plus length-indexed vectors `(vec T N)` and
/// `(f64-vec N)`..`(u8-vec N)`, across idempotent formatting, folding, discovery, and Tier-2 safety.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave_t9b_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let fold_disc = vec![None, None, None, None, true, true];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    let dcfg_ho = vec![true, "auto-mac-", 1, 15, true];
    xaf_all_pass(xaf_st_cmt_ok("t9b-idempotent-effect-params-sized-vecs", concat(";; Effect-parameterized router and its length-indexed buffers.\n", "(struct (Router !e) (id i64)) ; eol on struct\n", "(struct (Route v w !e) ; eol on generic header\n", "  (k v)\n", "  (val w))\n", "(data (Res a !e) (Ok (v a)) (Err (m str)))\n", "(type (RouteOf a !e) (Route a i64 !e))\n", "(type RouterIo (Router !io))\n", "(type Cells (f64-vec 4)) ; four doubles\n", ";; grid of pairs\n", "(type Grid (vec (vec i64 2) 3))\n", "(type Mask (u8-vec 8))\n", "(type Counts (i64-vec 5))\n", "(type Mixf (f32-vec 6))\n", "(type Idx (i32-vec 7))\n", "(struct Board\n", "  ;; lead on field\n", "  (cells (f64-vec 4))\n", "  (tags (vec str 3))) ; eol on last field\n", "(def t9b-sum\n", "  ((b Board) ; the board\n", "   (r (Router !io))\n", "   &rest ; eol on rest\n", "   (cs (list (f64-vec 4)))) ; eol on rest param\n", "  ;; lead before arrow\n", "  -> (vec str 3)\n", "  (let (((xs (vec str 3)) (Board-tags b)))\n", "    xs))\n", "(defmacro with-cells (b &rest body)\n", "  `(let (((cs (f64-vec 4)) (Board-cells ,b))) ,@body))\n"), all), xaf_st_case("t9b-sized-vec-types-preserved-vs-values-flattened", concat("(struct (Router !e) (id i64))\n", "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n", "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n", "  (let (((cs (f64-vec 4)) (Board-cells b)))\n", "    (let (((n (i64-vec 5)) (make-counts cs)))\n", "      (or (len n) (or (len g) 0)))))\n"), concat("(struct (Router !e) (id i64))\n", "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n", "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n", "  (let* (((cs (f64-vec 4)) (Board-cells b))\n", "         ((n (i64-vec 5)) (make-counts cs)))\n", "    (or (len n) (len g) 0)))\n"), all), xaf_st_case("t9b-no-false-fold-macros", concat("(defmacro wrap-cells (x) `(vec ,x 3))\n", "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n", "(type Cells (f64-vec 4))\n", "(type Tags (vec str 3))\n", "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n", "  (let (((a (f64-vec 4)) cs))\n", "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n", "      (funcall\n", "        (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n", "        b))))\n"), concat("(defmacro wrap-cells (x) `(vec ,x 3))\n", "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n", "(type Cells (f64-vec 4))\n", "(type Tags (vec str 3))\n", "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n", "  (let (((a (f64-vec 4)) cs))\n", "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n", "      (funcall (mk-sized 9) b))))\n"), all_fold), xaf_st_unchanged("t9b-no-false-fold-discovered", concat("(defmacro wrap-cells (x) `(vec ,x 3))\n", "(defmacro wrap-f64 (n) `(f64-vec ,n))\n", "(defmacro wrap-eff (e) `(Router ,e))\n", "(struct (Router !e) (id i64))\n", "(type Cells (f64-vec 4))\n", "(type Tags (vec str 3))\n", "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n", "  (let (((a (f64-vec 4)) cs))\n", "    (+ (len a) (len ts))))\n"), fold_disc), {
        let s_disc = concat("(struct (Router !e) (id i64))\n", "(type (RouteOf a !e) (Route a i64 !e))\n", "(type U1 (vec (f64-vec 4) 3))\n", "(type U2 (vec (f64-vec 4) 3))\n", "(type U3 (vec (f64-vec 4) 3))\n", "(type U4 (vec (f64-vec 4) 3))\n", "(def f1 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def f2 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def f3 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def f4 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def g (p)\n", "  (list\n", "    (lambda ((a (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at a 0))\n", "    (lambda ((b (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at b 0))\n", "    (lambda ((c (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at c 0))\n", "    (lambda ((d (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at d 0))))\n");
        xaf_st_no_type_candidates("t9b-no-false-discover-macros-and-ho", "t9b.aln", s_disc, dcfg_low, dcfg_ho)
    }, xaf_st_case_with_prefix("t9b-t2-allow-valid-static-sized-vec-effect-arg", concat("(struct (Router !e) (id i64))\n", "(struct Board (cells (f64-vec 4)))\n", "(defmacro mk-cells (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n", "(defmacro mk-tags (v) `(lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts ,v)))\n", "(defmacro mk-grid (v) `(lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ ,v 2))))\n", "(defmacro mk-let (v) `(let (((cs (f64-vec 4)) (Board-cells ,v))) (len cs)))\n", "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n", "(defmacro mk-eff (v) `(lambda ((r (Router !io))) -> (Router !io) (if ,v r r)))\n", "(defmacro mk-evar (v) `(lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ ,v 2))))\n", "(def f (b q)\n"), concat("  (list\n", "    (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n", "    (lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts q))\n", "    (lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ 9 2)))\n", "    (let (((cs (f64-vec 4)) (Board-cells b))) (len cs))\n", "    (lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ 9 2)))\n", "    (lambda ((r (Router !io))) -> (Router !io) (if q r r))\n", "    (lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ 9 2)))))\n"), concat("  (list (mk-cells 9)\n", "    (mk-tags q)\n", "    (mk-grid 9)\n", "    (mk-let b)\n", "    (mk-rest 9)\n", "    (mk-eff q)\n", "    (mk-evar 9)))\n"), all_fold), xaf_st_unchanged("t9b-t2-reject-unquoted-length-and-modlocal", concat("(module m\n", "  (export run)\n", "  (type MyTy str)\n", "  (defmacro m-unq-len (n v) `(lambda ((xs (vec i64 ,n))) (+ (+ (len xs) 1) (+ ,v 2))))\n", "  (defmacro m-unq-elem (ty v) `(lambda ((xs (vec ,ty 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n", "  (defmacro m-mod-vec (v) `(lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n", "  (defmacro m-mod-cells (v) `(let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ ,v 2))))\n", "  (def (run MyTy) ((p MyTy)) -> i64\n", "    (list\n", "      (lambda ((xs (vec i64 3))) (+ (+ (len xs) 1) (+ 9 2)))\n", "      (lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ 9 2)))\n", "      (let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ 9 2))))))\n"), all_fold), xaf_st_thread_typing("t9b-effect-var-arg-not-unique-thread", all, concat("(struct (Router !e) (id i64))\n", "(type (RouteOf a !e) (Route a i64 !e))\n", "(struct (Route v w !e) (k v) (val w))\n"), ("(def f-cells ((c (f64-vec 4))) -> (f64-vec 4)")("c", "a", "b", None), ("(def f-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3)")("g", "a", "b", None), ("(def f-router ((r (Router !io))) -> (Router !io)")("r", "a", "b", None), ("(def f-alias ((r (RouteOf str !io))) -> (RouteOf str !io)")("r", "a", "b", None), ("(def f-uniq ((v (!vec i64))) -> (!vec i64)")("v", "a", "b", true)))
}

/// Wave T9C self-tests: `trait`/`impl` declarations and constrained generic headers stay byte-exact,
/// lay out one member per line when rebuilt, and are never folded or discovered as macro call sites.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave_t9c_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let fold_disc = vec![None, None, None, None, true, true];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    let dcfg_ho = vec![true, "auto-mac-", 1, 15, true];
    let s_canon = concat(";; Total ordering over one type.\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", ";; Machine integers order by value.\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (cond\n", "      ((fx< x y) -1)\n", "      ((fx> x y) 1)\n", "      (t 0)))\n", "  (def- eqv ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", ";; Pick the larger of two ordered values, tagging the comparison.\n", "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n", "  (if (fx> (cmp x y) 0) x y))\n", "\n", ";; Equality over one constrained type variable.\n", "(def (same (a Eq)) ((x a) (y a)) -> bool\n", "  (eqv x y))\n");
    let s_messy_impl = concat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", "(impl (Ord i64)\n", "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n", "    (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n");
    let s_messy_impl_out = concat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (cond\n", "      ((fx< x y) -1)\n", "      ((fx> x y) 1)\n", "      (t 0)))\n", "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n");
    let s_trait_impl_macros = concat("(defmacro cmp-sig (r)\n", "  `(cmp ((x a) (y a)) -> ,r))\n", "(defmacro ord-of (k)\n", "  `(Ord (map ,k i64)))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(impl (Ord (map str i64))\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(def mirror (f)\n", "  (list (f (cmp ((x a) (y a)) -> i64)) (f (Ord (map str i64)))))\n");
    let s_trait_impl_macros_out = concat("(defmacro cmp-sig (r)\n", "  `(cmp ((x a) (y a)) -> ,r))\n", "(defmacro ord-of (k)\n", "  `(Ord (map ,k i64)))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(impl (Ord (map str i64))\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(def mirror (f)\n", "  (list (f (cmp-sig i64)) (f (ord-of str))))\n");
    let s_disc_trait = concat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(trait (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(impl (Ord i64)\n", "  (def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n", "  (def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n");
    let s_disc_def = concat("(def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n", "(def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n");
    xaf_all_pass(xaf_st_unchanged("t9c-trait-impl-constrained-headers-stable", s_canon, all), xaf_st_unchanged("t9c-trait-impl-constrained-headers-stable-fold", s_canon, all_fold), xaf_st_case("t9c-impl-members-reindent-one-per-line", s_messy_impl, s_messy_impl_out, all), xaf_st_case("t9c-trait-member-never-collapsed-inline", "(trait (Sh a) (def shw ((x a)) -> str (let ((p (pre x))) (let ((q (post p))) (str q)))))\n", concat("(trait (Sh a)\n", "  (def shw ((x a)) -> str\n", "    (->> x\n", "      pre\n", "      post\n", "      str)))\n"), all), xaf_st_case("t9c-long-trait-impl-header-stays-on-head-line", concat("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n", "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0))))\n", "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n", "    (def cmp ((x a) (y b)) -> i64 (let ((p (pre x))) (let ((q (post p))) (fin q)))))\n"), concat("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (cond\n", "      ((fx< x y) -1)\n", "      ((fx> x y) 1)\n", "      (t 0))))\n", "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n", "  (def cmp ((x a) (y b)) -> i64\n", "    (->> x\n", "      pre\n", "      post\n", "      fin)))\n"), all), xaf_st_case("t9c-constrained-header-kept-on-def-line", concat("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n", "  (let ((c (cmp x y)))\n", "    (let ((d (sign c)))\n", "      (if (fx> d 0) x y))))\n", "(def (same (a Eq)) ((x a) (y a)) -> bool\n", "  (let ((u (norm x)))\n", "    (let ((v (norm y)))\n", "      (eqv u v))))\n"), concat("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n", "  (let* ((c (cmp x y))\n", "         (d (sign c)))\n", "    (if (fx> d 0) x y)))\n", "(def (same (a Eq)) ((x a) (y a)) -> bool\n", "  (let* ((u (norm x))\n", "         (v (norm y)))\n", "    (eqv u v)))\n"), all), {
        let (okf1, chgf1, outf1) = xaf_format_source(s_messy_impl, all);
        let (okf2, chgf2, outf2) = xaf_format_source(outf1, all);
        let (okf3, chgf3, outf3) = xaf_format_source(outf2, all);
        if (al_truthy(&(okf1)) &&
            al_truthy(&(okf2)) &&
            al_truthy(&(okf3)) &&
            (!(outf1 == s_messy_impl)) &&
            (outf2 == outf1) &&
            (outf3 == outf1)) {
            print("  [PASS] t9c-format-twice-equals-once");
            true
        } else {
            print(concat("[FAIL] t9c-format-twice-equals-once:\n", outf1, "\n--\n", outf2));
            None
        }
    }, xaf_st_case("t9c-no-false-fold-macros-trait-impl", s_trait_impl_macros, s_trait_impl_macros_out, all_fold), xaf_st_case("t9c-no-false-fold-discovered-trait-impl", s_trait_impl_macros, s_trait_impl_macros_out, fold_disc), xaf_st_unchanged("t9c-no-fold-whole-trait-impl-form", concat("(defmacro mk-impl (b)\n", "  `(impl (Ord i64)\n", "     (def cmp ((x i64) (y i64)) -> i64 ,b)))\n", "(defmacro mk-trait (nm)\n", "  `(trait (,nm a)\n", "     (cmp ((x a) (y a)) -> i64)\n", "     (eqv ((x a) (y a)) -> bool)))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n"), all_fold), xaf_st_case("t9c-tier2-still-folds-impl-member-body", concat("(defmacro inc1 (x)\n", "  `(+ (* ,x 2) 1))\n", "(def top-use ((n i64)) -> i64\n", "  (+ (* n 2) 1))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (+ (* x 2) 1)))\n"), concat("(defmacro inc1 (x)\n", "  `(+ (* ,x 2) 1))\n", "(def top-use ((n i64)) -> i64\n", "  (inc1 n))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (inc1 x)))\n"), all_fold), {
        let (okd1, outd1, topd1) = xaf_discover_sources(vec![cons("t9c-trait.aln", s_disc_trait)], dcfg_low);
        let (okd2, outd2, topd2) = xaf_discover_sources(vec![cons("t9c-trait.aln", s_disc_trait)], dcfg_ho);
        let (okd3, outd3, topd3) = xaf_discover_sources(vec![cons("t9c-def.aln", s_disc_def)], dcfg_low);
        if (al_truthy(&(okd1)) &&
            topd1.is_none() &&
            al_truthy(&(okd2)) &&
            topd2.is_none() &&
            al_truthy(&(okd3)) &&
            (xaf_list_len(topd3) == 1)) {
            print("  [PASS] t9c-no-false-discover-macros-and-ho");
            true
        } else {
            print(concat("[FAIL] t9c-no-false-discover-macros-and-ho:\n", outd1, "\n", outd2, "\n", outd3));
            None
        }
    }, xaf_st_thread_typing("t9c-constrained-tparam-is-not-unique", all, "(import other/mod)\n", ("(def (f-plain a) ((c a)) -> a")("c", "p", "q", None), ("(def (f-constrained (a Ord Eq) !e) ((c a)) -> a !e")("c", "p", "q", None)), xaf_st_case("t9c-no-fold-t1-shadowed-by-trait-method", concat("(import macros)\n", "(trait (Guard a) (when ((x a)) -> a))\n", "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (if (fx> 1 0) (when x) nil))\n", "(def (other (a Guard)) ((x a)) -> a\n", "  (let ((v (lookup x)))\n", "    (if v (+ v 1) 0)))\n"), concat("(import macros)\n", "(trait (Guard a) (when ((x a)) -> a))\n", "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (if (fx> 1 0) (when x) nil))\n", "(def (other (a Guard)) ((x a)) -> a\n", "  (if-let (v (lookup x))\n", "    (+ v 1)\n", "    0))\n"), all_fold), xaf_st_case("t9c-fold-t1-when-no-trait-shadow", concat("(import macros)\n", "(trait (Guard a) (grd ((x a)) -> a))\n", "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (if (fx> 1 0) (grd x) nil))\n"), concat("(import macros)\n", "(trait (Guard a) (grd ((x a)) -> a))\n", "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (when (fx> 1 0) (grd x)))\n"), all_fold), xaf_st_case_with_prefix("t9c-no-fold-t2-macro-shadowed-by-impl-method", concat("(defmacro cmp (x y)\n", "  `(+ (* ,x 2) ,y))\n", "(defmacro inc1 (x)\n", "  `(+ (* ,x 3) 1))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(def (use-it (a Ord)) ((x i64) (y i64)) -> i64\n"), "  (list (+ (* x 2) y) (+ (* y 3) 1)))\n", "  (list (+ (* x 2) y) (inc1 y)))\n", all_fold), xaf_st_unchanged("t9c-no-fold-t2-shadowed-by-module-trait-method", concat("(defmacro cmp (x y)\n", "  `(+ (* ,x 2) ,y))\n", "(module m\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64))\n", "  (def use-m ((x i64) (y i64)) -> i64\n", "    (+ (* x 2) y)))\n", "(def use-top ((x i64) (y i64)) -> i64\n", "  (+ (* x 2) y))\n"), all_fold), xaf_st_case("t9c-lexically-bound-trait-impl-names-still-formatted", concat("(def uses-trait-var () -> i64\n", "  (let ((trait (lambda (x y) (fx+ x y)))\n", "        (impl (lambda (x y) (fx* x y))))\n", "    (let ((a (trait 1 (if (fx> 2 1) 3 (if (fx> 1 0) 4 5)))))\n", "      (impl a 2))))\n"), concat("(def uses-trait-var () -> i64\n", "  (let* ((trait (lambda (x y) (fx+ x y)))\n", "         (impl (lambda (x y) (fx* x y)))\n", "         (a\n", "           (trait 1\n", "             (cond\n", "               ((fx> 2 1) 3)\n", "               ((fx> 1 0) 4)\n", "               (t 5)))))\n", "    (impl a 2)))\n"), all), xaf_st_case("t9c-impl-member-spellings-and-rest-params", concat("(impl (Ex i64)\n", "  (def m1 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (def- m2 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (defun m3 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (defun-local m4 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (def m5 args (let ((p (f1 args))) (let ((q (f2 p))) (f3 q)))))\n"), concat("(impl (Ex i64)\n", "  (def m1 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (def- m2 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (defun m3 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (defun-local m4 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (def m5 args\n", "    (->> args\n", "      f1\n", "      f2\n", "      f3)))\n"), all), xaf_st_case("t9c-impl-member-effect-var-not-unique", concat("(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(impl (Ord i64)\n", "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n", "    (let* ((p (step1 r)) (q (step2 p))) (step3 q))))\n"), concat("(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(impl (Ord i64)\n", "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n", "    (->> r\n", "      step1\n", "      step2\n", "      step3)))\n"), all), xaf_st_unchanged("w10-def-nil-params-preserves-return-type-and-contracts", concat("(defmacro my-vec (a) `(or ,a (vec ,a 4)))\n", "(def f nil -> (or i64 (vec i64 4))\n", "  (ensures (if (> result 0) t (if (= result 0) t nil)))\n", "  (vec 1 2 3 4))\n", "(def g () -> (fn () (or i64 (vec i64 4)))\n", "  (lambda nil -> (or i64 (vec i64 4))\n", "    (vec 1 2 3 4)))\n"), all_fold), xaf_st_case_with_prefix("w10-def-nil-params-still-formats-body", "(def f nil -> (or i64 (or str bool))\n  (requires (and (> 1 0) (and (> 2 0) t)))\n", "  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all), {
        let (_ok, items, _tr) = xaf_parse_cst("(a b . c)");
        let dot_nd = xaf_disc_strip_spans(xaf_item_node(head(items)));
        let emitted = xaf_emit_node("", dot_nd, 0);
        let ok = (emitted == "(a b . c)");
        if al_truthy(&(ok)) {
            print("  [PASS] w10-emit-synthetic-dot-node");
            true
        } else {
            print(concat("[FAIL] w10-emit-synthetic-dot-node: got=", emitted));
            None
        }
    }, xaf_st_thread_typing("w10-stream-prescan-def-evar-parity", all, xaf_st_repeat(60, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", None), ("(def (run-e !e) ((r (fn () i64 !e))) -> i64 !e")("r", "p", "q", None)))
}

/// Wave T11 self-tests: `int`/`num` types, `:super` supertraits, default `def` trait methods,
/// and parameterized `impl` headers stay clean, idempotent, and free of false folding or discovery.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave_t11_self_tests() -> Val {
    xaf_all_pass(xaf_st_t11_types(), xaf_st_t11_supertraits(), xaf_st_t11_param_impls(), xaf_st_t11_headers(), xaf_st_t11_idempotence(), xaf_st_t11_impl_members())
}

/// Wave T11 part 1: `int` and `num` in every type position stay byte-identical, call positions still format
/// and thread, and neither macro folding nor type discovery fires on repeated type syntax.
// !caps: (!io !fs !exec)
pub fn xaf_st_t11_types() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    let dcfg_ho = vec![true, "auto-mac-", 1, 15, true];
    let s_int_num_types = concat("(type BigInt int)\n", "(type Qty num)\n", "(type OptInt (? int))\n", "(type IntOrStr (or int str))\n", "(type NumFn (fn (int) num))\n", "(type IntNumTup (tuple int num))\n", "(type IntNumVals (values int num))\n", "(type Containers (pair (list int) (pair (vec num) (pair (map str int) (pvec int)))))\n", "(struct Ledger (id int) (bal num) (tags (map str int)))\n", "(struct Counter (val num))\n", "(data Measure\n", "  (Exact (n int))\n", "  (Approx (v num))\n", "  (Batch (xs (vec num)) (ys (pvec int))))\n", "(def f1 ((a int) (b num) (c (? int)) (d (or int str))) -> (values int num)\n", "  (let* (((x int) a)\n", "         ((y num) b))\n", "    (values x y)))\n", "(def- f2 ((xs (list int)) (vs (vec num)) (m (map str int)) (p (pvec int)) (g (fn (int) num))) -> (tuple int num)\n", "  (bind ((k int) (v num)) (f1 (car xs) (at vs 0) nil (car xs))\n", "    (mv-let ((u int) (w num)) (values k (funcall g k))\n", "      (list u w (len m) (len p)))))\n", "(defun f3 ((x int) &rest (rs (list int))) -> (or int str)\n", "  (let (((n int) (len rs)))\n", "    (+ x n)))\n", "(defun-local f4 ((f (fn (int) num))) -> (fn (int) num)\n", "  (lambda ((z int)) -> num\n", "    (funcall f z)))\n", "(def f5 () -> (fn () int)\n", "  (lambda nil -> int 0))\n");
    xaf_all_pass(xaf_st_unchanged("t11-int-num-all-type-positions-unchanged", s_int_num_types, all), xaf_st_case("t11-int-call-position-still-formatted-and-threaded", concat("(import other/mod)\n", "(def to-int-chain ((x num)) -> int\n", "  (let ((a (str x)))\n", "    (let ((b (int a)))\n", "      (str b))))\n", "(def parse-pair ((s str) (n int)) -> (values int num)\n", "  (let (((v int) (int s)))\n", "    (let (((w num) (+ v n)))\n", "      (values v w))))\n"), concat("(import other/mod)\n", "(def to-int-chain ((x num)) -> int\n", "  (->> x\n", "    str\n", "    int\n", "    str))\n", "(def parse-pair ((s str) (n int)) -> (values int num)\n", "  (let* (((v int) (int s))\n", "         ((w num) (+ v n)))\n", "    (values v w)))\n"), all), xaf_st_case_with_prefix("t11-int-num-no-false-fold-macros", concat("(defmacro wrap-list (x) `(list (list ,x)))\n", "(defmacro wrap-vec (x) `(vec (vec ,x)))\n", "(defmacro wrap-or (x) `(or ,x str bool))\n", "(defmacro to-int-inc (x) `(+ (int ,x) 1))\n", "(type IntList (list (list int)))\n", "(type NumVec (vec (vec num)))\n", "(type IntOrStr (or int str bool))\n", "(struct Box (xs (list (list int))) (vs (vec (vec num))) (u (or int str bool)))\n", "(data Val (IV (n int)) (NV (v num)) (LV (xs (list (list int)))))\n", "(def f ((a (list (list int))) (b (vec (vec num))) (c (or int str bool)) &rest (rs (list (list int)))) -> (fn (int) num)\n", "  (let (((y (or int str bool)) c))\n", "    (bind ((p (list (list int))) (q (vec (vec num)))) (values a b)\n", "      (lambda ((z int)) -> num\n"), "        (list (+ (int z) 1) (or y str bool))))))\n", "        (list (to-int-inc z) (wrap-or y))))))\n", all_fold), {
        let s_disc = concat("(type T1 (list int))\n", "(type T2 (list int))\n", "(type T3 (vec num))\n", "(type T4 (vec num))\n", "(type T5 (or int str))\n", "(type T6 (or int str))\n", "(type T7 (fn (int) num))\n", "(type T8 (fn (int) num))\n", "(def f1 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 1 2))\n", "(def f2 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 3 4))\n", "(def f3 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 5 6))\n", "(def f4 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 7 8))\n", "(def g ()\n", "  (list\n", "    (lambda nil -> (list int) nil)\n", "    (lambda nil -> (list int) nil)\n", "    (lambda nil -> (vec num) (vec))\n", "    (lambda nil -> (vec num) (vec))))\n");
        xaf_st_no_type_candidates("t11-int-num-no-false-discover-macros-and-ho", "t11-types.aln", s_disc, dcfg_low, dcfg_ho)
    })
}

/// Wave T11 part 2: single and multiple `:super` supertrait headers stay unchanged, default trait-method
/// bodies still flatten, header comments survive, and a default method never shadows a macro of the same name.
// !caps: (!io !fs !exec)
pub fn xaf_st_t11_supertraits() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let s_super_canon = concat("(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def lt ((x a) (y a)) -> bool\n", "    (fx< (cmp x y) 0)))\n", "\n", "(trait (PrettyOrd a) :super ((Eq a) (Show a))\n", "  (pord ((x a) (y a)) -> i64)\n", "  (def show-cmp ((x a) (y a)) -> str\n", "    (str (pord x y))))\n");
    xaf_all_pass(xaf_st_unchanged("t11-supertrait-single-and-multi-unchanged", s_super_canon, all), xaf_st_case("t11-supertrait-default-method-flattened-bodyless-kept", concat("(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n", "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r)))\n", "  (def sign ((x a) (y a)) -> i64 (if (fx< (cmp x y) 0) -1 (if (fx> (cmp x y) 0) 1 0))))\n", "(trait (RichOrd a) :super ((Eq a) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64)\n", "  (def pipe ((x a)) -> str (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"), concat("(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n", "  (def lt ((x a) (y a)) -> bool\n", "    (let* ((c (cmp x y))\n", "           (r (fx< c 0)))\n", "      r))\n", "  (def sign ((x a) (y a)) -> i64\n", "    (cond\n", "      ((fx< (cmp x y) 0) -1)\n", "      ((fx> (cmp x y) 0) 1)\n", "      (t 0))))\n", "(trait (RichOrd a) :super ((Eq a) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64)\n", "  (def pipe ((x a)) -> str\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3)))\n"), all), xaf_st_case("t11-supertrait-header-comments-preserved", concat("(trait (Ord a) :super (Eq a) ; extends Eq\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n", "(trait (ShowOrd a)\n", "  ;; requires both Eq and Show\n", "  :super ((Eq a) (Show a))\n", "  (def tag ((x a)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"), concat("(trait (Ord a) :super (Eq a) ; extends Eq\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def lt ((x a) (y a)) -> bool\n", "    (let* ((c (cmp x y))\n", "           (r (fx< c 0)))\n", "      r)))\n", "(trait (ShowOrd a)\n", "  ;; requires both Eq and Show\n", "  :super ((Eq a) (Show a))\n", "  (def tag ((x a)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3)))\n"), all), xaf_st_case("t11-default-trait-method-shadows-t1-and-t2-not-super", concat("(import macros)\n", "(defmacro lt (a b) `(< (* ,a 2) ,b))\n", "(defmacro clone (x) `(+ (* ,x 3) 1))\n", "(trait (Guard a) :super (Clone a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def when ((x a)) -> a x)\n", "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n", "(def use-sites ((x i64) (y i64)) -> (list any)\n", "  (list\n", "    (if (fx> x 0) (when x) nil)\n", "    (let ((v (lookup x)))\n", "      (if v (+ v 1) 0))\n", "    (< (* x 2) y)\n", "    (+ (* x 3) 1)))\n"), concat("(import macros)\n", "(defmacro lt (a b) `(< (* ,a 2) ,b))\n", "(defmacro clone (x) `(+ (* ,x 3) 1))\n", "(trait (Guard a) :super (Clone a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def when ((x a)) -> a x)\n", "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n", "(def use-sites ((x i64) (y i64)) -> (list any)\n", "  (list (if (fx> x 0) (when x) nil)\n", "    (if-let (v (lookup x))\n", "      (+ v 1)\n", "      0)\n", "    (< (* x 2) y)\n", "    (clone x)))\n"), all_fold))
}

/// Wave T11 part 3: parameterized `impl` headers stay unchanged while their member bodies transform, an empty
/// parameterized impl is kept, and no trait or impl name is mistaken for a macro or a type parameter.
// !caps: (!io !fs !exec)
pub fn xaf_st_t11_param_impls() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    xaf_all_pass(xaf_st_case("t11-param-impl-headers-unchanged-bodies-transformed", concat("(struct (Box a) (val a))\n", "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (if (null xs) -1 (if (null ys) 1 0))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x (Box a)) (y (Box a))) -> i64 (let ((vx (Box-val x))) (let ((vy (Box-val y))) (cmp vx vy)))))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n"), concat("(struct (Box a) (val a))\n", "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (cond\n", "      ((null xs) -1)\n", "      ((null ys) 1)\n", "      (t 0))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n", "    (->> p1\n", "      f1\n", "      f2\n", "      f3)))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n", "    (let* ((vx (Box-val x))\n", "           (vy (Box-val y)))\n", "      (cmp vx vy))))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str\n", "    (let* ((s (to-str t))\n", "           (r (wrap s)))\n", "      r)))\n"), all), xaf_st_case("t11-param-impl-empty-and-no-false-trait-shadow", concat("(struct Counter (val num))\n", "(defmacro ord (x) `(+ (* ,x 2) 1))\n", "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n", "(defmacro Counter-num (x) `(+ ,x 99))\n", "(impl ((a Ord)) (Ord (list a)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def f ((x i64) (y i64)) -> (list i64)\n", "  (list (+ (* x 2) 1) (- (* x 3) y) (+ x 99)))\n"), concat("(struct Counter (val num))\n", "(defmacro ord (x) `(+ (* ,x 2) 1))\n", "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n", "(defmacro Counter-num (x) `(+ ,x 99))\n", "(impl ((a Ord)) (Ord (list a)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def f ((x i64) (y i64)) -> (list i64)\n", "  (list (ord x) (- (* x 3) y) (Counter-num x)))\n"), all_fold), xaf_st_case("t11-tparam-in-trait-default-and-param-impl-not-unique", concat("(import other/mod)\n", "(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def norm ((x a)) -> a\n", "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x a) (y a)) -> i64\n", "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n"), concat("(import other/mod)\n", "(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def norm ((x a)) -> a\n", "    (->> x\n", "      step1\n", "      step2\n", "      step3)))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x a) (y a)) -> i64\n", "    (->> x\n", "      step1\n", "      step2\n", "      step3)))\n"), all))
}

/// Wave T11 part 4: macro folding inside trait and parameterized impl headers folds only real call sites, and
/// neither discovery mode proposes a candidate from a repeated supertrait header or default-method body.
// !caps: (!io !fs !exec)
pub fn xaf_st_t11_headers() -> Val {
    let all_fold = vec![true, true, true, true, true, None];
    let fold_disc = vec![None, None, None, None, true, true];
    let dcfg_low = vec![true, "auto-mac-", 1, 15, None];
    let dcfg_ho = vec![true, "auto-mac-", 1, 15, true];
    xaf_all_pass({
        let s_hdr_fold = concat("(defmacro super-eq (a) `(Eq (list ,a)))\n", "(defmacro ord-list (a) `(Ord (list ,a)))\n", "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n", "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n", "(trait (Ord a) :super (Eq (list a))\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n", "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def mirror (f)\n", "  (list (f (Eq (list a))) (f (Ord (list a))) (f (Ord (pair a b)))))\n");
        let s_hdr_fold_out = concat("(defmacro super-eq (a) `(Eq (list ,a)))\n", "(defmacro ord-list (a) `(Ord (list ,a)))\n", "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n", "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n", "(trait (Ord a) :super (Eq (list a))\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def bump ((x i64)) -> i64\n", "    (inc1 x)))\n", "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (inc1 (len xs))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def mirror (f)\n", "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n");
        let s_hdr_disc_out = concat("(defmacro super-eq (a) `(Eq (list ,a)))\n", "(defmacro ord-list (a) `(Ord (list ,a)))\n", "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n", "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n", "(trait (Ord a) :super (Eq (list a))\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n", "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def mirror (f)\n", "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n");
        let (ok1, _c1, out1) = xaf_format_source(s_hdr_fold, all_fold);
        let (ok2, _c2, out2) = xaf_format_source(s_hdr_fold, fold_disc);
        if (al_truthy(&(ok1)) && (out1 == s_hdr_fold_out) && al_truthy(&(ok2)) && (out2 == s_hdr_disc_out)) {
            print("  [PASS] t11-no-false-fold-macros-and-discovered-new-headers");
            true
        } else {
            print(concat("[FAIL] t11-no-false-fold-macros-and-discovered-new-headers:\n", out1, "\n--\n", out2));
            None
        }
    }, {
        let s_disc_hdrs = concat("(trait (Ord1 a) :super (Eq a)\n", "  (c1 ((x a) (y a)) -> i64)\n", "  (def d1 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n", "(trait (Ord2 a) :super ((Eq a) (Show a))\n", "  (c2 ((x a) (y a)) -> i64)\n", "  (def d2 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def m1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def m2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n");
        xaf_st_no_type_candidates("t11-no-false-discover-new-headers-and-defaults", "t11-hdrs.aln", s_disc_hdrs, dcfg_low, dcfg_ho)
    })
}

/// Wave T11 part 5: formatting every construct of the wave twice equals formatting it once, with and without
/// folding, and stream mode over a padded source agrees byte for byte with the whole-file run.
// !caps: (!io !fs !exec)
pub fn xaf_st_t11_idempotence() -> Val {
    let all = vec![true, true, true, true, None, None];
    let all_fold = vec![true, true, true, true, true, None];
    let s_idemp_all = concat("(type Qty num)\n", "(type IntPair (tuple int num))\n", "(struct (Box a) (val a) (cnt int) (wt num))\n", "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n", "  (def lt ((x a) (y a)) -> bool\n", "    (let ((c (cmp x y)))\n", "      (let ((r (fx< c 0)))\n", "        r))))\n", "(trait (RichOrd a) :super ((Eq a) (Show a))\n", "  (rcmp ((x a) (y a)) -> int)\n", "  (def rtag ((x a) (y a)) -> int\n", "    (if (fx< (rcmp x y) 0) -1 (if (fx> (rcmp x y) 0) 1 0))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (let ((n (len xs)))\n", "      (let ((m (len ys)))\n", "        (fx- n m)))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n", "    (let ((a1 (step1 p1)))\n", "      (let ((a2 (step2 a1)))\n", "        (step3 a2)))))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n", "    (let ((vx (Box-val x)))\n", "      (let ((vy (Box-val y)))\n", "        (cmp vx vy)))))\n", "(def parse-num ((s str) (k num)) -> int\n", "  (let ((n (int s)))\n", "    (let ((m (+ n k)))\n", "      (int m))))\n");
    xaf_all_pass({
        let (ok1, _c1, out1) = xaf_format_source(s_idemp_all, all);
        let (ok2, chg2, out2) = xaf_format_source(out1, all);
        let (ok3, chg3, out3) = xaf_format_source(out2, all);
        let (okf1, _cf1, outf1) = xaf_format_source(s_idemp_all, all_fold);
        let (okf2, chgf2, outf2) = xaf_format_source(outf1, all_fold);
        if (al_truthy(&(ok1)) &&
            al_truthy(&(ok2)) &&
            al_truthy(&(ok3)) &&
            al_truthy(&(okf1)) &&
            al_truthy(&(okf2)) &&
            (!(out1 == s_idemp_all)) &&
            (!al_truthy(&(chg2))) &&
            (out2 == out1) &&
            (!al_truthy(&(chg3))) &&
            (out3 == out1) &&
            (!al_truthy(&(chgf2))) &&
            (outf2 == outf1)) {
            print("  [PASS] t11-idempotent-twice-equals-once-all-constructs");
            true
        } else {
            print(concat("[FAIL] t11-idempotent-twice-equals-once-all-constructs:\n", out1, "\n--\n", out2));
            None
        }
    }, {
        let pad = xaf_st_repeat(60, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", None);
        let big_src = concat(pad, s_idemp_all);
        let (ok1, chg1, out1) = xaf_format_source(big_src, all);
        let (ok2, chg2, out2) = xaf_format_source(out1, all);
        let (ok_sm, _cs, out_sm) = xaf_format_source(s_idemp_all, all);
        if (al_truthy(&(ok1)) &&
            al_truthy(&(chg1)) &&
            al_truthy(&(ok2)) &&
            (!al_truthy(&(chg2))) &&
            al_truthy(&(ok_sm)) &&
            (out1 == concat(pad, out_sm)) &&
            (out2 == out1)) {
            print("  [PASS] t11-stream-mode-parity-all-constructs");
            true
        } else {
            print(concat("[FAIL] t11-stream-mode-parity-all-constructs:\n", out1));
            None
        }
    })
}

/// Wave T11 part 6: a macro call or a non-`def` form as an impl's first member stays a member rather than
/// becoming a header item, and every parameterized impl cons shape is classified the same way on a reformat.
// !caps: (!io !fs !exec)
pub fn xaf_st_t11_impl_members() -> Val {
    let all = vec![true, true, true, true, None, None];
    xaf_all_pass({
        let s_in = concat("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n", "(impl (Ord i64)\n", "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n", "  (def lt ((x i64) (y i64)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n");
        let s_out = concat("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n", "(impl (Ord i64)\n", "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n", "  (def lt ((x i64) (y i64)) -> bool\n", "    (let* ((c (cmp x y))\n", "           (r (fx< c 0)))\n", "      r)))\n");
        let (ok1, chg1, out1) = xaf_format_source(s_in, all);
        let (ok2, chg2, out2) = xaf_format_source(out1, all);
        if (al_truthy(&(ok1)) &&
            al_truthy(&(chg1)) &&
            (out1 == s_out) &&
            al_truthy(&(ok2)) &&
            (!al_truthy(&(chg2))) &&
            (out2 == out1)) {
            print("  [PASS] t11-concrete-impl-macro-first-member-stays-member");
            true
        } else {
            print(concat("[FAIL] t11-concrete-impl-macro-first-member-stays-member:\n", out1));
            None
        }
    }, {
        let s_in = concat("(impl (Ord Pt)\n", "  (with-defaults (cmp eqv))\n", "  (def lt ((x Pt) (y Pt)) -> bool (if (fx< (cmp x y) 0) t (if (fx> (cmp x y) 0) nil nil))))\n", "(impl (Ord (Box i64))\n", "  (note-impl \"box\")\n", "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64 (let ((a (Box-val x))) (let ((b (Box-val y))) (fx- a b)))))\n");
        let s_out = concat("(impl (Ord Pt)\n", "  (with-defaults (cmp eqv))\n", "  (def lt ((x Pt) (y Pt)) -> bool\n", "    (cond\n", "      ((fx< (cmp x y) 0) t)\n", "      ((fx> (cmp x y) 0) nil)\n", "      (t nil))))\n", "(impl (Ord (Box i64))\n", "  (note-impl \"box\")\n", "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64\n", "    (let* ((a (Box-val x))\n", "           (b (Box-val y)))\n", "      (fx- a b))))\n");
        let (ok1, chg1, out1) = xaf_format_source(s_in, all);
        let (ok2, chg2, out2) = xaf_format_source(out1, all);
        if (al_truthy(&(ok1)) &&
            al_truthy(&(chg1)) &&
            (out1 == s_out) &&
            al_truthy(&(ok2)) &&
            (!al_truthy(&(chg2))) &&
            (out2 == out1)) {
            print("  [PASS] t11-concrete-impl-nondef-first-member-stays-member");
            true
        } else {
            print(concat("[FAIL] t11-concrete-impl-nondef-first-member-stays-member:\n", out1));
            None
        }
    }, {
        let s_in = concat("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (gen-eq t)\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (let ((n (len xs))) (let ((m (len ys))) (fx- n m)))))\n", "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n", "(impl ((a)) (Show (Box a))\n", "  (def show ((x (Box a))) -> str (let ((s (to-str x))) (let ((r (wrap s))) r))))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n");
        let s_out = concat("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (gen-eq t)\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (let* ((n (len xs))\n", "           (m (len ys)))\n", "      (fx- n m))))\n", "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n", "    (->> p1\n", "      f1\n", "      f2\n", "      f3)))\n", "(impl ((a)) (Show (Box a))\n", "  (def show ((x (Box a))) -> str\n", "    (let* ((s (to-str x))\n", "           (r (wrap s)))\n", "      r)))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str\n", "    (let* ((s (to-str t))\n", "           (r (wrap s)))\n", "      r)))\n");
        let (ok1, chg1, out1) = xaf_format_source(s_in, all);
        let (ok2, chg2, out2) = xaf_format_source(out1, all);
        if (al_truthy(&(ok1)) &&
            al_truthy(&(chg1)) &&
            (out1 == s_out) &&
            al_truthy(&(ok2)) &&
            (!al_truthy(&(chg2))) &&
            (out2 == out1)) {
            print("  [PASS] t11-param-impl-cons-shape-classified-and-idempotent");
            true
        } else {
            print(concat("[FAIL] t11-param-impl-cons-shape-classified-and-idempotent:\n", out1));
            None
        }
    })
}

/// Master `--self-test` suite exercising flattening, comment preservation, reader parity, atomic writes, folding, and discovery.
// !caps: (!io !fs !exec !try)
pub fn xaf_run_self_test() -> Val {
    let all = vec![true, true, true, true, None, None];
    let ok = xaf_all_pass(xaf_st_case("nested-let-to-letstar", "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n", all), xaf_st_case("buf-chain-to-thread", "(def emit (acc)\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      (xa-rt-epi-onto buf))))\n", "(def emit (acc)\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    (xa-op2 \"and-ri\" 1 31)\n    xa-rt-epi-onto))\n", all), xaf_st_case("linear-renamed-chain-to-thread", "(def emit2 (mod)\n  (let ((m1 (xa-cmod-emit (list 1 11 0) mod)))\n    (let ((m2 (xa-cmod-emit (list 2 10 4 0) m1)))\n      (xa-cmod-emit (list 3 4 0 2) m2))))\n", "(def emit2 (mod)\n  (->> mod\n    (xa-cmod-emit (list 1 11 0))\n    (xa-cmod-emit (list 2 10 4 0))\n    (xa-cmod-emit (list 3 4 0 2))))\n", all), xaf_st_case("preserve-comments-in-thread", "(def emitc (acc)\n  ;; start\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    ;; middle\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      ;; end\n      (xa-op1 \"jmp\" \"done\" buf))))\n", "(def emitc (acc)\n  ;; start\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    ;; middle\n    (xa-op2 \"and-ri\" 1 31)\n    ;; end\n    (xa-op1 \"jmp\" \"done\")))\n", all), xaf_st_case("elseif-to-cond", "(def g (x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      30)))\n", "(def g (x)\n  (cond\n    ((= x 1) 10)\n    ((= x 2) 20)\n    (t 30)))\n", all), xaf_st_case("then-guard-to-and", "(def h (a b)\n  (if a\n    (if b\n      42\n      nil)\n    nil))\n", "(def h (a b)\n  (if (and a b)\n    42\n    nil))\n", all), xaf_st_unchanged("no-corrupt-par-let-shadow", "(def s (a)\n  (let ((a 1) (b a))\n    (let ((c (+ a b)))\n      c)))\n", all), xaf_st_unchanged("no-cond-when-t-shadowed", "(def st (t x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      t)))\n", all), xaf_st_case("no-thread-when-double-use", "(def dbl (acc)\n  (let ((b (f acc)))\n    (let ((b (g b b)))\n      (h b))))\n", "(def dbl (acc)\n  (let* ((b (f acc))\n         (b (g b b)))\n    (h b)))\n", all), xaf_st_unchanged("skip-quoted-code", "(def q ()\n  '(let ((a 1)) (let ((b 2)) (if a (if b 1 2) 3))))\n", all), xaf_st_case("no-peel-impure-init-order", "(def ord (a)\n  (let ((b (f (err1 a) (err2 a))))\n    (let ((b (g b)))\n      (h b))))\n", "(def ord (a)\n  (->> (f (err1 a) (err2 a))\n    g\n    h))\n", all), xaf_st_case("nested-call-unwrap-in-thread", "(def nest (acc)\n  (let ((buf (xa-rt-data-q \"a\" 0 acc)))\n    (let ((buf (xa-rt-data-q \"c\" 0 (xa-rt-data-q \"b\" 0 buf))))\n      (xa-rt-data-q \"d\" 0 buf))))\n", "(def nest (acc)\n  (->> acc\n    (xa-rt-data-q \"a\" 0)\n    (xa-rt-data-q \"b\" 0)\n    (xa-rt-data-q \"c\" 0)\n    (xa-rt-data-q \"d\" 0)))\n", all), xaf_st_case("flatten-nested-and-or", "(def ao (a b c d)\n  (and a (and b (or c (or d nil)))))\n", "(def ao (a b c d)\n  (and a b (or c d nil)))\n", all), xaf_st_unchanged("no-splice-empty-and", "(def ea (a)\n  (and a (and)))\n", all), xaf_st_unchanged("quote-delim-after-atom", "(def q2 (a)\n  (list a'(if c1 (if c2 1 2) 3)))\n", all), xaf_st_cmt_ok("head-item-comment-preserved", "(def ; head-cmt\n  f (x)\n  (let ((a x))\n    (let ((b a))\n      b)))\n", all), xaf_st_cmt_ok("elseif-els-eol-and-trail-order", "(def f (x)\n  (if (= x 1)\n    10 ; thn1\n    (if (= x 2)\n      20\n      30 ; inner-els\n      ; inner-trail\n      ) ; els-eol\n    ; outer-trail\n    ))\n", all), xaf_st_cmt_ok("let-bnds-eol-and-trail-order", "(def f (x)\n  (let ((a x)) ; outer-bnds-eol\n    (let ((b a)) ; inner-bnds-eol\n      (+ a b)\n      ; inner-trail\n      )\n    ; outer-trail\n    ))\n", all), xaf_st_cmt_ok("thread-bnds-eol-and-trail-preserved", "(def f (acc)\n  (let ((buf (g1 acc))) ; b1-eol\n    (let ((buf (g2 buf))) ; b2-eol\n      (g3 buf)\n      ; t-inner\n      )\n    ; t-outer\n    ))\n", all), xaf_st_cmt_ok("if-and-andor-comments-preserved", "(def f (a b c)\n  (list\n    (if a ; tst1-eol\n      (if b ; tst2-eol\n        42\n        nil)\n      nil)\n    (and a (and ; spliced-hd\n      b c ; inner-trail\n      ) ; outer-trail\n      )))\n", all), xaf_all_pass(xaf_st_cmt_ok("nested-quote-comment", "(def nq ()\n  ' ; q1\n  'a)\n", all), xaf_st_parse_err("reject-dotted-vec", "(def dv () #(1 . 2))\n", all)), xaf_st_cmt_ok("cond-test-leading-comment", "(def f (x)\n  (if\n    ;; tst-lead\n    (= x 1)\n    10\n    (if (= x 2) 20 30)))\n", all), xaf_st_unchanged("skip-const-vec-literal", "(def main ()\n  #((let ((a 1)) (let ((b 2)) (+ a b))) (if a 1 (if b 2 3))))\n", all), xaf_st_case("preserve-contracts-no-cond", "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let ((a x))\n    (let ((b a))\n      b)))\n", "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let* ((a x)\n         (b a))\n    b))\n", all), xaf_st_case("no-peel-unique-producer", "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (let* ((a (consume (vec 1 2 3)))\n         (b (g a)))\n    (h b)))\n", "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (->> (consume (vec 1 2 3))\n    g\n    h))\n", all), xaf_st_case("no-peel-unique-param", "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (let* ((a (consume v))\n         (b (g a)))\n    (h b)))\n", "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (->> (consume v)\n    g\n    h))\n", all), xaf_st_case("no-thread-when-shadowed", "(def f ((->> i64) (x i64)) -> i64\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (- b 3))))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n", "(def f ((->> i64) (x i64)) -> i64\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (- b 3)))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n", all), xaf_st_unchanged("no-letstar-when-shadowed", "(def f (let* x)\n  (let ((a x))\n    (let ((b a))\n      (+ a b))))\n", all), xaf_st_unchanged("no-cond-and-thread-in-match-shadow", "(def g (x a b y)\n  (list\n    (match x\n      ((Mk cond) (if a 1 (if b 2 3))))\n    (match x\n      ((Mk and) (if a (if b 1 nil) nil)))\n    (match x\n      ((Mk ->>) (let* ((p (g1 y)) (q (g2 p))) (g3 q))))))\n", all), xaf_st_case("preserve-quasiquote-unquote-splice", "(def qq (x xs)\n  (let ((a x))\n    (let ((b `(1 ,a ,@xs)))\n      b)))\n", "(def qq (x xs)\n  (let* ((a x)\n         (b `(1 ,a ,@xs)))\n    b))\n", all), xaf_st_unchanged("preserve-defmacro-and-calls", "(defmacro my-let-ok (bnds &rest body)\n  `(let ((r# ,(car bnds))) (if r# (progn ,@body) nil)))\n(def f (x)\n  (my-let-ok (x) (let ((a 1)) (let ((b 2)) (+ a b)))))\n", all), xaf_st_unchanged("no-thread-user-macro-call", "(defmacro mstep (x) `(+ ,x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mstep b)))\n    (g2 b)))\n", all), xaf_st_unchanged("no-thread-mod-qualified-and-aliased-macro", "(module mm (export mstep) (defmacro mstep (x) `(+ ,x 1)))\n(import mm :as a)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mm/mstep b)))\n    (g2 b)))\n(def g (acc)\n  (let* ((b (g1 acc))\n         (b (a/mstep b)))\n    (g2 b)))\n", all), xaf_st_unchanged("no-thread-external-import-call", "(import extmod)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (extmod/mstep b)))\n    (g2 b)))\n", all), xaf_st_case("mod-private-macro-does-not-leak", "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (step b)))\n    (g2 b)))\n", "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (->> acc\n    g1\n    step\n    g2))\n", all), xaf_st_case("bar-symbols-with-delimiters-kept-verbatim", "(def f (x)\n  (let ((a |x ; y|))\n    (let ((b (g |)| |\"| a)))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a |x ; y|)\n         (b (g |)| |\"| a)))\n    (+ a b)))\n", all), xaf_st_case("bar-symbol-mentions-its-plain-name", "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n", "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n", all), xaf_st_case("multiline-bar-symbol-never-reindented", "(def f (x)\n  (let ((a |p;\n  q|))\n    (let ((b a))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a |p;\n  q|)\n         (b a))\n    (+ a b)))\n", all), if al_truthy(&(xaf_st_cmt_ok("comment-after-bar-with-quote", "(def f (x)\n  (list |a\"b| x)) ; real\n", all))) {
        if al_truthy(&({
                let s = " \t\r\npre|mid ; first  \r\n|escaped\\|;inside| ; second\n\"escaped\\\";inside\nnext\" ; third\n";
                let ok = (xaf_collect_cmts_loop(s, 0, s.len(), None) == vec!["; first", "; second", "; third"]);
                if al_truthy(&(ok)) {
                    true
                } else {
                    print("[FAIL] comment scanner token boundaries");
                    None
                }
            })) {
            if al_truthy(&(xaf_st_parse_err("reject-unterminated-bar", "(def f () |abc)\n", all))) {
                xaf_st_parse_err("reject-dotted-vec-after-bar", "(def f () #(|a| . 2))\n", all)
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }, if al_truthy(&(xaf_st_case("dot-is-ordinary-unless-penultimate-in-list", "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n", "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n", all))) {
        xaf_st_cmt_ok("comment-between-dot-and-tail", "(def f () '(a . ; c\n b))\n", all)
    } else {
        None
    }, {
        let ok = if al_truthy(&(xaf_atom_is_num_p("1.5"))) {
            if al_truthy(&(xaf_atom_is_num_p("+1.5"))) {
                if al_truthy(&(xaf_atom_is_num_p("-0.0"))) {
                    if al_truthy(&(xaf_atom_is_num_p("1e5"))) {
                        if al_truthy(&(xaf_atom_is_num_p("2E-3"))) {
                            if al_truthy(&(xaf_atom_is_num_p("-5"))) {
                                if al_truthy(&(xaf_atom_is_num_p("5"))) {
                                    (
                                        (!al_truthy(&(xaf_atom_is_num_p("+5")))) &&
                                        (
                                            (!al_truthy(&(xaf_atom_is_num_p("1.")))) &&
                                            (
                                                (!al_truthy(&(xaf_atom_is_num_p(".5")))) &&
                                                (
                                                    (!al_truthy(&(xaf_atom_is_num_p("1abc")))) &&
                                                    (
                                                        (!al_truthy(&(xaf_atom_is_num_p("-")))) &&
                                                        (
                                                            (!al_truthy(&(xaf_atom_is_num_p("1e")))) &&
                                                            (
                                                                (!al_truthy(&(xaf_atom_is_num_p("1.2.3")))) &&
                                                                ((!al_truthy(&(xaf_atom_is_num_p("0x1f")))) && (!al_truthy(&(xaf_atom_is_num_p("1e+")))))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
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
        print(concat((if al_truthy(&(ok)) { "  [PASS] " } else { "[FAIL] " }), "number-grammar-matches-reader"));
        ok
    }, {
        let ok = (
            (xaf_bar_low("|X|") == "x") &&
            (
                (xaf_bar_low("|nil|") == "|nil") &&
                (
                    (xaf_bar_low("|T|") == "t") &&
                    (
                        (xaf_bar_low("|12|") == "|12") &&
                        (
                            (xaf_bar_low("||") == "|") &&
                            (
                                (xaf_bar_low("|.|") == "|.") &&
                                (
                                    (xaf_bar_low("|\\|12|") == "||12") &&
                                    (
                                        (xaf_bar_low("|\\|nil|") == "||nil") &&
                                        (
                                            (xaf_bar_low("|\\|.|") == "||.") &&
                                            (
                                                (xaf_bar_low("|\\||") == "||") &&
                                                (
                                                    (xaf_bar_low("|\"foo\"|") == "|\"foo\"") &&
                                                    (
                                                        (xaf_bar_low("|\\|\"foo\"|") == "||\"foo\"") &&
                                                        (
                                                            (xaf_bar_low("|\"|") == "|\"") &&
                                                            ((xaf_bar_low("|a\\|b|") == "a|b") && (xaf_bar_low("|a\\nb|") == "a\nb"))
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
        print(concat((if al_truthy(&(ok)) { "  [PASS] " } else { "[FAIL] " }), "bar-symbol-keys"));
        ok
    }, xaf_st_case("no-thread-kw-macro-and-compiler-macros", "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n", "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n", all), if al_truthy(&(xaf_st_case("no-capture-quasiquote-quote-unquote-let", "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n", all))) {
        if al_truthy(&(xaf_st_case("no-capture-nested-quasiquote-quote-unquote", "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n", all))) {
            xaf_st_case("no-capture-explicit-quasiquote-quote-unquote", "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n", all)
        } else {
            None
        }
    } else {
        None
    }, if al_truthy(&(xaf_st_case("no-thread-quasiquote-quote-unquote", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n", all))) {
        xaf_st_case("no-thread-nested-quasiquote-quote-unquote", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n", all)
    } else {
        None
    }, xaf_st_case("param-uniq-containers-no-thread", "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n", "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n", all), xaf_st_case("stdlib-helpers-and-macros-exports", "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n", "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n", all), if al_truthy(&(xaf_st_case("preserve-shebang-line-on-rewrite", "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n", "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n", all))) {
        if al_truthy(&(xaf_st_case("preserve-shebang-blank-and-weird-chars", "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))) {
            if al_truthy(&(xaf_st_case("preserve-shebang-only-no-newline", "#!/usr/bin/env alien-run", "#!/usr/bin/env alien-run", all))) {
                if al_truthy(&(xaf_st_case("no-promote-leading-space-hashbang-atom", " #!/bin/sh\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "|#!/bin/sh|\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))) {
                    if al_truthy(&(xaf_st_case("no-promote-leading-nl-hashbang-atom-with-bar-bs", "\n#!a|b\\c ; note\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "|#!a\\|b\\\\c| ; note\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))) {
                        xaf_st_parse_err("reject-shebang-after-space-with-unclosed", " #!/bin/sh (\n(def f () 1)\n", all)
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
        }
    } else {
        None
    }, xaf_st_atomic_guards(), xaf_st_shebang_eof_stdout(), xaf_st_cli_discovery_modes(), xaf_run_fold_self_tests(), xaf_run_discover_self_tests(), xaf_run_audit_regression_tests(), xaf_run_wave2_typing_self_tests(), xaf_run_n08_n09_self_tests(), xaf_run_wave_t7_self_tests(), xaf_run_wave_t9a_self_tests(), xaf_run_wave_t9b_self_tests(), xaf_run_wave_t9c_self_tests(), xaf_run_wave_t11_self_tests());
    if al_truthy(&(ok)) {
        print("[PASS] alien-fmt self-test: 242/242 cases passed");
        0
    } else {
        print("[FAIL] alien-fmt self-test failed");
        panic!("{}", "alien-fmt self-test failed");
    }
}

/// Write formatted source bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
// !caps: !io
pub fn xaf_write_stdout(s: String) -> Val {
    if (s.len() == 0) {
        None
    } else {
        write_stdout(s)
    }
}

/// Check via shell test whether a path is a symlink or non-regular file so `-i` refuses to clobber it.
// !caps: !exec
pub fn xaf_not_regular_p(path: String) -> bool {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then exit 0; else exit 1; fi",
            "_",
            path
        ],
        ""
    );
    (nth(0, ex) == 0)
}

/// POSIX shell prelude shared with alien/alien-run (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
/// runs GNU `stat -c FMT` or the BSD `stat -f` translation, `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`),
/// and `cp_mode` copies a mode (`chmod --reference`); the other helpers are unused here.
pub fn xaf_sh_portable_fns() -> String {
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
}

/// Return the POSIX shell script that safely writes via temp-file + chmod + atomic rename with symlink/hardlink/RO guards.
pub fn xaf_atomic_script() -> String {
    concat("PATH=/usr/bin:/bin; ", xaf_sh_portable_fns(), "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then echo \"alien-fmt: refusing to overwrite symlink or non-regular file: $1\" >&2; exit 1; fi; if [ \"$(st %h -- \"$1\")\" != 1 ]; then echo \"alien-fmt: refusing to rewrite a file with multiple hard links (rename would break the link): $1\" >&2; exit 1; fi; case \"$(st %A -- \"$1\")\" in ??w*) ;; *) echo \"alien-fmt: refusing to overwrite a read-only file: $1\" >&2; exit 1;; esac; d=$(dirname -- \"$1\"); b=$(basename -- \"$1\"); t=$(mktemp -- \"$d/.${b}.fmt.XXXXXX\") || exit 1; cat > \"$t\" && cp_mode \"$1\" \"$t\" && mv_t \"$t\" \"$1\" || { rm -f -- \"$t\"; exit 1; }")
}

/// Atomically replace a regular file in place with formatted output via `xaf-atomic-script`.
// !caps: (!fs !exec)
pub fn xaf_write_atomic(path: String, out: String) -> bool {
    let ex = sys_exec(vec!["/bin/sh", "-c", xaf_atomic_script(), "_", path], out);
    let rc = nth(0, ex);
    if (rc == 0) {
        true
    } else {
        panic!("{}", concat("alien-fmt write error for ", path, ": ", xaf_trim_right(nth(2, ex))));
    }
}

/// Format, check, or atomically rewrite each CLI input file while enforcing comment preservation.
// !caps: (!io !fs !exec)
pub fn xaf_process_files(files: XafStrList, in_place: Val, check_only: Val, flags: Vec<Val>, changed_cnt: i64) -> i64 {
    if files.is_none() {
        if (al_truthy(&(check_only)) && (changed_cnt > 0)) {
            panic!("{}", concat("alien-fmt --check: ", changed_cnt.to_string(), " file(s) need formatting"));
        } else {
            0
        }
    } else {
        let path = head(files);
        if (al_truthy(&(in_place)) && al_truthy(&(xaf_not_regular_p(path)))) {
            panic!("{}", concat("alien-fmt: refusing to format symlink or non-regular file in place: ", path));
        } else {
            let src = read_file(path);
            let (ok, chg, out) = xaf_format_source(src, flags);
            if ok.is_none() {
                panic!("{}", concat("alien-fmt parse error in ", path, ": ", chg));
            } else if ((!(al_eq(src, out))) && (!(al_truthy(&(xaf_check_comments_preserved(src, out)))))) {
                panic!("{}", concat("alien-fmt internal error: comment drift in ", path));
            } else if al_truthy(&(check_only)) {
                if al_truthy(&(chg)) {
                    print(concat("[DIFF] ", path));
                    xaf_process_files(tail(files), in_place, check_only, flags, al_wrap((changed_cnt + 1)))
                } else {
                    xaf_process_files(tail(files), in_place, check_only, flags, changed_cnt)
                }
            } else if al_truthy(&(in_place)) {
                if al_truthy(&(chg)) {
                    xaf_write_atomic(path, out);
                    print(concat("[FMT] ", path, " (", src.len().to_string(), " -> ", out.len().to_string(), " B)"));
                    xaf_process_files(tail(files), in_place, check_only, flags, al_wrap((changed_cnt + 1)))
                } else {
                    xaf_process_files(tail(files), in_place, check_only, flags, changed_cnt)
                }
            } else {
                let has_more = (!tail(files).is_none());
                if (al_truthy(&(has_more)) && (out.len() > 0) && (!(al_at(out, -1) == 10))) {
                    xaf_write_stdout(concat(out, "\n"));
                } else {
                    xaf_write_stdout(out);
                }
                xaf_process_files(tail(files), in_place, check_only, flags, changed_cnt)
            }
        }
    }
}

/// Collect all remaining arguments after `--` as literal file paths.
pub fn xaf_parse_cli_files(args: XafStrList, files: XafStrList) -> XafStrList {
    if args.is_none() {
        reverse(files)
    } else {
        xaf_parse_cli_files(tail(args), cons(head(args), files))
    }
}

/// Treat a following option as a missing discovery value, not as a prefix or number.
pub fn xaf_disc_value_missing_p(args: Val) -> Val {
    if tail(args).is_none() {
        true
    } else {
        let next = head(tail(args));
        (
            (next == "-i") ||
            ((next == "-h") || ((next.len() >= 2) && ((al_at(next, 0) == 45) && (al_at(next, 1) == 45))))
        )
    }
}

/// Parse CLI flags (`-i`, `--check`, `--self-test`, `--no-*`, `--fold-*`, `--discover-*`) and file arguments.
/// Slot 6 of dcfg records explicit tuning (slots 4/5 track higher-order vs standard discovery), independently of the tuning values or the discovery mode.
pub fn xaf_parse_cli(args: Val, in_place: Val, check_only: Val, self_test: Val, flags: Val, dcfg: Val, files: Val) -> Val {
    if args.is_none() {
        vec![in_place, check_only, self_test, flags, reverse(files), dcfg]
    } else {
        let a = head(args);
        if (a == "--") {
            vec![in_place, check_only, self_test, flags, xaf_parse_cli_files(tail(args), files), dcfg]
        } else if ((a == "-h") || (a == "--help")) {
            vec![sym("help"), None, None, flags, None, dcfg]
        } else if ((a == "-i") || (a == "--in-place")) {
            xaf_parse_cli(tail(args), true, check_only, self_test, flags, dcfg, files)
        } else if (a == "--check") {
            xaf_parse_cli(tail(args), in_place, true, self_test, flags, dcfg, files)
        } else if (a == "--self-test") {
            xaf_parse_cli(tail(args), in_place, check_only, true, flags, dcfg, files)
        } else if (a == "--no-letstar") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 0, None), dcfg, files)
        } else if (a == "--no-thread") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 1, None), dcfg, files)
        } else if (a == "--no-cond") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 2, None), dcfg, files)
        } else if (a == "--no-and") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 3, None), dcfg, files)
        } else if (a == "--fold-macros") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 4, true), dcfg, files)
        } else if (a == "--fold-discovered") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, vec![None, None, None, None, true, true], dcfg, files)
        } else if (a == "--discover-macros") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, flags, map_put(map_put(dcfg, 0, true), 5, true), files)
        } else if (a == "--discover-higher-order") {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, flags, map_put(map_put(dcfg, 0, true), 4, true), files)
        } else if (a == "--discover-prefix") {
            if al_truthy(&(xaf_disc_value_missing_p(args))) {
                vec![sym("usage-error"), "--discover-prefix requires an argument", None, flags, None, dcfg]
            } else {
                let pfx = head(tail(args));
                if (!al_truthy(&(xaf_disc_valid_prefix_p(pfx)))) {
                    vec![sym("usage-error"), concat("invalid --discover-prefix: ", pfx), None, flags, None, dcfg]
                } else {
                    xaf_parse_cli(tail(tail(args)), in_place, check_only, self_test, flags, map_put(map_put(dcfg, 1, pfx), 6, true), files)
                }
            }
        } else if ((a == "--discover-min-gain") || (a == "--discover-max")) {
            if al_truthy(&(xaf_disc_value_missing_p(args))) {
                vec![sym("usage-error"), concat(a, " requires an argument"), None, flags, None, dcfg]
            } else {
                let (ok, v) = xaf_disc_parse_nonneg_int(head(tail(args)));
                if ok.is_none() {
                    vec![sym("usage-error"), concat("invalid ", a, ": ", head(tail(args))), None, flags, None, dcfg]
                } else {
                    let slot = (if (a == "--discover-min-gain") { 2 } else { 3 });
                    xaf_parse_cli(tail(tail(args)), in_place, check_only, self_test, flags, map_put(map_put(dcfg, slot, v), 6, true), files)
                }
            }
        } else if ((a.len() > 1) && (al_at(a, 0) == 45)) {
            vec![sym("usage-error"), concat("unknown option: ", a), None, flags, None, dcfg]
        } else {
            xaf_parse_cli(tail(args), in_place, check_only, self_test, flags, dcfg, cons(a, files))
        }
    }
}

/// Return the one-line CLI usage summary for `alien-fmt`.
pub fn xaf_usage_line() -> String {
    "Usage: alien-fmt [--self-test | -i | --check | --discover-macros | --discover-higher-order] [--no-letstar] [--no-thread] [--no-cond] [--no-and] [--fold-macros | --fold-discovered] [--discover-prefix <pfx>] [--discover-min-gain <n>] [--discover-max <n>] [--] <file.aln ...>"
}

/// Print full CLI help text describing formatting, folding, and discovery options.
// !caps: !io
pub fn xaf_print_help() -> i64 {
    print(xaf_usage_line());
    print("  -i, --in-place   Rewrite files in place (atomic rename; refuses symlinks, non-regular files,");
    print("                   read-only files and files with more than one hard link)");
    print("  --check          Report files that need formatting; exit 1 if any");
    print("  --self-test      Run the built-in self-test");
    print("  --fold-macros    Fold repeated shapes into lib/macros.aln (Tier 1) and in-file macros (Tier 2) calls");
    print("  --fold-discovered  Fold the macros defined at the top of the input (see --discover-macros) back into the code");
    print("  --discover-macros / --discover-higher-order  Choose one; cannot combine with -i, --check, or formatting flags");
    print("  --discover-prefix <pfx>, --discover-min-gain <n>, --discover-max <n>  Tune macro discovery");
    print("  --help, -h       Show this help message");
    0
}

/// Reports CLI usage errors without a Lisp backtrace.
// !caps: !io
pub fn xaf_cli_error(msg: String) -> i64 {
    print_err(concat("alien-fmt: ", msg, " (try --help)"));
    2
}

/// Parse argv using shared CLI defaults; discovery tracks explicit mode/tuning even when values equal defaults.
pub fn xaf_cli_config(args: Val) -> Val {
    xaf_parse_cli(args, None, None, None, vec![true, true, true, true, None, None], vec![None, "auto-mac-", 25, 15, None, None, None], None)
}

/// Reject combinations that would silently ignore a requested CLI action or setting.
pub fn xaf_cli_mode_error(in_place: Val, check_only: Val, self_test: Val, flags: Val, dcfg: Val, files: Val) -> Val {
    let formatting = if (!(al_truthy(&(al_at(flags, 0))))) {
        true
    } else {
        if (!(al_truthy(&(al_at(flags, 1))))) {
            true
        } else {
            if (!(al_truthy(&(al_at(flags, 2))))) {
                true
            } else {
                (if (!(al_truthy(&(al_at(flags, 3))))) { true } else { al_at(flags, 4) })
            }
        }
    };
    let discovery = al_at(dcfg, 0);
    let tuning = al_at(dcfg, 6);
    if (al_truthy(&(self_test)) &&
        (al_truthy(&(in_place)) ||
            al_truthy(&(check_only)) ||
            al_truthy(&(discovery)) ||
            al_truthy(&(tuning)) ||
            al_truthy(&(formatting)) ||
            (!files.is_none()))) {
        "--self-test cannot be combined with formatting, discovery, or file arguments"
    } else if (al_truthy(&(in_place)) && al_truthy(&(check_only))) {
        "-i/--in-place and --check are mutually exclusive"
    } else if (al_truthy(&(al_at(dcfg, 4))) && al_truthy(&(al_at(dcfg, 5)))) {
        "--discover-macros and --discover-higher-order are mutually exclusive"
    } else if (al_truthy(&(tuning)) && (!al_truthy(&(discovery)))) {
        "discovery tuning requires --discover-macros or --discover-higher-order"
    } else if (al_truthy(&(discovery)) &&
        (al_truthy(&(in_place)) || al_truthy(&(check_only)) || al_truthy(&(formatting)))) {
        "macro discovery cannot be combined with -i/--in-place, --check, or formatting flags"
    } else if (files.is_none() &&
        (al_truthy(&(in_place)) ||
            al_truthy(&(check_only)) ||
            al_truthy(&(discovery)) ||
            al_truthy(&(formatting)))) {
        "at least one input file is required"
    } else {
        None
    }
}

/// Check self-test conflicts at the parser boundary to avoid recursively invoking the self-test on failure.
pub fn xaf_st_self_test_conflict_p(args: Val) -> Val {
    let cfg = xaf_cli_config(cons("--self-test", args));
    (xaf_cli_mode_error(al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 3), al_at(cfg, 5), al_at(cfg, 4)) == "--self-test cannot be combined with formatting, discovery, or file arguments")
}

/// Checks that discovery cannot mask a conflicting check, rewrite, fold, or self-test request.
// !caps: (!io !fs-ro !exec)
pub fn xaf_st_cli_discovery_modes() -> Val {
    let self_ = sys_readlink("/proc/self/exe");
    let r_check = sys_exec(vec![self_, "--check", "--discover-macros", "unused.aln"], "");
    let r_write = sys_exec(vec![self_, "-i", "--discover-higher-order", "unused.aln"], "");
    let r_fold = sys_exec(vec![self_, "--fold-discovered", "--discover-macros", "unused.aln"], "");
    let r_both = sys_exec(vec![self_, "--discover-macros", "--discover-higher-order", "unused.aln"], "");
    let r_reversed = sys_exec(vec![self_, "--discover-higher-order", "--discover-macros", "unused.aln"], "");
    let r_tuning = sys_exec(vec![self_, "--discover-prefix", "foo", "unused.aln"], "");
    let r_empty = sys_exec(vec![self_, "--check"], "");
    let ok = if (nth(0, r_check) == 2) {
        if (string_find(nth(2, r_check), "macro discovery cannot be combined", 0) >= 0) {
            if (nth(0, r_write) == 2) {
                if (string_find(nth(2, r_write), "macro discovery cannot be combined", 0) >= 0) {
                    if (nth(0, r_fold) == 2) {
                        if (string_find(nth(2, r_fold), "macro discovery cannot be combined", 0) >= 0) {
                            if (nth(0, r_both) == 2) {
                                if (string_find(nth(2, r_both), "mutually exclusive", 0) >= 0) {
                                    if (nth(0, r_reversed) == 2) {
                                        if (nth(2, r_reversed) == nth(2, r_both)) {
                                            if (nth(0, r_tuning) == 2) {
                                                if (string_find(nth(2, r_tuning), "discovery tuning requires", 0) >= 0) {
                                                    if al_truthy(&(xaf_st_self_test_conflict_p(vec!["--discover-macros"]))) {
                                                        if al_truthy(&(xaf_st_self_test_conflict_p(vec!["--no-letstar"]))) {
                                                            if al_truthy(&(xaf_st_self_test_conflict_p(vec!["--discover-prefix", "foo"]))) {
                                                                if al_truthy(&(xaf_st_self_test_conflict_p(vec!["--discover-min-gain", "25"]))) {
                                                                    (
                                                                        (nth(0, r_empty) == 2) &&
                                                                        (string_find(nth(2, r_empty), "at least one input file is required", 0) >= 0)
                                                                    )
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
                                                    }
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
                                    }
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
                    }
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
    print(concat((if al_truthy(&(ok)) { "  [PASS] " } else { "[FAIL] " }), "cli-discovery-modes-and-empty-check"));
    ok
}

/// Top-level `alien-fmt` CLI entrypoint dispatching help, self-test, macro discovery, and file formatting.
// !caps: (!io !fs !exec !try)
pub fn xa_cli_main() -> i64 {
    let argv = sys_argv();
    let args = (if argv.is_none() { None } else { tail(argv) });
    let cfg = xaf_cli_config(args);
    let in_place = al_at(cfg, 0);
    let check_only = al_at(cfg, 1);
    let self_test = al_at(cfg, 2);
    let flags = al_at(cfg, 3);
    let files = al_at(cfg, 4);
    let dcfg = al_at(cfg, 5);
    if al_eq(in_place, sym("help")) {
        xaf_print_help()
    } else if al_eq(in_place, sym("usage-error")) {
        xaf_cli_error(check_only)
    } else {
        let err = xaf_cli_mode_error(in_place, check_only, self_test, flags, dcfg, files);
        if al_truthy(&(err)) {
            xaf_cli_error(err)
        } else if al_truthy(&(self_test)) {
            xaf_run_self_test()
        } else if files.is_none() {
            print(xaf_usage_line());
            0
        } else if al_truthy(&(al_at(dcfg, 0))) {
            xaf_discover_files(files, dcfg)
        } else {
            xaf_process_files(files, in_place, check_only, flags, 0)
        }
    }
}

pub fn al_toplevel() {
    xaf_define_parse_add(None, xaf_parse_add_fast, xaf_parse_loop);
    xaf_define_parse_loop(None, xaf_parse_loop, xaf_parse_add_fast);
    xaf_define_parse_add(true, xaf_parse_one_add, xaf_parse_one_loop);
    xaf_define_parse_loop(true, xaf_parse_one_loop, xaf_parse_one_add);
}

