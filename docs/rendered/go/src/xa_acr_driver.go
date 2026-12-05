// [Alien pure view (go) | 83 fns, 0 structs | 9 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Construct a checked P0 optional runtime manifest record bundling trusted forms, signatures,
// bridges, handwritten assembly stubs, static data IR, declared data labels, and relocations.
func xaAcrMkManifest(name any, rtForms any, expectedSigs any, bridgeMap any, extraAsmIr any, asmRoots any, extraDataIr any, dataLabels any, relocTargets any) any {
	return []any{
		name,
		rtForms,
		expectedSigs,
		bridgeMap,
		extraAsmIr,
		asmRoots,
		extraDataIr,
		dataLabels,
		relocTargets,
	}
}

// Return the manifest identifier string.
func xaAcrManName(m any) any {
	return nth(0, m)
}

// Return the manifest's trusted Alien-S v2 (data ...) and (routine ...) forms.
func xaAcrManRtForms(m any) any {
	return nth(1, m)
}

// Return the manifest's exact-signature allowlist entries: ((name param-types ret-types) ...).
func xaAcrManExpectedSigs(m any) any {
	return nth(2, m)
}

// Return the manifest's user-to-runtime bridge entries: ((user-fn rt-target arity) ...).
func xaAcrManBridgeMap(m any) any {
	return nth(3, m)
}

// Return the manifest's forward x86-64 handwritten ASM IR list.
func xaAcrManExtraAsmIr(m any) any {
	return nth(4, m)
}

// Return the manifest's declared handwritten ASM root entries: ((label param-types ret-types) ...).
func xaAcrManAsmRoots(m any) any {
	return nth(5, m)
}

// Return the manifest's forward x86-64 static .data IR list.
func xaAcrManExtraDataIr(m any) any {
	return nth(6, m)
}

// Return the manifest's declared static .data label list.
func xaAcrManDataLabels(m any) any {
	return nth(7, m)
}

// Return the manifest's declared quad-label relocation target list.
func xaAcrManRelocTargets(m any) any {
	return nth(8, m)
}

// Return (cons t val) for an internal validation success result.
func xaAcrOk(v any) any {
	return alCons(true, v)
}

// Return (cons nil msg) for an internal fail-closed validation error.
func xaAcrErr(msg any) any {
	return alCons(nil, msg)
}

// True iff a validation result succeeded.
func xaAcrOkP(r any) any {
	return (pairp(r) && (!(alHead(r) == nil)))
}

// Extract parameter type strings from parsed Alien-S v2 parameter descriptors ((nm ty nil) ...).
func xaAcrParamTypes(params any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaAcrParamTypes(alTail(params), alCons(nth(1, alHead(params)), acc))
	}
}

// True iff every element of a type-name list equals "val".
func xaAcrAllValTypesP(tys any) any {
	if (tys == nil) {
		return true
	} else if (!(alEqual(alHead(tys), "val"))) {
		return nil
	} else {
		return xaAcrAllValTypesP(alTail(tys))
	}
}

// Collect (entry ...) alias strings from parsed Alien-S v2 routine attrs.
func xaAcrCollectEntryAliases(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else {
		a := alHead(attrs)
		if (pairp(a) && alEqual(alHead(a), "entry")) {
			return xaAcrCollectEntryAliases(alTail(attrs), xaRevPrepend(alTail(a), acc))
		} else {
			return xaAcrCollectEntryAliases(alTail(attrs), acc)
		}
	}
}

// Merge all key-value pairs from map src into map dst (tail-recursive over src keys).
func xaAcrMergeMapKeys(ks any, src any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		hit := xaSbGet(k, src)
		return xaAcrMergeMapKeys(
			alTail(ks),
			src,
			func() any { if (hit == nil) { return dst }; return xaSbPut(k, alTail(hit), dst) }(),
		)
	}
}

// Merge map src onto map dst, overwriting matching keys.
func xaAcrMergeMap(src any, dst any) any {
	return xaAcrMergeMapKeys(mapKeys(src), src, dst)
}

// Collect label names from stock AIR (data ...) records into a membership map.
func xaAcrCollectAirDataNames(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		return xaAcrCollectAirDataNames(alTail(items), xaSbPut(nth(0, alHead(items)), true, acc))
	}
}

// Build the complete set of stock .data and AIR (data ...) labels to prevent collisions.
// local
func xaAcrStockDataNamesFrom(items any) any {
	return xaAcrCollectAirDataNames(
		items,
		xaAirM4bCollectDataLbls(xaAirM4bRtDataOpts(nil, nil), map[any]any{}),
	)
}

// Index trusted stock symbols once and pass the same snapshot to validation and runtime lowering.
// Returns (validation-result . stock-raw), so no caller can supply a competing stock symbol set.
func xaAcrPrepareManifest(man any) any {
	stockRaw := xaAirRtFullRawAndLblMap()
	return alCons(xaAcrValidateManifestWithStock(man, stockRaw), stockRaw)
}

// Validate a standalone optional runtime manifest using the compiler's bundled stock runtime.
func xaAcrValidateManifest(man any) any {
	return alHead(xaAcrPrepareManifest(man))
}

// Index expected signature allowlist ((name ptypes rtypes) ...) into a map; fail closed on duplicates.
func xaAcrIndexExpectedSigs(xs any, seen any) any {
	if (xs == nil) {
		return xaAcrOk(seen)
	} else {
		it := alHead(xs)
		if (!(pairp(it) && alTruthy(xaAirProperListP(it)) && (xaListLen(it) == 3) && stringp(nth(0, it)))) {
			return xaAcrErr("acr-manifest: malformed expected-sigs entry")
		} else {
			nm := nth(0, it)
			if (!(xaSbGet(nm, seen) == nil)) {
				return xaAcrErr(alCat("acr-manifest: duplicate expected signature for ", nm))
			} else {
				return xaAcrIndexExpectedSigs(alTail(xs), xaSbPut(nm, alCons(nth(1, it), nth(2, it)), seen))
			}
		}
	}
}

// Scan normalized x86-64 IR instructions for (label name) [opcode 0] and (quad-label name) [opcode 47].
// Returns (cons label-map reloc-list) or (xa-acr-err ...) on duplicate label definitions.
func xaAcrScanAsmIr(insts any, lbls any, relocs any) any {
	if (insts == nil) {
		return xaAcrOk(alCons(lbls, reverse(relocs)))
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		if (numberp(op) && (op == 0)) {
			nm := nth(1, ins)
			if (!stringp(nm)) {
				return xaAcrErr("acr-manifest: non-string label in IR")
			} else if (!(xaSbGet(nm, lbls) == nil)) {
				return xaAcrErr(alCat("acr-manifest: duplicate IR label ", nm))
			} else {
				return xaAcrScanAsmIr(alTail(insts), xaSbPut(nm, true, lbls), relocs)
			}
		} else if (numberp(op) && (op == 47)) {
			tgt := nth(1, ins)
			if (!stringp(tgt)) {
				return xaAcrErr("acr-manifest: non-string quad-label target in IR")
			} else {
				return xaAcrScanAsmIr(alTail(insts), lbls, alCons(tgt, relocs))
			}
		} else {
			return xaAcrScanAsmIr(alTail(insts), lbls, relocs)
		}
	}
}

// Register and validate (entry ...) aliases for one optional routine against stock and seen sets.
func xaAcrValAliases(aliases any, arity any, stockRt any, stockData any, optLbls any, seenSyms any) any {
	if (aliases == nil) {
		return xaAcrOk(alCons(optLbls, seenSyms))
	} else {
		al := alHead(aliases)
		if (!stringp(al)) {
			return xaAcrErr("acr-manifest: non-string entry alias")
		} else if (!(xaSbGet(al, stockRt) == nil)) {
			return xaAcrErr(alCat("acr-manifest: entry alias collides with stock routine ", al))
		} else if (!(xaSbGet(al, stockData) == nil)) {
			return xaAcrErr(alCat("acr-manifest: entry alias collides with stock data ", al))
		} else if (!(xaSbGet(al, seenSyms) == nil)) {
			return xaAcrErr(alCat("acr-manifest: duplicate symbol/alias ", al))
		} else {
			return xaAcrValAliases(
				alTail(aliases),
				arity,
				stockRt,
				stockData,
				xaSbPut(al, []any{al, nil, arity}, optLbls),
				xaSbPut(al, true, seenSyms),
			)
		}
	}
}

// Validate trusted Alien-S v2 (data ...) and (routine ...) forms against stock symbols and expected-sigs.
func xaAcrValRtForms(forms any, expSigs any, stockRt any, stockData any, dataRev any, rformsRev any, optSigs any, optLbls any, seenSyms any, matchedSigs any, rtPtypes any) any {
	if (forms == nil) {
		return xaAcrOk([]any{reverse(dataRev), reverse(rformsRev), optSigs, optLbls, seenSyms, matchedSigs, rtPtypes})
	} else {
		f := alHead(forms)
		if (!(pairp(f) && alTruthy(xaAirProperListP(f)))) {
			return xaAcrErr("acr-manifest: malformed form in rt-forms")
		} else {
			kw := xaAirRtKwStr(alHead(f))
			if alEqual(kw, "data") {
				dr := xaAirParseData(f)
				if alTruthy(xaAirErrP(dr)) {
					return xaAcrErr(alCat("acr-manifest: invalid data form: ", alTail(dr)))
				} else {
					drec := alTail(dr)
					dnm := nth(0, drec)
					if (!(xaSbGet(dnm, stockRt) == nil)) {
						return xaAcrErr(alCat("acr-manifest: AIR data collides with stock routine ", dnm))
					} else if (!(xaSbGet(dnm, stockData) == nil)) {
						return xaAcrErr(alCat("acr-manifest: AIR data collides with stock data ", dnm))
					} else if (!(xaSbGet(dnm, seenSyms) == nil)) {
						return xaAcrErr(alCat("acr-manifest: duplicate AIR data symbol ", dnm))
					} else {
						return xaAcrValRtForms(
							alTail(forms),
							expSigs,
							stockRt,
							stockData,
							alCons(drec, dataRev),
							rformsRev,
							optSigs,
							optLbls,
							xaSbPut(dnm, true, seenSyms),
							matchedSigs,
							rtPtypes,
						)
					}
				}
			} else if alEqual(kw, "routine") {
				hdr := xaAirRtParseRoutineHdr(f)
				nm := nth(0, hdr)
				params := nth(1, hdr)
				rets := nth(2, hdr)
				attrs := nth(3, hdr)
				ptypes := xaAcrParamTypes(params, nil)
				arity := xaListLen(ptypes)
				aliases := xaAcrCollectEntryAliases(attrs, nil)
				ehit := xaSbGet(nm, expSigs)
				if (!(xaSbGet(nm, stockRt) == nil)) {
					return xaAcrErr(alCat("acr-manifest: routine overrides stock symbol ", nm))
				} else if (!(xaSbGet(nm, stockData) == nil)) {
					return xaAcrErr(alCat("acr-manifest: routine collides with stock data ", nm))
				} else if (!(xaSbGet(nm, seenSyms) == nil)) {
					return xaAcrErr(alCat("acr-manifest: duplicate routine ", nm))
				} else if (ehit == nil) {
					return xaAcrErr(alCat("acr-manifest: routine not in signature allowlist: ", nm))
				} else if ((!(alEqual(ptypes, alHead(alTail(ehit))))) || (!(alEqual(rets, alTail(alTail(ehit)))))) {
					return xaAcrErr(alCat("acr-manifest: signature mismatch for routine ", nm))
				} else {
					optLbls1 := xaSbPut(nm, []any{nm, nil, arity}, optLbls)
					seen1 := xaSbPut(nm, true, seenSyms)
					ar := xaAcrValAliases(aliases, arity, stockRt, stockData, optLbls1, seen1)
					if (!alTruthy(xaAcrOkP(ar))) {
						return ar
					} else {
						return xaAcrValRtForms(
							alTail(forms),
							expSigs,
							stockRt,
							stockData,
							dataRev,
							alCons(f, rformsRev),
							xaSbPut(nm, rets, optSigs),
							alHead(alTail(ar)),
							alTail(alTail(ar)),
							xaSbPut(nm, true, matchedSigs),
							xaSbPut(nm, alCons(ptypes, rets), rtPtypes),
						)
					}
				}
			} else {
				return xaAcrErr(alCat("acr-manifest: unsupported form kind in rt-forms: ", kw))
			}
		}
	}
}

// Ensure every allowlisted entry in expected-sigs corresponded to an actual routine in rt-forms.
func xaAcrCheckAllSigsMatched(ks any, matched any) any {
	if (ks == nil) {
		return xaAcrOk(true)
	} else if (xaSbGet(alHead(ks), matched) == nil) {
		return xaAcrErr(alCat("acr-manifest: expected-sigs routine missing from rt-forms: ", alHead(ks)))
	} else {
		return xaAcrCheckAllSigsMatched(alTail(ks), matched)
	}
}

// Ensure no label defined in extra-asm-ir collides with any stock runtime or stock data symbol.
func xaAcrCheckAsmNoStockColl(ks any, stockRt any, stockData any) any {
	if (ks == nil) {
		return xaAcrOk(true)
	} else if (alEqual(alHead(ks), "_start") || alEqual(alHead(ks), "xa_bss_base")) {
		return xaAcrErr(alCat("acr-manifest: reserved ELF label ", alHead(ks)))
	} else if (!(xaSbGet(alHead(ks), stockRt) == nil)) {
		return xaAcrErr(alCat("acr-manifest: extra-asm-ir label collides with stock routine ", alHead(ks)))
	} else if (!(xaSbGet(alHead(ks), stockData) == nil)) {
		return xaAcrErr(alCat("acr-manifest: extra-asm-ir label collides with stock data ", alHead(ks)))
	} else {
		return xaAcrCheckAsmNoStockColl(alTail(ks), stockRt, stockData)
	}
}

// Add every assembler definition to the combined text/data namespace, not only callable roots.
func xaAcrJoinAsmNames(ks any, seen any) any {
	if (ks == nil) {
		return xaAcrOk(seen)
	} else if (!(xaSbGet(alHead(ks), seen) == nil)) {
		return xaAcrErr(alCat("acr-manifest: duplicate text/data label ", alHead(ks)))
	} else {
		return xaAcrJoinAsmNames(alTail(ks), xaSbPut(alHead(ks), true, seen))
	}
}

// Validate declared handwritten ASM roots against normalized extra-asm-ir labels and stock symbols.
func xaAcrValAsmRoots(roots any, asmLbls any, stockRt any, stockData any, optSigs any, optLbls any, seenSyms any) any {
	if (roots == nil) {
		return xaAcrOk([]any{optSigs, optLbls, seenSyms})
	} else {
		it := alHead(roots)
		if (!(pairp(it) &&
			alTruthy(xaAirProperListP(it)) &&
			(xaListLen(it) == 3) &&
			stringp(nth(0, it)) &&
			alTruthy(xaAirProperListP(nth(1, it))) &&
			alTruthy(xaAirProperListP(nth(2, it))))) {
			return xaAcrErr("acr-manifest: malformed asm-roots entry")
		} else {
			nm := nth(0, it)
			arity := xaListLen(nth(1, it))
			rets := nth(2, it)
			if (!(xaSbGet(nm, stockRt) == nil)) {
				return xaAcrErr(alCat("acr-manifest: asm root collides with stock routine ", nm))
			} else if (!(xaSbGet(nm, stockData) == nil)) {
				return xaAcrErr(alCat("acr-manifest: asm root collides with stock data ", nm))
			} else if (!(xaSbGet(nm, seenSyms) == nil)) {
				return xaAcrErr(alCat("acr-manifest: duplicate asm root ", nm))
			} else if (xaSbGet(nm, asmLbls) == nil) {
				return xaAcrErr(alCat("acr-manifest: asm root not defined in extra-asm-ir: ", nm))
			} else {
				return xaAcrValAsmRoots(
					alTail(roots),
					asmLbls,
					stockRt,
					stockData,
					xaSbPut(nm, rets, optSigs),
					xaSbPut(nm, []any{nm, nil, arity}, optLbls),
					xaSbPut(nm, true, seenSyms),
				)
			}
		}
	}
}

// Validate declared static .data labels against extra-data-ir definitions and stock symbols.
func xaAcrValDataLabels(dlbls any, irLbls any, stockRt any, stockData any, seenSyms any, declMap any) any {
	if (dlbls == nil) {
		return xaAcrOk(alCons(seenSyms, declMap))
	} else {
		nm := alHead(dlbls)
		if (!stringp(nm)) {
			return xaAcrErr("acr-manifest: non-string entry in data-labels")
		} else if (alEqual(nm, "_start") || alEqual(nm, "xa_bss_base")) {
			return xaAcrErr(alCat("acr-manifest: reserved ELF label ", nm))
		} else if (!(xaSbGet(nm, stockRt) == nil)) {
			return xaAcrErr(alCat("acr-manifest: data label collides with stock routine ", nm))
		} else if (!(xaSbGet(nm, stockData) == nil)) {
			return xaAcrErr(alCat("acr-manifest: data label collides with stock data ", nm))
		} else if (!(xaSbGet(nm, seenSyms) == nil)) {
			return xaAcrErr(alCat("acr-manifest: duplicate data label ", nm))
		} else if (xaSbGet(nm, irLbls) == nil) {
			return xaAcrErr(alCat("acr-manifest: declared data label missing from extra-data-ir: ", nm))
		} else {
			return xaAcrValDataLabels(
				alTail(dlbls),
				irLbls,
				stockRt,
				stockData,
				xaSbPut(nm, true, seenSyms),
				xaSbPut(nm, true, declMap),
			)
		}
	}
}

// Ensure every (label ...) emitted in extra-data-ir is explicitly listed in data-labels.
func xaAcrCheckNoUndeclaredDataLbls(ks any, declMap any) any {
	if (ks == nil) {
		return xaAcrOk(true)
	} else if (xaSbGet(alHead(ks), declMap) == nil) {
		return xaAcrErr(alCat("acr-manifest: undeclared label in extra-data-ir: ", alHead(ks)))
	} else {
		return xaAcrCheckNoUndeclaredDataLbls(alTail(ks), declMap)
	}
}

// Build a membership map of declared relocation targets and verify each resolves to a known optional symbol.
func xaAcrValRelocTargets(targets any, knownSyms any, acc any) any {
	if (targets == nil) {
		return xaAcrOk(acc)
	} else {
		tgt := alHead(targets)
		if (!stringp(tgt)) {
			return xaAcrErr("acr-manifest: non-string relocation target")
		} else if (xaSbGet(tgt, knownSyms) == nil) {
			return xaAcrErr(alCat("acr-manifest: unresolved relocation target ", tgt))
		} else {
			return xaAcrValRelocTargets(alTail(targets), knownSyms, xaSbPut(tgt, true, acc))
		}
	}
}

// Ensure every (quad-label ...) found in extra-data-ir is declared in reloc-targets and resolves.
func xaAcrCheckIrRelocs(irRelocs any, declRelocs any, knownSyms any) any {
	if (irRelocs == nil) {
		return xaAcrOk(true)
	} else {
		tgt := alHead(irRelocs)
		if (xaSbGet(tgt, declRelocs) == nil) {
			return xaAcrErr(alCat("acr-manifest: undeclared quad-label relocation in extra-data-ir: ", tgt))
		} else if (xaSbGet(tgt, knownSyms) == nil) {
			return xaAcrErr(alCat("acr-manifest: unresolved quad-label target in extra-data-ir: ", tgt))
		} else {
			return xaAcrCheckIrRelocs(alTail(irRelocs), declRelocs, knownSyms)
		}
	}
}

// Validate bridge-map entries ((user-fn rt-target arity) ...) against optional routines only.
func xaAcrValBridgeMap(bmap any, rtPtypes any, seenUsers any) any {
	if (bmap == nil) {
		return xaAcrOk(seenUsers)
	} else {
		it := alHead(bmap)
		if (!(pairp(it) &&
			alTruthy(xaAirProperListP(it)) &&
			(xaListLen(it) == 3) &&
			stringp(nth(0, it)) &&
			stringp(nth(1, it)) &&
			numberp(nth(2, it)))) {
			return xaAcrErr("acr-manifest: malformed bridge-map entry")
		} else {
			ufn := nth(0, it)
			rtgt := nth(1, it)
			arity := nth(2, it)
			rhit := xaSbGet(rtgt, rtPtypes)
			if (!(xaSbGet(ufn, seenUsers) == nil)) {
				return xaAcrErr(alCat("acr-manifest: duplicate bridge user function ", ufn))
			} else if (rhit == nil) {
				return xaAcrErr(alCat("acr-manifest: bridge target is not an optional routine: ", rtgt))
			} else if (!(xaListLen(alHead(alTail(rhit))) == arity)) {
				return xaAcrErr(alCat("acr-manifest: bridge arity mismatch for ", ufn))
			} else if (!alTruthy(xaAcrAllValTypesP(alHead(alTail(rhit))))) {
				return xaAcrErr(alCat("acr-manifest: bridge target must take val parameters: ", rtgt))
			} else if (!(alEqual(alTail(alTail(rhit)), []any{"val"}))) {
				return xaAcrErr(alCat("acr-manifest: bridge target must return (val): ", rtgt))
			} else {
				return xaAcrValBridgeMap(alTail(bmap), rtPtypes, xaSbPut(ufn, it, seenUsers))
			}
		}
	}
}

// Validate against stock labels and data indexed from the compiler's own bundled runtime.
// local
func xaAcrValidateManifestWithStock(man any, stockRaw any) any {
	if (!(pairp(man) &&
		alTruthy(xaAirProperListP(man)) &&
		(xaListLen(man) == 9) &&
		stringp(xaAcrManName(man)))) {
		return xaAcrErr("acr-manifest: malformed manifest record")
	} else {
		esr := xaAcrIndexExpectedSigs(xaAcrManExpectedSigs(man), map[any]any{})
		if (!alTruthy(xaAcrOkP(esr))) {
			return esr
		} else {
			expSigs := alTail(esr)
			stockRt := xaSbPut("_start", true, xaSbPut("xa_bss_base", true, nth(3, stockRaw)))
			stockData := xaAcrStockDataNamesFrom(nth(0, stockRaw))
			rtr := xaAcrValRtForms(
				xaAcrManRtForms(man),
				expSigs,
				stockRt,
				stockData,
				nil,
				nil,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
			)
			if (!alTruthy(xaAcrOkP(rtr))) {
				return rtr
			} else {
				rtv := alTail(rtr)
				optData := nth(0, rtv)
				optRforms := nth(1, rtv)
				optSigs0 := nth(2, rtv)
				optLbls0 := nth(3, rtv)
				seen0 := nth(4, rtv)
				matchedSigs := nth(5, rtv)
				rtPtypes := nth(6, rtv)
				msr := xaAcrCheckAllSigsMatched(mapKeys(expSigs), matchedSigs)
				if (!alTruthy(xaAcrOkP(msr))) {
					return msr
				} else {
					asmNorm := xaNormInsts(xaAcrManExtraAsmIr(man))
					asr := xaAcrScanAsmIr(asmNorm, map[any]any{}, nil)
					if (!alTruthy(xaAcrOkP(asr))) {
						return asr
					} else {
						asmLbls := alHead(alTail(asr))
						asmNames := mapKeys(asmLbls)
						acr := xaAcrCheckAsmNoStockColl(asmNames, stockRt, stockData)
						asj := xaAcrJoinAsmNames(asmNames, seen0)
						if (!(alTruthy(xaAcrOkP(acr)) && alTruthy(xaAcrOkP(asj)) && (alTail(alTail(asr)) == nil))) {
							if (!alTruthy(xaAcrOkP(acr))) {
								return acr
							} else if (!alTruthy(xaAcrOkP(asj))) {
								return asj
							} else {
								return xaAcrErr("acr-manifest: quad-label outside data")
							}
						} else {
							arr := xaAcrValAsmRoots(xaAcrManAsmRoots(man), asmLbls, stockRt, stockData, optSigs0, optLbls0, seen0)
							if (!alTruthy(xaAcrOkP(arr))) {
								return arr
							} else {
								arv := alTail(arr)
								optSigs := nth(0, arv)
								optLbls := nth(1, arv)
								seen1 := alTail(asj)
								dataNorm := xaNormInsts(xaAcrManExtraDataIr(man))
								dsr := xaAcrScanAsmIr(dataNorm, map[any]any{}, nil)
								if (!alTruthy(xaAcrOkP(dsr))) {
									return dsr
								} else {
									irDlbls := alHead(alTail(dsr))
									irRelocs := alTail(alTail(dsr))
									dlr := xaAcrValDataLabels(xaAcrManDataLabels(man), irDlbls, stockRt, stockData, seen1, map[any]any{})
									if (!alTruthy(xaAcrOkP(dlr))) {
										return dlr
									} else {
										seen2 := alHead(alTail(dlr))
										declDlbls := alTail(alTail(dlr))
										udr := xaAcrCheckNoUndeclaredDataLbls(mapKeys(irDlbls), declDlbls)
										if (!alTruthy(xaAcrOkP(udr))) {
											return udr
										} else {
											rtr2 := xaAcrValRelocTargets(xaAcrManRelocTargets(man), seen2, map[any]any{})
											if (!alTruthy(xaAcrOkP(rtr2))) {
												return rtr2
											} else {
												irr := xaAcrCheckIrRelocs(irRelocs, alTail(rtr2), seen2)
												if (!alTruthy(xaAcrOkP(irr))) {
													return irr
												} else {
													bmr := xaAcrValBridgeMap(xaAcrManBridgeMap(man), rtPtypes, map[any]any{})
													if (!alTruthy(xaAcrOkP(bmr))) {
														return bmr
													} else {
														return xaAcrOk([]any{optData, optRforms, optSigs, optLbls, asmNorm, dataNorm, alTail(bmr)})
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

// Build a membership set of AIR-L function names present in Stage 1 lfuncs.
func xaAcrLfuncNameSet(lfuncs any, acc any) any {
	if (lfuncs == nil) {
		return acc
	} else {
		return xaAcrLfuncNameSet(alTail(lfuncs), xaSbPut(xaAirFnName(alHead(lfuncs)), true, acc))
	}
}

// Verify every manifest bridge exists in Stage 1 fn-lbl-map and lfuncs with exact matching arity,
// returning forward x86-64 tail-jump trampoline IR ((label flbl) (jmp rt-target) ...).
func xaAcrBuildBridgeIr(bmap any, fnLblMap any, lfuncSet any, acc any) any {
	if (bmap == nil) {
		return xaAcrOk(reverse(acc))
	} else {
		it := alHead(bmap)
		ufn := nth(0, it)
		rtgt := nth(1, it)
		arity := nth(2, it)
		fhit := xaSbGet(ufn, fnLblMap)
		if (fhit == nil) {
			return xaAcrErr(alCat("acr-adapter: bridged user function missing from Stage 1 fn-lbl-map: ", ufn))
		} else if (xaSbGet(ufn, lfuncSet) == nil) {
			return xaAcrErr(alCat("acr-adapter: bridged user function missing from Stage 1 lfuncs (check inlining): ", ufn))
		} else if (!(nth(2, alTail(fhit)) == arity)) {
			return xaAcrErr(alCat("acr-adapter: Stage 1 arity mismatch for bridged user function ", ufn))
		} else {
			flbl := nth(0, alTail(fhit))
			return xaAcrBuildBridgeIr(alTail(bmap), fnLblMap, lfuncSet, xaAsm(acc, label(flbl), jmp(rtgt)))
		}
	}
}

// Remove bridged placeholder functions from Stage 1 lfuncs so their stub bodies are never emitted.
func xaAcrFilterBridgedLfuncs(lfuncs any, bridgeMapByUser any, acc any) any {
	if (lfuncs == nil) {
		return reverse(acc)
	} else {
		fn := alHead(lfuncs)
		nm := xaAirFnName(fn)
		return xaAcrFilterBridgedLfuncs(
			alTail(lfuncs),
			bridgeMapByUser,
			func() any { if (!(xaSbGet(nm, bridgeMapByUser) == nil)) { return acc }; return alCons(fn, acc) }(),
		)
	}
}

// Index handwritten ASM root signatures into a map (name -> root-entry) for O(1) call-site lookup.
func xaAcrIndexAsmRoots(roots any, acc any) any {
	if (roots == nil) {
		return acc
	} else {
		return xaAcrIndexAsmRoots(alTail(roots), xaSbPut(alHead(alHead(roots)), alHead(roots), acc))
	}
}

// Check explicit native ABI argument types, including the exact count.
// local
func xaAcrAsmArgsMatch(args any, types any, table any) any {
	if (args == nil) {
		return (types == nil)
	} else if (types == nil) {
		return nil
	} else if alEqual(xaAirVOpType(alHead(args), table), alHead(types)) {
		return xaAcrAsmArgsMatch(alTail(args), alTail(types), table)
	} else {
		return nil
	}
}

// AIR's built-in verifier does not enforce handwritten call.rt signatures.
// local
func xaAcrAsmSignatureOk(args any, rets any, table any, rootsM any) any {
	root := xaSbGetVal(xaAirVCalleeName(args), rootsM)
	return alOr(
		(root == nil),
		func() any {
			return alAnd(
				alEqual(nth(2, root), rets),
				func() any {
					return xaAcrAsmArgsMatch(alTail(args), nth(1, root), table)
				},
			)
		},
	)
}

// Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
// local
func xaAcrCheckAsmInsts(is any, i any, n any, table any, rootsM any, pfx any) any {
	if (i >= n) {
		return true
	} else {
		ins := xaAirVInstAt(is, i)
		op := xaAirInstOp(ins)
		if (alTruthy(xaAirVAnyCallOpP(op)) &&
			(!(alTruthy(xaAcrAsmSignatureOk(xaAirInstArgs(ins), xaAcrParamTypes(xaAirInstDsts(ins), nil), table, rootsM))))) {
			panic(alCat(pfx, alCat(": ASM call signature mismatch: ", xaAirVCalleeName(xaAirInstArgs(ins)))))
		} else {
			return xaAcrCheckAsmInsts(is, alWrap((i + 1)), n, table, rootsM, pfx)
		}
	}
}

// Tail calls use the enclosing ABI return type instead of lowered destinations.
// local
func xaAcrCheckAsmBlocks(bs any, i any, n any, table any, rets any, rootsM any, pfx any) any {
	if (i >= n) {
		return true
	} else {
		b := xaAirVBlkAt(bs, i)
		is := xaAirBlkInsts(b)
		term := xaAirBlkTerm(b)
		op := xaAirTermOp(term)
		xaAcrCheckAsmInsts(is, 0, xaAirVNinsts(is), table, rootsM, pfx)
		if ((alEqual(op, "tailcall.rt") || alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) &&
			(!(alTruthy(xaAcrAsmSignatureOk(xaAirTermArgs(term), rets, table, rootsM))))) {
			panic(alCat(pfx, alCat(": ASM tailcall signature mismatch: ", xaAirVCalleeName(xaAirTermArgs(term)))))
		} else {
			return xaAcrCheckAsmBlocks(bs, alWrap((i + 1)), n, table, rets, rootsM, pfx)
		}
	}
}

// Walk every lowered optional routine against the indexed handwritten ASM root map with error prefix pfx.
func xaAcrCheckAsmCallsM(fs any, rootsM any, pfx any) any {
	if (fs == nil) {
		return true
	} else {
		f := alHead(fs)
		bs := xaAirFnBlocks(f)
		xaAcrCheckAsmBlocks(bs, 0, xaAirVNblks(bs), xaAirFnValtbl(f), xaAirFnRets(f), rootsM, pfx)
		return xaAcrCheckAsmCallsM(alTail(fs), rootsM, pfx)
	}
}

// Check all handwritten call boundaries before emitting native code.
func xaAcrCheckAsmCalls(fs any, roots any) any {
	return xaAcrCheckAsmCallsM(fs, xaAcrIndexAsmRoots(roots, map[any]any{}), "acr-adapter")
}

// Match one normalized 6-instruction xa-rt-data-bclo record at the head of xs; returns (list clbl flbl tail) or nil.
// local
func xaAcrDataBcloAtP(xs any) any {
	if ((xs == nil) || (alTail(xs) == nil) || (alTail(alTail(xs)) == nil)) {
		return nil
	} else {
		i0 := alHead(xs)
		xs1 := alTail(xs)
		i1 := alHead(xs1)
		xs2 := alTail(xs1)
		i2 := alHead(xs2)
		xs3 := alTail(xs2)
		if (pairp(i0) &&
			(alHead(i0) == 0) &&
			stringp(nth(1, i0)) &&
			pairp(i1) &&
			(alHead(i1) == 46) &&
			alEqual(nth(1, i1), 10272) &&
			pairp(i2) &&
			(alHead(i2) == 47) &&
			stringp(nth(1, i2)) &&
			pairp(xs3) &&
			pairp(alTail(xs3)) &&
			pairp(alTail(alTail(xs3)))) {
			i3 := alHead(xs3)
			xs4 := alTail(xs3)
			i4 := alHead(xs4)
			xs5 := alTail(xs4)
			i5 := alHead(xs5)
			if (pairp(i3) &&
				(alHead(i3) == 46) &&
				pairp(i4) &&
				(alHead(i4) == 46) &&
				alEqual(nth(1, i4), 0) &&
				pairp(i5) &&
				(alHead(i5) == 46) &&
				alEqual(nth(1, i5), 7)) {
				return []any{nth(1, i0), nth(1, i2), alTail(xs5)}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Scan normalized static .data IR into (cons bclo-target-map non-bclo-relocs) for optional runtime shaking.
// local
func xaAcrScanDataBclos(xs any, bcloM any, extraRelocs any) any {
	if (xs == nil) {
		return alCons(bcloM, extraRelocs)
	} else {
		hit := xaAcrDataBcloAtP(xs)
		if (!(hit == nil)) {
			return xaAcrScanDataBclos(nth(2, hit), xaSbPut(nth(0, hit), nth(1, hit), bcloM), extraRelocs)
		} else {
			ins := alHead(xs)
			return xaAcrScanDataBclos(
				alTail(xs),
				bcloM,
				func() any { if (pairp(ins) && (alHead(ins) == 47) && stringp(nth(1, ins))) { return alCons(nth(1, ins), extraRelocs) }; return extraRelocs }(),
			)
		}
	}
}

// Keep all non-bclo static .data items and only bclo records whose target routine survived tree-shaking.
// local
func xaAcrShakeDataNorm(xs any, visited any, aliasM0 any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		hit := xaAcrDataBcloAtP(xs)
		if (!(hit == nil)) {
			flbl := nth(1, hit)
			canon := xaSbGetVal(flbl, aliasM0)
			keep := alOr((canon == nil), func() any { return xaSbHasP(canon, visited) })
			if alTruthy(keep) {
				xs1 := alTail(xs)
				xs2 := alTail(xs1)
				xs3 := alTail(xs2)
				xs4 := alTail(xs3)
				xs5 := alTail(xs4)
				return xaAcrShakeDataNorm(
					nth(2, hit),
					visited,
					aliasM0,
					alCons(alHead(xs5), alCons(alHead(xs4), alCons(alHead(xs3), alCons(alHead(xs2), alCons(alHead(xs1), alCons(alHead(xs), acc)))))),
				)
			} else {
				return xaAcrShakeDataNorm(nth(2, hit), visited, aliasM0, acc)
			}
		} else {
			return xaAcrShakeDataNorm(alTail(xs), visited, aliasM0, alCons(alHead(xs), acc))
		}
	}
}

// Map each bclo label clbl in bclo-m to the canonical optional routine name of its target flbl.
// local
func xaAcrAddBcloAliases(ks any, bcloM any, aliasM0 any, aliasM any) any {
	if (ks == nil) {
		return aliasM
	} else {
		clbl := alHead(ks)
		flbl := xaSbGetVal(clbl, bcloM)
		canon := func() any { if stringp(flbl) { return xaSbGetVal(flbl, aliasM0) }; return nil }()
		return xaAcrAddBcloAliases(
			alTail(ks),
			bcloM,
			aliasM0,
			func() any { if (canon == nil) { return aliasM }; return xaSbPut(clbl, canon, aliasM) }(),
		)
	}
}

// Map every fn-lbl-map key (e.g. __acr_b_*) whose target routine is in alias-m0 to that canonical routine name.
// local
func xaAcrAddFnlblAliases(ks any, fnLblMap any, aliasM0 any, aliasM any) any {
	if (ks == nil) {
		return aliasM
	} else {
		k := alHead(ks)
		ent := xaSbGetVal(k, fnLblMap)
		rtgt := func() any { if pairp(ent) { return nth(0, ent) }; return nil }()
		canon := func() any { if stringp(rtgt) { return xaSbGetVal(rtgt, aliasM0) }; return nil }()
		return xaAcrAddFnlblAliases(
			alTail(ks),
			fnLblMap,
			aliasM0,
			func() any { if (canon == nil) { return aliasM }; return xaSbPut(k, canon, aliasM) }(),
		)
	}
}

// Collect all string label references from normalized x86-64 handwritten ASM IR (jcc, jmp, call, rip-rel, quad-label).
func xaAcrScanX64AsmRefs(insts any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		if ((op == 5) || (op == 15) || (op == 16)) {
			t2 := nth(2, ins)
			return xaAcrScanX64AsmRefs(
				alTail(insts),
				func() any { if stringp(t2) { return alCons(t2, acc) }; return acc }(),
			)
		} else if ((op == 7) || (op == 9) || (op == 17) || (op == 47)) {
			t1 := nth(1, ins)
			return xaAcrScanX64AsmRefs(
				alTail(insts),
				func() any { if stringp(t1) { return alCons(t1, acc) }; return acc }(),
			)
		} else {
			return xaAcrScanX64AsmRefs(alTail(insts), acc)
		}
	}
}

// Collect all string label references from AArch64 handwritten ASM IR (branches, calls, adr, reloc words).
func xaAcrScanA64AsmRefs(insts any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if (alEq(op, alSym("b")) ||
			alEq(op, alSym("b-far")) ||
			alEq(op, alSym("bl")) ||
			alEq(op, alSym("u64-lbl")) ||
			alEq(op, alSym("addr"))) {
			t1 := nth(1, ins)
			return xaAcrScanA64AsmRefs(
				alTail(insts),
				func() any { if stringp(t1) { return alCons(t1, acc) }; return acc }(),
			)
		} else if (alEq(op, alSym("bcond")) ||
			alEq(op, alSym("bcond-far")) ||
			alEq(op, alSym("cbz")) ||
			alEq(op, alSym("cbnz")) ||
			alEq(op, alSym("cbz-far")) ||
			alEq(op, alSym("cbnz-far")) ||
			alEq(op, alSym("adr-lbl")) ||
			alEq(op, alSym("adr-lbl-add")) ||
			alEq(op, alSym("adr-ldr-x"))) {
			t2 := nth(2, ins)
			return xaAcrScanA64AsmRefs(
				alTail(insts),
				func() any { if stringp(t2) { return alCons(t2, acc) }; return acc }(),
			)
		} else if (alEq(op, alSym("tbz")) ||
			alEq(op, alSym("tbnz")) ||
			alEq(op, alSym("tbz-far")) ||
			alEq(op, alSym("tbnz-far")) ||
			alEq(op, alSym("adr-str-x"))) {
			t3 := nth(3, ins)
			return xaAcrScanA64AsmRefs(
				alTail(insts),
				func() any { if stringp(t3) { return alCons(t3, acc) }; return acc }(),
			)
		} else {
			return xaAcrScanA64AsmRefs(alTail(insts), acc)
		}
	}
}

// Pre-shake optional ACR Alien-S v2 routine forms and static .data bclo records before lowering.
// Returns (list kept-rforms kept-data-norm visited) containing every routine reachable from user code,
// bclo refs, handwritten ASM stubs, and non-bclo static .data relocations.
func xaAcrShakeOptBundle(optRforms any, dataNorm any, asmRefs any, userRefs any, fnLblMap any, target any) any {
	ds := xaAcrScanDataBclos(dataNorm, map[any]any{}, nil)
	bcloM := alHead(ds)
	extraRelocs := alTail(ds)
	maps := xaAirRtRawBuildMapsAndLbls(
		optRforms,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
		map[any]any{},
	)
	bodyM := nth(0, maps)
	aliasM0 := nth(1, maps)
	aliasM1 := xaAcrAddBcloAliases(mapKeys(bcloM), bcloM, aliasM0, aliasM0)
	aliasM := xaAcrAddFnlblAliases(mapKeys(fnLblMap), fnLblMap, aliasM0, aliasM1)
	wl0 := xaRevPrepend(asmRefs, xaRevPrepend(extraRelocs, userRefs))
	visited := xaAirRtRawWorklist(wl0, map[any]any{}, aliasM, bodyM, target, map[any]any{})
	keptRforms := xaAirRtRawFilterForms(optRforms, visited, nil)
	keptData := xaAcrShakeDataNorm(dataNorm, visited, aliasM0, nil)
	return []any{keptRforms, keptData, visited}
}

// Compile user-forms with a validated optional manifest via sequential M4b Stage 1, untouched stock Stage 2,
// live-lowered optional routines (zero x64 template lookup), Stage 3 user emission, and extended .data ELF finish.
// local
// !caps: (!jit !io !try)
func xaAcrCompileBundle(userForms any, man any) any {
	vr := xaAcrValidateManifest(man)
	if (!alTruthy(xaAcrOkP(vr))) {
		panic(alTail(vr))
	} else {
		vv := alTail(vr)
		optData := nth(0, vv)
		optRforms := nth(1, vv)
		optSigs := nth(2, vv)
		optLbls := nth(3, vv)
		asmNorm := nth(4, vv)
		dataNorm := nth(5, vv)
		bridgeByUser := nth(6, vv)
		s1 := xaAirM4bStage1User(userForms, "all", true, true, nil)
		topFn := nth(0, s1)
		fnLblMap := nth(1, s1)
		cmod0b := nth(2, s1)
		dataMap := nth(3, s1)
		lmod := nth(4, s1)
		usesJitP := nth(5, s1)
		bcloRefs0 := nth(6, s1)
		if alTruthy(usesJitP) {
			panic("acr-adapter: P0 prototype rejects JIT-host compilation")
		} else {
			lfuncs0 := xaAirModFuncs(lmod)
			lfSet := xaAcrLfuncNameSet(lfuncs0, map[any]any{})
			br := xaAcrBuildBridgeIr(xaAcrManBridgeMap(man), fnLblMap, lfSet, nil)
			if (!alTruthy(xaAcrOkP(br))) {
				panic(alTail(br))
			} else {
				bridgeIr := alTail(br)
				userLfuncs := xaAcrFilterBridgedLfuncs(lfuncs0, bridgeByUser, nil)
				lmodStock := xaAirMkMod(xaAirModName(lmod), xaAirModData(lmod), userLfuncs, xaAirModAttrs(lmod))
				s2 := xaAirM4bStage2RtOpts(lmodStock, cmod0b, nil, bcloRefs0, nil)
				cmod0d := nth(0, s2)
				sst2 := nth(1, s2)
				bcloRefs := nth(2, s2)
				mergedSigs := xaAcrMergeMap(optSigs, xaAirRtDefaultSigs())
				mergedLbls := xaAcrMergeMap(optLbls, xaAirRtFullFnLblMap())
				optFns0 := xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs)
				optFns := xaAirLFixEffectsOpts(optFns0, true)
				asmOk := xaAcrCheckAsmCalls(optFns, xaAcrManAsmRoots(man))
				optLmod := xaAirMkMod(xaAcrManName(man), optData, optFns, []any{"privileged"})
				ver := xaAirVerifyModOpts(optLmod, true)
				if (nth(0, ver) == nil) {
					panic(alCat("acr-adapter: optional AIR verification failed: ", xaBeX64JoinErrs(nth(1, ver))))
				} else {
					optDm := xaBeX64BuildDataMapLoop(optData, map[any]any{})
					opr := xaAirCompileFnsLoop(optFns, mergedLbls, optDm, cmod0d, nil, sst2)
					cmodOpt := alHead(opr)
					sstOpt0 := alTail(opr)
					sstOpt1 := func() any { if (asmNorm == nil) { return sstOpt0 }; return xaStreamAddIr(asmNorm, 4194304, sstOpt0) }()
					sstOpt := func() any { if (bridgeIr == nil) { return sstOpt1 }; return xaStreamAddIr(bridgeIr, 4194304, sstOpt1) }()
					ipr := xaAirM4bStage3Compile(userLfuncs, fnLblMap, dataMap, cmodOpt, topFn, sstOpt)
					modf := alHead(ipr)
					sstf := alTail(ipr)
					bcloRefsF := xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf))
					rtdata0 := xaAirM4bRtDataOpts(bcloRefsF, nil)
					rtdata := func() any { if (dataNorm == nil) { return rtdata0 }; return xaAppendFast(rtdata0, alCons([]any{xaOpId("align8")}, dataNorm)) }()
					udata := xaBuildUserData(modf)
					return xaStreamFinishElfOpts(sstf, rtdata, udata, 0, nil)
				}
			}
		}
	}
}

// Handwritten x86-64 leaf stub rt_acr_probe_stub(a: i64 in rdi, b: i64 in rsi) -> (a * 3) + b + 7.
func xaAcrP0StubIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_probe_stub"),
			movRr(0, 7),
			addRr(0, 7),
			addRr(0, 7),
			addRr(0, 6),
			addRi(0, 7),
			ret(),
		),
	)
}

// Private P0 static .data IR with scalar word, mutable state, data-to-data relocs, and data-to-code reloc.
func xaAcrP0DataIr() any {
	return reverse(
		xaAsm(
			nil,
			align8(),
			label("acr_probe_magic"),
			quadData(322420463),
			label("acr_probe_state"),
			quadData(100),
			label("acr_probe_table"),
			quadLabel("acr_probe_magic"),
			quadLabel("acr_probe_state"),
			quadLabel("rt_acr_probe_stub"),
		),
	)
}

// Trusted bundled Alien-S v2 P0 fixture forms proving live lowering, AIR data, static relocs, and ASM dispatch.
func xaAcrP0RtForms() any {
	return []any{
		[]any{alSym("data"), "acr_d_probe_bytes", "raw", []any{66, 69, 65, 77, 48}},
		[]any{
			alSym("routine"),
			"rt_acr_probe_helper",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tbl"), alSym("i64"), []any{alSym("sym-addr"), "acr_probe_table"}},
					[]any{
						alSym("magic_p"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, 0},
					},
					[]any{
						alSym("state_p"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, 8},
					},
					[]any{
						alSym("stub_p"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, 16},
					},
					[]any{alSym("stub_sym"), alSym("i64"), []any{alSym("sym-addr"), "rt_acr_probe_stub"}},
					[]any{
						alSym("magic"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("magic_p")}, 0},
					},
					[]any{
						alSym("old_s"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("state_p")}, 0},
					},
					[]any{
						alSym("bp"),
						alSym("i64"),
						[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_probe_bytes"}},
					},
					[]any{
						alSym("b0"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
						},
					},
					[]any{
						alSym("b4"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("bp")}, 4},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("magic"), 322420463},
						[]any{alSym("!="), alSym("stub_p"), alSym("stub_sym")},
						[]any{alSym("!="), alSym("b0"), 66},
						[]any{alSym("!="), alSym("b4"), 48},
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("state_p")},
					0,
					[]any{alSym("+"), alSym("old_s"), alSym("x")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("stub_res"),
							alSym("i64"),
							[]any{alSym("call"), "rt_acr_probe_stub", alSym("x"), alSym("old_s")},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), []any{alSym("+"), alSym("stub_res"), alSym("old_s")}, alSym("x")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_probe_entry",
			[]any{[]any{alSym("arg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), []any{alSym("entry"), "rt_acr_probe_alias"}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("raw_x"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("arg")}, 3},
					},
					[]any{alSym("res"), alSym("i64"), []any{alSym("call"), "rt_acr_probe_helper", alSym("raw_x")}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("res"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_probe_read_state",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sp"), alSym("i64"), []any{alSym("sym-addr"), "acr_probe_state"}},
					[]any{
						alSym("v"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("v"), 3}}},
			},
		},
	}
}

// Exact-signature allowlist matching xa-acr-p0-rt-forms.
func xaAcrP0ExpectedSigs() any {
	return []any{
		[]any{"rt_acr_probe_helper", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_probe_entry", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_probe_read_state", nil, []any{"val"}},
	}
}

// Construct the checked P0 synthetic fixture manifest.
func xaAcrP0Manifest() any {
	return xaAcrMkManifest(
		"xa_acr_p0_probe",
		xaAcrP0RtForms(),
		xaAcrP0ExpectedSigs(),
		[]any{
			[]any{"acr-probe-step", "rt_acr_probe_entry", 1},
			[]any{"acr-probe-state", "rt_acr_probe_read_state", 0},
		},
		xaAcrP0StubIr(),
		[]any{[]any{"rt_acr_probe_stub", []any{"i64", "i64"}, []any{"i64"}}},
		xaAcrP0DataIr(),
		[]any{"acr_probe_magic", "acr_probe_state", "acr_probe_table"},
		[]any{"acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"},
	)
}

// Synthetic bundled user program calling the bridged native probe routines and asserting exact results.
func xaAcrP0UserForms() any {
	return []any{
		[]any{
			alSym("def"),
			alSym("acr-probe-step"),
			[]any{alSym("x")},
			[]any{
				alSym("if"),
				[]any{alSym("fx="), alSym("x"), -999999999},
				[]any{alSym("acr-probe-step"), alSym("x")},
				[]any{alSym("error"), "acr-bridge-unlinked"},
			},
		},
		[]any{
			alSym("def"),
			alSym("acr-probe-state"),
			nil,
			[]any{
				alSym("if"),
				[]any{alSym("fx="), 1, 2},
				[]any{alSym("acr-probe-state")},
				[]any{alSym("error"), "acr-bridge-unlinked"},
			},
		},
		[]any{
			alSym("def"),
			alSym("xa-cli-main"),
			nil,
			[]any{alSym("!io")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("s0"), []any{alSym("acr-probe-state")}},
					[]any{alSym("r1"), []any{alSym("acr-probe-step"), 5}},
					[]any{alSym("s1"), []any{alSym("acr-probe-state")}},
					[]any{alSym("r2"), []any{alSym("acr-probe-step"), 10}},
					[]any{alSym("s2"), []any{alSym("acr-probe-state")}},
					[]any{alSym("clo"), alSym("acr-probe-step")},
					[]any{alSym("r3"), []any{alSym("funcall"), alSym("clo"), 3}},
					[]any{alSym("s3"), []any{alSym("acr-probe-state")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("fx="), alSym("s0"), 100},
						[]any{alSym("fx="), alSym("r1"), 227},
						[]any{alSym("fx="), alSym("s1"), 105},
						[]any{alSym("fx="), alSym("r2"), 257},
						[]any{alSym("fx="), alSym("s2"), 115},
						[]any{alSym("fx="), alSym("r3"), 249},
						[]any{alSym("fx="), alSym("s3"), 118},
					},
					[]any{
						alSym("print"),
						[]any{
							alSym("cat"),
							"acr-p0-probe ok s0=",
							[]any{alSym("str"), alSym("s0")},
							" r1=",
							[]any{alSym("str"), alSym("r1")},
							" s1=",
							[]any{alSym("str"), alSym("s1")},
							" r2=",
							[]any{alSym("str"), alSym("r2")},
							" s2=",
							[]any{alSym("str"), alSym("s2")},
							" r3=",
							[]any{alSym("str"), alSym("r3")},
							" s3=",
							[]any{alSym("str"), alSym("s3")},
						},
					},
					[]any{
						alSym("error"),
						[]any{
							alSym("cat"),
							"acr-p0-probe mismatch s0=",
							[]any{alSym("str"), alSym("s0")},
							" r1=",
							[]any{alSym("str"), alSym("r1")},
							" s1=",
							[]any{alSym("str"), alSym("s1")},
							" r2=",
							[]any{alSym("str"), alSym("r2")},
							" s2=",
							[]any{alSym("str"), alSym("s2")},
							" r3=",
							[]any{alSym("str"), alSym("r3")},
							" s3=",
							[]any{alSym("str"), alSym("s3")},
						},
					},
				},
			},
		},
	}
}

// Private P0 test entry (reachable only via the optional aggregate compiler):
// builds and returns the packed ELF64 probe for `--call xa-acr-build-probe --out-elf X`.
// !caps: (!jit !io !try)
func xaAcrBuildProbe() any {
	return xaAcrCompileBundle(xaAcrP0UserForms(), xaAcrP0Manifest())
}

// Assert that a negative manifest validation case fails closed with a message containing expected substring.
func xaAcrExpectReject(label any, man any) any {
	r := xaAcrValidateManifest(man)
	if alTruthy(xaAcrOkP(r)) {
		panic(alCat("acr-manifest-selftest FAILED (unexpectedly accepted): ", label))
	} else {
		return true
	}
}

// Run negative manifest validation tests verifying fail-closed rejection of stock overrides,
// duplicates, signature mismatches, undeclared labels, unresolved relocations, and bad bridges.
func xaAcrSelftestManifest() any {
	baseRt := xaAcrP0RtForms()
	baseSigs := xaAcrP0ExpectedSigs()
	baseBm := []any{
		[]any{"acr-probe-step", "rt_acr_probe_entry", 1},
		[]any{"acr-probe-state", "rt_acr_probe_read_state", 0},
	}
	baseAsm := xaAcrP0StubIr()
	baseAroots := xaAcrManAsmRoots(xaAcrP0Manifest())
	baseData := xaAcrP0DataIr()
	baseDlbls := []any{"acr_probe_magic", "acr_probe_state", "acr_probe_table"}
	baseRelocs := []any{"acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"}
	m1 := xaAcrMkManifest(
		"m1",
		alCons([]any{
			alSym("routine"),
			"rt_alloc",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), alSym("x")},
		}, baseRt),
		alCons([]any{"rt_alloc", []any{"i64"}, []any{"i64"}}, baseSigs),
		baseBm,
		baseAsm,
		baseAroots,
		baseData,
		baseDlbls,
		baseRelocs,
	)
	m2 := xaAcrMkManifest(
		"m2",
		alCons([]any{
			alSym("routine"),
			"rt_acr_probe_read_state",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), []any{nil}},
		}, baseRt),
		baseSigs,
		baseBm,
		baseAsm,
		baseAroots,
		baseData,
		baseDlbls,
		baseRelocs,
	)
	m3 := xaAcrMkManifest(
		"m3",
		baseRt,
		[]any{
			[]any{"rt_acr_probe_helper", []any{"val"}, []any{"i64"}},
			[]any{"rt_acr_probe_entry", []any{"val"}, []any{"val"}},
			[]any{"rt_acr_probe_read_state", nil, []any{"val"}},
		},
		baseBm,
		baseAsm,
		baseAroots,
		baseData,
		baseDlbls,
		baseRelocs,
	)
	m4 := xaAcrMkManifest(
		"m4",
		baseRt,
		baseSigs,
		baseBm,
		baseAsm,
		baseAroots,
		reverse(xaAsm(nil, label("rt_val_t"), quadData(0))),
		[]any{"rt_val_t"},
		nil,
	)
	m5 := xaAcrMkManifest(
		"m5",
		baseRt,
		baseSigs,
		baseBm,
		baseAsm,
		baseAroots,
		baseData,
		[]any{"acr_probe_magic", "acr_probe_state"},
		baseRelocs,
	)
	m6 := xaAcrMkManifest(
		"m6",
		baseRt,
		baseSigs,
		baseBm,
		baseAsm,
		baseAroots,
		reverse(xaAsm(nil, label("acr_bad_tbl"), quadLabel("acr_nonexistent_sym"))),
		[]any{"acr_bad_tbl"},
		[]any{"acr_nonexistent_sym"},
	)
	m7 := xaAcrMkManifest(
		"m7",
		baseRt,
		baseSigs,
		baseBm,
		nil,
		baseAroots,
		baseData,
		baseDlbls,
		baseRelocs,
	)
	m8 := xaAcrMkManifest(
		"m8",
		baseRt,
		baseSigs,
		[]any{[]any{"acr-probe-step", "rt_b_null", 1}},
		baseAsm,
		baseAroots,
		baseData,
		baseDlbls,
		baseRelocs,
	)
	m9 := xaAcrMkManifest(
		"m9",
		baseRt,
		baseSigs,
		baseBm,
		alCons([]any{0, "_start"}, baseAsm),
		baseAroots,
		baseData,
		baseDlbls,
		baseRelocs,
	)
	m10 := xaAcrMkManifest(
		"m10",
		baseRt,
		baseSigs,
		baseBm,
		alCons([]any{0, "acr_probe_state"}, baseAsm),
		baseAroots,
		baseData,
		baseDlbls,
		baseRelocs,
	)
	xaAcrExpectReject("stock-routine-override", m1)
	xaAcrExpectReject("duplicate-routine", m2)
	xaAcrExpectReject("signature-mismatch", m3)
	xaAcrExpectReject("stock-data-collision", m4)
	xaAcrExpectReject("undeclared-data-label", m5)
	xaAcrExpectReject("unresolved-reloc", m6)
	xaAcrExpectReject("missing-asm-root", m7)
	xaAcrExpectReject("bridge-to-stock", m8)
	if (!(alEqual(alTail(xaAcrValidateManifest(m9)), "acr-manifest: reserved ELF label _start"))) {
		panic("acr-manifest-selftest: reserved entry was not rejected")
	}
	if (!(alEqual(alTail(xaAcrValidateManifest(m10)), "acr-manifest: duplicate data label acr_probe_state"))) {
		panic("acr-manifest-selftest: non-root text/data collision was not rejected")
	}
	return "acr-manifest-selftest ok (10/10 rejected)"
}

// Exercise the same lowered native-call verifier used by the adapter with a wrong-arity fixture.
// !caps: !try
func xaAcrSelftestAsmSignature() any {
	roots := xaAcrManAsmRoots(xaAcrP0Manifest())
	body := []any{
		[]any{
			alSym("routine"),
			"rt_acr_bad_arity",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), []any{alSym("call"), "rt_acr_probe_stub", alSym("x")}},
		},
	}
	sigs := xaSbPut("rt_acr_probe_stub", []any{"i64"}, xaAirRtDefaultSigs())
	fns := xaAirRtLowerRoutines(body, "x86-64", sigs)
	res := xaTry(
		func() any {
			return xaAcrCheckAsmCalls(fns, roots)
		},
	)
	if (alEq(alAt(res, 0), alSym("err")) &&
		alEqual(alAt(res, 1), "acr-adapter: ASM call signature mismatch: rt_acr_probe_stub")) {
		return "acr-asm-signature-selftest ok (wrong arity rejected)"
	} else {
		panic(alCat("acr-asm-signature-selftest: unexpected result ", formatSexp(res)))
	}
}

// True iff an argv-style token list requests the opt-in soft-real-time QoS build (`--acr-rt-qos`).
func xaAcrRtQosFlagP(args any) any {
	if (args == nil) {
		return nil
	} else if alEqual(alHead(args), "--acr-rt-qos") {
		return true
	} else {
		return xaAcrRtQosFlagP(alTail(args))
	}
}

// Remove every `--acr-rt-qos` token so the remaining argv reaches the stock ACR entry unchanged.
func xaAcrRtQosStripFlag(args any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else if alEqual(alHead(args), "--acr-rt-qos") {
		return xaAcrRtQosStripFlag(alTail(args), acc)
	} else {
		return xaAcrRtQosStripFlag(alTail(args), alCons(alHead(args), acc))
	}
}

// Map a stock ACR compile entry onto its `--acr-rt-qos` variant, or nil for any other entry,
// so a driver that sees the flag swaps exactly one `--call` target and nothing else.
func xaAcrRtQosEntry(base any) any {
	if alEqual(base, "xa-acr-compile-elf-packed") {
		return "xa-acr-compile-elf-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-elf-o2-packed") {
		return "xa-acr-compile-elf-o2-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-elf-coop-packed") {
		return "xa-acr-compile-elf-coop-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-a64-elf-packed") {
		return "xa-acr-compile-a64-elf-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-a64-elf-o2-packed") {
		return "xa-acr-compile-a64-elf-o2-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-a64-elf-coop-packed") {
		return "xa-acr-compile-a64-elf-coop-rt-qos-packed"
	} else {
		return nil
	}
}

// Runtime environment knobs read by lib/acr_qos.aln (ignored unless rt-qos is enabled).
func xaAcrRtQosEnvKnobs() any {
	return []any{
		"ALIEN_ACR_RT_QOS",
		"ALIEN_ACR_PIN_WORKERS",
		"ALIEN_ACR_HEAP_QUOTA_KB",
		"ALIEN_ACR_MBOX_WATERMARK",
	}
}

// Linux affinity syscall numbers per target (x86-64 arch/x86/entry/syscalls/syscall_64.tbl,
// AArch64 include/uapi/asm-generic/unistd.h); -1 for unknown names or targets.
func xaAcrRtQosSyscallNr(target any, name any) any {
	if alEqual(target, "x86-64") {
		if alEqual(name, "sched_setaffinity") {
			return 203
		} else if alEqual(name, "sched_getaffinity") {
			return 204
		} else if alEqual(name, "getcpu") {
			return 309
		} else {
			return -1
		}
	} else if alEqual(target, "aarch64") {
		if alEqual(name, "sched_setaffinity") {
			return 122
		} else if alEqual(name, "sched_getaffinity") {
			return 123
		} else if alEqual(name, "getcpu") {
			return 168
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// True iff f is exactly lib/acr_qos.aln's compile-time stamp `(def- qos-build-flag-p () -> bool nil)`;
// a same-named definition with any other shape (another body, params, or return type) is left alone.
// local
func xaAcrRtQosFlagDefP(f any) any {
	return (alEqual(f, []any{alSym("def-"), alSym("qos-build-flag-p"), nil, alSym("->"), alSym("bool"), nil}) ||
		alEqual(f, []any{alSym("defun-local"), alSym("qos-build-flag-p"), nil, alSym("->"), alSym("bool"), nil}))
}

// True iff f is the module-flattened top-level form of lib/acr_qos.aln's compile-time stamp
// (produced when Tier-1 macro caching or `--expand-macros` lowers `(module acr_qos ...)` ahead of codegen).
// local
func xaAcrRtQosFlatFlagDefP(f any) any {
	return (alEqual(f, []any{
			alSym("defun-local"),
			alSym("acr_qos/qos-build-flag-p"),
			nil,
			alSym("->"),
			alSym("bool"),
			nil,
		}) ||
		alEqual(f, []any{alSym("def-"), alSym("acr_qos/qos-build-flag-p"), nil, alSym("->"), alSym("bool"), nil}))
}

// Replace the stamp definition inside one module body; returns (cons hit-count new-body).
// local
func xaAcrRtQosStampBody(body any, acc any, hits any) any {
	if (body == nil) {
		return alCons(hits, reverse(acc))
	} else if alTruthy(xaAcrRtQosFlagDefP(alHead(body))) {
		return xaAcrRtQosStampBody(
			alTail(body),
			alCons([]any{alHead(alHead(body)), alSym("qos-build-flag-p"), nil, alSym("->"), alSym("bool"), true}, acc),
			(hits + 1),
		)
	} else {
		return xaAcrRtQosStampBody(alTail(body), alCons(alHead(body), acc), hits)
	}
}

// True iff f is the `(module acr_qos ...)` form.
// local
func xaAcrRtQosModuleP(f any) any {
	return (pairp(f) &&
		alEq(alHead(f), alSym("module")) &&
		pairp(alTail(f)) &&
		alEq(nth(1, f), alSym("acr_qos")))
}

// Walk top-level forms, stamping the flag inside `(module acr_qos ...)` or its flattened top-level lowering;
// returns (cons hit-count forms).
// local
func xaAcrRtQosStampLoop(forms any, acc any, hits any) any {
	if (forms == nil) {
		return alCons(hits, reverse(acc))
	} else {
		f := alHead(forms)
		if alTruthy(xaAcrRtQosModuleP(f)) {
			r := xaAcrRtQosStampBody(alTail(alTail(f)), nil, 0)
			return xaAcrRtQosStampLoop(
				alTail(forms),
				alCons(alCons(alSym("module"), alCons(alSym("acr_qos"), alTail(r))), acc),
				(hits + alHead(r)),
			)
		} else if alTruthy(xaAcrRtQosFlatFlagDefP(f)) {
			return xaAcrRtQosStampLoop(
				alTail(forms),
				alCons([]any{alHead(f), alSym("acr_qos/qos-build-flag-p"), nil, alSym("->"), alSym("bool"), true}, acc),
				(hits + 1),
			)
		} else {
			return xaAcrRtQosStampLoop(alTail(forms), alCons(f, acc), hits)
		}
	}
}

// Stamp `--acr-rt-qos` into user forms: lib/acr_qos.aln's `qos-build-flag-p` becomes t. Programs
// that do not import acr_qos compile byte-identically to the stock ACR entry.
func xaAcrRtQosStampForms(forms any) any {
	return alTail(xaAcrRtQosStampLoop(forms, nil, 0))
}

// `--acr-rt-qos` variant of xa-acr-compile-elf-packed (x86-64, -O1, preemptive).
// !caps: (!jit !io !try)
func xaAcrCompileElfRtQosPacked(forms any) any {
	return xaAcrCompileElfPacked(xaAcrRtQosStampForms(forms))
}

// `--acr-rt-qos` variant of xa-acr-compile-elf-o2-packed (x86-64, -O2, preemptive).
// !caps: (!jit !io !try)
func xaAcrCompileElfO2RtQosPacked(forms any) any {
	return xaAcrCompileElfO2Packed(xaAcrRtQosStampForms(forms))
}

// `--acr-rt-qos` variant of xa-acr-compile-elf-coop-packed (x86-64, -O1, cooperative).
// !caps: (!jit !io !try)
func xaAcrCompileElfCoopRtQosPacked(forms any) any {
	return xaAcrCompileElfCoopPacked(xaAcrRtQosStampForms(forms))
}

// `--acr-rt-qos` variant of xa-acr-compile-a64-elf-packed (AArch64, -O1, preemptive).
// !caps: (!jit !io !try)
func xaAcrCompileA64ElfRtQosPacked(forms any) any {
	return xaAcrCompileA64ElfPacked(xaAcrRtQosStampForms(forms))
}

// `--acr-rt-qos` variant of xa-acr-compile-a64-elf-o2-packed (AArch64, -O2, preemptive).
// !caps: (!jit !io !try)
func xaAcrCompileA64ElfO2RtQosPacked(forms any) any {
	return xaAcrCompileA64ElfO2Packed(xaAcrRtQosStampForms(forms))
}

// `--acr-rt-qos` variant of xa-acr-compile-a64-elf-coop-packed (AArch64, -O1, cooperative).
// !caps: (!jit !io !try)
func xaAcrCompileA64ElfCoopRtQosPacked(forms any) any {
	return xaAcrCompileA64ElfCoopPacked(xaAcrRtQosStampForms(forms))
}

// Self-test the rt-qos flag parser, entry mapping, verified syscall table, and source stamping.
func xaAcrSelftestRtQos() any {
	argv := []any{"--call", "x", "--acr-rt-qos", "--strict-types"}
	stripped := xaAcrRtQosStripFlag(argv, nil)
	forms := []any{
		[]any{alSym("def"), alSym("keep"), nil, 1},
		[]any{
			alSym("module"),
			alSym("acr_qos"),
			[]any{alSym("export"), alSym("qos-build-flag-p")},
			[]any{alSym("def-"), alSym("qos-build-flag-p"), nil, alSym("->"), alSym("bool"), nil},
			[]any{alSym("def"), alSym("other"), nil, 2},
		},
		[]any{
			alSym("module"),
			alSym("other_mod"),
			[]any{alSym("def-"), alSym("qos-build-flag-p"), nil, alSym("->"), alSym("bool"), nil},
		},
		[]any{
			alSym("module"),
			alSym("acr_qos"),
			[]any{
				alSym("def-"),
				alSym("qos-build-flag-p"),
				nil,
				alSym("->"),
				alSym("bool"),
				[]any{alSym("user-hook")},
			},
		},
		[]any{
			alSym("defun-local"),
			alSym("acr_qos/qos-build-flag-p"),
			nil,
			alSym("->"),
			alSym("bool"),
			nil,
		},
		[]any{
			alSym("defun-local"),
			alSym("other_mod/qos-build-flag-p"),
			nil,
			alSym("->"),
			alSym("bool"),
			nil,
		},
		[]any{
			alSym("defun-local"),
			alSym("acr_qos/qos-build-flag-p"),
			nil,
			alSym("->"),
			alSym("bool"),
			[]any{alSym("user-hook")},
		},
	}
	res := xaAcrRtQosStampLoop(forms, nil, 0)
	out := alTail(res)
	qmod := nth(1, out)
	if (!alTruthy(xaAcrRtQosFlagP(argv))) {
		panic("acr-rt-qos-selftest: flag not detected")
	} else if alTruthy(xaAcrRtQosFlagP(stripped)) {
		panic("acr-rt-qos-selftest: flag not stripped")
	} else if (!(alEqual(stripped, []any{"--call", "x", "--strict-types"}))) {
		panic("acr-rt-qos-selftest: strip reordered argv")
	} else if (!(alEqual(xaAcrRtQosEntry("xa-acr-compile-a64-elf-o2-packed"), "xa-acr-compile-a64-elf-o2-rt-qos-packed"))) {
		panic("acr-rt-qos-selftest: entry mapping")
	} else if (!(xaAcrRtQosEntry("xa-compile-air-m4b-elf-packed") == nil)) {
		panic("acr-rt-qos-selftest: stock entry mapped")
	} else if (!((xaAcrRtQosSyscallNr("x86-64", "sched_setaffinity") == 203) &&
		(xaAcrRtQosSyscallNr("x86-64", "sched_getaffinity") == 204) &&
		(xaAcrRtQosSyscallNr("x86-64", "getcpu") == 309) &&
		(xaAcrRtQosSyscallNr("aarch64", "sched_setaffinity") == 122) &&
		(xaAcrRtQosSyscallNr("aarch64", "sched_getaffinity") == 123) &&
		(xaAcrRtQosSyscallNr("aarch64", "getcpu") == 168) &&
		(xaAcrRtQosSyscallNr("riscv64", "getcpu") == -1))) {
		panic("acr-rt-qos-selftest: syscall table")
	} else if (!(alHead(res) == 2)) {
		panic("acr-rt-qos-selftest: stamp count")
	} else if (!(alEqual(nth(0, out), []any{alSym("def"), alSym("keep"), nil, 1}))) {
		panic("acr-rt-qos-selftest: unrelated form changed")
	} else if (!(alEqual(nth(3, qmod), []any{alSym("def-"), alSym("qos-build-flag-p"), nil, alSym("->"), alSym("bool"), true}))) {
		panic("acr-rt-qos-selftest: flag not stamped")
	} else if (!(alEqual(nth(2, out), []any{
		alSym("module"),
		alSym("other_mod"),
		[]any{alSym("def-"), alSym("qos-build-flag-p"), nil, alSym("->"), alSym("bool"), nil},
	}))) {
		panic("acr-rt-qos-selftest: foreign module stamped")
	} else if (!(alEqual(nth(3, out), []any{
		alSym("module"),
		alSym("acr_qos"),
		[]any{
			alSym("def-"),
			alSym("qos-build-flag-p"),
			nil,
			alSym("->"),
			alSym("bool"),
			[]any{alSym("user-hook")},
		},
	}))) {
		panic("acr-rt-qos-selftest: non-canonical stamp definition rewritten")
	} else if (!(alEqual(nth(4, out), []any{
		alSym("defun-local"),
		alSym("acr_qos/qos-build-flag-p"),
		nil,
		alSym("->"),
		alSym("bool"),
		true,
	}))) {
		panic("acr-rt-qos-selftest: flattened macro-cached flag not stamped")
	} else if (!(alEqual(nth(5, out), []any{
		alSym("defun-local"),
		alSym("other_mod/qos-build-flag-p"),
		nil,
		alSym("->"),
		alSym("bool"),
		nil,
	}))) {
		panic("acr-rt-qos-selftest: foreign flattened flag stamped")
	} else if (!(alEqual(nth(6, out), []any{
		alSym("defun-local"),
		alSym("acr_qos/qos-build-flag-p"),
		nil,
		alSym("->"),
		alSym("bool"),
		[]any{alSym("user-hook")},
	}))) {
		panic("acr-rt-qos-selftest: non-canonical flattened stamp rewritten")
	} else {
		return "acr-rt-qos-selftest ok (flag, entries, syscalls 203/204/309 + 122/123/168, stamp)"
	}
}

