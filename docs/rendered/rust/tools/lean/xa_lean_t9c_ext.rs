// [Alien pure view (rust) | 67 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand

/// True when any element of `xs` satisfies `xal-t9c-dynamic-ann-p`.
// local
fn xal_t9c_any_compat_list_p(xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t9c_dynamic_ann_p(head(xs)))) {
        true
    } else {
        xal_t9c_any_compat_list_p(tail(xs))
    }
}

/// Identifies dynamic slots for the tag-only fallback. xat9-audit checks structural compatibility first.
// local
fn xal_t9c_dynamic_ann_p(ann: Val) -> bool {
    if (symbolp(ann) && (!ann.is_none()) && (string_downcase(ann.to_string()) == "any")) {
        true
    } else if (!(pairp(ann) &&
        al_truthy(&(xal_proper_list_p(ann))) &&
        symbolp(head(ann)) &&
        (!head(ann).is_none()))) {
        None
    } else {
        let h = string_downcase(head(ann).to_string());
        let n = xal_proper_list_len(ann);
        if ((n == 2) && ((h == "list") || (h == "vec") || (h == "pvec") || (h == "?"))) {
            xal_t9c_dynamic_ann_p(nth(1, ann))
        } else if ((n == 3) && (h == "vec") && numberp(nth(2, ann))) {
            xal_t9c_dynamic_ann_p(nth(1, ann))
        } else if ((n == 3) && ((h == "pair") || (h == "map"))) {
            if al_truthy(&(xal_t9c_dynamic_ann_p(nth(1, ann)))) {
                xal_t9c_dynamic_ann_p(nth(2, ann))
            } else {
                None
            }
        } else if ((n >= 3) && ((h == "fn") || (h == "function"))) {
            xal_t9c_dynamic_ann_p(nth(2, ann))
        } else if (h == "or") {
            xal_t9c_any_compat_list_p(tail(ann))
        } else {
            None
        }
    }
}

/// True when `ann` is `any` or `(map K V)` whose value type `V` is `any`-compatible.
// local
fn xal_t9c_map_val_any_p(ann: Val) -> bool {
    if ann.is_none() {
        true
    } else if al_truthy(&(xal_t9c_dynamic_ann_p(ann))) {
        true
    } else if (pairp(ann) &&
        al_truthy(&(xal_proper_list_p(ann))) &&
        (xal_proper_list_len(ann) == 3) &&
        symbolp(head(ann)) &&
        (string_downcase(head(ann).to_string()) == "map")) {
        xal_t9c_dynamic_ann_p(nth(2, ann))
    } else {
        None
    }
}

/// True when every non-`any`-compatible typed parameter in `ps` has a known inferred argument type in `atys`.
// local
fn xal_t9c_psig_all_known_p(ps: Vec<Val>, atys: Vec<Val>) -> bool {
    if ((!pairp(ps)) || (!pairp(atys))) {
        true
    } else if ((!tail(head(ps)).is_none()) &&
        (!al_truthy(&(xal_t9c_dynamic_ann_p(tail(head(ps)))))) &&
        head(atys).is_none()) {
        None
    } else {
        xal_t9c_psig_all_known_p(tail(ps), tail(atys))
    }
}

/// Inside a generic body, checks non-receiver parameters of a trait method call against caller type variables
/// after substituting the solved receiver type `rsub`.
// local
fn xal_t9c_check_trait_nonrecv(tps: Val, atys: Vec<Val>, tvlow: String, rsub: HashMap<String, Val>, ctx: Vec<Val>, hn: String) -> (bool, Val) {
    if ((!pairp(tps)) || atys.is_none()) {
        cons(true, true)
    } else {
        let pty = nth(1, head(tps));
        if (symbolp(pty) && (!pty.is_none()) && (string_downcase(pty.to_string()) == tvlow)) {
            xal_t9c_check_trait_nonrecv(tail(tps), tail(atys), tvlow, rsub, ctx, hn)
        } else {
            let spty = xal_t9c_subst(pty, rsub);
            let dty = xal_t9c_ty_of(spty, al_at(ctx, 5), al_at(ctx, 7));
            let aty = head(atys);
            if ((!pty.is_none()) &&
                (!al_truthy(&(xal_t9c_any_ann_p(pty)))) &&
                al_truthy(&(xal_t9c_ty_mentions_caller_tv_p(aty, al_at(ctx, 5)))) &&
                (!((!dty.is_none()) && al_truthy(&(xal_t9c_ty_compat_p(dty, aty)))))) {
                cons(
                    None,
                    concat("Trait error: an argument to trait method ", hn, " of a caller type variable does not have its declared type inside a constrained generic")
                )
            } else {
                xal_t9c_check_trait_nonrecv(tail(tps), tail(atys), tvlow, rsub, ctx, hn)
            }
        }
    }
}

/// Inside a generic body, checks every concrete (non-type-variable) parameter of a constrained generic call so a
/// caller type variable cannot be passed where the callee declares a concrete type like `i64`.
// local
fn xal_t9c_check_gen_nonvar(ps: Val, atys: Vec<Val>, tvset: HashMap<String, Val>, ctx: Vec<Val>, hn: String) -> (bool, Val) {
    if ((!pairp(ps)) || atys.is_none()) {
        cons(true, true)
    } else {
        let p = head(ps);
        let pty = if (pairp(p) &&
                al_truthy(&(xal_proper_list_p(p))) &&
                al_truthy(&({
                    let n = xal_proper_list_len(p);
                    ((n == 2) || (n == 3))
                }))) {
            nth(1, p)
        } else {
            None
        };
        if (pty.is_none() ||
            al_truthy(&(xal_t9c_dynamic_ann_p(xat9_expand_ann(pty, al_at(ctx, 9), HashMap::new())))) ||
            al_truthy(&(xal_t9c_ty_mentions_tv_p(pty, tvset)))) {
            xal_t9c_check_gen_nonvar(tail(ps), tail(atys), tvset, ctx, hn)
        } else {
            let dty = xal_t9c_ty_of(pty, HashMap::new(), al_at(ctx, 7));
            let aty = head(atys);
            if (al_truthy(&(xal_t9c_ty_mentions_caller_tv_p(aty, al_at(ctx, 5)))) &&
                (!((!dty.is_none()) && al_truthy(&(xal_t9c_ty_compat_p(dty, aty)))))) {
                cons(
                    None,
                    concat("Trait error: an argument to generic ", hn, " of a caller type variable does not have its declared type inside a constrained generic")
                )
            } else {
                xal_t9c_check_gen_nonvar(tail(ps), tail(atys), tvset, ctx, hn)
            }
        }
    }
}

/// Union of two caller-TV string lists without duplicates.
// local
fn xal_t9c_tvs_union(a: Vec<String>, b: Vec<String>) -> Vec<String> {
    if a.is_none() {
        b
    } else if al_truthy(&(xal_t9c_str_mem_p(head(a), b))) {
        xal_t9c_tvs_union(tail(a), b)
    } else {
        xal_t9c_tvs_union(tail(a), cons(head(a), b))
    }
}

/// True when every caller TV name in `xs` appears in `allowed`.
// local
fn xal_t9c_str_subset_p(xs: Vec<String>, allowed: Vec<String>) -> bool {
    if xs.is_none() {
        true
    } else if (!(al_truthy(&(xal_t9c_str_mem_p(head(xs), allowed))))) {
        None
    } else {
        xal_t9c_str_subset_p(tail(xs), allowed)
    }
}

/// Collects all caller type variable names from `tvmap` mentioned anywhere in type annotation `ann`.
// local
fn xal_t9c_ann_tvs(ann: Val, tvmap: HashMap<String, Val>, acc: Vec<String>) -> Vec<String> {
    if (symbolp(ann) && (!ann.is_none())) {
        let low = string_downcase(ann.to_string());
        if (tvmap.contains_key(low) && (!(al_truthy(&(xal_t9c_str_mem_p(low, acc)))))) {
            cons(low, acc)
        } else {
            acc
        }
    } else if pairp(ann) {
        xal_t9c_ann_tvs(tail(ann), tvmap, xal_t9c_ann_tvs(head(ann), tvmap, acc))
    } else {
        acc
    }
}

/// Extracts declared parameter annotation (or nil if untyped) from one parameter form.
// local
fn xal_t9c_raw_param_ann(p: Val) -> Val {
    if (pairp(p) &&
        al_truthy(&(xal_proper_list_p(p))) &&
        al_truthy(&({
            let n = xal_proper_list_len(p);
            ((n == 2) || (n == 3))
        })) &&
        symbolp(head(p)) &&
        (!head(p).is_none())) {
        nth(1, p)
    } else {
        None
    }
}

/// Extracts the binder symbol from a plain or typed parameter/binding form, or nil.
// local
fn xal_t9c_raw_binder_sym(p: Val) -> Val {
    if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) {
        head(p)
    } else if (symbolp(p) && (!p.is_none())) {
        p
    } else {
        None
    }
}

/// Seeds caller-TV environment from generic parameter list `ps`.
// local
fn xal_t9c_raw_param_tvenv(ps: Val, tvmap: HashMap<String, Val>, acc: HashMap<String, Val>) -> HashMap<String, Val> {
    if (!pairp(ps)) {
        acc
    } else {
        let p = head(ps);
        let ann = xal_t9c_raw_param_ann(p);
        let tvs = (if ann.is_none() { None } else { xal_t9c_ann_tvs(ann, tvmap, None) });
        xal_t9c_raw_param_tvenv(tail(ps), tvmap, if ((!tvs.is_none()) && pairp(p) && symbolp(head(p))) {
            map_put(acc, string_downcase(head(p).to_string()), tvs)
        } else {
            acc
        })
    }
}

/// Seeds known-concrete (non-TV, non-`any`) parameter names from generic parameter list `ps`.
// local
fn xal_t9c_raw_param_cenv(ps: Val, tvmap: HashMap<String, Val>, acc: HashMap<String, bool>) -> HashMap<String, bool> {
    if (!pairp(ps)) {
        acc
    } else {
        let p = head(ps);
        let nm = xal_t9c_raw_binder_sym(p);
        let ann = xal_t9c_raw_param_ann(p);
        let conc = (
            (!nm.is_none()) &&
            (
                (!ann.is_none()) &&
                ((!al_truthy(&(xal_t9c_dynamic_ann_p(ann)))) && (xal_t9c_ann_tvs(ann, tvmap, None)).is_none())
            )
        );
        xal_t9c_raw_param_cenv(tail(ps), tvmap, (if al_truthy(&(conc)) { map_put(acc, string_downcase(nm.to_string()), true) } else { acc }))
    }
}

/// Seeds `any`-valued map parameter names from generic parameter list `ps`.
// local
fn xal_t9c_raw_param_amaps(ps: Val, acc: HashMap<String, bool>) -> HashMap<String, bool> {
    if (!pairp(ps)) {
        acc
    } else {
        let p = head(ps);
        let nm = xal_t9c_raw_binder_sym(p);
        let ann = xal_t9c_raw_param_ann(p);
        xal_t9c_raw_param_amaps(tail(ps), if ((!nm.is_none()) && al_truthy(&(xal_t9c_map_val_any_p(ann)))) {
            map_put(acc, string_downcase(nm.to_string()), true)
        } else {
            acc
        })
    }
}

/// Records lowercase local binder names from parameter list `ps` into `locs`.
// local
fn xal_t9c_raw_add_locs(ps: Val, locs: HashMap<String, bool>) -> HashMap<String, bool> {
    if (!pairp(ps)) {
        locs
    } else {
        let nm = xal_t9c_raw_binder_sym(head(ps));
        xal_t9c_raw_add_locs(tail(ps), (if nm.is_none() { locs } else { map_put(locs, string_downcase(nm.to_string()), true) }))
    }
}

/// Removes parameter names in `ps` from environment map `env`.
// local
fn xal_t9c_raw_drop_ps(ps: Val, env: HashMap<String, Val>) -> HashMap<String, Val> {
    if (!pairp(ps)) {
        env
    } else {
        let nm = xal_t9c_raw_binder_sym(head(ps));
        xal_t9c_raw_drop_ps(tail(ps), (if nm.is_none() { env } else { map_del(env, string_downcase(nm.to_string())) }))
    }
}

/// Removes parameter names in `ps` from bool map `env`.
// local
fn xal_t9c_raw_drop_ps_b(ps: Val, env: HashMap<String, bool>) -> HashMap<String, bool> {
    if (!pairp(ps)) {
        env
    } else {
        let nm = xal_t9c_raw_binder_sym(head(ps));
        xal_t9c_raw_drop_ps_b(tail(ps), (if nm.is_none() { env } else { map_del(env, string_downcase(nm.to_string())) }))
    }
}

/// Tags pattern variables in `pat` with `stags` in `tvenv` (or removes them when `stags` is empty).
// local
fn xal_t9c_raw_tag_pat(pat: Val, stags: Vec<String>, tvenv: HashMap<String, Val>) -> HashMap<String, Val> {
    if (symbolp(pat) && (!pat.is_none()) && (!(al_eq(pat, true)))) {
        let low = string_downcase(pat.to_string());
        if ((low == "_") || (low == "nil")) {
            tvenv
        } else if stags.is_none() {
            map_del(tvenv, low)
        } else {
            map_put(tvenv, low, stags)
        }
    } else if pairp(pat) {
        let hd = head(pat);
        if (symbolp(hd) && (!hd.is_none()) && (al_eq(hd, sym("quote")) || al_eq(hd, sym("or")))) {
            if al_eq(hd, sym("or")) {
                xal_t9c_raw_tag_pat_list(tail(pat), stags, tvenv)
            } else {
                tvenv
            }
        } else {
            xal_t9c_raw_tag_pat_list(tail(pat), stags, tvenv)
        }
    } else {
        tvenv
    }
}

/// Tags every sub-pattern in `ps` with `stags`.
// local
fn xal_t9c_raw_tag_pat_list(ps: Val, stags: Vec<String>, tvenv: HashMap<String, Val>) -> HashMap<String, Val> {
    if (!pairp(ps)) {
        tvenv
    } else {
        xal_t9c_raw_tag_pat_list(tail(ps), stags, xal_t9c_raw_tag_pat(head(ps), stags, tvenv))
    }
}

/// Records lowercase symbol names from pattern tree `pat` into `locs`.
// local
fn xal_t9c_raw_pat_locs(pat: Val, locs: HashMap<String, bool>) -> HashMap<String, bool> {
    if (symbolp(pat) && (!pat.is_none()) && (!(al_eq(pat, true)))) {
        map_put(locs, string_downcase(pat.to_string()), true)
    } else if pairp(pat) {
        xal_t9c_raw_pat_locs(tail(pat), xal_t9c_raw_pat_locs(head(pat), locs))
    } else {
        locs
    }
}

/// Clears pattern variable names in `pat` from bool map `env`.
// local
fn xal_t9c_raw_pat_drop_b(pat: Val, env: HashMap<String, bool>) -> HashMap<String, bool> {
    if (symbolp(pat) && (!pat.is_none()) && (!(al_eq(pat, true)))) {
        map_del(env, string_downcase(pat.to_string()))
    } else if pairp(pat) {
        xal_t9c_raw_pat_drop_b(tail(pat), xal_t9c_raw_pat_drop_b(head(pat), env))
    } else {
        env
    }
}

/// Last element of proper non-empty list `xs`, or nil.
// local
fn xal_t9c_raw_last(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        xal_t9c_raw_last(tail(xs))
    }
}

/// Total polymorphic builtins returning a fixed scalar type independent of operand type variables.
// local
fn xal_t9c_poly_scalar_p(hn: String) -> bool {
    al_or(xat9_length_p(hn), || al_or(xat9_predicate_p(hn), || (hn == "str")))
}

/// True when expression `e` evaluates to an `any`-valued map (`(map)`, `amaps` variable, or `put`/`del` over one).
// local
fn xal_t9c_any_map_p(e: Val, locs: HashMap<String, bool>, amaps: HashMap<String, bool>) -> bool {
    if (symbolp(e) && (!e.is_none())) {
        al_map_get_or(amaps, string_downcase(e.to_string()), None)
    } else if (!(pairp(e) && al_truthy(&(xal_proper_list_p(e))) && symbolp(head(e)) && (!head(e).is_none()))) {
        None
    } else {
        let hn = string_downcase(head(e).to_string());
        if locs.contains_key(hn) {
            None
        } else if ((hn == "map") || (hn == "make-map")) {
            true
        } else if (((hn == "put") || (hn == "map-put") || (hn == "del") || (hn == "map-del")) && pairp(tail(e))) {
            xal_t9c_any_map_p(head(tail(e)), locs, amaps)
        } else {
            None
        }
    }
}

/// True when `e` is a gradual map lookup (`get`/`map-get` on any map, or `get-or`/`map-get-or` on an `any`-valued map).
// local
fn xal_t9c_any_map_get_p(e: Val, locs: HashMap<String, bool>, amaps: HashMap<String, bool>) -> bool {
    if (!(pairp(e) &&
        al_truthy(&(xal_proper_list_p(e))) &&
        symbolp(head(e)) &&
        (!head(e).is_none()) &&
        pairp(tail(e)))) {
        None
    } else {
        let hn = string_downcase(head(e).to_string());
        if (!locs.contains_key(hn)) {
            if (hn == "get") {
                true
            } else {
                if (hn == "map-get") {
                    true
                } else {
                    if ((hn == "get-or") || (hn == "map-get-or")) {
                        xal_t9c_any_map_p(head(tail(e)), locs, amaps)
                    } else {
                        None
                    }
                }
            }
        } else {
            None
        }
    }
}

/// Union of caller TVs across all expressions in list `es`.
// local
fn xal_t9c_tvs_items(es: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>, acc: Vec<String>) -> Vec<String> {
    if (!pairp(es)) {
        acc
    } else {
        xal_t9c_tvs_items(tail(es), tvenv, locs, amaps, ctx, xal_t9c_tvs_union(xal_t9c_tvs_of(head(es), tvenv, locs, amaps, ctx), acc))
    }
}

/// Union of caller TVs across every `cond` clause's result expression.
// local
fn xal_t9c_tvs_cond(cls: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>, acc: Vec<String>) -> Vec<String> {
    if (!pairp(cls)) {
        acc
    } else {
        let c = head(cls);
        let r = (if (pairp(c) && al_truthy(&(xal_proper_list_p(c)))) { xal_t9c_raw_last(c) } else { None });
        xal_t9c_tvs_cond(tail(cls), tvenv, locs, amaps, ctx, if r.is_none() {
            acc
        } else {
            xal_t9c_tvs_union(xal_t9c_tvs_of(r, tvenv, locs, amaps, ctx), acc)
        })
    }
}

/// Union of caller TVs across every `case` clause's body result.
// local
fn xal_t9c_tvs_case(cls: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>, acc: Vec<String>) -> Vec<String> {
    if (!pairp(cls)) {
        acc
    } else {
        let c = head(cls);
        let r = if (pairp(c) && al_truthy(&(xal_proper_list_p(c))) && pairp(tail(c))) {
            xal_t9c_raw_last(tail(c))
        } else {
            None
        };
        xal_t9c_tvs_case(tail(cls), tvenv, locs, amaps, ctx, if r.is_none() {
            acc
        } else {
            xal_t9c_tvs_union(xal_t9c_tvs_of(r, tvenv, locs, amaps, ctx), acc)
        })
    }
}

/// Union of caller TVs across every `match` clause's body result under pattern-tagged binders.
// local
fn xal_t9c_tvs_match(cls: Val, stags: Vec<String>, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>, acc: Vec<String>) -> Vec<String> {
    if (!pairp(cls)) {
        acc
    } else {
        let sp = xal_split_match_clause(head(cls));
        if (al_at(sp, 0)).is_none() {
            xal_t9c_tvs_match(tail(cls), stags, tvenv, locs, amaps, ctx, acc)
        } else {
            let ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv);
            let nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs);
            let nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps);
            let r = xal_t9c_raw_last(al_at(sp, 4));
            xal_t9c_tvs_match(tail(cls), stags, tvenv, locs, amaps, ctx, (if r.is_none() { acc } else { xal_t9c_tvs_union(xal_t9c_tvs_of(r, ntv, nloc, nam, ctx), acc) }))
        }
    }
}

/// Threads caller-TV environment, locals, and `any`-maps through a `let`/`let*`/`par-let` binding list.
// local
fn xal_t9c_tvs_binds(bs: Val, seq: bool, itv: HashMap<String, Val>, ctv: HashMap<String, Val>, iloc: HashMap<String, bool>, cloc: HashMap<String, bool>, iam: HashMap<String, bool>, cam: HashMap<String, bool>, ctx: Vec<Val>) -> Vec<Val> {
    if (!pairp(bs)) {
        vec![ctv, cloc, cam]
    } else {
        let b = head(bs);
        let ut = (if al_truthy(&(seq)) { ctv } else { itv });
        let ul = (if al_truthy(&(seq)) { cloc } else { iloc });
        let ua = (if al_truthy(&(seq)) { cam } else { iam });
        if (!(pairp(b) && al_truthy(&(xal_proper_list_p(b))) && (xal_proper_list_len(b) == 2))) {
            xal_t9c_tvs_binds(tail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ctx)
        } else {
            let bv = head(b);
            let nm = xal_t9c_raw_binder_sym(bv);
            let ann = xal_t9c_raw_param_ann(bv);
            let itvs = xal_t9c_tvs_of(nth(1, b), ut, ul, ua, ctx);
            let is_am = al_or(
                (if (!ann.is_none()) { xal_t9c_map_val_any_p(ann) } else { None }),
                || (if ann.is_none() { xal_t9c_any_map_p(nth(1, b), ul, ua) } else { None })
            );
            let ntv = (if nm.is_none() { ctv } else { (if itvs.is_none() { map_del(ctv, string_downcase(nm.to_string())) } else { map_put(ctv, string_downcase(nm.to_string()), itvs) }) });
            let nloc = (if nm.is_none() { cloc } else { map_put(cloc, string_downcase(nm.to_string()), true) });
            let nam = (if nm.is_none() { cam } else { (if al_truthy(&(is_am)) { map_put(cam, string_downcase(nm.to_string()), true) } else { map_del(cam, string_downcase(nm.to_string())) }) });
            xal_t9c_tvs_binds(tail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ctx)
        }
    }
}

/// Binds every variable in `bind`/`mv-let` parameter list `ps` to `tvs` when producer is not a literal `(values ...)`.
// local
fn xal_t9c_tvs_bind_all(ps: Val, tvs: Vec<String>, tvenv: HashMap<String, Val>) -> HashMap<String, Val> {
    if (!pairp(ps)) {
        tvenv
    } else {
        let nm = xal_t9c_raw_binder_sym(head(ps));
        xal_t9c_tvs_bind_all(tail(ps), tvs, (if nm.is_none() { tvenv } else { (if tvs.is_none() { map_del(tvenv, string_downcase(nm.to_string())) } else { map_put(tvenv, string_downcase(nm.to_string()), tvs) }) }))
    }
}

/// Binds each variable in `bind`/`mv-let` parameter list `ps` to the caller TVs of its matching `(values ...)` element.
// local
fn xal_t9c_tvs_bind_vals(ps: Val, vs: Val, itv: HashMap<String, Val>, ctv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>) -> HashMap<String, Val> {
    if ((!pairp(ps)) || (!pairp(vs))) {
        ctv
    } else {
        let nm = xal_t9c_raw_binder_sym(head(ps));
        let tvs = xal_t9c_tvs_of(head(vs), itv, locs, amaps, ctx);
        xal_t9c_tvs_bind_vals(tail(ps), tail(vs), itv, (if nm.is_none() { ctv } else { (if tvs.is_none() { map_del(ctv, string_downcase(nm.to_string())) } else { map_put(ctv, string_downcase(nm.to_string()), tvs) }) }), locs, amaps, ctx)
    }
}

/// Extracts caller TVs flowing into a constrained generic call's return type from matching arguments.
// local
fn xal_t9c_tvs_gen_call(g: Vec<Val>, args: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>) -> Vec<String> {
    let sig = al_at(g, 5);
    let raw_rt = if (pairp(sig) && al_eq(head(sig), sym("->")) && pairp(tail(sig))) {
        head(tail(sig))
    } else {
        None
    };
    let tvset = xal_t9c_tvset(al_at(g, 2), HashMap::new());
    if raw_rt.is_none() {
        xal_t9c_tvs_items(args, tvenv, locs, amaps, ctx, None)
    } else if (!(al_truthy(&(xal_t9c_ty_mentions_tv_p(raw_rt, tvset))))) {
        None
    } else {
        xal_t9c_tvs_items(args, tvenv, locs, amaps, ctx, None)
    }
}

/// Computes all caller type variables an expression can evaluate to inside a constrained generic body,
/// unioning across `if`/`cond`/`case`/`match`/`and`/`or`/`when`/`let`/`bind` and binder flows.
// local
fn xal_t9c_tvs_of(e: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>) -> Vec<String> {
    if (tvenv.len() == 0) {
        None
    } else if (symbolp(e) && (!e.is_none())) {
        al_map_get_or(tvenv, string_downcase(e.to_string()), None)
    } else if (!pairp(e)) {
        None
    } else if (!(al_truthy(&(xal_proper_list_p(e))) && symbolp(head(e)))) {
        xal_t9c_tvs_items(e, tvenv, locs, amaps, ctx, None)
    } else if al_truthy(&(xal_t9c_any_map_get_p(e, locs, amaps))) {
        None
    } else {
        let hn = string_downcase(head(e).to_string());
        if ((hn == "quote") || (hn == "quasiquote") || (hn == "__xa_vec_lit")) {
            None
        } else if ((hn == "if") && (xal_proper_list_len(e) == 4)) {
            xal_t9c_tvs_union(xal_t9c_tvs_of(nth(2, e), tvenv, locs, amaps, ctx), xal_t9c_tvs_of(nth(3, e), tvenv, locs, amaps, ctx))
        } else if ((hn == "if") && (xal_proper_list_len(e) == 3)) {
            xal_t9c_tvs_of(nth(2, e), tvenv, locs, amaps, ctx)
        } else if (hn == "cond") {
            xal_t9c_tvs_cond(tail(e), tvenv, locs, amaps, ctx, None)
        } else if ((hn == "case") && (xal_proper_list_len(e) >= 2)) {
            xal_t9c_tvs_case(tail(tail(e)), tvenv, locs, amaps, ctx, None)
        } else if ((hn == "match") && (xal_proper_list_len(e) >= 2)) {
            xal_t9c_tvs_match(tail(tail(e)), xal_t9c_tvs_of(head(tail(e)), tvenv, locs, amaps, ctx), tvenv, locs, amaps, ctx, None)
        } else if (((hn == "progn") || (hn == "with-arena") || (hn == "when") || (hn == "unless") || (hn == "and")) &&
            pairp(tail(e))) {
            xal_t9c_tvs_of(xal_t9c_raw_last(tail(e)), tvenv, locs, amaps, ctx)
        } else if ((hn == "or") || (hn == "values")) {
            xal_t9c_tvs_items(tail(e), tvenv, locs, amaps, ctx, None)
        } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
            (xal_proper_list_len(e) >= 3) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let br = xal_t9c_tvs_binds(head(tail(e)), (hn == "let*"), tvenv, tvenv, locs, locs, amaps, amaps, ctx);
            xal_t9c_tvs_of(xal_t9c_raw_last(tail(tail(e))), al_at(br, 0), al_at(br, 1), al_at(br, 2), ctx)
        } else if (((hn == "bind") || (hn == "mv-let")) &&
            (xal_proper_list_len(e) >= 4) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let ps = head(tail(e));
            let prod = nth(2, e);
            let vs = if (pairp(prod) && al_truthy(&(xal_proper_list_p(prod))) && al_eq(head(prod), sym("values"))) {
                tail(prod)
            } else {
                None
            };
            let base = xal_t9c_raw_drop_ps(ps, tvenv);
            let ntv = if vs.is_none() {
                xal_t9c_tvs_bind_all(ps, xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx), base)
            } else {
                xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx)
            };
            xal_t9c_tvs_of(xal_t9c_raw_last(tail(tail(tail(e)))), ntv, xal_t9c_raw_add_locs(ps, locs), xal_t9c_raw_drop_ps_b(ps, amaps), ctx)
        } else if ((hn == "lambda") &&
            (xal_proper_list_len(e) >= 3) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let rest = tail(tail(e));
            let has_rt = (pairp(rest) && (al_eq(head(rest), sym("->")) && pairp(tail(rest))));
            let ert = if al_truthy(&(has_rt)) {
                xat9_expand_ann(head(tail(rest)), al_at(ctx, 9), xat9_vars(map_keys(al_at(ctx, 5)), HashMap::new()))
            } else {
                None
            };
            let b = (if al_truthy(&(has_rt)) { tail(tail(rest)) } else { rest });
            if (al_truthy(&(ert)) && al_truthy(&(xal_t9c_dynamic_ann_p(ert)))) {
                None
            } else {
                xal_t9c_tvs_of(xal_t9c_raw_last(b), xal_t9c_raw_drop_ps(head(tail(e)), tvenv), xal_t9c_raw_add_locs(head(tail(e)), locs), xal_t9c_raw_drop_ps_b(head(tail(e)), amaps), ctx)
            }
        } else if ((al_at(ctx, 0)).contains_key(hn) && (!locs.contains_key(hn))) {
            let trec = (al_at(ctx, 1)).get((al_at(ctx, 0)).get(hn));
            let tm = xal_t9c_find_method(al_at(trec, 2), hn);
            let tvs = map_put(HashMap::new(), string_downcase((al_at(trec, 1)).to_string()), true);
            if ((!tm.is_none()) && (!(al_truthy(&(xal_t9c_ty_mentions_tv_p(al_at(tm, 2), tvs)))))) {
                None
            } else {
                xal_t9c_tvs_items(tail(e), tvenv, locs, amaps, ctx, None)
            }
        } else if ((al_at(ctx, 3)).contains_key(hn) && (!locs.contains_key(hn))) {
            xal_t9c_tvs_gen_call((al_at(ctx, 3)).get(hn), tail(e), tvenv, locs, amaps, ctx)
        } else if ((!locs.contains_key(hn)) &&
            al_truthy(&(xat9_fixed_ret_p(al_map_get_or(al_at(ctx, 9), head(e), None))))) {
            None
        } else if ((al_at(ctx, 8)).contains_key(hn) && (!locs.contains_key(hn))) {
            None
        } else if (al_truthy(&(xal_t9c_poly_scalar_p(hn))) && (!locs.contains_key(hn))) {
            None
        } else {
            xal_t9c_tvs_items(tail(e), tvenv, locs, amaps, ctx, None)
        }
    }
}

/// Checks a list of join-branch expressions `es`, returning `t` if they mix a caller-TV branch with a non-nil concrete branch.
// local
fn xal_t9c_mixed_arms_p(es: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>, has_tv: bool, has_conc: bool) -> bool {
    if (al_truthy(&(has_tv)) && al_truthy(&(has_conc))) {
        true
    } else if (!pairp(es)) {
        None
    } else {
        let arm = head(es);
        let mx = xal_t9c_mixed_join_p(arm, tvenv, locs, amaps, ctx);
        if al_truthy(&(mx)) {
            true
        } else {
            let tvs = xal_t9c_tvs_of(arm, tvenv, locs, amaps, ctx);
            let nt = (if al_truthy(&(has_tv)) { has_tv } else { (!tvs.is_none()) });
            let nc = (if al_truthy(&(has_conc)) { has_conc } else { (tvs.is_none() && (!arm.is_none())) });
            xal_t9c_mixed_arms_p(tail(es), tvenv, locs, amaps, ctx, nt, nc)
        }
    }
}

/// Extracts result expressions from `cond` clauses for gradual-join detection.
// local
fn xal_t9c_cond_results(cls: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(cls)) {
        reverse(acc)
    } else {
        let c = head(cls);
        let r = (if (pairp(c) && al_truthy(&(xal_proper_list_p(c)))) { xal_t9c_raw_last(c) } else { None });
        xal_t9c_cond_results(tail(cls), (if pairp(c) { cons(r, acc) } else { acc }))
    }
}

/// Extracts body result expressions from `case` clauses for gradual-join detection.
// local
fn xal_t9c_case_results(cls: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(cls)) {
        reverse(acc)
    } else {
        let c = head(cls);
        let r = if (pairp(c) && al_truthy(&(xal_proper_list_p(c))) && pairp(tail(c))) {
            xal_t9c_raw_last(tail(c))
        } else {
            None
        };
        xal_t9c_case_results(tail(cls), (if (pairp(c) && pairp(tail(c))) { cons(r, acc) } else { acc }))
    }
}

/// Detects a gradual match join using each arm's own lexical scope.
// local
fn xal_t9c_mixed_match_p(cls: Val, stags: Vec<String>, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>, has_tv: bool, has_conc: bool) -> bool {
    if (al_truthy(&(has_tv)) && al_truthy(&(has_conc))) {
        true
    } else if (!pairp(cls)) {
        None
    } else {
        let sp = xal_split_match_clause(head(cls));
        if (al_at(sp, 0)).is_none() {
            xal_t9c_mixed_match_p(tail(cls), stags, tvenv, locs, amaps, ctx, has_tv, has_conc)
        } else {
            let ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv);
            let nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs);
            let nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps);
            let r = xal_t9c_raw_last(al_at(sp, 4));
            let tagged = (!((xal_t9c_tvs_of(r, ntv, nloc, nam, ctx)).is_none()));
            al_or(
                xal_t9c_mixed_join_p(r, ntv, nloc, nam, ctx),
                || xal_t9c_mixed_match_p(tail(cls), stags, tvenv, locs, amaps, ctx, (if al_truthy(&(has_tv)) { has_tv } else { tagged }), (if al_truthy(&(has_conc)) { has_conc } else { (!al_truthy(&(tagged))) }))
            )
        }
    }
}

/// True when a `cond` clause list includes a `t`, `else`, or `otherwise` catch-all arm.
// local
fn xal_t9c_cond_has_def_p(cls: Val) -> bool {
    if (!pairp(cls)) {
        None
    } else {
        let c = head(cls);
        if (pairp(c) &&
            symbolp(head(c)) &&
            (al_eq(head(c), true) || al_eq(head(c), sym("else")) || al_eq(head(c), sym("otherwise")))) {
            true
        } else {
            xal_t9c_cond_has_def_p(tail(cls))
        }
    }
}

/// True when a `case` clause list includes an `else` or `t` default arm with a body.
// local
fn xal_t9c_case_has_def_p(cls: Val) -> bool {
    if (!pairp(cls)) {
        None
    } else {
        let c = head(cls);
        if (pairp(c) &&
            pairp(tail(c)) &&
            symbolp(head(c)) &&
            (al_eq(head(c), sym("else")) || al_eq(head(c), true))) {
            true
        } else {
            xal_t9c_case_has_def_p(tail(cls))
        }
    }
}

/// True when expanded parameter annotation `epty` is a function type or nullable function type.
// local
fn xal_t9c_fn_slot_p(epty: Val) -> bool {
    al_or(
        xat9_fn_type_p(epty),
        || if pairp(epty) {
            if al_eq(head(epty), sym("?")) {
                (if pairp(tail(epty)) { xat9_fn_type_p(head(tail(epty))) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// True when `arg` is a gradual join that the compiler accepts at `epty` (never a tail-lambda join at a fn slot).
// local
fn xal_t9c_arg_mixed_ok_p(epty: Val, arg: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>) -> bool {
    if al_truthy(&(xal_t9c_mixed_join_p(arg, tvenv, locs, amaps, ctx))) {
        (!(al_truthy(&(xal_t9c_fn_slot_p(epty))) && al_truthy(&(xat9_tail_lambda_p(arg)))))
    } else {
        None
    }
}

/// True when `xat9-type` infers a definite, caller-TV-free type for `e` under `xenv`.
// local
fn xal_t9c_gradual_p(e: Val, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>) -> bool {
    xat9_gradual_free_p(e, xenv, al_at(xctx, 1), al_at(xctx, 0))
}

/// True when `arg` is a gradual-join form (`if`, `cond`, `case`, `or`, nested `if`, or wrapper) mixing a caller-TV
/// branch with a non-nil concrete branch, so the compiler infers `any` at a plain callee parameter.
// local
fn xal_t9c_mixed_join_p(arg: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>) -> bool {
    if (!(pairp(arg) &&
        al_truthy(&(xal_proper_list_p(arg))) &&
        symbolp(head(arg)) &&
        (!head(arg).is_none()))) {
        None
    } else {
        let hn = string_downcase(head(arg).to_string());
        let n = xal_proper_list_len(arg);
        if ((hn == "if") && (n == 4)) {
            let a = nth(2, arg);
            let b = nth(3, arg);
            if (a.is_none() || b.is_none()) {
                (!((xal_t9c_tvs_of((if al_truthy(&(a)) { a } else { b }), tvenv, locs, amaps, ctx)).is_none()))
            } else {
                xal_t9c_mixed_arms_p(vec![a, b], tvenv, locs, amaps, ctx, None, None)
            }
        } else if (hn == "cond") {
            if (!al_truthy(&(xal_t9c_cond_has_def_p(tail(arg))))) {
                true
            } else {
                xal_t9c_mixed_arms_p(xal_t9c_cond_results(tail(arg), None), tvenv, locs, amaps, ctx, None, None)
            }
        } else if ((hn == "case") && (n >= 2)) {
            if (!al_truthy(&(xal_t9c_case_has_def_p(tail(tail(arg)))))) {
                true
            } else {
                xal_t9c_mixed_arms_p(xal_t9c_case_results(tail(tail(arg)), None), tvenv, locs, amaps, ctx, None, None)
            }
        } else if ((hn == "match") && (n >= 2)) {
            xal_t9c_mixed_match_p(tail(tail(arg)), xal_t9c_tvs_of(head(tail(arg)), tvenv, locs, amaps, ctx), tvenv, locs, amaps, ctx, None, None)
        } else if (hn == "or") {
            xal_t9c_mixed_arms_p(tail(arg), tvenv, locs, amaps, ctx, None, None)
        } else if (((hn == "progn") || (hn == "with-arena")) && pairp(tail(arg))) {
            xal_t9c_mixed_join_p(xal_t9c_raw_last(tail(arg)), tvenv, locs, amaps, ctx)
        } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
            (n >= 3) &&
            al_truthy(&(xal_proper_list_p(head(tail(arg)))))) {
            let br = xal_t9c_tvs_binds(head(tail(arg)), (hn == "let*"), tvenv, tvenv, locs, locs, amaps, amaps, ctx);
            xal_t9c_mixed_join_p(xal_t9c_raw_last(tail(tail(arg))), al_at(br, 0), al_at(br, 1), al_at(br, 2), ctx)
        } else {
            None
        }
    }
}

/// Checks arguments of a plain def / struct / data / direct lambda call against concrete parameter annotations.
// local
fn xal_t9c_raw_check_pargs(hn: String, ps: Vec<Val>, args: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, ctx: Vec<Val>) -> (bool, Val) {
    if ((!pairp(ps)) || (!pairp(args))) {
        cons(true, true)
    } else {
        let ann = xat9_expand_ann(tail(head(ps)), al_at(ctx, 9), HashMap::new());
        if al_eq(ann, sym("__xat9_budget_err")) {
            cons(None, "Type alias expansion size limit exceeded")
        } else if ((!ann.is_none()) &&
            (!al_truthy(&(xal_t9c_dynamic_ann_p(ann)))) &&
            (!((xal_t9c_tvs_of(head(args), tvenv, locs, amaps, ctx)).is_none())) &&
            (!(al_truthy(&(xat9_slot_ok_p(ann, head(args), xenv, al_at(xctx, 0)))) &&
                (!(al_truthy(&(xal_t9c_fn_slot_p(ann))) && al_truthy(&(xat9_tail_lambda_p(head(args)))))))) &&
            (!(al_truthy(&(xal_t9c_arg_mixed_ok_p(ann, head(args), tvenv, locs, amaps, ctx)))))) {
            cons(
                None,
                concat("Trait error: an argument to ", hn, " of a caller type variable does not have its declared type inside a constrained generic")
            )
        } else {
            xal_t9c_raw_check_pargs(hn, tail(ps), tail(args), tvenv, locs, amaps, xenv, xctx, ctx)
        }
    }
}

/// Checks typed binders of `bind` / `mv-let` against their producer components, refusing concrete relabeling.
// local
fn xal_t9c_raw_check_bind_ps(ps: Val, vs: Val, prod: Val, ptvs: Vec<String>, tvmap: HashMap<String, Val>, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(ps)) {
        cons(true, true)
    } else {
        let p = head(ps);
        let ann = xat9_expand_ann(xal_t9c_raw_param_ann(p), al_at(ctx, 9), al_at(xctx, 1));
        let vexpr = (if pairp(vs) { head(vs) } else { prod });
        let itvs = (if vs.is_none() { ptvs } else { (if pairp(vs) { xal_t9c_tvs_of(head(vs), tvenv, locs, amaps, ctx) } else { None }) });
        if al_eq(ann, sym("__xat9_budget_err")) {
            cons(None, "Type alias expansion size limit exceeded")
        } else if ((!ann.is_none()) &&
            (!al_truthy(&(xal_t9c_dynamic_ann_p(ann)))) &&
            (!(al_truthy(&(xal_t9c_str_subset_p(itvs, xal_t9c_ann_tvs(ann, tvmap, None)))))) &&
            (!(al_truthy(&(xat9_slot_ok_p(ann, vexpr, xenv, al_at(xctx, 0)))) &&
                (!(al_truthy(&(xal_t9c_fn_slot_p(ann))) && al_truthy(&(xat9_tail_lambda_p(vexpr)))))))) {
            cons(
                None,
                "Trait error: typed bind declares another type than its value of a caller type variable inside a constrained generic"
            )
        } else {
            xal_t9c_raw_check_bind_ps(tail(ps), (if pairp(vs) { tail(vs) } else { None }), prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx)
        }
    }
}

/// Builds `(nil . ann)` parameter list from a lambda's parameter list for direct-call argument checking.
// local
fn xal_t9c_lam_psig(ps: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(ps)) {
        reverse(acc)
    } else {
        xal_t9c_lam_psig(tail(ps), cons(cons(None, xal_t9c_raw_param_ann(head(ps))), acc))
    }
}

/// Walks raw `let`/`let*`/`par-let` bindings checking initializers and typed relabeling against caller TVs.
// local
fn xal_t9c_raw_check_binds(bs: Val, seq: bool, itv: HashMap<String, Val>, ctv: HashMap<String, Val>, iloc: HashMap<String, bool>, cloc: HashMap<String, bool>, iam: HashMap<String, bool>, cam: HashMap<String, bool>, ix: HashMap<Symbol, Val>, cx: HashMap<Symbol, Val>, xctx: Vec<Val>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(bs)) {
        cons(true, vec![ctv, cloc, cam, cx])
    } else {
        let b = head(bs);
        let ut = (if al_truthy(&(seq)) { ctv } else { itv });
        let ul = (if al_truthy(&(seq)) { cloc } else { iloc });
        let ua = (if al_truthy(&(seq)) { cam } else { iam });
        let ux = (if al_truthy(&(seq)) { cx } else { ix });
        if (!(pairp(b) && al_truthy(&(xal_proper_list_p(b))) && (xal_proper_list_len(b) == 2))) {
            xal_t9c_raw_check_binds(tail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ix, cx, xctx, tvmap, ctx)
        } else {
            let ir = xal_t9c_raw_check_expr(nth(1, b), ut, ul, ua, ux, xctx, tvmap, ctx);
            if head(ir).is_none() {
                ir
            } else {
                let bv = head(b);
                let ann = xat9_expand_ann(xal_t9c_raw_param_ann(bv), al_at(ctx, 9), al_at(xctx, 1));
                let nm = xal_t9c_raw_binder_sym(bv);
                let itvs = xal_t9c_tvs_of(nth(1, b), ut, ul, ua, ctx);
                let is_am = al_or(
                    (if (!ann.is_none()) { xal_t9c_map_val_any_p(ann) } else { None }),
                    || (if ann.is_none() { xal_t9c_any_map_p(nth(1, b), ul, ua) } else { None })
                );
                if al_eq(ann, sym("__xat9_budget_err")) {
                    cons(None, "Type alias expansion size limit exceeded")
                } else if ((!ann.is_none()) &&
                    (!al_truthy(&(xal_t9c_dynamic_ann_p(ann)))) &&
                    (!(al_truthy(&(xal_t9c_str_subset_p(itvs, xal_t9c_ann_tvs(ann, tvmap, None)))))) &&
                    (!(al_truthy(&(xat9_slot_ok_p(ann, nth(1, b), ux, al_at(xctx, 0)))) &&
                        (!(al_truthy(&(xal_t9c_fn_slot_p(ann))) && al_truthy(&(xat9_tail_lambda_p(nth(1, b))))))))) {
                    cons(
                        None,
                        "Trait error: typed binding declares another type than its value of a caller type variable inside a constrained generic"
                    )
                } else {
                    let rty = xat9_type(nth(1, b), ux, al_at(xctx, 0));
                    if al_truthy(&(xat9_budget_err_msg(rty))) {
                        cons(None, xat9_budget_err_msg(rty))
                    } else {
                        let ntv = (if nm.is_none() { ctv } else { (if itvs.is_none() { map_del(ctv, string_downcase(nm.to_string())) } else { map_put(ctv, string_downcase(nm.to_string()), itvs) }) });
                        let nloc = (if nm.is_none() { cloc } else { map_put(cloc, string_downcase(nm.to_string()), true) });
                        let nam = (if nm.is_none() { cam } else { (if al_truthy(&(is_am)) { map_put(cam, string_downcase(nm.to_string()), true) } else { map_del(cam, string_downcase(nm.to_string())) }) });
                        let nx = xat9_let_bind_one(bv, rty, cx, al_at(xctx, 0), al_at(xctx, 1));
                        xal_t9c_raw_check_binds(tail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ix, nx, xctx, tvmap, ctx)
                    }
                }
            }
        }
    }
}

/// Walks a list of raw expressions inside a constrained generic body.
// local
fn xal_t9c_raw_check_items(es: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(es)) {
        cons(true, true)
    } else {
        let r = xal_t9c_raw_check_expr(head(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
        if head(r).is_none() {
            r
        } else {
            xal_t9c_raw_check_items(tail(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        }
    }
}

/// Rejects any operand carrying a caller type variable at an operand-typed builtin unless gradual.
// local
fn xal_t9c_raw_check_op_args(hn: String, args: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(args)) {
        cons(true, true)
    } else if ((!((xal_t9c_tvs_of(head(args), tvenv, locs, amaps, ctx)).is_none())) &&
        (!(al_truthy(&(xal_t9c_gradual_p(head(args), xenv, xctx)))))) {
        cons(
            None,
            concat("Trait error: ", hn, " takes a value of a caller type variable inside a constrained generic")
        )
    } else {
        xal_t9c_raw_check_op_args(hn, tail(args), tvenv, locs, amaps, xenv, xctx, ctx)
    }
}

/// Walks raw `match` clauses tagging pattern variables with scrutinee caller TVs.
// local
fn xal_t9c_raw_check_match(cls: Val, stags: Vec<String>, sty: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(cls)) {
        cons(true, true)
    } else {
        let sp = xal_split_match_clause(head(cls));
        if (al_at(sp, 0)).is_none() {
            xal_t9c_raw_check_match(tail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        } else {
            let ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv);
            let nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs);
            let nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps);
            let nx = xat9_pattern_types(al_at(sp, 1), sty, xenv, al_at(xctx, 0));
            let gr = if al_truthy(&(al_at(sp, 2))) {
                xal_t9c_raw_check_expr(al_at(sp, 3), ntv, nloc, nam, nx, xctx, tvmap, ctx)
            } else {
                cons(true, true)
            };
            if head(gr).is_none() {
                gr
            } else {
                let br = xal_t9c_raw_check_items(al_at(sp, 4), ntv, nloc, nam, nx, xctx, tvmap, ctx);
                if head(br).is_none() {
                    br
                } else {
                    xal_t9c_raw_check_match(tail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
                }
            }
        }
    }
}

/// Walks raw `case` clauses skipping datum key lists.
// local
fn xal_t9c_raw_check_case(cls: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(cls)) {
        cons(true, true)
    } else {
        let c = head(cls);
        if (!(pairp(c) && al_truthy(&(xal_proper_list_p(c))) && pairp(tail(c)))) {
            xal_t9c_raw_check_case(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        } else {
            let r = xal_t9c_raw_check_items(tail(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
            if head(r).is_none() {
                r
            } else {
                xal_t9c_raw_check_case(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            }
        }
    }
}

/// Walks raw `cond` clauses checking all test and body forms while threading flow narrowing into `xenv`.
// local
fn xal_t9c_raw_check_cond(cls: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(cls)) {
        cons(true, true)
    } else {
        let c = head(cls);
        if (!(pairp(c) && al_truthy(&(xal_proper_list_p(c))))) {
            xal_t9c_raw_check_cond(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        } else {
            let tr = xal_t9c_raw_check_expr(head(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
            if head(tr).is_none() {
                tr
            } else {
                let br = xal_t9c_raw_check_items(tail(c), tvenv, locs, amaps, xat9_narrow(head(c), true, xenv, al_at(xctx, 0)), xctx, tvmap, ctx);
                if head(br).is_none() {
                    br
                } else {
                    xal_t9c_raw_check_cond(tail(cls), tvenv, locs, amaps, xat9_narrow(head(c), None, xenv, al_at(xctx, 0)), xctx, tvmap, ctx)
                }
            }
        }
    }
}

/// Builds `(nil . ann)` parameter list for a constrained generic, keeping only concrete (non-callee-TV) annotations.
// local
fn xal_t9c_gen_conc_psig(ps: Val, tvset: HashMap<String, Val>, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(ps)) {
        reverse(acc)
    } else {
        let ann = xal_t9c_raw_param_ann(head(ps));
        let keep = if ((!ann.is_none()) && (!(al_truthy(&(xal_t9c_ty_mentions_tv_p(ann, tvset)))))) {
            ann
        } else {
            None
        };
        xal_t9c_gen_conc_psig(tail(ps), tvset, cons(cons(None, keep), acc))
    }
}

/// Checks a non-symbol-headed call, validating direct `((lambda ps ...) args...)` parameter types.
// local
fn xal_t9c_raw_check_non_sym(e: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> (bool, Val) {
    let hd = head(e);
    let is_lam = if pairp(hd) {
        if al_truthy(&(xal_proper_list_p(hd))) {
            if (xal_proper_list_len(hd) >= 3) {
                (if al_eq(head(hd), sym("lambda")) { xal_proper_list_p(head(tail(hd))) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let lr = if al_truthy(&(is_lam)) {
        xal_t9c_raw_check_pargs("lambda", xal_t9c_lam_psig(head(tail(hd)), None), tail(e), tvenv, locs, amaps, xenv, xctx, ctx)
    } else {
        cons(true, true)
    };
    if head(lr).is_none() {
        lr
    } else {
        xal_t9c_raw_check_items(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
    }
}

/// Pre-substitution caller-TV flow check over one raw expression inside a constrained generic body.
// local
fn xal_t9c_raw_check_expr(e: Val, tvenv: HashMap<String, Val>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, xenv: HashMap<Symbol, Val>, xctx: Vec<Val>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> (bool, Val) {
    if (!pairp(e)) {
        cons(true, true)
    } else if (!al_truthy(&(xal_proper_list_p(e)))) {
        cons(true, true)
    } else if (!symbolp(head(e))) {
        xal_t9c_raw_check_non_sym(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
    } else {
        let hn = string_downcase(head(e).to_string());
        if ((hn == "quote") || (hn == "quasiquote") || (hn == "__xa_vec_lit")) {
            cons(true, true)
        } else if ((hn == "if") && (xal_proper_list_len(e) >= 3)) {
            let cr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
            if head(cr).is_none() {
                cr
            } else {
                let tr = xal_t9c_raw_check_expr(nth(2, e), tvenv, locs, amaps, xat9_narrow(head(tail(e)), true, xenv, al_at(xctx, 0)), xctx, tvmap, ctx);
                if (head(tr).is_none() || (xal_proper_list_len(e) < 4)) {
                    tr
                } else {
                    xal_t9c_raw_check_expr(nth(3, e), tvenv, locs, amaps, xat9_narrow(head(tail(e)), None, xenv, al_at(xctx, 0)), xctx, tvmap, ctx)
                }
            }
        } else if (((hn == "when") || (hn == "unless")) && (xal_proper_list_len(e) >= 2)) {
            let cr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
            if head(cr).is_none() {
                cr
            } else {
                xal_t9c_raw_check_items(tail(tail(e)), tvenv, locs, amaps, xat9_narrow(head(tail(e)), (hn == "when"), xenv, al_at(xctx, 0)), xctx, tvmap, ctx)
            }
        } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
            (xal_proper_list_len(e) >= 3) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let br = xal_t9c_raw_check_binds(head(tail(e)), (hn == "let*"), tvenv, tvenv, locs, locs, amaps, amaps, xenv, xenv, xctx, tvmap, ctx);
            if head(br).is_none() {
                br
            } else {
                xal_t9c_raw_check_items(tail(tail(e)), al_at(tail(br), 0), al_at(tail(br), 1), al_at(tail(br), 2), al_at(tail(br), 3), xctx, tvmap, ctx)
            }
        } else if (((hn == "bind") || (hn == "mv-let")) &&
            (xal_proper_list_len(e) >= 4) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let ps = head(tail(e));
            let prod = nth(2, e);
            let vs = if (pairp(prod) && al_truthy(&(xal_proper_list_p(prod))) && al_eq(head(prod), sym("values"))) {
                tail(prod)
            } else {
                None
            };
            let ptvs = xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx);
            let base = xal_t9c_raw_drop_ps(ps, tvenv);
            let ntv = if vs.is_none() {
                xal_t9c_tvs_bind_all(ps, ptvs, base)
            } else {
                xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx)
            };
            let nloc = xal_t9c_raw_add_locs(ps, locs);
            let nam = xal_t9c_raw_drop_ps_b(ps, amaps);
            let vts = xat9_values_types(prod, xenv, al_at(xctx, 0));
            let pr = if al_truthy(&(xat9_budget_err_msg(vts))) {
                cons(None, xat9_budget_err_msg(vts))
            } else {
                xal_t9c_raw_check_expr(prod, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            };
            if head(pr).is_none() {
                pr
            } else {
                let cr = xal_t9c_raw_check_bind_ps(ps, vs, prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx);
                if head(cr).is_none() {
                    cr
                } else {
                    xal_t9c_raw_check_items(tail(tail(tail(e))), ntv, nloc, nam, xat9_bind_types(ps, vts, xenv, al_at(xctx, 0), al_at(xctx, 1)), xctx, tvmap, ctx)
                }
            }
        } else if ((hn == "lambda") &&
            (xal_proper_list_len(e) >= 3) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let rest = tail(tail(e));
            let b = if (pairp(rest) && al_eq(head(rest), sym("->")) && pairp(tail(rest))) {
                tail(tail(rest))
            } else {
                rest
            };
            xal_t9c_raw_check_items(b, xal_t9c_raw_drop_ps(head(tail(e)), tvenv), xal_t9c_raw_add_locs(head(tail(e)), locs), xal_t9c_raw_drop_ps_b(head(tail(e)), amaps), xat9_bind_types(head(tail(e)), None, xenv, al_at(xctx, 0), al_at(xctx, 1)), xctx, tvmap, ctx)
        } else if ((hn == "match") && (xal_proper_list_len(e) >= 2)) {
            let sr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
            if head(sr).is_none() {
                sr
            } else {
                let sty = xat9_type(head(tail(e)), xenv, al_at(xctx, 0));
                if al_truthy(&(xat9_budget_err_msg(sty))) {
                    cons(None, xat9_budget_err_msg(sty))
                } else {
                    xal_t9c_raw_check_match(tail(tail(e)), xal_t9c_tvs_of(head(tail(e)), tvenv, locs, amaps, ctx), sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
                }
            }
        } else if ((hn == "case") && (xal_proper_list_len(e) >= 2)) {
            let sr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
            if head(sr).is_none() {
                sr
            } else {
                xal_t9c_raw_check_case(tail(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            }
        } else if (hn == "cond") {
            xal_t9c_raw_check_cond(tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        } else {
            let pr = (if locs.contains_key(hn) { cons(true, true) } else { (if (al_at(ctx, 8)).contains_key(hn) { xal_t9c_raw_check_pargs(hn, (al_at(ctx, 8)).get(hn), tail(e), tvenv, locs, amaps, xenv, xctx, ctx) } else { (if (al_at(ctx, 3)).contains_key(hn) { {
                let g = (al_at(ctx, 3)).get(hn);
                xal_t9c_raw_check_pargs(hn, xal_t9c_gen_conc_psig(al_at(g, 4), xal_t9c_tvset(al_at(g, 2), HashMap::new()), None), tail(e), tvenv, locs, amaps, xenv, xctx, ctx)
            } } else { (if al_truthy(&(xal_t9c_operand_op_p(hn))) { xal_t9c_raw_check_op_args(hn, tail(e), tvenv, locs, amaps, xenv, xctx, ctx) } else { cons(true, true) }) }) }) });
            if head(pr).is_none() {
                pr
            } else {
                xal_t9c_raw_check_items(tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            }
        }
    }
}

/// Classifies a TV-mentioning return type as `'bare`, `'opt`, `'list`, `'vec`, or nil if concrete arms are permitted.
// local
fn xal_t9c_ret_tv_kind(raw_ret: Val, tvmap: HashMap<String, Val>) -> Val {
    if (symbolp(raw_ret) &&
        (!raw_ret.is_none()) &&
        tvmap.contains_key(string_downcase(raw_ret.to_string()))) {
        sym("bare")
    } else if (!(pairp(raw_ret) &&
        al_truthy(&(xal_proper_list_p(raw_ret))) &&
        symbolp(head(raw_ret)) &&
        (!head(raw_ret).is_none()))) {
        None
    } else {
        let h = string_downcase(head(raw_ret).to_string());
        let n = xal_proper_list_len(raw_ret);
        if ((n == 2) && (h == "?")) {
            if (!((xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap)).is_none())) {
                sym("opt")
            } else {
                None
            }
        } else if ((n == 2) && (h == "list")) {
            if (!((xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap)).is_none())) {
                sym("list")
            } else {
                None
            }
        } else if (((n == 2) || (n == 3)) && ((h == "vec") || (h == "pvec"))) {
            if (!((xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap)).is_none())) {
                sym("vec")
            } else {
                None
            }
        } else if ((n == 3) && (h == "pair")) {
            if ((!((xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap)).is_none())) ||
                (!((xal_t9c_ret_tv_kind(nth(2, raw_ret), tvmap)).is_none()))) {
                sym("bare")
            } else {
                None
            }
        } else if ((n == 2) && pairp(nth(1, raw_ret))) {
            xal_t9c_ret_tv_kind(head(raw_ret), tvmap)
        } else {
            None
        }
    }
}

/// True for builtins that always return a concrete scalar type (i64/bool/str), never `any` or a caller TV.
// local
fn xal_t9c_conc_builtin_p(hn: String) -> bool {
    al_or(
        xal_t9c_poly_scalar_p(hn),
        || al_or(
            xal_t9c_operand_op_p(hn),
            || ((hn == "/") || ((hn == "mod") || ((hn == "=") || (hn == "char-code"))))
        )
    )
}

/// True when expression `e` (with no caller TVs) definitely has a concrete non-`any` static type.
// local
fn xal_t9c_expr_concrete_p(e: Val, tvenv: HashMap<String, Val>, cenv: HashMap<String, bool>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, ctx: Vec<Val>) -> bool {
    if e.is_none() {
        None
    } else if (numberp(e) || stringp(e) || al_eq(e, true)) {
        true
    } else if symbolp(e) {
        al_map_get_or(cenv, string_downcase(e.to_string()), None)
    } else if (!(pairp(e) && al_truthy(&(xal_proper_list_p(e))) && symbolp(head(e)) && (!head(e).is_none()))) {
        None
    } else {
        let hn = string_downcase(head(e).to_string());
        if ((hn == "quote") || (hn == "quasiquote") || (hn == "__xa_vec_lit")) {
            true
        } else if ((hn == "list") || (hn == "vec")) {
            pairp(tail(e))
        } else if ((hn == "cons") || (hn == "tuple") || (hn == "map") || (hn == "make-map")) {
            true
        } else if (((hn == "car") || (hn == "cdr") || (hn == "at") || (hn == "vec-ref")) && pairp(tail(e))) {
            xal_t9c_expr_concrete_p(head(tail(e)), tvenv, cenv, locs, amaps, ctx)
        } else if ((hn == "nth") && pairp(tail(e)) && pairp(tail(tail(e)))) {
            xal_t9c_expr_concrete_p(nth(2, e), tvenv, cenv, locs, amaps, ctx)
        } else if (((hn == "progn") || (hn == "with-arena")) && pairp(tail(e))) {
            xal_t9c_expr_concrete_p(xal_t9c_raw_last(tail(e)), tvenv, cenv, locs, amaps, ctx)
        } else if locs.contains_key(hn) {
            None
        } else if al_truthy(&(xal_t9c_conc_builtin_p(hn))) {
            true
        } else if (al_at(ctx, 0)).contains_key(hn) {
            let trec = (al_at(ctx, 1)).get((al_at(ctx, 0)).get(hn));
            let tm = xal_t9c_find_method(al_at(trec, 2), hn);
            let tvs = map_put(HashMap::new(), string_downcase((al_at(trec, 1)).to_string()), true);
            (
                (!tm.is_none()) &&
                (
                    (!(al_truthy(&(xal_t9c_dynamic_ann_p(al_at(tm, 2)))))) &&
                    (!(al_truthy(&(xal_t9c_ty_mentions_tv_p(al_at(tm, 2), tvs)))))
                )
            )
        } else if (al_at(ctx, 3)).contains_key(hn) {
            let g = (al_at(ctx, 3)).get(hn);
            let sig = al_at(g, 5);
            let rt = if (pairp(sig) && al_eq(head(sig), sym("->")) && pairp(tail(sig))) {
                head(tail(sig))
            } else {
                None
            };
            let tvset = xal_t9c_tvset(al_at(g, 2), HashMap::new());
            (
                (!rt.is_none()) &&
                (
                    (!al_truthy(&(xal_t9c_dynamic_ann_p(rt)))) &&
                    (!(al_truthy(&(xal_t9c_ty_mentions_tv_p(rt, tvset)))))
                )
            )
        } else if (al_at(ctx, 4)).contains_key(hn) {
            (!(((al_at(ctx, 4)).get(hn)).is_none()))
        } else {
            None
        }
    }
}

/// Threads `tvenv`, `cenv`, `locs`, and `amaps` through `let`/`let*`/`par-let` bindings for return-position checks.
// local
fn xal_t9c_ret_binds(bs: Val, seq: bool, itv: HashMap<String, Val>, ctv: HashMap<String, Val>, ic: HashMap<String, bool>, cc: HashMap<String, bool>, iloc: HashMap<String, bool>, cloc: HashMap<String, bool>, iam: HashMap<String, bool>, cam: HashMap<String, bool>, tvmap: HashMap<String, Val>, ctx: Vec<Val>) -> Vec<Val> {
    if (!pairp(bs)) {
        vec![ctv, cc, cloc, cam]
    } else {
        let b = head(bs);
        let ut = (if al_truthy(&(seq)) { ctv } else { itv });
        let uc = (if al_truthy(&(seq)) { cc } else { ic });
        let ul = (if al_truthy(&(seq)) { cloc } else { iloc });
        let ua = (if al_truthy(&(seq)) { cam } else { iam });
        if (!(pairp(b) && al_truthy(&(xal_proper_list_p(b))) && (xal_proper_list_len(b) == 2))) {
            xal_t9c_ret_binds(tail(bs), seq, itv, ctv, ic, cc, iloc, cloc, iam, cam, tvmap, ctx)
        } else {
            let bv = head(b);
            let nm = xal_t9c_raw_binder_sym(bv);
            let ann = xat9_expand_ann(
                xal_t9c_raw_param_ann(bv),
                al_at(ctx, 9),
                xat9_vars(map_keys(tvmap), HashMap::new())
            );
            let itvs = xal_t9c_tvs_of(nth(1, b), ut, ul, ua, ctx);
            let iconc = if ((!ann.is_none()) && (!(al_eq(ann, sym("any"))))) {
                ((!al_truthy(&(xal_t9c_dynamic_ann_p(ann)))) && (xal_t9c_ann_tvs(ann, tvmap, None)).is_none())
            } else {
                (if itvs.is_none() { xal_t9c_expr_concrete_p(nth(1, b), ut, uc, ul, ua, ctx) } else { None })
            };
            let is_am = al_or(
                (if (!ann.is_none()) { xal_t9c_map_val_any_p(ann) } else { None }),
                || (if ann.is_none() { xal_t9c_any_map_p(nth(1, b), ul, ua) } else { None })
            );
            let ntv = (if nm.is_none() { ctv } else { (if itvs.is_none() { map_del(ctv, string_downcase(nm.to_string())) } else { map_put(ctv, string_downcase(nm.to_string()), itvs) }) });
            let nc = (if nm.is_none() { cc } else { (if al_truthy(&(iconc)) { map_put(cc, string_downcase(nm.to_string()), true) } else { map_del(cc, string_downcase(nm.to_string())) }) });
            let nloc = (if nm.is_none() { cloc } else { map_put(cloc, string_downcase(nm.to_string()), true) });
            let nam = (if nm.is_none() { cam } else { (if al_truthy(&(is_am)) { map_put(cam, string_downcase(nm.to_string()), true) } else { map_del(cam, string_downcase(nm.to_string())) }) });
            xal_t9c_ret_binds(tail(bs), seq, itv, ntv, ic, nc, iloc, nloc, iam, nam, tvmap, ctx)
        }
    }
}

/// Checks every expression in `es` at a TV-typed return position.
// local
fn xal_t9c_check_ret_list(es: Val, rkind: Val, tvenv: HashMap<String, Val>, cenv: HashMap<String, bool>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, tvmap: HashMap<String, Val>, ctx: Vec<Val>, gname: String) -> (bool, Val) {
    if (!pairp(es)) {
        cons(true, true)
    } else {
        let r = xal_t9c_check_ret_tv(head(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
        if head(r).is_none() {
            r
        } else {
            xal_t9c_check_ret_list(tail(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        }
    }
}

/// Checks every `match` clause body result at a TV-typed return position.
// local
fn xal_t9c_check_ret_match(cls: Val, stags: Vec<String>, rkind: Val, tvenv: HashMap<String, Val>, cenv: HashMap<String, bool>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, tvmap: HashMap<String, Val>, ctx: Vec<Val>, gname: String) -> (bool, Val) {
    if (!pairp(cls)) {
        cons(true, true)
    } else {
        let sp = xal_split_match_clause(head(cls));
        if ((al_at(sp, 0)).is_none() || al_eq(al_at(sp, 1), sym("__xt18a_end"))) {
            xal_t9c_check_ret_match(tail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else {
            let ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv);
            let nc = xal_t9c_raw_pat_drop_b(al_at(sp, 1), cenv);
            let nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs);
            let nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps);
            let r = xal_t9c_check_ret_tv(xal_t9c_raw_last(al_at(sp, 4)), rkind, ntv, nc, nloc, nam, tvmap, ctx, gname);
            if head(r).is_none() {
                r
            } else {
                xal_t9c_check_ret_match(tail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
            }
        }
    }
}

/// Walks every result position of `e` when a constrained generic declares a TV-typed return (`rkind`),
/// rejecting concrete values (and `nil` at non-nullable returns) that cannot inhabit the caller type variable.
// local
fn xal_t9c_check_ret_tv(e: Val, rkind: Val, tvenv: HashMap<String, Val>, cenv: HashMap<String, bool>, locs: HashMap<String, bool>, amaps: HashMap<String, bool>, tvmap: HashMap<String, Val>, ctx: Vec<Val>, gname: String) -> (bool, Val) {
    let err = cons(
        None,
        concat("Trait error: concrete return value of generic ", gname, " does not match its declared type variable return type")
    );
    if e.is_none() {
        if (al_eq(rkind, sym("opt")) || al_eq(rkind, sym("list"))) {
            cons(true, true)
        } else {
            err
        }
    } else if (!(pairp(e) && al_truthy(&(xal_proper_list_p(e))) && symbolp(head(e)) && (!head(e).is_none()))) {
        let etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx);
        if (etvs.is_none() && al_truthy(&(xal_t9c_expr_concrete_p(e, tvenv, cenv, locs, amaps, ctx)))) {
            err
        } else {
            cons(true, true)
        }
    } else {
        let hn = string_downcase(head(e).to_string());
        let n = xal_proper_list_len(e);
        if ((hn == "list") && (n == 1)) {
            if al_eq(rkind, sym("list")) {
                cons(true, true)
            } else {
                err
            }
        } else if ((hn == "vec") && (n == 1)) {
            if al_eq(rkind, sym("vec")) {
                cons(true, true)
            } else {
                err
            }
        } else if (((hn == "progn") || (hn == "with-arena")) && pairp(tail(e))) {
            xal_t9c_check_ret_tv(xal_t9c_raw_last(tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if ((hn == "if") && (n == 4)) {
            xal_t9c_check_ret_list(vec![nth(2, e), nth(3, e)], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if ((hn == "if") && (n == 3)) {
            xal_t9c_check_ret_list(vec![nth(2, e), None], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if (((hn == "when") || (hn == "unless")) && pairp(tail(e))) {
            xal_t9c_check_ret_list(vec![xal_t9c_raw_last(tail(e)), None], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if (hn == "cond") {
            xal_t9c_check_ret_list(xal_t9c_cond_results(tail(e), None), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if ((hn == "case") && (n >= 2)) {
            xal_t9c_check_ret_list(xal_t9c_case_results(tail(tail(e)), None), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if ((hn == "match") && (n >= 2)) {
            xal_t9c_check_ret_match(tail(tail(e)), xal_t9c_tvs_of(head(tail(e)), tvenv, locs, amaps, ctx), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if (hn == "or") {
            if tail(e).is_none() {
                xal_t9c_check_ret_tv(None, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
            } else if tail(tail(e)).is_none() {
                xal_t9c_check_ret_tv(head(tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
            } else {
                let etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx);
                if (etvs.is_none() &&
                    al_truthy(&(xal_t9c_expr_concrete_p(xal_t9c_raw_last(tail(e)), tvenv, cenv, locs, amaps, ctx)))) {
                    err
                } else {
                    cons(true, true)
                }
            }
        } else if ((hn == "and") && pairp(tail(e))) {
            xal_t9c_check_ret_list((if (n > 2) { vec![xal_t9c_raw_last(tail(e)), None] } else { tail(e) }), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
            (n >= 3) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let br = xal_t9c_ret_binds(head(tail(e)), (hn == "let*"), tvenv, tvenv, cenv, cenv, locs, locs, amaps, amaps, tvmap, ctx);
            xal_t9c_check_ret_tv(xal_t9c_raw_last(tail(tail(e))), rkind, al_at(br, 0), al_at(br, 1), al_at(br, 2), al_at(br, 3), tvmap, ctx, gname)
        } else if (((hn == "bind") || (hn == "mv-let")) &&
            (n >= 4) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let ps = head(tail(e));
            let prod = nth(2, e);
            let vs = if (pairp(prod) && al_truthy(&(xal_proper_list_p(prod))) && al_eq(head(prod), sym("values"))) {
                tail(prod)
            } else {
                None
            };
            let base = xal_t9c_raw_drop_ps(ps, tvenv);
            let ntv = if vs.is_none() {
                xal_t9c_tvs_bind_all(ps, xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx), base)
            } else {
                xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx)
            };
            xal_t9c_check_ret_tv(xal_t9c_raw_last(tail(tail(tail(e)))), rkind, ntv, xal_t9c_raw_drop_ps_b(ps, cenv), xal_t9c_raw_add_locs(ps, locs), xal_t9c_raw_drop_ps_b(ps, amaps), tvmap, ctx, gname)
        } else {
            let etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx);
            if (etvs.is_none() && al_truthy(&(xal_t9c_expr_concrete_p(e, tvenv, cenv, locs, amaps, ctx)))) {
                err
            } else {
                cons(true, true)
            }
        }
    }
}

/// Skips leading contract clauses (`requires`/`ensures`/`decreases`) to locate body expression forms.
// local
fn xal_t9c_raw_body_exprs(es: Val) -> Val {
    if (!pairp(es)) {
        None
    } else if al_truthy(&({
        let h = xal_t9c_head(head(es));
        ((h == "requires") || ((h == "ensures") || (h == "decreases")))
    })) {
        xal_t9c_raw_body_exprs(tail(es))
    } else {
        es
    }
}

/// Pre-substitution caller-TV flow and return-type audit of one constrained generic body: refuses caller-TV flows
/// through control/binder forms, typed relabels, direct lambdas, and concrete returns at TV-typed return positions.
// local
fn xal_t9c_check_generic_raw(g: Vec<Val>, tvmap: HashMap<String, Val>, cctx: Vec<Val>) -> (bool, Val) {
    let tvenv = xal_t9c_raw_param_tvenv(al_at(g, 4), tvmap, HashMap::new());
    let cenv = xal_t9c_raw_param_cenv(al_at(g, 4), tvmap, HashMap::new());
    let locs = xal_t9c_raw_add_locs(al_at(g, 4), HashMap::new());
    let amaps = xal_t9c_raw_param_amaps(al_at(g, 4), HashMap::new());
    let sig = al_at(g, 5);
    let has_ret = (pairp(sig) && (al_eq(head(sig), sym("->")) && pairp(tail(sig))));
    let raw_ret = (if al_truthy(&(has_ret)) { head(tail(sig)) } else { None });
    let bexprs = xal_t9c_raw_body_exprs(al_at(g, 6));
    let blast = xal_t9c_raw_last(bexprs);
    let gname = string_downcase((al_at(g, 1)).to_string());
    let vars = xat9_vars(al_at(g, 2), HashMap::new());
    let esigs = map_put(al_at(cctx, 9), sym("__xat9_vars"), vars);
    let xctx = vec![esigs, vars];
    let xenv = xat9_bind_types(al_at(g, 4), None, HashMap::new(), esigs, vars);
    let shape_error = xat9_audit(gname, vars, al_at(g, 4), bexprs, raw_ret, al_at(cctx, 9));
    let br = if al_truthy(&(shape_error)) {
        cons(None, shape_error)
    } else {
        xal_t9c_raw_check_items(bexprs, tvenv, locs, amaps, xenv, xctx, tvmap, cctx)
    };
    if head(br).is_none() {
        br
    } else {
        let exp_ret = (if al_truthy(&(has_ret)) { xat9_expand_ann(raw_ret, al_at(cctx, 9), vars) } else { None });
        let ret_tvs = (if al_truthy(&(has_ret)) { xal_t9c_ann_tvs(exp_ret, tvmap, None) } else { None });
        let btvs = (if blast.is_none() { None } else { xal_t9c_tvs_of(blast, tvenv, locs, amaps, cctx) });
        let rkind = if (al_truthy(&(has_ret)) &&
                (!ret_tvs.is_none()) &&
                (!al_truthy(&(xal_t9c_dynamic_ann_p(exp_ret))))) {
            xal_t9c_ret_tv_kind(exp_ret, tvmap)
        } else {
            None
        };
        if al_eq(exp_ret, sym("__xat9_budget_err")) {
            cons(None, "Type alias expansion size limit exceeded")
        } else if (al_truthy(&(has_ret)) &&
            (!al_truthy(&(xal_t9c_dynamic_ann_p(exp_ret)))) &&
            (!blast.is_none()) &&
            (!(al_truthy(&(xal_t9c_str_subset_p(btvs, ret_tvs))))) &&
            (!(al_truthy(&(xat9_slot_ok_p(exp_ret, blast, xenv, al_at(xctx, 0)))) &&
                (!(al_truthy(&(xal_t9c_fn_slot_p(exp_ret))) && al_truthy(&(xat9_tail_lambda_p(blast)))))))) {
            cons(
                None,
                concat("Trait error: return value of generic ", gname, " of a caller type variable does not match its declared return type")
            )
        } else if ((!rkind.is_none()) && pairp(bexprs)) {
            xal_t9c_check_ret_tv(blast, rkind, tvenv, cenv, locs, amaps, tvmap, cctx, gname)
        } else {
            cons(true, true)
        }
    }
}

/// Round 53/55/57 T9C negative extraction parity cases (kept in shard so `xal-st-t9c-extract-negs` stays under cap).
// local
fn xal_st_t9c_r55_negs() -> Vec<String> {
    let s = xal_st_t9c_r16_sink();
    vec![
        concat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (fx= (car (list x)) 0) t)) (def top () -> i64 (bad 5))"),
        concat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (< (car (list x)) 1) t)) (def top () -> i64 (bad 5))"),
        concat(s, "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (cat (car (list x)) \"a\") \"a\")) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (cmp (h (car (list x))) 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(struct Box (v i64)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (Box-v (make-Box (car (list x)))) 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(struct Box (v i64)) (def (bad (b Sh)) ((x b) (bx Box)) -> i64 (cmp (Box-v (Box-with-v bx (car (list x)))) 0)) (def top ((bx Box)) -> i64 (bad 5 bx))"),
        concat(s, "(trait (Ord2 a) (cmp2 ((x a) (k i64)) -> i64)) (impl (Ord2 i64) (def cmp2 ((x i64) (k i64)) -> i64 k)) (def (bad (b Sh)) ((x b)) -> i64 (cmp2 1 x)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (gk (a Ord)) ((x a) (k i64)) -> i64 (cmp x x)) (def (bad (b Sh)) ((x b)) -> i64 (gk 1 x)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> i64 x) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c x 0)) (def top () -> i64 (bad 5 t))"),
        concat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (cond (c x) (t 0))) (def top () -> i64 (bad 5 t))"),
        concat(s, "(def (bad (b Sh)) ((x b) (k i64)) -> i64 (case k (1 x) (else 0))) (def top () -> i64 (bad 5 1))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> i64 (and t x)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> i64 (or nil x)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c (progn x) 0)) (def top () -> i64 (bad 5 t))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> i64 ((lambda ((v i64)) v) x)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> i64 (bind ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> i64 (mv-let ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (or nil x))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (bind (u) (values x) (h u))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (data (Opt a) (Som (v a)) (Non)) (def (bad (b Sh)) ((x b)) -> i64 (match (Som x) ((Som y) (h y)) (Non 0))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (at (vec x) 0))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (nth 0 (list x)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (cdr (cons 1 x)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> b 0) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> b (progn 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> b (fx+ 0 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> (list b) (list 0)) (def top () -> i64 (len (bad 5)))"),
        concat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> b (if c x 0)) (def top () -> i64 (bad 5 t))"),
        concat(s, "(module mm (export h) (def h ((v i64)) -> i64 v)) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/h x) 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(module mm (export Pt make-Pt Pt-x) (struct Pt (x i64))) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/make-Pt x) 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(trait (Ord3 a) (cmp3 ((x a) (k (list any))) -> i64)) (impl (Ord3 i64) (def cmp3 ((x i64) (k (list any))) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp3 1 (list x))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (bad (b Sh)) ((x b) (c bool)) -> i64 (hf (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5 t))"),
        concat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> (fn () b) (lambda () (if c x 0))) (def top () -> i64 (progn (bad 5 t) 0))"),
        concat(s, "(def (bad (b Sh)) ((x b) (k i64)) -> b (case k (1 x))) (def top () -> i64 (bad 5 1))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> i64 (progn (list-head-or x 0) 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a))) (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a))) (def (bad (b Sh)) ((x b) (y (D5 i64))) -> i64 0) (def top () -> i64 0)"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u any) x)) (h u))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u (? any)) x)) (h u))) (def top () -> i64 (bad 5))"),
        concat(s, "(type AnyT any) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u AnyT) x)) (h u))) (def top () -> i64 (bad 5))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> b (let (((u any) 0)) u)) (def top () -> i64 (bad 5))"),
        concat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (list (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hvf ((fs (vec (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hvf (vec (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (reverse (list (lambda () x) (lambda () 0))))) (def top () -> i64 (bad 5))"),
        concat(s, "(def (dup a) ((v a)) -> (pair a a) (cons v v)) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup 1)))))))))))))))) (def top () -> i64 0)"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list x) (get m \"k\")))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ys list)) -> i64 (hli (append (list x) ys))) (def top ((ys list)) -> i64 (bad 5 ys))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list 0) (get m \"k\") (list x)))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ws (list any))) -> i64 (hli (append (list x) ws))) (def top ((ws (list any))) -> i64 (bad 5 ws))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> i64 (hli (list x (vec-ref tp 0)))) (def top ((tp (tuple i64 str))) -> i64 (bad 5 tp))"),
        concat(s, "(def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> (list i64) (list x (vec-ref tp 0))) (def top ((tp (tuple i64 str))) -> i64 (len (bad 5 tp)))"),
        concat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple (fn () i64) str))) -> i64 (hlf (list (lambda () x) (vec-ref tp 0)))) (def top ((tp (tuple (fn () i64) str))) -> i64 (bad 5 tp))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (pl (pair i64 (list i64)))) -> i64 (hli (list x (nth 1 pl)))) (def top ((pl (pair i64 (list i64)))) -> i64 (bad 5 pl))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (list x) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 0 0)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp -2 \"s\")))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (cons ((lambda (z) z) x) (list 0)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str i64))) -> i64 (hm (put m \"k\" ((lambda (z) z) x)))) (def top ((m (map str i64))) -> i64 (bad 5 m))"),
        concat(s, "(def (bad (b Sh)) ((x b)) -> (list i64) (append (list 0) (list ((lambda (z) z) x)))) (def top () -> i64 (len (bad 5)))"),
        concat(s, "(def hv ((v (vec i64))) -> i64 0) (def (bad (b Sh)) ((x b) (v (vec i64))) -> i64 (hv (vec-set v 0 ((lambda (z) z) x)))) (def top ((v (vec i64))) -> i64 (bad 5 v))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (put m \"k\" x))) (hm m))) (def top () -> i64 (bad 5))"),
        concat(s, "(def (pk a) ((m (map str a)) (v a)) -> (map str a) (put m \"k\" v)) (def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hvf ((fs (vec (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((v (vec (fn (b) i64))) (vec (lambda ((q b)) 0)))) (hvf (vec-set v 0 d)))) (def top () -> i64 (bad 5 0))"),
        concat(s, "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((m (map str (fn (b) i64))) (put (map) \"a\" (lambda ((q b)) 0)))) (hmf (put m \"k\" d)))) (def top () -> i64 (bad 5 0))"),
        concat(s, "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 d)))) (def top () -> i64 (bad 5 0))"),
        concat(s, "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 (lambda (q) q))))) (def top () -> i64 (bad 5))"),
        concat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((y (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        concat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let (((y i64) (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        concat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((x (car xs))) (if (functionp x) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        concat(s, "(impl (Sh bool) (def shw ((x bool)) -> i64 (if x 1 0))) (def (g (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (g t) 1 0))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((m2 (put m \"k\" x))) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((f (lambda () (put m \"k\" x)))) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (hm m) (put m \"k\" x) 0)) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if t (put m \"k\" x) m))) (hm m))) (def top () -> i64 (bad 5))"),
        concat(s, "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        concat(s, "(def (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        concat(s, "(def- (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        concat(s, "(defun-local (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        concat(s, "(data (D a) (functionp (v a)) (Nn)) (def (g (b Sh)) ((x b) (n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (g 5 3))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m (map)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (or m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (cond ((null x) m) (t m)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (let (((mb (map str b)) (vec-ref vv 0))) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (ll (list m))) (progn (pk (car ll) x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (progn (pk (vec-get-or vv 0 m) x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (struct (Bx a) (v a)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (bx (make-Bx m))) (progn (pk (Bx-v bx) x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (data (Op a) (Sm (v a)) (Nn)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (o (Sm m))) (progn (match o ((Sm mm) (pk mm x)) (Nn 0)) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (if (null x) (map) (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (or nil (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (hm m) (put m \"k\" x)) 0))) (def top () -> i64 (bad 5))")
    ]
}

/// Round 53/55/57/63/65/67 T9C positive extraction parity controls: gradual joins, map get, narrowing, T12 refinements.
// local
fn xal_st_t9c_r55_poss() -> Vec<String> {
    let s = xal_st_t9c_r16_sink();
    vec![
        concat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (good (b Sh)) ((xs (list b))) -> i64 (cmp (null xs) nil)) (def top ((w (list i64))) -> i64 (good w))"),
        concat(s, "(def (gk (a Ord)) ((x a) (k (list any))) -> i64 (cmp x x)) (def (good (b Sh)) ((x b)) -> i64 (gk 1 (list x))) (def top () -> i64 (good 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (get (put (map) \"k\" x) \"k\"))) (def top () -> i64 (good 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (h (cond (c x) (t 0)))) (def top () -> i64 (good 5 t))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (or x 0))) (def top () -> i64 (good 5))"),
        concat(s, "(def ap ((f (fn () any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ap (lambda () x))) (def top () -> i64 (good 5))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let ((f (if c (lambda () x) (lambda () 0)))) (hf f))) (def top () -> i64 (good 5 t))"),
        concat(s, "(def (good (b Sh)) ((x b) (c bool)) -> b (let (((u (or b str)) (if c x \"s\"))) (if (stringp u) x u))) (def top () -> i64 (good 5 t))"),
        concat(s, "(def (good (b Sh)) ((x b) (a any)) -> b (if a x a)) (def top () -> i64 (good 5 1))"),
        concat(s, "(def (good (b Sh)) ((m (map str b))) -> i64 (get m \"k\")) (def top ((m (map str i64))) -> i64 (good m))"),
        concat(s, "(type Pz (i64 b (> b 0))) (def h ((v Pz)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h 1)) (def top () -> i64 (good 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let (((u any) (if c x 0))) (h u))) (def top () -> i64 (good 5 t))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str (list i64)))) -> i64 (hli (append (get m \"k\") (list x)))) (def top ((m (map str (list i64)))) -> i64 (good 5 m))"),
        concat(s, "(trait (Ap a) (apf ((x a) (f (fn () i64))) -> i64)) (impl (Ap i64) (def apf ((x i64) (f (fn () i64))) -> i64 0)) (def (good (b Sh) (c2 Ap)) ((x b) (y c2) (c bool)) -> i64 (apf y (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (good 5 1 t))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> any x))) (def top () -> i64 (good 5))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (car (list (lambda () x) (lambda () 0))))) (def top () -> i64 (good 5))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (cadr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (nth 1 (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (at (vec (lambda () 0) (lambda () x)) 1))) (def top () -> i64 (good 5))"),
        concat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hlf (cdr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x (mod 5 2)))) (def top () -> i64 (good 5))"),
        concat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x 9223372036854775807))) (def top () -> i64 (good 5))"),
        concat(s, "(def hm ((m (map str any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hm (put (put (map) \"k\" x) \"j\" 0))) (def top () -> i64 (good 5))"),
        concat(s, "(def hf ((f (fn () (list i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> (list any) (list x)))) (def top () -> i64 (good 5))"),
        concat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str any))) -> i64 (hf (car (append (list (lambda () x)) (get m \"k\"))))) (def top ((m (map str any))) -> i64 (good 5 m))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 1 0)))) (def top () -> i64 (good 5))"),
        concat(s, "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
        concat(s, "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
        concat(s, "(struct (Box a) (v a)) (def (good (b Sh)) ((x b)) -> (Box any) (make-Box x)) (def top () -> i64 (progn (good 5) 0))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (car (cdr (list x 0))))) (def top () -> i64 (good 5))"),
        concat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (vec-ref (vec-set (vec x 0) 1 0) 0))) (def top () -> i64 (good 5))"),
        concat(s, "(def hlf ((fs (list (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let (((l (list (fn (b) i64))) (list (lambda ((q b)) 0)))) (hlf (append (list d) l)))) (def top () -> i64 (good 5 0))"),
        concat(s, "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let* ((m (map)) (m2 (put m \"b\" d)) (m3 (put m2 \"a\" (lambda ((q b)) 0)))) (hmf m3))) (def top () -> i64 (good 5 0))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (put m \"k\" x) (hm m))) (def top () -> i64 (good 5))"),
        concat(s, "(impl (Sh str) (def shw ((x str)) -> i64 2)) (def (good (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (good \"a\") 1 0))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (list (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
        concat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (idm a) ((m (map str a))) -> (map str a) m) (def (good (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (idm m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (good 5))"),
        concat(s, "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (if (functionp n) 1 0)) (def top () -> i64 (h 3))")
    ]
}

