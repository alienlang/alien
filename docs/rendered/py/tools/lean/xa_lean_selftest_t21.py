# [Alien pure view (python) | 26 fns, 0 structs | 6 effectful]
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# alien-lean only: a measured cycle through a dispatcher becomes a fuel-indexed `mutual` block, from which no
# contract theorem is extracted (fail closed), so the cycle never yields an unproved claim.
# local
def xal_st_t21_extra_bad():
    return [
        [
            "t21_dyn_rec_measured",
            ("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))" + " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))" + " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))" + " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
            "cannot extract contract for walk"
        ],
        [
            "t21_rf_bad_cond_capture",
            "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ],
        [
            "t21_rf_bad_cond_let_capture",
            "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ],
        [
            "t21_rf_bad_alias_cond_capture",
            "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ],
        [
            "t21_rf_bad_callhead_not",
            "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
            "purity violation in defun f: disallowed or unmodeled op (x ...)"
        ],
        [
            "t21_rf_bad_callhead_fn",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
            "purity violation in defun h: disallowed or unmodeled op (x ...)"
        ],
        [
            "t21_rf_bad_rp_callhead",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
            "purity violation in defun h: disallowed or unmodeled op (__xa_rf0 ...)"
        ]
    ]

# Extract one corpus program (sliced to `roots` when non-nil): `(vec ok lean-text-or-error)`.
# local
def xal_st_t21_extract(src: str, mod: str, use_pre, roots):
    p = xal_parse_lisp(src)
    if (head(p) is None):
        return [None, tail(p)]
    else:
        ok, c, _dc, _lc = xal_translate_program_roots(tail(p), mod, use_pre, roots)
        return [ok, c]

# alien-lean only: a pack site inside a parameter refinement of a function outside `--roots` still joins the
# closed set (the walk covers parameter predicates), so the sliced extraction keeps the variant and refutes the claim.
# local
def xal_st_t21_extra_refuted():
    return [
        [
            "t21_neg_dyn_param_pred_pack_roots",
            ("(trait (Get a) (get-val ((x a)) -> i64)) (struct One (v i64)) (struct Two (v i64))" + " (impl (Get One) (def get-val ((x One)) -> i64 1)) (impl (Get Two) (def get-val ((x Two)) -> i64 2))" + " (def run ((d (dyn Get))) -> (i64 (= result 1)) (get-val d))" + " (def sneaky ((x i64 (> (run (pack-dyn Get (make-Two 0))) 0))) -> i64 x)"),
            "run_spec",
            "¬ (run_typed (XaDynGet.__xa_dync_get__two (Two.mk 0)) = 1)",
            ["run"]
        ]
    ]

# Every fail-closed case is rejected at extraction with its diagnostic: `(cons ok count-or-detail)`.
# local
def xal_st_t21_chk_bad(cases, n: int):
    if (cases is None):
        return cons(True, n)
    else:
        c = head(cases)
        r = xal_st_t21_extract(al_at(c, 1), "T21Bad", None, None)
        if al_truthy(al_at(r, 0)):
            return cons(None, ("accepted fail-closed case " + al_at(c, 0)))
        elif (not al_truthy(xal_str_contains_p(al_at(r, 1), al_at(c, 2)))):
            return cons(
                None,
                (al_at(c, 0) + ": wrong diagnostic (" + al_at(r, 1) + ") expected (" + al_at(c, 2) + ")")
            )
        else:
            return xal_st_t21_chk_bad(tail(cases), al_wrap((n + 1)))

# 1-based line number of a byte offset.
# local
def xal_st_t21_line_of(s: str, off: int, i: int, n: int) -> int:
    if (i >= off):
        return n
    elif al_num_eq(al_at(s, i), 10):
        return xal_st_t21_line_of(s, off, al_wrap((i + 1)), al_wrap((n + 1)))
    else:
        return xal_st_t21_line_of(s, off, al_wrap((i + 1)), n)

# Byte span `(cons start end)` of a contract theorem block: from its `set_option ... in` prefix (when present) to
# the end of its `#print axioms` line; nil when absent.
# local
def xal_st_t21_block(s: str, spec: str):
    i = string_find(s, ("theorem " + spec + " "), 0)
    pfx = "set_option linter.unusedSimpArgs false in\n"
    j = (-1 if (i < 0) else string_find(s, ("#print axioms " + spec + "\n"), i))
    if ((i < 0) or (j < 0)):
        return None
    elif ((i >= al_len(pfx)) and al_equal(al_sub(s, al_wrap((i - al_len(pfx))), i), pfx)):
        return cons(al_wrap((i - al_len(pfx))), al_wrap((j + al_len(("#print axioms " + spec + "\n")))))
    else:
        return cons(i, al_wrap((j + al_len(("#print axioms " + spec + "\n")))))

# Offset of the last `\nend ` (the namespace close), or -1.
# local
def xal_st_t21_last_end(s: str, from_: int, last: int) -> int:
    k = string_find(s, "\nend ", from_)
    if (k < 0):
        return last
    else:
        return xal_st_t21_last_end(s, al_wrap((k + 1)), k)

# Companion witness file: the negative's own extraction with its failing theorem removed and the claim's negation
# on a concrete packed value proved by `decide`, with its axiom audit.
# local
def xal_st_t21_witness(s: str, spec: str, wname: str, prop: str):
    b = xal_st_t21_block(s, spec)
    if (b is None):
        return None
    else:
        s2 = (al_sub(s, 0, head(b)) + al_sub(s, tail(b), al_len(s)))
        k = xal_st_t21_last_end(s2, 0, -1)
        if (k < 0):
            return None
        else:
            return (al_sub(s2, 0, al_wrap((k + 1))) + "theorem " + wname + " : " + prop + " := by decide\n#print axioms " + wname + "\n\n" + al_sub(s2, al_wrap((k + 1)), al_len(s2)))

# Lean error line numbers `<file>:<L>:<C>: error` in a combined output.
# local
def xal_st_t21_err_lines(out: str, from_: int, acc):
    k = string_find(out, ": error", from_)
    if (k < 0):
        return acc
    else:
        return xal_st_t21_err_lines(out, al_wrap((k + 7)), cons(xal_st_t21_err_line(out, k), acc))

# Parse the `<L>` of the `:<L>:<C>: error` ending at `k` (or -1).
# local
def xal_st_t21_err_line(out: str, k: int) -> int:
    c1 = xal_st_t21_back_colon(out, al_wrap((k - 1)))
    c0 = (-1 if (c1 < 0) else xal_st_t21_back_colon(out, al_wrap((c1 - 1))))
    if (c0 < 0):
        return -1
    else:
        return xal_st_t21_uint(out, al_wrap((c0 + 1)), c1, 0)

# Nearest `:` at or before `i` (stopping at a newline), or -1.
# local
def xal_st_t21_back_colon(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 58):
        return i
    elif al_num_eq(al_at(s, i), 10):
        return -1
    else:
        return xal_st_t21_back_colon(s, al_wrap((i - 1)))

# Decimal value of `s[i..j)`, or -1 when it is not all digits.
# local
def xal_st_t21_uint(s: str, i: int, j: int, acc: int) -> int:
    if (i >= j):
        if (j > 0):
            return acc
        else:
            return -1
    elif ((al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xal_st_t21_uint(s, al_wrap((i + 1)), j, al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48)))))
    else:
        return -1

# True when a refuted run failed, every error lies inside the named theorem block, and at least one error exists.
# local
def xal_st_t21_named_fail_p(text: str, spec: str, rc: int, out: str) -> bool:
    b = xal_st_t21_block(text, spec)
    ls = xal_st_t21_err_lines(out, 0, None)
    return (
        (
            (
                xal_st_t21_all_in_p(ls, xal_st_t21_line_of(text, head(b), 0, 1), xal_st_t21_line_of(text, tail(b), 0, 1))
                if (not (ls is None))
                else None
            )
            if (not (b is None))
            else None
        )
        if (not al_num_eq(rc, 0))
        else None
    )

# Every line number lies in `[lo, hi]`.
# local
def xal_st_t21_all_in_p(ls, lo: int, hi: int) -> bool:
    if (ls is None):
        return True
    elif ((head(ls) >= lo) and (head(ls) <= hi)):
        return xal_st_t21_all_in_p(tail(ls), lo, hi)
    else:
        return None

# Only the standard axioms (`propext`, `Classical.choice`, `Quot.sound`) appear in `#print axioms` reports.
# local
def xal_st_t21_std_axioms_p(out: str, from_: int) -> bool:
    k = string_find(out, "depends on axioms: [", from_)
    if (k < 0):
        return True
    else:
        e = string_find(out, "]", k)
        return (
            (
                xal_st_t21_std_axioms_p(out, e)
                if al_truthy(xal_st_t21_ax_list_ok_p(al_sub(out, al_wrap((k + 20)), e), 0))
                else None
            )
            if (e > k)
            else None
        )

# Each comma-separated axiom (whitespace ignored) is standard.
# local
def xal_st_t21_ax_list_ok_p(s: str, i: int) -> bool:
    c = string_find(s, ",", i)
    e = (al_len(s) if (c < 0) else c)
    nm = xal_st_t21_trim(al_sub(s, i, e))
    return (
        (True if (c < 0) else xal_st_t21_ax_list_ok_p(s, al_wrap((c + 1))))
        if (al_equal(nm, "propext") or al_equal(nm, "Classical.choice") or al_equal(nm, "Quot.sound"))
        else None
    )

# Strip spaces, tabs, CR and LF from both ends.
# local
def xal_st_t21_trim(s: str) -> str:
    n = al_len(s)
    if al_num_eq(n, 0):
        return s
    elif al_truthy(xal_st_t21_ws_p(al_at(s, 0))):
        return xal_st_t21_trim(al_sub(s, 1, n))
    elif al_truthy(xal_st_t21_ws_p(al_at(s, al_wrap((n - 1))))):
        return xal_st_t21_trim(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return s

# Whitespace byte.
# local
def xal_st_t21_ws_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 32)) or
        (al_bool(al_num_eq(c, 9)) or (al_bool(al_num_eq(c, 10)) or al_bool(al_num_eq(c, 13))))
    )

# Write extracted positives: `(cons ok (list (vec key path)...))` or `(cons nil detail)`.
# local
# !caps: !fs
def xal_st_t21_prep_pos(cases, tmp_dir, use_pre, k: int, acc):
    if (cases is None):
        return cons(True, reverse(acc))
    else:
        c = head(cases)
        r = xal_st_t21_extract(al_at(c, 1), ("T21Pos" + str(k)), use_pre, None)
        if (not al_truthy(al_at(r, 0))):
            return cons(None, (al_at(c, 0) + " failed to extract: " + al_at(r, 1)))
        else:
            f = (tmp_dir + "/t21_pos_" + str(k) + ".lean")
            write_file(f, al_at(r, 1))
            return xal_st_t21_prep_pos(tail(cases), tmp_dir, use_pre, al_wrap((k + 1)), cons([("t21_pos_" + str(k)), f], acc))

# Write extracted negatives and their witnesses: entries `(vec key path text spec wkey wpath name)`.
# local
# !caps: !fs
def xal_st_t21_prep_neg(cases, tmp_dir, use_pre, k: int, acc):
    if (cases is None):
        return cons(True, reverse(acc))
    else:
        c = head(cases)
        r = xal_st_t21_extract(al_at(c, 1), ("T21Neg" + str(k)), use_pre, (al_at(c, 4) if (al_len(c) > 4) else None))
        if (not al_truthy(al_at(r, 0))):
            return cons(None, (al_at(c, 0) + " failed to extract: " + al_at(r, 1)))
        else:
            key = ("t21_neg_" + str(k))
            f = (tmp_dir + "/" + key + ".lean")
            wtext = (
                None
                if (al_at(c, 3) is None)
                else xal_st_t21_witness(al_at(r, 1), al_at(c, 2), (al_at(c, 0) + "_witness"), al_at(c, 3))
            )
            wf = (tmp_dir + "/" + key + "_wit.lean")
            if ((not (al_at(c, 3) is None)) and (wtext is None)):
                return cons(None, (al_at(c, 0) + ": theorem " + al_at(c, 2) + " not found in the extraction"))
            else:
                write_file(f, al_at(r, 1))
                if (wtext is None):
                    None
                else:
                    write_file(wf, wtext)
                return xal_st_t21_prep_neg(tail(cases), tmp_dir, use_pre, al_wrap((k + 1)), cons(
                    [key, f, al_at(r, 1), al_at(c, 2), (None if (wtext is None) else (key + "_wit")), wf, al_at(c, 0)],
                    acc
                ))

# Lean jobs `(list key path)` of positives, negatives and witnesses.
# local
def xal_st_t21_jobs(pos, neg, acc):
    if (not (pos is None)):
        return xal_st_t21_jobs(tail(pos), neg, cons([al_at(head(pos), 0), al_at(head(pos), 1)], acc))
    elif (not (neg is None)):
        n = head(neg)
        return xal_st_t21_jobs(None, tail(neg), (
            lambda a1:
                (a1 if (al_at(n, 4) is None) else cons([al_at(n, 4), al_at(n, 5)], a1))
        )(cons([al_at(n, 0), al_at(n, 1)], acc)))
    else:
        return reverse(acc)

# Prepare the Wave-T21 suite: fail-closed extraction checks, then the live Lean jobs.
# !caps: !fs
def xal_st_prep_t21(lean_bin, tmp_dir, use_pre):
    br = xal_st_t21_chk_bad(xat21_app(xat21_st_bad(), xal_st_t21_extra_bad()), 0)
    if (head(br) is None):
        return [sym("done"), None, ("T21 fail-closed extraction failed: " + tail(br))]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        pr = xal_st_t21_prep_pos(xat21_st_good(), tmp_dir, use_pre, 0, None)
        nr = xal_st_t21_prep_neg(xat21_app(xat21_st_refuted(), xal_st_t21_extra_refuted()), tmp_dir, use_pre, 0, None)
        if (head(pr) is None):
            return [sym("done"), None, ("T21 positive: " + tail(pr))]
        elif (head(nr) is None):
            return [sym("done"), None, ("T21 negative: " + tail(nr))]
        else:
            return [sym("run"), xal_st_t21_jobs(tail(pr), tail(nr), None), [tail(pr), tail(nr), tail(br)]]

# A clean run: exit 0, no sorry / sorryAx, no warnings, standard axioms only.
# local
def xal_st_t21_clean_p(e) -> bool:
    return (
        (
            (
                xal_st_t21_std_axioms_p((nth(1, e) + "\n" + nth(2, e)), 0)
                if al_truthy(xal_st_no_warn_p(nth(1, e), nth(2, e)))
                else None
            )
            if al_truthy(xal_st_no_sorry_ax_p(nth(1, e), nth(2, e)))
            else None
        )
        if al_num_eq(nth(0, e), 0)
        else None
    )

# Check positives: the first failing key, or nil.
# local
# !caps: !exec
def xal_st_t21_fin_pos(pos, lean_bin, tmp_dir, res_map, use_pre):
    if (pos is None):
        return None
    elif al_truthy(xal_st_t21_clean_p(xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at(head(pos), 0), al_at(head(pos), 1), use_pre))):
        return xal_st_t21_fin_pos(tail(pos), lean_bin, tmp_dir, res_map, use_pre)
    else:
        return al_at(head(pos), 0)

# Check negatives and witnesses: `(vec first-failure refuted witnesses)`.
# local
# !caps: !exec
def xal_st_t21_fin_neg(neg, lean_bin, tmp_dir, res_map, use_pre, nr: int, nw: int):
    if (neg is None):
        return [None, nr, nw]
    else:
        n = head(neg)
        e = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at(n, 0), al_at(n, 1), use_pre)
        ok = xal_st_t21_named_fail_p(al_at(n, 2), al_at(n, 3), nth(0, e), (nth(1, e) + "\n" + nth(2, e)))
        w = (
            None
            if (al_at(n, 4) is None)
            else xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at(n, 4), al_at(n, 5), use_pre)
        )
        wok = (True if (w is None) else xal_st_t21_clean_p(w))
        if (not al_truthy(ok)):
            return [(al_at(n, 6) + " was not refuted at " + al_at(n, 3) + " (rc " + str(nth(0, e)) + ")"), nr, nw]
        elif (not al_truthy(wok)):
            return [(al_at(n, 6) + " witness failed: " + nth(2, w) + nth(1, w)), nr, nw]
        else:
            return xal_st_t21_fin_neg(tail(neg), lean_bin, tmp_dir, res_map, use_pre, al_wrap((nr + 1)), (nw if (w is None) else al_wrap((nw + 1))))

# Report the Wave-T21 live Lean 4 suite.
# !caps: (!io !exec)
def xal_st_finish_t21(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("t21d-dyn-refines-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("t21d-dyn-refines-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        pf = xal_st_t21_fin_pos(al_at(st, 0), lean_bin, tmp_dir, res_map, use_pre)
        nf = xal_st_t21_fin_neg(al_at(st, 1), lean_bin, tmp_dir, res_map, use_pre, 0, 0)
        pass_ = (al_bool((pf is None)) and al_bool((al_at(nf, 0) is None)))
        return xal_st_report(
            "t21d-dyn-refines-lean4",
            pass_,
            (("exit=0 sorry=0 sorryAx=0 warnings=0 std_axioms=t positive_files=" + str(xal_proper_list_len(al_at(st, 0))) + " kernel_refuted=" + str(al_at(nf, 1)) + "/" + str(xal_proper_list_len(al_at(st, 1))) + " decide_witnesses=" + str(al_at(nf, 2)) + " extract_rejected=" + str(al_at(st, 2))) if al_truthy(pass_) else (al_at(nf, 0) if (pf is None) else ("positive failed: " + pf)))
        )

