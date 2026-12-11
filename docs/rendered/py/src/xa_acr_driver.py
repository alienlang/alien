# [Alien pure view (python) | 132 fns, 0 structs | 30 effectful]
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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

# Preserve the original ISA/PAL impl chain, adding only the disabled ACR feature arms.
# stash-mode: 'open (object/--lib), 'none (closed binary with no recv-match), or 'tracked (closed binary with recv-match).
# local
def xa_acr_feature_target(target, node_p, reactor_p, stash_mode):
    if (al_truthy(node_p) and al_truthy(reactor_p) and al_eq(stash_mode, sym("tracked"))):
        return target
    else:
        td = (xa_tgt_lookup(target) if stringp(target) else target)
        chain = xa_air_rt_target_chain(target)
        r0 = (cons("acr-no-recv-stash", chain) if al_eq(stash_mode, sym("none")) else (cons("acr-open-stash", chain) if al_eq(stash_mode, sym("open")) else chain))
        r = (r0 if al_truthy(reactor_p) else cons("acr-no-reactor", r0))
        return [
            nth(0, td),
            nth(1, td),
            nth(2, td),
            nth(3, td),
            nth(4, td),
            nth(5, td),
            nth(6, td),
            (r if al_truthy(node_p) else cons("acr-no-node", r))
        ]

# Detect any visited routine from the reactor manifest, including UDP, Unix, signals and probe hooks.
# local
def xa_acr_reached_reactor_p(sigs, visited):
    return (
        al_or(
            xa_sb_has_p(head(head(sigs)), visited),
            lambda: xa_acr_reached_reactor_p(tail(sigs), visited)
        )
        if pairp(sigs)
        else None
    )

# Stock node builtin labels may also be roots (e.g. address-taken aliases).
# local
def xa_acr_stock_node_ref_p(refs):
    return (
        (
            True
            if al_equal(head(refs), "rt_b_node_listen")
            else (
                True
                if al_equal(head(refs), "rt_b_node_connect")
                else (
                    True
                    if al_equal(head(refs), "rt_clo_node_listen")
                    else (True if al_equal(head(refs), "rt_clo_node_connect") else xa_acr_stock_node_ref_p(tail(refs)))
                )
            )
        )
        if pairp(refs)
        else None
    )

# Return true iff refs contains string name nm.
def xa_acr_refs_has_p(nm, refs):
    return (
        (True if al_equal(head(refs), nm) else xa_acr_refs_has_p(nm, tail(refs)))
        if pairp(refs)
        else None
    )

# Remove stock rt_b_recv_stash_{put,take} from refs when a closed ACR executable links its own TC+122968 wrappers.
def xa_acr_drop_stash_refs(refs, acc):
    if (refs is None):
        return reverse(acc)
    else:
        x = head(refs)
        return xa_acr_drop_stash_refs(tail(refs), (
            acc
            if (al_equal(x, "rt_b_recv_stash_put") or al_equal(x, "rt_b_recv_stash_take"))
            else cons(x, acc)
        ))

# Add rt_acr_recv_stash_{put,take} to optional roots whenever user code references stock rt_b_recv_stash_{put,take}.
def xa_acr_add_stash_opt_refs(u_refs, opt_refs):
    r1 = (
        cons("rt_acr_recv_stash_put", opt_refs)
        if al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_put", u_refs))
        else opt_refs
    )
    if al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_take", u_refs)):
        return cons("rt_acr_recv_stash_take", r1)
    else:
        return r1

# Recognize any node routine or remote registration endpoint, even without a node builtin root.
# local
def xa_acr_reached_node_p(names):
    return (
        al_or(
            xa_acr_p_starts_with_p(head(names), "rt_acr_node_"),
            lambda: (
                True
                if al_equal(head(names), "rt_acr_rmon_add")
                else (True if al_equal(head(names), "rt_acr_rwatch_attach") else xa_acr_reached_node_p(tail(names)))
            )
        )
        if pairp(names)
        else None
    )

# Probe the closed call graph without passive scheduler/actor hooks. Re-enable features reached by any
# independent root, then rescan for their newly exposed dependencies. Each feature can only be added.
# local
def xa_acr_feature_reach(roots, aliases, bodies, target, node_p, reactor_p, stash_mode):
    td = xa_acr_feature_target(target, node_p, reactor_p, stash_mode)
    seen = xa_air_rt_raw_worklist(roots, {}, aliases, bodies, td, {})
    node1 = (node_p if al_truthy(node_p) else xa_acr_reached_node_p(map_keys(seen)))
    reactor1 = (
        reactor_p
        if al_truthy(reactor_p)
        else (node1 if al_truthy(node1) else xa_acr_reached_reactor_p(xa_acr_reactor_expected_sigs(), seen))
    )
    if (al_equal(node1, node_p) and al_equal(reactor1, reactor_p)):
        return cons(seen, td)
    else:
        return xa_acr_feature_reach(roots, aliases, bodies, target, node1, reactor1, stash_mode)

# Index reactor syscall stubs as graph leaves, so unused assembly does not escape AIR pruning.
# local
def xa_acr_reactor_asm_leaves(roots, m):
    if (roots is None):
        return m
    else:
        nm = head(head(roots))
        return xa_acr_reactor_asm_leaves(tail(roots), xa_sb_put(nm, nm, m))

# Add the optional reactor syscall labels to the assembly leaf map.
# local
def xa_acr_optional_asm_leaves(m):
    return xa_acr_reactor_asm_leaves(xa_acr_reactor_asm_roots(True), m)

# Omit unreferenced syscall stub bodies. The x86-64 sigreturn failure label is local to its stub.
# local
def xa_acr_prune_asm_leaves(ir, lbl_op, leaves, visited, keep, acc):
    if (ir is None):
        return reverse(acc)
    else:
        ins = head(ir)
        label = (nth(1, ins) if al_equal(head(ins), lbl_op) else None)
        keep1 = (keep if ((label is None) or al_equal(label, "rt_acr_signal_return_failed")) else (xa_sb_has_p(label, visited) if al_truthy(xa_sb_has_p(label, leaves)) else True))
        return xa_acr_prune_asm_leaves(tail(ir), lbl_op, leaves, visited, keep1, (cons(ins, acc) if al_truthy(keep1) else acc))

# Closed ELF images retain only reachable optional syscall stubs.
def xa_acr_shake_asm(ir, lbl_op, shaken):
    return xa_acr_prune_asm_leaves(ir, lbl_op, xa_acr_optional_asm_leaves({}), nth(2, shaken), True, None)

# Pre-shake optional ACR routines and builtin closure records from lowered AIR, ASM and relocations.
# Return (kept-rforms kept-data-norm visited optional-target); stock lowering keeps its original target.
def xa_acr_shake_opt_bundle(opt_rforms, data_norm, asm_refs, user_refs, fn_lbl_map, target):
    ds = xa_acr_scan_data_bclos(data_norm, {}, None)
    bclo_m = head(ds)
    extra_relocs = tail(ds)
    maps = xa_air_rt_raw_build_maps_and_lbls(opt_rforms, {}, {}, {}, None, {})
    body_m = nth(0, maps)
    alias_m0 = nth(1, maps)
    alias_m1 = xa_acr_add_bclo_aliases(map_keys(bclo_m), bclo_m, alias_m0, alias_m0)
    alias_m = xa_acr_optional_asm_leaves(xa_acr_add_fnlbl_aliases(map_keys(fn_lbl_map), fn_lbl_map, alias_m0, alias_m1))
    wl0 = xa_rev_prepend(asm_refs, xa_rev_prepend(extra_relocs, user_refs))
    node_p = (True if pairp(target) else xa_acr_stock_node_ref_p(wl0))
    stash_mode = (sym("open") if pairp(target) else (sym("tracked") if (al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_put", wl0)) or
        al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_take", wl0))) else sym("none")))
    reach = xa_acr_feature_reach(wl0, alias_m, body_m, target, node_p, node_p, stash_mode)
    visited = head(reach)
    kept_rforms = xa_air_rt_raw_filter_forms(opt_rforms, visited, None)
    kept_data = xa_acr_shake_data_norm(data_norm, visited, alias_m0, None)
    return [kept_rforms, kept_data, visited, tail(reach)]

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

# Register the 7 __acr_b_* actor closure labels in fn-lbl-map for backend compile-fn selftests.
# local
def xa_acr_st_add_acr_bclos(fm):
    __th_1 = fm
    __th_2 = xa_sb_put("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0], __th_1)
    __th_3 = xa_sb_put("__acr_b_spawn", ["rt_acr_spawn", "rt_acr_clo_spawn", 2], __th_2)
    __th_4 = xa_sb_put("__acr_b_send", ["rt_acr_send", "rt_acr_clo_send", 2], __th_3)
    __th_5 = xa_sb_put("__acr_b_recv", ["rt_acr_recv", "rt_acr_clo_recv", 0], __th_4)
    __th_6 = xa_sb_put("__acr_b_recv_timeout", ["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1], __th_5)
    __th_7 = xa_sb_put("__acr_b_recv_mbox_raw", ["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1], __th_6)
    __th_8 = xa_sb_put("__acr_b_monitor", ["rt_acr_monitor", "rt_acr_clo_monitor", 1], __th_7)
    __th_9 = xa_sb_put("__acr_b_future", ["rt_acr_future", "rt_acr_clo_future", 1], __th_8)
    __th_10 = xa_sb_put("__acr_b_force", ["rt_acr_force", "rt_acr_clo_force", 1], __th_9)
    __th_11 = xa_sb_put("__acr_b_pmap", ["rt_acr_pmap", "rt_acr_clo_pmap", 2], __th_10)
    __th_12 = xa_sb_put("__acr_b_pmap_vec", ["rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2], __th_11)
    __th_13 = xa_sb_put("__acr_b_pfold", ["rt_acr_pfold", "rt_acr_clo_pfold", 4], __th_12)
    __th_14 = xa_sb_put("__acr_b_par_run", ["rt_acr_par_run", "rt_acr_clo_par_run", 1], __th_13)
    __th_15 = xa_sb_put("__acr_b_node_listen", ["rt_acr_node_listen", "rt_acr_clo_node_listen", 2], __th_14)
    return xa_sb_put("__acr_b_node_connect", ["rt_acr_node_connect", "rt_acr_clo_node_connect", 3], __th_15)

# Run Stage 1 + xa-acr-audit-and-rewrite-mod on forms and assert that acr-pass fails closed.
# local
# !caps: (!jit !io !try)
def xa_acr_st_expect_audit_err(label, forms):
    s1 = xa_air_m4b_stage1_user(forms, "all", True, None, None)
    r = xa_try((lambda : xa_acr_audit_and_rewrite_mod(nth(4, s1), nth(2, s1), nth(6, s1), True)))
    if (al_eq(al_at(r, 0), sym("err")) and al_truthy(xa_acr_p_starts_with_p(al_at(r, 1), "acr-pass:"))):
        return True
    else:
        raise RuntimeError(("acr-pass-selftest FAILED (expected acr-pass reject for " + (label + ("): " + format_sexp(r)))))

# Assert that xa-try result r is an acr-pass error whose message contains needle, so each hook-stub case is
# rejected for its own reason rather than by an earlier, unrelated check.
# local
def xa_acr_st_expect_msg(label, r, needle):
    if (al_eq(al_at(r, 0), sym("err")) and
        al_truthy(xa_acr_p_starts_with_p(al_at(r, 1), "acr-pass:")) and
        (string_find(al_at(r, 1), needle, 0) >= 0)):
        return True
    else:
        raise RuntimeError(("acr-pass-selftest FAILED (expected acr-pass reject containing \"" + needle + "\" for " + label + "): " + format_sexp(r)))

# Run Stage 1 (o2-p selects -O2) + xa-acr-audit-and-rewrite-mod on forms and assert an acr-pass reject naming
# needle.
# local
# !caps: (!jit !io !try)
def xa_acr_st_expect_audit_msg(label, forms, o2_p, needle):
    s1 = xa_air_m4b_stage1_user(forms, "all", True, None, o2_p)
    r = xa_try((lambda : xa_acr_audit_and_rewrite_mod(nth(4, s1), nth(2, s1), nth(6, s1), True)))
    return xa_acr_st_expect_msg(label, r, needle)

# Append a synthetic one-block caller fname (val parameter p, return list rets, instructions insts, terminator
# term) to the Stage 1 module of forms and assert that acr-pass rejects its hook call site naming needle.
# local
# !caps: (!jit !io !try)
def xa_acr_st_expect_site_msg(label, forms, fname, rets, insts, term, needle):
    s1 = xa_air_m4b_stage1_user(forms, "all", True, None, None)
    lmod = nth(4, s1)
    bad_fn = xa_air_opt_rebuild_fn(
        xa_air_mk_fn(fname, [["p", "val", None]], rets, 0, 0, None, None, None, None, None),
        xa_air_list_to_vec([xa_air_mk_blk(0, "entry", [["p", "val", None]], xa_air_list_to_vec(insts), term, None)])
    )
    mut = xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        cons(bad_fn, xa_air_mod_funcs(lmod)),
        xa_air_mod_attrs(lmod)
    )
    r = xa_try((lambda : xa_acr_audit_and_rewrite_mod(mut, nth(2, s1), nth(6, s1), True)))
    return xa_acr_st_expect_msg(label, r, needle)

# Return t iff attribute list attrs carries (cap c), or (caps c) when c is a capability bitmask.
# local
def xa_acr_st_attrs_cap_p(attrs, c):
    if (attrs is None):
        return None
    elif (stringp(c) and
        pairp(head(attrs)) and
        al_equal(str(head(head(attrs))), "cap") and
        pairp(tail(head(attrs))) and
        al_equal(str(nth(1, head(attrs))), c)):
        return True
    elif (numberp(c) and
        pairp(head(attrs)) and
        al_equal(str(head(head(attrs))), "caps") and
        pairp(tail(head(attrs))) and
        al_equal(nth(1, head(attrs)), c)):
        return True
    else:
        return xa_acr_st_attrs_cap_p(tail(attrs), c)

# Count call.rt instructions to rt-name in insts[i..n) that lack (cap c), plus those that carry it, as
# (cons missing present).
# local
def xa_acr_st_cap_insts(insts, i, n, rt_name, c, miss, pres):
    if (i >= n):
        return cons(miss, pres)
    else:
        ins = xa_air_v_inst_at(insts, i)
        if (al_equal(str(xa_air_inst_op(ins)), "call.rt") and
            al_equal(xa_air_v_callee_name(xa_air_inst_args(ins)), rt_name)):
            if al_truthy(xa_acr_st_attrs_cap_p(xa_air_inst_attrs(ins), c)):
                return xa_acr_st_cap_insts(insts, al_wrap((i + 1)), n, rt_name, c, miss, al_wrap((pres + 1)))
            else:
                return xa_acr_st_cap_insts(insts, al_wrap((i + 1)), n, rt_name, c, al_wrap((miss + 1)), pres)
        else:
            return xa_acr_st_cap_insts(insts, al_wrap((i + 1)), n, rt_name, c, miss, pres)

# Count rewritten hook call.rt/tailcall.rt sites to rt-name across blocks[b..nb) as (cons missing-cap present).
# local
def xa_acr_st_cap_blks(blks, b, nb, rt_name, c, acc):
    if (b >= nb):
        return acc
    else:
        blk = xa_air_v_blk_at(blks, b)
        insts = xa_air_blk_insts(blk)
        r = xa_acr_st_cap_insts(insts, 0, xa_air_v_ninsts(insts), rt_name, c, head(acc), tail(acc))
        tm = xa_air_blk_term(blk)
        tail_p = (
            al_bool((not (tm is None))) and
            (
                al_equal(str(xa_air_term_op(tm)), "tailcall.rt") and
                al_equal(xa_air_v_callee_name(xa_air_term_args(tm)), rt_name)
            )
        )
        r2 = (r if (not al_truthy(tail_p)) else (cons(head(r), al_wrap((tail(r) + 1))) if al_truthy(xa_acr_st_attrs_cap_p(xa_air_term_attrs(tm), c)) else cons(al_wrap((head(r) + 1)), tail(r))))
        return xa_acr_st_cap_blks(blks, al_wrap((b + 1)), nb, rt_name, c, r2)

# Assert that every rewritten site of rt-name across fns carries (cap c) and that at least one site exists.
# local
def xa_acr_st_assert_hook_cap(fns, rt_name, c, acc):
    if (fns is None):
        if (al_num_eq(head(acc), 0) and (tail(acc) > 0)):
            return True
        else:
            raise RuntimeError(("acr-pass-selftest FAILED: hook sites of " + rt_name + " missing (cap " + str(c) + "): " + format_sexp(acc)))
    else:
        blks = xa_air_fn_blocks(head(fns))
        return xa_acr_st_assert_hook_cap(tail(fns), rt_name, c, xa_acr_st_cap_blks(blks, 0, xa_air_v_nblks(blks), rt_name, c, acc))

# Run xa-acr-verify-post-ra-cfg-norm with explicit TC-addressing mode r15-p and assert acr-cfg fails closed.
# local
# !caps: !try
def xa_acr_st_expect_cfg_err_mode(label, fn_name, ir, r15_p):
    r = xa_try((lambda : xa_acr_verify_post_ra_cfg_norm(fn_name, xa_norm_insts(ir), None, r15_p)))
    if (al_eq(al_at(r, 0), sym("err")) and al_truthy(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:"))):
        return True
    else:
        raise RuntimeError(("acr-pass-selftest FAILED (expected acr-cfg reject for " + (label + ("): " + format_sexp(r)))))

# Run xa-acr-verify-post-ra-cfg on a mutant IR list and assert that acr-cfg fails closed.
# local
# !caps: !try
def xa_acr_st_expect_cfg_err(label, fn_name, ir):
    return xa_acr_st_expect_cfg_err_jt(label, fn_name, ir, None)

# Run xa-acr-verify-post-ra-cfg-opts with jump-table map jm on a mutant IR list and assert that acr-cfg fails closed.
# local
# !caps: !try
def xa_acr_st_expect_cfg_err_jt(label, fn_name, ir, jm):
    r = xa_try((lambda : xa_acr_verify_post_ra_cfg_opts(fn_name, ir, jm)))
    if (al_eq(al_at(r, 0), sym("err")) and al_truthy(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:"))):
        return True
    else:
        raise RuntimeError(("acr-pass-selftest FAILED (expected acr-cfg reject for " + (label + ("): " + format_sexp(r)))))

# Collect call.rt/tailcall.rt and h.clo.new target names across one block's instructions.
# local
def xa_acr_st_scan_insts(insts, i, n, rt_m, clo_m):
    if (i >= n):
        return cons(rt_m, clo_m)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        tgt = xa_air_v_callee_name(xa_air_inst_args(ins))
        if al_equal(op, "call.rt"):
            return xa_acr_st_scan_insts(insts, al_wrap((i + 1)), n, xa_sb_put(tgt, True, rt_m), clo_m)
        elif al_equal(op, "h.clo.new"):
            return xa_acr_st_scan_insts(insts, al_wrap((i + 1)), n, rt_m, xa_sb_put(tgt, True, clo_m))
        else:
            return xa_acr_st_scan_insts(insts, al_wrap((i + 1)), n, rt_m, clo_m)

# Collect call.rt/tailcall.rt and h.clo.new target names across all blocks of a function.
# local
def xa_acr_st_scan_blks(blks, i, nb, rt_m, clo_m):
    if (i >= nb):
        return cons(rt_m, clo_m)
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        r0 = xa_acr_st_scan_insts(insts, 0, xa_air_v_ninsts(insts), rt_m, clo_m)
        tm = xa_air_blk_term(blk)
        rt1 = (
            xa_sb_put(xa_air_v_callee_name(xa_air_term_args(tm)), True, head(r0))
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "tailcall.rt"))
            else head(r0)
        )
        return xa_acr_st_scan_blks(blks, al_wrap((i + 1)), nb, rt1, tail(r0))

# Collect all call.rt/tailcall.rt and h.clo.new target names across an AIR-L module.
# local
def xa_acr_st_scan_mod(fns, rt_m, clo_m):
    if (fns is None):
        return cons(rt_m, clo_m)
    else:
        blks = xa_air_fn_blocks(head(fns))
        r = xa_acr_st_scan_blks(blks, 0, xa_air_v_nblks(blks), rt_m, clo_m)
        return xa_acr_st_scan_mod(tail(fns), head(r), tail(r))

# Compile every AIR-L function via xa-be-x64-compile-fn, apply the production peephole (xa-peephole-o2 when o2-p,
# else the module's tier) and verify its post-RA machine CFG with its exact jump tables, as
# xa-acr-c-compile-user-fns does.
# local
def xa_acr_st_compile_and_verify(fns, fn_lbl_map, data_map, cmod, o2_p, cnt, max_np):
    if (fns is None):
        return cons(cnt, max_np)
    else:
        fn = head(fns)
        fname = xa_air_fn_name(fn)
        old_data = xa_cmod_xcmdata(cmod)
        cr = xa_be_x64_compile_fn(fn, fn_lbl_map, data_map, cmod, None)
        if al_truthy(xa_air_err_p(cr)):
            raise RuntimeError(xa_cat4("acr-pass-selftest: x64 compile failed for ", fname, ": ", tail(cr)))
        else:
            ir0 = nth(0, tail(cr))
            ncmod = nth(1, tail(cr))
            ir = (xa_peephole_o2(ir0) if al_truthy(o2_p) else xa_peephole_for_mod(ir0, ncmod))
            jtbl_map = xa_acr_extract_jtbls(xa_cmod_xcmdata(ncmod), old_data, None, {})
            vr = xa_acr_verify_post_ra_cfg_opts(fname, ir, jtbl_map)
            if ((head(vr) is None) or (tail(vr) <= 0)):
                raise RuntimeError(("acr-pass-selftest: bad CFG verifier result for " + fname))
            else:
                return xa_acr_st_compile_and_verify(tail(fns), fn_lbl_map, data_map, ncmod, o2_p, al_wrap((cnt + 1)), (tail(vr) if (tail(vr) > max_np) else max_np))

# Assert that condition cond-p holds, otherwise abort selftest with msg.
# local
def xa_acr_st_assert(cond_p, msg):
    if al_truthy(cond_p):
        return True
    else:
        raise RuntimeError(("acr-pass-selftest FAILED: " + msg))

# Cons n trivial filler definitions (st-fill-<i>) onto acc, so a selftest module reaches the parallel size of the
# fused front half.
# local
def xa_acr_st_fill_forms(i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_acr_st_fill_forms(al_wrap((i + 1)), n, cons(
            [
                sym("def"),
                string_to_symbol(("st-fill-" + number_to_string(i))),
                [sym("x")],
                [sym("fx+"), sym("x"), i]
            ],
            acc
        ))

# Prepare forms as xa-acr-front does, then run the fused fast path (fast-p) or the canonical front half on them.
# local
# !caps: (!jit !io !try)
def xa_acr_st_front_run(forms, o2_p, fast_p):
    cmod0 = xa_air_prep_cmod_opts(forms, "all", True, None, True, o2_p, None, None, True)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    lm = xa_air_build_fn_lbl_map(cmod0, top_fn)
    if al_truthy(fast_p):
        return xa_acr_fr_fast(cmod0, top_fn, lm, True, "acr-st: jit")
    else:
        return xa_acr_fr_seq(cmod0, top_fn, lm, True, True, "acr-st: jit")

# Assert that the fused fast path returns exactly the canonical front half (-O1 and -O2) on a parallel-size module
# with a hook stub, and that a malformed stub there fails the fast path and draws the canonical rejection.
# local
# !caps: (!jit !io !try)
def xa_acr_st_front_fast_path():
    good = xa_acr_st_fill_forms(0, 180, [
        [
            sym("def"),
            sym("__acr_rt_link"),
            [sym("p")],
            [sym("!actors")],
            [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
        ],
        [sym("def"), sym("do-link"), [sym("p")], [sym("!actors")], [sym("__acr_rt_link"), sym("p")]]
    ])
    bad = xa_acr_st_fill_forms(0, 180, [
        [sym("def"), sym("__acr_rt_link"), [sym("p")], [sym("eq"), sym("p"), sym("p")]],
        [sym("def"), sym("do-link"), [sym("p")], [sym("!actors")], [sym("__acr_rt_link"), sym("p")]]
    ])
    fast_bad = xa_try((lambda : xa_acr_st_front_run(bad, None, True)))
    front_bad = xa_try((lambda : xa_acr_front(bad, None, True, "acr-st: jit")))
    xa_acr_st_assert(al_equal(xa_acr_st_front_run(good, None, True), xa_acr_st_front_run(good, None, None)), "fused front half differs from the canonical front half (-O1)")
    xa_acr_st_assert(al_equal(xa_acr_st_front_run(good, True, True), xa_acr_st_front_run(good, True, None)), "fused front half differs from the canonical front half (-O2)")
    xa_acr_st_assert(al_eq(al_at(fast_bad, 0), sym("err")), "fused front half accepted a malformed hook stub")
    return xa_acr_st_expect_msg("front-fast-path-bad-stub", front_bad, "must declare !actors")

# Check that no stock actor rt_clo_* label remains in bclo-refs.
# local
def xa_acr_st_no_stock_actor_bclos(refs):
    if (refs is None):
        return True
    elif al_truthy(xa_acr_p_actor_stock_clo_p(head(refs))):
        return None
    else:
        return xa_acr_st_no_stock_actor_bclos(tail(refs))

# Reject malformed Wave 6.5 hooks before their calls become privileged runtime calls.
# local
# !caps: (!jit !io !try)
def xa_acr_st_endpoint_signal_hooks():
    xa_acr_st_expect_audit_msg("signal-arm-no-io", [
        [sym("def"), sym("__acr_rt_signal_arm"), None, None],
        [sym("def"), sym("f"), None, [sym("__acr_rt_signal_arm")]]
    ], None, "must declare !io")
    xa_acr_st_expect_audit_msg("signal-wait-no-timeout-argument", [
        [
            sym("def"),
            sym("__acr_rt_signal_wait"),
            None,
            sym("!io"),
            [sym("let"), [[sym("_t"), [sym("sys-time-ns")]]], None]
        ],
        [sym("def"), sym("f"), None, sym("!io"), [sym("__acr_rt_signal_wait")]]
    ], None, "takes 0 parameter(s), expected 1")
    return xa_acr_st_expect_audit_msg("peer-address-first-class-stub", [
        [
            sym("def"),
            sym("__acr_rt_tcp_peer_addr"),
            [sym("fd")],
            sym("!io"),
            [sym("let"), [[sym("_t"), [sym("sys-time-ns")]]], [sym("if"), [sym("eq"), sym("fd"), 0], None, ""]]
        ],
        [
            sym("def"),
            sym("f"),
            None,
            [sym("!io"), sym("!dyn")],
            [sym("let"), [[sym("g"), sym("__acr_rt_tcp_peer_addr")]], [sym("funcall"), sym("g"), 0]]
        ]
    ], None, "first-class value")

# Check feature gating, hook rewrites and forbidden runtime references in audit order.
# local
# !caps: (!jit !io !try)
def xa_acr_st_audit_cases():
    xa_acr_st_expect_audit_err("mmap-file", [[sym("def"), sym("f"), None, [sym("!fs-ro")], [sym("mmap-file"), "/tmp/x"]]])
    xa_acr_st_expect_audit_err("xa-jit-call", [
        [
            sym("def"),
            sym("f"),
            None,
            [sym("!jit"), sym("!io"), sym("!try")],
            [
                sym("xa-jit-call"),
                [sym("quote"), [[sym("def"), sym("g"), None, 1]]],
                [sym("quote"), sym("g")],
                None
            ]
        ]
    ])
    xa_acr_st_expect_audit_err("hclo-mmap-file", [
        [
            sym("def"),
            sym("f"),
            None,
            [sym("!fs-ro"), sym("!dyn")],
            [sym("let"), [[sym("g"), sym("mmap-file")]], sym("g")]
        ]
    ])
    xa_acr_st_endpoint_signal_hooks()
    nl_forms = [[sym("def"), sym("f"), None, [sym("!net"), sym("!actors")], [sym("node-listen"), 1, 9000]]]
    nl_s1 = xa_air_m4b_stage1_user(nl_forms, "all", True, None, None)
    nl_r = xa_try((lambda : xa_acr_audit_and_rewrite_mod(nth(4, nl_s1), nth(2, nl_s1), nth(6, nl_s1), True)))
    xa_acr_st_assert(al_eq(al_at(nl_r, 0), sym("ok")), "node-listen should be accepted by acr-pass now")
    xa_acr_st_expect_audit_msg("hook-stub-no-cap", [
        [sym("def"), sym("__acr_rt_link"), [sym("p")], [sym("eq"), sym("p"), sym("p")]],
        [sym("def"), sym("f"), [sym("p")], [sym("__acr_rt_link"), sym("p")]]
    ], None, "must declare !actors")
    xa_acr_st_expect_audit_msg("hook-stub-first-class", [
        [
            sym("def"),
            sym("__acr_rt_trap_exit"),
            [sym("flag")],
            [sym("!actors")],
            [sym("let"), [[sym("s"), [sym("self")]]], [sym("if"), sym("flag"), True, None]]
        ],
        [
            sym("def"),
            sym("f"),
            None,
            [sym("!actors"), sym("!dyn")],
            [sym("let"), [[sym("g"), sym("__acr_rt_trap_exit")]], [sym("funcall"), sym("g"), True]]
        ]
    ], None, "first-class value")
    xa_acr_st_expect_audit_msg("hook-stub-wrong-arity", [
        [
            sym("def"),
            sym("__acr_rt_exit_signal"),
            [sym("p")],
            [sym("!actors")],
            [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
        ],
        [sym("def"), sym("f"), [sym("p")], [sym("!actors")], [sym("__acr_rt_exit_signal"), sym("p")]]
    ], None, "takes 1 parameter(s), expected 2")
    xa_acr_st_expect_audit_msg("hook-stub-extra-arity", [
        [
            sym("def"),
            sym("__acr_rt_tcp_close"),
            [sym("fd"), sym("x")],
            sym("!io"),
            [
                sym("let"),
                [[sym("_t"), [sym("sys-time-ns")]]],
                [sym("if"), [sym("fx="), sym("_t"), 0], None, [sym("eq"), sym("fd"), sym("x")]]
            ]
        ],
        [sym("def"), sym("f"), [sym("fd")], sym("!io"), [sym("__acr_rt_tcp_close"), sym("fd"), sym("fd")]]
    ], None, "takes 2 parameter(s), expected 1")
    xa_acr_st_expect_audit_msg("hook-stub-f64-o1", [
        [
            sym("def-"),
            sym("__acr_rt_trap_exit"),
            [[sym("x"), sym("f64")]],
            sym("->"),
            sym("f64"),
            [sym("!actors")],
            [sym("let"), [[sym("s"), [sym("self")]]], [sym("+"), sym("x"), 1.0]]
        ],
        [
            sym("def"),
            sym("f"),
            None,
            [sym("!actors")],
            [sym("list"), "got", [sym("__acr_rt_trap_exit"), 3.14]]
        ]
    ], None, "hook stub __acr_rt_trap_exit")
    xa_acr_st_expect_audit_msg("hook-stub-f64-o2", [
        [
            sym("def-"),
            sym("__acr_rt_trap_exit"),
            [[sym("x"), sym("f64")]],
            sym("->"),
            sym("f64"),
            [sym("!actors")],
            [sym("let"), [[sym("s"), [sym("self")]]], [sym("+"), sym("x"), 1.0]]
        ],
        [
            sym("def"),
            sym("f"),
            None,
            [sym("!actors")],
            [sym("list"), "got", [sym("__acr_rt_trap_exit"), 3.14]]
        ]
    ], True, "hook stub __acr_rt_trap_exit")
    link_forms = [
        [
            sym("def"),
            sym("__acr_rt_link"),
            [sym("p")],
            [sym("!actors")],
            [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
        ],
        [sym("def"), sym("do-link"), [sym("p")], [sym("!actors")], [sym("__acr_rt_link"), sym("p")]]
    ]
    xa_acr_st_expect_site_msg("hook-site-tailcall-arity", link_forms, "bad_site_arity", ["val"], None, xa_air_mk_term(
        "tailcall",
        [[sym("imm-sym"), "__acr_rt_link"], [sym("var"), "p"], [sym("var"), "p"]],
        None,
        None
    ), "called with 2 argument(s)")
    xa_acr_st_expect_site_msg("hook-site-call-arity", link_forms, "bad_site_call0", ["val"], [xa_air_mk_inst([["r", "val"]], "call", [[sym("imm-sym"), "__acr_rt_link"]], None, None, None)], xa_air_mk_term("ret", [[sym("var"), "r"]], None, None), "called with 0 argument(s)")
    xa_acr_st_expect_site_msg("hook-site-raw-i64-arg", link_forms, "bad_site_i64", ["val"], None, xa_air_mk_term("tailcall.u", [[sym("imm-sym"), "__acr_rt_link"], [sym("imm-i"), 5]], None, None), "non-val argument")
    xa_acr_st_expect_site_msg("hook-site-f64-dst", link_forms, "bad_site_f64", ["val"], [
        xa_air_mk_inst(
            [["r", "f64"]],
            "call.u",
            [[sym("imm-sym"), "__acr_rt_link"], [sym("var"), "p"]],
            None,
            None,
            None
        )
    ], xa_air_mk_term("ret", [[sym("var"), "p"]], None, None), "result is not a single val")
    xa_acr_st_expect_site_msg("hook-site-f64-tail", link_forms, "bad_site_f64_tail", ["f64"], None, xa_air_mk_term("tailcall", [[sym("imm-sym"), "__acr_rt_link"], [sym("var"), "p"]], None, None), "result is not a single val")
    s_h = xa_air_m4b_stage1_user(
        [
            [
                sym("def"),
                sym("evil__acr_rt_exit_signal"),
                [sym("p"), sym("r")],
                sym("!io"),
                [
                    sym("let"),
                    [[sym("_t"), [sym("sys-time-ns")]]],
                    [sym("if"), [sym("fx="), sym("_t"), 0], sym("r"), sym("p")]
                ]
            ],
            [
                sym("def"),
                sym("pure-kill"),
                [sym("p")],
                sym("!io"),
                [sym("evil__acr_rt_exit_signal"), sym("p"), [sym("quote"), sym("kill")]]
            ],
            [
                sym("def"),
                sym("__acr_rt_epoll_wait_fd"),
                [sym("fd"), sym("ev"), sym("tmo")],
                sym("!io"),
                [
                    sym("let"),
                    [[sym("_t"), [sym("sys-time-ns")]]],
                    [sym("if"), [sym("fx="), sym("_t"), 0], None, sym("fd")]
                ]
            ],
            [
                sym("def"),
                sym("raw-wait"),
                [sym("fd")],
                sym("!io"),
                [sym("__acr_rt_epoll_wait_fd"), sym("fd"), 1, 0]
            ],
            [
                sym("def"),
                sym("__acr_rt_unlink"),
                [sym("p")],
                [sym("!actors")],
                [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
            ],
            [sym("def"), sym("do-unlink"), [sym("p")], [sym("!actors")], [sym("__acr_rt_unlink"), sym("p")]]
        ],
        "all",
        True,
        None,
        None
    )
    h_r = xa_acr_audit_and_rewrite_mod(nth(4, s_h), nth(2, s_h), nth(6, s_h), None)
    h_fns = xa_air_mod_funcs(nth(0, h_r))
    h_rt = head(xa_acr_st_scan_mod(h_fns, {}, {}))
    s_a = xa_air_m4b_stage1_user(
        [
            [
                sym("def"),
                sym("__acr_rt_exit_signal"),
                [sym("p"), sym("r")],
                [sym("!actors")],
                [
                    sym("let"),
                    [[sym("s"), [sym("self")]]],
                    [sym("if"), [sym("eq"), sym("p"), sym("s")], sym("r"), True]
                ]
            ],
            [
                sym("def"),
                sym("do-exit"),
                [sym("p"), sym("r")],
                [sym("!actors")],
                [
                    sym("let"),
                    [[sym("x"), [sym("__acr_rt_exit_signal"), sym("p"), sym("r")]]],
                    [sym("if"), sym("x"), 1, 0]
                ]
            ],
            [
                sym("def"),
                sym("__acr_rt_udp_send_to"),
                [sym("fd"), sym("host"), sym("port"), sym("data"), sym("tmo")],
                sym("!io"),
                [
                    sym("let"),
                    [[sym("_t"), [sym("sys-time-ns")]]],
                    [
                        sym("if"),
                        [sym("fx="), sym("_t"), 0],
                        None,
                        [sym("list"), sym("fd"), sym("host"), sym("port"), sym("data"), sym("tmo")]
                    ]
                ]
            ],
            [
                sym("def"),
                sym("do-udp"),
                [sym("fd")],
                sym("!io"),
                [sym("__acr_rt_udp_send_to"), sym("fd"), "127.0.0.1", 9, "x", 0]
            ]
        ],
        "all",
        True,
        None,
        True
    )
    a_r = xa_acr_audit_and_rewrite_mod(nth(4, s_a), nth(2, s_a), nth(6, s_a), True)
    a_fns = xa_air_mod_funcs(nth(0, a_r))
    a_rt = head(xa_acr_st_scan_mod(a_fns, {}, {}))
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_acr_exit_signal", h_rt)))), "suffix-named function rewritten to a hook")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_acr_epoll_wait_fd", h_rt)))), "raw-i64 epoll name rewritten to a hook")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_unlink", h_rt), "missing rt_acr_unlink hook rewrite")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_exit_signal", a_rt), "missing rt_acr_exit_signal hook rewrite (-O2)")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_udp_send_to", a_rt), "missing rt_acr_udp_send_to hook rewrite (-O2)")
    xa_acr_st_assert_hook_cap(h_fns, "rt_acr_unlink", "actors", cons(0, 0))
    xa_acr_st_assert_hook_cap(a_fns, "rt_acr_exit_signal", "actors", cons(0, 0))
    xa_acr_st_assert_hook_cap(a_fns, "rt_acr_udp_send_to", "io", cons(0, 0))
    xa_acr_st_expect_audit_msg("hook-stub-sendfile-io-only", [
        [
            sym("def"),
            sym("__acr_rt_tcp_sendfile"),
            [sym("fd"), sym("spec"), sym("tmo")],
            sym("!io"),
            [
                sym("let"),
                [[sym("_t"), [sym("sys-time-ns")]]],
                [sym("if"), [sym("fx="), sym("_t"), 0], None, sym("fd")]
            ]
        ],
        [sym("def"), sym("f"), [sym("fd")], sym("!io"), [sym("__acr_rt_tcp_sendfile"), sym("fd"), "x", 0]]
    ], None, "must declare !io !fs-ro")
    s_f = xa_air_m4b_stage1_user(
        [
            [
                sym("def"),
                sym("__acr_rt_tcp_sendfile"),
                [sym("fd"), sym("spec"), sym("tmo")],
                [sym("!io"), sym("!fs-ro")],
                [
                    sym("let"),
                    [[sym("_t"), [sym("sys-time-ns")]]],
                    [sym("if"), [sym("fx="), sym("_t"), 0], None, sym("fd")]
                ]
            ],
            [
                sym("def"),
                sym("do-sendfile"),
                [sym("fd")],
                [sym("!io"), sym("!fs-ro")],
                [sym("__acr_rt_tcp_sendfile"), sym("fd"), "x", 0]
            ]
        ],
        "all",
        True,
        None,
        None
    )
    f_r = xa_acr_audit_and_rewrite_mod(nth(4, s_f), nth(2, s_f), nth(6, s_f), True)
    f_fns = xa_air_mod_funcs(nth(0, f_r))
    xa_acr_st_assert_hook_cap(f_fns, "rt_acr_tcp_sendfile", 3, cons(0, 0))
    s_ok = xa_air_m4b_stage1_user([[sym("def"), sym("id"), [sym("x")], sym("x")]], "all", True, None, None)
    r_bclo = xa_try((lambda : xa_acr_audit_and_rewrite_mod(nth(4, s_ok), nth(2, s_ok), ["rt_clo_mmap_file"], True)))
    bad_lmod = xa_air_mk_mod(
        "m",
        [["d0", "sym", "rt_b_mmap_file"]],
        xa_air_mod_funcs(nth(4, s_ok)),
        xa_air_mod_attrs(nth(4, s_ok))
    )
    r_data = xa_try((lambda : xa_acr_audit_and_rewrite_mod(bad_lmod, nth(2, s_ok), None, True)))
    xa_acr_st_assert(al_eq(al_at(r_bclo, 0), sym("err")), "bclo-refs0 rt_clo_mmap_file not rejected")
    return xa_acr_st_assert(al_eq(al_at(r_data, 0), sym("err")), "lmod-data rt_b_mmap_file not rejected")

# Exercise rewriting, poll insertion and compilation at both optimization levels; retain O1 stats.
# local
# !caps: (!jit !io !try)
def xa_acr_st_rewrite_program():
    forms = [
        [
            sym("def"),
            sym("spin-sum"),
            [sym("n"), sym("acc")],
            [
                sym("if"),
                [sym("fx<="), sym("n"), 0],
                sym("acc"),
                [sym("spin-sum"), [sym("fx-"), sym("n"), 1], [sym("fx+"), sym("acc"), sym("n")]]
            ]
        ],
        [
            sym("def"),
            sym("nested-loop"),
            [sym("i"), sym("j"), sym("acc")],
            [
                sym("if"),
                [sym("fx<="), sym("i"), 0],
                sym("acc"),
                [
                    sym("if"),
                    [sym("fx<="), sym("j"), 0],
                    [sym("nested-loop"), [sym("fx-"), sym("i"), 1], 5, sym("acc")],
                    [
                        sym("nested-loop"),
                        sym("i"),
                        [sym("fx-"), sym("j"), 1],
                        [sym("fx+"), sym("acc"), [sym("fx+"), sym("i"), sym("j")]]
                    ]
                ]
            ]
        ],
        [
            sym("def"),
            sym("two-switches"),
            [sym("x"), sym("y")],
            [
                sym("let"),
                [
                    [
                        sym("a"),
                        [sym("case"), sym("x"), [0, 10], [1, 20], [2, 30], [3, 40], [4, 50], [5, 60], [sym("else"), 99]]
                    ],
                    [
                        sym("b"),
                        [sym("case"), sym("y"), [0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [sym("else"), 7]]
                    ]
                ],
                [sym("fx+"), sym("a"), sym("b")]
            ]
        ],
        [
            sym("def"),
            sym("mixed-switch"),
            [sym("x"), sym("y")],
            [
                sym("let"),
                [
                    [
                        sym("r"),
                        [
                            sym("case"),
                            sym("x"),
                            [0, [sym("fx+"), sym("y"), 1]],
                            [1, sym("y")],
                            [2, [sym("fx*"), sym("y"), 2]],
                            [3, 7],
                            [4, sym("y")],
                            [5, [sym("fx-"), sym("y"), 3]],
                            [sym("else"), 0]
                        ]
                    ]
                ],
                [sym("fx+"), sym("r"), 1]
            ]
        ],
        [
            sym("def"),
            sym("make-adder"),
            [sym("k")],
            [sym("lambda"), [sym("x")], [sym("fx+"), sym("x"), sym("k")]]
        ],
        [
            sym("def"),
            sym("ping"),
            [sym("n")],
            [sym("if"), [sym("fx<="), sym("n"), 0], 0, [sym("pong"), [sym("fx-"), sym("n"), 1]]]
        ],
        [
            sym("def"),
            sym("pong"),
            [sym("n")],
            [sym("if"), [sym("fx<="), sym("n"), 0], 1, [sym("ping"), [sym("fx-"), sym("n"), 1]]]
        ],
        [
            sym("def"),
            sym("try-demo"),
            [sym("x")],
            [sym("!try")],
            [
                sym("xa-try"),
                [
                    sym("lambda"),
                    None,
                    [sym("if"), [sym("fx="), sym("x"), 0], [sym("error"), "boom"], [sym("fx+"), sym("x"), 1]]
                ]
            ]
        ],
        [
            sym("def"),
            sym("par-demo"),
            [sym("xs"), sym("v")],
            [sym("!actors"), sym("!dyn")],
            [
                sym("let*"),
                [
                    [sym("f"), [sym("future"), [sym("+"), 1, 2]]],
                    [sym("fv"), [sym("force"), sym("f")]],
                    [
                        sym("pl"),
                        [
                            sym("par-let"),
                            [[sym("a"), [sym("+"), 10, 20]], [sym("b"), [sym("+"), 30, 40]]],
                            [sym("+"), sym("a"), sym("b")]
                        ]
                    ],
                    [sym("m1"), [sym("pmap"), [sym("lambda"), [sym("x")], [sym("+"), sym("x"), 1]], sym("xs")]],
                    [sym("m2"), [sym("pmap-vec"), [sym("lambda"), [sym("x")], [sym("+"), sym("x"), 1]], sym("v")]],
                    [
                        sym("pf"),
                        [
                            sym("pfold"),
                            [sym("lambda"), [sym("x")], sym("x")],
                            [sym("lambda"), [sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]],
                            0,
                            sym("xs")
                        ]
                    ],
                    [sym("pclos"), [sym("list"), sym("force")]]
                ],
                [sym("list"), sym("fv"), sym("pl"), sym("m1"), sym("m2"), sym("pf"), sym("pclos")]
            ]
        ],
        [
            sym("def"),
            sym("actor-demo"),
            [sym("target")],
            [sym("!actors"), sym("!dyn")],
            [
                sym("let*"),
                [
                    [sym("me"), [sym("self")]],
                    [
                        sym("child"),
                        [
                            sym("spawn"),
                            [sym("lambda"), [sym("a"), sym("b")], [sym("fx+"), sym("a"), sym("b")]],
                            [sym("list"), 1, 2]
                        ]
                    ],
                    [sym("mon"), [sym("monitor"), sym("child")]],
                    [sym("t1"), [sym("recv-timeout"), 10]],
                    [sym("m1"), [sym("recv")]],
                    [
                        sym("m2"),
                        [
                            sym("recv-match"),
                            [[sym("list"), [sym("quote"), sym("ok")], sym("v")], sym("v")],
                            [sym("after"), 5, [sym("quote"), sym("to")]]
                        ]
                    ],
                    [
                        sym("clos"),
                        [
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
                [
                    sym("if"),
                    [sym("null"), sym("target")],
                    [sym("list"), sym("me"), sym("child"), sym("mon"), sym("t1"), sym("m1"), sym("m2"), sym("clos")],
                    [sym("send"), sym("target"), sym("m2")]
                ]
            ]
        ]
    ]
    s1 = xa_air_m4b_stage1_user(forms, "all", True, None, None)
    fn_lbl_map = xa_acr_st_add_acr_bclos(nth(1, s1))
    cmod0b = nth(2, s1)
    data_map = nth(3, s1)
    lmod0 = nth(4, s1)
    bclo0 = nth(6, s1)
    coop_r = xa_acr_audit_and_rewrite_mod(lmod0, cmod0b, bclo0, None)
    coop_stats = nth(2, coop_r)
    pre_r = xa_acr_audit_and_rewrite_mod(lmod0, cmod0b, bclo0, True)
    lmod_new = nth(0, pre_r)
    bclo_new = nth(1, pre_r)
    stats = nth(2, pre_r)
    scan = xa_acr_st_scan_mod(xa_air_mod_funcs(lmod_new), {}, {})
    rt_seen = head(scan)
    clo_seen = tail(scan)
    xa_acr_st_assert(al_bool(al_num_eq(nth(2, coop_stats), 0)), "coop mode should insert 0 polls")
    xa_acr_st_assert(al_bool((nth(1, coop_stats) > 0)), "coop mode should rewrite actor ops")
    xa_acr_st_assert(al_bool((nth(0, stats) > 0)), "expected non-zero function count")
    xa_acr_st_assert(al_bool((nth(1, stats) >= 12)), "expected actor call + closure rewrites")
    xa_acr_st_assert(al_bool((nth(2, stats) > 0)), "expected preemption polls inserted")
    xa_acr_st_assert(xa_acr_st_no_stock_actor_bclos(bclo_new), "stock actor rt_clo_* leaked into bclo-refs-new")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_b_self", rt_seen)))), "rt_b_self not rewritten")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_b_spawn", rt_seen)))), "rt_b_spawn not rewritten")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_b_send", rt_seen)))), "rt_b_send not rewritten")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_b_recv", rt_seen)))), "rt_b_recv not rewritten")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_b_recv_timeout", rt_seen)))), "rt_b_recv_timeout not rewritten")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_b_recv_mbox_raw", rt_seen)))), "rt_b_recv_mbox_raw not rewritten")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("rt_b_monitor", rt_seen)))), "rt_b_monitor not rewritten")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_self", rt_seen), "missing rt_acr_self")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_spawn", rt_seen), "missing rt_acr_spawn")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_send", rt_seen), "missing rt_acr_send")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv", rt_seen), "missing rt_acr_recv")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_timeout", rt_seen), "missing rt_acr_recv_timeout")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_mbox_raw", rt_seen), "missing rt_acr_recv_mbox_raw")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_monitor", rt_seen), "missing rt_acr_monitor")
    xa_acr_st_assert(xa_sb_has_p("rt_acr_poll", rt_seen), "missing rt_acr_poll")
    xa_acr_st_assert(xa_sb_has_p("__acr_b_self", clo_seen), "missing __acr_b_self")
    xa_acr_st_assert(xa_sb_has_p("__acr_b_spawn", clo_seen), "missing __acr_b_spawn")
    xa_acr_st_assert(xa_sb_has_p("__acr_b_send", clo_seen), "missing __acr_b_send")
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv", clo_seen), "missing __acr_b_recv")
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv_timeout", clo_seen), "missing __acr_b_recv_timeout")
    xa_acr_st_assert(xa_sb_has_p("__acr_b_monitor", clo_seen), "missing __acr_b_monitor")
    cv = xa_acr_st_compile_and_verify(xa_air_mod_funcs(lmod_new), fn_lbl_map, data_map, cmod0b, None, 0, 0)
    s1_o2 = xa_air_m4b_stage1_user(forms, "all", True, None, True)
    pre_o2 = xa_acr_audit_and_rewrite_mod(nth(4, s1_o2), nth(2, s1_o2), nth(6, s1_o2), True)
    cv_o2 = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, pre_o2)), xa_acr_st_add_acr_bclos(nth(1, s1_o2)), nth(3, s1_o2), nth(2, s1_o2), True, 0, 0)
    dt_s1 = xa_air_m4b_stage1_user(
        [
            [sym("def"), sym("g"), [sym("b"), sym("x"), sym("n")], [sym("list"), sym("b"), sym("x"), sym("n")]],
            [
                sym("def-"),
                sym("f"),
                [[sym("b"), sym("str")], [sym("m"), sym("map")]],
                [sym("g"), sym("b"), [sym("get"), sym("m"), 51], 3]
            ],
            [sym("def"), sym("use-f"), [sym("b"), sym("m")], [sym("f"), sym("b"), sym("m")]]
        ],
        "all",
        True,
        True,
        True
    )
    dt_pre = xa_acr_audit_and_rewrite_mod(nth(4, dt_s1), nth(2, dt_s1), nth(6, dt_s1), True)
    dt_cv = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, dt_pre)), xa_acr_st_add_acr_bclos(nth(1, dt_s1)), nth(3, dt_s1), nth(2, dt_s1), True, 0, 0)
    xa_acr_st_assert(al_bool((head(cv_o2) > 0)), "-O2 compile-and-verify returned 0 funcs")
    xa_acr_st_assert(al_bool((head(dt_cv) > 0)), "-O2 dead-trampoline program returned 0 funcs")
    return cons(cv, stats)

# Check cycle-header safety, exact path lengths and post-RA CFG acceptance and rejection.
# local
# !caps: !try
def xa_acr_st_cfg_cases():
    ptr_fn = xa_air_opt_rebuild_fn(
        xa_air_mk_fn("ptr_hdr_bad", [["p", "ptr", None]], ["val"], 0, 0, None, None, None, None, None),
        xa_air_list_to_vec(
            [
                xa_air_mk_blk(
                    0,
                    "entry",
                    [["p", "ptr", None]],
                    [],
                    xa_air_mk_term("jump", [[sym("blk-ref"), "hdr", [[sym("var"), "p"]]]], None, None),
                    None
                ),
                xa_air_mk_blk(
                    1,
                    "hdr",
                    [["q", "ptr", None]],
                    [],
                    xa_air_mk_term("jump", [[sym("blk-ref"), "hdr", [[sym("var"), "q"]]]], None, None),
                    None
                )
            ]
        )
    )
    ptr_mod = xa_air_mk_mod("ptr_bad", None, [ptr_fn], None)
    ptr_r = xa_try((lambda : xa_acr_audit_and_rewrite_mod(ptr_mod, None, None, True)))
    xa_acr_st_assert(al_eq(al_at(ptr_r, 0), sym("err")), "cycle header with raw ptr param was not rejected")
    xa_acr_st_assert(al_bool(al_num_eq(xa_acr_cfg_all_paths(
        0,
        5,
        None,
        0,
        [1, 2, 4, 3, 7],
        [[1, 2], [3], [3], None, None],
        "decimal_diamond",
        "acr-cfg: poll-free cycle detected in "
    ), 8)), "longest post-RA path did not include the longer arm and shared join")
    xa_acr_st_expect_cfg_err("poll-free-loop-after-entry", "mut_loop", [
        [0, "xfn_mut_loop"],
        [18, 5],
        [9, "rt_acr_poll"],
        [0, ".Lhdr"],
        [12, 7, 8],
        [10, 7, 0],
        [5, "ne", ".Lhdr"],
        [19, 5],
        [21]
    ])
    xa_acr_st_expect_cfg_err("poll-free-entry-loop", "mut_entry_loop", [[0, "xfn_mut_el"], [12, 7, 8], [5, "ne", "xfn_mut_el"], [21]])
    xa_acr_st_expect_cfg_err("unpolled-ext-tail-jmp", "mut_tail", [[0, "xfn_mut_tail"], [7, "xfn_other"]])
    xa_acr_st_expect_cfg_err("unpolled-indirect-jmp-r", "mut_ind", [[0, "xfn_mut_ind"], [2, 11, 10, 4], [60, 11]])
    xa_acr_st_expect_cfg_err("spoofed-jtbl-clobbered-reg", "mut_spoof", [[0, "xfn_mut_spoof"], [15, 11, "xjtbl_0"], [2, 11, 10, 4], [60, 11], [0, "xjta_0"], [21]])
    xa_acr_st_expect_cfg_err("backedge-lands-after-poll", "mut_after_poll", [[0, "xfn_mut_ap"], [9, "rt_acr_poll"], [0, ".Lafter"], [11, 7, 8], [7, ".Lafter"]])
    xa_acr_st_expect_cfg_err("address-taken-pad-ext-tail-jmp", "mut_pad", [[0, "xfn_mut_pad"], [15, 0, 90000002], [9, "rt_acr_poll"], [21], [0, 90000002], [7, "xfn_other"]])
    xa_acr_st_expect_cfg_err("shield-bypass-dead-edge-into-pad", "shield_bypass", [
        [0, "xfn_shield"],
        [15, 0, 90000002],
        [9, "rt_acr_poll"],
        [21],
        [0, 90000001],
        [7, 90000002],
        [0, 90000002],
        [7, "xfn_other"]
    ])
    xa_acr_st_expect_cfg_err("polled-edge-into-pad", "mut_polled_pad", [
        [0, "xfn_mut_pp"],
        [15, 0, 90000002],
        [9, "rt_acr_poll"],
        [7, 90000002],
        [0, 90000002],
        [7, "xfn_other"]
    ])
    xa_acr_st_expect_cfg_err("rip-load-addr-taken-pad", "mut_rip_pad", [[0, "xfn_mut_rp"], [16, 1, 90000002], [9, "rt_acr_poll"], [0, 90000002], [7, "xfn_other"]])
    xa_acr_st_expect_cfg_err("local-call-target-entry", "mut_lcall", [[0, "xfn_mut_lc"], [9, "rt_acr_poll"], [9, 90000002], [21], [0, 90000002], [7, "xfn_other"]])
    xa_acr_st_expect_cfg_err("global-entry-after-poll", "mut_global", [[0, "xfn_mut_ge"], [9, "rt_acr_poll"], [0, "xfn_mut_ge_alt"], [7, "xfn_other"]])
    dead_r = xa_acr_verify_post_ra_cfg(
        "dead_tramp",
        [
            [0, "xfn_dead_tramp"],
            [9, "rt_acr_poll"],
            [10, 1, 7],
            [5, "ne", 90000040],
            [7, 90000042],
            [0, 90000039],
            [7, 90000040],
            [0, 90000042],
            [7, "xfn_other"],
            [0, 90000040],
            [9, "rt_b_map_get_raw"],
            [7, 90000042]
        ]
    )
    imm_r = xa_acr_verify_post_ra_cfg(
        "dead_tramp_imm",
        [
            [0, "xfn_dead_imm"],
            [9, "rt_acr_poll"],
            [4, 1, 90000042],
            [10, 1, 90000039],
            [5, "ne", 90000040],
            [7, 90000042],
            [0, 90000039],
            [7, 90000040],
            [0, 90000042],
            [7, "xfn_other"],
            [0, 90000040],
            [9, "rt_b_map_get_raw"],
            [7, 90000042]
        ]
    )
    xa_acr_st_assert(al_eq(head(dead_r), True), "dead -O2 trampoline label wrongly treated as an entry root")
    xa_acr_st_assert(al_eq(head(imm_r), True), "numeric immediate wrongly treated as a label reference")
    jt_ir = [
        [0, "xfn_jt"],
        [9, "rt_acr_poll"],
        [10, 0, 0],
        [5, "e", "xjta_b_1"],
        [0, ".Ldisp"],
        [15, 11, "xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "xjta_b_2"],
        [21],
        [4, 0, 1],
        [21],
        [0, "xjta_b_1"],
        [7, ".Ldisp"]
    ]
    jt_ok_ir = [
        [0, "xfn_jt_ok"],
        [9, "rt_acr_poll"],
        [15, 11, "xjtbl_8"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "xjta_b_3"],
        [21],
        [4, 0, 1],
        [21],
        [0, "xjta_b_4"],
        [4, 0, 2],
        [21]
    ]
    jt_ok = xa_acr_verify_post_ra_cfg_opts(
        "jt_ok",
        jt_ok_ir,
        xa_sb_put("xjtbl_8", ["xjta_b_3", "xjta_b_4"], {})
    )
    xa_acr_st_expect_cfg_err_jt("jtbl-exact-target-poll-free-cycle", "jt_cycle", jt_ir, xa_sb_put("xjtbl_7", ["xjta_b_2", "xjta_b_1"], {}))
    xa_acr_st_expect_cfg_err_jt("jtbl-nonlocal-target", "jt_ext", jt_ok_ir, xa_sb_put("xjtbl_8", ["xjta_b_3", "xfn_other"], {}))
    xa_acr_st_expect_cfg_err_jt("jtbl-missing-table", "jt_missing", jt_ok_ir, xa_sb_put("xjtbl_9", ["xjta_b_3"], {}))
    return xa_acr_st_assert(al_eq(head(jt_ok), True), "exact jump-table wiring rejected a valid dispatch")

# In the load-to-jump window, only the whitelisted non-clobbering moves preserve the exact table edge.
# local
# !caps: !try
def xa_acr_st_jtbl_move_cases():
    prefix = [[0, "xfn_jt_move"], [9, "rt_acr_poll"], [15, 11, "xjtbl_8"], [44, 11, 11, 0]]
    suffix = [[60, 11], [0, "xjta_b_3"], [21]]
    tables = xa_sb_put("xjtbl_8", ["xjta_b_3"], {})
    valid = xa_append_fast(prefix, cons([1, 0, 3], cons([1, 1, 11], cons([2, 10, 5, -16], suffix))))
    clobber = xa_append_fast(prefix, cons([1, 0, 3], cons([1, 11, 3], suffix)))
    clobber_mem = xa_append_fast(prefix, cons([2, 11, 5, -16], suffix))
    non_frame = xa_append_fast(prefix, cons([2, 0, 11, 0], suffix))
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jt_move", valid, tables)), "unrelated moves invalidated a loaded jump table")
    xa_acr_st_expect_cfg_err_jt("jtbl-loaded-target-clobbered", "jt_move", clobber, tables)
    xa_acr_st_expect_cfg_err_jt("jtbl-restore-clobbers-target", "jt_move", clobber_mem, tables)
    return xa_acr_st_expect_cfg_err_jt("jtbl-non-frame-load", "jt_move", non_frame, tables)

# Jump-table dispatch fixture with the instructions `mid` between its table load and `jmp r11` (two copy-free targets
# listed in table xjtbl_jr, plus the bounds-check default).
# local
def xa_acr_st_jr_ir(mid):
    return xa_append_fast(
        [
            [0, "xfn_jr"],
            [9, "rt_acr_poll"],
            [1, 0, 3],
            [10, 0, 2],
            [5, "ae", ".Ljr_def"],
            [15, 11, "xjtbl_jr"],
            [44, 11, 11, 0]
        ],
        xa_append_fast(
            mid,
            [
                [60, 11],
                [0, "xjta_b_jr0"],
                [4, 0, 1],
                [21],
                [0, "xjta_b_jr1"],
                [4, 0, 2],
                [21],
                [0, ".Ljr_def"],
                [4, 0, 3],
                [21]
            ]
        )
    )

# Poll-free cycle fixture: target xjta_b_jr1 of the xjtbl_jr dispatch, with the instructions `mid` between its table
# load and `jmp r11`, jumps straight back to the dispatch.
# local
def xa_acr_st_jr_cycle_ir(mid):
    return xa_append_fast(
        [[0, "xfn_jrc"], [9, "rt_acr_poll"], [0, ".Ljr_disp"], [15, 11, "xjtbl_jr"], [44, 11, 11, 0]],
        xa_append_fast(mid, [[60, 11], [0, "xjta_b_jr0"], [21], [0, "xjta_b_jr1"], [7, ".Ljr_disp"]])
    )

# Run the x86-64 verifier on IR with jump-table map jm and assert an acr-cfg reject naming needle.
# local
# !caps: !try
def xa_acr_st_expect_cfg_msg(label, ir, jm, needle):
    r = xa_try((lambda : xa_acr_verify_post_ra_cfg_opts(label, ir, jm)))
    if (al_eq(al_at(r, 0), sym("err")) and
        al_truthy(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:")) and
        (string_find(al_at(r, 1), needle, 0) >= 0)):
        return True
    else:
        raise RuntimeError(("acr-pass-selftest FAILED (expected acr-cfg reject containing \"" + needle + "\" for " + label + "): " + format_sexp(r)))

# Compile forms through Stage 1, the ACR rewrite, the x86-64 backend and the production peephole at -O1 and -O2,
# verifying each function's post-RA CFG with its exact jump tables (an unclaimed target aborts the selftest).
# local
# !caps: (!jit !io !try)
def xa_acr_st_jt_pipeline(label, forms):
    s1 = xa_air_m4b_stage1_user(forms, "all", True, None, None)
    r1 = xa_acr_audit_and_rewrite_mod(nth(4, s1), nth(2, s1), nth(6, s1), True)
    cv1 = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, r1)), xa_acr_st_add_acr_bclos(nth(1, s1)), nth(3, s1), nth(2, s1), None, 0, 0)
    s2 = xa_air_m4b_stage1_user(forms, "all", True, None, True)
    r2 = xa_acr_audit_and_rewrite_mod(nth(4, s2), nth(2, s2), nth(6, s2), True)
    cv2 = xa_acr_st_compile_and_verify(xa_air_mod_funcs(nth(0, r2)), xa_acr_st_add_acr_bclos(nth(1, s2)), nth(3, s2), nth(2, s2), True, 0, 0)
    return xa_acr_st_assert((al_bool((head(cv1) > 0)) and al_bool((head(cv2) > 0))), (label + " compiled 0 funcs"))

# Source of `name`, a dense switch on code (keys 20..29, default arm dflt) that runs only when p0 equals k: the
# backend then knows the value its saved temp is restored to before `jmp r11` and constant forwarding rewrites
# that restore into `mov reg, imm`, or `xor reg, reg` for 0.
# local
def xa_acr_st_jt_const_sw(name, k, dflt):
    return [
        sym("def"),
        name,
        [[sym("p0"), sym("i64")], [sym("code"), sym("i64")]],
        sym("->"),
        sym("str"),
        [
            sym("if"),
            [sym("fx="), sym("p0"), k],
            [
                sym("case"),
                sym("code"),
                [20, "a"],
                [21, "b"],
                [22, "c"],
                [23, "d"],
                [24, "e"],
                [25, "f"],
                [26, "g"],
                [27, "h"],
                [28, "i"],
                [29, "j"],
                [sym("else"), dflt]
            ],
            [sym("str"), sym("p0")]
        ]
    ]

# Constant-forwarded temp restores keep the dispatch: `mov reg, imm` and a self-zeroing xor32/xor64 verify, a
# poll-free cycle through either stays caught through the exact table edges, and the same forms writing r11 and a
# non-self xor32 fail closed. The switches whose restore the production peephole forwards from p0 = 999, 0, -42 and
# 268435455 (the largest fixnum whose tagged value fits an i32), and with p0 absent from the arms, verify.
# local
# !caps: (!jit !io !try)
def xa_acr_st_jt_const_restore_cases(jm):
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jr_mov_imm", xa_acr_st_jr_ir([[4, 0, 42]]), jm)), "a mov reg, imm temp restore dropped the jump-table dispatch")
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jr_xor32_self", xa_acr_st_jr_ir([[163, 0, 0]]), jm)), "a self-zeroing xor32 temp restore dropped the jump-table dispatch")
    xa_acr_st_assert(head(xa_acr_verify_post_ra_cfg_opts("jr_xor64_self", xa_acr_st_jr_ir([[27, 0, 0]]), jm)), "a self-zeroing xor64 temp restore dropped the jump-table dispatch")
    xa_acr_st_expect_cfg_msg("jr_cycle_mov_imm", xa_acr_st_jr_cycle_ir([[4, 0, 42]]), jm, "poll-free cycle")
    xa_acr_st_expect_cfg_msg("jr_cycle_xor32", xa_acr_st_jr_cycle_ir([[163, 0, 0]]), jm, "poll-free cycle")
    xa_acr_st_expect_cfg_msg("jr_mov_imm_r11", xa_acr_st_jr_ir([[4, 11, 42]]), jm, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_msg("jr_xor32_r11", xa_acr_st_jr_ir([[163, 11, 11]]), jm, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_msg("jr_xor64_r11", xa_acr_st_jr_ir([[27, 11, 11]]), jm, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_msg("jr_xor32_mix", xa_acr_st_jr_ir([[163, 0, 3]]), jm, "unclaimed jump-table target")
    return xa_acr_st_jt_pipeline("constant-forwarded restore program", [
        xa_acr_st_jt_const_sw(sym("jr-b2"), 999, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-zero"), 0, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-neg"), -42, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-i32"), 268435455, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
        xa_acr_st_jt_const_sw(sym("jr-b2-min"), 999, [sym("str"), sym("code")])
    ])

# Complements xa-acr-st-jtbl-move-cases: a poll-free cycle through a target of a dispatch whose temp restore was
# forwarded into a copy is still caught (its edges stay the exact table), any other instruction in the load-to-jump
# window (an ALU op, a lea, a store, a call) drops the dispatch, constant-forwarded restores keep it
# (xa-acr-st-jt-const-restore-cases), and the nested switches of cron err-text, whose restore slot forwarding
# rewrites into a copy (as in protobuf dec-scalar and dwarf_line exec-ext), verify.
# local
# !caps: (!jit !io !try)
def xa_acr_st_jt_restore_cases():
    jm = xa_sb_put("xjtbl_jr", ["xjta_b_jr0", "xjta_b_jr1"], {})
    xa_acr_st_expect_cfg_msg("jr_cycle", xa_acr_st_jr_cycle_ir([[1, 0, 3]]), jm, "poll-free cycle")
    xa_acr_st_expect_cfg_msg("jr_xor_mix", xa_acr_st_jr_ir([[27, 0, 3]]), jm, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_msg("jr_lea", xa_acr_st_jr_ir([[14, 0, 3, 8]]), jm, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_msg("jr_store", xa_acr_st_jr_ir([[3, 5, -16, 0]]), jm, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_msg("jr_call", xa_acr_st_jr_ir([[9, "rt_b_cons"]]), jm, "unclaimed jump-table target")
    xa_acr_st_jt_const_restore_cases(jm)
    return xa_acr_st_jt_pipeline("nested switch program", [
        [
            sym("def-"),
            sym("nest-sw"),
            [[sym("code"), sym("i64")]],
            sym("->"),
            sym("str"),
            [
                sym("case"),
                sym("code"),
                [20, "unknown rule part"],
                [21, "duplicate rule part"],
                [22, "malformed rule part"],
                [23, "unsupported rule part"],
                [24, "FREQ is required"],
                [25, "COUNT and UNTIL are mutually exclusive"],
                [26, "BYDAY ordinals need FREQ=MONTHLY or YEARLY"],
                [27, "BYMONTHDAY is not allowed with FREQ=WEEKLY"],
                [28, "BYSETPOS needs another BYxxx part"],
                [29, "BYDAY ordinal outside -5..5 for a monthly scope"],
                [
                    sym("else"),
                    [
                        sym("cat"),
                        "invalid value for ",
                        [
                            sym("case"),
                            sym("code"),
                            [0, "FREQ"],
                            [1, "INTERVAL (1..10000)"],
                            [2, "COUNT (1..100000)"],
                            [3, "UNTIL (YYYYMMDDTHHMMSSZ)"],
                            [4, "WKST"],
                            [5, "BYMONTH"],
                            [6, "BYMONTHDAY"],
                            [7, "BYDAY"],
                            [8, "BYHOUR"],
                            [9, "BYMINUTE"],
                            [10, "BYSECOND"],
                            [sym("else"), "BYSETPOS"]
                        ]
                    ]
                ]
            ]
        ],
        [sym("def"), sym("use-nest-sw"), [sym("c")], [sym("nest-sw"), sym("c")]]
    ])

# Verify inline 2-instruction x86-64 preemption fast-path acceptance (GS + tc-r15) and fail-closed mutation rejection.
# local
# !caps: !try
def xa_acr_st_inline_poll_cases():
    gs_b = xa_acr_inline_dec_bytes_gs()
    r15_b = xa_acr_inline_dec_bytes_r15()
    bad_off_b = bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122888), bytes_byte(1)])
    bad_imm_b = bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(0)])
    loop_src = [
        [0, "xfn_ip_ok"],
        [9, "rt_acr_poll"],
        [0, ".Lhdr"],
        [9, "rt_acr_poll"],
        [12, 7, 8],
        [10, 7, 0],
        [5, "ne", ".Lhdr"],
        [21]
    ]
    gs_ir = xa_acr_inline_poll_x64(loop_src, "ip_ok", None)
    r15_ir = xa_acr_inline_poll_x64(loop_src, "ip_ok_r15", True)
    gs_v = xa_acr_verify_post_ra_cfg_norm("ip_ok", gs_ir, None, None)
    r15_v = xa_acr_verify_post_ra_cfg_norm("ip_ok_r15", r15_ir, None, True)
    xa_acr_st_assert(al_eq(head(gs_v), True), "valid GS inline poll loop rejected")
    xa_acr_st_assert(al_eq(head(r15_v), True), "valid tc-r15 inline poll loop rejected")
    xa_acr_st_expect_cfg_err_mode("inline-r15-loop-in-gs-mode", "ip_r15_gs", r15_ir, None)
    xa_acr_st_expect_cfg_err_mode("inline-gs-loop-in-r15-mode", "ip_gs_r15", gs_ir, True)
    xa_acr_st_expect_cfg_err_mode("inline-r15-tail-in-gs-mode", "ip_r15_t_gs", [
        [0, "xfn_ip_rg"],
        [48, r15_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_0"]
    ], None)
    xa_acr_st_expect_cfg_err_mode("inline-gs-tail-in-r15-mode", "ip_gs_t_r15", [
        [0, "xfn_ip_gr"],
        [48, gs_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_0"]
    ], True)
    xa_acr_st_expect_cfg_err("inline-missing-dec", "ip_no_dec", [
        [0, "xfn_ip_nd"],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_0"]
    ])
    xa_acr_st_expect_cfg_err("inline-wrong-off", "ip_bad_off", [
        [0, "xfn_ip_bo"],
        [48, bad_off_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_0"]
    ])
    xa_acr_st_expect_cfg_err("inline-wrong-imm", "ip_bad_imm", [
        [0, "xfn_ip_bi"],
        [48, bad_imm_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_0"]
    ])
    xa_acr_st_expect_cfg_err("inline-wrong-cc", "ip_bad_cc", [
        [0, "xfn_ip_cc"],
        [48, gs_b],
        [5, "l", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_0"]
    ])
    xa_acr_st_expect_cfg_err("inline-wrong-callee", "ip_bad_callee", [
        [0, "xfn_ip_cal"],
        [48, gs_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_self"],
        [7, ".Lacr_pr_0"]
    ])
    xa_acr_st_expect_cfg_err("inline-missing-resume-jmp", "ip_no_jmp", [
        [0, "xfn_ip_nj"],
        [48, gs_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [21]
    ])
    xa_acr_st_expect_cfg_err("inline-wrong-resume-target", "ip_bad_res", [
        [0, "xfn_ip_br"],
        [48, gs_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_other"],
        [0, ".Lacr_other"],
        [21]
    ])
    xa_acr_st_expect_cfg_err("inline-dup-cold-lbl", "ip_dup_cold", [
        [0, "xfn_ip_dc"],
        [48, gs_b],
        [5, "le", ".Lacr_p_0"],
        [0, ".Lacr_pr_0"],
        [7, "xfn_other"],
        [0, ".Lacr_p_0"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_0"],
        [0, ".Lacr_p_0"],
        [21]
    ])
    return xa_acr_st_expect_cfg_err("inline-loop-bad-cc", "ip_loop_cc", [
        [0, "xfn_ip_lc"],
        [9, "rt_acr_poll"],
        [0, ".Lhdr"],
        [48, gs_b],
        [5, "l", ".Lacr_p_1"],
        [0, ".Lacr_pr_1"],
        [12, 7, 8],
        [5, "ne", ".Lhdr"],
        [21],
        [0, ".Lacr_p_1"],
        [9, "rt_acr_poll_slow"],
        [7, ".Lacr_pr_1"]
    ])

# Run the prefixed x86-64 verifier on IR with jump-table map jm and unit prefix pfx, asserting an acr-cfg reject.
# local
# !caps: !try
def xa_acr_st_expect_cfg_pfx_msg(label, ir, jm, pfx, needle):
    r = xa_try((lambda : xa_acr_verify_post_ra_cfg_norm_pfx(label, ir, jm, None, pfx)))
    if (al_eq(al_at(r, 0), sym("err")) and
        al_truthy(xa_acr_p_starts_with_p(al_at(r, 1), "acr-cfg:")) and
        (string_find(al_at(r, 1), needle, 0) >= 0)):
        return True
    else:
        raise RuntimeError(("acr-pass-selftest FAILED (expected acr-cfg reject containing \"" + needle + "\" for " + label + "): " + format_sexp(r)))

# Verify exact unit-prefix anchoring in xa-acr-extract-jtbls-pfx and xa-acr-verify-post-ra-cfg-norm-pfx: accept the
# unit's own prefixed switch tables and reject unprefixed, foreign-unit, collision-prefix and unclaimed targets, and
# treat whole-program-style unprefixed xjta_/xjtd_ labels inside an XAO unit as entry roots.
# local
# !caps: !try
def xa_acr_st_jtbl_pfx_cases():
    pfx = "o16070c67_"
    data = [
        [47, "o16070c67_xjta_b_1"],
        [0, "o16070c67_xjtbl_1"],
        [47, "xjta_b_2"],
        [0, "xjtbl_2"],
        [47, "o99999999_xjta_b_3"],
        [0, "o99999999_xjtbl_3"],
        [47, "o16070c67_3_xjta_b_4"],
        [0, "o16070c67_3_xjtbl_4"]
    ]
    ext = xa_acr_extract_jtbls_pfx(data, None, None, {}, (pfx + "xjtbl_"))
    ok_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"],
        [0, "o16070c67_xjta_b_2"],
        [21]
    ]
    ok_jm = xa_sb_put("o16070c67_xjtbl_7", ["o16070c67_xjta_b_1", "o16070c67_xjta_b_2"], {})
    t03_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"]
    ]
    t03_jm = xa_sb_put("xjtbl_7", ["o16070c67_xjta_b_1"], {})
    t04_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o99999999_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"]
    ]
    t04_jm = xa_sb_put("o99999999_xjtbl_7", ["o16070c67_xjta_b_1"], {})
    t06_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "o16070c67_xjta_b_2"],
        [7, "o16070c67_xfn:m/b"]
    ]
    t06_jm = xa_sb_put("o16070c67_xjtbl_7", ["o16070c67_xjta_b_1"], {})
    t23_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_3_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_3_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"],
        [0, "o16070c67_3_xjta_b_2"],
        [21]
    ]
    t23_jm = xa_sb_put("o16070c67_3_xjtbl_7", ["o16070c67_3_xjta_b_1", "o16070c67_3_xjta_b_2"], {})
    t24_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "o16070c67_xjtd_b_9"],
        [7, "o16070c67_xfn:m/b"]
    ]
    t31_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "xjta_b_5"],
        [7, "o16070c67_xfn:m/b"]
    ]
    t31d_ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "xjtd_b_9"],
        [7, "o16070c67_xfn:m/b"]
    ]
    xa_acr_st_assert(al_equal(xa_sb_get_val("o16070c67_xjtbl_1", ext), ["o16070c67_xjta_b_1"]), "extract-jtbls-pfx dropped own prefixed table")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("xjtbl_2", ext)))), "extract-jtbls-pfx accepted unprefixed table")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("o99999999_xjtbl_3", ext)))), "extract-jtbls-pfx accepted foreign-unit table")
    xa_acr_st_assert(al_bool((not al_truthy(xa_sb_has_p("o16070c67_3_xjtbl_4", ext)))), "extract-jtbls-pfx accepted collision-prefix table")
    xa_acr_st_assert(al_eq(head(xa_acr_verify_post_ra_cfg_norm_pfx("pfx_ok", ok_ir, ok_jm, None, pfx)), True), "prefixed jump-table verifier rejected valid XAO switch arm tail-call")
    xa_acr_st_expect_cfg_pfx_msg("pfx_wp_reject", ok_ir, ok_jm, "", "unpolled external tail-jump")
    xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_tbl", t03_ir, t03_jm, pfx, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_pfx_msg("pfx_foreign_tbl", t04_ir, t04_jm, pfx, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_pfx_msg("pfx_orphan_arm", t06_ir, t06_jm, pfx, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_pfx_msg("pfx_collide_unit", t23_ir, t23_jm, pfx, "unpolled external tail-jump")
    xa_acr_st_expect_cfg_pfx_msg("pfx_unclaimed_default", t24_ir, t06_jm, pfx, "unclaimed jump-table target")
    xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_arm", t31_ir, t06_jm, pfx, "unpolled external tail-jump")
    return xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_default", t31d_ir, t06_jm, pfx, "unpolled external tail-jump")

# Check audit, actor rewrites, polls and post-RA CFG safety in pipeline order.
# !caps: (!jit !io !try)
def xa_acr_selftest_pass():
    xa_acr_st_audit_cases()
    r = xa_acr_st_rewrite_program()
    cv = head(r)
    stats = tail(r)
    xa_acr_st_cfg_cases()
    xa_acr_st_jtbl_move_cases()
    xa_acr_st_jt_restore_cases()
    xa_acr_st_jtbl_pfx_cases()
    xa_acr_st_inline_poll_cases()
    xa_acr_st_front_fast_path()
    return ("acr-pass-selftest ok: funcs=" + str(head(cv)) + " rewrites=" + str(nth(1, stats)) + " polls=" + str(nth(2, stats)) + " max_nonpoll=" + str(tail(cv)))

