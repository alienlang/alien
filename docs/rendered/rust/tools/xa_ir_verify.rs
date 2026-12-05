// [Alien pure view (rust) | 400 fns, 0 structs | 51 effectful]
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

/// True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
/// forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
pub fn xav_mv_user_call_p(lbl: Val) -> bool {
    (
        lbl.is_none() ||
        (
            (lbl == "rt_call_clo") ||
            (
                (lbl == "rt_b_apply") ||
                ((lbl == "rt_b_funcall") || (!(al_truthy(xav_str_starts_with_p(lbl, "rt_")))))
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
    if al_truthy(xav_mv_user_call_p(lbl)) {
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

/// Resolve a memory-access base register to its entry_rsp-relative offset (`i64`), `'raw` (unframed rbp or
/// unknown stack offset), or `nil` when the register is not known to be rbp/rsp-derived (R2-03).
pub fn xav_fp_base_ea(base: i64, rsp: i64, framed: bool, fpm: XaiFpMap) -> Val {
    if (base == 4) {
        rsp
    } else if (base == 5) {
        if al_truthy(framed) {
            -8
        } else {
            sym("raw")
        }
    } else if fpm.contains_key(base) {
        fpm.get(base)
    } else {
        None
    }
}

/// Delete every register whose bit is set in `mask` from `fpm` (skipping the scan when `fpm` is empty).
pub fn xav_fpm_del_mask_loop(fpm: XaiFpMap, mask: i64, r: i64) -> XaiFpMap {
    if ((r >= 16) || (fpm.len() == 0)) {
        fpm
    } else if ((!((mask & xav_bit(r)) == 0)) && fpm.contains_key(r)) {
        xav_fpm_del_mask_loop(map_del(fpm, r), mask, al_wrap((r + 1)))
    } else {
        xav_fpm_del_mask_loop(fpm, mask, al_wrap((r + 1)))
    }
}

/// Clear every GPR in bitmask `mask` from the rbp/rsp-derived pointer map `fpm`.
pub fn xav_fpm_del_mask(fpm: XaiFpMap, mask: i64) -> XaiFpMap {
    if ((mask == 0) || (fpm.len() == 0)) {
        fpm
    } else {
        xav_fpm_del_mask_loop(fpm, mask, 0)
    }
}

/// Add a bounded integer displacement `imm` to a tracked stack-pointer offset `base-ea`, yielding `'raw` on overflow or unknown base.
pub fn xav_fpm_add_off(base_ea: Val, imm: Val) -> Val {
    if (numberp(base_ea) &&
        numberp(imm) &&
        (base_ea >= -1000000000) &&
        (base_ea <= 1000000000) &&
        (imm >= -1000000000) &&
        (imm <= 1000000000)) {
        al_wrap((base_ea + imm))
    } else {
        sym("raw")
    }
}

/// Advance the rbp/rsp-derived pointer-copy map across one non-call instruction: tracks `mov`, `lea`, `add`/`sub`,
/// bitwise ops on stack copies, `cmovcc`, and `lea-sib`, clearing any other written register from `fpm`.
pub fn xav_step_fpm(ins: Vec<Val>, rsp: i64, framed: bool, fpm: XaiFpMap, wmask: i64) -> XaiFpMap {
    let op = head(ins);
    match op {
        1 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if ((d == 4) || (d == 5)) {
                xav_fpm_del_mask(fpm, wmask)
            } else {
                let src = xav_fp_base_ea(s, rsp, framed, fpm);
                if (!src.is_none()) {
                    map_put(fpm, d, src)
                } else if fpm.contains_key(d) {
                    map_del(fpm, d)
                } else {
                    fpm
                }
            }
        }
        14 => {
            let d = nth(1, ins);
            let base = nth(2, ins);
            let disp = nth(3, ins);
            if ((d == 4) || (d == 5)) {
                xav_fpm_del_mask(fpm, wmask)
            } else {
                let be = xav_fp_base_ea(base, rsp, framed, fpm);
                if (!be.is_none()) {
                    map_put(fpm, d, xav_fpm_add_off(be, disp))
                } else if fpm.contains_key(d) {
                    map_del(fpm, d)
                } else {
                    fpm
                }
            }
        }
        11 => {
            let d = nth(1, ins);
            let imm = nth(2, ins);
            if ((!(d == 4)) && (!(d == 5)) && fpm.contains_key(d)) {
                map_put(fpm, d, xav_fpm_add_off(fpm.get(d), imm))
            } else {
                xav_fpm_del_mask(fpm, wmask)
            }
        }
        12 => {
            let d = nth(1, ins);
            let imm = nth(2, ins);
            if ((!(d == 4)) && (!(d == 5)) && fpm.contains_key(d)) {
                let neg = if (numberp(imm) && (imm >= -1000000000) && (imm <= 1000000000)) {
                    al_wrap((0 - imm))
                } else {
                    sym("raw")
                };
                map_put(fpm, d, xav_fpm_add_off(fpm.get(d), neg))
            } else {
                xav_fpm_del_mask(fpm, wmask)
            }
        }
        23 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if ((d == 4) || (d == 5)) {
                xav_fpm_del_mask(fpm, wmask)
            } else if (fpm.contains_key(d) || (!(xav_fp_base_ea(s, rsp, framed, fpm)).is_none())) {
                map_put(fpm, d, sym("raw"))
            } else {
                fpm
            }
        }
        24 | 27 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if ((d == 4) || (d == 5)) {
                xav_fpm_del_mask(fpm, wmask)
            } else if (d == s) {
                if fpm.contains_key(d) {
                    map_del(fpm, d)
                } else {
                    fpm
                }
            } else if fpm.contains_key(d) {
                map_put(fpm, d, sym("raw"))
            } else {
                fpm
            }
        }
        25 | 26 | 31 | 32 | 33 => {
            let d = nth(1, ins);
            if ((!(d == 4)) && (!(d == 5)) && fpm.contains_key(d)) {
                map_put(fpm, d, sym("raw"))
            } else {
                xav_fpm_del_mask(fpm, wmask)
            }
        }
        76 => {
            let d = nth(2, ins);
            let s = nth(3, ins);
            if ((d == 4) || (d == 5)) {
                xav_fpm_del_mask(fpm, wmask)
            } else {
                let da = (if fpm.contains_key(d) { fpm.get(d) } else { None });
                let sa = xav_fp_base_ea(s, rsp, framed, fpm);
                if (da.is_none() && sa.is_none()) {
                    fpm
                } else if (da == sa) {
                    map_put(fpm, d, da)
                } else {
                    map_put(fpm, d, sym("raw"))
                }
            }
        }
        148 => {
            let d = nth(1, ins);
            if ((d == 4) || (d == 5)) {
                xav_fpm_del_mask(fpm, wmask)
            } else if ((!(xav_fp_base_ea(nth(2, ins), rsp, framed, fpm)).is_none()) ||
                (!(xav_fp_base_ea(nth(3, ins), rsp, framed, fpm)).is_none())) {
                map_put(fpm, d, sym("raw"))
            } else {
                xav_fpm_del_mask(fpm, wmask)
            }
        }
        _ => {
            xav_fpm_del_mask(fpm, wmask)
        }
    }
}

/// Join two rbp/rsp-derived pointer maps at a CFG merge: identical offsets survive, any disagreement widens to `'raw`.
pub fn xav_fpm_merge_keys(ks: XaiIntList, a: XaiFpMap, b: XaiFpMap, acc: XaiFpMap) -> XaiFpMap {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let in_a = a.contains_key(k);
        let in_b = b.contains_key(k);
        let v = if (al_truthy(in_a) && al_truthy(in_b) && (a.get(k) == b.get(k))) {
            a.get(k)
        } else {
            sym("raw")
        };
        xav_fpm_merge_keys(tail(ks), a, b, map_put(acc, k, v))
    }
}

/// Merge two `fp-map` instances monotonically across a CFG join (lattice height 2 per register: absent < offset < `'raw`).
pub fn xav_fpm_merge(a: XaiFpMap, b: XaiFpMap) -> XaiFpMap {
    if ((a.len() == 0) && (b.len() == 0)) {
        a
    } else {
        xav_fpm_merge_keys(map_keys(b), a, b, xav_fpm_merge_keys(map_keys(a), a, b, HashMap::new()))
    }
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
        82 | 83 | 85 | 86 | 87 | 88 | 89 | 99 | 100 | 101 | 102 | 118 | 119 | 153 | 154 | 156 | 157 | 159 | 160 | 179 => {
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
        177 => {
            (0, xav_bit(nth(1, ins)), 0, 0)
        }
        178 => {
            (xav_bit(nth(1, ins)), 0, 0, 0)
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

/// Clip a stack store span [lo, hi) below the frame header (-32) and apply coverage-aware raw tainting at any depth: a
/// raw store far below the GC window still taints its slot, so a later 8-byte reload of it is raw, never "any".
pub fn xav_taint_store_range(lo: i64, hi: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    let ahi = (if (hi < -32) { hi } else { -32 });
    if (lo >= ahi) {
        rslots
    } else {
        xav_taint_store_loop(xav_align_down_8(lo), xav_align_down_8(al_wrap((ahi - 1))), lo, hi, rslots)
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

/// Value kind of an 8-byte load from the frame slot at rbp offset ROFF (tracked when 8-aligned and <= TOP): 'nfx is a
/// tagged pointer (1) and a raw tag is raw (2). An 'uninit GC slot of the counted window (GC-P: never written, or not
/// scanned by the last GC) holds garbage, never a root, so it is raw (2); an 'uninit spill slot outside the window keeps
/// "any" (3), as the allocator spills only non-pointer values there (a fixnum may live across a GC call unscanned).
/// Other tracked slots are "any" (3) unless GC-P marks a scanned root (1). Above TOP, the frame header words (GC count
/// word [rbp-8], saved rbp [rbp+0], return address [rbp+8]) are raw machine words (2) and only the caller's stack
/// arguments ([rbp+16] and up) are "any" (3). A misaligned load splices the bytes of two slots: raw (2).
pub fn xav_frame_load_kind(roff: i64, top: i64, rslots: XaiRslotsMap, gc_p: bool) -> i64 {
    if (!((roff & 7) == 0)) {
        2
    } else if (roff > top) {
        if ((roff >= -8) && (roff < 16)) {
            2
        } else {
            3
        }
    } else {
        let rtag = rslots.get(roff);
        if (al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx"))) {
            1
        } else if al_eq(rtag, sym("uninit")) {
            if al_truthy(gc_p) {
                2
            } else {
                3
            }
        } else if (!rtag.is_none()) {
            2
        } else if al_truthy(gc_p) {
            1
        } else {
            3
        }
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
pub fn xav_update_vkind(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_nfx: i64, rsp: i64, framed: bool, nslots: i64, vk: i64, rslots: XaiRslotsMap, r10_alloc: bool, nfx: i64, code_lbls: XaiStrSet, fpm: XaiFpMap) -> Val {
    let op = head(ins);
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
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if al_eq(be, sym("raw")) {
                (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
            } else if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                (xav_vk_set(vk, dst, xav_frame_load_kind(roff, -40, rslots, xav_is_gc_slot_p(framed, nslots, roff))), rslots, xav_nfx_put(nfx, dst, (((roff & 7) == 0) && al_eq(rslots.get(roff), sym("nfx")))))
            } else if numberp(be) {
                (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
            } else {
                (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
            }
        }
        3 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let src = nth(3, ins);
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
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
                    (vk, xav_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        142 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let imm = nth(3, ins);
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                if (((roff & 7) == 0) && (roff <= -40)) {
                    (vk, (if (imm == 7) { map_put(rslots, roff, sym("nfx")) } else { (if ((imm & 7) == 0) { (if rslots.contains_key(roff) { map_del(rslots, roff) } else { rslots }) } else { map_put(rslots, roff, true) }) }), nfx)
                } else {
                    (vk, xav_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        39 | 136 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let width = (if (op == 136) { 4 } else { 1 });
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                (vk, xav_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        72 | 73 | 74 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let d = (if (op == 74) { 0 } else { nth(3, ins) });
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            let fp = (if al_truthy(framed) { numberp(be) } else { None });
            let roff = (if al_truthy(fp) { al_wrap((al_wrap((be + off)) + 8)) } else { 0 });
            let dk = (if al_eq(be, sym("raw")) { 2 } else { (if al_truthy(fp) { xav_frame_load_kind(roff, -40, rslots, xav_is_gc_slot_p(framed, nslots, roff)) } else { (if numberp(be) { 2 } else { 3 }) }) });
            let dnfx = (if al_truthy(fp) { (((roff & 7) == 0) && al_eq(rslots.get(roff), sym("nfx"))) } else { None });
            let nrslots = (if al_truthy(fp) { xav_taint_store_range(roff, al_wrap((roff + 8)), rslots) } else { rslots });
            (xav_vk_set(vk, d, dk), nrslots, xav_nfx_put(nfx, d, dnfx))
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
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                (vk, xav_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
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
            (xav_vk_set(vk, d, (if al_truthy(is_fx_mul) { 1 } else { (if al_truthy(xav_imm_mov_p(prev_ins, s, d)) { xav_imul_imm_kind(nth(2, prev_ins)) } else { (if al_truthy(xav_imm_mov_p(prev_ins, d, s)) { xav_imul_imm_kind(nth(2, prev_ins)) } else { (if ((dk == 2) || (sk == 2) || al_truthy(xav_nfx_p(nfx, d)) || al_truthy(xav_nfx_p(nfx, s))) { 2 } else { (if ((dk == 1) && (sk == 1)) { 1 } else { 3 }) }) }) }) })), rslots, xav_nfx_clr(nfx, d))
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
            let be = xav_fp_base_ea(nth(2, ins), rsp, framed, fpm);
            (xav_vk_set(vk, d, (if (!be.is_none()) { 2 } else { 3 })), rslots, xav_nfx_clr(nfx, d))
        }
        19 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, (if ((d == 5) || (!al_truthy(framed))) { 2 } else { 3 })), rslots, xav_nfx_clr(nfx, d))
        }
        70 => {
            let dst = nth(1, ins);
            let off = nth(2, ins);
            (xav_vk_set(vk, dst, (if (!al_truthy(xav_tc_value_off_p(off))) { 2 } else { (if ((off >= 232) && (off <= 256)) { 1 } else { 3 }) })), rslots, xav_nfx_clr(nfx, dst))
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
            (xav_vk_set(xav_vk_set(vk, 0, 2), 2, 2), rslots, xav_nfx_clr(xav_nfx_clr(nfx, 0), 2))
        }
        103 => {
            (xav_vk_set(xav_vk_set(xav_vk_set(xav_vk_set(vk, 0, 2), 1, 2), 2, 2), 3, 2), rslots, (nfx & 65520))
        }
        _ => {
            (vk, rslots, nfx)
        }
    }
}

/// True when the previous instruction loaded the integer constant multiplier into register r (`mov r, imm`) and the
/// other imul operand is a different register, so `imul` multiplies by a known immediate like imul-rri (77).
pub fn xav_imm_mov_p(prev_ins: Val, r: i64, other: i64) -> bool {
    (
        (!prev_ins.is_none()) &&
        (
            (head(prev_ins) == 4) &&
            ((nth(1, prev_ins) == r) && ((!(r == other)) && numberp(nth(2, prev_ins))))
        )
    )
}

/// Value kind of an integer-constant product (`mov r, imm; imul`): imm % 8 == 0 always produces low 3 bits == 0
/// (valid tagged fixnum; `mod` handles 64-bit BigInts without crashing). An odd immediate can forge tags on any
/// non-fixnum operand (including tagged heap pointers and 'any' values), so it stays raw (2) unless AIR MIR's
/// `aux.fx` already proved the other operand is a fixnum.
pub fn xav_imul_imm_kind(imm: Val) -> i64 {
    if (al_mod(imm, 8) == 0) {
        1
    } else {
        2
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
        0 | 3 | 5 | 6 | 7 | 8 | 10 | 13 | 17 | 21 | 22 | 28 | 39 | 41 | 43 | 45 | 46 | 47 | 48 | 49 | 50 | 51 | 60 | 71 | 75 | 79 | 81 | 82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 94 | 95 | 96 | 97 | 98 | 99 | 100 | 101 | 102 | 105 | 106 | 107 | 108 | 109 | 110 | 111 | 112 | 113 | 114 | 115 | 116 | 117 | 118 | 119 | 121 | 122 | 123 | 124 | 125 | 126 | 127 | 128 | 129 | 130 | 131 | 133 | 134 | 136 | 142 | 144 | 150 | 151 | 152 | 153 | 154 | 155 | 156 | 157 | 158 | 159 | 160 | 161 | 162 | 164 | 165 | 166 | 167 | 168 | 169 | 170 | 171 | 172 | 173 | 174 | 175 | 176 | 178 | 179 => {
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

/// Copy-equivalence partitions: a list of 16 class representatives (the lowest-numbered GPR holding the same 64-bit
/// value), so `(0 1 ... 15)` means no two registers are known equal.
pub fn xav_eq_identity() -> Vec<Val> {
    vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
}

/// Seed vid map for a partition (each register mapped to its representative, singletons left implicit); nil is identity.
pub fn xav_eq_to_vids(eq0: Val, r: i64, m: XaiIntIntMap) -> XaiIntIntMap {
    if (!pairp(eq0)) {
        m
    } else if (head(eq0) == r) {
        xav_eq_to_vids(tail(eq0), al_wrap((r + 1)), m)
    } else {
        xav_eq_to_vids(tail(eq0), al_wrap((r + 1)), map_put(m, r, head(eq0)))
    }
}

/// Canonical partition of a simulated vid map: each register maps to the lowest register sharing its vid (`first`
/// remembers the first register seen per vid), in one pass.
pub fn xav_eq_canon(vids: XaiIntIntMap, r: i64, first: XaiIntIntMap, acc: Vec<Val>) -> Vec<Val> {
    if (r >= 16) {
        reverse(acc)
    } else {
        let id = al_map_get_or(vids, r, r);
        let f = first.get(id);
        if f.is_none() {
            xav_eq_canon(vids, al_wrap((r + 1)), map_put(first, id, r), cons(r, acc))
        } else {
            xav_eq_canon(vids, al_wrap((r + 1)), first, cons(f, acc))
        }
    }
}

/// One-pass meet of two partitions keyed by the representative pair `16 * a + b`: registers stay equal only when equal
/// in both.
pub fn xav_eq_meet_loop(a: Vec<Val>, b: Vec<Val>, r: i64, first: XaiIntIntMap, acc: Vec<Val>) -> Vec<Val> {
    if (a.is_none() || b.is_none()) {
        reverse(acc)
    } else {
        let k = al_wrap((al_wrap((head(a) * 16)) + head(b)));
        let f = first.get(k);
        if f.is_none() {
            xav_eq_meet_loop(tail(a), tail(b), al_wrap((r + 1)), map_put(first, k, r), cons(r, acc))
        } else {
            xav_eq_meet_loop(tail(a), tail(b), al_wrap((r + 1)), first, cons(f, acc))
        }
    }
}

/// Meet (intersection) of two copy partitions at a CFG join.
pub fn xav_eq_meet(a: Vec<Val>, b: Vec<Val>) -> Vec<Val> {
    if (a == b) {
        a
    } else {
        xav_eq_meet_loop(a, b, 0, HashMap::new(), None)
    }
}

/// Fixnum-test implications: an alist of `(f . w)` sorted by `f`, each meaning register `f` nonzero proves register `w`
/// a fixnum (the flag a `(1 t w) (31 t 7) (140 "e" f) (141 f)` test leaves for a later `test f, f` branch).
pub fn xav_impl_kill(impl_: Vec<Val>, wm: i64, acc: Vec<Val>) -> Vec<Val> {
    if impl_.is_none() {
        reverse(acc)
    } else if ((!((wm & xav_bit(head(head(impl_)))) == 0)) || (!((wm & xav_bit(tail(head(impl_)))) == 0))) {
        xav_impl_kill(tail(impl_), wm, acc)
    } else {
        xav_impl_kill(tail(impl_), wm, cons(head(impl_), acc))
    }
}

/// Insert implication `(f . w)` into a sorted alist that holds no entry for `f`.
pub fn xav_impl_add(impl_: Vec<Val>, f: i64, w: i64, acc: Vec<Val>) -> Vec<Val> {
    if (impl_.is_none() || (head(head(impl_)) > f)) {
        xav_append_fast(reverse(acc), cons(cons(f, w), impl_))
    } else {
        xav_impl_add(tail(impl_), f, w, cons(head(impl_), acc))
    }
}

/// Witness register an implication alist records for flag `f`, or -1.
pub fn xav_impl_get(impl_: Vec<Val>, f: i64) -> i64 {
    if impl_.is_none() {
        -1
    } else if (head(head(impl_)) == f) {
        tail(head(impl_))
    } else {
        xav_impl_get(tail(impl_), f)
    }
}

/// Meet of sorted implication alists at a CFG join: keep the entries both paths carry.
pub fn xav_impl_meet(a: Vec<Val>, b: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if (a.is_none() || b.is_none()) {
        reverse(acc)
    } else if (head(head(a)) < head(head(b))) {
        xav_impl_meet(tail(a), b, acc)
    } else if (head(head(a)) > head(head(b))) {
        xav_impl_meet(a, tail(b), acc)
    } else if (tail(head(a)) == tail(head(b))) {
        xav_impl_meet(tail(a), tail(b), cons(head(a), acc))
    } else {
        xav_impl_meet(tail(a), tail(b), acc)
    }
}

/// Witness `w` when the `(141 f)` at `idx` completes `(1 t w) (31 t 7) (140 "e" f) (141 f)` inside the block range that
/// starts at `lo` (so f = 1 exactly when `w & 7 == 0`), else -1. `w` must survive the test (w != t, w != f).
pub fn xav_impl_idiom_w(imap: XaiInstVec, lo: i64, idx: i64, f: i64) -> i64 {
    if (al_wrap((idx - 3)) < lo) {
        -1
    } else {
        let i1 = al_at(imap, al_wrap((idx - 1)));
        let i2 = al_at(imap, al_wrap((idx - 2)));
        let i3 = al_at(imap, al_wrap((idx - 3)));
        if ((head(i1) == 140) &&
            (nth(1, i1) == "e") &&
            (nth(2, i1) == f) &&
            (head(i2) == 31) &&
            (nth(2, i2) == 7) &&
            (head(i3) == 1) &&
            (nth(1, i3) == nth(1, i2)) &&
            numberp(nth(2, i3)) &&
            (!(nth(2, i3) == nth(1, i2))) &&
            (!(nth(2, i3) == f))) {
            nth(2, i3)
        } else {
            -1
        }
    }
}

/// Forward-simulate copy vids and implications together over `[idx, limit)` of the block range starting at `lo`
/// (copies as in xav-vid-sim-loop; every write, by the fail-closed xav-gpr-write-superset, kills the implications it
/// touches before a completed fixnum test adds one), returning `(values vids impl)`.
pub fn xav_eqi_sim_loop(imap: XaiInstVec, lo: i64, idx: i64, limit: i64, vids: XaiIntIntMap, nid: i64, impl_: Vec<Val>) -> Val {
    if (idx >= limit) {
        (vids, impl_)
    } else {
        let ins = al_at(imap, idx);
        let op = head(ins);
        if (op == 1) {
            let d = nth(1, ins);
            let s = nth(2, ins);
            xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, map_put(vids, d, al_map_get_or(vids, s, s)), nid, (if impl_.is_none() { impl_ } else { xav_impl_kill(impl_, xav_bit(d), None) }))
        } else {
            let wm = xav_gpr_write_superset(ins);
            if (wm == 0) {
                xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, vids, nid, impl_)
            } else if (wm == 65535) {
                xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, HashMap::new(), 16, None)
            } else {
                let (v2, nid2) = xav_vid_kill_mask(vids, wm, 0, nid);
                let k = (if impl_.is_none() { impl_ } else { xav_impl_kill(impl_, wm, None) });
                let w = if ((op == 141) && numberp(nth(1, ins))) {
                    xav_impl_idiom_w(imap, lo, idx, nth(1, ins))
                } else {
                    -1
                };
                xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, v2, nid2, (if (w < 0) { k } else { xav_impl_add(k, nth(1, ins), w, None) }))
            }
        }
    }
}

/// Entry facts of the must pre-pass: the identity copy partition paired with no implications.
pub fn xav_eqi_identity() -> Vec<Val> {
    cons(xav_eq_identity(), None)
}

/// Meet of pre-pass facts `(partition . implications)` at a CFG join.
pub fn xav_eqi_meet(a: Vec<Val>, b: Vec<Val>) -> Vec<Val> {
    if (a == b) {
        a
    } else {
        cons(xav_eq_meet(head(a), head(b)), xav_impl_meet(tail(a), tail(b), None))
    }
}

/// Exit facts of block `[s, e)` entered with pre-pass facts `st`.
pub fn xav_eqi_transfer(imap: XaiInstVec, s: i64, e: i64, st: Vec<Val>) -> Vec<Val> {
    let (vids, impl_) = xav_eqi_sim_loop(imap, s, s, e, xav_eq_to_vids(head(st), 0, HashMap::new()), 16, tail(st));
    cons(
        if (vids.len() == 0) {
            xav_eq_identity()
        } else {
            xav_eq_canon(vids, 0, HashMap::new(), None)
        },
        impl_
    )
}

/// Edge on which the flag tested by a block-ending `(28 f f) (5|6 cc tgt)` is nonzero ("e": the fall-through, "ne": a
/// local target), as `(values blk mask)` with the bit of the witness that the implications reaching the test prove a
/// fixnum there; `(values -1 0)` when the block has no such test or no implication covers `f`.
pub fn xav_impl_guard_edge(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64, impl0: Val) -> Val {
    let i0 = al_wrap((e - 1));
    if ((!pairp(impl0)) || (al_wrap((i0 - 1)) < s)) {
        (-1, 0)
    } else {
        let ins0 = al_at(imap, i0);
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        if (!(((head(ins0) == 5) || (head(ins0) == 6)) &&
            (head(ins1) == 28) &&
            numberp(nth(1, ins1)) &&
            (nth(1, ins1) == nth(2, ins1)))) {
            (-1, 0)
        } else {
            let f = nth(1, ins1);
            let cc = nth(1, ins0);
            let tgt = nth(2, ins0);
            let tk = xav_lbl_key(tgt);
            let blk = (if (cc == "e") { if (al_truthy(xav_trap_label_p(tgt)) || (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk)))) {
                fall_blk
            } else {
                -1
            } } else { (if (cc == "ne") { (if (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk))) { l2b.get(tk) } else { -1 }) } else { -1 }) });
            if (blk < 0) {
                (-1, 0)
            } else {
                let (_vids, impl_) = xav_eqi_sim_loop(imap, s, s, al_wrap((i0 - 1)), HashMap::new(), 16, impl0);
                let w = xav_impl_get(impl_, f);
                if (w < 0) {
                    (-1, 0)
                } else {
                    (blk, xav_bit(w))
                }
            }
        }
    }
}

/// Blocks entered through lea-rip-taken local labels (catch handlers and any other address-taken target): their
/// entry facts stay identity because such edges carry no register copies or tests the pre-pass can see.
pub fn xav_eq_addr_blks(imap: XaiInstVec, i: i64, n: i64, l2b: XaiStrIntMap, acc: XaiIntSet) -> XaiIntSet {
    if (i >= n) {
        acc
    } else {
        let ins = al_at(imap, i);
        xav_eq_addr_blks(imap, al_wrap((i + 1)), n, l2b, if ((head(ins) == 15) && l2b.contains_key(xav_lbl_key(nth(2, ins)))) {
            map_put(acc, l2b.get(xav_lbl_key(nth(2, ins))), true)
        } else {
            acc
        })
    }
}

/// True when the function holds a fixnum tag test (`(13 r 7)` or `(31 r 7)`), the only shapes whose guard edges read
/// the pre-pass facts; other functions skip the pre-pass.
pub fn xav_eq_has_fx_test_p(imap: XaiInstVec, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let ins = al_at(imap, i);
        if (((head(ins) == 13) || (head(ins) == 31)) && (nth(2, ins) == 7)) {
            true
        } else {
            xav_eq_has_fx_test_p(imap, al_wrap((i + 1)), n)
        }
    }
}

/// Propagate block exit facts `out` to successors, meeting at joins and pinning address-taken blocks to identity.
pub fn xav_eq_prop(succs: XaiIntList, out: Vec<Val>, addr: XaiIntSet, in_m: HashMap<Val, Val>, wl: XaiIntList) -> Val {
    if succs.is_none() {
        (in_m, wl)
    } else {
        let sb = head(succs);
        let old = in_m.get(sb);
        let new = (if addr.contains_key(sb) { xav_eqi_identity() } else { (if old.is_none() { out } else { xav_eqi_meet(old, out) }) });
        if (new == old) {
            xav_eq_prop(tail(succs), out, addr, in_m, wl)
        } else {
            xav_eq_prop(tail(succs), out, addr, map_put(in_m, sb, new), cons(sb, wl))
        }
    }
}

/// Worklist for the must pre-pass; on a step-budget overrun it returns an empty map (every block identity).
pub fn xav_eq_wl(wl: XaiIntList, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String, has_jtbl_meta: bool, jtbl_map: XaiJtblMap, addr: XaiIntSet, in_m: HashMap<Val, Val>, steps: i64) -> Val {
    if wl.is_none() {
        in_m
    } else if (steps <= 0) {
        HashMap::new()
    } else {
        let b = head(wl);
        let br = bmap.get(b);
        let out = xav_eqi_transfer(imap, nth(0, br), nth(1, br), in_m.get(b));
        let (succs, _is_jtbl, err, _disp) = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map);
        if (!err.is_none()) {
            xav_eq_wl(tail(wl), nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map, addr, in_m, al_wrap((steps - 1)))
        } else {
            let (in2, wl2) = xav_eq_prop(succs, out, addr, in_m, tail(wl));
            xav_eq_wl(wl2, nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map, addr, in2, al_wrap((steps - 1)))
        }
    }
}

/// Seed the pre-pass with identity facts at every block in `bs` (the address-taken roots).
pub fn xav_eq_seed_roots(bs: XaiIntList, in_m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if bs.is_none() {
        in_m
    } else {
        xav_eq_seed_roots(tail(bs), map_put(in_m, head(bs), xav_eqi_identity()))
    }
}

/// Must pre-pass for one MIR function: block -> `(partition . implications)`, the GPRs proven bit-identical and the
/// fixnum-test flags valid on every path into the block (meet = intersection). The entry and every address-taken block
/// (catch handlers, entered by unwinding rather than by a CFG edge) are roots with identity facts, so a handler's
/// successors meet the handler path too. Only fixnum-guard edges consume the result.
pub fn xav_amir_copy_eq(n: i64, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String, has_jtbl_meta: bool, jtbl_map: XaiJtblMap) -> HashMap<Val, Val> {
    if (!(al_truthy(xav_eq_has_fx_test_p(imap, 0, n)))) {
        HashMap::new()
    } else {
        let addr = xav_eq_addr_blks(imap, 0, n, l2b, HashMap::new());
        let roots = map_keys(addr);
        xav_eq_wl(cons(0, roots), nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map, addr, xav_eq_seed_roots(roots, map_put(HashMap::new(), 0, xav_eqi_identity())), al_wrap((1000 + al_wrap((64 * nb)))))
    }
}

/// rbp offset of the frame slot that a fixnum guard re-tests right after reloading it, `(2 tr 5 off) (13 tr 7) (5|6 ..)`
/// ending block `[s, e)`: on the guard's ZF=1 edge that slot holds the same proven fixnum as `tr` (applied only to a
/// slot holding a tagged value, so raw or uninitialized words stay raw). Nil otherwise.
pub fn xav_fx_guard_slot(imap: XaiInstVec, s: i64, e: i64) -> Val {
    let i0 = al_wrap((e - 1));
    if (al_wrap((i0 - 2)) < s) {
        None
    } else {
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        let ins2 = al_at(imap, al_wrap((i0 - 2)));
        if ((head(ins1) == 13) &&
            (nth(2, ins1) == 7) &&
            (head(ins2) == 2) &&
            (nth(1, ins2) == nth(1, ins1)) &&
            (!(nth(1, ins2) == 5)) &&
            (nth(2, ins2) == 5) &&
            numberp(nth(3, ins2)) &&
            ((nth(3, ins2) & 7) == 0) &&
            (nth(3, ins2) <= -16)) {
            nth(3, ins2)
        } else {
            None
        }
    }
}

/// Identify a fixnum tag-guard exit on basic block `[s, e)` proving `(reg & 7) == 0` along a single outgoing edge.
/// Handles `(5|6 "ne"|"e" tgt)` preceded by `[or tr r2] (13 tr 7)` or `[or tmp r2] (31 tmp 7) (28 tmp tmp | 10 tmp 0)`.
/// Returns `(values fx-blk fx-mask)` where `fx-blk` is the ZF=1 successor block ID (`-1` if none); `eq0` seeds the copy
/// simulation with the registers proven equal at block entry (xav-amir-copy-eq), so copies made in predecessors count.
pub fn xav_fx_guard_edge(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64, eq0: Val) -> Val {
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
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 2)), xav_eq_to_vids(eq0, 0, HashMap::new()), 16);
                    let v1 = al_map_get_or(vids, tr, tr);
                    let v2 = al_map_get_or(vids, r2, r2);
                    (fx_blk, xav_vid_match_mask_loop(vids, v1, v2, 0, 0))
                } else {
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 1)), xav_eq_to_vids(eq0, 0, HashMap::new()), 16);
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
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 3)), xav_eq_to_vids(eq0, 0, HashMap::new()), 16);
                    let v1 = al_map_get_or(vids, tmp, tmp);
                    let v2 = al_map_get_or(vids, r2, r2);
                    (fx_blk, xav_vid_match_mask_loop(vids, v1, v2, 0, 0))
                } else {
                    let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 2)), xav_eq_to_vids(eq0, 0, HashMap::new()), 16);
                    let v1 = al_map_get_or(vids, tmp, tmp);
                    (fx_blk, xav_vid_match_mask_loop(vids, v1, v1, 0, 0))
                }
            } else {
                (-1, 0)
            }
        }
    }
}

/// Identify a 64-bit fixnum-constant equality branch ending block `[s, e)`: `(28 r r)` (`testq r, r`, proving `r == 0`)
/// or `(10 r imm)` (`cmpq r, imm32` with `(imm & 7) == 0`, proving `r == sign_ext(imm32)`), followed by `(5|6 "e"|"ne" tgt)`.
/// On the ZF=1 successor edge (`z-blk`), `r` and every register proven equal to `r` (via `eq0` and intra-block copies)
/// hold a valid tagged fixnum, returning `(values z-blk mask)` (still subject to `xav-fx-vk-mask` R2-03 filtering).
pub fn xav_zero_guard_edge(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64, eq0: Val) -> Val {
    let i0 = al_wrap((e - 1));
    if (i0 < al_wrap((s + 1))) {
        (-1, 0)
    } else {
        let ins0 = al_at(imap, i0);
        let op0 = head(ins0);
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        let op1 = head(ins1);
        let r = (if ((op1 == 28) && numberp(nth(1, ins1)) && (nth(1, ins1) == nth(2, ins1))) { nth(1, ins1) } else { (if ((op1 == 10) &&
            numberp(nth(1, ins1)) &&
            numberp(nth(2, ins1)) &&
            (!(f64p(nth(2, ins1)))) &&
            al_truthy(xav_i32_ok_p(nth(2, ins1))) &&
            ((nth(2, ins1) & 7) == 0)) { nth(1, ins1) } else { -1 }) });
        if ((r < 0) || (r >= 16) || (!((op0 == 5) || (op0 == 6)))) {
            (-1, 0)
        } else {
            let cc = nth(1, ins0);
            let tgt = nth(2, ins0);
            let tk = xav_lbl_key(tgt);
            let z_blk = (if (cc == "ne") { if (al_truthy(xav_trap_label_p(tgt)) || (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk)))) {
                fall_blk
            } else {
                -1
            } } else { (if (cc == "e") { (if (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk))) { l2b.get(tk) } else { -1 }) } else { -1 }) });
            if (z_blk < 0) {
                (-1, 0)
            } else {
                let vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 1)), xav_eq_to_vids(eq0, 0, HashMap::new()), 16);
                let v1 = al_map_get_or(vids, r, r);
                (z_blk, xav_vid_match_mask_loop(vids, v1, v1, 0, 0))
            }
        }
    }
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

/// Exhaustive generator helpers (all 177 active opcodes in 0..179, tricky REX/ModRM/SIB/VEX edge cases!)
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
    let __th_18 = xav_gen_rr_ops(vec![152, 153, 154, 156, 158, 159, 160, 179], vec![cons(0, 1), cons(0, 7), cons(7, 8), cons(8, 12), cons(12, 15), cons(15, 0)], __th_17);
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
    let __th_29 = xav_gen_cross(176, vec![vec![0, 8, 15], vec![0, 7, 12], vec![0, 8, 15]], __th_28);
    let __th_30 = xav_gen_cross(177, vec![regs16], __th_29);
    xav_gen_cross(178, vec![regs16], __th_30)
}

/// Build exhaustive executable IR covering all 172 executable opcodes in 0..179 (excluding data pseudos 46..50 and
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

/// Build IR for xa-check-enc-sizes covering all 177 active opcodes in 0..179 (adds data pseudos 46..50).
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

/// Skip one horizontal whitespace run without constructing a list of individual bytes.
// local
fn xav_skip_hws(s: String, i: i64, n: i64) -> i64 {
    if ((i < n) &&
        al_truthy({
            let b = al_at(s, i);
            ((b == 32) || (b == 9))
        })) {
        xav_skip_hws(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Preserve existing single spaces and slice only at tabs or runs that actually need normalizing.
// local
fn xav_collapse_ws_loop(s: String, i: i64, n: i64, start: i64, acc: XaiStrList) -> String {
    if (i >= n) {
        if acc.is_none() {
            s
        } else {
            bytes_concat(reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    } else {
        let b = al_at(s, i);
        if ((b == 32) || (b == 9)) {
            let end = xav_skip_hws(s, al_wrap((i + 1)), n);
            if ((b == 32) && (end == al_wrap((i + 1)))) {
                xav_collapse_ws_loop(s, end, n, start, acc)
            } else {
                xav_collapse_ws_loop(s, end, n, end, cons(" ", cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
            }
        } else {
            xav_collapse_ws_loop(s, al_wrap((i + 1)), n, start, acc)
        }
    }
}

/// Trim and normalize horizontal whitespace without changing instruction boundaries or operands.
pub fn xav_collapse_ws(s: String) -> String {
    let t1 = xav_trim(s);
    xav_collapse_ws_loop(t1, 0, t1.len(), 0, None)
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

/// Write the Opus-3 R3 AIR MIR false-positive regression source into `td` and return its path: two case jump tables in
/// one loop whose edge-copy trampolines see different register state (one table also has an `xjtd_` default and the
/// outer join has no direct arm), and fixnum lengths scaled by non-multiple-of-8 immediates live across allocations.
/// Each was reported as an R1 violation before per-table .data jump-table targets, referenced-only `xjta_b_` aliases,
/// and immediate-multiplier imul kinds.
// !caps: !fs
pub fn xav_write_r3_reg(td: String) -> String {
    let lp = concat(td, "/reg_r3.aln");
    let _w = write_file(
        lp,
        concat("(def lp0 (i acc a b)\n", "  (if (<= i 0) acc\n", "    (lp0 (- i 1) (case acc ((2 7) i) (1 (len (list 0 (case b (2 b) (10 a) (5 a) (11 b) (8 a) (6 a) (else b)))))\n", "                   (10 i) (else 0)) a b)))\n", "(def g (y) (cons y y))\n", "(def scaled (x y) (let ((n (* (len x) 3))) (list n (g y))))\n", "(def scaled-neg (x y) (let ((n (* (len x) -7))) (vec n (g y) (g n))))\n", "(def main () (list (lp0 5 1 2 3) (lp0 7 1 6 8) (scaled \"abc\" 2) (scaled-neg (list 1 2) 3)))\n")
    );
    lp
}

/// Write the tail-call regression source into `td` and return its path: adjacent mutually recursive typed functions,
/// an AIR tail call that the x64 backend folds into a conditional tail jcc to another function's entry, and MV values
/// returned through rt_b_funcall inside with-arena (re-tagged only by the gs:[224]/gs:[216] cmovle clamp).
// !caps: !fs
pub fn xav_write_tailfall_reg(td: String) -> String {
    let lp = concat(td, "/reg_tailfall.aln");
    let _w = write_file(
        lp,
        concat("(def tf-even ((n i64)) -> i64 (if (fx= n 0) 1 (tf-odd (fx- n 1))))\n", "(def tf-odd ((n i64)) -> i64 (if (fx= n 0) 0 (tf-even (fx- n 1))))\n", "(def tf-ping ((n i64)) -> i64 (if (= n 0) 0 (tf-pong (- n 1))))\n", "(def tf-pong ((n i64)) -> i64 (tf-ping n))\n", "(def tf-arena (x) (with-arena (funcall (lambda (y) (values (list y) (list y y))) x)))\n", "(def main () (list (tf-even 10) (tf-odd 7) (tf-ping 5) (mv-let (a b) (tf-arena 3) (list a b))))\n")
    );
    lp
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

/// Validate the 2 leading metadata operands `(sym C_NAME) (i nfixed)` for `call.ext` and `call.ext.raw`.
pub fn xav_air_check_call_ext_args(op: Val, args: Val) -> Val {
    if (!((op == "call.ext") || (op == "call.ext.raw"))) {
        None
    } else if (xav_list_len(args) < 2) {
        concat(op, " requires at least 2 metadata operands: (sym C_NAME) (i nfixed)")
    } else {
        let a0 = nth(0, args);
        let a1 = nth(1, args);
        if (!(pairp(a0) &&
            (xav_air_id(head(a0)) == "sym") &&
            pairp(tail(a0)) &&
            tail(tail(a0)).is_none() &&
            (symbolp(nth(1, a0)) || stringp(nth(1, a0))))) {
            concat(op, " operand 0 must be (sym C_NAME)")
        } else if (!(pairp(a1) &&
            (xav_air_id(head(a1)) == "i") &&
            pairp(tail(a1)) &&
            tail(tail(a1)).is_none() &&
            numberp(nth(1, a1)) &&
            (nth(1, a1) >= 0))) {
            concat(op, " operand 1 must be non-negative (i nfixed)")
        } else {
            None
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
                                let ce_err = xav_air_check_call_ext_args(op, args);
                                if (!ce_err.is_none()) {
                                    (None, None, ce_err)
                                } else {
                                    (true, vec![dsts, op, args, xav_append_fast(cls0, tcls)], None)
                                }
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
                let ce_err = xav_air_check_call_ext_args(hd, args);
                if (!ce_err.is_none()) {
                    (None, None, ce_err)
                } else {
                    (true, vec![None, hd, args, cls], None)
                }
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

/// These operations safepoint independently of their operands, attributes and callees.
// local
fn xav_air_op_always_sp_p(op: String) -> bool {
    (
        (op == "call.clo") ||
        (
            (op == "h.mv.call") ||
            (
                (op == "tailcall.clo") ||
                (
                    (op == "l.alloc") ||
                    (
                        (op == "l.alloc.fill") ||
                        (
                            (op == "h.cons") ||
                            (
                                (op == "h.clo.new") ||
                                (
                                    (op == "h.add") ||
                                    (
                                        (op == "h.sub") ||
                                        (
                                            (op == "h.mul") ||
                                            (
                                                (op == "h.div") ||
                                                (
                                                    (op == "h.mod") ||
                                                    (
                                                        (op == "h.f64.box") ||
                                                        (
                                                            (op == "h.map.put") ||
                                                            (
                                                                (op == "h.map.put.reuse") ||
                                                                (
                                                                    (op == "h.rev.reuse") ||
                                                                    (
                                                                        (op == "h.str.cat") ||
                                                                        (
                                                                            (op == "h.struct.new") ||
                                                                            (
                                                                                (op == "h.vec.new") ||
                                                                                (
                                                                                    (op == "h.vec.set") ||
                                                                                    ((op == "h.vec.set.reuse") || ((op == "h.arena.exit") || (op == "h.catch.exit")))
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Classify safepointing AIR instructions (matches src/xa_air.aln xa-air-v-is-safepoint-p).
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
    } else if ((op == "call.clo") || (op == "h.mv.call") || (op == "call.ext")) {
        true
    } else if (op == "call.ext.raw") {
        None
    } else if (op == "call.rt") {
        (!(al_truthy(xav_air_clauses_has_attr_p(cls, "nogc")) &&
            (!(al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint"))))))
    } else {
        xav_air_op_always_sp_p(op)
    }
}

/// Return true when an AIR opcode is any call instruction (`call`, `call.u`, `call.clo`, `call.rt`, `call.ext`, `call.ext.raw`, `h.mv.call`) subject to Rule P1 call-argument checks.
pub fn xav_air_is_any_call_p(op: String) -> bool {
    (
        (op == "call") ||
        (
            (op == "call.u") ||
            (
                (op == "call.clo") ||
                ((op == "call.rt") || ((op == "call.ext") || ((op == "call.ext.raw") || (op == "h.mv.call"))))
            )
        )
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
        let sp_p = if ((defd.len() > 0) || (untag.len() > 0)) {
            xav_air_inst_is_safepoint_p(ins, fn_eff_map)
        } else {
            None
        };
        let check_call = if al_truthy(sp_p) {
            (if al_truthy(xav_air_is_any_call_p(op)) { (defd.len() > 0) } else { None })
        } else {
            None
        };
        let uvs = if (al_truthy(check_call) || (pois.len() > 0)) {
            xav_air_opnds_vars_loop(args, None)
        } else {
            None
        };
        let e1 = xav_air_p1_check_poisoned(uvs, pois, fn_name, bname);
        if (!e1.is_none()) {
            (None, None, e1)
        } else {
            let e2 = if al_truthy(check_call) {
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

/// Worklist step budget for the Rule P1 dataflow of an `nblks`-block function. The union lattice is monotone, so the
/// budget only guards against runaway input; it grows with the function (a 1047-block recv-match-heavy `xa-cli-main`
/// converges in about 25k block visits) instead of a flat 20000 that falsely rejected valid large functions.
pub fn xav_air_p1_step_bound(nblks: i64) -> i64 {
    al_wrap((20000 + al_wrap((64 * nblks))))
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
                                    let p1_err = xav_air_p1_wl_loop(vec![0], blk_m, b2i, fn_eff_map, in0, fn_name, xav_air_p1_step_bound(xav_list_len(blks)));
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
                if fn_name.is_none() {
                    (None, None, fn_eff_map, "invalid AIR function name")
                } else if fn_eff_map.contains_key(fn_name) {
                    (None, None, fn_eff_map, concat("duplicate AIR function name: ", fn_name))
                } else if (al_truthy(has_attrs) &&
                    ((xav_list_len(head(body0)) < 1) || (!al_truthy(xav_air_clauses_proper_p(tail(head(body0))))))) {
                    (None, None, fn_eff_map, "malformed function (attrs ...) form")
                } else {
                    let alloc_p = (if al_truthy(has_attrs) { xav_air_fn_has_alloc_eff_p(tail(head(body0))) } else { None });
                    xav_air_scan_mod_items(tail(items), cons(it, fns), map_put(fn_eff_map, fn_name, alloc_p))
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

/// The effect pass only needs to parse operands and clauses for calls that may or may not safepoint.
/// The later structural pass still parses and validates every statement, including faulting shapes here.
pub fn xav_air_eff_raw_inst_sp_p(form: Val, fn_eff_map: XaiStrSet) -> bool {
    if (!pairp(form)) {
        None
    } else {
        let head_2 = xav_air_id(head(form));
        let rhs = (if (head_2 == "=") { nth(2, form) } else { None });
        let op = (if (head_2 == "=") { (if pairp(rhs) { xav_air_id(head(rhs)) } else { None }) } else { head_2 });
        if op.is_none() {
            None
        } else if al_truthy(xav_air_op_always_sp_p(op)) {
            true
        } else if ((op == "call") || (op == "call.u") || (op == "call.rt")) {
            let (ok, ins, _e) = xav_air_parse_inst(form);
            (if al_truthy(ok) { xav_air_inst_is_safepoint_p(ins, fn_eff_map) } else { None })
        } else if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
            let (ok, ins, _e) = xav_air_parse_inst(form);
            (if al_truthy(ok) { xav_air_term_is_safepoint_p(ins, fn_eff_map) } else { None })
        } else {
            None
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
    xav_air_verify_mod_opts(mod_form, None)
}

/// Verify a parsed (air-module ...) S-expression; `allow-empty` accepts a well-formed module with zero functions (a
/// macro-only source whose dump has no MIR either, so nothing is left unverified) instead of rejecting it.
pub fn xav_air_verify_mod_opts(mod_form: Val, allow_empty: bool) -> Val {
    if ((!pairp(mod_form)) ||
        (!(xav_air_id(head(mod_form)) == "air-module")) ||
        (xav_list_len(mod_form) < 2)) {
        (None, "expected (air-module <name> ...)", 0)
    } else {
        let (ok_s, fns, fn_eff0, err_s) = xav_air_scan_mod_items(tail(tail(mod_form)), None, HashMap::new());
        if ok_s.is_none() {
            (None, err_s, 0)
        } else if (fns.is_none() && al_truthy(allow_empty)) {
            (true, "OK", 0)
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

/// Check structure and operand bounds for AIR-emitted x86-64 MIR, including extended opcodes (AIR SIMD 164..176, FSGSBASE 177..178, paddb 179).
pub fn xav_amir_check_inst_bounds(ins: Val, fn_name: String, idx: i64, local_lbls: XaiStrSet, fn_entries: XaiStrSet) -> Val {
    if (!pairp(ins)) {
        concat(fn_name, "@", idx.to_string(), ": MIR instruction is not a list")
    } else {
        let op = head(ins);
        let alen = xav_list_len(ins);
        if ((!numberp(op)) || (op < 0) || (op > 179) || (op == 146) || (op == 147) || (op == 149)) {
            concat(fn_name, "@", idx.to_string(), ": MIR opcode out of range 0..179: ", op.to_string())
        } else if ((op == 177) || (op == 178)) {
            if ((alen == 2) && al_truthy(xav_reg_ok_p(nth(1, ins)))) {
                None
            } else {
                concat(fn_name, "@", idx.to_string(), ": invalid FSGSBASE reg operand in op ", op.to_string())
            }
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
            (op == 160) ||
            (op == 179)) {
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
        } else if (((op == 5) || (op == 6)) &&
            (alen == 3) &&
            al_truthy(xav_valid_cc_p(nth(1, ins))) &&
            al_truthy(xav_lbl_operand_ok_p(nth(2, ins))) &&
            (!(local_lbls.contains_key(xav_lbl_key(nth(2, ins))))) &&
            fn_entries.contains_key(xav_lbl_key(nth(2, ins)))) {
            None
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
///  10: fp-map        (HAMT map of GPR -> entry_rsp-relative i64 offset or 'raw for rbp/rsp-derived pointer copies)
pub fn xav_amir_mk_st(rsp: i64, nslots: i64, flags: i64, amask: i64, r12b: i64, vk: i64, rslots: XaiRslotsMap, soffs: XaiIntIntMap, aux: i64, nfx: i64, fpm: XaiFpMap) -> Vec<Val> {
    vec![rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux, nfx, fpm]
}

/// Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, `rsp`/`rbp`/`r12`/`r13` raw (`2`) and all other GPRs tagged (`1`), and empty raw/saved/fp maps.
pub fn xav_amir_entry_st() -> Vec<Val> {
    xav_amir_mk_st(0, 0, 0, 4096, 0, 1515543125, HashMap::new(), HashMap::new(), 0, 0, HashMap::new())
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

/// Check whether register `r` is a valid tagged heap-object pointer base for header untagging: tagged (1) or any (3)
/// kind (raw-classified non-heap words, see xav-amir-raw-load-p, never qualify) and not a stack, nursery or limit
/// register, a fresh allocation, a proven fixnum, a loaded header word or an already-untagged header pointer (R2-03).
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
                        (
                            ((k == 1) || (k == 3)) &&
                            (
                                (!(al_truthy(xav_amir_hdr_has_p(aux, r)))) &&
                                ((!(al_truthy(xav_amir_untag_has_p(aux, r)))) && (!(al_truthy(xav_amir_fx_has_p(aux, r)))))
                            )
                        )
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
            al_truthy(xav_amir_fx_has_p(aux, nth(2, ins))))) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 26) &&
        (al_truthy(xav_amir_fx_has_p(aux, nth(1, ins))) ||
            al_truthy(xav_amir_fx_has_p(aux, nth(2, ins))))) { (fx0 | xav_bit(nth(1, ins))) } else { (if (((op == 23) || (op == 24) || (op == 25) || (op == 27)) &&
        al_truthy(xav_amir_fx_has_p(aux, nth(1, ins))) &&
        al_truthy(xav_amir_fx_has_p(aux, nth(2, ins)))) { (fx0 | xav_bit(nth(1, ins))) } else { (if (((op == 11) || (op == 12)) &&
        ((nth(2, ins) & 7) == 0) &&
        al_truthy(xav_amir_fx_has_p(aux, nth(1, ins)))) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 14) && ((nth(3, ins) & 7) == 0) && al_truthy(xav_amir_fx_has_p(aux, nth(2, ins)))) { (fx0 | xav_bit(nth(1, ins))) } else { (if ((op == 12) &&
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
        al_truthy(xav_amir_hdr_has_p(prev_aux, nth(2, ins)))) { (fx0 | xav_bit(nth(1, ins))) } else { fx0 }) }) }) }) }) }) }) }) }) }) }) }) });
    xav_amir_pack_aux(h1, fx1, u1)
}

/// Proven-fixnum provenance through the frame: an 8-byte `mov-rm` reload of an aligned slot tagged 'fx (last written
/// with a proven fixnum, see the AIR mov-mr rule) sets the destination's `fx` bit in packed provenance mask `aux`.
pub fn xav_amir_fx_slot_load(aux: i64, ins: Vec<Val>, rsp: i64, framed: bool, rslots: XaiRslotsMap, fpm: XaiFpMap) -> i64 {
    if ((!al_truthy(framed)) || (!(head(ins) == 2)) || (rslots.len() == 0)) {
        aux
    } else {
        let be = xav_fp_base_ea(nth(2, ins), rsp, framed, fpm);
        if (!numberp(be)) {
            aux
        } else {
            let roff = al_wrap((al_wrap((be + nth(3, ins))) + 8));
            if (((roff & 7) == 0) && al_eq(rslots.get(roff), sym("fx"))) {
                (aux | al_wrap((xav_bit(nth(1, ins)) << 16)))
            } else {
                aux
            }
        }
    }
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

/// Clip an AIR stack store span [lo, hi) below the frame header (-8) and apply coverage-aware raw tainting at any depth
/// (no floor: a raw spill far below the GC window must not leave a stale clean tag that a later 8-byte reload trusts).
pub fn xav_amir_taint_store_range(lo: i64, hi: i64, rslots: XaiRslotsMap) -> XaiRslotsMap {
    let ahi = (if (hi < -8) { hi } else { -8 });
    if (lo >= ahi) {
        rslots
    } else {
        xav_taint_store_loop(xav_align_down_8(lo), xav_align_down_8(al_wrap((ahi - 1))), lo, hi, rslots)
    }
}

/// Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range.
pub fn xav_amir_rslots_has_gc_loop(ks: XaiIntList, rslots: XaiRslotsMap, framed: bool, has_pushi: bool, nslots: i64) -> bool {
    if ks.is_none() {
        None
    } else if ((!(al_eq(rslots.get(head(ks)), sym("nfx")))) &&
        (!(al_eq(rslots.get(head(ks)), sym("fx")))) &&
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

/// Check structural equality of two 11-field AIR MIR abstract states to detect worklist fixed-point convergence.
pub fn xav_amir_st_eq_p(s1: Vec<Val>, s2: Vec<Val>) -> bool {
    if (nth(0, s1) == nth(0, s2)) {
        if (nth(1, s1) == nth(1, s2)) {
            if (nth(2, s1) == nth(2, s2)) {
                if (nth(3, s1) == nth(3, s2)) {
                    if (nth(4, s1) == nth(4, s2)) {
                        if (nth(5, s1) == nth(5, s2)) {
                            if (nth(8, s1) == nth(8, s2)) {
                                if (nth(9, s1) == nth(9, s2)) {
                                    if (nth(6, s1) == nth(6, s2)) {
                                        if al_truthy(xav_amir_soffs_eq_p(nth(7, s1), nth(7, s2))) {
                                            (nth(10, s1) == nth(10, s2))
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
        (true, xav_amir_mk_st(rsp1, (if (ns2 < ns1) { ns2 } else { ns1 }), mfl, (nth(3, old) & nth(3, new)), (nth(4, old) & nth(4, new)), xav_vk_join(nth(5, old), nth(5, new)), xav_rslots_merge(nth(6, old), nth(6, new)), nth(7, old), (nth(8, old) & nth(8, new)), (nth(9, old) | nth(9, new)), xav_fpm_merge(nth(10, old), nth(10, new))))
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
        if (al_eq(v, sym("nfx")) || al_eq(v, sym("fx"))) {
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
        (true, xav_amir_mk_st(rsp, c, xav_hi_set(flags, c), nth(3, st), nth(4, st), nth(5, st), nth(6, st), soffs, nth(8, st), nth(9, st), nth(10, st)), None)
    }
}

/// Thread-context words that hold Alien values: aligned 8-byte slots in the GC-scanned mv-roots (232..263), root-stash
/// (65480) and JEV/parse cache (69744..69799) regions plus the extra-args buffer (512..8703). Every unaligned offset
/// and every other gs: word (TC base, nursery/old-space bounds, stack limit, catch chain, MV count/marker, JIT root
/// table pointers, sandbox state, counters) is a raw machine word (R2-03).
pub fn xav_tc_value_off_p(off: i64) -> bool {
    (
        ((off & 7) == 0) &&
        (
            ((off >= 232) && (off < 264)) ||
            (
                ((off >= 512) && (off < 8704)) ||
                (((off >= 65480) && (off < 65488)) || ((off >= 69744) && (off < 69800)))
            )
        )
    )
}

/// True when an AIR MIR load leaves a word that is never an Alien value in its destination, which must then be raw (2)
/// rather than "any" (3), so it can neither enter a GC root nor serve as a header-untag base (R2-03): a frame header or
/// caller-frame word (the [rbp-8] slot count, saved rbp, return address, anything above, an unaligned frame word, or any
/// unframed rbp/rsp/fp-copy stack load), a frame slot still marked 'uninit since `sub rsp` reserved it (`rc-frame` nil:
/// outside running-count frames, where 'uninit only ever means never written; a running-count frame also marks slots
/// left unscanned across a GC call 'uninit, and the compiler legitimately keeps fixnums there), a loaded heap-object
/// header word (`aux1`: provenance after the load), or a thread-context word outside xav-tc-value-off-p, the TC base
/// gs:[0] and unaligned offsets included. Covers mov-rm (2), mov-rgs (70), SIB loads (44) and lock xadd / xchg / cmpxchg
/// (72..74) on the frame. A load through any other raw base stays "any": the backend addresses heap fields through raw
/// `lea r, [obj + off - tag]` pointers.
pub fn xav_amir_raw_load_p(ins: Vec<Val>, rsp: i64, framed: bool, rc_frame: bool, rslots: XaiRslotsMap, aux1: i64, fpm: XaiFpMap) -> bool {
    let op = head(ins);
    if (op == 70) {
        (!(al_truthy(xav_tc_value_off_p(nth(2, ins)))))
    } else if (op == 2) {
        let base = nth(2, ins);
        let off = nth(3, ins);
        let be = xav_fp_base_ea(base, rsp, framed, fpm);
        if al_eq(be, sym("raw")) {
            true
        } else if (al_truthy(framed) && numberp(be)) {
            let roff = al_wrap((al_wrap((be + off)) + 8));
            (
                (!((roff & 7) == 0)) ||
                ((roff > -16) || ((!al_truthy(rc_frame)) && al_eq(rslots.get(roff), sym("uninit"))))
            )
        } else if numberp(be) {
            true
        } else {
            xav_amir_hdr_has_p(aux1, nth(1, ins))
        }
    } else if (op == 44) {
        (!(xav_fp_base_ea(nth(2, ins), rsp, framed, fpm)).is_none())
    } else if ((op == 72) || (op == 73) || (op == 74)) {
        (!(xav_fp_base_ea(nth(1, ins), rsp, framed, fpm)).is_none())
    } else {
        None
    }
}

/// Runtime helpers proven to always return a tagged 61-bit fixnum (low 3 bits == 0, never nil, pointer, or BigInt),
/// so AIR MIR sets `aux.fx` on `rax` after calling them (allowing `imul` by an odd immediate to stay tagged).
pub fn xav_rt_fx_ret_p(tgt: Val) -> bool {
    (
        stringp(tgt) &&
        (
            (tgt == "rt_b_len") ||
            (
                (tgt == "rt_b_length") ||
                (
                    (tgt == "rt_b_string_length") ||
                    (
                        (tgt == "rt_b_vec_len") ||
                        (
                            (tgt == "rt_b_map_len") ||
                            (
                                (tgt == "rt_b_pvec_len") ||
                                (
                                    (tgt == "rt_b_slice_len") ||
                                    (
                                        (tgt == "rt_b_f64_vec_len") ||
                                        (
                                            (tgt == "rt_b_i64_vec_len") ||
                                            (
                                                (tgt == "rt_b_f32_vec_len") ||
                                                (
                                                    (tgt == "rt_b_i32_vec_len") ||
                                                    (
                                                        (tgt == "rt_b_u8_vec_len") ||
                                                        (
                                                            (tgt == "rt_b_char_code_at") ||
                                                            (
                                                                (tgt == "rt_b_slice_ref") ||
                                                                (
                                                                    (tgt == "rt_b_u8_vec_ref") ||
                                                                    (
                                                                        (tgt == "rt_b_i32_vec_ref") ||
                                                                        (
                                                                            (tgt == "rt_b_fx_add") ||
                                                                            (
                                                                                (tgt == "rt_b_fx_sub") ||
                                                                                (
                                                                                    (tgt == "rt_b_fx_mul") ||
                                                                                    (
                                                                                        (tgt == "rt_b_fx_div") ||
                                                                                        (
                                                                                            (tgt == "rt_b_fx_mod") ||
                                                                                            (
                                                                                                (tgt == "rt_b_fxand") ||
                                                                                                (
                                                                                                    (tgt == "rt_b_fxor") ||
                                                                                                    ((tgt == "rt_b_fxxor") || ((tgt == "rt_b_fxshl") || (tgt == "rt_b_fxshr")))
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Destination register of an xav-amir-raw-load-p load: cmpxchg (74) leaves the old value in rax.
pub fn xav_amir_load_dst(ins: Vec<Val>) -> i64 {
    match head(ins) {
        74 => {
            0
        }
        72 | 73 => {
            nth(3, ins)
        }
        _ => {
            nth(1, ins)
        }
    }
}

/// Update value-kind, raw-slots & nfx for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!)
pub fn xav_amir_update_vkind(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, rsp: i64, framed: bool, has_pushi: bool, nslots: i64, amask: i64, aux: i64, vk: i64, rslots: XaiRslotsMap, nfx: i64, code_lbls: XaiStrSet, fpm: XaiFpMap) -> Val {
    let op = head(ins);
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
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                if (((roff & 7) == 0) && (roff <= -16)) {
                    if (imm == 7) {
                        (vk, map_put(rslots, roff, sym("nfx")), nfx)
                    } else if (al_mod(imm, 8) == 0) {
                        (vk, map_put(rslots, roff, sym("fx")), nfx)
                    } else {
                        (vk, map_put(rslots, roff, true), nfx)
                    }
                } else {
                    (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        144 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 2)), rslots), nfx)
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
        177 => {
            let d = nth(1, ins);
            (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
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
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
            }
        }
        37 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            let is_fx_prod = al_or(xav_amir_fx_has_p(aux, d), || xav_amir_fx_has_p(aux, s));
            if al_truthy(is_fx_prod) {
                (xav_vk_set(vk, d, 1), rslots, xav_nfx_clr(nfx, d))
            } else {
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
            }
        }
        11 => {
            let dst = nth(1, ins);
            let imm = nth(2, ins);
            if ((!((amask & xav_bit(dst)) == 0)) && (imm >= 1) && (imm <= 6)) {
                (xav_vk_set(vk, dst, 1), rslots, xav_nfx_set(nfx, dst))
            } else {
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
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
                xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
            }
        }
        2 => {
            let dst = nth(1, ins);
            let base = nth(2, ins);
            let off = nth(3, ins);
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if al_eq(be, sym("raw")) {
                (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
            } else if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                (xav_vk_set(vk, dst, xav_frame_load_kind(roff, -16, rslots, xav_amir_is_gc_slot_p(framed, has_pushi, nslots, roff))), rslots, xav_nfx_put(nfx, dst, (((roff & 7) == 0) && al_eq(rslots.get(roff), sym("nfx")))))
            } else if numberp(be) {
                (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
            } else {
                (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
            }
        }
        3 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let src = nth(3, ins);
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                if (((roff & 7) == 0) && (roff <= -16)) {
                    let sk = xav_vk_get(vk, src);
                    if ((sk == 1) && al_truthy(xav_amir_fx_has_p(aux, src))) {
                        (vk, map_put(rslots, roff, sym("fx")), nfx)
                    } else if ((sk == 2) || (sk == 0)) {
                        (vk, map_put(rslots, roff, true), nfx)
                    } else if al_truthy(xav_nfx_p(nfx, src)) {
                        (vk, map_put(rslots, roff, sym("nfx")), nfx)
                    } else {
                        (vk, (if rslots.contains_key(roff) { map_del(rslots, roff) } else { rslots }), nfx)
                    }
                } else {
                    (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
                }
            } else {
                (vk, rslots, nfx)
            }
        }
        39 | 136 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let width = (if (op == 136) { 4 } else { 1 });
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                (vk, xav_amir_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        72 | 73 | 74 => {
            let base = nth(1, ins);
            let off = nth(2, ins);
            let d = (if (op == 74) { 0 } else { nth(3, ins) });
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            let fp = (if al_truthy(framed) { numberp(be) } else { None });
            let roff = (if al_truthy(fp) { al_wrap((al_wrap((be + off)) + 8)) } else { 0 });
            let dk = (if al_eq(be, sym("raw")) { 2 } else { (if al_truthy(fp) { xav_frame_load_kind(roff, -16, rslots, xav_amir_is_gc_slot_p(framed, has_pushi, nslots, roff)) } else { (if numberp(be) { 2 } else { 3 }) }) });
            let dnfx = (if al_truthy(fp) { (((roff & 7) == 0) && al_eq(rslots.get(roff), sym("nfx"))) } else { None });
            let nrslots = if al_truthy(fp) {
                xav_amir_taint_store_range(roff, al_wrap((roff + 8)), rslots)
            } else {
                rslots
            };
            (xav_vk_set(vk, d, dk), nrslots, xav_nfx_put(nfx, d, dnfx))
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
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if (al_truthy(framed) && numberp(be)) {
                let roff = al_wrap((al_wrap((be + off)) + 8));
                (vk, xav_amir_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
            } else {
                (vk, rslots, nfx)
            }
        }
        _ => {
            xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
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
    let fpm = nth(10, st);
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
        ((mkind == 1) || (mkind == 2) || (op == 72) || (op == 73) || (op == 74)) &&
        al_truthy({
            let be = xav_fp_base_ea(base, rsp, framed, fpm);
            if numberp(be) {
                if (meta_ngc > 0) {
                    xav_amir_uninit_gc_read_p(rslots, al_wrap((al_wrap((be + disp)) + 8)), width, meta_ngc)
                } else {
                    None
                }
            } else {
                None
            }
        })) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": read of a GC slot never written or left unscanned across a GC call"))
    } else if (al_truthy(xav_flag_p(flags, 1024)) &&
        al_truthy(framed) &&
        (op == 19) &&
        (meta_ngc > 0) &&
        al_truthy(xav_amir_uninit_gc_read_p(rslots, al_wrap((rsp + 8)), 8, meta_ngc))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": read of a GC slot never written or left unscanned across a GC call"))
    } else if (al_truthy(xav_flag_p(flags, 1024)) &&
        al_truthy(framed) &&
        (op == 14) &&
        (meta_ngc > 0) &&
        al_truthy({
            let be = xav_fp_base_ea(nth(2, ins), rsp, framed, fpm);
            if numberp(be) {
                {
                    let loff = al_wrap((al_wrap((be + nth(3, ins))) + 8));
                    ((loff <= -16) && ((loff >= al_wrap((-8 * al_wrap((meta_ngc + 1))))) && (loff < gc_lo)))
                }
            } else {
                None
            }
        })) {
        let be = xav_fp_base_ea(nth(2, ins), rsp, framed, fpm);
        let loff = al_wrap((al_wrap((be + nth(3, ins))) + 8));
        (None, st, concat(fn_name, "@", idx.to_string(), ": address of GC slot [rbp", loff.to_string(), "] escapes outside the counted window (nslots=", nslots.to_string(), ")"))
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
            let aux1 = xav_amir_fx_slot_load(xav_amir_step_aux(ins, prev_ins, prev_aux, aux, vk, amask, wmask), ins, rsp, framed, rslots, fpm);
            let fpm1 = xav_step_fpm(ins, rsp, framed, fpm, wmask);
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
                    (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx, fpm1), None)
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
                        (true, xav_amir_mk_st(nrsp, imm, (if ((meta_ngc > 0) && (imm < meta_ngc)) { xav_flag_set(pfl, 1024) } else { pfl }), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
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
                    (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), None)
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
                    let pop_vk = (if ((r == 5) || (!al_truthy(framed))) { 2 } else { (if (poff > -16) { 2 } else { (if (al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx"))) { 1 } else { (if al_eq(rtag, sym("uninit")) { if ((!(al_truthy(xav_flag_p(f4, 1024)))) ||
                            al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nhi, poff))) {
                        2
                    } else {
                        3
                    } } else { (if (!rtag.is_none()) { 2 } else { 3 }) }) }) }) });
                    let nnfx = xav_nfx_put(nfx, r, if al_truthy(framed) {
                        ((!(r == 5)) && ((poff <= -16) && al_eq(rtag, sym("nfx"))))
                    } else {
                        None
                    });
                    (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, xav_vk_set(vk, r, pop_vk), nrslots, nsoffs, aux1, nnfx, fpm1), None)
                }
            } else if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) {
                (true, xav_amir_mk_st(rsp, nslots, xav_flag_set(f4, 1), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
            } else if ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) {
                if (!(al_truthy(framed) && al_truthy(rbp_saved))) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": illegal mov rsp, rbp"))
                } else {
                    (true, xav_amir_mk_st(-8, nslots, xav_flag_clr(f4, 2619), am1, b1, vk, HashMap::new(), HashMap::new(), aux1, nfx, fpm1), None)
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
                    let nrslots = if al_truthy(framed) {
                        xav_amir_uninit_below_window(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), nslots, nrslots0, None)
                    } else {
                        nrslots0
                    };
                    (true, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), None)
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
                    (true, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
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
                    let is_user_call = (if (!al_truthy(is_f64abi_tgt)) { xav_mv_user_call_p(tgt) } else { None });
                    let ret_vk = if (al_truthy(is_f64abi_tgt) || al_truthy(is_alloc_call) || al_truthy(xav_rt_i64_unbox_p(tgt))) {
                        2
                    } else {
                        1
                    };
                    let vk0 = xav_vk_clobber_mask_loop(vk, gset, 0);
                    let vk1a = xav_vk_set(vk0, 0, ret_vk);
                    let vk1 = if (al_truthy(is_user_call) && (!(tgt == "rt_b_funcall"))) {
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
                    let naux_fx = {
                        let cs_fx = ((aux1 >> 16) & 49160);
                        if al_truthy(xav_rt_fx_ret_p(tgt)) {
                            (cs_fx | 1)
                        } else {
                            cs_fx
                        }
                    };
                    let naux = xav_amir_pack_aux(0, naux_fx, 0);
                    let nnfx0 = (nfx & ((gset ^ 65535) & 65535));
                    let nnfx = xav_nfx_put(nnfx0, 0, xav_rt_nonfx_ret_p(tgt));
                    let nfpm = xav_fpm_del_mask(fpm, (gset | 1));
                    let nfl_call = {
                        let fc = xav_flag_clr(f4, 31232);
                        if al_truthy(is_user_call) {
                            xav_flag_set(fc, 16384)
                        } else {
                            fc
                        }
                    };
                    (true, xav_amir_mk_st(rsp, nslots, nfl_call, nam, nb1, vk1, if (al_truthy(is_gc_call) && al_truthy(framed) && al_truthy(xav_flag_p(f4, 1024))) {
                        xav_amir_uninit_below_window(al_wrap((rsp + 8)), -8, nslots, rslots, true)
                    } else {
                        rslots
                    }, soffs1, naux, nnfx, nfpm), None)
                }
            } else if (((op == 5) || (op == 6)) &&
                (!(l2b.contains_key(xav_lbl_key(nth(2, ins))))) &&
                (!(al_truthy(xav_trap_label_p(nth(2, ins))))) &&
                ((!(rsp == 0)) || al_truthy(framed) || al_truthy(rbp_saved) || (!((f4 & 448) == 0)))) {
                (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: conditional tail jcc to ", (nth(2, ins)).to_string(), (if (!(rsp == 0)) { concat(" with rsp=", rsp.to_string()) } else { (if (al_truthy(framed) || al_truthy(rbp_saved)) { " with unpopped frame" } else { " with dirty callee-saved reg" }) })))
            } else if (op == 21) {
                if (!(rsp == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with non-zero rsp=", rsp.to_string()))
                } else if (al_truthy(framed) || al_truthy(rbp_saved)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with unpopped frame"))
                } else if (!((f4 & 448) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with unrestored callee-saved reg"))
                } else {
                    (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                }
            } else if ((op == 7) || (op == 8)) {
                let tgt = nth(1, ins);
                if (l2b.contains_key(xav_lbl_key(tgt)) || al_truthy(xav_trap_label_p(tgt))) {
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                } else if (!(rsp == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with rsp=", rsp.to_string()))
                } else if (al_truthy(framed) || al_truthy(rbp_saved)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with unpopped frame"))
                } else if (!((f4 & 448) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with dirty callee-saved reg"))
                } else {
                    (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                }
            } else if (op == 60) {
                if al_truthy(is_jtbl_last) {
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                } else if (!(rsp == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with rsp=", rsp.to_string()))
                } else if (al_truthy(framed) || al_truthy(rbp_saved)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with unpopped frame"))
                } else if (!((f4 & 448) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with dirty callee-saved reg"))
                } else {
                    (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                }
            } else {
                if (!((wmask & 16) == 0)) {
                    (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to rsp"))
                } else if al_truthy(mv_cmov_p) {
                    let d = nth(2, ins);
                    let s = nth(3, ins);
                    let nvk = xav_vk_set(vk, d, 1);
                    let nnfx = xav_nfx_put(nfx, d, al_or(xav_nfx_p(nfx, d), || xav_nfx_p(nfx, s)));
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, rslots, soffs1, aux1, nnfx, fpm1), None)
                } else {
                    let (nvk0, nrslots, nnfx0) = xav_amir_update_vkind(ins, prev_ins, prev_vk, prev_aux, prev_nfx, rsp, framed, has_pushi, nhi, amask, aux, vk, rslots, nfx, code_lbls, fpm);
                    let raw_ld = xav_amir_raw_load_p(ins, rsp, framed, xav_flag_p(f4, 1024), rslots, aux1, fpm);
                    let nvk = (if al_truthy(raw_ld) { xav_vk_set(nvk0, xav_amir_load_dst(ins), 2) } else { nvk0 });
                    let nnfx = (if al_truthy(raw_ld) { xav_nfx_clr(nnfx0, xav_amir_load_dst(ins)) } else { nnfx0 });
                    (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, nrslots, soffs1, aux1, nnfx, fpm1), None)
                }
            }
        }
    }
}

/// Mark every GPR whose bit is set in `mask` tagged (`1`): on a fixnum-guard edge those registers are proven to hold a
/// value with its low 3 bits clear, i.e. a valid fixnum, whatever raw producer (imul by an odd constant, add of a raw
/// operand) last wrote them, so R1 may root them and arithmetic on two of them stays tagged.
pub fn xav_vk_fx_mask_loop(vk: i64, mask: i64, r: i64) -> i64 {
    if (r >= 16) {
        vk
    } else {
        xav_vk_fx_mask_loop((if ((mask & xav_bit(r)) == 0) { vk } else { xav_vk_set(vk, r, 1) }), mask, al_wrap((r + 1)))
    }
}

/// Drop from a fixnum-guard mask the registers R2-03 keeps raw even when their low bits are clear: rsp, rbp, r12, r13,
/// frame-derived copies (`fpm`, field 10), allocation-pointer copies (`amask`, field 3), and untagged heap-object
/// pointers (`aux >> 32`, field 8) of state `st`.
pub fn xav_fx_vk_mask(mask: i64, st: Vec<Val>) -> i64 {
    let deny = (12336 | ((nth(3, st) & 65535) | ((nth(8, st) >> 32) & 65535)));
    xav_fx_vk_mask_loop((mask & (deny ^ 65535)), nth(10, st), 0)
}

/// Clear the bits of `mask` whose register has a frame-pointer provenance entry in `fpm`.
pub fn xav_fx_vk_mask_loop(mask: i64, fpm: XaiFpMap, r: i64) -> i64 {
    if ((r >= 16) || (fpm.len() == 0)) {
        mask
    } else if ((!((mask & xav_bit(r)) == 0)) && fpm.contains_key(r)) {
        xav_fx_vk_mask_loop((mask ^ xav_bit(r)), fpm, al_wrap((r + 1)))
    } else {
        xav_fx_vk_mask_loop(mask, fpm, al_wrap((r + 1)))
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

/// Raw-slot map without its 'fx proofs (they become clean, i.e. tagged): a catch handler sees the frame as it is at the
/// throw, not at the lea that registered it, so it gets no fixnum proof a later store in the region could have voided.
pub fn xav_rslots_drop_fx(rslots: XaiRslotsMap) -> XaiRslotsMap {
    if (rslots.len() == 0) {
        rslots
    } else {
        xav_rslots_drop_fx_loop(map_keys(rslots), rslots)
    }
}

/// Delete the 'fx entries among keys `ks` of `rslots`.
pub fn xav_rslots_drop_fx_loop(ks: XaiIntList, rslots: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        rslots
    } else if al_eq(rslots.get(head(ks)), sym("fx")) {
        xav_rslots_drop_fx_loop(tail(ks), map_del(rslots, head(ks)))
    } else {
        xav_rslots_drop_fx_loop(tail(ks), rslots)
    }
}

/// Static data label whose raw address register `r` still holds from an earlier same-block `lea-rip`, or nil.
pub fn xav_amir_lrip_get(lrip: Vec<Val>, r: i64) -> Val {
    if lrip.is_none() {
        None
    } else if (head(head(lrip)) == r) {
        tail(head(lrip))
    } else {
        xav_amir_lrip_get(tail(lrip), r)
    }
}

/// Keep the lea-rip provenance entries whose register is outside the write mask `wm`.
pub fn xav_amir_lrip_kill(lrip: Vec<Val>, wm: i64, acc: Vec<Val>) -> Vec<Val> {
    if lrip.is_none() {
        reverse(acc)
    } else if ((wm & xav_bit(head(head(lrip)))) == 0) {
        xav_amir_lrip_kill(tail(lrip), wm, cons(head(lrip), acc))
    } else {
        xav_amir_lrip_kill(tail(lrip), wm, acc)
    }
}

/// Advance same-block lea-rip provenance across `ins`: drop every register `ins` may write (fail-closed superset, all
/// registers on calls and unknown ops), then record `(15 r L)` as `r` holding label L's raw address.
pub fn xav_amir_lrip_step(ins: Vec<Val>, lrip: Vec<Val>) -> Vec<Val> {
    let wm = xav_gpr_write_superset(ins);
    let kept = (if (lrip.is_none() || (wm == 0)) { lrip } else { xav_amir_lrip_kill(lrip, wm, None) });
    if ((head(ins) == 15) && numberp(nth(1, ins)) && stringp(nth(2, ins))) {
        cons(cons(nth(1, ins), nth(2, ins)), kept)
    } else {
        kept
    }
}

/// Previous instruction handed to the static-object tagging rules: when `ins` tags (lea-rm 14 / add-ri 11) a register
/// that still holds a lea-rip raw address from earlier in the block (a scheduler or the Rule-5d move commute may slot
/// independent instructions in between), the synthetic adjacent `(15 r L)`; otherwise the real previous instruction.
pub fn xav_amir_lrip_prev(ins: Vec<Val>, prev_ins: Val, lrip: Vec<Val>) -> Val {
    if lrip.is_none() {
        prev_ins
    } else {
        let op = head(ins);
        let r = (if (op == 14) { nth(2, ins) } else { (if (op == 11) { nth(1, ins) } else { -1 }) });
        let lbl = (if (r < 0) { None } else { xav_amir_lrip_get(lrip, r) });
        if lbl.is_none() {
            prev_ins
        } else {
            vec![15, r, lbl]
        }
    }
}

/// Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting conservative exception-catch edges whenever a local handler address is loaded via `lea`.
/// `lrip` tracks registers still holding a same-block lea-rip address (see xav-amir-lrip-step); it starts empty per block.
pub fn xav_amir_exec_blk(idx: i64, end: i64, imap: XaiInstVec, st: Vec<Val>, fn_name: String, meta_ngc: Val, is_jtbl: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, catch_edges: XaiEdgeList, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, lrip: Vec<Val>) -> Val {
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
        let nst = xav_amir_mk_st(nth(0, st), nth(1, st), xav_flag_clr(nth(2, st), 29184), ((nth(3, st) & 53256) | 4096), (nth(4, st) & 53256), xav_vk_clobber_mask_loop(nth(5, st), 3137, 0), nth(6, st), nth(7, st), xav_amir_pack_aux(0, ((nth(8, st) >> 16) & 49160), 0), (nth(9, st) & 62398), xav_fpm_del_mask(nth(10, st), 3137));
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
        let (ok, nst, err) = xav_amir_step_inst(ins, xav_amir_lrip_prev(ins, prev_ins, lrip), prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, (if al_truthy(is_last) { is_jtbl } else { None }), l2b, rt_tbls, code_lbls);
        if ok.is_none() {
            (None, st, catch_edges, err)
        } else {
            let ce2 = if ((head(ins) == 15) && l2b.contains_key(xav_lbl_key(nth(2, ins)))) {
                {
                    let hblk = l2b.get(xav_lbl_key(nth(2, ins)));
                    let hvk = xav_vk_set(xav_vk_clobber_mask_loop(nth(5, nst), 4038, 0), 0, 1);
                    let hst = xav_amir_mk_st(nth(0, nst), nth(1, nst), xav_flag_set(xav_flag_clr(nth(2, nst), 14848), 16384), 4096, 0, hvk, xav_rslots_drop_fx(nth(6, nst)), nth(7, nst), xav_amir_pack_aux(0, ((nth(8, nst) >> 16) & 49160), 0), (nth(9, nst) & 53256), xav_fpm_del_mask(nth(10, nst), 4039));
                    cons(cons(hblk, hst), catch_edges)
                }
            } else {
                catch_edges
            };
            xav_amir_exec_blk(al_wrap((idx + 1)), end, imap, nst, fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, code_lbls, ce2, ins, cur_vk, cur_aux, cur_nfx, xav_amir_lrip_step(ins, lrip))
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

/// Resolve one jump table's emitted .data target label strings into deduplicated local block IDs, failing closed
/// if any target is not a defined local label in `l2b`, and recording all claimed target label keys.
pub fn xav_amir_resolve_jtbl_tgts(tgts: Val, tlbl: String, l2b: XaiStrIntMap, fn_name: String, bseen: XaiIntSet, bids: XaiIntList, claimed: XaiStrSet) -> Val {
    if tgts.is_none() {
        (true, None, reverse(bids), claimed)
    } else {
        let tgt = head(tgts);
        let k = xav_lbl_key(tgt);
        if (!l2b.contains_key(k)) {
            (None, concat(fn_name, ": jump table ", tlbl, " references unknown local label ", tgt), None, claimed)
        } else {
            let bid = l2b.get(k);
            let claimed1 = map_put(claimed, k, true);
            if bseen.contains_key(bid) {
                xav_amir_resolve_jtbl_tgts(tail(tgts), tlbl, l2b, fn_name, bseen, bids, claimed1)
            } else {
                xav_amir_resolve_jtbl_tgts(tail(tgts), tlbl, l2b, fn_name, map_put(bseen, bid, true), cons(bid, bids), claimed1)
            }
        }
    }
}

/// Build the verified `xjtbl_* -> target-block-ids` map and the set of all claimed target labels from a function's
/// 6th-element jump-table metadata, rejecting duplicate table entries or unknown targets.
pub fn xav_amir_build_jtbl_map(jtbls: Val, l2b: XaiStrIntMap, fn_name: String, jmap: XaiJtblMap, claimed: XaiStrSet) -> Val {
    if jtbls.is_none() {
        (true, None, jmap, claimed)
    } else {
        let jt = head(jtbls);
        let tlbl = head(jt);
        if jmap.contains_key(tlbl) {
            (None, concat(fn_name, ": duplicate jump-table metadata for ", tlbl), jmap, claimed)
        } else {
            let (ok, err, bids, claimed1) = xav_amir_resolve_jtbl_tgts(tail(jt), tlbl, l2b, fn_name, HashMap::new(), None, claimed);
            if ok.is_none() {
                (None, err, jmap, claimed1)
            } else {
                xav_amir_build_jtbl_map(tail(jtbls), l2b, fn_name, map_put(jmap, tlbl, bids), claimed1)
            }
        }
    }
}

/// Fail closed if any `xjta_*` or `xjtd_*` label defined in the function is omitted from jump-table metadata.
pub fn xav_amir_check_unclaimed_jtbl_lbls(llist: Vec<Val>, claimed: XaiStrSet, fn_name: String) -> Val {
    if llist.is_none() {
        None
    } else {
        let lbl = head(llist);
        if (stringp(lbl) &&
            (al_truthy(xav_str_starts_with_p(lbl, "xjta_")) ||
                al_truthy(xav_str_starts_with_p(lbl, "xjtd_"))) &&
            (!claimed.contains_key(xav_lbl_key(lbl)))) {
            concat(fn_name, ": jump-table target label ", lbl, " is unaccounted for in jump-table metadata")
        } else {
            xav_amir_check_unclaimed_jtbl_lbls(tail(llist), claimed, fn_name)
        }
    }
}

/// Fail closed if any table in jump-table metadata was never reached by a verified `op 60` dispatch in the CFG.
pub fn xav_amir_check_unreached_jtbls(keys: XaiStrList, seen_jtbls: XaiStrSet, fn_name: String) -> Val {
    if keys.is_none() {
        None
    } else if (!seen_jtbls.contains_key(head(keys))) {
        concat(fn_name, ": jump table ", head(keys), " in metadata is never reached by any verified dispatch")
    } else {
        xav_amir_check_unreached_jtbls(tail(keys), seen_jtbls, fn_name)
    }
}

/// Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) from
/// verified per-table `.data` metadata when present (failing closed on missing tables) or conservatively to all
/// `xjta_*`/`xjtd_*` arms when metadata is absent (5-element dumps). Returns (values succs is-jtbl err disp-tlbl).
pub fn xav_amir_block_succs(b: i64, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String, has_jtbl_meta: bool, jtbl_map: XaiJtblMap) -> Val {
    let br = bmap.get(b);
    let s = nth(0, br);
    let e = nth(1, br);
    let last_idx = al_wrap((e - 1));
    let ins = al_at(imap, last_idx);
    let op = head(ins);
    if (op == 60) {
        let tlbl = xav_amir_jtbl_find_mov(imap, s, al_wrap((last_idx - 1)), nth(1, ins), 3);
        if (!tlbl.is_none()) {
            if al_truthy(has_jtbl_meta) {
                if (!jtbl_map.contains_key(tlbl)) {
                    (None, None, concat(fn_name, "@", last_idx.to_string(), ": jump-table dispatch ", tlbl, " missing from jump-table metadata"), None)
                } else {
                    let js = jtbl_map.get(tlbl);
                    if js.is_none() {
                        (None, None, concat(fn_name, "@", last_idx.to_string(), ": empty jump-table target list for ", tlbl), None)
                    } else {
                        (js, true, None, tlbl)
                    }
                }
            } else {
                let js = xav_amir_collect_xjta_loop(llist, l2b, None);
                if js.is_none() {
                    (None, None, None, None)
                } else {
                    (js, true, None, None)
                }
            }
        } else {
            let (succs, is_jtbl, fall_err) = xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name);
            (succs, is_jtbl, fall_err, None)
        }
    } else {
        let (succs, is_jtbl, fall_err) = xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name);
        (succs, is_jtbl, fall_err, None)
    }
}

/// Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance, `nfx`, value kinds and the re-tested frame
/// slot `fx-slot` along the fixnum-guard edge (`fx-blk`) and zero-equality edge (`z-blk`), and setting `r9-catch-ptr` (2048)
/// / `mv-marker-ok` (4096) along `fall-blk`.
pub fn xav_amir_make_edges_fx(succs: XaiIntList, st: Vec<Val>, fall_blk: i64, fx_blk: i64, fx_mask: i64, fx_slot: Val, z_blk: i64, z_mask: i64, catch_fall_p: bool, mv_fall_p: bool, acc: XaiEdgeList) -> XaiEdgeList {
    if succs.is_none() {
        acc
    } else {
        let sb = head(succs);
        let do_fx1 = ((!(fx_mask == 0)) && (sb == fx_blk));
        let do_z = ((!al_truthy(do_fx1)) && ((!(z_mask == 0)) && (sb == z_blk)));
        let do_fx = (if al_truthy(do_fx1) { do_fx1 } else { do_z });
        let em = (if al_truthy(do_fx1) { fx_mask } else { (if al_truthy(do_z) { z_mask } else { 0 }) });
        let do_cp = (if al_truthy(catch_fall_p) { (sb == fall_blk) } else { None });
        let do_mv = (if al_truthy(mv_fall_p) { (sb == fall_blk) } else { None });
        let est = if (al_truthy(do_fx) || al_truthy(do_cp) || al_truthy(do_mv)) {
            {
                let fl0 = nth(2, st);
                let fl1 = (if al_truthy(do_cp) { xav_flag_set(fl0, 2048) } else { fl0 });
                let nfl = (if al_truthy(do_mv) { xav_flag_set(fl1, 4096) } else { fl1 });
                let aux = nth(8, st);
                let fvm = (if al_truthy(do_fx) { xav_fx_vk_mask(em, st) } else { 0 });
                let nfxm = ((fvm ^ 65535) & 65535);
                let naux = if al_truthy(do_fx) {
                    xav_amir_pack_aux((aux & 65535), (((aux >> 16) & 65535) | fvm), (((aux >> 32) & 65535) & nfxm))
                } else {
                    aux
                };
                let nnfx = (if al_truthy(do_fx) { (nth(9, st) & nfxm) } else { nth(9, st) });
                let nvk = (if al_truthy(do_fx) { xav_vk_fx_mask_loop(nth(5, st), fvm, 0) } else { nth(5, st) });
                let rtag = if (al_truthy(do_fx1) && (!(fvm == 0)) && (!fx_slot.is_none())) {
                    (nth(6, st)).get(fx_slot)
                } else {
                    true
                };
                let nrs = if (al_truthy(do_fx1) &&
                        (!(fvm == 0)) &&
                        (!fx_slot.is_none()) &&
                        al_truthy(xav_flag_p(fl0, 1)) &&
                        (rtag.is_none() || al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx")))) {
                    map_put(nth(6, st), fx_slot, sym("fx"))
                } else {
                    nth(6, st)
                };
                xav_amir_mk_st(nth(0, st), nth(1, st), nfl, nth(3, st), nth(4, st), nvk, nrs, nth(7, st), naux, nnfx, nth(10, st))
            }
        } else {
            st
        };
        xav_amir_make_edges_fx(tail(succs), st, fall_blk, fx_blk, fx_mask, fx_slot, z_blk, z_mask, catch_fall_p, mv_fall_p, cons(cons(sb, est), acc))
    }
}

/// Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, catch-ret unwinds, and catch edges.
pub fn xav_amir_wl_loop(wl: XaiIntList, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, in_states: XaiStateMap, fn_name: String, meta_ngc: Val, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, has_jtbl_meta: bool, jtbl_map: XaiJtblMap, seen_jtbls: XaiStrSet, steps: i64, eq_m: HashMap<Val, Val>) -> Val {
    if wl.is_none() {
        if al_truthy(has_jtbl_meta) {
            let uerr = xav_amir_check_unreached_jtbls(map_keys(jtbl_map), seen_jtbls, fn_name);
            if uerr.is_none() {
                (true, "OK")
            } else {
                (None, uerr)
            }
        } else {
            (true, "OK")
        }
    } else if (steps <= 0) {
        (None, concat(fn_name, ": AIR MIR CFG verifier exceeded iteration bound"))
    } else {
        let b = head(wl);
        let rem = tail(wl);
        let br = bmap.get(b);
        let s = nth(0, br);
        let e = nth(1, br);
        let (succs, is_jtbl, fall_err, disp_tlbl) = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map);
        if (!fall_err.is_none()) {
            (None, fall_err)
        } else {
            let seen2 = (if disp_tlbl.is_none() { seen_jtbls } else { map_put(seen_jtbls, disp_tlbl, true) });
            let (ok_b, out_st, cedges, err_b) = xav_amir_exec_blk(s, e, imap, in_states.get(b), fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, code_lbls, None, None, 0, 0, 0, None);
            if ok_b.is_none() {
                (None, err_b)
            } else {
                let (fx_blk, fx_mask, z_blk, z_mask) = {
    let pre = eq_m.get(b);
    let (gb, gm) = xav_fx_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (if pairp(pre) { head(pre) } else { None }));
    if (gb >= 0) {
        (gb, gm, -1, 0)
    } else {
        let (ib, im) = xav_impl_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (if pairp(pre) { tail(pre) } else { None }));
        let (zb, zm) = xav_zero_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (if pairp(pre) { head(pre) } else { None }));
        if (ib >= 0) {
            (ib, im, zb, zm)
        } else {
            (zb, zm, -1, 0)
        }
    }
};
                let catch_fall_p = xav_amir_fallthrough_catch_ptr_p(imap, s, e);
                let mv_fall_p = xav_amir_fallthrough_mv_marker_p(imap, s, e, l2b, al_wrap((b + 1)));
                let fx_slot = (if (fx_blk < 0) { None } else { xav_fx_guard_slot(imap, s, e) });
                let all_edges = xav_append_fast(xav_amir_make_edges_fx(succs, out_st, al_wrap((b + 1)), fx_blk, fx_mask, fx_slot, z_blk, z_mask, catch_fall_p, mv_fall_p, None), cedges);
                let (ok_p, is2, wl2, err_p) = xav_amir_prop_edges(all_edges, in_states, rem, fn_name);
                if ok_p.is_none() {
                    (None, err_p)
                } else {
                    xav_amir_wl_loop(wl2, nb, bmap, imap, llist, l2b, is2, fn_name, meta_ngc, rt_tbls, code_lbls, has_jtbl_meta, jtbl_map, seen2, al_wrap((steps - 1)), eq_m)
                }
            }
        }
    }
}

/// Check entry stack guard covering `min-frame` bytes: fast 3-instruction `gs:[504]` guard for frames <= 4096 B,
/// or the 7-instruction frame-sized guard (or 4-instruction huge-frame trap) with verified size and skip target.
pub fn xav_amir_has_guard_p(insts: Vec<Val>, min_frame: Val) -> bool {
    if insts.is_none() {
        None
    } else if (pairp(tail(insts)) &&
        pairp(tail(tail(insts))) &&
        (head(insts) == vec![70, 11, 504]) &&
        (((min_frame <= 4096) &&
                (nth(1, insts) == vec![22, 4, 11]) &&
                (nth(2, insts) == vec![5, "be", "rt_sb_stack_err"])) ||
            ((nth(1, insts) == vec![28, 11, 11]) &&
                pairp(nth(2, insts)) &&
                (head(nth(2, insts)) == 5) &&
                (nth(1, nth(2, insts)) == "e") &&
                pairp(tail(tail(tail(insts)))) &&
                al_truthy({
                    let lok = nth(2, nth(2, insts));
                    let r3 = tail(tail(tail(insts)));
                    if ((head(r3) == vec![7, "rt_sb_stack_err"]) && pairp(tail(r3)) && (nth(1, r3) == vec![0, lok])) {
                        true
                    } else {
                        if pairp(tail(r3)) {
                            if pairp(tail(tail(r3))) {
                                if pairp(tail(tail(tail(r3)))) {
                                    if pairp(tail(tail(tail(tail(r3))))) {
                                        if pairp(head(r3)) {
                                            if (head(head(r3)) == 11) {
                                                if (nth(1, head(r3)) == 11) {
                                                    if al_truthy({
                                                            let imm = nth(2, head(r3));
                                                            (numberp(imm) && ((!f64p(imm)) && ((imm > 4096) && (imm >= min_frame))))
                                                        }) {
                                                        (
                                                            (nth(1, r3) == vec![5, "b", "rt_sb_stack_err"]) &&
                                                            (
                                                                (nth(2, r3) == vec![22, 4, 11]) &&
                                                                ((nth(3, r3) == vec![5, "be", "rt_sb_stack_err"]) && (nth(4, r3) == vec![0, lok]))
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
                            }
                        } else {
                            None
                        }
                    }
                })))) {
        true
    } else {
        xav_amir_has_guard_p(tail(insts), min_frame)
    }
}

/// Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts [jtbls])
pub fn xav_amir_verify_fn(fent: Val, fn_entries: XaiStrSet, rt_tbls: Vec<Val>, code_lbls: XaiStrSet) -> Val {
    let flen = (if pairp(fent) { xav_list_len(fent) } else { -1 });
    if (!((flen == 5) || (flen == 6))) {
        (None, "malformed AIR MIR function entry", 0)
    } else {
        let fn_name = (nth(0, fent)).to_string();
        let meta_ngc = nth(1, fent);
        let tot_bytes = nth(2, fent);
        let noguard_p = nth(3, fent);
        let insts = nth(4, fent);
        let has_jtbl_meta = (flen == 6);
        let req_frame = if (numberp(tot_bytes) && (!f64p(tot_bytes)) && (tot_bytes > 0)) {
            (tot_bytes + 16)
        } else {
            0
        };
        if (insts.is_none() ||
            (xav_list_len(insts) < 1) ||
            (!pairp(head(insts))) ||
            (!(head(head(insts)) == 0))) {
            (None, concat(fn_name, ": AIR MIR function must start with (0 fn-lbl)"), 0)
        } else if (noguard_p.is_none() && (!(al_truthy(xav_amir_has_guard_p(insts, req_frame))))) {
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
                if al_truthy(has_jtbl_meta) {
                    let (jok, jerr, jtbl_map, claimed) = xav_amir_build_jtbl_map(nth(5, fent), l2b, fn_name, HashMap::new(), HashMap::new());
                    if jok.is_none() {
                        (None, jerr, n)
                    } else {
                        let cerr = xav_amir_check_unclaimed_jtbl_lbls(llist, claimed, fn_name);
                        if (!cerr.is_none()) {
                            (None, cerr, n)
                        } else {
                            let (ok, msg) = xav_amir_wl_loop(vec![0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, code_lbls, true, jtbl_map, HashMap::new(), 40000, xav_amir_copy_eq(n, nb, bmap, imap, llist, l2b, fn_name, true, jtbl_map));
                            if al_truthy(ok) {
                                (true, "OK", n)
                            } else {
                                (None, msg, n)
                            }
                        }
                    }
                } else {
                    let (ok, msg) = xav_amir_wl_loop(vec![0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, code_lbls, None, HashMap::new(), HashMap::new(), 40000, xav_amir_copy_eq(n, nb, bmap, imap, llist, l2b, fn_name, None, HashMap::new()));
                    if al_truthy(ok) {
                        (true, "OK", n)
                    } else {
                        (None, msg, n)
                    }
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

/// Analysis 0 (shape): every IR instruction must be a proper list headed by a fixnum opcode in 0..MAX-OP (179 for
/// AIR MIR). Checked before the label/CFG pre-passes read any operand, so a malformed dump (empty instruction,
/// non-numeric or BigInt opcode, vector, dotted stream) is rejected with a diagnostic instead of crashing.
pub fn xav_ir_shape_err(insts: Val, idx: i64, what: String, max_op: i64) -> Val {
    if insts.is_none() {
        None
    } else if (!pairp(insts)) {
        concat(what, ": instruction stream is not a proper list")
    } else if al_truthy({
        let ins = head(insts);
        (!(pairp(ins) &&
            (xav_list_len(ins) > 0) &&
            numberp(head(ins)) &&
            (head(ins) >= 0) &&
            (head(ins) <= max_op)))
    }) {
        concat(what, "@", idx.to_string(), ": malformed IR instruction (expected a proper list headed by an opcode 0..", max_op.to_string(), "): ", head(insts).to_string())
    } else {
        xav_ir_shape_err(tail(insts), al_wrap((idx + 1)), what, max_op)
    }
}

/// True when `xs` is a proper list of label strings.
pub fn xav_amir_jtbl_strs_ok_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if (!stringp(head(xs))) {
        None
    } else {
        xav_amir_jtbl_strs_ok_p(tail(xs))
    }
}

/// Structural check of the optional 6th element `(jtbls)` on an AIR MIR function entry: nil or a proper list of
/// `(jtbl-lbl tgt1 ...)` entries where `jtbl-lbl` starts with `xjtbl_` and every target is a string.
pub fn xav_amir_jtbls_shape_err(jtbls: Val, fn_name: String) -> Val {
    if jtbls.is_none() {
        None
    } else if (!pairp(jtbls)) {
        concat(fn_name, ": malformed AIR MIR jump-table metadata (expected proper list)")
    } else {
        let jt = head(jtbls);
        if (pairp(jt) &&
            (xav_list_len(jt) >= 2) &&
            stringp(head(jt)) &&
            al_truthy(xav_str_starts_with_p(head(jt), "xjtbl_")) &&
            al_truthy(xav_amir_jtbl_strs_ok_p(tail(jt)))) {
            xav_amir_jtbls_shape_err(tail(jtbls), fn_name)
        } else {
            concat(fn_name, ": malformed AIR MIR jump-table entry: ", jt.to_string())
        }
    }
}

/// AIR MIR analogue of xav-ir-shape-err over every 5- or 6-element function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`:
/// nil, or a diagnostic for a meta-ngc outside 0..2147483647, malformed jump-table metadata, or the first malformed
/// instruction (opcodes in 0..179), so a BigInt/string field can never reach the fixnum-only pre-passes or step pass.
pub fn xav_amir_shape_err(fents: Val) -> Val {
    if (!pairp(fents)) {
        None
    } else {
        let fe = head(fents);
        let flen = (if pairp(fe) { xav_list_len(fe) } else { -1 });
        let ok_ent = ((flen == 5) || (flen == 6));
        let ngc = (if al_truthy(ok_ent) { nth(1, fe) } else { 0 });
        let e = (if (!al_truthy(ok_ent)) { None } else { (if (!(numberp(ngc) && (ngc >= 0) && (ngc <= 2147483647))) { concat((nth(0, fe)).to_string(), ": malformed AIR MIR function entry (meta-ngc must be an integer 0..2147483647): ", ngc.to_string()) } else { {
            let ie = xav_ir_shape_err(nth(4, fe), 0, (nth(0, fe)).to_string(), 179);
            if (!ie.is_none()) {
                ie
            } else if (flen == 6) {
                xav_amir_jtbls_shape_err(nth(5, fe), (nth(0, fe)).to_string())
            } else {
                None
            }
        } }) });
        if e.is_none() {
            xav_amir_shape_err(tail(fents))
        } else {
            e
        }
    }
}

/// Structural pre-check of an (xa-air-mir-dump mode air-h air-l mir-fns) form before any pass reads it: nil, or the
/// diagnostic for a wrong element count or a malformed MIR function entry / instruction stream (xav-amir-shape-err).
pub fn xav_amir_dump_shape_err(form: Val) -> Val {
    if (!(xav_list_len(form) == 5)) {
        "malformed xa-air-mir-dump (expected 5 elements)"
    } else if ((nth(2, form)).is_none() && (nth(3, form)).is_none() && (nth(4, form)).is_none()) {
        "empty xa-air-mir-dump (no AIR or MIR input)"
    } else {
        let e = xav_amir_shape_err(nth(4, form));
        if e.is_none() {
            None
        } else {
            concat("[", (nth(1, form)).to_string(), " MIR] ", e)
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
        let serr = xav_amir_dump_shape_err(form);
        if (!serr.is_none()) {
            (None, serr, 0, 0, 0)
        } else {
            let mode = nth(1, form);
            let hmod = nth(2, form);
            let lmod = nth(3, form);
            let mir_fns = nth(4, form);
            let (ok_h, msg_h, nf_h) = if hmod.is_none() {
    (true, "OK", 0)
} else {
    xav_air_verify_mod_opts(hmod, mir_fns.is_none())
};
            if ok_h.is_none() {
                (None, concat("[", mode.to_string(), " AIR-H] ", msg_h), 0, 0, 0)
            } else {
                let (ok_l, msg_l, nf_l) = if lmod.is_none() {
    (true, "OK", 0)
} else {
    xav_air_verify_mod_opts(lmod, mir_fns.is_none())
};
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

/// Read, parse (builtin native reader under xa-try), and verify an `.airdump` S-expression file using pre-built
/// runtime tables (trailing forms are rejected rather than silently left unverified).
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
            let pr = xa_try(
                (|| {
                    parse_lisp(al_at(rf, 1))
                })
            );
            if (!(vecp(pr) && al_eq(al_at(pr, 0), sym("ok")))) {
                (None, concat("AIR parse error in ", air_path, ": ", (al_at(pr, 1)).to_string()), 0, 0, 0)
            } else {
                let forms = al_at(pr, 1);
                if forms.is_none() {
                    (None, concat("empty AIR file: ", air_path), 0, 0, 0)
                } else if (!tail(forms).is_none()) {
                    (None, concat("unexpected top-level forms after the AIR dump in ", air_path), 0, 0, 0)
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

/// Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts)))
// macro
pub fn xav_amir_neg(name: Val, fn_lbl: Val, meta_ngc: Val, noguard: Val, insts: Val) -> Val {
    vec![sym("cons"), name, vec![sym("list"), vec![sym("quote"), sym("xa-air-mir-dump")], "neg", None, None, vec![sym("list"), vec![sym("list"), fn_lbl, meta_ngc, 80, noguard, vec![sym("list"), unquote_splicing(insts)]]]]]
}

/// Helper for AIR negative MIR cases carrying explicit 6th-element jump-table target metadata.
// macro
pub fn xav_amir_neg_jtbl(name: Val, fn_lbl: Val, meta_ngc: Val, noguard: Val, jtbls: Val, insts: Val) -> Val {
    vec![sym("cons"), name, vec![sym("list"), vec![sym("quote"), sym("xa-air-mir-dump")], "neg", None, None, vec![sym("list"), vec![sym("list"), fn_lbl, meta_ngc, 80, noguard, vec![sym("list"), unquote_splicing(insts)], jtbls]]]]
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
        xav_amir_neg("air-mir-neg-launder-or-fx-nil", "xfn_aneg24b", 2, true, vec![0, "xfn_aneg24b"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 8], vec![4, 1, 7], vec![25, 0, 1], vec![4, 11, 1], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-launder-lea-fx-disp", "xfn_aneg24c", 2, true, vec![0, "xfn_aneg24c"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 8], vec![14, 0, 0, 3], vec![4, 11, 1], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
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
        xav_amir_neg("air-mir-neg-n22-mv-cmov-raw-launder", "xfn_aneg68", 3, true, vec![0, "xfn_aneg68"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![15, 0, ".Lh59"], vec![7, ".Lend59"], vec![0, ".Lh59"], vec![70, 11, 224], vec![22, 11, 4], vec![5, "ne", ".Lend59"], vec![70, 11, 216], vec![4, 2, 1], vec![4, 0, 7], vec![10, 11, 1], vec![76, "le", 2, 0], vec![1, 3, 2], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![0, ".Lend59"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-own-arm-raw", "xfn_aneg69", 2, true, vec![vec!["xjtbl_3", "xjtd_1", "xjta_2"], vec!["xjtbl_6", "xjtd_4", "xjta_5"]], vec![0, "xfn_aneg69"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 0], vec![15, 11, "xjtbl_3"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjtd_1"], vec![7, ".Lj69"], vec![0, "xjta_2"], vec![7, ".Lj69"], vec![0, ".Lj69"], vec![4, 0, 13], vec![15, 11, "xjtbl_6"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjtd_4"], vec![7, ".Le69"], vec![0, "xjta_5"], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![7, ".Le69"], vec![0, ".Le69"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-alias-raw", "xfn_aneg70", 2, true, vec![vec!["xjtbl_4", "xjtd_2", "xjta_3", "xjta_b_1"]], vec![0, "xfn_aneg70"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 0], vec![15, 11, "xjtbl_4"], vec![44, 11, 11, 0], vec![4, 0, 13], vec![60, 11], vec![0, "xjtd_2"], vec![7, ".Le70"], vec![0, "xjta_3"], vec![7, ".Le70"], vec![0, "xjta_b_1"], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![7, ".Le70"], vec![0, ".Le70"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        cons(
            "air-mir-neg-cond-tail-framed",
            vec![
                sym("xa-air-mir-dump"),
                "neg",
                None,
                None,
                vec![
                    vec!["xfn_actgt71", 0, 80, true, vec![vec![0, "xfn_actgt71"], vec![4, 0, 8], vec![21]]],
                    vec![
                        "xfn_aneg71",
                        3,
                        80,
                        true,
                        vec![
                            vec![0, "xfn_aneg71"],
                            vec![18, 5],
                            vec![1, 5, 4],
                            vec![20, 3],
                            vec![18, 3],
                            vec![18, 14],
                            vec![18, 15],
                            vec![13, 7, 7],
                            vec![5, "e", "xfn_actgt71"],
                            vec![2, 15, 5, -32],
                            vec![2, 14, 5, -24],
                            vec![2, 3, 5, -16],
                            vec![1, 4, 5],
                            vec![19, 5],
                            vec![21]
                        ]
                    ]
                ]
            ]
        ),
        cons(
            "air-mir-neg-cond-tail-rbp-saved",
            vec![
                sym("xa-air-mir-dump"),
                "neg",
                None,
                None,
                vec![
                    vec!["xfn_actgt72", 0, 80, true, vec![vec![0, "xfn_actgt72"], vec![4, 0, 8], vec![21]]],
                    vec![
                        "xfn_aneg72",
                        0,
                        80,
                        true,
                        vec![
                            vec![0, "xfn_aneg72"],
                            vec![18, 5],
                            vec![13, 7, 7],
                            vec![5, "e", "xfn_actgt72"],
                            vec![19, 5],
                            vec![4, 0, 8],
                            vec![21]
                        ]
                    ]
                ]
            ]
        ),
        cons(
            "air-mir-neg-cond-tail-dirty-rbx",
            vec![
                sym("xa-air-mir-dump"),
                "neg",
                None,
                None,
                vec![
                    vec!["xfn_actgt73", 0, 80, true, vec![vec![0, "xfn_actgt73"], vec![4, 0, 8], vec![21]]],
                    vec![
                        "xfn_aneg73",
                        1,
                        80,
                        true,
                        vec![
                            vec![0, "xfn_aneg73"],
                            vec![18, 5],
                            vec![1, 5, 4],
                            vec![20, 1],
                            vec![18, 3],
                            vec![12, 4, 64],
                            vec![4, 3, 16],
                            vec![1, 4, 5],
                            vec![19, 5],
                            vec![13, 7, 7],
                            vec![5, "e", "xfn_actgt73"],
                            vec![4, 0, 8],
                            vec![21]
                        ]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-cond-tail-not-entry", "xfn_aneg74", 0, true, vec![0, "xfn_aneg74"], vec![13, 7, 7], vec![5, "e", "xfn_nowhere74"], vec![4, 0, 8], vec![21]),
        xav_amir_neg("air-mir-neg-funcall-mv-unclamped-rdx", "xfn_aneg75", 4, true, vec![0, "xfn_aneg75"], vec![18, 5], vec![1, 5, 4], vec![20, 4], vec![18, 3], vec![18, 14], vec![18, 15], vec![20, 7], vec![4, 7, 8], vec![14, 6, 5, -40], vec![9, "rt_b_funcall"], vec![3, 5, -40, 2], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp0-launder", "xfn_aneg76", 2, true, vec![0, "xfn_aneg76"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 11, 5, 0], vec![14, 11, 11, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-tls16-launder", "xfn_aneg77", 2, true, vec![0, "xfn_aneg77"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![70, 11, 16], vec![14, 11, 11, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-uninit-launder", "xfn_aneg78", 2, true, vec![0, "xfn_aneg78"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 11, 5, -40], vec![14, 11, 11, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-hdr-word-launder", "xfn_aneg79", 2, true, vec![0, "xfn_aneg79"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 7, -5], vec![14, 11, 0, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-retaddr-gc-slot", "xfn_aneg80", 2, true, vec![0, "xfn_aneg80"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 5, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-sib-frame-retaddr", "xfn_aneg81", 2, true, vec![0, "xfn_aneg81"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 1], vec![44, 0, 5, 1], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-hdr-gc-slot", "xfn_aneg82", 2, true, vec![0, "xfn_aneg82"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 7, -5], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-pop-uninit", "xfn_aneg83", 2, true, vec![0, "xfn_aneg83"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![19, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-shape-bigint-opcode", "xfn_aneg84", 0, true, vec![0, "xfn_aneg84"], vec![bigint("99999999999999999999999999999999"), 1], vec![21]),
        xav_amir_neg("air-mir-neg-shape-bigint-meta-ngc", "xfn_aneg85", bigint("99999999999999999999999999999999"), true, vec![0, "xfn_aneg85"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 7, 8], vec![4, 6, 7], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-jtbl-nometa-unnumbered-arm", "xfn_aneg86", 2, true, vec![0, "xfn_aneg86"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 13], vec![15, 11, "xjtbl_3"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjta_2"], vec![7, ".Le86"], vec![0, "xjta_5"], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![7, ".Le86"], vec![0, ".Le86"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-jtbl-nometa-cross-table", "xfn_aneg87", 2, true, vec![0, "xfn_aneg87"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 13], vec![15, 11, "xjtbl_3"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjta_2"], vec![7, ".Lj87"], vec![0, ".Lj87"], vec![4, 0, 8], vec![15, 11, "xjtbl_6"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjta_5"], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![7, ".Le87"], vec![0, ".Le87"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-unaccounted-arm", "xfn_aneg88", 2, true, vec![vec!["xjtbl_3", "xjta_2"]], vec![0, "xfn_aneg88"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 13], vec![15, 11, "xjtbl_3"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjta_2"], vec![7, ".Le88"], vec![0, "xjta_5"], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![7, ".Le88"], vec![0, ".Le88"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-missing-table", "xfn_aneg89", 2, true, None, vec![0, "xfn_aneg89"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 8], vec![15, 11, "xjtbl_3"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjta_2"], vec![7, ".Le89"], vec![0, ".Le89"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-unreached-table", "xfn_aneg90", 2, true, vec![vec!["xjtbl_3", "xjta_2"], vec!["xjtbl_99", "xjta_5"]], vec![0, "xfn_aneg90"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 13], vec![15, 11, "xjtbl_3"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjta_2"], vec![7, ".Le90"], vec![0, "xjta_5"], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![7, ".Le90"], vec![0, ".Le90"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-unknown-target", "xfn_aneg91", 2, true, vec![vec!["xjtbl_3", "xjta_2", "xjta_999"]], vec![0, "xfn_aneg91"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 8], vec![15, 11, "xjtbl_3"], vec![44, 11, 11, 0], vec![60, 11], vec![0, "xjta_2"], vec![7, ".Le91"], vec![0, ".Le91"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-imul-mov-imm-param", "xfn_aneg92", 2, true, vec![0, "xfn_aneg92"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 3], vec![37, 7, 1], vec![3, 5, -24, 7], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-imul-mov-imm-any", "xfn_aneg93b", 2, true, vec![0, "xfn_aneg93b"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 7, 6, 0], vec![4, 1, 3], vec![37, 7, 1], vec![3, 5, -24, 7], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-imul-mov-imm-bigint-odd", "xfn_aneg93", 2, true, vec![0, "xfn_aneg93"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 4611686018427387905], vec![37, 7, 1], vec![3, 5, -24, 7], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-tc-unaligned-233", "xfn_aneg94", 2, true, vec![0, "xfn_aneg94"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![70, 0, 233], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-tc-unaligned-260-launder", "xfn_aneg95", 2, true, vec![0, "xfn_aneg95"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![70, 11, 260], vec![14, 11, 11, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-overlap-launder", "xfn_aneg96", 2, true, vec![0, "xfn_aneg96"], vec![18, 0], vec![2, 11, 4, 1], vec![14, 11, 11, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![19, 1], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-overlap-direct", "xfn_aneg97", 2, true, vec![0, "xfn_aneg97"], vec![18, 0], vec![2, 0, 4, 1], vec![19, 1], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-copy-retaddr", "xfn_aneg98", 2, true, vec![0, "xfn_aneg98"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![2, 0, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-lea-retaddr", "xfn_aneg99", 2, true, vec![0, "xfn_aneg99"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![14, 0, 5, 8], vec![2, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-add-retaddr", "xfn_aneg100", 2, true, vec![0, "xfn_aneg100"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![11, 0, 8], vec![2, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-sub-retaddr", "xfn_aneg101", 2, true, vec![0, "xfn_aneg101"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![12, 0, -8], vec![2, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-copy", "xfn_aneg102", 2, true, vec![0, "xfn_aneg102"], vec![1, 0, 4], vec![2, 0, 0, 0], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-copy-launder", "xfn_aneg103", 2, true, vec![0, "xfn_aneg103"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 11, 5], vec![2, 11, 11, 8], vec![14, 11, 11, -1], vec![2, 0, 11, 0], vec![35, 0, 8], vec![12, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rsp-copy-across-frame", "xfn_aneg104", 2, true, vec![0, "xfn_aneg104"], vec![1, 0, 4], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-chain-saved-rbp", "xfn_aneg105", 2, true, vec![0, "xfn_aneg105"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![1, 1, 0], vec![2, 0, 1, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-cmov-copy", "xfn_aneg106", 2, true, vec![0, "xfn_aneg106"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![13, 7, 7], vec![76, "e", 0, 5], vec![2, 0, 0, 8], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-add-rr", "xfn_aneg107", 2, true, vec![0, "xfn_aneg107"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![23, 0, 7], vec![2, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-and-raw", "xfn_aneg108", 2, true, vec![0, "xfn_aneg108"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![31, 0, -8], vec![2, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-rbp-lea-sib", "xfn_aneg109", 2, true, vec![0, "xfn_aneg109"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![148, 0, 5, 7, 3, 0], vec![2, 0, 0, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-unaligned", "xfn_aneg110", 2, true, vec![0, "xfn_aneg110"], vec![18, 0], vec![18, 0], vec![2, 0, 4, 1], vec![19, 1], vec![19, 1], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-deep-movsd-reload", "xfn_aneg112", 2, true, vec![0, "xfn_aneg112"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 512], vec![4, 0, 8], vec![3, 5, -424, 0], vec![92, 0, 0], vec![96, 5, -424, 0], vec![2, 0, 5, -424], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-deep-partial-reload", "xfn_aneg113", 2, true, vec![0, "xfn_aneg113"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 512], vec![4, 0, 8], vec![3, 5, -424, 0], vec![4, 1, 12345], vec![136, 5, -424, 1], vec![2, 0, 5, -424], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-misaligned-load-launder", "xfn_aneg114", 2, true, vec![0, "xfn_aneg114"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 12345], vec![3, 5, -56, 1], vec![3, 5, -64, 1], vec![2, 0, 5, -60], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-xchg-dest-launder", "xfn_aneg115", 2, true, vec![0, "xfn_aneg115"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 12345], vec![3, 5, -56, 1], vec![4, 2, 8], vec![73, 5, -56, 2], vec![3, 5, -24, 2], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-xadd-dest-launder", "xfn_aneg116", 2, true, vec![0, "xfn_aneg116"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 12345], vec![3, 5, -56, 1], vec![4, 2, 8], vec![72, 5, -56, 2], vec![3, 5, -24, 2], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-cmpxchg-dest-launder", "xfn_aneg117", 2, true, vec![0, "xfn_aneg117"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 12345], vec![3, 5, -56, 1], vec![4, 0, 8], vec![4, 2, 16], vec![74, 5, -56, 2], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-xchg-read-never-written", "xfn_aneg118", 4, true, vec![0, "xfn_aneg118"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 1, 8], vec![73, 5, -40, 1], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-xchg-read-partial-uninit", "xfn_aneg119", 4, true, vec![0, "xfn_aneg119"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 1, 12345], vec![136, 5, -40, 1], vec![4, 1, 8], vec![73, 5, -40, 1], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-count-word-launder", "xfn_aneg120", 2, true, vec![0, "xfn_aneg120"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 2, 5, -8], vec![3, 5, -24, 2], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-uninit-gc-load-launder", "xfn_aneg121", 3, true, vec![0, "xfn_aneg121"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 2, 5, -32], vec![4, 0, 7], vec![3, 5, -32, 0], vec![3, 5, -24, 2], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-uninit-gc-xchg-launder", "xfn_aneg122", 3, true, vec![0, "xfn_aneg122"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 1, 8], vec![73, 5, -32, 1], vec![4, 0, 7], vec![3, 5, -32, 0], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-unframed-saved-rbp-launder", "xfn_aneg126", 2, true, vec![0, "xfn_aneg126"], vec![18, 5], vec![2, 10, 4, 0], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 10], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-unframed-stack-launder", "xfn_aneg127", 2, true, vec![0, "xfn_aneg127"], vec![12, 4, 16], vec![4, 1, 12345], vec![3, 4, 0, 1], vec![2, 10, 4, 0], vec![11, 4, 16], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 10], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-unframed-push-pop-raw", "xfn_aneg128", 2, true, vec![0, "xfn_aneg128"], vec![4, 1, 12345], vec![18, 1], vec![19, 2], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 2], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-pop-uninit", "xfn_aneg129", 4, true, vec![0, "xfn_aneg129"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 8], vec![19, 2], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-gcd-lea-rsp-outside-window", "xfn_aneg130", 4, true, vec![0, "xfn_aneg130"], vec![18, 5], vec![1, 5, 4], vec![20, 3], vec![18, 3], vec![18, 14], vec![18, 15], vec![12, 4, 16], vec![4, 0, 7], vec![3, 5, -40, 0], vec![14, 7, 4, 8], vec![2, 15, 5, -32], vec![2, 14, 5, -24], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-xgetbv-launder", "xfn_aneg131", 2, true, vec![0, "xfn_aneg131"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![104], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-cpuid-launder", "xfn_aneg132", 2, true, vec![0, "xfn_aneg132"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 0], vec![103], vec![3, 5, -24, 2], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rdtsc-launder", "xfn_aneg133", 2, true, vec![0, "xfn_aneg133"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![68], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-pop-rbp-launder", "xfn_aneg134", 2, true, vec![0, "xfn_aneg134"], vec![18, 5], vec![1, 5, 4], vec![1, 4, 5], vec![19, 5], vec![1, 10, 5], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 10], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-unframed-caller-arg-launder", "xfn_aneg135", 2, true, vec![0, "xfn_aneg135"], vec![2, 10, 4, 8], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -24, 10], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-vk-other-reg", "xfn_aneg123", 2, true, vec![0, "xfn_aneg123"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![4, 11, 3], vec![37, 0, 11], vec![13, 1, 7], vec![5, "ne", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-lea-rip-base-overwritten", "xfn_aneg124", 2, true, vec![0, "xfn_aneg124"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![15, 1, "xstr_pos2"], vec![4, 1, 328], vec![14, 6, 1, 2], vec![3, 5, -24, 6], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-copy-eq-one-pred", "xfn_aneg125", 2, true, vec![0, "xfn_aneg125"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 2, 7], vec![4, 11, 3], vec![37, 2, 11], vec![10, 6, 0], vec![5, "e", 1], vec![1, 0, 2], vec![7, 2], vec![0, 1], vec![1, 0, 1], vec![0, 2], vec![13, 2, 7], vec![5, "ne", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-slot-overwritten-raw", "xfn_aneg126", 2, true, vec![0, "xfn_aneg126"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 2, 7], vec![4, 11, 3], vec![37, 2, 11], vec![13, 2, 7], vec![5, "ne", 9], vec![3, 5, -56, 2], vec![1, 1, 7], vec![4, 11, 3], vec![37, 1, 11], vec![3, 5, -56, 1], vec![9, "rt_b_cons"], vec![2, 0, 5, -56], vec![4, 11, 4], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-slot-merge-tagged", "xfn_aneg127", 2, true, vec![0, "xfn_aneg127"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 2, 7], vec![4, 11, 3], vec![37, 2, 11], vec![13, 2, 7], vec![5, "ne", 9], vec![10, 6, 0], vec![5, "e", 1], vec![3, 5, -56, 2], vec![7, 2], vec![0, 1], vec![3, 5, -56, 7], vec![0, 2], vec![2, 0, 5, -56], vec![4, 11, 4], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-slot-other-slot", "xfn_aneg128", 2, true, vec![0, "xfn_aneg128"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -56, 7], vec![2, 1, 5, -64], vec![13, 1, 7], vec![5, "ne", 9], vec![2, 0, 5, -56], vec![4, 11, 4], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-flag-polarity", "xfn_aneg129", 2, true, vec![0, "xfn_aneg129"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![1, 1, 0], vec![31, 1, 7], vec![140, "e", 2], vec![141, 2], vec![10, 6, 0], vec![5, "e", 1], vec![4, 1, 5], vec![7, 2], vec![0, 1], vec![4, 8, 9], vec![0, 2], vec![28, 2, 2], vec![5, "ne", 9], vec![4, 11, 3], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-flag-witness-killed", "xfn_aneg130", 2, true, vec![0, "xfn_aneg130"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![1, 1, 0], vec![31, 1, 7], vec![140, "e", 2], vec![141, 2], vec![10, 6, 0], vec![5, "e", 1], vec![4, 1, 5], vec![7, 2], vec![0, 1], vec![1, 0, 6], vec![0, 2], vec![28, 2, 2], vec![5, "e", 9], vec![4, 11, 3], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-flag-sete-ne", "xfn_aneg131", 2, true, vec![0, "xfn_aneg131"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![1, 1, 0], vec![31, 1, 7], vec![140, "ne", 2], vec![141, 2], vec![10, 6, 0], vec![5, "e", 1], vec![4, 1, 5], vec![7, 2], vec![0, 1], vec![4, 8, 9], vec![0, 2], vec![28, 2, 2], vec![5, "e", 9], vec![4, 11, 3], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-flag-redefined", "xfn_aneg132", 2, true, vec![0, "xfn_aneg132"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![1, 1, 0], vec![31, 1, 7], vec![140, "e", 2], vec![141, 2], vec![10, 6, 0], vec![5, "e", 1], vec![4, 1, 5], vec![7, 2], vec![0, 1], vec![4, 2, 1], vec![0, 2], vec![28, 2, 2], vec![5, "e", 9], vec![4, 11, 3], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        cons(
            "air-mir-neg-empty-air-with-mir",
            vec![
                sym("xa-air-mir-dump"),
                "neg",
                vec![sym("air-module"), sym("m")],
                None,
                vec![
                    vec![
                        "xfn_aneg133",
                        2,
                        80,
                        true,
                        vec![
                            vec![0, "xfn_aneg133"],
                            vec![18, 5],
                            vec![1, 5, 4],
                            vec![20, 2],
                            vec![18, 3],
                            vec![20, 7],
                            vec![12, 4, 64],
                            vec![9, "rt_b_cons"],
                            vec![2, 3, 5, -16],
                            vec![1, 4, 5],
                            vec![19, 5],
                            vec![21]
                        ]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-fx-guard-rbp-copy", "xfn_aneg134", 2, true, vec![0, "xfn_aneg134"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![13, 0, 7], vec![5, "ne", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-alloc-copy", "xfn_aneg135", 2, true, vec![0, "xfn_aneg135"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 12], vec![13, 0, 7], vec![5, "ne", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-slot-rbp-copy", "xfn_aneg136", 2, true, vec![0, "xfn_aneg136"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![13, 0, 7], vec![5, "ne", 9], vec![3, 5, -56, 0], vec![2, 1, 5, -56], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-slot-raw-slot", "xfn_aneg137", 2, true, vec![0, "xfn_aneg137"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 1, 7], vec![4, 11, 3], vec![37, 1, 11], vec![3, 5, -56, 1], vec![2, 1, 5, -56], vec![13, 1, 7], vec![5, "ne", 9], vec![2, 0, 5, -56], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-copy-eq-handler-path", "xfn_aneg138", 2, true, vec![0, "xfn_aneg138"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 2, 7], vec![4, 11, 3], vec![37, 2, 11], vec![15, 1, 77], vec![1, 0, 2], vec![7, 2], vec![0, 77], vec![4, 11, 3], vec![37, 0, 11], vec![7, 2], vec![0, 2], vec![13, 2, 7], vec![5, "ne", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-flag-handler-path", "xfn_aneg139", 2, true, vec![0, "xfn_aneg139"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![1, 1, 0], vec![31, 1, 7], vec![140, "e", 2], vec![141, 2], vec![15, 1, 77], vec![7, 2], vec![0, 77], vec![4, 11, 3], vec![37, 0, 11], vec![7, 2], vec![0, 2], vec![28, 2, 2], vec![5, "e", 9], vec![4, 11, 3], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-slot-stale-at-handler", "xfn_aneg140", 2, true, vec![0, "xfn_aneg140"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 2, 7], vec![4, 11, 3], vec![37, 2, 11], vec![13, 2, 7], vec![5, "ne", 9], vec![3, 5, -56, 2], vec![15, 1, 77], vec![3, 5, -56, 7], vec![9, "rt_b_cons"], vec![7, 9], vec![0, 77], vec![2, 0, 5, -56], vec![4, 11, 4], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-rbp-imul-launder", "xfn_aneg141", 2, true, vec![0, "xfn_aneg141"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![13, 0, 7], vec![5, "ne", 9], vec![4, 11, 1], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-alloc-imul-launder", "xfn_aneg142", 2, true, vec![0, "xfn_aneg142"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 12], vec![13, 0, 7], vec![5, "ne", 9], vec![4, 11, 1], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-slot-rbp-imul-launder", "xfn_aneg143", 2, true, vec![0, "xfn_aneg143"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![13, 0, 7], vec![5, "ne", 9], vec![4, 11, 1], vec![37, 0, 11], vec![3, 5, -56, 0], vec![2, 1, 5, -56], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-zero-guard-polarity", "xfn_aneg144", 2, true, vec![0, "xfn_aneg144"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![10, 7, 7], vec![140, "e", 0], vec![141, 0], vec![28, 0, 0], vec![5, "e", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-zero-guard-rbp-copy", "xfn_aneg145", 2, true, vec![0, "xfn_aneg145"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 5], vec![28, 0, 0], vec![5, "ne", 9], vec![4, 11, 1], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fixconst-guard-nontag0", "xfn_aneg146", 2, true, vec![0, "xfn_aneg146"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![10, 0, 7], vec![5, "ne", 9], vec![148, 1, 0, 0, 0, 0], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fixconst-guard-polarity", "xfn_aneg147", 2, true, vec![0, "xfn_aneg147"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![10, 0, 64], vec![5, "e", 9], vec![148, 1, 0, 0, 0, 0], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-zero-guard-copy-clobbered", "xfn_aneg148", 2, true, vec![0, "xfn_aneg148"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![4, 0, 7], vec![28, 7, 7], vec![5, "ne", 9], vec![148, 1, 0, 7, 0, 0], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-untag-ptr", "xfn_aneg149", 2, true, vec![0, "xfn_aneg149"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 5, -24], vec![14, 1, 0, -1], vec![13, 1, 7], vec![5, "ne", 9], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![2, 1, 5, -24], vec![2, 2, 1, 8], vec![3, 5, -24, 2], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-fx-guard-untag-imul-launder", "xfn_aneg150", 2, true, vec![0, "xfn_aneg150"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![2, 0, 5, -24], vec![14, 1, 0, -1], vec![13, 1, 7], vec![5, "ne", 9], vec![4, 11, 1], vec![37, 1, 11], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-rdgsbase-launder", "xfn_aneg151", 2, true, vec![0, "xfn_aneg151"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 0], vec![177, 0], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_neg("air-mir-neg-wrgsbase-bad-reg", "xfn_aneg152", 2, true, vec![0, "xfn_aneg152"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![178, 99], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21])
    ]
}

/// Helper for AIR positive MIR cases: a one-function (xa-air-mir-dump "pos" ...) like xav-amir-neg that must verify.
// macro
pub fn xav_amir_pos(name: Val, fn_lbl: Val, meta_ngc: Val, noguard: Val, insts: Val) -> Val {
    vec![sym("cons"), name, vec![sym("list"), vec![sym("quote"), sym("xa-air-mir-dump")], "pos", None, None, vec![sym("list"), vec![sym("list"), fn_lbl, meta_ngc, 80, noguard, vec![sym("list"), unquote_splicing(insts)]]]]]
}

/// Hand-written MIR shapes of compiler output that earlier verifiers falsely rejected (opus-4 R13 `alien-ir-verify
/// --file` triage), each paired with the negative mutants named in its comment so the suite pins both sides.
pub fn xav_air_mir_positive_tests() -> Val {
    vec![
        xav_amir_pos("air-mir-pos-fx-guard-raw-producer", "xfn_apos1", 2, true, vec![0, "xfn_apos1"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![4, 11, 3], vec![37, 0, 11], vec![13, 0, 7], vec![5, "ne", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_pos("air-mir-pos-lea-rip-commuted", "xfn_apos2", 2, true, vec![0, "xfn_apos2"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![15, 1, "xstr_pos2"], vec![4, 2, 328], vec![14, 6, 1, 2], vec![3, 5, -24, 6], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_pos("air-mir-pos-copy-eq-join", "xfn_apos3", 2, true, vec![0, "xfn_apos3"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 2, 7], vec![4, 11, 3], vec![37, 2, 11], vec![10, 6, 0], vec![5, "e", 1], vec![1, 0, 2], vec![7, 2], vec![0, 1], vec![1, 0, 2], vec![0, 2], vec![13, 2, 7], vec![5, "ne", 9], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_pos("air-mir-pos-fx-slot-roundtrip", "xfn_apos4", 2, true, vec![0, "xfn_apos4"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 2, 7], vec![4, 11, 3], vec![37, 2, 11], vec![13, 2, 7], vec![5, "ne", 9], vec![3, 5, -56, 2], vec![9, "rt_b_cons"], vec![2, 0, 5, -56], vec![4, 11, 4], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_pos("air-mir-pos-fx-guard-slot-retest", "xfn_apos5", 2, true, vec![0, "xfn_apos5"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![3, 5, -56, 7], vec![2, 1, 5, -56], vec![13, 1, 7], vec![5, "ne", 9], vec![2, 0, 5, -56], vec![4, 11, 4], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_pos("air-mir-pos-fx-flag-join", "xfn_apos6", 2, true, vec![0, "xfn_apos6"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![1, 0, 7], vec![1, 1, 0], vec![31, 1, 7], vec![140, "e", 2], vec![141, 2], vec![10, 6, 0], vec![5, "e", 1], vec![4, 1, 5], vec![7, 2], vec![0, 1], vec![4, 8, 9], vec![0, 2], vec![28, 2, 2], vec![5, "e", 9], vec![4, 11, 3], vec![37, 0, 11], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        cons(
            "air-mir-pos-empty-dump",
            vec![
                sym("xa-air-mir-dump"),
                "m4b",
                vec![sym("air-module"), sym("m")],
                vec![sym("air-module"), sym("m")],
                None
            ]
        ),
        xav_amir_pos("air-mir-pos-zero-guard-reuse", "xfn_apos8", 2, true, vec![0, "xfn_apos8"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![10, 7, 7], vec![140, "e", 0], vec![141, 0], vec![28, 0, 0], vec![5, "e", 1], vec![7, 9], vec![0, 1], vec![3, 5, -24, 0], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_pos("air-mir-pos-fixconst-guard", "xfn_apos9", 2, true, vec![0, "xfn_apos9"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 0, 7], vec![10, 0, 64], vec![5, "ne", 9], vec![148, 1, 0, 0, 0, 0], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21]),
        xav_amir_pos("air-mir-pos-zero-guard-copy", "xfn_apos10", 2, true, vec![0, "xfn_apos10"], vec![18, 5], vec![1, 5, 4], vec![20, 2], vec![18, 3], vec![20, 7], vec![12, 4, 64], vec![4, 2, 7], vec![1, 0, 2], vec![28, 2, 2], vec![5, "ne", 9], vec![148, 1, 0, 2, 0, 0], vec![3, 5, -24, 1], vec![9, "rt_b_cons"], vec![0, 9], vec![2, 3, 5, -16], vec![1, 4, 5], vec![19, 5], vec![21])
    ]
}

/// Verify every positive MIR fixture, failing on the first false rejection.
pub fn xav_run_air_pos_rt_loop(tests: XaiNegCaseList, rt_tbls: Vec<Val>, verbose: Val, logs_rev: XaiStrList) -> Val {
    if tests.is_none() {
        (true, reverse(logs_rev), None)
    } else {
        let name = head(head(tests));
        let (ok, msg, _af, _mf, _mi) = xav_verify_air_form_rt(tail(head(tests)), rt_tbls);
        if ok.is_none() {
            (None, reverse(logs_rev), concat("AIR positive MIR test falsely rejected: ", name, " (", msg, ")"))
        } else {
            xav_run_air_pos_rt_loop(tail(tests), rt_tbls, verbose, (if al_truthy(verbose) { cons(concat("  [ACCEPT OK] ", name), logs_rev) } else { logs_rev }))
        }
    }
}

/// Expected rejection reason (a substring of the verifier message, with the MIR instruction index) for every negative
/// case, so a fault that is rejected for an unrelated reason (a malformed fixture, a moved check) fails the suite.
pub fn xav_air_neg_expected() -> XaiStrPairList {
    vec![
        cons("air-neg-missing-term", "f/entry: block does not end in a valid terminator"),
        cons("air-neg-mid-block-term", "f/entry: terminator 'ret' in middle of block"),
        cons("air-neg-bad-jump-target", "branch/jump to non-existent block 'nonexistent_blk'"),
        cons("air-neg-bad-br-target", "branch/jump to non-existent block 'missing_else'"),
        cons("air-neg-bad-block-arity", "block arg arity mismatch to 'join' (got 2, want 1)"),
        cons("air-neg-dup-ssa-def", "duplicate SSA definition of 'v0'"),
        cons("air-neg-undef-ssa-use", "use of undefined SSA value 'ghost_var'"),
        cons("air-neg-non-dom-use", "non-dominating SSA use of 'lv'"),
        cons("air-neg-p1-ptr-across-safepoint", "Rule P1 violation: derived ptr 'p' used after safepoint"),
        cons(
            "air-neg-p1-untagged-alloc",
            "Alloc-Init-Tag violation: untagged l.alloc ptr 'p' live at safepoint"
        ),
        cons(
            "air-neg-p1-ptr-passed-to-call",
            "Rule P1 violation: live heap ptr 'p' passed to safepointing call.rt"
        ),
        cons(
            "air-neg-p1-ptr-tailcall",
            "Rule P1 violation: live heap ptr 'p' passed to safepointing tailcall.rt"
        ),
        cons("air-neg-p1-lying-callee-attrs", "Rule P1 violation: derived ptr 'p' used after safepoint"),
        cons("air-mir-neg-fallthrough-eof", "xfn_aneg12@1: control falls off end of function"),
        cons("air-mir-neg-bad-jmp-target", "xfn_aneg13@1: jmp target neither local nor valid fn entry"),
        cons("air-mir-neg-missing-guard", "xfn_aneg14: missing entry stack guard"),
        cons("air-mir-neg-stack-merge", "xfn_aneg15 blk#2: MIR stack depth mismatch at merge"),
        cons(
            "air-mir-neg-r1-raw-gc-slot",
            "xfn_aneg16@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r1-raw-root-reg",
            "xfn_aneg17@7: R1 violation: raw unboxed value in callee-saved GC root reg"
        ),
        cons(
            "air-mir-neg-r2-float-in-gc",
            "xfn_aneg18@8: R2 violation: unboxed float/SIMD write overlaps GC-root slots"
        ),
        cons("air-mir-neg-r3-dirty-rbx", "xfn_aneg19@9: R3 violation: ret with unrestored callee-saved reg"),
        cons("air-mir-neg-r3-write-retaddr", "xfn_aneg20@7: R3/R4 write overlaps protected frame header"),
        cons(
            "air-mir-neg-r4-unframed-gc",
            "xfn_aneg21@2: R4 violation: GC-capable call rt_b_cons without counted frame header"
        ),
        cons("air-mir-neg-r4-nslots-oob", "xfn_aneg22@5: R4 violation: nslots=40 exceeds allocated stack"),
        cons(
            "air-mir-neg-launder-shr8-sub8",
            "xfn_aneg23@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-launder-nil-imul",
            "xfn_aneg24@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-launder-or-fx-nil",
            "xfn_aneg24b@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-launder-lea-fx-disp",
            "xfn_aneg24c@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-jtbl-clobber-spoof",
            "xfn_aneg25@9: R3 violation: indirect tail jmp-r with rsp=-88"
        ),
        cons(
            "air-mir-neg-fx-guard-self-fallthrough",
            "xfn_aneg26@16: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r1-atomic-gc-slot",
            "xfn_aneg27@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-hdr-mask-rbp-launder",
            "xfn_aneg28@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-nongc-call-clobbers-r12b",
            "xfn_aneg29@9: unauthorized write to nursery pointer r12"
        ),
        cons(
            "air-mir-neg-nongc-call-clobbers-amask",
            "xfn_aneg30@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-call-clobbered-rcx-gc-slot",
            "xfn_aneg31@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-lea-neg-r12-rewind", "xfn_aneg32@8: unauthorized write to nursery pointer r12"),
        cons("air-mir-neg-r5-8-add-rsp-smash", "xfn_aneg33@7: invalid add rsp, 88"),
        cons(
            "air-mir-neg-r5-9-corrupt-gc-ptr",
            "xfn_aneg34@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r5-9-codeptr-gc",
            "xfn_aneg35@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-rev-h1-epilogue-add-rsp-rbp", "xfn_aneg36@8: invalid add rsp, 8"),
        cons(
            "air-mir-neg-rev-h1-preframe-pop-rbp",
            "xfn_aneg37@2: R3/R4 violation: pop rises above saved rbp slot"
        ),
        cons(
            "air-mir-neg-rev-h3-and-ri-tag-forge",
            "xfn_aneg38@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-h3-not-r-tag-forge",
            "xfn_aneg39@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-h3-neg-nil-tag-forge",
            "xfn_aneg40@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-h3-lea-sib-nil-forge",
            "xfn_aneg41@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-m2-xstr-code-lbl",
            "xfn_aneg42@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-count-covers-uninit",
            "xfn_aneg43@8: GC slot count 4 covers a raw/uninit slot"
        ),
        cons(
            "air-mir-neg-gcd-count-covers-stale",
            "xfn_aneg44@13: GC slot count 4 covers a raw/uninit slot"
        ),
        cons(
            "air-mir-neg-gcd-count-below-roots",
            "xfn_aneg45@8: GC slot count 2 below the saved callee roots"
        ),
        cons(
            "air-mir-neg-gcd-live-slot-uncounted",
            "xfn_aneg46@15: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-read-never-written",
            "xfn_aneg47@8: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-merge-raw-in-scanned-slot",
            "xfn_aneg48@17: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-staged-outside-window",
            "xfn_aneg49@9: address of GC slot [rbp-40] escapes outside the counted window"
        ),
        cons(
            "air-mir-neg-gcd-count-above-limit",
            "xfn_aneg50@8: GC slot count 55 above the running-count limit 50"
        ),
        cons(
            "air-mir-neg-gcd-stale-movss-launder",
            "xfn_aneg51@17: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-unaligned-movsd-stale",
            "xfn_aneg52@17: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-partial-gpr-below-window",
            "xfn_aneg53@14: GC slot count 5 covers a raw/uninit slot"
        ),
        cons("air-neg-catch-nonhandler", "h.catch.enter target 'hnd' must carry (attrs handler)"),
        cons("air-neg-catch-ptr-param", "block arg arity mismatch to 'hnd' (got 0, want 1)"),
        cons(
            "air-mir-neg-untag-rbp-launder",
            "xfn_aneg55@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-raw-launder",
            "xfn_aneg56@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-fx-launder",
            "xfn_aneg57@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-rbp-copy",
            "xfn_aneg58@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-r13-copy",
            "xfn_aneg59@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-fallthrough",
            "xfn_aneg60@10: unauthorized write to frame pointer rbp"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-no-catch-prov",
            "xfn_aneg61@14: unauthorized write to frame pointer rbp"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-r9-clobbered",
            "xfn_aneg62@17: unauthorized write to frame pointer rbp"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-bad-merge",
            "xfn_aneg63@22: unauthorized write to frame pointer rbp"
        ),
        cons("air-mir-neg-n22-tail-missing-jmp", "xfn_aneg64@16: unauthorized write to frame pointer rbp"),
        cons("air-mir-neg-n22-arena-and-rsp-no-prov", "xfn_aneg65@14: unauthorized write to rsp"),
        cons("air-mir-neg-n22-arena-wrong-callee", "xfn_aneg66@16: unauthorized write to rsp"),
        cons(
            "air-mir-neg-n22-mv-recv-unguarded-rdx",
            "xfn_aneg67@13: R1 violation: raw unboxed value in callee-saved GC root reg"
        ),
        cons(
            "air-mir-neg-n22-mv-cmov-raw-launder",
            "xfn_aneg68@21: R1 violation: raw unboxed value in callee-saved GC root reg"
        ),
        cons("air-mir-neg-jtbl-own-arm-raw", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-jtbl-alias-raw", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-cond-tail-framed", "R3 violation: conditional tail jcc to xfn_actgt71"),
        cons("air-mir-neg-cond-tail-rbp-saved", "R3 violation: conditional tail jcc to xfn_actgt72"),
        cons("air-mir-neg-cond-tail-dirty-rbx", "R3 violation: conditional tail jcc to xfn_actgt73"),
        cons("air-mir-neg-cond-tail-not-entry", "xfn_aneg74@2: jcc target"),
        cons("air-mir-neg-funcall-mv-unclamped-rdx", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp0-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-tls16-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-uninit-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-hdr-word-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-retaddr-gc-slot", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-sib-frame-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-hdr-gc-slot", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-pop-uninit", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-shape-bigint-opcode", "xfn_aneg84"),
        cons("air-mir-neg-shape-bigint-meta-ngc", "xfn_aneg85"),
        cons(
            "air-mir-neg-jtbl-nometa-unnumbered-arm",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-jtbl-nometa-cross-table", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-jtbl-meta-unaccounted-arm", "xfn_aneg88"),
        cons("air-mir-neg-jtbl-meta-missing-table", "xfn_aneg89"),
        cons("air-mir-neg-jtbl-meta-unreached-table", "xfn_aneg90"),
        cons("air-mir-neg-jtbl-meta-unknown-target", "xfn_aneg91"),
        cons("air-mir-neg-imul-mov-imm-param", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-imul-mov-imm-any", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-imul-mov-imm-bigint-odd", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-tc-unaligned-233", "R1 violation: raw/uninit value live in GC-root slot"),
        cons(
            "air-mir-neg-r203-tc-unaligned-260-launder",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r203-unframed-rsp-overlap-launder",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r203-unframed-rsp-overlap-direct",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-r203-rbp-copy-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-lea-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-add-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-sub-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-unframed-rsp-copy", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-copy-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons(
            "air-mir-neg-r203-rsp-copy-across-frame",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-r203-rbp-chain-saved-rbp", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-cmov-copy", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-add-rr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-and-raw", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-lea-sib", "R1 violation: raw/uninit value live in GC-root slot"),
        cons(
            "air-mir-neg-r203-unframed-rsp-unaligned",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-deep-movsd-reload",
            "xfn_aneg112@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-deep-partial-reload",
            "xfn_aneg113@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-misaligned-load-launder",
            "xfn_aneg114@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-xchg-dest-launder",
            "xfn_aneg115@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-xadd-dest-launder",
            "xfn_aneg116@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-cmpxchg-dest-launder",
            "xfn_aneg117@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-xchg-read-never-written",
            "xfn_aneg118@9: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-xchg-read-partial-uninit",
            "xfn_aneg119@11: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-count-word-launder",
            "xfn_aneg120@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-uninit-gc-load-launder",
            "xfn_aneg121@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-uninit-gc-xchg-launder",
            "xfn_aneg122@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-saved-rbp-launder",
            "xfn_aneg126@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-stack-launder",
            "xfn_aneg127@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-push-pop-raw",
            "xfn_aneg128@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-pop-uninit",
            "xfn_aneg129@8: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-lea-rsp-outside-window",
            "xfn_aneg130@10: address of GC slot [rbp-40] escapes outside the counted window"
        ),
        cons(
            "air-mir-neg-xgetbv-launder",
            "xfn_aneg131@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-cpuid-launder",
            "xfn_aneg132@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rdtsc-launder",
            "xfn_aneg133@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-pop-rbp-launder",
            "xfn_aneg134@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-caller-arg-launder",
            "xfn_aneg135@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-vk-other-reg",
            "xfn_aneg123@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-lea-rip-base-overwritten",
            "xfn_aneg124@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-copy-eq-one-pred",
            "xfn_aneg125@20: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-overwritten-raw",
            "xfn_aneg126@22: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-merge-tagged",
            "xfn_aneg127@23: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-slot-other-slot",
            "xfn_aneg128@15: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-polarity",
            "xfn_aneg129@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-witness-killed",
            "xfn_aneg130@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-sete-ne",
            "xfn_aneg131@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-redefined",
            "xfn_aneg132@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-empty-air-with-mir", "[neg AIR-H] air-module contains zero functions"),
        cons(
            "air-mir-neg-fx-guard-rbp-copy",
            "xfn_aneg134@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-alloc-copy",
            "xfn_aneg135@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-rbp-copy",
            "xfn_aneg136@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-slot-raw-slot",
            "xfn_aneg137@16: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-copy-eq-handler-path",
            "xfn_aneg138@21: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-handler-path",
            "xfn_aneg139@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-stale-at-handler",
            "xfn_aneg140@22: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-rbp-imul-launder",
            "xfn_aneg141@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-alloc-imul-launder",
            "xfn_aneg142@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-rbp-imul-launder",
            "xfn_aneg143@15: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-zero-guard-polarity",
            "xfn_aneg144@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-zero-guard-rbp-copy",
            "xfn_aneg145@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fixconst-guard-nontag0",
            "xfn_aneg146@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fixconst-guard-polarity",
            "xfn_aneg147@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-zero-guard-copy-clobbered",
            "xfn_aneg148@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-untag-ptr",
            "xfn_aneg149@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-untag-imul-launder",
            "xfn_aneg150@14: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rdgsbase-launder",
            "xfn_aneg151@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-wrgsbase-bad-reg", "xfn_aneg152@7: invalid FSGSBASE reg operand in op 178")
    ]
}

/// Look up the value paired with string key K in a (str . str) alist, or nil.
pub fn xav_alist_str_get(xs: XaiStrPairList, k: String) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == k) {
        tail(head(xs))
    } else {
        xav_alist_str_get(tail(xs), k)
    }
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
        let want = xav_alist_str_get(xav_air_neg_expected(), name);
        if al_truthy(ok) {
            (None, cnt, reverse(logs_rev), concat("AIR negative test FAILED to reject: ", name))
        } else if want.is_none() {
            (None, cnt, reverse(logs_rev), concat("AIR negative test has no expected rejection reason: ", name))
        } else if (string_find(msg, want, 0) < 0) {
            (None, cnt, reverse(logs_rev), concat("AIR negative test rejected for the wrong reason: ", name, " (want \"", want, "\", got \"", msg, "\")"))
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

/// Regression source shared with the runtime corpus: generic `*` by a constant against fact-trusted fixnums (typed call
/// results, closed-world parameters) kept live across allocating calls must stay R1-clean at -O1, M4b and -O2.
pub fn xav_air_mulfx_path() -> String {
    "tests/regress/sol4_r28_mul_const_trusted_ok.aln"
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
    if (al_eq(kind, sym("neg-air")) || al_eq(kind, sym("gcd")) || al_eq(kind, sym("sh"))) {
        vec![None, 0, 0, None, msg]
    } else if al_eq(kind, sym("enc")) {
        vec![None, msg, None]
    } else {
        vec![None, msg, 0, 0, 0]
    }
}

/// Check malformed module boundaries without changing the numbered negative corpus or its manifest.
// local
fn xav_st_shape_errors(rt_tbls: Vec<Val>) -> Option<String> {
    let (ok1, err1, _a1, _f1, _i1) = xav_verify_air_form_rt(vec![
    sym("air-module"),
    sym("r12"),
    vec![
        sym("func"),
        sym("same"),
        None,
        sym("->"),
        vec![sym("val")],
        vec![sym("block"), sym("entry"), None, vec![sym("ret"), None]]
    ],
    vec![
        sym("func"),
        sym("same"),
        None,
        sym("->"),
        vec![sym("val")],
        vec![sym("block"), sym("entry"), None, vec![sym("ret"), None]]
    ]
], rt_tbls);
    let (ok2, err2, _a2, _f2, _i2) = xav_verify_air_form_rt(vec![sym("xa-air-mir-dump"), sym("air"), None, None, None], rt_tbls);
    if (al_truthy(ok1) || (!(err1 == "duplicate AIR function name: same"))) {
        "duplicate AIR function was not rejected"
    } else if (al_truthy(ok2) || (!(err2 == "empty xa-air-mir-dump (no AIR or MIR input)"))) {
        "empty AIR/MIR dump was not rejected"
    } else {
        None
    }
}

/// Execute one parallel self-test work unit (`'air`, `'air-o2`, `'gcd`, `'sh`, `'enc`, or `'neg-air`: the fault
/// injections, then the positive MIR fixtures and module-shape checks) using shared runtime tables.
// !caps: (!fs !exec !try)
pub fn xav_st_run_one_raw(job: Val, comp: String, td: String, rt_tbls: Vec<Val>, verbose: Val) -> Val {
    let kind = al_at(job, 0);
    if al_eq(kind, sym("air")) {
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
    } else if al_eq(kind, sym("sh")) {
        let cases = xav_sh_unit_cases();
        let (ok, ncnt, logs, err) = xav_run_sh_units_rt_loop(cases, comp, rt_tbls, 0, verbose, None);
        vec![ok, ncnt, xav_list_len(cases), logs, err]
    } else if al_eq(kind, sym("enc")) {
        let (ok, msg, skip_msg) = xav_run_check_encoder_quiet(comp, td);
        vec![ok, msg, skip_msg]
    } else if al_eq(kind, sym("neg-air")) {
        let negs = xav_air_negative_tests();
        let (ok, ncnt, logs, err) = xav_run_air_neg_rt_loop(negs, rt_tbls, 0, verbose, None);
        if ok.is_none() {
            vec![ok, ncnt, xav_list_len(negs), logs, err]
        } else {
            let shape_error = xav_st_shape_errors(rt_tbls);
            if (!shape_error.is_none()) {
                vec![None, ncnt, xav_list_len(negs), logs, shape_error]
            } else {
                let (pok, plogs, perr) = xav_run_air_pos_rt_loop(xav_air_mir_positive_tests(), rt_tbls, verbose, None);
                vec![pok, ncnt, xav_list_len(negs), xav_append_fast(logs, plogs), perr]
            }
        }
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

/// Aggregate AIR positive target results (AIR and AIR m4b) from the parallel result map in canonical order.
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
            (None, tot_af, tot_mf, tot_mi, concat(path, " (AIR): ", (if r1.is_none() { "missing worker result" } else { al_at(r1, 1) })))
        } else {
            if al_truthy(verbose) {
                print(concat("  [OK] ", path, " AIR: air_fns=", (al_at(r1, 2)).to_string(), " mir_fns=", (al_at(r1, 3)).to_string(), " mir_insts=", (al_at(r1, 4)).to_string()));
            }
            if (r2.is_none() || (al_at(r2, 0)).is_none()) {
                (None, tot_af, tot_mf, tot_mi, concat(path, " (AIR m4b): ", (if r2.is_none() { "missing worker result" } else { al_at(r2, 1) })))
            } else {
                if al_truthy(verbose) {
                    print(concat("  [OK] ", path, " AIR m4b: air_fns=", (al_at(r2, 2)).to_string(), " mir_fns=", (al_at(r2, 3)).to_string(), " mir_insts=", (al_at(r2, 4)).to_string()));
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
            (None, tot_af, tot_mf, tot_mi, concat(tail(ent), " (AIR -O2): ", (if r.is_none() { "missing worker result" } else { al_at(r, 1) })))
        } else {
            if al_truthy(verbose) {
                print(concat("  [OK] ", tail(ent), " AIR -O2: air_fns=", (al_at(r, 2)).to_string(), " mir_fns=", (al_at(r, 3)).to_string(), " mir_insts=", (al_at(r, 4)).to_string()));
            }
            xav_collect_air_o2_loop(tail(targets), rmap, al_wrap((tot_af + al_at(r, 2))), al_wrap((tot_mf + al_at(r, 3))), al_wrap((tot_mi + al_at(r, 4))), verbose)
        }
    }
}

/// Final self-test summary: fail when the xa-gcd-run unit job `rg` or the stub-hoist pass unit job `rs` failed
/// (printing their logs), else join the AIR part HEAD, both unit counts and the encoder part REST.
// !caps: !io
pub fn xav_st_gcd_summary(rg: Val, rs: Val, head_2: String, rest: String) -> Val {
    if rg.is_none() {
        (None, "xa-gcd-run unit checks: missing worker result")
    } else if rs.is_none() {
        (None, "stub-hoist unit checks: missing worker result")
    } else {
        if pairp(al_at(rg, 3)) {
            xav_print_lines(al_at(rg, 3));
        }
        if pairp(al_at(rs, 3)) {
            xav_print_lines(al_at(rs, 3));
        }
        if (al_at(rg, 0)).is_none() {
            (None, (al_at(rg, 4)).to_string())
        } else if (al_at(rs, 0)).is_none() {
            (None, (al_at(rs, 4)).to_string())
        } else {
            (true, concat(head_2, " gcd_units=", (al_at(rg, 1)).to_string(), "/", (al_at(rg, 2)).to_string(), " sh_units=", (al_at(rs, 1)).to_string(), "/", (al_at(rs, 2)).to_string(), " ", rest))
        }
    }
}

/// Collect one positive AIR regression source's (`tag`: reg_n22, reg_r3) AIR/M4b/AIR-O2 results from `rmap` and add
/// them to the running totals.
// !caps: !io
pub fn xav_collect_air_reg(rmap: Val, tag: String, af: i64, mf: i64, mi: i64, verbose: Val) -> Val {
    let r1 = rmap.get(concat("air:", tag, ":air"));
    let r2 = rmap.get(concat("air:", tag, ":m4b"));
    let r3 = rmap.get(concat("air:", tag, ":o2"));
    if (r1.is_none() || (al_at(r1, 0)).is_none()) {
        (None, af, mf, mi, concat(tag, " (AIR): ", (if r1.is_none() { "missing worker result" } else { al_at(r1, 1) })))
    } else if (r2.is_none() || (al_at(r2, 0)).is_none()) {
        (None, af, mf, mi, concat(tag, " (AIR m4b): ", (if r2.is_none() { "missing worker result" } else { al_at(r2, 1) })))
    } else if (r3.is_none() || (al_at(r3, 0)).is_none()) {
        (None, af, mf, mi, concat(tag, " (AIR -O2): ", (if r3.is_none() { "missing worker result" } else { al_at(r3, 1) })))
    } else {
        if al_truthy(verbose) {
            print(concat("  [OK] ", tag, " AIR: air_fns=", (al_at(r1, 2)).to_string(), " mir_fns=", (al_at(r1, 3)).to_string(), " mir_insts=", (al_at(r1, 4)).to_string()));
            print(concat("  [OK] ", tag, " AIR m4b: air_fns=", (al_at(r2, 2)).to_string(), " mir_fns=", (al_at(r2, 3)).to_string(), " mir_insts=", (al_at(r2, 4)).to_string()));
            print(concat("  [OK] ", tag, " AIR -O2: air_fns=", (al_at(r3, 2)).to_string(), " mir_fns=", (al_at(r3, 3)).to_string(), " mir_insts=", (al_at(r3, 4)).to_string()));
        }
        (true, al_wrap((af + al_wrap((al_at(r1, 2) + al_wrap((al_at(r2, 2) + al_at(r3, 2))))))), al_wrap((mf + al_wrap((al_at(r1, 3) + al_wrap((al_at(r2, 3) + al_at(r3, 3))))))), al_wrap((mi + al_wrap((al_at(r1, 4) + al_wrap((al_at(r2, 4) + al_at(r3, 4))))))), None)
    }
}

/// Collect the reg_tailfall AIR / AIR-M4b results (conditional tail jcc to another function's entry) into the totals.
// !caps: !io
pub fn xav_collect_air_reg_tailfall(rmap: Val, af: i64, mf: i64, mi: i64, verbose: Val) -> Val {
    let r1 = rmap.get("air:reg_tailfall:air");
    let r2 = rmap.get("air:reg_tailfall:m4b");
    if (r1.is_none() || (al_at(r1, 0)).is_none()) {
        (None, af, mf, mi, concat("reg_tailfall (AIR): ", (if r1.is_none() { "missing worker result" } else { al_at(r1, 1) })))
    } else if (r2.is_none() || (al_at(r2, 0)).is_none()) {
        (None, af, mf, mi, concat("reg_tailfall (AIR m4b): ", (if r2.is_none() { "missing worker result" } else { al_at(r2, 1) })))
    } else {
        if al_truthy(verbose) {
            print(concat("  [OK] reg_tailfall AIR: air_fns=", (al_at(r1, 2)).to_string(), " mir_fns=", (al_at(r1, 3)).to_string(), " mir_insts=", (al_at(r1, 4)).to_string()));
            print(concat("  [OK] reg_tailfall AIR m4b: air_fns=", (al_at(r2, 2)).to_string(), " mir_fns=", (al_at(r2, 3)).to_string(), " mir_insts=", (al_at(r2, 4)).to_string()));
        }
        (true, al_wrap((af + al_wrap((al_at(r1, 2) + al_at(r2, 2))))), al_wrap((mf + al_wrap((al_at(r1, 3) + al_at(r2, 3))))), al_wrap((mi + al_wrap((al_at(r1, 4) + al_at(r2, 4))))), None)
    }
}

/// Collect all positive AIR regression sources (reg_n22, reg_r3, reg_mulfx, reg_tailfall) into the running AIR totals.
// !caps: !io
pub fn xav_collect_air_regs(rmap: Val, af: i64, mf: i64, mi: i64, verbose: Val) -> Val {
    let (ok1, af1, mf1, mi1, err1) = xav_collect_air_reg(rmap, "reg_n22", af, mf, mi, verbose);
    if ok1.is_none() {
        (None, af1, mf1, mi1, err1)
    } else {
        let (ok2, af2, mf2, mi2, err2) = xav_collect_air_reg(rmap, "reg_r3", af1, mf1, mi1, verbose);
        if ok2.is_none() {
            (None, af2, mf2, mi2, err2)
        } else {
            let (ok3, af3, mf3, mi3, err3) = xav_collect_air_reg(rmap, "reg_mulfx", af2, mf2, mi2, verbose);
            if ok3.is_none() {
                (None, af3, mf3, mi3, err3)
            } else {
                xav_collect_air_reg_tailfall(rmap, af3, mf3, mi3, verbose)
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

/// Counted two-slot frame prologue shared by the stub-hoist pass units: `push-i 2` and two nil-initialized GC slots.
pub fn xav_sh_pro2() -> Vec<Val> {
    vec![
        vec![0, "xfn_p"],
        vec![18, 5],
        vec![1, 5, 4],
        vec![20, 2],
        vec![20, 7],
        vec![20, 7],
        vec![12, 4, 16]
    ]
}

/// Stub-hoist pass units `(name gc-count mir hoisted-p)` over verifier-clean functions. The six fixnum-guard hazards
/// (a GC-root or raw-area store above `test r, 7`, an `or`/`and`/reload guard split, a copy across an implied
/// `test f, f` guard) must stay unrewritten, and two `sete`-function copies whose implied proof an in-block write
/// kills (a `cmov` of the flag, a reload of the copied register) must still hoist.
pub fn xav_sh_unit_cases() -> Vec<Val> {
    vec![
        vec![
            "sh-fx-groot",
            2,
            xav_append_fast(xav_sh_pro2(), vec![
                vec![0, ".L1"],
                vec![1, 0, 7],
                vec![4, 11, 3],
                vec![37, 0, 11],
                vec![13, 0, 7],
                vec![5, "e", ".Ls"],
                vec![142, 5, -24, 7],
                vec![9, "rt_b_cons"],
                vec![7, ".Lt"],
                vec![0, ".Ls"],
                vec![3, 5, -24, 0],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![9, "rt_b_cons"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            None
        ],
        vec![
            "sh-fx-or",
            2,
            xav_append_fast(xav_sh_pro2(), vec![
                vec![0, ".L1"],
                vec![1, 6, 7],
                vec![4, 11, 3],
                vec![37, 6, 11],
                vec![1, 0, 7],
                vec![25, 0, 6],
                vec![13, 0, 7],
                vec![5, "e", ".Ls"],
                vec![4, 8, 7],
                vec![9, "rt_b_cons"],
                vec![7, ".Lend"],
                vec![0, ".Ls"],
                vec![4, 8, 16],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![3, 5, -24, 6],
                vec![9, "rt_b_cons"],
                vec![0, ".Lend"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            None
        ],
        vec![
            "sh-fx-and",
            2,
            xav_append_fast(xav_sh_pro2(), vec![
                vec![0, ".L1"],
                vec![1, 6, 7],
                vec![4, 11, 3],
                vec![37, 6, 11],
                vec![1, 0, 6],
                vec![31, 0, 7],
                vec![28, 0, 0],
                vec![5, "ne", ".Ls"],
                vec![3, 5, -24, 6],
                vec![9, "rt_b_cons"],
                vec![7, ".Lend"],
                vec![0, ".Ls"],
                vec![4, 8, 16],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![9, "rt_b_cons"],
                vec![7, ".Lend"],
                vec![0, ".Lend"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            None
        ],
        vec![
            "sh-fx-rld",
            2,
            xav_append_fast(xav_sh_pro2(), vec![
                vec![0, ".L1"],
                vec![3, 5, -24, 7],
                vec![2, 1, 5, -24],
                vec![13, 1, 7],
                vec![5, "e", ".Ls"],
                vec![4, 8, 7],
                vec![9, "rt_b_cons"],
                vec![7, ".Lend"],
                vec![0, ".Ls"],
                vec![4, 8, 16],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![2, 0, 5, -24],
                vec![4, 11, 3],
                vec![37, 0, 11],
                vec![3, 5, -16, 0],
                vec![9, "rt_b_cons"],
                vec![0, ".Lend"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            None
        ],
        vec![
            "sh-fx-impl2",
            2,
            xav_append_fast(xav_sh_pro2(), vec![
                vec![0, ".L1"],
                vec![1, 6, 7],
                vec![4, 11, 3],
                vec![37, 6, 11],
                vec![1, 1, 6],
                vec![31, 1, 7],
                vec![140, "e", 2],
                vec![141, 2],
                vec![7, ".L2"],
                vec![0, ".L2"],
                vec![28, 2, 2],
                vec![5, "ne", ".Ls"],
                vec![4, 8, 7],
                vec![7, ".Lend"],
                vec![0, ".Ls"],
                vec![1, 8, 6],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![3, 5, -24, 8],
                vec![9, "rt_b_cons"],
                vec![0, ".Lend"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            None
        ],
        vec![
            "sh-fx-rawslot",
            4,
            vec![
                vec![0, "xfn_p"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 4],
                vec![20, 7],
                vec![20, 7],
                vec![20, 7],
                vec![20, 7],
                vec![12, 4, 16],
                vec![0, ".L1"],
                vec![1, 0, 7],
                vec![4, 11, 3],
                vec![37, 0, 11],
                vec![13, 0, 7],
                vec![5, "e", ".Ls"],
                vec![3, 5, -56, 6],
                vec![9, "rt_b_cons"],
                vec![7, ".Lend"],
                vec![0, ".Ls"],
                vec![3, 5, -56, 0],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![4, 2, 8],
                vec![2, 1, 5, -56],
                vec![3, 5, -40, 1],
                vec![9, "rt_b_cons"],
                vec![0, ".Lend"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ],
            None
        ],
        vec![
            "sh-sete-cmov",
            2,
            xav_append_fast(xav_sh_pro2(), vec![
                vec![0, ".L1"],
                vec![1, 6, 7],
                vec![4, 11, 3],
                vec![37, 6, 11],
                vec![1, 1, 6],
                vec![31, 1, 7],
                vec![140, "e", 2],
                vec![141, 2],
                vec![7, ".L2"],
                vec![0, ".L2"],
                vec![76, "ne", 2, 7],
                vec![28, 2, 2],
                vec![5, "ne", ".Ls"],
                vec![4, 8, 7],
                vec![7, ".Lend"],
                vec![0, ".Ls"],
                vec![1, 8, 7],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![3, 5, -24, 8],
                vec![9, "rt_b_cons"],
                vec![0, ".Lend"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            true
        ],
        vec![
            "sh-sete-reload",
            2,
            xav_append_fast(xav_sh_pro2(), vec![
                vec![0, ".L1"],
                vec![1, 6, 7],
                vec![4, 11, 3],
                vec![37, 6, 11],
                vec![1, 1, 6],
                vec![31, 1, 7],
                vec![140, "e", 2],
                vec![141, 2],
                vec![7, ".L2"],
                vec![0, ".L2"],
                vec![2, 6, 5, -16],
                vec![28, 2, 2],
                vec![5, "ne", ".Ls"],
                vec![4, 8, 7],
                vec![7, ".Lend"],
                vec![0, ".Ls"],
                vec![1, 8, 6],
                vec![7, ".Lt"],
                vec![0, ".Lt"],
                vec![3, 5, -24, 8],
                vec![9, "rt_b_cons"],
                vec![0, ".Lend"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            true
        ]
    ]
}

/// One MIR function wrapped as the xa-air-mir-dump form the verifier checks (frame metadata `gc-count`, 80, guarded).
pub fn xav_sh_dump(mir: Vec<Val>, ngc: i64) -> Vec<Val> {
    vec![sym("xa-air-mir-dump"), "sh", None, None, vec![vec!["xfn_p", ngc, 80, true, mir, None]]]
}

/// Check one stub-hoist pass unit end to end: the fixture verifies, the live compiler's `xa-be-x64-stub-hoist` output
/// still verifies, and the pass rewrote the fixture exactly when expected. Returns nil or an error message.
// !caps: (!exec !try)
pub fn xav_sh_unit_err(c: Val, comp: String, rt_tbls: Vec<Val>) -> Option<String> {
    let name = nth(0, c);
    let ngc = nth(1, c);
    let mir = nth(2, c);
    let (ok0, msg0, _a0, _f0, _i0) = xav_verify_air_form_rt(xav_sh_dump(mir, ngc), rt_tbls);
    if ok0.is_none() {
        concat(name, ": fixture is not verifier-clean (", msg0, ")")
    } else {
        let (okc, out) = xav_run_cmd(vec![
    comp,
    "--call",
    "xa-be-x64-stub-hoist",
    "--args",
    concat("(", mir.to_string(), " nil nil -1000000000)")
], name);
        if okc.is_none() {
            concat(name, ": ", out)
        } else {
            let pr = xa_try(
                (|| {
                    parse_lisp(out)
                })
            );
            if (!(vecp(pr) && al_eq(al_at(pr, 0), sym("ok")) && pairp(al_at(pr, 1)) && pairp(head(al_at(pr, 1))))) {
                concat(name, ": unreadable stub-hoist output ", xav_trunc(out, 120))
            } else {
                let res = head(al_at(pr, 1));
                let hoisted = (!(res == mir));
                let (ok1, msg1, _a1, _f1, _i1) = xav_verify_air_form_rt(xav_sh_dump(res, ngc), rt_tbls);
                if ok1.is_none() {
                    concat(name, ": stub-hoist output fails verification: ", msg1)
                } else if (!(al_eq(hoisted, nth(3, c)))) {
                    concat(name, ": stub-hoist ", (if al_truthy(hoisted) { "rewrote" } else { "refused" }), " the fixture (expected ", (if al_truthy(nth(3, c)) { "a hoist" } else { "no rewrite" }), ")")
                } else {
                    None
                }
            }
        }
    }
}

/// Run every stub-hoist pass unit against the compiler, collecting log lines instead of printing (worker-safe):
/// (values ok-p passed logs err), failing on the first mismatch.
// !caps: (!exec !try)
pub fn xav_run_sh_units_rt_loop(cases: Val, comp: String, rt_tbls: Vec<Val>, cnt: i64, verbose: Val, logs_rev: Val) -> Val {
    if cases.is_none() {
        (true, cnt, reverse(logs_rev), None)
    } else {
        let e = xav_sh_unit_err(head(cases), comp, rt_tbls);
        if (!e.is_none()) {
            (None, cnt, reverse(logs_rev), concat("stub-hoist unit ", e))
        } else {
            xav_run_sh_units_rt_loop(tail(cases), comp, rt_tbls, al_wrap((cnt + 1)), verbose, if al_truthy(verbose) {
                cons(concat("  [OK] ", nth(0, head(cases)), " -> output verifies"), logs_rev)
            } else {
                logs_rev
            })
        }
    }
}

/// Self-test driver: run the AIR/MIR positive targets (5x2 + 4x `-O2` + the N-22/R3/mul-fx/tailfall regressions), the
/// AIR fault-injection negative tests, the xa-gcd-run unit checks, the stub-hoist pass units, and the encoder
/// cross-check in parallel LPT order.
// !caps: (!io !fs !exec !actors !try)
pub fn xav_run_self_test(comp: String, td: String, verbose: Val, jobs: i64) -> Val {
    let rt_tbls = xav_make_rt_tables();
    let n22_lp = xav_write_n22_reg(td);
    let r3_lp = xav_write_r3_reg(td);
    let tf_lp = xav_write_tailfall_reg(td);
    let all_jobs = vec![
        vec![sym("air"), "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", None],
        vec![sym("air"), "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true],
        vec![sym("enc"), "enc"],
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
        vec![sym("air"), "air:reg_r3:air", r3_lp, "reg_r3_air", None],
        vec![sym("air"), "air:reg_r3:m4b", r3_lp, "reg_r3_m4b", true],
        vec![sym("air-o2"), "air:reg_r3:o2", r3_lp, "reg_r3_air_o2"],
        vec![sym("air"), "air:reg_tailfall:air", tf_lp, "reg_tailfall_air", None],
        vec![sym("air"), "air:reg_tailfall:m4b", tf_lp, "reg_tailfall_m4b", true],
        vec![sym("air"), "air:reg_mulfx:air", xav_air_mulfx_path(), "reg_mulfx_air", None],
        vec![sym("air"), "air:reg_mulfx:m4b", xav_air_mulfx_path(), "reg_mulfx_m4b", true],
        vec![sym("air-o2"), "air:reg_mulfx:o2", xav_air_mulfx_path(), "reg_mulfx_air_o2"],
        vec![sym("air"), "air:funcall_mv:air", xav_air_funcall_mv_path(), "funcall_mv_air", None],
        vec![sym("air"), "air:funcall_mv:m4b", xav_air_funcall_mv_path(), "funcall_mv_m4b", true],
        vec![sym("air-o2"), "air:funcall_mv:o2", xav_air_funcall_mv_path(), "funcall_mv_air_o2"],
        vec![sym("gcd"), "gcd"],
        vec![sym("sh"), "sh"],
        vec![sym("neg-air"), "neg:air"]
    ];
    let rmap = xav_st_run_pool(all_jobs, comp, td, rt_tbls, verbose, jobs);
    let (ok_ap0, af0, mf0, mi0, err_ap0) = xav_collect_air_o2(xav_air_o2_self_test_targets(), rmap, 0, 0, 0, verbose);
    if ok_ap0.is_none() {
        (None, concat("AIR verification failed: ", err_ap0))
    } else {
        let (ok_ap, af, mf, mi, err_ap) = xav_collect_air_regs(rmap, af0, mf0, mi0, verbose);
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
                            xav_st_gcd_summary(rmap.get("gcd"), rmap.get("sh"), concat("targets=5x2+4xO2 air_fns=", af.to_string(), " mir_fns=", mf.to_string(), " mir_insts=", mi.to_string(), " neg_rejected=", (al_at(rn_air, 1)).to_string(), "/", (al_at(rn_air, 2)).to_string()), al_at(renc, 1))
                        }
                    }
                }
            }
        }
    }
}

/// The --self-test usage line, counted from the live suites so it cannot drift: AIR/M4b targets, -O2 AIR targets,
/// the AIR regress jobs (reg_n22, reg_r3 and reg_mulfx air/m4b/-O2, reg_tailfall air/m4b), AIR negatives, gcd units
/// and stub-hoist pass units.
pub fn xav_self_test_usage() -> String {
    concat("  --self-test         Run AIR/MIR (", xav_list_len(xav_air_self_test_targets()).to_string(), "x2+", xav_list_len(xav_air_o2_self_test_targets()).to_string(), "xO2 + 11 regress + ", xav_list_len(xav_air_negative_tests()).to_string(), " neg), ", xav_list_len(xav_gcd_unit_cases()).to_string(), " gcd + ", xav_list_len(xav_sh_unit_cases()).to_string(), " stub-hoist units & encoder cross-check")
}

/// Print CLI usage and option descriptions for alien-ir-verify.
// !caps: !io
pub fn xav_print_help() -> Val {
    print("Alien Pure Native AIR/MIR CFG Verifier & 0..179 (177-Opcode) Encoder Cross-Checker");
    print("");
    print("Usage: alien-ir-verify [options]");
    print("  --file <aln>        Dump & verify AIR-H/AIR-L CFG/SSA/P1 and x86-64 MIR CFG/R1-R4 at -O1 and -O2");
    print("  --air-file <dump>   Directly verify a dumped AIR module or xa-air-mir-dump S-expression file");
    print("  --check-encoder     Run exhaustive opcode size + ELF64 vs GAS cross-check");
    print(xav_self_test_usage());
    print("  --jobs <N>          Parallel worker threads for --self-test (1..16, default: 8)");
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
    let m_3 = map_put(m_2, "air-file", None);
    let m_4 = map_put(m_3, "check-encoder", None);
    let m_5 = map_put(m_4, "self-test", None);
    let m_6 = map_put(m_5, "compiler", None);
    let m_7 = map_put(m_6, "jobs", 8);
    let m_8 = map_put(m_7, "verbose", None);
    let m_9 = map_put(m_8, "help", None);
    m_9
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

/// Verify a single .aln source file's AIR-H/AIR-L/MIR under AIR, AIR m4b, and AIR -O2.
// !caps: (!io !fs-ro !exec !try)
pub fn xav_run_file_mode(cfg: XaiCfgMap, td: String, t0: Val) -> i64 {
    let comp = cfg.get("compiler");
    let lp = cfg.get("file");
    if (!al_truthy(xav_file_exists_p(lp))) {
        xav_finish(td, t0, None, concat("source file not found: ", lp))
    } else {
        let rt_tbls = xav_make_rt_tables();
        let (ok1, m1, af1, mf1, mi1) = xav_verify_lisp_air_rt(comp, lp, td, "file_air", None, rt_tbls);
        if ok1.is_none() {
            xav_finish(td, t0, None, concat(lp, " (AIR): ", m1))
        } else {
            let (ok2, m2, af2, mf2, mi2) = xav_verify_lisp_air_rt(comp, lp, td, "file_m4b", true, rt_tbls);
            if ok2.is_none() {
                xav_finish(td, t0, None, concat(lp, " (AIR m4b): ", m2))
            } else {
                let (ok3, m3, af3, mf3, mi3) = xav_verify_lisp_air_o2_rt(comp, lp, td, "file_air_o2", rt_tbls);
                if ok3.is_none() {
                    xav_finish(td, t0, None, concat(lp, " (AIR -O2): ", m3))
                } else {
                    xav_finish(td, t0, true, concat("file=", lp, " air(air_fns=", af1.to_string(), ",mir_fns=", mf1.to_string(), ",mir_insts=", mi1.to_string(), ")", " air-m4b(air_fns=", af2.to_string(), ",mir_fns=", mf2.to_string(), ",mir_insts=", mi2.to_string(), ")", " air-o2(air_fns=", af3.to_string(), ",mir_fns=", mf3.to_string(), ",mir_insts=", mi3.to_string(), ")"))
                }
            }
        }
    }
}

/// Exported CLI entrypoint dispatching --air-file, --file, --check-encoder, and --self-test modes.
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

