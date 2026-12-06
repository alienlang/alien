// [Alien pure view (rust) | 22 fns, 1 structs | 6 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// The compiler entry points reachable through `--call` and their arities (every name `build/alien`, `alien-fuzz`,
/// `alien-ir-verify`, `alien-self-test`, the Makefile and the tests pass); entries are invoked by direct calls in
/// `xacm-invoke`, never as first-class closures.
// local
fn xacm_entries() -> Vec<Val> {
    vec![
        cons("xa-compile-air-obj-cli", 0),
        cons("xa-acr-compile-a64-obj-cli", 0),
        cons("xa-acr-compile-x64-obj-cli", 0),
        cons("xa-obj-wasm-selftest-cli", 0),
        cons("xa-qs-min-cells", 0),
        cons("xa-compile-air-m4b-elf-packed", 1),
        cons("xa-compile-air-m4b-elf-o2", 1),
        cons("xa-compile-air-m4b-elf", 1),
        cons("xa-compile-air-m4b-elf-contracts", 1),
        cons("xa-compile-air-m4b-elf-contracts-o2", 1),
        cons("xa-compile-air-m4b-elf-full-prof", 8),
        cons("xa-compile-air-m4b-elf-dbg", 9),
        cons("xa-compile-air-m4b-elf-eval", 1),
        cons("xa-compile-air-a64-to-elf-packed", 1),
        cons("xa-compile-air-a64-to-elf-o2", 1),
        cons("xa-compile-air-a64-to-elf-full-prof", 8),
        cons("xa-compile-air-a64-elf-dbg", 9),
        cons("xa-acr-compile-elf-packed", 1),
        cons("xa-acr-compile-elf-rt-qos-packed", 1),
        cons("xa-acr-compile-elf-o2-packed", 1),
        cons("xa-acr-compile-elf-o2-rt-qos-packed", 1),
        cons("xa-acr-compile-elf-coop-packed", 1),
        cons("xa-acr-compile-elf-coop-rt-qos-packed", 1),
        cons("xa-acr-compile-elf-opts", 7),
        cons("xa-acr-compile-a64-elf-packed", 1),
        cons("xa-acr-compile-a64-elf-rt-qos-packed", 1),
        cons("xa-acr-compile-a64-elf-o2-packed", 1),
        cons("xa-acr-compile-a64-elf-o2-rt-qos-packed", 1),
        cons("xa-acr-compile-a64-elf-coop-packed", 1),
        cons("xa-acr-compile-a64-elf-coop-rt-qos-packed", 1),
        cons("xa-acr-compile-a64-elf-opts", 7),
        cons("xa-expand-program-source", 1),
        cons("xa-expand-program-source-cacheable", 1),
        cons("xa-expand-program", 1),
        cons("xa-expand-module-private-macros-source", 1),
        cons("xa-xao-macro-prelude-srcs", 1),
        cons("xa-xao-expand-unit", 3),
        cons("xa-xao-expand-unit-xme", 3),
        cons("xa-xao-iface", 1),
        cons("xa-xao-iface-with", 2),
        cons("xa-xao-iface-with-xme", 2),
        cons("xa-xao-iface-xme", 1),
        cons("xa-compile-xao-air-x64", 3),
        cons("xa-compile-xao-air-x64-xme", 3),
        cons("xa-compile-rt-xao-air-x64", 0),
        cons("xa-compile-stdlib-xao-air-x64", 0),
        cons("xa-compile-xao7-air-x64", 3),
        cons("xa-compile-xao7-air-x64-xme", 3),
        cons("xa-compile-rt-xao7-air-x64", 0),
        cons("xa-compile-stdlib-xao7-air-x64", 0),
        cons("xa-compile-xao-a64", 3),
        cons("xa-compile-xao-a64-xme", 3),
        cons("xa-compile-rt-xao-a64", 0),
        cons("xa-compile-stdlib-xao-a64", 0),
        cons("xa-compile-xao7-a64", 3),
        cons("xa-compile-xao7-a64-xme", 3),
        cons("xa-compile-rt-xao7-a64", 0),
        cons("xa-compile-stdlib-xao7-a64", 0),
        cons("xa-emit-air-text", 4),
        cons("xa-emit-air-l-text", 4),
        cons("xa-unix-daemon-serve-air", 1),
        cons("xa-dump-air-mir-to", 2),
        cons("xa-dump-air-m4b-mir-to", 2),
        cons("xa-dump-air-mir-o2-to", 2),
        cons("xa-check-enc-sizes", 1),
        cons("xa-assemble-raw-ir-elf", 1),
        cons("xa-emit-raw-ir-gas-to", 2),
        cons("xa-emit-gas", 3),
        cons("xa-emit-elf-packed", 3),
        cons("xa-gcd-run", 7),
        cons("xa-be-x64-stub-hoist", 4),
        cons("xa-peephole-o2", 1),
        cons("xa-peep-op-modifies-reg-p", 2)
    ]
}

/// Find the entry named `name`, or nil when `--call` names a function outside the table.
// local
fn xacm_find(es: Vec<Val>, name: String) -> Val {
    if es.is_none() {
        None
    } else if (head(head(es)) == name) {
        head(es)
    } else {
        xacm_find(tail(es), name)
    }
}

/// Comma-separated list of every dispatchable entry name, for the unknown `--call` diagnostic.
// local
fn xacm_names(es: Vec<Val>, acc: String) -> String {
    if es.is_none() {
        acc
    } else {
        xacm_names(tail(es), (if (acc == "") { head(head(es)) } else { concat(acc, ", ", head(head(es))) }))
    }
}

/// Trim leading and trailing spaces, tabs and carriage returns (the runtime manifest reader's whitespace set).
// local
fn xacm_trim(s: String) -> String {
    let n = s.len();
    let b = xacm_trim_left(s, 0, n);
    let e = xacm_trim_right(s, b, n);
    (&s[b..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// First index at or after `i` that is not manifest whitespace.
// local
fn xacm_trim_left(s: String, i: i64, n: i64) -> i64 {
    if ((i < n) && al_truthy(&(xacm_ws_p(al_at(s, i))))) {
        xacm_trim_left(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Exclusive end index after dropping trailing manifest whitespace down to `b`.
// local
fn xacm_trim_right(s: String, b: i64, e: i64) -> i64 {
    if ((e > b) && al_truthy(&(xacm_ws_p(al_at(s, al_wrap((e - 1))))))) {
        xacm_trim_right(s, b, al_wrap((e - 1)))
    } else {
        e
    }
}

/// Space, tab or carriage return.
// local
fn xacm_ws_p(c: i64) -> bool {
    ((c == 32) || ((c == 9) || (c == 13)))
}

/// Split manifest text on newlines into trimmed, non-empty, non-`#` file paths (rt_cli_aln_manifest_val rules).
// local
fn xacm_manifest_paths(s: String, pos: i64, n: i64, acc: Vec<String>) -> Vec<String> {
    if (pos >= n) {
        reverse(acc)
    } else {
        let nl = string_find(s, "\n", pos);
        let eol = (if (nl < 0) { n } else { nl });
        let ln = xacm_trim((&s[pos..eol] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let keep = ((ln.len() > 0) && (!(al_at(ln, 0) == 35)));
        xacm_manifest_paths(s, al_wrap((eol + 1)), n, (if al_truthy(&(keep)) { cons(ln, acc) } else { acc }))
    }
}

/// Parse every manifest file in order and concatenate their top-level forms into one list.
// local
// !caps: !fs-ro
fn xacm_manifest_forms(paths: Vec<String>, acc: Vec<Val>) -> Vec<Val> {
    if paths.is_none() {
        reverse(acc)
    } else {
        xacm_manifest_forms(tail(paths), xacm_rev_onto(parse_lisp(read_file(head(paths))), acc))
    }
}

/// Prepend the elements of `xs` onto `acc` in reverse order.
// local
fn xacm_rev_onto(xs: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        acc
    } else {
        xacm_rev_onto(tail(xs), cons(head(xs), acc))
    }
}

/// Runtime flags that take no value and that the compiler entry points read from argv themselves (or ignore).
// local
fn xacm_bool_flag_p(a: String) -> bool {
    (
        (a == "--no-typecheck") ||
        (
            (a == "--strict-types") ||
            ((a == "--gc-stats") || ((a == "--profile") || (a == "--profile-json")))
        )
    )
}

/// Runtime flags whose value the dispatcher skips (heap sizing is fixed when the object is linked).
// local
fn xacm_skip_val_flag_p(a: String) -> bool {
    ((a == "--gc-size") || ((a == "--gc-thresh") || (a == "-s")))
}

/// Parsed dispatcher state: the `--call` name, reversed call arguments, output paths, `--raw` mode and first error.
pub struct XacmCli {
    pub call: Val,
    pub args_rev: Vec<Val>,
    pub out: Val,
    pub out_elf: Val,
    pub raw: i64,
    pub err: Val,
}

pub fn make_xacm_cli(call: Val, args_rev: Vec<Val>, out: Val, out_elf: Val, raw: i64, err: Val) -> XacmCli {
    XacmCli { call, args_rev, out, out_elf, raw, err }
}

/// Record a parse error (scanning stops at the first one).
// local
fn xacm_fail(c: XacmCli, msg: String) -> XacmCli {
    xacm_cli_with_err(c, msg)
}

/// Push one call argument.
// local
fn xacm_push(c: XacmCli, v: Val) -> XacmCli {
    xacm_cli_with_args_rev(c, cons(v, xacm_cli_args_rev(c)))
}

/// True when `v` is nil or a nil-terminated chain of pairs.
// local
fn xacm_proper_list_p(v: Val) -> bool {
    if v.is_none() {
        true
    } else if pairp(v) {
        xacm_proper_list_p(tail(v))
    } else {
        None
    }
}

/// Unwrap `--args` like rt_cli_args_list: no forms push nothing, exactly one proper list pushes each of its elements
/// as a separate call argument, anything else fails closed before dispatch.
// local
fn xacm_push_args(c: XacmCli, v: String) -> XacmCli {
    let forms = parse_lisp(v);
    if forms.is_none() {
        c
    } else if (tail(forms).is_none() && al_truthy(&(xacm_proper_list_p(head(forms))))) {
        xacm_push_all(c, head(forms))
    } else {
        xacm_fail(c, "invalid --args: expected exactly one proper list")
    }
}

/// Push every element of a parsed `--args` list as a separate call argument.
// local
fn xacm_push_all(c: XacmCli, vs: Val) -> XacmCli {
    if pairp(vs) {
        xacm_push_all(xacm_push(c, head(vs)), tail(vs))
    } else {
        c
    }
}

/// Scan argv up to `--` the way the packed ELF runtime does, collecting the call, its arguments and the outputs.
// local
// !caps: !fs-ro
fn xacm_parse(av: Vec<String>, c: XacmCli) -> XacmCli {
    if (av.is_none() || (head(av) == "--") || (!xacm_cli_err(c).is_none())) {
        c
    } else if al_truthy(&(xacm_bool_flag_p(head(av)))) {
        xacm_parse(tail(av), c)
    } else if (head(av) == "--raw") {
        xacm_parse(tail(av), xacm_cli_with_raw(c, 1))
    } else if (head(av) == "--format-program") {
        xacm_parse(tail(av), xacm_cli_with_raw(c, 2))
    } else if tail(av).is_none() {
        xacm_fail(c, concat("missing value for ", head(av)))
    } else {
        xacm_parse(tail(tail(av)), xacm_parse_kv(head(av), head(tail(av)), c))
    }
}

/// Apply one value-taking flag.
// local
// !caps: !fs-ro
fn xacm_parse_kv(a: String, v: String, c: XacmCli) -> XacmCli {
    if (a == "--call") {
        xacm_cli_with_call(c, v)
    } else if (a == "--out") {
        xacm_cli_with_out(c, v)
    } else if (a == "--out-elf") {
        xacm_cli_with_out_elf(c, v)
    } else if (a == "--aln-file-arg") {
        xacm_push(c, parse_lisp(read_file(v)))
    } else if (a == "--aln-manifest") {
        let m = read_file(v);
        xacm_push(c, xacm_manifest_forms(xacm_manifest_paths(m, 0, m.len(), None), None))
    } else if ((a == "--file-arg") || (a == "--file-arg2")) {
        xacm_push(c, read_file(v))
    } else if (a == "--arg") {
        xacm_push(c, v)
    } else if (a == "--int-arg") {
        xacm_push(c, string_to_number(v))
    } else if (a == "--args") {
        xacm_push_args(c, v)
    } else if al_truthy(&(xacm_skip_val_flag_p(a))) {
        c
    } else {
        xacm_fail(c, concat("unsupported flag for an object-built compiler: ", a))
    }
}

/// Write the entry's result like rt_cli_emit_result: `--out-elf` (packed chunks or bytes, mode 0755), `--out` (0644),
/// else stdout; `--raw` prints strings verbatim and `--format-program` pretty-prints a form list.
// local
// !caps: (!io !fs)
fn xacm_emit(c: XacmCli, res: Val) -> i64 {
    let raw = xacm_cli_raw(c);
    let text = (|| {
        if (raw == 2) {
            format_program(res)
        } else if ((raw == 1) && stringp(res)) {
            res
        } else {
            format_sexp(res)
        }
    });
    if (!xacm_cli_out_elf(c).is_none()) {
        if stringp(res) {
            bytes_write_file(res, xacm_cli_out_elf(c), 493);
        } else {
            xa_write_elf_raw(xacm_cli_out_elf(c), res);
        }
        0
    } else if (!xacm_cli_out(c).is_none()) {
        bytes_write_file(text(), xacm_cli_out(c), 420);
        0
    } else if ((raw == 2) || ((raw == 1) && stringp(res))) {
        write_stdout(text());
        0
    } else {
        print(text());
        0
    }
}

/// Call the named entry with the already arity-checked argument list `xs` (direct calls keep the module free of
/// escaping effectful closures, so no `!dyn` taint reaches the compiler's own funcalls).
// local
// !caps: (!io !fs !fs-ro !exec !net !try !jit)
fn xacm_invoke(name: String, xs: Vec<Val>) -> Val {
    if (name == "xa-compile-air-obj-cli") {
        xa_compile_air_obj_cli()
    } else if (name == "xa-acr-compile-a64-obj-cli") {
        xa_acr_compile_a64_obj_cli()
    } else if (name == "xa-acr-compile-x64-obj-cli") {
        xa_acr_compile_x64_obj_cli()
    } else if (name == "xa-obj-wasm-selftest-cli") {
        xa_obj_wasm_selftest_cli()
    } else if (name == "xa-qs-min-cells") {
        xa_qs_min_cells()
    } else if (name == "xa-compile-air-m4b-elf-packed") {
        xa_compile_air_m4b_elf_packed(nth(0, xs))
    } else if (name == "xa-compile-air-m4b-elf-o2") {
        xa_compile_air_m4b_elf_o2(nth(0, xs))
    } else if (name == "xa-compile-air-m4b-elf") {
        xa_compile_air_m4b_elf(nth(0, xs))
    } else if (name == "xa-compile-air-m4b-elf-contracts") {
        xa_compile_air_m4b_elf_contracts(nth(0, xs))
    } else if (name == "xa-compile-air-m4b-elf-contracts-o2") {
        xa_compile_air_m4b_elf_contracts_o2(nth(0, xs))
    } else if (name == "xa-compile-air-m4b-elf-full-prof") {
        xa_compile_air_m4b_elf_full_prof(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs),
            nth(7, xs)
        )
    } else if (name == "xa-compile-air-m4b-elf-dbg") {
        xa_compile_air_m4b_elf_dbg(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs),
            nth(7, xs),
            nth(8, xs)
        )
    } else if (name == "xa-compile-air-m4b-elf-eval") {
        xa_compile_air_m4b_elf_eval(nth(0, xs))
    } else if (name == "xa-compile-air-a64-to-elf-packed") {
        xa_compile_air_a64_to_elf_packed(nth(0, xs))
    } else if (name == "xa-compile-air-a64-to-elf-o2") {
        xa_compile_air_a64_to_elf_o2(nth(0, xs))
    } else if (name == "xa-compile-air-a64-to-elf-full-prof") {
        xa_compile_air_a64_to_elf_full_prof(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs),
            nth(7, xs)
        )
    } else if (name == "xa-compile-air-a64-elf-dbg") {
        xa_compile_air_a64_elf_dbg(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs),
            nth(7, xs),
            nth(8, xs)
        )
    } else if (name == "xa-acr-compile-elf-packed") {
        xa_acr_compile_elf_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-elf-rt-qos-packed") {
        xa_acr_compile_elf_rt_qos_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-elf-o2-packed") {
        xa_acr_compile_elf_o2_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-elf-o2-rt-qos-packed") {
        xa_acr_compile_elf_o2_rt_qos_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-elf-coop-packed") {
        xa_acr_compile_elf_coop_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-elf-coop-rt-qos-packed") {
        xa_acr_compile_elf_coop_rt_qos_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-elf-opts") {
        xa_acr_compile_elf_opts(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs)
        )
    } else if (name == "xa-acr-compile-a64-elf-packed") {
        xa_acr_compile_a64_elf_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-a64-elf-rt-qos-packed") {
        xa_acr_compile_a64_elf_rt_qos_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-a64-elf-o2-packed") {
        xa_acr_compile_a64_elf_o2_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-a64-elf-o2-rt-qos-packed") {
        xa_acr_compile_a64_elf_o2_rt_qos_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-a64-elf-coop-packed") {
        xa_acr_compile_a64_elf_coop_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-a64-elf-coop-rt-qos-packed") {
        xa_acr_compile_a64_elf_coop_rt_qos_packed(nth(0, xs))
    } else if (name == "xa-acr-compile-a64-elf-opts") {
        xa_acr_compile_a64_elf_opts(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs)
        )
    } else if (name == "xa-expand-program-source") {
        xa_expand_program_source(nth(0, xs))
    } else if (name == "xa-expand-program-source-cacheable") {
        xa_expand_program_source_cacheable(nth(0, xs))
    } else if (name == "xa-expand-program") {
        xa_expand_program(nth(0, xs))
    } else if (name == "xa-expand-module-private-macros-source") {
        xa_expand_module_private_macros_source(nth(0, xs))
    } else if (name == "xa-xao-macro-prelude-srcs") {
        xa_xao_macro_prelude_srcs(nth(0, xs))
    } else if (name == "xa-xao-expand-unit") {
        xa_xao_expand_unit(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-xao-expand-unit-xme") {
        xa_xao_expand_unit_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-xao-iface") {
        xa_xao_iface(nth(0, xs))
    } else if (name == "xa-xao-iface-with") {
        xa_xao_iface_with(nth(0, xs), nth(1, xs))
    } else if (name == "xa-xao-iface-with-xme") {
        xa_xao_iface_with_xme(nth(0, xs), nth(1, xs))
    } else if (name == "xa-xao-iface-xme") {
        xa_xao_iface_xme(nth(0, xs))
    } else if (name == "xa-compile-xao-air-x64") {
        xa_compile_xao_air_x64(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-xao-air-x64-xme") {
        xa_compile_xao_air_x64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-rt-xao-air-x64") {
        xa_compile_rt_xao_air_x64()
    } else if (name == "xa-compile-stdlib-xao-air-x64") {
        xa_compile_stdlib_xao_air_x64()
    } else if (name == "xa-compile-xao7-air-x64") {
        xa_compile_xao7_air_x64(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-xao7-air-x64-xme") {
        xa_compile_xao7_air_x64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-rt-xao7-air-x64") {
        xa_compile_rt_xao7_air_x64()
    } else if (name == "xa-compile-stdlib-xao7-air-x64") {
        xa_compile_stdlib_xao7_air_x64()
    } else if (name == "xa-compile-xao-a64") {
        xa_compile_xao_a64(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-xao-a64-xme") {
        xa_compile_xao_a64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-rt-xao-a64") {
        xa_compile_rt_xao_a64()
    } else if (name == "xa-compile-stdlib-xao-a64") {
        xa_compile_stdlib_xao_a64()
    } else if (name == "xa-compile-xao7-a64") {
        xa_compile_xao7_a64(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-xao7-a64-xme") {
        xa_compile_xao7_a64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-compile-rt-xao7-a64") {
        xa_compile_rt_xao7_a64()
    } else if (name == "xa-compile-stdlib-xao7-a64") {
        xa_compile_stdlib_xao7_a64()
    } else if (name == "xa-emit-air-text") {
        xa_emit_air_text(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
    } else if (name == "xa-emit-air-l-text") {
        xa_emit_air_l_text(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
    } else if (name == "xa-unix-daemon-serve-air") {
        xa_unix_daemon_serve_air(nth(0, xs))
    } else if (name == "xa-dump-air-mir-to") {
        xa_dump_air_mir_to(nth(0, xs), nth(1, xs))
    } else if (name == "xa-dump-air-m4b-mir-to") {
        xa_dump_air_m4b_mir_to(nth(0, xs), nth(1, xs))
    } else if (name == "xa-dump-air-mir-o2-to") {
        xa_dump_air_mir_o2_to(nth(0, xs), nth(1, xs))
    } else if (name == "xa-check-enc-sizes") {
        xa_check_enc_sizes(nth(0, xs))
    } else if (name == "xa-assemble-raw-ir-elf") {
        xa_assemble_raw_ir_elf(nth(0, xs))
    } else if (name == "xa-emit-raw-ir-gas-to") {
        xa_emit_raw_ir_gas_to(nth(0, xs), nth(1, xs))
    } else if (name == "xa-emit-gas") {
        xa_emit_gas(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-emit-elf-packed") {
        xa_emit_elf_packed(nth(0, xs), nth(1, xs), nth(2, xs))
    } else if (name == "xa-gcd-run") {
        xa_gcd_run(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs), nth(4, xs), nth(5, xs), nth(6, xs))
    } else if (name == "xa-be-x64-stub-hoist") {
        xa_be_x64_stub_hoist(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
    } else if (name == "xa-peephole-o2") {
        xa_peephole_o2(nth(0, xs))
    } else if (name == "xa-peep-op-modifies-reg-p") {
        xa_peep_op_modifies_reg_p(nth(0, xs), nth(1, xs))
    } else {
        panic!("{}", concat("alien-compiler: no dispatch for ", name));
    }
}

/// C `main` of object-built compilers: dispatch `--call <fn>` with the packed ELF runtime's argument conventions.
// !caps: (!io !fs !fs-ro !exec !net !try !jit)
pub fn xa_cli_main() -> i64 {
    let av = sys_argv();
    let c = xacm_parse((if pairp(av) { tail(av) } else { None }), make_xacm_cli(None, None, None, None, 0, None));
    if (!xacm_cli_err(c).is_none()) {
        panic!("{}", concat("alien-compiler: ", xacm_cli_err(c)));
    } else if xacm_cli_call(c).is_none() {
        panic!("{}", "alien-compiler: missing --call <fn> (object-built compiler; see tools/cli/xa_compiler_main.aln)");
    } else {
        let e = xacm_find(xacm_entries(), xacm_cli_call(c));
        if e.is_none() {
            panic!("{}", concat("alien-compiler: --call ", xacm_cli_call(c), " is not dispatchable from an object-built compiler", " (supported: ", xacm_names(xacm_entries(), ""), ")"));
        } else {
            let xs = reverse(xacm_cli_args_rev(c));
            if (!(xs.len() == tail(e))) {
                panic!("{}", concat("alien-compiler: --call ", head(e), " expects ", tail(e).to_string(), " argument(s), got ", xs.len().to_string()));
            } else {
                xacm_emit(c, xacm_invoke(head(e), xs))
            }
        }
    }
}

