# [Alien pure view (python) | 9 fns, 0 structs | 2 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Positive Pillar C program exercising linear lengths and all six builtins across modelled families.
# local
def xal_st_t21c_pos_src() -> str:
    return ("(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" + "  (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432))\n" + "  (vec-append a b))\n" + "(def join-lit () -> (i64-vec 9)\n" + "  (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))\n" + "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N))\n" + "  (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724))\n" + "  (vec-append a b))\n" + "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N))\n" + "  (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456))\n" + "  (vec-append a b))\n" + "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n" + "  (requires (<= (+ (vec-len a) (vec-len b)) 33554432))\n" + "  (vec-append a b))\n" + "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1))\n" + "  (requires (< (i64-vec-len v) 33554432))\n" + "  (vec-push v x))\n" + "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1))\n" + "  (requires (< (i64-vec-len v) 33554432))\n" + "  (vec-push v 9223372036854775807))\n" + "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1))\n" + "  (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807)))\n" + "  (vec-push v x))\n" + "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1))\n" + "  (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647)))\n" + "  (vec-push v x))\n" + "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1))\n" + "  (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255)))\n" + "  (vec-push v x))\n" + "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec\n" + "  (requires (< (f32-vec-len v) 134217724))\n" + "  (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1)))\n" + "  (vec-push v x))\n" + "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64\n" + "  (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v))))\n" + "  (ensures (= result (- hi lo)))\n" + "  (i64-vec-len (vec-sub v lo hi)))\n" + "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64\n" + "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n" + "  (ensures (= result k))\n" + "  (i64-vec-len (vec-take v k)))\n" + "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64\n" + "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n" + "  (ensures (= result (- (i64-vec-len v) k)))\n" + "  (i64-vec-len (vec-drop v k)))\n" + "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1))\n" + "  (vec-tail v))\n" + "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N)\n" + "  (requires (< (i64-vec-len v) 33554432))\n" + "  (vec-tail (vec-push v x)))\n" + "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N)\n" + "  (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v))))\n" + "  (vec-append (vec-take v k) (vec-drop v k)))\n" + "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N)\n" + "  (vec-tail a))\n" + "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N)\n" + "  (requires (< (i64-vec-len a) 33554432))\n" + "  (vec-push a 0))\n" + "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64\n" + "  (ensures (= result (* 2 (i64-vec-len a))))\n" + "  (i64-vec-len b))\n" + "(def c5 ((a (i64-vec (+ 2 3)))) -> i64\n" + "  (ensures (= result 5))\n" + "  (i64-vec-len a))\n" + "(def (push-append-sub M N) ((a (i64-vec M)) (b (i64-vec N)) (x (i64 p (and (>= p 0) (<= p 10))))) -> (i64-vec (+ M N))\n" + "  (requires (and (<= (i64-vec-len a) 1000) (<= (i64-vec-len b) 1000)))\n" + "  (let ((j (vec-push (vec-append a b) x)))\n" + "    (vec-sub j 0 (+ (i64-vec-len a) (i64-vec-len b)))))\n")

# Extraction-time fail-closed rejections (C10, C1/C2/C7/C8, nested/union lengths, family/element mismatches).
# local
def xal_st_t21c_extract_negs() -> list[tuple[str, str]]:
    return [
        cons(
            "(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))",
            "Unmodelled length obligation"
        ),
        cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
        cons(
            "(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
            "Unmodelled length obligation"
        ),
        cons(
            "(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
            "float-lane anchor"
        ),
        cons(
            "(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))",
            "Unmodelled length obligation"
        ),
        cons(
            "(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))",
            "Unmodelled length obligation"
        ),
        cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
        cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
        cons(
            "(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))",
            "Unmodelled length obligation"
        ),
        cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
        cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
        cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
        cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
        cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator"),
        cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "top level"),
        cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "top level"),
        cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "top level"),
        cons(
            "(def (let-lin-bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec M) (let (((j (i64-vec (+ M N))) a)) j))",
            "malformed or duplicate let bindings"
        ),
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))",
            "family mismatch"
        ),
        cons("(def bad ((v f32-vec)) -> f32-vec (vec-push v \"bad\"))", "element type mismatch")
    ]

# Kernel-refuted Pillar C negatives: pair of (Alien source . expected checked Lean call substring).
# local
def xal_st_t21c_kernel_negs() -> list[tuple[str, str]]:
    return [
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))",
            "aVecAppendChecked 33554432"
        ),
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))",
            "aVecAppendChecked 33554432"
        ),
        cons(
            "(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))",
            "aVecPushChecked 33554432"
        ),
        cons(
            "(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
            "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"
        ),
        cons(
            "(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))",
            "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"
        ),
        cons(
            "(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))",
            "aVecPushIntChecked 134217724 (-2147483648) 2147483647"
        ),
        cons(
            "(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))",
            "aVecPushIntChecked 268435456 0 255"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (i64-vec-len (vec-sub v lo hi)))",
            "aVecSubChecked"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))",
            "aVecTakeChecked"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))",
            "aVecDropChecked"
        ),
        cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "aVecTailChecked"),
        cons(
            "(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))",
            "theorem bad_spec"
        )
    ]

# Verify every extraction-time negative fails with its intended diagnostic substring.
# local
def xal_st_t21c_chk_negs(cases: list[tuple[str, str]], n: int) -> tuple[bool, Any]:
    if (cases is None):
        return cons(True, n)
    else:
        c = head(cases)
        pr = xal_parse_lisp(head(c))
        if (head(pr) is None):
            return cons(None, ("parse failed unexpectedly: " + head(c)))
        else:
            ok, msg, _dc, _lc = xal_translate_program_opts(tail(pr), "T21cNeg", None)
            if al_truthy(ok):
                return cons(None, ("unexpectedly extracted: " + head(c)))
            elif (not al_truthy(xal_str_contains_p(msg, tail(c)))):
                return cons(None, ("wrong diagnostic '" + msg + "' (expected '" + tail(c) + "') in: " + head(c)))
            else:
                return xal_st_t21c_chk_negs(tail(cases), al_wrap((n + 1)))

# Verify every kernel-negative extracts cleanly with 0 sorry and contains its intended Lean obligation.
# local
def xal_st_t21c_chk_knegs(cases: list[tuple[str, str]], use_pre: bool, n: int) -> tuple[bool, Any]:
    if (cases is None):
        return cons(True, n)
    else:
        c = head(cases)
        pr = xal_parse_lisp(head(c))
        if (head(pr) is None):
            return cons(None, ("kneg parse failed: " + head(c)))
        else:
            ok, code, _dc, _lc = xal_translate_program_opts(tail(pr), "T21cKNeg", use_pre)
            if (ok is None):
                return cons(None, ("kneg failed to extract: " + code + " in: " + head(c)))
            elif al_truthy(xal_str_contains_p(code, "sorry")):
                return cons(None, ("kneg emitted sorry in: " + head(c)))
            elif (not al_truthy(xal_str_contains_p(code, tail(c)))):
                return cons(None, ("kneg missing intended obligation '" + tail(c) + "' in: " + head(c)))
            else:
                return xal_st_t21c_chk_knegs(tail(cases), use_pre, al_wrap((n + 1)))

# Confirm the positive Lean extraction contains every expected theorem and checked operation with 0 sorry.
# local
def xal_st_t21c_pos_model_ok_p(code: str) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                xal_str_contains_p(code, "aVecTailChecked")
                                                                                                                if al_truthy(xal_str_contains_p(code, "aVecDropChecked"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xal_str_contains_p(code, "aVecTakeChecked"))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xal_str_contains_p(code, "aVecSubChecked"))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xal_str_contains_p(code, "aVecPushIntChecked"))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xal_str_contains_p(code, "aVecPushChecked"))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xal_str_contains_p(code, "aVecAppendChecked"))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xal_str_contains_p(code, "theorem c5_spec"))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xal_str_contains_p(code, "theorem dbl_spec"))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xal_str_contains_p(code, "theorem grow1_spec"))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xal_str_contains_p(code, "theorem drop1_spec"))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xal_str_contains_p(code, "theorem split_join_spec"))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xal_str_contains_p(code, "theorem push_tail_spec"))
                                                                    else None
                                                                )
                                                                if al_truthy(xal_str_contains_p(code, "theorem my_tail_spec"))
                                                                else None
                                                            )
                                                            if al_truthy(xal_str_contains_p(code, "theorem drop_v_spec"))
                                                            else None
                                                        )
                                                        if al_truthy(xal_str_contains_p(code, "theorem take_v_spec"))
                                                        else None
                                                    )
                                                    if al_truthy(xal_str_contains_p(code, "theorem slice_v_spec"))
                                                    else None
                                                )
                                                if al_truthy(xal_str_contains_p(code, "theorem push_f32_spec"))
                                                else None
                                            )
                                            if al_truthy(xal_str_contains_p(code, "theorem push_u8_spec"))
                                            else None
                                        )
                                        if al_truthy(xal_str_contains_p(code, "theorem push_i32_spec"))
                                        else None
                                    )
                                    if al_truthy(xal_str_contains_p(code, "theorem push_i64_int_spec"))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(code, "theorem push_i64_max_spec"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(code, "theorem push_i64_spec"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(code, "theorem join_vec_spec"))
                        else None
                    )
                    if al_truthy(xal_str_contains_p(code, "theorem join_u8_spec"))
                    else None
                )
                if al_truthy(xal_str_contains_p(code, "theorem join_i32_spec"))
                else None
            )
            if al_truthy(xal_str_contains_p(code, "theorem join_i64_spec"))
            else None
        )
        if (not al_truthy(xal_str_contains_p(code, "sorry")))
        else None
    )

# Extract only source strings from (src . marker) kernel-negative pairs for live Lean batching.
# local
def xal_st_t21c_kneg_srcs(cases: list[tuple[str, str]], acc: list[str]) -> list[str]:
    if (cases is None):
        return reverse(acc)
    else:
        return xal_st_t21c_kneg_srcs(tail(cases), cons(head(head(cases)), acc))

# Prepare Wave-T21 Pillar C Lean 4 jobs: extraction checks run always; kernel checks run when lean is installed.
# !caps: !fs
def xal_st_prep_t21c(lean_bin, tmp_dir, use_pre):
    nr = xal_st_t21c_chk_negs(xal_st_t21c_extract_negs(), 0)
    kn = xal_st_t21c_kernel_negs()
    kr = (xal_st_t21c_chk_knegs(kn, use_pre, 0) if al_truthy(head(nr)) else cons(True, 0))
    pr = (
        xal_parse_lisp(xal_st_t21c_pos_src())
        if (al_truthy(head(nr)) and al_truthy(head(kr)))
        else cons(None, "")
    )
    if (head(nr) is None):
        return [sym("done"), None, ("T21C negative extraction failed: " + tail(nr))]
    elif (head(kr) is None):
        return [sym("done"), None, ("T21C kernel-neg extraction failed: " + tail(kr))]
    elif (head(pr) is None):
        return [sym("done"), None, ("T21C positive parse failed: " + tail(pr))]
    else:
        ok, code, dc, _lc = xal_translate_program_opts(tail(pr), "T21cTest", use_pre)
        if (ok is None):
            return [sym("done"), None, ("T21C positive extraction failed: " + code)]
        elif (not al_truthy(xal_st_t21c_pos_model_ok_p(code))):
            return [
                sym("done"),
                None,
                "T21C positive extraction missing expected theorem or checked op (or emitted sorry)"
            ]
        elif (lean_bin is None):
            return [sym("skip")]
        else:
            p = (tmp_dir + "/t21c_pos.lean")
            thms = xal_st_count_occ(code, "\ntheorem ", 0, 0)
            nb = (write_file(p, code), xal_st_prep_neg_batches(xal_st_t21c_kneg_srcs(kn, None), tmp_dir, "T21cNeg", 0, None, None))[-1]
            return [sym("run"), cons(["t21c_pos", p], head(nb)), [p, dc, thms, tail(nr), tail(kr), tail(nb)]]

# Verify live Lean 4.36.0 results for Wave-T21 Pillar C (0 sorry, 0 sorryAx, 0 warnings, all knegs refuted).
# !caps: (!io !exec)
def xal_st_finish_t21c(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("t21c-linear-vecn-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("t21c-linear-vecn-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21c_pos", al_at(st, 0), use_pre)
        ok_pos = (
            (
                xal_st_no_warn_p(nth(1, ex), nth(2, ex))
                if al_truthy(xal_st_no_sorry_ax_p(nth(1, ex), nth(2, ex)))
                else None
            )
            if al_num_eq(nth(0, ex), 0)
            else None
        )
        ok_neg = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(st, 5), use_pre)
        ok = (ok_neg if al_truthy(ok_pos) else None)
        return xal_st_report(
            "t21c-linear-vecn-lean4",
            ok,
            (
                ("exit=0 sorry=0 sorryAx=0 warnings=0 defuns=" + str(al_at(st, 1)) + " theorems=" + str(al_at(st, 2)) + " extract_rejected=" + str(al_at(st, 3)) + "/" + str(al_at(st, 3)) + " kernel_refuted=" + str(al_at(st, 4)) + "/" + str(al_at(st, 4)))
                if al_truthy(ok)
                else ("exit=" + str(nth(0, ex)) + " ok_pos=" + str(ok_pos) + " ok_neg=" + str(ok_neg) + " out=" + nth(1, ex) + " err=" + nth(2, ex))
            )
        )

