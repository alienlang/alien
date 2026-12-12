// [Alien pure view (rust) | 43 fns, 0 structs | 4 effectful]
// effects: pmap=2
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True when every entry of a `__xa_newtype_meta` type-parameter list is a non-empty lowercase string.
// local
fn xal_t21a_tparams_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if (al_truthy(&(xal_t15_name_p(head(xs)))) && (head(xs) == string_downcase(head(xs)))) {
        xal_t21a_tparams_p(tail(xs))
    } else {
        None
    }
}

/// True when a raw base type slot is a non-boolean symbol or a non-empty proper list.
// local
fn xal_t21a_raw_type_p(x: Val) -> bool {
    if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        true
    } else {
        (if pairp(x) { xal_xif_proper_list_p(x) } else { None })
    }
}

/// Explicit-stack check that a serialized predicate list has no improper tails, no `__xa_` symbols, and <= 4096 nodes.
// local
fn xal_t21a_clean_p(stk: Vec<Val>, n: i64) -> bool {
    if stk.is_none() {
        true
    } else if (n > 4096) {
        None
    } else if pairp(head(stk)) {
        if al_truthy(&(xal_xif_proper_list_p(head(stk)))) {
            xal_t21a_clean_p(append(head(stk), tail(stk)), al_wrap((n + 1)))
        } else {
            None
        }
    } else if (symbolp(head(stk)) &&
        (!head(stk).is_none()) &&
        al_truthy(&({
            let s = string_downcase(head(stk).to_string());
            (
                (s.len() >= 5) &&
                ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
            )
        }))) {
        None
    } else {
        xal_t21a_clean_p(tail(stk), al_wrap((n + 1)))
    }
}

/// Validates a 7-element `(__xa_newtype_meta name ntparams tparams base-raw field preds)` XIF1 record.
pub fn xal_t21a_meta_p(m: String, f: Val) -> bool {
    if al_truthy(&(string_eq_at(m, 0, "(__xa_newtype_meta "))) {
        if (xal_list_len(f) == 7) {
            {
                let nm = nth(1, f);
                let ntp = nth(2, f);
                let tps = nth(3, f);
                let base = nth(4, f);
                let fld = nth(5, f);
                let preds = nth(6, f);
                if al_truthy(&(xal_t15_name_p(nm))) {
                    if (nm == string_downcase(nm)) {
                        if numberp(ntp) {
                            if (!f64p(ntp)) {
                                if (ntp >= 0) {
                                    if al_truthy(&(xal_xif_proper_list_p(tps))) {
                                        if (xal_list_len(tps) == ntp) {
                                            if al_truthy(&(xal_t21a_tparams_p(tps))) {
                                                if al_truthy(&(xal_t21a_raw_type_p(base))) {
                                                    if al_truthy(&(xal_t21a_clean_p(vec![base], 0))) {
                                                        if al_truthy(&(xal_t15_name_p(fld))) {
                                                            if preds.is_none() {
                                                                true
                                                            } else {
                                                                if pairp(preds) {
                                                                    if al_truthy(&(xal_xif_proper_list_p(preds))) {
                                                                        xal_t21a_clean_p(vec![preds], 0)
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Duplicate-detection key `(cons "nt" <name>)` for a `__xa_newtype_meta` record, or nil if unparseable.
pub fn xal_t21a_dup_key(m: String) -> Val {
    let nm = xal_xif_meta_name(m);
    if nm.is_none() {
        None
    } else {
        cons("nt", nm)
    }
}

/// Duplicate-walker step handling both newtype full-payload comparison and legacy unique-owner checks.
/// Identical `__xa_newtype_meta` payloads for one name merge across units; different payloads fail with
/// `cross-unit newtype mismatch: <n>`. Collisions between a newtype and a struct/data/type fail as duplicates.
pub fn xal_t21a_dup_step(m: String, kn: Val, idx: i64, paths: XalStrlist, seen: HashMap<String, Val>) -> (Val, HashMap<String, Val>) {
    let kind = head(kn);
    let nm = tail(kn);
    let key = concat(kind, ":", nm);
    let prev = seen.get(key);
    if (kind == "nt") {
        let tprev = seen.get(concat("typ:", nm));
        if ((!tprev.is_none()) && (!(tprev == idx))) {
            cons(
                concat("Link error: cross-unit newtype mismatch: ", nm, " (conflicts with type in ", nth(tprev, paths), " and ", nth(idx, paths), ")"),
                seen
            )
        } else if prev.is_none() {
            cons(None, map_put(seen, key, cons(idx, m)))
        } else if (tail(prev) == m) {
            cons(None, seen)
        } else {
            cons(
                concat("Link error: cross-unit newtype mismatch: ", nm, " (defined differently in ", nth(head(prev), paths), " and ", nth(idx, paths), ")"),
                seen
            )
        }
    } else if ((kind == "typ") && seen.contains_key(concat("nt:", nm))) {
        let nprev = seen.get(concat("nt:", nm));
        if (!(head(nprev) == idx)) {
            cons(
                concat("Link error: cross-unit newtype mismatch: ", nm, " (conflicts with type in ", nth(head(nprev), paths), " and ", nth(idx, paths), ")"),
                seen
            )
        } else {
            cons(None, map_put(seen, key, idx))
        }
    } else if ((!prev.is_none()) && (!(prev == idx))) {
        cons(
            concat(xal_xif_dup_kind_msg(kind), nm, " defined in both ", nth(prev, paths), " and ", nth(idx, paths)),
            seen
        )
    } else {
        cons(None, map_put(seen, key, idx))
    }
}

/// Strips a single leading `!` or `&` sigil from a lowercased type name token.
// local
fn xal_t21a_strip_sigil(s: String) -> String {
    if ((s.len() > 1) && ((al_at(s, 0) == 33) || (al_at(s, 0) == 38))) {
        (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    }
}

/// True for the five packed vector family base names (after sigil stripping).
// local
fn xal_t21a_packed_vec_p(s: String) -> bool {
    (
        (s == "i64-vec") ||
        ((s == "f64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
    )
}

/// Collects the set of all lowercase newtype names declared by `__xa_newtype_meta` across all units in `imap`.
// local
fn xal_t21a_collect_nt_metas(ms: XalStrlist, acc: XalStrset) -> XalStrset {
    if ms.is_none() {
        acc
    } else {
        let m = head(ms);
        let nm = (if (xal_t15_meta_head(m) == "__xa_newtype_meta") { xal_xif_meta_name(m) } else { None });
        xal_t21a_collect_nt_metas(tail(ms), (if al_truthy(&(nm)) { map_put(acc, string_downcase(nm), true) } else { acc }))
    }
}

/// Walks every unit index in `ks` to union all declared newtype names in `imap`.
// local
fn xal_t21a_nt_names_loop(ks: XalIntlist, imap: XalIdxvecmap, acc: XalStrset) -> XalStrset {
    if ks.is_none() {
        acc
    } else {
        let rec = imap.get(head(ks));
        xal_t21a_nt_names_loop(tail(ks), imap, (if rec.is_none() { acc } else { xal_t21a_collect_nt_metas(al_at(rec, 1), acc) }))
    }
}

/// Set of all lowercase newtype names declared anywhere in `imap`.
pub fn xal_t21a_nt_names(imap: XalIdxvecmap) -> XalStrset {
    xal_t21a_nt_names_loop(map_keys(imap), imap, HashMap::new())
}

/// Explicit-stack check whether any parsed type expression in `stk` mentions a known newtype or a compound vector length.
// local
fn xal_t21a_type_needs_t21_p(stk: Vec<Val>, nt_names: XalStrset, n: i64) -> bool {
    if (stk.is_none() || (n > 100000)) {
        None
    } else if (symbolp(head(stk)) && (!head(stk).is_none())) {
        let low = xal_t21a_strip_sigil(string_downcase(head(stk).to_string()));
        if nt_names.contains_key(low) {
            true
        } else {
            xal_t21a_type_needs_t21_p(tail(stk), nt_names, al_wrap((n + 1)))
        }
    } else if pairp(head(stk)) {
        let x = head(stk);
        if (al_truthy(&(xal_xif_proper_list_p(x))) && symbolp(head(x)) && (!head(x).is_none())) {
            let hlow = xal_t21a_strip_sigil(string_downcase(head(x).to_string()));
            let ln = xal_list_len(x);
            if nt_names.contains_key(hlow) {
                true
            } else if ((hlow == "vec") && (ln == 3) && pairp(nth(2, x))) {
                true
            } else if (al_truthy(&(xal_t21a_packed_vec_p(hlow))) && (ln == 2) && pairp(nth(1, x))) {
                true
            } else {
                xal_t21a_type_needs_t21_p(xal_xif_push_elems(tail(x), tail(stk)), nt_names, al_wrap((n + 1)))
            }
        } else {
            xal_t21a_type_needs_t21_p(xal_xif_push_elems(x, tail(stk)), nt_names, al_wrap((n + 1)))
        }
    } else {
        xal_t21a_type_needs_t21_p(tail(stk), nt_names, al_wrap((n + 1)))
    }
}

/// True when one XIF1 `M` metadata record requires the `t21` feature marker.
pub fn xal_t21a_meta_needs_t21_p(m: String, nt_names: XalStrset) -> bool {
    let h = xal_t15_meta_head(m);
    if (h == "__xa_newtype_meta") {
        true
    } else if ((h == "__xa_xif_feat") ||
        (h == "__xa_mod_meta") ||
        (h == "__xa_data_base") ||
        (h == "__xa_tgen_retry") ||
        (h == "__xa_tgen_none")) {
        None
    } else {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && pairp(head(al_at(r, 1))))) {
            None
        } else {
            let f = head(al_at(r, 1));
            if ((h == "__xa_struct_meta") && (xal_list_len(f) >= 6)) {
                xal_t21a_type_needs_t21_p(vec![nth(5, f)], nt_names, 0)
            } else if ((h == "__xa_data_meta") && (xal_list_len(f) >= 7)) {
                xal_t21a_type_needs_t21_p(vec![nth(6, f)], nt_names, 0)
            } else if ((h == "__xa_type_meta") && (xal_list_len(f) >= 5)) {
                xal_t21a_type_needs_t21_p(vec![nth(4, f)], nt_names, 0)
            } else if ((h == "__xa_trait_meta") ||
                (h == "__xa_trait_meta2") ||
                (h == "__xa_impl_meta") ||
                (h == "__xa_impl_meta2") ||
                (h == "__xa_tgen_meta")) {
                xal_t21a_type_needs_t21_p(vec![tail(f)], nt_names, 0)
            } else {
                None
            }
        }
    }
}

/// True when any metadata entry of a unit requires the `t21` feature marker.
// local
fn xal_t21a_metas_need_t21_p(ms: XalStrlist, nt_names: XalStrset) -> bool {
    if ms.is_none() {
        None
    } else if al_truthy(&(xal_t21a_meta_needs_t21_p(head(ms), nt_names))) {
        true
    } else {
        xal_t21a_metas_need_t21_p(tail(ms), nt_names)
    }
}

/// True when one XIF1 `S` signature stub mentions a known newtype or a compound vector length in type positions.
pub fn xal_t21a_sig_needs_t21_p(stub: String, nt_names: XalStrset) -> bool {
    let r = try_parse_lisp(stub);
    if (!(al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && pairp(head(al_at(r, 1))))) {
        None
    } else {
        let f = head(al_at(r, 1));
        if (pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f))))) {
            xal_t21a_type_needs_t21_p(xal_xif_stub_param_types(nth(2, f), vec![tail(tail(tail(f)))]), nt_names, 0)
        } else {
            None
        }
    }
}

/// True when any signature record of a unit requires the `t21` feature marker.
// local
fn xal_t21a_sigs_need_t21_p(sigs: XalVeclist, nt_names: XalStrset) -> bool {
    if sigs.is_none() {
        None
    } else if al_truthy(&(xal_t21a_sig_needs_t21_p(al_at(head(sigs), 2), nt_names))) {
        true
    } else {
        xal_t21a_sigs_need_t21_p(tail(sigs), nt_names)
    }
}

/// Precomputes per-producer Wave-T21 status `(vec has-t21-marker needs-t21 err-or-nil)` for every unit in `imap`;
/// `needs-t21` covers Pillar A newtype records and mentions and the Pillar C compound-length and `#L:` scans.
// local
fn xal_t21a_build_pmap(ks: XalIntlist, imap: XalIdxvecmap, nt_names: XalStrset, acc: XalIdxvecmap) -> XalIdxvecmap {
    if ks.is_none() {
        acc
    } else {
        let u = head(ks);
        let rec = imap.get(u);
        let metas = (if rec.is_none() { None } else { al_at(rec, 1) });
        let sigs = (if rec.is_none() { None } else { al_at(rec, 2) });
        let has_mk = xal_t15_member_p("(__xa_xif_feat \"t21\")", metas);
        let needs = al_or(
            xal_t21a_metas_need_t21_p(metas, nt_names),
            || al_or(
                xal_t21a_sigs_need_t21_p(sigs, nt_names),
                || al_or(xal_t21_metas_need_marker_p(metas), || xal_t21_sigs_need_marker_p(sigs))
            )
        );
        let err = if (al_truthy(&(needs)) && (!al_truthy(&(has_mk)))) {
            concat("cross-unit interface of ", u.to_string(), " uses Wave-T21 records without the t21 marker")
        } else {
            None
        };
        xal_t21a_build_pmap(tail(ks), imap, nt_names, map_put(acc, u, vec![has_mk, needs, err]))
    }
}

/// Builds cached Wave-T21 context `(vec nt-names pmap)` stored at slot 6 of `ictx`.
pub fn xal_t21a_build_info(imap: XalIdxvecmap) -> Vec<Val> {
    let nt_names = xal_t21a_nt_names(imap);
    vec![nt_names, xal_t21a_build_pmap(map_keys(imap), imap, nt_names, HashMap::new())]
}

/// Retrieves cached Wave-T21 info from `ictx` slot 6, building on demand for contexts without slot 6.
pub fn xal_t21a_info_of(ictx: Vec<Val>) -> Vec<Val> {
    let cached = al_vec_get_or(ictx, 6, None);
    if cached.is_none() {
        xal_t21a_build_info(al_at(ictx, 0))
    } else {
        cached
    }
}

/// Runs an incremental build pipeline thunk under `xa-try`, turning a Wave-T21 producer-check trap into a pipeline error.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_t21a_run_pipe(thunk: impl Fn() -> Vec<Val>) -> Vec<Val> {
    let r = xa_try(thunk);
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        vec![None, None, 0, 0, (al_at(r, 1)).to_string(), None]
    }
}

/// Validates producer unit `pidx` against its own `(__xa_xif_feat "t21")` marker; traps with the exact Section 7.1
/// diagnostic if its metadata or signatures use Wave-T21 records without the marker.
pub fn xal_t21a_chk_producer(pidx: i64, ictx: Vec<Val>) -> bool {
    let pmap = al_at(xal_t21a_info_of(ictx), 1);
    let pinfo = pmap.get(pidx);
    if (al_truthy(&(pinfo)) && al_truthy(&(al_at(pinfo, 2)))) {
        panic!("{}", al_at(pinfo, 2));
    } else {
        true
    }
}

/// True when a producer in `pids` publishes Wave-T21 records without the `t21` marker (its producer check would trap).
// local
fn xal_t21a_pids_pending_p(pids: XalIntlist, pmap: XalIdxvecmap) -> bool {
    if pids.is_none() {
        None
    } else {
        let pinfo = pmap.get(head(pids));
        if (al_truthy(&(pinfo)) && al_truthy(&(al_at(pinfo, 2)))) {
            true
        } else {
            xal_t21a_pids_pending_p(tail(pids), pmap)
        }
    }
}

/// True when some unit's isolated interface names a sibling newtype without the `t21` marker it gains only from its
/// own phase-2 re-derivation.
pub fn xal_t21a_any_pending_p(ictx: Vec<Val>) -> bool {
    let pmap = al_at(xal_t21a_info_of(ictx), 1);
    xal_t21a_pids_pending_p(map_keys(pmap), pmap)
}

/// Marks every pending producer of `pmap` as carrying the marker (status `(vec t needs nil)`).
// local
fn xal_t21a_relax_pmap(ks: XalIntlist, pmap: XalIdxvecmap) -> XalIdxvecmap {
    if ks.is_none() {
        pmap
    } else {
        let pinfo = pmap.get(head(ks));
        xal_t21a_relax_pmap(tail(ks), if (al_truthy(&(pinfo)) && al_truthy(&(al_at(pinfo, 2)))) {
            map_put(pmap, head(ks), vec![true, al_at(pinfo, 1), None])
        } else {
            pmap
        })
    }
}

/// Phase-2-only interface context in which pending producers' groups count as marked: every unit of the build comes
/// from the same compiler, and the strict context is still used for the final interfaces and every object compile.
pub fn xal_t21a_relax_pending(ictx: Vec<Val>) -> Vec<Val> {
    let info = xal_t21a_info_of(ictx);
    vec![
        al_at(ictx, 0),
        al_at(ictx, 1),
        al_at(ictx, 2),
        al_at(ictx, 3),
        al_vec_get_or(ictx, 4, None),
        al_vec_get_or(ictx, 5, None),
        vec![al_at(info, 0), xal_t21a_relax_pmap(map_keys(al_at(info, 1)), al_at(info, 1))]
    ]
}

/// True when producer `pidx` carries `(__xa_xif_feat "t21")`.
// local
fn xal_t21a_prod_has_marker_p(pidx: i64, ictx: Vec<Val>) -> bool {
    let pinfo = (al_at(xal_t21a_info_of(ictx), 1)).get(pidx);
    if pinfo.is_none() {
        None
    } else {
        al_at(pinfo, 0)
    }
}

/// True when any producer in `pids` has either Wave-T21 records or the `t21` feature marker.
pub fn xal_t21a_any_t21_producer_p(pids: XalIntlist, ictx: Vec<Val>) -> bool {
    if pids.is_none() {
        None
    } else {
        let pinfo = (al_at(xal_t21a_info_of(ictx), 1)).get(head(pids));
        if (al_truthy(&(pinfo)) && (al_truthy(&(al_at(pinfo, 0))) || al_truthy(&(al_at(pinfo, 1))))) {
            true
        } else {
            xal_t21a_any_t21_producer_p(tail(pids), ictx)
        }
    }
}

/// True when a `__xa_newtype_meta` record's base type mentions a sibling trigger outside its own type parameters.
// local
fn xal_t21a_nt_meta_needs_p(m: String, self_: i64, tmap: HashMap<String, XalIntlist>) -> bool {
    let r = try_parse_lisp(m);
    if (!(al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && pairp(head(al_at(r, 1))))) {
        None
    } else {
        let f = head(al_at(r, 1));
        if (xal_list_len(f) == 7) {
            xal_xif_syms_hit_sib(xal_xif_syms_loop(vec![nth(4, f)], None), nth(3, f), self_, tmap)
        } else {
            None
        }
    }
}

/// Checks whether any `__xa_newtype_meta` in `metas` depends on a sibling trigger.
// local
fn xal_t21a_nt_metas_refine_p(metas: XalStrlist, self_: i64, tmap: HashMap<String, XalIntlist>) -> bool {
    if metas.is_none() {
        None
    } else if (al_truthy(&(string_eq_at(head(metas), 0, "(__xa_newtype_meta "))) &&
        al_truthy(&(xal_t21a_nt_meta_needs_p(head(metas), self_, tmap)))) {
        true
    } else {
        xal_t21a_nt_metas_refine_p(tail(metas), self_, tmap)
    }
}

/// Checks whether any signature of unit `self` mentions a newtype declared by a sibling unit (triggering phase-2 refinement).
// local
fn xal_t21a_sigs_refine_p(sigs: XalVeclist, self_: i64, nt_names: XalStrset, tmap: HashMap<String, XalIntlist>) -> bool {
    if sigs.is_none() {
        None
    } else if al_truthy(&({
        let stub = al_at(head(sigs), 2);
        if al_truthy(&(xal_t21a_sig_needs_t21_p(stub, nt_names))) {
            xal_xif_syms_hit_sib(xal_xif_meta_trig_syms(stub), None, self_, tmap)
        } else {
            None
        }
    })) {
        true
    } else {
        xal_t21a_sigs_refine_p(tail(sigs), self_, nt_names, tmap)
    }
}

/// Phase-2 refinement gate for Wave-T21: re-derive unit `self` when its newtypes or signatures reference sibling newtypes.
pub fn xal_t21a_needs_refine_p(self_: i64, rec: Vec<Val>, ictx: Vec<Val>) -> bool {
    let nt_names = al_at(xal_t21a_info_of(ictx), 0);
    let tmap = al_at(ictx, 1);
    al_or(
        xal_t21a_nt_metas_refine_p(al_at(rec, 1), self_, tmap),
        || if (nt_names.len() > 0) {
            xal_t21a_sigs_refine_p(al_at(rec, 2), self_, nt_names, tmap)
        } else {
            None
        }
    )
}

/// Adds every signature's producer index `(at (get smap nm) 0)` to producer set `acc`.
// local
fn xal_t21a_sig_prods(snames: XalStrlist, smap: XalVecmap, acc: XalIdxset) -> XalIdxset {
    if snames.is_none() {
        acc
    } else {
        let rec = smap.get(head(snames));
        xal_t21a_sig_prods(tail(snames), smap, (if al_truthy(&(rec)) { map_put(acc, al_at(rec, 0), true) } else { acc }))
    }
}

/// Filters sorted signature names `snames` to those produced by unit `pidx`, preserving sorted order.
// local
fn xal_t21a_sigs_for_prod(snames: XalStrlist, pidx: i64, smap: XalVecmap, acc: XalStrlist) -> XalStrlist {
    if snames.is_none() {
        reverse(acc)
    } else {
        let rec = smap.get(head(snames));
        xal_t21a_sigs_for_prod(tail(snames), pidx, smap, (if (al_truthy(&(rec)) && (al_at(rec, 0) == pidx)) { cons(head(snames), acc) } else { acc }))
    }
}

/// Prepends `xs` onto `acc` in reverse order (so reversing `acc` yields `xs` in original order).
// local
fn xal_t21a_push_rev(xs: XalStrlist, acc: XalStrlist) -> XalStrlist {
    if xs.is_none() {
        acc
    } else {
        xal_t21a_push_rev(tail(xs), cons(head(xs), acc))
    }
}

/// Emits per-producer `(xif-unit <idx> <t21-p>)` boundary, that producer's metadata (if in `mods`), and its signatures
/// in sorted name order, accumulating items in reverse order into `acc`.
// local
fn xal_t21a_group_items_loop(pids: XalIntlist, mods: XalIdxset, snames: XalStrlist, ictx: Vec<Val>, acc: XalStrlist) -> XalStrlist {
    if pids.is_none() {
        acc
    } else {
        let p = head(pids);
        let _chk = xal_t21a_chk_producer(p, ictx);
        let m_rev = if mods.contains_key(p) {
            xal_xif_meta_items_one(al_at((al_at(ictx, 0)).get(p), 1), None)
        } else {
            None
        };
        let psigs = xal_t21a_sigs_for_prod(snames, p, al_at(ictx, 2), None);
        let s_rev = xal_xif_sig_items(psigs, al_at(ictx, 2), None);
        if (m_rev.is_none() && s_rev.is_none()) {
            xal_t21a_group_items_loop(tail(pids), mods, snames, ictx, acc)
        } else {
            let bnd = concat("(xif-unit ", p.to_string(), " ", (if al_truthy(&(xal_t21a_prod_has_marker_p(p, ictx))) { "t" } else { "nil" }), ")\n");
            let __th_1 = acc;
            let __th_2 = cons(bnd, __th_1);
            let __th_3 = xal_t21a_push_rev(reverse(m_rev), __th_2);
            let __th_4 = xal_t21a_push_rev(reverse(s_rev), __th_3);
            xal_t21a_group_items_loop(tail(pids), mods, snames, ictx, __th_4)
        }
    }
}

/// Formats `xal-xif-meta-text-for` output: uses `(xif-unit <idx> <t21-p>)` groups when any selected producer carries
/// Wave-T21 records or the `t21` marker, and keeps byte-identical flat output otherwise.
pub fn xal_t21a_meta_text_for(mods: XalIdxset, ictx: Vec<Val>) -> String {
    let midx = xal_xif_sort_fx(map_keys(mods));
    if midx.is_none() {
        ""
    } else if al_truthy(&(xal_t21a_any_t21_producer_p(midx, ictx))) {
        let items = xal_t21a_group_items_loop(midx, mods, None, ictx, None);
        if items.is_none() {
            ""
        } else {
            bytes_concat(cons("(", append(reverse(items), vec![")\n"])))
        }
    } else {
        let m_items = xal_xif_meta_items(midx, ictx, None);
        if m_items.is_none() {
            ""
        } else {
            bytes_concat(cons("(", append(reverse(m_items), vec![")\n"])))
        }
    }
}

/// Formats `xal-xif-text-of` output: groups metadata and signatures per producer behind `(xif-unit <idx> <t21-p>)`
/// when any selected producer carries Wave-T21 records or `t21`, with `(xif-ustd ...)` outside all groups after the last.
pub fn xal_t21a_text_of(mods: XalIdxset, snames: XalStrlist, ustd: XalStrset, ictx: Vec<Val>) -> String {
    let p_all = xal_t21a_sig_prods(snames, al_at(ictx, 2), mods);
    let pids = xal_xif_sort_fx(map_keys(p_all));
    let u_items = xal_xif_ustd_items(xal_sort_str_list(map_keys(ustd)), None);
    if al_truthy(&(xal_t21a_any_t21_producer_p(pids, ictx))) {
        let g_items = xal_t21a_group_items_loop(pids, mods, snames, ictx, None);
        if (g_items.is_none() && u_items.is_none()) {
            ""
        } else {
            bytes_concat(cons("(", append(reverse(g_items), append(reverse(u_items), vec![")\n"]))))
        }
    } else {
        let midx = xal_xif_sort_fx(map_keys(mods));
        let m_items = xal_xif_meta_items(midx, ictx, None);
        let s_items = xal_xif_sig_items(snames, al_at(ictx, 2), None);
        if (m_items.is_none() && s_items.is_none() && u_items.is_none()) {
            ""
        } else {
            bytes_concat(cons("(", append(reverse(m_items), append(reverse(s_items), append(reverse(u_items), vec![")\n"])))))
        }
    }
}

/// Runs a thunk under `xa-try` and verifies it traps with a message containing `needle`; returns nil on match or failure text.
// local
// !caps: !try
fn xal_t21a_st_expect_err(label: String, needle: String, thunk: impl Fn() -> Val) -> Option<String> {
    let r = xa_try(thunk);
    if al_eq(al_at(r, 0), sym("ok")) {
        concat("Self-test failed: t21a ", label, ": expected error containing ", needle, ", got ok")
    } else if (string_find((al_at(r, 1)).to_string(), needle, 0) >= 0) {
        None
    } else {
        concat("Self-test failed: t21a ", label, ": expected ", needle, ", got ", (al_at(r, 1)).to_string())
    }
}

/// Checks feature marker validation, 7-element `__xa_newtype_meta` validation, scanner version, header key, and `&` triggers.
// local
fn xal_t21a_st_records() -> Option<String> {
    let nt1 = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
    let nt2 = "(__xa_newtype_meta \"id\" 1 (\"a\") i64 \"val\" nil)";
    let nt3 = "(__xa_newtype_meta \"cb\" 1 (\"!e\") (fn (i64) i64 !e) \"val\" nil)";
    let nt4 = "(__xa_newtype_meta \"port\" 0 () i64 \"val\" ((and (>= p 1) (<= p 65535))))";
    let nt5 = "(__xa_newtype_meta \"acct/userid\" 0 () i64 \"val\" nil)";
    let bad = vec![
        "(__xa_xif_feat \"t99\")",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\")",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil extra)",
        "(__XA_NEWTYPE_META \"userid\" 0 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"UserId\" 0 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" -1 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (123) i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (\"A\") i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (a) i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () nil \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () __xa_evil \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () (vec __xa_evil) \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () i64 42 nil)",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" ((__xa_bad 1)))"
    ];
    let dh1 = al_at(xal_scan_sigs("(newtype UserId i64)\n"), 7);
    let dh2 = al_at(xal_scan_sigs("(newtype UserId f64)\n"), 7);
    let tmap = map_put(HashMap::new(), "buf", vec![0]);
    let (hk1, may1) = xal_iface_header_key("(newtype UserId i64)\n", "0123456789abcdef");
    let (hk2, may2) = xal_iface_header_key("(newtype UserId f64)\n", "fedcba9876543210");
    if (!(xal_sig_scanner_ver() == "xsg8-scan-v10")) {
        "Self-test failed: t21a xal-sig-scanner-ver is not xsg8-scan-v10"
    } else if (!(al_map_get_or(al_at(xal_scan_sigs("(def f-rec ((r (!record (:x i64)))) -> i64 1)"), 8), "f-rec", 0) == 1)) {
        "Self-test failed: xal-scan-sigs missed !record uniqueness bit"
    } else if (!(al_truthy(&(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")"))) &&
        (xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")")).is_none())) {
        "Self-test failed: t21a feature marker validation or dup key"
    } else if (!(al_truthy(&(xal_xif_valid_meta_p(nt1))) &&
        al_truthy(&(xal_xif_valid_meta_p(nt2))) &&
        al_truthy(&(xal_xif_valid_meta_p(nt3))) &&
        al_truthy(&(xal_xif_valid_meta_p(nt4))) &&
        al_truthy(&(xal_xif_valid_meta_p(nt5))))) {
        "Self-test failed: t21a rejected a valid 7-element __xa_newtype_meta"
    } else if al_truthy(&(xal_st_any_valid_meta_p(bad))) {
        "Self-test failed: t21a accepted a malformed __xa_newtype_meta or t99 marker"
    } else if ((!al_truthy(&(may1))) || (!al_truthy(&(may2))) || (hk1.len() == 0) || (hk1 == hk2)) {
        "Self-test failed: t21a xal-iface-header-key missed declaration-only newtype"
    } else if ((dh1.len() == 0) || (dh1 == dh2)) {
        "Self-test failed: t21a xal-scan-sigs did not hash newtype declaration"
    } else if (!((xal_xif_trig_idxs("&buf", tmap) == vec![0]) && (xal_xif_trig_idxs("!buf", tmap) == vec![0]))) {
        "Self-test failed: t21a xal-xif-trig-idxs did not strip leading &"
    } else {
        None
    }
}

/// Checks duplicate walker payload comparison: identical merge, conflicting payload rejection, and struct collision.
// local
fn xal_t21a_st_dups() -> Option<String> {
    let nt_i = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
    let nt_f = "(__xa_newtype_meta \"userid\" 0 () f64 \"val\" nil)";
    let st_u = "(__xa_struct_meta \"userid\" 1 (1) 0 (i64) nil)";
    let paths = vec!["a.aln", "b.aln"];
    let imap_same = map_put(map_put(HashMap::new(), 0, vec![None, vec![nt_i], None]), 1, vec![None, vec![nt_i], None]);
    let imap_diff = map_put(map_put(HashMap::new(), 0, vec![None, vec![nt_i], None]), 1, vec![None, vec![nt_f], None]);
    let imap_coll = map_put(map_put(HashMap::new(), 0, vec![None, vec![st_u], None]), 1, vec![None, vec![nt_i], None]);
    let err_same = xal_xif_dup_check(0, 2, imap_same, paths, HashMap::new());
    let err_diff = xal_xif_dup_check(0, 2, imap_diff, paths, HashMap::new());
    let err_coll = xal_xif_dup_check(0, 2, imap_coll, paths, HashMap::new());
    if (!err_same.is_none()) {
        concat("Self-test failed: t21a identical newtype metas did not merge: ", err_same.to_string())
    } else if (err_diff.is_none() || (string_find(err_diff, "cross-unit newtype mismatch: userid", 0) < 0)) {
        concat("Self-test failed: t21a conflicting newtype metas not rejected: ", err_diff.to_string())
    } else if (err_coll.is_none() || (string_find(err_coll, "cross-unit newtype mismatch: userid", 0) < 0)) {
        concat("Self-test failed: t21a newtype/struct collision not rejected: ", err_coll.to_string())
    } else {
        None
    }
}

/// Checks per-producer `t21` marker validation on metadata, signature-only producers, compound lengths, and both unit orders.
// local
// !caps: !try
fn xal_t21a_st_producers() -> Option<String> {
    let mk = "(__xa_xif_feat \"t21\")";
    let nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
    let sg_nt = vec!["use-id", 1, "(def use-id ((u UserId)) -> i64 nil)"];
    let sg_ok = vec!["plain", 1, "(def plain ((x i64)) -> i64 nil)"];
    let sg_cl = vec!["grow", 1, "(def (grow N) ((v (vec i64 (+ N 1)))) -> i64 nil)"];
    let im_nomk = map_put(map_put(HashMap::new(), 0, vec![vec!["userid"], vec![nt], None]), 1, vec![None, None, None]);
    let ic_nomk = xal_xif_context(im_nomk, 2, HashMap::new());
    let im_sig_ok = map_put(map_put(map_put(HashMap::new(), 0, vec![vec!["userid"], vec![mk, nt], None]), 1, vec![None, vec![mk], vec![sg_nt]]), 2, vec![None, None, None]);
    let ic_sig_ok = xal_xif_context(im_sig_ok, 3, HashMap::new());
    let im_sig_bad = map_put(map_put(map_put(HashMap::new(), 0, vec![vec!["userid"], vec![mk, nt], None]), 1, vec![None, None, vec![sg_nt]]), 2, vec![None, None, None]);
    let ic_sig_bad = xal_xif_context(im_sig_bad, 3, HashMap::new());
    let im_rev_bad = map_put(map_put(map_put(HashMap::new(), 0, vec![None, None, vec![sg_nt]]), 1, vec![vec!["userid"], vec![mk, nt], None]), 2, vec![None, None, None]);
    let ic_rev_bad = xal_xif_context(im_rev_bad, 3, HashMap::new());
    let im_ab_ok = map_put(map_put(map_put(HashMap::new(), 0, vec![vec!["userid"], vec![mk, nt], None]), 1, vec![None, None, vec![sg_ok]]), 2, vec![None, None, None]);
    let ic_ab_ok = xal_xif_context(im_ab_ok, 3, HashMap::new());
    let im_ba_ok = map_put(map_put(map_put(HashMap::new(), 0, vec![None, None, vec![sg_ok]]), 1, vec![vec!["userid"], vec![mk, nt], None]), 2, vec![None, None, None]);
    let ic_ba_ok = xal_xif_context(im_ba_ok, 3, HashMap::new());
    let im_cl_bad = map_put(map_put(HashMap::new(), 0, vec![None, None, vec![sg_cl]]), 1, vec![None, None, None]);
    let ic_cl_bad = xal_xif_context(im_cl_bad, 2, HashMap::new());
    let c_uid = bytes_concat(vec![bytes_u32(6), "userid"]);
    let c_use = bytes_concat(vec![bytes_u32(6), "use-id"]);
    let c_both = bytes_concat(vec![bytes_u32(6), "userid", bytes_u32(5), "plain"]);
    let c_grow = bytes_concat(vec![bytes_u32(4), "grow"]);
    al_or(
        xal_t21a_st_expect_err("meta-without-marker", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (|| {
            xal_xif_meta_text_for(1, c_uid, "", "", ic_nomk)
        })),
        || al_or(
            xal_t21a_st_expect_err("sig-only-without-marker", "cross-unit interface of 1 uses Wave-T21 records without the t21 marker", (|| {
                xal_xif_text_for(2, c_use, "", "", ic_sig_bad)
            })),
            || al_or(
                xal_t21a_st_expect_err("two-prods-ba-rej", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (|| {
                    xal_xif_text_for(2, c_use, "", "", ic_rev_bad)
                })),
                || al_or(
                    xal_t21a_st_expect_err("compound-len-without-marker", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (|| {
                        xal_xif_text_for(1, c_grow, "", "", ic_cl_bad)
                    })),
                    || {
                        let ok1 = xal_xif_text_for(2, c_use, "", "", ic_sig_ok);
                        let ok2 = xal_xif_text_for(2, c_both, "", "", ic_ab_ok);
                        let ok3 = xal_xif_text_for(2, c_both, "", "", ic_ba_ok);
                        if ((string_find(ok1, "(xif-unit 0 t)\n", 0) < 0) ||
                            (string_find(ok1, "(xif-unit 1 t)\n", 0) < 0) ||
                            (string_find(ok1, "(xif-sig \"use-id\"", 0) < 0)) {
                            concat("Self-test failed: t21a sig-only producer grouping: ", ok1)
                        } else if ((string_find(ok2, "(xif-unit 0 t)\n", 0) < 0) ||
                            (string_find(ok2, "(xif-unit 1 nil)\n", 0) < 0)) {
                            concat("Self-test failed: t21a two-producers AB grouping: ", ok2)
                        } else if ((string_find(ok3, "(xif-unit 0 nil)\n", 0) < 0) ||
                            (string_find(ok3, "(xif-unit 1 t)\n", 0) < 0)) {
                            concat("Self-test failed: t21a two-producers BA grouping: ", ok3)
                        } else {
                            None
                        }
                    }
                )
            )
        )
    )
}

/// Checks grouping layout: legacy units keep zero boundaries, T21 units emit per-producer groups, `xif-ustd` and pins
/// stay outside after the last group, and `xal-xif-meta-text-for` uses the same grouped format.
// local
fn xal_t21a_st_grouping() -> Option<String> {
    let mk = "(__xa_xif_feat \"t21\")";
    let nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
    let st = "(__xa_struct_meta \"pt\" 1 (1) 0 (i64) nil)";
    let sg_a = vec!["alpha", 1, "(def alpha ((u UserId)) -> i64 nil)"];
    let sg_b = vec!["beta", 1, "(def beta ((x i64)) -> i64 nil)"];
    let im_leg = map_put(map_put(HashMap::new(), 0, vec![vec!["pt"], vec![st], vec![sg_b]]), 1, vec![None, None, None]);
    let ic_leg = xal_xif_context(im_leg, 2, HashMap::new());
    let c_leg = bytes_concat(vec![bytes_u32(2), "pt", bytes_u32(4), "beta"]);
    let t_leg = xal_xif_text_for(1, c_leg, "", "", ic_leg);
    let m_leg = xal_xif_meta_text_for(1, c_leg, "", "", ic_leg);
    let im_t21 = map_put(map_put(map_put(HashMap::new(), 0, vec![vec!["userid"], vec![mk, nt], vec![sg_a]]), 1, vec![None, None, vec![sg_b]]), 2, vec![None, None, None]);
    let ic_t21 = xal_xif_context(im_t21, 3, map_put(HashMap::new(), "my-std", true));
    let c_t21 = bytes_concat(vec![bytes_u32(6), "userid", bytes_u32(5), "alpha", bytes_u32(4), "beta", bytes_u32(6), "my-std"]);
    let t_t21 = xal_xif_text_for(2, c_t21, "", "", ic_t21);
    let t_pin = xal_xif_items_with_pins(t_t21, "(xif-meta (__xa_data_base \"d\" 1000))");
    let m_t21 = xal_xif_meta_text_for(2, c_t21, "", "", ic_t21);
    let p_u0 = string_find(t_pin, "(xif-unit 0 t)\n", 0);
    let p_nt = string_find(t_pin, "(xif-meta (__xa_newtype_meta", 0);
    let p_al = string_find(t_pin, "(xif-sig \"alpha\"", 0);
    let p_u1 = string_find(t_pin, "(xif-unit 1 nil)\n", 0);
    let p_be = string_find(t_pin, "(xif-sig \"beta\"", 0);
    let p_us = string_find(t_pin, "(xif-ustd \"my-std\")", 0);
    let p_db = string_find(t_pin, "(xif-meta (__xa_data_base", 0);
    if ((string_find(t_leg, "xif-unit", 0) >= 0) || (string_find(m_leg, "xif-unit", 0) >= 0)) {
        "Self-test failed: t21a legacy non-T21 output emitted xif-unit boundary"
    } else if (!((p_u0 >= 0) &&
        (p_nt > p_u0) &&
        (p_al > p_nt) &&
        (p_u1 > p_al) &&
        (p_be > p_u1) &&
        (p_us > p_be) &&
        (p_db > p_us))) {
        concat("Self-test failed: t21a grouped output order wrong: ", t_pin)
    } else if ((string_find(m_t21, "(xif-unit 0 t)\n", 0) < 0) ||
        (string_find(m_t21, "(xif-meta (__xa_newtype_meta", 0) < 0) ||
        (string_find(m_t21, "xif-sig", 0) >= 0)) {
        concat("Self-test failed: t21a meta-text-for grouping wrong: ", m_t21)
    } else if (!(al_truthy(&(xal_t21a_needs_refine_p(1, vec![None, None, vec![sg_a]], ic_t21))))) {
        "Self-test failed: t21a phase-2 refine gate missed signature mentioning sibling newtype"
    } else {
        None
    }
}

/// Runs all Wave-T21 Pillar A linker self-tests, returning the first failure message or nil.
// !caps: !try
pub fn xal_run_self_test_t21a() -> Option<String> {
    al_or(
        xal_t21a_st_records(),
        || al_or(xal_t21a_st_dups(), || al_or(xal_t21a_st_producers(), || xal_t21a_st_grouping()))
    )
}

