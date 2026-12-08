# [Alien pure view (python) | 16 fns, 0 structs | 5 effectful]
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

# Positive Wave-T21A program covering i64, f64, str, custom field, generic, phantom, chained, refined,
# nested struct field with refined newtype, carrier form, and traits on nominal newtypes.
# local
def xal_st_t21a_pos_src() -> str:
    return ("(newtype UserId i64)\n" + "(newtype OrderId i64)\n" + "(newtype Meters f64)\n" + "(newtype Price f64 amount)\n" + "(newtype Name str)\n" + "(newtype (Tagged a) a)\n" + "(struct User (u i64))\n" + "(newtype (Id a) i64)\n" + "(newtype A i64)\n" + "(newtype B A)\n" + "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(struct Server (port Port))\n" + "(struct Pt (x i64))\n" + "(newtype Wrap Pt)\n" + "(newtype Flag bool)\n" + "(data Ep (Tcp (p Port)) (Udp (n i64)))\n" + "(struct carid (val (__xa_ntbase i64)))\n" + "(struct carport (val (__xa_ntbase i64) (and (>= val 1) (<= val 65535))))\n" + "(trait (Tag a) (tag-num ((x a)) -> i64))\n" + "(impl (Tag UserId) (def tag-num ((x UserId)) -> i64 (userid-val x)))\n" + "(impl (Tag OrderId) (def tag-num ((x OrderId)) -> i64 (+ (orderid-val x) 1)))\n" + "(def rt-uid ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n" + "(def upd-uid ((u UserId) (y i64)) -> i64 (ensures (= result y)) (userid-val (userid-with-val u y)))\n" + "(def id-m ((m Meters)) -> Meters (make-meters (meters-val m)))\n" + "(def id-pr ((p Price)) -> Price (price-with-amount p (price-amount p)))\n" + "(def name-len ((n Name)) -> i64 (ensures (= result (len (name-val n)))) (len (name-val n)))\n" + "(def rt-tag ((x i64)) -> i64 (ensures (= result x)) (tagged-val (make-tagged x)))\n" + "(def mk-ph ((x i64)) -> (Id User) (make-id x))\n" + "(def rt-ph ((x i64)) -> i64 (ensures (= result x)) (id-val (mk-ph x)))\n" + "(def rt-chain ((x i64)) -> i64 (ensures (= result x)) (a-val (b-val (make-b (make-a x)))))\n" + "(def rt-car ((x i64)) -> i64 (ensures (= result x)) (carid-val (make-carid x)))\n" + "(def ok-carport ((p Carport)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (carport-val p))\n" + "(def use-port ((p Port)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val p))\n" + "(def ok-80 () -> i64 (ensures (= result 80)) (port-val (make-port 80)))\n" + "(def mk-srv ((x i64)) -> Server (requires (and (>= x 1) (<= x 65535))) (make-Server (make-port x)))\n" + "(def srv-port ((s Server)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val (Server-port s)))\n" + "(def mk-ep ((p Port)) -> Ep (Tcp p))\n" + "(def ep-ok ((e Ep)) -> (i64 (>= result 1)) (match e ((Tcp p) (port-val p)) ((Udp n) 1)))\n" + "(def tag-u ((u UserId)) -> i64 (ensures (= result (userid-val u))) (tag-num u))\n" + "(def tag-o ((o OrderId)) -> i64 (ensures (= result (+ (orderid-val o) 1))) (tag-num o))\n" + "(def eq-uid ((u UserId) (v UserId)) -> bool (ensures (equal result (= (userid-val u) (userid-val v)))) (= u v))\n" + "(def same-uid ((u UserId)) -> UserId (ensures (= result u)) u)\n" + "(def eq-mk ((x i64) (y i64)) -> bool (ensures (equal result (= x y))) (= (make-userid x) (make-userid y)))\n" + "(def eq-name ((a Name) (b Name)) -> bool (ensures (equal result (equal (name-val a) (name-val b)))) (equal a b))\n" + "(def eq-port ((p Port) (q Port)) -> bool (ensures (equal result (= (port-val p) (port-val q)))) (= p q))\n" + "(def uid-p-ok ((u UserId)) -> bool (ensures (eq result t)) (userid-p u))\n" + "(def opt-uid ((u (? UserId))) -> i64 (ensures (>= result 0)) (if (null u) 0 (let ((v (userid-val u))) (if (>= v 0) v 0))))\n" + "(def mk-opt-uid ((x i64)) -> (? UserId) (ensures (if (null result) (< x 0) (= (userid-val result) x)))\n" + "  (if (< x 0) nil (make-userid x)))\n" + "(def use-opt-uid ((x i64)) -> i64 (ensures (>= result 0)) (opt-uid (make-userid x)))\n" + "(def eq-b ((x B) (y B)) -> bool (ensures (equal result (= (a-val (b-val x)) (a-val (b-val y))))) (= x y))\n" + "(def opt-port ((p (? Port))) -> i64 (ensures (>= result 1)) (if (null p) 1 (port-val p)))\n" + "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n" + "(def uid-p-req ((x i64)) -> bool (requires (> x 0)) (ensures (eq result t)) (userid-p (req-uid x)))\n")

# Kernel-rejected Wave-T24 paper cut A negatives: false claims over newtype `=` (chains included), `<n>-p` (whose
# operand keeps its callee `requires`), `(? N)` and `(? Port)` invariants, and an unguarded `make-port` under a
# nullable return or inside an equality.
# local
def xal_st_t24_knegs():
    nts = "(newtype UserId i64)\n(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n"
    return [
        [
            "t24_kneg_eq",
            "T24KNegEq",
            (nts + "(def bad ((u UserId) (v UserId)) -> bool (ensures (eq result t)) (= u v))\n")
        ],
        [
            "t24_kneg_eq_mk",
            "T24KNegEqMk",
            (nts + "(def bad ((x i64) (y i64)) -> bool (ensures (eq result t)) (= (make-userid x) (make-userid y)))\n")
        ],
        [
            "t24_kneg_pred",
            "T24KNegPred",
            (nts + "(def bad ((u UserId)) -> bool (ensures (not result)) (userid-p u))\n")
        ],
        [
            "t24_kneg_opt",
            "T24KNegOpt",
            (nts + "(def bad ((u (? UserId))) -> i64 (ensures (>= result 1)) (if (null u) 0 (userid-val u)))\n")
        ],
        [
            "t24_kneg_opt_port",
            "T24KNegOptPort",
            (nts + "(def bad ((x i64)) -> (? Port) (if (< x 0) nil (make-port x)))\n")
        ],
        [
            "t24_kneg_eq_port",
            "T24KNegEqPort",
            (nts + "(def bad ((x i64)) -> bool (= (make-port x) (make-port 5)))\n")
        ],
        [
            "t24_kneg_pred_req",
            "T24KNegPredReq",
            (nts + "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n" + "(def bad ((x i64)) -> bool (ensures (eq result t)) (userid-p (req-uid x)))\n")
        ],
        [
            "t24_kneg_opt_port_inv",
            "T24KNegOptPortInv",
            (nts + "(def bad ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 (port-val p)))\n")
        ],
        [
            "t24_kneg_chain_eq",
            "T24KNegChainEq",
            (nts + "(newtype A UserId)\n(def bad ((x A) (y A)) -> bool (ensures (eq result t)) (= x y))\n")
        ]
    ]

# Module-scoped newtype positive program (carrier form inside a module, affine `&Buf` and plain-base `&Ids` borrows).
# local
def xal_st_t21a_mod_src() -> str:
    return ("(module acct (export UserId make-userid userid-val Port make-port port-val)\n" + "  (newtype UserId i64)\n" + "  (struct port (val (__xa_ntbase (i64 p (and (>= p 1) (<= p 65535)))))))\n" + "(import acct)\n" + "(newtype Buf !i64-vec)\n" + "(def peek-buf ((b &Buf)) -> i64 (ensures (>= result 0)) (i64-vec-len (buf-val b)))\n" + "(newtype Ids i64-vec)\n" + "(def peek-ids ((m &Ids)) -> i64 (ensures (>= result 0)) (i64-vec-len (ids-val m)))\n" + "(def ok-mod ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n" + "(def ok-mport ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n")

# Kernel-rejected negative 1: `(make-port 0)` violates refined newtype obligation.
# local
def xal_st_t21a_kneg_zero() -> str:
    return ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(def bad () -> Port (make-port 0))\n")

# Kernel-rejected negative 2: passing an unrefined i64 into `make-port` without proving range.
# local
def xal_st_t21a_kneg_unref() -> str:
    return ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def bad ((x i64)) -> i64 (ensures (>= result 1)) (use-port (make-port x)))\n")

# Kernel-rejected negative 3 (`t21_neg_nt_refine_forge_any`): untyped `any` (`AVal`) law claiming `port-val`
# always satisfies `>= 1` must be refuted by the Lean kernel (on the erased AVal path, `port_val (AVal.int 0) = AVal.int 0`).
# local
def xal_st_t21a_kneg_forge_any() -> str:
    return ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(law forge-any (x) (>= (port-val x) 1) t)\n")

# Kernel-rejected negative 4 (C1): struct-based and bool-based newtype predicates MUST NOT prove constant `t` on `AVal`.
# local
def xal_st_t21a_kneg_wrap_p() -> str:
    return ("(struct Pt (x i64))\n" + "(newtype Wrap Pt)\n" + "(law bad-wrap (x) (wrap-p x) t)\n")

# Kernel-rejected negative 5 (C1): bool-based newtype predicate uses `aIsBoolMember`, never constant `aTrue`.
# local
def xal_st_t21a_kneg_flag_p() -> str:
    return ("(newtype Flag bool)\n" + "(law bad-flag (x) (flag-p x) t)\n")

# Extraction-rejected negatives `(vec source expected-substr)`: forge-through-any in defs, `->>` bad head, diagnostics.
# local
def xal_st_t21a_extract_negs():
    port = "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n"
    return [
        [
            (port + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def forge ((x any)) -> i64 (ensures (>= result 1)) (use-port x))\n"),
            "cannot extract contract for forge"
        ],
        [
            (port + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def forge ((x any)) -> i64 (use-port x))\n"),
            "untyped function 'forge' calls or references 'use-port'"
        ],
        [
            (port + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def forge (x) (use-port x))\n"),
            "untyped function 'forge' calls or references 'use-port'"
        ],
        ["(def bad ((x i64)) -> i64 (->> x newtype))\n", "Invalid ->> step"],
        ["(newtype or i64)\n", "newtype: invalid type name"],
        ["(newtype (Box tuple) (list tuple))\n", "newtype: invalid type parameter"],
        ["(newtype (Bad a a) a)\n", "newtype: duplicate type parameter"],
        ["(newtype Bad !nil)\n", "newtype: invalid base type"],
        ["(newtype Bad i64 p)\n", "newtype: invalid field name"],
        ["(newtype Bad i64 _)\n", "newtype: invalid field name"],
        ["(newtype A B) (newtype B A)\n", "newtype: cyclic newtype definition"],
        ["(newtype (Buf N) (vec i64 N))\n", "newtype: length parameter"],
        [
            ("(struct Pt (x i64)) (newtype Wrap Pt)\n" + "(def f ((x (or Wrap str))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
            "cannot extract contract for f"
        ],
        [
            ("(struct Pt (x i64)) (newtype Wrap Pt)\n" + "(def f ((x (? Wrap))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
            "cannot extract contract for f"
        ],
        [
            ("(newtype Flag bool)\n" + "(def f ((a Flag)) -> bool (ensures (eq result t)) (if (equal a (make-flag nil)) t (equal a (make-flag t))))\n"),
            "cannot extract contract for f"
        ]
    ]

# Checks every extraction-time negative case, returning `(cons ok count-or-detail)`.
# local
def xal_st_t21a_chk_negs(cases, n: int):
    if (cases is None):
        return cons(True, n)
    else:
        c = head(cases)
        src = al_at(c, 0)
        want = al_at(c, 1)
        pr = xal_parse_lisp(src)
        if (head(pr) is None):
            return cons(None, ("parse failed on negative: " + tail(pr)))
        else:
            ok, msg, _dc, _lc = xal_translate_program_opts(tail(pr), "T21aNeg", None)
            if al_truthy(ok):
                return cons(None, ("accepted negative case: " + src))
            elif (not al_truthy(xal_str_contains_p(msg, want))):
                return cons(None, ("wrong diagnostic (" + msg + ") expected (" + want + ")"))
            else:
                return xal_st_t21a_chk_negs(tail(cases), al_wrap((n + 1)))

# Verifies structural properties of extracted positive Lean code: typed `structure` without proof field,
# erased untyped `AVal` path (no `AVal.rawStruct` / `__struct_userid` / `__struct_port`), and 0 `sorry`.
# local
def xal_st_t21a_model_ok_p(c1: str, c2: str) -> bool:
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
                                                                                                                (
                                                                                                                    (
                                                                                                                        xal_str_contains_p(c2, "theorem peek_ids_spec")
                                                                                                                        if al_truthy(xal_str_contains_p(c2, "theorem peek_buf_spec"))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xal_str_contains_p(c2, "theorem ok_mport_spec"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xal_str_contains_p(c2, "theorem ok_mod_spec"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xal_str_contains_p(c1, "theorem uid_p_req_spec"))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xal_str_contains_p(c1, "theorem opt_port_spec"))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xal_str_contains_p(c1, "theorem eq_b_spec"))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xal_str_contains_p(c1, "theorem mk_opt_uid_spec"))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xal_str_contains_p(c1, "theorem opt_uid_spec"))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xal_str_contains_p(c1, "theorem uid_p_ok_spec"))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xal_str_contains_p(c1, "theorem eq_name_spec"))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xal_str_contains_p(c1, "theorem eq_uid_spec"))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xal_str_contains_p(c1, "theorem tag_u_spec"))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xal_str_contains_p(c1, "theorem ep_ok_spec"))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xal_str_contains_p(c1, "theorem srv_port_spec"))
                                                                    else None
                                                                )
                                                                if al_truthy(xal_str_contains_p(c1, "theorem use_port_spec"))
                                                                else None
                                                            )
                                                            if al_truthy(xal_str_contains_p(c1, "theorem rt_uid_spec"))
                                                            else None
                                                        )
                                                        if al_truthy(xal_str_contains_p(
                                                            c1,
                                                            "def flag_p (v : AVal) : AVal := if aIsBoolMember v then aTrue else AVal.nil"
                                                        ))
                                                        else None
                                                    )
                                                    if al_truthy(xal_str_contains_p(
                                                        c1,
                                                        "def wrap_p (v : AVal) : AVal := if (aIsRawStruct 0 \"__struct_pt\" 1) v then aTrue else AVal.nil"
                                                    ))
                                                    else None
                                                )
                                                if (not al_truthy(xal_str_contains_p(c1, "AVal.rawStruct 0 \"__struct_userid\"")))
                                                else None
                                            )
                                            if (not al_truthy(xal_str_contains_p(c1, "__struct_meters")))
                                            else None
                                        )
                                        if (not al_truthy(xal_str_contains_p(c1, "__struct_port")))
                                        else None
                                    )
                                    if (not al_truthy(xal_str_contains_p(c1, "__struct_userid")))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(c1, "structure Id (a : Type) where\n  val : Int"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(c1, "structure Name where\n  val : List UInt8"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(c1, "structure Meters where\n  val : Float"))
                        else None
                    )
                    if al_truthy(xal_str_contains_p(c1, "structure Port where\n  val : Int"))
                    else None
                )
                if al_truthy(xal_str_contains_p(c1, "structure Userid where\n  val : Int"))
                else None
            )
            if (not al_truthy(xal_str_contains_p(c2, "sorry")))
            else None
        )
        if (not al_truthy(xal_str_contains_p(c1, "sorry")))
        else None
    )

# Extracts and writes one kernel-negative `.lean` file, returning `(cons t (list key path))` or `(cons nil err)`.
# local
# !caps: !fs
def xal_st_t21a_prep_kneg(key: str, mod_name: str, src: str, tmp_dir: str, use_pre):
    pr = xal_parse_lisp(src)
    if (head(pr) is None):
        return cons(None, ("T21A " + key + " failed to parse"))
    else:
        ok, code, _dc, _lc = xal_translate_program_opts(tail(pr), mod_name, use_pre)
        if (ok is None):
            return cons(None, ("T21A " + key + " failed to extract: " + code))
        else:
            fp = (tmp_dir + "/" + key + ".lean")
            write_file(fp, code)
            return cons(True, [key, fp])

# Extracts and writes a list of `(list key mod-name src)` kernel negatives, returning `(cons t jobs)` or `(cons nil err)`.
# local
# !caps: !fs
def xal_st_t21a_prep_knegs(specs, tmp_dir: str, use_pre, acc):
    if (specs is None):
        return cons(True, reverse(acc))
    else:
        sp = head(specs)
        r = xal_st_t21a_prep_kneg(nth(0, sp), nth(1, sp), nth(2, sp), tmp_dir, use_pre)
        if (head(r) is None):
            return r
        else:
            return xal_st_t21a_prep_knegs(tail(specs), tmp_dir, use_pre, cons(tail(r), acc))

# Checks that every kernel-negative job failed under Lean 4 (`unsolved goals`, or an unprovable `requires` auto-param),
# returning `(cons ok count-or-detail)`.
# local
# !caps: (!io !exec)
def xal_st_t21a_chk_knegs(jobs, lean_bin, tmp_dir, res_map, use_pre, n: int):
    if (jobs is None):
        return cons(True, n)
    else:
        j = head(jobs)
        e = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, nth(0, j), nth(1, j), use_pre)
        out = (nth(1, e) + "\n" + nth(2, e))
        if ((not al_num_eq(nth(0, e), 0)) and
            (al_truthy(xal_str_contains_p(out, "unsolved goals")) or
                al_truthy(xal_str_contains_p(out, "could not synthesize default value")))):
            return xal_st_t21a_chk_knegs(tail(jobs), lean_bin, tmp_dir, res_map, use_pre, al_wrap((n + 1)))
        else:
            return cons(None, (nth(0, j) + " rc=" + str(nth(0, e)) + " out=" + out))

# Prepares Wave-T21A live Lean 4 jobs: whole-file positive, module positive, and 14 kernel-refuted negatives.
# !caps: !fs
def xal_st_prep_t21a(lean_bin, tmp_dir, use_pre):
    nr = xal_st_t21a_chk_negs(xal_st_t21a_extract_negs(), 0)
    if (head(nr) is None):
        return [sym("done"), None, ("T21A negative extraction failed: " + tail(nr))]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        p1 = xal_parse_lisp(xal_st_t21a_pos_src())
        p2 = xal_parse_lisp(xal_st_t21a_mod_src())
        if ((head(p1) is None) or (head(p2) is None)):
            return [sym("done"), None, "T21A positive source failed to parse"]
        else:
            ok1, c1, dc1, _lc1 = xal_translate_program_opts(tail(p1), "T21aPos", use_pre)
            ok2, c2, _dc2, _lc2 = xal_translate_program_opts(tail(p2), "T21aMod", use_pre)
            if (ok1 is None):
                return [sym("done"), None, ("T21A positive failed to extract: " + c1)]
            elif (ok2 is None):
                return [sym("done"), None, ("T21A module positive failed to extract: " + c2)]
            else:
                kr = xal_st_t21a_prep_knegs(cons(
                    ["t21a_kneg_zero", "T21aKNegZero", xal_st_t21a_kneg_zero()],
                    cons(
                        ["t21a_kneg_unref", "T21aKNegUnref", xal_st_t21a_kneg_unref()],
                        cons(
                            ["t21a_kneg_forge_any", "T21aKNegForgeAny", xal_st_t21a_kneg_forge_any()],
                            cons(
                                ["t21a_kneg_wrap_p", "T21aKNegWrapP", xal_st_t21a_kneg_wrap_p()],
                                cons(["t21a_kneg_flag_p", "T21aKNegFlagP", xal_st_t21a_kneg_flag_p()], xal_st_t24_knegs())
                            )
                        )
                    )
                ), tmp_dir, use_pre, None)
                if (head(kr) is None):
                    return [sym("done"), None, tail(kr)]
                else:
                    f1 = (tmp_dir + "/t21a_pos.lean")
                    f2 = (tmp_dir + "/t21a_mod.lean")
                    mok = xal_st_t21a_model_ok_p(c1, c2)
                    write_file(f1, c1)
                    write_file(f2, c2)
                    return [
                        sym("run"),
                        cons(["t21a_pos", f1], cons(["t21a_mod", f2], tail(kr))),
                        [f1, f2, tail(kr), dc1, tail(nr), mok]
                    ]

# Verifies live Lean 4.36.0 results for Wave-T21A (0 sorry, 0 sorryAx, 0 warnings, 14/14 kernel negatives refuted).
# !caps: (!io !exec)
def xal_st_finish_t21a(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("t21a-newtypes-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("t21a-newtypes-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        e1 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21a_pos", al_at(st, 0), use_pre)
        e2 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21a_mod", al_at(st, 1), use_pre)
        ok1 = (
            (
                xal_st_no_warn_p(nth(1, e1), nth(2, e1))
                if al_truthy(xal_st_no_sorry_ax_p(nth(1, e1), nth(2, e1)))
                else None
            )
            if al_num_eq(nth(0, e1), 0)
            else None
        )
        ok2 = (
            (
                xal_st_no_warn_p(nth(1, e2), nth(2, e2))
                if al_truthy(xal_st_no_sorry_ax_p(nth(1, e2), nth(2, e2)))
                else None
            )
            if al_num_eq(nth(0, e2), 0)
            else None
        )
        kr = xal_st_t21a_chk_knegs(al_at(st, 2), lean_bin, tmp_dir, res_map, use_pre, 0)
        pass_ = (
            ((head(kr) if al_truthy(ok2) else None) if al_truthy(ok1) else None)
            if al_truthy(al_at(st, 5))
            else None
        )
        return xal_st_report(
            "t21a-newtypes-lean4",
            pass_,
            (
                ("exit=0 sorry=0 warnings=0 defuns=" + str(al_at(st, 3)) + " extract_rej=" + str(al_at(st, 4)) + " kernel_refuted=" + str(tail(kr)) + "/" + str(tail(kr)))
                if al_truthy(pass_)
                else ("mok=" + ("t" if al_truthy(al_at(st, 5)) else "nil") + " ok1=" + ("t" if al_truthy(ok1) else "nil") + " rc1=" + str(nth(0, e1)) + " err1=" + nth(2, e1) + " ok2=" + ("t" if al_truthy(ok2) else "nil") + " rc2=" + str(nth(0, e2)) + " err2=" + nth(2, e2) + " kneg=" + ("ok" if al_truthy(head(kr)) else str(tail(kr))))
            )
        )

