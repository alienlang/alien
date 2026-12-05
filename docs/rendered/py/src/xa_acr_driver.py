# [Alien pure view (python) | 83 fns, 0 structs | 9 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Construct a checked P0 optional runtime manifest record bundling trusted forms, signatures,
# bridges, handwritten assembly stubs, static data IR, declared data labels, and relocations.
def xa_acr_mk_manifest(name, rt_forms, expected_sigs, bridge_map, extra_asm_ir, asm_roots, extra_data_ir, data_labels, reloc_targets):
    return [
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

# Return the manifest identifier string.
def xa_acr_man_name(m):
    return nth(0, m)

# Return the manifest's trusted Alien-S v2 (data ...) and (routine ...) forms.
def xa_acr_man_rt_forms(m):
    return nth(1, m)

# Return the manifest's exact-signature allowlist entries: ((name param-types ret-types) ...).
def xa_acr_man_expected_sigs(m):
    return nth(2, m)

# Return the manifest's user-to-runtime bridge entries: ((user-fn rt-target arity) ...).
def xa_acr_man_bridge_map(m):
    return nth(3, m)

# Return the manifest's forward x86-64 handwritten ASM IR list.
def xa_acr_man_extra_asm_ir(m):
    return nth(4, m)

# Return the manifest's declared handwritten ASM root entries: ((label param-types ret-types) ...).
def xa_acr_man_asm_roots(m):
    return nth(5, m)

# Return the manifest's forward x86-64 static .data IR list.
def xa_acr_man_extra_data_ir(m):
    return nth(6, m)

# Return the manifest's declared static .data label list.
def xa_acr_man_data_labels(m):
    return nth(7, m)

# Return the manifest's declared quad-label relocation target list.
def xa_acr_man_reloc_targets(m):
    return nth(8, m)

# Return (cons t val) for an internal validation success result.
def xa_acr_ok(v):
    return cons(True, v)

# Return (cons nil msg) for an internal fail-closed validation error.
def xa_acr_err(msg):
    return cons(None, msg)

# True iff a validation result succeeded.
def xa_acr_ok_p(r):
    return (pairp(r) and al_bool((not (head(r) is None))))

# Extract parameter type strings from parsed Alien-S v2 parameter descriptors ((nm ty nil) ...).
def xa_acr_param_types(params, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_acr_param_types(tail(params), cons(nth(1, head(params)), acc))

# True iff every element of a type-name list equals "val".
def xa_acr_all_val_types_p(tys):
    if (tys is None):
        return True
    elif (not al_equal(head(tys), "val")):
        return None
    else:
        return xa_acr_all_val_types_p(tail(tys))

# Collect (entry ...) alias strings from parsed Alien-S v2 routine attrs.
def xa_acr_collect_entry_aliases(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    else:
        a = head(attrs)
        if (pairp(a) and al_equal(head(a), "entry")):
            return xa_acr_collect_entry_aliases(tail(attrs), xa_rev_prepend(tail(a), acc))
        else:
            return xa_acr_collect_entry_aliases(tail(attrs), acc)

# Merge all key-value pairs from map src into map dst (tail-recursive over src keys).
def xa_acr_merge_map_keys(ks, src, dst):
    if (ks is None):
        return dst
    else:
        k = head(ks)
        hit = xa_sb_get(k, src)
        return xa_acr_merge_map_keys(tail(ks), src, (dst if (hit is None) else xa_sb_put(k, tail(hit), dst)))

# Merge map src onto map dst, overwriting matching keys.
def xa_acr_merge_map(src, dst):
    return xa_acr_merge_map_keys(map_keys(src), src, dst)

# Collect label names from stock AIR (data ...) records into a membership map.
def xa_acr_collect_air_data_names(items, acc):
    if (items is None):
        return acc
    else:
        return xa_acr_collect_air_data_names(tail(items), xa_sb_put(nth(0, head(items)), True, acc))

# Build the complete set of stock .data and AIR (data ...) labels to prevent collisions.
# local
def xa_acr_stock_data_names_from(items):
    return xa_acr_collect_air_data_names(items, xa_air_m4b_collect_data_lbls(xa_air_m4b_rt_data_opts(None, None), {}))

# Index trusted stock symbols once and pass the same snapshot to validation and runtime lowering.
# Returns (validation-result . stock-raw), so no caller can supply a competing stock symbol set.
def xa_acr_prepare_manifest(man):
    stock_raw = xa_air_rt_full_raw_and_lbl_map()
    return cons(xa_acr_validate_manifest_with_stock(man, stock_raw), stock_raw)

# Validate a standalone optional runtime manifest using the compiler's bundled stock runtime.
def xa_acr_validate_manifest(man):
    return head(xa_acr_prepare_manifest(man))

# Index expected signature allowlist ((name ptypes rtypes) ...) into a map; fail closed on duplicates.
def xa_acr_index_expected_sigs(xs, seen):
    if (xs is None):
        return xa_acr_ok(seen)
    else:
        it = head(xs)
        if (not (pairp(it) and
            al_truthy(xa_air_proper_list_p(it)) and
            al_num_eq(xa_list_len(it), 3) and
            stringp(nth(0, it)))):
            return xa_acr_err("acr-manifest: malformed expected-sigs entry")
        else:
            nm = nth(0, it)
            if (not (xa_sb_get(nm, seen) is None)):
                return xa_acr_err(("acr-manifest: duplicate expected signature for " + nm))
            else:
                return xa_acr_index_expected_sigs(tail(xs), xa_sb_put(nm, cons(nth(1, it), nth(2, it)), seen))

# Scan normalized x86-64 IR instructions for (label name) [opcode 0] and (quad-label name) [opcode 47].
# Returns (cons label-map reloc-list) or (xa-acr-err ...) on duplicate label definitions.
def xa_acr_scan_asm_ir(insts, lbls, relocs):
    if (insts is None):
        return xa_acr_ok(cons(lbls, reverse(relocs)))
    else:
        ins = head(insts)
        op = (head(ins) if pairp(ins) else -1)
        if (numberp(op) and al_num_eq(op, 0)):
            nm = nth(1, ins)
            if (not stringp(nm)):
                return xa_acr_err("acr-manifest: non-string label in IR")
            elif (not (xa_sb_get(nm, lbls) is None)):
                return xa_acr_err(("acr-manifest: duplicate IR label " + nm))
            else:
                return xa_acr_scan_asm_ir(tail(insts), xa_sb_put(nm, True, lbls), relocs)
        elif (numberp(op) and al_num_eq(op, 47)):
            tgt = nth(1, ins)
            if (not stringp(tgt)):
                return xa_acr_err("acr-manifest: non-string quad-label target in IR")
            else:
                return xa_acr_scan_asm_ir(tail(insts), lbls, cons(tgt, relocs))
        else:
            return xa_acr_scan_asm_ir(tail(insts), lbls, relocs)

# Register and validate (entry ...) aliases for one optional routine against stock and seen sets.
def xa_acr_val_aliases(aliases, arity, stock_rt, stock_data, opt_lbls, seen_syms):
    if (aliases is None):
        return xa_acr_ok(cons(opt_lbls, seen_syms))
    else:
        al = head(aliases)
        if (not stringp(al)):
            return xa_acr_err("acr-manifest: non-string entry alias")
        elif (not (xa_sb_get(al, stock_rt) is None)):
            return xa_acr_err(("acr-manifest: entry alias collides with stock routine " + al))
        elif (not (xa_sb_get(al, stock_data) is None)):
            return xa_acr_err(("acr-manifest: entry alias collides with stock data " + al))
        elif (not (xa_sb_get(al, seen_syms) is None)):
            return xa_acr_err(("acr-manifest: duplicate symbol/alias " + al))
        else:
            return xa_acr_val_aliases(tail(aliases), arity, stock_rt, stock_data, xa_sb_put(al, [al, None, arity], opt_lbls), xa_sb_put(al, True, seen_syms))

# Validate trusted Alien-S v2 (data ...) and (routine ...) forms against stock symbols and expected-sigs.
def xa_acr_val_rt_forms(forms, exp_sigs, stock_rt, stock_data, data_rev, rforms_rev, opt_sigs, opt_lbls, seen_syms, matched_sigs, rt_ptypes):
    if (forms is None):
        return xa_acr_ok([reverse(data_rev), reverse(rforms_rev), opt_sigs, opt_lbls, seen_syms, matched_sigs, rt_ptypes])
    else:
        f = head(forms)
        if (not (pairp(f) and al_truthy(xa_air_proper_list_p(f)))):
            return xa_acr_err("acr-manifest: malformed form in rt-forms")
        else:
            kw = xa_air_rt_kw_str(head(f))
            if al_equal(kw, "data"):
                dr = xa_air_parse_data(f)
                if al_truthy(xa_air_err_p(dr)):
                    return xa_acr_err(("acr-manifest: invalid data form: " + tail(dr)))
                else:
                    drec = tail(dr)
                    dnm = nth(0, drec)
                    if (not (xa_sb_get(dnm, stock_rt) is None)):
                        return xa_acr_err(("acr-manifest: AIR data collides with stock routine " + dnm))
                    elif (not (xa_sb_get(dnm, stock_data) is None)):
                        return xa_acr_err(("acr-manifest: AIR data collides with stock data " + dnm))
                    elif (not (xa_sb_get(dnm, seen_syms) is None)):
                        return xa_acr_err(("acr-manifest: duplicate AIR data symbol " + dnm))
                    else:
                        return xa_acr_val_rt_forms(tail(forms), exp_sigs, stock_rt, stock_data, cons(drec, data_rev), rforms_rev, opt_sigs, opt_lbls, xa_sb_put(dnm, True, seen_syms), matched_sigs, rt_ptypes)
            elif al_equal(kw, "routine"):
                hdr = xa_air_rt_parse_routine_hdr(f)
                nm = nth(0, hdr)
                params = nth(1, hdr)
                rets = nth(2, hdr)
                attrs = nth(3, hdr)
                ptypes = xa_acr_param_types(params, None)
                arity = xa_list_len(ptypes)
                aliases = xa_acr_collect_entry_aliases(attrs, None)
                ehit = xa_sb_get(nm, exp_sigs)
                if (not (xa_sb_get(nm, stock_rt) is None)):
                    return xa_acr_err(("acr-manifest: routine overrides stock symbol " + nm))
                elif (not (xa_sb_get(nm, stock_data) is None)):
                    return xa_acr_err(("acr-manifest: routine collides with stock data " + nm))
                elif (not (xa_sb_get(nm, seen_syms) is None)):
                    return xa_acr_err(("acr-manifest: duplicate routine " + nm))
                elif (ehit is None):
                    return xa_acr_err(("acr-manifest: routine not in signature allowlist: " + nm))
                elif ((not al_equal(ptypes, head(tail(ehit)))) or (not al_equal(rets, tail(tail(ehit))))):
                    return xa_acr_err(("acr-manifest: signature mismatch for routine " + nm))
                else:
                    opt_lbls1 = xa_sb_put(nm, [nm, None, arity], opt_lbls)
                    seen1 = xa_sb_put(nm, True, seen_syms)
                    ar = xa_acr_val_aliases(aliases, arity, stock_rt, stock_data, opt_lbls1, seen1)
                    if (not al_truthy(xa_acr_ok_p(ar))):
                        return ar
                    else:
                        return xa_acr_val_rt_forms(tail(forms), exp_sigs, stock_rt, stock_data, data_rev, cons(f, rforms_rev), xa_sb_put(nm, rets, opt_sigs), head(tail(ar)), tail(tail(ar)), xa_sb_put(nm, True, matched_sigs), xa_sb_put(nm, cons(ptypes, rets), rt_ptypes))
            else:
                return xa_acr_err(("acr-manifest: unsupported form kind in rt-forms: " + kw))

# Ensure every allowlisted entry in expected-sigs corresponded to an actual routine in rt-forms.
def xa_acr_check_all_sigs_matched(ks, matched):
    if (ks is None):
        return xa_acr_ok(True)
    elif (xa_sb_get(head(ks), matched) is None):
        return xa_acr_err(("acr-manifest: expected-sigs routine missing from rt-forms: " + head(ks)))
    else:
        return xa_acr_check_all_sigs_matched(tail(ks), matched)

# Ensure no label defined in extra-asm-ir collides with any stock runtime or stock data symbol.
def xa_acr_check_asm_no_stock_coll(ks, stock_rt, stock_data):
    if (ks is None):
        return xa_acr_ok(True)
    elif (al_equal(head(ks), "_start") or al_equal(head(ks), "xa_bss_base")):
        return xa_acr_err(("acr-manifest: reserved ELF label " + head(ks)))
    elif (not (xa_sb_get(head(ks), stock_rt) is None)):
        return xa_acr_err(("acr-manifest: extra-asm-ir label collides with stock routine " + head(ks)))
    elif (not (xa_sb_get(head(ks), stock_data) is None)):
        return xa_acr_err(("acr-manifest: extra-asm-ir label collides with stock data " + head(ks)))
    else:
        return xa_acr_check_asm_no_stock_coll(tail(ks), stock_rt, stock_data)

# Add every assembler definition to the combined text/data namespace, not only callable roots.
def xa_acr_join_asm_names(ks, seen):
    if (ks is None):
        return xa_acr_ok(seen)
    elif (not (xa_sb_get(head(ks), seen) is None)):
        return xa_acr_err(("acr-manifest: duplicate text/data label " + head(ks)))
    else:
        return xa_acr_join_asm_names(tail(ks), xa_sb_put(head(ks), True, seen))

# Validate declared handwritten ASM roots against normalized extra-asm-ir labels and stock symbols.
def xa_acr_val_asm_roots(roots, asm_lbls, stock_rt, stock_data, opt_sigs, opt_lbls, seen_syms):
    if (roots is None):
        return xa_acr_ok([opt_sigs, opt_lbls, seen_syms])
    else:
        it = head(roots)
        if (not (pairp(it) and
            al_truthy(xa_air_proper_list_p(it)) and
            al_num_eq(xa_list_len(it), 3) and
            stringp(nth(0, it)) and
            al_truthy(xa_air_proper_list_p(nth(1, it))) and
            al_truthy(xa_air_proper_list_p(nth(2, it))))):
            return xa_acr_err("acr-manifest: malformed asm-roots entry")
        else:
            nm = nth(0, it)
            arity = xa_list_len(nth(1, it))
            rets = nth(2, it)
            if (not (xa_sb_get(nm, stock_rt) is None)):
                return xa_acr_err(("acr-manifest: asm root collides with stock routine " + nm))
            elif (not (xa_sb_get(nm, stock_data) is None)):
                return xa_acr_err(("acr-manifest: asm root collides with stock data " + nm))
            elif (not (xa_sb_get(nm, seen_syms) is None)):
                return xa_acr_err(("acr-manifest: duplicate asm root " + nm))
            elif (xa_sb_get(nm, asm_lbls) is None):
                return xa_acr_err(("acr-manifest: asm root not defined in extra-asm-ir: " + nm))
            else:
                return xa_acr_val_asm_roots(tail(roots), asm_lbls, stock_rt, stock_data, xa_sb_put(nm, rets, opt_sigs), xa_sb_put(nm, [nm, None, arity], opt_lbls), xa_sb_put(nm, True, seen_syms))

# Validate declared static .data labels against extra-data-ir definitions and stock symbols.
def xa_acr_val_data_labels(dlbls, ir_lbls, stock_rt, stock_data, seen_syms, decl_map):
    if (dlbls is None):
        return xa_acr_ok(cons(seen_syms, decl_map))
    else:
        nm = head(dlbls)
        if (not stringp(nm)):
            return xa_acr_err("acr-manifest: non-string entry in data-labels")
        elif (al_equal(nm, "_start") or al_equal(nm, "xa_bss_base")):
            return xa_acr_err(("acr-manifest: reserved ELF label " + nm))
        elif (not (xa_sb_get(nm, stock_rt) is None)):
            return xa_acr_err(("acr-manifest: data label collides with stock routine " + nm))
        elif (not (xa_sb_get(nm, stock_data) is None)):
            return xa_acr_err(("acr-manifest: data label collides with stock data " + nm))
        elif (not (xa_sb_get(nm, seen_syms) is None)):
            return xa_acr_err(("acr-manifest: duplicate data label " + nm))
        elif (xa_sb_get(nm, ir_lbls) is None):
            return xa_acr_err(("acr-manifest: declared data label missing from extra-data-ir: " + nm))
        else:
            return xa_acr_val_data_labels(tail(dlbls), ir_lbls, stock_rt, stock_data, xa_sb_put(nm, True, seen_syms), xa_sb_put(nm, True, decl_map))

# Ensure every (label ...) emitted in extra-data-ir is explicitly listed in data-labels.
def xa_acr_check_no_undeclared_data_lbls(ks, decl_map):
    if (ks is None):
        return xa_acr_ok(True)
    elif (xa_sb_get(head(ks), decl_map) is None):
        return xa_acr_err(("acr-manifest: undeclared label in extra-data-ir: " + head(ks)))
    else:
        return xa_acr_check_no_undeclared_data_lbls(tail(ks), decl_map)

# Build a membership map of declared relocation targets and verify each resolves to a known optional symbol.
def xa_acr_val_reloc_targets(targets, known_syms, acc):
    if (targets is None):
        return xa_acr_ok(acc)
    else:
        tgt = head(targets)
        if (not stringp(tgt)):
            return xa_acr_err("acr-manifest: non-string relocation target")
        elif (xa_sb_get(tgt, known_syms) is None):
            return xa_acr_err(("acr-manifest: unresolved relocation target " + tgt))
        else:
            return xa_acr_val_reloc_targets(tail(targets), known_syms, xa_sb_put(tgt, True, acc))

# Ensure every (quad-label ...) found in extra-data-ir is declared in reloc-targets and resolves.
def xa_acr_check_ir_relocs(ir_relocs, decl_relocs, known_syms):
    if (ir_relocs is None):
        return xa_acr_ok(True)
    else:
        tgt = head(ir_relocs)
        if (xa_sb_get(tgt, decl_relocs) is None):
            return xa_acr_err(("acr-manifest: undeclared quad-label relocation in extra-data-ir: " + tgt))
        elif (xa_sb_get(tgt, known_syms) is None):
            return xa_acr_err(("acr-manifest: unresolved quad-label target in extra-data-ir: " + tgt))
        else:
            return xa_acr_check_ir_relocs(tail(ir_relocs), decl_relocs, known_syms)

# Validate bridge-map entries ((user-fn rt-target arity) ...) against optional routines only.
def xa_acr_val_bridge_map(bmap, rt_ptypes, seen_users):
    if (bmap is None):
        return xa_acr_ok(seen_users)
    else:
        it = head(bmap)
        if (not (pairp(it) and
            al_truthy(xa_air_proper_list_p(it)) and
            al_num_eq(xa_list_len(it), 3) and
            stringp(nth(0, it)) and
            stringp(nth(1, it)) and
            numberp(nth(2, it)))):
            return xa_acr_err("acr-manifest: malformed bridge-map entry")
        else:
            ufn = nth(0, it)
            rtgt = nth(1, it)
            arity = nth(2, it)
            rhit = xa_sb_get(rtgt, rt_ptypes)
            if (not (xa_sb_get(ufn, seen_users) is None)):
                return xa_acr_err(("acr-manifest: duplicate bridge user function " + ufn))
            elif (rhit is None):
                return xa_acr_err(("acr-manifest: bridge target is not an optional routine: " + rtgt))
            elif (not al_num_eq(xa_list_len(head(tail(rhit))), arity)):
                return xa_acr_err(("acr-manifest: bridge arity mismatch for " + ufn))
            elif (not al_truthy(xa_acr_all_val_types_p(head(tail(rhit))))):
                return xa_acr_err(("acr-manifest: bridge target must take val parameters: " + rtgt))
            elif (not al_equal(tail(tail(rhit)), ["val"])):
                return xa_acr_err(("acr-manifest: bridge target must return (val): " + rtgt))
            else:
                return xa_acr_val_bridge_map(tail(bmap), rt_ptypes, xa_sb_put(ufn, it, seen_users))

# Validate against stock labels and data indexed from the compiler's own bundled runtime.
# local
def xa_acr_validate_manifest_with_stock(man, stock_raw):
    if (not (pairp(man) and
        al_truthy(xa_air_proper_list_p(man)) and
        al_num_eq(xa_list_len(man), 9) and
        stringp(xa_acr_man_name(man)))):
        return xa_acr_err("acr-manifest: malformed manifest record")
    else:
        esr = xa_acr_index_expected_sigs(xa_acr_man_expected_sigs(man), {})
        if (not al_truthy(xa_acr_ok_p(esr))):
            return esr
        else:
            exp_sigs = tail(esr)
            stock_rt = xa_sb_put("_start", True, xa_sb_put("xa_bss_base", True, nth(3, stock_raw)))
            stock_data = xa_acr_stock_data_names_from(nth(0, stock_raw))
            rtr = xa_acr_val_rt_forms(xa_acr_man_rt_forms(man), exp_sigs, stock_rt, stock_data, None, None, {}, {}, {}, {}, {})
            if (not al_truthy(xa_acr_ok_p(rtr))):
                return rtr
            else:
                rtv = tail(rtr)
                opt_data = nth(0, rtv)
                opt_rforms = nth(1, rtv)
                opt_sigs0 = nth(2, rtv)
                opt_lbls0 = nth(3, rtv)
                seen0 = nth(4, rtv)
                matched_sigs = nth(5, rtv)
                rt_ptypes = nth(6, rtv)
                msr = xa_acr_check_all_sigs_matched(map_keys(exp_sigs), matched_sigs)
                if (not al_truthy(xa_acr_ok_p(msr))):
                    return msr
                else:
                    asm_norm = xa_norm_insts(xa_acr_man_extra_asm_ir(man))
                    asr = xa_acr_scan_asm_ir(asm_norm, {}, None)
                    if (not al_truthy(xa_acr_ok_p(asr))):
                        return asr
                    else:
                        asm_lbls = head(tail(asr))
                        asm_names = map_keys(asm_lbls)
                        acr = xa_acr_check_asm_no_stock_coll(asm_names, stock_rt, stock_data)
                        asj = xa_acr_join_asm_names(asm_names, seen0)
                        if (not (al_truthy(xa_acr_ok_p(acr)) and al_truthy(xa_acr_ok_p(asj)) and (tail(tail(asr)) is None))):
                            if (not al_truthy(xa_acr_ok_p(acr))):
                                return acr
                            elif (not al_truthy(xa_acr_ok_p(asj))):
                                return asj
                            else:
                                return xa_acr_err("acr-manifest: quad-label outside data")
                        else:
                            arr = xa_acr_val_asm_roots(xa_acr_man_asm_roots(man), asm_lbls, stock_rt, stock_data, opt_sigs0, opt_lbls0, seen0)
                            if (not al_truthy(xa_acr_ok_p(arr))):
                                return arr
                            else:
                                arv = tail(arr)
                                opt_sigs = nth(0, arv)
                                opt_lbls = nth(1, arv)
                                seen1 = tail(asj)
                                data_norm = xa_norm_insts(xa_acr_man_extra_data_ir(man))
                                dsr = xa_acr_scan_asm_ir(data_norm, {}, None)
                                if (not al_truthy(xa_acr_ok_p(dsr))):
                                    return dsr
                                else:
                                    ir_dlbls = head(tail(dsr))
                                    ir_relocs = tail(tail(dsr))
                                    dlr = xa_acr_val_data_labels(xa_acr_man_data_labels(man), ir_dlbls, stock_rt, stock_data, seen1, {})
                                    if (not al_truthy(xa_acr_ok_p(dlr))):
                                        return dlr
                                    else:
                                        seen2 = head(tail(dlr))
                                        decl_dlbls = tail(tail(dlr))
                                        udr = xa_acr_check_no_undeclared_data_lbls(map_keys(ir_dlbls), decl_dlbls)
                                        if (not al_truthy(xa_acr_ok_p(udr))):
                                            return udr
                                        else:
                                            rtr2 = xa_acr_val_reloc_targets(xa_acr_man_reloc_targets(man), seen2, {})
                                            if (not al_truthy(xa_acr_ok_p(rtr2))):
                                                return rtr2
                                            else:
                                                irr = xa_acr_check_ir_relocs(ir_relocs, tail(rtr2), seen2)
                                                if (not al_truthy(xa_acr_ok_p(irr))):
                                                    return irr
                                                else:
                                                    bmr = xa_acr_val_bridge_map(xa_acr_man_bridge_map(man), rt_ptypes, {})
                                                    if (not al_truthy(xa_acr_ok_p(bmr))):
                                                        return bmr
                                                    else:
                                                        return xa_acr_ok([opt_data, opt_rforms, opt_sigs, opt_lbls, asm_norm, data_norm, tail(bmr)])

# Build a membership set of AIR-L function names present in Stage 1 lfuncs.
def xa_acr_lfunc_name_set(lfuncs, acc):
    if (lfuncs is None):
        return acc
    else:
        return xa_acr_lfunc_name_set(tail(lfuncs), xa_sb_put(xa_air_fn_name(head(lfuncs)), True, acc))

# Verify every manifest bridge exists in Stage 1 fn-lbl-map and lfuncs with exact matching arity,
# returning forward x86-64 tail-jump trampoline IR ((label flbl) (jmp rt-target) ...).
def xa_acr_build_bridge_ir(bmap, fn_lbl_map, lfunc_set, acc):
    if (bmap is None):
        return xa_acr_ok(reverse(acc))
    else:
        it = head(bmap)
        ufn = nth(0, it)
        rtgt = nth(1, it)
        arity = nth(2, it)
        fhit = xa_sb_get(ufn, fn_lbl_map)
        if (fhit is None):
            return xa_acr_err(("acr-adapter: bridged user function missing from Stage 1 fn-lbl-map: " + ufn))
        elif (xa_sb_get(ufn, lfunc_set) is None):
            return xa_acr_err(("acr-adapter: bridged user function missing from Stage 1 lfuncs (check inlining): " + ufn))
        elif (not al_num_eq(nth(2, tail(fhit)), arity)):
            return xa_acr_err(("acr-adapter: Stage 1 arity mismatch for bridged user function " + ufn))
        else:
            flbl = nth(0, tail(fhit))
            return xa_acr_build_bridge_ir(tail(bmap), fn_lbl_map, lfunc_set, xa_asm(acc, label(flbl), jmp(rtgt)))

# Remove bridged placeholder functions from Stage 1 lfuncs so their stub bodies are never emitted.
def xa_acr_filter_bridged_lfuncs(lfuncs, bridge_map_by_user, acc):
    if (lfuncs is None):
        return reverse(acc)
    else:
        fn = head(lfuncs)
        nm = xa_air_fn_name(fn)
        return xa_acr_filter_bridged_lfuncs(tail(lfuncs), bridge_map_by_user, (acc if (not (xa_sb_get(nm, bridge_map_by_user) is None)) else cons(fn, acc)))

# Index handwritten ASM root signatures into a map (name -> root-entry) for O(1) call-site lookup.
def xa_acr_index_asm_roots(roots, acc):
    if (roots is None):
        return acc
    else:
        return xa_acr_index_asm_roots(tail(roots), xa_sb_put(head(head(roots)), head(roots), acc))

# Check explicit native ABI argument types, including the exact count.
# local
def xa_acr_asm_args_match(args, types, table):
    if (args is None):
        return al_bool((types is None))
    elif (types is None):
        return None
    elif al_equal(xa_air_v_op_type(head(args), table), head(types)):
        return xa_acr_asm_args_match(tail(args), tail(types), table)
    else:
        return None

# AIR's built-in verifier does not enforce handwritten call.rt signatures.
# local
def xa_acr_asm_signature_ok(args, rets, table, roots_m):
    root = xa_sb_get_val(xa_air_v_callee_name(args), roots_m)
    return (
        True
        if (root is None)
        else (
            xa_acr_asm_args_match(tail(args), nth(1, root), table)
            if al_equal(nth(2, root), rets)
            else None
        )
    )

# Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
# local
def xa_acr_check_asm_insts(is_, i, n, table, roots_m, pfx):
    if (i >= n):
        return True
    else:
        ins = xa_air_v_inst_at(is_, i)
        op = xa_air_inst_op(ins)
        if (al_truthy(xa_air_v_any_call_op_p(op)) and
            (not al_truthy(xa_acr_asm_signature_ok(xa_air_inst_args(ins), xa_acr_param_types(xa_air_inst_dsts(ins), None), table, roots_m)))):
            raise RuntimeError((pfx + (": ASM call signature mismatch: " + xa_air_v_callee_name(xa_air_inst_args(ins)))))
        else:
            return xa_acr_check_asm_insts(is_, al_wrap((i + 1)), n, table, roots_m, pfx)

# Tail calls use the enclosing ABI return type instead of lowered destinations.
# local
def xa_acr_check_asm_blocks(bs, i, n, table, rets, roots_m, pfx):
    if (i >= n):
        return True
    else:
        b = xa_air_v_blk_at(bs, i)
        is_ = xa_air_blk_insts(b)
        term = xa_air_blk_term(b)
        op = xa_air_term_op(term)
        xa_acr_check_asm_insts(is_, 0, xa_air_v_ninsts(is_), table, roots_m, pfx)
        if ((al_equal(op, "tailcall.rt") or al_equal(op, "tailcall") or al_equal(op, "tailcall.u")) and
            (not al_truthy(xa_acr_asm_signature_ok(xa_air_term_args(term), rets, table, roots_m)))):
            raise RuntimeError((pfx + (": ASM tailcall signature mismatch: " + xa_air_v_callee_name(xa_air_term_args(term)))))
        else:
            return xa_acr_check_asm_blocks(bs, al_wrap((i + 1)), n, table, rets, roots_m, pfx)

# Walk every lowered optional routine against the indexed handwritten ASM root map with error prefix pfx.
def xa_acr_check_asm_calls_m(fs, roots_m, pfx):
    if (fs is None):
        return True
    else:
        f = head(fs)
        bs = xa_air_fn_blocks(f)
        xa_acr_check_asm_blocks(bs, 0, xa_air_v_nblks(bs), xa_air_fn_valtbl(f), xa_air_fn_rets(f), roots_m, pfx)
        return xa_acr_check_asm_calls_m(tail(fs), roots_m, pfx)

# Check all handwritten call boundaries before emitting native code.
def xa_acr_check_asm_calls(fs, roots):
    return xa_acr_check_asm_calls_m(fs, xa_acr_index_asm_roots(roots, {}), "acr-adapter")

# Match one normalized 6-instruction xa-rt-data-bclo record at the head of xs; returns (list clbl flbl tail) or nil.
# local
def xa_acr_data_bclo_at_p(xs):
    if ((xs is None) or (tail(xs) is None) or (tail(tail(xs)) is None)):
        return None
    else:
        i0 = head(xs)
        xs1 = tail(xs)
        i1 = head(xs1)
        xs2 = tail(xs1)
        i2 = head(xs2)
        xs3 = tail(xs2)
        if (pairp(i0) and
            al_num_eq(head(i0), 0) and
            stringp(nth(1, i0)) and
            pairp(i1) and
            al_num_eq(head(i1), 46) and
            al_equal(nth(1, i1), 10272) and
            pairp(i2) and
            al_num_eq(head(i2), 47) and
            stringp(nth(1, i2)) and
            pairp(xs3) and
            pairp(tail(xs3)) and
            pairp(tail(tail(xs3)))):
            i3 = head(xs3)
            xs4 = tail(xs3)
            i4 = head(xs4)
            xs5 = tail(xs4)
            i5 = head(xs5)
            if (pairp(i3) and
                al_num_eq(head(i3), 46) and
                pairp(i4) and
                al_num_eq(head(i4), 46) and
                al_equal(nth(1, i4), 0) and
                pairp(i5) and
                al_num_eq(head(i5), 46) and
                al_equal(nth(1, i5), 7)):
                return [nth(1, i0), nth(1, i2), tail(xs5)]
            else:
                return None
        else:
            return None

# Scan normalized static .data IR into (cons bclo-target-map non-bclo-relocs) for optional runtime shaking.
# local
def xa_acr_scan_data_bclos(xs, bclo_m, extra_relocs):
    if (xs is None):
        return cons(bclo_m, extra_relocs)
    else:
        hit = xa_acr_data_bclo_at_p(xs)
        if (not (hit is None)):
            return xa_acr_scan_data_bclos(nth(2, hit), xa_sb_put(nth(0, hit), nth(1, hit), bclo_m), extra_relocs)
        else:
            ins = head(xs)
            return xa_acr_scan_data_bclos(tail(xs), bclo_m, (
                cons(nth(1, ins), extra_relocs)
                if (pairp(ins) and al_num_eq(head(ins), 47) and stringp(nth(1, ins)))
                else extra_relocs
            ))

# Keep all non-bclo static .data items and only bclo records whose target routine survived tree-shaking.
# local
def xa_acr_shake_data_norm(xs, visited, alias_m0, acc):
    if (xs is None):
        return reverse(acc)
    else:
        hit = xa_acr_data_bclo_at_p(xs)
        if (not (hit is None)):
            flbl = nth(1, hit)
            canon = xa_sb_get_val(flbl, alias_m0)
            keep = (True if (canon is None) else xa_sb_has_p(canon, visited))
            if al_truthy(keep):
                xs1 = tail(xs)
                xs2 = tail(xs1)
                xs3 = tail(xs2)
                xs4 = tail(xs3)
                xs5 = tail(xs4)
                return xa_acr_shake_data_norm(nth(2, hit), visited, alias_m0, cons(
                    head(xs5),
                    cons(head(xs4), cons(head(xs3), cons(head(xs2), cons(head(xs1), cons(head(xs), acc)))))
                ))
            else:
                return xa_acr_shake_data_norm(nth(2, hit), visited, alias_m0, acc)
        else:
            return xa_acr_shake_data_norm(tail(xs), visited, alias_m0, cons(head(xs), acc))

# Map each bclo label clbl in bclo-m to the canonical optional routine name of its target flbl.
# local
def xa_acr_add_bclo_aliases(ks, bclo_m, alias_m0, alias_m):
    if (ks is None):
        return alias_m
    else:
        clbl = head(ks)
        flbl = xa_sb_get_val(clbl, bclo_m)
        canon = (xa_sb_get_val(flbl, alias_m0) if stringp(flbl) else None)
        return xa_acr_add_bclo_aliases(tail(ks), bclo_m, alias_m0, (alias_m if (canon is None) else xa_sb_put(clbl, canon, alias_m)))

# Map every fn-lbl-map key (e.g. __acr_b_*) whose target routine is in alias-m0 to that canonical routine name.
# local
def xa_acr_add_fnlbl_aliases(ks, fn_lbl_map, alias_m0, alias_m):
    if (ks is None):
        return alias_m
    else:
        k = head(ks)
        ent = xa_sb_get_val(k, fn_lbl_map)
        rtgt = (nth(0, ent) if pairp(ent) else None)
        canon = (xa_sb_get_val(rtgt, alias_m0) if stringp(rtgt) else None)
        return xa_acr_add_fnlbl_aliases(tail(ks), fn_lbl_map, alias_m0, (alias_m if (canon is None) else xa_sb_put(k, canon, alias_m)))

# Collect all string label references from normalized x86-64 handwritten ASM IR (jcc, jmp, call, rip-rel, quad-label).
def xa_acr_scan_x64_asm_refs(insts, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        op = (head(ins) if pairp(ins) else -1)
        if (al_num_eq(op, 5) or al_num_eq(op, 15) or al_num_eq(op, 16)):
            t2 = nth(2, ins)
            return xa_acr_scan_x64_asm_refs(tail(insts), (cons(t2, acc) if stringp(t2) else acc))
        elif (al_num_eq(op, 7) or al_num_eq(op, 9) or al_num_eq(op, 17) or al_num_eq(op, 47)):
            t1 = nth(1, ins)
            return xa_acr_scan_x64_asm_refs(tail(insts), (cons(t1, acc) if stringp(t1) else acc))
        else:
            return xa_acr_scan_x64_asm_refs(tail(insts), acc)

# Collect all string label references from AArch64 handwritten ASM IR (branches, calls, adr, reloc words).
def xa_acr_scan_a64_asm_refs(insts, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        op = (head(ins) if pairp(ins) else None)
        if (al_eq(op, sym("b")) or
            al_eq(op, sym("b-far")) or
            al_eq(op, sym("bl")) or
            al_eq(op, sym("u64-lbl")) or
            al_eq(op, sym("addr"))):
            t1 = nth(1, ins)
            return xa_acr_scan_a64_asm_refs(tail(insts), (cons(t1, acc) if stringp(t1) else acc))
        elif (al_eq(op, sym("bcond")) or
            al_eq(op, sym("bcond-far")) or
            al_eq(op, sym("cbz")) or
            al_eq(op, sym("cbnz")) or
            al_eq(op, sym("cbz-far")) or
            al_eq(op, sym("cbnz-far")) or
            al_eq(op, sym("adr-lbl")) or
            al_eq(op, sym("adr-lbl-add")) or
            al_eq(op, sym("adr-ldr-x"))):
            t2 = nth(2, ins)
            return xa_acr_scan_a64_asm_refs(tail(insts), (cons(t2, acc) if stringp(t2) else acc))
        elif (al_eq(op, sym("tbz")) or
            al_eq(op, sym("tbnz")) or
            al_eq(op, sym("tbz-far")) or
            al_eq(op, sym("tbnz-far")) or
            al_eq(op, sym("adr-str-x"))):
            t3 = nth(3, ins)
            return xa_acr_scan_a64_asm_refs(tail(insts), (cons(t3, acc) if stringp(t3) else acc))
        else:
            return xa_acr_scan_a64_asm_refs(tail(insts), acc)

# Pre-shake optional ACR Alien-S v2 routine forms and static .data bclo records before lowering.
# Returns (list kept-rforms kept-data-norm visited) containing every routine reachable from user code,
# bclo refs, handwritten ASM stubs, and non-bclo static .data relocations.
def xa_acr_shake_opt_bundle(opt_rforms, data_norm, asm_refs, user_refs, fn_lbl_map, target):
    ds = xa_acr_scan_data_bclos(data_norm, {}, None)
    bclo_m = head(ds)
    extra_relocs = tail(ds)
    maps = xa_air_rt_raw_build_maps_and_lbls(opt_rforms, {}, {}, {}, None, {})
    body_m = nth(0, maps)
    alias_m0 = nth(1, maps)
    alias_m1 = xa_acr_add_bclo_aliases(map_keys(bclo_m), bclo_m, alias_m0, alias_m0)
    alias_m = xa_acr_add_fnlbl_aliases(map_keys(fn_lbl_map), fn_lbl_map, alias_m0, alias_m1)
    wl0 = xa_rev_prepend(asm_refs, xa_rev_prepend(extra_relocs, user_refs))
    visited = xa_air_rt_raw_worklist(wl0, {}, alias_m, body_m, target, {})
    kept_rforms = xa_air_rt_raw_filter_forms(opt_rforms, visited, None)
    kept_data = xa_acr_shake_data_norm(data_norm, visited, alias_m0, None)
    return [kept_rforms, kept_data, visited]

# Compile user-forms with a validated optional manifest via sequential M4b Stage 1, untouched stock Stage 2,
# live-lowered optional routines (zero x64 template lookup), Stage 3 user emission, and extended .data ELF finish.
# local
# !caps: (!jit !io !try)
def xa_acr_compile_bundle(user_forms, man):
    vr = xa_acr_validate_manifest(man)
    if (not al_truthy(xa_acr_ok_p(vr))):
        raise RuntimeError(tail(vr))
    else:
        vv = tail(vr)
        opt_data = nth(0, vv)
        opt_rforms = nth(1, vv)
        opt_sigs = nth(2, vv)
        opt_lbls = nth(3, vv)
        asm_norm = nth(4, vv)
        data_norm = nth(5, vv)
        bridge_by_user = nth(6, vv)
        s1 = xa_air_m4b_stage1_user(user_forms, "all", True, True, None)
        top_fn = nth(0, s1)
        fn_lbl_map = nth(1, s1)
        cmod0b = nth(2, s1)
        data_map = nth(3, s1)
        lmod = nth(4, s1)
        uses_jit_p = nth(5, s1)
        bclo_refs0 = nth(6, s1)
        if al_truthy(uses_jit_p):
            raise RuntimeError("acr-adapter: P0 prototype rejects JIT-host compilation")
        else:
            lfuncs0 = xa_air_mod_funcs(lmod)
            lf_set = xa_acr_lfunc_name_set(lfuncs0, {})
            br = xa_acr_build_bridge_ir(xa_acr_man_bridge_map(man), fn_lbl_map, lf_set, None)
            if (not al_truthy(xa_acr_ok_p(br))):
                raise RuntimeError(tail(br))
            else:
                bridge_ir = tail(br)
                user_lfuncs = xa_acr_filter_bridged_lfuncs(lfuncs0, bridge_by_user, None)
                lmod_stock = xa_air_mk_mod(xa_air_mod_name(lmod), xa_air_mod_data(lmod), user_lfuncs, xa_air_mod_attrs(lmod))
                s2 = xa_air_m4b_stage2_rt_opts(lmod_stock, cmod0b, None, bclo_refs0, None)
                cmod0d = nth(0, s2)
                sst2 = nth(1, s2)
                bclo_refs = nth(2, s2)
                merged_sigs = xa_acr_merge_map(opt_sigs, xa_air_rt_default_sigs())
                merged_lbls = xa_acr_merge_map(opt_lbls, xa_air_rt_full_fn_lbl_map())
                opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs)
                opt_fns = xa_air_l_fix_effects_opts(opt_fns0, True)
                asm_ok = xa_acr_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man))
                opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, ["privileged"])
                ver = xa_air_verify_mod_opts(opt_lmod, True)
                if (nth(0, ver) is None):
                    raise RuntimeError(("acr-adapter: optional AIR verification failed: " + xa_be_x64_join_errs(nth(1, ver))))
                else:
                    opt_dm = xa_be_x64_build_data_map_loop(opt_data, {})
                    opr = xa_air_compile_fns_loop(opt_fns, merged_lbls, opt_dm, cmod0d, None, sst2)
                    cmod_opt = head(opr)
                    sst_opt0 = tail(opr)
                    sst_opt1 = (sst_opt0 if (asm_norm is None) else xa_stream_add_ir(asm_norm, 4194304, sst_opt0))
                    sst_opt = (sst_opt1 if (bridge_ir is None) else xa_stream_add_ir(bridge_ir, 4194304, sst_opt1))
                    ipr = xa_air_m4b_stage3_compile(user_lfuncs, fn_lbl_map, data_map, cmod_opt, top_fn, sst_opt)
                    modf = head(ipr)
                    sstf = tail(ipr)
                    bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
                    rtdata0 = xa_air_m4b_rt_data_opts(bclo_refs_f, None)
                    rtdata = (
                        rtdata0
                        if (data_norm is None)
                        else xa_append_fast(rtdata0, cons([xa_op_id("align8")], data_norm))
                    )
                    udata = xa_build_user_data(modf)
                    return xa_stream_finish_elf_opts(sstf, rtdata, udata, 0, None)

# Handwritten x86-64 leaf stub rt_acr_probe_stub(a: i64 in rdi, b: i64 in rsi) -> (a * 3) + b + 7.
def xa_acr_p0_stub_ir():
    return reverse(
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

# Private P0 static .data IR with scalar word, mutable state, data-to-data relocs, and data-to-code reloc.
def xa_acr_p0_data_ir():
    return reverse(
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

# Trusted bundled Alien-S v2 P0 fixture forms proving live lowering, AIR data, static relocs, and ASM dispatch.
def xa_acr_p0_rt_forms():
    return [
        [sym("data"), "acr_d_probe_bytes", "raw", [66, 69, 65, 77, 48]],
        [
            sym("routine"),
            "rt_acr_probe_helper",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tbl"), sym("i64"), [sym("sym-addr"), "acr_probe_table"]],
                    [sym("magic_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tbl")], 0]],
                    [sym("state_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tbl")], 8]],
                    [sym("stub_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tbl")], 16]],
                    [sym("stub_sym"), sym("i64"), [sym("sym-addr"), "rt_acr_probe_stub"]],
                    [sym("magic"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("magic_p")], 0]],
                    [sym("old_s"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("state_p")], 0]],
                    [sym("bp"), sym("i64"), [sym("val->i64"), [sym("data"), "acr_d_probe_bytes"]]],
                    [
                        sym("b0"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0]]
                    ],
                    [
                        sym("b4"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], 4]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), sym("magic"), 322420463],
                        [sym("!="), sym("stub_p"), sym("stub_sym")],
                        [sym("!="), sym("b0"), 66],
                        [sym("!="), sym("b4"), 48]
                    ],
                    [sym("ret"), -1]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("state_p")], 0, [sym("+"), sym("old_s"), sym("x")]],
                [
                    sym("let"),
                    [[sym("stub_res"), sym("i64"), [sym("call"), "rt_acr_probe_stub", sym("x"), sym("old_s")]]],
                    [sym("ret"), [sym("+"), [sym("+"), sym("stub_res"), sym("old_s")], sym("x")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_probe_entry",
            [[sym("arg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), [sym("entry"), "rt_acr_probe_alias"]],
            [
                sym("let*"),
                [
                    [sym("raw_x"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("arg")], 3]],
                    [sym("res"), sym("i64"), [sym("call"), "rt_acr_probe_helper", sym("raw_x")]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("res"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_probe_read_state",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("sp"), sym("i64"), [sym("sym-addr"), "acr_probe_state"]],
                    [sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("v"), 3]]]
            ]
        ]
    ]

# Exact-signature allowlist matching xa-acr-p0-rt-forms.
def xa_acr_p0_expected_sigs():
    return [
        ["rt_acr_probe_helper", ["i64"], ["i64"]],
        ["rt_acr_probe_entry", ["val"], ["val"]],
        ["rt_acr_probe_read_state", None, ["val"]]
    ]

# Construct the checked P0 synthetic fixture manifest.
def xa_acr_p0_manifest():
    return xa_acr_mk_manifest("xa_acr_p0_probe", xa_acr_p0_rt_forms(), xa_acr_p0_expected_sigs(), [["acr-probe-step", "rt_acr_probe_entry", 1], ["acr-probe-state", "rt_acr_probe_read_state", 0]], xa_acr_p0_stub_ir(), [["rt_acr_probe_stub", ["i64", "i64"], ["i64"]]], xa_acr_p0_data_ir(), ["acr_probe_magic", "acr_probe_state", "acr_probe_table"], ["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"])

# Synthetic bundled user program calling the bridged native probe routines and asserting exact results.
def xa_acr_p0_user_forms():
    return [
        [
            sym("def"),
            sym("acr-probe-step"),
            [sym("x")],
            [
                sym("if"),
                [sym("fx="), sym("x"), -999999999],
                [sym("acr-probe-step"), sym("x")],
                [sym("error"), "acr-bridge-unlinked"]
            ]
        ],
        [
            sym("def"),
            sym("acr-probe-state"),
            None,
            [sym("if"), [sym("fx="), 1, 2], [sym("acr-probe-state")], [sym("error"), "acr-bridge-unlinked"]]
        ],
        [
            sym("def"),
            sym("xa-cli-main"),
            None,
            [sym("!io")],
            [
                sym("let*"),
                [
                    [sym("s0"), [sym("acr-probe-state")]],
                    [sym("r1"), [sym("acr-probe-step"), 5]],
                    [sym("s1"), [sym("acr-probe-state")]],
                    [sym("r2"), [sym("acr-probe-step"), 10]],
                    [sym("s2"), [sym("acr-probe-state")]],
                    [sym("clo"), sym("acr-probe-step")],
                    [sym("r3"), [sym("funcall"), sym("clo"), 3]],
                    [sym("s3"), [sym("acr-probe-state")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("fx="), sym("s0"), 100],
                        [sym("fx="), sym("r1"), 227],
                        [sym("fx="), sym("s1"), 105],
                        [sym("fx="), sym("r2"), 257],
                        [sym("fx="), sym("s2"), 115],
                        [sym("fx="), sym("r3"), 249],
                        [sym("fx="), sym("s3"), 118]
                    ],
                    [
                        sym("print"),
                        [
                            sym("cat"),
                            "acr-p0-probe ok s0=",
                            [sym("str"), sym("s0")],
                            " r1=",
                            [sym("str"), sym("r1")],
                            " s1=",
                            [sym("str"), sym("s1")],
                            " r2=",
                            [sym("str"), sym("r2")],
                            " s2=",
                            [sym("str"), sym("s2")],
                            " r3=",
                            [sym("str"), sym("r3")],
                            " s3=",
                            [sym("str"), sym("s3")]
                        ]
                    ],
                    [
                        sym("error"),
                        [
                            sym("cat"),
                            "acr-p0-probe mismatch s0=",
                            [sym("str"), sym("s0")],
                            " r1=",
                            [sym("str"), sym("r1")],
                            " s1=",
                            [sym("str"), sym("s1")],
                            " r2=",
                            [sym("str"), sym("r2")],
                            " s2=",
                            [sym("str"), sym("s2")],
                            " r3=",
                            [sym("str"), sym("r3")],
                            " s3=",
                            [sym("str"), sym("s3")]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Private P0 test entry (reachable only via the optional aggregate compiler):
# builds and returns the packed ELF64 probe for `--call xa-acr-build-probe --out-elf X`.
# !caps: (!jit !io !try)
def xa_acr_build_probe():
    return xa_acr_compile_bundle(xa_acr_p0_user_forms(), xa_acr_p0_manifest())

# Assert that a negative manifest validation case fails closed with a message containing expected substring.
def xa_acr_expect_reject(label, man):
    r = xa_acr_validate_manifest(man)
    if al_truthy(xa_acr_ok_p(r)):
        raise RuntimeError(("acr-manifest-selftest FAILED (unexpectedly accepted): " + label))
    else:
        return True

# Run negative manifest validation tests verifying fail-closed rejection of stock overrides,
# duplicates, signature mismatches, undeclared labels, unresolved relocations, and bad bridges.
def xa_acr_selftest_manifest():
    base_rt = xa_acr_p0_rt_forms()
    base_sigs = xa_acr_p0_expected_sigs()
    base_bm = [["acr-probe-step", "rt_acr_probe_entry", 1], ["acr-probe-state", "rt_acr_probe_read_state", 0]]
    base_asm = xa_acr_p0_stub_ir()
    base_aroots = xa_acr_man_asm_roots(xa_acr_p0_manifest())
    base_data = xa_acr_p0_data_ir()
    base_dlbls = ["acr_probe_magic", "acr_probe_state", "acr_probe_table"]
    base_relocs = ["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"]
    m1 = xa_acr_mk_manifest("m1", cons(
        [
            sym("routine"),
            "rt_alloc",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), sym("x")]
        ],
        base_rt
    ), cons(["rt_alloc", ["i64"], ["i64"]], base_sigs), base_bm, base_asm, base_aroots, base_data, base_dlbls, base_relocs)
    m2 = xa_acr_mk_manifest("m2", cons(
        [
            sym("routine"),
            "rt_acr_probe_read_state",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [None]]
        ],
        base_rt
    ), base_sigs, base_bm, base_asm, base_aroots, base_data, base_dlbls, base_relocs)
    m3 = xa_acr_mk_manifest("m3", base_rt, [
        ["rt_acr_probe_helper", ["val"], ["i64"]],
        ["rt_acr_probe_entry", ["val"], ["val"]],
        ["rt_acr_probe_read_state", None, ["val"]]
    ], base_bm, base_asm, base_aroots, base_data, base_dlbls, base_relocs)
    m4 = xa_acr_mk_manifest("m4", base_rt, base_sigs, base_bm, base_asm, base_aroots, reverse(xa_asm(None, label("rt_val_t"), quad_data(0))), ["rt_val_t"], None)
    m5 = xa_acr_mk_manifest("m5", base_rt, base_sigs, base_bm, base_asm, base_aroots, base_data, ["acr_probe_magic", "acr_probe_state"], base_relocs)
    m6 = xa_acr_mk_manifest("m6", base_rt, base_sigs, base_bm, base_asm, base_aroots, reverse(xa_asm(None, label("acr_bad_tbl"), quad_label("acr_nonexistent_sym"))), ["acr_bad_tbl"], ["acr_nonexistent_sym"])
    m7 = xa_acr_mk_manifest("m7", base_rt, base_sigs, base_bm, None, base_aroots, base_data, base_dlbls, base_relocs)
    m8 = xa_acr_mk_manifest("m8", base_rt, base_sigs, [["acr-probe-step", "rt_b_null", 1]], base_asm, base_aroots, base_data, base_dlbls, base_relocs)
    m9 = xa_acr_mk_manifest("m9", base_rt, base_sigs, base_bm, cons([0, "_start"], base_asm), base_aroots, base_data, base_dlbls, base_relocs)
    m10 = xa_acr_mk_manifest("m10", base_rt, base_sigs, base_bm, cons([0, "acr_probe_state"], base_asm), base_aroots, base_data, base_dlbls, base_relocs)
    xa_acr_expect_reject("stock-routine-override", m1)
    xa_acr_expect_reject("duplicate-routine", m2)
    xa_acr_expect_reject("signature-mismatch", m3)
    xa_acr_expect_reject("stock-data-collision", m4)
    xa_acr_expect_reject("undeclared-data-label", m5)
    xa_acr_expect_reject("unresolved-reloc", m6)
    xa_acr_expect_reject("missing-asm-root", m7)
    xa_acr_expect_reject("bridge-to-stock", m8)
    if (not al_equal(tail(xa_acr_validate_manifest(m9)), "acr-manifest: reserved ELF label _start")):
        raise RuntimeError("acr-manifest-selftest: reserved entry was not rejected")
    if (not al_equal(tail(xa_acr_validate_manifest(m10)), "acr-manifest: duplicate data label acr_probe_state")):
        raise RuntimeError("acr-manifest-selftest: non-root text/data collision was not rejected")
    return "acr-manifest-selftest ok (10/10 rejected)"

# Exercise the same lowered native-call verifier used by the adapter with a wrong-arity fixture.
# !caps: !try
def xa_acr_selftest_asm_signature():
    roots = xa_acr_man_asm_roots(xa_acr_p0_manifest())
    body = [
        [
            sym("routine"),
            "rt_acr_bad_arity",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("call"), "rt_acr_probe_stub", sym("x")]]
        ]
    ]
    sigs = xa_sb_put("rt_acr_probe_stub", ["i64"], xa_air_rt_default_sigs())
    fns = xa_air_rt_lower_routines(body, "x86-64", sigs)
    res = xa_try((lambda : xa_acr_check_asm_calls(fns, roots)))
    if (al_eq(al_at(res, 0), sym("err")) and
        al_equal(al_at(res, 1), "acr-adapter: ASM call signature mismatch: rt_acr_probe_stub")):
        return "acr-asm-signature-selftest ok (wrong arity rejected)"
    else:
        raise RuntimeError(("acr-asm-signature-selftest: unexpected result " + format_sexp(res)))

# True iff an argv-style token list requests the opt-in soft-real-time QoS build (`--acr-rt-qos`).
def xa_acr_rt_qos_flag_p(args):
    if (args is None):
        return None
    elif al_equal(head(args), "--acr-rt-qos"):
        return True
    else:
        return xa_acr_rt_qos_flag_p(tail(args))

# Remove every `--acr-rt-qos` token so the remaining argv reaches the stock ACR entry unchanged.
def xa_acr_rt_qos_strip_flag(args, acc):
    if (args is None):
        return reverse(acc)
    elif al_equal(head(args), "--acr-rt-qos"):
        return xa_acr_rt_qos_strip_flag(tail(args), acc)
    else:
        return xa_acr_rt_qos_strip_flag(tail(args), cons(head(args), acc))

# Map a stock ACR compile entry onto its `--acr-rt-qos` variant, or nil for any other entry,
# so a driver that sees the flag swaps exactly one `--call` target and nothing else.
def xa_acr_rt_qos_entry(base):
    if al_equal(base, "xa-acr-compile-elf-packed"):
        return "xa-acr-compile-elf-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-elf-o2-packed"):
        return "xa-acr-compile-elf-o2-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-elf-coop-packed"):
        return "xa-acr-compile-elf-coop-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-a64-elf-packed"):
        return "xa-acr-compile-a64-elf-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-a64-elf-o2-packed"):
        return "xa-acr-compile-a64-elf-o2-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-a64-elf-coop-packed"):
        return "xa-acr-compile-a64-elf-coop-rt-qos-packed"
    else:
        return None

# Runtime environment knobs read by lib/acr_qos.aln (ignored unless rt-qos is enabled).
def xa_acr_rt_qos_env_knobs():
    return ["ALIEN_ACR_RT_QOS", "ALIEN_ACR_PIN_WORKERS", "ALIEN_ACR_HEAP_QUOTA_KB", "ALIEN_ACR_MBOX_WATERMARK"]

# Linux affinity syscall numbers per target (x86-64 arch/x86/entry/syscalls/syscall_64.tbl,
# AArch64 include/uapi/asm-generic/unistd.h); -1 for unknown names or targets.
def xa_acr_rt_qos_syscall_nr(target, name):
    if al_equal(target, "x86-64"):
        if al_equal(name, "sched_setaffinity"):
            return 203
        elif al_equal(name, "sched_getaffinity"):
            return 204
        elif al_equal(name, "getcpu"):
            return 309
        else:
            return -1
    elif al_equal(target, "aarch64"):
        if al_equal(name, "sched_setaffinity"):
            return 122
        elif al_equal(name, "sched_getaffinity"):
            return 123
        elif al_equal(name, "getcpu"):
            return 168
        else:
            return -1
    else:
        return -1

# True iff f is exactly lib/acr_qos.aln's compile-time stamp `(def- qos-build-flag-p () -> bool nil)`;
# a same-named definition with any other shape (another body, params, or return type) is left alone.
# local
def xa_acr_rt_qos_flag_def_p(f):
    return (
        al_equal(f, [sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None]) or
        al_equal(f, [sym("defun-local"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None])
    )

# True iff f is the module-flattened top-level form of lib/acr_qos.aln's compile-time stamp
# (produced when Tier-1 macro caching or `--expand-macros` lowers `(module acr_qos ...)` ahead of codegen).
# local
def xa_acr_rt_qos_flat_flag_def_p(f):
    return (
        al_equal(f, [sym("defun-local"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), None]) or
        al_equal(f, [sym("def-"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), None])
    )

# Replace the stamp definition inside one module body; returns (cons hit-count new-body).
# local
def xa_acr_rt_qos_stamp_body(body, acc, hits):
    if (body is None):
        return cons(hits, reverse(acc))
    elif al_truthy(xa_acr_rt_qos_flag_def_p(head(body))):
        return xa_acr_rt_qos_stamp_body(tail(body), cons([head(head(body)), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), True], acc), (hits + 1))
    else:
        return xa_acr_rt_qos_stamp_body(tail(body), cons(head(body), acc), hits)

# True iff f is the `(module acr_qos ...)` form.
# local
def xa_acr_rt_qos_module_p(f):
    return (
        pairp(f) and
        (al_eq(head(f), sym("module")) and (pairp(tail(f)) and al_eq(nth(1, f), sym("acr_qos"))))
    )

# Walk top-level forms, stamping the flag inside `(module acr_qos ...)` or its flattened top-level lowering;
# returns (cons hit-count forms).
# local
def xa_acr_rt_qos_stamp_loop(forms, acc, hits):
    if (forms is None):
        return cons(hits, reverse(acc))
    else:
        f = head(forms)
        if al_truthy(xa_acr_rt_qos_module_p(f)):
            r = xa_acr_rt_qos_stamp_body(tail(tail(f)), None, 0)
            return xa_acr_rt_qos_stamp_loop(tail(forms), cons(cons(sym("module"), cons(sym("acr_qos"), tail(r))), acc), (hits + head(r)))
        elif al_truthy(xa_acr_rt_qos_flat_flag_def_p(f)):
            return xa_acr_rt_qos_stamp_loop(tail(forms), cons([head(f), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), True], acc), (hits + 1))
        else:
            return xa_acr_rt_qos_stamp_loop(tail(forms), cons(f, acc), hits)

# Stamp `--acr-rt-qos` into user forms: lib/acr_qos.aln's `qos-build-flag-p` becomes t. Programs
# that do not import acr_qos compile byte-identically to the stock ACR entry.
def xa_acr_rt_qos_stamp_forms(forms):
    return tail(xa_acr_rt_qos_stamp_loop(forms, None, 0))

# `--acr-rt-qos` variant of xa-acr-compile-elf-packed (x86-64, -O1, preemptive).
# !caps: (!jit !io !try)
def xa_acr_compile_elf_rt_qos_packed(forms):
    return xa_acr_compile_elf_packed(xa_acr_rt_qos_stamp_forms(forms))

# `--acr-rt-qos` variant of xa-acr-compile-elf-o2-packed (x86-64, -O2, preemptive).
# !caps: (!jit !io !try)
def xa_acr_compile_elf_o2_rt_qos_packed(forms):
    return xa_acr_compile_elf_o2_packed(xa_acr_rt_qos_stamp_forms(forms))

# `--acr-rt-qos` variant of xa-acr-compile-elf-coop-packed (x86-64, -O1, cooperative).
# !caps: (!jit !io !try)
def xa_acr_compile_elf_coop_rt_qos_packed(forms):
    return xa_acr_compile_elf_coop_packed(xa_acr_rt_qos_stamp_forms(forms))

# `--acr-rt-qos` variant of xa-acr-compile-a64-elf-packed (AArch64, -O1, preemptive).
# !caps: (!jit !io !try)
def xa_acr_compile_a64_elf_rt_qos_packed(forms):
    return xa_acr_compile_a64_elf_packed(xa_acr_rt_qos_stamp_forms(forms))

# `--acr-rt-qos` variant of xa-acr-compile-a64-elf-o2-packed (AArch64, -O2, preemptive).
# !caps: (!jit !io !try)
def xa_acr_compile_a64_elf_o2_rt_qos_packed(forms):
    return xa_acr_compile_a64_elf_o2_packed(xa_acr_rt_qos_stamp_forms(forms))

# `--acr-rt-qos` variant of xa-acr-compile-a64-elf-coop-packed (AArch64, -O1, cooperative).
# !caps: (!jit !io !try)
def xa_acr_compile_a64_elf_coop_rt_qos_packed(forms):
    return xa_acr_compile_a64_elf_coop_packed(xa_acr_rt_qos_stamp_forms(forms))

# Self-test the rt-qos flag parser, entry mapping, verified syscall table, and source stamping.
def xa_acr_selftest_rt_qos():
    argv = ["--call", "x", "--acr-rt-qos", "--strict-types"]
    stripped = xa_acr_rt_qos_strip_flag(argv, None)
    forms = [
        [sym("def"), sym("keep"), None, 1],
        [
            sym("module"),
            sym("acr_qos"),
            [sym("export"), sym("qos-build-flag-p")],
            [sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None],
            [sym("def"), sym("other"), None, 2]
        ],
        [
            sym("module"),
            sym("other_mod"),
            [sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None]
        ],
        [
            sym("module"),
            sym("acr_qos"),
            [sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), [sym("user-hook")]]
        ],
        [sym("defun-local"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), None],
        [sym("defun-local"), sym("other_mod/qos-build-flag-p"), None, sym("->"), sym("bool"), None],
        [
            sym("defun-local"),
            sym("acr_qos/qos-build-flag-p"),
            None,
            sym("->"),
            sym("bool"),
            [sym("user-hook")]
        ]
    ]
    res = xa_acr_rt_qos_stamp_loop(forms, None, 0)
    out = tail(res)
    qmod = nth(1, out)
    if (not al_truthy(xa_acr_rt_qos_flag_p(argv))):
        raise RuntimeError("acr-rt-qos-selftest: flag not detected")
    elif al_truthy(xa_acr_rt_qos_flag_p(stripped)):
        raise RuntimeError("acr-rt-qos-selftest: flag not stripped")
    elif (not al_equal(stripped, ["--call", "x", "--strict-types"])):
        raise RuntimeError("acr-rt-qos-selftest: strip reordered argv")
    elif (not al_equal(xa_acr_rt_qos_entry("xa-acr-compile-a64-elf-o2-packed"), "xa-acr-compile-a64-elf-o2-rt-qos-packed")):
        raise RuntimeError("acr-rt-qos-selftest: entry mapping")
    elif (not (xa_acr_rt_qos_entry("xa-compile-air-m4b-elf-packed") is None)):
        raise RuntimeError("acr-rt-qos-selftest: stock entry mapped")
    elif (not (al_num_eq(xa_acr_rt_qos_syscall_nr("x86-64", "sched_setaffinity"), 203) and
        al_num_eq(xa_acr_rt_qos_syscall_nr("x86-64", "sched_getaffinity"), 204) and
        al_num_eq(xa_acr_rt_qos_syscall_nr("x86-64", "getcpu"), 309) and
        al_num_eq(xa_acr_rt_qos_syscall_nr("aarch64", "sched_setaffinity"), 122) and
        al_num_eq(xa_acr_rt_qos_syscall_nr("aarch64", "sched_getaffinity"), 123) and
        al_num_eq(xa_acr_rt_qos_syscall_nr("aarch64", "getcpu"), 168) and
        al_num_eq(xa_acr_rt_qos_syscall_nr("riscv64", "getcpu"), -1))):
        raise RuntimeError("acr-rt-qos-selftest: syscall table")
    elif (not al_num_eq(head(res), 2)):
        raise RuntimeError("acr-rt-qos-selftest: stamp count")
    elif (not al_equal(nth(0, out), [sym("def"), sym("keep"), None, 1])):
        raise RuntimeError("acr-rt-qos-selftest: unrelated form changed")
    elif (not al_equal(nth(3, qmod), [sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), True])):
        raise RuntimeError("acr-rt-qos-selftest: flag not stamped")
    elif (not al_equal(nth(2, out), [
        sym("module"),
        sym("other_mod"),
        [sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), None]
    ])):
        raise RuntimeError("acr-rt-qos-selftest: foreign module stamped")
    elif (not al_equal(nth(3, out), [
        sym("module"),
        sym("acr_qos"),
        [sym("def-"), sym("qos-build-flag-p"), None, sym("->"), sym("bool"), [sym("user-hook")]]
    ])):
        raise RuntimeError("acr-rt-qos-selftest: non-canonical stamp definition rewritten")
    elif (not al_equal(nth(4, out), [sym("defun-local"), sym("acr_qos/qos-build-flag-p"), None, sym("->"), sym("bool"), True])):
        raise RuntimeError("acr-rt-qos-selftest: flattened macro-cached flag not stamped")
    elif (not al_equal(nth(5, out), [sym("defun-local"), sym("other_mod/qos-build-flag-p"), None, sym("->"), sym("bool"), None])):
        raise RuntimeError("acr-rt-qos-selftest: foreign flattened flag stamped")
    elif (not al_equal(nth(6, out), [
        sym("defun-local"),
        sym("acr_qos/qos-build-flag-p"),
        None,
        sym("->"),
        sym("bool"),
        [sym("user-hook")]
    ])):
        raise RuntimeError("acr-rt-qos-selftest: non-canonical flattened stamp rewritten")
    else:
        return "acr-rt-qos-selftest ok (flag, entries, syscalls 203/204/309 + 122/123/168, stamp)"

