// [Alien pure view (rust) | 87 fns, 0 structs | 13 effectful]
// effects: sys-exec=4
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

pub type XaiDomMap = HashMap<i64, XaiIntSet>;

pub type XaiStrStrMap = HashMap<String, String>;

pub type XaiStrPair = (String, String);

pub type XaiStrPairList = Vec<XaiStrPair>;

pub type XaiIntPair = (i64, i64);

pub type XaiIntPairList = Vec<XaiIntPair>;

pub type XaiRslotsMap = HashMap<i64, Val>;

pub type XaiInstMap = HashMap<i64, Vec<Val>>;

pub type XaiInstVec = Vec<Val>;

pub type XaiStateMap = HashMap<i64, Vec<Val>>;

pub type XaiCfgMap = HashMap<String, Val>;

pub type XaiSymCache = HashMap<&str, Symbol>;

pub type XaiP1State = Vec<XaiStrSet>;

pub type XaiP1StateMap = HashMap<i64, XaiP1State>;

pub type XaiRpoFrame = (i64, XaiIntList);

pub type XaiEdge = (i64, Vec<Val>);

pub type XaiEdgeList = Vec<XaiEdge>;

pub type XaiPred<A> = Box<dyn Fn(A) -> bool>;

pub type XaiNegChecker = Box<dyn Fn(Val) -> (bool, String)>;

pub type XaiNegCaseList = Vec<(String, Val)>;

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

/// Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
pub fn xav_list_len_loop(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xav_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Return proper list length or -1 for dotted lists during strict instruction arity checks.
pub fn xav_list_len(xs: Val) -> i64 {
    xav_list_len_loop(xs, 0)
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

/// Return true if a filesystem path exists according to sys-stat.
// !caps: !fs-ro
pub fn xav_file_exists_p(path: String) -> bool {
    (!sys_stat(path).is_none())
}

/// Return true if path is an existing non-directory file with any execute bit set.
// !caps: !fs-ro
pub fn xav_executable_p(path: String) -> bool {
    let st = sys_stat(path);
    ((!st.is_none()) && ((!(al_truthy(&(nth(3, st))))) && (!((nth(2, st) & 73) == 0))))
}

/// Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
// !caps: (!fs-ro !exec)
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
            "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_irv.XXXXXXXX\""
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

/// Insert keys from a source map into a destination map when not already present.
pub fn xav_map_union_keys<K, V>(ks: Vec<K>, src: HashMap<K, V>, dst: HashMap<K, V>) -> HashMap<K, V> {
    if ks.is_none() {
        dst
    } else {
        let key = head(ks);
        xav_map_union_keys(tail(ks), src, (if dst.contains_key(key) { dst } else { map_put(dst, key, src.get(key)) }))
    }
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
        xav_map_union_keys(map_keys(a), a, b)
    } else {
        xav_map_union_keys(map_keys(b), b, a)
    }
}

/// Compare boolean sets without materializing and sorting their keys.
pub fn xav_set_eq_p<K>(a: HashMap<K, bool>, b: HashMap<K, bool>) -> bool {
    (a == b)
}

/// Join stack-slot taints. An allocation pointer survives only when both paths agree.
pub fn xav_rslots_merge_val(va: Val, vb: Val) -> Val {
    if (al_eq(va, true) || al_eq(vb, true)) {
        true
    } else if (al_eq(va, sym("alloc")) && al_eq(vb, sym("alloc"))) {
        sym("alloc")
    } else if (al_eq(va, sym("alloc")) || al_eq(vb, sym("alloc"))) {
        true
    } else if (al_eq(va, sym("uninit")) || al_eq(vb, sym("uninit"))) {
        sym("uninit")
    } else if (al_eq(va, sym("nfx")) || al_eq(vb, sym("nfx"))) {
        sym("nfx")
    } else if (al_eq(va, sym("fx")) && al_eq(vb, sym("fx"))) {
        sym("fx")
    } else {
        None
    }
}

/// Update only left-hand slots whose taint changes in the join; a slot that becomes clean (nil) is removed, since every
/// reader treats a present key with an unknown tag as raw.
pub fn xav_rslots_merge_left(ks: XaiIntList, a: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        a
    } else {
        let k = head(ks);
        let old = a.get(k);
        let v = xav_rslots_merge_val(old, b.get(k));
        xav_rslots_merge_left(tail(ks), (if al_eq(v, old) { a } else { (if v.is_none() { map_del(a, k) } else { map_put(a, k, v) }) }), b)
    }
}

/// Add right-only slots, demoting allocation pointers that lack left-hand proof (a right-only 'fx slot joins clean).
pub fn xav_rslots_merge_right(ks: XaiIntList, acc: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let v = (if acc.contains_key(k) { None } else { xav_rslots_merge_val(None, b.get(k)) });
        xav_rslots_merge_right(tail(ks), (if v.is_none() { acc } else { map_put(acc, k, v) }), b)
    }
}

/// Reuse an equal slot map, or update a persistent input only at changed slots.
pub fn xav_rslots_merge(a: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap {
    if (a == b) {
        a
    } else if (a.len() < b.len()) {
        xav_rslots_merge(b, a)
    } else {
        xav_rslots_merge_right(map_keys(b), xav_rslots_merge_left(map_keys(a), a, b), b)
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

/// Clear GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
pub fn xav_nfx_clr(nfx: i64, r: i64) -> i64 {
    (nfx & ((xav_bit(r) ^ 65535) & 65535))
}

/// Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
pub fn xav_nfx_put(nfx: i64, r: i64, flag: Val) -> i64 {
    if al_truthy(&(flag)) {
        xav_nfx_set(nfx, r)
    } else {
        xav_nfx_clr(nfx, r)
    }
}

/// Collect all .text code labels (0 lbl) across a list of instructions / functions (M2).
pub fn xav_collect_code_lbls_insts(insts: Val, m: XaiStrSet) -> XaiStrSet {
    if (!pairp(insts)) {
        m
    } else {
        let ins = head(insts);
        xav_collect_code_lbls_insts(tail(insts), if (pairp(ins) && (head(ins) == 0) && pairp(tail(ins))) {
            map_put(m, xav_lbl_key(nth(1, ins)), true)
        } else {
            m
        })
    }
}

/// Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts [jtbls])`: every
/// function label and every label defined in any function's instruction stream, with or without jump-table metadata.
pub fn xav_amir_collect_code_lbls(fents: Val, m: XaiStrSet) -> XaiStrSet {
    if (!pairp(fents)) {
        m
    } else {
        let fe = head(fents);
        let m1 = if (pairp(fe) && (!(nth(0, fe)).is_none())) {
            map_put(m, xav_lbl_key((nth(0, fe)).to_string()), true)
        } else {
            m
        };
        let m2 = if (pairp(fe) && ((xav_list_len(fe) == 5) || (xav_list_len(fe) == 6))) {
            xav_collect_code_lbls_insts(nth(4, fe), m1)
        } else {
            m1
        };
        xav_amir_collect_code_lbls(tail(fents), m2)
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
/// NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!)
pub fn xav_trap_label_p(lbl: Val) -> bool {
    if (!stringp(lbl)) {
        None
    } else {
        al_or(
            xav_str_starts_with_p(lbl, "rt_err_"),
            || al_or(
                xav_str_starts_with_p(lbl, "rt_sb_unwind"),
                || (
                    (lbl == "rt_fatal") ||
                    (
                        (lbl == "rt_b_error") ||
                        (
                            (lbl == "rt_b_error_sb") ||
                            (
                                (lbl == "rt_prim_oob") ||
                                (
                                    (lbl == "rt_bytes_notstr") ||
                                    (
                                        (lbl == "rt_io_err") ||
                                        (
                                            (lbl == "rt_bad_ret") ||
                                            (
                                                (lbl == "rt_unwind_return") ||
                                                (
                                                    (lbl == "rt_cap_err") ||
                                                    (
                                                        (lbl == "rt_contract_err") ||
                                                        (
                                                            (lbl == "rt_fx_ovf") ||
                                                            (
                                                                (lbl == "rt_div_zero") ||
                                                                (
                                                                    (lbl == "rt_oom") ||
                                                                    (
                                                                        (lbl == "rt_gc_oom") ||
                                                                        (
                                                                            (lbl == "rt_oob_err") ||
                                                                            (
                                                                                (lbl == "rt_type_err") ||
                                                                                (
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
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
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

/// Identifies the runtime calls whose result stays raw in rax: the checked signed integer unboxers and the 0/1
/// in-place probes the inline FBIP fast paths call (`rt_w1d_in_nursery`, `rt_w1d_strbuf_writable`,
/// `rt_w1d_vec_writable`; x86-64 normally expands the first and last inline, but a real call stays raw).
pub fn xav_rt_i64_unbox_p(tgt: Val) -> Val {
    (
        (tgt == "rt_val_to_i64") ||
        (
            (tgt == "rt_val_to_raw_i64") ||
            (
                (tgt == "rt_w1d_in_nursery") ||
                ((tgt == "rt_w1d_strbuf_writable") || (tgt == "rt_w1d_vec_writable"))
            )
        )
    )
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
        "rt_b_string_ref",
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
        "rt_b_bytes_byte",
        "rt_b_bytes_find_non_ascii",
        "rt_b_bytes_find_byte_in",
        "rt_b_bytes_find_json_special",
        "rt_b_bytes_skip_json_ws",
        "rt_w1d_strbuf_writable",
        "rt_w1d_in_nursery",
        "rt_w1d_vec_writable",
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_find",
        "rt_b_u8_vec_sum",
        "rt_b_nth",
        "rt_b_assoc",
        "rt_b_member",
        "rt_b_map_get",
        "rt_b_map_has",
        "rt_b_map_get_raw",
        "rt_b_map_has_raw",
        "rt_b_map_get_sym_raw",
        "rt_b_map_has_sym_raw",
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
        "rt_f64_both",
        "rt_big_cmp_abs",
        "rt_crc32c_hw",
        "rt_el_core",
        "rt_ryu_ent_mv",
        "rt_slice_chk",
        "rt_sha256_blocks_shani",
        "rt_ffi_find_json_special",
        "rt_ffi_skip_json_ws",
        "rt_ffi_span_eq",
        "rt_ffi_memeq",
        "rt_ffi_copy_at",
        "rt_ffi_memcpy",
        "rt_ffi_read_u8",
        "rt_ffi_write_u8",
        "rt_ffi_read_i64_fx",
        "rt_ffi_read_i32",
        "rt_ffi_read_u32",
        "rt_ffi_write_i32",
        "rt_ffi_write_i64",
        "rt_ffi_write_f64",
        "rt_ffi_scan_copy_json_str",
        "rt_ffi_parse_i64_to",
        "rt_ffi_parse_f64_to",
        "rt_ffi_read_leb128_to",
        "rt_ffi_read_zigzag_to",
        "rt_ffi_read_zigzag_array",
        "rt_ffi_write_leb128",
        "rt_ffi_write_zigzag",
        "rt_ffi_write_zigzag_from",
        "rt_ffi_write_zigzag_array",
        "rt_val_to_i64",
        "rt_val_to_raw_i64",
        "rt_rem_slot",
        "rt_cell_set",
        "rt_sandbox_tick",
        "rt_sb_chk_cap",
        "rt_tail_guard_chk",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth"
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

/// Leaf rt_* helpers proven to ONLY write rax(0) (preserve all other GPRs and all XMM0..15)
pub fn xav_rt_rax_only_set() -> XaiStrSet {
    xav_build_set_loop(vec![
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_b_slice_len",
        "rt_b_string_length",
        "rt_b_i64_vec_len",
        "rt_b_f64_vec_len",
        "rt_b_char_code",
        "rt_sandbox_tick",
        "rt_sb_chk_cap"
    ], HashMap::new())
}

/// rt_* helpers proven to clobber only (rax, rcx, rdx, rsi) and preserve r8..r11 + XMM0..15
/// (rt_cmp / rt_cmp_i: the O1 branch codegen keeps chained-compare operands in r8..r11 across the call; the integer,
/// BigInt and dynamic boxed-f64 slow paths touch only rax/rcx/rdx and the f64 wrappers save and restore the rest.)
pub fn xav_rt_cca_preserve_set() -> XaiStrSet {
    xav_build_set_loop(vec!["rt_b_char_code_at", "rt_b_string_ref", "rt_cmp", "rt_cmp_i"], HashMap::new())
}

/// Audited allowlist of rt_* helpers proven XMM-preserving (xmm_clob == 0 across all returning
/// paths in src/xa_rt_*.aln). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map
/// fails closed and clobbers ALL xmm0..15 (65535)!
pub fn xav_rt_xmm_preserve_set() -> XaiStrSet {
    xav_build_set_loop(vec![
        "rt_alloc",
        "rt_gc",
        "rt_alloc_cell",
        "rt_alloc_clo",
        "rt_cons_slow",
        "rt_f64_box_slow",
        "rt_f64_xmm0_to_int",
        "rt_rem_slot",
        "rt_cell_set",
        "rt_val_to_i64",
        "rt_val_to_raw_i64",
        "rt_i64_to_val",
        "rt_intern_buf",
        "rt_cstr_to_num",
        "rt_slice_chk",
        "rt_sandbox_tick",
        "rt_sb_chk_cap",
        "rt_add2",
        "rt_sub2",
        "rt_mul2",
        "rt_div2",
        "rt_mod2",
        "rt_neg",
        "rt_cmp",
        "rt_cmp_i",
        "rt_b_add",
        "rt_b_sub",
        "rt_b_mul",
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
        "rt_b_lt",
        "rt_b_gt",
        "rt_b_le",
        "rt_b_ge",
        "rt_b_num_eq",
        "rt_b_cons",
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_cadr",
        "rt_b_cddr",
        "rt_b_caar",
        "rt_b_cdar",
        "rt_b_list",
        "rt_b_append",
        "rt_b_reverse",
        "rt_fbip_reverse",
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
        "rt_b_elt",
        "rt_b_string_length",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_b_slice_len",
        "rt_b_i64_vec_len",
        "rt_b_f64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_u8_vec_len",
        "rt_b_vec",
        "rt_b_vec_ref",
        "rt_b_vec_set",
        "rt_fbip_vec_set",
        "rt_b_i64_vec_make",
        "rt_b_i64_vec_from_list",
        "rt_b_i64_vec_ref",
        "rt_b_i64_vec_set",
        "rt_fbip_i64_vec_set",
        "rt_b_i64_vec_sum",
        "rt_b_i32_vec_make",
        "rt_b_i32_vec_from_list",
        "rt_b_i32_vec_ref",
        "rt_b_i32_vec_set",
        "rt_fbip_i32_vec_set",
        "rt_b_i32_vec_sum",
        "rt_b_u8_vec_make",
        "rt_b_u8_vec_from_list",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_set",
        "rt_fbip_u8_vec_set",
        "rt_b_u8_vec_sum",
        "rt_b_f64_vec_ref",
        "rt_b_char_code",
        "rt_b_char_code_at",
        "rt_b_string_ref",
        "rt_b_string_append",
        "rt_str_append2",
        "rt_b_string_downcase",
        "rt_b_string_join",
        "rt_b_string_eq_at",
        "rt_b_string_find",
        "rt_str_range_eq",
        "rt_b_substring",
        "rt_b_sub",
        "rt_b_slice",
        "rt_b_slice_eq",
        "rt_b_slice_ref",
        "rt_b_slice_to_string",
        "rt_b_slice_to_symbol",
        "rt_str_range_to_str",
        "rt_str_range_to_sym",
        "rt_b_string_to_number",
        "rt_b_number_to_string",
        "rt_b_string_to_symbol",
        "rt_b_symbol_to_string",
        "rt_b_sym",
        "rt_b_bytes_byte",
        "rt_b_bytes_concat",
        "rt_b_bytes_scan_atom",
        "rt_b_bytes_u32",
        "rt_b_bytes_u32_at",
        "rt_b_bytes_u64",
        "rt_b_bytes_u64_at",
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_fxmulhi",
        "rt_w1d_strbuf_writable",
        "rt_b_bytes_i64_at",
        "rt_b_bytes_patch_u32",
        "rt_b_bytes_write_file",
        "rt_b_make_map",
        "rt_b_map_get_sym_raw",
        "rt_b_map_has_sym_raw",
        "rt_map_get_str_range",
        "rt_b_read_file",
        "rt_b_read_line",
        "rt_b_write_file",
        "rt_b_write_stdout",
        "rt_b_append_file",
        "rt_b_write_elf_raw",
        "rt_b_mmap_file",
        "rt_b_sys_argv",
        "rt_b_cli_args",
        "rt_b_sys_mkdir",
        "rt_b_sys_readdir",
        "rt_b_sys_rename",
        "rt_b_sys_stat",
        "rt_b_sys_lstat",
        "rt_b_sys_readlink",
        "rt_b_sys_getcwd",
        "rt_b_sys_time_ns",
        "rt_b_sys_unlink",
        "rt_b_self",
        "rt_b_send",
        "rt_b_make_pid",
        "rt_b_monitor",
        "rt_b_node_listen",
        "rt_b_unix_accept",
        "rt_b_unix_close",
        "rt_b_unix_connect",
        "rt_b_unix_listen",
        "rt_b_unix_read_line",
        "rt_b_unix_read_line_bounded",
        "rt_b_unix_write",
        "rt_b_unix_write_bounded",
        "rt_b_proc_spawn",
        "rt_b_proc_write",
        "rt_b_proc_read_line",
        "rt_b_proc_wait"
    ], HashMap::new())
}

/// Audited partial XMM clobber masks for rt_* helpers that touch a bounded subset of XMM/YMMs
/// (verified via fixed-point CFG audit of src/xa_rt_*.aln; axpy clobbers xmm0..8 = 511!)
pub fn xav_rt_xmm_partial_map() -> XaiStrIntMap {
    let m0 = HashMap::new();
    let m1 = xav_build_mask_map_loop(vec![
        "rt_equal_bool",
        "rt_b_equal",
        "rt_b_assoc",
        "rt_b_member",
        "rt_b_bytes_find_byte",
        "rt_b_u8_vec_find",
        "rt_b_map_get",
        "rt_b_map_get_raw",
        "rt_b_map_has",
        "rt_b_map_has_raw",
        "rt_b_map_put",
        "rt_b_map_del",
        "rt_b_map_merge",
        "rt_b_map_from_pairs",
        "rt_fbip_map_put",
        "rt_b_recv",
        "rt_b_recv_timeout"
    ], 3, m0);
    let m2 = xav_build_mask_map_loop(vec![
        "rt_b_f64",
        "rt_b_f64_add",
        "rt_b_f64_sub",
        "rt_b_f64_mul",
        "rt_b_f64_div",
        "rt_b_f64_sqrt",
        "rt_b_f64_eq",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_b_f64_to_int",
        "rt_b_f64_to_str",
        "rt_b_int",
        "rt_b_f64_vec_add",
        "rt_b_f64_vec_mul",
        "rt_b_f64_vec_set",
        "rt_fbip_f64_vec_set",
        "rt_b_f64_vec_scale",
        "rt_b_f64_vec_from_list",
        "rt_b_print",
        "rt_b_print_err",
        "rt_b_at",
        "rt_b_put",
        "rt_b_str",
        "rt_b_format_sexp"
    ], 15, m1);
    let m3 = map_put(map_put(m2, "rt_b_f64_vec_sum", 31), "rt_b_f64_vec_sum_u", 31);
    let m4 = map_put(map_put(m3, "rt_b_f64_vec_dot", 63), "rt_b_f64_vec_dot_u", 63);
    let m5 = map_put(m4, "rt_b_bytes_skip_ws", 255);
    let m6 = map_put(m5, "rt_b_f64_vec_axpy", 511);
    let m7 = map_put(m6, "rt_fbip_f64_vec_axpy", 511);
    xav_build_mask_map_loop(vec!["rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"], 2047, m7)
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
pub fn xav_call_clobber_masks(lbl: Val, rt_tbls: Vec<Val>, fn_mv_min: XaiStrIntMap) -> (i64, i64, i64, i64) {
    let rax_only = nth(1, rt_tbls);
    let cca_set = nth(2, rt_tbls);
    let xmm_pres = nth(3, rt_tbls);
    let xmm_part = nth(4, rt_tbls);
    if al_truthy(&(xav_mv_user_call_p(lbl))) {
        let is_f64abi = (if stringp(lbl) { xav_str_ends_with_p(lbl, "$f64") } else { None });
        let mvn = if ((!lbl.is_none()) && (!(al_truthy(&(xav_str_starts_with_p(lbl, "rt_")))))) {
            al_map_get_or(fn_mv_min, xav_norm_callee_fn(lbl), 1)
        } else {
            1
        };
        let gclr = (if (mvn >= 4) { 263 } else { (if (mvn == 3) { 7 } else { (if (mvn == 2) { 5 } else { 1 }) }) });
        let gset = (4038 & (gclr ^ 65535));
        if al_truthy(&(is_f64abi)) {
            (4039, 0, 65534, 1)
        } else {
            (gset, gclr, 65535, 0)
        }
    } else if (lbl == "rt_apply_tp") {
        (3014, 1025, 65535, 0)
    } else if rax_only.contains_key(lbl) {
        (0, 1, 0, 0)
    } else if cca_set.contains_key(lbl) {
        (70, 1, 0, 0)
    } else if xmm_pres.contains_key(lbl) {
        (4038, 1, 0, 0)
    } else if xmm_part.contains_key(lbl) {
        (4038, 1, xmm_part.get(lbl), 0)
    } else {
        (4038, 1, 65535, 0)
    }
}

/// Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15.
pub fn xav_reg_ok_p(x: Val) -> bool {
    (numberp(x) && ((x >= 0) && (x <= 15)))
}

/// Check that a displacement or immediate fits in a signed 32-bit integer.
pub fn xav_i32_ok_p(x: Val) -> bool {
    (numberp(x) && ((x >= -2147483648) && (x <= 2147483647)))
}

/// Check that a 64-bit immediate fits within signed/unsigned 64-bit bounds.
pub fn xav_i64_ok_p(x: Val) -> bool {
    (numberp(x) && ((x >= -9223372036854775808) && (x <= 18446744073709551615i128)))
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
                            (!((lbl == concat(fn_name, "$u")) ||
                                (lbl == concat(fn_name, "_body")) ||
                                (lbl == concat(fn_name, "_ret")) ||
                                al_truthy(&(xav_str_starts_with_p(lbl, concat(fn_name, "_tg"))))))) {
                            concat(fn_name, "@", idx.to_string(), ": foreign sublabel inside ", fn_name, ": ", lbl)
                        } else {
                            None
                        }
                    }
                }
                1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 78 | 79 | 80 | 82 | 83 | 84 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 93 | 94 | 99 | 100 | 101 | 102 | 116 | 117 | 118 | 119 | 132 | 133 | 139 => {
                    if ((alen == 3) &&
                        al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                        al_truthy(&(xav_reg_ok_p(nth(2, ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid reg-reg operand in op ", op.to_string())
                    }
                }
                2 | 14 | 38 | 81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 135 => {
                    if ((alen == 4) &&
                        al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                        al_truthy(&(xav_reg_ok_p(nth(2, ins)))) &&
                        al_truthy(&(xav_i32_ok_p(nth(3, ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid reg-mem operand/disp in op ", op.to_string())
                    }
                }
                3 | 39 | 72 | 73 | 74 | 96 | 98 | 107 | 115 | 122 | 128 | 136 => {
                    if ((alen == 4) &&
                        al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                        al_truthy(&(xav_i32_ok_p(nth(2, ins)))) &&
                        al_truthy(&(xav_reg_ok_p(nth(3, ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mem-reg operand/disp in op ", op.to_string())
                    }
                }
                4 => {
                    if ((alen == 3) &&
                        al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                        al_truthy(&(xav_i64_ok_p(nth(2, ins))))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mov-ri operand/imm64")
                    }
                }
                5 | 6 => {
                    if (!((alen == 3) &&
                        al_truthy(&(xav_valid_cc_p(nth(1, ins)))) &&
                        al_truthy(&(xav_lbl_operand_ok_p(nth(2, ins)))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid jcc condition/label in op ", op.to_string())
                    } else {
                        let tgt = nth(2, ins);
                        let k = xav_lbl_key(tgt);
                        if (local_lbls.contains_key(k) || al_truthy(&(xav_trap_label_p(tgt)))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": jcc target neither local nor known trap: ", tgt.to_string())
                        }
                    }
                }
                7 | 8 => {
                    if (!((alen == 2) && al_truthy(&(xav_lbl_operand_ok_p(nth(1, ins)))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid jmp label in op ", op.to_string())
                    } else {
                        let tgt = nth(1, ins);
                        let k = xav_lbl_key(tgt);
                        if (local_lbls.contains_key(k) ||
                            fn_entries.contains_key(k) ||
                            (stringp(tgt) && al_truthy(&(xav_str_starts_with_p(tgt, "rt_"))))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": jmp target neither local nor valid fn entry/rt_*: ", tgt.to_string())
                        }
                    }
                }
                9 => {
                    if (!((alen == 2) && al_truthy(&(xav_lbl_operand_ok_p(nth(1, ins)))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid call label")
                    } else {
                        let tgt = nth(1, ins);
                        let k = xav_lbl_key(tgt);
                        if (fn_entries.contains_key(k) ||
                            (stringp(tgt) && al_truthy(&(xav_str_starts_with_p(tgt, "rt_"))))) {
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
        10 | 11 | 12 | 13 | 31 | 32 | 33 | 70 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_i32_ok_p(nth(2, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid alu/gs imm32 operand in op ", op.to_string())
            }
        }
        15 | 16 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_lbl_operand_ok_p(nth(2, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid rip-load operand in op ", op.to_string())
            }
        }
        17 => {
            if ((alen == 3) &&
                al_truthy(&(xav_lbl_operand_ok_p(nth(1, ins)))) &&
                al_truthy(&(xav_reg_ok_p(nth(2, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid mov-ripr operand")
            }
        }
        18 | 19 | 57 | 58 | 59 | 60 | 61 | 62 | 63 | 64 | 65 | 66 | 67 | 138 => {
            if ((alen == 2) && al_truthy(&(xav_reg_ok_p(nth(1, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid unary reg operand in op ", op.to_string())
            }
        }
        20 => {
            if ((alen == 2) && al_truthy(&(xav_i32_ok_p(nth(1, ins))))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid push-i imm32")
            }
        }
        21 | 50 | 51 | 52 | 53 | 54 | 55 | 68 | 75 | 103 | 104 | 105 => {
            if (alen == 1) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": unexpected operands on 0-arg op ", op.to_string())
            }
        }
        34 | 35 | 36 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                numberp(nth(2, ins)) &&
                (nth(2, ins) >= 0) &&
                (nth(2, ins) <= 63)) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": shift immediate out of 0..63 in op ", op.to_string())
            }
        }
        137 => {
            if ((alen == 3) &&
                al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
                numberp(nth(2, ins)) &&
                (nth(2, ins) >= 0) &&
                (nth(2, ins) <= 31)) {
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
            if ((alen == 4) &&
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

/// Collect local label definitions in an instruction stream into a map
pub fn xav_collect_labels_loop(insts: Vec<Val>, m: XaiStrSet) -> XaiStrSet {
    if insts.is_none() {
        m
    } else {
        let ins = head(insts);
        if (pairp(ins) && numberp(head(ins)) && (head(ins) == 0) && pairp(tail(ins))) {
            xav_collect_labels_loop(tail(insts), map_put(m, xav_lbl_key(nth(1, ins)), true))
        } else {
            xav_collect_labels_loop(tail(insts), m)
        }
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
                        (if (op == 60) { true } else { (if (op == 9) { xav_trap_label_p(nth(1, ins)) } else { None }) })
                    }
                }
            }
        }
    }
}

/// Index a function's label offsets and basic-block leaders in one pass (instruction map is built as an O(1) flat vector).
pub fn xav_index_fn_loop(insts: Vec<Val>, idx: i64, l2i: XaiStrIntMap, llist: Vec<Val>, bstarts: XaiIntSet) -> Vec<Val> {
    if insts.is_none() {
        vec![idx, l2i, reverse(llist), bstarts]
    } else {
        let ins = head(insts);
        let op = head(ins);
        let bs1 = (if (idx == 0) { map_put(bstarts, 0, true) } else { bstarts });
        let is_lbl = (op == 0);
        let l2i2 = (if al_truthy(&(is_lbl)) { map_put(l2i, xav_lbl_key(nth(1, ins)), idx) } else { l2i });
        let llist2 = (if al_truthy(&(is_lbl)) { cons(nth(1, ins), llist) } else { llist });
        let bs2 = (if al_truthy(&(is_lbl)) { map_put(bs1, idx, true) } else { bs1 });
        let bs3 = if (al_truthy(&(xav_is_term_inst_p(ins))) && (!tail(insts).is_none())) {
            map_put(bs2, al_wrap((idx + 1)), true)
        } else {
            bs2
        };
        xav_index_fn_loop(tail(insts), al_wrap((idx + 1)), l2i2, llist2, bs3)
    }
}

/// Build O(1) instruction vector, label map, label list, and block-start set for one function.
pub fn xav_index_fn(insts: Vec<Val>) -> Vec<Val> {
    let res = xav_index_fn_loop(insts, 0, HashMap::new(), None, HashMap::new());
    vec![nth(0, res), apply(vec, insts), nth(1, res), nth(2, res), nth(3, res)]
}

/// Build basic blocks from bstarts over 0..n-1
/// Returns (list nb bmap idx-to-blk) where bmap[b] = (list start end)
pub fn xav_build_blocks_loop(idx: i64, n: i64, bstarts: XaiIntSet, cur_start: i64, nb: i64, bmap: XaiIntListMap, i2b: XaiIntIntMap) -> Vec<Val> {
    if (idx >= n) {
        if (cur_start < n) {
            vec![al_wrap((nb + 1)), map_put(bmap, nb, vec![cur_start, n]), map_put(i2b, cur_start, nb)]
        } else {
            vec![nb, bmap, i2b]
        }
    } else if ((idx > cur_start) && bstarts.contains_key(idx)) {
        xav_build_blocks_loop(al_wrap((idx + 1)), n, bstarts, idx, al_wrap((nb + 1)), map_put(bmap, nb, vec![cur_start, idx]), map_put(i2b, cur_start, nb))
    } else {
        xav_build_blocks_loop(al_wrap((idx + 1)), n, bstarts, cur_start, nb, bmap, i2b)
    }
}

/// Map every label key in l2i to its block id
pub fn xav_map_lbls_to_blks(ks: XaiStrList, l2i: XaiStrIntMap, i2b: XaiIntIntMap, out: XaiStrIntMap) -> XaiStrIntMap {
    if ks.is_none() {
        out
    } else {
        let k = head(ks);
        let idx = l2i.get(k);
        let blk = i2b.get(idx);
        xav_map_lbls_to_blks(tail(ks), l2i, i2b, map_put(out, k, blk))
    }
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
            (nth(1, i1) == dst_reg) &&
            (head(i2) == 15) &&
            (nth(1, i2) == nth(2, i1)) &&
            stringp(nth(2, i2)) &&
            al_truthy(&(xav_str_contains_p(nth(2, i2), ".Lctbl_")))) {
            nth(2, i2)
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
pub fn xav_block_succs(b: i64, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String) -> Val {
    let br = bmap.get(b);
    let s = nth(0, br);
    let e = nth(1, br);
    let last_idx = al_wrap((e - 1));
    let ins = al_at(imap, last_idx);
    let op = head(ins);
    let has_fall = (al_wrap((b + 1)) < nb);
    let fall = (if al_truthy(&(has_fall)) { vec![al_wrap((b + 1))] } else { None });
    if ((op == 7) || (op == 8)) {
        let k = xav_lbl_key(nth(1, ins));
        if l2b.contains_key(k) {
            (vec![l2b.get(k)], None, None)
        } else {
            (None, None, None)
        }
    } else if ((op == 5) || (op == 6)) {
        if (!al_truthy(&(has_fall))) {
            (None, None, concat(fn_name, "@", last_idx.to_string(), ": conditional branch falls off end of function without ret/jmp/trap"))
        } else {
            let k = xav_lbl_key(nth(2, ins));
            if l2b.contains_key(k) {
                (cons(l2b.get(k), fall), None, None)
            } else {
                (fall, None, None)
            }
        }
    } else if (op == 21) {
        (None, None, None)
    } else if (op == 60) {
        let tlbl = xav_jtbl_label_at(imap, s, last_idx, nth(1, ins));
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
    } else if ((op == 9) && al_truthy(&(xav_trap_label_p(nth(1, ins))))) {
        (None, None, None)
    } else {
        if (!al_truthy(&(has_fall))) {
            (None, None, concat(fn_name, "@", last_idx.to_string(), ": control falls off end of function without ret/jmp/trap"))
        } else {
            (fall, None, None)
        }
    }
}

