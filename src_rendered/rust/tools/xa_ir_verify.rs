// [Alien pure view (rust) | 400 fns, 0 structs | 60 effectful]
// effects: sys-exec=5, spawn=1
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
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

/// Return a 2-value failure tuple for xav-bind-ok error-chaining.
pub fn xav_fail2(msg: String) -> (bool, String) {
    (None, msg)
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
    } else if al_truthy(pred(head(xs))) {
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
    } else if al_truthy(pred(head(xs))) {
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
    } else if al_truthy(xav_is_ws(al_at(s, i))) {
        xav_trim_left(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Scan backward past trailing ASCII whitespace and return the trimmed end index.
pub fn xav_trim_right(s: String, end: i64, lo: i64) -> i64 {
    if (end <= lo) {
        lo
    } else if al_truthy(xav_is_ws(al_at(s, al_wrap((end - 1))))) {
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
    } else if al_truthy(xav_is_hex_char_p(al_at(s, i))) {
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

/// Accumulate an unsigned decimal integer from ASCII digits, returning nil on invalid bytes.
pub fn xav_parse_uint_loop(s: String, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xav_parse_uint_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        } else {
            None
        }
    }
}

/// Parse a non-empty unsigned decimal digit string, or return nil if malformed.
pub fn xav_parse_uint(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else {
        xav_parse_uint_loop(s, 0, n, 0)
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
    let s1 = if al_truthy(xav_str_starts_with_p(s, "0x")) {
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
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))))
}

/// Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
// !caps: (!fs-ro !exec)
pub fn xav_resolve_tool(name: String) -> Option<String> {
    if al_truthy(xav_executable_p(concat("/usr/bin/", name))) {
        concat("/usr/bin/", name)
    } else if al_truthy(xav_executable_p(concat("/bin/", name))) {
        concat("/bin/", name)
    } else if al_truthy(xav_executable_p(concat("/usr/local/bin/", name))) {
        concat("/usr/local/bin/", name)
    } else {
        let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac";
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
        let found = (if (nth(0, ex) == 0) { xav_trim(nth(1, ex)) } else { "" });
        if ((found.len() > 0) && al_truthy(xav_executable_p(found))) {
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
    } else {
        None
    }
}

/// Update only left-hand slots whose taint changes in the join.
pub fn xav_rslots_merge_left(ks: XaiIntList, a: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        a
    } else {
        let k = head(ks);
        let old = a.get(k);
        let v = xav_rslots_merge_val(old, b.get(k));
        xav_rslots_merge_left(tail(ks), (if al_eq(v, old) { a } else { map_put(a, k, v) }), b)
    }
}

/// Add right-only slots, demoting allocation pointers that lack left-hand proof.
pub fn xav_rslots_merge_right(ks: XaiIntList, acc: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xav_rslots_merge_right(tail(ks), (if acc.contains_key(k) { acc } else { map_put(acc, k, xav_rslots_merge_val(None, b.get(k))) }), b)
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
    if al_truthy(flag) {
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

/// Collect all .text code labels defined across a list of `(fn-name . insts)` entries.
pub fn xav_collect_code_lbls_fns(fns: Val, m: XaiStrSet) -> XaiStrSet {
    if (!pairp(fns)) {
        m
    } else {
        let f = head(fns);
        xav_collect_code_lbls_fns(tail(fns), (if pairp(f) { xav_collect_code_lbls_insts(tail(f), m) } else { m }))
    }
}

/// Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts)`.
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
        let m2 = if (pairp(fe) && (xav_list_len(fe) == 5)) {
            xav_collect_code_lbls_insts(nth(4, fe), m1)
        } else {
            m1
        };
        xav_amir_collect_code_lbls(tail(fents), m2)
    }
}

/// Advance past SSE2-scanned whitespace and semicolon line comments in S-expression input.
pub fn xav_skip_ws(s: String, idx: i64, n: i64) -> i64 {
    let p = bytes_skip_ws(s, idx);
    if (p >= n) {
        n
    } else if (al_at(s, p) == 59) {
        let nl = bytes_find_byte(s, al_wrap((p + 1)), 10);
        if (nl < 0) {
            n
        } else {
            xav_skip_ws(s, al_wrap((nl + 1)), n)
        }
    } else {
        p
    }
}

/// Translate a backslash-escaped character inside an S-expression string literal.
pub fn xav_unesc_char(ncc: i64, s: String, idx1: i64) -> String {
    match ncc {
        110 => {
            "\n"
        }
        116 => {
            "\t"
        }
        114 => {
            "\r"
        }
        34 => {
            "\""
        }
        92 => {
            "\\"
        }
        _ => {
            string_ref(s, idx1)
        }
    }
}

/// Slow-path string literal scanner handling backslash escapes via chunked byte slices.
pub fn xav_scan_str_esc(s: String, idx: i64, n: i64, seg_start: i64, acc: XaiStrList) -> Val {
    if (idx >= n) {
        cons(None, "unterminated string literal")
    } else {
        let cc = al_at(s, idx);
        if (cc == 34) {
            let acc2 = if (idx > seg_start) {
                cons((&s[seg_start..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            cons(true, cons(al_wrap((idx + 1)), bytes_concat(reverse(acc2))))
        } else if ((cc == 92) && (al_wrap((idx + 1)) < n)) {
            let acc2 = if (idx > seg_start) {
                cons((&s[seg_start..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            let idx1 = al_wrap((idx + 1));
            let rep = xav_unesc_char(al_at(s, idx1), s, idx1);
            let nxt = al_wrap((idx + 2));
            xav_scan_str_esc(s, nxt, n, nxt, cons(rep, acc2))
        } else {
            xav_scan_str_esc(s, al_wrap((idx + 1)), n, seg_start, acc)
        }
    }
}

/// Find the first backslash before a closing quote to choose fast-slice vs escape scanning.
pub fn xav_find_bs_before(s: String, idx: i64, end: i64) -> i64 {
    if (idx >= end) {
        -1
    } else if (al_at(s, idx) == 92) {
        idx
    } else {
        xav_find_bs_before(s, al_wrap((idx + 1)), end)
    }
}

/// Scan a double-quoted string literal, slicing directly when no escapes are present.
pub fn xav_scan_str_fast(s: String, start: i64, n: i64) -> Val {
    let q = bytes_find_byte(s, start, 34);
    if (q < 0) {
        cons(None, "unterminated string literal")
    } else {
        let bs = xav_find_bs_before(s, start, q);
        if (bs < 0) {
            cons(
                true,
                cons(
                    al_wrap((q + 1)),
                    (&s[start..q] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                )
            )
        } else {
            xav_scan_str_esc(s, bs, n, start, None)
        }
    }
}

/// Parse a short decimal integer slice directly into a fixnum without intermediate substrings.
pub fn xav_scan_fixnum(s: String, idx: i64, end: i64, acc: i64) -> Option<i64> {
    if (idx >= end) {
        acc
    } else {
        let cc = al_at(s, idx);
        if ((cc >= 48) && (cc <= 57)) {
            xav_scan_fixnum(s, al_wrap((idx + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((cc - 48)))))
        } else {
            None
        }
    }
}

/// Intern a symbol slice case-insensitively using a slice-keyed cache to avoid duplicate allocations.
pub fn xav_intern_sym(s: String, idx: i64, end: i64, symtab: XaiSymCache) -> (Symbol, XaiSymCache) {
    let sl = (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    let hit = symtab.get(sl);
    if al_truthy(hit) {
        (hit, symtab)
    } else {
        let low = string_downcase(sl.to_string());
        let sy = string_to_symbol(low);
        (sy, map_put(symtab, sl, sy))
    }
}

/// Decode an unquoted S-expression atom slice into a fixnum, bigint, nil, t, or interned symbol.
pub fn xav_parse_atom_slice(s: String, idx: i64, end: i64, symtab: XaiSymCache) -> (Val, XaiSymCache) {
    let nlen = al_wrap((end - idx));
    let c0 = al_at(s, idx);
    if ((c0 >= 48) && (c0 <= 57)) {
        if (nlen <= 17) {
            let v = xav_scan_fixnum(s, al_wrap((idx + 1)), end, al_wrap((c0 - 48)));
            if v.is_none() {
                xav_intern_sym(s, idx, end, symtab)
            } else {
                (v, symtab)
            }
        } else if al_truthy(xav_all_digits_p(s, al_wrap((idx + 1)), end)) {
            (((&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64), symtab)
        } else {
            xav_intern_sym(s, idx, end, symtab)
        }
    } else if ((nlen == 3) &&
        ((c0 == 110) || (c0 == 78)) &&
        al_truthy({
            let c1 = al_at(s, al_wrap((idx + 1)));
            ((c1 == 105) || (c1 == 73))
        }) &&
        al_truthy({
            let c2 = al_at(s, al_wrap((idx + 2)));
            ((c2 == 108) || (c2 == 76))
        })) {
        (None, symtab)
    } else if ((nlen == 1) && ((c0 == 116) || (c0 == 84))) {
        (true, symtab)
    } else if ((c0 == 45) &&
        (nlen > 1) &&
        al_truthy({
            let c1 = al_at(s, al_wrap((idx + 1)));
            ((c1 >= 48) && (c1 <= 57))
        })) {
        if (nlen <= 18) {
            let v = xav_scan_fixnum(s, al_wrap((idx + 1)), end, 0);
            if v.is_none() {
                xav_intern_sym(s, idx, end, symtab)
            } else {
                (al_wrap((0 - v)), symtab)
            }
        } else if al_truthy(xav_all_digits_p(s, al_wrap((idx + 1)), end)) {
            (((&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64), symtab)
        } else {
            xav_intern_sym(s, idx, end, symtab)
        }
    } else {
        xav_intern_sym(s, idx, end, symtab)
    }
}

/// Wrap a parsed S-expression in the pending count of (quote ...) forms.
pub fn xav_wrap_quotes(val: Val, cnt: i64) -> Val {
    if (cnt <= 0) {
        val
    } else {
        xav_wrap_quotes(vec![sym("quote"), val], al_wrap((cnt - 1)))
    }
}

/// Iterative explicit-stack S-expression parser for dumped IR files without recursion-depth limits.
pub fn xav_parse_loop(s: String, idx: i64, n: i64, stk: Vec<Vec<Val>>, qstk: XaiIntList, symtab: XaiSymCache) -> Val {
    let i = xav_skip_ws(s, idx, n);
    if (i >= n) {
        if (pairp(tail(stk)) || (head(qstk) > 0)) {
            cons(None, "unclosed '(' or dangling quote")
        } else {
            cons(true, reverse(head(stk)))
        }
    } else {
        let cc = al_at(s, i);
        if (cc > 41) {
            let end = bytes_scan_atom(s, al_wrap((i + 1)));
            let (val, symtab2) = xav_parse_atom_slice(s, i, end, symtab);
            let q = head(qstk);
            if (q == 0) {
                xav_parse_loop(s, end, n, cons(cons(val, head(stk)), tail(stk)), qstk, symtab2)
            } else {
                xav_parse_loop(s, end, n, cons(cons(xav_wrap_quotes(val, q), head(stk)), tail(stk)), cons(0, tail(qstk)), symtab2)
            }
        } else if (cc == 40) {
            xav_parse_loop(s, al_wrap((i + 1)), n, cons(None, stk), cons(0, qstk), symtab)
        } else if (cc == 41) {
            if tail(stk).is_none() {
                cons(None, "unexpected ')'")
            } else if (head(qstk) > 0) {
                cons(None, "dangling quote before ')'")
            } else {
                let closed = reverse(head(stk));
                let pstk = tail(stk);
                let pqstk = tail(qstk);
                let pq = head(pqstk);
                if (pq == 0) {
                    xav_parse_loop(s, al_wrap((i + 1)), n, cons(cons(closed, head(pstk)), tail(pstk)), pqstk, symtab)
                } else {
                    xav_parse_loop(s, al_wrap((i + 1)), n, cons(cons(xav_wrap_quotes(closed, pq), head(pstk)), tail(pstk)), cons(0, tail(pqstk)), symtab)
                }
            }
        } else if (cc == 34) {
            let sres = xav_scan_str_fast(s, al_wrap((i + 1)), n);
            if head(sres).is_none() {
                sres
            } else {
                let pair = tail(sres);
                let nidx = head(pair);
                let sv = tail(pair);
                let q = head(qstk);
                if (q == 0) {
                    xav_parse_loop(s, nidx, n, cons(cons(sv, head(stk)), tail(stk)), qstk, symtab)
                } else {
                    xav_parse_loop(s, nidx, n, cons(cons(xav_wrap_quotes(sv, q), head(stk)), tail(stk)), cons(0, tail(qstk)), symtab)
                }
            }
        } else if (cc == 39) {
            xav_parse_loop(s, al_wrap((i + 1)), n, stk, cons(al_wrap((head(qstk) + 1)), tail(qstk)), symtab)
        } else {
            let end = bytes_scan_atom(s, al_wrap((i + 1)));
            let (val, symtab2) = xav_parse_atom_slice(s, i, end, symtab);
            let q = head(qstk);
            if (q == 0) {
                xav_parse_loop(s, end, n, cons(cons(val, head(stk)), tail(stk)), qstk, symtab2)
            } else {
                xav_parse_loop(s, end, n, cons(cons(xav_wrap_quotes(val, q), head(stk)), tail(stk)), cons(0, tail(qstk)), symtab2)
            }
        }
    }
}

/// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
pub fn xav_skip_shebang(s: String, n: i64) -> i64 {
    if ((n >= 2) && (al_at(s, 0) == 35) && (al_at(s, 1) == 33)) {
        let nl = bytes_find_byte(s, 2, 10);
        if (nl < 0) {
            n
        } else {
            al_wrap((nl + 1))
        }
    } else {
        0
    }
}

/// Parse an IR dump source string into a list of S-expression forms or an error pair.
pub fn xav_parse_sexps(src: String) -> (bool, Val) {
    let n = src.len();
    xav_parse_loop(src, xav_skip_shebang(src, n), n, vec![None], vec![0], HashMap::new())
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

/// Identifies the checked signed integer unboxers whose result stays raw in rax.
pub fn xav_rt_i64_unbox_p(tgt: Val) -> Val {
    ((tgt == "rt_val_to_i64") || (tgt == "rt_val_to_raw_i64"))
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
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_find",
        "rt_b_u8_vec_sum",
        "rt_b_nth",
        "rt_b_assoc",
        "rt_b_member",
        "rt_b_map_get_raw",
        "rt_b_map_has_raw",
        "rt_b_map_has_sym_raw",
        "rt_map_get_str_range",
        "rt_b_string_eq_at",
        "rt_b_string_find",
        "rt_b_slice_eq",
        "rt_str_range_eq",
        "rt_b_f64_eq",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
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
    let m3 = map_put(m2, "rt_b_f64_vec_sum", 31);
    let m4 = map_put(m3, "rt_b_f64_vec_dot", 63);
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
    if (stringp(lbl) && al_truthy(xav_str_ends_with_p(lbl, "$u"))) {
        (&lbl[0..al_wrap((lbl.len() - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        lbl
    }
}

/// Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
pub fn xav_call_clobber_masks(lbl: Val, rt_tbls: Vec<Val>, fn_mv_min: XaiStrIntMap) -> (i64, i64, i64, i64) {
    let rax_only = nth(1, rt_tbls);
    let cca_set = nth(2, rt_tbls);
    let xmm_pres = nth(3, rt_tbls);
    let xmm_part = nth(4, rt_tbls);
    if (lbl.is_none() ||
        (lbl == "rt_call_clo") ||
        (lbl == "rt_b_apply") ||
        (!(al_truthy(xav_str_starts_with_p(lbl, "rt_"))))) {
        let is_f64abi = (if stringp(lbl) { xav_str_ends_with_p(lbl, "$f64") } else { None });
        let mvn = if ((!lbl.is_none()) && (!(al_truthy(xav_str_starts_with_p(lbl, "rt_"))))) {
            al_map_get_or(fn_mv_min, xav_norm_callee_fn(lbl), 1)
        } else {
            1
        };
        let gclr = (if (mvn >= 4) { 263 } else { (if (mvn == 3) { 7 } else { (if (mvn == 2) { 5 } else { 1 }) }) });
        let gset = (4038 & (gclr ^ 65535));
        if al_truthy(is_f64abi) {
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
    (numberp(x) && ((x >= -9223372036854775808) && (x <= bigint("18446744073709551615"))))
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
                    if (!((alen == 2) && al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))) {
                        concat(fn_name, "@", idx.to_string(), ": malformed label inst")
                    } else {
                        let lbl = nth(1, ins);
                        if (stringp(lbl) && al_truthy(xav_str_starts_with_p(lbl, "rt_"))) {
                            concat(fn_name, "@", idx.to_string(), ": forbidden rt_* label definition in user/std IR: ", lbl)
                        } else if (stringp(lbl) &&
                            (al_truthy(xav_str_ends_with_p(lbl, "$u")) ||
                                al_truthy(xav_str_ends_with_p(lbl, "_body")) ||
                                al_truthy(xav_str_ends_with_p(lbl, "_ret")) ||
                                al_truthy(xav_is_tg_sublabel_p(lbl))) &&
                            (!((lbl == concat(fn_name, "$u")) ||
                                (lbl == concat(fn_name, "_body")) ||
                                (lbl == concat(fn_name, "_ret")) ||
                                al_truthy(xav_str_starts_with_p(lbl, concat(fn_name, "_tg")))))) {
                            concat(fn_name, "@", idx.to_string(), ": foreign sublabel inside ", fn_name, ": ", lbl)
                        } else {
                            None
                        }
                    }
                }
                1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 78 | 79 | 80 | 82 | 83 | 84 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 93 | 94 | 99 | 100 | 101 | 102 | 116 | 117 | 118 | 119 | 132 | 133 | 139 => {
                    if ((alen == 3) && al_truthy(xav_reg_ok_p(nth(1, ins))) && al_truthy(xav_reg_ok_p(nth(2, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid reg-reg operand in op ", op.to_string())
                    }
                }
                2 | 14 | 38 | 81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 135 => {
                    if ((alen == 4) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                        al_truthy(xav_i32_ok_p(nth(3, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid reg-mem operand/disp in op ", op.to_string())
                    }
                }
                3 | 39 | 72 | 73 | 74 | 96 | 98 | 107 | 115 | 122 | 128 | 136 => {
                    if ((alen == 4) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_i32_ok_p(nth(2, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mem-reg operand/disp in op ", op.to_string())
                    }
                }
                4 => {
                    if ((alen == 3) && al_truthy(xav_reg_ok_p(nth(1, ins))) && al_truthy(xav_i64_ok_p(nth(2, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mov-ri operand/imm64")
                    }
                }
                5 | 6 => {
                    if (!((alen == 3) &&
                        al_truthy(xav_valid_cc_p(nth(1, ins))) &&
                        al_truthy(xav_lbl_operand_ok_p(nth(2, ins))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid jcc condition/label in op ", op.to_string())
                    } else {
                        let tgt = nth(2, ins);
                        let k = xav_lbl_key(tgt);
                        if (local_lbls.contains_key(k) || al_truthy(xav_trap_label_p(tgt))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": jcc target neither local nor known trap: ", tgt.to_string())
                        }
                    }
                }
                7 | 8 => {
                    if (!((alen == 2) && al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid jmp label in op ", op.to_string())
                    } else {
                        let tgt = nth(1, ins);
                        let k = xav_lbl_key(tgt);
                        if (local_lbls.contains_key(k) ||
                            fn_entries.contains_key(k) ||
                            (stringp(tgt) && al_truthy(xav_str_starts_with_p(tgt, "rt_")))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": jmp target neither local nor valid fn entry/rt_*: ", tgt.to_string())
                        }
                    }
                }
                9 => {
                    if (!((alen == 2) && al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid call label")
                    } else {
                        let tgt = nth(1, ins);
                        let k = xav_lbl_key(tgt);
                        if (fn_entries.contains_key(k) || (stringp(tgt) && al_truthy(xav_str_starts_with_p(tgt, "rt_")))) {
                            None
                        } else {
                            concat(fn_name, "@", idx.to_string(), ": call target not a valid fn entry or rt_* helper: ", tgt.to_string())
                        }
                    }
                }
                10 | 11 | 12 | 13 | 31 | 32 | 33 | 70 => {
                    if ((alen == 3) && al_truthy(xav_reg_ok_p(nth(1, ins))) && al_truthy(xav_i32_ok_p(nth(2, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid alu/gs imm32 operand in op ", op.to_string())
                    }
                }
                15 | 16 => {
                    if ((alen == 3) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_lbl_operand_ok_p(nth(2, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid rip-load operand in op ", op.to_string())
                    }
                }
                17 => {
                    if ((alen == 3) &&
                        al_truthy(xav_lbl_operand_ok_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mov-ripr operand")
                    }
                }
                18 | 19 | 57 | 58 | 59 | 60 | 61 | 62 | 63 | 64 | 65 | 66 | 67 | 138 => {
                    if ((alen == 2) && al_truthy(xav_reg_ok_p(nth(1, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid unary reg operand in op ", op.to_string())
                    }
                }
                20 => {
                    if ((alen == 2) && al_truthy(xav_i32_ok_p(nth(1, ins)))) {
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
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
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
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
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
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(3, ins))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid SIB load regs in op ", op.to_string())
                    } else if (nth(3, ins) == 4) {
                        concat(fn_name, "@", idx.to_string(), ": forbidden rsp (reg 4) as SIB index in op ", op.to_string())
                    } else {
                        None
                    }
                }
                41 | 43 | 45 => {
                    if (!((alen == 4) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(3, ins))))) {
                        concat(fn_name, "@", idx.to_string(), ": invalid SIB store regs in op ", op.to_string())
                    } else if (nth(2, ins) == 4) {
                        concat(fn_name, "@", idx.to_string(), ": forbidden rsp (reg 4) as SIB index in op ", op.to_string())
                    } else {
                        None
                    }
                }
                142 => {
                    if ((alen == 4) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_i32_ok_p(nth(2, ins))) &&
                        al_truthy(xav_i32_ok_p(nth(3, ins)))) {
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
                    if ((alen == 2) && al_truthy(xav_lbl_operand_ok_p(nth(1, ins)))) {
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
                    if ((alen == 3) && al_truthy(xav_i32_ok_p(nth(1, ins))) && al_truthy(xav_reg_ok_p(nth(2, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid mov-gsr operand")
                    }
                }
                76 => {
                    if ((alen == 4) &&
                        al_truthy(xav_valid_cc_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid cmovcc operand")
                    }
                }
                77 => {
                    if ((alen == 4) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                        al_truthy(xav_i32_ok_p(nth(3, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid imul-rri operand")
                    }
                }
                108 | 109 | 110 | 113 | 123 | 124 | 125 | 129 | 130 | 131 => {
                    if ((alen == 4) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                        None
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": invalid VEX yyy operand in op ", op.to_string())
                    }
                }
                112 => {
                    if ((alen == 4) &&
                        al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                        al_truthy(xav_reg_ok_p(nth(2, ins))) &&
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

/// Top-level function boundary label (keeps ONLY cur-fn's own $u, _body, _ret, and _tgN inside owning fn!)
pub fn xav_fn_start_label_p(lbl: Val, cur_fn: Val) -> bool {
    if (!stringp(lbl)) {
        None
    } else if ((!cur_fn.is_none()) &&
        ((lbl == concat(cur_fn, "$u")) ||
            (lbl == concat(cur_fn, "_body")) ||
            (lbl == concat(cur_fn, "_ret")) ||
            al_truthy(xav_str_starts_with_p(lbl, concat(cur_fn, "_tg"))))) {
        None
    } else {
        if (lbl == "xa_init_program") {
            true
        } else {
            al_or(
                xav_str_starts_with_p(lbl, "xa_init_"),
                || al_or(
                    xav_str_starts_with_p(lbl, "xfn_"),
                    || al_or(
                        xav_str_starts_with_p(lbl, "xfn:"),
                        || al_or(xav_str_starts_with_p(lbl, "xlam_"), || (lbl == "_start"))
                    )
                )
            )
        }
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

/// Collect ONLY valid callable function entry labels (top-level fn name + optional "$u" entry)
/// Check whether a function's instruction list defines a specific label key (e.g. its $u entry).
pub fn xav_fn_has_lbl_loop(insts: Vec<Val>, key: String) -> bool {
    if insts.is_none() {
        None
    } else {
        let ins = head(insts);
        if (pairp(ins) &&
            numberp(head(ins)) &&
            (head(ins) == 0) &&
            pairp(tail(ins)) &&
            (xav_lbl_key(nth(1, ins)) == key)) {
            true
        } else {
            xav_fn_has_lbl_loop(tail(insts), key)
        }
    }
}

/// Record every callable function entry label and its optional $u unchecked entry in a lookup map.
pub fn xav_collect_fn_entries_loop(fns: Vec<Val>, m: XaiStrSet) -> XaiStrSet {
    if fns.is_none() {
        m
    } else {
        let ent = head(fns);
        let fname = head(ent);
        let finsts = tail(ent);
        let m1 = map_put(m, xav_lbl_key(fname), true);
        let ukey = xav_lbl_key(concat(fname, "$u"));
        let m2 = (if al_truthy(xav_fn_has_lbl_loop(finsts, ukey)) { map_put(m1, ukey, true) } else { m1 });
        xav_collect_fn_entries_loop(tail(fns), m2)
    }
}

/// Split instruction stream into list of (cons fn-name fn-insts)
pub fn xav_split_fns_loop(insts: Vec<Val>, cur_fn: Val, cur_acc: Vec<Val>, out: Vec<Val>) -> Vec<Val> {
    if insts.is_none() {
        let out2 = (if cur_fn.is_none() { out } else { cons(cons(cur_fn, reverse(cur_acc)), out) });
        reverse(out2)
    } else {
        let ins = head(insts);
        if (pairp(ins) &&
            numberp(head(ins)) &&
            (head(ins) == 0) &&
            pairp(tail(ins)) &&
            al_truthy(xav_fn_start_label_p(nth(1, ins), cur_fn))) {
            let lbl = nth(1, ins);
            let out2 = (if cur_fn.is_none() { out } else { cons(cons(cur_fn, reverse(cur_acc)), out) });
            xav_split_fns_loop(tail(insts), lbl, vec![ins], out2)
        } else if cur_fn.is_none() {
            if (pairp(ins) && numberp(head(ins)) && ((head(ins) == 50) || (head(ins) == 51))) {
                xav_split_fns_loop(tail(insts), cur_fn, cur_acc, out)
            } else {
                xav_split_fns_loop(tail(insts), "_anon", vec![ins], out)
            }
        } else {
            xav_split_fns_loop(tail(insts), cur_fn, cons(ins, cur_acc), out)
        }
    }
}

/// Partition a flat IR instruction stream into per-function (name . insts) entries.
pub fn xav_split_fns(insts: Vec<Val>) -> Vec<Val> {
    xav_split_fns_loop(insts, None, None, None)
}

/// Pure alias trampoline: only labels / align + single unconditional jmp to an EXTERNAL fn entry or rt_*
pub fn xav_alias_target_loop(insts: Vec<Val>, local_lbls: XaiStrIntMap, fn_entries: XaiStrSet, seen_jmp: Val) -> Val {
    if insts.is_none() {
        if seen_jmp.is_none() {
            None
        } else {
            let k = xav_lbl_key(seen_jmp);
            if ((!local_lbls.contains_key(k)) &&
                (fn_entries.contains_key(k) ||
                    (stringp(seen_jmp) && al_truthy(xav_str_starts_with_p(seen_jmp, "rt_"))))) {
                seen_jmp
            } else {
                None
            }
        }
    } else {
        let ins = head(insts);
        let op = head(ins);
        if ((op == 0) || (op == 50) || (op == 51)) {
            xav_alias_target_loop(tail(insts), local_lbls, fn_entries, seen_jmp)
        } else if (seen_jmp.is_none() && ((op == 7) || (op == 8))) {
            xav_alias_target_loop(tail(insts), local_lbls, fn_entries, nth(1, ins))
        } else {
            None
        }
    }
}

/// Pre-pass for H2: compute guaranteed minimum MV return count (1..4) per function
pub fn xav_scan_fn_mv_loop(insts: Vec<Val>, local_lbls: XaiStrSet, prev2: Val, prev1: Val, min_ret: i64, tail_cals: XaiStrList, dead: bool) -> (i64, XaiStrList) {
    if insts.is_none() {
        cons(min_ret, tail_cals)
    } else {
        let ins = head(insts);
        let op = (if (pairp(ins) && numberp(head(ins))) { head(ins) } else { -1 });
        if (op == 0) {
            xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, None)
        } else if al_truthy(dead) {
            xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, true)
        } else if ((op == 9) && pairp(tail(ins)) && al_truthy(xav_trap_label_p(nth(1, ins)))) {
            xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, true)
        } else if (op == 21) {
            let is_mv = (
                (!prev1.is_none()) &&
                (
                    pairp(prev1) &&
                    (
                        (head(prev1) == 71) &&
                        (
                            (xav_list_len(prev1) == 3) &&
                            (
                                (nth(1, prev1) == 216) &&
                                (
                                    (nth(2, prev1) == 9) &&
                                    (
                                        (!prev2.is_none()) &&
                                        (
                                            pairp(prev2) &&
                                            (
                                                (head(prev2) == 4) &&
                                                (
                                                    (xav_list_len(prev2) == 3) &&
                                                    ((nth(1, prev2) == 9) && (numberp(nth(2, prev2)) && (nth(2, prev2) >= 2)))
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
            let rv = if al_truthy(is_mv) {
                {
                    let nv = nth(2, prev2);
                    if (nv > 4) {
                        4
                    } else {
                        nv
                    }
                }
            } else {
                1
            };
            let mr2 = (if (rv < min_ret) { rv } else { min_ret });
            xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, mr2, tail_cals, true)
        } else if ((op == 7) || (op == 8)) {
            let tgt = (if pairp(tail(ins)) { nth(1, ins) } else { None });
            let k = (if tgt.is_none() { "" } else { xav_lbl_key(tgt) });
            if (tgt.is_none() || local_lbls.contains_key(k) || al_truthy(xav_trap_label_p(tgt))) {
                xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, true)
            } else if (stringp(tgt) && al_truthy(xav_str_starts_with_p(tgt, "rt_"))) {
                xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, 1, tail_cals, true)
            } else {
                xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, cons(xav_norm_callee_fn(tgt), tail_cals), true)
            }
        } else if (op == 60) {
            let is_jtbl = if (!prev1.is_none()) {
                if pairp(prev1) {
                    if (head(prev1) == 44) {
                        if (xav_list_len(prev1) == 4) {
                            if (nth(1, prev1) == nth(1, ins)) {
                                if (!prev2.is_none()) {
                                    if pairp(prev2) {
                                        if (head(prev2) == 15) {
                                            if (xav_list_len(prev2) == 3) {
                                                if (nth(1, prev2) == nth(2, prev1)) {
                                                    (if stringp(nth(2, prev2)) { xav_str_contains_p(nth(2, prev2), ".Lctbl_") } else { None })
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
            xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, (if al_truthy(is_jtbl) { min_ret } else { 1 }), tail_cals, true)
        } else {
            xav_scan_fn_mv_loop(tail(insts), local_lbls, prev1, ins, min_ret, tail_cals, None)
        }
    }
}

/// Seed per-function minimum MV return counts and tail-call edges for the H2 MV fixed-point pass.
pub fn xav_seed_mv_info_loop(fns: Vec<Val>, info: HashMap<String, (i64, XaiStrList)>, cur: XaiStrIntMap, names: XaiStrList) -> Vec<Val> {
    if fns.is_none() {
        vec![info, cur, reverse(names)]
    } else {
        let ent = head(fns);
        let fname = head(ent);
        let finsts = tail(ent);
        let loc = xav_collect_labels_loop(finsts, HashMap::new());
        let res = xav_scan_fn_mv_loop(finsts, loc, None, None, 5, None, None);
        let mr = head(res);
        let tcs = tail(res);
        let init_v = (if (mr == 5) { (if tcs.is_none() { 1 } else { 4 }) } else { mr });
        xav_seed_mv_info_loop(tail(fns), map_put(info, fname, res), map_put(cur, fname, init_v), cons(fname, names))
    }
}

/// Lower a function's guaranteed MV return count by the minimum across all of its tail callees.
pub fn xav_min_tail_mv_loop(tcs: XaiStrList, cur: XaiStrIntMap, acc: i64) -> i64 {
    if tcs.is_none() {
        acc
    } else {
        let tv = al_map_get_or(cur, head(tcs), 1);
        let acc2 = (if (tv < acc) { tv } else { acc });
        xav_min_tail_mv_loop(tail(tcs), cur, acc2)
    }
}

/// Run one relaxation pass propagating minimum MV return counts across interprocedural tail calls.
pub fn xav_mv_fixpt_pass(names: XaiStrList, info: HashMap<String, (i64, XaiStrList)>, cur: XaiStrIntMap, changed: bool) -> (XaiStrIntMap, bool) {
    if names.is_none() {
        (cur, changed)
    } else {
        let fn_ = head(names);
        let v0 = cur.get(fn_);
        let tcs = tail(info.get(fn_));
        let v1 = xav_min_tail_mv_loop(tcs, cur, v0);
        if (v1 < v0) {
            xav_mv_fixpt_pass(tail(names), info, map_put(cur, fn_, v1), true)
        } else {
            xav_mv_fixpt_pass(tail(names), info, cur, changed)
        }
    }
}

/// Iterate MV return-count relaxation until fixed point or iteration cap.
pub fn xav_mv_fixpt_loop(names: XaiStrList, info: HashMap<String, (i64, XaiStrList)>, cur: XaiStrIntMap, iters: i64) -> XaiStrIntMap {
    if (iters <= 0) {
        cur
    } else {
        let (cur2, ch): (XaiStrIntMap, bool) = xav_mv_fixpt_pass(names, info, cur, None);
        if ch.is_none() {
            cur2
        } else {
            xav_mv_fixpt_loop(names, info, cur2, al_wrap((iters - 1)))
        }
    }
}

/// Compute each function's statically guaranteed minimum MV return count (1..4) for Analysis 5.
pub fn xav_compute_fn_mv_min(all_fns: Vec<Val>) -> XaiStrIntMap {
    let seeded = xav_seed_mv_info_loop(all_fns, HashMap::new(), HashMap::new(), None);
    let info = nth(0, seeded);
    let cur0 = nth(1, seeded);
    let names = nth(2, seeded);
    xav_mv_fixpt_loop(names, info, cur0, 12)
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
        let l2i2 = (if al_truthy(is_lbl) { map_put(l2i, xav_lbl_key(nth(1, ins)), idx) } else { l2i });
        let llist2 = (if al_truthy(is_lbl) { cons(nth(1, ins), llist) } else { llist });
        let bs2 = (if al_truthy(is_lbl) { map_put(bs1, idx, true) } else { bs1 });
        let bs3 = if (al_truthy(xav_is_term_inst_p(ins)) && (!tail(insts).is_none())) {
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
            al_truthy(xav_str_contains_p(nth(2, i2), ".Lctbl_"))) {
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
        if (stringp(lbl) && (al_truthy(xav_str_starts_with_p(lbl, arm_pfx)) || (lbl == def_lbl))) {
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
    let fall = (if al_truthy(has_fall) { vec![al_wrap((b + 1))] } else { None });
    if ((op == 7) || (op == 8)) {
        let k = xav_lbl_key(nth(1, ins));
        if l2b.contains_key(k) {
            (vec![l2b.get(k)], None, None)
        } else {
            (None, None, None)
        }
    } else if ((op == 5) || (op == 6)) {
        if (!al_truthy(has_fall)) {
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
    } else if ((op == 9) && al_truthy(xav_trap_label_p(nth(1, ins)))) {
        (None, None, None)
    } else {
        if (!al_truthy(has_fall)) {
            (None, None, concat(fn_name, "@", last_idx.to_string(), ": control falls off end of function without ret/jmp/trap"))
        } else {
            (fall, None, None)
        }
    }
}

/// Pack the 9 components of the unified CFG abstract state into a fixed-layout list.
pub fn xav_mk_st(rsp: i64, nslots: i64, flags: i64, r12c: i64, r12b: i64, vk: i64, rslots: XaiRslotsMap, gcl: i64, xcl: i64, nfx: i64) -> Vec<Val> {
    vec![rsp, nslots, flags, r12c, r12b, vk, rslots, gcl, xcl, nfx]
}

/// Initial reg-vkind: all 16 GPRs start tagged (1 = 0b01 -> 0x55555555 = 1431655765)
pub fn xav_entry_state() -> Vec<Val> {
    xav_mk_st(0, 0, 0, 4096, 0, 1431655765, HashMap::new(), 0, 0, 0)
}

/// Test whether a bit is set in the abstract state's frame/provenance flags word.
pub fn xav_flag_p(flags: i64, bit: i64) -> bool {
    (!((flags & bit) == 0))
}

/// Set a bit in the abstract state's frame/provenance flags word.
pub fn xav_flag_set(flags: i64, bit: i64) -> i64 {
    (flags | bit)
}

/// Clear bit(s) in the frame/provenance flags word (bits 0..12; bits 16.. carry the running-count HI, kept).
pub fn xav_flag_clr(flags: i64, bit: i64) -> i64 {
    (flags & (bit ^ -1))
}

/// Extract the 2-bit value-kind tag (uninit/tagged/raw/any) for a GPR from the packed 32-bit word.
pub fn xav_vk_get(vk: i64, r: i64) -> i64 {
    ((vk >> (al_wrap((r << 1)) & 63)) & 3)
}

/// Update a single GPR's 2-bit value-kind tag inside the packed 32-bit value-kind word.
pub fn xav_vk_set(vk: i64, r: i64, v: i64) -> i64 {
    let sh = al_wrap((r << 1));
    let clr = ((al_wrap((3 << (sh & 63))) ^ 4294967295) & 4294967295);
    ((vk & clr) | al_wrap(((v & 3) << (sh & 63))))
}

/// Lattice total order: tagged(1) < any(3) < uninit(0) < raw(2)
pub fn xav_vk_rank(v: i64) -> i64 {
    match v {
        1 => {
            0
        }
        3 => {
            1
        }
        0 => {
            2
        }
        _ => {
            3
        }
    }
}

/// Join two single-register value kinds using the conservative safety lattice (tagged < any < uninit < raw).
pub fn xav_vk_join1(a: i64, b: i64) -> i64 {
    if (a == b) {
        a
    } else if (xav_vk_rank(a) >= xav_vk_rank(b)) {
        a
    } else {
        b
    }
}

/// Pointwise join of 16 two-bit value kinds. The inverted low bit is the high rank bit;
/// the original high bit is the low rank bit. Select the right lane only when its rank is larger.
pub fn xav_vk_join(v1: i64, v2: i64) -> i64 {
    let diff = (v1 ^ v2);
    let hi_diff = (diff & 1431655765);
    let right_hi_wins = (v1 & hi_diff);
    let right_lo_wins = ((v2 >> 1) & (diff >> 1));
    let right = (right_hi_wins | (right_lo_wins & (1431655765 ^ hi_diff)));
    let lanes = (right | al_wrap((right << 1)));
    (v1 ^ (lanes & diff))
}

/// Test exact equality of two CFG abstract states to detect worklist fixed-point convergence.
pub fn xav_state_eq_p(s1: Vec<Val>, s2: Vec<Val>) -> bool {
    (
        (nth(0, s1) == nth(0, s2)) &&
        (
            (nth(1, s1) == nth(1, s2)) &&
            (
                (nth(2, s1) == nth(2, s2)) &&
                (
                    (nth(3, s1) == nth(3, s2)) &&
                    (
                        (nth(4, s1) == nth(4, s2)) &&
                        (
                            (nth(5, s1) == nth(5, s2)) &&
                            (
                                (nth(7, s1) == nth(7, s2)) &&
                                ((nth(8, s1) == nth(8, s2)) && ((nth(9, s1) == nth(9, s2)) && (nth(6, s1) == nth(6, s2))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Merge two abstract states at a CFG join point.
/// Structural frame bits (0..5, 9 = 575) MUST match EXACTLY across incoming edges; counted frames merge to the smaller
/// running GC slot count (xa-gcd-run stores counts per path), while a noalloc (0) count must match exactly.
/// Returns (values ok-p merged-or-err)
pub fn xav_state_merge(old: Vec<Val>, new: Vec<Val>, fn_name: String, blk: i64) -> Val {
    let rsp1 = nth(0, old);
    let rsp2 = nth(0, new);
    let ns1 = nth(1, old);
    let ns2 = nth(1, new);
    let fl1 = nth(2, old);
    let fl2 = nth(2, new);
    if (!(rsp1 == rsp2)) {
        (None, concat(fn_name, " blk#", blk.to_string(), ": stack depth mismatch at merge (", rsp1.to_string(), " vs ", rsp2.to_string(), ")"))
    } else if (!((fl1 & 575) == (fl2 & 575))) {
        (None, concat(fn_name, " blk#", blk.to_string(), ": frame structural state mismatch at merge (", (fl1 & 575).to_string(), " vs ", (fl2 & 575).to_string(), ")"))
    } else if (al_truthy(xav_flag_p(fl1, 1)) && (!(ns1 == ns2)) && ((ns1 < 3) || (ns2 < 3))) {
        (None, concat(fn_name, " blk#", blk.to_string(), ": frame nslots mismatch at merge (", ns1.to_string(), " vs ", ns2.to_string(), ")"))
    } else {
        let struct_fl = (fl1 & 575);
        let dirty_fl = ((fl1 | fl2) & 448);
        let and_fl = ((fl1 & fl2) & 7168);
        let mfl = ((struct_fl | (dirty_fl | and_fl)) | al_wrap(((if (xav_hi(fl1) > xav_hi(fl2)) { xav_hi(fl1) } else { xav_hi(fl2) }) << 16)));
        let mr12c = (nth(3, old) & nth(3, new));
        let mr12b = (nth(4, old) & nth(4, new));
        let mvk = xav_vk_join(nth(5, old), nth(5, new));
        let mrslots = xav_rslots_merge(nth(6, old), nth(6, new));
        let mgcl = (nth(7, old) | nth(7, new));
        let mxcl = (nth(8, old) | nth(8, new));
        let mnfx = (nth(9, old) | nth(9, new));
        (true, xav_mk_st(rsp1, (if (ns2 < ns1) { ns2 } else { ns1 }), mfl, mr12c, mr12b, mvk, mrslots, mgcl, mxcl, mnfx))
    }
}

/// Return (values gpr-reads gpr-writes xmm-reads xmm-writes) bitmasks for instruction
pub fn xav_inst_rw_masks(ins: Val) -> Val {
    let op = head(ins);
    match op {
        0 | 5 | 6 | 7 | 8 | 20 | 21 | 46 | 47 | 48 | 49 | 50 | 51 | 75 | 105 => {
            (0, 0, 0, 0)
        }
        1 => {
            (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        }
        2 | 14 | 38 | 135 => {
            (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        }
        3 | 39 | 136 => {
            ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), 0, 0, 0)
        }
        142 => {
            (xav_bit(nth(1, ins)), 0, 0, 0)
        }
        4 | 15 | 16 | 70 => {
            (0, xav_bit(nth(1, ins)), 0, 0)
        }
        9 => {
            (0, 0, 0, 0)
        }
        10 | 13 => {
            (xav_bit(nth(1, ins)), 0, 0, 0)
        }
        11 | 12 | 31 | 32 | 33 | 34 | 35 | 36 | 61 | 62 | 137 | 138 => {
            let b = xav_bit(nth(1, ins));
            (b, b, 0, 0)
        }
        17 | 71 => {
            (xav_bit(nth(2, ins)), 0, 0, 0)
        }
        18 => {
            (xav_bit(nth(1, ins)), 0, 0, 0)
        }
        19 => {
            (0, xav_bit(nth(1, ins)), 0, 0)
        }
        22 | 28 => {
            ((xav_bit(nth(1, ins)) | xav_bit(nth(2, ins))), 0, 0, 0)
        }
        24 | 27 | 163 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if (d == s) {
                (0, xav_bit(d), 0, 0)
            } else {
                ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
            }
        }
        23 | 25 | 26 | 29 | 30 | 37 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
        }
        40 | 42 | 44 | 120 => {
            ((xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)), 0, 0)
        }
        41 | 43 | 45 => {
            ((xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), 0, 0, 0)
        }
        52 => {
            (1, 4, 0, 0)
        }
        53 => {
            (1, 2051, 0, 0)
        }
        54 | 55 => {
            (194, 194, 0, 0)
        }
        56 | 69 | 78 | 139 => {
            (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        }
        57 | 58 | 67 => {
            ((xav_bit(nth(1, ins)) | 2), xav_bit(nth(1, ins)), 0, 0)
        }
        59 | 60 => {
            (xav_bit(nth(1, ins)), 0, 0, 0)
        }
        63 | 64 => {
            ((1 | xav_bit(nth(1, ins))), 5, 0, 0)
        }
        65 | 66 => {
            ((5 | xav_bit(nth(1, ins))), 5, 0, 0)
        }
        68 => {
            (0, 5, 0, 0)
        }
        72 | 73 => {
            ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(3, ins)), 0, 0)
        }
        74 => {
            ((1 | (xav_bit(nth(1, ins)) | xav_bit(nth(3, ins)))), 1, 0, 0)
        }
        76 => {
            let d = nth(2, ins);
            let s = nth(3, ins);
            ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
        }
        77 => {
            (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        }
        79 | 92 => {
            (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
        }
        80 | 84 | 93 | 132 => {
            (0, xav_bit(nth(1, ins)), xav_bit(nth(2, ins)), 0)
        }
        81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 => {
            (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
        }
        82 | 83 | 85 | 86 | 87 | 88 | 89 | 99 | 100 | 101 | 102 | 118 | 119 | 153 | 154 | 156 | 157 | 159 | 160 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            (0, 0, (xav_bit(d) | xav_bit(s)), xav_bit(d))
        }
        90 | 94 | 116 | 117 | 133 | 152 | 155 => {
            (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
        }
        158 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            (0, 0, (1 | (xav_bit(d) | xav_bit(s))), xav_bit(d))
        }
        91 => {
            (0, 0, (xav_bit(nth(1, ins)) | xav_bit(nth(2, ins))), 0)
        }
        96 | 98 | 107 | 115 | 122 | 128 | 151 => {
            (xav_bit(nth(1, ins)), 0, xav_bit(nth(3, ins)), 0)
        }
        103 => {
            (3, 15, 0, 0)
        }
        104 => {
            (2, 5, 0, 0)
        }
        108 | 109 | 123 | 124 | 129 | 130 | 131 => {
            (0, 0, (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)))
        }
        110 | 125 | 161 | 162 => {
            (0, 0, (xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), xav_bit(nth(1, ins)))
        }
        112 => {
            (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
        }
        113 => {
            let d = nth(1, ins);
            let s1 = nth(2, ins);
            let s2 = nth(3, ins);
            if (s1 == s2) {
                (0, 0, 0, xav_bit(d))
            } else {
                (0, 0, (xav_bit(s1) | xav_bit(s2)), xav_bit(d))
            }
        }
        164 | 165 | 166 | 167 | 173 => {
            (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
        }
        168 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if (d == s) {
                (0, 0, 0, xav_bit(d))
            } else {
                (0, 0, (xav_bit(d) | xav_bit(s)), xav_bit(d))
            }
        }
        169 | 170 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            (0, 0, (xav_bit(d) | xav_bit(s)), xav_bit(d))
        }
        171 => {
            (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
        }
        172 | 174 => {
            (0, 0, (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)))
        }
        175 | 176 => {
            (0, 0, (xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), xav_bit(nth(1, ins)))
        }
        _ => {
            (0, 0, 0, 0)
        }
    }
}

/// Find first set bit index in 16-bit mask (for diagnostic reporting)
pub fn xav_first_bit_loop(mask: i64, i: i64) -> i64 {
    if (i >= 16) {
        -1
    } else if (!((mask & al_wrap((1 << (i & 63)))) == 0)) {
        i
    } else {
        xav_first_bit_loop(mask, al_wrap((i + 1)))
    }
}

/// Check whether [rbp + off] is inside the GC-scanned local slot window [-8*(nslots+1), -40]
pub fn xav_is_gc_slot_p(framed: bool, nslots: i64, off: i64) -> bool {
    if al_truthy(framed) {
        ((nslots > 3) && ((off <= -40) && (off >= al_wrap((-8 * al_wrap((nslots + 1)))))))
    } else {
        None
    }
}

/// Floor-align signed byte offset to 8-byte slot boundary via two's-complement bitmask
pub fn xav_align_down_8(x: i64) -> i64 {
    (x & -8)
}

/// Taint every 8-byte GC slot in [gc-lo, -40] overlapping half-open byte range [lo, hi)
pub fn xav_taint_gc_loop(slot: i64, end_slot: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    if (slot > end_slot) {
        rslots
    } else {
        xav_taint_gc_loop(al_wrap((slot + 8)), end_slot, map_put(rslots, slot, true))
    }
}

/// Clamp a stack write byte span to the GC-root window and taint every overlapped 8-byte GC slot.
pub fn xav_taint_gc_range(lo: i64, hi: i64, gc_lo: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    let alo = (if (lo > gc_lo) { lo } else { gc_lo });
    let ahi = (if (hi < -32) { hi } else { -32 });
    if (alo >= ahi) {
        rslots
    } else {
        let s0 = xav_align_down_8(alo);
        let s1 = xav_align_down_8(al_wrap((ahi - 1)));
        xav_taint_gc_loop(s0, s1, rslots)
    }
}

/// Taint 8-byte stack slots overlapped by a raw/partial/unaligned store over [lo, hi): fully covered slots become raw (t),
/// while a partially covered 'uninit slot stays 'uninit so its unwritten or stale bytes remain unreadable.
pub fn xav_taint_store_loop(slot: i64, end_slot: i64, lo: i64, hi: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    if (slot > end_slot) {
        rslots
    } else {
        xav_taint_store_loop(al_wrap((slot + 8)), end_slot, lo, hi, if (((slot < lo) || (al_wrap((slot + 8)) > hi)) && al_eq(rslots.get(slot), sym("uninit"))) {
            rslots
        } else {
            map_put(rslots, slot, true)
        })
    }
}

/// Clamp a legacy stack store span [lo, hi) to [min(gc-lo, -408), -32) and apply coverage-aware raw tainting.
pub fn xav_taint_store_range(lo: i64, hi: i64, gc_lo: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    let minlo = (if (gc_lo < -408) { gc_lo } else { -408 });
    let alo = (if (lo > minlo) { lo } else { minlo });
    let ahi = (if (hi < -32) { hi } else { -32 });
    if (alo >= ahi) {
        rslots
    } else {
        xav_taint_store_loop(xav_align_down_8(alo), xav_align_down_8(al_wrap((ahi - 1))), lo, hi, rslots)
    }
}

/// Mark the 8-byte stack slots at rbp offsets from OFF down to END (step 8) 'uninit (unknown contents); with KEEP-RAW,
/// slots already known to hold raw values stay raw.
pub fn xav_uninit_range_loop(off: Val, end: Val, rslots: Val, keep_raw: Val) -> Val {
    if (off < end) {
        rslots
    } else {
        xav_uninit_range_loop(al_wrap((off - 8)), end, if (al_truthy(keep_raw) && al_eq(rslots.get(off), true)) {
            rslots
        } else {
            map_put(rslots, off, sym("uninit"))
        }, keep_raw)
    }
}

/// Running GC slot counts (xa-gcd-run in the compiler): the slots of rbp-offset range [lo, hi) that lie below the
/// active GC window and no deeper than -408 (slot 49, the deepest running-count slot) become 'uninit: freshly reserved
/// by sub rsp, or left unscanned (possibly stale) across a GC-capable call. A later count store that brings such a
/// slot into the window before it is rewritten is rejected (see xav-count-store).
pub fn xav_uninit_below_window(lo: Val, hi: Val, nslots: Val, rslots: Val, keep_raw: Val) -> Val {
    let top = (if (nslots > 3) { al_wrap((-8 * al_wrap((nslots + 1)))) } else { -32 });
    let h = (if (hi < top) { hi } else { top });
    let l = (if (lo > -408) { lo } else { -408 });
    if (l >= h) {
        rslots
    } else {
        xav_uninit_range_loop(xav_align_down_8(al_wrap((h - 1))), (al_wrap((l + 7)) & -8), rslots, keep_raw)
    }
}

/// True when the rbp-offset byte range [lo, lo+w) overlaps a frame slot (at or below -40) marked 'uninit: never
/// written since reserved, or left unscanned across a GC-capable call (see xav-uninit-below-window).
pub fn xav_uninit_read_p(rslots: Val, lo: Val, w: Val) -> Val {
    let s = xav_align_down_8(lo);
    if (s >= al_wrap((lo + w))) {
        None
    } else if ((s <= -40) && al_eq(rslots.get(s), sym("uninit"))) {
        true
    } else {
        xav_uninit_read_p(rslots, al_wrap((s + 8)), al_wrap((w - al_wrap((al_wrap((s + 8)) - lo)))))
    }
}

/// Running GC slot counts: bits 16.. of the frame flags word hold HI, the largest count any path into this point may
/// have in [rbp-8], while nslots holds the smallest (xav-state-merge keeps both).
pub fn xav_hi(flags: Val) -> Val {
    (flags >> 16)
}

/// Replace HI in a frame flags word.
pub fn xav_hi_set(flags: Val, h: Val) -> Val {
    ((flags & 65535) | al_wrap((h << 16)))
}

/// GC-root window check at a GC call: a raw or nursery-pointer tagged slot below HI (scanned on some path), or an
/// 'uninit slot below LO (scanned on every path), holds a value the GC must not see.
pub fn xav_rslots_bad_loop(ks: Val, rslots: Val, framed: Val, lo: Val, hi: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy({
        let v = rslots.get(head(ks));
        if al_eq(v, sym("nfx")) {
            None
        } else if al_eq(v, sym("uninit")) {
            xav_is_gc_slot_p(framed, lo, head(ks))
        } else {
            xav_is_gc_slot_p(framed, hi, head(ks))
        }
    }) {
        true
    } else {
        xav_rslots_bad_loop(tail(ks), rslots, framed, lo, hi)
    }
}

/// True when a GC call would scan a bad slot (see xav-rslots-bad-loop); HI below LO counts as LO.
pub fn xav_rslots_bad_p(rslots: Val, framed: Val, lo: Val, hi: Val) -> Val {
    let h = (if (hi > lo) { hi } else { lo });
    if ((!al_truthy(framed)) || (h <= 3) || (rslots.len() == 0)) {
        None
    } else {
        xav_rslots_bad_loop(map_keys(rslots), rslots, framed, lo, h)
    }
}

/// Running GC slot count store (142 rbp -8 c) emitted by xa-gcd-run: only inside a counted frame after its prologue,
/// never below the saved callee roots, within the reserved frame, and every slot it brings into the GC window must
/// already hold a GC-safe value (written or nil-filled since it was last left unscanned).
pub fn xav_count_store(ins: Val, st: Val, fn_name: Val, idx: Val) -> Val {
    let c = nth(3, ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let framed = xav_flag_p(flags, 1);
    if (!(al_truthy(framed) && al_truthy(xav_flag_p(flags, 2)) && (nslots >= 3))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count store outside a counted frame body"))
    } else if (c < 3) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " below the saved callee roots"))
    } else if (c > 50) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " above the running-count limit 50"))
    } else if (rsp > al_wrap((-8 * al_wrap((c + 2))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " exceeds allocated stack rsp_delta=", rsp.to_string()))
    } else if al_truthy(xav_rslots_has_gc_p(nth(6, st), framed, c)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " covers a raw/uninit slot"))
    } else {
        (true, xav_mk_st(rsp, c, xav_hi_set(flags, c), nth(3, st), nth(4, st), nth(5, st), nth(6, st), nth(7, st), nth(8, st), nth(9, st)), None)
    }
}

/// Classify memory access via [base+disp] or SIB, returning (values mkind base disp width):
///   mkind: 0=none, 1=int-load, 2=flt-load, 3=int-store8 (mov-mr), 4=partial/atomic-store,
///          5=flt/simd-store, 6=sib-load, 7=sib-store
pub fn xav_mem_access_info(ins: Val) -> Val {
    let op = head(ins);
    match op {
        2 => {
            (1, nth(2, ins), nth(3, ins), 8)
        }
        135 => {
            (1, nth(2, ins), nth(3, ins), 4)
        }
        136 => {
            (4, nth(1, ins), nth(2, ins), 4)
        }
        38 => {
            (1, nth(2, ins), nth(3, ins), 1)
        }
        81 => {
            (2, nth(2, ins), nth(3, ins), 16)
        }
        95 => {
            (2, nth(2, ins), nth(3, ins), 8)
        }
        97 => {
            (2, nth(2, ins), nth(3, ins), 16)
        }
        106 => {
            (2, nth(2, ins), nth(3, ins), 32)
        }
        111 => {
            (2, nth(2, ins), nth(3, ins), 8)
        }
        114 => {
            (2, nth(2, ins), nth(3, ins), 4)
        }
        121 => {
            (2, nth(2, ins), nth(3, ins), 32)
        }
        134 => {
            (2, nth(2, ins), nth(3, ins), 16)
        }
        171 => {
            (2, nth(2, ins), nth(3, ins), 16)
        }
        126 => {
            (2, nth(2, ins), nth(3, ins), 4)
        }
        127 => {
            (2, nth(2, ins), nth(3, ins), 32)
        }
        3 => {
            (3, nth(1, ins), nth(2, ins), 8)
        }
        142 => {
            (3, nth(1, ins), nth(2, ins), 8)
        }
        39 => {
            (4, nth(1, ins), nth(2, ins), 1)
        }
        72 | 73 | 74 => {
            (4, nth(1, ins), nth(2, ins), 8)
        }
        96 => {
            (5, nth(1, ins), nth(2, ins), 8)
        }
        98 => {
            (5, nth(1, ins), nth(2, ins), 16)
        }
        151 => {
            (5, nth(1, ins), nth(2, ins), 16)
        }
        107 => {
            (5, nth(1, ins), nth(2, ins), 32)
        }
        115 => {
            (5, nth(1, ins), nth(2, ins), 4)
        }
        122 => {
            (5, nth(1, ins), nth(2, ins), 32)
        }
        128 => {
            (5, nth(1, ins), nth(2, ins), 32)
        }
        40 => {
            (6, nth(2, ins), 0, 1)
        }
        42 => {
            (6, nth(2, ins), 0, 4)
        }
        44 => {
            (6, nth(2, ins), 0, 8)
        }
        120 => {
            (6, nth(2, ins), 0, 4)
        }
        41 => {
            (7, nth(1, ins), 0, 1)
        }
        43 => {
            (7, nth(1, ins), 0, 4)
        }
        45 => {
            (7, nth(1, ins), 0, 8)
        }
        _ => {
            (0, 0, 0, 0)
        }
    }
}

/// Check callee-saved (rbp/rbx/r14/r15) / r12 / r13 write rules and update dirty flags + r12 tracking
/// Returns (values ok-p new-flags new-r12c new-r12b err-msg)
pub fn xav_check_reg_writes(ins: Val, wmask: Val, rsp: Val, framed: Val, rbp_saved: Val, flags: Val, r12c: Val, r12b: Val, fn_name: Val, idx: Val) -> Val {
    let op = head(ins);
    if (!((wmask & 8192) == 0)) {
        (None, flags, r12c, r12b, concat(fn_name, "@", idx.to_string(), ": forbidden write to nursery limit reg r13"))
    } else {
        let w12 = (!((wmask & 4096) == 0));
        let r12_ok = if (!al_truthy(w12)) {
            true
        } else {
            (
                ((op == 11) && ((nth(1, ins) == 12) && ((nth(2, ins) > 0) && ((nth(2, ins) & 7) == 0)))) ||
                (
                    (
                        (op == 14) &&
                        (
                            (nth(1, ins) == 12) &&
                            ((nth(2, ins) == 12) && ((nth(3, ins) > 0) && ((nth(3, ins) & 7) == 0)))
                        )
                    ) ||
                    ((op == 1) && ((nth(1, ins) == 12) && (!((r12b & xav_bit(nth(2, ins))) == 0))))
                )
            )
        };
        if (!al_truthy(r12_ok)) {
            (None, flags, r12c, r12b, concat(fn_name, "@", idx.to_string(), ": unauthorized write to nursery pointer r12"))
        } else {
            let w_rbp = (!((wmask & 32) == 0));
            let rbp_ok = if (!al_truthy(w_rbp)) {
                true
            } else {
                al_or(
                    if (op == 1) {
                        if (nth(1, ins) == 5) {
                            if (nth(2, ins) == 4) {
                                (if (!al_truthy(framed)) { (if (rsp == -8) { rbp_saved } else { None }) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    },
                    || if (op == 19) {
                        if (nth(1, ins) == 5) {
                            (if al_truthy(rbp_saved) { (rsp == -8) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                )
            };
            if (!al_truthy(rbp_ok)) {
                (None, flags, r12c, r12b, concat(fn_name, "@", idx.to_string(), ": unauthorized write to callee-saved frame pointer rbp"))
            } else {
                let w_cs = (wmask & 49160);
                if ((!al_truthy(framed)) && (!(w_cs == 0))) {
                    (None, flags, r12c, r12b, concat(fn_name, "@", idx.to_string(), ": unframed path clobbers callee-saved reg ", xav_reg_name(xav_first_bit_loop(w_cs, 0))))
                } else {
                    let is_rest_rbx = if (op == 2) {
                        if (nth(1, ins) == 3) {
                            if (nth(2, ins) == 5) {
                                (if (nth(3, ins) == -16) { xav_flag_p(flags, 8) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    let is_rest_r14 = if (op == 2) {
                        if (nth(1, ins) == 14) {
                            if (nth(2, ins) == 5) {
                                (if (nth(3, ins) == -24) { xav_flag_p(flags, 16) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    let is_rest_r15 = if (op == 2) {
                        if (nth(1, ins) == 15) {
                            if (nth(2, ins) == 5) {
                                (if (nth(3, ins) == -32) { xav_flag_p(flags, 32) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    let f1 = (if al_truthy(is_rest_rbx) { xav_flag_clr(flags, 64) } else { (if (!((wmask & 8) == 0)) { xav_flag_set(flags, 64) } else { flags }) });
                    let f2 = (if al_truthy(is_rest_r14) { xav_flag_clr(f1, 128) } else { (if (!((wmask & 16384) == 0)) { xav_flag_set(f1, 128) } else { f1 }) });
                    let f3 = (if al_truthy(is_rest_r15) { xav_flag_clr(f2, 256) } else { (if (!((wmask & 32768) == 0)) { xav_flag_set(f2, 256) } else { f2 }) });
                    let f4a = (if (((op == 4) && (nth(1, ins) == 10) && (nth(2, ins) == 1)) ||
                        ((op == 70) && (nth(1, ins) == 10) && (nth(2, ins) == 216))) { xav_flag_set(f3, 1024) } else { (if (!((wmask & 1024) == 0)) { xav_flag_clr(f3, 1024) } else { f3 }) });
                    let f4b = (if ((op == 1) &&
                        (nth(1, ins) == 10) &&
                        ((nth(2, ins) == 12) || ((nth(2, ins) == 0) && al_truthy(xav_flag_p(f4a, 4096))))) { xav_flag_set(f4a, 2048) } else { (if (!((wmask & 1024) == 0)) { xav_flag_clr(f4a, 2048) } else { f4a }) });
                    let f4 = (if (!((wmask & 1) == 0)) { xav_flag_clr(f4b, 4096) } else { f4b });
                    let notw = ((wmask ^ 65535) & 65535);
                    let c1 = if al_truthy(w12) {
                        4096
                    } else {
                        {
                            let c0 = ((r12c & notw) | 4096);
                            if ((op == 1) && (nth(2, ins) == 12)) {
                                (c0 | xav_bit(nth(1, ins)))
                            } else {
                                c0
                            }
                        }
                    };
                    let b1 = if al_truthy(w12) {
                        0
                    } else {
                        {
                            let b0 = (r12b & notw);
                            if ((op == 14) && (nth(2, ins) == 12) && (nth(3, ins) > 0) && ((nth(3, ins) & 7) == 0)) {
                                (b0 | xav_bit(nth(1, ins)))
                            } else if ((op == 11) &&
                                (nth(2, ins) > 0) &&
                                ((nth(2, ins) & 7) == 0) &&
                                ((!((r12c & xav_bit(nth(1, ins))) == 0)) || (!((r12b & xav_bit(nth(1, ins))) == 0)))) {
                                (b0 | xav_bit(nth(1, ins)))
                            } else {
                                b0
                            }
                        }
                    };
                    (true, f4, c1, b1, None)
                }
            }
        }
    }
}

/// Downgrade any 'alloc stack markers to plain raw (t) across GC-capable calls (GC may move nursery!)
pub fn xav_rslots_clear_alloc_loop(ks: XaiIntList, src: XaiRslotsMap, dst: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        dst
    } else {
        let k = head(ks);
        xav_rslots_clear_alloc_loop(tail(ks), src, (if al_eq(src.get(k), sym("alloc")) { map_put(dst, k, true) } else { dst }))
    }
}

/// Invalidate nursery-pointer 'alloc stack slot markers across GC-capable calls.
pub fn xav_rslots_clear_alloc(rslots: XaiRslotsMap) -> XaiRslotsMap {
    if (rslots.len() == 0) {
        rslots
    } else {
        xav_rslots_clear_alloc_loop(map_keys(rslots), rslots, rslots)
    }
}

/// Check whether rslots contains any raw/uninit tainted offset inside GC-root window [-8*(nslots+1), -40]
/// ('nfx marks known non-fixnum tagged values like nil/ptrs, which are valid GC roots!)
pub fn xav_rslots_has_gc_loop(ks: XaiIntList, rslots: XaiRslotsMap, framed: bool, nslots: i64) -> bool {
    if ks.is_none() {
        None
    } else if ((!(al_eq(rslots.get(head(ks)), sym("nfx")))) &&
        al_truthy(xav_is_gc_slot_p(framed, nslots, head(ks)))) {
        true
    } else {
        xav_rslots_has_gc_loop(tail(ks), rslots, framed, nslots)
    }
}

/// Return true if any tainted raw/uninit slot currently lies within the active GC-root window.
pub fn xav_rslots_has_gc_p(rslots: XaiRslotsMap, framed: bool, nslots: i64) -> bool {
    if ((!al_truthy(framed)) || (nslots <= 3) || (rslots.len() == 0)) {
        None
    } else {
        xav_rslots_has_gc_loop(map_keys(rslots), rslots, framed, nslots)
    }
}

/// Static .rodata object labels that may be tagged immediately after (15 dst lbl) via (11 dst tag).
/// Excludes all defined .text code labels (code-lbls) and xfn_* / xfn:* prefixes so raw code pointers cannot be laundered!
pub fn xav_static_data_tag_p(lbl: Val, tag: i64, code_lbls: XaiStrSet) -> bool {
    if ((!stringp(lbl)) ||
        ((!code_lbls.is_none()) && code_lbls.contains_key(xav_lbl_key(lbl))) ||
        al_truthy(xav_str_starts_with_p(lbl, "xfn_")) ||
        al_truthy(xav_str_starts_with_p(lbl, "xfn:")) ||
        al_truthy(xav_str_contains_p(lbl, "_xfn_")) ||
        al_truthy(xav_str_contains_p(lbl, "_xfn:"))) {
        None
    } else {
        match tag {
            2 => {
                al_or(
                    xav_str_starts_with_p(lbl, "xstr_"),
                    || al_or(
                        xav_str_starts_with_p(lbl, "xbx_db_"),
                        || al_or(xav_str_contains_p(lbl, "_xstr_"), || xav_str_contains_p(lbl, "_xbx_db_"))
                    )
                )
            }
            4 => {
                al_or(
                    xav_str_starts_with_p(lbl, "xclo_"),
                    || al_or(
                        xav_str_starts_with_p(lbl, "xclo:"),
                        || al_or(
                            xav_str_starts_with_p(lbl, "rt_clo_"),
                            || al_or(xav_str_contains_p(lbl, "_xclo_"), || xav_str_contains_p(lbl, "_xclo:"))
                        )
                    )
                )
            }
            5 => {
                al_or(
                    xav_str_starts_with_p(lbl, "xbx_df64_"),
                    || al_or(
                        xav_str_starts_with_p(lbl, "xbx_dtv_"),
                        || al_or(xav_str_contains_p(lbl, "_xbx_df64_"), || xav_str_contains_p(lbl, "_xbx_dtv_"))
                    )
                )
            }
            _ => {
                None
            }
        }
    }
}

/// Known non-fixnum mov-rrip data labels (symbols, empty string, bigints, quoted constants; not xg_* globals)
pub fn xav_rrip_nonfx_lbl_p(lbl: Val) -> Val {
    if stringp(lbl) {
        if (lbl == "rt_val_t") {
            true
        } else {
            if (lbl == "rt_val_empty_str") {
                true
            } else {
                al_or(
                    xav_str_starts_with_p(lbl, "xsym_"),
                    || al_or(
                        xav_str_starts_with_p(lbl, "xbig_"),
                        || al_or(
                            xav_str_starts_with_p(lbl, "xq_"),
                            || al_or(
                                xav_str_contains_p(lbl, "_xsym_"),
                                || al_or(xav_str_contains_p(lbl, "_xbig_"), || xav_str_contains_p(lbl, "_xq_"))
                            )
                        )
                    )
                )
            }
        }
    } else {
        None
    }
}

/// Runtime helpers known to return non-fixnum tagged pointers (never fixnums)
pub fn xav_rt_nonfx_ret_p(tgt: Val) -> Val {
    (
        stringp(tgt) &&
        (
            (tgt == "rt_b_cons") ||
            (
                (tgt == "rt_alloc_clo") ||
                (
                    (tgt == "rt_make_clo") ||
                    (
                        (tgt == "rt_b_vec") ||
                        (
                            (tgt == "rt_b_cat") ||
                            (
                                (tgt == "rt_b_str") ||
                                ((tgt == "rt_b_list") || ((tgt == "rt_b_map") || (tgt == "rt_b_f64_box")))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Update reg-vkind, raw-slots, and non-fixnum mask (nfx) for a non-call instruction.
/// raw (2) is STICKY through arithmetic/bitwise/shift/lea/mul ops so raw cannot be laundered to any (3)!
/// Non-fixnum tagged values (nil=7, heap/static pointers) are tracked in nfx so tag-forging ALU ops yield raw (2)!
pub fn xav_update_vkind(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_nfx: i64, rsp: i64, framed: bool, nslots: i64, vk: i64, rslots: XaiRslotsMap, r10_alloc: bool, nfx: i64, code_lbls: XaiStrSet) -> Val {
    let op = head(ins);
    let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
    match op {
        38 | 40 | 42 | 56 | 69 | 78 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 138 | 139 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
        }
        53 => {
            (xav_vk_set(vk, 0, 2), rslots, xav_nfx_clr(nfx, 0))
        }
        35 | 36 => {
            let dst = nth(1, ins);
            let cnt = nth(2, ins);
            let is_pow2_mod = (
                (op == 35) &&
                (
                    (!prev_ins.is_none()) &&
                    (
                        (head(prev_ins) == 34) &&
                        (
                            (nth(1, prev_ins) == dst) &&
                            (
                                (nth(2, prev_ins) == cnt) &&
                                ((xav_vk_get(prev_vk, dst) == 1) && (!(al_truthy(xav_nfx_p(prev_nfx, dst)))))
                            )
                        )
                    )
                )
            );
            if (cnt == 0) {
                (vk, rslots, nfx)
            } else if al_truthy(is_pow2_mod) {
                (xav_vk_set(vk, dst, 1), rslots, xav_nfx_clr(nfx, dst))
            } else {
                (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
            }
        }
        58 | 67 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
        }
        34 => {
            let dst = nth(1, ins);
            let cnt = (nth(2, ins) & 63);
            let cur = xav_vk_get(vk, dst);
            let k = (if (cnt == 0) { cur } else { (if (cnt >= 3) { 1 } else { (if ((cur == 2) || al_truthy(xav_nfx_p(nfx, dst))) { 2 } else { (if (cur == 1) { 1 } else { 3 }) }) }) });
            let nnfx = (if (cnt == 0) { nfx } else { xav_nfx_clr(nfx, dst) });
            (xav_vk_set(vk, dst, k), rslots, nnfx)
        }
        52 => {
            (xav_vk_set(vk, 2, 2), rslots, xav_nfx_clr(nfx, 2))
        }
        65 | 66 | 68 => {
            (xav_vk_set(xav_vk_set(vk, 0, 2), 2, 2), rslots, xav_nfx_clr(xav_nfx_clr(nfx, 0), 2))
        }
        77 => {
            let dst = nth(1, ins);
            let src = nth(2, ins);
            let imm = nth(3, ins);
            let sk = xav_vk_get(vk, src);
            let k = (if ((imm & 7) == 0) { 1 } else { (if ((sk == 2) || al_truthy(xav_nfx_p(nfx, src))) { 2 } else { (if (sk == 1) { 1 } else { 3 }) }) });
            (xav_vk_set(vk, dst, k), rslots, xav_nfx_clr(nfx, dst))
        }
        4 => {
            let dst = nth(1, ins);
            let imm = nth(2, ins);
            let is_nil = (imm == 7);
            let k = (if (al_truthy(is_nil) || (al_mod(imm, 8) == 0)) { 1 } else { 2 });
            (xav_vk_set(vk, dst, k), rslots, xav_nfx_put(nfx, dst, is_nil))
        }
        16 => {
            let dst = nth(1, ins);
            let lbl = nth(2, ins);
            (xav_vk_set(vk, dst, 1), rslots, xav_nfx_put(nfx, dst, xav_rrip_nonfx_lbl_p(lbl)))
        }
        15 => {
            let dst = nth(1, ins);
            (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
        }
        14 => {
            let dst = nth(1, ins);
            let base = nth(2, ins);
            let disp = nth(3, ins);
            let lo = (disp & 7);
            let bk = xav_vk_get(vk, base);
            let bnfx = xav_nfx_p(nfx, base);
            let is_static_tag = if (!prev_ins.is_none()) {
                if (head(prev_ins) == 15) {
                    if (nth(1, prev_ins) == base) {
                        xav_static_data_tag_p(nth(2, prev_ins), disp, code_lbls)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let is_ptr_tag = if al_truthy(is_static_tag) {
                is_static_tag
            } else {
                if ((base == 12) && (!(lo == 0))) {
                    true
                } else {
                    (if (base == 10) { (if (!(lo == 0)) { r10_alloc } else { None }) } else { None })
                }
            };
            let k = (if al_truthy(is_ptr_tag) { 1 } else { (if ((base == 12) && (lo == 0)) { 2 } else { (if (bk == 2) { 2 } else { (if (!(lo == 0)) { 2 } else { (if (al_truthy(bnfx) && (!(disp == 0))) { 2 } else { (if (bk == 1) { 1 } else { 3 }) }) }) }) }) });
            let dnfx = if al_truthy(is_ptr_tag) {
                is_ptr_tag
            } else {
                (if al_truthy(bnfx) { ((disp == 0) && (!(k == 2))) } else { None })
            };
            (xav_vk_set(vk, dst, k), rslots, xav_nfx_put(nfx, dst, dnfx))
        }
        1 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            (xav_vk_set(vk, d, xav_vk_get(vk, s)), rslots, xav_nfx_put(nfx, d, xav_nfx_p(nfx, s)))
        }
        2 => {
            let dst = nth(1, ins);
            let base = nth(2, ins);
            let off = nth(3, ins);
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                if (((roff & 7) == 0) && (roff <= -40)) {
                    let rtag = rslots.get(roff);
                    (xav_vk_set(vk, dst, (if al_eq(rtag, sym("nfx")) { 1 } else { (if al_eq(rtag, sym("uninit")) { 3 } else { (if (!rtag.is_none()) { 2 } else { (if al_truthy(xav_is_gc_slot_p(framed, nslots, roff)) { 1 } else { 3 }) }) }) })), rslots, xav_nfx_put(nfx, dst, al_eq(rtag, sym("nfx"))))
                } else {
                    (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
                }
            } else {
                (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
            }
        }
        3 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let src = nth(3, ins);
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                if (((roff & 7) == 0) && (roff <= -40)) {
                    let sk = xav_vk_get(vk, src);
                    if ((sk == 2) || (sk == 0)) {
                        (vk, map_put(rslots, roff, true), nfx)
                    } else if al_truthy(xav_nfx_p(nfx, src)) {
                        (vk, map_put(rslots, roff, sym("nfx")), nfx)
                    } else {
                        (vk, (if rslots.contains_key(roff) { map_del(rslots, roff) } else { rslots }), nfx)
                    }
                } else {
                    (vk, xav_taint_store_range(roff, al_wrap((roff + 8)), gc_lo, rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        142 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let imm = nth(3, ins);
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                if (((roff & 7) == 0) && (roff <= -40)) {
                    (vk, (if (imm == 7) { map_put(rslots, roff, sym("nfx")) } else { (if ((imm & 7) == 0) { (if rslots.contains_key(roff) { map_del(rslots, roff) } else { rslots }) } else { map_put(rslots, roff, true) }) }), nfx)
                } else {
                    (vk, xav_taint_store_range(roff, al_wrap((roff + 8)), gc_lo, rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        39 | 136 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let width = (if (op == 136) { 4 } else { 1 });
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                (vk, xav_taint_store_range(roff, al_wrap((roff + width)), gc_lo, rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        72 | 73 | 74 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let d = (if (op == 74) { 0 } else { nth(3, ins) });
            let nrslots = if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                {
                    let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                    xav_taint_store_range(roff, al_wrap((roff + 8)), gc_lo, rslots)
                }
            } else {
                rslots
            };
            (xav_vk_set(vk, d, 3), nrslots, xav_nfx_clr(nfx, d))
        }
        96 | 98 | 107 | 115 | 122 | 128 | 151 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let width = {
                match op {
                    115 => {
                        4
                    }
                    96 => {
                        8
                    }
                    98 | 151 => {
                        16
                    }
                    _ => {
                        32
                    }
                }
            };
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                (vk, xav_taint_store_range(roff, al_wrap((roff + width)), gc_lo, rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        11 | 12 | 32 | 33 => {
            let dst = nth(1, ins);
            let imm = nth(2, ins);
            let cur = xav_vk_get(vk, dst);
            let dnfx = xav_nfx_p(nfx, dst);
            let is_static_tag = if (op == 11) {
                if (!prev_ins.is_none()) {
                    if (head(prev_ins) == 15) {
                        if (nth(1, prev_ins) == dst) {
                            xav_static_data_tag_p(nth(2, prev_ins), imm, code_lbls)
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
            let is_alloc_tag = if (op == 11) {
                if (dst == 10) {
                    (if al_truthy(r10_alloc) { ((imm >= 1) && (imm <= 6)) } else { None })
                } else {
                    None
                }
            } else {
                None
            };
            let k = (if (al_truthy(is_static_tag) || al_truthy(is_alloc_tag)) { 1 } else { (if (cur == 2) { 2 } else { (if (!((imm & 7) == 0)) { 2 } else { (if (al_truthy(dnfx) && (!(imm == 0))) { 2 } else { cur }) }) }) });
            let nnfx = (if (al_truthy(is_static_tag) || al_truthy(is_alloc_tag)) { xav_nfx_set(nfx, dst) } else { (if (al_truthy(dnfx) && (imm == 0) && (!(k == 2))) { nfx } else { xav_nfx_clr(nfx, dst) }) });
            (xav_vk_set(vk, dst, k), rslots, nnfx)
        }
        31 => {
            let dst = nth(1, ins);
            let imm = nth(2, ins);
            let k = (if ((imm & 7) == 0) { 1 } else { 2 });
            (xav_vk_set(vk, dst, k), rslots, xav_nfx_clr(nfx, dst))
        }
        24 | 27 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if (d == s) {
                (xav_vk_set(vk, d, 1), rslots, xav_nfx_clr(nfx, d))
            } else {
                let dk = xav_vk_get(vk, d);
                let sk = xav_vk_get(vk, s);
                (xav_vk_set(vk, d, (if ((dk == 2) || (sk == 2) || al_truthy(xav_nfx_p(nfx, d)) || al_truthy(xav_nfx_p(nfx, s))) { 2 } else { (if ((dk == 1) && (sk == 1)) { 1 } else { 3 }) })), rslots, xav_nfx_clr(nfx, d))
            }
        }
        163 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, (if (d == nth(2, ins)) { 1 } else { 2 })), rslots, xav_nfx_clr(nfx, d))
        }
        23 | 25 | 26 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            let dk = xav_vk_get(vk, d);
            let sk = xav_vk_get(vk, s);
            (xav_vk_set(vk, d, (if ((dk == 2) || (sk == 2) || al_truthy(xav_nfx_p(nfx, d)) || al_truthy(xav_nfx_p(nfx, s))) { 2 } else { (if ((dk == 1) && (sk == 1)) { 1 } else { 3 }) })), rslots, xav_nfx_clr(nfx, d))
        }
        29 | 30 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
        }
        37 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            let dk = xav_vk_get(vk, d);
            let sk = xav_vk_get(vk, s);
            let is_fx_mul = if (!prev_ins.is_none()) {
                if (head(prev_ins) == 36) {
                    if (nth(2, prev_ins) == 3) {
                        al_or(
                            if (nth(1, prev_ins) == d) {
                                {
                                    let pk = xav_vk_get(prev_vk, d);
                                    (
                                        ((pk == 1) || (pk == 3)) &&
                                        (
                                            (!(al_truthy(xav_nfx_p(prev_nfx, d)))) &&
                                            (((sk == 1) || (sk == 3)) && (!(al_truthy(xav_nfx_p(nfx, s)))))
                                        )
                                    )
                                }
                            } else {
                                None
                            },
                            || if (nth(1, prev_ins) == s) {
                                {
                                    let pk = xav_vk_get(prev_vk, s);
                                    (
                                        ((pk == 1) || (pk == 3)) &&
                                        (
                                            (!(al_truthy(xav_nfx_p(prev_nfx, s)))) &&
                                            (((dk == 1) || (dk == 3)) && (!(al_truthy(xav_nfx_p(nfx, d)))))
                                        )
                                    )
                                }
                            } else {
                                None
                            }
                        )
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            (xav_vk_set(vk, d, (if al_truthy(is_fx_mul) { 1 } else { (if ((dk == 2) || (sk == 2) || al_truthy(xav_nfx_p(nfx, d)) || al_truthy(xav_nfx_p(nfx, s))) { 2 } else { (if ((dk == 1) && (sk == 1)) { 1 } else { 3 }) }) })), rslots, xav_nfx_clr(nfx, d))
        }
        57 | 61 => {
            let d = nth(1, ins);
            let dk = xav_vk_get(vk, d);
            let k = (if ((dk == 2) || al_truthy(xav_nfx_p(nfx, d))) { 2 } else { (if (dk == 1) { 1 } else { 3 }) });
            (xav_vk_set(vk, d, k), rslots, xav_nfx_clr(nfx, d))
        }
        62 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
        }
        44 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 3), rslots, xav_nfx_clr(nfx, d))
        }
        19 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 3), rslots, xav_nfx_clr(nfx, d))
        }
        70 => {
            let dst = nth(1, ins);
            let off = nth(2, ins);
            (xav_vk_set(vk, dst, (if ((off >= 232) && (off <= 256)) { 1 } else { 3 })), rslots, xav_nfx_clr(nfx, dst))
        }
        76 => {
            let d = nth(2, ins);
            let s = nth(3, ins);
            (xav_vk_set(vk, d, xav_vk_join1(xav_vk_get(vk, d), xav_vk_get(vk, s))), rslots, xav_nfx_put(nfx, d, al_or(xav_nfx_p(nfx, d), || xav_nfx_p(nfx, s))))
        }
        63 | 64 => {
            let r = nth(1, ins);
            let k = if ((xav_vk_get(vk, 0) == 2) ||
                    (xav_vk_get(vk, r) == 2) ||
                    al_truthy(xav_nfx_p(nfx, 0)) ||
                    al_truthy(xav_nfx_p(nfx, r))) {
                2
            } else {
                3
            };
            (xav_vk_set(xav_vk_set(vk, 0, k), 2, k), rslots, xav_nfx_clr(xav_nfx_clr(nfx, 0), 2))
        }
        104 => {
            (xav_vk_set(xav_vk_set(vk, 0, 3), 2, 3), rslots, xav_nfx_clr(xav_nfx_clr(nfx, 0), 2))
        }
        103 => {
            (xav_vk_set(xav_vk_set(xav_vk_set(xav_vk_set(vk, 0, 3), 1, 3), 2, 3), 3, 3), rslots, (nfx & 65520))
        }
        _ => {
            (vk, rslots, nfx)
        }
    }
}

/// Detect mv-let guarded cmovge: r10-mv-cnt set AND exact (10 10 K) immediately before (76 "ge" dst src)
pub fn xav_is_mv_guarded_cmov_p(prev_ins: Val, ins: Vec<Val>, flags: i64) -> bool {
    if al_truthy(xav_flag_p(flags, 1024)) {
        if (!prev_ins.is_none()) {
            if (head(prev_ins) == 10) {
                if (nth(1, prev_ins) == 10) {
                    if (head(ins) == 76) {
                        if (nth(1, ins) == "ge") {
                            {
                                let k = nth(2, prev_ins);
                                let src = nth(3, ins);
                                (((k == 2) && (src == 2)) || (((k == 3) && (src == 1)) || ((k == 4) && (src == 8))))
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
}

/// Step a single instruction on abstract state st.
/// Returns (values ok-p next-st err-msg)
pub fn xav_step_inst(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, fn_mv_min: XaiStrIntMap, code_lbls: XaiStrSet) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let r12c = nth(3, st);
    let r12b = nth(4, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let gcl = nth(7, st);
    let xcl = nth(8, st);
    let nfx = nth(9, st);
    let framed = xav_flag_p(flags, 1);
    let pro_done = xav_flag_p(flags, 2);
    let rbp_saved = xav_flag_p(flags, 4);
    let strict_noalloc = nth(0, rt_tbls);
    let (rmask, wmask, xrmask, xwmask) = xav_inst_rw_masks(ins);
    let eff_rmask = if al_truthy(xav_is_mv_guarded_cmov_p(prev_ins, ins, flags)) {
        xav_bit(nth(2, ins))
    } else {
        rmask
    };
    let bad_gpr = (gcl & eff_rmask);
    let bad_xmm = (xcl & xrmask);
    if (!(bad_gpr == 0)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": read of caller-saved GPR ", xav_reg_name(xav_first_bit_loop(bad_gpr, 0)), " clobbered by prior call"))
    } else if (!(bad_xmm == 0)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": read of caller-saved xmm", (xav_first_bit_loop(bad_xmm, 0)).to_string(), " clobbered by prior call"))
    } else if ((op == 142) && al_eq(nth(1, ins), 5) && al_eq(nth(2, ins), -8)) {
        xav_count_store(ins, st, fn_name, idx)
    } else {
        let (mkind, base, disp, width) = xav_mem_access_info(ins);
        let is_wr = ((mkind == 3) || ((mkind == 4) || (mkind == 5)));
        let is_flt = (mkind == 5);
        let is_sib_wr = (mkind == 7);
        let is_bd = ((mkind >= 1) && (mkind <= 5));
        let rbp_off = (if (base == 5) { disp } else { al_wrap((al_wrap((rsp + 8)) + disp)) });
        let rbp_end = al_wrap((rbp_off + width));
        let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
        let nhi = (if (xav_hi(flags) > nslots) { xav_hi(flags) } else { nslots });
        let gc_hi = al_wrap((-8 * al_wrap((nhi + 1))));
        if (al_truthy(is_sib_wr) && ((base == 5) || (base == 4))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden SIB store with stack/frame pointer base ", xav_reg_name(base)))
        } else if (al_truthy(is_bd) && (!al_truthy(framed)) && (base == 4) && (disp < 0)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": unframed stack access [rsp+", disp.to_string(), "] below rsp"))
        } else if (al_truthy(is_bd) &&
            (!al_truthy(framed)) &&
            al_truthy(is_wr) &&
            (base == 4) &&
            al_truthy(if al_truthy(rbp_saved) {
                (al_wrap((al_wrap((rsp + disp)) + width)) > -8)
            } else {
                (al_wrap((al_wrap((rsp + disp)) + width)) > 0)
            })) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": unframed write [rsp+", disp.to_string(), "] overlaps saved rbp or caller return address/frame"))
        } else if (al_truthy(is_bd) && (!al_truthy(framed)) && al_truthy(is_wr) && (base == 5)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": unframed write through caller frame pointer [rbp+", disp.to_string(), "]"))
        } else if (al_truthy(is_bd) &&
            al_truthy(framed) &&
            ((base == 5) || (base == 4)) &&
            (rbp_off < al_wrap((rsp + 8)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": frame/stack access [", xav_reg_name(base), "+", disp.to_string(), "] (rbp", rbp_off.to_string(), ") below current rsp (min ", (al_wrap((rsp + 8))).to_string(), ")"))
        } else if (al_truthy(is_bd) &&
            al_truthy(framed) &&
            al_truthy(is_wr) &&
            ((base == 5) || (base == 4)) &&
            (rbp_end > -32)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": write [", xav_reg_name(base), "+", disp.to_string(), "] (width=", width.to_string(), ", rbp", rbp_off.to_string(), "..", rbp_end.to_string(), ") overlaps protected frame slot [rbp-32..+inf)"))
        } else if (al_truthy(is_bd) &&
            al_truthy(framed) &&
            al_truthy(is_flt) &&
            ((base == 5) || (base == 4)) &&
            (nhi > 3) &&
            (rbp_off < -32) &&
            (rbp_end > gc_hi)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": unboxed float/SIMD write [", xav_reg_name(base), "+", disp.to_string(), "] (width=", width.to_string(), ") overlaps GC-root slots"))
        } else if (al_truthy(framed) &&
            (op == 14) &&
            (nth(2, ins) == 5) &&
            (nth(3, ins) <= -40) &&
            (nth(3, ins) < gc_lo)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": address of frame slot [rbp", (nth(3, ins)).to_string(), "] escapes outside the counted GC window (nslots=", nslots.to_string(), ")"))
        } else if (al_truthy(framed) &&
            ((mkind == 1) || (mkind == 2)) &&
            ((base == 5) || (base == 4)) &&
            al_truthy(xav_uninit_read_p(rslots, rbp_off, width))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": read [", xav_reg_name(base), "+", disp.to_string(), "] of a frame slot never written or left unscanned across a GC call"))
        } else {
            let (w_ok, fl_w, r12c_w, r12b_w, w_err) = xav_check_reg_writes(ins, wmask, rsp, framed, rbp_saved, flags, r12c, r12b, fn_name, idx);
            if w_ok.is_none() {
                (None, st, w_err)
            } else {
                let gcl1 = (gcl & ((wmask ^ 65535) & 65535));
                let xcl1 = (xcl & ((xwmask ^ 65535) & 65535));
                if (op == 18) {
                    let r = nth(1, ins);
                    let nrsp = al_wrap((rsp - 8));
                    let poff = al_wrap((nrsp + 8));
                    if ((r == 5) && (al_truthy(framed) || (!(rsp == 0)) || al_truthy(rbp_saved))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical push rbp (must occur unframed at rsp_delta=0)"))
                    } else if (al_truthy(framed) && (!al_truthy(pro_done)) && (rsp == -8)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": framed prologue must initialize [rbp-8] nslots via push-i"))
                    } else if (al_truthy(framed) &&
                        (!al_truthy(pro_done)) &&
                        (!(((r == 3) && (rsp == -16)) ||
                            ((r == 14) && (rsp == -24) && al_truthy(xav_flag_p(fl_w, 8))) ||
                            ((r == 15) && (rsp == -32) && al_truthy(xav_flag_p(fl_w, 8)) && al_truthy(xav_flag_p(fl_w, 16)))))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical push inside incomplete framed prologue (rsp_delta=", rsp.to_string(), ")"))
                    } else if (al_truthy(framed) && al_truthy(pro_done) && (poff > -40)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": push overwrites protected frame slot [rbp-32..+inf) (poff=", poff.to_string(), ")"))
                    } else {
                        let nfl = (if ((r == 5) && (!al_truthy(framed)) && (rsp == 0) && (!al_truthy(rbp_saved))) { xav_flag_set(fl_w, 4) } else { (if (al_truthy(framed) && (!al_truthy(pro_done)) && (r == 3) && (rsp == -16)) { xav_flag_set(fl_w, 8) } else { (if (al_truthy(framed) &&
                            (!al_truthy(pro_done)) &&
                            (r == 14) &&
                            (rsp == -24) &&
                            al_truthy(xav_flag_p(fl_w, 8))) { xav_flag_set(fl_w, 16) } else { (if (al_truthy(framed) &&
                            (!al_truthy(pro_done)) &&
                            (r == 15) &&
                            (rsp == -32) &&
                            al_truthy(xav_flag_p(fl_w, 8)) &&
                            al_truthy(xav_flag_p(fl_w, 16))) { xav_flag_set(xav_flag_set(fl_w, 32), 2) } else { fl_w }) }) }) });
                        let nrslots = if (al_truthy(framed) && (poff <= -40)) {
                            {
                                let rk = xav_vk_get(vk, r);
                                if ((r == 10) && al_truthy(xav_flag_p(fl_w, 2048))) {
                                    map_put(rslots, poff, sym("alloc"))
                                } else if ((rk == 2) || (rk == 0)) {
                                    map_put(rslots, poff, true)
                                } else if al_truthy(xav_nfx_p(nfx, r)) {
                                    map_put(rslots, poff, sym("nfx"))
                                } else {
                                    if rslots.contains_key(poff) {
                                        map_del(rslots, poff)
                                    } else {
                                        rslots
                                    }
                                }
                            }
                        } else {
                            rslots
                        };
                        (true, xav_mk_st(nrsp, nslots, nfl, r12c_w, r12b_w, vk, nrslots, gcl1, xcl1, nfx), None)
                    }
                } else if (op == 20) {
                    let imm = nth(1, ins);
                    let nrsp = al_wrap((rsp - 8));
                    let poff = al_wrap((nrsp + 8));
                    if (al_truthy(framed) && (!al_truthy(pro_done)) && (rsp == -8)) {
                        if (imm < 0) {
                            (None, st, concat(fn_name, "@", idx.to_string(), ": negative prologue nslots ", imm.to_string()))
                        } else {
                            let nfl = (if (imm == 0) { xav_flag_set(fl_w, 512) } else { fl_w });
                            (true, xav_mk_st(nrsp, imm, xav_hi_set(nfl, imm), r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                        }
                    } else if (al_truthy(framed) && (!al_truthy(pro_done))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical push-i inside incomplete framed prologue (rsp_delta=", rsp.to_string(), ")"))
                    } else if (al_truthy(framed) && al_truthy(pro_done) && (poff > -40)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": push-i overwrites protected frame slot [rbp-32..+inf) (poff=", poff.to_string(), ")"))
                    } else {
                        let nrslots = if (al_truthy(framed) && (poff <= -40)) {
                            (if (imm == 7) { map_put(rslots, poff, sym("nfx")) } else { (if (al_mod(imm, 8) == 0) { (if rslots.contains_key(poff) { map_del(rslots, poff) } else { rslots }) } else { map_put(rslots, poff, true) }) })
                        } else {
                            rslots
                        };
                        (true, xav_mk_st(nrsp, nslots, fl_w, r12c_w, r12b_w, vk, nrslots, gcl1, xcl1, nfx), None)
                    }
                } else if (op == 19) {
                    let r = nth(1, ins);
                    let nrsp = al_wrap((rsp + 8));
                    if (r == 4) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden pop into rsp"))
                    } else if (nrsp > 0) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": pop underflow (rsp_delta > 0)"))
                    } else if ((r == 5) && ((!al_truthy(rbp_saved)) || (!(rsp == -8)))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical pop rbp"))
                    } else if (al_truthy(framed) && (nrsp > -40)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": pop rises into protected frame [rbp-32..+inf)"))
                    } else if (al_truthy(rbp_saved) && (!(r == 5)) && (nrsp > -8)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": pop rises above saved rbp slot"))
                    } else {
                        let poff = al_wrap((rsp + 8));
                        let rtag = (if (al_truthy(framed) && (poff <= -40)) { rslots.get(poff) } else { None });
                        let nfl0 = (if (r == 5) { xav_flag_clr(fl_w, 63) } else { fl_w });
                        let nfl = (if ((r == 10) && al_eq(rtag, sym("alloc"))) { xav_flag_set(nfl0, 2048) } else { nfl0 });
                        let pop_vk = (if al_eq(rtag, sym("nfx")) { 1 } else { (if al_eq(rtag, sym("uninit")) { 3 } else { (if (!rtag.is_none()) { 2 } else { 3 }) }) });
                        let nnfx = xav_nfx_put(nfx, r, al_eq(rtag, sym("nfx")));
                        let nrslots = (if (al_truthy(framed) && rslots.contains_key(poff)) { map_del(rslots, poff) } else { rslots });
                        let nvk = xav_vk_set(vk, r, pop_vk);
                        (true, xav_mk_st(nrsp, nslots, nfl, r12c_w, r12b_w, nvk, nrslots, gcl1, xcl1, nnfx), None)
                    }
                } else if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) {
                    (true, xav_mk_st(rsp, nslots, xav_flag_set(fl_w, 1), r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                } else if ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) {
                    if (!(al_truthy(framed) && al_truthy(rbp_saved))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": illegal mov rsp, rbp (requires framed & rbp-saved)"))
                    } else {
                        let nfl = xav_flag_clr(fl_w, 59);
                        (true, xav_mk_st(-8, nslots, nfl, r12c_w, r12b_w, vk, HashMap::new(), gcl1, xcl1, nfx), None)
                    }
                } else if ((op == 12) && (nth(1, ins) == 4)) {
                    let k = nth(2, ins);
                    if (al_truthy(framed) && (!al_truthy(pro_done))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": sub rsp inside incomplete framed prologue (rsp_delta=", rsp.to_string(), ")"))
                    } else if ((k < 0) || (!((k & 7) == 0))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": invalid sub rsp, ", k.to_string()))
                    } else {
                        let nrsp = al_wrap((rsp - k));
                        let nrslots0 = if (al_truthy(framed) && (nslots > 3)) {
                            xav_taint_gc_range(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), gc_lo, rslots)
                        } else {
                            rslots
                        };
                        let nrslots = if al_truthy(framed) {
                            xav_uninit_below_window(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), nslots, nrslots0, None)
                        } else {
                            nrslots0
                        };
                        (true, xav_mk_st(nrsp, nslots, fl_w, r12c_w, r12b_w, vk, nrslots, gcl1, xcl1, nfx), None)
                    }
                } else if ((op == 11) && (nth(1, ins) == 4)) {
                    let k = nth(2, ins);
                    let nrsp = al_wrap((rsp + k));
                    if ((k < 0) ||
                        (!((k & 7) == 0)) ||
                        (nrsp > 0) ||
                        (al_truthy(framed) && (nrsp > -40)) ||
                        (al_truthy(rbp_saved) && (nrsp > -8))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": invalid add rsp, ", k.to_string()))
                    } else {
                        (true, xav_mk_st(nrsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                    }
                } else if ((op == 9) || (op == 59)) {
                    let tgt = (if (op == 9) { nth(1, ins) } else { None });
                    if ((rsp > 0) || (!((rsp & 7) == 0))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": unaligned/positive rsp_delta=", rsp.to_string(), " at call"))
                    } else if ((!tgt.is_none()) && al_truthy(xav_trap_label_p(tgt))) {
                        (true, st, None)
                    } else if ((al_truthy(framed) || al_truthy(rbp_saved)) && (!al_truthy(pro_done))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": call inside incomplete/torn-down frame prologue"))
                    } else {
                        let is_f64abi_tgt = (if (!tgt.is_none()) { xav_str_ends_with_p(tgt, "$f64") } else { None });
                        let is_gc_call = ((!al_truthy(is_f64abi_tgt)) && (tgt.is_none() || (!strict_noalloc.contains_key(tgt))));
                        if (al_truthy(is_gc_call) && (!al_truthy(framed))) {
                            (None, st, concat(fn_name, "@", idx.to_string(), ": GC-capable call ", (if tgt.is_none() { "<indirect>" } else { tgt }), " inside unframed function"))
                        } else if (al_truthy(is_gc_call) &&
                            al_truthy(framed) &&
                            (nslots > 0) &&
                            ((nslots < 3) || (rsp > al_wrap((-8 * al_wrap((nslots + 2))))))) {
                            (None, st, concat(fn_name, "@", idx.to_string(), ": frame nslots=", nslots.to_string(), " exceeds allocated stack rsp_delta=", rsp.to_string(), " at GC call ", (if tgt.is_none() { "<indirect>" } else { tgt })))
                        } else if (al_truthy(is_gc_call) &&
                            al_truthy(framed) &&
                            (nslots > 0) &&
                            al_truthy(xav_rslots_bad_p(rslots, framed, nslots, nhi))) {
                            (None, st, concat(fn_name, "@", idx.to_string(), ": raw/uninit value live in GC-root slot at GC call ", (if tgt.is_none() { "<indirect>" } else { tgt })))
                        } else if (al_truthy(is_gc_call) &&
                            al_truthy(framed) &&
                            (nslots > 0) &&
                            ((xav_vk_get(vk, 3) == 2) || (xav_vk_get(vk, 14) == 2) || (xav_vk_get(vk, 15) == 2))) {
                            (None, st, concat(fn_name, "@", idx.to_string(), ": raw unboxed value live in callee-saved GC root at GC call ", (if tgt.is_none() { "<indirect>" } else { tgt })))
                        } else {
                            let (gset, gclr, xset, xclr) = xav_call_clobber_masks(tgt, rt_tbls, fn_mv_min);
                            let ngcl = ((gcl1 | gset) & ((gclr ^ 65535) & 65535));
                            let nxcl = ((xcl1 | xset) & ((xclr ^ 65535) & 65535));
                            let nfl0 = xav_flag_clr(fl_w, 7168);
                            let nfl = (if (tgt == "rt_alloc") { xav_flag_set(nfl0, 4096) } else { nfl0 });
                            let ret_vk = if (al_truthy(is_f64abi_tgt) || al_truthy(xav_rt_i64_unbox_p(tgt)) || (tgt == "rt_alloc")) {
                                2
                            } else {
                                1
                            };
                            let vk1 = xav_vk_set(vk, 0, ret_vk);
                            let is_user_call = (
                                (!al_truthy(is_f64abi_tgt)) &&
                                (
                                    tgt.is_none() ||
                                    (
                                        (tgt == "rt_call_clo") ||
                                        ((tgt == "rt_b_apply") || (!(al_truthy(xav_str_starts_with_p(tgt, "rt_")))))
                                    )
                                )
                            );
                            let vk2 = if al_truthy(is_user_call) {
                                xav_vk_set(xav_vk_set(xav_vk_set(vk1, 2, 1), 1, 1), 8, 1)
                            } else {
                                vk1
                            };
                            let nr12c = (if al_truthy(is_gc_call) { 4096 } else { ((r12c_w & 53256) | 4096) });
                            let nr12b = (if al_truthy(is_gc_call) { 0 } else { (r12b_w & 53256) });
                            let nrslots0 = (if al_truthy(is_gc_call) { xav_rslots_clear_alloc(rslots) } else { rslots });
                            let nrslots = if (al_truthy(is_gc_call) && al_truthy(framed) && (nslots >= 3)) {
                                xav_uninit_below_window(al_wrap((rsp + 8)), -32, nslots, nrslots0, true)
                            } else {
                                nrslots0
                            };
                            let nnfx0 = (nfx & ((gset ^ 65535) & 65535));
                            let nnfx = xav_nfx_put(nnfx0, 0, xav_rt_nonfx_ret_p(tgt));
                            (true, xav_mk_st(rsp, nslots, nfl, nr12c, nr12b, vk2, nrslots, ngcl, nxcl, nnfx), None)
                        }
                    }
                } else if (op == 21) {
                    if (!(rsp == 0)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": ret with non-zero rsp_delta=", rsp.to_string()))
                    } else if al_truthy(xav_flag_p(fl_w, 4)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": ret with saved rbp not popped"))
                    } else if (!((fl_w & 448) == 0)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": ret with dirty callee-saved reg not restored"))
                    } else if (al_truthy(xav_str_ends_with_p(fn_name, "$f64")) && (!((xcl1 & 1) == 0))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": ret from $f64 with clobbered xmm0"))
                    } else if ((!(al_truthy(xav_str_ends_with_p(fn_name, "$f64")))) && (!((gcl1 & 1) == 0))) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": ret with clobbered rax"))
                    } else {
                        (true, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                    }
                } else if ((op == 7) || (op == 8)) {
                    let tgt = nth(1, ins);
                    if (l2b.contains_key(xav_lbl_key(tgt)) || al_truthy(xav_trap_label_p(tgt))) {
                        (true, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                    } else if (!(rsp == 0)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": tail jmp to ", tgt.to_string(), " with non-zero rsp_delta=", rsp.to_string()))
                    } else if al_truthy(xav_flag_p(fl_w, 4)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": tail jmp to ", tgt.to_string(), " with saved rbp not popped"))
                    } else if (!((fl_w & 448) == 0)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": tail jmp to ", tgt.to_string(), " with dirty callee-saved reg not restored"))
                    } else {
                        (true, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                    }
                } else if (op == 60) {
                    if al_truthy(is_jtbl_last) {
                        (true, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                    } else if (!(rsp == 0)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": indirect tail jmp-r with non-zero rsp_delta=", rsp.to_string()))
                    } else if al_truthy(xav_flag_p(fl_w, 4)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": indirect tail jmp-r with saved rbp not popped"))
                    } else if (!((fl_w & 448) == 0)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": indirect tail jmp-r with dirty callee-saved reg not restored"))
                    } else {
                        (true, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1, nfx), None)
                    }
                } else {
                    if (!((wmask & 16) == 0)) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to stack pointer rsp"))
                    } else {
                        let (nvk, nrslots, nnfx) = xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nhi, vk, rslots, xav_flag_p(fl_w, 2048), nfx, code_lbls);
                        (true, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, nvk, nrslots, gcl1, xcl1, nnfx), None)
                    }
                }
            }
        }
    }
}

/// Execute all instructions in block b from start..end-1, collecting any catch-handler edges from lea-rip (15)
/// Returns (values ok-p out-st catch-edges err-msg)
pub fn xav_exec_block_loop(idx: i64, end: i64, imap: XaiInstVec, st: Vec<Val>, fn_name: String, is_jtbl: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, fn_mv_min: XaiStrIntMap, code_lbls: XaiStrSet, catch_edges: XaiEdgeList, prev_ins: Val, prev_vk: i64, prev_nfx: i64) -> Val {
    if (idx >= end) {
        (true, st, catch_edges, None)
    } else {
        let ins = al_at(imap, idx);
        let is_last = (idx == al_wrap((end - 1)));
        let cur_vk = nth(5, st);
        let cur_nfx = nth(9, st);
        let (ok, nst, err) = xav_step_inst(ins, prev_ins, prev_vk, prev_nfx, st, fn_name, idx, (if al_truthy(is_last) { is_jtbl } else { None }), l2b, rt_tbls, fn_mv_min, code_lbls);
        if ok.is_none() {
            (None, st, catch_edges, err)
        } else {
            let ce2 = if ((head(ins) == 15) && l2b.contains_key(xav_lbl_key(nth(2, ins)))) {
                {
                    let hblk = l2b.get(xav_lbl_key(nth(2, ins)));
                    let hst = xav_mk_st(nth(0, nst), nth(1, nst), xav_flag_clr(nth(2, nst), 1024), 4096, 0, xav_vk_set(nth(5, nst), 0, 1), nth(6, nst), 4038, 65535, (nth(9, nst) & 53256));
                    cons(cons(hblk, hst), catch_edges)
                }
            } else {
                catch_edges
            };
            xav_exec_block_loop(al_wrap((idx + 1)), end, imap, nst, fn_name, is_jtbl, l2b, rt_tbls, fn_mv_min, code_lbls, ce2, ins, cur_vk, cur_nfx)
        }
    }
}

/// Propagate state into a list of (blk . st) targets
/// Returns (values ok-p new-in-states new-wl err-msg)
pub fn xav_propagate_edges(edges: XaiEdgeList, in_states: XaiStateMap, wl: XaiIntList, fn_name: String) -> Val {
    if edges.is_none() {
        (true, in_states, wl, None)
    } else {
        let e = head(edges);
        let tgt = head(e);
        let st = tail(e);
        if (!in_states.contains_key(tgt)) {
            xav_propagate_edges(tail(edges), map_put(in_states, tgt, st), cons(tgt, wl), fn_name)
        } else {
            let prev = in_states.get(tgt);
            let (ok, merged) = xav_state_merge(prev, st, fn_name, tgt);
            if ok.is_none() {
                (None, in_states, wl, merged)
            } else if al_truthy(xav_state_eq_p(prev, merged)) {
                xav_propagate_edges(tail(edges), in_states, wl, fn_name)
            } else {
                xav_propagate_edges(tail(edges), map_put(in_states, tgt, merged), cons(tgt, wl), fn_name)
            }
        }
    }
}

/// Return a conservative 16-bit superset of all GPRs written by `ins`, failing closed (65535) on calls or unknown ops.
pub fn xav_gpr_write_superset(ins: Vec<Val>) -> i64 {
    let op = head(ins);
    match op {
        9 | 59 => {
            65535
        }
        18 | 20 => {
            16
        }
        19 => {
            (xav_bit(nth(1, ins)) | 16)
        }
        0 | 3 | 5 | 6 | 7 | 8 | 10 | 13 | 17 | 21 | 22 | 28 | 39 | 41 | 43 | 45 | 46 | 47 | 48 | 49 | 50 | 51 | 60 | 71 | 75 | 79 | 81 | 82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 94 | 95 | 96 | 97 | 98 | 99 | 100 | 101 | 102 | 105 | 106 | 107 | 108 | 109 | 110 | 111 | 112 | 113 | 114 | 115 | 116 | 117 | 118 | 119 | 121 | 122 | 123 | 124 | 125 | 126 | 127 | 128 | 129 | 130 | 131 | 133 | 134 | 136 | 142 | 144 | 150 | 151 | 152 | 153 | 154 | 155 | 156 | 157 | 158 | 159 | 160 | 161 | 162 => {
            0
        }
        _ => {
            let (_r, wm, _xr, _xw) = xav_amir_rw_masks(ins);
            if (wm == 0) {
                65535
            } else {
                wm
            }
        }
    }
}

/// Assign fresh distinct value IDs to every GPR bit set in `wmask`, returning `(values new-vids new-nid)`.
pub fn xav_vid_kill_mask(vids: XaiIntIntMap, wmask: i64, r: i64, nid: i64) -> Val {
    if (r >= 16) {
        (vids, nid)
    } else if (!((wmask & xav_bit(r)) == 0)) {
        xav_vid_kill_mask(map_put(vids, r, nid), wmask, al_wrap((r + 1)), al_wrap((nid + 1)))
    } else {
        xav_vid_kill_mask(vids, wmask, al_wrap((r + 1)), nid)
    }
}

/// Forward-simulate intra-block register copy equivalence over `[idx, limit)` where equal IDs guarantee bit-identical 64-bit GPR contents.
pub fn xav_vid_sim_loop(imap: XaiInstVec, idx: i64, limit: i64, vids: XaiIntIntMap, nid: i64) -> XaiIntIntMap {
    if (idx >= limit) {
        vids
    } else {
        let ins = al_at(imap, idx);
        let op = head(ins);
        if (op == 1) {
            let d = nth(1, ins);
            let s = nth(2, ins);
            xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, map_put(vids, d, al_map_get_or(vids, s, s)), nid)
        } else {
            let wm = xav_gpr_write_superset(ins);
            if (wm == 0) {
                xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, vids, nid)
            } else if (wm == 65535) {
                xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, HashMap::new(), 16)
            } else {
                let (v2, nid2) = xav_vid_kill_mask(vids, wm, 0, nid);
                xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, v2, nid2)
            }
        }
    }
}

/// Collect the 16-bit mask of all GPRs whose simulated value ID equals `v1` or `v2`.
pub fn xav_vid_match_mask_loop(vids: XaiIntIntMap, v1: i64, v2: i64, r: i64, acc: i64) -> i64 {
    if (r >= 16) {
        acc
    } else {
        let vr = al_map_get_or(vids, r, r);
        xav_vid_match_mask_loop(vids, v1, v2, al_wrap((r + 1)), (if ((vr == v1) || (vr == v2)) { (acc | xav_bit(r)) } else { acc }))
    }
}

/// Identify a fixnum tag-guard exit on basic block `[s, e)` proving `(reg & 7) == 0` along a single outgoing edge.
/// Handles `(5|6 "ne"|"e" tgt)` preceded by `[or tr r2] (13 tr 7)` or `[or tmp r2] (31 tmp 7) (28 tmp tmp | 10 tmp 0)`.
/// Returns `(values fx-blk fx-mask)` where `fx-blk` is the ZF=1 successor block ID (`-1` if none).
pub fn xav_fx_guard_edge(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64) -> Val {
    let i0 = al_wrap((e - 1));
    if (i0 < al_wrap((s + 1))) {
        (-1, 0)
    } else {
        let ins0 = al_at(imap, i0);
        let op0 = head(ins0);
        let fx_blk = if (!((op0 == 5) || (op0 == 6))) {
            -1
        } else {
            {
                let cc = nth(1, ins0);
                let tgt = nth(2, ins0);
                if (cc == "ne") {
                    if (al_truthy(xav_trap_label_p(tgt)) ||
                        al_truthy({
                            let tk = xav_lbl_key(tgt);
                            (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk)))
                        })) {
                        fall_blk
                    } else {
                        -1
                    }
                } else if (cc == "e") {
                    let tk = xav_lbl_key(tgt);
                    if (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk))) {
                        l2b.get(tk)
                    } else {
                        -1
                    }
                } else {
                    -1
                }
            }
        };
        if (fx_blk < 0) {
            (-1, 0)
        } else {
            let ins1 = al_at(imap, al_wrap((i0 - 1)));
            if ((head(ins1) == 13) && (nth(2, ins1) == 7)) {
                let tr = nth(1, ins1);
                if ((al_wrap((i0 - 2)) >= s) &&
                    al_truthy({
                        let ins2 = al_at(imap, al_wrap((i0 - 2)));
                        ((head(ins2) == 25) && (nth(1, ins2) == tr))
                    })) {
                    let ins2 = al_at(imap, al_wrap((i0 - 2)));
                    let r2 = nth(2, ins2);
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 2)), HashMap::new(), 16);
                    let v1 = al_map_get_or(vids, tr, tr);
                    let v2 = al_map_get_or(vids, r2, r2);
                    (fx_blk, xav_vid_match_mask_loop(vids, v1, v2, 0, 0))
                } else {
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 1)), HashMap::new(), 16);
                    let v1 = al_map_get_or(vids, tr, tr);
                    (fx_blk, xav_vid_match_mask_loop(vids, v1, v1, 0, 0))
                }
            } else if ((i0 >= al_wrap((s + 2))) &&
                (((head(ins1) == 28) && (nth(1, ins1) == nth(2, ins1))) ||
                    ((head(ins1) == 10) && (nth(2, ins1) == 0))) &&
                al_truthy({
                    let ins2 = al_at(imap, al_wrap((i0 - 2)));
                    ((head(ins2) == 31) && ((nth(1, ins2) == nth(1, ins1)) && (nth(2, ins2) == 7)))
                })) {
                let tmp = nth(1, al_at(imap, al_wrap((i0 - 2))));
                if ((al_wrap((i0 - 3)) >= s) &&
                    al_truthy({
                        let ins3 = al_at(imap, al_wrap((i0 - 3)));
                        ((head(ins3) == 25) && (nth(1, ins3) == tmp))
                    })) {
                    let ins3 = al_at(imap, al_wrap((i0 - 3)));
                    let r2 = nth(2, ins3);
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 3)), HashMap::new(), 16);
                    let v1 = al_map_get_or(vids, tmp, tmp);
                    let v2 = al_map_get_or(vids, r2, r2);
                    (fx_blk, xav_vid_match_mask_loop(vids, v1, v2, 0, 0))
                } else {
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 2)), HashMap::new(), 16);
                    let v1 = al_map_get_or(vids, tmp, tmp);
                    (fx_blk, xav_vid_match_mask_loop(vids, v1, v1, 0, 0))
                }
            } else {
                (-1, 0)
            }
        }
    }
}

/// Pair CFG successors with the outgoing state, clearing proven-fixnum `nfx` bits along the ZF=1 edge (`fx-blk`).
pub fn xav_pair_succs_fx(succs: XaiIntList, st: Vec<Val>, fx_blk: i64, fx_clr: i64, acc: XaiEdgeList) -> XaiEdgeList {
    if succs.is_none() {
        acc
    } else {
        let sb = head(succs);
        let est = if ((!(fx_clr == 0)) && (sb == fx_blk)) {
            xav_mk_st(nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st), nth(6, st), nth(7, st), nth(8, st), (nth(9, st) & ((fx_clr ^ 65535) & 65535)))
        } else {
            st
        };
        xav_pair_succs_fx(tail(succs), st, fx_blk, fx_clr, cons(cons(sb, est), acc))
    }
}

/// Worklist fixed-point loop over CFG blocks
/// Returns (values ok-p in-states fn-is-noalloc err-msg)
pub fn xav_cfg_worklist(wl: XaiIntList, in_states: XaiStateMap, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String, rt_tbls: Vec<Val>, fn_mv_min: XaiStrIntMap, code_lbls: XaiStrSet, fn_noalloc: bool) -> Val {
    if wl.is_none() {
        (true, in_states, fn_noalloc, None)
    } else {
        let b = head(wl);
        let rem = tail(wl);
        let st0 = in_states.get(b);
        let br = bmap.get(b);
        let s = nth(0, br);
        let e = nth(1, br);
        let (succs, is_jtbl, fall_err) = xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name);
        if (!fall_err.is_none()) {
            (None, in_states, fn_noalloc, fall_err)
        } else {
            let (ok, out_st, catch_edges, err) = xav_exec_block_loop(s, e, imap, st0, fn_name, is_jtbl, l2b, rt_tbls, fn_mv_min, code_lbls, None, None, nth(5, st0), nth(9, st0));
            if ok.is_none() {
                (None, in_states, fn_noalloc, err)
            } else {
                let na2 = (if al_truthy(fn_noalloc) { fn_noalloc } else { xav_flag_p(nth(2, out_st), 512) });
                let (fx_blk, fx_clr) = xav_fx_guard_edge(imap, s, e, l2b, al_wrap((b + 1)));
                let all_edges = xav_pair_succs_fx(succs, out_st, fx_blk, fx_clr, catch_edges);
                let (pok, in2, wl2, perr) = xav_propagate_edges(all_edges, in_states, rem, fn_name);
                if pok.is_none() {
                    (None, in2, na2, perr)
                } else {
                    xav_cfg_worklist(wl2, in2, nb, bmap, imap, llist, l2b, fn_name, rt_tbls, fn_mv_min, code_lbls, na2)
                }
            }
        }
    }
}

/// Extract function metadata for Analysis 4c (noalloc call-graph soundness):
/// is-noalloc is derived DIRECTLY from CFG state (fn-noalloc), never pattern-matched!
/// Returns (list is-noalloc is-framed has-inline-alloc has-indirect callees)
pub fn xav_scan_fn_summary_loop(idx: i64, n: i64, imap: XaiInstVec, l2b: XaiStrIntMap, bstarts: XaiIntSet, is_noalloc: bool, is_framed: bool, has_alloc: bool, has_ind: bool, callees: XaiStrList) -> Vec<Val> {
    if (idx >= n) {
        vec![is_noalloc, is_framed, has_alloc, has_ind, callees]
    } else {
        let ins = al_at(imap, idx);
        let op = head(ins);
        let prev = if ((idx > 0) && (!bstarts.contains_key(idx))) {
            al_at(imap, al_wrap((idx - 1)))
        } else {
            None
        };
        let prev2 = if ((idx >= 2) && (!bstarts.contains_key(idx)) && (!(bstarts.contains_key(al_wrap((idx - 1)))))) {
            al_at(imap, al_wrap((idx - 2)))
        } else {
            None
        };
        let tg_direct_tgt = if ((op == 7) &&
                (nth(1, ins) == "rt_tail_guard") &&
                (!prev.is_none()) &&
                (head(prev) == 4) &&
                (nth(1, prev) == 0) &&
                (!prev2.is_none()) &&
                (head(prev2) == 15) &&
                (nth(1, prev2) == 11) &&
                stringp(nth(2, prev2))) {
            nth(2, prev2)
        } else {
            None
        };
        let tg_indirect_p = ((op == 7) && ((nth(1, ins) == "rt_tail_guard") && tg_direct_tgt.is_none()));
        let fr2 = (if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) { true } else { is_framed });
        let alloc2 = if ((((op == 11) || (op == 12) || (op == 1) || (op == 14)) && (nth(1, ins) == 12)) ||
                ((op == 9) && (nth(1, ins) == "rt_alloc"))) {
            true
        } else {
            has_alloc
        };
        let ind2 = (if (op == 59) { true } else { (if al_truthy(tg_indirect_p) { true } else { (if (op == 60) { (if (xav_jtbl_label_at(imap, 0, idx, nth(1, ins))).is_none() { true } else { has_ind }) } else { has_ind }) }) });
        let is_vref0 = ((!prev.is_none()) && ((head(prev) == 4) && ((nth(1, prev) == 6) && (nth(2, prev) == 0))));
        let cal2 = (if (op == 9) { {
            let tgt0 = nth(1, ins);
            let tgt = (if ((tgt0 == "rt_b_vec_ref") && al_truthy(is_vref0)) { "rt_b_vec_ref_idx0" } else { tgt0 });
            if al_truthy(xav_trap_label_p(tgt)) {
                callees
            } else {
                cons(tgt, callees)
            }
        } } else { (if al_truthy(tg_indirect_p) { callees } else { (if (!tg_direct_tgt.is_none()) { if (l2b.contains_key(xav_lbl_key(tg_direct_tgt)) || al_truthy(xav_trap_label_p(tg_direct_tgt))) {
            callees
        } else {
            cons(tg_direct_tgt, callees)
        } } else { (if ((op == 7) || (op == 8)) { {
            let tgt0 = nth(1, ins);
            let tgt = (if ((tgt0 == "rt_b_vec_ref") && al_truthy(is_vref0)) { "rt_b_vec_ref_idx0" } else { tgt0 });
            if (l2b.contains_key(xav_lbl_key(tgt)) || al_truthy(xav_trap_label_p(tgt))) {
                callees
            } else {
                cons(tgt, callees)
            }
        } } else { callees }) }) }) });
        xav_scan_fn_summary_loop(al_wrap((idx + 1)), n, imap, l2b, bstarts, is_noalloc, fr2, alloc2, ind2, cal2)
    }
}

/// Run Analysis 1 on every instruction of a function
pub fn xav_check_fn_bounds_loop(idx: i64, n: i64, imap: XaiInstVec, fn_name: String, l2i: XaiStrIntMap, fn_entries: XaiStrSet) -> Val {
    if (idx >= n) {
        None
    } else {
        let err = xav_check_inst_bounds(al_at(imap, idx), fn_name, idx, l2i, fn_entries);
        if (!err.is_none()) {
            err
        } else {
            xav_check_fn_bounds_loop(al_wrap((idx + 1)), n, imap, fn_name, l2i, fn_entries)
        }
    }
}

/// Verify a single function (Analyses 1, 2, 3, 4a/4b, 5) and return summary for 4c
/// Returns (values ok-p summary-or-err inst-count)
pub fn xav_verify_fn(fn_name: String, insts: Vec<Val>, fn_entries: XaiStrSet, rt_tbls: Vec<Val>, fn_mv_min: XaiStrIntMap, code_lbls: XaiStrSet) -> Val {
    let idxed = xav_index_fn(insts);
    let n = nth(0, idxed);
    let imap = nth(1, idxed);
    let l2i = nth(2, idxed);
    let llist = nth(3, idxed);
    let bstarts = nth(4, idxed);
    let b_err = xav_check_fn_bounds_loop(0, n, imap, fn_name, l2i, fn_entries);
    if (!b_err.is_none()) {
        (None, b_err, n)
    } else {
        let alias_tgt = xav_alias_target_loop(insts, l2i, fn_entries, None);
        if (!alias_tgt.is_none()) {
            (true, vec![None, None, None, None, vec![alias_tgt]], n)
        } else {
            let bres = xav_build_blocks_loop(0, n, bstarts, 0, 0, HashMap::new(), HashMap::new());
            let nb = nth(0, bres);
            let bmap = nth(1, bres);
            let i2b = nth(2, bres);
            let l2b = xav_map_lbls_to_blks(map_keys(l2i), l2i, i2b, HashMap::new());
            let est = xav_entry_state();
            let u_key = xav_lbl_key(concat(fn_name, "$u"));
            let u_blk = al_map_get_or(l2b, u_key, -1);
            let in0 = map_put(HashMap::new(), 0, est);
            let in1 = (if (u_blk > 0) { map_put(in0, u_blk, est) } else { in0 });
            let wl0 = (if (u_blk > 0) { vec![0, u_blk] } else { vec![0] });
            let (ok, _in_final, fn_noalloc, err) = xav_cfg_worklist(wl0, in1, nb, bmap, imap, llist, l2b, fn_name, rt_tbls, fn_mv_min, code_lbls, None);
            if ok.is_none() {
                (None, err, n)
            } else {
                let summ = xav_scan_fn_summary_loop(0, n, imap, l2b, bstarts, fn_noalloc, None, None, None, None);
                (true, summ, n)
            }
        }
    }
}

/// BFS from a noalloc root function checking that no reachable callee allocates
/// (sound rule: ONLY allow strictly non-allocating rt_* or provably idx==0 rt_b_vec_ref_idx0!)
pub fn xav_noalloc_bfs(root: String, wl: XaiStrList, vis: XaiStrSet, summaries: HashMap<String, Vec<Val>>, strict_noalloc: XaiStrSet) -> Val {
    if wl.is_none() {
        None
    } else {
        let cur = head(wl);
        let rem = tail(wl);
        if vis.contains_key(cur) {
            xav_noalloc_bfs(root, rem, vis, summaries, strict_noalloc)
        } else {
            let vis2 = map_put(vis, cur, true);
            if al_truthy(xav_trap_label_p(cur)) {
                xav_noalloc_bfs(root, rem, vis2, summaries, strict_noalloc)
            } else if (stringp(cur) && al_truthy(xav_str_starts_with_p(cur, "rt_"))) {
                if (strict_noalloc.contains_key(cur) || (cur == "rt_b_vec_ref_idx0")) {
                    xav_noalloc_bfs(root, rem, vis2, summaries, strict_noalloc)
                } else {
                    concat(root, ": noalloc function transitively calls allocating runtime helper ", cur)
                }
            } else {
                let fnk = xav_norm_callee_fn(cur);
                let summ = summaries.get(fnk);
                if summ.is_none() {
                    concat(root, ": noalloc function calls unknown/external symbol ", cur)
                } else {
                    let has_alloc = nth(2, summ);
                    let has_ind = nth(3, summ);
                    let callees = nth(4, summ);
                    if al_truthy(has_alloc) {
                        concat(root, ": noalloc function transitively performs inline allocation in ", fnk)
                    } else if al_truthy(has_ind) {
                        concat(root, ": noalloc function transitively makes indirect call in ", fnk)
                    } else {
                        xav_noalloc_bfs(root, xav_rev_append(callees, rem), vis2, summaries, strict_noalloc)
                    }
                }
            }
        }
    }
}

/// Analysis 4c driver: verify every noalloc and $f64-ABI function never transitively allocates.
pub fn xav_check_all_noalloc_loop(fn_names: XaiStrList, summaries: HashMap<String, Vec<Val>>, strict_noalloc: XaiStrSet) -> Val {
    if fn_names.is_none() {
        None
    } else {
        let fn_ = head(fn_names);
        let summ = summaries.get(fn_);
        if ((!summ.is_none()) && (al_truthy(nth(0, summ)) || al_truthy(xav_str_ends_with_p(fn_, "$f64")))) {
            let err = xav_noalloc_bfs(fn_, vec![fn_], HashMap::new(), summaries, strict_noalloc);
            if (!err.is_none()) {
                err
            } else {
                xav_check_all_noalloc_loop(tail(fn_names), summaries, strict_noalloc)
            }
        } else {
            xav_check_all_noalloc_loop(tail(fn_names), summaries, strict_noalloc)
        }
    }
}

/// Run intraprocedural Analyses 1..5 over every function in a module and accumulate call-graph summaries.
pub fn xav_verify_fn_list_loop(fns: Vec<Val>, fn_entries: XaiStrSet, rt_tbls: Vec<Val>, fn_mv_min: XaiStrIntMap, code_lbls: XaiStrSet, summaries: HashMap<String, Vec<Val>>, fn_names: XaiStrList, tot_insts: i64) -> Val {
    if fns.is_none() {
        (true, summaries, reverse(fn_names), tot_insts, None)
    } else {
        let ent = head(fns);
        let fname = head(ent);
        let finsts = tail(ent);
        let (ok, res, cnt) = xav_verify_fn(fname, finsts, fn_entries, rt_tbls, fn_mv_min, code_lbls);
        if ok.is_none() {
            (None, summaries, fn_names, tot_insts, res)
        } else {
            xav_verify_fn_list_loop(tail(fns), fn_entries, rt_tbls, fn_mv_min, code_lbls, map_put(summaries, fname, res), cons(fname, fn_names), al_wrap((tot_insts + cnt)))
        }
    }
}

/// Verify an already-parsed IR dump: (xa-ir-dump o2 std-insts user-insts)
/// OR a raw list of instructions ((0 "xfn_...") ...)
/// Returns (values ok-p msg fn-count inst-count)
/// Verify parsed IR forms using pre-built runtime tables to avoid rebuilding HAMT tables on every file or negative test.
pub fn xav_verify_ir_forms_rt(forms: Val, rt_tbls: Vec<Val>) -> Val {
    if forms.is_none() {
        (None, "empty IR input", 0, 0)
    } else {
        let f0 = head(forms);
        let is_dump = (pairp(f0) && (symbolp(head(f0)) && (head(f0).to_string() == "xa-ir-dump")));
        let std_insts = (if al_truthy(is_dump) { nth(2, f0) } else { None });
        let usr_insts = (if al_truthy(is_dump) { nth(3, f0) } else { forms });
        let std_fns = xav_split_fns(std_insts);
        let usr_fns = xav_split_fns(usr_insts);
        let all_fns = xav_append_fast(std_fns, usr_fns);
        let fn_entries = xav_collect_fn_entries_loop(all_fns, HashMap::new());
        let code_lbls = xav_collect_code_lbls_fns(all_fns, HashMap::new());
        let fn_mv_min = xav_compute_fn_mv_min(all_fns);
        if all_fns.is_none() {
            (None, "no functions found in IR", 0, 0)
        } else {
            let (ok, summaries, fn_names, tot_insts, err) = xav_verify_fn_list_loop(all_fns, fn_entries, rt_tbls, fn_mv_min, code_lbls, HashMap::new(), None, 0);
            if ok.is_none() {
                (None, err, xav_list_len(all_fns), tot_insts)
            } else {
                let na_err = xav_check_all_noalloc_loop(fn_names, summaries, nth(0, rt_tbls));
                if (!na_err.is_none()) {
                    (None, na_err, xav_list_len(all_fns), tot_insts)
                } else {
                    (true, "OK", xav_list_len(all_fns), tot_insts)
                }
            }
        }
    }
}

/// Verify parsed IR forms (either (xa-ir-dump ...) or raw instruction list) with freshly built runtime tables.
pub fn xav_verify_ir_forms(forms: Val) -> Val {
    xav_verify_ir_forms_rt(forms, xav_make_rt_tables())
}

/// Read, parse, and verify a dumped IR S-expression file using pre-built runtime tables.
// !caps: !fs-ro
pub fn xav_verify_ir_file_rt(ir_path: String, rt_tbls: Vec<Val>) -> Val {
    if (!al_truthy(xav_file_exists_p(ir_path))) {
        (None, concat("IR file not found: ", ir_path), 0, 0)
    } else {
        let pres = xav_parse_sexps(read_file(ir_path));
        if head(pres).is_none() {
            (None, concat("IR parse error in ", ir_path, ": ", tail(pres)), 0, 0)
        } else {
            xav_verify_ir_forms_rt(tail(pres), rt_tbls)
        }
    }
}

/// Read, parse, and verify a dumped IR S-expression file.
// !caps: !fs-ro
pub fn xav_verify_ir_file(ir_path: String) -> Val {
    xav_verify_ir_file_rt(ir_path, xav_make_rt_tables())
}

/// Dump and verify -O1 or -O2 live IR for a .aln source file using pre-built runtime tables.
// !caps: (!fs-ro !exec)
pub fn xav_verify_lisp_opt_rt(comp: String, lisp_path: String, td: String, tag: String, o2_p: bool, rt_tbls: Vec<Val>) -> Val {
    let ir_path = xav_path_join(td, concat(tag, ".ir"));
    let fn_name = (if al_truthy(o2_p) { "xa-dump-ir-sexp-o2-to" } else { "xa-dump-ir-sexp-to" });
    let (ok_d, msg_d) = xav_run_cmd(vec![comp, "--call", fn_name, "--aln-file-arg", lisp_path, "--arg", ir_path], concat("dump-ir ", tag));
    if ok_d.is_none() {
        (None, msg_d, 0, 0)
    } else {
        xav_verify_ir_file_rt(ir_path, rt_tbls)
    }
}

/// Invoke the compiler to dump -O1 or -O2 IR for a .aln source file and verify the resulting dump.
// !caps: (!fs-ro !exec)
pub fn xav_verify_lisp_opt(comp: String, lisp_path: String, td: String, tag: String, o2_p: bool) -> Val {
    xav_verify_lisp_opt_rt(comp, lisp_path, td, tag, o2_p, xav_make_rt_tables())
}

/// Format a single raw IR instruction as S-expression text (tail-recursive, zero-overhead)
/// Escape quotes, backslashes, and newlines when serializing IR string operands.
pub fn xav_esc_str_loop(s: String, i: i64, n: i64, acc: XaiStrList) -> String {
    if (i >= n) {
        bytes_concat(cons("\"", reverse(cons("\"", acc))))
    } else {
        let cc = al_at(s, i);
        if (cc == 34) {
            xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\\"", acc))
        } else if (cc == 92) {
            xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\\\", acc))
        } else if (cc == 10) {
            xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\n", acc))
        } else {
            xav_esc_str_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        }
    }
}

/// Format a single IR operand atom as S-expression text.
pub fn xav_fmt_atom(x: Val) -> String {
    if stringp(x) {
        xav_esc_str_loop(x, 0, x.len(), None)
    } else if numberp(x) {
        x.to_string()
    } else if x.is_none() {
        "nil"
    } else if al_eq(x, true) {
        "t"
    } else {
        x.to_string()
    }
}

/// Format one raw IR instruction list as a parenthesized S-expression line.
pub fn xav_fmt_inst_args(xs: Vec<Val>, acc: XaiStrList) -> String {
    if xs.is_none() {
        bytes_concat(cons("(", reverse(cons(")\n", acc))))
    } else {
        let acc1 = (if acc.is_none() { acc } else { cons(" ", acc) });
        xav_fmt_inst_args(tail(xs), cons(xav_fmt_atom(head(xs)), acc1))
    }
}

/// Serialize a list of raw IR instructions into S-expression text for encoder testing.
pub fn xav_fmt_ir_loop(insts: Vec<Val>, acc: XaiStrList) -> String {
    if insts.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xav_fmt_ir_loop(tail(insts), cons(xav_fmt_inst_args(head(insts), None), acc))
    }
}

/// Exhaustive generator helpers (all 174 active opcodes in 0..176, tricky REX/ModRM/SIB/VEX edge cases!)
/// Emit mov-rm, mov-mr, and lea-rm test cases across displacements for one base register.
pub fn xav_gen_mov_rm_mr_disps(base: i64, disps: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if disps.is_none() {
        acc
    } else {
        let d = head(disps);
        let __th_1 = acc;
        let __th_2 = cons(vec![2, 0, base, d], __th_1);
        let __th_3 = cons(vec![2, 15, base, d], __th_2);
        let __th_4 = cons(vec![3, base, d, 0], __th_3);
        let __th_5 = cons(vec![3, base, d, 15], __th_4);
        let __th_6 = cons(vec![14, 8, base, d], __th_5);
        xav_gen_mov_rm_mr_disps(base, tail(disps), __th_6)
    }
}

/// Sweep mov/lea memory encodings across all tricky base registers (rsp/rbp/r12/r13) and displacements.
pub fn xav_gen_mov_mem_bases(bases: XaiIntList, disps: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if bases.is_none() {
        acc
    } else {
        xav_gen_mov_mem_bases(tail(bases), disps, xav_gen_mov_rm_mr_disps(head(bases), disps, acc))
    }
}

/// Generate mov-ri encoding tests across registers and 8/32/64-bit signed/unsigned immediate classes.
pub fn xav_gen_mov_ri_imms(regs: XaiIntList, imms: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if regs.is_none() {
        acc
    } else {
        xav_gen_mov_ri_imms(tail(regs), imms, xav_gen_mov_ri_for_reg(head(regs), imms, acc))
    }
}

/// Emit mov-ri test instructions for one destination register over all immediate values.
pub fn xav_gen_mov_ri_for_reg(r: i64, imms: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if imms.is_none() {
        acc
    } else {
        xav_gen_mov_ri_for_reg(r, tail(imms), cons(vec![4, r, head(imms)], acc))
    }
}

/// Emit conditional jump instructions (short or near) across all 14 x86-64 condition codes.
pub fn xav_gen_jcc_all(op: i64, ccs: XaiStrList, lbl: String, acc: Vec<Val>) -> Vec<Val> {
    if ccs.is_none() {
        acc
    } else {
        xav_gen_jcc_all(op, tail(ccs), lbl, cons(vec![op, head(ccs), lbl], acc))
    }
}

/// Emit low- and high-register cmovcc instructions across all 14 condition codes.
pub fn xav_gen_cmov_all(ccs: XaiStrList, acc: Vec<Val>) -> Vec<Val> {
    if ccs.is_none() {
        acc
    } else {
        let cc = head(ccs);
        let __th_1 = acc;
        let __th_2 = cons(vec![76, cc, 0, 3], __th_1);
        let __th_3 = cons(vec![76, cc, 15, 8], __th_2);
        xav_gen_cmov_all(tail(ccs), __th_3)
    }
}

/// Emit 1/4/8-byte SIB indexed load and store tests for one base register across valid index registers.
pub fn xav_gen_sib_for_base(base: i64, idxs: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if idxs.is_none() {
        acc
    } else {
        let idx = head(idxs);
        let __th_1 = acc;
        let __th_2 = cons(vec![40, 0, base, idx], __th_1);
        let __th_3 = cons(vec![40, 15, base, idx], __th_2);
        let __th_4 = cons(vec![41, base, idx, 7], __th_3);
        let __th_5 = cons(vec![41, base, idx, 15], __th_4);
        let __th_6 = cons(vec![42, 0, base, idx], __th_5);
        let __th_7 = cons(vec![42, 12, base, idx], __th_6);
        let __th_8 = cons(vec![43, base, idx, 1], __th_7);
        let __th_9 = cons(vec![43, base, idx, 14], __th_8);
        let __th_10 = cons(vec![44, 0, base, idx], __th_9);
        let __th_11 = cons(vec![44, 13, base, idx], __th_10);
        let __th_12 = cons(vec![45, base, idx, 2], __th_11);
        let __th_13 = cons(vec![45, base, idx, 15], __th_12);
        xav_gen_sib_for_base(base, tail(idxs), __th_13)
    }
}

/// Sweep all SIB indexed load/store opcodes (40..45) across tricky bases and non-rsp indices.
pub fn xav_gen_sib_all(bases: XaiIntList, idxs: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if bases.is_none() {
        acc
    } else {
        xav_gen_sib_all(tail(bases), idxs, xav_gen_sib_for_base(head(bases), idxs, acc))
    }
}

/// Generate register-immediate ALU/shift encoder tests across opcodes, registers, and immediates.
pub fn xav_gen_aluri_ops(ops: XaiIntList, regs: XaiIntList, imms: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if ops.is_none() {
        acc
    } else {
        xav_gen_aluri_ops(tail(ops), regs, imms, xav_gen_aluri_regs(head(ops), regs, imms, acc))
    }
}

/// Emit register-immediate tests for one ALU opcode across a list of target registers.
pub fn xav_gen_aluri_regs(op: i64, regs: XaiIntList, imms: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if regs.is_none() {
        acc
    } else {
        xav_gen_aluri_regs(op, tail(regs), imms, xav_gen_aluri_imms(op, head(regs), imms, acc))
    }
}

/// Emit register-immediate tests for one opcode/register pair over all immediate classes.
pub fn xav_gen_aluri_imms(op: i64, r: i64, imms: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if imms.is_none() {
        acc
    } else {
        xav_gen_aluri_imms(op, r, tail(imms), cons(vec![op, r, head(imms)], acc))
    }
}

/// Generate register-register encoder tests across a list of opcodes and register pairs.
pub fn xav_gen_rr_ops(ops: XaiIntList, pairs: XaiIntPairList, acc: Vec<Val>) -> Vec<Val> {
    if ops.is_none() {
        acc
    } else {
        xav_gen_rr_ops(tail(ops), pairs, xav_gen_rr_pairs(head(ops), pairs, acc))
    }
}

/// Emit one register-register opcode across low/high REX-boundary register pairs.
pub fn xav_gen_rr_pairs(op: i64, pairs: XaiIntPairList, acc: Vec<Val>) -> Vec<Val> {
    if pairs.is_none() {
        acc
    } else {
        let p = head(pairs);
        xav_gen_rr_pairs(op, tail(pairs), cons(vec![op, head(p), tail(p)], acc))
    }
}

/// Generate SSE2/AVX2/32-bit memory-operand encoder tests across registers, bases, and displacements.
pub fn xav_gen_sse_mem(op: i64, xregs: XaiIntList, bases: XaiIntList, disps: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if xregs.is_none() {
        acc
    } else {
        xav_gen_sse_mem(op, tail(xregs), bases, disps, xav_gen_sse_mem_bases(op, head(xregs), bases, disps, acc))
    }
}

/// Sweep one SSE/AVX memory opcode for a fixed vector/GPR register across tricky base registers.
pub fn xav_gen_sse_mem_bases(op: i64, xr: i64, bases: XaiIntList, disps: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if bases.is_none() {
        acc
    } else {
        xav_gen_sse_mem_bases(op, xr, tail(bases), disps, xav_gen_sse_mem_disps(op, xr, head(bases), disps, acc))
    }
}

/// Emit load or store memory-operand test instructions across displacements for one reg/base pair.
pub fn xav_gen_sse_mem_disps(op: i64, xr: i64, base: i64, disps: XaiIntList, acc: Vec<Val>) -> Vec<Val> {
    if disps.is_none() {
        acc
    } else {
        let d = head(disps);
        let ins = if ((op == 96) ||
                (op == 98) ||
                (op == 107) ||
                (op == 136) ||
                (op == 115) ||
                (op == 122) ||
                (op == 128) ||
                (op == 151)) {
            vec![op, base, d, xr]
        } else {
            vec![op, xr, base, d]
        };
        xav_gen_sse_mem_disps(op, xr, base, tail(disps), cons(ins, acc))
    }
}

/// Emit k 1-byte push-rax instructions to step alignment offset before testing align16 padding.
pub fn xav_push_rax_n(k: i64, acc: Vec<Val>) -> Vec<Val> {
    if (k <= 0) {
        acc
    } else {
        xav_push_rax_n(al_wrap((k - 1)), cons(vec![18, 0], acc))
    }
}

/// Loop over alignment shifts 1..15 to cover every multi-byte NOP length emitted by align16.
pub fn xav_gen_align16_shifts_loop(k: i64, acc: Vec<Val>) -> Vec<Val> {
    if (k > 15) {
        acc
    } else {
        let __th_1 = acc;
        let __th_2 = xav_push_rax_n(k, __th_1);
        let __th_3 = cons(vec![51], __th_2);
        xav_gen_align16_shifts_loop(al_wrap((k + 1)), __th_3)
    }
}

/// Exercise all 15 16-byte alignment residues (testing all 7 NOP lengths 1..7 in xa-push-nops-raw!)
pub fn xav_gen_align16_shifts(acc: Vec<Val>) -> Vec<Val> {
    xav_gen_align16_shifts_loop(1, cons(vec![51], acc))
}

/// Cross product helpers for the R5 opcodes 140..150 and indexed-with-displacement forms:
/// (xav-gen-cross op (list vals1 vals2 ...) acc) conses (op v1 v2 ...) for every combination.
/// Extend every accumulated operand prefix tuple with each candidate value for Cartesian test generation.
pub fn xav_cross_ext(prefixes: Vec<Vec<Val>>, vals: Vec<Val>, acc: Vec<Vec<Val>>) -> Vec<Vec<Val>> {
    if prefixes.is_none() {
        acc
    } else {
        xav_cross_ext(tail(prefixes), vals, xav_cross_ext_vals(head(prefixes), vals, acc))
    }
}

/// Append each value in a domain list onto a single operand prefix tuple.
pub fn xav_cross_ext_vals(p: Vec<Val>, vals: Vec<Val>, acc: Vec<Vec<Val>>) -> Vec<Vec<Val>> {
    if vals.is_none() {
        acc
    } else {
        xav_cross_ext_vals(p, tail(vals), cons(cons(head(vals), p), acc))
    }
}

/// Build the full Cartesian product of operand value lists for exhaustive encoder matrix tests.
pub fn xav_cross_loop(prefixes: Vec<Vec<Val>>, lists: Vec<Val>) -> Vec<Vec<Val>> {
    if lists.is_none() {
        prefixes
    } else {
        xav_cross_loop(xav_cross_ext(prefixes, head(lists), None), tail(lists))
    }
}

/// Prepend an opcode onto each generated operand tuple and push onto the IR accumulator.
pub fn xav_cross_emit(op: i64, tuples: Vec<Vec<Val>>, acc: Vec<Val>) -> Vec<Val> {
    if tuples.is_none() {
        acc
    } else {
        xav_cross_emit(op, tail(tuples), cons(cons(op, reverse(head(tuples))), acc))
    }
}

/// Emit instructions for the Cartesian product of operand lists under one opcode.
pub fn xav_gen_cross(op: i64, lists: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    xav_cross_emit(op, xav_cross_loop(vec![None], lists), acc)
}

/// Sweep extended encodings over their register, displacement, and immediate boundaries.
pub fn xav_gen_r5_ops(ccs: XaiStrList, a0: Vec<Val>) -> Vec<Val> {
    let regs16 = vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
    let dst = vec![0, 15];
    let tb = vec![0, 3, 4, 5, 8, 12, 13, 15];
    let ti = vec![0, 1, 5, 12, 13, 15];
    let ds = vec![0, 1, -1, 127, -128, 128, -129, 65536, -65536];
    let ids = vec![0, -128, 127, 128, -129, 70000];
    let __th_1 = a0;
    let __th_2 = xav_gen_cross(140, vec![ccs, regs16], __th_1);
    let __th_3 = xav_gen_cross(141, vec![regs16], __th_2);
    let __th_4 = xav_gen_cross(142, vec![tb, ds, vec![-1, -2147483648, 0, 127, 2147483647]], __th_3);
    let __th_5 = xav_gen_cross(143, vec![vec![0, 8, 15], tb, ds], __th_4);
    let __th_6 = xav_gen_cross(144, vec![tb, ds, vec![0, 3, 4, 5, 8, 12, 15]], __th_5);
    let __th_7 = xav_gen_cross(145, vec![vec![8, 16, 32], vec![0, 5, 8, 15], regs16], __th_6);
    let __th_8 = xav_gen_cross(148, vec![dst, vec![0, 3, 4, 5, 12, 13], ti, vec![0, 1, 2, 3], ids], __th_7);
    let __th_9 = xav_gen_cross(150, vec![vec![0, 8, 4096, 65496, 63424, 2147483647], vec![-1, -2147483648, 0, 2147483647, 7]], __th_8);
    let __th_10 = xav_gen_cross(40, vec![dst, vec![0, 4, 5, 12, 13], vec![1, 5, 12, 15], ids], __th_9);
    let __th_11 = xav_gen_cross(41, vec![vec![0, 4, 5, 12, 13], vec![1, 5, 12, 15], dst, ids], __th_10);
    let __th_12 = xav_gen_cross(42, vec![dst, vec![0, 4, 5, 12, 13], vec![1, 5, 12, 15], ids], __th_11);
    let __th_13 = xav_gen_cross(43, vec![vec![0, 4, 5, 12, 13], vec![1, 5, 12, 15], dst, ids], __th_12);
    let __th_14 = xav_gen_cross(44, vec![dst, vec![0, 4, 5, 12, 13], vec![1, 5, 12, 15], ids], __th_13);
    let __th_15 = xav_gen_cross(45, vec![vec![0, 4, 5, 12, 13], vec![1, 5, 12, 15], dst, ids], __th_14);
    let __th_16 = xav_gen_cross(120, vec![dst, vec![0, 4, 5, 12, 13], vec![1, 5, 12, 15], ids], __th_15);
    let __th_17 = xav_gen_sse_mem(151, vec![0, 7, 8, 12, 15], vec![0, 4, 5, 12, 13], vec![0, 16, -16, 256], __th_16);
    let __th_18 = xav_gen_rr_ops(vec![152, 153, 154, 156, 158, 159, 160], vec![cons(0, 1), cons(0, 7), cons(7, 8), cons(8, 12), cons(12, 15), cons(15, 0)], __th_17);
    let __th_19 = xav_gen_cross(155, vec![vec![0, 7, 8, 15], vec![0, 7, 8, 15], vec![0, 14, 27, 177, 255]], __th_18);
    let __th_20 = xav_gen_cross(157, vec![vec![0, 7, 8, 15], vec![0, 7, 8, 15], vec![0, 4, 8, 12, 16, 255]], __th_19);
    let __th_21 = xav_gen_cross(161, vec![vec![0, 7, 8, 15], vec![0, 7, 8, 15], vec![0, 7, 8, 15]], __th_20);
    let __th_22 = xav_gen_cross(162, vec![vec![0, 7, 8, 15], vec![0, 7, 8, 15], vec![0, 7, 8, 15]], __th_21);
    let __th_23 = xav_gen_cross(163, vec![regs16, regs16], __th_22);
    let __th_24 = xav_gen_rr_ops(vec![164, 165, 166, 167, 168, 169, 170, 173], vec![cons(0, 1), cons(0, 7), cons(7, 8), cons(8, 12), cons(12, 15), cons(15, 0)], __th_23);
    let __th_25 = xav_gen_sse_mem(171, vec![0, 7, 8, 12, 15], vec![0, 4, 5, 12, 13], vec![0, 16, -16, 256], __th_24);
    let __th_26 = xav_gen_cross(172, vec![vec![0, 8, 15], vec![0, 7, 12], vec![0, 8, 15]], __th_25);
    let __th_27 = xav_gen_cross(174, vec![vec![0, 8, 15], vec![0, 7, 12], vec![0, 8, 15]], __th_26);
    let __th_28 = xav_gen_cross(175, vec![vec![0, 8, 15], vec![0, 7, 12], vec![0, 8, 15]], __th_27);
    xav_gen_cross(176, vec![vec![0, 8, 15], vec![0, 7, 12], vec![0, 8, 15]], __th_28)
}

/// Build exhaustive executable IR covering all 169 executable opcodes in 0..176 (excluding data pseudos 46..50 and
/// reserved 146, 147, 149) plus indexed-with-displacement forms (40..45, 120, 148).
pub fn xav_build_enc_code_ir() -> Vec<Val> {
    let ccs = vec!["e", "ne", "l", "le", "g", "ge", "b", "be", "a", "ae", "o", "no", "s", "ns"];
    let tricky_bases = vec![0, 3, 4, 5, 8, 12, 13, 15];
    let tricky_idxs = vec![0, 1, 5, 12, 13, 15];
    let disps = vec![0, 1, -1, 127, -128, 128, -129, 65536, -65536];
    let movri_imms = vec![
        0,
        1,
        -1,
        127,
        -128,
        128,
        2147483647,
        -2147483648,
        4294967295,
        -4294967296,
        1152921504606846975,
        -1152921504606846976,
        -9223372036854775808
    ];
    let rr_pairs = vec![cons(0, 1), cons(3, 4), cons(5, 12), cons(8, 13), cons(14, 15), cons(15, 0)];
    let x_pairs = vec![cons(0, 1), cons(0, 7), cons(7, 8), cons(8, 12), cons(12, 15), cons(15, 0)];
    let xregs = vec![0, 7, 8, 12, 15];
    let m_bases = vec![0, 4, 5, 12, 13];
    let m_disps = vec![0, 16, -16, 256];
    let a = xav_push_insts(None, 0(".Lstart"), 0("_start"));
    let a_2 = xav_gen_rr_pairs(1, rr_pairs, a);
    let a_3 = xav_gen_mov_mem_bases(tricky_bases, disps, a_2);
    let a_4 = xav_gen_mov_ri_imms(vec![0, 3, 4, 5, 8, 12, 13, 15], movri_imms, a_3);
    let a_5 = xav_gen_jcc_all(5, ccs, ".Lfar", a_4);
    let a_6 = xav_push_insts(a_5, 7(".Lfar"));
    let a_7 = xav_push_insts(a_6, 9(".Lfar"));
    let a_8 = xav_push_insts(a_7, 0(".Lsh_bwd"));
    let a_9 = xav_gen_jcc_all(6, ccs, ".Lsh_fwd", a_8);
    let a_10 = xav_push_insts(a_9, 8(".Lsh_fwd"));
    let a_11 = xav_push_insts(a_10, 6("e", ".Lsh_bwd"));
    let a_12 = xav_push_insts(a_11, 8(".Lsh_bwd"));
    let a_13 = xav_push_insts(a_12, 0(".Lsh_fwd"));
    let a_14 = xav_gen_aluri_ops(vec![10, 11, 12, 31, 32, 33], vec![0, 4, 5, 8, 12, 15], vec![0, 1, -1, 127, -128, 128, -1000, 100000], a_13);
    let a_15 = xav_gen_aluri_regs(13, vec![0, 1, 3, 4, 5, 7, 8, 12, 15], vec![0, 7, 127, 128, 65535, -1], a_14);
    let a_16 = xav_push_insts(a_15, 15(0, ".Lfar"), 15(12, ".Lfar"), 15(15, ".Lstart"));
    let a_17 = xav_push_insts(a_16, 16(0, ".Lfar"), 16(13, ".Lfar"), 16(15, ".Lstart"));
    let a_18 = xav_push_insts(a_17, 17(".Lfar", 0), 17(".Lfar", 12), 17(".Lstart", 15));
    let a_19 = xav_push_insts(a_18, 18(0), 18(5), 18(8), 18(15));
    let a_20 = xav_push_insts(a_19, 19(15), 19(8), 19(5), 19(0));
    let a_21 = xav_push_insts(a_20, 20(0), 20(7), 20(-128), 20(127), 20(128), 20(100000), 20(-100000));
    let a_22 = xav_gen_rr_ops(vec![22, 23, 24, 25, 26, 27, 28, 29, 30, 37], rr_pairs, a_21);
    let a_23 = xav_gen_aluri_ops(vec![34, 35, 36], vec![0, 1, 8, 12, 15], vec![1, 3, 7, 31, 63], a_22);
    let a_24 = xav_push_insts(a_23, 57(0), 57(12), 58(1), 58(15), 67(8), 67(13));
    let a_25 = xav_push_insts(a_24, 38(0, 0, 0), 38(15, 4, 0), 38(8, 5, 0), 38(12, 12, 16), 38(13, 13, 128));
    let a_26 = xav_push_insts(a_25, 39(0, 0, 0), 39(4, 0, 4), 39(5, 0, 7), 39(12, 16, 12), 39(13, 128, 15));
    let a_27 = xav_gen_sib_all(vec![0, 4, 5, 12, 13], tricky_idxs, a_26);
    let a_28 = xav_gen_align16_shifts(a_27);
    let a_29 = xav_push_insts(a_28, 52(), 53(), 54(), 55());
    let a_30 = xav_gen_rr_pairs(56, rr_pairs, a_29);
    let a_31 = xav_push_insts(a_30, 59(0), 59(11), 59(15), 60(2), 60(11), 60(12));
    let a_32 = xav_push_insts(a_31, 61(0), 61(12), 62(3), 62(15), 63(1), 63(13), 64(2), 64(14), 65(6), 65(11), 66(7), 66(15));
    let a_33 = xav_push_insts(a_32, 68(), 75());
    let a_34 = xav_gen_rr_ops(vec![69, 78, 139], rr_pairs, a_33);
    let a_35 = xav_push_insts(a_34, 70(0, 0), 70(9, 224), 70(15, 65496), 71(0, 0), 71(216, 9), 71(65496, 15));
    let a_36 = xav_push_insts(a_35, 72(3, 0, 0), 72(4, 8, 12), 72(13, 0, 15), 73(0, 0, 1), 73(12, 16, 14), 73(5, 0, 9), 74(3, 0, 2), 74(12, 128, 15), 74(13, 0, 8));
    let a_37 = xav_gen_cmov_all(ccs, a_36);
    let a_38 = xav_push_insts(a_37, 77(0, 3, 8), 77(8, 15, -128), 77(12, 13, 100000));
    let a_39 = xav_gen_rr_ops(vec![79, 80, 84, 92, 93], x_pairs, a_38);
    let a_40 = xav_gen_sse_mem(81, xregs, m_bases, m_disps, a_39);
    let a_41 = xav_gen_rr_ops(vec![82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 99, 100, 101, 102], x_pairs, a_40);
    let a_42 = xav_gen_sse_mem(95, xregs, m_bases, m_disps, a_41);
    let a_43 = xav_gen_sse_mem(96, xregs, m_bases, m_disps, a_42);
    let a_44 = xav_gen_sse_mem(97, xregs, m_bases, m_disps, a_43);
    let a_45 = xav_gen_sse_mem(98, xregs, m_bases, m_disps, a_44);
    let a_46 = xav_push_insts(a_45, 103(), 104(), 105());
    let a_47 = xav_gen_sse_mem(106, xregs, m_bases, m_disps, a_46);
    let a_48 = xav_gen_sse_mem(107, xregs, m_bases, m_disps, a_47);
    let a_49 = xav_push_insts(a_48, 108(0, 7, 8), 108(8, 12, 15), 108(15, 0, 12));
    let a_50 = xav_push_insts(a_49, 109(0, 7, 8), 109(12, 15, 0), 109(8, 8, 15));
    let a_51 = xav_push_insts(a_50, 110(0, 7, 8), 110(8, 12, 15), 110(15, 8, 0));
    let a_52 = xav_gen_sse_mem(111, xregs, m_bases, m_disps, a_51);
    let a_53 = xav_push_insts(a_52, 112(0, 7, 0), 112(0, 7, 1), 112(8, 15, 0), 112(15, 12, 1));
    let a_54 = xav_push_insts(a_53, 113(0, 0, 0), 113(8, 12, 15), 113(15, 15, 15));
    let a_55 = xav_gen_sse_mem(114, xregs, m_bases, m_disps, a_54);
    let a_56 = xav_gen_sse_mem(115, xregs, m_bases, m_disps, a_55);
    let a_57 = xav_gen_rr_ops(vec![116, 117, 118, 119, 132, 133], x_pairs, a_56);
    let a_58 = xav_push_insts(a_57, 132(4, 0), 132(5, 8), 132(13, 15));
    let a_59 = xav_push_insts(a_58, 120(0, 0, 1), 120(15, 4, 5), 120(8, 5, 12), 120(12, 12, 13), 120(14, 13, 15));
    let a_60 = xav_gen_sse_mem(121, xregs, m_bases, m_disps, a_59);
    let a_61 = xav_gen_sse_mem(134, xregs, m_bases, m_disps, a_60);
    let a_62 = xav_gen_sse_mem(135, xregs, m_bases, m_disps, a_61);
    let a_63 = xav_gen_sse_mem(136, xregs, m_bases, m_disps, a_62);
    let a_64 = xav_gen_aluri_ops(vec![137], vec![0, 1, 3, 8, 12, 15], vec![0, 1, 7, 13, 16, 31], a_63);
    let a_65 = xav_push_insts(a_64, 138(0), 138(1), 138(3), 138(7), 138(8), 138(12), 138(15));
    let a_66 = xav_gen_sse_mem(122, xregs, m_bases, m_disps, a_65);
    let a_67 = xav_push_insts(a_66, 123(0, 7, 8), 123(8, 12, 15), 123(15, 0, 12));
    let a_68 = xav_push_insts(a_67, 124(0, 7, 8), 124(12, 15, 0), 124(8, 8, 15));
    let a_69 = xav_push_insts(a_68, 125(0, 7, 8), 125(8, 12, 15), 125(15, 8, 0));
    let a_70 = xav_gen_sse_mem(126, xregs, m_bases, m_disps, a_69);
    let a_71 = xav_gen_sse_mem(127, xregs, m_bases, m_disps, a_70);
    let a_72 = xav_gen_sse_mem(128, xregs, m_bases, m_disps, a_71);
    let a_73 = xav_push_insts(a_72, 129(0, 7, 8), 129(8, 12, 15), 129(15, 0, 12));
    let a_74 = xav_push_insts(a_73, 130(0, 7, 8), 130(12, 15, 0), 130(8, 8, 15));
    let a_75 = xav_push_insts(a_74, 131(0, 7, 8), 131(8, 12, 15), 131(15, 8, 0));
    let a_76 = xav_gen_r5_ops(ccs, a_75);
    let a_77 = xav_push_insts(a_76, 21(), 0(".Lfar"));
    reverse(a_77)
}

/// Build IR for xa-check-enc-sizes covering all 174 active opcodes in 0..176 (adds data pseudos 46..50).
pub fn xav_build_enc_all114_ir() -> Vec<Val> {
    let tail_2: Vec<Val> = vec![
        vec![50],
        vec![46, 123456789],
        vec![47, "_start"],
        vec![48, "hello_alien"],
        vec![49, 13],
        vec![50],
        vec![51]
    ];
    xav_append_fast(xav_build_enc_code_ir(), tail_2)
}

/// Collapse runs of spaces and tabs into single spaces for deterministic objdump comparison.
pub fn xav_collapse_ws_loop(s: String, i: i64, n: i64, prev_sp: bool, acc: XaiStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 32) || (cc == 9)) {
            if al_truthy(prev_sp) {
                xav_collapse_ws_loop(s, al_wrap((i + 1)), n, true, acc)
            } else {
                xav_collapse_ws_loop(s, al_wrap((i + 1)), n, true, cons(" ", acc))
            }
        } else {
            xav_collapse_ws_loop(s, al_wrap((i + 1)), n, None, cons(bytes_byte(cc), acc))
        }
    }
}

/// Trim and normalize internal horizontal whitespace in a disassembled instruction line.
pub fn xav_collapse_ws(s: String) -> String {
    let t1 = xav_trim(s);
    xav_collapse_ws_loop(t1, 0, t1.len(), None, None)
}

/// Truncate a disassembly line at the first occurrence of a delimiter byte (e.g. '#' or '<').
pub fn xav_strip_from_char(s: String, ch_byte: i64) -> String {
    let p = bytes_find_byte(s, 0, ch_byte);
    if (p < 0) {
        s
    } else {
        (&s[0..p] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Extract the resolved hex target address from an objdump '# <hex>' RIP-relative comment.
pub fn xav_extract_comment_addr(raw: String) -> Val {
    let h = bytes_find_byte(raw, 0, 35);
    if (h < 0) {
        None
    } else {
        let after = xav_trim((&raw[al_wrap((h + 1))..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let sp = bytes_find_byte(after, 0, 32);
        let tok = if (sp < 0) {
            after
        } else {
            (&after[0..sp] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        xav_parse_hex(tok)
    }
}

/// Strip objdump comments, symbol tags, extra whitespace, and redundant bare 'rex ' prefixes.
pub fn xav_pre_clean_disasm(raw: String) -> String {
    let s0 = xav_strip_from_char(raw, 35);
    let s1 = xav_strip_from_char(s0, 60);
    let s2 = xav_collapse_ws(s1);
    if al_truthy(xav_str_starts_with_p(s2, "rex ")) {
        (&s2[4..s2.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s2
    }
}

/// Replace [rip+...] / [rip-...] with exact resolved target index TGT#<idx> or offset OFF#<off>!
pub fn xav_norm_rip_expr(s: String, rip_tgt: Val, a2i: XaiIntIntMap, base_addr: Val) -> Val {
    let p0 = string_find(s, "[rip+", 0);
    let p = (if (p0 >= 0) { p0 } else { string_find(s, "[rip-", 0) });
    if (p < 0) {
        (true, s, None)
    } else {
        let rb = bytes_find_byte(s, p, 93);
        if (rb < 0) {
            (None, s, "malformed [rip...] operand")
        } else if rip_tgt.is_none() {
            (None, s, concat("missing resolved target address for RIP-relative insn: ", s))
        } else {
            let rep = if a2i.contains_key(rip_tgt) {
                concat("[rip->TGT#", a2i.get(rip_tgt).to_string(), "]")
            } else {
                concat("[rip->OFF#", (rip_tgt - base_addr).to_string(), "]")
            };
            (true, concat((&s[0..p] /* approximate: byte-string sub, panics off a UTF-8 boundary */), rep, (&s[al_wrap((rb + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), None)
        }
    }
}

/// Canonicalize 32-bit GPR names to 64-bit names when comparing zero-extending mov-u32 encodings.
pub fn xav_reg32_to_64(r: String) -> String {
    if (r == "eax") {
        "rax"
    } else if (r == "ecx") {
        "rcx"
    } else if (r == "edx") {
        "rdx"
    } else if (r == "ebx") {
        "rbx"
    } else if (r == "esp") {
        "rsp"
    } else if (r == "ebp") {
        "rbp"
    } else if (r == "esi") {
        "rsi"
    } else if (r == "edi") {
        "rdi"
    } else if (r == "r8d") {
        "r8"
    } else if (r == "r9d") {
        "r9"
    } else if (r == "r10d") {
        "r10"
    } else if (r == "r11d") {
        "r11"
    } else if (r == "r12d") {
        "r12"
    } else if (r == "r13d") {
        "r13"
    } else if (r == "r14d") {
        "r14"
    } else if (r == "r15d") {
        "r15"
    } else {
        r
    }
}

/// Canonicalize 8-bit GPR names to 64-bit names when comparing short test-imm7 encodings.
pub fn xav_reg8_to_64(r: String) -> String {
    if (r == "al") {
        "rax"
    } else if (r == "cl") {
        "rcx"
    } else if (r == "dl") {
        "rdx"
    } else if (r == "bl") {
        "rbx"
    } else if (r == "spl") {
        "rsp"
    } else if (r == "bpl") {
        "rbp"
    } else if (r == "sil") {
        "rsi"
    } else if (r == "dil") {
        "rdi"
    } else if (r == "r8b") {
        "r8"
    } else if (r == "r9b") {
        "r9"
    } else if (r == "r10b") {
        "r10"
    } else if (r == "r11b") {
        "r11"
    } else if (r == "r12b") {
        "r12"
    } else if (r == "r13b") {
        "r13"
    } else if (r == "r14b") {
        "r14"
    } else if (r == "r15b") {
        "r15"
    } else {
        r
    }
}

/// Return true if a disassembled mnemonic is an x86-64 direct jump, call, or conditional branch.
pub fn xav_is_branch_mnem_p(m: String) -> bool {
    (
        (m == "jmp") ||
        (
            (m == "call") ||
            (
                (m == "je") ||
                (
                    (m == "jne") ||
                    (
                        (m == "jl") ||
                        (
                            (m == "jle") ||
                            (
                                (m == "jg") ||
                                (
                                    (m == "jge") ||
                                    (
                                        (m == "jb") ||
                                        (
                                            (m == "jbe") ||
                                            (
                                                (m == "ja") ||
                                                ((m == "jae") || ((m == "jo") || ((m == "jno") || ((m == "js") || (m == "jns")))))
                                            )
                                        )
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

/// Tight NOP filter: match ONLY genuine NOP encodings (never arbitrary "data16 ..." instructions!)
pub fn xav_is_nop_line_p(s: String) -> bool {
    if (s == "nop") {
        true
    } else {
        al_or(
            xav_str_starts_with_p(s, "nop "),
            || al_or(
                xav_str_starts_with_p(s, "cs nop"),
                || al_or(
                    xav_str_starts_with_p(s, "data16 cs nop"),
                    || al_or(
                        xav_str_starts_with_p(s, "data16 nop"),
                        || ((s == "data16 xchg ax,ax") || (s == "xchg ax,ax"))
                    )
                )
            )
        )
    }
}

/// Canonicalize one objdump Intel-syntax instruction, resolving exact branch and RIP targets to indices.
pub fn xav_norm_disasm_insn(raw: String, a2i: XaiIntIntMap, base_addr: Val) -> Val {
    let rip_tgt = xav_extract_comment_addr(raw);
    let s3 = xav_pre_clean_disasm(raw);
    let s4 = if al_truthy(xav_str_starts_with_p(s3, "movabs ")) {
        concat("mov ", (&s3[7..s3.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s3
    };
    let (ok_r, s5, err_r) = xav_norm_rip_expr(s4, rip_tgt, a2i, base_addr);
    if ok_r.is_none() {
        (None, s5, err_r)
    } else {
        let sp = bytes_find_byte(s5, 0, 32);
        if (sp < 0) {
            (true, s5, None)
        } else {
            let mnem = (&s5[0..sp] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ops = (&s5[al_wrap((sp + 1))..s5.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let cm = bytes_find_byte(ops, 0, 44);
            if (al_truthy(xav_is_branch_mnem_p(mnem)) &&
                al_truthy(xav_all_hex_p(if al_truthy(xav_str_starts_with_p(ops, "0x")) {
                    (&ops[2..ops.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    ops
                }))) {
                let btgt = xav_parse_hex(ops);
                if ((!btgt.is_none()) && a2i.contains_key(btgt)) {
                    (true, concat(mnem, " TGT#", a2i.get(btgt).to_string()), None)
                } else {
                    (None, s5, concat("branch/call target address ", ops, " does not land on an instruction boundary"))
                }
            } else if (((mnem == "shl") || (mnem == "shr") || (mnem == "sar") || (mnem == "ror")) &&
                al_truthy(xav_str_ends_with_p(ops, ",1"))) {
                (true, concat(mnem, " ", (&ops[0..al_wrap((ops.len() - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ",0x1"), None)
            } else if ((mnem == "mov") && (cm > 0)) {
                let lhs = (&ops[0..cm] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let rhs = (&ops[al_wrap((cm + 1))..ops.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if (al_truthy(xav_str_starts_with_p(rhs, "0x")) && (rhs.len() <= 10)) {
                    (true, concat("mov ", xav_reg32_to_64(lhs), ",", rhs), None)
                } else {
                    (true, s5, None)
                }
            } else if ((mnem == "test") && (cm > 0)) {
                let lhs = (&ops[0..cm] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let rhs = (&ops[al_wrap((cm + 1))..ops.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if al_truthy(xav_str_starts_with_p(rhs, "0x")) {
                    let v = xav_parse_hex(rhs);
                    if ((!v.is_none()) && (v >= 0) && (v <= 127)) {
                        (true, concat("test ", xav_reg8_to_64(lhs), ",", rhs), None)
                    } else {
                        (true, s5, None)
                    }
                } else {
                    (true, s5, None)
                }
            } else {
                (true, s5, None)
            }
        }
    }
}

/// Pass 1: collect (addr . body) for non-NOP insns, build addr->next-real-idx map, reject "(bad)"!
pub fn xav_parse_objdump_p1(lines: XaiStrList, cur_idx: i64, base_addr: Val, a2i: XaiIntIntMap, acc: Vec<(i64, String)>) -> Val {
    if lines.is_none() {
        (true, reverse(acc), a2i, base_addr, None)
    } else {
        let ln = head(lines);
        let tab = bytes_find_byte(ln, 0, 9);
        if (tab < 0) {
            xav_parse_objdump_p1(tail(lines), cur_idx, base_addr, a2i, acc)
        } else {
            let pfx = xav_trim((&ln[0..tab] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let plen = pfx.len();
            if ((plen == 0) || (!(al_at(pfx, al_wrap((plen - 1))) == 58))) {
                xav_parse_objdump_p1(tail(lines), cur_idx, base_addr, a2i, acc)
            } else {
                let addr = xav_parse_hex((&pfx[0..al_wrap((plen - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let body = xav_trim((&ln[al_wrap((tab + 1))..ln.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if (addr.is_none() || (body.len() == 0)) {
                    xav_parse_objdump_p1(tail(lines), cur_idx, base_addr, a2i, acc)
                } else if al_truthy(xav_str_contains_p(body, "(bad)")) {
                    (None, None, a2i, base_addr, concat("illegal/bad x86-64 encoding at ", pfx, " ", body))
                } else {
                    let base2 = (if base_addr.is_none() { addr } else { base_addr });
                    let a2i2 = map_put(a2i, addr, cur_idx);
                    let clean = xav_pre_clean_disasm(body);
                    if al_truthy(xav_is_nop_line_p(clean)) {
                        xav_parse_objdump_p1(tail(lines), cur_idx, base2, a2i2, acc)
                    } else {
                        xav_parse_objdump_p1(tail(lines), al_wrap((cur_idx + 1)), base2, a2i2, cons(cons(addr, body), acc))
                    }
                }
            }
        }
    }
}

/// Pass 2: normalize every instruction resolving exact branch & RIP target indices!
pub fn xav_parse_objdump_p2(raw_list: Vec<(i64, String)>, a2i: XaiIntIntMap, base_addr: Val, acc: XaiStrList) -> Val {
    if raw_list.is_none() {
        (true, reverse(acc), None)
    } else {
        let body = tail(head(raw_list));
        let (ok, norm, err) = xav_norm_disasm_insn(body, a2i, base_addr);
        if ok.is_none() {
            (None, None, err)
        } else {
            xav_parse_objdump_p2(tail(raw_list), a2i, base_addr, cons(norm, acc))
        }
    }
}

/// Parse objdump output into normalized instruction list with exact branch/RIP target verification!
/// Returns (values ok-p norm-insts err-msg)
pub fn xav_parse_objdump(lines: XaiStrList) -> Val {
    let (ok1, raw_list, a2i, base_addr, err1) = xav_parse_objdump_p1(lines, 0, None, HashMap::new(), None);
    if ok1.is_none() {
        (None, None, err1)
    } else {
        xav_parse_objdump_p2(raw_list, a2i, base_addr, None)
    }
}

/// Compare normalized direct-ELF64 and GNU-as disassembly streams 1-to-1 and report the first divergence.
pub fn xav_cmp_disasm_loop(xs: XaiStrList, ys: XaiStrList, idx: i64) -> Val {
    if (xs.is_none() && ys.is_none()) {
        (true, idx, None)
    } else if (xs.is_none() || ys.is_none()) {
        (None, idx, concat("instruction count mismatch at #", idx.to_string(), " (ELF=", (if xs.is_none() { "<EOF>" } else { head(xs) }), ", GAS=", (if ys.is_none() { "<EOF>" } else { head(ys) }), ")"))
    } else if (!(head(xs) == head(ys))) {
        (None, idx, concat("disassembly mismatch at #", idx.to_string(), ": ELF='", head(xs), "' vs GAS='", head(ys), "'"))
    } else {
        xav_cmp_disasm_loop(tail(xs), tail(ys), al_wrap((idx + 1)))
    }
}

/// Disassemble an ELF64 binary (handles sectionless Alien ELF64 via PT_LOAD[0] p_filesz!)
// !caps: (!fs-ro !exec)
pub fn xav_disasm_elf(objdump: String, elf_path: String) -> Val {
    xav_bind_ok(xav_fail3, (ok1(out1)(
        xav_run_cmd(vec![objdump, "-d", "-M", "intel", "--no-show-raw-insn", elf_path], "objdump ELF"),
        out1
    ))((pok1(ins1, err1))(xav_parse_objdump(xav_split_lines(out1)))), if (!ins1.is_none()) {
        (true, ins1, None)
    } else {
        {
            let raw = read_file(elf_path);
            let rlen = raw.len();
            if (rlen < 176) {
                (None, None, "ELF binary smaller than 176 bytes")
            } else {
                let code_end = bytes_u64_at(raw, 96);
                if ((code_end < 176) || (code_end > rlen)) {
                    (None, None, concat("invalid ELF PT_LOAD[0] filesz=", code_end.to_string()))
                } else {
                    xav_bind_ok(xav_fail3, (ok2(out2)(
                        xav_run_cmd(vec![
                            objdump,
                            "-D",
                            "-b",
                            "binary",
                            "-m",
                            "i386:x86-64",
                            "-M",
                            "intel",
                            "--no-show-raw-insn",
                            "--start-address=176",
                            concat("--stop-address=", code_end.to_string()),
                            elf_path
                        ], "objdump binary ELF"),
                        out2
                    ))(), xav_parse_objdump(xav_split_lines(out2)))
                }
            }
        }
    })
}

/// Full Part B encoder cross-checker
/// Returns (values ok-p summary-msg)
/// Fallback encoder gate returning (values ok msg skip-line) without stdout I/O so workers never interleave output.
// !caps: (!fs !exec)
pub fn xav_run_check_sizes_only_quiet(comp: String, td: String) -> Val {
    let p_all = xav_path_join(td, "enc_all114.ir");
    let skip_msg = "[SKIP] encoder ELF64-vs-objdump (and GAS) cross-check: objdump not found";
    write_file(p_all, xav_fmt_ir_loop(xav_build_enc_all114_ir(), None));
    let (ok_sz, out_sz) = xav_run_cmd(vec![comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", p_all], "xa-check-enc-sizes");
    if ok_sz.is_none() {
        (None, out_sz, skip_msg)
    } else {
        let s_sz = xav_trim(out_sz);
        if (!(al_truthy(xav_str_contains_p(s_sz, "OK:")))) {
            (None, concat("xa-check-enc-sizes did not report OK:<N>: ", s_sz), skip_msg)
        } else {
            (true, concat("sizes=", s_sz, " elf_vs_gas=SKIPPED(objdump not found)"), skip_msg)
        }
    }
}

/// Fallback encoder gate when objdump is unavailable: verify exact instruction size predictions via xa-check-enc-sizes.
// !caps: (!io !fs !exec)
pub fn xav_run_check_sizes_only(comp: String, td: String) -> Val {
    let (ok, msg, skip_msg) = xav_run_check_sizes_only_quiet(comp, td);
    if (!skip_msg.is_none()) {
        print(skip_msg);
    }
    (ok, msg)
}

/// Part B encoder cross-checker returning (values ok msg skip-line) for race-free worker execution.
// !caps: (!fs !exec)
pub fn xav_run_check_encoder_quiet(comp: String, td: String) -> Val {
    let objdump = xav_resolve_tool("objdump");
    let gas = xav_resolve_tool("as");
    if objdump.is_none() {
        xav_run_check_sizes_only_quiet(comp, td)
    } else {
        let ir114 = xav_build_enc_all114_ir();
        let ircode = xav_build_enc_code_ir();
        let p_all = xav_path_join(td, "enc_all114.ir");
        let p_code = xav_path_join(td, "enc_code.ir");
        let p_elf = xav_path_join(td, "enc_direct.elf");
        let p_gas = xav_path_join(td, "enc_gas.s");
        let p_obj = xav_path_join(td, "enc_gas.o");
        write_file(p_all, xav_fmt_ir_loop(ir114, None));
        write_file(p_code, xav_fmt_ir_loop(ircode, None));
        let (ok_sz, out_sz) = xav_run_cmd(vec![comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", p_all], "xa-check-enc-sizes");
        if ok_sz.is_none() {
            (None, out_sz, None)
        } else {
            let s_sz = xav_trim(out_sz);
            if (!(al_truthy(xav_str_contains_p(s_sz, "OK:")))) {
                (None, concat("xa-check-enc-sizes did not report OK:<N>: ", s_sz), None)
            } else {
                let (ok_elf, out_elf) = xav_run_cmd(vec![comp, "--call", "xa-assemble-raw-ir-elf", "--aln-file-arg", p_code, "--out-elf", p_elf], "xa-assemble-raw-ir-elf");
                if ok_elf.is_none() {
                    (None, out_elf, None)
                } else {
                    let (ok_de, elf_ins, err_de) = xav_disasm_elf(objdump, p_elf);
                    if ok_de.is_none() {
                        (None, err_de, None)
                    } else {
                        let n_elf = xav_list_len(elf_ins);
                        if (n_elf == 0) {
                            (None, "ELF disassembly produced 0 instructions", None)
                        } else if gas.is_none() {
                            (true, concat("sizes=", s_sz, " elf_insns=", n_elf.to_string(), " elf_vs_gas=SKIPPED(as not found)"), "[SKIP] encoder ELF64-vs-GAS cross-check: as not found")
                        } else {
                            let (ok_g, out_g) = xav_run_cmd(vec![comp, "--call", "xa-emit-raw-ir-gas-to", "--aln-file-arg", p_code, "--arg", p_gas], "xa-emit-raw-ir-gas-to");
                            if ok_g.is_none() {
                                (None, out_g, None)
                            } else {
                                let (ok_as, out_as) = xav_run_cmd(vec![gas, "--64", p_gas, "-o", p_obj], "gnu-as");
                                if ok_as.is_none() {
                                    (None, out_as, None)
                                } else {
                                    let (ok_dg, out_dg) = xav_run_cmd(vec![objdump, "-d", "-M", "intel", "--no-show-raw-insn", p_obj], "objdump GAS .o");
                                    if ok_dg.is_none() {
                                        (None, out_dg, None)
                                    } else {
                                        let (pok_g, gas_ins, err_g) = xav_parse_objdump(xav_split_lines(out_dg));
                                        if pok_g.is_none() {
                                            (None, err_g, None)
                                        } else {
                                            let (ok_cmp, cnt, cerr) = xav_cmp_disasm_loop(elf_ins, gas_ins, 0);
                                            if ok_cmp.is_none() {
                                                (None, cerr, None)
                                            } else {
                                                (true, concat("sizes=", s_sz, " elf_vs_gas=", cnt.to_string(), "/", cnt.to_string(), " exact_match=100%"), None)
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

/// Part B driver: verify opcode size predictions, direct ELF64 disassembly, and 1-to-1 ELF64 vs GNU-as parity.
// !caps: (!io !fs !exec)
pub fn xav_run_check_encoder(comp: String, td: String) -> Val {
    let (ok, msg, skip_msg) = xav_run_check_encoder_quiet(comp, td);
    if (!skip_msg.is_none()) {
        print(skip_msg);
    }
    (ok, msg)
}

/// Return the built-in suite of fault-injection IR cases that the CFG/GC/clobber verifier must reject.
pub fn xav_negative_tests() -> Val {
    vec![
        xav_neg_case("neg-stack-unbalanced", None, vec![0, "xfn_neg1"], vec![10, 7, 0], vec![5, "e", ".L1"], vec![18, 0], vec![0, ".L1"], vec![21]),
        xav_neg_case("neg-stack-ret-non0", None, vec![0, "xfn_neg2"], vec![18, 0], vec![21]),
        xav_neg_case("neg-leaf-clobber-rbx", None, vec![0, "xfn_neg3"], vec![4, 3, 8], vec![21]),
        xav_neg_case("neg-framed-missing-r14-restore", None, vec![0, "xfn_neg4"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![4, 14, 16], vec![2, 15, 5, -32], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_framed("neg-float-in-gc-slot", None, "xfn_neg5", 4, vec![20, 7], vec![92, 0, 7], vec![96, 5, -40, 0]),
        xav_neg_framed("neg-raw-gpr-in-gc-slot-at-call", None, "xfn_neg6", 4, vec![20, 7], vec![92, 0, 7], vec![93, 0, 0], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-load32-raw-in-gc-slot-at-call", None, "xfn_neg6b", 4, vec![20, 7], vec![135, 0, 7, 0], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-ror32-raw-in-gc-slot-at-call", None, "xfn_neg6c", 4, vec![20, 7], vec![4, 0, 8], vec![137, 0, 3], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-bswap32-raw-in-gc-slot-at-call", None, "xfn_neg6d", 4, vec![20, 7], vec![4, 0, 8], vec![138, 0], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-store32-taints-gc-slot-at-call", None, "xfn_neg6e", 4, vec![20, 7], vec![4, 0, 8], vec![3, 5, -40, 0], vec![136, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-noalloc-calls-alloc", true, "xfn_neg7", 0, vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_case("neg-caller-saved-r9-clobber", None, vec![0, "xfn_foo"], vec![4, 0, 8], vec![21], vec![0, "xfn_neg8"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![4, 9, 8], vec![9, "xfn_foo"], vec![23, 0, 9], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-caller-saved-xmm12-clobber", None, vec![0, "xfn_foo"], vec![4, 0, 8], vec![21], vec![0, "xfn_neg9"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![92, 12, 7], vec![9, "xfn_foo"], vec![92, 0, 0], vec![86, 0, 12], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-sib-idx-rsp", None, vec![0, "xfn_neg10"], vec![44, 0, 3, 4], vec![21]),
        xav_neg_framed("neg-write-retaddr", None, "xfn_neg11", 3, vec![4, 0, 0], vec![3, 5, 8, 0]),
        xav_neg_framed("neg-c1-sandbox-tick-dead", None, "xfn_neg12", 3, vec![9, "rt_sandbox_tick"], vec![4, 13, 0]),
        xav_neg_case("neg-c2-leaf-rbp-clobber", None, vec![0, "xfn_neg13"], vec![4, 5, 8], vec![21]),
        xav_neg_case("neg-c2-unsaved-rbx-restore", None, vec![0, "xfn_neg14"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 0], vec![18, 14], vec![18, 15], vec![4, 3, 16], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-c2-push-before-rbp", None, vec![0, "xfn_neg15"], vec![18, 0], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-c3-pre-prodone-retaddr", None, vec![0, "xfn_neg16"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![4, 0, 0], vec![3, 5, 8, 0], vec![18, 15], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_framed("neg-c3-sib-retaddr", None, "xfn_neg17", 3, vec![4, 1, 1], vec![4, 0, 0], vec![45, 5, 1, 0]),
        xav_neg_framed("neg-c3-rsp-retaddr", None, "xfn_neg18", 3, vec![4, 0, 0], vec![3, 4, 40, 0]),
        xav_neg_framed("neg-c3-32b-overflow", None, "xfn_neg19", 3, vec![12, 4, 8], vec![113, 0, 0, 0], vec![107, 5, -40, 0]),
        xav_neg_framed("neg-c4-nslots-too-big", None, "xfn_neg20", 100, vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-c4-push-raw-gc", None, "xfn_neg21", 4, vec![92, 0, 7], vec![93, 0, 0], vec![18, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-c4-launder-raw-add", None, "xfn_neg22", 4, vec![20, 7], vec![92, 0, 7], vec![93, 0, 0], vec![11, 0, 1], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_case("neg-c5-noalloc-gap", true, vec![0, "xfn_neg23"], vec![18, 5], vec![1, 5, 4], vec![4, 0, 0], vec![20, 0], vec![18, 3], vec![18, 14], vec![18, 15], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-c6-fallthrough-eof", None, vec![0, "xfn_neg24"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![4, 0, 8]),
        xav_neg_case("neg-c6-call-dead-label", None, vec![0, "xfn_victim"], vec![4, 0, 8], vec![21], vec![0, ".Lsecret"], vec![4, 13, 0], vec![21], vec![0, "xfn_neg25"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![9, ".Lsecret"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_framed("neg-h1-axpy-xmm8", None, "xfn_neg26", 3, vec![92, 8, 7], vec![9, "rt_b_f64_vec_axpy"], vec![92, 0, 0], vec![86, 0, 8]),
        xav_neg_case("neg-h2-user-call-rdx", None, vec![0, "xfn_foo"], vec![4, 0, 8], vec![21], vec![0, "xfn_neg27"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![4, 2, 16], vec![9, "xfn_foo"], vec![23, 0, 2], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-h3-r12-rewind", None, vec![0, "xfn_neg28"], vec![12, 12, 65536], vec![21]),
        xav_neg_framed("neg-h3-r12-stale-gc", None, "xfn_neg29", 3, vec![1, 3, 12], vec![11, 3, 16], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![1, 12, 3]),
        xav_neg_case("neg-f1-unframed-gc-call", None, vec![0, "xfn_neg30"], vec![12, 4, 8], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![11, 4, 8], vec![21]),
        xav_neg_case("neg-f1-f64-at-call", true, vec![0, "xfn_neg31$f64"], vec![12, 4, 8], vec![9, "rt_b_at"], vec![11, 4, 8], vec![21]),
        xav_neg_framed("neg-f2-rt-at-xmm0", None, "xfn_neg32", 3, vec![92, 0, 7], vec![9, "rt_b_at"], vec![86, 0, 0]),
        xav_neg_framed("neg-f3-raw-imm-gc-slot", None, "xfn_neg33", 4, vec![20, 7], vec![4, 0, 5], vec![3, 5, -40, 0], vec![9, "rt_gc"]),
        xav_neg_framed("neg-f3-push-pop-raw-rbx", None, "xfn_neg34", 4, vec![20, 7], vec![36, 3, 1], vec![18, 3], vec![19, 3], vec![9, "rt_gc"]),
        xav_neg_framed("neg-f3-syscall-raw-gc", None, "xfn_neg35", 4, vec![20, 7], vec![4, 0, 24], vec![53], vec![3, 5, -40, 0], vec![9, "rt_gc"]),
        xav_neg_case("neg-f4-rt-gadget-lbl", None, vec![0, "xfn_neg36"], vec![4, 0, 8], vec![21], vec![0, "rt_evil"], vec![4, 13, 0], vec![21]),
        xav_neg_case("neg-f4-empty-jtbl-spoof", None, vec![0, "xfn_neg37"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![15, 10, "xfn_other.Lctbl_0"], vec![44, 0, 10, 1], vec![60, 0]),
        xav_neg_framed("neg-f3-lea-r10-raw", None, "xfn_neg38", 4, vec![20, 7], vec![36, 10, 3], vec![14, 3, 10, 1], vec![9, "rt_gc"]),
        xav_neg_framed("neg-f3-imul-raw-imm", None, "xfn_neg39", 4, vec![20, 7], vec![4, 0, 13], vec![4, 1, 5], vec![36, 0, 3], vec![37, 0, 1], vec![3, 5, -40, 0], vec![9, "rt_gc"]),
        xav_neg_framed("neg-map-keys-xmm-clobber", None, "xfn_neg40", 3, vec![92, 0, 7], vec![9, "rt_b_map_keys"], vec![86, 0, 0]),
        xav_neg_case("neg-r5-8-push-r15", None, vec![0, "xfn_clobber_r15_via_push"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![11, 4, 8], vec![4, 0, 7992], vec![18, 0], vec![4, 15, 0], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-r5-8-nslots-smash", None, vec![0, "xfn_smash_nslots"], vec![18, 5], vec![1, 5, 4], vec![20, 4], vec![18, 3], vec![18, 14], vec![18, 15], vec![20, 7], vec![11, 4, 40], vec![20, 999999], vec![12, 4, 24], vec![20, 7], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_framed("neg-r5-8-pop-protected", None, "xfn_pop_prot", 3, vec![19, 0], vec![18, 0]),
        xav_neg_framed("neg-r5-9-corrupt-gc-ptr", None, "xfn_corrupt_gc_ptr", 4, vec![20, 7], vec![4, 0, 0], vec![11, 0, 1], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_case("neg-r5-9-codeptr-gc", None, vec![0, "xfn_other"], vec![4, 0, 0], vec![21], vec![0, "xfn_codeptr_gc"], vec![18, 5], vec![1, 5, 4], vec![20, 4], vec![18, 3], vec![18, 14], vec![18, 15], vec![20, 7], vec![15, 0, "xfn_other"], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-r5-9-codeptr-add4-gc", None, vec![0, "xfn_other2"], vec![4, 0, 0], vec![21], vec![0, "xfn_codeptr_add4_gc"], vec![18, 5], vec![1, 5, 4], vec![20, 4], vec![18, 3], vec![18, 14], vec![18, 15], vec![20, 7], vec![15, 0, "xfn_other2"], vec![11, 0, 4], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_framed("neg-r5-9-lea-rm-forge-gc", None, "xfn_lea_rm_forge", 4, vec![20, 7], vec![4, 0, 0], vec![14, 0, 0, 1], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_case("neg-rev-h1-epilogue-add-rsp-rbp", None, vec![0, "xfn_rev_h1a"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![11, 4, 8], vec![4, 0, 0], vec![18, 0], vec![19, 5], vec![21]),
        xav_neg_case("neg-rev-h1-preframe-pop-rbp", None, vec![0, "xfn_rev_h1b"], vec![18, 5], vec![19, 0], vec![18, 0], vec![19, 5], vec![21]),
        xav_neg_case("neg-rev-h2-incomplete-pro-pushi", None, vec![0, "xfn_rev_h2a"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![20, 1], vec![18, 14], vec![18, 15], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_case("neg-rev-h2-incomplete-pro-raw-push", None, vec![0, "xfn_rev_h2b"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 0], vec![18, 15], vec![2, 15, 5, -32], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_framed("neg-rev-h3-and-ri-tag-forge", None, "xfn_rev_h3a", 4, vec![20, 7], vec![4, 0, 7], vec![31, 0, 1], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-rev-h3-not-r-tag-forge", None, "xfn_rev_h3b", 4, vec![20, 7], vec![4, 0, 8], vec![62, 0], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-rev-h3-neg-nil-tag-forge", None, "xfn_rev_h3c", 4, vec![20, 7], vec![4, 0, 7], vec![61, 0], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-rev-h3-sub-rr-nil-tag-forge", None, "xfn_rev_h3d", 4, vec![20, 7], vec![4, 0, 8], vec![4, 1, 7], vec![24, 0, 1], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_case("neg-rev-m2-xstr-code-fn", None, vec![0, "xstr_fake_code"], vec![4, 0, 0], vec![21], vec![0, "xfn_rev_m2a"], vec![18, 5], vec![1, 5, 4], vec![20, 4], vec![18, 3], vec![18, 14], vec![18, 15], vec![20, 7], vec![15, 0, "xstr_fake_code"], vec![11, 0, 2], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_neg_framed("neg-rev-m2-xstr-local-lbl", None, "xfn_rev_m2b", 4, vec![20, 7], vec![0, "xstr_local_code"], vec![15, 0, "xstr_local_code"], vec![11, 0, 2], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-gcd-count-covers-uninit", None, "xfn_neggcd1", 3, vec![12, 4, 16], vec![142, 5, -8, 4], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-gcd-count-covers-stale", None, "xfn_neggcd2", 3, vec![12, 4, 16], vec![4, 0, 8], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![142, 5, -8, 4], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-gcd-count-below-roots", None, "xfn_neggcd3", 3, vec![12, 4, 16], vec![142, 5, -8, 2]),
        xav_neg_framed("neg-gcd-count-exceeds-frame", None, "xfn_neggcd4", 3, vec![142, 5, -8, 4]),
        xav_neg_framed("neg-gcd-live-slot-uncounted", None, "xfn_neggcd5", 3, vec![12, 4, 16], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 0, 5, -40]),
        xav_neg_framed("neg-gcd-read-never-written", None, "xfn_neggcd6", 3, vec![12, 4, 16], vec![2, 0, 5, -40]),
        xav_neg_framed("neg-gcd-merge-raw-in-scanned-slot", None, "xfn_neggcd7", 3, vec![12, 4, 16], vec![142, 5, -40, 7], vec![10, 7, 0], vec![5, "e", ".Lgcd7"], vec![142, 5, -8, 4], vec![0, ".Lgcd7"], vec![4, 0, 1], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-gcd-staged-outside-window", None, "xfn_neggcd8", 3, vec![12, 4, 16], vec![142, 5, -40, 7], vec![142, 5, -48, 7], vec![14, 6, 5, -48], vec![4, 7, 2], vec![9, "rt_b_list"]),
        xav_neg_framed("neg-gcd-count-above-limit", None, "xfn_neggcd9", 3, vec![12, 4, 512], vec![142, 5, -8, 55]),
        xav_neg_framed("neg-gcd-count-covers-raw-float", None, "xfn_neggcd10", 3, vec![12, 4, 16], vec![92, 0, 7], vec![96, 4, 8, 0], vec![142, 5, -8, 4], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-gcd-movss-uninit-read", None, "xfn_neggcd11", 3, vec![12, 4, 16], vec![92, 0, 7], vec![115, 4, 8, 0], vec![2, 0, 5, -40]),
        xav_neg_framed("neg-gcd-unaligned-movsd-uninit-read", None, "xfn_neggcd12", 3, vec![12, 4, 16], vec![92, 0, 7], vec![96, 5, -44, 0], vec![2, 0, 5, -48]),
        xav_neg_framed("neg-gcd-stale-movss-launder", None, "xfn_neggcd13", 3, vec![12, 4, 16], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![3, 5, -48, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![92, 0, 0], vec![115, 5, -48, 0], vec![2, 1, 5, -48]),
        xav_neg_framed("neg-gcd-partial-gpr-below-window", None, "xfn_neggcd14", 3, vec![12, 4, 16], vec![4, 0, 8], vec![3, 5, -40, 0], vec![4, 1, 12345], vec![136, 5, -40, 1], vec![142, 5, -8, 4], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-gcd-unaligned-gpr-below-window", None, "xfn_neggcd15", 3, vec![12, 4, 16], vec![4, 0, 8], vec![3, 5, -40, 0], vec![3, 5, -48, 0], vec![4, 1, 12345], vec![3, 5, -44, 1], vec![142, 5, -8, 5], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-n20-or-clobbered-alias", None, "xfn_negn20a", 4, vec![20, 7], vec![4, 0, 8], vec![4, 6, 8], vec![1, 7, 0], vec![4, 7, 7], vec![25, 0, 6], vec![13, 0, 7], vec![5, "ne", "rt_err_not_num"], vec![1, 0, 7], vec![23, 0, 6], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-n20-add-not-or-guard", None, "xfn_negn20b", 4, vec![20, 7], vec![4, 0, 7], vec![4, 6, 8], vec![1, 7, 0], vec![23, 0, 6], vec![13, 0, 7], vec![5, "ne", "rt_err_not_num"], vec![1, 0, 7], vec![23, 0, 6], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-n20-wrong-edge-je", None, "xfn_negn20c", 4, vec![20, 7], vec![4, 0, 7], vec![4, 6, 8], vec![1, 7, 0], vec![25, 0, 6], vec![13, 0, 7], vec![5, "e", ".Ln20c_ok"], vec![1, 0, 7], vec![23, 0, 6], vec![3, 5, -40, 0], vec![0, ".Ln20c_ok"], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"]),
        xav_neg_framed("neg-n20-test-mask6-incomplete", None, "xfn_negn20d", 4, vec![20, 7], vec![4, 0, 7], vec![4, 6, 8], vec![1, 7, 0], vec![25, 0, 6], vec![13, 0, 6], vec![5, "ne", "rt_err_not_num"], vec![1, 0, 7], vec![23, 0, 6], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"])
    ]
}

/// Run a suite of negative fault-injection cases through a checked verifier callback, failing if any is accepted.
// !caps: !io
pub fn xav_run_neg_cases(tests: XaiNegCaseList, cnt: i64, verbose: Val, fail_pfx: String, check_fn: XaiNegChecker) -> Val {
    if tests.is_none() {
        (true, cnt, None)
    } else {
        let tc = head(tests);
        let tname = head(tc);
        let res = check_fn(tail(tc));
        if al_truthy(head(res)) {
            (None, cnt, concat(fail_pfx, tname))
        } else {
            if al_truthy(verbose) {
                print(concat("  [OK-REJECT] ", tname, " -> ", tail(res)));
            }
            xav_run_neg_cases(tail(tests), al_wrap((cnt + 1)), verbose, fail_pfx, check_fn)
        }
    }
}

/// Run legacy IR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
pub fn xav_run_neg_tests_rt_loop(tests: XaiNegCaseList, rt_tbls: Vec<Val>, cnt: i64, verbose: Val, logs_rev: XaiStrList) -> Val {
    if tests.is_none() {
        (true, cnt, reverse(logs_rev), None)
    } else {
        let tc = head(tests);
        let name = head(tc);
        let forms = tail(tc);
        let (ok, msg, _nf, _ni) = xav_verify_ir_forms_rt(forms, rt_tbls);
        if al_truthy(ok) {
            (None, cnt, reverse(logs_rev), concat("negative test FAILED to reject: ", name))
        } else {
            let nlogs = if al_truthy(verbose) {
                cons(concat("  [REJECT OK] ", name, ": ", msg), logs_rev)
            } else {
                logs_rev
            };
            xav_run_neg_tests_rt_loop(tail(tests), rt_tbls, al_wrap((cnt + 1)), verbose, nlogs)
        }
    }
}

/// Print a list of buffered diagnostic lines in canonical order.
// !caps: !io
pub fn xav_print_lines(lines: XaiStrList) -> Val {
    if lines.is_none() {
        None
    } else {
        print(head(lines));
        xav_print_lines(tail(lines))
    }
}

/// Run all legacy IR negative fault-injection tests via the shared checked negative-case runner.
// !caps: !io
pub fn xav_run_neg_tests_loop(tests: XaiNegCaseList, cnt: i64, verbose: Val) -> Val {
    let (ok, ncnt, logs, err) = xav_run_neg_tests_rt_loop(tests, xav_make_rt_tables(), cnt, verbose, None);
    xav_print_lines(logs);
    (ok, ncnt, err)
}

/// Return the 4 real Alien programs verified at both -O1 and -O2 during --self-test.
pub fn xav_self_test_targets() -> XaiStrPairList {
    vec![
        cons("verif_targets", "bench/verify/verif_targets.aln"),
        cons("mini_alien", "bench/mini_alien.aln"),
        cons("xa_fuzz", "tools/xa_fuzz.aln"),
        cons("xa_stdlib", "src/xa_stdlib.aln")
    ]
}

/// Dump and verify -O1 and -O2 live IR for each positive self-test target program.
// !caps: (!io !fs-ro !exec)
pub fn xav_run_pos_targets_loop(targets: XaiStrPairList, comp: String, td: String, tot_fns: i64, tot_insts: i64, verbose: Val) -> Val {
    if targets.is_none() {
        (true, tot_fns, tot_insts, None)
    } else {
        let ent = head(targets);
        let tag = head(ent);
        let path = tail(ent);
        if (!al_truthy(xav_file_exists_p(path))) {
            (None, tot_fns, tot_insts, concat("self-test target missing: ", path))
        } else {
            let (ok1, msg1, nf1, ni1) = xav_verify_lisp_opt(comp, path, td, concat(tag, "_o1"), None);
            if ok1.is_none() {
                (None, tot_fns, tot_insts, concat(path, " (-O1): ", msg1))
            } else {
                if al_truthy(verbose) {
                    print(concat("  [OK] ", path, " -O1: fns=", nf1.to_string(), " insts=", ni1.to_string()));
                }
                let (ok2, msg2, nf2, ni2) = xav_verify_lisp_opt(comp, path, td, concat(tag, "_o2"), true);
                if ok2.is_none() {
                    (None, tot_fns, tot_insts, concat(path, " (-O2): ", msg2))
                } else {
                    if al_truthy(verbose) {
                        print(concat("  [OK] ", path, " -O2: fns=", nf2.to_string(), " insts=", ni2.to_string()));
                    }
                    xav_run_pos_targets_loop(tail(targets), comp, td, al_wrap((tot_fns + al_wrap((nf1 + nf2)))), al_wrap((tot_insts + al_wrap((ni1 + ni2)))), verbose)
                }
            }
        }
    }
}

/// Write the rt_cmp_i regression source file into `td` and return its path.
// !caps: !fs
pub fn xav_write_cmp_i_reg(td: String) -> String {
    let lp = concat(td, "/reg_cmp_i.aln");
    let _w = write_file(
        lp,
        concat("(def leaf-le (a b) (<= a b))\n", "(def leaf-ge (a b) (>= a b))\n", "(def- f64-branch-priv ((x f64) a b) -> f64 (if (<= a b) x (f64+ x (f64 1))))\n", "(def f64-branch ((x f64) a b) -> f64 (f64-branch-priv x a b))\n")
    );
    lp
}

/// Write the N-20 `-O2` inlined `(nth K xs)` + fixnum-guard regression source file into `td` and return its path.
// !caps: !fs
pub fn xav_write_n20_reg(td: String) -> String {
    let lp = concat(td, "/reg_n20.aln");
    let _w = write_file(
        lp,
        concat("(def comb ((i i64) (n i64) (acc i64)) -> i64\n", "  (if (>= i n)\n", "    acc\n", "    (let ((xs (list 0 i)))\n", "      (comb (+ i 1) n (+ acc (+ (+ (+ i i) (+ (nth 1 xs) i)) (+ (+ i i) (+ i i))))))))\n", "(def add-nth ((xs (list i64)) (x i64)) -> i64\n", "  (let ((s (+ (nth 1 xs) x))) (+ s (length xs))))\n", "(def main () (list (comb 0 5 0) (add-nth (list 10 20) 5)))\n")
    );
    lp
}

/// Write the N-22 AIR multi-value `(return-val (values ...))` regression source file into `td` and return its path.
// !caps: !fs
pub fn xav_write_n22_reg(td: String) -> String {
    let lp = concat(td, "/reg_n22.aln");
    let _w = write_file(
        lp,
        concat("(def throw2 () (return-val (values 10 20)))\n", "(def throw3 () (return-val (values 10 20 30)))\n", "(def throw8 () (return-val (values 1 2 3 4 5 6 7 8)))\n", "(def throw-loop ((i i64) (n i64))\n", "  (if (>= i n)\n", "    (return-val (values i (+ i 1) (+ i 2)))\n", "    (if (= i 3)\n", "      (return-val (values 100 200))\n", "      (throw-loop (+ i 1) n))))\n", "(def throw-arena ((x i64))\n", "  (with-arena\n", "    (let ((xs (list x (+ x 1))))\n", "      (return-val (values (car xs) (car (cdr xs)))))))\n", "(def main ()\n", "  (list\n", "    (mv-let (a b) (catch-return (throw2)) (list a b))\n", "    (mv-let (a b c) (catch-return (throw3)) (list a b c))\n", "    (mv-let (a b c d e f g h) (catch-return (throw8)) (list a b c d e f g h))\n", "    (mv-let (a b) (catch-return (throw-loop 0 5)) (list a b))\n", "    (mv-let (a b c) (catch-return (throw-loop 4 6)) (list a b c))\n", "    (mv-let (a b) (catch-return (throw-arena 41)) (list a b))))\n")
    );
    lp
}

/// Regression check ensuring rt_cmp_i register-preservation paths verify cleanly at -O1 and -O2.
// !caps: (!io !fs !exec)
pub fn xav_run_cmp_i_reg(comp: String, td: String) -> Val {
    let lp = xav_write_cmp_i_reg(td);
    let (ok1, m1, nf1, ni1) = xav_verify_lisp_opt(comp, lp, td, "reg_cmp_i_o1", None);
    if ok1.is_none() {
        (None, concat("reg_cmp_i -O1: ", m1), 0, 0)
    } else {
        let (ok2, m2, nf2, ni2) = xav_verify_lisp_opt(comp, lp, td, "reg_cmp_i_o2", true);
        if ok2.is_none() {
            (None, concat("reg_cmp_i -O2: ", m2), 0, 0)
        } else {
            (true, "OK", al_wrap((nf1 + nf2)), al_wrap((ni1 + ni2)))
        }
    }
}

/// Normalize symbol/string identifier to lowercase string (nil for non-ident)
pub fn xav_air_id(x: Val) -> Val {
    if symbolp(x) {
        x.to_string()
    } else if stringp(x) {
        string_downcase(x)
    } else {
        None
    }
}

/// Recognized AIR block terminators
pub fn xav_air_term_op_p(op: Val) -> bool {
    (
        stringp(op) &&
        (
            (op == "jump") ||
            (
                (op == "br") ||
                (
                    (op == "switch") ||
                    (
                        (op == "ret") ||
                        (
                            (op == "tailcall") ||
                            (
                                (op == "tailcall.u") ||
                                (
                                    (op == "tailcall.clo") ||
                                    ((op == "tailcall.rt") || ((op == "h.catch-ret") || ((op == "trap") || (op == "unreachable"))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Tail clauses emitted at end of instructions / terminators by xa-air-print-mod
pub fn xav_air_tail_clause_p(x: Val) -> bool {
    if pairp(x) {
        {
            let h = xav_air_id(head(x));
            (
                (!h.is_none()) &&
                (
                    (h == "facts") ||
                    (
                        (h == "src") ||
                        (
                            (h == "ord") ||
                            ((h == "reuse") || ((h == "cap") || ((h == "eff") || ((h == "attr") || (h == "attrs")))))
                        )
                    )
                )
            )
        }
    } else {
        None
    }
}

/// Verify every element of a list of AIR clauses or subforms is either atomic or a proper list.
pub fn xav_air_clauses_proper_p(cls: Val) -> bool {
    if cls.is_none() {
        true
    } else if (!pairp(cls)) {
        None
    } else if (pairp(head(cls)) && (xav_list_len(head(cls)) < 0)) {
        None
    } else {
        xav_air_clauses_proper_p(tail(cls))
    }
}

/// Strip trailing (facts ...) / (src ...) / (attr ...) clauses, returning (values ok-p core-args clauses err).
pub fn xav_air_split_clauses_loop(xs: Val, args: Vec<Val>, cls: Vec<Val>) -> Val {
    if xs.is_none() {
        (true, reverse(args), reverse(cls), None)
    } else if (!pairp(xs)) {
        (None, None, None, "malformed AIR instruction (dotted tail)")
    } else {
        let x = head(xs);
        if al_truthy(xav_air_tail_clause_p(x)) {
            if ((xav_list_len(x) < 1) || (!al_truthy(xav_air_clauses_proper_p(tail(x))))) {
                (None, None, None, "malformed AIR tail clause (dotted tail)")
            } else {
                xav_air_split_clauses_loop(tail(xs), args, cons(x, cls))
            }
        } else if (pairp(x) &&
            ((xav_air_id(head(x)) == "blk") || (xav_air_id(head(x)) == "default")) &&
            (xav_list_len(x) < 2)) {
            (None, None, None, "malformed AIR block/default operand (dotted tail)")
        } else {
            xav_air_split_clauses_loop(tail(xs), cons(x, args), cls)
        }
    }
}

/// Check whether clause list contains (attr key val) or bare key inside (attrs ...).
pub fn xav_air_clauses_has_attr_p(cls: Val, key: String) -> bool {
    if (!pairp(cls)) {
        None
    } else {
        let c = head(cls);
        let h = (if pairp(c) { xav_air_id(head(c)) } else { None });
        if ((h == "attr") && pairp(tail(c)) && (xav_air_id(nth(1, c)) == key)) {
            if pairp(tail(tail(c))) {
                (!(nth(2, c)).is_none())
            } else {
                true
            }
        } else if ((h == "attrs") && pairp(tail(c))) {
            if al_truthy(xav_air_list_has_id_p(tail(c), key)) {
                true
            } else {
                xav_air_clauses_has_attr_p(tail(cls), key)
            }
        } else {
            xav_air_clauses_has_attr_p(tail(cls), key)
        }
    }
}

/// Check whether an AIR attribute list contains `key` as a bare flag or as a truthy `(key val)` pair.
pub fn xav_air_list_has_id_p(xs: Val, key: String) -> bool {
    if (!pairp(xs)) {
        None
    } else if (xav_air_id(head(xs)) == key) {
        true
    } else if (pairp(head(xs)) && (xav_air_id(head(head(xs))) == key)) {
        if pairp(tail(head(xs))) {
            (!(nth(1, head(xs))).is_none())
        } else {
            true
        }
    } else {
        xav_air_list_has_id_p(tail(xs), key)
    }
}

/// Extract effect names from function attrs list ((effects ...) ...).
pub fn xav_air_fn_has_alloc_eff_p(attrs: Val) -> bool {
    if (!pairp(attrs)) {
        None
    } else {
        let a = head(attrs);
        let h = (if pairp(a) { xav_air_id(head(a)) } else { None });
        if (h == "effects") {
            al_or(
                xav_air_list_has_id_p(tail(a), "alloc"),
                || al_or(xav_air_list_has_id_p(tail(a), "move"), || xav_air_list_has_id_p(tail(a), "hp"))
            )
        } else {
            xav_air_fn_has_alloc_eff_p(tail(attrs))
        }
    }
}

/// Parse type form -> canonical string ("ptr", "val", "i64", ..., or "vec")
pub fn xav_air_type_str(ty: Val) -> String {
    if symbolp(ty) {
        ty.to_string()
    } else if stringp(ty) {
        string_downcase(ty)
    } else if (pairp(ty) && ((xav_air_id(head(ty)) == "v") || (xav_air_id(head(ty)) == "vec"))) {
        "vec"
    } else {
        "unknown"
    }
}

/// Parse parameter list ((name ty ...) ...) -> (values ok-p ((name . ty-str) ...) err)
pub fn xav_air_parse_params_loop(ps: Val, acc: XaiStrPairList) -> Val {
    if ps.is_none() {
        (true, reverse(acc), None)
    } else if (!pairp(ps)) {
        (None, None, "malformed AIR parameter list (dotted tail)")
    } else {
        let p = head(ps);
        if (symbolp(p) && (!p.is_none()) && (!(al_eq(p, true)))) {
            xav_air_parse_params_loop(tail(ps), cons(cons(p.to_string(), "val"), acc))
        } else if (pairp(p) && (xav_list_len(p) >= 2)) {
            let nm = xav_air_id(nth(0, p));
            if (nm.is_none() || (nm == "t")) {
                (None, None, "invalid AIR parameter name")
            } else {
                xav_air_parse_params_loop(tail(ps), cons(cons(nm, xav_air_type_str(nth(1, p))), acc))
            }
        } else {
            (None, None, "malformed AIR parameter")
        }
    }
}

/// Parse instruction destination spec: either (v ty ...) or ((v1 t1 ...) (v2 t2 ...) ...)
pub fn xav_air_parse_dsts(dspec: Val) -> Val {
    if (!pairp(dspec)) {
        (None, None, "malformed '=' destination")
    } else if pairp(head(dspec)) {
        xav_air_parse_params_loop(dspec, None)
    } else {
        if (xav_list_len(dspec) < 2) {
            (None, None, "malformed single '=' destination")
        } else {
            let nm = xav_air_id(nth(0, dspec));
            if (nm.is_none() || (nm == "t")) {
                (None, None, "invalid '=' destination name")
            } else {
                (true, vec![cons(nm, xav_air_type_str(nth(1, dspec)))], None)
            }
        }
    }
}

/// Parse a single AIR instruction form -> (values ok-p (list dsts op args clauses) err)
pub fn xav_air_parse_inst(form: Val) -> Val {
    if ((!pairp(form)) || (xav_list_len(form) < 1)) {
        (None, None, "AIR instruction is not a proper list")
    } else {
        let hd = xav_air_id(head(form));
        if (hd == "=") {
            if (xav_list_len(form) < 3) {
                (None, None, "malformed '=' instruction")
            } else {
                let (ok_d, dsts, err_d) = xav_air_parse_dsts(nth(1, form));
                if ok_d.is_none() {
                    (None, None, err_d)
                } else {
                    let rhs = nth(2, form);
                    let tcls = tail(tail(tail(form)));
                    if ((!pairp(rhs)) || (xav_list_len(rhs) < 1)) {
                        (None, None, "malformed '=' RHS")
                    } else if (!al_truthy(xav_air_clauses_proper_p(tcls))) {
                        (None, None, "malformed '=' trailing clause (dotted tail)")
                    } else {
                        let op = xav_air_id(head(rhs));
                        if op.is_none() {
                            (None, None, "missing op in '=' RHS")
                        } else {
                            let (ok_s, args, cls0, err_s) = xav_air_split_clauses_loop(tail(rhs), None, None);
                            if ok_s.is_none() {
                                (None, None, err_s)
                            } else {
                                (true, vec![dsts, op, args, xav_append_fast(cls0, tcls)], None)
                            }
                        }
                    }
                }
            }
        } else if hd.is_none() {
            (None, None, "missing op in AIR instruction")
        } else {
            let (ok_s, args, cls, err_s) = xav_air_split_clauses_loop(tail(form), None, None);
            if ok_s.is_none() {
                (None, None, err_s)
            } else {
                (true, vec![None, hd, args, cls], None)
            }
        }
    }
}

/// Parse block-ref in br/switch: bare sym or (bname arg...) -> (values ok-p (cons bname args) err)
pub fn xav_air_parse_blk_ref(x: Val) -> Val {
    if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        (true, cons(x.to_string(), None), None)
    } else if (pairp(x) && (xav_list_len(x) >= 1) && (!xav_air_id(head(x)).is_none())) {
        (true, cons(xav_air_id(head(x)), tail(x)), None)
    } else {
        (None, None, "malformed block reference")
    }
}

/// Extract all SSA variable names (strings) referenced by a single AIR operand
pub fn xav_air_opnd_vars(x: Val, acc: XaiStrList) -> XaiStrList {
    if (x.is_none() || al_eq(x, true) || numberp(x) || stringp(x)) {
        acc
    } else if symbolp(x) {
        cons(x.to_string(), acc)
    } else if pairp(x) {
        let h = xav_air_id(head(x));
        if ((h == "i") ||
            (h == "f") ||
            (h == "sym") ||
            (h == "str") ||
            (h == "data") ||
            (h == "type") ||
            (h == "kind") ||
            (h == "fact") ||
            (h == "facts") ||
            (h == "src") ||
            (h == "ord") ||
            (h == "reuse") ||
            (h == "cap") ||
            (h == "eff") ||
            (h == "attr") ||
            (h == "attrs")) {
            acc
        } else if (h == "blk") {
            if (pairp(tail(x)) && pairp(tail(tail(x)))) {
                xav_air_opnds_vars_loop(tail(tail(x)), acc)
            } else {
                acc
            }
        } else if (h == "default") {
            if (pairp(tail(x)) && pairp(nth(1, x))) {
                xav_air_opnds_vars_loop(tail(nth(1, x)), acc)
            } else {
                acc
            }
        } else {
            acc
        }
    } else {
        acc
    }
}

/// Collect all SSA value-variable names referenced across a list of AIR instruction operands into `acc`.
pub fn xav_air_opnds_vars_loop(xs: Val, acc: XaiStrList) -> XaiStrList {
    if (!pairp(xs)) {
        acc
    } else {
        xav_air_opnds_vars_loop(tail(xs), xav_air_opnd_vars(head(xs), acc))
    }
}

/// Extract all (blk bname arg...) handler/branch block refs embedded in instruction args
pub fn xav_air_collect_blk_opnds_loop(args: Val, acc: Vec<(String, Vec<Val>)>) -> Vec<(String, Vec<Val>)> {
    if (!pairp(args)) {
        reverse(acc)
    } else {
        let x = head(args);
        if (pairp(x) && (xav_air_id(head(x)) == "blk") && (xav_list_len(x) >= 2)) {
            let bn = xav_air_id(nth(1, x));
            xav_air_collect_blk_opnds_loop(tail(args), (if bn.is_none() { acc } else { cons(cons(bn, tail(tail(x))), acc) }))
        } else {
            xav_air_collect_blk_opnds_loop(tail(args), acc)
        }
    }
}

/// Extract switch arm targets: ((k1 tgt1) ...) -> (values ok-p ((bname . args) ...) err)
pub fn xav_air_parse_sw_arms(arms: Val, acc: Val) -> Val {
    if arms.is_none() {
        (true, reverse(acc), None)
    } else if (!pairp(arms)) {
        (None, None, "malformed switch arms list (dotted tail)")
    } else {
        let a = head(arms);
        if (!(pairp(a) && (xav_list_len(a) == 2))) {
            (None, None, "malformed switch arm")
        } else {
            let (ok_r, bref, err_r) = xav_air_parse_blk_ref(nth(1, a));
            if ok_r.is_none() {
                (None, None, err_r)
            } else {
                xav_air_parse_sw_arms(tail(arms), cons(bref, acc))
            }
        }
    }
}

/// Extract terminator CFG targets and value operands:
/// Returns (values ok-p targets-list val-vars err)
/// where targets-list is list of (cons bname arg-list)
pub fn xav_air_term_info(term: Val) -> Val {
    let op = nth(1, term);
    let args = nth(2, term);
    if (op == "jump") {
        if args.is_none() {
            (None, None, None, "jump missing target block")
        } else {
            let bn = xav_air_id(head(args));
            let bargs = tail(args);
            if bn.is_none() {
                (None, None, None, "jump target must be block name")
            } else {
                (true, vec![cons(bn, bargs)], xav_air_opnds_vars_loop(bargs, None), None)
            }
        }
    } else if (op == "br") {
        if (!(xav_list_len(args) == 3)) {
            (None, None, None, "br requires (br cond then-tgt else-tgt)")
        } else {
            let (ok1, r1, e1) = xav_air_parse_blk_ref(nth(1, args));
            if ok1.is_none() {
                (None, None, None, concat("br then target: ", e1))
            } else {
                let (ok2, r2, e2) = xav_air_parse_blk_ref(nth(2, args));
                if ok2.is_none() {
                    (None, None, None, concat("br else target: ", e2))
                } else {
                    let v0 = xav_air_opnd_vars(nth(0, args), None);
                    let v1 = xav_air_opnds_vars_loop(tail(r1), v0);
                    let v2 = xav_air_opnds_vars_loop(tail(r2), v1);
                    (true, vec![r1, r2], v2, None)
                }
            }
        }
    } else if (op == "switch") {
        if (xav_list_len(args) < 3) {
            (None, None, None, "switch requires val, arms, and default")
        } else {
            let val_op = nth(0, args);
            let arms_form = nth(1, args);
            let def_form = nth(2, args);
            if (!(pairp(def_form) && (xav_air_id(head(def_form)) == "default") && pairp(tail(def_form)))) {
                (None, None, None, "switch missing (default <blk>)")
            } else {
                let (ok_a, arefs, err_a) = (if arms_form.is_none() { (true, None, None) } else { xav_air_parse_sw_arms(arms_form, None) });
                if ok_a.is_none() {
                    (None, None, None, err_a)
                } else {
                    let (ok_d, dref, err_d) = xav_air_parse_blk_ref(nth(1, def_form));
                    if ok_d.is_none() {
                        (None, None, None, concat("switch default target: ", err_d))
                    } else {
                        let tgts = cons(dref, arefs);
                        let v0 = xav_air_opnd_vars(val_op, None);
                        let vs = xav_air_collect_tgts_vars(tgts, v0);
                        (true, tgts, vs, None)
                    }
                }
            }
        }
    } else if ((op == "ret") ||
        (op == "tailcall") ||
        (op == "tailcall.u") ||
        (op == "tailcall.clo") ||
        (op == "tailcall.rt") ||
        (op == "h.catch-ret") ||
        (op == "trap") ||
        (op == "unreachable")) {
        (true, None, xav_air_opnds_vars_loop(args, None), None)
    } else {
        (None, None, None, concat("invalid terminator op: ", op))
    }
}

/// Collect all SSA argument variables passed along a terminator's list of `(target-block . args)` jump edges.
pub fn xav_air_collect_tgts_vars(tgts: Vec<(String, Vec<Val>)>, acc: XaiStrList) -> XaiStrList {
    if tgts.is_none() {
        acc
    } else {
        xav_air_collect_tgts_vars(tail(tgts), xav_air_opnds_vars_loop(tail(head(tgts)), acc))
    }
}

/// Parse all blocks of a function:
/// Returns (values ok-p blks-list bname->id bname->arity err)
/// Each parsed block is: (list bid bname bparams insts-list term)
pub fn xav_air_parse_blk_body(forms: Val, insts_acc: Vec<Val>, fn_name: String, bname: String) -> Val {
    if forms.is_none() {
        (None, None, None, concat(fn_name, "/", bname, ": empty block missing terminator"))
    } else if (!pairp(forms)) {
        (None, None, None, concat(fn_name, "/", bname, ": malformed block body (dotted tail)"))
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let (ok_i, pi, err_i) = xav_air_parse_inst(f);
        if ok_i.is_none() {
            (None, None, None, concat(fn_name, "/", bname, ": ", err_i))
        } else {
            let op = nth(1, pi);
            let has_dsts = (!(nth(0, pi)).is_none());
            if rem.is_none() {
                if (al_truthy(has_dsts) || (!al_truthy(xav_air_term_op_p(op)))) {
                    (None, None, None, concat(fn_name, "/", bname, ": block does not end in a valid terminator (got ", op, ")"))
                } else {
                    (true, reverse(insts_acc), pi, None)
                }
            } else if (!pairp(rem)) {
                (None, None, None, concat(fn_name, "/", bname, ": malformed block body (dotted tail)"))
            } else if ((!al_truthy(has_dsts)) && al_truthy(xav_air_term_op_p(op))) {
                (None, None, None, concat(fn_name, "/", bname, ": terminator '", op, "' in middle of block"))
            } else {
                xav_air_parse_blk_body(rem, cons(pi, insts_acc), fn_name, bname)
            }
        }
    }
}

/// Return true when a block's `(attrs ...)` clause list contains the `handler` attribute.
pub fn xav_air_battrs_has_handler_p(xs: Vec<Val>) -> bool {
    if xs.is_none() {
        None
    } else if al_truthy({
        let a = head(xs);
        ((xav_air_id(a) == "handler") || (pairp(a) && (xav_air_id(head(a)) == "handler")))
    }) {
        true
    } else {
        xav_air_battrs_has_handler_p(tail(xs))
    }
}

/// Return true when every parsed block parameter `(name . ty-str)` has type `"val"`.
pub fn xav_air_all_val_params_p(ps: XaiStrPairList) -> bool {
    if ps.is_none() {
        true
    } else if (tail(head(ps)) == "val") {
        xav_air_all_val_params_p(tail(ps))
    } else {
        None
    }
}

/// Parse an AIR function's `(block <name> (<params>...) ...)` list, rejecting duplicate names or empty functions
/// while populating block ID, arity, and `(is-handler . all-val-p)` metadata maps.
pub fn xav_air_parse_blocks_loop(forms: Val, bid: i64, blks: Vec<Val>, b2i: XaiStrIntMap, b2a: XaiStrIntMap, b2h: XaiBlkMetaMap, fn_name: String) -> Val {
    if forms.is_none() {
        if (bid == 0) {
            (None, None, None, None, None, concat(fn_name, ": function has zero blocks"))
        } else {
            (true, reverse(blks), b2i, b2a, b2h, None)
        }
    } else if (!pairp(forms)) {
        (None, None, None, None, None, concat(fn_name, ": malformed block list (dotted tail)"))
    } else {
        let f = head(forms);
        if (!(pairp(f) && (xav_air_id(head(f)) == "block") && (xav_list_len(f) >= 3))) {
            (None, None, None, None, None, concat(fn_name, ": expected (block <name> (<params>...) ...)"))
        } else {
            let bname = xav_air_id(nth(1, f));
            let pform = nth(2, f);
            let body0 = tail(tail(tail(f)));
            if bname.is_none() {
                (None, None, None, None, None, concat(fn_name, ": invalid block name"))
            } else if b2i.contains_key(bname) {
                (None, None, None, None, None, concat(fn_name, ": duplicate block name ", bname))
            } else {
                let (ok_p, bparams, err_p) = (if pform.is_none() { (true, None, None) } else { xav_air_parse_params_loop(pform, None) });
                if ok_p.is_none() {
                    (None, None, None, None, None, concat(fn_name, "/", bname, ": ", err_p))
                } else {
                    let has_battrs = (pairp(body0) && (pairp(head(body0)) && (xav_air_id(head(head(body0))) == "attrs")));
                    if (al_truthy(has_battrs) &&
                        ((xav_list_len(head(body0)) < 1) || (!al_truthy(xav_air_clauses_proper_p(tail(head(body0))))))) {
                        (None, None, None, None, None, concat(fn_name, "/", bname, ": malformed block (attrs ...)"))
                    } else {
                        let is_hnd = (if al_truthy(has_battrs) { xav_air_battrs_has_handler_p(tail(head(body0))) } else { None });
                        let all_val = xav_air_all_val_params_p(bparams);
                        let body = (if al_truthy(has_battrs) { tail(body0) } else { body0 });
                        let (ok_b, insts, term, err_b) = xav_air_parse_blk_body(body, None, fn_name, bname);
                        if ok_b.is_none() {
                            (None, None, None, None, None, err_b)
                        } else {
                            xav_air_parse_blocks_loop(tail(forms), al_wrap((bid + 1)), cons(vec![bid, bname, bparams, insts, term], blks), map_put(b2i, bname, bid), map_put(b2a, bname, xav_list_len(bparams)), map_put(b2h, bname, cons(is_hnd, all_val)), fn_name)
                        }
                    }
                }
            }
        }
    }
}

/// Check all block targets in a block (terminator or embedded `(blk ...)` ops) & build succs/preds.
/// When `allow-omit-p` is true (`h.catch.enter` handler targets), the target must carry `(attrs handler)`
/// and an empty argument list is accepted only when every target block parameter has type `val`.
pub fn xav_air_check_tgt_list(tgts: Vec<(String, Vec<Val>)>, b2i: XaiStrIntMap, b2a: XaiStrIntMap, b2h: XaiBlkMetaMap, fn_name: String, bname: String, allow_omit_p: bool, succs_acc: XaiIntList) -> Val {
    if tgts.is_none() {
        (true, reverse(succs_acc), None)
    } else {
        let t1 = head(tgts);
        let tn = head(t1);
        let targs = tail(t1);
        if (!b2i.contains_key(tn)) {
            (None, None, concat(fn_name, "/", bname, ": branch/jump to non-existent block '", tn, "'"))
        } else {
            let hm = al_map_get_or(b2h, tn, cons(None, None));
            if (al_truthy(allow_omit_p) && (!al_truthy(head(hm)))) {
                (None, None, concat(fn_name, "/", bname, ": h.catch.enter target '", tn, "' must carry (attrs handler)"))
            } else if ((!(al_truthy(allow_omit_p) && targs.is_none() && al_truthy(tail(hm)))) &&
                (!(xav_list_len(targs) == b2a.get(tn)))) {
                (None, None, concat(fn_name, "/", bname, ": block arg arity mismatch to '", tn, "' (got ", xav_list_len(targs).to_string(), ", want ", b2a.get(tn).to_string(), ")"))
            } else {
                xav_air_check_tgt_list(tail(tgts), b2i, b2a, b2h, fn_name, bname, allow_omit_p, cons(b2i.get(tn), succs_acc))
            }
        }
    }
}

/// Extract all block-reference operands (e.g. exception/catch handler targets) embedded inside a block's non-terminator instructions.
pub fn xav_air_collect_inst_blk_refs(insts: Vec<Val>, acc: Vec<(String, Vec<Val>)>) -> Vec<(String, Vec<Val>)> {
    if insts.is_none() {
        acc
    } else {
        xav_air_collect_inst_blk_refs(tail(insts), xav_append_fast(xav_air_collect_blk_opnds_loop(nth(2, head(insts)), None), acc))
    }
}

/// Partition embedded `(blk ...)` operands in non-terminator instructions into `(catch-targets . other-targets)`.
pub fn xav_air_partition_inst_blk_refs(insts: Vec<Val>, hacc: Vec<(String, Vec<Val>)>, oacc: Vec<(String, Vec<Val>)>) -> (Vec<(String, Vec<Val>)>, Vec<(String, Vec<Val>)>) {
    if insts.is_none() {
        cons(hacc, oacc)
    } else {
        let ins = head(insts);
        let op = nth(1, ins);
        let refs = xav_air_collect_blk_opnds_loop(nth(2, ins), None);
        if (op == "h.catch.enter") {
            xav_air_partition_inst_blk_refs(tail(insts), xav_append_fast(refs, hacc), oacc)
        } else {
            xav_air_partition_inst_blk_refs(tail(insts), hacc, xav_append_fast(refs, oacc))
        }
    }
}

/// Validate every block's terminator and instruction block-references against `b2i`/`b2a`/`b2h` and build the CFG successor and predecessor maps.
pub fn xav_air_build_cfg_loop(blks: Vec<Val>, b2i: XaiStrIntMap, b2a: XaiStrIntMap, b2h: XaiBlkMetaMap, fn_name: String, succs_m: XaiIntListMap, preds_m: XaiIntListMap) -> Val {
    if blks.is_none() {
        (true, succs_m, preds_m, None)
    } else {
        let blk = head(blks);
        let bid = nth(0, blk);
        let bname = nth(1, blk);
        let insts = nth(3, blk);
        let term = nth(4, blk);
        let (ok_t, ttgts, _tv, err_t) = xav_air_term_info(term);
        if ok_t.is_none() {
            (None, succs_m, preds_m, concat(fn_name, "/", bname, ": ", err_t))
        } else {
            let irefs = xav_air_partition_inst_blk_refs(insts, None, None);
            let htgts = head(irefs);
            let otgts = tail(irefs);
            let (ok_s, sids1, err_s) = xav_air_check_tgt_list(xav_append_fast(ttgts, otgts), b2i, b2a, b2h, fn_name, bname, None, None);
            if ok_s.is_none() {
                (None, succs_m, preds_m, err_s)
            } else {
                let (ok_h, sids2, err_h) = xav_air_check_tgt_list(htgts, b2i, b2a, b2h, fn_name, bname, true, None);
                if ok_h.is_none() {
                    (None, succs_m, preds_m, err_h)
                } else {
                    let sids = xav_append_fast(sids1, sids2);
                    let pm2 = xav_air_add_preds(sids, bid, preds_m);
                    xav_air_build_cfg_loop(tail(blks), b2i, b2a, b2h, fn_name, map_put(succs_m, bid, sids), pm2)
                }
            }
        }
    }
}

/// Record `from-b` as a CFG predecessor for each successor block ID in `sids`.
pub fn xav_air_add_preds(sids: XaiIntList, from_b: i64, preds_m: XaiIntListMap) -> XaiIntListMap {
    if sids.is_none() {
        preds_m
    } else {
        let sb = head(sids);
        let cur = al_map_get_or(preds_m, sb, None);
        xav_air_add_preds(tail(sids), from_b, map_put(preds_m, sb, cons(from_b, cur)))
    }
}

/// Reachability BFS/DFS from entry block 0
pub fn xav_air_reach_loop(wl: XaiIntList, succs_m: XaiIntListMap, seen: XaiIntSet) -> XaiIntSet {
    if wl.is_none() {
        seen
    } else {
        let b = head(wl);
        let rem = tail(wl);
        if seen.contains_key(b) {
            xav_air_reach_loop(rem, succs_m, seen)
        } else {
            xav_air_reach_loop(xav_append_fast(al_map_get_or(succs_m, b, None), rem), succs_m, map_put(seen, b, true))
        }
    }
}

/// Remove keys absent from the other dominator set, reusing unchanged trie nodes.
pub fn xav_air_inter_keys(ks: XaiIntList, b: XaiIntSet, acc: XaiIntSet) -> XaiIntSet {
    if ks.is_none() {
        acc
    } else {
        let key = head(ks);
        xav_air_inter_keys(tail(ks), b, (if b.contains_key(key) { acc } else { map_del(acc, key) }))
    }
}

/// Intersect the smaller dominator set with the larger one without rebuilding it.
pub fn xav_air_map_inter(a: XaiIntSet, b: XaiIntSet) -> XaiIntSet {
    if al_eq(a, b) {
        a
    } else if (a.len() <= b.len()) {
        xav_air_inter_keys(map_keys(a), b, a)
    } else {
        xav_air_inter_keys(map_keys(b), a, b)
    }
}

/// Initialize dominator sets for iterative dataflow: `{0}` for the entry block and the full reachable block set for all other blocks.
pub fn xav_air_init_dom_loop(rblks: XaiIntList, all_reach: XaiIntSet, dom_m: XaiDomMap) -> XaiDomMap {
    if rblks.is_none() {
        dom_m
    } else {
        let b = head(rblks);
        xav_air_init_dom_loop(tail(rblks), all_reach, map_put(dom_m, b, (if (b == 0) { map_put(HashMap::new(), 0, true) } else { all_reach })))
    }
}

/// Intersect the current dominator sets of all reachable predecessors of a block during dominator analysis.
pub fn xav_air_inter_preds(preds: XaiIntList, reach: XaiIntSet, dom_m: XaiDomMap, acc: Val) -> Val {
    if preds.is_none() {
        acc
    } else {
        let p = head(preds);
        if (!reach.contains_key(p)) {
            xav_air_inter_preds(tail(preds), reach, dom_m, acc)
        } else {
            let dp = dom_m.get(p);
            xav_air_inter_preds(tail(preds), reach, dom_m, (if acc.is_none() { dp } else { xav_air_map_inter(acc, dp) }))
        }
    }
}

/// Run one iterative dominator update pass over reachable blocks in RPO order and report whether any block's dominator set shrank.
pub fn xav_air_dom_pass(rblks: XaiIntList, reach: XaiIntSet, preds_m: XaiIntListMap, dom_m: XaiDomMap, changed: bool) -> Val {
    if rblks.is_none() {
        (dom_m, changed)
    } else {
        let b = head(rblks);
        if (b == 0) {
            xav_air_dom_pass(tail(rblks), reach, preds_m, dom_m, changed)
        } else {
            let inter = xav_air_inter_preds(al_map_get_or(preds_m, b, None), reach, dom_m, None);
            let nd = map_put((if inter.is_none() { HashMap::new() } else { inter }), b, true);
            let od = dom_m.get(b);
            if al_truthy(xav_set_eq_p(od, nd)) {
                xav_air_dom_pass(tail(rblks), reach, preds_m, dom_m, changed)
            } else {
                xav_air_dom_pass(tail(rblks), reach, preds_m, map_put(dom_m, b, nd), true)
            }
        }
    }
}

/// Iterative DFS to compute Reverse Postorder (RPO) over reachable blocks from entry 0.
/// Stack frame: (cons bid succs-rem). Returns (values rpo-list reach-map).
pub fn xav_air_rpo_loop(stk: Vec<XaiRpoFrame>, succs_m: XaiIntListMap, vis: XaiIntSet, po: XaiIntList) -> Val {
    if stk.is_none() {
        (po, vis)
    } else {
        let top = head(stk);
        let b = head(top);
        let srem = tail(top);
        if srem.is_none() {
            xav_air_rpo_loop(tail(stk), succs_m, vis, cons(b, po))
        } else {
            let s = head(srem);
            let stk1 = cons(cons(b, tail(srem)), tail(stk));
            if vis.contains_key(s) {
                xav_air_rpo_loop(stk1, succs_m, vis, po)
            } else {
                xav_air_rpo_loop(cons(cons(s, al_map_get_or(succs_m, s, None)), stk1), succs_m, map_put(vis, s, true), po)
            }
        }
    }
}

/// Iterate `xav-air-dom-pass` until the AIR CFG dominator sets converge or fail closed if the iteration bound is exhausted.
pub fn xav_air_dom_fixpt(rpo: XaiIntList, reach: XaiIntSet, preds_m: XaiIntListMap, dom_m: XaiDomMap, iters: i64, fn_name: String) -> Val {
    if (iters <= 0) {
        (None, dom_m, concat(fn_name, ": AIR dominator fixed-point did not converge"))
    } else {
        let (dm2, ch) = xav_air_dom_pass(rpo, reach, preds_m, dom_m, None);
        if ch.is_none() {
            (true, dm2, None)
        } else {
            xav_air_dom_fixpt(rpo, reach, preds_m, dm2, al_wrap((iters - 1)), fn_name)
        }
    }
}

/// Collect SSA defs across the function & reject duplicate defs.
/// Entry block params may mirror function params (exact same names).
/// Returns (values ok-p def-blk def-pos val-ty err)
pub fn xav_air_reg_defs_loop(defs: XaiStrPairList, bid: i64, pos: i64, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, val_ty: XaiStrStrMap, fn_name: String, allow_dup_m: XaiStrSet) -> Val {
    if defs.is_none() {
        (true, def_blk, def_pos, val_ty, None)
    } else {
        let d = head(defs);
        let nm = head(d);
        let ty = tail(d);
        if (def_blk.contains_key(nm) && (!allow_dup_m.contains_key(nm))) {
            (None, def_blk, def_pos, val_ty, concat(fn_name, ": duplicate SSA definition of '", nm, "'"))
        } else {
            xav_air_reg_defs_loop(tail(defs), bid, pos, map_put(def_blk, nm, bid), map_put(def_pos, nm, pos), map_put(val_ty, nm, ty), fn_name, allow_dup_m)
        }
    }
}

/// Register every instruction destination in a block into the SSA definition block/position/type maps, rejecting duplicate SSA definitions.
pub fn xav_air_reg_insts_defs(insts: Vec<Val>, bid: i64, idx: i64, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, val_ty: XaiStrStrMap, fn_name: String) -> Val {
    if insts.is_none() {
        (true, def_blk, def_pos, val_ty, None)
    } else {
        let dsts = nth(0, head(insts));
        let (ok, db, dp, vt, err) = xav_air_reg_defs_loop(dsts, bid, idx, def_blk, def_pos, val_ty, fn_name, HashMap::new());
        if ok.is_none() {
            (None, db, dp, vt, err)
        } else {
            xav_air_reg_insts_defs(tail(insts), bid, al_wrap((idx + 1)), db, dp, vt, fn_name)
        }
    }
}

/// Register all block-parameter and instruction SSA definitions across a function (allowing entry block params to match function params).
pub fn xav_air_collect_all_defs(blks: Vec<Val>, fn_params_m: XaiStrSet, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, val_ty: XaiStrStrMap, fn_name: String) -> Val {
    if blks.is_none() {
        (true, def_blk, def_pos, val_ty, None)
    } else {
        let blk = head(blks);
        let bid = nth(0, blk);
        let bparams = nth(2, blk);
        let insts = nth(3, blk);
        let allow_m = (if (bid == 0) { fn_params_m } else { HashMap::new() });
        let (ok1, db1, dp1, vt1, e1) = xav_air_reg_defs_loop(bparams, bid, -1, def_blk, def_pos, val_ty, fn_name, allow_m);
        if ok1.is_none() {
            (None, db1, dp1, vt1, e1)
        } else {
            let (ok2, db2, dp2, vt2, e2) = xav_air_reg_insts_defs(insts, bid, 0, db1, dp1, vt1, fn_name);
            if ok2.is_none() {
                (None, db2, dp2, vt2, e2)
            } else {
                xav_air_collect_all_defs(tail(blks), fn_params_m, db2, dp2, vt2, fn_name)
            }
        }
    }
}

/// Check strict dominance of every SSA variable use in reachable blocks
pub fn xav_air_check_uses_list(vars: XaiStrList, bid: i64, pos: i64, dom_b: XaiIntSet, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, fn_name: String, bname: String) -> Val {
    if vars.is_none() {
        None
    } else {
        let v = head(vars);
        if (!def_blk.contains_key(v)) {
            concat(fn_name, "/", bname, ": use of undefined SSA value '", v, "'")
        } else {
            let db = def_blk.get(v);
            let dp = def_pos.get(v);
            if ((db == bid) && (dp < pos)) {
                xav_air_check_uses_list(tail(vars), bid, pos, dom_b, def_blk, def_pos, fn_name, bname)
            } else if ((!(db == bid)) && dom_b.contains_key(db)) {
                xav_air_check_uses_list(tail(vars), bid, pos, dom_b, def_blk, def_pos, fn_name, bname)
            } else {
                concat(fn_name, "/", bname, ": non-dominating SSA use of '", v, "' (defined in blk#", db.to_string(), ")")
            }
        }
    }
}

/// Verify that every SSA variable used by each instruction in a block is strictly dominated by its definition.
pub fn xav_air_check_blk_dom_insts(insts: Vec<Val>, bid: i64, idx: i64, dom_b: XaiIntSet, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, fn_name: String, bname: String) -> Val {
    if insts.is_none() {
        None
    } else {
        let ins = head(insts);
        let uvs = xav_air_opnds_vars_loop(nth(2, ins), None);
        let e1 = xav_air_check_uses_list(uvs, bid, idx, dom_b, def_blk, def_pos, fn_name, bname);
        if (!e1.is_none()) {
            e1
        } else {
            xav_air_check_blk_dom_insts(tail(insts), bid, al_wrap((idx + 1)), dom_b, def_blk, def_pos, fn_name, bname)
        }
    }
}

/// Verify strict SSA dominance for all instruction and terminator uses across every reachable block in an AIR function.
pub fn xav_air_check_all_dom(blks: Vec<Val>, reach: XaiIntSet, dom_m: XaiDomMap, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, fn_name: String) -> Val {
    if blks.is_none() {
        None
    } else {
        let blk = head(blks);
        let bid = nth(0, blk);
        let bname = nth(1, blk);
        let insts = nth(3, blk);
        let term = nth(4, blk);
        if (!reach.contains_key(bid)) {
            xav_air_check_all_dom(tail(blks), reach, dom_m, def_blk, def_pos, fn_name)
        } else {
            let dom_b = dom_m.get(bid);
            let e1 = xav_air_check_blk_dom_insts(insts, bid, 0, dom_b, def_blk, def_pos, fn_name, bname);
            if (!e1.is_none()) {
                e1
            } else {
                let (_ok, _tgts, tvs, _et) = xav_air_term_info(term);
                let e2 = xav_air_check_uses_list(tvs, bid, 1000000, dom_b, def_blk, def_pos, fn_name, bname);
                if (!e2.is_none()) {
                    e2
                } else {
                    xav_air_check_all_dom(tail(blks), reach, dom_m, def_blk, def_pos, fn_name)
                }
            }
        }
    }
}

/// Classify safepointing AIR instructions (matches src/xa_air.aln xa-air-v-is-safepoint-p)
pub fn xav_air_inst_is_safepoint_p(ins: Vec<Val>, fn_eff_map: XaiStrSet) -> bool {
    let op = nth(1, ins);
    let args = nth(2, ins);
    let cls = nth(3, ins);
    if ((op == "call") || (op == "call.u")) {
        let c0 = al_list_head_or(args, None);
        if (pairp(c0) && (xav_air_id(head(c0)) == "sym") && pairp(tail(c0))) {
            let cn = xav_air_id(nth(1, c0));
            if ((!cn.is_none()) && fn_eff_map.contains_key(cn)) {
                al_or(fn_eff_map.get(cn), || xav_air_clauses_has_attr_p(cls, "safepoint"))
            } else {
                true
            }
        } else {
            true
        }
    } else if ((op == "call.clo") || (op == "h.mv.call")) {
        true
    } else if (op == "call.rt") {
        (!(al_truthy(xav_air_clauses_has_attr_p(cls, "nogc")) &&
            (!(al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint"))))))
    } else if ((op == "l.alloc") ||
        (op == "l.alloc.fill") ||
        (op == "h.cons") ||
        (op == "h.clo.new") ||
        (op == "h.add") ||
        (op == "h.sub") ||
        (op == "h.mul") ||
        (op == "h.div") ||
        (op == "h.mod") ||
        (op == "h.f64.box") ||
        (op == "h.map.put") ||
        (op == "h.map.put.reuse") ||
        (op == "h.rev.reuse") ||
        (op == "h.str.cat") ||
        (op == "h.struct.new") ||
        (op == "h.vec.new") ||
        (op == "h.vec.set") ||
        (op == "h.vec.set.reuse") ||
        (op == "h.arena.exit") ||
        (op == "h.catch.exit")) {
        true
    } else {
        None
    }
}

/// Return true when an AIR opcode is any call instruction (`call`, `call.u`, `call.clo`, `call.rt`, `h.mv.call`) subject to Rule P1 call-argument checks.
pub fn xav_air_is_any_call_p(op: String) -> bool {
    (
        (op == "call") ||
        ((op == "call.u") || ((op == "call.clo") || ((op == "call.rt") || (op == "h.mv.call"))))
    )
}

/// Rule P1 + Alloc->Init->Tag Forward CFG Dataflow
/// State at each block: (list defd-ptrs poisoned-ptrs untagged-allocs)
pub fn xav_air_p1_check_poisoned(vars: XaiStrList, pois: XaiStrSet, fn_name: String, bname: String) -> Val {
    if vars.is_none() {
        None
    } else if pois.contains_key(head(vars)) {
        concat(fn_name, "/", bname, ": Rule P1 violation: derived ptr '", head(vars), "' used after safepoint")
    } else {
        xav_air_p1_check_poisoned(tail(vars), pois, fn_name, bname)
    }
}

/// Enforce Rule P1 by rejecting any live raw heap `ptr` passed directly as an argument to a safepointing call or tailcall.
pub fn xav_air_p1_check_call_args(vars: XaiStrList, defd: XaiStrSet, op: String, fn_name: String, bname: String) -> Val {
    if vars.is_none() {
        None
    } else if defd.contains_key(head(vars)) {
        concat(fn_name, "/", bname, ": Rule P1 violation: live heap ptr '", head(vars), "' passed to safepointing ", op)
    } else {
        xav_air_p1_check_call_args(tail(vars), defd, op, fn_name, bname)
    }
}

/// Record newly defined heap `ptr` results (excluding stack `l.alloca`) in `defd` and mark `l.alloc`/`l.alloc.fill` pointers as untagged until `l.tag`.
pub fn xav_air_p1_add_dsts(dsts: XaiStrPairList, op: String, defd: XaiStrSet, untag: XaiStrSet) -> (XaiStrSet, XaiStrSet) {
    if dsts.is_none() {
        cons(defd, untag)
    } else {
        let d = head(dsts);
        let nm = head(d);
        let ty = tail(d);
        let is_ptr = ((ty == "ptr") && (!(op == "l.alloca")));
        let is_alloc = ((op == "l.alloc") || (op == "l.alloc.fill"));
        xav_air_p1_add_dsts(tail(dsts), op, (if al_truthy(is_ptr) { map_put(defd, nm, true) } else { defd }), (if (al_truthy(is_ptr) && al_truthy(is_alloc)) { map_put(untag, nm, true) } else { untag }))
    }
}

/// Abstractly step a block's instructions for Rule P1 and Alloc-Init-Tag: reject poisoned ptr uses, ptr call args, and untagged allocs at safepoints, poisoning live ptrs on GC.
pub fn xav_air_p1_step_insts(insts: Vec<Val>, defd: XaiStrSet, pois: XaiStrSet, untag: XaiStrSet, fn_eff_map: XaiStrSet, fn_name: String, bname: String) -> Val {
    if insts.is_none() {
        (true, vec![defd, pois, untag], None)
    } else {
        let ins = head(insts);
        let dsts = nth(0, ins);
        let op = nth(1, ins);
        let args = nth(2, ins);
        let uvs = xav_air_opnds_vars_loop(args, None);
        let e1 = xav_air_p1_check_poisoned(uvs, pois, fn_name, bname);
        if (!e1.is_none()) {
            (None, None, e1)
        } else {
            let sp_p = xav_air_inst_is_safepoint_p(ins, fn_eff_map);
            let e2 = if (al_truthy(sp_p) && al_truthy(xav_air_is_any_call_p(op))) {
                xav_air_p1_check_call_args(uvs, defd, op, fn_name, bname)
            } else {
                None
            };
            if (!e2.is_none()) {
                (None, None, e2)
            } else if (al_truthy(sp_p) && (untag.len() > 0)) {
                (None, None, concat(fn_name, "/", bname, ": Alloc-Init-Tag violation: untagged l.alloc ptr '", head(map_keys(untag)), "' live at safepoint ", op))
            } else {
                let untag1 = if ((op == "l.tag") && pairp(args) && symbolp(head(args))) {
                    {
                        let vn = head(args).to_string();
                        if untag.contains_key(vn) {
                            map_del(untag, vn)
                        } else {
                            untag
                        }
                    }
                } else {
                    untag
                };
                let pois1 = (if al_truthy(sp_p) { xav_map_union(pois, defd) } else { pois });
                let pois2 = xav_air_p1_del_dsts(dsts, pois1);
                let defd1 = (if al_truthy(sp_p) { HashMap::new() } else { defd });
                let du2 = xav_air_p1_add_dsts(dsts, op, defd1, untag1);
                xav_air_p1_step_insts(tail(insts), head(du2), pois2, tail(du2), fn_eff_map, fn_name, bname)
            }
        }
    }
}

/// Clear poison bits for SSA names being freshly (re)defined by an instruction or block parameter list.
pub fn xav_air_p1_del_dsts(dsts: XaiStrPairList, pois: XaiStrSet) -> XaiStrSet {
    if dsts.is_none() {
        pois
    } else {
        let nm = head(head(dsts));
        xav_air_p1_del_dsts(tail(dsts), (if pois.contains_key(nm) { map_del(pois, nm) } else { pois }))
    }
}

/// Join two Rule P1 abstract states at a CFG merge by unioning their live-ptr, poisoned-ptr, and untagged-alloc sets.
pub fn xav_air_p1_st_merge(s1: XaiP1State, s2: XaiP1State) -> XaiP1State {
    vec![
        xav_map_union(nth(0, s1), nth(0, s2)),
        xav_map_union(nth(1, s1), nth(1, s2)),
        xav_map_union(nth(2, s1), nth(2, s2))
    ]
}

/// Check exact equality of two Rule P1 3-set abstract states to detect fixed-point convergence.
pub fn xav_air_p1_st_eq_p(s1: XaiP1State, s2: XaiP1State) -> bool {
    if al_truthy(xav_set_eq_p(nth(0, s1), nth(0, s2))) {
        if al_truthy(xav_set_eq_p(nth(1, s1), nth(1, s2))) {
            xav_set_eq_p(nth(2, s1), nth(2, s2))
        } else {
            None
        }
    } else {
        None
    }
}

/// Insert any `ptr`-typed block parameters into the active live-heap-pointer set at block entry.
pub fn xav_air_p1_add_param_ptrs(bparams: XaiStrPairList, defd: XaiStrSet) -> XaiStrSet {
    if bparams.is_none() {
        defd
    } else {
        let p = head(bparams);
        xav_air_p1_add_param_ptrs(tail(bparams), (if (tail(p) == "ptr") { map_put(defd, head(p), true) } else { defd }))
    }
}

/// Propagate a block's Rule P1 exit state into successor blocks (poisoning live ptrs along exception-handler edges) and enqueue changed successors.
pub fn xav_air_p1_prop_succs(sids: XaiIntList, out_st: XaiP1State, is_handler_p: bool, in_m: XaiP1StateMap, wl: XaiIntList) -> Val {
    if sids.is_none() {
        (in_m, wl)
    } else {
        let sb = head(sids);
        let est = if al_truthy(is_handler_p) {
            vec![HashMap::new(), xav_map_union(nth(1, out_st), nth(0, out_st)), nth(2, out_st)]
        } else {
            out_st
        };
        if (!in_m.contains_key(sb)) {
            xav_air_p1_prop_succs(tail(sids), out_st, is_handler_p, map_put(in_m, sb, est), cons(sb, wl))
        } else {
            let old = in_m.get(sb);
            let mrg = xav_air_p1_st_merge(old, est);
            if al_truthy(xav_air_p1_st_eq_p(old, mrg)) {
                xav_air_p1_prop_succs(tail(sids), out_st, is_handler_p, in_m, wl)
            } else {
                xav_air_p1_prop_succs(tail(sids), out_st, is_handler_p, map_put(in_m, sb, mrg), cons(sb, wl))
            }
        }
    }
}

/// Determine whether an AIR terminator (`tailcall*`) can trigger GC using transitive callee effects and explicit `nogc`/`safepoint` attributes.
pub fn xav_air_term_is_safepoint_p(term: Vec<Val>, fn_eff_map: XaiStrSet) -> bool {
    let op = nth(1, term);
    let args = nth(2, term);
    let cls = nth(3, term);
    if ((op == "tailcall") || (op == "tailcall.u")) {
        let c0 = al_list_head_or(args, None);
        if (pairp(c0) && (xav_air_id(head(c0)) == "sym") && pairp(tail(c0))) {
            let cn = xav_air_id(nth(1, c0));
            if ((!cn.is_none()) && fn_eff_map.contains_key(cn)) {
                al_or(fn_eff_map.get(cn), || xav_air_clauses_has_attr_p(cls, "safepoint"))
            } else {
                true
            }
        } else {
            true
        }
    } else if (op == "tailcall.clo") {
        true
    } else if (op == "tailcall.rt") {
        (!(al_truthy(xav_air_clauses_has_attr_p(cls, "nogc")) &&
            (!(al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint"))))))
    } else {
        None
    }
}

/// Worklist dataflow driver verifying Rule P1 and Alloc-Init-Tag across all reachable blocks, terminators, and handler edges of an AIR function.
pub fn xav_air_p1_wl_loop(wl: XaiIntList, blk_m: XaiInstMap, b2i: XaiStrIntMap, fn_eff_map: XaiStrSet, in_m: XaiP1StateMap, fn_name: String, steps: i64) -> Val {
    if wl.is_none() {
        None
    } else if (steps <= 0) {
        concat(fn_name, ": AIR P1 fixed-point exceeded iteration bound")
    } else {
        let bid = head(wl);
        let rem = tail(wl);
        let blk = blk_m.get(bid);
        let bname = nth(1, blk);
        let bparams = nth(2, blk);
        let insts = nth(3, blk);
        let term = nth(4, blk);
        let ist = in_m.get(bid);
        let defd0 = xav_air_p1_add_param_ptrs(bparams, nth(0, ist));
        let pois0 = xav_air_p1_del_dsts(bparams, nth(1, ist));
        let (ok_s, out_st, err_s) = xav_air_p1_step_insts(insts, defd0, pois0, nth(2, ist), fn_eff_map, fn_name, bname);
        if ok_s.is_none() {
            err_s
        } else {
            let (_ok, ttgts, tvs, _et) = xav_air_term_info(term);
            let e_tv = xav_air_p1_check_poisoned(tvs, nth(1, out_st), fn_name, bname);
            let t_sp = xav_air_term_is_safepoint_p(term, fn_eff_map);
            let e_tc = (if (!e_tv.is_none()) { e_tv } else { (if (!al_truthy(t_sp)) { None } else { (if (!(xav_air_p1_check_call_args(tvs, nth(0, out_st), nth(1, term), fn_name, bname)).is_none()) { xav_air_p1_check_call_args(tvs, nth(0, out_st), nth(1, term), fn_name, bname) } else { (if ((nth(2, out_st)).len() > 0) { concat(fn_name, "/", bname, ": Alloc-Init-Tag violation: untagged l.alloc ptr '", head(map_keys(nth(2, out_st))), "' live at safepointing ", nth(1, term)) } else { None }) }) }) });
            if (!e_tc.is_none()) {
                e_tc
            } else {
                let tsids = xav_air_tgts_to_ids(ttgts, b2i, None);
                let hsids = xav_air_tgts_to_ids(xav_air_collect_inst_blk_refs(insts, None), b2i, None);
                let (im1, wl1) = xav_air_p1_prop_succs(tsids, out_st, None, in_m, rem);
                let (im2, wl2) = xav_air_p1_prop_succs(hsids, out_st, true, im1, wl1);
                xav_air_p1_wl_loop(wl2, blk_m, b2i, fn_eff_map, im2, fn_name, al_wrap((steps - 1)))
            }
        }
    }
}

/// Map a list of `(block-name . args)` edge targets to their numeric block IDs via `b2i`.
pub fn xav_air_tgts_to_ids(tgts: Vec<(String, Vec<Val>)>, b2i: XaiStrIntMap, acc: XaiIntList) -> XaiIntList {
    if tgts.is_none() {
        reverse(acc)
    } else {
        xav_air_tgts_to_ids(tail(tgts), b2i, cons(b2i.get(head(head(tgts))), acc))
    }
}

/// Build a block-ID-to-block-record lookup map for O(1) block access during worklist verification.
pub fn xav_air_index_blks_m(blks: Vec<Val>, m: XaiInstMap) -> XaiInstMap {
    if blks.is_none() {
        m
    } else {
        xav_air_index_blks_m(tail(blks), map_put(m, nth(0, head(blks)), head(blks)))
    }
}

/// Verify a single parsed AIR (func ...) form
pub fn xav_air_verify_fn_form(fform: Val, fn_eff_map: XaiStrSet) -> Val {
    if (!(pairp(fform) && (xav_air_id(head(fform)) == "func") && (xav_list_len(fform) >= 6))) {
        (None, "malformed (func ...) form")
    } else {
        let fn_name = xav_air_id(nth(1, fform));
        let pform = nth(2, fform);
        let arr = xav_air_id(nth(3, fform));
        let body0 = tail(tail(tail(tail(tail(fform)))));
        if fn_name.is_none() {
            (None, "invalid AIR function name")
        } else if (!(arr == "->")) {
            (None, concat(fn_name, ": expected '->' in func signature"))
        } else {
            let (ok_fp, fparams, err_fp) = (if pform.is_none() { (true, None, None) } else { xav_air_parse_params_loop(pform, None) });
            if ok_fp.is_none() {
                (None, concat(fn_name, ": ", err_fp))
            } else {
                let bforms = if (pairp(body0) && pairp(head(body0)) && (xav_air_id(head(head(body0))) == "attrs")) {
                    tail(body0)
                } else {
                    body0
                };
                let (ok_bs, blks, b2i, b2a, b2h, err_bs) = xav_air_parse_blocks_loop(bforms, 0, None, HashMap::new(), HashMap::new(), HashMap::new(), fn_name);
                if ok_bs.is_none() {
                    (None, err_bs)
                } else {
                    let (ok_cfg, succs_m, preds_m, err_cfg) = xav_air_build_cfg_loop(blks, b2i, b2a, b2h, fn_name, HashMap::new(), HashMap::new());
                    if ok_cfg.is_none() {
                        (None, err_cfg)
                    } else {
                        let fp_m = xav_air_p1_add_param_ptrs_all(fparams, HashMap::new());
                        let init_db = xav_air_init_fp_map(fparams, 0, HashMap::new());
                        let init_dp = xav_air_init_fp_map(fparams, -1, HashMap::new());
                        let init_vt = xav_air_init_fp_ty(fparams, HashMap::new());
                        let (ok_d, def_blk, def_pos, val_ty, err_d) = xav_air_collect_all_defs(blks, fp_m, init_db, init_dp, init_vt, fn_name);
                        if ok_d.is_none() {
                            (None, err_d)
                        } else {
                            let (rpo, reach) = xav_air_rpo_loop(vec![cons(0, al_map_get_or(succs_m, 0, None))], succs_m, map_put(HashMap::new(), 0, true), None);
                            let dom0 = xav_air_init_dom_loop(rpo, reach, HashMap::new());
                            let max_it = al_wrap((al_wrap((4 * xav_list_len(rpo))) + 64));
                            let (ok_dom, dom_m, dom_conv_err) = xav_air_dom_fixpt(rpo, reach, preds_m, dom0, max_it, fn_name);
                            if ok_dom.is_none() {
                                (None, dom_conv_err)
                            } else {
                                let dom_err = xav_air_check_all_dom(blks, reach, dom_m, def_blk, def_pos, fn_name);
                                if (!dom_err.is_none()) {
                                    (None, dom_err)
                                } else {
                                    let blk_m = xav_air_index_blks_m(blks, HashMap::new());
                                    let e_defd = xav_air_p1_add_param_ptrs(fparams, HashMap::new());
                                    let in0 = map_put(HashMap::new(), 0, vec![e_defd, HashMap::new(), HashMap::new()]);
                                    let p1_err = xav_air_p1_wl_loop(vec![0], blk_m, b2i, fn_eff_map, in0, fn_name, 20000);
                                    if (!p1_err.is_none()) {
                                        (None, p1_err)
                                    } else {
                                        (true, "OK")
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

/// Mark every parameter name in `ps` in a lookup set (used to identify entry function parameters).
pub fn xav_air_p1_add_param_ptrs_all(ps: XaiStrPairList, m: XaiStrSet) -> XaiStrSet {
    xav_list_fold((|acc: XaiStrSet, p: XaiStrPair| -> XaiStrSet {
        map_put(acc, head(p), true)
    }), m, ps)
}

/// Initialize an SSA metadata map (`def-blk` or `def-pos`) with a uniform value `val` for all function parameters.
pub fn xav_air_init_fp_map<K, A, V>(ps: Vec<(K, A)>, val: V, m: HashMap<K, V>) -> HashMap<K, V> {
    xav_list_fold((|acc: HashMap<K, V>, p: (K, A)| -> HashMap<K, V> {
        map_put(acc, head(p), val)
    }), m, ps)
}

/// Seed the SSA value-type map with the declared types of all function parameters.
pub fn xav_air_init_fp_ty(ps: XaiStrPairList, m: XaiStrStrMap) -> XaiStrStrMap {
    xav_list_fold((|acc: XaiStrStrMap, p: XaiStrPair| -> XaiStrStrMap {
        map_put(acc, head(p), tail(p))
    }), m, ps)
}

/// Collect function effect summary map (fname -> alloc/move/hp-p) and list of func forms, rejecting dotted tails.
pub fn xav_air_scan_mod_items(items: Val, fns: Vec<Val>, fn_eff_map: XaiStrSet) -> (bool, Vec<Val>, XaiStrSet, Option<String>) {
    if items.is_none() {
        (true, reverse(fns), fn_eff_map, None)
    } else if (!pairp(items)) {
        (None, None, fn_eff_map, "malformed air-module item list (dotted tail)")
    } else {
        let it = head(items);
        if (pairp(it) && (xav_air_id(head(it)) == "func")) {
            if (xav_list_len(it) < 6) {
                (None, None, fn_eff_map, "malformed (func ...) form")
            } else {
                let fn_name = xav_air_id(nth(1, it));
                let body0 = tail(tail(tail(tail(tail(it)))));
                let has_attrs = (pairp(body0) && (pairp(head(body0)) && (xav_air_id(head(head(body0))) == "attrs")));
                if (al_truthy(has_attrs) &&
                    ((xav_list_len(head(body0)) < 1) || (!al_truthy(xav_air_clauses_proper_p(tail(head(body0))))))) {
                    (None, None, fn_eff_map, "malformed function (attrs ...) form")
                } else {
                    let alloc_p = (if al_truthy(has_attrs) { xav_air_fn_has_alloc_eff_p(tail(head(body0))) } else { None });
                    xav_air_scan_mod_items(tail(items), cons(it, fns), (if fn_name.is_none() { fn_eff_map } else { map_put(fn_eff_map, fn_name, alloc_p) }))
                }
            }
        } else {
            xav_air_scan_mod_items(tail(items), fns, fn_eff_map)
        }
    }
}

/// Verify every AIR `(func ...)` form in a module against `fn-eff-map`, stopping on the first failure and counting verified functions.
pub fn xav_air_verify_fns_loop(fns: Vec<Val>, fn_eff_map: XaiStrSet, cnt: i64) -> (bool, String, i64) {
    if fns.is_none() {
        (true, "OK", cnt)
    } else {
        let (ok, err) = xav_air_verify_fn_form(head(fns), fn_eff_map);
        if ok.is_none() {
            (None, err, cnt)
        } else {
            xav_air_verify_fns_loop(tail(fns), fn_eff_map, al_wrap((cnt + 1)))
        }
    }
}

/// Compute actual transitive safepointing effects from function bodies (never blindly trust attrs!)
pub fn xav_air_eff_raw_inst_sp_p(form: Val, fn_eff_map: XaiStrSet) -> bool {
    if (!pairp(form)) {
        None
    } else {
        let (ok, ins, _e) = xav_air_parse_inst(form);
        if ok.is_none() {
            None
        } else {
            al_or(
                xav_air_inst_is_safepoint_p(ins, fn_eff_map),
                || xav_air_term_is_safepoint_p(ins, fn_eff_map)
            )
        }
    }
}

/// Scan a block's raw statements to detect whether any instruction or terminator may reach a GC safepoint under `fn-eff-map`.
pub fn xav_air_eff_scan_stmts(stmts: Val, fn_eff_map: XaiStrSet) -> bool {
    if (!pairp(stmts)) {
        None
    } else if al_truthy(xav_air_eff_raw_inst_sp_p(head(stmts), fn_eff_map)) {
        true
    } else {
        xav_air_eff_scan_stmts(tail(stmts), fn_eff_map)
    }
}

/// Scan all `(block ...)` forms of a function to test whether its body contains any direct or transitive safepoint.
pub fn xav_air_eff_scan_blks(blks: Val, fn_eff_map: XaiStrSet) -> bool {
    if (!pairp(blks)) {
        None
    } else if (pairp(head(blks)) &&
        (xav_air_id(head(head(blks))) == "block") &&
        (xav_list_len(head(blks)) >= 4) &&
        al_truthy(xav_air_eff_scan_stmts(tail(tail(tail(head(blks)))), fn_eff_map))) {
        true
    } else {
        xav_air_eff_scan_blks(tail(blks), fn_eff_map)
    }
}

/// Skip optional function `(attrs ...)` and check whether an AIR function's body can trigger a safepoint under the current effect map.
pub fn xav_air_eff_fn_body_sp_p(fn_form: Val, fn_eff_map: XaiStrSet) -> bool {
    if (!(pairp(fn_form) && (xav_list_len(fn_form) >= 6))) {
        None
    } else {
        let body0 = tail(tail(tail(tail(tail(fn_form)))));
        let blks = if (pairp(body0) && pairp(head(body0)) && (xav_air_id(head(head(body0))) == "attrs")) {
            tail(body0)
        } else {
            body0
        };
        xav_air_eff_scan_blks(blks, fn_eff_map)
    }
}

/// Run one monotone pass marking AIR functions as safepointing whenever their bodies call an already-marked callee or allocating op.
pub fn xav_air_eff_pass(fns: Vec<Val>, fn_eff_map: XaiStrSet, changed: bool) -> Val {
    if fns.is_none() {
        (fn_eff_map, changed)
    } else {
        let fn_form = head(fns);
        let fname = xav_air_id(nth(1, fn_form));
        if (fname.is_none() || al_truthy(al_map_get_or(fn_eff_map, fname, None))) {
            xav_air_eff_pass(tail(fns), fn_eff_map, changed)
        } else if al_truthy(xav_air_eff_fn_body_sp_p(fn_form, fn_eff_map)) {
            xav_air_eff_pass(tail(fns), map_put(fn_eff_map, fname, true), true)
        } else {
            xav_air_eff_pass(tail(fns), fn_eff_map, changed)
        }
    }
}

/// Compute the transitive safepoint effect closure across all functions in an AIR module so callees cannot lie about `nogc`/purity.
pub fn xav_air_eff_fixpt(fns: Vec<Val>, fn_eff_map: XaiStrSet, iters: i64) -> Val {
    if (iters <= 0) {
        (None, fn_eff_map, "AIR transitive safepoint effect closure did not converge")
    } else {
        let (m2, ch) = xav_air_eff_pass(fns, fn_eff_map, None);
        if ch.is_none() {
            (true, m2, None)
        } else {
            xav_air_eff_fixpt(fns, m2, al_wrap((iters - 1)))
        }
    }
}

/// Verify a parsed (air-module ...) S-expression
pub fn xav_air_verify_mod(mod_form: Val) -> Val {
    if ((!pairp(mod_form)) ||
        (!(xav_air_id(head(mod_form)) == "air-module")) ||
        (xav_list_len(mod_form) < 2)) {
        (None, "expected (air-module <name> ...)", 0)
    } else {
        let (ok_s, fns, fn_eff0, err_s) = xav_air_scan_mod_items(tail(tail(mod_form)), None, HashMap::new());
        if ok_s.is_none() {
            (None, err_s, 0)
        } else if fns.is_none() {
            (None, "air-module contains zero functions", 0)
        } else {
            let (ok_e, fn_eff_map, err_e) = xav_air_eff_fixpt(fns, fn_eff0, al_wrap((xav_list_len(fns) + 4)));
            if ok_e.is_none() {
                (None, err_e, 0)
            } else {
                xav_air_verify_fns_loop(fns, fn_eff_map, 0)
            }
        }
    }
}

/// Check structure and operand bounds for AIR-emitted x86-64 MIR, including extended opcodes (AIR SIMD 164..176).
pub fn xav_amir_check_inst_bounds(ins: Val, fn_name: String, idx: i64, local_lbls: XaiStrSet, fn_entries: XaiStrSet) -> Val {
    if (!pairp(ins)) {
        concat(fn_name, "@", idx.to_string(), ": MIR instruction is not a list")
    } else {
        let op = head(ins);
        let alen = xav_list_len(ins);
        if ((!numberp(op)) || (op < 0) || (op > 176) || (op == 146) || (op == 147) || (op == 149)) {
            concat(fn_name, "@", idx.to_string(), ": MIR opcode out of range 0..176: ", op.to_string())
        } else if (((op >= 164) && (op <= 170)) || (op == 173)) {
            if ((alen == 3) && al_truthy(xav_reg_ok_p(nth(1, ins))) && al_truthy(xav_reg_ok_p(nth(2, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid SIMD reg-reg operand in op ", op.to_string())
            }
        } else if (op == 171) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_i32_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid vpmovsxdq-ym operand in op 171")
            }
        } else if ((op == 172) || (op == 174) || (op == 175) || (op == 176)) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid VEX yyy operand in op ", op.to_string())
            }
        } else if ((op == 40) || (op == 42) || (op == 44) || (op == 120)) {
            if (!(((alen == 4) || (alen == 5)) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins))) &&
                ((alen == 4) || al_truthy(xav_i32_ok_p(nth(4, ins)))))) {
                concat(fn_name, "@", idx.to_string(), ": invalid SIB load operand in op ", op.to_string())
            } else if (nth(3, ins) == 4) {
                concat(fn_name, "@", idx.to_string(), ": forbidden rsp (reg 4) as SIB index in op ", op.to_string())
            } else {
                None
            }
        } else if ((op == 41) || (op == 43) || (op == 45)) {
            if (!(((alen == 4) || (alen == 5)) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins))) &&
                ((alen == 4) || al_truthy(xav_i32_ok_p(nth(4, ins)))))) {
                concat(fn_name, "@", idx.to_string(), ": invalid SIB store operand in op ", op.to_string())
            } else if (nth(2, ins) == 4) {
                concat(fn_name, "@", idx.to_string(), ": forbidden rsp (reg 4) as SIB index in op ", op.to_string())
            } else {
                None
            }
        } else if (op == 140) {
            if ((alen == 3) && al_truthy(xav_valid_cc_p(nth(1, ins))) && al_truthy(xav_reg_ok_p(nth(2, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid setcc operand in op 140")
            }
        } else if (op == 141) {
            if ((alen == 2) && al_truthy(xav_reg_ok_p(nth(1, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid movzx-rb operand in op 141")
            }
        } else if (op == 142) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_i32_ok_p(nth(2, ins))) &&
                al_truthy(xav_i32_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid mov-mi64 operand in op 142")
            }
        } else if (op == 143) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_i32_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid movzx-rm16 operand in op 143")
            }
        } else if (op == 144) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_i32_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid mov-mr16 operand in op 144")
            }
        } else if (op == 145) {
            if ((alen == 4) &&
                numberp(nth(1, ins)) &&
                ((nth(1, ins) == 8) || (nth(1, ins) == 16) || (nth(1, ins) == 32)) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid movsx-rr operand in op 145")
            }
        } else if (op == 148) {
            if (!((alen == 6) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins))) &&
                numberp(nth(4, ins)) &&
                (nth(4, ins) >= 0) &&
                (nth(4, ins) <= 3) &&
                al_truthy(xav_i32_ok_p(nth(5, ins))))) {
                concat(fn_name, "@", idx.to_string(), ": invalid lea-sib operand in op 148")
            } else if (nth(3, ins) == 4) {
                concat(fn_name, "@", idx.to_string(), ": forbidden rsp (reg 4) as lea-sib index in op 148")
            } else {
                None
            }
        } else if (op == 150) {
            if ((alen == 3) && al_truthy(xav_i32_ok_p(nth(1, ins))) && al_truthy(xav_i32_ok_p(nth(2, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid mov-gsi64 operand in op 150")
            }
        } else if (op == 151) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_i32_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid movdqu-mx operand in op 151")
            }
        } else if ((op == 152) ||
            (op == 153) ||
            (op == 154) ||
            (op == 156) ||
            (op == 158) ||
            (op == 159) ||
            (op == 160)) {
            if ((alen == 3) && al_truthy(xav_reg_ok_p(nth(1, ins))) && al_truthy(xav_reg_ok_p(nth(2, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid SSE/SHA-NI reg-reg operand in op ", op.to_string())
            }
        } else if ((op == 155) || (op == 157)) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                numberp(nth(3, ins)) &&
                (nth(3, ins) >= 0) &&
                (nth(3, ins) <= 255)) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid SSE/SSSE3 xxi imm8 operand in op ", op.to_string())
            }
        } else if ((op == 161) || (op == 162)) {
            if ((alen == 4) &&
                al_truthy(xav_reg_ok_p(nth(1, ins))) &&
                al_truthy(xav_reg_ok_p(nth(2, ins))) &&
                al_truthy(xav_reg_ok_p(nth(3, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid scalar FMA operands")
            }
        } else if (op == 163) {
            if ((alen == 3) && al_truthy(xav_reg_ok_p(nth(1, ins))) && al_truthy(xav_reg_ok_p(nth(2, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid xor-rr32 operands")
            }
        } else {
            xav_check_inst_bounds(ins, fn_name, idx, local_lbls, fn_entries)
        }
    }
}

/// Validate register indices, immediates, and jump/call targets for every lowered x86-64 MIR instruction in a function.
pub fn xav_amir_check_bounds_loop(insts: Vec<Val>, idx: i64, fn_name: String, local_lbls: XaiStrSet, fn_entries: XaiStrSet) -> Val {
    if insts.is_none() {
        None
    } else {
        let e = xav_amir_check_inst_bounds(head(insts), fn_name, idx, local_lbls, fn_entries);
        if (!e.is_none()) {
            e
        } else {
            xav_amir_check_bounds_loop(tail(insts), al_wrap((idx + 1)), fn_name, local_lbls, fn_entries)
        }
    }
}

/// RW masks extending xav-inst-rw-masks for R5 opcodes 140..150
pub fn xav_amir_rw_masks(ins: Val) -> Val {
    let op = head(ins);
    match op {
        140 => {
            (0, xav_bit(nth(2, ins)), 0, 0)
        }
        141 => {
            let b = xav_bit(nth(1, ins));
            (b, b, 0, 0)
        }
        142 => {
            (xav_bit(nth(1, ins)), 0, 0, 0)
        }
        143 => {
            (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        }
        144 => {
            ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), 0, 0, 0)
        }
        145 => {
            (xav_bit(nth(3, ins)), xav_bit(nth(2, ins)), 0, 0)
        }
        148 => {
            ((xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)), 0, 0)
        }
        150 => {
            (0, 0, 0, 0)
        }
        _ => {
            xav_inst_rw_masks(ins)
        }
    }
}

/// Memory access classification extending xav-mem-access-info for R5 opcodes 142..144
pub fn xav_amir_mem_info(ins: Val) -> Val {
    let op = head(ins);
    match op {
        142 => {
            (3, nth(1, ins), nth(2, ins), 8)
        }
        143 => {
            (1, nth(2, ins), nth(3, ins), 2)
        }
        144 => {
            (4, nth(1, ins), nth(2, ins), 2)
        }
        _ => {
            xav_mem_access_info(ins)
        }
    }
}

/// AIR MIR abstract state (10-element list):
///   0: rsp           (int <= 0, multiple of 8)
///   1: nslots        (int >= 0 from prologue push-i)
///   2: flags         (bit 0=framed, 1=has-pushi, 2=rbp-saved, 3=rbx-saved, 4=r14-saved, 5=r15-saved,
///                     6=rbx-dirty, 7=r14-dirty, 8=r15-dirty, 9=in-gc-pro, 10=running-count frame: prologue
///                     header below meta-ngc, count stores (142 rbp -8 c) before safepoints, see xa-be-x64-gcd;
///                     11=r9-catch-ptr: r9 holds a checked non-null catch-frame pointer from gs:[208];
///                     12=mv-marker-ok: gs:[224]==rsp proven; 13=r11-mv-cnt: r11==gs:[216] while bit 12 set;
///                     14=mv-regs-clean: rdx/rcx/r8 untouched since user call or catch-handler entry)
///   3: alloc-mask    (16-bit mask of GPRs holding fresh heap ptrs from r12/rt_alloc or r12+8k)
///   4: r12-bump      (16-bit mask of GPRs holding r12+8k / alloc+8k)
///   5: vk            (32-bit packed value-kind: 0=uninit, 1=tagged, 2=raw, 3=any)
///   6: raw-slots     (HAMT map of rbp-off -> t|'nfx for raw/uninit or non-fixnum stack slots)
///   7: saved-offs    (HAMT map of reg-id -> rbp-off where callee-saved reg was saved)
///   8: aux           (48-bit packed provenance masks: bits 0..15 = hdr-mask, bits 16..31 = fx-mask, bits 32..47 = untag-mask)
///   9: nfx           (16-bit mask of GPRs holding known non-fixnum tagged values: nil=7, pointers, symbols)
pub fn xav_amir_mk_st(rsp: i64, nslots: i64, flags: i64, amask: i64, r12b: i64, vk: i64, rslots: XaiRslotsMap, soffs: XaiIntIntMap, aux: i64, nfx: i64) -> Vec<Val> {
    vec![rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux, nfx]
}

/// Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, `rsp`/`rbp`/`r12`/`r13` raw (`2`) and all other GPRs tagged (`1`), and empty raw/saved slot maps.
pub fn xav_amir_entry_st() -> Vec<Val> {
    xav_amir_mk_st(0, 0, 0, 4096, 0, 1515543125, HashMap::new(), HashMap::new(), 0, 0)
}

/// Test whether register `r` is marked as holding a loaded heap-object header word in packed provenance mask `aux`.
pub fn xav_amir_hdr_has_p(aux: i64, r: i64) -> bool {
    (!((aux & xav_bit(r)) == 0))
}

/// Test whether register `r` is proven to hold a fixnum (low 3 bits zero) in packed provenance mask `aux`.
pub fn xav_amir_fx_has_p(aux: i64, r: i64) -> bool {
    (!(((aux >> 16) & xav_bit(r)) == 0))
}

/// Test whether register `r` holds a proven untagged heap-object header pointer (`obj - 5|-2|-1`) in packed provenance mask `aux`.
pub fn xav_amir_untag_has_p(aux: i64, r: i64) -> bool {
    (!(((aux >> 32) & xav_bit(r)) == 0))
}

/// Pack 16-bit header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) masks into one 48-bit `aux` word.
pub fn xav_amir_pack_aux(hdr: i64, fx: i64, untag: i64) -> i64 {
    ((hdr & 65535) | (al_wrap(((fx & 65535) << 16)) | al_wrap(((untag & 65535) << 32))))
}

/// Check whether register `r` is a valid tagged heap-object pointer base for header untagging (excluding stack, nursery, raw, uninit, and proven-fixnum regs).
pub fn xav_amir_tag_ptr_base_p(r: i64, vk: i64, amask: i64, aux: i64) -> bool {
    let k = xav_vk_get(vk, r);
    (
        (!(r == 4)) &&
        (
            (!(r == 5)) &&
            (
                (!(r == 12)) &&
                (
                    (!(r == 13)) &&
                    (
                        ((amask & xav_bit(r)) == 0) &&
                        (((k == 1) || (k == 3)) && (!(al_truthy(xav_amir_fx_has_p(aux, r)))))
                    )
                )
            )
        )
    )
}

/// Update packed header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) register provenance masks across one MIR instruction to soundly allow fixnum math while blocking tag laundering.
pub fn xav_amir_step_aux(ins: Vec<Val>, prev_ins: Val, prev_aux: i64, aux: i64, vk: i64, amask: i64, wmask: i64) -> i64 {
    let op = head(ins);
    let notw = ((wmask ^ 65535) & 65535);
    let h0 = (aux & notw);
    let fx0 = ((aux >> 16) & notw);
    let u0 = ((aux >> 32) & notw);
    let h1 = (if ((op == 2) &&
        ((nth(3, ins) == -5) || (nth(3, ins) == -2) || (nth(3, ins) == -1)) &&
        al_truthy(xav_amir_tag_ptr_base_p(nth(2, ins), vk, amask, aux))) { (h0 | xav_bit(nth(1, ins))) } else { (if ((op == 2) && (nth(3, ins) == 0) && al_truthy(xav_amir_untag_has_p(aux, nth(2, ins)))) { (h0 | xav_bit(nth(1, ins))) } else { (if ((op == 1) && al_truthy(xav_amir_hdr_has_p(aux, nth(2, ins)))) { (h0 | xav_bit(nth(1, ins))) } else { h0 }) }) });
    let u1 = (if ((op == 11) &&
        ((nth(2, ins) == -5) || (nth(2, ins) == -2) || (nth(2, ins) == -1)) &&
        al_truthy(xav_amir_tag_ptr_base_p(nth(1, ins), vk, amask, aux))) { (u0 | xav_bit(nth(1, ins))) } else { (if ((op == 12) &&
        ((nth(2, ins) == 5) || (nth(2, ins) == 2) || (nth(2, ins) == 1)) &&
        al_truthy(xav_amir_tag_ptr_base_p(nth(1, ins), vk, amask, aux))) { (u0 | xav_bit(nth(1, ins))) } else { (if ((op == 14) &&
        ((nth(3, ins) == -5) || (nth(3, ins) == -2) || (nth(3, ins) == -1)) &&
        al_truthy(xav_amir_tag_ptr_base_p(nth(2, ins), vk, amask, aux))) { (u0 | xav_bit(nth(1, ins))) } else { (if ((op == 1) && al_truthy(xav_amir_untag_has_p(aux, nth(2, ins)))) { (u0 | xav_bit(nth(1, ins))) } else { u0 }) }) }) });
    let fx1 = (if ((op == 34) && (nth(2, ins) == 3)) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 4) && (al_mod(nth(2, ins), 8) == 0)) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 31) && ((nth(2, ins) & 7) == 0)) { (fx0 | xav_bit(nth(1, ins))) } else { (if (((op == 24) || (op == 27) || (op == 163)) && (nth(1, ins) == nth(2, ins))) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 77) && (nth(3, ins) == 8)) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 1) && al_truthy(xav_amir_fx_has_p(aux, nth(2, ins)))) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 37) &&
        (al_truthy(xav_amir_fx_has_p(aux, nth(1, ins))) ||
            al_truthy(xav_amir_fx_has_p(aux, nth(2, ins))))) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 12) &&
        (nth(2, ins) == 8) &&
        (!prev_ins.is_none()) &&
        (head(prev_ins) == 35) &&
        (nth(1, prev_ins) == nth(1, ins)) &&
        (nth(2, prev_ins) == 8) &&
        al_truthy(xav_amir_hdr_has_p(prev_aux, nth(1, ins)))) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 14) &&
        (nth(3, ins) == -8) &&
        (!prev_ins.is_none()) &&
        (head(prev_ins) == 35) &&
        (nth(1, prev_ins) == nth(2, ins)) &&
        (nth(2, prev_ins) == 8) &&
        al_truthy(xav_amir_hdr_has_p(prev_aux, nth(2, ins)))) { (fx0 | xav_bit(nth(1, ins))) } else { fx0 }) }) }) }) }) }) }) }) });
    xav_amir_pack_aux(h1, fx1, u1)
}

/// Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its saved-status bit in the MIR abstract state flags.
pub fn xav_amir_cs_saved_bit(r: i64) -> i64 {
    match r {
        3 => {
            8
        }
        14 => {
            16
        }
        15 => {
            32
        }
        _ => {
            0
        }
    }
}

/// Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its dirty-status bit in the MIR abstract state flags.
pub fn xav_amir_cs_dirty_bit(r: i64) -> i64 {
    match r {
        3 => {
            64
        }
        14 => {
            128
        }
        15 => {
            256
        }
        _ => {
            0
        }
    }
}

/// AIR GC-slot range: [-8*(nslots+1) .. -16] (slots 0..nslots-1; saved roots occupy first k slots!)
pub fn xav_amir_is_gc_slot_p(framed: bool, has_pushi: bool, nslots: i64, off: i64) -> bool {
    if al_truthy(framed) {
        if al_truthy(has_pushi) {
            ((nslots > 0) && ((off <= -16) && (off >= al_wrap((-8 * al_wrap((nslots + 1)))))))
        } else {
            None
        }
    } else {
        None
    }
}

/// Taint every 8-byte aligned GC root slot overlapping `[lo, hi)` within `[gc-lo, -8)` as holding raw/unrooted data.
pub fn xav_amir_taint_gc_range(lo: i64, hi: i64, gc_lo: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    let alo = (if (lo > gc_lo) { lo } else { gc_lo });
    let ahi = (if (hi < -8) { hi } else { -8 });
    if (alo >= ahi) {
        rslots
    } else {
        xav_taint_gc_loop(xav_align_down_8(alo), xav_align_down_8(al_wrap((ahi - 1))), rslots)
    }
}

/// Clamp an AIR stack store span [lo, hi) to [min(gc-lo, -408), -8) and apply coverage-aware raw tainting.
pub fn xav_amir_taint_store_range(lo: i64, hi: i64, gc_lo: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    let minlo = (if (gc_lo < -408) { gc_lo } else { -408 });
    let alo = (if (lo > minlo) { lo } else { minlo });
    let ahi = (if (hi < -8) { hi } else { -8 });
    if (alo >= ahi) {
        rslots
    } else {
        xav_taint_store_loop(xav_align_down_8(alo), xav_align_down_8(al_wrap((ahi - 1))), lo, hi, rslots)
    }
}

/// Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range.
pub fn xav_amir_rslots_has_gc_loop(ks: XaiIntList, rslots: XaiRslotsMap, framed: bool, has_pushi: bool, nslots: i64) -> bool {
    if ks.is_none() {
        None
    } else if ((!(al_eq(rslots.get(head(ks)), sym("nfx")))) &&
        al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nslots, head(ks)))) {
        true
    } else {
        xav_amir_rslots_has_gc_loop(tail(ks), rslots, framed, has_pushi, nslots)
    }
}

/// Fast-path check for whether any active GC root slot is currently tainted with raw/uninitialized data at a safepoint.
pub fn xav_amir_rslots_has_gc_p(rslots: XaiRslotsMap, framed: bool, has_pushi: bool, nslots: i64) -> bool {
    if ((!al_truthy(framed)) || (!al_truthy(has_pushi)) || (nslots <= 0) || (rslots.len() == 0)) {
        None
    } else {
        xav_amir_rslots_has_gc_loop(map_keys(rslots), rslots, framed, has_pushi, nslots)
    }
}

/// Check whether a stack write spanning `[lo, hi)` overlaps any 8-byte slot holding a saved callee-saved register.
pub fn xav_amir_soffs_overlap_p(ks: XaiIntList, soffs: XaiIntIntMap, lo: i64, hi: i64) -> bool {
    xav_list_any_p((|k: i64| -> bool {
        let off = soffs.get(k);
        ((lo < al_wrap((off + 8))) && (hi > off))
    }), ks)
}

/// True if any saved callee-saved slot [rbp+off..off+8) lies below nrsp (i.e. off < nrsp + 8).
pub fn xav_amir_soffs_popped_p(ks: XaiIntList, soffs: XaiIntIntMap, nrsp_rbp: i64) -> bool {
    xav_list_any_p((|k: i64| -> bool {
        (soffs.get(k) < nrsp_rbp)
    }), ks)
}

/// Compare every key in `ks` for identical saved-register stack offsets across two `soffs` maps.
pub fn xav_amir_soffs_eq_loop(ks: XaiIntList, a: XaiIntIntMap, b: XaiIntIntMap) -> bool {
    xav_list_all_p((|k: i64| -> bool {
        (b.contains_key(k) && (a.get(k) == b.get(k)))
    }), ks)
}

/// Return true when two callee-saved register offset maps have identical entries.
pub fn xav_amir_soffs_eq_p(a: XaiIntIntMap, b: XaiIntIntMap) -> bool {
    (if (a.len() == b.len()) { xav_amir_soffs_eq_loop(map_keys(a), a, b) } else { None })
}

/// Check structural equality of two 9-field AIR MIR abstract states to detect worklist fixed-point convergence.
pub fn xav_amir_st_eq_p(s1: Vec<Val>, s2: Vec<Val>) -> bool {
    if (nth(0, s1) == nth(0, s2)) {
        if (nth(1, s1) == nth(1, s2)) {
            if (nth(2, s1) == nth(2, s2)) {
                if (nth(3, s1) == nth(3, s2)) {
                    if (nth(4, s1) == nth(4, s2)) {
                        if (nth(5, s1) == nth(5, s2)) {
                            if (nth(8, s1) == nth(8, s2)) {
                                if (nth(9, s1) == nth(9, s2)) {
                                    (if (nth(6, s1) == nth(6, s2)) { xav_amir_soffs_eq_p(nth(7, s1), nth(7, s2)) } else { None })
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
}

/// Merge AIR MIR states at CFG join: rsp, framed(1), has-pushi(2), rbp-saved(4), saved-cs(56), nslots MUST match!
pub fn xav_amir_st_merge(old: Vec<Val>, new: Vec<Val>, fn_name: String, blk: i64) -> (bool, Val) {
    let rsp1 = nth(0, old);
    let rsp2 = nth(0, new);
    let ns1 = nth(1, old);
    let ns2 = nth(1, new);
    let fl1 = nth(2, old);
    let fl2 = nth(2, new);
    if (!(rsp1 == rsp2)) {
        (None, concat(fn_name, " blk#", blk.to_string(), ": MIR stack depth mismatch at merge (", rsp1.to_string(), " vs ", rsp2.to_string(), ")"))
    } else if (!((fl1 & 1087) == (fl2 & 1087))) {
        (None, concat(fn_name, " blk#", blk.to_string(), ": MIR frame state mismatch at merge (", (fl1 & 1087).to_string(), " vs ", (fl2 & 1087).to_string(), ")"))
    } else if (al_truthy(xav_flag_p(fl1, 2)) && (!(ns1 == ns2)) && (!(al_truthy(xav_flag_p(fl1, 1024))))) {
        (None, concat(fn_name, " blk#", blk.to_string(), ": MIR nslots mismatch at merge (", ns1.to_string(), " vs ", ns2.to_string(), ")"))
    } else if (!(al_truthy(xav_amir_soffs_eq_p(nth(7, old), nth(7, new))))) {
        (None, concat(fn_name, " blk#", blk.to_string(), ": MIR saved-root slot offsets mismatch at merge"))
    } else {
        let struct_fl = (fl1 & 1087);
        let dirty_fl = ((fl1 | fl2) & 448);
        let pro_fl = ((fl1 & fl2) & 31232);
        let mfl = ((struct_fl | (dirty_fl | pro_fl)) | al_wrap(((if (xav_hi(fl1) > xav_hi(fl2)) { xav_hi(fl1) } else { xav_hi(fl2) }) << 16)));
        (true, xav_amir_mk_st(rsp1, (if (ns2 < ns1) { ns2 } else { ns1 }), mfl, (nth(3, old) & nth(3, new)), (nth(4, old) & nth(4, new)), xav_vk_join(nth(5, old), nth(5, new)), xav_rslots_merge(nth(6, old), nth(6, new)), nth(7, old), (nth(8, old) & nth(8, new)), (nth(9, old) | nth(9, new))))
    }
}

/// Running-count AIR frames (xa-be-x64-gcd, flag bit 1024): mark the slots of rbp-offset range [lo, hi) below the
/// active GC window (slots start at -16) and no deeper than -408 as 'uninit, freshly reserved or left unscanned across
/// a GC-capable call; with KEEP-RAW, slots known raw stay raw.
pub fn xav_amir_uninit_below_window(lo: Val, hi: Val, nslots: Val, rslots: Val, keep_raw: Val) -> Val {
    let top = (if (nslots > 0) { al_wrap((-8 * al_wrap((nslots + 1)))) } else { -8 });
    let h = (if (hi < top) { hi } else { top });
    let l = (if (lo > -408) { lo } else { -408 });
    if (l >= h) {
        rslots
    } else {
        xav_uninit_range_loop(xav_align_down_8(al_wrap((h - 1))), (al_wrap((l + 7)) & -8), rslots, keep_raw)
    }
}

/// True when the rbp-offset byte range [lo, lo+w) overlaps a GC slot of an n-slot AIR frame (slot i at -16-8i)
/// marked 'uninit: never written since reserved, or left unscanned across a GC-capable call.
pub fn xav_amir_uninit_gc_read_p(rslots: Val, lo: Val, w: Val, n: Val) -> Val {
    let s = xav_align_down_8(lo);
    if (s >= al_wrap((lo + w))) {
        None
    } else if ((s <= -16) && (s >= al_wrap((-8 * al_wrap((n + 1))))) && al_eq(rslots.get(s), sym("uninit"))) {
        true
    } else {
        xav_amir_uninit_gc_read_p(rslots, al_wrap((s + 8)), al_wrap((w - al_wrap((al_wrap((s + 8)) - lo)))), n)
    }
}

/// AIR GC-root window check at a GC call: a raw-tagged slot below HI (scanned on some path) or an 'uninit slot below
/// LO (scanned on every path) holds a value the GC must not see.
pub fn xav_amir_rslots_bad_loop(ks: Val, rslots: Val, framed: Val, has_pushi: Val, lo: Val, hi: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy({
        let v = rslots.get(head(ks));
        if al_eq(v, sym("nfx")) {
            None
        } else if al_eq(v, sym("uninit")) {
            xav_amir_is_gc_slot_p(framed, has_pushi, lo, head(ks))
        } else {
            xav_amir_is_gc_slot_p(framed, has_pushi, hi, head(ks))
        }
    }) {
        true
    } else {
        xav_amir_rslots_bad_loop(tail(ks), rslots, framed, has_pushi, lo, hi)
    }
}

/// True when an AIR GC call would scan a bad slot (see xav-amir-rslots-bad-loop); HI below LO counts as LO.
pub fn xav_amir_rslots_bad_p(rslots: Val, framed: Val, has_pushi: Val, lo: Val, hi: Val) -> Val {
    let h = (if (hi > lo) { hi } else { lo });
    if ((!al_truthy(framed)) || (!al_truthy(has_pushi)) || (h <= 0) || (rslots.len() == 0)) {
        None
    } else {
        xav_amir_rslots_bad_loop(map_keys(rslots), rslots, framed, has_pushi, lo, h)
    }
}

/// AIR running GC slot count store (142 rbp -8 c): only in a running-count frame body (bit 1024, prologue done), never
/// below its saved callee roots, within the allocated stack, and never covering a raw/uninit slot (all slots below the
/// new count must hold GC-safe values).
pub fn xav_amir_count_store(ins: Val, st: Val, fn_name: Val, idx: Val) -> Val {
    let c = nth(3, ins);
    let rsp = nth(0, st);
    let flags = nth(2, st);
    let soffs = nth(7, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    if (!(al_truthy(framed) &&
        al_truthy(has_pushi) &&
        al_truthy(xav_flag_p(flags, 1024)) &&
        (!(al_truthy(xav_flag_p(flags, 512)))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count store outside a running-count frame body"))
    } else if (c < soffs.len()) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " below the saved callee roots"))
    } else if (c > 50) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " above the running-count limit 50"))
    } else if (rsp > al_wrap((-8 * al_wrap((c + 2))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " exceeds allocated stack rsp=", rsp.to_string()))
    } else if al_truthy(xav_amir_rslots_has_gc_p(nth(6, st), framed, has_pushi, c)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": GC slot count ", c.to_string(), " covers a raw/uninit slot"))
    } else {
        (true, xav_amir_mk_st(rsp, c, xav_hi_set(flags, c), nth(3, st), nth(4, st), nth(5, st), nth(6, st), soffs, nth(8, st), nth(9, st)), None)
    }
}

/// Update value-kind, raw-slots & nfx for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!)
pub fn xav_amir_update_vkind(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, rsp: i64, framed: bool, has_pushi: bool, nslots: i64, amask: i64, aux: i64, vk: i64, rslots: XaiRslotsMap, nfx: i64, code_lbls: XaiStrSet) -> Val {
    let op = head(ins);
    let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
    match op {
        140 => {
            let d = nth(2, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
        }
        141 | 143 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
        }
        145 => {
            let d = nth(2, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
        }
        142 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let imm = nth(3, ins);
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                if (((roff & 7) == 0) && (roff <= -16)) {
                    if (imm == 7) {
                        (vk, map_put(rslots, roff, sym("nfx")), nfx)
                    } else if (al_mod(imm, 8) == 0) {
                        (vk, (if rslots.contains_key(roff) { map_del(rslots, roff) } else { rslots }), nfx)
                    } else {
                        (vk, map_put(rslots, roff, true), nfx)
                    }
                } else {
                    (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 8)), gc_lo, rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        144 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 2)), gc_lo, rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        148 => {
            let dst = nth(1, ins);
            let base = nth(2, ins);
            let idx = nth(3, ins);
            let disp = nth(5, ins);
            let bk = xav_vk_get(vk, base);
            let ik = xav_vk_get(vk, idx);
            let k = (if ((bk == 2) ||
                (ik == 2) ||
                al_truthy(xav_nfx_p(nfx, base)) ||
                al_truthy(xav_nfx_p(nfx, idx)) ||
                (!((disp & 7) == 0))) { 2 } else { (if ((bk == 1) && (ik == 1)) { 1 } else { 3 }) });
            (xav_vk_set(vk, dst, k), rslots, xav_nfx_clr(nfx, dst))
        }
        150 => {
            (vk, rslots, nfx)
        }
        12 => {
            let dst = nth(1, ins);
            let imm = nth(2, ins);
            if ((imm == 8) &&
                (!prev_ins.is_none()) &&
                (head(prev_ins) == 35) &&
                (nth(1, prev_ins) == dst) &&
                (nth(2, prev_ins) == 8) &&
                al_truthy(xav_amir_hdr_has_p(prev_aux, dst))) {
                (xav_vk_set(vk, dst, 1), rslots, xav_nfx_clr(nfx, dst))
            } else {
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls)
            }
        }
        37 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            let is_fx_prod = al_or(xav_amir_fx_has_p(aux, d), || xav_amir_fx_has_p(aux, s));
            if al_truthy(is_fx_prod) {
                (xav_vk_set(vk, d, 1), rslots, xav_nfx_clr(nfx, d))
            } else {
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls)
            }
        }
        11 => {
            let dst = nth(1, ins);
            let imm = nth(2, ins);
            if ((!((amask & xav_bit(dst)) == 0)) && (imm >= 1) && (imm <= 6)) {
                (xav_vk_set(vk, dst, 1), rslots, xav_nfx_set(nfx, dst))
            } else {
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls)
            }
        }
        14 => {
            let dst = nth(1, ins);
            let base = nth(2, ins);
            let disp = nth(3, ins);
            if ((!((amask & xav_bit(base)) == 0)) && (!((disp & 7) == 0))) {
                (xav_vk_set(vk, dst, 1), rslots, xav_nfx_set(nfx, dst))
            } else if ((disp == -8) &&
                (!prev_ins.is_none()) &&
                (head(prev_ins) == 35) &&
                (nth(1, prev_ins) == base) &&
                (nth(2, prev_ins) == 8) &&
                al_truthy(xav_amir_hdr_has_p(prev_aux, base))) {
                (xav_vk_set(vk, dst, 1), rslots, xav_nfx_clr(nfx, dst))
            } else {
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls)
            }
        }
        2 => {
            let dst = nth(1, ins);
            let base = nth(2, ins);
            let off = nth(3, ins);
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                if (((roff & 7) == 0) && (roff <= -16)) {
                    let rtag = rslots.get(roff);
                    (xav_vk_set(vk, dst, (if al_eq(rtag, sym("nfx")) { 1 } else { (if al_eq(rtag, sym("uninit")) { 3 } else { (if (!rtag.is_none()) { 2 } else { (if al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nslots, roff)) { 1 } else { 3 }) }) }) })), rslots, xav_nfx_put(nfx, dst, al_eq(rtag, sym("nfx"))))
                } else {
                    (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
                }
            } else {
                (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
            }
        }
        3 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let src = nth(3, ins);
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                if (((roff & 7) == 0) && (roff <= -16)) {
                    let sk = xav_vk_get(vk, src);
                    if ((sk == 2) || (sk == 0)) {
                        (vk, map_put(rslots, roff, true), nfx)
                    } else if al_truthy(xav_nfx_p(nfx, src)) {
                        (vk, map_put(rslots, roff, sym("nfx")), nfx)
                    } else {
                        (vk, (if rslots.contains_key(roff) { map_del(rslots, roff) } else { rslots }), nfx)
                    }
                } else {
                    (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 8)), gc_lo, rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        39 | 136 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let width = (if (op == 136) { 4 } else { 1 });
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                (vk, xav_amir_taint_store_range(roff, al_wrap((roff + width)), gc_lo, rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        72 | 73 | 74 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let d = (if (op == 74) { 0 } else { nth(3, ins) });
            let nrslots = if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                {
                    let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                    xav_amir_taint_store_range(roff, al_wrap((roff + 8)), gc_lo, rslots)
                }
            } else {
                rslots
            };
            (xav_vk_set(vk, d, 3), nrslots, xav_nfx_clr(nfx, d))
        }
        96 | 98 | 107 | 115 | 122 | 128 | 151 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let width = {
                match op {
                    115 => {
                        4
                    }
                    96 => {
                        8
                    }
                    98 | 151 => {
                        16
                    }
                    _ => {
                        32
                    }
                }
            };
            if (al_truthy(framed) && ((base == 5) || (base == 4))) {
                let roff = (if (base == 5) { off } else { al_wrap((al_wrap((rsp + 8)) + off)) });
                (vk, xav_amir_taint_store_range(roff, al_wrap((roff + width)), gc_lo, rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        _ => {
            xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls)
        }
    }
}

/// Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
pub fn xav_amir_step_inst(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let amask = nth(3, st);
    let r12b = nth(4, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let soffs = nth(7, st);
    let aux = nth(8, st);
    let nfx = nth(9, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    let rbp_saved = xav_flag_p(flags, 4);
    let in_gc_pro = xav_flag_p(flags, 512);
    let strict_noalloc = nth(0, rt_tbls);
    let (_rmask, wmask, _xrm, _xwm) = xav_amir_rw_masks(ins);
    let (mkind, base, disp, width) = xav_amir_mem_info(ins);
    let is_wr = ((mkind == 3) || ((mkind == 4) || (mkind == 5)));
    let is_flt = (mkind == 5);
    let is_sib_wr = (mkind == 7);
    let is_bd = ((mkind >= 1) && (mkind <= 5));
    let rbp_off = (if (base == 5) { disp } else { al_wrap((al_wrap((rsp + 8)) + disp)) });
    let rbp_end = al_wrap((rbp_off + width));
    let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
    let nhi = (if (xav_hi(flags) > nslots) { xav_hi(flags) } else { nslots });
    let gc_hi = al_wrap((-8 * al_wrap((nhi + 1))));
    let is_uncounted_cs_save = if al_truthy(framed) {
        if al_truthy(has_pushi) {
            (
                (nslots == 0) &&
                (
                    (op == 3) &&
                    (
                        (base == 5) &&
                        (
                            (!(xav_amir_cs_saved_bit(nth(3, ins)) == 0)) &&
                            (
                                (!(al_truthy(xav_flag_p(flags, xav_amir_cs_saved_bit(nth(3, ins)))))) &&
                                (!(al_truthy(xav_flag_p(flags, xav_amir_cs_dirty_bit(nth(3, ins))))))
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
    };
    if ((op == 142) && al_eq(nth(1, ins), 5) && al_eq(nth(2, ins), -8)) {
        xav_amir_count_store(ins, st, fn_name, idx)
    } else if (al_truthy(xav_flag_p(flags, 1024)) &&
        al_truthy(framed) &&
        ((mkind == 1) || (mkind == 2)) &&
        ((base == 5) || (base == 4)) &&
        (meta_ngc > 0) &&
        al_truthy(xav_amir_uninit_gc_read_p(rslots, rbp_off, width, meta_ngc))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": read of a GC slot never written or left unscanned across a GC call"))
    } else if (al_truthy(xav_flag_p(flags, 1024)) &&
        al_truthy(framed) &&
        (op == 14) &&
        (nth(2, ins) == 5) &&
        (meta_ngc > 0) &&
        (nth(3, ins) <= -16) &&
        (nth(3, ins) >= al_wrap((-8 * al_wrap((meta_ngc + 1))))) &&
        (nth(3, ins) < gc_lo)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": address of GC slot [rbp", (nth(3, ins)).to_string(), "] escapes outside the counted window (nslots=", nslots.to_string(), ")"))
    } else if (al_truthy(is_sib_wr) && ((base == 5) || (base == 4))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden SIB store via ", xav_reg_name(base)))
    } else if (al_truthy(is_bd) && (!al_truthy(framed)) && (base == 4) && (disp < 0)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unframed access [rsp+", disp.to_string(), "] below rsp"))
    } else if (al_truthy(is_bd) &&
        (!al_truthy(framed)) &&
        al_truthy(is_wr) &&
        (base == 4) &&
        al_truthy(if al_truthy(rbp_saved) {
            (al_wrap((al_wrap((rsp + disp)) + width)) > -8)
        } else {
            (al_wrap((al_wrap((rsp + disp)) + width)) > 0)
        })) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unframed write overlaps saved rbp/caller frame"))
    } else if (al_truthy(is_bd) && (!al_truthy(framed)) && al_truthy(is_wr) && (base == 5)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unframed write through caller [rbp+", disp.to_string(), "]"))
    } else if (al_truthy(is_bd) &&
        al_truthy(framed) &&
        ((base == 5) || (base == 4)) &&
        (rbp_off < al_wrap((rsp + 8)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": frame access below current rsp"))
    } else if (al_truthy(is_bd) &&
        al_truthy(framed) &&
        al_truthy(is_wr) &&
        ((base == 5) || (base == 4)) &&
        (rbp_end > -8)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)"))
    } else if (al_truthy(is_bd) &&
        al_truthy(framed) &&
        al_truthy(is_wr) &&
        ((base == 5) || (base == 4)) &&
        (!al_truthy(is_uncounted_cs_save)) &&
        al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs), soffs, rbp_off, rbp_end))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 write overwrites saved callee-saved register slot"))
    } else if (al_truthy(is_bd) &&
        al_truthy(framed) &&
        al_truthy(has_pushi) &&
        al_truthy(is_flt) &&
        ((base == 5) || (base == 4)) &&
        (nhi > 0) &&
        (rbp_off < -8) &&
        (rbp_end > gc_hi)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R2 violation: unboxed float/SIMD write overlaps GC-root slots"))
    } else if (!((wmask & 8192) == 0)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden write to nursery limit reg r13"))
    } else if ((!((wmask & 4096) == 0)) &&
        (!(((op == 11) && (nth(1, ins) == 12) && (nth(2, ins) > 0) && ((nth(2, ins) & 7) == 0)) ||
            ((op == 14) &&
                (nth(1, ins) == 12) &&
                (!((amask & xav_bit(nth(2, ins))) == 0)) &&
                (nth(3, ins) > 0) &&
                ((nth(3, ins) & 7) == 0)) ||
            ((op == 1) && (nth(1, ins) == 12) && (!((r12b & xav_bit(nth(2, ins))) == 0)))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to nursery pointer r12"))
    } else if ((!((wmask & 32) == 0)) &&
        (!(((op == 1) &&
                (nth(1, ins) == 5) &&
                (nth(2, ins) == 4) &&
                (!al_truthy(framed)) &&
                (rsp == -8) &&
                al_truthy(rbp_saved)) ||
            ((op == 19) && (nth(1, ins) == 5) && al_truthy(rbp_saved) && (rsp == -8))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to frame pointer rbp"))
    } else {
        let w_cs = (wmask & 49160);
        let saved_cs_regs = ((if al_truthy(xav_flag_p(flags, 8)) { 8 } else { 0 }) | ((if al_truthy(xav_flag_p(flags, 16)) { 16384 } else { 0 }) | (if al_truthy(xav_flag_p(flags, 32)) { 32768 } else { 0 })));
        let unsaved_w = (w_cs & (saved_cs_regs ^ 65535));
        if (!(unsaved_w == 0)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: write to unsaved callee-saved reg ", xav_reg_name(xav_first_bit_loop(unsaved_w, 0))))
        } else {
            let is_rest_3 = (
                (op == 2) &&
                (
                    (nth(1, ins) == 3) &&
                    ((nth(2, ins) == 5) && (soffs.contains_key(3) && (nth(3, ins) == soffs.get(3))))
                )
            );
            let is_rest_14 = (
                (op == 2) &&
                (
                    (nth(1, ins) == 14) &&
                    ((nth(2, ins) == 5) && (soffs.contains_key(14) && (nth(3, ins) == soffs.get(14))))
                )
            );
            let is_rest_15 = (
                (op == 2) &&
                (
                    (nth(1, ins) == 15) &&
                    ((nth(2, ins) == 5) && (soffs.contains_key(15) && (nth(3, ins) == soffs.get(15))))
                )
            );
            let f1 = (if al_truthy(is_rest_3) { xav_flag_clr(flags, 64) } else { (if (!((wmask & 8) == 0)) { xav_flag_set(flags, 64) } else { flags }) });
            let f2 = (if al_truthy(is_rest_14) { xav_flag_clr(f1, 128) } else { (if (!((wmask & 16384) == 0)) { xav_flag_set(f1, 128) } else { f1 }) });
            let f3 = (if al_truthy(is_rest_15) { xav_flag_clr(f2, 256) } else { (if (!((wmask & 32768) == 0)) { xav_flag_set(f2, 256) } else { f2 }) });
            let f3b = (if (!((wmask & 512) == 0)) { xav_flag_clr(f3, 2048) } else { f3 });
            let mv_cmov_p = xav_amir_mv_cmov_ok_p(prev_ins, ins, if al_truthy(xav_flag_p(f3b, 4096)) {
                (if al_truthy(xav_flag_p(f3b, 8192)) { xav_flag_p(f3b, 16384) } else { None })
            } else {
                None
            }, vk);
            let f3c = (if ((op == 18) ||
                (op == 19) ||
                (op == 20) ||
                (!((wmask & 16) == 0)) ||
                (((op == 71) || (op == 150)) && ((nth(1, ins) == 224) || (nth(1, ins) == 216)))) { xav_flag_clr(f3b, 28672) } else { (if ((op == 70) && (nth(1, ins) == 11) && (nth(2, ins) == 216) && al_truthy(xav_flag_p(f3b, 4096))) { xav_flag_set(f3b, 8192) } else { {
                let fc0 = (if (!((wmask & 2048) == 0)) { xav_flag_clr(f3b, 8192) } else { f3b });
                if ((!al_truthy(mv_cmov_p)) && (!((wmask & 262) == 0))) {
                    xav_flag_clr(fc0, 16384)
                } else {
                    fc0
                }
            } }) });
            let f4 = if al_truthy(is_uncounted_cs_save) {
                xav_flag_set(f3c, xav_amir_cs_saved_bit(nth(3, ins)))
            } else {
                f3c
            };
            let soffs1 = (if al_truthy(is_uncounted_cs_save) { map_put(soffs, nth(3, ins), disp) } else { soffs });
            let w12 = (!((wmask & 4096) == 0));
            let notw = ((wmask ^ 65535) & 65535);
            let am1 = {
                let a0 = ((amask & notw) | 4096);
                if ((op == 1) && (!((amask & xav_bit(nth(2, ins))) == 0))) {
                    (a0 | xav_bit(nth(1, ins)))
                } else if ((op == 14) &&
                    (!((amask & xav_bit(nth(2, ins))) == 0)) &&
                    (nth(3, ins) >= 0) &&
                    ((nth(3, ins) & 7) == 0)) {
                    (a0 | xav_bit(nth(1, ins)))
                } else {
                    a0
                }
            };
            let b1 = if al_truthy(w12) {
                0
            } else {
                {
                    let b0 = (r12b & notw);
                    if ((op == 14) &&
                        (!((amask & xav_bit(nth(2, ins))) == 0)) &&
                        (nth(3, ins) > 0) &&
                        ((nth(3, ins) & 7) == 0)) {
                        (b0 | xav_bit(nth(1, ins)))
                    } else if ((op == 11) &&
                        (nth(2, ins) > 0) &&
                        ((nth(2, ins) & 7) == 0) &&
                        ((!((amask & xav_bit(nth(1, ins))) == 0)) || (!((r12b & xav_bit(nth(1, ins))) == 0)))) {
                        (b0 | xav_bit(nth(1, ins)))
                    } else {
                        b0
                    }
                }
            };
            let aux1 = xav_amir_step_aux(ins, prev_ins, prev_aux, aux, vk, amask, wmask);
            if (op == 18) {
                let r = nth(1, ins);
                let nrsp = al_wrap((rsp - 8));
                let poff = al_wrap((nrsp + 8));
                if ((r == 5) && (al_truthy(framed) || (!(rsp == 0)) || al_truthy(rbp_saved))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical push rbp"))
                } else if (al_truthy(framed) && (!al_truthy(has_pushi)) && (rsp == -8)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: framed prologue must start with push-i nslots"))
                } else if (al_truthy(framed) &&
                    al_truthy(has_pushi) &&
                    ((poff > -16) ||
                        al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs1), soffs1, poff, al_wrap((poff + 8)))))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: push overwrites protected frame slot"))
                } else {
                    let csb = xav_amir_cs_saved_bit(r);
                    let is_pro_save = if al_truthy(framed) {
                        if al_truthy(has_pushi) {
                            if al_truthy(in_gc_pro) {
                                if (nslots > 0) {
                                    if (!(csb == 0)) {
                                        if (!(al_truthy(xav_flag_p(f4, csb)))) {
                                            xav_amir_is_gc_slot_p(framed, has_pushi, nslots, poff)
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
                    let nfl = (if ((r == 5) && (!al_truthy(framed)) && (rsp == 0) && (!al_truthy(rbp_saved))) { xav_flag_set(f4, 4) } else { (if al_truthy(is_pro_save) { xav_flag_set(f4, csb) } else { xav_flag_clr(f4, 512) }) });
                    let soffs2 = (if al_truthy(is_pro_save) { map_put(soffs1, r, poff) } else { soffs1 });
                    let nrslots = if (al_truthy(framed) && (!al_truthy(is_pro_save)) && (poff <= -16)) {
                        {
                            let rk = xav_vk_get(vk, r);
                            if ((rk == 2) || (rk == 0)) {
                                map_put(rslots, poff, true)
                            } else if al_truthy(xav_nfx_p(nfx, r)) {
                                map_put(rslots, poff, sym("nfx"))
                            } else if rslots.contains_key(poff) {
                                map_del(rslots, poff)
                            } else {
                                rslots
                            }
                        }
                    } else {
                        rslots
                    };
                    (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx), None)
                }
            } else if (op == 20) {
                let imm = nth(1, ins);
                let nrsp = al_wrap((rsp - 8));
                let poff = al_wrap((nrsp + 8));
                if (al_truthy(framed) && (!al_truthy(has_pushi)) && (rsp == -8)) {
                    if (imm < 0) {
                        (None, st, concat(fn_name, "@", idx.to_string(), ": negative prologue nslots ", imm.to_string()))
                    } else {
                        let pfl = xav_hi_set(xav_flag_set(xav_flag_set(f4, 2), 512), imm);
                        (true, xav_amir_mk_st(nrsp, imm, (if ((meta_ngc > 0) && (imm < meta_ngc)) { xav_flag_set(pfl, 1024) } else { pfl }), am1, b1, vk, rslots, soffs1, aux1, nfx), None)
                    }
                } else if (al_truthy(framed) &&
                    al_truthy(has_pushi) &&
                    ((poff > -16) ||
                        al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs1), soffs1, poff, al_wrap((poff + 8)))))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: push-i overwrites protected frame slot"))
                } else {
                    let nfl = xav_flag_clr(f4, 512);
                    let nrslots = if (al_truthy(framed) && (poff <= -16)) {
                        (if (imm == 7) { map_put(rslots, poff, sym("nfx")) } else { (if (al_mod(imm, 8) == 0) { (if rslots.contains_key(poff) { map_del(rslots, poff) } else { rslots }) } else { map_put(rslots, poff, true) }) })
                    } else {
                        rslots
                    };
                    (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx), None)
                }
            } else if (op == 19) {
                let r = nth(1, ins);
                let nrsp = al_wrap((rsp + 8));
                if (r == 4) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden pop rsp"))
                } else if (nrsp > 0) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": pop underflow (rsp > 0)"))
                } else if ((r == 5) && ((!al_truthy(rbp_saved)) || (!(rsp == -8)))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical pop rbp"))
                } else if (al_truthy(framed) &&
                    al_truthy(if al_truthy(has_pushi) {
                        if (nrsp > -16) {
                            true
                        } else {
                            xav_amir_soffs_popped_p(map_keys(soffs1), soffs1, al_wrap((nrsp + 8)))
                        }
                    } else {
                        (nrsp > -8)
                    })) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: pop rises into protected frame slot"))
                } else if (al_truthy(rbp_saved) && (!(r == 5)) && (nrsp > -8)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: pop rises above saved rbp slot"))
                } else {
                    let poff = al_wrap((rsp + 8));
                    let rtag = (if (al_truthy(framed) && (poff <= -16)) { rslots.get(poff) } else { None });
                    let nfl = (if (r == 5) { xav_flag_clr(f4, 2623) } else { xav_flag_clr(f4, 512) });
                    let nsoffs = (if (r == 5) { HashMap::new() } else { soffs1 });
                    let nrslots = (if (al_truthy(framed) && rslots.contains_key(poff)) { map_del(rslots, poff) } else { rslots });
                    let pop_vk = (if al_eq(rtag, sym("nfx")) { 1 } else { (if al_eq(rtag, sym("uninit")) { 3 } else { (if (!rtag.is_none()) { 2 } else { 3 }) }) });
                    let nnfx = xav_nfx_put(nfx, r, al_eq(rtag, sym("nfx")));
                    (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, xav_vk_set(vk, r, pop_vk), nrslots, nsoffs, aux1, nnfx), None)
                }
            } else if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) {
                (true, xav_amir_mk_st(rsp, nslots, xav_flag_set(f4, 1), am1, b1, vk, rslots, soffs1, aux1, nfx), None)
            } else if ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) {
                if (!(al_truthy(framed) && al_truthy(rbp_saved))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": illegal mov rsp, rbp"))
                } else {
                    (true, xav_amir_mk_st(-8, nslots, xav_flag_clr(f4, 2619), am1, b1, vk, HashMap::new(), HashMap::new(), aux1, nfx), None)
                }
            } else if ((op == 12) && (nth(1, ins) == 4)) {
                let k = nth(2, ins);
                if (al_truthy(framed) && (!al_truthy(has_pushi)) && (rsp == -8)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: framed prologue missing push-i nslots"))
                } else if ((k < 0) || (!((k & 7) == 0))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": invalid sub rsp, ", k.to_string()))
                } else {
                    let nrsp = al_wrap((rsp - k));
                    let nrslots0 = if (al_truthy(framed) && al_truthy(has_pushi) && (nslots > 0)) {
                        xav_amir_taint_gc_range(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), gc_lo, rslots)
                    } else {
                        rslots
                    };
                    let nrslots = if (al_truthy(framed) && al_truthy(xav_flag_p(f4, 1024))) {
                        xav_amir_uninit_below_window(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), nslots, nrslots0, None)
                    } else {
                        nrslots0
                    };
                    (true, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, nrslots, soffs1, aux1, nfx), None)
                }
            } else if ((op == 11) && (nth(1, ins) == 4)) {
                let k = nth(2, ins);
                let nrsp = al_wrap((rsp + k));
                if ((k < 0) ||
                    (!((k & 7) == 0)) ||
                    (nrsp > 0) ||
                    (al_truthy(rbp_saved) && (nrsp > -8)) ||
                    (al_truthy(framed) &&
                        al_truthy(if al_truthy(has_pushi) {
                            if (nrsp > -16) {
                                true
                            } else {
                                xav_amir_soffs_popped_p(map_keys(soffs1), soffs1, al_wrap((nrsp + 8)))
                            }
                        } else {
                            (nrsp > -8)
                        }))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": invalid add rsp, ", k.to_string()))
                } else {
                    (true, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx), None)
                }
            } else if ((op == 9) || (op == 59)) {
                let tgt = (if (op == 9) { nth(1, ins) } else { None });
                let is_trap = (if (!tgt.is_none()) { xav_trap_label_p(tgt) } else { None });
                let is_gc_call = ((!al_truthy(is_trap)) && (tgt.is_none() || (!strict_noalloc.contains_key(tgt))));
                if ((rsp > 0) || (!((rsp & 7) == 0))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": unaligned/positive rsp=", rsp.to_string(), " at call"))
                } else if al_truthy(is_trap) {
                    (true, st, None)
                } else if (al_truthy(is_gc_call) && (!(al_truthy(framed) && al_truthy(has_pushi)))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: GC-capable call ", (if tgt.is_none() { "<indirect>" } else { tgt }), " without counted frame header"))
                } else if (al_truthy(is_gc_call) &&
                    (meta_ngc > 0) &&
                    (nslots < meta_ngc) &&
                    (!(al_truthy(xav_flag_p(f4, 1024))))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: push-i nslots=", nslots.to_string(), " smaller than required GC slots ", meta_ngc.to_string()))
                } else if (al_truthy(is_gc_call) && (nslots > 0) && (rsp > al_wrap((-8 * al_wrap((nslots + 2)))))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: nslots=", nslots.to_string(), " exceeds allocated stack rsp=", rsp.to_string()))
                } else if (al_truthy(is_gc_call) &&
                    (nhi > 0) &&
                    al_truthy(xav_amir_rslots_bad_p(rslots, framed, has_pushi, nslots, nhi))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R1 violation: raw/uninit value live in GC-root slot at call ", (if tgt.is_none() { "<indirect>" } else { tgt })))
                } else if (al_truthy(is_gc_call) &&
                    (nslots > 0) &&
                    ((al_truthy(xav_flag_p(f4, 8)) && (xav_vk_get(vk, 3) == 2)) ||
                        (al_truthy(xav_flag_p(f4, 16)) && (xav_vk_get(vk, 14) == 2)) ||
                        (al_truthy(xav_flag_p(f4, 32)) && (xav_vk_get(vk, 15) == 2)))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R1 violation: raw unboxed value in callee-saved GC root reg at call ", (if tgt.is_none() { "<indirect>" } else { tgt })))
                } else {
                    let (gset, _gclr, _xset, _xclr) = xav_call_clobber_masks(tgt, rt_tbls, HashMap::new());
                    let is_alloc_call = ((tgt == "rt_alloc") || (tgt == "rt_alloc_slow"));
                    let is_f64abi_tgt = (if stringp(tgt) { xav_str_ends_with_p(tgt, "$f64") } else { None });
                    let is_user_call = (
                        (!al_truthy(is_f64abi_tgt)) &&
                        (
                            tgt.is_none() ||
                            (
                                (tgt == "rt_call_clo") ||
                                ((tgt == "rt_b_apply") || (!(al_truthy(xav_str_starts_with_p(tgt, "rt_")))))
                            )
                        )
                    );
                    let mv_call = (if al_truthy(is_user_call) { is_user_call } else { (tgt == "rt_b_funcall") });
                    let ret_vk = if (al_truthy(is_f64abi_tgt) || al_truthy(is_alloc_call) || al_truthy(xav_rt_i64_unbox_p(tgt))) {
                        2
                    } else {
                        1
                    };
                    let vk0 = xav_vk_clobber_mask_loop(vk, gset, 0);
                    let vk1a = xav_vk_set(vk0, 0, ret_vk);
                    let vk1 = if al_truthy(is_user_call) {
                        xav_vk_set(xav_vk_set(xav_vk_set(vk1a, 2, 1), 1, 1), 8, 1)
                    } else {
                        vk1a
                    };
                    let nam = if al_truthy(is_gc_call) {
                        (if al_truthy(is_alloc_call) { 4097 } else { 4096 })
                    } else {
                        ((am1 & 53256) | 4096)
                    };
                    let nb1 = (if al_truthy(is_gc_call) { 0 } else { (b1 & 53256) });
                    let naux = xav_amir_pack_aux(0, ((aux1 >> 16) & 49160), 0);
                    let nnfx0 = (nfx & ((gset ^ 65535) & 65535));
                    let nnfx = xav_nfx_put(nnfx0, 0, xav_rt_nonfx_ret_p(tgt));
                    let nfl_call = {
                        let fc = xav_flag_clr(f4, 31232);
                        if al_truthy(mv_call) {
                            xav_flag_set(fc, 16384)
                        } else {
                            fc
                        }
                    };
                    (true, xav_amir_mk_st(rsp, nslots, nfl_call, nam, nb1, vk1, if (al_truthy(is_gc_call) && al_truthy(framed) && al_truthy(xav_flag_p(f4, 1024))) {
                        xav_amir_uninit_below_window(al_wrap((rsp + 8)), -8, nslots, rslots, true)
                    } else {
                        rslots
                    }, soffs1, naux, nnfx), None)
                }
            } else if (op == 21) {
                if (!(rsp == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with non-zero rsp=", rsp.to_string()))
                } else if (al_truthy(framed) || al_truthy(rbp_saved)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with unpopped frame"))
                } else if (!((f4 & 448) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with unrestored callee-saved reg"))
                } else {
                    (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx), None)
                }
            } else if ((op == 7) || (op == 8)) {
                let tgt = nth(1, ins);
                if (l2b.contains_key(xav_lbl_key(tgt)) || al_truthy(xav_trap_label_p(tgt))) {
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx), None)
                } else if (!(rsp == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with rsp=", rsp.to_string()))
                } else if (al_truthy(framed) || al_truthy(rbp_saved)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with unpopped frame"))
                } else if (!((f4 & 448) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with dirty callee-saved reg"))
                } else {
                    (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx), None)
                }
            } else if (op == 60) {
                if al_truthy(is_jtbl_last) {
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx), None)
                } else if (!(rsp == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with rsp=", rsp.to_string()))
                } else if (al_truthy(framed) || al_truthy(rbp_saved)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with unpopped frame"))
                } else if (!((f4 & 448) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with dirty callee-saved reg"))
                } else {
                    (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx), None)
                }
            } else {
                if (!((wmask & 16) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to rsp"))
                } else if al_truthy(mv_cmov_p) {
                    let d = nth(2, ins);
                    let s = nth(3, ins);
                    let nvk = xav_vk_set(vk, d, 1);
                    let nnfx = xav_nfx_put(nfx, d, al_or(xav_nfx_p(nfx, d), || xav_nfx_p(nfx, s)));
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, rslots, soffs1, aux1, nnfx), None)
                } else {
                    let (nvk, nrslots, nnfx) = xav_amir_update_vkind(ins, prev_ins, prev_vk, prev_aux, prev_nfx, rsp, framed, has_pushi, nhi, amask, aux, vk, rslots, nfx, code_lbls);
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, nrslots, soffs1, aux1, nnfx), None)
                }
            }
        }
    }
}

/// Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
pub fn xav_vk_clobber_mask_loop(vk: i64, mask: i64, r: i64) -> i64 {
    if (r >= 16) {
        vk
    } else {
        let vk1 = (if (!((mask & xav_bit(r)) == 0)) { xav_vk_set(vk, r, 2) } else { vk });
        xav_vk_clobber_mask_loop(vk1, mask, al_wrap((r + 1)))
    }
}

/// Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
/// with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
pub fn xav_amir_mv_cmov_ok_p(prev_ins: Val, ins: Vec<Val>, mv_cnt_ok: bool, vk: i64) -> bool {
    if al_truthy(mv_cnt_ok) {
        if (!prev_ins.is_none()) {
            if (head(prev_ins) == 10) {
                if (nth(1, prev_ins) == 11) {
                    if (head(ins) == 76) {
                        if (nth(1, ins) == "le") {
                            if (xav_vk_get(vk, nth(3, ins)) == 1) {
                                {
                                    let k = nth(2, prev_ins);
                                    let d = nth(2, ins);
                                    (((k == 1) && (d == 2)) || (((k == 2) && (d == 1)) || ((k == 3) && (d == 8))))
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
}

/// Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
/// proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
pub fn xav_amir_fallthrough_mv_marker_p(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64) -> bool {
    if (al_wrap((e - s)) >= 3) {
        {
            let i2 = al_at(imap, al_wrap((e - 3)));
            let i1 = al_at(imap, al_wrap((e - 2)));
            let i0 = al_at(imap, al_wrap((e - 1)));
            if (head(i2) == 70) {
                if (nth(2, i2) == 224) {
                    if (head(i1) == 22) {
                        if (nth(1, i1) == nth(1, i2)) {
                            if (nth(2, i1) == 4) {
                                if ((head(i0) == 5) || (head(i0) == 6)) {
                                    if (nth(1, i0) == "ne") {
                                        {
                                            let tgt = nth(2, i0);
                                            al_or(
                                                xav_trap_label_p(tgt),
                                                || {
                                                    let tk = xav_lbl_key(tgt);
                                                    (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk)))
                                                }
                                            )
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
        }
    } else {
        None
    }
}

/// Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
/// proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
pub fn xav_amir_fallthrough_catch_ptr_p(imap: XaiInstVec, s: i64, e: i64) -> bool {
    (
        (al_wrap((e - s)) >= 3) &&
        (
            (al_at(imap, al_wrap((e - 3))) == vec![70, 9, 208]) &&
            (
                (al_at(imap, al_wrap((e - 2))) == vec![10, 9, 0]) &&
                (al_at(imap, al_wrap((e - 1))) == vec![5, "e", "rt_unwind_return"])
            )
        )
    )
}

/// Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
/// that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
pub fn xav_amir_catch_arena_unwind_p(imap: XaiInstVec, idx: i64, end: i64) -> bool {
    (
        (al_wrap((idx + 20)) == end) &&
        (
            (al_at(imap, idx) == vec![18, 7]) &&
            (
                (al_at(imap, al_wrap((idx + 1))) == vec![18, 2]) &&
                (
                    (al_at(imap, al_wrap((idx + 2))) == vec![18, 1]) &&
                    (
                        (al_at(imap, al_wrap((idx + 3))) == vec![18, 8]) &&
                        (
                            (al_at(imap, al_wrap((idx + 4))) == vec![18, 9]) &&
                            (
                                (al_at(imap, al_wrap((idx + 5))) == vec![1, 10, 4]) &&
                                (
                                    (al_at(imap, al_wrap((idx + 6))) == vec![31, 4, -16]) &&
                                    (
                                        (al_at(imap, al_wrap((idx + 7))) == vec![18, 10]) &&
                                        (
                                            (al_at(imap, al_wrap((idx + 8))) == vec![12, 4, 8]) &&
                                            (
                                                (al_at(imap, al_wrap((idx + 9))) == vec![2, 7, 9, 8]) &&
                                                (
                                                    (al_at(imap, al_wrap((idx + 10))) == vec![1, 6, 9]) &&
                                                    (
                                                        (al_at(imap, al_wrap((idx + 11))) == vec![9, "rt_arena_unwind_to"]) &&
                                                        (
                                                            (al_at(imap, al_wrap((idx + 12))) == vec![11, 4, 8]) &&
                                                            (
                                                                (al_at(imap, al_wrap((idx + 13))) == vec![19, 10]) &&
                                                                (
                                                                    (al_at(imap, al_wrap((idx + 14))) == vec![1, 4, 10]) &&
                                                                    (
                                                                        (al_at(imap, al_wrap((idx + 15))) == vec![19, 9]) &&
                                                                        (
                                                                            (al_at(imap, al_wrap((idx + 16))) == vec![19, 8]) &&
                                                                            (
                                                                                (al_at(imap, al_wrap((idx + 17))) == vec![19, 1]) &&
                                                                                (
                                                                                    (al_at(imap, al_wrap((idx + 18))) == vec![19, 2]) &&
                                                                                    (al_at(imap, al_wrap((idx + 19))) == vec![19, 7])
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
/// publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
pub fn xav_amir_catch_ret_tail_p(imap: XaiInstVec, idx: i64, end: i64) -> bool {
    if (al_wrap((idx + 11)) == end) {
        if al_truthy({
                let i0 = al_at(imap, idx);
                (
                    pairp(i0) &&
                    (
                        (xav_list_len(i0) == 3) &&
                        (
                            (head(i0) == 4) &&
                            ((nth(1, i0) == 11) && (numberp(nth(2, i0)) && ((nth(2, i0) >= 2) && (nth(2, i0) <= 8))))
                        )
                    )
                )
            }) {
            (
                (al_at(imap, al_wrap((idx + 1))) == vec![71, 216, 11]) &&
                (
                    (al_at(imap, al_wrap((idx + 2))) == vec![2, 10, 9, 16]) &&
                    (
                        (al_at(imap, al_wrap((idx + 3))) == vec![71, 224, 10]) &&
                        (
                            (al_at(imap, al_wrap((idx + 4))) == vec![2, 10, 9, 0]) &&
                            (
                                (al_at(imap, al_wrap((idx + 5))) == vec![71, 208, 10]) &&
                                (
                                    (al_at(imap, al_wrap((idx + 6))) == vec![2, 5, 9, 8]) &&
                                    (
                                        (al_at(imap, al_wrap((idx + 7))) == vec![2, 4, 9, 16]) &&
                                        (
                                            (al_at(imap, al_wrap((idx + 8))) == vec![2, 11, 9, 24]) &&
                                            (
                                                (al_at(imap, al_wrap((idx + 9))) == vec![1, 0, 7]) &&
                                                (al_at(imap, al_wrap((idx + 10))) == vec![60, 11])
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
    } else {
        None
    }
}

/// Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting conservative exception-catch edges whenever a local handler address is loaded via `lea`.
pub fn xav_amir_exec_blk(idx: i64, end: i64, imap: XaiInstVec, st: Vec<Val>, fn_name: String, meta_ngc: Val, is_jtbl: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, catch_edges: XaiEdgeList, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64) -> Val {
    if (idx >= end) {
        (true, st, catch_edges, None)
    } else if (al_truthy(xav_amir_catch_arena_unwind_p(imap, idx, end)) &&
        al_truthy({
            let rsp = nth(0, st);
            let fl = nth(2, st);
            let soffs = nth(7, st);
            if al_truthy(xav_flag_p(fl, 2048)) {
                if al_truthy(xav_flag_p(fl, 1)) {
                    if al_truthy(xav_flag_p(fl, 2)) {
                        (
                            (!(al_truthy(xav_flag_p(fl, 512)))) &&
                            (
                                (rsp <= -16) &&
                                (
                                    ((rsp & 7) == 0) &&
                                    (!(al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs), soffs, al_wrap((rsp - 32)), al_wrap((rsp + 8))))))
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
        })) {
        let nst = xav_amir_mk_st(nth(0, st), nth(1, st), xav_flag_clr(nth(2, st), 29184), ((nth(3, st) & 53256) | 4096), (nth(4, st) & 53256), xav_vk_clobber_mask_loop(nth(5, st), 3137, 0), nth(6, st), nth(7, st), xav_amir_pack_aux(0, ((nth(8, st) >> 16) & 49160), 0), (nth(9, st) & 62398));
        (true, nst, catch_edges, None)
    } else if (al_truthy(xav_amir_catch_ret_tail_p(imap, idx, end)) &&
        al_truthy({
            let rsp = nth(0, st);
            let fl = nth(2, st);
            if al_truthy(xav_flag_p(fl, 2048)) {
                if al_truthy(xav_flag_p(fl, 1)) {
                    if al_truthy(xav_flag_p(fl, 2)) {
                        ((!(al_truthy(xav_flag_p(fl, 512)))) && ((rsp <= 0) && ((rsp & 7) == 0)))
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
        (true, st, catch_edges, None)
    } else {
        let ins = al_at(imap, idx);
        let is_last = (idx == al_wrap((end - 1)));
        let cur_vk = nth(5, st);
        let cur_aux = nth(8, st);
        let cur_nfx = nth(9, st);
        let (ok, nst, err) = xav_amir_step_inst(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, (if al_truthy(is_last) { is_jtbl } else { None }), l2b, rt_tbls, code_lbls);
        if ok.is_none() {
            (None, st, catch_edges, err)
        } else {
            let ce2 = if ((head(ins) == 15) && l2b.contains_key(xav_lbl_key(nth(2, ins)))) {
                {
                    let hblk = l2b.get(xav_lbl_key(nth(2, ins)));
                    let hvk = xav_vk_set(xav_vk_clobber_mask_loop(nth(5, nst), 4038, 0), 0, 1);
                    let hst = xav_amir_mk_st(nth(0, nst), nth(1, nst), xav_flag_set(xav_flag_clr(nth(2, nst), 14848), 16384), 4096, 0, hvk, nth(6, nst), nth(7, nst), xav_amir_pack_aux(0, ((nth(8, nst) >> 16) & 49160), 0), (nth(9, nst) & 53256));
                    cons(cons(hblk, hst), catch_edges)
                }
            } else {
                catch_edges
            };
            xav_amir_exec_blk(al_wrap((idx + 1)), end, imap, nst, fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, code_lbls, ce2, ins, cur_vk, cur_aux, cur_nfx)
        }
    }
}

/// Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
pub fn xav_amir_prop_edges(edges: XaiEdgeList, in_states: XaiStateMap, wl: XaiIntList, fn_name: String) -> Val {
    if edges.is_none() {
        (true, in_states, wl, None)
    } else {
        let e = head(edges);
        let tgt = head(e);
        let st = tail(e);
        if (!in_states.contains_key(tgt)) {
            xav_amir_prop_edges(tail(edges), map_put(in_states, tgt, st), cons(tgt, wl), fn_name)
        } else {
            let (ok, mrg) = xav_amir_st_merge(in_states.get(tgt), st, fn_name, tgt);
            if ok.is_none() {
                (None, in_states, wl, mrg)
            } else if al_truthy(xav_amir_st_eq_p(in_states.get(tgt), mrg)) {
                xav_amir_prop_edges(tail(edges), in_states, wl, fn_name)
            } else {
                xav_amir_prop_edges(tail(edges), map_put(in_states, tgt, mrg), cons(tgt, wl), fn_name)
            }
        }
    }
}

/// Pair each successor key in `succs` with the same outgoing state `st`.
pub fn xav_amir_make_edges<A, B>(succs: Vec<A>, st: B, acc: Vec<(A, B)>) -> Vec<(A, B)> {
    if succs.is_none() {
        acc
    } else {
        xav_amir_make_edges(tail(succs), st, cons(cons(head(succs), st), acc))
    }
}

/// Recognize AIR switch jump-table dispatch:
///   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
/// Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!).
pub fn xav_amir_jtbl_find_mov(imap: XaiInstVec, start_idx: i64, cur_idx: i64, dst_reg: i64, rem: i64) -> Val {
    if ((cur_idx < start_idx) || (rem < 0)) {
        None
    } else {
        let ins = al_at(imap, cur_idx);
        if ((head(ins) == 44) && (nth(1, ins) == dst_reg)) {
            if (cur_idx > start_idx) {
                let i2 = al_at(imap, al_wrap((cur_idx - 1)));
                if ((head(i2) == 15) &&
                    (nth(1, i2) == nth(2, ins)) &&
                    stringp(nth(2, i2)) &&
                    al_truthy(xav_str_starts_with_p(nth(2, i2), "xjtbl_"))) {
                    nth(2, i2)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            let (_r, wm, _xr, _xw) = xav_amir_rw_masks(ins);
            if (!((wm & xav_bit(dst_reg)) == 0)) {
                None
            } else {
                xav_amir_jtbl_find_mov(imap, start_idx, al_wrap((cur_idx - 1)), dst_reg, al_wrap((rem - 1)))
            }
        }
    }
}

/// Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
pub fn xav_amir_collect_xjta_loop(llist: Vec<Val>, l2b: XaiStrIntMap, acc: XaiIntList) -> XaiIntList {
    if llist.is_none() {
        acc
    } else {
        let lbl = head(llist);
        if (stringp(lbl) &&
            (al_truthy(xav_str_starts_with_p(lbl, "xjta_")) ||
                al_truthy(xav_str_starts_with_p(lbl, "xjtd_")))) {
            xav_amir_collect_xjta_loop(tail(llist), l2b, cons(l2b.get(xav_lbl_key(lbl)), acc))
        } else {
            xav_amir_collect_xjta_loop(tail(llist), l2b, acc)
        }
    }
}

/// Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) to all `xjta_*`/`xjtd_*` arms.
pub fn xav_amir_block_succs(b: i64, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String) -> Val {
    let br = bmap.get(b);
    let s = nth(0, br);
    let e = nth(1, br);
    let last_idx = al_wrap((e - 1));
    let ins = al_at(imap, last_idx);
    let op = head(ins);
    if (op == 60) {
        let tlbl = xav_amir_jtbl_find_mov(imap, s, al_wrap((last_idx - 1)), nth(1, ins), 3);
        if (!tlbl.is_none()) {
            let js = xav_amir_collect_xjta_loop(llist, l2b, None);
            if js.is_none() {
                (None, None, None)
            } else {
                (js, true, None)
            }
        } else {
            xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)
        }
    } else {
        xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)
    }
}

/// Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance and `nfx` along the ZF=1 edge (`fx-blk`)
/// and setting `r9-catch-ptr` (2048) / `mv-marker-ok` (4096) along `fall-blk` when proven on the block exit.
pub fn xav_amir_make_edges_fx(succs: XaiIntList, st: Vec<Val>, fall_blk: i64, fx_blk: i64, fx_mask: i64, catch_fall_p: bool, mv_fall_p: bool, acc: XaiEdgeList) -> XaiEdgeList {
    if succs.is_none() {
        acc
    } else {
        let sb = head(succs);
        let do_fx = ((!(fx_mask == 0)) && (sb == fx_blk));
        let do_cp = (if al_truthy(catch_fall_p) { (sb == fall_blk) } else { None });
        let do_mv = (if al_truthy(mv_fall_p) { (sb == fall_blk) } else { None });
        let est = if (al_truthy(do_fx) || al_truthy(do_cp) || al_truthy(do_mv)) {
            {
                let fl0 = nth(2, st);
                let fl1 = (if al_truthy(do_cp) { xav_flag_set(fl0, 2048) } else { fl0 });
                let nfl = (if al_truthy(do_mv) { xav_flag_set(fl1, 4096) } else { fl1 });
                let aux = nth(8, st);
                let nfxm = ((fx_mask ^ 65535) & 65535);
                let naux = if al_truthy(do_fx) {
                    xav_amir_pack_aux((aux & 65535), (((aux >> 16) & 65535) | fx_mask), (((aux >> 32) & 65535) & nfxm))
                } else {
                    aux
                };
                let nnfx = (if al_truthy(do_fx) { (nth(9, st) & nfxm) } else { nth(9, st) });
                xav_amir_mk_st(nth(0, st), nth(1, st), nfl, nth(3, st), nth(4, st), nth(5, st), nth(6, st), nth(7, st), naux, nnfx)
            }
        } else {
            st
        };
        xav_amir_make_edges_fx(tail(succs), st, fall_blk, fx_blk, fx_mask, catch_fall_p, mv_fall_p, cons(cons(sb, est), acc))
    }
}

/// Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, catch-ret unwinds, and catch edges.
pub fn xav_amir_wl_loop(wl: XaiIntList, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, in_states: XaiStateMap, fn_name: String, meta_ngc: Val, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, steps: i64) -> Val {
    if wl.is_none() {
        (true, "OK")
    } else if (steps <= 0) {
        (None, concat(fn_name, ": AIR MIR CFG verifier exceeded iteration bound"))
    } else {
        let b = head(wl);
        let rem = tail(wl);
        let br = bmap.get(b);
        let s = nth(0, br);
        let e = nth(1, br);
        let (succs, is_jtbl, fall_err) = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name);
        if (!fall_err.is_none()) {
            (None, fall_err)
        } else {
            let (ok_b, out_st, cedges, err_b) = xav_amir_exec_blk(s, e, imap, in_states.get(b), fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, code_lbls, None, None, 0, 0, 0);
            if ok_b.is_none() {
                (None, err_b)
            } else {
                let (fx_blk, fx_mask) = xav_fx_guard_edge(imap, s, e, l2b, al_wrap((b + 1)));
                let catch_fall_p = xav_amir_fallthrough_catch_ptr_p(imap, s, e);
                let mv_fall_p = xav_amir_fallthrough_mv_marker_p(imap, s, e, l2b, al_wrap((b + 1)));
                let all_edges = xav_append_fast(xav_amir_make_edges_fx(succs, out_st, al_wrap((b + 1)), fx_blk, fx_mask, catch_fall_p, mv_fall_p, None), cedges);
                let (ok_p, is2, wl2, err_p) = xav_amir_prop_edges(all_edges, in_states, rem, fn_name);
                if ok_p.is_none() {
                    (None, err_p)
                } else {
                    xav_amir_wl_loop(wl2, nb, bmap, imap, llist, l2b, is2, fn_name, meta_ngc, rt_tbls, code_lbls, al_wrap((steps - 1)))
                }
            }
        }
    }
}

/// Check entry stack guard (70 11 504) (22 4 11) (5 "be" "rt_sb_stack_err")
pub fn xav_amir_has_guard_p(insts: Vec<Val>) -> bool {
    if insts.is_none() {
        None
    } else if (pairp(tail(insts)) &&
        pairp(tail(tail(insts))) &&
        (head(insts) == vec![70, 11, 504]) &&
        (nth(1, insts) == vec![22, 4, 11]) &&
        (nth(2, insts) == vec![5, "be", "rt_sb_stack_err"])) {
        true
    } else {
        xav_amir_has_guard_p(tail(insts))
    }
}

/// Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts)
pub fn xav_amir_verify_fn(fent: Val, fn_entries: XaiStrSet, rt_tbls: Vec<Val>, code_lbls: XaiStrSet) -> Val {
    if (!(pairp(fent) && (xav_list_len(fent) == 5))) {
        (None, "malformed AIR MIR function entry", 0)
    } else {
        let fn_name = (nth(0, fent)).to_string();
        let meta_ngc = nth(1, fent);
        let noguard_p = nth(3, fent);
        let insts = nth(4, fent);
        if (insts.is_none() ||
            (xav_list_len(insts) < 1) ||
            (!pairp(head(insts))) ||
            (!(head(head(insts)) == 0))) {
            (None, concat(fn_name, ": AIR MIR function must start with (0 fn-lbl)"), 0)
        } else if (noguard_p.is_none() && (!al_truthy(xav_amir_has_guard_p(insts)))) {
            (None, concat(fn_name, ": missing entry stack guard (gs:[504])"), 0)
        } else {
            let local_lbls = xav_collect_labels_loop(insts, HashMap::new());
            let berr = xav_amir_check_bounds_loop(insts, 0, fn_name, local_lbls, fn_entries);
            if (!berr.is_none()) {
                (None, berr, 0)
            } else {
                let idx_res = xav_index_fn(insts);
                let n = nth(0, idx_res);
                let imap = nth(1, idx_res);
                let l2i = nth(2, idx_res);
                let llist = nth(3, idx_res);
                let bstarts = nth(4, idx_res);
                let blk_res = xav_build_blocks_loop(0, n, bstarts, 0, 0, HashMap::new(), HashMap::new());
                let nb = nth(0, blk_res);
                let bmap = nth(1, blk_res);
                let i2b = nth(2, blk_res);
                let l2b = xav_map_lbls_to_blks(map_keys(l2i), l2i, i2b, HashMap::new());
                let in0 = map_put(HashMap::new(), 0, xav_amir_entry_st());
                let (ok, msg) = xav_amir_wl_loop(vec![0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, code_lbls, 40000);
                if al_truthy(ok) {
                    (true, "OK", n)
                } else {
                    (None, msg, n)
                }
            }
        }
    }
}

/// Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
pub fn xav_amir_collect_entries(fents: Vec<Val>, m: XaiStrSet) -> XaiStrSet {
    if fents.is_none() {
        m
    } else {
        let fe = head(fents);
        let nm = (if pairp(fe) { (nth(0, fe)).to_string() } else { None });
        xav_amir_collect_entries(tail(fents), (if nm.is_none() { m } else { map_put(m, xav_lbl_key(nm), true) }))
    }
}

/// Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
pub fn xav_amir_verify_fns_loop(fents: Vec<Val>, fn_entries: XaiStrSet, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, nf: i64, ni: i64) -> Val {
    if fents.is_none() {
        (true, "OK", nf, ni)
    } else {
        let (ok, msg, cnt) = xav_amir_verify_fn(head(fents), fn_entries, rt_tbls, code_lbls);
        if ok.is_none() {
            (None, msg, nf, ni)
        } else {
            xav_amir_verify_fns_loop(tail(fents), fn_entries, rt_tbls, code_lbls, al_wrap((nf + 1)), al_wrap((ni + cnt)))
        }
    }
}

/// Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables.
pub fn xav_verify_air_form_rt(form: Val, rt_tbls: Vec<Val>) -> Val {
    if (!pairp(form)) {
        (None, "AIR dump root must be a list", 0, 0, 0)
    } else if (xav_air_id(head(form)) == "air-module") {
        let (ok, msg, nf) = xav_air_verify_mod(form);
        (ok, msg, nf, 0, 0)
    } else if (xav_air_id(head(form)) == "xa-air-mir-dump") {
        if (!(xav_list_len(form) == 5)) {
            (None, "malformed xa-air-mir-dump (expected 5 elements)", 0, 0, 0)
        } else {
            let mode = nth(1, form);
            let hmod = nth(2, form);
            let lmod = nth(3, form);
            let mir_fns = nth(4, form);
            let (ok_h, msg_h, nf_h) = (if hmod.is_none() { (true, "OK", 0) } else { xav_air_verify_mod(hmod) });
            if ok_h.is_none() {
                (None, concat("[", mode.to_string(), " AIR-H] ", msg_h), 0, 0, 0)
            } else {
                let (ok_l, msg_l, nf_l) = (if lmod.is_none() { (true, "OK", 0) } else { xav_air_verify_mod(lmod) });
                if ok_l.is_none() {
                    (None, concat("[", mode.to_string(), " AIR-L] ", msg_l), nf_h, 0, 0)
                } else if ((!mir_fns.is_none()) && (xav_list_len(mir_fns) < 0)) {
                    (None, concat("[", mode.to_string(), " MIR] malformed mir-fns list (dotted tail)"), al_wrap((nf_h + nf_l)), 0, 0)
                } else {
                    let fn_entries = xav_amir_collect_entries(mir_fns, HashMap::new());
                    let code_lbls = xav_amir_collect_code_lbls(mir_fns, HashMap::new());
                    let (ok_m, msg_m, m_fns, m_insts) = if mir_fns.is_none() {
    (true, "OK", 0, 0)
} else {
    xav_amir_verify_fns_loop(mir_fns, fn_entries, rt_tbls, code_lbls, 0, 0)
};
                    if ok_m.is_none() {
                        (None, concat("[", mode.to_string(), " MIR] ", msg_m), al_wrap((nf_h + nf_l)), m_fns, m_insts)
                    } else {
                        (true, "OK", al_wrap((nf_h + nf_l)), m_fns, m_insts)
                    }
                }
            }
        }
    } else {
        (None, concat("unknown AIR dump head: ", head(form).to_string()), 0, 0, 0)
    }
}

/// Verify either an (air-module ...) OR a full (xa-air-mir-dump mode air-h air-l mir-fns)
/// Returns (values ok-p msg air-fns mir-fns mir-insts)
pub fn xav_verify_air_form(form: Val) -> Val {
    xav_verify_air_form_rt(form, xav_make_rt_tables())
}

/// Read, parse via try-parse-lisp, and verify an `.airdump` S-expression file using pre-built runtime tables.
// !caps: (!fs-ro !try)
pub fn xav_verify_air_file_rt(air_path: String, rt_tbls: Vec<Val>) -> (bool, String, i64, i64, i64) {
    if (!al_truthy(xav_file_exists_p(air_path))) {
        (None, concat("AIR file not found: ", air_path), 0, 0, 0)
    } else {
        let rf = xa_try(
            (|| -> String {
                read_file(air_path)
            })
        );
        if (!(vecp(rf) && al_eq(al_at(rf, 0), sym("ok")))) {
            (None, concat("AIR parse error in ", air_path, ": ", (al_at(rf, 1)).to_string()), 0, 0, 0)
        } else {
            let pr = try_parse_lisp(al_at(rf, 1));
            if (!(vecp(pr) && al_eq(al_at(pr, 0), sym("ok")))) {
                (None, concat("AIR parse error in ", air_path, ": ", (al_at(pr, 1)).to_string()), 0, 0, 0)
            } else {
                let forms = al_at(pr, 1);
                if forms.is_none() {
                    (None, concat("empty AIR file: ", air_path), 0, 0, 0)
                } else {
                    xav_verify_air_form_rt(head(forms), rt_tbls)
                }
            }
        }
    }
}

/// Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
// !caps: (!fs-ro !try)
pub fn xav_verify_air_file(air_path: String) -> (bool, String, i64, i64, i64) {
    xav_verify_air_file_rt(air_path, xav_make_rt_tables())
}

/// Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
/// runtime tables, like xav-verify-lisp-air-rt.
// !caps: (!fs-ro !exec !try)
pub fn xav_verify_lisp_air_o2_rt(comp: String, lisp_path: String, td: String, tag: String, rt_tbls: Vec<Val>) -> Val {
    let ap = xav_path_join(td, concat(tag, ".airdump"));
    let (ok_d, msg_d) = xav_run_cmd(vec![comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", lisp_path, "--arg", ap], concat("dump-air-o2 ", tag));
    if ok_d.is_none() {
        (None, msg_d, 0, 0, 0)
    } else {
        xav_verify_air_file_rt(ap, rt_tbls)
    }
}

/// Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables.
// !caps: (!fs-ro !exec !try)
pub fn xav_verify_lisp_air_rt(comp: String, lisp_path: String, td: String, tag: String, m4b_p: bool, rt_tbls: Vec<Val>) -> Val {
    let ap = xav_path_join(td, concat(tag, ".airdump"));
    let fn_name = (if al_truthy(m4b_p) { "xa-dump-air-m4b-mir-to" } else { "xa-dump-air-mir-to" });
    let (ok_d, msg_d) = xav_run_cmd(vec![comp, "--call", fn_name, "--aln-file-arg", lisp_path, "--arg", ap], concat("dump-air ", tag));
    if ok_d.is_none() {
        (None, msg_d, 0, 0, 0)
    } else {
        xav_verify_air_file_rt(ap, rt_tbls)
    }
}

/// Compile a `.aln` source file through the compiler's AIR or M4b dump entrypoint into a temporary `.airdump` and run the full AIR+MIR verifier on it.
// !caps: (!fs-ro !exec !try)
pub fn xav_verify_lisp_air(comp: String, lisp_path: String, td: String, tag: String, m4b_p: bool) -> Val {
    xav_verify_lisp_air_rt(comp, lisp_path, td, tag, m4b_p, xav_make_rt_tables())
}

/// Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts)))
// macro
pub fn xav_amir_neg(name: Val, fn_lbl: Val, meta_ngc: Val, noguard: Val, insts: Val) -> Val {
    vec![sym("cons"), name, vec![sym("list"), vec![sym("quote"), sym("xa-air-mir-dump")], "neg", None, None, vec![sym("list"), vec![sym("list"), fn_lbl, meta_ngc, 80, noguard, vec![sym("list"), unquote_splicing(insts)]]]]]
}

/// Return the built-in suite of fault-injected AIR-H/AIR-L (CFG, dominance, Rule P1) and lowered x86-64 MIR (R1-R4, laundering, jump-table) negative test cases.
pub fn xav_air_negative_tests() -> Val {
    vec![
        cons(
            "air-neg-missing-term",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("v0"), sym("i64")], vec![sym("l.val.bits"), sym("x")]]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-mid-block-term",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("ret"), sym("x")],
                        vec![sym("="), vec![sym("v0"), sym("i64")], vec![sym("l.val.bits"), sym("x")]],
                        vec![sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-bad-jump-target",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("jump"), sym("nonexistent_blk")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-bad-br-target",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.eq"), vec![sym("i"), 1], vec![sym("i"), 1]]],
                        vec![sym("br"), sym("c"), sym("ok_blk"), sym("missing_else")]
                    ],
                    vec![sym("block"), sym("ok_blk"), None, vec![sym("ret"), sym("x")]]
                ]
            ]
        ),
        cons(
            "air-neg-bad-block-arity",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("jump"), sym("join"), sym("x"), sym("x")]
                    ],
                    vec![sym("block"), sym("join"), vec![vec![sym("y"), sym("val")]], vec![sym("ret"), sym("y")]]
                ]
            ]
        ),
        cons(
            "air-neg-dup-ssa-def",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("v0"), sym("i64")], vec![sym("l.val.bits"), sym("x")]],
                        vec![sym("="), vec![sym("v0"), sym("i64")], vec![sym("l.add"), sym("v0"), vec![sym("i"), 1]]],
                        vec![sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-undef-ssa-use",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("v0"), sym("i64")], vec![sym("l.add"), sym("ghost_var"), vec![sym("i"), 1]]],
                        vec![sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-non-dom-use",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.eq"), vec![sym("i"), 1], vec![sym("i"), 1]]],
                        vec![sym("br"), sym("c"), sym("left"), sym("right")]
                    ],
                    vec![
                        sym("block"),
                        sym("left"),
                        None,
                        vec![sym("="), vec![sym("lv"), sym("i64")], vec![sym("l.val.bits"), sym("x")]],
                        vec![sym("jump"), sym("merge")]
                    ],
                    vec![sym("block"), sym("right"), None, vec![sym("jump"), sym("merge")]],
                    vec![
                        sym("block"),
                        sym("merge"),
                        None,
                        vec![sym("="), vec![sym("bad"), sym("i64")], vec![sym("l.add"), sym("lv"), vec![sym("i"), 1]]],
                        vec![sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-ptr-across-safepoint",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("p"), sym("ptr")], vec![sym("l.addr"), sym("x")]],
                        vec![
                            sym("="),
                            vec![sym("r"), sym("val")],
                            vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
                        ],
                        vec![
                            sym("="),
                            vec![sym("w"), sym("i64")],
                            vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("p"), vec![sym("i"), 0]]
                        ],
                        vec![sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-untagged-alloc",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![
                            sym("="),
                            vec![sym("p"), sym("ptr")],
                            vec![sym("l.alloc"), vec![sym("i"), 24], vec![sym("i"), 0]]
                        ],
                        vec![
                            sym("="),
                            vec![sym("r"), sym("val")],
                            vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
                        ],
                        vec![sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-ptr-passed-to-call",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("p"), sym("ptr")], vec![sym("l.addr"), sym("x")]],
                        vec![
                            sym("="),
                            vec![sym("r"), sym("val")],
                            vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_print")], sym("p")]
                        ],
                        vec![sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-ptr-tailcall",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("p"), sym("ptr")], vec![sym("l.addr"), sym("x")]],
                        vec![sym("tailcall.rt"), vec![sym("sym"), sym("rt_b_print")], sym("p")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-lying-callee-attrs",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("g"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("c"), sym("val")], vec![sym("h.cons"), sym("x"), sym("x")]],
                        vec![sym("ret"), sym("c")]
                    ]
                ],
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("="), vec![sym("p"), sym("ptr")], vec![sym("l.addr"), sym("x")]],
                        vec![sym("="), vec![sym("r"), sym("val")], vec![sym("call"), vec![sym("sym"), sym("g")], sym("x")]],
                        vec![
                            sym("="),
                            vec![sym("w"), sym("i64")],
                            vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("p"), vec![sym("i"), 0]]
                        ],
                        vec![sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-fallthrough-eof", "xfn_aneg12", 0, true, vec![0, "xfn_aneg12"], vec![4, 0, 8]),
        xav_amir_neg("air-mir-neg-bad-jmp-target", "xfn_aneg13", 0, true, vec![0, "xfn_aneg13"], vec![7, 9999], vec![21]),
        xav_amir_neg("air-mir-neg-missing-guard", "xfn_aneg14", 0, None, vec![0, "xfn_aneg14"], vec![4, 0, 8], vec![21]),
        xav_amir_neg("air-mir-neg-stack-merge", "xfn_aneg15", 0, true, vec![0, "xfn_aneg15"], vec![10, 7, 0], vec![5, "e", 1], vec![18, 0], vec![0, 1], vec![21]),
        xav_amir_neg("air-mir-neg-r1-raw-gc-slot", "xfn_aneg16", 2, true, vec![0, "xfn_aneg16"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![92, 0, 7], vec![93, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r1-raw-root-reg", "xfn_aneg17", 1, true, vec![0, "xfn_aneg17"], vec![18, 5], vec![1, 5, 4], vec![20, 1], vec![18, 3], vec![12, 4, 64], vec![140, "e", 3], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r2-float-in-gc", "xfn_aneg18", 2, true, vec![0, "xfn_aneg18"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![92, 0, 7], vec![96, 5, -24, 0], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r3-dirty-rbx", "xfn_aneg19", 1, true, vec![0, "xfn_aneg19"], vec![18, 5], vec![1, 5, 4], vec![20, 1], vec![18, 3], vec![12, 4, 64], vec![4, 3, 16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r3-write-retaddr", "xfn_aneg20", 1, true, vec![0, "xfn_aneg20"], vec![18, 5], vec![1, 5, 4], vec![20, 1], vec![18, 3], vec![12, 4, 64], vec![4, 0, 0], vec![3, 5, 8, 0], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r4-unframed-gc", "xfn_aneg21", 0, true, vec![0, "xfn_aneg21"], vec![12, 4, 8], vec![9, "rt_b_cons"], vec![11, 4, 8], vec![21]),
        xav_amir_neg("air-mir-neg-r4-nslots-oob", "xfn_aneg22", 40, true, vec![0, "xfn_aneg22"], vec![18, 5], vec![1, 5, 4], vec![20, 40], vec![18, 3], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-launder-shr8-sub8", "xfn_aneg23", 2, true, vec![0, "xfn_aneg23"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 7, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-launder-nil-imul", "xfn_aneg24", 2, true, vec![0, "xfn_aneg24"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![4, 11, 2], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-jtbl-clobber-spoof", "xfn_aneg25", 1, true, vec![0, "xfn_aneg25"], vec![18, 5], vec![1, 5, 4], vec![20, 1], vec![18, 3], vec![12, 4, 64], vec![15, 11, "xjtbl_0"], vec![44, 11, 11, 0], vec![4, 11, 12345], vec![60, 11], vec![0, "xjta_0"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-self-fallthrough", "xfn_aneg26", 2, true, vec![0, "xfn_aneg26"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![1, 11, 0], vec![31, 11, 7], vec![28, 11, 11], vec![5, "ne", 1], vec![0, 1], vec![4, 11, 2], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r1-atomic-gc-slot", "xfn_aneg27", 2, true, vec![0, "xfn_aneg27"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 1], vec![72, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-hdr-mask-rbp-launder", "xfn_aneg28", 2, true, vec![0, "xfn_aneg28"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 5, -1], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-nongc-call-clobbers-r12b", "xfn_aneg29", 2, true, vec![0, "xfn_aneg29"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![14, 10, 12, 16], vec![9, "rt_b_equal"], vec![1, 12, 10], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-nongc-call-clobbers-amask", "xfn_aneg30", 2, true, vec![0, "xfn_aneg30"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 10, 12], vec![9, "rt_b_equal"], vec![11, 10, 1], vec![3, 5, -24, 10], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-call-clobbered-rcx-gc-slot", "xfn_aneg31", 2, true, vec![0, "xfn_aneg31"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![9, "rt_b_cons"], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-lea-neg-r12-rewind", "xfn_aneg32", 2, true, vec![0, "xfn_aneg32"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![14, 10, 12, -4096], vec![14, 12, 10, 8], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r5-8-add-rsp-smash", "xfn_aneg33", 2, true, vec![0, "xfn_aneg33"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![11, 4, 88], vec![20, 999999], vec![12, 4, 80], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r5-9-corrupt-gc-ptr", "xfn_aneg34", 2, true, vec![0, "xfn_aneg34"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 0], vec![11, 0, 1], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r5-9-codeptr-gc", "xfn_aneg35", 2, true, vec![0, "xfn_aneg35"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![15, 0, "xfn_aneg35"], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rev-h1-epilogue-add-rsp-rbp", "xfn_aneg36", 1, true, vec![0, "xfn_aneg36"], vec![18, 5], vec![1, 5, 4], vec![20, 1], vec![18, 3], vec![12, 4, 64], vec![2, 3, 5, -16], vec![1, 4, 5], vec![11, 4, 8], vec![18, 0], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rev-h1-preframe-pop-rbp", "xfn_aneg37", 0, true, vec![0, "xfn_aneg37"], vec![18, 5], vec![19, 0], vec![18, 0], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rev-h3-and-ri-tag-forge", "xfn_aneg38", 2, true, vec![0, "xfn_aneg38"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![31, 0, 1], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rev-h3-not-r-tag-forge", "xfn_aneg39", 2, true, vec![0, "xfn_aneg39"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 8], vec![62, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rev-h3-neg-nil-tag-forge", "xfn_aneg40", 2, true, vec![0, "xfn_aneg40"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![61, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rev-h3-lea-sib-nil-forge", "xfn_aneg41", 2, true, vec![0, "xfn_aneg41"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![148, 0, 0, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rev-m2-xstr-code-lbl", "xfn_aneg42", 2, true, vec![0, "xfn_aneg42"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![0, "xstr_mir_code"], vec![15, 0, "xstr_mir_code"], vec![11, 0, 2], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-count-covers-uninit", "xfn_aneg43", 4, true, vec![0, "xfn_aneg43"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![142, 5, -8, 4], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-count-covers-stale", "xfn_aneg44", 4, true, vec![0, "xfn_aneg44"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 0, 8], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![142, 5, -8, 4], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-count-below-roots", "xfn_aneg45", 4, true, vec![0, "xfn_aneg45"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![142, 5, -8, 2], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-live-slot-uncounted", "xfn_aneg46", 4, true, vec![0, "xfn_aneg46"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 0, 5, -40], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-read-never-written", "xfn_aneg47", 4, true, vec![0, "xfn_aneg47"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![2, 0, 5, -40], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-merge-raw-in-scanned-slot", "xfn_aneg48", 4, true, vec![0, "xfn_aneg48"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![142, 5, -40, 7], vec![10, 7, 0], vec![5, "e", 1], vec![142, 5, -8, 4], vec![0, 1], vec![4, 0, 1], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-staged-outside-window", "xfn_aneg49", 4, true, vec![0, "xfn_aneg49"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![142, 5, -40, 7], vec![14, 6, 5, -40], vec![4, 7, 1], vec![9, "rt_b_list"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-count-above-limit", "xfn_aneg50", 60, true, vec![0, "xfn_aneg50"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 512], vec![142, 5, -8, 55], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-stale-movss-launder", "xfn_aneg51", 4, true, vec![0, "xfn_aneg51"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![3, 5, -40, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![92, 0, 0], vec![115, 5, -40, 0], vec![2, 0, 5, -40], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-unaligned-movsd-stale", "xfn_aneg52", 5, true, vec![0, "xfn_aneg52"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![3, 5, -48, 0], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![92, 0, 0], vec![96, 5, -44, 0], vec![2, 0, 5, -48], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-partial-gpr-below-window", "xfn_aneg53", 5, true, vec![0, "xfn_aneg53"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 0, 8], vec![3, 5, -40, 0], vec![3, 5, -48, 0], vec![142, 5, -8, 4], vec![4, 1, 12345], vec![136, 5, -48, 1], vec![142, 5, -8, 5], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![4, 0, 7], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        cons(
            "air-neg-catch-nonhandler",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("h.catch.enter"), vec![sym("blk"), sym("hnd")]],
                        vec![sym("h.catch.exit")],
                        vec![sym("ret"), sym("x")]
                    ],
                    vec![sym("block"), sym("hnd"), vec![vec![sym("y"), sym("val")]], vec![sym("ret"), sym("y")]]
                ]
            ]
        ),
        cons(
            "air-neg-catch-ptr-param",
            vec![
                sym("air-module"),
                sym("m"),
                vec![
                    sym("func"),
                    sym("f"),
                    vec![vec![sym("x"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("x"), sym("val")]],
                        vec![sym("h.catch.enter"), vec![sym("blk"), sym("hnd")]],
                        vec![sym("h.catch.exit")],
                        vec![sym("ret"), sym("x")]
                    ],
                    vec![
                        sym("block"),
                        sym("hnd"),
                        vec![vec![sym("p"), sym("ptr")]],
                        vec![sym("attrs"), sym("handler")],
                        vec![sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-untag-rbp-launder", "xfn_aneg55", 2, true, vec![0, "xfn_aneg55"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![14, 11, 5, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-untag-raw-launder", "xfn_aneg56", 2, true, vec![0, "xfn_aneg56"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 11, 12345], vec![11, 11, -5], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-untag-fx-launder", "xfn_aneg57", 2, true, vec![0, "xfn_aneg57"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 11, 16], vec![11, 11, -5], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-untag-rbp-copy", "xfn_aneg58", 2, true, vec![0, "xfn_aneg58"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 11, 5], vec![14, 11, 11, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-untag-r13-copy", "xfn_aneg59", 2, true, vec![0, "xfn_aneg59"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 11, 13], vec![11, 11, -5], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-fallthrough", "xfn_aneg60", 3, true, vec![0, "xfn_aneg60"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![70, 9, 208], vec![10, 9, 0], vec![5, "e", "rt_unwind_return"], vec![2, 5, 9, 8], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-no-catch-prov", "xfn_aneg61", 3, true, vec![0, "xfn_aneg61"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![4, 9, 0], vec![4, 11, 2], vec![71, 216, 11], vec![2, 10, 9, 16], vec![71, 224, 10], vec![2, 10, 9, 0], vec![71, 208, 10], vec![2, 5, 9, 8], vec![2, 4, 9, 16], vec![2, 11, 9, 24], vec![1, 0, 7], vec![60, 11]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-r9-clobbered", "xfn_aneg62", 3, true, vec![0, "xfn_aneg62"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![70, 9, 208], vec![10, 9, 0], vec![5, "e", "rt_unwind_return"], vec![4, 9, 123], vec![4, 11, 2], vec![71, 216, 11], vec![2, 10, 9, 16], vec![71, 224, 10], vec![2, 10, 9, 0], vec![71, 208, 10], vec![2, 5, 9, 8], vec![2, 4, 9, 16], vec![2, 11, 9, 24], vec![1, 0, 7], vec![60, 11]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-bad-merge", "xfn_aneg63", 3, true, vec![0, "xfn_aneg63"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![10, 7, 0], vec![5, "e", ".Ln22_bad"], vec![70, 9, 208], vec![10, 9, 0], vec![5, "e", "rt_unwind_return"], vec![7, ".Ln22_join"], vec![0, ".Ln22_bad"], vec![4, 9, 0], vec![0, ".Ln22_join"], vec![4, 11, 2], vec![71, 216, 11], vec![2, 10, 9, 16], vec![71, 224, 10], vec![2, 10, 9, 0], vec![71, 208, 10], vec![2, 5, 9, 8], vec![2, 4, 9, 16], vec![2, 11, 9, 24], vec![1, 0, 7], vec![60, 11]),
        xav_amir_neg("air-mir-neg-n22-tail-missing-jmp", "xfn_aneg64", 3, true, vec![0, "xfn_aneg64"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![70, 9, 208], vec![10, 9, 0], vec![5, "e", "rt_unwind_return"], vec![4, 11, 2], vec![71, 216, 11], vec![2, 10, 9, 16], vec![71, 224, 10], vec![2, 10, 9, 0], vec![71, 208, 10], vec![2, 5, 9, 8], vec![2, 4, 9, 16], vec![2, 11, 9, 24], vec![1, 0, 7], vec![21]),
        xav_amir_neg("air-mir-neg-n22-arena-and-rsp-no-prov", "xfn_aneg65", 3, true, vec![0, "xfn_aneg65"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![4, 9, 0], vec![18, 7], vec![18, 2], vec![18, 1], vec![18, 8], vec![18, 9], vec![1, 10, 4], vec![31, 4, -16], vec![18, 10], vec![12, 4, 8], vec![2, 7, 9, 8], vec![1, 6, 9], vec![9, "rt_arena_unwind_to"], vec![11, 4, 8], vec![19, 10], vec![1, 4, 10], vec![19, 9], vec![19, 8], vec![19, 1], vec![19, 2], vec![19, 7], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-n22-arena-wrong-callee", "xfn_aneg66", 3, true, vec![0, "xfn_aneg66"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![70, 9, 208], vec![10, 9, 0], vec![5, "e", "rt_unwind_return"], vec![18, 7], vec![18, 2], vec![18, 1], vec![18, 8], vec![18, 9], vec![1, 10, 4], vec![31, 4, -16], vec![18, 10], vec![12, 4, 8], vec![2, 7, 9, 8], vec![1, 6, 9], vec![9, "rt_b_cons"], vec![11, 4, 8], vec![19, 10], vec![1, 4, 10], vec![19, 9], vec![19, 8], vec![19, 1], vec![19, 2], vec![19, 7], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-n22-mv-recv-unguarded-rdx", "xfn_aneg67", 3, true, vec![0, "xfn_aneg67"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![15, 0, ".Lh58"], vec![7, ".Lend58"], vec![0, ".Lh58"], vec![1, 3, 2], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![0, ".Lend58"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-n22-mv-cmov-raw-launder", "xfn_aneg68", 3, true, vec![0, "xfn_aneg68"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![15, 0, ".Lh59"], vec![7, ".Lend59"], vec![0, ".Lh59"], vec![70, 11, 224], vec![22, 11, 4], vec![5, "ne", ".Lend59"], vec![70, 11, 216], vec![4, 2, 1], vec![4, 0, 7], vec![10, 11, 1], vec![76, "le", 2, 0], vec![1, 3, 2], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![0, ".Lend59"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21])
    ]
}

/// Run every AIR/MIR negative fault-injection test via the shared checked negative-case runner.
/// Run AIR-H/AIR-L/MIR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
pub fn xav_run_air_neg_rt_loop(tests: XaiNegCaseList, rt_tbls: Vec<Val>, cnt: i64, verbose: Val, logs_rev: XaiStrList) -> Val {
    if tests.is_none() {
        (true, cnt, reverse(logs_rev), None)
    } else {
        let tc = head(tests);
        let name = head(tc);
        let form = tail(tc);
        let (ok, msg, _af, _mf, _mi) = xav_verify_air_form_rt(form, rt_tbls);
        if al_truthy(ok) {
            (None, cnt, reverse(logs_rev), concat("AIR negative test FAILED to reject: ", name))
        } else {
            let nlogs = if al_truthy(verbose) {
                cons(concat("  [REJECT OK] ", name, ": ", msg), logs_rev)
            } else {
                logs_rev
            };
            xav_run_air_neg_rt_loop(tail(tests), rt_tbls, al_wrap((cnt + 1)), verbose, nlogs)
        }
    }
}

/// Run all AIR-H/AIR-L and lowered x86-64 MIR negative fault-injection tests, failing if any faulty case passes.
// !caps: !io
pub fn xav_run_air_neg_loop(tests: XaiNegCaseList, cnt: i64, verbose: Val) -> Val {
    let (ok, ncnt, logs, err) = xav_run_air_neg_rt_loop(tests, xav_make_rt_tables(), cnt, verbose, None);
    xav_print_lines(logs);
    (ok, ncnt, err)
}

/// Source fixture shared by the runtime regression corpus and the AIR verifier suites.
pub fn xav_air_funcall_mv_path() -> String {
    "tests/regress/sol1_r5_funcall_mv.aln"
}

/// Run AIR and AIR-M4b verification on representative programs, including the funcall MV regression.
pub fn xav_air_self_test_targets() -> XaiStrPairList {
    vec![
        cons("hello_pure", "examples/hello_pure.aln"),
        cons("multicore_actors", "examples/multicore_actors.aln"),
        cons("verif_targets", "bench/verify/verif_targets.aln"),
        cons("mini_alien", "bench/mini_alien.aln"),
        cons("funcall_mv", xav_air_funcall_mv_path())
    ]
}

/// Construct a kind-matched failure result vector when a self-test worker throws or crashes on a job.
pub fn xav_st_crash_res(kind: Val, msg: String) -> Val {
    if (al_eq(kind, sym("neg-leg")) || al_eq(kind, sym("neg-air")) || al_eq(kind, sym("gcd"))) {
        vec![None, 0, 0, None, msg]
    } else if al_eq(kind, sym("enc")) {
        vec![None, msg, None]
    } else {
        vec![None, msg, 0, 0, 0]
    }
}

/// Execute one parallel self-test work unit (`'leg`, `'air`, `'air-o2`, `'gcd`, `'enc`, `'neg-leg`, or `'neg-air`) using
/// shared runtime tables.
// !caps: (!fs !exec !try)
pub fn xav_st_run_one_raw(job: Val, comp: String, td: String, rt_tbls: Vec<Val>, verbose: Val) -> Val {
    let kind = al_at(job, 0);
    if al_eq(kind, sym("leg")) {
        let path = al_at(job, 2);
        let tag = al_at(job, 3);
        let o2_p = al_at(job, 4);
        if (!al_truthy(xav_file_exists_p(path))) {
            vec![None, concat("self-test target missing: ", path), 0, 0]
        } else {
            let (ok, msg, nf, ni) = xav_verify_lisp_opt_rt(comp, path, td, tag, o2_p, rt_tbls);
            vec![ok, msg, nf, ni]
        }
    } else if al_eq(kind, sym("air")) {
        let path = al_at(job, 2);
        let tag = al_at(job, 3);
        let m4b_p = al_at(job, 4);
        if (!al_truthy(xav_file_exists_p(path))) {
            vec![None, concat("AIR self-test target missing: ", path), 0, 0, 0]
        } else {
            let (ok, msg, af, mf, mi) = xav_verify_lisp_air_rt(comp, path, td, tag, m4b_p, rt_tbls);
            vec![ok, msg, af, mf, mi]
        }
    } else if al_eq(kind, sym("air-o2")) {
        let path = al_at(job, 2);
        let tag = al_at(job, 3);
        if (!al_truthy(xav_file_exists_p(path))) {
            vec![None, concat("AIR -O2 self-test target missing: ", path), 0, 0, 0]
        } else {
            let (ok, msg, af, mf, mi) = xav_verify_lisp_air_o2_rt(comp, path, td, tag, rt_tbls);
            vec![ok, msg, af, mf, mi]
        }
    } else if al_eq(kind, sym("gcd")) {
        let cases = xav_gcd_unit_cases();
        let (ok, ncnt, logs, err) = xav_run_gcd_units_rt_loop(cases, comp, 0, verbose, None);
        vec![ok, ncnt, xav_list_len(cases), logs, err]
    } else if al_eq(kind, sym("enc")) {
        let (ok, msg, skip_msg) = xav_run_check_encoder_quiet(comp, td);
        vec![ok, msg, skip_msg]
    } else if al_eq(kind, sym("neg-leg")) {
        let negs = xav_negative_tests();
        let (ok, ncnt, logs, err) = xav_run_neg_tests_rt_loop(negs, rt_tbls, 0, verbose, None);
        vec![ok, ncnt, xav_list_len(negs), logs, err]
    } else if al_eq(kind, sym("neg-air")) {
        let negs = xav_air_negative_tests();
        let (ok, ncnt, logs, err) = xav_run_air_neg_rt_loop(negs, rt_tbls, 0, verbose, None);
        vec![ok, ncnt, xav_list_len(negs), logs, err]
    } else {
        vec![None, concat("unknown self-test job kind: ", kind.to_string())]
    }
}

/// Execute one parallel self-test work unit under `xa-try`, converting exceptions into kind-matched failure vectors.
// !caps: (!fs !exec !try)
pub fn xav_st_run_one(job: Val, comp: String, td: String, rt_tbls: Vec<Val>, verbose: Val) -> Vec<Val> {
    let kind = al_at(job, 0);
    let tr = xa_try(
        (|| -> Vec<Val> {
            xav_st_run_one_raw(job, comp, td, rt_tbls, verbose)
        })
    );
    if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) {
        al_at(tr, 1)
    } else {
        xav_st_crash_res(kind, concat("verifier exception: ", (al_at(tr, 1)).to_string()))
    }
}

/// OS-thread worker actor executing self-test verification jobs until receiving nil, isolating job exceptions via `xa-try`.
// !caps: (!actors !fs !exec !try)
pub fn xav_st_worker(parent: Val, comp: String, td: String, rt_tbls: Vec<Val>, verbose: Val) -> Val {
    let job = recv();
    if job.is_none() {
        None
    } else {
        let jkey = al_at(job, 1);
        let res = xav_st_run_one(job, comp, td, rt_tbls, verbose);
        send(parent, vec![sym("xav-ok"), self_(), jkey, res]);
        xav_st_worker(parent, comp, td, rt_tbls, verbose)
    }
}

/// Spawn and monitor `n` OS-thread worker actors for parallel verifier self-test execution.
// !caps: (!actors !fs !exec !try)
pub fn xav_st_spawn_workers(parent: Val, comp: String, td: String, rt_tbls: Vec<Val>, verbose: Val, n: i64, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        let pid = spawn(xav_st_worker, vec![parent, comp, td, rt_tbls, verbose]);
        monitor(pid);
        xav_st_spawn_workers(parent, comp, td, rt_tbls, verbose, al_wrap((n - 1)), cons(pid, acc))
    }
}

/// Build initial live-worker PID membership set for filtering monitor `down` notices.
pub fn xav_st_init_live(pids: Val, m: Val) -> Val {
    if pids.is_none() {
        m
    } else {
        xav_st_init_live(tail(pids), map_put(m, head(pids), true))
    }
}

/// Deal the initial wave of self-test jobs to spawned worker actors, recording active job vectors and shutting down excess workers.
// !caps: !actors
pub fn xav_st_dispatch_init(pids: Vec<Pid>, jobs: Vec<Val>, pend: i64, active: HashMap<Pid, Vec<Val>>) -> (Vec<Val>, i64, HashMap<Pid, Vec<Val>>) {
    if pids.is_none() {
        (jobs, pend, active)
    } else if jobs.is_none() {
        send(head(pids), None);
        xav_st_dispatch_init(tail(pids), None, pend, active)
    } else {
        let wpid = head(pids);
        let job = head(jobs);
        send(wpid, job);
        xav_st_dispatch_init(tail(pids), tail(jobs), al_wrap((pend + 1)), map_put(active, wpid, job))
    }
}

/// Mark remaining queued jobs with kind-matched crash failure vectors if all monitored workers die before draining the queue.
pub fn xav_st_fail_queued(rem_jobs: Val, reason: Val, res_map: Val) -> Val {
    if rem_jobs.is_none() {
        res_map
    } else {
        let job = head(rem_jobs);
        let kind = al_at(job, 0);
        let jkey = al_at(job, 1);
        xav_st_fail_queued(tail(rem_jobs), reason, map_put(res_map, jkey, xav_st_crash_res(kind, concat("verifier worker crashed: ", reason.to_string()))))
    }
}

/// Coordinator loop collecting worker completions and draining monitored `down` notices until all live workers exit.
// !caps: !actors
pub fn xav_st_pool_loop(rem_jobs: Val, pending: i64, alive: i64, res_map: Val, active: Val, live: Val) -> Val {
    if ((pending <= 0) && (alive <= 0)) {
        res_map
    } else {
        let msg = recv();
        if (pairp(msg) && al_eq(head(msg), sym("down")) && live.contains_key(nth(1, msg))) {
            let wpid = nth(1, msg);
            let reason = nth(2, msg);
            let job = active.get(wpid);
            let nlive = map_del(live, wpid);
            let nalive = al_wrap((alive - 1));
            if job.is_none() {
                xav_st_pool_loop(rem_jobs, pending, nalive, res_map, active, nlive)
            } else {
                let nactive = map_del(active, wpid);
                let kind = al_at(job, 0);
                let jkey = al_at(job, 1);
                let nrmap = map_put(res_map, jkey, xav_st_crash_res(kind, concat("verifier worker crashed: ", reason.to_string())));
                let npend = al_wrap((pending - 1));
                if ((npend <= 0) && pairp(rem_jobs)) {
                    xav_st_pool_loop(None, 0, nalive, xav_st_fail_queued(rem_jobs, reason, nrmap), nactive, nlive)
                } else {
                    xav_st_pool_loop(rem_jobs, npend, nalive, nrmap, nactive, nlive)
                }
            }
        } else if (vecp(msg) &&
            (msg.len() == 4) &&
            al_eq(al_at(msg, 0), sym("xav-ok")) &&
            live.contains_key(al_at(msg, 1))) {
            let wpid = al_at(msg, 1);
            let jkey = al_at(msg, 2);
            let nrmap = map_put(res_map, jkey, al_at(msg, 3));
            let nactive = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
            if rem_jobs.is_none() {
                send(wpid, None);
                xav_st_pool_loop(None, al_wrap((pending - 1)), alive, nrmap, nactive, live)
            } else {
                let njob = head(rem_jobs);
                send(wpid, njob);
                xav_st_pool_loop(tail(rem_jobs), pending, alive, nrmap, map_put(nactive, wpid, njob), live)
            }
        } else {
            xav_st_pool_loop(rem_jobs, pending, alive, res_map, active, live)
        }
    }
}

/// Execute a list of self-test jobs sequentially into a key-indexed result map (used when `--jobs 1`).
// !caps: (!fs !exec !try)
pub fn xav_st_run_serial(job_list: Val, comp: String, td: String, rt_tbls: Vec<Val>, verbose: Val, res_map: Val) -> Val {
    if job_list.is_none() {
        res_map
    } else {
        let job = head(job_list);
        let res = xav_st_run_one(job, comp, td, rt_tbls, verbose);
        xav_st_run_serial(tail(job_list), comp, td, rt_tbls, verbose, map_put(res_map, al_at(job, 1), res))
    }
}

/// Run a list of self-test jobs serially (when `jobs <= 1`) or across up to `jobs` monitored worker actors.
// !caps: (!fs !exec !actors !try)
pub fn xav_st_run_pool(job_list: Val, comp: String, td: String, rt_tbls: Vec<Val>, verbose: Val, jobs: i64) -> Val {
    let nj = xav_list_len(job_list);
    if (nj == 0) {
        HashMap::new()
    } else if (jobs <= 1) {
        xav_st_run_serial(job_list, comp, td, rt_tbls, verbose, HashMap::new())
    } else {
        let nw = (if (jobs < nj) { jobs } else { nj });
        let pids = xav_st_spawn_workers(self_(), comp, td, rt_tbls, verbose, nw, None);
        let live0 = xav_st_init_live(pids, HashMap::new());
        let (rem, pend, active) = xav_st_dispatch_init(pids, job_list, 0, HashMap::new());
        xav_st_pool_loop(rem, pend, nw, HashMap::new(), active, live0)
    }
}

/// Aggregate legacy positive target results (-O1 and -O2) from the parallel result map in canonical target order.
// !caps: !io
pub fn xav_collect_leg_pos(targets: XaiStrPairList, rmap: Val, tot_fns: i64, tot_insts: i64, verbose: Val) -> Val {
    if targets.is_none() {
        (true, tot_fns, tot_insts, None)
    } else {
        let ent = head(targets);
        let tag = head(ent);
        let path = tail(ent);
        let r1 = rmap.get(concat("leg:", tag, ":o1"));
        let r2 = rmap.get(concat("leg:", tag, ":o2"));
        if (r1.is_none() || (al_at(r1, 0)).is_none()) {
            (None, tot_fns, tot_insts, concat(path, " (-O1): ", (if r1.is_none() { "missing worker result" } else { al_at(r1, 1) })))
        } else {
            if al_truthy(verbose) {
                print(concat("  [OK] ", path, " -O1: fns=", (al_at(r1, 2)).to_string(), " insts=", (al_at(r1, 3)).to_string()));
            }
            if (r2.is_none() || (al_at(r2, 0)).is_none()) {
                (None, tot_fns, tot_insts, concat(path, " (-O2): ", (if r2.is_none() { "missing worker result" } else { al_at(r2, 1) })))
            } else {
                if al_truthy(verbose) {
                    print(concat("  [OK] ", path, " -O2: fns=", (al_at(r2, 2)).to_string(), " insts=", (al_at(r2, 3)).to_string()));
                }
                xav_collect_leg_pos(tail(targets), rmap, al_wrap((tot_fns + al_wrap((al_at(r1, 2) + al_at(r2, 2))))), al_wrap((tot_insts + al_wrap((al_at(r1, 3) + al_at(r2, 3))))), verbose)
            }
        }
    }
}

/// Aggregate AIR positive target results (--backend air and air-m4b) from the parallel result map in canonical order.
// !caps: !io
pub fn xav_collect_air_pos(targets: XaiStrPairList, rmap: Val, tot_af: i64, tot_mf: i64, tot_mi: i64, verbose: Val) -> Val {
    if targets.is_none() {
        (true, tot_af, tot_mf, tot_mi, None)
    } else {
        let ent = head(targets);
        let tag = head(ent);
        let path = tail(ent);
        let r1 = rmap.get(concat("air:", tag, ":air"));
        let r2 = rmap.get(concat("air:", tag, ":m4b"));
        if (r1.is_none() || (al_at(r1, 0)).is_none()) {
            (None, tot_af, tot_mf, tot_mi, concat(path, " (--backend air): ", (if r1.is_none() { "missing worker result" } else { al_at(r1, 1) })))
        } else {
            if al_truthy(verbose) {
                print(concat("  [OK] ", path, " --backend air: air_fns=", (al_at(r1, 2)).to_string(), " mir_fns=", (al_at(r1, 3)).to_string(), " mir_insts=", (al_at(r1, 4)).to_string()));
            }
            if (r2.is_none() || (al_at(r2, 0)).is_none()) {
                (None, tot_af, tot_mf, tot_mi, concat(path, " (--backend air-m4b): ", (if r2.is_none() { "missing worker result" } else { al_at(r2, 1) })))
            } else {
                if al_truthy(verbose) {
                    print(concat("  [OK] ", path, " --backend air-m4b: air_fns=", (al_at(r2, 2)).to_string(), " mir_fns=", (al_at(r2, 3)).to_string(), " mir_insts=", (al_at(r2, 4)).to_string()));
                }
                xav_collect_air_pos(tail(targets), rmap, al_wrap((tot_af + al_wrap((al_at(r1, 2) + al_at(r2, 2))))), al_wrap((tot_mf + al_wrap((al_at(r1, 3) + al_at(r2, 3))))), al_wrap((tot_mi + al_wrap((al_at(r1, 4) + al_at(r2, 4))))), verbose)
            }
        }
    }
}

/// The positive AIR targets whose `-O2` MIR (running GC slot counts) is within the verifier's model
/// (bench/mini_alien.aln's `-O2` MIR has cross-function conditional tail jumps the MIR verifier does not model).
pub fn xav_air_o2_self_test_targets() -> XaiStrPairList {
    vec![
        cons("hello_pure", "examples/hello_pure.aln"),
        cons("multicore_actors", "examples/multicore_actors.aln"),
        cons("verif_targets", "bench/verify/verif_targets.aln"),
        cons("funcall_mv", xav_air_funcall_mv_path())
    ]
}

/// Collect the positive AIR, M4b and -O2 target results, totaling the verified AIR and MIR counts.
// !caps: !io
pub fn xav_collect_air_o2(targets: XaiStrPairList, rmap: Val, tot_af: i64, tot_mf: i64, tot_mi: i64, verbose: Val) -> Val {
    let (ok_p, af, mf, mi, err_p) = xav_collect_air_pos(xav_air_self_test_targets(), rmap, tot_af, tot_mf, tot_mi, verbose);
    if ok_p.is_none() {
        (None, af, mf, mi, err_p)
    } else {
        xav_collect_air_o2_loop(targets, rmap, af, mf, mi, verbose)
    }
}

/// Fold the `-O2` AIR target results into the running totals, failing on the first missing or failed result.
// !caps: !io
pub fn xav_collect_air_o2_loop(targets: XaiStrPairList, rmap: Val, tot_af: i64, tot_mf: i64, tot_mi: i64, verbose: Val) -> Val {
    if targets.is_none() {
        (true, tot_af, tot_mf, tot_mi, None)
    } else {
        let ent = head(targets);
        let r = rmap.get(concat("air:", head(ent), ":o2"));
        if (r.is_none() || (al_at(r, 0)).is_none()) {
            (None, tot_af, tot_mf, tot_mi, concat(tail(ent), " (--backend air -O2): ", (if r.is_none() { "missing worker result" } else { al_at(r, 1) })))
        } else {
            if al_truthy(verbose) {
                print(concat("  [OK] ", tail(ent), " --backend air -O2: air_fns=", (al_at(r, 2)).to_string(), " mir_fns=", (al_at(r, 3)).to_string(), " mir_insts=", (al_at(r, 4)).to_string()));
            }
            xav_collect_air_o2_loop(tail(targets), rmap, al_wrap((tot_af + al_at(r, 2))), al_wrap((tot_mf + al_at(r, 3))), al_wrap((tot_mi + al_at(r, 4))), verbose)
        }
    }
}

/// Final self-test summary: fail when the xa-gcd-run unit check job failed (printing its logs), else join the
/// legacy part LEG, the gcd unit count and the AIR/encoder part REST.
// !caps: !io
pub fn xav_st_gcd_summary(rg: Val, leg: String, rest: String) -> Val {
    if rg.is_none() {
        (None, "xa-gcd-run unit checks: missing worker result")
    } else {
        if pairp(al_at(rg, 3)) {
            xav_print_lines(al_at(rg, 3));
        }
        if (al_at(rg, 0)).is_none() {
            (None, (al_at(rg, 4)).to_string())
        } else {
            (true, concat(leg, " gcd_units=", (al_at(rg, 1)).to_string(), "/", (al_at(rg, 2)).to_string(), " ", rest))
        }
    }
}

/// Collect the positive N-22 multi-value `return-val` AIR/M4b/AIR-O2 results from `rmap` and add to running totals.
// !caps: !io
pub fn xav_collect_air_reg_n22(rmap: Val, af: i64, mf: i64, mi: i64, verbose: Val) -> Val {
    let r1 = rmap.get("air:reg_n22:air");
    let r2 = rmap.get("air:reg_n22:m4b");
    let r3 = rmap.get("air:reg_n22:o2");
    if (r1.is_none() || (al_at(r1, 0)).is_none()) {
        (None, af, mf, mi, concat("reg_n22 (--backend air): ", (if r1.is_none() { "missing worker result" } else { al_at(r1, 1) })))
    } else if (r2.is_none() || (al_at(r2, 0)).is_none()) {
        (None, af, mf, mi, concat("reg_n22 (--backend air-m4b): ", (if r2.is_none() { "missing worker result" } else { al_at(r2, 1) })))
    } else if (r3.is_none() || (al_at(r3, 0)).is_none()) {
        (None, af, mf, mi, concat("reg_n22 (--backend air -O2): ", (if r3.is_none() { "missing worker result" } else { al_at(r3, 1) })))
    } else {
        if al_truthy(verbose) {
            print(concat("  [OK] reg_n22 --backend air: air_fns=", (al_at(r1, 2)).to_string(), " mir_fns=", (al_at(r1, 3)).to_string(), " mir_insts=", (al_at(r1, 4)).to_string()));
            print(concat("  [OK] reg_n22 --backend air-m4b: air_fns=", (al_at(r2, 2)).to_string(), " mir_fns=", (al_at(r2, 3)).to_string(), " mir_insts=", (al_at(r2, 4)).to_string()));
            print(concat("  [OK] reg_n22 --backend air -O2: air_fns=", (al_at(r3, 2)).to_string(), " mir_fns=", (al_at(r3, 3)).to_string(), " mir_insts=", (al_at(r3, 4)).to_string()));
        }
        (true, al_wrap((af + al_wrap((al_at(r1, 2) + al_wrap((al_at(r2, 2) + al_at(r3, 2))))))), al_wrap((mf + al_wrap((al_at(r1, 3) + al_wrap((al_at(r2, 3) + al_at(r3, 3))))))), al_wrap((mi + al_wrap((al_at(r1, 4) + al_wrap((al_at(r2, 4) + al_at(r3, 4))))))), None)
    }
}

/// Run the complete AIR+MIR verifier self-test suite in parallel across `jobs` workers and return a summary string.
// !caps: (!io !fs !exec !actors !try)
pub fn xav_run_air_suite_jobs(comp: String, td: String, verbose: Val, jobs: i64) -> Val {
    let rt_tbls = xav_make_rt_tables();
    let n22_lp = xav_write_n22_reg(td);
    let air_jobs = vec![
        vec![sym("air"), "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", None],
        vec![sym("air"), "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true],
        vec![sym("air"), "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", None],
        vec![
            sym("air"),
            "air:multicore_actors:air",
            "examples/multicore_actors.aln",
            "multicore_actors_air",
            None
        ],
        vec![
            sym("air"),
            "air:verif_targets:air",
            "bench/verify/verif_targets.aln",
            "verif_targets_air",
            None
        ],
        vec![sym("air"), "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", true],
        vec![
            sym("air"),
            "air:multicore_actors:m4b",
            "examples/multicore_actors.aln",
            "multicore_actors_m4b",
            true
        ],
        vec![
            sym("air"),
            "air:verif_targets:m4b",
            "bench/verify/verif_targets.aln",
            "verif_targets_m4b",
            true
        ],
        vec![sym("air-o2"), "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"],
        vec![
            sym("air-o2"),
            "air:multicore_actors:o2",
            "examples/multicore_actors.aln",
            "multicore_actors_air_o2"
        ],
        vec![
            sym("air-o2"),
            "air:verif_targets:o2",
            "bench/verify/verif_targets.aln",
            "verif_targets_air_o2"
        ],
        vec![sym("air"), "air:reg_n22:air", n22_lp, "reg_n22_air", None],
        vec![sym("air"), "air:reg_n22:m4b", n22_lp, "reg_n22_m4b", true],
        vec![sym("air-o2"), "air:reg_n22:o2", n22_lp, "reg_n22_air_o2"],
        vec![sym("air"), "air:funcall_mv:air", xav_air_funcall_mv_path(), "funcall_mv_air", None],
        vec![sym("air"), "air:funcall_mv:m4b", xav_air_funcall_mv_path(), "funcall_mv_m4b", true],
        vec![sym("air-o2"), "air:funcall_mv:o2", xav_air_funcall_mv_path(), "funcall_mv_air_o2"],
        vec![sym("neg-air"), "neg:air"]
    ];
    let rmap = xav_st_run_pool(air_jobs, comp, td, rt_tbls, verbose, jobs);
    let (ok_p0, af0, mf0, mi0, err_p0) = xav_collect_air_o2(xav_air_o2_self_test_targets(), rmap, 0, 0, 0, verbose);
    if ok_p0.is_none() {
        (None, err_p0)
    } else {
        let (ok_p, af, mf, mi, err_p) = xav_collect_air_reg_n22(rmap, af0, mf0, mi0, verbose);
        if ok_p.is_none() {
            (None, err_p)
        } else {
            let rn = rmap.get("neg:air");
            if rn.is_none() {
                (None, "AIR negative test suite missing worker result")
            } else {
                if pairp(al_at(rn, 3)) {
                    xav_print_lines(al_at(rn, 3));
                }
                if (al_at(rn, 0)).is_none() {
                    (None, (al_at(rn, 4)).to_string())
                } else {
                    (true, concat("air_targets=5x2+4xO2 air_fns=", af.to_string(), " air_mir_fns=", mf.to_string(), " air_mir_insts=", mi.to_string(), " air_faults=", (al_at(rn, 1)).to_string(), "/", (al_at(rn, 2)).to_string()))
                }
            }
        }
    }
}

/// Direct unit checks of the compiler's running GC slot count pass (xa-gcd-run): (name args expected), ARGS the
/// --args list (chunks ns base dnew dold nogc cold) and EXPECTED its printed (initmask plan count) result.
pub fn xav_gcd_unit_cases() -> Val {
    vec![
        vec![
            "gcd-jt-unrelated-jmpr",
            "((((3 5 -40 0) (9 \"rt_b_cons\") (15 10 \"jtbl\") (0 \"L_ind\") (60 11) (0 \"L_a\") (4 0 8) (7 \"L_end\") (0 \"L_b\") (2 0 5 -40) (0 \"L_end\") (2 15 5 -32) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\")) nil nil 1000)",
            "(0 ((1 0 4)) 3)"
        ],
        vec![
            "gcd-jt-exact",
            "((((4 0 8) (9 \"rt_b_cons\") (15 1 \"jtbl\") (44 2 1 0) (60 2) (0 \"L_a\") (2 0 5 -40) (1 4 5) (19 5) (21) (0 \"L_b\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\") (47 \"L_b\")) nil nil 1000)",
            "(8 ((1 0 4) (12 0 4)) 3)"
        ],
        vec![
            "gcd-simd-store-width",
            "((((98 5 -48 0) (9 \"rt_b_cons\") (1 4 5) (19 5) (21))) 4 3 nil nil nil 1000)",
            "nil"
        ],
        vec![
            "gcd-raw-immediate-store",
            "((((142 5 -40 1) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "nil"
        ],
        vec![
            "gcd-staged-window",
            "((((3 5 -48 0) (3 5 -40 0) (4 7 2) (14 6 5 -48) (9 \"rt_b_list\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "(0 ((3 0 5)) 3)"
        ],
        vec![
            "gcd-loop-floor",
            "((((0 \"L\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "(8 nil 4)"
        ],
        vec![
            "gcd-cold-path-store",
            "((((0 \"L\") (3 5 -40 0) (5 \"ne\" \"C\") (0 \"K\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21) (0 \"C\") (9 \"rt_b_cons\") (7 \"K\"))) 5 3 nil nil nil 9)",
            "(0 ((10 0 4)) 3)"
        ],
        vec![
            "gcd-staged-window-gc-rw",
            "((((3 5 -56 10) (14 7 5 -40) (2 9 5 -56) (3 5 -64 9) (9 \"rt_b_list\") (2 0 5 -64) (1 4 5) (19 5) (21))) 7 3 nil nil nil 1000)",
            "nil"
        ],
        vec![
            "gcd-active-lea-rsp",
            "((((3 5 -40 0) (14 6 4 8) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "nil"
        ]
    ]
}

/// Run every xa-gcd-run unit check against the compiler, collecting log lines instead of printing (worker-safe):
/// (values ok-p passed logs err), failing on the first mismatch.
// !caps: !exec
pub fn xav_run_gcd_units_rt_loop(cases: Val, comp: String, cnt: i64, verbose: Val, logs_rev: Val) -> Val {
    if cases.is_none() {
        (true, cnt, reverse(logs_rev), None)
    } else {
        let c = head(cases);
        let name = nth(0, c);
        let (ok, out) = xav_run_cmd(vec![comp, "--call", "xa-gcd-run", "--args", nth(1, c)], name);
        if ok.is_none() {
            (None, cnt, reverse(logs_rev), concat("gcd unit check ", name, ": ", out))
        } else if (!(xav_trim(out) == nth(2, c))) {
            (None, cnt, reverse(logs_rev), concat("gcd unit check ", name, ": expected ", nth(2, c), " got ", xav_trim(out)))
        } else {
            xav_run_gcd_units_rt_loop(tail(cases), comp, al_wrap((cnt + 1)), verbose, if al_truthy(verbose) {
                cons(concat("  [OK] ", name, " -> ", xav_trim(out)), logs_rev)
            } else {
                logs_rev
            })
        }
    }
}

/// Run the complete AIR+MIR verifier self-test suite, including optimized and fault-injection cases.
// !caps: (!io !fs !exec !actors !try)
pub fn xav_run_air_suite(comp: String, td: String, verbose: Val) -> Val {
    xav_run_air_suite_jobs(comp, td, verbose, 8)
}

/// Run the legacy, AIR/MIR, GC slot count, and encoder suites plus their regressions in parallel LPT order.
// !caps: (!io !fs !exec !actors !try)
pub fn xav_run_self_test(comp: String, td: String, verbose: Val, jobs: i64) -> Val {
    let rt_tbls = xav_make_rt_tables();
    let ci_lp = xav_write_cmp_i_reg(td);
    let n20_lp = xav_write_n20_reg(td);
    let n22_lp = xav_write_n22_reg(td);
    let all_jobs = vec![
        vec![sym("air"), "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", None],
        vec![sym("air"), "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true],
        vec![sym("enc"), "enc"],
        vec![sym("leg"), "leg:xa_fuzz:o2", "tools/xa_fuzz.aln", "xa_fuzz_o2", true],
        vec![sym("leg"), "leg:mini_alien:o2", "bench/mini_alien.aln", "mini_alien_o2", true],
        vec![sym("air"), "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", None],
        vec![
            sym("air"),
            "air:multicore_actors:air",
            "examples/multicore_actors.aln",
            "multicore_actors_air",
            None
        ],
        vec![
            sym("air"),
            "air:verif_targets:air",
            "bench/verify/verif_targets.aln",
            "verif_targets_air",
            None
        ],
        vec![sym("leg"), "leg:xa_fuzz:o1", "tools/xa_fuzz.aln", "xa_fuzz_o1", None],
        vec![sym("leg"), "leg:mini_alien:o1", "bench/mini_alien.aln", "mini_alien_o1", None],
        vec![sym("leg"), "leg:verif_targets:o2", "bench/verify/verif_targets.aln", "verif_targets_o2", true],
        vec![sym("leg"), "leg:xa_stdlib:o2", "src/xa_stdlib.aln", "xa_stdlib_o2", true],
        vec![sym("leg"), "leg:verif_targets:o1", "bench/verify/verif_targets.aln", "verif_targets_o1", None],
        vec![sym("leg"), "leg:xa_stdlib:o1", "src/xa_stdlib.aln", "xa_stdlib_o1", None],
        vec![sym("air"), "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", true],
        vec![
            sym("air"),
            "air:multicore_actors:m4b",
            "examples/multicore_actors.aln",
            "multicore_actors_m4b",
            true
        ],
        vec![
            sym("air"),
            "air:verif_targets:m4b",
            "bench/verify/verif_targets.aln",
            "verif_targets_m4b",
            true
        ],
        vec![sym("leg"), "leg:reg_cmp_i:o2", ci_lp, "reg_cmp_i_o2", true],
        vec![sym("leg"), "leg:reg_cmp_i:o1", ci_lp, "reg_cmp_i_o1", None],
        vec![sym("leg"), "leg:reg_n20:o2", n20_lp, "reg_n20_o2", true],
        vec![sym("leg"), "leg:reg_n20:o1", n20_lp, "reg_n20_o1", None],
        vec![sym("air-o2"), "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"],
        vec![
            sym("air-o2"),
            "air:multicore_actors:o2",
            "examples/multicore_actors.aln",
            "multicore_actors_air_o2"
        ],
        vec![
            sym("air-o2"),
            "air:verif_targets:o2",
            "bench/verify/verif_targets.aln",
            "verif_targets_air_o2"
        ],
        vec![sym("air"), "air:reg_n22:air", n22_lp, "reg_n22_air", None],
        vec![sym("air"), "air:reg_n22:m4b", n22_lp, "reg_n22_m4b", true],
        vec![sym("air-o2"), "air:reg_n22:o2", n22_lp, "reg_n22_air_o2"],
        vec![sym("air"), "air:funcall_mv:air", xav_air_funcall_mv_path(), "funcall_mv_air", None],
        vec![sym("air"), "air:funcall_mv:m4b", xav_air_funcall_mv_path(), "funcall_mv_m4b", true],
        vec![sym("air-o2"), "air:funcall_mv:o2", xav_air_funcall_mv_path(), "funcall_mv_air_o2"],
        vec![sym("gcd"), "gcd"],
        vec![sym("neg-leg"), "neg:leg"],
        vec![sym("neg-air"), "neg:air"]
    ];
    let rmap = xav_st_run_pool(all_jobs, comp, td, rt_tbls, verbose, jobs);
    let (ok_pos, tot_fns0, tot_insts0, err_pos) = xav_collect_leg_pos(xav_self_test_targets(), rmap, 0, 0, verbose);
    if ok_pos.is_none() {
        (None, err_pos)
    } else {
        let rci1 = rmap.get("leg:reg_cmp_i:o1");
        let rci2 = rmap.get("leg:reg_cmp_i:o2");
        let rn20a = rmap.get("leg:reg_n20:o1");
        let rn20b = rmap.get("leg:reg_n20:o2");
        if (rci1.is_none() || (al_at(rci1, 0)).is_none()) {
            (None, concat("reg_cmp_i -O1: ", (if rci1.is_none() { "missing worker result" } else { al_at(rci1, 1) })))
        } else if (rci2.is_none() || (al_at(rci2, 0)).is_none()) {
            (None, concat("reg_cmp_i -O2: ", (if rci2.is_none() { "missing worker result" } else { al_at(rci2, 1) })))
        } else if (rn20a.is_none() || (al_at(rn20a, 0)).is_none()) {
            (None, concat("reg_n20 -O1: ", (if rn20a.is_none() { "missing worker result" } else { al_at(rn20a, 1) })))
        } else if (rn20b.is_none() || (al_at(rn20b, 0)).is_none()) {
            (None, concat("reg_n20 -O2: ", (if rn20b.is_none() { "missing worker result" } else { al_at(rn20b, 1) })))
        } else {
            let tot_fns = al_wrap((tot_fns0 + al_wrap((al_wrap((al_at(rci1, 2) + al_at(rci2, 2))) + al_wrap((al_at(rn20a, 2) + al_at(rn20b, 2)))))));
            let tot_insts = al_wrap((tot_insts0 + al_wrap((al_wrap((al_at(rci1, 3) + al_at(rci2, 3))) + al_wrap((al_at(rn20a, 3) + al_at(rn20b, 3)))))));
            let rn_leg = rmap.get("neg:leg");
            if rn_leg.is_none() {
                (None, "legacy negative test suite missing worker result")
            } else {
                if pairp(al_at(rn_leg, 3)) {
                    xav_print_lines(al_at(rn_leg, 3));
                }
                if (al_at(rn_leg, 0)).is_none() {
                    (None, (al_at(rn_leg, 4)).to_string())
                } else {
                    let (ok_ap0, af0, mf0, mi0, err_ap0) = xav_collect_air_o2(xav_air_o2_self_test_targets(), rmap, 0, 0, 0, verbose);
                    if ok_ap0.is_none() {
                        (None, concat("AIR verification failed: ", err_ap0))
                    } else {
                        let (ok_ap, af, mf, mi, err_ap) = xav_collect_air_reg_n22(rmap, af0, mf0, mi0, verbose);
                        if ok_ap.is_none() {
                            (None, concat("AIR verification failed: ", err_ap))
                        } else {
                            let rn_air = rmap.get("neg:air");
                            if rn_air.is_none() {
                                (None, "AIR verification failed: missing negative test worker result")
                            } else {
                                if pairp(al_at(rn_air, 3)) {
                                    xav_print_lines(al_at(rn_air, 3));
                                }
                                if (al_at(rn_air, 0)).is_none() {
                                    (None, concat("AIR verification failed: ", (al_at(rn_air, 4)).to_string()))
                                } else {
                                    let renc = rmap.get("enc");
                                    if renc.is_none() {
                                        (None, "encoder cross-check failed: missing worker result")
                                    } else {
                                        if stringp(al_at(renc, 2)) {
                                            print(al_at(renc, 2));
                                        }
                                        if (al_at(renc, 0)).is_none() {
                                            (None, concat("encoder cross-check failed: ", al_at(renc, 1)))
                                        } else {
                                            xav_st_gcd_summary(rmap.get("gcd"), concat("targets=4x2 fns=", tot_fns.to_string(), " insts=", tot_insts.to_string(), " neg_rejected=", (al_at(rn_leg, 1)).to_string(), "/", (al_at(rn_leg, 2)).to_string()), concat("air_targets=5x2+4xO2 air_fns=", af.to_string(), " air_mir_fns=", mf.to_string(), " air_mir_insts=", mi.to_string(), " air_faults=", (al_at(rn_air, 1)).to_string(), "/", (al_at(rn_air, 2)).to_string(), " ", al_at(renc, 1)))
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

/// Print CLI usage and option descriptions for alien-ir-verify.
// !caps: !io
pub fn xav_print_help() -> Val {
    print("Alien Pure Native Live IR + AIR/MIR CFG Verifier & 0..176 (174-Opcode) Encoder Cross-Checker");
    print("");
    print("Usage: alien-ir-verify [options]");
    print("  --file <aln>        Dump & verify live IR (-O1 & -O2; or AIR/MIR with --air) of a .aln file");
    print("  --o1                With --file, verify -O1 only");
    print("  --o2                With --file, verify -O2 only");
    print("  --air               Verify AIR-H/AIR-L CFG/SSA/P1 + AIR x86-64 MIR CFG/R1-R4 (with --file or full AIR suite)");
    print("  --air-file <dump>   Directly verify a dumped AIR module or xa-air-mir-dump S-expression file");
    print("  --ir-file <ir>      Directly verify a dumped legacy IR S-expression file");
    print("  --check-encoder     Run exhaustive opcode size + ELF64 vs GAS cross-check");
    print("  --self-test         Run legacy (4x2 + 80 neg + 9 gcd), AIR/MIR (5x2+4xO2 + 71 neg) & encoder cross-check");
    print("  --jobs <N>          Parallel worker threads for --self-test / --air (1..16, default: 8)");
    print("  --compiler <path>   Compiler binary (default: next to this executable)");
    print("  --verbose, -v       Print per-target verification details");
    print("  --help, -h          Show this help message");
    0
}

/// Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
/// resolved), never CWD-relative: running a tool inside an untrusted checkout must not
/// execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
/// Find the index of the final '/' separator in a path string, or -1 if none.
pub fn xav_last_slash(s: String, i: i64) -> i64 {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 47) {
        i
    } else {
        xav_last_slash(s, al_wrap((i - 1)))
    }
}

/// Resolve the directory containing the running verifier binary via /proc/$PPID/exe.
// !caps: !exec
pub fn xav_self_dir() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "");
    let raw = nth(1, ex);
    let n0 = raw.len();
    let out = if ((n0 > 0) && (al_at(raw, al_wrap((n0 - 1))) == 10)) {
        (&raw[0..al_wrap((n0 - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        raw
    };
    let n = out.len();
    if ((nth(0, ex) == 0) && (n > 1) && (al_at(out, 0) == 47)) {
        let i = xav_last_slash(out, al_wrap((n - 1)));
        if (i > 0) {
            (&out[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            "/"
        }
    } else {
        None
    }
}

/// Build a sibling binary path under the verifier's own install directory.
pub fn xav_default_path(dir: Val, name: String) -> String {
    if dir.is_none() {
        ""
    } else if (dir == "/") {
        concat("/", name)
    } else {
        concat(dir, "/", name)
    }
}

/// Populate the default sibling alien-compiler path when --compiler was not supplied.
// !caps: !exec
pub fn xav_fill_defaults(cfg: XaiCfgMap) -> XaiCfgMap {
    if cfg.get("compiler").is_none() {
        map_put(cfg, "compiler", xav_default_path(xav_self_dir(), "alien-compiler"))
    } else {
        cfg
    }
}

/// Construct the default CLI configuration map before argument parsing.
pub fn xav_default_cfg() -> XaiCfgMap {
    let m = HashMap::new();
    let m_2 = map_put(m, "file", None);
    let m_3 = map_put(m_2, "ir-file", None);
    let m_4 = map_put(m_3, "air-file", None);
    let m_5 = map_put(m_4, "air", None);
    let m_6 = map_put(m_5, "o1-only", None);
    let m_7 = map_put(m_6, "o2-only", None);
    let m_8 = map_put(m_7, "check-encoder", None);
    let m_9 = map_put(m_8, "self-test", None);
    let m_10 = map_put(m_9, "compiler", None);
    let m_11 = map_put(m_10, "jobs", 8);
    let m_12 = map_put(m_11, "verbose", None);
    let m_13 = map_put(m_12, "help", None);
    m_13
}

/// Parse a strictly positive decimal integer string for --jobs, returning nil on non-digits.
pub fn xav_parse_pos_int_loop(s: String, i: i64, n: i64, acc: i64) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xav_parse_pos_int_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        } else {
            None
        }
    }
}

/// Parse CLI flags and option values into the configuration map, rejecting unknown or incomplete flags.
pub fn xav_parse_args_loop(args: XaiStrList, cfg: XaiCfgMap) -> (bool, Val) {
    if args.is_none() {
        cons(true, cfg)
    } else {
        let a = head(args);
        let rem = tail(args);
        if ((a == "--help") || (a == "-h")) {
            xav_parse_args_loop(rem, map_put(cfg, "help", true))
        } else if ((a == "--verbose") || (a == "-v")) {
            xav_parse_args_loop(rem, map_put(cfg, "verbose", true))
        } else if (a == "--o1") {
            xav_parse_args_loop(rem, map_put(cfg, "o1-only", true))
        } else if (a == "--o2") {
            xav_parse_args_loop(rem, map_put(cfg, "o2-only", true))
        } else if (a == "--air") {
            xav_parse_args_loop(rem, map_put(cfg, "air", true))
        } else if (a == "--check-encoder") {
            xav_parse_args_loop(rem, map_put(cfg, "check-encoder", true))
        } else if (a == "--self-test") {
            xav_parse_args_loop(rem, map_put(cfg, "self-test", true))
        } else if (a == "--jobs") {
            if rem.is_none() {
                cons(None, "missing value for --jobs")
            } else {
                let sv = head(rem);
                let jv = (if (sv.len() == 0) { None } else { xav_parse_pos_int_loop(sv, 0, sv.len(), 0) });
                if (jv.is_none() || (jv < 1) || (jv > 16)) {
                    cons(None, concat("invalid --jobs value (expected 1..16): ", sv))
                } else {
                    xav_parse_args_loop(tail(rem), map_put(cfg, "jobs", jv))
                }
            }
        } else if (a == "--file") {
            if rem.is_none() {
                cons(None, "missing value for --file")
            } else {
                xav_parse_args_loop(tail(rem), map_put(cfg, "file", head(rem)))
            }
        } else if (a == "--ir-file") {
            if rem.is_none() {
                cons(None, "missing value for --ir-file")
            } else {
                xav_parse_args_loop(tail(rem), map_put(cfg, "ir-file", head(rem)))
            }
        } else if (a == "--air-file") {
            if rem.is_none() {
                cons(None, "missing value for --air-file")
            } else {
                xav_parse_args_loop(tail(rem), map_put(cfg, "air-file", head(rem)))
            }
        } else if (a == "--compiler") {
            if rem.is_none() {
                cons(None, "missing value for --compiler")
            } else {
                xav_parse_args_loop(tail(rem), map_put(cfg, "compiler", head(rem)))
            }
        } else {
            cons(None, concat("unknown argument: ", a))
        }
    }
}

/// Clean up the scratch directory, print timed PASS/FAIL summary, and return exit code 0 or 1.
// !caps: (!io !fs-ro !exec)
pub fn xav_finish(td: Val, t0: Val, ok_p: bool, msg: String) -> i64 {
    let _rm = xav_rm_rf(td);
    let ms = xav_ms_since(t0);
    if al_truthy(ok_p) {
        print(concat("IR-VERIFY PASS (", ms.to_string(), " ms): ", msg));
        0
    } else {
        xav_write_stderr(concat("IR-VERIFY FAIL (", ms.to_string(), " ms): ", msg, "\n"));
        1
    }
}

/// Verify a single .aln source file under -O1, -O2, or both according to CLI flags.
// !caps: (!io !fs-ro !exec !try)
pub fn xav_run_file_mode(cfg: XaiCfgMap, td: String, t0: Val) -> i64 {
    let comp = cfg.get("compiler");
    let lp = cfg.get("file");
    let air_p = cfg.get("air");
    let o1_only = cfg.get("o1-only");
    let o2_only = cfg.get("o2-only");
    let do_o1 = (if (!al_truthy(o2_only)) { true } else { o1_only });
    let do_o2 = (if (!al_truthy(o1_only)) { true } else { o2_only });
    if (!al_truthy(xav_file_exists_p(lp))) {
        xav_finish(td, t0, None, concat("source file not found: ", lp))
    } else if al_truthy(air_p) {
        let rt_tbls = xav_make_rt_tables();
        let (ok1, m1, af1, mf1, mi1) = xav_verify_lisp_air_rt(comp, lp, td, "file_air", None, rt_tbls);
        if ok1.is_none() {
            xav_finish(td, t0, None, concat(lp, " (--backend air): ", m1))
        } else {
            let (ok2, m2, af2, mf2, mi2) = xav_verify_lisp_air_rt(comp, lp, td, "file_m4b", true, rt_tbls);
            if ok2.is_none() {
                xav_finish(td, t0, None, concat(lp, " (--backend air-m4b): ", m2))
            } else if al_truthy(o2_only) {
                let (ok3, m3, af3, mf3, mi3) = xav_verify_lisp_air_o2_rt(comp, lp, td, "file_air_o2", rt_tbls);
                if ok3.is_none() {
                    xav_finish(td, t0, None, concat(lp, " (--backend air -O2): ", m3))
                } else {
                    xav_finish(td, t0, true, concat("air-file=", lp, " air(air_fns=", af1.to_string(), ",mir_fns=", mf1.to_string(), ",mir_insts=", mi1.to_string(), ")", " air-m4b(air_fns=", af2.to_string(), ",mir_fns=", mf2.to_string(), ",mir_insts=", mi2.to_string(), ")", " air-o2(air_fns=", af3.to_string(), ",mir_fns=", mf3.to_string(), ",mir_insts=", mi3.to_string(), ")"))
                }
            } else {
                xav_finish(td, t0, true, concat("air-file=", lp, " air(air_fns=", af1.to_string(), ",mir_fns=", mf1.to_string(), ",mir_insts=", mi1.to_string(), ")", " air-m4b(air_fns=", af2.to_string(), ",mir_fns=", mf2.to_string(), ",mir_insts=", mi2.to_string(), ")"))
            }
        }
    } else {
        let (ok1, msg1, nf1, ni1) = if al_truthy(do_o1) {
    xav_verify_lisp_opt(comp, lp, td, "file_o1", None)
} else {
    (true, "OK", 0, 0)
};
        if ok1.is_none() {
            xav_finish(td, t0, None, concat(lp, " (-O1): ", msg1))
        } else {
            let (ok2, msg2, nf2, ni2) = if al_truthy(do_o2) {
    xav_verify_lisp_opt(comp, lp, td, "file_o2", true)
} else {
    (true, "OK", 0, 0)
};
            if ok2.is_none() {
                xav_finish(td, t0, None, concat(lp, " (-O2): ", msg2))
            } else {
                xav_finish(td, t0, true, concat("file=", lp, if al_truthy(do_o1) {
                    concat(" -O1(fns=", nf1.to_string(), ",insts=", ni1.to_string(), ")")
                } else {
                    ""
                }, if al_truthy(do_o2) {
                    concat(" -O2(fns=", nf2.to_string(), ",insts=", ni2.to_string(), ")")
                } else {
                    ""
                }))
            }
        }
    }
}

/// Exported CLI entrypoint dispatching --ir-file, --file, --check-encoder, and --self-test modes.
// !caps: (!io !fs !exec !actors !try)
pub fn xa_cli_main() -> Val {
    let t0 = sys_time_ns();
    let pres = xav_parse_args_loop(tail(sys_argv()), xav_default_cfg());
    if head(pres).is_none() {
        xav_err(tail(pres))
    } else {
        let cfg = xav_fill_defaults(tail(pres));
        if al_truthy(cfg.get("help")) {
            xav_print_help()
        } else if (!cfg.get("ir-file").is_none()) {
            let irp = cfg.get("ir-file");
            let (ok, msg, nf, ni) = xav_verify_ir_file(irp);
            if al_truthy(ok) {
                xav_finish(None, t0, true, concat("ir-file=", irp, " fns=", nf.to_string(), " insts=", ni.to_string()))
            } else {
                xav_finish(None, t0, None, concat(irp, ": ", msg))
            }
        } else if (!cfg.get("air-file").is_none()) {
            let ap = cfg.get("air-file");
            let (ok, msg, af, mf, mi) = xav_verify_air_file(ap);
            if al_truthy(ok) {
                xav_finish(None, t0, true, concat("air-file=", ap, " air_fns=", af.to_string(), " mir_fns=", mf.to_string(), " mir_insts=", mi.to_string()))
            } else {
                xav_finish(None, t0, None, concat(ap, ": ", msg))
            }
        } else if (al_truthy(cfg.get("self-test")) ||
            al_truthy(cfg.get("check-encoder")) ||
            al_truthy(cfg.get("air")) ||
            (!cfg.get("file").is_none())) {
            let comp = cfg.get("compiler");
            if (!al_truthy(xav_file_exists_p(comp))) {
                xav_err(concat("compiler not found: ", comp))
            } else {
                let td_res = xav_mktemp_dir();
                if head(td_res).is_none() {
                    xav_err(tail(td_res))
                } else {
                    let td = tail(td_res);
                    if al_truthy(cfg.get("self-test")) {
                        let (ok, msg) = xav_run_self_test(comp, td, cfg.get("verbose"), cfg.get("jobs"));
                        xav_finish(td, t0, ok, msg)
                    } else if al_truthy(cfg.get("check-encoder")) {
                        let (ok, msg) = xav_run_check_encoder(comp, td);
                        xav_finish(td, t0, ok, msg)
                    } else if (al_truthy(cfg.get("air")) && cfg.get("file").is_none()) {
                        let (ok, msg) = xav_run_air_suite_jobs(comp, td, cfg.get("verbose"), cfg.get("jobs"));
                        xav_finish(td, t0, ok, msg)
                    } else {
                        xav_run_file_mode(cfg, td, t0)
                    }
                }
            }
        } else {
            xav_print_help();
            1
        }
    }
}

