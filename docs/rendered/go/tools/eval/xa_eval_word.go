// [Alien pure view (go) | 2 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }

func init() {
	xaeDefBBytesAt(xaeBBytesU16At, "bytes-u16-at", 2, bytesU16At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU56At, "bytes-u56-at", 7, bytesU56At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU16beAt, "bytes-u16be-at", 2, bytesU16beAt)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU32beAt, "bytes-u32be-at", 4, bytesU32beAt)
}

func init() {
	xaeDefB(xaeBFxmulhi, "fxmulhi", fxmulhi, idx, idx)
}

func init() {
	xaeDefB(xaeBStrbufPushU16, "strbuf-push-u16!", strbufPushU16Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushU32, "strbuf-push-u32!", strbufPushU32Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushU56, "strbuf-push-u56!", strbufPushU56Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushU64, "strbuf-push-u64!", strbufPushU64Bang, any, any)
}

func init() {
	xaeDefBBytesAt(xaeBBytesF64At, "bytes-f64-at", 8, bytesF64At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesF32At, "bytes-f32-at", 4, bytesF32At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesF64beAt, "bytes-f64be-at", 8, bytesF64beAt)
}

func init() {
	xaeDefB(xaeBF64VecMake, "f64-vec-make", f64VecMake, any, any)
}

func init() {
	xaeDefB(xaeBBytesAsciiUpcase, "bytes-ascii-upcase", bytesAsciiUpcase, str)
}

func init() {
	xaeDefB(xaeBBytesAsciiDowncase, "bytes-ascii-downcase", bytesAsciiDowncase, str)
}

// Registers the word builtins in the global binding map built by xae-make-env-ex.
func xaeWordRegBuiltins(m XaeSymMap) XaeSymMap {
	return xaeRegBuiltins(
		m,
		[]any{
			alSym("bytes-u16-at"),
			alSym("bytes-u56-at"),
			alSym("bytes-u16be-at"),
			alSym("bytes-u32be-at"),
			alSym("fxmulhi"),
			alSym("strbuf-push-u16!"),
			alSym("strbuf-push-u32!"),
			alSym("strbuf-push-u56!"),
			alSym("strbuf-push-u64!"),
			alSym("bytes-f64-at"),
			alSym("bytes-f32-at"),
			alSym("bytes-f64be-at"),
			alSym("f64-vec-make"),
			alSym("bytes-ascii-upcase"),
			alSym("bytes-ascii-downcase"),
		},
	)
}

// Last pure dispatch stage: the word builtins, else the unknown-builtin error.
func xaeDispatchWord(bname any, argVals any, genv any) any {
	__xar_case_k := bname
	switch __xar_case_k {
	case alSym("bytes-u16-at"):
		return xaeBBytesU16At(argVals, genv)
	case alSym("bytes-u56-at"):
		return xaeBBytesU56At(argVals, genv)
	case alSym("bytes-u16be-at"):
		return xaeBBytesU16beAt(argVals, genv)
	case alSym("bytes-u32be-at"):
		return xaeBBytesU32beAt(argVals, genv)
	case alSym("fxmulhi"):
		return xaeBFxmulhi(argVals, genv)
	case alSym("strbuf-push-u16!"):
		return xaeBStrbufPushU16(argVals, genv)
	case alSym("strbuf-push-u32!"):
		return xaeBStrbufPushU32(argVals, genv)
	case alSym("strbuf-push-u56!"):
		return xaeBStrbufPushU56(argVals, genv)
	case alSym("strbuf-push-u64!"):
		return xaeBStrbufPushU64(argVals, genv)
	case alSym("bytes-f64-at"):
		return xaeBBytesF64At(argVals, genv)
	case alSym("bytes-f32-at"):
		return xaeBBytesF32At(argVals, genv)
	case alSym("bytes-f64be-at"):
		return xaeBBytesF64beAt(argVals, genv)
	case alSym("f64-vec-make"):
		return xaeBF64VecMake(argVals, genv)
	case alSym("bytes-ascii-upcase"):
		return xaeBBytesAsciiUpcase(argVals, genv)
	case alSym("bytes-ascii-downcase"):
		return xaeBBytesAsciiDowncase(argVals, genv)
	default:
		return xaeRaise(alCat("Unknown builtin: ", alStr(bname)))
	}
}

