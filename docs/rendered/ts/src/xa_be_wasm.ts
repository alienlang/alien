// [Alien pure view (ts) | 316 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Thread-context base address (TC slots of docs/AIR.md Appendix B, 128 KiB). */
export function xaBeWasmTcBase(): unknown {
  return 4096n;
}

/** Lowest address of the shadow root stack (1 MiB, grows down from xa-be-wasm-shadow-hi). */
export function xaBeWasmShadowLo(): unknown {
  return 135168n;
}

/** One-past-highest shadow stack address (initial $ssp). */
export function xaBeWasmShadowHi(): unknown {
  return 1183744n;
}

/** Output capture buffer used by wasm32-unknown-unknown writes (1 MiB). */
export function xaBeWasmOutbuf(): unknown {
  return 1183744n;
}

/** Output capture buffer capacity in bytes. */
export function xaBeWasmOutbufCap(): unknown {
  return 1048576n;
}

/** NUL-terminated last-error buffer returned by `alien_last_error` (4 KiB). */
export function xaBeWasmLasterr(): unknown {
  return 2232320n;
}

/** Scratch cells for capture length, exit code, WASI ciovec, errno scratch and the clock result. */
export function xaBeWasmScratch(): unknown {
  return 2236416n;
}

/** Base address of the static data image (runtime + user data). */
export function xaBeWasmDataBase(): unknown {
  return 2240512n;
}

/** Initial extent of the non-moving host FFI exchange arena, placed right after static data. */
export function xaBeWasmFfiSize(): unknown {
  return 4194304n;
}

/** Maximum linear memory pages (256 MiB ceiling). */
export function xaBeWasmMaxPages(): unknown {
  return 4096n;
}

/** Global index of the heap pointer ($hp). */
export function xaBeWasmGHp(): unknown {
  return 0n;
}

/** Global index of the heap limit ($hl). */
export function xaBeWasmGHl(): unknown {
  return 1n;
}

/** Global index of the current shadow frame pointer ($fp, 0 = none). */
export function xaBeWasmGFp(): unknown {
  return 2n;
}

/** Global index of the shadow stack pointer ($ssp, lowest used byte). */
export function xaBeWasmGSsp(): unknown {
  return 3n;
}

/** Global index of the current closure ($clo, read by l.clo.self). */
export function xaBeWasmGClo(): unknown {
  return 4n;
}

/** Global index of the dynamic result count ($mvn, i32). */
export function xaBeWasmGMvn(): unknown {
  return 5n;
}

/** Global index of extra result register k (1..7). */
export function xaBeWasmGMv(k: unknown): unknown {
  return al_wrap((5n + k));
}

/** Global index of the memory limit minus the 4 KiB guard ($memlim4k, i64). */
export function xaBeWasmGMemlim(): unknown {
  return 13n;
}

/** Global index of the runtime-initialized flag ($inited, i32). */
export function xaBeWasmGInited(): unknown {
  return 14n;
}

/** Global index of the FFI arena bump pointer ($ffibrk, i64). */
export function xaBeWasmGFfibrk(): unknown {
  return 15n;
}

/** Global index of the FFI arena end ($ffiend, i64). */
export function xaBeWasmGFfiend(): unknown {
  return 16n;
}

/** Global index of the allocation stress flag (i32, off by default). */
export function xaBeWasmGGcStress(): unknown {
  return 17n;
}

/** Global index of the number of collections requested by the stress flag. */
export function xaBeWasmGGcStressCount(): unknown {
  return 18n;
}

/**
 * Global index of the in-wasm flag ($act, i32): set while an export-c wrapper or the entry point runs wasm code and
 * cleared around host import calls, so a host entry that still finds it set knows an uncatchable trap killed the
 * previous activation.
 */
export function xaBeWasmGAct(): unknown {
  return 19n;
}

/** Global index of the innermost suspended host import record ($imp_rec, i64 shadow-stack address, 0 = none). */
export function xaBeWasmGImpRec(): unknown {
  return 20n;
}

/**
 * Lowest shadow-stack address ordinary functions may allocate down to; the 64 KiB red zone below it is reserved for
 * noguard runtime routines (the fatal-error path) so reporting an overflow never needs more stack.
 */
export function xaBeWasmShadowSoft(): unknown {
  return al_wrap((xaBeWasmShadowLo() + 65536n));
}

/** Absolute address of the with-arena depth TC slot (TC[65496]). */
export function xaBeWasmTcArenaDepth(): unknown {
  return al_wrap((xaBeWasmTcBase() + 65496n));
}

/** Absolute address of the FFI cleanup list head TC slot (TC[70064], ffi-cleanup-top). */
export function xaBeWasmTcFfiTop(): unknown {
  return al_wrap((xaBeWasmTcBase() + 70064n));
}

/** Absolute address of the c-str scratch arena top offset (TC[70080]). */
export function xaBeWasmTcCstrTop(): unknown {
  return al_wrap((xaBeWasmTcBase() + 70080n));
}

/**
 * Bytes of a host import record on the shadow stack: {prev record, $fp, arena depth, FFI cleanup head, c-str scratch
 * top, $act} at offsets 0..40.
 */
export function xaBeWasmHostRecSize(): unknown {
  return 48n;
}

/** Static message reported by rt_wasm_oob_trap (formatted like rt_fatal_str output). */
export function xaBeWasmMsgOob(): unknown {
  return "LispError: Memory access out of bounds\n";
}

/** Static message reported by rt_wasm_stack_trap when the shadow stack floor is reached. */
export function xaBeWasmMsgStk(): unknown {
  return "LispError: Stack overflow\n";
}

/** Type index of the uniform closure signature (env i64, argv i32, argc i32) -> i64. */
export function xaBeWasmCloType(): unknown {
  return 0n;
}

/** Type index of the empty () -> () signature (exception tags). */
export function xaBeWasmVoidType(): unknown {
  return 1n;
}

/** Exception tag index used to unwind the wasm stack on process exit (unknown-unknown and lib modes). */
export function xaBeWasmExitTag(): unknown {
  return 0n;
}

/** Exception tag index used by catch-return / xa-try non-local exits. */
export function xaBeWasmNlxTag(): unknown {
  return 1n;
}

/** Round up to a multiple of a power-of-two alignment. */
export function xaBeWasmAlign(n: unknown, a: unknown): unknown {
  return (al_div((n + (a - 1n)), a) * a);
}

/** Thread-last friendly map update (`(->> m (xa-be-wasm-mput k v))` == `(put m k v)`). */
export function xaBeWasmMput(k: unknown, v: unknown, m: unknown): unknown {
  return mapPut(m, k, v);
}

/** Fetch a string-keyed entry from a persistent map context, or nil. */
export function xaBeWasmMg(m: unknown, k: unknown): unknown {
  return m.get(k);
}

/** Concatenate three strings. */
export function xaBeWasmCat3(a: unknown, b: unknown, c: unknown): unknown {
  return (a + (b + c));
}

/** Prepend every element of a forward list onto a reversed accumulator. */
export function xaBeWasmRevcat(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaBeWasmRevcat(tail(xs), cons(head(xs), acc));
  }
}

/** Append a reversed-accumulator fragment (newest first) onto another reversed accumulator. */
export function xaBeWasmAccAppend(fragRev: unknown, acc: unknown): unknown {
  return xaBeWasmRevcat(reverse(fragRev), acc);
}

/** Map an AIR type to its wasm valtype byte (126 i64 for val/int/ptr, 127 i32 for b1, 124 f64, 125 f32, 123 v128). */
export function xaBeWasmVt(ty: unknown): unknown {
  const s = (stringp(ty) ? ty : (symbolp(ty) ? al_str(ty) : (pairp(ty) ? "vec" : "val")));
  if (al_equal(s, "f64")) {
    return 124n;
  } else if (al_equal(s, "f32")) {
    return 125n;
  } else if (al_equal(s, "b1")) {
    return 127n;
  } else if (al_equal(s, "vec")) {
    return 123n;
  } else {
    return 126n;
  }
}

/** Normalize an AIR type to a plain string name ("vec" for SIMD vector types). */
export function xaBeWasmTyname(ty: unknown): unknown {
  if (stringp(ty)) {
    return ty;
  } else if (symbolp(ty)) {
    return al_str(ty);
  } else if (pairp(ty)) {
    return "vec";
  } else {
    return "val";
  }
}

/** Map an AIR result-type list to the wasm result list (first result only; extras travel in $mv globals). */
export function xaBeWasmResVts(rets: unknown): unknown {
  if ((rets === null)) {
    return null;
  } else {
    return [xaBeWasmVt(head(rets))];
  }
}

/** Map an AIR parameter list ((name type facts) ...) to wasm valtypes. */
export function xaBeWasmParamVts(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmParamVts(tail(params), cons(xaBeWasmVt(xaAirVParamType(head(params))), acc));
  }
}

/** Return a list of n copies of x. */
export function xaBeWasmRepeat(x: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaBeWasmRepeat(x, al_wrap((n - 1n)), cons(x, acc));
  }
}

/** Push an address placeholder for data label `lbl` + `addend` as an `i64.const` (resolved after data layout). */
export function xaBeWasmAddr64(lbl: unknown, addend: unknown, acc: unknown): unknown {
  return cons([sym("a64"), lbl, addend], acc);
}

/** Push an address placeholder for data label `lbl` + `addend` as an `i32.const`. */
export function xaBeWasmAddr32(lbl: unknown, addend: unknown, acc: unknown): unknown {
  return cons([sym("a32"), lbl, addend], acc);
}

/** Expand a reversed body accumulator with address placeholders into a forward byte list using `amap`. */
export function xaBeWasmResolveBody(rev: unknown, amap: unknown, out: unknown): unknown {
  if ((rev === null)) {
    return out;
  } else {
    const x = head(rev);
    if (pairp(x)) {
      const lbl = nth(1n, x);
      const a = amap.get(lbl);
      const _ = (
        (a === null)
          ? (() => { throw new Error(("xa-be-wasm: unresolved data label " + al_str(lbl))); })()
          : true
      );
      const v = (a + nth(2n, x));
      const bs = (al_eq(head(x), sym("a64")) ? xaObjWasmI64Const(v, null) : xaObjWasmI32Const(v, null));
      return xaBeWasmResolveBody(tail(rev), amap, xaBeWasmRevcat(bs, out));
    } else {
      return xaBeWasmResolveBody(tail(rev), amap, cons(x, out));
    }
  }
}

/** Return types of the hand-written wasm intrinsics called from Alien-S routines (added to the lowering sigs). */
export function xaBeWasmIntrinsicSigs(m: unknown): unknown {
  const __th_1 = m;
  const __th_2 = xaSbPut("rt_wasm_memory_size", ["i64"], __th_1);
  const __th_3 = xaSbPut("rt_wasm_memory_grow", ["i64"], __th_2);
  const __th_4 = xaSbPut("rt_wasm_host_write", ["i64"], __th_3);
  const __th_5 = xaSbPut("rt_wasm_host_read", ["i64"], __th_4);
  const __th_6 = xaSbPut("rt_wasm_host_exit", null, __th_5);
  return xaSbPut("rt_wasm_clock_ns", ["i64"], __th_6);
}

/** Wasm emulation of the Linux syscalls the portable runtime issues, plus fail-closed reporting helpers. */
export function xaBeWasmRtSysRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_sys_mmap",
      [
        [sym("addr"), sym("i64")],
        [sym("len"), sym("i64")],
        [sym("prot"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("!="), sym("fd"), -1n], [sym("ret"), -19n]],
      [sym("if"), [sym("<="), sym("len"), 0n], [sym("ret"), -22n]],
      [sym("if"), [sym("u>"), sym("len"), 1073741824n], [sym("ret"), -12n]],
      [
        sym("let*"),
        [
          [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("len"), 4095n], -4096n]],
          [sym("prev"), sym("i64"), [sym("sym-addr"), "rt_wasm_mm_free"]],
          [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n]]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [sym("csz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
            ],
            [
              sym("if"),
              [sym("u>="), sym("csz"), sym("sz")],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("u>"), sym("csz"), sym("sz")],
                  [
                    sym("let"),
                    [[sym("rem"), sym("i64"), [sym("+"), sym("cur"), sym("sz")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 8n, [sym("-"), sym("csz"), sym("sz")]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("rem")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                ],
                [sym("memset"), [sym("i64->ptr"), sym("cur")], 0n, sym("sz")],
                [sym("ret"), sym("cur")]
              ]
            ],
            [sym("set!"), sym("prev"), sym("cur")],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [
          sym("let*"),
          [
            [
              sym("brk"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_mm_brk"]], 0n]
            ],
            [sym("top"), sym("i64"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16n]],
            [sym("need"), sym("i64"), [sym("+"), sym("brk"), sym("sz")]]
          ],
          [
            sym("if"),
            [sym("u>"), sym("need"), sym("top")],
            [
              sym("let"),
              [
                [
                  sym("pages"),
                  sym("i64"),
                  [sym("shr"), [sym("-"), [sym("+"), sym("need"), 65535n], sym("top")], 16n]
                ]
              ],
              [sym("if"), [sym("<"), [sym("call"), "rt_wasm_memory_grow", sym("pages")], 0n], [sym("ret"), -12n]]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_mm_brk"]], 0n, sym("need")],
          [sym("ret"), sym("brk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_sys_munmap",
      [[sym("addr"), sym("i64")], [sym("len"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<="), sym("len"), 0n], [sym("!="), [sym("and"), sym("addr"), 4095n], 0n]],
        [sym("ret"), -22n]
      ],
      [
        sym("let"),
        [
          [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("len"), 4095n], -4096n]],
          [sym("head"), sym("i64"), [sym("sym-addr"), "rt_wasm_mm_free"]]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("addr")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("head")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("addr")], 8n, sym("sz")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("head")], 0n, sym("addr")],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_sys_write",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("n"), 0n], [sym("ret"), -22n]],
      [sym("tailcall"), "rt_wasm_host_write", sym("fd"), sym("buf"), sym("n")]
    ],
    [
      sym("routine"),
      "rt_wasm_sys_read",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("n"), 0n], [sym("ret"), -22n]],
      [sym("tailcall"), "rt_wasm_host_read", sym("fd"), sym("buf"), sym("n")]
    ],
    [
      sym("routine"),
      "rt_wasm_sys_exit_group",
      [[sym("code"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_host_exit", sym("code")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_wasm_sys_exit",
      [[sym("code"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_host_exit", sym("code")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_wasm_sys_clock_gettime",
      [[sym("clk"), sym("i64")], [sym("ts"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ns"), sym("i64"), [sym("call"), "rt_wasm_clock_ns", sym("clk")]]],
        [sym("if"), [sym("<"), sym("ns"), 0n], [sym("ret"), sym("ns")]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, [sym("udiv"), sym("ns"), 1000000000n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, [sym("urem"), sym("ns"), 1000000000n]],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_retguard",
      [[sym("v"), sym("val")], [sym("code"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]],
          [
            sym("kd"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("tg"), 5n],
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              -1n
            ]
          ]
        ],
        [sym("if"), [sym("=="), sym("code"), 0n], [sym("ret"), sym("v")]],
        [
          sym("if"),
          [sym("=="), sym("code"), 1n],
          [
            sym("progn"),
            [sym("if"), [sym("=="), sym("tg"), 0n], [sym("ret"), sym("v")]],
            [sym("call-void"), "rt_err_i64_val", sym("w")],
            [sym("ret"), sym("v")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 2n],
          [sym("if"), [sym("=="), sym("kd"), 216n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 3n],
          [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 4n],
          [sym("if"), [sym("=="), sym("tg"), 3n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 5n],
          [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 6n],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("w"), 7n], [sym("=="), sym("tg"), 1n]],
            [sym("ret"), sym("v")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 7n],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("kd"), 104n],
              [sym("=="), sym("kd"), 120n],
              [sym("=="), sym("kd"), 152n]
            ],
            [sym("ret"), sym("v")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 8n],
          [sym("if"), [sym("=="), sym("kd"), 168n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 9n],
          [sym("if"), [sym("=="), sym("tg"), 4n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 10n],
          [sym("if"), [sym("=="), sym("kd"), 200n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 11n],
          [sym("if"), [sym("=="), sym("kd"), 72n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 12n],
          [sym("if"), [sym("=="), sym("kd"), 136n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 13n],
          [sym("if"), [sym("=="), sym("kd"), 56n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 14n],
          [sym("if"), [sym("=="), sym("kd"), 88n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 15n],
          [sym("if"), [sym("=="), sym("kd"), 184n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 16n],
          [sym("if"), [sym("=="), sym("kd"), 248n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 17n],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n], [sym("=="), sym("kd"), 216n]],
            [sym("ret"), sym("v")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 18n],
          [sym("if"), [sym("=="), sym("tg"), 6n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 19n],
          [sym("if"), [sym("=="), sym("kd"), 176n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 20n],
          [sym("if"), [sym("=="), sym("kd"), 120n], [sym("ret"), sym("v")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("code"), 21n],
          [sym("if"), [sym("=="), sym("kd"), 152n], [sym("ret"), sym("v")]]
        ],
        [sym("call-void"), "rt_err_type"],
        [sym("ret"), sym("v")]
      ]
    ]
  ];
}

/** Wasm replacements for portable runtime routines whose portable bodies need host libc or native stacks. */
export function xaBeWasmRtOverrideRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_pal_stack_limit_raw",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("ret"), 266240n]
    ],
    [
      sym("routine"),
      "rt_pal_stack_limit",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 266240n]
    ],
    [
      sym("routine"),
      "rt_b_sys_time_ns",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [
        sym("let"),
        [[sym("ns"), sym("i64"), [sym("call"), "rt_wasm_clock_ns", 1n]]],
        [
          sym("if"),
          [sym("<"), sym("ns"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("sar"), [sym("shl"), sym("ns"), 3n], 3n], sym("ns")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("ns"), 3n]]]
        ],
        [sym("tailcall"), "rt_u64_to_val", sym("ns")]
      ]
    ],
    [
      sym("routine"),
      "rt_print_backtrace",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_pal_init_fsgsbase",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_sigaction_ign_pipe",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_init_main_stk",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]], 0n, 266240n],
      [sym("tc-store"), sym("stack-limit"), 266240n],
      [sym("ret")]
    ]
  ];
}

/** Collect every SSA variable name referenced by a parsed operand (vars, block refs, switch arms) onto acc. */
export function xaBeWasmOpVars(op: unknown, acc: unknown): unknown {
  if ((!pairp(op))) {
    return acc;
  } else if (al_eq(head(op), sym("var"))) {
    return cons(nth(1n, op), acc);
  } else if (al_eq(head(op), sym("blk-ref"))) {
    return xaBeWasmOpsVars(nth(2n, op), acc);
  } else if (symbolp(head(op))) {
    return xaBeWasmOpsVars(tail(op), acc);
  } else {
    return xaBeWasmOpsVars(op, acc);
  }
}

/** Collect SSA variable names referenced by a list of operands. */
export function xaBeWasmOpsVars(ops: unknown, acc: unknown): unknown {
  if ((!pairp(ops))) {
    return acc;
  } else {
    return xaBeWasmOpsVars(tail(ops), xaBeWasmOpVars(head(ops), acc));
  }
}

/** Collect block-ref target names reachable from an operand tree onto acc. */
export function xaBeWasmOpBrefs(op: unknown, acc: unknown): unknown {
  if ((!pairp(op))) {
    return acc;
  } else if (al_eq(head(op), sym("blk-ref"))) {
    return cons(nth(1n, op), acc);
  } else if (al_eq(head(op), sym("var"))) {
    return acc;
  } else if (symbolp(head(op))) {
    return xaBeWasmOpsBrefs(tail(op), acc);
  } else {
    return xaBeWasmOpsBrefs(op, acc);
  }
}

/** Collect block-ref target names from a list of operands. */
export function xaBeWasmOpsBrefs(ops: unknown, acc: unknown): unknown {
  if ((!pairp(ops))) {
    return acc;
  } else {
    return xaBeWasmOpsBrefs(tail(ops), xaBeWasmOpBrefs(head(ops), acc));
  }
}

/** Return the successor block names of a terminator (empty for ret/tailcall/trap/unreachable). */
export function xaBeWasmTermSuccs(tm: unknown): unknown {
  if ((tm === null)) {
    return null;
  } else {
    return reverse(xaBeWasmOpsBrefs(xaAirTermArgs(tm), null));
  }
}

/** Return the AIR type string of a value name from the function value table (defaults to "val"). */
export function xaBeWasmVty(name: unknown, valtbl: unknown): unknown {
  const e = ((valtbl === null) ? null : valtbl.get(name));
  if ((e === null)) {
    return "val";
  } else {
    return xaBeWasmTyname(nth(1n, e));
  }
}

/** Test whether a value name is GC-traced (AIR type val). */
export function xaBeWasmValP(name: unknown, valtbl: unknown): unknown {
  return al_equal(xaBeWasmVty(name, valtbl), "val");
}

/** Runtime routines proven not to collect (wasm intrinsics, sys emulation, and the AArch64 kit's nogc list). */
export function xaBeWasmRtNogcP(nm: unknown): unknown {
  return (
    ((al_len(nm) >= 8n) &&
      al_equal(al_sub(nm, 0n, 8n), "rt_wasm_") &&
      (!(al_equal(nm, "rt_wasm_retguard"))))
      ? true
      : (al_equal(nm, "rt_rem_slot") ? true : xaBeA64RtNogcP(nm))
  );
}

/** Classify whether an instruction is a GC safepoint (may allocate or move objects). */
export function xaBeWasmSafepointP(ins: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "call") ||
    al_equal(op, "call.u") ||
    al_equal(op, "call.clo") ||
    al_equal(op, "h.mv.call") ||
    al_equal(op, "call.ext") ||
    al_equal(op, "l.alloc") ||
    al_equal(op, "l.alloc.fill") ||
    al_equal(op, "h.arena.enter") ||
    al_equal(op, "h.arena.exit"))) {
    return true;
  } else if (al_equal(op, "h.clo.new")) {
    return al_bool((xaListLen(args) > 1n));
  } else if (al_equal(op, "call.rt")) {
    const nm = xaAirVCalleeName(args);
    return al_bool((!(stringp(nm) && al_truthy(xaBeWasmRtNogcP(nm)))));
  } else {
    return null;
  }
}

/** Val operands that must survive (be reloaded after) a safepoint because the op consumes them after allocating. */
export function xaBeWasmPostUses(ins: unknown, valtbl: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if (al_equal(op, "h.clo.new")) {
    return xaBeWasmFilterVals(xaBeWasmOpsVars(tail(args), null), valtbl, null);
  } else if (al_equal(op, "l.alloc.fill")) {
    return xaBeWasmFilterVals(xaBeWasmOpsVars(tail(tail(args)), null), valtbl, null);
  } else {
    return null;
  }
}

/** Keep only val-typed names from a list. */
export function xaBeWasmFilterVals(names: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else if (al_truthy(xaBeWasmValP(head(names), valtbl))) {
    return xaBeWasmFilterVals(tail(names), valtbl, cons(head(names), acc));
  } else {
    return xaBeWasmFilterVals(tail(names), valtbl, acc);
  }
}

/** Add a list of names to a set map. */
export function xaBeWasmSetAddList(names: unknown, m: unknown): unknown {
  if ((names === null)) {
    return m;
  } else {
    return xaBeWasmSetAddList(tail(names), mapPut(m, head(names), true));
  }
}

/** Remove a list of names from a set map. */
export function xaBeWasmSetDelList(names: unknown, m: unknown): unknown {
  if ((names === null)) {
    return m;
  } else {
    return xaBeWasmSetDelList(tail(names), mapDel(m, head(names)));
  }
}

/** Union of set maps b into a. */
export function xaBeWasmSetUnion(a: unknown, b: unknown): unknown {
  return xaBeWasmSetAddList(mapKeys(b), a);
}

/** Names of an instruction's destinations. */
export function xaBeWasmDstNames(dsts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmDstNames(tail(dsts), cons(xaAirVDstName(head(dsts)), acc));
  }
}

/** Names of a block's parameters. */
export function xaBeWasmParamNames(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmParamNames(tail(ps), cons(xaAirVParamName(head(ps)), acc));
  }
}

/** Compute (gen . kill) val sets of one block (gen = upward-exposed val uses). */
export function xaBeWasmBlkGenkill(blk: unknown, valtbl: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  const kill0 = xaBeWasmSetAddList(xaBeWasmParamNames(xaAirBlkParams(blk), null), new Map());
  const r = xaBeWasmGenkillLoop(insts, 0n, xaAirVNinsts(insts), valtbl, new Map(), kill0);
  const tm = xaAirBlkTerm(blk);
  const tuses = (
    (tm === null)
      ? null
      : xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirTermArgs(tm), null), valtbl, null)
  );
  const gen = xaBeWasmGenAdd(tuses, tail(r), head(r));
  return cons(gen, tail(r));
}

/** Add uses not yet killed to gen. */
export function xaBeWasmGenAdd(uses: unknown, kill: unknown, gen: unknown): unknown {
  if ((uses === null)) {
    return gen;
  } else if ((!(kill.get(head(uses)) === null))) {
    return xaBeWasmGenAdd(tail(uses), kill, gen);
  } else {
    return xaBeWasmGenAdd(tail(uses), kill, mapPut(gen, head(uses), true));
  }
}

/** Walk a block's instructions forward accumulating (gen . kill). */
export function xaBeWasmGenkillLoop(insts: unknown, i: unknown, n: unknown, valtbl: unknown, gen: unknown, kill: unknown): unknown {
  if ((i >= n)) {
    return cons(gen, kill);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const uses = xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirInstArgs(ins), null), valtbl, null);
    const gen1 = xaBeWasmGenAdd(uses, kill, gen);
    const kill1 = xaBeWasmSetAddList(xaBeWasmDstNames(xaAirInstDsts(ins), null), kill);
    return xaBeWasmGenkillLoop(insts, al_wrap((i + 1n)), n, valtbl, gen1, kill1);
  }
}

/** Build per-block vectors: names, succ index lists, gen and kill sets. */
export function xaBeWasmCfgInfo(blks: unknown, valtbl: unknown): unknown {
  const n = xaAirVNblks(blks);
  const bidx = xaBeWasmBidxLoop(blks, 0n, n, new Map());
  return [n, bidx, xaBeWasmBlkInfos(blks, 0n, n, bidx, valtbl, new Map())];
}

/** Map block names to dispatcher indices. */
export function xaBeWasmBidxLoop(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaBeWasmBidxLoop(blks, al_wrap((i + 1n)), n, mapPut(m, xaAirBlkName(xaAirVBlkAt(blks, i)), i));
  }
}

/** Per-block (succ-indices gen kill) records as an index-keyed map. */
export function xaBeWasmBlkInfos(blks: unknown, i: unknown, n: unknown, bidx: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const succs = xaBeWasmNamesToIdx(xaBeWasmTermSuccs(xaAirBlkTerm(b)), bidx, null);
    const gk = xaBeWasmBlkGenkill(b, valtbl);
    return xaBeWasmBlkInfos(blks, al_wrap((i + 1n)), n, bidx, valtbl, mapPut(acc, i, [succs, head(gk), tail(gk)]));
  }
}

/** Translate block names to indices. */
export function xaBeWasmNamesToIdx(names: unknown, bidx: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const i = bidx.get(head(names));
    if ((i === null)) {
      throw new Error(("xa-be-wasm: unknown block target " + al_str(head(names))));
    } else {
      return xaBeWasmNamesToIdx(tail(names), bidx, cons(i, acc));
    }
  }
}

/** Fetch the live-in set of block i (empty map when not yet computed). */
export function xaBeWasmSetOf(livein: unknown, i: unknown): unknown {
  const s = livein.get(i);
  if ((s === null)) {
    return new Map();
  } else {
    return s;
  }
}

/** Live-out of block i = union of successor live-ins. */
export function xaBeWasmLiveOut(succs: unknown, livein: unknown, acc: unknown): unknown {
  if ((succs === null)) {
    return acc;
  } else {
    return xaBeWasmLiveOut(tail(succs), livein, xaBeWasmSetUnion(acc, xaBeWasmSetOf(livein, head(succs))));
  }
}

/** One backward sweep of live-in recomputation; returns (changed-p . livein-vec). */
export function xaBeWasmLiveSweep(infos: unknown, livein: unknown, i: unknown, changed: unknown): unknown {
  if ((i < 0n)) {
    return cons(changed, livein);
  } else {
    const inf = infos.get(i);
    const out = xaBeWasmLiveOut(nth(0n, inf), livein, new Map());
    const in_ = xaBeWasmSetUnion(nth(1n, inf), xaBeWasmSetDelList(mapKeys(nth(2n, inf)), out));
    const old = xaBeWasmSetOf(livein, i);
    const same = al_bool((al_len(mapKeys(in_)) === al_len(mapKeys(old))));
    if (al_truthy(same)) {
      return xaBeWasmLiveSweep(infos, livein, al_wrap((i - 1n)), changed);
    } else {
      return xaBeWasmLiveSweep(infos, mapPut(livein, i, in_), al_wrap((i - 1n)), true);
    }
  }
}

/** Iterate live-in sweeps to a fixed point (sets only grow, so equal sizes mean equal sets). */
export function xaBeWasmLiveFix(infos: unknown, livein: unknown, n: unknown): unknown {
  const r = xaBeWasmLiveSweep(infos, livein, al_wrap((n - 1n)), null);
  if (al_truthy(head(r))) {
    return xaBeWasmLiveFix(infos, tail(r), n);
  } else {
    return tail(r);
  }
}

/** Backward walk over one block recording, for each safepoint instruction, the val names live across it. */
export function xaBeWasmAcrossBlk(insts: unknown, i: unknown, live: unknown, valtbl: unknown, bi: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const dn = xaBeWasmDstNames(xaAirInstDsts(ins), null);
    const after = xaBeWasmSetDelList(dn, live);
    const acc1 = (
      al_truthy(xaBeWasmSafepointP(ins))
        ? (() => {
          const xs = xaBeWasmSetAddList(xaBeWasmPostUses(ins, valtbl), after);
          return mapPut(acc, al_wrap((al_wrap((bi * 100000n)) + i)), mapKeys(xs));
        })()
        : acc
    );
    const uses = xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirInstArgs(ins), null), valtbl, null);
    const before = xaBeWasmSetAddList(uses, after);
    return xaBeWasmAcrossBlk(insts, al_wrap((i - 1n)), before, valtbl, bi, acc1);
  }
}

/** Compute the across map (key bi*100000+ii -> val names) over all blocks. */
export function xaBeWasmAcrossAll(blks: unknown, infos: unknown, livein: unknown, i: unknown, n: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const inf = infos.get(i);
    const out = xaBeWasmLiveOut(nth(0n, inf), livein, new Map());
    const tm = xaAirBlkTerm(b);
    const tuses = (
      (tm === null)
        ? null
        : xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirTermArgs(tm), null), valtbl, null)
    );
    const live = xaBeWasmSetAddList(tuses, out);
    const insts = xaAirBlkInsts(b);
    return xaBeWasmAcrossAll(blks, infos, livein, al_wrap((i + 1n)), n, valtbl, xaBeWasmAcrossBlk(insts, al_wrap((xaAirVNinsts(insts) - 1n)), live, valtbl, i, acc));
  }
}

/** Assign one shadow slot per val name appearing in any across set, returning (slot-map . K). */
export function xaBeWasmAssignSlots(keys: unknown, across: unknown, m: unknown, k: unknown): unknown {
  if ((keys === null)) {
    return cons(m, k);
  } else {
    const r = xaBeWasmAssignNames(across.get(head(keys)), m, k);
    return xaBeWasmAssignSlots(tail(keys), across, head(r), tail(r));
  }
}

/** Assign slots to fresh names. */
export function xaBeWasmAssignNames(names: unknown, m: unknown, k: unknown): unknown {
  if ((names === null)) {
    return cons(m, k);
  } else if ((!(m.get(head(names)) === null))) {
    return xaBeWasmAssignNames(tail(names), m, k);
  } else {
    return xaBeWasmAssignNames(tail(names), mapPut(m, head(names), k), al_wrap((k + 1n)));
  }
}

/** Local index of an SSA value in the current function (error when unknown). */
export function xaBeWasmLoc(name: unknown, fx_2: unknown): unknown {
  const i = fx_2.get("loc").get(name);
  if ((i === null)) {
    throw new Error(("xa-be-wasm: unknown SSA value " + al_str(name) + " in " + al_str(fx_2.get("name"))));
  } else {
    return i;
  }
}

/** Wasm valtype of an SSA value's local. */
export function xaBeWasmLvt(name: unknown, fx_2: unknown): unknown {
  const v = fx_2.get("lvt").get(name);
  if ((v === null)) {
    return 126n;
  } else {
    return v;
  }
}

/** Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves). */
export function xaBeWasmConv(from: unknown, to_2: unknown, acc: unknown): unknown {
  if ((from === to_2)) {
    return acc;
  } else if (((from === 127n) && (to_2 === 126n))) {
    return cons(173n, acc);
  } else if (((from === 126n) && (to_2 === 127n))) {
    return cons(167n, acc);
  } else if (((from === 126n) && (to_2 === 124n))) {
    return cons(191n, acc);
  } else if (((from === 124n) && (to_2 === 126n))) {
    return cons(189n, acc);
  } else if (((from === 126n) && (to_2 === 125n))) {
    return cons(190n, cons(167n, acc));
  } else if (((from === 125n) && (to_2 === 126n))) {
    return cons(172n, cons(188n, acc));
  } else if (((from === 127n) && (to_2 === 125n))) {
    return cons(190n, acc);
  } else if (((from === 125n) && (to_2 === 127n))) {
    return cons(188n, acc);
  } else if (((from === 124n) && (to_2 === 125n))) {
    return cons(182n, acc);
  } else if (((from === 125n) && (to_2 === 124n))) {
    return cons(187n, acc);
  } else if (((from === 127n) && (to_2 === 124n))) {
    return cons(191n, cons(173n, acc));
  } else if (((from === 124n) && (to_2 === 127n))) {
    return cons(167n, cons(189n, acc));
  } else {
    throw new Error(("xa-be-wasm: unsupported value conversion " + al_str(from) + " -> " + al_str(to_2)));
  }
}

/** Load an 8-byte cell at a data label (`i32.const addr; i64.load`). */
export function xaBeWasmLoadCell(lbl: unknown, acc: unknown): unknown {
  return xaObjWasmMem(41n, 3n, 0n, xaBeWasmAddr32(lbl, 0n, acc));
}

/** Decode an imm-f payload string into its IEEE-754 64-bit pattern. */
export function xaBeWasmFbits(a1: unknown): unknown {
  const sp = xaBeA64FloatSpecialBits(a1);
  if ((!(sp === null))) {
    return sp;
  } else if (al_truthy(xaAirHexImmP(a1))) {
    return xaBeA64ParseHexI64(a1);
  } else {
    return xaBeA64F64ToBits(f64(a1));
  }
}

/** Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc). */
export function xaBeWasmNewLbl(pfx: unknown, mc: unknown): unknown {
  const lp = xaCmodNextId(mc.get("cmod"));
  const cm = tail(lp);
  return cons(xaObjSym(pfx, head(lp), cm), mapPut(mc, "cmod", cm));
}

/** Append one data IR record to the cmod data section held in mc. */
export function xaBeWasmEmitData(rec: unknown, mc: unknown): unknown {
  return mapPut(mc, "cmod", xaCmodEmitData(rec, mc.get("cmod")));
}

/** Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val. */
export function xaBeWasmStaticF64Box(bits: unknown, mc: unknown, acc: unknown): unknown {
  const lp = xaBeWasmNewLbl("xbw_df64_", mc);
  const lbl = head(lp);
  const mc1 = (() => {
    const __th_1 = tail(lp);
    const __th_2 = xaBeWasmEmitData([50n], __th_1);
    const __th_3 = xaBeWasmEmitData([0n, lbl], __th_2);
    const __th_4 = xaBeWasmEmitData([46n, 4312n], __th_3);
    return xaBeWasmEmitData([46n, bits], __th_4);
  })();
  return cons(xaBeWasmAddr64(lbl, 5n, acc), mc1);
}

/** Push a static string object pointer (tag 2), using the empty-string singleton for "". */
export function xaBeWasmStrConst(s: unknown, mc: unknown, acc: unknown): unknown {
  if ((al_len(s) === 0n)) {
    return cons(xaBeWasmLoadCell("rt_val_empty_str", acc), mc);
  } else {
    const pr = xaCmodInternStr(s, mc.get("cmod"));
    const cm = tail(pr);
    const lbl = xaObjSym("xstr_", head(pr), cm);
    return cons(xaBeWasmAddr64(lbl, 2n, acc), mapPut(mc, "cmod", cm));
  }
}

/** Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t). */
export function xaBeWasmSymConst(s: unknown, mc: unknown, acc: unknown): unknown {
  const low = stringDowncase(s);
  if (al_equal(low, "t")) {
    return cons(xaBeWasmLoadCell("rt_val_t", acc), mc);
  } else {
    const pr = xaCmodInternSym(low, mc.get("cmod"));
    const cm = tail(pr);
    const lbl = xaObjSym("xsym_", head(pr), cm);
    return cons(xaBeWasmLoadCell(lbl, acc), mapPut(mc, "cmod", cm));
  }
}

/** Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot. */
export function xaBeWasmIntVal(n: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeA64FixnumFits(n))) {
    return cons(xaObjWasmI64Const((n * 8n), acc), mc);
  } else {
    const pr = xaCmodInternBig(numberToString(n), mc.get("cmod"));
    const cm = tail(pr);
    const lbl = xaObjSym("xbig_", head(pr), cm);
    return cons(xaBeWasmLoadCell(lbl, acc), mapPut(mc, "cmod", cm));
  }
}

/** Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val. */
export function xaBeWasmTvecConst(kind: unknown, payload: unknown, mc: unknown, acc: unknown): unknown {
  const lp = xaBeWasmNewLbl("xbw_dtv_", mc);
  const lbl = head(lp);
  const xs = ((payload === null) ? null : xaBeA64VecToList(payload));
  const n = xaListLen(xs);
  const knum = (al_equal(kind, "u8-vec") ? 248n : (al_equal(kind, "i32-vec") ? 184n : 136n));
  const eb = (al_equal(kind, "u8-vec") ? 1n : (al_equal(kind, "i32-vec") ? 4n : 8n));
  const aligned = xaBeA64AlignUp((16n + (n * eb)), 8n);
  const hdr = (knum + (aligned * 256n));
  const mc1 = (() => {
    const __th_1 = tail(lp);
    const __th_2 = xaBeWasmEmitData([50n], __th_1);
    const __th_3 = xaBeWasmEmitData([0n, lbl], __th_2);
    const __th_4 = xaBeWasmEmitData([46n, hdr], __th_3);
    return xaBeWasmEmitData([46n, n], __th_4);
  })();
  const cm = mc1.get("cmod");
  const cm2 = (al_equal(kind, "u8-vec") ? xaBeA64EmitByteListData(xs, cm) : (al_equal(kind, "i32-vec") ? xaBeA64EmitI32ListData(xs, cm) : xaBeA64EmitI64ListData(xs, cm)));
  return cons(xaBeWasmAddr64(lbl, 5n, acc), mapPut(mc1, "cmod", cm2));
}

/** Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules). */
export function xaBeWasmDataConst(lbl: unknown, boxed: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const dm = fx_2.get("dm");
  const entry = ((dm === null) ? null : dm.get(lbl));
  if ((entry === null)) {
    throw new Error(("unsupported on wasm32: unresolved AIR data label " + al_str(lbl)));
  } else {
    const kind = nth(0n, entry);
    const payload = nth(1n, entry);
    if (al_equal(kind, "string")) {
      return xaBeWasmStrConst(payload, mc, acc);
    } else if (al_equal(kind, "bytes")) {
      if (stringp(payload)) {
        return xaBeWasmStrConst(payload, mc, acc);
      } else {
        return xaBeWasmStrConst(xaBeWasmBytesToStr(xaBeA64VecToList(payload), null), mc, acc);
      }
    } else if (al_equal(kind, "raw")) {
      if (numberp(payload)) {
        return cons(xaObjWasmI64Const(payload, acc), mc);
      } else if (stringp(payload)) {
        const lp = xaBeWasmNewLbl("xbw_dr_", mc);
        const l2 = head(lp);
        const mc1 = tail(lp);
        const cm = xaBeA64EmitRawStrData(l2, payload, mc1.get("cmod"));
        return cons(xaBeWasmAddr64(l2, 0n, acc), mapPut(mc1, "cmod", cm));
      } else if ((pairp(payload) || vecp(payload))) {
        const lp = xaBeWasmNewLbl("xbw_dr_", mc);
        const l2 = head(lp);
        const mc1 = (() => {
          const __th_1 = tail(lp);
          const __th_2 = xaBeWasmEmitData([50n], __th_1);
          return xaBeWasmEmitData([0n, l2], __th_2);
        })();
        const cm = xaBeA64EmitByteListData(xaBeA64VecToList(payload), mc1.get("cmod"));
        return cons(xaBeWasmAddr64(l2, 0n, acc), mapPut(mc1, "cmod", cm));
      } else {
        return cons(xaObjWasmI64Const(0n, acc), mc);
      }
    } else if (al_equal(kind, "symbol")) {
      return xaBeWasmSymConst(al_str(payload), mc, acc);
    } else if (al_equal(kind, "bigint")) {
      const dec = (stringp(payload) ? payload : numberToString(payload));
      const pr = xaCmodInternBig(dec, mc.get("cmod"));
      const cm = tail(pr);
      return cons(xaBeWasmLoadCell(xaObjSym("xbig_", head(pr), cm), acc), mapPut(mc, "cmod", cm));
    } else if (al_equal(kind, "f64")) {
      const bits = xaBeWasmFbits((f64p(payload) ? f64ToStr(payload) : al_str(payload)));
      if (al_truthy(boxed)) {
        return xaBeWasmStaticF64Box(bits, mc, acc);
      } else {
        return cons(xaObjWasmI64Const(bits, acc), mc);
      }
    } else if ((al_equal(kind, "u8-vec") || al_equal(kind, "i32-vec") || al_equal(kind, "i64-vec"))) {
      return xaBeWasmTvecConst(kind, payload, mc, acc);
    } else if ((al_equal(kind, "pair") || al_equal(kind, "vec") || al_equal(kind, "map"))) {
      const qv = xaBeA64NormQval(payload);
      const pr = xaCmodAddQuote(qv, mc.get("cmod"));
      const cm = tail(pr);
      return cons(xaBeWasmLoadCell(xaObjSym("xq_", head(pr), cm), acc), mapPut(mc, "cmod", cm));
    } else {
      return cons(xaObjWasmI64Const(7n, acc), mc);
    }
  }
}

/** Convert a list of byte integers into a byte string. */
export function xaBeWasmBytesToStr(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xaBeWasmBytesToStr(tail(xs), cons(bytesByte(head(xs)), acc));
  }
}

/**
 * Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
 * (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
 */
export function xaBeWasmOp(op: unknown, want: unknown, boxed: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const tag = xaAirVOpTag(op);
  const a1 = xaAirVOpArg1(op);
  if (al_eq(tag, sym("var"))) {
    return cons(xaBeWasmConv(xaBeWasmLvt(a1, fx_2), want, xaObjWasmLocalGet(xaBeWasmLoc(a1, fx_2), acc)), mc);
  } else if (al_eq(tag, sym("imm-i"))) {
    if (al_truthy(boxed)) {
      const r = xaBeWasmIntVal(a1, mc, acc);
      return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
    } else if ((want === 127n)) {
      return cons(xaObjWasmI32Const(a1, acc), mc);
    } else if ((want === 124n)) {
      return cons(xaObjWasmF64ConstBits(xaBeA64F64ToBits(f64(a1)), acc), mc);
    } else if ((want === 125n)) {
      return cons(cons(182n, xaObjWasmF64ConstBits(xaBeA64F64ToBits(f64(a1)), acc)), mc);
    } else {
      return cons(xaObjWasmI64Const(a1, acc), mc);
    }
  } else if (al_eq(tag, sym("imm-f"))) {
    const bits = xaBeWasmFbits(a1);
    if (al_truthy(boxed)) {
      const r = xaBeWasmStaticF64Box(bits, mc, acc);
      return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
    } else if ((want === 124n)) {
      return cons(xaObjWasmF64ConstBits(bits, acc), mc);
    } else if ((want === 125n)) {
      return cons(cons(182n, xaObjWasmF64ConstBits(bits, acc)), mc);
    } else if ((want === 127n)) {
      return cons(xaObjWasmI32Const(al_mod(bits, 4294967296n), acc), mc);
    } else {
      return cons(xaObjWasmI64Const(bits, acc), mc);
    }
  } else if (al_eq(tag, sym("imm-nil"))) {
    return cons(xaBeWasmConv(126n, want, xaObjWasmI64Const(7n, acc)), mc);
  } else if (al_eq(tag, sym("imm-t"))) {
    return cons(xaBeWasmConv(126n, want, xaBeWasmLoadCell("rt_val_t", acc)), mc);
  } else if (al_eq(tag, sym("imm-sym"))) {
    const r = xaBeWasmSymConst(al_str(a1), mc, acc);
    return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
  } else if (al_eq(tag, sym("imm-str"))) {
    const r = xaBeWasmStrConst(a1, mc, acc);
    return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
  } else if (al_eq(tag, sym("imm-data"))) {
    const r = xaBeWasmDataConst(a1, boxed, fx_2, mc, acc);
    return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
  } else {
    throw new Error(("xa-be-wasm: unsupported operand " + al_str(op)));
  }
}

/** Push a list of operands converted to the given valtype list (raw immediates). */
export function xaBeWasmOps(ops: unknown, wants: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return cons(acc, mc);
  } else if ((wants === null)) {
    throw new Error(("xa-be-wasm: too many call arguments in " + al_str(fx_2.get("name"))));
  } else {
    const r = xaBeWasmOp(head(ops), head(wants), null, fx_2, mc, acc);
    return xaBeWasmOps(tail(ops), tail(wants), fx_2, tail(r), head(r));
  }
}

/** Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name`. */
export function xaBeWasmSet(name: unknown, from: unknown, fx_2: unknown, acc: unknown): unknown {
  return xaObjWasmLocalSet(xaBeWasmLoc(name, fx_2), xaBeWasmConv(from, xaBeWasmLvt(name, fx_2), acc));
}

/** Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types). */
export function xaBeWasmWrap(ty: unknown, acc: unknown): unknown {
  if (al_equal(ty, "i8")) {
    return cons(194n, acc);
  } else if (al_equal(ty, "i16")) {
    return cons(195n, acc);
  } else if (al_equal(ty, "i32")) {
    return cons(196n, acc);
  } else {
    return acc;
  }
}

/** Byte mask for zero-extending a narrow source type (nil for 64-bit types). */
export function xaBeWasmZmask(ty: unknown): unknown {
  if (al_equal(ty, "i8")) {
    return 255n;
  } else if (al_equal(ty, "i16")) {
    return 65535n;
  } else if (al_equal(ty, "i32")) {
    return 4294967295n;
  } else {
    return null;
  }
}

/** Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8). */
export function xaBeWasmMemWidth(ty: unknown): unknown {
  if ((al_equal(ty, "i8") || al_equal(ty, "b1"))) {
    return 1n;
  } else if (al_equal(ty, "i16")) {
    return 2n;
  } else if ((al_equal(ty, "i32") || al_equal(ty, "f32"))) {
    return 4n;
  } else if (al_equal(ty, "vec")) {
    return 16n;
  } else {
    return 8n;
  }
}

/**
 * Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes (its width plus any
 * static memarg offset). An address below 4 KiB, or one whose last byte lies past memory, raises the recoverable
 * memory-fault error (rt_wasm_oob_trap leaves through the exit tag) instead of an uncatchable wasm trap, so export-c
 * wrappers still unwind their shadow frames, arenas and FFI buffers. The test is (addr - 4096) >u ($memlim4k - nb);
 * $memlim4k is always far above nb, so the right side cannot wrap.
 */
export function xaBeWasmChkAddr(nb: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const ta = fx_2.get("ta");
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalTee(ta, __th_1);
  const __th_3 = xaObjWasmI64Const(4096n, __th_2);
  const __th_4 = xaObjWasmOp(125n, __th_3);
  const __th_5 = xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_4);
  const __th_6 = xaBeWasmChkSpan(nb, __th_5);
  const __th_7 = xaObjWasmIf(64n, __th_6);
  const __th_8 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_7);
  const __th_9 = xaObjWasmUnreachable(__th_8);
  const __th_10 = xaObjWasmEnd(__th_9);
  const __th_11 = xaObjWasmLocalGet(ta, __th_10);
  return xaObjWasmOp(167n, __th_11);
}

/**
 * Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
 * traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
 */
export function xaBeWasmChkSpan(nb: unknown, acc: unknown): unknown {
  if ((nb <= 1n)) {
    return xaObjWasmOp(90n, acc);
  } else {
    const __th_1 = acc;
    const __th_2 = xaObjWasmI64Const(nb, __th_1);
    const __th_3 = xaObjWasmOp(125n, __th_2);
    return xaObjWasmOp(86n, __th_3);
  }
}

/**
 * Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
 * accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
 */
export function xaBeWasmChkRange(n: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet(fx_2.get("ta"), __th_1);
  const __th_3 = xaObjWasmI64Const(4096n, __th_2);
  const __th_4 = xaObjWasmOp(125n, __th_3);
  const __th_5 = xaObjWasmLocalGet(n, __th_4);
  const __th_6 = xaObjWasmOp(124n, __th_5);
  const __th_7 = xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_6);
  const __th_8 = xaObjWasmOp(86n, __th_7);
  const __th_9 = xaObjWasmIf(64n, __th_8);
  const __th_10 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_9);
  const __th_11 = xaObjWasmUnreachable(__th_10);
  return xaObjWasmEnd(__th_11);
}

/** Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access. */
export function xaBeWasmAddr(base: unknown, off: unknown, nb: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
  const r1 = (
    (al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))
      ? r0
      : (() => {
        const r = xaBeWasmOp(off, 126n, null, fx_2, tail(r0), head(r0));
        return cons(cons(124n, head(r)), tail(r));
      })()
  );
  return cons(xaBeWasmChkAddr(nb, fx_2, tail(r1), head(r1)), tail(r1));
}

/** Push the i32 address base + idx*scale + off, checked for an nb-byte access. */
export function xaBeWasmAddrx(base: unknown, idx: unknown, scale: unknown, off: unknown, nb: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
  const r1 = xaBeWasmOp(idx, 126n, null, fx_2, tail(r0), head(r0));
  const r2 = xaBeWasmOp(scale, 126n, null, fx_2, tail(r1), head(r1));
  const a2 = cons(124n, cons(126n, head(r2)));
  const r3 = xaBeWasmOp(off, 126n, null, fx_2, tail(r2), a2);
  return cons(xaBeWasmChkAddr(nb, fx_2, tail(r3), cons(124n, head(r3))), tail(r3));
}

/** Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype. */
export function xaBeWasmLoadTy(ty: unknown, acc: unknown): unknown {
  if (al_equal(ty, "f64")) {
    return xaObjWasmMem(43n, 3n, 0n, acc);
  } else if (al_equal(ty, "f32")) {
    return xaObjWasmMem(42n, 2n, 0n, acc);
  } else if (al_equal(ty, "i32")) {
    return xaObjWasmMem(52n, 2n, 0n, acc);
  } else if (al_equal(ty, "i16")) {
    return xaObjWasmMem(50n, 1n, 0n, acc);
  } else if (al_equal(ty, "i8")) {
    return xaObjWasmMem(48n, 0n, 0n, acc);
  } else if (al_equal(ty, "b1")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmMem(45n, 0n, 0n, __th_1);
    const __th_3 = xaObjWasmI32Const(0n, __th_2);
    return xaObjWasmOp(71n, __th_3);
  } else if (al_equal(ty, "vec")) {
    return xaObjWasmUleb(0n, xaObjWasmUleb(4n, xaObjWasmUleb(0n, cons(253n, acc))));
  } else {
    return xaObjWasmMem(41n, 3n, 0n, acc);
  }
}

/** Emit a typed store of (i32 address, value) on the stack. */
export function xaBeWasmStoreTy(ty: unknown, acc: unknown): unknown {
  if (al_equal(ty, "f64")) {
    return xaObjWasmMem(57n, 3n, 0n, acc);
  } else if (al_equal(ty, "f32")) {
    return xaObjWasmMem(56n, 2n, 0n, acc);
  } else if (al_equal(ty, "i32")) {
    return xaObjWasmMem(62n, 2n, 0n, acc);
  } else if (al_equal(ty, "i16")) {
    return xaObjWasmMem(61n, 1n, 0n, acc);
  } else if (al_equal(ty, "i8")) {
    return xaObjWasmMem(60n, 0n, 0n, acc);
  } else if (al_equal(ty, "b1")) {
    return xaObjWasmMem(58n, 0n, 0n, acc);
  } else if (al_equal(ty, "vec")) {
    return xaObjWasmUleb(0n, xaObjWasmUleb(4n, xaObjWasmUleb(11n, cons(253n, acc))));
  } else {
    return xaObjWasmMem(55n, 3n, 0n, acc);
  }
}

/** Valtype produced by xa-be-wasm-load-ty for an AIR memory type. */
export function xaBeWasmMemVt(ty: unknown): unknown {
  if (al_equal(ty, "f64")) {
    return 124n;
  } else if (al_equal(ty, "f32")) {
    return 125n;
  } else if (al_equal(ty, "b1")) {
    return 127n;
  } else if (al_equal(ty, "vec")) {
    return 123n;
  } else {
    return 126n;
  }
}

/** Extract the AIR type name of an (imm-type T) first operand, or nil. */
export function xaBeWasmImmType(args: unknown): unknown {
  if ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")))) {
    return xaBeWasmTyname(xaAirVOpArg1(head(args)));
  } else {
    return null;
  }
}

/** Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name. */
export function xaBeWasmFnInfo(name: unknown, mc: unknown): unknown {
  return mc.get("fns").get(name);
}

/** Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc). */
export function xaBeWasmThunkSlot(name: unknown, mc: unknown): unknown {
  const hit = mc.get("thunks").get(name);
  if ((!(hit === null))) {
    return cons(hit, mc);
  } else if ((xaBeWasmFnInfo(name, mc) === null)) {
    throw new Error(("xa-be-wasm: address of unknown function " + al_str(name)));
  } else {
    const k = al_wrap((mc.get("nthunk") + 1n));
    return cons(
      k,
      (() => {
        const __th_1 = mc;
        const __th_2 = xaBeWasmMput("nthunk", k, __th_1);
        const __th_3 = xaBeWasmMput("thunks", mapPut(mc.get("thunks"), name, k), __th_2);
        return xaBeWasmMput("thunk-ord", cons(name, mc.get("thunk-ord")), __th_3);
      })()
    );
  }
}

/** Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels. */
export function xaBeWasmCodeLblName(lbl: unknown, mc: unknown): unknown {
  const nm = mc.get("lbl2name").get(lbl);
  if ((!(nm === null))) {
    return nm;
  } else if ((!(xaBeWasmFnInfo(lbl, mc) === null))) {
    return lbl;
  } else {
    return null;
  }
}

/** Spill the given val names to their shadow slots. */
export function xaBeWasmSpill(names: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const k = fx_2.get("slots").get(head(names));
    return xaBeWasmSpill(tail(names), fx_2, (() => {
      const __th_1 = acc;
      const __th_2 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_1);
      const __th_3 = xaObjWasmLocalGet(xaBeWasmLoc(head(names), fx_2), __th_2);
      return xaObjWasmMem(55n, 3n, al_wrap((8n * k)), __th_3);
    })());
  }
}

/** Reload the given val names from their shadow slots (the GC may have moved them). */
export function xaBeWasmReload(names: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const k = fx_2.get("slots").get(head(names));
    return xaBeWasmReload(tail(names), fx_2, (() => {
      const __th_1 = acc;
      const __th_2 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_1);
      const __th_3 = xaObjWasmMem(41n, 3n, al_wrap((8n * k)), __th_2);
      const __th_4 = xaObjWasmLocalSet(xaBeWasmLoc(head(names), fx_2), __th_3);
      const __th_5 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_4);
      const __th_6 = xaObjWasmI64Const(0n, __th_5);
      return xaObjWasmMem(55n, 3n, al_wrap((8n * k)), __th_6);
    })());
  }
}

/** Val names live across the safepoint at (bi, ii). */
export function xaBeWasmAcross(bi: unknown, ii: unknown, fx_2: unknown): unknown {
  return fx_2.get("across").get(al_wrap((al_wrap((bi * 100000n)) + ii)));
}

/** Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K. */
export function xaBeWasmStage(args: unknown, j: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(acc, mc);
  } else {
    const a0 = xaObjWasmLocalGet(fx_2.get("tsb"), acc);
    const r = xaBeWasmOp(head(args), 126n, null, fx_2, mc, a0);
    const a1 = xaObjWasmMem(55n, 3n, al_wrap((8n * al_wrap((fx_2.get("K") + j)))), head(r));
    return xaBeWasmStage(tail(args), al_wrap((j + 1n)), fx_2, tail(r), a1);
  }
}

/** Push the i32 argv pointer of the stage area. */
export function xaBeWasmArgv32(fx_2: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_1);
  const __th_3 = xaObjWasmI32Const(al_wrap((8n * fx_2.get("K"))), __th_2);
  return xaObjWasmOp(106n, __th_3);
}

/** Clear expired stage roots after their consumer returns, without disturbing the primary result. */
export function xaBeWasmClearStage(n: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaBeWasmArgv32(fx_2, __th_1);
    const __th_3 = xaObjWasmI32Const(0n, __th_2);
    const __th_4 = xaObjWasmI32Const(al_wrap((n * 8n)), __th_3);
    return xaObjWasmMemoryFill(__th_4);
  }
}

/** Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals. */
export function xaBeWasmRecv(dsts: unknown, pvt: unknown, fixedN: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    if ((pvt === null)) {
      return acc;
    } else {
      return xaObjWasmDrop(acc);
    }
  } else {
    const a0 = (
      (pvt === null)
        ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, xaObjWasmI64Const(7n, acc))
        : xaBeWasmSet(xaAirVDstName(head(dsts)), pvt, fx_2, acc)
    );
    return xaBeWasmRecvExtra(tail(dsts), 1n, fixedN, fx_2, a0);
  }
}

/** Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k). */
export function xaBeWasmRecvExtra(dsts: unknown, k: unknown, fixedN: unknown, fx_2: unknown, acc: unknown): unknown {
  if (((dsts === null) || (k > 7n))) {
    return acc;
  } else {
    const nm = xaAirVDstName(head(dsts));
    const a1 = (
      ((!(fixedN === null)) && (fixedN > k))
        ? xaObjWasmGlobalGet(xaBeWasmGMv(k), acc)
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaObjWasmGlobalGet(xaBeWasmGMvn(), __th_1);
          const __th_3 = xaObjWasmI32Const(k, __th_2);
          const __th_4 = xaObjWasmOp(74n, __th_3);
          const __th_5 = xaObjWasmIf(126n, __th_4);
          const __th_6 = xaObjWasmGlobalGet(xaBeWasmGMv(k), __th_5);
          const __th_7 = xaObjWasmElse(__th_6);
          const __th_8 = xaObjWasmI64Const(7n, __th_7);
          return xaObjWasmEnd(__th_8);
        })()
    );
    return xaBeWasmRecvExtra(tail(dsts), al_wrap((k + 1n)), fixedN, fx_2, xaBeWasmSet(nm, 126n, fx_2, a1));
  }
}

/** Wasm param valtypes of a callable record. */
export function xaBeWasmInfoPvts(info: unknown): unknown {
  return xaBeWasmTysToVts(nth(1n, info), null);
}

/** Map a list of AIR types to valtypes. */
export function xaBeWasmTysToVts(tys: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmTysToVts(tail(tys), cons(xaBeWasmVt(head(tys)), acc));
  }
}

/** Wasm primary result valtype of a callable record (nil when void). */
export function xaBeWasmInfoRvt(info: unknown): unknown {
  const rs = nth(2n, info);
  if ((rs === null)) {
    return null;
  } else {
    return xaBeWasmVt(head(rs));
  }
}

/** Fixed result count of a callable record (nil when var-results). */
export function xaBeWasmInfoNres(info: unknown): unknown {
  if (al_truthy(nth(3n, info))) {
    return null;
  } else {
    return xaListLen(nth(2n, info));
  }
}

/** Is runtime routine `nm` called with the variadic (argc, argv) ABI? */
export function xaBeWasmVariadicP(nm: unknown, mc: unknown): unknown {
  const info = xaBeWasmFnInfo(nm, mc);
  return (
    (!(info === null))
      ? (al_truthy(xaBeA64RtVariadicP(nm)) ? al_bool((xaListLen(nth(1n, info)) === 2n)) : null)
      : null
  );
}

/**
 * Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
 * Leaves the primary result on the stack; returns (acc mc pvt info).
 */
export function xaBeWasmEmitCallCore(nm: unknown, cargs: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const info = xaBeWasmFnInfo(nm, mc);
  if ((info === null)) {
    throw new Error(("unsupported on wasm32: call to unknown function " + al_str(nm)));
  } else if (al_truthy(xaBeWasmVariadicP(nm, mc))) {
    const r = xaBeWasmStage(cargs, 0n, fx_2, mc, acc);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaObjWasmI64Const(xaListLen(cargs), __th_1);
      const __th_3 = xaBeWasmArgv32(fx_2, __th_2);
      const __th_4 = xaObjWasmOp(173n, __th_3);
      return xaObjWasmCall(nth(0n, info), __th_4);
    })();
    return [xaBeWasmClearStage(xaListLen(cargs), fx_2, a1), tail(r), xaBeWasmInfoRvt(info), info];
  } else {
    const pv = xaBeWasmInfoPvts(info);
    const _ = (
      (!(xaListLen(pv) === xaListLen(cargs)))
        ? (() => { throw new Error(("xa-be-wasm: arity mismatch calling " + (al_str(nm) + (" from " + al_str(fx_2.get("name")))))); })()
        : true
    );
    const r = xaBeWasmOps(cargs, pv, fx_2, mc, acc);
    return [xaObjWasmCall(nth(0n, info), head(r)), tail(r), xaBeWasmInfoRvt(info), info];
  }
}

/** Lower call / call.u / call.rt: spill live vals, call, receive results, reload. */
export function xaBeWasmEmitCall(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const nm = xaAirVCalleeName(args);
  const sp = xaBeWasmSafepointP(ins);
  const xs = (al_truthy(sp) ? xaBeWasmAcross(bi, ii, fx_2) : null);
  const a0 = xaBeWasmSpill(xs, fx_2, acc);
  const cr = xaBeWasmEmitCallCore(nm, tail(args), fx_2, mc, a0);
  const a1 = xaBeWasmRecv(xaAirInstDsts(ins), nth(2n, cr), xaBeWasmInfoNres(nth(3n, cr)), fx_2, nth(0n, cr));
  return cons(xaBeWasmReload(xs, fx_2, a1), nth(1n, cr));
}

/** Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args. */
export function xaBeWasmCloCallee(clo: unknown, argc: unknown, tailP: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(clo, 126n, null, fx_2, mc, acc);
  const ta = fx_2.get("ta");
  const a1 = (() => {
    const __th_1 = head(r);
    const __th_2 = xaObjWasmLocalTee(ta, __th_1);
    const __th_3 = xaObjWasmI64Const(7n, __th_2);
    const __th_4 = xaObjWasmOp(131n, __th_3);
    const __th_5 = xaObjWasmI64Const(4n, __th_4);
    const __th_6 = xaObjWasmOp(82n, __th_5);
    const __th_7 = xaObjWasmIf(64n, __th_6);
    const __th_8 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_err_notfn", mc)), __th_7);
    const __th_9 = xaObjWasmUnreachable(__th_8);
    const __th_10 = xaObjWasmEnd(__th_9);
    const __th_11 = xaObjWasmLocalGet(ta, __th_10);
    const __th_12 = xaBeWasmCloArgv(tailP, fx_2, __th_11);
    const __th_13 = xaObjWasmI32Const(argc, __th_12);
    const __th_14 = xaObjWasmLocalGet(ta, __th_13);
    const __th_15 = xaObjWasmI64Const(-8n, __th_14);
    const __th_16 = xaObjWasmOp(131n, __th_15);
    const __th_17 = xaBeWasmChkAddr(16n, fx_2, mc, __th_16);
    const __th_18 = xaObjWasmMem(41n, 3n, 8n, __th_17);
    return xaObjWasmOp(167n, __th_18);
  })();
  return cons(a1, tail(r));
}

/** Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame. */
export function xaBeWasmCloArgv(tailP: unknown, fx_2: unknown, acc: unknown): unknown {
  if (al_truthy(tailP)) {
    return xaBeWasmAddr32("rt_wasm_tail_argv", 0n, acc);
  } else {
    return xaBeWasmArgv32(fx_2, acc);
  }
}

/** Lower call.clo / h.mv.call through the uniform closure signature. */
export function xaBeWasmEmitCallClo(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const cargs = tail(args);
  const xs = xaBeWasmAcross(bi, ii, fx_2);
  const a0 = xaBeWasmSpill(xs, fx_2, acc);
  const r1 = xaBeWasmStage(cargs, 0n, fx_2, mc, a0);
  const r2 = xaBeWasmCloCallee(head(args), xaListLen(cargs), null, fx_2, tail(r1), head(r1));
  const a3 = xaObjWasmCallIndirect(xaBeWasmCloType(), head(r2));
  const a4 = xaBeWasmRecv(xaAirInstDsts(ins), 126n, null, fx_2, xaBeWasmClearStage(xaListLen(cargs), fx_2, a3));
  return cons(xaBeWasmReload(xs, fx_2, a4), tail(r2));
}

/** Lower l.alloc: inline bump fast path for constant sizes, rt_alloc otherwise; stores the header. */
export function xaBeWasmEmitAlloc(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const opN = nth(0n, args);
  const opH = nth(1n, args);
  const xs = xaBeWasmAcross(bi, ii, fx_2);
  const ta = fx_2.get("ta");
  const tb = fx_2.get("tb");
  const immP = (
    al_eq(xaAirVOpTag(opN), sym("imm-i")) &&
    (al_bool((xaAirVOpArg1(opN) > 0n)) && al_bool((xaAirVOpArg1(opN) <= 536870912n)))
  );
  const slowIdx = nth(0n, xaBeWasmFnInfo("rt_alloc_slow", mc));
  const r0 = (
    al_truthy(immP)
      ? (() => {
        const sz = xaBeWasmAlign(xaAirVOpArg1(opN), 8n);
        return cons(
          (() => {
            const __th_1 = acc;
            const __th_2 = xaObjWasmGlobalGet(xaBeWasmGHp(), __th_1);
            const __th_3 = xaObjWasmI64Const(sz, __th_2);
            const __th_4 = xaObjWasmOp(124n, __th_3);
            const __th_5 = xaObjWasmLocalTee(ta, __th_4);
            const __th_6 = xaObjWasmGlobalGet(xaBeWasmGHl(), __th_5);
            const __th_7 = xaObjWasmOp(88n, __th_6);
            const __th_8 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_7);
            const __th_9 = xaObjWasmOp(69n, __th_8);
            const __th_10 = xaObjWasmOp(113n, __th_9);
            const __th_11 = xaObjWasmIf(126n, __th_10);
            const __th_12 = xaObjWasmGlobalGet(xaBeWasmGHp(), __th_11);
            const __th_13 = xaObjWasmLocalGet(ta, __th_12);
            const __th_14 = xaObjWasmGlobalSet(xaBeWasmGHp(), __th_13);
            const __th_15 = xaObjWasmElse(__th_14);
            const __th_16 = xaBeWasmSpill(xs, fx_2, __th_15);
            const __th_17 = xaObjWasmI64Const(sz, __th_16);
            const __th_18 = xaObjWasmCall(slowIdx, __th_17);
            const __th_19 = xaBeWasmReload(xs, fx_2, __th_18);
            return xaObjWasmEnd(__th_19);
          })(),
          mc
        );
      })()
      : (() => {
        const a1 = xaBeWasmSpill(xs, fx_2, acc);
        const r = xaBeWasmOp(opN, 126n, null, fx_2, mc, a1);
        return cons(
          xaBeWasmReload(xs, fx_2, xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_alloc", mc)), head(r))),
          tail(r)
        );
      })()
  );
  const a2 = (() => {
    const __th_1 = head(r0);
    const __th_2 = xaObjWasmLocalTee(tb, __th_1);
    return xaObjWasmOp(167n, __th_2);
  })();
  const r3 = xaBeWasmOp(opH, 126n, null, fx_2, tail(r0), a2);
  const a4 = (() => {
    const __th_1 = head(r3);
    const __th_2 = xaObjWasmMem(55n, 3n, 0n, __th_1);
    return xaObjWasmLocalGet(tb, __th_2);
  })();
  return cons(xaBeWasmSet(xaAirVDstName(head(xaAirInstDsts(ins))), 126n, fx_2, a4), tail(r3));
}

/** Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill. */
export function xaBeWasmEmitAllocFill(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const opN = nth(0n, args);
  const opH = nth(1n, args);
  const opV = nth(2n, args);
  const xs = xaBeWasmAcross(bi, ii, fx_2);
  const tb = fx_2.get("tb");
  const vfill = (
    al_eq(xaAirVOpTag(opV), sym("var"))
      ? xaBeWasmValP(xaAirVOpArg1(opV), fx_2.get("valtbl"))
      : null
  );
  const wbs = (
    (al_eq(xaAirVOpTag(opH), sym("imm-i")) && (al_mod(xaAirVOpArg1(opH), 256n) === 104n))
      ? 16n
      : 8n
  );
  const a1 = xaBeWasmSpill(xs, fx_2, acc);
  const r1 = xaBeWasmOp(opN, 126n, null, fx_2, mc, a1);
  const a2 = (() => {
    const __th_1 = head(r1);
    const __th_2 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_alloc", mc)), __th_1);
    const __th_3 = xaBeWasmReload(xs, fx_2, __th_2);
    const __th_4 = xaObjWasmLocalTee(tb, __th_3);
    return xaObjWasmOp(167n, __th_4);
  })();
  const r2 = xaBeWasmOp(opH, 126n, null, fx_2, tail(r1), a2);
  const a3 = xaObjWasmLocalGet(tb, xaObjWasmMem(55n, 3n, 0n, head(r2)));
  const r3 = xaBeWasmOp(opN, 126n, null, fx_2, tail(r2), a3);
  const r4 = xaBeWasmOp(opV, 126n, vfill, fx_2, tail(r3), head(r3));
  const a5 = (() => {
    const __th_1 = head(r4);
    const __th_2 = xaObjWasmI64Const(wbs, __th_1);
    const __th_3 = xaObjWasmI64Const((al_truthy(vfill) ? 1n : 0n), __th_2);
    const __th_4 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_alloc_fill", tail(r4))), __th_3);
    return xaObjWasmLocalGet(tb, __th_4);
  })();
  return cons(xaBeWasmSet(xaAirVDstName(head(xaAirInstDsts(ins))), 126n, fx_2, a5), tail(r4));
}

/** Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers. */
export function xaBeWasmEmitCloNew(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const fname = xaAirVCalleeName(args);
  const envs = tail(args);
  const dname = xaAirVDstName(head(xaAirInstDsts(ins)));
  if ((envs === null)) {
    const clbl = xaBeA64CloLbl(fname, fx_2.get("flm"));
    if ((clbl === null)) {
      throw new Error(("unsupported on wasm32: unknown builtin closure " + al_str(fname)));
    } else {
      return cons(xaBeWasmSet(dname, 126n, fx_2, xaBeWasmAddr64(clbl, 4n, acc)), mc);
    }
  } else {
    const nenv = xaListLen(envs);
    const h = fx_2.get("flm").get(fname);
    const arity = ((h === null) ? 0n : nth(2n, h));
    const tnm = (
      ((!(xaBeWasmFnInfo(fname, mc) === null)) || (h === null))
        ? fname
        : xaBeWasmCodeLblName(nth(0n, h), mc)
    );
    const sr = xaBeWasmThunkSlot(((tnm === null) ? fname : tnm), mc);
    const xs = xaBeWasmAcross(bi, ii, fx_2);
    const tb = fx_2.get("tb");
    const a1 = (() => {
      const __th_1 = acc;
      const __th_2 = xaBeWasmSpill(xs, fx_2, __th_1);
      const __th_3 = xaObjWasmI64Const(head(sr), __th_2);
      const __th_4 = xaObjWasmI64Const(arity, __th_3);
      const __th_5 = xaObjWasmI64Const(nenv, __th_4);
      const __th_6 = xaObjWasmI64Const(7n, __th_5);
      const __th_7 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_alloc_clo", mc)), __th_6);
      const __th_8 = xaBeWasmReload(xs, fx_2, __th_7);
      return xaObjWasmLocalSet(tb, __th_8);
    })();
    const r = xaBeWasmCloFill(envs, 0n, fx_2, tail(sr), a1);
    return cons(xaBeWasmSet(dname, 126n, fx_2, xaObjWasmLocalGet(tb, head(r))), tail(r));
  }
}

/** Store closure captures at tagged offset 36+8i through the rt_rem_slot barrier. */
export function xaBeWasmCloFill(envs: unknown, i: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((envs === null)) {
    return cons(acc, mc);
  } else {
    const tb = fx_2.get("tb");
    const a0 = (() => {
      const __th_1 = acc;
      const __th_2 = xaObjWasmLocalGet(tb, __th_1);
      return xaObjWasmOp(167n, __th_2);
    })();
    const r = xaBeWasmOp(head(envs), 126n, null, fx_2, mc, a0);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaObjWasmMem(55n, 3n, al_wrap((36n + al_wrap((8n * i)))), __th_1);
      const __th_3 = xaObjWasmLocalGet(tb, __th_2);
      const __th_4 = xaObjWasmI64Const(al_wrap((36n + al_wrap((8n * i)))), __th_3);
      return xaObjWasmOp(124n, __th_4);
    })();
    const r2 = xaBeWasmOp(head(envs), 126n, null, fx_2, tail(r), a1);
    const a2 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_rem_slot", mc)), head(r2));
    return xaBeWasmCloFill(tail(envs), al_wrap((i + 1n)), fx_2, tail(r2), a2);
  }
}

/** Push both operands of a binary op converted to valtype vt. */
export function xaBeWasmOp2(args: unknown, vt: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(nth(0n, args), vt, null, fx_2, mc, acc);
  return xaBeWasmOp(nth(1n, args), vt, null, fx_2, tail(r0), head(r0));
}

/** Lower a two-operand integer ALU op (i64 opcode, or i32 opcode when the destination is b1), wrapping narrow types. */
export function xaBeWasmAlu(ins: unknown, op64: unknown, op32: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const b1p = al_equal(dt, "b1");
  const r = xaBeWasmOp2(xaAirInstArgs(ins), (al_truthy(b1p) ? 127n : 126n), fx_2, mc, acc);
  if (al_truthy(b1p)) {
    return cons(xaBeWasmSet(dn, 127n, fx_2, cons(op32, head(r))), tail(r));
  } else {
    return cons(xaBeWasmSet(dn, 126n, fx_2, xaBeWasmWrap(dt, cons(op64, head(r)))), tail(r));
  }
}

/** Operand valtype used for an integer compare (i32 when an operand is a b1 value). */
export function xaBeWasmCmpVt(args: unknown, fx_2: unknown): unknown {
  const a = nth(0n, args);
  const b = nth(1n, args);
  if (((al_eq(xaAirVOpTag(a), sym("var")) && (xaBeWasmLvt(xaAirVOpArg1(a), fx_2) === 127n)) ||
    (al_eq(xaAirVOpTag(b), sym("var")) && (xaBeWasmLvt(xaAirVOpArg1(b), fx_2) === 127n)))) {
    return 127n;
  } else {
    return 126n;
  }
}

/** Lower an integer compare producing b1. */
export function xaBeWasmCmp(ins: unknown, op64: unknown, op32: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const vt = xaBeWasmCmpVt(args, fx_2);
  const r = xaBeWasmOp2(args, vt, fx_2, mc, acc);
  const dn = xaAirVDstName(head(xaAirInstDsts(ins)));
  return cons(xaBeWasmSet(dn, 127n, fx_2, cons(((vt === 127n) ? op32 : op64), head(r))), tail(r));
}

/** Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap). */
export function xaBeWasmShift(ins: unknown, kind: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx_2, mc, acc);
  const zm = xaBeWasmZmask(dt);
  const a1 = ((al_equal(kind, "shr") && (!(zm === null))) ? cons(131n, xaObjWasmI64Const(zm, head(r0))) : head(r0));
  const r1 = xaBeWasmOp(nth(1n, args), 126n, null, fx_2, tail(r0), a1);
  const opc = (al_equal(kind, "shl") ? 134n : (al_equal(kind, "shr") ? 136n : 135n));
  return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx_2, xaBeWasmWrap(dt, cons(opc, head(r1)))), tail(r1));
}

/** Lower overflow-checked and carry ops producing (result, flag). */
export function xaBeWasmOvf(ins: unknown, kind: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const rn = xaAirVDstName(nth(0n, dsts));
  const fn0 = ((xaListLen(dsts) >= 2n) ? xaAirVDstName(nth(1n, dsts)) : null);
  const ta = fx_2.get("ta");
  const tb = fx_2.get("tb");
  const tc = fx_2.get("tc");
  const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx_2, mc, acc);
  const a0 = xaObjWasmLocalSet(ta, head(r0));
  const r1 = xaBeWasmOp(nth(1n, args), 126n, null, fx_2, tail(r0), a0);
  const a1 = xaObjWasmLocalSet(tb, head(r1));
  const a2 = (al_equal(kind, "add") ? (() => {
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet(tb, __th_2);
    const __th_4 = xaObjWasmOp(124n, __th_3);
    const __th_5 = xaObjWasmLocalTee(tc, __th_4);
    const __th_6 = xaObjWasmLocalGet(ta, __th_5);
    const __th_7 = xaObjWasmOp(133n, __th_6);
    const __th_8 = xaObjWasmLocalGet(tc, __th_7);
    const __th_9 = xaObjWasmLocalGet(tb, __th_8);
    const __th_10 = xaObjWasmOp(133n, __th_9);
    const __th_11 = xaObjWasmOp(131n, __th_10);
    const __th_12 = xaObjWasmI64Const(0n, __th_11);
    return xaObjWasmOp(83n, __th_12);
  })() : (al_equal(kind, "sub") ? (() => {
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet(tb, __th_2);
    const __th_4 = xaObjWasmOp(125n, __th_3);
    const __th_5 = xaObjWasmLocalSet(tc, __th_4);
    const __th_6 = xaObjWasmLocalGet(ta, __th_5);
    const __th_7 = xaObjWasmLocalGet(tb, __th_6);
    const __th_8 = xaObjWasmOp(133n, __th_7);
    const __th_9 = xaObjWasmLocalGet(ta, __th_8);
    const __th_10 = xaObjWasmLocalGet(tc, __th_9);
    const __th_11 = xaObjWasmOp(133n, __th_10);
    const __th_12 = xaObjWasmOp(131n, __th_11);
    const __th_13 = xaObjWasmI64Const(0n, __th_12);
    return xaObjWasmOp(83n, __th_13);
  })() : (al_equal(kind, "addc") ? (() => {
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet(tb, __th_2);
    const __th_4 = xaObjWasmOp(124n, __th_3);
    const __th_5 = xaObjWasmLocalTee(tc, __th_4);
    const __th_6 = xaObjWasmLocalGet(ta, __th_5);
    return xaObjWasmOp(84n, __th_6);
  })() : (al_equal(kind, "subc") ? (() => {
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet(tb, __th_2);
    const __th_4 = xaObjWasmOp(125n, __th_3);
    const __th_5 = xaObjWasmLocalSet(tc, __th_4);
    const __th_6 = xaObjWasmLocalGet(ta, __th_5);
    const __th_7 = xaObjWasmLocalGet(tb, __th_6);
    return xaObjWasmOp(84n, __th_7);
  })() : (() => {
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet(tb, __th_2);
    const __th_4 = xaObjWasmOp(126n, __th_3);
    const __th_5 = xaObjWasmLocalSet(tc, __th_4);
    const __th_6 = xaObjWasmLocalGet(ta, __th_5);
    const __th_7 = xaObjWasmOp(80n, __th_6);
    const __th_8 = xaObjWasmIf(127n, __th_7);
    const __th_9 = xaObjWasmI32Const(0n, __th_8);
    const __th_10 = xaObjWasmElse(__th_9);
    const __th_11 = xaObjWasmLocalGet(ta, __th_10);
    const __th_12 = xaObjWasmI64Const(-1n, __th_11);
    const __th_13 = xaObjWasmOp(81n, __th_12);
    const __th_14 = xaObjWasmIf(127n, __th_13);
    const __th_15 = xaObjWasmLocalGet(tb, __th_14);
    const __th_16 = xaObjWasmI64Const(-9223372036854775808n, __th_15);
    const __th_17 = xaObjWasmOp(81n, __th_16);
    const __th_18 = xaObjWasmElse(__th_17);
    const __th_19 = xaObjWasmLocalGet(tc, __th_18);
    const __th_20 = xaObjWasmLocalGet(ta, __th_19);
    const __th_21 = xaObjWasmOp(127n, __th_20);
    const __th_22 = xaObjWasmLocalGet(tb, __th_21);
    const __th_23 = xaObjWasmOp(82n, __th_22);
    const __th_24 = xaObjWasmEnd(__th_23);
    return xaObjWasmEnd(__th_24);
  })()))));
  const a3 = ((fn0 === null) ? xaObjWasmDrop(a2) : xaBeWasmSet(fn0, 127n, fx_2, a2));
  const a4 = xaBeWasmSet(rn, 126n, fx_2, xaObjWasmLocalGet(tc, a3));
  return cons(a4, tail(r1));
}

/** Lower l.sdiv/l.udiv/l.srem/l.urem with div0 trap and MIN/-1 -> MIN (rem 0) semantics. */
export function xaBeWasmDivrem(ins: unknown, kind: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const zm = xaBeWasmZmask(dt);
  const unsigned = (al_equal(kind, "udiv") || al_equal(kind, "urem"));
  const ta = fx_2.get("ta");
  const tb = fx_2.get("tb");
  const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx_2, mc, acc);
  const a0 = xaObjWasmLocalSet(
    ta,
    (
      (al_truthy(unsigned) && al_truthy(zm))
        ? cons(131n, xaObjWasmI64Const(zm, head(r0)))
        : head(r0)
    )
  );
  const r1 = xaBeWasmOp(nth(1n, args), 126n, null, fx_2, tail(r0), a0);
  const a1 = xaObjWasmLocalSet(
    tb,
    (
      (al_truthy(unsigned) && al_truthy(zm))
        ? cons(131n, xaObjWasmI64Const(zm, head(r1)))
        : head(r1)
    )
  );
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(tb, __th_1);
    const __th_3 = xaObjWasmOp(80n, __th_2);
    const __th_4 = xaObjWasmIf(64n, __th_3);
    const __th_5 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_div_zero", mc)), __th_4);
    const __th_6 = xaObjWasmUnreachable(__th_5);
    return xaObjWasmEnd(__th_6);
  })();
  const a3 = (al_equal(kind, "udiv") ? (() => {
    const __th_1 = a2;
    const __th_2 = xaObjWasmLocalGet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet(tb, __th_2);
    return xaObjWasmOp(128n, __th_3);
  })() : (al_equal(kind, "urem") ? (() => {
    const __th_1 = a2;
    const __th_2 = xaObjWasmLocalGet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet(tb, __th_2);
    return xaObjWasmOp(130n, __th_3);
  })() : (() => {
    const __th_1 = a2;
    const __th_2 = xaObjWasmLocalGet(tb, __th_1);
    const __th_3 = xaObjWasmI64Const(-1n, __th_2);
    const __th_4 = xaObjWasmOp(81n, __th_3);
    const __th_5 = xaObjWasmIf(126n, __th_4);
    const __th_6 = xaObjWasmI64Const(0n, __th_5);
    const __th_7 = xaObjWasmLocalGet(ta, __th_6);
    const __th_8 = xaObjWasmOp(125n, __th_7);
    const __th_9 = xaBeWasmSdivM1Fix(kind, __th_8);
    const __th_10 = xaObjWasmElse(__th_9);
    const __th_11 = xaObjWasmLocalGet(ta, __th_10);
    const __th_12 = xaObjWasmLocalGet(tb, __th_11);
    const __th_13 = xaObjWasmOp((al_equal(kind, "sdiv") ? 127n : 129n), __th_12);
    return xaObjWasmEnd(__th_13);
  })()));
  return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx_2, xaBeWasmWrap(dt, a3)), tail(r1));
}

/** For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN). */
export function xaBeWasmSdivM1Fix(kind: unknown, acc: unknown): unknown {
  if (al_equal(kind, "srem")) {
    return xaObjWasmI64Const(0n, xaObjWasmDrop(acc));
  } else {
    return acc;
  }
}

/** Lower a float binary op on f64 or f32 by destination type. */
export function xaBeWasmFbin(ins: unknown, o64: unknown, o32: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const d = head(xaAirInstDsts(ins));
  const f32p = al_equal(xaBeWasmTyname(xaAirVDstType(d)), "f32");
  const vt = (al_truthy(f32p) ? 125n : 124n);
  const r = xaBeWasmOp2(xaAirInstArgs(ins), vt, fx_2, mc, acc);
  return cons(xaBeWasmSet(xaAirVDstName(d), vt, fx_2, cons((al_truthy(f32p) ? o32 : o64), head(r))), tail(r));
}

/** Lower l.fcmp (pred a b) producing b1, covering ordered and unordered IEEE predicates. */
export function xaBeWasmFcmp(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasPred = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")));
  const p0 = (al_truthy(hasPred) ? stringDowncase(xaAirVOpArg1(head(args))) : "eq");
  const pred = (al_equal(p0, "==") ? "eq" : (al_equal(p0, "!=") ? "une" : (al_equal(p0, "<") ? "olt" : (al_equal(p0, "<=") ? "ole" : (al_equal(p0, ">") ? "ogt" : (al_equal(p0, ">=") ? "oge" : p0))))));
  const rem = (al_truthy(hasPred) ? tail(args) : args);
  const f32p = (
    al_equal(xaBeWasmOpty(nth(0n, rem), fx_2), "f32") ||
    al_equal(xaBeWasmOpty(nth(1n, rem), fx_2), "f32")
  );
  const vt = (al_truthy(f32p) ? 125n : 124n);
  const tf = (al_truthy(f32p) ? fx_2.get("tg") : fx_2.get("tf"));
  const tf2 = (al_truthy(f32p) ? fx_2.get("tg2") : fx_2.get("tf2"));
  const r0 = xaBeWasmOp(nth(0n, rem), vt, null, fx_2, mc, acc);
  const a0 = xaObjWasmLocalSet(tf, head(r0));
  const r1 = xaBeWasmOp(nth(1n, rem), vt, null, fx_2, tail(r0), a0);
  const a1 = xaObjWasmLocalSet(tf2, head(r1));
  const o = (al_truthy(f32p) ? -6n : 0n);
  const ab = xaObjWasmLocalGet(tf2, xaObjWasmLocalGet(tf, null));
  const a2 = ((al_equal(pred, "eq") || al_equal(pred, "oeq")) ? xaBeWasmAccAppend(cons((97n + o), ab), a1) : ((al_equal(pred, "ne") || al_equal(pred, "une")) ? xaBeWasmAccAppend(cons((98n + o), ab), a1) : ((al_equal(pred, "lt") || al_equal(pred, "olt")) ? xaBeWasmAccAppend(cons((99n + o), ab), a1) : ((al_equal(pred, "gt") || al_equal(pred, "ogt")) ? xaBeWasmAccAppend(cons((100n + o), ab), a1) : ((al_equal(pred, "le") || al_equal(pred, "ole")) ? xaBeWasmAccAppend(cons((101n + o), ab), a1) : ((al_equal(pred, "ge") || al_equal(pred, "oge")) ? xaBeWasmAccAppend(cons((102n + o), ab), a1) : (al_equal(pred, "ult") ? xaBeWasmAccAppend(cons(69n, cons((102n + o), ab)), a1) : (al_equal(pred, "ule") ? xaBeWasmAccAppend(cons(69n, cons((100n + o), ab)), a1) : (al_equal(pred, "ugt") ? xaBeWasmAccAppend(cons(69n, cons((101n + o), ab)), a1) : (al_equal(pred, "uge") ? xaBeWasmAccAppend(cons(69n, cons((99n + o), ab)), a1) : ((al_equal(pred, "ord") ||
    al_equal(pred, "uno") ||
    al_equal(pred, "ueq") ||
    al_equal(pred, "one")) ? (() => {
    const ord = (() => {
      const __th_1 = null;
      const __th_2 = xaObjWasmLocalGet(tf, __th_1);
      const __th_3 = xaObjWasmLocalGet(tf, __th_2);
      const __th_4 = cons((97n + o), __th_3);
      const __th_5 = xaObjWasmLocalGet(tf2, __th_4);
      const __th_6 = xaObjWasmLocalGet(tf2, __th_5);
      const __th_7 = cons((97n + o), __th_6);
      return cons(113n, __th_7);
    })();
    const one = (() => {
      const __th_1 = null;
      const __th_2 = xaObjWasmLocalGet(tf, __th_1);
      const __th_3 = xaObjWasmLocalGet(tf2, __th_2);
      const __th_4 = cons((99n + o), __th_3);
      const __th_5 = xaObjWasmLocalGet(tf, __th_4);
      const __th_6 = xaObjWasmLocalGet(tf2, __th_5);
      const __th_7 = cons((100n + o), __th_6);
      return cons(114n, __th_7);
    })();
    if (al_equal(pred, "ord")) {
      return xaBeWasmAccAppend(ord, a1);
    } else if (al_equal(pred, "uno")) {
      return xaBeWasmAccAppend(cons(69n, ord), a1);
    } else if (al_equal(pred, "one")) {
      return xaBeWasmAccAppend(one, a1);
    } else {
      return xaBeWasmAccAppend(cons(69n, one), a1);
    }
  })() : (() => { throw new Error(("unsupported on wasm32: fcmp predicate " + pred)); })())))))))))));
  return cons(xaBeWasmSet(xaAirVDstName(head(xaAirInstDsts(ins))), 127n, fx_2, a2), tail(r1));
}

/** AIR type name of an operand (vars from the value table, immediates by tag). */
export function xaBeWasmOpty(op: unknown, fx_2: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeWasmVty(xaAirVOpArg1(op), fx_2.get("valtbl"));
  } else {
    return xaBeWasmTyname(xaAirVOpType(op, null));
  }
}

/** Lower a unary op that calls a one-argument wasm runtime helper with i64 operand and result. */
export function xaBeWasmUnaryCall(ins: unknown, helper: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(head(xaAirInstArgs(ins)), 126n, null, fx_2, mc, acc);
  const d = head(xaAirInstDsts(ins));
  return cons(
    xaBeWasmSet(xaAirVDstName(d), 126n, fx_2, xaObjWasmCall(nth(0n, xaBeWasmFnInfo(helper, mc)), head(r))),
    tail(r)
  );
}

/** Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination. */
export function xaBeWasmMove(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const vt = xaBeWasmLvt(dn, fx_2);
  const r = xaBeWasmOp(head(xaAirInstArgs(ins)), vt, null, fx_2, mc, acc);
  return cons(xaBeWasmSet(dn, vt, fx_2, head(r)), tail(r));
}

/** Lower l.load family: (type T) base off. */
export function xaBeWasmEmitLoad(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
  const r = xaBeWasmAddr(nth(0n, rest), (pairp(tail(rest)) ? nth(1n, rest) : [sym("imm-i"), 0n]), xaBeWasmMemWidth(mty), fx_2, mc, acc);
  return cons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTy(mty, head(r))), tail(r));
}

/** Lower l.store family: (type T) base off val. */
export function xaBeWasmEmitStore(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const vop = nth(2n, rest);
  const mty = ((ty === null) ? xaBeWasmOpty(vop, fx_2) : ty);
  const r0 = xaBeWasmAddr(nth(0n, rest), nth(1n, rest), xaBeWasmMemWidth(mty), fx_2, mc, acc);
  const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
  return cons(xaBeWasmStoreTy(mty, head(r1)), tail(r1));
}

/** Lower l.loadx: (type T) base idx scale off. */
export function xaBeWasmEmitLoadx(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
  const off = ((xaListLen(rest) >= 4n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
  const r = xaBeWasmAddrx(nth(0n, rest), nth(1n, rest), nth(2n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
  return cons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTy(mty, head(r))), tail(r));
}

/** Lower l.storex: (type T) base idx scale off val. */
export function xaBeWasmEmitStorex(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const n = xaListLen(rest);
  const vop = nth(al_wrap((n - 1n)), rest);
  const off = ((n >= 5n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
  const mty = ((ty === null) ? xaBeWasmOpty(vop, fx_2) : ty);
  const r0 = xaBeWasmAddrx(nth(0n, rest), nth(1n, rest), nth(2n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
  const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
  return cons(xaBeWasmStoreTy(mty, head(r1)), tail(r1));
}

/** Lower l.store.wb obj off v: plain store followed by the rt_rem_slot generational/arena barrier. */
export function xaBeWasmEmitStoreWb(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const obj = nth(0n, args);
  const off = nth(1n, args);
  const v = nth(2n, args);
  const r0 = xaBeWasmAddr(obj, off, 8n, fx_2, mc, acc);
  const r1 = xaBeWasmOp(v, 126n, null, fx_2, tail(r0), head(r0));
  const a2 = xaObjWasmMem(55n, 3n, 0n, head(r1));
  const r3 = xaBeWasmOp(obj, 126n, null, fx_2, tail(r1), a2);
  const r4 = xaBeWasmOp(off, 126n, null, fx_2, tail(r3), head(r3));
  const r5 = xaBeWasmOp(v, 126n, null, fx_2, tail(r4), cons(124n, head(r4)));
  return cons(xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_rem_slot", mc)), head(r5)), tail(r5));
}

/** Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic). */
export function xaBeWasmTcAddr(sname: unknown, idx: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const sinfo = xaAirTcSlotInfo(sname);
  const _ = (
    (sinfo === null)
      ? (() => { throw new Error(("unsupported on wasm32: unknown TC slot " + al_str(sname))); })()
      : true
  );
  const off = (xaBeWasmTcBase() + nth(0n, sinfo));
  if ((idx === null)) {
    return cons(xaObjWasmI32Const(off, acc), mc);
  } else if (al_eq(xaAirVOpTag(idx), sym("imm-i"))) {
    return cons(xaObjWasmI32Const((off + (8n * xaAirVOpArg1(idx))), acc), mc);
  } else {
    const r = xaBeWasmOp(idx, 126n, null, fx_2, mc, xaObjWasmI64Const(off, acc));
    return cons(
      xaBeWasmChkAddr(8n, fx_2, tail(r), cons(124n, cons(134n, xaObjWasmI64Const(3n, head(r))))),
      tail(r)
    );
  }
}

/** Lower l.tc.load: [(type T)] slot [idx]. */
export function xaBeWasmEmitTcLoad(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rem = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const mty = (al_truthy(xaAirVFloatTypeP(xaAirVDstType(d))) ? "f64" : "i64");
  const r = xaBeWasmTcAddr(xaAirVTcSlotName(head(rem)), (pairp(tail(rem)) ? nth(1n, rem) : null), fx_2, mc, acc);
  return cons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTy(mty, head(r))), tail(r));
}

/** Lower l.tc.store: [(type T)] slot [idx] value. */
export function xaBeWasmEmitTcStore(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rem = ((ty === null) ? args : tail(args));
  const n = xaListLen(rem);
  const mty0 = ((ty === null) ? "i64" : ty);
  const mty = (al_equal(mty0, "f64") ? "f64" : "i64");
  const r0 = xaBeWasmTcAddr(xaAirVTcSlotName(head(rem)), ((n === 3n) ? nth(1n, rem) : null), fx_2, mc, acc);
  const r1 = xaBeWasmOp(nth(al_wrap((n - 1n)), rem), xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
  return cons(xaBeWasmStoreTy(mty, head(r1)), tail(r1));
}

/**
 * Lower l.memcpy dst src n / l.memset dst byte n: a non-positive count is a no-op (as on x86-64 and AArch64), and a
 * positive count or range outside linear memory raises the recoverable memory fault before memory.copy/fill can trap.
 */
export function xaBeWasmEmitMemBulk(ins: unknown, copyP: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const tc = fx_2.get("tc");
  const r0 = xaBeWasmOp(nth(2n, args), 126n, null, fx_2, mc, acc);
  const a0 = (() => {
    const __th_1 = head(r0);
    const __th_2 = xaObjWasmLocalTee(tc, __th_1);
    const __th_3 = xaObjWasmI64Const(0n, __th_2);
    const __th_4 = xaObjWasmOp(85n, __th_3);
    const __th_5 = xaObjWasmIf(64n, __th_4);
    const __th_6 = xaObjWasmLocalGet(tc, __th_5);
    const __th_7 = xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_6);
    const __th_8 = xaObjWasmOp(86n, __th_7);
    const __th_9 = xaObjWasmIf(64n, __th_8);
    const __th_10 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_9);
    const __th_11 = xaObjWasmUnreachable(__th_10);
    return xaObjWasmEnd(__th_11);
  })();
  const r1 = xaBeWasmOp(nth(0n, args), 126n, null, fx_2, tail(r0), a0);
  const a1 = xaBeWasmChkRange(tc, fx_2, tail(r1), xaBeWasmChkAddr(1n, fx_2, tail(r1), head(r1)));
  const r2 = (
    al_truthy(copyP)
      ? (() => {
        const r = xaBeWasmOp(nth(1n, args), 126n, null, fx_2, tail(r1), a1);
        return cons(xaBeWasmChkRange(tc, fx_2, tail(r), xaBeWasmChkAddr(1n, fx_2, tail(r), head(r))), tail(r));
      })()
      : xaBeWasmOp(nth(1n, args), 127n, null, fx_2, tail(r1), a1)
  );
  const a3 = (() => {
    const __th_1 = head(r2);
    const __th_2 = xaObjWasmLocalGet(tc, __th_1);
    return xaObjWasmOp(167n, __th_2);
  })();
  const a4 = (al_truthy(copyP) ? xaObjWasmMemoryCopy(a3) : xaObjWasmMemoryFill(a3));
  return cons(xaObjWasmEnd(a4), tail(r2));
}

/** Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded). */
export function xaBeWasmEmitAtomic(ins: unknown, kind: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rem = ((ty === null) ? args : tail(args));
  const dsts = xaAirInstDsts(ins);
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(head(dsts))) : ty);
  const mvt = xaBeWasmMemVt(mty);
  const ta = fx_2.get("ta");
  const ti = fx_2.get("ti");
  const tb = fx_2.get("tb");
  const r0 = xaBeWasmAddr(nth(0n, rem), nth(1n, rem), xaBeWasmMemWidth(mty), fx_2, mc, acc);
  const a0 = xaObjWasmLocalSet(ti, head(r0));
  const oldA = xaBeWasmLoadTy(mty, xaObjWasmLocalGet(ti, a0));
  const a1 = xaObjWasmLocalSet(tb, xaBeWasmConv(mvt, 126n, oldA));
  if (al_equal(kind, "cas")) {
    const r1 = xaBeWasmOp(nth(2n, rem), 126n, null, fx_2, tail(r0), xaObjWasmLocalGet(tb, a1));
    const a2 = (() => {
      const __th_1 = xaBeWasmWrap(mty, head(r1));
      const __th_2 = xaObjWasmOp(81n, __th_1);
      const __th_3 = xaObjWasmLocalTee(fx_2.get("ti2"), __th_2);
      const __th_4 = xaObjWasmIf(64n, __th_3);
      return xaObjWasmLocalGet(ti, __th_4);
    })();
    const r2 = xaBeWasmOp(nth(3n, rem), mvt, null, fx_2, tail(r1), a2);
    const a3 = (() => {
      const __th_1 = head(r2);
      const __th_2 = xaBeWasmStoreTy(mty, __th_1);
      return xaObjWasmEnd(__th_2);
    })();
    const a4 = (
      pairp(dsts)
        ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, xaObjWasmLocalGet(tb, a3))
        : a3
    );
    const a5 = (
      (xaListLen(dsts) >= 2n)
        ? xaBeWasmSet(xaAirVDstName(nth(1n, dsts)), 127n, fx_2, xaObjWasmLocalGet(fx_2.get("ti2"), a4))
        : a4
    );
    return cons(a5, tail(r2));
  } else {
    const a2 = xaObjWasmLocalGet(ti, a1);
    const r1 = xaBeWasmOp(nth(2n, rem), 126n, null, fx_2, tail(r0), (al_equal(kind, "xadd") ? xaObjWasmLocalGet(tb, a2) : a2));
    const a3 = (al_equal(kind, "xadd") ? cons(124n, head(r1)) : head(r1));
    const a4 = xaBeWasmStoreTy(mty, xaBeWasmConv(126n, mvt, a3));
    const a5 = (
      pairp(dsts)
        ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, xaObjWasmLocalGet(tb, a4))
        : a4
    );
    return cons(a5, tail(r1));
  }
}

/** Syscall names emulated by `rt_wasm_sys_<name>` routines. */
export function xaBeWasmSysRoutineP(nm: unknown): unknown {
  return (
    al_equal(nm, "mmap") ||
    (
      al_equal(nm, "munmap") ||
      (
        al_equal(nm, "write") ||
        (
          al_equal(nm, "read") ||
          (al_equal(nm, "exit_group") || (al_equal(nm, "exit") || al_equal(nm, "clock_gettime")))
        )
      )
    )
  );
}

/** Model the few portable runtime probes with defined single-instance behavior. */
export function xaBeWasmSysConst(nm: unknown): unknown {
  if ((al_equal(nm, "futex") ||
    al_equal(nm, "sched_yield") ||
    al_equal(nm, "nanosleep") ||
    al_equal(nm, "madvise") ||
    al_equal(nm, "mprotect") ||
    al_equal(nm, "rt_sigaction") ||
    al_equal(nm, "rt_sigprocmask") ||
    al_equal(nm, "sigaltstack") ||
    al_equal(nm, "close") ||
    al_equal(nm, "fsync") ||
    al_equal(nm, "membarrier") ||
    al_equal(nm, "set_robust_list") ||
    al_equal(nm, "munlock") ||
    al_equal(nm, "mlock"))) {
    return 0n;
  } else if ((al_equal(nm, "getpid") || al_equal(nm, "gettid") || al_equal(nm, "getppid"))) {
    return 1n;
  } else if ((al_equal(nm, "getuid") ||
    al_equal(nm, "geteuid") ||
    al_equal(nm, "getgid") ||
    al_equal(nm, "getegid"))) {
    return 0n;
  } else {
    return null;
  }
}

/** Format a user-facing diagnostic for an unsupported syscall on wasm32. */
export function xaBeWasmUnsupSysMsg(nm: unknown, wasi: unknown): unknown {
  if ((al_equal(nm, "openat") ||
    al_equal(nm, "open") ||
    al_equal(nm, "statx") ||
    al_equal(nm, "newfstatat") ||
    al_equal(nm, "fstat") ||
    al_equal(nm, "stat") ||
    al_equal(nm, "lstat") ||
    al_equal(nm, "unlinkat") ||
    al_equal(nm, "unlink") ||
    al_equal(nm, "mkdirat") ||
    al_equal(nm, "mkdir") ||
    al_equal(nm, "renameat") ||
    al_equal(nm, "rename") ||
    al_equal(nm, "getdents64") ||
    al_equal(nm, "readlinkat") ||
    al_equal(nm, "getcwd") ||
    al_equal(nm, "ftruncate") ||
    al_equal(nm, "lseek"))) {
    return ("unsupported on " + (al_truthy(wasi) ? "wasm32-wasi" : "wasm32") + ": filesystem access (" + (al_equal(nm, "openat") ? "open" : (al_equal(nm, "statx") ? "stat" : nm)) + ")");
  } else {
    return ("unsupported on wasm32: syscall " + nm);
  }
}

/** Lower a supported syscall to emulation or a documented probe result. */
export function xaBeWasmEmitSys(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const nm = stringDowncase(al_str(xaAirVOpArg1(head(args))));
  const dsts = xaAirInstDsts(ins);
  const rnm = ("rt_wasm_sys_" + nm);
  if ((al_truthy(xaBeWasmSysRoutineP(nm)) && (!(xaBeWasmFnInfo(rnm, mc) === null)))) {
    const info = xaBeWasmFnInfo(rnm, mc);
    const np = xaListLen(nth(1n, info));
    const cargs = xaBeWasmTakePad(tail(args), np, null);
    const r = xaBeWasmOps(cargs, xaBeWasmInfoPvts(info), fx_2, mc, acc);
    const a1 = xaObjWasmCall(nth(0n, info), head(r));
    return cons(
      (pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, a1) : xaObjWasmDrop(a1)),
      tail(r)
    );
  } else {
    const v = xaBeWasmSysConst(nm);
    if ((v === null)) {
      throw new Error(xaBeWasmUnsupSysMsg(nm, mc.get("wasi")));
    } else {
      return cons(
        (
          pairp(dsts)
            ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, xaObjWasmI64Const(v, acc))
            : acc
        ),
        mc
      );
    }
  }
}

/** Take exactly n operands, padding with (imm-i 0). */
export function xaBeWasmTakePad(xs: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return reverse(acc);
  } else if ((xs === null)) {
    return xaBeWasmTakePad(null, al_wrap((n - 1n)), cons([sym("imm-i"), 0n], acc));
  } else {
    return xaBeWasmTakePad(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub). */
export function xaBeWasmScrub(live: unknown, fx_2: unknown, acc: unknown): unknown {
  return xaBeWasmScrubLoop(0n, fx_2.get("N"), xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx_2, null), new Map()), fx_2, acc);
}

/** Map live names to their slot indices. */
export function xaBeWasmSlotIds(names: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaBeWasmSlotIds(tail(names), fx_2, cons(fx_2.get("slots").get(head(names)), acc));
  }
}

/** Scrub loop over slot indices. */
export function xaBeWasmScrubLoop(k: unknown, n: unknown, keep: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return acc;
  } else {
    return xaBeWasmScrubLoop(al_wrap((k + 1n)), n, keep, fx_2, (
      (!(keep.get(k) === null))
        ? acc
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_1);
          const __th_3 = xaObjWasmI64Const(7n, __th_2);
          return xaObjWasmMem(55n, 3n, al_wrap((8n * k)), __th_3);
        })()
    ));
  }
}

/** Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values). */
export function xaBeWasmEmitArenaExit(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const xs = xaBeWasmAcross(bi, ii, fx_2);
  const a0 = xaBeWasmSpill(xs, fx_2, acc);
  if ((xaListLen(dsts) <= 1n)) {
    const r = (
      pairp(args)
        ? xaBeWasmOp(head(args), 126n, null, fx_2, mc, a0)
        : cons(xaObjWasmI64Const(7n, a0), mc)
    );
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaObjWasmLocalSet(fx_2.get("ta"), __th_1);
      const __th_3 = xaBeWasmScrub(xs, fx_2, __th_2);
      const __th_4 = xaObjWasmLocalGet(fx_2.get("ta"), __th_3);
      return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_arena_exit", mc)), __th_4);
    })();
    const a2 = (pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, a1) : xaObjWasmDrop(a1));
    return cons(xaBeWasmReload(xs, fx_2, a2), tail(r));
  } else {
    const r = xaBeWasmStage(args, 0n, fx_2, mc, a0);
    const keep = xaBeWasmScrubKeepStage(xs, xaListLen(args), fx_2);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaBeWasmScrubLoop(0n, fx_2.get("N"), keep, fx_2, __th_1);
      return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_arena_exit_mv", mc)), __th_2);
    })();
    const a2 = xaBeWasmClearStage(xaListLen(args), fx_2, xaBeWasmUnstage(dsts, 0n, fx_2, a1));
    return cons(xaBeWasmReload(xs, fx_2, a2), tail(r));
  }
}

/** Keep-set for multi-value arena exit: live slots plus the staged result slots. */
export function xaBeWasmScrubKeepStage(live: unknown, n: unknown, fx_2: unknown): unknown {
  return xaBeWasmKeepRange(fx_2.get("K"), n, xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx_2, null), new Map()));
}

/** Add slot indices base..base+n-1 to a keep set. */
export function xaBeWasmKeepRange(base: unknown, n: unknown, m: unknown): unknown {
  if ((n <= 0n)) {
    return m;
  } else {
    return xaBeWasmKeepRange(al_wrap((base + 1n)), al_wrap((n - 1n)), mapPut(m, base, true));
  }
}

/** Move staged stage-slot values back into destinations. */
export function xaBeWasmUnstage(dsts: unknown, j: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return acc;
  } else {
    return xaBeWasmUnstage(tail(dsts), al_wrap((j + 1n)), fx_2, xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, (() => {
      const __th_1 = acc;
      const __th_2 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_1);
      return xaObjWasmMem(41n, 3n, al_wrap((8n * al_wrap((fx_2.get("K") + j)))), __th_2);
    })()));
  }
}

/** Lower conversion/bit ops with a single operand. */
export function xaBeWasmEmitUnary(ins: unknown, op: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const src = ((ty === null) ? head(args) : nth(1n, args));
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const sty = xaBeWasmOpty(src, fx_2);
  if (al_equal(op, "l.zext")) {
    if (al_equal(sty, "b1")) {
      const r = xaBeWasmOp(src, 127n, null, fx_2, mc, acc);
      return cons(xaBeWasmSet(dn, 126n, fx_2, cons(173n, head(r))), tail(r));
    } else {
      const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
      const zm = xaBeWasmZmask(sty);
      return cons(
        xaBeWasmSet(dn, 126n, fx_2, ((zm === null) ? head(r) : cons(131n, xaObjWasmI64Const(zm, head(r))))),
        tail(r)
      );
    }
  } else if (al_equal(op, "l.sext")) {
    if (al_equal(sty, "b1")) {
      const r = xaBeWasmOp(src, 127n, null, fx_2, mc, xaObjWasmI64Const(0n, acc));
      return cons(xaBeWasmSet(dn, 126n, fx_2, cons(125n, cons(173n, head(r)))), tail(r));
    } else {
      const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
      return cons(xaBeWasmSet(dn, 126n, fx_2, xaBeWasmWrap(dt, xaBeWasmWrap(sty, head(r)))), tail(r));
    }
  } else if (al_equal(op, "l.trunc")) {
    if (al_equal(dt, "b1")) {
      const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
      return cons(xaBeWasmSet(dn, 127n, fx_2, cons(113n, xaObjWasmI32Const(1n, cons(167n, head(r))))), tail(r));
    } else {
      const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
      return cons(xaBeWasmSet(dn, 126n, fx_2, xaBeWasmWrap(dt, head(r))), tail(r));
    }
  } else if (al_equal(op, "l.bitcast")) {
    const svt = xaBeWasmVt(sty);
    const dvt = xaBeWasmVt(dt);
    const r = xaBeWasmOp(src, svt, null, fx_2, mc, acc);
    const a1 = (((svt === 125n) && (dvt === 126n)) ? cons(172n, cons(188n, head(r))) : (((svt === 126n) && (dvt === 125n)) ? cons(190n, cons(167n, head(r))) : xaBeWasmConv(svt, dvt, head(r))));
    const a2 = (((dvt === 126n) && al_equal(dt, "i32") && (!(svt === 125n))) ? cons(196n, a1) : a1);
    return cons(xaBeWasmSet(dn, dvt, fx_2, a2), tail(r));
  } else if (al_equal(op, "l.not")) {
    if (al_equal(dt, "b1")) {
      const r = xaBeWasmOp(src, 127n, null, fx_2, mc, acc);
      return cons(xaBeWasmSet(dn, 127n, fx_2, cons(69n, head(r))), tail(r));
    } else {
      const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
      return cons(
        xaBeWasmSet(dn, 126n, fx_2, xaBeWasmWrap(dt, cons(133n, xaObjWasmI64Const(-1n, head(r))))),
        tail(r)
      );
    }
  } else if (al_equal(op, "l.neg")) {
    const r = xaBeWasmOp(src, 126n, null, fx_2, mc, xaObjWasmI64Const(0n, acc));
    return cons(xaBeWasmSet(dn, 126n, fx_2, xaBeWasmWrap(dt, cons(125n, head(r)))), tail(r));
  } else if (al_equal(op, "l.clz")) {
    const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
    return cons(xaBeWasmSet(dn, 126n, fx_2, cons(121n, head(r))), tail(r));
  } else if (al_equal(op, "l.ctz")) {
    const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
    return cons(xaBeWasmSet(dn, 126n, fx_2, cons(122n, head(r))), tail(r));
  } else if (al_equal(op, "l.popcnt")) {
    const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
    const zm = xaBeWasmZmask(dt);
    const a1 = ((zm === null) ? head(r) : cons(131n, xaObjWasmI64Const(zm, head(r))));
    return cons(xaBeWasmSet(dn, 126n, fx_2, cons(123n, a1)), tail(r));
  } else if (al_equal(op, "l.bswap")) {
    const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
    const a1 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_bswap64", mc)), head(r));
    const a2 = (al_equal(dt, "i8") ? cons(194n, head(r)) : (al_equal(dt, "i16") ? cons(195n, cons(135n, xaObjWasmI64Const(48n, a1))) : (al_equal(dt, "i32") ? cons(196n, cons(135n, xaObjWasmI64Const(32n, a1))) : a1)));
    return cons(xaBeWasmSet(dn, 126n, fx_2, a2), tail(r));
  } else if (al_equal(op, "l.fsqrt")) {
    const f32p = al_equal(dt, "f32");
    const r = xaBeWasmOp(src, (al_truthy(f32p) ? 125n : 124n), null, fx_2, mc, acc);
    return cons(
      xaBeWasmSet(dn, (al_truthy(f32p) ? 125n : 124n), fx_2, cons((al_truthy(f32p) ? 145n : 159n), head(r))),
      tail(r)
    );
  } else if (al_equal(op, "l.cvt.i64.f64")) {
    const tf = fx_2.get("tf");
    const r = xaBeWasmOp(src, 124n, null, fx_2, mc, acc);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaObjWasmLocalTee(tf, __th_1);
      const __th_3 = xaObjWasmLocalGet(tf, __th_2);
      const __th_4 = xaObjWasmOp(97n, __th_3);
      const __th_5 = xaObjWasmLocalGet(tf, __th_4);
      const __th_6 = xaObjWasmF64ConstBits(-4332462841530417152n, __th_5);
      const __th_7 = xaObjWasmOp(102n, __th_6);
      const __th_8 = xaObjWasmOp(113n, __th_7);
      const __th_9 = xaObjWasmLocalGet(tf, __th_8);
      const __th_10 = xaObjWasmF64ConstBits(4890909195324358656n, __th_9);
      const __th_11 = xaObjWasmOp(99n, __th_10);
      const __th_12 = xaObjWasmOp(113n, __th_11);
      const __th_13 = xaObjWasmIf(126n, __th_12);
      const __th_14 = xaObjWasmLocalGet(tf, __th_13);
      const __th_15 = xaObjWasmOp(176n, __th_14);
      const __th_16 = xaObjWasmElse(__th_15);
      const __th_17 = xaObjWasmI64Const(-9223372036854775808n, __th_16);
      return xaObjWasmEnd(__th_17);
    })();
    return cons(xaBeWasmSet(dn, 126n, fx_2, a1), tail(r));
  } else if (al_equal(op, "l.cvt.f64.i64")) {
    const f32p = al_equal(dt, "f32");
    const r = xaBeWasmOp(src, 126n, null, fx_2, mc, acc);
    return cons(
      xaBeWasmSet(dn, (al_truthy(f32p) ? 125n : 124n), fx_2, cons((al_truthy(f32p) ? 180n : 185n), head(r))),
      tail(r)
    );
  } else if (al_equal(op, "l.cvt.f32.f64")) {
    const r = xaBeWasmOp(src, 124n, null, fx_2, mc, acc);
    return cons(xaBeWasmSet(dn, 125n, fx_2, cons(182n, head(r))), tail(r));
  } else if (al_equal(op, "l.cvt.f64.f32")) {
    const r = xaBeWasmOp(src, 125n, null, fx_2, mc, acc);
    return cons(xaBeWasmSet(dn, 124n, fx_2, cons(187n, head(r))), tail(r));
  } else {
    throw new Error(("unsupported on wasm32: " + op));
  }
}

/** Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise). */
export function xaBeWasmEmitRotr32(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const r0 = xaBeWasmOp(nth(0n, args), 127n, null, fx_2, mc, acc);
  const r1 = xaBeWasmOp(nth(1n, args), 127n, null, fx_2, tail(r0), head(r0));
  const a2 = cons((al_equal(xaBeWasmTyname(xaAirVDstType(d)), "i32") ? 172n : 173n), cons(120n, head(r1)));
  return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx_2, a2), tail(r1));
}

/** Lower l.select c a b with numeric wasm `select`. */
export function xaBeWasmEmitSelect(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const vt = xaBeWasmLvt(dn, fx_2);
  const r0 = xaBeWasmOp(nth(1n, args), vt, null, fx_2, mc, acc);
  const r1 = xaBeWasmOp(nth(2n, args), vt, null, fx_2, tail(r0), head(r0));
  const r2 = xaBeWasmOp(nth(0n, args), 127n, null, fx_2, tail(r1), head(r1));
  return cons(xaBeWasmSet(dn, vt, fx_2, xaObjWasmSelect(head(r2))), tail(r2));
}

/** Lower l.fma a b c through the software fused multiply-add helper (f32 via exact f64 product). */
export function xaBeWasmEmitFma(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const f32p = al_equal(xaBeWasmTyname(xaAirVDstType(d)), "f32");
  const vt = (al_truthy(f32p) ? 125n : 124n);
  const r0 = xaBeWasmOp(nth(0n, args), vt, null, fx_2, mc, acc);
  const a0 = (al_truthy(f32p) ? cons(187n, head(r0)) : head(r0));
  const r1 = xaBeWasmOp(nth(1n, args), vt, null, fx_2, tail(r0), a0);
  const a1 = (al_truthy(f32p) ? cons(187n, head(r1)) : head(r1));
  const r2 = xaBeWasmOp(nth(2n, args), vt, null, fx_2, tail(r1), a1);
  const a2 = (al_truthy(f32p) ? cons(187n, head(r2)) : head(r2));
  const a3 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_fma", mc)), a2);
  return cons(xaBeWasmSet(xaAirVDstName(d), vt, fx_2, (al_truthy(f32p) ? cons(182n, a3) : a3)), tail(r2));
}

/** Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address. */
export function xaBeWasmEmitSymAddr(ins: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const lbl = al_str(xaAirVOpArg1(head(xaAirInstArgs(ins))));
  const dn = xaAirVDstName(head(xaAirInstDsts(ins)));
  const fnm = xaBeWasmCodeLblName(lbl, mc);
  if ((fnm === null)) {
    return cons(xaBeWasmSet(dn, 126n, fx_2, xaBeWasmAddr64(lbl, 0n, acc)), mc);
  } else {
    const sr = xaBeWasmThunkSlot(fnm, mc);
    return cons(xaBeWasmSet(dn, 126n, fx_2, xaObjWasmI64Const(head(sr), acc)), tail(sr));
  }
}

/** Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination. */
export function xaBeWasmEmitNullaryCall(ins: unknown, nm: unknown, pre: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const a1 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo(nm, mc)), xaBeWasmAccAppend(pre, acc));
  const dsts = xaAirInstDsts(ins);
  return cons((pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, a1) : xaObjWasmDrop(a1)), mc);
}

/** Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly). */
export function xaBeWasmLowerInst(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
  if (al_equal(op, "h.const")) {
    const r = xaBeWasmOp(head(args), xaBeWasmLvt(d0, fx_2), true, fx_2, mc, acc);
    return cons(xaBeWasmSet(d0, xaBeWasmLvt(d0, fx_2), fx_2, head(r)), tail(r));
  } else if (al_equal(op, "l.add")) {
    return xaBeWasmAlu(ins, 124n, 106n, fx_2, mc, acc);
  } else if (al_equal(op, "l.sub")) {
    return xaBeWasmAlu(ins, 125n, 107n, fx_2, mc, acc);
  } else if (al_equal(op, "l.mul")) {
    return xaBeWasmAlu(ins, 126n, 108n, fx_2, mc, acc);
  } else if (al_equal(op, "l.and")) {
    return xaBeWasmAlu(ins, 131n, 113n, fx_2, mc, acc);
  } else if (al_equal(op, "l.or")) {
    return xaBeWasmAlu(ins, 132n, 114n, fx_2, mc, acc);
  } else if (al_equal(op, "l.xor")) {
    return xaBeWasmAlu(ins, 133n, 115n, fx_2, mc, acc);
  } else if (al_equal(op, "l.ptr.add")) {
    return xaBeWasmAlu(ins, 124n, 106n, fx_2, mc, acc);
  } else if (al_equal(op, "l.eq")) {
    return xaBeWasmCmp(ins, 81n, 70n, fx_2, mc, acc);
  } else if (al_equal(op, "l.ne")) {
    return xaBeWasmCmp(ins, 82n, 71n, fx_2, mc, acc);
  } else if (al_equal(op, "l.lt")) {
    return xaBeWasmCmp(ins, 83n, 72n, fx_2, mc, acc);
  } else if (al_equal(op, "l.le")) {
    return xaBeWasmCmp(ins, 87n, 76n, fx_2, mc, acc);
  } else if (al_equal(op, "l.gt")) {
    return xaBeWasmCmp(ins, 85n, 74n, fx_2, mc, acc);
  } else if (al_equal(op, "l.ge")) {
    return xaBeWasmCmp(ins, 89n, 78n, fx_2, mc, acc);
  } else if (al_equal(op, "l.ult")) {
    return xaBeWasmCmp(ins, 84n, 73n, fx_2, mc, acc);
  } else if (al_equal(op, "l.ule")) {
    return xaBeWasmCmp(ins, 88n, 77n, fx_2, mc, acc);
  } else if (al_equal(op, "l.ugt")) {
    return xaBeWasmCmp(ins, 86n, 75n, fx_2, mc, acc);
  } else if (al_equal(op, "l.uge")) {
    return xaBeWasmCmp(ins, 90n, 79n, fx_2, mc, acc);
  } else if (al_equal(op, "l.shl")) {
    return xaBeWasmShift(ins, "shl", fx_2, mc, acc);
  } else if (al_equal(op, "l.shr")) {
    return xaBeWasmShift(ins, "shr", fx_2, mc, acc);
  } else if (al_equal(op, "l.sar")) {
    return xaBeWasmShift(ins, "sar", fx_2, mc, acc);
  } else if (al_equal(op, "l.add.ovf")) {
    return xaBeWasmOvf(ins, "add", fx_2, mc, acc);
  } else if (al_equal(op, "l.sub.ovf")) {
    return xaBeWasmOvf(ins, "sub", fx_2, mc, acc);
  } else if (al_equal(op, "l.mul.ovf")) {
    return xaBeWasmOvf(ins, "mul", fx_2, mc, acc);
  } else if (al_equal(op, "l.add.c")) {
    return xaBeWasmOvf(ins, "addc", fx_2, mc, acc);
  } else if (al_equal(op, "l.sub.c")) {
    return xaBeWasmOvf(ins, "subc", fx_2, mc, acc);
  } else if (al_equal(op, "l.sdiv")) {
    return xaBeWasmDivrem(ins, "sdiv", fx_2, mc, acc);
  } else if (al_equal(op, "l.udiv")) {
    return xaBeWasmDivrem(ins, "udiv", fx_2, mc, acc);
  } else if (al_equal(op, "l.srem")) {
    return xaBeWasmDivrem(ins, "srem", fx_2, mc, acc);
  } else if (al_equal(op, "l.urem")) {
    return xaBeWasmDivrem(ins, "urem", fx_2, mc, acc);
  } else if ((al_equal(op, "l.mulh") || al_equal(op, "l.umulh"))) {
    const r = xaBeWasmOp2(args, 126n, fx_2, mc, acc);
    return cons(
      xaBeWasmSet(d0, 126n, fx_2, xaObjWasmCall(
        nth(0n, xaBeWasmFnInfo((al_equal(op, "l.mulh") ? "rt_wasm_mulh" : "rt_wasm_umulh"), mc)),
        head(r)
      )),
      tail(r)
    );
  } else if (al_equal(op, "l.select")) {
    return xaBeWasmEmitSelect(ins, fx_2, mc, acc);
  } else if ((al_equal(op, "l.val.bits") ||
    al_equal(op, "l.ptr.to.i64") ||
    al_equal(op, "l.i64.to.ptr") ||
    al_equal(op, "l.val.from.i64") ||
    al_equal(op, "h.refine"))) {
    return xaBeWasmMove(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.fix.word")) {
    if ((!(xaAirVGetAttr(xaAirInstAttrs(ins), "tag0") === null))) {
      return xaBeWasmMove(ins, fx_2, mc, acc);
    } else {
      const r = xaBeWasmOp(head(args), 126n, null, fx_2, mc, acc);
      return cons(xaBeWasmSet(d0, 126n, fx_2, cons(131n, xaObjWasmI64Const(-8n, head(r)))), tail(r));
    }
  } else if (al_equal(op, "l.tag")) {
    const r = xaBeWasmOp(head(args), 126n, null, fx_2, mc, acc);
    return cons(
      xaBeWasmSet(d0, 126n, fx_2, cons(124n, xaObjWasmI64Const(xaAirVOpArg1(nth(1n, args)), head(r)))),
      tail(r)
    );
  } else if (al_equal(op, "l.addr")) {
    const r = xaBeWasmOp(head(args), 126n, null, fx_2, mc, acc);
    return cons(xaBeWasmSet(d0, 126n, fx_2, cons(131n, xaObjWasmI64Const(-8n, head(r)))), tail(r));
  } else if ((al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.vol") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc"))) {
    return xaBeWasmEmitLoad(ins, fx_2, mc, acc);
  } else if ((al_equal(op, "l.store") || al_equal(op, "l.store.rel") || al_equal(op, "l.store.sc"))) {
    return xaBeWasmEmitStore(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.loadx")) {
    return xaBeWasmEmitLoadx(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.storex")) {
    return xaBeWasmEmitStorex(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.store.wb")) {
    return xaBeWasmEmitStoreWb(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.alloc")) {
    return xaBeWasmEmitAlloc(ins, bi, ii, fx_2, mc, acc);
  } else if (al_equal(op, "l.alloc.fill")) {
    return xaBeWasmEmitAllocFill(ins, bi, ii, fx_2, mc, acc);
  } else if (al_equal(op, "l.alloca")) {
    const off = fx_2.get("alloca").get(d0);
    return cons(
      xaBeWasmSet(d0, 126n, fx_2, (() => {
        const __th_1 = acc;
        const __th_2 = xaObjWasmLocalGet(fx_2.get("tlow"), __th_1);
        const __th_3 = xaObjWasmOp(173n, __th_2);
        const __th_4 = xaObjWasmI64Const(off, __th_3);
        return xaObjWasmOp(124n, __th_4);
      })()),
      mc
    );
  } else if (al_equal(op, "l.hp.get")) {
    return cons(xaBeWasmSet(d0, 126n, fx_2, xaObjWasmGlobalGet(xaBeWasmGHp(), acc)), mc);
  } else if (al_equal(op, "l.hl.get")) {
    return cons(xaBeWasmSet(d0, 126n, fx_2, xaObjWasmGlobalGet(xaBeWasmGHl(), acc)), mc);
  } else if (al_equal(op, "l.fp.get")) {
    return cons(xaBeWasmSet(d0, 126n, fx_2, xaObjWasmGlobalGet(xaBeWasmGFp(), acc)), mc);
  } else if (al_equal(op, "l.clo.self")) {
    return cons(xaBeWasmSet(d0, 126n, fx_2, xaObjWasmGlobalGet(xaBeWasmGClo(), acc)), mc);
  } else if (al_equal(op, "l.hp.set")) {
    const r = xaBeWasmOp(head(args), 126n, null, fx_2, mc, acc);
    return cons(xaObjWasmGlobalSet(xaBeWasmGHp(), head(r)), tail(r));
  } else if (al_equal(op, "l.hl.set")) {
    const r = xaBeWasmOp(head(args), 126n, null, fx_2, mc, acc);
    return cons(xaObjWasmGlobalSet(xaBeWasmGHl(), head(r)), tail(r));
  } else if (al_equal(op, "l.sym.addr")) {
    return xaBeWasmEmitSymAddr(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.tc.load")) {
    return xaBeWasmEmitTcLoad(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.tc.store")) {
    return xaBeWasmEmitTcStore(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.memcpy")) {
    return xaBeWasmEmitMemBulk(ins, true, fx_2, mc, acc);
  } else if (al_equal(op, "l.memset")) {
    return xaBeWasmEmitMemBulk(ins, null, fx_2, mc, acc);
  } else if (al_equal(op, "l.cas")) {
    return xaBeWasmEmitAtomic(ins, "cas", fx_2, mc, acc);
  } else if (al_equal(op, "l.xadd")) {
    return xaBeWasmEmitAtomic(ins, "xadd", fx_2, mc, acc);
  } else if (al_equal(op, "l.xchg")) {
    return xaBeWasmEmitAtomic(ins, "xchg", fx_2, mc, acc);
  } else if (al_equal(op, "l.fadd")) {
    return xaBeWasmFbin(ins, 160n, 146n, fx_2, mc, acc);
  } else if (al_equal(op, "l.fsub")) {
    return xaBeWasmFbin(ins, 161n, 147n, fx_2, mc, acc);
  } else if (al_equal(op, "l.fmul")) {
    return xaBeWasmFbin(ins, 162n, 148n, fx_2, mc, acc);
  } else if (al_equal(op, "l.fdiv")) {
    return xaBeWasmFbin(ins, 163n, 149n, fx_2, mc, acc);
  } else if (al_equal(op, "l.fma")) {
    return xaBeWasmEmitFma(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.fcmp")) {
    return xaBeWasmFcmp(ins, fx_2, mc, acc);
  } else if ((al_equal(op, "l.zext") ||
    al_equal(op, "l.sext") ||
    al_equal(op, "l.trunc") ||
    al_equal(op, "l.bitcast") ||
    al_equal(op, "l.not") ||
    al_equal(op, "l.neg") ||
    al_equal(op, "l.clz") ||
    al_equal(op, "l.ctz") ||
    al_equal(op, "l.popcnt") ||
    al_equal(op, "l.bswap") ||
    al_equal(op, "l.fsqrt") ||
    al_equal(op, "l.cvt.i64.f64") ||
    al_equal(op, "l.cvt.f64.i64") ||
    al_equal(op, "l.cvt.f32.f64") ||
    al_equal(op, "l.cvt.f64.f32"))) {
    return xaBeWasmEmitUnary(ins, op, fx_2, mc, acc);
  } else if (al_equal(op, "l.rotr32")) {
    return xaBeWasmEmitRotr32(ins, fx_2, mc, acc);
  } else if (al_equal(op, "l.cycles")) {
    return xaBeWasmEmitNullaryCall(ins, "rt_wasm_clock_ns", xaObjWasmI64Const(1n, null), fx_2, mc, acc);
  } else if (al_equal(op, "l.cpu.has")) {
    return cons(xaBeWasmSet(d0, 126n, fx_2, xaObjWasmI64Const(0n, acc)), mc);
  } else if ((al_equal(op, "l.fence") ||
    al_equal(op, "l.spin-hint") ||
    al_equal(op, "l.icache.flush") ||
    al_equal(op, "v.zeroupper"))) {
    return cons(acc, mc);
  } else if (al_equal(op, "l.sys")) {
    return xaBeWasmEmitSys(ins, bi, ii, fx_2, mc, acc);
  } else if ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt"))) {
    return xaBeWasmEmitCall(ins, bi, ii, fx_2, mc, acc);
  } else if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return xaBeWasmEmitCallClo(ins, bi, ii, fx_2, mc, acc);
  } else if ((al_equal(op, "call.ext") || al_equal(op, "call.ext.raw"))) {
    return xaBeWasmEmitCallExt(ins, bi, ii, fx_2, mc, acc);
  } else if (al_equal(op, "h.clo.new")) {
    return xaBeWasmEmitCloNew(ins, bi, ii, fx_2, mc, acc);
  } else if (al_equal(op, "h.arena.enter")) {
    const xs = xaBeWasmAcross(bi, ii, fx_2);
    return cons(
      (() => {
        const __th_1 = acc;
        const __th_2 = xaBeWasmSpill(xs, fx_2, __th_1);
        const __th_3 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_arena_enter", mc)), __th_2);
        return xaBeWasmReload(xs, fx_2, __th_3);
      })(),
      mc
    );
  } else if (al_equal(op, "h.arena.exit")) {
    return xaBeWasmEmitArenaExit(ins, bi, ii, fx_2, mc, acc);
  } else if (al_equal(op, "v.load")) {
    const r = xaBeWasmAddr(nth(1n, args), nth(2n, args), 16n, fx_2, mc, acc);
    return cons(xaBeWasmSet(d0, 123n, fx_2, xaBeWasmLoadTy("vec", head(r))), tail(r));
  } else if (al_equal(op, "v.store")) {
    const r0 = xaBeWasmAddr(nth(1n, args), nth(2n, args), 16n, fx_2, mc, acc);
    const r1 = xaBeWasmOp(nth(3n, args), 123n, null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTy("vec", head(r1)), tail(r1));
  } else {
    throw new Error(("unsupported on wasm32: AIR-L op " + op));
  }
}

/** Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32). */
export function xaBeWasmFfiVt(ty: unknown): unknown {
  const s = al_str(ty);
  if ((al_equal(s, "i64") || al_equal(s, "u64") || al_equal(s, "int"))) {
    return 126n;
  } else if (al_equal(s, "f64")) {
    return 124n;
  } else if (al_equal(s, "f32")) {
    return 125n;
  } else {
    return 127n;
  }
}

/**
 * Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
 * inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
 * on its own shadow frame and arena state even if the host caught a trap of a nested export.
 */
export function xaBeWasmEmitCallExt(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const sym_2 = al_str(xaAirVOpArg1(head(args)));
  const imp = mc.get("imports").get(sym_2);
  if ((imp === null)) {
    throw new Error(("unsupported on wasm32: call.ext " + sym_2 + " (only declared extern-c host imports are callable)"));
  } else {
    const cargs = tail(tail(args));
    const pvts = nth(1n, imp);
    const xs = xaBeWasmAcross(bi, ii, fx_2);
    const a0 = xaBeWasmSpill(xs, fx_2, acc);
    const r = xaBeWasmExtArgs(cargs, pvts, fx_2, mc, a0);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaBeWasmHostEnter(fx_2, mc, __th_1);
      const __th_3 = xaObjWasmCall(nth(0n, imp), __th_2);
      return xaObjWasmCall(xaBeWasmFidx("rt_wasm_host_return", mc), __th_3);
    })();
    const rvt = nth(2n, imp);
    const dsts = xaAirInstDsts(ins);
    const a2 = ((dsts === null) ? ((rvt === null) ? a1 : xaObjWasmDrop(a1)) : ((rvt === null) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, xaObjWasmI64Const(0n, a1)) : ((rvt === 127n) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx_2, cons((al_truthy(nth(3n, imp)) ? 172n : 173n), a1)) : xaBeWasmSet(xaAirVDstName(head(dsts)), rvt, fx_2, a1))));
    return cons(xaBeWasmReload(xs, fx_2, a2), tail(r));
  }
}

/** Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed). */
export function xaBeWasmExtArgs(ops: unknown, vts: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if (((ops === null) || (vts === null))) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmOp(head(ops), ((head(vts) === 127n) ? 126n : head(vts)), null, fx_2, mc, acc);
    return xaBeWasmExtArgs(tail(ops), tail(vts), fx_2, tail(r), ((head(vts) === 127n) ? cons(167n, head(r)) : head(r)));
  }
}

/**
 * Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
 * $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
 * stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
 * rt_wasm_host_return pops the record once the import returns.
 */
export function xaBeWasmHostEnter(fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const ta = fx_2.get("ta");
  const __th_1 = acc;
  const __th_2 = xaObjWasmGlobalGet(xaBeWasmGSsp(), __th_1);
  const __th_3 = xaObjWasmI64Const(xaBeWasmHostRecSize(), __th_2);
  const __th_4 = xaObjWasmOp(125n, __th_3);
  const __th_5 = xaObjWasmLocalTee(ta, __th_4);
  const __th_6 = xaObjWasmI64Const(xaBeWasmShadowSoft(), __th_5);
  const __th_7 = xaObjWasmOp(83n, __th_6);
  const __th_8 = xaObjWasmIf(64n, __th_7);
  const __th_9 = xaObjWasmCall(xaBeWasmFidx("rt_sb_stack_err", mc), __th_8);
  const __th_10 = xaObjWasmUnreachable(__th_9);
  const __th_11 = xaObjWasmEnd(__th_10);
  const __th_12 = xaObjWasmLocalGet(ta, __th_11);
  const __th_13 = xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_12);
  const __th_14 = xaObjWasmLocalGet(ta, __th_13);
  const __th_15 = xaObjWasmOp(167n, __th_14);
  const __th_16 = xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_15);
  const __th_17 = xaObjWasmMem(55n, 3n, 0n, __th_16);
  const __th_18 = xaObjWasmLocalGet(ta, __th_17);
  const __th_19 = xaObjWasmOp(167n, __th_18);
  const __th_20 = xaObjWasmGlobalGet(xaBeWasmGFp(), __th_19);
  const __th_21 = xaObjWasmMem(55n, 3n, 8n, __th_20);
  const __th_22 = xaObjWasmLocalGet(ta, __th_21);
  const __th_23 = xaObjWasmOp(167n, __th_22);
  const __th_24 = xaObjWasmI32Const(xaBeWasmTcArenaDepth(), __th_23);
  const __th_25 = xaObjWasmMem(41n, 3n, 0n, __th_24);
  const __th_26 = xaObjWasmMem(55n, 3n, 16n, __th_25);
  const __th_27 = xaObjWasmLocalGet(ta, __th_26);
  const __th_28 = xaObjWasmOp(167n, __th_27);
  const __th_29 = xaObjWasmI32Const(xaBeWasmTcFfiTop(), __th_28);
  const __th_30 = xaObjWasmMem(41n, 3n, 0n, __th_29);
  const __th_31 = xaObjWasmMem(55n, 3n, 24n, __th_30);
  const __th_32 = xaObjWasmLocalGet(ta, __th_31);
  const __th_33 = xaObjWasmOp(167n, __th_32);
  const __th_34 = xaObjWasmI32Const(xaBeWasmTcCstrTop(), __th_33);
  const __th_35 = xaObjWasmMem(41n, 3n, 0n, __th_34);
  const __th_36 = xaObjWasmMem(55n, 3n, 32n, __th_35);
  const __th_37 = xaObjWasmLocalGet(ta, __th_36);
  const __th_38 = xaObjWasmOp(167n, __th_37);
  const __th_39 = xaObjWasmGlobalGet(xaBeWasmGAct(), __th_38);
  const __th_40 = xaObjWasmOp(173n, __th_39);
  const __th_41 = xaObjWasmMem(55n, 3n, 40n, __th_40);
  const __th_42 = xaObjWasmLocalGet(ta, __th_41);
  const __th_43 = xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_42);
  const __th_44 = xaObjWasmI32Const(0n, __th_43);
  return xaObjWasmGlobalSet(xaBeWasmGAct(), __th_44);
}

/** Emit the frame epilogue (restore $fp and $ssp) when the function owns a shadow frame. */
export function xaBeWasmEpi(fx_2: unknown, acc: unknown): unknown {
  if ((!al_truthy(fx_2.get("framed")))) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaObjWasmLocalGet(fx_2.get("tprev"), __th_1);
    const __th_3 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_2);
    const __th_4 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_3);
    const __th_5 = xaObjWasmOp(173n, __th_4);
    const __th_6 = xaObjWasmI64Const(al_wrap((8n * al_wrap((fx_2.get("N") + 2n)))), __th_5);
    const __th_7 = xaObjWasmOp(124n, __th_6);
    return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_7);
  }
}

/**
 * Emit the frame prologue: check the shadow stack, allocate [raw area | N GC slots | N | prev-fp], zero slots, link
 * $fp. Ordinary functions must stay above the 64 KiB red zone (rt_sb_stack_err raises the recoverable Stack overflow
 * error); noguard runtime routines, the whole fatal-error path among them, may use the red zone down to the shadow
 * floor, where rt_wasm_stack_trap reports the overflow without a frame, so reporting it never recurses. The signed
 * compare keeps a frame larger than $ssp from wrapping past the check.
 */
export function xaBeWasmPro(fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((!al_truthy(fx_2.get("framed")))) {
    return acc;
  } else {
    const n = fx_2.get("N");
    const rb = fx_2.get("R");
    const ta = fx_2.get("ta");
    const tot = al_wrap((al_wrap((8n * al_wrap((n + 2n)))) + rb));
    const ng = fx_2.get("noguard");
    const lim = (al_truthy(ng) ? xaBeWasmShadowLo() : xaBeWasmShadowSoft());
    const err = xaBeWasmFidx((al_truthy(ng) ? "rt_wasm_stack_trap" : "rt_sb_stack_err"), mc);
    const a0 = (() => {
      const __th_1 = acc;
      const __th_2 = xaObjWasmGlobalGet(xaBeWasmGSsp(), __th_1);
      const __th_3 = xaObjWasmI64Const(tot, __th_2);
      const __th_4 = xaObjWasmOp(125n, __th_3);
      const __th_5 = xaObjWasmLocalTee(ta, __th_4);
      const __th_6 = xaObjWasmI64Const(lim, __th_5);
      const __th_7 = xaObjWasmOp(83n, __th_6);
      const __th_8 = xaObjWasmIf(64n, __th_7);
      const __th_9 = xaObjWasmCall(err, __th_8);
      const __th_10 = xaObjWasmUnreachable(__th_9);
      const __th_11 = xaObjWasmEnd(__th_10);
      const __th_12 = xaObjWasmLocalGet(ta, __th_11);
      const __th_13 = xaObjWasmOp(167n, __th_12);
      const __th_14 = xaObjWasmLocalSet(fx_2.get("tlow"), __th_13);
      const __th_15 = xaObjWasmLocalGet(ta, __th_14);
      const __th_16 = xaObjWasmI64Const(rb, __th_15);
      const __th_17 = xaObjWasmOp(124n, __th_16);
      const __th_18 = xaObjWasmOp(167n, __th_17);
      const __th_19 = xaObjWasmLocalSet(fx_2.get("tsb"), __th_18);
      const __th_20 = xaObjWasmGlobalGet(xaBeWasmGFp(), __th_19);
      const __th_21 = xaObjWasmLocalSet(fx_2.get("tprev"), __th_20);
      const __th_22 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_21);
      const __th_23 = xaObjWasmLocalGet(fx_2.get("tprev"), __th_22);
      const __th_24 = xaObjWasmMem(55n, 3n, al_wrap((8n * al_wrap((n + 1n)))), __th_23);
      const __th_25 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_24);
      const __th_26 = xaObjWasmI64Const(n, __th_25);
      return xaObjWasmMem(55n, 3n, al_wrap((8n * n)), __th_26);
    })();
    const a1 = (
      (n > 0n)
        ? (() => {
          const __th_1 = a0;
          const __th_2 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_1);
          const __th_3 = xaObjWasmI32Const(0n, __th_2);
          const __th_4 = xaObjWasmI32Const(al_wrap((8n * n)), __th_3);
          return xaObjWasmMemoryFill(__th_4);
        })()
        : a0
    );
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_1);
    const __th_3 = xaObjWasmOp(173n, __th_2);
    const __th_4 = xaObjWasmI64Const(al_wrap((8n * al_wrap((n + 1n)))), __th_3);
    const __th_5 = xaObjWasmOp(124n, __th_4);
    const __th_6 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_5);
    const __th_7 = xaObjWasmLocalGet(ta, __th_6);
    return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_7);
  }
}

/** Assign block-parameter locals from jump arguments (stack-based parallel copy) and branch to the target. */
export function xaBeWasmEdge(bref: unknown, bi: unknown, d: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const name = xaAirVOpArg1(bref);
  const eargs = xaAirVOpArg2(bref);
  const j = fx_2.get("bidx").get(name);
  const params = fx_2.get("bparams").get(j);
  const r = xaBeWasmEdgePush(eargs, params, fx_2, mc, acc);
  const a1 = xaBeWasmEdgePop(reverse(params), fx_2, head(r));
  const nb = fx_2.get("nb");
  return cons(
    (((j === al_wrap((bi + 1n))) && (d === 0n)) ? a1 : ((j > bi) ? xaObjWasmBr(al_wrap((al_wrap((al_wrap((j - bi)) - 1n)) + d)), a1) : (() => {
      const __th_1 = a1;
      const __th_2 = xaObjWasmI32Const(j, __th_1);
      const __th_3 = xaObjWasmLocalSet(fx_2.get("tpc"), __th_2);
      return xaObjWasmBr(al_wrap((al_wrap((al_wrap((nb - 1n)) - bi)) + d)), __th_3);
    })())),
    tail(r)
  );
}

/** Push edge arguments converted to the target parameters' valtypes. */
export function xaBeWasmEdgePush(eargs: unknown, params: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if (((eargs === null) && (params === null))) {
    return cons(acc, mc);
  } else if (((eargs === null) || (params === null))) {
    throw new Error(("xa-be-wasm: block argument count mismatch in " + al_str(fx_2.get("name"))));
  } else {
    const r = xaBeWasmOp(head(eargs), xaBeWasmLvt(head(params), fx_2), null, fx_2, mc, acc);
    return xaBeWasmEdgePush(tail(eargs), tail(params), fx_2, tail(r), head(r));
  }
}

/** Pop edge values into the target parameter locals (reverse order). */
export function xaBeWasmEdgePop(rparams: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((rparams === null)) {
    return acc;
  } else {
    return xaBeWasmEdgePop(tail(rparams), fx_2, xaObjWasmLocalSet(xaBeWasmLoc(head(rparams), fx_2), acc));
  }
}

/** Is a block ref a no-argument fallthrough to the next block? */
export function xaBeWasmFallP(bref: unknown, bi: unknown, fx_2: unknown): unknown {
  return (
    al_bool((xaAirVOpArg2(bref) === null)) &&
    al_equal(fx_2.get("bidx").get(xaAirVOpArg1(bref)), al_wrap((bi + 1n)))
  );
}

/** Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return. */
export function xaBeWasmEmitRet(vals: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const res = fx_2.get("res");
  const r0 = ((res === null) ? cons(acc, mc) : ((vals === null) ? cons(xaBeWasmConv(126n, head(res), xaObjWasmI64Const(7n, acc)), mc) : xaBeWasmOp(head(vals), head(res), null, fx_2, mc, acc)));
  const r1 = xaBeWasmRetExtra(((vals === null) ? null : tail(vals)), 1n, fx_2, tail(r0), head(r0));
  const cnt = ((vals === null) ? 1n : xaListLen(vals));
  return cons(
    (() => {
      const __th_1 = head(r1);
      const __th_2 = xaObjWasmI32Const(cnt, __th_1);
      const __th_3 = xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2);
      const __th_4 = xaBeWasmEpi(fx_2, __th_3);
      return xaObjWasmReturn(__th_4);
    })(),
    tail(r1)
  );
}

/** Store extra results into $mv_k (as raw 64-bit words). */
export function xaBeWasmRetExtra(vals: unknown, k: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if (((vals === null) || (k > 7n))) {
    return cons(acc, mc);
  } else {
    const vt = xaBeWasmVt(xaBeWasmOpty(head(vals), fx_2));
    const r = xaBeWasmOp(head(vals), ((vt === 124n) ? 124n : 126n), null, fx_2, mc, acc);
    const a1 = xaObjWasmGlobalSet(xaBeWasmGMv(k), ((vt === 124n) ? cons(189n, head(r)) : head(r)));
    return xaBeWasmRetExtra(tail(vals), al_wrap((k + 1n)), fx_2, tail(r), a1);
  }
}

/** After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return. */
export function xaBeWasmRetAfterCall(pvt: unknown, fx_2: unknown, acc: unknown): unknown {
  const res = fx_2.get("res");
  const a1 = ((res === null) ? ((pvt === null) ? acc : xaObjWasmDrop(acc)) : ((pvt === null) ? xaBeWasmConv(126n, head(res), xaObjWasmI64Const(7n, acc)) : xaBeWasmConv(pvt, head(res), acc)));
  const __th_1 = a1;
  const __th_2 = xaBeWasmEpi(fx_2, __th_1);
  return xaObjWasmReturn(__th_2);
}

/** Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none). */
export function xaBeWasmRetguard(attrs: unknown): unknown {
  return xaBeA64RetguardCode(attrs);
}

/** Lower tailcall / tailcall.u: wasm `return_call` when result types match, else call + return. */
export function xaBeWasmEmitTailcall(tm: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirTermArgs(tm);
  const nm = xaAirVCalleeName(args);
  const info = xaBeWasmFnInfo(nm, mc);
  const _ = (
    (info === null)
      ? (() => { throw new Error(("unsupported on wasm32: tail call to unknown function " + al_str(nm))); })()
      : true
  );
  const rvt = xaBeWasmInfoRvt(info);
  const res = fx_2.get("res");
  const same = (
    (al_bool((res === null)) && al_bool((rvt === null))) ||
    (pairp(res) && (al_bool((!(rvt === null))) && al_bool((head(res) === rvt))))
  );
  const tg = xaBeWasmRetguard(xaAirTermAttrs(tm));
  if ((al_truthy(same) && (tg === null) && (!(al_truthy(xaBeWasmVariadicP(nm, mc)))))) {
    const r = xaBeWasmOps(tail(args), xaBeWasmInfoPvts(info), fx_2, mc, acc);
    return cons(xaObjWasmReturnCall(nth(0n, info), xaBeWasmEpi(fx_2, head(r))), tail(r));
  } else {
    const cr = xaBeWasmEmitCallCore(nm, tail(args), fx_2, mc, acc);
    return cons(xaBeWasmGuardRet(tg, nth(2n, cr), fx_2, nth(1n, cr), nth(0n, cr)), nth(1n, cr));
  }
}

/** Apply an optional return guard to the call result on the stack, then return it. */
export function xaBeWasmGuardRet(tg: unknown, pvt: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if (((tg === null) || (pvt === null))) {
    return xaBeWasmRetAfterCall(pvt, fx_2, acc);
  } else {
    const a1 = (
      (tg === 0n)
        ? acc
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaBeWasmConv(pvt, 126n, __th_1);
          const __th_3 = xaObjWasmI64Const(tg, __th_2);
          return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_retguard", mc)), __th_3);
        })()
    );
    const __th_1 = a1;
    const __th_2 = xaObjWasmI32Const(1n, __th_1);
    const __th_3 = xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2);
    return xaBeWasmRetAfterCall(((tg === 0n) ? pvt : 126n), fx_2, __th_3);
  }
}

/** Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint. */
export function xaBeWasmStageTail(args: unknown, j: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(acc, mc);
  } else {
    const a0 = xaBeWasmAddr32("rt_wasm_tail_argv", (8n * j), acc);
    const r = xaBeWasmOp(head(args), 126n, null, fx_2, mc, a0);
    return xaBeWasmStageTail(tail(args), al_wrap((j + 1n)), fx_2, tail(r), xaObjWasmMem(55n, 3n, 0n, head(r)));
  }
}

/** Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return. */
export function xaBeWasmEmitTailcallClo(tm: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirTermArgs(tm);
  const cargs = tail(args);
  const tg = xaBeWasmRetguard(xaAirTermAttrs(tm));
  const argc = xaListLen(cargs);
  const tailP = (al_bool((tg === null)) && (al_bool((argc <= 1024n)) && al_equal(fx_2.get("res"), [126n])));
  const r1 = (
    al_truthy(tailP)
      ? xaBeWasmStageTail(cargs, 0n, fx_2, mc, acc)
      : xaBeWasmStage(cargs, 0n, fx_2, mc, acc)
  );
  const r2 = xaBeWasmCloCallee(head(args), argc, tailP, fx_2, tail(r1), head(r1));
  if (al_truthy(tailP)) {
    return cons(xaObjWasmReturnCallIndirect(xaBeWasmCloType(), xaBeWasmEpi(fx_2, head(r2))), tail(r2));
  } else {
    return cons(
      xaBeWasmGuardRet(tg, 126n, fx_2, tail(r2), xaObjWasmCallIndirect(xaBeWasmCloType(), head(r2))),
      tail(r2)
    );
  }
}

/** Map a trap kind to its runtime error routine. */
export function xaBeWasmTrapFn(kind: unknown): unknown {
  return xaBeA64TrapLabel(kind);
}

/** Lower a block terminator at extra structured-nesting depth d. */
export function xaBeWasmLowerTerm(tm: unknown, bi: unknown, d: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirTermOp(tm));
  const args = xaAirTermArgs(tm);
  if (al_equal(op, "jump")) {
    return xaBeWasmEdge(head(args), bi, d, fx_2, mc, acc);
  } else if (al_equal(op, "br")) {
    const r0 = xaBeWasmOp(nth(0n, args), 127n, null, fx_2, mc, acc);
    const bt = nth(1n, args);
    const bf = nth(2n, args);
    if (((d === 0n) && al_truthy(xaBeWasmFallP(bf, bi, fx_2)))) {
      const r1 = xaBeWasmEdge(bt, bi, 1n, fx_2, tail(r0), xaObjWasmIf(64n, head(r0)));
      return cons(xaObjWasmEnd(head(r1)), tail(r1));
    } else if (((d === 0n) && al_truthy(xaBeWasmFallP(bt, bi, fx_2)))) {
      const r1 = xaBeWasmEdge(bf, bi, 1n, fx_2, tail(r0), xaObjWasmIf(64n, cons(69n, head(r0))));
      return cons(xaObjWasmEnd(head(r1)), tail(r1));
    } else {
      const r1 = xaBeWasmEdge(bt, bi, al_wrap((d + 1n)), fx_2, tail(r0), xaObjWasmIf(64n, head(r0)));
      const r2 = xaBeWasmEdge(bf, bi, al_wrap((d + 1n)), fx_2, tail(r1), xaObjWasmElse(head(r1)));
      return cons(xaObjWasmUnreachable(xaObjWasmEnd(head(r2))), tail(r2));
    }
  } else if (al_equal(op, "switch")) {
    return xaBeWasmEmitSwitch(args, bi, d, fx_2, mc, acc);
  } else if (al_equal(op, "ret")) {
    return xaBeWasmEmitRet(args, fx_2, mc, acc);
  } else if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
    return xaBeWasmEmitTailcall(tm, fx_2, mc, acc);
  } else if (al_equal(op, "tailcall.rt")) {
    return xaBeWasmEmitTailcall(tm, fx_2, mc, acc);
  } else if (al_equal(op, "tailcall.clo")) {
    return xaBeWasmEmitTailcallClo(tm, fx_2, mc, acc);
  } else if (al_equal(op, "trap")) {
    const kind = al_str(xaAirVOpArg1(head(args)));
    if (al_equal(kind, "user")) {
      const targs = tail(args);
      const r = xaBeWasmStage(targs, 0n, fx_2, mc, acc);
      return cons(
        (() => {
          const __th_1 = head(r);
          const __th_2 = xaObjWasmI64Const(xaListLen(targs), __th_1);
          const __th_3 = xaBeWasmArgv32(fx_2, __th_2);
          const __th_4 = xaObjWasmOp(173n, __th_3);
          const __th_5 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_b_error", tail(r))), __th_4);
          return xaObjWasmUnreachable(__th_5);
        })(),
        tail(r)
      );
    } else {
      const fnm = xaBeWasmTrapFn(kind);
      const info = xaBeWasmFnInfo(fnm, mc);
      const _ = (
        (info === null)
          ? (() => { throw new Error(("unsupported on wasm32: trap stub " + fnm)); })()
          : true
      );
      const np = xaListLen(nth(1n, info));
      const r = xaBeWasmOps(xaBeWasmTakePad(tail(args), np, null), xaBeWasmInfoPvts(info), fx_2, mc, acc);
      const a1 = xaObjWasmCall(nth(0n, info), head(r));
      const a2 = ((xaBeWasmInfoRvt(info) === null) ? a1 : xaObjWasmDrop(a1));
      return cons(xaObjWasmUnreachable(a2), tail(r));
    }
  } else if (al_equal(op, "unreachable")) {
    return cons(xaObjWasmUnreachable(xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_err_type", mc)), acc)), mc);
  } else {
    throw new Error(("unsupported on wasm32: AIR terminator " + op));
  }
}

/** Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees). */
export function xaBeWasmEmitSwitch(args: unknown, bi: unknown, d: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const scrut = head(args);
  const revRest = reverse(tail(args));
  const dflt = head(revRest);
  const arms = reverse(tail(revRest));
  const valp = al_equal(xaBeWasmOpty(scrut, fx_2), "val");
  return xaBeWasmSwitchArms(scrut, valp, arms, dflt, bi, d, fx_2, mc, acc);
}

/** Emit each switch arm test, then the default edge. */
export function xaBeWasmSwitchArms(scrut: unknown, valp: unknown, arms: unknown, dflt: unknown, bi: unknown, d: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((arms === null)) {
    return xaBeWasmEdge(dflt, bi, d, fx_2, mc, acc);
  } else {
    const arm = head(arms);
    const key = xaAirVOpArg1(arm);
    const bref = xaAirVOpArg2(arm);
    const r0 = xaBeWasmOp(scrut, 126n, null, fx_2, mc, acc);
    const r1 = (stringp(key) ? xaBeWasmSymConst(key, tail(r0), head(r0)) : (al_truthy(valp) ? xaBeWasmIntVal(key, tail(r0), head(r0)) : cons(xaObjWasmI64Const(key, head(r0)), tail(r0))));
    const r2 = xaBeWasmEdge(bref, bi, al_wrap((d + 1n)), fx_2, tail(r1), xaObjWasmIf(64n, cons(81n, head(r1))));
    return xaBeWasmSwitchArms(scrut, valp, tail(arms), dflt, bi, d, fx_2, tail(r2), xaObjWasmEnd(head(r2)));
  }
}

/** Ops the lowering dispatcher implements (used by the fail-closed pre-scan). */
export function xaBeWasmOpSupportedP(op: unknown): unknown {
  return (
    al_equal(op, "h.const") ||
    (
      al_equal(op, "h.refine") ||
      (
        al_equal(op, "h.clo.new") ||
        (
          al_equal(op, "h.arena.enter") ||
          (
            al_equal(op, "h.arena.exit") ||
            (
              al_equal(op, "h.mv.call") ||
              (
                al_equal(op, "call") ||
                (
                  al_equal(op, "call.u") ||
                  (
                    al_equal(op, "call.rt") ||
                    (
                      al_equal(op, "call.clo") ||
                      (
                        al_equal(op, "call.ext") ||
                        (
                          al_equal(op, "call.ext.raw") ||
                          (
                            al_equal(op, "v.load") ||
                            (
                              al_equal(op, "v.store") ||
                              (
                                al_equal(op, "v.zeroupper") ||
                                (
                                  al_bool((al_len(op) >= 2n)) &&
                                  (
                                    al_equal(al_sub(op, 0n, 2n), "l.") &&
                                    (al_bool((!(xaAirOpInfo(op) === null))) && al_bool((!(al_equal(op, "l.alloca.dyn")))))
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil. */
export function xaBeWasmFnUnsup(fn: unknown, mc: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  return xaBeWasmUnsupBlks(blks, 0n, xaAirVNblks(blks), mc);
}

/** Scan blocks for unsupported constructs. */
export function xaBeWasmUnsupBlks(blks: unknown, i: unknown, n: unknown, mc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const m1 = xaBeWasmUnsupInsts(insts, 0n, xaAirVNinsts(insts), mc);
    if ((!(m1 === null))) {
      return m1;
    } else {
      const m2 = xaBeWasmUnsupTerm(xaAirBlkTerm(b), mc);
      if ((!(m2 === null))) {
        return m2;
      } else {
        return xaBeWasmUnsupBlks(blks, al_wrap((i + 1n)), n, mc);
      }
    }
  }
}

/** Format a user-facing reason for calling a native-only runtime routine on wasm32. */
export function xaBeWasmUnsupRtMsg(nm: unknown, kind: unknown): unknown {
  if (al_equal(nm, "rt_b_xa_try")) {
    return "xa-try";
  } else {
    return (kind + " to native-only routine " + al_str(nm));
  }
}

/** Scan instructions for unsupported constructs. */
export function xaBeWasmUnsupInsts(insts: unknown, i: unknown, n: unknown, mc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const m = ((!al_truthy(xaBeWasmOpSupportedP(op))) ? ("AIR-L op " + op) : (al_equal(op, "call.ext.raw") ? ("native-only call.ext.raw " + al_str(xaAirVOpArg1(head(args)))) : (al_equal(op, "call.ext") ? (() => {
      const s = al_str(xaAirVOpArg1(head(args)));
      const imp = mc.get("imports").get(s);
      if (((imp === null) ||
        (!(xaAirVOpArg1(nth(1n, args)) === 0n)) ||
        (!(xaListLen(tail(tail(args))) === xaListLen(nth(1n, imp)))))) {
        return ("undeclared or mismatched host import " + s);
      } else {
        return null;
      }
    })() : ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) ? (() => {
      const nm = xaAirVCalleeName(args);
      if ((xaBeWasmFnInfo(nm, mc) === null)) {
        return xaBeWasmUnsupRtMsg(nm, "call");
      } else {
        return null;
      }
    })() : (al_equal(op, "l.sym.addr") ? (() => {
      const s = al_str(xaAirVOpArg1(head(args)));
      if (((xaBeWasmCodeLblName(s, mc) === null) && (!(al_truthy(xaBeWasmDataLblKnownP(s, mc)))))) {
        return ("address of native-only symbol " + s);
      } else {
        return null;
      }
    })() : ((al_equal(op, "h.clo.new") && (tail(args) === null)) ? (
      (xaBeA64CloLbl(xaAirVCalleeName(args), mc.get("flm-any")) === null)
        ? ("closure of " + xaAirVCalleeName(args))
        : null
    ) : null))))));
    if ((!(m === null))) {
      return m;
    } else {
      return xaBeWasmUnsupInsts(insts, al_wrap((i + 1n)), n, mc);
    }
  }
}

/** Scan a terminator for unsupported constructs. */
export function xaBeWasmUnsupTerm(tm: unknown, mc: unknown): unknown {
  if ((tm === null)) {
    return null;
  } else {
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if ((al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "ret") ||
      al_equal(op, "unreachable") ||
      al_equal(op, "tailcall.clo"))) {
      return null;
    } else if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))) {
      const nm = xaAirVCalleeName(args);
      if ((xaBeWasmFnInfo(nm, mc) === null)) {
        return xaBeWasmUnsupRtMsg(nm, "tail call");
      } else {
        return null;
      }
    } else if (al_equal(op, "trap")) {
      const kind = al_str(xaAirVOpArg1(head(args)));
      if ((al_equal(kind, "user") || (!(xaBeWasmFnInfo(xaBeWasmTrapFn(kind), mc) === null)))) {
        return null;
      } else {
        return ("trap stub " + xaBeWasmTrapFn(kind));
      }
    } else {
      return ("AIR terminator " + op);
    }
  }
}

/** Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)? */
export function xaBeWasmDataLblKnownP(s: unknown, mc: unknown): unknown {
  return al_bool((!(mc.get("data-lbls").get(s) === null)));
}

/** Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev). */
export function xaBeWasmAssignLocals(blks: unknown, i: unknown, n: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((i >= n)) {
    return [loc, lvt, next, lts];
  } else {
    const b = xaAirVBlkAt(blks, i);
    const r1 = (
      (i === 0n)
        ? [loc, lvt, next, lts]
        : xaBeWasmAssignParams(xaAirBlkParams(b), loc, lvt, next, lts)
    );
    const insts = xaAirBlkInsts(b);
    const r2 = xaBeWasmAssignDsts(insts, 0n, xaAirVNinsts(insts), nth(0n, r1), nth(1n, r1), nth(2n, r1), nth(3n, r1));
    return xaBeWasmAssignLocals(blks, al_wrap((i + 1n)), n, nth(0n, r2), nth(1n, r2), nth(2n, r2), nth(3n, r2));
  }
}

/** Assign locals to block parameters. */
export function xaBeWasmAssignParams(ps: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((ps === null)) {
    return [loc, lvt, next, lts];
  } else {
    const nm = xaAirVParamName(head(ps));
    const vt = xaBeWasmVt(xaAirVParamType(head(ps)));
    if ((!(loc.get(nm) === null))) {
      return xaBeWasmAssignParams(tail(ps), loc, lvt, next, lts);
    } else {
      return xaBeWasmAssignParams(tail(ps), mapPut(loc, nm, next), mapPut(lvt, nm, vt), al_wrap((next + 1n)), cons(vt, lts));
    }
  }
}

/** Assign locals to instruction destinations of a block. */
export function xaBeWasmAssignDsts(insts: unknown, i: unknown, n: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((i >= n)) {
    return [loc, lvt, next, lts];
  } else {
    const r = xaBeWasmAssignDlist(xaAirInstDsts(xaAirVInstAt(insts, i)), loc, lvt, next, lts);
    return xaBeWasmAssignDsts(insts, al_wrap((i + 1n)), n, nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r));
  }
}

/** Assign locals to one destination list. */
export function xaBeWasmAssignDlist(ds: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((ds === null)) {
    return [loc, lvt, next, lts];
  } else {
    const nm = xaAirVDstName(head(ds));
    const vt = xaBeWasmVt(xaAirVDstType(head(ds)));
    if ((!(loc.get(nm) === null))) {
      return xaBeWasmAssignDlist(tail(ds), loc, lvt, next, lts);
    } else {
      return xaBeWasmAssignDlist(tail(ds), mapPut(loc, nm, next), mapPut(lvt, nm, vt), al_wrap((next + 1n)), cons(vt, lts));
    }
  }
}

/** Seed param locals (function params, aliased by the entry block's parameter names). */
export function xaBeWasmSeedParams(fps: unknown, eps: unknown, i: unknown, loc: unknown, lvt: unknown): unknown {
  if ((fps === null)) {
    return cons(loc, lvt);
  } else {
    const vt = xaBeWasmVt(xaAirVParamType(head(fps)));
    const l1 = mapPut(loc, xaAirVParamName(head(fps)), i);
    const v1 = mapPut(lvt, xaAirVParamName(head(fps)), vt);
    const l2 = (pairp(eps) ? mapPut(l1, xaAirVParamName(head(eps)), i) : l1);
    const v2 = (pairp(eps) ? mapPut(v1, xaAirVParamName(head(eps)), vt) : v1);
    return xaBeWasmSeedParams(tail(fps), (pairp(eps) ? tail(eps) : null), al_wrap((i + 1n)), l2, v2);
  }
}

/** Peak stage-slot need of one instruction. */
export function xaBeWasmInstStage(ins: unknown, mc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return al_wrap((xaListLen(args) - 1n));
  } else if ((al_equal(op, "call.rt") || al_equal(op, "call") || al_equal(op, "call.u"))) {
    if (al_truthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc))) {
      return al_wrap((xaListLen(args) - 1n));
    } else {
      return 0n;
    }
  } else if (al_equal(op, "h.arena.exit")) {
    if ((xaListLen(xaAirInstDsts(ins)) > 1n)) {
      return xaListLen(args);
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Peak stage-slot need of a terminator. */
export function xaBeWasmTermStage(tm: unknown, mc: unknown): unknown {
  if ((tm === null)) {
    return 0n;
  } else {
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if (al_equal(op, "tailcall.clo")) {
      return al_wrap((xaListLen(args) - 1n));
    } else if ((al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
      if (al_truthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc))) {
        return al_wrap((xaListLen(args) - 1n));
      } else {
        return 0n;
      }
    } else if ((al_equal(op, "trap") && al_equal(al_str(xaAirVOpArg1(head(args))), "user"))) {
      return al_wrap((xaListLen(args) - 1n));
    } else {
      return 0n;
    }
  }
}

/**
 * Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
 * (S R alloca-map fp-p calls-p).
 */
export function xaBeWasmScanFn(blks: unknown, i: unknown, n: unknown, mc: unknown, s: unknown, r: unknown, am: unknown, fpp: unknown, cp: unknown): unknown {
  if ((i >= n)) {
    return [s, r, am, fpp, cp];
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const res = xaBeWasmScanInsts(insts, 0n, xaAirVNinsts(insts), mc, s, r, am, fpp, cp);
    const s2 = (() => {
      const ts = xaBeWasmTermStage(xaAirBlkTerm(b), mc);
      if ((ts > nth(0n, res))) {
        return ts;
      } else {
        return nth(0n, res);
      }
    })();
    return xaBeWasmScanFn(blks, al_wrap((i + 1n)), n, mc, s2, nth(1n, res), nth(2n, res), nth(3n, res), nth(4n, res));
  }
}

/**
 * True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
 * (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
 */
export function xaBeWasmCallOpP(op: unknown): unknown {
  return (
    al_equal(op, "call") ||
    (
      al_equal(op, "call.u") ||
      (
        al_equal(op, "call.rt") ||
        (
          al_equal(op, "call.clo") ||
          (al_equal(op, "h.mv.call") || (al_equal(op, "call.ext") || al_equal(op, "call.ext.raw")))
        )
      )
    )
  );
}

/**
 * Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
 * plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
 * holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
 * error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
 */
export function xaBeWasmNativeReserve(nvars: unknown): unknown {
  return xaBeWasmAlign(al_wrap((al_wrap((10n * nvars)) + 128n)), 16n);
}

/** Scan instructions of one block (see xa-be-wasm-scan-fn). */
export function xaBeWasmScanInsts(insts: unknown, i: unknown, n: unknown, mc: unknown, s: unknown, r: unknown, am: unknown, fpp: unknown, cp: unknown): unknown {
  if ((i >= n)) {
    return [s, r, am, fpp, cp];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const st = xaBeWasmInstStage(ins, mc);
    const s1 = ((st > s) ? st : s);
    const allocaP = al_equal(op, "l.alloca");
    const asz = (
      al_truthy(allocaP)
        ? (() => {
          const a0 = head(xaAirInstArgs(ins));
          return xaBeWasmAlign((al_eq(xaAirVOpTag(a0), sym("imm-i")) ? xaAirVOpArg1(a0) : 8n), 16n);
        })()
        : 0n
    );
    const am1 = (al_truthy(allocaP) ? mapPut(am, xaAirVDstName(head(xaAirInstDsts(ins))), r) : am);
    return xaBeWasmScanInsts(insts, al_wrap((i + 1n)), n, mc, s1, al_wrap((r + asz)), am1, (al_truthy(fpp) ? fpp : al_equal(op, "l.fp.get")), (al_truthy(cp) ? cp : xaBeWasmCallOpP(op)));
  }
}

/** Does any block have a backward (or self) edge in block order? */
export function xaBeWasmHasBackP(infos: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaBeWasmAnyLe(nth(0n, infos.get(i)), i))) {
    return true;
  } else {
    return xaBeWasmHasBackP(infos, al_wrap((i + 1n)), n);
  }
}

/** Is any element <= i? */
export function xaBeWasmAnyLe(xs: unknown, i: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(xs) <= i)) {
    return true;
  } else {
    return xaBeWasmAnyLe(tail(xs), i);
  }
}

/** Map block index -> parameter names (entry block uses its own parameter names, aliased to function params). */
export function xaBeWasmBparams(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaBeWasmBparams(blks, al_wrap((i + 1n)), n, mapPut(m, i, xaBeWasmParamNames(xaAirBlkParams(xaAirVBlkAt(blks, i)), null)));
  }
}

/** Build the function context map (locals, liveness, slots, frame layout) for an AIR function. */
export function xaBeWasmMkFx(fn: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blks);
  const valtbl = xaAirFnValtbl(fn);
  const fps = xaAirFnParams(fn);
  const np = xaListLen(fps);
  const eps = ((nb > 0n) ? xaAirBlkParams(xaAirVBlkAt(blks, 0n)) : null);
  const sp = xaBeWasmSeedParams(fps, eps, 0n, new Map(), new Map());
  const al = xaBeWasmAssignLocals(blks, 0n, nb, head(sp), tail(sp), np, null);
  const next = nth(2n, al);
  const cfg = xaBeWasmCfgInfo(blks, valtbl);
  const infos = nth(2n, cfg);
  const livein = xaBeWasmLiveFix(infos, new Map(), nb);
  const across = xaBeWasmAcrossAll(blks, infos, livein, 0n, nb, valtbl, new Map());
  const sl = xaBeWasmAssignSlots(mapKeys(across), across, new Map(), 0n);
  const k = tail(sl);
  const scan = xaBeWasmScanFn(blks, 0n, nb, mc, 0n, 0n, new Map(), null, null);
  const s = nth(0n, scan);
  const r = nth(1n, scan);
  const temps = [126n, 126n, 126n, 124n, 124n, 125n, 125n, 127n, 127n, 127n, 127n, 127n, 126n];
  const nat = (
    al_truthy(nth(4n, scan))
      ? xaBeWasmNativeReserve(al_wrap((np + al_wrap((xaListLen(temps) + xaListLen(nth(3n, al)))))))
      : 0n
  );
  const framed = (
    (al_wrap((k + s)) > 0n)
      ? true
      : ((r > 0n) ? true : al_or(nth(3n, scan), () => al_bool((nat > 0n))))
  );
  const rets = xaAirFnRets(fn);
  const __th_1 = new Map();
  const __th_2 = xaBeWasmMput("name", xaAirFnName(fn), __th_1);
  const __th_3 = xaBeWasmMput("valtbl", valtbl, __th_2);
  const __th_4 = xaBeWasmMput("loc", nth(0n, al), __th_3);
  const __th_5 = xaBeWasmMput("lvt", nth(1n, al), __th_4);
  const __th_6 = xaBeWasmMput("ltypes", xaBeWasmRevcat(temps, nth(3n, al)), __th_5);
  const __th_7 = xaBeWasmMput("ta", next, __th_6);
  const __th_8 = xaBeWasmMput("tb", al_wrap((next + 1n)), __th_7);
  const __th_9 = xaBeWasmMput("tc", al_wrap((next + 2n)), __th_8);
  const __th_10 = xaBeWasmMput("tf", al_wrap((next + 3n)), __th_9);
  const __th_11 = xaBeWasmMput("tf2", al_wrap((next + 4n)), __th_10);
  const __th_12 = xaBeWasmMput("tg", al_wrap((next + 5n)), __th_11);
  const __th_13 = xaBeWasmMput("tg2", al_wrap((next + 6n)), __th_12);
  const __th_14 = xaBeWasmMput("ti", al_wrap((next + 7n)), __th_13);
  const __th_15 = xaBeWasmMput("ti2", al_wrap((next + 8n)), __th_14);
  const __th_16 = xaBeWasmMput("tpc", al_wrap((next + 9n)), __th_15);
  const __th_17 = xaBeWasmMput("tsb", al_wrap((next + 10n)), __th_16);
  const __th_18 = xaBeWasmMput("tlow", al_wrap((next + 11n)), __th_17);
  const __th_19 = xaBeWasmMput("tprev", al_wrap((next + 12n)), __th_18);
  const __th_20 = xaBeWasmMput("slots", head(sl), __th_19);
  const __th_21 = xaBeWasmMput("K", k, __th_20);
  const __th_22 = xaBeWasmMput("S", s, __th_21);
  const __th_23 = xaBeWasmMput("N", al_wrap((k + s)), __th_22);
  const __th_24 = xaBeWasmMput("R", al_wrap((xaBeWasmAlign(r, 16n) + nat)), __th_23);
  const __th_25 = xaBeWasmMput("alloca", nth(2n, scan), __th_24);
  const __th_26 = xaBeWasmMput("framed", framed, __th_25);
  const __th_27 = xaBeWasmMput("noguard", xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard"), __th_26);
  const __th_28 = xaBeWasmMput("across", across, __th_27);
  const __th_29 = xaBeWasmMput("bidx", nth(1n, cfg), __th_28);
  const __th_30 = xaBeWasmMput("bparams", xaBeWasmBparams(blks, 0n, nb, new Map()), __th_29);
  const __th_31 = xaBeWasmMput("nb", nb, __th_30);
  const __th_32 = xaBeWasmMput("back", xaBeWasmHasBackP(infos, 0n, nb), __th_31);
  const __th_33 = xaBeWasmMput("res", xaBeWasmResVts(rets), __th_32);
  const __th_34 = xaBeWasmMput("rets", rets, __th_33);
  const __th_35 = xaBeWasmMput("dm", dm, __th_34);
  const __th_36 = xaBeWasmMput("flm", flm, __th_35);
  return xaBeWasmMput("rt-p", rtP, __th_36);
}

/** Emit one block's instructions and terminator. */
export function xaBeWasmEmitBlk(b: unknown, bi: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const insts = xaAirBlkInsts(b);
  const r = xaBeWasmEmitInsts(insts, 0n, xaAirVNinsts(insts), bi, fx_2, mc, acc);
  const tm = xaAirBlkTerm(b);
  if ((tm === null)) {
    return cons(xaObjWasmUnreachable(head(r)), tail(r));
  } else {
    return xaBeWasmLowerTerm(tm, bi, 0n, fx_2, tail(r), head(r));
  }
}

/** Emit a block's instructions in order. */
export function xaBeWasmEmitInsts(insts: unknown, i: unknown, n: unknown, bi: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmLowerInst(xaAirVInstAt(insts, i), bi, i, fx_2, mc, acc);
    return xaBeWasmEmitInsts(insts, al_wrap((i + 1n)), n, bi, fx_2, tail(r), head(r));
  }
}

/** Emit all blocks in order, closing one structured block label after each. */
export function xaBeWasmEmitBlks(blks: unknown, i: unknown, n: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmEmitBlk(xaAirVBlkAt(blks, i), i, fx_2, mc, acc);
    const a1 = ((i < al_wrap((n - 1n))) ? xaObjWasmEnd(head(r)) : head(r));
    return xaBeWasmEmitBlks(blks, al_wrap((i + 1n)), n, fx_2, tail(r), a1);
  }
}

/** Open k nested void blocks. */
export function xaBeWasmOpenBlocks(k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaBeWasmOpenBlocks(al_wrap((k - 1n)), xaObjWasmBlock(64n, acc));
  }
}

/** Ascending list 0..n-1. */
export function xaBeWasmIota(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaBeWasmIota(al_wrap((n - 1n)), cons(al_wrap((n - 1n)), acc));
  }
}

/** Force a collection at the slow allocator boundary when the host enables the test mode. */
export function xaBeWasmAllocPro(nm: unknown, mc: unknown, acc: unknown): unknown {
  if (al_equal(nm, "rt_alloc")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmLocalGet(0n, __th_3);
    const __th_5 = xaObjWasmReturnCall(xaBeWasmFidx("rt_alloc_slow", mc), __th_4);
    return xaObjWasmEnd(__th_5);
  } else if (al_equal(nm, "rt_b_cons")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmLocalGet(0n, __th_3);
    const __th_5 = xaObjWasmLocalGet(1n, __th_4);
    const __th_6 = xaObjWasmReturnCall(xaBeWasmFidx("rt_cons_slow", mc), __th_5);
    return xaObjWasmEnd(__th_6);
  } else if (al_equal(nm, "rt_alloc_slow")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmCall(xaBeWasmFidx("rt_gc_entry", mc), __th_3);
    const __th_5 = xaObjWasmGlobalGet(xaBeWasmGGcStressCount(), __th_4);
    const __th_6 = xaObjWasmI64Const(1n, __th_5);
    const __th_7 = xaObjWasmOp(124n, __th_6);
    const __th_8 = xaObjWasmGlobalSet(xaBeWasmGGcStressCount(), __th_7);
    return xaObjWasmEnd(__th_8);
  } else {
    return acc;
  }
}

/** Emit the whole function body (prologue + structured CFG), returning (body-rev . mc). */
export function xaBeWasmEmitBody(fn: unknown, fx_2: unknown, mc: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = fx_2.get("nb");
  const a0 = xaBeWasmPro(fx_2, mc, xaBeWasmAllocPro(xaAirFnName(fn), mc, null));
  const back = fx_2.get("back");
  if ((nb === 1n)) {
    const r = xaBeWasmEmitBlk(xaAirVBlkAt(blks, 0n), 0n, fx_2, mc, a0);
    return cons(xaObjWasmUnreachable(head(r)), tail(r));
  } else if (al_truthy(back)) {
    const a1 = (() => {
      const __th_1 = a0;
      const __th_2 = xaObjWasmLoop(64n, __th_1);
      const __th_3 = xaBeWasmOpenBlocks(nb, __th_2);
      const __th_4 = xaObjWasmLocalGet(fx_2.get("tpc"), __th_3);
      const __th_5 = xaObjWasmBrTable(xaBeWasmIota(nb, null), 0n, __th_4);
      return xaObjWasmEnd(__th_5);
    })();
    const r = xaBeWasmEmitBlks(blks, 0n, nb, fx_2, mc, a1);
    return cons(xaObjWasmUnreachable(xaObjWasmEnd(head(r))), tail(r));
  } else {
    const a1 = xaBeWasmOpenBlocks(al_wrap((nb - 1n)), a0);
    const r = xaBeWasmEmitBlks(blks, 0n, nb, fx_2, mc, a1);
    return cons(xaObjWasmUnreachable(head(r)), tail(r));
  }
}

/** Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. */
export function xaBeWasmCompileFn(fn: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown): unknown {
  const nm = xaAirFnName(fn);
  const pv = xaBeWasmParamVts(xaAirFnParams(fn), null);
  const rv = xaBeWasmResVts(xaAirFnRets(fn));
  const msg = xaBeWasmFnUnsup(fn, mc);
  if ((!(msg === null))) {
    throw new Error(("unsupported on wasm32: " + msg + " in " + al_str(nm)));
  } else {
    const fx_2 = xaBeWasmMkFx(fn, dm, flm, rtP, mc);
    const r = xaBeWasmEmitBody(fn, fx_2, mc);
    return cons([nm, pv, rv, reverse(fx_2.get("ltypes")), head(r)], tail(r));
  }
}

/** Compile a list of AIR functions, accumulating compiled records (reversed). */
export function xaBeWasmCompileFns(fns: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmCompileFn(head(fns), dm, flm, rtP, mc);
    return xaBeWasmCompileFns(tail(fns), dm, flm, rtP, tail(r), cons(head(r), acc));
  }
}

/** Arithmetic/memory helpers the lowering calls (byte swap, high multiply, software FMA, alloc fill + barrier). */
export function xaBeWasmRtHelperRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_bswap64",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("a"),
            sym("i64"),
            [
              sym("or"),
              [sym("and"), [sym("shr"), sym("x"), 8n], 71777214294589695n],
              [sym("shl"), [sym("and"), sym("x"), 71777214294589695n], 8n]
            ]
          ],
          [
            sym("b"),
            sym("i64"),
            [
              sym("or"),
              [sym("and"), [sym("shr"), sym("a"), 16n], 281470681808895n],
              [sym("shl"), [sym("and"), sym("a"), 281470681808895n], 16n]
            ]
          ]
        ],
        [sym("ret"), [sym("or"), [sym("shr"), sym("b"), 32n], [sym("shl"), sym("b"), 32n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_umulh",
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("alo"), sym("i64"), [sym("and"), sym("a"), 4294967295n]],
          [sym("ahi"), sym("i64"), [sym("shr"), sym("a"), 32n]],
          [sym("blo"), sym("i64"), [sym("and"), sym("b"), 4294967295n]],
          [sym("bhi"), sym("i64"), [sym("shr"), sym("b"), 32n]],
          [sym("p0"), sym("i64"), [sym("*"), sym("alo"), sym("blo")]],
          [sym("p1"), sym("i64"), [sym("*"), sym("alo"), sym("bhi")]],
          [sym("p2"), sym("i64"), [sym("*"), sym("ahi"), sym("blo")]],
          [sym("p3"), sym("i64"), [sym("*"), sym("ahi"), sym("bhi")]],
          [
            sym("mid"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), [sym("shr"), sym("p0"), 32n], [sym("and"), sym("p1"), 4294967295n]],
              [sym("and"), sym("p2"), 4294967295n]
            ]
          ]
        ],
        [
          sym("ret"),
          [
            sym("+"),
            [sym("+"), [sym("+"), sym("p3"), [sym("shr"), sym("p1"), 32n]], [sym("shr"), sym("p2"), 32n]],
            [sym("shr"), sym("mid"), 32n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_mulh",
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("h"), sym("i64"), [sym("call"), "rt_wasm_umulh", sym("a"), sym("b")]]],
        [sym("if"), [sym("<"), sym("a"), 0n], [sym("set!"), sym("h"), [sym("-"), sym("h"), sym("b")]]],
        [sym("if"), [sym("<"), sym("b"), 0n], [sym("set!"), sym("h"), [sym("-"), sym("h"), sym("a")]]],
        [sym("ret"), sym("h")]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_fma",
      [[sym("a"), sym("f64")], [sym("b"), sym("f64")], [sym("c"), sym("f64")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("p"), sym("f64"), [sym("fmul"), sym("a"), sym("b")]],
          [sym("sa"), sym("f64"), [sym("fmul"), sym("a"), [sym("f"), 134217729.0]]],
          [sym("ah"), sym("f64"), [sym("fsub"), sym("sa"), [sym("fsub"), sym("sa"), sym("a")]]],
          [sym("al"), sym("f64"), [sym("fsub"), sym("a"), sym("ah")]],
          [sym("sb"), sym("f64"), [sym("fmul"), sym("b"), [sym("f"), 134217729.0]]],
          [sym("bh"), sym("f64"), [sym("fsub"), sym("sb"), [sym("fsub"), sym("sb"), sym("b")]]],
          [sym("bl"), sym("f64"), [sym("fsub"), sym("b"), sym("bh")]],
          [
            sym("e"),
            sym("f64"),
            [
              sym("fadd"),
              [
                sym("fadd"),
                [
                  sym("fadd"),
                  [sym("fsub"), [sym("fmul"), sym("ah"), sym("bh")], sym("p")],
                  [sym("fmul"), sym("ah"), sym("bl")]
                ],
                [sym("fmul"), sym("al"), sym("bh")]
              ],
              [sym("fmul"), sym("al"), sym("bl")]
            ]
          ],
          [sym("s"), sym("f64"), [sym("fadd"), sym("p"), sym("c")]],
          [sym("bb"), sym("f64"), [sym("fsub"), sym("s"), sym("p")]],
          [
            sym("err"),
            sym("f64"),
            [
              sym("fadd"),
              [sym("fsub"), sym("p"), [sym("fsub"), sym("s"), sym("bb")]],
              [sym("fsub"), sym("c"), sym("bb")]
            ]
          ],
          [sym("r"), sym("f64"), [sym("fadd"), sym("s"), [sym("fadd"), sym("e"), sym("err")]]]
        ],
        [
          sym("if"),
          [sym("f=="), [sym("fsub"), sym("r"), sym("r")], [sym("f"), 0.0]],
          [
            sym("if"),
            [sym("f=="), [sym("fsub"), sym("e"), sym("e")], [sym("f"), 0.0]],
            [sym("ret"), sym("r")]
          ]
        ],
        [sym("ret"), [sym("fadd"), [sym("fmul"), sym("a"), sym("b")], sym("c")]]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_alloc_fill",
      [
        [sym("p"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("v"), sym("i64")],
        [sym("wbs"), sym("i64")],
        [sym("valp"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("sz"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("n"), 0n], 8n, [sym("and"), [sym("+"), sym("n"), 7n], -8n]]
          ],
          [sym("i"), sym("i64"), 8n],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("sz")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]], 0n, sym("v")],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("valp"), 0n],
            [sym("!="), [sym("and"), sym("v"), 7n], 0n],
            [sym("!="), sym("v"), 7n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [
                sym("u>="),
                [sym("-"), sym("p"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16n]], 0n]],
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 32n]], 0n]
              ],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65496n]], 0n], 0n]
            ],
            [
              sym("progn"),
              [sym("set!"), sym("i"), sym("wbs")],
              [
                sym("while"),
                [sym("u<"), sym("i"), sym("sz")],
                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), sym("i")], sym("v")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
              ]
            ]
          ]
        ],
        [sym("ret")]
      ]
    ]
  ];
}

/** Names of every Alien-S override routine (they replace same-named portable runtime routines). */
export function xaBeWasmOverrideNames(): unknown {
  return xaBeWasmRoutineNames(xaBeWasmRtOverrideRoutines(), new Map());
}

/** Collect routine names of a form list into a set. */
export function xaBeWasmRoutineNames(forms: unknown, m: unknown): unknown {
  if ((forms === null)) {
    return m;
  } else {
    return xaBeWasmRoutineNames(tail(forms), mapPut(m, xaAirRtRoutineName(head(forms)), true));
  }
}

/** Lower all wasm-specific Alien-S routines with runtime-wide signatures. */
export function xaBeWasmLowerOwn(td: unknown): unknown {
  const own = xaAppendFast(
    xaBeWasmRtSysRoutines(),
    xaAppendFast(
      xaBeWasmRtOverrideRoutines(),
      xaAppendFast(xaBeWasmRtHelperRoutines(), xaBeWasmRtFfiRoutines())
    )
  );
  const all = xaAppendFast(xaAirRtFullMergedFormsFor(td), own);
  const sigs = xaBeWasmIntrinsicSigs(xaAirRtScanModSigs(all, xaAirRtDefaultSigs()));
  return xaAirRtLowerRoutines(own, td, sigs);
}

/** Index of a callable by name (error when missing). */
export function xaBeWasmFidx(nm: unknown, mc: unknown): unknown {
  const info = xaBeWasmFnInfo(nm, mc);
  if ((info === null)) {
    throw new Error(("xa-be-wasm: missing function " + nm));
  } else {
    return nth(0n, info);
  }
}

/** Hand-written wasm stub specs: (name air-param-types air-rets wasm-params wasm-results). */
export function xaBeWasmStubSpecs(): unknown {
  return [
    ["rt_gc_entry", null, null, null, null],
    ["rt_call_clo", ["val", "i64", "ptr"], ["val"], [126n, 126n, 126n], [126n]],
    ["rt_call_clo_vec", ["val", "val"], ["val"], [126n, 126n], [126n]],
    ["rt_sha256_blocks_shani", ["i64", "i64", "i64"], null, [126n, 126n, 126n], null],
    ["rt_wasm_memory_size", null, ["i64"], null, [126n]],
    ["rt_wasm_memory_grow", ["i64"], ["i64"], [126n], [126n]],
    ["rt_wasm_host_write", ["i64", "i64", "i64"], ["i64"], [126n, 126n, 126n], [126n]],
    ["rt_wasm_host_read", ["i64", "i64", "i64"], ["i64"], [126n, 126n, 126n], [126n]],
    ["rt_wasm_host_exit", ["i64"], null, [126n], null],
    ["rt_wasm_clock_ns", ["i64"], ["i64"], [126n], [126n]],
    ["rt_sb_longjmp", ["i64"], null, [126n], null],
    [
      "rt_jit_invoke_tramp",
      ["i64", "i64", "i64", "i64", "i64", "i64", "i64"],
      ["val"],
      [126n, 126n, 126n, 126n, 126n, 126n, 126n],
      [126n]
    ],
    ["rt_clone_thread", ["i64", "i64", "i64", "i64"], ["i64"], [126n, 126n, 126n, 126n], [126n]],
    ["rt_lib_run_init_on_tc", ["i64"], ["i64"], [126n], [126n]],
    ["rt_wasm_oob_trap", null, null, null, null],
    ["rt_wasm_stack_trap", null, null, null, null],
    ["rt_wasm_reset_state", null, null, null, null],
    [
      "rt_wasm_restore_state",
      ["i64", "i64", "i64", "i64", "i64", "i64"],
      null,
      [126n, 126n, 126n, 126n, 126n, 126n],
      null
    ],
    ["rt_wasm_host_return", null, null, null, null]
  ];
}

/** Append bytes copying [src, src+n) (i64 locals) to the last-error buffer (capped at 4095, NUL-terminated). */
export function xaBeWasmLasterrAppend(lsrc: unknown, ln: unknown, lt: unknown, acc: unknown): unknown {
  const scr = xaBeWasmScratch();
  const __th_1 = acc;
  const __th_2 = xaObjWasmI32Const(4095n, __th_1);
  const __th_3 = xaObjWasmI32Const((scr + 24n), __th_2);
  const __th_4 = xaObjWasmMem(40n, 2n, 0n, __th_3);
  const __th_5 = xaObjWasmOp(107n, __th_4);
  const __th_6 = xaObjWasmLocalGet(ln, __th_5);
  const __th_7 = xaObjWasmOp(167n, __th_6);
  const __th_8 = xaObjWasmLocalTee(lt, __th_7);
  const __th_9 = xaObjWasmI32Const(4095n, __th_8);
  const __th_10 = xaObjWasmI32Const((scr + 24n), __th_9);
  const __th_11 = xaObjWasmMem(40n, 2n, 0n, __th_10);
  const __th_12 = xaObjWasmOp(107n, __th_11);
  const __th_13 = xaObjWasmLocalGet(lt, __th_12);
  const __th_14 = xaObjWasmOp(73n, __th_13);
  const __th_15 = xaObjWasmSelect(__th_14);
  const __th_16 = xaObjWasmLocalSet(lt, __th_15);
  const __th_17 = xaObjWasmI32Const(xaBeWasmLasterr(), __th_16);
  const __th_18 = xaObjWasmI32Const((scr + 24n), __th_17);
  const __th_19 = xaObjWasmMem(40n, 2n, 0n, __th_18);
  const __th_20 = xaObjWasmOp(106n, __th_19);
  const __th_21 = xaObjWasmLocalGet(lsrc, __th_20);
  const __th_22 = xaObjWasmOp(167n, __th_21);
  const __th_23 = xaObjWasmLocalGet(lt, __th_22);
  const __th_24 = xaObjWasmMemoryCopy(__th_23);
  const __th_25 = xaObjWasmI32Const((scr + 24n), __th_24);
  const __th_26 = xaObjWasmI32Const((scr + 24n), __th_25);
  const __th_27 = xaObjWasmMem(40n, 2n, 0n, __th_26);
  const __th_28 = xaObjWasmLocalGet(lt, __th_27);
  const __th_29 = xaObjWasmOp(106n, __th_28);
  const __th_30 = xaObjWasmLocalTee(lt, __th_29);
  const __th_31 = xaObjWasmMem(54n, 2n, 0n, __th_30);
  const __th_32 = xaObjWasmI32Const(xaBeWasmLasterr(), __th_31);
  const __th_33 = xaObjWasmLocalGet(lt, __th_32);
  const __th_34 = xaObjWasmOp(106n, __th_33);
  const __th_35 = xaObjWasmI32Const(0n, __th_34);
  return xaObjWasmMem(58n, 0n, 0n, __th_35);
}

/** Load the table index only after checking the untagged closure address. */
export function xaBeWasmLoadCloIndex(clo: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet(clo, __th_1);
  const __th_3 = xaObjWasmI64Const(-8n, __th_2);
  const __th_4 = xaObjWasmOp(131n, __th_3);
  const __th_5 = xaBeWasmChkAddr(16n, fx_2, mc, __th_4);
  const __th_6 = xaObjWasmMem(41n, 3n, 8n, __th_5);
  return xaObjWasmOp(167n, __th_6);
}

/** Dispatch apply's vector through a counted, non-moving copy of its argument values. */
export function xaBeWasmCallVectorBody(mc: unknown): unknown {
  const fx_2 = xaBeWasmGenFx(2n, 1030n);
  const vec_2 = fx_2.get("ti");
  const argc = fx_2.get("ti2");
  return [
    xaBeWasmGenLocals(),
    (() => {
      const __th_1 = null;
      const __th_2 = xaObjWasmLocalGet(0n, __th_1);
      const __th_3 = xaObjWasmI64Const(7n, __th_2);
      const __th_4 = xaObjWasmOp(131n, __th_3);
      const __th_5 = xaObjWasmI64Const(4n, __th_4);
      const __th_6 = xaObjWasmOp(82n, __th_5);
      const __th_7 = xaObjWasmIf(64n, __th_6);
      const __th_8 = xaObjWasmCall(xaBeWasmFidx("rt_err_notfn", mc), __th_7);
      const __th_9 = xaObjWasmUnreachable(__th_8);
      const __th_10 = xaObjWasmEnd(__th_9);
      const __th_11 = xaObjWasmLocalGet(1n, __th_10);
      const __th_12 = xaObjWasmI64Const(7n, __th_11);
      const __th_13 = xaObjWasmOp(131n, __th_12);
      const __th_14 = xaObjWasmI64Const(5n, __th_13);
      const __th_15 = xaObjWasmOp(82n, __th_14);
      const __th_16 = xaObjWasmIf(64n, __th_15);
      const __th_17 = xaObjWasmCall(xaBeWasmFidx("rt_err_not_vec", mc), __th_16);
      const __th_18 = xaObjWasmUnreachable(__th_17);
      const __th_19 = xaObjWasmEnd(__th_18);
      const __th_20 = xaObjWasmLocalGet(1n, __th_19);
      const __th_21 = xaObjWasmI64Const(5n, __th_20);
      const __th_22 = xaObjWasmOp(125n, __th_21);
      const __th_23 = xaBeWasmChkAddr(16n, fx_2, mc, __th_22);
      const __th_24 = xaObjWasmLocalTee(vec_2, __th_23);
      const __th_25 = xaObjWasmMem(41n, 3n, 0n, __th_24);
      const __th_26 = xaObjWasmI64Const(248n, __th_25);
      const __th_27 = xaObjWasmOp(131n, __th_26);
      const __th_28 = xaObjWasmI64Const(104n, __th_27);
      const __th_29 = xaObjWasmOp(82n, __th_28);
      const __th_30 = xaObjWasmIf(64n, __th_29);
      const __th_31 = xaObjWasmCall(xaBeWasmFidx("rt_err_not_vec", mc), __th_30);
      const __th_32 = xaObjWasmUnreachable(__th_31);
      const __th_33 = xaObjWasmEnd(__th_32);
      const __th_34 = xaObjWasmLocalGet(vec_2, __th_33);
      const __th_35 = xaObjWasmMem(41n, 3n, 8n, __th_34);
      const __th_36 = xaObjWasmLocalTee(fx_2.get("tb"), __th_35);
      const __th_37 = xaObjWasmI64Const(1030n, __th_36);
      const __th_38 = xaObjWasmOp(86n, __th_37);
      const __th_39 = xaObjWasmIf(64n, __th_38);
      const __th_40 = xaObjWasmCall(xaBeWasmFidx("rt_prim_oob", mc), __th_39);
      const __th_41 = xaObjWasmUnreachable(__th_40);
      const __th_42 = xaObjWasmEnd(__th_41);
      const __th_43 = xaObjWasmLocalGet(fx_2.get("tb"), __th_42);
      const __th_44 = xaObjWasmOp(167n, __th_43);
      const __th_45 = xaObjWasmLocalSet(argc, __th_44);
      const __th_46 = xaObjWasmLocalGet(vec_2, __th_45);
      const __th_47 = xaObjWasmOp(173n, __th_46);
      const __th_48 = xaObjWasmI64Const(4080n, __th_47);
      const __th_49 = xaObjWasmOp(125n, __th_48);
      const __th_50 = xaObjWasmLocalGet(fx_2.get("tb"), __th_49);
      const __th_51 = xaObjWasmI64Const(3n, __th_50);
      const __th_52 = xaObjWasmOp(134n, __th_51);
      const __th_53 = xaObjWasmOp(124n, __th_52);
      const __th_54 = xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_53);
      const __th_55 = xaObjWasmOp(86n, __th_54);
      const __th_56 = xaObjWasmIf(64n, __th_55);
      const __th_57 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_56);
      const __th_58 = xaObjWasmUnreachable(__th_57);
      const __th_59 = xaObjWasmEnd(__th_58);
      const __th_60 = xaBeWasmPro(fx_2, mc, __th_59);
      const __th_61 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_60);
      const __th_62 = xaObjWasmLocalGet(vec_2, __th_61);
      const __th_63 = xaObjWasmI32Const(16n, __th_62);
      const __th_64 = xaObjWasmOp(106n, __th_63);
      const __th_65 = xaObjWasmLocalGet(argc, __th_64);
      const __th_66 = xaObjWasmI32Const(3n, __th_65);
      const __th_67 = xaObjWasmOp(116n, __th_66);
      const __th_68 = xaObjWasmMemoryCopy(__th_67);
      const __th_69 = xaObjWasmLocalGet(0n, __th_68);
      const __th_70 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_69);
      const __th_71 = xaObjWasmLocalGet(argc, __th_70);
      const __th_72 = xaBeWasmLoadCloIndex(0n, fx_2, mc, __th_71);
      const __th_73 = xaObjWasmCallIndirect(xaBeWasmCloType(), __th_72);
      return xaBeWasmEpi(fx_2, __th_73);
    })()
  ];
}

/** Build the wasm body (reversed) of a handwritten runtime intrinsic; returns (locals body-rev). */
export function xaBeWasmStubBody(nm: unknown, mc: unknown): unknown {
  const wasi = mc.get("wasi");
  const scr = xaBeWasmScratch();
  if (al_equal(nm, "rt_gc_entry")) {
    return [null, xaObjWasmCall(xaBeWasmFidx("rt_gc_run", mc), null)];
  } else if (al_equal(nm, "rt_call_clo")) {
    return [
      [126n],
      (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmLocalGet(0n, __th_1);
        const __th_3 = xaObjWasmI64Const(7n, __th_2);
        const __th_4 = xaObjWasmOp(131n, __th_3);
        const __th_5 = xaObjWasmI64Const(4n, __th_4);
        const __th_6 = xaObjWasmOp(82n, __th_5);
        const __th_7 = xaObjWasmIf(64n, __th_6);
        const __th_8 = xaObjWasmCall(xaBeWasmFidx("rt_err_notfn", mc), __th_7);
        const __th_9 = xaObjWasmUnreachable(__th_8);
        const __th_10 = xaObjWasmEnd(__th_9);
        const __th_11 = xaObjWasmLocalGet(0n, __th_10);
        const __th_12 = xaObjWasmLocalGet(2n, __th_11);
        const __th_13 = xaObjWasmOp(167n, __th_12);
        const __th_14 = xaObjWasmLocalGet(1n, __th_13);
        const __th_15 = xaObjWasmOp(167n, __th_14);
        const __th_16 = xaBeWasmLoadCloIndex(0n, mapPut(new Map(), "ta", 3n), mc, __th_15);
        return xaObjWasmReturnCallIndirect(xaBeWasmCloType(), __th_16);
      })()
    ];
  } else if (al_equal(nm, "rt_call_clo_vec")) {
    return xaBeWasmCallVectorBody(mc);
  } else if ((al_equal(nm, "rt_sha256_blocks_shani") ||
    al_equal(nm, "rt_sb_longjmp") ||
    al_equal(nm, "rt_jit_invoke_tramp") ||
    al_equal(nm, "rt_lib_run_init_on_tc"))) {
    return [null, xaObjWasmUnreachable(null)];
  } else if (al_equal(nm, "rt_clone_thread")) {
    return [null, xaObjWasmI64Const(-38n, null)];
  } else if (al_equal(nm, "rt_wasm_memory_size")) {
    return [
      [126n],
      (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmMemorySize(__th_1);
        const __th_3 = xaObjWasmOp(173n, __th_2);
        const __th_4 = xaObjWasmLocalTee(0n, __th_3);
        const __th_5 = xaObjWasmI64Const(16n, __th_4);
        const __th_6 = xaObjWasmOp(134n, __th_5);
        const __th_7 = xaObjWasmI64Const(4096n, __th_6);
        const __th_8 = xaObjWasmOp(125n, __th_7);
        const __th_9 = xaObjWasmGlobalSet(xaBeWasmGMemlim(), __th_8);
        return xaObjWasmLocalGet(0n, __th_9);
      })()
    ];
  } else if (al_equal(nm, "rt_wasm_memory_grow")) {
    return [
      [127n],
      (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmLocalGet(0n, __th_1);
        const __th_3 = xaObjWasmOp(167n, __th_2);
        const __th_4 = xaObjWasmMemoryGrow(__th_3);
        const __th_5 = xaObjWasmLocalTee(1n, __th_4);
        const __th_6 = xaObjWasmI32Const(-1n, __th_5);
        const __th_7 = xaObjWasmOp(71n, __th_6);
        const __th_8 = xaObjWasmIf(64n, __th_7);
        const __th_9 = xaObjWasmMemorySize(__th_8);
        const __th_10 = xaObjWasmOp(173n, __th_9);
        const __th_11 = xaObjWasmI64Const(16n, __th_10);
        const __th_12 = xaObjWasmOp(134n, __th_11);
        const __th_13 = xaObjWasmI64Const(4096n, __th_12);
        const __th_14 = xaObjWasmOp(125n, __th_13);
        const __th_15 = xaObjWasmGlobalSet(xaBeWasmGMemlim(), __th_14);
        const __th_16 = xaObjWasmEnd(__th_15);
        const __th_17 = xaObjWasmLocalGet(1n, __th_16);
        return xaObjWasmOp(172n, __th_17);
      })()
    ];
  } else if (al_equal(nm, "rt_wasm_host_write")) {
    const pre = (() => {
      const __th_1 = null;
      const __th_2 = xaObjWasmLocalGet(0n, __th_1);
      const __th_3 = xaObjWasmI64Const(2n, __th_2);
      const __th_4 = xaObjWasmOp(81n, __th_3);
      const __th_5 = xaObjWasmIf(64n, __th_4);
      const __th_6 = xaBeWasmLasterrAppend(1n, 2n, 3n, __th_5);
      return xaObjWasmEnd(__th_6);
    })();
    if (al_truthy(wasi)) {
      return [
        [127n],
        (() => {
          const __th_1 = pre;
          const __th_2 = xaObjWasmI32Const((scr + 16n), __th_1);
          const __th_3 = xaObjWasmLocalGet(1n, __th_2);
          const __th_4 = xaObjWasmOp(167n, __th_3);
          const __th_5 = xaObjWasmMem(54n, 2n, 0n, __th_4);
          const __th_6 = xaObjWasmI32Const((scr + 20n), __th_5);
          const __th_7 = xaObjWasmLocalGet(2n, __th_6);
          const __th_8 = xaObjWasmOp(167n, __th_7);
          const __th_9 = xaObjWasmMem(54n, 2n, 0n, __th_8);
          const __th_10 = xaObjWasmLocalGet(0n, __th_9);
          const __th_11 = xaObjWasmOp(167n, __th_10);
          const __th_12 = xaObjWasmI32Const((scr + 16n), __th_11);
          const __th_13 = xaObjWasmI32Const(1n, __th_12);
          const __th_14 = xaObjWasmI32Const((scr + 32n), __th_13);
          const __th_15 = xaObjWasmCall(xaBeWasmFidx("wasi_fd_write", mc), __th_14);
          const __th_16 = xaObjWasmLocalTee(3n, __th_15);
          const __th_17 = xaObjWasmIf(126n, __th_16);
          const __th_18 = xaObjWasmI64Const(0n, __th_17);
          const __th_19 = xaObjWasmLocalGet(3n, __th_18);
          const __th_20 = xaObjWasmOp(173n, __th_19);
          const __th_21 = xaObjWasmOp(125n, __th_20);
          const __th_22 = xaObjWasmElse(__th_21);
          const __th_23 = xaObjWasmI32Const((scr + 32n), __th_22);
          const __th_24 = xaObjWasmMem(53n, 2n, 0n, __th_23);
          return xaObjWasmEnd(__th_24);
        })()
      ];
    } else {
      return [
        [127n],
        (() => {
          const __th_1 = pre;
          const __th_2 = xaObjWasmLocalGet(0n, __th_1);
          const __th_3 = xaObjWasmI64Const(1n, __th_2);
          const __th_4 = xaObjWasmOp(81n, __th_3);
          const __th_5 = xaObjWasmLocalGet(0n, __th_4);
          const __th_6 = xaObjWasmI64Const(2n, __th_5);
          const __th_7 = xaObjWasmOp(81n, __th_6);
          const __th_8 = xaObjWasmOp(114n, __th_7);
          const __th_9 = xaObjWasmOp(69n, __th_8);
          const __th_10 = xaObjWasmIf(64n, __th_9);
          const __th_11 = xaObjWasmI64Const(-9n, __th_10);
          const __th_12 = xaObjWasmReturn(__th_11);
          const __th_13 = xaObjWasmEnd(__th_12);
          const __th_14 = xaObjWasmI32Const(xaBeWasmOutbufCap(), __th_13);
          const __th_15 = xaObjWasmI32Const(scr, __th_14);
          const __th_16 = xaObjWasmMem(40n, 2n, 0n, __th_15);
          const __th_17 = xaObjWasmOp(107n, __th_16);
          const __th_18 = xaObjWasmLocalGet(2n, __th_17);
          const __th_19 = xaObjWasmOp(167n, __th_18);
          const __th_20 = xaObjWasmLocalTee(3n, __th_19);
          const __th_21 = xaObjWasmI32Const(xaBeWasmOutbufCap(), __th_20);
          const __th_22 = xaObjWasmI32Const(scr, __th_21);
          const __th_23 = xaObjWasmMem(40n, 2n, 0n, __th_22);
          const __th_24 = xaObjWasmOp(107n, __th_23);
          const __th_25 = xaObjWasmLocalGet(3n, __th_24);
          const __th_26 = xaObjWasmOp(73n, __th_25);
          const __th_27 = xaObjWasmSelect(__th_26);
          const __th_28 = xaObjWasmLocalSet(3n, __th_27);
          const __th_29 = xaObjWasmI32Const(xaBeWasmOutbuf(), __th_28);
          const __th_30 = xaObjWasmI32Const(scr, __th_29);
          const __th_31 = xaObjWasmMem(40n, 2n, 0n, __th_30);
          const __th_32 = xaObjWasmOp(106n, __th_31);
          const __th_33 = xaObjWasmLocalGet(1n, __th_32);
          const __th_34 = xaObjWasmOp(167n, __th_33);
          const __th_35 = xaObjWasmLocalGet(3n, __th_34);
          const __th_36 = xaObjWasmMemoryCopy(__th_35);
          const __th_37 = xaObjWasmI32Const(scr, __th_36);
          const __th_38 = xaObjWasmI32Const(scr, __th_37);
          const __th_39 = xaObjWasmMem(40n, 2n, 0n, __th_38);
          const __th_40 = xaObjWasmLocalGet(3n, __th_39);
          const __th_41 = xaObjWasmOp(106n, __th_40);
          const __th_42 = xaObjWasmMem(54n, 2n, 0n, __th_41);
          return xaObjWasmLocalGet(2n, __th_42);
        })()
      ];
    }
  } else if (al_equal(nm, "rt_wasm_host_read")) {
    if (al_truthy(wasi)) {
      return [
        [127n],
        (() => {
          const __th_1 = null;
          const __th_2 = xaObjWasmI32Const((scr + 16n), __th_1);
          const __th_3 = xaObjWasmLocalGet(1n, __th_2);
          const __th_4 = xaObjWasmOp(167n, __th_3);
          const __th_5 = xaObjWasmMem(54n, 2n, 0n, __th_4);
          const __th_6 = xaObjWasmI32Const((scr + 20n), __th_5);
          const __th_7 = xaObjWasmLocalGet(2n, __th_6);
          const __th_8 = xaObjWasmOp(167n, __th_7);
          const __th_9 = xaObjWasmMem(54n, 2n, 0n, __th_8);
          const __th_10 = xaObjWasmLocalGet(0n, __th_9);
          const __th_11 = xaObjWasmOp(167n, __th_10);
          const __th_12 = xaObjWasmI32Const((scr + 16n), __th_11);
          const __th_13 = xaObjWasmI32Const(1n, __th_12);
          const __th_14 = xaObjWasmI32Const((scr + 32n), __th_13);
          const __th_15 = xaObjWasmCall(xaBeWasmFidx("wasi_fd_read", mc), __th_14);
          const __th_16 = xaObjWasmLocalTee(3n, __th_15);
          const __th_17 = xaObjWasmIf(126n, __th_16);
          const __th_18 = xaObjWasmI64Const(0n, __th_17);
          const __th_19 = xaObjWasmLocalGet(3n, __th_18);
          const __th_20 = xaObjWasmOp(173n, __th_19);
          const __th_21 = xaObjWasmOp(125n, __th_20);
          const __th_22 = xaObjWasmElse(__th_21);
          const __th_23 = xaObjWasmI32Const((scr + 32n), __th_22);
          const __th_24 = xaObjWasmMem(53n, 2n, 0n, __th_23);
          return xaObjWasmEnd(__th_24);
        })()
      ];
    } else {
      return [null, xaObjWasmI64Const(0n, null)];
    }
  } else if (al_equal(nm, "rt_wasm_host_exit")) {
    if ((al_truthy(wasi) && (!al_truthy(mc.get("lib-p"))))) {
      return [
        null,
        (() => {
          const __th_1 = null;
          const __th_2 = xaObjWasmLocalGet(0n, __th_1);
          const __th_3 = xaObjWasmOp(167n, __th_2);
          const __th_4 = xaObjWasmCall(xaBeWasmFidx("wasi_proc_exit", mc), __th_3);
          return xaObjWasmUnreachable(__th_4);
        })()
      ];
    } else {
      return [
        null,
        (() => {
          const __th_1 = null;
          const __th_2 = xaObjWasmI32Const((scr + 8n), __th_1);
          const __th_3 = xaObjWasmLocalGet(0n, __th_2);
          const __th_4 = xaObjWasmMem(55n, 3n, 0n, __th_3);
          return xaObjWasmThrow(xaBeWasmExitTag(), __th_4);
        })()
      ];
    }
  } else if (al_equal(nm, "rt_wasm_clock_ns")) {
    if (al_truthy(wasi)) {
      return [
        null,
        (() => {
          const __th_1 = null;
          const __th_2 = xaObjWasmLocalGet(0n, __th_1);
          const __th_3 = xaObjWasmI64Const(3n, __th_2);
          const __th_4 = xaObjWasmOp(86n, __th_3);
          const __th_5 = xaObjWasmIf(127n, __th_4);
          const __th_6 = xaObjWasmI32Const(1n, __th_5);
          const __th_7 = xaObjWasmElse(__th_6);
          const __th_8 = xaObjWasmLocalGet(0n, __th_7);
          const __th_9 = xaObjWasmOp(167n, __th_8);
          const __th_10 = xaObjWasmEnd(__th_9);
          const __th_11 = xaObjWasmI64Const(1n, __th_10);
          const __th_12 = xaObjWasmI32Const((scr + 48n), __th_11);
          const __th_13 = xaObjWasmCall(xaBeWasmFidx("wasi_clock_time_get", mc), __th_12);
          const __th_14 = xaObjWasmIf(126n, __th_13);
          const __th_15 = xaObjWasmI64Const(-5n, __th_14);
          const __th_16 = xaObjWasmElse(__th_15);
          const __th_17 = xaObjWasmI32Const((scr + 48n), __th_16);
          const __th_18 = xaObjWasmMem(41n, 3n, 0n, __th_17);
          return xaObjWasmEnd(__th_18);
        })()
      ];
    } else {
      return [
        null,
        (() => {
          const __th_1 = null;
          const __th_2 = xaObjWasmI32Const((scr + 48n), __th_1);
          const __th_3 = xaObjWasmI32Const((scr + 48n), __th_2);
          const __th_4 = xaObjWasmMem(41n, 3n, 0n, __th_3);
          const __th_5 = xaObjWasmI64Const(1000n, __th_4);
          const __th_6 = xaObjWasmOp(124n, __th_5);
          const __th_7 = xaObjWasmMem(55n, 3n, 0n, __th_6);
          const __th_8 = xaObjWasmI32Const((scr + 48n), __th_7);
          return xaObjWasmMem(41n, 3n, 0n, __th_8);
        })()
      ];
    }
  } else if (al_equal(nm, "rt_wasm_oob_trap")) {
    return [null, xaBeWasmFatalStubBody("rt_wasm_msg_oob", al_len(xaBeWasmMsgOob()), mc)];
  } else if (al_equal(nm, "rt_wasm_stack_trap")) {
    return [null, xaBeWasmFatalStubBody("rt_wasm_msg_stk", al_len(xaBeWasmMsgStk()), mc)];
  } else if (al_equal(nm, "rt_wasm_reset_state")) {
    return [[127n], xaBeWasmResetStateBody(mc)];
  } else if (al_equal(nm, "rt_wasm_restore_state")) {
    return [null, xaBeWasmRestoreStateBody(mc)];
  } else if (al_equal(nm, "rt_wasm_host_return")) {
    return [[127n], xaBeWasmHostReturnBody(mc)];
  } else {
    throw new Error(("xa-be-wasm: no stub body for " + nm));
  }
}

/**
 * Report a fatal runtime error from the static message at data label lbl (n bytes) without touching the shadow stack:
 * write it to stderr (also the last-error buffer of export-c callers), then leave through rt_wasm_host_exit (WASI
 * proc_exit in a standalone WASI module, else the exit tag that export-c wrappers and the entry point catch).
 */
export function xaBeWasmFatalStubBody(lbl: unknown, n: unknown, mc: unknown): unknown {
  const __th_1 = null;
  const __th_2 = xaObjWasmI64Const(2n, __th_1);
  const __th_3 = xaBeWasmAddr64(lbl, 0n, __th_2);
  const __th_4 = xaObjWasmI64Const(n, __th_3);
  const __th_5 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_host_write", mc), __th_4);
  const __th_6 = xaObjWasmDrop(__th_5);
  const __th_7 = xaObjWasmI64Const(1n, __th_6);
  const __th_8 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_host_exit", mc), __th_7);
  return xaObjWasmUnreachable(__th_8);
}

/**
 * Unwind the with-arena depth to the i64 pushed by the reversed fragment tgt, calling rt_arena_unwind_to_depth only
 * when it differs from TC[65496].
 */
export function xaBeWasmUnwindArenaTo(tgt: unknown, mc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmI32Const(xaBeWasmTcArenaDepth(), __th_1);
  const __th_3 = xaObjWasmMem(41n, 3n, 0n, __th_2);
  const __th_4 = xaBeWasmAccAppend(tgt, __th_3);
  const __th_5 = xaObjWasmOp(82n, __th_4);
  const __th_6 = xaObjWasmIf(64n, __th_5);
  const __th_7 = xaBeWasmAccAppend(tgt, __th_6);
  const __th_8 = xaObjWasmI64Const(1n, __th_7);
  const __th_9 = xaObjWasmCall(xaBeWasmFidx("rt_arena_unwind_to_depth", mc), __th_8);
  return xaObjWasmEnd(__th_9);
}

/**
 * Release FFI cleanup buffers down to the list head pushed by the reversed fragment tgt, calling rt_ffi_cleanup_unwind
 * only when it differs from TC[70064].
 */
export function xaBeWasmUnwindFfiTo(tgt: unknown, mc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmI32Const(xaBeWasmTcFfiTop(), __th_1);
  const __th_3 = xaObjWasmMem(41n, 3n, 0n, __th_2);
  const __th_4 = xaBeWasmAccAppend(tgt, __th_3);
  const __th_5 = xaObjWasmOp(82n, __th_4);
  const __th_6 = xaObjWasmIf(64n, __th_5);
  const __th_7 = xaBeWasmAccAppend(tgt, __th_6);
  const __th_8 = xaObjWasmCall(xaBeWasmFidx("rt_ffi_cleanup_unwind", mc), __th_7);
  return xaObjWasmEnd(__th_8);
}

/** Store the i64 pushed by the reversed fragment tgt as the c-str scratch arena top (TC[70080]). */
export function xaBeWasmSetCstrTop(tgt: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmI32Const(xaBeWasmTcCstrTop(), __th_1);
  const __th_3 = xaBeWasmAccAppend(tgt, __th_2);
  return xaObjWasmMem(55n, 3n, 0n, __th_3);
}

/**
 * Body of rt_wasm_restore_state(ssp fp ad fc cs ir): reinstate the activation state an export-c wrapper or the entry
 * point saved on entry, releasing the arenas and FFI buffers the activation left behind.
 */
export function xaBeWasmRestoreStateBody(mc: unknown): unknown {
  const __th_1 = null;
  const __th_2 = xaObjWasmLocalGet(0n, __th_1);
  const __th_3 = xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_2);
  const __th_4 = xaObjWasmLocalGet(1n, __th_3);
  const __th_5 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_4);
  const __th_6 = xaBeWasmUnwindArenaTo(xaObjWasmLocalGet(2n, null), mc, __th_5);
  const __th_7 = xaBeWasmUnwindFfiTo(xaObjWasmLocalGet(3n, null), mc, __th_6);
  const __th_8 = xaBeWasmSetCstrTop(xaObjWasmLocalGet(4n, null), __th_7);
  const __th_9 = xaObjWasmLocalGet(5n, __th_8);
  return xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_9);
}

/**
 * Body of rt_wasm_host_return: pop the host import record at $imp_rec once the import returned, restoring the caller's
 * $ssp, $fp and in-wasm flag and unwinding arena or FFI state a nested export left behind if the host caught its trap
 * (the import result stays on the caller's operand stack). $fp is back on the caller's live frame before the unwind
 * routines run (a collection they trigger walks that chain), and the record stays reserved until its fields are read.
 */
export function xaBeWasmHostReturnBody(mc: unknown): unknown {
  const rec = xaObjWasmLocalGet(0n, null);
  const __th_1 = null;
  const __th_2 = xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_1);
  const __th_3 = xaObjWasmOp(167n, __th_2);
  const __th_4 = xaObjWasmLocalSet(0n, __th_3);
  const __th_5 = xaObjWasmLocalGet(0n, __th_4);
  const __th_6 = xaObjWasmOp(173n, __th_5);
  const __th_7 = xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_6);
  const __th_8 = xaObjWasmLocalGet(0n, __th_7);
  const __th_9 = xaObjWasmMem(41n, 3n, 8n, __th_8);
  const __th_10 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_9);
  const __th_11 = xaBeWasmUnwindArenaTo(xaObjWasmMem(41n, 3n, 16n, rec), mc, __th_10);
  const __th_12 = xaBeWasmUnwindFfiTo(xaObjWasmMem(41n, 3n, 24n, rec), mc, __th_11);
  const __th_13 = xaBeWasmSetCstrTop(xaObjWasmMem(41n, 3n, 32n, rec), __th_12);
  const __th_14 = xaObjWasmLocalGet(0n, __th_13);
  const __th_15 = xaObjWasmMem(41n, 3n, 40n, __th_14);
  const __th_16 = xaObjWasmOp(167n, __th_15);
  const __th_17 = xaObjWasmGlobalSet(xaBeWasmGAct(), __th_16);
  const __th_18 = xaObjWasmLocalGet(0n, __th_17);
  const __th_19 = xaObjWasmMem(41n, 3n, 0n, __th_18);
  const __th_20 = xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_19);
  const __th_21 = xaObjWasmLocalGet(0n, __th_20);
  const __th_22 = xaObjWasmOp(173n, __th_21);
  const __th_23 = xaObjWasmI64Const(xaBeWasmHostRecSize(), __th_22);
  const __th_24 = xaObjWasmOp(124n, __th_23);
  return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_24);
}

/**
 * Body of rt_wasm_reset_state, run when a host entry finds the in-wasm flag still set (an uncatchable trap killed the
 * previous activation): with no suspended host import return to the idle baseline, else roll back to the innermost
 * import record, whose caller may still be live. Clears the flag.
 */
export function xaBeWasmResetStateBody(mc: unknown): unknown {
  const rec = xaObjWasmLocalGet(0n, null);
  const zero = xaObjWasmI64Const(0n, null);
  const __th_1 = null;
  const __th_2 = xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_1);
  const __th_3 = xaObjWasmOp(80n, __th_2);
  const __th_4 = xaObjWasmIf(64n, __th_3);
  const __th_5 = xaObjWasmI64Const(xaBeWasmShadowHi(), __th_4);
  const __th_6 = xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_5);
  const __th_7 = xaObjWasmI64Const(0n, __th_6);
  const __th_8 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_7);
  const __th_9 = xaBeWasmUnwindArenaTo(zero, mc, __th_8);
  const __th_10 = xaBeWasmUnwindFfiTo(zero, mc, __th_9);
  const __th_11 = xaBeWasmSetCstrTop(zero, __th_10);
  const __th_12 = xaObjWasmElse(__th_11);
  const __th_13 = xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_12);
  const __th_14 = xaObjWasmOp(167n, __th_13);
  const __th_15 = xaObjWasmLocalSet(0n, __th_14);
  const __th_16 = xaObjWasmLocalGet(0n, __th_15);
  const __th_17 = xaObjWasmOp(173n, __th_16);
  const __th_18 = xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_17);
  const __th_19 = xaObjWasmLocalGet(0n, __th_18);
  const __th_20 = xaObjWasmMem(41n, 3n, 8n, __th_19);
  const __th_21 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_20);
  const __th_22 = xaBeWasmUnwindArenaTo(xaObjWasmMem(41n, 3n, 16n, rec), mc, __th_21);
  const __th_23 = xaBeWasmUnwindFfiTo(xaObjWasmMem(41n, 3n, 24n, rec), mc, __th_22);
  const __th_24 = xaBeWasmSetCstrTop(xaObjWasmMem(41n, 3n, 32n, rec), __th_23);
  const __th_25 = xaObjWasmEnd(__th_24);
  const __th_26 = xaObjWasmI32Const(0n, __th_25);
  return xaObjWasmGlobalSet(xaBeWasmGAct(), __th_26);
}

/** Root a variadic tail handoff before calling code that can allocate or enter another closure. */
export function xaBeWasmThunkVar(info: unknown, rvt: unknown, mc: unknown, acc: unknown): unknown {
  const fx_2 = xaBeWasmGenFx(3n, 1024n);
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet(1n, __th_1);
  const __th_3 = xaBeWasmAddr32("rt_wasm_tail_argv", 0n, __th_2);
  const __th_4 = xaObjWasmOp(70n, __th_3);
  const __th_5 = xaObjWasmIf(((rvt === null) ? 64n : rvt), __th_4);
  const __th_6 = xaBeWasmPro(fx_2, mc, __th_5);
  const __th_7 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_6);
  const __th_8 = xaObjWasmLocalGet(1n, __th_7);
  const __th_9 = xaObjWasmLocalGet(2n, __th_8);
  const __th_10 = xaObjWasmI32Const(3n, __th_9);
  const __th_11 = xaObjWasmOp(116n, __th_10);
  const __th_12 = xaObjWasmMemoryCopy(__th_11);
  const __th_13 = xaObjWasmLocalGet(2n, __th_12);
  const __th_14 = xaObjWasmOp(173n, __th_13);
  const __th_15 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_14);
  const __th_16 = xaObjWasmOp(173n, __th_15);
  const __th_17 = xaObjWasmCall(nth(0n, info), __th_16);
  const __th_18 = xaBeWasmEpi(fx_2, __th_17);
  const __th_19 = xaObjWasmElse(__th_18);
  const __th_20 = xaObjWasmLocalGet(2n, __th_19);
  const __th_21 = xaObjWasmOp(173n, __th_20);
  const __th_22 = xaObjWasmLocalGet(1n, __th_21);
  const __th_23 = xaObjWasmOp(173n, __th_22);
  const __th_24 = xaObjWasmCall(nth(0n, info), __th_23);
  return xaObjWasmEnd(__th_24);
}

/** Build the closure-entry thunk (env i64, argv i32, argc i32) -> i64 for callable `nm`. */
export function xaBeWasmThunkBody(nm: unknown, mc: unknown): unknown {
  const info = xaBeWasmFnInfo(nm, mc);
  const ptys = nth(1n, info);
  const n = xaListLen(ptys);
  const rvt = xaBeWasmInfoRvt(info);
  if (al_truthy(xaBeWasmVariadicP(nm, mc))) {
    const a = (() => {
      const __th_1 = null;
      const __th_2 = xaObjWasmLocalGet(0n, __th_1);
      const __th_3 = xaObjWasmGlobalSet(xaBeWasmGClo(), __th_2);
      return xaBeWasmThunkVar(info, rvt, mc, __th_3);
    })();
    return xaBeWasmThunkRet(rvt, a);
  } else {
    const a0 = (() => {
      const __th_1 = null;
      const __th_2 = xaObjWasmLocalGet(2n, __th_1);
      const __th_3 = xaObjWasmI32Const(n, __th_2);
      const __th_4 = xaObjWasmOp(71n, __th_3);
      const __th_5 = xaObjWasmIf(64n, __th_4);
      const __th_6 = xaObjWasmLocalGet(0n, __th_5);
      const __th_7 = xaObjWasmLocalGet(2n, __th_6);
      const __th_8 = xaObjWasmOp(173n, __th_7);
      const __th_9 = xaObjWasmCall(xaBeWasmFidx("rt_err_arity_clo", mc), __th_8);
      const __th_10 = xaObjWasmUnreachable(__th_9);
      const __th_11 = xaObjWasmEnd(__th_10);
      const __th_12 = xaObjWasmLocalGet(0n, __th_11);
      return xaObjWasmGlobalSet(xaBeWasmGClo(), __th_12);
    })();
    const a1 = xaBeWasmThunkArgs(ptys, 0n, a0);
    if (((!(rvt === null)) && (rvt === 126n))) {
      return xaObjWasmReturnCall(nth(0n, info), a1);
    } else {
      return xaBeWasmThunkRet(rvt, xaObjWasmCall(nth(0n, info), a1));
    }
  }
}

/** Load thunk arguments argv[i] converted to the callee's parameter valtypes. */
export function xaBeWasmThunkArgs(ptys: unknown, i: unknown, acc: unknown): unknown {
  if ((ptys === null)) {
    return acc;
  } else {
    return xaBeWasmThunkArgs(tail(ptys), al_wrap((i + 1n)), xaBeWasmConv(126n, xaBeWasmVt(head(ptys)), xaObjWasmMem(41n, 3n, al_wrap((8n * i)), xaObjWasmLocalGet(1n, acc))));
  }
}

/** Convert a thunk callee's primary result to the uniform i64 result. */
export function xaBeWasmThunkRet(rvt: unknown, acc: unknown): unknown {
  if ((rvt === null)) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmI32Const(1n, __th_1);
    const __th_3 = xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2);
    return xaObjWasmI64Const(7n, __th_3);
  } else {
    return xaBeWasmConv(rvt, 126n, acc);
  }
}

/**
 * The exchange starts at 4 MiB and grows from the linear-memory tail shared with mmap. The 256 MiB
 * instance limit includes runtime/heap, static data, and headers. Hosts must refresh views after growth.
 * Allocate contiguous, non-moving FFI blocks and return 0 if no range can satisfy a request.
 */
export function xaBeWasmRtFfiRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_ffi_take",
      [
        [sym("h"), sym("i64")],
        [sym("sz"), sym("i64")],
        [sym("avail"), sym("i64")],
        [sym("link"), sym("i64")],
        [sym("next"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), sym("avail"), sym("sz")],
        [
          sym("let"),
          [[sym("rem"), sym("i64"), [sym("+"), sym("h"), sym("sz")]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 0n, sym("next")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 8n, [sym("-"), sym("avail"), sym("sz")]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("link")], 0n, sym("rem")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("link")], 0n, sym("next")]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 8n, [sym("or"), sym("sz"), 1n]],
      [sym("ret"), [sym("+"), sym("h"), 16n]]
    ],
    [
      sym("routine"),
      "rt_wasm_ffi_grow",
      [[sym("sz"), sym("i64")], [sym("last"), sym("i64")], [sym("last-link"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("head"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_free_head"]],
          [sym("extent-cell"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_extent"]],
          [sym("extent"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent-cell")], 0n]],
          [sym("end"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent")], 8n]],
          [sym("mm"), sym("i64"), [sym("sym-addr"), "rt_wasm_mm_brk"]],
          [sym("brk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mm")], 0n]],
          [sym("h"), sym("i64"), [sym("+"), sym("brk"), 16n]],
          [sym("link"), sym("i64"), sym("last")]
        ],
        [
          sym("if"),
          [sym("=="), sym("brk"), sym("end")],
          [
            sym("progn"),
            [sym("set!"), sym("h"), sym("brk")],
            [
              sym("if"),
              [sym("!="), sym("last"), sym("head")],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("+"), sym("last"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 8n]],
                  sym("brk")
                ],
                [sym("progn"), [sym("set!"), sym("h"), sym("last")], [sym("set!"), sym("link"), sym("last-link")]]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("need"), sym("i64"), [sym("and"), [sym("+"), sym("h"), sym("sz"), 65535n], -65536n]],
            [sym("top"), sym("i64"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16n]]
          ],
          [
            sym("if"),
            [sym("u>"), sym("need"), sym("top")],
            [
              sym("if"),
              [
                sym("<"),
                [sym("call"), "rt_wasm_memory_grow", [sym("shr"), [sym("-"), sym("need"), sym("top")], 16n]],
                0n
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("brk"), sym("end")],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("brk")], 0n, sym("extent")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("extent-cell")], 0n, sym("brk")],
              [sym("set!"), sym("extent"), sym("brk")]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("extent")], 8n, sym("need")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mm")], 0n, sym("need")],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_wasm_ffi_take",
              sym("h"),
              sym("sz"),
              [sym("-"), sym("need"), sym("h")],
              sym("link"),
              0n
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_ffi_alloc",
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("set!"), sym("n"), 16n]],
      [
        sym("let*"),
        [
          [sym("sz"), sym("i64"), [sym("+"), [sym("and"), [sym("+"), sym("n"), 15n], -16n], 16n]],
          [sym("prev"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_free_head"]],
          [sym("prev-link"), sym("i64"), sym("prev")],
          [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n]]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [sym("csz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
            ],
            [
              sym("if"),
              [sym("u>="), sym("csz"), sym("sz")],
              [
                sym("ret"),
                [sym("call"), "rt_wasm_ffi_take", sym("cur"), sym("sz"), sym("csz"), sym("prev"), sym("nxt")]
              ]
            ],
            [sym("set!"), sym("prev-link"), sym("prev")],
            [sym("set!"), sym("prev"), sym("cur")],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret"), [sym("call"), "rt_wasm_ffi_grow", sym("sz"), sym("prev"), sym("prev-link")]]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_ffi_free",
      [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("base"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_base"]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u<"), sym("p"), [sym("+"), sym("base"), 32n]],
            [sym("!="), [sym("and"), sym("p"), 15n], 0n]
          ],
          [sym("ret")]
        ],
        [sym("if"), [sym("<="), sym("n"), 0n], [sym("set!"), sym("n"), 16n]],
        [
          sym("let*"),
          [
            [sym("h"), sym("i64"), [sym("-"), sym("p"), 16n]],
            [sym("sz"), sym("i64"), [sym("+"), [sym("and"), [sym("+"), sym("n"), 15n], -16n], 16n]],
            [sym("end"), sym("i64"), [sym("+"), sym("h"), sym("sz")]],
            [
              sym("extent"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_ffi_extent"]], 0n]
            ],
            [sym("head"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_free_head"]],
            [sym("prev"), sym("i64"), sym("head")],
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("head")], 0n]],
            [sym("left-sz"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("extent"), 0n], [sym("u<"), sym("h"), [sym("+"), sym("extent"), 16n]]],
            [sym("set!"), sym("extent"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent")], 0n]]
          ],
          [sym("if"), [sym("=="), sym("extent"), 0n], [sym("ret")]],
          [
            sym("if"),
            [sym("u>"), sym("end"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent")], 8n]],
            [sym("ret")]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 8n], [sym("or"), sym("sz"), 1n]],
            [sym("ret")]
          ],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("h")]],
            [sym("set!"), sym("prev"), sym("cur")],
            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u>"), sym("end"), sym("cur")]],
            [sym("ret")]
          ],
          [
            sym("if"),
            [sym("!="), sym("prev"), sym("head")],
            [
              sym("progn"),
              [sym("set!"), sym("left-sz"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n]],
              [sym("if"), [sym("u>"), [sym("+"), sym("prev"), sym("left-sz")], sym("h")], [sym("ret")]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("end"), sym("cur")],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("sz"),
                [sym("+"), sym("sz"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
              ],
              [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("prev"), sym("head")],
              [sym("=="), [sym("+"), sym("prev"), sym("left-sz")], sym("h")]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 8n, 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("prev")],
                8n,
                [sym("+"), sym("left-sz"), sym("sz")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("cur")]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 8n, sym("sz")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n, sym("cur")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("h")]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ]
  ];
}

/** A minimal framed function context for generated code with np params and n GC slots. */
export function xaBeWasmGenFx(np: unknown, n: unknown): unknown {
  const __th_1 = new Map();
  const __th_2 = xaBeWasmMput("name", "__wasm_gen", __th_1);
  const __th_3 = xaBeWasmMput("loc", new Map(), __th_2);
  const __th_4 = xaBeWasmMput("lvt", new Map(), __th_3);
  const __th_5 = xaBeWasmMput("ta", np, __th_4);
  const __th_6 = xaBeWasmMput("tb", al_wrap((np + 1n)), __th_5);
  const __th_7 = xaBeWasmMput("tc", al_wrap((np + 2n)), __th_6);
  const __th_8 = xaBeWasmMput("tf", al_wrap((np + 3n)), __th_7);
  const __th_9 = xaBeWasmMput("tf2", al_wrap((np + 4n)), __th_8);
  const __th_10 = xaBeWasmMput("tg", al_wrap((np + 5n)), __th_9);
  const __th_11 = xaBeWasmMput("tg2", al_wrap((np + 6n)), __th_10);
  const __th_12 = xaBeWasmMput("ti", al_wrap((np + 7n)), __th_11);
  const __th_13 = xaBeWasmMput("ti2", al_wrap((np + 8n)), __th_12);
  const __th_14 = xaBeWasmMput("tpc", al_wrap((np + 9n)), __th_13);
  const __th_15 = xaBeWasmMput("tsb", al_wrap((np + 10n)), __th_14);
  const __th_16 = xaBeWasmMput("tlow", al_wrap((np + 11n)), __th_15);
  const __th_17 = xaBeWasmMput("tprev", al_wrap((np + 12n)), __th_16);
  const __th_18 = xaBeWasmMput("slots", new Map(), __th_17);
  const __th_19 = xaBeWasmMput("K", n, __th_18);
  const __th_20 = xaBeWasmMput("S", 0n, __th_19);
  const __th_21 = xaBeWasmMput("N", n, __th_20);
  const __th_22 = xaBeWasmMput("R", 0n, __th_21);
  const __th_23 = xaBeWasmMput("framed", true, __th_22);
  return xaBeWasmMput("res", null, __th_23);
}

/** Local valtypes of a generated function context (the 13 standard temps). */
export function xaBeWasmGenLocals(): unknown {
  return [126n, 126n, 126n, 124n, 124n, 125n, 125n, 127n, 127n, 127n, 127n, 127n, 126n];
}

/** Push frame slot k's value. */
export function xaBeWasmSlotGet(k: unknown, fx_2: unknown, acc: unknown): unknown {
  return xaObjWasmMem(41n, 3n, al_wrap((8n * k)), xaObjWasmLocalGet(fx_2.get("tsb"), acc));
}

/** Store the i64 produced by `push-rev` (a reversed fragment) into frame slot k. */
export function xaBeWasmSlotPut(k: unknown, pushRev: unknown, fx_2: unknown, acc: unknown): unknown {
  return xaObjWasmMem(
    55n,
    3n,
    al_wrap((8n * k)),
    xaBeWasmAccAppend(pushRev, xaObjWasmLocalGet(fx_2.get("tsb"), acc))
  );
}

/** Pre-intern every symbol, BigInt and string a quoted literal mentions (so startup init sees final tables). */
export function xaBeWasmQIntern(qv: unknown, mc: unknown): unknown {
  if ((qv === null)) {
    return mc;
  } else if (symbolp(qv)) {
    if (al_equal(stringDowncase(al_str(qv)), "t")) {
      return mc;
    } else {
      return mapPut(mc, "cmod", tail(xaCmodInternSym(stringDowncase(al_str(qv)), mc.get("cmod"))));
    }
  } else if ((numberp(qv) && (!f64p(qv)) && (!al_truthy(xaBeA64FixnumFits(qv))))) {
    return mapPut(mc, "cmod", tail(xaCmodInternBig(numberToString(qv), mc.get("cmod"))));
  } else if (pairp(qv)) {
    return xaBeWasmQInternList(qv, mc);
  } else {
    return mc;
  }
}

/** Pre-intern each element of a quoted list spine (and its dotted tail). */
export function xaBeWasmQInternList(xs: unknown, mc: unknown): unknown {
  if ((xs === null)) {
    return mc;
  } else if (pairp(xs)) {
    return xaBeWasmQInternList(tail(xs), xaBeWasmQIntern(head(xs), mc));
  } else {
    return xaBeWasmQIntern(xs, mc);
  }
}

/** Pre-intern all quotes of the cmod. */
export function xaBeWasmQInternAll(quos: unknown, mc: unknown): unknown {
  if ((quos === null)) {
    return mc;
  } else {
    return xaBeWasmQInternAll(tail(quos), xaBeWasmQIntern(tail(head(quos)), mc));
  }
}

/** Schedule reversed list elements without consuming one shadow slot per spine node. */
export function xaBeWasmQPairs(elems: unknown, d: unknown, tasks: unknown): unknown {
  if ((elems === null)) {
    return tasks;
  } else {
    return xaBeWasmQPairs(tail(elems), d, cons([sym("visit"), al_wrap((d + 1n)), head(elems)], cons([sym("pair"), d, null], tasks)));
  }
}

/** Schedule vector elements into consecutive, GC-visible shadow slots. */
export function xaBeWasmQVector(rev: unknown, k: unknown, tasks: unknown): unknown {
  if ((rev === null)) {
    return tasks;
  } else {
    return xaBeWasmQVector(tail(rev), al_wrap((k - 1n)), cons([sym("visit"), k, head(rev)], tasks));
  }
}

/** Emit an atomic quote value; compound values are handled by the worklist. */
export function xaBeWasmQAtom(qv: unknown, mc: unknown): unknown {
  if ((qv === null)) {
    return cons(xaObjWasmI64Const(7n, null), mc);
  } else if (stringp(qv)) {
    return xaBeWasmStrConst(qv, mc, null);
  } else if (symbolp(qv)) {
    return xaBeWasmSymConst(al_str(qv), mc, null);
  } else if (f64p(qv)) {
    return xaBeWasmStaticF64Box(xaBeA64F64ToBits(qv), mc, null);
  } else if (numberp(qv)) {
    return xaBeWasmIntVal(qv, mc, null);
  } else {
    throw new Error(("unsupported on wasm32: quoted literal " + formatSexp(qv)));
  }
}

/** Construct quote objects in postorder, leaving every intermediate rooted across calls. */
export function xaBeWasmQWork(tasks: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((tasks === null)) {
    return cons(acc, mc);
  } else {
    const op = nth(0n, head(tasks));
    const d = nth(1n, head(tasks));
    const rest = tail(tasks);
    const qv = nth(2n, head(tasks));
    if (al_eq(op, sym("pair"))) {
      const call = (() => {
        const __th_1 = null;
        const __th_2 = xaBeWasmSlotGet(al_wrap((d + 1n)), fx_2, __th_1);
        const __th_3 = xaBeWasmSlotGet(d, fx_2, __th_2);
        return xaObjWasmCall(xaBeWasmFidx("rt_b_cons", mc), __th_3);
      })();
      return xaBeWasmQWork(rest, fx_2, mc, xaBeWasmSlotPut(d, call, fx_2, acc));
    } else if (al_eq(op, sym("map"))) {
      const call = xaObjWasmCall(
        xaBeWasmFidx("rt_b_map_from_pairs", mc),
        xaBeWasmSlotGet(al_wrap((d + 1n)), fx_2, null)
      );
      return xaBeWasmQWork(rest, fx_2, mc, xaBeWasmSlotPut(d, call, fx_2, acc));
    } else if (al_eq(op, sym("vec"))) {
      const call = (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmI64Const(qv, __th_1);
        const __th_3 = xaObjWasmLocalGet(fx_2.get("tsb"), __th_2);
        const __th_4 = xaObjWasmI32Const(al_wrap((8n * al_wrap((d + 1n)))), __th_3);
        const __th_5 = xaObjWasmOp(106n, __th_4);
        const __th_6 = xaObjWasmOp(173n, __th_5);
        return xaObjWasmCall(xaBeWasmFidx("rt_b_vec", mc), __th_6);
      })();
      return xaBeWasmQWork(rest, fx_2, mc, xaBeWasmSlotPut(d, call, fx_2, acc));
    } else if ((d >= fx_2.get("N"))) {
      throw new Error("unsupported on wasm32: quoted literal exceeds startup shadow slots");
    } else if ((pairp(qv) && al_eq(head(qv), sym("__xa_vec_lit")))) {
      const n = xaListLen(tail(qv));
      if ((al_wrap((d + n)) >= fx_2.get("N"))) {
        throw new Error("unsupported on wasm32: quoted vector exceeds startup shadow slots");
      } else {
        return xaBeWasmQWork(xaBeWasmQVector(reverse(tail(qv)), al_wrap((d + n)), cons([sym("vec"), d, n], rest)), fx_2, mc, acc);
      }
    } else if ((pairp(qv) && al_eq(head(qv), sym("__xa_map_lit")))) {
      return xaBeWasmQWork(cons([sym("visit"), al_wrap((d + 1n)), tail(qv)], cons([sym("map"), d, null], rest)), fx_2, mc, acc);
    } else if (pairp(qv)) {
      const sp = xaQpairSplit(qv, null);
      return xaBeWasmQWork(cons([sym("visit"), d, tail(sp)], xaBeWasmQPairs(reverse(head(sp)), d, rest)), fx_2, mc, acc);
    } else {
      const r = xaBeWasmQAtom(qv, mc);
      return xaBeWasmQWork(rest, fx_2, tail(r), xaBeWasmSlotPut(d, head(r), fx_2, acc));
    }
  }
}

/** Build a quoted value into one slot, using higher slots as rooted scratch. */
export function xaBeWasmQbuild(qv: unknown, d: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  return xaBeWasmQWork([[sym("visit"), d, qv]], fx_2, mc, acc);
}

/** Emit symbol interning for every module symbol (xsym_N = rt_intern_buf(xsymn_N, len)). */
export function xaBeWasmInitSyms(symord: unknown, mc: unknown, acc: unknown): unknown {
  if ((symord === null)) {
    return acc;
  } else {
    const ent = head(symord);
    const cm = mc.get("cmod");
    const slbl = xaObjSym("xsym_", head(ent), cm);
    const nlbl = xaObjSym("xsymn_", head(ent), cm);
    return xaBeWasmInitSyms(tail(symord), mc, (() => {
      const __th_1 = acc;
      const __th_2 = xaBeWasmAddr32(slbl, 0n, __th_1);
      const __th_3 = xaBeWasmAddr64(nlbl, 0n, __th_2);
      const __th_4 = xaObjWasmI64Const(al_len(tail(ent)), __th_3);
      const __th_5 = xaObjWasmCall(xaBeWasmFidx("rt_intern_buf", mc), __th_4);
      return xaObjWasmMem(55n, 3n, 0n, __th_5);
    })());
  }
}

/** Emit BigInt literal parsing (xbig_N = rt_cstr_to_num(xbign_N, len)). */
export function xaBeWasmInitBigs(bigord: unknown, mc: unknown, acc: unknown): unknown {
  if ((bigord === null)) {
    return acc;
  } else {
    const ent = head(bigord);
    const cm = mc.get("cmod");
    const blbl = xaObjSym("xbig_", head(ent), cm);
    const nlbl = xaObjSym("xbign_", head(ent), cm);
    return xaBeWasmInitBigs(tail(bigord), mc, (() => {
      const __th_1 = acc;
      const __th_2 = xaBeWasmAddr32(blbl, 0n, __th_1);
      const __th_3 = xaBeWasmAddr64(nlbl, 0n, __th_2);
      const __th_4 = xaObjWasmI64Const(al_len(tail(ent)), __th_3);
      const __th_5 = xaObjWasmCall(xaBeWasmFidx("rt_cstr_to_num", mc), __th_4);
      return xaObjWasmMem(55n, 3n, 0n, __th_5);
    })());
  }
}

/** Emit construction of every quoted aggregate into its xq_N slot. */
export function xaBeWasmInitQuotes(quos: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((quos === null)) {
    return cons(acc, mc);
  } else {
    const ent = head(quos);
    const r = xaBeWasmQbuild(tail(ent), 0n, fx_2, mc, acc);
    const lbl = xaObjSym("xq_", head(ent), tail(r).get("cmod"));
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaBeWasmAddr32(lbl, 0n, __th_1);
      const __th_3 = xaBeWasmSlotGet(0n, fx_2, __th_2);
      return xaObjWasmMem(55n, 3n, 0n, __th_3);
    })();
    return xaBeWasmInitQuotes(tail(quos), fx_2, tail(r), a1);
  }
}

/** Generate xa_init_program: symbols, BigInts, quotes, then top-level forms. Returns (record . mc). */
export function xaBeWasmGenInitProgram(topFn: unknown, mc0: unknown): unknown {
  const mc = xaBeWasmQInternAll(xaCmodXcmquos(mc0.get("cmod")), mc0);
  const cm = mc.get("cmod");
  const fx_2 = xaBeWasmGenFx(0n, 256n);
  const a0 = xaBeWasmPro(fx_2, mc, null);
  const a1 = xaBeWasmInitSyms(reverse(xaCmodXcmsymord(cm)), mc, a0);
  const a2 = xaBeWasmInitBigs(reverse(xaCmodXcmbigord(cm)), mc, a1);
  const r3 = xaBeWasmInitQuotes(reverse(xaCmodXcmquos(cm)), fx_2, mc, a2);
  const mc3 = tail(r3);
  const hasTop = (
    al_bool((!(xaCmodXcmtops(mc3.get("cmod")) === null))) &&
    al_bool((!(xaBeWasmFnInfo(topFn, mc3) === null)))
  );
  const a4 = (
    al_truthy(hasTop)
      ? (() => {
        const a = xaObjWasmCall(xaBeWasmFidx(topFn, mc3), head(r3));
        if ((xaBeWasmInfoRvt(xaBeWasmFnInfo(topFn, mc3)) === null)) {
          return a;
        } else {
          return xaObjWasmDrop(a);
        }
      })()
      : head(r3)
  );
  const a5 = xaBeWasmEpi(fx_2, a4);
  return cons(["xa_init_program", null, null, xaBeWasmGenLocals(), a5], mc3);
}

/**
 * Generate the one-time runtime initializer (TC, shadow stack, heap via rt_init_main_tc with the --gc-size nursery
 * recorded in mc, program init).
 */
export function xaBeWasmGenRtInit(mc: unknown): unknown {
  const tc = xaBeWasmTcBase();
  const a = (() => {
    const __th_1 = null;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGInited(), __th_1);
    const __th_3 = xaObjWasmI32Const(2n, __th_2);
    const __th_4 = xaObjWasmOp(70n, __th_3);
    const __th_5 = xaObjWasmIf(64n, __th_4);
    const __th_6 = xaObjWasmReturn(__th_5);
    const __th_7 = xaObjWasmEnd(__th_6);
    const __th_8 = xaObjWasmGlobalGet(xaBeWasmGInited(), __th_7);
    const __th_9 = xaObjWasmIf(64n, __th_8);
    const __th_10 = xaObjWasmThrow(xaBeWasmExitTag(), __th_9);
    const __th_11 = xaObjWasmEnd(__th_10);
    const __th_12 = xaObjWasmI32Const(1n, __th_11);
    const __th_13 = xaObjWasmGlobalSet(xaBeWasmGInited(), __th_12);
    const __th_14 = xaObjWasmTry(64n, __th_13);
    const __th_15 = xaObjWasmI32Const(tc, __th_14);
    const __th_16 = xaObjWasmI64Const(tc, __th_15);
    const __th_17 = xaObjWasmMem(55n, 3n, 0n, __th_16);
    const __th_18 = xaObjWasmI32Const((tc + 504n), __th_17);
    const __th_19 = xaObjWasmI64Const(266240n, __th_18);
    const __th_20 = xaObjWasmMem(55n, 3n, 0n, __th_19);
    const __th_21 = xaBeWasmAddr32("rt_wasm_mm_brk", 0n, __th_20);
    const __th_22 = xaBeWasmAddr64("rt_wasm_mmap_base", 0n, __th_21);
    const __th_23 = xaObjWasmMem(55n, 3n, 0n, __th_22);
    const __th_24 = xaBeWasmAddr32("rt_wasm_ffi_extent", 0n, __th_23);
    const __th_25 = xaBeWasmAddr64("rt_wasm_ffi_base", 0n, __th_24);
    const __th_26 = xaObjWasmMem(55n, 3n, 0n, __th_25);
    const __th_27 = xaBeWasmAddr32("rt_wasm_ffi_base", 0n, __th_26);
    const __th_28 = xaBeWasmAddr64("rt_wasm_ffi_limit", 0n, __th_27);
    const __th_29 = xaObjWasmMem(55n, 3n, 8n, __th_28);
    const __th_30 = xaBeWasmAddr32("rt_wasm_ffi_free_head", 0n, __th_29);
    const __th_31 = xaBeWasmAddr64("rt_wasm_ffi_base", 16n, __th_30);
    const __th_32 = xaObjWasmMem(55n, 3n, 0n, __th_31);
    const __th_33 = xaBeWasmAddr32("rt_wasm_ffi_base", 16n, __th_32);
    const __th_34 = xaObjWasmI64Const((xaBeWasmFfiSize() - 16n), __th_33);
    const __th_35 = xaObjWasmMem(55n, 3n, 8n, __th_34);
    const __th_36 = xaObjWasmI64Const(xaBeWasmShadowHi(), __th_35);
    const __th_37 = xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_36);
    const __th_38 = xaObjWasmI64Const(0n, __th_37);
    const __th_39 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_38);
    const __th_40 = xaObjWasmI64Const(0n, __th_39);
    const __th_41 = xaObjWasmI64Const(0n, __th_40);
    const __th_42 = xaObjWasmI64Const(xaBeWasmMg(mc, "nursery"), __th_41);
    const __th_43 = xaObjWasmCall(xaBeWasmFidx("rt_init_main_tc", mc), __th_42);
    const __th_44 = xaObjWasmCall(xaBeWasmFidx("xa_init_program", mc), __th_43);
    const __th_45 = xaObjWasmI32Const(2n, __th_44);
    const __th_46 = xaObjWasmGlobalSet(xaBeWasmGInited(), __th_45);
    const __th_47 = xaObjWasmCatchAll(__th_46);
    const __th_48 = xaObjWasmI32Const(-1n, __th_47);
    const __th_49 = xaObjWasmGlobalSet(xaBeWasmGInited(), __th_48);
    const __th_50 = xaObjWasmRethrow(0n, __th_49);
    return xaObjWasmEnd(__th_50);
  })();
  return ["__wasm_rt_init", null, null, null, a];
}

/**
 * Enter wasm from the host: when the in-wasm flag is still set, an uncatchable trap killed the previous activation, so
 * rt_wasm_reset_state recovers its shadow stack, arenas and FFI buffers first; then mark wasm code as running.
 */
export function xaBeWasmEnter(mc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmGlobalGet(xaBeWasmGAct(), __th_1);
  const __th_3 = xaObjWasmIf(64n, __th_2);
  const __th_4 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_reset_state", mc), __th_3);
  const __th_5 = xaObjWasmEnd(__th_4);
  const __th_6 = xaObjWasmI32Const(1n, __th_5);
  return xaObjWasmGlobalSet(xaBeWasmGAct(), __th_6);
}

/** Leave wasm for the host: clear the in-wasm flag. */
export function xaBeWasmLeave(acc: unknown): unknown {
  return xaObjWasmGlobalSet(xaBeWasmGAct(), xaObjWasmI32Const(0n, acc));
}

/**
 * Save the activation state into six i64 locals from sv: $ssp, $fp, the with-arena depth, the FFI cleanup list head,
 * the c-str scratch top and the host import record ($imp_rec).
 */
export function xaBeWasmSaveState(sv: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmGlobalGet(xaBeWasmGSsp(), __th_1);
  const __th_3 = xaObjWasmLocalSet(sv, __th_2);
  const __th_4 = xaObjWasmGlobalGet(xaBeWasmGFp(), __th_3);
  const __th_5 = xaObjWasmLocalSet(al_wrap((sv + 1n)), __th_4);
  const __th_6 = xaObjWasmI32Const(xaBeWasmTcArenaDepth(), __th_5);
  const __th_7 = xaObjWasmMem(41n, 3n, 0n, __th_6);
  const __th_8 = xaObjWasmLocalSet(al_wrap((sv + 2n)), __th_7);
  const __th_9 = xaObjWasmI32Const(xaBeWasmTcFfiTop(), __th_8);
  const __th_10 = xaObjWasmMem(41n, 3n, 0n, __th_9);
  const __th_11 = xaObjWasmLocalSet(al_wrap((sv + 3n)), __th_10);
  const __th_12 = xaObjWasmI32Const(xaBeWasmTcCstrTop(), __th_11);
  const __th_13 = xaObjWasmMem(41n, 3n, 0n, __th_12);
  const __th_14 = xaObjWasmLocalSet(al_wrap((sv + 4n)), __th_13);
  const __th_15 = xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_14);
  return xaObjWasmLocalSet(al_wrap((sv + 5n)), __th_15);
}

/** Restore the state xa-be-wasm-save-state stored at sv (stack-neutral, so a pending result stays on the stack). */
export function xaBeWasmRestoreState(sv: unknown, mc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet(sv, __th_1);
  const __th_3 = xaObjWasmLocalGet(al_wrap((sv + 1n)), __th_2);
  const __th_4 = xaObjWasmLocalGet(al_wrap((sv + 2n)), __th_3);
  const __th_5 = xaObjWasmLocalGet(al_wrap((sv + 3n)), __th_4);
  const __th_6 = xaObjWasmLocalGet(al_wrap((sv + 4n)), __th_5);
  const __th_7 = xaObjWasmLocalGet(al_wrap((sv + 5n)), __th_6);
  return xaObjWasmCall(xaBeWasmFidx("rt_wasm_restore_state", mc), __th_7);
}

/** Wasm valtypes of the six saved-state locals of an export-c wrapper or the entry point. */
export function xaBeWasmStateLocals(): unknown {
  return [126n, 126n, 126n, 126n, 126n, 126n];
}

/**
 * Generate the standalone entry: init + entry function, exit code from a fixnum result, exit-tag catch. Like an
 * export-c wrapper it follows the activation protocol, so exports called later start from clean state even after
 * the program exited through the exit tag, a host exception (catch_all) or an uncatchable trap.
 */
export function xaBeWasmGenMain(entry: unknown, mc: unknown): unknown {
  const scr = xaBeWasmScratch();
  const wasi = mc.get("wasi");
  const sv = (al_truthy(wasi) ? 2n : 1n);
  const einfo = ((entry === null) ? null : xaBeWasmFnInfo(entry, mc));
  const _ = (
    (pairp(einfo) && pairp(nth(1n, einfo)))
      ? (() => { throw new Error(("unsupported on wasm32: entry function requires arguments: " + entry)); })()
      : true
  );
  const callEntry = ((einfo === null) ? xaObjWasmI64Const(7n, null) : ((xaBeWasmInfoRvt(einfo) === null) ? xaObjWasmI64Const(7n, xaObjWasmCall(nth(0n, einfo), null)) : xaBeWasmConv(xaBeWasmInfoRvt(einfo), 126n, xaObjWasmCall(nth(0n, einfo), null))));
  const a0 = (() => {
    const __th_1 = null;
    const __th_2 = xaBeWasmEnter(mc, __th_1);
    const __th_3 = xaBeWasmSaveState(sv, __th_2);
    const __th_4 = xaObjWasmTry(127n, __th_3);
    const __th_5 = xaObjWasmCall(xaBeWasmFidx("__wasm_rt_init", mc), __th_4);
    const __th_6 = xaBeWasmAccAppend(callEntry, __th_5);
    const __th_7 = xaObjWasmLocalTee(0n, __th_6);
    const __th_8 = xaObjWasmI64Const(7n, __th_7);
    const __th_9 = xaObjWasmOp(131n, __th_8);
    const __th_10 = xaObjWasmOp(80n, __th_9);
    const __th_11 = xaObjWasmIf(127n, __th_10);
    const __th_12 = xaObjWasmLocalGet(0n, __th_11);
    const __th_13 = xaObjWasmI64Const(3n, __th_12);
    const __th_14 = xaObjWasmOp(135n, __th_13);
    const __th_15 = xaObjWasmOp(167n, __th_14);
    const __th_16 = xaObjWasmElse(__th_15);
    const __th_17 = xaObjWasmI32Const(0n, __th_16);
    const __th_18 = xaObjWasmEnd(__th_17);
    const __th_19 = xaObjWasmCatch(xaBeWasmExitTag(), __th_18);
    const __th_20 = xaObjWasmI32Const((scr + 8n), __th_19);
    const __th_21 = xaObjWasmMem(40n, 2n, 0n, __th_20);
    const __th_22 = xaObjWasmCatchAll(__th_21);
    const __th_23 = xaBeWasmRestoreState(sv, mc, __th_22);
    const __th_24 = xaBeWasmLeave(__th_23);
    const __th_25 = xaObjWasmRethrow(0n, __th_24);
    const __th_26 = xaObjWasmEnd(__th_25);
    const __th_27 = xaBeWasmRestoreState(sv, mc, __th_26);
    return xaBeWasmLeave(__th_27);
  })();
  if (al_truthy(wasi)) {
    return [
      "_start",
      null,
      null,
      xaAppendFast([126n, 127n], xaBeWasmStateLocals()),
      (() => {
        const __th_1 = a0;
        const __th_2 = xaObjWasmLocalTee(1n, __th_1);
        const __th_3 = xaObjWasmIf(64n, __th_2);
        const __th_4 = xaObjWasmLocalGet(1n, __th_3);
        const __th_5 = xaObjWasmCall(xaBeWasmFidx("wasi_proc_exit", mc), __th_4);
        return xaObjWasmEnd(__th_5);
      })()
    ];
  } else {
    return ["main", null, [127n], cons(126n, xaBeWasmStateLocals()), a0];
  }
}

/**
 * Runtime routine converting an FFI parameter of type ty (wasm valtype already on stack) into a val; a bool keeps only
 * its C ABI low byte (as the native movzbq / ldrb loads do), so dirty upper bits never read as true.
 */
export function xaBeWasmFfiIn(ty: unknown, mc: unknown, acc: unknown): unknown {
  const s = al_str(ty);
  if ((al_equal(s, "i64") || al_equal(s, "int"))) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_i64_to_val", mc), acc);
  } else if (al_equal(s, "u64")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_u64_to_val", mc), acc);
  } else if (al_equal(s, "i32")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_i64_to_val", mc), cons(172n, acc));
  } else if ((al_equal(s, "u32") || al_equal(s, "c-ptr"))) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_u64_to_val", mc), cons(173n, acc));
  } else if (al_equal(s, "bool")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmI32Const(255n, __th_1);
    const __th_3 = cons(113n, __th_2);
    const __th_4 = cons(173n, __th_3);
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_bool_to_val", mc), __th_4);
  } else if (al_equal(s, "f64")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_box_f64", mc), acc);
  } else if (al_equal(s, "f32")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_box_f64", mc), cons(187n, acc));
  } else if (al_equal(s, "c-str")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_cstr_to_val", mc), cons(173n, acc));
  } else {
    throw new Error(("unsupported on wasm32: export-c parameter type " + s));
  }
}

/** Convert the val on the stack to an FFI result of type ty (wasm valtype), or drop for void. */
export function xaBeWasmFfiOut(ty: unknown, mc: unknown, acc: unknown): unknown {
  const s = al_str(ty);
  if ((al_equal(s, "i64") || al_equal(s, "int"))) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_i64", mc), acc);
  } else if (al_equal(s, "u64")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_u64", mc), acc);
  } else if (al_equal(s, "i32")) {
    return cons(167n, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_i32", mc), acc));
  } else if (al_equal(s, "u32")) {
    return cons(167n, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_u32", mc), acc));
  } else if (al_equal(s, "c-ptr")) {
    return cons(167n, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_u32", mc), acc));
  } else if (al_equal(s, "bool")) {
    return cons(167n, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_bool", mc), acc));
  } else if (al_equal(s, "f64")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_f64", mc), acc);
  } else if (al_equal(s, "f32")) {
    return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_f32", mc), acc);
  } else if (al_equal(s, "void")) {
    return xaObjWasmDrop(acc);
  } else if (al_equal(s, "c-str")) {
    throw new Error("unsupported on wasm32: export-c returning c-str (moving-heap pointers never cross wasm exports)");
  } else {
    throw new Error(("unsupported on wasm32: export-c result type " + s));
  }
}

/** Zero/sentinel value of an FFI result valtype for error returns. */
export function xaBeWasmFfiZero(ty: unknown, acc: unknown): unknown {
  const vt = xaBeWasmFfiVt(ty);
  const s = al_str(ty);
  if (al_equal(s, "void")) {
    return acc;
  } else if ((vt === 126n)) {
    return xaObjWasmI64Const(0n, acc);
  } else if ((vt === 124n)) {
    return xaObjWasmF64ConstBits(0n, acc);
  } else if ((vt === 125n)) {
    return xaObjWasmF32ConstBits(0n, acc);
  } else {
    return xaObjWasmI32Const(0n, acc);
  }
}

/** Convert each export parameter into a val stored in frame slot i. */
export function xaBeWasmExpParams(ps: unknown, i: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    return xaBeWasmExpParams(tail(ps), al_wrap((i + 1n)), fx_2, mc, xaBeWasmSlotPut(i, xaBeWasmFfiIn(tail(head(ps)), mc, xaObjWasmLocalGet(i, null)), fx_2, acc));
  }
}

/** Push frame slots 0..n-1. */
export function xaBeWasmPushSlots(i: unknown, n: unknown, fx_2: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeWasmPushSlots(al_wrap((i + 1n)), n, fx_2, xaBeWasmSlotGet(i, fx_2, acc));
  }
}

/**
 * Generate one export-c wrapper: recover from a trapped previous activation, init, marshal params into GC slots, call,
 * marshal the result. Every exit (return, the exit tag of an Alien error, or a host exception through catch_all)
 * restores the entry shadow stack, arena depth, FFI cleanup list and c-str scratch top, so a failed call leaks nothing.
 */
export function xaBeWasmGenExport(d: unknown, mc: unknown): unknown {
  const csym = xaFfiExpCSym(d);
  const afn = xaFfiExpAlienFn(d);
  const ps = xaFfiExpParams(d);
  const ret = xaFfiExpRet(d);
  const np = xaListLen(ps);
  const pvts = xaBeWasmFfiPvts(ps, null);
  const rvt = (al_equal(al_str(ret), "void") ? null : xaBeWasmFfiVt(ret));
  const info = xaBeWasmFnInfo(afn, mc);
  const _ = (
    (info === null)
      ? (() => { throw new Error(("xa-be-wasm: export-c target not found: " + al_str(afn))); })()
      : true
  );
  const fx_2 = xaBeWasmGenFx(np, ((np > 0n) ? np : 1n));
  const sv = al_wrap((np + 13n));
  const bt = ((rvt === null) ? 64n : rvt);
  const call = (() => {
    const a = xaObjWasmCall(nth(0n, info), xaBeWasmPushSlots(0n, np, fx_2, null));
    if ((xaBeWasmInfoRvt(info) === null)) {
      return xaObjWasmI64Const(7n, a);
    } else {
      return xaBeWasmConv(xaBeWasmInfoRvt(info), 126n, a);
    }
  })();
  const a0 = (() => {
    const __th_1 = null;
    const __th_2 = xaBeWasmEnter(mc, __th_1);
    const __th_3 = xaBeWasmSaveState(sv, __th_2);
    const __th_4 = xaObjWasmTry(bt, __th_3);
    const __th_5 = xaObjWasmCall(xaBeWasmFidx("__wasm_rt_init", mc), __th_4);
    const __th_6 = xaObjWasmI32Const((xaBeWasmScratch() + 24n), __th_5);
    const __th_7 = xaObjWasmI32Const(0n, __th_6);
    const __th_8 = xaObjWasmMem(54n, 2n, 0n, __th_7);
    const __th_9 = xaObjWasmI32Const(xaBeWasmLasterr(), __th_8);
    const __th_10 = xaObjWasmI32Const(0n, __th_9);
    const __th_11 = xaObjWasmMem(58n, 0n, 0n, __th_10);
    const __th_12 = xaBeWasmPro(fx_2, mc, __th_11);
    const __th_13 = xaBeWasmExpParams(ps, 0n, fx_2, mc, __th_12);
    const __th_14 = xaBeWasmAccAppend(call, __th_13);
    const __th_15 = xaBeWasmFfiOut(ret, mc, __th_14);
    const __th_16 = xaObjWasmCatch(xaBeWasmExitTag(), __th_15);
    const __th_17 = xaBeWasmFfiZero(ret, __th_16);
    const __th_18 = xaObjWasmCatchAll(__th_17);
    const __th_19 = xaBeWasmRestoreState(sv, mc, __th_18);
    const __th_20 = xaBeWasmLeave(__th_19);
    const __th_21 = xaObjWasmRethrow(0n, __th_20);
    const __th_22 = xaObjWasmEnd(__th_21);
    const __th_23 = xaBeWasmRestoreState(sv, mc, __th_22);
    return xaBeWasmLeave(__th_23);
  })();
  return [
    csym,
    pvts,
    ((rvt === null) ? null : [rvt]),
    xaAppendFast(xaBeWasmGenLocals(), xaBeWasmStateLocals()),
    a0
  ];
}

/** Wasm valtypes of FFI parameters. */
export function xaBeWasmFfiPvts(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmFfiPvts(tail(ps), cons(xaBeWasmFfiVt(tail(head(ps))), acc));
  }
}

/**
 * Wrap a host helper body under the activation protocol of export-c wrappers: recover a trapped previous activation,
 * save the state into the six locals from sv, run the reversed fragment body (leaving a bt-typed value) inside try,
 * yield the reversed fragment dflt on the exit tag, and restore the state on every exit.
 */
export function xaBeWasmHelperGuard(sv: unknown, bt: unknown, body: unknown, dflt: unknown, mc: unknown): unknown {
  const __th_1 = null;
  const __th_2 = xaBeWasmEnter(mc, __th_1);
  const __th_3 = xaBeWasmSaveState(sv, __th_2);
  const __th_4 = xaObjWasmTry(bt, __th_3);
  const __th_5 = xaBeWasmAccAppend(body, __th_4);
  const __th_6 = xaObjWasmCatch(xaBeWasmExitTag(), __th_5);
  const __th_7 = xaBeWasmAccAppend(dflt, __th_6);
  const __th_8 = xaObjWasmCatchAll(__th_7);
  const __th_9 = xaBeWasmRestoreState(sv, mc, __th_8);
  const __th_10 = xaBeWasmLeave(__th_9);
  const __th_11 = xaObjWasmRethrow(0n, __th_10);
  const __th_12 = xaObjWasmEnd(__th_11);
  const __th_13 = xaBeWasmRestoreState(sv, mc, __th_12);
  return xaBeWasmLeave(__th_13);
}

/**
 * Generate the host helper exports (allocator, prefixed lifecycle, last error, output capture, exit code, and the
 * alien_wasm_reset recovery call). The helpers that run wasm code follow the export-c activation protocol.
 */
export function xaBeWasmGenHelpers(mc: unknown, libPfx: unknown): unknown {
  const scr = xaBeWasmScratch();
  const init = xaBeWasmFidx("__wasm_rt_init", mc);
  const pfx = (stringp(libPfx) ? libPfx : "");
  return [
    [
      "alien_wasm_alloc",
      [127n],
      [127n],
      xaBeWasmStateLocals(),
      xaBeWasmHelperGuard(1n, 127n, (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmCall(init, __th_1);
        const __th_3 = xaObjWasmLocalGet(0n, __th_2);
        const __th_4 = xaObjWasmOp(173n, __th_3);
        const __th_5 = xaObjWasmCall(xaBeWasmFidx("rt_wasm_ffi_alloc", mc), __th_4);
        return xaObjWasmOp(167n, __th_5);
      })(), xaObjWasmI32Const(0n, null), mc)
    ],
    [
      "alien_wasm_free",
      [127n, 127n],
      null,
      xaBeWasmStateLocals(),
      xaBeWasmHelperGuard(2n, 64n, (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmCall(init, __th_1);
        const __th_3 = xaObjWasmLocalGet(0n, __th_2);
        const __th_4 = xaObjWasmOp(173n, __th_3);
        const __th_5 = xaObjWasmLocalGet(1n, __th_4);
        const __th_6 = xaObjWasmOp(173n, __th_5);
        return xaObjWasmCall(xaBeWasmFidx("rt_wasm_ffi_free", mc), __th_6);
      })(), null, mc)
    ],
    [
      "alien_wasm_reset",
      null,
      null,
      null,
      (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmI64Const(0n, __th_1);
        const __th_3 = xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_2);
        return xaObjWasmCall(xaBeWasmFidx("rt_wasm_reset_state", mc), __th_3);
      })()
    ],
    [(pfx + "alien_abi_version"), null, [127n], null, xaObjWasmI32Const(1n, null)],
    [
      (pfx + "alien_last_error"),
      null,
      [127n],
      null,
      (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmI32Const(xaBeWasmLasterr(), __th_1);
        const __th_3 = xaObjWasmMem(45n, 0n, 0n, __th_2);
        const __th_4 = xaObjWasmIf(127n, __th_3);
        const __th_5 = xaObjWasmI32Const(xaBeWasmLasterr(), __th_4);
        const __th_6 = xaObjWasmElse(__th_5);
        const __th_7 = xaObjWasmI32Const(0n, __th_6);
        return xaObjWasmEnd(__th_7);
      })()
    ],
    [
      "alien_wasm_gc_stress",
      [127n],
      null,
      null,
      xaObjWasmGlobalSet(xaBeWasmGGcStress(), xaObjWasmLocalGet(0n, null))
    ],
    [
      "alien_wasm_gc_stress_count",
      null,
      [126n],
      null,
      xaObjWasmGlobalGet(xaBeWasmGGcStressCount(), null)
    ],
    ["alien_out_ptr", null, [127n], null, xaObjWasmI32Const(xaBeWasmOutbuf(), null)],
    ["alien_out_len", null, [127n], null, xaObjWasmMem(40n, 2n, 0n, xaObjWasmI32Const(scr, null))],
    [
      "alien_out_reset",
      null,
      null,
      null,
      (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmI32Const(scr, __th_1);
        const __th_3 = xaObjWasmI32Const(0n, __th_2);
        return xaObjWasmMem(54n, 2n, 0n, __th_3);
      })()
    ],
    [
      "alien_exit_code",
      null,
      [127n],
      null,
      xaObjWasmMem(40n, 2n, 0n, xaObjWasmI32Const((scr + 8n), null))
    ],
    [
      (pfx + "alien_lib_init"),
      null,
      [127n],
      xaBeWasmStateLocals(),
      xaBeWasmHelperGuard(0n, 127n, (() => {
        const __th_1 = null;
        const __th_2 = xaObjWasmCall(init, __th_1);
        return xaObjWasmI32Const(0n, __th_2);
      })(), xaObjWasmI32Const(-1n, null), mc)
    ],
    [(pfx + "alien_lib_thread_detach"), null, [127n], null, xaObjWasmI32Const(0n, null)],
    [(pfx + "alien_lib_shutdown"), null, [127n], null, xaObjWasmI32Const(0n, null)]
  ];
}

/** Pass 1: assign addresses to every data label (quad 8, ascii len, zero-bytes n, align8/16). */
export function xaBeWasmDataPass1(ins: unknown, pos: unknown, amap: unknown): unknown {
  if ((ins === null)) {
    return cons(pos, amap);
  } else {
    const x = head(ins);
    const op = head(x);
    if ((op === 0n)) {
      return xaBeWasmDataPass1(tail(ins), pos, mapPut(amap, nth(1n, x), pos));
    } else if (((op === 46n) || (op === 47n))) {
      return xaBeWasmDataPass1(tail(ins), al_wrap((pos + 8n)), amap);
    } else if ((op === 48n)) {
      return xaBeWasmDataPass1(tail(ins), al_wrap((pos + al_len(nth(1n, x)))), amap);
    } else if ((op === 49n)) {
      return xaBeWasmDataPass1(tail(ins), al_wrap((pos + nth(1n, x))), amap);
    } else if ((op === 50n)) {
      return xaBeWasmDataPass1(tail(ins), xaBeWasmAlign(pos, 8n), amap);
    } else if ((op === 51n)) {
      return xaBeWasmDataPass1(tail(ins), xaBeWasmAlign(pos, 16n), amap);
    } else {
      throw new Error(("xa-be-wasm: unsupported data IR op " + al_str(op)));
    }
  }
}

/** Pass 2: emit data bytes (reversed) resolving quad-labels to addresses or closure-thunk table slots. */
export function xaBeWasmDataPass2(ins: unknown, pos: unknown, amap: unknown, mc: unknown, acc: unknown): unknown {
  if ((ins === null)) {
    return cons(acc, mc);
  } else {
    const x = head(ins);
    const op = head(x);
    if ((op === 0n)) {
      return xaBeWasmDataPass2(tail(ins), pos, amap, mc, acc);
    } else if ((op === 46n)) {
      return xaBeWasmDataPass2(tail(ins), al_wrap((pos + 8n)), amap, mc, xaObjWasmLe(al_mod(nth(1n, x), 18446744073709551616n), 8n, acc));
    } else if ((op === 47n)) {
      const lbl = nth(1n, x);
      const fnm = xaBeWasmCodeLblName(lbl, mc);
      if ((!(fnm === null))) {
        const sr = xaBeWasmThunkSlot(fnm, mc);
        return xaBeWasmDataPass2(tail(ins), al_wrap((pos + 8n)), amap, tail(sr), xaObjWasmLe(head(sr), 8n, acc));
      } else {
        const a = amap.get(lbl);
        if ((a === null)) {
          throw new Error(("xa-be-wasm: unresolved data label " + al_str(lbl)));
        } else {
          return xaBeWasmDataPass2(tail(ins), al_wrap((pos + 8n)), amap, mc, xaObjWasmLe(a, 8n, acc));
        }
      }
    } else if ((op === 48n)) {
      return xaBeWasmDataPass2(tail(ins), al_wrap((pos + al_len(nth(1n, x)))), amap, mc, xaObjWasmStrBytes(nth(1n, x), 0n, al_len(nth(1n, x)), acc));
    } else if ((op === 49n)) {
      return xaBeWasmDataPass2(tail(ins), al_wrap((pos + nth(1n, x))), amap, mc, xaBeWasmRepeat(0n, nth(1n, x), acc));
    } else if ((op === 50n)) {
      const np = xaBeWasmAlign(pos, 8n);
      return xaBeWasmDataPass2(tail(ins), np, amap, mc, xaBeWasmRepeat(0n, al_wrap((np - pos)), acc));
    } else if ((op === 51n)) {
      const np = xaBeWasmAlign(pos, 16n);
      return xaBeWasmDataPass2(tail(ins), np, amap, mc, xaBeWasmRepeat(0n, al_wrap((np - pos)), acc));
    } else {
      throw new Error(("xa-be-wasm: unsupported data IR op " + al_str(op)));
    }
  }
}

/** Split a forward byte list into (offset bytes) segments, skipping zero runs of 64+ bytes. */
export function xaBeWasmSegments(bs: unknown, pos: unknown, cur: unknown, curStart: unknown, zrun: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return reverse(((cur === null) ? acc : cons([curStart, reverse(xaBeWasmDropN(cur, zrun))], acc)));
  } else if ((head(bs) === 0n)) {
    if ((cur === null)) {
      return xaBeWasmSegments(tail(bs), al_wrap((pos + 1n)), null, curStart, 0n, acc);
    } else if ((al_wrap((zrun + 1n)) >= 64n)) {
      return xaBeWasmSegments(tail(bs), al_wrap((pos + 1n)), null, 0n, 0n, cons([curStart, reverse(xaBeWasmDropN(cur, zrun))], acc));
    } else {
      return xaBeWasmSegments(tail(bs), al_wrap((pos + 1n)), cons(0n, cur), curStart, al_wrap((zrun + 1n)), acc);
    }
  } else {
    if ((cur === null)) {
      return xaBeWasmSegments(tail(bs), al_wrap((pos + 1n)), [head(bs)], pos, 0n, acc);
    } else {
      return xaBeWasmSegments(tail(bs), al_wrap((pos + 1n)), cons(head(bs), cur), curStart, 0n, acc);
    }
  }
}

/** Drop the first n elements of a list. */
export function xaBeWasmDropN(xs: unknown, n: unknown): unknown {
  if (((n <= 0n) || (xs === null))) {
    return xs;
  } else {
    return xaBeWasmDropN(tail(xs), al_wrap((n - 1n)));
  }
}

/**
 * Wasm-specific static cells appended to the data image (allocator heads, tail-call handoff buffer, and the messages of
 * the frameless fatal-error stubs).
 */
export function xaBeWasmOwnData(): unknown {
  return [
    [50n],
    [0n, "rt_wasm_mm_free"],
    [46n, 0n],
    [0n, "rt_wasm_mm_brk"],
    [46n, 0n],
    [0n, "rt_wasm_ffi_extent"],
    [46n, 0n],
    [0n, "rt_wasm_ffi_free_head"],
    [46n, 0n],
    [0n, "rt_wasm_tail_argv"],
    [49n, 8192n],
    [0n, "rt_wasm_msg_oob"],
    [48n, xaBeWasmMsgOob()],
    [0n, "rt_wasm_msg_stk"],
    [48n, xaBeWasmMsgStk()],
    [50n],
    [0n, "rt_wasm_image_end"]
  ];
}

/** Collect the label set defined by a normalized data IR list. */
export function xaBeWasmDataLbls(ins: unknown, m: unknown): unknown {
  if ((ins === null)) {
    return m;
  } else {
    return xaBeWasmDataLbls(tail(ins), ((head(head(ins)) === 0n) ? mapPut(m, nth(1n, head(ins)), true) : m));
  }
}

/** Register a list of AIR functions as callables with consecutive indices, returning (mc . next-idx). */
export function xaBeWasmRegAir(fns: unknown, idx: unknown, mc: unknown): unknown {
  if ((fns === null)) {
    return cons(mc, idx);
  } else {
    const f = head(fns);
    const rec = [
      idx,
      xaBeWasmPtypes(xaAirFnParams(f), null),
      xaAirFnRets(f),
      al_bool((!(xaAirVHasAttrP(xaAirFnAttrs(f), "var-results") === null)))
    ];
    return xaBeWasmRegAir(tail(fns), al_wrap((idx + 1n)), mapPut(mc, "fns", mapPut(mc.get("fns"), xaAirFnName(f), rec)));
  }
}

/** AIR parameter type names of a parameter list. */
export function xaBeWasmPtypes(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmPtypes(tail(ps), cons(xaBeWasmTyname(xaAirVParamType(head(ps))), acc));
  }
}

/** Register named callables with explicit records (name air-params air-rets) at consecutive indices. */
export function xaBeWasmRegNamed(specs: unknown, idx: unknown, mc: unknown): unknown {
  if ((specs === null)) {
    return cons(mc, idx);
  } else {
    const s = head(specs);
    return xaBeWasmRegNamed(tail(specs), al_wrap((idx + 1n)), mapPut(mc, "fns", mapPut(mc.get("fns"), nth(0n, s), [idx, nth(1n, s), nth(2n, s), null])));
  }
}

/** Drop runtime functions that a wasm override replaces. */
export function xaBeWasmDropOverridden(fns: unknown, names: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else if ((!(names.get(xaAirFnName(head(fns))) === null))) {
    return xaBeWasmDropOverridden(tail(fns), names, acc);
  } else {
    return xaBeWasmDropOverridden(tail(fns), names, cons(head(fns), acc));
  }
}

/** Label -> AIR name map from a fn-lbl-map (flbl and clbl both resolve to the function). */
export function xaBeWasmLblMap(flm: unknown, ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const h = flm.get(head(ks));
    return xaBeWasmLblMap(flm, tail(ks), ((h === null) ? m : mapPut(m, nth(0n, h), head(ks))));
  }
}

/** Add identity label entries for a runtime label map (routine name -> label). */
export function xaBeWasmRtLblMap(rlm: unknown, ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const l = rlm.get(head(ks));
    return xaBeWasmRtLblMap(rlm, tail(ks), (stringp(l) ? mapPut(m, l, head(ks)) : m));
  }
}

/** Extern-c imports: (list import-entries imports-map) with entries (module field pvts rvts). */
export function xaBeWasmExtImports(exts: unknown, idx: unknown, ents: unknown, m: unknown): unknown {
  if ((exts === null)) {
    return [reverse(ents), m, idx];
  } else {
    const d = head(exts);
    const sym_2 = xaFfiExtCSym(d);
    const pvts = xaBeWasmFfiPvts(xaFfiExtParams(d), null);
    const rt = xaFfiExtRet(d);
    const rvt = (al_equal(al_str(rt), "void") ? null : xaBeWasmFfiVt(rt));
    const signed = (al_equal(al_str(rt), "i32") || al_equal(al_str(rt), "int"));
    if ((!(m.get(sym_2) === null))) {
      return xaBeWasmExtImports(tail(exts), idx, ents, m);
    } else {
      return xaBeWasmExtImports(tail(exts), al_wrap((idx + 1n)), cons(["env", sym_2, pvts, ((rvt === null) ? null : [rvt])], ents), mapPut(m, sym_2, [idx, pvts, rvt, signed]));
    }
  }
}

/** Intern a function type (params . results) returning (typeidx . mc). */
export function xaBeWasmTypeIdx(pv: unknown, rv: unknown, mc: unknown): unknown {
  const key = formatSexp(cons(pv, rv));
  const hit = mc.get("types").get(key);
  if ((!(hit === null))) {
    return cons(hit, mc);
  } else {
    const k = mc.get("ntypes");
    return cons(
      k,
      (() => {
        const __th_1 = mc;
        const __th_2 = xaBeWasmMput("types", mapPut(mc.get("types"), key, k), __th_1);
        const __th_3 = xaBeWasmMput("ntypes", al_wrap((k + 1n)), __th_2);
        return xaBeWasmMput("typelist", cons([pv, rv], mc.get("typelist")), __th_3);
      })()
    );
  }
}

/** Turn compiled records (name pv rv locals body-rev) into encoder funcs with resolved bodies and type indices. */
export function xaBeWasmFinishFuncs(recs: unknown, amap: unknown, mc: unknown, acc: unknown, names: unknown): unknown {
  if ((recs === null)) {
    return [reverse(acc), mc, reverse(names)];
  } else {
    const r = head(recs);
    const tr = xaBeWasmTypeIdx(nth(1n, r), nth(2n, r), mc);
    const body = xaBeWasmResolveBody(nth(4n, r), amap, null);
    return xaBeWasmFinishFuncs(tail(recs), amap, tail(tr), cons([head(tr), nth(3n, r), body], acc), cons(nth(0n, r), names));
  }
}

/** Build thunk records for every allocated closure slot (slot order 1..n). */
export function xaBeWasmThunkRecs(ord: unknown, mc: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return acc;
  } else {
    const nm = head(ord);
    const locals = (al_truthy(xaBeWasmVariadicP(nm, mc)) ? xaBeWasmGenLocals() : null);
    return xaBeWasmThunkRecs(tail(ord), mc, cons([("__thunk_" + nm), [126n, 127n, 127n], [126n], locals, xaBeWasmThunkBody(nm, mc)], acc));
  }
}

/** Stub records from stub specs. */
export function xaBeWasmStubRecs(specs: unknown, mc: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    const s = head(specs);
    const b = xaBeWasmStubBody(nth(0n, s), mc);
    return xaBeWasmStubRecs(tail(specs), mc, cons([nth(0n, s), nth(3n, s), nth(4n, s), nth(0n, b), nth(1n, b)], acc));
  }
}

/** Export entries for generated helper and entry records. */
export function xaBeWasmExportsFor(names: unknown, idx: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmExportsFor(tail(names), al_wrap((idx + 1n)), cons([head(names), 0n, idx], acc));
  }
}

/** Record names of a record list. */
export function xaBeWasmRecNames(recs: unknown, acc: unknown): unknown {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmRecNames(tail(recs), cons(nth(0n, head(recs)), acc));
  }
}

/** Entry function choice (xa-cli-main, else main) among compiled user functions. */
export function xaBeWasmEntryName(mc: unknown): unknown {
  if ((!(xaBeWasmFnInfo("xa-cli-main", mc) === null))) {
    return "xa-cli-main";
  } else if ((!(xaBeWasmFnInfo("main", mc) === null))) {
    return "main";
  } else {
    return null;
  }
}

/** Specs (name air-params air-rets) of the generated functions in emission order. */
export function xaBeWasmGenSpecs(libP: unknown, exps: unknown): unknown {
  const base = [["xa_init_program", null, null], ["__wasm_rt_init", null, null]];
  const especs = xaBeWasmExpSpecs(exps, null);
  return xaAppendFast(base, (al_truthy(libP) ? especs : cons(["__wasm_main", null, null], especs)));
}

/** Specs of export-c wrappers. */
export function xaBeWasmExpSpecs(exps: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmExpSpecs(tail(exps), cons([("__wasm_exp_" + xaFfiExpCSym(head(exps))), null, null], acc));
  }
}

/** Generate export-c wrapper records. */
export function xaBeWasmGenExports(exps: unknown, mc: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmGenExports(tail(exps), mc, cons(xaBeWasmGenExport(head(exps), mc), acc));
  }
}

/**
 * Runtime `.data` forms of a wasm32 module: the portable M4b runtime data plus the PAL-only globals (perm slab head,
 * library lifecycle state) that relocatable builds keep out of the static zero-libc table.
 */
export function xaBeWasmRtData(bcloRefs: unknown): unknown {
  return xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, null), xaAirM4bRtDataPal());
}

/** Compile a verified AIR-L module (plus the shaken portable runtime) to a binary .wasm module byte list. */
export function xaBeWasmCompileMod(cmod: unknown, lmod: unknown, topFn: unknown, fnLblMap: unknown, dataMap: unknown, libP: unknown, libPfx: unknown, exps: unknown, exts: unknown, tgtDesc: unknown, nurseryBytes: unknown): unknown {
  const check = xaAirVerifyModOpts(lmod, true);
  const _ = (
    al_truthy(head(check))
      ? true
      : (() => { throw new Error(xaAirDrvJoinErrs(nth(1n, check), "")); })()
  );
  const td = tgtDesc;
  const wasi = xaTgtWasiP(td);
  const hasFfi = (al_bool((!(exps === null))) || al_bool((!(exts === null))));
  const bcloTbl = xaAirRtBcloTable();
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod);
  const bcloFlbls = xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, null);
  const extraRoots = xaAppendFast(
    xaObjRtExtraRoots(null, hasFfi, bcloFlbls),
    [
      "rt_init_main_tc",
      "rt_intern_buf",
      "rt_cstr_to_num",
      "rt_b_cons",
      "rt_b_vec",
      "rt_b_map_from_pairs",
      "rt_err_arity_clo",
      "rt_err_notfn",
      "rt_err_not_vec",
      "rt_fatal_str",
      "rt_alloc_clo",
      "rt_rem_slot",
      "rt_arena_enter",
      "rt_arena_exit",
      "rt_arena_exit_mv",
      "rt_arena_unwind_to_depth",
      "rt_ffi_cleanup_unwind",
      "rt_div_zero",
      "rt_err_type",
      "rt_b_error",
      "rt_sb_stack_err",
      "rt_gc_run",
      "rt_w1s_io_err",
      "rt_w1s_chk_cap",
      "rt_u64_to_val",
      "rt_ffi_i64_to_val",
      "rt_ffi_u64_to_val",
      "rt_ffi_val_to_i64",
      "rt_ffi_val_to_u64",
      "rt_ffi_val_to_i32",
      "rt_ffi_val_to_u32",
      "rt_ffi_box_f64",
      "rt_ffi_val_to_f64",
      "rt_ffi_val_to_f32",
      "rt_ffi_val_to_bool",
      "rt_ffi_bool_to_val",
      "rt_ffi_cstr_to_val"
    ]
  );
  const rtPr = xaAirRtShakenModAndLblMapOpts(td, lmod, extraRoots, null);
  const rtMod = head(rtPr);
  const rtLblMap = tail(rtPr);
  const bcloRefs1 = xaAirM4bMergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod));
  const rtModData = xaAirModData(rtMod);
  const rtDm = xaAirBuildDataMapLoop(rtModData, new Map());
  const cmod1 = xaAirPreinternDataLoop(rtModData, cmod);
  const ownFns = xaBeWasmLowerOwn(td);
  const ovr = xaBeWasmOverrideNames();
  const ufns = xaAirModFuncs(lmod);
  const rfns = xaBeWasmDropOverridden(xaAirModFuncs(rtMod), ovr, null);
  const wasiImps = (
    al_truthy(wasi)
      ? [
        ["wasi_snapshot_preview1", "fd_write", [127n, 127n, 127n, 127n], [127n]],
        ["wasi_snapshot_preview1", "fd_read", [127n, 127n, 127n, 127n], [127n]],
        ["wasi_snapshot_preview1", "clock_time_get", [127n, 126n, 127n], [127n]],
        ["wasi_snapshot_preview1", "proc_exit", [127n], null]
      ]
      : null
  );
  const nwi = xaListLen(wasiImps);
  const ei = xaBeWasmExtImports(exts, nwi, null, new Map());
  const imports = xaAppendFast(wasiImps, nth(0n, ei));
  const nimp = nth(2n, ei);
  const mc0 = (() => {
    const __th_1 = new Map();
    const __th_2 = xaBeWasmMput("cmod", cmod1, __th_1);
    const __th_3 = xaBeWasmMput("fns", new Map(), __th_2);
    const __th_4 = xaBeWasmMput("thunks", new Map(), __th_3);
    const __th_5 = xaBeWasmMput("thunk-ord", null, __th_4);
    const __th_6 = xaBeWasmMput("nthunk", 0n, __th_5);
    const __th_7 = xaBeWasmMput("wasi", wasi, __th_6);
    const __th_8 = xaBeWasmMput("lib-p", libP, __th_7);
    const __th_9 = xaBeWasmMput("imports", nth(1n, ei), __th_8);
    const __th_10 = xaBeWasmMput("types", mapPut(mapPut(new Map(), formatSexp(cons([126n, 127n, 127n], [126n])), 0n), formatSexp(cons(null, null)), 1n), __th_9);
    const __th_11 = xaBeWasmMput("ntypes", 2n, __th_10);
    const __th_12 = xaBeWasmMput("typelist", [[null, null], [[126n, 127n, 127n], [126n]]], __th_11);
    const __th_13 = xaBeWasmMput("flm-any", fnLblMap, __th_12);
    return xaBeWasmMput("nursery", (numberp(nurseryBytes) ? nurseryBytes : 4194304n), __th_13);
  })();
  const mc0b = (
    al_truthy(wasi)
      ? head(xaBeWasmRegNamed([
        ["wasi_fd_write", null, null],
        ["wasi_fd_read", null, null],
        ["wasi_clock_time_get", null, null],
        ["wasi_proc_exit", null, null]
      ], 0n, mc0))
      : mc0
  );
  const r1 = xaBeWasmRegAir(ufns, nimp, mc0b);
  const r2 = xaBeWasmRegAir(rfns, tail(r1), head(r1));
  const r3 = xaBeWasmRegAir(ownFns, tail(r2), head(r2));
  const stubSpecs = xaBeWasmStubSpecs();
  const r4 = xaBeWasmRegNamed(stubSpecs, tail(r3), head(r3));
  const gspecs = xaBeWasmGenSpecs(libP, exps);
  const r5 = xaBeWasmRegNamed(gspecs, tail(r4), head(r4));
  const helpersN = 14n;
  const genBase = tail(r4);
  const thunkBase = al_wrap((tail(r5) + helpersN));
  const lbl2 = xaBeWasmRtLblMap(rtLblMap, mapKeys(rtLblMap), xaBeWasmLblMap(fnLblMap, mapKeys(fnLblMap), mapPut(new Map(), "xa_init_program", "xa_init_program")));
  const rtdata0 = xaNormInsts(xaBeWasmRtData(bcloRefs1));
  const dlbls = xaBeWasmDataLbls(xaNormInsts(xaBuildUserData(cmod1)), xaBeWasmDataLbls(rtdata0, xaBeWasmDataLbls(xaBeWasmOwnData(), new Map())));
  const dlbls2 = (() => {
    const __th_1 = dlbls;
    const __th_2 = xaBeWasmMput("rt_wasm_scratch_cells", true, __th_1);
    const __th_3 = xaBeWasmMput("rt_wasm_mmap_base", true, __th_2);
    const __th_4 = xaBeWasmMput("rt_wasm_ffi_base", true, __th_3);
    return xaBeWasmMput("rt_wasm_ffi_limit", true, __th_4);
  })();
  const mc1 = (() => {
    const __th_1 = head(r5);
    const __th_2 = xaBeWasmMput("lbl2name", lbl2, __th_1);
    return xaBeWasmMput("data-lbls", dlbls2, __th_2);
  })();
  const cu = xaBeWasmCompileFns(ufns, dataMap, fnLblMap, null, mc1, null);
  const cr = xaBeWasmCompileFns(rfns, rtDm, rtLblMap, true, tail(cu), null);
  const co = xaBeWasmCompileFns(ownFns, rtDm, rtLblMap, true, tail(cr), null);
  const mc2 = tail(co);
  const stubs = xaBeWasmStubRecs(stubSpecs, mc2, null);
  const gi = xaBeWasmGenInitProgram(topFn, mc2);
  const mc3 = tail(gi);
  const rti = xaBeWasmGenRtInit(mc3);
  const expRecs = xaBeWasmGenExports(exps, mc3, null);
  const gens = (al_truthy(libP) ? expRecs : cons(xaBeWasmGenMain(xaBeWasmEntryName(mc3), mc3), expRecs));
  const helpers = xaBeWasmGenHelpers(mc3, libPfx);
  const _hn = (
    (xaListLen(helpers) === helpersN)
      ? true
      : (() => { throw new Error(("xa-be-wasm: " + (al_str(xaListLen(helpers)) + " host helper exports, but helpers-n reserves " + al_str(helpersN)))); })()
  );
  const cm3 = mc3.get("cmod");
  const udata = xaNormInsts(xaBuildUserData(cm3));
  const rtdata = xaNormInsts(xaBeWasmRtData(bcloRefs1));
  const dataAll = xaAppendFast(rtdata, xaAppendFast(udata, xaBeWasmOwnData()));
  const base = xaBeWasmDataBase();
  const p1 = xaBeWasmDataPass1(dataAll, base, new Map());
  const dataEnd = head(p1);
  const ffiBase = xaBeWasmAlign(dataEnd, 65536n);
  const ffiLimit = (ffiBase + xaBeWasmFfiSize());
  const mmapBase = ffiLimit;
  const amap = (() => {
    const __th_1 = tail(p1);
    const __th_2 = xaBeWasmMput("rt_wasm_scratch_cells", xaBeWasmScratch(), __th_1);
    const __th_3 = xaBeWasmMput("rt_wasm_mmap_base", mmapBase, __th_2);
    const __th_4 = xaBeWasmMput("rt_wasm_ffi_base", ffiBase, __th_3);
    return xaBeWasmMput("rt_wasm_ffi_limit", ffiLimit, __th_4);
  })();
  const p2 = xaBeWasmDataPass2(dataAll, base, amap, mc3, null);
  const mc4 = tail(p2);
  const segs = xaBeWasmSegments(reverse(head(p2)), base, null, 0n, 0n, null);
  const thunks = xaBeWasmThunkRecs(mc4.get("thunk-ord"), mc4, null);
  const allRecs = xaAppendFast(
    reverse(head(cu)),
    xaAppendFast(
      reverse(head(cr)),
      xaAppendFast(
        reverse(head(co)),
        xaAppendFast(
          stubs,
          xaAppendFast([head(gi), rti], xaAppendFast(gens, xaAppendFast(helpers, thunks)))
        )
      )
    )
  );
  const fin = xaBeWasmFinishFuncs(allRecs, amap, mc4, null, null);
  const mc5 = nth(1n, fin);
  const impR = xaBeWasmImportTypes(imports, mc5, null);
  const mc6 = tail(impR);
  const imagePages = al_div(mmapBase, 65536n);
  const initPages = ((imagePages > 128n) ? imagePages : 128n);
  const nthunk = mc6.get("nthunk");
  const genNames = xaBeWasmRecNames(xaAppendFast(gens, helpers), null);
  const exports = cons(["memory", 2n, 0n], xaBeWasmExportsFor(genNames, al_wrap((genBase + 2n)), null));
  const spec = [
    cons(sym("types"), reverse(mc6.get("typelist"))),
    cons(sym("imports"), head(impR)),
    cons(sym("funcs"), nth(0n, fin)),
    cons(sym("table"), [al_wrap((nthunk + 1n)), al_wrap((nthunk + 1n))]),
    cons(sym("memory"), [initPages, xaBeWasmMaxPages()]),
    cons(sym("tags"), [xaBeWasmVoidType(), xaBeWasmVoidType()]),
    cons(sym("globals"), xaBeWasmGlobals(((initPages * 65536n) - 4096n), ffiBase, ffiLimit)),
    cons(sym("exports"), exports),
    cons(sym("start"), null),
    cons(sym("elems"), ((nthunk === 0n) ? null : [[1n, xaBeWasmIotaFrom(thunkBase, nthunk, null)]])),
    cons(sym("datas"), segs),
    cons(sym("names"), xaAppendFast(xaBeWasmImportNames(imports, null), nth(2n, fin)))
  ];
  if ((initPages >= xaBeWasmMaxPages())) {
    throw new Error("xa-be-wasm: static image exceeds the 256 MiB wasm32 memory ceiling");
  } else {
    return xaObjWasmEmit(spec);
  }
}

/** Encoder import entries with interned type indices. */
export function xaBeWasmImportTypes(imps: unknown, mc: unknown, acc: unknown): unknown {
  if ((imps === null)) {
    return cons(reverse(acc), mc);
  } else {
    const i = head(imps);
    const tr = xaBeWasmTypeIdx(nth(2n, i), nth(3n, i), mc);
    return xaBeWasmImportTypes(tail(imps), tail(tr), cons([nth(0n, i), nth(1n, i), head(tr)], acc));
  }
}

/** Debug names for imported functions. */
export function xaBeWasmImportNames(imps: unknown, acc: unknown): unknown {
  if ((imps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmImportNames(tail(imps), cons(("import:" + nth(1n, head(imps))), acc));
  }
}

/** List base, base+1, ..., base+n-1. */
export function xaBeWasmIotaFrom(base: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return reverse(acc);
  } else {
    return xaBeWasmIotaFrom(al_wrap((base + 1n)), al_wrap((n - 1n)), cons(base, acc));
  }
}

/** Global declarations (indices match xa-be-wasm-g-*). */
export function xaBeWasmGlobals(memlim: unknown, ffiBase: unknown, ffiLimit: unknown): unknown {
  const z64 = reverse(xaObjWasmI64Const(0n, null));
  const z32 = reverse(xaObjWasmI32Const(0n, null));
  return [
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, reverse(xaObjWasmI64Const(xaBeWasmShadowHi(), null))],
    [126n, true, z64],
    [127n, true, z32],
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, z64],
    [126n, true, reverse(xaObjWasmI64Const(memlim, null))],
    [127n, true, z32],
    [126n, true, reverse(xaObjWasmI64Const(ffiBase, null))],
    [126n, true, reverse(xaObjWasmI64Const(ffiLimit, null))],
    [127n, true, z32],
    [126n, true, z64],
    [127n, true, z32],
    [126n, true, z64]
  ];
}

