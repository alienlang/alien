// [Alien pure view (go) | 6 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Closed-world dyn elimination for alien-lean: thread forms are expanded first (the Lean front end expands them
// only after the trait pass), the reach set honours `--roots`, and `pre` is the program before module flattening.
func xalT21DynDesugar(forms any, pre any, roots any) any {
	if (!alTruthy(xat21HasDynP([]any{forms}))) {
		return alCons(true, forms)
	} else {
		return xalLetOk(
			xf(xalExpandThreadForms(forms))(),
			xat21DynDesugar(xf, pre, xalT18bComputeReach(xf, roots)),
		)
	}
}

// True for a `(dyn spec)` type form.
func xalT21DynTypeP(e any) bool {
	return (pairp(e) && alTruthy(xat21Is(alHead(e), "dyn")) && (xat21Plen(e) == 2))
}

// Module rewriting of a `dyn` spec: the trait head names a definition (traits live in the module's definition
// map, not its type map), so it is qualified like a function name; the rest of the spec is rewritten as types.
func xalT21RwDynSpec(spec any, tpset any, env any) any {
	if alTruthy(xat21NameP(spec)) {
		return xalModRwSym(spec, nil, nil, env)
	} else if (pairp(spec) && alTruthy(xat21NameP(alHead(spec)))) {
		return xalLetOk(
			(hd(xalModRwSym(alHead(spec), nil, nil, env)))(tl(xalModRwType(alTail(spec), tpset, env))),
			alCons(true, alCons(hd, tl)),
		)
	} else {
		return xalModRwType(spec, tpset, env)
	}
}

// Module rewriting of a `(dyn spec)` type form.
func xalT21RwDynType(e any, tpset any, env any) any {
	return xalLetOk((sp(xalT21RwDynSpec(nth(1, e), tpset, env)))(), alCons(true, []any{alHead(e), sp}))
}

// Scope-aware closedness (Section 5.5 rule 1): `xal-t12-pred-closed-p` delegates here.
func xalT21PredClosedP(e any, binder any) bool {
	return (xat21PredFreeBad([]any{e}, []any{binder}) == nil)
}

// Refinement front end for alien-lean (Sections 5.4 and 5.5), run on the raw program.
func xalT21RefineDesugar(forms any) any {
	return xat21RefineDesugar(forms)
}

