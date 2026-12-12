// [Alien pure view (rust) | 132 fns, 0 structs | 30 effectful]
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

/// Construct a checked P0 optional runtime manifest record bundling trusted forms, signatures,
/// bridges, handwritten assembly stubs, static data IR, declared data labels, and relocations.
pub fn xa_acr_mk_manifest(name: Val, rt_forms: Val, expected_sigs: Val, bridge_map: Val, extra_asm_ir: Val, asm_roots: Val, extra_data_ir: Val, data_labels: Val, reloc_targets: Val) -> Val {
    vec![
        name,
        rt_forms,
        expected_sigs,
        bridge_map,
        extra_asm_ir,
        asm_roots,
        extra_data_ir,
        data_labels,
        reloc_targets
    ]
}

/// Return the manifest identifier string.
pub fn xa_acr_man_name(m: Val) -> Val {
    nth(0, m)
}

/// Return the manifest's trusted Alien-S v2 (data ...) and (routine ...) forms.
pub fn xa_acr_man_rt_forms(m: Val) -> Val {
    nth(1, m)
}

/// Return the manifest's exact-signature allowlist entries: ((name param-types ret-types) ...).
pub fn xa_acr_man_expected_sigs(m: Val) -> Val {
    nth(2, m)
}

/// Return the manifest's user-to-runtime bridge entries: ((user-fn rt-target arity) ...).
pub fn xa_acr_man_bridge_map(m: Val) -> Val {
    nth(3, m)
}

/// Return the manifest's forward x86-64 handwritten ASM IR list.
pub fn xa_acr_man_extra_asm_ir(m: Val) -> Val {
    nth(4, m)
}

/// Return the manifest's declared handwritten ASM root entries: ((label param-types ret-types) ...).
pub fn xa_acr_man_asm_roots(m: Val) -> Val {
    nth(5, m)
}

/// Return the manifest's forward x86-64 static .data IR list.
pub fn xa_acr_man_extra_data_ir(m: Val) -> Val {
    nth(6, m)
}

/// Return the manifest's declared static .data label list.
pub fn xa_acr_man_data_labels(m: Val) -> Val {
    nth(7, m)
}

/// Return the manifest's declared quad-label relocation target list.
pub fn xa_acr_man_reloc_targets(m: Val) -> Val {
    nth(8, m)
}

/// Return (cons t val) for an internal validation success result.
pub fn xa_acr_ok(v: Val) -> Val {
    cons(true, v)
}

/// Return (cons nil msg) for an internal fail-closed validation error.
pub fn xa_acr_err(msg: Val) -> Val {
    cons(None, msg)
}

/// True iff a validation result succeeded.
pub fn xa_acr_ok_p(r: Val) -> Val {
    (pairp(r) && (!head(r).is_none()))
}

/// Extract parameter type strings from parsed Alien-S v2 parameter descriptors ((nm ty nil) ...).
pub fn xa_acr_param_types(params: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_acr_param_types(tail(params), cons(nth(1, head(params)), acc))
    }
}

/// True iff every element of a type-name list equals "val".
pub fn xa_acr_all_val_types_p(tys: Val) -> Val {
    if tys.is_none() {
        true
    } else if (!(head(tys) == "val")) {
        None
    } else {
        xa_acr_all_val_types_p(tail(tys))
    }
}

/// Collect (entry ...) alias strings from parsed Alien-S v2 routine attrs.
pub fn xa_acr_collect_entry_aliases(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else {
        let a = head(attrs);
        if (pairp(a) && (head(a) == "entry")) {
            xa_acr_collect_entry_aliases(tail(attrs), xa_rev_prepend(tail(a), acc))
        } else {
            xa_acr_collect_entry_aliases(tail(attrs), acc)
        }
    }
}

/// Merge all key-value pairs from map src into map dst (tail-recursive over src keys).
pub fn xa_acr_merge_map_keys(ks: Val, src: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        let k = head(ks);
        let hit = xa_sb_get(k, src);
        xa_acr_merge_map_keys(tail(ks), src, (if hit.is_none() { dst } else { xa_sb_put(k, tail(hit), dst) }))
    }
}

/// Merge map src onto map dst, overwriting matching keys.
pub fn xa_acr_merge_map(src: Val, dst: Val) -> Val {
    xa_acr_merge_map_keys(map_keys(src), src, dst)
}

/// Collect label names from stock AIR (data ...) records into a membership map.
pub fn xa_acr_collect_air_data_names(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        xa_acr_collect_air_data_names(tail(items), xa_sb_put(nth(0, head(items)), true, acc))
    }
}

/// Build the complete set of stock .data and AIR (data ...) labels to prevent collisions.
// local
fn xa_acr_stock_data_names_from(items: Val) -> Val {
    xa_acr_collect_air_data_names(items, xa_air_m4b_collect_data_lbls(xa_air_m4b_rt_data_opts(None, None), HashMap::new()))
}

/// Index trusted stock symbols once and pass the same snapshot to validation and runtime lowering.
/// Returns (validation-result . stock-raw), so no caller can supply a competing stock symbol set.
pub fn xa_acr_prepare_manifest(man: Val) -> Val {
    let stock_raw = xa_air_rt_full_raw_and_lbl_map();
    cons(xa_acr_validate_manifest_with_stock(man, stock_raw), stock_raw)
}

/// Validate a standalone optional runtime manifest using the compiler's bundled stock runtime.
pub fn xa_acr_validate_manifest(man: Val) -> Val {
    head(xa_acr_prepare_manifest(man))
}

/// Index expected signature allowlist ((name ptypes rtypes) ...) into a map; fail closed on duplicates.
pub fn xa_acr_index_expected_sigs(xs: Val, seen: Val) -> Val {
    if xs.is_none() {
        xa_acr_ok(seen)
    } else {
        let it = head(xs);
        if (!(pairp(it) &&
            al_truthy(&(xa_air_proper_list_p(it))) &&
            (xa_list_len(it) == 3) &&
            stringp(nth(0, it)))) {
            xa_acr_err("acr-manifest: malformed expected-sigs entry")
        } else {
            let nm = nth(0, it);
            if (!((xa_sb_get(nm, seen)).is_none())) {
                xa_acr_err(concat("acr-manifest: duplicate expected signature for ", nm))
            } else {
                xa_acr_index_expected_sigs(tail(xs), xa_sb_put(nm, cons(nth(1, it), nth(2, it)), seen))
            }
        }
    }
}

/// Scan normalized x86-64 IR instructions for (label name) [opcode 0] and (quad-label name) [opcode 47].
/// Returns (cons label-map reloc-list) or (xa-acr-err ...) on duplicate label definitions.
pub fn xa_acr_scan_asm_ir(insts: Val, lbls: Val, relocs: Val) -> Val {
    if insts.is_none() {
        xa_acr_ok(cons(lbls, reverse(relocs)))
    } else {
        let ins = head(insts);
        let op = (if pairp(ins) { head(ins) } else { -1 });
        if (numberp(op) && (op == 0)) {
            let nm = nth(1, ins);
            if (!stringp(nm)) {
                xa_acr_err("acr-manifest: non-string label in IR")
            } else if (!((xa_sb_get(nm, lbls)).is_none())) {
                xa_acr_err(concat("acr-manifest: duplicate IR label ", nm))
            } else {
                xa_acr_scan_asm_ir(tail(insts), xa_sb_put(nm, true, lbls), relocs)
            }
        } else if (numberp(op) && (op == 47)) {
            let tgt = nth(1, ins);
            if (!stringp(tgt)) {
                xa_acr_err("acr-manifest: non-string quad-label target in IR")
            } else {
                xa_acr_scan_asm_ir(tail(insts), lbls, cons(tgt, relocs))
            }
        } else {
            xa_acr_scan_asm_ir(tail(insts), lbls, relocs)
        }
    }
}

/// Register and validate (entry ...) aliases for one optional routine against stock and seen sets.
pub fn xa_acr_val_aliases(aliases: Val, arity: Val, stock_rt: Val, stock_data: Val, opt_lbls: Val, seen_syms: Val) -> Val {
    if aliases.is_none() {
        xa_acr_ok(cons(opt_lbls, seen_syms))
    } else {
        let al = head(aliases);
        if (!stringp(al)) {
            xa_acr_err("acr-manifest: non-string entry alias")
        } else if (!((xa_sb_get(al, stock_rt)).is_none())) {
            xa_acr_err(concat("acr-manifest: entry alias collides with stock routine ", al))
        } else if (!((xa_sb_get(al, stock_data)).is_none())) {
            xa_acr_err(concat("acr-manifest: entry alias collides with stock data ", al))
        } else if (!((xa_sb_get(al, seen_syms)).is_none())) {
            xa_acr_err(concat("acr-manifest: duplicate symbol/alias ", al))
        } else {
            xa_acr_val_aliases(tail(aliases), arity, stock_rt, stock_data, xa_sb_put(al, vec![al, None, arity], opt_lbls), xa_sb_put(al, true, seen_syms))
        }
    }
}

/// Validate trusted Alien-S v2 (data ...) and (routine ...) forms against stock symbols and expected-sigs.
pub fn xa_acr_val_rt_forms(forms: Val, exp_sigs: Val, stock_rt: Val, stock_data: Val, data_rev: Val, rforms_rev: Val, opt_sigs: Val, opt_lbls: Val, seen_syms: Val, matched_sigs: Val, rt_ptypes: Val) -> Val {
    if forms.is_none() {
        xa_acr_ok(vec![reverse(data_rev), reverse(rforms_rev), opt_sigs, opt_lbls, seen_syms, matched_sigs, rt_ptypes])
    } else {
        let f = head(forms);
        if (!(pairp(f) && al_truthy(&(xa_air_proper_list_p(f))))) {
            xa_acr_err("acr-manifest: malformed form in rt-forms")
        } else {
            let kw = xa_air_rt_kw_str(head(f));
            if (kw == "data") {
                let dr = xa_air_parse_data(f);
                if al_truthy(&(xa_air_err_p(dr))) {
                    xa_acr_err(concat("acr-manifest: invalid data form: ", tail(dr)))
                } else {
                    let drec = tail(dr);
                    let dnm = nth(0, drec);
                    if (!((xa_sb_get(dnm, stock_rt)).is_none())) {
                        xa_acr_err(concat("acr-manifest: AIR data collides with stock routine ", dnm))
                    } else if (!((xa_sb_get(dnm, stock_data)).is_none())) {
                        xa_acr_err(concat("acr-manifest: AIR data collides with stock data ", dnm))
                    } else if (!((xa_sb_get(dnm, seen_syms)).is_none())) {
                        xa_acr_err(concat("acr-manifest: duplicate AIR data symbol ", dnm))
                    } else {
                        xa_acr_val_rt_forms(tail(forms), exp_sigs, stock_rt, stock_data, cons(drec, data_rev), rforms_rev, opt_sigs, opt_lbls, xa_sb_put(dnm, true, seen_syms), matched_sigs, rt_ptypes)
                    }
                }
            } else if (kw == "routine") {
                let hdr = xa_air_rt_parse_routine_hdr(f);
                let nm = nth(0, hdr);
                let params = nth(1, hdr);
                let rets = nth(2, hdr);
                let attrs = nth(3, hdr);
                let ptypes = xa_acr_param_types(params, None);
                let arity = xa_list_len(ptypes);
                let aliases = xa_acr_collect_entry_aliases(attrs, None);
                let ehit = xa_sb_get(nm, exp_sigs);
                if (!((xa_sb_get(nm, stock_rt)).is_none())) {
                    xa_acr_err(concat("acr-manifest: routine overrides stock symbol ", nm))
                } else if (!((xa_sb_get(nm, stock_data)).is_none())) {
                    xa_acr_err(concat("acr-manifest: routine collides with stock data ", nm))
                } else if (!((xa_sb_get(nm, seen_syms)).is_none())) {
                    xa_acr_err(concat("acr-manifest: duplicate routine ", nm))
                } else if ehit.is_none() {
                    xa_acr_err(concat("acr-manifest: routine not in signature allowlist: ", nm))
                } else if ((!(ptypes == head(tail(ehit)))) || (!(rets == tail(tail(ehit))))) {
                    xa_acr_err(concat("acr-manifest: signature mismatch for routine ", nm))
                } else {
                    let opt_lbls1 = xa_sb_put(nm, vec![nm, None, arity], opt_lbls);
                    let seen1 = xa_sb_put(nm, true, seen_syms);
                    let ar = xa_acr_val_aliases(aliases, arity, stock_rt, stock_data, opt_lbls1, seen1);
                    if (!al_truthy(&(xa_acr_ok_p(ar)))) {
                        ar
                    } else {
                        xa_acr_val_rt_forms(tail(forms), exp_sigs, stock_rt, stock_data, data_rev, cons(f, rforms_rev), xa_sb_put(nm, rets, opt_sigs), head(tail(ar)), tail(tail(ar)), xa_sb_put(nm, true, matched_sigs), xa_sb_put(nm, cons(ptypes, rets), rt_ptypes))
                    }
                }
            } else {
                xa_acr_err(concat("acr-manifest: unsupported form kind in rt-forms: ", kw))
            }
        }
    }
}

/// Ensure every allowlisted entry in expected-sigs corresponded to an actual routine in rt-forms.
pub fn xa_acr_check_all_sigs_matched(ks: Val, matched: Val) -> Val {
    if ks.is_none() {
        xa_acr_ok(true)
    } else if (xa_sb_get(head(ks), matched)).is_none() {
        xa_acr_err(concat("acr-manifest: expected-sigs routine missing from rt-forms: ", head(ks)))
    } else {
        xa_acr_check_all_sigs_matched(tail(ks), matched)
    }
}

/// Ensure no label defined in extra-asm-ir collides with any stock runtime or stock data symbol.
pub fn xa_acr_check_asm_no_stock_coll(ks: Val, stock_rt: Val, stock_data: Val) -> Val {
    if ks.is_none() {
        xa_acr_ok(true)
    } else if ((head(ks) == "_start") || (head(ks) == "xa_bss_base")) {
        xa_acr_err(concat("acr-manifest: reserved ELF label ", head(ks)))
    } else if (!((xa_sb_get(head(ks), stock_rt)).is_none())) {
        xa_acr_err(concat("acr-manifest: extra-asm-ir label collides with stock routine ", head(ks)))
    } else if (!((xa_sb_get(head(ks), stock_data)).is_none())) {
        xa_acr_err(concat("acr-manifest: extra-asm-ir label collides with stock data ", head(ks)))
    } else {
        xa_acr_check_asm_no_stock_coll(tail(ks), stock_rt, stock_data)
    }
}

/// Add every assembler definition to the combined text/data namespace, not only callable roots.
pub fn xa_acr_join_asm_names(ks: Val, seen: Val) -> Val {
    if ks.is_none() {
        xa_acr_ok(seen)
    } else if (!((xa_sb_get(head(ks), seen)).is_none())) {
        xa_acr_err(concat("acr-manifest: duplicate text/data label ", head(ks)))
    } else {
        xa_acr_join_asm_names(tail(ks), xa_sb_put(head(ks), true, seen))
    }
}

/// Validate declared handwritten ASM roots against normalized extra-asm-ir labels and stock symbols.
pub fn xa_acr_val_asm_roots(roots: Val, asm_lbls: Val, stock_rt: Val, stock_data: Val, opt_sigs: Val, opt_lbls: Val, seen_syms: Val) -> Val {
    if roots.is_none() {
        xa_acr_ok(vec![opt_sigs, opt_lbls, seen_syms])
    } else {
        let it = head(roots);
        if (!(pairp(it) &&
            al_truthy(&(xa_air_proper_list_p(it))) &&
            (xa_list_len(it) == 3) &&
            stringp(nth(0, it)) &&
            al_truthy(&(xa_air_proper_list_p(nth(1, it)))) &&
            al_truthy(&(xa_air_proper_list_p(nth(2, it)))))) {
            xa_acr_err("acr-manifest: malformed asm-roots entry")
        } else {
            let nm = nth(0, it);
            let arity = xa_list_len(nth(1, it));
            let rets = nth(2, it);
            if (!((xa_sb_get(nm, stock_rt)).is_none())) {
                xa_acr_err(concat("acr-manifest: asm root collides with stock routine ", nm))
            } else if (!((xa_sb_get(nm, stock_data)).is_none())) {
                xa_acr_err(concat("acr-manifest: asm root collides with stock data ", nm))
            } else if (!((xa_sb_get(nm, seen_syms)).is_none())) {
                xa_acr_err(concat("acr-manifest: duplicate asm root ", nm))
            } else if (xa_sb_get(nm, asm_lbls)).is_none() {
                xa_acr_err(concat("acr-manifest: asm root not defined in extra-asm-ir: ", nm))
            } else {
                xa_acr_val_asm_roots(tail(roots), asm_lbls, stock_rt, stock_data, xa_sb_put(nm, rets, opt_sigs), xa_sb_put(nm, vec![nm, None, arity], opt_lbls), xa_sb_put(nm, true, seen_syms))
            }
        }
    }
}

/// Validate declared static .data labels against extra-data-ir definitions and stock symbols.
pub fn xa_acr_val_data_labels(dlbls: Val, ir_lbls: Val, stock_rt: Val, stock_data: Val, seen_syms: Val, decl_map: Val) -> Val {
    if dlbls.is_none() {
        xa_acr_ok(cons(seen_syms, decl_map))
    } else {
        let nm = head(dlbls);
        if (!stringp(nm)) {
            xa_acr_err("acr-manifest: non-string entry in data-labels")
        } else if ((nm == "_start") || (nm == "xa_bss_base")) {
            xa_acr_err(concat("acr-manifest: reserved ELF label ", nm))
        } else if (!((xa_sb_get(nm, stock_rt)).is_none())) {
            xa_acr_err(concat("acr-manifest: data label collides with stock routine ", nm))
        } else if (!((xa_sb_get(nm, stock_data)).is_none())) {
            xa_acr_err(concat("acr-manifest: data label collides with stock data ", nm))
        } else if (!((xa_sb_get(nm, seen_syms)).is_none())) {
            xa_acr_err(concat("acr-manifest: duplicate data label ", nm))
        } else if (xa_sb_get(nm, ir_lbls)).is_none() {
            xa_acr_err(concat("acr-manifest: declared data label missing from extra-data-ir: ", nm))
        } else {
            xa_acr_val_data_labels(tail(dlbls), ir_lbls, stock_rt, stock_data, xa_sb_put(nm, true, seen_syms), xa_sb_put(nm, true, decl_map))
        }
    }
}

/// Ensure every (label ...) emitted in extra-data-ir is explicitly listed in data-labels.
pub fn xa_acr_check_no_undeclared_data_lbls(ks: Val, decl_map: Val) -> Val {
    if ks.is_none() {
        xa_acr_ok(true)
    } else if (xa_sb_get(head(ks), decl_map)).is_none() {
        xa_acr_err(concat("acr-manifest: undeclared label in extra-data-ir: ", head(ks)))
    } else {
        xa_acr_check_no_undeclared_data_lbls(tail(ks), decl_map)
    }
}

/// Build a membership map of declared relocation targets and verify each resolves to a known optional symbol.
pub fn xa_acr_val_reloc_targets(targets: Val, known_syms: Val, acc: Val) -> Val {
    if targets.is_none() {
        xa_acr_ok(acc)
    } else {
        let tgt = head(targets);
        if (!stringp(tgt)) {
            xa_acr_err("acr-manifest: non-string relocation target")
        } else if (xa_sb_get(tgt, known_syms)).is_none() {
            xa_acr_err(concat("acr-manifest: unresolved relocation target ", tgt))
        } else {
            xa_acr_val_reloc_targets(tail(targets), known_syms, xa_sb_put(tgt, true, acc))
        }
    }
}

/// Ensure every (quad-label ...) found in extra-data-ir is declared in reloc-targets and resolves.
pub fn xa_acr_check_ir_relocs(ir_relocs: Val, decl_relocs: Val, known_syms: Val) -> Val {
    if ir_relocs.is_none() {
        xa_acr_ok(true)
    } else {
        let tgt = head(ir_relocs);
        if (xa_sb_get(tgt, decl_relocs)).is_none() {
            xa_acr_err(concat("acr-manifest: undeclared quad-label relocation in extra-data-ir: ", tgt))
        } else if (xa_sb_get(tgt, known_syms)).is_none() {
            xa_acr_err(concat("acr-manifest: unresolved quad-label target in extra-data-ir: ", tgt))
        } else {
            xa_acr_check_ir_relocs(tail(ir_relocs), decl_relocs, known_syms)
        }
    }
}

/// Validate bridge-map entries ((user-fn rt-target arity) ...) against optional routines only.
pub fn xa_acr_val_bridge_map(bmap: Val, rt_ptypes: Val, seen_users: Val) -> Val {
    if bmap.is_none() {
        xa_acr_ok(seen_users)
    } else {
        let it = head(bmap);
        if (!(pairp(it) &&
            al_truthy(&(xa_air_proper_list_p(it))) &&
            (xa_list_len(it) == 3) &&
            stringp(nth(0, it)) &&
            stringp(nth(1, it)) &&
            numberp(nth(2, it)))) {
            xa_acr_err("acr-manifest: malformed bridge-map entry")
        } else {
            let ufn = nth(0, it);
            let rtgt = nth(1, it);
            let arity = nth(2, it);
            let rhit = xa_sb_get(rtgt, rt_ptypes);
            if (!((xa_sb_get(ufn, seen_users)).is_none())) {
                xa_acr_err(concat("acr-manifest: duplicate bridge user function ", ufn))
            } else if rhit.is_none() {
                xa_acr_err(concat("acr-manifest: bridge target is not an optional routine: ", rtgt))
            } else if (!(xa_list_len(head(tail(rhit))) == arity)) {
                xa_acr_err(concat("acr-manifest: bridge arity mismatch for ", ufn))
            } else if (!al_truthy(&(xa_acr_all_val_types_p(head(tail(rhit)))))) {
                xa_acr_err(concat("acr-manifest: bridge target must take val parameters: ", rtgt))
            } else if (!(tail(tail(rhit)) == vec!["val"])) {
                xa_acr_err(concat("acr-manifest: bridge target must return (val): ", rtgt))
            } else {
                xa_acr_val_bridge_map(tail(bmap), rt_ptypes, xa_sb_put(ufn, it, seen_users))
            }
        }
    }
}

/// Validate against stock labels and data indexed from the compiler's own bundled runtime.
// local
fn xa_acr_validate_manifest_with_stock(man: Val, stock_raw: Val) -> Val {
    if (!(pairp(man) &&
        al_truthy(&(xa_air_proper_list_p(man))) &&
        (xa_list_len(man) == 9) &&
        stringp(xa_acr_man_name(man)))) {
        xa_acr_err("acr-manifest: malformed manifest record")
    } else {
        let esr = xa_acr_index_expected_sigs(xa_acr_man_expected_sigs(man), HashMap::new());
        if (!al_truthy(&(xa_acr_ok_p(esr)))) {
            esr
        } else {
            let exp_sigs = tail(esr);
            let stock_rt = xa_sb_put("_start", true, xa_sb_put("xa_bss_base", true, nth(3, stock_raw)));
            let stock_data = xa_acr_stock_data_names_from(nth(0, stock_raw));
            let rtr = xa_acr_val_rt_forms(xa_acr_man_rt_forms(man), exp_sigs, stock_rt, stock_data, None, None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
            if (!al_truthy(&(xa_acr_ok_p(rtr)))) {
                rtr
            } else {
                let rtv = tail(rtr);
                let opt_data = nth(0, rtv);
                let opt_rforms = nth(1, rtv);
                let opt_sigs0 = nth(2, rtv);
                let opt_lbls0 = nth(3, rtv);
                let seen0 = nth(4, rtv);
                let matched_sigs = nth(5, rtv);
                let rt_ptypes = nth(6, rtv);
                let msr = xa_acr_check_all_sigs_matched(map_keys(exp_sigs), matched_sigs);
                if (!al_truthy(&(xa_acr_ok_p(msr)))) {
                    msr
                } else {
                    let asm_norm = xa_norm_insts(xa_acr_man_extra_asm_ir(man));
                    let asr = xa_acr_scan_asm_ir(asm_norm, HashMap::new(), None);
                    if (!al_truthy(&(xa_acr_ok_p(asr)))) {
                        asr
                    } else {
                        let asm_lbls = head(tail(asr));
                        let asm_names = map_keys(asm_lbls);
                        let acr = xa_acr_check_asm_no_stock_coll(asm_names, stock_rt, stock_data);
                        let asj = xa_acr_join_asm_names(asm_names, seen0);
                        if (!(al_truthy(&(xa_acr_ok_p(acr))) && al_truthy(&(xa_acr_ok_p(asj))) && tail(tail(asr)).is_none())) {
                            if (!al_truthy(&(xa_acr_ok_p(acr)))) {
                                acr
                            } else if (!al_truthy(&(xa_acr_ok_p(asj)))) {
                                asj
                            } else {
                                xa_acr_err("acr-manifest: quad-label outside data")
                            }
                        } else {
                            let arr = xa_acr_val_asm_roots(xa_acr_man_asm_roots(man), asm_lbls, stock_rt, stock_data, opt_sigs0, opt_lbls0, seen0);
                            if (!al_truthy(&(xa_acr_ok_p(arr)))) {
                                arr
                            } else {
                                let arv = tail(arr);
                                let opt_sigs = nth(0, arv);
                                let opt_lbls = nth(1, arv);
                                let seen1 = tail(asj);
                                let data_norm = xa_norm_insts(xa_acr_man_extra_data_ir(man));
                                let dsr = xa_acr_scan_asm_ir(data_norm, HashMap::new(), None);
                                if (!al_truthy(&(xa_acr_ok_p(dsr)))) {
                                    dsr
                                } else {
                                    let ir_dlbls = head(tail(dsr));
                                    let ir_relocs = tail(tail(dsr));
                                    let dlr = xa_acr_val_data_labels(xa_acr_man_data_labels(man), ir_dlbls, stock_rt, stock_data, seen1, HashMap::new());
                                    if (!al_truthy(&(xa_acr_ok_p(dlr)))) {
                                        dlr
                                    } else {
                                        let seen2 = head(tail(dlr));
                                        let decl_dlbls = tail(tail(dlr));
                                        let udr = xa_acr_check_no_undeclared_data_lbls(map_keys(ir_dlbls), decl_dlbls);
                                        if (!al_truthy(&(xa_acr_ok_p(udr)))) {
                                            udr
                                        } else {
                                            let rtr2 = xa_acr_val_reloc_targets(xa_acr_man_reloc_targets(man), seen2, HashMap::new());
                                            if (!al_truthy(&(xa_acr_ok_p(rtr2)))) {
                                                rtr2
                                            } else {
                                                let irr = xa_acr_check_ir_relocs(ir_relocs, tail(rtr2), seen2);
                                                if (!al_truthy(&(xa_acr_ok_p(irr)))) {
                                                    irr
                                                } else {
                                                    let bmr = xa_acr_val_bridge_map(xa_acr_man_bridge_map(man), rt_ptypes, HashMap::new());
                                                    if (!al_truthy(&(xa_acr_ok_p(bmr)))) {
                                                        bmr
                                                    } else {
                                                        xa_acr_ok(vec![opt_data, opt_rforms, opt_sigs, opt_lbls, asm_norm, data_norm, tail(bmr)])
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
    }
}

/// Build a membership set of AIR-L function names present in Stage 1 lfuncs.
pub fn xa_acr_lfunc_name_set(lfuncs: Val, acc: Val) -> Val {
    if lfuncs.is_none() {
        acc
    } else {
        xa_acr_lfunc_name_set(tail(lfuncs), xa_sb_put(xa_air_fn_name(head(lfuncs)), true, acc))
    }
}

/// Verify every manifest bridge exists in Stage 1 fn-lbl-map and lfuncs with exact matching arity,
/// returning forward x86-64 tail-jump trampoline IR ((label flbl) (jmp rt-target) ...).
pub fn xa_acr_build_bridge_ir(bmap: Val, fn_lbl_map: Val, lfunc_set: Val, acc: Val) -> Val {
    if bmap.is_none() {
        xa_acr_ok(reverse(acc))
    } else {
        let it = head(bmap);
        let ufn = nth(0, it);
        let rtgt = nth(1, it);
        let arity = nth(2, it);
        let fhit = xa_sb_get(ufn, fn_lbl_map);
        if fhit.is_none() {
            xa_acr_err(concat("acr-adapter: bridged user function missing from Stage 1 fn-lbl-map: ", ufn))
        } else if (xa_sb_get(ufn, lfunc_set)).is_none() {
            xa_acr_err(concat("acr-adapter: bridged user function missing from Stage 1 lfuncs (check inlining): ", ufn))
        } else if (!(nth(2, tail(fhit)) == arity)) {
            xa_acr_err(concat("acr-adapter: Stage 1 arity mismatch for bridged user function ", ufn))
        } else {
            let flbl = nth(0, tail(fhit));
            xa_acr_build_bridge_ir(tail(bmap), fn_lbl_map, lfunc_set, xa_asm(acc, label(flbl), jmp(rtgt)))
        }
    }
}

/// Remove bridged placeholder functions from Stage 1 lfuncs so their stub bodies are never emitted.
pub fn xa_acr_filter_bridged_lfuncs(lfuncs: Val, bridge_map_by_user: Val, acc: Val) -> Val {
    if lfuncs.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(lfuncs);
        let nm = xa_air_fn_name(fn_);
        xa_acr_filter_bridged_lfuncs(tail(lfuncs), bridge_map_by_user, (if (!((xa_sb_get(nm, bridge_map_by_user)).is_none())) { acc } else { cons(fn_, acc) }))
    }
}

/// Index handwritten ASM root signatures into a map (name -> root-entry) for O(1) call-site lookup.
pub fn xa_acr_index_asm_roots(roots: Val, acc: Val) -> Val {
    if roots.is_none() {
        acc
    } else {
        xa_acr_index_asm_roots(tail(roots), xa_sb_put(head(head(roots)), head(roots), acc))
    }
}

/// Check explicit native ABI argument types, including the exact count.
// local
fn xa_acr_asm_args_match(args: Val, types: Val, table: Val) -> Val {
    if args.is_none() {
        types.is_none()
    } else if types.is_none() {
        None
    } else if (xa_air_v_op_type(head(args), table) == head(types)) {
        xa_acr_asm_args_match(tail(args), tail(types), table)
    } else {
        None
    }
}

/// AIR's built-in verifier does not enforce handwritten call.rt signatures.
// local
fn xa_acr_asm_signature_ok(args: Val, rets: Val, table: Val, roots_m: Val) -> Val {
    let root = xa_sb_get_val(xa_air_v_callee_name(args), roots_m);
    if root.is_none() {
        true
    } else {
        if (nth(2, root) == rets) {
            xa_acr_asm_args_match(tail(args), nth(1, root), table)
        } else {
            None
        }
    }
}

/// Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
// local
fn xa_acr_check_asm_insts(is: Val, i: Val, n: Val, table: Val, roots_m: Val, pfx: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = xa_air_v_inst_at(is, i);
        let op = xa_air_inst_op(ins);
        if (al_truthy(&(xa_air_v_any_call_op_p(op))) &&
            (!(al_truthy(&(xa_acr_asm_signature_ok(xa_air_inst_args(ins), xa_acr_param_types(xa_air_inst_dsts(ins), None), table, roots_m)))))) {
            panic!("{}", concat(pfx, concat(": ASM call signature mismatch: ", xa_air_v_callee_name(xa_air_inst_args(ins)))));
        } else {
            xa_acr_check_asm_insts(is, al_wrap((i + 1)), n, table, roots_m, pfx)
        }
    }
}

/// Tail calls use the enclosing ABI return type instead of lowered destinations.
// local
fn xa_acr_check_asm_blocks(bs: Val, i: Val, n: Val, table: Val, rets: Val, roots_m: Val, pfx: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let b = xa_air_v_blk_at(bs, i);
        let is = xa_air_blk_insts(b);
        let term = xa_air_blk_term(b);
        let op = xa_air_term_op(term);
        xa_acr_check_asm_insts(is, 0, xa_air_v_ninsts(is), table, roots_m, pfx);
        if (((op == "tailcall.rt") || (op == "tailcall") || (op == "tailcall.u")) &&
            (!(al_truthy(&(xa_acr_asm_signature_ok(xa_air_term_args(term), rets, table, roots_m)))))) {
            panic!("{}", concat(pfx, concat(": ASM tailcall signature mismatch: ", xa_air_v_callee_name(xa_air_term_args(term)))));
        } else {
            xa_acr_check_asm_blocks(bs, al_wrap((i + 1)), n, table, rets, roots_m, pfx)
        }
    }
}

/// Walk every lowered optional routine against the indexed handwritten ASM root map with error prefix pfx.
pub fn xa_acr_check_asm_calls_m(fs: Val, roots_m: Val, pfx: Val) -> Val {
    if fs.is_none() {
        true
    } else {
        let f = head(fs);
        let bs = xa_air_fn_blocks(f);
        xa_acr_check_asm_blocks(bs, 0, xa_air_v_nblks(bs), xa_air_fn_valtbl(f), xa_air_fn_rets(f), roots_m, pfx);
        xa_acr_check_asm_calls_m(tail(fs), roots_m, pfx)
    }
}

/// Check all handwritten call boundaries before emitting native code.
pub fn xa_acr_check_asm_calls(fs: Val, roots: Val) -> Val {
    xa_acr_check_asm_calls_m(fs, xa_acr_index_asm_roots(roots, HashMap::new()), "acr-adapter")
}

/// Match one normalized 6-instruction xa-rt-data-bclo record at the head of xs; returns (list clbl flbl tail) or nil.
// local
fn xa_acr_data_bclo_at_p(xs: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none() || tail(tail(xs)).is_none()) {
        None
    } else {
        let i0 = head(xs);
        let xs1 = tail(xs);
        let i1 = head(xs1);
        let xs2 = tail(xs1);
        let i2 = head(xs2);
        let xs3 = tail(xs2);
        if (pairp(i0) &&
            (head(i0) == 0) &&
            stringp(nth(1, i0)) &&
            pairp(i1) &&
            (head(i1) == 46) &&
            (nth(1, i1) == 10272) &&
            pairp(i2) &&
            (head(i2) == 47) &&
            stringp(nth(1, i2)) &&
            pairp(xs3) &&
            pairp(tail(xs3)) &&
            pairp(tail(tail(xs3)))) {
            let i3 = head(xs3);
            let xs4 = tail(xs3);
            let i4 = head(xs4);
            let xs5 = tail(xs4);
            let i5 = head(xs5);
            if (pairp(i3) &&
                (head(i3) == 46) &&
                pairp(i4) &&
                (head(i4) == 46) &&
                (nth(1, i4) == 0) &&
                pairp(i5) &&
                (head(i5) == 46) &&
                (nth(1, i5) == 7)) {
                vec![nth(1, i0), nth(1, i2), tail(xs5)]
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Scan normalized static .data IR into (cons bclo-target-map non-bclo-relocs) for optional runtime shaking.
// local
fn xa_acr_scan_data_bclos(xs: Val, bclo_m: Val, extra_relocs: Val) -> Val {
    if xs.is_none() {
        cons(bclo_m, extra_relocs)
    } else {
        let hit = xa_acr_data_bclo_at_p(xs);
        if (!hit.is_none()) {
            xa_acr_scan_data_bclos(nth(2, hit), xa_sb_put(nth(0, hit), nth(1, hit), bclo_m), extra_relocs)
        } else {
            let ins = head(xs);
            xa_acr_scan_data_bclos(tail(xs), bclo_m, if (pairp(ins) && (head(ins) == 47) && stringp(nth(1, ins))) {
                cons(nth(1, ins), extra_relocs)
            } else {
                extra_relocs
            })
        }
    }
}

/// Keep all non-bclo static .data items and only bclo records whose target routine survived tree-shaking.
// local
fn xa_acr_shake_data_norm(xs: Val, visited: Val, alias_m0: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let hit = xa_acr_data_bclo_at_p(xs);
        if (!hit.is_none()) {
            let flbl = nth(1, hit);
            let canon = xa_sb_get_val(flbl, alias_m0);
            let keep = (if canon.is_none() { true } else { xa_sb_has_p(canon, visited) });
            if al_truthy(&(keep)) {
                let xs1 = tail(xs);
                let xs2 = tail(xs1);
                let xs3 = tail(xs2);
                let xs4 = tail(xs3);
                let xs5 = tail(xs4);
                xa_acr_shake_data_norm(nth(2, hit), visited, alias_m0, cons(
                    head(xs5),
                    cons(head(xs4), cons(head(xs3), cons(head(xs2), cons(head(xs1), cons(head(xs), acc)))))
                ))
            } else {
                xa_acr_shake_data_norm(nth(2, hit), visited, alias_m0, acc)
            }
        } else {
            xa_acr_shake_data_norm(tail(xs), visited, alias_m0, cons(head(xs), acc))
        }
    }
}

/// Map each bclo label clbl in bclo-m to the canonical optional routine name of its target flbl.
// local
fn xa_acr_add_bclo_aliases(ks: Val, bclo_m: Val, alias_m0: Val, alias_m: Val) -> Val {
    if ks.is_none() {
        alias_m
    } else {
        let clbl = head(ks);
        let flbl = xa_sb_get_val(clbl, bclo_m);
        let canon = (if stringp(flbl) { xa_sb_get_val(flbl, alias_m0) } else { None });
        xa_acr_add_bclo_aliases(tail(ks), bclo_m, alias_m0, (if canon.is_none() { alias_m } else { xa_sb_put(clbl, canon, alias_m) }))
    }
}

/// Map every fn-lbl-map key (e.g. __acr_b_*) whose target routine is in alias-m0 to that canonical routine name.
// local
fn xa_acr_add_fnlbl_aliases(ks: Val, fn_lbl_map: Val, alias_m0: Val, alias_m: Val) -> Val {
    if ks.is_none() {
        alias_m
    } else {
        let k = head(ks);
        let ent = xa_sb_get_val(k, fn_lbl_map);
        let rtgt = (if pairp(ent) { nth(0, ent) } else { None });
        let canon = (if stringp(rtgt) { xa_sb_get_val(rtgt, alias_m0) } else { None });
        xa_acr_add_fnlbl_aliases(tail(ks), fn_lbl_map, alias_m0, (if canon.is_none() { alias_m } else { xa_sb_put(k, canon, alias_m) }))
    }
}

/// Collect all string label references from normalized x86-64 handwritten ASM IR (jcc, jmp, call, rip-rel, quad-label).
pub fn xa_acr_scan_x64_asm_refs(insts: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let op = (if pairp(ins) { head(ins) } else { -1 });
        if ((op == 5) || (op == 15) || (op == 16)) {
            let t2 = nth(2, ins);
            xa_acr_scan_x64_asm_refs(tail(insts), (if stringp(t2) { cons(t2, acc) } else { acc }))
        } else if ((op == 7) || (op == 9) || (op == 17) || (op == 47)) {
            let t1 = nth(1, ins);
            xa_acr_scan_x64_asm_refs(tail(insts), (if stringp(t1) { cons(t1, acc) } else { acc }))
        } else {
            xa_acr_scan_x64_asm_refs(tail(insts), acc)
        }
    }
}

/// Collect all string label references from AArch64 handwritten ASM IR (branches, calls, adr, reloc words).
pub fn xa_acr_scan_a64_asm_refs(insts: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let op = (if pairp(ins) { head(ins) } else { None });
        if (al_eq(op, sym("b")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("bl")) ||
            al_eq(op, sym("u64-lbl")) ||
            al_eq(op, sym("addr"))) {
            let t1 = nth(1, ins);
            xa_acr_scan_a64_asm_refs(tail(insts), (if stringp(t1) { cons(t1, acc) } else { acc }))
        } else if (al_eq(op, sym("bcond")) ||
            al_eq(op, sym("bcond-far")) ||
            al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("adr-lbl")) ||
            al_eq(op, sym("adr-lbl-add")) ||
            al_eq(op, sym("adr-ldr-x"))) {
            let t2 = nth(2, ins);
            xa_acr_scan_a64_asm_refs(tail(insts), (if stringp(t2) { cons(t2, acc) } else { acc }))
        } else if (al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far")) ||
            al_eq(op, sym("adr-str-x"))) {
            let t3 = nth(3, ins);
            xa_acr_scan_a64_asm_refs(tail(insts), (if stringp(t3) { cons(t3, acc) } else { acc }))
        } else {
            xa_acr_scan_a64_asm_refs(tail(insts), acc)
        }
    }
}

/// Preserve the original ISA/PAL impl chain, adding only the disabled ACR feature arms.
/// stash-mode: 'open (object/--lib), 'none (closed binary with no recv-match), or 'tracked (closed binary with recv-match).
// local
fn xa_acr_feature_target(target: Val, node_p: Val, reactor_p: Val, stash_mode: Val) -> Val {
    if (al_truthy(&(node_p)) && al_truthy(&(reactor_p)) && al_eq(stash_mode, sym("tracked"))) {
        target
    } else {
        let td = (if stringp(target) { xa_tgt_lookup(target) } else { target });
        let chain = xa_air_rt_target_chain(target);
        let r0 = (if al_eq(stash_mode, sym("none")) { cons("acr-no-recv-stash", chain) } else { (if al_eq(stash_mode, sym("open")) { cons("acr-open-stash", chain) } else { chain }) });
        let r = (if al_truthy(&(reactor_p)) { r0 } else { cons("acr-no-reactor", r0) });
        vec![
            nth(0, td),
            nth(1, td),
            nth(2, td),
            nth(3, td),
            nth(4, td),
            nth(5, td),
            nth(6, td),
            (if al_truthy(&(node_p)) { r } else { cons("acr-no-node", r) })
        ]
    }
}

/// Detect any visited routine from the reactor manifest, including UDP, Unix, signals and probe hooks.
// local
fn xa_acr_reached_reactor_p(sigs: Val, visited: Val) -> Val {
    if pairp(sigs) {
        al_or(xa_sb_has_p(head(head(sigs)), visited), || xa_acr_reached_reactor_p(tail(sigs), visited))
    } else {
        None
    }
}

/// Stock node builtin labels may also be roots (e.g. address-taken aliases).
// local
fn xa_acr_stock_node_ref_p(refs: Val) -> Val {
    if pairp(refs) {
        if (head(refs) == "rt_b_node_listen") {
            true
        } else {
            if (head(refs) == "rt_b_node_connect") {
                true
            } else {
                if (head(refs) == "rt_clo_node_listen") {
                    true
                } else {
                    (if (head(refs) == "rt_clo_node_connect") { true } else { xa_acr_stock_node_ref_p(tail(refs)) })
                }
            }
        }
    } else {
        None
    }
}

/// Return true iff refs contains string name nm.
pub fn xa_acr_refs_has_p(nm: Val, refs: Val) -> Val {
    if pairp(refs) {
        (if (head(refs) == nm) { true } else { xa_acr_refs_has_p(nm, tail(refs)) })
    } else {
        None
    }
}

/// Remove stock rt_b_recv_stash_{put,take} from refs when a closed ACR executable links its own TC+122968 wrappers.
pub fn xa_acr_drop_stash_refs(refs: Val, acc: Val) -> Val {
    if refs.is_none() {
        reverse(acc)
    } else {
        let x = head(refs);
        xa_acr_drop_stash_refs(tail(refs), if ((x == "rt_b_recv_stash_put") || (x == "rt_b_recv_stash_take")) {
            acc
        } else {
            cons(x, acc)
        })
    }
}

/// Add rt_acr_recv_stash_{put,take} to optional roots whenever user code references stock rt_b_recv_stash_{put,take}.
pub fn xa_acr_add_stash_opt_refs(u_refs: Val, opt_refs: Val) -> Val {
    let r1 = if al_truthy(&(xa_acr_refs_has_p("rt_b_recv_stash_put", u_refs))) {
        cons("rt_acr_recv_stash_put", opt_refs)
    } else {
        opt_refs
    };
    if al_truthy(&(xa_acr_refs_has_p("rt_b_recv_stash_take", u_refs))) {
        cons("rt_acr_recv_stash_take", r1)
    } else {
        r1
    }
}

/// Recognize any node routine or remote registration endpoint, even without a node builtin root.
// local
fn xa_acr_reached_node_p(names: Val) -> Val {
    if pairp(names) {
        al_or(
            xa_acr_p_starts_with_p(head(names), "rt_acr_node_"),
            || if (head(names) == "rt_acr_rmon_add") {
                true
            } else {
                if (head(names) == "rt_acr_rwatch_attach") {
                    true
                } else {
                    xa_acr_reached_node_p(tail(names))
                }
            }
        )
    } else {
        None
    }
}

/// Probe the closed call graph without passive scheduler/actor hooks. Re-enable features reached by any
/// independent root, then rescan for their newly exposed dependencies. Each feature can only be added.
// local
fn xa_acr_feature_reach(roots: Val, aliases: Val, bodies: Val, target: Val, node_p: Val, reactor_p: Val, stash_mode: Val) -> Val {
    let td = xa_acr_feature_target(target, node_p, reactor_p, stash_mode);
    let seen = xa_air_rt_raw_worklist(roots, HashMap::new(), aliases, bodies, td, HashMap::new());
    let node1 = (if al_truthy(&(node_p)) { node_p } else { xa_acr_reached_node_p(map_keys(seen)) });
    let reactor1 = if al_truthy(&(reactor_p)) {
        reactor_p
    } else {
        if al_truthy(&(node1)) {
            node1
        } else {
            xa_acr_reached_reactor_p(xa_acr_reactor_expected_sigs(), seen)
        }
    };
    if ((node1 == node_p) && (reactor1 == reactor_p)) {
        cons(seen, td)
    } else {
        xa_acr_feature_reach(roots, aliases, bodies, target, node1, reactor1, stash_mode)
    }
}

/// Index reactor syscall stubs as graph leaves, so unused assembly does not escape AIR pruning.
// local
fn xa_acr_reactor_asm_leaves(roots: Val, m: Val) -> Val {
    if roots.is_none() {
        m
    } else {
        let nm = head(head(roots));
        xa_acr_reactor_asm_leaves(tail(roots), xa_sb_put(nm, nm, m))
    }
}

/// Add the optional reactor syscall labels to the assembly leaf map.
// local
fn xa_acr_optional_asm_leaves(m: Val) -> Val {
    xa_acr_reactor_asm_leaves(xa_acr_reactor_asm_roots(true), m)
}

/// Omit unreferenced syscall stub bodies. The x86-64 sigreturn failure label is local to its stub.
// local
fn xa_acr_prune_asm_leaves(ir: Val, lbl_op: Val, leaves: Val, visited: Val, keep: Val, acc: Val) -> Val {
    if ir.is_none() {
        reverse(acc)
    } else {
        let ins = head(ir);
        let label = (if (head(ins) == lbl_op) { nth(1, ins) } else { None });
        let keep1 = (if (label.is_none() || (label == "rt_acr_signal_return_failed")) { keep } else { (if al_truthy(&(xa_sb_has_p(label, leaves))) { xa_sb_has_p(label, visited) } else { true }) });
        xa_acr_prune_asm_leaves(tail(ir), lbl_op, leaves, visited, keep1, (if al_truthy(&(keep1)) { cons(ins, acc) } else { acc }))
    }
}

/// Closed ELF images retain only reachable optional syscall stubs.
pub fn xa_acr_shake_asm(ir: Val, lbl_op: Val, shaken: Val) -> Val {
    xa_acr_prune_asm_leaves(ir, lbl_op, xa_acr_optional_asm_leaves(HashMap::new()), nth(2, shaken), true, None)
}

/// Pre-shake optional ACR routines and builtin closure records from lowered AIR, ASM and relocations.
/// Return (kept-rforms kept-data-norm visited optional-target); stock lowering keeps its original target.
pub fn xa_acr_shake_opt_bundle(opt_rforms: Val, data_norm: Val, asm_refs: Val, user_refs: Val, fn_lbl_map: Val, target: Val) -> Val {
    let ds = xa_acr_scan_data_bclos(data_norm, HashMap::new(), None);
    let bclo_m = head(ds);
    let extra_relocs = tail(ds);
    let maps = xa_air_rt_raw_build_maps_and_lbls(
        opt_rforms,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None,
        HashMap::new()
    );
    let body_m = nth(0, maps);
    let alias_m0 = nth(1, maps);
    let alias_m1 = xa_acr_add_bclo_aliases(map_keys(bclo_m), bclo_m, alias_m0, alias_m0);
    let alias_m = xa_acr_optional_asm_leaves(xa_acr_add_fnlbl_aliases(map_keys(fn_lbl_map), fn_lbl_map, alias_m0, alias_m1));
    let wl0 = xa_rev_prepend(asm_refs, xa_rev_prepend(extra_relocs, user_refs));
    let node_p = (if pairp(target) { true } else { xa_acr_stock_node_ref_p(wl0) });
    let stash_mode = (if pairp(target) { sym("open") } else { (if (al_truthy(&(xa_acr_refs_has_p("rt_b_recv_stash_put", wl0))) ||
        al_truthy(&(xa_acr_refs_has_p("rt_b_recv_stash_take", wl0)))) { sym("tracked") } else { sym("none") }) });
    let reach = xa_acr_feature_reach(wl0, alias_m, body_m, target, node_p, node_p, stash_mode);
    let visited = head(reach);
    let kept_rforms = xa_air_rt_raw_filter_forms(opt_rforms, visited, None);
    let kept_data = xa_acr_shake_data_norm(data_norm, visited, alias_m0, None);
    vec![kept_rforms, kept_data, visited, tail(reach)]
}

/// Compile user-forms with a validated optional manifest via sequential M4b Stage 1, untouched stock Stage 2,
/// live-lowered optional routines (zero x64 template lookup), Stage 3 user emission, and extended .data ELF finish.
// local
// !caps: (!jit !io !try)
fn xa_acr_compile_bundle(user_forms: Val, man: Val) -> Val {
    let vr = xa_acr_validate_manifest(man);
    if (!al_truthy(&(xa_acr_ok_p(vr)))) {
        panic!("{}", tail(vr));
    } else {
        let vv = tail(vr);
        let opt_data = nth(0, vv);
        let opt_rforms = nth(1, vv);
        let opt_sigs = nth(2, vv);
        let opt_lbls = nth(3, vv);
        let asm_norm = nth(4, vv);
        let data_norm = nth(5, vv);
        let bridge_by_user = nth(6, vv);
        let s1 = xa_air_m4b_stage1_user(user_forms, "all", true, true, None);
        let top_fn = nth(0, s1);
        let fn_lbl_map = nth(1, s1);
        let cmod0b = nth(2, s1);
        let data_map = nth(3, s1);
        let lmod = nth(4, s1);
        let uses_jit_p = nth(5, s1);
        let bclo_refs0 = nth(6, s1);
        if al_truthy(&(uses_jit_p)) {
            panic!("{}", "acr-adapter: P0 prototype rejects JIT-host compilation");
        } else {
            let lfuncs0 = xa_air_mod_funcs(lmod);
            let lf_set = xa_acr_lfunc_name_set(lfuncs0, HashMap::new());
            let br = xa_acr_build_bridge_ir(xa_acr_man_bridge_map(man), fn_lbl_map, lf_set, None);
            if (!al_truthy(&(xa_acr_ok_p(br)))) {
                panic!("{}", tail(br));
            } else {
                let bridge_ir = tail(br);
                let user_lfuncs = xa_acr_filter_bridged_lfuncs(lfuncs0, bridge_by_user, None);
                let lmod_stock = xa_air_mk_mod(xa_air_mod_name(lmod), xa_air_mod_data(lmod), user_lfuncs, xa_air_mod_attrs(lmod));
                let s2 = xa_air_m4b_stage2_rt_opts(lmod_stock, cmod0b, None, bclo_refs0, None);
                let cmod0d = nth(0, s2);
                let sst2 = nth(1, s2);
                let bclo_refs = nth(2, s2);
                let merged_sigs = xa_acr_merge_map(opt_sigs, xa_air_rt_default_sigs());
                let merged_lbls = xa_acr_merge_map(opt_lbls, xa_air_rt_full_fn_lbl_map());
                let opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs);
                let opt_fns = xa_air_l_fix_effects_opts(opt_fns0, true);
                let asm_ok = xa_acr_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man));
                let opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, vec!["privileged"]);
                let ver = xa_air_verify_mod_opts(opt_lmod, true);
                if (nth(0, ver)).is_none() {
                    panic!("{}", concat("acr-adapter: optional AIR verification failed: ", xa_be_x64_join_errs(nth(1, ver))));
                } else {
                    let opt_dm = xa_be_x64_build_data_map_loop(opt_data, HashMap::new());
                    let opr = xa_air_compile_fns_loop(opt_fns, merged_lbls, opt_dm, cmod0d, None, sst2);
                    let cmod_opt = head(opr);
                    let sst_opt0 = tail(opr);
                    let sst_opt1 = (if asm_norm.is_none() { sst_opt0 } else { xa_stream_add_ir(asm_norm, 4194304, sst_opt0) });
                    let sst_opt = (if bridge_ir.is_none() { sst_opt1 } else { xa_stream_add_ir(bridge_ir, 4194304, sst_opt1) });
                    let ipr = xa_air_m4b_stage3_compile(user_lfuncs, fn_lbl_map, data_map, cmod_opt, top_fn, sst_opt);
                    let modf = head(ipr);
                    let sstf = tail(ipr);
                    let bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf));
                    let rtdata0 = xa_air_m4b_rt_data_opts(bclo_refs_f, None);
                    let rtdata = if data_norm.is_none() {
                        rtdata0
                    } else {
                        xa_append_fast(rtdata0, cons(vec![xa_op_id("align8")], data_norm))
                    };
                    let udata = xa_build_user_data(modf);
                    xa_stream_finish_elf_opts(sstf, rtdata, udata, 0, None)
                }
            }
        }
    }
}

/// Handwritten x86-64 leaf stub rt_acr_probe_stub(a: i64 in rdi, b: i64 in rsi) -> (a * 3) + b + 7.
pub fn xa_acr_p0_stub_ir() -> Val {
    reverse(
        xa_asm(
            None,
            label("rt_acr_probe_stub"),
            mov_rr(0, 7),
            add_rr(0, 7),
            add_rr(0, 7),
            add_rr(0, 6),
            add_ri(0, 7),
            ret()
        )
    )
}

/// Private P0 static .data IR with scalar word, mutable state, data-to-data relocs, and data-to-code reloc.
pub fn xa_acr_p0_data_ir() -> Val {
    reverse(
        xa_asm(
            None,
            align8(),
            label("acr_probe_magic"),
            quad_data(322420463),
            label("acr_probe_state"),
            quad_data(100),
            label("acr_probe_table"),
            quad_label("acr_probe_magic"),
            quad_label("acr_probe_state"),
            quad_label("rt_acr_probe_stub")
        )
    )
}

/// Trusted bundled Alien-S v2 P0 fixture forms proving live lowering, AIR data, static relocs, and ASM dispatch.
pub fn xa_acr_p0_rt_forms() -> Val {
    vec![
        vec![sym("data"), "acr_d_probe_bytes", "raw", vec![66, 69, 65, 77, 48]],
        vec![
            sym("routine"),
            "rt_acr_probe_helper",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tbl"), sym("i64"), vec![sym("sym-addr"), "acr_probe_table"]],
                    vec![
                        sym("magic_p"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tbl")], 0]
                    ],
                    vec![
                        sym("state_p"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tbl")], 8]
                    ],
                    vec![
                        sym("stub_p"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tbl")], 16]
                    ],
                    vec![sym("stub_sym"), sym("i64"), vec![sym("sym-addr"), "rt_acr_probe_stub"]],
                    vec![
                        sym("magic"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("magic_p")], 0]
                    ],
                    vec![
                        sym("old_s"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("state_p")], 0]
                    ],
                    vec![sym("bp"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "acr_d_probe_bytes"]]],
                    vec![
                        sym("b0"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("bp")], 0]]
                    ],
                    vec![
                        sym("b4"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("bp")], 4]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), sym("magic"), 322420463],
                        vec![sym("!="), sym("stub_p"), sym("stub_sym")],
                        vec![sym("!="), sym("b0"), 66],
                        vec![sym("!="), sym("b4"), 48]
                    ],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("state_p")],
                    0,
                    vec![sym("+"), sym("old_s"), sym("x")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("stub_res"), sym("i64"), vec![sym("call"), "rt_acr_probe_stub", sym("x"), sym("old_s")]]],
                    vec![sym("ret"), vec![sym("+"), vec![sym("+"), sym("stub_res"), sym("old_s")], sym("x")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_probe_entry",
            vec![vec![sym("arg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), vec![sym("entry"), "rt_acr_probe_alias"]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("raw_x"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("arg")], 3]],
                    vec![sym("res"), sym("i64"), vec![sym("call"), "rt_acr_probe_helper", sym("raw_x")]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("res"), 3]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_probe_read_state",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sp"), sym("i64"), vec![sym("sym-addr"), "acr_probe_state"]],
                    vec![sym("v"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("v"), 3]]]
            ]
        ]
    ]
}

/// Exact-signature allowlist matching xa-acr-p0-rt-forms.
pub fn xa_acr_p0_expected_sigs() -> Val {
    vec![
        vec!["rt_acr_probe_helper", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_probe_entry", vec!["val"], vec!["val"]],
        vec!["rt_acr_probe_read_state", None, vec!["val"]]
    ]
}

/// Construct the checked P0 synthetic fixture manifest.
pub fn xa_acr_p0_manifest() -> Val {
    xa_acr_mk_manifest("xa_acr_p0_probe", xa_acr_p0_rt_forms(), xa_acr_p0_expected_sigs(), vec![
        vec!["acr-probe-step", "rt_acr_probe_entry", 1],
        vec!["acr-probe-state", "rt_acr_probe_read_state", 0]
    ], xa_acr_p0_stub_ir(), vec![vec!["rt_acr_probe_stub", vec!["i64", "i64"], vec!["i64"]]], xa_acr_p0_data_ir(), vec!["acr_probe_magic", "acr_probe_state", "acr_probe_table"], vec!["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"])
}

/// Synthetic bundled user program calling the bridged native probe routines and asserting exact results.
pub fn xa_acr_p0_user_forms() -> Val {
    vec![
        vec![
            sym("def"),
            sym("acr-probe-step"),
            vec![sym("x")],
            vec![
                sym("if"),
                vec![sym("fx="), sym("x"), -999999999],
                vec![sym("acr-probe-step"), sym("x")],
                vec![sym("error"), "acr-bridge-unlinked"]
            ]
        ],
        vec![
            sym("def"),
            sym("acr-probe-state"),
            None,
            vec![
                sym("if"),
                vec![sym("fx="), 1, 2],
                vec![sym("acr-probe-state")],
                vec![sym("error"), "acr-bridge-unlinked"]
            ]
        ],
        vec![
            sym("def"),
            sym("xa-cli-main"),
            None,
            vec![sym("!io")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("s0"), vec![sym("acr-probe-state")]],
                    vec![sym("r1"), vec![sym("acr-probe-step"), 5]],
                    vec![sym("s1"), vec![sym("acr-probe-state")]],
                    vec![sym("r2"), vec![sym("acr-probe-step"), 10]],
                    vec![sym("s2"), vec![sym("acr-probe-state")]],
                    vec![sym("clo"), sym("acr-probe-step")],
                    vec![sym("r3"), vec![sym("funcall"), sym("clo"), 3]],
                    vec![sym("s3"), vec![sym("acr-probe-state")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("fx="), sym("s0"), 100],
                        vec![sym("fx="), sym("r1"), 227],
                        vec![sym("fx="), sym("s1"), 105],
                        vec![sym("fx="), sym("r2"), 257],
                        vec![sym("fx="), sym("s2"), 115],
                        vec![sym("fx="), sym("r3"), 249],
                        vec![sym("fx="), sym("s3"), 118]
                    ],
                    vec![
                        sym("print"),
                        vec![
                            sym("cat"),
                            "acr-p0-probe ok s0=",
                            vec![sym("str"), sym("s0")],
                            " r1=",
                            vec![sym("str"), sym("r1")],
                            " s1=",
                            vec![sym("str"), sym("s1")],
                            " r2=",
                            vec![sym("str"), sym("r2")],
                            " s2=",
                            vec![sym("str"), sym("s2")],
                            " r3=",
                            vec![sym("str"), sym("r3")],
                            " s3=",
                            vec![sym("str"), sym("s3")]
                        ]
                    ],
                    vec![
                        sym("error"),
                        vec![
                            sym("cat"),
                            "acr-p0-probe mismatch s0=",
                            vec![sym("str"), sym("s0")],
                            " r1=",
                            vec![sym("str"), sym("r1")],
                            " s1=",
                            vec![sym("str"), sym("s1")],
                            " r2=",
                            vec![sym("str"), sym("r2")],
                            " s2=",
                            vec![sym("str"), sym("s2")],
                            " r3=",
                            vec![sym("str"), sym("r3")],
                            " s3=",
                            vec![sym("str"), sym("s3")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Private P0 test entry (reachable only via the optional aggregate compiler):
/// builds and returns the packed ELF64 probe for `--call xa-acr-build-probe --out-elf X`.
// !caps: (!jit !io !try)
pub fn xa_acr_build_probe() -> Val {
    xa_acr_compile_bundle(xa_acr_p0_user_forms(), xa_acr_p0_manifest())
}

/// Assert that a negative manifest validation case fails closed with a message containing expected substring.
pub fn xa_acr_expect_reject(label: Val, man: Val) -> Val {
    let r = xa_acr_validate_manifest(man);
    if al_truthy(&(xa_acr_ok_p(r))) {
        panic!("{}", concat("acr-manifest-selftest FAILED (unexpectedly accepted): ", label));
    } else {
        true
    }
}

/// Run negative manifest validation tests verifying fail-closed rejection of stock overrides,
/// duplicates, signature mismatches, undeclared labels, unresolved relocations, and bad bridges.
pub fn xa_acr_selftest_manifest() -> Val {
    let base_rt = xa_acr_p0_rt_forms();
    let base_sigs = xa_acr_p0_expected_sigs();
    let base_bm = vec![
        vec!["acr-probe-step", "rt_acr_probe_entry", 1],
        vec!["acr-probe-state", "rt_acr_probe_read_state", 0]
    ];
    let base_asm = xa_acr_p0_stub_ir();
    let base_aroots = xa_acr_man_asm_roots(xa_acr_p0_manifest());
    let base_data = xa_acr_p0_data_ir();
    let base_dlbls = vec!["acr_probe_magic", "acr_probe_state", "acr_probe_table"];
    let base_relocs = vec!["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"];
    let m1 = xa_acr_mk_manifest("m1", cons(
        vec![
            sym("routine"),
            "rt_alloc",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), sym("x")]
        ],
        base_rt
    ), cons(vec!["rt_alloc", vec!["i64"], vec!["i64"]], base_sigs), base_bm, base_asm, base_aroots, base_data, base_dlbls, base_relocs);
    let m2 = xa_acr_mk_manifest("m2", cons(
        vec![
            sym("routine"),
            "rt_acr_probe_read_state",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), vec![None]]
        ],
        base_rt
    ), base_sigs, base_bm, base_asm, base_aroots, base_data, base_dlbls, base_relocs);
    let m3 = xa_acr_mk_manifest("m3", base_rt, vec![
        vec!["rt_acr_probe_helper", vec!["val"], vec!["i64"]],
        vec!["rt_acr_probe_entry", vec!["val"], vec!["val"]],
        vec!["rt_acr_probe_read_state", None, vec!["val"]]
    ], base_bm, base_asm, base_aroots, base_data, base_dlbls, base_relocs);
    let m4 = xa_acr_mk_manifest("m4", base_rt, base_sigs, base_bm, base_asm, base_aroots, reverse(xa_asm(None, label("rt_val_t"), quad_data(0))), vec!["rt_val_t"], None);
    let m5 = xa_acr_mk_manifest("m5", base_rt, base_sigs, base_bm, base_asm, base_aroots, base_data, vec!["acr_probe_magic", "acr_probe_state"], base_relocs);
    let m6 = xa_acr_mk_manifest("m6", base_rt, base_sigs, base_bm, base_asm, base_aroots, reverse(xa_asm(None, label("acr_bad_tbl"), quad_label("acr_nonexistent_sym"))), vec!["acr_bad_tbl"], vec!["acr_nonexistent_sym"]);
    let m7 = xa_acr_mk_manifest("m7", base_rt, base_sigs, base_bm, None, base_aroots, base_data, base_dlbls, base_relocs);
    let m8 = xa_acr_mk_manifest("m8", base_rt, base_sigs, vec![vec!["acr-probe-step", "rt_b_null", 1]], base_asm, base_aroots, base_data, base_dlbls, base_relocs);
    let m9 = xa_acr_mk_manifest("m9", base_rt, base_sigs, base_bm, cons(vec![0, "_start"], base_asm), base_aroots, base_data, base_dlbls, base_relocs);
    let m10 = xa_acr_mk_manifest("m10", base_rt, base_sigs, base_bm, cons(vec![0, "acr_probe_state"], base_asm), base_aroots, base_data, base_dlbls, base_relocs);
    xa_acr_expect_reject("stock-routine-override", m1);
    xa_acr_expect_reject("duplicate-routine", m2);
    xa_acr_expect_reject("signature-mismatch", m3);
    xa_acr_expect_reject("stock-data-collision", m4);
    xa_acr_expect_reject("undeclared-data-label", m5);
    xa_acr_expect_reject("unresolved-reloc", m6);
    xa_acr_expect_reject("missing-asm-root", m7);
    xa_acr_expect_reject("bridge-to-stock", m8);
    if (!(tail(xa_acr_validate_manifest(m9)) == "acr-manifest: reserved ELF label _start")) {
        panic!("{}", "acr-manifest-selftest: reserved entry was not rejected");
    }
    if (!(tail(xa_acr_validate_manifest(m10)) == "acr-manifest: duplicate data label acr_probe_state")) {
        panic!("{}", "acr-manifest-selftest: non-root text/data collision was not rejected");
    }
    "acr-manifest-selftest ok (10/10 rejected)"
}

/// Exercise the same lowered native-call verifier used by the adapter with a wrong-arity fixture.
// !caps: !try
pub fn xa_acr_selftest_asm_signature() -> Val {
    let roots = xa_acr_man_asm_roots(xa_acr_p0_manifest());
    let body = vec![
        vec![
            sym("routine"),
            "rt_acr_bad_arity",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), vec![sym("call"), "rt_acr_probe_stub", sym("x")]]
        ]
    ];
    let sigs = xa_sb_put("rt_acr_probe_stub", vec!["i64"], xa_air_rt_default_sigs());
    let fns = xa_air_rt_lower_routines(body, "x86-64", sigs);
    let res = xa_try(
        (|| {
            xa_acr_check_asm_calls(fns, roots)
        })
    );
    if (al_eq(al_at(res, 0), sym("err")) &&
        (al_at(res, 1) == "acr-adapter: ASM call signature mismatch: rt_acr_probe_stub")) {
        "acr-asm-signature-selftest ok (wrong arity rejected)"
    } else {
        panic!("{}", concat("acr-asm-signature-selftest: unexpected result ", format_sexp(res)));
    }
}

/// True iff an argv-style token list requests the opt-in soft-real-time QoS build (`--acr-rt-qos`).
pub fn xa_acr_rt_qos_flag_p(args: Val) -> Val {
    if args.is_none() {
        None
    } else if (head(args) == "--acr-rt-qos") {
        true
    } else {
        xa_acr_rt_qos_flag_p(tail(args))
    }
}

/// Remove every `--acr-rt-qos` token so the remaining argv reaches the stock ACR entry unchanged.
pub fn xa_acr_rt_qos_strip_flag(args: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else if (head(args) == "--acr-rt-qos") {
        xa_acr_rt_qos_strip_flag(tail(args), acc)
    } else {
        xa_acr_rt_qos_strip_flag(tail(args), cons(head(args), acc))
    }
}

/// Map a stock ACR compile entry onto its `--acr-rt-qos` variant, or nil for any other entry,
/// so a driver that sees the flag swaps exactly one `--call` target and nothing else.
pub fn xa_acr_rt_qos_entry(base: Val) -> Val {
    if (base == "xa-acr-compile-elf-packed") {
        "xa-acr-compile-elf-rt-qos-packed"
    } else if (base == "xa-acr-compile-elf-o2-packed") {
        "xa-acr-compile-elf-o2-rt-qos-packed"
    } else if (base == "xa-acr-compile-elf-coop-packed") {
        "xa-acr-compile-elf-coop-rt-qos-packed"
    } else if (base == "xa-acr-compile-a64-elf-packed") {
        "xa-acr-compile-a64-elf-rt-qos-packed"
    } else if (base == "xa-acr-compile-a64-elf-o2-packed") {
        "xa-acr-compile-a64-elf-o2-rt-qos-packed"
    } else if (base == "xa-acr-compile-a64-elf-coop-packed") {
        "xa-acr-compile-a64-elf-coop-rt-qos-packed"
    } else {
        None
    }
}

/// Runtime environment knobs read by lib/acr_qos.aln (ignored unless rt-qos is enabled).
pub fn xa_acr_rt_qos_env_knobs() -> Val {
    vec![
        "ALIEN_ACR_RT_QOS",
        "ALIEN_ACR_PIN_WORKERS",
        "ALIEN_ACR_HEAP_QUOTA_KB",
        "ALIEN_ACR_MBOX_WATERMARK"
    ]
}

/// Linux affinity syscall numbers per target (x86-64 arch/x86/entry/syscalls/syscall_64.tbl,
/// AArch64 include/uapi/asm-generic/unistd.h); -1 for unknown names or targets.
pub fn xa_acr_rt_qos_syscall_nr(target: Val, name: Val) -> Val {
    if (target == "x86-64") {
        if (name == "sched_setaffinity") {
            203
        } else if (name == "sched_getaffinity") {
            204
        } else if (name == "getcpu") {
            309
        } else {
            -1
        }
    } else if (target == "aarch64") {
        if (name == "sched_setaffinity") {
            122
        } else if (name == "sched_getaffinity") {
            123
        } else if (name == "getcpu") {
            168
        } else {
            -1
        }
    } else {
        -1
    }
}

/// True iff f is exactly lib/acr_qos.aln's compile-time stamp `(def- qos-build-flag-p () -> bool nil)`;
/// a same-named definition with any other shape (another body, params, or return type) is left alone.
// local
fn xa_acr_rt_qos_flag_def_p(f: Val) -> Val {
    (
        (f == vec![sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None]) ||
        (f == vec![sym("defun-local"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None])
    )
}

/// True iff f is the module-flattened top-level form of lib/acr_qos.aln's compile-time stamp
/// (produced when Tier-1 macro caching or `--expand-macros` lowers `(module acr_qos ...)` ahead of codegen).
// local
fn xa_acr_rt_qos_flat_flag_def_p(f: Val) -> Val {
    (
        (f == vec![sym("defun-local"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), None]) ||
        (f == vec![sym("def-"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), None])
    )
}

/// Replace the stamp definition inside one module body; returns (cons hit-count new-body).
// local
fn xa_acr_rt_qos_stamp_body(body: Val, acc: Val, hits: Val) -> Val {
    if body.is_none() {
        cons(hits, reverse(acc))
    } else if al_truthy(&(xa_acr_rt_qos_flag_def_p(head(body)))) {
        xa_acr_rt_qos_stamp_body(tail(body), cons(vec![head(head(body)), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), true], acc), (hits + 1))
    } else {
        xa_acr_rt_qos_stamp_body(tail(body), cons(head(body), acc), hits)
    }
}

/// True iff f is the `(module acr_qos ...)` form.
// local
fn xa_acr_rt_qos_module_p(f: Val) -> Val {
    (
        pairp(f) &&
        (al_eq(head(f), sym("module")) && (pairp(tail(f)) && al_eq(nth(1, f), sym("acr_qos"))))
    )
}

/// Walk top-level forms, stamping the flag inside `(module acr_qos ...)` or its flattened top-level lowering;
/// returns (cons hit-count forms).
// local
fn xa_acr_rt_qos_stamp_loop(forms: Val, acc: Val, hits: Val) -> Val {
    if forms.is_none() {
        cons(hits, reverse(acc))
    } else {
        let f = head(forms);
        if al_truthy(&(xa_acr_rt_qos_module_p(f))) {
            let r = xa_acr_rt_qos_stamp_body(tail(tail(f)), None, 0);
            xa_acr_rt_qos_stamp_loop(tail(forms), cons(cons(sym("module"), cons(sym("acr_qos"), tail(r))), acc), (hits + head(r)))
        } else if al_truthy(&(xa_acr_rt_qos_flat_flag_def_p(f))) {
            xa_acr_rt_qos_stamp_loop(tail(forms), cons(vec![head(f), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), true], acc), (hits + 1))
        } else {
            xa_acr_rt_qos_stamp_loop(tail(forms), cons(f, acc), hits)
        }
    }
}

/// Stamp `--acr-rt-qos` into user forms: lib/acr_qos.aln's `qos-build-flag-p` becomes t. Programs
/// that do not import acr_qos compile byte-identically to the stock ACR entry.
pub fn xa_acr_rt_qos_stamp_forms(forms: Val) -> Val {
    tail(xa_acr_rt_qos_stamp_loop(forms, None, 0))
}

/// `--acr-rt-qos` variant of xa-acr-compile-elf-packed (x86-64, -O1, preemptive).
// !caps: (!jit !io !try)
pub fn xa_acr_compile_elf_rt_qos_packed(forms: Val) -> Val {
    xa_acr_compile_elf_packed(xa_acr_rt_qos_stamp_forms(forms))
}

/// `--acr-rt-qos` variant of xa-acr-compile-elf-o2-packed (x86-64, -O2, preemptive).
// !caps: (!jit !io !try)
pub fn xa_acr_compile_elf_o2_rt_qos_packed(forms: Val) -> Val {
    xa_acr_compile_elf_o2_packed(xa_acr_rt_qos_stamp_forms(forms))
}

/// `--acr-rt-qos` variant of xa-acr-compile-elf-coop-packed (x86-64, -O1, cooperative).
// !caps: (!jit !io !try)
pub fn xa_acr_compile_elf_coop_rt_qos_packed(forms: Val) -> Val {
    xa_acr_compile_elf_coop_packed(xa_acr_rt_qos_stamp_forms(forms))
}

/// `--acr-rt-qos` variant of xa-acr-compile-a64-elf-packed (AArch64, -O1, preemptive).
// !caps: (!jit !io !try)
pub fn xa_acr_compile_a64_elf_rt_qos_packed(forms: Val) -> Val {
    xa_acr_compile_a64_elf_packed(xa_acr_rt_qos_stamp_forms(forms))
}

/// `--acr-rt-qos` variant of xa-acr-compile-a64-elf-o2-packed (AArch64, -O2, preemptive).
// !caps: (!jit !io !try)
pub fn xa_acr_compile_a64_elf_o2_rt_qos_packed(forms: Val) -> Val {
    xa_acr_compile_a64_elf_o2_packed(xa_acr_rt_qos_stamp_forms(forms))
}

/// `--acr-rt-qos` variant of xa-acr-compile-a64-elf-coop-packed (AArch64, -O1, cooperative).
// !caps: (!jit !io !try)
pub fn xa_acr_compile_a64_elf_coop_rt_qos_packed(forms: Val) -> Val {
    xa_acr_compile_a64_elf_coop_packed(xa_acr_rt_qos_stamp_forms(forms))
}

/// Self-test the rt-qos flag parser, entry mapping, verified syscall table, and source stamping.
pub fn xa_acr_selftest_rt_qos() -> Val {
    let argv = vec!["--call", "x", "--acr-rt-qos", "--strict-types"];
    let stripped = xa_acr_rt_qos_strip_flag(argv, None);
    let forms = vec![
        vec![sym("def"), sym("keep"), None, 1],
        vec![
            sym("module"),
            sym("acr_qos"),
            vec![sym("export"), sym("qos-build-flag-p")],
            vec![sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None],
            vec![sym("def"), sym("other"), None, 2]
        ],
        vec![
            sym("module"),
            sym("other_mod"),
            vec![sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None]
        ],
        vec![
            sym("module"),
            sym("acr_qos"),
            vec![sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), vec![sym("user-hook")]]
        ],
        vec![sym("defun-local"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), None],
        vec![sym("defun-local"), sym("other_mod/qos-build-flag-p"), None, sym("->"), sym("bool"), None],
        vec![
            sym("defun-local"),
            sym("acr_qos/qos-build-flag-p"),
            None,
            sym("->"),
            sym("bool"),
            vec![sym("user-hook")]
        ]
    ];
    let res = xa_acr_rt_qos_stamp_loop(forms, None, 0);
    let out = tail(res);
    let qmod = nth(1, out);
    if (!al_truthy(&(xa_acr_rt_qos_flag_p(argv)))) {
        panic!("{}", "acr-rt-qos-selftest: flag not detected");
    } else if al_truthy(&(xa_acr_rt_qos_flag_p(stripped))) {
        panic!("{}", "acr-rt-qos-selftest: flag not stripped");
    } else if (!(stripped == vec!["--call", "x", "--strict-types"])) {
        panic!("{}", "acr-rt-qos-selftest: strip reordered argv");
    } else if (!(xa_acr_rt_qos_entry("xa-acr-compile-a64-elf-o2-packed") == "xa-acr-compile-a64-elf-o2-rt-qos-packed")) {
        panic!("{}", "acr-rt-qos-selftest: entry mapping");
    } else if (!xa_acr_rt_qos_entry("xa-compile-air-m4b-elf-packed").is_none()) {
        panic!("{}", "acr-rt-qos-selftest: stock entry mapped");
    } else if (!((xa_acr_rt_qos_syscall_nr("x86-64", "sched_setaffinity") == 203) &&
        (xa_acr_rt_qos_syscall_nr("x86-64", "sched_getaffinity") == 204) &&
        (xa_acr_rt_qos_syscall_nr("x86-64", "getcpu") == 309) &&
        (xa_acr_rt_qos_syscall_nr("aarch64", "sched_setaffinity") == 122) &&
        (xa_acr_rt_qos_syscall_nr("aarch64", "sched_getaffinity") == 123) &&
        (xa_acr_rt_qos_syscall_nr("aarch64", "getcpu") == 168) &&
        (xa_acr_rt_qos_syscall_nr("riscv64", "getcpu") == -1))) {
        panic!("{}", "acr-rt-qos-selftest: syscall table");
    } else if (!(head(res) == 2)) {
        panic!("{}", "acr-rt-qos-selftest: stamp count");
    } else if (!(nth(0, out) == vec![sym("def"), sym("keep"), None, 1])) {
        panic!("{}", "acr-rt-qos-selftest: unrelated form changed");
    } else if (!(nth(3, qmod) == vec![sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), true])) {
        panic!("{}", "acr-rt-qos-selftest: flag not stamped");
    } else if (!(nth(2, out) == vec![
        sym("module"),
        sym("other_mod"),
        vec![sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None]
    ])) {
        panic!("{}", "acr-rt-qos-selftest: foreign module stamped");
    } else if (!(nth(3, out) == vec![
        sym("module"),
        sym("acr_qos"),
        vec![sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), vec![sym("user-hook")]]
    ])) {
        panic!("{}", "acr-rt-qos-selftest: non-canonical stamp definition rewritten");
    } else if (!(nth(4, out) == vec![sym("defun-local"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), true])) {
        panic!("{}", "acr-rt-qos-selftest: flattened macro-cached flag not stamped");
    } else if (!(nth(5, out) == vec![sym("defun-local"), sym("other_mod/qos-build-flag-p"), None, sym("->"), sym("bool"), None])) {
        panic!("{}", "acr-rt-qos-selftest: foreign flattened flag stamped");
    } else if (!(nth(6, out) == vec![
        sym("defun-local"),
        sym("acr_qos/qos-build-flag-p"),
        None,
        sym("->"),
        sym("bool"),
        vec![sym("user-hook")]
    ])) {
        panic!("{}", "acr-rt-qos-selftest: non-canonical flattened stamp rewritten");
    } else {
        "acr-rt-qos-selftest ok (flag, entries, syscalls 203/204/309 + 122/123/168, stamp)"
    }
}

/// Register the 7 __acr_b_* actor closure labels in fn-lbl-map for backend compile-fn selftests.
// local
fn xa_acr_st_add_acr_bclos(fm: Val) -> Val {
    let __th_1 = fm;
    let __th_2 = xa_sb_put("__acr_b_self", vec!["rt_acr_self", "rt_acr_clo_self", 0], __th_1);
    let __th_3 = xa_sb_put("__acr_b_spawn", vec!["rt_acr_spawn", "rt_acr_clo_spawn", 2], __th_2);
    let __th_4 = xa_sb_put("__acr_b_send", vec!["rt_acr_send", "rt_acr_clo_send", 2], __th_3);
    let __th_5 = xa_sb_put("__acr_b_recv", vec!["rt_acr_recv", "rt_acr_clo_recv", 0], __th_4);
    let __th_6 = xa_sb_put("__acr_b_recv_timeout", vec!["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1], __th_5);
    let __th_7 = xa_sb_put(
        "__acr_b_recv_mbox_raw",
        vec!["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1],
        __th_6
    );
    let __th_8 = xa_sb_put("__acr_b_monitor", vec!["rt_acr_monitor", "rt_acr_clo_monitor", 1], __th_7);
    let __th_9 = xa_sb_put("__acr_b_future", vec!["rt_acr_future", "rt_acr_clo_future", 1], __th_8);
    let __th_10 = xa_sb_put("__acr_b_force", vec!["rt_acr_force", "rt_acr_clo_force", 1], __th_9);
    let __th_11 = xa_sb_put("__acr_b_pmap", vec!["rt_acr_pmap", "rt_acr_clo_pmap", 2], __th_10);
    let __th_12 = xa_sb_put("__acr_b_pmap_vec", vec!["rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2], __th_11);
    let __th_13 = xa_sb_put("__acr_b_pfold", vec!["rt_acr_pfold", "rt_acr_clo_pfold", 4], __th_12);
    let __th_14 = xa_sb_put("__acr_b_par_run", vec!["rt_acr_par_run", "rt_acr_clo_par_run", 1], __th_13);
    let __th_15 = xa_sb_put("__acr_b_node_listen", vec!["rt_acr_node_listen", "rt_acr_clo_node_listen", 2], __th_14);
    xa_sb_put(
        "__acr_b_node_connect",
        vec!["rt_acr_node_connect", "rt_acr_clo_node_connect", 3],
        __th_15
    )
}

/// Run Stage 1 + xa-acr-audit-and-rewrite-mod on forms and assert that acr-pass fails closed.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_expect_audit_err(label: Val, forms: Val) -> Val {
    let s1 = xa_air_m4b_stage1_user(forms, "all", true, None, None);
    let r = xa_try(
        (|| {
            xa_acr_audit_and_rewrite_mod(nth(4, s1), nth(2, s1), nth(6, s1), true)
        })
    );
    if (al_eq(al_at(r, 0), sym("err")) &&
        al_truthy(&(xa_acr_p_starts_with_p(al_at(r, 1), "acr-pass:")))) {
        true
    } else {
        panic!("{}", concat("acr-pass-selftest FAILED (expected acr-pass reject for ", concat(label, concat("): ", format_sexp(r)))));
    }
}

/// Assert that xa-try result r is an acr-pass error whose message contains needle, so each hook-stub case is
/// rejected for its own reason rather than by an earlier, unrelated check.
// local
fn xa_acr_st_expect_msg(label: Val, r: Val, needle: Val) -> Val {
    if (al_eq(al_at(r, 0), sym("err")) &&
        al_truthy(&(xa_acr_p_starts_with_p(al_at(r, 1), "acr-pass:"))) &&
        (string_find(al_at(r, 1), needle, 0) >= 0)) {
        true
    } else {
        panic!("{}", concat("acr-pass-selftest FAILED (expected acr-pass reject containing \"", needle, "\" for ", label, "): ", format_sexp(r)));
    }
}

/// Run Stage 1 (o2-p selects -O2) + xa-acr-audit-and-rewrite-mod on forms and assert an acr-pass reject naming
/// needle.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_expect_audit_msg(label: Val, forms: Val, o2_p: Val, needle: Val) -> Val {
    let s1 = xa_air_m4b_stage1_user(forms, "all", true, None, o2_p);
    let r = xa_try(
        (|| {
            xa_acr_audit_and_rewrite_mod(nth(4, s1), nth(2, s1), nth(6, s1), true)
        })
    );
    xa_acr_st_expect_msg(label, r, needle)
}

/// Append a synthetic one-block caller fname (val parameter p, return list rets, instructions insts, terminator
/// term) to the Stage 1 module of forms and assert that acr-pass rejects its hook call site naming needle.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_expect_site_msg(label: Val, forms: Val, fname: Val, rets: Val, insts: Val, term: Val, needle: Val) -> Val {
    let s1 = xa_air_m4b_stage1_user(forms, "all", true, None, None);
    let lmod = nth(4, s1);
    let bad_fn = xa_air_opt_rebuild_fn(
        xa_air_mk_fn(fname, vec![vec!["p", "val", None]], rets, 0, 0, None, None, None, None, None),
        xa_air_list_to_vec(vec![xa_air_mk_blk(0, "entry", vec![vec!["p", "val", None]], xa_air_list_to_vec(insts), term, None)])
    );
    let mut_ = xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        cons(bad_fn, xa_air_mod_funcs(lmod)),
        xa_air_mod_attrs(lmod)
    );
    let r = xa_try(
        (|| {
            xa_acr_audit_and_rewrite_mod(mut_, nth(2, s1), nth(6, s1), true)
        })
    );
    xa_acr_st_expect_msg(label, r, needle)
}

/// Return t iff attribute list attrs carries (cap c), or (caps c) when c is a capability bitmask.
// local
fn xa_acr_st_attrs_cap_p(attrs: Val, c: Val) -> Val {
    if attrs.is_none() {
        None
    } else if (stringp(c) &&
        pairp(head(attrs)) &&
        (head(head(attrs)).to_string() == "cap") &&
        pairp(tail(head(attrs))) &&
        ((nth(1, head(attrs))).to_string() == c)) {
        true
    } else if (numberp(c) &&
        pairp(head(attrs)) &&
        (head(head(attrs)).to_string() == "caps") &&
        pairp(tail(head(attrs))) &&
        (nth(1, head(attrs)) == c)) {
        true
    } else {
        xa_acr_st_attrs_cap_p(tail(attrs), c)
    }
}

/// Count call.rt instructions to rt-name in insts[i..n) that lack (cap c), plus those that carry it, as
/// (cons missing present).
// local
fn xa_acr_st_cap_insts(insts: Val, i: Val, n: Val, rt_name: Val, c: Val, miss: Val, pres: Val) -> Val {
    if (i >= n) {
        cons(miss, pres)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        if ((xa_air_inst_op(ins).to_string() == "call.rt") &&
            (xa_air_v_callee_name(xa_air_inst_args(ins)) == rt_name)) {
            if al_truthy(&(xa_acr_st_attrs_cap_p(xa_air_inst_attrs(ins), c))) {
                xa_acr_st_cap_insts(insts, al_wrap((i + 1)), n, rt_name, c, miss, al_wrap((pres + 1)))
            } else {
                xa_acr_st_cap_insts(insts, al_wrap((i + 1)), n, rt_name, c, al_wrap((miss + 1)), pres)
            }
        } else {
            xa_acr_st_cap_insts(insts, al_wrap((i + 1)), n, rt_name, c, miss, pres)
        }
    }
}

/// Count rewritten hook call.rt/tailcall.rt sites to rt-name across blocks[b..nb) as (cons missing-cap present).
// local
fn xa_acr_st_cap_blks(blks: Val, b: Val, nb: Val, rt_name: Val, c: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let insts = xa_air_blk_insts(blk);
        let r = xa_acr_st_cap_insts(insts, 0, xa_air_v_ninsts(insts), rt_name, c, head(acc), tail(acc));
        let tm = xa_air_blk_term(blk);
        let tail_p = (
            (!tm.is_none()) &&
            (
                (xa_air_term_op(tm).to_string() == "tailcall.rt") &&
                (xa_air_v_callee_name(xa_air_term_args(tm)) == rt_name)
            )
        );
        let r2 = (if (!al_truthy(&(tail_p))) { r } else { (if al_truthy(&(xa_acr_st_attrs_cap_p(xa_air_term_attrs(tm), c))) { cons(head(r), al_wrap((tail(r) + 1))) } else { cons(al_wrap((head(r) + 1)), tail(r)) }) });
        xa_acr_st_cap_blks(blks, al_wrap((b + 1)), nb, rt_name, c, r2)
    }
}

/// Assert that every rewritten site of rt-name across fns carries (cap c) and that at least one site exists.
// local
fn xa_acr_st_assert_hook_cap(fns: Val, rt_name: Val, c: Val, acc: Val) -> Val {
    if fns.is_none() {
        if ((head(acc) == 0) && (tail(acc) > 0)) {
            true
        } else {
            panic!("{}", concat("acr-pass-selftest FAILED: hook sites of ", rt_name, " missing (cap ", c.to_string(), "): ", format_sexp(acc)));
        }
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        xa_acr_st_assert_hook_cap(tail(fns), rt_name, c, xa_acr_st_cap_blks(blks, 0, xa_air_v_nblks(blks), rt_name, c, acc))
    }
}

/// Run xa-acr-verify-post-ra-cfg-norm with explicit TC-addressing mode r15-p and assert acr-cfg fails closed.
// local
// !caps: !try
fn xa_acr_st_expect_cfg_err_mode(label: Val, fn_name: Val, ir: Val, r15_p: Val) -> Val {
    let r = xa_try(
        (|| {
            xa_acr_verify_post_ra_cfg_norm(fn_name, xa_norm_insts(ir), None, r15_p)
        })
    );
    if (al_eq(al_at(r, 0), sym("err")) &&
        al_truthy(&(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:")))) {
        true
    } else {
        panic!("{}", concat("acr-pass-selftest FAILED (expected acr-cfg reject for ", concat(label, concat("): ", format_sexp(r)))));
    }
}

/// Run xa-acr-verify-post-ra-cfg on a mutant IR list and assert that acr-cfg fails closed.
// local
// !caps: !try
fn xa_acr_st_expect_cfg_err(label: Val, fn_name: Val, ir: Val) -> Val {
    xa_acr_st_expect_cfg_err_jt(label, fn_name, ir, None)
}

/// Run xa-acr-verify-post-ra-cfg-opts with jump-table map jm on a mutant IR list and assert that acr-cfg fails closed.
// local
// !caps: !try
fn xa_acr_st_expect_cfg_err_jt(label: Val, fn_name: Val, ir: Val, jm: Val) -> Val {
    let r = xa_try(
        (|| {
            xa_acr_verify_post_ra_cfg_opts(fn_name, ir, jm)
        })
    );
    if (al_eq(al_at(r, 0), sym("err")) &&
        al_truthy(&(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:")))) {
        true
    } else {
        panic!("{}", concat("acr-pass-selftest FAILED (expected acr-cfg reject for ", concat(label, concat("): ", format_sexp(r)))));
    }
}

/// Collect call.rt/tailcall.rt and h.clo.new target names across one block's instructions.
// local
fn xa_acr_st_scan_insts(insts: Val, i: Val, n: Val, rt_m: Val, clo_m: Val) -> Val {
    if (i >= n) {
        cons(rt_m, clo_m)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let tgt = xa_air_v_callee_name(xa_air_inst_args(ins));
        if (op == "call.rt") {
            xa_acr_st_scan_insts(insts, al_wrap((i + 1)), n, xa_sb_put(tgt, true, rt_m), clo_m)
        } else if (op == "h.clo.new") {
            xa_acr_st_scan_insts(insts, al_wrap((i + 1)), n, rt_m, xa_sb_put(tgt, true, clo_m))
        } else {
            xa_acr_st_scan_insts(insts, al_wrap((i + 1)), n, rt_m, clo_m)
        }
    }
}

/// Collect call.rt/tailcall.rt and h.clo.new target names across all blocks of a function.
// local
fn xa_acr_st_scan_blks(blks: Val, i: Val, nb: Val, rt_m: Val, clo_m: Val) -> Val {
    if (i >= nb) {
        cons(rt_m, clo_m)
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let r0 = xa_acr_st_scan_insts(insts, 0, xa_air_v_ninsts(insts), rt_m, clo_m);
        let tm = xa_air_blk_term(blk);
        let rt1 = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "tailcall.rt")) {
            xa_sb_put(xa_air_v_callee_name(xa_air_term_args(tm)), true, head(r0))
        } else {
            head(r0)
        };
        xa_acr_st_scan_blks(blks, al_wrap((i + 1)), nb, rt1, tail(r0))
    }
}

/// Collect all call.rt/tailcall.rt and h.clo.new target names across an AIR-L module.
// local
fn xa_acr_st_scan_mod(fns: Val, rt_m: Val, clo_m: Val) -> Val {
    if fns.is_none() {
        cons(rt_m, clo_m)
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        let r = xa_acr_st_scan_blks(blks, 0, xa_air_v_nblks(blks), rt_m, clo_m);
        xa_acr_st_scan_mod(tail(fns), head(r), tail(r))
    }
}

/// Compile every AIR-L function via xa-be-x64-compile-fn, apply the production peephole (xa-peephole-o2 when o2-p,
/// else the module's tier) and verify its post-RA machine CFG with its exact jump tables, as
/// xa-acr-c-compile-user-fns does.
// local
fn xa_acr_st_compile_and_verify(fns: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, o2_p: Val, cnt: Val, max_np: Val) -> Val {
    if fns.is_none() {
        cons(cnt, max_np)
    } else {
        let fn_ = head(fns);
        let fname = xa_air_fn_name(fn_);
        let old_data = xa_cmod_xcmdata(cmod);
        let cr = xa_be_x64_compile_fn(fn_, fn_lbl_map, data_map, cmod, None);
        if al_truthy(&(xa_air_err_p(cr))) {
            panic!("{}", xa_cat4("acr-pass-selftest: x64 compile failed for ", fname, ": ", tail(cr)));
        } else {
            let ir0 = nth(0, tail(cr));
            let ncmod = nth(1, tail(cr));
            let ir = (if al_truthy(&(o2_p)) { xa_peephole_o2(ir0) } else { xa_peephole_for_mod(ir0, ncmod) });
            let jtbl_map = xa_acr_extract_jtbls(xa_cmod_xcmdata(ncmod), old_data, None, HashMap::new());
            let vr = xa_acr_verify_post_ra_cfg_opts(fname, ir, jtbl_map);
            if (head(vr).is_none() || (tail(vr) <= 0)) {
                panic!("{}", concat("acr-pass-selftest: bad CFG verifier result for ", fname));
            } else {
                xa_acr_st_compile_and_verify(tail(fns), fn_lbl_map, data_map, ncmod, o2_p, al_wrap((cnt + 1)), (if (tail(vr) > max_np) { tail(vr) } else { max_np }))
            }
        }
    }
}

/// Assert that condition cond-p holds, otherwise abort selftest with msg.
// local
fn xa_acr_st_assert(cond_p: Val, msg: Val) -> Val {
    if al_truthy(&(cond_p)) {
        true
    } else {
        panic!("{}", concat("acr-pass-selftest FAILED: ", msg));
    }
}

/// Cons n trivial filler definitions (st-fill-<i>) onto acc, so a selftest module reaches the parallel size of the
/// fused front half.
// local
fn xa_acr_st_fill_forms(i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_acr_st_fill_forms(al_wrap((i + 1)), n, cons(
            vec![
                sym("def"),
                string_to_symbol(concat("st-fill-", number_to_string(i))),
                vec![sym("x")],
                vec![sym("fx+"), sym("x"), i]
            ],
            acc
        ))
    }
}

/// Prepare forms as xa-acr-front does, then run the fused fast path (fast-p) or the canonical front half on them.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_front_run(forms: Val, o2_p: Val, fast_p: Val) -> Val {
    let cmod0 = xa_air_prep_cmod_opts(forms, "all", true, None, true, o2_p, None, None, true);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let lm = xa_air_build_fn_lbl_map(cmod0, top_fn);
    if al_truthy(&(fast_p)) {
        xa_acr_fr_fast(cmod0, top_fn, lm, true, "acr-st: jit")
    } else {
        xa_acr_fr_seq(cmod0, top_fn, lm, true, true, "acr-st: jit")
    }
}

/// Assert that the fused fast path returns exactly the canonical front half (-O1 and -O2) on a parallel-size module
/// with a hook stub, and that a malformed stub there fails the fast path and draws the canonical rejection.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_front_fast_path() -> Val {
    let good = xa_acr_st_fill_forms(0, 180, vec![
        vec![
            sym("def"),
            sym("__acr_rt_link"),
            vec![sym("p")],
            vec![sym("!actors")],
            vec![sym("let"), vec![vec![sym("s"), vec![sym("self")]]], vec![sym("eq"), sym("p"), sym("s")]]
        ],
        vec![
            sym("def"),
            sym("do-link"),
            vec![sym("p")],
            vec![sym("!actors")],
            vec![sym("__acr_rt_link"), sym("p")]
        ]
    ]);
    let bad = xa_acr_st_fill_forms(0, 180, vec![
        vec![sym("def"), sym("__acr_rt_link"), vec![sym("p")], vec![sym("eq"), sym("p"), sym("p")]],
        vec![
            sym("def"),
            sym("do-link"),
            vec![sym("p")],
            vec![sym("!actors")],
            vec![sym("__acr_rt_link"), sym("p")]
        ]
    ]);
    let fast_bad = xa_try(
        (|| {
            xa_acr_st_front_run(bad, None, true)
        })
    );
    let front_bad = xa_try(
        (|| {
            xa_acr_front(bad, None, true, "acr-st: jit")
        })
    );
    xa_acr_st_assert((xa_acr_st_front_run(good, None, true) == xa_acr_st_front_run(good, None, None)), "fused front half differs from the canonical front half (-O1)");
    xa_acr_st_assert((xa_acr_st_front_run(good, true, true) == xa_acr_st_front_run(good, true, None)), "fused front half differs from the canonical front half (-O2)");
    xa_acr_st_assert(al_eq(al_at(fast_bad, 0), sym("err")), "fused front half accepted a malformed hook stub");
    xa_acr_st_expect_msg("front-fast-path-bad-stub", front_bad, "must declare !actors")
}

/// Check that no stock actor rt_clo_* label remains in bclo-refs.
// local
fn xa_acr_st_no_stock_actor_bclos(refs: Val) -> Val {
    if refs.is_none() {
        true
    } else if al_truthy(&(xa_acr_p_actor_stock_clo_p(head(refs)))) {
        None
    } else {
        xa_acr_st_no_stock_actor_bclos(tail(refs))
    }
}

/// Reject malformed Wave 6.5 hooks before their calls become privileged runtime calls.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_endpoint_signal_hooks() -> Val {
    xa_acr_st_expect_audit_msg("signal-arm-no-io", vec![
        vec![sym("def"), sym("__acr_rt_signal_arm"), None, None],
        vec![sym("def"), sym("f"), None, vec![sym("__acr_rt_signal_arm")]]
    ], None, "must declare !io");
    xa_acr_st_expect_audit_msg("signal-wait-no-timeout-argument", vec![
        vec![
            sym("def"),
            sym("__acr_rt_signal_wait"),
            None,
            sym("!io"),
            vec![sym("let"), vec![vec![sym("_t"), vec![sym("sys-time-ns")]]], None]
        ],
        vec![sym("def"), sym("f"), None, sym("!io"), vec![sym("__acr_rt_signal_wait")]]
    ], None, "takes 0 parameter(s), expected 1");
    xa_acr_st_expect_audit_msg("peer-address-first-class-stub", vec![
        vec![
            sym("def"),
            sym("__acr_rt_tcp_peer_addr"),
            vec![sym("fd")],
            sym("!io"),
            vec![
                sym("let"),
                vec![vec![sym("_t"), vec![sym("sys-time-ns")]]],
                vec![sym("if"), vec![sym("eq"), sym("fd"), 0], None, ""]
            ]
        ],
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("!io"), sym("!dyn")],
            vec![
                sym("let"),
                vec![vec![sym("g"), sym("__acr_rt_tcp_peer_addr")]],
                vec![sym("funcall"), sym("g"), 0]
            ]
        ]
    ], None, "first-class value")
}

/// Check feature gating, hook rewrites and forbidden runtime references in audit order.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_audit_cases() -> Val {
    xa_acr_st_expect_audit_err("mmap-file", vec![vec![sym("def"), sym("f"), None, vec![sym("!fs-ro")], vec![sym("mmap-file"), "/tmp/x"]]]);
    xa_acr_st_expect_audit_err("xa-jit-call", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("!jit"), sym("!io"), sym("!try")],
            vec![
                sym("xa-jit-call"),
                vec![sym("quote"), vec![vec![sym("def"), sym("g"), None, 1]]],
                vec![sym("quote"), sym("g")],
                None
            ]
        ]
    ]);
    xa_acr_st_expect_audit_err("hclo-mmap-file", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("!fs-ro"), sym("!dyn")],
            vec![sym("let"), vec![vec![sym("g"), sym("mmap-file")]], sym("g")]
        ]
    ]);
    xa_acr_st_endpoint_signal_hooks();
    {
        let nl_forms = vec![
            vec![
                sym("def"),
                sym("f"),
                None,
                vec![sym("!net"), sym("!actors")],
                vec![sym("node-listen"), 1, 9000]
            ]
        ];
        let nl_s1 = xa_air_m4b_stage1_user(nl_forms, "all", true, None, None);
        let nl_r = xa_try(
            (|| {
                xa_acr_audit_and_rewrite_mod(nth(4, nl_s1), nth(2, nl_s1), nth(6, nl_s1), true)
            })
        );
        xa_acr_st_assert(al_eq(al_at(nl_r, 0), sym("ok")), "node-listen should be accepted by acr-pass now");
    }
    xa_acr_st_expect_audit_msg("hook-stub-no-cap", vec![
        vec![sym("def"), sym("__acr_rt_link"), vec![sym("p")], vec![sym("eq"), sym("p"), sym("p")]],
        vec![sym("def"), sym("f"), vec![sym("p")], vec![sym("__acr_rt_link"), sym("p")]]
    ], None, "must declare !actors");
    xa_acr_st_expect_audit_msg("hook-stub-first-class", vec![
        vec![
            sym("def"),
            sym("__acr_rt_trap_exit"),
            vec![sym("flag")],
            vec![sym("!actors")],
            vec![sym("let"), vec![vec![sym("s"), vec![sym("self")]]], vec![sym("if"), sym("flag"), true, None]]
        ],
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("!actors"), sym("!dyn")],
            vec![
                sym("let"),
                vec![vec![sym("g"), sym("__acr_rt_trap_exit")]],
                vec![sym("funcall"), sym("g"), true]
            ]
        ]
    ], None, "first-class value");
    xa_acr_st_expect_audit_msg("hook-stub-wrong-arity", vec![
        vec![
            sym("def"),
            sym("__acr_rt_exit_signal"),
            vec![sym("p")],
            vec![sym("!actors")],
            vec![sym("let"), vec![vec![sym("s"), vec![sym("self")]]], vec![sym("eq"), sym("p"), sym("s")]]
        ],
        vec![
            sym("def"),
            sym("f"),
            vec![sym("p")],
            vec![sym("!actors")],
            vec![sym("__acr_rt_exit_signal"), sym("p")]
        ]
    ], None, "takes 1 parameter(s), expected 2");
    xa_acr_st_expect_audit_msg("hook-stub-extra-arity", vec![
        vec![
            sym("def"),
            sym("__acr_rt_tcp_close"),
            vec![sym("fd"), sym("x")],
            sym("!io"),
            vec![
                sym("let"),
                vec![vec![sym("_t"), vec![sym("sys-time-ns")]]],
                vec![sym("if"), vec![sym("fx="), sym("_t"), 0], None, vec![sym("eq"), sym("fd"), sym("x")]]
            ]
        ],
        vec![
            sym("def"),
            sym("f"),
            vec![sym("fd")],
            sym("!io"),
            vec![sym("__acr_rt_tcp_close"), sym("fd"), sym("fd")]
        ]
    ], None, "takes 2 parameter(s), expected 1");
    xa_acr_st_expect_audit_msg("hook-stub-f64-o1", vec![
        vec![
            sym("def-"),
            sym("__acr_rt_trap_exit"),
            vec![vec![sym("x"), sym("f64")]],
            sym("->"),
            sym("f64"),
            vec![sym("!actors")],
            vec![sym("let"), vec![vec![sym("s"), vec![sym("self")]]], vec![sym("+"), sym("x"), 1.0]]
        ],
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("!actors")],
            vec![sym("list"), "got", vec![sym("__acr_rt_trap_exit"), 3.14]]
        ]
    ], None, "hook stub __acr_rt_trap_exit");
    xa_acr_st_expect_audit_msg("hook-stub-f64-o2", vec![
        vec![
            sym("def-"),
            sym("__acr_rt_trap_exit"),
            vec![vec![sym("x"), sym("f64")]],
            sym("->"),
            sym("f64"),
            vec![sym("!actors")],
            vec![sym("let"), vec![vec![sym("s"), vec![sym("self")]]], vec![sym("+"), sym("x"), 1.0]]
        ],
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("!actors")],
            vec![sym("list"), "got", vec![sym("__acr_rt_trap_exit"), 3.14]]
        ]
    ], true, "hook stub __acr_rt_trap_exit");
    {
        let link_forms = vec![
            vec![
                sym("def"),
                sym("__acr_rt_link"),
                vec![sym("p")],
                vec![sym("!actors")],
                vec![sym("let"), vec![vec![sym("s"), vec![sym("self")]]], vec![sym("eq"), sym("p"), sym("s")]]
            ],
            vec![
                sym("def"),
                sym("do-link"),
                vec![sym("p")],
                vec![sym("!actors")],
                vec![sym("__acr_rt_link"), sym("p")]
            ]
        ];
        xa_acr_st_expect_site_msg("hook-site-tailcall-arity", link_forms, "bad_site_arity", vec!["val"], None, xa_air_mk_term(
            "tailcall",
            vec![vec![sym("imm-sym"), "__acr_rt_link"], vec![sym("var"), "p"], vec![sym("var"), "p"]],
            None,
            None
        ), "called with 2 argument(s)");
        xa_acr_st_expect_site_msg("hook-site-call-arity", link_forms, "bad_site_call0", vec!["val"], vec![
            xa_air_mk_inst(
                vec![vec!["r", "val"]],
                "call",
                vec![vec![sym("imm-sym"), "__acr_rt_link"]],
                None,
                None,
                None
            )
        ], xa_air_mk_term("ret", vec![vec![sym("var"), "r"]], None, None), "called with 0 argument(s)");
        xa_acr_st_expect_site_msg("hook-site-raw-i64-arg", link_forms, "bad_site_i64", vec!["val"], None, xa_air_mk_term(
            "tailcall.u",
            vec![vec![sym("imm-sym"), "__acr_rt_link"], vec![sym("imm-i"), 5]],
            None,
            None
        ), "non-val argument");
        xa_acr_st_expect_site_msg("hook-site-f64-dst", link_forms, "bad_site_f64", vec!["val"], vec![
            xa_air_mk_inst(
                vec![vec!["r", "f64"]],
                "call.u",
                vec![vec![sym("imm-sym"), "__acr_rt_link"], vec![sym("var"), "p"]],
                None,
                None,
                None
            )
        ], xa_air_mk_term("ret", vec![vec![sym("var"), "p"]], None, None), "result is not a single val");
        xa_acr_st_expect_site_msg("hook-site-f64-tail", link_forms, "bad_site_f64_tail", vec!["f64"], None, xa_air_mk_term(
            "tailcall",
            vec![vec![sym("imm-sym"), "__acr_rt_link"], vec![sym("var"), "p"]],
            None,
            None
        ), "result is not a single val");
    }
    {
        let s_h = xa_air_m4b_stage1_user(
            vec![
                vec![
                    sym("def"),
                    sym("evil__acr_rt_exit_signal"),
                    vec![sym("p"), sym("r")],
                    sym("!io"),
                    vec![
                        sym("let"),
                        vec![vec![sym("_t"), vec![sym("sys-time-ns")]]],
                        vec![sym("if"), vec![sym("fx="), sym("_t"), 0], sym("r"), sym("p")]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("pure-kill"),
                    vec![sym("p")],
                    sym("!io"),
                    vec![sym("evil__acr_rt_exit_signal"), sym("p"), vec![sym("quote"), sym("kill")]]
                ],
                vec![
                    sym("def"),
                    sym("__acr_rt_epoll_wait_fd"),
                    vec![sym("fd"), sym("ev"), sym("tmo")],
                    sym("!io"),
                    vec![
                        sym("let"),
                        vec![vec![sym("_t"), vec![sym("sys-time-ns")]]],
                        vec![sym("if"), vec![sym("fx="), sym("_t"), 0], None, sym("fd")]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("raw-wait"),
                    vec![sym("fd")],
                    sym("!io"),
                    vec![sym("__acr_rt_epoll_wait_fd"), sym("fd"), 1, 0]
                ],
                vec![
                    sym("def"),
                    sym("__acr_rt_unlink"),
                    vec![sym("p")],
                    vec![sym("!actors")],
                    vec![sym("let"), vec![vec![sym("s"), vec![sym("self")]]], vec![sym("eq"), sym("p"), sym("s")]]
                ],
                vec![
                    sym("def"),
                    sym("do-unlink"),
                    vec![sym("p")],
                    vec![sym("!actors")],
                    vec![sym("__acr_rt_unlink"), sym("p")]
                ]
            ],
            "all",
            true,
            None,
            None
        );
        let h_r = xa_acr_audit_and_rewrite_mod(nth(4, s_h), nth(2, s_h), nth(6, s_h), None);
        let h_fns = xa_air_mod_funcs(nth(0, h_r));
        let h_rt = head(xa_acr_st_scan_mod(h_fns, HashMap::new(), HashMap::new()));
        let s_a = xa_air_m4b_stage1_user(
            vec![
                vec![
                    sym("def"),
                    sym("__acr_rt_exit_signal"),
                    vec![sym("p"), sym("r")],
                    vec![sym("!actors")],
                    vec![
                        sym("let"),
                        vec![vec![sym("s"), vec![sym("self")]]],
                        vec![sym("if"), vec![sym("eq"), sym("p"), sym("s")], sym("r"), true]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("do-exit"),
                    vec![sym("p"), sym("r")],
                    vec![sym("!actors")],
                    vec![
                        sym("let"),
                        vec![vec![sym("x"), vec![sym("__acr_rt_exit_signal"), sym("p"), sym("r")]]],
                        vec![sym("if"), sym("x"), 1, 0]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("__acr_rt_udp_send_to"),
                    vec![sym("fd"), sym("host"), sym("port"), sym("data"), sym("tmo")],
                    sym("!io"),
                    vec![
                        sym("let"),
                        vec![vec![sym("_t"), vec![sym("sys-time-ns")]]],
                        vec![
                            sym("if"),
                            vec![sym("fx="), sym("_t"), 0],
                            None,
                            vec![sym("list"), sym("fd"), sym("host"), sym("port"), sym("data"), sym("tmo")]
                        ]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("do-udp"),
                    vec![sym("fd")],
                    sym("!io"),
                    vec![sym("__acr_rt_udp_send_to"), sym("fd"), "127.0.0.1", 9, "x", 0]
                ]
            ],
            "all",
            true,
            None,
            true
        );
        let a_r = xa_acr_audit_and_rewrite_mod(nth(4, s_a), nth(2, s_a), nth(6, s_a), true);
        let a_fns = xa_air_mod_funcs(nth(0, a_r));
        let a_rt = head(xa_acr_st_scan_mod(a_fns, HashMap::new(), HashMap::new()));
        xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_acr_exit_signal", h_rt))))), "suffix-named function rewritten to a hook");
        xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_acr_epoll_wait_fd", h_rt))))), "raw-i64 epoll name rewritten to a hook");
        xa_acr_st_assert(xa_sb_has_p("rt_acr_unlink", h_rt), "missing rt_acr_unlink hook rewrite");
        xa_acr_st_assert(xa_sb_has_p("rt_acr_exit_signal", a_rt), "missing rt_acr_exit_signal hook rewrite (-O2)");
        xa_acr_st_assert(xa_sb_has_p("rt_acr_udp_send_to", a_rt), "missing rt_acr_udp_send_to hook rewrite (-O2)");
        xa_acr_st_assert_hook_cap(h_fns, "rt_acr_unlink", "actors", cons(0, 0));
        xa_acr_st_assert_hook_cap(a_fns, "rt_acr_exit_signal", "actors", cons(0, 0));
        xa_acr_st_assert_hook_cap(a_fns, "rt_acr_udp_send_to", "io", cons(0, 0));
    }
    xa_acr_st_expect_audit_msg("hook-stub-sendfile-io-only", vec![
        vec![
            sym("def"),
            sym("__acr_rt_tcp_sendfile"),
            vec![sym("fd"), sym("spec"), sym("tmo")],
            sym("!io"),
            vec![
                sym("let"),
                vec![vec![sym("_t"), vec![sym("sys-time-ns")]]],
                vec![sym("if"), vec![sym("fx="), sym("_t"), 0], None, sym("fd")]
            ]
        ],
        vec![
            sym("def"),
            sym("f"),
            vec![sym("fd")],
            sym("!io"),
            vec![sym("__acr_rt_tcp_sendfile"), sym("fd"), "x", 0]
        ]
    ], None, "must declare !io !fs-ro");
    {
        let s_f = xa_air_m4b_stage1_user(
            vec![
                vec![
                    sym("def"),
                    sym("__acr_rt_tcp_sendfile"),
                    vec![sym("fd"), sym("spec"), sym("tmo")],
                    vec![sym("!io"), sym("!fs-ro")],
                    vec![
                        sym("let"),
                        vec![vec![sym("_t"), vec![sym("sys-time-ns")]]],
                        vec![sym("if"), vec![sym("fx="), sym("_t"), 0], None, sym("fd")]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("do-sendfile"),
                    vec![sym("fd")],
                    vec![sym("!io"), sym("!fs-ro")],
                    vec![sym("__acr_rt_tcp_sendfile"), sym("fd"), "x", 0]
                ]
            ],
            "all",
            true,
            None,
            None
        );
        let f_r = xa_acr_audit_and_rewrite_mod(nth(4, s_f), nth(2, s_f), nth(6, s_f), true);
        let f_fns = xa_air_mod_funcs(nth(0, f_r));
        xa_acr_st_assert_hook_cap(f_fns, "rt_acr_tcp_sendfile", 3, cons(0, 0));
    }
    let s_ok = xa_air_m4b_stage1_user(
        vec![vec![sym("def"), sym("id"), vec![sym("x")], sym("x")]],
        "all",
        true,
        None,
        None
    );
    let r_bclo = xa_try(
        (|| {
            xa_acr_audit_and_rewrite_mod(nth(4, s_ok), nth(2, s_ok), vec!["rt_clo_mmap_file"], true)
        })
    );
    let bad_lmod = xa_air_mk_mod(
        "m",
        vec![vec!["d0", "sym", "rt_b_mmap_file"]],
        xa_air_mod_funcs(nth(4, s_ok)),
        xa_air_mod_attrs(nth(4, s_ok))
    );
    let r_data = xa_try(
        (|| {
            xa_acr_audit_and_rewrite_mod(bad_lmod, nth(2, s_ok), None, true)
        })
    );
    xa_acr_st_assert(al_eq(al_at(r_bclo, 0), sym("err")), "bclo-refs0 rt_clo_mmap_file not rejected");
    xa_acr_st_assert(al_eq(al_at(r_data, 0), sym("err")), "lmod-data rt_b_mmap_file not rejected")
}

/// Exercise rewriting, poll insertion and compilation at both optimization levels; retain O1 stats.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_rewrite_program() -> Val {
    let forms = vec![
        vec![
            sym("def"),
            sym("spin-sum"),
            vec![sym("n"), sym("acc")],
            vec![
                sym("if"),
                vec![sym("fx<="), sym("n"), 0],
                sym("acc"),
                vec![sym("spin-sum"), vec![sym("fx-"), sym("n"), 1], vec![sym("fx+"), sym("acc"), sym("n")]]
            ]
        ],
        vec![
            sym("def"),
            sym("nested-loop"),
            vec![sym("i"), sym("j"), sym("acc")],
            vec![
                sym("if"),
                vec![sym("fx<="), sym("i"), 0],
                sym("acc"),
                vec![
                    sym("if"),
                    vec![sym("fx<="), sym("j"), 0],
                    vec![sym("nested-loop"), vec![sym("fx-"), sym("i"), 1], 5, sym("acc")],
                    vec![
                        sym("nested-loop"),
                        sym("i"),
                        vec![sym("fx-"), sym("j"), 1],
                        vec![sym("fx+"), sym("acc"), vec![sym("fx+"), sym("i"), sym("j")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("two-switches"),
            vec![sym("x"), sym("y")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("a"),
                        vec![
                            sym("case"),
                            sym("x"),
                            vec![0, 10],
                            vec![1, 20],
                            vec![2, 30],
                            vec![3, 40],
                            vec![4, 50],
                            vec![5, 60],
                            vec![sym("else"), 99]
                        ]
                    ],
                    vec![
                        sym("b"),
                        vec![
                            sym("case"),
                            sym("y"),
                            vec![0, 1],
                            vec![1, 2],
                            vec![2, 3],
                            vec![3, 4],
                            vec![4, 5],
                            vec![5, 6],
                            vec![sym("else"), 7]
                        ]
                    ]
                ],
                vec![sym("fx+"), sym("a"), sym("b")]
            ]
        ],
        vec![
            sym("def"),
            sym("mixed-switch"),
            vec![sym("x"), sym("y")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("r"),
                        vec![
                            sym("case"),
                            sym("x"),
                            vec![0, vec![sym("fx+"), sym("y"), 1]],
                            vec![1, sym("y")],
                            vec![2, vec![sym("fx*"), sym("y"), 2]],
                            vec![3, 7],
                            vec![4, sym("y")],
                            vec![5, vec![sym("fx-"), sym("y"), 3]],
                            vec![sym("else"), 0]
                        ]
                    ]
                ],
                vec![sym("fx+"), sym("r"), 1]
            ]
        ],
        vec![
            sym("def"),
            sym("make-adder"),
            vec![sym("k")],
            vec![sym("lambda"), vec![sym("x")], vec![sym("fx+"), sym("x"), sym("k")]]
        ],
        vec![
            sym("def"),
            sym("ping"),
            vec![sym("n")],
            vec![sym("if"), vec![sym("fx<="), sym("n"), 0], 0, vec![sym("pong"), vec![sym("fx-"), sym("n"), 1]]]
        ],
        vec![
            sym("def"),
            sym("pong"),
            vec![sym("n")],
            vec![sym("if"), vec![sym("fx<="), sym("n"), 0], 1, vec![sym("ping"), vec![sym("fx-"), sym("n"), 1]]]
        ],
        vec![
            sym("def"),
            sym("try-demo"),
            vec![sym("x")],
            vec![sym("!try")],
            vec![
                sym("xa-try"),
                vec![
                    sym("lambda"),
                    None,
                    vec![
                        sym("if"),
                        vec![sym("fx="), sym("x"), 0],
                        vec![sym("error"), "boom"],
                        vec![sym("fx+"), sym("x"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("par-demo"),
            vec![sym("xs"), sym("v")],
            vec![sym("!actors"), sym("!dyn")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("f"), vec![sym("future"), vec![sym("+"), 1, 2]]],
                    vec![sym("fv"), vec![sym("force"), sym("f")]],
                    vec![
                        sym("pl"),
                        vec![
                            sym("par-let"),
                            vec![vec![sym("a"), vec![sym("+"), 10, 20]], vec![sym("b"), vec![sym("+"), 30, 40]]],
                            vec![sym("+"), sym("a"), sym("b")]
                        ]
                    ],
                    vec![
                        sym("m1"),
                        vec![sym("pmap"), vec![sym("lambda"), vec![sym("x")], vec![sym("+"), sym("x"), 1]], sym("xs")]
                    ],
                    vec![
                        sym("m2"),
                        vec![sym("pmap-vec"), vec![sym("lambda"), vec![sym("x")], vec![sym("+"), sym("x"), 1]], sym("v")]
                    ],
                    vec![
                        sym("pf"),
                        vec![
                            sym("pfold"),
                            vec![sym("lambda"), vec![sym("x")], sym("x")],
                            vec![sym("lambda"), vec![sym("a"), sym("b")], vec![sym("+"), sym("a"), sym("b")]],
                            0,
                            sym("xs")
                        ]
                    ],
                    vec![sym("pclos"), vec![sym("list"), sym("force")]]
                ],
                vec![sym("list"), sym("fv"), sym("pl"), sym("m1"), sym("m2"), sym("pf"), sym("pclos")]
            ]
        ],
        vec![
            sym("def"),
            sym("actor-demo"),
            vec![sym("target")],
            vec![sym("!actors"), sym("!dyn")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("me"), vec![sym("self")]],
                    vec![
                        sym("child"),
                        vec![
                            sym("spawn"),
                            vec![sym("lambda"), vec![sym("a"), sym("b")], vec![sym("fx+"), sym("a"), sym("b")]],
                            vec![sym("list"), 1, 2]
                        ]
                    ],
                    vec![sym("mon"), vec![sym("monitor"), sym("child")]],
                    vec![sym("t1"), vec![sym("recv-timeout"), 10]],
                    vec![sym("m1"), vec![sym("recv")]],
                    vec![
                        sym("m2"),
                        vec![
                            sym("recv-match"),
                            vec![vec![sym("list"), vec![sym("quote"), sym("ok")], sym("v")], sym("v")],
                            vec![sym("after"), 5, vec![sym("quote"), sym("to")]]
                        ]
                    ],
                    vec![
                        sym("clos"),
                        vec![
                            sym("list"),
                            sym("self"),
                            sym("spawn"),
                            sym("send"),
                            sym("recv"),
                            sym("recv-timeout"),
                            sym("monitor"),
                            sym("car")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("null"), sym("target")],
                    vec![sym("list"), sym("me"), sym("child"), sym("mon"), sym("t1"), sym("m1"), sym("m2"), sym("clos")],
                    vec![sym("send"), sym("target"), sym("m2")]
                ]
            ]
        ]
    ];
    let s1 = xa_air_m4b_stage1_user(forms, "all", true, None, None);
    let fn_lbl_map = xa_acr_st_add_acr_bclos(nth(1, s1));
    let cmod0b = nth(2, s1);
    let data_map = nth(3, s1);
    let lmod0 = nth(4, s1);
    let bclo0 = nth(6, s1);
    let coop_r = xa_acr_audit_and_rewrite_mod(lmod0, cmod0b, bclo0, None);
    let coop_stats = nth(2, coop_r);
    let pre_r = xa_acr_audit_and_rewrite_mod(lmod0, cmod0b, bclo0, true);
    let lmod_new = nth(0, pre_r);
    let bclo_new = nth(1, pre_r);
    let stats = nth(2, pre_r);
    let scan = xa_acr_st_scan_mod(xa_air_mod_funcs(lmod_new), HashMap::new(), HashMap::new());
    let rt_seen = head(scan);
    let clo_seen = tail(scan);
    xa_acr_st_assert((nth(2, coop_stats) == 0), "coop mode should insert 0 polls");
    xa_acr_st_assert((nth(1, coop_stats) > 0), "coop mode should rewrite actor ops");
    xa_acr_st_assert((nth(0, stats) > 0), "expected non-zero function count");
    xa_acr_st_assert((nth(1, stats) >= 12), "expected actor call + closure rewrites");
    xa_acr_st_assert((nth(2, stats) > 0), "expected preemption polls inserted");
    xa_acr_st_assert(xa_acr_st_no_stock_actor_bclos(bclo_new), "stock actor rt_clo_* leaked into bclo-refs-new");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_b_self", rt_seen))))), "rt_b_self not rewritten");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_b_spawn", rt_seen))))), "rt_b_spawn not rewritten");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_b_send", rt_seen))))), "rt_b_send not rewritten");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_b_recv", rt_seen))))), "rt_b_recv not rewritten");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_b_recv_timeout", rt_seen))))), "rt_b_recv_timeout not rewritten");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_b_recv_mbox_raw", rt_seen))))), "rt_b_recv_mbox_raw not rewritten");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("rt_b_monitor", rt_seen))))), "rt_b_monitor not rewritten");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_self", rt_seen), "missing rt_acr_self");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_spawn", rt_seen), "missing rt_acr_spawn");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_send", rt_seen), "missing rt_acr_send");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv", rt_seen), "missing rt_acr_recv");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_timeout", rt_seen), "missing rt_acr_recv_timeout");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_mbox_raw", rt_seen), "missing rt_acr_recv_mbox_raw");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_monitor", rt_seen), "missing rt_acr_monitor");
    xa_acr_st_assert(xa_sb_has_p("rt_acr_poll", rt_seen), "missing rt_acr_poll");
    xa_acr_st_assert(xa_sb_has_p("__acr_b_self", clo_seen), "missing __acr_b_self");
    xa_acr_st_assert(xa_sb_has_p("__acr_b_spawn", clo_seen), "missing __acr_b_spawn");
    xa_acr_st_assert(xa_sb_has_p("__acr_b_send", clo_seen), "missing __acr_b_send");
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv", clo_seen), "missing __acr_b_recv");
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv_timeout", clo_seen), "missing __acr_b_recv_timeout");
    xa_acr_st_assert(xa_sb_has_p("__acr_b_monitor", clo_seen), "missing __acr_b_monitor");
    let cv = xa_acr_st_compile_and_verify(xa_air_mod_funcs(lmod_new), fn_lbl_map, data_map, cmod0b, None, 0, 0);
    let s1_o2 = xa_air_m4b_stage1_user(forms, "all", true, None, true);
    let pre_o2 = xa_acr_audit_and_rewrite_mod(nth(4, s1_o2), nth(2, s1_o2), nth(6, s1_o2), true);
    let cv_o2 = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, pre_o2)), xa_acr_st_add_acr_bclos(nth(1, s1_o2)), nth(3, s1_o2), nth(2, s1_o2), true, 0, 0);
    let dt_s1 = xa_air_m4b_stage1_user(
        vec![
            vec![
                sym("def"),
                sym("g"),
                vec![sym("b"), sym("x"), sym("n")],
                vec![sym("list"), sym("b"), sym("x"), sym("n")]
            ],
            vec![
                sym("def-"),
                sym("f"),
                vec![vec![sym("b"), sym("str")], vec![sym("m"), sym("map")]],
                vec![sym("g"), sym("b"), vec![sym("get"), sym("m"), 51], 3]
            ],
            vec![sym("def"), sym("use-f"), vec![sym("b"), sym("m")], vec![sym("f"), sym("b"), sym("m")]]
        ],
        "all",
        true,
        true,
        true
    );
    let dt_pre = xa_acr_audit_and_rewrite_mod(nth(4, dt_s1), nth(2, dt_s1), nth(6, dt_s1), true);
    let dt_cv = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, dt_pre)), xa_acr_st_add_acr_bclos(nth(1, dt_s1)), nth(3, dt_s1), nth(2, dt_s1), true, 0, 0);
    xa_acr_st_assert((head(cv_o2) > 0), "-O2 compile-and-verify returned 0 funcs");
    xa_acr_st_assert((head(dt_cv) > 0), "-O2 dead-trampoline program returned 0 funcs");
    cons(cv, stats)
}

/// Check cycle-header safety, exact path lengths and post-RA CFG acceptance and rejection.
// local
// !caps: !try
fn xa_acr_st_cfg_cases() -> Val {
    {
        let ptr_fn = xa_air_opt_rebuild_fn(
            xa_air_mk_fn(
                "ptr_hdr_bad",
                vec![vec!["p", "ptr", None]],
                vec!["val"],
                0,
                0,
                None,
                None,
                None,
                None,
                None
            ),
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_blk(
                        0,
                        "entry",
                        vec![vec!["p", "ptr", None]],
                        vec![],
                        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), "hdr", vec![vec![sym("var"), "p"]]]], None, None),
                        None
                    ),
                    xa_air_mk_blk(
                        1,
                        "hdr",
                        vec![vec!["q", "ptr", None]],
                        vec![],
                        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), "hdr", vec![vec![sym("var"), "q"]]]], None, None),
                        None
                    )
                ]
            )
        );
        let ptr_mod = xa_air_mk_mod("ptr_bad", None, vec![ptr_fn], None);
        let ptr_r = xa_try(
            (|| {
                xa_acr_audit_and_rewrite_mod(ptr_mod, None, None, true)
            })
        );
        xa_acr_st_assert(al_eq(al_at(ptr_r, 0), sym("err")), "cycle header with raw ptr param was not rejected");
    }
    xa_acr_st_assert((xa_acr_cfg_all_paths(
        0,
        5,
        None,
        0,
        vec![1, 2, 4, 3, 7],
        vec![vec![1, 2], vec![3], vec![3], None, None],
        "decimal_diamond",
        "acr-cfg: poll-free cycle detected in "
    ) == 8), "longest post-RA path did not include the longer arm and shared join");
    xa_acr_st_expect_cfg_err("poll-free-loop-after-entry", "mut_loop", vec![
        vec![0, "xfn_mut_loop"],
        vec![18, 5],
        vec![9, "rt_acr_poll"],
        vec![0, ".Lhdr"],
        vec![12, 7, 8],
        vec![10, 7, 0],
        vec![5, "ne", ".Lhdr"],
        vec![19, 5],
        vec![21]
    ]);
    xa_acr_st_expect_cfg_err("poll-free-entry-loop", "mut_entry_loop", vec![vec![0, "xfn_mut_el"], vec![12, 7, 8], vec![5, "ne", "xfn_mut_el"], vec![21]]);
    xa_acr_st_expect_cfg_err("unpolled-ext-tail-jmp", "mut_tail", vec![vec![0, "xfn_mut_tail"], vec![7, "xfn_other"]]);
    xa_acr_st_expect_cfg_err("unpolled-indirect-jmp-r", "mut_ind", vec![vec![0, "xfn_mut_ind"], vec![2, 11, 10, 4], vec![60, 11]]);
    xa_acr_st_expect_cfg_err("spoofed-jtbl-clobbered-reg", "mut_spoof", vec![
        vec![0, "xfn_mut_spoof"],
        vec![15, 11, "xjtbl_0"],
        vec![2, 11, 10, 4],
        vec![60, 11],
        vec![0, "xjta_0"],
        vec![21]
    ]);
    xa_acr_st_expect_cfg_err("backedge-lands-after-poll", "mut_after_poll", vec![
        vec![0, "xfn_mut_ap"],
        vec![9, "rt_acr_poll"],
        vec![0, ".Lafter"],
        vec![11, 7, 8],
        vec![7, ".Lafter"]
    ]);
    xa_acr_st_expect_cfg_err("address-taken-pad-ext-tail-jmp", "mut_pad", vec![
        vec![0, "xfn_mut_pad"],
        vec![15, 0, 90000002],
        vec![9, "rt_acr_poll"],
        vec![21],
        vec![0, 90000002],
        vec![7, "xfn_other"]
    ]);
    xa_acr_st_expect_cfg_err("shield-bypass-dead-edge-into-pad", "shield_bypass", vec![
        vec![0, "xfn_shield"],
        vec![15, 0, 90000002],
        vec![9, "rt_acr_poll"],
        vec![21],
        vec![0, 90000001],
        vec![7, 90000002],
        vec![0, 90000002],
        vec![7, "xfn_other"]
    ]);
    xa_acr_st_expect_cfg_err("polled-edge-into-pad", "mut_polled_pad", vec![
        vec![0, "xfn_mut_pp"],
        vec![15, 0, 90000002],
        vec![9, "rt_acr_poll"],
        vec![7, 90000002],
        vec![0, 90000002],
        vec![7, "xfn_other"]
    ]);
    xa_acr_st_expect_cfg_err("rip-load-addr-taken-pad", "mut_rip_pad", vec![
        vec![0, "xfn_mut_rp"],
        vec![16, 1, 90000002],
        vec![9, "rt_acr_poll"],
        vec![0, 90000002],
        vec![7, "xfn_other"]
    ]);
    xa_acr_st_expect_cfg_err("local-call-target-entry", "mut_lcall", vec![
        vec![0, "xfn_mut_lc"],
        vec![9, "rt_acr_poll"],
        vec![9, 90000002],
        vec![21],
        vec![0, 90000002],
        vec![7, "xfn_other"]
    ]);
    xa_acr_st_expect_cfg_err("global-entry-after-poll", "mut_global", vec![vec![0, "xfn_mut_ge"], vec![9, "rt_acr_poll"], vec![0, "xfn_mut_ge_alt"], vec![7, "xfn_other"]]);
    {
        let dead_r = xa_acr_verify_post_ra_cfg(
            "dead_tramp",
            vec![
                vec![0, "xfn_dead_tramp"],
                vec![9, "rt_acr_poll"],
                vec![10, 1, 7],
                vec![5, "ne", 90000040],
                vec![7, 90000042],
                vec![0, 90000039],
                vec![7, 90000040],
                vec![0, 90000042],
                vec![7, "xfn_other"],
                vec![0, 90000040],
                vec![9, "rt_b_map_get_raw"],
                vec![7, 90000042]
            ]
        );
        let imm_r = xa_acr_verify_post_ra_cfg(
            "dead_tramp_imm",
            vec![
                vec![0, "xfn_dead_imm"],
                vec![9, "rt_acr_poll"],
                vec![4, 1, 90000042],
                vec![10, 1, 90000039],
                vec![5, "ne", 90000040],
                vec![7, 90000042],
                vec![0, 90000039],
                vec![7, 90000040],
                vec![0, 90000042],
                vec![7, "xfn_other"],
                vec![0, 90000040],
                vec![9, "rt_b_map_get_raw"],
                vec![7, 90000042]
            ]
        );
        xa_acr_st_assert(al_eq(head(dead_r), true), "dead -O2 trampoline label wrongly treated as an entry root");
        xa_acr_st_assert(al_eq(head(imm_r), true), "numeric immediate wrongly treated as a label reference");
    }
    let jt_ir = vec![
        vec![0, "xfn_jt"],
        vec![9, "rt_acr_poll"],
        vec![10, 0, 0],
        vec![5, "e", "xjta_b_1"],
        vec![0, ".Ldisp"],
        vec![15, 11, "xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "xjta_b_2"],
        vec![21],
        vec![4, 0, 1],
        vec![21],
        vec![0, "xjta_b_1"],
        vec![7, ".Ldisp"]
    ];
    let jt_ok_ir = vec![
        vec![0, "xfn_jt_ok"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "xjtbl_8"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "xjta_b_3"],
        vec![21],
        vec![4, 0, 1],
        vec![21],
        vec![0, "xjta_b_4"],
        vec![4, 0, 2],
        vec![21]
    ];
    let jt_ok = xa_acr_verify_post_ra_cfg_opts(
        "jt_ok",
        jt_ok_ir,
        xa_sb_put("xjtbl_8", vec!["xjta_b_3", "xjta_b_4"], HashMap::new())
    );
    xa_acr_st_expect_cfg_err_jt("jtbl-exact-target-poll-free-cycle", "jt_cycle", jt_ir, xa_sb_put("xjtbl_7", vec!["xjta_b_2", "xjta_b_1"], HashMap::new()));
    xa_acr_st_expect_cfg_err_jt("jtbl-nonlocal-target", "jt_ext", jt_ok_ir, xa_sb_put("xjtbl_8", vec!["xjta_b_3", "xfn_other"], HashMap::new()));
    xa_acr_st_expect_cfg_err_jt("jtbl-missing-table", "jt_missing", jt_ok_ir, xa_sb_put("xjtbl_9", vec!["xjta_b_3"], HashMap::new()));
    xa_acr_st_assert(al_eq(head(jt_ok), true), "exact jump-table wiring rejected a valid dispatch")
}

/// In the load-to-jump window, only the whitelisted non-clobbering moves preserve the exact table edge.
// local
// !caps: !try
fn xa_acr_st_jtbl_move_cases() -> Val {
    let prefix = vec![vec![0, "xfn_jt_move"], vec![9, "rt_acr_poll"], vec![15, 11, "xjtbl_8"], vec![44, 11, 11, 0]];
    let suffix = vec![vec![60, 11], vec![0, "xjta_b_3"], vec![21]];
    let tables = xa_sb_put("xjtbl_8", vec!["xjta_b_3"], HashMap::new());
    let valid = xa_append_fast(prefix, cons(vec![1, 0, 3], cons(vec![1, 1, 11], cons(vec![2, 10, 5, -16], suffix))));
    let clobber = xa_append_fast(prefix, cons(vec![1, 0, 3], cons(vec![1, 11, 3], suffix)));
    let clobber_mem = xa_append_fast(prefix, cons(vec![2, 11, 5, -16], suffix));
    let non_frame = xa_append_fast(prefix, cons(vec![2, 0, 11, 0], suffix));
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jt_move", valid, tables)), "unrelated moves invalidated a loaded jump table");
    xa_acr_st_expect_cfg_err_jt("jtbl-loaded-target-clobbered", "jt_move", clobber, tables);
    xa_acr_st_expect_cfg_err_jt("jtbl-restore-clobbers-target", "jt_move", clobber_mem, tables);
    xa_acr_st_expect_cfg_err_jt("jtbl-non-frame-load", "jt_move", non_frame, tables)
}

/// Jump-table dispatch fixture with the instructions `mid` between its table load and `jmp r11` (two copy-free targets
/// listed in table xjtbl_jr, plus the bounds-check default).
// local
fn xa_acr_st_jr_ir(mid: Val) -> Val {
    xa_append_fast(
        vec![
            vec![0, "xfn_jr"],
            vec![9, "rt_acr_poll"],
            vec![1, 0, 3],
            vec![10, 0, 2],
            vec![5, "ae", ".Ljr_def"],
            vec![15, 11, "xjtbl_jr"],
            vec![44, 11, 11, 0]
        ],
        xa_append_fast(
            mid,
            vec![
                vec![60, 11],
                vec![0, "xjta_b_jr0"],
                vec![4, 0, 1],
                vec![21],
                vec![0, "xjta_b_jr1"],
                vec![4, 0, 2],
                vec![21],
                vec![0, ".Ljr_def"],
                vec![4, 0, 3],
                vec![21]
            ]
        )
    )
}

/// Poll-free cycle fixture: target xjta_b_jr1 of the xjtbl_jr dispatch, with the instructions `mid` between its table
/// load and `jmp r11`, jumps straight back to the dispatch.
// local
fn xa_acr_st_jr_cycle_ir(mid: Val) -> Val {
    xa_append_fast(
        vec![
            vec![0, "xfn_jrc"],
            vec![9, "rt_acr_poll"],
            vec![0, ".Ljr_disp"],
            vec![15, 11, "xjtbl_jr"],
            vec![44, 11, 11, 0]
        ],
        xa_append_fast(
            mid,
            vec![vec![60, 11], vec![0, "xjta_b_jr0"], vec![21], vec![0, "xjta_b_jr1"], vec![7, ".Ljr_disp"]]
        )
    )
}

/// Run the x86-64 verifier on IR with jump-table map jm and assert an acr-cfg reject naming needle.
// local
// !caps: !try
fn xa_acr_st_expect_cfg_msg(label: Val, ir: Val, jm: Val, needle: Val) -> Val {
    let r = xa_try(
        (|| {
            xa_acr_verify_post_ra_cfg_opts(label, ir, jm)
        })
    );
    if (al_eq(al_at(r, 0), sym("err")) &&
        al_truthy(&(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:"))) &&
        (string_find(al_at(r, 1), needle, 0) >= 0)) {
        true
    } else {
        panic!("{}", concat("acr-pass-selftest FAILED (expected acr-cfg reject containing \"", needle, "\" for ", label, "): ", format_sexp(r)));
    }
}

/// Compile forms through Stage 1, the ACR rewrite, the x86-64 backend and the production peephole at -O1 and -O2,
/// verifying each function's post-RA CFG with its exact jump tables (an unclaimed target aborts the selftest).
// local
// !caps: (!jit !io !try)
fn xa_acr_st_jt_pipeline(label: Val, forms: Val) -> Val {
    let s1 = xa_air_m4b_stage1_user(forms, "all", true, None, None);
    let r1 = xa_acr_audit_and_rewrite_mod(nth(4, s1), nth(2, s1), nth(6, s1), true);
    let cv1 = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, r1)), xa_acr_st_add_acr_bclos(nth(1, s1)), nth(3, s1), nth(2, s1), None, 0, 0);
    let s2 = xa_air_m4b_stage1_user(forms, "all", true, None, true);
    let r2 = xa_acr_audit_and_rewrite_mod(nth(4, s2), nth(2, s2), nth(6, s2), true);
    let cv2 = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, r2)), xa_acr_st_add_acr_bclos(nth(1, s2)), nth(3, s2), nth(2, s2), true, 0, 0);
    xa_acr_st_assert(((head(cv1) > 0) && (head(cv2) > 0)), concat(label, " compiled 0 funcs"))
}

/// Source of `name`, a dense switch on code (keys 20..29, default arm dflt) that runs only when p0 equals k: the
/// backend then knows the value its saved temp is restored to before `jmp r11` and constant forwarding rewrites
/// that restore into `mov reg, imm`, or `xor reg, reg` for 0.
// local
fn xa_acr_st_jt_const_sw(name: Val, k: Val, dflt: Val) -> Val {
    vec![
        sym("def"),
        name,
        vec![vec![sym("p0"), sym("i64")], vec![sym("code"), sym("i64")]],
        sym("->"),
        sym("str"),
        vec![
            sym("if"),
            vec![sym("fx="), sym("p0"), k],
            vec![
                sym("case"),
                sym("code"),
                vec![20, "a"],
                vec![21, "b"],
                vec![22, "c"],
                vec![23, "d"],
                vec![24, "e"],
                vec![25, "f"],
                vec![26, "g"],
                vec![27, "h"],
                vec![28, "i"],
                vec![29, "j"],
                vec![sym("else"), dflt]
            ],
            vec![sym("str"), sym("p0")]
        ]
    ]
}

/// Constant-forwarded temp restores keep the dispatch: `mov reg, imm` and a self-zeroing xor32/xor64 verify, a
/// poll-free cycle through either stays caught through the exact table edges, and the same forms writing r11 and a
/// non-self xor32 fail closed. The switches whose restore the production peephole forwards from p0 = 999, 0, -42 and
/// 268435455 (the largest fixnum whose tagged value fits an i32), and with p0 absent from the arms, verify.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_jt_const_restore_cases(jm: Val) -> Val {
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jr_mov_imm", xa_acr_st_jr_ir(vec![vec![4, 0, 42]]), jm)), "a mov reg, imm temp restore dropped the jump-table dispatch");
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jr_xor32_self", xa_acr_st_jr_ir(vec![vec![163, 0, 0]]), jm)), "a self-zeroing xor32 temp restore dropped the jump-table dispatch");
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jr_xor64_self", xa_acr_st_jr_ir(vec![vec![27, 0, 0]]), jm)), "a self-zeroing xor64 temp restore dropped the jump-table dispatch");
    xa_acr_st_expect_cfg_msg("jr_cycle_mov_imm", xa_acr_st_jr_cycle_ir(vec![vec![4, 0, 42]]), jm, "poll-free cycle");
    xa_acr_st_expect_cfg_msg("jr_cycle_xor32", xa_acr_st_jr_cycle_ir(vec![vec![163, 0, 0]]), jm, "poll-free cycle");
    xa_acr_st_expect_cfg_msg("jr_mov_imm_r11", xa_acr_st_jr_ir(vec![vec![4, 11, 42]]), jm, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_msg("jr_xor32_r11", xa_acr_st_jr_ir(vec![vec![163, 11, 11]]), jm, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_msg("jr_xor64_r11", xa_acr_st_jr_ir(vec![vec![27, 11, 11]]), jm, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_msg("jr_xor32_mix", xa_acr_st_jr_ir(vec![vec![163, 0, 3]]), jm, "unclaimed jump-table target");
    xa_acr_st_jt_pipeline("constant-forwarded restore program", vec![
        xa_acr_st_jt_const_sw(sym("jr-b2"), 999, vec![sym("cat"), vec![sym("str"), sym("p0")], vec![sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-zero"), 0, vec![sym("cat"), vec![sym("str"), sym("p0")], vec![sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-neg"), -42, vec![sym("cat"), vec![sym("str"), sym("p0")], vec![sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-i32"), 268435455, vec![sym("cat"), vec![sym("str"), sym("p0")], vec![sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-min"), 999, vec![sym("str"), sym("code")])
    ])
}

/// Complements xa-acr-st-jtbl-move-cases: a poll-free cycle through a target of a dispatch whose temp restore was
/// forwarded into a copy is still caught (its edges stay the exact table), any other instruction in the load-to-jump
/// window (an ALU op, a lea, a store, a call) drops the dispatch, constant-forwarded restores keep it
/// (xa-acr-st-jt-const-restore-cases), and the nested switches of cron err-text, whose restore slot forwarding
/// rewrites into a copy (as in protobuf dec-scalar and dwarf_line exec-ext), verify.
// local
// !caps: (!jit !io !try)
fn xa_acr_st_jt_restore_cases() -> Val {
    let jm = xa_sb_put("xjtbl_jr", vec!["xjta_b_jr0", "xjta_b_jr1"], HashMap::new());
    xa_acr_st_expect_cfg_msg("jr_cycle", xa_acr_st_jr_cycle_ir(vec![vec![1, 0, 3]]), jm, "poll-free cycle");
    xa_acr_st_expect_cfg_msg("jr_xor_mix", xa_acr_st_jr_ir(vec![vec![27, 0, 3]]), jm, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_msg("jr_lea", xa_acr_st_jr_ir(vec![vec![14, 0, 3, 8]]), jm, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_msg("jr_store", xa_acr_st_jr_ir(vec![vec![3, 5, -16, 0]]), jm, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_msg("jr_call", xa_acr_st_jr_ir(vec![vec![9, "rt_b_cons"]]), jm, "unclaimed jump-table target");
    xa_acr_st_jt_const_restore_cases(jm);
    xa_acr_st_jt_pipeline("nested switch program", vec![
        vec![
            sym("def-"),
            sym("nest-sw"),
            vec![vec![sym("code"), sym("i64")]],
            sym("->"),
            sym("str"),
            vec![
                sym("case"),
                sym("code"),
                vec![20, "unknown rule part"],
                vec![21, "duplicate rule part"],
                vec![22, "malformed rule part"],
                vec![23, "unsupported rule part"],
                vec![24, "FREQ is required"],
                vec![25, "COUNT and UNTIL are mutually exclusive"],
                vec![26, "BYDAY ordinals need FREQ=MONTHLY or YEARLY"],
                vec![27, "BYMONTHDAY is not allowed with FREQ=WEEKLY"],
                vec![28, "BYSETPOS needs another BYxxx part"],
                vec![29, "BYDAY ordinal outside -5..5 for a monthly scope"],
                vec![
                    sym("else"),
                    vec![
                        sym("cat"),
                        "invalid value for ",
                        vec![
                            sym("case"),
                            sym("code"),
                            vec![0, "FREQ"],
                            vec![1, "INTERVAL (1..10000)"],
                            vec![2, "COUNT (1..100000)"],
                            vec![3, "UNTIL (YYYYMMDDTHHMMSSZ)"],
                            vec![4, "WKST"],
                            vec![5, "BYMONTH"],
                            vec![6, "BYMONTHDAY"],
                            vec![7, "BYDAY"],
                            vec![8, "BYHOUR"],
                            vec![9, "BYMINUTE"],
                            vec![10, "BYSECOND"],
                            vec![sym("else"), "BYSETPOS"]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("def"), sym("use-nest-sw"), vec![sym("c")], vec![sym("nest-sw"), sym("c")]]
    ])
}

/// Verify inline 2-instruction x86-64 preemption fast-path acceptance (GS + tc-r15) and fail-closed mutation rejection.
// local
// !caps: !try
fn xa_acr_st_inline_poll_cases() -> Val {
    let gs_b = xa_acr_inline_dec_bytes_gs();
    let r15_b = xa_acr_inline_dec_bytes_r15();
    let bad_off_b = bytes_concat(vec![bytes_u32(746801253), bytes_byte(37), bytes_u32(122888), bytes_byte(1)]);
    let bad_imm_b = bytes_concat(vec![bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(0)]);
    let loop_src = vec![
        vec![0, "xfn_ip_ok"],
        vec![9, "rt_acr_poll"],
        vec![0, ".Lhdr"],
        vec![9, "rt_acr_poll"],
        vec![12, 7, 8],
        vec![10, 7, 0],
        vec![5, "ne", ".Lhdr"],
        vec![21]
    ];
    let gs_ir = xa_acr_inline_poll_x64(loop_src, "ip_ok", None);
    let r15_ir = xa_acr_inline_poll_x64(loop_src, "ip_ok_r15", true);
    let gs_v = xa_acr_verify_post_ra_cfg_norm("ip_ok", gs_ir, None, None);
    let r15_v = xa_acr_verify_post_ra_cfg_norm("ip_ok_r15", r15_ir, None, true);
    xa_acr_st_assert(al_eq(head(gs_v), true), "valid GS inline poll loop rejected");
    xa_acr_st_assert(al_eq(head(r15_v), true), "valid tc-r15 inline poll loop rejected");
    xa_acr_st_expect_cfg_err_mode("inline-r15-loop-in-gs-mode", "ip_r15_gs", r15_ir, None);
    xa_acr_st_expect_cfg_err_mode("inline-gs-loop-in-r15-mode", "ip_gs_r15", gs_ir, true);
    xa_acr_st_expect_cfg_err_mode("inline-r15-tail-in-gs-mode", "ip_r15_t_gs", vec![
        vec![0, "xfn_ip_rg"],
        vec![48, r15_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_0"]
    ], None);
    xa_acr_st_expect_cfg_err_mode("inline-gs-tail-in-r15-mode", "ip_gs_t_r15", vec![
        vec![0, "xfn_ip_gr"],
        vec![48, gs_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_0"]
    ], true);
    xa_acr_st_expect_cfg_err("inline-missing-dec", "ip_no_dec", vec![
        vec![0, "xfn_ip_nd"],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_0"]
    ]);
    xa_acr_st_expect_cfg_err("inline-wrong-off", "ip_bad_off", vec![
        vec![0, "xfn_ip_bo"],
        vec![48, bad_off_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_0"]
    ]);
    xa_acr_st_expect_cfg_err("inline-wrong-imm", "ip_bad_imm", vec![
        vec![0, "xfn_ip_bi"],
        vec![48, bad_imm_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_0"]
    ]);
    xa_acr_st_expect_cfg_err("inline-wrong-cc", "ip_bad_cc", vec![
        vec![0, "xfn_ip_cc"],
        vec![48, gs_b],
        vec![5, "l", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_0"]
    ]);
    xa_acr_st_expect_cfg_err("inline-wrong-callee", "ip_bad_callee", vec![
        vec![0, "xfn_ip_cal"],
        vec![48, gs_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_self"],
        vec![7, ".Lacr_pr_0"]
    ]);
    xa_acr_st_expect_cfg_err("inline-missing-resume-jmp", "ip_no_jmp", vec![
        vec![0, "xfn_ip_nj"],
        vec![48, gs_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![21]
    ]);
    xa_acr_st_expect_cfg_err("inline-wrong-resume-target", "ip_bad_res", vec![
        vec![0, "xfn_ip_br"],
        vec![48, gs_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_other"],
        vec![0, ".Lacr_other"],
        vec![21]
    ]);
    xa_acr_st_expect_cfg_err("inline-dup-cold-lbl", "ip_dup_cold", vec![
        vec![0, "xfn_ip_dc"],
        vec![48, gs_b],
        vec![5, "le", ".Lacr_p_0"],
        vec![0, ".Lacr_pr_0"],
        vec![7, "xfn_other"],
        vec![0, ".Lacr_p_0"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_0"],
        vec![0, ".Lacr_p_0"],
        vec![21]
    ]);
    xa_acr_st_expect_cfg_err("inline-loop-bad-cc", "ip_loop_cc", vec![
        vec![0, "xfn_ip_lc"],
        vec![9, "rt_acr_poll"],
        vec![0, ".Lhdr"],
        vec![48, gs_b],
        vec![5, "l", ".Lacr_p_1"],
        vec![0, ".Lacr_pr_1"],
        vec![12, 7, 8],
        vec![5, "ne", ".Lhdr"],
        vec![21],
        vec![0, ".Lacr_p_1"],
        vec![9, "rt_acr_poll_slow"],
        vec![7, ".Lacr_pr_1"]
    ])
}

/// Run the prefixed x86-64 verifier on IR with jump-table map jm and unit prefix pfx, asserting an acr-cfg reject.
// local
// !caps: !try
fn xa_acr_st_expect_cfg_pfx_msg(label: Val, ir: Val, jm: Val, pfx: Val, needle: Val) -> Val {
    let r = xa_try(
        (|| {
            xa_acr_verify_post_ra_cfg_norm_pfx(label, ir, jm, None, pfx)
        })
    );
    if (al_eq(al_at(r, 0), sym("err")) &&
        al_truthy(&(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:"))) &&
        (string_find(al_at(r, 1), needle, 0) >= 0)) {
        true
    } else {
        panic!("{}", concat("acr-pass-selftest FAILED (expected acr-cfg reject containing \"", needle, "\" for ", label, "): ", format_sexp(r)));
    }
}

/// Verify exact unit-prefix anchoring in xa-acr-extract-jtbls-pfx and xa-acr-verify-post-ra-cfg-norm-pfx: accept the
/// unit's own prefixed switch tables and reject unprefixed, foreign-unit, collision-prefix and unclaimed targets, and
/// treat whole-program-style unprefixed xjta_/xjtd_ labels inside an XAO unit as entry roots.
// local
// !caps: !try
fn xa_acr_st_jtbl_pfx_cases() -> Val {
    let pfx = "o16070c67_";
    let data = vec![
        vec![47, "o16070c67_xjta_b_1"],
        vec![0, "o16070c67_xjtbl_1"],
        vec![47, "xjta_b_2"],
        vec![0, "xjtbl_2"],
        vec![47, "o99999999_xjta_b_3"],
        vec![0, "o99999999_xjtbl_3"],
        vec![47, "o16070c67_3_xjta_b_4"],
        vec![0, "o16070c67_3_xjtbl_4"]
    ];
    let ext = xa_acr_extract_jtbls_pfx(data, None, None, HashMap::new(), concat(pfx, "xjtbl_"));
    let ok_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "o16070c67_xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_xjta_b_1"],
        vec![7, "o16070c67_xfn:m/b"],
        vec![0, "o16070c67_xjta_b_2"],
        vec![21]
    ];
    let ok_jm = xa_sb_put("o16070c67_xjtbl_7", vec!["o16070c67_xjta_b_1", "o16070c67_xjta_b_2"], HashMap::new());
    let t03_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_xjta_b_1"],
        vec![7, "o16070c67_xfn:m/b"]
    ];
    let t03_jm = xa_sb_put("xjtbl_7", vec!["o16070c67_xjta_b_1"], HashMap::new());
    let t04_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "o99999999_xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_xjta_b_1"],
        vec![7, "o16070c67_xfn:m/b"]
    ];
    let t04_jm = xa_sb_put("o99999999_xjtbl_7", vec!["o16070c67_xjta_b_1"], HashMap::new());
    let t06_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "o16070c67_xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_xjta_b_1"],
        vec![21],
        vec![0, "o16070c67_xjta_b_2"],
        vec![7, "o16070c67_xfn:m/b"]
    ];
    let t06_jm = xa_sb_put("o16070c67_xjtbl_7", vec!["o16070c67_xjta_b_1"], HashMap::new());
    let t23_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "o16070c67_3_xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_3_xjta_b_1"],
        vec![7, "o16070c67_xfn:m/b"],
        vec![0, "o16070c67_3_xjta_b_2"],
        vec![21]
    ];
    let t23_jm = xa_sb_put(
        "o16070c67_3_xjtbl_7",
        vec!["o16070c67_3_xjta_b_1", "o16070c67_3_xjta_b_2"],
        HashMap::new()
    );
    let t24_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "o16070c67_xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_xjta_b_1"],
        vec![21],
        vec![0, "o16070c67_xjtd_b_9"],
        vec![7, "o16070c67_xfn:m/b"]
    ];
    let t31_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "o16070c67_xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_xjta_b_1"],
        vec![21],
        vec![0, "xjta_b_5"],
        vec![7, "o16070c67_xfn:m/b"]
    ];
    let t31d_ir = vec![
        vec![0, "xfn:m/sw"],
        vec![9, "rt_acr_poll"],
        vec![15, 11, "o16070c67_xjtbl_7"],
        vec![44, 11, 11, 0],
        vec![60, 11],
        vec![0, "o16070c67_xjta_b_1"],
        vec![21],
        vec![0, "xjtd_b_9"],
        vec![7, "o16070c67_xfn:m/b"]
    ];
    xa_acr_st_assert((xa_sb_get_val("o16070c67_xjtbl_1", ext) == vec!["o16070c67_xjta_b_1"]), "extract-jtbls-pfx dropped own prefixed table");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("xjtbl_2", ext))))), "extract-jtbls-pfx accepted unprefixed table");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("o99999999_xjtbl_3", ext))))), "extract-jtbls-pfx accepted foreign-unit table");
    xa_acr_st_assert((!(al_truthy(&(xa_sb_has_p("o16070c67_3_xjtbl_4", ext))))), "extract-jtbls-pfx accepted collision-prefix table");
    xa_acr_st_assert(al_eq(head(xa_acr_verify_post_ra_cfg_norm_pfx("pfx_ok", ok_ir, ok_jm, None, pfx)), true), "prefixed jump-table verifier rejected valid XAO switch arm tail-call");
    xa_acr_st_expect_cfg_pfx_msg("pfx_wp_reject", ok_ir, ok_jm, "", "unpolled external tail-jump");
    xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_tbl", t03_ir, t03_jm, pfx, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_pfx_msg("pfx_foreign_tbl", t04_ir, t04_jm, pfx, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_pfx_msg("pfx_orphan_arm", t06_ir, t06_jm, pfx, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_pfx_msg("pfx_collide_unit", t23_ir, t23_jm, pfx, "unpolled external tail-jump");
    xa_acr_st_expect_cfg_pfx_msg("pfx_unclaimed_default", t24_ir, t06_jm, pfx, "unclaimed jump-table target");
    xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_arm", t31_ir, t06_jm, pfx, "unpolled external tail-jump");
    xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_default", t31d_ir, t06_jm, pfx, "unpolled external tail-jump")
}

/// Check audit, actor rewrites, polls and post-RA CFG safety in pipeline order.
// !caps: (!jit !io !try)
pub fn xa_acr_selftest_pass() -> Val {
    xa_acr_st_audit_cases();
    let r = xa_acr_st_rewrite_program();
    let cv = head(r);
    let stats = tail(r);
    xa_acr_st_cfg_cases();
    xa_acr_st_jtbl_move_cases();
    xa_acr_st_jt_restore_cases();
    xa_acr_st_jtbl_pfx_cases();
    xa_acr_st_inline_poll_cases();
    xa_acr_st_front_fast_path();
    concat("acr-pass-selftest ok: funcs=", head(cv).to_string(), " rewrites=", (nth(1, stats)).to_string(), " polls=", (nth(2, stats)).to_string(), " max_nonpoll=", tail(cv).to_string())
}

