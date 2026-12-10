# [Alien pure view (python) | 6 fns, 0 structs | 0 effectful]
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

# Closed-world dyn elimination for alien-lean: thread forms are expanded first (the Lean front end expands them
# only after the trait pass), the reach set honours `--roots`, and `pre` is the program before module flattening.
def xal_t21_dyn_desugar(forms, pre, roots):
    if (not al_truthy(xat21_has_dyn_p([forms]))):
        return cons(True, forms)
    else:
        return xal_let_ok(
            xf(xal_expand_thread_forms(forms))(),
            xat21_dyn_desugar(xf, pre, xal_t18b_compute_reach(xf, roots))
        )

# True for a `(dyn spec)` type form.
def xal_t21_dyn_type_p(e) -> bool:
    return (
        (al_bool(al_num_eq(xat21_plen(e), 2)) if al_truthy(xat21_is(head(e), "dyn")) else None)
        if pairp(e)
        else None
    )

# Module rewriting of a `dyn` spec: the trait head names a definition (traits live in the module's definition
# map, not its type map), so it is qualified like a function name; the rest of the spec is rewritten as types.
def xal_t21_rw_dyn_spec(spec, tpset, env):
    if al_truthy(xat21_name_p(spec)):
        return xal_mod_rw_sym(spec, None, None, env)
    elif (pairp(spec) and al_truthy(xat21_name_p(head(spec)))):
        return xal_let_ok(
            (hd(xal_mod_rw_sym(head(spec), None, None, env)))(tl(xal_mod_rw_type(tail(spec), tpset, env))),
            cons(True, cons(hd, tl))
        )
    else:
        return xal_mod_rw_type(spec, tpset, env)

# Module rewriting of a `(dyn spec)` type form.
def xal_t21_rw_dyn_type(e, tpset, env):
    return xal_let_ok((sp(xal_t21_rw_dyn_spec(nth(1, e), tpset, env)))(), cons(True, [head(e), sp]))

# Scope-aware closedness (Section 5.5 rule 1): `xal-t12-pred-closed-p` delegates here.
def xal_t21_pred_closed_p(e, binder) -> bool:
    return al_bool((xat21_pred_free_bad([e], [binder]) is None))

# Refinement front end for alien-lean (Sections 5.4 and 5.5), run on the raw program.
def xal_t21_refine_desugar(forms):
    return xat21_refine_desugar(forms)

