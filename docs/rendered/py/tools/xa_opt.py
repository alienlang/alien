# [Alien pure view (python) | 10 fns, 0 structs | 6 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))

# Fail-closed result: every form kept verbatim, defuns counted, rewritten=0 verified=0, no Lean certificate records.
def xao_guard_keep_all(forms: list[Any]):
    n = xao_prog_ast_size(forms)
    return (forms, [xao_count_defuns(forms, 0), 0, 0, n, n, 0], None)

# Guarded optimizer over a precomputed resolution with the literal-get law on outside the certifying modes.
def xao_optimize_program_guarded_res(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, res: list[Any]):
    return xao_optimize_program_guarded_res_lg(forms, laws, max_iters, node_cap, require_lean_cert, res, al_bool((not al_truthy(require_lean_cert))))

# Guarded optimizer over a precomputed resolution. Fails closed (nothing rewritten) on an unresolved import, on a
# trait or impl it cannot read or a reserved space-led declaration (Wave-T15), or when a top-level macro call or
# macro-generating macro (here or in an imported file) may define, or shadow, any built-in; otherwise defs that call
# known macros are kept verbatim and restored by position. `litget` switches the literal-get law.
def xao_optimize_program_guarded_res_lg(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, res: list[Any], litget: bool):
    if (al_truthy(al_at(res, 1)) or
        al_truthy(al_at(res, 4)) or
        al_truthy(xao_t15_unsafe_forms_p(forms))):
        return xao_guard_keep_all(forms)
    else:
        sc = xao_mg_scan_toplevel(forms, None, al_at(res, 0))
        macros = tail(sc)
        if al_truthy(head(sc)):
            return xao_guard_keep_all(forms)
        else:
            mod_exps1 = xao_collect_mod_exports_with_imps(forms, al_at(res, 2))
            mod_tdecls = (al_at(res, 5) if (al_len(res) > 5) else {})
            shadow = xao_shadow_merge(al_at(res, 3), xao_collect_top_shadow(forms, {}))
            if al_num_eq(al_len(macros), 0):
                return xao_optimize_program_cert_with_shadow_ex_tl(
                    forms,
                    laws,
                    max_iters,
                    node_cap,
                    require_lean_cert,
                    shadow,
                    mod_exps1,
                    mod_tdecls,
                    litget
                )
            else:
                pforms, n = xao_mg_protect_loop(forms, macros, None, 0)
                if al_num_eq(n, 0):
                    return xao_optimize_program_cert_with_shadow_ex_tl(
                        forms,
                        laws,
                        max_iters,
                        node_cap,
                        require_lean_cert,
                        shadow,
                        mod_exps1,
                        mod_tdecls,
                        litget
                    )
                else:
                    oforms, sv, crecs = xao_optimize_program_cert_with_shadow_ex_tl(
    pforms,
    laws,
    max_iters,
    node_cap,
    require_lean_cert,
    shadow,
    mod_exps1,
    mod_tdecls,
    litget
)
                    rr = xao_mg_restore_loop(forms, oforms, macros, None)
                    if (head(rr) is None):
                        return xao_guard_keep_all(forms)
                    else:
                        rforms = tail(rr)
                        onodes = xao_prog_ast_size(forms)
                        nnodes = (onodes if al_num_eq(al_at(sv, 1), 0) else xao_prog_ast_size(rforms))
                        return (rforms, [al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), onodes, nnodes, al_at(sv, 5)], crecs)

# Guarded optimizer resolving imports across dir and repeatable lib-dirs, failing closed on any unresolved or malformed import.
# !caps: (!fs-ro !try)
def xao_optimize_program_guarded_ex(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, dir: str, lib_dirs: XaoStrList):
    return xao_optimize_program_guarded_res(forms, laws, max_iters, node_cap, require_lean_cert, xao_mg_resolve(forms, dir, lib_dirs))

# Protect, optimize, and restore using entry directory dir with no additional --lib-dir search roots.
# !caps: (!fs-ro !try)
def xao_optimize_program_guarded(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, dir: str):
    return xao_optimize_program_guarded_ex(forms, laws, max_iters, node_cap, require_lean_cert, dir, None)

# one stderr note per custom law (not a built-in) that the differential check cannot evaluate
# !caps: (!io !fs)
def xao_law_notes_loop(laws: list[list[Any]], bmap: XaoSymSet):
    if (laws is None):
        return None
    else:
        if (xao_law_name(head(laws)) in bmap):
            None
        else:
            xao_law_unchecked_note(head(laws))
        return xao_law_notes_loop(tail(laws), bmap)

# Format the single-line OPT summary showing defun, rewrite, verified, custom, AST-node, and timing stats.
def xao_format_stats(dcnt: int, rcnt: int, vcnt: int, ucnt: int, custom: bool, onodes: int, nnodes: int, ms: int) -> str:
    return ("OPT defuns=" + str(dcnt) + " rewritten=" + str(rcnt) + " verified=" + str(vcnt) + ((" unverified_custom=" + str(ucnt)) if al_truthy(custom) else "") + " orig_nodes=" + str(onodes) + " opt_nodes=" + str(nnodes) + " ms=" + str(ms))

# CLI reader: parse a file, resolve its imports once, then reject dotted code and malformed ->> outside known
# macro-call arguments (precise unless the guard keeps the program verbatim); returns (t . #(forms res)) or (nil . msg).
# !caps: (!fs-ro !try)
def xao_parse_program_file(in_path: str, lib_dirs: XaoStrList) -> tuple[bool, Any]:
    rd = xa_try((lambda : read_file(in_path)))
    if (not al_eq(al_at(rd, 0), sym("ok"))):
        return cons(None, ("cannot read file: " + in_path))
    else:
        src = al_at(rd, 1)
        r = xao_parse_program_raw(src)
        if (head(r) is None):
            return cons(None, ("parse error in " + in_path + ": " + tail(r)))
        else:
            forms = tail(r)
            res = xao_mg_resolve(forms, xao_dirname(in_path), lib_dirs)
            err = xao_check_res(forms, src, res)
            if (err is None):
                return cons(True, [forms, res])
            else:
                return cons(None, ("parse error in " + in_path + ": " + err))

# Driver for --file mode: load laws, parse program, run guarded optimization, emit Lean cert, write output and stats.
# !caps: (!io !fs !try)
def xao_run_optimize_file(opts: XaoOptsMap) -> int:
    in_path = opts.get("file")
    laws_path = opts.get("laws")
    lean_proof_path = opts.get("emit-lean-proof")
    lib_dirs = reverse(opts.get("lib-dirs"))
    lib_err = xao_validate_lib_dirs(lib_dirs)
    if (in_path is None):
        return xao_err("missing --file <in.aln> (or pass --self-test / --list-builtin-laws / --help)")
    elif (not (lib_err is None)):
        return xao_err(lib_err)
    elif ((not (laws_path is None)) and (not (lean_proof_path is None))):
        return xao_err("--laws cannot be combined with --emit-lean-proof: custom uncertified laws cannot be emitted into a Lean 4 certificate")
    elif (not al_truthy(xao_regular_file_p(in_path))):
        return xao_err(("input file not found: " + in_path))
    else:
        t0 = sys_time_ns()
        base_laws = xao_builtin_laws()
        return xao_let_ok_or(
            xao_err,
            (laws(
                (
                    cons(True, base_laws)
                    if (laws_path is None)
                    else xao_let_ok(claws(xao_load_laws_file(laws_path))(), cons(True, xao_append_fast(base_laws, claws)))
                )
            ))(pf(xao_parse_program_file(in_path, lib_dirs))),
            (
                lambda iters, ncap, out_path, want_stats:
                    (
                        lambda oforms, sv, crecs:
                            (
                                lambda dcnt:
                                    (
                                        lambda rcnt:
                                            (
                                                lambda vcnt:
                                                    (
                                                        lambda onodes:
                                                            (
                                                                lambda nnodes:
                                                                    (
                                                                        lambda out_txt:
                                                                            (
                                                                                lambda ms:
                                                                                    (
                                                                                        lambda st_line:
                                                                                            ((xao_law_notes_loop(laws, xao_builtin_law_names_map()) if (not (laws_path is None)) else None), (
                                                                                                xao_write_stderr(("alien-opt: warning: custom laws from " + laws_path + " are TRUSTED, not proven (only a randomised integer sanity check ran); rewrites that use them are reported as unverified_custom=" + str(al_at(sv, 5)) + ", not verified\n"))
                                                                                                if (not (laws_path is None))
                                                                                                else None
                                                                                            ), (
                                                                                                write_file(lean_proof_path, xao_emit_lean_proof_text(crecs, laws))
                                                                                                if (not (lean_proof_path is None))
                                                                                                else None
                                                                                            ), (
                                                                                                (write_file(out_path, out_txt), (print(st_line) if al_truthy(want_stats) else None))[-1]
                                                                                                if (not (out_path is None))
                                                                                                else (xao_write_stdout(out_txt), (xao_write_stderr((st_line + "\n")) if al_truthy(want_stats) else None))[-1]
                                                                                            ), 0)[-1]
                                                                                    )(xao_format_stats(dcnt, rcnt, vcnt, al_at(sv, 5), al_bool((not (laws_path is None))), onodes, nnodes, ms))
                                                                            )(xao_ms_since(t0))
                                                                    )(xao_format_out(oforms))
                                                            )(al_at(sv, 4))
                                                    )(al_at(sv, 3))
                                            )(al_at(sv, 2))
                                    )(al_at(sv, 1))
                            )(al_at(sv, 0))
                    )(*(xao_optimize_program_guarded_res_lg(al_at(pf, 0), laws, iters, ncap, al_bool((not (lean_proof_path is None))), al_at(pf, 1), (al_bool((lean_proof_path is None)) and al_bool((not al_truthy(opts.get("equiv-orig"))))))))
            )(opts.get("iters"), opts.get("node-cap"), opts.get("out"), opts.get("stats"))
        )

# Exported CLI entrypoint dispatching help, built-in law listing, self-test, and file optimization modes.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main():
    argv = sys_argv()
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xao_err("no arguments given (use --help for usage)")
    else:
        return xao_let_ok_or(
            xao_err,
            (opts(xao_parse_args_loop(args, xao_default_opts())))(),
            (xao_print_help() if al_truthy(opts.get("help")) else (xao_list_builtin_laws(True) if al_truthy(opts.get("list-builtin-law-definitions")) else (xao_list_builtin_laws(None) if al_truthy(opts.get("list-builtin-laws")) else (xao_run_self_test_in_guarded(opts.get("self-test-in")) if al_truthy(opts.get("self-test-in")) else (xao_run_self_test() if al_truthy(opts.get("self-test")) else xao_run_optimize_file(opts))))))
        )

