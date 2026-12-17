// [Alien pure view (rust) | 186 fns, 0 structs | 13 effectful]
// effects: sys-exec=4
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification.
pub type XaiStrList = Vec<String>;

pub type XaiIntList = Vec<i64>;

pub type XaiStrSet = HashMap<String, bool>;

pub type XaiIntSet = HashMap<i64, bool>;

pub type XaiStrIntMap = HashMap<String, i64>;

pub type XaiBlkMetaMap = HashMap<String, (bool, bool)>;

pub type XaiIntIntMap = HashMap<i64, i64>;

pub type XaiIntListMap = HashMap<i64, XaiIntList>;

pub type XaiJtblMap = HashMap<String, XaiIntList>;

pub type XaiFpMap = HashMap<i64, Val>;

pub type XaiStrStrMap = HashMap<String, String>;

pub type XaiStrPair = (String, String);

pub type XaiStrPairList = Vec<XaiStrPair>;

pub type XaiIntPair = (i64, i64);

pub type XaiIntPairList = Vec<XaiIntPair>;

pub type XaiRslotsMap = Val;

pub type XaiRslotsOv = HashMap<i64, Val>;

pub type XaiBlkVec = Vec<XaiIntPair>;

pub type XaiInstMap = HashMap<i64, Vec<Val>>;

pub type XaiInstVec = Vec<Val>;

pub type XaiAmirSt = Vec<Val>;

pub type XaiStateMap = HashMap<i64, XaiAmirSt>;

pub type XaiCfgMap = HashMap<String, Val>;

pub type XaiSymCache = HashMap<&str, Symbol>;

pub type XaiP1State = Vec<XaiStrSet>;

pub type XaiP1StateMap = HashMap<i64, XaiP1State>;

pub type XaiRpoFrame = (i64, XaiIntList);

pub type XaiEdge = (i64, XaiAmirSt);

pub type XaiEdgeList = Vec<XaiEdge>;

pub type XaiPred<A> = Box<dyn Fn(A) -> bool>;

pub type XaiNegChecker = Box<dyn Fn(Val) -> (bool, String)>;

pub type XaiNegCaseList = Vec<(String, Val)>;

/// Inline operand extractors for short IR instruction lists (avoid out-of-line rt_b_nth calls on hot paths).
// macro
pub fn xav_i1(x: Val) -> Val {
    vec![sym("car"), vec![sym("cdr"), x]]
}

/// Extract 3rd element (index 2) of a proper instruction list via inline car/cdr loads.
// macro
pub fn xav_i2(x: Val) -> Val {
    vec![sym("car"), vec![sym("cdr"), vec![sym("cdr"), x]]]
}

/// Extract 4th element (index 3) of a proper instruction list via inline car/cdr loads.
// macro
pub fn xav_i3(x: Val) -> Val {
    vec![sym("car"), vec![sym("cdr"), vec![sym("cdr"), vec![sym("cdr"), x]]]]
}

/// Extract 5th element (index 4) of a proper instruction list via inline car/cdr loads.
// macro
pub fn xav_i4(x: Val) -> Val {
    vec![sym("car"), vec![sym("cdr"), vec![sym("cdr"), vec![sym("cdr"), vec![sym("cdr"), x]]]]]
}

/// Extract 6th element (index 5) of a proper instruction list via inline car/cdr loads.
// macro
pub fn xav_i5(x: Val) -> Val {
    vec![sym("car"), vec![sym("cdr"), vec![sym("cdr"), vec![sym("cdr"), vec![sym("cdr"), vec![sym("cdr"), x]]]]]]
}

/// Inline single-bit register mask (1 << r) for hot MIR dataflow loops.
// macro
pub fn xav_bitm(r: Val) -> Val {
    vec![sym("fxshl"), 1, r]
}

/// Inline bit-test predicate on an abstract-state flags word.
// macro
pub fn xav_flag_pm(flags: Val, bit: Val) -> Val {
    vec![sym("not"), vec![sym("fx="), vec![sym("fxand"), flags, bit], 0]]
}

/// Hygienic multi-value error-chain binder.
/// Each step is:
///   ((ok-var ... err-var) expr [custom-err-expr])
///   (let ((var expr) ...))
///   (guard pred-expr err-expr)
// macro
pub fn xav_bind_ok(fail_fn: Val, steps: Val, body: Val) -> Val {
    if steps.is_none() {
        if body.is_none() {
            None
        } else if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let st = head(steps);
        if al_eq(head(st), sym("let")) {
            vec![sym("let*"), head(tail(st)), vec![sym("xav-bind-ok"), fail_fn, tail(steps), unquote_splicing(body)]]
        } else if al_eq(head(st), sym("guard")) {
            vec![sym("if"), vec![sym("not"), head(tail(st))], vec![fail_fn, nth(2, st)], vec![sym("xav-bind-ok"), fail_fn, tail(steps), unquote_splicing(body)]]
        } else {
            let vars = head(st);
            let expr = head(tail(st));
            let okv = head(vars);
            let err_expr = (if pairp(tail(tail(st))) { nth(2, st) } else { head(reverse(vars)) });
            vec![sym("bind"), vars, expr, vec![sym("if"), vec![sym("null"), okv], vec![fail_fn, err_expr], vec![sym("xav-bind-ok"), fail_fn, tail(steps), unquote_splicing(body)]]]
        }
    }
}

/// Prepend multiple (list ...) instruction specs onto acc in order.
// macro
pub fn xav_push_insts(acc: Val, specs: Val) -> Val {
    if specs.is_none() {
        acc
    } else {
        vec![sym("cons"), vec![sym("list"), unquote_splicing(head(specs))], vec![sym("xav-push-insts"), acc, unquote_splicing(tail(specs))]]
    }
}

/// Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
// macro
pub fn xav_neg_case(name: Val, noalloc: Val, insts: Val) -> Val {
    vec![sym("cons"), name, vec![sym("list"), vec![sym("list"), vec![sym("quote"), sym("xa-ir-dump")], noalloc, None, vec![sym("list"), unquote_splicing(insts)]]]]
}

/// Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
// macro
pub fn xav_neg_framed(name: Val, noalloc: Val, fn_name: Val, nslots: Val, body: Val) -> Val {
    vec![sym("xav-neg-case"), name, noalloc, vec![sym("list"), 0, fn_name], vec![sym("list"), 18, 5], vec![sym("list"), 1, 5, 4], vec![sym("list"), 20, nslots], vec![sym("list"), 18, 3], vec![sym("list"), 18, 14], vec![sym("list"), 18, 15], unquote_splicing(body), vec![sym("list"), 2, 15, 5, -32], vec![sym("list"), 2, 14, 5, -24], vec![sym("list"), 2, 3, 5, -16], vec![sym("list"), 1, 4, 5], vec![sym("list"), 19, 5], vec![sym("list"), 21]]
}

/// Return a 3-value failure tuple for xav-bind-ok error-chaining.
pub fn xav_fail3(msg: String) -> (bool, Val, String) {
    (None, None, msg)
}

/// Write text to stdout without duplicating a trailing newline.
// !caps: !io
pub fn xav_write_stdout(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (al_at(s, al_wrap((n - 1))) == 10) {
        print((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print(s)
    }
}

/// Write text to stderr (falling back to stdout when /dev/stderr is absent).
// !caps: (!io !fs-ro)
pub fn xav_write_stderr(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (!sys_stat("/dev/stderr").is_none()) {
        if (al_at(s, -1) == 10) {
            print_err((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            print_err(s)
        }
    } else {
        xav_write_stdout(s)
    }
}

/// Print a formatted CLI error to stderr and return failure exit code 1.
// !caps: (!io !fs-ro)
pub fn xav_err(msg: String) -> i64 {
    xav_write_stderr(concat("alien-ir-verify: error: ", msg, "\n"));
    1
}

/// Tail-recursively prepend reversed list elements onto a tail without stack growth.
pub fn xav_rev_append<A>(rxs: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if rxs.is_none() {
        tail_2
    } else {
        xav_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
pub fn xav_append_fast<A>(xs: Vec<A>, ys: Vec<A>) -> Vec<A> {
    xav_rev_append(reverse(xs), ys)
}

/// Return true if every element of a list satisfies an effect-polymorphic predicate.
// !caps: !e
pub fn xav_list_all_p<A>(pred: impl Fn(A) -> bool, xs: Vec<A>) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(&(pred(head(xs)))) {
        xav_list_all_p(pred, tail(xs))
    } else {
        None
    }
}

/// Return true if any element of a list satisfies an effect-polymorphic predicate.
// !caps: !e
pub fn xav_list_any_p<A>(pred: impl Fn(A) -> bool, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if al_truthy(&(pred(head(xs)))) {
        true
    } else {
        xav_list_any_p(pred, tail(xs))
    }
}

/// Left-fold a list using an effect-polymorphic accumulator step function.
// !caps: !e
pub fn xav_list_fold<A, B>(f: impl Fn(B, A) -> B, acc: B, xs: Vec<A>) -> B {
    if xs.is_none() {
        acc
    } else {
        xav_list_fold(f, f(acc, head(xs)), tail(xs))
    }
}

/// Tail-recursive proper-list length counter returning -1 on improper/dotted lists (4x unrolled).
pub fn xav_list_len_loop(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if (!pairp(xs)) {
        -1
    } else {
        let t1 = tail(xs);
        if t1.is_none() {
            al_wrap((acc + 1))
        } else if (!pairp(t1)) {
            -1
        } else {
            let t2 = tail(t1);
            if t2.is_none() {
                al_wrap((acc + 2))
            } else if (!pairp(t2)) {
                -1
            } else {
                let t3 = tail(t2);
                if t3.is_none() {
                    al_wrap((acc + 3))
                } else if (!pairp(t3)) {
                    -1
                } else {
                    xav_list_len_loop(tail(t3), al_wrap((acc + 4)))
                }
            }
        }
    }
}

/// Return proper list length or -1 for dotted lists during strict instruction arity checks.
/// Unrolls lengths 0..6 inline to avoid recursive calls on 1..6-element IR instructions.
pub fn xav_list_len(xs: Val) -> i64 {
    if xs.is_none() {
        0
    } else if (!pairp(xs)) {
        -1
    } else {
        let t1 = tail(xs);
        if t1.is_none() {
            1
        } else if (!pairp(t1)) {
            -1
        } else {
            let t2 = tail(t1);
            if t2.is_none() {
                2
            } else if (!pairp(t2)) {
                -1
            } else {
                let t3 = tail(t2);
                if t3.is_none() {
                    3
                } else if (!pairp(t3)) {
                    -1
                } else {
                    let t4 = tail(t3);
                    if t4.is_none() {
                        4
                    } else if (!pairp(t4)) {
                        -1
                    } else {
                        let t5 = tail(t4);
                        if t5.is_none() {
                            5
                        } else if (!pairp(t5)) {
                            -1
                        } else {
                            let t6 = tail(t5);
                            if t6.is_none() {
                                6
                            } else if (!pairp(t6)) {
                                -1
                            } else {
                                xav_list_len_loop(t6, 6)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
// !caps: !io
pub fn xav_ms_since(t0: Val) -> i64 {
    let dt = (sys_time_ns() - t0);
    if (dt < 0) {
        0
    } else {
        al_div(dt, 1000000)
    }
}

/// Return true if a byte is ASCII space, tab, LF, or CR.
pub fn xav_is_ws(cc: i64) -> bool {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Scan forward past leading ASCII whitespace and return the first non-whitespace index.
pub fn xav_trim_left(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else if al_truthy(&(xav_is_ws(al_at(s, i)))) {
        xav_trim_left(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Scan backward past trailing ASCII whitespace and return the trimmed end index.
pub fn xav_trim_right(s: String, end: i64, lo: i64) -> i64 {
    if (end <= lo) {
        lo
    } else if al_truthy(&(xav_is_ws(al_at(s, al_wrap((end - 1)))))) {
        xav_trim_right(s, al_wrap((end - 1)), lo)
    } else {
        end
    }
}

/// Strip leading and trailing ASCII whitespace from a string.
pub fn xav_trim(s: String) -> String {
    let n = s.len();
    let lo = xav_trim_left(s, 0, n);
    let hi = xav_trim_right(s, n, lo);
    if (lo >= hi) {
        ""
    } else {
        (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Tail-recursively trim trailing CR/LF bytes from command output.
pub fn xav_rstrip_nl_loop(s: String, end: i64) -> String {
    if (end <= 0) {
        ""
    } else {
        let cc = al_at(s, al_wrap((end - 1)));
        if ((cc == 10) || (cc == 13)) {
            xav_rstrip_nl_loop(s, al_wrap((end - 1)))
        } else {
            (&s[0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Strip trailing CR/LF characters from a string.
pub fn xav_rstrip_nl(s: String) -> String {
    xav_rstrip_nl_loop(s, s.len())
}

/// Cap diagnostic stdout/stderr snippets to a maximum byte length.
pub fn xav_trunc(s: String, maxn: i64) -> String {
    if (s.len() <= maxn) {
        s
    } else {
        (&s[0..maxn] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Match a literal prefix without an interpreted per-byte loop.
pub fn xav_str_starts_with_p(s: String, pfx: String) -> bool {
    string_eq_at(s, 0, pfx)
}

/// Match a literal suffix, rejecting shorter strings before computing the offset.
pub fn xav_str_ends_with_p(s: String, sfx: String) -> bool {
    let start = al_wrap((s.len() - sfx.len()));
    (if (start >= 0) { string_eq_at(s, start, sfx) } else { None })
}

/// Return true if haystack contains the literal substring.
pub fn xav_str_contains_p(hay: String, needle: String) -> bool {
    (string_find(hay, needle, 0) >= 0)
}

/// Verify that every byte in a string slice is an ASCII decimal digit (0-9).
pub fn xav_all_digits_p(s: String, i: i64, end: i64) -> bool {
    if (i >= end) {
        true
    } else {
        let cc = al_at(s, i);
        if ((cc >= 48) && (cc <= 57)) {
            xav_all_digits_p(s, al_wrap((i + 1)), end)
        } else {
            None
        }
    }
}

/// Return true if a byte is an ASCII hexadecimal digit.
pub fn xav_is_hex_char_p(cc: i64) -> bool {
    (((cc >= 48) && (cc <= 57)) || (((cc >= 97) && (cc <= 102)) || ((cc >= 65) && (cc <= 70))))
}

/// Tail-recursive hex-character check over a string range.
pub fn xav_all_hex_loop(s: String, i: i64, end: i64) -> bool {
    if (i >= end) {
        true
    } else if al_truthy(&(xav_is_hex_char_p(al_at(s, i)))) {
        xav_all_hex_loop(s, al_wrap((i + 1)), end)
    } else {
        None
    }
}

/// Return true if a non-empty string consists solely of hexadecimal digits.
pub fn xav_all_hex_p(s: String) -> bool {
    let n = s.len();
    if (n == 0) {
        None
    } else {
        xav_all_hex_loop(s, 0, n)
    }
}

/// Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
pub fn xav_hex_val(cc: i64) -> i64 {
    if ((cc >= 48) && (cc <= 57)) {
        al_wrap((cc - 48))
    } else if ((cc >= 97) && (cc <= 102)) {
        al_wrap((cc - 87))
    } else if ((cc >= 65) && (cc <= 70)) {
        al_wrap((cc - 55))
    } else {
        -1
    }
}

/// Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
pub fn xav_parse_hex_loop(s: String, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let d = xav_hex_val(al_at(s, i));
        if (d < 0) {
            None
        } else {
            xav_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))
        }
    }
}

/// Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
pub fn xav_parse_hex(s: String) -> Val {
    let s1 = if al_truthy(&(xav_str_starts_with_p(s, "0x"))) {
        (&s[2..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    };
    let n = s1.len();
    if (n == 0) {
        None
    } else {
        xav_parse_hex_loop(s1, 0, n, 0)
    }
}

/// Join a directory path and filename with a single slash separator.
pub fn xav_path_join(dir: String, name: String) -> String {
    let n = dir.len();
    if (n == 0) {
        name
    } else if (al_at(dir, al_wrap((n - 1))) == 47) {
        concat(dir, name)
    } else {
        concat(dir, "/", name)
    }
}

/// Return true if path exists and is a regular file (S_IFREG) under guarded sys-stat (failing closed on EACCES/ELOOP/FIFO).
// !caps: (!fs-ro !try)
pub fn xav_file_exists_p(path: String) -> bool {
    let sr = xa_try(
        (|| {
            sys_stat(path)
        })
    );
    let st = (if (vecp(sr) && al_eq(al_at(sr, 0), sym("ok"))) { al_at(sr, 1) } else { None });
    ((!st.is_none()) && ((nth(2, st) & 61440) == 32768))
}

/// Return true if path is an existing regular file (S_IFREG) with any execute bit set, failing closed on stat errors.
// !caps: (!fs-ro !try)
pub fn xav_executable_p(path: String) -> bool {
    let sr = xa_try(
        (|| {
            sys_stat(path)
        })
    );
    let st = (if (vecp(sr) && al_eq(al_at(sr, 0), sym("ok"))) { al_at(sr, 1) } else { None });
    ((!st.is_none()) && (((nth(2, st) & 61440) == 32768) && (!((nth(2, st) & 73) == 0))))
}

/// Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
// !caps: (!fs-ro !exec !try)
pub fn xav_resolve_tool(name: String) -> Option<String> {
    if al_truthy(&(xav_executable_p(concat("/usr/bin/", name)))) {
        concat("/usr/bin/", name)
    } else if al_truthy(&(xav_executable_p(concat("/bin/", name)))) {
        concat("/bin/", name)
    } else if al_truthy(&(xav_executable_p(concat("/usr/local/bin/", name)))) {
        concat("/usr/local/bin/", name)
    } else {
        let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac";
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
        let found = (if (nth(0, ex) == 0) { xav_trim(nth(1, ex)) } else { "" });
        if ((found.len() > 0) && al_truthy(&(xav_executable_p(found)))) {
            found
        } else {
            None
        }
    }
}

/// Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
// !caps: !exec
pub fn xav_mktemp_dir() -> (bool, String) {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; umask 077; base=\"${TMPDIR:-/tmp}\"; case \"$base\" in /*) ;; *) base=/tmp ;; esac; d=$(mktemp -d -- \"$base/xa_irv.XXXXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\""
        ],
        ""
    );
    let rc = nth(0, ex);
    let td = xav_rstrip_nl(nth(1, ex));
    if ((rc == 0) && (td.len() > 0) && (al_at(td, 0) == 47)) {
        cons(true, td)
    } else {
        cons(None, "failed to create private temporary directory")
    }
}

/// Recursively delete an absolute scratch directory after verification completes.
// !caps: !exec
pub fn xav_rm_rf(td: Option<String>) -> Val {
    if ((!td.is_none()) && (td.len() > 0) && (al_at(td, 0) == 47)) {
        sys_exec(vec!["/bin/rm", "-rf", "--", td], "")
    } else {
        None
    }
}

/// Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
// !caps: !exec
pub fn xav_run_cmd(argv: XaiStrList, label: String) -> (bool, String) {
    let res = sys_exec(argv, "");
    let rc = nth(0, res);
    let out = nth(1, res);
    let err = nth(2, res);
    if ((rc < 0) || (rc >= 128)) {
        (None, concat(label, " SIGNAL CRASH rc=", rc.to_string(), " out=", xav_trunc(out, 180), " err=", xav_trunc(err, 180)))
    } else if (!(rc == 0)) {
        (None, concat(label, " failed rc=", rc.to_string(), " out=", xav_trunc(out, 180), " err=", xav_trunc(err, 180)))
    } else {
        (true, out)
    }
}

/// Tail-recursively split a buffer on LF bytes using bytes-find-byte.
pub fn xav_split_lines_loop(s: String, i: i64, n: i64, acc: XaiStrList) -> XaiStrList {
    if (i >= n) {
        reverse(acc)
    } else {
        let nl = bytes_find_byte(s, i, 10);
        if (nl < 0) {
            reverse(cons((&s[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else {
            xav_split_lines_loop(s, al_wrap((nl + 1)), n, cons((&s[i..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Split subprocess output into a list of newline-delimited lines.
pub fn xav_split_lines(s: String) -> XaiStrList {
    xav_split_lines_loop(s, 0, s.len(), None)
}

/// Insert the entries of set `src` missing from set `dst` into `dst` (an unordered zero-allocation map-fold: the
/// union does not depend on the visiting order, so no sorted key list is built).
// local
fn xav_map_union_into(src: XaiStrSet, dst: XaiStrSet) -> XaiStrSet {
    al_map_fold((|acc: XaiStrSet, k, v| -> XaiStrSet {
        if acc.contains_key(k) {
            acc
        } else {
            map_put(acc, k, v)
        }
    }), dst, src)
}

/// Union the P1 sets, retaining either input unchanged when they already agree.
pub fn xav_map_union(a: XaiStrSet, b: XaiStrSet) -> XaiStrSet {
    if al_eq(a, b) {
        a
    } else if (a.len() == 0) {
        b
    } else if (b.len() == 0) {
        a
    } else if (a.len() < b.len()) {
        xav_map_union_into(a, b)
    } else {
        xav_map_union_into(b, a)
    }
}

/// Compare boolean sets without materializing and sorting their keys.
pub fn xav_set_eq_p<K>(a: HashMap<K, bool>, b: HashMap<K, bool>) -> bool {
    (a == b)
}

/// Encode a live rslots tag (`nil`, `'fx`, `'nfx`, `'nfx-nil`, `'uninit`, `t`, `'clob`, `'adr`) into a 3-bit code
/// `0..7`, or `-1` for any other tag (such as legacy `'alloc`, which routes to the overflow HAMT map losslessly).
/// `'clob` (code 6) marks a frame spill of a call-clobbered dead register (top of the join lattice); `'adr` (code 7)
/// marks an R2-03 address spill right below `'clob`.
// local
fn xav_rs_enc(v: Val) -> i64 {
    if v.is_none() {
        0
    } else if al_eq(v, sym("fx")) {
        1
    } else if al_eq(v, sym("nfx")) {
        2
    } else if al_eq(v, sym("nfx-nil")) {
        3
    } else if al_eq(v, sym("uninit")) {
        4
    } else if al_eq(v, true) {
        5
    } else if al_eq(v, sym("clob")) {
        6
    } else if al_eq(v, sym("adr")) {
        7
    } else {
        -1
    }
}

/// Decode a 3-bit rslots code `0..7` back to its symbolic/boolean tag.
// local
fn xav_rs_dec(c: i64) -> Val {
    match c {
        0 => {
            None
        }
        1 => {
            sym("fx")
        }
        2 => {
            sym("nfx")
        }
        3 => {
            sym("nfx-nil")
        }
        4 => {
            sym("uninit")
        }
        6 => {
            sym("clob")
        }
        7 => {
            sym("adr")
        }
        _ => {
            true
        }
    }
}

/// Replace 3-bit lane `slot` (`0..18`, bits `0..56`, leaving bits `57..60` always zero) in word `w` with code `c` (`0..7`).
// local
fn xav_rs_set_lane(w: i64, slot: i64, c: i64) -> i64 {
    let sh = al_wrap((slot * 3));
    ((w & (al_wrap((7 << (sh & 63))) ^ -1)) | al_wrap((c << (sh & 63))))
}

/// Read slot tag at rbp-relative offset `off` from compact bit-packed `rs` (`i64` for slots 0..18, or `(w0 w1 . ov)`).
pub fn xav_rs_get(rs: XaiRslotsMap, off: i64) -> Val {
    if al_eq(rs, 0) {
        None
    } else if (((off & 7) == 0) && (off <= -16)) {
        let slot = (al_wrap((-16 - off)) >> 3);
        if (slot < 19) {
            let w0 = (if numberp(rs) { rs } else { head(rs) });
            let c = ((w0 >> (al_wrap((slot * 3)) & 63)) & 7);
            if (!(c == 0)) {
                xav_rs_dec(c)
            } else if numberp(rs) {
                None
            } else {
                let ov = tail(tail(rs));
                if (ov.len() == 0) {
                    None
                } else {
                    ov.get(off)
                }
            }
        } else if numberp(rs) {
            None
        } else if (slot < 38) {
            let c = ((head(tail(rs)) >> (al_wrap((al_wrap((slot - 19)) * 3)) & 63)) & 7);
            if (!(c == 0)) {
                xav_rs_dec(c)
            } else {
                let ov = tail(tail(rs));
                if (ov.len() == 0) {
                    None
                } else {
                    ov.get(off)
                }
            }
        } else {
            let ov = tail(tail(rs));
            if (ov.len() == 0) {
                None
            } else {
                ov.get(off)
            }
        }
    } else if numberp(rs) {
        None
    } else {
        let ov = tail(tail(rs));
        if (ov.len() == 0) {
            None
        } else {
            ov.get(off)
        }
    }
}

/// Update slot tag at rbp-relative offset `off` in compact bit-packed `rs`, preserving eq when unchanged,
/// keeping slots `0..18` (`-16..-160`) as an unboxed 57-bit fixnum, slots `19..37` (`-168..-312`) in `w1`,
/// and routing deeper slots or unknown tags to the overflow HAMT map `ov`.
pub fn xav_rs_put(rs: XaiRslotsMap, off: i64, val: Val) -> XaiRslotsMap {
    let c = xav_rs_enc(val);
    if ((c >= 0) && ((off & 7) == 0) && (off <= -16) && (off >= -160)) {
        let slot = (al_wrap((-16 - off)) >> 3);
        let w0 = (if numberp(rs) { rs } else { head(rs) });
        let nw0 = xav_rs_set_lane(w0, slot, c);
        if numberp(rs) {
            if (nw0 == w0) {
                rs
            } else {
                nw0
            }
        } else {
            let w1 = head(tail(rs));
            let ov = tail(tail(rs));
            let nov = (if ((ov.len() > 0) && ov.contains_key(off)) { map_del(ov, off) } else { ov });
            if ((nw0 == w0) && al_eq(nov, ov)) {
                rs
            } else if ((w1 == 0) && (nov.len() == 0)) {
                nw0
            } else {
                cons(nw0, cons(w1, nov))
            }
        }
    } else if ((c >= 0) && ((off & 7) == 0) && (off <= -168) && (off >= -312)) {
        let slot = al_wrap(((al_wrap((-16 - off)) >> 3) - 19));
        let w0 = (if numberp(rs) { rs } else { head(rs) });
        let w1 = (if numberp(rs) { 0 } else { head(tail(rs)) });
        let ov = (if numberp(rs) { HashMap::new() } else { tail(tail(rs)) });
        let nw1 = xav_rs_set_lane(w1, slot, c);
        let nov = (if ((ov.len() > 0) && ov.contains_key(off)) { map_del(ov, off) } else { ov });
        if ((nw1 == w1) && al_eq(nov, ov)) {
            rs
        } else if ((nw1 == 0) && (nov.len() == 0)) {
            w0
        } else {
            cons(w0, cons(nw1, nov))
        }
    } else {
        let w0a = (if numberp(rs) { rs } else { head(rs) });
        let w1a = (if numberp(rs) { 0 } else { head(tail(rs)) });
        let ov = (if numberp(rs) { HashMap::new() } else { tail(tail(rs)) });
        let w0 = if (((off & 7) == 0) && (off <= -16) && (off >= -160)) {
            xav_rs_set_lane(w0a, (al_wrap((-16 - off)) >> 3), 0)
        } else {
            w0a
        };
        let w1 = if (((off & 7) == 0) && (off <= -168) && (off >= -312)) {
            xav_rs_set_lane(w1a, al_wrap(((al_wrap((-16 - off)) >> 3) - 19)), 0)
        } else {
            w1a
        };
        let oldv = (if (ov.len() == 0) { None } else { ov.get(off) });
        if ((w0 == w0a) && (w1 == w1a) && al_eq(oldv, val)) {
            rs
        } else {
            let nov = (if val.is_none() { map_del(ov, off) } else { map_put(ov, off, val) });
            if ((w1 == 0) && (nov.len() == 0)) {
                w0
            } else {
                cons(w0, cons(w1, nov))
            }
        }
    }
}

/// Delete slot tag at rbp-relative offset `off` from compact bit-packed `rs`.
pub fn xav_rs_del(rs: XaiRslotsMap, off: i64) -> XaiRslotsMap {
    if al_eq(rs, 0) {
        rs
    } else {
        xav_rs_put(rs, off, None)
    }
}

/// Join two 3-bit slot codes `ca`, `cb` using the exact `xav-rslots-merge-val` lattice.
// local
fn xav_rs_merge_code(ca: i64, cb: i64) -> i64 {
    if ((ca == 6) || (cb == 6)) {
        6
    } else if ((ca == 7) || (cb == 7)) {
        7
    } else if ((ca == 5) || (cb == 5)) {
        5
    } else if ((ca == 4) || (cb == 4)) {
        4
    } else if ((ca == 2) || (cb == 2)) {
        2
    } else if ((ca == 3) || (cb == 3)) {
        3
    } else if ((ca == 1) && (cb == 1)) {
        1
    } else {
        0
    }
}

/// Merge differing 3-bit lanes of two 57-bit fixnum slot words `wa`, `wb` (19 lanes, bounded by `sh < 57`).
// local
fn xav_rs_merge_word(wa: i64, wb: i64, diff: i64, sh: i64) -> i64 {
    if ((diff == 0) || (sh >= 57)) {
        wa
    } else if ((diff & 7) == 0) {
        xav_rs_merge_word(wa, wb, (diff >> 3), al_wrap((sh + 3)))
    } else {
        let ca = ((wa >> (sh & 63)) & 7);
        let cb = ((wb >> (sh & 63)) & 7);
        let cm = xav_rs_merge_code(ca, cb);
        let wa1 = if (cm == ca) {
            wa
        } else {
            ((wa & (al_wrap((7 << (sh & 63))) ^ -1)) | al_wrap((cm << (sh & 63))))
        };
        xav_rs_merge_word(wa1, wb, (diff >> 3), al_wrap((sh + 3)))
    }
}

/// Join stack-slot taints. A call-clobbered dead spill (`'clob`) dominates `'adr`, which dominates plain raw taint;
/// an allocation pointer survives only when both paths agree.
pub fn xav_rslots_merge_val(va: Val, vb: Val) -> Val {
    if (al_eq(va, sym("clob")) || al_eq(vb, sym("clob"))) {
        sym("clob")
    } else if (al_eq(va, sym("adr")) || al_eq(vb, sym("adr"))) {
        sym("adr")
    } else if (al_eq(va, true) || al_eq(vb, true)) {
        true
    } else if (al_eq(va, sym("alloc")) && al_eq(vb, sym("alloc"))) {
        sym("alloc")
    } else if (al_eq(va, sym("alloc")) || al_eq(vb, sym("alloc"))) {
        true
    } else if (al_eq(va, sym("uninit")) || al_eq(vb, sym("uninit"))) {
        sym("uninit")
    } else if (al_eq(va, sym("nfx")) || al_eq(vb, sym("nfx"))) {
        sym("nfx")
    } else if (al_eq(va, sym("nfx-nil")) || al_eq(vb, sym("nfx-nil"))) {
        sym("nfx-nil")
    } else if (al_eq(va, sym("fx")) && al_eq(vb, sym("fx"))) {
        sym("fx")
    } else {
        None
    }
}

/// Update only left-hand overflow slots whose taint changes in the join.
pub fn xav_rslots_merge_left(ks: XaiIntList, a: XaiRslotsOv, b: XaiRslotsOv) -> XaiRslotsOv {
    if ks.is_none() {
        a
    } else {
        let k = head(ks);
        let old = a.get(k);
        let v = xav_rslots_merge_val(old, b.get(k));
        xav_rslots_merge_left(tail(ks), (if al_eq(v, old) { a } else { (if v.is_none() { map_del(a, k) } else { map_put(a, k, v) }) }), b)
    }
}

/// Add right-only overflow slots not in `orig-a`, demoting allocation pointers that lack left-hand proof.
pub fn xav_rslots_merge_right(ks: XaiIntList, orig_a: XaiRslotsOv, acc: XaiRslotsOv, b: XaiRslotsOv) -> XaiRslotsOv {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let v = (if orig_a.contains_key(k) { None } else { xav_rslots_merge_val(None, b.get(k)) });
        xav_rslots_merge_right(tail(ks), orig_a, (if v.is_none() { acc } else { map_put(acc, k, v) }), b)
    }
}

/// Fast pointer-first equality for overflow HAMT rslots maps (zero `map-keys` sort).
// local
fn xav_rslots_ov_eq_p(a: XaiRslotsOv, b: XaiRslotsOv) -> bool {
    if al_eq(a, b) {
        true
    } else if (!(a.len() == b.len())) {
        None
    } else if (a.len() == 0) {
        true
    } else {
        al_map_fold((|ok: bool, k: i64, va| -> bool {
            (if al_truthy(&(ok)) { (b.contains_key(k) && al_eq(va, b.get(k))) } else { None })
        }), true, a)
    }
}

/// Fast O(1) equality for compact bit-packed `rslots` (1 instruction for <= 19-slot frames).
pub fn xav_rslots_eq_p(a: XaiRslotsMap, b: XaiRslotsMap) -> bool {
    if al_eq(a, b) {
        true
    } else if (numberp(a) || numberp(b)) {
        None
    } else {
        if (head(a) == head(b)) {
            if (head(tail(a)) == head(tail(b))) {
                xav_rslots_ov_eq_p(tail(tail(a)), tail(tail(b)))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Fold overflow keys `ks` into `acc` using full `(xav-rs-get a k)` / `(xav-rs-get b k)` so mixed packed+overflow slots stay canonical.
// local
fn xav_rslots_merge_ov_keys(ks: XaiIntList, a: XaiRslotsMap, b: XaiRslotsMap, acc: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let v = xav_rslots_merge_val(xav_rs_get(a, k), xav_rs_get(b, k));
        xav_rslots_merge_ov_keys(tail(ks), a, b, xav_rs_put(acc, k, v))
    }
}

/// True when any overflow key in `ks` falls in the 38-slot packed range (`-312..-16`, 8-aligned; only synthetic legacy `'alloc` slots).
// local
fn xav_rs_ov_has_packed_p(ks: XaiIntList) -> bool {
    if ks.is_none() {
        None
    } else if al_truthy(&({
        let k = head(ks);
        ((k <= -16) && ((k >= -312) && ((k & 7) == 0)))
    })) {
        true
    } else {
        xav_rs_ov_has_packed_p(tail(ks))
    }
}

/// Merge two compact bit-packed `rslots` values with zero allocation for <= 19-slot frames and shared-HAMT fast paths.
pub fn xav_rslots_merge(a: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap {
    if al_eq(a, b) {
        a
    } else if (numberp(a) && numberp(b)) {
        xav_rs_merge_word(a, b, (a ^ b), 0)
    } else {
        let w0a = (if numberp(a) { a } else { head(a) });
        let w1a = (if numberp(a) { 0 } else { head(tail(a)) });
        let ova = (if numberp(a) { HashMap::new() } else { tail(tail(a)) });
        let w0b = (if numberp(b) { b } else { head(b) });
        let w1b = (if numberp(b) { 0 } else { head(tail(b)) });
        let ovb = (if numberp(b) { HashMap::new() } else { tail(tail(b)) });
        let nw0 = (if (w0a == w0b) { w0a } else { xav_rs_merge_word(w0a, w0b, (w0a ^ w0b), 0) });
        let nw1 = (if (w1a == w1b) { w1a } else { xav_rs_merge_word(w1a, w1b, (w1a ^ w1b), 0) });
        if (al_eq(ova, ovb) || ((ova.len() == 0) && (ovb.len() == 0))) {
            if ((nw1 == 0) && (ova.len() == 0)) {
                nw0
            } else if ((!numberp(a)) && (nw0 == w0a) && (nw1 == w1a)) {
                a
            } else {
                cons(nw0, cons(nw1, ova))
            }
        } else {
            let ka = (if (ova.len() == 0) { None } else { map_keys(ova) });
            let kb = (if (ovb.len() == 0) { None } else { map_keys(ovb) });
            if (al_truthy(&(xav_rs_ov_has_packed_p(ka))) || al_truthy(&(xav_rs_ov_has_packed_p(kb)))) {
                let base = (if (nw1 == 0) { nw0 } else { cons(nw0, cons(nw1, HashMap::new())) });
                let r1 = (if ka.is_none() { base } else { xav_rslots_merge_ov_keys(ka, a, b, base) });
                let r2 = (if kb.is_none() { r1 } else { xav_rslots_merge_ov_keys(kb, a, b, r1) });
                if al_truthy(&(xav_rslots_eq_p(a, r2))) {
                    a
                } else {
                    r2
                }
            } else {
                let nov0 = (if ka.is_none() { ova } else { xav_rslots_merge_left(ka, ova, ovb) });
                let nov = (if kb.is_none() { nov0 } else { xav_rslots_merge_right(kb, ova, nov0, ovb) });
                if ((nw1 == 0) && (nov.len() == 0)) {
                    nw0
                } else if ((!numberp(a)) && (nw0 == w0a) && (nw1 == w1a) && al_eq(nov, ova)) {
                    a
                } else {
                    cons(nw0, cons(nw1, nov))
                }
            }
        }
    }
}

/// True when any slot in 57-bit word `w` (starting at `slot`, bounded to `rem` lanes) is raw (`5/6/7`) below `hi` or `'uninit` (`4`) below `lo`.
pub fn xav_rs_word_bad_p(w: i64, slot: i64, rem: i64, lo: i64, hi: i64) -> bool {
    if ((w == 0) || (rem <= 0) || (slot >= hi)) {
        None
    } else {
        let c = (w & 7);
        if ((c >= 5) || ((c == 4) && (slot < lo))) {
            true
        } else {
            xav_rs_word_bad_p((w >> 3), al_wrap((slot + 1)), al_wrap((rem - 1)), lo, hi)
        }
    }
}

/// Clear every `'fx` (code 1) 3-bit lane in 57-bit word `w` to `0` (`nil`), bounded by `sh < 57`.
pub fn xav_rs_word_drop_fx(w: i64, cur: i64, sh: i64) -> i64 {
    if ((cur == 0) || (sh >= 57)) {
        w
    } else if ((cur & 7) == 1) {
        xav_rs_word_drop_fx((w & (al_wrap((7 << (sh & 63))) ^ -1)), (cur >> 3), al_wrap((sh + 3)))
    } else {
        xav_rs_word_drop_fx(w, (cur >> 3), al_wrap((sh + 3)))
    }
}

/// Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask.
pub fn xav_nfx_p(nfx: i64, r: i64) -> bool {
    (!((nfx & xav_bit(r)) == 0))
}

/// Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
pub fn xav_nfx_set(nfx: i64, r: i64) -> i64 {
    (nfx | xav_bit(r))
}

/// Clear GPR `r`'s non-fixnum bit in the low 16 bits of `nfx`, preserving packed MUST-nil bits 16..59.
pub fn xav_nfx_clr(nfx: i64, r: i64) -> i64 {
    (nfx & (xav_bit(r) ^ -1))
}

/// Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
pub fn xav_nfx_put(nfx: i64, r: i64, flag: Val) -> i64 {
    if al_truthy(&(flag)) {
        xav_nfx_set(nfx, r)
    } else {
        xav_nfx_clr(nfx, r)
    }
}

/// Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
pub fn xav_reg_name(r: i64) -> String {
    match r {
        0 => {
            "rax"
        }
        1 => {
            "rcx"
        }
        2 => {
            "rdx"
        }
        3 => {
            "rbx"
        }
        4 => {
            "rsp"
        }
        5 => {
            "rbp"
        }
        6 => {
            "rsi"
        }
        7 => {
            "rdi"
        }
        8 => {
            "r8"
        }
        9 => {
            "r9"
        }
        10 => {
            "r10"
        }
        11 => {
            "r11"
        }
        12 => {
            "r12"
        }
        13 => {
            "r13"
        }
        14 => {
            "r14"
        }
        15 => {
            "r15"
        }
        _ => {
            concat("r?", r.to_string())
        }
    }
}

/// Normalize numeric or string IR labels into a unified map key.
pub fn xav_lbl_key(lbl: Val) -> Val {
    if numberp(lbl) {
        concat(".L#", lbl.to_string())
    } else {
        lbl
    }
}

/// Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
pub fn xav_valid_cc_p(cc: Val) -> bool {
    if (!stringp(cc)) {
        None
    } else {
        (
            (cc == "e") ||
            (
                (cc == "ne") ||
                (
                    (cc == "l") ||
                    (
                        (cc == "le") ||
                        (
                            (cc == "g") ||
                            (
                                (cc == "ge") ||
                                (
                                    (cc == "b") ||
                                    (
                                        (cc == "be") ||
                                        (
                                            (cc == "a") ||
                                            ((cc == "ae") || ((cc == "o") || ((cc == "no") || ((cc == "s") || (cc == "ns")))))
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

/// Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
/// NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!).
/// Dispatches on byte 3 after confirming the "rt_" prefix for O(1) rejection of non-trap symbols.
pub fn xav_trap_label_p(lbl: Val) -> bool {
    if (!(stringp(lbl) && (lbl.len() >= 6) && al_truthy(&(string_eq_at(lbl, 0, "rt_"))))) {
        None
    } else {
        match al_at(lbl, 3) {
            98 => {
                (
                    (lbl == "rt_b_error") ||
                    (
                        (lbl == "rt_b_error_str") ||
                        ((lbl == "rt_b_error_sb") || ((lbl == "rt_bytes_notstr") || (lbl == "rt_bad_ret")))
                    )
                )
            }
            99 => {
                ((lbl == "rt_cap_err") || (lbl == "rt_contract_err"))
            }
            100 => {
                (lbl == "rt_div_zero")
            }
            101 => {
                if al_truthy(&(string_eq_at(lbl, 0, "rt_err_"))) {
                    (!(lbl == "rt_err_i64_msg"))
                } else {
                    None
                }
            }
            102 => {
                ((lbl == "rt_fatal") || (lbl == "rt_fx_ovf"))
            }
            103 => {
                (lbl == "rt_gc_oom")
            }
            105 => {
                (lbl == "rt_io_err")
            }
            111 => {
                ((lbl == "rt_oom") || (lbl == "rt_oob_err"))
            }
            112 => {
                (lbl == "rt_prim_oob")
            }
            115 => {
                al_or(
                    string_eq_at(lbl, 0, "rt_sb_unwind"),
                    || (
                        (lbl == "rt_sandbox_fuel_err") ||
                        (
                            (lbl == "rt_sandbox_mem_err") ||
                            (
                                (lbl == "rt_sandbox_stack_err") ||
                                (
                                    (lbl == "rt_sb_stack_err") ||
                                    (
                                        (lbl == "rt_sb_cap_err") ||
                                        (
                                            (lbl == "rt_sb_bad_lim") ||
                                            (
                                                (lbl == "rt_sb_bad_arity") ||
                                                (
                                                    (lbl == "rt_sb_fn_notstr") ||
                                                    (
                                                        (lbl == "rt_sb_nested_err") ||
                                                        (
                                                            (lbl == "rt_sb_nested_sb_err") ||
                                                            ((lbl == "rt_sb_nested_try_err") || (lbl == "rt_sb_do_longjmp"))
                                                        )
                                                    )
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
            116 => {
                (lbl == "rt_type_err")
            }
            117 => {
                (lbl == "rt_unwind_return")
            }
            _ => {
                None
            }
        }
    }
}

/// O(1) byte-dispatched check for variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
pub fn xav_rt_variadic_name_p(lbl: String) -> bool {
    if (!((lbl.len() >= 8) && al_truthy(&(string_eq_at(lbl, 0, "rt_b_"))))) {
        None
    } else {
        match al_at(lbl, 5) {
            97 => {
                ((lbl == "rt_b_append") || ((lbl == "rt_b_apply") || (lbl == "rt_b_add")))
            }
            101 => {
                (lbl == "rt_b_error")
            }
            102 => {
                ((lbl == "rt_b_funcall") || (lbl == "rt_b_fx_sub_v"))
            }
            108 => {
                (lbl == "rt_b_list")
            }
            109 => {
                ((lbl == "rt_b_mul") || (lbl == "rt_b_map_new"))
            }
            112 => {
                ((lbl == "rt_b_print") || (lbl == "rt_b_print_err"))
            }
            115 => {
                ((lbl == "rt_b_string_append") || (lbl == "rt_b_sub"))
            }
            118 => {
                (lbl == "rt_b_vec")
            }
            120 => {
                (
                    (lbl == "rt_b_xa_jit_sandbox") ||
                    ((lbl == "rt_b_xa_jit_sandbox_stats") || (lbl == "rt_b_xa_jit_sandbox_isolated"))
                )
            }
            _ => {
                None
            }
        }
    }
}

/// Populate a HAMT membership set from a list of keys via checked higher-order fold.
pub fn xav_build_set_loop<K>(xs: Vec<K>, m: HashMap<K, bool>) -> HashMap<K, bool> {
    xav_list_fold((|acc: HashMap<K, bool>, x: K| -> HashMap<K, bool> {
        map_put(acc, x, true)
    }), m, xs)
}

/// Map a list of keys to a shared value via checked higher-order fold.
pub fn xav_build_mask_map_loop<K, V>(xs: Vec<K>, mask: V, m: HashMap<K, V>) -> HashMap<K, V> {
    xav_list_fold((|acc: HashMap<K, V>, x: K| -> HashMap<K, V> {
        map_put(acc, x, mask)
    }), m, xs)
}

/// Identifies runtime calls whose result in `rax` is raw/unboxed or undefined/clobbered (never a valid GC-traced
/// Alien `val`): integer/u64/bool unboxers and probes, float/vector-scratch helpers returning in `xmm0` or frame
/// scratch, void helpers, and raw/void-returning `rt_ffi_*` helpers.
pub fn xav_rt_i64_unbox_p(tgt: Val) -> Val {
    if (tgt == "rt_val_to_i64") {
        true
    } else {
        if (tgt == "rt_val_to_raw_i64") {
            true
        } else {
            if (tgt == "rt_w1d_val_to_low_u64") {
                true
            } else {
                if (tgt == "rt_w1d_in_nursery") {
                    true
                } else {
                    if (tgt == "rt_w1d_strbuf_writable") {
                        true
                    } else {
                        if (tgt == "rt_w1d_vec_writable") {
                            true
                        } else {
                            if (tgt == "rt_w1f_u8_copy_fast") {
                                true
                            } else {
                                if (tgt == "rt_x64_u8_copy_fast") {
                                    true
                                } else {
                                    if (tgt == "rt_x64_u8_copy_avx512") {
                                        true
                                    } else {
                                        if (tgt == "rt_w1d_hash_seed") {
                                            true
                                        } else {
                                            if (tgt == "rt_b_i64_bit_raw") {
                                                true
                                            } else {
                                                if (tgt == "rt_cmp") {
                                                    true
                                                } else {
                                                    if (tgt == "rt_cmp_i") {
                                                        true
                                                    } else {
                                                        if (tgt == "rt_equal_bool") {
                                                            true
                                                        } else {
                                                            if (tgt == "rt_f32_to_f16") {
                                                                true
                                                            } else {
                                                                if (tgt == "rt_f64_unbox") {
                                                                    true
                                                                } else {
                                                                    if (tgt == "rt_f64_from_i64_u") {
                                                                        true
                                                                    } else {
                                                                        if (tgt == "rt_f64_both") {
                                                                            true
                                                                        } else {
                                                                            if (tgt == "rt_f16_to_f32") {
                                                                                true
                                                                            } else {
                                                                                if (tgt == "rt_b_f64_vec_sum_u") {
                                                                                    true
                                                                                } else {
                                                                                    if (tgt == "rt_b_f64_vec_dot_u") {
                                                                                        true
                                                                                    } else {
                                                                                        if (tgt == "rt_ext_bytes_f32_dot_at_u") {
                                                                                            true
                                                                                        } else {
                                                                                            if (tgt == "rt_ext_bytes_f32_l2_at_u") {
                                                                                                true
                                                                                            } else {
                                                                                                if (tgt == "rt_fma_soft_f64") {
                                                                                                    true
                                                                                                } else {
                                                                                                    if (tgt == "rt_fma_soft_f32") {
                                                                                                        true
                                                                                                    } else {
                                                                                                        if (tgt == "rt_fmsub_soft_f64") {
                                                                                                            true
                                                                                                        } else {
                                                                                                            if (tgt == "rt_fmsub_soft_f32") {
                                                                                                                true
                                                                                                            } else {
                                                                                                                if (tgt == "rt_soft_f64_floor") {
                                                                                                                    true
                                                                                                                } else {
                                                                                                                    if (tgt == "rt_soft_f64_ceil") {
                                                                                                                        true
                                                                                                                    } else {
                                                                                                                        if (tgt == "rt_soft_f64_trunc") {
                                                                                                                            true
                                                                                                                        } else {
                                                                                                                            if (tgt == "rt_soft_f64_round") {
                                                                                                                                true
                                                                                                                            } else {
                                                                                                                                if (tgt == "rt_rem_slot") {
                                                                                                                                    true
                                                                                                                                } else {
                                                                                                                                    if (tgt == "rt_arena_enter") {
                                                                                                                                        true
                                                                                                                                    } else {
                                                                                                                                        if (tgt == "rt_arena_unwind_to") {
                                                                                                                                            true
                                                                                                                                        } else {
                                                                                                                                            if (tgt == "rt_arena_unwind_to_depth") {
                                                                                                                                                true
                                                                                                                                            } else {
                                                                                                                                                if (tgt == "rt_arena_exit_mv") {
                                                                                                                                                    true
                                                                                                                                                } else {
                                                                                                                                                    if (tgt == "rt_sandbox_tick") {
                                                                                                                                                        true
                                                                                                                                                    } else {
                                                                                                                                                        if (tgt == "rt_ffi_f64_dot_ptr_u") {
                                                                                                                                                            true
                                                                                                                                                        } else {
                                                                                                                                                            if (tgt == "rt_ffi_read_f64_u") {
                                                                                                                                                                true
                                                                                                                                                            } else {
                                                                                                                                                                if (tgt == "rt_ffi_read_f32_u") {
                                                                                                                                                                    true
                                                                                                                                                                } else {
                                                                                                                                                                    if (tgt == "rt_ffi_cleanup_pop_one") {
                                                                                                                                                                        true
                                                                                                                                                                    } else {
                                                                                                                                                                        if (tgt == "rt_ffi_cleanup_unwind") {
                                                                                                                                                                            true
                                                                                                                                                                        } else {
                                                                                                                                                                            if (tgt == "rt_ffi_set_last_err") {
                                                                                                                                                                                true
                                                                                                                                                                            } else {
                                                                                                                                                                                if (tgt == "rt_ffi_clear_last_err") {
                                                                                                                                                                                    true
                                                                                                                                                                                } else {
                                                                                                                                                                                    if (tgt == "rt_ffi_set_last_err_val") {
                                                                                                                                                                                        true
                                                                                                                                                                                    } else {
                                                                                                                                                                                        if (tgt == "rt_ffi_set_last_err_val_h") {
                                                                                                                                                                                            true
                                                                                                                                                                                        } else {
                                                                                                                                                                                            al_or(
                                                                                                                                                                                                (if stringp(tgt) { string_eq_at(tgt, 0, "rt_ffi_val_to_") } else { None }),
                                                                                                                                                                                                || (xav_amir_vec_scratch_size(tgt) > 0)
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

/// Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
pub fn xav_rt_strict_noalloc_set() -> XaiStrSet {
    xav_build_set_loop(vec![
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_cadr",
        "rt_b_cddr",
        "rt_b_caar",
        "rt_b_cdar",
        "rt_b_null",
        "rt_b_not",
        "rt_b_pairp",
        "rt_b_symbolp",
        "rt_b_stringp",
        "rt_b_numberp",
        "rt_b_vecp",
        "rt_b_mapp",
        "rt_b_slicep",
        "rt_b_pidp",
        "rt_b_f64p",
        "rt_b_i64_vecp",
        "rt_b_f64_vecp",
        "rt_b_f32_vecp",
        "rt_b_i32_vecp",
        "rt_b_u8_vecp",
        "rt_b_functionp",
        "rt_b_futurep",
        "rt_b_string_length",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_b_slice_len",
        "rt_b_i64_vec_len",
        "rt_b_f64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_u8_vec_len",
        "rt_b_len",
        "rt_b_length",
        "rt_b_char_code",
        "rt_b_char_code_at",
        "rt_b_eq",
        "rt_b_equal",
        "rt_equal_bool",
        "rt_cmp",
        "rt_cmp_i",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_sub_v",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod",
        "rt_b_fx_lt",
        "rt_b_fx_gt",
        "rt_b_fx_le",
        "rt_b_fx_ge",
        "rt_b_fx_eq",
        "rt_b_lt",
        "rt_b_le",
        "rt_b_gt",
        "rt_b_ge",
        "rt_b_num_eq",
        "rt_b_fxand",
        "rt_b_fxor",
        "rt_b_fxxor",
        "rt_b_fxshl",
        "rt_b_fxshr",
        "rt_b_bytes_skip_ws",
        "rt_b_bytes_scan_atom",
        "rt_b_bytes_find_byte",
        "rt_b_bytes_u32_at",
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_fxmulhi",
        "rt_w1d_val_to_low_u64",
        "rt_b_u64_add_carry",
        "rt_b_u64_sub_borrow",
        "rt_b_u64_eq",
        "rt_b_u64_lt",
        "rt_b_u64_le",
        "rt_b_u64_gt",
        "rt_b_u64_ge",
        "rt_b_i64_bit_raw",
        "rt_b_i64_popcnt",
        "rt_b_i64_ctz",
        "rt_b_i64_clz",
        "rt_b_bytes_byte",
        "rt_b_bytes_find_non_ascii",
        "rt_b_bytes_find_byte_in",
        "rt_b_crc32_ieee_str",
        "rt_b_crc32_ieee_u8_vec",
        "rt_b_adler32_update",
        "rt_b_adler32_combine",
        "rt_ext_bytes_len",
        "rt_ext_bytes_u8_at",
        "rt_ext_bytes_u16_at",
        "rt_ext_bytes_u32_at",
        "rt_ext_bytes_eq",
        "rt_ext_bytes_eq_str_at",
        "rt_ext_bytes_cmp_str_range",
        "rt_ext_bytes_crc32c",
        "rt_ext_bytes_f32_dot_at_u",
        "rt_ext_bytes_f32_l2_at_u",
        "rt_mut_bytes_len",
        "rt_mut_bytes_u8_at",
        "rt_mut_bytes_u16_at",
        "rt_mut_bytes_u32_at",
        "rt_mut_bytes_set_u8",
        "rt_mut_bytes_set_u16",
        "rt_mut_bytes_set_u32",
        "rt_mut_bytes_set_i64",
        "rt_mut_bytes_fill",
        "rt_mut_bytes_copy_from",
        "rt_mut_bytes_swizzle4",
        "rt_mut_bytes_color_conv",
        "rt_mut_bytes_png_unfilter",
        "rt_mut_bytes_yuv420_to_rgba",
        "rt_b_bytes_find_json_special",
        "rt_b_bytes_skip_json_ws",
        "rt_b_bytes_find_html_special",
        "rt_fma_soft_f64",
        "rt_fma_soft_f32",
        "rt_fmsub_soft_f64",
        "rt_fmsub_soft_f32",
        "rt_w1d_strbuf_writable",
        "rt_w1d_in_nursery",
        "rt_w1d_vec_writable",
        "rt_w1d_hash_seed",
        "rt_x64_wr_slow",
        "rt_w1f_u8_copy_fast",
        "rt_x64_u8_copy_fast",
        "rt_x64_u8_copy_avx512",
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_u16_at",
        "rt_b_u8_vec_u32_at",
        "rt_b_u8_vec_u56_at",
        "rt_b_u8_vec_find",
        "rt_b_u8_vec_sum",
        "rt_b_nth",
        "rt_b_assoc",
        "rt_b_member",
        "rt_b_f64_vec_sum_u",
        "rt_b_f64_vec_dot_u",
        "rt_b_map_get",
        "rt_b_map_has",
        "rt_b_map_get_raw",
        "rt_b_map_has_raw",
        "rt_b_map_get_sym_raw",
        "rt_b_map_has_sym_raw",
        "rt_b_map_get_id_sub",
        "rt_b_map_get_str_sub",
        "rt_map_get_str_range",
        "rt_b_string_eq_at",
        "rt_b_string_find",
        "rt_b_slice_ref",
        "rt_b_slice_eq",
        "rt_str_range_eq",
        "rt_b_f64_eq",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_f64_unbox",
        "rt_f64_from_i64_u",
        "rt_f64_both",
        "rt_big_cmp_abs",
        "rt_crc32c_hw",
        "rt_el_core",
        "rt_ryu_ent_mv",
        "rt_slice_chk",
        "rt_sha256_blocks_shani",
        "rt_sha1_blocks_shani",
        "rt_ffi_find_json_special",
        "rt_ffi_skip_json_ws",
        "rt_ffi_span_eq",
        "rt_ffi_memeq",
        "rt_ffi_copy_at",
        "rt_ffi_memcpy",
        "rt_ffi_memset",
        "rt_ffi_read_u8",
        "rt_ffi_write_u8",
        "rt_ffi_read_i64_fx",
        "rt_ffi_read_i32",
        "rt_ffi_read_u32",
        "rt_ffi_write_i32",
        "rt_ffi_read_u16",
        "rt_ffi_write_u16",
        "rt_ffi_write_i64",
        "rt_ffi_write_f64",
        "rt_ffi_write_f32",
        "rt_ffi_read_f64_u",
        "rt_ffi_read_f32_u",
        "rt_ffi_write_f64_u",
        "rt_ffi_write_f32_u",
        "rt_ffi_err_int_ovf",
        "rt_ffi_read_u32_be",
        "rt_ffi_write_u32_be",
        "rt_ffi_write_u64_be",
        "rt_ffi_f64_dot_ptr_u",
        "rt_ffi_scan_copy_json_str",
        "rt_ffi_parse_i64_to",
        "rt_ffi_parse_f64_to",
        "rt_ffi_zc_aes128_gcm_seal",
        "rt_ffi_zc_aes128_gcm_open",
        "rt_ffi_zc_aes128_gcm_open_noclobb",
        "rt_ffi_zc_aes256_gcm_seal",
        "rt_ffi_zc_aes256_gcm_open",
        "rt_ffi_zc_aes256_gcm_open_noclobb",
        "rt_ffi_zc_chacha20_poly1305_seal",
        "rt_ffi_zc_chacha20_poly1305_open",
        "rt_ffi_zc_chacha20_poly1305_open_noclobb",
        "rt_ffi_zc_sha256",
        "rt_ffi_zc_hmac_sha256",
        "rt_ffi_zc_hmac_sha256_trunc",
        "rt_ffi_zc_aes128_ecb_block",
        "rt_ffi_zc_aes256_ecb_block",
        "rt_ffi_zc_chacha20_block",
        "rt_ffi_zc_chacha20_hp_mask",
        "rt_ffi_zc_chacha20_xor",
        "rt_ffi_zc_aes128_ecb_ctx_init",
        "rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
        "rt_ffi_zc_aes128_ecb_ctx_hp_mask",
        "rt_ffi_zc_aes128_ecb_ctx_wipe",
        "rt_ffi_zc_aes256_ecb_ctx_init",
        "rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
        "rt_ffi_zc_aes256_ecb_ctx_hp_mask",
        "rt_ffi_zc_aes256_ecb_ctx_wipe",
        "rt_ffi_zc_aes128_gcm_ctx_init",
        "rt_ffi_zc_aes128_gcm_ctx_seal",
        "rt_ffi_zc_aes128_gcm_ctx_open",
        "rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
        "rt_ffi_zc_aes128_gcm_ctx_wipe",
        "rt_ffi_zc_aes256_gcm_ctx_init",
        "rt_ffi_zc_aes256_gcm_ctx_seal",
        "rt_ffi_zc_aes256_gcm_ctx_open",
        "rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
        "rt_ffi_zc_aes256_gcm_ctx_wipe",
        "rt_ffi_zc_hkdf_sha256_extract",
        "rt_ffi_zc_hkdf_sha256_expand",
        "rt_ffi_zc_hkdf_sha256_expand_label",
        "rt_b_secret_slot_aes128_hp_mask5",
        "rt_ffi_read_leb128_to",
        "rt_ffi_read_zigzag_to",
        "rt_ffi_read_zigzag_array",
        "rt_ffi_write_i64_dec",
        "rt_ffi_write_leb128",
        "rt_ffi_write_zigzag",
        "rt_ffi_write_zigzag_from",
        "rt_ffi_write_zigzag_array",
        "rt_ffi_crc32",
        "rt_ffi_crc32c",
        "rt_ffi_find_byte",
        "rt_ffi_write_i32_vec",
        "rt_val_to_i64",
        "rt_val_to_raw_i64",
        "rt_rem_slot",
        "rt_cell_set",
        "rt_sandbox_tick",
        "rt_sb_chk_cap",
        "rt_tail_guard_chk",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_fma_soft_f64",
        "rt_fma_soft_f32",
        "rt_fmsub_soft_f64",
        "rt_fmsub_soft_f32",
        "rt_fma_soft_v2f64",
        "rt_fma_soft_v4f32",
        "rt_f16_to_f32",
        "rt_f32_to_f16",
        "rt_f16_widen_v",
        "rt_f16_narrow_v",
        "rt_soft_f64_floor",
        "rt_soft_f64_ceil",
        "rt_soft_f64_trunc",
        "rt_soft_f64_round"
    ], HashMap::new())
}

/// Decode an uncounted no-heap-regs `[rbp - 8]` tag `0x5A5A5A00 | (q12 << 4) | q13` into its 8-bit `(q12<<4)|q13`
/// payload (with `q12`/`q13` in `{0, 2..6}`, at least one non-zero and distinct), or `0` for any other immediate.
pub fn xav_amir_nhr_hdr_meta(imm: i64) -> i64 {
    if (!((imm >> 8) == 5921370)) {
        0
    } else {
        let q12 = ((imm >> 4) & 15);
        let q13 = (imm & 15);
        let ok12 = ((q12 == 0) || ((q12 >= 2) && (q12 <= 6)));
        let ok13 = ((q13 == 0) || ((q13 >= 2) && (q13 <= 6)));
        if (al_truthy(&(ok12)) &&
            al_truthy(&(ok13)) &&
            ((q12 > 0) || (q13 > 0)) &&
            ((q12 == 0) || (q13 == 0) || (!(q12 == q13)))) {
            (imm & 255)
        } else {
            0
        }
    }
}

/// Leaf rt_* helpers proven by x86-64 disassembly to ONLY write rax(0) on all returning paths (preserve all other GPRs and all XMM0..15).
pub fn xav_rt_rax_only_set() -> XaiStrSet {
    xav_build_set_loop(vec![
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_map_len",
        "rt_b_string_length",
        "rt_b_char_code",
        "rt_sb_chk_cap"
    ], HashMap::new())
}

/// Leaf rt_* helpers proven by x86-64 disassembly to clobber only (rax, rcx, rdx, rsi) and preserve rdi, r8..r11, and XMM0..15.
pub fn xav_rt_cca_preserve_set() -> XaiStrSet {
    xav_build_set_loop(vec!["rt_b_char_code_at"], HashMap::new())
}

/// Audited allowlist of rt_* helpers proven XMM/YMM-clean (zero XMM/YMM writes, zero vzeroupper, zero GC or indirect calls
/// across all returning paths in x86-64 templates). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map fails
/// closed and clobbers ALL xmm0..15 (65535).
pub fn xav_rt_xmm_preserve_set() -> XaiStrSet {
    xav_build_set_loop(vec![
        "rt_rem_slot",
        "rt_val_to_i64",
        "rt_val_to_raw_i64",
        "rt_slice_chk",
        "rt_sandbox_tick",
        "rt_sb_chk_cap",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_sub_v",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod",
        "rt_b_fx_lt",
        "rt_b_fx_gt",
        "rt_b_fx_le",
        "rt_b_fx_ge",
        "rt_b_fx_eq",
        "rt_b_fxand",
        "rt_b_fxor",
        "rt_b_fxxor",
        "rt_b_fxshl",
        "rt_b_fxshr",
        "rt_b_eq",
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_cadr",
        "rt_b_cddr",
        "rt_b_caar",
        "rt_b_cdar",
        "rt_b_nth",
        "rt_b_null",
        "rt_b_not",
        "rt_b_pairp",
        "rt_b_symbolp",
        "rt_b_stringp",
        "rt_b_numberp",
        "rt_b_vecp",
        "rt_b_mapp",
        "rt_b_slicep",
        "rt_b_pidp",
        "rt_b_f64p",
        "rt_b_i64_vecp",
        "rt_b_f64_vecp",
        "rt_b_f32_vecp",
        "rt_b_i32_vecp",
        "rt_b_u8_vecp",
        "rt_b_functionp",
        "rt_b_futurep",
        "rt_b_len",
        "rt_b_length",
        "rt_b_string_length",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_b_slice_len",
        "rt_b_i64_vec_len",
        "rt_b_f64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_u8_vec_len",
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_u16_at",
        "rt_b_u8_vec_u32_at",
        "rt_b_u8_vec_u56_at",
        "rt_b_u8_vec_sum",
        "rt_b_char_code",
        "rt_b_char_code_at",
        "rt_b_slice_ref",
        "rt_b_symbol_to_string",
        "rt_b_bytes_byte",
        "rt_b_bytes_u32_at",
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_fxmulhi",
        "rt_w1d_val_to_low_u64",
        "rt_b_u64_add_carry",
        "rt_b_u64_sub_borrow",
        "rt_b_u64_eq",
        "rt_b_u64_lt",
        "rt_b_u64_le",
        "rt_b_u64_gt",
        "rt_b_u64_ge",
        "rt_b_i64_bit_raw",
        "rt_b_i64_popcnt",
        "rt_b_i64_ctz",
        "rt_b_i64_clz",
        "rt_w1d_strbuf_writable",
        "rt_b_bytes_write_file",
        "rt_b_make_map",
        "rt_b_map_get_id_sub",
        "rt_b_write_file",
        "rt_b_write_stdout",
        "rt_b_print_str",
        "rt_b_print_err_str",
        "rt_b_error_str",
        "rt_b_append_file",
        "rt_b_write_elf_raw",
        "rt_b_cli_args",
        "rt_b_sys_mkdir",
        "rt_b_sys_rename",
        "rt_b_sys_unlink",
        "rt_b_unix_accept",
        "rt_b_unix_close",
        "rt_b_unix_connect",
        "rt_b_unix_listen",
        "rt_b_unix_write",
        "rt_b_unix_write_bounded",
        "rt_b_proc_write",
        "rt_b_proc_wait"
    ], HashMap::new())
}

/// Audited partial XMM clobber masks for non-vzeroupper rt_* helpers whose x86-64 disassembly touches a bounded
/// subset of XMM registers. Any routine that executes vzeroupper (clobbering upper YMM0..15) is omitted so it
/// fails closed to 65535.
pub fn xav_rt_xmm_partial_map() -> XaiStrIntMap {
    let __th_1 = HashMap::new();
    let __th_2 = xav_build_mask_map_loop(vec!["rt_b_string_ref"], 1, __th_1);
    let __th_3 = xav_build_mask_map_loop(vec!["rt_cmp", "rt_cmp_i", "rt_b_lt", "rt_b_gt", "rt_b_le", "rt_b_ge", "rt_b_num_eq"], 3, __th_2);
    let __th_4 = xav_build_mask_map_loop(vec![
        "rt_b_f64_i64",
        "rt_b_f64_sqrt",
        "rt_b_f64_to_int",
        "rt_b_f64_to_str",
        "rt_b_f64_vec_from_list",
        "rt_b_print",
        "rt_b_print_err",
        "rt_b_at",
        "rt_b_format_sexp"
    ], 15, __th_3);
    let __th_5 = xav_build_mask_map_loop(vec![
        "rt_b_f64",
        "rt_b_f64_add",
        "rt_b_f64_sub",
        "rt_b_f64_mul",
        "rt_b_f64_div",
        "rt_b_f64_floor",
        "rt_b_f64_ceil",
        "rt_b_f64_trunc",
        "rt_b_f64_eq",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_b_int",
        "rt_b_f64_vec_set",
        "rt_fbip_f64_vec_set"
    ], 32783, __th_4);
    xav_build_mask_map_loop(vec!["rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"], 32767, __th_5)
}

/// Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
pub fn xav_make_rt_tables() -> Vec<Val> {
    vec![
        xav_rt_strict_noalloc_set(),
        xav_rt_rax_only_set(),
        xav_rt_cca_preserve_set(),
        xav_rt_xmm_preserve_set(),
        xav_rt_xmm_partial_map()
    ]
}

/// Fallback k-step walk for legacy list-shaped runtime tables.
// local
fn xav_rt_tbl_list(rt_tbls: Val, k: i64, dflt: Val) -> Val {
    if (!pairp(rt_tbls)) {
        dflt
    } else if (k <= 0) {
        head(rt_tbls)
    } else {
        xav_rt_tbl_list(tail(rt_tbls), al_wrap((k - 1)), dflt)
    }
}

/// Slot `k` of the runtime tables record (O(1) on vec `tbls`, k-step walk on legacy list `rt-tbls`), or `dflt`.
pub fn xav_rt_tbl(rt_tbls: Val, k: i64, dflt: Val) -> Val {
    if vecp(rt_tbls) {
        if ((k >= 0) && (k < rt_tbls.len())) {
            al_at(rt_tbls, k)
        } else {
            dflt
        }
    } else {
        xav_rt_tbl_list(rt_tbls, k, dflt)
    }
}

/// Return true if `fn-name` is in `mir-nhr` (O(1) cached slot 18 on per-fn vec `rt-tbls`, else map lookup).
pub fn xav_rt_in_nhr_p(rt_tbls: Val, fn_name: String) -> bool {
    if (vecp(rt_tbls) && (rt_tbls.len() >= 22)) {
        al_at(rt_tbls, 18)
    } else {
        let mnhr = xav_rt_tbl(rt_tbls, 5, None);
        ((!mnhr.is_none()) && mnhr.contains_key(fn_name))
    }
}

/// Return true if `fn-name` is a bound AIR-L `raw-mv` function (O(1) cached slot 19 on per-fn vec `rt-tbls`).
pub fn xav_rt_in_raw_mv_p(rt_tbls: Val, fn_name: String) -> bool {
    if (vecp(rt_tbls) && (rt_tbls.len() >= 22)) {
        al_at(rt_tbls, 19)
    } else {
        let rm = xav_rt_tbl(rt_tbls, 16, None);
        ((!rm.is_none()) && rm.contains_key(fn_name))
    }
}

/// Return true if `fn-name` is in `mir-ipra` (O(1) cached slot 21 on per-fn vec `rt-tbls`).
pub fn xav_rt_in_ipra_p(rt_tbls: Val, fn_name: String) -> bool {
    if (vecp(rt_tbls) && (rt_tbls.len() >= 22)) {
        al_at(rt_tbls, 21)
    } else {
        let mp = xav_rt_tbl(rt_tbls, 13, None);
        ((!mp.is_none()) && mp.contains_key(fn_name))
    }
}

/// Convert a register index 0..15 into its single-bit 16-bit mask.
pub fn xav_bit(r: i64) -> i64 {
    al_wrap((1 << (r & 63)))
}

/// Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
pub fn xav_norm_callee_fn(lbl: Val) -> Val {
    if (stringp(lbl) && al_truthy(&(xav_str_ends_with_p(lbl, "$u")))) {
        (&lbl[0..al_wrap((lbl.len() - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        lbl
    }
}

/// True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
/// forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
pub fn xav_mv_user_call_p(lbl: Val) -> bool {
    (
        lbl.is_none() ||
        (
            (lbl == "rt_call_clo") ||
            (
                (lbl == "rt_b_apply") ||
                ((lbl == "rt_b_funcall") || (!(al_truthy(&(xav_str_starts_with_p(lbl, "rt_"))))))
            )
        )
    )
}

/// Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
pub fn xav_call_clobber_masks(lbl: Val, rt_tbls: Val, fn_mv_min: XaiStrIntMap) -> (i64, i64, i64, i64) {
    let rax_only = (if vecp(rt_tbls) { al_at(rt_tbls, 1) } else { nth(1, rt_tbls) });
    let cca_set = (if vecp(rt_tbls) { al_at(rt_tbls, 2) } else { nth(2, rt_tbls) });
    let xmm_pres = (if vecp(rt_tbls) { al_at(rt_tbls, 3) } else { nth(3, rt_tbls) });
    let xmm_part = (if vecp(rt_tbls) { al_at(rt_tbls, 4) } else { nth(4, rt_tbls) });
    if al_truthy(&(xav_mv_user_call_p(lbl))) {
        let is_f64abi = (if stringp(lbl) { xav_str_ends_with_p(lbl, "$f64") } else { None });
        let mvn0 = if ((!lbl.is_none()) && (!(al_truthy(&(xav_str_starts_with_p(lbl, "rt_")))))) {
            al_map_get_or(fn_mv_min, xav_norm_callee_fn(lbl), 1)
        } else {
            1
        };
        let mvn = (if (mvn0 > 4) { 1 } else { mvn0 });
        let gclr = (if (mvn >= 4) { 263 } else { (if (mvn == 3) { 7 } else { (if (mvn == 2) { 5 } else { 1 }) }) });
        let gset = (4038 & (gclr ^ 65535));
        if al_truthy(&(is_f64abi)) {
            (4039, 0, 65534, 1)
        } else {
            (gset, gclr, 65535, 0)
        }
    } else if (lbl == "rt_apply_tp") {
        (3014, 1025, 65535, 0)
    } else if (lbl == "rt_x64_wr_slow") {
        (2048, 1024, 0, 0)
    } else if rax_only.contains_key(lbl) {
        (0, 1, 0, 0)
    } else if cca_set.contains_key(lbl) {
        (70, 1, 0, 0)
    } else if xmm_pres.contains_key(lbl) {
        (4038, 1, 0, 0)
    } else if xmm_part.contains_key(lbl) {
        (4038, 1, xmm_part.get(lbl), 0)
    } else if (xav_amir_vec_scratch_size(lbl) > 0) {
        (4038, 65537, 65535, 0)
    } else {
        (4038, 1, 65535, 0)
    }
}

/// Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15 (an exact fixnum, never an f64).
pub fn xav_reg_ok_p(x: Val) -> bool {
    (if al_truthy(&(fixnump(x))) { ((x >= 0) && (x <= 15)) } else { None })
}

/// Check that a displacement or immediate is an exact integer (never an f64) fitting in a signed 32-bit integer.
pub fn xav_i32_ok_p(x: Val) -> bool {
    (if al_truthy(&(fixnump(x))) { ((x >= -2147483648) && (x <= 2147483647)) } else { None })
}

/// Check that a 64-bit immediate is an exact integer (never an f64) within signed/unsigned 64-bit bounds.
pub fn xav_i64_ok_p(x: Val) -> bool {
    (numberp(x) && ((!f64p(x)) && ((x >= -9223372036854775808) && (x <= 18446744073709551615i128))))
}

/// Check exact arity and register/immediate classes for the W13-D numeric MIR forms.
pub fn xav_check_fpx_inst(ins: Val, fn_name: String, idx: i64, op: i64, alen: i64) -> Option<String> {
    let s = xav_i2(ins);
    let u = xav_i3(ins);
    let ok = if al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) {
        {
            match op {
                215 | 216 => {
                    if (alen == 4) {
                        (if al_truthy(&(xav_reg_ok_p(s))) { xav_reg_ok_p(u) } else { None })
                    } else {
                        None
                    }
                }
                220 => {
                    if (alen == 3) {
                        (if al_truthy(&(fixnump(s))) { ((s >= 0) && (s <= 255)) } else { None })
                    } else {
                        None
                    }
                }
                221 | 223 => {
                    if (alen == 4) {
                        if al_truthy(&(xav_reg_ok_p(s))) {
                            (if al_truthy(&(fixnump(u))) { ((u >= 0) && (u <= 255)) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
                226 => {
                    if (alen == 4) {
                        if al_truthy(&(xav_reg_ok_p(s))) {
                            (if al_truthy(&(fixnump(u))) { (u == 0) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
                _ => {
                    (if (alen == 3) { xav_reg_ok_p(s) } else { None })
                }
            }
        }
    } else {
        None
    };
    if al_truthy(&(ok)) {
        None
    } else {
        concat(fn_name, "@", idx.to_string(), ": invalid numeric SIMD operand in op ", op.to_string())
    }
}

/// Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
pub fn xav_lbl_operand_ok_p(x: Val) -> bool {
    ((stringp(x) && (x.len() > 0)) || numberp(x))
}

/// Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
pub fn xav_check_inst_bounds<V>(ins: Val, fn_name: String, idx: i64, local_lbls: HashMap<String, V>, fn_entries: XaiStrSet) -> Val {
    if (!pairp(ins)) {
        concat(fn_name, "@", idx.to_string(), ": instruction is not a list")
    } else {
        let op = head(ins);
        let alen = xav_list_len(ins);
        if ((!numberp(op)) || (op < 0) || ((op > 139) && (!(op == 142)))) {
            concat(fn_name, "@", idx.to_string(), ": opcode out of range 0..139 (or 142): ", op.to_string())
        } else {
            match op {
                0 => {
                    if (!((alen == 2) && al_truthy(&(xav_lbl_operand_ok_p(nth(1, ins)))))) {
                        concat(fn_name, "@", idx.to_string(), ": malformed label inst")
                    } else {
                        let lbl = nth(1, ins);
                        if (stringp(lbl) && al_truthy(&(xav_str_starts_with_p(lbl, "rt_")))) {
                            concat(fn_name, "@", idx.to_string(), ": forbidden rt_* label definition in user/std IR: ", lbl)
                        } else if (stringp(lbl) &&
                            (al_truthy(&(xav_str_ends_with_p(lbl, "$u"))) ||
                                al_truthy(&(xav_str_ends_with_p(lbl, "_body"))) ||
                                al_truthy(&(xav_str_ends_with_p(lbl, "_ret"))) ||
                                al_truthy(&(xav_is_tg_sublabel_p(lbl)))) &&
                            (!((lbl == fn_name) ||
                                (lbl == concat(fn_name, "$u")) ||
                                (lbl == concat(fn_name, "_body")) ||
                                (lbl == concat(fn_name, "_ret")) ||
                                al_truthy(&(xav_str_starts_with_p(lbl, concat(fn_name, "_tg"))))))) {
                            concat(fn_name, "@", idx.to_string(), ": foreign sublabel inside ", fn_name, ": ", lbl)
                        } else {
                            None
                        }
                    }
                }
                1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 263 | 29 | 30 | 37 | 56 | 69 | 78 | 79 | 80 | 82 | 83 | 84 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 93 | 94 | 99 | 100 | 101 | 102 | 116 | 117 | 118 | 119 | 132 | 133 | 139 => {
                    if ((alen == 3) &&
                        al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                        al_truthy(&(xav_reg_ok_p(xav_i2(ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid reg-reg operand in op ", op.to_string())
                    }
                }
                2 | 14 | 38 | 81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 135 | 261 => {
                    if ((alen == 4) &&
                        al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                        al_truthy(&(xav_reg_ok_p(xav_i2(ins)))) &&
                        al_truthy(&(xav_i32_ok_p(xav_i3(ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid reg-mem operand/disp in op ", op.to_string())
                    }
                }
                3 | 39 | 72 | 73 | 74 | 96 | 98 | 107 | 115 | 122 | 128 | 136 => {
                    if ((alen == 4) &&
                        al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                        al_truthy(&(xav_i32_ok_p(xav_i2(ins)))) &&
                        al_truthy(&(xav_reg_ok_p(xav_i3(ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mem-reg operand/disp in op ", op.to_string())
                    }
                }
                4 => {
                    if ((alen == 3) &&
                        al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                        al_truthy(&(xav_i64_ok_p(xav_i2(ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mov-ri operand/imm64")
                    }
                }
                5 | 6 => {
                    if (!((alen == 3) &&
                        al_truthy(&(xav_valid_cc_p(xav_i1(ins)))) &&
                        al_truthy(&(xav_lbl_operand_ok_p(xav_i2(ins)))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid jcc condition/label in op ", op.to_string())
                    } else {
                        let tgt = xav_i2(ins);
                        let k = xav_lbl_key(tgt);
                        if (local_lbls.contains_key(k) || al_truthy(&(xav_trap_label_p(tgt)))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": jcc target neither local nor known trap: ", tgt.to_string())
                        }
                    }
                }
                7 | 8 => {
                    if (!((alen == 2) && al_truthy(&(xav_lbl_operand_ok_p(xav_i1(ins)))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid jmp label in op ", op.to_string())
                    } else {
                        let tgt = xav_i1(ins);
                        let k = xav_lbl_key(tgt);
                        if (local_lbls.contains_key(k) ||
                            fn_entries.contains_key(k) ||
                            (stringp(tgt) && al_truthy(&(string_eq_at(tgt, 0, "rt_"))))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": jmp target neither local nor valid fn entry/rt_*: ", tgt.to_string())
                        }
                    }
                }
                9 => {
                    if (!((alen == 2) && al_truthy(&(xav_lbl_operand_ok_p(xav_i1(ins)))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid call label")
                    } else {
                        let tgt = xav_i1(ins);
                        let k = xav_lbl_key(tgt);
                        if (fn_entries.contains_key(k) || (stringp(tgt) && al_truthy(&(string_eq_at(tgt, 0, "rt_"))))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": call target not a valid fn entry or rt_* helper: ", tgt.to_string())
                        }
                    }
                }
                _ => {
                    xav_check_inst_operands(ins, fn_name, idx, op, alen)
                }
            }
        }
    }
}

/// Analysis 1 operand checks for immediate ALU, rip-relative, push/pop, shift/rotate and SIB opcodes.
// local
fn xav_check_inst_operands(ins: Val, fn_name: String, idx: i64, op: Val, alen: i64) -> Val {
    match op {
        10 | 11 | 12 | 13 | 31 | 32 | 33 | 70 | 266 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                al_truthy(&(xav_i32_ok_p(xav_i2(ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid alu/gs imm32 operand in op ", op.to_string())
            }
        }
        15 | 16 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                al_truthy(&(xav_lbl_operand_ok_p(xav_i2(ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid rip-load operand in op ", op.to_string())
            }
        }
        17 => {
            if ((alen == 3) &&
                al_truthy(&(xav_lbl_operand_ok_p(xav_i1(ins)))) &&
                al_truthy(&(xav_reg_ok_p(xav_i2(ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid mov-ripr operand")
            }
        }
        18 | 19 | 57 | 58 | 59 | 60 | 61 | 62 | 63 | 64 | 65 | 66 | 67 | 138 | 207 | 235 | 236 | 238 => {
            if ((alen == 2) && al_truthy(&(xav_reg_ok_p(xav_i1(ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid unary reg operand in op ", op.to_string())
            }
        }
        20 => {
            if ((alen == 2) && al_truthy(&(xav_i32_ok_p(xav_i1(ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid push-i imm32")
            }
        }
        21 | 50 | 51 | 52 | 53 | 54 | 55 | 68 | 75 | 103 | 104 | 105 | 227 | 228 | 229 | 230 | 231 | 232 | 233 | 234 | 237 | 243 | 244 => {
            if (alen == 1) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": unexpected operands on 0-arg op ", op.to_string())
            }
        }
        34 | 35 | 36 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                numberp(xav_i2(ins)) &&
                (xav_i2(ins) >= 0) &&
                (xav_i2(ins) <= 63)) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": shift immediate out of 0..63 in op ", op.to_string())
            }
        }
        137 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(xav_i1(ins)))) &&
                numberp(xav_i2(ins)) &&
                (xav_i2(ins) >= 0) &&
                (xav_i2(ins) <= 31)) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": rotate immediate out of 0..31 in op 137")
            }
        }
        40 | 42 | 44 | 120 => {
            if (!((alen == 4) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(3, ins)))))) {
                concat(fn_name, "@", idx.to_string(), ": invalid SIB load regs in op ", op.to_string())
            } else if (nth(3, ins) == 4) {
                concat(fn_name, "@", idx.to_string(), ": forbidden rsp (reg 4) as SIB index in op ", op.to_string())
            } else {
                None
            }
        }
        41 | 43 | 45 => {
            if (!((alen == 4) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(3, ins)))))) {
                concat(fn_name, "@", idx.to_string(), ": invalid SIB store regs in op ", op.to_string())
            } else if (nth(2, ins) == 4) {
                concat(fn_name, "@", idx.to_string(), ": forbidden rsp (reg 4) as SIB index in op ", op.to_string())
            } else {
                None
            }
        }
        _ => {
            xav_check_inst_operands_b(ins, fn_name, idx, op, alen)
        }
    }
}

/// Analysis 1 operand checks for mov-mi64, data pseudo-ops, gs:/cmov/imul-rri and VEX opcodes; others are unhandled.
// local
fn xav_check_inst_operands_b(ins: Val, fn_name: String, idx: i64, op: Val, alen: i64) -> Val {
    match op {
        142 => {
            if ((alen == 4) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_i32_ok_p(nth(2, ins)))) &&
                al_truthy(&(xav_i32_ok_p(nth(3, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid mov-mi64 operand")
            }
        }
        46 => {
            if ((alen == 2) && numberp(nth(1, ins))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid quad-data")
            }
        }
        47 => {
            if ((alen == 2) && al_truthy(&(xav_lbl_operand_ok_p(nth(1, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid quad-label")
            }
        }
        48 => {
            if ((alen == 2) && (stringp(nth(1, ins)) || (numberp(nth(1, ins)) && (nth(1, ins) >= 0)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid ascii pseudo")
            }
        }
        49 => {
            if ((alen == 2) && numberp(nth(1, ins)) && (nth(1, ins) >= 0)) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid zero-bytes pseudo")
            }
        }
        71 => {
            if ((alen == 3) &&
                al_truthy(&(xav_i32_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid mov-gsr operand")
            }
        }
        76 => {
            if ((alen == 4) &&
                al_truthy(&(xav_valid_cc_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(3, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid cmovcc operand")
            }
        }
        77 => {
            if ((alen == 4) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins)))) &&
                al_truthy(&(xav_i32_ok_p(nth(3, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid imul-rri operand")
            }
        }
        108 | 109 | 110 | 113 | 123 | 124 | 125 | 129 | 130 | 131 => {
            if (((alen == 4) || ((alen == 5) && ((op == 110) || (op == 125)) && (nth(4, ins) == 0))) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(3, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid VEX yyy operand in op ", op.to_string())
            }
        }
        112 => {
            if ((alen == 4) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins)))) &&
                numberp(nth(3, ins)) &&
                (nth(3, ins) >= 0) &&
                (nth(3, ins) <= 255)) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid vextractf128 operand/imm8")
            }
        }
        _ => {
            concat(fn_name, "@", idx.to_string(), ": unhandled opcode ", op.to_string())
        }
    }
}

/// Recognize param-type-guard sublabel "<fn>_tg<digits>"
pub fn xav_is_tg_sublabel_p(lbl: String) -> bool {
    let pos = string_find(lbl, "_tg", 0);
    if (pos < 0) {
        None
    } else {
        let after = al_wrap((pos + 3));
        let n = lbl.len();
        (if (after < n) { xav_all_digits_p(lbl, after, n) } else { None })
    }
}

/// Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
/// Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
pub fn xav_is_term_inst_p(ins: Vec<Val>) -> bool {
    let op = head(ins);
    if (op == 5) {
        true
    } else {
        if (op == 6) {
            true
        } else {
            if (op == 7) {
                true
            } else {
                if (op == 8) {
                    true
                } else {
                    if (op == 21) {
                        true
                    } else {
                        if (op == 60) {
                            true
                        } else {
                            if (op == 9) {
                                (if pairp(tail(ins)) { xav_trap_label_p(xav_i1(ins)) } else { None })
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

/// True when MIR instruction `ins` (opcode `op`) can consume unsigned upper bounds: a jump-table dispatch or table
/// address (`lea-rip` of an `xjtbl_*` label, whose loads are bounded), a staged-array call, or a multi-value count store.
// local
fn xav_inst_needs_ubnd_p(ins: Vec<Val>, op: i64) -> bool {
    if (op == 60) {
        true
    } else if (op == 15) {
        let l = xav_i2(ins);
        (if stringp(l) { xav_str_contains_p(l, "xjtbl_") } else { None })
    } else if (op == 71) {
        (xav_i1(ins) == 216)
    } else if (((op == 5) || (op == 6)) && pairp(tail(ins)) && pairp(tail(tail(ins)))) {
        let tgt = xav_i2(ins);
        if stringp(tgt) {
            if (tgt == "rt_call_clo") {
                true
            } else {
                (if (tgt == "rt_f16_widen_v") { true } else { xav_rt_variadic_name_p(tgt) })
            }
        } else {
            None
        }
    } else if (((op == 7) || (op == 8) || (op == 9)) && pairp(tail(ins))) {
        let tgt = xav_i1(ins);
        if stringp(tgt) {
            if (tgt == "rt_call_clo") {
                true
            } else {
                (if (tgt == "rt_f16_widen_v") { true } else { xav_rt_variadic_name_p(tgt) })
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when MIR instruction `ins` (opcode `op`) can read `cd.ptr60` or distinguish `'nfx` from `'nfx-nil`
/// (`cmp-ri`, whose `r != 7` edge clears a nil-only `nfx` (xav-nonnil-guard-edge), `and-rr`, non-tag `and-ri`, lock RMW,
/// GPR->XMM, XMM/YMM loads, `mov-ripr`, writable-TC `mov-gsr`, or `'tcb` base load `gs:[0]`).
// local
fn xav_inst_needs_ptr60_p(ins: Vec<Val>, op: i64) -> bool {
    match op {
        10 | 17 | 26 | 72 | 73 | 74 | 79 | 81 | 92 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 171 | 259 => {
            true
        }
        31 => {
            if pairp(tail(ins)) {
                if (!(xav_i1(ins) == 4)) {
                    if pairp(tail(tail(ins))) {
                        {
                            let imm = xav_i2(ins);
                            (!(numberp(imm) && (imm >= 0) && (imm <= 7)))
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
        70 => {
            (pairp(tail(ins)) && (pairp(tail(tail(ins))) && (xav_i2(ins) == 0)))
        }
        71 => {
            if pairp(tail(ins)) {
                {
                    let off = xav_i1(ins);
                    (
                        numberp(off) &&
                        (((off < 232) && (al_wrap((off + 8)) > 216)) || ((off < 336) && (al_wrap((off + 8)) > 328)))
                    )
                }
            } else {
                None
            }
        }
        _ => {
            None
        }
    }
}

/// True when MIR instruction `ins` (opcode `op`) reads the closure CFI or fuel state of Section 9d (a static CFI sink):
/// an indirect call or jump, a sandbox fuel store, or a direct transfer to a closure-taking runtime routine
/// (xav-amir-cfi-rt-kind). A function with no such sink and no direct transfer into an r10-reading closure body is
/// verified with fail-closed constant CFI slots (xav-amir-verify-fn), so no CFI word is computed for it.
// local
fn xav_inst_needs_cfi_p(ins: Vec<Val>, op: i64) -> bool {
    match op {
        59 | 60 => {
            true
        }
        71 => {
            (pairp(tail(ins)) && (xav_i1(ins) == 328))
        }
        5 | 6 => {
            (pairp(tail(ins)) && (pairp(tail(tail(ins))) && (xav_amir_cfi_rt_kind(xav_i2(ins)) > 0)))
        }
        7 | 8 | 9 => {
            (pairp(tail(ins)) && (xav_amir_cfi_rt_kind(xav_i1(ins)) > 0))
        }
        _ => {
            None
        }
    }
}

/// Single-pass CFG builder: builds flat block-range vector `(cons start end)`, block count, `l2b`, label list, packed
/// need bits (bit 0 = `need-ubnd`, bit 1 = `need-ptr60`, bit 2 = the static CFI sink flag `need-cfi`,
/// xav-inst-needs-cfi-p), the user function entries whose exact address a lea-rip takes (`erefs`) and the
/// `(idx . lbl)` static closure records it takes (`crefs`, xav-sclo-roots), without intermediate
/// `bstarts`/`l2i`/`i2b` sorting.
pub fn xav_index_fn_loop(insts: Vec<Val>, idx: i64, cur_start: i64, nb: i64, prev_term: bool, bacc: Vec<Val>, l2b: XaiStrIntMap, llist: Vec<Val>, nf_bits: i64, erefs: Vec<Val>, crefs: Vec<Val>) -> Vec<Val> {
    if insts.is_none() {
        let has_tail = (cur_start < idx);
        let bacc2 = (if al_truthy(&(has_tail)) { cons(cons(cur_start, idx), bacc) } else { bacc });
        let nb2 = (if al_truthy(&(has_tail)) { al_wrap((nb + 1)) } else { nb });
        vec![
            idx,
            apply(vec, reverse(bacc2)),
            nb2,
            l2b,
            reverse(llist),
            (!((nf_bits & 1) == 0)),
            (!((nf_bits & 2) == 0)),
            (!((nf_bits & 4) == 0)),
            erefs,
            crefs
        ]
    } else {
        let ins = head(insts);
        let op = head(ins);
        let is_lbl = ((op == 0) && pairp(tail(ins)));
        let new_blk = (if (idx > cur_start) { (if al_truthy(&(is_lbl)) { is_lbl } else { prev_term }) } else { None });
        let bacc1 = (if al_truthy(&(new_blk)) { cons(cons(cur_start, idx), bacc) } else { bacc });
        let nb1 = (if al_truthy(&(new_blk)) { al_wrap((nb + 1)) } else { nb });
        let cs1 = (if al_truthy(&(new_blk)) { idx } else { cur_start });
        let l2b1 = (if al_truthy(&(is_lbl)) { map_put(l2b, xav_lbl_key(xav_i1(ins)), nb1) } else { l2b });
        let llist1 = (if al_truthy(&(is_lbl)) { cons(xav_i1(ins), llist) } else { llist });
        let term_p = xav_is_term_inst_p(ins);
        let nf1 = if (((nf_bits & 1) == 0) && al_truthy(&(xav_inst_needs_ubnd_p(ins, op)))) {
            (nf_bits | 1)
        } else {
            nf_bits
        };
        let nf2 = if (((nf1 & 2) == 0) && al_truthy(&(xav_inst_needs_ptr60_p(ins, op)))) {
            (nf1 | 2)
        } else {
            nf1
        };
        let nf3 = if (((nf2 & 4) == 0) && al_truthy(&(xav_inst_needs_cfi_p(ins, op)))) {
            (nf2 | 4)
        } else {
            nf2
        };
        let lrip = ((op == 15) && (pairp(tail(ins)) && (pairp(tail(tail(ins))) && stringp(xav_i2(ins)))));
        let er1 = if (al_truthy(&(lrip)) &&
                (string_find(xav_i2(ins), "xfn", 0) >= 0) &&
                (al_truthy(&(xav_amir_user_ns_p(xav_i2(ins), "xfn_"))) ||
                    al_truthy(&(xav_amir_user_ns_p(xav_i2(ins), "xfn:"))))) {
            cons(xav_i2(ins), erefs)
        } else {
            erefs
        };
        let cr1 = if (al_truthy(&(lrip)) &&
                (string_find(xav_i2(ins), "xclo", 0) >= 0) &&
                al_truthy(&(xav_sclo_lbl_p(xav_i2(ins))))) {
            cons(cons(idx, xav_i2(ins)), crefs)
        } else {
            crefs
        };
        xav_index_fn_loop(tail(insts), al_wrap((idx + 1)), cs1, nb1, term_p, bacc1, l2b1, llist1, nf3, er1, cr1)
    }
}

/// Build O(1) instruction vector, flat block vector, block count, `l2b` map, label list, `need-ubnd`, `need-ptr60`, the
/// static CFI sink flag, the lea-rip user entry references and the lea-rip static closure records (xav-index-fn-loop)
/// in one pass: (n imap bvec nb l2b llist need-ubnd need-ptr60 need-cfi erefs crefs).
pub fn xav_index_fn(insts: Vec<Val>) -> Vec<Val> {
    let res = xav_index_fn_loop(insts, 0, 0, 0, None, None, HashMap::new(), None, 0, None, None);
    vec![
        nth(0, res),
        apply(vec, insts),
        nth(1, res),
        nth(2, res),
        nth(3, res),
        nth(4, res),
        nth(5, res),
        nth(6, res),
        nth(7, res),
        nth(8, res),
        nth(9, res)
    ]
}

/// Check if jmp-r at last-idx is a case jump-table dispatch:
/// Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
/// Returns jump-table label string or nil
pub fn xav_jtbl_label_at(imap: XaiInstVec, start_idx: i64, last_idx: i64, dst_reg: i64) -> Val {
    if (al_wrap((last_idx - start_idx)) < 2) {
        None
    } else {
        let i1 = al_at(imap, al_wrap((last_idx - 1)));
        let i2 = al_at(imap, al_wrap((last_idx - 2)));
        if ((head(i1) == 44) &&
            (xav_i1(i1) == dst_reg) &&
            (head(i2) == 15) &&
            (xav_i1(i2) == xav_i2(i1)) &&
            stringp(xav_i2(i2)) &&
            al_truthy(&(xav_str_contains_p(xav_i2(i2), ".Lctbl_")))) {
            xav_i2(i2)
        } else {
            None
        }
    }
}

/// Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
pub fn xav_collect_jtbl_succs_loop(llist: Vec<Val>, arm_pfx: String, def_lbl: String, l2b: XaiStrIntMap, acc: XaiIntList) -> XaiIntList {
    if llist.is_none() {
        acc
    } else {
        let lbl = head(llist);
        if (stringp(lbl) && (al_truthy(&(xav_str_starts_with_p(lbl, arm_pfx))) || (lbl == def_lbl))) {
            let b = l2b.get(xav_lbl_key(lbl));
            xav_collect_jtbl_succs_loop(tail(llist), arm_pfx, def_lbl, l2b, cons(b, acc))
        } else {
            xav_collect_jtbl_succs_loop(tail(llist), arm_pfx, def_lbl, l2b, acc)
        }
    }
}

/// Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
pub fn xav_jtbl_succs(tlbl: String, llist: Vec<Val>, l2b: XaiStrIntMap) -> XaiIntList {
    let pos = string_find(tlbl, ".Lctbl_", 0);
    let pfx = (&tlbl[0..pos] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    let tid = (&tlbl[al_wrap((pos + 7))..tlbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    let arm_pfx = concat(pfx, ".Lcta_", tid, "_");
    let def_lbl = concat(pfx, ".Lctd_", tid);
    xav_collect_jtbl_succs_loop(llist, arm_pfx, def_lbl, l2b, None)
}

/// Compute successors of block b: (values succs is-jtbl-p fall-err)
/// Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
pub fn xav_block_succs(b: i64, nb: i64, bmap: XaiBlkVec, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String) -> Val {
    let br = al_at(bmap, b);
    let s = head(br);
    let e = tail(br);
    let last_idx = al_wrap((e - 1));
    let ins = al_at(imap, last_idx);
    let op = head(ins);
    let has_fall = (al_wrap((b + 1)) < nb);
    let fall = (if al_truthy(&(has_fall)) { vec![al_wrap((b + 1))] } else { None });
    if ((op == 7) || (op == 8)) {
        let k = xav_lbl_key(xav_i1(ins));
        if l2b.contains_key(k) {
            (vec![l2b.get(k)], None, None)
        } else {
            (None, None, None)
        }
    } else if ((op == 5) || (op == 6)) {
        if (!al_truthy(&(has_fall))) {
            (None, None, concat(fn_name, "@", last_idx.to_string(), ": conditional branch falls off end of function without ret/jmp/trap"))
        } else {
            let k = xav_lbl_key(xav_i2(ins));
            if l2b.contains_key(k) {
                (cons(l2b.get(k), fall), None, None)
            } else {
                (fall, None, None)
            }
        }
    } else if (op == 21) {
        (None, None, None)
    } else if (op == 60) {
        let tlbl = xav_jtbl_label_at(imap, s, last_idx, xav_i1(ins));
        if tlbl.is_none() {
            (None, None, None)
        } else {
            let js = xav_jtbl_succs(tlbl, llist, l2b);
            if js.is_none() {
                (None, None, None)
            } else {
                (js, true, None)
            }
        }
    } else if ((op == 9) && al_truthy(&(xav_trap_label_p(xav_i1(ins))))) {
        (None, None, None)
    } else {
        if (!al_truthy(&(has_fall))) {
            (None, None, concat(fn_name, "@", last_idx.to_string(), ": control falls off end of function without ret/jmp/trap"))
        } else {
            (fall, None, None)
        }
    }
}

/// Rows `(KEY PRED (add EDGE ...) (remove EDGE ...))`: KEY an AIR-L op or terminator, or `(fn KIND)` for a
/// function-level emission owned by no occurrence; PRED names the backend predicate under which the row applies.
pub fn xav_x64_lower_edges() -> Vec<Val> {
    vec![
        vec![
            "l.sdiv",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_div_zero"]],
            vec![sym("remove")]
        ],
        vec![
            "l.udiv",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_div_zero"]],
            vec![sym("remove")]
        ],
        vec![
            "l.srem",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_div_zero"]],
            vec![sym("remove")]
        ],
        vec![
            "l.urem",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_div_zero"]],
            vec![sym("remove")]
        ],
        vec!["l.alloc", sym("always"), vec![sym("add"), vec![sym("call"), "rt_alloc"]], vec![sym("remove")]],
        vec![
            "l.alloc.fill",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_alloc"], vec![sym("call"), "rt_rem_slot"]],
            vec![sym("remove")]
        ],
        vec![
            "l.store.wb",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_rem_slot"]],
            vec![sym("remove")]
        ],
        vec![
            "h.clo.new",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_alloc_clo"], vec![sym("call"), "rt_rem_slot"]],
            vec![sym("remove")]
        ],
        vec![
            "call.clo",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_call_clo"]],
            vec![sym("remove")]
        ],
        vec![
            "h.mv.call",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_call_clo"]],
            vec![sym("remove")]
        ],
        vec![
            "h.arena.enter",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_arena_enter"]],
            vec![sym("remove")]
        ],
        vec![
            "h.arena.exit",
            sym("one-value"),
            vec![sym("add"), vec![sym("call"), "rt_arena_exit"]],
            vec![sym("remove")]
        ],
        vec![
            "h.arena.exit",
            sym("multi-value"),
            vec![sym("add"), vec![sym("call"), "rt_arena_exit_mv"]],
            vec![sym("remove")]
        ],
        vec![
            "h.catch.enter",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_err_catch_depth"]],
            vec![sym("remove")]
        ],
        vec![
            "call.rt",
            sym("rt-in-nursery-1x1"),
            vec![sym("add")],
            vec![sym("remove"), vec![sym("call"), "rt_w1d_in_nursery"]]
        ],
        vec![
            "call.rt",
            sym("rt-vec-writable-1x1"),
            vec![sym("add"), vec![sym("call"), "rt_x64_wr_slow"]],
            vec![sym("remove"), vec![sym("call"), "rt_w1d_vec_writable"]]
        ],
        vec![
            "call.rt",
            sym("rt-hash-seed-0x1"),
            vec![sym("add")],
            vec![sym("remove"), vec![sym("call"), "rt_w1d_hash_seed"]]
        ],
        vec![
            "br",
            sym("fused-writable-probe"),
            vec![sym("add"), vec![sym("call"), "rt_x64_wr_slow"]],
            vec![
                sym("remove"),
                vec![sym("call"), "rt_w1d_in_nursery"],
                vec![sym("call"), "rt_w1d_vec_writable"]
            ]
        ],
        vec![
            "tailcall.clo",
            sym("unguarded"),
            vec![sym("add"), vec![sym("call"), "rt_call_clo"]],
            vec![sym("remove")]
        ],
        vec![
            "tailcall.clo",
            sym("guarded"),
            vec![
                sym("add"),
                vec![sym("call"), "rt_call_clo"],
                vec![sym("tail"), "rt_tail_guard"],
                vec![sym("call"), "rt_tail_guard_chk"]
            ],
            vec![sym("remove")]
        ],
        vec![
            "tailcall",
            sym("self-unguarded"),
            vec![sym("add")],
            vec![sym("remove"), vec![sym("tail"), "F"]]
        ],
        vec![
            "tailcall",
            sym("guarded"),
            vec![sym("add"), vec![sym("addr"), "F"], vec![sym("tail"), "rt_tail_guard"]],
            vec![sym("remove"), vec![sym("tail"), "F"]]
        ],
        vec![
            "tailcall.u",
            sym("self-unguarded"),
            vec![sym("add")],
            vec![sym("remove"), vec![sym("tail"), "F"]]
        ],
        vec![
            "tailcall.u",
            sym("guarded"),
            vec![sym("add"), vec![sym("addr"), "F"], vec![sym("tail"), "rt_tail_guard"]],
            vec![sym("remove"), vec![sym("tail"), "F"]]
        ],
        vec![
            "tailcall.rt",
            sym("self-unguarded"),
            vec![sym("add")],
            vec![sym("remove"), vec![sym("tail"), "F"]]
        ],
        vec![
            "tailcall.rt",
            sym("guarded"),
            vec![sym("add"), vec![sym("addr"), "F"], vec![sym("tail"), "rt_tail_guard"]],
            vec![sym("remove"), vec![sym("tail"), "F"]]
        ],
        vec![
            "tailcall.rt",
            sym("variadic"),
            vec![sym("add"), vec![sym("call"), "F"], vec![sym("call"), "rt_tail_guard_chk"]],
            vec![sym("remove"), vec![sym("tail"), "F"]]
        ],
        vec!["trap", sym("type"), vec![sym("add"), vec![sym("call"), "rt_err_type"]], vec![sym("remove")]],
        vec!["trap", sym("pair"), vec![sym("add"), vec![sym("call"), "rt_err_pair"]], vec![sym("remove")]],
        vec!["trap", sym("int"), vec![sym("add"), vec![sym("call"), "rt_err_not_num"]], vec![sym("remove")]],
        vec!["trap", sym("i64"), vec![sym("add"), vec![sym("call"), "rt_err_i64_val"]], vec![sym("remove")]],
        vec!["trap", sym("bounds"), vec![sym("add"), vec![sym("call"), "rt_prim_oob"]], vec![sym("remove")]],
        vec!["trap", sym("arity"), vec![sym("add"), vec![sym("call"), "rt_err_arity"]], vec![sym("remove")]],
        vec![
            "trap",
            sym("overflow"),
            vec![sym("add"), vec![sym("call"), "rt_err_i64raw_ovf"]],
            vec![sym("remove")]
        ],
        vec!["trap", sym("cap"), vec![sym("add"), vec![sym("call"), "rt_sb_cap_err"]], vec![sym("remove")]],
        vec![
            "trap",
            sym("stack"),
            vec![sym("add"), vec![sym("call"), "rt_sb_stack_err"]],
            vec![sym("remove")]
        ],
        vec![
            "trap",
            sym("fuel"),
            vec![sym("add"), vec![sym("call"), "rt_sandbox_fuel_err"]],
            vec![sym("remove")]
        ],
        vec!["trap", sym("oom"), vec![sym("add"), vec![sym("call"), "rt_gc_oom"]], vec![sym("remove")]],
        vec![
            "trap",
            sym("match_arity"),
            vec![sym("add"), vec![sym("call"), "rt_err_match_arity"]],
            vec![sym("remove")]
        ],
        vec![
            "trap",
            sym("match_fail"),
            vec![sym("add"), vec![sym("call"), "rt_err_match_fail"]],
            vec![sym("remove")]
        ],
        vec![
            "trap",
            sym("user"),
            vec![sym("add"), vec![sym("call"), "rt_b_error"], vec![sym("call"), "rt_err_val"]],
            vec![sym("remove")]
        ],
        vec![
            "unreachable",
            sym("always"),
            vec![sym("add"), vec![sym("call"), "rt_err_type"]],
            vec![sym("remove")]
        ],
        vec![
            "h.catch-ret",
            sym("values-0-1"),
            vec![sym("add"), vec![sym("tail"), "rt_unwind_return"]],
            vec![sym("remove")]
        ],
        vec![
            "h.catch-ret",
            sym("values-n"),
            vec![sym("add"), vec![sym("cjmp"), "rt_unwind_return"], vec![sym("call"), "rt_arena_unwind_to"]],
            vec![sym("remove")]
        ],
        vec![
            vec![sym("fn"), sym("prologue")],
            sym("stack-guard"),
            vec![sym("add"), vec![sym("cjmp"), "rt_sb_stack_err"]],
            vec![sym("remove")]
        ],
        vec![
            vec![sym("fn"), sym("prologue")],
            sym("frame-above-i32"),
            vec![sym("add"), vec![sym("tail"), "rt_sb_stack_err"]],
            vec![sym("remove")]
        ],
        vec![
            vec![sym("fn"), sym("prologue")],
            sym("sandbox-fuel"),
            vec![sym("add"), vec![sym("cjmp"), "rt_sandbox_fuel_err"]],
            vec![sym("remove")]
        ],
        vec![
            vec![sym("fn"), sym("loop-header")],
            sym("sandbox-fuel-frameless"),
            vec![sym("add"), vec![sym("cjmp"), "rt_sandbox_fuel_err"]],
            vec![sym("remove")]
        ],
        vec![
            vec![sym("fn"), sym("loop-header")],
            sym("sandbox-fuel-framed"),
            vec![sym("add"), vec![sym("call"), "rt_sandbox_fuel_err"]],
            vec![sym("remove")]
        ]
    ]
}

/// Runtime names the x86-64 selectors only compare and never emit as an edge: the syscall name table, the `nogc` /
/// `nhr` / `tco-rt-ok` whitelists, the noreturn-label predicate, the stack-guard matcher, name-prefix tests and the JIT-only init.
pub fn xav_x64_lower_edge_non_edges() -> Vec<Val> {
    vec![
        "rt_sigaction",
        "rt_",
        "rt_err_",
        "rt_arena_",
        "rt_fatal_str",
        "rt_prim_oob_val",
        "rt_map_get_str_range",
        "rt_ffi_memset",
        "rt_equal_bool",
        "rt_b_recv_stash_put",
        "rt_b_map_has_sym_raw",
        "rt_b_map_has_raw",
        "rt_b_map_has",
        "rt_b_map_get_sym_raw",
        "rt_b_map_get_raw",
        "rt_b_map_get_id_sub",
        "rt_b_map_get_str_sub",
        "rt_b_map_get",
        "rt_b_fx_sub",
        "rt_b_fx_mul",
        "rt_b_fx_mod",
        "rt_b_fx_div",
        "rt_b_fx_add",
        "rt_b_equal",
        "rt_b_str_eq",
        "rt_w1d_strbuf_writable",
        "rt_w2s_jit_init_freeze",
        "rt_sha1_blocks_shani",
        "rt_alloc_slow",
        "rt_b_cons",
        "rt_b_vec2"
    ]
}

/// RW data words the lowering reads RIP-relative (CPU feature flags): data references, never code-item edges.
pub fn xav_x64_lower_edge_data_syms() -> Vec<Val> {
    vec![
        "rt_has_fsgsbase",
        "rt_has_avx2_fma",
        "rt_has_f16c",
        "rt_has_sse41",
        "rt_has_avx512vl_dq",
        "rt_hash_seed"
    ]
}

/// True for a well-formed edge `(KIND CALLEE)` of the lowering edge table.
// local
fn xav_x64_edge_ok_p(e: Val) -> bool {
    (
        pairp(e) &&
        (
            (xav_list_len(e) == 2) &&
            (
                stringp(nth(1, e)) &&
                (
                    al_eq(head(e), sym("call")) ||
                    (al_eq(head(e), sym("tail")) || (al_eq(head(e), sym("cjmp")) || al_eq(head(e), sym("addr"))))
                )
            )
        )
    )
}

/// True when every element of `es` is a well-formed edge.
// local
fn xav_x64_edges_ok_p(es: Val) -> bool {
    if es.is_none() {
        true
    } else if al_truthy(&(xav_x64_edge_ok_p(head(es)))) {
        xav_x64_edges_ok_p(tail(es))
    } else {
        None
    }
}

/// First malformed row of the lowering edge table as a diagnostic, or "" when every row is well formed.
pub fn xav_x64_lower_edges_err(rows: Vec<Val>) -> String {
    if rows.is_none() {
        ""
    } else {
        let r = head(rows);
        if (pairp(r) &&
            (xav_list_len(r) == 4) &&
            (stringp(nth(0, r)) || pairp(nth(0, r))) &&
            symbolp(nth(1, r)) &&
            pairp(nth(2, r)) &&
            al_eq(head(nth(2, r)), sym("add")) &&
            al_truthy(&(xav_x64_edges_ok_p(tail(nth(2, r))))) &&
            pairp(nth(3, r)) &&
            al_eq(head(nth(3, r)), sym("remove")) &&
            al_truthy(&(xav_x64_edges_ok_p(tail(nth(3, r))))) &&
            (pairp(tail(nth(2, r))) || pairp(tail(nth(3, r))))) {
            xav_x64_lower_edges_err(tail(rows))
        } else {
            concat("malformed x86-64 lowering edge row: ", r.to_string())
        }
    }
}

/// Callee names of every edge in `es` onto `acc`.
// local
fn xav_x64_edge_names(es: Val, acc: Val) -> Val {
    if es.is_none() {
        acc
    } else {
        xav_x64_edge_names(tail(es), cons(nth(1, head(es)), acc))
    }
}

/// Every runtime name the table accounts for (row add / remove callees, non-edges, data symbols), for the static scan.
pub fn xav_x64_lower_edge_names(rows: Vec<Val>, acc: Val) -> Vec<Val> {
    if rows.is_none() {
        append(acc, xav_x64_lower_edge_non_edges(), xav_x64_lower_edge_data_syms())
    } else {
        xav_x64_lower_edge_names(tail(rows), xav_x64_edge_names(tail(nth(2, head(rows))), xav_x64_edge_names(tail(nth(3, head(rows))), acc)))
    }
}

/// Update `om[128]` (incoming `expfix`) and `om[133]` (outgoing TCB extra-arg `pfix` bits `0..51`) on a store to `[x28 + lo..hi)`.
pub fn xav_a64_gc_om_tc_store(ins: Vec<Val>, base: i64, lo: i64, hi: i64, pfix: i64, om: XaiIntIntMap) -> XaiIntIntMap {
    if (!((base == 28) && (lo < 928) && (hi > 512))) {
        om
    } else {
        let op = head(ins);
        let om0 = (if om.contains_key(128) { map_del(om, 128) } else { om });
        let cur = al_map_get_or(om0, 133, 0);
        if ((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
            (lo >= 512) &&
            (lo < 928) &&
            ((lo & 7) == 0)) {
            let ek = (al_wrap((lo - 512)) >> 3);
            let rs = xav_i1(ins);
            let pf = if (rs == 31) {
                true
            } else {
                if al_truthy(&(fixnump(rs))) {
                    ((rs >= 0) && ((rs < 31) && (!((pfix & xav_bit(rs)) == 0))))
                } else {
                    None
                }
            };
            let nv = (if al_truthy(&(pf)) { (cur | xav_bit(ek)) } else { (cur & (xav_bit(ek) ^ -1)) });
            if (nv == 0) {
                map_del(om0, 133)
            } else {
                map_put(om0, 133, nv)
            }
        } else if (al_eq(op, sym("stp-off")) && (lo >= 512) && (al_wrap((lo + 8)) <= 920) && ((lo & 7) == 0)) {
            let ek = (al_wrap((lo - 512)) >> 3);
            let r0 = xav_i1(ins);
            let r1 = xav_i2(ins);
            let p0 = if (r0 == 31) {
                true
            } else {
                if al_truthy(&(fixnump(r0))) {
                    ((r0 >= 0) && ((r0 < 31) && (!((pfix & xav_bit(r0)) == 0))))
                } else {
                    None
                }
            };
            let p1 = if (r1 == 31) {
                true
            } else {
                if al_truthy(&(fixnump(r1))) {
                    ((r1 >= 0) && ((r1 < 31) && (!((pfix & xav_bit(r1)) == 0))))
                } else {
                    None
                }
            };
            let v0 = (if al_truthy(&(p0)) { (cur | xav_bit(ek)) } else { (cur & (xav_bit(ek) ^ -1)) });
            let nv = if al_truthy(&(p1)) {
                (v0 | xav_bit(al_wrap((ek + 1))))
            } else {
                (v0 & (xav_bit(al_wrap((ek + 1))) ^ -1))
            };
            if (nv == 0) {
                map_del(om0, 133)
            } else {
                map_put(om0, 133, nv)
            }
        } else {
            map_del(om0, 133)
        }
    }
}

/// Mark every label in `ls` into string set `s`.
// local
fn xav_a64_gc_put_strs(ls: Vec<Val>, s: XaiStrSet) -> XaiStrSet {
    if ls.is_none() {
        s
    } else {
        xav_a64_gc_put_strs(tail(ls), (if stringp(head(ls)) { map_put(s, head(ls), true) } else { s }))
    }
}

/// Scan `imap[i..n)` of function `fnm` for address-taken targets (`ataken`), direct call/tail-call edges (`cs`), and non-self callers (`nsc`).
// local
fn xav_a64_gc_scan_dco_insts(imap: Vec<Val>, i: i64, n: i64, fnm: String, l2b: XaiStrIntMap, known: XaiStrSet, ataken: XaiStrSet, cs: Vec<Val>, nsc: XaiStrSet) -> (XaiStrSet, Vec<Val>, XaiStrSet) {
    if (i >= n) {
        (ataken, cs, nsc)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if (al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add"))) {
            let lbl = xav_i2(ins);
            let at1 = (if stringp(lbl) { map_put(ataken, lbl, true) } else { ataken });
            let at2 = if al_truthy(&(xav_sclo_lbl_p(lbl))) {
                xav_a64_gc_put_strs(xav_sclo_code_lbls(lbl), at1)
            } else {
                at1
            };
            xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, at2, cs, nsc)
        } else if al_eq(op, sym("bl")) {
            let tgt = xav_i1(ins);
            if (stringp(tgt) && known.contains_key(tgt)) {
                xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, ataken, cons(tgt, cs), (if (tgt == fnm) { nsc } else { map_put(nsc, tgt, true) }))
            } else {
                xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
            }
        } else if al_eq(op, sym("b")) {
            let tgt = xav_i1(ins);
            if (stringp(tgt) && (!l2b.contains_key(xav_lbl_key(tgt))) && known.contains_key(tgt)) {
                xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, ataken, cons(tgt, cs), (if (tgt == fnm) { nsc } else { map_put(nsc, tgt, true) }))
            } else {
                xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
            }
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
                true
            } else {
                None
            }
        })) {
            let tgt = (if (al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) { xav_i3(ins) } else { xav_i2(ins) });
            let ext_p = (
                stringp(tgt) &&
                ((!l2b.contains_key(xav_lbl_key(tgt))) && (!al_truthy(&(xav_a64_trap_lbl_p(tgt)))))
            );
            if (al_truthy(&(ext_p)) && known.contains_key(tgt)) {
                xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, ataken, cons(tgt, cs), (if (tgt == fnm) { nsc } else { map_put(nsc, tgt, true) }))
            } else if al_truthy(&(ext_p)) {
                xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, map_put(ataken, tgt, true), cs, nsc)
            } else {
                xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
            }
        } else {
            xav_a64_gc_scan_dco_insts(imap, al_wrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
        }
    }
}

/// Collect `(values air-exp air-wp)` over `fents`: `air-exp` has AIR `export`/`isr`/`acr-preempt` functions; `air-wp`
/// has zero-parameter `xa-cli-main`/`main` whole-program entrypoints.
// local
fn xav_a64_gc_air_entry_sets(fents: Vec<Val>, lmod: Val, aexp: XaiStrSet, awp: XaiStrSet) -> (XaiStrSet, XaiStrSet) {
    if (fents.is_none() || (!pairp(lmod))) {
        (aexp, awp)
    } else {
        let fe = head(fents);
        let mnm = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { None });
        let ev = (if (pairp(fe) && (xav_list_len(fe) >= 7)) { nth(6, fe) } else { None });
        let anm = (if (pairp(ev) && al_eq(head(ev), sym("ev"))) { xav_t2_find_air_fn_tag(ev) } else { None });
        let afn = (if stringp(anm) { xav_t2_find_air_fn(lmod, anm) } else { (if stringp(mnm) { xav_t2_find_air_fn(lmod, mnm) } else { None }) });
        let b0 = if (pairp(afn) && (xav_list_len(afn) >= 6)) {
            tail(tail(tail(tail(tail(afn)))))
        } else {
            None
        };
        let fa = if (pairp(b0) && pairp(head(b0)) && (xav_air_id(head(head(b0))) == "attrs")) {
            tail(head(b0))
        } else {
            None
        };
        let exp = if pairp(fa) {
            al_or(
                xav_air_list_has_id_p(fa, "export"),
                || al_or(xav_air_list_has_id_p(fa, "isr"), || xav_air_list_has_id_p(fa, "acr-preempt"))
            )
        } else {
            None
        };
        let wp = if pairp(afn) {
            if (nth(2, afn)).is_none() {
                {
                    let fn1 = xav_air_id(nth(1, afn));
                    ((fn1 == "xa-cli-main") || (fn1 == "main"))
                }
            } else {
                None
            }
        } else {
            None
        };
        xav_a64_gc_air_entry_sets(tail(fents), lmod, (if (stringp(mnm) && al_truthy(&(exp))) { map_put(aexp, mnm, true) } else { aexp }), (if (stringp(mnm) && al_truthy(&(wp))) { map_put(awp, mnm, true) } else { awp }))
    }
}

/// Forward BFS over direct call graph `edges` (`fn -> list of callees`) returning all functions reachable from `wl`.
// local
fn xav_a64_gc_dco_bfs(wl: Vec<Val>, edges: HashMap<Val, Val>, vis: XaiStrSet) -> XaiStrSet {
    if wl.is_none() {
        vis
    } else if vis.contains_key(head(wl)) {
        xav_a64_gc_dco_bfs(tail(wl), edges, vis)
    } else {
        xav_a64_gc_dco_bfs(append(al_map_get_or(edges, head(wl), None), tail(wl)), edges, map_put(vis, head(wl), true))
    }
}

/// Scan all MIR functions in `fents`, building `(values ataken edges nsc)`.
// local
fn xav_a64_gc_dco_scan_all(fents: Vec<Val>, cfgm: HashMap<Val, Val>, known: XaiStrSet, ataken: XaiStrSet, edges: HashMap<Val, Val>, nsc: XaiStrSet) -> (XaiStrSet, HashMap<Val, Val>, XaiStrSet) {
    if fents.is_none() {
        (ataken, edges, nsc)
    } else {
        let fe = head(fents);
        let fnm = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { "" });
        if (fnm == "") {
            xav_a64_gc_dco_scan_all(tail(fents), cfgm, known, ataken, edges, nsc)
        } else {
            let c = al_map_get_or(cfgm, fnm, None);
            let imap = (if pairp(c) { nth(0, c) } else { apply(vec, nth(4, fe)) });
            let l2b = if pairp(c) {
                nth(3, c)
            } else {
                nth(1, xav_a64_index_loop(nth(4, fe), 0, 0, 0, None, None, HashMap::new(), HashMap::new()))
            };
            let (at1, cs1, nsc1) = xav_a64_gc_scan_dco_insts(imap, 0, imap.len(), fnm, l2b, known, ataken, None, nsc);
            xav_a64_gc_dco_scan_all(tail(fents), cfgm, known, at1, (if pairp(cs1) { map_put(edges, fnm, cs1) } else { edges }), nsc1)
        }
    }
}

/// Collect every callee target appearing in `edges` (`fn -> list of targets`) into `acc`.
// local
fn xav_a64_gc_all_called(ks: Vec<Val>, edges: HashMap<Val, Val>, acc: XaiStrSet) -> XaiStrSet {
    if ks.is_none() {
        acc
    } else {
        xav_a64_gc_all_called(tail(ks), edges, xav_a64_gc_put_strs(edges.get(head(ks)), acc))
    }
}

/// Forward BFS over direct call graph `edges` (`fn -> list of callees`) skipping nodes in `blocked`.
// local
fn xav_a64_gc_dco_bfs_skip(wl: Vec<Val>, edges: HashMap<Val, Val>, blocked: XaiStrSet, vis: XaiStrSet) -> XaiStrSet {
    if wl.is_none() {
        vis
    } else if (vis.contains_key(head(wl)) || blocked.contains_key(head(wl))) {
        xav_a64_gc_dco_bfs_skip(tail(wl), edges, blocked, vis)
    } else {
        xav_a64_gc_dco_bfs_skip(append(al_map_get_or(edges, head(wl), None), tail(wl)), edges, blocked, map_put(vis, head(wl), true))
    }
}

/// Collect MIR names in `fents` having zero declared AIR `(fix)` formal parameters (safe `ap = 0` cycle breakers).
// local
fn xav_a64_gc_zero_pfix_set(fents: Vec<Val>, lmod: Val, acc: XaiStrSet) -> XaiStrSet {
    if fents.is_none() {
        acc
    } else {
        let fe = head(fents);
        let fnm = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { "" });
        if (fnm == "") {
            xav_a64_gc_zero_pfix_set(tail(fents), lmod, acc)
        } else {
            let (gm, em) = xav_a64_gc_entry_pfix(fe, lmod);
            xav_a64_gc_zero_pfix_set(tail(fents), lmod, (if ((gm == 0) && (em == 0)) { map_put(acc, fnm, true) } else { acc }))
        }
    }
}

/// Compute `(values roots edges dead0)` over `mir-fns`: `roots` contains every function that may be entered externally
/// (`hard-r`), zero-`(fix)` unreached cycle breakers, and every node remaining on an unrooted cycle (preventing any
/// self-bootstrapping cycle); `dead0` contains non-exported, non-address-taken helpers with zero external callers.
// local
fn xav_a64_gc_dco_roots(mir_fns: Vec<Val>, lmod: Val, cfgm: HashMap<Val, Val>, known: XaiStrSet) -> (XaiStrSet, HashMap<Val, Val>, XaiStrSet) {
    let (ataken, edges, nsc) = xav_a64_gc_dco_scan_all(mir_fns, cfgm, known, HashMap::new(), HashMap::new(), HashMap::new());
    let (aexp, awp) = xav_a64_gc_air_entry_sets(mir_fns, lmod, HashMap::new(), HashMap::new());
    let hard_r = xav_list_fold((|m: XaiStrSet, k: String| -> XaiStrSet {
        if (al_truthy(&(xav_env_ext_entry_p(k))) ||
            (k == "main") ||
            (k == "xfn_main") ||
            (k == "_start") ||
            ataken.contains_key(k) ||
            aexp.contains_key(k) ||
            awp.contains_key(k)) {
            map_put(m, k, true)
        } else {
            m
        }
    }), HashMap::new(), map_keys(known));
    let dead0 = xav_list_fold((|m: XaiStrSet, k: String| -> XaiStrSet {
        if ((!hard_r.contains_key(k)) && (!nsc.contains_key(k))) {
            map_put(m, k, true)
        } else {
            m
        }
    }), HashMap::new(), map_keys(known));
    let r0 = xav_list_fold((|m: XaiStrSet, k: String| -> XaiStrSet {
        if ((!nsc.contains_key(k)) && (!dead0.contains_key(k))) {
            map_put(m, k, true)
        } else {
            m
        }
    }), hard_r, map_keys(known));
    let reach = xav_a64_gc_dco_bfs(append(map_keys(r0), map_keys(dead0)), edges, HashMap::new());
    let zpf = xav_a64_gc_zero_pfix_set(mir_fns, lmod, HashMap::new());
    let r1 = xav_list_fold((|m: XaiStrSet, k: String| -> XaiStrSet {
        if ((!reach.contains_key(k)) && (!dead0.contains_key(k)) && zpf.contains_key(k)) {
            map_put(m, k, true)
        } else {
            m
        }
    }), r0, map_keys(known));
    let reach1 = xav_a64_gc_dco_bfs(append(map_keys(r1), map_keys(dead0)), edges, HashMap::new());
    let cyc_r = xav_list_fold((|m: XaiStrSet, k: String| -> XaiStrSet {
        if (reach1.contains_key(k) || dead0.contains_key(k) || r1.contains_key(k)) {
            m
        } else if (xav_a64_gc_dco_bfs_skip(al_map_get_or(edges, k, None), edges, r1, HashMap::new())).contains_key(k) {
            map_put(m, k, true)
        } else {
            m
        }
    }), r1, map_keys(known));
    let reach2 = xav_a64_gc_dco_bfs(append(map_keys(cyc_r), map_keys(dead0)), edges, HashMap::new());
    let roots = xav_list_fold((|m: XaiStrSet, k: String| -> XaiStrSet {
        if (reach2.contains_key(k) || dead0.contains_key(k)) {
            m
        } else {
            map_put(m, k, true)
        }
    }), cyc_r, map_keys(known));
    (roots, edges, dead0)
}

/// Step block instructions `[i, lim)` starting from converged block in-state `st`, recording direct call sites `cs` and
/// verified closure-init `(L . (k . pfix-p))` observations `co` for `(bl "rt_rem_slot")` indices in `init-m`.
// local
fn xav_a64_gc_io_step_blk(imap: Vec<Val>, i: i64, lim: i64, st: Vec<Val>, meta_ngc: i64, sn: XaiStrSet, ln: XaiStrSet, lf: XaiStrIntMap, known: XaiStrSet, init_m: HashMap<Val, Val>, fnm: String, cs: Vec<Val>, co: Vec<Val>) -> (bool, Vec<Val>, bool, Vec<Val>, Vec<Val>) {
    if (i >= lim) {
        (true, st, None, cs, co)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        let next_brk = ((al_wrap((i + 1)) < lim) && al_eq(head(al_at(imap, al_wrap((i + 1)))), sym("brk")));
        if al_eq(op, sym("brk")) {
            (true, st, true, cs, co)
        } else if (al_eq(op, sym("bl")) &&
            stringp(xav_i1(ins)) &&
            al_truthy(&(xav_a64_trap_lbl_p(xav_i1(ins)))) &&
            al_truthy(&(next_brk))) {
            (true, st, true, cs, co)
        } else {
            let cs1 = if (al_eq(op, sym("bl")) && stringp(xav_i1(ins)) && known.contains_key(xav_i1(ins))) {
                cons(cons(xav_i1(ins), cons((al_at(st, 14) & 255), al_map_get_or(al_at(st, 15), 133, 0))), cs)
            } else {
                cs
            };
            let co1 = if (al_eq(op, sym("bl")) && init_m.contains_key(i)) {
                {
                    let lk = init_m.get(i);
                    cons(cons(head(lk), cons(tail(lk), xav_a64_gc_reg_pfix_p(1, al_at(st, 14)))), co)
                }
            } else {
                co
            };
            let (ok, nst, _msg) = xav_a64_gc_step_inst(ins, st, meta_ngc, sn, ln, lf, fnm, i);
            if (!al_truthy(&(ok))) {
                (None, nst, None, cs1, co1)
            } else if (al_eq(op, sym("bl")) &&
                stringp(xav_i1(ins)) &&
                (!((al_map_get_or(lf, xav_i1(ins), 0) & 2048) == 0))) {
                (true, nst, true, cs1, co1)
            } else {
                xav_a64_gc_io_step_blk(imap, al_wrap((i + 1)), lim, nst, meta_ngc, sn, ln, lf, known, init_m, fnm, cs1, co1)
            }
        }
    }
}

/// True when `tgt` is a non-returning trap or unwind runtime label (`rt_unwind_return` never returns to the caller).
// local
fn xav_a64_gc_noret_lbl_p(tgt: Val, noret: XaiStrSet) -> bool {
    if stringp(tgt) {
        al_or(xav_a64_trap_lbl_p(tgt), || ((tgt == "rt_unwind_return") || noret.contains_key(tgt)))
    } else {
        None
    }
}

/// True when block `bi` in `bmap`/`imap` has no normal return or non-`noret` external tail-exit (pure MIR check).
// local
fn xav_a64_gc_blk_noret_p(imap: Vec<Val>, s: i64, e: i64, bi: i64, nb: i64, l2b: XaiStrIntMap, jtbls: Vec<Val>, noret: XaiStrSet) -> bool {
    let last_i = al_wrap((e - 1));
    let ins = (if (last_i >= s) { al_at(imap, last_i) } else { None });
    let top = (if pairp(ins) { head(ins) } else { None });
    let __xar_case_k = top;
    if __xar_case_k == sym("ret") {
        None
    } else if __xar_case_k == sym("brk") {
        true
    } else if __xar_case_k == sym("br") {
        let (is_jt, tlbl, _jr) = xav_a64_match_jtbl_br(imap, s, last_i, xav_i1(ins));
        if al_truthy(&(is_jt)) {
            (stringp(tlbl) && pairp(xav_a64_gc_find_jtbl(jtbls, tlbl)))
        } else {
            None
        }
    } else if __xar_case_k == sym("b") {
        let tgt = xav_i1(ins);
        if (al_map_get_or(l2b, xav_lbl_key(tgt), -1) >= 0) {
            true
        } else {
            xav_a64_gc_noret_lbl_p(tgt, noret)
        }
    } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
        let tgt = (if (al_eq(top, sym("tbz")) || al_eq(top, sym("tbnz"))) { xav_i3(ins) } else { xav_i2(ins) });
        if (al_map_get_or(l2b, xav_lbl_key(tgt), -1) >= 0) {
            true
        } else {
            xav_a64_gc_noret_lbl_p(tgt, noret)
        }
    } else {
        (al_wrap((bi + 1)) < nb)
    }
}

/// True when every block `[bi, nb)` of one MIR function satisfies `xav-a64-gc-blk-noret-p`.
// local
fn xav_a64_gc_fn_noret_p(bmap: Vec<Val>, imap: Vec<Val>, bi: i64, nb: i64, l2b: XaiStrIntMap, jtbls: Vec<Val>, noret: XaiStrSet) -> bool {
    if (bi >= nb) {
        true
    } else if al_truthy(&(xav_a64_gc_blk_noret_p(imap, head(al_at(bmap, bi)), tail(al_at(bmap, bi)), bi, nb, l2b, jtbls, noret))) {
        xav_a64_gc_fn_noret_p(bmap, imap, al_wrap((bi + 1)), nb, l2b, jtbls, noret)
    } else {
        None
    }
}

/// Compute MIR-proven non-returning function set `noret` over `mir-fns` (bounded 4-pass LFP: zero `ret`s, only traps/unwinds).
// local
fn xav_a64_gc_noret_set(mir_fns: Vec<Val>, cfgm: HashMap<Val, Val>, noret: XaiStrSet, rem: i64) -> XaiStrSet {
    if (rem <= 0) {
        noret
    } else {
        let n1 = xav_list_fold((|m: XaiStrSet, fe: Vec<Val>| -> XaiStrSet {
            let fnm = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { "" });
            if ((fnm == "") || m.contains_key(fnm)) {
                m
            } else {
                let c = al_map_get_or(cfgm, fnm, None);
                let imap = (if pairp(c) { nth(0, c) } else { apply(vec, nth(4, fe)) });
                let ix = if pairp(c) {
                    None
                } else {
                    xav_a64_index_loop(nth(4, fe), 0, 0, 0, None, None, HashMap::new(), HashMap::new())
                };
                let bmap = (if pairp(c) { nth(1, c) } else { apply(vec, nth(0, ix)) });
                let l2b = (if pairp(c) { nth(3, c) } else { nth(1, ix) });
                let jtbls = (if (xav_list_len(fe) >= 6) { nth(5, fe) } else { None });
                if al_truthy(&(xav_a64_gc_fn_noret_p(bmap, imap, 0, bmap.len(), l2b, jtbls, m))) {
                    map_put(m, fnm, true)
                } else {
                    m
                }
            }
        }), noret, mir_fns);
        if (n1.len() == noret.len()) {
            n1
        } else {
            xav_a64_gc_noret_set(mir_fns, cfgm, n1, al_wrap((rem - 1)))
        }
    }
}

/// Refine `st` on the taken edge of a conditional tail-call (`cbz`/`cbnz`/`bcond`) before reading outgoing `pfix` args.
// local
fn xav_a64_gc_cond_taken_st(st: Vec<Val>, top: Symbol, ins: Vec<Val>) -> Vec<Val> {
    let cfxm = al_at(st, 12);
    let cinv = al_at(st, 13);
    let cc = (if al_eq(top, sym("bcond")) { xav_i1(ins) } else { "" });
    let eq_p = ((cc == "eq") || (cc == "e"));
    let ne_p = (cc == "ne");
    let cc_ev = if (al_eq(top, sym("bcond")) && (cinv <= -4) && (cinv >= -19) && (!(cfxm == 0))) {
        xav_a64_nzcv_cc_eval(cc, al_wrap((-4 - cinv)))
    } else {
        -1
    };
    if (al_eq(top, sym("bcond")) && al_truthy(&(eq_p)) && (cinv == -1) && (!(cfxm == 0))) {
        xav_a64_gc_refine_fx(st, cfxm)
    } else if (al_eq(top, sym("bcond")) && al_truthy(&(ne_p)) && (cinv == -3) && (!(cfxm == 0))) {
        xav_a64_gc_refine_fx(st, cfxm)
    } else if (cc_ev == 0) {
        xav_a64_gc_refine_fx(st, cfxm)
    } else if al_eq(top, sym("cbz")) {
        xav_a64_gc_refine_cbz(st, xav_i1(ins), cfxm, cinv)
    } else if (al_eq(top, sym("cbnz")) &&
        al_truthy(&(fixnump(xav_i1(ins)))) &&
        (xav_i1(ins) >= 0) &&
        (xav_i1(ins) < 31) &&
        (al_at(st, 15)).contains_key(al_wrap((750 + xav_i1(ins))))) {
        xav_a64_gc_refine_fx(st, (al_at(st, 15)).get(al_wrap((750 + xav_i1(ins)))))
    } else {
        st
    }
}

/// Scan all converged reachable blocks `bis` in `in-m` to compute `(values ok ret-mask call-sites clo-obs)` for one function.
// local
fn xav_a64_gc_collect_fn_io(bis: Vec<Val>, in_m: HashMap<Val, Val>, bmap: Vec<Val>, imap: Vec<Val>, l2b: XaiStrIntMap, jtbls: Vec<Val>, meta_ngc: i64, sn: XaiStrSet, ln: XaiStrSet, lf: XaiStrIntMap, rp: XaiStrIntMap, known: XaiStrSet, noret: XaiStrSet, init_m: HashMap<Val, Val>, fnm: String, rm: i64, cs: Vec<Val>, co: Vec<Val>) -> (bool, i64, Vec<Val>, Vec<Val>) {
    if bis.is_none() {
        (true, rm, cs, co)
    } else {
        let bi = head(bis);
        let st = in_m.get(bi);
        let br = al_at(bmap, bi);
        let s = head(br);
        let e = tail(br);
        let last_i = al_wrap((e - 1));
        let last_ins = (if (last_i >= s) { al_at(imap, last_i) } else { None });
        let top = (if pairp(last_ins) { head(last_ins) } else { None });
        let is_term = {
            let __xar_case_k = top;
            if __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        };
        let body_end = (if al_truthy(&(is_term)) { last_i } else { e });
        let (ok, st1, dead, cs1, co1) = xav_a64_gc_io_step_blk(imap, s, body_end, st, meta_ngc, sn, ln, lf, known, init_m, fnm, cs, co);
        if (!al_truthy(&(ok))) {
            (None, 0, cs1, co1)
        } else if al_truthy(&(dead)) {
            xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, rm, cs1, co1)
        } else if (!al_truthy(&(is_term))) {
            let rm1 = (if (al_wrap((bi + 1)) < bmap.len()) { rm } else { 0 });
            xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, rm1, cs1, co1)
        } else if al_eq(top, sym("ret")) {
            let g = (al_at(st1, 14) & 255);
            let x0_nil = (al_map_get_or(al_at(st1, 9), 0, -1) == 7);
            let nf = if ((!((g & 1) == 0)) || al_truthy(&(x0_nil)) || (al_map_get_or(al_at(st1, 15), 600, 0) == 5)) {
                512
            } else {
                0
            };
            let pr = if ((al_map_get_or(al_at(st1, 15), 136, 0) == 1) ||
                    (al_map_get_or(al_at(st1, 15), 137, 0) == 1) ||
                    al_truthy(&(x0_nil))) {
                1024
            } else {
                0
            };
            let mvc = if (al_map_get_or(al_at(st1, 15), 151, 0) == 1) {
                al_map_get_or(al_at(st1, 15), 150, 0)
            } else {
                0
            };
            let mvd = (if (mvc >= 2) { al_wrap(((g & al_wrap((xav_bit(mvc) - 2))) << 11)) } else { 0 });
            xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, (rm & (g | (nf | (pr | mvd)))), cs1, co1)
        } else if al_eq(top, sym("brk")) {
            xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, rm, cs1, co1)
        } else if al_eq(top, sym("br")) {
            let (is_jt, tlbl, _jr) = xav_a64_match_jtbl_br(imap, s, last_i, xav_i1(last_ins));
            let tgts = (if (al_truthy(&(is_jt)) && stringp(tlbl)) { xav_a64_gc_find_jtbl(jtbls, tlbl) } else { None });
            let rm1 = (if (al_truthy(&(is_jt)) && pairp(tgts)) { rm } else { 0 });
            xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, rm1, cs1, co1)
        } else if al_eq(top, sym("b")) {
            let tgt = xav_i1(last_ins);
            let ti = al_map_get_or(l2b, xav_lbl_key(tgt), -1);
            let pr_s = (if (al_map_get_or(al_at(st1, 15), 136, 0) == 1) { 1024 } else { 0 });
            if (ti >= 0) {
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, rm, cs1, co1)
            } else if al_truthy(&(xav_a64_gc_noret_lbl_p(tgt, noret))) {
                let cs2 = if (stringp(tgt) && known.contains_key(tgt)) {
                    cons(cons(tgt, cons((al_at(st1, 14) & 255), al_map_get_or(al_at(st1, 15), 133, 0))), cs1)
                } else {
                    cs1
                };
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, rm, cs2, co1)
            } else if (stringp(tgt) && al_truthy(&(xav_a64_gc_rt_fix_ret_p(tgt)))) {
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, (rm & (513 | pr_s)), cs1, co1)
            } else if ((tgt == "rt_tail_guard") && (al_at(st1, 9)).contains_key(11) && ((al_at(st1, 9)).get(11) == 1)) {
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, (rm & (513 | pr_s)), cs1, co1)
            } else if (stringp(tgt) && known.contains_key(tgt)) {
                let cs2 = cons(cons(tgt, cons((al_at(st1, 14) & 255), al_map_get_or(al_at(st1, 15), 133, 0))), cs1);
                let trp = al_map_get_or(rp, tgt, 0);
                let pr_t = if ((pr_s > 0) ||
                        ((!((trp & 1024) == 0)) && (!((al_map_get_or(al_at(st1, 15), 135, 0) & 1) == 0)))) {
                    1024
                } else {
                    0
                };
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, (rm & ((trp & 520959) | pr_t)), cs2, co1)
            } else {
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, 0, cs1, co1)
            }
        } else {
            let tgt = if (al_eq(top, sym("tbz")) || al_eq(top, sym("tbnz"))) {
                xav_i3(last_ins)
            } else {
                xav_i2(last_ins)
            };
            let ti = al_map_get_or(l2b, xav_lbl_key(tgt), -1);
            let st_t = (if (ti >= 0) { st1 } else { xav_a64_gc_cond_taken_st(st1, top, last_ins) });
            let pr_s = (if (al_map_get_or(al_at(st_t, 15), 136, 0) == 1) { 1024 } else { 0 });
            if ((ti >= 0) || al_truthy(&(xav_a64_gc_noret_lbl_p(tgt, noret)))) {
                let cs2 = if ((ti < 0) && stringp(tgt) && known.contains_key(tgt)) {
                    cons(cons(tgt, cons((al_at(st_t, 14) & 255), al_map_get_or(al_at(st_t, 15), 133, 0))), cs1)
                } else {
                    cs1
                };
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, rm, cs2, co1)
            } else if (stringp(tgt) && al_truthy(&(xav_a64_gc_rt_fix_ret_p(tgt)))) {
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, (rm & (513 | pr_s)), cs1, co1)
            } else if (stringp(tgt) && known.contains_key(tgt)) {
                let cs2 = cons(cons(tgt, cons((al_at(st_t, 14) & 255), al_map_get_or(al_at(st_t, 15), 133, 0))), cs1);
                let trp = al_map_get_or(rp, tgt, 0);
                let pr_t = if ((pr_s > 0) ||
                        ((!((trp & 1024) == 0)) && (!((al_map_get_or(al_at(st_t, 15), 135, 0) & 1) == 0)))) {
                    1024
                } else {
                    0
                };
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, (rm & ((trp & 520959) | pr_t)), cs2, co1)
            } else {
                xav_a64_gc_collect_fn_io(tail(bis), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, 0, cs1, co1)
            }
        }
    }
}

/// Run MIR `pfix` worklist on one function `fe` under current `(ap, rp, cf, lf)`, returning `(values ok ret-mask eg ee cs co)`.
// local
fn xav_a64_gc_mir_scan_fn(fe: Vec<Val>, cfg: Val, known: XaiStrSet, noret: XaiStrSet, sn: XaiStrSet, ln: XaiStrSet, lf: XaiStrIntMap, rp: XaiStrIntMap, ap: HashMap<Val, Val>, cf: XaiStrIntMap, init_m: HashMap<Val, Val>) -> (bool, i64, i64, i64, Vec<Val>, Vec<Val>) {
    let fnm = nth(0, fe);
    let meta_ngc = nth(1, fe);
    let insts = nth(4, fe);
    let jtbls = (if (xav_list_len(fe) >= 6) { nth(5, fe) } else { None });
    let imap = (if pairp(cfg) { nth(0, cfg) } else { apply(vec, insts) });
    let ix = if pairp(cfg) {
        None
    } else {
        xav_a64_index_loop(insts, 0, 0, 0, None, None, HashMap::new(), HashMap::new())
    };
    let bmap = (if pairp(cfg) { nth(1, cfg) } else { apply(vec, nth(0, ix)) });
    let l2b = (if pairp(cfg) { nth(3, cfg) } else { nth(1, ix) });
    let nb = bmap.len();
    let ap_e = al_map_get_or(ap, fnm, None);
    let epg = (if pairp(ap_e) { head(ap_e) } else { 0 });
    let epe = (if pairp(ap_e) { tail(ap_e) } else { 0 });
    let clom = al_map_get_or(cf, fnm, 0);
    let (ok, _msg, in_m) = xav_a64_gc_wl(
    vec![0],
    map_put(HashMap::new(), 0, xav_a64_gc_entry_st(epg, epe, clom)),
    bmap,
    imap,
    l2b,
    jtbls,
    meta_ngc,
    sn,
    ln,
    lf,
    fnm,
    0,
    al_wrap((256 + al_wrap((nb * 32))))
);
    if (!al_truthy(&(ok))) {
        (None, 0, 0, 0, None, None)
    } else {
        let st0 = in_m.get(0);
        let eg = (al_at(st0, 14) & 255);
        let ee = al_map_get_or(al_at(st0, 15), 128, 0);
        let (ok2, rm, cs, co) = xav_a64_gc_collect_fn_io(map_keys(in_m), in_m, bmap, imap, l2b, jtbls, meta_ngc, sn, ln, lf, rp, known, noret, init_m, fnm, 521983, None, None);
        (ok2, (if al_truthy(&(ok2)) { rm } else { 0 }), eg, ee, cs, co)
    }
}

/// Merge call-site `(tgt . (cg . ce))` list `cs` into `(values next-ap seen-call)` (narrowing `ap` via `fxand`).
// local
fn xav_a64_gc_apply_cs(cs: Vec<Val>, nap: HashMap<Val, Val>, seen: XaiStrSet) -> (HashMap<Val, Val>, XaiStrSet) {
    if cs.is_none() {
        (nap, seen)
    } else {
        let e = head(cs);
        let tgt = head(e);
        let cg = head(tail(e));
        let ce = tail(tail(e));
        if nap.contains_key(tgt) {
            let cur = nap.get(tgt);
            let ng = (head(cur) & cg);
            let ne = (tail(cur) & ce);
            let nap1 = (if ((ng == 0) && (ne == 0)) { map_del(nap, tgt) } else { map_put(nap, tgt, cons(ng, ne)) });
            xav_a64_gc_apply_cs(tail(cs), nap1, map_put(seen, tgt, true))
        } else {
            xav_a64_gc_apply_cs(tail(cs), nap, seen)
        }
    }
}

/// Drop every callee in `tgts` from `nap` (used fail-closed when a caller fails MIR verification).
// local
fn xav_a64_gc_drop_ap_tgts(tgts: Vec<Val>, nap: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if tgts.is_none() {
        nap
    } else {
        xav_a64_gc_drop_ap_tgts(tail(tgts), (if nap.contains_key(head(tgts)) { map_del(nap, head(tgts)) } else { nap }))
    }
}

/// True when any callee in `tgts` currently has an entry in `ap`.
// local
fn xav_a64_gc_calls_ap_p(tgts: Vec<Val>, ap: HashMap<Val, Val>) -> bool {
    if tgts.is_none() {
        None
    } else if ap.contains_key(head(tgts)) {
        true
    } else {
        xav_a64_gc_calls_ap_p(tail(tgts), ap)
    }
}

/// Merge fixvec flags (`fvx`, bit 8) with MIR-verified return-summary map `rp` (bits 0..7, 9, 10, 12..18) into combined `lf` map.
// local
fn xav_a64_gc_combine_lf(rp: XaiStrIntMap, fvx: XaiStrIntMap) -> XaiStrIntMap {
    al_map_fold((|m: XaiStrIntMap, k: String, v: i64| -> XaiStrIntMap {
        map_put(m, k, (al_map_get_or(m, k, 0) | (v & 521983)))
    }), fvx, rp)
}

/// Merge closure-init `(L . (k . pfix-p))` observations `co` into `(values next-cf cseen)`.
// local
fn xav_a64_gc_apply_co(co: Vec<Val>, ncf: XaiStrIntMap, cseen: XaiStrIntMap) -> (XaiStrIntMap, XaiStrIntMap) {
    if co.is_none() {
        (ncf, cseen)
    } else {
        let e = head(co);
        let tgt = head(e);
        let k = head(tail(e));
        let pf = tail(tail(e));
        let bit = xav_bit(k);
        if (!ncf.contains_key(tgt)) {
            xav_a64_gc_apply_co(tail(co), ncf, cseen)
        } else if al_truthy(&(pf)) {
            xav_a64_gc_apply_co(tail(co), ncf, map_put(cseen, tgt, (al_map_get_or(cseen, tgt, 0) | bit)))
        } else {
            let nv = (ncf.get(tgt) & (bit ^ -1));
            xav_a64_gc_apply_co(tail(co), (if (nv == 0) { map_del(ncf, tgt) } else { map_put(ncf, tgt, nv) }), cseen)
        }
    }
}

/// Drop every closure in `ls` from `ncf` (fail-closed when an allocating function fails MIR verification).
// local
fn xav_a64_gc_drop_cf(ls: Vec<Val>, ncf: XaiStrIntMap) -> XaiStrIntMap {
    if ls.is_none() {
        ncf
    } else {
        xav_a64_gc_drop_cf(tail(ls), (if ncf.contains_key(head(ls)) { map_del(ncf, head(ls)) } else { ncf }))
    }
}

/// True when any name in `ls` currently has an entry in `xai-str-int-map` `m`.
// local
fn xav_a64_gc_any_in_im_p(ls: Vec<Val>, m: XaiStrIntMap) -> bool {
    if ls.is_none() {
        None
    } else if m.contains_key(head(ls)) {
        true
    } else {
        xav_a64_gc_any_in_im_p(tail(ls), m)
    }
}

/// Scan backward up to `rem` straight-line instructions before `(bl "rt_alloc_clo")` at `i` for `(adr-lbl 0 L)` and `(movz 2 n 0)`.
// local
fn xav_a64_gc_clo_pre(imap: Vec<Val>, i: i64, rem: i64, flbl: Option<String>, nc: i64, w0: bool, w2: bool) -> (Option<String>, i64, i64) {
    if ((i < 0) || (rem <= 0) || (stringp(flbl) && (nc > 0))) {
        (flbl, nc, -1)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("br") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            (flbl, nc, -1)
        } else {
            let wm = xav_a64_gpr_write_mask(ins);
            let got_l = (
                (!al_truthy(&(w0))) &&
                (flbl.is_none() && (al_eq(op, sym("adr-lbl")) && ((xav_i1(ins) == 0) && stringp(xav_i2(ins)))))
            );
            let got_n = if (!al_truthy(&(w2))) {
                if (nc <= 0) {
                    if al_eq(op, sym("movz")) {
                        if (xav_i1(ins) == 2) {
                            if (xav_i3(ins) == 0) {
                                if al_truthy(&(fixnump(xav_i2(ins)))) {
                                    ((xav_i2(ins) >= 1) && (xav_i2(ins) <= 52))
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
            if al_truthy(&(got_l)) {
                if (nc > 0) {
                    (xav_i2(ins), nc, i)
                } else {
                    let (fl2, nc2, _i2) = xav_a64_gc_clo_pre(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i2(ins), nc, true, (if al_truthy(&(w2)) { w2 } else { (!((wm & 4) == 0)) }));
                    (fl2, nc2, i)
                }
            } else {
                xav_a64_gc_clo_pre(imap, al_wrap((i - 1)), al_wrap((rem - 1)), flbl, (if al_truthy(&(got_n)) { xav_i2(ins) } else { nc }), (if al_truthy(&(w0)) { w0 } else { (!((wm & 1) == 0)) }), (if al_truthy(&(w2)) { w2 } else { (!((wm & 4) == 0)) }))
            }
        }
    }
}

/// Match `ncaps` straight-line `(bl "rt_rem_slot")` capture-init blocks for closure `flbl` starting at `p`, recording `cidx -> (flbl . k)`.
// local
fn xav_a64_gc_clo_match_slots(imap: Vec<Val>, n: i64, p: i64, k: i64, ncaps: i64, flbl: String, coff: i64, im: HashMap<Val, Val>) -> (bool, HashMap<Val, Val>, i64) {
    if (k >= ncaps) {
        (true, im, p)
    } else if (p >= n) {
        (None, im, p)
    } else {
        let want = al_wrap((36 + al_wrap((8 * k))));
        let i0 = al_at(imap, p);
        let p1 = (if (al_eq(head(i0), sym("ldur-x")) &&
            (xav_i1(i0) == 0) &&
            (xav_i2(i0) == 29) &&
            (xav_i3(i0) == coff)) { al_wrap((p + 1)) } else { (if ((al_wrap((p + 1)) < n) &&
            al_eq(head(i0), sym("sub-i")) &&
            al_truthy(&(member(xav_i1(i0), vec![0, 17]))) &&
            (xav_i2(i0) == 29) &&
            (xav_i3(i0) == al_wrap((0 - coff))) &&
            (al_at(imap, al_wrap((p + 1))) == vec![sym("ldr-x"), 0, xav_i1(i0), 0])) { al_wrap((p + 2)) } else { (if (k == 0) { p } else { -1 }) }) });
        let p2 = (if ((p1 < 0) || (p1 >= n)) { -1 } else { (if (al_at(imap, p1) == vec![sym("add-i"), 0, 0, want]) { al_wrap((p1 + 1)) } else { (if ((al_wrap((p1 + 1)) < n) &&
            (al_at(imap, p1) == vec![sym("movz"), 17, want, 0]) &&
            (al_at(imap, al_wrap((p1 + 1))) == vec![sym("add-r"), 0, 0, 17])) { al_wrap((p1 + 2)) } else { -1 }) }) });
        let p3 = (if ((p2 < 0) || (p2 >= n)) { -1 } else { (if al_truthy(&({
            let ins2 = al_at(imap, p2);
            if al_truthy(&(member(head(ins2), vec![sym("ldur-x"), sym("ldr-x"), sym("mov-rr"), sym("movz"), sym("movn")]))) {
                (xav_i1(ins2) == 1)
            } else {
                None
            }
        })) { al_wrap((p2 + 1)) } else { (if ((al_wrap((p2 + 1)) < n) &&
            al_eq(head(al_at(imap, p2)), sym("sub-i")) &&
            al_truthy(&(member(xav_i1(al_at(imap, p2)), vec![1, 17]))) &&
            (xav_i2(al_at(imap, p2)) == 29) &&
            (al_at(imap, al_wrap((p2 + 1))) == vec![sym("ldr-x"), 1, xav_i1(al_at(imap, p2)), 0])) { al_wrap((p2 + 2)) } else { -1 }) }) });
        if ((p3 >= 0) && (p3 < n) && (al_at(imap, p3) == vec![sym("bl"), "rt_rem_slot"])) {
            xav_a64_gc_clo_match_slots(imap, n, al_wrap((p3 + 1)), al_wrap((k + 1)), ncaps, flbl, coff, map_put(im, p3, cons(flbl, k)))
        } else {
            (None, im, p)
        }
    }
}

/// Match spill of fresh closure `x0` to `[x29 + coff]` right after `(bl "rt_alloc_clo")` at `i` and its `ncaps` init slots.
// local
fn xav_a64_gc_clo_match_after(imap: Vec<Val>, n: i64, i: i64, flbl: String, ncaps: i64, im: HashMap<Val, Val>) -> (bool, HashMap<Val, Val>, i64) {
    let p = al_wrap((i + 1));
    if (p >= n) {
        (None, im, p)
    } else if al_truthy(&({
        let ins = al_at(imap, p);
        if (al_eq(head(ins), sym("stur-x")) || al_eq(head(ins), sym("str-x"))) {
            if (xav_i1(ins) == 0) {
                if (xav_i2(ins) == 29) {
                    (if al_truthy(&(fixnump(xav_i3(ins)))) { (xav_i3(ins) < 0) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    })) {
        xav_a64_gc_clo_match_slots(imap, n, al_wrap((p + 1)), 0, ncaps, flbl, xav_i3(al_at(imap, p)), im)
    } else if ((al_wrap((p + 1)) < n) &&
        al_eq(head(al_at(imap, p)), sym("sub-i")) &&
        (xav_i1(al_at(imap, p)) == 17) &&
        (xav_i2(al_at(imap, p)) == 29) &&
        al_truthy(&(fixnump(xav_i3(al_at(imap, p))))) &&
        (xav_i3(al_at(imap, p)) > 0) &&
        (al_at(imap, al_wrap((p + 1))) == vec![sym("str-x"), 0, 17, 0])) {
        xav_a64_gc_clo_match_slots(imap, n, al_wrap((p + 2)), 0, ncaps, flbl, al_wrap((0 - xav_i3(al_at(imap, p)))), im)
    } else {
        (None, im, p)
    }
}

/// True when non-init `(bl "rt_rem_slot")` at `i` writes to a non-tag-4 slot (preceded within 4 straight-line insts by `add-i 0 _ off` with `(off & 7) != 4`).
// local
fn xav_a64_gc_rem_nonclo_p(imap: Vec<Val>, i: i64, rem: i64) -> bool {
    if ((i < 0) || (rem <= 0)) {
        None
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("br") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            None
        } else if (al_eq(op, sym("add-i")) && (xav_i1(ins) == 0) && al_truthy(&(fixnump(xav_i3(ins))))) {
            (!((xav_i3(ins) & 7) == 4))
        } else if (!((xav_a64_gpr_write_mask(ins) & 1) == 0)) {
            None
        } else {
            xav_a64_gc_rem_nonclo_p(imap, al_wrap((i - 1)), al_wrap((rem - 1)))
        }
    }
}

/// Scan `imap[i..n)` of one MIR function for closure allocations, verified `rt_rem_slot` inits, and any potential closure mutation.
// local
fn xav_a64_gc_clo_scan_insts(imap: Vec<Val>, i: i64, n: i64, known: XaiStrSet, l2b: XaiStrIntMap, ok_mut: bool, cands: XaiStrIntMap, bad: XaiStrSet, im: HashMap<Val, Val>, aok: HashMap<Val, Val>, cl: Vec<Val>) -> (bool, XaiStrIntMap, XaiStrSet, HashMap<Val, Val>, Vec<Val>) {
    if ((!al_truthy(&(ok_mut))) || (i >= n)) {
        (ok_mut, cands, bad, im, cl)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if (al_eq(op, sym("bl")) && (xav_i1(ins) == "rt_alloc_clo")) {
            let (flbl, nc, lidx) = xav_a64_gc_clo_pre(imap, al_wrap((i - 1)), 5, None, 0, None, None);
            if (stringp(flbl) && known.contains_key(flbl) && (nc > 0) && (lidx >= 0)) {
                let (mok, im1, pnext) = xav_a64_gc_clo_match_after(imap, n, i, flbl, nc, im);
                let prev = al_map_get_or(cands, flbl, -1);
                let good = (if al_truthy(&(mok)) { ((prev < 0) || (prev == nc)) } else { None });
                xav_a64_gc_clo_scan_insts(imap, (if al_truthy(&(good)) { pnext } else { al_wrap((i + 1)) }), n, known, l2b, ok_mut, (if al_truthy(&(good)) { map_put(cands, flbl, nc) } else { cands }), (if al_truthy(&(good)) { bad } else { map_put(bad, flbl, true) }), (if al_truthy(&(good)) { im1 } else { im }), (if al_truthy(&(good)) { map_put(aok, lidx, true) } else { aok }), (if al_truthy(&(good)) { cons(flbl, cl) } else { cl }))
            } else {
                xav_a64_gc_clo_scan_insts(imap, al_wrap((i + 1)), n, known, l2b, ok_mut, cands, (if stringp(flbl) { map_put(bad, flbl, true) } else { bad }), im, aok, cl)
            }
        } else if (al_eq(op, sym("bl")) && (xav_i1(ins) == "rt_rem_slot") && (!im.contains_key(i))) {
            xav_a64_gc_clo_scan_insts(imap, al_wrap((i + 1)), n, known, l2b, xav_a64_gc_rem_nonclo_p(imap, al_wrap((i - 1)), 4), cands, bad, im, aok, cl)
        } else if (al_eq(op, sym("bl")) || al_eq(op, sym("b"))) {
            let tgt = xav_i1(ins);
            xav_a64_gc_clo_scan_insts(imap, al_wrap((i + 1)), n, known, l2b, ok_mut, cands, if (stringp(tgt) &&
                    known.contains_key(tgt) &&
                    (al_eq(op, sym("bl")) || (!l2b.contains_key(xav_lbl_key(tgt))))) {
                map_put(bad, tgt, true)
            } else {
                bad
            }, im, aok, cl)
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
                true
            } else {
                None
            }
        })) {
            let tgt = (if (al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) { xav_i3(ins) } else { xav_i2(ins) });
            xav_a64_gc_clo_scan_insts(imap, al_wrap((i + 1)), n, known, l2b, ok_mut, cands, if (stringp(tgt) && known.contains_key(tgt) && (!l2b.contains_key(xav_lbl_key(tgt)))) {
                map_put(bad, tgt, true)
            } else {
                bad
            }, im, aok, cl)
        } else if (al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add"))) {
            let lbl = xav_i2(ins);
            let bad1 = if al_truthy(&(xav_sclo_lbl_p(lbl))) {
                xav_a64_gc_put_strs(xav_sclo_code_lbls(lbl), bad)
            } else {
                bad
            };
            let bad2 = if (stringp(lbl) &&
                    known.contains_key(lbl) &&
                    (!aok.contains_key(i)) &&
                    (!(al_eq(op, sym("adr-lbl")) &&
                        (xav_i1(ins) == 0) &&
                        al_truthy(&(xav_a64_gc_clo_adr_ahead_p(imap, al_wrap((i + 1)), n, 5)))))) {
                map_put(bad1, lbl, true)
            } else {
                bad1
            };
            xav_a64_gc_clo_scan_insts(imap, al_wrap((i + 1)), n, known, l2b, ok_mut, cands, bad2, im, aok, cl)
        } else {
            let (is_st, base, lo, hi) = xav_a64_store_span(ins);
            let st_bad = if al_truthy(&(is_st)) {
                if al_truthy(&(member(op, vec![sym("stur-x"), sym("str-x"), sym("stp-off")]))) {
                    (
                        (!(base == 28)) &&
                        (
                            (!(base == 29)) &&
                            (
                                (!(base == 31)) &&
                                (
                                    (lo >= 36) &&
                                    (((lo & 7) == 4) || ((al_wrap((hi - lo)) > 8) && ((al_wrap((lo + 8)) & 7) == 4)))
                                )
                            )
                        )
                    )
                } else {
                    None
                }
            } else {
                None
            };
            xav_a64_gc_clo_scan_insts(imap, al_wrap((i + 1)), n, known, l2b, (if al_truthy(&(ok_mut)) { (!al_truthy(&(st_bad))) } else { None }), cands, bad, im, aok, cl)
        }
    }
}

/// True when `(bl "rt_alloc_clo")` follows `(adr-lbl 0 L)` within `rem` straight-line instructions without overwriting `x0`.
// local
fn xav_a64_gc_clo_adr_ahead_p(imap: Vec<Val>, i: i64, n: i64, rem: i64) -> bool {
    if ((i >= n) || (rem <= 0)) {
        None
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if (al_eq(op, sym("bl")) && (xav_i1(ins) == "rt_alloc_clo")) {
            true
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("br") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            None
        } else if (!((xav_a64_gpr_write_mask(ins) & 1) == 0)) {
            None
        } else {
            xav_a64_gc_clo_adr_ahead_p(imap, al_wrap((i + 1)), n, al_wrap((rem - 1)))
        }
    }
}

/// Scan all MIR functions for eligible immutable closures, returning `(values cf0 init-all clo-by)`.
// local
fn xav_a64_gc_clo_scan_all(fents: Vec<Val>, cfgm: HashMap<Val, Val>, known: XaiStrSet, ok_mut: bool, cands: XaiStrIntMap, bad: XaiStrSet, init_all: HashMap<Val, Val>, clo_by: HashMap<Val, Val>) -> (bool, XaiStrIntMap, XaiStrSet, HashMap<Val, Val>, HashMap<Val, Val>) {
    if ((!al_truthy(&(ok_mut))) || fents.is_none()) {
        (ok_mut, cands, bad, init_all, clo_by)
    } else {
        let fe = head(fents);
        let fnm = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { "" });
        if (fnm == "") {
            xav_a64_gc_clo_scan_all(tail(fents), cfgm, known, ok_mut, cands, bad, init_all, clo_by)
        } else {
            let c = al_map_get_or(cfgm, fnm, None);
            let imap = (if pairp(c) { nth(0, c) } else { apply(vec, nth(4, fe)) });
            let l2b = if pairp(c) {
                nth(3, c)
            } else {
                nth(1, xav_a64_index_loop(nth(4, fe), 0, 0, 0, None, None, HashMap::new(), HashMap::new()))
            };
            let (om1, c1, b1, im1, cl1) = xav_a64_gc_clo_scan_insts(imap, 0, imap.len(), known, l2b, ok_mut, cands, bad, HashMap::new(), HashMap::new(), None);
            xav_a64_gc_clo_scan_all(tail(fents), cfgm, known, om1, c1, b1, (if (im1.len() > 0) { map_put(init_all, fnm, im1) } else { init_all }), (if pairp(cl1) { map_put(clo_by, fnm, cl1) } else { clo_by }))
        }
    }
}

/// Build `(values cf0 init-all clo-by)` over `mir-fns` (fail-closed empty maps if any potential closure mutation exists).
// local
fn xav_a64_gc_clo_scan_mod(mir_fns: Vec<Val>, lmod: Val, cfgm: HashMap<Val, Val>, known: XaiStrSet) -> (XaiStrIntMap, HashMap<Val, Val>, HashMap<Val, Val>) {
    let (aexp, awp) = xav_a64_gc_air_entry_sets(mir_fns, lmod, HashMap::new(), HashMap::new());
    let (ok_mut, cands, bad, init_all, clo_by) = xav_a64_gc_clo_scan_all(mir_fns, cfgm, known, true, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    if ((!al_truthy(&(ok_mut))) || (cands.len() == 0)) {
        (HashMap::new(), HashMap::new(), HashMap::new())
    } else {
        let cf0 = al_map_fold((|m: XaiStrIntMap, k: String, nc: i64| -> XaiStrIntMap {
            if (bad.contains_key(k) ||
                al_truthy(&(xav_env_ext_entry_p(k))) ||
                (k == "main") ||
                (k == "xfn_main") ||
                (k == "_start") ||
                aexp.contains_key(k) ||
                awp.contains_key(k)) {
                m
            } else {
                map_put(m, k, al_wrap((xav_bit(nc) - 1)))
            }
        }), HashMap::new(), cands);
        (cf0, init_all, clo_by)
    }
}

/// One MIR-GFP pass over `fents`, narrowing `ap` (formal params), `rp` (return bits), and `cf` (closure capture slots).
// local
fn xav_a64_gc_mir_gfp_pass(fents: Vec<Val>, cfgm: HashMap<Val, Val>, edges: HashMap<Val, Val>, known: XaiStrSet, noret: XaiStrSet, sn: XaiStrSet, ln: XaiStrSet, lf: XaiStrIntMap, init_all: HashMap<Val, Val>, clo_by: HashMap<Val, Val>, ap: HashMap<Val, Val>, rp: XaiStrIntMap, cf: XaiStrIntMap, nap: HashMap<Val, Val>, nrp: XaiStrIntMap, ncf: XaiStrIntMap, seen: XaiStrSet, cseen: XaiStrIntMap) -> (HashMap<Val, Val>, XaiStrIntMap, XaiStrIntMap, XaiStrSet, XaiStrIntMap) {
    if fents.is_none() {
        (nap, nrp, ncf, seen, cseen)
    } else {
        let fe = head(fents);
        let fnm = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { "" });
        let old_rp = al_map_get_or(rp, fnm, 0);
        let tgts = al_map_get_or(edges, fnm, None);
        let cl_tgts = al_map_get_or(clo_by, fnm, None);
        let need = if (old_rp > 0) {
            true
        } else {
            if ap.contains_key(fnm) {
                true
            } else {
                if cf.contains_key(fnm) {
                    true
                } else {
                    al_or(xav_a64_gc_calls_ap_p(tgts, ap), || xav_a64_gc_any_in_im_p(cl_tgts, cf))
                }
            }
        };
        if ((fnm == "") || (!al_truthy(&(need)))) {
            xav_a64_gc_mir_gfp_pass(tail(fents), cfgm, edges, known, noret, sn, ln, lf, init_all, clo_by, ap, rp, cf, nap, nrp, ncf, seen, cseen)
        } else {
            let (ok, rm, eg, ee, cs, co) = xav_a64_gc_mir_scan_fn(fe, al_map_get_or(cfgm, fnm, None), known, noret, sn, ln, lf, rp, ap, cf, al_map_get_or(init_all, fnm, HashMap::new()));
            if (!al_truthy(&(ok))) {
                xav_a64_gc_mir_gfp_pass(tail(fents), cfgm, edges, known, noret, sn, ln, lf, init_all, clo_by, ap, rp, cf, xav_a64_gc_drop_ap_tgts(tgts, (if nap.contains_key(fnm) { map_del(nap, fnm) } else { nap })), nrp, xav_a64_gc_drop_cf(cl_tgts, (if ncf.contains_key(fnm) { map_del(ncf, fnm) } else { ncf })), seen, cseen)
            } else {
                let nm = (old_rp & rm);
                let nrp1 = (if (nm > 0) { map_put(nrp, fnm, nm) } else { nrp });
                let nap0 = if nap.contains_key(fnm) {
                    {
                        let cur = nap.get(fnm);
                        let ng = (head(cur) & eg);
                        let ne = (tail(cur) & ee);
                        if ((ng == 0) && (ne == 0)) {
                            map_del(nap, fnm)
                        } else {
                            map_put(nap, fnm, cons(ng, ne))
                        }
                    }
                } else {
                    nap
                };
                let (nap1, seen1) = xav_a64_gc_apply_cs(cs, nap0, seen);
                let (ncf1, cseen1) = xav_a64_gc_apply_co(co, ncf, cseen);
                xav_a64_gc_mir_gfp_pass(tail(fents), cfgm, edges, known, noret, sn, ln, lf, init_all, clo_by, ap, rp, cf, nap1, nrp1, ncf1, seen1, cseen1)
            }
        }
    }
}

/// True when two `(gpr . ex)` `ap` maps are identical (zero `map-keys` sort).
// local
fn xav_a64_gc_ap_eq_p(a: HashMap<Val, Val>, b: HashMap<Val, Val>) -> bool {
    if (a.len() == b.len()) {
        al_map_fold((|ok: bool, k: String, va| -> bool {
            if al_truthy(&(ok)) {
                if b.contains_key(k) {
                    {
                        let vb = b.get(k);
                        ((head(va) == head(vb)) && (tail(va) == tail(vb)))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }), true, a)
    } else {
        None
    }
}

/// True when two `xai-str-int-map` return-mask maps are identical (zero `map-keys` sort).
// local
fn xav_a64_gc_rp_eq_p(a: XaiStrIntMap, b: XaiStrIntMap) -> bool {
    if (a.len() == b.len()) {
        al_map_fold((|ok: bool, k: String, va: i64| -> bool {
            (if al_truthy(&(ok)) { (b.contains_key(k) && (va == b.get(k))) } else { None })
        }), true, a)
    } else {
        None
    }
}

/// Push `k` onto worklist `wl` when not already queued in `inq`.
// local
fn xav_a64_gc_wl_push1(k: String, wl: Vec<Val>, inq: XaiStrSet) -> (Vec<Val>, XaiStrSet) {
    if ((k == "") || inq.contains_key(k)) {
        (wl, inq)
    } else {
        (cons(k, wl), map_put(inq, k, true))
    }
}

/// Push every name in `xs` onto worklist `wl` when not already queued in `inq`.
// local
fn xav_a64_gc_wl_push(xs: Vec<Val>, wl: Vec<Val>, inq: XaiStrSet) -> (Vec<Val>, XaiStrSet) {
    if xs.is_none() {
        (wl, inq)
    } else {
        let (w1, q1) = xav_a64_gc_wl_push1(head(xs), wl, inq);
        xav_a64_gc_wl_push(tail(xs), w1, q1)
    }
}

/// Narrow `ap` by call-site list `cs`, enqueuing every callee whose `(gpr . ex)` mask shrank.
// local
fn xav_a64_gc_apply_cs_wl(cs: Vec<Val>, ap: HashMap<Val, Val>, wl: Vec<Val>, inq: XaiStrSet) -> (HashMap<Val, Val>, Vec<Val>, XaiStrSet) {
    if cs.is_none() {
        (ap, wl, inq)
    } else {
        let e = head(cs);
        let tgt = head(e);
        let cg = head(tail(e));
        let ce = tail(tail(e));
        if (!ap.contains_key(tgt)) {
            xav_a64_gc_apply_cs_wl(tail(cs), ap, wl, inq)
        } else {
            let cur = ap.get(tgt);
            let ng = (head(cur) & cg);
            let ne = (tail(cur) & ce);
            if ((ng == head(cur)) && (ne == tail(cur))) {
                xav_a64_gc_apply_cs_wl(tail(cs), ap, wl, inq)
            } else {
                let ap1 = (if ((ng == 0) && (ne == 0)) { map_del(ap, tgt) } else { map_put(ap, tgt, cons(ng, ne)) });
                let (w1, q1) = xav_a64_gc_wl_push1(tgt, wl, inq);
                xav_a64_gc_apply_cs_wl(tail(cs), ap1, w1, q1)
            }
        }
    }
}

/// Narrow `cf` by closure-init `(L . (k . pfix-p))` list `co`, enqueuing every closure whose capture mask shrank.
// local
fn xav_a64_gc_apply_co_wl(co: Vec<Val>, cf: XaiStrIntMap, wl: Vec<Val>, inq: XaiStrSet) -> (XaiStrIntMap, Vec<Val>, XaiStrSet) {
    if co.is_none() {
        (cf, wl, inq)
    } else {
        let e = head(co);
        let tgt = head(e);
        let k = head(tail(e));
        let pf = tail(tail(e));
        if (al_truthy(&(pf)) || (!cf.contains_key(tgt))) {
            xav_a64_gc_apply_co_wl(tail(co), cf, wl, inq)
        } else {
            let cur = cf.get(tgt);
            let nv = (cur & (xav_bit(k) ^ -1));
            if (nv == cur) {
                xav_a64_gc_apply_co_wl(tail(co), cf, wl, inq)
            } else {
                let cf1 = (if (nv == 0) { map_del(cf, tgt) } else { map_put(cf, tgt, nv) });
                let (w1, q1) = xav_a64_gc_wl_push1(tgt, wl, inq);
                xav_a64_gc_apply_co_wl(tail(co), cf1, w1, q1)
            }
        }
    }
}

/// Fail-closed drop of `tgts` from `ap`, enqueuing every target that was actually removed.
// local
fn xav_a64_gc_drop_ap_wl(tgts: Vec<Val>, ap: HashMap<Val, Val>, wl: Vec<Val>, inq: XaiStrSet) -> (HashMap<Val, Val>, Vec<Val>, XaiStrSet) {
    if tgts.is_none() {
        (ap, wl, inq)
    } else {
        let t1 = head(tgts);
        if (!ap.contains_key(t1)) {
            xav_a64_gc_drop_ap_wl(tail(tgts), ap, wl, inq)
        } else {
            let (w1, q1) = xav_a64_gc_wl_push1(t1, wl, inq);
            xav_a64_gc_drop_ap_wl(tail(tgts), map_del(ap, t1), w1, q1)
        }
    }
}

/// Fail-closed drop of `tgts` from `cf`, enqueuing every closure that was actually removed.
// local
fn xav_a64_gc_drop_cf_wl(tgts: Vec<Val>, cf: XaiStrIntMap, wl: Vec<Val>, inq: XaiStrSet) -> (XaiStrIntMap, Vec<Val>, XaiStrSet) {
    if tgts.is_none() {
        (cf, wl, inq)
    } else {
        let t1 = head(tgts);
        if (!cf.contains_key(t1)) {
            xav_a64_gc_drop_cf_wl(tail(tgts), cf, wl, inq)
        } else {
            let (w1, q1) = xav_a64_gc_wl_push1(t1, wl, inq);
            xav_a64_gc_drop_cf_wl(tail(tgts), map_del(cf, t1), w1, q1)
        }
    }
}

/// Seed worklist `(wl . inq)` with functions affected by round-0 shrinkage in `(ap, rp, cf)` via `rev` caller edges.
// local
fn xav_a64_gc_diff_wl(ap: HashMap<Val, Val>, nap: HashMap<Val, Val>, rp: XaiStrIntMap, nrp: XaiStrIntMap, cf: XaiStrIntMap, ncf: XaiStrIntMap, rev: HashMap<Val, Val>) -> (Vec<Val>, XaiStrSet) {
    let p1 = al_map_fold((|st: (Val, Val), k: String, va| -> (Val, Val) {
        let vb = al_map_get_or(nap, k, None);
        if (pairp(vb) && (head(va) == head(vb)) && (tail(va) == tail(vb))) {
            st
        } else if tail(st).contains_key(k) {
            st
        } else {
            cons(cons(k, head(st)), map_put(tail(st), k, true))
        }
    }), cons(None, HashMap::new()), ap);
    let p2 = al_map_fold((|st: (Val, Val), k: String, va: i64| -> (Val, Val) {
        if (ncf.contains_key(k) && (va == ncf.get(k))) {
            st
        } else if tail(st).contains_key(k) {
            st
        } else {
            cons(cons(k, head(st)), map_put(tail(st), k, true))
        }
    }), p1, cf);
    let p3 = al_map_fold((|st: (Val, Val), k: String, va: i64| -> (Val, Val) {
        if (nrp.contains_key(k) && (va == nrp.get(k))) {
            st
        } else {
            xav_list_fold((|s: (Val, Val), c: String| -> (Val, Val) {
                if tail(s).contains_key(c) {
                    s
                } else {
                    cons(cons(c, head(s)), map_put(tail(s), c, true))
                }
            }), st, al_map_get_or(rev, k, None))
        }
    }), p2, rp);
    (head(p3), tail(p3))
}

/// Worklist-driven MIR-verified GFP loop over `(ap, rp, cf)` using reverse call edges `rev` and incremental `lf` updates.
// local
fn xav_a64_gc_mir_gfp_wl(wl: Vec<Val>, inq: XaiStrSet, fmap: HashMap<Val, Val>, cfgm: HashMap<Val, Val>, edges: HashMap<Val, Val>, rev: HashMap<Val, Val>, known: XaiStrSet, noret: XaiStrSet, sn: XaiStrSet, ln: XaiStrSet, fvx: XaiStrIntMap, lf: XaiStrIntMap, init_all: HashMap<Val, Val>, clo_by: HashMap<Val, Val>, ap: HashMap<Val, Val>, rp: XaiStrIntMap, cf: XaiStrIntMap, rem: i64) -> (HashMap<Val, Val>, XaiStrIntMap, XaiStrIntMap) {
    if (wl.is_none() || ((ap.len() == 0) && (rp.len() == 0) && (cf.len() == 0))) {
        (ap, rp, cf)
    } else if (rem <= 0) {
        (HashMap::new(), HashMap::new(), HashMap::new())
    } else {
        let fnm = head(wl);
        let wl0 = tail(wl);
        let inq0 = map_del(inq, fnm);
        let fe = al_map_get_or(fmap, fnm, None);
        let old_rp = al_map_get_or(rp, fnm, 0);
        let tgts = al_map_get_or(edges, fnm, None);
        let cl_tgts = al_map_get_or(clo_by, fnm, None);
        let need = if pairp(fe) {
            if (old_rp > 0) {
                true
            } else {
                if ap.contains_key(fnm) {
                    true
                } else {
                    if cf.contains_key(fnm) {
                        true
                    } else {
                        al_or(xav_a64_gc_calls_ap_p(tgts, ap), || xav_a64_gc_any_in_im_p(cl_tgts, cf))
                    }
                }
            }
        } else {
            None
        };
        if (!al_truthy(&(need))) {
            xav_a64_gc_mir_gfp_wl(wl0, inq0, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf, init_all, clo_by, ap, rp, cf, rem)
        } else {
            let (ok, rm, eg, ee, cs, co) = xav_a64_gc_mir_scan_fn(fe, al_map_get_or(cfgm, fnm, None), known, noret, sn, ln, lf, rp, ap, cf, al_map_get_or(init_all, fnm, HashMap::new()));
            if (!al_truthy(&(ok))) {
                let rp1 = (if (old_rp > 0) { map_del(rp, fnm) } else { rp });
                let lf1 = if (old_rp > 0) {
                    {
                        let fv = al_map_get_or(fvx, fnm, 0);
                        if (fv == 0) {
                            map_del(lf, fnm)
                        } else {
                            map_put(lf, fnm, fv)
                        }
                    }
                } else {
                    lf
                };
                let (ap1, w1, q1) = xav_a64_gc_drop_ap_wl(cons(fnm, tgts), ap, wl0, inq0);
                let (cf1, w2, q2) = xav_a64_gc_drop_cf_wl(cons(fnm, cl_tgts), cf, w1, q1);
                let (w3, q3) = if (old_rp > 0) {
    xav_a64_gc_wl_push(al_map_get_or(rev, fnm, None), w2, q2)
} else {
    (w2, q2)
};
                xav_a64_gc_mir_gfp_wl(w3, q3, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf1, init_all, clo_by, ap1, rp1, cf1, al_wrap((rem - 1)))
            } else {
                let nm = (old_rp & rm);
                let rp_chg = (!(nm == old_rp));
                let rp1 = (if (!al_truthy(&(rp_chg))) { rp } else { (if (nm > 0) { map_put(rp, fnm, nm) } else { map_del(rp, fnm) }) });
                let lf1 = if (!al_truthy(&(rp_chg))) {
                    lf
                } else {
                    {
                        let nlv = (al_map_get_or(fvx, fnm, 0) | (nm & 521983));
                        if (nlv == 0) {
                            map_del(lf, fnm)
                        } else {
                            map_put(lf, fnm, nlv)
                        }
                    }
                };
                let ap_e = al_map_get_or(ap, fnm, None);
                let ap_chg = (pairp(ap_e) && ((!((head(ap_e) & eg) == head(ap_e))) || (!((tail(ap_e) & ee) == tail(ap_e)))));
                let ap0 = if (!al_truthy(&(ap_chg))) {
                    ap
                } else {
                    {
                        let ng = (head(ap_e) & eg);
                        let ne = (tail(ap_e) & ee);
                        if ((ng == 0) && (ne == 0)) {
                            map_del(ap, fnm)
                        } else {
                            map_put(ap, fnm, cons(ng, ne))
                        }
                    }
                };
                let (w1, q1) = if al_truthy(&(rp_chg)) {
    xav_a64_gc_wl_push(al_map_get_or(rev, fnm, None), wl0, inq0)
} else {
    (wl0, inq0)
};
                let (w2, q2) = (if al_truthy(&(ap_chg)) { xav_a64_gc_wl_push1(fnm, w1, q1) } else { (w1, q1) });
                let (ap1, w3, q3) = xav_a64_gc_apply_cs_wl(cs, ap0, w2, q2);
                let (cf1, w4, q4) = xav_a64_gc_apply_co_wl(co, cf, w3, q3);
                xav_a64_gc_mir_gfp_wl(w4, q4, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf1, init_all, clo_by, ap1, rp1, cf1, al_wrap((rem - 1)))
            }
        }
    }
}

/// Run round 0 over `mir-fns` (pruning `seen`/`dead0`/`cseen`), then iterate the worklist GFP over `(ap, rp, cf)`.
// local
fn xav_a64_gc_mir_gfp_loop(mir_fns: Vec<Val>, cfgm: HashMap<Val, Val>, edges: HashMap<Val, Val>, rev: HashMap<Val, Val>, known: XaiStrSet, noret: XaiStrSet, sn: XaiStrSet, ln: XaiStrSet, fvx: XaiStrIntMap, dead0: XaiStrSet, init_all: HashMap<Val, Val>, clo_by: HashMap<Val, Val>, ap: HashMap<Val, Val>, rp: XaiStrIntMap, cf: XaiStrIntMap, rem: i64) -> (HashMap<Val, Val>, XaiStrIntMap, XaiStrIntMap) {
    if ((ap.len() == 0) && (rp.len() == 0) && (cf.len() == 0)) {
        (ap, rp, cf)
    } else if (rem <= 0) {
        (HashMap::new(), HashMap::new(), HashMap::new())
    } else {
        let lf0 = xav_a64_gc_combine_lf(rp, fvx);
        let (nap0, nrp0, ncf0, seen, cseen) = xav_a64_gc_mir_gfp_pass(mir_fns, cfgm, edges, known, noret, sn, ln, lf0, init_all, clo_by, ap, rp, cf, ap, HashMap::new(), cf, HashMap::new(), HashMap::new());
        let nap = al_map_fold((|m: HashMap<Val, Val>, k: String, v| -> HashMap<Val, Val> {
            if (seen.contains_key(k) || dead0.contains_key(k)) {
                map_put(m, k, v)
            } else {
                m
            }
        }), HashMap::new(), nap0);
        let nrp = al_map_fold((|m: XaiStrIntMap, k: String, v: i64| -> XaiStrIntMap {
            if dead0.contains_key(k) {
                m
            } else {
                map_put(m, k, v)
            }
        }), HashMap::new(), nrp0);
        let ncf = al_map_fold((|m: XaiStrIntMap, k: String, v: i64| -> XaiStrIntMap {
            let nv = (v & al_map_get_or(cseen, k, 0));
            if (nv == 0) {
                m
            } else {
                map_put(m, k, nv)
            }
        }), HashMap::new(), ncf0);
        let same = if al_truthy(&(xav_a64_gc_ap_eq_p(ap, nap))) {
            (if al_truthy(&(xav_a64_gc_rp_eq_p(rp, nrp))) { xav_a64_gc_rp_eq_p(cf, ncf) } else { None })
        } else {
            None
        };
        if al_truthy(&(same)) {
            (nap, nrp, ncf)
        } else {
            let fmap = xav_list_fold((|m: HashMap<Val, Val>, fe: Vec<Val>| -> HashMap<Val, Val> {
                if (pairp(fe) && stringp(nth(0, fe))) {
                    map_put(m, nth(0, fe), fe)
                } else {
                    m
                }
            }), HashMap::new(), mir_fns);
            let lf1 = xav_a64_gc_combine_lf(nrp, fvx);
            let (wl, inq) = xav_a64_gc_diff_wl(ap, nap, rp, nrp, cf, ncf, rev);
            xav_a64_gc_mir_gfp_wl(wl, inq, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf1, init_all, clo_by, nap, nrp, ncf, al_wrap((rem * al_wrap((fmap.len() + 1)))))
        }
    }
}

/// Build reverse call graph `callee -> list of callers` from `edges` (`caller -> list of callees`) via `map-fold`.
// local
fn xav_a64_gc_rev_edges(edges: HashMap<Val, Val>) -> HashMap<Val, Val> {
    al_map_fold((|acc: HashMap<Val, Val>, c: String, ts: Vec<Val>| -> HashMap<Val, Val> {
        xav_list_fold((|m: HashMap<Val, Val>, t1: String| -> HashMap<Val, Val> {
            map_put(m, t1, cons(c, al_map_get_or(m, t1, None)))
        }), acc, ts)
    }), HashMap::new(), edges)
}

/// Seed initial optimistic `ap` map (`fn -> (gpr . ex)`) for direct-call-only functions: `dead0` gets only declared AIR
/// `(fix)` params; called non-root functions feeding `(fix)`-param callees also get full optimistic `(255 . 52-bit)`
/// masks narrowed purely by caller MIR call sites and entry back-edges.
// local
fn xav_a64_gc_seed_ap(fents: Vec<Val>, lmod: Val, roots: XaiStrSet, dead0: XaiStrSet, rev: HashMap<Val, Val>, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    let a0 = xav_list_fold((|m: HashMap<Val, Val>, fe: Vec<Val>| -> HashMap<Val, Val> {
        let fnm = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { "" });
        if ((fnm == "") || roots.contains_key(fnm)) {
            m
        } else {
            let (gm, em) = xav_a64_gc_entry_pfix(fe, lmod);
            if ((gm > 0) || (em > 0)) {
                map_put(m, fnm, cons(gm, em))
            } else {
                m
            }
        }
    }), acc, fents);
    let need = xav_a64_gc_dco_bfs(al_map_fold((|ks: Vec<Val>, k: String, _v| -> Vec<Val> {
        cons(k, ks)
    }), None, a0), rev, HashMap::new());
    al_map_fold((|m: HashMap<Val, Val>, k: String, _v| -> HashMap<Val, Val> {
        if (roots.contains_key(k) || dead0.contains_key(k)) {
            m
        } else {
            map_put(m, k, cons(255, 4503599627370495))
        }
    }), a0, need)
}

/// Compute MIR-verified inter-procedural `(values apfix rpfix clofix)` over `mir-fns`: formal `(fix)` parameters are
/// proven at every caller's MIR call site (and entry back-edges), fixnum return bits are proven at every `ret` and
/// tail-call of the callee's own MIR, and closure capture slots are proven at every `rt_alloc_clo` init site.
pub fn xav_a64_gc_mir_fix_mod(mir_fns: Vec<Val>, lmod: Val, cfgm: HashMap<Val, Val>, sn: XaiStrSet) -> (HashMap<Val, Val>, XaiStrIntMap, XaiStrIntMap) {
    if (mir_fns.is_none() || (!pairp(lmod))) {
        (HashMap::new(), HashMap::new(), HashMap::new())
    } else {
        let known = xav_a64_gc_known_set(mir_fns, HashMap::new());
        let noret = xav_a64_gc_noret_set(mir_fns, cfgm, HashMap::new(), 4);
        let ln = xav_a64_gc_local_nogc(mir_fns, cfgm, sn);
        let fvx0 = xav_a64_gc_add_fixvecs(mir_fns, lmod, HashMap::new());
        let fvx = al_map_fold((|m: XaiStrIntMap, k: String, _v| -> XaiStrIntMap {
            map_put(m, k, (al_map_get_or(m, k, 0) | 2048))
        }), fvx0, noret);
        let rp0 = xav_a64_gc_seed_fixret(mir_fns, lmod);
        let (roots, edges, dead0) = xav_a64_gc_dco_roots(mir_fns, lmod, cfgm, known);
        let (cf0, init_all, clo_by) = xav_a64_gc_clo_scan_mod(mir_fns, lmod, cfgm, known);
        let rev = xav_a64_gc_rev_edges(edges);
        let ap0 = xav_a64_gc_seed_ap(mir_fns, lmod, roots, dead0, rev, HashMap::new());
        let budget = al_wrap((al_wrap((ap0.len() * 16)) + al_wrap((al_wrap((rp0.len() * 8)) + al_wrap((al_wrap((cf0.len() * 16)) + 8))))));
        let (ap1, rp1, cf1) = xav_a64_gc_mir_gfp_loop(mir_fns, cfgm, edges, rev, known, noret, sn, ln, fvx, dead0, init_all, clo_by, ap0, rp0, cf0, budget);
        let rp2 = al_map_fold((|m: XaiStrIntMap, k: String, _v| -> XaiStrIntMap {
            map_put(m, k, (al_map_get_or(m, k, 0) | 2048))
        }), rp1, noret);
        (ap1, rp2, cf1)
    }
}

/// Fixnum-proven register bitmask for `cmp-i`/`cmn-i` against a tag-0 immediate or `cmp-r` against a proven fixnum GPR, or 0.
pub fn xav_a64_gc_cmp_fxm(op: Symbol, ins: Vec<Val>, pf: i64) -> i64 {
    let a = xav_i1(ins);
    let b = xav_i2(ins);
    if (!(al_truthy(&(fixnump(a))) && al_truthy(&(fixnump(b))))) {
        0
    } else if ((al_eq(op, sym("cmp-i")) || al_eq(op, sym("cmn-i"))) && (a >= 0) && (a < 26) && ((b & 7) == 0)) {
        xav_bit(a)
    } else if al_eq(op, sym("cmp-r")) {
        let pa = xav_a64_gc_reg_pfix_p(a, pf);
        let pb = xav_a64_gc_reg_pfix_p(b, pf);
        if (al_truthy(&(pa)) && (!al_truthy(&(pb))) && (b >= 0) && (b < 26)) {
            xav_bit(b)
        } else if (al_truthy(&(pb)) && (!al_truthy(&(pa))) && (a >= 0) && (a < 26)) {
            xav_bit(a)
        } else {
            0
        }
    } else {
        0
    }
}

/// Propagate conditional tag-proof entries (`om[700..780]`) across `(csel rd r1 r2 cc)` when both arms are `pfix` under `om0[k]`.
pub fn xav_a64_gc_csel_om(om0: XaiIntIntMap, om1: XaiIntIntMap, rd: i64, r1: i64, r2: i64, pfix: i64) -> XaiIntIntMap {
    if ((om0.len() == 0) || (rd < 0) || (rd >= 31)) {
        om1
    } else {
        al_map_fold((|acc: XaiIntIntMap, k: i64, m: i64| -> XaiIntIntMap {
            if (((k >= 700) && (k < 731)) || ((k >= 750) && (k < 781))) {
                let rtag = (if (k >= 750) { al_wrap((k - 750)) } else { al_wrap((k - 700)) });
                let ok1 = ((r1 == 31) || ((r1 >= 0) && ((r1 < 31) && (!(((pfix | m) & xav_bit(r1)) == 0)))));
                let ok2 = ((r2 == 31) || ((r2 >= 0) && ((r2 < 31) && (!(((pfix | m) & xav_bit(r2)) == 0)))));
                if ((!(rtag == rd)) && al_truthy(&(ok1)) && al_truthy(&(ok2))) {
                    map_put(acc, k, (al_map_get_or(acc, k, 0) | xav_bit(rd)))
                } else {
                    acc
                }
            } else {
                acc
            }
        }), om1, om0)
    }
}

/// Mark result GPR lanes `r..7` whose bit is set in `mask` as `'tag0` after a MIR-verified fixnum-returning call.
pub fn xav_a64_csp_mark_tag0_lanes(st: Vec<Val>, r: i64, mask: i64) -> Vec<Val> {
    if (r >= 8) {
        st
    } else if (!((mask & xav_bit(r)) == 0)) {
        xav_a64_csp_mark_tag0_lanes(map_put(st, r, sym("tag0")), al_wrap((r + 1)), mask)
    } else {
        xav_a64_csp_mark_tag0_lanes(st, al_wrap((r + 1)), mask)
    }
}

/// Step `(csel rd r1 r2 cc)` in A-CSP: returns `'tag0` when both arms are `tag0` (or guarded by active NZCV `tmap[200]`),
/// returns `'fxk` (GC-safe non-heap, NOT `'tag0`) for canonical MV-receive cascade `tmap[201]/tmap[203]` with `7`/`15`
/// fallback, else records both operand tokens (depth 1).
pub fn xav_a64_csp_step_csel(st: Vec<Val>, ins: Vec<Val>, d: i64, cx: Vec<Val>) -> Vec<Val> {
    let r1 = xav_i2(ins);
    let r2 = xav_i3(ins);
    let cc = xav_i4(ins);
    let a = xav_a64_csp_gtok(st, r1, None);
    let b = xav_a64_csp_gtok(st, r2, None);
    let tm = al_at(st, 67);
    let fxm = al_map_get_or(tm, 200, 0);
    let mv_base = if (cc == "gt") {
        if al_truthy(&(fixnump(d))) {
            if (d >= 1) {
                if (d <= 7) {
                    if (r1 == d) {
                        if (al_map_get_or(tm, 203, -1) == d) {
                            if (!((al_map_get_or(tm, 201, 0) & xav_bit(d)) == 0)) {
                                xav_a64_csp_tag0_p(a, al_at(cx, 6))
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
    let mv_t0 = (if al_truthy(&(mv_base)) { xav_a64_csp_tag0_p(b, al_at(cx, 6)) } else { None });
    let mv_fxk = if al_truthy(&(mv_base)) {
        (pairp(b) && (al_eq(head(b), sym("k")) && ((tail(b) == 7) || (tail(b) == 15))))
    } else {
        None
    };
    let a_t0 = al_or(
        xav_a64_csp_tag0_p(a, al_at(cx, 6)),
        || if ((cc == "eq") || (cc == "e")) {
            if al_truthy(&(fixnump(r1))) {
                ((r1 >= 0) && ((r1 < 31) && (!((fxm & xav_bit(r1)) == 0))))
            } else {
                None
            }
        } else {
            None
        }
    );
    let b_t0 = al_or(
        xav_a64_csp_tag0_p(b, al_at(cx, 6)),
        || if (cc == "ne") {
            if al_truthy(&(fixnump(r2))) {
                ((r2 >= 0) && ((r2 < 31) && (!((fxm & xav_bit(r2)) == 0))))
            } else {
                None
            }
        } else {
            None
        }
    );
    let tok = (if (al_truthy(&(mv_t0)) || (al_truthy(&(a_t0)) && al_truthy(&(b_t0)))) { sym("tag0") } else { (if al_truthy(&(mv_fxk)) { sym("fxk") } else { xav_a64_csp_csel_tok(a, b, al_at(cx, 6)) }) });
    xav_a64_csp_gset(st, d, tok)
}

/// Initial entry `tmap`: assigns each GPR `r` (`0..30`) its own entry copy-ID `300+r -> r` (pure MIR, zero SSA names).
pub fn xav_a64_csp_tmap_entry(r: i64, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (r >= 31) {
        m
    } else {
        xav_a64_csp_tmap_entry(al_wrap((r + 1)), map_put(m, al_wrap((300 + r)), r))
    }
}

/// Exact equivalence-class intersection of two pure-MIR `tmap` maps: `100..200` GPR masks intersect bitwise; copy-ID
/// keys (`< 0`, `0..30`, `300..330`) present in both maps stay linked iff `(ta[k1], tb[k1]) == (ta[k2], tb[k2])`,
/// using deterministic canonical ID `200000000 + min_k + 1000000` when `v1 != v2` and that ID is not already kept
/// unchanged by any copy-ID key (preventing cross-join copy-ID collision).
pub fn xav_a64_csp_tmap_join(ta: HashMap<Val, Val>, tb: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if al_eq(ta, tb) {
        ta
    } else if ((ta.len() == 0) || (tb.len() == 0)) {
        HashMap::new()
    } else {
        let kept = al_map_fold((|km: HashMap<Val, Val>, k: i64, v1: i64| -> HashMap<Val, Val> {
            if (((k < 100) || (k >= 300)) && tb.contains_key(k) && (v1 == tb.get(k))) {
                map_put(km, v1, true)
            } else {
                km
            }
        }), HashMap::new(), ta);
        let grp = al_map_fold((|g: HashMap<Val, Val>, k: i64, v1: i64| -> HashMap<Val, Val> {
            if (((k < 100) || (k >= 300)) && tb.contains_key(k)) {
                let pk = cons(v1, tb.get(k));
                let cur = al_map_get_or(g, pk, None);
                if pairp(cur) {
                    map_put(g, pk, cons((if (k < head(cur)) { k } else { head(cur) }), al_wrap((tail(cur) + 1))))
                } else {
                    map_put(g, pk, cons(k, 1))
                }
            } else {
                g
            }
        }), HashMap::new(), ta);
        al_map_fold((|m: HashMap<Val, Val>, k: i64, v1: i64| -> HashMap<Val, Val> {
            if (!tb.contains_key(k)) {
                m
            } else {
                let v2 = tb.get(k);
                if ((k >= 100) && (k <= 200)) {
                    let nv = (v1 & v2);
                    if (nv == 0) {
                        m
                    } else {
                        map_put(m, k, nv)
                    }
                } else if ((k < 100) || (k >= 300)) {
                    let info = al_map_get_or(grp, cons(v1, v2), None);
                    if (v1 == v2) {
                        map_put(m, k, v1)
                    } else if (pairp(info) && (tail(info) >= 2)) {
                        let cid = al_wrap((200000000 + al_wrap((head(info) + 1000000))));
                        if kept.contains_key(cid) {
                            m
                        } else {
                            map_put(m, k, cid)
                        }
                    } else {
                        m
                    }
                } else if (v1 == v2) {
                    map_put(m, k, v1)
                } else {
                    m
                }
            }
        }), HashMap::new(), ta)
    }
}

/// True when token `tok` must never be upgraded to a tag-000 fixnum (`frame`, `tc`, `dp`, `clob`, `stale`, `undef`).
// local
fn xav_a64_csp_no_tag0_tok_p(tok: Val) -> bool {
    al_or(
        xav_a64_csp_frame_tok_p(tok),
        || al_or(
            xav_a64_csp_tc_tok_p(tok),
            || al_or(
                xav_a64_csp_dp_tok_p(tok),
                || (al_eq(tok, sym("clob")) || (al_eq(tok, sym("stale")) || al_eq(tok, sym("undef"))))
            )
        )
    )
}

/// Drop every copy-ID entry (`<0`, `0..30`, `300..330`) in `tm` currently equal to `vid` (prevents loop-redef aliasing).
// local
fn xav_a64_csp_tmap_kill_vid(tm: HashMap<Val, Val>, vid: i64) -> HashMap<Val, Val> {
    if (tm.len() == 0) {
        tm
    } else {
        al_map_fold((|m: HashMap<Val, Val>, k: i64, v: i64| -> HashMap<Val, Val> {
            if (((k < 100) || (k >= 300)) && (v == vid)) {
                m
            } else {
                map_put(m, k, v)
            }
        }), HashMap::new(), tm)
    }
}

/// Bitmask of GPRs `0..30` (`!= skip-r`, non-pointer/frame/stale) in `tm` whose MIR copy-ID (`300+r`) equals `vid`.
// local
fn xav_a64_csp_tmap_vid_gmask(st: Vec<Val>, tm: HashMap<Val, Val>, vid: i64, skip_r: i64) -> i64 {
    al_map_fold((|acc: i64, k: i64, v: i64| -> i64 {
        if ((k >= 300) && (k < 331) && (v == vid)) {
            let r = al_wrap((k - 300));
            if ((r == skip_r) || al_truthy(&(xav_a64_csp_no_tag0_tok_p(al_at(st, r))))) {
                acc
            } else {
                (acc | xav_bit(r))
            }
        } else {
            acc
        }
    }), 0, tm)
}

/// Fail-closed NZCV flag-clobber check: returns `nil` ONLY on explicitly verified non-flag-writing AArch64 opcodes;
/// every flag-setting op (`adds-*`, `subs-*`, `adcs`, `cmn-*`, `cmp-*`, `tst-*`, `ccmp-*`, `fcmp-*`), call, label,
/// and unknown op returns `t` (invalidating `tmap[200]` and `tmap[203]`).
pub fn xav_a64_csp_clob_flags_p(op: Val) -> bool {
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("movk") || __xar_case_k == sym("movn") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("crc32cb") || __xar_case_k == sym("crc32ch") || __xar_case_k == sym("crc32cw") || __xar_case_k == sym("crc32cx") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("msub") || __xar_case_k == sym("madd") || __xar_case_k == sym("add-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("cset") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("str-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("str-q") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rq") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("stlr-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") || __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") || __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") || __xar_case_k == sym("ldaddal-x") || __xar_case_k == sym("ldaddal-w") || __xar_case_k == sym("ldaddal-h") || __xar_case_k == sym("ldaddal-b") || __xar_case_k == sym("swpal-x") || __xar_case_k == sym("swpal-w") || __xar_case_k == sym("swpal-h") || __xar_case_k == sym("swpal-b") || __xar_case_k == sym("ldsetal-x") || __xar_case_k == sym("ldsetal-w") || __xar_case_k == sym("ldclral-x") || __xar_case_k == sym("ldclral-w") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-str-x") || __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("ret") || __xar_case_k == sym("nop") || __xar_case_k == sym("align32") || __xar_case_k == sym("dmb-ish") || __xar_case_k == sym("dmb-ishld") || __xar_case_k == sym("dmb-oshld") || __xar_case_k == sym("dmb-osh") || __xar_case_k == sym("dsb-ish") || __xar_case_k == sym("dsb-ishst") || __xar_case_k == sym("dsb-sy") || __xar_case_k == sym("isb") || __xar_case_k == sym("yield") || __xar_case_k == sym("clrex") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("frintm-d") || __xar_case_k == sym("frintp-d") || __xar_case_k == sym("frintz-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fmsub-s") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fcvt-sh") || __xar_case_k == sym("fcvt-hs") || __xar_case_k == sym("cnt-8b") || __xar_case_k == sym("addv-8b") || __xar_case_k == sym("v-sha1c") || __xar_case_k == sym("v-sha1p") || __xar_case_k == sym("v-sha1m") || __xar_case_k == sym("v-sha1su0") || __xar_case_k == sym("v-sha256h") || __xar_case_k == sym("v-sha256h2") || __xar_case_k == sym("v-sha256su1") || __xar_case_k == sym("v-smull-h8") || __xar_case_k == sym("v-smull2-h8") || __xar_case_k == sym("v-smull-s4") || __xar_case_k == sym("v-smull2-s4") || __xar_case_k == sym("v-addp-s4") || __xar_case_k == sym("v-sdot-s4") || __xar_case_k == sym("v-zip1-d") || __xar_case_k == sym("v-add") || __xar_case_k == sym("v-sub") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-smin") || __xar_case_k == sym("v-smax") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-cmgt") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fsub") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fdiv") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fmls") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-fcmgt") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-and") || __xar_case_k == sym("v-bsl") || __xar_case_k == sym("v-eor") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-fcvtl-h") || __xar_case_k == sym("v-fcvtl2-h") || __xar_case_k == sym("v-fcvtn-h") || __xar_case_k == sym("v-fcvtn2-h") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("v-rev32") || __xar_case_k == sym("v-sha1h") || __xar_case_k == sym("v-sha1su1") || __xar_case_k == sym("v-sha256su0") || __xar_case_k == sym("v-saddlp-s4") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-dup-gpr") || __xar_case_k == sym("v-fsqrt") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-dup-elt") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("v-movi0") {
        None
    } else {
        true
    }
}

/// Propagate `tmap[100..130]` tag-0 GPR masks across `(csel rd r1 r2 cc)` when both `r1` and `r2` are `tag0` or in `tm0[k]`.
// local
fn xav_a64_csp_tmap_csel(st: Vec<Val>, tm0: HashMap<Val, Val>, tm1: HashMap<Val, Val>, rd: i64, r1: i64, r2: i64, gcs: HashMap<Val, Val>) -> HashMap<Val, Val> {
    let t1 = xav_a64_csp_tag0_p(xav_a64_csp_gtok(st, r1, None), gcs);
    let t2 = xav_a64_csp_tag0_p(xav_a64_csp_gtok(st, r2, None), gcs);
    al_map_fold((|m: HashMap<Val, Val>, k: i64, v: i64| -> HashMap<Val, Val> {
        if ((k >= 100) && (k < 131) && (!(al_wrap((k - 100)) == rd))) {
            let ok1 = (if al_truthy(&(t1)) { t1 } else { ((r1 >= 0) && ((r1 < 31) && (!((v & xav_bit(r1)) == 0)))) });
            let ok2 = (if al_truthy(&(t2)) { t2 } else { ((r2 >= 0) && ((r2 < 31) && (!((v & xav_bit(r2)) == 0)))) });
            if (al_truthy(&(ok1)) && al_truthy(&(ok2))) {
                map_put(m, k, (al_map_get_or(m, k, 0) | xav_bit(rd)))
            } else {
                m
            }
        } else {
            m
        }
    }), tm1, tm0)
}

/// Drop all frame-slot copy-IDs (`k < 0`) in `tm` overlapping `[lo, hi)` (or all `< 0` when `all-p` is true).
// local
fn xav_a64_csp_tmap_kill_stk(tm: HashMap<Val, Val>, all_p: bool, lo: i64, hi: i64) -> HashMap<Val, Val> {
    if (tm.len() == 0) {
        tm
    } else {
        al_map_fold((|m: HashMap<Val, Val>, k: i64, v: i64| -> HashMap<Val, Val> {
            if ((k < 0) && (al_truthy(&(all_p)) || ((k < hi) && (al_wrap((k + 8)) > lo)))) {
                m
            } else {
                map_put(m, k, v)
            }
        }), HashMap::new(), tm)
    }
}

/// Link register `rs` (`0..30`) and frame slot `off < 0` with a shared MIR copy-ID in `tm` (seeding fresh `fv` if absent).
// local
fn xav_a64_csp_tmap_link_store(tm: HashMap<Val, Val>, rs: i64, off: i64, j: i64, slot_k: i64) -> HashMap<Val, Val> {
    if ((rs < 0) || (rs >= 31) || (off >= 0)) {
        tm
    } else {
        let rk = al_wrap((300 + rs));
        if tm.contains_key(rk) {
            map_put(tm, off, tm.get(rk))
        } else {
            let fv = al_wrap((100 + al_wrap((al_wrap((j * 64)) + slot_k))));
            map_put(map_put(xav_a64_csp_tmap_kill_vid(tm, fv), rk, fv), off, fv)
        }
    }
}

/// Update frame-slot MIR copy-IDs (`< 0`) in `tm1` for memory store `ins` at `j` using pre-instruction `st`.
// local
fn xav_a64_csp_tmap_store(st: Vec<Val>, tm1: HashMap<Val, Val>, ins: Vec<Val>, j: i64) -> HashMap<Val, Val> {
    if (xav_a64_dyn_store_base(ins) >= 0) {
        xav_a64_csp_tmap_kill_stk(tm1, true, 0, 0)
    } else {
        let (is_st, base, lo, hi) = xav_a64_store_span(ins);
        if (!al_truthy(&(is_st))) {
            tm1
        } else if ((base == 28) && (al_at(st, 28) == cons(sym("tc"), 0))) {
            tm1
        } else if ((base == 29) && (al_at(st, 29) == cons(sym("f"), 0))) {
            let tm2 = xav_a64_csp_tmap_kill_stk(tm1, None, lo, hi);
            let op = head(ins);
            if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
                (lo < 0) &&
                ((lo & 7) == 0) &&
                al_truthy(&(fixnump(xav_i1(ins))))) {
                xav_a64_csp_tmap_link_store(tm2, xav_i1(ins), lo, j, xav_i1(ins))
            } else if (al_eq(op, sym("stp-off")) && (lo < 0) && ((lo & 7) == 0)) {
                let r0 = xav_i1(ins);
                let r1 = xav_i2(ins);
                let tm3 = (if al_truthy(&(fixnump(r0))) { xav_a64_csp_tmap_link_store(tm2, r0, lo, j, r0) } else { tm2 });
                if al_truthy(&(fixnump(r1))) {
                    xav_a64_csp_tmap_link_store(tm3, r1, al_wrap((lo + 8)), j, al_wrap((32 + r1)))
                } else {
                    tm3
                }
            } else {
                tm2
            }
        } else {
            xav_a64_csp_tmap_kill_stk(tm1, true, 0, 0)
        }
    }
}

/// Assign fresh MIR copy-ID `100 + j*64 + r` to GPR `r`, first invalidating any existing entry with that same ID.
// local
fn xav_a64_csp_tmap_set_fresh(tm: HashMap<Val, Val>, j: i64, r: i64) -> HashMap<Val, Val> {
    if ((r < 0) || (r >= 31)) {
        tm
    } else {
        let fv = al_wrap((100 + al_wrap((al_wrap((j * 64)) + r))));
        map_put(xav_a64_csp_tmap_kill_vid(tm, fv), al_wrap((300 + r)), fv)
    }
}

/// Assign fresh MIR copy-IDs for every GPR `r` in `[r, 31)` whose bit is set in `wm`.
// local
fn xav_a64_csp_tmap_fresh_wm(tm: HashMap<Val, Val>, wm: i64, j: i64, r: i64) -> HashMap<Val, Val> {
    if ((r >= 31) || (wm == 0)) {
        tm
    } else if (!((wm & xav_bit(r)) == 0)) {
        xav_a64_csp_tmap_fresh_wm(xav_a64_csp_tmap_set_fresh(tm, j, r), wm, j, al_wrap((r + 1)))
    } else {
        xav_a64_csp_tmap_fresh_wm(tm, wm, j, al_wrap((r + 1)))
    }
}

/// Propagate `tm0` GPR tag-proof mask bits from `rs` to `rd` across `(mov-rr rd rs)` for keys `100..200`.
// local
fn xav_a64_csp_tmap_mov_masks(tm: HashMap<Val, Val>, rd: i64, rs: i64) -> HashMap<Val, Val> {
    let bs = xav_bit(rs);
    let bd = xav_bit(rd);
    al_map_fold((|m: HashMap<Val, Val>, k: i64, v: i64| -> HashMap<Val, Val> {
        if ((k >= 100) && (k <= 200) && (!(k == al_wrap((100 + rd)))) && (!((v & bs) == 0))) {
            map_put(m, k, (v | bd))
        } else {
            m
        }
    }), tm, tm)
}

/// Update MV-receive cascade keys `201..204` in `tm` across instruction `ins` (pure MIR, matched to A64-MIR-GC `mv-keep`).
// local
fn xav_a64_csp_tmap_mv(st: Vec<Val>, tm0: HashMap<Val, Val>, tm: HashMap<Val, Val>, ins: Vec<Val>) -> HashMap<Val, Val> {
    if (!tm0.contains_key(201)) {
        tm
    } else {
        let op = head(ins);
        if (al_eq(op, sym("ldp-off")) &&
            (xav_i3(ins) == 28) &&
            (xav_i4(ins) == 27) &&
            (al_at(st, 28) == cons(sym("tc"), 0)) &&
            al_truthy(&(fixnump(xav_i1(ins)))) &&
            al_truthy(&(fixnump(xav_i2(ins))))) {
            map_put(map_put(tm, 204, xav_i1(ins)), 202, xav_i2(ins))
        } else if ((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
            (xav_i2(ins) == 28) &&
            (al_at(st, 28) == cons(sym("tc"), 0)) &&
            al_truthy(&(fixnump(xav_i1(ins))))) {
            if (xav_i3(ins) == 224) {
                map_put(tm, 202, xav_i1(ins))
            } else if (xav_i3(ins) == 216) {
                map_put(tm, 204, xav_i1(ins))
            } else {
                tm
            }
        } else if (al_eq(op, sym("cmp-r")) &&
            al_truthy(&(fixnump(xav_i1(ins)))) &&
            (xav_i2(ins) == 29) &&
            (al_at(st, 29) == cons(sym("f"), 0)) &&
            (al_map_get_or(tm0, 202, -1) == xav_i1(ins))) {
            map_put(tm, 203, 0)
        } else if (al_eq(op, sym("ccmp-i")) &&
            al_truthy(&(fixnump(xav_i1(ins)))) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            (xav_i3(ins) == 4) &&
            stringp(xav_i4(ins)) &&
            tm0.contains_key(203) &&
            (al_map_get_or(tm0, 204, -1) == xav_i1(ins)) &&
            al_truthy(&({
                let prev = tm0.get(203);
                let k = xav_i2(ins);
                let cc = xav_i4(ins);
                (
                    (k >= 1) &&
                    (
                        (k <= 7) &&
                        (((prev == 0) && ((cc == "eq") || (cc == "e"))) || ((prev > 0) && ((cc == "gt") && (k > prev))))
                    )
                )
            }))) {
            map_put(tm, 203, xav_i2(ins))
        } else if ((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
            (xav_i2(ins) == 28) &&
            ((xav_i3(ins) == 216) || (xav_i3(ins) == 224))) {
            map_del(map_del(map_del(map_del(tm, 201), 202), 203), 204)
        } else {
            tm
        }
    }
}

/// Pure-MIR step of `tmap` (slot 67) across instruction `ins` at `j` (clears everything on GC safepoint calls, seeding `201` for `rpfix` MV returns).
pub fn xav_a64_csp_step_tmap(st: Vec<Val>, ins: Vec<Val>, j: i64, sp_p: bool, gcs: HashMap<Val, Val>, rpfix: XaiStrIntMap) -> HashMap<Val, Val> {
    let op = head(ins);
    let mv_rm = if (al_eq(op, sym("bl")) && stringp(xav_i1(ins))) {
        ((al_map_get_or(rpfix, xav_i1(ins), 0) >> 11) & 254)
    } else {
        0
    };
    if (al_truthy(&(member(op, vec![sym("bl"), sym("blr")]))) && al_truthy(&(sp_p))) {
        if (mv_rm > 0) {
            map_put(HashMap::new(), 201, mv_rm)
        } else {
            HashMap::new()
        }
    } else {
        let tm0 = al_at(st, 67);
        let wm = (if al_truthy(&(member(op, vec![sym("bl"), sym("blr")]))) { 1074266111 } else { (if al_eq(op, sym("lbl")) { 196608 } else { xav_a64_gpr_write_mask(ins) }) });
        let fclob = xav_a64_csp_clob_flags_p(op);
        let kstk = (!((wm & xav_bit(29)) == 0));
        let kmv = al_or(
            member(op, vec![sym("bl"), sym("blr")]),
            || (if al_truthy(&(kstk)) { kstk } else { (!((wm & xav_bit(28)) == 0)) })
        );
        let tm1 = if ((tm0.len() == 0) || ((wm == 0) && (!al_truthy(&(fclob))) && (!al_truthy(&(kmv))))) {
            tm0
        } else {
            al_map_fold((|m: HashMap<Val, Val>, k: i64, v: i64| -> HashMap<Val, Val> {
                if (k < 0) {
                    if al_truthy(&(kstk)) {
                        m
                    } else {
                        map_put(m, k, v)
                    }
                } else if (k == 200) {
                    if al_truthy(&(fclob)) {
                        m
                    } else {
                        let nv = (v & (wm ^ -1));
                        if (nv == 0) {
                            m
                        } else {
                            map_put(m, k, nv)
                        }
                    }
                } else if (k == 201) {
                    if al_truthy(&(kmv)) {
                        m
                    } else {
                        map_put(m, k, v)
                    }
                } else if ((k == 202) || (k == 204)) {
                    if (al_truthy(&(kmv)) || (!((wm & xav_bit(v)) == 0))) {
                        m
                    } else {
                        map_put(m, k, v)
                    }
                } else if (k == 203) {
                    if (al_truthy(&(kmv)) || al_truthy(&(fclob))) {
                        m
                    } else {
                        map_put(m, k, v)
                    }
                } else if ((k >= 100) && (k < 131)) {
                    if (!((wm & xav_bit(al_wrap((k - 100)))) == 0)) {
                        m
                    } else {
                        let nv = (v & (wm ^ -1));
                        if (nv == 0) {
                            m
                        } else {
                            map_put(m, k, nv)
                        }
                    }
                } else if (k < 31) {
                    if (!((wm & xav_bit(k)) == 0)) {
                        m
                    } else {
                        map_put(m, k, v)
                    }
                } else if ((k >= 300) && (k < 331)) {
                    if (!((wm & xav_bit(al_wrap((k - 300)))) == 0)) {
                        m
                    } else {
                        map_put(m, k, v)
                    }
                } else {
                    map_put(m, k, v)
                }
            }), HashMap::new(), tm0)
        };
        let tm1a = xav_a64_csp_tmap_mv(st, tm0, xav_a64_csp_tmap_store(st, tm1, ins, j), ins);
        let d = xav_i1(ins);
        if al_truthy(&(member(op, vec![sym("bl"), sym("blr")]))) {
            if (mv_rm > 0) {
                map_put(tm1a, 201, mv_rm)
            } else {
                tm1a
            }
        } else if al_eq(op, sym("lbl")) {
            tm1a
        } else if (al_eq(op, sym("tst-bm")) &&
            al_truthy(&(fixnump(d))) &&
            (d >= 0) &&
            (d < 31) &&
            (xav_i2(ins) == 0) &&
            (xav_i3(ins) == 2)) {
            if al_truthy(&(xav_a64_csp_no_tag0_tok_p(al_at(st, d)))) {
                tm1a
            } else {
                let gm = if tm0.contains_key(al_wrap((300 + d))) {
                    (xav_bit(d) | xav_a64_csp_tmap_vid_gmask(st, tm0, tm0.get(al_wrap((300 + d))), -1))
                } else {
                    xav_bit(d)
                };
                map_put(tm1a, 200, gm)
            }
        } else if (al_eq(op, sym("cmp-i")) &&
            al_truthy(&(fixnump(d))) &&
            (d >= 0) &&
            (d < 31) &&
            (xav_i2(ins) == 0) &&
            tm0.contains_key(al_wrap((100 + d)))) {
            map_put(tm1a, 200, tm0.get(al_wrap((100 + d))))
        } else if (al_eq(op, sym("and-bm")) &&
            al_truthy(&(fixnump(d))) &&
            (d >= 0) &&
            (d < 31) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            (xav_i2(ins) >= 0) &&
            (xav_i2(ins) < 31) &&
            (xav_i3(ins) == 0) &&
            (xav_i4(ins) == 2)) {
            let rn = xav_i2(ins);
            let ok_rn = (!(al_truthy(&(xav_a64_csp_no_tag0_tok_p(al_at(st, rn))))));
            let vid = if (al_truthy(&(ok_rn)) && tm0.contains_key(al_wrap((300 + rn)))) {
                tm0.get(al_wrap((300 + rn)))
            } else {
                -1
            };
            let tm2 = xav_a64_csp_tmap_set_fresh(tm1a, j, d);
            let tm3 = (if (vid >= 0) { map_put(tm2, d, vid) } else { tm2 });
            let gm = if al_truthy(&(ok_rn)) {
                ((if (!(rn == d)) { xav_bit(rn) } else { 0 }) | (if (vid >= 0) { xav_a64_csp_tmap_vid_gmask(st, tm0, vid, d) } else { 0 }))
            } else {
                0
            };
            if (gm > 0) {
                map_put(tm3, al_wrap((100 + d)), gm)
            } else {
                tm3
            }
        } else if (al_eq(op, sym("orr-r")) &&
            al_truthy(&(fixnump(d))) &&
            (d >= 0) &&
            (d < 31) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            al_truthy(&(fixnump(xav_i3(ins)))) &&
            (xav_i2(ins) >= 0) &&
            (xav_i2(ins) < 31) &&
            (xav_i3(ins) >= 0) &&
            (xav_i3(ins) < 31) &&
            tm0.contains_key(al_wrap((100 + xav_i2(ins)))) &&
            tm0.contains_key(al_wrap((100 + xav_i3(ins))))) {
            let gm = ((tm0.get(al_wrap((100 + xav_i2(ins)))) | tm0.get(al_wrap((100 + xav_i3(ins))))) & (xav_bit(d) ^ -1));
            let tm2 = xav_a64_csp_tmap_set_fresh(tm1a, j, d);
            if (gm > 0) {
                map_put(tm2, al_wrap((100 + d)), gm)
            } else {
                tm2
            }
        } else if (al_eq(op, sym("mov-rr")) &&
            al_truthy(&(fixnump(d))) &&
            (d >= 0) &&
            (d < 31) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            (xav_i2(ins) >= 0) &&
            (xav_i2(ins) < 31)) {
            let rs = xav_i2(ins);
            let tm2 = (if tm0.contains_key(al_wrap((300 + rs))) { map_put(tm1a, al_wrap((300 + d)), tm0.get(al_wrap((300 + rs)))) } else { (if (!(d == rs)) { {
                let fv = al_wrap((100 + al_wrap((al_wrap((j * 64)) + d))));
                map_put(map_put(xav_a64_csp_tmap_kill_vid(tm1a, fv), al_wrap((300 + rs)), fv), al_wrap((300 + d)), fv)
            } } else { xav_a64_csp_tmap_set_fresh(tm1a, j, d) }) });
            let tm3 = (if tm0.contains_key(rs) { map_put(tm2, d, tm0.get(rs)) } else { tm2 });
            let tm4 = if tm0.contains_key(al_wrap((100 + rs))) {
                {
                    let mv = (tm0.get(al_wrap((100 + rs))) & (xav_bit(d) ^ -1));
                    if (mv == 0) {
                        tm3
                    } else {
                        map_put(tm3, al_wrap((100 + d)), mv)
                    }
                }
            } else {
                tm3
            };
            xav_a64_csp_tmap_mov_masks(tm4, d, rs)
        } else if ((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) &&
            al_truthy(&(fixnump(d))) &&
            (d >= 0) &&
            (d < 31) &&
            (xav_i2(ins) == 29) &&
            (al_at(st, 29) == cons(sym("f"), 0)) &&
            al_truthy(&(fixnump(xav_i3(ins)))) &&
            (xav_i3(ins) < 0)) {
            if tm0.contains_key(xav_i3(ins)) {
                map_put(tm1a, al_wrap((300 + d)), tm0.get(xav_i3(ins)))
            } else {
                let fv = al_wrap((100 + al_wrap((al_wrap((j * 64)) + d))));
                map_put(map_put(xav_a64_csp_tmap_kill_vid(tm1a, fv), xav_i3(ins), fv), al_wrap((300 + d)), fv)
            }
        } else if (al_eq(op, sym("ldp-off")) &&
            (xav_i3(ins) == 29) &&
            (al_at(st, 29) == cons(sym("f"), 0)) &&
            al_truthy(&(fixnump(xav_i4(ins))))) {
            let o1 = al_wrap((8 * xav_i4(ins)));
            let o2 = al_wrap((o1 + 8));
            let d1 = xav_i1(ins);
            let d2 = xav_i2(ins);
            let tm2 = (if (!(al_truthy(&(fixnump(d1))) && (d1 >= 0) && (d1 < 31))) { tm1a } else { (if ((o1 < 0) && tm0.contains_key(o1)) { map_put(tm1a, al_wrap((300 + d1)), tm0.get(o1)) } else { (if (o1 < 0) { {
                let fv = al_wrap((100 + al_wrap((al_wrap((j * 64)) + d1))));
                map_put(map_put(xav_a64_csp_tmap_kill_vid(tm1a, fv), o1, fv), al_wrap((300 + d1)), fv)
            } } else { xav_a64_csp_tmap_set_fresh(tm1a, j, d1) }) }) });
            if (!(al_truthy(&(fixnump(d2))) && (d2 >= 0) && (d2 < 31))) {
                tm2
            } else if ((o2 < 0) && tm0.contains_key(o2)) {
                map_put(tm2, al_wrap((300 + d2)), tm0.get(o2))
            } else if (o2 < 0) {
                let fv = al_wrap((100 + al_wrap((al_wrap((j * 64)) + al_wrap((32 + d2))))));
                map_put(map_put(xav_a64_csp_tmap_kill_vid(tm2, fv), o2, fv), al_wrap((300 + d2)), fv)
            } else {
                xav_a64_csp_tmap_set_fresh(tm2, j, d2)
            }
        } else if (al_eq(op, sym("csel")) &&
            al_truthy(&(fixnump(d))) &&
            (d >= 0) &&
            (d < 31) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            al_truthy(&(fixnump(xav_i3(ins))))) {
            let r1 = xav_i2(ins);
            let r2 = xav_i3(ins);
            let tm2 = if ((r1 >= 0) &&
                    (r1 < 31) &&
                    (r2 >= 0) &&
                    (r2 < 31) &&
                    tm0.contains_key(al_wrap((300 + r1))) &&
                    tm0.contains_key(al_wrap((300 + r2))) &&
                    (tm0.get(al_wrap((300 + r1))) == tm0.get(al_wrap((300 + r2))))) {
                map_put(tm1a, al_wrap((300 + d)), tm0.get(al_wrap((300 + r1))))
            } else {
                xav_a64_csp_tmap_set_fresh(tm1a, j, d)
            };
            xav_a64_csp_tmap_csel(st, tm0, tm2, d, r1, r2, gcs)
        } else {
            xav_a64_csp_tmap_fresh_wm(tm1a, wm, j, 0)
        }
    }
}

/// Upgrade one token `cur` to a proven tag-000 word (`(f0 . ns)` when named, `'tag0` otherwise), leaving pointer/frame/stale unchanged.
// local
fn xav_a64_csp_tok_to_f0(cur: Val, gcs: HashMap<Val, Val>) -> AlienVal<(Symbol, (Val, Val))> {
    if al_truthy(&(xav_a64_csp_no_tag0_tok_p(cur))) {
        cur
    } else if pairp(xav_a64_csp_tnames(cur)) {
        if al_eq(head(cur), sym("f0")) {
            cur
        } else {
            cons(sym("f0"), tail(cur))
        }
    } else if al_truthy(&(xav_a64_csp_tag0_p(cur, gcs))) {
        cur
    } else {
        sym("tag0")
    }
}

/// Refine ONLY GPR `r` in `st` to a proven tag-000 word (never broadcasting to unrelated registers by SSA name).
pub fn xav_a64_csp_refine_reg_one(st: Vec<Val>, r: i64, gcs: HashMap<Val, Val>) -> Vec<Val> {
    if ((r < 0) || (r >= 31)) {
        st
    } else {
        let cur = al_at(st, r);
        let nw = xav_a64_csp_tok_to_f0(cur, gcs);
        if al_eq(nw, cur) {
            st
        } else {
            map_put(st, r, nw)
        }
    }
}

/// Refine every GPR `r` (`[r, 31)`) whose bit is set in `gm` via `xav-a64-csp-refine-reg-one`.
// local
fn xav_a64_csp_refine_gmask(st: Vec<Val>, gm: i64, r: i64, gcs: HashMap<Val, Val>) -> Vec<Val> {
    if ((r >= 31) || (gm == 0)) {
        st
    } else if (!((gm & xav_bit(r)) == 0)) {
        xav_a64_csp_refine_gmask(xav_a64_csp_refine_reg_one(st, r, gcs), gm, al_wrap((r + 1)), gcs)
    } else {
        xav_a64_csp_refine_gmask(st, gm, al_wrap((r + 1)), gcs)
    }
}

/// Upgrade ONLY GPRs (`300..330`) and frame slots (`< 0`) in `st` whose MIR copy-ID in `tmap` equals `vid`.
pub fn xav_a64_csp_refine_vid(st: Vec<Val>, vid: i64, gcs: HashMap<Val, Val>) -> Vec<Val> {
    if (vid < 0) {
        st
    } else {
        let tm = al_at(st, 67);
        let s1 = al_map_fold((|s: Vec<Val>, k: i64, v: i64| -> Vec<Val> {
            if ((k >= 300) && (k < 331) && (v == vid)) {
                xav_a64_csp_refine_reg_one(s, al_wrap((k - 300)), gcs)
            } else {
                s
            }
        }), st, tm);
        let m0 = al_at(s1, 64);
        let m1 = al_map_fold((|m: HashMap<Val, Val>, k: i64, v: i64| -> HashMap<Val, Val> {
            if ((k < 0) && (v == vid) && m.contains_key(k)) {
                let cur = m.get(k);
                let nw = xav_a64_csp_tok_to_f0(cur, gcs);
                if al_eq(nw, cur) {
                    m
                } else {
                    map_put(m, k, nw)
                }
            } else {
                m
            }
        }), m0, tm);
        if al_eq(m1, m0) {
            s1
        } else {
            map_put(s1, 64, m1)
        }
    }
}

/// On a proven `r == 0` edge, upgrade ONLY MIR-verified copies of `r`'s `(and-bm r src 0 2)` source (`tmap[r]` and `tmap[100+r]`).
pub fn xav_a64_csp_refine_tmap_zero(st: Vec<Val>, r: i64, gcs: HashMap<Val, Val>) -> Vec<Val> {
    if ((r < 0) || (r >= 31)) {
        st
    } else {
        let tm = al_at(st, 67);
        let vid = al_map_get_or(tm, r, -1);
        let s1 = (if (vid >= 0) { xav_a64_csp_refine_vid(st, vid, gcs) } else { st });
        let gm = al_map_get_or(tm, al_wrap((100 + r)), 0);
        if (gm > 0) {
            xav_a64_csp_refine_gmask(s1, gm, 0, gcs)
        } else {
            s1
        }
    }
}

