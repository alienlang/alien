// [Alien pure view (go) | 22 fns, 1 structs | 6 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// The compiler entry points reachable through `--call` and their arities (every name `build/alien`, `alien-fuzz`,
// `alien-ir-verify`, `alien-self-test`, the Makefile and the tests pass); entries are invoked by direct calls in
// `xacm-invoke`, never as first-class closures.
// local
func xacmEntries() []any {
	return []any{
		alCons("xa-compile-air-obj-cli", 0),
		alCons("xa-acr-compile-a64-obj-cli", 0),
		alCons("xa-acr-compile-x64-obj-cli", 0),
		alCons("xa-obj-wasm-selftest-cli", 0),
		alCons("xa-qs-min-cells", 0),
		alCons("xa-compile-air-m4b-elf-packed", 1),
		alCons("xa-compile-air-m4b-elf-o2", 1),
		alCons("xa-compile-air-m4b-elf", 1),
		alCons("xa-compile-air-m4b-elf-contracts", 1),
		alCons("xa-compile-air-m4b-elf-contracts-o2", 1),
		alCons("xa-compile-air-m4b-elf-full-prof", 8),
		alCons("xa-compile-air-m4b-elf-dbg", 9),
		alCons("xa-compile-air-m4b-elf-eval", 1),
		alCons("xa-compile-air-a64-to-elf-packed", 1),
		alCons("xa-compile-air-a64-to-elf-o2", 1),
		alCons("xa-compile-air-a64-to-elf-full-prof", 8),
		alCons("xa-compile-air-a64-elf-dbg", 9),
		alCons("xa-acr-compile-elf-packed", 1),
		alCons("xa-acr-compile-elf-rt-qos-packed", 1),
		alCons("xa-acr-compile-elf-o2-packed", 1),
		alCons("xa-acr-compile-elf-o2-rt-qos-packed", 1),
		alCons("xa-acr-compile-elf-coop-packed", 1),
		alCons("xa-acr-compile-elf-coop-rt-qos-packed", 1),
		alCons("xa-acr-compile-elf-opts", 7),
		alCons("xa-acr-compile-a64-elf-packed", 1),
		alCons("xa-acr-compile-a64-elf-rt-qos-packed", 1),
		alCons("xa-acr-compile-a64-elf-o2-packed", 1),
		alCons("xa-acr-compile-a64-elf-o2-rt-qos-packed", 1),
		alCons("xa-acr-compile-a64-elf-coop-packed", 1),
		alCons("xa-acr-compile-a64-elf-coop-rt-qos-packed", 1),
		alCons("xa-acr-compile-a64-elf-opts", 7),
		alCons("xa-expand-program-source", 1),
		alCons("xa-expand-program-source-cacheable", 1),
		alCons("xa-expand-program", 1),
		alCons("xa-expand-module-private-macros-source", 1),
		alCons("xa-xao-macro-prelude-srcs", 1),
		alCons("xa-xao-expand-unit", 3),
		alCons("xa-xao-expand-unit-xme", 3),
		alCons("xa-xao-iface", 1),
		alCons("xa-xao-iface-with", 2),
		alCons("xa-xao-iface-with-xme", 2),
		alCons("xa-xao-iface-xme", 1),
		alCons("xa-compile-xao-air-x64", 3),
		alCons("xa-compile-xao-air-x64-xme", 3),
		alCons("xa-compile-rt-xao-air-x64", 0),
		alCons("xa-compile-stdlib-xao-air-x64", 0),
		alCons("xa-compile-xao7-air-x64", 3),
		alCons("xa-compile-xao7-air-x64-xme", 3),
		alCons("xa-compile-rt-xao7-air-x64", 0),
		alCons("xa-compile-stdlib-xao7-air-x64", 0),
		alCons("xa-compile-xao-a64", 3),
		alCons("xa-compile-xao-a64-xme", 3),
		alCons("xa-compile-rt-xao-a64", 0),
		alCons("xa-compile-stdlib-xao-a64", 0),
		alCons("xa-compile-xao7-a64", 3),
		alCons("xa-compile-xao7-a64-xme", 3),
		alCons("xa-compile-rt-xao7-a64", 0),
		alCons("xa-compile-stdlib-xao7-a64", 0),
		alCons("xa-emit-air-text", 4),
		alCons("xa-emit-air-l-text", 4),
		alCons("xa-unix-daemon-serve-air", 1),
		alCons("xa-dump-air-mir-to", 2),
		alCons("xa-dump-air-m4b-mir-to", 2),
		alCons("xa-dump-air-mir-o2-to", 2),
		alCons("xa-check-enc-sizes", 1),
		alCons("xa-assemble-raw-ir-elf", 1),
		alCons("xa-emit-raw-ir-gas-to", 2),
		alCons("xa-emit-gas", 3),
		alCons("xa-emit-elf-packed", 3),
		alCons("xa-gcd-run", 7),
		alCons("xa-be-x64-stub-hoist", 4),
		alCons("xa-peephole-o2", 1),
		alCons("xa-peep-op-modifies-reg-p", 2),
	}
}

// Find the entry named `name`, or nil when `--call` names a function outside the table.
// local
func xacmFind(es []any, name string) any {
	if (es == nil) {
		return nil
	} else if alEqual(alHead(alHead(es)), name) {
		return alHead(es)
	} else {
		return xacmFind(alTail(es), name)
	}
}

// Comma-separated list of every dispatchable entry name, for the unknown `--call` diagnostic.
// local
func xacmNames(es []any, acc string) string {
	if (es == nil) {
		return acc
	} else {
		return xacmNames(
			alTail(es),
			func() any { if alEqual(acc, "") { return alHead(alHead(es)) }; return alCat(acc, ", ", alHead(alHead(es))) }(),
		)
	}
}

// Trim leading and trailing spaces, tabs and carriage returns (the runtime manifest reader's whitespace set).
// local
func xacmTrim(s string) string {
	n := alLen(s)
	b := xacmTrimLeft(s, 0, n)
	e := xacmTrimRight(s, b, n)
	return alSub(s, b, e)
}

// First index at or after `i` that is not manifest whitespace.
// local
func xacmTrimLeft(s string, i int64, n int64) int64 {
	if ((i < n) && alTruthy(xacmWsP(alAt(s, i)))) {
		return xacmTrimLeft(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Exclusive end index after dropping trailing manifest whitespace down to `b`.
// local
func xacmTrimRight(s string, b int64, e int64) int64 {
	if ((e > b) && alTruthy(xacmWsP(alAt(s, alWrap((e - 1)))))) {
		return xacmTrimRight(s, b, alWrap((e - 1)))
	} else {
		return e
	}
}

// Space, tab or carriage return.
// local
func xacmWsP(c int64) bool {
	return ((c == 32) || (c == 9) || (c == 13))
}

// Split manifest text on newlines into trimmed, non-empty, non-`#` file paths (rt_cli_aln_manifest_val rules).
// local
func xacmManifestPaths(s string, pos int64, n int64, acc []string) []string {
	if (pos >= n) {
		return reverse(acc)
	} else {
		nl := stringFind(s, "\n", pos)
		eol := func() any { if (nl < 0) { return n }; return nl }()
		ln := xacmTrim(alSub(s, pos, eol))
		keep := ((alLen(ln) > 0) && (!(alAt(ln, 0) == 35)))
		return xacmManifestPaths(
			s,
			alWrap((eol + 1)),
			n,
			func() any { if alTruthy(keep) { return alCons(ln, acc) }; return acc }(),
		)
	}
}

// Parse every manifest file in order and concatenate their top-level forms into one list.
// local
// !caps: !fs-ro
func xacmManifestForms(paths []string, acc []any) []any {
	if (paths == nil) {
		return reverse(acc)
	} else {
		return xacmManifestForms(alTail(paths), xacmRevOnto(parseLisp(readFile(alHead(paths))), acc))
	}
}

// Prepend the elements of `xs` onto `acc` in reverse order.
// local
func xacmRevOnto(xs []any, acc []any) []any {
	if (xs == nil) {
		return acc
	} else {
		return xacmRevOnto(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Runtime flags that take no value and that the compiler entry points read from argv themselves (or ignore).
// local
func xacmBoolFlagP(a string) bool {
	return (alEqual(a, "--no-typecheck") ||
		alEqual(a, "--strict-types") ||
		alEqual(a, "--gc-stats") ||
		alEqual(a, "--profile") ||
		alEqual(a, "--profile-json"))
}

// Runtime flags whose value the dispatcher skips (heap sizing is fixed when the object is linked).
// local
func xacmSkipValFlagP(a string) bool {
	return (alEqual(a, "--gc-size") || alEqual(a, "--gc-thresh") || alEqual(a, "-s"))
}

// Parsed dispatcher state: the `--call` name, reversed call arguments, output paths, `--raw` mode and first error.
type XacmCli struct {
	Call any
	ArgsRev []any
	Out any
	OutElf any
	Raw int64
	Err any
}

func makeXacmCli(call any, argsRev []any, out any, outElf any, raw int64, err any) XacmCli {
	return XacmCli{Call: call, ArgsRev: argsRev, Out: out, OutElf: outElf, Raw: raw, Err: err}
}

// Record a parse error (scanning stops at the first one).
// local
func xacmFail(c XacmCli, msg string) XacmCli {
	return xacmCliWithErr(c, msg)
}

// Push one call argument.
// local
func xacmPush(c XacmCli, v any) XacmCli {
	return xacmCliWithArgsRev(c, alCons(v, xacmCliArgsRev(c)))
}

// True when `v` is nil or a nil-terminated chain of pairs.
// local
func xacmProperListP(v any) bool {
	if (v == nil) {
		return true
	} else if pairp(v) {
		return xacmProperListP(alTail(v))
	} else {
		return nil
	}
}

// Unwrap `--args` like rt_cli_args_list: no forms push nothing, exactly one proper list pushes each of its elements
// as a separate call argument, anything else fails closed before dispatch.
// local
func xacmPushArgs(c XacmCli, v string) XacmCli {
	forms := parseLisp(v)
	if (forms == nil) {
		return c
	} else if ((alTail(forms) == nil) && alTruthy(xacmProperListP(alHead(forms)))) {
		return xacmPushAll(c, alHead(forms))
	} else {
		return xacmFail(c, "invalid --args: expected exactly one proper list")
	}
}

// Push every element of a parsed `--args` list as a separate call argument.
// local
func xacmPushAll(c XacmCli, vs any) XacmCli {
	if pairp(vs) {
		return xacmPushAll(xacmPush(c, alHead(vs)), alTail(vs))
	} else {
		return c
	}
}

// Scan argv up to `--` the way the packed ELF runtime does, collecting the call, its arguments and the outputs.
// local
// !caps: !fs-ro
func xacmParse(av []string, c XacmCli) XacmCli {
	if ((av == nil) || alEqual(alHead(av), "--") || (!(xacmCliErr(c) == nil))) {
		return c
	} else if alTruthy(xacmBoolFlagP(alHead(av))) {
		return xacmParse(alTail(av), c)
	} else if alEqual(alHead(av), "--raw") {
		return xacmParse(alTail(av), xacmCliWithRaw(c, 1))
	} else if alEqual(alHead(av), "--format-program") {
		return xacmParse(alTail(av), xacmCliWithRaw(c, 2))
	} else if (alTail(av) == nil) {
		return xacmFail(c, alCat("missing value for ", alHead(av)))
	} else {
		return xacmParse(alTail(alTail(av)), xacmParseKv(alHead(av), alHead(alTail(av)), c))
	}
}

// Apply one value-taking flag.
// local
// !caps: !fs-ro
func xacmParseKv(a string, v string, c XacmCli) XacmCli {
	if alEqual(a, "--call") {
		return xacmCliWithCall(c, v)
	} else if alEqual(a, "--out") {
		return xacmCliWithOut(c, v)
	} else if alEqual(a, "--out-elf") {
		return xacmCliWithOutElf(c, v)
	} else if alEqual(a, "--aln-file-arg") {
		return xacmPush(c, parseLisp(readFile(v)))
	} else if alEqual(a, "--aln-manifest") {
		m := readFile(v)
		return xacmPush(c, xacmManifestForms(xacmManifestPaths(m, 0, alLen(m), nil), nil))
	} else if (alEqual(a, "--file-arg") || alEqual(a, "--file-arg2")) {
		return xacmPush(c, readFile(v))
	} else if alEqual(a, "--arg") {
		return xacmPush(c, v)
	} else if alEqual(a, "--int-arg") {
		return xacmPush(c, stringToNumber(v))
	} else if alEqual(a, "--args") {
		return xacmPushArgs(c, v)
	} else if alTruthy(xacmSkipValFlagP(a)) {
		return c
	} else {
		return xacmFail(c, alCat("unsupported flag for an object-built compiler: ", a))
	}
}

// Write the entry's result like rt_cli_emit_result: `--out-elf` (packed chunks or bytes, mode 0755), `--out` (0644),
// else stdout; `--raw` prints strings verbatim and `--format-program` pretty-prints a form list.
// local
// !caps: (!io !fs)
func xacmEmit(c XacmCli, res any) int64 {
	raw := xacmCliRaw(c)
	text := func() any {
		if (raw == 2) {
			return formatProgram(res)
		} else if ((raw == 1) && stringp(res)) {
			return res
		} else {
			return formatSexp(res)
		}
	}
	if (!(xacmCliOutElf(c) == nil)) {
		if stringp(res) {
			bytesWriteFile(res, xacmCliOutElf(c), 493)
		} else {
			xaWriteElfRaw(xacmCliOutElf(c), res)
		}
		return 0
	} else if (!(xacmCliOut(c) == nil)) {
		bytesWriteFile(text(), xacmCliOut(c), 420)
		return 0
	} else if ((raw == 2) || ((raw == 1) && stringp(res))) {
		writeStdout(text())
		return 0
	} else {
		print(text())
		return 0
	}
}

// Call the named entry with the already arity-checked argument list `xs` (direct calls keep the module free of
// escaping effectful closures, so no `!dyn` taint reaches the compiler's own funcalls).
// local
// !caps: (!io !fs !fs-ro !exec !net !try !jit)
func xacmInvoke(name string, xs []any) any {
	if alEqual(name, "xa-compile-air-obj-cli") {
		return xaCompileAirObjCli()
	} else if alEqual(name, "xa-acr-compile-a64-obj-cli") {
		return xaAcrCompileA64ObjCli()
	} else if alEqual(name, "xa-acr-compile-x64-obj-cli") {
		return xaAcrCompileX64ObjCli()
	} else if alEqual(name, "xa-obj-wasm-selftest-cli") {
		return xaObjWasmSelftestCli()
	} else if alEqual(name, "xa-qs-min-cells") {
		return xaQsMinCells()
	} else if alEqual(name, "xa-compile-air-m4b-elf-packed") {
		return xaCompileAirM4bElfPacked(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-m4b-elf-o2") {
		return xaCompileAirM4bElfO2(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-m4b-elf") {
		return xaCompileAirM4bElf(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-m4b-elf-contracts") {
		return xaCompileAirM4bElfContracts(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-m4b-elf-contracts-o2") {
		return xaCompileAirM4bElfContractsO2(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-m4b-elf-full-prof") {
		return xaCompileAirM4bElfFullProf(
			nth(0, xs),
			nth(1, xs),
			nth(2, xs),
			nth(3, xs),
			nth(4, xs),
			nth(5, xs),
			nth(6, xs),
			nth(7, xs),
		)
	} else if alEqual(name, "xa-compile-air-m4b-elf-dbg") {
		return xaCompileAirM4bElfDbg(
			nth(0, xs),
			nth(1, xs),
			nth(2, xs),
			nth(3, xs),
			nth(4, xs),
			nth(5, xs),
			nth(6, xs),
			nth(7, xs),
			nth(8, xs),
		)
	} else if alEqual(name, "xa-compile-air-m4b-elf-eval") {
		return xaCompileAirM4bElfEval(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-a64-to-elf-packed") {
		return xaCompileAirA64ToElfPacked(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-a64-to-elf-o2") {
		return xaCompileAirA64ToElfO2(nth(0, xs))
	} else if alEqual(name, "xa-compile-air-a64-to-elf-full-prof") {
		return xaCompileAirA64ToElfFullProf(
			nth(0, xs),
			nth(1, xs),
			nth(2, xs),
			nth(3, xs),
			nth(4, xs),
			nth(5, xs),
			nth(6, xs),
			nth(7, xs),
		)
	} else if alEqual(name, "xa-compile-air-a64-elf-dbg") {
		return xaCompileAirA64ElfDbg(
			nth(0, xs),
			nth(1, xs),
			nth(2, xs),
			nth(3, xs),
			nth(4, xs),
			nth(5, xs),
			nth(6, xs),
			nth(7, xs),
			nth(8, xs),
		)
	} else if alEqual(name, "xa-acr-compile-elf-packed") {
		return xaAcrCompileElfPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-elf-rt-qos-packed") {
		return xaAcrCompileElfRtQosPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-elf-o2-packed") {
		return xaAcrCompileElfO2Packed(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-elf-o2-rt-qos-packed") {
		return xaAcrCompileElfO2RtQosPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-elf-coop-packed") {
		return xaAcrCompileElfCoopPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-elf-coop-rt-qos-packed") {
		return xaAcrCompileElfCoopRtQosPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-elf-opts") {
		return xaAcrCompileElfOpts(
			nth(0, xs),
			nth(1, xs),
			nth(2, xs),
			nth(3, xs),
			nth(4, xs),
			nth(5, xs),
			nth(6, xs),
		)
	} else if alEqual(name, "xa-acr-compile-a64-elf-packed") {
		return xaAcrCompileA64ElfPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-a64-elf-rt-qos-packed") {
		return xaAcrCompileA64ElfRtQosPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-a64-elf-o2-packed") {
		return xaAcrCompileA64ElfO2Packed(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-a64-elf-o2-rt-qos-packed") {
		return xaAcrCompileA64ElfO2RtQosPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-a64-elf-coop-packed") {
		return xaAcrCompileA64ElfCoopPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-a64-elf-coop-rt-qos-packed") {
		return xaAcrCompileA64ElfCoopRtQosPacked(nth(0, xs))
	} else if alEqual(name, "xa-acr-compile-a64-elf-opts") {
		return xaAcrCompileA64ElfOpts(
			nth(0, xs),
			nth(1, xs),
			nth(2, xs),
			nth(3, xs),
			nth(4, xs),
			nth(5, xs),
			nth(6, xs),
		)
	} else if alEqual(name, "xa-expand-program-source") {
		return xaExpandProgramSource(nth(0, xs))
	} else if alEqual(name, "xa-expand-program-source-cacheable") {
		return xaExpandProgramSourceCacheable(nth(0, xs))
	} else if alEqual(name, "xa-expand-program") {
		return xaExpandProgram(nth(0, xs))
	} else if alEqual(name, "xa-expand-module-private-macros-source") {
		return xaExpandModulePrivateMacrosSource(nth(0, xs))
	} else if alEqual(name, "xa-xao-macro-prelude-srcs") {
		return xaXaoMacroPreludeSrcs(nth(0, xs))
	} else if alEqual(name, "xa-xao-expand-unit") {
		return xaXaoExpandUnit(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-xao-expand-unit-xme") {
		return xaXaoExpandUnitXme(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-xao-iface") {
		return xaXaoIface(nth(0, xs))
	} else if alEqual(name, "xa-xao-iface-with") {
		return xaXaoIfaceWith(nth(0, xs), nth(1, xs))
	} else if alEqual(name, "xa-xao-iface-with-xme") {
		return xaXaoIfaceWithXme(nth(0, xs), nth(1, xs))
	} else if alEqual(name, "xa-xao-iface-xme") {
		return xaXaoIfaceXme(nth(0, xs))
	} else if alEqual(name, "xa-compile-xao-air-x64") {
		return xaCompileXaoAirX64(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-xao-air-x64-xme") {
		return xaCompileXaoAirX64Xme(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-rt-xao-air-x64") {
		return xaCompileRtXaoAirX64()
	} else if alEqual(name, "xa-compile-stdlib-xao-air-x64") {
		return xaCompileStdlibXaoAirX64()
	} else if alEqual(name, "xa-compile-xao7-air-x64") {
		return xaCompileXao7AirX64(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-xao7-air-x64-xme") {
		return xaCompileXao7AirX64Xme(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-rt-xao7-air-x64") {
		return xaCompileRtXao7AirX64()
	} else if alEqual(name, "xa-compile-stdlib-xao7-air-x64") {
		return xaCompileStdlibXao7AirX64()
	} else if alEqual(name, "xa-compile-xao-a64") {
		return xaCompileXaoA64(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-xao-a64-xme") {
		return xaCompileXaoA64Xme(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-rt-xao-a64") {
		return xaCompileRtXaoA64()
	} else if alEqual(name, "xa-compile-stdlib-xao-a64") {
		return xaCompileStdlibXaoA64()
	} else if alEqual(name, "xa-compile-xao7-a64") {
		return xaCompileXao7A64(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-xao7-a64-xme") {
		return xaCompileXao7A64Xme(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-compile-rt-xao7-a64") {
		return xaCompileRtXao7A64()
	} else if alEqual(name, "xa-compile-stdlib-xao7-a64") {
		return xaCompileStdlibXao7A64()
	} else if alEqual(name, "xa-emit-air-text") {
		return xaEmitAirText(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
	} else if alEqual(name, "xa-emit-air-l-text") {
		return xaEmitAirLText(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
	} else if alEqual(name, "xa-unix-daemon-serve-air") {
		return xaUnixDaemonServeAir(nth(0, xs))
	} else if alEqual(name, "xa-dump-air-mir-to") {
		return xaDumpAirMirTo(nth(0, xs), nth(1, xs))
	} else if alEqual(name, "xa-dump-air-m4b-mir-to") {
		return xaDumpAirM4bMirTo(nth(0, xs), nth(1, xs))
	} else if alEqual(name, "xa-dump-air-mir-o2-to") {
		return xaDumpAirMirO2To(nth(0, xs), nth(1, xs))
	} else if alEqual(name, "xa-check-enc-sizes") {
		return xaCheckEncSizes(nth(0, xs))
	} else if alEqual(name, "xa-assemble-raw-ir-elf") {
		return xaAssembleRawIrElf(nth(0, xs))
	} else if alEqual(name, "xa-emit-raw-ir-gas-to") {
		return xaEmitRawIrGasTo(nth(0, xs), nth(1, xs))
	} else if alEqual(name, "xa-emit-gas") {
		return xaEmitGas(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-emit-elf-packed") {
		return xaEmitElfPacked(nth(0, xs), nth(1, xs), nth(2, xs))
	} else if alEqual(name, "xa-gcd-run") {
		return xaGcdRun(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs), nth(4, xs), nth(5, xs), nth(6, xs))
	} else if alEqual(name, "xa-be-x64-stub-hoist") {
		return xaBeX64StubHoist(nth(0, xs), nth(1, xs), nth(2, xs), nth(3, xs))
	} else if alEqual(name, "xa-peephole-o2") {
		return xaPeepholeO2(nth(0, xs))
	} else if alEqual(name, "xa-peep-op-modifies-reg-p") {
		return xaPeepOpModifiesRegP(nth(0, xs), nth(1, xs))
	} else {
		panic(alCat("alien-compiler: no dispatch for ", name))
	}
}

// C `main` of object-built compilers: dispatch `--call <fn>` with the packed ELF runtime's argument conventions.
// !caps: (!io !fs !fs-ro !exec !net !try !jit)
func xaCliMain() int64 {
	av := sysArgv()
	c := xacmParse(
		func() any { if pairp(av) { return alTail(av) }; return nil }(),
		makeXacmCli(nil, nil, nil, nil, 0, nil),
	)
	if (!(xacmCliErr(c) == nil)) {
		panic(alCat("alien-compiler: ", xacmCliErr(c)))
	} else if (xacmCliCall(c) == nil) {
		panic("alien-compiler: missing --call <fn> (object-built compiler; see tools/cli/xa_compiler_main.aln)")
	} else {
		e := xacmFind(xacmEntries(), xacmCliCall(c))
		if (e == nil) {
			panic(alCat("alien-compiler: --call ", xacmCliCall(c), " is not dispatchable from an object-built compiler", " (supported: ", xacmNames(xacmEntries(), ""), ")"))
		} else {
			xs := reverse(xacmCliArgsRev(c))
			if (!(alLen(xs) == alTail(e))) {
				panic(alCat("alien-compiler: --call ", alHead(e), " expects ", alStr(alTail(e)), " argument(s), got ", alStr(alLen(xs))))
			} else {
				return xacmEmit(c, xacmInvoke(alHead(e), xs))
			}
		}
	}
}

