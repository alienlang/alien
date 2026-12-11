// [Alien pure view (go) | 99 fns, 0 structs | 34 effectful]
// effects: sys-exec=9, spawn=1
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
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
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
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alValues(xs ...any) []any { return xs }

// Type-only Wave-T9B source whose Rust view is self-contained, so `rustc` type-checks the erased
// effect parameters and the `[T; N]` length-indexed arrays for real.
func xarStT9bRsSrc() any {
	return alCat("(struct (Router !e) (id i64))\n", "(struct (Route v w !e) (k v) (val w))\n", "(data (Res a !e) (Ok (v a)) (Err (m str)))\n", "(type RouterIo (Router !io))\n", "(type RouterPure (Router ()))\n", "(type RouteIo (Route str i64 !io))\n", "(type RouteFs (Route str i64 (!io !fs)))\n", "(type ResIo (Res i64 !io))\n", "(type Cells (f64-vec 4))\n", "(type Mask (u8-vec 8))\n", "(type Counts (i64-vec 5))\n", "(type Mixf (f32-vec 6))\n", "(type Idx (i32-vec 7))\n", "(type Tags (vec str 3))\n", "(type Grid (vec (vec i64 2) 3))\n", "(def t9b-rs-cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n", "(def t9b-rs-mask ((m (u8-vec 8))) -> (u8-vec 8) m)\n", "(def t9b-rs-counts ((c (i64-vec 5))) -> (i64-vec 5) c)\n", "(def t9b-rs-mix ((m (f32-vec 6))) -> (f32-vec 6) m)\n", "(def t9b-rs-idx ((i (i32-vec 7))) -> (i32-vec 7) i)\n", "(def t9b-rs-tags ((ts (vec str 3))) -> (vec str 3) ts)\n", "(def t9b-rs-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3) g)\n", "(def t9b-rs-router ((r (Router !io))) -> (Router !io) r)\n", "(def t9b-rs-route ((r (Route str i64 !io))) -> (Route str i64 !io) r)\n", "(def t9b-rs-res ((r (Res i64 !io))) -> (Res i64 !io) r)\n")
}

// Python tail invoking the rendered demo so the length-indexed view runs end to end under python3.
func xarStT9bPyTail() any {
	return "print(t9b_demo())\n"
}

// Node tail invoking the rendered demo so the JSDoc view runs end to end under node.
func xarStT9bJsTail() any {
	return "console.log(String(t9bDemo()));\n"
}

// Assert the Python view erases `!e`/`!io` from class and alias type parameters and spells every
// length-indexed vector as an imported `Annotated[list[T], N]`.
func xarStT9bPyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"from typing import Annotated",
			"class Route(Generic[V, W]):",
			"type RouterIo = Router",
			"type RouterPure = Router",
			"type RouteIo = Route[str, int]",
			"type RouteFs = Route[str, int]",
			"type ResIo = Res[int]",
			"type Cells = Annotated[list[float], 4]",
			"type Tags = Annotated[list[str], 3]",
			"type Mask = Annotated[list[int], 8]",
			"type Counts = Annotated[list[int], 5]",
			"type Mixf = Annotated[list[float], 6]",
			"type Idx = Annotated[list[int], 7]",
			"type Grid = Annotated[list[Annotated[list[int], 2]], 3]",
			"    cells: Annotated[list[float], 4]",
			"    tags: Annotated[list[str], 3]",
			"def t9b_router_id(r: Router) -> int:",
			"def t9b_route_key(r: Route[str, int]) -> str:",
			"def t9b_board_cells(b: Board) -> Annotated[list[float], 4]:",
			"def t9b_grid_rows(g: Annotated[list[Annotated[list[int], 2]], 3]) -> int:",
		),
		_no("Io]", "class Router(Generic"),
	)
}

// Assert the JSDoc view drops effect arguments from `@typedef` applications and spells a
// length-indexed `(vec T N)` as `Array<T>` (JSDoc types carry no comments) with typed arrays intact.
func xarStT9bJsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			"/** @typedef {Router} RouterIo */",
			"/** @typedef {Route<string, bigint>} RouteIo */",
			"/** @typedef {Res<bigint>} ResIo */",
			"/** @typedef {Float64Array} Cells */",
			"/** @typedef {Array<string>} Tags */",
			"/** @typedef {Uint8Array} Mask */",
			"/** @typedef {bigint[]} Counts */",
			"/** @typedef {Float32Array} Mixf */",
			"/** @typedef {Int32Array} Idx */",
			"/** @typedef {Array<Array<bigint>>} Grid */",
			"@param {Router} r",
			"@param {Route<string, bigint>} r",
		),
		_no("<Io>", "Io>"),
	)
}

// Assert the TypeScript view erases effect arguments and carries every vector length in a
// `/* len=N */` comment, parenthesizing a commented element before the array suffix.
func xarStT9bTsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export interface Route<V, W> {",
			"export type RouterIo = Router;",
			"export type RouterPure = Router;",
			"export type RouteIo = Route<string, bigint>;",
			"export type RouteFs = Route<string, bigint>;",
			"export type ResIo = Res<bigint>;",
			"export type Cells = Float64Array /* len=4 */;",
			"export type Tags = readonly string[] /* len=3 */;",
			"export type Mask = Uint8Array /* len=8 */;",
			"export type Counts = bigint[] /* len=5 */;",
			"export type Mixf = Float32Array /* len=6 */;",
			"export type Idx = Int32Array /* len=7 */;",
			"export type Grid = readonly (readonly bigint[] /* len=2 */)[] /* len=3 */;",
			"  readonly cells: Float64Array /* len=4 */;",
			"  readonly tags: readonly string[] /* len=3 */;",
			"export function t9bRouterId(r: Router): bigint {",
			"export function t9bTagCount(ts: readonly string[] /* len=3 */): bigint {",
		),
		_no("<Io>"),
	)
}

// Assert the Rust view erases effect parameters from struct and alias generics and lowers every
// length-indexed vector to a native fixed-size array `[T; N]`.
func xarStT9bRsOk(rs any, rsLive any) any {
	return alAnd(
		xarStMChk(
			rs,
			_has(
				"pub struct Route<V, W> {",
				"pub type RouterIo = Router;",
				"pub type RouteIo = Route<String, i64>;",
				"pub type ResIo = Res<i64>;",
				"pub type Cells = [f64; 4];",
				"pub type Tags = [String; 3];",
				"pub type Grid = [[i64; 2]; 3];",
				"    pub cells: [f64; 4],",
			),
			_no("<Io>"),
		),
		func() any {
			return xarHasAll(
				rsLive,
				"pub type RouterPure = Router;",
				"pub type RouteFs = Route<String, i64>;",
				"pub type Mask = [u8; 8];",
				"pub type Counts = [i64; 5];",
				"pub type Mixf = [f32; 6];",
				"pub type Idx = [i32; 7];",
				"pub fn t9b_rs_cells(c: [f64; 4]) -> [f64; 4] {",
				"pub fn t9b_rs_mask(m: [u8; 8]) -> [u8; 8] {",
				"pub fn t9b_rs_grid(g: [[i64; 2]; 3]) -> [[i64; 2]; 3] {",
				"pub fn t9b_rs_router(r: Router) -> Router {",
				"pub fn t9b_rs_route(r: Route<String, i64>) -> Route<String, i64> {",
				"pub fn t9b_rs_res(r: Res<i64>) -> Res<i64> {",
			)
		},
	)
}

// Assert the Go view erases effect arguments from instantiations and documents each slice length in
// a `/* len=N */` comment, keeping a nested length with its own `[]`.
func xarStT9bGoOk(goOut any) any {
	return xarStMChk(
		goOut,
		_has(
			"type Route[V any, W any] struct {",
			"type RouterIo = Router",
			"type RouterPure = Router",
			"type RouteIo = Route[string, int64]",
			"type RouteFs = Route[string, int64]",
			"type ResIo = Res[int64]",
			"type Cells = []float64 /* len=4 */",
			"type Tags = []string /* len=3 */",
			"type Mask = []uint8 /* len=8 */",
			"type Counts = []int64 /* len=5 */",
			"type Mixf = []float32 /* len=6 */",
			"type Idx = []int32 /* len=7 */",
			"type Grid = [] /* len=3 */ []int64 /* len=2 */",
			"\tCells []float64 /* len=4 */",
			"func t9bRouterId(r Router) int64 {",
			"func t9bCellsLen(cs []float64 /* len=4 */) int64 {",
		),
		_no("[Io]"),
	)
}

// Assert the Erlang view erases the effect argument of a record-backed type and emits real `-type`
// attributes for the length-indexed vectors, whose lists carry no length.
func xarStT9bErlOk(erlOut any) any {
	return xarStMChk(
		erlOut,
		_has(
			"-export_type([cells/0, tags/0, mask/0, counts/0, mixf/0, idx/0, grid/0]).",
			"-type cells() :: list(float()).",
			"-type tags() :: list(string()).",
			"-type mask() :: list(integer()).",
			"-type counts() :: list(integer()).",
			"-type mixf() :: list(float()).",
			"-type idx() :: list(integer()).",
			"-type grid() :: list(list(integer())).",
			"%% -type routerio() :: router().",
			"%% -type routerpure() :: router().",
			"%% -type routeio() :: route(string(), integer()).",
			"%% -type routefs() :: route(string(), integer()).",
			"%% -type resio() :: res(integer()).",
			"% -spec t9b_router_id(router()) -> integer().",
			"% -spec t9b_cells_len(list(float())) -> integer().",
		),
		_no("router(io())", "f64_vec(", "%% -type cells"),
	)
}

// Assert the C++20 view erases effect arguments from alias templates and documents each
// `std::vector` length in a non-nesting `/* len=N */` comment.
func xarStT9bCppOk(cppOut any) any {
	return xarStMChk(
		cppOut,
		_has(
			"using RouterIo = Router;",
			"using RouterPure = Router;",
			"using RouteIo = Route<std::string, int64_t>;",
			"using RouteFs = Route<std::string, int64_t>;",
			"using ResIo = Res<int64_t>;",
			"using Cells = std::vector<double> /* len=4 */;",
			"using Tags = std::vector<std::string> /* len=3 */;",
			"using Mask = std::vector<uint8_t> /* len=8 */;",
			"using Counts = std::vector<int64_t> /* len=5 */;",
			"using Mixf = std::vector<float> /* len=6 */;",
			"using Idx = std::vector<int32_t> /* len=7 */;",
			"using Grid = std::vector<std::vector<int64_t> /* len=2 */> /* len=3 */;",
			"  std::vector<double> /* len=4 */ cells;",
			"[[nodiscard]] int64_t t9b_router_id(Router r) {",
		),
		_no("Router<"),
	)
}

// Assert both compact rewriters round-trip every Wave-T9B form verbatim (effect parameters and
// vector lengths preserved) and still re-read as Alien.
func xarStT9bCmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		(!(alHead(xarParseLisp(cmpSrc)) == nil)),
		func() any {
			return alAnd(
				(!(alHead(xarParseLisp(cmpAst)) == nil)),
				func() any {
					return alAnd(
						xarHasAll(
							cmpSrc,
							"(struct (Router !e) (id i64))",
							"(struct (Route v w !e) (k v) (val w))",
							"(data (Res a !e) (Ok (v a)) (Err (m str)))",
							"(type RouterIo (Router !io))",
							"(type RouterPure (Router ()))",
							"(type RouteIo (Route str i64 !io))",
							"(type RouteFs (Route str i64 (!io !fs)))",
							"(type Cells (f64-vec 4))",
							"(type Grid (vec (vec i64 2) 3))",
							"(struct Board (cells (f64-vec 4)) (tags (vec str 3)))",
							"(def t9b-tag-count ((ts (vec str 3))) -> i64",
						),
						func() any {
							return xarHasAll(
								cmpAst,
								"(struct (router !e) (id i64))",
								"(struct (route v w !e) (k v) (val w))",
								"(type routerio (router !io))",
								"(type routerpure (router nil))",
								"(type routeio (route str i64 !io))",
								"(type routefs (route str i64 (!io !fs)))",
								"(type cells (f64-vec 4))",
								"(type grid (vec (vec i64 2) 3))",
								"(def t9b-tag-count ((ts (vec str 3))) -> i64",
							)
						},
					)
				},
			)
		},
	)
}

// Wave-T9B external-constructor fixture: `ExtRouter` and `ExtBox` are imported, so the renderer cannot resolve
// their headers and must still erase a declared `!e`, a concrete capability `!io`, `!pure`, and `()` across
// functions AND `struct`/`data`/`type` declarations (including single-field structs), while keeping `!Node`
// uniqueness arguments, real value type parameters, and Python's `Annotated` import for generic `(vec a 4)`.
func xarStT9bExtSrc() any {
	return alCat("(struct (ExtBox1 !e) (r (ExtRouter !e)))\n", "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))\n", "(type (ExtAlias !e) (ExtRouter !e))\n", "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))\n", "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))\n", "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))\n", "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))\n", "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)\n", "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)\n", "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)\n")
}

// Render the external-constructor fixture into one target view, so the erasure assertions cover all 8 targets
// with no external toolchain and therefore no optional-tool skips.
func xarStT9bExtView(src any, forms any, lang any) any {
	if alEqual(lang, "go") {
		o := xarStMRgo(src, forms, nil)
		return o
	} else if alEqual(lang, "compact") {
		o := xarStMRcmpSrc(src, forms, map[any]any{})
		return o
	} else {
		o := xarStMRs(src, forms, lang, nil)
		return o
	}
}

// Assert that an imported or external type constructor erases its effect argument on every target (across functions,
// single-field structs, data variants, and type aliases), and that generic `(vec a 4)` imports `Annotated` in Python.
func xarStT9bExtOk() any {
	src := xarStT9bExtSrc()
	pres := xarParseLisp(src)
	polySrc := "(def (t9b-poly-vec a) ((v (vec a 4))) -> i64 (len v))\n"
	polyPres := xarParseLisp(polySrc)
	if ((alHead(pres) == nil) || (alHead(polyPres) == nil)) {
		return nil
	} else {
		forms := alTail(pres)
		py := xarStT9bExtView(src, forms, "py")
		pyPoly := xarStT9bExtView(polySrc, alTail(polyPres), "py")
		js := xarStT9bExtView(src, forms, "js")
		ts := xarStT9bExtView(src, forms, "ts")
		rs := xarStT9bExtView(src, forms, "rust")
		goOut := xarStT9bExtView(src, forms, "go")
		erlOut := xarStT9bExtView(src, forms, "erl")
		cppOut := xarStT9bExtView(src, forms, "cpp")
		cmp := xarStT9bExtView(src, forms, "compact")
		return alAnd(
			xarStMHasNone(py, "Extrouter[E]", "Extrouter[Any]", "Extbox[A, E]"),
			func() any {
				return alAnd(
					xarStMHasNone(js, "Extrouter<E>", "Extrouter<unknown>", "Extbox<A, E>"),
					func() any {
						return alAnd(
							xarStMHasNone(ts, "Extrouter<E>", "Extrouter<unknown>", "<A, E>"),
							func() any {
								return alAnd(
									xarStMHasNone(rs, "Extrouter<E>", "Extrouter<Val>", "<A, E>"),
									func() any {
										return alAnd(
											xarStMHasNone(goOut, "Extrouter[E]", "Extrouter[any]", "[A any, E any]"),
											func() any {
												return alAnd(
													xarStMHasNone(erlOut, "extrouter(e())", "extrouter(any())"),
													func() any {
														return alAnd(
															xarStMHasNone(cppOut, "Extrouter<E>", "Extrouter<AlVal>", "typename A, typename E"),
															func() any {
																return alAnd(
																	xarHasAll(
																		pyPoly,
																		"from typing import Annotated",
																		"def t9b_poly_vec[A](v: Annotated[list[A], 4]) -> int:",
																	),
																	func() any {
																		return alAnd(
																			xarHasAll(
																				py,
																				"class ExtBox1:\n    r: Extrouter",
																				"type ExtAlias = Extrouter",
																				"def t9b_ext_var(r: Extrouter) -> int:",
																				"def t9b_ext_io(r: Extrouter) -> int:",
																				"def t9b_ext_pure(r: Extrouter) -> int:",
																				"def t9b_ext_empty(r: Extrouter) -> int:",
																				"def t9b_ext_ret(r: Extrouter) -> Extrouter:",
																				"def t9b_ext_val[A](r: Extbox[A]) -> Extbox[A]:",
																				"def t9b_ext_uniq(r: Extrouter[Node]) -> int:",
																			),
																			func() any {
																				return alAnd(
																					xarHasAll(
																						js,
																						"/** @typedef {{ tag: \"MkW\", r: Extrouter }} ExtWrap */",
																						"/** @typedef {Extrouter} ExtAlias */",
																						"/** @param {Extrouter} r @caps !e @returns {bigint} */",
																						"/** @param {Extrouter} r @caps !io @returns {bigint} */",
																						"/** @param {Extrouter} r @returns {bigint} */",
																						"/** @param {Extrouter} r @caps !e @returns {Extrouter} */",
																						"/** @template A @param {Extbox<A>} r @caps !e @returns {Extbox<A>} */",
																						"/** @param {Extrouter<Node>} r @caps !e @returns {bigint} */",
																					),
																					func() any {
																						return alAnd(
																							xarHasAll(
																								ts,
																								"export interface ExtBox1 {\n  readonly r: Extrouter;\n}",
																								"export type ExtWrap = { tag: \"MkW\"; r: Extrouter };",
																								"export type ExtAlias = Extrouter;",
																								"export function t9bExtVar(r: Extrouter): bigint {",
																								"export function t9bExtIo(r: Extrouter): bigint {",
																								"export function t9bExtPure(r: Extrouter): bigint {",
																								"export function t9bExtEmpty(r: Extrouter): bigint {",
																								"export function t9bExtRet(r: Extrouter): Extrouter {",
																								"export function t9bExtVal<A>(r: Extbox<A>): Extbox<A> {",
																								"export function t9bExtUniq(r: Extrouter<Node>): bigint {",
																							),
																							func() any {
																								return alAnd(
																									xarHasAll(
																										rs,
																										"pub struct ExtBox1 {\n    pub r: Extrouter,\n}",
																										"pub fn make_extbox1(r: Extrouter) -> ExtBox1 {",
																										"pub enum ExtWrap {\n    MkW(Extrouter),\n}",
																										"pub type ExtAlias = Extrouter;",
																										"pub fn t9b_ext_var(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_io(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_pure(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_empty(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_ret(r: Extrouter) -> Extrouter {",
																										"pub fn t9b_ext_val<A>(r: Extbox<A>) -> Extbox<A> {",
																										"pub fn t9b_ext_uniq(r: Extrouter<Node>) -> i64 {",
																									),
																									func() any {
																										return alAnd(
																											xarHasAll(
																												goOut,
																												"type ExtBox1 struct {\n\tR Extrouter\n}",
																												"func makeExtbox1(r Extrouter) ExtBox1 {",
																												"type ExtAlias = Extrouter",
																												"func t9bExtVar(r Extrouter) int64 {",
																												"func t9bExtIo(r Extrouter) int64 {",
																												"func t9bExtPure(r Extrouter) int64 {",
																												"func t9bExtEmpty(r Extrouter) int64 {",
																												"func t9bExtRet(r Extrouter) Extrouter {",
																												"func t9bExtVal[A any](r Extbox[A]) Extbox[A] {",
																												"func t9bExtUniq(r Extrouter[Node]) int64 {",
																											),
																											func() any {
																												return alAnd(
																													xarHasAll(
																														erlOut,
																														"make_extbox1(R) -> #extbox1{r = R}.",
																														"%% -type extwrap() :: {mkw, extrouter()}.",
																														"%% -type extalias() :: extrouter().",
																														"% -spec t9b_ext_var(extrouter()) -> integer().",
																														"% -spec t9b_ext_io(extrouter()) -> integer().",
																														"% -spec t9b_ext_pure(extrouter()) -> integer().",
																														"% -spec t9b_ext_empty(extrouter()) -> integer().",
																														"% -spec t9b_ext_ret(extrouter()) -> extrouter().",
																														"% -spec t9b_ext_val(extbox(A)) -> extbox(A).",
																														"% -spec t9b_ext_uniq(extrouter(node())) -> integer().",
																													),
																													func() any {
																														return alAnd(
																															xarHasAll(
																																cppOut,
																																"struct ExtBox1 {\n  Extrouter r;\n};",
																																"[[nodiscard]] inline ExtBox1 make_extbox1(Extrouter r) {",
																																"using ExtAlias = Extrouter;",
																																"[[nodiscard]] int64_t t9b_ext_var(Extrouter r) {",
																																"[[nodiscard]] int64_t t9b_ext_io(Extrouter r) {",
																																"[[nodiscard]] int64_t t9b_ext_pure(Extrouter r) {",
																																"[[nodiscard]] int64_t t9b_ext_empty(Extrouter r) {",
																																"[[nodiscard]] Extrouter t9b_ext_ret(Extrouter r) {",
																																"[[nodiscard]] Extbox<A> t9b_ext_val(Extbox<A> r) {",
																																"[[nodiscard]] int64_t t9b_ext_uniq([[maybe_unused]] Extrouter<Node> r) {",
																															),
																															func() any {
																																return xarHasAll(
																																	cmp,
																																	"(struct (ExtBox1 !e) (r (ExtRouter !e)))",
																																	"(data (ExtWrap !e) (MkW (r (ExtRouter !e))))",
																																	"(type (ExtAlias !e) (ExtRouter !e))",
																																	"(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))",
																																	"(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))",
																																	"(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))",
																																	"(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))",
																																	"(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)",
																																	"(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)",
																																	"(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)",
																																)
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
}

// Check Wave-T9B length-indexed vectors and declared or imported effect-parameterized types.
// Verify effect erasure in target type lists, preservation in compact and host execution where supported.
// !caps: (!io !fs !exec)
func xarStT9bTypesAllLangs(td any) any {
	src := xarStT9bSrc()
	rsSrc := xarStT9bRsSrc()
	pres := xarParseLisp(src)
	rsPres := xarParseLisp(rsSrc)
	if ((alHead(pres) == nil) || (alHead(rsPres) == nil)) {
		return xarStReport("t9b-types-all-langs", nil, "parse error in t9b-types-all-langs fixtures")
	} else {
		forms := alTail(pres)
		rsForms := alTail(rsPres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(
				js("js"),
				ts("ts"),
				rs("rust"),
				goOut(_go),
				erlOut("erl"),
				cmpSrc(_cmpSrc),
				cmpAst(_cmp),
			),
			func() any {
				rsLive := xarStMRs(rsSrc, rsForms, "rust", nil)
				cppOut := xarStMRs(src, forms, "cpp", nil)
				return xarWithPyJsCheck(
					td,
					"t9bty",
					py,
					js,
					pySynOk,
					pySynErr,
					jsSynOk,
					jsSynErr,
					xarStMWithVal(
						td,
						(tsOk(tsErr, "t9b_typing.ts", ts, "ts"))(
							goOk(goErr, "t9b_typing.go", goOut, "go"),
							rsOk(rsErr, "t9b_typing.rs", rsLive, "rust"),
							erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
							cppOk(cppErr, "t9b_cpp.cpp", cppOut, "cpp"),
						),
						func() any {
							nodeb := xarWhichCached("node", td)
							jsRun := xarExecExpectOk(
								"node",
								nodeb,
								[]any{nodeb, "-"},
								alCat(js, "\n", xarStT9bJsTail()),
								"15",
								"t9b-types node",
								alCat(td, "/x"),
							)
							pyRun := xarStRunPy(td, "t9b-types python", py, xarStT9bPyTail(), "15")
							pyChk := xarStT9bPyOk(py)
							jsChk := xarStT9bJsOk(js)
							tsChk := xarStT9bTsOk(ts)
							rsChk := xarStT9bRsOk(rs, rsLive)
							goChk := xarStT9bGoOk(goOut)
							erlChk := xarStT9bErlOk(erlOut)
							cppChk := xarStT9bCppOk(cppOut)
							cmpOk := xarStT9bCmpOk(cmpSrc, cmpAst)
							extOk := xarStT9bExtOk()
							ok := alAnd(
								pySynOk,
								func() any {
									return alAnd(
										jsSynOk,
										func() any {
											return alAnd(
												tsOk,
												func() any {
													return alAnd(
														goOk,
														func() any {
															return alAnd(
																rsOk,
																func() any {
																	return alAnd(
																		erlOk,
																		func() any {
																			return alAnd(
																				cppOk,
																				func() any {
																					return alAnd(
																						pyRun,
																						func() any {
																							return alAnd(
																								jsRun,
																								func() any {
																									return alAnd(
																										pyChk,
																										func() any {
																											return alAnd(
																												jsChk,
																												func() any {
																													return alAnd(
																														tsChk,
																														func() any {
																															return alAnd(
																																rsChk,
																																func() any {
																																	return alAnd(
																																		goChk,
																																		func() any {
																																			return alAnd(
																																				erlChk,
																																				func() any {
																																					return alAnd(cppChk, func() any { return alAnd(cmpOk, func() any { return extOk }) })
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
							return xarStReport(
								"t9b-types-all-langs",
								ok,
								func() any {
									if alTruthy(ok) {
										return "effect-parameterized struct/data/type (declared and imported) and length-indexed vectors across all 8 targets + py/js run=15 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok"
									} else {
										return alCat(xarStMOkstrs(
											"py-syn"(pySynOk, pySynErr),
											"js-syn"(jsSynOk, jsSynErr),
											"ts"(tsOk, tsErr),
											"go"(goOk, goErr),
											"rs"(rsOk, rsErr),
											"erl"(erlOk, erlErr),
											"cpp"(cppOk, cppErr),
										), " py-run=", xarStMTf(pyRun), " js-run=", xarStMTf(jsRun), xarStMFlags(
											"py"(pyChk),
											"js"(jsChk),
											"ts-c"(tsChk),
											"rs-c"(rsChk),
											"go-c"(goChk),
											"erl-c"(erlChk),
											"cpp-c"(cppChk),
											"ext"(extOk),
											"cmp"(cmpOk),
										))
									}
								}(),
							)
						}(),
					),
				)
			}(),
		)
	}
}

// Alien source exercising every Wave-T9C trait form: trait declarations with method headers, impls
// for several concrete types, and constrained generic headers (single, multiple and effect-variable).
func xarStT9cSrc() any {
	return alCat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", "(trait (Eq a)\n", "  (same ((x a) (y a)) -> bool))\n", "\n", "(trait (Show a)\n", "  (show ((x a)) -> str))\n", "\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n", "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", "(impl (Ord str)\n", "  (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1))\n", "  (def eqv ((x str) (y str)) -> bool (equal x y)))\n", "\n", "(impl (Eq i64)\n", "  (def same ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", "(impl (Show i64)\n", "  (def show ((x i64)) -> str (str x)))\n", "\n", "(def (max-of (a Ord)) ((x a) (y a)) -> a\n", "  (if (fx> (cmp x y) 0) x y))\n", "\n", "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64\n", "  (cmp x y))\n", "\n", "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e\n", "  (cmp x y))\n", "\n", "(def main () -> i64 (fx+ (max-of 3 9) (rank 1 2)))\n")
}

// Python tail running the monomorphic forwarders of both `Ord` impls end to end.
func xarStT9cPyTail() any {
	return "print(str(main()) + \":\" + str(cmp(\"a\", \"b\")))\n"
}

// Node tail running the monomorphic forwarders of both `Ord` impls end to end.
func xarStT9cJsTail() any {
	return "console.log(String(main()) + \":\" + String(cmp(\"a\", \"b\")));\n"
}

// Assert the Python view renders traits as `Protocol` classes, impls as static-method bundles and a
// constrained header as a PEP 695 bound, with a type dispatch across the two `Ord` impls.
func xarStT9cPyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"from typing import Protocol",
			"class Ord[A](Protocol):",
			"    def cmp(self, x: A, y: A) -> int: ...",
			"    def eqv(self, x: A, y: A) -> bool: ...",
			"class Show[A](Protocol):",
			"def ord_i64_cmp(x: int, y: int) -> int:",
			"class Ord_i64:",
			"    cmp = staticmethod(ord_i64_cmp)",
			"class Ord_str:",
			"    cmp = staticmethod(ord_str_cmp)",
			"def cmp(x, y):",
			"    if isinstance(x, int) and not isinstance(x, bool):",
			"        return ord_i64_cmp(x, y)",
			"    return ord_str_cmp(x, y)",
			"def max_of[A: Ord](x: A, y: A) -> A:",
			"# requires: A: Eq + Ord",
			"def rank[A](x: A, y: A) -> int:",
			"def tagged[A: Ord, B: Show](x: A, y: A, tag: B) -> int:",
		),
		_no("trait(", "impl("),
	)
}

// Assert the JavaScript view renders a trait as a JSDoc typedef, an impl as a frozen dictionary and
// a bare trait-method call as a `typeof` dispatch.
func xarStT9cJsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			" * @typedef {Object} Ord",
			" * @property {(x: A, y: A) => bigint} cmp",
			" * @property {(x: A) => string} show",
			"const Ord_i64 = Object.freeze({ cmp: ordI64Cmp, eqv: ordI64Eqv });",
			"const Ord_str = Object.freeze({ cmp: ordStrCmp, eqv: ordStrEqv });",
			"function cmp(x, y) {",
			"  if (typeof x === \"bigint\") {",
			"    return ordI64Cmp(x, y);",
			"@requires A: Ord",
			"const show = showI64Show;",
		),
		_no("trait("),
	)
}

// Assert the TypeScript view renders a trait as an exported interface, an impl as a typed dictionary
// and constrained headers as `extends` bounds (intersection for several constraints).
func xarStT9cTsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export interface Ord<A = unknown> {",
			"  cmp(x: A, y: A): bigint;",
			"  eqv(x: A, y: A): boolean;",
			"export interface Show<A = unknown> {",
			"  show(x: A): string;",
			"const Ord_i64: Ord<bigint> = { cmp: ordI64Cmp, eqv: ordI64Eqv };",
			"const Ord_str: Ord<string> = { cmp: ordStrCmp, eqv: ordStrEqv };",
			"export function maxOf<A extends Ord>(x: A, y: A): A {",
			"export function rank<A extends Eq & Ord>(x: A, y: A): bigint {",
			"export function tagged<A extends Ord, B extends Show>(x: A, y: A, tag: B): bigint {",
		),
		_no("impl("),
	)
}

// Assert the Rust view renders a real `trait`, real `impl` blocks and trait-bounded generics whose
// method calls resolve through the bound.
func xarStT9cRsOk(rs any) any {
	return xarStMChk(
		rs,
		_has(
			"pub trait Ord {",
			"    fn cmp(x: Self, y: Self) -> i64;",
			"    fn eqv(x: Self, y: Self) -> bool;",
			"pub trait Show {",
			"    fn show(x: Self) -> String;",
			"impl Ord for i64 {",
			"    fn cmp(x: i64, y: i64) -> i64 {",
			"impl Ord for String {",
			"impl Eq for i64 {",
			"pub fn max_of<A: Ord + Clone>(x: A, y: A) -> A {",
			"    if (A::cmp(x.clone(), y.clone()) > 0) {",
			"pub fn rank<A: Eq + Ord + Clone>(x: A, y: A) -> i64 {",
			"pub fn tagged<A: Ord + Clone, B: Show + Clone>(x: A, y: A, tag: B) -> i64 {",
		),
		_no("pub fn al_toplevel", "pub fn cmp(x: i64"),
	)
}

// Assert the Go view renders a trait as a constraint interface, an impl as a dictionary type with a
// conformance check, and constrained generics as bounded type parameters.
func xarStT9cGoOk(go_ any) any {
	return xarStMChk(
		go_,
		_has(
			"type Ord[A any] interface {",
			"\tcmp(x A, y A) int64",
			"\teqv(x A, y A) bool",
			"type Show[A any] interface {",
			"type OrdI64 struct{}",
			"func (OrdI64) cmp(x int64, y int64) int64 {",
			"\treturn ordI64Cmp(x, y)",
			"var _ Ord[int64] = OrdI64{}",
			"var _ Ord[string] = OrdStr{}",
			"// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)\nfunc maxOf[A any](x A, y A) A {",
			"func rank[A any](x A, y A) int64 {",
			"func tagged[A any, B any](x A, y A, tag B) int64 {",
			"func show(x any) string {",
		),
		_no("func init() {\n\ttrait"),
	)
}

// Assert the Erlang view documents the trait as callbacks, emits per-impl functions, dispatches a
// multi-impl method with guards and forwards a single-impl one directly.
func xarStT9cErlOk(erl any) any {
	return xarStMChk(
		erl,
		_has(
			"% -callback cmp(A, A) -> integer().",
			"% -callback show(A) -> string().",
			"ord_i64_cmp(X, Y) ->",
			"ord_str_cmp(X, Y) ->",
			"cmp(X, Y) when is_integer(X) ->",
			"    ord_i64_cmp(X, Y);",
			"    ord_str_cmp(X, Y).",
			"show(X) ->",
			"% requires: A: Ord",
			"% requires: A: Eq + Ord",
		),
		_no("al_toplevel"),
	)
}

// Assert the C++20 view renders a trait as a concept over the impls' overload set, hoists the impl
// prototypes above it and spells constrained generics as terse or `requires` template headers.
func xarStT9cCppOk(cpp any) any {
	return xarStMChk(
		cpp,
		_has(
			"#include <concepts>",
			"concept Ord = requires(A cmp_x, A cmp_y, A eqv_x, A eqv_y) {",
			"  { cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
			"  { eqv(eqv_x, eqv_y) } -> std::convertible_to<bool>;",
			"concept Show = requires(A show_x) {",
			"[[nodiscard]] int64_t cmp(int64_t x, int64_t y);",
			"[[nodiscard]] int64_t cmp(int64_t x, int64_t y) {",
			"template <Ord A>",
			"requires (Eq<A> && Ord<A>)",
			"[[nodiscard]] int64_t rank(A x, A y) {",
		),
		_no("xar_init_"),
	)
}

// Assert both compact paths round-trip the trait, impl and constrained generic headers unchanged,
// the source-backed path keeping the declaration casing and the AST path the parsed lowercase names.
func xarStT9cCmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		xarHasAll(
			cmpSrc,
			"(trait (Ord a)",
			"  (cmp ((x a) (y a)) -> i64)",
			"(impl (Ord i64)",
			"(impl (Ord str)",
			"(def (max-of (a Ord)) ((x a) (y a)) -> a",
			"(def (rank (a Eq Ord)) ((x a) (y a)) -> i64",
			"(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e",
		),
		func() any {
			return xarHasAll(
				cmpAst,
				"(trait (ord a) (cmp ((x a) (y a)) -> i64)",
				"(impl (ord i64)",
				"(def cmp ((x i64) (y i64)) -> i64",
				"(def (max-of (a ord)) ((x a) (y a)) -> a",
				"(def (rank (a eq ord)) ((x a) (y a)) -> i64",
				"(def (tagged (a ord) (b show) !e)",
			)
		},
	)
}

// Alien source for the Wave-T9C edge battery: a method-free trait, an empty impl, a trait method
// whose bare name an ordinary function already owns, an impl declared before its trait, and a
// single-impl method reached by a bare call.
func xarStT9cEdgeSrc() any {
	return alCat("(trait (Empty a))\n", "(impl (Empty i64))\n", "(impl (Late i64)\n", "  (def tick ((x i64)) -> i64 (fx+ x 1)))\n", "(trait (Late a)\n", "  (tick ((x a)) -> i64))\n", "(def cmp ((a i64) (b i64)) -> i64 (fx- a b))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(trait (Show a)\n", "  (show ((x a)) -> str))\n", "(impl (Show i64)\n", "  (def show ((x i64)) -> str (str x)))\n", "(def main () -> i64 (fx+ (cmp 5 2) (tick 1)))\n")
}

// Assert the edge battery renders a method-free trait as a satisfiable concept, keeps an ordinary
// function that owns a trait method's name as the only holder of that name, and still reaches a
// single-impl method from a bare call.
func xarStT9cEdgeOk(py any, rs any, goOut any, cpp any) any {
	return alAnd(
		xarHasAll(
			cpp,
			"concept Empty = true;",
			"[[nodiscard]] int64_t ord_cmp(int64_t x, int64_t y);",
			"{ ord_cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
			"[[nodiscard]] int64_t cmp(int64_t a, int64_t b) {",
			"[[nodiscard]] int64_t tick(int64_t x) {",
		),
		func() any {
			return alAnd(
				xarStMChk(
					rs,
					_has(
						"pub trait Empty {",
						"pub fn cmp(a: i64, b: i64) -> i64 {",
						"impl Ord for i64 {",
						"pub fn tick<A: Late>(x: A) -> i64 {",
						"    A::tick(x)",
					),
					_no("pub fn cmp(x: i64, y: i64)"),
				),
				func() any {
					return alAnd(
						xarStMChk(
							py,
							_has(
								"class Empty[A](Protocol):",
								"    pass",
								"class Empty_i64:",
								"def cmp(a: int, b: int) -> int:",
								"tick = late_i64_tick",
							),
							_no("cmp = ord_i64_cmp"),
						),
						func() any {
							return xarStMChk(
								goOut,
								_has(
									"type Empty[A any] interface {",
									"var _ Empty[int64] = EmptyI64{}",
									"func tick(x any) int64 {",
								),
								_no("func cmp(x int64, y int64) int64 {"),
							)
						},
					)
				},
			)
		},
	)
}

// Render and live-validate the Wave-T9C edge battery, the shapes a trait with no methods, a name
// already owned by an ordinary function, and an impl preceding its trait would otherwise break.
// !caps: (!io !fs !exec)
func xarStT9cEdgeCheck(td any) any {
	src := xarStT9cEdgeSrc()
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return []any{nil, "parse error in t9c edge battery"}
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(rs("rust"), goOut(_go), cpp("cpp")),
			xarStMWithVal(
				td,
				(rsOk(rsErr, "t9c_edge.rs", rs, "rust"))(
					goOk(goErr, "t9c_edge.go", goOut, "go"),
					cppOk(cppErr, "t9c_edge_cpp.cpp", cpp, "cpp"),
				),
				func() any {
					txtOk := xarStT9cEdgeOk(py, rs, goOut, cpp)
					ok := alAnd(
						rsOk,
						func() any {
							return alAnd(goOk, func() any { return alAnd(cppOk, func() any { return txtOk }) })
						},
					)
					return []any{
						ok,
						alCat(xarStMOkstrs("edge-rs"(rsOk, rsErr), "edge-go"(goOk, goErr), "edge-cpp"(cppOk, cppErr)), " edge-txt=", xarStMTf(txtOk)),
					}
				}(),
			),
		)
	}
}

// Wave-T9C trait parity: lightweight traits, impls for several concrete types and constrained
// generic headers rendered idiomatically across all 8 targets, with live python3 and node runs
// (`8:1`), Node TS stripping, `rustc`, `gofmt`, `erlc` and `g++ -std=c++20` checks.
// !caps: (!io !fs !exec)
func xarStT9cTraitsAllLangs(td any) any {
	src := xarStT9cSrc()
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("t9c-traits-all-langs", nil, "parse error in t9c-traits-all-langs fixture")
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(
				js("js"),
				ts("ts"),
				rs("rust"),
				goOut(_go),
				erlOut("erl"),
				cmpSrc(_cmpSrc),
				cmpAst(_cmp),
				cppOut("cpp"),
			),
			xarWithPyJsCheck(
				td,
				"t9ctr",
				py,
				js,
				pySynOk,
				pySynErr,
				jsSynOk,
				jsSynErr,
				xarStMWithVal(
					td,
					(tsOk(tsErr, "t9c_traits.ts", ts, "ts"))(
						goOk(goErr, "t9c_traits.go", goOut, "go"),
						rsOk(rsErr, "t9c_traits.rs", rs, "rust"),
						erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
						cppOk(cppErr, "t9c_cpp.cpp", cppOut, "cpp"),
					),
					func() any {
						nodeb := xarWhichCached("node", td)
						jsRun := xarExecExpectOk(
							"node",
							nodeb,
							[]any{nodeb, "-"},
							alCat(js, "\n", xarStT9cJsTail()),
							"8:1",
							"t9c-traits node",
							alCat(td, "/x"),
						)
						pyRun := xarStRunPy(td, "t9c-traits python", py, xarStT9cPyTail(), "8:1")
						pyChk := xarStT9cPyOk(py)
						jsChk := xarStT9cJsOk(js)
						tsChk := xarStT9cTsOk(ts)
						rsChk := xarStT9cRsOk(rs)
						goChk := xarStT9cGoOk(goOut)
						erlChk := xarStT9cErlOk(erlOut)
						cppChk := xarStT9cCppOk(cppOut)
						cmpOk := xarStT9cCmpOk(cmpSrc, cmpAst)
						edge := xarStT9cEdgeCheck(td)
						edgeOk := alAt(edge, 0)
						ok := alAnd(
							pySynOk,
							func() any {
								return alAnd(
									jsSynOk,
									func() any {
										return alAnd(
											tsOk,
											func() any {
												return alAnd(
													goOk,
													func() any {
														return alAnd(
															rsOk,
															func() any {
																return alAnd(
																	erlOk,
																	func() any {
																		return alAnd(
																			cppOk,
																			func() any {
																				return alAnd(
																					pyRun,
																					func() any {
																						return alAnd(
																							jsRun,
																							func() any {
																								return alAnd(
																									pyChk,
																									func() any {
																										return alAnd(
																											jsChk,
																											func() any {
																												return alAnd(
																													tsChk,
																													func() any {
																														return alAnd(
																															rsChk,
																															func() any {
																																return alAnd(
																																	goChk,
																																	func() any {
																																		return alAnd(
																																			erlChk,
																																			func() any {
																																				return alAnd(cppChk, func() any { return alAnd(cmpOk, func() any { return edgeOk }) })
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
						return xarStReport(
							"t9c-traits-all-langs",
							ok,
							func() any {
								if alTruthy(ok) {
									return "lightweight traits, impls and constrained generics across all 8 targets + py/js run=8:1 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact + edge battery ok"
								} else {
									return alCat(xarStMOkstrs(
										"py-syn"(pySynOk, pySynErr),
										"js-syn"(jsSynOk, jsSynErr),
										"ts"(tsOk, tsErr),
										"go"(goOk, goErr),
										"rs"(rsOk, rsErr),
										"erl"(erlOk, erlErr),
										"cpp"(cppOk, cppErr),
									), xarStMFlags(
										"py-run"(pyRun),
										"js-run"(jsRun),
										"py"(pyChk),
										"js"(jsChk),
										"ts-c"(tsChk),
										"rs-c"(rsChk),
										"go-c"(goChk),
										"erl-c"(erlChk),
										"cpp-c"(cppChk),
										"cmp"(cmpOk),
									), " ", alAt(edge, 1))
								}
							}(),
						)
					}(),
				),
			),
		)
	}
}

// Alien fixture for W10-Render gap (a): multi-type-param same-trait calls, non-zero dispatch index,
// local let aliasing and shadowing, local method shadowing, concrete args, and 3-param + `!e`.
func xarStW10ASrc() any {
	return alCat("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(trait (Tag a) (tag-it ((k i64) (v a)) -> i64))\n", "(trait (Size a) (size ((x a)) -> i64))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if (equal x y) 0 1)))\n", "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n", "(impl (Tag i64) (def tag-it ((k i64) (v i64)) -> i64 (fx+ k v)))\n", "(impl (Tag bool) (def tag-it ((k i64) (v bool)) -> i64 (if (equal v t) k 0)))\n", "(impl (Size i64) (def size ((x i64)) -> i64 x))\n", "(data OptI64 (OptNone) (OptSome (v i64)))\n", "(def (both (a Ord) (b Ord)) ((x a) (y b)) -> i64\n", "  (let ((z y))\n", "    (fx+ (cmp x x) (fx+ (cmp y y) (fx+ (cmp z y) (cmp 5 2))))))\n", "(def (both-tag (a Tag) (b Tag)) ((x a) (y b)) -> i64\n", "  (fx+ (tag-it 1 x) (tag-it 2 y)))\n", "(def (shadow-var (a Ord) (b Ord)) ((x a) (y b)) -> i64\n", "  (let ((x y)) (cmp x x)))\n", "(def (shadow-method (a Ord)) ((x a)) -> i64\n", "  (let ((cmp (lambda ((u i64)) -> i64 (fx+ u 1)))) (cmp 5)))\n", "(def (concrete-let (a Ord)) ((x a)) -> i64\n", "  (let ((k 5) (s \"a\")) (fx+ (cmp x x) (fx+ (cmp k 2) (fx+ (cmp (fx+ 1 2) 3) (cmp s \"b\"))))))\n", "(def (shadow-bind-match (a Size)) ((x a) (o OptI64)) -> i64\n", "  (fx+ (size x) (fx+ (bind (x y) (values 5 6) (fx+ (size x) y)) (match o ((OptSome x) (size x)) (OptNone 0)))))\n", "(def (three-eff (a Ord) (b Ord) (c Ord) !e) ((x a) (y b) (z c)) -> i64 !e\n", "  (fx+ (cmp x x) (fx+ (cmp y y) (cmp z z))))\n", "(def main () -> i64\n", "  (fx+ (both 10 t) (fx+ (both-tag 5 t) (fx+ (shadow-var 1 t) (fx+ (shadow-method 2) (fx+ (concrete-let 3) (fx+ (shadow-bind-match 4 (OptSome 7)) (three-eff 1 t 2))))))))\n")
}

// Alien fixture for W10-Render gap (b1): impl for an undeclared trait must never invent `impl Ghost`.
func xarStW10B1Src() any {
	return alCat("(impl (Ghost i64) (def boo ((x i64)) -> i64 (fx+ x 1)))\n", "(def main () -> i64 (boo 5))\n")
}

// Alien fixture for W10-Render gap (b2): function-typed trait params (including Self-referencing fn
// types and repeated calls through a constrained generic) across Rust, C++20, Go, TS, Py, and Erl.
func xarStW10B2Src() any {
	return alCat("(trait (Fold a)\n", "  (fold1 ((x a) (f (fn (a i64) i64))) -> i64)\n", "  (fold2 ((x a) (g (fn (i64) i64))) -> i64))\n", "(impl (Fold i64)\n", "  (def fold1 ((x i64) (f (fn (i64 i64) i64))) -> i64 (f x 1))\n", "  (def fold2 ((x i64) (g (fn (i64) i64))) -> i64 (g x)))\n", "(def (run-fold (a Fold)) ((x a) (f (fn (a i64) i64)) (g (fn (i64) i64))) -> i64\n", "  (fx+ (fold1 x f) (fx+ (fold1 x f) (fold2 x g))))\n", "(def main () -> i64\n", "  (run-fold 5 (lambda ((a i64) (b i64)) -> i64 (fx+ a b)) (lambda ((n i64)) -> i64 (fx* n 2))))\n")
}

// Alien fixture for W10-Render gap (c1): multi-method trait with different impl parameter names,
// polymorphic `-> a` return, and zero-arg method across C++20, Go, TS, Py, and Erl.
func xarStW10C1Src() any {
	return alCat("(trait (Pick a)\n", "  (choose ((a1 a) (a2 a)) -> a)\n", "  (tag ((k i64) (v a)) -> i64)\n", "  (zero () -> i64))\n", "(impl (Pick i64)\n", "  (def choose ((x i64) (y i64)) -> i64 (if (fx> x y) x y))\n", "  (def tag ((k i64) (n i64)) -> i64 (fx+ k n))\n", "  (def zero () -> i64 0))\n", "(impl (Pick str)\n", "  (def choose ((s1 str) (s2 str)) -> str s1)\n", "  (def tag ((k i64) (s str)) -> i64 (fx+ k (len s)))\n", "  (def zero () -> i64 1))\n", "(def main () -> i64 (fx+ (choose 3 7) (fx+ (tag 1 \"hi\") (zero))))\n")
}

// Alien fixture for W10-Render gap (c2): length-indexed vectors `(vec i64 4)`, `(f64-vec 4)`,
// `(f64-vec 8)`, and `i64` (with `(vec i64 4)` declared before `(f64-vec 4)`) plus constrained
// generic with `!e` and sized-vector parameters.
func xarStW10C2Src() any {
	return alCat("(trait (Score a)\n", "  (score ((x a)) -> i64)\n", "  (pair-up ((x a) (v (f64-vec 4))) -> (vec a 2)))\n", "(impl (Score (vec i64 4))\n", "  (def score ((x (vec i64 4))) -> i64 (fx+ (at x 0) 100))\n", "  (def pair-up ((x (vec i64 4)) (v (f64-vec 4))) -> (vec (vec i64 4) 2) (vec x x)))\n", "(impl (Score (f64-vec 4))\n", "  (def score ((x (f64-vec 4))) -> i64 (int (f64-vec-ref x 0)))\n", "  (def pair-up ((x (f64-vec 4)) (v (f64-vec 4))) -> (vec (f64-vec 4) 2) (vec x v)))\n", "(impl (Score (f64-vec 8))\n", "  (def score ((x (f64-vec 8))) -> i64 (fx+ (int (f64-vec-ref x 0)) 10))\n", "  (def pair-up ((x (f64-vec 8)) (v (f64-vec 4))) -> (vec (f64-vec 8) 2) (vec x x)))\n", "(impl (Score i64)\n", "  (def score ((x i64)) -> i64 (fx+ x 1000))\n", "  (def pair-up ((x i64) (v (f64-vec 4))) -> (vec i64 2) (vec x x)))\n", "(def (combo (a Score) !e) ((x a) (ws (f64-vec 4)) (xs (vec a 3))) -> i64 !e\n", "  (fx+ (score x) (int (f64-vec-ref ws 0))))\n", "(def main () -> i64\n", "  (let ((v4 (f64-vec-from-list (list 1.0 2.0 3.0 4.0)))\n", "        (v8 (f64-vec-from-list (list 2.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0)))\n", "        ((vi (vec i64 4)) (vec 3 4 5 6)))\n", "    (fx+ (score v4) (fx+ (score v8) (fx+ (score vi) (score 4))))))\n")
}

// Alien fixture for W10-Render gap (c3): inline module containing a trait, impl, and constrained def.
func xarStW10C3Src() any {
	return alCat("(module m\n", "  (export Ord cmp use-cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "  (def (use-cmp (a Ord)) ((x a) (y a)) -> i64 (cmp x y)))\n", "(def main () -> i64 (m/use-cmp 5 3))\n")
}

// Validate W10-Render gap (a) and (b1)/(b2) in Rust plus cross-backend checks on (b1)/(b2).
// !caps: (!io !fs !exec)
func xarStW10AbCheck(td any) any {
	sa := xarStW10ASrc()
	sb1 := xarStW10B1Src()
	sb2 := xarStW10B2Src()
	pa := xarParseLisp(sa)
	pb1 := xarParseLisp(sb1)
	pb2 := xarParseLisp(sb2)
	if ((alHead(pa) == nil) || (alHead(pb1) == nil) || (alHead(pb2) == nil)) {
		return []any{nil, "parse error in w10 ab fixtures"}
	} else {
		rsa := xarStMRs(sa, alTail(pa), "rust", nil)
		return xarStMRenderSrc(
			sb1,
			alTail(pb1),
			rsb1("rust")(gob1(_go), tsb1("ts"), pyb1("py")),
			xarStMRenderSrc(
				sb2,
				alTail(pb2),
				rsb2("rust")(cppb2("cpp")),
				xarStMWithVal(
					td,
					(oka(ea, "w10_a.rs", rsa, "rust"))(
						okb1(eb1, "w10_b1.rs", rsb1, "rust"),
						okb2(eb2, "w10_b2.rs", rsb2, "rust"),
						okcb2(ecb2, "w10_b2_cpp.cpp", cppb2, "cpp"),
						okgb1(egb1, "w10_b1.go", gob1, "go"),
						oktb1(etb1, "w10_b1.ts", tsb1, "ts"),
					),
					func() any {
						aTxt := xarHasAll(
							rsa,
							"A::cmp(x.clone(), x.clone())",
							"B::cmp(y.clone(), y.clone())",
							"B::cmp(z.clone(), y.clone())",
							"cmp(5, 2)",
							"A::tag_it(1, x.clone())",
							"B::tag_it(2, y.clone())",
							"B::cmp(x_2.clone(), x_2.clone())",
							"cmp(5)",
							"cmp(k, 2)",
							"cmp(al_wrap((1 + 2)), 3)",
							"cmp(s.to_string(), \"b\".to_string())",
							"A::size(x.clone())",
							"size(x_2)",
							"C::cmp(z.clone(), z.clone())",
						)
						b1Txt := alAnd(
							xarStMChk(rsb1, _has("pub fn ghost_i64_boo"), _no("impl Ghost", "as Ghost")),
							func() any {
								return ((!(alTruthy(xarStrContainsP(gob1, "var _ Ghost")))) &&
									(!(alTruthy(xarStrContainsP(tsb1, ": Ghost<")))) &&
									(!(alTruthy(xarStrContainsP(pyb1, "from typing import Protocol")))))
							},
						)
						b2Txt := alAnd(
							xarStMChk(
								rsb2,
								_has(
									"fn fold1(x: Self, f: impl Fn(Self, i64) -> i64) -> i64 where Self: Sized;",
									"fn fold2(x: Self, g: impl Fn(i64) -> i64) -> i64;",
									"A::fold1(x.clone(), &f)",
									"A::fold2(x.clone(), &g)",
								),
								_no("f.clone()"),
							),
							func() any {
								return xarStrContainsP(cppb2, "std::type_identity_t<std::function<int64_t(A, int64_t)>>")
							},
						)
						ok := alAnd(
							oka,
							func() any {
								return alAnd(
									okb1,
									func() any {
										return alAnd(
											okb2,
											func() any {
												return alAnd(
													okcb2,
													func() any {
														return alAnd(
															okgb1,
															func() any {
																return alAnd(
																	oktb1,
																	func() any {
																		return alAnd(aTxt, func() any { return alAnd(b1Txt, func() any { return b2Txt }) })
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
							},
						)
						return []any{
							ok,
							alCat(xarStMOkstrs(
								"a-rs"(oka, ea),
								"b1-rs"(okb1, eb1),
								"b2-rs"(okb2, eb2),
								"b2-cpp"(okcb2, ecb2),
								"b1-go"(okgb1, egb1),
								"b1-ts"(oktb1, etb1),
							), xarStMFlags("a-txt"(aTxt), "b1-txt"(b1Txt), "b2-txt"(b2Txt))),
						}
					}(),
				),
			),
		)
	}
}

// Validate W10-Render gap (c) across C++20, Go, TS, Py, JS, and Erlang including live 1120 runs.
// !caps: (!io !fs !exec)
func xarStW10CCheck(td any) any {
	sc1 := xarStW10C1Src()
	sc2 := xarStW10C2Src()
	sc3 := xarStW10C3Src()
	pc1 := xarParseLisp(sc1)
	pc2 := xarParseLisp(sc2)
	pc3 := xarParseLisp(sc3)
	if ((alHead(pc1) == nil) || (alHead(pc2) == nil) || (alHead(pc3) == nil)) {
		return []any{nil, "parse error in w10 c fixtures"}
	} else {
		return xarStMRenderSrc(
			sc1,
			alTail(pc1),
			c1Cpp("cpp")(c1Go(_go)),
			xarStMRenderSrc(
				sc2,
				alTail(pc2),
				c2Cpp("cpp")(c2Go(_go), c2Ts("ts"), c2Py("py"), c2Js("js"), c2Erl("erl")),
				xarStMRenderSrc(
					sc3,
					alTail(pc3),
					c3Erl("erl")(c3Go(_go)),
					func() any {
						fg1 := xarPathJoin(td, "w10_c1.go")
						fg2 := xarPathJoin(td, "w10_c2.go")
						fg3 := xarPathJoin(td, "w10_c3.go")
						ft2 := xarPathJoin(td, "w10_c2.ts")
						fe2 := xarPathJoin(td, "alien_mod.erl")
						writeFile(fg1, c1Go)
						writeFile(fg2, c2Go)
						writeFile(fg3, c3Go)
						writeFile(ft2, c2Ts)
						writeFile(fe2, c2Erl)
						okc1, ec1 := xarStCppCheckOne(td, "w10_c1_cpp", c1Cpp)
						okc2, ec2 := xarStCppCheckOne(td, "w10_c2_cpp", c2Cpp)
						okg1, eg1 := xarValidateGo(fg1)
						okg2, eg2 := xarValidateGo(fg2)
						okg3, eg3 := xarValidateGo(fg3)
						okt2, et2 := xarValidateTs(ft2)
						oke2, ee2 := xarValidateErl(fe2, td)
						xarSafeUnlink(fe2)
						xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
						writeFile(fe2, c3Erl)
						oke3, ee3 := xarValidateErl(fe2, td)
						xarSafeUnlink(fg1)
						xarSafeUnlink(fg2)
						xarSafeUnlink(fg3)
						xarSafeUnlink(ft2)
						xarSafeUnlink(fe2)
						xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
						nodeb := xarWhichCached("node", td)
						jsRun := xarExecExpectOk(
							"node",
							nodeb,
							[]any{nodeb, "-"},
							alCat(c2Js, "\nconsole.log(String(main()));\n"),
							"1120",
							"w10-c2 node",
							alCat(td, "/x"),
						)
						pyRun := xarStRunPy(td, "w10-c2 python", c2Py, "print(main())\n", "1120")
						c1Txt := alAnd(
							xarStMChk(
								c1Go,
								_has(
									"func choose(x any, y any) any {",
									"return pickStrChoose(x.(string), y.(string))",
									"return pickStrTag(k.(int64), n.(string))",
								),
								_no("s1.(string)"),
							),
							func() any {
								return xarStrContainsP(c1Cpp, "pick_str_zero()")
							},
						)
						c2Txt := alAnd(
							xarHasAll(
								c2Ts,
								"x instanceof Float64Array && x.length === 4",
								"x instanceof Float64Array && x.length === 8",
								"Array.isArray(x) && x.length === 4",
							),
							func() any {
								return alAnd(
									xarHasAll(
										c2Go,
										"len(x.([]float64 /* len=4 */)) == 4",
										"len(x.([]float64 /* len=8 */)) == 8",
										"func pairUp(x any, v any) any {",
									),
									func() any {
										return alAnd(
											xarHasAll(
												c2Erl,
												"element(1, X) =:= al_vec",
												"length(element(2, X)) =:= 4",
												"length(element(2, X)) =:= 8",
												"is_float(hd(element(2, X)))",
											),
											func() any {
												return xarStrContainsP(c2Cpp, "score_f64_vec_8_score")
											},
										)
									},
								)
							},
						)
						c3Txt := alAnd(
							xarStrContainsP(c3Erl, "m__cmp(X, Y)."),
							func() any {
								return xarStrContainsP(c3Go, "return m__ordI64Cmp(x, y)")
							},
						)
						ok := alAnd(
							okc1,
							func() any {
								return alAnd(
									okc2,
									func() any {
										return alAnd(
											okg1,
											func() any {
												return alAnd(
													okg2,
													func() any {
														return alAnd(
															okg3,
															func() any {
																return alAnd(
																	okt2,
																	func() any {
																		return alAnd(
																			oke2,
																			func() any {
																				return alAnd(
																					oke3,
																					func() any {
																						return alAnd(
																							pyRun,
																							func() any {
																								return alAnd(
																									jsRun,
																									func() any {
																										return alAnd(c1Txt, func() any { return alAnd(c2Txt, func() any { return c3Txt }) })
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
						return []any{
							ok,
							alCat(xarStMOkstrs("c1-cpp"(okc1, ec1), "c2-cpp"(okc2, ec2), "g"(okg1, eg1)), "/", xarOkstr(okg2, eg2), "/", xarOkstr(okg3, eg3), " ts=", xarOkstr(okt2, et2), " erl=", xarOkstr(oke2, ee2), "/", xarOkstr(oke3, ee3), xarStMFlags("py-run"(pyRun), "js-run"(jsRun), "txt"(c1Txt)), "/", xarStMTf(c2Txt), "/", xarStMTf(c3Txt)),
						}
					}(),
				),
			),
		)
	}
}

// Self-test case 44: W10-Render gaps (a) Rust multi-type-param same-trait qualification, (b) no
// invented Rust impls for undeclared traits and `(fn ...)` trait params, and (c) multi-method,
// effect + trait, sized-vector dispatch, and module-scoped trait fixes across all backends.
// !caps: (!io !fs !exec)
func xarStW10RenderGaps(td any) any {
	ab := xarStW10AbCheck(td)
	cc := xarStW10CCheck(td)
	ok := alAnd(alAt(ab, 0), func() any { return alAt(cc, 0) })
	return xarStReport(
		"w10-render-gaps",
		ok,
		func() any { if alTruthy(ok) { return "Rust multi-tp same-trait + undeclared-trait + fn-param + C++20/Go/TS/Py/Erl multi-method/eff/sized-vec/module ok (py/js run=1120)" }; return alCat(alAt(ab, 1), " ", alAt(cc, 1)) }(),
	)
}

// Execute rendered JavaScript plus a driver tail under `node` (skipping cleanly when absent) and
// compare trimmed stdout against `want`.
// !caps: (!io !fs !exec)
func xarStRunJs(td any, label any, js any, tail any, want any) any {
	nodeb := xarWhichCached("node", td)
	if alEqual(nodeb, "") {
		xarSkip("node", label, alCat(td, "/x"))
		return true
	} else {
		r := sysExec([]any{nodeb, "-"}, alCat(js, "\n", tail, "\n"))
		return ((alHead(r) == 0) && alEqual(xarTrim(alHead(alTail(r))), want))
	}
}

// Strip TypeScript annotations via Node `stripTypeScriptTypes` and execute under ESM Node,
// comparing trimmed stdout against `want` (skipping cleanly when unavailable).
// !caps: (!io !fs !exec)
func xarStRunTs(td any, label any, ts any, tail any, want any) any {
	nodeb := xarWhichCached("node", td)
	if alEqual(nodeb, "") {
		xarSkip("node", label, alCat(td, "/x"))
		return true
	} else {
		tp := xarPathJoin(td, alCat("run_", label, ".ts"))
		_w := writeFile(tp, alCat(ts, "\n", tail, "\n"))
		jsCmd := alCat("const fs=require('fs'), m=require('module'), cp=require('child_process');", "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}", "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});", "const r=cp.spawnSync(process.execPath,['--input-type=module'],{input:out,encoding:'utf8'});", "if(r.status!==0){process.stderr.write(r.stderr||'ts exec failed');process.exit(r.status||1);}", "process.stdout.write(r.stdout||'');")
		r := sysExec([]any{nodeb, "-e", jsCmd, tp}, "")
		xarSafeUnlink(tp)
		if ((alHead(r) == 0) && alEqual(nth(1, r), "NO_STRIP_TS")) {
			xarSkip("node(stripTypeScriptTypes)", label, alCat(td, "/x"))
			return true
		} else {
			return ((alHead(r) == 0) && alEqual(xarTrim(alHead(alTail(r))), want))
		}
	}
}

// Compile and execute a rendered C++20 program plus a `main()` driver under `g++ -std=c++20 -Werror`.
// !caps: (!io !fs !exec)
func xarStRunCppOne(td any, stem any, cpp any, tail any, want any) any {
	cp := xarPathJoin(td, alCat(stem, ".cpp"))
	writeFile(cp, alCat(cpp, "\n", tail, "\n"))
	ok, _ := xarCompileRunCpp("g++", cp, td, alCat(want, "\n"))
	xarSafeUnlink(cp)
	return ok
}

// Render one multi-impl trait fixture to py/js/ts/erl/cpp and execute all 5 targets, asserting exact
// Alien parity on every target.
// !caps: (!io !fs !exec)
func xarStT10Run5(td any, stem any, src any, pyTail any, jsTail any, tsTail any, cppTail any, pyWant any, jsWant any, erlWant any, cppWant any) any {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return []any{nil, alCat(stem, ":parse-err")}
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
			func() any {
				okPy := xarStRunPy(td, alCat(stem, "-py"), py, pyTail, pyWant)
				okJs := xarStRunJs(td, alCat(stem, "-js"), js, jsTail, jsWant)
				okTs := xarStRunTs(td, alCat(stem, "-ts"), ts, tsTail, jsWant)
				okErl := xarStRunErl(td, alCat(stem, "-erl"), erl, "alien_mod:main()", erlWant)
				okCpp := xarStRunCppOne(td, alCat(stem, "_cpp"), cpp, cppTail, cppWant)
				ok := alAnd(
					okPy,
					func() any {
						return alAnd(
							okJs,
							func() any {
								return alAnd(okTs, func() any { return alAnd(okErl, func() any { return okCpp }) })
							},
						)
					},
				)
				return []any{
					ok,
					alCat(stem, "=", func() any { if alTruthy(okPy) { return "P" }; return "p" }(), func() any { if alTruthy(okJs) { return "J" }; return "j" }(), func() any { if alTruthy(okTs) { return "T" }; return "t" }(), func() any { if alTruthy(okErl) { return "E" }; return "e" }(), func() any { if alTruthy(okCpp) { return "C" }; return "c" }()),
				}
			}(),
		)
	}
}

// Self-test case 45: M4 multi-impl trait dispatch parity across Python, JS, TS, Erlang, and C++20
// covering `sym`+`bool`, multi-`struct` (`Point`+`Box`), multi-ADT (`Color`+`Shape`+`i64`), `bool`+`str`,
// module-scoped ADT (`geo/Color`+`i64`, M-C), and fail-closed TS dispatch on identical-field structs (M-D).
// !caps: (!io !fs !exec)
func xarStT10MultiImplTraits(td any) any {
	sSb := alCat("(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank sym) (def rank ((x sym)) -> i64 (len (str x))))\n", "(impl (Rank bool) (def rank ((x bool)) -> i64 (if x 1 0)))\n", "(def main () -> (list i64)\n", "  (let (((f bool) nil))\n", "    (list (rank 'abc) (rank 'z) (rank t) (rank f) (rank (equal 1 2)))))\n")
	sSt := alCat("(struct Point (px i64) (py i64))\n", "(struct Box (w i64) (h i64))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (- (+ (Point-px x) (Point-py x)) (+ (Point-px y) (Point-py y)))))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (* (Box-w x) (Box-h x)) (* (Box-w y) (Box-h y)))))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (b1 (make-Box 2 3)) (b2 (make-Box 1 1)))\n", "    (list (cmp p1 p2) (cmp p2 p1) (cmp b1 b2) (cmp b2 b2))))\n")
	sAdt := alCat("(data Color (Red (shade i64)) (Blue (shade i64)))\n", "(data Shape Zero (Circle (r i64)) (Square (s i64)))\n", "(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank Color) (def rank ((x Color)) -> i64 (match x ((Red s) s) ((Blue s) (+ 100 s)))))\n", "(impl (Rank Shape) (def rank ((x Shape)) -> i64 (match x (Zero 0) ((Circle r) (* 3 r)) ((Square s) (* s s)))))\n", "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n", "(def (twice (a Rank)) ((x a)) -> i64 (* 2 (rank x)))\n", "(def main () -> (list i64)\n", "  (list (rank (Red 3)) (rank (Blue 3)) (rank (Zero)) (rank (Circle 4)) (rank (Square 5)) (rank 7) (twice (Red 4)) (twice (Blue 4))))\n")
	sBs := alCat("(trait (Show a) (sh ((x a)) -> str))\n", "(impl (Show bool) (def sh ((x bool)) -> str (if x \"TRUE\" \"FALSE\")))\n", "(impl (Show str) (def sh ((x str)) -> str (cat \"S:\" x)))\n", "(def (wrap (a Show)) ((x a)) -> str (sh x))\n", "(def main () -> (list str)\n", "  (let (((f bool) nil))\n", "    (list (sh t) (sh f) (sh (equal 1 2)) (sh \"abc\") (wrap t) (wrap f) (wrap \"hi\"))))\n")
	sMod := alCat("(module geo\n", "  (export Color Red Blue)\n", "  (data Color (Red (shade i64)) (Blue (shade i64))))\n", "(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank geo/Color) (def rank ((x geo/Color)) -> i64 (match x ((geo/Red s) s) ((geo/Blue s) (+ 100 s)))))\n", "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n", "(def main () -> (list i64) (list (rank (geo/Red 5)) (rank (geo/Blue -3)) (rank 7)))\n")
	sDup := alCat("(struct Point (x i64) (y i64))\n", "(struct Vec2 (x i64) (y i64))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (+ (- (Point-x x) (Point-x y)) (- (Point-y x) (Point-y y)))))\n", "(impl (Ord Vec2) (def cmp ((x Vec2) (y Vec2)) -> i64 (- (* (Vec2-x x) (Vec2-y x)) (* (Vec2-x y) (Vec2-y y)))))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (v1 (make-Vec2 2 3)) (v2 (make-Vec2 1 1)))\n", "    (list (cmp p1 p2) (cmp v1 v2) (cmp 10 3))))\n")
	cppVecI64 := alCat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }")
	cppVecStr := cppVecI64
	r1 := xarStT10Run5(
		td,
		"t10_sb",
		sSb,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[3, 1, 1, 0, 0]",
		"3,1,1,0,0",
		"[3,1,1,0,0]",
		"3,1,1,0,0",
	)
	r2 := xarStT10Run5(
		td,
		"t10_st",
		sSt,
		"make_point = Point\nmake_box = Box\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nbox_w = lambda b: b.w\nbox_h = lambda b: b.h\nprint(main())",
		"const makePoint=(px,py)=>new Point(px,py), makeBox=(w,h)=>new Box(w,h), pointPx=p=>p.px, pointPy=p=>p.py, boxW=b=>b.w, boxH=b=>b.h; console.log(main().map(String).join(','));",
		"const makePoint=(px:bigint,py:bigint):Point=>({px,py}), makeBox=(w:bigint,h:bigint):Box=>({w,h}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py, boxW=(b:Box)=>b.w, boxH=(b:Box)=>b.h; console.log(main().map(String).join(','));",
		cppVecI64,
		"[-7, 7, 5, 0]",
		"-7,7,5,0",
		"[-7,7,5,0]",
		"-7,7,5,0",
	)
	r3 := xarStT10Run5(
		td,
		"t10_adt",
		sAdt,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[3, 103, 0, 12, 25, 1007, 8, 208]",
		"3,103,0,12,25,1007,8,208",
		"[3,103,0,12,25,1007,8,208]",
		"3,103,0,12,25,1007,8,208",
	)
	r4 := xarStT10Run5(
		td,
		"t10_bs",
		sBs,
		"print(main())",
		"console.log(main().join(','));",
		"console.log(main().join(','));",
		cppVecStr,
		"['TRUE', 'FALSE', 'FALSE', 'S:abc', 'TRUE', 'FALSE', 'S:hi']",
		"TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi",
		"[\"TRUE\",\"FALSE\",\"FALSE\",\"S:abc\",\"TRUE\",\"FALSE\",\"S:hi\"]",
		"TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi",
	)
	r5 := xarStT10Run5(
		td,
		"t10_mod",
		sMod,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, 97, 1007]",
		"5,97,1007",
		"[5,97,1007]",
		"5,97,1007",
	)
	pDup := xarParseLisp(sDup)
	r6 := func() any {
		if (alHead(pDup) == nil) {
			return []any{nil, "t10_dup:parse-err"}
		} else {
			fs := alTail(pDup)
			return xarStMRenderSrc(
				sDup,
				fs,
				py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
				func() any {
					okPy := xarStRunPy(
						td,
						"t10_dup-py",
						py,
						"make_point = Point\nmake_vec2 = Vec2\npoint_x = lambda p: p.x\npoint_y = lambda p: p.y\nvec2_x = lambda v: v.x\nvec2_y = lambda v: v.y\nprint(main())",
						"[-7, 5, 7]",
					)
					okJs := xarStRunJs(
						td,
						"t10_dup-js",
						js,
						"const makePoint=(x,y)=>new Point(x,y), makeVec2=(x,y)=>new Vec2(x,y), pointX=p=>p.x, pointY=p=>p.y, vec2X=v=>v.x, vec2Y=v=>v.y; console.log(main().map(String).join(','));",
						"-7,5,7",
					)
					okTsTxt := xarStMChk(
						ts,
						_has("ambiguous TypeScript struct dispatch for cmp: Point, Vec2"),
						_no("export const cmp ="),
					)
					okTsRun := xarStRunTs(
						td,
						"t10_dup-ts",
						ts,
						alCat("const makePoint=(x:bigint,y:bigint):Point=>({x,y}), makeVec2=(x:bigint,y:bigint):Vec2=>({x,y}), pointX=(p:Point)=>p.x, pointY=(p:Point)=>p.y, vec2X=(v:Vec2)=>v.x, vec2Y=(v:Vec2)=>v.y;\n", "let e1='', e2='';\n", "try { cmp(makePoint(1n,2n), makePoint(5n,5n)); } catch (e: any) { e1 = e.message; }\n", "try { cmp(makeVec2(2n,3n), makeVec2(1n,1n)); } catch (e: any) { e2 = e.message; }\n", "console.log(String(cmp(10n,3n)) + '|' + String(e1.includes('ambiguous')) + '|' + String(e2.includes('ambiguous')));\n"),
						"7|true|true",
					)
					okErl := xarStRunErl(td, "t10_dup-erl", erl, "alien_mod:main()", "[-7,5,7]")
					okCpp := xarStRunCppOne(td, "t10_dup_cpp", cpp, cppVecI64, "-7,5,7")
					ok6 := alAnd(
						okPy,
						func() any {
							return alAnd(
								okJs,
								func() any {
									return alAnd(
										okTsTxt,
										func() any {
											return alAnd(okTsRun, func() any { return alAnd(okErl, func() any { return okCpp }) })
										},
									)
								},
							)
						},
					)
					return []any{
						ok6,
						alCat("t10_dup=", func() any { if alTruthy(okPy) { return "P" }; return "p" }(), func() any { if alTruthy(okJs) { return "J" }; return "j" }(), func() any { if (alTruthy(okTsTxt) && alTruthy(okTsRun)) { return "T" }; return "t" }(), func() any { if alTruthy(okErl) { return "E" }; return "e" }(), func() any { if alTruthy(okCpp) { return "C" }; return "c" }()),
					}
				}(),
			)
		}
	}()
	ok := alAnd(
		alAt(r1, 0),
		func() any {
			return alAnd(
				alAt(r2, 0),
				func() any {
					return alAnd(
						alAt(r3, 0),
						func() any {
							return alAnd(alAt(r4, 0), func() any { return alAnd(alAt(r5, 0), func() any { return alAt(r6, 0) }) })
						},
					)
				},
			)
		},
	)
	okT10 := xarStReport(
		"t10-multi-impl-traits",
		ok,
		func() any { if alTruthy(ok) { return "sym+bool, struct+struct, multi-ADT+i64, bool+str, module-ADT, and TS identical-field fail-closed dispatch verified across Py/JS/TS/Erl/C++20" }; return alCat(alAt(r1, 1), " ", alAt(r2, 1), " ", alAt(r3, 1), " ", alAt(r4, 1), " ", alAt(r5, 1), " ", alAt(r6, 1)) }(),
	)
	okMod := xarStT9cModTraits(td)
	return alAnd(okT10, func() any { return okMod })
}

// Validate and execute a rendered Go program with `go build` (printing `goCheck(7, 2)`), reporting `[SKIP]` if `go` is absent.
// !caps: (!io !fs !exec)
func xarStRunGoEx(td any, tag string, src string, tail string, want string) any {
	gob := xarWhichCached("go", alCat(td, "/x"))
	if alEqual(gob, "") {
		xarSkip("go", alCat(tag, " go build"), alCat(td, "/x"))
		return true
	} else {
		pkgLine := "package alien\n"
		pos := stringFind(src, pkgLine, 0)
		mainHdr := "package main\nimport \"fmt\"\nfunc main() { fmt.Println(goCheck(7, 2)) }\n"
		full0 := func() any { if (pos >= 0) { return alCat(alSub(src, 0, pos), mainHdr, alSub(src, alWrap((pos + alLen(pkgLine))), alLen(src))) }; return src }()
		full := func() any { if (alLen(tail) > 0) { return alCat(full0, "\n", tail, "\n") }; return full0 }()
		gp := xarPathJoin(td, alCat(tag, "_main.go"))
		bin := xarPathJoin(td, alCat(tag, "_bin"))
		writeFile(gp, full)
		bres := sysExec([]any{gob, "build", "-o", bin, gp}, "")
		xarSafeUnlink(gp)
		if (!(alHead(bres) == 0)) {
			xarSafeUnlink(bin)
			return nil
		} else {
			rres := sysExec([]any{bin}, "")
			xarSafeUnlink(bin)
			return ((alHead(rres) == 0) && alEqual(xarTrim(alHead(alTail(rres))), want))
		}
	}
}

// Validate and execute a rendered Go program without extra helper shims.
// !caps: (!io !fs !exec)
func xarStRunGo(td any, tag string, src string, want string) any {
	return xarStRunGoEx(td, tag, src, "", want)
}

// Verify same-named struct impls across modules (`m/Pt` and `n/Pt` implementing `a/Show`) across
// Python, JS, TS, Erlang, and Go with live execution and zero impl-record label collisions.
// !caps: (!io !fs !exec)
func xarStT9cSameStruct(td any) any {
	sSameSt := alCat("(module a\n", "  (export Show show)\n", "  (trait (Show a) (show ((x a)) -> i64)))\n", "(module m\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (x i64))\n", "  (def mk ((x i64)) -> Pt (make-pt x))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n", "(module n\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (u i64) (v i64))\n", "  (def mk ((y i64)) -> Pt (make-pt y y))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n", "(import a)\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def main () -> (list i64) (list (show (mm/mk 3)) (show (nn/mk 4))))\n")
	sGoSt := alCat("(module a\n", "  (export Show show)\n", "  (trait (Show a) (show ((x a)) -> i64)))\n", "(module m\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (x i64))\n", "  (def mk ((x i64)) -> Pt (make-pt x))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n", "(module n\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (u i64) (v i64))\n", "  (def mk ((y i64)) -> Pt (make-pt y y))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n", "(import a)\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def go-check ((a i64) (b i64)) -> i64 (+ (* 1000 (show (mm/mk a))) (show (nn/mk b))))\n")
	pSt := xarParseLisp(sSameSt)
	pGo := xarParseLisp(sGoSt)
	if ((alHead(pSt) == nil) || (alHead(pGo) == nil)) {
		return []any{nil, "same_struct=parse-err"}
	} else {
		return xarStMRenderSrc(
			sSameSt,
			alTail(pSt),
			py("py")(js("js"), ts("ts"), erl("erl")),
			func() any {
				goSrc, _, _, _, _ := xarRenderGoProgramSrc(sGoSt, alTail(pGo), nil)
				fg := xarPathJoin(td, "t9c_same_struct.go")
				writeFile(fg, goSrc)
				okGf, _ := xarValidateGo(fg)
				xarSafeUnlink(fg)
				okPyTxt := xarHasAll(py, "class A__Show_m_pt:", "class A__Show_n_pt:")
				okPyRun := xarStRunPy(
					td,
					"t9c_st_py",
					py,
					"m__make_pt = M__Pt\nn__make_pt = N__Pt\nm__pt_x = lambda p: p.x\nn__pt_u = lambda p: p.u\nn__pt_v = lambda p: p.v\nprint(main())",
					"[1003, 108]",
				)
				okJsTxt := xarHasAll(js, "const A__Show_m_pt =", "const A__Show_n_pt =")
				okJsRun := xarStRunJs(
					td,
					"t9c_st_js",
					js,
					"const m__makePt=x=>new M__Pt(x), n__makePt=(u,v)=>new N__Pt(u,v), m__ptX=p=>p.x, n__ptU=p=>p.u, n__ptV=p=>p.v; console.log(main().map(String).join(','));",
					"1003,108",
				)
				okTsRun := xarStRunTs(
					td,
					"t9c_st_ts",
					ts,
					"const makePt=(a:bigint,b?:bigint):any=>b===undefined?{x:a}:{u:a,v:b}, ptX=(p:any)=>p.x, ptU=(p:any)=>p.u, ptV=(p:any)=>p.v; console.log(main().map(String).join(','));",
					"1003,108",
				)
				okErlRun := xarStRunErl(td, "t9c_st_erl", erl, "alien_mod:main()", "[1003,108]")
				okGoTxt := xarHasAll(goSrc, "type A__ShowMPt struct{}", "type A__ShowNPt struct{}")
				okGoRun := xarStRunGoEx(
					td,
					"t9c_st_go",
					goSrc,
					"func m__ptX(p M__Pt) int64 { return p.X }\nfunc n__ptU(p N__Pt) int64 { return p.U }\nfunc n__ptV(p N__Pt) int64 { return p.V }",
					"1007104",
				)
				ok := alAnd(
					okPyTxt,
					func() any {
						return alAnd(
							okPyRun,
							func() any {
								return alAnd(
									okJsTxt,
									func() any {
										return alAnd(
											okJsRun,
											func() any {
												return alAnd(
													okTsRun,
													func() any {
														return alAnd(
															okErlRun,
															func() any {
																return alAnd(okGf, func() any { return alAnd(okGoTxt, func() any { return okGoRun }) })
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
					},
				)
				return []any{
					ok,
					alCat("same_struct=", func() any { if (alTruthy(okPyTxt) && alTruthy(okPyRun)) { return "P" }; return "p" }(), func() any { if (alTruthy(okJsTxt) && alTruthy(okJsRun)) { return "J" }; return "j" }(), func() any { if alTruthy(okTsRun) { return "T" }; return "t" }(), func() any { if alTruthy(okErlRun) { return "E" }; return "e" }(), func() any { if (alTruthy(okGf) && alTruthy(okGoTxt) && alTruthy(okGoRun)) { return "G" }; return "g" }()),
				}
			}(),
		)
	}
}

// Self-test case 46: module-scoped traits, same-name traits across modules, cross-module caller impls
// through constrained generics (C++20 prototype hoisting), and same-named struct impls across modules
// across all 7 targets (Python, JS, TS, Rust, Go, C++20, and Erlang) with live execution checks.
// !caps: (!io !fs !exec)
func xarStT9cModTraits(td any) any {
	sExp := alCat("(module m\n", "  (export Ord)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n", "(import m)\n", "(def main () -> (list i64) (list (cmp 7 2) (m/cmp 2 7) (cmp \"abc\" \"z\")))\n")
	sSame := alCat("(module m\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n", "(module n\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def main () -> (list i64) (list (mm/cmp 7 2) (nn/cmp 7 2)))\n")
	sCross := alCat("(module m\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n", "(import m :only (Ord cmp))\n", "(struct Box (w i64))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n", "(def main () -> (list i64) (list (cmp 9 4) (m/cmp 1 3) (cmp (make-box 7) (make-box 2))))\n")
	sCallerGen := alCat("(module m\n", "  (export Ord twice)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (def (twice (a Ord)) ((x a) (y a)) -> i64 (+ (cmp x y) (cmp x y))))\n", "(import m)\n", "(struct Box (w i64))\n", "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n", "(def main () -> (list i64) (list (twice 5 2) (twice \"abcd\" \"z\") (twice (make-box 7) (make-box 2))))\n")
	sGo := alCat("(module m\n", "  (export Ord)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n", "(module n\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n", "(import m)\n", "(import n :as nn)\n", "(def go-check ((a i64) (b i64)) -> i64 (+ (* 100 (cmp a b)) (+ (* 10 (m/cmp b a)) (+ (cmp \"abc\" \"z\") (nn/cmp a b)))))\n")
	cppVecI64 := alCat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }")
	r1 := xarStT10Run5(
		td,
		"t9c_mod_exp",
		sExp,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, -5, 2]",
		"5,-5,2",
		"[5,-5,2]",
		"5,-5,2",
	)
	r2 := xarStT10Run5(
		td,
		"t9c_mod_same",
		sSame,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, 9]",
		"5,9",
		"[5,9]",
		"5,9",
	)
	r3 := xarStT10Run5(
		td,
		"t9c_mod_cross",
		sCross,
		"make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
		"const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
		"const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, -2, 5]",
		"5,-2,5",
		"[5,-2,5]",
		"5,-2,5",
	)
	r4 := xarStT10Run5(
		td,
		"t9c_mod_caller_gen",
		sCallerGen,
		"make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
		"const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
		"const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
		cppVecI64,
		"[6, 6, 10]",
		"6,6,10",
		"[6,6,10]",
		"6,6,10",
	)
	r5 := xarStT9cSameStruct(td)
	pSame := xarParseLisp(sSame)
	pCross := xarParseLisp(sCross)
	pGo := xarParseLisp(sGo)
	if ((alHead(pSame) == nil) || (alHead(pCross) == nil) || (alHead(pGo) == nil)) {
		return xarStReport("t9c-mod-traits", nil, "parse error in t9c-mod-traits fixtures")
	} else {
		rsSame, _, _, _, _ := xarRenderProgramSrc(sSame, alTail(pSame), "rust", nil)
		rsCross, _, _, _, _ := xarRenderProgramSrc(sCross, alTail(pCross), "rust", nil)
		goSrc, _, _, _, _ := xarRenderGoProgramSrc(sGo, alTail(pGo), nil)
		fr := xarPathJoin(td, "t9c_mod_same.rs")
		fg := xarPathJoin(td, "t9c_mod_traits.go")
		writeFile(fr, rsSame)
		writeFile(fg, goSrc)
		okRs, eRs := xarValidateRust(fr, td)
		okGf, eGf := xarValidateGo(fg)
		xarSafeUnlink(fr)
		xarSafeUnlink(fg)
		okGoRun := xarStRunGo(td, "t9c_mod_go", goSrc, "461")
		okRsTxt := xarHasAll(rsCross, "use crate::m::{Ord, cmp};", "impl crate::m::Ord for Box {")
		okGoTxt := xarHasAll(
			goSrc,
			"type M__Ord[A any] interface {",
			"type N__Ord[A any] interface {",
			"type M__OrdI64 struct{}",
			"type N__OrdI64 struct{}",
			"func m__cmp(",
			"func n__cmp(",
		)
		ok := alAnd(
			alAt(r1, 0),
			func() any {
				return alAnd(
					alAt(r2, 0),
					func() any {
						return alAnd(
							alAt(r3, 0),
							func() any {
								return alAnd(
									alAt(r4, 0),
									func() any {
										return alAnd(
											alAt(r5, 0),
											func() any {
												return alAnd(
													okRs,
													func() any {
														return alAnd(
															okGf,
															func() any {
																return alAnd(okGoRun, func() any { return alAnd(okRsTxt, func() any { return okGoTxt }) })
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
					},
				)
			},
		)
		return xarStReport(
			"t9c-mod-traits",
			ok,
			func() any { if alTruthy(ok) { return "module-scoped traits (export, same-name m/n, cross-module impl, caller-side generic C++20, same-named struct impls) verified live across Py/JS/TS/Erl/C++20 + rustc + gofmt + go build" }; return alCat(alAt(r1, 1), " ", alAt(r2, 1), " ", alAt(r3, 1), " ", alAt(r4, 1), " ", alAt(r5, 1), " rs=", xarOkstr(okRs, eRs), " gofmt=", xarOkstr(okGf, eGf), " go-run=", func() any { if alTruthy(okGoRun) { return "t" }; return "nil" }(), " rs-txt=", func() any { if alTruthy(okRsTxt) { return "t" }; return "nil" }(), " go-txt=", func() any { if alTruthy(okGoTxt) { return "t" }; return "nil" }()) }(),
		)
	}
}

// Executable Wave-T11 fixture: `int`/`number`/`num` signatures, single, multiple and 3-deep
// supertraits, defaults inherited and overridden (one written with `defun`, one returning the type
// variable from no argument), and parameterized impls over `(list a)`, nested lists and `(pair a b)`.
func xarStT11RunSrc() any {
	return alCat("(struct Point (px i64) (py i64))\n", "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Show a) (shw ((x a)) -> str))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(trait (Pretty a) :super ((Eq a) (Show a))\n", "  (def pretty ((x a)) -> str (cat \"<\" (shw x) \">\"))\n", "  (defun twice ((x a)) -> str (cat (shw x) (shw x))))\n", "(trait (Top a) :super (Pretty a)\n", "  (def top ((x a)) -> str (cat (pretty x) (twice x))))\n", "(trait (Zero a)\n", "  (zero () -> a)\n", "  (def dup-zero () -> a (zero)))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Eq Point) (def eqv ((x Point) (y Point)) -> bool (and (= (Point-px x) (Point-px y)) (= (Point-py x) (Point-py y)))))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (and (= (len x) (len y)) (eqv (list-head-or x 0) (list-head-or y 0)))))\n", "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n", "(impl (Show i64) (def shw ((x i64)) -> str (str x)))\n", "(impl (Show Point) (def shw ((x Point)) -> str (cat \"P\" (str (Point-px x)))))\n", "(impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> str (cat \"L\" (str (len x)))))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(impl (Ord Point)\n", "  (def lt ((x Point) (y Point)) -> bool (< (Point-px x) (Point-px y)))\n", "  (def le ((x Point) (y Point)) -> bool (<= (Point-py x) (Point-py y))))\n", "(impl (Pretty i64))\n", "(impl (Pretty Point) (def pretty ((x Point)) -> str (cat \"[\" (shw x) \"]\")))\n", "(impl (Top i64))\n", "(trait (Tag a) (tag ((x a)) -> str))\n", "(impl (Tag num) (def tag ((x num)) -> str \"num\"))\n", "(impl (Tag f64) (def tag ((x f64)) -> str \"f64\"))\n", "(impl (Tag int) (def tag ((x int)) -> str \"int\"))\n", "(impl (Zero i64) (def zero () -> i64 0))\n", "(def (le3 (a Ord)) ((x a) (y a) (z a)) -> bool (and (le x y) (le y z)))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def keep ((k number)) -> number k)\n", "(def add-num ((a num) (b num)) -> num (+ a b))\n", "(def sq ((n int)) -> int (* n n))\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 5 1)) (p2 (make-Point 1 2)) (p3 (make-Point 1 9)) (p4 (make-Point 5 2))\n", "         ((l12 (list i64)) (list 1 2)) ((l15 (list i64)) (list 1 5)) ((l22 (list i64)) (list 2 2))\n", "         ((n1 (list (list i64))) (list (list 1 2) (list 3))) ((n2 (list (list i64))) (list (list 9 9) (list 4))))\n", "    (list (b2i (le 1 2)) (b2i (le 2 1)) (b2i (le 2 2)) (b2i (le p1 p2)) (b2i (le p3 p4))\n", "          (b2i (le3 1 2 3)) (b2i (eqv l12 l15)) (b2i (eqv l12 l22)) (bump 41) (keep 7) (b2i (eqv n1 n2)) (dup-zero) (add-num 30 12))))\n", "(def strs () -> (list str)\n", "  (let (((l3 (list i64)) (list 1 2 3)))\n", "    (list (pretty 7) (pretty (make-Point 3 4)) (twice 7) (twice (make-Point 3 4)) (shw l3) (top 5) (tag 42) (tag 3.5) (str (sq 3037000500)))))\n")
}

// Typed Wave-T11 fixture whose Rust, Go and C++20 views are complete programs: every rendered
// signature (defaults, parameterized impls, `int`, `num`, `number`) is called, and `big` / `bad`
// must fail loudly (int overflow, int mixed with f64) instead of answering wrongly.
func xarStT11TypedSrc() any {
	return alCat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Show a) (shw ((x a)) -> i64))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(trait (Pretty a) :super ((Eq a) (Show a))\n", "  (def pretty ((x a)) -> i64 (+ 1 (shw x)))\n", "  (defun twice ((x a)) -> i64 (* 2 (shw x))))\n", "(trait (Top a) :super (Pretty a)\n", "  (def top ((x a)) -> i64 (+ (shw x) (pretty x))))\n", "(trait (Zero a)\n", "  (zero () -> a)\n", "  (def unit () -> a)\n", "  (def dup-zero () -> a (zero)))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Show i64) (def shw ((x i64)) -> i64 x))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(impl (Pretty i64) (def twice ((x i64)) -> i64 (* 3 x)))\n", "(impl (Top i64))\n", "(impl (Zero i64) (def zero () -> i64 0) (def unit () -> i64 1))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (= (len x) (len y))))\n", "(impl ((a Ord)) (Ord (list a)) (def lt ((x (list a)) (y (list a))) -> bool (< (len x) (len y))))\n", "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n", "(def (ge (a Ord)) ((x a) (y a)) -> bool (le y x))\n", "(def sq ((n int)) -> int (* n n))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def add-num ((a num) (b number)) -> num (+ a b))\n", "(def keep ((k number)) -> number k)\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def drive ((l1 (list i64)) (l2 (list i64)) (l3 (list i64)) (l4 (list i64))) -> i64\n", "  (+ (b2i (le 1 2)) (* 10 (b2i (le 2 1))) (* 100 (b2i (eqv l1 l2))) (* 1000 (b2i (le l3 l4)))\n", "     (pretty 7) (twice 7) (top 7) (b2i (ge 2 1)) (dup-zero) (unit)))\n", "(def dint () -> int (bump (sq 1000)))\n", "(def dnum () -> num (add-num (keep 30) 12))\n", "(def big () -> int (sq (sq (sq 3037000500))))\n", "(def bad () -> num (add-num 1 2.5))\n")
}

// Module-scoped Wave-T11 fixture: a top-level defaulting trait implemented inside one module, and a
// defaulting trait declared, implemented and called inside another.
func xarStT11ModSrc() any {
	return alCat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(module m1\n", "  (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "  (impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "  (def run1 () -> bool (le 1 2)))\n", "(module m2\n", "  (trait (Area a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl-area ((x a)) -> i64 (* 2 (area x))))\n", "  (impl (Area i64) (def area ((x i64)) -> i64 (* x x)))\n", "  (def run2 () -> i64 (dbl-area 3)))\n", "(def main () -> i64 (if (m1/run1) (m2/run2) 0))\n")
}

// Name-collision Wave-T11 fixture: user declarations already named like every synthesized name
// (`AlienInt`, `AlienNum`, `AlInt`, `OrdDefaults`, `Ord_i64`, `ord-default-le`).
func xarStT11ColSrc() any {
	return alCat("(struct AlienInt (v i64))\n", "(struct AlienNum (v i64))\n", "(struct AlInt (v i64))\n", "(struct OrdDefaults (v i64))\n", "(struct Ord_i64 (v i64))\n", "(def ord-default-le ((x i64) (y i64)) -> bool (= x y))\n", "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(trait (Tag a) (def tag ((x a)) -> str (str \"AlienSelfTy fn foo<T>(x)\")))\n", "(impl (Tag i64))\n", "(impl ((a Tag)) (Tag (list a)) (def tag ((x (list a))) -> str (str \"fn bar<U>(y)\")))\n", "(trait (Fmt a) (fmt ((x a)) -> i64))\n", "(impl (Fmt int) (def fmt ((x int)) -> i64 1))\n", "(impl (Fmt i64) (def fmt ((x i64)) -> i64 2))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def fmt1 () -> i64 (fmt (bump 0)))\n", "(def keep ((k num)) -> num k)\n", "(def main () -> i64 (if (le 1 2) (if (ord-default-le 5 5) 2 1) 0))\n")
}

// Rust driver for the typed fixture: a `main` printing every result and catching the two expected
// panics (the view defines `al_truthy` itself).
func xarStT11RsTail() any {
	return alCat("fn main() {\n", "    println!(\"{}|{}|{}\", drive(vec![1, 2], vec![3, 4], vec![1, 2], vec![5, 6, 7]), dint(), dnum());\n", "    std::panic::set_hook(Box::new(|_| {}));\n", "    println!(\"{}|{}\", if std::panic::catch_unwind(|| big()).is_err() { \"overflow\" } else { \"wrapped\" },\n", "             if std::panic::catch_unwind(|| bad()).is_err() { \"mixed\" } else { \"silent\" });\n", "}\n")
}

// C++20 driver for the typed fixture, catching the two expected exceptions.
func xarStT11CppTail() any {
	return alCat("#include <iostream>\n", "int main() {\n", "  std::cout << drive({1, 2}, {3, 4}, {1, 2}, {5, 6, 7}) << \"|\" << dint() << \"|\" << dnum().iv << \"\\n\";\n", "  const char* a = \"wrapped\"; const char* b = \"silent\";\n", "  try { (void)big(); } catch (const std::overflow_error&) { a = \"overflow\"; }\n", "  try { (void)bad(); } catch (const std::domain_error&) { b = \"mixed\"; }\n", "  std::cout << a << \"|\" << b << \"\\n\";\n", "  return 0;\n", "}\n")
}

// Compile a rendered Rust program plus `tail` into a binary with `rustc` and compare its stdout with
// `want` (reporting `[SKIP]` when `rustc` is absent).
// !caps: (!io !fs !exec)
func xarStRunRust(td any, stem any, rs any, tail any, want any) any {
	rc := xarWhichCached("rustc", td)
	if alEqual(rc, "") {
		xarSkip("rustc", alCat(stem, " rust run"), alCat(td, "/x"))
		return true
	} else {
		src := xarPathJoin(td, alCat(stem, ".rs"))
		exe := xarPathJoin(td, alCat(stem, "_bin"))
		_w := writeFile(src, alCat(rs, "\n", tail))
		cr := sysExec([]any{rc, "--edition=2021", "-o", exe, src}, "")
		xarSafeUnlink(src)
		if (!(alHead(cr) == 0)) {
			print(alCat("  ", stem, " rustc: ", xarTrim(nth(2, cr))))
			return nil
		} else {
			rr := sysExec([]any{exe}, "")
			xarSafeUnlink(exe)
			return ((alHead(rr) == 0) && alEqual(xarTrim(alHead(alTail(rr))), want))
		}
	}
}

// Type-check a rendered Go file as a real module with `go build` and `go vet` (offline, local
// toolchain), reporting `[SKIP]` when `go` is absent.
// !caps: (!io !fs !exec)
func xarStGoBuild(td any, stem any, goSrc any) any {
	gob := xarWhichCached("go", td)
	if alEqual(gob, "") {
		xarSkip("go", alCat(stem, " go build"), alCat(td, "/x"))
		return true
	} else {
		dir := xarPathJoin(td, alCat(stem, "_go"))
		_m := sysMkdir(dir)
		_a := writeFile(xarPathJoin(dir, "go.mod"), alCat("module ", stem, "\n\ngo 1.21\n"))
		_b := writeFile(xarPathJoin(dir, "view.go"), goSrc)
		sh := "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" build ./... && \"$1\" vet ./..."
		r := sysExec([]any{"/bin/sh", "-c", sh, "_", gob, dir}, "")
		sysExec([]any{"/bin/rm", "-rf", "--", dir}, "")
		if (alHead(r) == 0) {
			return true
		} else {
			print(alCat("  ", stem, " go build/vet: ", xarTrim(alCat(nth(1, r), nth(2, r)))))
			return nil
		}
	}
}

// Assert the Python view: `Protocol` supertrait bases, concrete default methods, inherited-default
// stubs, a monomorphized return-only default, PEP 695 constrained impl classes, checked `num` math.
func xarStT11PyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"class Ord[A](Eq[A], Protocol):",
			"    def le(self, x: A, y: A) -> bool:\n        return ord_default_le(x, y)",
			"class Pretty[A](Eq[A], Show[A], Protocol):",
			"class Top[A](Pretty[A], Protocol):",
			"    def twice(self, x: A) -> str:\n        return pretty_default_twice(x)",
			"def ord_i64_le(x: int, y: int) -> bool:\n    return ord_default_le(x, y)",
			"def zero_i64_dup_zero() -> int:\n    return zero()",
			"def ord_default_le[A: Ord](x: A, y: A) -> bool:",
			"class Eq_list_a[A: Eq]:",
			"class Eq_pair_a_b[A: Eq, B: Eq]:",
			"def bump(n: int) -> int:",
			"def keep(k: int | float) -> int | float:",
			"    return al_num_add(a, b)",
			"raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")",
		),
		_no(":super", ":alien"),
	)
}

// Assert the JavaScript view: JSDoc `@see` supertrait links, frozen defaults companions and stubs.
func xarStT11JsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			" * @see Eq supertrait: every Ord impl also implements Eq<A>",
			" * @see Show supertrait: every Pretty impl also implements Show<A>",
			"const OrdDefaults = Object.freeze({ le: ordDefaultLe });",
			"const PrettyDefaults = Object.freeze({ pretty: prettyDefaultPretty, twice: prettyDefaultTwice });",
			"function ordI64Le(x, y) {\n  return ordDefaultLe(x, y);",
			"@template A @type {Eq<readonly A[]>} */",
			"/** @param {(bigint | number)} k @returns {(bigint | number)} */",
		),
		_no(":super", ":alien"),
	)
}

// Assert the TypeScript view: `extends` interfaces, impl objects that also expose their supertrait
// methods through lazy getters (plain and in generic factories), defaults companions, exact types.
func xarStT11TsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export interface Ord<A = unknown> extends Eq<A> {",
			"export interface Pretty<A = unknown> extends Eq<A>, Show<A> {",
			"export interface Top<A = unknown> extends Pretty<A> {",
			"export const OrdDefaults = { le: ordDefaultLe } as const;",
			"const Ord_i64: Ord<bigint> = { get eqv() { return Eq_i64.eqv; }, lt: ordI64Lt, le: ordI64Le };",
			"const Pretty_i64: Pretty<bigint> = { get eqv() { return Eq_i64.eqv; }, get shw() { return Show_i64.shw; }, ",
			"const Top_i64: Top<bigint> = { get pretty() { return Pretty_i64.pretty; }, ",
			"const Eq_list_a = <A extends Eq>(): Eq<readonly A[]> => ({ eqv: eqListAEqv });",
			"export function bump(n: bigint): bigint {",
			"export function keep(k: (bigint | number)): (bigint | number) {",
		),
		_no(":super", ":alien"),
	)
}

// Assert the Rust typed view: checked `int` / `num` preamble stating the i128 limit, transitive
// supertrait calls through `Self::`, a concrete forwarder for a non-dispatching method, and
// `impl<...>` blocks that never strip a method's own generics or touch string literals.
func xarStT11RsOk(rs any) any {
	return xarStMChk(
		rs,
		_has(
			"// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and",
			"pub type AlienInt = i128;",
			"pub enum AlienNum {\n    Int(AlienInt),\n    F64(f64),\n}",
			"    a.into().checked_mul(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")",
			"pub trait Ord: Eq {",
			"pub trait Pretty: Eq + Show {",
			"pub trait Top: Pretty {",
			"    fn top(x: Self) -> i64 where Self: Sized + Clone {\n        (Self::shw(x.clone()) + Self::pretty(x.clone()))",
			"impl Pretty for i64 {\n    fn twice(x: i64) -> i64 {",
			"impl<A: Eq + Clone> Eq for Vec<A> {\n    fn eqv(x: Vec<A>, y: Vec<A>) -> bool {",
			"impl<A: Eq + Clone, B: Eq + Clone> Eq for (A, B) {",
			"pub fn dup_zero() -> i64 {\n    <i64 as Zero>::dup_zero()",
			"    fn unit() -> Self;",
			"pub fn sq(n: AlienInt) -> AlienInt {\n    al_int_mul(n, n)",
			"pub fn add_num(a: AlienNum, b: AlienNum) -> AlienNum {\n    al_num_add(a, b)",
			"    add_num(keep(al_num_from(30)), al_num_from(12))",
		),
		_no("AlienSelfTy", "default_", "bigint("),
	)
}

// Assert the Go typed view: checked 64-bit `AlInt`, embedded supertrait interfaces, the embeddable
// defaults struct, impl structs embedding supertrait impls (with type arguments) and defaults,
// `any` forwarders and unconstrained generics with a requires note.
func xarStT11GoOk(go_ any) any {
	return xarStMChk(
		go_,
		_has(
			"type AlInt = int64",
			"func alIntMul(a, b AlInt) AlInt {",
			"func sq(n AlInt) AlInt {\n\treturn alIntMul(n, n)",
			"func addNum(a any, b any) any {\n\treturn alNumAdd(a, b)",
			"type Ord[A any] interface {\n\tEq[A]\n\tlt(x A, y A) bool\n\tle(x A, y A) bool\n}",
			"type Top[A any] interface {\n\tPretty[A]\n",
			"type OrdDefaults[A any] struct{}",
			"func (OrdDefaults[A]) le(x A, y A) bool {\n\treturn ordDefaultLe(x, y)",
			"type OrdI64 struct {\n\tEqI64\n\tOrdDefaults[int64]\n}",
			"type TopI64 struct {\n\tPrettyI64\n\tTopDefaults[int64]\n}",
			"type OrdListA[A any] struct {\n\tEqListA[A]\n\tOrdDefaults[[]A]\n}",
			"func (ZeroI64) dupZero() int64 {",
			"func ordDefaultLe[A any](x A, y A) bool {",
			"func ge[A any](x A, y A) bool {",
		),
		_no("math/big", "*big.Int", "func (OrdI64) le("),
	)
}

// Assert the Erlang view: supertrait and optional-callback notes, stub forwarding, `number()` specs.
func xarStT11ErlOk(erl any) any {
	return xarStMChk(
		erl,
		_has(
			"% Supertraits: Eq (every Ord impl also implements each).",
			"% Supertraits: Eq, Show (every Pretty impl also implements each).",
			"% -optional_callbacks([le/2]).",
			"% Defaults: an impl omitting a method falls back to ord_default_le/2.",
			"ord_i64_le(X, Y) ->\n    ord_default_le(X, Y).",
			"% -spec keep(number()) -> number().",
			"al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).",
		),
		_no(":super", ":alien"),
	)
}

// Assert the C++20 typed view: the checked `AlInt` preamble, supertrait-conjoined concepts, and
// parameterized impl overloads declared unconstrained above the concept that must see them.
func xarStT11CppOk(cpp any) any {
	return alAnd(
		xarStMChk(
			cpp,
			_has(
				"using AlInt = int64_t;",
				"throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");",
				"throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");",
				"[[nodiscard]] AlInt sq(AlInt n) {\n  return al_int_mul(n, n);",
				"concept Ord = Eq<A> && requires(A lt_x, A lt_y, A le_x, A le_y) {",
				"concept Top = Pretty<A> && requires(A top_x) {",
				"template <typename A = AlVal>\n[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);\n",
				"// requires: Eq<A> (checked by Alien; these overloads are declared unconstrained above the concept so it can see them)",
				"[[nodiscard]] bool le(int64_t x, int64_t y) {\n  return ord_default_le(x, y);",
				"[[nodiscard]] int64_t dup_zero() {\n  return zero();",
				"[[nodiscard]] int64_t unit();",
			),
			_no(":super"),
		),
		func() any {
			return (stringFind(cpp, "[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);", 0) < stringFind(cpp, "concept Eq = ", 0))
		},
	)
}

// Assert both compact paths keep `:super`, `defun` defaults and parameterized impl headers verbatim.
func xarStT11CmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		xarHasAll(
			cmpSrc,
			"(trait (Ord a) :super (Eq a)",
			"(trait (Pretty a) :super ((Eq a) (Show a))",
			"  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))",
			"twice ((x a)) -> str (cat (shw x) (shw x))))",
			"(impl ((a Eq)) (Eq (list a))",
			"(impl ((a Eq) (b Eq)) (Eq (pair a b))",
			"(def keep ((k number)) -> number k)",
		),
		func() any {
			return xarHasAll(
				cmpAst,
				"(trait (ord a) :super (eq a)",
				"(trait (pretty a) :super ((eq a) (show a))",
				"(impl ((a eq)) (eq (list a))",
				"(def bump ((n int)) -> int",
			)
		},
	)
}

// Render one source to a target, returning only the output text.
// local
func xarStT11R(src any, lang string) any {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return ""
	} else {
		return xarStMRs(src, alTail(pres), lang, nil)
	}
}

// Run the executable fixture on Python, JavaScript, TypeScript, Erlang and C++20 (C++20's 64-bit
// view must throw on the exact 2^63-scale square that the other targets print).
// !caps: (!io !fs !exec)
func xarStT11RunCheck(td any) any {
	src := xarStT11RunSrc()
	want := "1,0,1,1,0,1,1,0,42,7,0,0,42|<7>,[P3],77,P3P3,L3,<5>55,int,f64,9223372037000250000"
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	okPy := xarStRunPy(
		td,
		"t11v2-py",
		py,
		"make_point = Point\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nprint(','.join(map(str, main())) + '|' + ','.join(strs()))",
		want,
	)
	okJs := xarStRunJs(
		td,
		"t11v2-js",
		js,
		"const makePoint=(px,py)=>new Point(px,py), pointPx=p=>p.px, pointPy=p=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
		want,
	)
	okTs := xarStRunTs(
		td,
		"t11v2-ts",
		ts,
		"const makePoint=(px:bigint,py:bigint):Point=>({px,py}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
		want,
	)
	okErl1 := xarStRunErl(td, "t11v2-erl1", erl, "alien_mod:main()", "[1,0,1,1,0,1,1,0,42,7,0,0,42]")
	okErl2 := xarStRunErl(
		td,
		"t11v2-erl2",
		erl,
		"alien_mod:strs()",
		"[\"<7>\",\"[P3]\",\"77\",\"P3P3\",\"L3\",\"<5>55\",\"int\",\"f64\",\"9223372037000250000\"]",
	)
	okCpp := xarStRunCppOne(
		td,
		"t11v2_run",
		cpp,
		alCat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"|\"; try { (void)strs(); std::cout << \"wrapped\"; } catch (const std::overflow_error&) { std::cout << \"overflow\"; } std::cout << \"\\n\"; return 0; }"),
		"1,0,1,1,0,1,1,0,42,7,0,0,42|overflow",
	)
	txt := alAnd(
		xarStT11PyOk(py),
		func() any {
			return alAnd(
				xarStT11JsOk(js),
				func() any {
					return alAnd(xarStT11TsOk(ts), func() any { return xarStT11ErlOk(erl) })
				},
			)
		},
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okErl1,
								func() any {
									return alAnd(okErl2, func() any { return alAnd(okCpp, func() any { return txt }) })
								},
							)
						},
					)
				},
			)
		},
	)
	return []any{
		ok,
		alCat("run:", xarStMFlags(
			"py"(okPy),
			"js"(okJs),
			"ts"(okTs),
			"erl"(alAnd(okErl1, func() any { return okErl2 })),
			"cpp"(okCpp),
			"txt"(txt),
		)),
	}
}

// Compile and run the typed fixture's Rust and C++20 views (every signature called; overflow and
// mixed arithmetic caught) and `go build` + `go vet` its Go view.
// !caps: (!io !fs !exec)
func xarStT11TypedCheck(td any) any {
	src := xarStT11TypedSrc()
	want := "1147|1000001|42\noverflow|mixed"
	rs := xarStT11R(src, "rust")
	go_ := xarStT11R(src, "go")
	cpp := xarStT11R(src, "cpp")
	okRs := xarStRunRust(td, "t11v2_typed", rs, xarStT11RsTail(), want)
	okGo := xarStGoBuild(td, "t11v2typed", go_)
	okCpp := xarStRunCppOne(td, "t11v2_typed_cpp", cpp, xarStT11CppTail(), want)
	txt := alAnd(
		xarStT11RsOk(rs),
		func() any {
			return alAnd(xarStT11GoOk(go_), func() any { return xarStT11CppOk(cpp) })
		},
	)
	ok := alAnd(
		okRs,
		func() any {
			return alAnd(okGo, func() any { return alAnd(okCpp, func() any { return txt }) })
		},
	)
	return []any{
		ok,
		alCat(" typed:", xarStMFlags(
			"rs"(okRs),
			"go"(okGo),
			"cpp"(okCpp),
			"rs-c"(xarStT11RsOk(rs)),
			"go-c"(xarStT11GoOk(go_)),
			"cpp-c"(xarStT11CppOk(cpp)),
		)),
	}
}

// Run the module-scoped fixture on Python, JavaScript, Erlang and C++20 (`18`), `go build` its Go
// view, and check that the TypeScript view homes the shared default beside the module's impls.
// !caps: (!io !fs !exec)
func xarStT11ModCheck(td any) any {
	src := xarStT11ModSrc()
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	go_ := xarStT11R(src, "go")
	okPy := xarStRunPy(td, "t11v2-mod-py", py, "print(main())", "18")
	okJs := xarStRunJs(td, "t11v2-mod-js", js, "console.log(String(main()));", "18")
	okErl := xarStRunErl(td, "t11v2-mod-erl", erl, "alien_mod:main()", "18")
	okCpp := xarStRunCppOne(
		td,
		"t11v2_mod_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << main_() << \"\\n\"; return 0; }",
		"18",
	)
	okGo := xarStGoBuild(td, "t11v2mod", go_)
	okTs := xarStMChk(
		ts,
		_has(
			"export namespace m1 {",
			"    return ordDefaultLe(x, y);",
			"  function ordDefaultLe<A extends Ord>(x: A, y: A): boolean {",
			"export namespace m2 {",
			"  export const AreaDefaults = { dblArea: areaDefaultDblArea } as const;",
		),
		_no("m1.ordDefaultLe"),
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okErl,
						func() any {
							return alAnd(okCpp, func() any { return alAnd(okGo, func() any { return okTs }) })
						},
					)
				},
			)
		},
	)
	return []any{
		ok,
		alCat(" mod:", xarStMFlags("py"(okPy), "js"(okJs), "erl"(okErl), "cpp"(okCpp), "go"(okGo), "ts-c"(okTs))),
	}
}

// Check that every synthesized name steps around the user's declarations in all 7 targets (fresh
// `AlienInt2`, `AlInt2`, `OrdDefaults2`, `Ord_i642`, `ord-default-le2`), running or compiling each
// view, that `--annotate` shows user source only, and that names merely mentioned in a string or
// comment emit no alias, helper or import.
// !caps: (!io !fs !exec)
func xarStT11ColCheck(td any) any {
	src := xarStT11ColSrc()
	forms := alTail(xarParseLisp(src))
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	go_ := xarStT11R(src, "go")
	rs := xarStT11R(src, "rust")
	pyAnn := xarStMRs(src, forms, "py", true)
	okPy := xarStRunPy(td, "t11v2-col-py", py, "print(str(main()) + ' ' + str(fmt1()))", "2 1")
	okJs := xarStRunJs(td, "t11v2-col-js", js, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1")
	okTs := xarStRunTs(td, "t11v2-col-ts", ts, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1")
	okErl := xarStRunErl(td, "t11v2-col-erl", erl, "{alien_mod:main(), alien_mod:fmt1()}", "{2,1}")
	okCpp := xarStRunCppOne(
		td,
		"t11v2_col_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << main_() << \" \" << fmt1() << \"\\n\"; return 0; }",
		"2 1",
	)
	okGo := xarStGoBuild(td, "t11v2col", go_)
	okRs := func() any {
		ok, _ := xarStMVal(td, "t11v2_col.rs", rs, "rust")
		return ok
	}()
	txt := alAnd(
		xarHasAll(
			rs,
			"pub type AlienInt2 = i128;",
			"pub enum AlienNum2 {",
			"pub struct AlienInt {",
			"        (\"AlienSelfTy fn foo<T>(x)\").to_string()",
			"        (\"fn bar<U>(y)\").to_string()",
			"impl Fmt for AlienInt2 {",
		),
		func() any {
			return alAnd(
				xarHasAll(
					go_,
					"type AlInt2 = int64",
					"type OrdDefaults2[A any] struct{}",
					"func bump(n AlInt2) AlInt2 {",
				),
				func() any {
					return alAnd(
						xarHasAll(cpp, "using AlInt2 = int64_t;", "struct AlInt {"),
						func() any {
							return alAnd(
								xarHasAll(
									ts,
									"export const OrdDefaults2 = { le: ordDefaultLe2 } as const;",
									"const Ord_i642: Ord<bigint> = {",
								),
								func() any {
									return alAnd(
										xarHasAll(
											py,
											"class Ord_i642:",
											"def ord_default_le2[A: Ord](x: A, y: A) -> bool:",
											"def ord_default_le(x: int, y: int) -> bool:",
										),
										func() any {
											return xarHasAll(erl, "ord_default_le2(X, Y) ->", "ord_default_le(X, Y) ->")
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
	m1src := alCat(";; *big.Int AlienInt AlienNum AlInt\n", "(def s () -> str \"*big.Int AlienInt AlienNum AlInt al_int_add( alIntAdd( al_num_add(\")\n")
	m1 := alAnd(
		xarStMHasNone(
			xarStT11R(m1src, "rust"),
			"pub type AlienInt",
			"pub enum AlienNum",
			"pub fn al_int_add",
		),
		func() any {
			return alAnd(
				xarStMHasNone(xarStT11R(m1src, "cpp"), "using AlInt", "inline AlInt al_int_add"),
				func() any {
					return alAnd(
						xarStMHasNone(xarStT11R(m1src, "go"), "type AlInt", "math/big", "func alIntAdd"),
						func() any {
							return xarStMHasNone(xarStT11R(m1src, "py"), "def al_num_add")
						},
					)
				},
			)
		},
	)
	ann := xarStMChk(
		pyAnn,
		_has(
			"# Alien: (def bump ((n int)) -> int (+ n 1))",
			"# Alien: (impl (ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))",
		),
		_no("Alien: (def- ", ":alien", "al-int"),
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okErl,
								func() any {
									return alAnd(
										okCpp,
										func() any {
											return alAnd(
												okGo,
												func() any {
													return alAnd(
														okRs,
														func() any {
															return alAnd(txt, func() any { return alAnd(ann, func() any { return m1 }) })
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
				},
			)
		},
	)
	return []any{
		ok,
		alCat(" col:", xarStMFlags(
			"py"(okPy),
			"js"(okJs),
			"ts"(okTs),
			"erl"(okErl),
			"cpp"(okCpp),
			"go"(okGo),
			"rs"(okRs),
			"txt"(txt),
			"ann"(ann),
			"ast-only"(m1),
		)),
	}
}

// Self-test case 46 (check 50): Wave-T11 exact numerics (`int`, `num`, `number`), `:super`
// supertraits (single, multiple, 3-deep), default trait methods inherited and overridden (`def` and
// `defun`), and parameterized impls (list, nested list, pair) across all 8 targets. Executable
// views run to identical values under python3, node, Node TS stripping, erl and g++ -std=c++20;
// the typed Rust view is compiled and run with every signature called, the Go views pass `go build`
// and `go vet`, int overflow and int/f64 mixing fail loudly, module-scoped traits and name collisions
// are rendered correctly, and both compact paths round-trip.
// !caps: (!io !fs !exec)
func xarStT11IntNumTraitsV2(td any) any {
	r1 := xarStT11RunCheck(td)
	r2 := xarStT11TypedCheck(td)
	r3 := xarStT11ModCheck(td)
	r4 := xarStT11ColCheck(td)
	src := xarStT11RunSrc()
	forms := alTail(xarParseLisp(src))
	cmpOk := xarStMRenderSrc(src, forms, cmpSrc(_cmpSrc)(cmpAst(_cmp)), xarStT11CmpOk(cmpSrc, cmpAst))
	ok := alAnd(
		alAt(r1, 0),
		func() any {
			return alAnd(
				alAt(r2, 0),
				func() any {
					return alAnd(alAt(r3, 0), func() any { return alAnd(alAt(r4, 0), func() any { return cmpOk }) })
				},
			)
		},
	)
	return xarStReport(
		"t11-int-num-traits-v2",
		ok,
		func() any { if alTruthy(ok) { return "int/num/number, :super (single, multiple, 3-deep), def+defun defaults inherited/overridden, list/nested/pair parameterized impls: py/js/ts/erl/c++20 run=1,0,1,1,0,1,1,0,42,7,0,0,42|..., rust+c++20 typed run=1147|1000001|42 with overflow|mixed caught, go build+vet, modules, name collisions, annotate and compact ok" }; return alCat(alAt(r1, 1), alAt(r2, 1), alAt(r3, 1), alAt(r4, 1), " cmp=", func() any { if alTruthy(cmpOk) { return "t" }; return "nil" }()) }(),
	)
}

// Wave-T11 review fixture [Tools-C1]: two modules each declaring a same-name defaulting trait
// (`Ord`, whose `le` default returns a different constant) and a same-labelled impl target
// (`Point`, whose `Shape` impls carry different method sets), the two shapes a trait table keyed by
// bare trait name bound to the wrong module.
func xarStT11FixScopeSrc() any {
	return alCat("(module ma\n", "  (struct Point (px i64))\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64)\n", "    (def le ((x a) (y a)) -> i64 111))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n", "  (trait (Shape a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl ((x a)) -> i64 (* 2 (area x))))\n", "  (impl (Shape Point) (def area ((x Point)) -> i64 7))\n", "  (def run () -> i64 (le 1 2)))\n", "(module mb\n", "  (struct Point (px i64))\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64)\n", "    (def le ((x a) (y a)) -> i64 999))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n", "  (trait (Shape a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl ((x a)) -> i64 (* 3 (area x)))\n", "    (def trip ((x a)) -> i64 (* 30 (area x))))\n", "  (impl (Shape Point) (def area ((x Point)) -> i64 5))\n", "  (def run () -> i64 (le 1 2)))\n", "(def main () -> i64 (ma/run))\n", "(def main2 () -> i64 (mb/run))\n")
}

// Assert every code target binds each module's impl to that module's own default and leaves `ma`'s
// same-labelled `Point` impl without `mb`'s extra `trip` method.
// local
func xarStT11FixScopeText(py any, js any, ts any, go_ any, rs any, erl any, cpp any) bool {
	return (alTruthy(xarStMChk(
			py,
			_has(
				"def ma__ord_default_le[A: Ma__Ord](x: A, y: A) -> int:\n    return 111",
				"def mb__ord_default_le[A: Mb__Ord](x: A, y: A) -> int:\n    return 999",
				"def ma__ord_i64_le(x: int, y: int) -> int:\n    return ma__ord_default_le(x, y)",
				"def mb__ord_i64_le(x: int, y: int) -> int:\n    return mb__ord_default_le(x, y)",
			),
			_no("ma__shape_default_trip", "ma__shape_point_trip", "ma__ord_default_le2"),
		)) &&
		alTruthy(xarStMChk(
			js,
			_has(
				"function ma__ordDefaultLe(x, y) {\n  return 111n;",
				"function mb__ordDefaultLe(x, y) {\n  return 999n;",
				"const Ma__ShapeDefaults = Object.freeze({ dbl: ma__shapeDefaultDbl });",
				"const Mb__ShapeDefaults = Object.freeze({ dbl: mb__shapeDefaultDbl, trip: mb__shapeDefaultTrip });",
			),
			_no("ma__shapeDefaultTrip", "ma__shapePointTrip"),
		)) &&
		alTruthy(xarStMChk(
			ts,
			_has(
				"export namespace ma {",
				"export namespace mb {",
				"  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 111n;",
				"  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 999n;",
				"  export const ShapeDefaults = { dbl: shapeDefaultDbl } as const;",
				"  export const ShapeDefaults = { dbl: shapeDefaultDbl, trip: shapeDefaultTrip } as const;",
			),
			_no("ma.ordDefaultLe", "mb.ordDefaultLe"),
		)) &&
		alTruthy(xarStMChk(
			go_,
			_has(
				"func ma__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 111",
				"func mb__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 999",
				"func (Ma__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn ma__ordDefaultLe(x, y)",
				"func (Mb__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn mb__ordDefaultLe(x, y)",
				"\tMa__ShapeDefaults[Ma__Point]",
				"\tMb__ShapeDefaults[Mb__Point]",
			),
			_no("func (Ma__ShapeDefaults[A]) trip(", "ma__shapeDefaultTrip"),
		)) &&
		alTruthy(xarStMChk(
			rs,
			_has(
				"pub mod ma {",
				"pub mod mb {",
				"        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            111",
				"        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            999",
				"            (2 * Self::area(x.clone()))",
				"            (3 * Self::area(x.clone()))",
			),
			_no("ma::ord_default_le"),
		)) &&
		alTruthy(xarStMChk(
			erl,
			_has(
				"ma__ord_default_le(X, Y) ->\n    111.",
				"mb__ord_default_le(X, Y) ->\n    999.",
				"ma__ord_i64_le(X, Y) ->\n    ma__ord_default_le(X, Y).",
				"mb__ord_i64_le(X, Y) ->\n    mb__ord_default_le(X, Y).",
			),
			_no("ma__shape_default_trip", "ma__shape_point_trip"),
		)) &&
		alTruthy(xarStMChk(
			cpp,
			_has(
				"namespace ma {",
				"namespace mb {",
				"[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{111};",
				"[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{999};",
				"[[nodiscard]] int64_t shape_default_trip(A x);",
			),
			_no("}  // namespace ma\n\nnamespace mb {\n\n[[nodiscard]] int64_t trip(Point x);\n[[nodiscard]] int64_t quad("),
		)))
}

// Self-test case 47 (check 50): Wave-T11 adversarial review finding Tools-C1. Two modules declaring
// same-name traits and same-labelled impl targets must bind each module to its own default and its
// own method set across all 7 code targets; Python, JavaScript, Erlang and C++20 run `111,999` and
// the Go and Rust views build.
// !caps: (!io !fs !exec)
func xarStT11FixModTraitScope(td any) any {
	src := xarStT11FixScopeSrc()
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	go_ := xarStT11R(src, "go")
	rs := xarStT11R(src, "rust")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	okPy := xarStRunPy(td, "t11fix-scope-py", py, "print(str(main()) + ',' + str(main2()))", "111,999")
	okJs := xarStRunJs(
		td,
		"t11fix-scope-js",
		js,
		"console.log(String(main()) + ',' + String(main2()));",
		"111,999",
	)
	okErl := xarStRunErl(td, "t11fix-scope-erl", erl, "{alien_mod:main(), alien_mod:main2()}", "{111,999}")
	okCpp := xarStRunCppOne(
		td,
		"t11fix_scope_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << main_() << \",\" << main2() << \"\\n\"; return 0; }",
		"111,999",
	)
	okGo := xarStGoBuild(td, "t11fixscope", go_)
	okRs := func() any {
		ok, _ := xarStMVal(td, "t11fix_scope.rs", rs, "rust")
		return ok
	}()
	txt := xarStT11FixScopeText(py, js, ts, go_, rs, erl, cpp)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okErl,
						func() any {
							return alAnd(
								okCpp,
								func() any {
									return alAnd(okGo, func() any { return alAnd(okRs, func() any { return txt }) })
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStReport(
		"t11-fix-mod-trait-scope",
		ok,
		func() any {
			if alTruthy(ok) {
				return "same-name module traits and same-labelled impl targets bind per module across py/js/ts/go/rust/erl/c++20: py/js/erl/c++20 run=111,999, go build+vet, rustc ok"
			} else {
				return alCat("scope:", xarStMFlags(
					"py"(okPy),
					"js"(okJs),
					"erl"(okErl),
					"cpp"(okCpp),
					"go"(okGo),
					"rs"(okRs),
					"txt"(txt),
				))
			}
		}(),
	)
}

// Wave-T11 review fixture [Tools-H6]: a trait default method whose body is an `(or ...)` over
// non-boolean-headed calls, plus a parameterized impl body doing the same, the shapes whose Go view
// returned the `any`-typed `alOr` thunk from a `bool` function and whose Rust view called `al_or`
// with no helper defined.
func xarStT11FixOrSrc() any {
	return alCat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def le ((x a) (y a)) -> bool (or (eqv x y) (< (cmp x y) 0))))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "(def same ((p i64) (q i64)) -> bool (= p q))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (or (same 7 7) (same 1 2))))\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def drive () -> i64 (+ (b2i (le 1 2)) (* 10 (b2i (le 2 2))) (* 100 (b2i (le 3 2)))))\n")
}

// Self-test case 48 (check 51): Wave-T11 adversarial review finding Tools-H6. A trait default and a
// parameterized impl whose bodies are `(or ...)` over non-boolean-headed calls must compile on every
// target: Go returns a native `bool` (never the `any`-typed `alOr` thunk) and the Rust preamble
// defines the `al_or` its default-method and parameterized-impl bodies call.
// !caps: (!io !fs !exec)
func xarStT11FixOrDefaults(td any) any {
	src := xarStT11FixOrSrc()
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	go_ := xarStT11R(src, "go")
	rs := xarStT11R(src, "rust")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	okPy := xarStRunPy(td, "t11fix-or-py", py, "print(drive())", "11")
	okJs := xarStRunJs(td, "t11fix-or-js", js, "console.log(String(drive()));", "11")
	okTs := xarStRunTs(td, "t11fix-or-ts", ts, "console.log(String(drive()));", "11")
	okErl := xarStRunErl(td, "t11fix-or-erl", erl, "alien_mod:drive()", "11")
	okCpp := xarStRunCppOne(
		td,
		"t11fix_or_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << drive() << \"\\n\"; return 0; }",
		"11",
	)
	okGo := xarStGoBuild(td, "t11fixor", go_)
	okRs := xarStRunRust(td, "t11fix_or", rs, "fn main() { println!(\"{}\", drive()); }\n", "11")
	txt := alAnd(
		xarStMChk(
			go_,
			_has(
				"func ordDefaultLe[A any](x A, y A) bool {\n\treturn (alTruthy(eqv(x, y)) || (cmp(x, y) < 0))",
				"func eqListAEqv[A any](x []A, y []A) bool {\n\treturn (alTruthy(same(7, 7)) || alTruthy(same(1, 2)))",
			),
			_no("alOr(", "alAnd("),
		),
		func() any {
			return alAnd(
				xarStMChk(
					rs,
					_has(
						"fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } }",
						"pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; }",
						"        al_or(Self::eqv(x.clone(), y.clone()), || (Self::cmp(x.clone(), y.clone()) < 0))",
						"        al_or(same(7, 7), || same(1, 2))",
					),
					_no("pub fn al_or"),
				),
				func() any {
					return alAnd(
						xarStMChk(
							py,
							_has(
								"def al_or(a, b): return a if al_truthy(a) else b()",
								"    return al_or(eqv(x, y), lambda: al_bool((cmp(x, y) < 0)))",
								"    return al_or(same(7, 7), lambda: same(1, 2))",
							),
							_no(":alien"),
						),
						func() any {
							return alAnd(
								xarStMChk(
									js,
									_has(
										"const al_or = (a, b) => (al_truthy(a) ? a : b());",
										"  return al_or(same(7n, 7n), () => same(1n, 2n));",
									),
									_no(":alien"),
								),
								func() any {
									return alAnd(
										xarStMChk(
											ts,
											_has(
												"const al_or = (a: any, b: any) => (al_truthy(a) ? a : b());",
												"  return al_or(same(7n, 7n), () => same(1n, 2n));",
											),
											_no(":alien"),
										),
										func() any {
											return alAnd(
												xarStMChk(erl, _has("ord_default_le(X, Y) ->\n    case eqv(X, Y) of"), _no(":alien")),
												func() any {
													return xarStMChk(
														cpp,
														_has("[[nodiscard]] bool ord_default_le(A x, A y) {\n  return (al_truthy(eqv(x, y)) || (cmp(x, y) < int64_t{0}));"),
														_no(":alien"),
													)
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
		},
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okErl,
								func() any {
									return alAnd(
										okCpp,
										func() any {
											return alAnd(okGo, func() any { return alAnd(okRs, func() any { return txt }) })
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
	return xarStReport(
		"t11-fix-or-defaults",
		ok,
		func() any {
			if alTruthy(ok) {
				return "trait default and parameterized impl bodies using (or ...) compile and run on all 7 targets: py/js/ts/erl/c++20/rust run=11, go build+vet with native bool ||, rust preamble defines al_or"
			} else {
				return alCat("or:", xarStMFlags(
					"py"(okPy),
					"js"(okJs),
					"ts"(okTs),
					"erl"(okErl),
					"cpp"(okCpp),
					"go"(okGo),
					"rs"(okRs),
					"txt"(txt),
				))
			}
		}(),
	)
}

// Wave-T12 executable fixture: a closed singleton-symbol union with an exhaustive bare-key `case`,
// a length-indexed `(f64-vec N)` kernel, and refinement aliases on parameters, struct fields and a
// `data` variant field, all exercised by `run`, `tag` and `dot-ok`.
func xarStT12Src() any {
	return alCat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type PrivPort (Port p (<= p 1023)))\n", "(type Even (i64 n (>= n 0) (= (mod n 2) 0)))\n", "(type NonEmptyStr (str s (> (len s) 0)))\n", "(type Method (or 'get 'post 'put 'delete))\n", "(type Status 'ok)\n", "(struct Endpoint (host NonEmptyStr) (port Port))\n", "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data Reply (Done (st Status) (num (i64 c (>= c 100)))) (Fail (msg NonEmptyStr)))\n", "(def code ((m Method)) -> i64\n", "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n", "(def tag ((s Status)) -> i64 (case s ((ok) 1) (else 0)))\n", "(def cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n", "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64\n", "  (f64+ (f64* (f64-vec-ref a 0) (f64-vec-ref b 0)) (f64* (f64-vec-ref a 1) (f64-vec-ref b 1))))\n", "(def (dot-ok N) ((a (f64-vec N)) (b (f64-vec N))) -> i64\n", "  (if (f64= (dot a b) 7.0) 1 0))\n", "(def ep-port ((e Endpoint)) -> Port (Endpoint-port e))\n", "(def hi-of ((iv Interval)) -> i64 (Interval-hi iv))\n", "(def drive ((e Endpoint) (iv Interval)) -> i64\n", "  (+ (+ (code 'get) (code 'delete)) (+ (ep-port e) (hi-of iv))))\n", "(def run ((h NonEmptyStr)) -> i64 (drive (make-Endpoint h 8080) (make-Interval 3 10)))\n")
}

// Wave-T12 fixture for the Go view, whose `at` helper and struct field readers are untyped: the
// same three features live in the signatures, with bodies `go build` and `go vet` accept, and
// `(pick T N)` proves only the length variable is erased from a target's generic parameter list.
func xarStT12GoSrc() any {
	return alCat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type NonEmptyStr (str s (> (len s) 0)))\n", "(type Method (or 'get 'post 'put 'delete))\n", "(type Status 'ok)\n", "(struct Endpoint (host NonEmptyStr) (port Port))\n", "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n", "(def code ((m Method)) -> i64\n", "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n", "(def tag ((s Status)) -> i64 (case s ((ok) 1) (else 0)))\n", "(def cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n", "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> (f64-vec N) a)\n", "(def (pick T N) ((xs (vec T N))) -> (vec T N) xs)\n", "(def mk-ep () -> Endpoint (make-Endpoint \"h\" 8080))\n", "(def mk-iv () -> Interval (make-Interval 3 10))\n", "(def drive2 () -> i64 (+ (code 'get) (tag 'ok)))\n")
}

// Rust driver for the Wave-T12 fixture: the Rust view ships no prelude, so the harness supplies the
// symbol type and the struct field readers it calls, then prints every result.
func xarStT12RsTail() any {
	return alCat("#[derive(Clone, PartialEq, Eq, Debug)]\n", "pub struct Symbol(String);\n", "fn sym(s: &str) -> Symbol { Symbol(s.to_string()) }\n", "fn endpoint_port(e: Endpoint) -> Port { e.port }\n", "fn interval_hi(i: Interval) -> i64 { i.hi }\n", "fn main() {\n", "    println!(\"{}|{}|{}\", run(\"h\".to_string()), tag(sym(\"ok\")), dot_ok(vec![1.5, 2.0], vec![4.0, 0.5]));\n", "}\n")
}

// C++20 driver for the Wave-T12 fixture.
func xarStT12CppTail() any {
	return alCat("#include <iostream>\n", "int main() {\n", "  std::cout << run(\"h\") << \"|\" << tag(al_sym(\"ok\")) << \"|\" << dot_ok({1.5, 2.0}, {4.0, 0.5}) << \"\\n\";\n", "  return 0;\n", "}\n")
}

// Assert the Python view: `Literal` and `Annotated` imports, singleton unions as `Literal[...]`,
// refinements as `Annotated` tags (chained alias included), and a length variable that annotates
// the vector without ever becoming a PEP 695 type parameter.
func xarStT12PyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"from typing import Annotated",
			"from typing import Literal",
			"type Port = Annotated[int, \"refine p: (and (>= p 1) (<= p 65535))\"]",
			"type PrivPort = Annotated[Port, \"refine p: (<= p 1023)\"]",
			"type Even = Annotated[int, \"refine n: (>= n 0), (= (mod n 2) 0)\"]",
			"type Method = Literal[\"get\", \"post\", \"put\", \"delete\"]",
			"type Status = Literal[\"ok\"]",
			"    hi: Annotated[int, \"refine h: (>= h 0)\"]",
			"def dot(a: Annotated[list[float], \"N\"], b: Annotated[list[float], \"N\"]) -> float:",
			"def cells(c: Annotated[list[float], 4]) -> Annotated[list[float], 4]:",
		),
		_no("def dot[N]", "def dot_ok[N]"),
	)
}

// Assert the JavaScript view: singleton unions as JSDoc literal unions, and no block comment inside
// a JSDoc type (a nested `*/` would close the doc comment and break the file).
func xarStT12JsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			"/** @typedef {(\"get\" | \"post\" | \"put\" | \"delete\")} Method */",
			"/** @typedef {\"ok\"} Status */",
			"/** @typedef {bigint} Port */",
			"/** @param {Float64Array} a @param {Float64Array} b @returns {number} */",
		),
		_no("refine ", "len=", "@template N"),
	)
}

// Assert the TypeScript view: literal-union singleton types, refinement block comments on aliases
// and fields, `/* len=N */` on the packed vectors, and no erased length type parameter.
func xarStT12TsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export type Method = \"get\" | \"post\" | \"put\" | \"delete\";",
			"export type Status = \"ok\";",
			"export type Port = bigint /* refine p: (and (>= p 1) (<= p 65535)) */;",
			"export type PrivPort = Port /* refine p: (<= p 1023) */;",
			"readonly hi: bigint /* refine h: (>= h 0) */;",
			"export function dot(a: Float64Array /* len=N */, b: Float64Array /* len=N */): number {",
			"export function cells(c: Float64Array /* len=4 */): Float64Array /* len=4 */ {",
		),
		_no("export function dot<N>", "export function dotOk<N>"),
	)
}

// Assert the Rust view: `Symbol` plus the closed member list for singleton unions, refinement
// comments on aliases, struct and ADT fields, the literal-length array path preserved beside the
// symbolic `Vec<f64> /* len=N */` one, and a diverging arm closing the exhaustive `case`.
func xarStT12RsOk(rs any) any {
	return xarStMChk(
		rs,
		_has(
			"pub type Method = Symbol /* 'get | 'post | 'put | 'delete */;",
			"pub type Status = Symbol /* 'ok */;",
			"pub type Port = i64 /* refine p: (and (>= p 1) (<= p 65535)) */;",
			"pub hi: i64 /* refine h: (>= h 0) */,",
			"    Done(Status, i64 /* refine c: (>= c 100) */),",
			"pub fn dot(a: Vec<f64> /* len=N */, b: Vec<f64> /* len=N */) -> f64 {",
			"pub fn cells(c: [f64; 4]) -> [f64; 4] {",
			"        unreachable!(\"non-exhaustive case\")",
		),
		_no("pub fn dot<N>", "pub fn dot_ok<N>"),
	)
}

// Assert the Go view: `AlSym` plus the member comment for singleton unions, refinement comments,
// `/* len=N */` on both the parameter and the return type, and `(pick T N)` keeping `T` as a Go
// type parameter while the length variable is gone.
func xarStT12GoOk(go_ any) any {
	return xarStMChk(
		go_,
		_has(
			"type Method = AlSym /* 'get | 'post | 'put | 'delete */",
			"type Status = AlSym /* 'ok */",
			"type Port = int64 /* refine p: (and (>= p 1) (<= p 65535)) */",
			"\tHi int64 /* refine h: (>= h 0) */",
			"func dot(a []float64 /* len=N */, b []float64 /* len=N */) []float64 /* len=N */ {",
			"func pick[T any](xs []T /* len=N */) []T /* len=N */ {",
			"\tcase alSym(\"get\"):",
		),
		_no("func dot[N any]", "func pick[T any, N any]"),
	)
}

// Assert the Erlang view: atom unions carry singletons natively, a refinement alias states its
// predicate on its own `%` line (Erlang has no block comment), and the `case` is a native one.
func xarStT12ErlOk(erl any) any {
	return xarStMChk(
		erl,
		_has(
			"%% -type method() :: get | post | put | delete.",
			"%% -type status() :: ok.",
			"% refine p: (and (>= p 1) (<= p 65535))\n%% -type port() :: integer().",
			"% refine p: (<= p 1023)\n%% -type privport() :: port().",
			"% refine n: (>= n 0), (= (mod n 2) 0)\n%% -type even() :: integer().",
			"        get -> 200;",
		),
		_no("/*", "*/"),
	)
}

// Assert the C++20 view: `AlSym` singleton unions, refinement comments on aliases, struct fields and
// parameters, and `/* len=N */` beside the literal-length vectors.
func xarStT12CppOk(cpp any) any {
	return xarStMChk(
		cpp,
		_has(
			"using Method = AlSym /* 'get | 'post | 'put | 'delete */;",
			"using Status = AlSym /* 'ok */;",
			"using Port = int64_t /* refine p: (and (>= p 1) (<= p 65535)) */;",
			"  int64_t /* refine h: (>= h 0) */ hi;",
			"[[nodiscard]] double dot(std::vector<double> /* len=N */ a, std::vector<double> /* len=N */ b) {",
			"[[nodiscard]] std::vector<double> /* len=4 */ cells(std::vector<double> /* len=4 */ c) {",
		),
		_no("template <typename N", "typename N = AlVal"),
	)
}

// Assert that both compact paths keep every Wave-T12 spelling verbatim: quoted singletons, the
// symbolic vector length and the refinement binder with its predicates.
func xarStT12CmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		xarHasAll(
			cmpSrc,
			"(type Port (i64 p (and (>= p 1) (<= p 65535))))",
			"(type PrivPort (Port p (<= p 1023)))",
			"(type Even (i64 n (>= n 0) (= (mod n 2) 0)))",
			"(type Method (or 'get 'post 'put 'delete))",
			"(type Status 'ok)",
			"(struct Interval (lo i64) (hi (i64 h (>= h 0))))",
			"(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64",
		),
		func() any {
			return xarHasAll(
				cmpAst,
				"(type port (i64 p (and (>= p 1) (<= p 65535))))",
				"(type method (or 'get 'post 'put 'delete))",
				"(type status 'ok)",
				"(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64",
			)
		},
	)
}

// Run the Wave-T12 fixture on Python, JavaScript, TypeScript, Erlang, C++20 and Rust: every view
// must answer `8494|1|1` (the exhaustive singleton dispatch, the refined struct field, and the
// length-indexed kernel) with no toolchain skipped.
// !caps: (!io !fs !exec)
func xarStT12RunCheck(td any) any {
	src := xarStT12Src()
	want := "8494|1|1"
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	rs := xarStT11R(src, "rust")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	shimPy := alCat("make_endpoint = Endpoint\nmake_interval = Interval\n", "endpoint_port = lambda e: e.port\ninterval_hi = lambda i: i.hi\n", "print(str(run(\"h\")) + \"|\" + str(tag(sym(\"ok\"))) + \"|\" + str(dot_ok([1.5, 2.0], [4.0, 0.5])))")
	shimJs := alCat("const makeEndpoint = (h, p) => new Endpoint(h, p), makeInterval = (a, b) => new Interval(a, b);\n", "const endpointPort = (e) => e.port, intervalHi = (i) => i.hi;\n", "console.log(String(run(\"h\")) + \"|\" + String(tag(sym(\"ok\"))) + \"|\" + String(dotOk(new Float64Array([1.5, 2.0]), new Float64Array([4.0, 0.5]))));")
	shimTs := alCat("const makeEndpoint = (h: NonEmptyStr, p: Port): Endpoint => ({ host: h, port: p }), makeInterval = (a: bigint, b: bigint): Interval => ({ lo: a, hi: b });\n", "const endpointPort = (e: Endpoint) => e.port, intervalHi = (i: Interval) => i.hi;\n", "console.log(String(run(\"h\")) + \"|\" + String(tag(sym(\"ok\"))) + \"|\" + String(dotOk(new Float64Array([1.5, 2.0]), new Float64Array([4.0, 0.5]))));")
	okPy := xarStRunPy(td, "t12-py", py, shimPy, want)
	okJs := xarStRunJs(td, "t12-js", js, shimJs, want)
	okTs := xarStRunTs(td, "t12-ts", ts, shimTs, want)
	okErl := xarStRunErl(
		td,
		"t12-erl",
		erl,
		"{alien_mod:run(\"h\"), alien_mod:tag(ok), alien_mod:dot_ok([1.5, 2.0], [4.0, 0.5])}",
		"{8494,1,1}",
	)
	okCpp := xarStRunCppOne(td, "t12_cpp", cpp, xarStT12CppTail(), want)
	okRs := xarStRunRust(td, "t12_rust", rs, xarStT12RsTail(), want)
	txt := alAnd(
		xarStT12PyOk(py),
		func() any {
			return alAnd(
				xarStT12JsOk(js),
				func() any {
					return alAnd(
						xarStT12TsOk(ts),
						func() any {
							return alAnd(
								xarStT12RsOk(rs),
								func() any {
									return alAnd(xarStT12ErlOk(erl), func() any { return xarStT12CppOk(cpp) })
								},
							)
						},
					)
				},
			)
		},
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okErl,
								func() any {
									return alAnd(okCpp, func() any { return alAnd(okRs, func() any { return txt }) })
								},
							)
						},
					)
				},
			)
		},
	)
	return []any{
		ok,
		alCat("run:", xarStMFlags(
			"py"(okPy),
			"js"(okJs),
			"ts"(okTs),
			"erl"(okErl),
			"cpp"(okCpp),
			"rs"(okRs),
			"txt"(txt),
		)),
	}
}

// Self-test case 49 (check 53): Wave-T12 singleton symbol literal types, polymorphic length-indexed
// vectors and refinement types across all 8 targets. Six views run to `8494|1|1` under python3,
// node, Node TS stripping, erl, g++ -std=c++20 and rustc; the Go view passes `go build` and `go vet`
// with its length variable erased and its ordinary type parameter kept; both compact paths keep the
// source spelling.
// !caps: (!io !fs !exec)
func xarStT12SymVecnRefine(td any) any {
	r1 := xarStT12RunCheck(td)
	gsrc := xarStT12GoSrc()
	go_ := xarStT11R(gsrc, "go")
	okGo := xarStGoBuild(td, "t12go", go_)
	goTxt := xarStT12GoOk(go_)
	src := xarStT12Src()
	forms := alTail(xarParseLisp(src))
	cmpOk := xarStMRenderSrc(src, forms, cmpSrc(_cmpSrc)(cmpAst(_cmp)), xarStT12CmpOk(cmpSrc, cmpAst))
	ok := alAnd(
		alAt(r1, 0),
		func() any {
			return alAnd(okGo, func() any { return alAnd(goTxt, func() any { return cmpOk }) })
		},
	)
	return xarStReport(
		"t12-sym-vecn-refine",
		ok,
		func() any { if alTruthy(ok) { return "singleton symbol literal types, (f64-vec N) length variables and refinement types render on py/js/ts/rust/go/erlang/c++20/compact: six views run=8494|1|1, go build+vet with N erased and T kept, compact round-trips" }; return alCat(alAt(r1, 1), xarStMFlags("go"(okGo), "go-txt"(goTxt), "cmp"(cmpOk))) }(),
	)
}

// Create and return a `sub` directory under the case dir so a co-scheduled multi-tool suite never collides with the
// sibling case's fixture files; `[SKIP]` entries still land in the enclosing `c_<idx>/skips.log`.
// !caps: !fs
func xarStSubdir(td any, sub any) any {
	d := alCat(td, "/", sub)
	sysMkdir(d)
	return d
}

// Dispatch one numbered self-test case (1..52) in an isolated temp directory for `--st-case` worker subprocesses.
// Cases 50 and 51 also carry the multi-tool t21c and t21b borrow suites so they run in the worker pool.
// !caps: (!io !fs !exec !try)
func xarStRunOne(idx any, td any) any {
	__xar_case_k := idx
	switch __xar_case_k {
	case 1:
		return xarStSynthetic(td)
	case 2:
		return xarStEffectsPureByDefault(td)
	case 3:
		return xarStMiniAlien(td)
	case 4:
		return xarStTypedHints(td)
	case 5:
		return xarStCompact()
	case 6:
		return xarStContracts(td)
	case 7:
		return xarStAdtAndDecreases(td)
	case 8:
		return xarStSecurityFixes(td)
	case 9:
		return xarStSprint234(td)
	case 10:
		return xarStFidelity(td)
	case 11:
		return xarStCompactFidelity()
	case 12:
		return xarStModScopeAndRefinements(td)
	case 13:
		return xarStBytesCase(td)
	case 14:
		return xarStShadowing(td)
	case 15:
		return xarStFloatLiterals(td)
	case 16:
		return xarStReaderParity(td)
	case 17:
		return xarStFix3(td)
	case 18:
		return xarStThreadLast(td)
	case 19:
		return xarStJsInts(td)
	case 20:
		return xarStSymCase(td)
	case 21:
		return xarStDocblocks(td)
	case 22:
		return xarStGo(td)
	case 23:
		return xarStErl(td)
	case 24:
		return xarStR410Match(td)
	case 25:
		return xarStR411Sem(td)
	case 26:
		a := xarStRevParity(td)
		b := xarStAuditLenNan(td)
		c := xarStRenderEscInject(td)
		d := xarStRenderMalformed()
		return alAnd(
			a,
			func() any {
				return alAnd(b, func() any { return alAnd(c, func() any { return d }) })
			},
		)
	case 27:
		return xarStSol5Compact()
	case 28:
		return xarStContainersAndHelpers(td)
	case 29:
		return xarStWave2Typing(td)
	case 30:
		return xarStSol1ShebangEof(td)
	case 31:
		return xarStNeonN23N24N25(td)
	case 32:
		return xarStElseOrPatterns(td)
	case 33:
		return xarStT7TypesAllLangs(td)
	case 34:
		return xarStReadableMultiline(td)
	case 35:
		return xarStNeonR1R17(td)
	case 36:
		return xarStNeonAdv12(td)
	case 37:
		return xarStW8BugRender(td)
	case 38:
		return xarStCpp(td)
	case 39:
		return xarStT9aTypesAllLangs(td)
	case 40:
		return xarStT9aFixes(td)
	case 41:
		return xarStCppRegress(td)
	case 42:
		return xarStT9bTypesAllLangs(td)
	case 43:
		return xarStT9cTraitsAllLangs(td)
	case 44:
		return xarStW10RenderGaps(td)
	case 45:
		return xarStT10MultiImplTraits(td)
	case 46:
		return xarStT11IntNumTraitsV2(td)
	case 47:
		return xarStT11FixModTraitScope(td)
	case 48:
		return xarStT11FixOrDefaults(td)
	case 49:
		return xarStT12SymVecnRefine(td)
	case 50:
		a := xarStSwift(td)
		b := xarStT21c(xarStSubdir(td, "t21c"))
		return alAnd(a, func() any { return b })
	case 51:
		a := xarStKotlin(td)
		b := xarStT18cBorrows(xarStSubdir(td, "t18c"))
		return alAnd(a, func() any { return b })
	case 52:
		return xarStT18(td)
	default:
		return nil
	}
}

// Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
// !caps: (!actors !fs !exec !try)
func xarStWorker(parent any, selfExe any, td any) any {
	idx := recv()
	if (idx == nil) {
		return nil
	} else {
		subd := alCat(td, "/c_", alStr(idx))
		_mk := sysMkdir(subd)
		tr := xaTry(
			func() any {
				return sysExec([]any{selfExe, "--st-case", alStr(idx), subd}, "")
			},
		)
		res := func() any { if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) { return alAt(tr, 1) }; return []any{-1, "", alCat("self-test worker exception: ", alStr(alAt(tr, 1)))} }()
		send(parent, []any{alSym("ok"), self(), idx, alHead(res), alHead(alTail(res)), nth(2, res)})
		return xarStWorker(parent, selfExe, td)
	}
}

// Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
// !caps: (!actors !fs !exec !try)
func xarStSpawnWorkers(parent any, selfExe any, td any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(xarStWorker, []any{parent, selfExe, td})
		monitor(pid)
		return xarStSpawnWorkers(parent, selfExe, td, alWrap((n - 1)), alCons(pid, acc))
	}
}

// Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
// !caps: !actors
func xarStDispatchInit(pids any, jobs any, pend any, active any) any {
	if (pids == nil) {
		return alValues(jobs, pend, active)
	} else if (jobs == nil) {
		send(alHead(pids), nil)
		return xarStDispatchInit(alTail(pids), nil, pend, active)
	} else {
		send(alHead(pids), alHead(jobs))
		return xarStDispatchInit(
			alTail(pids),
			alTail(jobs),
			alWrap((pend + 1)),
			alPut(active, alHead(pids), alHead(jobs)),
		)
	}
}

// Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
// !caps: !actors
func xarStPoolLoop(rem any, pend any, alive any, rmap any, active any) any {
	if ((pend <= 0) && (alive <= 0)) {
		return rmap
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
			wpid := nth(1, msg)
			cur := alGet(active, wpid)
			nalive := alWrap((alive - 1))
			if (cur == nil) {
				return xarStPoolLoop(rem, pend, nalive, rmap, active)
			} else {
				return xarStPoolLoop(
					rem,
					alWrap((pend - 1)),
					nalive,
					alPut(rmap, cur, []any{alSym("ok"), nil, cur, -1, "", alCat("[FAIL] self-test case ", alStr(cur), " crashed")}),
					alDel(active, wpid),
				)
			}
		} else if (vecp(msg) && (alLen(msg) == 6) && alEq(alAt(msg, 0), alSym("ok"))) {
			wpid := alAt(msg, 1)
			idx := alAt(msg, 2)
			nmap := alPut(rmap, idx, msg)
			nact := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
			if (rem == nil) {
				send(wpid, nil)
				return xarStPoolLoop(nil, alWrap((pend - 1)), alive, nmap, nact)
			} else {
				send(wpid, alHead(rem))
				return xarStPoolLoop(alTail(rem), pend, alive, nmap, alPut(nact, wpid, alHead(rem)))
			}
		} else {
			return xarStPoolLoop(rem, pend, alive, rmap, active)
		}
	}
}

// Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
func xarStripNl1(s string) string {
	n := alLen(s)
	if ((n > 0) && (alAt(s, alWrap((n - 1))) == 10)) {
		return alSub(s, 0, alWrap((n - 1)))
	} else {
		return s
	}
}

// Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
// !caps: (!io !fs)
func xarStCollect(i any, n any, td any, rmap any, allOk any, nskip any) (any, any) {
	if (i > n) {
		return allOk, nskip
	} else {
		m := alGet(rmap, i)
		subd := alCat(td, "/c_", alStr(i))
		skp := xarSkipCount(subd)
		if (m == nil) {
			print(alCat("[FAIL] self-test case ", alStr(i), " missing result"))
			return xarStCollect(alWrap((i + 1)), n, td, rmap, nil, alWrap((nskip + skp)))
		} else {
			rc := alAt(m, 3)
			out := alAt(m, 4)
			err := alAt(m, 5)
			if (alLen(out) > 0) {
				print(xarStripNl1(out))
			}
			if (alLen(err) > 0) {
				print(xarStripNl1(err))
			}
			if ((!(rc == 0)) && (alLen(out) == 0) && (alLen(err) == 0)) {
				print(alCat("[FAIL] self-test case ", alStr(i), " exited rc=", alStr(rc)))
			}
			return xarStCollect(
				alWrap((i + 1)),
				n,
				td,
				rmap,
				alAnd(allOk, func() any { return (rc == 0) }),
				alWrap((nskip + skp)),
			)
		}
	}
}

// Final verdict line: `ALL PASSED` only with zero skips, `PASSED WITH N SKIP(S)` when optional tools were absent,
// else `FAILED`; skipped checks are never folded into the pass count.
func xarStVerdict(allOk any, nskip any) any {
	if (!alTruthy(allOk)) {
		return "FAILED"
	} else if (nskip == 0) {
		return "ALL PASSED"
	} else {
		return alCat("PASSED WITH ", alStr(nskip), func() any { if (nskip == 1) { return " SKIP" }; return " SKIPS" }())
	}
}

// Orchestrate all 52 `--self-test` pool cases on 6 `--st-case` workers, merge the root and per-case skip logs,
// print the summary and elapsed time, clean up the temp dir, and return exit code 0 (no failures) or 1.
// !caps: (!io !fs !exec !actors !try)
func xarRunSelfTest() any {
	td := xarMakeTempDir()
	if (td == nil) {
		xarPreflight()
		xarStReport("mktemp-dir", nil, "failed to create private temp dir")
		return 1
	} else {
		_pf := xarPreflightTd(td)
		t0 := sysTimeNs()
		argv0 := alHead(sysArgv())
		selfExe := func() any { if (stringp(argv0) && (stringFind(argv0, "/", 0) >= 0)) { return argv0 }; return "/proc/self/exe" }()
		order := []any{
			52,
			51,
			50,
			15,
			46,
			49,
			45,
			41,
			40,
			42,
			43,
			44,
			38,
			39,
			37,
			35,
			36,
			48,
			47,
			32,
			33,
			34,
			6,
			10,
			12,
			16,
			21,
			22,
			28,
			29,
			30,
			31,
			3,
			2,
			20,
			14,
			8,
			9,
			4,
			19,
			1,
			7,
			13,
			17,
			18,
			23,
			24,
			25,
			26,
			27,
			5,
			11,
		}
		pids := xarStSpawnWorkers(self(), selfExe, td, 6, nil)
		rem, pend, active := xarStDispatchInit(pids, order, 0, map[any]any{})
		rmap := xarStPoolLoop(rem, pend, 6, map[any]any{}, active)
		allOk, nskip0 := xarStCollect(1, 52, td, rmap, true, 0)
		ms := xarFormatMs((sysTimeNs() - t0))
		nskip := alWrap((nskip0 + xarSkipCount(td)))
		print(alCat("SUMMARY: ", func() any { if alTruthy(allOk) { return "all checks PASS" }; return "FAIL present" }(), "; SKIP=", alStr(nskip), " optional-tool checks skipped (not counted as PASS)"))
		xarRmTempDir(td)
		print(alCat("SELF-TEST ", xarStVerdict(allOk, nskip), " in ", ms, " ms"))
		if alTruthy(allOk) {
			return 0
		} else {
			return 1
		}
	}
}

