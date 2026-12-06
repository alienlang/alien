# [Alien pure view (python) | 22 fns, 1 structs | 6 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# The compiler entry points reachable through `--call` and their arities (every name `build/alien`, `alien-fuzz`,
# `alien-ir-verify`, `alien-self-test`, the Makefile and the tests pass); entries are invoked by direct calls in
# `xacm-invoke`, never as first-class closures.
# local
def xacm_entries() -> list[Any]:
    return [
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

# Find the entry named `name`, or nil when `--call` names a function outside the table.
# local
def xacm_find(es: list[Any], name: str) -> Any:
    if (es is None):
        return None
    elif al_equal(head(head(es)), name):
        return head(es)
    else:
        return xacm_find(tail(es), name)

# Comma-separated list of every dispatchable entry name, for the unknown `--call` diagnostic.
# local
def xacm_names(es: list[Any], acc: str) -> str:
    if (es is None):
        return acc
    else:
        return xacm_names(tail(es), (head(head(es)) if al_equal(acc, "") else (acc + ", " + head(head(es)))))

# Trim leading and trailing spaces, tabs and carriage returns (the runtime manifest reader's whitespace set).
# local
def xacm_trim(s: str) -> str:
    n = al_len(s)
    b = xacm_trim_left(s, 0, n)
    e = xacm_trim_right(s, b, n)
    return al_sub(s, b, e)

# First index at or after `i` that is not manifest whitespace.
# local
def xacm_trim_left(s: str, i: int, n: int) -> int:
    if ((i < n) and al_truthy(xacm_ws_p(al_at(s, i)))):
        return xacm_trim_left(s, al_wrap((i + 1)), n)
    else:
        return i

# Exclusive end index after dropping trailing manifest whitespace down to `b`.
# local
def xacm_trim_right(s: str, b: int, e: int) -> int:
    if ((e > b) and al_truthy(xacm_ws_p(al_at(s, al_wrap((e - 1)))))):
        return xacm_trim_right(s, b, al_wrap((e - 1)))
    else:
        return e

# Space, tab or carriage return.
# local
def xacm_ws_p(c: int) -> bool:
    return (al_bool(al_num_eq(c, 32)) or (al_bool(al_num_eq(c, 9)) or al_bool(al_num_eq(c, 13))))

# Split manifest text on newlines into trimmed, non-empty, non-`#` file paths (rt_cli_aln_manifest_val rules).
# local
def xacm_manifest_paths(s: str, pos: int, n: int, acc: list[str]) -> list[str]:
    if (pos >= n):
        return reverse(acc)
    else:
        nl = string_find(s, "\n", pos)
        eol = (n if (nl < 0) else nl)
        ln = xacm_trim(al_sub(s, pos, eol))
        keep = (al_bool((al_len(ln) > 0)) and al_bool((not al_num_eq(al_at(ln, 0), 35))))
        return xacm_manifest_paths(s, al_wrap((eol + 1)), n, (cons(ln, acc) if al_truthy(keep) else acc))

# Parse every manifest file in order and concatenate their top-level forms into one list.
# local
# !caps: !fs-ro
def xacm_manifest_forms(paths: list[str], acc: list[Any]) -> list[Any]:
    if (paths is None):
        return reverse(acc)
    else:
        return xacm_manifest_forms(tail(paths), xacm_rev_onto(parse_lisp(read_file(head(paths))), acc))

# Prepend the elements of `xs` onto `acc` in reverse order.
# local
def xacm_rev_onto(xs: list[Any], acc: list[Any]) -> list[Any]:
    if (xs is None):
        return acc
    else:
        return xacm_rev_onto(tail(xs), cons(head(xs), acc))

# Runtime flags that take no value and that the compiler entry points read from argv themselves (or ignore).
# local
def xacm_bool_flag_p(a: str) -> bool:
    return (
        al_equal(a, "--no-typecheck") or
        (
            al_equal(a, "--strict-types") or
            (al_equal(a, "--gc-stats") or (al_equal(a, "--profile") or al_equal(a, "--profile-json")))
        )
    )

# Runtime flags whose value the dispatcher skips (heap sizing is fixed when the object is linked).
# local
def xacm_skip_val_flag_p(a: str) -> bool:
    return (al_equal(a, "--gc-size") or (al_equal(a, "--gc-thresh") or al_equal(a, "-s")))

# Parsed dispatcher state: the `--call` name, reversed call arguments, output paths, `--raw` mode and first error.
@dataclass(frozen=True)
class XacmCli:
    call: Any
    args_rev: list[Any]
    out: Any
    out_elf: Any
    raw: int
    err: Any

# Record a parse error (scanning stops at the first one).
# local
def xacm_fail(c: XacmCli, msg: str) -> XacmCli:
    return xacm_cli_with_err(c, msg)

# Push one call argument.
# local
def xacm_push(c: XacmCli, v: Any) -> XacmCli:
    return xacm_cli_with_args_rev(c, cons(v, xacm_cli_args_rev(c)))

# True when `v` is nil or a nil-terminated chain of pairs.
# local
def xacm_proper_list_p(v: Any) -> bool:
    if (v is None):
        return True
    elif pairp(v):
        return xacm_proper_list_p(tail(v))
    else:
        return None

# Unwrap `--args` like rt_cli_args_list: no forms push nothing, exactly one proper list pushes each of its elements
# as a separate call argument, anything else fails closed before dispatch.
# local
def xacm_push_args(c: XacmCli, v: str) -> XacmCli:
    forms = parse_lisp(v)
    if (forms is None):
        return c
    elif ((tail(forms) is None) and al_truthy(xacm_proper_list_p(head(forms)))):
        return xacm_push_all(c, head(forms))
    else:
        return xacm_fail(c, "invalid --args: expected exactly one proper list")

# Push every element of a parsed `--args` list as a separate call argument.
# local
def xacm_push_all(c: XacmCli, vs: Any) -> XacmCli:
    if pairp(vs):
        return xacm_push_all(xacm_push(c, head(vs)), tail(vs))
    else:
        return c

# Scan argv up to `--` the way the packed ELF runtime does, collecting the call, its arguments and the outputs.
# local
# !caps: !fs-ro
def xacm_parse(av: list[str], c: XacmCli) -> XacmCli:
    if ((av is None) or al_equal(head(av), "--") or (not (xacm_cli_err(c) is None))):
        return c
    elif al_truthy(xacm_bool_flag_p(head(av))):
        return xacm_parse(tail(av), c)
    elif al_equal(head(av), "--raw"):
        return xacm_parse(tail(av), xacm_cli_with_raw(c, 1))
    elif al_equal(head(av), "--format-program"):
        return xacm_parse(tail(av), xacm_cli_with_raw(c, 2))
    elif (tail(av) is None):
        return xacm_fail(c, ("missing value for " + head(av)))
    else:
        return xacm_parse(tail(tail(av)), xacm_parse_kv(head(av), head(tail(av)), c))

# Apply one value-taking flag.
# local
# !caps: !fs-ro
def xacm_parse_kv(a: str, v: str, c: XacmCli) -> XacmCli:
    if al_equal(a, "--call"):
        return xacm_cli_with_call(c, v)
    elif al_equal(a, "--out"):
        return xacm_cli_with_out(c, v)
    elif al_equal(a, "--out-elf"):
        return xacm_cli_with_out_elf(c, v)
    elif al_equal(a, "--aln-file-arg"):
        return xacm_push(c, parse_lisp(read_file(v)))
    elif al_equal(a, "--aln-manifest"):
        m = read_file(v)
        return xacm_push(c, xacm_manifest_forms(xacm_manifest_paths(m, 0, al_len(m), None), None))
    elif (al_equal(a, "--file-arg") or al_equal(a, "--file-arg2")):
        return xacm_push(c, read_file(v))
    elif al_equal(a, "--arg"):
        return xacm_push(c, v)
    elif al_equal(a, "--int-arg"):
        return xacm_push(c, string_to_number(v))
    elif al_equal(a, "--args"):
        return xacm_push_args(c, v)
    elif al_truthy(xacm_skip_val_flag_p(a)):
        return c
    else:
        return xacm_fail(c, ("unsupported flag for an object-built compiler: " + a))

# Write the entry's result like rt_cli_emit_result: `--out-elf` (packed chunks or bytes, mode 0755), `--out` (0644),
# else stdout; `--raw` prints strings verbatim and `--format-program` pretty-prints a form list.
# local
# !caps: (!io !fs)
def xacm_emit(c: XacmCli, res: Any) -> int:
    raw = xacm_cli_raw(c)
    text = (lambda : (format_program(res) if al_num_eq(raw, 2) else (res if (al_num_eq(raw, 1) and stringp(res)) else format_sexp(res))))
    if (not (xacm_cli_out_elf(c) is None)):
        if stringp(res):
            bytes_write_file(res, xacm_cli_out_elf(c), 493)
        else:
            xa_write_elf_raw(xacm_cli_out_elf(c), res)
        return 0
    elif (not (xacm_cli_out(c) is None)):
        bytes_write_file(text(), xacm_cli_out(c), 420)
        return 0
    elif (al_num_eq(raw, 2) or (al_num_eq(raw, 1) and stringp(res))):
        write_stdout(text())
        return 0
    else:
        print(text())
        return 0

# Call the named entry with the already arity-checked argument list `xs` (direct calls keep the module free of
# escaping effectful closures, so no `!dyn` taint reaches the compiler's own funcalls).
# local
# !caps: (!io !fs !fs-ro !exec !net !try !jit)
def xacm_invoke(name: str, xs: list[Any]) -> Any:
    if al_equal(name, "xa-compile-air-obj-cli"):
        return xa_compile_air_obj_cli()
    elif al_equal(name, "xa-acr-compile-a64-obj-cli"):
        return xa_acr_compile_a64_obj_cli()
    elif al_equal(name, "xa-acr-compile-x64-obj-cli"):
        return xa_acr_compile_x64_obj_cli()
    elif al_equal(name, "xa-obj-wasm-selftest-cli"):
        return xa_obj_wasm_selftest_cli()
    elif al_equal(name, "xa-qs-min-cells"):
        return xa_qs_min_cells()
    elif al_equal(name, "xa-compile-air-m4b-elf-packed"):
        return xa_compile_air_m4b_elf_packed(nth(0, xs))
    elif al_equal(name, "xa-compile-air-m4b-elf-o2"):
        return xa_compile_air_m4b_elf_o2(nth(0, xs))
    elif al_equal(name, "xa-compile-air-m4b-elf"):
        return xa_compile_air_m4b_elf(nth(0, xs))
    elif al_equal(name, "xa-compile-air-m4b-elf-contracts"):
        return xa_compile_air_m4b_elf_contracts(nth(0, xs))
    elif al_equal(name, "xa-compile-air-m4b-elf-contracts-o2"):
        return xa_compile_air_m4b_elf_contracts_o2(nth(0, xs))
    elif al_equal(name, "xa-compile-air-m4b-elf-full-prof"):
        return xa_compile_air_m4b_elf_full_prof(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs),
            nth(7, xs)
        )
    elif al_equal(name, "xa-compile-air-m4b-elf-dbg"):
        return xa_compile_air_m4b_elf_dbg(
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
    elif al_equal(name, "xa-compile-air-m4b-elf-eval"):
        return xa_compile_air_m4b_elf_eval(nth(0, xs))
    elif al_equal(name, "xa-compile-air-a64-to-elf-packed"):
        return xa_compile_air_a64_to_elf_packed(nth(0, xs))
    elif al_equal(name, "xa-compile-air-a64-to-elf-o2"):
        return xa_compile_air_a64_to_elf_o2(nth(0, xs))
    elif al_equal(name, "xa-compile-air-a64-to-elf-full-prof"):
        return xa_compile_air_a64_to_elf_full_prof(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs),
            nth(7, xs)
        )
    elif al_equal(name, "xa-compile-air-a64-elf-dbg"):
        return xa_compile_air_a64_elf_dbg(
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
    elif al_equal(name, "xa-acr-compile-elf-packed"):
        return xa_acr_compile_elf_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-elf-rt-qos-packed"):
        return xa_acr_compile_elf_rt_qos_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-elf-o2-packed"):
        return xa_acr_compile_elf_o2_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-elf-o2-rt-qos-packed"):
        return xa_acr_compile_elf_o2_rt_qos_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-elf-coop-packed"):
        return xa_acr_compile_elf_coop_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-elf-coop-rt-qos-packed"):
        return xa_acr_compile_elf_coop_rt_qos_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-elf-opts"):
        return xa_acr_compile_elf_opts(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs)
        )
    elif al_equal(name, "xa-acr-compile-a64-elf-packed"):
        return xa_acr_compile_a64_elf_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-a64-elf-rt-qos-packed"):
        return xa_acr_compile_a64_elf_rt_qos_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-a64-elf-o2-packed"):
        return xa_acr_compile_a64_elf_o2_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-a64-elf-o2-rt-qos-packed"):
        return xa_acr_compile_a64_elf_o2_rt_qos_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-a64-elf-coop-packed"):
        return xa_acr_compile_a64_elf_coop_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-a64-elf-coop-rt-qos-packed"):
        return xa_acr_compile_a64_elf_coop_rt_qos_packed(nth(0, xs))
    elif al_equal(name, "xa-acr-compile-a64-elf-opts"):
        return xa_acr_compile_a64_elf_opts(
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            nth(4, xs),
            nth(5, xs),
            nth(6, xs)
        )
    elif al_equal(name, "xa-expand-program-source"):
        return xa_expand_program_source(nth(0, xs))
    elif al_equal(name, "xa-expand-program-source-cacheable"):
        return xa_expand_program_source_cacheable(nth(0, xs))
    elif al_equal(name, "xa-expand-program"):
        return xa_expand_program(nth(0, xs))
    elif al_equal(name, "xa-expand-module-private-macros-source"):
        return xa_expand_module_private_macros_source(nth(0, xs))
    elif al_equal(name, "xa-xao-macro-prelude-srcs"):
        return xa_xao_macro_prelude_srcs(nth(0, xs))
    elif al_equal(name, "xa-xao-expand-unit"):
        return xa_xao_expand_unit(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-xao-expand-unit-xme"):
        return xa_xao_expand_unit_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-xao-iface"):
        return xa_xao_iface(nth(0, xs))
    elif al_equal(name, "xa-xao-iface-with"):
        return xa_xao_iface_with(nth(0, xs), nth(1, xs))
    elif al_equal(name, "xa-xao-iface-with-xme"):
        return xa_xao_iface_with_xme(nth(0, xs), nth(1, xs))
    elif al_equal(name, "xa-xao-iface-xme"):
        return xa_xao_iface_xme(nth(0, xs))
    elif al_equal(name, "xa-compile-xao-air-x64"):
        return xa_compile_xao_air_x64(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-xao-air-x64-xme"):
        return xa_compile_xao_air_x64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-rt-xao-air-x64"):
        return xa_compile_rt_xao_air_x64()
    elif al_equal(name, "xa-compile-stdlib-xao-air-x64"):
        return xa_compile_stdlib_xao_air_x64()
    elif al_equal(name, "xa-compile-xao7-air-x64"):
        return xa_compile_xao7_air_x64(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-xao7-air-x64-xme"):
        return xa_compile_xao7_air_x64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-rt-xao7-air-x64"):
        return xa_compile_rt_xao7_air_x64()
    elif al_equal(name, "xa-compile-stdlib-xao7-air-x64"):
        return xa_compile_stdlib_xao7_air_x64()
    elif al_equal(name, "xa-compile-xao-a64"):
        return xa_compile_xao_a64(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-xao-a64-xme"):
        return xa_compile_xao_a64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-rt-xao-a64"):
        return xa_compile_rt_xao_a64()
    elif al_equal(name, "xa-compile-stdlib-xao-a64"):
        return xa_compile_stdlib_xao_a64()
    elif al_equal(name, "xa-compile-xao7-a64"):
        return xa_compile_xao7_a64(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-xao7-a64-xme"):
        return xa_compile_xao7_a64_xme(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-compile-rt-xao7-a64"):
        return xa_compile_rt_xao7_a64()
    elif al_equal(name, "xa-compile-stdlib-xao7-a64"):
        return xa_compile_stdlib_xao7_a64()
    elif al_equal(name, "xa-emit-air-text"):
        return xa_emit_air_text(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
    elif al_equal(name, "xa-emit-air-l-text"):
        return xa_emit_air_l_text(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
    elif al_equal(name, "xa-unix-daemon-serve-air"):
        return xa_unix_daemon_serve_air(nth(0, xs))
    elif al_equal(name, "xa-dump-air-mir-to"):
        return xa_dump_air_mir_to(nth(0, xs), nth(1, xs))
    elif al_equal(name, "xa-dump-air-m4b-mir-to"):
        return xa_dump_air_m4b_mir_to(nth(0, xs), nth(1, xs))
    elif al_equal(name, "xa-dump-air-mir-o2-to"):
        return xa_dump_air_mir_o2_to(nth(0, xs), nth(1, xs))
    elif al_equal(name, "xa-check-enc-sizes"):
        return xa_check_enc_sizes(nth(0, xs))
    elif al_equal(name, "xa-assemble-raw-ir-elf"):
        return xa_assemble_raw_ir_elf(nth(0, xs))
    elif al_equal(name, "xa-emit-raw-ir-gas-to"):
        return xa_emit_raw_ir_gas_to(nth(0, xs), nth(1, xs))
    elif al_equal(name, "xa-emit-gas"):
        return xa_emit_gas(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-emit-elf-packed"):
        return xa_emit_elf_packed(nth(0, xs), nth(1, xs), nth(2, xs))
    elif al_equal(name, "xa-gcd-run"):
        return xa_gcd_run(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs), nth(4, xs), nth(5, xs), nth(6, xs))
    elif al_equal(name, "xa-be-x64-stub-hoist"):
        return xa_be_x64_stub_hoist(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
    elif al_equal(name, "xa-peephole-o2"):
        return xa_peephole_o2(nth(0, xs))
    elif al_equal(name, "xa-peep-op-modifies-reg-p"):
        return xa_peep_op_modifies_reg_p(nth(0, xs), nth(1, xs))
    else:
        raise RuntimeError(("alien-compiler: no dispatch for " + name))

# C `main` of object-built compilers: dispatch `--call <fn>` with the packed ELF runtime's argument conventions.
# !caps: (!io !fs !fs-ro !exec !net !try !jit)
def xa_cli_main() -> int:
    av = sys_argv()
    c = xacm_parse((tail(av) if pairp(av) else None), make_xacm_cli(None, None, None, None, 0, None))
    if (not (xacm_cli_err(c) is None)):
        raise RuntimeError(("alien-compiler: " + xacm_cli_err(c)))
    elif (xacm_cli_call(c) is None):
        raise RuntimeError("alien-compiler: missing --call <fn> (object-built compiler; see tools/cli/xa_compiler_main.aln)")
    else:
        e = xacm_find(xacm_entries(), xacm_cli_call(c))
        if (e is None):
            raise RuntimeError(("alien-compiler: --call " + xacm_cli_call(c) + " is not dispatchable from an object-built compiler" + " (supported: " + xacm_names(xacm_entries(), "") + ")"))
        else:
            xs = reverse(xacm_cli_args_rev(c))
            if (not al_num_eq(al_len(xs), tail(e))):
                raise RuntimeError(("alien-compiler: --call " + head(e) + " expects " + str(tail(e)) + " argument(s), got " + str(al_len(xs))))
            else:
                return xacm_emit(c, xacm_invoke(head(e), xs))

