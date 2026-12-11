// [Alien pure view (go) | 132 fns, 0 structs | 30 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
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
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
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

// Preserve the original ISA/PAL impl chain, adding only the disabled ACR feature arms.
// stash-mode: 'open (object/--lib), 'none (closed binary with no recv-match), or 'tracked (closed binary with recv-match).
// local
func xaAcrFeatureTarget(target any, nodeP any, reactorP any, stashMode any) any {
	if (alTruthy(nodeP) && alTruthy(reactorP) && alEq(stashMode, alSym("tracked"))) {
		return target
	} else {
		td := func() any { if stringp(target) { return xaTgtLookup(target) }; return target }()
		chain := xaAirRtTargetChain(target)
		r0 := func() any {
			if alEq(stashMode, alSym("none")) {
				return alCons("acr-no-recv-stash", chain)
			} else if alEq(stashMode, alSym("open")) {
				return alCons("acr-open-stash", chain)
			} else {
				return chain
			}
		}()
		r := func() any { if alTruthy(reactorP) { return r0 }; return alCons("acr-no-reactor", r0) }()
		return []any{
			nth(0, td),
			nth(1, td),
			nth(2, td),
			nth(3, td),
			nth(4, td),
			nth(5, td),
			nth(6, td),
			func() any { if alTruthy(nodeP) { return r }; return alCons("acr-no-node", r) }(),
		}
	}
}

// Detect any visited routine from the reactor manifest, including UDP, Unix, signals and probe hooks.
// local
func xaAcrReachedReactorP(sigs any, visited any) any {
	return alAnd(
		pairp(sigs),
		func() any {
			return alOr(
				xaSbHasP(alHead(alHead(sigs)), visited),
				func() any {
					return xaAcrReachedReactorP(alTail(sigs), visited)
				},
			)
		},
	)
}

// Stock node builtin labels may also be roots (e.g. address-taken aliases).
// local
func xaAcrStockNodeRefP(refs any) any {
	return alAnd(
		pairp(refs),
		func() any {
			return alOr(
				alEqual(alHead(refs), "rt_b_node_listen"),
				func() any {
					return alOr(
						alEqual(alHead(refs), "rt_b_node_connect"),
						func() any {
							return alOr(
								alEqual(alHead(refs), "rt_clo_node_listen"),
								func() any {
									return alOr(
										alEqual(alHead(refs), "rt_clo_node_connect"),
										func() any {
											return xaAcrStockNodeRefP(alTail(refs))
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Return true iff refs contains string name nm.
func xaAcrRefsHasP(nm any, refs any) any {
	return alAnd(
		pairp(refs),
		func() any {
			return alOr(alEqual(alHead(refs), nm), func() any { return xaAcrRefsHasP(nm, alTail(refs)) })
		},
	)
}

// Remove stock rt_b_recv_stash_{put,take} from refs when a closed ACR executable links its own TC+122968 wrappers.
func xaAcrDropStashRefs(refs any, acc any) any {
	if (refs == nil) {
		return reverse(acc)
	} else {
		x := alHead(refs)
		return xaAcrDropStashRefs(
			alTail(refs),
			func() any { if (alEqual(x, "rt_b_recv_stash_put") || alEqual(x, "rt_b_recv_stash_take")) { return acc }; return alCons(x, acc) }(),
		)
	}
}

// Add rt_acr_recv_stash_{put,take} to optional roots whenever user code references stock rt_b_recv_stash_{put,take}.
func xaAcrAddStashOptRefs(uRefs any, optRefs any) any {
	r1 := func() any { if alTruthy(xaAcrRefsHasP("rt_b_recv_stash_put", uRefs)) { return alCons("rt_acr_recv_stash_put", optRefs) }; return optRefs }()
	if alTruthy(xaAcrRefsHasP("rt_b_recv_stash_take", uRefs)) {
		return alCons("rt_acr_recv_stash_take", r1)
	} else {
		return r1
	}
}

// Recognize any node routine or remote registration endpoint, even without a node builtin root.
// local
func xaAcrReachedNodeP(names any) any {
	return alAnd(
		pairp(names),
		func() any {
			return alOr(
				xaAcrPStartsWithP(alHead(names), "rt_acr_node_"),
				func() any {
					return alOr(
						alEqual(alHead(names), "rt_acr_rmon_add"),
						func() any {
							return alOr(
								alEqual(alHead(names), "rt_acr_rwatch_attach"),
								func() any {
									return xaAcrReachedNodeP(alTail(names))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Probe the closed call graph without passive scheduler/actor hooks. Re-enable features reached by any
// independent root, then rescan for their newly exposed dependencies. Each feature can only be added.
// local
func xaAcrFeatureReach(roots any, aliases any, bodies any, target any, nodeP any, reactorP any, stashMode any) any {
	td := xaAcrFeatureTarget(target, nodeP, reactorP, stashMode)
	seen := xaAirRtRawWorklist(roots, map[any]any{}, aliases, bodies, td, map[any]any{})
	node1 := alOr(nodeP, func() any { return xaAcrReachedNodeP(mapKeys(seen)) })
	reactor1 := alOr(
		reactorP,
		func() any {
			return alOr(node1, func() any { return xaAcrReachedReactorP(xaAcrReactorExpectedSigs(), seen) })
		},
	)
	if (alEqual(node1, nodeP) && alEqual(reactor1, reactorP)) {
		return alCons(seen, td)
	} else {
		return xaAcrFeatureReach(roots, aliases, bodies, target, node1, reactor1, stashMode)
	}
}

// Index reactor syscall stubs as graph leaves, so unused assembly does not escape AIR pruning.
// local
func xaAcrReactorAsmLeaves(roots any, m any) any {
	if (roots == nil) {
		return m
	} else {
		nm := alHead(alHead(roots))
		return xaAcrReactorAsmLeaves(alTail(roots), xaSbPut(nm, nm, m))
	}
}

// Add the optional reactor syscall labels to the assembly leaf map.
// local
func xaAcrOptionalAsmLeaves(m any) any {
	return xaAcrReactorAsmLeaves(xaAcrReactorAsmRoots(true), m)
}

// Omit unreferenced syscall stub bodies. The x86-64 sigreturn failure label is local to its stub.
// local
func xaAcrPruneAsmLeaves(ir any, lblOp any, leaves any, visited any, keep any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else {
		ins := alHead(ir)
		label := func() any { if alEqual(alHead(ins), lblOp) { return nth(1, ins) }; return nil }()
		keep1 := func() any {
			if ((label == nil) || alEqual(label, "rt_acr_signal_return_failed")) {
				return keep
			} else if alTruthy(xaSbHasP(label, leaves)) {
				return xaSbHasP(label, visited)
			} else {
				return true
			}
		}()
		return xaAcrPruneAsmLeaves(
			alTail(ir),
			lblOp,
			leaves,
			visited,
			keep1,
			func() any { if alTruthy(keep1) { return alCons(ins, acc) }; return acc }(),
		)
	}
}

// Closed ELF images retain only reachable optional syscall stubs.
func xaAcrShakeAsm(ir any, lblOp any, shaken any) any {
	return xaAcrPruneAsmLeaves(ir, lblOp, xaAcrOptionalAsmLeaves(map[any]any{}), nth(2, shaken), true, nil)
}

// Pre-shake optional ACR routines and builtin closure records from lowered AIR, ASM and relocations.
// Return (kept-rforms kept-data-norm visited optional-target); stock lowering keeps its original target.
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
	aliasM := xaAcrOptionalAsmLeaves(xaAcrAddFnlblAliases(mapKeys(fnLblMap), fnLblMap, aliasM0, aliasM1))
	wl0 := xaRevPrepend(asmRefs, xaRevPrepend(extraRelocs, userRefs))
	nodeP := alOr(pairp(target), func() any { return xaAcrStockNodeRefP(wl0) })
	stashMode := func() any {
		if pairp(target) {
			return alSym("open")
		} else if (alTruthy(xaAcrRefsHasP("rt_b_recv_stash_put", wl0)) ||
			alTruthy(xaAcrRefsHasP("rt_b_recv_stash_take", wl0))) {
			return alSym("tracked")
		} else {
			return alSym("none")
		}
	}()
	reach := xaAcrFeatureReach(wl0, aliasM, bodyM, target, nodeP, nodeP, stashMode)
	visited := alHead(reach)
	keptRforms := xaAirRtRawFilterForms(optRforms, visited, nil)
	keptData := xaAcrShakeDataNorm(dataNorm, visited, aliasM0, nil)
	return []any{keptRforms, keptData, visited, alTail(reach)}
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

// Register the 7 __acr_b_* actor closure labels in fn-lbl-map for backend compile-fn selftests.
// local
func xaAcrStAddAcrBclos(fm any) any {
	__th_1 := fm
	__th_2 := xaSbPut("__acr_b_self", []any{"rt_acr_self", "rt_acr_clo_self", 0}, __th_1)
	__th_3 := xaSbPut("__acr_b_spawn", []any{"rt_acr_spawn", "rt_acr_clo_spawn", 2}, __th_2)
	__th_4 := xaSbPut("__acr_b_send", []any{"rt_acr_send", "rt_acr_clo_send", 2}, __th_3)
	__th_5 := xaSbPut("__acr_b_recv", []any{"rt_acr_recv", "rt_acr_clo_recv", 0}, __th_4)
	__th_6 := xaSbPut(
		"__acr_b_recv_timeout",
		[]any{"rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1},
		__th_5,
	)
	__th_7 := xaSbPut(
		"__acr_b_recv_mbox_raw",
		[]any{"rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1},
		__th_6,
	)
	__th_8 := xaSbPut("__acr_b_monitor", []any{"rt_acr_monitor", "rt_acr_clo_monitor", 1}, __th_7)
	__th_9 := xaSbPut("__acr_b_future", []any{"rt_acr_future", "rt_acr_clo_future", 1}, __th_8)
	__th_10 := xaSbPut("__acr_b_force", []any{"rt_acr_force", "rt_acr_clo_force", 1}, __th_9)
	__th_11 := xaSbPut("__acr_b_pmap", []any{"rt_acr_pmap", "rt_acr_clo_pmap", 2}, __th_10)
	__th_12 := xaSbPut("__acr_b_pmap_vec", []any{"rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2}, __th_11)
	__th_13 := xaSbPut("__acr_b_pfold", []any{"rt_acr_pfold", "rt_acr_clo_pfold", 4}, __th_12)
	__th_14 := xaSbPut("__acr_b_par_run", []any{"rt_acr_par_run", "rt_acr_clo_par_run", 1}, __th_13)
	__th_15 := xaSbPut(
		"__acr_b_node_listen",
		[]any{"rt_acr_node_listen", "rt_acr_clo_node_listen", 2},
		__th_14,
	)
	return xaSbPut(
		"__acr_b_node_connect",
		[]any{"rt_acr_node_connect", "rt_acr_clo_node_connect", 3},
		__th_15,
	)
}

// Run Stage 1 + xa-acr-audit-and-rewrite-mod on forms and assert that acr-pass fails closed.
// local
// !caps: (!jit !io !try)
func xaAcrStExpectAuditErr(label any, forms any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	r := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(nth(4, s1), nth(2, s1), nth(6, s1), true)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) && alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-pass:"))) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-pass reject for ", alCat(label, alCat("): ", formatSexp(r)))))
	}
}

// Assert that xa-try result r is an acr-pass error whose message contains needle, so each hook-stub case is
// rejected for its own reason rather than by an earlier, unrelated check.
// local
func xaAcrStExpectMsg(label any, r any, needle any) any {
	if (alEq(alAt(r, 0), alSym("err")) &&
		alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-pass:")) &&
		(stringFind(alAt(r, 1), needle, 0) >= 0)) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-pass reject containing \"", needle, "\" for ", label, "): ", formatSexp(r)))
	}
}

// Run Stage 1 (o2-p selects -O2) + xa-acr-audit-and-rewrite-mod on forms and assert an acr-pass reject naming
// needle.
// local
// !caps: (!jit !io !try)
func xaAcrStExpectAuditMsg(label any, forms any, o2P any, needle any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, o2P)
	r := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(nth(4, s1), nth(2, s1), nth(6, s1), true)
		},
	)
	return xaAcrStExpectMsg(label, r, needle)
}

// Append a synthetic one-block caller fname (val parameter p, return list rets, instructions insts, terminator
// term) to the Stage 1 module of forms and assert that acr-pass rejects its hook call site naming needle.
// local
// !caps: (!jit !io !try)
func xaAcrStExpectSiteMsg(label any, forms any, fname any, rets any, insts any, term any, needle any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	lmod := nth(4, s1)
	badFn := xaAirOptRebuildFn(
		xaAirMkFn(fname, []any{[]any{"p", "val", nil}}, rets, 0, 0, nil, nil, nil, nil, nil),
		xaAirListToVec([]any{xaAirMkBlk(0, "entry", []any{[]any{"p", "val", nil}}, xaAirListToVec(insts), term, nil)}),
	)
	mut := xaAirMkMod(
		xaAirModName(lmod),
		xaAirModData(lmod),
		alCons(badFn, xaAirModFuncs(lmod)),
		xaAirModAttrs(lmod),
	)
	r := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(mut, nth(2, s1), nth(6, s1), true)
		},
	)
	return xaAcrStExpectMsg(label, r, needle)
}

// Return t iff attribute list attrs carries (cap c), or (caps c) when c is a capability bitmask.
// local
func xaAcrStAttrsCapP(attrs any, c any) any {
	if (attrs == nil) {
		return nil
	} else if (stringp(c) &&
		pairp(alHead(attrs)) &&
		alEqual(alStr(alHead(alHead(attrs))), "cap") &&
		pairp(alTail(alHead(attrs))) &&
		alEqual(alStr(nth(1, alHead(attrs))), c)) {
		return true
	} else if (numberp(c) &&
		pairp(alHead(attrs)) &&
		alEqual(alStr(alHead(alHead(attrs))), "caps") &&
		pairp(alTail(alHead(attrs))) &&
		alEqual(nth(1, alHead(attrs)), c)) {
		return true
	} else {
		return xaAcrStAttrsCapP(alTail(attrs), c)
	}
}

// Count call.rt instructions to rt-name in insts[i..n) that lack (cap c), plus those that carry it, as
// (cons missing present).
// local
func xaAcrStCapInsts(insts any, i any, n any, rtName any, c any, miss any, pres any) any {
	if (i >= n) {
		return alCons(miss, pres)
	} else {
		ins := xaAirVInstAt(insts, i)
		if (alEqual(alStr(xaAirInstOp(ins)), "call.rt") &&
			alEqual(xaAirVCalleeName(xaAirInstArgs(ins)), rtName)) {
			if alTruthy(xaAcrStAttrsCapP(xaAirInstAttrs(ins), c)) {
				return xaAcrStCapInsts(insts, alWrap((i + 1)), n, rtName, c, miss, alWrap((pres + 1)))
			} else {
				return xaAcrStCapInsts(insts, alWrap((i + 1)), n, rtName, c, alWrap((miss + 1)), pres)
			}
		} else {
			return xaAcrStCapInsts(insts, alWrap((i + 1)), n, rtName, c, miss, pres)
		}
	}
}

// Count rewritten hook call.rt/tailcall.rt sites to rt-name across blocks[b..nb) as (cons missing-cap present).
// local
func xaAcrStCapBlks(blks any, b any, nb any, rtName any, c any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := xaAirVBlkAt(blks, b)
		insts := xaAirBlkInsts(blk)
		r := xaAcrStCapInsts(insts, 0, xaAirVNinsts(insts), rtName, c, alHead(acc), alTail(acc))
		tm := xaAirBlkTerm(blk)
		tailP := ((!(tm == nil)) &&
			alEqual(alStr(xaAirTermOp(tm)), "tailcall.rt") &&
			alEqual(xaAirVCalleeName(xaAirTermArgs(tm)), rtName))
		r2 := func() any {
			if (!alTruthy(tailP)) {
				return r
			} else if alTruthy(xaAcrStAttrsCapP(xaAirTermAttrs(tm), c)) {
				return alCons(alHead(r), alWrap((alTail(r) + 1)))
			} else {
				return alCons(alWrap((alHead(r) + 1)), alTail(r))
			}
		}()
		return xaAcrStCapBlks(blks, alWrap((b + 1)), nb, rtName, c, r2)
	}
}

// Assert that every rewritten site of rt-name across fns carries (cap c) and that at least one site exists.
// local
func xaAcrStAssertHookCap(fns any, rtName any, c any, acc any) any {
	if (fns == nil) {
		if ((alHead(acc) == 0) && (alTail(acc) > 0)) {
			return true
		} else {
			panic(alCat("acr-pass-selftest FAILED: hook sites of ", rtName, " missing (cap ", alStr(c), "): ", formatSexp(acc)))
		}
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaAcrStAssertHookCap(
			alTail(fns),
			rtName,
			c,
			xaAcrStCapBlks(blks, 0, xaAirVNblks(blks), rtName, c, acc),
		)
	}
}

// Run xa-acr-verify-post-ra-cfg-norm with explicit TC-addressing mode r15-p and assert acr-cfg fails closed.
// local
// !caps: !try
func xaAcrStExpectCfgErrMode(label any, fnName any, ir any, r15P any) any {
	r := xaTry(
		func() any {
			return xaAcrVerifyPostRaCfgNorm(fnName, xaNormInsts(ir), nil, r15P)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) && alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-cfg:"))) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-cfg reject for ", alCat(label, alCat("): ", formatSexp(r)))))
	}
}

// Run xa-acr-verify-post-ra-cfg on a mutant IR list and assert that acr-cfg fails closed.
// local
// !caps: !try
func xaAcrStExpectCfgErr(label any, fnName any, ir any) any {
	return xaAcrStExpectCfgErrJt(label, fnName, ir, nil)
}

// Run xa-acr-verify-post-ra-cfg-opts with jump-table map jm on a mutant IR list and assert that acr-cfg fails closed.
// local
// !caps: !try
func xaAcrStExpectCfgErrJt(label any, fnName any, ir any, jm any) any {
	r := xaTry(
		func() any {
			return xaAcrVerifyPostRaCfgOpts(fnName, ir, jm)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) && alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-cfg:"))) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-cfg reject for ", alCat(label, alCat("): ", formatSexp(r)))))
	}
}

// Collect call.rt/tailcall.rt and h.clo.new target names across one block's instructions.
// local
func xaAcrStScanInsts(insts any, i any, n any, rtM any, cloM any) any {
	if (i >= n) {
		return alCons(rtM, cloM)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		tgt := xaAirVCalleeName(xaAirInstArgs(ins))
		if alEqual(op, "call.rt") {
			return xaAcrStScanInsts(insts, alWrap((i + 1)), n, xaSbPut(tgt, true, rtM), cloM)
		} else if alEqual(op, "h.clo.new") {
			return xaAcrStScanInsts(insts, alWrap((i + 1)), n, rtM, xaSbPut(tgt, true, cloM))
		} else {
			return xaAcrStScanInsts(insts, alWrap((i + 1)), n, rtM, cloM)
		}
	}
}

// Collect call.rt/tailcall.rt and h.clo.new target names across all blocks of a function.
// local
func xaAcrStScanBlks(blks any, i any, nb any, rtM any, cloM any) any {
	if (i >= nb) {
		return alCons(rtM, cloM)
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		r0 := xaAcrStScanInsts(insts, 0, xaAirVNinsts(insts), rtM, cloM)
		tm := xaAirBlkTerm(blk)
		rt1 := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "tailcall.rt")) { return xaSbPut(xaAirVCalleeName(xaAirTermArgs(tm)), true, alHead(r0)) }; return alHead(r0) }()
		return xaAcrStScanBlks(blks, alWrap((i + 1)), nb, rt1, alTail(r0))
	}
}

// Collect all call.rt/tailcall.rt and h.clo.new target names across an AIR-L module.
// local
func xaAcrStScanMod(fns any, rtM any, cloM any) any {
	if (fns == nil) {
		return alCons(rtM, cloM)
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		r := xaAcrStScanBlks(blks, 0, xaAirVNblks(blks), rtM, cloM)
		return xaAcrStScanMod(alTail(fns), alHead(r), alTail(r))
	}
}

// Compile every AIR-L function via xa-be-x64-compile-fn, apply the production peephole (xa-peephole-o2 when o2-p,
// else the module's tier) and verify its post-RA machine CFG with its exact jump tables, as
// xa-acr-c-compile-user-fns does.
// local
func xaAcrStCompileAndVerify(fns any, fnLblMap any, dataMap any, cmod any, o2P any, cnt any, maxNp any) any {
	if (fns == nil) {
		return alCons(cnt, maxNp)
	} else {
		fn := alHead(fns)
		fname := xaAirFnName(fn)
		oldData := xaCmodXcmdata(cmod)
		cr := xaBeX64CompileFn(fn, fnLblMap, dataMap, cmod, nil)
		if alTruthy(xaAirErrP(cr)) {
			panic(xaCat4("acr-pass-selftest: x64 compile failed for ", fname, ": ", alTail(cr)))
		} else {
			ir0 := nth(0, alTail(cr))
			ncmod := nth(1, alTail(cr))
			ir := func() any { if alTruthy(o2P) { return xaPeepholeO2(ir0) }; return xaPeepholeForMod(ir0, ncmod) }()
			jtblMap := xaAcrExtractJtbls(xaCmodXcmdata(ncmod), oldData, nil, map[any]any{})
			vr := xaAcrVerifyPostRaCfgOpts(fname, ir, jtblMap)
			if ((alHead(vr) == nil) || (alTail(vr) <= 0)) {
				panic(alCat("acr-pass-selftest: bad CFG verifier result for ", fname))
			} else {
				return xaAcrStCompileAndVerify(
					alTail(fns),
					fnLblMap,
					dataMap,
					ncmod,
					o2P,
					alWrap((cnt + 1)),
					func() any { if (alTail(vr) > maxNp) { return alTail(vr) }; return maxNp }(),
				)
			}
		}
	}
}

// Assert that condition cond-p holds, otherwise abort selftest with msg.
// local
func xaAcrStAssert(condP any, msg any) any {
	if alTruthy(condP) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED: ", msg))
	}
}

// Cons n trivial filler definitions (st-fill-<i>) onto acc, so a selftest module reaches the parallel size of the
// fused front half.
// local
func xaAcrStFillForms(i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAcrStFillForms(
			alWrap((i + 1)),
			n,
			alCons([]any{
				alSym("def"),
				alSym(alCat("st-fill-", alStr(i))),
				[]any{alSym("x")},
				[]any{alSym("fx+"), alSym("x"), i},
			}, acc),
		)
	}
}

// Prepare forms as xa-acr-front does, then run the fused fast path (fast-p) or the canonical front half on them.
// local
// !caps: (!jit !io !try)
func xaAcrStFrontRun(forms any, o2P any, fastP any) any {
	cmod0 := xaAirPrepCmodOpts(forms, "all", true, nil, true, o2P, nil, nil, true)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	lm := xaAirBuildFnLblMap(cmod0, topFn)
	if alTruthy(fastP) {
		return xaAcrFrFast(cmod0, topFn, lm, true, "acr-st: jit")
	} else {
		return xaAcrFrSeq(cmod0, topFn, lm, true, true, "acr-st: jit")
	}
}

// Assert that the fused fast path returns exactly the canonical front half (-O1 and -O2) on a parallel-size module
// with a hook stub, and that a malformed stub there fails the fast path and draws the canonical rejection.
// local
// !caps: (!jit !io !try)
func xaAcrStFrontFastPath() any {
	good := xaAcrStFillForms(
		0,
		180,
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("eq"), alSym("p"), alSym("s")},
				},
			},
			[]any{
				alSym("def"),
				alSym("do-link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_link"), alSym("p")},
			},
		},
	)
	bad := xaAcrStFillForms(
		0,
		180,
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("eq"), alSym("p"), alSym("p")},
			},
			[]any{
				alSym("def"),
				alSym("do-link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_link"), alSym("p")},
			},
		},
	)
	fastBad := xaTry(
		func() any {
			return xaAcrStFrontRun(bad, nil, true)
		},
	)
	frontBad := xaTry(
		func() any {
			return xaAcrFront(bad, nil, true, "acr-st: jit")
		},
	)
	xaAcrStAssert(
		alEqual(xaAcrStFrontRun(good, nil, true), xaAcrStFrontRun(good, nil, nil)),
		"fused front half differs from the canonical front half (-O1)",
	)
	xaAcrStAssert(
		alEqual(xaAcrStFrontRun(good, true, true), xaAcrStFrontRun(good, true, nil)),
		"fused front half differs from the canonical front half (-O2)",
	)
	xaAcrStAssert(
		alEq(alAt(fastBad, 0), alSym("err")),
		"fused front half accepted a malformed hook stub",
	)
	return xaAcrStExpectMsg("front-fast-path-bad-stub", frontBad, "must declare !actors")
}

// Check that no stock actor rt_clo_* label remains in bclo-refs.
// local
func xaAcrStNoStockActorBclos(refs any) any {
	if (refs == nil) {
		return true
	} else if alTruthy(xaAcrPActorStockCloP(alHead(refs))) {
		return nil
	} else {
		return xaAcrStNoStockActorBclos(alTail(refs))
	}
}

// Reject malformed Wave 6.5 hooks before their calls become privileged runtime calls.
// local
// !caps: (!jit !io !try)
func xaAcrStEndpointSignalHooks() any {
	xaAcrStExpectAuditMsg(
		"signal-arm-no-io",
		[]any{
			[]any{alSym("def"), alSym("__acr_rt_signal_arm"), nil, nil},
			[]any{alSym("def"), alSym("f"), nil, []any{alSym("__acr_rt_signal_arm")}},
		},
		nil,
		"must declare !io",
	)
	xaAcrStExpectAuditMsg(
		"signal-wait-no-timeout-argument",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_signal_wait"),
				nil,
				alSym("!io"),
				[]any{alSym("let"), []any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}}, nil},
			},
			[]any{alSym("def"), alSym("f"), nil, alSym("!io"), []any{alSym("__acr_rt_signal_wait")}},
		},
		nil,
		"takes 0 parameter(s), expected 1",
	)
	return xaAcrStExpectAuditMsg(
		"peer-address-first-class-stub",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_tcp_peer_addr"),
				[]any{alSym("fd")},
				alSym("!io"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
					[]any{alSym("if"), []any{alSym("eq"), alSym("fd"), 0}, nil, ""},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!io"), alSym("!dyn")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("g"), alSym("__acr_rt_tcp_peer_addr")}},
					[]any{alSym("funcall"), alSym("g"), 0},
				},
			},
		},
		nil,
		"first-class value",
	)
}

// Check feature gating, hook rewrites and forbidden runtime references in audit order.
// local
// !caps: (!jit !io !try)
func xaAcrStAuditCases() any {
	xaAcrStExpectAuditErr(
		"mmap-file",
		[]any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!fs-ro")},
				[]any{alSym("mmap-file"), "/tmp/x"},
			},
		},
	)
	xaAcrStExpectAuditErr(
		"xa-jit-call",
		[]any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!jit"), alSym("!io"), alSym("!try")},
				[]any{
					alSym("xa-jit-call"),
					[]any{alSym("quote"), []any{[]any{alSym("def"), alSym("g"), nil, 1}}},
					[]any{alSym("quote"), alSym("g")},
					nil,
				},
			},
		},
	)
	xaAcrStExpectAuditErr(
		"hclo-mmap-file",
		[]any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!fs-ro"), alSym("!dyn")},
				[]any{alSym("let"), []any{[]any{alSym("g"), alSym("mmap-file")}}, alSym("g")},
			},
		},
	)
	xaAcrStEndpointSignalHooks()
	{
		nlForms := []any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!net"), alSym("!actors")},
				[]any{alSym("node-listen"), 1, 9000},
			},
		}
		nlS1 := xaAirM4bStage1User(nlForms, "all", true, nil, nil)
		nlR := xaTry(
			func() any {
				return xaAcrAuditAndRewriteMod(nth(4, nlS1), nth(2, nlS1), nth(6, nlS1), true)
			},
		)
		xaAcrStAssert(alEq(alAt(nlR, 0), alSym("ok")), "node-listen should be accepted by acr-pass now")
	}
	xaAcrStExpectAuditMsg(
		"hook-stub-no-cap",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("eq"), alSym("p"), alSym("p")},
			},
			[]any{alSym("def"), alSym("f"), []any{alSym("p")}, []any{alSym("__acr_rt_link"), alSym("p")}},
		},
		nil,
		"must declare !actors",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-first-class",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_trap_exit"),
				[]any{alSym("flag")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("if"), alSym("flag"), true, nil},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!actors"), alSym("!dyn")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("g"), alSym("__acr_rt_trap_exit")}},
					[]any{alSym("funcall"), alSym("g"), true},
				},
			},
		},
		nil,
		"first-class value",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-wrong-arity",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_exit_signal"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("eq"), alSym("p"), alSym("s")},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_exit_signal"), alSym("p")},
			},
		},
		nil,
		"takes 1 parameter(s), expected 2",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-extra-arity",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_tcp_close"),
				[]any{alSym("fd"), alSym("x")},
				alSym("!io"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
					[]any{
						alSym("if"),
						[]any{alSym("fx="), alSym("_t"), 0},
						nil,
						[]any{alSym("eq"), alSym("fd"), alSym("x")},
					},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("fd")},
				alSym("!io"),
				[]any{alSym("__acr_rt_tcp_close"), alSym("fd"), alSym("fd")},
			},
		},
		nil,
		"takes 2 parameter(s), expected 1",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-f64-o1",
		[]any{
			[]any{
				alSym("def-"),
				alSym("__acr_rt_trap_exit"),
				[]any{[]any{alSym("x"), alSym("f64")}},
				alSym("->"),
				alSym("f64"),
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("+"), alSym("x"), 1.0},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!actors")},
				[]any{alSym("list"), "got", []any{alSym("__acr_rt_trap_exit"), 3.14}},
			},
		},
		nil,
		"hook stub __acr_rt_trap_exit",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-f64-o2",
		[]any{
			[]any{
				alSym("def-"),
				alSym("__acr_rt_trap_exit"),
				[]any{[]any{alSym("x"), alSym("f64")}},
				alSym("->"),
				alSym("f64"),
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("+"), alSym("x"), 1.0},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!actors")},
				[]any{alSym("list"), "got", []any{alSym("__acr_rt_trap_exit"), 3.14}},
			},
		},
		true,
		"hook stub __acr_rt_trap_exit",
	)
	{
		linkForms := []any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("eq"), alSym("p"), alSym("s")},
				},
			},
			[]any{
				alSym("def"),
				alSym("do-link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_link"), alSym("p")},
			},
		}
		xaAcrStExpectSiteMsg(
			"hook-site-tailcall-arity",
			linkForms,
			"bad_site_arity",
			[]any{"val"},
			nil,
			xaAirMkTerm(
				"tailcall",
				[]any{
					[]any{alSym("imm-sym"), "__acr_rt_link"},
					[]any{alSym("var"), "p"},
					[]any{alSym("var"), "p"},
				},
				nil,
				nil,
			),
			"called with 2 argument(s)",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-call-arity",
			linkForms,
			"bad_site_call0",
			[]any{"val"},
			[]any{
				xaAirMkInst(
					[]any{[]any{"r", "val"}},
					"call",
					[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}},
					nil,
					nil,
					nil,
				),
			},
			xaAirMkTerm("ret", []any{[]any{alSym("var"), "r"}}, nil, nil),
			"called with 0 argument(s)",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-raw-i64-arg",
			linkForms,
			"bad_site_i64",
			[]any{"val"},
			nil,
			xaAirMkTerm(
				"tailcall.u",
				[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}, []any{alSym("imm-i"), 5}},
				nil,
				nil,
			),
			"non-val argument",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-f64-dst",
			linkForms,
			"bad_site_f64",
			[]any{"val"},
			[]any{
				xaAirMkInst(
					[]any{[]any{"r", "f64"}},
					"call.u",
					[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}, []any{alSym("var"), "p"}},
					nil,
					nil,
					nil,
				),
			},
			xaAirMkTerm("ret", []any{[]any{alSym("var"), "p"}}, nil, nil),
			"result is not a single val",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-f64-tail",
			linkForms,
			"bad_site_f64_tail",
			[]any{"f64"},
			nil,
			xaAirMkTerm(
				"tailcall",
				[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}, []any{alSym("var"), "p"}},
				nil,
				nil,
			),
			"result is not a single val",
		)
	}
	{
		sH := xaAirM4bStage1User(
			[]any{
				[]any{
					alSym("def"),
					alSym("evil__acr_rt_exit_signal"),
					[]any{alSym("p"), alSym("r")},
					alSym("!io"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, alSym("r"), alSym("p")},
					},
				},
				[]any{
					alSym("def"),
					alSym("pure-kill"),
					[]any{alSym("p")},
					alSym("!io"),
					[]any{alSym("evil__acr_rt_exit_signal"), alSym("p"), []any{alSym("quote"), alSym("kill")}},
				},
				[]any{
					alSym("def"),
					alSym("__acr_rt_epoll_wait_fd"),
					[]any{alSym("fd"), alSym("ev"), alSym("tmo")},
					alSym("!io"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, nil, alSym("fd")},
					},
				},
				[]any{
					alSym("def"),
					alSym("raw-wait"),
					[]any{alSym("fd")},
					alSym("!io"),
					[]any{alSym("__acr_rt_epoll_wait_fd"), alSym("fd"), 1, 0},
				},
				[]any{
					alSym("def"),
					alSym("__acr_rt_unlink"),
					[]any{alSym("p")},
					[]any{alSym("!actors")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("s"), []any{alSym("self")}}},
						[]any{alSym("eq"), alSym("p"), alSym("s")},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-unlink"),
					[]any{alSym("p")},
					[]any{alSym("!actors")},
					[]any{alSym("__acr_rt_unlink"), alSym("p")},
				},
			},
			"all",
			true,
			nil,
			nil,
		)
		hR := xaAcrAuditAndRewriteMod(nth(4, sH), nth(2, sH), nth(6, sH), nil)
		hFns := xaAirModFuncs(nth(0, hR))
		hRt := alHead(xaAcrStScanMod(hFns, map[any]any{}, map[any]any{}))
		sA := xaAirM4bStage1User(
			[]any{
				[]any{
					alSym("def"),
					alSym("__acr_rt_exit_signal"),
					[]any{alSym("p"), alSym("r")},
					[]any{alSym("!actors")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("s"), []any{alSym("self")}}},
						[]any{alSym("if"), []any{alSym("eq"), alSym("p"), alSym("s")}, alSym("r"), true},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-exit"),
					[]any{alSym("p"), alSym("r")},
					[]any{alSym("!actors")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("x"), []any{alSym("__acr_rt_exit_signal"), alSym("p"), alSym("r")}}},
						[]any{alSym("if"), alSym("x"), 1, 0},
					},
				},
				[]any{
					alSym("def"),
					alSym("__acr_rt_udp_send_to"),
					[]any{alSym("fd"), alSym("host"), alSym("port"), alSym("data"), alSym("tmo")},
					alSym("!io"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{
							alSym("if"),
							[]any{alSym("fx="), alSym("_t"), 0},
							nil,
							[]any{alSym("list"), alSym("fd"), alSym("host"), alSym("port"), alSym("data"), alSym("tmo")},
						},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-udp"),
					[]any{alSym("fd")},
					alSym("!io"),
					[]any{alSym("__acr_rt_udp_send_to"), alSym("fd"), "127.0.0.1", 9, "x", 0},
				},
			},
			"all",
			true,
			nil,
			true,
		)
		aR := xaAcrAuditAndRewriteMod(nth(4, sA), nth(2, sA), nth(6, sA), true)
		aFns := xaAirModFuncs(nth(0, aR))
		aRt := alHead(xaAcrStScanMod(aFns, map[any]any{}, map[any]any{}))
		xaAcrStAssert(
			(!(alTruthy(xaSbHasP("rt_acr_exit_signal", hRt)))),
			"suffix-named function rewritten to a hook",
		)
		xaAcrStAssert(
			(!(alTruthy(xaSbHasP("rt_acr_epoll_wait_fd", hRt)))),
			"raw-i64 epoll name rewritten to a hook",
		)
		xaAcrStAssert(xaSbHasP("rt_acr_unlink", hRt), "missing rt_acr_unlink hook rewrite")
		xaAcrStAssert(
			xaSbHasP("rt_acr_exit_signal", aRt),
			"missing rt_acr_exit_signal hook rewrite (-O2)",
		)
		xaAcrStAssert(
			xaSbHasP("rt_acr_udp_send_to", aRt),
			"missing rt_acr_udp_send_to hook rewrite (-O2)",
		)
		xaAcrStAssertHookCap(hFns, "rt_acr_unlink", "actors", alCons(0, 0))
		xaAcrStAssertHookCap(aFns, "rt_acr_exit_signal", "actors", alCons(0, 0))
		xaAcrStAssertHookCap(aFns, "rt_acr_udp_send_to", "io", alCons(0, 0))
	}
	xaAcrStExpectAuditMsg(
		"hook-stub-sendfile-io-only",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_tcp_sendfile"),
				[]any{alSym("fd"), alSym("spec"), alSym("tmo")},
				alSym("!io"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
					[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, nil, alSym("fd")},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("fd")},
				alSym("!io"),
				[]any{alSym("__acr_rt_tcp_sendfile"), alSym("fd"), "x", 0},
			},
		},
		nil,
		"must declare !io !fs-ro",
	)
	{
		sF := xaAirM4bStage1User(
			[]any{
				[]any{
					alSym("def"),
					alSym("__acr_rt_tcp_sendfile"),
					[]any{alSym("fd"), alSym("spec"), alSym("tmo")},
					[]any{alSym("!io"), alSym("!fs-ro")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, nil, alSym("fd")},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-sendfile"),
					[]any{alSym("fd")},
					[]any{alSym("!io"), alSym("!fs-ro")},
					[]any{alSym("__acr_rt_tcp_sendfile"), alSym("fd"), "x", 0},
				},
			},
			"all",
			true,
			nil,
			nil,
		)
		fR := xaAcrAuditAndRewriteMod(nth(4, sF), nth(2, sF), nth(6, sF), true)
		fFns := xaAirModFuncs(nth(0, fR))
		xaAcrStAssertHookCap(fFns, "rt_acr_tcp_sendfile", 3, alCons(0, 0))
	}
	sOk := xaAirM4bStage1User(
		[]any{[]any{alSym("def"), alSym("id"), []any{alSym("x")}, alSym("x")}},
		"all",
		true,
		nil,
		nil,
	)
	rBclo := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(nth(4, sOk), nth(2, sOk), []any{"rt_clo_mmap_file"}, true)
		},
	)
	badLmod := xaAirMkMod(
		"m",
		[]any{[]any{"d0", "sym", "rt_b_mmap_file"}},
		xaAirModFuncs(nth(4, sOk)),
		xaAirModAttrs(nth(4, sOk)),
	)
	rData := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(badLmod, nth(2, sOk), nil, true)
		},
	)
	xaAcrStAssert(alEq(alAt(rBclo, 0), alSym("err")), "bclo-refs0 rt_clo_mmap_file not rejected")
	return xaAcrStAssert(alEq(alAt(rData, 0), alSym("err")), "lmod-data rt_b_mmap_file not rejected")
}

// Exercise rewriting, poll insertion and compilation at both optimization levels; retain O1 stats.
// local
// !caps: (!jit !io !try)
func xaAcrStRewriteProgram() any {
	forms := []any{
		[]any{
			alSym("def"),
			alSym("spin-sum"),
			[]any{alSym("n"), alSym("acc")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("n"), 0},
				alSym("acc"),
				[]any{
					alSym("spin-sum"),
					[]any{alSym("fx-"), alSym("n"), 1},
					[]any{alSym("fx+"), alSym("acc"), alSym("n")},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("nested-loop"),
			[]any{alSym("i"), alSym("j"), alSym("acc")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("i"), 0},
				alSym("acc"),
				[]any{
					alSym("if"),
					[]any{alSym("fx<="), alSym("j"), 0},
					[]any{alSym("nested-loop"), []any{alSym("fx-"), alSym("i"), 1}, 5, alSym("acc")},
					[]any{
						alSym("nested-loop"),
						alSym("i"),
						[]any{alSym("fx-"), alSym("j"), 1},
						[]any{alSym("fx+"), alSym("acc"), []any{alSym("fx+"), alSym("i"), alSym("j")}},
					},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("two-switches"),
			[]any{alSym("x"), alSym("y")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("a"),
						[]any{
							alSym("case"),
							alSym("x"),
							[]any{0, 10},
							[]any{1, 20},
							[]any{2, 30},
							[]any{3, 40},
							[]any{4, 50},
							[]any{5, 60},
							[]any{alSym("else"), 99},
						},
					},
					[]any{
						alSym("b"),
						[]any{
							alSym("case"),
							alSym("y"),
							[]any{0, 1},
							[]any{1, 2},
							[]any{2, 3},
							[]any{3, 4},
							[]any{4, 5},
							[]any{5, 6},
							[]any{alSym("else"), 7},
						},
					},
				},
				[]any{alSym("fx+"), alSym("a"), alSym("b")},
			},
		},
		[]any{
			alSym("def"),
			alSym("mixed-switch"),
			[]any{alSym("x"), alSym("y")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("r"),
						[]any{
							alSym("case"),
							alSym("x"),
							[]any{0, []any{alSym("fx+"), alSym("y"), 1}},
							[]any{1, alSym("y")},
							[]any{2, []any{alSym("fx*"), alSym("y"), 2}},
							[]any{3, 7},
							[]any{4, alSym("y")},
							[]any{5, []any{alSym("fx-"), alSym("y"), 3}},
							[]any{alSym("else"), 0},
						},
					},
				},
				[]any{alSym("fx+"), alSym("r"), 1},
			},
		},
		[]any{
			alSym("def"),
			alSym("make-adder"),
			[]any{alSym("k")},
			[]any{alSym("lambda"), []any{alSym("x")}, []any{alSym("fx+"), alSym("x"), alSym("k")}},
		},
		[]any{
			alSym("def"),
			alSym("ping"),
			[]any{alSym("n")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("n"), 0},
				0,
				[]any{alSym("pong"), []any{alSym("fx-"), alSym("n"), 1}},
			},
		},
		[]any{
			alSym("def"),
			alSym("pong"),
			[]any{alSym("n")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("n"), 0},
				1,
				[]any{alSym("ping"), []any{alSym("fx-"), alSym("n"), 1}},
			},
		},
		[]any{
			alSym("def"),
			alSym("try-demo"),
			[]any{alSym("x")},
			[]any{alSym("!try")},
			[]any{
				alSym("xa-try"),
				[]any{
					alSym("lambda"),
					nil,
					[]any{
						alSym("if"),
						[]any{alSym("fx="), alSym("x"), 0},
						[]any{alSym("error"), "boom"},
						[]any{alSym("fx+"), alSym("x"), 1},
					},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("par-demo"),
			[]any{alSym("xs"), alSym("v")},
			[]any{alSym("!actors"), alSym("!dyn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("f"), []any{alSym("future"), []any{alSym("+"), 1, 2}}},
					[]any{alSym("fv"), []any{alSym("force"), alSym("f")}},
					[]any{
						alSym("pl"),
						[]any{
							alSym("par-let"),
							[]any{
								[]any{alSym("a"), []any{alSym("+"), 10, 20}},
								[]any{alSym("b"), []any{alSym("+"), 30, 40}},
							},
							[]any{alSym("+"), alSym("a"), alSym("b")},
						},
					},
					[]any{
						alSym("m1"),
						[]any{
							alSym("pmap"),
							[]any{alSym("lambda"), []any{alSym("x")}, []any{alSym("+"), alSym("x"), 1}},
							alSym("xs"),
						},
					},
					[]any{
						alSym("m2"),
						[]any{
							alSym("pmap-vec"),
							[]any{alSym("lambda"), []any{alSym("x")}, []any{alSym("+"), alSym("x"), 1}},
							alSym("v"),
						},
					},
					[]any{
						alSym("pf"),
						[]any{
							alSym("pfold"),
							[]any{alSym("lambda"), []any{alSym("x")}, alSym("x")},
							[]any{alSym("lambda"), []any{alSym("a"), alSym("b")}, []any{alSym("+"), alSym("a"), alSym("b")}},
							0,
							alSym("xs"),
						},
					},
					[]any{alSym("pclos"), []any{alSym("list"), alSym("force")}},
				},
				[]any{
					alSym("list"),
					alSym("fv"),
					alSym("pl"),
					alSym("m1"),
					alSym("m2"),
					alSym("pf"),
					alSym("pclos"),
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("actor-demo"),
			[]any{alSym("target")},
			[]any{alSym("!actors"), alSym("!dyn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("me"), []any{alSym("self")}},
					[]any{
						alSym("child"),
						[]any{
							alSym("spawn"),
							[]any{
								alSym("lambda"),
								[]any{alSym("a"), alSym("b")},
								[]any{alSym("fx+"), alSym("a"), alSym("b")},
							},
							[]any{alSym("list"), 1, 2},
						},
					},
					[]any{alSym("mon"), []any{alSym("monitor"), alSym("child")}},
					[]any{alSym("t1"), []any{alSym("recv-timeout"), 10}},
					[]any{alSym("m1"), []any{alSym("recv")}},
					[]any{
						alSym("m2"),
						[]any{
							alSym("recv-match"),
							[]any{[]any{alSym("list"), []any{alSym("quote"), alSym("ok")}, alSym("v")}, alSym("v")},
							[]any{alSym("after"), 5, []any{alSym("quote"), alSym("to")}},
						},
					},
					[]any{
						alSym("clos"),
						[]any{
							alSym("list"),
							alSym("self"),
							alSym("spawn"),
							alSym("send"),
							alSym("recv"),
							alSym("recv-timeout"),
							alSym("monitor"),
							alSym("car"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("null"), alSym("target")},
					[]any{
						alSym("list"),
						alSym("me"),
						alSym("child"),
						alSym("mon"),
						alSym("t1"),
						alSym("m1"),
						alSym("m2"),
						alSym("clos"),
					},
					[]any{alSym("send"), alSym("target"), alSym("m2")},
				},
			},
		},
	}
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	fnLblMap := xaAcrStAddAcrBclos(nth(1, s1))
	cmod0b := nth(2, s1)
	dataMap := nth(3, s1)
	lmod0 := nth(4, s1)
	bclo0 := nth(6, s1)
	coopR := xaAcrAuditAndRewriteMod(lmod0, cmod0b, bclo0, nil)
	coopStats := nth(2, coopR)
	preR := xaAcrAuditAndRewriteMod(lmod0, cmod0b, bclo0, true)
	lmodNew := nth(0, preR)
	bcloNew := nth(1, preR)
	stats := nth(2, preR)
	scan := xaAcrStScanMod(xaAirModFuncs(lmodNew), map[any]any{}, map[any]any{})
	rtSeen := alHead(scan)
	cloSeen := alTail(scan)
	xaAcrStAssert((nth(2, coopStats) == 0), "coop mode should insert 0 polls")
	xaAcrStAssert((nth(1, coopStats) > 0), "coop mode should rewrite actor ops")
	xaAcrStAssert((nth(0, stats) > 0), "expected non-zero function count")
	xaAcrStAssert((nth(1, stats) >= 12), "expected actor call + closure rewrites")
	xaAcrStAssert((nth(2, stats) > 0), "expected preemption polls inserted")
	xaAcrStAssert(
		xaAcrStNoStockActorBclos(bcloNew),
		"stock actor rt_clo_* leaked into bclo-refs-new",
	)
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_self", rtSeen)))), "rt_b_self not rewritten")
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_spawn", rtSeen)))), "rt_b_spawn not rewritten")
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_send", rtSeen)))), "rt_b_send not rewritten")
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_recv", rtSeen)))), "rt_b_recv not rewritten")
	xaAcrStAssert(
		(!(alTruthy(xaSbHasP("rt_b_recv_timeout", rtSeen)))),
		"rt_b_recv_timeout not rewritten",
	)
	xaAcrStAssert(
		(!(alTruthy(xaSbHasP("rt_b_recv_mbox_raw", rtSeen)))),
		"rt_b_recv_mbox_raw not rewritten",
	)
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_monitor", rtSeen)))), "rt_b_monitor not rewritten")
	xaAcrStAssert(xaSbHasP("rt_acr_self", rtSeen), "missing rt_acr_self")
	xaAcrStAssert(xaSbHasP("rt_acr_spawn", rtSeen), "missing rt_acr_spawn")
	xaAcrStAssert(xaSbHasP("rt_acr_send", rtSeen), "missing rt_acr_send")
	xaAcrStAssert(xaSbHasP("rt_acr_recv", rtSeen), "missing rt_acr_recv")
	xaAcrStAssert(xaSbHasP("rt_acr_recv_timeout", rtSeen), "missing rt_acr_recv_timeout")
	xaAcrStAssert(xaSbHasP("rt_acr_recv_mbox_raw", rtSeen), "missing rt_acr_recv_mbox_raw")
	xaAcrStAssert(xaSbHasP("rt_acr_monitor", rtSeen), "missing rt_acr_monitor")
	xaAcrStAssert(xaSbHasP("rt_acr_poll", rtSeen), "missing rt_acr_poll")
	xaAcrStAssert(xaSbHasP("__acr_b_self", cloSeen), "missing __acr_b_self")
	xaAcrStAssert(xaSbHasP("__acr_b_spawn", cloSeen), "missing __acr_b_spawn")
	xaAcrStAssert(xaSbHasP("__acr_b_send", cloSeen), "missing __acr_b_send")
	xaAcrStAssert(xaSbHasP("__acr_b_recv", cloSeen), "missing __acr_b_recv")
	xaAcrStAssert(xaSbHasP("__acr_b_recv_timeout", cloSeen), "missing __acr_b_recv_timeout")
	xaAcrStAssert(xaSbHasP("__acr_b_monitor", cloSeen), "missing __acr_b_monitor")
	cv := xaAcrStCompileAndVerify(xaAirModFuncs(lmodNew), fnLblMap, dataMap, cmod0b, nil, 0, 0)
	s1O2 := xaAirM4bStage1User(forms, "all", true, nil, true)
	preO2 := xaAcrAuditAndRewriteMod(nth(4, s1O2), nth(2, s1O2), nth(6, s1O2), true)
	cvO2 := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, preO2)),
		xaAcrStAddAcrBclos(nth(1, s1O2)),
		nth(3, s1O2),
		nth(2, s1O2),
		true,
		0,
		0,
	)
	dtS1 := xaAirM4bStage1User(
		[]any{
			[]any{
				alSym("def"),
				alSym("g"),
				[]any{alSym("b"), alSym("x"), alSym("n")},
				[]any{alSym("list"), alSym("b"), alSym("x"), alSym("n")},
			},
			[]any{
				alSym("def-"),
				alSym("f"),
				[]any{[]any{alSym("b"), alSym("str")}, []any{alSym("m"), alSym("map")}},
				[]any{alSym("g"), alSym("b"), []any{alSym("get"), alSym("m"), 51}, 3},
			},
			[]any{
				alSym("def"),
				alSym("use-f"),
				[]any{alSym("b"), alSym("m")},
				[]any{alSym("f"), alSym("b"), alSym("m")},
			},
		},
		"all",
		true,
		true,
		true,
	)
	dtPre := xaAcrAuditAndRewriteMod(nth(4, dtS1), nth(2, dtS1), nth(6, dtS1), true)
	dtCv := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, dtPre)),
		xaAcrStAddAcrBclos(nth(1, dtS1)),
		nth(3, dtS1),
		nth(2, dtS1),
		true,
		0,
		0,
	)
	xaAcrStAssert((alHead(cvO2) > 0), "-O2 compile-and-verify returned 0 funcs")
	xaAcrStAssert((alHead(dtCv) > 0), "-O2 dead-trampoline program returned 0 funcs")
	return alCons(cv, stats)
}

// Check cycle-header safety, exact path lengths and post-RA CFG acceptance and rejection.
// local
// !caps: !try
func xaAcrStCfgCases() any {
	{
		ptrFn := xaAirOptRebuildFn(
			xaAirMkFn(
				"ptr_hdr_bad",
				[]any{[]any{"p", "ptr", nil}},
				[]any{"val"},
				0,
				0,
				nil,
				nil,
				nil,
				nil,
				nil,
			),
			xaAirListToVec(
				[]any{
					xaAirMkBlk(
						0,
						"entry",
						[]any{[]any{"p", "ptr", nil}},
						[]any{},
						xaAirMkTerm(
							"jump",
							[]any{[]any{alSym("blk-ref"), "hdr", []any{[]any{alSym("var"), "p"}}}},
							nil,
							nil,
						),
						nil,
					),
					xaAirMkBlk(
						1,
						"hdr",
						[]any{[]any{"q", "ptr", nil}},
						[]any{},
						xaAirMkTerm(
							"jump",
							[]any{[]any{alSym("blk-ref"), "hdr", []any{[]any{alSym("var"), "q"}}}},
							nil,
							nil,
						),
						nil,
					),
				},
			),
		)
		ptrMod := xaAirMkMod("ptr_bad", nil, []any{ptrFn}, nil)
		ptrR := xaTry(
			func() any {
				return xaAcrAuditAndRewriteMod(ptrMod, nil, nil, true)
			},
		)
		xaAcrStAssert(
			alEq(alAt(ptrR, 0), alSym("err")),
			"cycle header with raw ptr param was not rejected",
		)
	}
	xaAcrStAssert(
		(xaAcrCfgAllPaths(
			0,
			5,
			nil,
			0,
			[]any{1, 2, 4, 3, 7},
			[]any{[]any{1, 2}, []any{3}, []any{3}, nil, nil},
			"decimal_diamond",
			"acr-cfg: poll-free cycle detected in ",
		) == 8),
		"longest post-RA path did not include the longer arm and shared join",
	)
	xaAcrStExpectCfgErr(
		"poll-free-loop-after-entry",
		"mut_loop",
		[]any{
			[]any{0, "xfn_mut_loop"},
			[]any{18, 5},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Lhdr"},
			[]any{12, 7, 8},
			[]any{10, 7, 0},
			[]any{5, "ne", ".Lhdr"},
			[]any{19, 5},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"poll-free-entry-loop",
		"mut_entry_loop",
		[]any{[]any{0, "xfn_mut_el"}, []any{12, 7, 8}, []any{5, "ne", "xfn_mut_el"}, []any{21}},
	)
	xaAcrStExpectCfgErr(
		"unpolled-ext-tail-jmp",
		"mut_tail",
		[]any{[]any{0, "xfn_mut_tail"}, []any{7, "xfn_other"}},
	)
	xaAcrStExpectCfgErr(
		"unpolled-indirect-jmp-r",
		"mut_ind",
		[]any{[]any{0, "xfn_mut_ind"}, []any{2, 11, 10, 4}, []any{60, 11}},
	)
	xaAcrStExpectCfgErr(
		"spoofed-jtbl-clobbered-reg",
		"mut_spoof",
		[]any{
			[]any{0, "xfn_mut_spoof"},
			[]any{15, 11, "xjtbl_0"},
			[]any{2, 11, 10, 4},
			[]any{60, 11},
			[]any{0, "xjta_0"},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"backedge-lands-after-poll",
		"mut_after_poll",
		[]any{
			[]any{0, "xfn_mut_ap"},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Lafter"},
			[]any{11, 7, 8},
			[]any{7, ".Lafter"},
		},
	)
	xaAcrStExpectCfgErr(
		"address-taken-pad-ext-tail-jmp",
		"mut_pad",
		[]any{
			[]any{0, "xfn_mut_pad"},
			[]any{15, 0, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{21},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"shield-bypass-dead-edge-into-pad",
		"shield_bypass",
		[]any{
			[]any{0, "xfn_shield"},
			[]any{15, 0, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{21},
			[]any{0, 90000001},
			[]any{7, 90000002},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"polled-edge-into-pad",
		"mut_polled_pad",
		[]any{
			[]any{0, "xfn_mut_pp"},
			[]any{15, 0, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{7, 90000002},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"rip-load-addr-taken-pad",
		"mut_rip_pad",
		[]any{
			[]any{0, "xfn_mut_rp"},
			[]any{16, 1, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"local-call-target-entry",
		"mut_lcall",
		[]any{
			[]any{0, "xfn_mut_lc"},
			[]any{9, "rt_acr_poll"},
			[]any{9, 90000002},
			[]any{21},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"global-entry-after-poll",
		"mut_global",
		[]any{
			[]any{0, "xfn_mut_ge"},
			[]any{9, "rt_acr_poll"},
			[]any{0, "xfn_mut_ge_alt"},
			[]any{7, "xfn_other"},
		},
	)
	{
		deadR := xaAcrVerifyPostRaCfg(
			"dead_tramp",
			[]any{
				[]any{0, "xfn_dead_tramp"},
				[]any{9, "rt_acr_poll"},
				[]any{10, 1, 7},
				[]any{5, "ne", 90000040},
				[]any{7, 90000042},
				[]any{0, 90000039},
				[]any{7, 90000040},
				[]any{0, 90000042},
				[]any{7, "xfn_other"},
				[]any{0, 90000040},
				[]any{9, "rt_b_map_get_raw"},
				[]any{7, 90000042},
			},
		)
		immR := xaAcrVerifyPostRaCfg(
			"dead_tramp_imm",
			[]any{
				[]any{0, "xfn_dead_imm"},
				[]any{9, "rt_acr_poll"},
				[]any{4, 1, 90000042},
				[]any{10, 1, 90000039},
				[]any{5, "ne", 90000040},
				[]any{7, 90000042},
				[]any{0, 90000039},
				[]any{7, 90000040},
				[]any{0, 90000042},
				[]any{7, "xfn_other"},
				[]any{0, 90000040},
				[]any{9, "rt_b_map_get_raw"},
				[]any{7, 90000042},
			},
		)
		xaAcrStAssert(
			alEq(alHead(deadR), true),
			"dead -O2 trampoline label wrongly treated as an entry root",
		)
		xaAcrStAssert(
			alEq(alHead(immR), true),
			"numeric immediate wrongly treated as a label reference",
		)
	}
	jtIr := []any{
		[]any{0, "xfn_jt"},
		[]any{9, "rt_acr_poll"},
		[]any{10, 0, 0},
		[]any{5, "e", "xjta_b_1"},
		[]any{0, ".Ldisp"},
		[]any{15, 11, "xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "xjta_b_2"},
		[]any{21},
		[]any{4, 0, 1},
		[]any{21},
		[]any{0, "xjta_b_1"},
		[]any{7, ".Ldisp"},
	}
	jtOkIr := []any{
		[]any{0, "xfn_jt_ok"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "xjtbl_8"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "xjta_b_3"},
		[]any{21},
		[]any{4, 0, 1},
		[]any{21},
		[]any{0, "xjta_b_4"},
		[]any{4, 0, 2},
		[]any{21},
	}
	jtOk := xaAcrVerifyPostRaCfgOpts(
		"jt_ok",
		jtOkIr,
		xaSbPut("xjtbl_8", []any{"xjta_b_3", "xjta_b_4"}, map[any]any{}),
	)
	xaAcrStExpectCfgErrJt(
		"jtbl-exact-target-poll-free-cycle",
		"jt_cycle",
		jtIr,
		xaSbPut("xjtbl_7", []any{"xjta_b_2", "xjta_b_1"}, map[any]any{}),
	)
	xaAcrStExpectCfgErrJt(
		"jtbl-nonlocal-target",
		"jt_ext",
		jtOkIr,
		xaSbPut("xjtbl_8", []any{"xjta_b_3", "xfn_other"}, map[any]any{}),
	)
	xaAcrStExpectCfgErrJt(
		"jtbl-missing-table",
		"jt_missing",
		jtOkIr,
		xaSbPut("xjtbl_9", []any{"xjta_b_3"}, map[any]any{}),
	)
	return xaAcrStAssert(alEq(alHead(jtOk), true), "exact jump-table wiring rejected a valid dispatch")
}

// In the load-to-jump window, only the whitelisted non-clobbering moves preserve the exact table edge.
// local
// !caps: !try
func xaAcrStJtblMoveCases() any {
	prefix := []any{
		[]any{0, "xfn_jt_move"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "xjtbl_8"},
		[]any{44, 11, 11, 0},
	}
	suffix := []any{[]any{60, 11}, []any{0, "xjta_b_3"}, []any{21}}
	tables := xaSbPut("xjtbl_8", []any{"xjta_b_3"}, map[any]any{})
	valid := xaAppendFast(
		prefix,
		alCons([]any{1, 0, 3}, alCons([]any{1, 1, 11}, alCons([]any{2, 10, 5, -16}, suffix))),
	)
	clobber := xaAppendFast(prefix, alCons([]any{1, 0, 3}, alCons([]any{1, 11, 3}, suffix)))
	clobberMem := xaAppendFast(prefix, alCons([]any{2, 11, 5, -16}, suffix))
	nonFrame := xaAppendFast(prefix, alCons([]any{2, 0, 11, 0}, suffix))
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jt_move", valid, tables)),
		"unrelated moves invalidated a loaded jump table",
	)
	xaAcrStExpectCfgErrJt("jtbl-loaded-target-clobbered", "jt_move", clobber, tables)
	xaAcrStExpectCfgErrJt("jtbl-restore-clobbers-target", "jt_move", clobberMem, tables)
	return xaAcrStExpectCfgErrJt("jtbl-non-frame-load", "jt_move", nonFrame, tables)
}

// Jump-table dispatch fixture with the instructions `mid` between its table load and `jmp r11` (two copy-free targets
// listed in table xjtbl_jr, plus the bounds-check default).
// local
func xaAcrStJrIr(mid any) any {
	return xaAppendFast(
		[]any{
			[]any{0, "xfn_jr"},
			[]any{9, "rt_acr_poll"},
			[]any{1, 0, 3},
			[]any{10, 0, 2},
			[]any{5, "ae", ".Ljr_def"},
			[]any{15, 11, "xjtbl_jr"},
			[]any{44, 11, 11, 0},
		},
		xaAppendFast(
			mid,
			[]any{
				[]any{60, 11},
				[]any{0, "xjta_b_jr0"},
				[]any{4, 0, 1},
				[]any{21},
				[]any{0, "xjta_b_jr1"},
				[]any{4, 0, 2},
				[]any{21},
				[]any{0, ".Ljr_def"},
				[]any{4, 0, 3},
				[]any{21},
			},
		),
	)
}

// Poll-free cycle fixture: target xjta_b_jr1 of the xjtbl_jr dispatch, with the instructions `mid` between its table
// load and `jmp r11`, jumps straight back to the dispatch.
// local
func xaAcrStJrCycleIr(mid any) any {
	return xaAppendFast(
		[]any{
			[]any{0, "xfn_jrc"},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Ljr_disp"},
			[]any{15, 11, "xjtbl_jr"},
			[]any{44, 11, 11, 0},
		},
		xaAppendFast(
			mid,
			[]any{
				[]any{60, 11},
				[]any{0, "xjta_b_jr0"},
				[]any{21},
				[]any{0, "xjta_b_jr1"},
				[]any{7, ".Ljr_disp"},
			},
		),
	)
}

// Run the x86-64 verifier on IR with jump-table map jm and assert an acr-cfg reject naming needle.
// local
// !caps: !try
func xaAcrStExpectCfgMsg(label any, ir any, jm any, needle any) any {
	r := xaTry(
		func() any {
			return xaAcrVerifyPostRaCfgOpts(label, ir, jm)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) &&
		alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-cfg:")) &&
		(stringFind(alAt(r, 1), needle, 0) >= 0)) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-cfg reject containing \"", needle, "\" for ", label, "): ", formatSexp(r)))
	}
}

// Compile forms through Stage 1, the ACR rewrite, the x86-64 backend and the production peephole at -O1 and -O2,
// verifying each function's post-RA CFG with its exact jump tables (an unclaimed target aborts the selftest).
// local
// !caps: (!jit !io !try)
func xaAcrStJtPipeline(label any, forms any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	r1 := xaAcrAuditAndRewriteMod(nth(4, s1), nth(2, s1), nth(6, s1), true)
	cv1 := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, r1)),
		xaAcrStAddAcrBclos(nth(1, s1)),
		nth(3, s1),
		nth(2, s1),
		nil,
		0,
		0,
	)
	s2 := xaAirM4bStage1User(forms, "all", true, nil, true)
	r2 := xaAcrAuditAndRewriteMod(nth(4, s2), nth(2, s2), nth(6, s2), true)
	cv2 := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, r2)),
		xaAcrStAddAcrBclos(nth(1, s2)),
		nth(3, s2),
		nth(2, s2),
		true,
		0,
		0,
	)
	return xaAcrStAssert(((alHead(cv1) > 0) && (alHead(cv2) > 0)), alCat(label, " compiled 0 funcs"))
}

// Source of `name`, a dense switch on code (keys 20..29, default arm dflt) that runs only when p0 equals k: the
// backend then knows the value its saved temp is restored to before `jmp r11` and constant forwarding rewrites
// that restore into `mov reg, imm`, or `xor reg, reg` for 0.
// local
func xaAcrStJtConstSw(name any, k any, dflt any) any {
	return []any{
		alSym("def"),
		name,
		[]any{[]any{alSym("p0"), alSym("i64")}, []any{alSym("code"), alSym("i64")}},
		alSym("->"),
		alSym("str"),
		[]any{
			alSym("if"),
			[]any{alSym("fx="), alSym("p0"), k},
			[]any{
				alSym("case"),
				alSym("code"),
				[]any{20, "a"},
				[]any{21, "b"},
				[]any{22, "c"},
				[]any{23, "d"},
				[]any{24, "e"},
				[]any{25, "f"},
				[]any{26, "g"},
				[]any{27, "h"},
				[]any{28, "i"},
				[]any{29, "j"},
				[]any{alSym("else"), dflt},
			},
			[]any{alSym("str"), alSym("p0")},
		},
	}
}

// Constant-forwarded temp restores keep the dispatch: `mov reg, imm` and a self-zeroing xor32/xor64 verify, a
// poll-free cycle through either stays caught through the exact table edges, and the same forms writing r11 and a
// non-self xor32 fail closed. The switches whose restore the production peephole forwards from p0 = 999, 0, -42 and
// 268435455 (the largest fixnum whose tagged value fits an i32), and with p0 absent from the arms, verify.
// local
// !caps: (!jit !io !try)
func xaAcrStJtConstRestoreCases(jm any) any {
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jr_mov_imm", xaAcrStJrIr([]any{[]any{4, 0, 42}}), jm)),
		"a mov reg, imm temp restore dropped the jump-table dispatch",
	)
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jr_xor32_self", xaAcrStJrIr([]any{[]any{163, 0, 0}}), jm)),
		"a self-zeroing xor32 temp restore dropped the jump-table dispatch",
	)
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jr_xor64_self", xaAcrStJrIr([]any{[]any{27, 0, 0}}), jm)),
		"a self-zeroing xor64 temp restore dropped the jump-table dispatch",
	)
	xaAcrStExpectCfgMsg(
		"jr_cycle_mov_imm",
		xaAcrStJrCycleIr([]any{[]any{4, 0, 42}}),
		jm,
		"poll-free cycle",
	)
	xaAcrStExpectCfgMsg(
		"jr_cycle_xor32",
		xaAcrStJrCycleIr([]any{[]any{163, 0, 0}}),
		jm,
		"poll-free cycle",
	)
	xaAcrStExpectCfgMsg(
		"jr_mov_imm_r11",
		xaAcrStJrIr([]any{[]any{4, 11, 42}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_xor32_r11",
		xaAcrStJrIr([]any{[]any{163, 11, 11}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_xor64_r11",
		xaAcrStJrIr([]any{[]any{27, 11, 11}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_xor32_mix",
		xaAcrStJrIr([]any{[]any{163, 0, 3}}),
		jm,
		"unclaimed jump-table target",
	)
	return xaAcrStJtPipeline(
		"constant-forwarded restore program",
		[]any{
			xaAcrStJtConstSw(
				alSym("jr-b2"),
				999,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(
				alSym("jr-b2-zero"),
				0,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(
				alSym("jr-b2-neg"),
				-42,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(
				alSym("jr-b2-i32"),
				268435455,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(alSym("jr-b2-min"), 999, []any{alSym("str"), alSym("code")}),
		},
	)
}

// Complements xa-acr-st-jtbl-move-cases: a poll-free cycle through a target of a dispatch whose temp restore was
// forwarded into a copy is still caught (its edges stay the exact table), any other instruction in the load-to-jump
// window (an ALU op, a lea, a store, a call) drops the dispatch, constant-forwarded restores keep it
// (xa-acr-st-jt-const-restore-cases), and the nested switches of cron err-text, whose restore slot forwarding
// rewrites into a copy (as in protobuf dec-scalar and dwarf_line exec-ext), verify.
// local
// !caps: (!jit !io !try)
func xaAcrStJtRestoreCases() any {
	jm := xaSbPut("xjtbl_jr", []any{"xjta_b_jr0", "xjta_b_jr1"}, map[any]any{})
	xaAcrStExpectCfgMsg("jr_cycle", xaAcrStJrCycleIr([]any{[]any{1, 0, 3}}), jm, "poll-free cycle")
	xaAcrStExpectCfgMsg(
		"jr_xor_mix",
		xaAcrStJrIr([]any{[]any{27, 0, 3}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_lea",
		xaAcrStJrIr([]any{[]any{14, 0, 3, 8}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_store",
		xaAcrStJrIr([]any{[]any{3, 5, -16, 0}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_call",
		xaAcrStJrIr([]any{[]any{9, "rt_b_cons"}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStJtConstRestoreCases(jm)
	return xaAcrStJtPipeline(
		"nested switch program",
		[]any{
			[]any{
				alSym("def-"),
				alSym("nest-sw"),
				[]any{[]any{alSym("code"), alSym("i64")}},
				alSym("->"),
				alSym("str"),
				[]any{
					alSym("case"),
					alSym("code"),
					[]any{20, "unknown rule part"},
					[]any{21, "duplicate rule part"},
					[]any{22, "malformed rule part"},
					[]any{23, "unsupported rule part"},
					[]any{24, "FREQ is required"},
					[]any{25, "COUNT and UNTIL are mutually exclusive"},
					[]any{26, "BYDAY ordinals need FREQ=MONTHLY or YEARLY"},
					[]any{27, "BYMONTHDAY is not allowed with FREQ=WEEKLY"},
					[]any{28, "BYSETPOS needs another BYxxx part"},
					[]any{29, "BYDAY ordinal outside -5..5 for a monthly scope"},
					[]any{
						alSym("else"),
						[]any{
							alSym("cat"),
							"invalid value for ",
							[]any{
								alSym("case"),
								alSym("code"),
								[]any{0, "FREQ"},
								[]any{1, "INTERVAL (1..10000)"},
								[]any{2, "COUNT (1..100000)"},
								[]any{3, "UNTIL (YYYYMMDDTHHMMSSZ)"},
								[]any{4, "WKST"},
								[]any{5, "BYMONTH"},
								[]any{6, "BYMONTHDAY"},
								[]any{7, "BYDAY"},
								[]any{8, "BYHOUR"},
								[]any{9, "BYMINUTE"},
								[]any{10, "BYSECOND"},
								[]any{alSym("else"), "BYSETPOS"},
							},
						},
					},
				},
			},
			[]any{
				alSym("def"),
				alSym("use-nest-sw"),
				[]any{alSym("c")},
				[]any{alSym("nest-sw"), alSym("c")},
			},
		},
	)
}

// Verify inline 2-instruction x86-64 preemption fast-path acceptance (GS + tc-r15) and fail-closed mutation rejection.
// local
// !caps: !try
func xaAcrStInlinePollCases() any {
	gsB := xaAcrInlineDecBytesGs()
	r15B := xaAcrInlineDecBytesR15()
	badOffB := bytesConcat([]any{bytesU32(746801253), bytesByte(37), bytesU32(122888), bytesByte(1)})
	badImmB := bytesConcat([]any{bytesU32(746801253), bytesByte(37), bytesU32(122880), bytesByte(0)})
	loopSrc := []any{
		[]any{0, "xfn_ip_ok"},
		[]any{9, "rt_acr_poll"},
		[]any{0, ".Lhdr"},
		[]any{9, "rt_acr_poll"},
		[]any{12, 7, 8},
		[]any{10, 7, 0},
		[]any{5, "ne", ".Lhdr"},
		[]any{21},
	}
	gsIr := xaAcrInlinePollX64(loopSrc, "ip_ok", nil)
	r15Ir := xaAcrInlinePollX64(loopSrc, "ip_ok_r15", true)
	gsV := xaAcrVerifyPostRaCfgNorm("ip_ok", gsIr, nil, nil)
	r15V := xaAcrVerifyPostRaCfgNorm("ip_ok_r15", r15Ir, nil, true)
	xaAcrStAssert(alEq(alHead(gsV), true), "valid GS inline poll loop rejected")
	xaAcrStAssert(alEq(alHead(r15V), true), "valid tc-r15 inline poll loop rejected")
	xaAcrStExpectCfgErrMode("inline-r15-loop-in-gs-mode", "ip_r15_gs", r15Ir, nil)
	xaAcrStExpectCfgErrMode("inline-gs-loop-in-r15-mode", "ip_gs_r15", gsIr, true)
	xaAcrStExpectCfgErrMode(
		"inline-r15-tail-in-gs-mode",
		"ip_r15_t_gs",
		[]any{
			[]any{0, "xfn_ip_rg"},
			[]any{48, r15B},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
		nil,
	)
	xaAcrStExpectCfgErrMode(
		"inline-gs-tail-in-r15-mode",
		"ip_gs_t_r15",
		[]any{
			[]any{0, "xfn_ip_gr"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
		true,
	)
	xaAcrStExpectCfgErr(
		"inline-missing-dec",
		"ip_no_dec",
		[]any{
			[]any{0, "xfn_ip_nd"},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-off",
		"ip_bad_off",
		[]any{
			[]any{0, "xfn_ip_bo"},
			[]any{48, badOffB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-imm",
		"ip_bad_imm",
		[]any{
			[]any{0, "xfn_ip_bi"},
			[]any{48, badImmB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-cc",
		"ip_bad_cc",
		[]any{
			[]any{0, "xfn_ip_cc"},
			[]any{48, gsB},
			[]any{5, "l", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-callee",
		"ip_bad_callee",
		[]any{
			[]any{0, "xfn_ip_cal"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_self"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-missing-resume-jmp",
		"ip_no_jmp",
		[]any{
			[]any{0, "xfn_ip_nj"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-resume-target",
		"ip_bad_res",
		[]any{
			[]any{0, "xfn_ip_br"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_other"},
			[]any{0, ".Lacr_other"},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-dup-cold-lbl",
		"ip_dup_cold",
		[]any{
			[]any{0, "xfn_ip_dc"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
			[]any{0, ".Lacr_p_0"},
			[]any{21},
		},
	)
	return xaAcrStExpectCfgErr(
		"inline-loop-bad-cc",
		"ip_loop_cc",
		[]any{
			[]any{0, "xfn_ip_lc"},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Lhdr"},
			[]any{48, gsB},
			[]any{5, "l", ".Lacr_p_1"},
			[]any{0, ".Lacr_pr_1"},
			[]any{12, 7, 8},
			[]any{5, "ne", ".Lhdr"},
			[]any{21},
			[]any{0, ".Lacr_p_1"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_1"},
		},
	)
}

// Run the prefixed x86-64 verifier on IR with jump-table map jm and unit prefix pfx, asserting an acr-cfg reject.
// local
// !caps: !try
func xaAcrStExpectCfgPfxMsg(label any, ir any, jm any, pfx any, needle any) any {
	r := xaTry(
		func() any {
			return xaAcrVerifyPostRaCfgNormPfx(label, ir, jm, nil, pfx)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) &&
		alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-cfg:")) &&
		(stringFind(alAt(r, 1), needle, 0) >= 0)) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-cfg reject containing \"", needle, "\" for ", label, "): ", formatSexp(r)))
	}
}

// Verify exact unit-prefix anchoring in xa-acr-extract-jtbls-pfx and xa-acr-verify-post-ra-cfg-norm-pfx: accept the
// unit's own prefixed switch tables and reject unprefixed, foreign-unit, collision-prefix and unclaimed targets, and
// treat whole-program-style unprefixed xjta_/xjtd_ labels inside an XAO unit as entry roots.
// local
// !caps: !try
func xaAcrStJtblPfxCases() any {
	pfx := "o16070c67_"
	data := []any{
		[]any{47, "o16070c67_xjta_b_1"},
		[]any{0, "o16070c67_xjtbl_1"},
		[]any{47, "xjta_b_2"},
		[]any{0, "xjtbl_2"},
		[]any{47, "o99999999_xjta_b_3"},
		[]any{0, "o99999999_xjtbl_3"},
		[]any{47, "o16070c67_3_xjta_b_4"},
		[]any{0, "o16070c67_3_xjtbl_4"},
	}
	ext := xaAcrExtractJtblsPfx(data, nil, nil, map[any]any{}, alCat(pfx, "xjtbl_"))
	okIr := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "o16070c67_xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_xjta_b_1"},
		[]any{7, "o16070c67_xfn:m/b"},
		[]any{0, "o16070c67_xjta_b_2"},
		[]any{21},
	}
	okJm := xaSbPut("o16070c67_xjtbl_7", []any{"o16070c67_xjta_b_1", "o16070c67_xjta_b_2"}, map[any]any{})
	t03Ir := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_xjta_b_1"},
		[]any{7, "o16070c67_xfn:m/b"},
	}
	t03Jm := xaSbPut("xjtbl_7", []any{"o16070c67_xjta_b_1"}, map[any]any{})
	t04Ir := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "o99999999_xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_xjta_b_1"},
		[]any{7, "o16070c67_xfn:m/b"},
	}
	t04Jm := xaSbPut("o99999999_xjtbl_7", []any{"o16070c67_xjta_b_1"}, map[any]any{})
	t06Ir := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "o16070c67_xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_xjta_b_1"},
		[]any{21},
		[]any{0, "o16070c67_xjta_b_2"},
		[]any{7, "o16070c67_xfn:m/b"},
	}
	t06Jm := xaSbPut("o16070c67_xjtbl_7", []any{"o16070c67_xjta_b_1"}, map[any]any{})
	t23Ir := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "o16070c67_3_xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_3_xjta_b_1"},
		[]any{7, "o16070c67_xfn:m/b"},
		[]any{0, "o16070c67_3_xjta_b_2"},
		[]any{21},
	}
	t23Jm := xaSbPut(
		"o16070c67_3_xjtbl_7",
		[]any{"o16070c67_3_xjta_b_1", "o16070c67_3_xjta_b_2"},
		map[any]any{},
	)
	t24Ir := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "o16070c67_xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_xjta_b_1"},
		[]any{21},
		[]any{0, "o16070c67_xjtd_b_9"},
		[]any{7, "o16070c67_xfn:m/b"},
	}
	t31Ir := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "o16070c67_xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_xjta_b_1"},
		[]any{21},
		[]any{0, "xjta_b_5"},
		[]any{7, "o16070c67_xfn:m/b"},
	}
	t31dIr := []any{
		[]any{0, "xfn:m/sw"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "o16070c67_xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "o16070c67_xjta_b_1"},
		[]any{21},
		[]any{0, "xjtd_b_9"},
		[]any{7, "o16070c67_xfn:m/b"},
	}
	xaAcrStAssert(
		alEqual(xaSbGetVal("o16070c67_xjtbl_1", ext), []any{"o16070c67_xjta_b_1"}),
		"extract-jtbls-pfx dropped own prefixed table",
	)
	xaAcrStAssert(
		(!(alTruthy(xaSbHasP("xjtbl_2", ext)))),
		"extract-jtbls-pfx accepted unprefixed table",
	)
	xaAcrStAssert(
		(!(alTruthy(xaSbHasP("o99999999_xjtbl_3", ext)))),
		"extract-jtbls-pfx accepted foreign-unit table",
	)
	xaAcrStAssert(
		(!(alTruthy(xaSbHasP("o16070c67_3_xjtbl_4", ext)))),
		"extract-jtbls-pfx accepted collision-prefix table",
	)
	xaAcrStAssert(
		alEq(alHead(xaAcrVerifyPostRaCfgNormPfx("pfx_ok", okIr, okJm, nil, pfx)), true),
		"prefixed jump-table verifier rejected valid XAO switch arm tail-call",
	)
	xaAcrStExpectCfgPfxMsg("pfx_wp_reject", okIr, okJm, "", "unpolled external tail-jump")
	xaAcrStExpectCfgPfxMsg("pfx_unprefixed_tbl", t03Ir, t03Jm, pfx, "unclaimed jump-table target")
	xaAcrStExpectCfgPfxMsg("pfx_foreign_tbl", t04Ir, t04Jm, pfx, "unclaimed jump-table target")
	xaAcrStExpectCfgPfxMsg("pfx_orphan_arm", t06Ir, t06Jm, pfx, "unclaimed jump-table target")
	xaAcrStExpectCfgPfxMsg("pfx_collide_unit", t23Ir, t23Jm, pfx, "unpolled external tail-jump")
	xaAcrStExpectCfgPfxMsg(
		"pfx_unclaimed_default",
		t24Ir,
		t06Jm,
		pfx,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgPfxMsg("pfx_unprefixed_arm", t31Ir, t06Jm, pfx, "unpolled external tail-jump")
	return xaAcrStExpectCfgPfxMsg(
		"pfx_unprefixed_default",
		t31dIr,
		t06Jm,
		pfx,
		"unpolled external tail-jump",
	)
}

// Check audit, actor rewrites, polls and post-RA CFG safety in pipeline order.
// !caps: (!jit !io !try)
func xaAcrSelftestPass() any {
	xaAcrStAuditCases()
	r := xaAcrStRewriteProgram()
	cv := alHead(r)
	stats := alTail(r)
	xaAcrStCfgCases()
	xaAcrStJtblMoveCases()
	xaAcrStJtRestoreCases()
	xaAcrStJtblPfxCases()
	xaAcrStInlinePollCases()
	xaAcrStFrontFastPath()
	return alCat("acr-pass-selftest ok: funcs=", alStr(alHead(cv)), " rewrites=", alStr(nth(1, stats)), " polls=", alStr(nth(2, stats)), " max_nonpoll=", alStr(alTail(cv)))
}

